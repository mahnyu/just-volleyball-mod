extends CanvasLayer
## Victory Blaster: spawns after you win a match so you can shoot & launch the other players.
## Purely celebratory post-match overlay — never touches live match play or the ball.

const HIT_LABELS := ["BOOM!", "KO!", "BLASTED!", "OBLITERATED!", "YEET!"]

var hook_engine: Node
var vfx: Node
var active := false
var shots := 0
var hits := 0

var _mouse := Vector2.ZERO
var _muzzle_pos := Vector2.ZERO
var _flash_timer := 0.0
var _hitmarker_timer := 0.0
var _recoil := 0.0
var _beam_life := 0.0
var _beam_from := Vector2.ZERO
var _beam_to := Vector2.ZERO
var _beam_hit := false
var _bursts: Array = []   ## Array of Dict: {pos, age, max_age, color, hit, label}
var _flung: Array = []    ## Array of Dict: {node, vel, spin, age}
var _hidden_ui: Array = []  ## Built-in victory/end-screen nodes temporarily hidden while blasting
var _suppress_timer := 0.0
var _rng := RandomNumberGenerator.new()

var _canvas: Control
var _pill: PanelContainer
var _info_lbl: Label


func _ready() -> void:
	layer = 125
	visible = false
	_rng.randomize()

	_canvas = Control.new()
	_canvas.name = "VictoryGunCanvas"
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_on_draw_canvas)
	add_child(_canvas)

	_pill = PanelContainer.new()
	_pill.anchor_left = 0.5
	_pill.anchor_right = 0.5
	_pill.anchor_top = 0.0
	_pill.anchor_bottom = 0.0
	_pill.offset_left = -260.0
	_pill.offset_right = 260.0
	_pill.offset_top = 18.0
	_pill.offset_bottom = 62.0
	_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.12, 0.88)
	sb.border_color = Color(1.0, 0.35, 0.25, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(999)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	_pill.add_theme_stylebox_override("panel", sb)
	add_child(_pill)

	_info_lbl = Label.new()
	_info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_info_lbl.add_theme_font_size_override("font_size", 16)
	_info_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.80))
	_pill.add_child(_info_lbl)
	_update_label()


func activate() -> void:
	active = true
	visible = true
	shots = 0
	hits = 0
	_bursts.clear()
	_flung.clear()
	_hidden_ui.clear()
	_suppress_timer = 3.0
	_flash_timer = 0.0
	_hitmarker_timer = 0.0
	_beam_life = 0.0
	_recoil = 0.0
	_mouse = _canvas.get_viewport_rect().size * 0.5
	get_tree().paused = false
	_suppress_victory_screens()
	_update_label()


func deactivate() -> void:
	active = false
	visible = false
	_suppress_timer = 0.0
	_bursts.clear()
	_flung.clear()
	_beam_life = 0.0
	_flash_timer = 0.0
	_hitmarker_timer = 0.0
	for n in _hidden_ui:
		if n != null and is_instance_valid(n) and n is CanvasItem:
			(n as CanvasItem).visible = true
	_hidden_ui.clear()


func _suppress_victory_screens() -> void:
	if get_tree() != null:
		get_tree().paused = false
	if hook_engine == null or not is_instance_valid(hook_engine):
		return
	var main_node = hook_engine.get("main_node")
	if main_node == null or not is_instance_valid(main_node):
		return
	var ball = hook_engine.get("ball_node")
	if ball != null and is_instance_valid(ball) and ball.get("frozen") != null:
		ball.set("frozen", true)
	var ui := (main_node as Node).get_node_or_null("UiLayer")
	if ui == null:
		return
	for child in ui.get_children():
		if not (child is CanvasItem):
			continue
		var ci := child as CanvasItem
		if not ci.visible:
			continue
		var nm := str(child.name).to_lower()
		if nm == "hud" or nm.begins_with("jvrl"):
			continue
		if nm.contains("win") or nm.contains("victory") or nm.contains("result") or nm.contains("end") or nm.contains("over") or nm.contains("summary") or nm.contains("post") or nm.contains("match") or nm.contains("modal") or nm.contains("dialog"):
			ci.visible = false
			_hidden_ui.append(ci)


func _update_label() -> void:
	if _info_lbl != null:
		_info_lbl.text = "VICTORY BLASTER  ·  CLICK TO SHOOT  ·  HITS %d / %d  ·  ESC CLOSE" % [hits, shots]


func _input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseMotion:
		_mouse = (event as InputEventMouseMotion).position
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			deactivate()
			return
	if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		# Don't block clicks on the bottom launcher bar buttons.
		var vp_h := _canvas.get_viewport_rect().size.y
		if (event as InputEventMouseButton).position.y >= vp_h - 105.0:
			return
		fire_at((event as InputEventMouseButton).position)


