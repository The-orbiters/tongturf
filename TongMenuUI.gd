class_name TongMenuUI
extends CanvasLayer
## Game-Style Interactive HUD with Opening Language Selector (Bangla default / English),
## Male/Female Character Picker, Live Desi Dress-Up, Open Mudir Dokan Showcase Shop,
## Tea Stall Internal Playzone (2D Carrom), and Rooftop Party 4-Player Ludo!

@export_group("Scene Links (Auto-Discovered if Empty)")
@export var player_path: NodePath
@export var camera_path: NodePath
@export var details_builder_path: NodePath

const MOOD_BN: Array[String] = ["বিকেল", "সন্ধ্যা", "কুয়াশা শীতের রাত"]
const MOOD_EN: Array[String] = ["SUNNY", "EVENING", "WINTER FOG"]

const COL_GLASS := Color(0.06, 0.10, 0.12, 0.88)
const COL_TILE := Color(0.11, 0.17, 0.19, 0.95)
const COL_TEAL := Color(0.08, 0.46, 0.42, 1.0)
const COL_CRIMSON := Color(0.74, 0.15, 0.24, 1.0)
const COL_GOLD := Color(0.95, 0.72, 0.20, 1.0)
const COL_GOLD_DEEP := Color(0.74, 0.48, 0.10, 1.0)
const COL_CREAM := Color(0.98, 0.95, 0.86, 1.0)
const COL_MUTED := Color(0.75, 0.82, 0.84, 1.0)
const COL_DANGER := Color(0.76, 0.22, 0.20, 1.0)
const COL_INK := Color(0.07, 0.08, 0.09, 1.0)

var _player: ParaPlayer
var _camera: FollowCamera
var _details_builder: Node
var _carrom_game: CarromMiniGame2D
var _ludo_game: LudoMiniGame2D
var _shapludo_game: SnakesLaddersGame
var _shologuti_game: SholoGutiGame
var _chess_game: ChessMiniGame2D
var _fishing_3d: Fishing3DController
var _badminton_3d: BadmintonGameController
var _fireworks_ctrl: RooftopFireworksController
var _fish_market_ctrl: FishMarketController
var _active_zones: Array[TongInteractionZone] = []

# HUD elements
var _root: Control
var _top_hud: Control
var _player_name_label: Label
var _taka_label: Label
var _orders_label: Label
var _area_label: Label
var _tong_enter_chip: Button
var _carrom_quick_chip: Button
var _ludo_quick_chip: Button
var _shapludo_quick_chip: Button
var _shologuti_quick_chip: Button
var _chess_quick_chip: Button
var _fireworks_quick_chip: Button
var _pond_chip: Button
var _market_chip: Button
var _badminton_chip: Button
var _roof_chip: Button
var _mood_chip: Button
var _sound_chip: Button
var _interact_pill: Button
var _stand_pill: Button

# Initial Guided Tour Overlay
var _tour_active: bool = false
var _tour_step: int = 0
var _tour_panel: PanelContainer
var _tour_title: Label
var _tour_body: Label
var _tour_next_btn: Button
var _tour_skip_btn: Button

# Neighbor Gameplay Invitation Banner
var _invite_panel: PanelContainer
var _invite_label: Label
var _invite_accept_btn: Button
var _invite_timer: float = 0.0
var _pending_invite_action: String = ""

# Toast banner
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_timer: float = 0.0

# Opening title banner
var _intro_title_panel: PanelContainer
var _intro_logo: Label
var _intro_sub: Label

# Sleek bottom contextual game deck
var _deck_panel: PanelContainer
var _deck_title: Label
var _deck_sub: Label
var _deck_close_btn: Button
var _deck_content: VBoxContainer
var _deck_mode: String = "" # "", "start_select", "tea", "mudir", "adda", "explore", "dressup"


func _ready() -> void:
	layer = 20
	_build_ui_tree()
	_connect_game_state()
	call_deferred("_discover_and_start")
	get_viewport().size_changed.connect(_on_viewport_resized)
	_on_viewport_resized()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and is_instance_valid(_toast_panel):
			_toast_panel.visible = false
		elif _toast_timer < 0.45 and is_instance_valid(_toast_panel):
			_toast_panel.modulate.a = clampf(_toast_timer / 0.45, 0.0, 1.0)

	if _invite_timer > 0.0:
		_invite_timer -= delta
		if _invite_timer <= 0.0 and is_instance_valid(_invite_panel):
			_invite_panel.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not _deck_mode.is_empty() and _deck_mode != "start_select":
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
			close_deck()
			get_viewport().set_input_as_handled()


#region Public Game Deck & Mini-Game API

func open_start_character_select() -> void:
	_deck_mode = "start_select"
	_set_deck_open(true, true)
	_rebuild_character_select_deck()


func open_tea_menu() -> void:
	_deck_mode = "tea"
	_set_deck_open(true, false)
	_rebuild_shop_deck(false)


func open_mudir_shop() -> void:
	_deck_mode = "mudir"
	_set_deck_open(true, false)
	_rebuild_shop_deck(true)


func open_adda_menu() -> void:
	_deck_mode = "adda"
	_set_deck_open(true, false)
	_rebuild_adda_deck(true)


func open_explore_menu() -> void:
	_deck_mode = "explore"
	_set_deck_open(true, false)
	_rebuild_adda_deck(false)


func open_carrom_2d() -> void:
	close_deck()
	if is_instance_valid(_carrom_game):
		_carrom_game.open_game()


func open_ludo_2d() -> void:
	close_deck()
	if is_instance_valid(_ludo_game):
		_ludo_game.open_game()


func open_shapludo() -> void:
	close_deck()
	if is_instance_valid(_shapludo_game):
		_shapludo_game.open_game()


func open_shologuti() -> void:
	close_deck()
	if is_instance_valid(_shologuti_game):
		_shologuti_game.open_game()


func trigger_rooftop_bbq() -> void:
	close_deck()
	var sc := get_tree().current_scene
	var arch := sc.get_node_or_null("ParaArchitecture") if is_instance_valid(sc) else null
	if arch and arch.has_method("trigger_bbq_party_sizzle"):
		arch.trigger_bbq_party_sizzle()
	var audio := sc.get_node_or_null("MohollaAudio") if is_instance_valid(sc) else null
	if audio and audio.has_method("play_bbq_sizzle"):
		audio.play_bbq_sizzle()
	if is_instance_valid(_player) and _player.has_method("play_food_order_simulation"):
		_player.play_food_order_simulation("bbq_kabab", {})
	show_toast("গরম গরম ছাদের বারবিকিউ কাবাব পরিবেশন করা হলো!", false)


func open_chess_2d() -> void:
	close_deck()
	if is_instance_valid(_chess_game):
		_chess_game.open_game()


