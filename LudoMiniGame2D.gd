class_name LudoMiniGame2D
extends CanvasLayer
## Full Playable 4-Player 2D Rooftop Ludo Game for "Tong & Turf"
## (Godot 4.3+, Compatibility renderer — Desktop Mouse & Mobile Touch friendly).
##
## Players:
## - 0: YOU (Red, Bottom-Left)
## - 1: Sadia Apu (Green, Top-Left)
## - 2: Arif Bhai (Yellow, Top-Right)
## - 3: Fahim Bhai (Blue, Bottom-Right)
##
## Supports Bangla & English UI live from GameState, dice tumble animation,
## glowing movable token selection, safe star squares, capturing opponents,
## bonus rolls on 6 / capture / home finish, and +Tk 60 win reward!

signal game_closed

enum Phase {
	WAIT_ROLL,
	ROLLING,
	WAIT_MOVE,
	MOVING_TOKEN,
	AI_THINK,
	GAME_OVER,
}

# Classic 52-square clockwise Ludo perimeter track on a 15x15 grid
const OUTER_TRACK: Array[Vector2i] = [
	# 0..4: Red start up left side of bottom arm
	Vector2i(6, 13), Vector2i(6, 12), Vector2i(6, 11), Vector2i(6, 10), Vector2i(6, 9),
	# 5..10: Left along bottom of left arm
	Vector2i(5, 8), Vector2i(4, 8), Vector2i(3, 8), Vector2i(2, 8), Vector2i(1, 8), Vector2i(0, 8),
	# 11: Left center
	Vector2i(0, 7),
	# 12..17: Right along top of left arm (13 = Green start!)
	Vector2i(0, 6), Vector2i(1, 6), Vector2i(2, 6), Vector2i(3, 6), Vector2i(4, 6), Vector2i(5, 6),
	# 18..23: Up left side of top arm
	Vector2i(6, 5), Vector2i(6, 4), Vector2i(6, 3), Vector2i(6, 2), Vector2i(6, 1), Vector2i(6, 0),
	# 24: Top center
	Vector2i(7, 0),
	# 25..30: Down right side of top arm (26 = Yellow start!)
	Vector2i(8, 0), Vector2i(8, 1), Vector2i(8, 2), Vector2i(8, 3), Vector2i(8, 4), Vector2i(8, 5),
	# 31..36: Right along top of right arm
	Vector2i(9, 6), Vector2i(10, 6), Vector2i(11, 6), Vector2i(12, 6), Vector2i(13, 6), Vector2i(14, 6),
	# 37: Right center
	Vector2i(14, 7),
	# 38..43: Left along bottom of right arm (39 = Blue start!)
	Vector2i(14, 8), Vector2i(13, 8), Vector2i(12, 8), Vector2i(11, 8), Vector2i(10, 8), Vector2i(9, 8),
	# 44..49: Down right side of bottom arm
	Vector2i(8, 9), Vector2i(8, 10), Vector2i(8, 11), Vector2i(8, 12), Vector2i(8, 13), Vector2i(8, 14),
	# 50..51: Bottom center & bottom-left corner
	Vector2i(7, 14), Vector2i(6, 14),
]

const START_INDEX: Array[int] = [0, 13, 26, 39]
const SAFE_INDICES: Array[int] = [0, 8, 13, 21, 26, 34, 39, 47]

const HOME_LANES: Array = [
	[Vector2i(7, 13), Vector2i(7, 12), Vector2i(7, 11), Vector2i(7, 10), Vector2i(7, 9)], # Red
	[Vector2i(1, 7), Vector2i(2, 7), Vector2i(3, 7), Vector2i(4, 7), Vector2i(5, 7)],     # Green
	[Vector2i(7, 1), Vector2i(7, 2), Vector2i(7, 3), Vector2i(7, 4), Vector2i(7, 5)],     # Yellow
	[Vector2i(13, 7), Vector2i(12, 7), Vector2i(11, 7), Vector2i(10, 7), Vector2i(9, 7)], # Blue
]

const YARD_SLOTS: Array = [
	[Vector2(1.8, 10.8), Vector2(4.2, 10.8), Vector2(1.8, 13.2), Vector2(4.2, 13.2)], # Red (BL)
	[Vector2(1.8, 1.8), Vector2(4.2, 1.8), Vector2(1.8, 4.2), Vector2(4.2, 4.2)],     # Green (TL)
	[Vector2(10.8, 1.8), Vector2(13.2, 1.8), Vector2(10.8, 4.2), Vector2(13.2, 4.2)], # Yellow (TR)
	[Vector2(10.8, 10.8), Vector2(13.2, 10.8), Vector2(10.8, 13.2), Vector2(13.2, 13.2)], # Blue (BR)
]

