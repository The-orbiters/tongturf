class_name FishMarketController
extends Node3D
## Bangladeshi Neighborhood Fish Selling Marketplace ("পাড়ার মাছের বাজার")
## where players sell fish caught from the Para Pond while neighbors walk up
## and bargain over the price in pure Bangla!

signal market_closed
signal go_to_pond_requested

const MARKET_POS := Vector3(10.8, 0.03, 6.35)
const SELLER_STAND_POS := Vector3(10.8, 0.05, 7.05)
const BUYER_FRONT_POS := Vector3(10.8, 0.05, 5.10)
const BUYER_SPAWN_POS := Vector3(7.6, 0.05, 4.95)
const BUYER_LEAVE_POS := Vector3(13.2, 0.05, 4.95)

const BUYER_PROFILES: Array[Dictionary] = [
	{ "name": "মিষ্টি রিনা খালা", "gender": "female", "outfit": "peacock_teal_sharee", "skin": 1, "patience": 3, "generosity": 1.15 },
	{ "name": "শীতের রফিক চাচা", "gender": "male", "outfit": "kolkata_shawl", "skin": 3, "patience": 2, "generosity": 1.05 },
	{ "name": "জামদানি মিতা আপু", "gender": "female", "outfit": "jamdani_sharee", "skin": 2, "patience": 3, "generosity": 1.22 },
	{ "name": "বাজপাখি রাশেদ", "gender": "male", "outfit": "sylhet_maroon_panjabi", "skin": 0, "patience": 2, "generosity": 1.12 },
	{ "name": "আড্ডাবাজ নুসরাত", "gender": "female", "outfit": "mint_coral_kameez", "skin": 0, "patience": 3, "generosity": 1.18 },
]

const COL_GLASS := Color(0.06, 0.10, 0.14, 0.92)
const COL_TILE := Color(0.11, 0.17, 0.20, 0.95)
const COL_GOLD := Color(0.95, 0.74, 0.22, 1.0)
const COL_TEAL := Color(0.08, 0.48, 0.42, 1.0)
const COL_CRIMSON := Color(0.78, 0.16, 0.24, 1.0)
const COL_CREAM := Color(0.98, 0.95, 0.86, 1.0)
const COL_INK := Color(0.07, 0.08, 0.09, 1.0)

var is_open: bool = false
var _player: ParaPlayer
var _camera: FollowCamera
var _rng := RandomNumberGenerator.new()

# Stall & Live Buyer Nodes
var _stall_light: OmniLight3D
var _stall_bulb_mat: StandardMaterial3D
var _display_fish_node: Node3D
var _buyer_node: Node3D
var _buyer_rig: Dictionary = {}
var _buyer_state: String = "none" # "none", "waiting_next", "walking_in", "arrived_pause", "bargaining", "thinking", "finishing_line", "walking_out", "exiting_no_fish"
var _buyer_profile: Dictionary = {}
var _buyer_idx: int = 0

# Bargaining & Natural Voice Pacing State
var _selected_fish_idx: int = 0
var _current_bid: int = 0
var _buyer_max_price: int = 0
var _patience_left: int = 2
var _bargain_round: int = 0
var _phase_timer: float = 0.0
var _voice_pause_timer: float = 0.0
var _pending_no_fish_after_buyer: bool = false

# Pure-Bangla Marketplace HUD
var _hud: CanvasLayer
var _buyer_name_lbl: Label
var _dialogue_lbl: Label
var _fish_info_lbl: Label
var _bid_lbl: Label
var _fish_list_row: HBoxContainer
var _btn_sell: Button
var _btn_bargain: Button
var _btn_next_buyer: Button
var _btn_pond: Button


func _ready() -> void:
	_rng.randomize()
	_build_market_stall_3d()
	_build_hud()
	_hud.visible = false
	var gs := get_node_or_null("/root/GameState")
	if gs:
		if gs.has_signal("mood_changed"):
			gs.mood_changed.connect(_apply_time_of_day_light)
		_apply_time_of_day_light(int(gs.current_mood_index))


