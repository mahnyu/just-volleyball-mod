extends CanvasLayer
## In-game match HUD (shown in main.tscn only): [Q] ability card (bottom-left),
## build strip (bottom-right), run strip (top-center, below the game scoreboard).
## Read-only view over run_state; never mutates gameplay.

const UiTheme = preload("ui_theme.gd")
const Vfx = preload("vfx_manager.gd")

var run_state
var bootstrap: Node

var _q_card: PanelContainer
var _q_name: Label
var _q_state: Label
var _q_bar: ProgressBar
var _q_fill: StyleBoxFlat
var _q_style: StyleBoxFlat
var _build_panel: PanelContainer
var _style_badge: Label
var _chips: HBoxContainer
var _tags: HBoxContainer
var _run_panel: PanelContainer
var _run_label: Label
var _clock := 0.0
var _sig := ""
var _was_ready := false


func _ready() -> void:
	layer = 99
	visible = false
	_build_q_card()
	_build_build_strip()
	_build_run_strip()


func _build_q_card() -> void:
	_q_card = PanelContainer.new()
	_q_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_q_card.anchor_top = 1.0
	_q_card.anchor_bottom = 1.0
	_q_card.offset_left = 16.0
	_q_card.offset_top = -86.0
	_q_card.offset_bottom = -16.0
	_q_card.custom_minimum_size = Vector2(250, 0)
	_q_style = UiTheme.make_panel_box(UiTheme.CYAN)
	_q_style.set_content_margin_all(8)
	_q_card.add_theme_stylebox_override("panel", _q_style)
	add_child(_q_card)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_q_card.add_child(row)

	var key := Label.new()
	key.text = "Q"
	key.custom_minimum_size = Vector2(38, 38)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiTheme.style_text(key, 22, UiTheme.GOLD)
	var kb := UiTheme._box(Color(0.1, 0.13, 0.19, 1.0), UiTheme.EDGE, 2, 7, 2, 2)
	kb.border_width_bottom = 5  # keycap look
	key.add_theme_stylebox_override("normal", kb)
	row.add_child(key)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 3)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top)
	_q_name = Label.new()
	_q_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_text(_q_name, 15, UiTheme.TEXT)
	top.add_child(_q_name)
	_q_state = Label.new()
	UiTheme.style_text(_q_state, 12, UiTheme.TEXT_DIM)
	top.add_child(_q_state)

	_q_bar = ProgressBar.new()
	_q_bar.custom_minimum_size = Vector2(0, 14)
	_q_bar.max_value = 100.0
	_q_bar.show_percentage = false
	_q_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.03, 0.045, 0.08, 0.95)
	back.border_color = UiTheme.EDGE
	back.set_border_width_all(2)
	back.set_corner_radius_all(4)
	_q_bar.add_theme_stylebox_override("background", back)
	_q_fill = StyleBoxFlat.new()
	_q_fill.set_corner_radius_all(3)
	_q_bar.add_theme_stylebox_override("fill", _q_fill)
	col.add_child(_q_bar)


func _build_build_strip() -> void:
	_build_panel = PanelContainer.new()
	_build_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_panel.anchor_left = 1.0
	_build_panel.anchor_right = 1.0
	_build_panel.anchor_top = 1.0
	_build_panel.anchor_bottom = 1.0
	_build_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_build_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_build_panel.offset_left = -16.0
	_build_panel.offset_right = -16.0
	_build_panel.offset_top = -16.0
	_build_panel.offset_bottom = -16.0
	var bs := UiTheme.make_panel_box(UiTheme.MINT)
	bs.set_content_margin_all(8)
	_build_panel.add_theme_stylebox_override("panel", bs)
	add_child(_build_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_panel.add_child(col)

	_style_badge = Label.new()
	_style_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiTheme.style_text(_style_badge, 13, UiTheme.GOLD)
	col.add_child(_style_badge)

	_chips = HBoxContainer.new()
	_chips.alignment = BoxContainer.ALIGNMENT_END
	_chips.add_theme_constant_override("separation", 4)
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_chips)

	_tags = HBoxContainer.new()
	_tags.alignment = BoxContainer.ALIGNMENT_END
	_tags.add_theme_constant_override("separation", 4)
	_tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_tags)


