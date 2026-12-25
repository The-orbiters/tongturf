class_name BadmintonGameController
extends Node3D
## Realistic 3D Para Badminton Match ("পাড়ার ব্যাডমিন্টন") vs "ব্যাডমিন্টন চ্যাম্প তানভীর"
## on the floodlit West Badminton Court (center X = -18.5, Z = 2.8, Net at Z = 2.8)!
##
## Features:
## - Rackets locked directly inside the Player's & Tanvir's right hand bones (`LowerArm.R`)
##   with articulated shoulder/elbow ready-stance, overhead jump-smash & forehand swing poses!
## - Realistic 16-feather goose-feather cork shuttlecock with nose-first aerodynamic drag,
##   longitudinal feather spin, racket string-bed contact alignment & glowing motion trail!
## - 3 Tactical Shots: POWER SMASH [Space], SOFT DROP [Q/Shift], DEEP CLEAR [E] + A/D aiming!

signal match_ended

const COURT_CENTER := Vector3(-18.5, 0.14, 2.8)
const NET_Z := 2.8
const HALF_W := 2.55
const WIN_SCORE := 5
const GRAVITY := 8.8
const SHUTTLE_AIR_DRAG := 0.58 # Realistic strong feathered shuttlecock air deceleration!
const SWING_DUR := 0.34

var is_playing: bool = false
var _player: ParaPlayer
var _camera: FollowCamera
var _rng := RandomNumberGenerator.new()

# 3D Match Objects
var _match_root: Node3D
var _shuttle: Node3D
var _shuttle_spin_node: Node3D
var _target_ring: MeshInstance3D
var _target_ring_mat: StandardMaterial3D
var _bullseye_ring: MeshInstance3D
var _player_racket: Node3D
var _ai_node: Node3D
var _ai_rig: Dictionary = {}
var _ai_racket: Node3D
var _scoreboard_3d: Label3D
var _hit_burst: CPUParticles3D
var _trail_orbs: Array[MeshInstance3D] = []
var _trail_mats: Array[StandardMaterial3D] = []
var _trail_positions: Array[Vector3] = []
var _trail_color: Color = Color(0.98, 0.96, 0.88)

# Bone-locked hand capture & arm swing state for Player and AI
var _p_hand_attach: BoneAttachment3D
var _p_skel: Skeleton3D
var _p_upper_idx: int = -1
var _p_lower_idx: int = -1
var _p_upper_rest: Quaternion = Quaternion.IDENTITY
var _p_lower_rest: Quaternion = Quaternion.IDENTITY

var _ai_hand_attach: BoneAttachment3D
var _ai_skel: Skeleton3D
var _ai_upper_idx: int = -1
var _ai_lower_idx: int = -1
var _ai_upper_rest: Quaternion = Quaternion.IDENTITY
var _ai_lower_rest: Quaternion = Quaternion.IDENTITY

var _shuttle_pos: Vector3 = Vector3.ZERO
var _shuttle_vel: Vector3 = Vector3.ZERO
var _shuttle_in_flight: bool = false
var _heading_to_player: bool = true
var _predicted_landing: Vector3 = Vector3.ZERO
var _serve_timer: float = 0.0
var _swing_timer: float = 0.0
var _player_shot_style: String = "clear"
var _ai_swing_timer: float = 0.0
var _ai_shot_style: String = "clear"
var _player_jump_t: float = 0.0
var _ai_jump_t: float = 0.0
var _cam_shake: float = 0.0
var _rally_count: int = 0
var _callout_timer: float = 0.0
var _match_time: float = 0.0
var _p_stance_blend: float = 0.0 # 0.0 = lower relaxed bat at start/serve, 1.0 = upright ("upside") bat while playing!
var _ai_stance_blend: float = 0.0
var _ai_react_timer: float = 0.0
var _ai_will_miss_shot: bool = false
var _ai_last_incoming_shot: String = "clear"

# Cheering Sideline Neighbors around the Badminton Court!
var _crowd_root: Node3D
var _spectators: Array[Dictionary] = []
var _crowd_cheer_timer: float = 0.0

var _p_score: int = 0
var _ai_score: int = 0
var _sets_completed: int = 0

# Sleek Pure-Bangla Badminton HUD
var _hud: CanvasLayer
var _score_lbl: Label
var _status_lbl: Label
var _callout_lbl: Label
var _smash_btn: Button
var _drop_btn: Button
var _clear_btn: Button
var _exit_btn: Button


func _ready() -> void:
	# Run AFTER AnimationPlayer so our right-hand badminton stance & swings never get overwritten by Idle/Walk!
	process_priority = 100
	_rng.randomize()
	_build_3d_objects()
	_build_cheering_crowd()
	_build_hud()
	_match_root.visible = false
	_hud.visible = false


func start_match() -> void:
	_resolve_refs()
	is_playing = true
	_p_score = 0
	_ai_score = 0
	_sets_completed = 0
	_rally_count = 0
	_cam_shake = 0.0
	_swing_timer = 0.0
	_ai_swing_timer = 0.0
	_p_stance_blend = 0.0 # Start with bat held lower until play begins!
	_ai_stance_blend = 0.0
	_ai_react_timer = 0.0
	_ai_will_miss_shot = false
	_crowd_cheer_timer = 0.0

	if is_instance_valid(_player):
		_player.teleport_to(Vector3(COURT_CENTER.x, COURT_CENTER.y, NET_Z + 3.1))
		_player.rotation.y = PI # Face North (-Z) across the net
		_player.ui_blocks_movement = false
		_attach_player_racket_to_hand()

	_apply_court_camera(Vector3.ZERO)

	_match_root.visible = true
	_hud.visible = true
	_set_static_tanvir_visible(false)
	_ai_node.position = Vector3(COURT_CENTER.x, COURT_CENTER.y, NET_Z - 2.9)
	_clear_trail()
	_serve_shuttle(true)
	_refresh_hud()


func stop_match() -> void:
	var quit_early := (_sets_completed == 0)
	is_playing = false
	_detach_player_racket_from_hand()
	_match_root.visible = false
	_hud.visible = false
	_set_static_tanvir_visible(true)
	if is_instance_valid(_camera):
		_camera.clear_custom_camera_pose()
	if quit_early:
		var scene := get_tree().current_scene
		var audio := scene.get_node_or_null("MohollaAudio") if is_instance_valid(scene) else null
		if audio and audio.has_method("play_exit_tease"):
			audio.play_exit_tease("male", "তানভীর")
	match_ended.emit()


