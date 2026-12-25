class_name ParaPlayer
extends CharacterBody3D
## Third-person neighborhood exploration controller for "Tong & Turf"
## (Godot 4.3+, Compatibility renderer — Web HTML5 & Android).
##
## Features:
## - Smooth camera-relative walking with WASD / Arrow keys (desktop Web)
##   and an automatic on-screen touch joystick (mobile / touch screens).
## - Stylized primitive character mesh (with walking swing & relaxed sitting pose).
## - "Sit for Adda" bench snapping with smooth transition and held tea cup.

signal sitting_state_changed(is_sitting: bool, seat_anchor: Node3D)
signal nearby_bench_changed(bench_anchor: Node3D)

enum State {
	WALKING,
	SITTING_TRANSITION,
	SEATED,
}

@export_group("Movement")
@export var walk_speed: float = 3.8
@export var acceleration: float = 12.0
@export var deceleration: float = 14.0
@export var turn_speed: float = 10.0
@export var gravity: float = 18.0

@export_group("References & Setup")
## Optional path to the active Camera3D. Auto-discovers viewport camera if left empty.
@export var camera_path: NodePath
## Automatically builds a primitive para character mesh if no VisualRoot child exists.
@export var auto_build_primitive_character: bool = true
## Automatically adds a CapsuleShape3D collider if no CollisionShape3D child exists.
@export var auto_build_collision_if_missing: bool = true

@export_group("Sit for Adda")
## Max distance to auto-detect nearby benches in the "tong_bench" group.
@export var bench_detect_radius: float = 2.0
@export var sit_transition_speed: float = 7.5
## Hold movement input for this long while seated to stand up naturally.
@export var move_to_stand_hold_time: float = 0.22

@export_group("Mobile Touch Joystick")
@export var enable_touch_joystick: bool = true
## Show the virtual joystick on desktop too (handy for testing in desktop browsers).
@export var show_joystick_on_desktop: bool = false
@export var joystick_radius: float = 64.0

var state: State = State.WALKING
var current_seat_anchor: Node3D
var nearby_bench_anchor: Node3D
var ui_blocks_movement: bool = false

# Internal sit/stand transforms
var _seat_target_pos: Vector3 = Vector3.ZERO
var _seat_target_yaw: float = 0.0
var _stand_return_pos: Vector3 = Vector3.ZERO
var _sit_pose_blend: float = 0.0
var _stand_hold_timer: float = 0.0

# Character rig references (supports both Blender GLB Skeleton/AnimationPlayer & primitive fallback)
var _visual_root: Node3D
var _is_glb_rig: bool = false
var _anim_player: AnimationPlayer
var _current_anim: String = ""
var _body_pivot: Node3D
var _head_pivot: Node3D
var _left_arm_pivot: Node3D
var _right_arm_pivot: Node3D
var _left_thigh_pivot: Node3D
var _right_thigh_pivot: Node3D
var _left_shin_pivot: Node3D
var _right_shin_pivot: Node3D
var _held_cup_node: Node3D
var _held_tea_mat: StandardMaterial3D
var _food_sim_root: Node3D
var _food_bubble: Label3D
var _food_sim_timer: float = 0.0
var _walk_cycle: float = 0.0
var _idle_time: float = 0.0

# Touch joystick state
var _touch_canvas: CanvasLayer
var _joy_base: Control
var _joy_knob: Control
var _joy_touch_id: int = -1
var _joy_origin: Vector2 = Vector2.ZERO
var _joy_vector: Vector2 = Vector2.ZERO
var _is_touch_device: bool = false


