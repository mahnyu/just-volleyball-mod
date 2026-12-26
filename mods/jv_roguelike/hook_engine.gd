extends Node
## Live runtime hook engine for Just Volleyball (Godot 4.7.1).
## Attaches to /root/Main, /root/Main/Ball, player nodes, and Hud score labels
## to apply real roguelike items, active abilities, and Synergy Transformations.

signal score_changed(you: int, opp: int)
signal round_finished(won: bool)
signal status_event(msg: String)
signal power_strike(pos: Vector3, label: String, color: Color, strength: float)
signal powered_bounce(pos: Vector3, color: Color, strength: float)
signal combo_popup(label: String, color: Color)
signal active_triggered(ability_id: String, label: String, tier: String)
signal ball_state_changed(state_name: String)

const ItemDB = preload("items.gd")

var run_state
var main_node: Node
var ball_node: Node
var hud_node: Node
var local_player: Node
var _team_players: Array = []

var _connected_ball: Node
var _last_you := -1
var _last_opp := -1
var _last_strike_seq := -1
var _counter_charged := false
var _last_passer_is_bot := false
var _active_armed := ""
var _active_timer := 0.0
var _rally_fever_on := false
var _round_lock := false
var _scan_timer := 0.0
var _default_dive_g := 1.0
var last_strike_tags: Array = []  ## read by vfx_manager: "counter", "one_two"
var _zero_g_pending := false
var _zero_g_timer := 0.0
var _powered_color := Color.WHITE
var _powered_strength := 0.0


func _process(delta: float) -> void:
	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = 0.5
		_ensure_attached()

	if _zero_g_timer > 0.0:
		_zero_g_timer -= delta
		if _zero_g_timer <= 0.0:
			_reset_zero_g()

	if _active_timer > 0.0:
		_active_timer -= delta
		if _active_timer <= 0.0:
			_on_active_expired()

	if main_node == null or not is_instance_valid(main_node):
		return

	_poll_scores()
	_tick_passives(delta)


func _ensure_attached() -> void:
	var cur := get_tree().current_scene
	if cur == null or cur.name != "Main":
		main_node = null
		ball_node = null
		hud_node = null
		local_player = null
		_team_players.clear()
		_connected_ball = null
		_powered_strength = 0.0
		_rally_fever_on = false
		return

	main_node = cur
	if ball_node == null or not is_instance_valid(ball_node):
		var found_ball = main_node.get("ball")
		if not is_instance_valid(found_ball):
			found_ball = main_node.get_node_or_null("Ball")
		ball_node = found_ball
	if hud_node == null or not is_instance_valid(hud_node):
		hud_node = main_node.get_node_or_null("UiLayer/Hud")
	if local_player == null or not is_instance_valid(local_player):
		var found_player = main_node.get("player")
		if not is_instance_valid(found_player):
			found_player = main_node.get_node_or_null("Player")
		local_player = found_player

	_refresh_team_players()

	if ball_node != null and is_instance_valid(ball_node) and _connected_ball != ball_node:
		_connected_ball = ball_node
		_default_dive_g = float(ball_node.get("dive_g")) if ball_node.get("dive_g") != null else 1.0
		if ball_node.has_signal("struck") and not ball_node.is_connected("struck", _on_ball_struck):
			ball_node.connect("struck", _on_ball_struck)
		if ball_node.has_signal("bounced") and not ball_node.is_connected("bounced", _on_ball_bounced):
			ball_node.connect("bounced", _on_ball_bounced)
		if ball_node.has_signal("net_hit") and not ball_node.is_connected("net_hit", _on_ball_net_hit):
			ball_node.connect("net_hit", _on_ball_net_hit)
		emit_signal("status_event", "Hooked /root/Main (team=%d, ball=ok)" % _team_players.size())


func _refresh_team_players() -> void:
	_team_players.clear()
	if main_node == null:
		return
	var my_side := 1
	if local_player != null and is_instance_valid(local_player):
		var s = local_player.get("team_side")
		if s != null:
			my_side = int(s)
	for child in main_node.get_children():
		if child is CharacterBody3D and child.get("team_side") != null:
			if int(child.get("team_side")) == my_side:
				_team_players.append(child)


