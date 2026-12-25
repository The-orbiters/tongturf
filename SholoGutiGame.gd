class_name SholoGutiGame
extends CanvasLayer
## Playable Traditional Bangladeshi Rooftop "ষোল গুটি" (Sholo Guti / Bead 16)
## Strategy Board Game on the South-Right Party Roof vs "শান্ত কবির"!
##
## Authentic 37-point Bengali Sholo Guti board:
## - Central 5x5 grid with Alquerque diagonals + top & bottom 6-point triangular wings.
## - 16 Crimson-Gold Player Beads vs 16 Emerald-Teal Opponent Beads (center point starts empty).
## - Move along any connected line to an adjacent empty point, or leap over an opponent bead
##   in a straight line to capture it! Supports smooth bead hops, smart AI & varied exit teases!

signal game_closed

const COL_BG := Color(0.05, 0.08, 0.11, 0.90)
const COL_GOLD := Color(0.95, 0.74, 0.22, 1.0)
const COL_TEAL := Color(0.08, 0.52, 0.46, 1.0)
const COL_CRIMSON := Color(0.80, 0.16, 0.24, 1.0)
const COL_CREAM := Color(0.98, 0.95, 0.86, 1.0)
const COL_INK := Color(0.07, 0.08, 0.09, 1.0)

var is_open: bool = false
var _nodes: Array[Vector2] = [] # Normalized coordinates in [0.0..1.0] for all 37 intersections
var _edges: Array = []          # Pairs [a, b] for drawing lines
var _adj: Array = []            # Adjacency list: _adj[u] -> Array[int]
var _jumps: Array = []          # Valid straight jump triples: _jumps[u] -> Array[{mid, to}]

# Board state: 0 = empty, 1 = player (bottom), 2 = AI (top)
var _occ: Array[int] = []
var _player_turn: bool = true
var _game_over: bool = false
var _selected: int = -1
var _valid_moves: Array[Dictionary] = [] # { "to": int, "cap": int (-1 if step) }
var _ai_timer: float = 0.0
var _pulse_t: float = 0.0
var _rng := RandomNumberGenerator.new()

# Smooth hop animation
var _anim_active: bool = false
var _anim_from: Vector2 = Vector2.ZERO
var _anim_to: Vector2 = Vector2.ZERO
var _anim_side: int = 1
var _anim_dest_idx: int = -1
var _anim_t: float = 0.0

# UI Controls
var _root_bg: ColorRect
var _canvas: Control
var _score_lbl: Label
var _status_lbl: Label
var _result_banner: PanelContainer
var _result_lbl: Label


func _ready() -> void:
	layer = 36
	_rng.randomize()
	_build_board_graph()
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
	var quit_early := (not _game_over)
	is_open = false
	visible = false
	_set_player_blocked(false)
	if quit_early:
		var audio := _find_audio()
		if audio and audio.has_method("play_exit_tease"):
			audio.play_exit_tease("male", "শান্ত কবির")
	game_closed.emit()


func _process(delta: float) -> void:
	if not is_open:
		return
	_pulse_t += delta

	if _anim_active:
		_anim_t += delta / 0.24
		if _anim_t >= 1.0:
			_anim_active = false
		_canvas.queue_redraw()
		return

	if not _game_over and not _player_turn:
		_ai_timer -= delta
		if _ai_timer <= 0.0:
			_execute_ai_turn()

	if is_instance_valid(_canvas):
		_canvas.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		close_game()
		get_viewport().set_input_as_handled()


#region Authentic 37-Point Sholo Guti Graph Builder