func _ready() -> void:
	add_to_group("player")
	_is_touch_device = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("android")

	if auto_build_collision_if_missing and not _has_collision_shape():
		_create_default_collision()

	if auto_build_primitive_character:
		var gs_init := get_node_or_null("/root/GameState")
		var init_gender: String = gs_init.player_gender if gs_init else "male"
		var init_outfit: String = gs_init.player_outfit_id if gs_init else "para_lungi_tee"
		apply_character_appearance(init_gender, init_outfit)

	if enable_touch_joystick:
		_build_touch_joystick_ui()

	# Sync held tea cup & live Bangladeshi/Indian dress-up from GameState.
	var gs := get_node_or_null("/root/GameState")
	if gs:
		if gs.has_signal("item_purchased"):
			gs.item_purchased.connect(_on_game_state_item_purchased)
		if gs.has_signal("appearance_changed"):
			gs.appearance_changed.connect(apply_character_appearance)


func _unhandled_input(event: InputEvent) -> void:
	# Handle touch / drag for mobile virtual joystick on the left side of the screen.
	if enable_touch_joystick and not ui_blocks_movement:
		_handle_joystick_input(event)

	if ui_blocks_movement:
		return

	# Spacebar quickly stands up when seated.
	if state != State.WALKING and event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_SPACE:
			stand_up()
			get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	_idle_time += delta
	_update_nearby_bench()

	match state:
		State.WALKING:
			_process_walking(delta)
		State.SITTING_TRANSITION:
			_process_sitting_transition(delta)
		State.SEATED:
			_process_seated(delta)

	_update_character_animation(delta)


#region Public Sit / Stand API

func is_sitting() -> bool:
	return state == State.SEATED or state == State.SITTING_TRANSITION


## Smoothly snaps the player onto a Tong bench seat anchor with a relaxed sitting pose.
func sit_at_bench(seat_anchor: Node3D) -> void:
	if not is_instance_valid(seat_anchor):
		return

	if state == State.WALKING:
		_stand_return_pos = global_position

	current_seat_anchor = seat_anchor
	_seat_target_pos = seat_anchor.global_position
	# Use the seat anchor's forward (-Z) direction as the facing direction.
	var forward := -seat_anchor.global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.001:
		forward = Vector3.FORWARD
	_seat_target_yaw = atan2(forward.x, forward.z)

	velocity = Vector3.ZERO
	_stand_hold_timer = 0.0
	state = State.SITTING_TRANSITION
	_set_collision_enabled(false)
	sitting_state_changed.emit(true, seat_anchor)


## Stands the player back up cleanly in front of the bench.
func stand_up() -> void:
	if state == State.WALKING:
		return

	var exit_pos := _stand_return_pos
	if exit_pos == Vector3.ZERO and is_instance_valid(current_seat_anchor):
		var side := current_seat_anchor.global_transform.basis.x
		side.y = 0.0
		exit_pos = current_seat_anchor.global_position + side.normalized() * 0.95
		exit_pos.y = maxf(0.10, current_seat_anchor.global_position.y)

	global_position = exit_pos
	velocity = Vector3.ZERO
	_set_collision_enabled(true)
	state = State.WALKING
	var previous_anchor := current_seat_anchor
	current_seat_anchor = null
	sitting_state_changed.emit(false, previous_anchor)


## Convenience toggle used by interaction zones or HUD buttons.
func toggle_sit_nearby() -> void:
	if is_sitting():
		stand_up()
	elif is_instance_valid(nearby_bench_anchor):
		sit_at_bench(nearby_bench_anchor)


## Teleports the player cleanly (e.g., when switching para environments).
func teleport_to(target_pos: Vector3) -> void:
	if is_sitting():
		stand_up()
	global_position = target_pos
	velocity = Vector3.ZERO

#endregion

#region Locomotion & Bench Detection

func _process_walking(delta: float) -> void:
	_sit_pose_blend = move_toward(_sit_pose_blend, 0.0, delta * 6.5)

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	var input_vec := Vector2.ZERO if ui_blocks_movement else _get_movement_input()
	var move_dir := _camera_relative_direction(input_vec)

	var target_vel := move_dir * walk_speed
	var rate := acceleration if move_dir.length_squared() > 0.001 else deceleration
	velocity.x = move_toward(velocity.x, target_vel.x, rate * delta)
	velocity.z = move_toward(velocity.z, target_vel.z, rate * delta)

	move_and_slide()

	# Smoothly rotate visual mesh toward travel direction.
	var horiz_vel := Vector2(velocity.x, velocity.z)
	if horiz_vel.length() > 0.12:
		var target_yaw := atan2(velocity.x, velocity.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0))


