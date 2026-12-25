class_name ParaNeighborsManager
extends Node3D
## Populates "ParaTongWorld" (Goli Street, Rooftop Party, Indoor Playzone,
## Pond Ghat & Badminton Court) with memorable Male & Female Bangladeshi/Indian
## characters. Conversations are strictly INTERACTION / PROXIMITY BASED:
## walking near any male or female neighbor makes them turn to you, speak a
## pure-Bangla invitation, and offer a one-tap gameplay invite!

const NEIGHBOR_PROFILES: Array[Dictionary] = [
	{
		"name_bn": "চা-মামা বাবলু",
		"name_en": "Cha-Mama Bablu",
		"gender": "male",
		"outfit": "para_lungi_tee",
		"skin": 1,
		"height_scale": 0.98,
		"voice_pitch": 0.76,
		"mustache": true,
		"home": Vector3(0.05, 0.12, -0.78),
		"facing_yaw": 0.0,
		"waypoints": [],
		"is_tong_mama": true,
		"is_party_dancer": false,
		"invite_id": "juice",
		"invite_action": "tea",
		"voice_clips": ["talk_mama_1", "talk_mama_2"],
		"lines_bn": [
			"আরে ভাতিজা, গরম দুধ চা আর মুচমুচে সিঙ্গারা নামলো মাত্র! নেবে নাকি?",
			"গরমে ঠান্ডা আমের শরবত খেয়ে দেখো, মনটা জুড়িয়ে যাবে!",
		],
		"lines_en": [
			"Fresh hot Dudh Cha & crispy Singara just came off the stove!",
			"Try chilled Deshi Mango Juice — instant Moholla refreshment!",
		],
	},
	{
		"name_bn": "বাজপাখি রাশেদ",
		"name_en": "Bajpakhi Rashed",
		"gender": "male",
		"outfit": "sylhet_maroon_panjabi",
		"skin": 0,
		"height_scale": 1.03,
		"voice_pitch": 0.83,
		"mustache": false,
		"home": Vector3(2.95, 0.10, 1.35),
		"facing_yaw": -65.0,
		"waypoints": [Vector3(2.95, 0.10, 1.35), Vector3(3.15, 0.10, 0.95)],
		"is_tong_mama": false,
		"is_party_dancer": false,
		"invite_id": "carrom",
		"invite_action": "carrom",
		"voice_clips": ["talk_carrom_1", "talk_carrom_2"],
		"lines_bn": [
			"আরে ভাই, আজকে ক্যারমে আমিই জিতবো! আসো খেলি!",
			"টং ঘরের ক্যারম বোর্ড সুন্দর করে সাজানো আছে, চলো দারুণ খেলি!",
		],
		"lines_en": [
			"Hey! Ready to get swept on the indoor Carrom board? Let's go!",
			"Fresh powder is on the indoor Carrom board — come play a match!",
		],
	},
	{
		"name_bn": "জামদানি মিতা আপু",
		"name_en": "Jamdani Mita Apu",
		"gender": "female",
		"outfit": "jamdani_sharee",
		"skin": 2,
		"height_scale": 0.98,
		"voice_pitch": 1.04,
		"mustache": false,
		"home": Vector3(-1.95, 0.10, 1.25),
		"facing_yaw": 75.0,
		"waypoints": [Vector3(-1.95, 0.10, 1.25), Vector3(-5.2, 0.10, 1.25)],
		"is_tong_mama": false,
		"is_party_dancer": false,
		"invite_id": "ludo",
		"invite_action": "ludo",
		"voice_clips": ["talk_ludo_1", "talk_ludo_2"],
		"lines_bn": [
			"ছাদে দারুণ বাতাস বইছে! চারজনে মিলে লুডু আড্ডা শুরু করি চলো!",
			"আমার ভাগ্য আজকে দারুণ ভালো, সাহস থাকলে লুডু খেলতে বসো!",
		],
		"lines_en": [
			"Lovely breeze on the rooftop! Come join our 4-player Ludo match!",
			"I'm rolling sixes all evening — dare to challenge me in Ludo?",
		],
	},
	{
		"name_bn": "আড্ডাবাজ নুসরাত",
		"name_en": "Addabaj Nusrat",
		"gender": "female",
		"outfit": "mint_coral_kameez",
		"skin": 0,
		"height_scale": 0.96,
		"voice_pitch": 1.09,
		"mustache": false,
		"home": Vector3(-3.2, 0.10, 5.95),
		"facing_yaw": 175.0,
		"waypoints": [Vector3(-3.2, 0.10, 5.95), Vector3(2.6, 0.10, 5.95)],
		"is_tong_mama": false,
		"is_party_dancer": false,
		"invite_id": "badminton",
		"invite_action": "badminton",
		"voice_clips": ["talk_badminton_2", "talk_badminton_1"],
		"lines_bn": [
			"হাতে ব্যাডমিন্টন ব্যাট নাও, শীতের সন্ধ্যায় না খেললে আড্ডা জমে না!",
			"সন্ধ্যার আলো জ্বলে উঠেছে! চলো জমজমাট ব্যাডমিন্টন খেলি!",
		],
		"lines_en": [
			"Grab a racket! Winter evenings aren't complete without Badminton!",
			"Floodlights are glowing! Come smash on the Para Badminton court!",
		],
	},
	{
		"name_bn": "শীতের রফিক চাচা",
		"name_en": "Shiter Rafiq Chacha",
		"gender": "male",
		"outfit": "kolkata_shawl",
		"skin": 3,
		"height_scale": 1.01,
		"voice_pitch": 0.72,
		"mustache": true,
		"home": Vector3(6.2, 0.10, 1.15),
		"facing_yaw": -90.0,
		"waypoints": [Vector3(6.2, 0.10, 1.15), Vector3(9.4, 0.10, 1.20)],
		"is_tong_mama": false,
		"is_party_dancer": false,
		"invite_id": "fishing",
		"invite_action": "fishing",
		"voice_clips": ["talk_fish_1", "talk_fish_2"],
		"lines_bn": [
			"পুকুরে আজকে বড় বড় রুই আর সোনালি মাছ ভেসে উঠেছে! বড়শি ফেলো!",
			"আহ, পুকুর ঘাটের বাতাসটা কী চমৎকার! চলো টাটকা মাছ ধরি!",
		],
		"lines_en": [
			"Big Rui & Golden fish are surfacing in the pond! Cast your rod!",
			"What a calm breeze by the Pukur Ghat — come catch some fish!",
		],
	},
	{
		"name_bn": "মিষ্টি রিনা খালা",
		"name_en": "Mishti Rina Khala",
		"gender": "female",
		"outfit": "peacock_teal_sharee",
		"skin": 1,
		"height_scale": 0.95,
		"voice_pitch": 0.96,
		"mustache": false,
		"home": Vector3(-0.95, 0.10, 5.98),
		"facing_yaw": 180.0,
		"waypoints": [Vector3(-0.95, 0.10, 5.98), Vector3(-5.8, 0.10, 5.98)],
		"is_tong_mama": false,
		"is_party_dancer": false,
		"invite_id": "juice",
		"invite_action": "mudir",
		"voice_clips": ["talk_mudir_1", "talk_mama_2"],
		"lines_bn": [
			"মুদির দোকানে নতুন আমের শরবত, ঝাল চানাচুর আর আতশবাজি এসেছে! দেখে যাও!",
			"মায়ের দোয়া মুদির দোকান খোলা — ঠান্ডা আমের শরবত নেবে নাকি?",
		],
		"lines_en": [
			"Fresh Mango Juice, spicy Chanachur & biscuits just arrived at Mudir Dokan!",
			"Mayer Doa store is open — grab chilled Mango Juice & snacks!",
		],
	},
	# --- ROOFTOP PARTY CREW (Spacious & balanced: 4 dedicated hosts across the rooftops!) ---
	{
		"name_bn": "লুডু কুইন সাদিয়া",
		"name_en": "Ludo Queen Sadia",
		"gender": "female",
		"outfit": "rose_pink_anarkali",
		"skin": 2,
		"height_scale": 0.99,
		"voice_pitch": 1.04,
		"mustache": false,
		"home": Vector3(-5.4, 6.20, -3.9),
		"facing_yaw": 45.0,
		"waypoints": [],
		"is_tong_mama": false,
		"is_party_dancer": true,
		"invite_id": "ludo",
		"invite_action": "ludo",
		"voice_clips": ["talk_ludo_2", "talk_ludo_1"],
		"lines_bn": [
			"আমার ভাগ্য আজকে দারুণ ভালো! আমাদের সাথে লুডু খেলবে?",
			"ছাদের লুডু বোর্ড সাজানো আছে — আসো গুটি চালো!",
		],
		"lines_en": [],
	},
	{
		"name_bn": "দাবা মাস্টার আরিফ",
		"name_en": "Daba Master Arif",
		"gender": "male",
		"outfit": "royal_sherwani_blue",
		"skin": 0,
		"height_scale": 1.04,
		"voice_pitch": 0.78,
		"mustache": false,
		"home": Vector3(2.28, 6.20, -3.55),
		"facing_yaw": 90.0,
		"waypoints": [],
		"is_tong_mama": false,
		"is_party_dancer": false,
		"invite_id": "chess",
		"invite_action": "chess",
		"voice_clips": ["talk_chess_1", "talk_chess_2"],
		"lines_bn": [
			"দাবা হলো বুদ্ধির খেলা! ছাদের দাবা বোর্ডে আমার সাথে খেলবে নাকি?",
			"দেখি তোমার রাজাকে আটকানোর বুদ্ধি কেমন — এসো দাবা টেবিলে বসি!",
		],
		"lines_en": [],
	},
	{
		"name_bn": "বারবিকিউ ফাহিম",
		"name_en": "BBQ Fahim",
		"gender": "male",
		"outfit": "festive_kurta_vest",
		"skin": 0,
		"height_scale": 1.02,
		"voice_pitch": 0.84,
		"mustache": false,
		"home": Vector3(4.35, 6.20, -4.15),
		"facing_yaw": -20.0,
		"waypoints": [],
		"is_tong_mama": false,
		"is_party_dancer": true,
		"invite_id": "bbq",
		"invite_action": "bbq",
		"voice_clips": ["talk_bbq_1", "talk_party_1"],
		"lines_bn": [
			"ছাদে গরম গরম ঝলসানো কাবাব হচ্ছে! এসো, মজা করে খেয়ে দেখো!",
			"ছাদে আজকে দারুণ উৎসব চলছে! গান-বাজনা আর আড্ডা দারুণ জমে উঠেছে!",
		],
		"lines_en": [],
	},
	{
		"name_bn": "গানের তানিয়া",
		"name_en": "Gaan-er Tania",
		"gender": "female",
		"outfit": "royal_purple_banarasi",
		"skin": 1,
		"height_scale": 0.97,
		"voice_pitch": 1.02,
		"mustache": false,
		"home": Vector3(-4.65, 6.20, 8.65),
		"facing_yaw": 40.0,
		"waypoints": [],
		"is_tong_mama": false,
		"is_party_dancer": true,
		"invite_id": "shapludo",
		"invite_action": "shapludo",
		"voice_clips": ["talk_shapludo_1", "talk_party_1"],
		"lines_bn": [
			"ছাদের এই পাশে সাপ-লুডু বোর্ড পাতা আছে! চলো মজা করে সাপ-লুডু খেলি!",
			"দক্ষিণ ছাদে দারুণ বাতাস! সাপ-লুডু খেলতে বসবে?",
		],
		"lines_en": [],
	},
	{
		"name_bn": "শান্ত কবির",
		"name_en": "Shanto Kobir",
		"gender": "male",
		"outfit": "dhaka_panjabi",
		"skin": 1,
		"height_scale": 1.01,
		"voice_pitch": 0.78,
		"mustache": true,
		"home": Vector3(3.75, 6.20, 9.20),
		"facing_yaw": 90.0,
		"waypoints": [],
		"is_tong_mama": false,
		"is_party_dancer": false,
		"invite_id": "shologuti",
		"invite_action": "shologuti",
		"voice_clips": ["talk_shologuti_1", "talk_shologuti_2"],
		"lines_bn": [
			"ষোল গুটি বাংলার সেরা বুদ্ধির খেলা! এসো আমার সাথে গুটি চালো!",
			"দক্ষিণ ছাদে ষোল গুটির বোর্ড সাজানো আছে, চলো জম্পেশ খেলি!",
		],
		"lines_en": [],
	},
	{
		"name_bn": "আতশবাজি মায়া",
		"name_en": "Atoshbaji Maya",
		"gender": "female",
		"outfit": "basanta_sharee",
		"skin": 2,
		"height_scale": 0.97,
		"voice_pitch": 1.05,
		"mustache": false,
		"home": Vector3(-0.92, 6.20, -4.65),
		"facing_yaw": -70.0,
		"waypoints": [],
		"is_tong_mama": false,
		"is_party_dancer": true,
		"invite_id": "fireworks",
		"invite_action": "fireworks",
		"voice_clips": ["talk_fireworks_1", "talk_fireworks_2"],
		"lines_bn": [
			"ছাদের মঞ্চ থেকে রঙিন আতশবাজি ওড়াবে নাকি? আকাশটা আলোয় ভরে যাবে!",
			"মুদির দোকান থেকে রঙিন আতশবাজি এনেছো তো? চলো আকাশে ওড়াই!",
		],
		"lines_en": [],
	},
	# --- INDOOR CARROM, POND FISHING & BADMINTON SPECIALISTS ---
	{
		"name_bn": "ক্যারম ওস্তাদ ইমরান",
		"name_en": "Carrom Ustad Imran",
		"gender": "male",
		"outfit": "sylhet_maroon_panjabi",
		"skin": 1,
		"height_scale": 1.02,
		"voice_pitch": 0.77,
		"mustache": true,
		"home": Vector3(0.0, 0.14, -10.95),
		"facing_yaw": 0.0,
		"waypoints": [],
		"is_tong_mama": false,
		"is_party_dancer": false,
		"invite_id": "carrom",
		"invite_action": "carrom",
		"voice_clips": ["talk_carrom_2", "talk_carrom_1"],
		"lines_bn": [
			"আসুন ভাই! ক্যারম বোর্ড সুন্দর করে সাজানো আছে — চলো দারুণ খেলি!",
			"লাল গুটি পকেটে ফেলতে পারলে তবেই তুমি আসল ওস্তাদ!",
		],
		"lines_en": [
			"Welcome! Boric powder is fresh on the board — let's play Carrom!",
			"Pocket & cover the Red Queen to prove you're the real Ustad!",
		],
	},
	{
		"name_bn": "ফিশিং ওস্তাদ জসিম",
		"name_en": "Fishing Ustad Josim",
		"gender": "male",
		"outfit": "para_lungi_tee",
		"skin": 3,
		"height_scale": 0.99,
		"voice_pitch": 0.74,
		"mustache": true,
		"home": Vector3(14.5, 0.16, 1.35),
		"facing_yaw": 90.0,
		"waypoints": [],
		"is_tong_mama": false,
		"is_party_dancer": false,
		"invite_id": "fishing",
		"invite_action": "fishing",
		"voice_clips": ["talk_fish_2", "talk_fish_1"],
		"lines_bn": [
			"পুকুরে বড় বড় রুই আর সোনালি মাছ ভাসছে! বড়শি ফেলবে নাকি?",
			"টোপ ফেলে অপেক্ষা করো, ফাতনা ডুবলেই টান দেবে!",
		],
		"lines_en": [
			"Big Rui & Golden fish are surfacing right here! Cast a line?",
			"Watch the bobber dip — yank the bamboo rod as soon as it bites!",
		],
	},
	{
		"name_bn": "ব্যাডমিন্টন চ্যাম্প তানভীর",
		"name_en": "Badminton Champ Tanvir",
		"gender": "male",
		"outfit": "cricket_jersey_bd",
		"skin": 0,
		"height_scale": 1.05,
		"voice_pitch": 0.86,
		"mustache": false,
		"home": Vector3(-18.5, 0.14, 0.2),
		"facing_yaw": 0.0,
		"waypoints": [],
		"is_tong_mama": false,
		"is_party_dancer": false,
		"invite_id": "badminton",
		"invite_action": "badminton",
		"voice_clips": ["talk_badminton_1", "talk_badminton_2"],
		"lines_bn": [
			"সন্ধ্যার আলো জ্বলে উঠেছে! আজকে জোরে শট মেরে মাঠ কাঁপিয়ে দেবো, চলো খেলি!",
			"হাতে ব্যাডমিন্টন ব্যাট নাও, শীতের সন্ধ্যায় না খেললে আড্ডা জমে না!",
		],
		"lines_en": [
			"Floodlights are blazing! Ready for a high-speed 3D Badminton match?",
			"Test your Drop Shots and Power Smashes against me on court!",
		],
	},
]

