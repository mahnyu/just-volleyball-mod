extends CanvasLayer
## Roulette-style random Active Ability roller. Cycles all actives with decelerating ticks,
## lands on a random one, then emits rolled(item). Never leaves the tree paused.

signal rolled(item: Dictionary)

const UiTheme = preload("ui_theme.gd")
const ItemDB = preload("items.gd")

const ROLL_TIME := 2.2
const TICK_FAST := 0.05
const TICK_SLOW := 0.28
const AUTO_CONTINUE := 1.1

var _pool: Array = []
var _rng := RandomNumberGenerator.new()
var _last_id := ""
var _final: Dictionary = {}
var _shown: Dictionary = {}
var _elapsed := 0.0
var _next_tick := 0.0
var _cursor := 0
var _state := "idle"  # idle | rolling | landed
var _landed_t := 0.0
var _paused_by_us := false

var _backdrop: ColorRect
var _shell: PanelContainer
var _header: Label
var _card: PanelContainer
var _badge: Label
var _name: Label
var _tier: Label
var _desc: Label
var _btn: Button
var _banner: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 115
	visible = false
	_build_ui()


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.10, 0.14, 0.28, 0.55)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.add_child(center)

	_shell = PanelContainer.new()
	_shell.add_theme_stylebox_override("panel", UiTheme.make_shell_box(18))
	center.add_child(_shell)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_shell.add_child(v)

	_header = Label.new()
	_header.text = "rolling your active..."
	_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_text(_header, 28, UiTheme.CHARCOAL)
	v.add_child(_header)

	var body := PanelContainer.new()
	body.add_theme_stylebox_override("panel", UiTheme._box(UiTheme.WHITE, Color(0, 0, 0, 0), 0, 18, 16))
	v.add_child(body)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(380, 150)
	_card.add_theme_stylebox_override("panel", UiTheme.make_card_box(UiTheme.BLUE, false))
	body.add_child(_card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_card.add_child(row)

	_badge = Label.new()
	_badge.custom_minimum_size = Vector2(72, 72)
	_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiTheme.style_text(_badge, 38, UiTheme.WHITE)
	row.add_child(_badge)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 6)
	row.add_child(col)
	_name = Label.new()
	UiTheme.style_text(_name, 26, UiTheme.CHARCOAL)
	col.add_child(_name)
	var meta := HBoxContainer.new()
	col.add_child(meta)
	_tier = Label.new()
	UiTheme.style_text(_tier, 12, UiTheme.WHITE)
	meta.add_child(_tier)
	_desc = Label.new()
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size = Vector2(250, 0)
	UiTheme.style_text(_desc, 14, UiTheme.CHARCOAL.lightened(0.2), false)
	col.add_child(_desc)

	_banner = Label.new()
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_text(_banner, 18, UiTheme.BLUE)
	_banner.text = " "
	v.add_child(_banner)

	_btn = Button.new()
	_btn.text = "continue"
	_btn.focus_mode = Control.FOCUS_NONE
	_btn.custom_minimum_size = Vector2(0, 44)
	UiTheme.apply_button(_btn, UiTheme.BLUE, 18, 999, 8)
	_btn.pressed.connect(_finish)
	_btn.disabled = true
	v.add_child(_btn)


## Public: begin a roll over the given pool of active items (Array of Dictionary).
func start_roll(actives: Array) -> bool:
	_pool = actives.filter(func(x): return x is Dictionary and x.get("kind", "passive") == "active")
	if _pool.is_empty():
		return false
	if _state == "rolling":
		return true
	_rng.randomize()
	var pick_pool: Array = _pool
	if _pool.size() > 1 and _last_id != "":
		var filtered: Array = _pool.filter(func(x): return str(x.get("id", "")) != _last_id)
		if not filtered.is_empty():
			pick_pool = filtered
	_final = ItemDB.weighted_pick_one(pick_pool, 0.0, _rng)
	_last_id = str(_final.get("id", ""))
	_elapsed = 0.0
	_next_tick = 0.0
	_cursor = _rng.randi_range(0, _pool.size() - 1)
	_state = "rolling"
	_header.text = "rolling your active..."
	_banner.text = " "
	_btn.disabled = true
	visible = true
	_pause_if_in_match()
	_backdrop.modulate.a = 0.0
	_backdrop.create_tween().tween_property(_backdrop, "modulate:a", 1.0, 0.15)
	return true


