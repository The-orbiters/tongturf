class_name ChessMiniGame2D
extends CanvasLayer
## Full 3D Tabletop Staunton Chess Game on the East Party Rooftop
## vs "দাবা মাস্টার আরিফ (Daba Master Arif)" for "Tong & Turf"
## (Godot 4.3+, Compatibility renderer — Desktop Mouse & Mobile Touch friendly).
##
## Features:
## - Permanent 3D inlaid Walnut & Cream-Marble 8x8 Chessboard mounted on the
##   East Rooftop Chess Table (3.15, 6.94, -3.55) with all 32 Blender-sculpted
##   3D Staunton pieces (models/staunton_chess_pieces.glb).
## - Smooth 3D FollowCamera swoop over the tabletop (3 camera presets: 3D Angle,
##   Top-Down, Side Drama).
## - Direct 3D raycast picking: click/tap any 3D piece or square directly!
## - Selected piece floats gently with a golden 3D pedestal halo, emerald 3D legal
##   move orbs, crimson 3D capture rings, parabolic 3D piece-hop animations,
##   captured 3D piece side trays, check alerts, auto-Queen 3D promotion, and
##   smarter tactical AI!

signal game_closed

const BOARD_CENTER := Vector3(3.15, 6.95, -3.55)
const SQ_SIZE := 0.096 # 8 * 0.096 = 0.768m playing area inside a 0.90m inlaid frame
const PIECE_SCALE := 1.25 # Crisp grand tournament visibility on the 3D rooftop table
const CHESS_GLB_PATH := "res://models/staunton_chess_pieces.glb"

const PIECE_VALUES: Dictionary = {
	"P": 10, "N": 32, "B": 34, "R": 52, "Q": 95, "K": 900,
}

const COL_GOLD := Color(0.95, 0.74, 0.22, 1.0)
const COL_TEAL := Color(0.08, 0.46, 0.42, 1.0)
const COL_CRIMSON := Color(0.76, 0.16, 0.24, 1.0)
const COL_CREAM := Color(0.98, 0.95, 0.86, 1.0)
const COL_INK := Color(0.07, 0.08, 0.09, 1.0)

var is_open: bool = false
var _board: Array = [] # 8x8 logical codes: "", "wP".."bK" (row 0 = North/Black, row 7 = South/White)
var _piece_nodes: Array = [] # 8x8 Node3D references to live 3D pieces on board
var _white_turn: bool = true
var _game_over: bool = false
var _selected: Vector2i = Vector2i(-1, -1)
var _legal_moves: Array[Vector2i] = []
var _last_from: Vector2i = Vector2i(-1, -1)
var _last_to: Vector2i = Vector2i(-1, -1)
var _ai_timer: float = 0.0
var _cam_mode: int = 0 # 0 = 3D Angled, 1 = Overhead Top-Down, 2 = Dramatic Side
var _hover_time: float = 0.0
var _rng := RandomNumberGenerator.new()

# Smooth 3D piece-hop animation state
var _anim_active: bool = false
var _anim_node: Node3D
var _anim_from: Vector3
var _anim_to: Vector3
var _anim_elapsed: float = 0.0
const ANIM_DUR := 0.32

# 3D Scene Objects (parented to the active 3D world so they sit permanently on the rooftop table!)
var _board_3d_root: Node3D
var _pieces_3d_root: Node3D
var _highlights_root: Node3D
var _table_light: OmniLight3D
var _piece_meshes: Dictionary = {} # "P","R","N","B","Q","K" -> Mesh
var _mat_white_piece: StandardMaterial3D
var _mat_black_piece: StandardMaterial3D
var _mat_gold_ring: StandardMaterial3D
var _mat_emerald_orb: StandardMaterial3D
var _mat_crimson_ring: StandardMaterial3D
var _mat_last_move: StandardMaterial3D
var _captured_white_count: int = 0
var _captured_black_count: int = 0

