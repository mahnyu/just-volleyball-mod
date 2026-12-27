extends CanvasLayer
## In-game match HUD (shown in main.tscn only), stacked top-left as bright rounded pills
## in the Just Volleyball style: run pill, [Q] ability card, build strip.
## Read-only view over run_state; never mutates gameplay.

const UiTheme = preload("ui_theme.gd")

var run_state
var bootstrap: Node

var _stack: VBoxContainer
var _q_card: PanelContainer
var _q_name: Label
var _q_state: Label
var _q_bar: ProgressBar
var _q_fill: StyleBoxFlat
var _q_style: StyleBoxFlat
var _build_panel: PanelContainer
var _style_badge: Label
var _chips: HFlowContainer
var _tags: HFlowContainer
var _run_panel: PanelContainer
var _run_label: Label
var _clock := 0.0
var _sig := ""


func _ready() -> void:
	layer = 99
	visible = false
	_stack = VBoxContainer.new()
	_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stack.add_theme_constant_override("separation", 6)
	_stack.offset_left = 14.0
	_stack.offset_top = 14.0
	add_child(_stack)
	_build_run_strip()
	_build_q_card()
	_build_build_strip()


func _build_run_strip() -> void:
	_run_panel = PanelContainer.new()
	_run_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_run_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var rs := UiTheme.make_pill_box(UiTheme.YELLOW, true)
	rs.border_color = UiTheme.YELLOW_DEEP
	rs.set_border_width_all(2)
	rs.content_margin_left = 16
	rs.content_margin_right = 16
	rs.content_margin_top = 4
	rs.content_margin_bottom = 4
	_run_panel.add_theme_stylebox_override("panel", rs)
	_stack.add_child(_run_panel)
	_run_label = Label.new()
	_run_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.style_text(_run_label, 14, UiTheme.CHARCOAL)
	_run_panel.add_child(_run_label)


func _build_q_card() -> void:
	_q_card = PanelContainer.new()
	_q_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_q_card.custom_minimum_size = Vector2(250, 0)
	_q_card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_q_style = UiTheme.make_panel_box()
	_q_style.set_content_margin_all(8)
	_q_card.add_theme_stylebox_override("panel", _q_style)
	_stack.add_child(_q_card)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_q_card.add_child(row)

	var key := Label.new()
	key.text = "q"
	key.custom_minimum_size = Vector2(36, 36)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiTheme.style_text(key, 20, UiTheme.CHARCOAL)
	var kb := UiTheme._box(UiTheme.YELLOW, UiTheme.YELLOW_DEEP, 2, 999, 2)
	key.add_theme_stylebox_override("normal", kb)
	row.add_child(key)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 3)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top)
	_q_name = Label.new()
	_q_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_text(_q_name, 15, UiTheme.CHARCOAL)
	top.add_child(_q_name)
	_q_state = Label.new()
	UiTheme.style_text(_q_state, 12, UiTheme.MUTED)
	top.add_child(_q_state)

	_q_bar = ProgressBar.new()
	_q_bar.custom_minimum_size = Vector2(0, 12)
	_q_bar.max_value = 100.0
	_q_bar.show_percentage = false
	_q_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := UiTheme._box(UiTheme.LAVENDER, Color(0, 0, 0, 0), 0, 999, 0)
	_q_bar.add_theme_stylebox_override("background", back)
	_q_fill = UiTheme._box(UiTheme.BLUE, Color(0, 0, 0, 0), 0, 999, 0)
	_q_bar.add_theme_stylebox_override("fill", _q_fill)
	col.add_child(_q_bar)


func _build_build_strip() -> void:
	_build_panel = PanelContainer.new()
	_build_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_panel.custom_minimum_size = Vector2(250, 0)
	_build_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var bs := UiTheme.make_panel_box()
	bs.set_content_margin_all(8)
	_build_panel.add_theme_stylebox_override("panel", bs)
	_stack.add_child(_build_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_panel.add_child(col)

	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(head)
	var title := Label.new()
	title.text = "build"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_text(title, 13, UiTheme.MUTED)
	head.add_child(title)
	_style_badge = Label.new()
	UiTheme.style_text(_style_badge, 12, UiTheme.WHITE)
	_style_badge.add_theme_stylebox_override("normal", UiTheme.make_pill_box(UiTheme.BLUE, true))
	head.add_child(_style_badge)

	_chips = HFlowContainer.new()
	_chips.add_theme_constant_override("h_separation", 4)
	_chips.add_theme_constant_override("v_separation", 4)
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_chips)

	_tags = HFlowContainer.new()
	_tags.add_theme_constant_override("h_separation", 4)
	_tags.add_theme_constant_override("v_separation", 4)
	_tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_tags)


