extends Node
## Global Autoload singleton ("GameState") for "Tong & Turf".
## Tracks Taka coins, Tong & Mudir Dokan purchases, language ("bn" / "en"),
## character gender & outfit, active environment, Time-of-Day mood, and mini-games.

signal taka_changed(new_balance: int, delta: int)
signal item_purchased(item_id: String, item_data: Dictionary, total_owned: int)
signal environment_changed(env_id: String, env_data: Dictionary)
signal mood_changed(mood_index: int)
signal minigame_launched(game_id: String, game_data: Dictionary)
signal appearance_changed(gender: String, outfit_id: String)
signal character_selected(gender: String, outfit_id: String)
signal language_changed(lang: String)
signal audio_toggled(enabled: bool)
signal animal_touched(species: String, animal_name: String)
signal neighbor_invitation_triggered(invite_data: Dictionary)
signal fish_inventory_changed(total_fish: int)
signal toast_requested(message: String, is_error: bool)

const TEA_MENU: Array[Dictionary] = [
	{
		"id": "dudh_cha",
		"name": "Dudh Cha",
		"name_bn": "দুধ চা",
		"subtitle": "Creamy condensed milk tea",
		"subtitle_bn": "ঘন দুধের গরম চা",
		"price": 15,
		"is_drink": true,
		"cup_color": Color(0.68, 0.43, 0.23),
	},
	{
		"id": "lal_cha",
		"name": "Lal Cha",
		"name_bn": "লাল চা",
		"subtitle": "Hot ginger & lemon liquor tea",
		"subtitle_bn": "আদা-লেবুর ঝাঁঝালো লাল চা",
		"price": 10,
		"is_drink": true,
		"cup_color": Color(0.55, 0.16, 0.08),
	},
	{
		"id": "malai_cha",
		"name": "Malai Cha",
		"name_bn": "মালাই চা",
		"subtitle": "Slow-simmered thick malai special",
		"subtitle_bn": "মালাই ভরা স্পেশাল চা",
		"price": 25,
		"is_drink": true,
		"cup_color": Color(0.84, 0.67, 0.44),
	},
	{
		"id": "singara",
		"name": "Singara",
		"name_bn": "সিঙ্গারা",
		"subtitle": "Crispy spiced potato & peanut snack",
		"subtitle_bn": "গরম মচমচে আলু-বাদাম সিঙ্গারা",
		"price": 10,
		"is_drink": false,
		"cup_color": Color(0.76, 0.50, 0.18),
	},
	{
		"id": "mango_juice",
		"name": "Chilled Mango Juice",
		"name_bn": "ঠান্ডা আমের জুস",
		"subtitle": "Sweet Deshi mango drink",
		"subtitle_bn": "মিষ্টি ঠান্ডা দেশি আমের জুস",
		"price": 20,
		"is_drink": true,
		"cup_color": Color(0.96, 0.72, 0.14),
	},
]

