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
const MAX_BALL_SPEED := 40.0
const MAX_STRIKE_MULT := 1.85

var run_state
var net_sync: Node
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
var _fever_base_cross := 0
var _win_streak := 0
var _adrenaline_timer := 0.0
var _last_hitter_was_me := false
var _phantom_timer := 0.0
var _phantom_curve := 0.0
var _round_lock := false
var _scan_timer := 0.0
var _default_dive_g := 1.0
var last_strike_tags: Array = []  ## read by vfx_manager: "counter", "one_two"
var _zero_g_pending := false
var _zero_g_timer := 0.0
var _slowmo_timer := 0.0
var _knuckle_timer := 0.0
var _knuckle_phase := 0.0
var _ghost_touch_used := false
var _just_bounced := false
var _prev_strike_vel := Vector3.ZERO
var _prev_strike_hitter: Node
var _second_wind_active := false
var _serve_in_flight := false
var _repulse_armed := false
var _repulse_side := 1
var _peer_armed: Dictionary = {}      ## peer_key -> armed active id ("railgun", "knuckle_chaos")
var _peer_passives: Dictionary = {}   ## peer_key -> Array of passive item IDs
var _minus_tempo_bot: Node
var _minus_tempo_timer := 0.0
var _minus_tempo_jumped := false
var _powered_color := Color.WHITE
var _powered_strength := 0.0
var _pending_apply := {}  ## post-hit values re-asserted for a few physics frames
var _boom_frames := 0
var _boom_vy := 0.0
var _signal_strikes := 0


func _exit_tree() -> void:
	if Engine.time_scale < 0.99:
		Engine.time_scale = 1.0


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

	if _slowmo_timer > 0.0:
		# Decrement in real time even while Engine.time_scale is slowed.
		var real_step := delta / maxf(Engine.time_scale, 0.05)
		_slowmo_timer -= real_step
		if _slowmo_timer <= 0.0:
			Engine.time_scale = 1.0

	if _minus_tempo_timer > 0.0:
		var real_mt := delta / maxf(Engine.time_scale, 0.05)
		_minus_tempo_timer -= real_mt
		if _minus_tempo_timer <= 0.0:
			_minus_tempo_bot = null
			_minus_tempo_jumped = false
		else:
			_tick_minus_tempo_bot(delta)

	if _knuckle_timer > 0.0:
		_knuckle_timer -= delta
		_knuckle_phase += delta * 14.0
		if ball_node != null and is_instance_valid(ball_node):
			ball_node.set("curve", sin(_knuckle_phase) * 6.5)
		if _knuckle_timer <= 0.0 and ball_node != null and is_instance_valid(ball_node):
			ball_node.set("curve", 0.0)
			ball_node.set("float_serve", false)

	if _active_timer > 0.0:
		_active_timer -= delta
		if _active_timer <= 0.0:
			_on_active_expired()

	if _adrenaline_timer > 0.0:
		_adrenaline_timer -= delta

	if _phantom_timer > 0.0:
		_phantom_timer -= delta
		if _phantom_timer <= 0.0 and ball_node != null and is_instance_valid(ball_node):
			ball_node.set("curve", _phantom_curve)
			_phantom_curve = 0.0

	if run_state != null and main_node != null and run_state.mode == "training" and run_state.active_charge < 100.0:
		run_state.active_charge = minf(100.0, run_state.active_charge + delta * 125.0)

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
	_tick_magnet_hands(delta)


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
		_reset_match_state()
		return

	if main_node != cur:
		# Switched scene (Menu <-> Match): drop stale refs.
		ball_node = null
		hud_node = null
		local_player = null
		_connected_ball = null
		_reset_match_state()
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
		if run_state != null and run_state.mode == "pvp_rounds" and net_sync != null and net_sync.in_steam_lobby():
			var side_humans := {}
			for p in _all_players():
				if is_instance_valid(p) and not bool(p.get("is_bot")):
					var s := int(p.get("team_side"))
					side_humans[s] = int(side_humans.get(s, 0)) + 1
			for s in side_humans.keys():
				if int(side_humans[s]) >= 2:
					emit_signal("status_event", "WARNING: %d players are on the same team (side %d) — swap teams in the lobby!" % [int(side_humans[s]), int(s)])


