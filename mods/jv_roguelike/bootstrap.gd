extends Node
## Just Volleyball Roguelike (JVRLMod) - V1 Runtime Inspector & Scaffold
## Loaded via Godot override.cfg autoload without modifying volleyball.pck.

const MOD_VERSION := "0.3.11"
const DUMP_TXT := "user://jv_inspector_dump.txt"
const DUMP_JSON := "user://jv_inspector_dump.json"

const ItemDB = preload("items.gd")
const RunStateScript = preload("run_state.gd")
const DraftOverlayScript = preload("draft_overlay.gd")
const HookEngineScript = preload("hook_engine.gd")
const VfxScript = preload("vfx_manager.gd")
const DebugMenuScript = preload("debug_menu.gd")
const NetSyncScript = preload("net_sync.gd")
const UiTheme = preload("ui_theme.gd")
const ActiveRollerScript = preload("active_roller.gd")
const PauseBuildPanelScript = preload("pause_build_panel.gd")
const MatchHudScript = preload("match_hud.gd")
const VictoryGunScript = preload("victory_gun.gd")

var run_state
var hook_engine: Node
var net_sync: Node
var overlay: CanvasLayer
var hud_layer: CanvasLayer
var launcher_layer: CanvasLayer
var status_label: Label
var vfx: Node
var debug_menu: CanvasLayer
var match_hud: CanvasLayer
var pause_panel: CanvasLayer
var active_roller: CanvasLayer
var victory_gun: CanvasLayer
var _roll_pending_mode := ""  ## non-empty: finishing the roll opens the Set 1 draft for this mode
var charge_bar: ProgressBar
var charge_label: Label
var _charge_fill: StyleBoxFlat
var _hud_clock := 0.0
var auto_dump := false
var _last_scene_path := ""
var _dump_count := 0
var _pending_launch_mode := ""  ## when set, picking a draft card auto-launches main.tscn
var _in_active_run := false
var _set_num := 1
var _you_sets := 0
var _opp_sets := 0
const MP_DRAFT_TIMEOUT := 20.0
var _mp_waiting_for_peer := false
var _mp_peer_picked := false
var _mp_draft_timer := 0.0
var _losses_since_active_offer := 0

const INTEREST_KEYWORDS := [
	"player", "bot", "team", "ball", "score", "match", "set",
	"net", "court", "serve", "spike", "block", "jump", "game", "rally", "ui", "hud"
]


func _ready() -> void:
	randomize()
	run_state = RunStateScript.new()
	run_state.load_meta()

	net_sync = NetSyncScript.new()
	net_sync.name = "JVRLNetSync"
	net_sync.sync_event.connect(_show_toast)
	net_sync.remote_active_requested.connect(_on_remote_active_requested)
	net_sync.remote_draft_picked.connect(_on_remote_draft_picked)
	net_sync.remote_banner.connect(_on_remote_banner)
	net_sync.remote_style.connect(_on_remote_style)
	net_sync.remote_round_state.connect(_on_remote_round_state)
	net_sync.steam_match_started.connect(_on_steam_match_started)
	add_child(net_sync)

	hook_engine = HookEngineScript.new()
	hook_engine.name = "JVRLHookEngine"
	hook_engine.run_state = run_state
	hook_engine.net_sync = net_sync
	hook_engine.status_event.connect(_show_toast)
	hook_engine.round_finished.connect(_on_round_finished)

	vfx = VfxScript.new()
	vfx.name = "JVRLVfx"
	vfx.run_state = run_state
	vfx.hook_engine = hook_engine
	add_child(vfx)
	hook_engine.power_strike.connect(vfx.on_power_strike)
	hook_engine.powered_bounce.connect(vfx.on_powered_bounce)
	hook_engine.combo_popup.connect(vfx.combo_chip)
	hook_engine.active_triggered.connect(vfx.on_active_triggered)
	hook_engine.ball_state_changed.connect(vfx.on_ball_state_changed)
	add_child(hook_engine)

	_build_hud()
	_build_launcher()
	_build_match_hud()
	_build_overlay()
	_build_active_roller()
	_build_debug_menu()
	_build_pause_panel()
	victory_gun = VictoryGunScript.new()
	victory_gun.name = "JVRLVictoryGun"
	victory_gun.hook_engine = hook_engine
	victory_gun.vfx = vfx
	add_child(victory_gun)
	_rebind_conflicting_q_actions()
	_log("JVRLMod v%s loaded (Godot %s)" % [MOD_VERSION, Engine.get_version_info().get("string", "?")])
	_log("Data dir: %s" % OS.get_user_data_dir())
	_update_hud()