# Compact 3D Tabletop HUD (keeps the center 3D chess table completely unobstructed!)
var _title_lbl: Label
var _status_lbl: Label
var _cam_btn: Button
var _restart_btn: Button
var _exit_btn: Button
var _result_banner: PanelContainer
var _result_lbl: Label


func _ready() -> void:
	layer = 37
	_rng.randomize()
	_init_3d_materials()
	_load_staunton_meshes()
	_build_hud()
	visible = false
	call_deferred("_ensure_3d_board_in_world")


func open_game() -> void:
	_ensure_3d_board_in_world()
	is_open = true
	visible = true
	_cam_mode = 0

	# Move player cleanly to White's seat on the East Party Roof facing North (-Z)
	var player := _find_player()
	if is_instance_valid(player):
		player.teleport_to(Vector3(BOARD_CENTER.x, 6.20, BOARD_CENTER.z + 0.92))
		player.rotation.y = PI
		player.ui_blocks_movement = true

	if is_instance_valid(_table_light):
		_table_light.light_energy = 2.2

	_reset_match()
	_apply_3d_camera()


func close_game() -> void:
	var quit_early := (not _game_over)
	is_open = false
	visible = false
	_clear_highlights()
	if is_instance_valid(_table_light):
		_table_light.light_energy = 1.0

	var player := _find_player()
	if is_instance_valid(player):
		player.ui_blocks_movement = false
	var cam := _find_follow_camera()
	if is_instance_valid(cam):
		cam.clear_custom_camera_pose()
	if quit_early:
		var audio := _find_audio()
		if audio and audio.has_method("play_exit_tease"):
			audio.play_exit_tease("male", "দাবা মাস্টার আরিফ")
	game_closed.emit()


func _process(delta: float) -> void:
	_hover_time += delta
	if not is_open:
		return

	# Animate flying 3D piece parabolic hop!
	if _anim_active:
		_anim_elapsed += delta
		var u := clampf(_anim_elapsed / ANIM_DUR, 0.0, 1.0)
		var smooth_u := u * u * (3.0 - 2.0 * u)
		if is_instance_valid(_anim_node):
			var p := _anim_from.lerp(_anim_to, smooth_u)
			p.y += sin(PI * u) * 0.13
			_anim_node.position = p
		if u >= 1.0:
			if is_instance_valid(_anim_node):
				_anim_node.position = _anim_to
			_anim_active = false
		return

	# Gently hover the currently selected 3D piece!
	if _selected.x != -1:
		var sel_node: Node3D = _piece_nodes[_selected.x][_selected.y]
		if is_instance_valid(sel_node):
			sel_node.position.y = 0.042 + sin(_hover_time * 6.0) * 0.009

	if not _game_over and not _white_turn:
		_ai_timer -= delta
		if _ai_timer <= 0.0:
			_execute_ai_move()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			close_game()
			get_viewport().set_input_as_handled()
			return
		elif event.physical_keycode == KEY_C:
			_cycle_camera()
			get_viewport().set_input_as_handled()
			return

	if _game_over or not _white_turn or _anim_active:
		return

	var clicked := false
	var screen_pos := Vector2.ZERO
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked = true
		screen_pos = event.position
	elif event is InputEventScreenTouch and event.pressed:
		clicked = true
		screen_pos = event.position

	if not clicked:
		return

	var rc := _raycast_board_square(screen_pos)
	if rc.x == -1:
		return

	get_viewport().set_input_as_handled()
	_handle_square_click(rc)


#region 3D Board, Staunton Pieces & Raycast Picking

func _init_3d_materials() -> void:
	_mat_white_piece = StandardMaterial3D.new()
	_mat_white_piece.albedo_color = Color(0.98, 0.96, 0.91)
	_mat_white_piece.roughness = 0.22
	_mat_white_piece.metallic = 0.05

	_mat_black_piece = StandardMaterial3D.new()
	_mat_black_piece.albedo_color = Color(0.08, 0.08, 0.10)
	_mat_black_piece.roughness = 0.22
	_mat_black_piece.metallic = 0.18

	_mat_gold_ring = _emissive_3d(Color(1.0, 0.84, 0.22, 0.90), 2.2)
	_mat_emerald_orb = _emissive_3d(Color(0.16, 0.92, 0.50, 0.85), 2.0)
	_mat_crimson_ring = _emissive_3d(Color(0.98, 0.22, 0.24, 0.92), 2.4)
	_mat_last_move = _emissive_3d(Color(0.95, 0.78, 0.22, 0.42), 1.1)


