extends RefCounted
## Shared sporty UI theme for JVRLMod: slate glass panels, crisp light borders,
## vivid mint/cyan/gold/coral accents, chamfer-feel (tight radii), compact hard drop shadows.
## All procedural (StyleBoxFlat) - no external assets.

const INK := Color(0.055, 0.075, 0.115, 0.94)       # slate glass
const INK_SOLID := Color(0.075, 0.10, 0.15, 1.0)
const EDGE := Color(0.88, 0.94, 1.0, 0.92)           # crisp light border
const EDGE_DIM := Color(0.62, 0.72, 0.85, 0.55)
const TEXT := Color(0.96, 0.98, 1.0)
const TEXT_DIM := Color(0.68, 0.76, 0.88)
const MINT := Color(0.30, 0.95, 0.72)
const CYAN := Color(0.25, 0.85, 1.0)
const GOLD := Color(1.0, 0.80, 0.22)
const CORAL := Color(1.0, 0.36, 0.40)
const SHADOW := Color(0.0, 0.0, 0.05, 0.55)

static var _font: Font = null
static var _font_tried := false


## Safely borrow the live game's UI font (from Hud / Menu). Returns null if unavailable.
static func borrow_font(tree: SceneTree) -> Font:
	if _font != null:
		return _font
	if tree == null or tree.root == null:
		return null
	for path in ["/root/Main/UiLayer/Hud", "/root/Menu", "/root/Main/UiLayer"]:
		var n := tree.root.get_node_or_null(path)
		if n is Control and is_instance_valid(n):
			var f: Font = (n as Control).get_theme_default_font()
			if f == null:
				f = (n as Control).get_theme_font("font", "Label")
			if f != null:
				_font = f
				return _font
	return null


## Apply borrowed font (if any) + bold-feel outline to a Label/Button.
static func style_text(c: Control, size: int, color: Color = TEXT, bold: bool = true) -> void:
	if c == null:
		return
	var f := borrow_font(c.get_tree() if c.is_inside_tree() else Engine.get_main_loop() as SceneTree)
	if f != null:
		c.add_theme_font_override("font", f)
	c.add_theme_font_size_override("font_size", size)
	c.add_theme_color_override("font_color", color)
	if bold:
		c.add_theme_constant_override("outline_size", 2)
		c.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07, 0.85))


static func _box(bg: Color, border: Color, bw: int, radius: int, margin: int, shadow: int = 0, shadow_color: Color = SHADOW) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	# chamfer feel: asymmetric corners (sharp top-left / bottom-right)
	s.corner_radius_top_left = maxi(1, radius / 3)
	s.corner_radius_bottom_right = maxi(1, radius / 3)
	s.set_content_margin_all(margin)
	s.anti_aliasing = true
	if shadow > 0:
		s.shadow_color = shadow_color
		s.shadow_size = shadow
		s.shadow_offset = Vector2(0, 3)
	return s


static func make_panel_box(accent: Color = CYAN) -> StyleBoxFlat:
	var s := _box(INK, EDGE_DIM, 2, 10, 10, 6)
	s.border_width_top = 3
	s.border_color = EDGE_DIM.lerp(accent, 0.6)
	return s


static func make_pill_box(accent: Color = CYAN, filled: bool = false) -> StyleBoxFlat:
	var bg := Color(accent.r, accent.g, accent.b, 0.28) if filled else Color(0.04, 0.06, 0.10, 0.75)
	var s := _box(bg, accent, 1, 10, 4)
	s.set_corner_radius_all(10)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	return s


## Returns {"normal","hover","pressed","focus","disabled"} StyleBoxFlat for a tinted button.
static func make_button_boxes(tint: Color = CYAN, radius: int = 8, margin: int = 6) -> Dictionary:
	var base := tint.darkened(0.35)
	var n := _box(base, EDGE, 2, radius, margin, 3)
	n.border_width_bottom = 4
	var h := _box(tint.lightened(0.05), Color.WHITE, 2, radius, margin, 8, Color(tint.r, tint.g, tint.b, 0.5))
	h.border_width_bottom = 4
	var p := _box(tint.darkened(0.2), Color.WHITE, 2, radius, margin)
	p.border_width_bottom = 2
	p.content_margin_top = margin + 2
	var f := _box(Color(0, 0, 0, 0), GOLD, 2, radius, margin)
	f.draw_center = false
	var d := _box(Color(0.15, 0.17, 0.22, 0.8), EDGE_DIM, 1, radius, margin)
	return {"normal": n, "hover": h, "pressed": p, "focus": f, "disabled": d}


static func apply_button(b: Button, tint: Color = CYAN, size: int = 14, radius: int = 8, margin: int = 6) -> void:
	var bx := make_button_boxes(tint, radius, margin)
	for k in bx:
		b.add_theme_stylebox_override(k, bx[k])
	style_text(b, size)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)


static func make_card_box(tier_color: Color, hovered: bool = false) -> StyleBoxFlat:
	var bg := Color(0.06, 0.08, 0.125, 0.97).lerp(Color(tier_color.r, tier_color.g, tier_color.b, 0.97), 0.16 if hovered else 0.05)
	var s := _box(bg, tier_color.lerp(Color.WHITE, 0.35 if hovered else 0.0), 3 if hovered else 2, 14, 14, 22 if hovered else 8, Color(tier_color.r, tier_color.g, tier_color.b, 0.55 if hovered else 0.3))
	s.border_width_top = 8  # tier-accent top stripe
	s.shadow_offset = Vector2(0, 5)
	return s
