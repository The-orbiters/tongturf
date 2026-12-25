class_name CarromMiniGame2D
extends CanvasLayer
## Full Playable 2D Carrom Mini-Game vs AI Opponent ("Imran Bhai") for "Tong & Turf"
## (Godot 4.3+, Compatibility renderer — Desktop Mouse & Mobile Touch friendly).
##
## Features:
## - Custom high-DPI procedural Carrom Board (wood frame, maple surface, 4 pockets,
##   baselines, arrows, center rose, 6 White coins, 6 Black coins, Red Queen, Striker).
## - Slingshot drag-to-aim & baseline position slider (works cleanly with mouse or touch).
## - Sub-stepped 2D circle-to-circle elastic collision physics & cushion bounces.
## - Smart AI Opponent ("Imran Bhai") that lines up pocket shots along the top baseline,
##   shows his aim briefly, and plays his own turns!

signal game_closed

enum TurnState {
	PLAYER_AIM,
	SHOOTING,
	AI_SLIDING,
	AI_AIMING,
	GAME_OVER,
}

# Logical board coordinates: [-1.0, +1.0] on X and Y
const BOARD_HALF := 0.92
const POCKET_OFFSET := 0.845
const POCKET_RADIUS := 0.092
const COIN_RADIUS := 0.048
const STRIKER_RADIUS := 0.062
const PLAYER_BASE_Y := 0.67
const AI_BASE_Y := -0.67
const BASE_X_LIMIT := 0.56
const MAX_SHOT_SPEED := 3.35

const COL_BG := Color(0.05, 0.08, 0.10, 0.90)
const COL_GOLD := Color(0.95, 0.72, 0.20, 1.0)
const COL_TEAL := Color(0.08, 0.46, 0.42, 1.0)
const COL_CRIMSON := Color(0.76, 0.15, 0.24, 1.0)
const COL_CREAM := Color(0.98, 0.95, 0.86, 1.0)
const COL_INK := Color(0.07, 0.08, 0.09, 1.0)

var is_open: bool = false
var turn_state: TurnState = TurnState.PLAYER_AIM
var current_turn_is_player: bool = true

var _pieces: Array[Dictionary] = [] # { type: "white"|"black"|"queen"|"striker", pos: Vector2, vel: Vector2, r: float, mass: float, alive: bool }
var _striker: Dictionary = {}
var _pockets: Array[Vector2] = [
	Vector2(-POCKET_OFFSET, -POCKET_OFFSET),
	Vector2(POCKET_OFFSET, -POCKET_OFFSET),
	Vector2(-POCKET_OFFSET, POCKET_OFFSET),
	Vector2(POCKET_OFFSET, POCKET_OFFSET),
]

var _player_score: int = 0
var _ai_score: int = 0
var _player_coins_left: int = 6
var _ai_coins_left: int = 6
var _queen_owner: String = ""

# Shot turn bookkeeping & visual juice (boric powder puffs + pocket drop animations!)
var _turn_pocketed_own: bool = false
var _turn_striker_foul: bool = false
var _hit_sfx_cooldown: float = 0.0
var _powder_puffs: Array[Dictionary] = []
var _pocket_drops: Array[Dictionary] = []

# Aiming & drag state
var _is_dragging: bool = false
var _drag_current_board: Vector2 = Vector2.ZERO
var _aim_vector: Vector2 = Vector2.ZERO

# AI opponent state
var _ai_target_x: float = 0.0
var _ai_shot_vel: Vector2 = Vector2.ZERO
var _ai_timer: float = 0.0
var _rng := RandomNumberGenerator.new()

# UI Controls
var _root_bg: ColorRect
var _board_canvas: Control
var _score_player_lbl: Label
var _score_ai_lbl: Label
var _status_lbl: Label
var _slider: HSlider
var _slider_row: Control
var _result_banner: PanelContainer
var _result_lbl: Label


func _ready() -> void:
	layer = 35
	_rng.randomize()
	_build_carrom_ui()
	visible = false
	get_viewport().size_changed.connect(_on_viewport_resized)
	_on_viewport_resized()


func open_game() -> void:
	is_open = true
	visible = true
	_reset_match()
	_set_player_movement_blocked(true)


func close_game() -> void:
	var quit_early := (turn_state != TurnState.GAME_OVER)
	is_open = false
	visible = false
	_is_dragging = false
	_set_player_movement_blocked(false)
	if quit_early:
		var audio := _find_audio_manager()
		if audio and audio.has_method("play_exit_tease"):
			audio.play_exit_tease("male", "ইমরান ভাই")
	game_closed.emit()


func _process(delta: float) -> void:
	if not is_open:
		return

	if _hit_sfx_cooldown > 0.0:
		_hit_sfx_cooldown -= delta

	# Animate boric powder puffs & swirling pocket-drop coins!
	for i in range(_powder_puffs.size() - 1, -1, -1):
		var pf: Dictionary = _powder_puffs[i]
		pf["age"] = float(pf["age"]) + delta
		pf["pos"] = (pf["pos"] as Vector2) + (pf["vel"] as Vector2) * delta
		if float(pf["age"]) >= float(pf["life"]):
			_powder_puffs.remove_at(i)
	for i in range(_pocket_drops.size() - 1, -1, -1):
		var pd: Dictionary = _pocket_drops[i]
		pd["age"] = float(pd["age"]) + delta
		if float(pd["age"]) >= 0.28:
			_pocket_drops.remove_at(i)

	match turn_state:
		TurnState.SHOOTING:
			_step_physics(minf(delta, 0.04))
			if _all_pieces_stopped():
				_finish_shot_turn()
		TurnState.AI_SLIDING:
			_striker["pos"].x = move_toward(float(_striker["pos"].x), _ai_target_x, delta * 1.45)
			if absf(float(_striker["pos"].x) - _ai_target_x) < 0.015:
				_striker["pos"].x = _ai_target_x
				turn_state = TurnState.AI_AIMING
				_ai_timer = 0.72
				_status_lbl.text = "ইমরান ভাই নিশানা ঠিক করছেন..."
		TurnState.AI_AIMING:
			_ai_timer -= delta
			if _ai_timer <= 0.0:
				_fire_striker(_ai_shot_vel)

	if is_instance_valid(_board_canvas):
		_board_canvas.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		close_game()
		get_viewport().set_input_as_handled()