func _build_board_graph() -> void:
	_nodes.clear()
	_edges.clear()
	_adj.clear()
	_jumps.clear()

	# Coordinate grid: X in [0..4] (center 2), Y in [0..8]
	# Top wing:    row 0 (x=0,2,4), row 1 (x=1,2,3) -> 6 points
	# Center 5x5:  rows 2..6 (x=0,1,2,3,4)         -> 25 points
	# Bottom wing: row 7 (x=1,2,3), row 8 (x=0,2,4) -> 6 points
	var grid_to_idx: Dictionary = {}
	var raw_pts: Array[Vector2i] = []

	for gx in [0, 2, 4]:
		raw_pts.append(Vector2i(gx, 0))
	for gx in [1, 2, 3]:
		raw_pts.append(Vector2i(gx, 1))
	for gy in range(2, 7):
		for gx in range(5):
			raw_pts.append(Vector2i(gx, gy))
	for gx in [1, 2, 3]:
		raw_pts.append(Vector2i(gx, 7))
	for gx in [0, 2, 4]:
		raw_pts.append(Vector2i(gx, 8))

	for i in range(raw_pts.size()):
		var pt := raw_pts[i]
		grid_to_idx[pt] = i
		var nx := 0.14 + float(pt.x) * (0.72 / 4.0)
		var ny := 0.07 + float(pt.y) * (0.86 / 8.0)
		_nodes.append(Vector2(nx, ny))
		_adj.append([])
		_jumps.append([])

	# 1. Central 5x5 horizontal, vertical, and Alquerque diagonal edges
	for gy in range(2, 7):
		for gx in range(5):
			var u: int = grid_to_idx[Vector2i(gx, gy)]
			if gx < 4:
				_add_edge(u, grid_to_idx[Vector2i(gx + 1, gy)])
			if gy < 6:
				_add_edge(u, grid_to_idx[Vector2i(gx, gy + 1)])
			if (gx + gy) % 2 == 0:
				if gx < 4 and gy < 6:
					_add_edge(u, grid_to_idx[Vector2i(gx + 1, gy + 1)])
				if gx > 0 and gy < 6:
					_add_edge(u, grid_to_idx[Vector2i(gx - 1, gy + 1)])

	# 2. Top triangular wing lines
	_add_edge(grid_to_idx[Vector2i(0, 0)], grid_to_idx[Vector2i(2, 0)])
	_add_edge(grid_to_idx[Vector2i(2, 0)], grid_to_idx[Vector2i(4, 0)])
	_add_edge(grid_to_idx[Vector2i(1, 1)], grid_to_idx[Vector2i(2, 1)])
	_add_edge(grid_to_idx[Vector2i(2, 1)], grid_to_idx[Vector2i(3, 1)])
	_add_edge(grid_to_idx[Vector2i(0, 0)], grid_to_idx[Vector2i(1, 1)])
	_add_edge(grid_to_idx[Vector2i(1, 1)], grid_to_idx[Vector2i(2, 2)])
	_add_edge(grid_to_idx[Vector2i(4, 0)], grid_to_idx[Vector2i(3, 1)])
	_add_edge(grid_to_idx[Vector2i(3, 1)], grid_to_idx[Vector2i(2, 2)])
	_add_edge(grid_to_idx[Vector2i(2, 0)], grid_to_idx[Vector2i(2, 1)])
	_add_edge(grid_to_idx[Vector2i(2, 1)], grid_to_idx[Vector2i(2, 2)])

	# 3. Bottom triangular wing lines
	_add_edge(grid_to_idx[Vector2i(0, 8)], grid_to_idx[Vector2i(2, 8)])
	_add_edge(grid_to_idx[Vector2i(2, 8)], grid_to_idx[Vector2i(4, 8)])
	_add_edge(grid_to_idx[Vector2i(1, 7)], grid_to_idx[Vector2i(2, 7)])
	_add_edge(grid_to_idx[Vector2i(2, 7)], grid_to_idx[Vector2i(3, 7)])
	_add_edge(grid_to_idx[Vector2i(0, 8)], grid_to_idx[Vector2i(1, 7)])
	_add_edge(grid_to_idx[Vector2i(1, 7)], grid_to_idx[Vector2i(2, 6)])
	_add_edge(grid_to_idx[Vector2i(4, 8)], grid_to_idx[Vector2i(3, 7)])
	_add_edge(grid_to_idx[Vector2i(3, 7)], grid_to_idx[Vector2i(2, 6)])
	_add_edge(grid_to_idx[Vector2i(2, 8)], grid_to_idx[Vector2i(2, 7)])
	_add_edge(grid_to_idx[Vector2i(2, 7)], grid_to_idx[Vector2i(2, 6)])

	# Precompute all valid collinear straight-line jump triples (u -> mid -> v)!
	for u in range(_nodes.size()):
		var pu := _nodes[u]
		for mid in _adj[u]:
			var pm := _nodes[int(mid)]
			var d1 := (pm - pu).normalized()
			for v in _adj[int(mid)]:
				if int(v) == u:
					continue
				var pv := _nodes[int(v)]
				var d2 := (pv - pm).normalized()
				if d1.dot(d2) > 0.96:
					_jumps[u].append({ "mid": int(mid), "to": int(v) })


