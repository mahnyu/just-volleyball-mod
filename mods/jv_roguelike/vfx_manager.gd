extends Node
## Procedural VFX, camera shake, screen flash, banners and combo chips for JVRLMod.
## Visual only (plus Block Breaker hitstop). No external assets; every game lookup is null-checked.

const TIER_COLORS := {
	"Common": Color(0.55, 0.95, 0.60),
	"Uncommon": Color(0.45, 0.95, 0.80),
	"Rare": Color(0.25, 0.85, 1.0),
	"Legendary": Color(1.0, 0.80, 0.22),
	"Godly": Color(0.85, 0.35, 1.0),
	"Secret": Color(1.0, 0.22, 0.30)
}

const STYLE_BANNERS := {
	"Sky King": {"text": "SKY KING AWAKENED!", "tier": "Godly"},
	"Iron Pillar": {"text": "IRON PILLAR!", "tier": "Legendary"},
	"Conductor": {"text": "CONDUCTOR'S TEMPO!", "tier": "Legendary"},
	"Guardian": {"text": "GUARDIAN RISES!", "tier": "Legendary"},
	"Server Specialist": {"text": "SERVER SPECIALIST!", "tier": "Rare"},
	"Triple Threat": {"text": "TRIPLE THREAT!", "tier": "Secret"}
}

const STATE_TIMEOUT := 6.0
const MAX_CHIPS := 5

var run_state
var hook_engine: Node

var _world: Node3D
var _flash_rect: TextureRect
var _flash_tween: Tween
var _banner_layer: CanvasLayer
var _banner: PanelContainer
var _chip_box: VBoxContainer

var _strike_state := "normal"
var _state_age := 0.0
var _fever := false
var _last_cross := 0
var _ball_saved := {}
var _trail_saved := {}
var _styled_ball: Node
var _clock := 0.0

var _auras: Array = []
var _shake_cam: Camera3D
var _shake_base := Vector2.ZERO
var _shake_time := 0.0
var _shake_dur := 0.0
var _shake_amp := 0.0


static func tier_color(tier: String) -> Color:
	return TIER_COLORS.get(tier, Color.WHITE)


func _ready() -> void:
	# Run after the game's own scripts so ball/trail overrides win for this frame.
	process_priority = 1000
	_build_screen_layers()


func _process(delta: float) -> void:
	_clock += delta
	_tick_ball_state(delta)
	_tick_auras(delta)
	_tick_shake(delta)


func _exit_tree() -> void:
	_restore_ball()
	_stop_shake()


# --- Public entry points (connected to hook_engine signals) -----------------

func on_power_strike(pos: Vector3, label: String, color: Color, strength: float) -> void:
	burst(pos, color, strength)
	if strength >= 1.0:
		screen_flash(color, 0.55)
		shake(0.09 * strength, 0.28)
	if label != "":
		combo_chip(label, color)


func on_powered_bounce(pos: Vector3, color: Color, strength: float) -> void:
	burst(Vector3(pos.x, maxf(pos.y, 0.12), pos.z), color, strength * 1.2)
	if strength >= 1.0:
		shake(0.07 * strength, 0.22)


func on_active_triggered(_ability_id: String, label: String, tier: String) -> void:
	var color := tier_color(tier)
	banner(label, tier)
	screen_flash(color, 0.65)
	shake(0.08, 0.25)
	player_aura(color, 1.6)


func on_style_transform(style: String) -> void:
	var info: Dictionary = STYLE_BANNERS.get(style, {"text": style.to_upper() + "!", "tier": "Legendary"})
	var tier: String = info["tier"]
	var color := tier_color(tier)
	banner(info["text"], tier)
	screen_flash(color, 0.8)
	shake(0.12, 0.4)
	player_aura(color, 2.4)