func open_market() -> void:
	_resolve_refs()
	is_open = true
	_hud.visible = true
	_selected_fish_idx = 0

	if is_instance_valid(_player):
		_player.teleport_to(SELLER_STAND_POS)
		_player.rotation.y = PI # Face North (-Z) behind the fish counter!
		_player.ui_blocks_movement = true

	if is_instance_valid(_camera):
		# Warm bazaar framing showing player behind fish trays + approaching buyer across counter!
		_camera.set_custom_camera_pose(
			Vector3(MARKET_POS.x + 2.35, 2.25, MARKET_POS.z - 2.35),
			Vector3(MARKET_POS.x, 1.15, MARKET_POS.z - 0.10),
			50.0
		)

	_refresh_fish_list()
	_pending_no_fish_after_buyer = false
	_voice_pause_timer = 0.0

	var gs := get_node_or_null("/root/GameState")
	var inv: Array = gs.caught_fish_inventory if gs else []
	if inv.is_empty():
		_trigger_no_fish_exit()
	else:
		_summon_next_buyer()


func close_market() -> void:
	is_open = false
	_hud.visible = false
	_pending_no_fish_after_buyer = false
	_clear_buyer()
	if is_instance_valid(_player):
		_player.ui_blocks_movement = false
	if is_instance_valid(_camera):
		_camera.clear_custom_camera_pose()
	market_closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		close_market()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not is_open:
		return

	if _voice_pause_timer > 0.0:
		_voice_pause_timer = maxf(0.0, _voice_pause_timer - delta)
		if _voice_pause_timer <= 0.0 and _buyer_state == "bargaining":
			_update_action_buttons()

	if _buyer_state == "exiting_no_fish":
		_phase_timer -= delta
		if _phase_timer <= 0.0 and not _is_any_voice_playing():
			var gs := get_node_or_null("/root/GameState")
			if gs and gs.has_signal("toast_requested"):
				gs.toast_requested.emit("আর মাছ নেই বিক্রির জন্য, পুকুর থেকে ধরে আনি!", false)
			close_market()
		return

	if _buyer_state == "waiting_next":
		if _is_any_voice_playing():
			return
		_phase_timer -= delta
		if _phase_timer <= 0.0:
			var gs := get_node_or_null("/root/GameState")
			var inv: Array = gs.caught_fish_inventory if gs else []
			if inv.is_empty():
				_trigger_no_fish_exit()
			else:
				_summon_next_buyer()
		return

	if not is_instance_valid(_buyer_node):
		return

	var ap := _buyer_rig.get("anim_player", null) as AnimationPlayer
	match _buyer_state:
		"walking_in":
			var diff := BUYER_FRONT_POS - _buyer_node.position
			diff.y = 0.0
			if diff.length() < 0.14:
				_buyer_node.position = BUYER_FRONT_POS
				_buyer_node.rotation.y = 0.0 # Face South (+Z) directly toward the fish stall & player!
				if is_instance_valid(ap) and ap.has_animation("Idle"):
					ap.play("Idle", 0.2)
				# Natural brief pause after arriving before speaking offer
				_buyer_state = "arrived_pause"
				_phase_timer = 0.65
				_buyer_name_lbl.text = "ক্রেতা: %s" % String(_buyer_profile["name"])
				_dialogue_lbl.text = "%s মাছগুলো ভালো করে দেখছেন..." % String(_buyer_profile["name"])
				_update_action_buttons()
			else:
				var dir := diff.normalized()
				_buyer_node.position += dir * 2.15 * delta
				_buyer_node.rotation.y = lerp_angle(_buyer_node.rotation.y, atan2(dir.x, dir.z), clampf(delta * 7.0, 0.0, 1.0))
				if is_instance_valid(ap) and ap.current_animation != "Walk" and ap.has_animation("Walk"):
					ap.play("Walk", 0.15)
		"arrived_pause":
			if _is_any_voice_playing():
				return
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_buyer_state = "bargaining"
				_start_buyer_offer()
		"thinking":
			if _is_any_voice_playing():
				return
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_resolve_bargain_reply()
		"finishing_line":
			# Wait cleanly until buyer finishes speaking before walking away!
			if _is_any_voice_playing():
				return
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_buyer_state = "walking_out"
				_update_action_buttons()
		"walking_out":
			var diff := BUYER_LEAVE_POS - _buyer_node.position
			diff.y = 0.0
			if diff.length() < 0.25:
				_clear_buyer()
				if _pending_no_fish_after_buyer:
					_pending_no_fish_after_buyer = false
					_trigger_no_fish_exit()
				else:
					# Short natural breathing pause before the next customer arrives!
					_buyer_state = "waiting_next"
					_phase_timer = 1.15
					_buyer_name_lbl.text = "পাড়ার মাছের বাজার"
					_dialogue_lbl.text = "একটু অপেক্ষা করুন — পরের ক্রেতা দোকানের দিকে আসছেন..."
					_bid_lbl.text = "পরের ক্রেতার অপেক্ষায়..."
					_update_action_buttons()
			else:
				var dir := diff.normalized()
				_buyer_node.position += dir * 2.35 * delta
				_buyer_node.rotation.y = lerp_angle(_buyer_node.rotation.y, atan2(dir.x, dir.z), clampf(delta * 7.0, 0.0, 1.0))
				if is_instance_valid(ap) and ap.current_animation != "Walk" and ap.has_animation("Walk"):
					ap.play("Walk", 0.15)


