class_name ParaAudioManager
extends Node
## Moholla Soundscape, Spoken Bangla/Indian Ordering Voices, Background Conversations,
## Rooftop Party Groove, and Street Cat/Dog SFX Manager for "Tong & Turf"
## (Godot 4.3+, Compatibility renderer — macOS, Web HTML5 & Android).

const SAMPLE_RATE := 16000

const CONV_PATHS: Array[String] = [
	"res://audio/conv_1.wav",
	"res://audio/conv_2.wav",
	"res://audio/conv_3.wav",
	"res://audio/conv_4.wav",
	"res://audio/conv_5.wav",
	"res://audio/conv_6.wav",
]

var _bed_player: AudioStreamPlayer
var _chatter_player: AudioStreamPlayer
var _conv_player: AudioStreamPlayer
var _party_player: AudioStreamPlayer
var _event_player: AudioStreamPlayer
var _voice_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _animal_player: AudioStreamPlayer
var _fw_launch_player: AudioStreamPlayer
var _fw_boom_player: AudioStreamPlayer

var _invite_streams: Dictionary = {}
var _talk_streams: Dictionary = {}
var _order_streams: Dictionary = {}
var _market_streams: Dictionary = {}
var _fw_voice_streams: Dictionary = {}
var _dog_bark_streams: Array[AudioStream] = []
var _cat_meow_streams: Array[AudioStream] = []
var _cheer_entries: Array[Dictionary] = []
var _wav_crowd_clap: AudioStreamWAV
var _no_fish_stream: AudioStream
var _seller_ask_stream: AudioStream
var _exit_male_entries: Array[Dictionary] = []
var _exit_female_entries: Array[Dictionary] = []
var _last_exit_m_idx: int = -1
var _last_exit_f_idx: int = -1

var _wav_rickshaw_bell: AudioStreamWAV
var _wav_bird_chirp: AudioStreamWAV
var _wav_crickets: AudioStreamWAV
var _wav_tea_clink: AudioStreamWAV
var _wav_ui_pop: AudioStreamWAV
var _wav_dog_bark: AudioStreamWAV
var _wav_cat_meow: AudioStreamWAV
var _wav_carrom_hit: AudioStreamWAV
var _wav_carrom_pocket: AudioStreamWAV
var _wav_dice_roll: AudioStreamWAV
var _wav_water_splash: AudioStreamWAV
var _wav_racket_hit: AudioStreamWAV
var _wav_bbq_sizzle: AudioStreamWAV
var _wav_fw_launch: AudioStreamWAV
var _wav_fw_boom: AudioStreamWAV

var _event_timer: float = 6.0
var _current_mood: int = 1
var _enabled: bool = true
var _party_mix: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()

	_bed_player = _make_player("MohollaBedPlayer", -32.0)
	_chatter_player = _make_player("ParaChatterPlayer", -36.0)
	_conv_player = _make_player("MohollaConvPlayer", -13.0)
	_party_player = _make_player("RooftopPartyPlayer", -44.0)
	_event_player = _make_player("MohollaEventPlayer", -29.0)
	_voice_player = _make_player("OrderVoicePlayer", -8.0)
	_sfx_player = _make_player("TongSfxPlayer", -13.0)
	_animal_player = _make_player("AnimalSfxPlayer", -12.0)
	_fw_launch_player = _make_player("FireworkLaunchPlayer", -10.5)
	_fw_boom_player = _make_player("FireworkBoomPlayer", -7.5)

	# Load real spoken Bangla/Indian voice clips from res://audio/
	_load_voice_clips()

	# Synthesize lightweight procedural beds, rooftop party beat, rickshaw bell, and cat/dog SFX
	_bed_player.stream = _gen_moholla_bed_loop(4.0)
	_chatter_player.stream = _gen_para_chatter_loop(4.5)
	_party_player.stream = _gen_rooftop_party_loop(4.0)
	_wav_rickshaw_bell = _gen_rickshaw_bell()
	_wav_bird_chirp = _gen_evening_bird()
	_wav_crickets = _gen_winter_crickets()
	_wav_tea_clink = _gen_tea_cup_clink()
	_wav_ui_pop = _gen_soft_pop()
	_wav_dog_bark = _gen_dog_bark()
	_wav_cat_meow = _gen_cat_meow()
	_wav_carrom_hit = _gen_carrom_clack()
	_wav_carrom_pocket = _gen_carrom_pocket()
	_wav_dice_roll = _gen_dice_roll()
	_wav_water_splash = _gen_water_splash()
	_wav_racket_hit = _gen_racket_hit()
	_wav_bbq_sizzle = _gen_bbq_sizzle()
	_wav_fw_launch = _gen_firework_launch()
	_wav_fw_boom = _gen_firework_boom()
	_wav_crowd_clap = _gen_crowd_applause()

	var gs := get_node_or_null("/root/GameState")
	if gs:
		_enabled = bool(gs.sound_enabled)
		_current_mood = int(gs.current_mood_index)
		if gs.has_signal("audio_toggled"):
			gs.audio_toggled.connect(_on_audio_toggled)
		if gs.has_signal("mood_changed"):
			gs.mood_changed.connect(_on_mood_changed)
		if gs.has_signal("item_purchased"):
			gs.item_purchased.connect(_on_item_purchased)
		if gs.has_signal("appearance_changed"):
			gs.appearance_changed.connect(func(_g, _o) -> void: play_ui_pop())
		if gs.has_signal("minigame_launched"):
			gs.minigame_launched.connect(func(_id, _d) -> void: play_tea_clink())
		if gs.has_signal("animal_touched"):
			gs.animal_touched.connect(_on_animal_touched)
		if gs.has_signal("neighbor_invitation_triggered"):
			gs.neighbor_invitation_triggered.connect(_on_neighbor_invitation)

	_apply_audio_state()


