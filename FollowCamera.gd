class_name FollowCamera
extends Camera3D
## Collision-safe third-person Follow Camera for narrow Bangladeshi/Indian goli
## streets in "Tong & Turf" (Godot 4.3+, Compatibility renderer).
##
## Attach directly to the scene's Camera3D node.
## - Prevents clipping through para building walls and the Tong tin roof via
##   physics raycasting (fast pull-in, smooth release).
## - Supports subtle right-mouse / right-half touch orbit and Q/E yaw nudge.
## - Transitions smoothly into a warm, intimate framing angle when the player
##   sits at the Tong bench for adda.

@export_group("Target")
## Path to ParaPlayer (CharacterBody3D). Auto-discovers the "player" group if empty.
@export var target_path: NodePath

@export_group("Goli Follow Framing")
@export var pivot_height: float = 1.48
@export var follow_distance: float = 4.35
@export var min_distance: float = 1.15
@export_range(-45.0, -5.0, 0.5) var follow_pitch_deg: float = -17.0
@export var initial_yaw_deg: float = 0.0
@export var walk_fov: float = 58.0
@export var follow_smoothness: float = 8.5
@export var zoom_in_speed: float = 18.0
@export var zoom_out_speed: float = 5.5

@export_group("Wall & Tin Roof Clipping Avoidance")
## Safety buffer kept between camera lens and walls / tin roof.
@export var collision_margin: float = 0.34
## Physics layers checked for walls & roof (default Layer 1).
@export_flags_3d_physics var collision_mask: int = 1

@export_group("Cozy Seated Adda Framing")
## Camera offset relative to the Tong bench seat anchor when seated.
@export var seated_local_offset: Vector3 = Vector3(1.65, 1.78, -2.25)
## Look-at offset relative to the seated player (frames player + Tong counter).
@export var seated_look_offset: Vector3 = Vector3(0.55, 1.15, -0.25)
@export var seated_fov: float = 46.0
@export var seat_transition_speed: float = 4.5

@export_group("Orbit Controls")
@export var orbit_sensitivity: float = 0.24
@export var key_orbit_speed_deg: float = 75.0
@export var min_pitch_deg: float = -34.0
@export var max_pitch_deg: float = -6.0

var _target: Node3D
var _player: ParaPlayer
var _yaw_deg: float = 0.0
var _pitch_deg: float = -17.0
var _current_distance: float = 4.35
var _current_look_target: Vector3 = Vector3.ZERO
var _is_seated_mode: bool = false
var _is_dressup_mode: bool = false
var _is_custom_pose: bool = false
var _custom_cam_pos: Vector3 = Vector3.ZERO
var _custom_cam_look: Vector3 = Vector3.ZERO
var _custom_cam_fov: float = 54.0
var _seat_anchor: Node3D
var _orbit_dragging: bool = false
var _orbit_touch_id: int = -1
var _ui_blocked: bool = false


func _ready() -> void:
	_yaw_deg = initial_yaw_deg
	_pitch_deg = follow_pitch_deg
	_current_distance = follow_distance
	fov = walk_fov

	call_deferred("_resolve_target")