const MUDIR_PRODUCTS: Array[Dictionary] = [
	{
		"id": "chanachur",
		"name": "Spicy Chanachur",
		"name_bn": "ঝাল চানাচুর",
		"subtitle": "Crunchy Bengali tea-time mix",
		"subtitle_bn": "আড্ডার জন্য ঝাল মচমচে চানাচুর",
		"price": 15,
		"is_drink": false,
		"cup_color": Color(0.90, 0.48, 0.14),
	},
	{
		"id": "biscuit",
		"name": "Cream Biscuit",
		"name_bn": "ক্রিম বিস্কুট",
		"subtitle": "Classic bakery jar biscuits",
		"subtitle_bn": "কাঁচের বয়ামের মজার বিস্কুট",
		"price": 12,
		"is_drink": false,
		"cup_color": Color(0.84, 0.66, 0.36),
	},
	{
		"id": "mango_juice",
		"name": "Mango Juice",
		"name_bn": "ঠান্ডা আমের জুস",
		"subtitle": "Chilled Deshi mango bottle",
		"subtitle_bn": "ফ্রিজের ঠান্ডা দেশি আমের জুস",
		"price": 20,
		"is_drink": true,
		"cup_color": Color(0.96, 0.72, 0.14),
	},
	{
		"id": "firework_rocket",
		"name": "আকাশ রকেট",
		"name_bn": "আকাশ রকেট",
		"subtitle": "ছাদ থেকে আকাশে ওড়ানোর রঙিন রকেট",
		"subtitle_bn": "ছাদ থেকে আকাশে ওড়ানোর রঙিন রকেট",
		"price": 25,
		"is_drink": false,
		"is_firework": true,
		"cup_color": Color(0.92, 0.24, 0.22),
	},
	{
		"id": "firework_star",
		"name": "রঙিন তারা-বাজি",
		"name_bn": "রঙিন তারা-বাজি",
		"subtitle": "সোনালি ও নীল আকাশ ঝর্ণা ফুলকি",
		"subtitle_bn": "সোনালি ও নীল আকাশ ঝর্ণা ফুলকি",
		"price": 40,
		"is_drink": false,
		"is_firework": true,
		"cup_color": Color(0.96, 0.76, 0.18),
	},
	{
		"id": "firework_grand",
		"name": "রাজকীয় আতশবাজি",
		"name_bn": "রাজকীয় আতশবাজি",
		"subtitle": "একসাথে তিন রঙের বিশাল উৎসব বাজি",
		"subtitle_bn": "একসাথে তিন রঙের বিশাল উৎসব বাজি",
		"price": 65,
		"is_drink": false,
		"is_firework": true,
		"cup_color": Color(0.72, 0.22, 0.88),
	},
]

const MINIGAMES: Array[Dictionary] = [
	{
		"id": "carrom",
		"name": "ক্যারম",
		"name_bn": "ক্যারম",
		"subtitle": "ইমরান ভাইয়ের সাথে ক্যারম খেলুন",
		"subtitle_bn": "ইমরান ভাইয়ের সাথে ক্যারম খেলুন",
		"reward_taka": 50,
		"scene_path": "",
	},
	{
		"id": "ludo",
		"name": "ছাদের লুডু",
		"name_bn": "ছাদের লুডু",
		"subtitle": "ছাদে বন্ধুদের সাথে ৪ জনের লুডু খেলুন!",
		"subtitle_bn": "ছাদে বন্ধুদের সাথে ৪ জনের লুডু খেলুন!",
		"reward_taka": 60,
		"scene_path": "",
	},
	{
		"id": "shapludo",
		"name": "সাপ-লুডু",
		"name_bn": "সাপ-লুডু",
		"subtitle": "গানের তানিয়ার সাথে ছাদে সাপ-লুডু খেলুন!",
		"subtitle_bn": "গানের তানিয়ার সাথে ছাদে সাপ-লুডু খেলুন!",
		"reward_taka": 55,
		"scene_path": "",
	},
	{
		"id": "shologuti",
		"name": "ষোল গুটি",
		"name_bn": "ষোল গুটি",
		"subtitle": "শান্ত কবিরের সাথে ঐতিহ্যবাহী ষোল গুটি খেলুন!",
		"subtitle_bn": "শান্ত কবিরের সাথে ঐতিহ্যবাহী ষোল গুটি খেলুন!",
		"reward_taka": 65,
		"scene_path": "",
	},
	{
		"id": "chess",
		"name": "ছাদের দাবা",
		"name_bn": "ছাদের দাবা",
		"subtitle": "দাবা মাস্টার আরিফের সাথে খেলুন!",
		"subtitle_bn": "দাবা মাস্টার আরিফের সাথে খেলুন!",
		"reward_taka": 75,
		"scene_path": "",
	},
	{
		"id": "fishing",
		"name": "পুকুরে মাছ ধরা",
		"name_bn": "পুকুরে মাছ ধরা",
		"subtitle": "পাড়ার পুকুরে বড়শি দিয়ে রুই-ইলিশ ধরুন!",
		"subtitle_bn": "পাড়ার পুকুরে বড়শি দিয়ে রুই-ইলিশ ধরুন!",
		"reward_taka": 45,
		"scene_path": "",
	},
	{
		"id": "badminton",
		"name": "ব্যাডমিন্টন",
		"name_bn": "ব্যাডমিন্টন",
		"subtitle": "চ্যাম্প তানভীরের সাথে ব্যাডমিন্টন খেলুন!",
		"subtitle_bn": "চ্যাম্প তানভীরের সাথে ব্যাডমিন্টন খেলুন!",
		"reward_taka": 65,
		"scene_path": "",
	},
]