func _process(delta: float) -> void:
	_sync_charge_bar(delta)
	if _mp_draft_timer > 0.0:
		var real_dt := delta / maxf(Engine.time_scale, 0.05)
		_mp_draft_timer -= real_dt
		if _mp_draft_timer <= 0.0:
			_mp_draft_timer = 0.0
			if _mp_waiting_for_peer:
				_mp_waiting_for_peer = false
				var m := _pending_launch_mode if _pending_launch_mode != "" else "pvp_rounds"
				_pending_launch_mode = ""
				var in_live_steam_match: bool = (net_sync != null and net_sync.in_steam_lobby() and get_tree().current_scene != null and get_tree().current_scene.scene_file_path.ends_with("main.tscn"))
				if in_live_steam_match:
					if overlay != null and overlay.visible:
						overlay.hide_draft()
					if hook_engine != null:
						hook_engine._round_lock = false
					_show_toast("Draft timer up — next set starting!")
				else:
					_show_toast("Draft timer up — launching next set!")
					_launch_match_scene(m)
			elif overlay != null and overlay.visible and _pending_launch_mode == "pvp_rounds":
				var first_choices: Array = overlay.get("_choices")
				if first_choices is Array and not first_choices.is_empty():
					_show_toast("Draft timer up — auto-picking first passive!")
					var picked: Dictionary = first_choices[0]
					overlay.hide_draft()
					_on_item_chosen(picked)
	var cur := get_tree().current_scene
	if cur != null:
		var path := cur.scene_file_path
		if path != _last_scene_path:
			_last_scene_path = path
			_log("Scene changed -> %s (root: %s)" % [path, cur.name])
			if launcher_layer != null:
				launcher_layer.visible = (path.ends_with("menu.tscn") or path.ends_with("title.tscn"))
			if victory_gun != null and not path.ends_with("main.tscn"):
				victory_gun.deactivate()
			if path.ends_with("main.tscn"):
				_rebind_conflicting_q_actions()
			if path.ends_with("main.tscn") and _in_active_run and vfx != null:
				var title := _round_banner_title()
				vfx.banner(title, "Rare" if run_state.round_num < 3 else "Secret")
			if match_hud != null:
				match_hud.visible = path.ends_with("main.tscn")
			_update_hud()
			if auto_dump:
				dump_scene_tree()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_Q:
			var focus := get_viewport().gui_get_focus_owner()
			_log("KEY_Q pressed (overlay=%s, debug_menu=%s, focus=%s)" % [
				str(overlay.visible), str(debug_menu != null and debug_menu.visible), str(focus)])
			if not overlay.visible:
				var msg: String = hook_engine.trigger_active_ability()
				if msg != "":
					_show_toast(msg)
				get_viewport().set_input_as_handled()
		KEY_F7:
			var m: String = run_state.toggle_mode()
			_show_toast("Mode switched -> %s" % ("3v3 Tournament" if m == "tournament_3v3" else "ROUNDS PvP"))
		KEY_F8:
			dump_scene_tree()
		KEY_F9:
			_toggle_draft_preview()
		KEY_F5:
			if vfx != null and not overlay.visible:
				vfx.run_showcase(overlay, run_state)
				_show_toast("Showcase Demo (~10s)")
		KEY_F6, KEY_QUOTELEFT:
			if debug_menu != null:
				debug_menu.toggle()
				get_viewport().set_input_as_handled()
		KEY_F10:
			auto_dump = not auto_dump
			_show_toast("Auto-dump on scene change: %s" % ("ON" if auto_dump else "OFF"))


## True for built-in aim-assist / center-cursor actions (whole-word match, never ui_*).
func _is_aim_center_action(action_name: String) -> bool:
	# Match whole underscore/space-separated words so unrelated actions ("claim", "ui_*") are never touched.
	var snake := action_name
	var rx := RegEx.new()
	rx.compile("([a-z0-9])([A-Z])")
	snake = rx.sub(snake, "$1_$2", true).to_lower().replace("-", "_").replace(" ", "_")
	if snake.begins_with("ui_"):
		return false
	for tok in snake.split("_", false):
		if tok in ["aim", "assist", "center", "centre", "cursor", "recenter", "autoaim", "aimassist"]:
			return true
	return false


## Move any built-in aim-assist / center-cursor action bound to Q over to V so it
## never fights the [Q] Active Ability keybind.
func _rebind_conflicting_q_actions() -> int:
	var rebound := 0
	for action in InputMap.get_actions():
		if not _is_aim_center_action(String(action)):
			continue
		var events := InputMap.action_get_events(action)
		for ev in events:
			if ev is InputEventKey:
				var ke := ev as InputEventKey
				if ke.keycode == KEY_Q or ke.physical_keycode == KEY_Q:
					InputMap.action_erase_event(action, ev)
					var rep := InputEventKey.new()
					rep.keycode = KEY_V
					rep.physical_keycode = KEY_V
					InputMap.action_add_event(action, rep)
					rebound += 1
					_log("Rebound Q -> V on action '%s'" % String(action))
	return rebound


