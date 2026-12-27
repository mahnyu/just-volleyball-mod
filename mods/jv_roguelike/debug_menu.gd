extends CanvasLayer
## In-game Debug Menu for JVRLMod. Toggle with F6 or ~ (handled in bootstrap.gd).
## Procedural UI only; every game-node lookup is null-checked.

const UiTheme = preload("ui_theme.gd")
const ItemDB = preload("items.gd")

const STYLES := ["All-Rounder", "Sky King", "Iron Pillar", "Conductor", "Guardian", "Server Specialist", "Triple Threat"]
const BANNER_TIERS := ["Secret", "Godly", "Legendary", "Rare", "Common"]
const TIER_COLORS := {
	"Common": Color(0.55, 0.95, 0.60),
	"Uncommon": Color(0.45, 0.95, 0.80),
	"Rare": Color(0.25, 0.85, 1.0),
	"Legendary": Color(1.0, 0.80, 0.22),
	"Godly": Color(0.85, 0.35, 1.0),
	"Secret": Color(1.0, 0.22, 0.30)
}

var run_state
var hook_engine: Node
var vfx_manager: Node
var overlay: CanvasLayer
var bootstrap: Node

var _panel: PanelContainer
var _status: Label
var _tabs: TabContainer
var _items_box: VBoxContainer
var _actives_info: Label
var _match_info: Label
var _tag_label: Label
var _warn_label: Label
var _refresh_timer := 0.0
var _prev_mouse_mode := Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	layer = 120
	visible = false
	_build_ui()


func toggle() -> void:
	set_open(not visible)


func set_open(open: bool) -> void:
	if open == visible:
		return
	visible = open
	if open:
		_prev_mouse_mode = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_refresh_all()
	else:
		Input.mouse_mode = _prev_mouse_mode


func _process(delta: float) -> void:
	if not visible:
		return
	_refresh_timer -= delta
	if _refresh_timer <= 0.0:
		_refresh_timer = 0.2
		_update_status()


# --- UI construction ----------------------------------------------------------