func _process_sitting_transition(delta: float) -> void:
	var weight := clampf(sit_transition_speed * delta, 0.0, 1.0)
	global_position = global_position.lerp(_seat_target_pos, weight)
	rotation.y = lerp_angle(rotation.y, _seat_target_yaw, weight)
	_sit_pose_blend = move_toward(_sit_pose_blend, 1.0, delta * 5.0)

	if global_position.distance_to(_seat_target_pos) < 0.03 and _sit_pose_blend > 0.96:
		global_position = _seat_target_pos
		rotation.y = _seat_target_yaw
		_sit_pose_blend = 1.0
		state = State.SEATED


func _process_seated(delta: float) -> void:
	_sit_pose_blend = 1.0
	if ui_blocks_movement:
		_stand_hold_timer = 0.0
		return

	# Holding movement input briefly stands the player back up intuitively.
	var move_input := _get_movement_input()
	if move_input.length() > 0.45:
		_stand_hold_timer += delta
		if _stand_hold_timer >= move_to_stand_hold_time:
			stand_up()
	else:
		_stand_hold_timer = 0.0


func _get_movement_input() -> Vector2:
	var x := 0.0
	var y := 0.0

	# Works out-of-the-box without requiring custom InputMap entries.
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		x += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		x -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		y += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		y -= 1.0

	# Also honor custom InputMap actions if the project defines them.
	if InputMap.has_action("move_right") and Input.is_action_pressed("move_right"):
		x += 1.0
	if InputMap.has_action("move_left") and Input.is_action_pressed("move_left"):
		x -= 1.0
	if InputMap.has_action("move_back") and Input.is_action_pressed("move_back"):
		y += 1.0
	if InputMap.has_action("move_forward") and Input.is_action_pressed("move_forward"):
		y -= 1.0

	var combined := Vector2(x, y) + _joy_vector
	if combined.length() > 1.0:
		combined = combined.normalized()
	return combined


func _camera_relative_direction(input_vec: Vector2) -> Vector3:
	if input_vec.length_squared() < 0.001:
		return Vector3.ZERO

	var cam := _resolve_camera()
	if not is_instance_valid(cam):
		return Vector3(input_vec.x, 0.0, input_vec.y).normalized()

	var cam_basis := cam.global_transform.basis
	var forward := -cam_basis.z
	forward.y = 0.0
	forward = forward.normalized() if forward.length_squared() > 0.001 else Vector3.FORWARD

	var right := cam_basis.x
	right.y = 0.0
	right = right.normalized() if right.length_squared() > 0.001 else Vector3.RIGHT

	var dir := (right * input_vec.x) - (forward * input_vec.y)
	return dir.normalized() if dir.length_squared() > 0.001 else Vector3.ZERO


func _resolve_camera() -> Camera3D:
	if not camera_path.is_empty():
		var cam := get_node_or_null(camera_path) as Camera3D
		if is_instance_valid(cam):
			return cam
	return get_viewport().get_camera_3d()


func _update_nearby_bench() -> void:
	if is_sitting():
		return
	var best_bench: Node3D = null
	var best_dist := bench_detect_radius
	for node in get_tree().get_nodes_in_group("tong_bench"):
		if node is Node3D:
			var dist := global_position.distance_to(node.global_position)
			if dist < best_dist:
				best_dist = dist
				best_bench = node

	if best_bench != nearby_bench_anchor:
		nearby_bench_anchor = best_bench
		nearby_bench_changed.emit(nearby_bench_anchor)

#endregion