const PLAYER_COLORS: Array[Color] = [
	Color(0.84, 0.16, 0.22), # Red (You)
	Color(0.12, 0.62, 0.28), # Green (Sadia Apu)
	Color(0.94, 0.72, 0.12), # Yellow (Arif Bhai)
	Color(0.16, 0.44, 0.86), # Blue (Fahim Bhai)
]

const PLAYER_NAMES_BN: Array[String] = ["আপনি (লাল)", "সাদিয়া আপু (সবুজ)", "আরিফ ভাই (হলুদ)", "ফাহিম ভাই (নীল)"]
const PLAYER_NAMES_EN: Array[String] = ["You (Red)", "Sadia Apu (Green)", "Arif Bhai (Yellow)", "Fahim Bhai (Blue)"]

const COL_BG := Color(0.05, 0.08, 0.11, 0.90)
const COL_GOLD := Color(0.95, 0.74, 0.22, 1.0)
const COL_TEAL := Color(0.08, 0.46, 0.42, 1.0)
const COL_CRIMSON := Color(0.76, 0.16, 0.24, 1.0)
const COL_CREAM := Color(0.98, 0.95, 0.86, 1.0)
const COL_INK := Color(0.07, 0.08, 0.09, 1.0)

var is_open: bool = false
var phase: Phase = Phase.WAIT_ROLL
var current_player: int = 0
var dice_value: int = 1
var _roll_anim_timer: float = 0.0
var _ai_timer: float = 0.0
var _pulse_time: float = 0.0
var _rng := RandomNumberGenerator.new()

# tokens[player_idx][token_idx] = progress (-1 = yard, 0..50 = outer track, 51..55 = home lane, 56 = finished)
var _tokens: Array = []
var _movable_indices: Array[int] = []

# Smooth step-by-step pawn hopping animation + sparkle bursts
var _hop_player: int = 0
var _hop_token: int = 0
var _hop_steps_left: int = 0
var _hop_from_grid: Vector2 = Vector2.ZERO
var _hop_to_grid: Vector2 = Vector2.ZERO
var _hop_t: float = 0.0
const HOP_STEP_DUR := 0.14
var _sparkles: Array[Dictionary] = []

# UI Controls
var _root_bg: ColorRect
var _board_canvas: Control
var _dice_canvas: Control
var _title_lbl: Label
var _status_lbl: Label
var _scores_lbl: Label
var _roll_btn: Button
var _restart_btn: Button
var _exit_btn: Button
var _result_banner: PanelContainer
var _result_lbl: Label


func _ready() -> void:
	layer = 36
	_rng.randomize()
	_build_ui()
	visible = false
	get_viewport().size_changed.connect(_on_viewport_resized)
	_on_viewport_resized()


func open_game() -> void:
	is_open = true
	visible = true
	_reset_match()
	_set_player_movement_blocked(true)


func close_game() -> void:
	var quit_early := (phase != Phase.GAME_OVER)
	is_open = false
	visible = false
	_set_player_movement_blocked(false)
	if quit_early:
		var audio := _find_audio()
		if audio and audio.has_method("play_exit_tease"):
			audio.play_exit_tease("female", "সাদিয়া আপু")
	game_closed.emit()


func _process(delta: float) -> void:
	if not is_open:
		return
	_pulse_time += delta

	match phase:
		Phase.ROLLING:
			_roll_anim_timer -= delta
			if _roll_anim_timer > 0.0:
				dice_value = _rng.randi_range(1, 6)
				_update_roll_button()
			else:
				_complete_dice_roll()
		Phase.MOVING_TOKEN:
			_hop_t += delta / HOP_STEP_DUR
			if _hop_t >= 1.0:
				_advance_hop_step()
		Phase.AI_THINK:
			_ai_timer -= delta
			if _ai_timer <= 0.0:
				if _movable_indices.is_empty():
					_start_dice_roll()
				else:
					var choice := _pick_best_ai_token()
					_execute_token_move(current_player, choice)

	# Update capture/home celebration sparkles
	for i in range(_sparkles.size() - 1, -1, -1):
		var sp: Dictionary = _sparkles[i]
		sp["age"] = float(sp["age"]) + delta
		sp["pos"] = (sp["pos"] as Vector2) + (sp["vel"] as Vector2) * delta
		if float(sp["age"]) >= float(sp["life"]):
			_sparkles.remove_at(i)

	if is_instance_valid(_board_canvas):
		_board_canvas.queue_redraw()
	if is_instance_valid(_dice_canvas):
		_dice_canvas.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		close_game()
		get_viewport().set_input_as_handled()


#region Core Ludo Match Logic

func _reset_match() -> void:
	_tokens.clear()
	for _p in range(4):
		# Start with 1 token already on start square + 3 in yard for immediate turn-1 action!
		_tokens.append([0, -1, -1, -1])

	current_player = 0
	dice_value = 6
	_movable_indices.clear()
	phase = Phase.WAIT_ROLL
	if is_instance_valid(_result_banner):
		_result_banner.visible = false
	_refresh_labels()
	_set_status(_t("আপনার চাল! ছক্কা ঘোরান।", "Your Turn! Tap Roll Dice."))


