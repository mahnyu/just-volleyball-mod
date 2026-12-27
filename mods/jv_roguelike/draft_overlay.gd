extends CanvasLayer
## Minimal draft card overlay for both 3v3 Tournament (3 cards) and ROUNDS PvP (5 cards).

signal item_chosen(item: Dictionary)

const ItemDB = preload("items.gd")
const Vfx = preload("vfx_manager.gd")
const UiTheme = preload("ui_theme.gd")
const CARD_SIZE := Vector2(230, 300)

var _choices: Array = []
var _backdrop: ColorRect
var _title_label: Label
var _cards_row: HBoxContainer


var _paused_by_us := false
var _mouse_unlocked := false
var _prev_mouse_mode := Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 110
	visible = false

	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.10, 0.14, 0.28, 0.55)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.add_child(center)

	# Sunny yellow shell
	var shell := PanelContainer.new()
	shell.add_theme_stylebox_override("panel", UiTheme.make_shell_box(18))
	center.add_child(shell)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	shell.add_child(vbox)

	var head := HBoxContainer.new()
	vbox.add_child(head)
	_title_label = Label.new()
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_text(_title_label, 28, UiTheme.CHARCOAL)
	head.add_child(_title_label)
	var close := Button.new()
	close.text = "✕"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(36, 36)
	var cb := UiTheme.make_circle_box(UiTheme.CRIMSON)
	close.add_theme_stylebox_override("normal", cb)
	close.add_theme_stylebox_override("hover", UiTheme.make_circle_box(UiTheme.CRIMSON.lightened(0.15)))
	close.add_theme_stylebox_override("pressed", cb)
	UiTheme.style_text(close, 16, UiTheme.WHITE)
	close.pressed.connect(hide_draft)
	head.add_child(close)

	# White inner body
	var body := PanelContainer.new()
	body.add_theme_stylebox_override("panel", UiTheme._box(UiTheme.LAVENDER.lerp(Color.WHITE, 0.6), Color(0, 0, 0, 0), 0, 18, 14))
	vbox.add_child(body)
	_cards_row = HBoxContainer.new()
	_cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_row.add_theme_constant_override("separation", 14)
	body.add_child(_cards_row)

	var hint := Label.new()
	hint.text = "click a card or press its number  ·  esc to close"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_text(hint, 13, UiTheme.CHARCOAL.lightened(0.25), false)
	vbox.add_child(hint)


func show_draft(choices: Array, tag_counts: Dictionary, title: String) -> void:
	_choices = choices
	_title_label.text = title.to_lower()
	for c in _cards_row.get_children():
		_cards_row.remove_child(c)
		c.queue_free()

	visible = true
	_pause_if_in_match()
	_unlock_mouse()
	_backdrop.modulate.a = 0.0
	_backdrop.create_tween().tween_property(_backdrop, "modulate:a", 1.0, 0.18)
	for i in range(choices.size()):
		var item: Dictionary = choices[i]
		var card := _make_card(i, item, tag_counts)
		_cards_row.add_child(card)
		_pop_in(card, 0.06 * i)