func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "JVRLHud"
	hud_layer.layer = 100
	add_child(hud_layer)

	var panel := PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.offset_right = -14.0
	panel.offset_left = -14.0
	panel.offset_top = 14.0
	panel.add_theme_stylebox_override("panel", UiTheme.make_pill_box(UiTheme.WHITE, true))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	panel.add_child(column)

	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiTheme.style_text(status_label, 11, UiTheme.MUTED, false)
	column.add_child(status_label)
	panel.modulate = Color(1, 1, 1, 0.7)


func _sync_charge_bar(delta: float) -> void:
	if charge_bar == null or run_state == null:
		return
	_hud_clock += delta
	var charge: float = run_state.active_charge
	var ready_now := charge >= 100.0
	charge_bar.value = charge
	var tint := Color(0.35, 0.55, 0.85)
	if ready_now:
		tint = Color(1.0, 0.80, 0.22).lerp(Color(0.25, 0.90, 1.0), 0.5 + 0.5 * sin(_hud_clock * 4.0))
	_charge_fill.bg_color = tint
	_charge_fill.shadow_color = Color(tint.r, tint.g, tint.b, 0.6)
	_charge_fill.shadow_size = 8 if ready_now else 0
	charge_label.add_theme_color_override("font_color", tint.lerp(Color.WHITE, 0.4))
	charge_label.text = "[Q] %s %s" % [run_state.active_ability_name, "READY" if ready_now else "%d%%" % int(charge)]


func _build_match_hud() -> void:
	match_hud = MatchHudScript.new()
	match_hud.name = "JVRLMatchHud"
	match_hud.run_state = run_state
	match_hud.bootstrap = self
	add_child(match_hud)


func _build_launcher() -> void:
	launcher_layer = CanvasLayer.new()
	launcher_layer.name = "JVRLLauncher"
	launcher_layer.layer = 105
	launcher_layer.visible = false
	add_child(launcher_layer)

	var bar := PanelContainer.new()
	bar.anchor_left = 0.5
	bar.anchor_right = 0.5
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = -315.0
	bar.offset_right = 315.0
	bar.offset_top = -88.0
	bar.offset_bottom = -20.0
	bar.add_theme_stylebox_override("panel", UiTheme.make_shell_box(10))
	launcher_layer.add_child(bar)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	bar.add_child(row)

	var t_btn := Button.new()
	t_btn.text = "3v3 tournament"
	t_btn.custom_minimum_size = Vector2(205, 44)
	UiTheme.apply_button(t_btn, UiTheme.BLUE, 16, 999, 8)
	t_btn.pressed.connect(func(): start_gamemode("tournament_3v3", true))
	row.add_child(t_btn)

	var p_btn := Button.new()
	p_btn.text = "rounds pvp"
	p_btn.custom_minimum_size = Vector2(180, 44)
	UiTheme.apply_button(p_btn, UiTheme.PINK, 16, 999, 8)
	p_btn.pressed.connect(func(): start_gamemode("pvp_rounds", true))
	row.add_child(p_btn)

	var tr_btn := Button.new()
	tr_btn.text = "training"
	tr_btn.custom_minimum_size = Vector2(170, 44)
	UiTheme.apply_button(tr_btn, UiTheme.MINT, 16, 999, 8)
	tr_btn.pressed.connect(func(): start_gamemode("training", true))
	row.add_child(tr_btn)


## Start the actual gamemode loop:
## - tournament_3v3: random Active -> starting passive draft -> R1 (QF FT5) -> win drafts a passive -> Semi (FT5) -> Final (FT7); loss costs a heart, no draft
## - pvp_rounds: random Active -> starting passive draft -> first to 5 sets (FT5 pts/set, win by 2) -> Pick 3 after each set
func start_gamemode(mode_id: String, reset_progress: bool = true) -> String:
	if run_state == null:
		return "No run state"
	if reset_progress:
		run_state.reset_run()
		_losses_since_active_offer = 0
		_set_num = 1
		_you_sets = 0
		_opp_sets = 0
		_pending_launch_mode = ""
		_roll_pending_mode = ""
		_mp_waiting_for_peer = false
		_mp_peer_picked = false
		_mp_draft_timer = 0.0
		if hook_engine != null:
			hook_engine._reset_match_state()
	run_state.mode = mode_id
	_in_active_run = true

	if debug_menu != null and debug_menu.visible:
		debug_menu.set_open(false)
	if launcher_layer != null:
		launcher_layer.visible = false
	if victory_gun != null:
		victory_gun.deactivate()

	# Training mode skips the random roller and goes straight into 3v3 practice with instant [Q].
	if mode_id == "training":
		run_state.active_charge = 100.0
		return _launch_match_scene("training")

	# New run from menu: roll a random Active first, then pick a starting passive before Round 1.
	var in_menu: bool = get_tree().current_scene != null and not get_tree().current_scene.scene_file_path.ends_with("main.tscn")
	if reset_progress and overlay != null and in_menu:
		if active_roller != null:
			var actives: Array = ItemDB.ITEMS.filter(func(x): return x.get("kind", "passive") == "active")
			_roll_pending_mode = mode_id
			if active_roller.start_roll(actives):
				return "Rolling random Active for %s..." % mode_id
			_roll_pending_mode = ""
		return _open_starting_passive_draft(mode_id)

	return _launch_match_scene(mode_id)


