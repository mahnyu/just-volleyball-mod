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
	_build_impact_layer()


func _process(delta: float) -> void:
	_clock += delta
	_tick_ball_state(delta)
	_tick_auras(delta)
	_tick_shake(delta)
	_tick_screen(delta)
	_tick_fx(delta)
	_tick_fov(delta)


func _exit_tree() -> void:
	_demo_gen += 1
	_restore_ball()
	_stop_shake()
	_stop_fov()


# --- Public entry points (connected to hook_engine signals) -----------------

func on_power_strike(pos: Vector3, label: String, color: Color, strength: float) -> void:
	burst(pos, color, strength)
	if strength >= 1.0:
		screen_flash(color, 0.55)
		shake(0.09 * strength, 0.28)
	_anime_on_strike(pos, label, color, strength, _ball_vel())
	if label != "":
		combo_chip(label, color)


func on_powered_bounce(pos: Vector3, color: Color, strength: float) -> void:
	burst(Vector3(pos.x, maxf(pos.y, 0.12), pos.z), color, strength * 1.2)
	if strength >= 1.0:
		shake(0.07 * strength, 0.22)


func on_active_triggered(ability_id: String, label: String, tier: String) -> void:
	var color := tier_color(tier)
	banner(label, tier)
	screen_flash(color, 0.65)
	shake(0.08, 0.25)
	player_aura(color, 1.6)
	_anime_on_active(ability_id, color)


func on_style_transform(style: String) -> void:
	var info: Dictionary = STYLE_BANNERS.get(style, {"text": style.to_upper() + "!", "tier": "Legendary"})
	var tier: String = info["tier"]
	var color := tier_color(tier)
	banner(info["text"], tier)
	screen_flash(color, 0.8)
	shake(0.12, 0.4)
	player_aura(color, 2.4)
	_anime_on_style(style, color)


func on_ball_state_changed(state_name: String) -> void:
	match state_name:
		"rally_fever":
			_fever = true
			var gold := tier_color("Legendary")
			banner("RALLY FEVER!", "Legendary")
			player_aura(gold, 2.0, true)
			_start_fever_fx()
		"rally_end":
			_fever = false
			end_fx("fever")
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
				if _fever_level(ball) >= 4.0:
					speed_lines(Color("#ffcc29"), 0.7, 0.35, ball.global_position)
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


func _start_fever_fx() -> void:
	var gold := Color("#ffcc29")
	shadow_flame("gold", -1.0, true, "fever")
	sigil_under_player(gold, Color("#ff6d1a"), 2.2, -1.0, "fever")
	var me := _local_player()
	if me != null:
		eye_trail(me, _palette("gold")["eye"], -1.0, "fever")
	speed_lines(gold, 0.6, 0.5)


func _ball_vel() -> Vector3:
	var ball := _ball()
	if ball != null:
		var v = ball.get("vel")
		if v is Vector3:
			return v
	return Vector3.ZERO


func _punch_block_breaker() -> void:
	screen_flash(Color(0.75, 0.05, 0.45), 0.85)
	impact_frame(Color(1.0, 0.1, 0.3), 0.14, 0.014)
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

func shake(amplitude: float, duration: float, dir: Vector2 = Vector2.ZERO) -> void:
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
	_shake_dir = dir


func _tick_shake(delta: float) -> void:
	if _shake_time <= 0.0:
		return
	_shake_time -= delta
	if _shake_time <= 0.0 or _shake_cam == null or not is_instance_valid(_shake_cam):
		_stop_shake()
		return
	# h/v_offset do not fight the game's camera rig, which drives the transform.
	var amp := _shake_amp * (_shake_time / _shake_dur)
	var hx := randf_range(-amp, amp)
	var vy := randf_range(-amp, amp)
	if _shake_dir != Vector2.ZERO:
		# Directional recoil: first ~70 ms kicks along the ball's screen-space travel, then damps into noise.
		var el := _shake_dur - _shake_time
		var kick := clampf(1.0 - el / 0.07, 0.0, 1.0)
		hx += _shake_dir.x * _shake_amp * 1.6 * kick
		vy -= _shake_dir.y * _shake_amp * 1.6 * kick
	_shake_cam.h_offset = _shake_base.x + hx
	_shake_cam.v_offset = _shake_base.y + vy


func _stop_shake() -> void:
	_shake_time = 0.0
	if _shake_cam != null and is_instance_valid(_shake_cam):
		_shake_cam.h_offset = _shake_base.x
		_shake_cam.v_offset = _shake_base.y
	_shake_cam = null


# --- Screen flash, banner, combo chips ---------------------------------------

func _build_screen_layers() -> void:
	var flash_layer := CanvasLayer.new()
	flash_layer.layer = 126  # above debug menu (120) so tests stay visible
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
	_banner_layer.layer = 127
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


# =============================================================================
# Anime VFX upgrades (docs/vfx-references.md section 4). All inline Shader.new().
# =============================================================================