#region Stylized Primitive Character & Procedural Pose Animation

func _has_collision_shape() -> bool:
	for child in get_children():
		if child is CollisionShape3D:
			return true
	return false


func _create_default_collision() -> void:
	var col := CollisionShape3D.new()
	col.name = "PlayerCollision"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.30
	capsule.height = 1.68
	col.shape = capsule
	col.position = Vector3(0.0, 0.84, 0.0)
	add_child(col)


func _set_collision_enabled(enabled: bool) -> void:
	for child in get_children():
		if child is CollisionShape3D:
			child.disabled = not enabled


## Rebuilds the 3D character visual live for Male/Female Bangladeshi & Indian dress-up.
func apply_character_appearance(gender: String, outfit_id: String) -> void:
	var had_cup := is_instance_valid(_held_cup_node) and _held_cup_node.visible
	var prev_tea_col := _held_tea_mat.albedo_color if is_instance_valid(_held_tea_mat) else Color(0.68, 0.43, 0.23)

	var old_visual := get_node_or_null("VisualRoot")
	if is_instance_valid(old_visual):
		remove_child(old_visual)
		old_visual.queue_free()

	var rig := ParaCharacterAppearance.build_character(self, gender, outfit_id, 0, true)
	_is_glb_rig = bool(rig.get("is_glb", false))
	_anim_player = rig.get("anim_player", null) as AnimationPlayer
	_current_anim = ""
	_visual_root = rig["visual_root"]
	_body_pivot = rig["body_pivot"]
	_head_pivot = rig["head_pivot"]
	_left_arm_pivot = rig["left_arm"]
	_right_arm_pivot = rig["right_arm"]
	_left_thigh_pivot = rig["left_thigh"]
	_right_thigh_pivot = rig["right_thigh"]
	_left_shin_pivot = rig["left_shin"]
	_right_shin_pivot = rig["right_shin"]
	_held_cup_node = rig["held_cup"]
	_held_tea_mat = rig["held_tea_mat"]

	if is_instance_valid(_held_cup_node):
		_held_cup_node.visible = had_cup
	if is_instance_valid(_held_tea_mat):
		_held_tea_mat.albedo_color = prev_tea_col

	# Floating food enjoyment reaction bubble above player
	if not is_instance_valid(_food_bubble):
		_food_bubble = Label3D.new()
		_food_bubble.name = "FoodReactionBubble"
		if ResourceLoader.exists("res://fonts/KohinoorBangla.ttc"):
			_food_bubble.font = load("res://fonts/KohinoorBangla.ttc")
		_food_bubble.position = Vector3(0.0, 2.08, 0.0)
		_food_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_food_bubble.shaded = false
		_food_bubble.no_depth_test = true
		_food_bubble.font_size = 26
		_food_bubble.pixel_size = 0.0038
		_food_bubble.modulate = Color(1.0, 0.94, 0.56)
		_food_bubble.outline_size = 8
		_food_bubble.outline_modulate = Color(0.06, 0.09, 0.12)
		_food_bubble.visible = false
		add_child(_food_bubble)


## Turns the player smoothly toward the camera (great during character selection & dress-up).
func face_camera_preview() -> void:
	var cam := _resolve_camera()
	if not is_instance_valid(cam):
		return
	var to_cam := cam.global_position - global_position
	to_cam.y = 0.0
	if to_cam.length_squared() > 0.01:
		rotation.y = atan2(to_cam.x, to_cam.z)