func on_ball_state_changed(state_name: String) -> void:
	match state_name:
		"rally_fever":
			_fever = true
			var gold := tier_color("Legendary")
			banner("RALLY FEVER!", "Legendary")
			player_aura(gold, 2.0, true)
		"rally_end":
			_fever = false
		_:
			_strike_state = state_name
			_state_age = 0.0
			if state_name == "block_breaker":
				_punch_block_breaker()
	if _strike_state == "normal" and not _fever:
		_restore_ball()
	else:
		_apply_ball_look()


# --- Ball visual states ------------------------------------------------------

func _main_node() -> Node:
	var cur := get_tree().current_scene
	if cur != null and cur.name == "Main":
		return cur
	return null


func _ball() -> Node:
	var main := _main_node()
	if main == null:
		return null
	var ball = main.get("ball")
	if ball == null or not is_instance_valid(ball):
		ball = main.get_node_or_null("Ball")
	return ball


func _tick_ball_state(delta: float) -> void:
	if _strike_state == "normal" and not _fever:
		return
	var ball := _ball()
	if ball == null:
		_strike_state = "normal"
		_fever = false
		_ball_saved.clear()
		_trail_saved.clear()
		return

	_state_age += delta
	var frozen = ball.get("frozen")
	var dead_ball: bool = frozen is bool and frozen and _state_age > 0.5
	if _strike_state != "normal" and (_state_age > STATE_TIMEOUT or dead_ball):
		_strike_state = "normal"
		if not _fever:
			_restore_ball()
			return

	if _fever:
		var cross = ball.get("cross_seq")
		if cross != null and int(cross) != _last_cross:
			_last_cross = int(cross)
			if ball is Node3D:
				_shockwave(ball.global_position, tier_color("Legendary"), 0.9 + 0.12 * _fever_level(ball), 0.35)
	_apply_ball_look()


func _fever_level(ball: Node) -> float:
	var cross = ball.get("cross_seq")
	if cross == null:
		return 0.0
	return clampf(float(int(cross) - 6), 0.0, 8.0)


func _apply_ball_look() -> void:
	var ball := _ball()
	if ball == null:
		return
	if _styled_ball != ball:
		_ball_saved.clear()
		_trail_saved.clear()
		_styled_ball = ball

	var pulse := 0.5 + 0.5 * sin(_clock * 14.0)
	var outline := Color.WHITE
	var trail_color := Color.WHITE
	var trail_len := 0.55
	var holo := -1.0
	var holo_tint := Color.WHITE

	match _strike_state:
		"meteor":
			trail_color = Color(1.0, 0.25, 0.02).lerp(Color(1.0, 0.62, 0.05), pulse)
			outline = Color(1.0, 0.38, 0.05)
			trail_len = 1.05
		"curve":
			trail_color = Color(0.1, 0.95, 1.0).lerp(Color(1.0, 0.15, 0.9), 0.5 + 0.5 * sin(_clock * 9.0))
			outline = trail_color
			trail_len = 0.95
		"zero_g":
			trail_color = Color(1.0, 0.93, 0.62)
			outline = Color(1.0, 0.86, 0.35).lerp(Color.WHITE, pulse)
			trail_len = 1.2
			holo = 1.0
			holo_tint = outline
		"block_breaker":
			trail_color = Color(0.95, 0.05, 0.2).lerp(Color(0.55, 0.1, 1.0), pulse)
			outline = trail_color
			trail_len = 0.9
		_:
			var level := _fever_level(ball)
			trail_color = Color(1.0, 0.72, 0.1).lerp(Color(1.0, 0.95, 0.5), pulse * (0.3 + level * 0.08))
			outline = trail_color
			trail_len = 0.65 + 0.08 * level

	_override(ball, _ball_saved, "outline_override", outline)
	_override(ball, _ball_saved, "outline_color", outline)
	if holo >= 0.0:
		_override(ball, _ball_saved, "holo", holo)
		_override(ball, _ball_saved, "holo_tint", holo_tint)
	else:
		_revert(ball, _ball_saved, "holo")
		_revert(ball, _ball_saved, "holo_tint")

	var trail := ball.get_node_or_null("Trail")
	if trail != null:
		_override(trail, _trail_saved, "color", trail_color)
		_override(trail, _trail_saved, "length_seconds", trail_len)