func _resolve_target() -> void:
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node3D
	if _target == null:
		var players := get_tree().get_nodes_in_group("player")
		if players.size() > 0 and players[0] is Node3D:
			_target = players[0]

	if _target is ParaPlayer:
		_player = _target as ParaPlayer
		if not _player.sitting_state_changed.is_connected(_on_player_sitting_changed):
			_player.sitting_state_changed.connect(_on_player_sitting_changed)

	if is_instance_valid(_target):
		_current_look_target = _target.global_position + Vector3(0.0, pivot_height, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if _ui_blocked or _is_seated_mode or _is_dressup_mode or _is_custom_pose:
		_orbit_dragging = false
		_orbit_touch_id = -1
		return

	# Desktop right-mouse drag to smoothly orbit around the goli.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_orbit_dragging = event.pressed
	elif event is InputEventMouseMotion and _orbit_dragging:
		_yaw_deg -= event.relative.x * orbit_sensitivity
		_pitch_deg = clampf(_pitch_deg - event.relative.y * orbit_sensitivity * 0.7, min_pitch_deg, max_pitch_deg)

	# Mobile right-half touch drag for comfortable camera look.
	var vp_width := get_viewport().get_visible_rect().size.x
	if event is InputEventScreenTouch:
		if event.pressed and _orbit_touch_id == -1 and event.position.x >= vp_width * 0.52:
			_orbit_touch_id = event.index
		elif not event.pressed and event.index == _orbit_touch_id:
			_orbit_touch_id = -1
	elif event is InputEventScreenDrag and event.index == _orbit_touch_id:
		_yaw_deg -= event.relative.x * orbit_sensitivity * 1.15
		_pitch_deg = clampf(_pitch_deg - event.relative.y * orbit_sensitivity * 0.7, min_pitch_deg, max_pitch_deg)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_target):
		_resolve_target()
		if not is_instance_valid(_target):
			return

	_ui_blocked = _player.ui_blocks_movement if is_instance_valid(_player) else false

	if _is_custom_pose:
		_update_custom_camera(delta)
	elif _is_dressup_mode:
		_update_dressup_camera(delta)
	elif _is_seated_mode and is_instance_valid(_seat_anchor):
		_update_seated_camera(delta)
	else:
		_update_walking_camera(delta)


func _update_walking_camera(delta: float) -> void:
	# Gentle Q/E yaw nudge on desktop keyboards.
	if not _ui_blocked:
		if Input.is_physical_key_pressed(KEY_Q):
			_yaw_deg += key_orbit_speed_deg * delta
		if Input.is_physical_key_pressed(KEY_E) and not _has_active_interact_nearby():
			pass # Reserve E cleanly for interaction; allow Q/C for keyboard orbit.
		if Input.is_physical_key_pressed(KEY_C):
			_yaw_deg -= key_orbit_speed_deg * delta

	var pivot := _target.global_position + Vector3(0.0, pivot_height, 0.0)
	var orbit_basis := Basis.from_euler(Vector3(deg_to_rad(_pitch_deg), deg_to_rad(_yaw_deg), 0.0))
	var back_dir := orbit_basis.z.normalized()

	# Check wall & Tong tin roof clearance along the camera arm.
	var safe_dist := _compute_safe_distance(pivot, back_dir, follow_distance)
	var zoom_rate := zoom_in_speed if safe_dist < _current_distance else zoom_out_speed
	_current_distance = lerpf(_current_distance, safe_dist, clampf(zoom_rate * delta, 0.0, 1.0))

	var desired_pos := pivot + back_dir * _current_distance
	desired_pos = _enforce_ceiling_clearance(pivot, desired_pos)

	global_position = global_position.lerp(desired_pos, clampf(follow_smoothness * delta, 0.0, 1.0))
	_current_look_target = _current_look_target.lerp(pivot, clampf(follow_smoothness * 1.2 * delta, 0.0, 1.0))
	fov = lerpf(fov, walk_fov, clampf(seat_transition_speed * delta, 0.0, 1.0))

	if global_position.distance_squared_to(_current_look_target) > 0.001:
		look_at(_current_look_target, Vector3.UP)


func _update_seated_camera(delta: float) -> void:
	# Transform cozy framing offset relative to the bench seat orientation.
	var seat_basis := _seat_anchor.global_transform.basis
	var seat_origin := _seat_anchor.global_position
	var desired_pos := seat_origin + seat_basis * seated_local_offset
	var desired_look := seat_origin + seat_basis * seated_look_offset

	# Still protect seated framing from walls or low tin roof eaves.
	var arm_vec := desired_pos - desired_look
	var arm_len := arm_vec.length()
	if arm_len > 0.1:
		var safe_len := _compute_safe_distance(desired_look, arm_vec / arm_len, arm_len)
		desired_pos = desired_look + (arm_vec / arm_len) * safe_len

	var speed := clampf(seat_transition_speed * delta, 0.0, 1.0)
	global_position = global_position.lerp(desired_pos, speed)
	_current_look_target = _current_look_target.lerp(desired_look, speed)
	fov = lerpf(fov, seated_fov, speed)

	if global_position.distance_squared_to(_current_look_target) > 0.001:
		look_at(_current_look_target, Vector3.UP)