func _build_ui() -> void:
	_panel = PanelContainer.new()
	var style := UiTheme.make_shell_box(12)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -480.0
	_panel.offset_right = -12.0
	_panel.offset_top = 12.0
	_panel.offset_bottom = -12.0
	add_child(_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_panel.add_child(col)

	var title := Label.new()
	title.text = "JVRL DEBUG MENU  [F6 / ~ to close]"
	UiTheme.style_text(title, 18, UiTheme.CHARCOAL)
	col.add_child(title)

	_warn_label = Label.new()
	_warn_label.text = "NOT IN A MATCH: ball/player 3D VFX (aura, sigil, lightning, eye trail, ball states) need a live match. Start one first."
	_warn_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.style_text(_warn_label, 13, UiTheme.CRIMSON)
	_warn_label.visible = false
	col.add_child(_warn_label)

	_status = Label.new()
	UiTheme.style_text(_status, 12, UiTheme.CHARCOAL, false)
	col.add_child(_status)

	var lg := HBoxContainer.new()
	lg.add_theme_constant_override("separation", 5)
	var bt := _btn("▶ PLAY 3v3 TOURNAMENT", func():
		if bootstrap != null and bootstrap.has_method("start_gamemode"):
			_toast(str(bootstrap.call("start_gamemode", "tournament_3v3", true))), Color(0.12, 0.42, 0.78))
	bt.custom_minimum_size = Vector2(0, 38)
	bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lg.add_child(bt)
	var bp := _btn("⚔ PLAY ROUNDS PvP", func():
		if bootstrap != null and bootstrap.has_method("start_gamemode"):
			_toast(str(bootstrap.call("start_gamemode", "pvp_rounds", true))), Color(0.62, 0.16, 0.34))
	bp.custom_minimum_size = Vector2(0, 38)
	bp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lg.add_child(bp)
	var btr := _btn("TRAINING", func():
		if bootstrap != null and bootstrap.has_method("start_gamemode"):
			_toast(str(bootstrap.call("start_gamemode", "training", true))), Color(0.22, 0.65, 0.42))
	btr.custom_minimum_size = Vector2(0, 38)
	btr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lg.add_child(btr)
	col.add_child(lg)

	var qg := HBoxContainer.new()
	qg.add_theme_constant_override("separation", 5)
	for spec in [["⚽ SUMMON BALL", _on_summon_ball, Color(0.10, 0.40, 0.25)],
			["⚡ USE ABILITY [Q]", _on_fire_active, Color(0.55, 0.30, 0.05)],
			["⚽⚡ SUMMON & FIRE", _on_summon_and_fire, Color(0.50, 0.10, 0.50)]]:
		var qb := _btn(spec[0], spec[1], spec[2])
		qb.custom_minimum_size = Vector2(0, 40)
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qb.add_theme_font_size_override("font_size", 14)
		qg.add_child(qb)
	col.add_child(qg)

	var demo_btn := _btn("▶  SHOWCASE DEMO  [F5]  (~10s, everything)", _on_showcase, Color(0.55, 0.15, 0.45))
	demo_btn.custom_minimum_size = Vector2(0, 38)
	demo_btn.add_theme_font_size_override("font_size", 15)
	col.add_child(demo_btn)
	var pg := HBoxContainer.new()
	pg.add_theme_constant_override("separation", 5)
	pg.add_child(_btn("Sky King Preset", _on_preset.bind("Sky King"), Color(0.15, 0.30, 0.50)))
	pg.add_child(_btn("Iron Pillar Preset", _on_preset.bind("Iron Pillar"), Color(0.50, 0.38, 0.08)))
	pg.add_child(_btn("BFFs Squad Preset", _on_preset.bind("Triple Threat"), Color(0.50, 0.12, 0.22)))
	col.add_child(pg)

	col.add_child(HSeparator.new())

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tp := UiTheme._box(UiTheme.WHITE, Color(0, 0, 0, 0), 0, 14, 6)
	var ts := UiTheme._box(UiTheme.BLUE, UiTheme.BLUE, 0, 999, 5)
	var tu := UiTheme._box(UiTheme.YELLOW_DEEP.lerp(UiTheme.YELLOW, 0.5), Color(0, 0, 0, 0), 0, 999, 5)
	_tabs.add_theme_stylebox_override("panel", tp)
	_tabs.add_theme_stylebox_override("tab_selected", ts)
	_tabs.add_theme_stylebox_override("tab_unselected", tu)
	_tabs.add_theme_stylebox_override("tab_hovered", ts)
	_tabs.add_theme_color_override("font_selected_color", UiTheme.WHITE)
	_tabs.add_theme_color_override("font_unselected_color", UiTheme.CHARCOAL)
	col.add_child(_tabs)

	_build_items_tab()
	_build_actives_tab()
	_build_vfx_tab()
	_build_match_tab()


func _scroll_tab(tab_name: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = tab_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 5)
	scroll.add_child(box)
	return box


func _btn(text: String, cb: Callable, tint: Color = Color(0.16, 0.20, 0.30)) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_button(b, _bright(tint), 13, 999, 4)
	b.pressed.connect(cb)
	return b


## Map the old dark per-button tints onto the bright palette (blue default, hue-preserving).
func _bright(tint: Color) -> Color:
	if tint.s < 0.2:
		return UiTheme.LAVENDER
	var h := tint.h
	if h < 0.04 or h > 0.93:
		return UiTheme.CRIMSON
	if h < 0.14:
		return UiTheme.YELLOW
	if h < 0.45:
		return UiTheme.MINT
	if h < 0.72:
		return UiTheme.BLUE
	return UiTheme.PINK


func _header(text: String) -> Label:
	var l := Label.new()
	l.text = text
	UiTheme.style_text(l, 14, UiTheme.BLUE)
	l.text = text.to_lower()
	return l


func _grid(parent: Node, cols: int = 2) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 5)
	g.add_theme_constant_override("v_separation", 5)
	parent.add_child(g)
	return g