func _sets_to_win_for_round(_r: int) -> int:
	# Short 3-round tournament: QF (R1), Semifinals (R2), Final (R3) are all BO1.
	return 1


func _round_name(r: int) -> String:
	var names := ["QUARTERFINALS", "SEMIFINALS", "FINAL"]
	return names[clampi(r - 1, 0, names.size() - 1)]


func _open_starting_passive_draft(mode_id: String) -> String:
	_set_num = 1
	_you_sets = 0
	_opp_sets = 0
	if overlay != null:
		_pending_launch_mode = mode_id
		var starter_picks: Array = ItemDB.roll_passives(3, [])
		var title := "pick your starting passive" if mode_id == "tournament_3v3" else "rounds pvp — pick starting passive"
		overlay.show_draft(starter_picks, run_state.tag_counts(), title)
		return "Opened starting passive draft for %s" % mode_id
	return _launch_match_scene(mode_id)


func _build_active_roller() -> void:
	active_roller = ActiveRollerScript.new()
	active_roller.name = "JVRLActiveRoller"
	active_roller.rolled.connect(_on_active_rolled)
	add_child(active_roller)


## Replay the roll animation any time (debug); equips whatever it lands on.
func test_active_roll() -> String:
	if active_roller == null:
		return "No roller"
	var actives: Array = ItemDB.ITEMS.filter(func(x): return x.get("kind", "passive") == "active")
	_roll_pending_mode = ""
	return "Rolling..." if active_roller.start_roll(actives) else "No actives"


func _on_active_rolled(item: Dictionary) -> void:
	if run_state != null:
		run_state.add_item(item)
		run_state.active_charge = 100.0
		run_state.save_meta()
	_show_toast("Rolled Active [Q]: %s" % item.get("name", "?"))
	var mode := _roll_pending_mode
	_roll_pending_mode = ""
	if mode != "":
		_open_starting_passive_draft(mode)


func _launch_match_scene(mode_id: String) -> String:
	_pending_launch_mode = ""
	if hook_engine != null:
		hook_engine._reset_match_state()
	var is_training := (mode_id == "training")
	var is_pvp := (mode_id == "pvp_rounds")
	var in_steam: bool = (is_pvp and net_sync != null and net_sync.in_steam_lobby())
	var pts: int = run_state.target_points()
	var sets_needed: int = 1 if is_training else (5 if is_pvp else _sets_to_win_for_round(run_state.round_num))

	# Only set mode/format rules (3v3, target points, sets to win); preserve all of the
	# user's own GameConfig/Net settings (difficulty, intro, camera, assists, audio, etc.).
	var cfg_node := get_tree().root.get_node_or_null("GameConfig")
	if cfg_node != null and is_instance_valid(cfg_node):
		cfg_node.set("team_size", 3)
		cfg_node.set("set_points", pts)
		cfg_node.set("sets_to_win", sets_needed)
		cfg_node.set("match_intro", false)
		cfg_node.set("replay_capture", false)

	var net_node := get_tree().root.get_node_or_null("Net")
	if net_node != null and is_instance_valid(net_node):
		if in_steam:
			# Preserve active Steam lobby; host configures ROUNDS rules and tries the real lobby start method
			# instead of forcing change_scene_to_file() out from under the lobby (which dumped you in 6v6 bots).
			if net_sync.is_host():
				net_node.set("team_size", 3)
				net_node.set("rule_points", pts)
				net_node.set("rule_sets", sets_needed)
				net_node.set("rule_intro", false)
				net_node.set("rule_replays", false)
				net_node.set("practice", false)
				net_sync.send_round_state(run_state.pvp_you_rounds, run_state.pvp_opp_rounds)
				net_sync.send_banner("rounds pvp (%d-%d) · steam" % [run_state.pvp_you_rounds, run_state.pvp_opp_rounds], "Rare")
				for m in ["start_match", "begin_match", "launch_match"]:
					if net_node.has_method(m):
						net_node.call(m)
						_log("Started Steam lobby match via Net.%s()" % m)
						return "Launched ROUNDS PvP (Steam)"
			_update_hud("ROUNDS PvP armed — hit Start in your Steam lobby!")
			_log("ROUNDS PvP (Steam) armed; waiting for lobby Start (avoids 6v6 bot desync)")
			return "ROUNDS PvP (Steam) armed — hit Start in lobby"
		else:
			net_node.set("active", false)
			# Training uses a real local 3v3 match (set_points=99) so you actually get 2 CPU teammates!
			net_node.set("practice", false)
			net_node.set("team_size", 3)
			net_node.set("rule_points", pts)
			net_node.set("rule_sets", sets_needed)
			net_node.set("rule_intro", false)
			net_node.set("rule_replays", false)
			net_node.set("in_match", true)

	if overlay != null and overlay.visible:
		overlay.hide_draft()
	if launcher_layer != null:
		launcher_layer.visible = false
	if victory_gun != null:
		victory_gun.deactivate()

	var label := "Training (3v3)" if is_training else ("3v3 Tournament" if mode_id == "tournament_3v3" else ("ROUNDS PvP (Steam)" if in_steam else "ROUNDS PvP (Local)"))
	_log("Launching gamemode -> %s (pts=%d, round=%d)" % [label, run_state.target_points(), run_state.round_num])
	_update_hud("Launching %s..." % label)

	var main_path := "res://game/main/main.tscn"
	if ResourceLoader.exists(main_path):
		var err := get_tree().change_scene_to_file(main_path)
		if err != OK:
			_log("change_scene_to_file(%s) failed: %d" % [main_path, err])
			return "Failed to load %s (err %d)" % [main_path, err]
	return "Launched %s" % label