## Clear per-match transient state so nothing leaks across round / match scene changes
## (a stale _round_lock would otherwise swallow the next round's end).
func _reset_match_state() -> void:
	_last_you = -1
	_last_opp = -1
	_round_lock = false
	_powered_strength = 0.0
	_rally_fever_on = false
	_fever_base_cross = 0
	_win_streak = 0
	_adrenaline_timer = 0.0
	_last_hitter_was_me = false
	_phantom_timer = 0.0
	_phantom_curve = 0.0
	_active_armed = ""
	_active_timer = 0.0
	_second_wind_active = false
	_serve_in_flight = false
	_repulse_armed = false
	_ghost_touch_used = false
	_counter_charged = false
	_zero_g_pending = false
	_zero_g_timer = 0.0
	_knuckle_timer = 0.0
	_minus_tempo_timer = 0.0
	_minus_tempo_bot = null
	_minus_tempo_jumped = false
	_pending_apply = {}
	_boom_frames = 0
	_prev_strike_hitter = null
	_just_bounced = false
	if Engine.time_scale < 0.99:
		Engine.time_scale = 1.0
	_slowmo_timer = 0.0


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
	var has_ghost: bool = run_state.has_item("ghost_touch")
	var has_fever: bool = run_state.has_item("rally_fever")
	var has_heavy: bool = run_state.has_item("heavy_ball")
	var has_clutch: bool = run_state.has_item("clutch_gene") and _last_you >= 0 and _last_opp >= 0 and _last_you < _last_opp
	var cross_seq := int(ball_node.get("cross_seq")) if ball_node.get("cross_seq") != null else 0
	if cross_seq < _fever_base_cross:
		_fever_base_cross = cross_seq
	var rally_crosses := cross_seq - _fever_base_cross

	if has_heavy and not _zero_g_pending:
		var is_serve_phase: bool = bool(ball_node.get("serve_held")) or _serve_in_flight
		if not is_serve_phase:
			for ap in _all_players():
				if is_instance_valid(ap) and bool(ap.get("serving")):
					is_serve_phase = true
					break
		var cur_dg = ball_node.get("dive_g")
		if is_serve_phase:
			if cur_dg != null and is_equal_approx(float(cur_dg), _default_dive_g * 1.30):
				ball_node.set("dive_g", _default_dive_g)
		elif cur_dg != null and float(cur_dg) < _default_dive_g * 1.29:
			ball_node.set("dive_g", _default_dive_g * 1.30)

	if has_fever and rally_crosses >= 4 and not _rally_fever_on:
		_rally_fever_on = true
		emit_signal("status_event", "RALLY FEVER! (4+ crosses: max jump, stamina & +20% ball pace)")
		ball_state_changed.emit("rally_fever")
	elif rally_crosses == 0 and _rally_fever_on:
		_rally_fever_on = false
		ball_state_changed.emit("rally_end")
		_restore_buffs()

	for p in _team_players:
		if not is_instance_valid(p):
			continue
		var is_bot := bool(p.get("is_bot"))
		var is_me: bool = (p == local_player)

		# Stamina & jump cap buffs (never raise jump_charge_cap on bots — breaks stock AI timing)
		if _rally_fever_on or (has_bffs and is_bot) or _second_wind_active or _adrenaline_timer > 0.0:
			p.set("stamina_unlimited", true)
			p.set("stamina", 100.0)
			if not is_bot:
				p.set("jump_charge_cap", 1.35)
		elif has_clutch and not is_bot:
			p.set("jump_charge_cap", 1.35)
		elif run_state.current_style == "Sky King" and is_me:
			p.set("jump_charge_cap", 1.25)

		# Ghost Touch: once per rally, grant a miracle 4th touch by resetting team_touches 3 -> 2
		# and clearing touch_barred flags so the game script doesn't immediately re-bar the team.
		if has_ghost and not _ghost_touch_used and (bool(p.get("touch_barred")) or bool(p.get("touch_barred_self")) or int(p.get("team_touches")) >= 3):
			_ghost_touch_used = true
			for tp in _team_players:
				if is_instance_valid(tp):
					tp.set("touch_barred", false)
					tp.set("touch_barred_self", false)
					if int(tp.get("team_touches")) >= 3:
						tp.set("team_touches", 2)
			combo_popup.emit("GHOST TOUCH!", Color(0.55, 0.95, 1.0))
			emit_signal("status_event", "GHOST TOUCH saved your illegal touch!")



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
	var log_kind = ball_node.get("last_hit_kind")
	var log_block = hitter.get("block_lane") if hitter != null else null
	_log_line("strike seq=%d hit_by=%s hitter_side=%s my_side=%d touches=%s is_me=%s kind=%s block_lane=%s vel=%s%s armed=%s" % [
		seq, str(hitter.name) if hitter != null else "null", str(hitter_side), my_side,
		str(hitter.get("team_touches")) if hitter != null else "?", str(is_me),
		str(log_kind), str(log_block), str(log_vel),
		" (guessed nearest)" if guessed else "", _active_armed])
	if not _has_ball_authority():
		return
	if hitter == null or hitter_side == null:
		return
	# Iron Repulse intercepts the opponent's next real hit and slams it back down!
	if int(hitter_side) != my_side:
		if _repulse_armed and int(hitter_side) != _repulse_side and ball_node.get("vel") is Vector3:
			_repulse_armed = false
			var ov: Vector3 = ball_node.get("vel")
			var rv := Vector3(ov.x * 0.65, -6.0, -ov.z * 1.25)
			ball_node.set("vel", rv)
			ball_node.set("hitstop_left", 0.12)
			ball_node.set("tip_drop", true)
			_log_line("IRON REPULSE vel %s -> %s" % [str(ov), str(rv)])
			combo_popup.emit("IRON REPULSE!", Color(1.0, 0.78, 0.22))
			emit_signal("status_event", "IRON REPULSE slammed it back!")
			return
		# Still apply online remote client's own passives/armed actives if host tracks them!
		var rem_key := _actor_key(hitter)
		var rem_has_any: bool = _peer_armed.has(rem_key) or _peer_passives.has(rem_key)
		if not rem_has_any:
			return

	var raw_vel = ball_node.get("vel")
	if not (raw_vel is Vector3):
		return
	var vel: Vector3 = raw_vel

	# Filter out dead-ball floor bounces (Just Volleyball increments strike_seq on bounce
	# and damps XZ velocity by ~0.75x with the same hit_by / ball.down == true).
	var is_down := bool(ball_node.get("down"))
	var prev_xz := Vector2(_prev_strike_vel.x, _prev_strike_vel.z)
	var cur_xz := Vector2(vel.x, vel.z)
	var damped_bounce := false
	if hitter == _prev_strike_hitter and prev_xz.length() > 0.5 and cur_xz.length() > 0.1:
		var ratio := cur_xz.length() / prev_xz.length()
		var aligned := prev_xz.normalized().dot(cur_xz.normalized()) > 0.98
		if aligned and ratio > 0.70 and ratio < 0.80:
			damped_bounce = true
	var skip_bounce := _just_bounced or is_down or damped_bounce
	_just_bounced = false
	_prev_strike_vel = vel
	_prev_strike_hitter = hitter
	if skip_bounce:
		_log_line("strike seq=%d skipped (bounce/down=%s damped=%s)" % [seq, str(is_down), str(damped_bounce)])
		return

	var is_bot := bool(hitter.get("is_bot"))
	var touches := int(hitter.get("team_touches")) if hitter.get("team_touches") != null else 0
	var dig_w := float(ball_node.get("dig_weight")) if ball_node.get("dig_weight") != null else 0.0
	var mult := 1.0
	var notes: Array[String] = []
	var chips: Array = []
	var state := "normal"
	var fx_label := ""
	var fx_color := Color(0.55, 0.95, 0.60)
	var fx_strength := 0.0
	var countered := false

	var is_serving: bool = bool(hitter.get("serving"))
	var xz_spd: float = Vector2(vel.x, vel.z).length()
	# Never mutate, charge, or consume armed actives/buffs on a serve toss!
	if is_serving and vel.y > 2.5 and xz_spd < 6.0:
		_serve_in_flight = true
		_log_line("strike seq=%d skipped (serve toss)" % seq)
		return
	var is_block := false
	if not is_serving and int(hitter_side) == my_side:
		var kind_str := str(ball_node.get("last_hit_kind")).to_lower() if ball_node.get("last_hit_kind") != null else ""
		var bl_val = hitter.get("block_lane")
		var near_net := false
		if ball_node is Node3D:
			var bp := (ball_node as Node3D).global_position
			near_net = (absf(bp.z) <= 1.8 and bp.y >= 1.8)
		var opp_prev := (_prev_strike_hitter != null and is_instance_valid(_prev_strike_hitter) and _prev_strike_hitter.get("team_side") != null and int(_prev_strike_hitter.get("team_side")) != int(hitter_side))
		if kind_str.contains("block"):
			is_block = true
		elif touches == 0 and near_net and (opp_prev or (bl_val != null and str(bl_val) != "" and str(bl_val) != "0" and str(bl_val) != "false")):
			is_block = true

	# Touch/block-based charge scaled sharply by active strength (no passive timer CDs).
	var cd_rate: float = 10.0 / float(run_state.active_cooldown())
	if run_state.has_item("quick_draw"):
		cd_rate *= 1.25
	if run_state.has_item("underdog") and _last_you >= 0 and _last_opp >= 0 and (_last_opp - _last_you) >= 2:
		cd_rate *= 1.30
	var base_gain: float = (14.0 if is_me else 7.0) if is_block else (10.0 if is_me else 5.0)
	var charge_gain: float = base_gain * cd_rate
	run_state.add_charge(charge_gain)
	if is_block:
		notes.append("BLOCK +%d%%" % int(roundf(charge_gain)))
		chips.append(["BLOCK +%d%%" % int(roundf(charge_gain)), Color(0.35, 0.85, 1.0)])

	# Track libero link passer
	if touches == 1:
		_last_passer_is_bot = is_bot

	# Item: Double Impact (2nd+ touch attacks only — never rocket upward pops!)
	if touches >= 2 and vel.y < 2.0 and _has_passive_for(hitter, "double_impact"):
		mult *= 1.25
		ball_node.set("hitstop_left", 0.08)
		last_strike_tags.append("one_two")
		notes.append("DOUBLE IMPACT x1.25")
		chips.append(["DOUBLE IMPACT x1.25", Color(0.25, 0.85, 1.0)])

	var is_serve_hit: bool = is_serving and xz_spd >= 6.0 and vel.y < 2.5
	_serve_in_flight = is_serve_hit
	var is_local_team: bool = (int(hitter_side) == my_side)
	var is_attack: bool = (touches >= 2 and vel.y < 1.5) or is_serve_hit
	# Item: Counter-Punch (1st-touch dig charges next attack x1.30 + hitstop)
	if is_local_team and touches == 1 and dig_w > 0.1 and _has_passive_for(hitter, "counter_punch"):
		_counter_charged = true
		notes.append("Counter-Punch charged!")
		chips.append(["COUNTER READY", Color(0.45, 0.95, 0.80)])
	if is_local_team and _counter_charged and is_attack:
		_counter_charged = false
		mult *= 1.30
		ball_node.set("hitstop_left", maxf(float(ball_node.get("hitstop_left")), 0.08))
		notes.append("COUNTER x1.30")
		chips.append(["COUNTER x1.30", Color(1.0, 0.55, 0.15)])
		countered = true

	var vel_dirty := false

	# Item: Clutch Gene (trailing in score — local team attacks only, never blasts sets/passes)
	if is_local_team and is_attack and run_state.has_item("clutch_gene") and _last_you >= 0 and _last_opp >= 0 and _last_you < _last_opp:
		mult *= 1.22
		chips.append(["CLUTCH x1.22", Color(1.0, 0.40, 0.55)])

	# Item: Second Wind (rally after losing a point — local team attacks only)
	if is_local_team and is_attack and _second_wind_active:
		mult *= 1.15
		chips.append(["SECOND WIND x1.15", Color(0.45, 0.95, 0.80)])

	# Item: Spin Doctor (clean lateral curve on serves & attacks only)
	if _has_passive_for(hitter, "curve_master") and is_attack:
		var cdir := -1.0 if vel.x >= 0.0 else 1.0
		ball_node.set("curve", cdir * 2.6)
		notes.append("SPIN DOCTOR")

	# Item: Rally Fever pace boost (while active — local team attacks only)
	if is_local_team and is_attack and _rally_fever_on:
		mult *= 1.20
		notes.append("FEVER x1.20")
		chips.append(["FEVER x1.20", Color(1.0, 0.84, 0.20)])

	# Item: BFFs! strong teammate attack power boost (local bots, attacks only — never blast passes/sets!)
	if is_local_team and is_bot and is_attack and run_state.has_item("bffs"):
		mult *= 1.40
		notes.append("BFFs x1.40")
		chips.append(["BFFs x1.40", Color(0.55, 0.95, 0.60)])

	# Item: Iron Hands (bonus [Q] charge on 1st-touch dig, scaled by active cost)
	if is_local_team and touches == 1 and dig_w > 0.1 and _has_passive_for(hitter, "iron_hands"):
		var ih_gain: float = 10.0 * cd_rate
		run_state.add_charge(ih_gain)
		chips.append(["IRON HANDS +%d%%" % int(roundf(ih_gain)), Color(0.45, 0.90, 1.0)])

	# Item: Ace Hunter (real serves gain +20% power & 1.25x dive_g; capped by 1.25x serve limit)
	if is_serve_hit and _has_passive_for(hitter, "ace_hunter"):
		mult *= 1.20
		ball_node.set("dive_g", _default_dive_g * 1.25)
		notes.append("ACE HUNTER")
		chips.append(["ACE HUNTER", Color(1.0, 0.85, 0.25)])

	# Item: Paint the Line (subtle late tail-drop on attacks/serves)
	if is_attack and _has_passive_for(hitter, "paint_corner"):
		ball_node.set("tip_drop", true)
		notes.append("PAINT THE LINE")

	# Item: Glass Cannon (+28% attack while tied or ahead)
	if is_local_team and is_attack and run_state.has_item("glass_cannon") and _last_you >= 0 and _last_opp >= 0 and _last_you >= _last_opp:
		mult *= 1.28
		chips.append(["GLASS CANNON x1.28", Color(1.0, 0.35, 0.35)])

	# Item: Underdog (+28% attack while trailing by 2+)
	if is_local_team and is_attack and run_state.has_item("underdog") and _last_you >= 0 and _last_opp >= 0 and (_last_opp - _last_you) >= 2:
		mult *= 1.28
		chips.append(["UNDERDOG x1.28", Color(0.45, 0.95, 0.65)])

	# Item: Sky Hook (+16% airborne attack + hitstop)
	if is_me and is_attack and run_state.has_item("sky_hook") and hitter is CharacterBody3D and not (hitter as CharacterBody3D).is_on_floor():
		mult *= 1.16
		ball_node.set("hitstop_left", maxf(float(ball_node.get("hitstop_left")), 0.05))
		chips.append(["SKY HOOK x1.16", Color(0.45, 0.85, 1.0)])

	# Item: Whiplash (sharp opposite curve on attacks/serves)
	if is_attack and _has_passive_for(hitter, "whiplash"):
		var wdir := -1.0 if vel.x >= 0.0 else 1.0
		ball_node.set("curve", wdir * 3.8)
		notes.append("WHIPLASH")

	# Item: First Blood (+25% on 0-0 opening point or match point)
	var tgt_pts: int = run_state.target_points()
	var is_first_or_mp: bool = (_last_you == 0 and _last_opp == 0) or (_last_you >= tgt_pts - 1) or (_last_opp >= tgt_pts - 1)
	if is_local_team and is_attack and run_state.has_item("first_blood") and is_first_or_mp:
		mult *= 1.25
		chips.append(["FIRST BLOOD x1.25", Color(1.0, 0.50, 0.30)])

	# Item: Tempo Lock (teammate spike right after your touch hits +22%)
	if is_local_team and is_bot and is_attack and _last_hitter_was_me and run_state.has_item("tempo_lock"):
		mult *= 1.22
		ball_node.set("hitstop_left", maxf(float(ball_node.get("hitstop_left")), 0.07))
		chips.append(["TEMPO LOCK x1.22", Color(0.95, 0.72, 1.0)])

	# Item: Momentum Engine (+10% per consecutive point won, up to +30%)
	if is_local_team and is_attack and _win_streak > 0 and run_state.has_item("momentum_engine"):
		var m_stacks := mini(_win_streak, 3)
		var m_mult := 1.0 + 0.10 * float(m_stacks)
		mult *= m_mult
		chips.append(["MOMENTUM x%.2f" % m_mult, Color(1.0, 0.78, 0.18)])

	_last_hitter_was_me = is_me

	# Active: Minus Tempo — chosen hitter's next real attack ends slowmo and slams x1.35!
	if is_local_team and is_attack and _minus_tempo_timer > 0.0:
		_minus_tempo_bot = null
		_minus_tempo_timer = 0.0
		_minus_tempo_jumped = false
		if _slowmo_timer > 0.0:
			_slowmo_timer = 0.0
			Engine.time_scale = 1.0
		mult *= 1.35
		ball_node.set("hitstop_left", maxf(float(ball_node.get("hitstop_left")), 0.10))
		notes.append("MINUS TEMPO FINISH x1.35!")
		chips.append(["MINUS TEMPO x1.35", Color(1.0, 0.82, 0.22)])
		fx_label = "MINUS TEMPO!"
		fx_color = Color(1.0, 0.82, 0.22)
		fx_strength = 1.25

	# Style bonus (attacks only so passes/sets stay clean)
	if is_me and is_attack and run_state.current_style == "Sky King":
		mult *= 1.18
	elif is_me and run_state.current_style == "Server Specialist" and hitter.get("serving") == true:
		mult *= 1.28

	var before_vel: Vector3 = vel
	var before_curve = ball_node.get("curve")
	var before_dive_g = ball_node.get("dive_g")
	var active_applied := false

	# Armed Active Abilities (local OR remote peer tracked by host)
	var hitter_key := _actor_key(hitter)
	var armed_for_hitter: String = _active_armed if is_me else str(_peer_armed.get(hitter_key, ""))
	if armed_for_hitter == "railgun":
		mult *= 1.40
		vel.y -= 2.0
		ball_node.set("tip_drop", true)
		ball_node.set("hitstop_left", 0.14)
		if is_me:
			_active_armed = ""
		else:
			_peer_armed.erase(hitter_key)
		active_applied = true
		notes.append("RAILGUN x1.40!")
		state = "block_breaker"
		fx_label = "RAILGUN!"
		fx_color = Color(1.0, 0.18, 0.28)
		fx_strength = 1.6
	elif armed_for_hitter == "knuckle_chaos":
		ball_node.set("float_serve", true)
		ball_node.set("curve", 6.5)
		_knuckle_timer = 2.0
		_knuckle_phase = 0.0
		if is_me:
			_active_armed = ""
		else:
			_peer_armed.erase(hitter_key)
		active_applied = true
		notes.append("KNUCKLE CHAOS!")
		state = "curve"
		fx_label = "KNUCKLE CHAOS!"
		fx_color = Color(0.85, 0.20, 1.0)
		fx_strength = 1.1
	elif armed_for_hitter == "phantom_cross" and is_attack:
		if is_me:
			_active_armed = ""
		else:
			_peer_armed.erase(hitter_key)
		mult *= 1.25
		var pdir := -1.0 if vel.x >= 0.0 else 1.0
		ball_node.set("curve", pdir * 2.4)
		ball_node.set("hitstop_left", maxf(float(ball_node.get("hitstop_left")), 0.08))
		_phantom_timer = 0.25
		_phantom_curve = -pdir * 4.5
		active_applied = true
		notes.append("PHANTOM CROSS!")
		state = "curve"
		fx_label = "PHANTOM CROSS!"
		fx_color = Color(0.95, 0.35, 0.85)
		fx_strength = 1.25
	elif armed_for_hitter == "tractor_pull":
		# Touch-triggered rescue set: redirects the touched ball strictly inbounds to front-center.
		if is_me:
			_active_armed = ""
		else:
			_peer_armed.erase(hitter_key)
		if ball_node is Node3D:
			var bp: Vector3 = (ball_node as Node3D).global_position
			var hs := int(hitter_side) if hitter_side != null else my_side
			var tx := clampf(bp.x * 0.35, -3.2, 3.2)
			var tz := 1.8 if hs >= 0 else -1.8
			var horiz := Vector2(tx - bp.x, tz - bp.z)
			var dist := horiz.length()
			var pull_xz := (horiz.normalized() * clampf(dist * 1.8, 1.5, 9.0)) if dist > 0.2 else Vector2.ZERO
			vel = Vector3(pull_xz.x, clampf(vel.y, 7.2, 9.2), pull_xz.y)
			vel_dirty = true
			active_applied = true
			notes.append("TRACTOR PULL!")
			state = "normal"
			fx_label = "TRACTOR PULL!"
			fx_color = Color(0.25, 0.85, 1.0)
			fx_strength = 0.9
	elif armed_for_hitter == "time_freeze_set":
		# Touch-triggered hang-time set: triggers slowmo + low gravity on actual contact!
		if is_me:
			_active_armed = ""
		else:
			_peer_armed.erase(hitter_key)
		Engine.time_scale = 0.45
		_slowmo_timer = 0.9
		_zero_g_pending = true
		_zero_g_timer = 3.0
		ball_node.set("dive_g", 0.25)
		vel = Vector3(vel.x * 0.25, maxf(vel.y, 4.2), vel.z * 0.25)
		vel_dirty = true
		active_applied = true
		notes.append("TIME-FREEZE SET!")
		state = "zero_g"
		fx_label = "TIME-FREEZE!"
		fx_color = Color(0.55, 0.85, 1.0)
		fx_strength = 1.0

	# Item: Slam Dunk (steep kill angle that still clears the net)
	var slam: bool = _has_passive_for(hitter, "slam_dunk") and vel.y < 1.5 and touches >= 2
	if slam:
		ball_node.set("tip_drop", true)
		ball_node.set("dive_g", _default_dive_g * 1.45)
		vel.y = maxf(vel.y - 2.5, -18.5)
		notes.append("SLAM DUNK")
		if state == "normal":
			state = "meteor"
			fx_label = "SLAM DUNK!"
			fx_color = Color(1.0, 0.40, 0.05)
			fx_strength = 1.25

	# Hard multiplier cap prevents runaway stacking across passives + active + style.
	# Cap serves slightly tighter (1.25x) so calibrated serve arcs don't sail out past the baseline.
	mult = minf(mult, 1.25 if is_serve_hit else MAX_STRIKE_MULT)

	if absf(mult - 1.0) > 0.01:
		var out_vel: Vector3 = vel * mult
		if out_vel.length() > MAX_BALL_SPEED:
			out_vel = out_vel.normalized() * MAX_BALL_SPEED
		ball_node.set("vel", out_vel)
	elif slam or vel_dirty:
		if vel.length() > MAX_BALL_SPEED:
			vel = vel.normalized() * MAX_BALL_SPEED
		ball_node.set("vel", vel)

	if active_applied or slam or vel_dirty or absf(mult - 1.0) > 0.01:
		_pending_apply = {
			"seq": seq, "frames": 3,
			"vel": ball_node.get("vel"),
			"curve": ball_node.get("curve"),
			"dive_g": ball_node.get("dive_g"),
		}
	else:
		_pending_apply = {}
	if active_applied or slam:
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
		if k == "curve" and _knuckle_timer > 0.0:
			continue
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