func _load_staunton_meshes() -> void:
	if not ResourceLoader.exists(CHESS_GLB_PATH):
		return
	var packed := load(CHESS_GLB_PATH) as PackedScene
	if packed == null:
		return
	var tmp := packed.instantiate()
	_extract_piece_meshes(tmp)
	tmp.queue_free()


func _extract_piece_meshes(node: Node) -> void:
	if node is MeshInstance3D and node.name.begins_with("Piece_"):
		var parts := node.name.split("_")
		if parts.size() >= 2:
			_piece_meshes[parts[1]] = (node as MeshInstance3D).mesh
	for c in node.get_children():
		_extract_piece_meshes(c)


func _ensure_3d_board_in_world() -> void:
	if is_instance_valid(_board_3d_root):
		return
	var scene := get_tree().current_scene
	if not is_instance_valid(scene):
		return

	_board_3d_root = Node3D.new()
	_board_3d_root.name = "RooftopChess3DBoard"
	_board_3d_root.position = BOARD_CENTER
	scene.add_child(_board_3d_root)

	# Authentic Natural Walnut Outer Frame + Honey Maple Inner Accent Border + 64 Maple & Walnut Woodgrain Squares!
	var walnut_mat := ParaPBRMaterials.get_chess_walnut_wood()
	var maple_mat := ParaPBRMaterials.get_chess_maple_wood()

	_add_3d_box(_board_3d_root, "BoardFrameWalnut", Vector3(0.96, 0.042, 0.96), Vector3(0.0, -0.023, 0.0), walnut_mat)
	_add_3d_box(_board_3d_root, "InnerMapleTrim", Vector3(0.835, 0.045, 0.835), Vector3(0.0, -0.022, 0.0), maple_mat)

	var sq_mesh := BoxMesh.new()
	sq_mesh.size = Vector3(SQ_SIZE * 0.992, 0.012, SQ_SIZE * 0.992)
	for r in range(8):
		for c in range(8):
			var mi := MeshInstance3D.new()
			mi.mesh = sq_mesh
			mi.material_override = maple_mat if ((r + c) % 2 == 0) else walnut_mat
			mi.position = _rc_to_local(r, c) + Vector3(0.0, -0.005, 0.0)
			_board_3d_root.add_child(mi)

	# Subtle warm tabletop accent OmniLight3D so the 3D pieces gleam at evening & night!
	_table_light = OmniLight3D.new()
	_table_light.name = "ChessTableLamp"
	_table_light.position = Vector3(0.0, 0.95, 0.10)
	_table_light.light_color = Color(1.0, 0.90, 0.70)
	_table_light.light_energy = 1.0
	_table_light.omni_range = 3.6
	_table_light.shadow_enabled = false
	_board_3d_root.add_child(_table_light)

	_highlights_root = Node3D.new()
	_highlights_root.name = "Highlights3D"
	_board_3d_root.add_child(_highlights_root)

	_pieces_3d_root = Node3D.new()
	_pieces_3d_root.name = "Pieces3D"
	_board_3d_root.add_child(_pieces_3d_root)

	# Populate the 32 3D Staunton pieces immediately so the rooftop chess table looks alive even before starting!
	_reset_match()


func _rc_to_local(r: int, c: int) -> Vector3:
	return Vector3((float(c) - 3.5) * SQ_SIZE, 0.0, (float(r) - 3.5) * SQ_SIZE)