var _agents: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_spawn_neighbors()
	var gs := get_node_or_null("/root/GameState")
	if gs and gs.has_signal("language_changed"):
		gs.language_changed.connect(func(_l: String) -> void: _refresh_name_tags())


func _process(delta: float) -> void:
	for agent in _agents:
		_update_neighbor_agent(agent, delta)


func _spawn_neighbors() -> void:
	var bn_font: Font = load("res://fonts/KohinoorBangla.ttc") if ResourceLoader.exists("res://fonts/KohinoorBangla.ttc") else null

	for prof in NEIGHBOR_PROFILES:
		var npc := AnimatableBody3D.new()
		npc.name = String(prof["name_en"]).replace(" ", "")
		npc.sync_to_physics = false
		npc.position = prof["home"]
		npc.rotation_degrees.y = float(prof.get("facing_yaw", 0.0))
		add_child(npc)

		# Solid capsule collider
		var col := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.30
		cap.height = 1.66
		col.shape = cap
		col.position = Vector3(0.0, 0.83, 0.0)
		npc.add_child(col)

		# Proximity invitation detector (triggers conversation ONLY when player comes near!)
		var prox := Area3D.new()
		prox.name = "InviteProximity"
		prox.monitoring = true
		prox.monitorable = false
		npc.add_child(prox)
		var p_col := CollisionShape3D.new()
		var p_sph := SphereShape3D.new()
		p_sph.radius = 2.35
		p_col.shape = p_sph
		p_col.position = Vector3(0.0, 0.9, 0.0)
		prox.add_child(p_col)

		var rig := ParaCharacterAppearance.build_character(
			npc,
			String(prof["gender"]),
			String(prof["outfit"]),
			int(prof.get("skin", 0)),
			false,
			bool(prof.get("mustache", false))
		)
		var hs: float = float(prof.get("height_scale", 1.0))
		if rig.has("visual_root") and is_instance_valid(rig["visual_root"]):
			(rig["visual_root"] as Node3D).scale = Vector3(hs, hs, hs)

		var bubble := Label3D.new()
		if bn_font:
			bubble.font = bn_font
		bubble.name = "ChatBubble"
		bubble.position = Vector3(0.0, 2.08, 0.0)
		bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		bubble.shaded = false
		bubble.no_depth_test = true
		bubble.font_size = 26
		bubble.pixel_size = 0.0038
		bubble.modulate = Color(1.0, 0.95, 0.78, 0.0)
		bubble.outline_size = 8
		bubble.outline_modulate = Color(0.07, 0.10, 0.13, 0.94)
		bubble.visible = false
		npc.add_child(bubble)

		var tag := Label3D.new()
		if bn_font:
			tag.font = bn_font
		tag.name = "NameTag"
		tag.position = Vector3(0.0, 1.84, 0.0)
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.shaded = false
		tag.font_size = 21
		tag.pixel_size = 0.0034
		tag.modulate = Color(0.86, 0.94, 0.90, 0.84)
		tag.outline_size = 6
		tag.outline_modulate = Color(0.05, 0.08, 0.10, 0.88)
		npc.add_child(tag)

		var agent := {
			"profile": prof,
			"node": npc,
			"rig": rig,
			"bubble": bubble,
			"tag": tag,
			"waypoints": prof.get("waypoints", []),
			"wp_idx": 0,
			"pause_timer": _rng.randf_range(1.0, 3.8),
			"walk_speed": _rng.randf_range(1.05, 1.38),
			"walk_cycle": _rng.randf_range(0.0, TAU),
			"idle_phase": _rng.randf_range(0.0, TAU),
			"bubble_timer": 0.0,
			"invite_cooldown": 0.0,
			"look_at_player_timer": 0.0,
			"player_ref": null,
			"line_idx": 0,
			"is_tong_mama": bool(prof.get("is_tong_mama", false)),
			"is_party_dancer": bool(prof.get("is_party_dancer", false)),
		}
		_agents.append(agent)

		prox.body_entered.connect(func(body: Node3D) -> void:
			if body.is_in_group("player") or body is ParaPlayer:
				_on_player_approached_neighbor(agent, body)
		)

	_refresh_name_tags()


