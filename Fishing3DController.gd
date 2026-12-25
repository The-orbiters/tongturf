class_name Fishing3DController
extends Node3D
## Live 3D Pond Fishing Controller ("বড়শি দিয়ে ৩ডি মাছ ধরা") at the Para Pond Ghat!
##
## Features:
## - Equips a 3D bamboo fishing rod, taut 3D fishing line, and red-white floating bobber on the pond water.
## - Casts out with splash rings & water SFX; a 3D fish visibly swims to the bobber and bites!
## - Tap [SPACE] / REEL NOW during the bite window to leap a 3D Bangladeshi fish
##   (রুই, কাতলা, ইলিশ, তেলাপিয়া, কৈ) right out of the pond for Taka rewards!

signal fishing_ended

enum FishState {
	IDLE_OFF,
	READY_TO_CAST,
	WAITING_BITE,
	BITE_NOW,
	CATCH_ANIM,
}

const FISH_SPECIES: Array[Dictionary] = [
	{ "bn": "রুই মাছ", "min_kg": 1.2, "max_kg": 2.8, "base_price": 115, "color": Color(0.84, 0.92, 0.96) },
	{ "bn": "কাতলা মাছ", "min_kg": 1.5, "max_kg": 3.4, "base_price": 140, "color": Color(0.72, 0.84, 0.90) },
	{ "bn": "পদ্মার ইলিশ", "min_kg": 0.9, "max_kg": 1.8, "base_price": 210, "color": Color(0.96, 0.98, 1.00) },
	{ "bn": "সোনালি তেলাপিয়া", "min_kg": 0.7, "max_kg": 1.6, "base_price": 75, "color": Color(0.96, 0.66, 0.24) },
	{ "bn": "দেশি কৈ মাছ", "min_kg": 0.5, "max_kg": 1.1, "base_price": 90, "color": Color(0.46, 0.68, 0.38) },
]

const GHAT_STAND_POS := Vector3(15.65, 0.05, 2.80)
const BUCKET_POS := Vector3(15.35, 0.05, 1.72)
const WATER_Y := -0.04

var state: FishState = FishState.IDLE_OFF
var _player: ParaPlayer
var _camera: FollowCamera
var _rng := RandomNumberGenerator.new()

# Fishing Rig & Permanent Collected Fish Bucket Nodes
var _rig_root: Node3D
var _rod_pivot: Node3D
var _bobber: Node3D
var _ripple_ring: MeshInstance3D
var _line_mesh: MeshInstance3D
var _caught_fish_node: Node3D
var _caught_fish_mat: StandardMaterial3D
var _bucket_root: Node3D
var _bucket_fish_container: Node3D
var _bucket_label: Label3D
var _session_caught: int = 0

var _bobber_pos: Vector3 = Vector3(18.8, WATER_Y, 2.4)
var _wait_timer: float = 0.0
var _bite_timer: float = 0.0
var _catch_timer: float = 0.0
var _ripple_scale: float = 0.2
var _current_fish: Dictionary = {}
var _fish_caught_count: int = 0
var _anim_t: float = 0.0

# Compact 3D Fishing HUD
var _hud: CanvasLayer
var _status_lbl: Label
var _action_btn: Button
var _exit_btn: Button
var _bite_bar: ProgressBar


func _ready() -> void:
	_rng.randomize()
	_build_3d_fishing_rig()
	_build_fishing_hud()
	_rig_root.visible = false
	_hud.visible = false


func start_fishing() -> void:
	_resolve_refs()
	_session_caught = 0
	if is_instance_valid(_player):
		_player.teleport_to(GHAT_STAND_POS)
		_player.rotation.y = PI * 0.5 # Face East (+X) directly over the sky-blue Pond!
		_player.ui_blocks_movement = true

	if is_instance_valid(_camera):
		_camera.set_custom_camera_pose(Vector3(13.6, 2.35, 5.15), Vector3(18.5, 0.20, 2.55), 50.0)

	_rig_root.visible = true
	_rig_root.position = GHAT_STAND_POS + Vector3(0.22, 1.02, 0.15)
	_bobber.visible = false
	_line_mesh.visible = false
	_ripple_ring.visible = false
	_caught_fish_node.visible = false
	_hud.visible = true
	_bite_bar.visible = false

	state = FishState.READY_TO_CAST
	_refresh_hud()