func _build_items_tab() -> void:
	var box := _scroll_tab("Items & Styles")
	_tag_label = Label.new()
	UiTheme.style_text(_tag_label, 12, UiTheme.CHARCOAL, false)
	_tag_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_tag_label)

	box.add_child(_header("Run"))
	var run_grid := _grid(box)
	run_grid.add_child(_btn("Clear All Items", _on_clear_items, Color(0.40, 0.18, 0.18)))
	run_grid.add_child(_btn("Reset Run", _on_reset_run, Color(0.45, 0.15, 0.15)))

	box.add_child(_header("Force Style"))
	var style_grid := _grid(box)
	for s in STYLES:
		style_grid.add_child(_btn(s, _on_set_style.bind(s), Color(0.20, 0.25, 0.40)))

	box.add_child(_header("Passive Items (click to toggle)"))
	_items_box = VBoxContainer.new()
	_items_box.add_theme_constant_override("separation", 4)
	box.add_child(_items_box)


func _build_actives_tab() -> void:
	var box := _scroll_tab("Actives [Q]")
	_actives_info = Label.new()
	UiTheme.style_text(_actives_info, 13, UiTheme.CHARCOAL, false)
	box.add_child(_actives_info)

	box.add_child(_header("Equip Active"))
	var g := _grid(box)
	for item in ItemDB.ITEMS:
		var d: Dictionary = item
		if d.get("kind", "passive") != "active":
			continue
		var tier: String = d.get("tier", "Common")
		var tint: Color = TIER_COLORS.get(tier, Color.WHITE).darkened(0.65)
		g.add_child(_btn("%s (%s)" % [d["name"], tier], _on_equip_active.bind(d), tint))

	box.add_child(_btn("test active roll", _on_test_roll, UiTheme.BLUE))
	box.add_child(_header("Charge / Fire"))
	var g2 := _grid(box)
	g2.add_child(_btn("Fill Charge 100%", _on_fill_charge, Color(0.15, 0.35, 0.25)))
	g2.add_child(_btn("Fire Active Now", _on_fire_active, Color(0.45, 0.30, 0.10)))


func _build_vfx_tab() -> void:
	var box := _scroll_tab("VFX Test")
	box.add_child(_header("Effects"))
	var g := _grid(box)
	g.add_child(_btn("Ball Burst", _on_ball_burst))
	g.add_child(_btn("Shockwave Ring", _on_shockwave))
	g.add_child(_btn("Player Aura", _on_aura))
	g.add_child(_btn("Camera Shake", _on_shake))
	g.add_child(_btn("Screen Flash", _on_flash))
	g.add_child(_btn("Combo Chip", _on_combo_chip))
	g.add_child(_btn("Toggle Rally Fever", _on_toggle_fever, Color(0.40, 0.30, 0.08)))

	box.add_child(_header("Anime Shader FX"))
	var ag := _grid(box)
	ag.add_child(_btn("Impact Frame + Speedlines", _on_impact_speed, Color(0.35, 0.10, 0.20)))
	ag.add_child(_btn("Shadow-Flame Aura", _on_shadow_flame, Color(0.25, 0.10, 0.40)))
	ag.add_child(_btn("Domain Floor Sigil", _on_domain_sigil, Color(0.40, 0.30, 0.08)))
	ag.add_child(_btn("Lightning / Slash Burst", _on_lightning_slash, Color(0.08, 0.30, 0.40)))
	ag.add_child(_btn("Eye Trail + FOV Punch", _on_eye_fov, Color(0.10, 0.35, 0.35)))

	box.add_child(_header("Banner Test"))
	var bg := _grid(box, 3)
	for t in BANNER_TIERS:
		bg.add_child(_btn(t, _on_banner.bind(t), TIER_COLORS[t].darkened(0.6)))

	box.add_child(_header("Live Ball State"))
	var sg := _grid(box)
	sg.add_child(_btn("Meteor", _on_ball_state.bind("meteor")))
	sg.add_child(_btn("Curve", _on_ball_state.bind("curve")))
	sg.add_child(_btn("Zero-G", _on_ball_state.bind("zero_g")))
	sg.add_child(_btn("Block Breaker", _on_ball_state.bind("block_breaker")))
	sg.add_child(_btn("Reset Ball Visuals", _on_ball_state.bind("normal"), Color(0.35, 0.18, 0.18)))