const FLAME_PALETTES := {
	"shadow": {"ic": Color("#12062a"), "ir": Color("#7b2cff"), "oc": Color("#5ce6ff"), "or": Color("#c84bff"), "eye": Color("#66e8ff")},
	"teal": {"ic": Color("#042633"), "ir": Color("#00a8b5"), "oc": Color("#00f0ff"), "or": Color("#ff2bd6"), "eye": Color("#00f0ff")},
	"gold": {"ic": Color("#1e0b02"), "ir": Color("#ff6d1a"), "oc": Color("#fff8d6"), "or": Color("#ffcc29"), "eye": Color("#ffd54f")},
	"crimson": {"ic": Color("#06020e"), "ir": Color("#9d2bff"), "oc": Color("#ffffff"), "or": Color("#ff1744"), "eye": Color("#ff1e42")}
}

const IMPACT_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float impact = 0.0;
uniform float invert = 0.0;
uniform vec4 impact_color : source_color = vec4(1.0, 0.1, 0.25, 1.0);
uniform float speed = 0.0;
uniform vec2 center = vec2(0.5, 0.5);
uniform vec4 line_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float chroma = 0.0;
uniform float aspect = 1.7778;
uniform float t = 0.0;
float hash1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - center;
	vec2 off = d * chroma;
	vec3 col = vec3(texture(screen_tex, uv + off).r, texture(screen_tex, uv).g, texture(screen_tex, uv - off).b);
	if (impact > 0.0) {
		float l = dot(col, vec3(0.299, 0.587, 0.114));
		float th = step(0.42, l);
		vec3 ink = vec3(0.02, 0.02, 0.03);
		vec3 paper = mix(vec3(0.96, 0.97, 1.0), impact_color.rgb, 0.35 * (1.0 - invert));
		vec3 bw = mix(ink, paper, th);
		if (invert > 0.5) { bw = mix(paper, ink, th); }
		else { bw = mix(ink + impact_color.rgb * 0.25, paper, th); }
		col = mix(col, bw, clamp(impact, 0.0, 1.0));
	}
	if (speed > 0.0) {
		vec2 dd = vec2(d.x * aspect, d.y);
		float r = length(dd);
		float a = (atan(dd.y, dd.x) + 3.14159265) / 6.2831853 * 96.0;
		float id = floor(a);
		float f = abs(fract(a) - 0.5) * 2.0;
		float w = 0.18 + 0.55 * hash1(id * 3.1 + 1.7);
		float flick = hash1(id + floor(t * 22.0));
		float start = 0.30 + 0.32 * flick;
		float body = (1.0 - smoothstep(w * (1.0 - 0.8 * smoothstep(start, start + 0.9, r)), w + 0.08, f));
		float rad = smoothstep(start, start + 0.28, r);
		float on = step(0.35, hash1(id * 7.3 + floor(t * 11.0)));
		col = mix(col, line_color.rgb, clamp(body * rad * on * speed, 0.0, 1.0) * 0.9);
	}
	COLOR = vec4(col, 1.0);
}
"""

const AURA_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, %BLEND%;
uniform vec4 col_core : source_color = vec4(0.07, 0.02, 0.15, 1.0);
uniform vec4 col_rim : source_color = vec4(0.5, 0.17, 1.0, 1.0);
uniform float fade = 1.0;
uniform float outer_pass = 0.0;
varying vec3 lp;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { lp = VERTEX; }
void fragment() {
	float h = clamp((lp.y + 1.05) / 2.1, 0.0, 1.0);
	float n = vn(vec2(lp.x * 3.0 + lp.z * 2.3, lp.y * 2.2 - TIME * 2.0)) * 0.65 + vn(vec2(lp.x * 6.1 - lp.z * 4.0, lp.y * 4.5 - TIME * 3.4)) * 0.35;
	float body = clamp(n * 1.5 - h * 0.95 + 0.35, 0.0, 1.0);
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
	float foot = smoothstep(0.0, 0.1, h);
	if (outer_pass > 0.5) {
		float tongue = smoothstep(0.38, 0.75, body);
		ALBEDO = mix(col_core.rgb, col_rim.rgb, clamp(fres + h * 0.5, 0.0, 1.0)) * 1.3;
		ALPHA = clamp((tongue * 0.55 + fres * 0.65 * (1.0 - h * 0.5)) * foot, 0.0, 1.0) * fade;
	} else {
		ALBEDO = mix(col_core.rgb, col_rim.rgb * 0.35, h);
		ALPHA = clamp(smoothstep(0.15, 0.55, body) * 0.72 * foot * (1.0 - h * 0.3), 0.0, 1.0) * fade;
	}
}
"""