func _update_character_animation(delta: float) -> void:
	# Animate live sipping/eating motion on active 3D ordered food prop!
	if _food_sim_timer > 0.0:
		_food_sim_timer = maxf(0.0, _food_sim_timer - delta)
		if is_instance_valid(_food_sim_root):
			var sip := sin(_idle_time * 5.2) * 0.045
			_food_sim_root.position.y = 0.24 + maxf(0.0, sip)
		if is_instance_valid(_food_bubble):
			_food_bubble.visible = _food_sim_timer > 0.0
			_food_bubble.modulate.a = clampf(_food_sim_timer / 0.8, 0.0, 1.0)
			_food_bubble.position.y = 2.08 + sin(_idle_time * 3.0) * 0.04
		if _food_sim_timer <= 0.0 and is_instance_valid(_food_sim_root):
			_food_sim_root.queue_free()
			_food_sim_root = null

	if _is_glb_rig and is_instance_valid(_anim_player):
		var horiz_spd := Vector2(velocity.x, velocity.z).length()
		var target_anim := "Idle"
		if _sit_pose_blend > 0.35 or is_sitting():
			target_anim = "Sit"
		elif horiz_spd > 0.22:
			target_anim = "Walk"

		if target_anim != _current_anim and _anim_player.has_animation(target_anim):
			_anim_player.play(target_anim, 0.18)
			_current_anim = target_anim
		if target_anim == "Walk":
			_anim_player.speed_scale = clampf(horiz_spd / 2.6, 0.75, 1.55)
		else:
			_anim_player.speed_scale = 1.0
		return

	if not is_instance_valid(_body_pivot) or not is_instance_valid(_left_thigh_pivot):
		return

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var walk_factor := clampf(horiz_speed / maxf(walk_speed, 0.1), 0.0, 1.0) * (1.0 - _sit_pose_blend)
	if walk_factor > 0.05:
		_walk_cycle += delta * 9.5 * walk_factor
	else:
		_walk_cycle = lerpf(_walk_cycle, 0.0, delta * 8.0)

	var swing := sin(_walk_cycle) * 0.58 * walk_factor
	var bob := absf(sin(_walk_cycle)) * 0.04 * walk_factor

	# Walking pose targets
	var walk_thigh_l := swing
	var walk_thigh_r := -swing
	var walk_shin_l := maxf(0.0, -swing) * 0.55
	var walk_shin_r := maxf(0.0, swing) * 0.55
	var walk_arm_l := -swing * 0.85
	var walk_arm_r := swing * 0.85
	if is_instance_valid(_held_cup_node) and _held_cup_node.visible:
		walk_arm_r = -0.78 # Hold tea cup steady while walking!

	# Relaxed "Adda" sitting pose targets
	var sway := sin(_idle_time * 1.4) * 0.035
	var sit_thigh_l := -1.42 # Thighs forward on bench
	var sit_thigh_r := -1.36
	var sit_shin_l := 1.42 # Shins hanging down
	var sit_shin_r := 1.38
	var sit_arm_l := -0.42
	var sit_arm_r := -0.95 if (is_instance_valid(_held_cup_node) and _held_cup_node.visible) else -0.35

	var b := _sit_pose_blend
	# Lower hips slightly onto the bench plank when seated
	var hip_y := lerpf(0.86 + bob, 0.44, b)
	_body_pivot.position.y = hip_y
	_left_thigh_pivot.position.y = hip_y
	_right_thigh_pivot.position.y = hip_y

	_body_pivot.rotation.x = lerpf(0.04 * walk_factor, -0.10 + sway, b)
	_head_pivot.rotation.y = sin(_idle_time * 0.7) * 0.14 * b

	_left_thigh_pivot.rotation.x = lerpf(walk_thigh_l, sit_thigh_l, b)
	_right_thigh_pivot.rotation.x = lerpf(walk_thigh_r, sit_thigh_r, b)
	_left_thigh_pivot.rotation.z = lerpf(0.0, -0.08, b)
	_right_thigh_pivot.rotation.z = lerpf(0.0, 0.10, b)

	_left_shin_pivot.rotation.x = lerpf(walk_shin_l, sit_shin_l, b)
	_right_shin_pivot.rotation.x = lerpf(walk_shin_r, sit_shin_r, b)

	_left_arm_pivot.rotation.x = lerpf(walk_arm_l, sit_arm_l, b)
	_right_arm_pivot.rotation.x = lerpf(walk_arm_r, sit_arm_r + sway * 1.5, b)
	_left_arm_pivot.rotation.z = lerpf(0.06, -0.16, b)
	_right_arm_pivot.rotation.z = lerpf(-0.06, 0.12, b)