func stop_fishing() -> void:
	var quit_early := (_session_caught == 0)
	state = FishState.IDLE_OFF
	_rig_root.visible = false
	_hud.visible = false
	if is_instance_valid(_player):
		_player.ui_blocks_movement = false
	if is_instance_valid(_camera):
		_camera.clear_custom_camera_pose()
	if quit_early:
		_trigger_exit_tease("male")
	fishing_ended.emit()


func _unhandled_input(event: InputEvent) -> void:
	if state == FishState.IDLE_OFF:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_SPACE:
			_on_action_pressed()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_ESCAPE:
			stop_fishing()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if state == FishState.IDLE_OFF:
		return
	_anim_t += delta

	match state:
		FishState.READY_TO_CAST:
			_rod_pivot.rotation_degrees = Vector3(0.0, 0.0, -32.0 + sin(_anim_t * 2.2) * 3.0)
		FishState.WAITING_BITE:
			_rod_pivot.rotation_degrees = Vector3(0.0, 0.0, -52.0 + sin(_anim_t * 1.8) * 2.0)
			_bobber.global_position = _bobber_pos + Vector3(0.0, sin(_anim_t * 3.6) * 0.035, 0.0)
			_update_line_between(_get_rod_tip_world(), _bobber.global_position)
			_update_ripple(delta, false)

			_wait_timer -= delta
			if _wait_timer <= 0.0:
				_trigger_fish_bite()
		FishState.BITE_NOW:
			# Exciting rod bend & frantic bobber dunk!
			_rod_pivot.rotation_degrees = Vector3(0.0, 0.0, -68.0 + sin(_anim_t * 28.0) * 5.0)
			_bobber.global_position = _bobber_pos + Vector3(sin(_anim_t * 22.0) * 0.06, -0.11 + sin(_anim_t * 26.0) * 0.05, cos(_anim_t * 20.0) * 0.06)
			_update_line_between(_get_rod_tip_world(), _bobber.global_position)
			_update_ripple(delta, true)

			_bite_timer -= delta
			_bite_bar.value = clampf((_bite_timer / 1.95) * 100.0, 0.0, 100.0)
			if _bite_timer <= 0.0:
				state = FishState.READY_TO_CAST
				_bobber.visible = false
				_line_mesh.visible = false
				_bite_bar.visible = false
				_status_lbl.text = _t("মাছ পালিয়ে গেছে! আবার বড়শি ফেলুন!", "The fish slipped away! Cast again!")
				_refresh_hud()
		FishState.CATCH_ANIM:
			_catch_timer -= delta
			var u := clampf(1.0 - (_catch_timer / 1.35), 0.0, 1.0)
			# Leap the caught fish gracefully out of the pond directly into the Ghat Fish Bucket!
			var p_start := _bobber_pos
			var p_end := BUCKET_POS + Vector3(0.0, 0.34, 0.0)
			var fish_p := p_start.lerp(p_end, u)
			fish_p.y += sin(PI * u) * 2.05
			_caught_fish_node.global_position = fish_p
			_caught_fish_node.rotation_degrees = Vector3(sin(_anim_t * 25.0) * 18.0, _anim_t * 260.0, 0.0)
			_rod_pivot.rotation_degrees = Vector3(0.0, 0.0, lerpf(-68.0, -18.0, u))
			_update_line_between(_get_rod_tip_world(), fish_p)

			if _catch_timer <= 0.0:
				_caught_fish_node.visible = false
				_line_mesh.visible = false
				_add_fish_into_bucket(_current_fish)
				_play_splash()
				state = FishState.READY_TO_CAST
				_refresh_hud()