#region Buyer Spawning & Bargaining Logic

func _trigger_no_fish_exit() -> void:
	_clear_buyer()
	_buyer_state = "exiting_no_fish"
	_current_bid = 0
	_phase_timer = 1.15 # Waits until voice clip completes + short beat before closing shop
	_buyer_name_lbl.text = "মাছের ডালা খালি!"
	_dialogue_lbl.text = "\"আর মাছ নেই বিক্রির জন্য, পুকুর থেকে ধরে আনি!\""
	_bid_lbl.text = "দোকান থেকে বের হয়ে পুকুরে যাচ্ছি..."
	_play_no_fish_voice()
	_update_action_buttons()

func _summon_next_buyer() -> void:
	_clear_buyer()
	var gs := get_node_or_null("/root/GameState")
	var inv: Array = gs.caught_fish_inventory if gs else []

	_buyer_profile = BUYER_PROFILES[_buyer_idx % BUYER_PROFILES.size()]
	_buyer_idx += 1

	_buyer_node = Node3D.new()
	_buyer_node.name = "MarketBuyerNPC"
	_buyer_node.position = BUYER_SPAWN_POS
	add_child(_buyer_node)
	_buyer_rig = ParaCharacterAppearance.build_character(
		_buyer_node,
		String(_buyer_profile["gender"]),
		String(_buyer_profile["outfit"]),
		int(_buyer_profile["skin"]),
		false,
		false
	)

	_buyer_state = "walking_in"
	_buyer_name_lbl.text = "%s আসছেন..." % String(_buyer_profile["name"])
	if inv.is_empty():
		_dialogue_lbl.text = "আপনার বালতিতে এখন কোনো মাছ নেই! পুকুরে গিয়ে তাজা মাছ ধরে আনুন।"
		_bid_lbl.text = "বিক্রির জন্য মাছ নেই"
	else:
		_dialogue_lbl.text = "প্রতিবেশী ক্রেতা মাছের দোকানের দিকে আসছেন..."
		_bid_lbl.text = "দরদাম শুরু হচ্ছে..."
	_update_action_buttons()


func _start_buyer_offer() -> void:
	var gs := get_node_or_null("/root/GameState")
	var inv: Array = gs.caught_fish_inventory if gs else []
	_buyer_name_lbl.text = "ক্রেতা: %s" % String(_buyer_profile["name"])

	if inv.is_empty():
		_dialogue_lbl.text = "\"আরে ভাই, তোমার ডালা তো খালি! পুকুর থেকে তাজা রুই-ইলিশ ধরে আনো, আমি কিনবো!\""
		_bid_lbl.text = "বালতি খালি — পুকুরে গিয়ে মাছ ধরুন!"
		_current_bid = 0
		_update_action_buttons()
		return

	_selected_fish_idx = clampi(_selected_fish_idx, 0, inv.size() - 1)
	var fish: Dictionary = inv[_selected_fish_idx]
	var base_p: int = int(fish.get("base_price", 100))
	var gen: float = float(_buyer_profile.get("generosity", 1.1))

	_current_bid = int(round(float(base_p) * _rng.randf_range(0.68, 0.80)))
	_buyer_max_price = int(round(float(base_p) * gen * _rng.randf_range(1.05, 1.25)))
	_patience_left = int(_buyer_profile.get("patience", 2))
	_bargain_round = 0

	_update_display_fish_visual(fish)
	var is_fem := (String(_buyer_profile["gender"]) == "female")
	if is_fem:
		_dialogue_lbl.text = "\"মাছটা তো দারুণ তাজা লাগছে! কম দামে দাও না ভাই, নিচ্ছি!\""
	else:
		_dialogue_lbl.text = "\"চমৎকার! পুকুরের তাজা মাছ দেখছি! কম দামে দেবে নাকি ভাই?\""
	_bid_lbl.text = "%.1f কেজি %s  •  ক্রেতার প্রস্তাব: ৳%d  (বাজার দর ~৳%d)" % [float(fish["weight_kg"]), String(fish["name_bn"]), _current_bid, base_p]
	_voice_pause_timer = 1.65
	_play_market_voice(String(_buyer_profile["gender"]), "offer")
	_update_action_buttons()