func start_fishing_3d() -> void:
	close_deck()
	var gs := _gs()
	if gs and gs.current_environment != "para_pond":
		gs.set_environment("para_pond")
	if is_instance_valid(_fishing_3d):
		_fishing_3d.start_fishing()


func start_badminton_3d() -> void:
	close_deck()
	var gs := _gs()
	if gs and gs.current_environment != "badminton_court":
		gs.set_environment("badminton_court")
	if is_instance_valid(_badminton_3d):
		_badminton_3d.start_match()


func open_fireworks_station() -> void:
	close_deck()
	var gs := _gs()
	if gs and gs.current_environment != "chhad_adda":
		gs.set_environment("chhad_adda")
	if is_instance_valid(_fireworks_ctrl):
		_fireworks_ctrl.open_fireworks()


func open_fish_market() -> void:
	close_deck()
	var gs := _gs()
	if gs and gs.current_environment != "fish_market":
		gs.set_environment("fish_market")
	if is_instance_valid(_fish_market_ctrl):
		_fish_market_ctrl.open_market()


func close_deck() -> void:
	_deck_mode = ""
	_set_deck_open(false, false)


func show_toast(message: String, is_error: bool = false) -> void:
	if not is_instance_valid(_toast_panel) or not is_instance_valid(_toast_label):
		return
	_toast_label.text = message
	_toast_panel.add_theme_stylebox_override(
		"panel",
		_box_style(COL_DANGER if is_error else COL_TEAL, COL_GOLD, 16, 16, 8)
	)
	_toast_panel.modulate.a = 1.0
	_toast_panel.visible = true
	_toast_timer = 3.2

#endregion

#region Scene Discovery & Signal Wiring

func _discover_and_start() -> void:
	if not player_path.is_empty():
		_player = get_node_or_null(player_path) as ParaPlayer
	if _player == null:
		var players := get_tree().get_nodes_in_group("player")
		if players.size() > 0 and players[0] is ParaPlayer:
			_player = players[0]

	if is_instance_valid(_player) and not _player.sitting_state_changed.is_connected(_on_player_sitting_changed):
		_player.sitting_state_changed.connect(_on_player_sitting_changed)

	if not camera_path.is_empty():
		_camera = get_node_or_null(camera_path) as FollowCamera
	if _camera == null:
		var cam := get_viewport().get_camera_3d()
		if cam is FollowCamera:
			_camera = cam as FollowCamera

	if not details_builder_path.is_empty():
		_details_builder = get_node_or_null(details_builder_path)
	if _details_builder == null and is_instance_valid(get_tree().current_scene):
		_details_builder = _find_node_with_method(get_tree().current_scene, "apply_mood")

	if is_instance_valid(get_tree().current_scene):
		var sc := get_tree().current_scene
		_carrom_game = sc.get_node_or_null("CarromMiniGame2D") as CarromMiniGame2D
		_ludo_game = sc.get_node_or_null("LudoMiniGame2D") as LudoMiniGame2D
		_shapludo_game = sc.get_node_or_null("SnakesLaddersGame") as SnakesLaddersGame
		_shologuti_game = sc.get_node_or_null("SholoGutiGame") as SholoGutiGame
		_chess_game = sc.get_node_or_null("ChessMiniGame2D") as ChessMiniGame2D
		_fishing_3d = sc.get_node_or_null("Fishing3D") as Fishing3DController
		_badminton_3d = sc.get_node_or_null("Badminton3D") as BadmintonGameController
		_fireworks_ctrl = sc.get_node_or_null("RooftopFireworks") as RooftopFireworksController
		_fish_market_ctrl = sc.get_node_or_null("FishMarket") as FishMarketController

	if _carrom_game == null:
		_carrom_game = CarromMiniGame2D.new()
		add_child(_carrom_game)
	if _ludo_game == null:
		_ludo_game = LudoMiniGame2D.new()
		add_child(_ludo_game)
	if _shapludo_game == null:
		_shapludo_game = SnakesLaddersGame.new()
		add_child(_shapludo_game)
	if _shologuti_game == null:
		_shologuti_game = SholoGutiGame.new()
		add_child(_shologuti_game)
	if _chess_game == null:
		_chess_game = ChessMiniGame2D.new()
		add_child(_chess_game)

	if is_instance_valid(_fireworks_ctrl) and not _fireworks_ctrl.open_shop_requested.is_connected(_on_fireworks_open_shop):
		_fireworks_ctrl.open_shop_requested.connect(_on_fireworks_open_shop)
	if is_instance_valid(_fish_market_ctrl) and not _fish_market_ctrl.go_to_pond_requested.is_connected(start_fishing_3d):
		_fish_market_ctrl.go_to_pond_requested.connect(start_fishing_3d)

	for node in get_tree().get_nodes_in_group("tong_interaction_zone"):
		if node is TongInteractionZone:
			var zone := node as TongInteractionZone
			if not zone.interacted.is_connected(_on_zone_interacted):
				zone.interacted.connect(_on_zone_interacted)
			if not zone.proximity_changed.is_connected(_on_zone_proximity_changed):
				zone.proximity_changed.connect(_on_zone_proximity_changed)

	_refresh_hud()

	var gs := _gs()
	if gs == null or not gs.has_selected_character:
		open_start_character_select()


func _connect_game_state() -> void:
	var gs := _gs()
	if gs == null:
		return
	gs.taka_changed.connect(_on_taka_changed)
	gs.item_purchased.connect(_on_item_purchased)
	gs.environment_changed.connect(_on_environment_changed)
	gs.mood_changed.connect(_on_mood_changed)
	gs.appearance_changed.connect(_on_appearance_changed)
	gs.language_changed.connect(_on_language_changed)
	gs.audio_toggled.connect(_on_audio_toggled)
	gs.minigame_launched.connect(_on_minigame_launched)
	gs.neighbor_invitation_triggered.connect(_on_neighbor_invitation)
	gs.toast_requested.connect(show_toast)
	if gs.has_signal("fish_inventory_changed"):
		gs.fish_inventory_changed.connect(func(_c: int) -> void: _refresh_hud())


func _gs() -> Node:
	return get_node_or_null("/root/GameState")


func _t(bn: String, en: String) -> String:
	var gs := _gs()
	return gs.tr_text(bn, en) if gs else bn