func _on_action_pressed() -> void:
	match state:
		FishState.READY_TO_CAST:
			_cast_line()
		FishState.WAITING_BITE:
			_status_lbl.text = _t("একটু অপেক্ষা করুন, মাছ আসছে...", "Wait a moment, fish is approaching...")
		FishState.BITE_NOW:
			_reel_in_fish()


func _cast_line() -> void:
	_bobber_pos = Vector3(_rng.randf_range(17.8, 20.6), WATER_Y, _rng.randf_range(1.2, 3.6))
	_bobber.visible = true
	_bobber.global_position = _bobber_pos
	_line_mesh.visible = true
	_ripple_ring.visible = true
	_ripple_ring.global_position = _bobber_pos + Vector3(0.0, 0.02, 0.0)
	_ripple_scale = 0.25
	_wait_timer = _rng.randf_range(1.8, 3.8)
	state = FishState.WAITING_BITE
	_play_splash()
	_refresh_hud()


func _trigger_fish_bite() -> void:
	_current_fish = FISH_SPECIES[_rng.randi_range(0, FISH_SPECIES.size() - 1)]
	_bite_timer = 1.95
	_bite_bar.visible = true
	_bite_bar.value = 100.0
	state = FishState.BITE_NOW
	_play_splash()
	_refresh_hud()


func _reel_in_fish() -> void:
	_bite_bar.visible = false
	_bobber.visible = false
	_ripple_ring.visible = false
	_caught_fish_node.visible = true
	if is_instance_valid(_caught_fish_mat) and _current_fish.has("color"):
		_caught_fish_mat.albedo_color = _current_fish["color"]
	_catch_timer = 1.35
	_fish_caught_count += 1
	_session_caught += 1
	state = FishState.CATCH_ANIM
	_play_splash()

	var gs := get_node_or_null("/root/GameState")
	var f_name: String = String(_current_fish.get("bn", "রুই মাছ"))
	var wt := snappedf(_rng.randf_range(float(_current_fish.get("min_kg", 1.0)), float(_current_fish.get("max_kg", 2.2))), 0.1)
	var base_p := int(round(float(_current_fish.get("base_price", 90)) * (0.85 + wt * 0.15)))
	if gs and gs.has_method("add_caught_fish"):
		gs.add_caught_fish(f_name, wt, base_p, _current_fish.get("color", Color.WHITE))
	if gs and gs.has_method("add_taka"):
		gs.add_taka(15, "%.1f কেজি %s বালতিতে জমা! বাজারে বিক্রি করুন!" % [wt, f_name])
	_status_lbl.text = "দারুণ! %.1f কেজি %s বালতিতে জমা (বাজার দর ~৳%d)!" % [wt, f_name, base_p]
	_action_btn.disabled = true


func _update_ripple(delta: float, fast: bool) -> void:
	_ripple_scale += delta * (1.8 if fast else 0.75)
	if _ripple_scale > 1.45:
		_ripple_scale = 0.22
	_ripple_ring.global_position = _bobber_pos + Vector3(0.0, 0.02, 0.0)
	_ripple_ring.scale = Vector3(_ripple_scale, 1.0, _ripple_scale)


func _get_rod_tip_world() -> Vector3:
	return _rod_pivot.to_global(Vector3(0.0, 2.55, 0.0))


func _update_line_between(a: Vector3, b: Vector3) -> void:
	var mid := (a + b) * 0.5
	var dist := a.distance_to(b)
	if dist < 0.02:
		return
	_line_mesh.global_position = mid
	_line_mesh.scale = Vector3(1.0, dist, 1.0)
	var dir := (b - a) / dist
	var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	var x_axis := up.cross(dir).normalized()
	var z_axis := dir.cross(x_axis).normalized()
	_line_mesh.global_transform.basis = Basis(x_axis, dir, z_axis)