func _tick_passives(_delta: float) -> void:
	if run_state == null or ball_node == null or not is_instance_valid(ball_node):
		return

	var has_bffs: bool = run_state.has_item("bffs")
	var has_magnet: bool = run_state.has_item("magnet_hands")
	var has_block_hang: bool = run_state.has_item("block_hang_time")
	var has_libero: bool = run_state.has_item("libero_link")
	var has_fever: bool = run_state.has_item("rally_fever")
	var cross_seq := int(ball_node.get("cross_seq")) if ball_node.get("cross_seq") != null else 0

	if has_fever and cross_seq >= 6 and not _rally_fever_on:
		_rally_fever_on = true
		emit_signal("status_event", "RALLY FEVER ACTIVE! (+20% jump & unlimited stamina)")
		ball_state_changed.emit("rally_fever")
	elif cross_seq == 0 and _rally_fever_on:
		_rally_fever_on = false
		ball_state_changed.emit("rally_end")
		_restore_buffs()

	for p in _team_players:
		if not is_instance_valid(p):
			continue
		var is_bot := bool(p.get("is_bot"))
		var is_me: bool = (p == local_player)

		# Stamina & jump cap buffs
		if _rally_fever_on or (has_bffs and is_bot) or _active_armed == "overdrive" or _active_armed == "sprint_burst":
			p.set("stamina_unlimited", true)
			p.set("stamina", 100.0)
			p.set("jump_charge_cap", 1.25)
		elif is_me and has_libero and _last_passer_is_bot:
			p.set("jump_charge_cap", 1.18)
		elif run_state.current_style == "Sky King" and is_me:
			p.set("jump_charge_cap", 1.22)

		if has_magnet and is_me:
			var dc := float(p.get("dive_cooldown"))
			if dc > 0.25:
				p.set("dive_cooldown", 0.25)

		# Block Hang-Time: gentle gravity slow while falling near the net
		if has_block_hang and p is CharacterBody3D:
			var pos: Vector3 = p.global_position
			if absf(pos.z) < 2.2 and p.velocity.y < 0.0 and pos.y > 0.6:
				p.velocity.y *= 0.88