func _round_banner_title() -> String:
	if run_state.mode == "training":
		return "training  ·  3v3  ·  [q] auto-refill"
	if run_state.mode == "pvp_rounds":
		return "rounds pvp  (%d - %d)  ·  ft%d" % [run_state.pvp_you_rounds, run_state.pvp_opp_rounds, run_state.target_points()]
	return "%s  ·  bo1  ·  ft%d" % [_round_name(run_state.round_num).to_lower(), run_state.target_points()]


func _build_overlay() -> void:
	overlay = DraftOverlayScript.new()
	overlay.name = "JVRLDraftOverlay"
	overlay.item_chosen.connect(_on_item_chosen)
	add_child(overlay)


func _build_pause_panel() -> void:
	pause_panel = PauseBuildPanelScript.new()
	pause_panel.name = "JVRLPauseBuildPanel"
	pause_panel.run_state = run_state
	pause_panel.overlay = overlay
	pause_panel.active_roller = active_roller
	pause_panel.debug_menu = debug_menu
	add_child(pause_panel)


func _build_debug_menu() -> void:
	debug_menu = DebugMenuScript.new()
	debug_menu.name = "JVRLDebugMenu"
	debug_menu.run_state = run_state
	debug_menu.hook_engine = hook_engine
	debug_menu.vfx_manager = vfx
	debug_menu.overlay = overlay
	debug_menu.bootstrap = self
	add_child(debug_menu)


func _update_hud(extra: String = "") -> void:
	if status_label == null:
		return
	var style_name: String = run_state.current_style
	var hearts: int = run_state.hearts
	var round_num: int = run_state.round_num
	var mode_tag := "3v3 Tourney" if run_state.mode == "tournament_3v3" else "ROUNDS PvP"
	var role_tag: String = net_sync.role_label() if net_sync != null else "LOCAL"
	var text := "JVRL v%s · %s · [F5] Demo  [F6] Debug" % [MOD_VERSION, role_tag]
	if extra != "":
		text += "\n" + extra
	status_label.text = text


func _show_toast(msg: String) -> void:
	_log(msg)
	_update_hud(msg)


func _toggle_draft_preview() -> void:
	if overlay.visible:
		overlay.hide_draft()
		return
	var is_pvp: bool = (run_state.mode == "pvp_rounds")
	var count := 3
	var title := "rounds pvp — pick 1 of 3 passives" if is_pvp else "3v3 Tournament — Draft 1 of 3"
	var picks: Array = ItemDB.roll_passives(count, run_state.owned_ids) if is_pvp else ItemDB.roll_choices(count, run_state.owned_ids)
	overlay.show_draft(picks, run_state.tag_counts(), title)