func _set_static_tanvir_visible(show_npc: bool) -> void:
	var scene := get_tree().current_scene
	if not is_instance_valid(scene):
		return
	var tanvir := scene.get_node_or_null("ParaNeighbors/BadmintonChampTanvir") as Node3D
	if is_instance_valid(tanvir):
		tanvir.visible = show_npc
		for child in tanvir.get_children():
			if child is CollisionShape3D:
				child.disabled = not show_npc


func _unhandled_input(event: InputEvent) -> void:
	if not is_playing:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_SPACE:
			_try_player_hit("smash")
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_Q or event.physical_keycode == KEY_SHIFT:
			_try_player_hit("drop")
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_E:
			_try_player_hit("clear")
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_ESCAPE:
			stop_match()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_update_cheering_crowd(delta)
	if not is_playing:
		return
	_match_time += delta

	# Camera micro-shake on Power Smash!
	if _cam_shake > 0.0:
		_cam_shake = maxf(0.0, _cam_shake - delta * 2.8)
		var jitter := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.6, 0.6), 0.0) * (_cam_shake * 0.14)
		_apply_court_camera(jitter)

	if _callout_timer > 0.0:
		_callout_timer -= delta
		if is_instance_valid(_callout_lbl):
			_callout_lbl.visible = _callout_timer > 0.0
			_callout_lbl.modulate.a = clampf(_callout_timer / 0.35, 0.0, 1.0)

	# 1. Keep player in South half-court + drive REAL right-hand bone grip & athletic swing!
	if is_instance_valid(_player):
		var pp := _player.global_position
		pp.x = clampf(pp.x, COURT_CENTER.x - HALF_W, COURT_CENTER.x + HALF_W)
		pp.z = clampf(pp.z, NET_Z + 0.55, NET_Z + 4.95)
		if _player_jump_t > 0.0:
			_player_jump_t = maxf(0.0, _player_jump_t - delta * 3.4)
			pp.y = COURT_CENTER.y + sin(_player_jump_t * PI) * 0.42
		else:
			pp.y = COURT_CENTER.y
		_player.global_position = pp
		_player.rotation.y = lerp_angle(_player.rotation.y, PI, clampf(delta * 8.0, 0.0, 1.0))

		if _swing_timer > 0.0:
			_swing_timer = maxf(0.0, _swing_timer - delta)
		# Lower bat at start/before serve (0.0), smoothly raise upright ("upside") while rally is in play (1.0)!
		var p_want_up := 1.0 if (_shuttle_in_flight or _swing_timer > 0.0) else 0.0
		_p_stance_blend = move_toward(_p_stance_blend, p_want_up, delta * 4.5)
		_drive_arm_swing_pose(_p_skel, _p_upper_idx, _p_lower_idx, _p_upper_rest, _p_lower_rest, _player_racket, _p_stance_blend, _swing_timer, _player_shot_style, 0.0)
		# Fallback if character had no skeleton
		if not is_instance_valid(_p_hand_attach):
			_player_racket.global_position = pp + Vector3(0.30, 1.15, -0.22)

	# 2. Animate AI Tanvir with realistic human reaction delay & fair beatable foot speed!
	if _ai_react_timer > 0.0:
		_ai_react_timer = maxf(0.0, _ai_react_timer - delta)
	var chasing_ball := (not _heading_to_player and _shuttle_in_flight and _ai_react_timer <= 0.0)
	var ai_target_x := clampf(_predicted_landing.x, COURT_CENTER.x - HALF_W + 0.22, COURT_CENTER.x + HALF_W - 0.22) if chasing_ball else COURT_CENTER.x
	var ai_target_z := clampf(_predicted_landing.z, NET_Z - 4.7, NET_Z - 1.05) if chasing_ball else NET_Z - 2.95
	var fatigue := maxf(0.74, 1.0 - float(_rally_count) * 0.035)
	var ai_spd_x := (2.78 if chasing_ball else 2.25) * fatigue
	var ai_spd_z := (2.52 if chasing_ball else 2.10) * fatigue
	var prev_ai := _ai_node.position
	_ai_node.position.x = move_toward(_ai_node.position.x, ai_target_x, delta * ai_spd_x)
	_ai_node.position.z = move_toward(_ai_node.position.z, ai_target_z, delta * ai_spd_z)
	if _ai_jump_t > 0.0:
		_ai_jump_t = maxf(0.0, _ai_jump_t - delta * 3.5)
		_ai_node.position.y = COURT_CENTER.y + sin(_ai_jump_t * PI) * 0.36
	else:
		_ai_node.position.y = COURT_CENTER.y

	var ai_moving := Vector2(_ai_node.position.x - prev_ai.x, _ai_node.position.z - prev_ai.z).length() > 0.005
	var ai_ap := _ai_rig.get("anim_player", null) as AnimationPlayer
	if is_instance_valid(ai_ap):
		var want := "Walk" if ai_moving else "Idle"
		if ai_ap.current_animation != want and ai_ap.has_animation(want):
			ai_ap.play(want, 0.16)
		ai_ap.speed_scale = 1.45 if ai_moving else 1.0

	if _ai_swing_timer > 0.0:
		_ai_swing_timer = maxf(0.0, _ai_swing_timer - delta)
	var ai_want_up := 1.0 if (_shuttle_in_flight or _ai_swing_timer > 0.0) else 0.0
	_ai_stance_blend = move_toward(_ai_stance_blend, ai_want_up, delta * 4.5)
	_drive_arm_swing_pose(_ai_skel, _ai_upper_idx, _ai_lower_idx, _ai_upper_rest, _ai_lower_rest, _ai_racket, _ai_stance_blend, _ai_swing_timer, _ai_shot_style, 1.7)

	# 3. Pre-serve cork hold right in front of Tanvir's racket face!
	if not _shuttle_in_flight:
		_shuttle_pos = _get_racket_face_world(_ai_racket, _ai_node.global_position + Vector3(-0.12, 1.25, 0.42)) + Vector3(0.0, 0.04, 0.14)
		_shuttle.global_position = _shuttle_pos
		_shuttle.look_at(_shuttle_pos + Vector3(0.0, 0.4, 1.0), Vector3.UP)
		_serve_timer -= delta
		if _serve_timer <= 0.0:
			_launch_serve()
		return

	# 4. Realistic Feathered Cork Aerodynamics (strong feather drag + nose-first flight + spin!)
	_shuttle_vel.y -= GRAVITY * delta
	var drag_factor := exp(-SHUTTLE_AIR_DRAG * delta)
	_shuttle_vel.x *= drag_factor
	_shuttle_vel.z *= drag_factor
	# Terminal velocity damping on steep downward dive (feathers stabilize fall speed!)
	if _shuttle_vel.y < -1.0:
		_shuttle_vel.y *= exp(-SHUTTLE_AIR_DRAG * 0.45 * delta)

	_shuttle_pos += _shuttle_vel * delta
	_shuttle.global_position = _shuttle_pos
	# Cork nose (-Z) smoothly aligns into the flight velocity vector (flips nose-down at arc apex!)
	if _shuttle_vel.length_squared() > 0.04:
		var target_basis := Transform3D(Basis.IDENTITY, _shuttle_pos).looking_at(_shuttle_pos + _shuttle_vel, Vector3.UP).basis
		_shuttle.global_transform.basis = _shuttle.global_transform.basis.slerp(target_basis, clampf(delta * 16.0, 0.0, 1.0))
	if is_instance_valid(_shuttle_spin_node):
		# Natural axial feather spin during flight!
		_shuttle_spin_node.rotate_z(delta * 14.0)

	_update_shuttle_trail(_shuttle_pos)

	# Show predicted landing target ring + green hit-window pulse on player's side!
	var show_ring := _heading_to_player and _shuttle_pos.z > NET_Z - 1.5
	_target_ring.visible = show_ring
	_bullseye_ring.visible = show_ring
	if show_ring:
		_target_ring.global_position = Vector3(_predicted_landing.x, COURT_CENTER.y + 0.02, _predicted_landing.z)
		_bullseye_ring.global_position = Vector3(_shuttle_pos.x, COURT_CENTER.y + 0.025, _shuttle_pos.z)
		var in_sweet_spot := is_instance_valid(_player) and Vector2(_shuttle_pos.x - _player.global_position.x, _shuttle_pos.z - _player.global_position.z).length() <= 2.15 and _shuttle_pos.z >= NET_Z - 0.1 and _shuttle_pos.y <= 3.1
		_target_ring_mat.albedo_color = Color(0.18, 0.96, 0.44, 0.78) if in_sweet_spot else Color(1.0, 0.84, 0.20, 0.56)
		var bs := clampf(_shuttle_pos.y / 3.4, 0.25, 1.15)
		_bullseye_ring.scale = Vector3(bs, 1.0, bs)

	# Fair AI return check on North half-court (can genuinely be beaten by corners, Smashes & Drop Shots!)
	if not _heading_to_player and not _ai_will_miss_shot and _shuttle_pos.z < NET_Z - 0.50 and _shuttle_pos.y < 2.25 and _shuttle_pos.y > 0.30:
		var ai_reach := 0.78 if _ai_last_incoming_shot == "smash" else (0.88 if _ai_last_incoming_shot == "drop" else 1.04)
		var ai_dist := Vector2(_shuttle_pos.x - _ai_node.position.x, _shuttle_pos.z - _ai_node.position.z).length()
		if ai_dist < ai_reach:
			_ai_return_shuttle()
			return

	# Check shuttle hitting floor -> award point!
	if _shuttle_pos.y <= COURT_CENTER.y + 0.06:
		_shuttle_in_flight = false
		_target_ring.visible = false
		_bullseye_ring.visible = false
		_rally_count = 0
		if _shuttle_pos.z >= NET_Z:
			_ai_score += 1
			_show_callout("তানভীরের পয়েন্ট!", Color(0.98, 0.36, 0.36))
			_status_lbl.text = "তানভীর পয়েন্ট পেয়েছে! স্কোর: %d - %d" % [_p_score, _ai_score]
		else:
			_p_score += 1
			_show_callout("চমৎকার পয়েন্ট!", Color(0.24, 0.96, 0.54))
			_status_lbl.text = "দারুণ শট! আপনার পয়েন্ট! স্কোর: %d - %d" % [_p_score, _ai_score]
			_trigger_crowd_cheer(true)
		_check_match_end()