func _start_dice_roll() -> void:
	phase = Phase.ROLLING
	_roll_anim_timer = 0.42
	_movable_indices.clear()
	_update_roll_button()
	var audio := _find_audio()
	if audio and audio.has_method("play_dice_roll"):
		audio.play_dice_roll()


func _complete_dice_roll() -> void:
	dice_value = _rng.randi_range(1, 6)
	_movable_indices = _get_movable_tokens(current_player, dice_value)
	_update_roll_button()

	var p_name := _get_player_name(current_player)
	if _movable_indices.is_empty():
		_set_status(_t("%s এর %d উঠেছে — কোনো চাল নেই!" % [p_name, dice_value], "%s rolled %d — no valid move!" % [p_name, dice_value]))
		_advance_to_next_player()
		return

	if current_player == 0:
		phase = Phase.WAIT_MOVE
		_set_status(_t("আপনার %d উঠেছে! আলোকিত গুটি ট্যাপ করুন।" % dice_value, "You rolled %d! Tap a glowing red token." % dice_value))
	else:
		phase = Phase.AI_THINK
		_ai_timer = 0.55
		_set_status(_t("%s এর %d উঠেছে..." % [p_name, dice_value], "%s rolled %d..." % [p_name, dice_value]))


func _get_movable_tokens(p_idx: int, roll: int) -> Array[int]:
	var res: Array[int] = []
	var p_tokens: Array = _tokens[p_idx]
	for ti in range(4):
		var prog: int = p_tokens[ti]
		if prog == -1:
			if roll == 6:
				res.append(ti)
		elif prog >= 0 and prog + roll <= 56:
			res.append(ti)
	return res


func _execute_token_move(p_idx: int, t_idx: int) -> void:
	_movable_indices.clear()
	_hop_player = p_idx
	_hop_token = t_idx
	var prog: int = _tokens[p_idx][t_idx]
	_hop_from_grid = _token_grid_pos(p_idx, t_idx)
	if prog == -1:
		_hop_steps_left = 1
		_tokens[p_idx][t_idx] = 0
	else:
		_hop_steps_left = dice_value
		_tokens[p_idx][t_idx] = prog + 1
	_hop_to_grid = _token_grid_pos(p_idx, t_idx)
	_hop_t = 0.0
	phase = Phase.MOVING_TOKEN
	_update_roll_button()
	var audio := _find_audio()
	if audio and audio.has_method("play_ui_pop"):
		audio.play_ui_pop()


func _advance_hop_step() -> void:
	_hop_steps_left -= 1
	if _hop_steps_left > 0:
		_hop_from_grid = _token_grid_pos(_hop_player, _hop_token)
		_tokens[_hop_player][_hop_token] = int(_tokens[_hop_player][_hop_token]) + 1
		_hop_to_grid = _token_grid_pos(_hop_player, _hop_token)
		_hop_t = 0.0
		var audio := _find_audio()
		if audio and audio.has_method("play_ui_pop"):
			audio.play_ui_pop()
		return

	# Final landing resolution (capture, home finish, bonus turn!)
	var p_idx := _hop_player
	var t_idx := _hop_token
	var final_prog: int = _tokens[p_idx][t_idx]
	var bonus_turn := (dice_value == 6)
	var captured := false
	var reached_home := false

	if final_prog == 56:
		reached_home = true
		bonus_turn = true
		_spawn_sparkles(_token_grid_pos(p_idx, t_idx), COL_GOLD, 18)
	elif final_prog >= 0 and final_prog <= 50:
		var g_idx := (START_INDEX[p_idx] + final_prog) % 52
		if not SAFE_INDICES.has(g_idx):
			captured = _try_capture_at(p_idx, g_idx)
			if captured:
				bonus_turn = true
				_spawn_sparkles(_token_grid_pos(p_idx, t_idx), PLAYER_COLORS[p_idx], 16)

	_refresh_labels()

	var audio := _find_audio()
	if (captured or reached_home) and audio and audio.has_method("play_carrom_pocket"):
		audio.play_carrom_pocket()
	elif audio and audio.has_method("play_carrom_hit"):
		audio.play_carrom_hit(0.6)

	if _count_home(p_idx) >= 4:
		_finish_match(p_idx)
		return

	var p_name := _get_player_name(p_idx)
	if bonus_turn:
		if captured:
			_set_status(_t("%s গুটি কেটেছে! বোনাস চাল!" % p_name, "%s captured a token! Bonus roll!" % p_name))
		elif reached_home:
			_set_status(_t("%s এর গুটি ঘরে পৌঁছেছে! বোনাস চাল!" % p_name, "%s reached Home! Bonus roll!" % p_name))
		else:
			_set_status(_t("%s এর ৬ উঠেছে! আবার চাল!" % p_name, "%s rolled a 6! Roll again!" % p_name))
		if p_idx == 0:
			phase = Phase.WAIT_ROLL
		else:
			phase = Phase.AI_THINK
			_ai_timer = 0.58
		_update_roll_button()
	else:
		_advance_to_next_player()