func _on_round_finished(won: bool) -> void:
	if run_state.mode == "training":
		return
	var sets_needed: int = _sets_to_win_for_round(run_state.round_num) if run_state.mode == "tournament_3v3" else 1
	if won:
		_you_sets += 1
	else:
		_opp_sets += 1

	var match_over := (_you_sets >= sets_needed or _opp_sets >= sets_needed)
	if not match_over:
		_set_num += 1
		var label := "set %d (%d-%d)  ·  next set" % [_set_num, _you_sets, _opp_sets]
		_show_toast(label)
		return

	var match_won := (_you_sets >= sets_needed)
	_set_num = 1
	_you_sets = 0
	_opp_sets = 0

	if run_state.mode == "pvp_rounds":
		if match_won:
			run_state.pvp_you_rounds += 1
			if run_state.pvp_you_rounds >= 5:
				_in_active_run = false
				_pending_launch_mode = ""
				var final_you: int = run_state.pvp_you_rounds
				var final_opp: int = run_state.pvp_opp_rounds
				vfx.banner("rounds victory (%d-%d)!" % [final_you, final_opp], "Godly")
				_show_toast("You won the ROUNDS PvP match %d-%d! Pick a mode to rematch." % [final_you, final_opp])
				run_state.reset_run()
				if hook_engine != null:
					hook_engine._reset_match_state()
				if launcher_layer != null:
					launcher_layer.visible = true
				if victory_gun != null:
					victory_gun.activate()
				return
			_pending_launch_mode = "pvp_rounds"
			_start_mp_draft_pause("set won (%d-%d) — pick a passive (20s)" % [run_state.pvp_you_rounds, run_state.pvp_opp_rounds], 0.0)
		else:
			run_state.pvp_opp_rounds += 1
			_losses_since_active_offer += 1
			if run_state.pvp_opp_rounds >= 5:
				_in_active_run = false
				_pending_launch_mode = ""
				var final_you: int = run_state.pvp_you_rounds
				var final_opp: int = run_state.pvp_opp_rounds
				vfx.banner("ROUNDS DEFEAT (%d-%d)" % [final_you, final_opp], "Secret")
				_show_toast("Lost the ROUNDS PvP match %d-%d. Pick a mode to rematch." % [final_you, final_opp])
				run_state.reset_run()
				if hook_engine != null:
					hook_engine._reset_match_state()
				if launcher_layer != null:
					launcher_layer.visible = true
				return
			_pending_launch_mode = "pvp_rounds"
			# Small catch-up rarity buff for the set loser.
			_start_mp_draft_pause("set lost (%d-%d) — catch-up luck + (20s)" % [run_state.pvp_you_rounds, run_state.pvp_opp_rounds], 0.35)
		return

	if match_won:
		if run_state.round_num >= 3:
			_in_active_run = false
			_pending_launch_mode = ""
			run_state.champion_wins += 1
			run_state.best_round = maxi(run_state.best_round, 3)
			vfx.banner("tournament champion!", "Godly")
			_show_toast("Champion! Wins: %d (style: %s) — pick a mode to play again!" % [run_state.champion_wins, run_state.current_style])
			run_state.save_meta()
			run_state.reset_run()
			if hook_engine != null:
				hook_engine._reset_match_state()
			if launcher_layer != null:
				launcher_layer.visible = true
			if victory_gun != null:
				victory_gun.activate()
			return
		# Heart recovery after winning Semifinals (heading into Final!)
		var heal_note := ""
		if run_state.round_num == 2 and run_state.hearts < run_state.max_hearts:
			run_state.hearts += 1
			heal_note = " (+1 heart!)"
		run_state.round_num += 1
		run_state.best_round = maxi(run_state.best_round, run_state.round_num)
		run_state.save_meta()
		_pending_launch_mode = "tournament_3v3"
		var include_active := (_losses_since_active_offer >= 3)
		var picks: Array
		if include_active:
			_losses_since_active_offer = 0
			picks = ItemDB.roll_draft_with_active(3, run_state.owned_ids, run_state.active_ability_id)
		else:
			picks = ItemDB.roll_passives(3, run_state.owned_ids)
		overlay.show_draft(picks, run_state.tag_counts(), "draft 1 of 3 for %s (ft%d)%s" % [_round_name(run_state.round_num).to_lower(), run_state.target_points(), heal_note])
	else:
		run_state.hearts = maxi(0, run_state.hearts - 1)
		_losses_since_active_offer += 1
		if run_state.hearts <= 0:
			_in_active_run = false
			_pending_launch_mode = ""
			vfx.banner("RUN OVER AT %s" % _round_name(run_state.round_num), "Secret")
			_show_toast("Run Over at %s — click 3v3 Tournament to retry!" % _round_name(run_state.round_num))
			run_state.reset_run()
			if hook_engine != null:
				hook_engine._reset_match_state()
			if launcher_layer != null:
				launcher_layer.visible = true
		else:
			# No passive draft on Tournament loss (prevents farming passives by throwing matches).
			_pending_launch_mode = ""
			vfx.banner("match lost — %d hearts left" % run_state.hearts, "Rare")
			_show_toast("Match lost! %d Hearts left — retrying %s." % [run_state.hearts, _round_name(run_state.round_num)])
			if hook_engine != null:
				hook_engine._reset_match_state()
			call_deferred("_launch_match_scene", "tournament_3v3")