const SIGIL_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform vec4 col_a : source_color = vec4(1.0, 0.8, 0.2, 1.0);
uniform vec4 col_b : source_color = vec4(1.0, 0.3, 0.1, 1.0);
uniform float fade = 1.0;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ring(float r, float r0, float w) { return smoothstep(w, 0.0, abs(r - r0)); }
float tri(vec2 p, float rot) {
	float c = cos(rot); float s = sin(rot);
	p = mat2(vec2(c, s), vec2(-s, c)) * p;
	float m = -1e5;
	for (int i = 0; i < 3; i++) {
		float an = float(i) * 2.0943951 + 1.5707963;
		m = max(m, dot(p, vec2(cos(an), sin(an))) - 0.42);
	}
	return smoothstep(0.016, 0.0, abs(m)) * step(length(p), 0.9);
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float v = ring(r, 0.96, 0.022) + ring(r, 0.88, 0.012) + ring(r, 0.56, 0.014);
	float ticks = step(0.5, fract((a + TIME * 0.8) / 6.2831853 * 24.0));
	v += step(0.62, r) * step(r, 0.76) * ticks * 0.8;
	float cell = floor((a - TIME * 0.5) / 6.2831853 * 40.0);
	float rune = step(0.45, h21(vec2(cell, 3.0)));
	v += step(0.79, r) * step(r, 0.86) * rune * 0.9;
	v += tri(p, TIME * 0.35) + tri(p, TIME * 0.35 + 3.14159265);
	float pr = fract(TIME * 0.7);
	v += ring(r, pr, 0.035) * (1.0 - pr);
	v += exp(-r * r * 8.0) * 0.55;
	vec3 c = mix(col_a.rgb, col_b.rgb, clamp(r, 0.0, 1.0));
	ALBEDO = c * 1.4;
	ALPHA = clamp(v, 0.0, 1.0) * fade * smoothstep(1.0, 0.9, r);
}
"""

const BOLT_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform vec4 col : source_color = vec4(0.4, 0.9, 1.0, 1.0);
uniform float fade = 1.0;
uniform float seed = 0.0;
float h11(float n) { return fract(sin(n * 91.3458) * 47453.5453); }
float vn1(float x) { float i = floor(x); float f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(h11(i), h11(i + 1.0), f); }
void fragment() {
	float x = UV.x;
	float tt = floor(TIME * 30.0);
	float j = (vn1(x * 11.0 + seed * 7.0 + tt) - 0.5) * 0.42 + (vn1(x * 29.0 + seed + tt * 1.7) - 0.5) * 0.14;
	float y0 = 0.5 + j * (0.25 + 0.75 * x);
	float d = abs(UV.y - y0);
	float taper = (1.0 - x) * smoothstep(0.0, 0.05, x);
	float core = smoothstep(0.045 * (0.4 + taper), 0.0, d);
	float glow = smoothstep(0.30 * (0.3 + taper), 0.0, d) * 0.5;
	float branch_y = 0.5 + (vn1(x * 17.0 + seed * 3.0 + tt) - 0.5) * 0.9;
	float br = smoothstep(0.03, 0.0, abs(UV.y - branch_y)) * step(0.35, x) * step(0.5, h11(floor(x * 6.0) + seed)) * (1.0 - x);
	float v = (core + glow + br * 0.7) * taper;
	ALBEDO = mix(col.rgb, vec3(1.0), core) * 1.5;
	ALPHA = clamp(v, 0.0, 1.0) * fade;
}
"""

const SLASH_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform vec4 col : source_color = vec4(1.0, 0.2, 0.3, 1.0);
uniform float fade = 1.0;
uniform float prog = 0.0;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r1 = length(p);
	float r2 = length(p - vec2(0.42, 0.0));
	float mask = smoothstep(1.0, 0.93, r1) * smoothstep(0.86, 0.93, r2);
	float edge = smoothstep(0.80, 0.96, r2) * (1.0 - smoothstep(0.96, 1.2, r2));
	float n = h21(floor(p * 18.0));
	float erode = smoothstep(prog - 0.15, prog + 0.05, n * 0.6 + (p.x * 0.5 + 0.5) * 0.4);
	float v = mask * (1.0 - prog * 0.6) * (1.0 - erode * prog);
	ALBEDO = mix(col.rgb, vec3(1.0), clamp(edge * 1.6, 0.0, 1.0)) * 1.5;
	ALPHA = clamp(v, 0.0, 1.0) * fade;
}
"""

const RIBBON_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform float fade = 1.0;
void fragment() {
	ALBEDO = COLOR.rgb * 1.5;
	ALPHA = clamp(COLOR.a, 0.0, 1.0) * fade;
}
"""

var _screen_layer: CanvasLayer
var _screen_rect: ColorRect
var _screen_mat: ShaderMaterial
var _impact_t := 0.0
var _impact_dur := 0.0
var _impact_inv := 0.0
var _impact_col := Color(1.0, 0.1, 0.25)
var _chroma_t := 0.0
var _chroma_dur := 0.001
var _chroma_peak := 0.0
var _speed_t := 0.0
var _speed_dur := 0.001
var _speed_peak := 0.0
var _speed_hold := 0.0
var _speed_col := Color.WHITE
var _speed_center := Vector2(0.5, 0.5)

var _fx: Array = []
var _fov_cam: Camera3D
var _fov_base := 75.0
var _fov_amt := 0.0
var _fov_t := 0.0
var _fov_dur := 0.001
var _shake_dir := Vector2.ZERO


func _shader_mat(code: String, params: Dictionary = {}) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var mat := ShaderMaterial.new()
	mat.shader = sh
	for k in params:
		mat.set_shader_parameter(k, params[k])
	return mat


func _build_impact_layer() -> void:
	_screen_layer = CanvasLayer.new()
	_screen_layer.layer = 128
	add_child(_screen_layer)
	_screen_mat = _shader_mat(IMPACT_SHADER)
	_screen_rect = ColorRect.new()
	_screen_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen_rect.material = _screen_mat
	_screen_rect.visible = false
	_screen_layer.add_child(_screen_rect)