func _on_game_state_item_purchased(item_id: String, item_data: Dictionary, _count: int) -> void:
	play_food_order_simulation(item_id, item_data)


## Spawns a rich interactive 3D food/drink prop in the player's hand with steam/straws/snacks + reaction!
func play_food_order_simulation(item_id: String, item_data: Dictionary = {}) -> void:
	if is_instance_valid(_held_cup_node):
		_held_cup_node.visible = false
	if is_instance_valid(_food_sim_root):
		_food_sim_root.queue_free()
		_food_sim_root = null

	var hand_parent: Node3D = _held_cup_node.get_parent() as Node3D if is_instance_valid(_held_cup_node) else self
	_food_sim_root = Node3D.new()
	_food_sim_root.name = "OrderedFoodProp"
	_food_sim_root.position = Vector3(0.0, 0.24, 0.05) if hand_parent is BoneAttachment3D else Vector3(0.28, 0.92, 0.18)
	hand_parent.add_child(_food_sim_root)

	var reaction_txt := "আহ! দারুণ স্বাদ!"
	match item_id:
		"dudh_cha", "lal_cha", "malai_cha":
			var cup_col: Color = item_data.get("cup_color", Color(0.68, 0.43, 0.23))
			_add_cyl(_food_sim_root, 0.044, 0.030, 0.082, Vector3.ZERO, _make_mat(Color(0.72, 0.36, 0.22), 0.82))
			_add_cyl(_food_sim_root, 0.038, 0.036, 0.016, Vector3(0.0, 0.032, 0.0), _make_mat(cup_col, 0.22))
			_add_food_steam(_food_sim_root, Vector3(0.0, 0.055, 0.0))
			reaction_txt = "আহ! গরম চায়ের চুমুকে প্রাণ জুড়িয়ে গেল!"
		"mango_juice":
			var glass_m := StandardMaterial3D.new()
			glass_m.albedo_color = Color(0.92, 0.97, 1.0, 0.45)
			glass_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass_m.roughness = 0.12
			_add_cyl(_food_sim_root, 0.040, 0.032, 0.135, Vector3(0.0, 0.02, 0.0), glass_m)
			_add_cyl(_food_sim_root, 0.035, 0.028, 0.105, Vector3(0.0, 0.015, 0.0), _make_mat(Color(0.98, 0.68, 0.12), 0.22))
			# Cute green drinking straw + ice cube!
			var straw := _add_cyl(_food_sim_root, 0.005, 0.005, 0.17, Vector3(0.015, 0.055, 0.0), _make_mat(Color(0.14, 0.72, 0.32), 0.45))
			straw.rotation_degrees.z = -16.0
			_add_box(_food_sim_root, Vector3(0.024, 0.024, 0.024), Vector3(-0.008, 0.068, 0.0), glass_m)
			reaction_txt = "উফ! ঠান্ডা দেশি আমের জুস দারুণ!"
		"singara":
			# Steel plate + 2 crispy golden triangular Singaras + green chili!
			_add_cyl(_food_sim_root, 0.095, 0.080, 0.014, Vector3.ZERO, _make_mat(Color(0.76, 0.78, 0.80), 0.35))
			var sg_m := _make_mat(Color(0.78, 0.48, 0.16), 0.72)
			_add_cyl(_food_sim_root, 0.004, 0.042, 0.056, Vector3(-0.028, 0.034, 0.01), sg_m)
			_add_cyl(_food_sim_root, 0.004, 0.042, 0.056, Vector3(0.032, 0.034, -0.01), sg_m)
			_add_cyl(_food_sim_root, 0.006, 0.004, 0.055, Vector3(0.0, 0.016, 0.045), _make_mat(Color(0.14, 0.62, 0.18), 0.5))
			_add_food_steam(_food_sim_root, Vector3(0.0, 0.065, 0.0))
			reaction_txt = "মচমচে গরম সিঙ্গারা একদম জমে গেছে!"
		"bbq_kabab":
			# Sizzling Rooftop BBQ Kabab Skewer!
			var sk := _add_cyl(_food_sim_root, 0.005, 0.005, 0.34, Vector3(0.0, 0.12, 0.0), _make_mat(Color(0.84, 0.86, 0.88), 0.3))
			sk.rotation_degrees.x = 22.0
			var kb_m := _make_mat(Color(0.56, 0.20, 0.08), 0.48)
			for ky in [0.08, 0.14, 0.20]:
				_add_sphere(_food_sim_root, 0.030, Vector3(0.0, ky, 0.02), kb_m)
			_add_food_steam(_food_sim_root, Vector3(0.0, 0.22, 0.02))
			reaction_txt = "আহ! ছাদের গরম বারবিকিউ কাবাব অসাধারণ!"
		"firework_rocket", "firework_star", "firework_grand":
			# Festive bundle of colorful sky rockets & bamboo sticks!
			var fw_cols := [
				item_data.get("cup_color", Color(0.95, 0.25, 0.22)),
				Color(0.98, 0.78, 0.16),
				Color(0.22, 0.78, 0.96),
			]
			var fw_offs := [Vector3(-0.025, 0.10, 0.0), Vector3(0.025, 0.12, 0.015), Vector3(0.0, 0.14, -0.022)]
			for fi in range(3):
				var f_mat := _make_mat(fw_cols[fi], 0.45)
				_add_cyl(_food_sim_root, 0.016, 0.016, 0.14, fw_offs[fi], f_mat)
				_add_cyl(_food_sim_root, 0.002, 0.018, 0.045, fw_offs[fi] + Vector3(0.0, 0.092, 0.0), _make_mat(Color(0.98, 0.82, 0.18), 0.35))
				_add_cyl(_food_sim_root, 0.004, 0.004, 0.18, fw_offs[fi] - Vector3(0.0, 0.12, 0.0), _make_mat(Color(0.68, 0.54, 0.30), 0.85))
			reaction_txt = "দারুণ! ছাদে গিয়ে আকাশে আতশবাজি ওড়াবো!"
		_:
			# Chanachur / Biscuit snack bowl!
			_add_cyl(_food_sim_root, 0.072, 0.050, 0.055, Vector3.ZERO, _make_mat(Color(0.84, 0.20, 0.22), 0.55))
			_add_sphere(_food_sim_root, 0.058, Vector3(0.0, 0.025, 0.0), _make_mat(item_data.get("cup_color", Color(0.90, 0.54, 0.16)), 0.8))
			reaction_txt = "আড্ডার সাথে ঝাল-মিষ্টি নাশতা দারুণ!"

	_food_sim_timer = 6.5
	if is_instance_valid(_food_bubble):
		_food_bubble.text = reaction_txt
		_food_bubble.visible = true