func _build_match_tab() -> void:
	var box := _scroll_tab("Match / Mode")
	_match_info = Label.new()
	UiTheme.style_text(_match_info, 13, UiTheme.CHARCOAL, false)
	box.add_child(_match_info)

	box.add_child(_header("Mode"))
	box.add_child(_btn("Toggle Mode (3v3 Tournament / ROUNDS PvP)", _on_toggle_mode, Color(0.20, 0.25, 0.40)))

	box.add_child(_header("Rounds / Hearts"))
	var g := _grid(box)
	g.add_child(_btn("+1 Round", _on_round.bind(1)))
	g.add_child(_btn("-1 Round", _on_round.bind(-1)))
	g.add_child(_btn("+1 Heart", _on_heart.bind(1)))
	g.add_child(_btn("-1 Heart", _on_heart.bind(-1)))

	box.add_child(_header("Draft"))
	var dg := _grid(box)
	dg.add_child(_btn("Open 3-Card Draft", _on_open_draft.bind(3)))
	dg.add_child(_btn("Open 5-Card PvP Draft", _on_open_draft.bind(5)))

	box.add_child(_header("Simulate"))
	var sg := _grid(box)
	sg.add_child(_btn("Simulate Win Round", _on_simulate.bind(true), Color(0.15, 0.35, 0.20)))
	sg.add_child(_btn("Simulate Lose Round", _on_simulate.bind(false), Color(0.40, 0.15, 0.15)))

	box.add_child(_header("Inspector"))
	box.add_child(_btn("Run F8 Scene Dump", _on_dump))


# --- Refresh -------------------------------------------------------------------

func _refresh_all() -> void:
	_rebuild_items()
	_update_status()


func _ball() -> Node:
	if hook_engine == null:
		return null
	var b = hook_engine.get("ball_node")
	if b != null and is_instance_valid(b):
		return b
	return null


func _fmt_vec(v) -> String:
	if v is Vector3:
		return "(%.1f, %.1f, %.1f) |%.1f|" % [v.x, v.y, v.z, v.length()]
	if v == null:
		return "n/a"
	return str(v)


func _update_status() -> void:
	if _warn_label != null:
		var hm = hook_engine.get("main_node") if hook_engine != null else null
		_warn_label.visible = not (hm != null and is_instance_valid(hm))
	var hooked := false
	var team := 0
	var ball: Node = null
	if hook_engine != null:
		var m = hook_engine.get("main_node")
		hooked = m != null and is_instance_valid(m)
		var tp = hook_engine.get("_team_players")
		if tp is Array:
			team = tp.size()
		ball = _ball()
	var scene_path := "<none>"
	var cur := get_tree().current_scene if get_tree() != null else null
	if cur != null:
		scene_path = cur.scene_file_path if cur.scene_file_path != "" else str(cur.name)
	var vel_s := "n/a"
	var curve_s := "n/a"
	var dive_s := "n/a"
	if ball != null:
		vel_s = _fmt_vec(ball.get("vel"))
		curve_s = _fmt_vec(ball.get("curve"))
		var dg = ball.get("dive_g")
		dive_s = "%.2f" % float(dg) if dg != null else "n/a"
	var role_s := "LOCAL"
	if bootstrap != null and bootstrap.get("net_sync") != null:
		role_s = str(bootstrap.get("net_sync").call("lobby_summary"))
	_status.text = "Hooked: %s | Team size: %d\n%s\nScene: %s\nBall vel: %s\nBall curve: %s | dive_g: %s" % [
		"yes" if hooked else "no", team, role_s, scene_path, vel_s, curve_s, dive_s
	]
	if run_state != null:
		if _actives_info != null:
			_actives_info.text = "Active: %s | Charge: %d%%" % [run_state.active_ability_name, int(run_state.active_charge)]
		if _match_info != null:
			_match_info.text = "Mode: %s | Round %d | Hearts %d/%d\nPvP rounds: you %d - opp %d | Target: %d pts" % [
				run_state.mode, run_state.round_num, run_state.hearts, run_state.max_hearts,
				run_state.pvp_you_rounds, run_state.pvp_opp_rounds, run_state.target_points()
			]
		if _tag_label != null:
			var counts: Dictionary = run_state.tag_counts()
			var parts: Array[String] = []
			for k in counts.keys():
				parts.append("%s x%d" % [k, int(counts[k])])
			_tag_label.text = "Style: %s | Tags: %s" % [run_state.current_style, ", ".join(parts) if parts.size() > 0 else "none"]


