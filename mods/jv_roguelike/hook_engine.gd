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
var _pending_apply := {}  ## post-hit values re-asserted for a few physics frames
var _boom_frames := 0
var _boom_vy := 0.0
var _sprint_log_t := 0.0
var _signal_strikes := 0


func _ready() -> void:
	# Run AFTER ball.gd / player.gd each frame so our writes are not overwritten
	# by their own physics step (autoload nodes otherwise run before the scene).
	process_priority = 1000
	process_physics_priority = 1000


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

	_poll_strike()
	_poll_scores()
	_tick_passives(delta)


func _physics_process(delta: float) -> void:
	if main_node == null or not is_instance_valid(main_node):
		return
	_poll_strike()
	_reassert_pending()
	_tick_boom_jump()
	_tick_sprint_burst(delta)


func _is_main_node(n: Node) -> bool:
	if n == null or not is_instance_valid(n):
		return false
	var scr = n.get_script()
	if scr != null and str(scr.resource_path) == "res://game/main/main.gd":
		return true
	return n.name == "Main" and (n.get_node_or_null("Ball") != null or n.get("ball") != null)


## Depth-first search for an embedded Main (e.g. practice court inside menu.tscn).
func _find_embedded_main(node: Node, depth: int = 0) -> Node:
	if depth > 14:
		return null
	for c in node.get_children():
		if _is_main_node(c):
			return c
		var r := _find_embedded_main(c, depth + 1)
		if r != null:
			return r
	return null


func _ensure_attached() -> void:
	var cur: Node = get_tree().current_scene
	if not _is_main_node(cur):
		# Reuse the previously hooked embedded Main while it is still alive.
		if main_node != null and is_instance_valid(main_node) and main_node.is_inside_tree() and main_node != cur:
			cur = main_node
		else:
			cur = _find_embedded_main(get_tree().root)
	if cur == null:
		main_node = null
		ball_node = null
		hud_node = null
		local_player = null
		_team_players.clear()
		_connected_ball = null
		_powered_strength = 0.0
		_rally_fever_on = false
		return

	if main_node != cur:
		# Switched scene (Menu <-> Match): drop stale refs.
		ball_node = null
		hud_node = null
		local_player = null
		_connected_ball = null
		_last_you = -1
		_last_opp = -1
	main_node = cur
	if ball_node == null or not is_instance_valid(ball_node):
		var found_ball = main_node.get("ball")
		if not is_instance_valid(found_ball):
			found_ball = main_node.get_node_or_null("Ball")
		ball_node = found_ball
	if hud_node == null or not is_instance_valid(hud_node):
		hud_node = main_node.get_node_or_null("UiLayer/Hud")
	if local_player == null or not is_instance_valid(local_player):
		local_player = _find_local_player()

	_refresh_team_players()

	if ball_node != null and is_instance_valid(ball_node) and _connected_ball != ball_node:
		_connected_ball = ball_node
		_default_dive_g = float(ball_node.get("dive_g")) if ball_node.get("dive_g") != null else 1.0
		_last_strike_seq = int(ball_node.get("strike_seq")) if ball_node.get("strike_seq") != null else 0
		_connect_struck(ball_node)
		if ball_node.has_signal("bounced") and not ball_node.is_connected("bounced", _on_ball_bounced):
			ball_node.connect("bounced", _on_ball_bounced)
		if ball_node.has_signal("net_hit") and not ball_node.is_connected("net_hit", _on_ball_net_hit):
			ball_node.connect("net_hit", _on_ball_net_hit)
		emit_signal("status_event", "Hooked %s (team=%d, ball=ok)" % [str(main_node.get_path()), _team_players.size()])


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


## Place the ball just in front of / above the local player and release it.
func summon_ball() -> String:
	if ball_node == null or not is_instance_valid(ball_node) or not (ball_node is Node3D):
		_ensure_attached()
	if ball_node == null or not is_instance_valid(ball_node) or not (ball_node is Node3D):
		_log_line("summon_ball: no ball hooked")
		return "No ball found (not in a match)"
	if local_player == null or not is_instance_valid(local_player):
		local_player = _find_local_player()
	var b := ball_node as Node3D
	var before_pos := b.global_position
	var before_vel = ball_node.get("vel")
	var target := before_pos
	if local_player is Node3D and is_instance_valid(local_player):
		var lp := local_player as Node3D
		var fwd := -lp.global_transform.basis.z
		fwd.y = 0.0
		if fwd.length() < 0.1:
			fwd = Vector3(0, 0, 0.8)
		else:
			fwd = fwd.normalized() * 0.8
		target = lp.global_position + Vector3(0, 2.2, 0) + fwd
	b.global_position = target
	ball_node.set("frozen", false)
	ball_node.set("serve_held", false)
	ball_node.set("vel", Vector3(0, 2.5, 0))
	_log_line("summon_ball pos %s -> %s | vel %s -> %s" % [str(before_pos), str(b.global_position), str(before_vel), str(ball_node.get("vel"))])
	return "Ball summoned"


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