func _on_bargain_pressed() -> void:
	if _buyer_state != "bargaining" or _voice_pause_timer > 0.0 or _is_any_voice_playing():
		return
	var gs := get_node_or_null("/root/GameState")
	var inv: Array = gs.caught_fish_inventory if gs else []
	if inv.is_empty():
		_trigger_no_fish_exit()
		return

	# Player speaks their bargaining counter-offer first; buyer listens & thinks before replying!
	_buyer_state = "thinking"
	_phase_timer = 0.70
	_dialogue_lbl.text = "আপনি: \"পুকুরের তাজা মাছ, দামটা আরেকটু বাড়িয়ে দিন!\""
	_play_seller_bargain_voice()
	_update_action_buttons()


func _resolve_bargain_reply() -> void:
	var gs := get_node_or_null("/root/GameState")
	var inv: Array = gs.caught_fish_inventory if gs else []
	if inv.is_empty():
		_trigger_no_fish_exit()
		return

	_bargain_round += 1
	var ask_bump := _rng.randi_range(14, 24)
	var desired := _current_bid + ask_bump
	var is_fem := (String(_buyer_profile["gender"]) == "female")

	if _patience_left <= 0 or desired > _buyer_max_price + 18:
		# Buyer feels price is too high, speaks exact matching line, then walks away!
		if is_fem:
			_dialogue_lbl.text = "\"এত বেশি দামে তো নেওয়া যাবে না! থাক, আমি অন্য দোকান দেখে আসি!\""
		else:
			_dialogue_lbl.text = "\"ওরে বাবা, এত বেশি দাম! থাক ভাই, আমি পরে আবার আসবো!\""
		_bid_lbl.text = "%s চলে যাচ্ছেন..." % String(_buyer_profile["name"])
		_play_market_voice(String(_buyer_profile["gender"]), "walk")
		_buyer_state = "finishing_line"
		_phase_timer = 0.75
		_update_action_buttons()
		return

	_patience_left -= 1
	_current_bid = mini(desired, _buyer_max_price)
	var fish: Dictionary = inv[_selected_fish_idx]
	var base_p: int = int(fish.get("base_price", 100))
	_buyer_state = "bargaining"
	if is_fem:
		_dialogue_lbl.text = "\"আচ্ছা ঠিক আছে, আরেকটু বেশি দিচ্ছি! এবার রাজি হয়ে দিয়ে দাও!\""
	else:
		_dialogue_lbl.text = "\"আচ্ছা ঠিক আছে, তোমার কথা রাখলাম! দাম বাড়িয়ে দিচ্ছি, এবার দিয়ে দাও!\""
	_bid_lbl.text = "%.1f কেজি %s  •  ক্রেতার নতুন দাম: ৳%d  (বাজার দর ~৳%d)" % [float(fish["weight_kg"]), String(fish["name_bn"]), _current_bid, base_p]
	_voice_pause_timer = 1.65
	_play_market_voice(String(_buyer_profile["gender"]), "raise")
	_update_action_buttons()