## Real ball-to-player magnet pull for falling balls on your side within 5m.
func _has_ball_authority() -> bool:
	if net_sync != null and is_instance_valid(net_sync) and net_sync.has_method("has_ball_authority"):
		return bool(net_sync.has_ball_authority(ball_node))
	if ball_node != null and is_instance_valid(ball_node):
		if bool(ball_node.get("net_puppet")) or bool(ball_node.get("remote_driven")):
			return false
	return true


func _is_user_bumping_or_setting(lp: Node) -> bool:
	# Only while grounded (not mid-air spiking).
	if lp is Node3D and (lp as Node3D).global_position.y > 1.2:
		return false
	var cs = lp.get("contact_state")
	if cs != null and int(cs) != 0:
		return true
	var ht = lp.get("hold_time")
	if ht != null and float(ht) > 0.0:
		return true
	if lp.get("claiming") == true:
		return true
	for act in InputMap.get_actions():
		var low := String(act).to_lower()
		if low.contains("bump") or low.contains("set") or low.contains("dig") or low.contains("pass") or low.contains("receive"):
			if Input.is_action_pressed(act):
				return true
	return false


func _tick_magnet_hands(delta: float) -> void:
	if not _has_ball_authority():
		return
	if run_state == null or not run_state.has_item("magnet_hands"):
		return
	if ball_node == null or not is_instance_valid(ball_node) or not (ball_node is Node3D):
		return
	if local_player == null or not is_instance_valid(local_player) or not (local_player is Node3D):
		return
	if not _is_user_bumping_or_setting(local_player):
		return
	if bool(ball_node.get("frozen")) or bool(ball_node.get("serve_held")) or bool(ball_node.get("down")):
		return
	var vel = ball_node.get("vel")
	if not (vel is Vector3):
		return
	var v: Vector3 = vel
	if v.y > 0.5:
		return
	var bp: Vector3 = (ball_node as Node3D).global_position
	var pp: Vector3 = (local_player as Node3D).global_position
	var my_side := int(local_player.get("team_side")) if local_player.get("team_side") != null else 1
	if not _is_ball_on_side(my_side):
		return
	var target: Vector3 = pp + Vector3(0, 1.5, 0)
	var dist := bp.distance_to(target)
	if dist > 0.4 and dist <= 5.0:
		var pull_dir := (target - bp).normalized()
		v += pull_dir * (10.0 * delta)
		ball_node.set("vel", v)