func _refresh_name_tags() -> void:
	var gs := get_node_or_null("/root/GameState")
	var is_bn: bool = gs.is_bangla() if gs else true
	for agent in _agents:
		var prof: Dictionary = agent["profile"]
		var tag: Label3D = agent["tag"]
		tag.text = String(prof["name_bn"] if is_bn else prof["name_en"])


func _on_player_approached_neighbor(agent: Dictionary, player_node: Node3D) -> void:
	if float(agent["invite_cooldown"]) > 0.0:
		return
	var gs := get_node_or_null("/root/GameState")
	if gs and not gs.has_selected_character:
		return

	agent["invite_cooldown"] = 16.5
	agent["bubble_timer"] = 4.2
	agent["look_at_player_timer"] = 3.8
	agent["pause_timer"] = 3.8
	agent["player_ref"] = player_node

	var prof: Dictionary = agent["profile"]
	var lines: Array = prof.get("lines_bn", [])
	var clips: Array = prof.get("voice_clips", [])
	var l_idx: int = int(agent.get("line_idx", 0))
	var msg: String = String(lines[l_idx % lines.size()]) if not lines.is_empty() else ""
	var clip_id: String = String(clips[l_idx % clips.size()]) if not clips.is_empty() else ""
	agent["line_idx"] = l_idx + 1
	var speaker_name: String = String(prof["name_bn"])

	var bubble: Label3D = agent["bubble"]
	bubble.text = "\"%s\"" % msg
	bubble.visible = true

	if gs and gs.has_method("trigger_neighbor_invitation"):
		gs.trigger_neighbor_invitation({
			"speaker": speaker_name,
			"gender": prof["gender"],
			"invite_id": prof["invite_id"],
			"voice_clip": clip_id,
			"voice_pitch": float(prof.get("voice_pitch", 0.82 if prof["gender"] == "male" else 1.02)),
			"action": prof["invite_action"],
			"message": msg,
		})


