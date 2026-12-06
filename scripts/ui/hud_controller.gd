extends CanvasLayer
class_name HUDController

## Full Right-Sidebar HUD (inspired by hope-for-the-future + Runehold + wolrd-of-craft):
## - RightSidebar (full right height): Minimap top, 4-resource grid + Supply, Bangun/Pasukan/Hero tabs,
##   Live 3D Preview Card in right corner, and 2-column scrollable build/troop cards.
## - TopRibbon: Day Phase, Wave Preview, Runes, Foes, Keep status, Next [T], Preview [F1].
## - BottomDock (left of sidebar): Hero Portrait/Skills / Selected Building Queue & Garrison / Selected Troops.
## - Vertical Stardew Fishing Meter (just left of RightSidebar) + Fishing Status Banner.

const DEV_PREVIEW_ENABLED: bool = true

@onready var wood_label: Label = %WoodLabel
@onready var stone_label: Label = %StoneLabel
@onready var gold_label: Label = %GoldLabel
@onready var food_label: Label = %FoodLabel
@onready var supply_label: Label = %SupplyLabel
@onready var keep_mini_label: Label = %KeepMiniLabel
@onready var phase_label: Label = %PhaseLabel
@onready var time_bar: ProgressBar = %TimeBar
@onready var wave_preview_label: Label = %WavePreviewLabel
@onready var runes_label: Label = %RunesLabel
@onready var enemies_label: Label = %EnemiesLabel
@onready var keep_status_label: Label = %KeepStatusLabel
@onready var build_btn: Button = %BuildButton
@onready var next_phase_btn: Button = %NextPhaseButton
@onready var lobby_btn: Button = %LobbyButton
@onready var graphics_btn: Button = %GraphicsButton
@onready var dev_preview_toggle: Button = %DevPreviewToggle
@onready var root_control: Control = $Root
@onready var team_mode_badge: PanelContainer = %TeamModeBadge
@onready var team_mode_label: Label = %TeamModeLabel
@onready var perf_badge: PanelContainer = %PerfBadge
@onready var perf_badge_label: Label = %PerfBadgeLabel

@onready var tab_build_btn: Button = %TabBuildBtn
@onready var tab_troops_btn: Button = %TabTroopsBtn
@onready var tab_hero_btn: Button = %TabHeroBtn
@onready var build_preview_box: PanelContainer = %BuildPreviewBox
@onready var preview_thumb_rect: TextureRect = %PreviewThumbRect
@onready var preview_title_label: Label = %PreviewTitleLabel
@onready var preview_cost_label: Label = %PreviewCostLabel
@onready var preview_desc_label: Label = %PreviewDescLabel
@onready var preview_btn_row: HBoxContainer = %PreviewBtnRow
@onready var build_cards_grid: GridContainer = %BuildCardsGrid
@onready var troops_tab_grid: GridContainer = %TroopsTabGrid
@onready var hero_tab_box: VBoxContainer = %HeroTabBox

@onready var banner_label: Label = %BannerLabel
@onready var dev_preview_panel: PanelContainer = %DevPreviewPanel
@onready var dev_class_row: HBoxContainer = %DevClassRow
@onready var dev_skill_row: HBoxContainer = %DevSkillRow
@onready var dev_utility_row: HBoxContainer = %DevUtilityRow
@onready var dev_utility_row_2: HBoxContainer = %DevUtilityRow2

@onready var relic_strip: VBoxContainer = %RelicStrip
@onready var build_tooltip: PanelContainer = %BuildTooltip
@onready var tooltip_title: Label = %TooltipTitle
@onready var tooltip_desc: Label = %TooltipDesc
@onready var tooltip_action_label: Label = %TooltipActionLabel
@onready var tooltip_progress: ProgressBar = %TooltipProgress

@onready var minimap_panel: Control = %MinimapPanel
@onready var bottom_dock: PanelContainer = %BottomDock
@onready var command_mode_banner: Label = %CommandModeBanner

@onready var hero_context_view: HBoxContainer = %HeroContextView
@onready var hero_portrait_rect: TextureRect = %HeroPortraitRect
@onready var class_header_label: Label = %ClassHeaderLabel
@onready var hero_compact_stat_label: Label = %HeroCompactStatLabel
@onready var hp_bar: ProgressBar = %HpBar
@onready var hp_label: Label = %HpLabel
@onready var rune_bar: ProgressBar = %RuneBar
@onready var hero_stats_summary: Label = %HeroStatsSummary
@onready var skill_1_icon: TextureRect = %Skill1Icon
@onready var skill_2_icon: TextureRect = %Skill2Icon
@onready var skill_3_icon: TextureRect = %Skill3Icon
@onready var skill_1_cd_label: Label = %Skill1CdLabel
@onready var skill_2_cd_label: Label = %Skill2CdLabel
@onready var skill_3_cd_label: Label = %Skill3CdLabel
@onready var dash_cd_label: Label = %DashCdLabel

@onready var building_context_view: HBoxContainer = %BuildingContextView
@onready var bldg_preview_thumb: TextureRect = %BldgPreviewThumb
@onready var bldg_title_label: Label = %BldgTitleLabel
@onready var bldg_hp_bar: ProgressBar = %BldgHpBar
@onready var bldg_hp_label: Label = %BldgHpLabel
@onready var bldg_desc_label: Label = %BldgDescLabel
@onready var bldg_train_box: VBoxContainer = %BldgTrainBox
@onready var bldg_train_header: Label = %BldgTrainHeader
@onready var bldg_train_active_label: Label = %BldgTrainActiveLabel
@onready var bldg_train_progress: ProgressBar = %BldgTrainProgress
@onready var bldg_queue_row: HBoxContainer = %BldgQueueRow
@onready var bldg_garrison_box: VBoxContainer = %BldgGarrisonBox
@onready var bldg_garrison_header: Label = %BldgGarrisonHeader
@onready var bldg_garrison_row: HBoxContainer = %BldgGarrisonRow

@onready var units_context_view: VBoxContainer = %UnitsContextView
@onready var unit_filter_row: HBoxContainer = %UnitFilterRow
@onready var unit_cards_grid: GridContainer = %UnitCardsGrid

@onready var fishing_meter_panel: PanelContainer = %FishingMeterPanel
@onready var fishing_item_hint: Label = %FishingItemHint
@onready var fishing_track: Panel = %FishingTrack
@onready var fishing_green_zone: ColorRect = %FishingGreenZone
@onready var fishing_fish_marker: ColorRect = %FishingFishMarker
@onready var fishing_catch_bar: ProgressBar = %FishingCatchBar
@onready var fishing_status_panel: PanelContainer = %FishingStatusPanel
@onready var fishing_status_label: Label = %FishingStatusLabel
@onready var cancel_fish_btn: Button = %CancelFishBtn

@onready var relic_modal: ColorRect = %RelicModal
@onready var relic_cards_row: HBoxContainer = %RelicCardsRow
@onready var summary_modal: ColorRect = %SummaryModal
@onready var summary_title: Label = %SummaryTitle
@onready var summary_reason: Label = %SummaryReason
@onready var summary_stats: Label = %SummaryStats
@onready var retry_button: Button = %RetryButton
@onready var hero_select_modal: ColorRect = %HeroSelectModal
@onready var modal_title_label: Label = %Title
@onready var modal_subtitle_label: Label = %Subtitle
@onready var mode_tabs_row: HBoxContainer = %ModeTabsRow
@onready var solo_mode_section: VBoxContainer = %SoloModeSection
@onready var hero_cards_row: HBoxContainer = %HeroCardsRow
@onready var start_hero_btn: Button = %StartHeroButton
@onready var skirmish_mode_section: VBoxContainer = %SkirmishModeSection
@onready var lan_lobby_section: VBoxContainer = %LanLobbySection
@onready var graphics_modal: ColorRect = %GraphicsModal
@onready var graphics_vbox: VBoxContainer = %GraphicsVBox

var _active_modal_tab: String = "solo" # "solo", "skirmish", "lan"
var _sk_format: String = "1v1"
var _sk_team: int = 0
var _sk_class: String = "knight"
var _sk_gold: int = 120
var _sk_diff: String = "normal"
var _lan_name_edit: LineEdit = null
var _lan_ip_edit: LineEdit = null
var _lan_port_edit: LineEdit = null
var _lan_format: String = "1v1"
var _lan_gold: int = 120
const MOBILE_TOUCH_HUD_SCRIPT: Script = preload("res://scripts/ui/mobile_touch_hud.gd")

var _lan_status_text: String = "Siap — buat Room baru atau gabung via IP / Room LAN Aktif."
var _lan_status_col: Color = Color(0.76, 0.86, 0.94)
var _touch_hud: Control = null

var _banner_tween: Tween = null
var _pending_relic_choices: Array = []
var _hero_card_panels: Dictionary = {}
var _hero_preview_atlases: Array[AtlasTexture] = []
var _hero_portrait_atlas: AtlasTexture = null
var _hero_anim_accum: float = 0.0
var _context_refresh_accum: float = 0.0
var _perf_accum: float = 0.25
var _icon_cache: Dictionary = {}

var _dev_class_buttons: Dictionary = {}
var _dev_skill_buttons: Array[Button] = []
var _dev_no_cd_check: CheckButton = null

var _selected_units: Array[Node3D] = []
var _selected_building: BuildPlot = null
var _current_command_mode: String = ""
var _current_hero_skills: Array = []
var _current_hero_class: String = "knight"
var _active_tab: String = "bangun"
var _preview_building_id: String = "town_hall"

const BUILD_SHORT_NAMES: Dictionary = {
	"town_hall": "Keep",
	"house": "House",
	"lumber_camp": "Lumber",
	"stone_quarry": "Quarry",
	"windmill": "Windmill",
	"wheat_field": "Wheat",
	"fishing_pier": "Pier",
	"barracks": "Barracks",
	"archery": "Archery",
	"watchtower": "Tower",
	"wooden_wall": "Wall",
	"blacksmith": "Smith",
}


func _ready() -> void:
	EventBus.time_of_day_updated.connect(_on_time_of_day_updated)
	EventBus.gold_changed.connect(_on_gold_changed)
	EventBus.resources_changed.connect(_on_resources_changed)
	EventBus.economy_updated.connect(_on_economy_updated)
	EventBus.town_hall_status_changed.connect(_on_town_hall_status_changed)
	EventBus.portal_charged.connect(_on_portal_charged)
	EventBus.enemies_count_changed.connect(_on_enemies_count_changed)
	EventBus.hero_hp_changed.connect(_on_hero_hp_changed)
	EventBus.hero_stats_changed.connect(_on_hero_stats_changed)
	EventBus.hero_skills_configured.connect(_on_hero_skills_configured)
	EventBus.hero_skill_cooldown.connect(_on_hero_skill_cooldown)
	EventBus.interact_prompt_updated.connect(_on_interact_prompt_updated)
	EventBus.build_mode_changed.connect(_on_build_mode_changed)
	EventBus.building_constructed.connect(func(_bid: String, _lv: int, _pos: Vector3) -> void: _rebuild_sidebar_contents())
	EventBus.building_destroyed.connect(func(_bid: String, _pos: Vector3) -> void: _rebuild_sidebar_contents())
	EventBus.selection_changed.connect(_on_selection_changed)
	EventBus.command_mode_changed.connect(_on_command_mode_changed)
	EventBus.fishing_state_changed.connect(_on_fishing_state_changed)
	EventBus.relic_acquired.connect(_on_relic_acquired)
	EventBus.relic_choice_requested.connect(_on_relic_choice_requested)
	EventBus.run_ended.connect(_on_run_ended)
	EventBus.status_banner_requested.connect(_on_banner_requested)

	if build_btn != null:
		build_btn.pressed.connect(_on_build_btn_pressed)
	if next_phase_btn != null:
		next_phase_btn.pressed.connect(_on_next_phase_pressed)
	if lobby_btn != null:
		lobby_btn.pressed.connect(func() -> void: _open_mode_modal(_active_modal_tab if GameManager.is_pvp_mode() else "solo"))
	if graphics_btn != null:
		graphics_btn.pressed.connect(_toggle_graphics_modal)
	if retry_button != null:
		retry_button.pressed.connect(func() -> void: GameManager.reset_run(true))
	if start_hero_btn != null:
		start_hero_btn.pressed.connect(_confirm_hero_selection)
	EventBus.game_mode_changed.connect(func(_m: String, _t: int) -> void: _refresh_team_mode_badge())
	EventBus.pvp_match_started.connect(func(_cfg: Dictionary) -> void:
		if hero_select_modal != null and hero_select_modal.visible:
			hero_select_modal.visible = false
		if summary_modal != null:
			summary_modal.visible = false
		_refresh_team_mode_badge()
		_rebuild_sidebar_contents()
		_refresh_context_dock()
	)
	NetworkManager.lobby_updated.connect(func(_slots: Array, _info: Dictionary) -> void:
		if _active_modal_tab == "lan" and hero_select_modal != null and hero_select_modal.visible:
			_rebuild_lan_lobby_section()
	)
	NetworkManager.discovered_rooms_changed.connect(func(_rooms: Array) -> void:
		if _active_modal_tab == "lan" and NetworkManager.net_mode == "offline" and hero_select_modal != null and hero_select_modal.visible:
			_rebuild_lan_lobby_section()
	)
	NetworkManager.connection_status_changed.connect(func(status: String, msg: String) -> void:
		_lan_status_text = msg
		_lan_status_col = Color(0.55, 0.96, 0.65) if status in ["hosting", "connected"] else (Color(1.0, 0.48, 0.42) if status == "error" else Color(0.82, 0.88, 0.96))
		if _active_modal_tab == "lan" and hero_select_modal != null and hero_select_modal.visible:
			_rebuild_lan_lobby_section()
	)
	if tab_build_btn != null:
		tab_build_btn.pressed.connect(func() -> void: _set_sidebar_tab("bangun"))
	if tab_troops_btn != null:
		tab_troops_btn.pressed.connect(func() -> void: _set_sidebar_tab("pasukan"))
	if tab_hero_btn != null:
		tab_hero_btn.pressed.connect(func() -> void: _set_sidebar_tab("hero"))
	if cancel_fish_btn != null:
		cancel_fish_btn.add_to_group("fishing_cancel_btn")
		cancel_fish_btn.pressed.connect(func() -> void:
			var fm: Node = get_tree().get_first_node_in_group("fishing_minigame")
			if fm != null and fm.has_method("cancel_fishing"):
				fm.call("cancel_fishing")
		)
	EventBus.graphics_settings_changed.connect(func(_p: String, _c: Dictionary) -> void:
		_refresh_perf_badge()
		if graphics_modal != null and graphics_modal.visible:
			_rebuild_graphics_modal()
	)
	EventBus.touch_controls_changed.connect(func(_m: String, _v: String, _a: bool) -> void:
		if graphics_modal != null and graphics_modal.visible:
			_rebuild_graphics_modal()
	)

	if root_control != null:
		_touch_hud = MOBILE_TOUCH_HUD_SCRIPT.new() as Control
		root_control.add_child(_touch_hud)
		if relic_modal != null:
			root_control.move_child(_touch_hud, relic_modal.get_index())
		var top_rib: Control = root_control.get_node_or_null("TopRibbon") as Control
		var right_sb: Control = root_control.get_node_or_null("RightSidebar") as Control
		_touch_hud.call("bind_hud_chrome",
			[top_rib, right_sb, bottom_dock, build_tooltip, dev_preview_panel, fishing_status_panel, fishing_meter_panel],
			[hero_select_modal, graphics_modal, relic_modal, summary_modal]
		)

	if banner_label != null:
		banner_label.modulate.a = 0.0

	_populate_hero_select_cards()
	_highlight_hero_card(GameManager.selected_hero_class)
	_setup_mode_tabs()
	_rebuild_skirmish_section()
	_rebuild_lan_lobby_section()
	_setup_dev_preview_panel()
	_apply_mobile_safe_area()

	_on_economy_updated(
		GameManager.gold,
		GameManager.wood,
		GameManager.stone,
		GameManager.food,
		GameManager.supply_used,
		GameManager.supply_max
	)
	_on_portal_charged(GameManager.rune_charges, GameManager.required_runes)
	_refresh_keep_top_status(GameManager.has_town_hall, 0.0, 0.0, 1)
	var init_cdef: Dictionary = HeroClassCatalog.get_class_def(GameManager.selected_hero_class)
	_on_hero_skills_configured(GameManager.selected_hero_class, init_cdef.get("skills", []) as Array)
	_refresh_relic_strip()
	_set_sidebar_tab("bangun")
	_refresh_preview_box(_preview_building_id)
	_refresh_context_dock()
	_refresh_team_mode_badge()
	_refresh_perf_badge()
	call_deferred("_sync_initial_hero_ui")
	call_deferred("_maybe_open_hero_select")


func _sync_initial_hero_ui() -> void:
	var cdef: Dictionary = HeroClassCatalog.get_class_def(GameManager.selected_hero_class)
	_on_hero_skills_configured(GameManager.selected_hero_class, cdef.get("skills", []) as Array)
	var hero: HeroController = get_tree().get_first_node_in_group("hero") as HeroController
	if hero != null:
		if hero.stats != null:
			_on_hero_stats_changed(hero.stats)
		_on_hero_hp_changed(hero.current_hp, hero.stats.max_health if hero.stats != null else 120.0)
	_on_time_of_day_updated(0.38, GameManager.current_phase, GameManager.current_day)