const ENVIRONMENTS: Array[Dictionary] = [
	{
		"id": "para_tong",
		"name": "পাড়ার টং গলি",
		"name_bn": "পাড়ার টং গলি",
		"subtitle": "চায়ের টং, মুদির দোকান ও সরু গলি",
		"subtitle_bn": "চায়ের টং, মুদির দোকান ও সরু গলি",
		"scene_path": "res://ParaTongWorld.tscn",
		"spawn_pos": Vector3(0.35, 0.12, 2.65),
	},
	{
		"id": "tong_interior",
		"name": "টং প্লে-জোন",
		"name_bn": "টং প্লে-জোন",
		"subtitle": "ভেতরের আড্ডা ঘর ও ক্যারম বোর্ড",
		"subtitle_bn": "ভেতরের আড্ডা ঘর ও ক্যারম বোর্ড",
		"scene_path": "",
		"spawn_pos": Vector3(0.0, 0.16, -8.35),
	},
	{
		"id": "chhad_adda",
		"name": "ছাদ পার্টি",
		"name_bn": "ছাদ পার্টি",
		"subtitle": "লুডু, সাপ-লুডু, দাবা, বারবিকিউ ও ছাদ-সেতু!",
		"subtitle_bn": "লুডু, সাপ-লুডু, দাবা, বারবিকিউ ও ছাদ-সেতু!",
		"scene_path": "",
		"spawn_pos": Vector3(-3.4, 6.26, -2.55),
	},
	{
		"id": "para_pond",
		"name": "পাড়ার পুকুর ঘাট",
		"name_bn": "পাড়ার পুকুর ঘাট",
		"subtitle": "নীল জলের পুকুর ও বড়শি দিয়ে মাছ ধরা!",
		"subtitle_bn": "নীল জলের পুকুর ও বড়শি দিয়ে মাছ ধরা!",
		"scene_path": "",
		"spawn_pos": Vector3(13.2, 0.06, 2.8),
	},
	{
		"id": "fish_market",
		"name": "মাছের বাজার",
		"name_bn": "মাছের বাজার",
		"subtitle": "পুকুরের টাটকা মাছ প্রতিবেশীদের কাছে দরদাম করে বিক্রি করুন!",
		"subtitle_bn": "পুকুরের টাটকা মাছ প্রতিবেশীদের কাছে দরদাম করে বিক্রি করুন!",
		"scene_path": "",
		"spawn_pos": Vector3(10.8, 0.06, 4.35),
	},
	{
		"id": "badminton_court",
		"name": "ব্যাডমিন্টন কোর্ট",
		"name_bn": "ব্যাডমিন্টন কোর্ট",
		"subtitle": "পাড়ার জমজমাট ব্যাডমিন্টন মাঠ!",
		"subtitle_bn": "পাড়ার জমজমাট ব্যাডমিন্টন মাঠ!",
		"scene_path": "",
		"spawn_pos": Vector3(-13.8, 0.14, 2.6),
	},
]

var language: String = "bn" # Pure Bangla experience
var taka_coins: int = 250
var purchased_items: Dictionary = {}
var caught_fish_inventory: Array[Dictionary] = []
var total_items_ordered: int = 0
var current_drink_id: String = ""
var current_environment: String = "para_tong"
var current_mood_index: int = 0 # Starts in বিকেল (Afternoon Sun) -> সন্ধ্যা -> কুয়াশা শীতের রাত
var player_gender: String = "male"
var player_outfit_id: String = "para_lungi_tee"
var has_selected_character: bool = false
var sound_enabled: bool = true