## Casts a center ray plus small left/right/up whisker rays to prevent clipping
## into narrow para walls and low overhanging Tong tin roofs.
func _compute_safe_distance(origin: Vector3, direction: Vector3, max_dist: float) -> float:
	var space_state := get_world_3d().direct_space_state
	if space_state == null:
		return max_dist

	var exclude: Array[RID] = []
	if _target is CollisionObject3D:
		exclude.append((_target as CollisionObject3D).get_rid())

	var right_vec := direction.cross(Vector3.UP)
	if right_vec.length_squared() < 0.001:
		right_vec = Vector3.RIGHT
	else:
		right_vec = right_vec.normalized()
	var up_vec := right_vec.cross(direction).normalized()

	# 4-point whisker pattern avoids edge-peek clipping on narrow alley corners & roofs.
	var offsets := [
		Vector3.ZERO,
		right_vec * 0.18,
		-right_vec * 0.18,
		up_vec * 0.22,
	]

	var closest_dist := max_dist
	for off in offsets:
		var query := PhysicsRayQueryParameters3D.create(
			origin + off * 0.4,
			origin + off + direction * (max_dist + collision_margin),
			collision_mask,
			exclude
		)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var hit := space_state.intersect_ray(query)
		if not hit.is_empty():
			var hit_dist := origin.distance_to(hit["position"]) - collision_margin
			closest_dist = minf(closest_dist, hit_dist)

	return clampf(closest_dist, min_distance, max_dist)


## Extra short upward probe at camera location to keep the lens below low tin roofs.
func _enforce_ceiling_clearance(pivot: Vector3, cam_pos: Vector3) -> Vector3:
	var space_state := get_world_3d().direct_space_state
	if space_state == null:
		return cam_pos

	var exclude: Array[RID] = []
	if _target is CollisionObject3D:
		exclude.append((_target as CollisionObject3D).get_rid())

	var query := PhysicsRayQueryParameters3D.create(
		Vector3(cam_pos.x, minf(pivot.y, cam_pos.y - 0.1), cam_pos.z),
		cam_pos + Vector3(0.0, collision_margin, 0.0),
		collision_mask,
		exclude
	)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var hit := space_state.intersect_ray(query)
	if not hit.is_empty():
		cam_pos.y = minf(cam_pos.y, hit["position"].y - collision_margin)
	return cam_pos


func _has_active_interact_nearby() -> bool:
	return is_instance_valid(_player) and is_instance_valid(_player.nearby_bench_anchor)


func set_custom_camera_pose(pos: Vector3, look_target: Vector3, target_fov: float = 54.0) -> void:
	_is_custom_pose = true
	_custom_cam_pos = pos
	_custom_cam_look = look_target
	_custom_cam_fov = target_fov


func clear_custom_camera_pose() -> void:
	_is_custom_pose = false


func _update_custom_camera(delta: float) -> void:
	var speed := clampf(5.5 * delta, 0.0, 1.0)
	global_position = global_position.lerp(_custom_cam_pos, speed)
	_current_look_target = _current_look_target.lerp(_custom_cam_look, speed)
	fov = lerpf(fov, _custom_cam_fov, speed)
	if global_position.distance_squared_to(_current_look_target) > 0.001:
		look_at(_current_look_target, Vector3.UP)


func set_dressup_preview(active: bool) -> void:
	_is_dressup_mode = active
	if active and is_instance_valid(_player):
		_player.rotation.y = 0.0 # Face the front-preview camera cleanly!


func _update_dressup_camera(delta: float) -> void:
	# Front-quarter portrait angle framing the player's Bangladeshi/Indian outfit + Tong behind them!
	var desired_pos := _target.global_position + Vector3(0.45, 1.28, 2.55)
	var desired_look := _target.global_position + Vector3(0.0, 0.88, 0.0)
	var speed := clampf(6.0 * delta, 0.0, 1.0)
	global_position = global_position.lerp(desired_pos, speed)
	_current_look_target = _current_look_target.lerp(desired_look, speed)
	fov = lerpf(fov, 44.0, speed)
	if global_position.distance_squared_to(_current_look_target) > 0.001:
		look_at(_current_look_target, Vector3.UP)


func _on_player_sitting_changed(sitting: bool, anchor: Node3D) -> void:
	_is_seated_mode = sitting
	_seat_anchor = anchor