func is_rolling() -> bool:
	return visible and _state != "idle"


func _process(delta: float) -> void:
	if not visible:
		return
	if _state == "rolling":
		_elapsed += delta
		if _elapsed >= ROLL_TIME:
			_land()
			return
		_next_tick -= delta
		if _next_tick <= 0.0:
			var p := clampf(_elapsed / ROLL_TIME, 0.0, 1.0)
			_next_tick = lerpf(TICK_FAST, TICK_SLOW, p * p)
			_cursor = (_cursor + 1) % _pool.size()
			var it: Dictionary = _pool[_cursor]
			if _pool.size() > 1 and it == _shown:
				_cursor = (_cursor + 1) % _pool.size()
				it = _pool[_cursor]
			_show(it, false)
	elif _state == "landed":
		_landed_t += delta
		if _landed_t >= AUTO_CONTINUE:
			_finish()


func _show(item: Dictionary, final: bool) -> void:
	_shown = item
	var color: Color = UiTheme.tier_color(str(item.get("tier", "Common")))
	_card.add_theme_stylebox_override("panel", UiTheme.make_card_box(color, final))
	var n := str(item.get("name", "?"))
	_name.text = n.to_lower()
	_badge.text = n.substr(0, 1).to_lower()
	_badge.add_theme_stylebox_override("normal", UiTheme._box(color, color.darkened(0.15), 2, 16, 2))
	_tier.text = str(item.get("tier", "Common")).to_lower()
	_tier.add_theme_stylebox_override("normal", UiTheme.make_pill_box(color, true))
	_tier.add_theme_color_override("font_color", UiTheme.text_on(color))
	_tier.add_theme_color_override("font_outline_color", UiTheme.text_on(color))
	_desc.text = str(item.get("desc", "")) if final else ""
	# scale pop
	_card.pivot_offset = _card.size * 0.5
	var tw := _card.create_tween()
	tw.tween_property(_card, "scale", Vector2(1.06, 1.06) if not final else Vector2(1.14, 1.14), 0.05)
	tw.tween_property(_card, "scale", Vector2.ONE, 0.12 if not final else 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _land() -> void:
	_state = "landed"
	_landed_t = 0.0
	_show(_final, true)
	_header.text = "you got:"
	_banner.text = "★ %s! ★" % str(_final.get("name", "?")).to_lower()
	_btn.disabled = false
	var color: Color = UiTheme.tier_color(str(_final.get("tier", "Common")))
	_banner.add_theme_color_override("font_color", color)
	_banner.add_theme_color_override("font_outline_color", color)
	_shell.pivot_offset = _shell.size * 0.5
	var tw := _shell.create_tween()
	tw.tween_property(_shell, "scale", Vector2(1.05, 1.05), 0.1)
	tw.tween_property(_shell, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _input(event: InputEvent) -> void:
	if not visible or _state == "idle":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE:
			get_viewport().set_input_as_handled()
			if _state == "rolling":
				_elapsed = ROLL_TIME  # skip to the result
			else:
				_finish()


func _finish() -> void:
	if _state != "landed":
		return
	_state = "idle"
	visible = false
	_restore_pause()
	var item := _final
	rolled.emit(item)


func _in_main() -> bool:
	if not is_inside_tree():
		return false
	var cur := get_tree().current_scene
	return cur != null and cur.scene_file_path.ends_with("main.tscn")


func _pause_if_in_match() -> void:
	if _in_main() and not get_tree().paused:
		get_tree().paused = true
		_paused_by_us = true


func _restore_pause() -> void:
	if _paused_by_us:
		_paused_by_us = false
		if is_inside_tree():
			get_tree().paused = false


func _exit_tree() -> void:
	_restore_pause()