func _override(node: Node, saved: Dictionary, prop: String, value: Variant) -> void:
	var current = node.get(prop)
	if current == null or typeof(current) != typeof(value):
		return
	if not saved.has(prop):
		saved[prop] = current
	node.set(prop, value)


func _revert(node: Node, saved: Dictionary, prop: String) -> void:
	if saved.has(prop):
		node.set(prop, saved[prop])
		saved.erase(prop)


func _restore_ball() -> void:
	if _styled_ball != null and is_instance_valid(_styled_ball):
		for prop in _ball_saved:
			_styled_ball.set(prop, _ball_saved[prop])
		var trail := _styled_ball.get_node_or_null("Trail")
		if trail != null:
			for prop in _trail_saved:
				trail.set(prop, _trail_saved[prop])
	_ball_saved.clear()
	_trail_saved.clear()


func _punch_block_breaker() -> void:
	screen_flash(Color(0.75, 0.05, 0.45), 0.85)
	var ball := _ball()
	if ball == null:
		return
	var stop = ball.get("hitstop_left")
	if stop != null:
		ball.set("hitstop_left", maxf(float(stop), 0.09))


# --- Procedural 3D bursts ----------------------------------------------------

func _world_root() -> Node3D:
	var main := _main_node()
	if main == null:
		return null
	if _world == null or not is_instance_valid(_world) or _world.get_parent() != main:
		_world = Node3D.new()
		_world.name = "JVRLVfx3D"
		main.add_child(_world)
	return _world


func _glow_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	return mat


func _ring_mesh(color: Color, thickness: float) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = 1.0 - thickness
	torus.outer_radius = 1.0
	torus.rings = 40
	torus.ring_segments = 8
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.material_override = _glow_material(color)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ring


func _shockwave(pos: Vector3, color: Color, radius: float, duration: float) -> void:
	var root := _world_root()
	if root == null:
		return
	var ring := _ring_mesh(color, 0.14)
	root.add_child(ring)
	ring.global_position = pos
	ring.scale = Vector3.ONE * 0.2
	var tween := ring.create_tween().set_parallel(true)
	tween.tween_property(ring, "scale", Vector3(radius, radius * 0.5, radius), duration).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_property(ring.material_override, "albedo_color:a", 0.0, duration).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(ring.queue_free)


func _sparks(pos: Vector3, color: Color, amount: int, speed: float) -> void:
	var root := _world_root()
	if root == null:
		return
	var shard := BoxMesh.new()
	shard.size = Vector3(0.07, 0.07, 0.07)
	shard.material = _glow_material(color)
	var p := CPUParticles3D.new()
	p.mesh = shard
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = 0.55
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -9.0, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	root.add_child(p)
	p.global_position = pos
	p.emitting = true
	var tween := p.create_tween()
	tween.tween_interval(1.0)
	tween.tween_callback(p.queue_free)


func _light_flash(pos: Vector3, color: Color, energy: float) -> void:
	var root := _world_root()
	if root == null:
		return
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = 6.0
	root.add_child(light)
	light.global_position = pos
	var tween := light.create_tween()
	tween.tween_property(light, "light_energy", 0.0, 0.3)
	tween.tween_callback(light.queue_free)


func burst(pos: Vector3, color: Color, strength: float) -> void:
	var s := clampf(strength, 0.3, 1.8)
	_shockwave(pos, color, 1.0 + 1.1 * s, 0.4)
	_sparks(pos, color, int(14 + 22 * s), 3.0 + 3.0 * s)
	_light_flash(pos, color, 1.5 + 3.0 * s)