#region Hand-Gripped Racket Attachment & Articulated Arm Swing Simulation

func _attach_player_racket_to_hand() -> void:
	_detach_player_racket_from_hand()
	if not is_instance_valid(_player):
		return
	var skel := _find_skeleton(_player)
	if not is_instance_valid(skel):
		return
	var lower_i := skel.find_bone("LowerArm.R")
	var upper_i := skel.find_bone("UpperArm.R")
	if lower_i == -1 or upper_i == -1:
		return

	_p_skel = skel
	_p_upper_idx = upper_i
	_p_lower_idx = lower_i
	_p_upper_rest = skel.get_bone_rest(upper_i).basis.get_rotation_quaternion()
	_p_lower_rest = skel.get_bone_rest(lower_i).basis.get_rotation_quaternion()

	_p_hand_attach = BoneAttachment3D.new()
	_p_hand_attach.name = "PlayerRacketHandGrip"
	_p_hand_attach.bone_name = "LowerArm.R"
	skel.add_child(_p_hand_attach)

	if _player_racket.get_parent() != null:
		_player_racket.get_parent().remove_child(_player_racket)
	_p_hand_attach.add_child(_player_racket)
	# Lock ribbed handle right inside palm center (orientation driven dynamically by lower-start vs upright-play stance!)
	_player_racket.position = Vector3(0.0, 0.255, 0.015)
	_player_racket.rotation_degrees = Vector3(-24.0, 0.0, 6.0)
	_player_racket.visible = true


func _detach_player_racket_from_hand() -> void:
	if is_instance_valid(_player_racket) and is_instance_valid(_match_root):
		if _player_racket.get_parent() != _match_root:
			if _player_racket.get_parent() != null:
				_player_racket.get_parent().remove_child(_player_racket)
			_match_root.add_child(_player_racket)
	if is_instance_valid(_p_hand_attach):
		_p_hand_attach.queue_free()
		_p_hand_attach = null
	if is_instance_valid(_p_skel):
		if _p_upper_idx != -1:
			_p_skel.set_bone_pose_rotation(_p_upper_idx, _p_upper_rest)
		if _p_lower_idx != -1:
			_p_skel.set_bone_pose_rotation(_p_lower_idx, _p_lower_rest)
	_p_skel = null
	_p_upper_idx = -1
	_p_lower_idx = -1