func _process(delta: float) -> void:
	if not active:
		return
	if _suppress_timer > 0.0:
		_suppress_timer = maxf(0.0, _suppress_timer - delta)
		_suppress_victory_screens()
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
	if _hitmarker_timer > 0.0:
		_hitmarker_timer = maxf(0.0, _hitmarker_timer - delta)
	if _beam_life > 0.0:
		_beam_life = maxf(0.0, _beam_life - delta)
	_recoil = lerpf(_recoil, 0.0, minf(1.0, delta * 14.0))

	# Advance burst rings / spark pops.
	var alive_bursts: Array = []
	for b in _bursts:
		b["age"] = float(b["age"]) + delta
		if float(b["age"]) < float(b["max_age"]):
			alive_bursts.append(b)
	_bursts = alive_bursts

	# Launch & tumble hit opponents for a short satisfying ragdoll knockback.
	var alive_flung: Array = []
	for f in _flung:
		var node: Node3D = f["node"] as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var age: float = float(f["age"]) + delta
		f["age"] = age
		if age < 1.8:
			var vel: Vector3 = f["vel"]
			vel.y -= 18.0 * delta
			f["vel"] = vel
			node.global_position += vel * delta
			var spin: Vector3 = f["spin"]
			node.rotation += spin * delta
			alive_flung.append(f)
	_flung = alive_flung

	if _canvas != null:
		_canvas.queue_redraw()


func fire_at(screen_pos: Vector2) -> Dictionary:
	shots += 1
	_mouse = screen_pos
	var vp_size := _canvas.get_viewport_rect().size
	_muzzle_pos = Vector2(vp_size.x - 150.0, vp_size.y - 125.0)
	_beam_from = _muzzle_pos
	_beam_to = screen_pos
	_beam_life = 0.14
	_flash_timer = 0.09
	_recoil = 24.0

	var target := _find_opponent_under_cursor(screen_pos)
	var hit_ok := (target != null)
	_beam_hit = hit_ok
	if hit_ok:
		hits += 1
		_hitmarker_timer = 0.28
		var label: String = HIT_LABELS[_rng.randi_range(0, HIT_LABELS.size() - 1)]
		_launch_opponent(target, screen_pos)
		_bursts.append({
			"pos": screen_pos,
			"age": 0.0,
			"max_age": 0.45,
			"color": Color(1.0, 0.28, 0.18),
			"hit": true,
			"label": label
		})
		if vfx != null and vfx.has_method("combo_chip"):
			vfx.combo_chip(label, Color(1.0, 0.35, 0.20))
	else:
		_bursts.append({
			"pos": screen_pos,
			"age": 0.0,
			"max_age": 0.25,
			"color": Color(1.0, 0.85, 0.35),
			"hit": false,
			"label": ""
		})

	_update_label()
	if _canvas != null:
		_canvas.queue_redraw()
	return {"hit": hit_ok, "shots": shots, "hits": hits, "target": str(target.name) if target != null else ""}


func _find_opponent_under_cursor(screen_pos: Vector2) -> Node3D:
	if hook_engine == null or not is_instance_valid(hook_engine):
		return null
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or not is_instance_valid(cam):
		return null
	var ray_o := cam.project_ray_origin(screen_pos)
	var ray_d := cam.project_ray_normal(screen_pos)
	var my_side := 1
	var lp = hook_engine.get("local_player")
	if lp != null and is_instance_valid(lp) and lp.get("team_side") != null:
		my_side = int(lp.get("team_side"))

	var best: Node3D = null
	var best_dist := 1.45  # Generous hit radius so shooting opponents feels snappy.
	var players: Array = hook_engine._all_players() if hook_engine.has_method("_all_players") else []
	for p in players:
		if not (p is Node3D) or not is_instance_valid(p):
			continue
		var ps = p.get("team_side")
		if ps == null or int(ps) == my_side:
			continue
		var center: Vector3 = (p as Node3D).global_position + Vector3(0.0, 1.0, 0.0)
		var to_p := center - ray_o
		var t := to_p.dot(ray_d)
		if t <= 0.0:
			continue
		var closest := ray_o + ray_d * t
		var d := closest.distance_to(center)
		if d < best_dist:
			best_dist = d
			best = p as Node3D
	return best


func _launch_opponent(target: Node3D, screen_pos: Vector2) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var dir := Vector3(0.0, 0.6, -1.0)
	if cam != null and is_instance_valid(cam):
		dir = cam.project_ray_normal(screen_pos)
	var vel := dir.normalized() * 20.0 + Vector3(_rng.randf_range(-4.0, 4.0), 11.5, _rng.randf_range(-2.0, 2.0))
	if target is CharacterBody3D:
		(target as CharacterBody3D).velocity = vel
	var spin := Vector3(_rng.randf_range(-10.0, 10.0), _rng.randf_range(-8.0, 8.0), _rng.randf_range(-12.0, 12.0))
	# Refresh existing entry if already flying so multi-shots juggle them!
	for f in _flung:
		if f["node"] == target:
			f["vel"] = vel
			f["spin"] = spin
			f["age"] = 0.0
			return
	_flung.append({"node": target, "vel": vel, "spin": spin, "age": 0.0})