func _spawn_sparkles(grid_pos: Vector2, col: Color, count: int) -> void:
	for _i in range(count):
		var a := _rng.randf_range(0.0, TAU)
		var spd := _rng.randf_range(1.4, 3.8)
		_sparkles.append({
			"pos": grid_pos,
			"vel": Vector2(cos(a), sin(a)) * spd,
			"col": col.lightened(_rng.randf_range(0.0, 0.35)),
			"age": 0.0,
			"life": _rng.randf_range(0.38, 0.72),
		})


func _try_capture_at(attacker: int, global_idx: int) -> bool:
	var did_capture := false
	for op in range(4):
		if op == attacker:
			continue
		var op_tokens: Array = _tokens[op]
		for ti in range(4):
			var prog: int = op_tokens[ti]
			if prog >= 0 and prog <= 50:
				var op_global := (START_INDEX[op] + prog) % 52
				if op_global == global_idx:
					op_tokens[ti] = -1 # Send captured opponent back to yard!
					did_capture = true
	return did_capture


func _advance_to_next_player() -> void:
	current_player = (current_player + 1) % 4
	_movable_indices.clear()
	if current_player == 0:
		phase = Phase.WAIT_ROLL
		_set_status(_t("আপনার চাল! ছক্কা ঘোরান।", "Your Turn! Tap Roll Dice."))
	else:
		phase = Phase.AI_THINK
		_ai_timer = 0.62
		_set_status(_t("%s ছক্কা ঘোরাচ্ছেন..." % _get_player_name(current_player), "%s is rolling..." % _get_player_name(current_player)))
	_update_roll_button()


func _pick_best_ai_token() -> int:
	var best_ti: int = _movable_indices[0]
	var best_score := -999.0
	var p_tokens: Array = _tokens[current_player]

	for ti in _movable_indices:
		var prog: int = p_tokens[ti]
		var score := 0.0
		if prog == -1:
			score += 55.0 # Bring new token out!
		else:
			var next_prog := prog + dice_value
			if next_prog == 56:
				score += 120.0 # Reach home!
			elif next_prog > 50:
				score += 75.0 + float(next_prog) # Safe inside home stretch
			else:
				var g_idx := (START_INDEX[current_player] + next_prog) % 52
				if SAFE_INDICES.has(g_idx):
					score += 40.0
				# Huge priority for capturing an opponent!
				for op in range(4):
					if op == current_player:
						continue
					for oti in range(4):
						var oprog: int = _tokens[op][oti]
						if oprog >= 0 and oprog <= 50 and (START_INDEX[op] + oprog) % 52 == g_idx and not SAFE_INDICES.has(g_idx):
							score += 140.0
				score += float(next_prog) * 0.8
		if score > best_score:
			best_score = score
			best_ti = ti
	return best_ti


func _finish_match(winner: int) -> void:
	phase = Phase.GAME_OVER
	_update_roll_button()
	var gs := _gs()
	if winner == 0:
		_result_lbl.text = _t("অভিনন্দন! আপনি ছাদের লুডুতে জিতেছেন!\n(+৳৬০ পুরস্কার!)", "YOU WON ROOFTOP LUDO!\n(+Tk 60 Reward!)")
		if gs and gs.has_method("add_taka"):
			gs.add_taka(60, _t("ছাদের লুডুতে জয়ী!", "Won Rooftop Ludo!"))
	else:
		var w_name := _get_player_name(winner)
		_result_lbl.text = _t("%s জিতেছেন!\n(+৳১৫ আড্ডা বোনাস)" % w_name, "%s Won This Round!\n(+Tk 15 Adda Bonus)" % w_name)
		if gs and gs.has_method("add_taka"):
			gs.add_taka(15, _t("ছাদে বন্ধুদের সাথে লুডু আড্ডা", "Played Rooftop Ludo with friends"))
	_result_banner.visible = true


func _count_home(p_idx: int) -> int:
	var c := 0
	for prog in _tokens[p_idx]:
		if int(prog) >= 56:
			c += 1
	return c

#endregion

#region 2D Board Drawing & Token Selection