func _on_sell_pressed() -> void:
	if _buyer_state != "bargaining" or _current_bid <= 0 or _voice_pause_timer > 0.0:
		return
	var gs := get_node_or_null("/root/GameState")
	if gs == null or gs.caught_fish_inventory.is_empty():
		_trigger_no_fish_exit()
		return

	var sold: Dictionary = gs.sell_caught_fish(_selected_fish_idx, _current_bid)
	if sold.is_empty():
		return

	var is_fem := (String(_buyer_profile["gender"]) == "female")
	if is_fem:
		_dialogue_lbl.text = "\"খুব ভালো মাছ পেলাম! আজকে দুপুরে মজার রান্না হবে, ধন্যবাদ!\""
	else:
		_dialogue_lbl.text = "\"দারুণ মাছ পেলাম! আজকে বাসায় মজার মাছ ভাজা হবে, ধন্যবাদ ভাই!\""
	_bid_lbl.text = "%s বিক্রি সম্পন্ন! (+৳%d আয় হলো)" % [String(sold.get("name_bn", "মাছ")), _current_bid]
	_play_market_voice(String(_buyer_profile["gender"]), "deal")
	_pending_no_fish_after_buyer = gs.caught_fish_inventory.is_empty()
	_buyer_state = "finishing_line"
	_phase_timer = 0.85
	_refresh_fish_list()
	_update_action_buttons()


func _on_next_buyer_pressed() -> void:
	if _buyer_state == "bargaining" and not _is_any_voice_playing():
		_dialogue_lbl.text = "পরের প্রতিবেশী ক্রেতাকে ডাকা হচ্ছে..."
		_buyer_state = "walking_out"
		_update_action_buttons()


func _clear_buyer() -> void:
	if is_instance_valid(_buyer_node):
		_buyer_node.queue_free()
		_buyer_node = null
	_buyer_rig.clear()
	_buyer_state = "none"

#endregion

#region 3D Fish Marketplace Stall Architecture