## Automatic natural time progression: বিকেল -> সন্ধ্যা -> কুয়াশা শীতের রাত
const PHASE_DURATIONS: Array[float] = [150.0, 150.0, 240.0] # 2.5 min Afternoon, 2.5 min Evening, 4 min Starry Winter Night
var _mood_elapsed: float = 0.0


func _ready() -> void:
	for item in TEA_MENU:
		purchased_items[item["id"]] = 0
	for item in MUDIR_PRODUCTS:
		purchased_items[item["id"]] = 0
	# Starter fireworks so the player can immediately try the Rooftop Fireworks launch pad!
	purchased_items["firework_rocket"] = 2
	purchased_items["firework_star"] = 1


func _process(delta: float) -> void:
	if not has_selected_character:
		return
	_mood_elapsed += delta
	var limit: float = PHASE_DURATIONS[clampi(current_mood_index, 0, PHASE_DURATIONS.size() - 1)]
	if _mood_elapsed >= limit:
		_mood_elapsed = 0.0
		var next_mood := (current_mood_index + 1) % 3
		set_mood(next_mood)
		match next_mood:
			1:
				toast_requested.emit("বিকেল গড়িয়ে পাড়ায় এখন মিষ্টি সন্ধ্যা নেমেছে...", false)
			2:
				toast_requested.emit("আকাশে চাঁদ ও তারা উঠেছে — পাড়ায় এখন কুয়াশা শীতের রাত!", false)
			0:
				toast_requested.emit("নতুন সোনালি বিকেল শুরু হয়েছে পাড়ায়!", false)


func is_bangla() -> bool:
	return true


func tr_text(bn_text: String, _en_text: String = "") -> String:
	return bn_text


func set_language(_lang: String) -> void:
	language = "bn"
	language_changed.emit("bn")


func get_localized_field(data: Dictionary, key: String) -> String:
	if language == "bn" and data.has(key + "_bn"):
		return String(data[key + "_bn"])
	return String(data.get(key, ""))


func get_menu_item(item_id: String) -> Dictionary:
	for item in TEA_MENU:
		if item["id"] == item_id:
			return item
	for item in MUDIR_PRODUCTS:
		if item["id"] == item_id:
			return item
	return {}


func get_item_count(item_id: String) -> int:
	return int(purchased_items.get(item_id, 0))


func consume_item(item_id: String) -> bool:
	var c := get_item_count(item_id)
	if c <= 0:
		return false
	purchased_items[item_id] = c - 1
	return true


func add_caught_fish(name_bn: String, weight_kg: float, base_price: int, color: Color) -> void:
	caught_fish_inventory.append({
		"name_bn": name_bn,
		"weight_kg": weight_kg,
		"base_price": base_price,
		"color": color,
	})
	fish_inventory_changed.emit(caught_fish_inventory.size())


func sell_caught_fish(index: int, sold_price: int) -> Dictionary:
	if index < 0 or index >= caught_fish_inventory.size():
		return {}
	var fish: Dictionary = caught_fish_inventory[index]
	caught_fish_inventory.remove_at(index)
	fish_inventory_changed.emit(caught_fish_inventory.size())
	add_taka(sold_price, "%s বিক্রি সম্পন্ন!" % String(fish.get("name_bn", "মাছ")))
	return fish