# --- Player auras ------------------------------------------------------------

func _aura_targets(whole_team: bool) -> Array:
	var targets: Array = []
	if hook_engine == null:
		return targets
	var me = hook_engine.get("local_player")
	if me != null and is_instance_valid(me) and me is Node3D:
		targets.append(me)
	var share: bool = whole_team
	if run_state != null and run_state.has_item("bffs"):
		share = true
	var team = hook_engine.get("_team_players")
	if share and team is Array:
		for p in team:
			if is_instance_valid(p) and p is Node3D and not targets.has(p):
				targets.append(p)
	return targets


func player_aura(color: Color, duration: float, whole_team: bool = false) -> void:
	var root := _world_root()
	if root == null:
		return
	for target in _aura_targets(whole_team):
		var ring := _ring_mesh(color, 0.18)
		root.add_child(ring)
		ring.global_position = target.global_position + Vector3(0, 0.08, 0)
		ring.scale = Vector3.ONE * 0.75
		var tween := ring.create_tween()
		tween.tween_interval(duration * 0.6)
		tween.tween_property(ring.material_override, "albedo_color:a", 0.0, duration * 0.4)
		tween.tween_callback(ring.queue_free)
		_auras.append({"ring": ring, "target": target})
		_shockwave(target.global_position + Vector3(0, 0.15, 0), color, 2.0, 0.5)
		_sparks(target.global_position + Vector3(0, 0.9, 0), color, 26, 3.5)


func _tick_auras(_delta: float) -> void:
	for i in range(_auras.size() - 1, -1, -1):
		var ring = _auras[i]["ring"]
		var target = _auras[i]["target"]
		if not is_instance_valid(ring) or not is_instance_valid(target):
			if is_instance_valid(ring):
				ring.queue_free()
			_auras.remove_at(i)
			continue
		ring.global_position = target.global_position + Vector3(0, 0.08, 0)
		ring.scale = Vector3.ONE * (0.75 + 0.08 * sin(_clock * 10.0))


# --- Camera shake ------------------------------------------------------------

func shake(amplitude: float, duration: float) -> void:
	var main := _main_node()
	if main != null:
		var rig = main.get("camera_rig")
		if rig != null and is_instance_valid(rig) and rig.get("shake_muted") == true:
			return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if _shake_time > 0.0 and cam == _shake_cam:
		_shake_amp = maxf(_shake_amp * (_shake_time / _shake_dur), amplitude)
	else:
		_stop_shake()
		_shake_cam = cam
		_shake_base = Vector2(cam.h_offset, cam.v_offset)
		_shake_amp = amplitude
	_shake_dur = duration
	_shake_time = duration


func _tick_shake(delta: float) -> void:
	if _shake_time <= 0.0:
		return
	_shake_time -= delta
	if _shake_time <= 0.0 or _shake_cam == null or not is_instance_valid(_shake_cam):
		_stop_shake()
		return
	# h/v_offset do not fight the game's camera rig, which drives the transform.
	var amp := _shake_amp * (_shake_time / _shake_dur)
	_shake_cam.h_offset = _shake_base.x + randf_range(-amp, amp)
	_shake_cam.v_offset = _shake_base.y + randf_range(-amp, amp)


func _stop_shake() -> void:
	_shake_time = 0.0
	if _shake_cam != null and is_instance_valid(_shake_cam):
		_shake_cam.h_offset = _shake_base.x
		_shake_cam.v_offset = _shake_base.y
	_shake_cam = null


# --- Screen flash, banner, combo chips ---------------------------------------