#region Match Setup & Turn Rules

func _reset_match() -> void:
	_pieces.clear()
	_player_score = 0
	_ai_score = 0
	_player_coins_left = 6
	_ai_coins_left = 6
	_queen_owner = ""
	_is_dragging = false
	_aim_vector = Vector2.ZERO
	current_turn_is_player = true

	# Center Red Queen
	_pieces.append(_make_piece("queen", Vector2.ZERO, COIN_RADIUS, 1.0))

	# Classic alternating inner hexagonal flower (6 White + 6 Black coins in 2 neat rings!)
	var ring1_r := COIN_RADIUS * 2.18
	for i in range(6):
		var ang := TAU * float(i) / 6.0
		var p_type := "white" if (i % 2 == 0) else "black"
		_pieces.append(_make_piece(p_type, Vector2(cos(ang), sin(ang)) * ring1_r, COIN_RADIUS, 1.0))

	var ring2_r := COIN_RADIUS * 4.25
	for i in range(6):
		var ang := TAU * float(i) / 6.0 + (PI / 6.0)
		var p_type := "black" if (i % 2 == 0) else "white"
		_pieces.append(_make_piece(p_type, Vector2(cos(ang), sin(ang)) * ring2_r, COIN_RADIUS, 1.0))

	# Striker
	_striker = _make_piece("striker", Vector2(0.0, PLAYER_BASE_Y), STRIKER_RADIUS, 1.85)
	_pieces.append(_striker)

	if is_instance_valid(_result_banner):
		_result_banner.visible = false

	_begin_player_turn("আপনার চাল (সাদা)! স্ট্রাইকার সরিয়ে টেনে ছাড়ুন।")
	_update_scoreboard()


func _begin_player_turn(msg: String) -> void:
	current_turn_is_player = true
	turn_state = TurnState.PLAYER_AIM
	_turn_pocketed_own = false
	_turn_striker_foul = false
	_is_dragging = false
	_aim_vector = Vector2.ZERO

	_striker["alive"] = true
	_striker["vel"] = Vector2.ZERO
	_striker["pos"] = _find_safe_baseline_pos(0.0, PLAYER_BASE_Y)
	if is_instance_valid(_slider):
		_slider.set_value_no_signal(float(_striker["pos"].x))
	if is_instance_valid(_slider_row):
		_slider_row.visible = true
	_status_lbl.text = msg


func _begin_ai_turn(msg: String) -> void:
	current_turn_is_player = false
	turn_state = TurnState.AI_SLIDING
	_turn_pocketed_own = false
	_turn_striker_foul = false
	_is_dragging = false
	_aim_vector = Vector2.ZERO

	_striker["alive"] = true
	_striker["vel"] = Vector2.ZERO
	_striker["pos"] = _find_safe_baseline_pos(0.0, AI_BASE_Y)
	if is_instance_valid(_slider_row):
		_slider_row.visible = false
	_status_lbl.text = msg

	_plan_ai_shot()


func _fire_striker(vel: Vector2) -> void:
	_striker["vel"] = vel
	turn_state = TurnState.SHOOTING
	_is_dragging = false
	_aim_vector = Vector2.ZERO
	if is_instance_valid(_slider_row):
		_slider_row.visible = false
	_play_hit_sfx(clampf(vel.length() / MAX_SHOT_SPEED, 0.35, 1.0))


func _finish_shot_turn() -> void:
	_recount_coins()
	_update_scoreboard()

	# Check match win condition
	if _player_coins_left <= 0 or _ai_coins_left <= 0:
		_end_match()
		return

	if _turn_striker_foul:
		if current_turn_is_player:
			_begin_ai_turn("ফাউল হয়েছে! ইমরান ভাইয়ের চাল (কালো)।")
		else:
			_begin_player_turn("ইমরান ভাই ফাউল করেছেন! আপনার চাল (সাদা)!")
		return

	if _turn_pocketed_own:
		if current_turn_is_player:
			_begin_player_turn("দারুণ শট! বোনাস চাল — আবার মারুন!")
		else:
			_begin_ai_turn("ইমরান ভাই গুটি ফেলেছেন! তাঁর বোনাস চাল...")
	else:
		if current_turn_is_player:
			_begin_ai_turn("ইমরান ভাইয়ের চাল (কালো)...")
		else:
			_begin_player_turn("আপনার চাল (সাদা)! টেনে ছাড়ুন।")


func _end_match() -> void:
	turn_state = TurnState.GAME_OVER
	if is_instance_valid(_slider_row):
		_slider_row.visible = false

	var player_won := (_player_coins_left <= 0) or (_ai_coins_left > 0 and _player_score >= _ai_score)
	var gs := get_node_or_null("/root/GameState")
	if player_won:
		_result_lbl.text = "অভিনন্দন! আপনি ক্যারমে জিতেছেন!\nস্কোর: %d - %d  (+৳৫০ পুরস্কার!)" % [_player_score, _ai_score]
		_status_lbl.text = "বল্টু মামার টং প্লে-জোনের চ্যাম্পিয়ন!"
		if gs and gs.has_method("add_taka"):
			gs.add_taka(50, "ইমরান ভাইকে ক্যারমে হারিয়েছেন!")
	else:
		_result_lbl.text = "ইমরান ভাই এই দান জিতেছেন!\nস্কোর: %d - %d  (+৳১০ আড্ডা বোনাস)" % [_player_score, _ai_score]
		_status_lbl.text = "দারুণ লড়াই! আবার খেলবেন নাকি?"
		if gs and gs.has_method("add_taka"):
			gs.add_taka(10, "ইমরান ভাইয়ের সাথে ক্যারম আড্ডা")

	_result_banner.visible = true