func _attach_ai_racket_to_hand() -> void:
	var skel := _find_skeleton(_ai_node)
	if not is_instance_valid(skel):
		return
	var lower_i := skel.find_bone("LowerArm.R")
	var upper_i := skel.find_bone("UpperArm.R")
	if lower_i == -1 or upper_i == -1:
		return

	_ai_skel = skel
	_ai_upper_idx = upper_i
	_ai_lower_idx = lower_i
	_ai_upper_rest = skel.get_bone_rest(upper_i).basis.get_rotation_quaternion()
	_ai_lower_rest = skel.get_bone_rest(lower_i).basis.get_rotation_quaternion()

	_ai_hand_attach = BoneAttachment3D.new()
	_ai_hand_attach.name = "TanvirRacketHandGrip"
	_ai_hand_attach.bone_name = "LowerArm.R"
	skel.add_child(_ai_hand_attach)

	if _ai_racket.get_parent() != null:
		_ai_racket.get_parent().remove_child(_ai_racket)
	_ai_hand_attach.add_child(_ai_racket)
	_ai_racket.position = Vector3(0.0, 0.255, 0.015)
	_ai_racket.rotation_degrees = Vector3(-24.0, 0.0, 6.0)


## Drives the character's REAL right shoulder & forearm bones for authentic badminton grip & strokes!
## Note on bone rest axes (verified from para_male_bhai.glb):
##   UpperArm.R & LowerArm.R rest +Y points DOWN toward floor, +Z points BACKWARD.
##   Therefore NEGATIVE X rotation raises the arm FORWARD (+Z char) and UPWARD (+Y world),
##   and racket rotation_degrees.x = -78 points the racket head straight UP ("upside") in active play!
func _drive_arm_swing_pose(
	skel: Skeleton3D,
	upper_i: int,
	lower_i: int,
	upper_rest: Quaternion,
	lower_rest: Quaternion,
	racket: Node3D,
	stance_blend: float,
	swing_rem: float,
	shot_style: String,
	phase_off: float
) -> void:
	if not is_instance_valid(skel) or upper_i == -1 or lower_i == -1:
		return

	var breath := sin(_match_time * 3.2 + phase_off) * 3.5

	# Start / pre-serve relaxed LOWER bat stance (stance_blend = 0.0)
	var low_up_x := -14.0 + breath * 0.4
	var low_up_z := 6.0
	var low_lo_x := -12.0
	var low_rk_x := -24.0

	# Active rally UPRIGHT ("upside") athletic guard stance (stance_blend = 1.0)
	# Total forward/up forearm pitch = -100 deg -> forearm points forward & slightly up,
	# racket rotated -78 deg around X -> racket head stands STRAIGHT UP in front of chest/shoulder!
	var play_up_x := -46.0 + breath
	var play_up_z := 14.0
	var play_lo_x := -54.0 - breath * 0.5
	var play_rk_x := -78.0

	var up_x := lerpf(low_up_x, play_up_x, stance_blend)
	var up_z := lerpf(low_up_z, play_up_z, stance_blend)
	var lo_x := lerpf(low_lo_x, play_lo_x, stance_blend)
	var rk_x := lerpf(low_rk_x, play_rk_x, stance_blend)

	if swing_rem > 0.0:
		var u := 1.0 - clampf(swing_rem / SWING_DUR, 0.0, 1.0)
		rk_x = -78.0
		if shot_style == "smash":
			# Overhead Power Smash: high skyward backswing -> explosive forward whip -> upright guard!
			if u < 0.28:
				var k := u / 0.28
				up_x = lerpf(play_up_x, -158.0, k)
				up_z = lerpf(play_up_z, 22.0, k)
				lo_x = lerpf(play_lo_x, -36.0, k)
			elif u < 0.56:
				var k := (u - 0.28) / 0.28
				up_x = lerpf(-158.0, -62.0, k)
				up_z = lerpf(22.0, -8.0, k)
				lo_x = lerpf(-36.0, -14.0, k)
			else:
				var k := (u - 0.56) / 0.44
				up_x = lerpf(-62.0, play_up_x, k)
				up_z = lerpf(-8.0, play_up_z, k)
				lo_x = lerpf(-14.0, play_lo_x, k)
		elif shot_style == "drop":
			# Crisp High Net Drop Touch with upright racket face!
			var s := sin(u * PI)
			up_x = play_up_x - s * 54.0
			up_z = play_up_z - s * 10.0
			lo_x = play_lo_x + s * 24.0
		else:
			# Athletic Forehand / Overhead Clear Drive!
			if u < 0.34:
				var k := u / 0.34
				up_x = lerpf(play_up_x, -22.0, k)
				lo_x = lerpf(play_lo_x, -28.0, k)
			elif u < 0.70:
				var k := (u - 0.34) / 0.36
				up_x = lerpf(-22.0, -124.0, k)
				lo_x = lerpf(-28.0, -20.0, k)
			else:
				var k := (u - 0.70) / 0.30
				up_x = lerpf(-124.0, play_up_x, k)
				lo_x = lerpf(-20.0, play_lo_x, k)

	var up_q := upper_rest * Quaternion.from_euler(Vector3(deg_to_rad(up_x), 0.0, deg_to_rad(up_z)))
	var lo_q := lower_rest * Quaternion.from_euler(Vector3(deg_to_rad(lo_x), 0.0, 0.0))
	skel.set_bone_pose_rotation(upper_i, up_q)
	skel.set_bone_pose_rotation(lower_i, lo_q)
	if is_instance_valid(racket):
		racket.rotation_degrees = Vector3(rk_x, 0.0, 6.0)


func _get_racket_face_world(racket: Node3D, fallback: Vector3) -> Vector3:
	if is_instance_valid(racket) and racket.is_inside_tree():
		# Center of the racket oval string bed is at local (0, 0.542, 0)!
		return racket.to_global(Vector3(0.0, 0.542, 0.0))
	return fallback


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var f := _find_skeleton(c)
		if f != null:
			return f
	return null

#endregion

#region Shot Execution & Cork-Bat Contact