func _process(delta: float) -> void:
	if not _enabled:
		return

	# Crossfade rooftop party beat smoothly (kept gently low in background!)
	var on_rooftop := _is_player_on_rooftop()
	_party_mix = move_toward(_party_mix, 1.0 if on_rooftop else 0.0, delta * 1.4)
	if _party_mix > 0.02:
		if not _party_player.playing:
			_party_player.play()
		_party_player.volume_db = lerpf(-44.0, -27.5, _party_mix)
	elif _party_player.playing:
		_party_player.stop()

	# Play gentle, widely spaced street ambience events (soft rickshaw bell, birds, winter crickets).
	_event_timer -= delta
	if _event_timer <= 0.0:
		_play_random_moholla_event()
		_event_timer = _rng.randf_range(15.0, 24.0)


func _on_item_purchased(item_id: String, _item_data: Dictionary, _count: int) -> void:
	if not _enabled:
		return
	play_order_voice(item_id)
	play_tea_clink()


## Speaks "ওই মামা, <খাবার> দিন!" in 100% pure Bangla matching Male/Female voice pitch!
func play_order_voice(item_id: String) -> void:
	if not _enabled:
		return
	var gs := get_node_or_null("/root/GameState")
	var gender: String = gs.player_gender if gs else "male"
	var key := "%s_%s" % [item_id, gender]
	var stream: AudioStream = _order_streams.get(key, _order_streams.get(item_id, null))
	if stream != null:
		_voice_player.stream = stream
		# Natural warm pitch separation for Male vs Female pure Bengali voice
		_voice_player.pitch_scale = _rng.randf_range(0.79, 0.84) if gender == "male" else _rng.randf_range(1.00, 1.05)
		_voice_player.play()


func _on_animal_touched(species: String, _animal_name: String) -> void:
	if not _enabled:
		return
	if species == "dog":
		if not _dog_bark_streams.is_empty():
			_animal_player.stream = _dog_bark_streams[_rng.randi_range(0, _dog_bark_streams.size() - 1)]
		else:
			_animal_player.stream = _wav_dog_bark
		_animal_player.volume_db = -9.5
		_animal_player.pitch_scale = _rng.randf_range(0.92, 1.09)
	else:
		if not _cat_meow_streams.is_empty():
			_animal_player.stream = _cat_meow_streams[_rng.randi_range(0, _cat_meow_streams.size() - 1)]
		else:
			_animal_player.stream = _wav_cat_meow
		_animal_player.volume_db = -10.5
		_animal_player.pitch_scale = _rng.randf_range(0.94, 1.08)
	_animal_player.play()


func play_tea_clink() -> void:
	if not _enabled or _wav_tea_clink == null:
		return
	_sfx_player.stream = _wav_tea_clink
	_sfx_player.pitch_scale = _rng.randf_range(0.96, 1.06)
	_sfx_player.play()


func play_ui_pop() -> void:
	if not _enabled or _wav_ui_pop == null:
		return
	_sfx_player.stream = _wav_ui_pop
	_sfx_player.pitch_scale = _rng.randf_range(0.95, 1.12)
	_sfx_player.play()


func play_carrom_hit(strength: float = 0.8) -> void:
	if not _enabled or _wav_carrom_hit == null:
		return
	_sfx_player.stream = _wav_carrom_hit
	_sfx_player.volume_db = lerpf(-19.0, -9.0, clampf(strength, 0.1, 1.0))
	_sfx_player.pitch_scale = _rng.randf_range(0.92, 1.15)
	_sfx_player.play()


func play_carrom_pocket() -> void:
	if not _enabled or _wav_carrom_pocket == null:
		return
	_animal_player.stream = _wav_carrom_pocket
	_animal_player.volume_db = -9.0
	_animal_player.pitch_scale = _rng.randf_range(0.96, 1.06)
	_animal_player.play()


func play_dice_roll() -> void:
	if not _enabled or _wav_dice_roll == null:
		return
	_sfx_player.stream = _wav_dice_roll
	_sfx_player.volume_db = -10.0
	_sfx_player.pitch_scale = _rng.randf_range(0.92, 1.12)
	_sfx_player.play()


func play_water_splash() -> void:
	if not _enabled or _wav_water_splash == null:
		return
	_sfx_player.stream = _wav_water_splash
	_sfx_player.volume_db = -8.5
	_sfx_player.pitch_scale = _rng.randf_range(0.90, 1.12)
	_sfx_player.play()


func play_racket_hit() -> void:
	if not _enabled or _wav_racket_hit == null:
		return
	_sfx_player.stream = _wav_racket_hit
	_sfx_player.volume_db = -9.5
	_sfx_player.pitch_scale = _rng.randf_range(0.92, 1.15)
	_sfx_player.play()