#endregion

#region Smart AI Opponent ("Imran Bhai") Shot Planner

func _plan_ai_shot() -> void:
	var best_score := -9999.0
	var best_x := 0.0
	var best_vel := Vector2(0.0, 2.2)

	var targets: Array[Dictionary] = []
	for p in _pieces:
		if not bool(p["alive"]):
			continue
		if p["type"] == "black" or p["type"] == "queen":
			targets.append(p)

	if targets.is_empty():
		_ai_target_x = 0.0
		_ai_shot_vel = Vector2(0.0, 2.0)
		return

	# Evaluate every (target coin, pocket, baseline x) combination for clean pocket alignment
	for coin in targets:
		var c_pos: Vector2 = coin["pos"]
		for pocket in _pockets:
			var to_pocket := pocket - c_pos
			var p_dist := to_pocket.length()
			if p_dist < 0.05:
				continue
			var p_dir := to_pocket / p_dist
			# Ghost striker position right behind the coin along pocket line
			var ghost_pos := c_pos - p_dir * (STRIKER_RADIUS + COIN_RADIUS)

			for sx_step in range(-5, 6):
				var sx := clampf(float(sx_step) * 0.11, -BASE_X_LIMIT, BASE_X_LIMIT)
				var start_pos := Vector2(sx, AI_BASE_Y)
				if _overlaps_any_coin(start_pos, STRIKER_RADIUS + 0.01):
					continue

				var shot_vec := ghost_pos - start_pos
				var s_dist := shot_vec.length()
				if s_dist < 0.12:
					continue
				var s_dir := shot_vec / s_dist
				var cut_alignment := s_dir.dot(p_dir)
				if cut_alignment < 0.25:
					continue

				var score := cut_alignment * 100.0 - (p_dist * 28.0) - (s_dist * 12.0)
				if coin["type"] == "queen":
					score += 18.0
				# Prefer direct forward shots over tricky back-cuts
				if s_dir.y > 0.15:
					score += 15.0
				# Penalize blocked paths
				if _is_path_blocked(start_pos, ghost_pos, coin):
					score -= 42.0

				if score > best_score:
					best_score = score
					best_x = sx
					var power := clampf(1.55 + (s_dist + p_dist) * 0.78, 1.65, MAX_SHOT_SPEED * 0.92)
					# Tiny human-like jitter so Imran Bhai feels like a real para opponent!
					var jitter := _rng.randf_range(-0.042, 0.042)
					best_vel = s_dir.rotated(jitter) * power

	# Fallback: aim directly at nearest black coin if all pockets are tightly clustered
	if best_score < -500.0:
		var c: Vector2 = targets[0]["pos"]
		best_x = clampf(c.x, -BASE_X_LIMIT, BASE_X_LIMIT)
		var safe_s := _find_safe_baseline_pos(best_x, AI_BASE_Y)
		best_x = safe_s.x
		best_vel = (c - safe_s).normalized() * 2.55

	_ai_target_x = best_x
	_ai_shot_vel = best_vel


func _is_path_blocked(from_pos: Vector2, to_pos: Vector2, ignore_piece: Dictionary) -> bool:
	var seg := to_pos - from_pos
	var seg_len := seg.length()
	if seg_len < 0.01:
		return false
	var dir := seg / seg_len
	for p in _pieces:
		if not bool(p["alive"]) or p == _striker or p == ignore_piece:
			continue
		var rel: Vector2 = p["pos"] - from_pos
		var proj := rel.dot(dir)
		if proj > 0.04 and proj < seg_len - 0.04:
			var perp := (rel - dir * proj).length()
			if perp < (STRIKER_RADIUS + float(p["r"]) * 0.9):
				return true
	return false

#endregion

#region 2D Elastic Carrom Physics Engine

func _step_physics(dt: float) -> void:
	const SUBSTEPS := 4
	var sub_dt := dt / float(SUBSTEPS)
	var damping := pow(0.24, sub_dt) # Crisp polished powder-board glide!

	for _step in range(SUBSTEPS):
		# 1. Integrate motion & cushion wall bounces
		for p in _pieces:
			if not bool(p["alive"]):
				continue
			var vel: Vector2 = p["vel"]
			if vel.length_squared() < 0.00001:
				continue

			var pos: Vector2 = p["pos"] + vel * sub_dt
			var r: float = p["r"]
			var limit := BOARD_HALF - r

			if pos.x < -limit:
				pos.x = -limit
				vel.x = absf(vel.x) * 0.78
				_play_hit_sfx(vel.length() / MAX_SHOT_SPEED)
			elif pos.x > limit:
				pos.x = limit
				vel.x = -absf(vel.x) * 0.78
				_play_hit_sfx(vel.length() / MAX_SHOT_SPEED)

			if pos.y < -limit:
				pos.y = -limit
				vel.y = absf(vel.y) * 0.78
				_play_hit_sfx(vel.length() / MAX_SHOT_SPEED)
			elif pos.y > limit:
				pos.y = limit
				vel.y = -absf(vel.y) * 0.78
				_play_hit_sfx(vel.length() / MAX_SHOT_SPEED)

			vel *= damping
			if vel.length() < 0.032:
				vel = Vector2.ZERO

			p["pos"] = pos
			p["vel"] = vel

		# 2. Pairwise elastic circle-to-circle collisions
		var count := _pieces.size()
		for i in range(count):
			var a: Dictionary = _pieces[i]
			if not bool(a["alive"]):
				continue
			for j in range(i + 1, count):
				var b: Dictionary = _pieces[j]
				if not bool(b["alive"]):
					continue
				_resolve_circle_collision(a, b)

		# 3. Pocket capture check
		for p in _pieces:
			if not bool(p["alive"]):
				continue
			var pos: Vector2 = p["pos"]
			for pocket in _pockets:
				if pos.distance_to(pocket) < POCKET_RADIUS * 0.88:
					_handle_pocketed(p)
					break


