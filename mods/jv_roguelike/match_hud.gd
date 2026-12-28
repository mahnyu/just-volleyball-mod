extends CanvasLayer
## In-game match HUD (shown in main.tscn only), stacked top-left as bright rounded pills
## in the Just Volleyball style: run pill and [Q] ability card (build progress lives in the pause menu).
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
var _run_panel: PanelContainer
var _run_label: Label
var _clock := 0.0
var _sig := ""


func _ready() -> void:
	layer = 99
	visible = false
	_stack = VBoxContainer.new()
	_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stack.add_theme_constant_override("separation", 4)
	_stack.offset_left = 10.0
	_stack.offset_top = 10.0
	add_child(_stack)
	_build_run_strip()
	_build_q_card()


func _build_run_strip() -> void:
	_run_panel = PanelContainer.new()
	_run_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_run_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var rs := UiTheme.make_pill_box(UiTheme.YELLOW, true)
	rs.border_color = UiTheme.YELLOW_DEEP
	rs.set_border_width_all(2)
	rs.content_margin_left = 12
	rs.content_margin_right = 12
	rs.content_margin_top = 2
	rs.content_margin_bottom = 2
	_run_panel.add_theme_stylebox_override("panel", rs)
	_stack.add_child(_run_panel)
	_run_label = Label.new()
	_run_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.style_text(_run_label, 13, UiTheme.CHARCOAL)
	_run_panel.add_child(_run_label)


func _build_q_card() -> void:
	_q_card = PanelContainer.new()
	_q_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_q_card.custom_minimum_size = Vector2(210, 0)
	_q_card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_q_style = UiTheme.make_panel_box()
	_q_style.set_content_margin_all(6)
	_q_card.add_theme_stylebox_override("panel", _q_style)
	_stack.add_child(_q_card)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_q_card.add_child(row)

	var key := Label.new()
	key.text = "q"
	key.custom_minimum_size = Vector2(28, 28)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiTheme.style_text(key, 16, UiTheme.CHARCOAL)
	var kb := UiTheme._box(UiTheme.YELLOW, UiTheme.YELLOW_DEEP, 2, 999, 2)
	key.add_theme_stylebox_override("normal", kb)
	row.add_child(key)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top)
	_q_name = Label.new()
	_q_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_text(_q_name, 14, UiTheme.CHARCOAL)
	top.add_child(_q_name)
	_q_state = Label.new()
	UiTheme.style_text(_q_state, 11, UiTheme.MUTED)
	top.add_child(_q_state)

	_q_bar = ProgressBar.new()
	_q_bar.custom_minimum_size = Vector2(0, 8)
	_q_bar.max_value = 100.0
	_q_bar.show_percentage = false
	_q_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := UiTheme._box(UiTheme.LAVENDER, Color(0, 0, 0, 0), 0, 999, 0)
	_q_bar.add_theme_stylebox_override("background", back)
	_q_fill = UiTheme._box(UiTheme.BLUE, Color(0, 0, 0, 0), 0, 999, 0)
	_q_bar.add_theme_stylebox_override("fill", _q_fill)
	col.add_child(_q_bar)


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
		_q_state.text = "%d%%  ·  %.1fs" % [int(charge), run_state.remaining_cooldown()]
		_q_state.add_theme_color_override("font_color", UiTheme.MUTED)
		_q_style.border_color = UiTheme.EDGE
		_q_style.set_border_width_all(2)


func _rebuild() -> void:
	var pts: int = run_state.target_points()
	if run_state.mode == "training":
		_run_label.text = "training  ·  3v3"
	elif run_state.mode == "pvp_rounds":
		_run_label.text = "sets %d-%d  ·  bo5 (ft3)  ·  %d pts" % [run_state.pvp_you_rounds, run_state.pvp_opp_rounds, pts]
	else:
		var hearts := "♥".repeat(maxi(0, run_state.hearts)) + "♡".repeat(maxi(0, run_state.max_hearts - run_state.hearts))
		_run_label.text = "r%d/3  ·  ft%d  ·  %s" % [clampi(run_state.round_num, 1, 3), pts, hearts]