func purchase_item(item_id: String) -> bool:
	var item := get_menu_item(item_id)
	if item.is_empty():
		toast_requested.emit(tr_text("অজানা আইটেম!", "Unknown menu item."), true)
		return false

	var price: int = item["price"]
	if taka_coins < price:
		toast_requested.emit(
			tr_text("টাকা কম আছে! লাগবে ৳%d (আছে ৳%d)" % [price, taka_coins], "Not enough Taka! Need Tk %d (Have Tk %d)." % [price, taka_coins]),
			true
		)
		return false

	taka_coins -= price
	purchased_items[item_id] = get_item_count(item_id) + 1
	total_items_ordered += 1
	if item.get("is_drink", false):
		current_drink_id = item_id

	var display_name := get_localized_field(item, "name")
	taka_changed.emit(taka_coins, -price)
	item_purchased.emit(item_id, item, purchased_items[item_id])
	toast_requested.emit(
		tr_text("অর্ডার সম্পন্ন: %s (-৳%d)" % [display_name, price], "Ordered %s (-Tk %d)!" % [display_name, price]),
		false
	)
	return true


func add_taka(amount: int, reason: String = "") -> void:
	if amount == 0:
		return
	taka_coins = maxi(0, taka_coins + amount)
	taka_changed.emit(taka_coins, amount)
	if not reason.is_empty():
		var sign_str := "+" if amount > 0 else ""
		var cur := "৳" if is_bangla() else "Tk "
		toast_requested.emit("%s (%s%s%d)" % [reason, sign_str, cur, amount], false)


func set_environment(env_id: String) -> void:
	for env_data in ENVIRONMENTS:
		if env_data["id"] == env_id:
			current_environment = env_id
			environment_changed.emit(env_id, env_data)
			var env_name := get_localized_field(env_data, "name")
			toast_requested.emit(tr_text("লোকেশন: %s" % env_name, "Area: %s" % env_name), false)
			return


func get_environment_data(env_id: String = "") -> Dictionary:
	var lookup := current_environment if env_id.is_empty() else env_id
	for env_data in ENVIRONMENTS:
		if env_data["id"] == lookup:
			return env_data
	return ENVIRONMENTS[0]


func set_mood(mood_index: int) -> void:
	current_mood_index = clampi(mood_index, 0, 2)
	_mood_elapsed = 0.0
	mood_changed.emit(current_mood_index)


func set_player_appearance(gender: String, outfit_id: String = "") -> void:
	player_gender = "female" if gender == "female" else "male"
	if outfit_id.is_empty():
		player_outfit_id = "jamdani_sharee" if player_gender == "female" else "para_lungi_tee"
	else:
		player_outfit_id = outfit_id
	appearance_changed.emit(player_gender, player_outfit_id)


func get_player_display_name() -> String:
	if player_gender == "female":
		return tr_text("নীলা \"বৃষ্টি\" আপু", "Nila \"Brishti\" Apu")
	return tr_text("আরিয়ান \"রকেট\" ভাই", "Aryan \"Rocket\" Bhai")


func confirm_character_selection(gender: String, outfit_id: String = "") -> void:
	set_player_appearance(gender, outfit_id)
	has_selected_character = true
	character_selected.emit(player_gender, player_outfit_id)
	var p_name := get_player_display_name()
	toast_requested.emit(
		tr_text("স্বাগতম %s! চলুন পাড়া ঘুরে দেখি!" % p_name, "Welcome %s! Let's tour the Para!" % p_name),
		false
	)


func trigger_neighbor_invitation(invite_data: Dictionary) -> void:
	neighbor_invitation_triggered.emit(invite_data)


func set_sound_enabled(enabled: bool) -> void:
	sound_enabled = enabled
	audio_toggled.emit(sound_enabled)


func notify_animal_touched(species: String, animal_name: String) -> void:
	animal_touched.emit(species, animal_name)


func launch_minigame(game_id: String) -> void:
	for game_data in MINIGAMES:
		if game_data["id"] == game_id:
			minigame_launched.emit(game_id, game_data)
			if game_id in ["carrom", "ludo", "shapludo", "shologuti", "chess", "fishing", "badminton"]:
				return
			var scene_path: String = game_data.get("scene_path", "")
			if not scene_path.is_empty() and ResourceLoader.exists(scene_path):
				get_tree().change_scene_to_file(scene_path)
			return