func _hover(card: Control, on: bool) -> void:
	if not is_instance_valid(card):
		return
	card.pivot_offset = card.size * 0.5
	card.z_index = 1 if on else 0
	var tier_col: Color = card.get_meta("tier_color", UiTheme.CYAN)
	card.add_theme_stylebox_override("panel", UiTheme.make_card_box(tier_col, on))
	var tw := card.create_tween().set_parallel(true)
	tw.tween_property(card, "scale", Vector2(1.07, 1.07) if on else Vector2.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _pop_in(card: Control, delay: float) -> void:
	card.pivot_offset = CARD_SIZE * 0.5
	card.modulate.a = 0.0
	var tween := card.create_tween().set_parallel(true)
	tween.tween_property(card, "scale", Vector2.ONE, 0.28).from(Vector2(0.6, 0.6)).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(card, "modulate:a", 1.0, 0.18).set_delay(delay)


func hide_draft() -> void:
	visible = false
	_restore_mouse()
	_restore_pause()


func _unlock_mouse() -> void:
	if not _mouse_unlocked:
		_prev_mouse_mode = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_mouse_unlocked = true


func _restore_mouse() -> void:
	if _mouse_unlocked:
		_mouse_unlocked = false
		Input.mouse_mode = _prev_mouse_mode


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
	_restore_mouse()
	_restore_pause()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			hide_draft()
			return
		var idx: int = event.keycode - KEY_1
		if idx >= 0 and idx < _choices.size():
			_pick(idx)


func _label(text: String, size: int, color: Color, wrap: bool = false, bold: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.style_text(l, size, color, bold)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _make_card(idx: int, item: Dictionary, tag_counts: Dictionary) -> PanelContainer:
	var color: Color = UiTheme.tier_color(str(item.get("tier", "Common")))
	var card := PanelContainer.new()
	card.custom_minimum_size = CARD_SIZE
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.set_meta("tier_color", color)
	card.add_theme_stylebox_override("panel", UiTheme.make_card_box(color, false))

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(v)

	# Header: rounded-square icon badge + title + tier pill
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	var name_s := str(item.get("name", "?"))
	var badge := Label.new()
	badge.text = name_s.substr(0, 1).to_lower()
	badge.custom_minimum_size = Vector2(44, 44)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.style_text(badge, 24, UiTheme.text_on(color))
	badge.add_theme_stylebox_override("normal", UiTheme._box(color, color.darkened(0.15), 2, 12, 2))
	top.add_child(badge)
	var tcol := VBoxContainer.new()
	tcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tcol.alignment = BoxContainer.ALIGNMENT_CENTER
	tcol.add_theme_constant_override("separation", 3)
	tcol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(tcol)
	tcol.add_child(_label(name_s.to_lower(), 19, UiTheme.CHARCOAL, true))
	var meta := HBoxContainer.new()
	meta.add_theme_constant_override("separation", 6)
	meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tcol.add_child(meta)
	var tier := _label(str(item.get("tier", "Common")).to_lower(), 11, UiTheme.text_on(color))
	tier.add_theme_stylebox_override("normal", UiTheme.make_pill_box(color, true))
	meta.add_child(tier)
	meta.add_child(_label(str(item.get("category", "")).to_lower(), 11, UiTheme.MUTED, false, false))

	# Description
	var desc := _label(str(item.get("desc", "")), 14, UiTheme.CHARCOAL.lightened(0.2), true, false)
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(desc)

	# Tag capsules
	var passive: bool = item.get("kind", "passive") != "active"
	var pills := HFlowContainer.new()
	pills.add_theme_constant_override("h_separation", 5)
	pills.add_theme_constant_override("v_separation", 4)
	pills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pills)
	for t in item.get("tags", []):
		var have := int(tag_counts.get(t, 0))
		var txt := "#%s %d/3" % [str(t).to_lower(), mini(have, 3)]
		var hot := passive and have == 2 and ItemDB.TRANSFORMATIONS.has(t)
		if hot:
			txt += " ▸ %s!" % str(ItemDB.TRANSFORMATIONS[t]).to_lower()
		var pl := _label(txt, 11, UiTheme.CHARCOAL, false, have >= 1)
		pl.add_theme_stylebox_override("normal", UiTheme.make_pill_box(UiTheme.YELLOW if hot else UiTheme.LAVENDER, true))
		pills.add_child(pl)

	# Blue capsule "[n] pick"
	var choose := _label("[%d]  pick" % (idx + 1), 15, UiTheme.WHITE)
	choose.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pb := UiTheme.make_pill_box(UiTheme.BLUE, true)
	pb.content_margin_top = 6
	pb.content_margin_bottom = 6
	choose.add_theme_stylebox_override("normal", pb)
	v.add_child(choose)

	card.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_pick(idx))
	card.mouse_entered.connect(func(): _hover(card, true))
	card.mouse_exited.connect(func(): _hover(card, false))
	return card


func _pick(idx: int) -> void:
	if idx < 0 or idx >= _choices.size():
		return
	var chosen: Dictionary = _choices[idx]
	hide_draft()
	emit_signal("item_chosen", chosen)