func _on_zone_interacted(_actor: Node3D, zone: TongInteractionZone) -> void:
	if _deck_mode == "start_select":
		return
	var gs := _gs()
	match zone.zone_action:
		TongInteractionZone.ZoneAction.ORDER_CHA:
			open_tea_menu()
		TongInteractionZone.ZoneAction.MUDIR_SHOP:
			open_mudir_shop()
		TongInteractionZone.ZoneAction.ADDA_BENCH:
			open_adda_menu()
		TongInteractionZone.ZoneAction.EXPLORE_PARA:
			open_explore_menu()
		TongInteractionZone.ZoneAction.ENTER_TONG:
			if gs:
				gs.set_environment("tong_interior")
		TongInteractionZone.ZoneAction.EXIT_TONG:
			if gs:
				gs.set_environment("para_tong")
		TongInteractionZone.ZoneAction.PLAY_CARROM_2D:
			open_carrom_2d()
		TongInteractionZone.ZoneAction.PLAY_LUDO_2D:
			open_ludo_2d()
		TongInteractionZone.ZoneAction.PLAY_SHAP_LUDO:
			open_shapludo()
		TongInteractionZone.ZoneAction.PLAY_SHOLO_GUTI:
			open_shologuti()
		TongInteractionZone.ZoneAction.ROOFTOP_BBQ:
			trigger_rooftop_bbq()
		TongInteractionZone.ZoneAction.PLAY_CHESS_2D:
			open_chess_2d()
		TongInteractionZone.ZoneAction.PLAY_FISHING_3D:
			start_fishing_3d()
		TongInteractionZone.ZoneAction.PLAY_BADMINTON_3D:
			start_badminton_3d()
		TongInteractionZone.ZoneAction.ROOFTOP_FIREWORKS:
			open_fireworks_station()
		TongInteractionZone.ZoneAction.FISH_MARKET:
			open_fish_market()
		_:
			show_toast(zone.get_display_prompt(), false)


func _on_minigame_launched(game_id: String, _game_data: Dictionary) -> void:
	match game_id:
		"carrom":
			open_carrom_2d()
		"ludo":
			open_ludo_2d()
		"shapludo":
			open_shapludo()
		"shologuti":
			open_shologuti()
		"chess":
			open_chess_2d()
		"fishing":
			start_fishing_3d()
		"badminton":
			start_badminton_3d()


func _on_neighbor_invitation(invite: Dictionary) -> void:
	if _tour_active or not _deck_mode.is_empty():
		return
	if not is_instance_valid(_invite_panel):
		return
	_pending_invite_action = String(invite.get("action", ""))
	_invite_label.text = "%s: \"%s\"" % [String(invite.get("speaker", "")), String(invite.get("message", ""))]
	_invite_accept_btn.text = _t("হ্যাঁ, চলো!", "JOIN NOW!")
	_invite_panel.visible = true
	_invite_timer = 5.5


func _on_accept_invite_pressed() -> void:
	if is_instance_valid(_invite_panel):
		_invite_panel.visible = false
	_invite_timer = 0.0
	var gs := _gs()
	match _pending_invite_action:
		"carrom":
			if gs:
				gs.set_environment("tong_interior")
			open_carrom_2d()
		"ludo":
			if gs:
				gs.set_environment("chhad_adda")
			open_ludo_2d()
		"shapludo":
			if gs:
				gs.set_environment("chhad_adda")
			open_shapludo()
		"shologuti":
			if gs:
				gs.set_environment("chhad_adda")
			open_shologuti()
		"fireworks":
			if gs:
				gs.set_environment("chhad_adda")
			open_fireworks_station()
		"bbq":
			if gs:
				gs.set_environment("chhad_adda")
			trigger_rooftop_bbq()
		"chess":
			if gs:
				gs.set_environment("chhad_adda")
			open_chess_2d()
		"fishing":
			start_fishing_3d()
		"badminton":
			start_badminton_3d()
		"tea":
			open_tea_menu()
		"mudir":
			open_mudir_shop()


func _on_zone_proximity_changed(in_range: bool, zone: TongInteractionZone) -> void:
	if in_range:
		if not _active_zones.has(zone):
			_active_zones.append(zone)
	else:
		_active_zones.erase(zone)
	_update_interact_pill()


func _on_player_sitting_changed(is_sitting: bool, _anchor: Node3D) -> void:
	if is_instance_valid(_stand_pill):
		_stand_pill.visible = is_sitting and _deck_mode != "start_select"


func _on_taka_changed(_bal: int, _delta: int) -> void:
	_refresh_hud()
	if _deck_mode == "tea":
		_rebuild_shop_deck(false)
	elif _deck_mode == "mudir":
		_rebuild_shop_deck(true)


func _on_item_purchased(_id: String, _data: Dictionary, _count: int) -> void:
	_refresh_hud()


func _on_environment_changed(_env_id: String, env_data: Dictionary) -> void:
	_refresh_hud()
	if is_instance_valid(_player) and env_data.has("spawn_pos"):
		_player.teleport_to(env_data["spawn_pos"])
	if _deck_mode == "adda" or _deck_mode == "explore":
		_rebuild_adda_deck(_deck_mode == "adda")


func _on_mood_changed(mood_idx: int) -> void:
	if is_instance_valid(_details_builder) and _details_builder.has_method("apply_mood"):
		_details_builder.set("mood", mood_idx)
	_refresh_hud()


func _on_appearance_changed(_gender: String, _outfit_id: String) -> void:
	if _deck_mode == "start_select":
		_rebuild_character_select_deck()


func _on_language_changed(_lang: String) -> void:
	_refresh_hud()
	_update_interact_pill()


func _on_audio_toggled(_enabled: bool) -> void:
	_refresh_hud()

#endregion

#region Game-Style HUD Construction