func _maybe_open_hero_select() -> void:
	var all_args: PackedStringArray = OS.get_cmdline_args() + OS.get_cmdline_user_args()
	var force_modal: bool = false
	var is_preview_world: bool = false
	var open_graphics: bool = false
	var open_lobby: bool = false
	for a: String in all_args:
		if a == "--preview-hero-select":
			force_modal = true
		elif a == "--preview-lobby":
			open_lobby = true
		elif a == "--preview-graphics":
			is_preview_world = true
			open_graphics = true
		elif (
			a.begins_with("--preview-class=")
			or a == "--preview-showcase"
			or a == "--preview-construction"
			or a == "--preview-rts"
			or a == "--preview-fishing"
			or a == "--preview-fire"
			or a == "--preview-pvp"
			or a == "--preview-mobile"
			or a == "--auto-start"
		):
			is_preview_world = true
	if open_lobby:
		NetworkManager.host_lan_room("Komandan", "knight", "2v2", 17777, 120)
		_open_mode_modal("lan")
	elif force_modal or (DisplayServer.get_name() != "headless" and not GameManager.hero_selected and not is_preview_world):
		_open_mode_modal("solo")
	if open_graphics:
		_open_graphics_modal()


func _open_hero_select() -> void:
	_open_mode_modal("solo")


func _open_mode_modal(tab_id: String = "solo") -> void:
	if hero_select_modal == null:
		return
	_highlight_hero_card(GameManager.selected_hero_class)
	_set_modal_tab(tab_id)
	hero_select_modal.visible = true
	if not NetworkManager.is_lan_active():
		get_tree().paused = true


func _close_mode_modal() -> void:
	if hero_select_modal != null:
		hero_select_modal.visible = false
	NetworkManager.stop_discovery_listener()
	if not NetworkManager.is_lan_active() and GameManager.run_state == "playing":
		get_tree().paused = false


func _process(delta: float) -> void:
	_hero_anim_accum += delta
	var frame_col: int = int(_hero_anim_accum * 4.5) % 4
	if hero_select_modal != null and hero_select_modal.visible and not _hero_preview_atlases.is_empty():
		for atlas: AtlasTexture in _hero_preview_atlases:
			atlas.region = Rect2(float(frame_col) * 64.0, 0.0, 64.0, 64.0)
	if _hero_portrait_atlas != null and hero_context_view != null and hero_context_view.visible:
		_hero_portrait_atlas.region = Rect2(float(frame_col) * 64.0, 0.0, 64.0, 64.0)

	_context_refresh_accum += delta
	if _context_refresh_accum >= 0.16:
		_context_refresh_accum = 0.0
		if _selected_building != null or not _selected_units.is_empty():
			_refresh_dynamic_context_data()

	_perf_accum += delta
	if _perf_accum >= 0.25:
		_perf_accum = 0.0
		_refresh_perf_badge()
		if graphics_modal != null and graphics_modal.visible:
			_refresh_graphics_telemetry_only()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return

	var focus_ctrl: Control = get_viewport().gui_get_focus_owner()
	if focus_ctrl is LineEdit:
		if kev.keycode == KEY_ESCAPE:
			focus_ctrl.release_focus()
		return

	if hero_select_modal != null and hero_select_modal.visible:
		if kev.keycode == KEY_ESCAPE and GameManager.hero_selected:
			_close_mode_modal()
			get_viewport().set_input_as_handled()
			return
		if _active_modal_tab == "solo":
			var keys: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4]
			for i: int in range(mini(keys.size(), HeroClassCatalog.CLASS_ORDER.size())):
				if kev.keycode == keys[i]:
					_select_hero_card(HeroClassCatalog.CLASS_ORDER[i])
					return
			if kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER or kev.keycode == KEY_SPACE:
				_confirm_hero_selection()
				return
		return

	if graphics_modal != null and graphics_modal.visible:
		if kev.keycode == KEY_ESCAPE or kev.keycode == KEY_O:
			_close_graphics_modal()
			get_viewport().set_input_as_handled()
		return

	if kev.keycode == KEY_O:
		_toggle_graphics_modal()
		get_viewport().set_input_as_handled()
		return

	if kev.keycode == KEY_L:
		_open_mode_modal("lan")
		get_viewport().set_input_as_handled()
		return

	if DEV_PREVIEW_ENABLED and kev.keycode == KEY_F1 and dev_preview_panel != null:
		dev_preview_panel.visible = not dev_preview_panel.visible
		return

	if summary_modal != null and summary_modal.visible:
		if kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER or kev.keycode == KEY_R:
			GameManager.reset_run(true)
		return

	if relic_modal != null and relic_modal.visible and not _pending_relic_choices.is_empty():
		if kev.keycode == KEY_1 and _pending_relic_choices.size() >= 1:
			_pick_relic(_pending_relic_choices[0])
		elif kev.keycode == KEY_2 and _pending_relic_choices.size() >= 2:
			_pick_relic(_pending_relic_choices[1])
		elif kev.keycode == KEY_3 and _pending_relic_choices.size() >= 3:
			_pick_relic(_pending_relic_choices[2])


func _get_building_icon(bid: String) -> Texture2D:
	if _icon_cache.has(bid):
		return _icon_cache[bid] as Texture2D
	var spec: Dictionary = BuildPlot.get_spec_for(bid)
	var ipath: String = str(spec.get("icon", ""))
	if ipath != "" and ResourceLoader.exists(ipath):
		var tex: Texture2D = load(ipath) as Texture2D
		_icon_cache[bid] = tex
		return tex
	return null


func _set_sidebar_tab(tab_id: String) -> void:
	_active_tab = tab_id
	if build_cards_grid != null:
		build_cards_grid.visible = (tab_id == "bangun")
	if troops_tab_grid != null:
		troops_tab_grid.visible = (tab_id == "pasukan")
	if hero_tab_box != null:
		hero_tab_box.visible = (tab_id == "hero")
	if build_preview_box != null:
		build_preview_box.visible = (tab_id == "bangun")

	var tabs: Dictionary = {"bangun": tab_build_btn, "pasukan": tab_troops_btn, "hero": tab_hero_btn}
	for k: Variant in tabs.keys():
		var btn: Button = tabs[k] as Button
		if btn != null:
			btn.add_theme_color_override(
				"font_color",
				Color(1.0, 0.88, 0.42) if str(k) == tab_id else Color(0.76, 0.80, 0.86)
			)
	_rebuild_sidebar_contents()


func _refresh_preview_box(bid: String) -> void:
	_preview_building_id = bid
	var spec: Dictionary = BuildPlot.get_spec_for(bid)
	var costs: Dictionary = BuildPlot.get_level1_costs(bid)
	var g: int = int(costs.get("gold", 0))
	var w: int = int(costs.get("wood", 0))
	var s: int = int(costs.get("stone", 0))
	var can_aff: bool = GameManager.can_afford_all(g, w, s, 0)

	var bm: BuildManager = get_tree().get_first_node_in_group("build_manager") as BuildManager
	var tech: Dictionary = bm.get_tech_status(bid) if bm != null else {"unlocked": true, "reason": ""}
	var tech_ok: bool = bool(tech.get("unlocked", true))

	if preview_thumb_rect != null:
		preview_thumb_rect.texture = _get_building_icon(bid)
		preview_thumb_rect.modulate = Color.WHITE if tech_ok else Color(0.55, 0.56, 0.60, 0.90)
	if preview_title_label != null:
		preview_title_label.text = str(spec.get("title", bid.capitalize()))
	if preview_cost_label != null:
		if not tech_ok:
			preview_cost_label.text = "[TERKUNCI] " + str(tech.get("reason", "Syarat belum terpenuhi"))
			preview_cost_label.add_theme_color_override("font_color", Color(1.0, 0.48, 0.42))
		else:
			preview_cost_label.text = BuildPlot.format_costs(costs)
			preview_cost_label.add_theme_color_override(
				"font_color",
				Color(0.55, 0.96, 0.58) if can_aff else Color(0.98, 0.44, 0.42)
			)
	if preview_desc_label != null:
		preview_desc_label.text = str(spec.get("desc", ""))

	if preview_btn_row != null:
		for ch: Node in preview_btn_row.get_children():
			ch.queue_free()
		if GameManager.build_mode_active:
			var rot_btn := Button.new()
			rot_btn.text = "[R] Putar"
			rot_btn.focus_mode = Control.FOCUS_NONE
			rot_btn.add_theme_font_size_override("font_size", 9)
			rot_btn.pressed.connect(func() -> void:
				var bman: BuildManager = get_tree().get_first_node_in_group("build_manager") as BuildManager
				if bman != null:
					bman.rotate_ghost()
			)
			preview_btn_row.add_child(rot_btn)

			var esc_btn := Button.new()
			esc_btn.text = "[Esc] Batal"
			esc_btn.focus_mode = Control.FOCUS_NONE
			esc_btn.add_theme_font_size_override("font_size", 9)
			esc_btn.pressed.connect(func() -> void:
				var bman: BuildManager = get_tree().get_first_node_in_group("build_manager") as BuildManager
				if bman != null:
					bman.set_build_mode(false)
			)
			preview_btn_row.add_child(esc_btn)
		else:
			var place_btn := Button.new()
			place_btn.text = "Taruh di Map [B]" if tech_ok else "Terkunci"
			place_btn.disabled = not tech_ok
			place_btn.focus_mode = Control.FOCUS_NONE
			place_btn.add_theme_font_size_override("font_size", 9)
			var pick_bid: String = bid
			place_btn.pressed.connect(func() -> void:
				var bman: BuildManager = get_tree().get_first_node_in_group("build_manager") as BuildManager
				if bman != null:
					bman.select_building(pick_bid)
					bman.set_build_mode(true)
			)
			preview_btn_row.add_child(place_btn)


func _rebuild_sidebar_contents() -> void:
	match _active_tab:
		"bangun":
			_populate_build_cards_grid()
			_refresh_preview_box(_preview_building_id)
		"pasukan":
			_populate_troops_tab_grid()
		"hero":
			_populate_hero_tab_box()


func _populate_build_cards_grid() -> void:
	if build_cards_grid == null:
		return
	for ch: Node in build_cards_grid.get_children():
		ch.queue_free()

	var bm: BuildManager = get_tree().get_first_node_in_group("build_manager") as BuildManager
	var cur_bid: String = bm.selected_building_id if bm != null else _preview_building_id

	for i: int in range(BuildManager.BUILDABLE_ORDER.size()):
		var bid: String = BuildManager.BUILDABLE_ORDER[i]
		var spec: Dictionary = BuildPlot.get_spec_for(bid)
		var costs: Dictionary = BuildPlot.get_level1_costs(bid)
		var g: int = int(costs.get("gold", 0))
		var w: int = int(costs.get("wood", 0))
		var s: int = int(costs.get("stone", 0))
		var ok: bool = GameManager.can_afford_all(g, w, s, 0)
		var tech: Dictionary = bm.get_tech_status(bid) if bm != null else {"unlocked": true, "missing": [], "reason": ""}
		var tech_ok: bool = bool(tech.get("unlocked", true))
		var is_sel: bool = ((bid == cur_bid and GameManager.build_mode_active) or (bid == _preview_building_id)) and tech_ok

		var card := Button.new()
		card.custom_minimum_size = Vector2(118, 76)
		card.focus_mode = Control.FOCUS_NONE
		var tip_lock: String = ("\n[TERKUNCI] " + str(tech.get("reason", ""))) if not tech_ok else ""
		card.tooltip_text = "%s\n%s\nCost: %s%s" % [str(spec.get("title", bid)), str(spec.get("desc", "")), BuildPlot.format_costs(costs), tip_lock]
		var st := StyleBoxFlat.new()
		if not tech_ok:
			st.bg_color = Color(0.11, 0.08, 0.09, 0.88)
			st.border_color = Color(0.56, 0.28, 0.28, 0.88)
		else:
			st.bg_color = Color(0.15, 0.13, 0.08, 0.96) if is_sel else Color(0.08, 0.10, 0.14, 0.92)
			st.border_color = Color(1.0, 0.85, 0.34, 0.96) if is_sel else Color(0.38, 0.36, 0.32, 0.85)
		st.set_border_width_all(2 if is_sel else 1)
		st.set_corner_radius_all(4)
		st.set_content_margin_all(4)
		card.add_theme_stylebox_override("normal", st)

		var box := VBoxContainer.new()
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 2)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(box)

		var ico := TextureRect.new()
		ico.custom_minimum_size = Vector2(36, 36)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ico.texture = _get_building_icon(bid)
		ico.modulate = Color.WHITE if tech_ok else Color(0.50, 0.52, 0.56, 0.85)
		box.add_child(ico)

		var hk_lbl: String = "" if i >= 12 else ("=" if i == 11 else ("-" if i == 10 else ("0" if i == 9 else str(i + 1))))
		var title_lbl := Label.new()
		var short_nm: String = str(BUILD_SHORT_NAMES.get(bid, bid))
		if not tech_ok:
			title_lbl.text = short_nm
			title_lbl.add_theme_color_override("font_color", Color(0.76, 0.68, 0.68))
		else:
			title_lbl.text = ("%s [%s]" % [short_nm, hk_lbl]) if hk_lbl != "" else short_nm
			title_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.50) if is_sel else Color(0.92, 0.94, 0.98))
		title_lbl.add_theme_font_size_override("font_size", 10)
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(title_lbl)

		var cost_lbl := Label.new()
		if not tech_ok:
			var miss_arr: Array = tech.get("missing", []) as Array
			var first_req: String = str(miss_arr[0]) if not miss_arr.is_empty() else "town_hall"
			var req_short: String = str(BUILD_SHORT_NAMES.get(first_req, first_req.capitalize()))
			if miss_arr.size() > 1:
				req_short += "+%d" % (miss_arr.size() - 1)
			cost_lbl.text = "Butuh %s" % req_short
			cost_lbl.add_theme_color_override("font_color", Color(1.0, 0.52, 0.44))
		else:
			cost_lbl.text = _compact_cost(g, w, s, 0)
			cost_lbl.add_theme_color_override("font_color", Color(0.62, 0.94, 0.60) if ok else Color(0.96, 0.46, 0.44))
		cost_lbl.add_theme_font_size_override("font_size", 9)
		cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(cost_lbl)

		var pick_bid: String = bid
		card.mouse_entered.connect(func() -> void: _refresh_preview_box(pick_bid))
		card.pressed.connect(func() -> void:
			_refresh_preview_box(pick_bid)
			var bman: BuildManager = get_tree().get_first_node_in_group("build_manager") as BuildManager
			if bman != null:
				var cur_tech: Dictionary = bman.get_tech_status(pick_bid)
				if not bool(cur_tech.get("unlocked", true)):
					EventBus.status_banner_requested.emit(str(cur_tech.get("reason", "Locked!")), Color(1.0, 0.44, 0.36))
					return
				bman.select_building(pick_bid)
				if not bman.is_build_mode:
					bman.set_build_mode(true)
			_populate_build_cards_grid()
		)
		build_cards_grid.add_child(card)


func _add_side_cmd_btn(grid: GridContainer, title: String, subline: String, tip: String, col: Color, cb: Callable, disabled: bool = false) -> void:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(118, 52)
	btn.focus_mode = Control.FOCUS_NONE
	btn.disabled = disabled
	btn.tooltip_text = tip
	btn.text = title if subline.is_empty() else "%s\n%s" % [title, subline]
	btn.add_theme_font_size_override("font_size", 10)
	btn.add_theme_color_override("font_color", Color(0.50, 0.52, 0.56) if disabled else col)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.09, 0.10, 0.15, 0.94)
	st.border_color = Color(0.45, 0.42, 0.36, 0.88)
	st.set_border_width_all(1)
	st.set_corner_radius_all(4)
	btn.add_theme_stylebox_override("normal", st)
	btn.pressed.connect(cb)
	grid.add_child(btn)


