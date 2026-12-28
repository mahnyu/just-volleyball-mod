extends CanvasLayer
## "build & descriptions" panel: shown on the right while the match is paused.
## Read-only view over run_state. Hidden when the draft / roller / debug menu is open.

const UiTheme = preload("ui_theme.gd")
const ItemDB = preload("items.gd")

var run_state
var overlay: CanvasLayer
var active_roller: CanvasLayer
var debug_menu: CanvasLayer

var _shell: PanelContainer
var _list: VBoxContainer
var _sig := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 108
	visible = false
	_shell = PanelContainer.new()
	_shell.mouse_filter = Control.MOUSE_FILTER_PASS
	_shell.anchor_left = 1.0
	_shell.anchor_right = 1.0
	_shell.anchor_top = 0.0
	_shell.anchor_bottom = 1.0
	_shell.offset_left = -372.0
	_shell.offset_right = -14.0
	_shell.offset_top = 90.0
	_shell.offset_bottom = -70.0
	_shell.add_theme_stylebox_override("panel", UiTheme.make_shell_box(14))
	add_child(_shell)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_shell.add_child(v)
	var title := Label.new()
	title.text = "your build"
	UiTheme.style_text(title, 24, UiTheme.CHARCOAL)
	v.add_child(title)

	var body := PanelContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_stylebox_override("panel", UiTheme._box(UiTheme.WHITE, Color(0, 0, 0, 0), 0, 18, 10))
	v.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)


func _should_show() -> bool:
	if run_state == null or not is_inside_tree():
		return false
	var cur := get_tree().current_scene
	if cur == null or not cur.scene_file_path.ends_with("main.tscn"):
		return false
	if not get_tree().paused:
		return false
	for n in [overlay, active_roller, debug_menu]:
		if n != null and is_instance_valid(n) and n.visible:
			return false
	return true


func _process(_delta: float) -> void:
	var show_now := _should_show()
	if show_now != visible:
		visible = show_now
	if not visible:
		return
	var sig := _signature()
	if sig != _sig:
		_sig = sig
		_rebuild()


func _signature() -> String:
	var ids := ",".join(PackedStringArray(run_state.owned_ids.map(func(x): return str(x))))
	return "%s|%s|%s|%s" % [ids, run_state.current_style, run_state.active_ability_id, str(run_state.tag_counts())]


func _lbl(text: String, size: int, color: Color, bold: bool = true, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.style_text(l, size, color, bold)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _section(text: String) -> Label:
	return _lbl(text, 13, UiTheme.MUTED)


func _tier_pill(tier: String) -> Label:
	var col := UiTheme.tier_color(tier)
	var t := _lbl(tier.to_lower(), 11, UiTheme.text_on(col))
	t.add_theme_stylebox_override("normal", UiTheme.make_pill_box(col, true))
	return t


func _tag_pills(tags: Array, counts: Dictionary) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 4)
	f.add_theme_constant_override("v_separation", 4)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for t in tags:
		var n := int(counts.get(t, 0))
		var p := _lbl("#%s %d/3" % [str(t).to_lower(), mini(n, 3)], 11, UiTheme.CHARCOAL, n >= 2)
		p.add_theme_stylebox_override("normal", UiTheme.make_pill_box(UiTheme.YELLOW if n >= 3 else UiTheme.LAVENDER, true))
		f.add_child(p)
	return f


func _item_card(item: Dictionary, counts: Dictionary, tag_row: bool = true) -> PanelContainer:
	var col := UiTheme.tier_color(str(item.get("tier", "Common")))
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiTheme._box(UiTheme.WHITE, col, 3, 14, 8)
	card.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)
	var nm := _lbl(str(item.get("name", "?")).to_lower(), 16, UiTheme.CHARCOAL)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(nm)
	head.add_child(_tier_pill(str(item.get("tier", "Common"))))
	v.add_child(_lbl(str(item.get("desc", "")), 13, UiTheme.CHARCOAL.lightened(0.2), false, true))
	if tag_row and not item.get("tags", []).is_empty():
		v.add_child(_tag_pills(item.get("tags", []), counts))
	return card


func _synergy_row(tag: String, n: int) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_l := _lbl("#" + tag.to_lower(), 13, UiTheme.CHARCOAL)
	name_l.custom_minimum_size = Vector2(90, 0)
	r.add_child(name_l)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 14)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.max_value = 3.0
	bar.value = mini(n, 3)
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", UiTheme._box(UiTheme.LAVENDER, Color(0, 0, 0, 0), 0, 999, 0))
	bar.add_theme_stylebox_override("fill", UiTheme._box(UiTheme.MINT if n >= 3 else UiTheme.BLUE, Color(0, 0, 0, 0), 0, 999, 0))
	r.add_child(bar)
	var cnt := _lbl("%d/3" % mini(n, 3), 12, UiTheme.CHARCOAL, n >= 3)
	cnt.custom_minimum_size = Vector2(34, 0)
	r.add_child(cnt)
	return r


func _rebuild() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var counts: Dictionary = run_state.tag_counts()

	_list.add_child(_section("class"))
	var style_pill := _lbl(str(run_state.current_style).to_lower(), 15, UiTheme.WHITE)
	style_pill.add_theme_stylebox_override("normal", UiTheme.make_pill_box(UiTheme.BLUE, true))
	var sr := HBoxContainer.new()
	sr.add_child(style_pill)
	_list.add_child(sr)
	_list.add_child(_section("synergy progress"))
	if counts.is_empty():
		_list.add_child(_lbl("no tags yet", 12, UiTheme.MUTED, false))
	for t in counts:
		_list.add_child(_synergy_row(str(t), int(counts[t])))

	_list.add_child(_section("active ability [q]"))
	var active := {}
	for it in ItemDB.ITEMS:
		if it.get("id", "") == run_state.active_ability_id:
			active = it
			break
	if active.is_empty():
		active = {"name": run_state.active_ability_name, "tier": "Common", "desc": "", "tags": []}
	_list.add_child(_item_card(active, counts, false))
	var cd: float = run_state.active_cooldown()
	var cd_txt := ("%ds cd" % int(cd)) if is_equal_approx(cd, floorf(cd)) else ("%.1fs cd" % cd)
	_list.add_child(_lbl(cd_txt, 12, UiTheme.MUTED))

	_list.add_child(_section("passives (%d)" % run_state.owned_items.size()))
	if run_state.owned_items.is_empty():
		_list.add_child(_lbl("no passives yet", 13, UiTheme.MUTED, false))
	for it in run_state.owned_items:
		_list.add_child(_item_card(it, counts))