func _start_mp_draft_pause(title: String, luck_bonus: float = 0.0) -> void:
	var in_steam: bool = (net_sync != null and net_sync.in_steam_lobby())
	if in_steam:
		_mp_peer_picked = false
		_mp_waiting_for_peer = false
		_mp_draft_timer = MP_DRAFT_TIMEOUT
		if net_sync.is_host():
			net_sync.send_banner("draft pause — 20s to pick!", "Rare")
	else:
		_mp_draft_timer = 0.0
	var include_active := (_losses_since_active_offer >= 3)
	var picks: Array
	if include_active:
		_losses_since_active_offer = 0
		picks = ItemDB.roll_draft_with_active(3, run_state.owned_ids, run_state.active_ability_id, luck_bonus)
		title = "active unlocked! · " + title
	else:
		picks = ItemDB.roll_passives(3, run_state.owned_ids, luck_bonus)
	overlay.show_draft(picks, run_state.tag_counts(), title)


func _on_item_chosen(item: Dictionary) -> void:
	var result: Dictionary = run_state.add_item(item)
	var msg := "Picked: %s" % item.get("name", "?")
	if result.has("equipped_active"):
		msg = "Equipped Active [Q]: %s" % result["equipped_active"]
	elif result.has("transformed"):
		msg += "  >> STYLE TRANSFORM: %s!" % result["transformed"]
		vfx.on_style_transform(result["transformed"])
	run_state.save_meta()
	_show_toast(msg)
	var in_steam: bool = (run_state.mode == "pvp_rounds" and net_sync != null and net_sync.in_steam_lobby())
	if in_steam:
		net_sync.send_draft_pick(item)
	if _pending_launch_mode != "":
		if in_steam and not _mp_peer_picked and _mp_draft_timer > 0.0:
			_mp_waiting_for_peer = true
			_show_toast("Waiting for opponent to pick... (%ds left)" % int(ceilf(_mp_draft_timer)))
			return
		_mp_waiting_for_peer = false
		_mp_draft_timer = 0.0
		var m := _pending_launch_mode
		var in_live_steam_match: bool = (in_steam and get_tree().current_scene != null and get_tree().current_scene.scene_file_path.ends_with("main.tscn"))
		_pending_launch_mode = ""
		if in_live_steam_match:
			if overlay != null and overlay.visible:
				overlay.hide_draft()
			if hook_engine != null:
				hook_engine._round_lock = false
			_show_toast("Next set starting (%d-%d)!" % [run_state.pvp_you_rounds, run_state.pvp_opp_rounds])
		else:
			_launch_match_scene(m)


func _on_steam_match_started() -> void:
	if net_sync != null and net_sync.in_steam_lobby():
		var already_armed := _in_active_run
		run_state.mode = "pvp_rounds"
		_in_active_run = true
		_show_toast("Steam ROUNDS PvP active (%s)" % net_sync.role_label())
		if vfx != null:
			vfx.banner("rounds pvp · steam", "Rare")
		# Friends who didn't click "rounds pvp" in the lobby still get their starting roll + passive draft!
		if not already_armed and active_roller != null:
			run_state.reset_run()
			_losses_since_active_offer = 0
			run_state.mode = "pvp_rounds"
			var actives: Array = ItemDB.ITEMS.filter(func(x): return x.get("kind", "passive") == "active")
			_roll_pending_mode = "pvp_rounds"
			if not active_roller.start_roll(actives):
				_roll_pending_mode = ""
				_open_starting_passive_draft("pvp_rounds")


func _on_remote_active_requested(peer_id: String, ability_id: String, actor_name: String = "") -> void:
	if net_sync != null and not net_sync.is_host():
		return
	if hook_engine != null and hook_engine.has_method("trigger_remote_active"):
		var msg: String = hook_engine.trigger_remote_active(ability_id, actor_name)
		_show_toast("[%s] %s" % [peer_id, msg])


func _on_remote_draft_picked(peer_id: String, item: Dictionary) -> void:
	var item_id := str(item.get("id", ""))
	if hook_engine != null and hook_engine.has_method("register_peer_passive") and item.get("kind", "passive") != "active":
		hook_engine.register_peer_passive(peer_id, item_id)
	_mp_peer_picked = true
	_show_toast("[%s] drafted: %s" % [peer_id, str(item.get("name", "?"))])
	if _mp_waiting_for_peer and _pending_launch_mode != "":
		_mp_waiting_for_peer = false
		_mp_draft_timer = 0.0
		_launch_match_scene(_pending_launch_mode)