func _cam() -> Camera3D:
	return get_viewport().get_camera_3d()


## Screen UV (0..1) of a world point; falls back to screen centre.
func _screen_uv(world: Vector3) -> Vector2:
	var cam := _cam()
	if cam == null or cam.is_position_behind(world):
		return Vector2(0.5, 0.5)
	var size := get_viewport().get_visible_rect().size
	if size.x <= 1.0 or size.y <= 1.0:
		return Vector2(0.5, 0.5)
	var p := cam.unproject_position(world)
	return Vector2(clampf(p.x / size.x, 0.0, 1.0), clampf(p.y / size.y, 0.0, 1.0))


func _ball_pos(fallback: Vector3 = Vector3(0, 1.5, 0)) -> Vector3:
	var ball := _ball()
	if ball != null and ball is Node3D:
		return ball.global_position
	return fallback


func _local_player() -> Node3D:
	if hook_engine == null:
		return null
	var me = hook_engine.get("local_player")
	if me != null and is_instance_valid(me) and me is Node3D:
		return me
	return null


## B&W / inverted manga impact frame + chromatic pulse. Restores itself in ~dur seconds.
func impact_frame(color: Color = Color(1.0, 0.1, 0.25), duration: float = 0.12, chroma_peak: float = 0.012) -> void:
	if _screen_rect == null:
		return
	_impact_col = color
	_impact_dur = clampf(duration, 0.06, 0.14)
	_impact_t = _impact_dur
	_impact_inv = minf(0.045, _impact_dur * 0.45)
	_chroma_peak = chroma_peak
	_chroma_dur = _impact_dur + 0.04
	_chroma_t = _chroma_dur


func speed_lines(color: Color, strength: float = 1.0, duration: float = 0.45, world_center: Variant = null) -> void:
	if _screen_rect == null:
		return
	_speed_col = color.lerp(Color.WHITE, 0.55)
	_speed_peak = clampf(strength, 0.0, 1.2)
	_speed_dur = maxf(duration, 0.05)
	_speed_t = _speed_dur
	_speed_center = _screen_uv(world_center) if world_center is Vector3 else Vector2(0.5, 0.5)


func _tick_screen(delta: float) -> void:
	if _screen_rect == null or _screen_mat == null:
		return
	var impact := 0.0
	var invert := 0.0
	if _impact_t > 0.0:
		_impact_t -= delta
		var el := _impact_dur - maxf(_impact_t, 0.0)
		if _impact_t > 0.0:
			invert = 1.0 if el < _impact_inv else 0.0
			var rest := maxf(_impact_dur - _impact_inv, 0.001)
			impact = 1.0 if el < _impact_inv else clampf(1.0 - (el - _impact_inv) / rest, 0.0, 1.0)
	var chroma := 0.0
	if _chroma_t > 0.0:
		_chroma_t -= delta
		chroma = _chroma_peak * clampf(_chroma_t / _chroma_dur, 0.0, 1.0)
	var spd := _speed_hold
	if _speed_t > 0.0:
		_speed_t -= delta
		var k := clampf(_speed_t / _speed_dur, 0.0, 1.0)
		spd = maxf(spd, _speed_peak * minf(1.0, k * 3.0))
	if _fever:
		var c := Color(1.0, 0.8, 0.25)
		_speed_hold = 0.28
		if _speed_t <= 0.0:
			_speed_col = c
	else:
		_speed_hold = 0.0
	var active := impact > 0.0 or chroma > 0.0005 or spd > 0.001
	_screen_rect.visible = active
	if not active:
		return
	var vs := get_viewport().get_visible_rect().size
	_screen_mat.set_shader_parameter("impact", impact)
	_screen_mat.set_shader_parameter("invert", invert)
	_screen_mat.set_shader_parameter("impact_color", _impact_col)
	_screen_mat.set_shader_parameter("chroma", chroma)
	_screen_mat.set_shader_parameter("speed", spd)
	_screen_mat.set_shader_parameter("line_color", _speed_col)
	_screen_mat.set_shader_parameter("center", _speed_center)
	_screen_mat.set_shader_parameter("aspect", vs.x / maxf(vs.y, 1.0))
	_screen_mat.set_shader_parameter("t", _clock)


# --- Tracked 3D effects (auras, sigils, eye trails) ---------------------------

func _fx_register(key: String, node: Node3D, target: Node3D, offset: Vector3, ttl: float, mats: Array, extra: Dictionary = {}) -> Dictionary:
	for fx in _fx:
		if fx["key"] == key and fx["target"] == target and fx["ttl"] < 0.0:
			fx["ttl"] = fx["age"] + 0.15
	var entry := {"key": key, "node": node, "target": target, "offset": offset, "ttl": ttl, "age": 0.0, "mats": mats}
	for k in extra:
		entry[k] = extra[k]
	_fx.append(entry)
	return entry


func end_fx(key: String) -> void:
	for fx in _fx:
		if str(fx["key"]).begins_with(key + "_") and (fx["ttl"] < 0.0 or fx["ttl"] > fx["age"] + 0.4):
			fx["ttl"] = fx["age"] + 0.4