func _token_grid_pos(p_idx: int, t_idx: int) -> Vector2:
	var prog: int = _tokens[p_idx][t_idx]
	if prog == -1:
		return YARD_SLOTS[p_idx][t_idx]
	if prog >= 56:
		var home_offsets := [Vector2(7.0, 8.1), Vector2(5.9, 7.0), Vector2(7.0, 5.9), Vector2(8.1, 7.0)]
		return home_offsets[p_idx] + Vector2(float(t_idx - 1.5) * 0.22, 0.0)
	if prog > 50:
		var lane_cell: Vector2i = HOME_LANES[p_idx][prog - 51]
		return Vector2(float(lane_cell.x) + 0.5, float(lane_cell.y) + 0.5)
	var g_idx := (START_INDEX[p_idx] + prog) % 52
	var cell: Vector2i = OUTER_TRACK[g_idx]
	return Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5)


func _on_board_gui_input(event: InputEvent) -> void:
	if phase != Phase.WAIT_MOVE or current_player != 0:
		return
	var clicked := false
	var click_px := Vector2.ZERO
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked = true
		click_px = event.position
	elif event is InputEventScreenTouch and event.pressed:
		clicked = true
		click_px = event.position
	if not clicked:
		return

	var side := _board_canvas.size.x
	var bezel := maxf(8.0, side * 0.026)
	var cell_px := (side - bezel * 2.0) / 15.0
	var off := Vector2(bezel, bezel)
	var best_ti := -1
	var best_dist := cell_px * 1.45
	for ti in _movable_indices:
		var tp := off + _token_grid_pos(0, ti) * cell_px
		var d := tp.distance_to(click_px)
		if d < best_dist:
			best_dist = d
			best_ti = ti

	if best_ti != -1:
		_execute_token_move(0, best_ti)