func _try_player_hit(shot_type: String) -> void:
	_player_shot_style = shot_type
	_swing_timer = SWING_DUR
	if not _shuttle_in_flight or not _heading_to_player or not is_instance_valid(_player):
		return

	var pp := _player.global_position
	var horiz_d := Vector2(_shuttle_pos.x - pp.x, _shuttle_pos.z - pp.z).length()
	if horiz_d <= 2.25 and _shuttle_pos.y <= 3.35 and _shuttle_pos.z >= NET_Z - 0.25:
		var steer := Input.get_axis("ui_left", "ui_right")
		if Input.is_key_pressed(KEY_A):
			steer = -1.0
		elif Input.is_key_pressed(KEY_D):
			steer = 1.0

		var aim_x := COURT_CENTER.x + (steer * 2.05 if absf(steer) > 0.1 else _rng.randf_range(-2.1, 2.1))
		aim_x = clampf(aim_x, COURT_CENTER.x - 2.30, COURT_CENTER.x + 2.30)

		var target_z := NET_Z - 3.2
		var flight_t := 1.0
		match shot_type:
			"smash":
				target_z = _rng.randf_range(NET_Z - 3.9, NET_Z - 2.2)
				flight_t = 0.66 if _shuttle_pos.y > 1.35 else 0.82
				_trail_color = Color(1.0, 0.44, 0.12)
				_player_jump_t = 1.0
				_cam_shake = 0.85
				_show_callout("⚡ পাওয়ার স্ম্যাশ!", Color(1.0, 0.64, 0.18))
			"drop":
				target_z = _rng.randf_range(NET_Z - 1.55, NET_Z - 0.95)
				flight_t = 0.92
				_trail_color = Color(0.22, 0.92, 0.96)
				_show_callout("🪶 দারুণ ড্রপ শট!", Color(0.32, 0.94, 0.98))
			_:
				target_z = _rng.randf_range(NET_Z - 4.55, NET_Z - 3.85)
				flight_t = 1.32
				_trail_color = Color(0.98, 0.96, 0.86)
				_show_callout("🎯 ডিপ ক্লিয়ার!", Color(0.98, 0.92, 0.42))

		# Align cork contact cleanly onto the racket's string-bed face!
		var bat_face := _get_racket_face_world(_player_racket, _shuttle_pos)
		var contact_pos := _shuttle_pos.lerp(bat_face, 0.55)
		contact_pos.y = maxf(contact_pos.y, 1.05)
		_shuttle_pos = contact_pos
		_shuttle.global_position = _shuttle_pos

		var landing := Vector3(aim_x, COURT_CENTER.y + 0.45, target_z)
		_predicted_landing = landing
		_send_shuttle_arc(_shuttle_pos, landing, flight_t)
		_heading_to_player = false
		_ai_last_incoming_shot = shot_type
		# Human reaction delay + realistic miss chance on fierce Power Smashes or sharp Drops!
		if shot_type == "smash":
			_ai_react_timer = _rng.randf_range(0.28, 0.40)
			_ai_will_miss_shot = (_rng.randf() < 0.34)
			_trigger_crowd_cheer(false)
		elif shot_type == "drop":
			_ai_react_timer = _rng.randf_range(0.24, 0.35)
			_ai_will_miss_shot = (_rng.randf() < 0.20)
			_trigger_crowd_cheer(false)
		else:
			_ai_react_timer = _rng.randf_range(0.14, 0.22)
			_ai_will_miss_shot = (_rally_count >= 5 and _rng.randf() < 0.22)
		_rally_count += 1
		_trigger_hit_burst(_shuttle_pos)
		_play_hit_sfx()
		_refresh_hud()
		_status_lbl.text = "র‍্যালি %d! তানভীর শাটল ধরতে দৌড়াচ্ছে..." % _rally_count


func _ai_return_shuttle() -> void:
	_ai_swing_timer = SWING_DUR
	var roll := _rng.randf()
	var aim_x := _rng.randf_range(COURT_CENTER.x - 2.05, COURT_CENTER.x + 2.05)
	var target_z := NET_Z + 3.0
	var flight_t := 1.22

	if roll < 0.24 and _shuttle_pos.y > 1.3:
		_ai_shot_style = "smash"
		target_z = _rng.randf_range(NET_Z + 2.2, NET_Z + 4.0)
		flight_t = 0.92
		_ai_jump_t = 1.0
		_trail_color = Color(1.0, 0.34, 0.42)
		_show_callout("তানভীরের স্ম্যাশ! সামলান!", Color(1.0, 0.42, 0.42))
	elif roll < 0.52:
		_ai_shot_style = "drop"
		target_z = _rng.randf_range(NET_Z + 1.15, NET_Z + 1.95)
		flight_t = 1.12
		_trail_color = Color(0.32, 0.88, 0.98)
	else:
		_ai_shot_style = "clear"
		target_z = _rng.randf_range(NET_Z + 2.7, NET_Z + 4.3)
		flight_t = 1.32
		_trail_color = Color(0.98, 0.96, 0.88)

	var ai_face := _get_racket_face_world(_ai_racket, _shuttle_pos)
	_shuttle_pos = _shuttle_pos.lerp(ai_face, 0.50)
	_shuttle_pos.y = maxf(_shuttle_pos.y, 1.05)
	_shuttle.global_position = _shuttle_pos

	var landing := Vector3(aim_x, COURT_CENTER.y + 0.55, target_z)
	_predicted_landing = landing
	_send_shuttle_arc(_shuttle_pos, landing, flight_t)
	_heading_to_player = true
	_rally_count += 1
	_trigger_hit_burst(_shuttle_pos)
	_play_hit_sfx()
	_refresh_hud()
	_status_lbl.text = "শাটল আসছে! গোল চিহ্নে গিয়ে [Space] স্ম্যাশ / [Q] ড্রপ / [E] ক্লিয়ার!"


func _serve_shuttle(to_player: bool) -> void:
	_shuttle_in_flight = false
	_heading_to_player = to_player
	_serve_timer = 0.95
	_clear_trail()


func _launch_serve() -> void:
	_ai_shot_style = "clear"
	_ai_swing_timer = SWING_DUR
	_shuttle_pos = _get_racket_face_world(_ai_racket, Vector3(COURT_CENTER.x, 1.45, NET_Z - 2.3))
	var target := Vector3(COURT_CENTER.x + _rng.randf_range(-1.45, 1.45), COURT_CENTER.y + 0.55, NET_Z + 2.85)
	_predicted_landing = target
	_trail_color = Color(0.98, 0.96, 0.88)
	_send_shuttle_arc(_shuttle_pos, target, 1.30)
	_shuttle_in_flight = true
	_heading_to_player = true
	_trigger_hit_burst(_shuttle_pos)
	_play_hit_sfx()
	_status_lbl.text = "সার্ভ হয়েছে! গোল চিহ্নে গিয়ে [Space] স্ম্যাশ / [Q] ড্রপ মারুন!"


## Solves exact initial launch velocity under exponential feathered air drag so cork lands cleanly on target!
func _send_shuttle_arc(from_p: Vector3, to_p: Vector3, flight_time: float) -> void:
	var k := SHUTTLE_AIR_DRAG
	var eff_t := (1.0 - exp(-k * flight_time)) / k
	var vx := (to_p.x - from_p.x) / maxf(eff_t, 0.15)
	var vz := (to_p.z - from_p.z) / maxf(eff_t, 0.15)
	var vy := (to_p.y - from_p.y + 0.5 * GRAVITY * flight_time * flight_time) / flight_time
	_shuttle_vel = Vector3(vx, vy, vz)