func _build_3d_fishing_rig() -> void:
	_rig_root = Node3D.new()
	_rig_root.name = "Fishing3DRig"
	add_child(_rig_root)

	_rod_pivot = Node3D.new()
	_rig_root.add_child(_rod_pivot)

	# Realistic Blender 3D Bamboo Fishing Rod (with brass reel & eyelets!)
	if ResourceLoader.exists("res://models/bamboo_fishing_rod.glb"):
		var rod_packed := load("res://models/bamboo_fishing_rod.glb") as PackedScene
		if rod_packed != null:
			var rod_model := rod_packed.instantiate() as Node3D
			_rod_pivot.add_child(rod_model)
	else:
		var rod_m := CylinderMesh.new()
		rod_m.top_radius = 0.008
		rod_m.bottom_radius = 0.024
		rod_m.height = 2.60
		var rod_mi := MeshInstance3D.new()
		rod_mi.mesh = rod_m
		rod_mi.position = Vector3(0.0, 1.28, 0.0)
		_rod_pivot.add_child(rod_mi)

	# 3D Red-and-White Floating Bobber
	_bobber = Node3D.new()
	add_child(_bobber)
	var top_b := MeshInstance3D.new()
	var s1 := SphereMesh.new()
	s1.radius = 0.075
	s1.height = 0.15
	top_b.mesh = s1
	var red_m := StandardMaterial3D.new()
	red_m.albedo_color = Color(0.94, 0.16, 0.16)
	red_m.emission_enabled = true
	red_m.emission = Color(0.94, 0.22, 0.18)
	red_m.emission_energy_multiplier = 0.8
	top_b.material_override = red_m
	top_b.position = Vector3(0.0, 0.04, 0.0)
	_bobber.add_child(top_b)

	var bot_b := MeshInstance3D.new()
	bot_b.mesh = s1
	var w_m := StandardMaterial3D.new()
	w_m.albedo_color = Color(0.98, 0.98, 0.96)
	bot_b.material_override = w_m
	bot_b.position = Vector3(0.0, -0.02, 0.0)
	_bobber.add_child(bot_b)

	# Water splash ripple ring
	_ripple_ring = MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.45
	rm.bottom_radius = 0.45
	rm.height = 0.015
	rm.radial_segments = 18
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.92, 0.98, 1.0, 0.48)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ripple_ring.mesh = rm
	_ripple_ring.material_override = rmat
	add_child(_ripple_ring)

	# Taut 3D Fishing Line
	_line_mesh = MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.005
	lm.bottom_radius = 0.005
	lm.height = 1.0
	lm.radial_segments = 6
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.95, 0.95, 0.92)
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_mesh.mesh = lm
	_line_mesh.material_override = lmat
	add_child(_line_mesh)

	# Realistic Blender 3D Deshi Rui/Hilsha Fish leaping out of the pond!
	_caught_fish_node = Node3D.new()
	add_child(_caught_fish_node)
	if ResourceLoader.exists("res://models/deshi_fish_rui.glb"):
		var f_packed := load("res://models/deshi_fish_rui.glb") as PackedScene
		if f_packed != null:
			var f_model := f_packed.instantiate() as Node3D
			f_model.scale = Vector3.ONE * 1.35
			_caught_fish_node.add_child(f_model)
	else:
		_caught_fish_mat = StandardMaterial3D.new()
		_caught_fish_mat.albedo_color = Color(0.84, 0.92, 0.96)
		var fbody := MeshInstance3D.new()
		var fc := CapsuleMesh.new()
		fc.radius = 0.11
		fc.height = 0.46
		fbody.mesh = fc
		fbody.material_override = _caught_fish_mat
	# Permanent Ghat Fish Collection Bucket ("মাছের বালতি") sitting right beside the fisherman!
	_build_fish_bucket()