func _populate_troops_tab_grid() -> void:
	if troops_tab_grid == null:
		return
	for ch: Node in troops_tab_grid.get_children():
		ch.queue_free()

	if not _selected_units.is_empty():
		var has_worker: bool = false
		var has_archer: bool = false
		for u: Node3D in _selected_units:
			if u is VillagerHarvester:
				has_worker = true
			elif u is AllyGuard and (u as AllyGuard).unit_role == "archer":
				has_archer = true
		_add_side_cmd_btn(troops_tab_grid, "[X] Atk-Move", "Serang Area", "Attack-Move toward ground click", Color(1.0, 0.62, 0.42), func() -> void: _dispatch_rts("attack_move"))
		_add_side_cmd_btn(troops_tab_grid, "[H] Hold", "Jaga Posisi", "Hold current position", Color(0.95, 0.86, 0.50), func() -> void: _dispatch_rts("hold"))
		_add_side_cmd_btn(troops_tab_grid, "[G] Follow", "Ikuti Hero", "Follow Hero", Color(0.58, 0.92, 0.98), func() -> void: _dispatch_rts("follow"))
		_add_side_cmd_btn(troops_tab_grid, "[C] Stop", "Berhenti", "Clear orders", Color(0.86, 0.88, 0.92), func() -> void: _dispatch_rts("stop"))
		if has_archer:
			_add_side_cmd_btn(troops_tab_grid, "Naik Tower", "Garrison", "Garrison Archers onto Watchtower balcony", Color(0.56, 0.96, 0.64), func() -> void: _dispatch_rts("garrison_nearest"))
		if has_worker:
			_add_side_cmd_btn(troops_tab_grid, "Tebang Kayu", "Hutan", "Chop nearest tree", Color(0.90, 0.68, 0.36), func() -> void: _dispatch_rts("auto_wood"))
			_add_side_cmd_btn(troops_tab_grid, "Tambang Batu", "Batu", "Mine nearest stone", Color(0.74, 0.85, 0.96), func() -> void: _dispatch_rts("auto_stone"))
			_add_side_cmd_btn(troops_tab_grid, "Tambang Emas", "Gold Vein", "Mine nearest Gold Vein", Color(1.0, 0.86, 0.34), func() -> void: _dispatch_rts("auto_gold"))
			_add_side_cmd_btn(troops_tab_grid, "Mancing Pier", "+Food", "Fish at built Fishing Pier", Color(0.45, 0.92, 0.96), func() -> void: _dispatch_rts("auto_fish"))
			_add_side_cmd_btn(troops_tab_grid, "Perbaiki", "Bangunan Rusak", "Repair damaged structure using proportional Wood", Color(0.55, 0.94, 0.72), func() -> void: _dispatch_rts("auto_repair"))
			_add_side_cmd_btn(troops_tab_grid, "Auto-Repair", "Aktif" if GameManager.worker_auto_repair else "Mati", "Toggle automatic daytime Worker auto-repair", Color(0.72, 0.96, 0.66) if GameManager.worker_auto_repair else Color(0.74, 0.76, 0.80), func() -> void:
				GameManager.worker_auto_repair = not GameManager.worker_auto_repair
				_populate_troops_tab_grid()
			)
		_add_side_cmd_btn(troops_tab_grid, "[Esc] Hero", "Batal Pilih", "Return to Hero view", Color(0.84, 0.88, 0.94), func() -> void:
			var rts: RTSCommandManager = get_tree().get_first_node_in_group("rts_commands") as RTSCommandManager
			if rts != null: rts.clear_selection()
		)
	elif _selected_building != null and is_instance_valid(_selected_building):
		var bp: BuildPlot = _selected_building
		for uid_var: Variant in bp.get_trainable_units():
			var uid: String = str(uid_var)
			var uspec: Dictionary = BuildPlot.UNIT_TRAIN_SPECS.get(uid, {}) as Dictionary
			var uname: String = str(uspec.get("name", uid.capitalize()))
			var ug: int = int(uspec.get("gold", 0))
			var uw: int = int(uspec.get("wood", 0))
			var uf: int = int(uspec.get("food", 0))
			var upop: int = int(uspec.get("pop", 1))
			var ok_u: bool = GameManager.can_afford_all(ug, uw, 0, uf) and GameManager.has_supply_for(upop) and bp.train_queue.size() < 5
			var train_id: String = uid
			var ref_bp: BuildPlot = bp
			_add_side_cmd_btn(
				troops_tab_grid,
				"Latih %s" % uname,
				_compact_cost(ug, uw, 0, uf),
				str(uspec.get("desc", "")),
				Color(0.65, 0.96, 0.68) if ok_u else Color(0.92, 0.50, 0.46),
				func() -> void:
					if is_instance_valid(ref_bp):
						if NetworkManager.net_mode == "lan_guest" and ref_bp.net_id > 0:
							NetworkManager.send_command({"t": "queue_unit", "b_id": ref_bp.net_id, "unit_id": train_id})
						else:
							ref_bp.queue_unit(train_id)
							_refresh_building_context_view(ref_bp)
							_populate_troops_tab_grid(),
				bp.is_constructing
			)
		if bp.level < bp.max_level and not bp.is_constructing:
			var ncost: Dictionary = bp.get_next_costs()
			_add_side_cmd_btn(
				troops_tab_grid,
				"Upgrade Lv%d" % (bp.level + 1),
				_compact_cost(int(ncost.get("gold", 0)), int(ncost.get("wood", 0)), int(ncost.get("stone", 0)), 0),
				"Upgrade structure",
				Color(1.0, 0.88, 0.42),
				func() -> void: _dispatch_rts("upgrade")
			)
		if bp.current_hp < bp.max_hp - 1.0:
			var rem_w: int = bp.get_remaining_repair_wood_cost()
			_add_side_cmd_btn(troops_tab_grid, "Repair", "%dw (Kayu)" % rem_w, "Repair building using Wood proportional to missing HP", Color(0.55, 0.92, 1.0), func() -> void: _dispatch_rts("repair"))
		if bp.building_id == "watchtower" and not bp.garrisoned_archers.is_empty():
			_add_side_cmd_btn(troops_tab_grid, "[G] Turun", "%d Archers" % bp.garrisoned_archers.size(), "Eject Archers", Color(0.62, 0.94, 1.0), func() -> void: _dispatch_rts("eject"))
		if not (bp.building_id == "town_hall" and get_tree().get_nodes_in_group("town_halls").size() <= 1):
			_add_side_cmd_btn(troops_tab_grid, "Hancurkan", "60% Refund", "Demolish structure", Color(0.98, 0.48, 0.44), func() -> void: _dispatch_rts("demolish"))
		_add_side_cmd_btn(troops_tab_grid, "[Esc] Kembali", "Hero Mode", "Clear selection", Color(0.84, 0.88, 0.94), func() -> void:
			var rts: RTSCommandManager = get_tree().get_first_node_in_group("rts_commands") as RTSCommandManager
			if rts != null: rts.clear_selection()
		)
	else:
		_add_side_cmd_btn(troops_tab_grid, "[F2] Pasukan", "Pilih Semua", "Select all Swordsmen & Archers", Color(0.62, 0.88, 1.0), func() -> void:
			var rts: RTSCommandManager = get_tree().get_first_node_in_group("rts_commands") as RTSCommandManager
			if rts != null: rts.select_all_combat_troops()
		)
		_add_side_cmd_btn(troops_tab_grid, "[F3] Worker", "Worker Idle", "Select next idle Worker", Color(0.92, 0.80, 0.46), func() -> void:
			var rts: RTSCommandManager = get_tree().get_first_node_in_group("rts_commands") as RTSCommandManager
			if rts != null: rts.select_next_idle_worker()
		)
		_add_side_cmd_btn(troops_tab_grid, "[B] Bangun", "Menu Bangun", "Open Building Cards", Color(1.0, 0.88, 0.45), func() -> void:
			_set_sidebar_tab("bangun")
		)


func _populate_hero_tab_box() -> void:
	if hero_tab_box == null:
		return
	for ch: Node in hero_tab_box.get_children():
		ch.queue_free()

	var hotkeys: Array[String] = ["Q", "E", "R"]
	for i: int in range(mini(3, _current_hero_skills.size())):
		var sk: Dictionary = _current_hero_skills[i] as Dictionary
		var row_btn := Button.new()
		row_btn.custom_minimum_size = Vector2(238, 62)
		row_btn.focus_mode = Control.FOCUS_NONE
		var hk: String = str(sk.get("hotkey", hotkeys[i]))
		row_btn.text = "[%s] %s\n%s" % [hk, str(sk.get("name", "")), str(sk.get("desc", ""))]
		row_btn.add_theme_font_size_override("font_size", 10)
		row_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var slot_idx: int = i
		row_btn.pressed.connect(func() -> void: _dev_trigger_skill(slot_idx))
		hero_tab_box.add_child(row_btn)

	var atk_btn := Button.new()
	atk_btn.text = "[J] Basic Attack"
	atk_btn.focus_mode = Control.FOCUS_NONE
	atk_btn.add_theme_font_size_override("font_size", 11)
	atk_btn.pressed.connect(_dev_trigger_attack)
	hero_tab_box.add_child(atk_btn)


func _on_fishing_state_changed(active: bool, phase: String, data: Dictionary) -> void:
	if fishing_status_panel != null:
		fishing_status_panel.visible = active
	if fishing_meter_panel != null:
		fishing_meter_panel.visible = (active and phase == "reeling")
	if not active:
		return

	if fishing_status_label != null:
		match phase:
			"waiting":
				fishing_status_label.text = "Menunggu umpan... jangan ditarik dulu!"
				fishing_status_label.add_theme_color_override("font_color", Color(0.84, 0.92, 1.0))
			"bite":
				fishing_status_label.text = "SEKARANG! Klik [LMB / F / Space]!"
				fishing_status_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.28))
			"reeling":
				fishing_status_label.text = "Tahan [LMB / Space] — Jaga di Zona Hijau!"
				fishing_status_label.add_theme_color_override("font_color", Color(0.45, 0.98, 0.62))
			"caught":
				fishing_status_label.text = "Dapat %s!" % str(data.get("item_name", "Ikan"))
				fishing_status_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.34))
			"missed":
				fishing_status_label.text = str(data.get("reason", "Ikan terlepas..."))
				fishing_status_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.40))

	if phase == "reeling":
		if fishing_item_hint != null:
			fishing_item_hint.text = str(data.get("item_name", "Ikan"))
		var track_h: float = fishing_track.size.y if (fishing_track != null and fishing_track.size.y > 40.0) else 310.0
		var b_size: float = clampf(float(data.get("bar_size", 0.32)), 0.15, 0.6)
		var b_pos: float = clampf(float(data.get("bar_pos", 0.5)), 0.0, 1.0)
		var f_pos: float = clampf(float(data.get("fish_pos", 0.5)), 0.0, 1.0)
		var in_z: bool = bool(data.get("in_zone", true))
		var prog: float = clampf(float(data.get("catch_progress", 0.34)), 0.0, 1.0)

		if fishing_green_zone != null:
			var zh: float = b_size * track_h
			var z_top: float = clampf((1.0 - (b_pos + b_size * 0.5)) * track_h, 2.0, maxf(2.0, track_h - zh - 2.0))
			fishing_green_zone.position = Vector2(3.0, z_top)
			fishing_green_zone.size = Vector2(30.0, zh)
			fishing_green_zone.color = Color(0.24, 0.94, 0.52, 0.88) if in_z else Color(0.24, 0.62, 0.48, 0.58)
		if fishing_fish_marker != null:
			var fy: float = clampf((1.0 - f_pos) * track_h - 8.0, 2.0, maxf(2.0, track_h - 18.0))
			fishing_fish_marker.position = Vector2(5.0, fy)
		if fishing_catch_bar != null:
			fishing_catch_bar.value = prog * 100.0


func _on_time_of_day_updated(normalized: float, phase: String, day_number: int) -> void:
	if phase_label != null:
		var phase_title: String = phase.to_upper()
		if not GameManager.has_town_hall and day_number <= 1:
			phase_title = "NOMAD"
		phase_label.text = "DAY %d · %s" % [day_number, phase_title]
		phase_label.add_theme_color_override(
			"font_color",
			Color(1.0, 0.44, 0.38) if phase == "night" else Color(0.96, 0.90, 0.72)
		)
	if time_bar != null:
		time_bar.value = clampf(normalized * 100.0, 0.0, 100.0)
		var bar_fill: StyleBoxFlat = time_bar.get_theme_stylebox("fill") as StyleBoxFlat
		if bar_fill != null:
			bar_fill.bg_color = Color(0.45, 0.42, 0.95) if phase == "night" else Color(0.95, 0.68, 0.24)
	if wave_preview_label != null:
		if GameManager.is_pvp_mode():
			wave_preview_label.text = "PvP Skirmish · Biru vs Merah"
			wave_preview_label.add_theme_color_override("font_color", Color(0.58, 0.88, 1.0))
		elif not GameManager.has_town_hall:
			wave_preview_label.text = "Build Keep First"
			wave_preview_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.36))
		elif phase == "night":
			wave_preview_label.text = "RAIDING NOW!"
			wave_preview_label.add_theme_color_override("font_color", Color(1.0, 0.36, 0.36))
		else:
			var preview: String = WaveSpawner.get_wave_preview_text(day_number)
			wave_preview_label.text = "Next: %s" % preview
			wave_preview_label.add_theme_color_override("font_color", Color(0.98, 0.74, 0.46))


func _on_gold_changed(new_gold: int) -> void:
	if gold_label != null:
		gold_label.text = "%d Gold" % new_gold


func _on_resources_changed(new_gold: int, new_wood: int, new_stone: int) -> void:
	if gold_label != null:
		gold_label.text = "%d Gold" % new_gold
	if wood_label != null:
		wood_label.text = "%d Wood" % new_wood
	if stone_label != null:
		stone_label.text = "%d Stone" % new_stone


func _on_economy_updated(
	new_gold: int,
	new_wood: int,
	new_stone: int,
	new_food: int,
	supply_used: int,
	supply_max: int
) -> void:
	_on_resources_changed(new_gold, new_wood, new_stone)
	if food_label != null:
		food_label.text = "%d Food" % new_food
	if supply_label != null:
		supply_label.text = "Pop %d/%d" % [supply_used, supply_max]
		var capped: bool = supply_used >= supply_max
		supply_label.add_theme_color_override(
			"font_color",
			Color(1.0, 0.44, 0.40) if capped else Color(0.96, 0.92, 0.78)
		)
	if _active_tab == "bangun":
		_populate_build_cards_grid()
		_refresh_preview_box(_preview_building_id)
	elif _active_tab == "pasukan":
		_populate_troops_tab_grid()


func _on_town_hall_status_changed(has_keep: bool, current_hp: float, max_hp: float, level: int) -> void:
	_refresh_keep_top_status(has_keep, current_hp, max_hp, level)
	if _active_tab == "pasukan":
		_populate_troops_tab_grid()


func _refresh_keep_top_status(has_keep: bool, current_hp: float, max_hp: float, level: int) -> void:
	if keep_mini_label != null:
		keep_mini_label.text = "Keep Lv%d" % level if has_keep else ("KEEP HANCUR!" if GameManager.keep_rebuild_emergency else "Nomad Mode")
	if keep_status_label == null:
		return
	if not has_keep:
		if GameManager.keep_rebuild_emergency:
			keep_status_label.text = "KEEP HANCUR · Bangun Ulang [1]!"
			keep_status_label.add_theme_color_override("font_color", Color(1.0, 0.34, 0.26))
		else:
			keep_status_label.text = "No Keep (Build [1])"
			keep_status_label.add_theme_color_override("font_color", Color(1.0, 0.80, 0.34))
	else:
		keep_status_label.text = "Keep Lv%d · %d/%d" % [level, int(ceil(current_hp)), int(round(max_hp))]
		var ratio: float = current_hp / maxf(1.0, max_hp)
		var col: Color = Color(0.55, 0.94, 0.56) if ratio > 0.6 else (Color(1.0, 0.78, 0.32) if ratio > 0.3 else Color(1.0, 0.35, 0.35))
		keep_status_label.add_theme_color_override("font_color", col)


func _on_portal_charged(charges: int, required: int) -> void:
	if runes_label != null:
		if GameManager.is_pvp_mode():
			var fmt_s: String = str(GameManager.match_config.get("format", "1v1")).to_upper()
			runes_label.text = fmt_s
		else:
			runes_label.text = "%d/%d Runes" % [charges, required]
	if rune_bar != null:
		rune_bar.max_value = float(required)
		rune_bar.value = float(charges)


func _on_enemies_count_changed(count: int) -> void:
	if enemies_label != null:
		enemies_label.text = "%d Foes" % count
		enemies_label.add_theme_color_override(
			"font_color",
			Color(1.0, 0.42, 0.40) if count > 0 else Color(0.68, 0.86, 0.72)
		)


func _on_hero_hp_changed(current_hp: float, max_hp: float) -> void:
	if hp_bar != null:
		hp_bar.max_value = maxf(1.0, max_hp)
		hp_bar.value = clampf(current_hp, 0.0, max_hp)
	if hp_label != null:
		hp_label.text = "%d/%d" % [int(ceil(current_hp)), int(round(max_hp))]


func _on_hero_stats_changed(stats: Resource) -> void:
	if stats == null:
		return
	var cdef: Dictionary = HeroClassCatalog.get_class_def(GameManager.selected_hero_class)
	var cid: String = str(cdef.get("id", "knight"))
	if cid != _current_hero_class:
		_refresh_hero_portrait(cid)
	var class_lbl: String = "%s" % str(cdef.get("second_class", "Knight")).to_upper()
	if class_header_label != null:
		class_header_label.text = class_lbl
		class_header_label.add_theme_color_override("font_color", cdef.get("accent_color", Color(0.45, 0.78, 1.0)) as Color)

	var max_hp: float = float(stats.get("max_health"))
	var dmg: float = float(stats.get("attack_damage"))
	var aspd: float = float(stats.get("attack_speed"))
	var spd: float = float(stats.get("move_speed"))
	var arm: float = float(stats.get("armor"))
	var crit: int = int(round(float(stats.get("crit_chance")) * 100.0))
	var crit_dmg: float = float(stats.get("crit_damage"))
	var ls: int = int(round(float(stats.get("lifesteal")) * 100.0))

	if hero_compact_stat_label != null:
		hero_compact_stat_label.text = "ATK %d · ARM %d" % [int(round(dmg)), int(round(arm))]
	if hero_stats_summary != null:
		hero_stats_summary.text = "HP %d · ASPD %.2f/s · SPD %.1f · CRIT %d%% (x%.2f) · LS %d%%" % [
			int(round(max_hp)),
			aspd,
			spd,
			crit,
			crit_dmg,
			ls,
		]
	if hp_bar != null:
		hp_bar.max_value = maxf(1.0, max_hp)