func _rebuild_items() -> void:
	if _items_box == null:
		return
	for c in _items_box.get_children():
		_items_box.remove_child(c)
		c.queue_free()
	if run_state == null:
		return
	for item in ItemDB.ITEMS:
		var d: Dictionary = item
		if d.get("kind", "passive") == "active":
			continue
		var owned: bool = run_state.has_item(d["id"])
		var tags: Array = d.get("tags", [])
		var label := "%s %s  [%s]  {%s}" % ["[x]" if owned else "[ ]", d["name"], d.get("tier", "?"), ", ".join(tags)]
		var tint := Color(0.15, 0.40, 0.25) if owned else Color(0.16, 0.20, 0.30)
		var b := _btn(label, _on_toggle_item.bind(d), tint)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.tooltip_text = d.get("desc", "")
		_items_box.add_child(b)


func _toast(msg: String) -> void:
	if bootstrap != null and bootstrap.has_method("_show_toast"):
		bootstrap.call("_show_toast", msg)
	else:
		print("[JVRL][debug] ", msg)
	_update_status()


func _hud_refresh() -> void:
	if bootstrap != null and bootstrap.has_method("_update_hud"):
		bootstrap.call("_update_hud")


# --- Items & styles --------------------------------------------------------------

func _on_toggle_item(item: Dictionary) -> void:
	if run_state == null:
		return
	var id: String = item["id"]
	if run_state.has_item(id):
		var idx: int = run_state.owned_ids.find(id)
		while idx != -1:
			run_state.owned_ids.remove_at(idx)
			idx = run_state.owned_ids.find(id)
		var keep: Array = []
		for it in run_state.owned_items:
			if it.get("id", "") != id:
				keep.append(it)
		run_state.owned_items = keep
		_toast("Removed: %s" % item["name"])
	else:
		var result: Dictionary = run_state.add_item(item)
		var msg := "Granted: %s" % item["name"]
		if result.has("transformed"):
			msg += " >> STYLE: %s" % result["transformed"]
			if vfx_manager != null and vfx_manager.has_method("on_style_transform"):
				vfx_manager.on_style_transform(result["transformed"])
		_toast(msg)
	_rebuild_items()
	_hud_refresh()


func _on_clear_items() -> void:
	if run_state == null:
		return
	run_state.owned_ids.clear()
	run_state.owned_items.clear()
	_rebuild_items()
	_hud_refresh()
	_toast("Cleared all items")


func _on_reset_run() -> void:
	if run_state == null:
		return
	run_state.reset_run()
	_rebuild_items()
	_hud_refresh()
	_toast("Run reset")


func _on_set_style(style: String) -> void:
	if run_state == null:
		return
	run_state.current_style = style
	if not run_state.unlocked_styles.has(style):
		run_state.unlocked_styles.append(style)
	if style != "All-Rounder" and vfx_manager != null and vfx_manager.has_method("on_style_transform"):
		vfx_manager.on_style_transform(style)
	_hud_refresh()
	_toast("Style forced: %s" % style)


# --- Actives ----------------------------------------------------------------------

func _on_equip_active(item: Dictionary) -> void:
	if run_state == null:
		return
	run_state.add_item(item)
	_hud_refresh()
	_toast("Equipped Active [Q]: %s" % item["name"])


func _on_test_roll() -> void:
	if bootstrap != null and bootstrap.has_method("test_active_roll"):
		_toast(str(bootstrap.call("test_active_roll")))
		set_open(false)


func _on_fill_charge() -> void:
	if run_state == null:
		return
	run_state.active_charge = 100.0
	_toast("Charge filled to 100%")