func _check_match_end() -> void:
	_refresh_hud()
	var gs := get_node_or_null("/root/GameState")
	if _p_score >= WIN_SCORE:
		_sets_completed += 1
		if gs and gs.has_method("add_taka"):
			gs.add_taka(65, "ব্যাডমিন্টন ম্যাচে জয়ী!")
		_status_lbl.text = "আপনি ব্যাডমিন্টন চ্যাম্পিয়ন! (+৳৬৫) নতুন ম্যাচ শুরু..."
		_p_score = 0
		_ai_score = 0
		_serve_shuttle(true)
	elif _ai_score >= WIN_SCORE:
		_sets_completed += 1
		if gs and gs.has_method("add_taka"):
			gs.add_taka(15, "ব্যাডমিন্টন আড্ডা বোনাস")
		_status_lbl.text = "তানভীর এই সেট জিতেছে! আবার শুরু হচ্ছে..."
		_p_score = 0
		_ai_score = 0
		_serve_shuttle(true)
	else:
		_serve_shuttle(true)

#endregion

#region Visual 3D Objects & HUD

func _apply_court_camera(offset: Vector3) -> void:
	if not is_instance_valid(_camera):
		return
	_camera.set_custom_camera_pose(
		Vector3(COURT_CENTER.x, 4.15, NET_Z + 7.2) + offset,
		Vector3(COURT_CENTER.x, 1.15, NET_Z - 0.6),
		54.0
	)


func _show_callout(txt: String, col: Color) -> void:
	if not is_instance_valid(_callout_lbl):
		return
	_callout_lbl.text = txt
	_callout_lbl.add_theme_color_override("font_color", col)
	_callout_lbl.modulate.a = 1.0
	_callout_lbl.visible = true
	_callout_timer = 1.05


func _update_shuttle_trail(pos: Vector3) -> void:
	_trail_positions.push_front(pos)
	if _trail_positions.size() > _trail_orbs.size():
		_trail_positions.pop_back()
	for i in range(_trail_orbs.size()):
		var orb := _trail_orbs[i]
		if i < _trail_positions.size():
			orb.visible = true
			orb.global_position = _trail_positions[i]
			var u := 1.0 - (float(i) / float(_trail_orbs.size()))
			orb.scale = Vector3.ONE * (0.28 + u * 0.72)
			var m := _trail_mats[i]
			m.albedo_color = Color(_trail_color.r, _trail_color.g, _trail_color.b, u * 0.48)
		else:
			orb.visible = false


func _clear_trail() -> void:
	_trail_positions.clear()
	for orb in _trail_orbs:
		orb.visible = false


func _trigger_hit_burst(pos: Vector3) -> void:
	if not is_instance_valid(_hit_burst):
		return
	_hit_burst.global_position = pos
	_hit_burst.restart()
	_hit_burst.emitting = true


func _build_3d_objects() -> void:
	_match_root = Node3D.new()
	_match_root.name = "Badminton3DObjects"
	add_child(_match_root)

	# Realistic Blender 16-Feather Tournament Cork Shuttlecock (with spin sub-node!)
	_shuttle = Node3D.new()
	_match_root.add_child(_shuttle)
	_shuttle_spin_node = Node3D.new()
	_shuttle.add_child(_shuttle_spin_node)
	if ResourceLoader.exists("res://models/badminton_shuttlecock.glb"):
		var s_packed := load("res://models/badminton_shuttlecock.glb") as PackedScene
		if s_packed != null:
			var sm := s_packed.instantiate() as Node3D
			sm.scale = Vector3.ONE * 1.65 # Crisp readable cork & 16 goose feathers!
			_shuttle_spin_node.add_child(sm)
	else:
		var cork := MeshInstance3D.new()
		var cs := SphereMesh.new()
		cs.radius = 0.08
		cs.height = 0.16
		cork.mesh = cs
		_shuttle_spin_node.add_child(cork)

	# 12 Pooled Glowing Shuttlecock Motion Trail Orbs
	var trail_mesh := SphereMesh.new()
	trail_mesh.radius = 0.052
	trail_mesh.height = 0.104
	trail_mesh.radial_segments = 8
	trail_mesh.rings = 4
	for _ti in range(12):
		var tm := StandardMaterial3D.new()
		tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		tm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		var orb := MeshInstance3D.new()
		orb.mesh = trail_mesh
		orb.material_override = tm
		orb.visible = false
		_match_root.add_child(orb)
		_trail_orbs.append(orb)
		_trail_mats.append(tm)

	# Feather/Spark Impact Burst on String-Bed Contact
	_hit_burst = CPUParticles3D.new()
	_hit_burst.name = "RacketImpactBurst"
	_hit_burst.one_shot = true
	_hit_burst.explosiveness = 0.95
	_hit_burst.emitting = false
	_hit_burst.amount = 14
	_hit_burst.lifetime = 0.32
	_hit_burst.spread = 180.0
	_hit_burst.gravity = Vector3(0.0, -3.5, 0.0)
	_hit_burst.initial_velocity_min = 1.6
	_hit_burst.initial_velocity_max = 3.4
	var bm := SphereMesh.new()
	bm.radius = 0.028
	bm.height = 0.056
	bm.radial_segments = 6
	bm.rings = 3
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.albedo_color = Color(1.0, 0.94, 0.64)
	bm.material = bmat
	_hit_burst.mesh = bm
	_match_root.add_child(_hit_burst)

	# Predicted Ground Landing Ring + Timing Bullseye
	_target_ring = MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.58
	rm.outer_radius = 0.72
	rm.rings = 24
	rm.ring_segments = 8
	_target_ring_mat = StandardMaterial3D.new()
	_target_ring_mat.albedo_color = Color(1.0, 0.85, 0.22, 0.65)
	_target_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_target_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_target_ring.mesh = rm
	_target_ring.material_override = _target_ring_mat
	_match_root.add_child(_target_ring)

	_bullseye_ring = MeshInstance3D.new()
	var br_m := CylinderMesh.new()
	br_m.top_radius = 0.24
	br_m.bottom_radius = 0.24
	br_m.height = 0.015
	var br_mat := StandardMaterial3D.new()
	br_mat.albedo_color = Color(0.98, 0.98, 0.94, 0.45)
	br_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	br_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bullseye_ring.mesh = br_m
	_bullseye_ring.material_override = br_mat
	_match_root.add_child(_bullseye_ring)

	# Live Courtside Scoreboard
	var sb_board := MeshInstance3D.new()
	var sbm := BoxMesh.new()
	sbm.size = Vector3(1.55, 0.68, 0.08)
	var sb_mat := StandardMaterial3D.new()
	sb_mat.albedo_color = Color(0.06, 0.10, 0.14)
	sb_board.mesh = sbm
	sb_board.material_override = sb_mat
	sb_board.position = Vector3(COURT_CENTER.x + 3.45, 2.25, NET_Z)
	sb_board.rotation_degrees.y = -32.0
	_match_root.add_child(sb_board)

	_scoreboard_3d = Label3D.new()
	if ResourceLoader.exists("res://fonts/KohinoorBangla.ttc"):
		_scoreboard_3d.font = load("res://fonts/KohinoorBangla.ttc")
	_scoreboard_3d.text = "আপনি  0 : 0  তানভীর\nর‍্যালি: 0"
	_scoreboard_3d.position = Vector3(0.0, 0.0, 0.06)
	_scoreboard_3d.font_size = 34
	_scoreboard_3d.pixel_size = 0.0040
	_scoreboard_3d.shaded = false
	_scoreboard_3d.modulate = Color(1.0, 0.88, 0.34)
	_scoreboard_3d.outline_size = 6
	_scoreboard_3d.outline_modulate = Color(0.02, 0.04, 0.06)
	sb_board.add_child(_scoreboard_3d)

	# Player & AI Tournament Rackets (Tanvir's racket locked directly into his right hand bone!)
	_player_racket = _make_racket(Color(0.90, 0.16, 0.22))
	_match_root.add_child(_player_racket)

	_ai_node = Node3D.new()
	_match_root.add_child(_ai_node)
	_ai_rig = ParaCharacterAppearance.build_character(_ai_node, "male", "cricket_jersey_bd", 0, false, false)

	_ai_racket = _make_racket(Color(0.12, 0.56, 0.90))
	_match_root.add_child(_ai_racket)
	_attach_ai_racket_to_hand()