func play_bbq_sizzle() -> void:
	if not _enabled or _wav_bbq_sizzle == null:
		return
	_sfx_player.stream = _wav_bbq_sizzle
	_sfx_player.volume_db = -12.0
	_sfx_player.pitch_scale = _rng.randf_range(0.95, 1.05)
	_sfx_player.play()


func play_firework_launch() -> void:
	if not _enabled or _wav_fw_launch == null:
		return
	_fw_launch_player.stream = _wav_fw_launch
	_fw_launch_player.volume_db = -10.5
	_fw_launch_player.pitch_scale = _rng.randf_range(0.92, 1.14)
	_fw_launch_player.play()


func play_firework_boom() -> void:
	if not _enabled or _wav_fw_boom == null:
		return
	_fw_boom_player.stream = _wav_fw_boom
	_fw_boom_player.volume_db = -7.0
	_fw_boom_player.pitch_scale = _rng.randf_range(0.86, 1.12)
	_fw_boom_player.play()


## Plays sideline neighborhood applause + optional Bangla cheering voice during Badminton!
func play_crowd_cheer(with_voice: bool = true) -> void:
	if not _enabled:
		return
	if _wav_crowd_clap != null:
		_animal_player.stream = _wav_crowd_clap
		_animal_player.volume_db = -11.5
		_animal_player.pitch_scale = _rng.randf_range(0.95, 1.06)
		_animal_player.play()
	if with_voice and not _cheer_entries.is_empty() and not _conv_player.playing:
		var pick: Dictionary = _cheer_entries[_rng.randi_range(0, _cheer_entries.size() - 1)]
		var st: AudioStream = pick.get("stream", null)
		if st != null:
			_conv_player.stream = st
			_conv_player.volume_db = -10.0
			_conv_player.pitch_scale = float(pick.get("pitch", 0.82))
			_conv_player.play()


## Speaks pure-Bangla Fish Market bargaining voice (offer / raise / deal / walk) in Male/Female tone!
func play_market_voice(gender: String = "male", kind: String = "offer") -> void:
	if not _enabled:
		return
	var g_tag := "f" if gender == "female" else "m"
	var key := "market_%s_%s" % [g_tag, kind]
	var stream: AudioStream = _market_streams.get(key, null)
	if stream != null:
		_conv_player.stop()
		_conv_player.stream = stream
		_conv_player.volume_db = -8.5
		_conv_player.pitch_scale = _rng.randf_range(1.00, 1.06) if g_tag == "f" else _rng.randf_range(0.77, 0.83)
		_conv_player.play()
	if kind == "deal":
		play_tea_clink()


## Speaks "আর মাছ নেই বিক্রির জন্য, পুকুর থেকে ধরে আনি!" in the player's own voice tone!
func play_no_fish_voice() -> void:
	if not _enabled or _no_fish_stream == null:
		return
	var gs := get_node_or_null("/root/GameState")
	var is_fem: bool = (gs != null and gs.player_gender == "female")
	_conv_player.stop()
	_voice_player.stop()
	_voice_player.stream = _no_fish_stream
	_voice_player.volume_db = -7.5
	_voice_player.pitch_scale = _rng.randf_range(1.00, 1.05) if is_fem else _rng.randf_range(0.79, 0.84)
	_voice_player.play()


## Speaks the player's bargaining line ("পুকুরের তাজা মাছ, দামটা আরেকটু বাড়িয়ে দিন!") in player's voice tone!
func play_seller_bargain_voice() -> void:
	if not _enabled or _seller_ask_stream == null:
		return
	var gs := get_node_or_null("/root/GameState")
	var is_fem: bool = (gs != null and gs.player_gender == "female")
	_conv_player.stop()
	_voice_player.stop()
	_voice_player.stream = _seller_ask_stream
	_voice_player.volume_db = -8.0
	_voice_player.pitch_scale = _rng.randf_range(1.00, 1.05) if is_fem else _rng.randf_range(0.79, 0.84)
	_voice_player.play()


## Speaks pure-Bangla Rooftop Fireworks voice ("rocket" / "star" / "grand" / "empty") in player's voice tone!
func play_firework_voice(kind: String) -> void:
	if not _enabled:
		return
	var stream: AudioStream = _fw_voice_streams.get(kind, null)
	if stream == null:
		return
	var gs := get_node_or_null("/root/GameState")
	var is_fem: bool = (gs != null and gs.player_gender == "female")
	_voice_player.stop()
	_voice_player.stream = stream
	_voice_player.volume_db = -8.0
	_voice_player.pitch_scale = _rng.randf_range(1.00, 1.05) if is_fem else _rng.randf_range(0.79, 0.84)
	_voice_player.play()


func is_voice_playing() -> bool:
	return (is_instance_valid(_conv_player) and _conv_player.playing) or (is_instance_valid(_voice_player) and _voice_player.playing)