func _refresh_hero_portrait(class_id: String) -> void:
	_current_hero_class = class_id
	var cdef: Dictionary = HeroClassCatalog.get_class_def(class_id)
	var sheet_path: String = str(cdef.get("sprite_path", ""))
	if hero_portrait_rect != null and ResourceLoader.exists(sheet_path):
		var atlas := AtlasTexture.new()
		atlas.atlas = load(sheet_path) as Texture2D
		atlas.region = Rect2(0.0, 0.0, 64.0, 64.0)
		_hero_portrait_atlas = atlas
		hero_portrait_rect.texture = atlas


func _on_hero_skills_configured(class_id: String, skills: Array) -> void:
	_current_hero_skills = skills.duplicate(true)
	_refresh_hero_portrait(class_id)
	var icon_rects: Array[TextureRect] = [skill_1_icon, skill_2_icon, skill_3_icon]
	var hotkeys: Array[String] = ["Q", "E", "R"]
	for i: int in range(3):
		if i >= skills.size():
			break
		var sk: Dictionary = skills[i] as Dictionary
		var tex_rect: TextureRect = icon_rects[i]
		if tex_rect == null:
			continue
		var ipath: String = str(sk.get("icon", ""))
		if ResourceLoader.exists(ipath):
			tex_rect.texture = load(ipath) as Texture2D
		var slot_ctrl: Control = tex_rect.get_parent() as Control
		if slot_ctrl != null:
			slot_ctrl.tooltip_text = "[%s] %s\n%s" % [str(sk.get("hotkey", hotkeys[i])), str(sk.get("name", "")), str(sk.get("desc", ""))]
	_sync_dev_preview_state(class_id, skills)
	if _active_tab == "hero":
		_populate_hero_tab_box()


func _on_hero_skill_cooldown(slot_id: String, remaining: float, _max_cd: float) -> void:
	if slot_id == "dash" and dash_cd_label != null:
		dash_cd_label.text = "SPC" if remaining <= 0.05 else "%.1f" % remaining
		dash_cd_label.add_theme_color_override(
			"font_color",
			Color(0.88, 0.94, 1.0) if remaining <= 0.05 else Color(0.62, 0.65, 0.72)
		)
	elif slot_id == "skill_1" and skill_1_cd_label != null:
		skill_1_cd_label.text = "Q" if remaining <= 0.05 else "%.1f" % remaining
		skill_1_cd_label.add_theme_color_override(
			"font_color",
			Color(1.0, 0.88, 0.45) if remaining <= 0.05 else Color(0.62, 0.65, 0.72)
		)
	elif slot_id == "skill_2" and skill_2_cd_label != null:
		skill_2_cd_label.text = "E" if remaining <= 0.05 else "%.1f" % remaining
		skill_2_cd_label.add_theme_color_override(
			"font_color",
			Color(0.55, 0.88, 1.0) if remaining <= 0.05 else Color(0.62, 0.65, 0.72)
		)
	elif slot_id == "skill_3" and skill_3_cd_label != null:
		skill_3_cd_label.text = "R" if remaining <= 0.05 else "%.1f" % remaining
		skill_3_cd_label.add_theme_color_override(
			"font_color",
			Color(0.98, 0.74, 0.34) if remaining <= 0.05 else Color(0.62, 0.65, 0.72)
		)


func _on_build_btn_pressed() -> void:
	var bm: BuildManager = get_tree().get_first_node_in_group("build_manager") as BuildManager
	if bm != null:
		bm.toggle_build_mode()


func _on_next_phase_pressed() -> void:
	var ds: Node = get_tree().get_first_node_in_group("day_night_system")
	if ds != null and ds.has_method("skip_to_next_phase"):
		ds.call("skip_to_next_phase")


func _on_build_mode_changed(active: bool, selected_id: String = "") -> void:
	if build_btn != null:
		build_btn.text = "Tutup [B]" if active else "Bangun [B]"
	if active:
		if selected_id != "":
			_preview_building_id = selected_id
		_set_sidebar_tab("bangun")
	else:
		_refresh_preview_box(_preview_building_id)
		_populate_build_cards_grid()


func _on_selection_changed(selected_units: Array, selected_building: Node3D) -> void:
	_selected_units.clear()
	for u: Variant in selected_units:
		if u is Node3D and is_instance_valid(u):
			_selected_units.append(u as Node3D)
	_selected_building = selected_building as BuildPlot if (selected_building is BuildPlot and is_instance_valid(selected_building)) else null
	if not _selected_units.is_empty() or _selected_building != null:
		_set_sidebar_tab("pasukan")
	elif not GameManager.build_mode_active:
		_set_sidebar_tab("bangun")
	_refresh_context_dock()


func _on_command_mode_changed(mode: String) -> void:
	_current_command_mode = mode
	if command_mode_banner != null:
		command_mode_banner.visible = (mode == "attack_move")


func _refresh_context_dock() -> void:
	var has_units: bool = not _selected_units.is_empty()
	var has_bldg: bool = _selected_building != null and is_instance_valid(_selected_building)
	if hero_context_view != null:
		hero_context_view.visible = (not has_units and not has_bldg)
	if building_context_view != null:
		building_context_view.visible = has_bldg and not has_units
	if units_context_view != null:
		units_context_view.visible = has_units
	_refresh_dynamic_context_data()


func _refresh_dynamic_context_data() -> void:
	var valid_units: Array[Node3D] = []
	for u: Node3D in _selected_units:
		if is_instance_valid(u):
			valid_units.append(u)
	_selected_units = valid_units

	if not _selected_units.is_empty():
		_refresh_units_context_view()
		return

	if _selected_building != null and is_instance_valid(_selected_building):
		_refresh_building_context_view(_selected_building)


func _refresh_building_context_view(bp: BuildPlot) -> void:
	var spec: Dictionary = BuildPlot.get_spec_for(bp.building_id)
	var bname: String = str(spec.get("title", bp.building_id.capitalize()))
	if bldg_preview_thumb != null:
		bldg_preview_thumb.texture = _get_building_icon(bp.building_id)
	if bldg_title_label != null:
		if bp.is_constructing:
			bldg_title_label.text = "%s (Building %d%%)" % [bname, int(round(bp.construction_progress * 100.0))]
		else:
			bldg_title_label.text = "%s · Lv %d/%d" % [bname, bp.level, bp.max_level]
	if bldg_hp_bar != null:
		bldg_hp_bar.max_value = maxf(1.0, bp.max_hp)
		bldg_hp_bar.value = clampf(bp.current_hp, 0.0, bp.max_hp)
	if bldg_hp_label != null:
		bldg_hp_label.text = "%d/%d" % [int(ceil(bp.current_hp)), int(round(bp.max_hp))]
	if bldg_desc_label != null:
		bldg_desc_label.text = str(spec.get("desc", ""))

	var trainable: Array = bp.get_trainable_units()
	var show_train: bool = bp.is_constructing or not trainable.is_empty() or not bp.train_queue.is_empty()
	if bldg_train_box != null:
		bldg_train_box.visible = show_train
	if show_train:
		if bp.is_constructing:
			var rem_s: float = maxf(0.0, (1.0 - bp.construction_progress) * bp.construction_duration)
			if bldg_train_header != null:
				bldg_train_header.text = "Timed Hero Construction — Selesai dalam %.1fs" % rem_s
			if bldg_train_active_label != null:
				bldg_train_active_label.text = "%d%%" % int(round(bp.construction_progress * 100.0))
			if bldg_train_progress != null:
				bldg_train_progress.value = clampf(bp.construction_progress * 100.0, 0.0, 100.0)
			if bldg_queue_row != null:
				for ch: Node in bldg_queue_row.get_children():
					ch.queue_free()
		else:
			if bldg_train_header != null:
				bldg_train_header.text = "Antrean Latih (%d/5) · Klik Kanan Tanah: Set Rally Point" % bp.train_queue.size()
			if bp.train_queue.is_empty():
				if bldg_train_active_label != null:
					bldg_train_active_label.text = "Idle"
				if bldg_train_progress != null:
					bldg_train_progress.value = 0.0
			else:
				var top_q: Dictionary = bp.train_queue[0]
				var qname: String = str(top_q.get("name", "Unit"))
				var qtot: float = maxf(0.1, float(top_q.get("total", 5.0)))
				var qrem: float = float(top_q.get("remaining", qtot))
				var pct: float = clampf((1.0 - qrem / qtot) * 100.0, 0.0, 100.0)
				if bldg_train_active_label != null:
					bldg_train_active_label.text = "%s %.1fs" % [qname, maxf(0.0, qrem)]
				if bldg_train_progress != null:
					bldg_train_progress.value = pct
			if bldg_queue_row != null:
				for ch: Node in bldg_queue_row.get_children():
					ch.queue_free()
				for qi: int in range(bp.train_queue.size()):
					var qd: Dictionary = bp.train_queue[qi]
					var qbtn := Button.new()
					qbtn.text = "[%d] %s ✕" % [qi + 1, str(qd.get("name", "Unit"))]
					qbtn.tooltip_text = "Klik untuk batal (100% refund)"
					qbtn.focus_mode = Control.FOCUS_NONE
					qbtn.add_theme_font_size_override("font_size", 10)
					var cancel_idx: int = qi
					var ref_bp: BuildPlot = bp
					qbtn.pressed.connect(func() -> void:
						if is_instance_valid(ref_bp):
							if NetworkManager.net_mode == "lan_guest" and ref_bp.net_id > 0:
								NetworkManager.send_command({"t": "cancel_queue", "b_id": ref_bp.net_id, "idx": cancel_idx})
							else:
								ref_bp.cancel_queue_at(cancel_idx)
								_refresh_building_context_view(ref_bp)
					)
					bldg_queue_row.add_child(qbtn)

	var is_tower: bool = bp.building_id == "watchtower" and not bp.is_constructing
	if bldg_garrison_box != null:
		bldg_garrison_box.visible = is_tower
	if is_tower:
		var cap: int = bp.get_garrison_capacity()
		var cnt: int = bp.garrisoned_archers.size()
		if bldg_garrison_header != null:
			bldg_garrison_header.text = "Balkon Watchtower: %d / %d Archers (+35%% Range = %.1fm · Salvo x%d)" % [
				cnt, cap, bp.get_watchtower_effective_range(), cnt + 1
			]
		if bldg_garrison_row != null:
			for ch: Node in bldg_garrison_row.get_children():
				ch.queue_free()
			for i: int in range(cap):
				var chip := Button.new()
				chip.focus_mode = Control.FOCUS_NONE
				chip.add_theme_font_size_override("font_size", 10)
				if i < cnt and is_instance_valid(bp.garrisoned_archers[i]):
					var ar: AllyGuard = bp.garrisoned_archers[i]
					chip.text = "Archer %d (%d/%d)" % [i + 1, int(ceil(ar.current_hp)), int(round(ar.max_hp))]
					chip.add_theme_color_override("font_color", Color(0.55, 0.96, 0.65))
					var ref_tower: BuildPlot = bp
					chip.pressed.connect(func() -> void:
						if is_instance_valid(ref_tower):
							ref_tower.eject_all_archers()
							_refresh_building_context_view(ref_tower)
					)
				else:
					chip.text = "[Slot Kosong]"
					chip.disabled = true
				bldg_garrison_row.add_child(chip)


func _refresh_units_context_view() -> void:
	var n_all: int = _selected_units.size()
	var n_worker: int = 0
	var n_sword: int = 0
	var n_archer: int = 0
	for u: Node3D in _selected_units:
		if u is VillagerHarvester:
			n_worker += 1
		elif u is AllyGuard:
			if (u as AllyGuard).unit_role == "swordsman":
				n_sword += 1
			else:
				n_archer += 1

	if unit_filter_row != null:
		for ch: Node in unit_filter_row.get_children():
			ch.queue_free()
		var filters: Array[Dictionary] = [
			{"id": "all", "label": "Semua (%d)" % n_all, "count": n_all},
			{"id": "worker", "label": "Worker (%d)" % n_worker, "count": n_worker},
			{"id": "swordsman", "label": "Sword (%d)" % n_sword, "count": n_sword},
			{"id": "archer", "label": "Archer (%d)" % n_archer, "count": n_archer},
		]
		for fdict: Dictionary in filters:
			if int(fdict["count"]) <= 0:
				continue
			var btn := Button.new()
			btn.text = str(fdict["label"])
			btn.focus_mode = Control.FOCUS_NONE
			btn.add_theme_font_size_override("font_size", 10)
			var fid: String = str(fdict["id"])
			btn.pressed.connect(func() -> void:
				var rts: RTSCommandManager = get_tree().get_first_node_in_group("rts_commands") as RTSCommandManager
				if rts != null: rts.select_by_filter(fid)
			)
			unit_filter_row.add_child(btn)

	if unit_cards_grid != null:
		for ch: Node in unit_cards_grid.get_children():
			ch.queue_free()
		var show_count: int = mini(_selected_units.size(), 10)
		for i: int in range(show_count):
			var u: Node3D = _selected_units[i]
			var card := Button.new()
			card.custom_minimum_size = Vector2(88, 44)
			card.focus_mode = Control.FOCUS_NONE
			card.add_theme_font_size_override("font_size", 9)
			var title: String = "Unit"
			var sub: String = ""
			var cur_hp: float = 100.0
			var m_hp: float = 100.0
			var col: Color = Color(0.88, 0.92, 0.96)
			if u is VillagerHarvester:
				var w: VillagerHarvester = u as VillagerHarvester
				title = "Worker"
				sub = _worker_state_tag(w)
				cur_hp = w.current_hp
				m_hp = w.max_hp
				col = Color(0.95, 0.82, 0.45)
			elif u is AllyGuard:
				var ag: AllyGuard = u as AllyGuard
				title = "Sword" if ag.unit_role == "swordsman" else "Archer"
				sub = _guard_state_tag(ag)
				cur_hp = ag.current_hp
				m_hp = ag.max_hp
				col = Color(0.55, 0.84, 1.0) if ag.unit_role == "swordsman" else Color(0.56, 0.94, 0.62)
			card.text = "%s (%s)\n%d/%d" % [title, sub, int(ceil(cur_hp)), int(round(m_hp))]
			card.add_theme_color_override("font_color", col)
			var ref_u: Node3D = u
			card.pressed.connect(func() -> void:
				var rts: RTSCommandManager = get_tree().get_first_node_in_group("rts_commands") as RTSCommandManager
				if rts != null and is_instance_valid(ref_u):
					rts.select_unit_list([ref_u])
			)
			unit_cards_grid.add_child(card)


func _worker_state_tag(w: VillagerHarvester) -> String:
	match w._state:
		VillagerHarvester.State.FISHING: return "Fish"
		VillagerHarvester.State.REPAIR: return "Fix"
		VillagerHarvester.State.HARVESTING, VillagerHarvester.State.TO_FIELD, VillagerHarvester.State.RETURN_HOME:
			return w.role.capitalize()
		VillagerHarvester.State.MOVE: return "Move"
		_: return "Idle"


func _guard_state_tag(ag: AllyGuard) -> String:
	match ag._state:
		AllyGuard.State.HOLD: return "Hold"
		AllyGuard.State.FOLLOW_HERO: return "Follow"
		AllyGuard.State.ATTACK_MOVE: return "A-Move"
		AllyGuard.State.ATTACK_TARGET: return "Fight"
		AllyGuard.State.TO_GARRISON, AllyGuard.State.GARRISONED: return "Tower"
		AllyGuard.State.MOVE: return "Move"
		_: return "Guard"


func _dispatch_rts(action_id: String) -> void:
	var rts: RTSCommandManager = get_tree().get_first_node_in_group("rts_commands") as RTSCommandManager
	if rts != null:
		rts.issue_command_card_action(action_id)
		_refresh_dynamic_context_data()
		_rebuild_sidebar_contents()


func _compact_cost(g: int, w: int, s: int, f: int) -> String:
	var parts: Array[String] = []
	if w > 0: parts.append("%dw" % w)
	if s > 0: parts.append("%ds" % s)
	if g > 0: parts.append("%dg" % g)
	if f > 0: parts.append("%df" % f)
	return " ".join(parts) if not parts.is_empty() else "Free"