func _update_neighbor_agent(agent: Dictionary, delta: float) -> void:
	if float(agent["invite_cooldown"]) > 0.0:
		agent["invite_cooldown"] = float(agent["invite_cooldown"]) - delta

	var npc: Node3D = agent["node"]
	var rig: Dictionary = agent["rig"]
	var waypoints: Array = agent["waypoints"]
	var moving := false

	if float(agent["look_at_player_timer"]) > 0.0:
		agent["look_at_player_timer"] = float(agent["look_at_player_timer"]) - delta
		var p_node: Node3D = agent["player_ref"]
		if is_instance_valid(p_node):
			var to_p := p_node.global_position - npc.global_position
			to_p.y = 0.0
			if to_p.length_squared() > 0.02:
				npc.rotation.y = lerp_angle(npc.rotation.y, atan2(to_p.x, to_p.z), clampf(delta * 6.0, 0.0, 1.0))
	elif waypoints.size() >= 2:
		if float(agent["pause_timer"]) > 0.0:
			agent["pause_timer"] = float(agent["pause_timer"]) - delta
		else:
			var target_pos: Vector3 = waypoints[int(agent["wp_idx"])]
			var diff := target_pos - npc.position
			diff.y = 0.0
			var dist := diff.length()
			if dist < 0.16:
				agent["wp_idx"] = (int(agent["wp_idx"]) + 1) % waypoints.size()
				agent["pause_timer"] = _rng.randf_range(2.4, 5.2)
			else:
				moving = true
				var dir := diff / dist
				npc.position += dir * float(agent["walk_speed"]) * delta
				npc.rotation.y = lerp_angle(npc.rotation.y, atan2(dir.x, dir.z), clampf(delta * 5.0, 0.0, 1.0))

	agent["idle_phase"] = float(agent["idle_phase"]) + delta
	var idle_t: float = agent["idle_phase"]

	# Blender GLB skinned rig animation path
	if bool(rig.get("is_glb", false)):
		var ap := rig.get("anim_player", null) as AnimationPlayer
		var model_root := rig.get("model_root", null) as Node3D
		if is_instance_valid(ap):
			var want := "Walk" if moving else "Idle"
			if ap.current_animation != want and ap.has_animation(want):
				ap.play(want, 0.22)
			ap.speed_scale = 1.05 if moving else 0.9
		if is_instance_valid(model_root):
			if agent["is_party_dancer"] and not moving and float(agent["look_at_player_timer"]) <= 0.0:
				var groove := sin(idle_t * 5.2)
				model_root.position.y = absf(groove) * 0.055
				model_root.rotation.z = groove * 0.045
			else:
				model_root.position.y = lerpf(model_root.position.y, 0.0, delta * 8.0)
				model_root.rotation.z = lerpf(model_root.rotation.z, 0.0, delta * 8.0)
	else:
		var body: Node3D = rig["body_pivot"]
		var head: Node3D = rig["head_pivot"]
		var l_arm: Node3D = rig["left_arm"]
		var r_arm: Node3D = rig["right_arm"]
		var l_thigh: Node3D = rig["left_thigh"]
		var r_thigh: Node3D = rig["right_thigh"]
		var l_shin: Node3D = rig["left_shin"]
		var r_shin: Node3D = rig["right_shin"]

		if moving:
			agent["walk_cycle"] = float(agent["walk_cycle"]) + delta * 6.8
			var sw := sin(float(agent["walk_cycle"])) * 0.44
			body.position.y = 0.86 + absf(sw) * 0.032
			l_thigh.rotation.x = sw
			r_thigh.rotation.x = -sw
			l_shin.rotation.x = maxf(0.0, -sw) * 0.45
			r_shin.rotation.x = maxf(0.0, sw) * 0.45
			l_arm.rotation.x = -sw * 0.72
			r_arm.rotation.x = sw * 0.72
			head.rotation.y = lerpf(head.rotation.y, 0.0, delta * 4.0)
		elif agent["is_party_dancer"] and float(agent["look_at_player_timer"]) <= 0.0:
			var groove := sin(idle_t * 5.2)
			body.position.y = 0.86 + absf(groove) * 0.042
			body.rotation.z = groove * 0.055
			l_arm.rotation.x = -0.82 + groove * 0.25
			r_arm.rotation.x = -0.82 - groove * 0.25
			l_arm.rotation.z = -0.20
			r_arm.rotation.z = 0.20
			head.rotation.y = sin(idle_t * 2.5) * 0.22
		else:
			body.position.y = lerpf(body.position.y, 0.86 + sin(idle_t * 1.8) * 0.008, delta * 5.0)
			body.rotation.z = lerpf(body.rotation.z, 0.0, delta * 6.0)
			l_thigh.rotation.x = lerpf(l_thigh.rotation.x, 0.0, delta * 6.0)
			r_thigh.rotation.x = lerpf(r_thigh.rotation.x, 0.0, delta * 6.0)
			l_shin.rotation.x = lerpf(l_shin.rotation.x, 0.0, delta * 6.0)
			r_shin.rotation.x = lerpf(r_shin.rotation.x, 0.0, delta * 6.0)
			if float(agent["look_at_player_timer"]) > 0.0:
				r_arm.rotation.x = -1.15 + sin(idle_t * 8.0) * 0.24
				l_arm.rotation.x = -0.25
			elif agent["is_tong_mama"]:
				r_arm.rotation.x = -0.65 + sin(idle_t * 4.5) * 0.16
				l_arm.rotation.x = -0.35 + cos(idle_t * 2.2) * 0.08
			else:
				l_arm.rotation.x = lerpf(l_arm.rotation.x, sin(idle_t * 1.3) * 0.06, delta * 5.0)
				r_arm.rotation.x = lerpf(r_arm.rotation.x, -sin(idle_t * 1.3) * 0.06, delta * 5.0)
			head.rotation.y = sin(idle_t * 0.85) * 0.20

	var bubble: Label3D = agent["bubble"]
	if float(agent["bubble_timer"]) > 0.0:
		agent["bubble_timer"] = float(agent["bubble_timer"]) - delta
		var t: float = agent["bubble_timer"]
		bubble.visible = t > 0.0
		bubble.modulate = Color(1.0, 0.95, 0.78, clampf(t / 0.6, 0.0, 1.0))
		bubble.position.y = 2.08 + sin(idle_t * 2.8) * 0.03