## Spawns 5 expressive cheering neighborhood spectators lined along the Badminton Court sidelines!
func _build_cheering_crowd() -> void:
	_crowd_root = Node3D.new()
	_crowd_root.name = "BadmintonCheeringCrowd"
	add_child(_crowd_root)

	var bn_font: Font = load("res://fonts/KohinoorBangla.ttc") if ResourceLoader.exists("res://fonts/KohinoorBangla.ttc") else null
	var specs := [
		{ "name": "রনি ভাই", "gender": "male", "outfit": "festive_kurta_vest", "skin": 0, "pos": Vector3(-22.25, COURT_CENTER.y, 0.85), "yaw": 82.0 },
		{ "name": "সুমাইয়া আপু", "gender": "female", "outfit": "rose_pink_anarkali", "skin": 2, "pos": Vector3(-22.35, COURT_CENTER.y, 2.95), "yaw": 90.0 },
		{ "name": "কামাল চাচা", "gender": "male", "outfit": "kolkata_shawl", "skin": 3, "pos": Vector3(-22.20, COURT_CENTER.y, 5.10), "yaw": 102.0 },
		{ "name": "তাসনিম আপু", "gender": "female", "outfit": "mint_coral_kameez", "skin": 1, "pos": Vector3(-14.85, COURT_CENTER.y, 0.35), "yaw": -105.0 },
		{ "name": "নাবিল ভাই", "gender": "male", "outfit": "sylhet_maroon_panjabi", "skin": 1, "pos": Vector3(-14.85, COURT_CENTER.y, 5.65), "yaw": -72.0 },
	]
	for idx in range(specs.size()):
		var sp: Dictionary = specs[idx]
		var npc := Node3D.new()
		npc.name = "CrowdSpectator_%d" % idx
		npc.position = sp["pos"]
		npc.rotation_degrees.y = float(sp["yaw"])
		_crowd_root.add_child(npc)

		var rig := ParaCharacterAppearance.build_character(
			npc,
			String(sp["gender"]),
			String(sp["outfit"]),
			int(sp["skin"]),
			false,
			false
		)

		var tag := Label3D.new()
		if bn_font:
			tag.font = bn_font
		tag.text = String(sp["name"])
		tag.position = Vector3(0.0, 1.88, 0.0)
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.shaded = false
		tag.font_size = 22
		tag.pixel_size = 0.0034
		tag.modulate = Color(0.95, 0.90, 0.72)
		tag.outline_size = 6
		tag.outline_modulate = Color(0.05, 0.08, 0.12)
		npc.add_child(tag)

		var bubble := Label3D.new()
		if bn_font:
			bubble.font = bn_font
		bubble.text = ""
		bubble.position = Vector3(0.0, 2.22, 0.0)
		bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		bubble.shaded = false
		bubble.no_depth_test = true
		bubble.font_size = 26
		bubble.pixel_size = 0.0038
		bubble.modulate = Color(1.0, 0.94, 0.42)
		bubble.outline_size = 7
		bubble.outline_modulate = Color(0.10, 0.06, 0.14)
		bubble.visible = false
		npc.add_child(bubble)

		_spectators.append({
			"node": npc,
			"base_y": float((sp["pos"] as Vector3).y),
			"base_yaw": deg_to_rad(float(sp["yaw"])),
			"bubble": bubble,
			"bubble_timer": 0.0,
			"phase": float(idx) * 1.15,
			"rig": rig,
		})


func _trigger_crowd_cheer(with_voice: bool) -> void:
	_crowd_cheer_timer = 2.0 if with_voice else 1.15
	var lines := [
		"শাবাশ ভাই! দারুণ খেলেছো!",
		"কী দারুণ শট হলো!",
		"চালিয়ে যাও, আজকে তুমিই জিতবে!",
		"চমৎকার! জমে গেছে খেলা!",
		"আরও জোরে মারো ভাই!",
	]
	if not _spectators.is_empty():
		var count_to_pop := 2 if with_voice else 1
		var start_i := _rng.randi_range(0, _spectators.size() - 1)
		for k in range(count_to_pop):
			var sp: Dictionary = _spectators[(start_i + k * 2) % _spectators.size()]
			var bub: Label3D = sp["bubble"]
			if is_instance_valid(bub):
				bub.text = lines[_rng.randi_range(0, lines.size() - 1)]
				bub.visible = true
				sp["bubble_timer"] = 2.1
	var sc := get_tree().current_scene
	var audio := sc.get_node_or_null("MohollaAudio") if is_instance_valid(sc) else null
	if audio and audio.has_method("play_crowd_cheer"):
		audio.play_crowd_cheer(with_voice)


