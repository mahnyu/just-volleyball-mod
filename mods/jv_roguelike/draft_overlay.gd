extends CanvasLayer
## Minimal draft card overlay for both 3v3 Tournament (3 cards) and ROUNDS PvP (5 cards).

signal item_chosen(item: Dictionary)

const ItemDB = preload("items.gd")
const Vfx = preload("vfx_manager.gd")
const CARD_SIZE := Vector2(210, 240)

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
	hint.text = "Click a card or press its number  |  F9 / Esc to close"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.75, 0.80, 0.88))
	vbox.add_child(hint)


func show_draft(choices: Array, tag_counts: Dictionary, title: String) -> void:
	_choices = choices
	_title_label.text = title
	for c in _cards_row.get_children():
		_cards_row.remove_child(c)
		c.queue_free()

	visible = true
	_backdrop.modulate.a = 0.0
	_backdrop.create_tween().tween_property(_backdrop, "modulate:a", 1.0, 0.18)
	for i in range(choices.size()):
		var item: Dictionary = choices[i]
		var card := _make_card(i, item, tag_counts)
		_cards_row.add_child(card)
		_pop_in(card, 0.06 * i)


func _pop_in(card: Button, delay: float) -> void:
	card.pivot_offset = CARD_SIZE * 0.5
	card.modulate.a = 0.0
	var tween := card.create_tween().set_parallel(true)
	tween.tween_property(card, "scale", Vector2.ONE, 0.28).from(Vector2(0.6, 0.6)).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(card, "modulate:a", 1.0, 0.18).set_delay(delay)


func _card_style(color: Color, fill: float, border: int, glow: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.08, 0.12, 0.96).lerp(Color(color.r, color.g, color.b, 0.98), fill)
	style.border_color = color
	style.set_border_width_all(border)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(12)
	style.shadow_color = Color(color.r, color.g, color.b, 0.55)
	style.shadow_size = glow
	return style


func _tag_progress(item: Dictionary, tag_counts: Dictionary) -> String:
	var lines: Array[String] = []
	var passive: bool = item.get("kind", "passive") != "active"
	for t in item.get("tags", []):
		var have := int(tag_counts.get(t, 0))
		var line := "#%s %d/3" % [t, mini(have, 3)]
		if passive and have == 2 and ItemDB.TRANSFORMATIONS.has(t):
			line += "  >> %s!" % ItemDB.TRANSFORMATIONS[t]
		lines.append(line)
	return "\n".join(lines)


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
	btn.custom_minimum_size = CARD_SIZE
	var color: Color = Vfx.tier_color(item.get("tier", "Common"))
	btn.add_theme_stylebox_override("normal", _card_style(color, 0.04, 2, 4))
	btn.add_theme_stylebox_override("hover", _card_style(color, 0.18, 4, 18))
	btn.add_theme_stylebox_override("pressed", _card_style(color, 0.30, 4, 10))
	var focus := _card_style(color, 0.0, 4, 14)
	focus.draw_center = false
	btn.add_theme_stylebox_override("focus", focus)
	btn.add_theme_color_override("font_color", color.lerp(Color.WHITE, 0.65))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	btn.text = "[%d] %s\n%s · %s\n\n%s\n\n%s" % [
		idx + 1,
		item.get("name", "?"),
		item.get("tier", "Common"),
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