func _raycast_board_square(screen_pos: Vector2) -> Vector2i:
	var cam := get_viewport().get_camera_3d()
	if not is_instance_valid(cam):
		return Vector2i(-1, -1)
	var origin := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.001:
		return Vector2i(-1, -1)
	var t_hit := (BOARD_CENTER.y + 0.02 - origin.y) / dir.y
	if t_hit <= 0.0:
		return Vector2i(-1, -1)
	var hit := origin + dir * t_hit
	var local := hit - BOARD_CENTER
	var c := int(floor(local.x / SQ_SIZE + 4.0))
	var r := int(floor(local.z / SQ_SIZE + 4.0))
	if r >= 0 and r < 8 and c >= 0 and c < 8:
		return Vector2i(r, c)
	return Vector2i(-1, -1)


func _spawn_3d_piece(code: String, r: int, c: int) -> Node3D:
	var side := code[0]
	var kind := code[1]
	var piece := Node3D.new()
	piece.name = "Chess_%s_%d_%d" % [code, r, c]
	piece.position = _rc_to_local(r, c)
	# White faces North (-Z = 180 deg), Black faces South (+Z = 0 deg) so Knights face each other!
	piece.rotation_degrees.y = 180.0 if side == "w" else 0.0

	var p_mat := _mat_white_piece if side == "w" else _mat_black_piece
	if _piece_meshes.has(kind):
		var mi := MeshInstance3D.new()
		mi.mesh = _piece_meshes[kind]
		mi.scale = Vector3.ONE * PIECE_SCALE
		mi.set_surface_override_material(0, p_mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		piece.add_child(mi)
	else:
		# Graceful sculptural fallback if GLB wasn't imported yet
		var mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.018
		cyl.bottom_radius = 0.028
		cyl.height = 0.075 if kind == "P" else 0.105
		mi.mesh = cyl
		mi.material_override = p_mat
		mi.position.y = cyl.height * 0.5
		piece.add_child(mi)

	_pieces_3d_root.add_child(piece)
	return piece


func _rebuild_highlights() -> void:
	_clear_highlights()
	if not is_instance_valid(_highlights_root):
		return

	# Last move golden tiles
	for lm in [_last_from, _last_to]:
		if lm.x != -1:
			_add_3d_box(_highlights_root, "LastMove", Vector3(SQ_SIZE * 0.92, 0.005, SQ_SIZE * 0.92), _rc_to_local(lm.x, lm.y) + Vector3(0.0, 0.003, 0.0), _mat_last_move)

	# Selected piece golden pedestal ring
	if _selected.x != -1:
		_add_3d_ring(_highlights_root, _rc_to_local(_selected.x, _selected.y) + Vector3(0.0, 0.008, 0.0), SQ_SIZE * 0.42, _mat_gold_ring)

	# Legal moves (emerald orb for empty square, crimson capture ring for enemy!)
	for m in _legal_moves:
		var lp := _rc_to_local(m.x, m.y)
		if String(_board[m.x][m.y]).is_empty():
			var orb := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.019
			sp.height = 0.016
			orb.mesh = sp
			orb.material_override = _mat_emerald_orb
			orb.position = lp + Vector3(0.0, 0.012, 0.0)
			_highlights_root.add_child(orb)
		else:
			_add_3d_ring(_highlights_root, lp + Vector3(0.0, 0.010, 0.0), SQ_SIZE * 0.44, _mat_crimson_ring)

	# Highlight any King currently in Check with a crimson ring!
	for side in ["w", "b"]:
		var kp := _find_king(side)
		if kp.x != -1 and _is_square_attacked(kp.x, kp.y, "b" if side == "w" else "w"):
			_add_3d_ring(_highlights_root, _rc_to_local(kp.x, kp.y) + Vector3(0.0, 0.012, 0.0), SQ_SIZE * 0.46, _mat_crimson_ring)


func _clear_highlights() -> void:
	if not is_instance_valid(_highlights_root):
		return
	for c in _highlights_root.get_children():
		c.queue_free()


func _apply_3d_camera() -> void:
	var cam := _find_follow_camera()
	if not is_instance_valid(cam):
		return
	match _cam_mode:
		0: # Tournament 3D Angled View from White's side
			cam.set_custom_camera_pose(BOARD_CENTER + Vector3(0.0, 0.86, 0.92), BOARD_CENTER + Vector3(0.0, 0.02, -0.02), 46.0)
		1: # Crisp Overhead Top-Down 3D View
			cam.set_custom_camera_pose(BOARD_CENTER + Vector3(0.0, 1.24, 0.18), BOARD_CENTER, 44.0)
		_: # Dramatic Diagonal Side Rooftop View
			cam.set_custom_camera_pose(BOARD_CENTER + Vector3(0.76, 0.72, 0.68), BOARD_CENTER + Vector3(0.0, 0.03, 0.0), 46.0)


func _cycle_camera() -> void:
	_cam_mode = (_cam_mode + 1) % 3
	_apply_3d_camera()
	_refresh_texts()

#endregion

#region Chess Rules & Tactical AI

func _reset_match() -> void:
	_board = [
		["bR", "bN", "bB", "bQ", "bK", "bB", "bN", "bR"],
		["bP", "bP", "bP", "bP", "bP", "bP", "bP", "bP"],
		["", "", "", "", "", "", "", ""],
		["", "", "", "", "", "", "", ""],
		["", "", "", "", "", "", "", ""],
		["", "", "", "", "", "", "", ""],
		["wP", "wP", "wP", "wP", "wP", "wP", "wP", "wP"],
		["wR", "wN", "wB", "wQ", "wK", "wB", "wN", "wR"],
	]
	_white_turn = true
	_game_over = false
	_anim_active = false
	_selected = Vector2i(-1, -1)
	_legal_moves.clear()
	_last_from = Vector2i(-1, -1)
	_last_to = Vector2i(-1, -1)
	_captured_white_count = 0
	_captured_black_count = 0

	if is_instance_valid(_pieces_3d_root):
		for ch in _pieces_3d_root.get_children():
			ch.queue_free()

	_piece_nodes = []
	for r in range(8):
		var row_arr: Array = []
		for c in range(8):
			var code: String = _board[r][c]
			if not code.is_empty() and is_instance_valid(_pieces_3d_root):
				row_arr.append(_spawn_3d_piece(code, r, c))
			else:
				row_arr.append(null)
		_piece_nodes.append(row_arr)

	_clear_highlights()
	if is_instance_valid(_result_banner):
		_result_banner.visible = false
	_refresh_texts()
	if is_instance_valid(_status_lbl):
		_status_lbl.text = "আপনার চাল (সাদা)! বোর্ডে যেকোনো গুটি ক্লিক করুন।"


func _handle_square_click(rc: Vector2i) -> void:
	if _selected.x != -1 and _legal_moves.has(rc):
		_perform_move(_selected, rc)
		return

	# Lower previously hovering piece cleanly
	if _selected.x != -1:
		var prev_n: Node3D = _piece_nodes[_selected.x][_selected.y]
		if is_instance_valid(prev_n):
			prev_n.position.y = 0.0

	var p: String = _board[rc.x][rc.y]
	if not p.is_empty() and p[0] == "w":
		_selected = rc
		_legal_moves = _get_moves_for(rc.x, rc.y)
		var audio := _find_audio()
		if audio and audio.has_method("play_ui_pop"):
			audio.play_ui_pop()
	else:
		_selected = Vector2i(-1, -1)
		_legal_moves.clear()
	_rebuild_highlights()


func _perform_move(from_rc: Vector2i, to_rc: Vector2i) -> void:
	var piece_code: String = _board[from_rc.x][from_rc.y]
	var captured_code: String = _board[to_rc.x][to_rc.y]
	var mover_node: Node3D = _piece_nodes[from_rc.x][from_rc.y]
	var cap_node: Node3D = _piece_nodes[to_rc.x][to_rc.y]

	# Move captured 3D piece neatly onto the side table tray!
	if is_instance_valid(cap_node):
		var is_w_cap := captured_code.begins_with("w")
		var idx := _captured_white_count if is_w_cap else _captured_black_count
		if is_w_cap:
			_captured_white_count += 1
		else:
			_captured_black_count += 1
		var side_x := 0.515 if is_w_cap else -0.515
		var row_off := float(idx % 8) * 0.088 - 0.308
		var col_off := float(idx / 8) * 0.068 * (1.0 if is_w_cap else -1.0)
		cap_node.position = Vector3(side_x + col_off, 0.0, row_off)

	_board[from_rc.x][from_rc.y] = ""
	_piece_nodes[from_rc.x][from_rc.y] = null

	var promoted := false
	if piece_code == "wP" and to_rc.x == 0:
		piece_code = "wQ"
		promoted = true
	elif piece_code == "bP" and to_rc.x == 7:
		piece_code = "bQ"
		promoted = true

	_board[to_rc.x][to_rc.y] = piece_code
	if promoted and is_instance_valid(mover_node):
		mover_node.queue_free()
		mover_node = _spawn_3d_piece(piece_code, to_rc.x, to_rc.y)
		mover_node.position = _rc_to_local(from_rc.x, from_rc.y)
	_piece_nodes[to_rc.x][to_rc.y] = mover_node

	# Trigger smooth 3D hop animation across the board!
	if is_instance_valid(mover_node):
		_anim_node = mover_node
		_anim_from = _rc_to_local(from_rc.x, from_rc.y)
		_anim_to = _rc_to_local(to_rc.x, to_rc.y)
		_anim_elapsed = 0.0
		_anim_active = true

	_last_from = from_rc
	_last_to = to_rc
	_selected = Vector2i(-1, -1)
	_legal_moves.clear()

	var audio := _find_audio()
	if not captured_code.is_empty() and audio and audio.has_method("play_carrom_pocket"):
		audio.play_carrom_pocket()
	elif audio and audio.has_method("play_carrom_hit"):
		audio.play_carrom_hit(0.75)

	if captured_code == "bK":
		_rebuild_highlights()
		_end_match(true)
		return
	elif captured_code == "wK":
		_rebuild_highlights()
		_end_match(false)
		return

	_white_turn = not _white_turn
	_rebuild_highlights()

	var next_side := "w" if _white_turn else "b"
	var kp := _find_king(next_side)
	var in_check := kp.x != -1 and _is_square_attacked(kp.x, kp.y, "b" if next_side == "w" else "w")

	if _white_turn:
		if in_check:
			_status_lbl.text = "কিস্তি! আপনার রাজাকে বাঁচান!"
		else:
			_status_lbl.text = "আপনার চাল (সাদা)! একটি গুটি নির্বাচন করুন।"
	else:
		if in_check:
			_status_lbl.text = "কিস্তি! দাবা মাস্টার আরিফ চাপে পড়েছেন..."
		else:
			_status_lbl.text = "দাবা মাস্টার আরিফ চাল ভাবছেন..."
		_ai_timer = 0.55


func _execute_ai_move() -> void:
	var best_score := -99999.0
	var best_from := Vector2i(-1, -1)
	var best_to := Vector2i(-1, -1)

	for r in range(8):
		for c in range(8):
			var p: String = _board[r][c]
			if p.is_empty() or p[0] != "b":
				continue
			for m in _get_moves_for(r, c):
				var cap: String = _board[m.x][m.y]
				var score := _rng.randf_range(0.0, 4.0)
				if not cap.is_empty():
					score += float(PIECE_VALUES.get(cap[1], 10)) * 12.0
				# Prefer controlling center & avoiding moving into defended squares
				var center_dist := absf(float(m.x) - 3.5) + absf(float(m.y) - 3.5)
				score += (7.0 - center_dist) * 2.4
				if p[1] == "P":
					score += float(m.x) * 2.2
				if _is_square_attacked(m.x, m.y, "w"):
					score -= float(PIECE_VALUES.get(p[1], 10)) * 6.5
				if score > best_score:
					best_score = score
					best_from = Vector2i(r, c)
					best_to = m

	if best_from.x == -1:
		_end_match(true)
	else:
		_perform_move(best_from, best_to)


func _get_moves_for(r: int, c: int) -> Array[Vector2i]:
	var res: Array[Vector2i] = []
	var code: String = _board[r][c]
	if code.is_empty():
		return res
	var side := code[0]
	var kind := code[1]

	match kind:
		"P":
			var dir := -1 if side == "w" else 1
			var start_row := 6 if side == "w" else 1
			if _in_bounds(r + dir, c) and _board[r + dir][c] == "":
				res.append(Vector2i(r + dir, c))
				if r == start_row and _board[r + dir * 2][c] == "":
					res.append(Vector2i(r + dir * 2, c))
			for dc: int in [-1, 1]:
				var nr: int = r + dir
				var nc: int = c + dc
				if _in_bounds(nr, nc) and not _board[nr][nc].is_empty() and _board[nr][nc][0] != side:
					res.append(Vector2i(nr, nc))
		"N":
			for off: Vector2i in [Vector2i(-2, -1), Vector2i(-2, 1), Vector2i(-1, -2), Vector2i(-1, 2), Vector2i(1, -2), Vector2i(1, 2), Vector2i(2, -1), Vector2i(2, 1)]:
				var nr: int = r + off.x
				var nc: int = c + off.y
				if _in_bounds(nr, nc) and (_board[nr][nc] == "" or _board[nr][nc][0] != side):
					res.append(Vector2i(nr, nc))
		"B":
			_add_ray_moves(res, r, c, side, [Vector2i(-1, -1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(1, 1)])
		"R":
			_add_ray_moves(res, r, c, side, [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)])
		"Q":
			_add_ray_moves(res, r, c, side, [Vector2i(-1, -1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)])
		"K":
			for dr: int in [-1, 0, 1]:
				for dc: int in [-1, 0, 1]:
					if dr == 0 and dc == 0:
						continue
					var nr: int = r + dr
					var nc: int = c + dc
					if _in_bounds(nr, nc) and (_board[nr][nc] == "" or _board[nr][nc][0] != side):
						res.append(Vector2i(nr, nc))
	return res


func _add_ray_moves(out: Array[Vector2i], r: int, c: int, side: String, dirs: Array) -> void:
	for d in dirs:
		var nr := r + int(d.x)
		var nc := c + int(d.y)
		while _in_bounds(nr, nc):
			var occ: String = _board[nr][nc]
			if occ.is_empty():
				out.append(Vector2i(nr, nc))
			else:
				if occ[0] != side:
					out.append(Vector2i(nr, nc))
				break
			nr += int(d.x)
			nc += int(d.y)


func _find_king(side: String) -> Vector2i:
	var target := side + "K"
	for r in range(8):
		for c in range(8):
			if _board[r][c] == target:
				return Vector2i(r, c)
	return Vector2i(-1, -1)


func _is_square_attacked(tr: int, tc: int, by_side: String) -> bool:
	for r in range(8):
		for c in range(8):
			var p: String = _board[r][c]
			if p.is_empty() or p[0] != by_side:
				continue
			for m in _get_moves_for(r, c):
				if m.x == tr and m.y == tc:
					return true
	return false


func _in_bounds(r: int, c: int) -> bool:
	return r >= 0 and r < 8 and c >= 0 and c < 8


func _end_match(player_won: bool) -> void:
	_game_over = true
	var gs := _gs()
	if player_won:
		_result_lbl.text = "কিস্তিমাত! আপনি দাবা মাস্টার আরিফকে হারিয়েছেন!\n(+৳৭৫ পুরস্কার!)"
		if gs and gs.has_method("add_taka"):
			gs.add_taka(75, "ছাদের দাবায় জয়ী!")
	else:
		_result_lbl.text = "দাবা মাস্টার আরিফ জিতেছেন!\n(+৳১৫ আড্ডা বোনাস)"
		if gs and gs.has_method("add_taka"):
			gs.add_taka(15, "ছাদে দাবা খেলা")
	_result_banner.visible = true

#endregion

#region Compact 3D Tabletop HUD

func _build_hud() -> void:
	# Sleek Top Bar only (leaves the entire 3D Chess Table open and interactive!)
	var top_m := MarginContainer.new()
	top_m.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_m.add_theme_constant_override("margin_top", 14)
	top_m.add_theme_constant_override("margin_left", 16)
	top_m.add_theme_constant_override("margin_right", 16)
	add_child(top_m)

	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 10)
	top_m.add_child(top)

	var hdr := PanelContainer.new()
	hdr.add_theme_stylebox_override("panel", _box_style(Color(0.06, 0.11, 0.14, 0.88), COL_GOLD, 16, 16, 8))
	top.add_child(hdr)

	var hv := VBoxContainer.new()
	hdr.add_child(hv)
	_title_lbl = _lbl("ছাদের দাবা • বনাম দাবা মাস্টার আরিফ", 16, COL_GOLD)
	hv.add_child(_title_lbl)
	_status_lbl = _lbl("", 13, COL_CREAM)
	hv.add_child(_status_lbl)

	_cam_btn = _btn("ক্যামেরা [C]", Color(0.16, 0.34, 0.56), COL_CREAM, 13, 40)
	_cam_btn.pressed.connect(_cycle_camera)
	top.add_child(_cam_btn)

	_restart_btn = _btn("নতুন খেলা", COL_TEAL, COL_CREAM, 13, 40)
	_restart_btn.pressed.connect(_reset_match)
	top.add_child(_restart_btn)

	_exit_btn = _btn("ছাদে ফিরুন", COL_CRIMSON, COL_CREAM, 13, 40)
	_exit_btn.pressed.connect(close_game)
	top.add_child(_exit_btn)

	# Win/Loss Banner
	_result_banner = PanelContainer.new()
	_result_banner.visible = false
	_result_banner.set_anchors_preset(Control.PRESET_CENTER)
	_result_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_result_banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	_result_banner.add_theme_stylebox_override("panel", _box_style(Color(0.07, 0.11, 0.14, 0.96), COL_GOLD, 18, 24, 18))
	add_child(_result_banner)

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