func _add_edge(a: int, b: int) -> void:
	if not (_adj[a] as Array).has(b):
		(_adj[a] as Array).append(b)
		(_adj[b] as Array).append(a)
		_edges.append([a, b])

#endregion

#region Game Logic & AI

func _reset_match() -> void:
	_occ.clear()
	_occ.resize(_nodes.size())
	# Top 16 points (indices 0..15) = AI (2), middle row (16..20): center 18 is empty, 16..17 AI? No:
	# Exact classic layout: 37 points -> 16 AI on indices 0..15, 5 middle points (16..20): empty! Wait: 37 - 32 = 5!
	# Authentic 16 vs 16 setup fills rows 0..3 (top 16 = 6+5+5) for AI, center row 4 (5 pts) empty, rows 5..8 (bottom 16 = 5+5+6) for Player!
	for i in range(_nodes.size()):
		if i < 16:
			_occ[i] = 2 # Opponent (Top 16 beads!)
		elif i >= 21:
			_occ[i] = 1 # Player (Bottom 16 beads!)
		else:
			_occ[i] = 0 # Center 5 points start open for tactical combat!

	_player_turn = true
	_game_over = false
	_selected = -1
	_valid_moves.clear()
	_anim_active = false
	if is_instance_valid(_result_banner):
		_result_banner.visible = false
	_refresh_scores()
	_status_lbl.text = "আপনার চাল (লাল গুটি)! যেকোনো গুটি ট্যাপ করে এগিয়ে যান বা লাফিয়ে কাটুন।"