func _resolve_circle_collision(a: Dictionary, b: Dictionary) -> void:
	var diff: Vector2 = b["pos"] - a["pos"]
	var min_dist: float = float(a["r"]) + float(b["r"])
	var dist_sq := diff.length_squared()
	if dist_sq >= min_dist * min_dist or dist_sq < 0.0000001:
		return

	var dist := sqrt(dist_sq)
	var normal := diff / dist
	var overlap := min_dist - dist

	var inv_ma := 1.0 / float(a["mass"])
	var inv_mb := 1.0 / float(b["mass"])
	var inv_sum := inv_ma + inv_mb

	# Positional separation
	a["pos"] = a["pos"] - normal * (overlap * (inv_ma / inv_sum))
	b["pos"] = b["pos"] + normal * (overlap * (inv_mb / inv_sum))

	# Relative velocity impulse
	var rel_vel: Vector2 = b["vel"] - a["vel"]
	var vel_along_normal := rel_vel.dot(normal)
	if vel_along_normal > 0.0:
		return

	var restitution := 0.88
	var j_imp := -(1.0 + restitution) * vel_along_normal / inv_sum
	var impulse := normal * j_imp
	a["vel"] = a["vel"] - impulse * inv_ma
	b["vel"] = b["vel"] + impulse * inv_mb

	if absf(vel_along_normal) > 0.18:
		_play_hit_sfx(clampf(absf(vel_along_normal) / 2.2, 0.2, 1.0))
		var mid: Vector2 = (a["pos"] + b["pos"]) * 0.5
		_spawn_powder_puff(mid, clampf(absf(vel_along_normal) / 2.0, 0.3, 1.0))


func _spawn_powder_puff(board_pos: Vector2, intensity: float) -> void:
	var n := clampi(int(round(intensity * 7.0)), 3, 8)
	for _i in range(n):
		var ang := _rng.randf_range(0.0, TAU)
		var spd := _rng.randf_range(0.08, 0.28) * intensity
		_powder_puffs.append({
			"pos": board_pos,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"r": _rng.randf_range(0.012, 0.026),
			"age": 0.0,
			"life": _rng.randf_range(0.22, 0.42),
		})


func _handle_pocketed(p: Dictionary) -> void:
	# Find nearest pocket for smooth shrink-in drop animation
	var nearest_pk := _pockets[0]
	var min_d := 99.0
	for pk in _pockets:
		var d: float = (p["pos"] as Vector2).distance_to(pk)
		if d < min_d:
			min_d = d
			nearest_pk = pk
	_pocket_drops.append({ "from": p["pos"], "to": nearest_pk, "type": p["type"], "r": p["r"], "age": 0.0 })

	p["alive"] = false
	p["vel"] = Vector2.ZERO
	_play_pocket_sfx()

	var p_type: String = p["type"]
	if p_type == "striker":
		_turn_striker_foul = true
	elif p_type == "white":
		_player_score += 1
		if current_turn_is_player:
			_turn_pocketed_own = true
	elif p_type == "black":
		_ai_score += 1
		if not current_turn_is_player:
			_turn_pocketed_own = true
	elif p_type == "queen":
		if current_turn_is_player:
			_player_score += 3
			_queen_owner = "You"
			_turn_pocketed_own = true
		else:
			_ai_score += 3
			_queen_owner = "Imran Bhai"
			_turn_pocketed_own = true


func _all_pieces_stopped() -> bool:
	for p in _pieces:
		if bool(p["alive"]) and (p["vel"] as Vector2).length_squared() > 0.0001:
			return false
	return true


func _recount_coins() -> void:
	_player_coins_left = 0
	_ai_coins_left = 0
	for p in _pieces:
		if not bool(p["alive"]):
			continue
		if p["type"] == "white":
			_player_coins_left += 1
		elif p["type"] == "black":
			_ai_coins_left += 1


func _find_safe_baseline_pos(preferred_x: float, base_y: float) -> Vector2:
	var clamped_x := clampf(preferred_x, -BASE_X_LIMIT, BASE_X_LIMIT)
	var candidate := Vector2(clamped_x, base_y)
	if not _overlaps_any_coin(candidate, STRIKER_RADIUS + 0.008):
		return candidate
	for step in range(1, 22):
		var offset := float(step) * 0.045
		for sign_x in [1.0, -1.0]:
			var tx := clampf(clamped_x + sign_x * offset, -BASE_X_LIMIT, BASE_X_LIMIT)
			var c := Vector2(tx, base_y)
			if not _overlaps_any_coin(c, STRIKER_RADIUS + 0.008):
				return c
	return candidate


func _overlaps_any_coin(pos: Vector2, rad: float) -> bool:
	for p in _pieces:
		if not bool(p["alive"]) or p == _striker:
			continue
		if pos.distance_to(p["pos"]) < rad + float(p["r"]):
			return true
	return false