func _populate_hero_select_cards() -> void:
	if hero_cards_row == null:
		return
	for ch: Node in hero_cards_row.get_children():
		ch.queue_free()
	_hero_card_panels.clear()
	_hero_preview_atlases.clear()

	for idx: int in range(HeroClassCatalog.CLASS_ORDER.size()):
		var cid: String = HeroClassCatalog.CLASS_ORDER[idx]
		var cdef: Dictionary = HeroClassCatalog.get_class_def(cid)
		var accent: Color = cdef.get("accent_color", Color.GOLD) as Color
		var sdict: Dictionary = cdef.get("stats", {}) as Dictionary
		var skills: Array = cdef.get("skills", []) as Array

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(212, 386)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.08, 0.09, 0.14, 0.95)
		style.border_color = Color(0.32, 0.35, 0.44)
		style.set_border_width_all(2)
		style.set_corner_radius_all(6)
		style.set_content_margin_all(0)
		card.add_theme_stylebox_override("panel", style)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 6)
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(vbox)

		var top_bar := ColorRect.new()
		top_bar.custom_minimum_size = Vector2(0, 10)
		top_bar.color = accent
		top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(top_bar)

		var body_margin := MarginContainer.new()
		body_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body_margin.add_theme_constant_override("margin_left", 10)
		body_margin.add_theme_constant_override("margin_right", 10)
		body_margin.add_theme_constant_override("margin_top", 2)
		body_margin.add_theme_constant_override("margin_bottom", 4)
		body_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(body_margin)

		var inner := VBoxContainer.new()
		inner.add_theme_constant_override("separation", 5)
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body_margin.add_child(inner)

		var head_row := HBoxContainer.new()
		head_row.alignment = BoxContainer.ALIGNMENT_CENTER
		head_row.add_theme_constant_override("separation", 6)
		head_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var emblem := TextureRect.new()
		emblem.custom_minimum_size = Vector2(24, 24)
		emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		emblem.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var emb_path: String = str(cdef.get("emblem_path", ""))
		if ResourceLoader.exists(emb_path):
			emblem.texture = load(emb_path) as Texture2D
		head_row.add_child(emblem)

		var name_lbl := Label.new()
		name_lbl.text = "[%d] %s" % [idx + 1, str(cdef.get("second_class", cid)).to_upper()]
		name_lbl.add_theme_color_override("font_color", accent)
		name_lbl.add_theme_font_size_override("font_size", 15)
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head_row.add_child(name_lbl)
		inner.add_child(head_row)

		var sub_lbl := Label.new()
		sub_lbl.text = "%s · %s" % [str(cdef.get("first_class", "")), str(cdef.get("role", ""))]
		sub_lbl.add_theme_color_override("font_color", Color(0.80, 0.84, 0.90))
		sub_lbl.add_theme_font_size_override("font_size", 10)
		sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(sub_lbl)

		var sprite_bg := PanelContainer.new()
		sprite_bg.custom_minimum_size = Vector2(0, 96)
		sprite_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bg_st := StyleBoxFlat.new()
		bg_st.bg_color = Color(0.05, 0.06, 0.10, 0.90)
		bg_st.set_corner_radius_all(4)
		sprite_bg.add_theme_stylebox_override("panel", bg_st)
		var spr_rect := TextureRect.new()
		spr_rect.custom_minimum_size = Vector2(96, 96)
		spr_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		spr_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sheet_path: String = str(cdef.get("sprite_path", ""))
		if ResourceLoader.exists(sheet_path):
			var atlas := AtlasTexture.new()
			atlas.atlas = load(sheet_path) as Texture2D
			atlas.region = Rect2(0.0, 0.0, 64.0, 64.0)
			spr_rect.texture = atlas
			_hero_preview_atlases.append(atlas)
		sprite_bg.add_child(spr_rect)
		inner.add_child(sprite_bg)

		var stats_lbl := Label.new()
		stats_lbl.text = "HP %d · DMG %d · ASPD %.2f\nSPD %.1f · ARM %d · CRIT %d%%" % [
			int(sdict.get("max_health", 100)),
			int(sdict.get("attack_damage", 20)),
			float(sdict.get("attack_speed", 1.2)),
			float(sdict.get("move_speed", 6.5)),
			int(sdict.get("armor", 5)),
			int(round(float(sdict.get("crit_chance", 0.15)) * 100.0)),
		]
		stats_lbl.add_theme_color_override("font_color", Color(0.92, 0.94, 0.98))
		stats_lbl.add_theme_font_size_override("font_size", 10)
		stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stats_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(stats_lbl)

		var sep := HSeparator.new()
		sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(sep)

		for sk_raw: Variant in skills:
			var sk: Dictionary = sk_raw as Dictionary
			var sk_row := HBoxContainer.new()
			sk_row.add_theme_constant_override("separation", 6)
			sk_row.mouse_filter = Control.MOUSE_FILTER_IGNORE

			var sk_ico := TextureRect.new()
			sk_ico.custom_minimum_size = Vector2(24, 24)
			sk_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			sk_ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sk_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var ipath: String = str(sk.get("icon", ""))
			if ResourceLoader.exists(ipath):
				sk_ico.texture = load(ipath) as Texture2D
			sk_row.add_child(sk_ico)

			var sk_txt := Label.new()
			sk_txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sk_txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sk_txt.add_theme_font_size_override("font_size", 10)
			sk_txt.add_theme_color_override("font_color", Color(0.92, 0.92, 0.96))
			sk_txt.text = "[%s] %s\n%s" % [str(sk.get("hotkey", "")), str(sk.get("name", "")), str(sk.get("desc", ""))]
			sk_txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sk_row.add_child(sk_txt)
			inner.add_child(sk_row)

		var bot_bar := ColorRect.new()
		bot_bar.custom_minimum_size = Vector2(0, 6)
		bot_bar.color = accent
		bot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(bot_bar)

		var pick_cid: String = cid
		card.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton:
				var mb: InputEventMouseButton = ev as InputEventMouseButton
				if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
					_select_hero_card(pick_cid)
					if mb.double_click:
						_confirm_hero_selection()
		)

		hero_cards_row.add_child(card)
		_hero_card_panels[cid] = card


func _select_hero_card(class_id: String) -> void:
	GameManager.select_hero_class(class_id)
	var hero: HeroController = get_tree().get_first_node_in_group("hero") as HeroController
	if hero != null:
		hero.apply_hero_class(class_id)
	_highlight_hero_card(class_id)


func _highlight_hero_card(class_id: String) -> void:
	var resolved_def: Dictionary = HeroClassCatalog.get_class_def(class_id)
	var cid: String = str(resolved_def.get("id", "knight"))
	for k: Variant in _hero_card_panels.keys():
		var card: PanelContainer = _hero_card_panels[k] as PanelContainer
		if card == null:
			continue
		var st: StyleBoxFlat = card.get_theme_stylebox("panel") as StyleBoxFlat
		if st == null:
			continue
		var cdef: Dictionary = HeroClassCatalog.get_class_def(str(k))
		var accent: Color = cdef.get("accent_color", Color.GOLD) as Color
		if str(k) == cid:
			st.border_color = accent
			st.bg_color = Color(0.11, 0.13, 0.21, 0.98)
			st.set_border_width_all(3)
		else:
			st.border_color = Color(0.32, 0.35, 0.44)
			st.bg_color = Color(0.08, 0.09, 0.14, 0.92)
			st.set_border_width_all(2)
	if start_hero_btn != null:
		start_hero_btn.text = "Start as %s [Enter]" % str(resolved_def.get("second_class", "Knight"))


func _confirm_hero_selection() -> void:
	GameManager.select_hero_class(GameManager.selected_hero_class)
	_close_mode_modal()
	var cdef: Dictionary = HeroClassCatalog.get_class_def(GameManager.selected_hero_class)
	EventBus.status_banner_requested.emit(
		"%s Ready — Nomad Start! Build a Town Hall Keep [B] [1]!" % str(cdef.get("display_name", "Knight")),
		cdef.get("accent_color", Color.GOLD) as Color
	)


func _on_interact_prompt_updated(
	target_visible: bool,
	title: String,
	desc: String,
	cost: int,
	_level: int,
	_max_level: int,
	hold_ratio: float,
	can_afford: bool,
	world_pos: Vector3,
	cost_text: String = ""
) -> void:
	if build_tooltip == null:
		return
	build_tooltip.visible = target_visible
	if not target_visible:
		return

	tooltip_title.text = title
	tooltip_desc.text = desc
	if tooltip_action_label != null:
		if not cost_text.is_empty():
			tooltip_action_label.text = cost_text if ("[" in cost_text or "Building" in cost_text or "MAX" in cost_text or "Locked" in cost_text) else "Hold [F] · %s" % cost_text
		elif cost > 0:
			tooltip_action_label.text = "Hold [F] · %d G" % cost
		else:
			tooltip_action_label.text = "Hold [F] to Activate"
		tooltip_action_label.add_theme_color_override(
			"font_color",
			Color(1.0, 0.86, 0.36) if can_afford else Color(0.95, 0.36, 0.36)
		)
	if tooltip_progress != null:
		tooltip_progress.visible = hold_ratio > 0.01
		tooltip_progress.value = clampf(hold_ratio * 100.0, 0.0, 100.0)

	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		var screen_pt: Vector2 = cam.unproject_position(world_pos)
		var vp: Vector2 = get_viewport().get_visible_rect().size
		var card_w: float = 255.0
		var card_h: float = 122.0
		var px: float = clampf(screen_pt.x + 26.0, 16.0, maxf(16.0, vp.x - 294.0 - card_w))
		var py: float = clampf(screen_pt.y - card_h * 0.55, 52.0, maxf(52.0, vp.y - card_h - 140.0))
		build_tooltip.position = Vector2(px, py)


func _on_relic_acquired(_relic_id: String, _stack: int) -> void:
	_refresh_relic_strip()


func _refresh_relic_strip() -> void:
	if relic_strip == null:
		return
	for ch: Node in relic_strip.get_children():
		ch.queue_free()
	var rs: RelicSystem = get_tree().get_first_node_in_group("relic_system") as RelicSystem
	if rs == null:
		return

	for key: Variant in GameManager.relic_stacks.keys():
		var rid: String = str(key)
		var count: int = int(GameManager.relic_stacks.get(key, 0))
		if count <= 0:
			continue
		var rd: RelicData = rs.get_relic_data(rid)
		if rd == null:
			continue

		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(40, 40)
		slot.tooltip_text = "%s (x%d)\n%s" % [rd.display_name, count, rd.description]
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.06, 0.07, 0.11, 0.85)
		st.border_color = rd.accent_color
		st.set_border_width_all(1)
		st.set_corner_radius_all(4)
		st.set_content_margin_all(4)
		slot.add_theme_stylebox_override("panel", st)

		var tex_rect := TextureRect.new()
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.custom_minimum_size = Vector2(28, 28)
		tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if ResourceLoader.exists(rd.icon_path):
			tex_rect.texture = load(rd.icon_path) as Texture2D
		slot.add_child(tex_rect)

		var stack_lbl := Label.new()
		stack_lbl.text = "%dx" % count
		stack_lbl.add_theme_font_size_override("font_size", 10)
		stack_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		stack_lbl.add_theme_constant_override("outline_size", 3)
		stack_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		stack_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		slot.add_child(stack_lbl)

		relic_strip.add_child(slot)


func _on_relic_choice_requested(options: Array) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if relic_modal == null or relic_cards_row == null or options.is_empty():
		return
	_pending_relic_choices = options.duplicate()
	for ch: Node in relic_cards_row.get_children():
		ch.queue_free()

	for i: int in range(options.size()):
		var rd: RelicData = options[i] as RelicData
		if rd == null:
			continue
		var card := Button.new()
		card.custom_minimum_size = Vector2(185, 165)
		var card_box := VBoxContainer.new()
		card_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		card_box.add_theme_constant_override("separation", 6)
		card_box.alignment = BoxContainer.ALIGNMENT_CENTER
		card_box.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(48, 48)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if ResourceLoader.exists(rd.icon_path):
			icon.texture = load(rd.icon_path) as Texture2D
		card_box.add_child(icon)

		var name_lbl := Label.new()
		name_lbl.text = "[%d] %s" % [i + 1, rd.display_name]
		name_lbl.add_theme_color_override("font_color", rd.accent_color)
		name_lbl.add_theme_font_size_override("font_size", 13)
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_box.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = rd.description
		desc_lbl.add_theme_font_size_override("font_size", 11)
		desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_box.add_child(desc_lbl)

		card.add_child(card_box)
		card.pressed.connect(func() -> void: _pick_relic(rd))
		relic_cards_row.add_child(card)

	relic_modal.visible = true
	get_tree().paused = true


func _pick_relic(rd: RelicData) -> void:
	if rd == null:
		return
	var rs: RelicSystem = get_tree().get_first_node_in_group("relic_system") as RelicSystem
	if rs != null:
		rs.grant_relic(rd.id)
	_pending_relic_choices.clear()
	if relic_modal != null:
		relic_modal.visible = false
	if GameManager.run_state == "playing":
		get_tree().paused = false


func _on_run_ended(victory: bool, summary: Dictionary) -> void:
	if summary_modal == null:
		return
	if relic_modal != null:
		relic_modal.visible = false
	if summary_title != null:
		if GameManager.is_pvp_mode():
			var w_team: int = int(summary.get("pvp_winner_team", GameManager.pvp_winner_team))
			var w_name: String = GameManager.get_team_name(w_team if w_team >= 0 else 0)
			summary_title.text = "%s MENANG — %s!" % [w_name, "VICTORY" if victory else "DEFEAT"]
			summary_title.add_theme_color_override(
				"font_color",
				GameManager.get_team_color(w_team if w_team >= 0 else 0)
			)
		else:
			summary_title.text = "REALM ESCAPED — VICTORY!" if victory else "YOUR SETTLEMENT FELL — DEFEAT"
			summary_title.add_theme_color_override(
				"font_color",
				Color(0.45, 0.92, 1.0) if victory else Color(0.96, 0.34, 0.36)
			)
	if summary_reason != null:
		summary_reason.text = str(summary.get("reason", ""))
	if summary_stats != null:
		summary_stats.text = (
			"Days Survived: %d\n"
			+ "Enemies Slain: %d\n"
			+ "Structures Built: %d\n"
			+ "Relics Collected: %d\n"
			+ "Total Gold Earned: %dg\n"
			+ "Resources: %d Wood · %d Stone · %d Food\n"
			+ "Runes Charged: %d/%d"
		) % [
			int(summary.get("days_survived", 1)),
			int(summary.get("kills_total", 0)),
			int(summary.get("buildings_built", 0)),
			int(summary.get("relics_collected", 0)),
			int(summary.get("total_gold_earned", 0)),
			int(summary.get("total_wood_gathered", 0)),
			int(summary.get("total_stone_gathered", 0)),
			int(summary.get("total_food_gathered", 0)),
			int(summary.get("rune_charges", 0)),
			int(summary.get("required_runes", 5)),
		]
	summary_modal.visible = true


func _on_banner_requested(message: String, color: Color) -> void:
	if banner_label == null:
		return
	banner_label.text = message
	banner_label.add_theme_color_override("font_color", color)
	if _banner_tween != null:
		_banner_tween.kill()
	banner_label.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.tween_property(banner_label, "modulate:a", 1.0, 0.22)
	_banner_tween.tween_interval(2.0)
	_banner_tween.tween_property(banner_label, "modulate:a", 0.0, 0.55)


func _setup_dev_preview_panel() -> void:
	if dev_preview_toggle == null or dev_preview_panel == null:
		return
	if not DEV_PREVIEW_ENABLED:
		dev_preview_toggle.visible = false
		dev_preview_panel.visible = false
		return

	dev_preview_toggle.visible = true
	dev_preview_toggle.pressed.connect(func() -> void:
		dev_preview_panel.visible = not dev_preview_panel.visible
	)

	if dev_class_row != null:
		for ch: Node in dev_class_row.get_children():
			ch.queue_free()
		_dev_class_buttons.clear()
		var short_titles: Dictionary = {
			"knight": "Knight",
			"wizard": "Wizard",
			"assassin": "Assassin",
			"hunter": "Hunter",
		}
		for cid: String in HeroClassCatalog.CLASS_ORDER:
			var cbtn := Button.new()
			cbtn.text = str(short_titles.get(cid, cid.capitalize()))
			cbtn.focus_mode = Control.FOCUS_NONE
			cbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cbtn.add_theme_font_size_override("font_size", 11)
			var pick_id: String = cid
			cbtn.pressed.connect(func() -> void:
				GameManager.select_hero_class(pick_id)
				var h: HeroController = get_tree().get_first_node_in_group("hero") as HeroController
				if h != null:
					h.apply_hero_class(pick_id)
			)
			dev_class_row.add_child(cbtn)
			_dev_class_buttons[cid] = cbtn

	if dev_skill_row != null:
		for ch: Node in dev_skill_row.get_children():
			ch.queue_free()
		_dev_skill_buttons.clear()
		var lmb_btn := Button.new()
		lmb_btn.text = "Atk [J]"
		lmb_btn.focus_mode = Control.FOCUS_NONE
		lmb_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lmb_btn.add_theme_font_size_override("font_size", 11)
		lmb_btn.tooltip_text = "Trigger Basic Attack toward nearest foe"
		lmb_btn.pressed.connect(_dev_trigger_attack)
		dev_skill_row.add_child(lmb_btn)

		var labels: Array[String] = ["S1 [Q]", "S2 [E]", "S3 [R]"]
		for idx: int in range(3):
			var sbtn := Button.new()
			sbtn.text = labels[idx]
			sbtn.focus_mode = Control.FOCUS_NONE
			sbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sbtn.add_theme_font_size_override("font_size", 11)
			var slot_i: int = idx
			sbtn.pressed.connect(func() -> void: _dev_trigger_skill(slot_i))
			dev_skill_row.add_child(sbtn)
			_dev_skill_buttons.append(sbtn)

	if dev_utility_row != null:
		for ch: Node in dev_utility_row.get_children():
			ch.queue_free()
		_dev_no_cd_btn_setup()
		var dummy_btn := Button.new()
		dummy_btn.text = "+Dummy"
		dummy_btn.focus_mode = Control.FOCUS_NONE
		dummy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dummy_btn.add_theme_font_size_override("font_size", 11)
		dummy_btn.pressed.connect(_dev_spawn_dummy)
		dev_utility_row.add_child(dummy_btn)

		var pack_btn := Button.new()
		pack_btn.text = "+4 Foes"
		pack_btn.focus_mode = Control.FOCUS_NONE
		pack_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pack_btn.add_theme_font_size_override("font_size", 11)
		pack_btn.pressed.connect(_dev_spawn_pack)
		dev_utility_row.add_child(pack_btn)

	if dev_utility_row_2 != null:
		for ch: Node in dev_utility_row_2.get_children():
			ch.queue_free()
		var res_btn := Button.new()
		res_btn.text = "+500 G/W/S/F"
		res_btn.focus_mode = Control.FOCUS_NONE
		res_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		res_btn.add_theme_font_size_override("font_size", 11)
		res_btn.pressed.connect(func() -> void:
			GameManager.add_gold(500, false)
			GameManager.add_wood(500)
			GameManager.add_stone(500)
			GameManager.add_food(500)
		)
		dev_utility_row_2.add_child(res_btn)

		var sel_btn := Button.new()
		sel_btn.text = "Hero Select"
		sel_btn.focus_mode = Control.FOCUS_NONE
		sel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sel_btn.add_theme_font_size_override("font_size", 11)
		sel_btn.pressed.connect(_open_hero_select)
		dev_utility_row_2.add_child(sel_btn)


