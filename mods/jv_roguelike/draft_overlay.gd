extends CanvasLayer
## Minimal draft card overlay for both 3v3 Tournament (3 cards) and ROUNDS PvP (5 cards).

signal item_chosen(item: Dictionary)

const ItemDB = preload("items.gd")
const Vfx = preload("vfx_manager.gd")
const UiTheme = preload("ui_theme.gd")
const CARD_SIZE := Vector2(210, 240)

var _choices: Array = []
var _backdrop: ColorRect
var _title_label: Label
var _cards_row: HBoxContainer


var _paused_by_us := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 110
	visible = false

	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.02, 0.035, 0.07, 0.78)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	center.add_child(vbox)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_text(_title_label, 28, UiTheme.TEXT)
	_title_label.add_theme_constant_override("outline_size", 6)
	vbox.add_child(_title_label)

	_cards_row = HBoxContainer.new()
	_cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_row.add_theme_constant_override("separation", 16)
	vbox.add_child(_cards_row)

	var hint := Label.new()
	hint.text = "Click a card or press its number  |  F9 / Esc to close"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_text(hint, 13, UiTheme.TEXT_DIM, false)
	vbox.add_child(hint)


func show_draft(choices: Array, tag_counts: Dictionary, title: String) -> void:
	_choices = choices
	_title_label.text = title.to_upper()
	for c in _cards_row.get_children():
		_cards_row.remove_child(c)
		c.queue_free()

	visible = true
	_pause_if_in_match()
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
	var tw := card.create_tween().set_parallel(true)
	tw.tween_property(card, "scale", Vector2(1.07, 1.07) if on else Vector2.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _pop_in(card: Button, delay: float) -> void:
	card.pivot_offset = CARD_SIZE * 0.5
	card.modulate.a = 0.0
	var tween := card.create_tween().set_parallel(true)
	tween.tween_property(card, "scale", Vector2.ONE, 0.28).from(Vector2(0.6, 0.6)).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(card, "modulate:a", 1.0, 0.18).set_delay(delay)


func _tag_progress(item: Dictionary, tag_counts: Dictionary) -> String:
	var lines: Array[String] = []
	var passive: bool = item.get("kind", "passive") != "active"
	for t in item.get("tags", []):
		var have := int(tag_counts.get(t, 0))
		var line := "◆ #%s %d/3" % [t, mini(have, 3)]
		if passive and have == 2 and ItemDB.TRANSFORMATIONS.has(t):
			line += "  >> %s!" % ItemDB.TRANSFORMATIONS[t]
		lines.append(line)
	return "\n".join(lines)


func hide_draft() -> void:
	visible = false
	_restore_pause()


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


func _make_card(idx: int, item: Dictionary, tag_counts: Dictionary) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = CARD_SIZE
	var color: Color = Vfx.tier_color(item.get("tier", "Common"))
	btn.add_theme_stylebox_override("normal", UiTheme.make_card_box(color, false))
	btn.add_theme_stylebox_override("hover", UiTheme.make_card_box(color, true))
	btn.add_theme_stylebox_override("pressed", UiTheme.make_card_box(color, true))
	var focus := UiTheme.make_card_box(color, true)
	focus.draw_center = false
	btn.add_theme_stylebox_override("focus", focus)
	UiTheme.style_text(btn, 15, color.lerp(Color.WHITE, 0.7), false)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	btn.pivot_offset = CARD_SIZE * 0.5
	btn.mouse_entered.connect(func(): _hover(btn, true))
	btn.mouse_exited.connect(func(): _hover(btn, false))
	btn.text = "[%d]  %s\n%s · %s\n\n%s\n\n%s" % [
		idx + 1,
		str(item.get("name", "?")).to_upper(),
		str(item.get("tier", "Common")).to_upper(),
		item.get("category", ""),
		item.get("desc", ""),
		_tag_progress(item, tag_counts)
	]
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.pressed.connect(func(): _pick(idx))
	return btn


func _pick(idx: int) -> void:
	if idx < 0 or idx >= _choices.size():
		return
	var chosen: Dictionary = _choices[idx]
	hide_draft()
	emit_signal("item_chosen", chosen)