func _on_draw_board() -> void:
	var c := _board_canvas
	var side := c.size.x
	if side <= 10.0:
		return

	# Handcrafted carved teak outer bezel (10px inset frame!)
	var bezel := maxf(8.0, side * 0.026)
	c.draw_rect(Rect2(Vector2.ZERO, Vector2(side, side)), Color(0.24, 0.13, 0.06), true)
	c.draw_rect(Rect2(Vector2(2, 2), Vector2(side - 4, side - 4)), Color(0.46, 0.28, 0.14), false, 2.5)
	for corner in [Vector2(bezel * 0.5, bezel * 0.5), Vector2(side - bezel * 0.5, bezel * 0.5), Vector2(bezel * 0.5, side - bezel * 0.5), Vector2(side - bezel * 0.5, side - bezel * 0.5)]:
		c.draw_circle(corner, 3.2, COL_GOLD)

	var inner := side - bezel * 2.0
	var off := Vector2(bezel, bezel)
	var cell := inner / 15.0

	# Warm ivory paper board surface
	c.draw_rect(Rect2(off, Vector2(inner, inner)), Color(0.97, 0.95, 0.89), true)

	# 4 Richly Framed Colored Home Yards with beveled inner cushions
	var yard_rects := [
		Rect2(off + Vector2(0, 9 * cell), Vector2(6 * cell, 6 * cell)),
		Rect2(off + Vector2(0, 0), Vector2(6 * cell, 6 * cell)),
		Rect2(off + Vector2(9 * cell, 0), Vector2(6 * cell, 6 * cell)),
		Rect2(off + Vector2(9 * cell, 9 * cell), Vector2(6 * cell, 6 * cell)),
	]
	for pi in range(4):
		var yr: Rect2 = yard_rects[pi]
		var col := PLAYER_COLORS[pi]
		c.draw_rect(yr, col.darkened(0.10), true)
		c.draw_rect(yr.grow(-cell * 0.20), col, true)
		# Active player glow highlight around their yard!
		if pi == current_player:
			c.draw_rect(yr.grow(-2.0), COL_GOLD, false, 3.5)
		var inner_pad := yr.grow(-cell * 0.85)
		c.draw_rect(inner_pad, Color(0.99, 0.98, 0.94), true)
		c.draw_rect(inner_pad, col.darkened(0.20), false, 2.0)
		for slot in YARD_SLOTS[pi]:
			var sp: Vector2 = off + slot * cell
			c.draw_circle(sp + Vector2(1.0, 2.0), cell * 0.45, Color(0.0, 0.0, 0.0, 0.14))
			c.draw_circle(sp, cell * 0.45, col.lightened(0.42))
			c.draw_arc(sp, cell * 0.45, 0.0, TAU, 24, col, 2.4)
			c.draw_arc(sp, cell * 0.30, 0.0, TAU, 18, Color(1.0, 1.0, 1.0, 0.55), 1.4)

	# Colored Home Stretch Lanes & Start Squares
	for pi in range(4):
		var col := PLAYER_COLORS[pi]
		for hc in HOME_LANES[pi]:
			var hr := Rect2(off + Vector2(hc.x * cell, hc.y * cell), Vector2(cell, cell))
			c.draw_rect(hr, col.lightened(0.18), true)
			c.draw_rect(hr.grow(-2.0), Color(1.0, 1.0, 1.0, 0.16), false, 1.2)
		var sc: Vector2i = OUTER_TRACK[START_INDEX[pi]]
		c.draw_rect(Rect2(off + Vector2(sc.x * cell, sc.y * cell), Vector2(cell, cell)), col, true)

	# 5-Point Golden Safe Stars!
	for s_idx in SAFE_INDICES:
		var cell_i: Vector2i = OUTER_TRACK[s_idx]
		var ctr := off + Vector2(cell_i.x + 0.5, cell_i.y + 0.5) * cell
		_draw_star_poly(c, ctr, cell * 0.34, cell * 0.15, Color(0.96, 0.80, 0.22), Color(0.54, 0.36, 0.06))

	# Crisp Grid Lines on the Cross Tracks
	var grid_col := Color(0.24, 0.20, 0.16, 0.50)
	for gx in range(15):
		for gy in range(15):
			var in_yard := (gx < 6 or gx >= 9) and (gy < 6 or gy >= 9)
			var in_home := (gx >= 6 and gx < 9 and gy >= 6 and gy < 9)
			if not in_yard and not in_home:
				c.draw_rect(Rect2(off + Vector2(gx * cell, gy * cell), Vector2(cell, cell)), grid_col, false, 1.2)

	# Center 4-Triangle Ornate Home Crown
	var mid := off + Vector2(7.5, 7.5) * cell
	var tl := off + Vector2(6, 6) * cell
	var tr := off + Vector2(9, 6) * cell
	var br := off + Vector2(9, 9) * cell
	var bl := off + Vector2(6, 9) * cell
	c.draw_colored_polygon(PackedVector2Array([bl, br, mid]), PLAYER_COLORS[0])
	c.draw_colored_polygon(PackedVector2Array([tl, bl, mid]), PLAYER_COLORS[1])
	c.draw_colored_polygon(PackedVector2Array([tl, tr, mid]), PLAYER_COLORS[2])
	c.draw_colored_polygon(PackedVector2Array([tr, br, mid]), PLAYER_COLORS[3])
	c.draw_rect(Rect2(tl, Vector2(3 * cell, 3 * cell)), Color(0.22, 0.13, 0.06), false, 2.4)
	c.draw_circle(mid, cell * 0.42, Color(0.98, 0.92, 0.72))
	c.draw_arc(mid, cell * 0.42, 0.0, TAU, 24, Color(0.68, 0.46, 0.12), 2.2)
	_draw_star_poly(c, mid, cell * 0.30, cell * 0.13, COL_GOLD, Color(0.55, 0.32, 0.06))

	# Draw All 16 Sculpted 3D-Shaded Pawns (with smooth step-by-step hop arc!)
	for pi in range(4):
		var col := PLAYER_COLORS[pi]
		for ti in range(4):
			var gpos := _token_grid_pos(pi, ti)
			var hop_lift := 0.0
			if phase == Phase.MOVING_TOKEN and pi == _hop_player and ti == _hop_token:
				var u := clampf(_hop_t, 0.0, 1.0)
				gpos = _hop_from_grid.lerp(_hop_to_grid, u)
				hop_lift = sin(PI * u) * cell * 0.65

			var pos := off + gpos * cell
			pos += Vector2(float((ti % 2) * 2 - 1), float((ti / 2) * 2 - 1)) * (cell * 0.075)
			var r := cell * 0.36

			# Glowing pulse ring for selectable player tokens
			if pi == 0 and phase == Phase.WAIT_MOVE and _movable_indices.has(ti):
				var pulse := 1.16 + 0.26 * sin(_pulse_time * 8.5)
				c.draw_arc(pos, r * pulse, 0.0, TAU, 26, COL_GOLD, 3.6)

			# Ground cast shadow (shrinks slightly as pawn hops into the air!)
			var sh_scale := clampf(1.0 - hop_lift / (cell * 2.2), 0.65, 1.0)
			c.draw_circle(pos + Vector2(2.0, 3.5), r * sh_scale, Color(0.0, 0.0, 0.0, 0.30))

			# 3D-shaded sculpted Pawn pedestal + conical body + glossy head!
			var draw_p := pos - Vector2(0.0, hop_lift)
			c.draw_circle(draw_p, r, col.darkened(0.25))
			c.draw_circle(draw_p - Vector2(0.0, r * 0.12), r * 0.86, col)
			c.draw_arc(draw_p, r, 0.0, TAU, 22, Color(0.98, 0.96, 0.90), 1.8)
			c.draw_circle(draw_p - Vector2(0.0, r * 0.38), r * 0.46, col.lightened(0.18))
			c.draw_circle(draw_p - Vector2(r * 0.14, r * 0.50), r * 0.18, Color(1.0, 1.0, 1.0, 0.82))

	# Celebration Sparkles on Capture / Home!
	for sp in _sparkles:
		var alpha := 1.0 - (float(sp["age"]) / float(sp["life"]))
		var col: Color = sp["col"]
		var p_px := off + (sp["pos"] as Vector2) * cell
		c.draw_circle(p_px, 4.0 * alpha + 1.5, Color(col.r, col.g, col.b, alpha))