func _free_fx(fx: Dictionary) -> void:
	for n in [fx["node"], fx.get("node2", null)]:
		if n != null and is_instance_valid(n):
			n.queue_free()


func _tick_fx(delta: float) -> void:
	for i in range(_fx.size() - 1, -1, -1):
		var fx: Dictionary = _fx[i]
		var node = fx["node"]
		var target = fx["target"]
		fx["age"] += delta
		var age: float = fx["age"]
		var ttl: float = fx["ttl"]
		var dead: bool = not is_instance_valid(node) or (target != null and not is_instance_valid(target)) or (ttl >= 0.0 and age >= ttl)
		if dead:
			_free_fx(fx)
			_fx.remove_at(i)
			continue
		var f := minf(age / 0.15, 1.0)
		if ttl >= 0.0:
			f = minf(f, clampf((ttl - age) / 0.4, 0.0, 1.0))
		for m in fx["mats"]:
			m.set_shader_parameter("fade", f)
		if fx.get("eye", false):
			_tick_eye(fx, f)
		elif target != null:
			var gp: Vector3 = target.global_position + fx["offset"]
			if fx.get("floor", false):
				gp.y = 0.03
			node.global_position = gp


func _palette(kind: String) -> Dictionary:
	return FLAME_PALETTES.get(kind, FLAME_PALETTES["shadow"])


## Two-pass shadow-flame aura: dark smoky core (MIX) + bright rim shell (ADD).
func shadow_flame(kind: String, duration: float, whole_team: bool = false, key: String = "flame") -> void:
	var root := _world_root()
	if root == null:
		return
	var pal := _palette(kind)
	for target in _aura_targets(whole_team):
		var holder := Node3D.new()
		holder.name = "JVRLFlame"
		root.add_child(holder)
		var mats: Array = []
		for pass_i in 2:
			var cyl := CylinderMesh.new()
			cyl.height = 2.1
			cyl.top_radius = 0.5 if pass_i == 0 else 0.6
			cyl.bottom_radius = 0.66 if pass_i == 0 else 0.8
			cyl.radial_segments = 24
			cyl.rings = 8
			cyl.cap_top = false
			cyl.cap_bottom = false
			var mi := MeshInstance3D.new()
			mi.mesh = cyl
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mat := _shader_mat(AURA_SHADER.replace("%BLEND%", "blend_mix" if pass_i == 0 else "blend_add"), {
				"col_core": pal["ic"] if pass_i == 0 else pal["oc"],
				"col_rim": pal["ir"] if pass_i == 0 else pal["or"],
				"outer_pass": float(pass_i),
				"fade": 0.0
			})
			mi.material_override = mat
			holder.add_child(mi)
			mats.append(mat)
		holder.global_position = target.global_position + Vector3(0, 1.05, 0)
		_fx_register(key + "_flame", holder, target, Vector3(0, 1.05, 0), duration, mats)
	_sparks(_ball_or_player_pos(), pal["or"], 12, 3.0)


func _ball_or_player_pos() -> Vector3:
	var me := _local_player()
	if me != null:
		return me.global_position + Vector3(0, 0.9, 0)
	return Vector3(0, 1.0, 0)


## Flat rotating concentric rune sigil at y = 0.03.
## `follow` pins it under a node; otherwise it stays at `pos`.
func domain_sigil(pos: Vector3, color: Color, color2: Color, radius: float, duration: float, follow: Node3D = null, key: String = "sigil") -> void:
	var root := _world_root()
	if root == null:
		return
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0, 2.0)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _shader_mat(SIGIL_SHADER, {"col_a": color, "col_b": color2, "fade": 0.0})
	mi.material_override = mat
	mi.scale = Vector3(radius, 1.0, radius)
	root.add_child(mi)
	mi.global_position = Vector3(pos.x, 0.03, pos.z)
	_fx_register(key + "_sigil", mi, follow, Vector3.ZERO, duration, [mat], {"floor": true})


func sigil_under_player(color: Color, color2: Color, radius: float, duration: float, key: String = "sigil") -> void:
	var me := _local_player()
	if me != null:
		domain_sigil(me.global_position, color, color2, radius, duration, me, key)


## Jagged electric bolts radiating from `pos` (camera-facing ribbon quads).
func lightning_burst(pos: Vector3, color: Color, count: int = 7, length: float = 2.2, ttl: float = 0.28) -> void:
	var root := _world_root()
	if root == null:
		return
	var cam := _cam()
	for i in count:
		var qm := QuadMesh.new()
		var seg := length * randf_range(0.65, 1.15)
		qm.size = Vector2(seg, 0.55)
		qm.center_offset = Vector3(seg * 0.5, 0.0, 0.0)
		var mi := MeshInstance3D.new()
		mi.mesh = qm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := _shader_mat(BOLT_SHADER, {"col": color, "fade": 1.0, "seed": randf() * 50.0})
		mi.material_override = mat
		root.add_child(mi)
		mi.global_position = pos
		_face_camera(mi, cam)
		mi.rotate_object_local(Vector3.BACK, TAU * (float(i) + randf() * 0.6) / float(count))
		var tw := mi.create_tween()
		tw.tween_property(mat, "shader_parameter/fade", 0.0, ttl).set_ease(Tween.EASE_IN)
		tw.tween_callback(mi.queue_free)