## Plays a varied, non-repeating pure-Bangla exit tease in the opponent's Male or Female voice!
func play_exit_tease(opponent_gender: String = "male", speaker_name: String = "") -> void:
	var is_fem := (opponent_gender == "female")
	var pool: Array[Dictionary] = _exit_female_entries if is_fem else _exit_male_entries
	if pool.is_empty():
		return

	var last_i := _last_exit_f_idx if is_fem else _last_exit_m_idx
	var pick := _rng.randi_range(0, pool.size() - 1)
	if pool.size() > 1 and pick == last_i:
		pick = (pick + 1) % pool.size()
	if is_fem:
		_last_exit_f_idx = pick
	else:
		_last_exit_m_idx = pick

	var entry: Dictionary = pool[pick]
	var stream: AudioStream = entry.get("stream", null)
	if _enabled and stream != null:
		_conv_player.stop()
		_conv_player.stream = stream
		_conv_player.volume_db = -8.5
		_conv_player.pitch_scale = float(entry.get("pitch", 1.03 if is_fem else 0.80))
		_conv_player.play()

	var line_txt: String = String(entry.get("text", "আরে খেলবে না তো বললেই পারতে, হারার আগেই হেরে গেলে!"))
	var gs := get_node_or_null("/root/GameState")
	if gs and gs.has_signal("toast_requested"):
		var display_msg := ("%s: \"%s\"" % [speaker_name, line_txt]) if not speaker_name.is_empty() else line_txt
		gs.toast_requested.emit(display_msg, false)


func _on_neighbor_invitation(invite_data: Dictionary) -> void:
	if not _enabled or _voice_player.playing or _conv_player.playing:
		return
	var clip_key: String = String(invite_data.get("voice_clip", ""))
	var invite_key: String = String(invite_data.get("invite_id", "carrom"))
	var gender: String = String(invite_data.get("gender", "male"))
	var base_pitch: float = float(invite_data.get("voice_pitch", 0.82 if gender == "male" else 1.02))
	var stream: AudioStream = _talk_streams.get(clip_key, _invite_streams.get(invite_key, null))
	if stream != null:
		_conv_player.stream = stream
		_conv_player.volume_db = -13.0
		_conv_player.pitch_scale = clampf(base_pitch + _rng.randf_range(-0.02, 0.02), 0.72, 1.14)
		_conv_player.play()


func _load_voice_clips() -> void:
	var male_specs := [
		{ "file": "exit_m_1", "pitch": 0.78, "text": "আরে খেলবে না তো বললেই পারতে, হারার আগেই হেরে গেলে!" },
		{ "file": "exit_m_2", "pitch": 0.84, "text": "কী ব্যাপার ভাই, আগেই হাল ছেড়ে পালাচ্ছো নাকি? খেলাটা তো শেষ করে যাও!" },
		{ "file": "exit_m_3", "pitch": 0.74, "text": "হা হা! চা খেয়ে শক্তি নিয়ে আবার এসো, আজকে কিন্তু আমিই জিততাম!" },
	]
	for sp in male_specs:
		var p := "res://audio/%s.wav" % sp["file"]
		var s: AudioStream = load(p) as AudioStream if ResourceLoader.exists(p) else null
		_exit_male_entries.append({ "stream": s, "pitch": sp["pitch"], "text": sp["text"] })

	var female_specs := [
		{ "file": "exit_f_1", "pitch": 1.02, "text": "আরে খেলবে না তো বললেই পারতে, হারার আগেই হেরে গেলে!" },
		{ "file": "exit_f_2", "pitch": 1.08, "text": "ওমা, এত তাড়াতাড়ি হার মেনে নিলে? সাহস থাকলে আরেকবার বসো!" },
		{ "file": "exit_f_3", "pitch": 0.98, "text": "কী হলো, খেলা ছেড়ে পালাচ্ছো কেন? সবাই কিন্তু দেখে ফেললো!" },
	]
	for sp in female_specs:
		var p := "res://audio/%s.wav" % sp["file"]
		var s: AudioStream = load(p) as AudioStream if ResourceLoader.exists(p) else null
		_exit_female_entries.append({ "stream": s, "pitch": sp["pitch"], "text": sp["text"] })

	for inv_key in ["carrom", "ludo", "chess", "fishing", "badminton", "juice"]:
		var ipath := "res://audio/invite_%s.wav" % inv_key
		if ResourceLoader.exists(ipath):
			var s := load(ipath) as AudioStream
			if s != null:
				_invite_streams[inv_key] = s

	for talk_key in [
		"talk_mama_1", "talk_mama_2", "talk_carrom_1", "talk_carrom_2",
		"talk_ludo_1", "talk_ludo_2", "talk_chess_1", "talk_chess_2",
		"talk_fish_1", "talk_fish_2", "talk_badminton_1", "talk_badminton_2",
		"talk_mudir_1", "talk_party_1", "talk_shapludo_1", "talk_bbq_1",
		"talk_shologuti_1", "talk_shologuti_2", "talk_fireworks_1", "talk_fireworks_2"
	]:
		var tpath := "res://audio/%s.wav" % talk_key
		if ResourceLoader.exists(tpath):
			var ts := load(tpath) as AudioStream
			if ts != null:
				_talk_streams[talk_key] = ts

	for item_id in ["dudh_cha", "lal_cha", "malai_cha", "singara"]:
		for gender in ["male", "female"]:
			var path := "res://audio/order_%s_%s.wav" % [item_id, gender]
			if ResourceLoader.exists(path):
				var s := load(path) as AudioStream
				if s != null:
					_order_streams["%s_%s" % [item_id, gender]] = s

	for snack_id in ["chanachur", "biscuit", "mango_juice"]:
		var spath := "res://audio/order_%s.wav" % snack_id
		if ResourceLoader.exists(spath):
			var s := load(spath) as AudioStream
			if s != null:
				_order_streams[snack_id] = s

	if ResourceLoader.exists("res://audio/order_firework.wav"):
		var fw_s := load("res://audio/order_firework.wav") as AudioStream
		if fw_s != null:
			for fw_id in ["firework_rocket", "firework_star", "firework_grand"]:
				_order_streams[fw_id] = fw_s

	for g_tag in ["m", "f"]:
		for m_kind in ["offer", "raise", "deal", "walk"]:
			var m_key := "market_%s_%s" % [g_tag, m_kind]
			var m_path := "res://audio/%s.wav" % m_key
			if ResourceLoader.exists(m_path):
				var ms := load(m_path) as AudioStream
				if ms != null:
					_market_streams[m_key] = ms

	if ResourceLoader.exists("res://audio/market_no_fish.wav"):
		_no_fish_stream = load("res://audio/market_no_fish.wav") as AudioStream
	if ResourceLoader.exists("res://audio/market_seller_ask.wav"):
		_seller_ask_stream = load("res://audio/market_seller_ask.wav") as AudioStream

	var fw_map := {
		"rocket": "res://audio/fw_launch_rocket.wav",
		"star": "res://audio/fw_launch_star.wav",
		"grand": "res://audio/fw_launch_grand.wav",
		"empty": "res://audio/fw_empty.wav",
	}
	for fwk in fw_map.keys():
		var fwp: String = fw_map[fwk]
		if ResourceLoader.exists(fwp):
			var fws := load(fwp) as AudioStream
			if fws != null:
				_fw_voice_streams[fwk] = fws

	for dp in ["res://audio/sfx_dog_bark_1.wav", "res://audio/sfx_dog_bark_2.wav"]:
		if ResourceLoader.exists(dp):
			var ds := load(dp) as AudioStream
			if ds != null:
				_dog_bark_streams.append(ds)
	for cp in ["res://audio/sfx_cat_meow_1.wav", "res://audio/sfx_cat_meow_2.wav"]:
		if ResourceLoader.exists(cp):
			var cs := load(cp) as AudioStream
			if cs != null:
				_cat_meow_streams.append(cs)

	var cheer_specs := [
		{ "file": "cheer_m_1", "pitch": 0.80 },
		{ "file": "cheer_f_1", "pitch": 1.03 },
		{ "file": "cheer_m_2", "pitch": 0.77 },
	]
	for cs in cheer_specs:
		var chp := "res://audio/%s.wav" % cs["file"]
		if ResourceLoader.exists(chp):
			var chs := load(chp) as AudioStream
			if chs != null:
				_cheer_entries.append({ "stream": chs, "pitch": cs["pitch"] })