func _on_ball_bounced(_a = null, _b = null) -> void:
	_just_bounced = true
	_serve_in_flight = false
	_zero_g_pending = false
	_zero_g_timer = 0.0
	_knuckle_timer = 0.0
	_ghost_touch_used = false
	if ball_node != null and is_instance_valid(ball_node):
		ball_node.set("dive_g", _default_dive_g)
		ball_node.set("tip_drop", false)
		ball_node.set("float_serve", false)
		ball_node.set("curve", 0.0)
		if _powered_strength > 0.0 and ball_node is Node3D:
			powered_bounce.emit(ball_node.global_position, _powered_color, _powered_strength)
	_powered_strength = 0.0
	ball_state_changed.emit("normal")
	if _rally_fever_on:
		ball_state_changed.emit("rally_end")
		_rally_fever_on = false
		_restore_buffs()
	_rally_fever_on = false
	if ball_node != null and is_instance_valid(ball_node) and ball_node.get("cross_seq") != null:
		_fever_base_cross = int(ball_node.get("cross_seq"))
	_last_passer_is_bot = false


func _on_ball_net_hit(_a = null, _b = null) -> void:
	pass


func trigger_active_ability() -> String:
	if run_state == null:
		return ""
	if run_state.active_charge < 100.0:
		return "Active not ready (%d%%)" % int(run_state.active_charge)

	var ability: String = run_state.active_ability_id
	_log_line("trigger_active_ability id=%s in_match=%s ball=%s authority=%s" % [
		ability, str(main_node != null), str(ball_node != null), str(_has_ball_authority())])
	if not _has_ball_authority():
		run_state.active_charge = 0.0
		if net_sync != null and is_instance_valid(net_sync):
			var aname := str(local_player.name) if local_player != null and is_instance_valid(local_player) else ""
			net_sync.send_active_request(ability, aname)
		_announce_active(ability)
		return "Requested %s (sent to host)" % run_state.active_ability_name
	run_state.active_charge = 0.0
	var exec_msg := _execute_active(ability, local_player, true)
	if exec_msg.begins_with("WAIT:"):
		run_state.active_charge = 100.0
		return exec_msg.substr(5).strip_edges()
	_announce_active(ability)
	return exec_msg