func _on_summon_ball() -> void:
	if hook_engine == null:
		_toast("Hook engine unavailable")
		return
	_toast(hook_engine.summon_ball())


func _on_summon_and_fire() -> void:
	if hook_engine == null:
		_toast("Hook engine unavailable")
		return
	_toast(hook_engine.summon_ball())
	_on_fire_active()


func _on_fire_active() -> void:
	if run_state == null or hook_engine == null:
		_toast("Hook engine unavailable")
		return
	run_state.active_charge = 100.0  # always top up so repeated tests work
	var msg: String = hook_engine.trigger_active_ability()
	_toast(msg if msg != "" else "Active fired")


# --- Showcase + presets ------------------------------------------------------------

const PRESETS := {
	"Sky King": {"items": ["slam_dunk", "double_impact", "rally_fever"], "active": "railgun"},
	"Iron Pillar": {"items": ["counter_punch", "magnet_hands", "ghost_touch"], "active": "tractor_pull"},
	"Triple Threat": {"items": ["rally_fever", "double_impact", "bffs"], "active": "turbo_tempo"}
}


func _on_showcase() -> void:
	if _no_vfx():
		return
	if vfx_manager.has_method("run_showcase"):
		vfx_manager.run_showcase(overlay, run_state)
		_toast("Showcase Demo running (~10s)")


func _on_preset(style: String) -> void:
	if run_state == null:
		return
	var preset: Dictionary = PRESETS[style]
	run_state.owned_ids.clear()
	run_state.owned_items.clear()
	var wanted: Array = (preset["items"] as Array).duplicate()
	wanted.append(preset["active"])
	for item in ItemDB.ITEMS:
		if wanted.has(item["id"]):
			run_state.add_item(item)
	run_state.current_style = style
	if not run_state.unlocked_styles.has(style):
		run_state.unlocked_styles.append(style)
	run_state.active_charge = 100.0
	if vfx_manager != null and vfx_manager.has_method("on_style_transform"):
		vfx_manager.on_style_transform(style)
	_rebuild_items()
	_hud_refresh()
	_toast("Preset: %s (3 items + [Q] 100%%)" % style)


# --- VFX ---------------------------------------------------------------------------

func _focus_pos() -> Vector3:
	var b := _ball()
	if b != null and b is Node3D:
		return b.global_position
	if hook_engine != null:
		var p = hook_engine.get("local_player")
		if p != null and is_instance_valid(p) and p is Node3D:
			return p.global_position + Vector3(0, 1.0, 0)
	return Vector3(0, 1.5, 0)


func _no_vfx() -> bool:
	if vfx_manager == null:
		_toast("VFX manager unavailable")
		return true
	return false


func _on_ball_burst() -> void:
	if _no_vfx():
		return
	vfx_manager.burst(_focus_pos(), TIER_COLORS["Legendary"], 1.0)


func _on_shockwave() -> void:
	if _no_vfx():
		return
	if vfx_manager.has_method("_shockwave"):
		vfx_manager.call("_shockwave", _focus_pos(), TIER_COLORS["Rare"], 1.6, 0.5)


func _on_aura() -> void:
	if _no_vfx():
		return
	vfx_manager.player_aura(TIER_COLORS["Godly"], 2.0, true)


func _on_shake() -> void:
	if _no_vfx():
		return
	vfx_manager.shake(0.15, 0.4)


func _on_flash() -> void:
	if _no_vfx():
		return
	vfx_manager.screen_flash(TIER_COLORS["Rare"], 0.7)


func _on_combo_chip() -> void:
	if _no_vfx():
		return
	vfx_manager.combo_chip("COMBO x%d!" % randi_range(2, 9), TIER_COLORS["Uncommon"])


func _on_impact_speed() -> void:
	if _no_vfx():
		return
	vfx_manager.impact_frame(Color(1.0, 0.1, 0.3), 0.14, 0.014)
	vfx_manager.speed_lines(Color(1.0, 0.3, 0.45), 1.0, 0.8, _focus_pos())


func _on_shadow_flame() -> void:
	if _no_vfx():
		return
	vfx_manager.shadow_flame("shadow", 4.0, true, "dbg")