func _build_ui_tree() -> void:
	_root = Control.new()
	_root.name = "TongGameHUD"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# --- TOP FLOATING GAME HUD ---
	_top_hud = MarginContainer.new()
	_top_hud.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_hud.add_theme_constant_override("margin_left", 12)
	_top_hud.add_theme_constant_override("margin_right", 12)
	_top_hud.add_theme_constant_override("margin_top", 10)
	_root.add_child(_top_hud)

	var top_bar := HBoxContainer.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_theme_constant_override("separation", 6)
	_top_hud.add_child(top_bar)

	# Left arcade coin & area badges
	var coin_pill := PanelContainer.new()
	coin_pill.add_theme_stylebox_override("panel", _box_style(COL_GLASS, COL_GOLD, 16, 12, 6))
	top_bar.add_child(coin_pill)

	var coin_row := HBoxContainer.new()
	coin_row.add_theme_constant_override("separation", 10)
	coin_pill.add_child(coin_row)

	_player_name_label = _lbl("আরিয়ান \"রকেট\"", 13, COL_CREAM)
	coin_row.add_child(_player_name_label)
	_taka_label = _lbl("৳২৫০", 16, COL_GOLD)
	coin_row.add_child(_taka_label)
	_orders_label = _lbl("অর্ডার: 0", 13, COL_CREAM)
	coin_row.add_child(_orders_label)
	_area_label = _lbl("পাড়ার টং গলি", 12, COL_MUTED)
	coin_row.add_child(_area_label)

	var flex := Control.new()
	flex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(flex)

	# Right compact pure-Bangla game action pills (no technical terms, no English/Dress buttons!)
	_tong_enter_chip = _pill_btn("টং-এ ঢুকুন", COL_TEAL, COL_CREAM, 12, 36)
	_tong_enter_chip.pressed.connect(_on_toggle_tong_interior_pressed)
	top_bar.add_child(_tong_enter_chip)

	_carrom_quick_chip = _pill_btn("ক্যারম", COL_GOLD, COL_INK, 12, 36)
	_carrom_quick_chip.visible = false
	_carrom_quick_chip.pressed.connect(open_carrom_2d)
	top_bar.add_child(_carrom_quick_chip)

	_ludo_quick_chip = _pill_btn("লুডু", COL_GOLD, COL_INK, 12, 36)
	_ludo_quick_chip.visible = false
	_ludo_quick_chip.pressed.connect(open_ludo_2d)
	top_bar.add_child(_ludo_quick_chip)

	_shapludo_quick_chip = _pill_btn("সাপ-লুডু", Color(0.18, 0.56, 0.28), COL_CREAM, 12, 36)
	_shapludo_quick_chip.visible = false
	_shapludo_quick_chip.pressed.connect(open_shapludo)
	top_bar.add_child(_shapludo_quick_chip)

	_shologuti_quick_chip = _pill_btn("ষোল গুটি", Color(0.56, 0.24, 0.14), COL_CREAM, 12, 36)
	_shologuti_quick_chip.visible = false
	_shologuti_quick_chip.pressed.connect(open_shologuti)
	top_bar.add_child(_shologuti_quick_chip)

	_chess_quick_chip = _pill_btn("দাবা", COL_CRIMSON, COL_CREAM, 12, 36)
	_chess_quick_chip.visible = false
	_chess_quick_chip.pressed.connect(open_chess_2d)
	top_bar.add_child(_chess_quick_chip)

	_fireworks_quick_chip = _pill_btn("আতশবাজি", Color(0.84, 0.28, 0.14), COL_CREAM, 12, 36)
	_fireworks_quick_chip.visible = false
	_fireworks_quick_chip.pressed.connect(open_fireworks_station)
	top_bar.add_child(_fireworks_quick_chip)

	_roof_chip = _pill_btn("ছাদ পার্টি", COL_GOLD_DEEP, COL_CREAM, 12, 36)
	_roof_chip.pressed.connect(_on_toggle_rooftop_pressed)
	top_bar.add_child(_roof_chip)

	_pond_chip = _pill_btn("পুকুর", Color(0.08, 0.44, 0.56), COL_CREAM, 12, 36)
	_pond_chip.pressed.connect(_on_toggle_pond_pressed)
	top_bar.add_child(_pond_chip)

	_market_chip = _pill_btn("মাছের বাজার", Color(0.14, 0.42, 0.62), COL_CREAM, 12, 36)
	_market_chip.pressed.connect(_on_toggle_market_pressed)
	top_bar.add_child(_market_chip)

	_badminton_chip = _pill_btn("ব্যাডমিন্টন", Color(0.10, 0.48, 0.28), COL_CREAM, 12, 36)
	_badminton_chip.pressed.connect(_on_toggle_badminton_pressed)
	top_bar.add_child(_badminton_chip)

	_mood_chip = _pill_btn("সন্ধ্যা", COL_TILE, COL_CREAM, 12, 36)
	_mood_chip.pressed.connect(_on_cycle_mood_pressed)
	top_bar.add_child(_mood_chip)

	_sound_chip = _pill_btn("সাউন্ড", COL_TILE, COL_CREAM, 12, 36)
	_sound_chip.pressed.connect(_on_toggle_sound_pressed)
	top_bar.add_child(_sound_chip)

	# --- OPENING GAME TITLE BANNER ---
	_intro_title_panel = PanelContainer.new()
	_intro_title_panel.visible = false
	_intro_title_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_title_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_intro_title_panel.offset_top = 14.0
	_intro_title_panel.offset_left = -240.0
	_intro_title_panel.offset_right = 240.0
	_intro_title_panel.add_theme_stylebox_override("panel", _box_style(COL_GLASS, COL_GOLD, 20, 22, 10))
	_root.add_child(_intro_title_panel)

	var title_v := VBoxContainer.new()
	title_v.alignment = BoxContainer.ALIGNMENT_CENTER
	_intro_title_panel.add_child(title_v)
	_intro_logo = _lbl("বল্টু মামার গলি", 26, COL_GOLD)
	_intro_logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_v.add_child(_intro_logo)
	_intro_sub = _lbl("পাড়ার আড্ডা • চা • দেশি পোশাক • ক্যারম ও লুডু", 13, COL_CREAM)
	_intro_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_v.add_child(_intro_sub)

	# --- TOAST NOTIFICATION ---
	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_top = 62.0
	_toast_panel.offset_left = -230.0
	_toast_panel.offset_right = 230.0
	_root.add_child(_toast_panel)

	_toast_label = _lbl("", 15, COL_CREAM)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_panel.add_child(_toast_label)

	# --- PROXIMITY NEIGHBOR GAMEPLAY INVITATION BANNER ---
	_invite_panel = PanelContainer.new()
	_invite_panel.visible = false
	_invite_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_invite_panel.offset_top = 60.0
	_invite_panel.offset_left = -280.0
	_invite_panel.offset_right = 280.0
	_invite_panel.add_theme_stylebox_override("panel", _box_style(COL_GLASS, COL_GOLD, 16, 14, 10))
	_root.add_child(_invite_panel)

	var inv_row := HBoxContainer.new()
	inv_row.add_theme_constant_override("separation", 10)
	_invite_panel.add_child(inv_row)

	_invite_label = _lbl("", 14, COL_CREAM)
	_invite_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_invite_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inv_row.add_child(_invite_label)

	_invite_accept_btn = _pill_btn("হ্যাঁ, চলো!", COL_GOLD, COL_INK, 13, 38)
	_invite_accept_btn.pressed.connect(_on_accept_invite_pressed)
	inv_row.add_child(_invite_accept_btn)

	# --- INITIAL GUIDED GAMEPLAY TOUR CARD ---
	_tour_panel = PanelContainer.new()
	_tour_panel.visible = false
	_tour_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_tour_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tour_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_tour_panel.offset_bottom = -22.0
	_tour_panel.custom_minimum_size = Vector2(460.0, 0.0)
	_tour_panel.add_theme_stylebox_override("panel", _box_style(COL_GLASS, COL_GOLD, 20, 20, 16))
	_root.add_child(_tour_panel)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 8)
	_tour_panel.add_child(tv)

	_tour_title = _lbl("", 18, COL_GOLD)
	tv.add_child(_tour_title)
	_tour_body = _lbl("", 14, COL_CREAM)
	_tour_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(_tour_body)

	var t_btns := HBoxContainer.new()
	t_btns.alignment = BoxContainer.ALIGNMENT_END
	t_btns.add_theme_constant_override("separation", 10)
	tv.add_child(t_btns)

	_tour_skip_btn = _pill_btn("স্কিপ করুন", COL_TILE, COL_MUTED, 13, 38)
	_tour_skip_btn.pressed.connect(_end_guided_tour)
	t_btns.add_child(_tour_skip_btn)

	_tour_next_btn = _pill_btn("পরবর্তী ▶", COL_GOLD, COL_INK, 14, 40)
	_tour_next_btn.pressed.connect(_advance_guided_tour)
	t_btns.add_child(_tour_next_btn)

	# --- BOTTOM-RIGHT CONTEXTUAL ACTION PILLS ---
	var action_col := VBoxContainer.new()
	action_col.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	action_col.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	action_col.grow_vertical = Control.GROW_DIRECTION_BEGIN
	action_col.offset_right = -20.0
	action_col.offset_bottom = -22.0
	action_col.add_theme_constant_override("separation", 10)
	action_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(action_col)

	_stand_pill = _pill_btn("উঠে দাঁড়ান [Space]", COL_DANGER, COL_CREAM, 14, 44)
	_stand_pill.visible = false
	_stand_pill.pressed.connect(_on_stand_up_pressed)
	action_col.add_child(_stand_pill)

	_interact_pill = _pill_btn("ইন্টারেক্ট", COL_GOLD, COL_INK, 15, 50)
	_interact_pill.visible = false
	_interact_pill.pressed.connect(_on_interact_pill_pressed)
	action_col.add_child(_interact_pill)

	# --- BOTTOM GAME ACTION DECK ---
	var deck_anchor := MarginContainer.new()
	deck_anchor.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	deck_anchor.grow_vertical = Control.GROW_DIRECTION_BEGIN
	deck_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deck_anchor.add_theme_constant_override("margin_left", 16)
	deck_anchor.add_theme_constant_override("margin_right", 16)
	deck_anchor.add_theme_constant_override("margin_bottom", 12)
	_root.add_child(deck_anchor)

	var deck_center := CenterContainer.new()
	deck_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deck_anchor.add_child(deck_center)

	_deck_panel = PanelContainer.new()
	_deck_panel.visible = false
	_deck_panel.add_theme_stylebox_override("panel", _box_style(COL_GLASS, COL_GOLD, 20, 16, 12))
	deck_center.add_child(_deck_panel)

	var deck_outer := VBoxContainer.new()
	deck_outer.add_theme_constant_override("separation", 8)
	_deck_panel.add_child(deck_outer)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	deck_outer.add_child(head)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_box)

	_deck_title = _lbl("", 17, COL_GOLD)
	title_box.add_child(_deck_title)
	_deck_sub = _lbl("", 12, COL_MUTED)
	title_box.add_child(_deck_sub)

	_deck_close_btn = _pill_btn("রাস্তায় ফিরুন", COL_TILE, COL_CREAM, 13, 34)
	_deck_close_btn.pressed.connect(close_deck)
	head.add_child(_deck_close_btn)

	_deck_content = VBoxContainer.new()
	_deck_content.add_theme_constant_override("separation", 8)
	deck_outer.add_child(_deck_content)