func _get_moves_for(idx: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var side := _occ[idx]
	if side == 0:
		return out
	var enemy := 2 if side == 1 else 1
	# Step moves to adjacent empty points
	for nb in _adj[idx]:
		if _occ[int(nb)] == 0:
			out.append({ "to": int(nb), "cap": -1 })
	# Capture jumps over enemy beads
	for j in _jumps[idx]:
		var mid: int = j["mid"]
		var to: int = j["to"]
		if _occ[mid] == enemy and _occ[to] == 0:
			out.append({ "to": to, "cap": mid })
	return out


func _perform_move(from_idx: int, move: Dictionary) -> void:
	var side := _occ[from_idx]
	var to_idx: int = move["to"]
	var cap_idx: int = move["cap"]

	_occ[from_idx] = 0
	_occ[to_idx] = side
	var captured := (cap_idx != -1)
	if captured:
		_occ[cap_idx] = 0

	# Trigger smooth bead hop animation!
	_anim_from = _nodes[from_idx]
	_anim_to = _nodes[to_idx]
	_anim_side = side
	_anim_dest_idx = to_idx
	_anim_t = 0.0
	_anim_active = true

	_selected = -1
	_valid_moves.clear()
	_refresh_scores()

	var audio := _find_audio()
	if captured and audio and audio.has_method("play_carrom_pocket"):
		audio.play_carrom_pocket()
	elif audio and audio.has_method("play_carrom_hit"):
		audio.play_carrom_hit(0.65)

	var p_left := _count_beads(1)
	var ai_left := _count_beads(2)
	if ai_left <= 0:
		_finish_match(true)
		return
	elif p_left <= 0:
		_finish_match(false)
		return

	# Check chain multi-capture bonus for player!
	if captured and side == 1:
		var chain_caps: Array[Dictionary] = []
		for m in _get_moves_for(to_idx):
			if int(m["cap"]) != -1:
				chain_caps.append(m)
		if not chain_caps.is_empty():
			_selected = to_idx
			_valid_moves = chain_caps
			_status_lbl.text = "দারুণ কাট! পরপর আরেকটি গুটি কাটার সুযোগ — ট্যাপ করুন!"
			return

	_player_turn = not _player_turn
	if _player_turn:
		_status_lbl.text = "আপনার চাল (লাল গুটি)! গুটি বেছে নিন।"
	else:
		_status_lbl.text = "শান্ত কবির চাল ভাবছেন..."
		_ai_timer = 0.55


func _execute_ai_turn() -> void:
	var best_score := -9999.0
	var best_from := -1
	var best_move: Dictionary = {}

	for i in range(_nodes.size()):
		if _occ[i] != 2:
			continue
		for m in _get_moves_for(i):
			var sc := _rng.randf_range(0.0, 4.0)
			if int(m["cap"]) != -1:
				sc += 120.0 # Huge priority for capturing!
			# Advance steadily toward bottom
			sc += (_nodes[int(m["to"])].y - _nodes[i].y) * 28.0
			# Prefer central control
			sc += (0.5 - absf(_nodes[int(m["to"])].x - 0.5)) * 12.0
			if sc > best_score:
				best_score = sc
				best_from = i
				best_move = m

	if best_from == -1:
		_finish_match(true)
	else:
		_perform_move(best_from, best_move)


func _finish_match(player_won: bool) -> void:
	_game_over = true
	var gs := get_node_or_null("/root/GameState")
	if player_won:
		_result_lbl.text = "অভিনন্দন! আপনি ষোল গুটিতে শান্ত কবিরকে হারিয়েছেন!\n(+৳৬৫ পুরস্কার!)"
		if gs and gs.has_method("add_taka"):
			gs.add_taka(65, "ছাদের ষোল গুটিতে জয়ী!")
	else:
		_result_lbl.text = "শান্ত কবির এই দান জিতেছেন!\n(+৳১৫ আড্ডা বোনাস)"
		if gs and gs.has_method("add_taka"):
			gs.add_taka(15, "ছাদে ষোল গুটি আড্ডা")
	_result_banner.visible = true


func _count_beads(side: int) -> int:
	var n := 0
	for v in _occ:
		if v == side:
			n += 1
	return n

#endregion

#region Handcrafted Wood Board Drawing & Click Picking

func _on_canvas_input(event: InputEvent) -> void:
	if _game_over or not _player_turn or _anim_active:
		return
	var clicked := false
	var pos := Vector2.ZERO
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked = true
		pos = event.position
	elif event is InputEventScreenTouch and event.pressed:
		clicked = true
		pos = event.position
	if not clicked:
		return

	var w := _canvas.size.x
	var h := _canvas.size.y
	var best_idx := -1
	var best_d := minf(w, h) * 0.085
	for i in range(_nodes.size()):
		var p := Vector2(_nodes[i].x * w, _nodes[i].y * h)
		var d := p.distance_to(pos)
		if d < best_d:
			best_d = d
			best_idx = i
	if best_idx == -1:
		return

	if _selected != -1:
		for m in _valid_moves:
			if int(m["to"]) == best_idx:
				_perform_move(_selected, m)
				return

	if _occ[best_idx] == 1:
		_selected = best_idx
		_valid_moves = _get_moves_for(best_idx)
		var audio := _find_audio()
		if audio and audio.has_method("play_ui_pop"):
			audio.play_ui_pop()
	else:
		_selected = -1
		_valid_moves.clear()
	_canvas.queue_redraw()


func _on_draw_board() -> void:
	var c := _canvas
	var w := c.size.x
	var h := c.size.y
	if w < 20.0 or h < 20.0:
		return

	# Walnut Outer Frame & Warm Honey-Maple Carved Playing Board!
	c.draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)), Color(0.32, 0.20, 0.12), true)
	c.draw_rect(Rect2(Vector2(10, 10), Vector2(w - 20, h - 20)), Color(0.92, 0.83, 0.68), true)
	c.draw_rect(Rect2(Vector2(10, 10), Vector2(w - 20, h - 20)), Color(0.24, 0.14, 0.08), false, 3.0)

	# Engraved Dark Walnut Board Lines
	var line_col := Color(0.26, 0.16, 0.09, 0.88)
	for e in _edges:
		var p1 := Vector2(_nodes[int(e[0])].x * w, _nodes[int(e[0])].y * h)
		var p2 := Vector2(_nodes[int(e[1])].x * w, _nodes[int(e[1])].y * h)
		c.draw_line(p1, p2, line_col, 2.4)

	# Subtle Intersection Wells
	for i in range(_nodes.size()):
		var pt := Vector2(_nodes[i].x * w, _nodes[i].y * h)
		c.draw_circle(pt, 5.5, Color(0.38, 0.24, 0.14, 0.65))

	# Highlight Legal Moves & Captures!
	var bead_r := minf(w, h) * 0.036
	for m in _valid_moves:
		var to_pt := Vector2(_nodes[int(m["to"])].x * w, _nodes[int(m["to"])].y * h)
		var is_cap := int(m["cap"]) != -1
		if is_cap:
			c.draw_circle(to_pt, bead_r * 0.72, Color(0.92, 0.20, 0.24, 0.55))
			c.draw_arc(to_pt, bead_r * 1.15, 0.0, TAU, 24, COL_CRIMSON, 3.2)
		else:
			c.draw_circle(to_pt, bead_r * 0.55, Color(0.14, 0.80, 0.44, 0.75))

	# Draw All Beads with 3D Glossy Shading!
	for i in range(_nodes.size()):
		var side := _occ[i]
		if side == 0:
			continue
		if _anim_active and i == _anim_dest_idx:
			continue
		var pt := Vector2(_nodes[i].x * w, _nodes[i].y * h)
		if i == _selected:
			var pulse := 1.18 + 0.18 * sin(_pulse_t * 8.0)
			c.draw_arc(pt, bead_r * pulse, 0.0, TAU, 24, COL_GOLD, 3.4)
		_draw_bead(c, pt, bead_r, side)

	# Draw Hopping Animated Bead!
	if _anim_active:
		var u := clampf(_anim_t, 0.0, 1.0)
		var np := _anim_from.lerp(_anim_to, u)
		var pt := Vector2(np.x * w, np.y * h - sin(PI * u) * 22.0)
		_draw_bead(c, pt, bead_r * 1.06, _anim_side)