func _add_food_steam(parent: Node3D, pos: Vector3) -> void:
	var st := CPUParticles3D.new()
	st.position = pos
	st.emitting = true
	st.amount = 10
	st.lifetime = 1.2
	st.direction = Vector3(0.0, 1.0, 0.0)
	st.spread = 24.0
	st.gravity = Vector3(0.0, 0.22, 0.0)
	st.initial_velocity_min = 0.08
	st.initial_velocity_max = 0.16
	var sm := SphereMesh.new()
	sm.radius = 0.018
	sm.height = 0.036
	sm.radial_segments = 6
	sm.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_color = Color(0.96, 0.97, 0.98, 0.42)
	sm.material = mat
	st.mesh = sm
	parent.add_child(st)

#endregion

#region Lightweight On-Screen Touch Joystick

func _build_touch_joystick_ui() -> void:
	_touch_canvas = CanvasLayer.new()
	_touch_canvas.name = "MobileJoystickLayer"
	_touch_canvas.layer = 15
	add_child(_touch_canvas)

	_joy_base = Panel.new()
	_joy_base.name = "JoystickBase"
	_joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_base.custom_minimum_size = Vector2(joystick_radius * 2.0, joystick_radius * 2.0)
	_joy_base.size = Vector2(joystick_radius * 2.0, joystick_radius * 2.0)
	_joy_base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joy_base.offset_left = 28.0
	_joy_base.offset_bottom = -28.0
	_joy_base.offset_top = -28.0 - joystick_radius * 2.0
	_joy_base.offset_right = 28.0 + joystick_radius * 2.0

	var base_style := StyleBoxFlat.new()
	base_style.bg_color = Color(0.08, 0.12, 0.14, 0.34)
	base_style.border_color = Color(1.0, 0.85, 0.55, 0.55)
	base_style.set_border_width_all(2)
	base_style.set_corner_radius_all(int(joystick_radius))
	_joy_base.add_theme_stylebox_override("panel", base_style)
	_touch_canvas.add_child(_joy_base)

	var knob_r := joystick_radius * 0.42
	_joy_knob = Panel.new()
	_joy_knob.name = "JoystickKnob"
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_knob.size = Vector2(knob_r * 2.0, knob_r * 2.0)
	_joy_knob.position = Vector2(joystick_radius - knob_r, joystick_radius - knob_r)

	var knob_style := StyleBoxFlat.new()
	knob_style.bg_color = Color(1.0, 0.78, 0.36, 0.78)
	knob_style.set_corner_radius_all(int(knob_r))
	_joy_knob.add_theme_stylebox_override("panel", knob_style)
	_joy_base.add_child(_joy_knob)

	_joy_base.visible = _is_touch_device or show_joystick_on_desktop


