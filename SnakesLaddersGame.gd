class_name SnakesLaddersGame
extends CanvasLayer
## Playable Bangladeshi Rooftop "সাপ-লুডু" (Snakes & Ladders) Board Game
## vs "গানের তানিয়া" on the South-Left Party Rooftop!
##
## Features:
## - Handcrafted wooden 10x10 classic zigzag board (1..100) with vibrant Bengali tile styling.
## - 6 Bamboo Ladders (মই) & 6 Colorful Curved Snakes (সাপ) with eyes and forked tongues.
## - Visual 3D-shaded tumbling Die, smooth animated pawn hops, ladder climbs & snake slides!
## - Pure Bangla UI, +৳৫৫ victory reward, and playful female opponent early-exit tease!

signal game_closed

enum Phase {
	WAIT_ROLL,
	ROLLING,
	MOVING,
	SLIDE_OR_CLIMB,
	AI_WAIT,
	GAME_OVER,
}

const LADDERS: Dictionary = {
	4: 25,
	13: 46,
	33: 49,
	42: 63,
	50: 69,
	62: 81,
	74: 92,
}

const SNAKES: Dictionary = {
	27: 7,
	40: 3,
	43: 18,
	54: 31,
	66: 45,
	89: 53,
	97: 78,
}

const COL_BG := Color(0.05, 0.08, 0.11, 0.90)
const COL_GOLD := Color(0.95, 0.74, 0.22, 1.0)
const COL_TEAL := Color(0.08, 0.46, 0.42, 1.0)
const COL_CRIMSON := Color(0.76, 0.16, 0.24, 1.0)
const COL_CREAM := Color(0.98, 0.95, 0.86, 1.0)
const COL_INK := Color(0.07, 0.08, 0.09, 1.0)

var is_open: bool = false
var phase: Phase = Phase.WAIT_ROLL
var _turn: int = 0 # 0 = Player (Crimson), 1 = Tania (Royal Teal)
var _pos: Array[int] = [1, 1]
var _dice: int = 6
var _roll_t: float = 0.0
var _ai_t: float = 0.0
var _pulse_t: float = 0.0
var _rng := RandomNumberGenerator.new()

# Smooth step-by-step hop & ladder/snake animation
var _steps_left: int = 0
var _anim_from: Vector2 = Vector2.ZERO
var _anim_to: Vector2 = Vector2.ZERO
var _anim_t: float = 0.0
var _anim_dur: float = 0.14
var _slide_target_sq: int = 1

# UI Nodes
var _root_bg: ColorRect
var _board_canvas: Control
var _dice_canvas: Control
var _status_lbl: Label
var _score_lbl: Label
var _roll_btn: Button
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
	_set_player_blocked(true)


func close_game() -> void:
	var quit_early := (phase != Phase.GAME_OVER)
	is_open = false
	visible = false
	_set_player_blocked(false)
	if quit_early:
		_trigger_exit_tease()
	game_closed.emit()


func _process(delta: float) -> void:
	if not is_open:
		return
	_pulse_t += delta

	match phase:
		Phase.ROLLING:
			_roll_t -= delta
			if _roll_t > 0.0:
				_dice = _rng.randi_range(1, 6)
				_update_roll_btn()
			else:
				_finish_roll()
		Phase.MOVING:
			_anim_t += delta / _anim_dur
			if _anim_t >= 1.0:
				_advance_step()
		Phase.SLIDE_OR_CLIMB:
			_anim_t += delta / 0.55
			if _anim_t >= 1.0:
				_pos[_turn] = _slide_target_sq
				_finish_turn()
		Phase.AI_WAIT:
			_ai_t -= delta
			if _ai_t <= 0.0:
				_start_roll()

	if is_instance_valid(_board_canvas):
		_board_canvas.queue_redraw()
	if is_instance_valid(_dice_canvas):
		_dice_canvas.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		close_game()
		get_viewport().set_input_as_handled()


#region Core Game Logic