func _dev_no_cd_btn_setup() -> void:
	_dev_no_cd_check = CheckButton.new()
	_dev_no_cd_check.text = "No CD"
	_dev_no_cd_check.focus_mode = Control.FOCUS_NONE
	_dev_no_cd_check.button_pressed = GameManager.dev_no_cooldown
	_dev_no_cd_check.add_theme_font_size_override("font_size", 11)
	_dev_no_cd_check.toggled.connect(func(enabled: bool) -> void:
		GameManager.dev_no_cooldown = enabled
		if enabled:
			var h: HeroController = get_tree().get_first_node_in_group("hero") as HeroController
			if h != null:
				h.reset_all_cooldowns()
	)
	dev_utility_row.add_child(_dev_no_cd_check)


func _sync_dev_preview_state(class_id: String, skills: Array) -> void:
	for k: Variant in _dev_class_buttons.keys():
		var cid: String = str(k)
		var btn: Button = _dev_class_buttons[k] as Button
		if btn == null:
			continue
		var cdef: Dictionary = HeroClassCatalog.get_class_def(cid)
		var accent: Color = cdef.get("accent_color", Color(0.85, 0.90, 0.96)) as Color
		btn.add_theme_color_override("font_color", accent if cid == class_id else Color(0.75, 0.78, 0.84))
	for i: int in range(mini(skills.size(), _dev_skill_buttons.size())):
		var sk: Dictionary = skills[i] as Dictionary
		var sbtn: Button = _dev_skill_buttons[i]
		if sbtn != null:
			sbtn.tooltip_text = "[%s] %s — %s" % [str(sk.get("hotkey", "")), str(sk.get("name", "")), str(sk.get("desc", ""))]


func _dev_trigger_attack() -> void:
	var h: HeroController = get_tree().get_first_node_in_group("hero") as HeroController
	if h == null:
		return
	if GameManager.run_state == "playing":
		get_tree().paused = false
	h.aim_toward_nearest_enemy_or_facing()
	h.trigger_basic_attack_preview()


func _dev_trigger_skill(slot_idx: int) -> void:
	var h: HeroController = get_tree().get_first_node_in_group("hero") as HeroController
	if h == null:
		return
	if GameManager.run_state == "playing":
		get_tree().paused = false
	h.aim_toward_nearest_enemy_or_facing()
	if GameManager.dev_no_cooldown:
		h.reset_all_cooldowns()
	h.cast_skill(slot_idx)


func _dev_spawn_dummy() -> void:
	var h: HeroController = get_tree().get_first_node_in_group("hero") as HeroController
	var ws: WaveSpawner = get_tree().get_first_node_in_group("wave_spawner") as WaveSpawner
	if h == null or ws == null:
		return
	var fwd: Vector3 = h._last_move_dir.normalized() if h._last_move_dir.length_squared() > 0.01 else Vector3(1.0, 0.0, 0.0)
	var pos: Vector3 = h.global_position + fwd * 3.6
	pos.y = 0.0
	var dummy: EnemyRaider = ws.spawn_enemy("brute", pos, false, 1.0)
	if dummy != null:
		dummy.max_hp = 850.0
		dummy._hp = 850.0
		dummy.move_speed = 0.0
		dummy.attack_damage = 0.0
		dummy.aggro_radius = 0.0


func _dev_spawn_pack() -> void:
	var h: HeroController = get_tree().get_first_node_in_group("hero") as HeroController
	var ws: WaveSpawner = get_tree().get_first_node_in_group("wave_spawner") as WaveSpawner
	if h == null or ws == null:
		return
	var fwd: Vector3 = h._last_move_dir.normalized() if h._last_move_dir.length_squared() > 0.01 else Vector3(1.0, 0.0, 0.0)
	var side: Vector3 = Vector3(-fwd.z, 0.0, fwd.x).normalized()
	var center: Vector3 = h.global_position + fwd * 4.2
	var offsets: Array[Vector3] = [
		-side * 1.4,
		side * 1.4,
		fwd * 1.1 - side * 0.7,
		fwd * 1.1 + side * 0.7,
	]
	var types: Array[String] = ["raider", "swarmer", "raider", "archer"]
	for i: int in range(4):
		var pos: Vector3 = center + offsets[i]
		pos.y = 0.0
		ws.spawn_enemy(types[i], pos, true, 1.0)


var _graphics_telemetry_lbl: Label = null


func _apply_mobile_safe_area() -> void:
	if root_control == null:
		return
	if not (OS.get_name() in ["Android", "iOS"]):
		return
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var win_sz: Vector2i = DisplayServer.window_get_size()
	if safe.size.x <= 0 or safe.size.y <= 0 or win_sz.x <= 0 or win_sz.y <= 0:
		return
	var vp_sz: Vector2 = root_control.get_viewport_rect().size
	if vp_sz.x <= 1.0 or vp_sz.y <= 1.0:
		vp_sz = Vector2(1280.0, 720.0)
	var sx: float = vp_sz.x / float(win_sz.x)
	var sy: float = vp_sz.y / float(win_sz.y)
	root_control.offset_left = float(safe.position.x) * sx
	root_control.offset_top = float(safe.position.y) * sy
	root_control.offset_right = -float(maxi(0, win_sz.x - safe.end.x)) * sx
	root_control.offset_bottom = -float(maxi(0, win_sz.y - safe.end.y)) * sy


func _toggle_graphics_modal() -> void:
	if graphics_modal == null:
		return
	if graphics_modal.visible:
		_close_graphics_modal()
	else:
		_open_graphics_modal()


func _open_graphics_modal() -> void:
	if graphics_modal == null:
		return
	_rebuild_graphics_modal()
	graphics_modal.visible = true
	if (summary_modal == null or not summary_modal.visible) and not NetworkManager.is_lan_active():
		get_tree().paused = true


func _close_graphics_modal() -> void:
	if graphics_modal == null:
		return
	graphics_modal.visible = false
	var any_other_modal: bool = (hero_select_modal != null and hero_select_modal.visible) or (relic_modal != null and relic_modal.visible) or (summary_modal != null and summary_modal.visible)
	if not any_other_modal and not NetworkManager.is_lan_active():
		get_tree().paused = false


func _refresh_team_mode_badge() -> void:
	var is_pvp: bool = GameManager.is_pvp_mode()
	var is_lan: bool = NetworkManager.is_lan_active()
	if next_phase_btn != null:
		next_phase_btn.visible = not is_lan
	if team_mode_badge != null and team_mode_label != null:
		team_mode_badge.visible = is_pvp or is_lan
		if team_mode_badge.visible:
			var tname: String = GameManager.get_team_name(GameManager.local_team_id)
			var tcol: Color = GameManager.get_team_color(GameManager.local_team_id)
			var role_tag: String = "VS AI (%s)" % str(GameManager.match_config.get("format", "1v1")).to_upper()
			if NetworkManager.net_mode == "lan_host":
				role_tag = "HOST LAN · KODE %s" % NetworkManager.room_code
			elif NetworkManager.net_mode == "lan_guest":
				role_tag = "GUEST LAN" + (" · KODE " + NetworkManager.room_code if NetworkManager.room_code != "" else "")
			team_mode_label.text = "%s · %s" % [tname, role_tag]
			team_mode_label.add_theme_color_override("font_color", tcol)
			var st := StyleBoxFlat.new()
			st.bg_color = Color(0.05, 0.06, 0.10, 0.92)
			st.border_color = tcol
			st.set_border_width_all(2)
			st.set_corner_radius_all(4)
			st.set_content_margin_all(4)
			team_mode_badge.add_theme_stylebox_override("panel", st)
	_refresh_perf_badge()
	_on_portal_charged(GameManager.rune_charges, GameManager.required_runes)
	_on_time_of_day_updated(0.38, GameManager.current_phase, GameManager.current_day)


func _refresh_perf_badge() -> void:
	if perf_badge == null or perf_badge_label == null:
		return
	perf_badge.visible = GraphicsManager.show_fps_overlay
	if not perf_badge.visible:
		return
	perf_badge.position.y = 80.0 if (team_mode_badge != null and team_mode_badge.visible) else 48.0
	var st: Dictionary = GraphicsManager.get_perf_stats()
	perf_badge_label.text = "%d FPS · %s · DC %d · 3D %d%%" % [
		int(st["fps"]),
		str(st["renderer"]),
		int(st["draw_calls"]),
		int(st["scale_pct"]),
	]


func _rebuild_graphics_modal() -> void:
	if graphics_vbox == null:
		return
	for ch: Node in graphics_vbox.get_children():
		ch.queue_free()
	_graphics_telemetry_lbl = null

	var cfg: Dictionary = GraphicsManager.get_current_config()
	var title := Label.new()
	title.text = "PENGATURAN GRAFIS & OPTIMASI HP [O]"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.44))
	graphics_vbox.add_child(title)

	var sub := Label.new()
	sub.text = "Deteksi OS/Perangkat: %s  |  UI, teks & ikon 3D tetap 100%% Native HD." % GraphicsManager.get_device_summary()
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", Color(0.76, 0.84, 0.92))
	graphics_vbox.add_child(sub)

	var auto_btn := Button.new()
	auto_btn.custom_minimum_size = Vector2(0, 32)
	auto_btn.focus_mode = Control.FOCUS_NONE
	var auto_on: bool = GraphicsManager.auto_graphics
	var auto_lbl: String = str((GraphicsManager.PRESETS.get(GraphicsManager.detected_os_preset, {}) as Dictionary).get("label", GraphicsManager.detected_os_preset))
	auto_btn.text = "Auto Sesuaikan OS HP: " + ("ON (Rekomendasi: %s)" % auto_lbl if auto_on else "OFF (Manual)")
	auto_btn.add_theme_font_size_override("font_size", 11)
	var ast := StyleBoxFlat.new()
	ast.bg_color = Color(0.08, 0.22, 0.14, 0.96) if auto_on else Color(0.08, 0.10, 0.14, 0.92)
	ast.border_color = Color(0.42, 0.94, 0.62, 0.98) if auto_on else Color(0.45, 0.50, 0.58, 0.85)
	ast.set_border_width_all(2 if auto_on else 1)
	ast.set_corner_radius_all(4)
	auto_btn.add_theme_stylebox_override("normal", ast)
	auto_btn.add_theme_color_override("font_color", Color(0.72, 1.0, 0.80) if auto_on else Color(0.84, 0.88, 0.92))
	auto_btn.pressed.connect(func() -> void: GraphicsManager.set_auto_graphics(not auto_on, true))
	graphics_vbox.add_child(auto_btn)

	var preset_row := GridContainer.new()
	preset_row.columns = 2
	preset_row.add_theme_constant_override("h_separation", 8)
	preset_row.add_theme_constant_override("v_separation", 6)
	graphics_vbox.add_child(preset_row)
	for pid: String in ["ultra_low", "low", "medium", "high"]:
		var pspec: Dictionary = GraphicsManager.PRESETS[pid] as Dictionary
		var pbtn := Button.new()
		pbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pbtn.custom_minimum_size = Vector2(0, 34)
		pbtn.focus_mode = Control.FOCUS_NONE
		pbtn.text = str(pspec.get("label", pid.capitalize()))
		pbtn.add_theme_font_size_override("font_size", 11)
		var is_cur: bool = (GraphicsManager.current_preset == pid)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.18, 0.14, 0.08, 0.96) if is_cur else Color(0.08, 0.10, 0.14, 0.92)
		st.border_color = Color(1.0, 0.84, 0.34, 0.98) if is_cur else Color(0.42, 0.42, 0.38, 0.85)
		st.set_border_width_all(2 if is_cur else 1)
		st.set_corner_radius_all(4)
		pbtn.add_theme_stylebox_override("normal", st)
		pbtn.add_theme_color_override("font_color", Color(1.0, 0.92, 0.52) if is_cur else Color(0.88, 0.90, 0.94))
		var pick_p: String = pid
		pbtn.pressed.connect(func() -> void: GraphicsManager.apply_preset(pick_p, true, false))
		preset_row.add_child(pbtn)

	var fps_row := HBoxContainer.new()
	fps_row.add_theme_constant_override("separation", 8)
	graphics_vbox.add_child(fps_row)
	var fps_lbl := Label.new()
	fps_lbl.text = "Target FPS:"
	fps_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fps_lbl.add_theme_font_size_override("font_size", 12)
	fps_row.add_child(fps_lbl)
	var cur_fps: int = int(cfg.get("target_fps", 60))
	for fps_opt: int in [30, 60]:
		var fbtn := Button.new()
		fbtn.custom_minimum_size = Vector2(92, 30)
		fbtn.focus_mode = Control.FOCUS_NONE
		fbtn.text = "%d FPS" % fps_opt
		fbtn.add_theme_font_size_override("font_size", 11)
		fbtn.add_theme_color_override("font_color", Color(1.0, 0.88, 0.40) if cur_fps == fps_opt else Color(0.82, 0.86, 0.92))
		var val_f: int = fps_opt
		fbtn.pressed.connect(func() -> void: GraphicsManager.set_target_fps(val_f))
		fps_row.add_child(fbtn)

	var scale_row := HBoxContainer.new()
	scale_row.add_theme_constant_override("separation", 8)
	graphics_vbox.add_child(scale_row)
	var sc_lbl := Label.new()
	sc_lbl.text = "Resolusi 3D:"
	sc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc_lbl.add_theme_font_size_override("font_size", 12)
	scale_row.add_child(sc_lbl)
	var cur_sc: float = float(cfg.get("scale", 1.0))
	for sc_def: Array in [[0.68, "68% Cepat"], [0.78, "78% Hemat"], [0.88, "88% HD"], [1.0, "100% Native"]]:
		var sv: float = float(sc_def[0])
		var sbtn := Button.new()
		sbtn.custom_minimum_size = Vector2(78, 30)
		sbtn.focus_mode = Control.FOCUS_NONE
		sbtn.text = str(sc_def[1])
		sbtn.add_theme_font_size_override("font_size", 11)
		sbtn.add_theme_color_override("font_color", Color(1.0, 0.88, 0.40) if absf(cur_sc - sv) < 0.04 else Color(0.82, 0.86, 0.92))
		var pick_sv: float = sv
		sbtn.pressed.connect(func() -> void: GraphicsManager.set_3d_scale(pick_sv))
		scale_row.add_child(sbtn)

	var tog_grid := GridContainer.new()
	tog_grid.columns = 2
	tog_grid.add_theme_constant_override("h_separation", 8)
	tog_grid.add_theme_constant_override("v_separation", 8)
	graphics_vbox.add_child(tog_grid)

	var dof_on: bool = bool(cfg.get("dof", false))
	var shad_on: bool = bool(cfg.get("shadows", true))
	var glow_on: bool = bool(cfg.get("glow", true))
	var fps_on: bool = GraphicsManager.show_fps_overlay

	_add_gfx_toggle(tog_grid, "Blur Jarak (DoF): " + ("ON" if dof_on else "OFF"), dof_on, func() -> void: GraphicsManager.set_dof(not dof_on))
	_add_gfx_toggle(tog_grid, "Bayangan Matahari: " + ("ON" if shad_on else "OFF"), shad_on, func() -> void: GraphicsManager.set_shadows(not shad_on))
	_add_gfx_toggle(tog_grid, "Glow & Cahaya: " + ("ON" if glow_on else "OFF"), glow_on, func() -> void: GraphicsManager.set_glow(not glow_on))
	_add_gfx_toggle(tog_grid, "Monitor FPS & DC: " + ("ON" if fps_on else "OFF"), fps_on, func() -> void: GraphicsManager.set_show_fps(not fps_on))

	var touch_hdr := Label.new()
	touch_hdr.text = "KONTROL SENTUH HP (MOBILE TOUCH)"
	touch_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	touch_hdr.add_theme_font_size_override("font_size", 13)
	touch_hdr.add_theme_color_override("font_color", Color(0.55, 0.90, 1.0))
	graphics_vbox.add_child(touch_hdr)

	var vis_row := HBoxContainer.new()
	vis_row.add_theme_constant_override("separation", 6)
	graphics_vbox.add_child(vis_row)
	var vis_lbl := Label.new()
	vis_lbl.text = "Tampilan Sentuh:"
	vis_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vis_lbl.add_theme_font_size_override("font_size", 12)
	vis_row.add_child(vis_lbl)
	for vdef: Array in [["auto", "Auto"], ["on", "Aktif"], ["off", "Sembunyi"]]:
		var vid: String = str(vdef[0])
		var vbtn := Button.new()
		vbtn.custom_minimum_size = Vector2(80, 30)
		vbtn.focus_mode = Control.FOCUS_NONE
		vbtn.text = str(vdef[1])
		vbtn.add_theme_font_size_override("font_size", 11)
		vbtn.add_theme_color_override("font_color", Color(1.0, 0.88, 0.40) if GraphicsManager.touch_visibility == vid else Color(0.82, 0.86, 0.92))
		vbtn.pressed.connect(func() -> void: GraphicsManager.set_touch_visibility(vid, true))
		vis_row.add_child(vbtn)

	var tm_row := HBoxContainer.new()
	tm_row.add_theme_constant_override("separation", 6)
	graphics_vbox.add_child(tm_row)
	var tm_lbl := Label.new()
	tm_lbl.text = "Mode Sentuh:"
	tm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tm_lbl.add_theme_font_size_override("font_size", 12)
	tm_row.add_child(tm_lbl)
	for mdef: Array in [["joystick", "Joystick Hero"], ["tapPintar", "Tap Pintar & Pan"]]:
		var mid: String = str(mdef[0])
		var mbtn := Button.new()
		mbtn.custom_minimum_size = Vector2(126, 30)
		mbtn.focus_mode = Control.FOCUS_NONE
		mbtn.text = str(mdef[1])
		mbtn.add_theme_font_size_override("font_size", 11)
		mbtn.add_theme_color_override("font_color", Color(0.45, 0.96, 0.72) if GraphicsManager.touch_mode == mid else Color(0.82, 0.86, 0.92))
		mbtn.pressed.connect(func() -> void: GraphicsManager.set_touch_mode(mid, true))
		tm_row.add_child(mbtn)

	var fs_row_btn := Button.new()
	fs_row_btn.custom_minimum_size = Vector2(0, 30)
	fs_row_btn.focus_mode = Control.FOCUS_NONE
	fs_row_btn.text = "Layar Penuh (Fullscreen / Landscape)"
	fs_row_btn.add_theme_font_size_override("font_size", 11)
	fs_row_btn.add_theme_color_override("font_color", Color(0.65, 0.90, 1.0))
	fs_row_btn.pressed.connect(func() -> void:
		if _touch_hud != null and _touch_hud.has_method("request_fullscreen_landscape"):
			_touch_hud.call("request_fullscreen_landscape")
	)
	graphics_vbox.add_child(fs_row_btn)

	_graphics_telemetry_lbl = Label.new()
	_graphics_telemetry_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_graphics_telemetry_lbl.add_theme_font_size_override("font_size", 11)
	_graphics_telemetry_lbl.add_theme_color_override("font_color", Color(0.58, 0.92, 0.84))
	graphics_vbox.add_child(_graphics_telemetry_lbl)
	_refresh_graphics_telemetry_only()

	var close_btn := Button.new()
	close_btn.custom_minimum_size = Vector2(200, 34)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.text = "Tutup [Esc]"
	close_btn.add_theme_font_size_override("font_size", 12)
	close_btn.pressed.connect(_close_graphics_modal)
	graphics_vbox.add_child(close_btn)