#endregion

#region Game Deck Builders (Opening Language + Character Picker, Tong, Mudir Dokan, Adda)

func _rebuild_character_select_deck() -> void:
	_clear_deck()
	var gs := _gs()
	var cur_gender: String = gs.player_gender if gs else "male"
	var cur_outfit: String = "para_lungi_tee" if cur_gender == "male" else "jamdani_sharee"

	if is_instance_valid(_intro_logo):
		_intro_logo.text = "বল্টু মামার গলি"
	if is_instance_valid(_intro_sub):
		_intro_sub.text = "পাড়ার আড্ডা • চা • ক্যারম • লুডু • সাপ-লুডু • দাবা • মাছ ধরা"

	_deck_title.text = "আপনার চরিত্র নির্বাচন করুন"
	_deck_sub.text = "পুরুষ (দেশি লুঙ্গি ও গামছা) অথবা নারী (জামদানি শাড়ি) বেছে নিয়ে পাড়ায় প্রবেশ করুন!"
	_deck_close_btn.visible = false

	# Row 1: Gender Cards (Male with Lungi / Female with Jamdani Sharee)
	var gender_row := HBoxContainer.new()
	gender_row.add_theme_constant_override("separation", 10)
	_deck_content.add_child(gender_row)

	var male_sel := cur_gender == "male"
	var male_btn := _card_btn(
		"পুরুষ • আরিয়ান \"রকেট\" ভাই\nঐতিহ্যবাহী দেশি লুঙ্গি ও গামছা",
		COL_TEAL if male_sel else COL_TILE,
		COL_GOLD if male_sel else Color(0.26, 0.34, 0.36),
		COL_CREAM,
		15,
		60
	)
	male_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	male_btn.pressed.connect(func() -> void:
		if gs:
			gs.set_player_appearance("male", "para_lungi_tee")
	)
	gender_row.add_child(male_btn)

	var fem_sel := cur_gender == "female"
	var fem_btn := _card_btn(
		"নারী • নীলা \"বৃষ্টি\" আপু\nঐতিহ্যবাহী লাল-সোনালি জামদানি শাড়ি",
		COL_CRIMSON if fem_sel else COL_TILE,
		COL_GOLD if fem_sel else Color(0.26, 0.34, 0.36),
		COL_CREAM,
		15,
		60
	)
	fem_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fem_btn.pressed.connect(func() -> void:
		if gs:
			gs.set_player_appearance("female", "jamdani_sharee")
	)
	gender_row.add_child(fem_btn)

	# Row 2: Prominent Camera Rotation & Movement Guideline right at the start!
	var guide_panel := PanelContainer.new()
	guide_panel.add_theme_stylebox_override("panel", _box_style(Color(0.09, 0.15, 0.18, 0.92), COL_TEAL, 12, 12, 8))
	_deck_content.add_child(guide_panel)
	var guide_lbl := _lbl(
		"কন্ট্রোল ও ক্যামেরা নির্দেশিকা:  হাঁটুন [W/A/S/D বা তীর চিহ্ন]  •  ক্যামেরা ঘোরান [মাউসের ডান বাটন চেপে ঘোরান অথবা Q / C চাপুন]  •  কথা বা খেলার জন্য [E চাপুন]",
		13,
		COL_GOLD
	)
	guide_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	guide_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guide_panel.add_child(guide_lbl)

	var start_btn := _pill_btn("পাড়ায় প্রবেশ করুন ও গাইড দেখুন  ▶", COL_GOLD, COL_INK, 16, 48)
	start_btn.pressed.connect(func() -> void:
		if gs:
			gs.confirm_character_selection(cur_gender, cur_outfit)
		close_deck()
		_start_guided_tour()
	)
	_deck_content.add_child(start_btn)