## Register a remote Steam client's drafted passive so host applies it on their hits.
func register_peer_passive(peer_key: String, item_id: String) -> void:
	if peer_key == "" or item_id == "":
		return
	if not _peer_passives.has(peer_key):
		_peer_passives[peer_key] = []
	var arr: Array = _peer_passives[peer_key]
	if not arr.has(item_id):
		arr.append(item_id)


func _actor_key(actor: Node) -> String:
	return str(actor.name) if actor != null and is_instance_valid(actor) else ""


func _has_passive_for(actor: Node, item_id: String) -> bool:
	if actor == local_player:
		return run_state != null and run_state.has_item(item_id)
	var key := _actor_key(actor)
	if _peer_passives.has(key):
		return (_peer_passives[key] as Array).has(item_id)
	# Local/offline CPU teammates share the local team's passive pool
	if local_player != null and is_instance_valid(local_player) and actor != null and is_instance_valid(actor):
		if int(actor.get("team_side")) == int(local_player.get("team_side")) and bool(actor.get("is_bot")):
			return run_state != null and run_state.has_item(item_id)
	return false


func _is_ball_live() -> bool:
	if ball_node == null or not is_instance_valid(ball_node):
		return false
	return not bool(ball_node.get("frozen")) and not bool(ball_node.get("serve_held")) and not bool(ball_node.get("down"))