func _build_screen_layers() -> void:
	var flash_layer := CanvasLayer.new()
	flash_layer.layer = 90
	add_child(flash_layer)

	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.85)])
	var vignette := GradientTexture2D.new()
	vignette.gradient = gradient
	vignette.fill = GradientTexture2D.FILL_RADIAL
	vignette.fill_from = Vector2(0.5, 0.5)
	vignette.fill_to = Vector2(1.0, 0.85)
	vignette.width = 256
	vignette.height = 256

	_flash_rect = TextureRect.new()
	_flash_rect.texture = vignette
	_flash_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_flash_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.modulate = Color(1, 1, 1, 0)
	flash_layer.add_child(_flash_rect)

	_banner_layer = CanvasLayer.new()
	_banner_layer.layer = 115
	add_child(_banner_layer)

	_chip_box = VBoxContainer.new()
	_chip_box.anchor_left = 1.0
	_chip_box.anchor_right = 1.0
	_chip_box.anchor_top = 0.38
	_chip_box.anchor_bottom = 0.38
	_chip_box.offset_left = -280.0
	_chip_box.offset_right = -24.0
	_chip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip_box.add_theme_constant_override("separation", 6)
	_banner_layer.add_child(_chip_box)


func screen_flash(color: Color, intensity: float) -> void:
	if _flash_rect == null:
		return
	if _flash_tween != null:
		_flash_tween.kill()
	_flash_rect.modulate = Color(color.r, color.g, color.b, intensity)
	_flash_tween = _flash_rect.create_tween()
	_flash_tween.tween_property(_flash_rect, "modulate:a", 0.0, 0.35).set_ease(Tween.EASE_OUT)


func _pill(text: String, color: Color, font_size: int, bg: Color) -> PanelContainer:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = color
	style.set_border_width_all(2)
	style.border_width_left = 8
	style.set_corner_radius_all(6)
	style.skew = Vector2(0.18, 0.0)
	style.content_margin_left = font_size
	style.content_margin_right = font_size
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	style.shadow_color = Color(color.r, color.g, color.b, 0.45)
	style.shadow_size = 10
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color.lerp(Color.WHITE, 0.55))
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04))
	label.add_theme_constant_override("outline_size", int(font_size * 0.25))
	panel.add_child(label)
	return panel


func banner(text: String, tier: String) -> void:
	if _banner != null and is_instance_valid(_banner):
		_banner.queue_free()
	var bg := Color(0.05, 0.05, 0.09, 0.86)
	if tier == "Secret":
		bg = Color(0.20, 0.12, 0.02, 0.90)
	var color := tier_color(tier)
	_banner = _pill(text, color, 40, bg)
	if tier == "Secret":
		var style := _banner.get_theme_stylebox("panel") as StyleBoxFlat
		style.border_color = Color(1.0, 0.78, 0.25)
	_banner_layer.add_child(_banner)
	_banner.reset_size()

	var view := get_viewport().get_visible_rect().size
	var width := _banner.get_combined_minimum_size().x
	var mid := (view.x - width) * 0.5
	_banner.position = Vector2(-width - 40.0, view.y * 0.18)
	var tween := _banner.create_tween()
	tween.tween_property(_banner, "position:x", mid, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_banner, "position:x", mid + 30.0, 0.9)
	tween.tween_property(_banner, "position:x", view.x + 40.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(_banner, "modulate:a", 0.0, 0.28)
	tween.tween_callback(_banner.queue_free)


func combo_chip(text: String, color: Color) -> void:
	if _chip_box == null:
		return
	while _chip_box.get_child_count() >= MAX_CHIPS:
		var oldest := _chip_box.get_child(0)
		_chip_box.remove_child(oldest)
		oldest.queue_free()
	var chip := _pill(text, color, 18, Color(0.05, 0.06, 0.10, 0.84))
	chip.size_flags_horizontal = Control.SIZE_SHRINK_END
	chip.modulate.a = 0.0
	_chip_box.add_child(chip)
	var tween := chip.create_tween()
	tween.tween_property(chip, "modulate:a", 1.0, 0.12)
	tween.tween_interval(1.3)
	tween.tween_property(chip, "modulate:a", 0.0, 0.35)
	tween.tween_callback(chip.queue_free)