func _rebuild_shop_deck(is_mudir: bool) -> void:
	_clear_deck()
	var gs := _gs()
	var balance: int = gs.taka_coins if gs else 0
	var catalog: Array = (gs.MUDIR_PRODUCTS if is_mudir else gs.TEA_MENU) if gs else []

	if is_mudir:
		_deck_title.text = "মায়ের দোয়া মুদির দোকান • পণ্য ও আতশবাজি"
		_deck_sub.text = "পছন্দের নাস্তা, জুস বা ছাদের আতশবাজি কিনুন  •  ব্যালেন্স: ৳%d" % balance
	else:
		_deck_title.text = "বল্টু মামার টং • গরম চা ও সিঙ্গারা"
		_deck_sub.text = "ট্যাপ করে অর্ডার দিন  •  ব্যালেন্স: ৳%d" % balance

	_deck_close_btn.visible = true
	_deck_close_btn.text = _t("রাস্তায় ফিরুন", "CLOSE")

	var scroll := _make_horizontal_scroll()
	_deck_content.add_child(scroll)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	scroll.add_child(row)

	for item in catalog:
		var item_id: String = item["id"]
		var price: int = item["price"]
		var owned: int = gs.get_item_count(item_id) if gs else 0
		var name_str: String = gs.get_localized_field(item, "name") if gs else String(item["name"])
		var sub_base: String = gs.get_localized_field(item, "subtitle") if gs else String(item["subtitle"])
		var sub_txt := "%s (%dx)" % [sub_base, owned] if owned > 0 else sub_base
		var can_buy := balance >= price
		var cta := _t("অর্ডার • ৳%d" % price, "ORDER • Tk %d" % price) if can_buy else _t("৳%d লাগবে" % price, "NEED Tk %d" % price)

		var tile := _make_game_tile(
			name_str,
			sub_txt,
			cta,
			item.get("cup_color", COL_GOLD),
			false,
			168.0,
			func() -> void:
				if gs:
					gs.purchase_item(item_id),
			not can_buy
		)
		row.add_child(tile)


func _rebuild_adda_deck(show_tabletop_games: bool) -> void:
	_clear_deck()
	var gs := _gs()
	var games: Array = gs.MINIGAMES if gs else []
	var envs: Array = gs.ENVIRONMENTS if gs else []
	var active_env: String = gs.current_environment if gs else "para_tong"

	_deck_title.text = _t("আড্ডা টেবিল • খেলা ও পাড়া ভ্রমণ", "ADDA TABLE • GAMES & PARA HUB") if show_tabletop_games else _t("পাড়া ঘুরে দেখুন • লোকেশন ও সময়", "EXPLORE PARA • FAST TRAVEL & MOOD")
	_deck_sub.text = _t("ক্যারম বা ছাদের লুডু খেলে টাকা জিতুন, অথবা পাড়ার অন্য জায়গায় যান!", "Win Carrom or Rooftop Ludo for Taka, or jump around the Para!")
	_deck_close_btn.visible = true
	_deck_close_btn.text = _t("বন্ধ করুন", "CLOSE")

	if show_tabletop_games:
		var g_scroll := _make_horizontal_scroll()
		_deck_content.add_child(g_scroll)

		var g_row := HBoxContainer.new()
		g_row.add_theme_constant_override("separation", 10)
		g_scroll.add_child(g_row)

		var game_colors := [COL_CRIMSON, COL_TEAL, Color(0.32, 0.24, 0.62)]
		for i in range(games.size()):
			var game: Dictionary = games[i]
			var g_id: String = game["id"]
			var g_name: String = gs.get_localized_field(game, "name") if gs else String(game["name"])
			var g_sub: String = gs.get_localized_field(game, "subtitle") if gs else String(game["subtitle"])
			var rew: int = int(game.get("reward_taka", 20))
			var tile := _make_game_tile(
				g_name,
				g_sub,
				_t("খেলুন  +৳%d" % rew, "PLAY  +Tk %d" % rew),
				game_colors[i % game_colors.size()],
				false,
				186.0,
				func() -> void:
					if gs:
						gs.launch_minigame(g_id)
					close_deck()
			)
			g_row.add_child(tile)

	var travel_scroll := _make_horizontal_scroll()
	travel_scroll.custom_minimum_size = Vector2(0.0, 48.0)
	_deck_content.add_child(travel_scroll)

	var travel_row := HBoxContainer.new()
	travel_row.add_theme_constant_override("separation", 8)
	travel_scroll.add_child(travel_row)

	for env_data in envs:
		var e_id: String = env_data["id"]
		var is_here := e_id == active_env
		var e_name: String = gs.get_localized_field(env_data, "name") if gs else String(env_data["name"])
		var btn := _pill_btn(
			"★ " + e_name if is_here else _t("যান: ", "GO: ") + e_name,
			COL_GOLD_DEEP if is_here else COL_TEAL,
			COL_CREAM,
			13,
			40
		)
		btn.disabled = is_here
		btn.pressed.connect(func() -> void:
			if gs:
				gs.set_environment(e_id)
			close_deck()
		)
		travel_row.add_child(btn)

	var cur_mood: int = gs.current_mood_index if gs else 1
	var mood_arr := MOOD_BN if (gs and gs.is_bangla()) else MOOD_EN
	for m_idx in range(mood_arr.size()):
		var is_m := m_idx == cur_mood
		var m_btn := _pill_btn(mood_arr[m_idx], COL_GOLD if is_m else COL_TILE, COL_INK if is_m else COL_CREAM, 12, 40)
		m_btn.pressed.connect(func() -> void:
			if gs:
				gs.set_mood(m_idx)
			_rebuild_adda_deck(show_tabletop_games)
		)
		travel_row.add_child(m_btn)

#endregion

#region State & Responsive Helpers

func _set_deck_open(open: bool, use_portrait_cam: bool) -> void:
	if is_instance_valid(_deck_panel):
		_deck_panel.visible = open
	if is_instance_valid(_intro_title_panel):
		_intro_title_panel.visible = (_deck_mode == "start_select")
	if is_instance_valid(_top_hud):
		_top_hud.visible = (_deck_mode != "start_select")

	if is_instance_valid(_player):
		_player.ui_blocks_movement = open
		if use_portrait_cam:
			_player.face_camera_preview()

	if is_instance_valid(_camera):
		_camera.set_dressup_preview(open and use_portrait_cam)

	_update_interact_pill()
	if is_instance_valid(_stand_pill) and is_instance_valid(_player):
		_stand_pill.visible = _player.is_sitting() and _deck_mode != "start_select"