func _build_run_strip() -> void:
	_run_panel = PanelContainer.new()
	_run_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_run_panel.anchor_left = 0.5
	_run_panel.anchor_right = 0.5
	_run_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_run_panel.offset_top = 112.0  # clear of the game's own top scoreboard
	var rs := UiTheme.make_pill_box(UiTheme.CYAN, false)
	rs.content_margin_left = 14
	rs.content_margin_right = 14
	rs.content_margin_top = 3
	rs.content_margin_bottom = 3
	_run_panel.add_theme_stylebox_override("panel", rs)
	add_child(_run_panel)
	_run_label = Label.new()
	_run_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.style_text(_run_label, 13, UiTheme.TEXT)
	_run_panel.add_child(_run_label)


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
	_q_name.text = str(run_state.active_ability_name).to_upper()
	var tint := Color(0.35, 0.60, 0.90)
	if ready_now:
		var pulse := 0.5 + 0.5 * sin(_clock * 6.0)
		tint = UiTheme.GOLD.lerp(UiTheme.CYAN, pulse)
		_q_fill.shadow_size = 6 + int(6.0 * pulse)
		_q_state.text = "READY"
	else:
		_q_fill.shadow_size = 0
		_q_state.text = "%d%%" % int(charge)
	_q_fill.bg_color = tint
	_q_fill.shadow_color = Color(tint.r, tint.g, tint.b, 0.65)
	_q_state.add_theme_color_override("font_color", tint.lerp(Color.WHITE, 0.4))
	_q_style.border_color = tint if ready_now else UiTheme.EDGE_DIM.lerp(UiTheme.CYAN, 0.6)
	_q_style.shadow_color = Color(tint.r, tint.g, tint.b, 0.45) if ready_now else UiTheme.SHADOW
	_q_style.shadow_size = 12 if ready_now else 6
	_was_ready = ready_now


func _rebuild() -> void:
	# Run strip
	var set_num := 1
	if bootstrap != null:
		set_num = int(bootstrap.get("_set_num"))
	if run_state.mode == "pvp_rounds":
		_run_label.text = "ROUNDS %d-%d  ·  SET %d" % [run_state.pvp_you_rounds, run_state.pvp_opp_rounds, set_num]
	else:
		var hearts := "♥".repeat(maxi(0, run_state.hearts)) + "♡".repeat(maxi(0, run_state.max_hearts - run_state.hearts))
		_run_label.text = "R%d/5  ·  SET %d  ·  %s" % [run_state.round_num, set_num, hearts]

	# Style badge
	_style_badge.text = "◆ %s" % str(run_state.current_style).to_upper()

	# Passive chips
	for c in _chips.get_children():
		_chips.remove_child(c)
		c.queue_free()
	if run_state.owned_items.is_empty():
		var none := Label.new()
		none.text = "NO PASSIVES YET"
		UiTheme.style_text(none, 11, UiTheme.TEXT_DIM, false)
		_chips.add_child(none)
	for it in run_state.owned_items:
		var col: Color = Vfx.tier_color(str(it.get("tier", "Common")))
		var chip := Label.new()
		chip.text = "● " + str(it.get("name", "?"))
		chip.tooltip_text = str(it.get("desc", ""))
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiTheme.style_text(chip, 11, col.lerp(Color.WHITE, 0.6), false)
		var pb := UiTheme.make_pill_box(col, true)
		chip.add_theme_stylebox_override("normal", pb)
		_chips.add_child(chip)

	# Tag progress
	for c in _tags.get_children():
		_tags.remove_child(c)
		c.queue_free()
	var counts: Dictionary = run_state.tag_counts()
	for t in counts:
		var n := int(counts[t])
		var l := Label.new()
		l.text = "#%s %d/3" % [t, mini(n, 3)]
		var acc: Color = UiTheme.GOLD if n >= 3 else (UiTheme.MINT if n == 2 else UiTheme.CYAN)
		UiTheme.style_text(l, 11, acc.lerp(Color.WHITE, 0.4), false)
		l.add_theme_stylebox_override("normal", UiTheme.make_pill_box(acc, n >= 2))
		_tags.add_child(l)