func _update_cheering_crowd(delta: float) -> void:
	if _spectators.is_empty():
		return
	var cheering := (_crowd_cheer_timer > 0.0)
	if cheering:
		_crowd_cheer_timer = maxf(0.0, _crowd_cheer_timer - delta)
	var t := float(Time.get_ticks_msec()) * 0.001
	for sp in _spectators:
		var npc: Node3D = sp["node"]
		if not is_instance_valid(npc):
			continue
		var phase: float = float(sp["phase"])
		var base_y: float = float(sp["base_y"])
		if cheering:
			# Joyful sideline jumping cheer wave!
			var hop := absf(sin(t * 9.5 + phase)) * 0.24
			npc.position.y = base_y + hop
		elif is_playing:
			# Subtle excited watching bounce during active rally
			npc.position.y = base_y + absf(sin(t * 3.8 + phase)) * 0.035
		else:
			npc.position.y = lerpf(npc.position.y, base_y, clampf(delta * 8.0, 0.0, 1.0))

		# Gently turn toward the live shuttlecock while watching!
		var want_yaw: float = float(sp["base_yaw"])
		if is_playing and _shuttle_in_flight:
			var to_s := _shuttle_pos - npc.global_position
			to_s.y = 0.0
			if to_s.length_squared() > 0.25:
				want_yaw = atan2(to_s.x, to_s.z)
		npc.rotation.y = lerp_angle(npc.rotation.y, want_yaw, clampf(delta * 4.5, 0.0, 1.0))

		var bt: float = float(sp["bubble_timer"])
		if bt > 0.0:
			bt = maxf(0.0, bt - delta)
			sp["bubble_timer"] = bt
			var bub: Label3D = sp["bubble"]
			if is_instance_valid(bub):
				bub.visible = bt > 0.0
				bub.modulate.a = clampf(bt / 0.45, 0.0, 1.0)


func _make_racket(rim_color: Color) -> Node3D:
	var r := Node3D.new()
	if ResourceLoader.exists("res://models/badminton_racket.glb"):
		var r_packed := load("res://models/badminton_racket.glb") as PackedScene
		if r_packed != null:
			var rm := r_packed.instantiate() as Node3D
			rm.scale = Vector3.ONE * 1.08
			_tint_racket(rm, rim_color)
			r.add_child(rm)
			return r
	var handle := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.015
	hm.bottom_radius = 0.018
	hm.height = 0.42
	handle.mesh = hm
	handle.position = Vector3(0.0, 0.21, 0.0)
	r.add_child(handle)
	return r


func _tint_racket(node: Node, rim_col: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in range(mi.mesh.get_surface_count()):
				var bm := mi.get_active_material(si)
				if bm is StandardMaterial3D and bm.resource_name.begins_with("Racket_Frame"):
					var dup := (bm as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.albedo_color = rim_col
					mi.set_surface_override_material(si, dup)
	for c in node.get_children():
		_tint_racket(c, rim_col)


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 32
	add_child(_hud)

	_callout_lbl = Label.new()
	_callout_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_callout_lbl.offset_top = 74.0
	_callout_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_callout_lbl.add_theme_font_size_override("font_size", 26)
	_callout_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.08))
	_callout_lbl.add_theme_constant_override("outline_size", 8)
	_callout_lbl.visible = false
	_hud.add_child(_callout_lbl)

	var anchor := MarginContainer.new()
	anchor.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	anchor.grow_vertical = Control.GROW_DIRECTION_BEGIN
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_theme_constant_override("margin_bottom", 16)
	_hud.add_child(anchor)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(center)

	var panel := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.06, 0.11, 0.14, 0.90)
	s.border_color = Color(0.95, 0.74, 0.22)
	s.set_border_width_all(2)
	s.set_corner_radius_all(18)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", s)
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)

	_score_lbl = Label.new()
	_score_lbl.add_theme_font_size_override("font_size", 16)
	_score_lbl.add_theme_color_override("font_color", Color(0.95, 0.74, 0.22))
	_score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_score_lbl)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 13)
	_status_lbl.add_theme_color_override("font_color", Color(0.98, 0.95, 0.86))
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_status_lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)

	_smash_btn = _mk_btn("⚡ স্ম্যাশ [Space]", Color(0.95, 0.56, 0.14), Color(0.06, 0.07, 0.08))
	_smash_btn.pressed.connect(func() -> void: _try_player_hit("smash"))
	row.add_child(_smash_btn)

	_drop_btn = _mk_btn("🪶 ড্রপ [Q]", Color(0.10, 0.56, 0.64), Color(0.98, 0.96, 0.90))
	_drop_btn.pressed.connect(func() -> void: _try_player_hit("drop"))
	row.add_child(_drop_btn)

	_clear_btn = _mk_btn("🎯 ক্লিয়ার [E]", Color(0.14, 0.54, 0.34), Color(0.98, 0.96, 0.90))
	_clear_btn.pressed.connect(func() -> void: _try_player_hit("clear"))
	row.add_child(_clear_btn)

	_exit_btn = _mk_btn("খেলা শেষ", Color(0.76, 0.20, 0.22), Color(0.98, 0.95, 0.86))
	_exit_btn.pressed.connect(stop_match)
	row.add_child(_exit_btn)


func _refresh_hud() -> void:
	_score_lbl.text = "ব্যাডমিন্টন — আপনি: %d  |  তানভীর: %d   •   র‍্যালি: %d" % [_p_score, _ai_score, _rally_count]
	_smash_btn.text = "⚡ স্ম্যাশ [Space]"
	_drop_btn.text = "🪶 ড্রপ [Q]"
	_clear_btn.text = "🎯 ক্লিয়ার [E]"
	_exit_btn.text = "খেলা শেষ"
	if is_instance_valid(_scoreboard_3d):
		_scoreboard_3d.text = "আপনি  %d : %d  তানভীর\nর‍্যালি: %d" % [_p_score, _ai_score, _rally_count]


func _resolve_refs() -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and players[0] is ParaPlayer:
		_player = players[0]
	var cam := get_viewport().get_camera_3d()
	if cam is FollowCamera:
		_camera = cam as FollowCamera


func _play_hit_sfx() -> void:
	var scene := get_tree().current_scene
	var audio := scene.get_node_or_null("MohollaAudio") if is_instance_valid(scene) else null
	if audio and audio.has_method("play_racket_hit"):
		audio.play_racket_hit()


func _mk_btn(txt: String, bg: Color, tc: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(118, 40)
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", tc)
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.set_corner_radius_all(12)
	st.content_margin_left = 12
	st.content_margin_right = 12
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", st)
	return b

#endregion