func _face_camera(node: Node3D, cam: Camera3D) -> void:
	if cam != null and node.is_inside_tree():
		var to_cam := cam.global_position - node.global_position
		if to_cam.length() > 0.01 and absf(to_cam.normalized().dot(Vector3.UP)) < 0.98:
			# QuadMesh faces +Z, look_at aims -Z; flip so the visible face points at the camera.
			node.look_at(node.global_position - to_cam, Vector3.UP)
			return
	node.rotation = Vector3.ZERO


## Anime crescent slash perpendicular-ish to the ball's travel, in screen space.
func slash_arc(pos: Vector3, color: Color, ball_vel: Vector3 = Vector3.ZERO, size: float = 2.6, ttl: float = 0.24) -> void:
	var root := _world_root()
	if root == null:
		return
	var cam := _cam()
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	var mi := MeshInstance3D.new()
	mi.mesh = qm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _shader_mat(SLASH_SHADER, {"col": color, "fade": 1.0, "prog": 0.0})
	mi.material_override = mat
	root.add_child(mi)
	mi.global_position = pos
	_face_camera(mi, cam)
	var ang := randf() * TAU
	if cam != null and ball_vel.length() > 0.1 and not cam.is_position_behind(pos):
		var a := cam.unproject_position(pos)
		var b := cam.unproject_position(pos + ball_vel.normalized())
		ang = -(b - a).angle()
	mi.rotate_object_local(Vector3.BACK, ang)
	mi.scale = Vector3.ONE * 0.5
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * 1.15, ttl).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "shader_parameter/prog", 1.0, ttl)
	tw.tween_property(mat, "shader_parameter/fade", 0.0, ttl).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)


# --- Eye trails -----------------------------------------------------------------

func _head_pos(target: Node3D) -> Vector3:
	var skel = null
	if target.has_meta("jvrl_skel"):
		skel = target.get_meta("jvrl_skel")
	if skel == null or not is_instance_valid(skel):
		skel = null
		for s in target.find_children("*", "Skeleton3D", true, false):
			skel = s
			break
		if skel != null:
			target.set_meta("jvrl_skel", skel)
	if skel != null and skel is Skeleton3D:
		var idx := -1
		for i in (skel as Skeleton3D).get_bone_count():
			if (skel as Skeleton3D).get_bone_name(i).to_lower().contains("head"):
				idx = i
				break
		if idx >= 0:
			return (skel as Skeleton3D).global_transform * (skel as Skeleton3D).get_bone_global_pose(idx).origin
	return target.global_position + Vector3(0, 1.55, 0)


func eye_trail(target: Node3D, color: Color, duration: float, key: String = "eye") -> void:
	var root := _world_root()
	if root == null or target == null or not is_instance_valid(target):
		return
	var mat := _shader_mat(RIBBON_SHADER, {"fade": 0.0})
	var nodes: Array = []
	for i in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = ImmediateMesh.new()
		mi.material_override = mat
		mi.top_level = true
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		mi.global_transform = Transform3D.IDENTITY
		nodes.append(mi)
	_fx_register(key + "_eye", nodes[0], target, Vector3.ZERO, duration, [mat], {"eye": true, "node2": nodes[1], "hist": [[], []], "color": color})


func _tick_eye(fx: Dictionary, f: float) -> void:
	var target = fx["target"]
	var cam := _cam()
	if target == null or cam == null:
		return
	var head := _head_pos(target)
	var side: Vector3 = target.global_transform.basis.x.normalized() * 0.09
	var nodes := [fx["node"], fx["node2"]]
	for i in 2:
		var hist: Array = fx["hist"][i]
		var p := head + side * (1.0 if i == 0 else -1.0)
		hist.append([p, fx["age"]])
		while hist.size() > 0 and fx["age"] - float(hist[0][1]) > 0.45:
			hist.pop_front()
		var mesh := (nodes[i] as MeshInstance3D).mesh as ImmediateMesh
		mesh.clear_surfaces()
		if hist.size() < 2:
			continue
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var col: Color = fx["color"]
		for j in hist.size():
			var pt: Vector3 = hist[j][0]
			var k := float(j) / float(hist.size() - 1)
			var nxt: Vector3 = hist[mini(j + 1, hist.size() - 1)][0]
			var prv: Vector3 = hist[maxi(j - 1, 0)][0]
			var tangent := (nxt - prv)
			var w := tangent.cross(cam.global_position - pt)
			w = w.normalized() * 0.03 * k if w.length() > 0.0001 else Vector3.ZERO
			mesh.surface_set_color(Color(col.r, col.g, col.b, k))
			mesh.surface_add_vertex(pt + w)
			mesh.surface_set_color(Color(col.r, col.g, col.b, k))
			mesh.surface_add_vertex(pt - w)
		mesh.surface_end()


# --- FOV punch --------------------------------------------------------------------