func _on_ball_struck(_a = null, _b = null, _c = null) -> void:
	if ball_node == null or not is_instance_valid(ball_node) or run_state == null:
		return
	var raw_seq = ball_node.get("strike_seq")
	if raw_seq != null:
		if int(raw_seq) == _last_strike_seq:
			return
		_last_strike_seq = int(raw_seq)

	# Any new contact (either side) ends the previous shot's visuals and Zero-G gravity.
	_reset_zero_g()
	last_strike_tags = []
	_powered_strength = 0.0
	ball_state_changed.emit("normal")

	var hitter = ball_node.get("hit_by")
	if hitter == null:
		hitter = ball_node.get("strike_source")
	if not is_instance_valid(hitter) or not (hitter is Node):
		return

	var my_side := 1
	if local_player != null and is_instance_valid(local_player) and local_player.get("team_side") != null:
		my_side = int(local_player.get("team_side"))
	if hitter.get("team_side") == null or int(hitter.get("team_side")) != my_side:
		return

	var is_me: bool = (hitter == local_player)
	var is_bot := bool(hitter.get("is_bot"))
	var touches := int(hitter.get("team_touches")) if hitter.get("team_touches") != null else 0
	var dig_w := float(ball_node.get("dig_weight")) if ball_node.get("dig_weight") != null else 0.0
	var raw_vel = ball_node.get("vel")
	if not (raw_vel is Vector3):
		return
	var vel: Vector3 = raw_vel
	var mult := 1.0
	var notes: Array[String] = []
	var chips: Array = []
	var state := "normal"
	var fx_label := ""
	var fx_color := Color(0.55, 0.95, 0.60)
	var fx_strength := 0.0
	var countered := false

	# Charge Active Ability meter on every clean team touch
	run_state.add_charge(14.0 if is_me else 7.0)

	# Track libero link passer
	if touches == 1:
		_last_passer_is_bot = is_bot
		if dig_w > 0.1 and run_state.has_item("counter_punch"):
			_counter_charged = true
			notes.append("Counter-Punch charged!")
			chips.append(["COUNTER READY", Color(0.45, 0.95, 0.80)])

	# Item: One-Two Punch (2nd touch / quick attack)
	if touches == 2 and run_state.has_item("one_two_punch"):
		mult *= 1.25
		last_strike_tags.append("one_two")
		notes.append("One-Two x1.25")
		chips.append(["ONE-TWO x1.25", Color(0.25, 0.85, 1.0)])

	# Item: Counter-Punch release on attack
	if _counter_charged and (touches >= 2 or vel.y < 1.5):
		_counter_charged = false
		mult *= 1.30
		last_strike_tags.append("counter")
		notes.append("Counter-Punch x1.30")
		chips.append(["COUNTER x1.30", Color(1.0, 0.55, 0.15)])
		countered = true

	# Item: Hot Hand (combo scaling)
	if run_state.has_item("hot_hand"):
		var combo := int(ball_node.get("combo_tier")) if ball_node.get("combo_tier") != null else 0
		var tier := mini(combo + 1, 3)
		var hh_mult := 1.0 + 0.08 * float(tier)
		mult *= hh_mult
		notes.append("HotHand x%.2f" % hh_mult)
		chips.append(["HOT HAND x%.2f" % hh_mult, Color(1.0, 0.80, 0.22)])

	# Item: BFFs! teammate power boost
	if is_bot and run_state.has_item("bffs"):
		mult *= 1.20
		notes.append("BFFs x1.20")
		chips.append(["BFFs x1.20", Color(0.55, 0.95, 0.60)])

	# Style bonus
	if is_me and run_state.current_style == "Sky King":
		mult *= 1.12
	elif is_me and run_state.current_style == "Server Specialist" and hitter.get("serving") == true:
		mult *= 1.22

	# Armed Active Abilities (Volleyball Legends-inspired)
	if is_me and _active_armed == "curve_spike":
		var dir := -1.0 if vel.x >= 0.0 else 1.0
		ball_node.set("curve", dir * 4.5)
		_active_armed = ""
		notes.append("CURVE SPIKE!")
		state = "curve"
		fx_label = "CURVE SPIKE!"
		fx_color = Color(0.15, 0.90, 1.0)
		fx_strength = 0.9
	elif is_me and _active_armed == "zero_g_set":
		ball_node.set("dive_g", 0.35)
		_zero_g_pending = true
		_zero_g_timer = 5.0
		_active_armed = ""
		notes.append("ZERO-G SET!")
		state = "zero_g"
		fx_label = "ZERO-G SET!"
		fx_color = Color(1.0, 0.88, 0.40)
		fx_strength = 0.8
	elif is_me and _active_armed == "block_breaker":
		mult *= 1.45
		_active_armed = ""
		notes.append("BLOCK BREAKER!")
		state = "block_breaker"
		fx_label = "BLOCK BREAKER!"
		fx_color = Color(0.90, 0.10, 0.45)
		fx_strength = 1.4
	elif is_me and _active_armed == "overdrive":
		mult *= 1.25

	# Item: Meteor Spike (steeper drop + extra gravity on downward hits)
	var meteor: bool = run_state.has_item("meteor_spike") and vel.y < 0.5 and touches >= 2
	if meteor:
		ball_node.set("dive_g", _default_dive_g * 1.35)
		vel.y -= 2.2
		notes.append("Meteor")
		if state == "normal":
			state = "meteor"
			fx_label = "METEOR SPIKE!"
			fx_color = Color(1.0, 0.40, 0.05)
			fx_strength = 1.1

	if absf(mult - 1.0) > 0.01:
		ball_node.set("vel", vel * mult)
	elif meteor:
		ball_node.set("vel", vel)

	if countered:
		if fx_strength <= 0.0:
			fx_color = Color(1.0, 0.55, 0.15)
		fx_strength = maxf(fx_strength, 1.0)
	elif fx_strength <= 0.0 and mult > 1.01:
		fx_strength = 0.45

	if state != "normal":
		ball_state_changed.emit(state)
	for chip in chips:
		combo_popup.emit(chip[0], chip[1])
	if fx_strength > 0.0 and ball_node is Node3D:
		_powered_color = fx_color
		_powered_strength = fx_strength
		power_strike.emit(ball_node.global_position, fx_label, fx_color, fx_strength)

	if notes.size() > 0:
		emit_signal("status_event", " | ".join(notes))


func _on_ball_bounced(_a = null, _b = null) -> void:
	_zero_g_pending = false
	_zero_g_timer = 0.0
	if ball_node != null and is_instance_valid(ball_node):
		ball_node.set("dive_g", _default_dive_g)
		if _powered_strength > 0.0 and ball_node is Node3D:
			powered_bounce.emit(ball_node.global_position, _powered_color, _powered_strength)
	_powered_strength = 0.0
	ball_state_changed.emit("normal")
	if _rally_fever_on:
		ball_state_changed.emit("rally_end")
		_rally_fever_on = false
		_restore_buffs()
	_rally_fever_on = false
	_last_passer_is_bot = false


func _on_ball_net_hit(_a = null, _b = null) -> void:
	pass