func _build_market_stall_3d() -> void:
	var stall := Node3D.new()
	stall.name = "ParaFishMarketplace"
	stall.position = MARKET_POS
	add_child(stall)

	var wood_m := _mat(Color(0.42, 0.27, 0.14), 0.84)
	var bamboo_m := _mat(Color(0.54, 0.42, 0.22), 0.82)
	var tarp_blue := _mat(Color(0.10, 0.42, 0.72), 0.78)
	var tarp_gold := _mat(Color(0.95, 0.76, 0.18), 0.78)
	var steel_m := _mat(Color(0.76, 0.80, 0.84), 0.30, 0.72)
	var ice_m := _mat(Color(0.86, 0.96, 1.00), 0.18)
	var brass_m := _mat(Color(0.88, 0.70, 0.24), 0.32, 0.76)

	# Solid wooden fish vendor counter facing North (-Z toward Goli Road)
	_add_static_box(stall, "FishCounter", Vector3(3.10, 0.86, 0.86), Vector3(0.0, 0.43, 0.0), wood_m)
	_add_visual_box(stall, "CounterTopTrim", Vector3(3.22, 0.06, 0.96), Vector3(0.0, 0.87, 0.0), _mat(Color(0.56, 0.38, 0.20), 0.72))

	# 4 Bamboo Canopy Posts + Striped Blue-Gold Bazaar Tarp Awning!
	for px in [-1.52, 1.52]:
		for pz in [-0.42, 0.65]:
			_add_cyl(stall, 0.042, 0.048, 2.55, Vector3(px, 1.28, pz), Vector3.ZERO, bamboo_m)
	for si in range(5):
		var sx := -1.36 + float(si) * 0.68
		var tm := tarp_blue if (si % 2 == 0) else tarp_gold
		var roof_s := _add_visual_box(stall, "Tarp_%d" % si, Vector3(0.68, 0.05, 1.85), Vector3(sx, 2.52, 0.05), tm)
		roof_s.rotation_degrees.x = -10.0

	# Two Round Galvanized Fish Trays (মাছের ডালা) packed with sparkling ice & silver fishes!
	var fish_pack: PackedScene = load("res://models/deshi_fish_rui.glb") if ResourceLoader.exists("res://models/deshi_fish_rui.glb") else null
	for tx in [-0.72, 0.72]:
		_add_cyl(stall, 0.44, 0.36, 0.12, Vector3(tx, 0.95, -0.02), Vector3.ZERO, steel_m)
		_add_cyl(stall, 0.40, 0.38, 0.05, Vector3(tx, 0.99, -0.02), Vector3.ZERO, ice_m)
		if fish_pack != null:
			for fi in range(3):
				var fm := fish_pack.instantiate() as Node3D
				fm.position = Vector3(tx + float(fi - 1) * 0.16, 1.04, -0.02 + float(fi % 2) * 0.10)
				fm.rotation_degrees = Vector3(0.0, 70.0 + float(fi) * 28.0, 90.0)
				fm.scale = Vector3.ONE * 0.82
				stall.add_child(fm)

	# Central Hanging Brass Weighing Scale (দাঁড়িপাল্লা) + active fish display node!
	_add_cyl(stall, 0.012, 0.012, 0.72, Vector3(0.0, 2.15, -0.08), Vector3.ZERO, brass_m)
	_add_visual_box(stall, "ScaleBeam", Vector3(0.52, 0.022, 0.022), Vector3(0.0, 1.82, -0.08), brass_m)
	for sx in [-0.22, 0.22]:
		_add_cyl(stall, 0.004, 0.004, 0.34, Vector3(sx, 1.65, -0.08), Vector3.ZERO, brass_m)
		_add_cyl(stall, 0.14, 0.10, 0.03, Vector3(sx, 1.48, -0.08), Vector3.ZERO, brass_m)

	_display_fish_node = Node3D.new()
	_display_fish_node.position = Vector3(0.0, 1.04, -0.08)
	stall.add_child(_display_fish_node)

	# Warm Bazaar Bulb (automatically turns OFF in daytime!)
	_stall_bulb_mat = StandardMaterial3D.new()
	_stall_bulb_mat.albedo_color = Color(1.0, 0.92, 0.68)
	_stall_bulb_mat.emission_enabled = true
	_stall_bulb_mat.emission = Color(1.0, 0.74, 0.34)
	_stall_bulb_mat.emission_energy_multiplier = 3.6
	var b_mi := MeshInstance3D.new()
	var bs := SphereMesh.new()
	bs.radius = 0.075
	bs.height = 0.15
	b_mi.mesh = bs
	b_mi.material_override = _stall_bulb_mat
	b_mi.position = Vector3(0.0, 2.34, -0.15)
	stall.add_child(b_mi)

	_stall_light = OmniLight3D.new()
	_stall_light.position = Vector3(0.0, 2.18, -0.25)
	_stall_light.light_color = Color(1.0, 0.80, 0.44)
	_stall_light.light_energy = 2.0
	_stall_light.omni_range = 8.0
	_stall_light.shadow_enabled = false
	stall.add_child(_stall_light)

	# Pure Bangla Marketplace Signboard facing North (-Z toward Goli Road!)
	_add_visual_box(stall, "SignBg", Vector3(2.85, 0.68, 0.07), Vector3(0.0, 2.86, -0.45), _mat(Color(0.06, 0.32, 0.50), 0.55))
	var slbl := Label3D.new()
	if ResourceLoader.exists("res://fonts/KohinoorBangla.ttc"):
		slbl.font = load("res://fonts/KohinoorBangla.ttc")
	slbl.text = "পাড়ার মাছের বাজার\nপুকুরের টাটকা মাছ দরদাম করে বিক্রি করুন"
	slbl.position = Vector3(0.0, 2.86, -0.50)
	slbl.rotation_degrees.y = 180.0
	slbl.font_size = 30
	slbl.pixel_size = 0.0038
	slbl.shaded = false
	slbl.modulate = Color(1.0, 0.92, 0.40)
	slbl.outline_size = 6
	slbl.outline_modulate = Color(0.04, 0.07, 0.10)
	stall.add_child(slbl)


func _update_display_fish_visual(fish: Dictionary) -> void:
	if not is_instance_valid(_display_fish_node):
		return
	for c in _display_fish_node.get_children():
		c.queue_free()
	if ResourceLoader.exists("res://models/deshi_fish_rui.glb"):
		var fp := load("res://models/deshi_fish_rui.glb") as PackedScene
		if fp != null:
			var fm := fp.instantiate() as Node3D
			fm.scale = Vector3.ONE * 1.15
			fm.rotation_degrees = Vector3(0.0, 90.0, 90.0)
			_display_fish_node.add_child(fm)
			_tint_node(fm, fish.get("color", Color.WHITE))


func _apply_time_of_day_light(mood_idx: int) -> void:
	var is_day := (mood_idx == 0)
	if is_instance_valid(_stall_light):
		_stall_light.visible = not is_day
		_stall_light.light_energy = 0.0 if is_day else (2.1 if mood_idx == 1 else 2.8)
	if is_instance_valid(_stall_bulb_mat):
		_stall_bulb_mat.emission_energy_multiplier = 0.0 if is_day else (3.6 if mood_idx == 1 else 5.2)

#endregion

#region Pure-Bangla Bargaining HUD