func _draw_star_poly(c: Control, ctr: Vector2, outer_r: float, inner_r: float, fill: Color, rim: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(10):
		var a := -PI * 0.5 + float(i) * (PI / 5.0)
		var r := outer_r if (i % 2 == 0) else inner_r
		pts.append(ctr + Vector2(cos(a), sin(a)) * r)
	c.draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	c.draw_polyline(pts, rim, 1.4)


func _on_draw_dice() -> void:
	if not is_instance_valid(_dice_canvas):
		return
	var c := _dice_canvas
	var s := minf(c.size.x, c.size.y)
	var ctr := c.size * 0.5
	var shake := Vector2(sin(_pulse_time * 42.0), cos(_pulse_time * 36.0)) * 3.5 if phase == Phase.ROLLING else Vector2.ZERO
	var d_sz := s * 0.78
	var rect := Rect2(ctr - Vector2(d_sz, d_sz) * 0.5 + shake, Vector2(d_sz, d_sz))
	var p_col := PLAYER_COLORS[current_player]

	# Drop shadow + 3D beveled ivory die cube
	c.draw_rect(Rect2(rect.position + Vector2(3, 4), rect.size), Color(0.0, 0.0, 0.0, 0.35), true)
	c.draw_rect(rect, Color(0.98, 0.96, 0.90), true)
	c.draw_rect(rect, p_col, false, 3.0)
	c.draw_rect(rect.grow(-3.0), Color(0.84, 0.78, 0.66), false, 1.4)

	# Authentic Dice Pip Layouts (1..6)
	var pip_r := d_sz * 0.095
	var o := d_sz * 0.25
	var c0 := rect.position + rect.size * 0.5
	var pip_map := {
		1: [Vector2.ZERO],
		2: [Vector2(-o, -o), Vector2(o, o)],
		3: [Vector2(-o, -o), Vector2.ZERO, Vector2(o, o)],
		4: [Vector2(-o, -o), Vector2(o, -o), Vector2(-o, o), Vector2(o, o)],
		5: [Vector2(-o, -o), Vector2(o, -o), Vector2.ZERO, Vector2(-o, o), Vector2(o, o)],
		6: [Vector2(-o, -o), Vector2(o, -o), Vector2(-o, 0), Vector2(o, 0), Vector2(-o, o), Vector2(o, o)],
	}
	var pip_col := COL_CRIMSON if (dice_value == 6 or dice_value == 1) else Color(0.12, 0.14, 0.18)
	for off_p in pip_map.get(dice_value, [Vector2.ZERO]):
		c.draw_circle(c0 + off_p, pip_r, pip_col)

#endregion

#region UI Construction & Localization Helpers

func _build_ui() -> void:
	_root_bg = ColorRect.new()
	_root_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_bg.color = COL_BG
	add_child(_root_bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_bg.add_child(center)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 8)
	center.add_child(v)

	# Top Bar
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)

	var hdr := PanelContainer.new()
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_stylebox_override("panel", _box_style(Color(0.10, 0.16, 0.19, 0.96), COL_GOLD, 14, 14, 7))
	top.add_child(hdr)

	var hdr_v := VBoxContainer.new()
	hdr.add_child(hdr_v)
	_title_lbl = _lbl("ছাদের লুডু আড্ডা", 16, COL_GOLD)
	hdr_v.add_child(_title_lbl)
	_scores_lbl = _lbl("", 12, COL_CREAM)
	hdr_v.add_child(_scores_lbl)

	_restart_btn = _btn("নতুন খেলা", COL_TEAL, COL_CREAM, 13, 40)
	_restart_btn.pressed.connect(_reset_match)
	top.add_child(_restart_btn)

	_exit_btn = _btn("বন্ধ করুন", COL_CRIMSON, COL_CREAM, 13, 40)
	_exit_btn.pressed.connect(close_game)
	top.add_child(_exit_btn)

	_status_lbl = _lbl("", 14, COL_GOLD)
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_status_lbl)

	# Ludo 2D Canvas
	var wrap := CenterContainer.new()
	v.add_child(wrap)

	_board_canvas = Control.new()
	_board_canvas.custom_minimum_size = Vector2(440, 440)
	_board_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_board_canvas.draw.connect(_on_draw_board)
	_board_canvas.gui_input.connect(_on_board_gui_input)
	wrap.add_child(_board_canvas)

	# Bottom Tactile Dice Tray + Big Roll Button
	var dice_row := HBoxContainer.new()
	dice_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dice_row.add_theme_constant_override("separation", 14)
	v.add_child(dice_row)

	_dice_canvas = Control.new()
	_dice_canvas.custom_minimum_size = Vector2(56, 56)
	_dice_canvas.draw.connect(_on_draw_dice)
	dice_row.add_child(_dice_canvas)

	_roll_btn = _btn("ছক্কা ঘোরান!", COL_GOLD, COL_INK, 17, 50)
	_roll_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roll_btn.pressed.connect(_on_roll_pressed)
	dice_row.add_child(_roll_btn)

	# Win Banner
	_result_banner = PanelContainer.new()
	_result_banner.visible = false
	_result_banner.set_anchors_preset(Control.PRESET_CENTER)
	_result_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_result_banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	_result_banner.add_theme_stylebox_override("panel", _box_style(Color(0.08, 0.12, 0.14, 0.97), COL_GOLD, 18, 24, 18))
	_root_bg.add_child(_result_banner)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 12)
	_result_banner.add_child(rv)

	_result_lbl = _lbl("", 19, COL_GOLD)
	_result_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(_result_lbl)

	var rb := HBoxContainer.new()
	rb.alignment = BoxContainer.ALIGNMENT_CENTER
	rb.add_theme_constant_override("separation", 10)
	rv.add_child(rb)

	var again := _btn("আবার খেলুন", COL_GOLD, COL_INK, 14, 42)
	again.pressed.connect(_reset_match)
	rb.add_child(again)

	var back := _btn("ছাদে ফিরুন", COL_TEAL, COL_CREAM, 14, 42)
	back.pressed.connect(close_game)
	rb.add_child(back)