func _process(delta: float) -> void:
	if not visible or run_state == null:
		return
	_clock += delta
	_update_q()
	var sig := _signature()
	if sig != _sig:
		_sig = sig
		_rebuild()


func _signature() -> String:
	var ids := ",".join(PackedStringArray(run_state.owned_ids.map(func(x): return str(x))))
	var extra := ""
	if bootstrap != null:
		extra = "%s/%s/%s" % [bootstrap.get("_set_num"), bootstrap.get("_you_sets"), bootstrap.get("_opp_sets")]
	return "%s|%s|%s|%s|%s|%s|%s|%s" % [ids, run_state.current_style, run_state.mode, run_state.round_num,
		run_state.hearts, run_state.pvp_you_rounds, run_state.pvp_opp_rounds, extra]


func _update_q() -> void:
	var charge: float = run_state.active_charge
	var ready_now := charge >= 100.0
	_q_bar.value = charge
	_q_name.text = str(run_state.active_ability_name).to_lower()
	if ready_now:
		var pulse := 0.5 + 0.5 * sin(_clock * 6.0)
		_q_fill.bg_color = UiTheme.MINT.lerp(UiTheme.YELLOW, pulse)
		_q_state.text = "ready!"
		_q_state.add_theme_color_override("font_color", UiTheme.BLUE)
		_q_style.border_color = UiTheme.YELLOW.lerp(UiTheme.MINT, pulse)
		_q_style.border_width_left = 3
		_q_style.border_width_right = 3
		_q_style.border_width_top = 3
		_q_style.border_width_bottom = 3
	else:
		_q_fill.bg_color = UiTheme.BLUE
		_q_state.text = "%d%%" % int(charge)
		_q_state.add_theme_color_override("font_color", UiTheme.MUTED)
		_q_style.border_color = UiTheme.EDGE
		_q_style.set_border_width_all(2)


func _rebuild() -> void:
	var pts: int = run_state.target_points()
	if run_state.mode == "training":
		_run_label.text = "training  ·  3v3"
	elif run_state.mode == "pvp_rounds":
		_run_label.text = "rounds %d-%d  ·  first to 3  ·  ft%d" % [run_state.pvp_you_rounds, run_state.pvp_opp_rounds, pts]
	else:
		var hearts := "♥".repeat(maxi(0, run_state.hearts)) + "♡".repeat(maxi(0, run_state.max_hearts - run_state.hearts))
		_run_label.text = "r%d/3  ·  ft%d  ·  %s" % [clampi(run_state.round_num, 1, 3), pts, hearts]

	_style_badge.text = str(run_state.current_style).to_lower()

	for c in _chips.get_children():
		_chips.remove_child(c)
		c.queue_free()
	if run_state.owned_items.is_empty():
		var none := Label.new()
		none.text = "no passives yet"
		UiTheme.style_text(none, 11, UiTheme.MUTED, false)
		_chips.add_child(none)
	for it in run_state.owned_items:
		var col: Color = UiTheme.tier_color(str(it.get("tier", "Common")))
		var chip := Label.new()
		chip.text = "● " + str(it.get("name", "?")).to_lower()
		chip.tooltip_text = str(it.get("desc", ""))
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiTheme.style_text(chip, 11, UiTheme.CHARCOAL, false)
		var pb := UiTheme._box(UiTheme.WHITE, col, 2, 999, 2)
		pb.content_margin_left = 8
		pb.content_margin_right = 8
		chip.add_theme_stylebox_override("normal", pb)
		_chips.add_child(chip)

	for c in _tags.get_children():
		_tags.remove_child(c)
		c.queue_free()
	var counts: Dictionary = run_state.tag_counts()
	for t in counts:
		var n := int(counts[t])
		var l := Label.new()
		l.text = "#%s %d/3" % [str(t).to_lower(), mini(n, 3)]
		var bg: Color = UiTheme.YELLOW if n >= 3 else (UiTheme.LAVENDER)
		UiTheme.style_text(l, 11, UiTheme.CHARCOAL, n >= 2)
		l.add_theme_stylebox_override("normal", UiTheme.make_pill_box(bg, true))
		_tags.add_child(l)