func _reset_match() -> void:
	_pos = [1, 1]
	_turn = 0
	_dice = 6
	phase = Phase.WAIT_ROLL
	if is_instance_valid(_result_banner):
		_result_banner.visible = false
	_refresh_scores()
	_status_lbl.text = "আপনার চাল! সাপ-লুডুর ছক্কা ঘোরান।"
	_update_roll_btn()


func _start_roll() -> void:
	phase = Phase.ROLLING
	_roll_t = 0.42
	_update_roll_btn()
	var audio := _find_audio()
	if audio and audio.has_method("play_dice_roll"):
		audio.play_dice_roll()


func _finish_roll() -> void:
	_dice = _rng.randi_range(1, 6)
	_update_roll_btn()
	var who := "আপনার" if _turn == 0 else "গানের তানিয়ার"
	if _pos[_turn] + _dice > 100:
		_status_lbl.text = "%s %d উঠেছে — ১০০ পেরিয়ে যাচ্ছে, চাল বাদ!" % [who, _dice]
		_next_player()
		return

	_steps_left = _dice
	_anim_from = _sq_to_grid(_pos[_turn])
	_pos[_turn] += 1
	_anim_to = _sq_to_grid(_pos[_turn])
	_anim_t = 0.0
	_anim_dur = 0.13
	phase = Phase.MOVING
	_status_lbl.text = "%s ছক্কায় উঠেছে %d!" % [who, _dice]
	var audio := _find_audio()
	if audio and audio.has_method("play_ui_pop"):
		audio.play_ui_pop()


func _advance_step() -> void:
	_steps_left -= 1
	if _steps_left > 0:
		_anim_from = _sq_to_grid(_pos[_turn])
		_pos[_turn] += 1
		_anim_to = _sq_to_grid(_pos[_turn])
		_anim_t = 0.0
		var audio := _find_audio()
		if audio and audio.has_method("play_ui_pop"):
			audio.play_ui_pop()
		return

	var sq := _pos[_turn]
	var who := "আপনি" if _turn == 0 else "তানিয়া"
	if LADDERS.has(sq):
		_slide_target_sq = int(LADDERS[sq])
		_anim_from = _sq_to_grid(sq)
		_anim_to = _sq_to_grid(_slide_target_sq)
		_anim_t = 0.0
		phase = Phase.SLIDE_OR_CLIMB
		_status_lbl.text = "দারুণ! %s মই বেয়ে %d থেকে %d-এ উঠলেন!" % [who, sq, _slide_target_sq]
		var audio := _find_audio()
		if audio and audio.has_method("play_carrom_pocket"):
			audio.play_carrom_pocket()
	elif SNAKES.has(sq):
		_slide_target_sq = int(SNAKES[sq])
		_anim_from = _sq_to_grid(sq)
		_anim_to = _sq_to_grid(_slide_target_sq)
		_anim_t = 0.0
		phase = Phase.SLIDE_OR_CLIMB
		_status_lbl.text = "ওহ হো! সাপে কাটলো — %s %d থেকে %d-এ নেমে গেলেন!" % [who, sq, _slide_target_sq]
		var audio := _find_audio()
		if audio and audio.has_method("play_carrom_hit"):
			audio.play_carrom_hit(0.75)
	else:
		_finish_turn()


func _finish_turn() -> void:
	_refresh_scores()
	if _pos[_turn] >= 100:
		_end_match(_turn == 0)
		return
	if _dice == 6:
		var who := "আপনার" if _turn == 0 else "তানিয়ার"
		_status_lbl.text = "%s ৬ উঠেছে! বোনাস চাল!" % who
		if _turn == 0:
			phase = Phase.WAIT_ROLL
		else:
			phase = Phase.AI_WAIT
			_ai_t = 0.65
		_update_roll_btn()
	else:
		_next_player()