func _add_gfx_toggle(grid: GridContainer, label_txt: String, active: bool, cb: Callable) -> void:
	var btn := Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 32)
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = label_txt
	btn.add_theme_font_size_override("font_size", 11)
	btn.add_theme_color_override("font_color", Color(0.58, 0.96, 0.66) if active else Color(0.76, 0.78, 0.82))
	btn.pressed.connect(cb)
	grid.add_child(btn)


func _refresh_graphics_telemetry_only() -> void:
	if _graphics_telemetry_lbl == null or not is_instance_valid(_graphics_telemetry_lbl):
		return
	var st: Dictionary = GraphicsManager.get_perf_stats()
	var wb: Node = get_tree().get_first_node_in_group("world_builder")
	var f_info: Dictionary = wb.call("get_foliage_stats") as Dictionary if (wb != null and wb.has_method("get_foliage_stats")) else {}
	_graphics_telemetry_lbl.text = "Renderer: %s · Rumput: %d/%d (%d chunk) · Lampu: %d/%d · DC: %d · %d FPS" % [
		str(st["renderer"]),
		int(f_info.get("visible_cards", 0)),
		int(f_info.get("total_cards", 0)),
		int(f_info.get("chunks", 0)),
		int(st["active_lights"]),
		int(st["total_lights"]),
		int(st["draw_calls"]),
		int(st["fps"]),
	]