func _is_ball_on_side(side: int) -> bool:
	if ball_node == null or not is_instance_valid(ball_node) or not (ball_node is Node3D):
		return false
	var bz := (ball_node as Node3D).global_position.z
	return bz >= -0.15 if side >= 0 else bz <= 0.15


func _execute_active(ability: String, actor: Node, is_local: bool) -> String:
	if actor == null or not is_instance_valid(actor):
		actor = _find_local_player()
	var akey := _actor_key(actor)
	var aside := int(actor.get("team_side")) if actor != null and actor.get("team_side") != null else 1
	match ability:
		"flash_step":
			if not _is_ball_live():
				return "WAIT: Ball not in play"
			if actor is Node3D and is_instance_valid(actor) and ball_node is Node3D and is_instance_valid(ball_node):
				var lp := actor as Node3D
				var dest: Vector3 = (ball_node as Node3D).global_position
				var pred_valid = ball_node.get("predicted_landing_valid")
				var pred = ball_node.get("predicted_landing")
				if pred_valid == true and pred is Vector3:
					dest = pred
				var clamped_x := clampf(dest.x, -5.8, 5.8)
				var clamped_z := clampf(dest.z, 0.8, 10.5) if aside >= 0 else clampf(dest.z, -10.5, -0.8)
				var before_p := lp.global_position
				lp.global_position = Vector3(clamped_x, before_p.y, clamped_z)
				if lp is CharacterBody3D:
					(lp as CharacterBody3D).velocity.y = maxf((lp as CharacterBody3D).velocity.y, 6.0)
				_log_line("FLASH STEP %s -> %s" % [str(before_p), str(lp.global_position)])
				return "FLASH STEP!"
			return "FLASH STEP (no match)"
		"tractor_pull":
			if is_local:
				_active_armed = "tractor_pull"
			elif akey != "":
				_peer_armed[akey] = "tractor_pull"
			return "TRACTOR PULL armed for next touch!"
		"time_freeze_set":
			if is_local:
				_active_armed = "time_freeze_set"
			elif akey != "":
				_peer_armed[akey] = "time_freeze_set"
			return "TIME-FREEZE SET armed for next touch!"
		"railgun":
			if is_local:
				_active_armed = "railgun"
			elif akey != "":
				_peer_armed[akey] = "railgun"
			return "RAILGUN armed for next spike!"
		"knuckle_chaos":
			if is_local:
				_active_armed = "knuckle_chaos"
			elif akey != "":
				_peer_armed[akey] = "knuckle_chaos"
			return "KNUCKLE CHAOS armed for next hit!"
		"phantom_cross":
			if is_local:
				_active_armed = "phantom_cross"
			elif akey != "":
				_peer_armed[akey] = "phantom_cross"
			return "PHANTOM CROSS armed for next attack!"
		"brick_wall":
			_repulse_armed = true
			_repulse_side = aside
			return "IRON REPULSE armed for next opponent hit!"
		"sky_walk":
			if actor is CharacterBody3D and is_instance_valid(actor):
				var sw := actor as CharacterBody3D
				var fwd := -sw.global_transform.basis.z
				fwd.y = 0.0
				if fwd.length() > 0.1:
					fwd = fwd.normalized() * 5.5
				sw.velocity.y = maxf(sw.velocity.y, 9.5)
				sw.velocity.x += fwd.x
				sw.velocity.z += fwd.z
			return "AIR STEP!"
		"boom_jump":
			if actor != null and is_instance_valid(actor):
				var cap_before = actor.get("jump_charge_cap")
				actor.set("jump_charge_cap", 1.65)
				if actor is CharacterBody3D:
					var vy_before: float = actor.velocity.y
					if is_local:
						_boom_vy = maxf(vy_before, 12.5)
						_boom_frames = 5
					actor.velocity.y = maxf(vy_before, 12.5)
					_log_line("BOOM JUMP vel.y %.2f -> %.2f | jump_charge_cap %s -> %s" % [
						vy_before, actor.velocity.y, str(cap_before), str(actor.get("jump_charge_cap"))])
			else:
				_log_line("BOOM JUMP: no actor found")
			if is_local:
				_active_timer = 2.0
				_active_armed = "boom_jump"
			return "BOOM JUMP!"
		_:
			if is_local:
				_active_armed = "railgun"
			elif akey != "":
				_peer_armed[akey] = "railgun"
			return "RAILGUN armed for next spike!"