func _handle_joystick_input(event: InputEvent) -> void:
	var vp_size := get_viewport().get_visible_rect().size

	if event is InputEventScreenTouch:
		_is_touch_device = true
		if is_instance_valid(_joy_base):
			_joy_base.visible = true

		if event.pressed and _joy_touch_id == -1 and event.position.x < vp_size.x * 0.48:
			_joy_touch_id = event.index
			_joy_origin = event.position
			_joy_vector = Vector2.ZERO
			_move_joystick_visual(event.position, Vector2.ZERO)
		elif not event.pressed and event.index == _joy_touch_id:
			_reset_joystick()

	elif event is InputEventScreenDrag and event.index == _joy_touch_id:
		var delta_vec: Vector2 = event.position - _joy_origin
		var clamped := delta_vec.limit_length(joystick_radius)
		_joy_vector = clamped / maxf(joystick_radius, 1.0)
		_move_joystick_visual(_joy_origin, clamped)


func _move_joystick_visual(center_pos: Vector2, offset: Vector2) -> void:
	if not is_instance_valid(_joy_base) or not is_instance_valid(_joy_knob):
		return
	_joy_base.global_position = center_pos - Vector2(joystick_radius, joystick_radius)
	var knob_half := _joy_knob.size * 0.5
	_joy_knob.position = Vector2(joystick_radius, joystick_radius) + offset - knob_half


func _reset_joystick() -> void:
	_joy_touch_id = -1
	_joy_vector = Vector2.ZERO
	if is_instance_valid(_joy_knob):
		_joy_knob.position = Vector2(joystick_radius, joystick_radius) - _joy_knob.size * 0.5

#endregion

#region Primitive Mesh Helpers

func _make_mat(color: Color, roughness: float = 0.8) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	return mat


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, top_r: float, bottom_r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bottom_r
	m.height = h
	m.radial_segments = 10
	m.rings = 1
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _add_sphere(parent: Node3D, radius: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 10
	m.rings = 6
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

#endregion