func _refresh_texts() -> void:
	if is_instance_valid(_title_lbl):
		_title_lbl.text = "ছাদের দাবা • বনাম দাবা মাস্টার আরিফ"
	if is_instance_valid(_cam_btn):
		var views_bn := ["কোনাকুনি দৃশ্য [C]", "উপর থেকে [C]", "পাশ থেকে [C]"]
		_cam_btn.text = views_bn[_cam_mode]
	if is_instance_valid(_restart_btn):
		_restart_btn.text = "নতুন খেলা"
	if is_instance_valid(_exit_btn):
		_exit_btn.text = "ছাদে ফিরুন"

#endregion

#region Helpers

func _add_3d_box(parent: Node3D, n: String, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var b := BoxMesh.new()
	b.size = sz
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _add_3d_ring(parent: Node3D, pos: Vector3, rad: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = rad * 0.78
	tm.outer_radius = rad
	tm.rings = 20
	tm.ring_segments = 8
	mi.mesh = tm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)


func _emissive_3d(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = Color(col.r, col.g, col.b)
	m.emission_energy_multiplier = energy
	if col.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _find_player() -> ParaPlayer:
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] as ParaPlayer if (ps.size() > 0 and ps[0] is ParaPlayer) else null


func _find_follow_camera() -> FollowCamera:
	var cam := get_viewport().get_camera_3d()
	return cam as FollowCamera if cam is FollowCamera else null


func _t(bn: String, en: String) -> String:
	var gs := _gs()
	return gs.tr_text(bn, en) if gs else bn


func _gs() -> Node:
	return get_node_or_null("/root/GameState")


func _find_audio() -> Node:
	var scene := get_tree().current_scene
	return scene.get_node_or_null("MohollaAudio") if is_instance_valid(scene) else null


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