func trigger_active_ability() -> String:
	if run_state == null:
		return ""
	if run_state.active_charge < 100.0:
		return "Active not ready (%d%%)" % int(run_state.active_charge)

	var ability: String = run_state.active_ability_id
	run_state.active_charge = 0.0
	_announce_active(ability)

	match ability:
		"boom_jump":
			if local_player != null and is_instance_valid(local_player):
				local_player.set("jump_charge_cap", 1.55)
				if local_player is CharacterBody3D:
					local_player.velocity.y = maxf(local_player.velocity.y, 10.5)
			_active_timer = 2.0
			_active_armed = "boom_jump"
			return "BOOM JUMP!"
		"sprint_burst":
			_active_timer = 4.0
			_active_armed = "sprint_burst"
			return "SPRINT BURST! (unlimited stamina 4s)"
		"curve_spike":
			_active_armed = "curve_spike"
			return "CURVE SPIKE armed for next hit!"
		"zero_g_set":
			_active_armed = "zero_g_set"
			return "ZERO-G SET armed for next set!"
		"block_breaker":
			_active_armed = "block_breaker"
			return "BLOCK BREAKER armed for next spike!"
		"fourth_touch":
			for p in _team_players:
				if is_instance_valid(p):
					p.set("touch_barred", false)
					p.set("touch_barred_self", false)
			return "4TH TOUCH! Touch bar cleared."
		_:
			_active_timer = 6.0
			_active_armed = "overdrive"
			return "OVERDRIVE! (+25% power & unlimited stamina 6s)"


func _announce_active(ability_id: String) -> void:
	var label: String = run_state.active_ability_name
	var tier := "Common"
	for item in ItemDB.ITEMS:
		if item["id"] == ability_id:
			tier = item["tier"]
			break
	active_triggered.emit(ability_id, label.to_upper() + "!", tier)


func _on_active_expired() -> void:
	_active_armed = ""
	_restore_buffs()


func _reset_zero_g() -> void:
	_zero_g_timer = 0.0
	if not _zero_g_pending:
		return
	_zero_g_pending = false
	if ball_node != null and is_instance_valid(ball_node):
		ball_node.set("dive_g", _default_dive_g)


## Recompute stamina/jump buffs from what is still active (BFFs!, Overdrive,
## Sprint Burst, Boom Jump, Sky King, Libero Link) instead of blanket-wiping them.
func _restore_buffs() -> void:
	var has_bffs: bool = run_state != null and run_state.has_item("bffs")
	var has_libero: bool = run_state != null and run_state.has_item("libero_link")
	for p in _team_players:
		if not is_instance_valid(p):
			continue
		var is_me: bool = (p == local_player)
		var unlimited: bool = _rally_fever_on or (has_bffs and bool(p.get("is_bot"))) or _active_armed == "overdrive" or _active_armed == "sprint_burst"
		var cap := 1.0
		if unlimited:
			cap = 1.25
		elif is_me and _active_armed == "boom_jump":
			cap = 1.55
		elif is_me and has_libero and _last_passer_is_bot:
			cap = 1.18
		elif is_me and run_state != null and run_state.current_style == "Sky King":
			cap = 1.22
		p.set("stamina_unlimited", unlimited)
		p.set("jump_charge_cap", cap)


func _poll_scores() -> void:
	if hud_node == null or not is_instance_valid(hud_node):
		return
	var you_lbl = hud_node.get("you_score")
	var opp_lbl = hud_node.get("opp_score")
	if you_lbl == null or opp_lbl == null:
		return
	var you_txt := str(you_lbl.text).strip_edges()
	var opp_txt := str(opp_lbl.text).strip_edges()
	if not you_txt.is_valid_int() or not opp_txt.is_valid_int():
		return
	var you := you_txt.to_int()
	var opp := opp_txt.to_int()

	if you != _last_you or opp != _last_opp:
		var prev_you := _last_you
		var prev_opp := _last_opp
		_last_you = you
		_last_opp = opp
		if prev_you >= 0 and prev_opp >= 0:
			emit_signal("score_changed", you, opp)
			if you > prev_you and run_state != null:
				run_state.add_charge(25.0)
			if you == 0 and opp == 0:
				_round_lock = false
			else:
				_check_round_end(you, opp)


func _check_round_end(you: int, opp: int) -> void:
	if _round_lock or run_state == null:
		return
	var target: int = run_state.target_points()
	if you >= target and you - opp >= 2:
		_round_lock = true
		emit_signal("round_finished", true)
	elif opp >= target and opp - you >= 2:
		_round_lock = true
		emit_signal("round_finished", false)