func _trigger_minus_tempo(requester: Node = null) -> String:
	_refresh_team_players()
	var req := requester if requester != null and is_instance_valid(requester) else local_player
	var req_side := int(req.get("team_side")) if req != null and req.get("team_side") != null else 1
	# Pick the teammate closest to the ball (or closest to the net if no ball).
	var hitter: Node = req
	var best_d := INF
	var ref_pos: Vector3 = (ball_node as Node3D).global_position if ball_node is Node3D and is_instance_valid(ball_node) else Vector3.ZERO
	for p in _all_players():
		if not is_instance_valid(p) or not (p is Node3D):
			continue
		if int(p.get("team_side")) != req_side:
			continue
		var d: float = (p as Node3D).global_position.distance_to(ref_pos) if ball_node is Node3D else absf((p as Node3D).global_position.z)
		if d < best_d:
			best_d = d
			hitter = p
	# Slow everyone else down via Engine.time_scale while compensating the closest hitter in real time.
	Engine.time_scale = 0.45
	_slowmo_timer = 1.4
	_minus_tempo_bot = hitter
	_minus_tempo_timer = 1.4
	_minus_tempo_jumped = false
	if hitter != null and is_instance_valid(hitter):
		hitter.set("stamina_unlimited", true)
		hitter.set("stamina", 100.0)
	_log_line("MINUS TEMPO slowmo 0.45x (1.4s) except %s" % [str(hitter.name) if hitter != null else "none"])
	return "MINUS TEMPO! (%s normal speed)" % [str(hitter.name) if hitter != null else "you"]