# --- 2-MODE SELECTION (SOLO / PVP SKIRMISH / MULTIPLAYER LAN) ---
func _setup_mode_tabs() -> void:
	if mode_tabs_row == null:
		return
	for ch: Node in mode_tabs_row.get_children():
		ch.queue_free()
	var defs: Array[Dictionary] = [
		{"id": "solo", "label": "1. Solo Survival"},
		{"id": "skirmish", "label": "2. PvP Skirmish (vs AI)"},
		{"id": "lan", "label": "3. Multiplayer LAN (Wi-Fi/Hotspot)"},
	]
	for d: Dictionary in defs:
		var tid: String = str(d["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(215, 34)
		btn.focus_mode = Control.FOCUS_NONE
		btn.text = str(d["label"])
		btn.add_theme_font_size_override("font_size", 12)
		var is_cur: bool = (_active_modal_tab == tid)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.18, 0.14, 0.08, 0.96) if is_cur else Color(0.08, 0.10, 0.14, 0.92)
		st.border_color = Color(1.0, 0.86, 0.36, 0.98) if is_cur else Color(0.38, 0.40, 0.46, 0.85)
		st.set_border_width_all(2 if is_cur else 1)
		st.set_corner_radius_all(4)
		btn.add_theme_stylebox_override("normal", st)
		btn.add_theme_color_override("font_color", Color(1.0, 0.92, 0.50) if is_cur else Color(0.84, 0.88, 0.94))
		var pick_t: String = tid
		btn.pressed.connect(func() -> void: _set_modal_tab(pick_t))
		mode_tabs_row.add_child(btn)

	if GameManager.hero_selected:
		var xbtn := Button.new()
		xbtn.custom_minimum_size = Vector2(88, 34)
		xbtn.focus_mode = Control.FOCUS_NONE
		xbtn.text = "Tutup [Esc]"
		xbtn.add_theme_font_size_override("font_size", 11)
		xbtn.pressed.connect(_close_mode_modal)
		mode_tabs_row.add_child(xbtn)


func _set_modal_tab(tab_id: String) -> void:
	_active_modal_tab = tab_id
	_setup_mode_tabs()
	if solo_mode_section != null:
		solo_mode_section.visible = (tab_id == "solo")
	if skirmish_mode_section != null:
		skirmish_mode_section.visible = (tab_id == "skirmish")
	if lan_lobby_section != null:
		lan_lobby_section.visible = (tab_id == "lan")

	if modal_title_label != null and modal_subtitle_label != null:
		match tab_id:
			"skirmish":
				modal_title_label.text = "PVP SKIRMISH — TIM BIRU vs TIM MERAH"
				modal_subtitle_label.text = "Bangun markas, latih pasukan, dan hancurkan Keep + Hero lawan!"
				_rebuild_skirmish_section()
			"lan":
				modal_title_label.text = "MULTIPLAYER LAN — WI-FI / HOTSPOT ROOM"
				modal_subtitle_label.text = "Bermain 1v1 atau 2v2 langsung di Wi-Fi / Hotspot tanpa server eksternal."
				NetworkManager.start_discovery_listener()
				_rebuild_lan_lobby_section()
			_:
				modal_title_label.text = "CHOOSE YOUR HERO CLASS"
				modal_subtitle_label.text = "Pick 1 of 4 classes — all 3 active skills unlocked ([Q] · [E] · [R])"


func _make_card_style(border_col: Color, bg_col: Color = Color(0.08, 0.09, 0.14, 0.94), border_w: int = 1) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = border_col
	st.set_border_width_all(border_w)
	st.set_corner_radius_all(5)
	st.set_content_margin_all(10)
	return st


func _make_choice_btn(label: String, selected: bool, accent: Color, min_sz: Vector2, cb: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = min_sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_stylebox_override(
		"normal",
		_make_card_style(accent if selected else Color(0.36, 0.38, 0.44), Color(0.14, 0.16, 0.24, 0.96) if selected else Color(0.07, 0.09, 0.13, 0.92), 2 if selected else 1)
	)
	b.add_theme_color_override("font_color", accent if selected else Color(0.84, 0.88, 0.94))
	b.pressed.connect(cb)
	return b


func _rebuild_skirmish_section() -> void:
	if skirmish_mode_section == null:
		return
	for ch: Node in skirmish_mode_section.get_children():
		ch.queue_free()

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(780, 0)
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.add_theme_stylebox_override("panel", _make_card_style(Color(0.55, 0.68, 0.88, 0.92)))
	skirmish_mode_section.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	# Row 1: Format + Team
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 18)
	vbox.add_child(row1)

	var fmt_box := VBoxContainer.new()
	fmt_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fmt_lbl := Label.new()
	fmt_lbl.text = "Format Pertandingan:"
	fmt_lbl.add_theme_font_size_override("font_size", 12)
	fmt_box.add_child(fmt_lbl)
	var fmt_btns := HBoxContainer.new()
	fmt_btns.add_theme_constant_override("separation", 8)
	for fopt: String in ["1v1", "2v2"]:
		var pf: String = fopt
		fmt_btns.add_child(_make_choice_btn(fopt.to_upper() + (" (2 Hero)" if fopt == "1v1" else " (4 Hero)"), _sk_format == fopt, Color(1.0, 0.86, 0.38), Vector2(140, 34), func() -> void:
			_sk_format = pf
			_rebuild_skirmish_section()
		))
	fmt_box.add_child(fmt_btns)
	row1.add_child(fmt_box)

	var team_box := VBoxContainer.new()
	team_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var team_lbl := Label.new()
	team_lbl.text = "Pilih Tim Anda:"
	team_lbl.add_theme_font_size_override("font_size", 12)
	team_box.add_child(team_lbl)
	var team_btns := HBoxContainer.new()
	team_btns.add_theme_constant_override("separation", 8)
	team_btns.add_child(_make_choice_btn("Tim Biru (SW)", _sk_team == 0, GameManager.get_team_color(0), Vector2(145, 34), func() -> void:
		_sk_team = 0
		_rebuild_skirmish_section()
	))
	team_btns.add_child(_make_choice_btn("Tim Merah (NE)", _sk_team == 1, GameManager.get_team_color(1), Vector2(145, 34), func() -> void:
		_sk_team = 1
		_rebuild_skirmish_section()
	))
	team_box.add_child(team_btns)
	row1.add_child(team_box)

	# Row 2: Hero Class
	var cls_lbl := Label.new()
	cls_lbl.text = "Class Hero Anda:"
	cls_lbl.add_theme_font_size_override("font_size", 12)
	vbox.add_child(cls_lbl)
	var cls_row := HBoxContainer.new()
	cls_row.add_theme_constant_override("separation", 8)
	for cid: String in HeroClassCatalog.CLASS_ORDER:
		var cdef: Dictionary = HeroClassCatalog.get_class_def(cid)
		var cname: String = str(cdef.get("second_class", cid))
		var accent: Color = cdef.get("accent_color", Color.GOLD) as Color
		var pc: String = cid
		cls_row.add_child(_make_choice_btn(cname, _sk_class == cid, accent, Vector2(160, 36), func() -> void:
			_sk_class = pc
			_rebuild_skirmish_section()
		))
	vbox.add_child(cls_row)

	# Row 3: Starting Gold & Difficulty
	var row3 := HBoxContainer.new()
	row3.add_theme_constant_override("separation", 18)
	vbox.add_child(row3)

	var gbox := VBoxContainer.new()
	gbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var glbl := Label.new()
	glbl.text = "Modal Gold Awal:"
	glbl.add_theme_font_size_override("font_size", 12)
	gbox.add_child(glbl)
	var gbtns := HBoxContainer.new()
	gbtns.add_theme_constant_override("separation", 8)
	for gval: int in [120, 250]:
		var pg: int = gval
		gbtns.add_child(_make_choice_btn("%d Gold" % gval, _sk_gold == gval, Color(1.0, 0.84, 0.32), Vector2(120, 32), func() -> void:
			_sk_gold = pg
			_rebuild_skirmish_section()
		))
	gbox.add_child(gbtns)
	row3.add_child(gbox)

	var dbox := VBoxContainer.new()
	dbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var dlbl := Label.new()
	dlbl.text = "Kecepatan AI Lawan:"
	dlbl.add_theme_font_size_override("font_size", 12)
	dbox.add_child(dlbl)
	var dbtns := HBoxContainer.new()
	dbtns.add_theme_constant_override("separation", 8)
	dbtns.add_child(_make_choice_btn("Normal", _sk_diff == "normal", Color(0.55, 0.92, 0.72), Vector2(120, 32), func() -> void:
		_sk_diff = "normal"
		_rebuild_skirmish_section()
	))
	dbtns.add_child(_make_choice_btn("Agresif", _sk_diff == "aggressive", Color(1.0, 0.56, 0.34), Vector2(120, 32), func() -> void:
		_sk_diff = "aggressive"
		_rebuild_skirmish_section()
	))
	dbox.add_child(dbtns)
	row3.add_child(dbox)

	var start_sk_btn := Button.new()
	start_sk_btn.custom_minimum_size = Vector2(360, 42)
	start_sk_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start_sk_btn.focus_mode = Control.FOCUS_NONE
	start_sk_btn.text = "MULAI PVP SKIRMISH (%s · %s)" % [_sk_format.to_upper(), GameManager.get_team_name(_sk_team)]
	start_sk_btn.add_theme_font_size_override("font_size", 13)
	start_sk_btn.add_theme_stylebox_override("normal", _make_card_style(Color(1.0, 0.84, 0.34), Color(0.16, 0.14, 0.08, 0.98), 2))
	start_sk_btn.add_theme_color_override("font_color", Color(1.0, 0.92, 0.52))
	start_sk_btn.pressed.connect(func() -> void:
		_close_mode_modal()
		var pvp: Node = get_tree().get_first_node_in_group("pvp_controller")
		if pvp != null and pvp.has_method("start_local_skirmish"):
			pvp.call("start_local_skirmish", _sk_format, _sk_team, _sk_class, _sk_gold, _sk_diff)
	)
	skirmish_mode_section.add_child(start_sk_btn)


func _rebuild_lan_lobby_section() -> void:
	if lan_lobby_section == null:
		return
	var saved_name: String = _lan_name_edit.text if (_lan_name_edit != null and is_instance_valid(_lan_name_edit)) else NetworkManager.local_player_name
	var saved_ip: String = _lan_ip_edit.text if (_lan_ip_edit != null and is_instance_valid(_lan_ip_edit)) else "127.0.0.1"
	var saved_port: String = _lan_port_edit.text if (_lan_port_edit != null and is_instance_valid(_lan_port_edit)) else str(NetworkManager.DEFAULT_PORT)
	_lan_name_edit = null
	_lan_ip_edit = null
	_lan_port_edit = null
	for ch: Node in lan_lobby_section.get_children():
		ch.queue_free()

	# Top Identity & IP Strip
	var id_panel := PanelContainer.new()
	id_panel.custom_minimum_size = Vector2(840, 0)
	id_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.45, 0.56, 0.72, 0.9)))
	lan_lobby_section.add_child(id_panel)

	var id_row := HBoxContainer.new()
	id_row.add_theme_constant_override("separation", 8)
	id_panel.add_child(id_row)

	var nl := Label.new()
	nl.text = "Nama:"
	nl.add_theme_font_size_override("font_size", 11)
	id_row.add_child(nl)

	_lan_name_edit = LineEdit.new()
	_lan_name_edit.custom_minimum_size = Vector2(130, 28)
	_lan_name_edit.text = saved_name
	_lan_name_edit.placeholder_text = "Nama Pemain"
	_lan_name_edit.add_theme_font_size_override("font_size", 11)
	_lan_name_edit.text_changed.connect(func(nt: String) -> void: NetworkManager.local_player_name = nt)
	id_row.add_child(_lan_name_edit)

	var hl := Label.new()
	hl.text = "Hero:"
	hl.add_theme_font_size_override("font_size", 11)
	id_row.add_child(hl)
	for cid: String in HeroClassCatalog.CLASS_ORDER:
		var cdef: Dictionary = HeroClassCatalog.get_class_def(cid)
		var accent: Color = cdef.get("accent_color", Color.GOLD) as Color
		var pc: String = cid
		id_row.add_child(_make_choice_btn(str(cdef.get("second_class", cid)), NetworkManager.local_hero_class == cid, accent, Vector2(74, 28), func() -> void:
			NetworkManager.set_local_hero_class(pc)
			_rebuild_lan_lobby_section()
		))

	var ips: Array[String] = NetworkManager.get_local_lan_ips()
	var primary_ip: String = ips[0] if not ips.is_empty() else "127.0.0.1"
	var ip_lbl := Label.new()
	ip_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ip_lbl.text = "IP LAN Anda: %s:%d" % [primary_ip, NetworkManager.active_port]
	ip_lbl.add_theme_font_size_override("font_size", 11)
	ip_lbl.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0))
	id_row.add_child(ip_lbl)

	var copy_btn := Button.new()
	copy_btn.text = "Salin IP"
	copy_btn.focus_mode = Control.FOCUS_NONE
	copy_btn.custom_minimum_size = Vector2(68, 28)
	copy_btn.add_theme_font_size_override("font_size", 10)
	copy_btn.pressed.connect(func() -> void:
		DisplayServer.clipboard_set("%s:%d" % [primary_ip, NetworkManager.active_port])
		_lan_status_text = "Alamat %s:%d disalin!" % [primary_ip, NetworkManager.active_port]
		_lan_status_col = Color(0.55, 0.96, 0.65)
		_rebuild_lan_lobby_section()
	)
	id_row.add_child(copy_btn)

	if OS.has_feature("web"):
		var web_card := PanelContainer.new()
		web_card.custom_minimum_size = Vector2(840, 0)
		web_card.add_theme_stylebox_override("panel", _make_card_style(Color(1.0, 0.72, 0.28, 0.95), Color(0.14, 0.11, 0.06, 0.96), 2))
		lan_lobby_section.add_child(web_card)

		var wv := VBoxContainer.new()
		wv.add_theme_constant_override("separation", 10)
		web_card.add_child(wv)

		var wt := Label.new()
		wt.text = "MODE MULTIPLAYER LAN — BROWSER / GITHUB PAGES NOTICE"
		wt.add_theme_font_size_override("font_size", 14)
		wt.add_theme_color_override("font_color", Color(1.0, 0.84, 0.38))
		wv.add_child(wt)

		var wd := Label.new()
		wd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wd.text = "Versi Browser / GitHub Pages menjalankan mode Solo Survival dan PvP Skirmish vs AI (1v1 / 2v2 Tim Biru vs Tim Merah).\nMultiplayer LAN Wi-Fi / Hotspot (ENet/UDP) membutuhkan build native Desktop atau Android."
		wd.add_theme_font_size_override("font_size", 12)
		wd.add_theme_color_override("font_color", Color(0.92, 0.94, 0.98))
		wv.add_child(wd)

		var wrow := HBoxContainer.new()
		wrow.add_theme_constant_override("separation", 10)
		wv.add_child(wrow)

		var solo_go := Button.new()
		solo_go.text = "Mainkan Solo Survival"
		solo_go.focus_mode = Control.FOCUS_NONE
		solo_go.custom_minimum_size = Vector2(190, 36)
		solo_go.add_theme_font_size_override("font_size", 12)
		solo_go.add_theme_stylebox_override("normal", _make_card_style(Color(0.32, 0.88, 0.56), Color(0.10, 0.20, 0.14, 0.98), 2))
		solo_go.add_theme_color_override("font_color", Color(0.62, 1.0, 0.78))
		solo_go.pressed.connect(func() -> void: _set_modal_tab("solo"))
		wrow.add_child(solo_go)

		var pvp_go := Button.new()
		pvp_go.text = "Mainkan PvP Skirmish vs AI"
		pvp_go.focus_mode = Control.FOCUS_NONE
		pvp_go.custom_minimum_size = Vector2(220, 36)
		pvp_go.add_theme_font_size_override("font_size", 12)
		pvp_go.add_theme_stylebox_override("normal", _make_card_style(Color(0.32, 0.72, 1.0), Color(0.10, 0.16, 0.28, 0.98), 2))
		pvp_go.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0))
		pvp_go.pressed.connect(func() -> void: _set_modal_tab("skirmish"))
		wrow.add_child(pvp_go)
		return

	if NetworkManager.net_mode == "offline":
		var split := HBoxContainer.new()
		split.add_theme_constant_override("separation", 12)
		lan_lobby_section.add_child(split)

		# Left Card: Host LAN
		var host_card := PanelContainer.new()
		host_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		host_card.add_theme_stylebox_override("panel", _make_card_style(Color(0.32, 0.66, 1.0, 0.92)))
		split.add_child(host_card)
		var hv := VBoxContainer.new()
		hv.add_theme_constant_override("separation", 8)
		host_card.add_child(hv)

		var htitle := Label.new()
		htitle.text = "BUAT ROOM LAN (HOST)"
		htitle.add_theme_font_size_override("font_size", 14)
		htitle.add_theme_color_override("font_color", Color(0.45, 0.82, 1.0))
		hv.add_child(htitle)

		var hfmt_row := HBoxContainer.new()
		hfmt_row.add_theme_constant_override("separation", 6)
		for fopt: String in ["1v1", "2v2"]:
			var pf: String = fopt
			hfmt_row.add_child(_make_choice_btn("Mode " + fopt.to_upper(), _lan_format == fopt, Color(1.0, 0.86, 0.36), Vector2(120, 30), func() -> void:
				_lan_format = pf
				_rebuild_lan_lobby_section()
			))
		hv.add_child(hfmt_row)

		var hgold_row := HBoxContainer.new()
		hgold_row.add_theme_constant_override("separation", 6)
		for gv: int in [120, 250]:
			var pg: int = gv
			hgold_row.add_child(_make_choice_btn("Gold Awal %d" % gv, _lan_gold == gv, Color(1.0, 0.86, 0.36), Vector2(120, 30), func() -> void:
				_lan_gold = pg
				_rebuild_lan_lobby_section()
			))
		hv.add_child(hgold_row)

		var hinfo := Label.new()
		hinfo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hinfo.text = "Pemain di Wi-Fi / Hotspot yang sama otomatis melihat Room Anda di daftar Room LAN Aktif atau langsung lewat IP."
		hinfo.add_theme_font_size_override("font_size", 10)
		hinfo.add_theme_color_override("font_color", Color(0.76, 0.82, 0.90))
		hv.add_child(hinfo)

		var create_btn := Button.new()
		create_btn.custom_minimum_size = Vector2(0, 36)
		create_btn.focus_mode = Control.FOCUS_NONE
		create_btn.text = "Buat Room LAN (%s)" % _lan_format.to_upper()
		create_btn.add_theme_font_size_override("font_size", 12)
		create_btn.add_theme_stylebox_override("normal", _make_card_style(Color(0.32, 0.72, 1.0), Color(0.10, 0.16, 0.28, 0.98), 2))
		create_btn.add_theme_color_override("font_color", Color(0.55, 0.92, 1.0))
		create_btn.pressed.connect(func() -> void:
			NetworkManager.host_lan_room(_lan_name_edit.text if _lan_name_edit != null else "Host", NetworkManager.local_hero_class, _lan_format, NetworkManager.DEFAULT_PORT, _lan_gold)
		)
		hv.add_child(create_btn)

		# Right Card: Discovered Rooms + Manual IP Join
		var join_card := PanelContainer.new()
		join_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		join_card.add_theme_stylebox_override("panel", _make_card_style(Color(0.95, 0.62, 0.32, 0.92)))
		split.add_child(join_card)
		var jv := VBoxContainer.new()
		jv.add_theme_constant_override("separation", 7)
		join_card.add_child(jv)

		var jhead := HBoxContainer.new()
		jv.add_child(jhead)
		var jtitle := Label.new()
		jtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		jtitle.text = "ROOM LAN AKTIF (WI-FI / HOTSPOT)"
		jtitle.add_theme_font_size_override("font_size", 13)
		jtitle.add_theme_color_override("font_color", Color(1.0, 0.82, 0.42))
		jhead.add_child(jtitle)

		var scan_btn := Button.new()
		scan_btn.text = "Scan Ulang"
		scan_btn.focus_mode = Control.FOCUS_NONE
		scan_btn.add_theme_font_size_override("font_size", 10)
		scan_btn.pressed.connect(func() -> void:
			NetworkManager.start_discovery_listener()
			_rebuild_lan_lobby_section()
		)
		jhead.add_child(scan_btn)

		var rscroll := ScrollContainer.new()
		rscroll.custom_minimum_size = Vector2(0, 125)
		jv.add_child(rscroll)
		var rlist := VBoxContainer.new()
		rlist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rlist.add_theme_constant_override("separation", 5)
		rscroll.add_child(rlist)

		var rooms: Array[Dictionary] = NetworkManager.get_discovered_rooms_list()
		if rooms.is_empty():
			var empty_l := Label.new()
			empty_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			empty_l.text = "Mencari room LAN aktif di jaringan...\nAtau masukkan IP Host secara manual di bawah ini."
			empty_l.add_theme_font_size_override("font_size", 10)
			empty_l.add_theme_color_override("font_color", Color(0.72, 0.76, 0.84))
			rlist.add_child(empty_l)
		else:
			for rd: Dictionary in rooms:
				var r_row := HBoxContainer.new()
				r_row.add_theme_constant_override("separation", 6)
				var r_lbl := Label.new()
				r_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				r_lbl.text = "[%s] %s · %s · %d/%d · %s" % [
					str(rd.get("code", "----")),
					str(rd.get("host", "Host")),
					str(rd.get("format", "1v1")).to_upper(),
					int(rd.get("players", 1)),
					int(rd.get("max_players", 2)),
					str(rd.get("ip", "")),
				]
				r_lbl.add_theme_font_size_override("font_size", 10)
				r_row.add_child(r_lbl)
				var jbtn := Button.new()
				jbtn.text = "Gabung"
				jbtn.focus_mode = Control.FOCUS_NONE
				jbtn.add_theme_font_size_override("font_size", 10)
				var rip: String = str(rd.get("ip", "127.0.0.1"))
				var rpt: int = int(rd.get("port", NetworkManager.DEFAULT_PORT))
				var rcd: String = str(rd.get("code", ""))
				jbtn.pressed.connect(func() -> void:
					NetworkManager.join_lan_room(rip, rpt, _lan_name_edit.text if _lan_name_edit != null else "Guest", NetworkManager.local_hero_class, rcd)
				)
				r_row.add_child(jbtn)
				rlist.add_child(r_row)

		var manual_row := HBoxContainer.new()
		manual_row.add_theme_constant_override("separation", 6)
		jv.add_child(manual_row)
		_lan_ip_edit = LineEdit.new()
		_lan_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_lan_ip_edit.text = saved_ip
		_lan_ip_edit.placeholder_text = "IP Host (contoh 192.168.1.10)"
		_lan_ip_edit.add_theme_font_size_override("font_size", 11)
		manual_row.add_child(_lan_ip_edit)

		_lan_port_edit = LineEdit.new()
		_lan_port_edit.custom_minimum_size = Vector2(64, 28)
		_lan_port_edit.text = saved_port
		_lan_port_edit.add_theme_font_size_override("font_size", 11)
		manual_row.add_child(_lan_port_edit)

		var join_ip_btn := Button.new()
		join_ip_btn.text = "Gabung IP"
		join_ip_btn.focus_mode = Control.FOCUS_NONE
		join_ip_btn.add_theme_font_size_override("font_size", 11)
		join_ip_btn.pressed.connect(func() -> void:
			var p_num: int = maxi(1024, int(_lan_port_edit.text)) if _lan_port_edit != null else NetworkManager.DEFAULT_PORT
			NetworkManager.join_lan_room(_lan_ip_edit.text if _lan_ip_edit != null else "127.0.0.1", p_num, _lan_name_edit.text if _lan_name_edit != null else "Guest", NetworkManager.local_hero_class, "")
		)
		manual_row.add_child(join_ip_btn)
	else:
		# Connected Room Roster View (Host or Guest)
		var is_h: bool = NetworkManager.is_host()
		var bar := PanelContainer.new()
		bar.add_theme_stylebox_override("panel", _make_card_style(Color(1.0, 0.84, 0.34, 0.94)))
		lan_lobby_section.add_child(bar)
		var bar_row := HBoxContainer.new()
		bar_row.add_theme_constant_override("separation", 10)
		bar.add_child(bar_row)

		var room_lbl := Label.new()
		room_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		room_lbl.text = "KODE ROOM: %s  |  %s  |  Gold %d  |  %s" % [
			NetworkManager.room_code if NetworkManager.room_code != "" else "----",
			NetworkManager.match_format.to_upper(),
			NetworkManager.starting_gold,
			"HOST LAN" if is_h else "GUEST LAN",
		]
		room_lbl.add_theme_font_size_override("font_size", 13)
		room_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.44))
		bar_row.add_child(room_lbl)

		if is_h:
			for fopt: String in ["1v1", "2v2"]:
				var pf: String = fopt
				bar_row.add_child(_make_choice_btn(fopt.to_upper(), NetworkManager.match_format == fopt, Color(0.55, 0.92, 1.0), Vector2(56, 26), func() -> void:
					NetworkManager.set_match_format(pf)
				))

		var roster_row := HBoxContainer.new()
		roster_row.add_theme_constant_override("separation", 12)
		lan_lobby_section.add_child(roster_row)

		for tid: int in [0, 1]:
			var tcard := PanelContainer.new()
			tcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var tc: Color = GameManager.get_team_color(tid)
			tcard.add_theme_stylebox_override("panel", _make_card_style(tc, Color(0.06, 0.08, 0.13, 0.96), 2))
			roster_row.add_child(tcard)
			var tv := VBoxContainer.new()
			tv.add_theme_constant_override("separation", 6)
			tcard.add_child(tv)

			var thdr := Label.new()
			thdr.text = GameManager.get_team_name(tid) + (" (Barat Daya)" if tid == 0 else " (Timur Laut)")
			thdr.add_theme_font_size_override("font_size", 13)
			thdr.add_theme_color_override("font_color", tc)
			tv.add_child(thdr)

			var any_in_team: bool = false
			for s: Dictionary in NetworkManager.lobby_slots:
				if int(s.get("team_id", 0)) != tid:
					continue
				any_in_team = true
				var sidx: int = int(s.get("slot_idx", 0))
				var skind: String = str(s.get("kind", "empty"))
				var sname: String = str(s.get("name", "Slot"))
				var scls: String = str(s.get("hero_class", "knight")).capitalize()
				var srow := HBoxContainer.new()
				srow.add_theme_constant_override("separation", 6)
				var slbl := Label.new()
				slbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				slbl.text = "• %s [%s]" % [sname, scls if skind != "empty" else "Kosong"]
				slbl.add_theme_font_size_override("font_size", 11)
				slbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0) if skind == "human" else (Color(0.75, 0.88, 0.78) if skind == "ai" else Color(0.54, 0.56, 0.62)))
				srow.add_child(slbl)

				if is_h:
					if skind != "human":
						var tog_b := Button.new()
						tog_b.text = "AI/Kosong"
						tog_b.focus_mode = Control.FOCUS_NONE
						tog_b.add_theme_font_size_override("font_size", 10)
						var p_i: int = sidx
						tog_b.pressed.connect(func() -> void: NetworkManager.toggle_slot_kind(p_i))
						srow.add_child(tog_b)
					var sw_b := Button.new()
					sw_b.text = "Pindah Tim"
					sw_b.focus_mode = Control.FOCUS_NONE
					sw_b.add_theme_font_size_override("font_size", 10)
					var p_sw: int = sidx
					sw_b.pressed.connect(func() -> void: NetworkManager.swap_slot_team(p_sw))
					srow.add_child(sw_b)
				tv.add_child(srow)
			if not any_in_team:
				var none_l := Label.new()
				none_l.text = "(Belum ada pemain)"
				none_l.add_theme_font_size_override("font_size", 10)
				none_l.add_theme_color_override("font_color", Color(0.62, 0.64, 0.70))
				tv.add_child(none_l)

		var act_row := HBoxContainer.new()
		act_row.alignment = BoxContainer.ALIGNMENT_CENTER
		act_row.add_theme_constant_override("separation", 12)
		lan_lobby_section.add_child(act_row)

		if is_h:
			var go_btn := Button.new()
			go_btn.custom_minimum_size = Vector2(260, 38)
			go_btn.focus_mode = Control.FOCUS_NONE
			go_btn.text = "MULAI PERTANDINGAN LAN"
			go_btn.add_theme_font_size_override("font_size", 13)
			go_btn.add_theme_stylebox_override("normal", _make_card_style(Color(0.45, 0.96, 0.62), Color(0.08, 0.20, 0.14, 0.98), 2))
			go_btn.add_theme_color_override("font_color", Color(0.62, 1.0, 0.74))
			go_btn.pressed.connect(func() -> void: NetworkManager.start_lan_match())
			act_row.add_child(go_btn)
		else:
			var wait_l := Label.new()
			wait_l.text = "Menunggu Host memulai pertandingan..."
			wait_l.add_theme_font_size_override("font_size", 12)
			wait_l.add_theme_color_override("font_color", Color(1.0, 0.88, 0.44))
			act_row.add_child(wait_l)

		var leave_btn := Button.new()
		leave_btn.custom_minimum_size = Vector2(140, 38)
		leave_btn.focus_mode = Control.FOCUS_NONE
		leave_btn.text = "Tutup Room" if is_h else "Keluar Room"
		leave_btn.add_theme_font_size_override("font_size", 12)
		leave_btn.pressed.connect(func() -> void: NetworkManager.leave_room())
		act_row.add_child(leave_btn)

	var st_lbl := Label.new()
	st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st_lbl.text = _lan_status_text
	st_lbl.add_theme_font_size_override("font_size", 11)
	st_lbl.add_theme_color_override("font_color", _lan_status_col)
	lan_lobby_section.add_child(st_lbl)