func _on_draw_canvas() -> void:
	if not active or _canvas == null:
		return
	var vp := _canvas.get_viewport_rect().size

	# Brief subtle screen flash on shot.
	if _flash_timer > 0.0:
		var fa := (_flash_timer / 0.09) * 0.14
		_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(1.0, 0.72, 0.35, fa), true)

	# Laser / tracer beam.
	if _beam_life > 0.0:
		var t := _beam_life / 0.14
		var bcol := Color(1.0, 0.25, 0.20, t) if _beam_hit else Color(1.0, 0.90, 0.42, t)
		_canvas.draw_line(_beam_from, _beam_to, bcol * Color(1, 1, 1, 0.45), 14.0 * t, true)
		_canvas.draw_line(_beam_from, _beam_to, Color(1.0, 1.0, 1.0, t), 4.0 * t, true)

	# Impact rings & sparks.
	for b in _bursts:
		var p: Vector2 = b["pos"]
		var prog: float = float(b["age"]) / float(b["max_age"])
		var col: Color = b["color"]
		var alpha := 1.0 - prog
		var rad := (14.0 + prog * (90.0 if bool(b["hit"]) else 36.0))
		_canvas.draw_arc(p, rad, 0.0, TAU, 28, Color(col.r, col.g, col.b, alpha), 4.0 * alpha + 1.0, true)
		var rays := 10 if bool(b["hit"]) else 6
		for i in range(rays):
			var ang := (TAU / float(rays)) * float(i) + prog * 1.4
			var r0 := rad * 0.45
			var r1 := rad * 1.25
			_canvas.draw_line(p + Vector2(cos(ang), sin(ang)) * r0, p + Vector2(cos(ang), sin(ang)) * r1, Color(1.0, 0.95, 0.65, alpha), 3.0 * alpha + 1.0, true)

	# Stylized bottom-right blaster silhouette (tilts toward cursor + kicks back on fire).
	var gun_anchor := Vector2(vp.x - 135.0, vp.y - 92.0)
	var aim_dir := (_mouse - gun_anchor).normalized()
	if aim_dir.length_squared() < 0.01:
		aim_dir = Vector2(-0.7, -0.7).normalized()
	var back := -aim_dir * _recoil
	var tip := gun_anchor + aim_dir * 86.0 + back
	var perp := Vector2(-aim_dir.y, aim_dir.x)
	var body_pts := PackedVector2Array([
		gun_anchor - perp * 16.0 + back,
		tip - perp * 9.0,
		tip + perp * 9.0,
		gun_anchor + perp * 16.0 + back
	])
	_canvas.draw_colored_polygon(body_pts, Color(0.14, 0.16, 0.24, 0.96))
	_canvas.draw_polyline(PackedVector2Array([body_pts[0], body_pts[1], body_pts[2], body_pts[3], body_pts[0]]), Color(1.0, 0.38, 0.26, 0.95), 2.5, true)
	# Glowing barrel core.
	_canvas.draw_line(gun_anchor + aim_dir * 18.0 + back, tip - aim_dir * 4.0, Color(1.0, 0.45, 0.22, 0.9), 5.0, true)
	# Muzzle flash.
	if _flash_timer > 0.0:
		var mf := (_flash_timer / 0.09)
		_canvas.draw_circle(tip, 28.0 * mf, Color(1.0, 0.85, 0.35, 0.85 * mf))
		_canvas.draw_circle(tip, 14.0 * mf, Color(1.0, 1.0, 1.0, mf))

	# Crosshair reticle at mouse cursor.
	var rcol := Color(1.0, 0.30, 0.22, 0.95) if _hitmarker_timer > 0.0 else Color(1.0, 0.95, 0.82, 0.95)
	_canvas.draw_arc(_mouse, 16.0, 0.0, TAU, 24, rcol, 2.0, true)
	_canvas.draw_line(_mouse + Vector2(-24, 0), _mouse + Vector2(-9, 0), rcol, 2.0, true)
	_canvas.draw_line(_mouse + Vector2(9, 0), _mouse + Vector2(24, 0), rcol, 2.0, true)
	_canvas.draw_line(_mouse + Vector2(0, -24), _mouse + Vector2(0, -9), rcol, 2.0, true)
	_canvas.draw_line(_mouse + Vector2(0, 9), _mouse + Vector2(0, 24), rcol, 2.0, true)
	_canvas.draw_circle(_mouse, 2.5, rcol)

	# Hit marker X.
	if _hitmarker_timer > 0.0:
		var hma := _hitmarker_timer / 0.28
		var hc := Color(1.0, 0.22, 0.16, hma)
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				_canvas.draw_line(_mouse + Vector2(sx * 7.0, sy * 7.0), _mouse + Vector2(sx * 20.0, sy * 20.0), hc, 3.5, true)
