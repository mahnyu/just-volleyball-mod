extends RefCounted
## Shared UI theme for JVRLMod, matched to Just Volleyball's real UI (reference frames):
## bright, flat, rounded, capsule pills, sunny-yellow shells with white bodies, lowercase bold labels.
## All procedural (StyleBoxFlat) - no external assets.

const YELLOW := Color("#FDE047")
const WHITE := Color("#FFFFFF")
const BLUE := Color("#3B74F6")
const LAVENDER := Color("#E7EBF3")
const CHARCOAL := Color("#232730")
const CRIMSON := Color("#C9214B")
const MINT := Color("#5CE08A")
const PINK := Color("#F046A8")
const MUTED := Color("#6B7385")
const YELLOW_DEEP := Color("#E9C92B")

# Legacy aliases (older call sites)
const CYAN := BLUE
const GOLD := YELLOW
const CORAL := CRIMSON
const TEXT := CHARCOAL
const TEXT_DIM := MUTED
const EDGE := Color("#D5DBE8")
const EDGE_DIM := Color("#D5DBE8")
const INK := WHITE
const SHADOW := Color(0.10, 0.12, 0.2, 0.22)

const TIER_COLORS := {
	"Common": Color("#4CB86E"),
	"Uncommon": Color("#14B8A6"),
	"Rare": Color("#3B74F6"),
	"Legendary": Color("#F59E0B"),
	"Godly": Color("#A855F7"),
	"Secret": Color("#C9214B"),
}

static var _font: Font = null


static func tier_color(tier: String) -> Color:
	return TIER_COLORS.get(tier, BLUE)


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


## Bold, rounded-feel lowercase-friendly text. Faux-bold via same-color 1px outline.
static func style_text(c: Control, size: int, color: Color = CHARCOAL, bold: bool = true) -> void:
	if c == null:
		return
	var tree := (c.get_tree() if c.is_inside_tree() else Engine.get_main_loop()) as SceneTree
	var f := borrow_font(tree)
	if f != null:
		c.add_theme_font_override("font", f)
	c.add_theme_font_size_override("font_size", size)
	c.add_theme_color_override("font_color", color)
	c.add_theme_constant_override("outline_size", 1 if bold else 0)
	c.add_theme_color_override("font_outline_color", color)


static func _box(bg: Color, border: Color, bw: int, radius: int, margin: int, shadow: int = 0, shadow_color: Color = SHADOW) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	s.anti_aliasing = true
	if shadow > 0:
		s.shadow_color = shadow_color
		s.shadow_size = shadow
		s.shadow_offset = Vector2(0, 2)
	return s


## Sunny yellow outer shell (24px radius).
static func make_shell_box(margin: int = 14) -> StyleBoxFlat:
	return _box(YELLOW, YELLOW_DEEP, 2, 24, margin, 6)


## White rounded inner body / HUD card (18px radius) with a soft border.
static func make_panel_box(accent: Color = LAVENDER) -> StyleBoxFlat:
	var edge := EDGE if accent == BLUE or accent == YELLOW or accent == MINT or accent == CYAN else accent
	return _box(WHITE, edge, 2, 18, 8, 4)


## Capsule pill. filled=true -> solid accent bg; otherwise lavender idle.
static func make_pill_box(accent: Color = BLUE, filled: bool = false) -> StyleBoxFlat:
	var bg := accent if filled else LAVENDER
	var s := _box(bg, Color(0, 0, 0, 0), 0, 999, 3)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	return s


## Text colour that reads on the given pill/button background.
static func text_on(bg: Color) -> Color:
	return CHARCOAL if bg.get_luminance() > 0.55 else WHITE


## Capsule button styles for a flat colour.
static func make_button_boxes(tint: Color = BLUE, _radius: int = 999, margin: int = 6) -> Dictionary:
	var n := _box(tint, tint.darkened(0.12), 2, 999, margin)
	n.content_margin_left = margin + 8
	n.content_margin_right = margin + 8
	var h := _box(tint.lightened(0.12), tint.darkened(0.05), 2, 999, margin, 5)
	h.content_margin_left = margin + 8
	h.content_margin_right = margin + 8
	var p := _box(tint.darkened(0.12), tint.darkened(0.25), 2, 999, margin)
	p.content_margin_left = margin + 8
	p.content_margin_right = margin + 8
	var f := _box(Color(0, 0, 0, 0), CHARCOAL, 2, 999, margin)
	f.draw_center = false
	var d := _box(LAVENDER, EDGE, 1, 999, margin)
	return {"normal": n, "hover": h, "pressed": p, "focus": f, "disabled": d}


static func apply_button(b: Button, tint: Color = BLUE, size: int = 14, radius: int = 999, margin: int = 6) -> void:
	var bx := make_button_boxes(tint, radius, margin)
	for k in bx:
		b.add_theme_stylebox_override(k, bx[k])
	var tc := text_on(tint)
	style_text(b, size, tc)
	b.add_theme_color_override("font_hover_color", tc)
	b.add_theme_color_override("font_pressed_color", tc)
	b.add_theme_color_override("font_focus_color", tc)


## White card with tier-coloured border (draft cards).
static func make_card_box(tier_col: Color, hovered: bool = false) -> StyleBoxFlat:
	var s := _box(WHITE, tier_col, 4 if hovered else 3, 18, 14, 14 if hovered else 4, Color(tier_col.r, tier_col.g, tier_col.b, 0.35 if hovered else 0.2))
	s.shadow_offset = Vector2(0, 4)
	return s


## Round colour disc (close buttons, keycaps).
static func make_circle_box(bg: Color) -> StyleBoxFlat:
	var s := _box(bg, bg.darkened(0.15), 2, 999, 4)
	return s