func _next_player() -> void:
	_turn = 1 - _turn
	if _turn == 0:
		phase = Phase.WAIT_ROLL
		_status_lbl.text = "আপনার চাল! ছক্কা ঘোরান।"
	else:
		phase = Phase.AI_WAIT
		_ai_t = 0.65
		_status_lbl.text = "গানের তানিয়া ছক্কা ঘোরাচ্ছেন..."
	_update_roll_btn()


func _end_match(player_won: bool) -> void:
	phase = Phase.GAME_OVER
	_update_roll_btn()
	var gs := get_node_or_null("/root/GameState")
	if player_won:
		_result_lbl.text = "অভিনন্দন! আপনি ছাদের সাপ-লুডু জিতেছেন!\n(+৳৫৫ পুরস্কার!)"
		if gs and gs.has_method("add_taka"):
			gs.add_taka(55, "ছাদের সাপ-লুডুতে জয়ী!")
	else:
		_result_lbl.text = "গানের তানিয়া সাপ-লুডু জিতেছেন!\n(+৳১৫ আড্ডা বোনাস)"
		if gs and gs.has_method("add_taka"):
			gs.add_taka(15, "ছাদে সাপ-লুডু আড্ডা")
	_result_banner.visible = true


func _sq_to_grid(sq: int) -> Vector2:
	var idx := clampi(sq - 1, 0, 99)
	var row_from_bottom := idx / 10
	var col_in_row := idx % 10
	var gx := col_in_row if (row_from_bottom % 2 == 0) else (9 - col_in_row)
	var gy := 9 - row_from_bottom
	return Vector2(float(gx) + 0.5, float(gy) + 0.5)

#endregion

#region Handcrafted 10x10 Board, Snakes, Ladders & Dice Drawing