func _clear_deck() -> void:
	if not is_instance_valid(_deck_content):
		return
	for child in _deck_content.get_children():
		child.queue_free()


func _refresh_hud() -> void:
	var gs := _gs()
	if gs == null:
		return
	if is_instance_valid(_player_name_label):
		_player_name_label.text = gs.get_player_display_name()
	if is_instance_valid(_taka_label):
		_taka_label.text = "৳%d" % gs.taka_coins
	if is_instance_valid(_orders_label):
		_orders_label.text = "অর্ডার: %d" % gs.total_items_ordered
	if is_instance_valid(_area_label):
		var env_data: Dictionary = gs.get_environment_data()
		_area_label.text = gs.get_localized_field(env_data, "name")
	if is_instance_valid(_mood_chip):
		_mood_chip.text = MOOD_BN[clampi(gs.current_mood_index, 0, MOOD_BN.size() - 1)]
	if is_instance_valid(_sound_chip):
		_sound_chip.text = "সাউন্ড" if gs.sound_enabled else "মিউট"
	if is_instance_valid(_stand_pill):
		_stand_pill.text = "উঠে দাঁড়ান [Space]"
	if is_instance_valid(_roof_chip):
		_roof_chip.text = "টং রাস্তা" if gs.current_environment == "chhad_adda" else "ছাদ পার্টি"
	if is_instance_valid(_tong_enter_chip):
		_tong_enter_chip.text = "বাইরে যান" if gs.current_environment == "tong_interior" else "টং-এ ঢুকুন"
	if is_instance_valid(_carrom_quick_chip):
		_carrom_quick_chip.text = "ক্যারম"
		_carrom_quick_chip.visible = (gs.current_environment == "tong_interior")
	if is_instance_valid(_ludo_quick_chip):
		_ludo_quick_chip.text = "লুডু"
		_ludo_quick_chip.visible = (gs.current_environment == "chhad_adda")
	if is_instance_valid(_shapludo_quick_chip):
		_shapludo_quick_chip.text = "সাপ-লুডু"
		_shapludo_quick_chip.visible = (gs.current_environment == "chhad_adda")
	if is_instance_valid(_shologuti_quick_chip):
		_shologuti_quick_chip.text = "ষোল গুটি"
		_shologuti_quick_chip.visible = (gs.current_environment == "chhad_adda")
	if is_instance_valid(_chess_quick_chip):
		_chess_quick_chip.text = "দাবা"
		_chess_quick_chip.visible = (gs.current_environment == "chhad_adda")
	if is_instance_valid(_fireworks_quick_chip):
		_fireworks_quick_chip.text = "আতশবাজি"
		_fireworks_quick_chip.visible = (gs.current_environment == "chhad_adda")
	if is_instance_valid(_pond_chip):
		_pond_chip.text = "মাছ ধরুন" if gs.current_environment == "para_pond" else "পুকুর"
	if is_instance_valid(_market_chip):
		var f_cnt: int = gs.caught_fish_inventory.size()
		if gs.current_environment == "fish_market":
			_market_chip.text = "মাছ বিক্রি (%d)" % f_cnt if f_cnt > 0 else "মাছ বিক্রি"
		else:
			_market_chip.text = "মাছের বাজার (%d)" % f_cnt if f_cnt > 0 else "মাছের বাজার"
	if is_instance_valid(_badminton_chip):
		_badminton_chip.text = "খেলা শুরু" if gs.current_environment == "badminton_court" else "ব্যাডমিন্টন"


func _update_interact_pill() -> void:
	if not is_instance_valid(_interact_pill):
		return
	if not _deck_mode.is_empty() or _active_zones.is_empty():
		_interact_pill.visible = false
		return

	var top_zone := _get_nearest_active_zone()
	if is_instance_valid(top_zone):
		_interact_pill.text = top_zone.get_display_prompt()
		_interact_pill.visible = true
	else:
		_interact_pill.visible = false


func _get_nearest_active_zone() -> TongInteractionZone:
	if _active_zones.is_empty():
		return null
	if not is_instance_valid(_player):
		return _active_zones[0]
	var best: TongInteractionZone = null
	var best_d := INF
	for z in _active_zones:
		if not is_instance_valid(z):
			continue
		var d := _player.global_position.distance_squared_to(z.global_position)
		if d < best_d:
			best_d = d
			best = z
	return best


func _on_viewport_resized() -> void:
	var vp := get_viewport().get_visible_rect().size
	if is_instance_valid(_deck_panel):
		var w := clampf(vp.x - 32.0, 310.0, 760.0)
		_deck_panel.custom_minimum_size = Vector2(w, 0.0)
	if is_instance_valid(_area_label):
		_area_label.visible = vp.x >= 780.0


func _on_interact_pill_pressed() -> void:
	var zone := _get_nearest_active_zone()
	if is_instance_valid(zone):
		zone.trigger_interaction(_player)


func _on_stand_up_pressed() -> void:
	if is_instance_valid(_player):
		_player.stand_up()


func _on_cycle_mood_pressed() -> void:
	var gs := _gs()
	if gs:
		gs.set_mood((gs.current_mood_index + 1) % 3)


func _on_toggle_sound_pressed() -> void:
	var gs := _gs()
	if gs:
		gs.set_sound_enabled(not gs.sound_enabled)


func _on_toggle_lang_pressed() -> void:
	var gs := _gs()
	if gs:
		gs.set_language("en" if gs.is_bangla() else "bn")


func _on_toggle_rooftop_pressed() -> void:
	var gs := _gs()
	if gs:
		if gs.current_environment == "chhad_adda":
			gs.set_environment("para_tong")
		else:
			gs.set_environment("chhad_adda")


func _on_toggle_tong_interior_pressed() -> void:
	var gs := _gs()
	if gs:
		if gs.current_environment == "tong_interior":
			gs.set_environment("para_tong")
		else:
			gs.set_environment("tong_interior")


func _on_toggle_pond_pressed() -> void:
	var gs := _gs()
	if gs == null:
		return
	if gs.current_environment == "para_pond":
		start_fishing_3d()
	else:
		gs.set_environment("para_pond")


func _on_toggle_badminton_pressed() -> void:
	var gs := _gs()
	if gs == null:
		return
	if gs.current_environment == "badminton_court":
		start_badminton_3d()
	else:
		gs.set_environment("badminton_court")


func _on_toggle_market_pressed() -> void:
	var gs := _gs()
	if gs == null:
		return
	if gs.current_environment == "fish_market":
		open_fish_market()
	else:
		gs.set_environment("fish_market")