func fov_punch(degrees: float, duration: float = 0.4) -> void:
	var cam := _cam()
	if cam == null:
		return
	if _fov_t > 0.0 and cam == _fov_cam:
		pass  # keep the saved base so repeated punches never drift
	else:
		_stop_fov()
		_fov_cam = cam
		_fov_base = cam.fov
	_fov_amt = degrees
	_fov_dur = maxf(duration, 0.05)
	_fov_t = _fov_dur


func _tick_fov(delta: float) -> void:
	if _fov_t <= 0.0:
		return
	_fov_t -= delta
	if _fov_t <= 0.0 or _fov_cam == null or not is_instance_valid(_fov_cam):
		_stop_fov()
		return
	var p := 1.0 - _fov_t / _fov_dur
	var off := 0.0
	if p < 0.18:
		off = _fov_amt * (1.0 - pow(1.0 - p / 0.18, 3.0))
	else:
		off = _fov_amt * (1.0 - smoothstep(0.0, 1.0, (p - 0.18) / 0.82))
	_fov_cam.fov = _fov_base + off


func _stop_fov() -> void:
	_fov_t = 0.0
	if _fov_cam != null and is_instance_valid(_fov_cam):
		_fov_cam.fov = _fov_base
	_fov_cam = null


func _ball_screen_dir() -> Vector2:
	var ball := _ball()
	var cam := _cam()
	if ball == null or cam == null:
		return Vector2.ZERO
	var v = ball.get("vel")
	if not (v is Vector3) or (v as Vector3).length() < 0.1:
		return Vector2.ZERO
	var vv: Vector3 = v
	var d := Vector2(vv.dot(cam.global_transform.basis.x), -vv.dot(cam.global_transform.basis.y))
	return d.normalized() if d.length() > 0.001 else Vector2.ZERO


# --- Ability glue --------------------------------------------------------------------

func _strike_tags() -> Array:
	if hook_engine == null:
		return []
	var t = hook_engine.get("last_strike_tags")
	return t if t is Array else []


func _anime_on_strike(pos: Vector3, label: String, color: Color, strength: float, vel: Vector3) -> void:
	var tags := _strike_tags()
	var lab := label.to_upper()
	var floor_pos := Vector3(pos.x, 0.03, pos.z)
	if lab.begins_with("METEOR"):
		impact_frame(Color(1.0, 0.45, 0.08), 0.1, 0.008)
		lightning_burst(pos, Color(1.0, 0.55, 0.1), 6)
		slash_arc(pos, Color(1.0, 0.5, 0.1), vel)
		speed_lines(Color(1.0, 0.6, 0.2), 0.8, 0.45, pos)
		fov_punch(-3.0, 0.4)
	elif lab.begins_with("CURVE"):
		lightning_burst(pos, Color(0.1, 0.95, 1.0), 6)
		slash_arc(pos, Color(0.1, 0.95, 1.0), vel)
		slash_arc(pos, Color(1.0, 0.15, 0.9), vel * -1.0, 2.2)
		speed_lines(Color(0.2, 0.95, 1.0), 0.8, 0.45, pos)
	elif lab.begins_with("BLOCK"):
		lightning_burst(pos, Color(1.0, 0.1, 0.3), 9, 2.8, 0.34)
		slash_arc(pos, Color(1.0, 0.1, 0.35), vel, 3.2)
		domain_sigil(floor_pos, Color(1.0, 0.1, 0.3), Color(0.62, 0.17, 1.0), 2.4, 1.6, null, "bb")
		speed_lines(Color(1.0, 0.25, 0.45), 1.0, 0.55, pos)
		fov_punch(-4.0, 0.45)
		shadow_flame("crimson", 1.8)
	elif lab.begins_with("ZERO"):
		domain_sigil(floor_pos, Color(1.0, 0.84, 0.3), Color(0.5, 0.3, 1.0), 2.0, 1.8, null, "zg")
	if tags.has("counter"):
		impact_frame(Color(1.0, 0.55, 0.15), 0.1, 0.01)
		lightning_burst(pos, Color(1.0, 0.6, 0.15), 6)
		slash_arc(pos, Color(1.0, 0.55, 0.15), vel)
	if tags.has("one_two"):
		lightning_burst(pos, Color(0.3, 0.9, 1.0), 4, 1.8, 0.22)
		slash_arc(pos, Color(0.35, 0.9, 1.0), vel, 2.0, 0.2)
	if strength >= 0.8 and speed_lines_enabled_for(lab):
		speed_lines(color, 0.6, 0.4, pos)
	var sd := _ball_screen_dir()
	if sd != Vector2.ZERO and strength >= 1.0:
		shake(0.07 * strength, 0.25, sd)


func speed_lines_enabled_for(lab: String) -> bool:
	return lab.contains("SPIKE") or lab.contains("BREAKER")


func _anime_on_active(ability_id: String, color: Color) -> void:
	speed_lines(color, 0.85, 0.5, _ball_pos(_ball_or_player_pos()))
	var me := _local_player()
	match ability_id:
		"overdrive":
			shadow_flame("shadow", 6.0, false, "od")
			if me != null:
				eye_trail(me, _palette("shadow")["eye"], 6.0, "od")
			sigil_under_player(Color("#5ce6ff"), Color("#b44cff"), 1.8, 2.5, "od")
			fov_punch(-2.5, 0.35)
		"sprint_burst":
			shadow_flame("teal", 4.0, false, "sb")
			fov_punch(2.0, 0.4)
		"boom_jump":
			shadow_flame("teal", 2.2, false, "bj")
			fov_punch(2.5, 0.35)
		"zero_g_set":
			sigil_under_player(Color(1.0, 0.84, 0.3), Color(0.5, 0.3, 1.0), 2.0, 2.0, "zg")