func _build_fish_bucket() -> void:
	_bucket_root = Node3D.new()
	_bucket_root.name = "PondFishBucket"
	_bucket_root.position = BUCKET_POS
	add_child(_bucket_root)

	var bucket_mat := StandardMaterial3D.new()
	bucket_mat.albedo_color = Color(0.14, 0.44, 0.72)
	bucket_mat.roughness = 0.55
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.86, 0.88, 0.90)
	rim_mat.roughness = 0.35
	rim_mat.metallic = 0.65
	var water_in_mat := StandardMaterial3D.new()
	water_in_mat.albedo_color = Color(0.32, 0.78, 0.98, 0.78)
	water_in_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_in_mat.roughness = 0.12

	# Tapered bucket outer body + metallic top rim + handle + water inside
	var body_mi := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.28
	bm.bottom_radius = 0.21
	bm.height = 0.44
	bm.radial_segments = 18
	body_mi.mesh = bm
	body_mi.material_override = bucket_mat
	body_mi.position = Vector3(0.0, 0.22, 0.0)
	_bucket_root.add_child(body_mi)

	var rim_mi := MeshInstance3D.new()
	var rt := TorusMesh.new()
	rt.inner_radius = 0.265
	rt.outer_radius = 0.295
	rt.rings = 20
	rt.ring_segments = 8
	rim_mi.mesh = rt
	rim_mi.material_override = rim_mat
	rim_mi.position = Vector3(0.0, 0.44, 0.0)
	_bucket_root.add_child(rim_mi)

	var water_mi := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = 0.265
	wm.bottom_radius = 0.265
	wm.height = 0.02
	wm.radial_segments = 18
	water_mi.mesh = wm
	water_mi.material_override = water_in_mat
	water_mi.position = Vector3(0.0, 0.36, 0.0)
	_bucket_root.add_child(water_mi)

	_bucket_fish_container = Node3D.new()
	_bucket_fish_container.name = "CollectedFishes"
	_bucket_root.add_child(_bucket_fish_container)

	_bucket_label = Label3D.new()
	if ResourceLoader.exists("res://fonts/KohinoorBangla.ttc"):
		_bucket_label.font = load("res://fonts/KohinoorBangla.ttc")
	_bucket_label.text = "মাছের বালতি: ০টি"
	_bucket_label.position = Vector3(0.0, 0.72, 0.0)
	_bucket_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bucket_label.shaded = false
	_bucket_label.font_size = 26
	_bucket_label.pixel_size = 0.0036
	_bucket_label.modulate = Color(0.98, 0.94, 0.62)
	_bucket_label.outline_size = 7
	_bucket_label.outline_modulate = Color(0.05, 0.08, 0.12)
	_bucket_root.add_child(_bucket_label)


func _add_fish_into_bucket(fish_info: Dictionary) -> void:
	if not is_instance_valid(_bucket_fish_container):
		return
	var idx := _bucket_fish_container.get_child_count()
	if idx < 10:
		var holder := Node3D.new()
		var ang := float(idx) * 1.15
		var rad := 0.07 if idx == 0 else 0.11
		holder.position = Vector3(cos(ang) * rad, 0.34 + float(idx / 4) * 0.045, sin(ang) * rad)
		holder.rotation_degrees = Vector3(_rng.randf_range(-18.0, 18.0), _rng.randf_range(0.0, 360.0), _rng.randf_range(-14.0, 14.0))
		_bucket_fish_container.add_child(holder)

		if ResourceLoader.exists("res://models/deshi_fish_rui.glb"):
			var fp := load("res://models/deshi_fish_rui.glb") as PackedScene
			if fp != null:
				var fm := fp.instantiate() as Node3D
				fm.scale = Vector3.ONE * 0.72
				_tint_bucket_fish(fm, fish_info.get("color", Color.WHITE))
				holder.add_child(fm)
	if is_instance_valid(_bucket_label):
		_bucket_label.text = "মাছের বালতি: %dটি" % _fish_caught_count