## strike_seq polling is the primary trigger; the `struck` signal is only a hint.
## unbind(n) makes the callback immune to the signal's real argument count.
func _connect_struck(ball: Node) -> void:
	if not ball.has_signal("struck"):
		return
	var argc := 0
	for sig in ball.get_signal_list():
		if sig["name"] == "struck":
			argc = (sig["args"] as Array).size()
			break
	var cb := Callable(self, "_on_struck_signal")
	if argc > 0:
		cb = cb.unbind(argc)
	if not ball.is_connected("struck", cb):
		ball.connect("struck", cb)
	_log_line("ball.struck connected (args=%d)" % argc)


func _on_struck_signal() -> void:
	_signal_strikes += 1
	_poll_strike()


func _log_line(msg: String) -> void:
	print("[JVRL] %s" % msg)


func _find_local_player() -> Node:
	var p = main_node.get("player")
	if p is Node and is_instance_valid(p) and p.get("team_side") != null and not bool(p.get("is_bot")):
		return p
	var best: Node = null
	for c in _all_players():
		if not bool(c.get("is_bot")) and not bool(c.get("vacant")):
			best = c
			break
	if best != null:
		return best
	if p is Node and is_instance_valid(p):
		return p
	return main_node.get_node_or_null("Player")


func _all_players() -> Array:
	var out: Array = []
	for c in main_node.find_children("*", "CharacterBody3D", true, false):
		if c.get("team_side") != null and c.get("is_bot") != null:
			out.append(c)
	return out


## hit_by / strike_source may be Node, NodePath, int instance id or null.
func _resolve_actor(v) -> Node:
	if v is Node:
		return v if is_instance_valid(v) else null
	if v is NodePath and main_node != null:
		var n := main_node.get_node_or_null(v)
		if n == null:
			n = get_tree().root.get_node_or_null(v)
		return n
	if v is int or v is float:
		var o = instance_from_id(int(v))
		return o if o is Node else null
	return null


func _nearest_player_to_ball() -> Node:
	var best: Node = null
	var bd := INF
	var bp: Vector3 = ball_node.global_position if ball_node is Node3D else Vector3.ZERO
	for c in _all_players():
		if bool(c.get("vacant")):
			continue
		var d: float = (c as Node3D).global_position.distance_to(bp)
		if d < bd:
			bd = d
			best = c
	return best


func _poll_strike() -> void:
	if ball_node == null or not is_instance_valid(ball_node) or run_state == null:
		return
	var raw_seq = ball_node.get("strike_seq")
	if raw_seq == null:
		return
	var seq := int(raw_seq)
	if seq == _last_strike_seq:
		return
	_last_strike_seq = seq
	_handle_strike(seq)


func _handle_strike(seq: int) -> void:

	# Any new contact (either side) ends the previous shot's visuals and Zero-G gravity.
	_reset_zero_g()
	last_strike_tags = []
	_powered_strength = 0.0
	ball_state_changed.emit("normal")

	var hitter: Node = _resolve_actor(ball_node.get("hit_by"))
	if hitter == null:
		hitter = _resolve_actor(ball_node.get("strike_source"))
	var guessed := false
	if hitter == null:
		hitter = _nearest_player_to_ball()
		guessed = true

	if local_player == null or not is_instance_valid(local_player):
		local_player = _find_local_player()
	var my_side := 1
	if local_player != null and is_instance_valid(local_player) and local_player.get("team_side") != null:
		my_side = int(local_player.get("team_side"))
	var hitter_side = hitter.get("team_side") if hitter != null else null
	var is_me: bool = hitter != null and hitter == local_player
	var log_vel = ball_node.get("vel")
	_log_line("strike seq=%d hit_by=%s hitter_side=%s my_side=%d touches=%s is_me=%s vel=%s%s armed=%s" % [
		seq, str(hitter.name) if hitter != null else "null", str(hitter_side), my_side,
		str(hitter.get("team_touches")) if hitter != null else "?", str(is_me), str(log_vel),
		" (guessed nearest)" if guessed else "", _active_armed])
	if hitter == null or hitter_side == null or int(hitter_side) != my_side:
		return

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

	var before_vel: Vector3 = vel
	var before_curve = ball_node.get("curve")
	var before_dive_g = ball_node.get("dive_g")
	var active_applied := false
	# Armed Active Abilities (Volleyball Legends-inspired)
	if is_me and _active_armed == "curve_spike":
		var dir := -1.0 if vel.x >= 0.0 else 1.0
		ball_node.set("curve", dir * 4.5)
		_active_armed = ""
		active_applied = true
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
		active_applied = true
		notes.append("ZERO-G SET!")
		state = "zero_g"
		fx_label = "ZERO-G SET!"
		fx_color = Color(1.0, 0.88, 0.40)
		fx_strength = 0.8
	elif is_me and _active_armed == "block_breaker":
		mult *= 1.45
		_active_armed = ""
		active_applied = true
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

	_pending_apply = {
		"seq": seq, "frames": 3,
		"vel": ball_node.get("vel"),
		"curve": ball_node.get("curve"),
		"dive_g": ball_node.get("dive_g"),
	}
	if active_applied or meteor:
		_log_line("ACTIVE APPLIED vel %s -> %s | curve %s -> %s | dive_g %s -> %s" % [
			str(before_vel), str(ball_node.get("vel")), str(before_curve), str(ball_node.get("curve")),
			str(before_dive_g), str(ball_node.get("dive_g"))])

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