func _draw_bead(c: Control, pt: Vector2, r: float, side: int) -> void:
	var col := COL_CRIMSON if side == 1 else COL_TEAL
	c.draw_circle(pt + Vector2(2.0, 3.0), r, Color(0.0, 0.0, 0.0, 0.30))
	c.draw_circle(pt, r, col.darkened(0.24))
	c.draw_circle(pt - Vector2(0.8, 1.0), r * 0.88, col)
	c.draw_arc(pt, r, 0.0, TAU, 22, COL_GOLD if side == 1 else COL_CREAM, 2.0)
	c.draw_circle(pt - Vector2(r * 0.25, r * 0.28), r * 0.22, Color(1.0, 1.0, 1.0, 0.72))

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
	hv.add_child(_lbl("ছাদের ষোল গুটি • বনাম শান্ত কবির", 16, COL_GOLD))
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
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(400, 480)
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_on_draw_board)
	_canvas.gui_input.connect(_on_canvas_input)
	wrap.add_child(_canvas)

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
		_score_lbl.text = "আপনার গুটি (লাল): %dটি  |  শান্ত কবির (সবুজ): %dটি" % [_count_beads(1), _count_beads(2)]


func _on_viewport_resized() -> void:
	if not is_instance_valid(_canvas):
		return
	var vp := get_viewport().get_visible_rect().size
	var h := clampf(vp.y - 160.0, 320.0, 520.0)
	var w := minf(vp.x - 36.0, h * 0.80)
	_canvas.custom_minimum_size = Vector2(w, h)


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
	return b

#endregion