func _tint_bucket_fish(node: Node, col: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in range(mi.mesh.get_surface_count()):
				var bm := mi.get_active_material(si)
				if bm is StandardMaterial3D:
					var dup := (bm as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.albedo_color = col
					mi.set_surface_override_material(si, dup)
	for c in node.get_children():
		_tint_bucket_fish(c, col)


func _trigger_exit_tease(opp_gender: String) -> void:
	var scene := get_tree().current_scene
	var audio := scene.get_node_or_null("MohollaAudio") if is_instance_valid(scene) else null
	if audio and audio.has_method("play_exit_tease"):
		audio.play_exit_tease(opp_gender, "ওস্তাদ জসিম")


func _build_fishing_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 32
	add_child(_hud)

	var anchor := MarginContainer.new()
	anchor.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	anchor.grow_vertical = Control.GROW_DIRECTION_BEGIN
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_theme_constant_override("margin_bottom", 20)
	_hud.add_child(anchor)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(center)

	var panel := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.06, 0.11, 0.13, 0.90)
	s.border_color = Color(0.95, 0.74, 0.22)
	s.set_border_width_all(2)
	s.set_corner_radius_all(18)
	s.content_margin_left = 20
	s.content_margin_right = 20
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", s)
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 16)
	_status_lbl.add_theme_color_override("font_color", Color(0.98, 0.95, 0.86))
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_status_lbl)

	_bite_bar = ProgressBar.new()
	_bite_bar.custom_minimum_size = Vector2(280, 16)
	_bite_bar.show_percentage = false
	v.add_child(_bite_bar)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)

	_action_btn = _mk_btn("ছিপ ফেলুন [Space]", Color(0.95, 0.72, 0.20), Color(0.07, 0.08, 0.09))
	_action_btn.pressed.connect(_on_action_pressed)
	row.add_child(_action_btn)

	_exit_btn = _mk_btn("ফিশিং শেষ", Color(0.76, 0.20, 0.22), Color(0.98, 0.95, 0.86))
	_exit_btn.pressed.connect(stop_fishing)
	row.add_child(_exit_btn)


func _refresh_hud() -> void:
	_exit_btn.text = "মাছ ধরা শেষ"
	match state:
		FishState.READY_TO_CAST:
			_status_lbl.text = "পুকুরে বড়শি ফেলুন! (বালতিতে মাছ: %dটি)" % _fish_caught_count
			_action_btn.text = "ছিপ ফেলুন [Space]"
			_action_btn.disabled = false
		FishState.WAITING_BITE:
			_status_lbl.text = "অপেক্ষা করুন... পুকুরে মাছ বড়শির কাছে আসছে!"
			_action_btn.text = "অপেক্ষা করুন..."
			_action_btn.disabled = true
		FishState.BITE_NOW:
			_status_lbl.text = "মাছ ধরেছে!! এখনই টান দিন!!"
			_action_btn.text = "টান দিন!! [Space]"
			_action_btn.disabled = false


func _resolve_refs() -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.size() > 0 and players[0] is ParaPlayer:
		_player = players[0]
	var cam := get_viewport().get_camera_3d()
	if cam is FollowCamera:
		_camera = cam as FollowCamera


func _play_splash() -> void:
	var scene := get_tree().current_scene
	var audio := scene.get_node_or_null("MohollaAudio") if is_instance_valid(scene) else null
	if audio and audio.has_method("play_water_splash"):
		audio.play_water_splash()


func _t(bn: String, en: String) -> String:
	var gs := get_node_or_null("/root/GameState")
	return gs.tr_text(bn, en) if gs else bn


func _mk_btn(txt: String, bg: Color, tc: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(150, 44)
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", tc)
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.set_corner_radius_all(12)
	st.content_margin_left = 14
	st.content_margin_right = 14
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", st)
	return b