func _on_domain_sigil() -> void:
	if _no_vfx():
		return
	var p := _focus_pos()
	vfx_manager.domain_sigil(p, Color("#5ce6ff"), Color("#b44cff"), 2.4, 3.0, null, "dbg")


func _on_lightning_slash() -> void:
	if _no_vfx():
		return
	var p := _focus_pos()
	vfx_manager.lightning_burst(p, Color(0.4, 0.95, 1.0), 8, 2.6, 0.35)
	vfx_manager.slash_arc(p, Color(1.0, 0.15, 0.35), Vector3(1, 0, 0), 3.0, 0.3)


func _on_eye_fov() -> void:
	if _no_vfx():
		return
	var me = hook_engine.get("local_player") if hook_engine != null else null
	if me != null and is_instance_valid(me) and me is Node3D:
		vfx_manager.eye_trail(me, Color("#66e8ff"), 4.0, "dbg")
	else:
		_toast("No local player for eye trail")
	vfx_manager.fov_punch(-4.0, 0.45)
	vfx_manager.shake(0.08, 0.3, Vector2(1, 0))


func _on_banner(tier: String) -> void:
	if _no_vfx():
		return
	vfx_manager.banner("%s TEST!" % tier.to_upper(), tier)


var _fever_test := false

func _on_toggle_fever() -> void:
	if hook_engine == null:
		_toast("Hook engine unavailable")
		return
	_fever_test = not _fever_test
	hook_engine.ball_state_changed.emit("rally_fever" if _fever_test else "rally_end")
	_toast("Rally Fever visuals: %s" % ("ON" if _fever_test else "OFF"))


func _on_ball_state(state_name: String) -> void:
	if hook_engine == null:
		_toast("Hook engine unavailable")
		return
	if state_name == "normal" and _fever_test:
		_fever_test = false
		hook_engine.ball_state_changed.emit("rally_end")
	hook_engine.ball_state_changed.emit(state_name)
	var b := _ball()
	if b != null:
		match state_name:
			"curve":
				b.set("curve", Vector3(4.5, 0, 0))
			"zero_g":
				b.set("dive_g", 0.35)
			"normal":
				b.set("curve", Vector3.ZERO)
				b.set("dive_g", 1.0)
	_toast("Ball state: %s%s" % [state_name, "" if b != null else " (no ball in scene; visuals only)"])


# --- Match / mode -------------------------------------------------------------------

func _on_toggle_mode() -> void:
	if run_state == null:
		return
	var m: String = run_state.toggle_mode()
	_hud_refresh()
	_toast("Mode -> %s" % ("3v3 Tournament" if m == "tournament_3v3" else "ROUNDS PvP"))


func _on_round(delta: int) -> void:
	if run_state == null:
		return
	run_state.round_num = clampi(run_state.round_num + delta, 1, 3)
	_hud_refresh()
	_toast("Round = %d" % run_state.round_num)


func _on_heart(delta: int) -> void:
	if run_state == null:
		return
	run_state.hearts = clampi(run_state.hearts + delta, 0, run_state.max_hearts + 5)
	_hud_refresh()
	_toast("Hearts = %d" % run_state.hearts)


func _on_open_draft(count: int) -> void:
	if run_state == null or overlay == null:
		_toast("Draft overlay unavailable")
		return
	var title := "ROUNDS PvP — Debug Draft (1 of 5)" if count == 5 else "Debug Draft (1 of 3)"
	var picks: Array = ItemDB.roll_choices(count, run_state.owned_ids)
	overlay.show_draft(picks, run_state.tag_counts(), title)
	set_open(false)


func _on_simulate(won: bool) -> void:
	if hook_engine == null:
		_toast("Hook engine unavailable")
		return
	hook_engine.round_finished.emit(won)
	_toast("Simulated %s round" % ("WIN" if won else "LOSS"))
	_rebuild_items()


func _on_dump() -> void:
	if bootstrap != null and bootstrap.has_method("dump_scene_tree"):
		bootstrap.call("dump_scene_tree")
	else:
		_toast("Dump unavailable")