func _is_player_on_rooftop() -> bool:
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and players[0] is Node3D:
		return (players[0] as Node3D).global_position.y > 4.5
	return false


func _on_audio_toggled(is_on: bool) -> void:
	_enabled = is_on
	_apply_audio_state()


func _on_mood_changed(mood_idx: int) -> void:
	_current_mood = mood_idx
	_apply_audio_state()


func _apply_audio_state() -> void:
	if not _enabled:
		for p in [_bed_player, _chatter_player, _conv_player, _party_player, _event_player, _voice_player]:
			p.stop()
		return

	match _current_mood:
		0:
			_bed_player.volume_db = -31.5
			_chatter_player.volume_db = -38.0
		1:
			_bed_player.volume_db = -32.5
			_chatter_player.volume_db = -38.0
		_:
			_bed_player.volume_db = -34.0
			_chatter_player.volume_db = -40.0

	if not _bed_player.playing:
		_bed_player.play()
	# Keep background chatter murmur silent; conversations play when approaching neighbors!
	if _chatter_player.playing:
		_chatter_player.stop()


func _play_random_moholla_event() -> void:
	if _event_player.playing:
		return
	var roll := _rng.randf()
	if _current_mood == 2:
		if roll < 0.65:
			_event_player.stream = _wav_crickets
			_event_player.volume_db = -25.0
		else:
			_event_player.stream = _wav_rickshaw_bell
			_event_player.volume_db = -24.5
	else:
		if roll < 0.55:
			_event_player.stream = _wav_rickshaw_bell
			_event_player.volume_db = -23.5
		else:
			_event_player.stream = _wav_bird_chirp
			_event_player.volume_db = -25.5
	_event_player.pitch_scale = _rng.randf_range(0.92, 1.10)
	_event_player.play()