func _on_fireworks_open_shop() -> void:
	var gs := _gs()
	if gs:
		gs.set_environment("para_tong")
	open_mudir_shop()


#region Initial Cinematic Gameplay Guide Tour

func _start_guided_tour() -> void:
	_tour_active = true
	_tour_step = 0
	if is_instance_valid(_player):
		_player.ui_blocks_movement = true
	if is_instance_valid(_tour_panel):
		_tour_panel.visible = true
	_apply_tour_step()


func _advance_guided_tour() -> void:
	_tour_step += 1
	if _tour_step >= 4:
		_end_guided_tour()
	else:
		_apply_tour_step()


func _end_guided_tour() -> void:
	_tour_active = false
	if is_instance_valid(_tour_panel):
		_tour_panel.visible = false
	if is_instance_valid(_player):
		_player.ui_blocks_movement = false
	if is_instance_valid(_camera):
		_camera.clear_custom_camera_pose()
	_refresh_hud()


func _apply_tour_step() -> void:
	var stops := [
		{
			"cam_pos": Vector3(-1.2, 2.7, 5.8),
			"look": Vector3(-1.4, 1.3, 0.0),
			"title_bn": "ধাপ ১/৪: হাঁটা, ক্যামেরা ঘোরানো ও বল্টু মামার চায়ের টং",
			"body_bn": "হাঁটতে W/A/S/D (বা তীর চিহ্ন) ব্যবহার করুন। চারপাশ দেখতে মাউসের ডান বাটন চেপে ঘোরান অথবা Q / C চাপুন! টং-এ চা, সিঙ্গারা ও আমের জুস অর্ডার দিন, আর 'টং-এ ঢুকুন' চেপে ক্যারম খেলুন!",
		},
		{
			"cam_pos": Vector3(0.4, 9.8, 3.2),
			"look": Vector3(0.0, 6.8, -3.5),
			"title_bn": "ধাপ ২/৪: ছাদ পার্টি, আতশবাজি, বারবিকিউ ও বোর্ড খেলা",
			"body_bn": "উপরের 'ছাদ পার্টি' বাটনে চাপুন! মুদির দোকান থেকে আতশবাজি কিনে ছাদের মঞ্চ থেকে আকাশে ওড়ান, গরম বারবিকিউ কাবাব খান, আর বন্ধুদের সাথে লুডু, সাপ-লুডু, ষোল গুটি ও দাবা খেলুন!",
		},
		{
			"cam_pos": Vector3(13.2, 3.4, 6.2),
			"look": Vector3(18.8, 0.3, 2.2),
			"title_bn": "ধাপ ৩/৪: পাড়ার নীল জলের পুকুর ও মাছের বাজার!",
			"body_bn": "পুকুর ঘাটে বড়শি ফেলে রুই, কাতলা ও পদ্মার ইলিশ ধরুন! এরপর পাশেই 'মাছের বাজার'-এ গিয়ে প্রতিবেশীদের সাথে দরদাম করে টাটকা মাছ বিক্রি করে টাকা আয় করুন!",
		},
		{
			"cam_pos": Vector3(-18.5, 4.4, 9.6),
			"look": Vector3(-18.5, 1.0, 2.0),
			"title_bn": "ধাপ ৪/৪: ব্যাডমিন্টন কোর্ট ও প্রতিবেশীদের আমন্ত্রণ",
			"body_bn": "পশ্চিমের ব্যাডমিন্টন কোর্টে তানভীরের সাথে স্ম্যাশ ও ড্রপ শট খেলুন! উপরের 'বিকেল/সন্ধ্যা/শীতের কুয়াশা' বাটন দিয়ে দিন-রাত ও রাস্তার বাতি বদলাতে পারবেন।",
		},
	]
	var st: Dictionary = stops[_tour_step]
	if is_instance_valid(_camera):
		_camera.set_custom_camera_pose(st["cam_pos"], st["look"], 54.0)
	_tour_title.text = st["title_bn"]
	_tour_body.text = st["body_bn"]
	_tour_skip_btn.text = "স্কিপ করুন"
	_tour_next_btn.text = "খেলা শুরু করুন ▶" if _tour_step == 3 else "পরবর্তী ▶"

#endregion

#endregion

#region Visual Game Card & Style Helpers

func _make_horizontal_scroll() -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(0.0, 118.0)
	return sc


func _make_game_tile(
	title: String,
	subtitle: String,
	cta_text: String,
	ribbon_color: Color,
	highlighted: bool,
	min_w: float,
	on_press: Callable,
	disabled: bool = false
) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(min_w, 112.0)
	var border := COL_GOLD if highlighted else ribbon_color.lightened(0.25)
	card.add_theme_stylebox_override("panel", _box_style(COL_TILE, border, 14, 10, 8))

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	card.add_child(v)

	var ribbon := ColorRect.new()
	ribbon.custom_minimum_size = Vector2(0.0, 8.0)
	ribbon.color = ribbon_color
	v.add_child(ribbon)

	v.add_child(_lbl(title, 15, COL_CREAM))

	var s := _lbl(subtitle, 11, COL_MUTED)
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(s)

	var cta := _pill_btn(
		cta_text,
		COL_GOLD if not highlighted else COL_TEAL,
		COL_INK if not highlighted else COL_CREAM,
		12,
		34
	)
	cta.disabled = disabled
	cta.pressed.connect(on_press)
	v.add_child(cta)
	return card


func _box_style(bg: Color, border: Color, radius: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


func _lbl(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _pill_btn(text: String, bg: Color, text_col: Color, font_size: int, min_h: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0.0, float(min_h))
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", text_col)
	b.add_theme_color_override("font_hover_color", text_col)
	b.add_theme_color_override("font_pressed_color", text_col)
	b.add_theme_stylebox_override("normal", _box_style(bg, bg.lightened(0.25), 14, 12, 6))
	b.add_theme_stylebox_override("hover", _box_style(bg.lightened(0.12), COL_GOLD, 14, 12, 6))
	b.add_theme_stylebox_override("pressed", _box_style(bg.darkened(0.10), COL_GOLD, 14, 12, 6))
	b.add_theme_stylebox_override("disabled", _box_style(Color(0.20, 0.23, 0.24, 0.75), Color(0.32, 0.35, 0.36), 14, 12, 6))
	return b


func _card_btn(text: String, bg: Color, border: Color, text_col: Color, font_size: int, min_h: int) -> Button:
	var b := _pill_btn(text, bg, text_col, font_size, min_h)
	b.add_theme_stylebox_override("normal", _box_style(bg, border, 14, 14, 6))
	return b


func _find_node_with_method(node: Node, method_name: String) -> Node:
	if node.has_method(method_name):
		return node
	for child in node.get_children():
		var found := _find_node_with_method(child, method_name)
		if found != null:
			return found
	return null

#endregion