func _make_piece(p_type: String, pos: Vector2, r: float, mass: float) -> Dictionary:
	return { "type": p_type, "pos": pos, "vel": Vector2.ZERO, "r": r, "mass": mass, "alive": true }

#endregion

#region UI Construction & Custom 2D Carrom Board Drawing

func _build_carrom_ui() -> void:
	_root_bg = ColorRect.new()
	_root_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_bg.color = COL_BG
	add_child(_root_bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_bg.add_child(center)

	var v_main := VBoxContainer.new()
	v_main.alignment = BoxContainer.ALIGNMENT_CENTER
	v_main.add_theme_constant_override("separation", 8)
	center.add_child(v_main)

	# --- TOP SCOREBOARD BAR ---
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	v_main.add_child(top_bar)

	var score_panel := PanelContainer.new()
	score_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_panel.add_theme_stylebox_override("panel", _box_style(Color(0.10, 0.16, 0.18, 0.96), COL_GOLD, 14, 14, 7))
	top_bar.add_child(score_panel)

	var s_row := HBoxContainer.new()
	s_row.add_theme_constant_override("separation", 16)
	score_panel.add_child(s_row)

	_score_player_lbl = _lbl("আপনি (সাদা): 0", 15, COL_CREAM)
	s_row.add_child(_score_player_lbl)

	var vs_lbl := _lbl("বনাম", 14, COL_GOLD)
	s_row.add_child(vs_lbl)

	_score_ai_lbl = _lbl("ইমরান ভাই (কালো): 0", 15, Color(0.82, 0.88, 0.90))
	s_row.add_child(_score_ai_lbl)

	var restart_btn := _btn("নতুন খেলা", COL_TEAL, COL_CREAM, 13, 38)
	restart_btn.pressed.connect(_reset_match)
	top_bar.add_child(restart_btn)

	var exit_btn := _btn("বন্ধ করুন", COL_CRIMSON, COL_CREAM, 13, 38)
	exit_btn.pressed.connect(close_game)
	top_bar.add_child(exit_btn)

	# Status prompt line
	_status_lbl = _lbl("আপনার চাল (সাদা)!", 14, COL_GOLD)
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v_main.add_child(_status_lbl)

	# --- 2D CARROM BOARD CANVAS ---
	var board_wrap := CenterContainer.new()
	v_main.add_child(board_wrap)

	_board_canvas = Control.new()
	_board_canvas.name = "CarromBoardCanvas"
	_board_canvas.custom_minimum_size = Vector2(460, 460)
	_board_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_board_canvas.draw.connect(_on_draw_board)
	_board_canvas.gui_input.connect(_on_board_gui_input)
	board_wrap.add_child(_board_canvas)

	# --- STRIKER POSITION SLIDER (Desktop + Mobile friendly!) ---
	var slider_panel := PanelContainer.new()
	slider_panel.add_theme_stylebox_override("panel", _box_style(Color(0.10, 0.16, 0.18, 0.94), COL_GOLD, 14, 16, 8))
	v_main.add_child(slider_panel)
	_slider_row = slider_panel

	var sl_hbox := HBoxContainer.new()
	sl_hbox.add_theme_constant_override("separation", 12)
	slider_panel.add_child(sl_hbox)

	sl_hbox.add_child(_lbl("স্ট্রাইকার সরান:", 13, COL_GOLD))
	_slider = HSlider.new()
	_slider.min_value = -BASE_X_LIMIT
	_slider.max_value = BASE_X_LIMIT
	_slider.step = 0.01
	_slider.value = 0.0
	_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider.custom_minimum_size = Vector2(180, 28)
	_slider.value_changed.connect(_on_striker_slider_changed)
	sl_hbox.add_child(_slider)

	# --- MATCH RESULT OVERLAY BANNER ---
	_result_banner = PanelContainer.new()
	_result_banner.visible = false
	_result_banner.set_anchors_preset(Control.PRESET_CENTER)
	_result_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_result_banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	_result_banner.add_theme_stylebox_override("panel", _box_style(Color(0.08, 0.12, 0.14, 0.97), COL_GOLD, 18, 26, 20))
	_root_bg.add_child(_result_banner)

	var r_vbox := VBoxContainer.new()
	r_vbox.add_theme_constant_override("separation", 14)
	_result_banner.add_child(r_vbox)

	_result_lbl = _lbl("YOU WIN!", 20, COL_GOLD)
	_result_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r_vbox.add_child(_result_lbl)

	var r_btns := HBoxContainer.new()
	r_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	r_btns.add_theme_constant_override("separation", 12)
	r_vbox.add_child(r_btns)

	var again := _btn("আবার খেলুন", COL_GOLD, COL_INK, 15, 44)
	again.pressed.connect(_reset_match)
	r_btns.add_child(again)

	var back := _btn("টং-এ ফিরুন", COL_TEAL, COL_CREAM, 15, 44)
	back.pressed.connect(close_game)
	r_btns.add_child(back)


func _on_viewport_resized() -> void:
	if not is_instance_valid(_board_canvas):
		return
	var vp := get_viewport().get_visible_rect().size
	var side := clampf(minf(vp.x - 36.0, vp.y - 185.0), 270.0, 520.0)
	_board_canvas.custom_minimum_size = Vector2(side, side)


func _on_striker_slider_changed(val: float) -> void:
	if turn_state != TurnState.PLAYER_AIM:
		return
	_striker["pos"] = _find_safe_baseline_pos(val, PLAYER_BASE_Y)
	_board_canvas.queue_redraw()


func _on_board_gui_input(event: InputEvent) -> void:
	if turn_state != TurnState.PLAYER_AIM:
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var bp := _px_to_board(event.position)
		if event.pressed:
			# Clicking/touching directly on baseline gently repositions striker if far from striker
			if absf(bp.y - PLAYER_BASE_Y) < 0.12 and bp.distance_to(_striker["pos"]) > 0.22:
				var safe := _find_safe_baseline_pos(bp.x, PLAYER_BASE_Y)
				_striker["pos"] = safe
				_slider.set_value_no_signal(safe.x)
			_is_dragging = true
			_drag_current_board = bp
			_update_aim_from_drag()
		elif _is_dragging:
			_release_player_shot()
	elif event is InputEventMouseMotion and _is_dragging:
		_drag_current_board = _px_to_board(event.position)
		_update_aim_from_drag()
	elif event is InputEventScreenTouch:
		var bp := _px_to_board(event.position)
		if event.pressed:
			_is_dragging = true
			_drag_current_board = bp
			_update_aim_from_drag()
		elif _is_dragging:
			_release_player_shot()
	elif event is InputEventScreenDrag and _is_dragging:
		_drag_current_board = _px_to_board(event.position)
		_update_aim_from_drag()


func _update_aim_from_drag() -> void:
	var pull: Vector2 = _striker["pos"] - _drag_current_board
	var max_pull := 0.56
	if pull.length() > max_pull:
		pull = pull.normalized() * max_pull
	_aim_vector = pull


func _release_player_shot() -> void:
	_is_dragging = false
	if _aim_vector.length() > 0.055:
		var power_ratio := clampf(_aim_vector.length() / 0.56, 0.14, 1.0)
		var vel := _aim_vector.normalized() * (power_ratio * MAX_SHOT_SPEED)
		_fire_striker(vel)
	else:
		_aim_vector = Vector2.ZERO


func _on_draw_board() -> void:
	var c := _board_canvas
	var s := c.size.x
	if s <= 10.0:
		return
	var half := s * 0.5

	# 1. Handcrafted Beveled Rosewood Outer Frame + Brass Corner Inlays
	c.draw_rect(Rect2(Vector2.ZERO, Vector2(s, s)), Color(0.18, 0.08, 0.04), true)
	c.draw_rect(Rect2(Vector2(3, 3), Vector2(s - 6, s - 6)), Color(0.32, 0.16, 0.08), true)
	c.draw_rect(Rect2(Vector2(3, 3), Vector2(s - 6, s - 6)), Color(0.54, 0.34, 0.18), false, 2.5)
	for pin in [Vector2(10, 10), Vector2(s - 10, 10), Vector2(10, s - 10), Vector2(s - 10, s - 10)]:
		c.draw_circle(pin, 3.0, COL_GOLD)

	# 2. Polished Tournament Birch-Maple Surface + Subtle Wood Grain & Boric Powder Sheen
	var pad := s * (1.0 - BOARD_HALF) * 0.5
	var play_rect := Rect2(Vector2(pad, pad), Vector2(s - pad * 2.0, s - pad * 2.0))
	c.draw_rect(play_rect, Color(0.95, 0.87, 0.69), true)
	# Subtle horizontal plywood grain bands
	for gi in range(14):
		var gy := play_rect.position.y + (play_rect.size.y / 14.0) * float(gi)
		var gcol := Color(0.86, 0.74, 0.54, 0.16) if (gi % 2 == 0) else Color(1.0, 0.96, 0.86, 0.12)
		c.draw_rect(Rect2(play_rect.position.x, gy, play_rect.size.x, play_rect.size.y / 14.0), gcol, true)
	# Soft luminous boric-powder polish sheen in center of board
	var ctr := Vector2(half, half)
	c.draw_circle(ctr, s * 0.28, Color(1.0, 0.99, 0.94, 0.16))
	# Inner bumper shadow bezel
	c.draw_rect(play_rect, Color(0.16, 0.08, 0.04), false, 3.5)
	c.draw_rect(play_rect.grow(-2.5), Color(0.0, 0.0, 0.0, 0.14), false, 2.5)

	# 3. Authentic Ornate 16-Petal Bengali/Indian Carrom Center Compass Rose Mandala!
	c.draw_arc(ctr, s * 0.155, 0.0, TAU, 56, Color(0.16, 0.12, 0.10, 0.80), 2.2)
	c.draw_arc(ctr, s * 0.142, 0.0, TAU, 56, Color(0.68, 0.14, 0.16, 0.82), 1.8)
	for pi in range(8):
		var a := TAU * float(pi) / 8.0
		var tip := ctr + Vector2(cos(a), sin(a)) * (s * 0.138)
		var l_pt := ctr + Vector2(cos(a - 0.18), sin(a - 0.18)) * (s * 0.042)
		var r_pt := ctr + Vector2(cos(a + 0.18), sin(a + 0.18)) * (s * 0.042)
		var petal_col := Color(0.68, 0.14, 0.18, 0.65) if (pi % 2 == 0) else Color(0.16, 0.14, 0.12, 0.55)
		c.draw_colored_polygon(PackedVector2Array([ctr, l_pt, tip, r_pt]), petal_col)
	c.draw_circle(ctr, s * 0.032, Color(0.82, 0.14, 0.20))
	c.draw_arc(ctr, s * 0.032, 0.0, TAU, 24, COL_GOLD, 1.8)

	# 4. Tournament Diagonal Pocket Arrows with Curved Arcs
	for pk in _pockets:
		var p_start := _board_to_px(pk * 0.27)
		var p_end := _board_to_px(pk * 0.77)
		c.draw_line(p_start, p_end, Color(0.18, 0.13, 0.10, 0.62), 1.8)
		var dir := (p_end - p_start).normalized()
		var perp := Vector2(-dir.y, dir.x)
		c.draw_line(p_end, p_end - dir * 9.0 + perp * 5.0, Color(0.18, 0.13, 0.10, 0.65), 1.8)
		c.draw_line(p_end, p_end - dir * 9.0 - perp * 5.0, Color(0.18, 0.13, 0.10, 0.65), 1.8)
		var arc_ctr := _board_to_px(pk * 0.34)
		var base_ang := dir.angle() + PI
		c.draw_arc(arc_ctr, s * 0.055, base_ang - 1.15, base_ang + 1.15, 18, Color(0.18, 0.13, 0.10, 0.55), 1.6)

	# 5. Four Tournament Baselines (Top, Bottom, Left, Right) with Crimson-Gold End Circles
	var b_col := Color(0.16, 0.12, 0.10, 0.72)
	for by in [PLAYER_BASE_Y, AI_BASE_Y]:
		c.draw_line(_board_to_px(Vector2(-BASE_X_LIMIT, by - 0.030)), _board_to_px(Vector2(BASE_X_LIMIT, by - 0.030)), b_col, 2.0)
		c.draw_line(_board_to_px(Vector2(-BASE_X_LIMIT, by + 0.030)), _board_to_px(Vector2(BASE_X_LIMIT, by + 0.030)), b_col, 1.3)
		for bx in [-BASE_X_LIMIT, BASE_X_LIMIT]:
			var ep := _board_to_px(Vector2(bx, by))
			c.draw_circle(ep, s * 0.022, Color(0.82, 0.14, 0.18))
			c.draw_arc(ep, s * 0.022, 0.0, TAU, 20, Color(0.16, 0.11, 0.08), 1.6)
			c.draw_arc(ep, s * 0.012, 0.0, TAU, 16, COL_GOLD, 1.1)
	for bx_side in [-PLAYER_BASE_Y, PLAYER_BASE_Y]:
		c.draw_line(_board_to_px(Vector2(bx_side - 0.030, -BASE_X_LIMIT)), _board_to_px(Vector2(bx_side - 0.030, BASE_X_LIMIT)), Color(0.16, 0.12, 0.10, 0.38), 1.4)
		c.draw_line(_board_to_px(Vector2(bx_side + 0.030, -BASE_X_LIMIT)), _board_to_px(Vector2(bx_side + 0.030, BASE_X_LIMIT)), Color(0.16, 0.12, 0.10, 0.38), 1.4)

	# 6. 4 Recessed Leather-Rimmed Corner Pockets with Dark Mesh Depth
	var pk_px_r := POCKET_RADIUS * half
	for pk in _pockets:
		var pp := _board_to_px(pk)
		c.draw_circle(pp, pk_px_r + 2.5, Color(0.28, 0.16, 0.08))
		c.draw_circle(pp, pk_px_r, Color(0.04, 0.03, 0.03))
		c.draw_arc(pp, pk_px_r * 0.72, 0.0, TAU, 20, Color(0.16, 0.13, 0.10, 0.55), 1.0)
		c.draw_arc(pp, pk_px_r, 0.0, TAU, 26, Color(0.56, 0.38, 0.18), 2.2)

	# 6b. Pocket-drop swirling coins & Boric Powder impact puffs!
	for pd in _pocket_drops:
		var u := clampf(float(pd["age"]) / 0.28, 0.0, 1.0)
		var pos := _board_to_px((pd["from"] as Vector2).lerp(pd["to"], u))
		var pr := float(pd["r"]) * half * (1.0 - u * 0.75)
		c.draw_circle(pos, pr, Color(0.92, 0.86, 0.72, 1.0 - u))
	for pf in _powder_puffs:
		var alpha := (1.0 - float(pf["age"]) / float(pf["life"])) * 0.55
		c.draw_circle(_board_to_px(pf["pos"]), float(pf["r"]) * half, Color(1.0, 0.99, 0.96, alpha))

	# 7. Player Slingshot Aim Guide, Power Ring & Ghost Impact Preview!
	if turn_state == TurnState.PLAYER_AIM and _is_dragging and _aim_vector.length() > 0.04:
		var sp := _board_to_px(_striker["pos"])
		var ratio := clampf(_aim_vector.length() / 0.56, 0.0, 1.0)
		var ring_col := Color(0.18, 0.85, 0.42).lerp(Color(0.96, 0.22, 0.20), ratio)
		c.draw_arc(sp, STRIKER_RADIUS * half * (1.25 + ratio * 1.15), 0.0, TAU, 36, ring_col, 3.2)
		c.draw_line(sp, _board_to_px(_striker["pos"] - _aim_vector), ring_col, 2.8)
		var aim_dir := _aim_vector.normalized()
		for step in range(1, 13):
			var bp := (_striker["pos"] as Vector2) + aim_dir * (float(step) * 0.082)
			if absf(bp.x) > BOARD_HALF - STRIKER_RADIUS or absf(bp.y) > BOARD_HALF - STRIKER_RADIUS:
				break
			c.draw_circle(_board_to_px(bp), 3.2, Color(ring_col.r, ring_col.g, ring_col.b, 0.90 - float(step) * 0.06))

	# 8. Subtle Opponent Aim Preview while Imran Bhai lines up his shot!
	if turn_state == TurnState.AI_AIMING and _ai_shot_vel.length() > 0.1:
		var ai_dir := _ai_shot_vel.normalized()
		for step in range(1, 8):
			var dp := _board_to_px(_striker["pos"] + ai_dir * (float(step) * 0.08))
			c.draw_circle(dp, 2.8, Color(0.86, 0.20, 0.24, 0.72))

	# 9. Draw All Coins & Striker with 3D Ridged Lathe Shading & Specular Highlights!
	for p in _pieces:
		if not bool(p["alive"]):
			continue
		var px := _board_to_px(p["pos"])
		var pr := float(p["r"]) * half
		c.draw_circle(px + Vector2(2.4, 3.4), pr, Color(0.0, 0.0, 0.0, 0.28))

		match p["type"]:
			"white":
				c.draw_circle(px, pr, Color(0.84, 0.77, 0.64))
				c.draw_circle(px - Vector2(0.8, 0.8), pr * 0.90, Color(0.97, 0.94, 0.86))
				c.draw_arc(px, pr, 0.0, TAU, 26, Color(0.54, 0.45, 0.34), 1.6)
				c.draw_arc(px, pr * 0.68, 0.0, TAU, 20, Color(0.72, 0.63, 0.48), 1.4)
				c.draw_arc(px, pr * 0.38, 0.0, TAU, 16, Color(0.76, 0.68, 0.54), 1.2)
				c.draw_circle(px - Vector2(pr * 0.25, pr * 0.25), pr * 0.16, Color(1.0, 1.0, 1.0, 0.65))
			"black":
				c.draw_circle(px, pr, Color(0.08, 0.09, 0.11))
				c.draw_circle(px - Vector2(0.8, 0.8), pr * 0.90, Color(0.18, 0.20, 0.24))
				c.draw_arc(px, pr, 0.0, TAU, 26, Color(0.03, 0.03, 0.04), 1.8)
				c.draw_arc(px, pr * 0.68, 0.0, TAU, 20, Color(0.38, 0.40, 0.46), 1.4)
				c.draw_arc(px, pr * 0.38, 0.0, TAU, 16, Color(0.46, 0.48, 0.54), 1.2)
				c.draw_circle(px - Vector2(pr * 0.25, pr * 0.25), pr * 0.15, Color(1.0, 1.0, 1.0, 0.32))
			"queen":
				c.draw_circle(px, pr, Color(0.60, 0.08, 0.14))
				c.draw_circle(px - Vector2(0.8, 0.8), pr * 0.90, Color(0.88, 0.14, 0.24))
				c.draw_arc(px, pr, 0.0, TAU, 26, Color(0.38, 0.05, 0.08), 1.8)
				c.draw_arc(px, pr * 0.62, 0.0, TAU, 20, COL_GOLD, 1.8)
				c.draw_circle(px, pr * 0.20, COL_GOLD)
				c.draw_circle(px - Vector2(pr * 0.25, pr * 0.25), pr * 0.16, Color(1.0, 0.88, 0.88, 0.55))
			"striker":
				c.draw_circle(px, pr, Color(0.84, 0.78, 0.62))
				c.draw_circle(px - Vector2(1.0, 1.0), pr * 0.92, Color(0.99, 0.96, 0.86))
				c.draw_arc(px, pr, 0.0, TAU, 30, COL_TEAL, 3.0)
				c.draw_arc(px, pr * 0.66, 0.0, TAU, 24, COL_GOLD, 2.2)
				c.draw_arc(px, pr * 0.38, 0.0, TAU, 18, COL_TEAL, 1.4)
				c.draw_circle(px, pr * 0.20, COL_CRIMSON)
				c.draw_circle(px - Vector2(pr * 0.28, pr * 0.28), pr * 0.16, Color(1.0, 1.0, 1.0, 0.72))


func _board_to_px(b_pos: Vector2) -> Vector2:
	var half := _board_canvas.size.x * 0.5
	return Vector2(half + b_pos.x * half, half + b_pos.y * half)


func _px_to_board(px: Vector2) -> Vector2:
	var half := maxf(1.0, _board_canvas.size.x * 0.5)
	return Vector2((px.x - half) / half, (px.y - half) / half)


func _update_scoreboard() -> void:
	var q_str := ("  •  রানি: %s" % ("আপনি" if _queen_owner == "You" else "ইমরান ভাই")) if not _queen_owner.is_empty() else ""
	if is_instance_valid(_score_player_lbl):
		_score_player_lbl.text = "আপনি (সাদা): %d  [বাকি %d]" % [_player_score, _player_coins_left]
	if is_instance_valid(_score_ai_lbl):
		_score_ai_lbl.text = "ইমরান ভাই (কালো): %d  [বাকি %d]%s" % [_ai_score, _ai_coins_left, q_str]


func _set_player_movement_blocked(blocked: bool) -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and players[0] is ParaPlayer:
		(players[0] as ParaPlayer).ui_blocks_movement = blocked


func _play_hit_sfx(strength: float) -> void:
	if _hit_sfx_cooldown > 0.0:
		return
	_hit_sfx_cooldown = 0.055
	var audio := _find_audio_manager()
	if audio and audio.has_method("play_carrom_hit"):
		audio.play_carrom_hit(strength)


func _play_pocket_sfx() -> void:
	var audio := _find_audio_manager()
	if audio and audio.has_method("play_carrom_pocket"):
		audio.play_carrom_pocket()


func _find_audio_manager() -> Node:
	var scene := get_tree().current_scene
	if is_instance_valid(scene):
		return scene.get_node_or_null("MohollaAudio")
	return null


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


func _lbl(text: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l


func _btn(text: String, bg: Color, tc: Color, sz: int, min_h: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0.0, float(min_h))
	b.add_theme_font_size_override("font_size", sz)
	b.add_theme_color_override("font_color", tc)
	b.add_theme_color_override("font_hover_color", tc)
	b.add_theme_color_override("font_pressed_color", tc)
	b.add_theme_stylebox_override("normal", _box_style(bg, bg.lightened(0.22), 12, 14, 6))
	b.add_theme_stylebox_override("hover", _box_style(bg.lightened(0.12), COL_GOLD, 12, 14, 6))
	b.add_theme_stylebox_override("pressed", _box_style(bg.darkened(0.10), COL_GOLD, 12, 14, 6))
	return b

#endregion