func _make_player(p_name: String, vol_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = p_name
	p.volume_db = vol_db
	add_child(p)
	return p


#region Procedural 16-bit WAV Synthesizers

## Expressive double-bark ("Gheu! Gheu! / Woof! Woof!") for street dogs.
func _gen_dog_bark() -> AudioStreamWAV:
	var dur := 0.68
	var n := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)

	var bp := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var sig := 0.0
		for bark_start in [0.02, 0.30]:
			var dt: float = t - bark_start
			if dt >= 0.0 and dt < 0.23:
				var u := dt / 0.23
				var env := sin(PI * pow(u, 0.55)) * exp(-dt * 4.2)
				# Pitch drop characteristic of a real dog bark (240 Hz -> 115 Hz)
				var f0 := lerpf(245.0, 118.0, pow(u, 0.7))
				var formant := lerpf(720.0, 410.0, u)
				var glottal := sin(TAU * f0 * dt) * 0.55 + sin(TAU * f0 * 2.0 * dt) * 0.30 + sin(TAU * formant * dt) * 0.38
				var rasp := _rng.randf_range(-0.32, 0.32)
				sig += (glottal + rasp) * env * 0.82
		lp = lerpf(lp, sig, 0.28)
		bp = lerpf(bp, lp, 0.42)
		samples[i] = clampf(bp * 1.15, -0.95, 0.95)
	return _pack_wav(samples, false)


## Expressive harmonic pitch-gliding "Meee-aaooow!" for street cats.
func _gen_cat_meow() -> AudioStreamWAV:
	var dur := 0.72
	var n := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)

	var phase1 := 0.0
	var phase2 := 0.0
	var phase3 := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var u := clampf(t / dur, 0.0, 1.0)
		var env := sin(PI * pow(u, 0.72)) * (1.0 - 0.15 * u)
		# Classic feline pitch arch: 510 Hz -> 880 Hz peak -> 430 Hz tail
		var f0: float
		if u < 0.38:
			f0 = lerpf(510.0, 880.0, sin(PI * 0.5 * (u / 0.38)))
		else:
			f0 = lerpf(880.0, 430.0, (u - 0.38) / 0.62)
		f0 += sin(TAU * 6.5 * t) * 14.0 # Natural gentle feline vibrato

		phase1 += TAU * f0 / float(SAMPLE_RATE)
		phase2 += TAU * (f0 * 2.0) / float(SAMPLE_RATE)
		phase3 += TAU * (f0 * 3.0) / float(SAMPLE_RATE)
		var tone := sin(phase1) * 0.50 + sin(phase2) * 0.32 + sin(phase3) * 0.14
		var nasality := _rng.randf_range(-0.04, 0.04)
		samples[i] = clampf((tone + nasality) * env * 0.68, -0.95, 0.95)
	return _pack_wav(samples, false)


## Catchy warm lo-fi rooftop party beat (kick, tabla-like bounce & warm synth chords).
func _gen_rooftop_party_loop(duration_sec: float) -> AudioStreamWAV:
	var n := int(duration_sec * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)

	var bpm := 120.0
	var beat_dur := 60.0 / bpm # 0.5s per beat, 8 beats in 4s
	var chords := [
		[220.0, 261.63, 329.63], # Am
		[174.61, 220.0, 261.63], # F
		[196.0, 246.94, 293.66], # G
		[164.81, 196.0, 246.94], # Em
	]
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var beat_pos := fmod(t, beat_dur)
		var beat_idx := int(floor(t / beat_dur))
		var chord_idx := (beat_idx / 2) % chords.size()

		# Soft dance kick on every beat
		var kick_f := lerpf(125.0, 46.0, minf(1.0, beat_pos * 10.0))
		var kick := sin(TAU * kick_f * beat_pos) * exp(-beat_pos * 11.0) * 0.42

		# Crisp off-beat hi-hat / percussive shaker
		var half_pos := fmod(t + beat_dur * 0.5, beat_dur)
		var hat := _rng.randf_range(-1.0, 1.0) * exp(-half_pos * 38.0) * 0.14

		# Warm electric piano / rooftop synth pad chord
		var chord_sig := 0.0
		var c_notes: Array = chords[chord_idx]
		for freq in c_notes:
			chord_sig += sin(TAU * float(freq) * t) * 0.11
		var groove_gate := 0.65 + 0.35 * sin(TAU * 2.0 * t)

		samples[i] = clampf(kick + hat + chord_sig * groove_gate, -0.9, 0.9)

	_apply_loop_crossfade(samples, int(0.06 * SAMPLE_RATE))
	return _pack_wav(samples, true)


func _gen_moholla_bed_loop(duration_sec: float) -> AudioStreamWAV:
	var n := int(duration_sec * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)

	# Ultra-smooth warm evening breeze (zero harsh noise or kettle hiss!)
	var lp1 := 0.0
	var lp2 := 0.0
	var lp3 := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var white := _rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, white, 0.025)
		lp2 = lerpf(lp2, lp1, 0.022)
		lp3 = lerpf(lp3, lp2, 0.020)
		var breeze := 0.78 + 0.22 * sin(TAU * t / duration_sec)
		samples[i] = lp3 * 1.15 * breeze
	_apply_loop_crossfade(samples, int(0.24 * SAMPLE_RATE))
	return _pack_wav(samples, true)