## ball.gd may write vel/curve/dive_g again on its own hit frame; re-assert for a few frames.
func _reassert_pending() -> void:
	if _pending_apply.is_empty():
		return
	if ball_node == null or not is_instance_valid(ball_node) \
			or int(ball_node.get("strike_seq")) != int(_pending_apply["seq"]):
		_pending_apply = {}
		return
	var f := int(_pending_apply["frames"]) - 1
	var want_vel = _pending_apply["vel"]
	var cur_vel = ball_node.get("vel")
	if want_vel is Vector3 and cur_vel is Vector3:
		# Only restore when ball.gd clearly reset speed (physics gravity changes vel slowly).
		if (cur_vel as Vector3).length() < (want_vel as Vector3).length() * 0.8:
			_log_line("REASSERT vel %s -> %s" % [str(cur_vel), str(want_vel)])
			ball_node.set("vel", want_vel)
	for k in ["curve", "dive_g"]:
		var cur = ball_node.get(k)
		var want = _pending_apply[k]
		if cur != null and want != null and not is_equal_approx(float(cur), float(want)):
			_log_line("REASSERT %s %s -> %s" % [k, str(cur), str(want)])
			ball_node.set(k, want)
	if f <= 0:
		_pending_apply = {}
	else:
		_pending_apply["frames"] = f


func _tick_boom_jump() -> void:
	if _boom_frames <= 0:
		return
	_boom_frames -= 1
	if local_player is CharacterBody3D and is_instance_valid(local_player):
		var lp := local_player as CharacterBody3D
		if lp.velocity.y < _boom_vy and _boom_frames > 0:
			lp.velocity.y = _boom_vy
		if _boom_frames == 0:
			_log_line("BOOM JUMP settled vel.y=%.2f cap=%s" % [lp.velocity.y, str(lp.get("jump_charge_cap"))])


func _tick_sprint_burst(delta: float) -> void:
	if _active_armed != "sprint_burst" or not (local_player is CharacterBody3D) or not is_instance_valid(local_player):
		return
	var lp := local_player as CharacterBody3D
	var h := Vector2(lp.velocity.x, lp.velocity.z)
	var spd := h.length()
	if spd > 0.5 and spd < 16.0:
		lp.velocity.x *= 1.30
		lp.velocity.z *= 1.30
	_sprint_log_t -= delta
	if _sprint_log_t <= 0.0:
		_sprint_log_t = 0.5
		_log_line("SPRINT BURST hspeed %.2f -> %.2f" % [spd, Vector2(lp.velocity.x, lp.velocity.z).length()])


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
	_log_line("trigger_active_ability id=%s in_match=%s ball=%s" % [ability, str(main_node != null), str(ball_node != null)])
	run_state.active_charge = 0.0
	_announce_active(ability)

	match ability:
		"boom_jump":
			if local_player == null or not is_instance_valid(local_player):
				local_player = _find_local_player()
			if local_player != null and is_instance_valid(local_player):
				var cap_before = local_player.get("jump_charge_cap")
				local_player.set("jump_charge_cap", 1.55)
				if local_player is CharacterBody3D:
					var vy_before: float = local_player.velocity.y
					_boom_vy = maxf(vy_before, 10.5)
					local_player.velocity.y = _boom_vy
					_boom_frames = 4
					_log_line("BOOM JUMP vel.y %.2f -> %.2f | jump_charge_cap %s -> %s" % [
						vy_before, local_player.velocity.y, str(cap_before), str(local_player.get("jump_charge_cap"))])
			else:
				_log_line("BOOM JUMP: no local player found")
			_active_timer = 2.0
			_active_armed = "boom_jump"
			return "BOOM JUMP!"
		"sprint_burst":
			if local_player == null or not is_instance_valid(local_player):
				local_player = _find_local_player()
			_log_line("SPRINT BURST armed (local_player=%s)" % (str(local_player.name) if local_player != null else "null"))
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