func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 34
	add_child(_hud)

	var anchor := MarginContainer.new()
	anchor.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	anchor.grow_vertical = Control.GROW_DIRECTION_BEGIN
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_theme_constant_override("margin_bottom", 16)
	anchor.add_theme_constant_override("margin_left", 16)
	anchor.add_theme_constant_override("margin_right", 16)
	_hud.add_child(anchor)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560.0, 0.0)
	var st := StyleBoxFlat.new()
	st.bg_color = COL_GLASS
	st.border_color = COL_GOLD
	st.set_border_width_all(2)
	st.set_corner_radius_all(18)
	st.content_margin_left = 18
	st.content_margin_right = 18
	st.content_margin_top = 12
	st.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", st)
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	panel.add_child(v)

	var top_r := HBoxContainer.new()
	v.add_child(top_r)

	_buyer_name_lbl = _lbl("পাড়ার মাছের বাজার • মাছ বিক্রি ও দরদাম", 17, COL_GOLD)
	_buyer_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_r.add_child(_buyer_name_lbl)

	var close_b := _mk_btn("বাজার ছাড়ুন", COL_CRIMSON, COL_CREAM, 12, 34)
	close_b.pressed.connect(close_market)
	top_r.add_child(close_b)

	_dialogue_lbl = _lbl("", 14, COL_CREAM)
	_dialogue_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_dialogue_lbl)

	_bid_lbl = _lbl("", 15, Color(0.45, 0.96, 0.65))
	v.add_child(_bid_lbl)

	_fish_info_lbl = _lbl("আপনার বালতির মাছ (বিক্রির জন্য বাছাই করুন):", 12, Color(0.78, 0.86, 0.88))
	v.add_child(_fish_info_lbl)

	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0.0, 44.0)
	v.add_child(sc)

	_fish_list_row = HBoxContainer.new()
	_fish_list_row.add_theme_constant_override("separation", 8)
	sc.add_child(_fish_list_row)

	var act_row := HBoxContainer.new()
	act_row.alignment = BoxContainer.ALIGNMENT_CENTER
	act_row.add_theme_constant_override("separation", 8)
	v.add_child(act_row)

	_btn_bargain = _mk_btn("দরদাম করুন (দাম বাড়ান)", COL_GOLD, COL_INK, 14, 42)
	_btn_bargain.pressed.connect(_on_bargain_pressed)
	act_row.add_child(_btn_bargain)

	_btn_sell = _mk_btn("মাছ বিক্রি করুন", COL_TEAL, COL_CREAM, 14, 42)
	_btn_sell.pressed.connect(_on_sell_pressed)
	act_row.add_child(_btn_sell)

	_btn_next_buyer = _mk_btn("পরের ক্রেতা", COL_TILE, COL_CREAM, 13, 42)
	_btn_next_buyer.pressed.connect(_on_next_buyer_pressed)
	act_row.add_child(_btn_next_buyer)

	_btn_pond = _mk_btn("পুকুরে মাছ ধরুন", Color(0.10, 0.44, 0.68), COL_CREAM, 13, 42)
	_btn_pond.pressed.connect(func() -> void:
		close_market()
		go_to_pond_requested.emit()
	)
	act_row.add_child(_btn_pond)


func _refresh_fish_list() -> void:
	if not is_instance_valid(_fish_list_row):
		return
	for c in _fish_list_row.get_children():
		c.queue_free()

	var gs := get_node_or_null("/root/GameState")
	var inv: Array = gs.caught_fish_inventory if gs else []
	_fish_info_lbl.text = "আপনার বালতিতে মাছ আছে: %dটি" % inv.size()

	if inv.is_empty():
		var empty_l := _lbl("কোনো মাছ ধরা নেই — পুকুরে গিয়ে রুই, কাতলা ও ইলিশ ধরে আনুন!", 13, COL_GOLD)
		_fish_list_row.add_child(empty_l)
		return

	_selected_fish_idx = clampi(_selected_fish_idx, 0, inv.size() - 1)
	for i in range(inv.size()):
		var f: Dictionary = inv[i]
		var is_sel := (i == _selected_fish_idx)
		var txt := "%.1f কেজি %s (~৳%d)" % [float(f["weight_kg"]), String(f["name_bn"]), int(f["base_price"])]
		var btn := _mk_btn(txt, COL_GOLD if is_sel else COL_TILE, COL_INK if is_sel else COL_CREAM, 12, 36)
		var idx_copy := i
		btn.pressed.connect(func() -> void:
			if _buyer_state == "exiting_no_fish":
				return
			_selected_fish_idx = idx_copy
			_refresh_fish_list()
			if _buyer_state == "bargaining":
				_buyer_state = "arrived_pause"
				_phase_timer = 0.45
				_dialogue_lbl.text = "%s নতুন মাছটি দেখছেন..." % String(_buyer_profile["name"])
				_update_action_buttons()
		)
		_fish_list_row.add_child(btn)