func _gen_para_chatter_loop(duration_sec: float) -> AudioStreamWAV:
	var n := int(duration_sec * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)

	var voices := [
		{ "f0": 135.0, "formant": 520.0, "rate": 3.8, "phase": 0.2, "gain": 0.16 },
		{ "f0": 215.0, "formant": 780.0, "rate": 4.6, "phase": 1.9, "gain": 0.13 },
		{ "f0": 162.0, "formant": 640.0, "rate": 3.1, "phase": 3.4, "gain": 0.14 },
	]
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var mix := 0.0
		for v in voices:
			var syllable := maxf(0.0, sin(TAU * float(v["rate"]) * t + float(v["phase"])))
			var phrase_gate := clampf(sin(TAU * (0.45 * t + float(v["phase"]) * 0.25)) + 0.35, 0.0, 1.0)
			var env := syllable * syllable * phrase_gate
			var pitch_mod: float = float(v["f0"]) * (1.0 + 0.08 * sin(TAU * 1.4 * t + float(v["phase"])))
			var buzz := sin(TAU * pitch_mod * t) * 0.55 + sin(TAU * float(v["formant"]) * t) * 0.45
			mix += (buzz + _rng.randf_range(-0.15, 0.15)) * env * float(v["gain"])
		lp = lerpf(lp, mix, 0.16)
		samples[i] = clampf(lp, -0.8, 0.8)
	_apply_loop_crossfade(samples, int(0.22 * SAMPLE_RATE))
	return _pack_wav(samples, true)


func _gen_rickshaw_bell() -> AudioStreamWAV:
	var dur := 0.85
	var n := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var sig := 0.0
		for hit_t in [0.02, 0.22]:
			var dt: float = t - hit_t
			if dt >= 0.0:
				var env := exp(-dt * 9.5) * minf(1.0, dt * 220.0)
				var ring := sin(TAU * 2180.0 * dt) * 0.55 + sin(TAU * 3290.0 * dt) * 0.30 + sin(TAU * 4620.0 * dt) * 0.15
				sig += ring * env * 0.48
		samples[i] = clampf(sig, -0.9, 0.9)
	return _pack_wav(samples, false)


func _gen_evening_bird() -> AudioStreamWAV:
	var dur := 0.65
	var n := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := 0.0
		var freq := 2400.0
		if t < 0.22:
			env = sin(PI * (t / 0.22))
			freq = lerpf(2100.0, 2950.0, t / 0.22)
		elif t > 0.30 and t < 0.56:
			var u := (t - 0.30) / 0.26
			env = sin(PI * u) * 0.85
			freq = lerpf(2850.0, 2050.0, u)
		phase += TAU * freq / float(SAMPLE_RATE)
		samples[i] = sin(phase) * env * 0.26
	return _pack_wav(samples, false)


func _gen_winter_crickets() -> AudioStreamWAV:
	var dur := 0.95
	var n := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var pulse := maxf(0.0, sin(TAU * 14.0 * t))
		var gate := sin(PI * clampf(t / dur, 0.0, 1.0))
		var tone := sin(TAU * 3850.0 * t) * 0.6 + sin(TAU * 4120.0 * t) * 0.4
		samples[i] = tone * pulse * gate * 0.20
	return _pack_wav(samples, false)


func _gen_tea_cup_clink() -> AudioStreamWAV:
	var dur := 0.42
	var n := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var clink := (sin(TAU * 1580.0 * t) * 0.55 + sin(TAU * 2640.0 * t) * 0.35) * exp(-t * 18.0) * 0.42
		var clink2 := 0.0
		if t > 0.11:
			var dt := t - 0.11
			clink2 = (sin(TAU * 1820.0 * dt) * 0.5 + sin(TAU * 2980.0 * dt) * 0.3) * exp(-dt * 22.0) * 0.35
		samples[i] = clampf(clink + clink2, -0.9, 0.9)
	return _pack_wav(samples, false)


func _gen_soft_pop() -> AudioStreamWAV:
	var dur := 0.14
	var n := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var freq := lerpf(420.0, 740.0, t / dur)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := exp(-t * 24.0) * minf(1.0, t * 200.0)
		samples[i] = sin(phase) * env * 0.35
	return _pack_wav(samples, false)


## Crisp wooden Carrom striker/coin clack SFX.
func _gen_carrom_clack() -> AudioStreamWAV:
	var dur := 0.08
	var n := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 58.0)
		var wood := sin(TAU * 1120.0 * t) * 0.55 + sin(TAU * 2450.0 * t) * 0.35 + _rng.randf_range(-0.35, 0.35)
		samples[i] = clampf(wood * env * 0.78, -0.95, 0.95)
	return _pack_wav(samples, false)


## Satisfying soft thud + bright chime when pocketing a Carrom coin!
func _gen_carrom_pocket() -> AudioStreamWAV:
	var dur := 0.28
	var n := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var thud := sin(TAU * 185.0 * t) * exp(-t * 24.0) * 0.45
		var chime := (sin(TAU * 880.0 * t) * 0.35 + sin(TAU * 1320.0 * t) * 0.25) * exp(-t * 11.0)
		samples[i] = clampf(thud + chime, -0.95, 0.95)
	return _pack_wav(samples, false)


## Crisp Ludo wooden dice rattle SFX.
func _gen_dice_roll() -> AudioStreamWAV:
	var dur := 0.34
	var n := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var sig := 0.0
		for click_t in [0.01, 0.07, 0.14, 0.22, 0.28]:
			var dt: float = t - click_t
			if dt >= 0.0 and dt < 0.045:
				var env := exp(-dt * 85.0)
				sig += (sin(TAU * 1350.0 * dt) * 0.5 + _rng.randf_range(-0.4, 0.4)) * env * 0.55
		samples[i] = clampf(sig, -0.95, 0.95)
	return _pack_wav(samples, false)