func _on_remote_banner(label: String, tier: String) -> void:
	if vfx != null and label != "":
		vfx.banner(label, tier)


func _on_remote_style(style_name: String) -> void:
	if style_name != "":
		_show_toast("Opponent style: %s" % style_name)


func _on_remote_round_state(you_r: int, opp_r: int) -> void:
	# Mirror host's perspective (flipped for client).
	run_state.pvp_you_rounds = opp_r
	run_state.pvp_opp_rounds = you_r
	_update_hud("rounds pvp (%d-%d) synced" % [run_state.pvp_you_rounds, run_state.pvp_opp_rounds])


func dump_scene_tree() -> void:
	_dump_count += 1
	var root := get_tree().root
	var cur := get_tree().current_scene
	var lines: Array[String] = []
	var interesting: Array[Dictionary] = []

	lines.append("=== JVRL Scene Dump #%d ===" % _dump_count)
	lines.append("Timestamp: %s" % Time.get_datetime_string_from_system())
	lines.append("Current scene: %s" % (cur.scene_file_path if cur else "<none>"))
	lines.append("Godot: %s" % Engine.get_version_info().get("string", "?"))
	lines.append("")
	lines.append("--- FULL TREE (with scripts & groups) ---")
	_walk_node(root, 0, lines, interesting)

	lines.append("")
	lines.append("--- INTERESTING NODES (%d) ---" % interesting.size())
	for entry in interesting:
		lines.append("[%s] %s (%s)" % [entry["class"], entry["path"], entry["script"]])
		if entry["props"].size() > 0:
			lines.append("  props: %s" % ", ".join(entry["props"]))
		if entry["signals"].size() > 0:
			lines.append("  signals: %s" % ", ".join(entry["signals"]))

	var txt_file := FileAccess.open(DUMP_TXT, FileAccess.WRITE)
	if txt_file:
		txt_file.store_string("\n".join(lines))
		txt_file.close()

	var json_file := FileAccess.open(DUMP_JSON, FileAccess.WRITE)
	if json_file:
		json_file.store_string(JSON.stringify({
			"dump_id": _dump_count,
			"timestamp": Time.get_datetime_string_from_system(),
			"scene": cur.scene_file_path if cur else "",
			"interesting": interesting
		}, "\t"))
		json_file.close()

	_show_toast("Dumped #%d -> %s (%d hook candidates)" % [_dump_count, DUMP_TXT, interesting.size()])


func _walk_node(node: Node, depth: int, lines: Array[String], interesting: Array[Dictionary]) -> void:
	if node == hud_layer or node == launcher_layer or node == overlay or node == vfx or node == debug_menu or node == match_hud or node == active_roller or node == pause_panel:
		return
	var indent := "  ".repeat(mini(depth, 16))
	var scr: Script = node.get_script()
	var scr_path := scr.resource_path if scr else ""
	var groups := node.get_groups()
	var grp_str := (" groups=%s" % str(groups)) if groups.size() > 0 else ""
	var scr_str := (" script=%s" % scr_path) if scr_path != "" else ""
	lines.append("%s%s [%s]%s%s" % [indent, node.name, node.get_class(), scr_str, grp_str])

	if _is_interesting(node.name, scr_path):
		var props: Array[String] = []
		for p in node.get_property_list():
			var usage: int = int(p.get("usage", 0))
			if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0:
				var pname: String = str(p.get("name", ""))
				if not pname.begins_with("_"):
					var val = node.get(pname)
					props.append("%s=%s" % [pname, _short_val(val)])
		var sigs: Array[String] = []
		for s in node.get_signal_list():
			var sname: String = str(s.get("name", ""))
			if scr != null and node.has_signal(sname):
				sigs.append(sname)
		interesting.append({
			"path": str(node.get_path()),
			"name": str(node.name),
			"class": node.get_class(),
			"script": scr_path,
			"groups": Array(groups),
			"props": props,
			"signals": sigs.slice(0, 20)
		})

	for child in node.get_children():
		_walk_node(child, depth + 1, lines, interesting)


func _is_interesting(node_name: String, scr_path: String) -> bool:
	var low := (node_name + " " + scr_path).to_lower()
	for kw in INTEREST_KEYWORDS:
		if low.contains(kw):
			return true
	return false


func _short_val(v) -> String:
	var s := str(v)
	return s.substr(0, 40) + "..." if s.length() > 43 else s


func _log(msg: String) -> void:
	print("[JVRL] %s" % msg)