func _on_roll_pressed() -> void:
	if phase == Phase.WAIT_ROLL and current_player == 0:
		_start_dice_roll()


func _update_roll_button() -> void:
	if not is_instance_valid(_roll_btn):
		return
	var can_roll := (phase == Phase.WAIT_ROLL and current_player == 0)
	_roll_btn.disabled = not can_roll
	if phase == Phase.ROLLING:
		_roll_btn.text = _t("ছক্কা ঘুরছে... [ %d ]" % dice_value, "Rolling... [ %d ]" % dice_value)
	elif can_roll:
		_roll_btn.text = _t("ছক্কা ঘোরান! (আগের মান: %d)" % dice_value, "ROLL DICE! (Last: %d)" % dice_value)
	else:
		_roll_btn.text = _t("%s • ছক্কা: [ %d ]" % [_get_player_name(current_player), dice_value], "%s • Dice: [ %d ]" % [_get_player_name(current_player), dice_value])


func _refresh_labels() -> void:
	if is_instance_valid(_title_lbl):
		_title_lbl.text = _t("ছাদের লুডু আড্ডা (৪ জন)", "ROOFTOP LUDO PARTY (4 PLAYERS)")
	if is_instance_valid(_restart_btn):
		_restart_btn.text = _t("নতুন খেলা", "RESTART")
	if is_instance_valid(_exit_btn):
		_exit_btn.text = _t("ছাদে ফিরুন", "EXIT LUDO")
	if is_instance_valid(_scores_lbl):
		_scores_lbl.text = _t(
			"ঘরে পৌঁছেছে — আপনি: %d/4 | সাদিয়া: %d/4 | আরিফ: %d/4 | ফাহিম: %d/4" % [_count_home(0), _count_home(1), _count_home(2), _count_home(3)],
			"Home — You: %d/4 | Sadia: %d/4 | Arif: %d/4 | Fahim: %d/4" % [_count_home(0), _count_home(1), _count_home(2), _count_home(3)]
		)
	_update_roll_button()


func _set_status(msg: String) -> void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text = msg


func _on_viewport_resized() -> void:
	if not is_instance_valid(_board_canvas):
		return
	var vp := get_viewport().get_visible_rect().size
	var side := clampf(minf(vp.x - 36.0, vp.y - 195.0), 270.0, 500.0)
	_board_canvas.custom_minimum_size = Vector2(side, side)


func _get_player_name(idx: int) -> String:
	var gs := _gs()
	if gs and gs.is_bangla():
		return PLAYER_NAMES_BN[idx]
	return PLAYER_NAMES_EN[idx]


func _t(bn: String, en: String) -> String:
	var gs := _gs()
	return gs.tr_text(bn, en) if gs else bn


func _gs() -> Node:
	return get_node_or_null("/root/GameState")


func _find_audio() -> Node:
	var scene := get_tree().current_scene
	return scene.get_node_or_null("MohollaAudio") if is_instance_valid(scene) else null


func _set_player_movement_blocked(blocked: bool) -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and players[0] is ParaPlayer:
		(players[0] as ParaPlayer).ui_blocks_movement = blocked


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
	b.add_theme_stylebox_override("disabled", _box_style(Color(0.20, 0.23, 0.24, 0.75), Color(0.32, 0.35, 0.36), 12, 14, 6))
	return b

#endregion