func _anime_on_style(style: String, color: Color) -> void:
	impact_frame(color, 0.13, 0.012)
	speed_lines(color, 0.9, 0.6)
	var kind := "teal" if style == "Sky King" or style == "Conductor" or style == "Guardian" else "shadow"
	if style == "Triple Threat":
		kind = "crimson"
	shadow_flame(kind, 3.5, style == "Triple Threat", "style")
	sigil_under_player(color, Color("#9a2bff"), 2.2, 3.5, "style")
	fov_punch(-3.5, 0.45)
	var me := _local_player()
	if me != null and (style == "Sky King" or style == "Timeskip Ace"):
		eye_trail(me, _palette(kind)["eye"], 8.0, "style")


# --- F5 Showcase Demo ---------------------------------------------------------------
# ~10 s choreographed tour. In a match it also drives the 3D effects; on menu.tscn it
# plays the screen-space sequence and finishes with the draft overlay.

var _demo_gen := 0
var _demo_running := false


func is_demo_running() -> bool:
	return _demo_running


func run_showcase(draft_overlay: Node = null, run_state_ref = null) -> void:
	if _demo_running:
		return
	_demo_running = true
	_demo_gen += 1
	var gen := _demo_gen
	var in_match := _main_node() != null
	var steps: Array = [
		[0.0, "style"], [1.9, "meteor"], [3.3, "curve"], [4.6, "zero_g"],
		[5.9, "block_breaker"], [7.5, "fever"], [9.2, "restore"], [9.6, "draft"]
	]
	var t := 0.0
	for step in steps:
		var wait: float = float(step[0]) - t
		if wait > 0.0:
			await get_tree().create_timer(wait).timeout
		if gen != _demo_gen or not is_inside_tree():
			return
		t = float(step[0])
		_demo_step(str(step[1]), in_match, draft_overlay, run_state_ref)
	# Draft stays up briefly, then closes if the user has not picked.
	await get_tree().create_timer(2.2).timeout
	if gen != _demo_gen:
		return
	if draft_overlay != null and is_instance_valid(draft_overlay) and draft_overlay.visible and draft_overlay.has_method("hide_draft"):
		draft_overlay.hide_draft()
	_demo_running = false


func _demo_step(step: String, in_match: bool, draft_overlay: Node, rs) -> void:
	var pos := _ball_pos(Vector3(0, 1.8, 0))
	match step:
		"style":
			on_style_transform("Sky King")
			combo_chip("SHOWCASE DEMO", tier_color("Godly"))
		"meteor":
			on_ball_state_changed("meteor")
			banner("METEOR SPIKE!", "Common")
			on_power_strike(pos, "METEOR SPIKE!", Color(1.0, 0.40, 0.05), 1.1)
		"curve":
			on_ball_state_changed("curve")
			banner("CURVE SPIKE!", "Godly")
			on_power_strike(pos, "CURVE SPIKE!", Color(0.15, 0.90, 1.0), 0.9)
		"zero_g":
			on_ball_state_changed("zero_g")
			banner("ZERO-G SET!", "Legendary")
			on_power_strike(pos, "ZERO-G SET!", Color(1.0, 0.88, 0.40), 0.8)
			if not in_match:
				domain_sigil(Vector3.ZERO, Color(1.0, 0.84, 0.3), Color(0.5, 0.3, 1.0), 2.0, 1.5, null, "demo_zg")
		"block_breaker":
			on_ball_state_changed("block_breaker")
			banner("BLOCK BREAKER!", "Secret")
			on_power_strike(pos, "BLOCK BREAKER!", Color(0.90, 0.10, 0.45), 1.4)
			shake(0.15, 0.45, _ball_screen_dir())
		"fever":
			on_ball_state_changed("normal")
			on_ball_state_changed("rally_fever")
			combo_chip("COUNTER x1.30", Color(1.0, 0.55, 0.15))
			combo_chip("ONE-TWO x1.25", Color(0.25, 0.85, 1.0))
			screen_flash(tier_color("Legendary"), 0.6)
			speed_lines(Color("#ffcc29"), 0.9, 1.2)
		"restore":
			on_ball_state_changed("rally_end")
			on_ball_state_changed("normal")
			end_fx("fever")
			end_fx("style")
			_stop_fov()
			for tier in ["Common", "Uncommon", "Rare"]:
				combo_chip(tier.to_upper(), tier_color(tier))
		"draft":
			if draft_overlay != null and is_instance_valid(draft_overlay) and draft_overlay.has_method("show_draft"):
				var ItemDB = preload("items.gd")
				var owned: Array = rs.owned_ids if rs != null else []
				var counts: Dictionary = rs.tag_counts() if rs != null else {}
				draft_overlay.show_draft(ItemDB.roll_choices(3, owned), counts, "Showcase Demo - Draft 1 of 3")