func _on_draw_board() -> void:
	var c := _board_canvas
	var side := c.size.x
	if side <= 10.0:
		return
	var bezel := maxf(8.0, side * 0.025)
	c.draw_rect(Rect2(Vector2.ZERO, Vector2(side, side)), Color(0.24, 0.13, 0.06), true)
	c.draw_rect(Rect2(Vector2(2, 2), Vector2(side - 4, side - 4)), COL_GOLD, false, 2.2)

	var inner := side - bezel * 2.0
	var off := Vector2(bezel, bezel)
	var cell := inner / 10.0
	var font := ThemeDB.fallback_font
	var fsz := maxi(10, int(cell * 0.28))

	var palette := [
		Color(0.98, 0.94, 0.80),
		Color(0.86, 0.94, 0.84),
		Color(0.98, 0.86, 0.78),
		Color(0.86, 0.90, 0.98),
	]

	for sq in range(1, 101):
		var g := _sq_to_grid(sq)
		var rect := Rect2(off + Vector2((g.x - 0.5) * cell, (g.y - 0.5) * cell), Vector2(cell, cell))
		var tile_col: Color = COL_GOLD.lightened(0.25) if sq == 100 else palette[(sq - 1) % palette.size()]
		c.draw_rect(rect, tile_col, true)
		c.draw_rect(rect, Color(0.32, 0.24, 0.16, 0.35), false, 1.0)
		c.draw_string(font, rect.position + Vector2(3.0, fsz + 2.0), str(sq), HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(0.20, 0.16, 0.12, 0.75))

	# Draw Bamboo Ladders (মই)
	for start_sq in LADDERS.keys():
		var p1 := off + _sq_to_grid(int(start_sq)) * cell
		var p2 := off + _sq_to_grid(int(LADDERS[start_sq])) * cell
		var dir := (p2 - p1).normalized()
		var perp := Vector2(-dir.y, dir.x) * (cell * 0.17)
		c.draw_line(p1 - perp, p2 - perp, Color(0.46, 0.26, 0.08), 3.6)
		c.draw_line(p1 + perp, p2 + perp, Color(0.46, 0.26, 0.08), 3.6)
		var rungs := maxi(4, int(p1.distance_to(p2) / (cell * 0.42)))
		for ri in range(1, rungs):
			var u := float(ri) / float(rungs)
			var rp := p1.lerp(p2, u)
			c.draw_line(rp - perp, rp + perp, Color(0.66, 0.42, 0.14), 2.4)

	# Draw Colorful Curved Snakes (সাপ)
	var snake_colors := [Color(0.12, 0.58, 0.26), Color(0.76, 0.18, 0.28), Color(0.56, 0.18, 0.62), Color(0.16, 0.46, 0.74)]
	var si := 0
	for head_sq in SNAKES.keys():
		var p_head := off + _sq_to_grid(int(head_sq)) * cell
		var p_tail := off + _sq_to_grid(int(SNAKES[head_sq])) * cell
		var dir := (p_tail - p_head)
		var perp := Vector2(-dir.y, dir.x).normalized()
		var scol: Color = snake_colors[si % snake_colors.size()]
		si += 1
		var pts := PackedVector2Array()
		for k in range(15):
			var u := float(k) / 14.0
			var wave := sin(u * PI * 3.0) * (cell * 0.26) * (1.0 - u * 0.5)
			pts.append(p_head.lerp(p_tail, u) + perp * wave)
		c.draw_polyline(pts, scol.darkened(0.25), 6.5)
		c.draw_polyline(pts, scol, 4.2)
		# Snake head + glowing yellow eyes!
		c.draw_circle(p_head, cell * 0.19, scol)
		c.draw_circle(p_head + Vector2(-3.0, -2.0), 2.2, COL_GOLD)
		c.draw_circle(p_head + Vector2(3.0, -2.0), 2.2, COL_GOLD)

	# Draw Player (Crimson) & Tania (Teal) Pawns!
	var p_cols := [COL_CRIMSON, COL_TEAL]
	for pi in range(2):
		var gpos := _sq_to_grid(_pos[pi])
		var hop := 0.0
		if pi == _turn and (phase == Phase.MOVING or phase == Phase.SLIDE_OR_CLIMB):
			var u := clampf(_anim_t, 0.0, 1.0)
			gpos = _anim_from.lerp(_anim_to, u)
			hop = sin(PI * u) * cell * (0.45 if phase == Phase.MOVING else 0.25)
		var px := off + gpos * cell + Vector2(-cell * 0.14 if pi == 0 else cell * 0.14, 0.0)
		var r := cell * 0.30
		c.draw_circle(px + Vector2(2.0, 3.0), r, Color(0.0, 0.0, 0.0, 0.30))
		var dp := px - Vector2(0.0, hop)
		c.draw_circle(dp, r, p_cols[pi].darkened(0.22))
		c.draw_circle(dp - Vector2(0.0, r * 0.14), r * 0.84, p_cols[pi])
		c.draw_arc(dp, r, 0.0, TAU, 20, COL_CREAM, 2.0)
		c.draw_circle(dp - Vector2(r * 0.2, r * 0.35), r * 0.22, Color(1.0, 1.0, 1.0, 0.80))


func _on_draw_dice() -> void:
	if not is_instance_valid(_dice_canvas):
		return
	var c := _dice_canvas
	var s := minf(c.size.x, c.size.y)
	var ctr := c.size * 0.5
	var shake := Vector2(sin(_pulse_t * 40.0), cos(_pulse_t * 36.0)) * 3.5 if phase == Phase.ROLLING else Vector2.ZERO
	var d_sz := s * 0.78
	var rect := Rect2(ctr - Vector2(d_sz, d_sz) * 0.5 + shake, Vector2(d_sz, d_sz))
	c.draw_rect(Rect2(rect.position + Vector2(3, 4), rect.size), Color(0.0, 0.0, 0.0, 0.35), true)
	c.draw_rect(rect, Color(0.98, 0.96, 0.90), true)
	c.draw_rect(rect, COL_CRIMSON if _turn == 0 else COL_TEAL, false, 3.0)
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
	var pip_col := COL_CRIMSON if (_dice == 6 or _dice == 1) else Color(0.12, 0.14, 0.18)
	for op in pip_map.get(_dice, [Vector2.ZERO]):
		c.draw_circle(c0 + op, pip_r, pip_col)