func _update_action_buttons() -> void:
	var gs := get_node_or_null("/root/GameState")
	var inv: Array = gs.caught_fish_inventory if gs else []
	var has_fish: bool = not inv.is_empty()
	var can_act: bool = (_buyer_state == "bargaining" and has_fish and _current_bid > 0 and _voice_pause_timer <= 0.0)
	if is_instance_valid(_btn_bargain):
		_btn_bargain.disabled = not can_act
	if is_instance_valid(_btn_sell):
		_btn_sell.disabled = not can_act
		_btn_sell.text = ("মাছ বিক্রি করুন (৳%d)" % _current_bid) if (has_fish and _current_bid > 0) else "মাছ বিক্রি করুন"
	if is_instance_valid(_btn_next_buyer):
		_btn_next_buyer.disabled = not can_act

#endregion

#region Helpers

func _play_market_voice(gender: String, kind: String) -> void:
	var sc := get_tree().current_scene
	var audio := sc.get_node_or_null("MohollaAudio") if is_instance_valid(sc) else null
	if audio and audio.has_method("play_market_voice"):
		audio.play_market_voice(gender, kind)


func _play_no_fish_voice() -> void:
	var sc := get_tree().current_scene
	var audio := sc.get_node_or_null("MohollaAudio") if is_instance_valid(sc) else null
	if audio and audio.has_method("play_no_fish_voice"):
		audio.play_no_fish_voice()


func _play_seller_bargain_voice() -> void:
	var sc := get_tree().current_scene
	var audio := sc.get_node_or_null("MohollaAudio") if is_instance_valid(sc) else null
	if audio and audio.has_method("play_seller_bargain_voice"):
		audio.play_seller_bargain_voice()


func _is_any_voice_playing() -> bool:
	var sc := get_tree().current_scene
	var audio := sc.get_node_or_null("MohollaAudio") if is_instance_valid(sc) else null
	if audio and audio.has_method("is_voice_playing"):
		return bool(audio.is_voice_playing())
	return false


func _resolve_refs() -> void:
	var ps := get_tree().get_nodes_in_group("player")
	if ps.size() > 0 and ps[0] is ParaPlayer:
		_player = ps[0]
	var cam := get_viewport().get_camera_3d()
	if cam is FollowCamera:
		_camera = cam as FollowCamera


func _tint_node(node: Node, col: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in range(mi.mesh.get_surface_count()):
				var bm := mi.get_active_material(si)
				if bm is StandardMaterial3D:
					var dup := (bm as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.albedo_color = col
					mi.set_surface_override_material(si, dup)
	for c in node.get_children():
		_tint_node(c, col)


func _mat(col: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _add_static_box(p: Node3D, n: String, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var b := StaticBody3D.new()
	b.name = n
	b.position = pos
	p.add_child(b)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	b.add_child(mi)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	col.shape = sh
	b.add_child(col)


func _add_visual_box(p: Node3D, n: String, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	p.add_child(mi)
	return mi


func _add_cyl(p: Node3D, tr: float, br: float, h: float, pos: Vector3, rot: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = tr
	m.bottom_radius = br
	m.height = h
	m.radial_segments = 14
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	p.add_child(mi)


func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l


func _mk_btn(txt: String, bg: Color, tc: Color, sz: int, h: int) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0.0, float(h))
	b.add_theme_font_size_override("font_size", sz)
	b.add_theme_color_override("font_color", tc)
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.set_corner_radius_all(12)
	st.content_margin_left = 12
	st.content_margin_right = 12
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", st)
	var dis := st.duplicate() as StyleBoxFlat
	dis.bg_color = Color(0.20, 0.23, 0.25, 0.72)
	b.add_theme_stylebox_override("disabled", dis)
	return b

#endregion