## Crisp water splash SFX for 3D pond fishing cast & fish catch!
func _gen_water_splash() -> AudioStreamWAV:
	var dur := 0.55
	var n := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 6.5) * minf(1.0, t * 90.0)
		var plop := sin(TAU * lerpf(280.0, 620.0, minf(1.0, t * 7.0)) * t) * exp(-t * 18.0) * 0.45
		var spray := _rng.randf_range(-0.65, 0.65)
		lp = lerpf(lp, spray, 0.22)
		samples[i] = clampf((lp * 0.72 + plop) * env, -0.95, 0.95)
	return _pack_wav(samples, false)


## Crisp badminton racket "THWACK!" SFX!
func _gen_racket_hit() -> AudioStreamWAV:
	var dur := 0.14
	var n := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 36.0)
		var twang := sin(TAU * 420.0 * t) * 0.52 + sin(TAU * 980.0 * t) * 0.34 + _rng.randf_range(-0.35, 0.35)
		samples[i] = clampf(twang * env * 0.85, -0.95, 0.95)
	return _pack_wav(samples, false)


## Warm sizzling charcoal BBQ crackle SFX!
func _gen_bbq_sizzle() -> AudioStreamWAV:
	var dur := 1.4
	var n := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var hp := 0.0
	var prev := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := sin(PI * clampf(t / dur, 0.0, 1.0)) * 0.52
		var w := _rng.randf_range(-1.0, 1.0)
		hp = 0.72 * (hp + w - prev)
		prev = w
		var pop := 0.45 if _rng.randf() < 0.008 else 0.0
		samples[i] = clampf((hp * 0.45 + pop) * env, -0.85, 0.85)
	return _pack_wav(samples, false)


## Rising whistle & soft thruster whoosh for launching a sky firework rocket!
func _gen_firework_launch() -> AudioStreamWAV:
	var dur := 0.85
	var n := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase := 0.0
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var u := clampf(t / dur, 0.0, 1.0)
		var env := sin(PI * pow(u, 0.65)) * (1.0 - 0.15 * u)
		var freq := lerpf(620.0, 2350.0, pow(u, 0.85))
		phase += TAU * freq / float(SAMPLE_RATE)
		var whistle := sin(phase) * 0.34 + sin(phase * 2.0) * 0.10
		var whoosh_raw := _rng.randf_range(-0.65, 0.65)
		lp = lerpf(lp, whoosh_raw, 0.22)
		samples[i] = clampf((whistle + lp * 0.55) * env * 0.82, -0.92, 0.92)
	return _pack_wav(samples, false)


## Deep festive sky-burst boom + sparkling golden crackle tail!
func _gen_firework_boom() -> AudioStreamWAV:
	var dur := 1.25
	var n := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var lp_sub := 0.0
	var hp := 0.0
	var prev := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		# Deep resonant sky thump (0..0.38s)
		var boom_env := exp(-t * 6.8) * minf(1.0, t * 180.0)
		var boom_f := lerpf(118.0, 42.0, minf(1.0, t * 3.5))
		var thump := sin(TAU * boom_f * t) * 0.72 + _rng.randf_range(-0.55, 0.55) * 0.48
		lp_sub = lerpf(lp_sub, thump, 0.14)

		# Glittering crackle sparkles after initial flash (0.08..1.25s)
		var sparkle_env := exp(-maxf(0.0, t - 0.06) * 2.4) * (1.0 if t > 0.05 else 0.0)
		var w := _rng.randf_range(-1.0, 1.0)
		hp = 0.78 * (hp + w - prev)
		prev = w
		var snap := (0.65 if _rng.randf() < 0.014 else 0.0) * sparkle_env

		samples[i] = clampf(lp_sub * boom_env * 1.15 + hp * sparkle_env * 0.24 + snap, -0.95, 0.95)
	return _pack_wav(samples, false)


## Warm neighborhood sideline crowd applause & claps for Badminton rallies!
func _gen_crowd_applause() -> AudioStreamWAV:
	var dur := 1.45
	var n := int(dur * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var lp := 0.0
	var hp := 0.0
	var prev := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := sin(PI * pow(clampf(t / dur, 0.0, 1.0), 0.7))
		var clap_burst := 0.35 + 0.65 * maxf(0.0, sin(TAU * 7.5 * t) * sin(TAU * 4.2 * t + 0.9))
		var w := _rng.randf_range(-1.0, 1.0)
		hp = 0.68 * (hp + w - prev)
		prev = w
		lp = lerpf(lp, hp, 0.36)
		samples[i] = clampf(lp * clap_burst * env * 0.78, -0.90, 0.90)
	return _pack_wav(samples, false)


func _apply_loop_crossfade(samples: PackedFloat32Array, fade_len: int) -> void:
	var total := samples.size()
	var fl := mini(fade_len, total / 4)
	for i in range(fl):
		var alpha := float(i) / float(fl)
		samples[i] = lerpf(samples[total - fl + i], samples[i], alpha)


func _pack_wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := clampi(int(round(samples[i] * 32767.0)), -32768, 32767)
		bytes.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav

#endregion