#endregion

#region UI Construction & Helpers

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

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)

	var hdr := PanelContainer.new()
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_stylebox_override("panel", _box_style(Color(0.10, 0.16, 0.19, 0.96), COL_GOLD, 14, 14, 7))
	top.add_child(hdr)

	var hv := VBoxContainer.new()
	hdr.add_child(hv)
	hv.add_child(_lbl("ছাদের সাপ-লুডু • বনাম গানের তানিয়া", 16, COL_GOLD))
	_score_lbl = _lbl("", 12, COL_CREAM)
	hv.add_child(_score_lbl)

	var restart := _btn("নতুন খেলা", COL_TEAL, COL_CREAM, 13, 38)
	restart.pressed.connect(_reset_match)
	top.add_child(restart)

	var exit_b := _btn("ছাদে ফিরুন", COL_CRIMSON, COL_CREAM, 13, 38)
	exit_b.pressed.connect(close_game)
	top.add_child(exit_b)

	_status_lbl = _lbl("", 14, COL_GOLD)
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_status_lbl)

	var wrap := CenterContainer.new()
	v.add_child(wrap)
	_board_canvas = Control.new()
	_board_canvas.custom_minimum_size = Vector2(440, 440)
	_board_canvas.draw.connect(_on_draw_board)
	wrap.add_child(_board_canvas)

	var dice_row := HBoxContainer.new()
	dice_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dice_row.add_theme_constant_override("separation", 14)
	v.add_child(dice_row)

	_dice_canvas = Control.new()
	_dice_canvas.custom_minimum_size = Vector2(54, 54)
	_dice_canvas.draw.connect(_on_draw_dice)
	dice_row.add_child(_dice_canvas)

	_roll_btn = _btn("ছক্কা ঘোরান!", COL_GOLD, COL_INK, 17, 48)
	_roll_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roll_btn.pressed.connect(func() -> void:
		if phase == Phase.WAIT_ROLL and _turn == 0:
			_start_roll()
	)
	dice_row.add_child(_roll_btn)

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


func _refresh_scores() -> void:
	if is_instance_valid(_score_lbl):
		_score_lbl.text = "আপনি (লাল): ঘর %d/১০০  |  গানের তানিয়া (সবুজ): ঘর %d/১০০" % [_pos[0], _pos[1]]


func _update_roll_btn() -> void:
	if not is_instance_valid(_roll_btn):
		return
	var can_roll := (phase == Phase.WAIT_ROLL and _turn == 0)
	_roll_btn.disabled = not can_roll
	if phase == Phase.ROLLING:
		_roll_btn.text = "ছক্কা ঘুরছে... [ %d ]" % _dice
	elif can_roll:
		_roll_btn.text = "ছক্কা ঘোরান!"
	else:
		_roll_btn.text = "গানের তানিয়ার চাল..." if _turn == 1 else "গুটি এগোচ্ছে..."


func _on_viewport_resized() -> void:
	if not is_instance_valid(_board_canvas):
		return
	var vp := get_viewport().get_visible_rect().size
	var side := clampf(minf(vp.x - 36.0, vp.y - 195.0), 270.0, 480.0)
	_board_canvas.custom_minimum_size = Vector2(side, side)


func _trigger_exit_tease() -> void:
	var audio := _find_audio()
	if audio and audio.has_method("play_exit_tease"):
		audio.play_exit_tease("female", "গানের তানিয়া")


func _find_audio() -> Node:
	var scene := get_tree().current_scene
	return scene.get_node_or_null("MohollaAudio") if is_instance_valid(scene) else null


func _set_player_blocked(blocked: bool) -> void:
	var ps := get_tree().get_nodes_in_group("player")
	if ps.size() > 0 and ps[0] is ParaPlayer:
		(ps[0] as ParaPlayer).ui_blocks_movement = blocked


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