func _tick_minus_tempo_bot(delta: float = 0.0) -> void:
	if _minus_tempo_bot == null or not is_instance_valid(_minus_tempo_bot):
		return
	if Engine.time_scale >= 0.99 or delta <= 0.0:
		return
	if not (_minus_tempo_bot is CharacterBody3D):
		return
	# Compensate horizontal movement so the closest hitter moves at ~1.0x real-time speed
	# while the rest of the court runs at Engine.time_scale (0.45x).
	var h := _minus_tempo_bot as CharacterBody3D
	var extra_scale := (1.0 / maxf(Engine.time_scale, 0.10)) - 1.0
	var step := Vector3(h.velocity.x, 0.0, h.velocity.z) * (delta * extra_scale)
	var np := h.global_position + step
	var side := int(h.get("team_side")) if h.get("team_side") != null else 1
	np.x = clampf(np.x, -5.8, 5.8)
	np.z = clampf(np.z, 0.8, 10.5) if side >= 0 else clampf(np.z, -10.5, -0.8)
	h.global_position = np


## Host-side handler for a remote Steam client's [Q] active request (supports all 9 actives).
func trigger_remote_active(ability_id: String, actor_name: String = "") -> String:
	if not _has_ball_authority():
		return "ignored (no authority)"
	var actor: Node = null
	if actor_name != "":
		for p in _all_players():
			if str(p.name) == actor_name:
				actor = p
				break
	if actor == null:
		for p in _all_players():
			if p != local_player and not bool(p.get("is_bot")):
				actor = p
				break
	_log_line("trigger_remote_active id=%s actor=%s" % [ability_id, str(actor.name) if actor != null else "null"])
	return _execute_active(ability_id, actor, false)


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
	for p in _team_players:
		if not is_instance_valid(p):
			continue
		var is_me: bool = (p == local_player)
		var is_bot: bool = bool(p.get("is_bot"))
		var unlimited: bool = _rally_fever_on or (has_bffs and is_bot)
		var cap := 1.0
		# Never raise jump_charge_cap on CPU bots — it throws off stock AI timing under sets.
		if not is_bot:
			if unlimited:
				cap = 1.35
			elif is_me and _active_armed == "boom_jump":
				cap = 1.65
			elif is_me and run_state != null and run_state.current_style == "Sky King":
				cap = 1.25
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
			_ghost_touch_used = false
			_serve_in_flight = false
			# Always reset Rally Fever after every point (cross_seq is monotonic across the match).
			if _rally_fever_on:
				ball_state_changed.emit("rally_end")
				_rally_fever_on = false
				_restore_buffs()
			if ball_node != null and is_instance_valid(ball_node) and ball_node.get("cross_seq") != null:
				_fever_base_cross = int(ball_node.get("cross_seq"))
			if you > prev_you and run_state != null:
				var pt_rate: float = 10.0 / float(run_state.active_cooldown())
				if run_state.has_item("quick_draw"):
					pt_rate *= 1.25
				if run_state.has_item("underdog") and (_last_opp - _last_you) >= 2:
					pt_rate *= 1.30
				run_state.add_charge(15.0 * pt_rate)
				_win_streak = mini(_win_streak + 1, 3)
				if run_state.has_item("adrenaline"):
					run_state.add_charge(10.0 * pt_rate)
					_adrenaline_timer = 3.5
				_second_wind_active = false
			elif opp > prev_opp and run_state != null:
				_win_streak = 0
				_second_wind_active = run_state.has_item("second_wind")
			if you == 0 and opp == 0:
				_round_lock = false
			else:
				_check_round_end(you, opp)
	elif you == 0 and opp == 0:
		_round_lock = false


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
