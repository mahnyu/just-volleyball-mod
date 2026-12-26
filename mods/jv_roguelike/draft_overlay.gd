extends CanvasLayer
## Minimal draft card overlay for both 3v3 Tournament (3 cards) and ROUNDS PvP (5 cards).

signal item_chosen(item: Dictionary)

var _choices: Array = []
var _backdrop: ColorRect
var _title_label: Label
var _cards_row: HBoxContainer


func _ready() -> void:
	layer = 110
	visible = false

	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.03, 0.04, 0.07, 0.80)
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
	_title_label.add_theme_font_size_override("font_size", 24)
	_title_label.add_theme_color_override("font_color", Color(1, 0.96, 0.88))
	vbox.add_child(_title_label)

	_cards_row = HBoxContainer.new()
	_cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_row.add_theme_constant_override("separation", 16)
	vbox.add_child(_cards_row)

	var hint := Label.new()
	hint.text = "Click a card or press 1–%d  |  F9 / Esc to close" % 5
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.75, 0.80, 0.88))
	vbox.add_child(hint)


func show_draft(choices: Array, tag_counts: Dictionary, title: String) -> void:
	_choices = choices
	_title_label.text = title
	for c in _cards_row.get_children():
		c.queue_free()

	for i in range(choices.size()):
		var item: Dictionary = choices[i]
		_cards_row.add_child(_make_card(i, item, tag_counts))
	visible = true


func hide_draft() -> void:
	visible = false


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
	btn.custom_minimum_size = Vector2(210, 220)
	var tag_parts: Array[String] = []
	for t in item.get("tags", []):
		tag_parts.append("#%s (%d/3)" % [t, int(tag_counts.get(t, 0))])
	btn.text = "[%d] %s\n%s · %s\n\n%s\n\n%s" % [
		idx + 1,
		item.get("name", "?"),
		item.get("tier", "Common"),
		item.get("category", ""),
		item.get("desc", ""),
		"  ".join(tag_parts)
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
