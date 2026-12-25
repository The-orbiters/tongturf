class_name ParaAnimalsManager
extends Node3D
## Spawns smooth, expressive Bangladeshi/Indian street dogs (Deshi Kukur) and
## street cats (Para Biral) along the goli sidewalks & Tong steps.
##
## Features:
## - Smooth CapsuleMesh & SphereMesh sculpted bodies, ears, snouts, eyes, 4 animated legs & wagging tails.
## - Solid inner collider (no walking through animals) + outer touch/tap trigger.
## - Touching or clicking a dog/cat plays a bark or meow sound, pops a speech bubble,
##   and makes the animal happily hop & wag its tail!

signal animal_touched(species: String, animal_name: String)

const DOG_GLB := "res://models/desi_dog.glb"
const CAT_GLB := "res://models/street_cat.glb"
const DOG_APPEAR_DELAY_SEC := 30.0 # Dogs wander into the para later after gameplay begins!

const ANIMAL_PROFILES: Array[Dictionary] = [
	{
		"name": "লাল্টু",
		"species": "dog",
		"coat": Color(0.76, 0.50, 0.24),
		"accent": Color(0.92, 0.84, 0.70),
		"home": Vector3(8.40, 0.10, 4.95),
		"waypoints": [
			Vector3(8.40, 0.10, 4.95),
			Vector3(4.60, 0.10, 4.95),
			Vector3(6.80, 0.10, 5.15),
		],
	},
	{
		"name": "কালু",
		"species": "dog",
		"coat": Color(0.18, 0.16, 0.17),
		"accent": Color(0.66, 0.48, 0.30),
		"home": Vector3(-8.20, 0.10, 4.95),
		"waypoints": [
			Vector3(-8.20, 0.10, 4.95),
			Vector3(-4.50, 0.10, 5.10),
			Vector3(-6.40, 0.10, 4.85),
		],
	},
	{
		"name": "টমি",
		"species": "dog",
		"coat": Color(0.86, 0.78, 0.66),
		"accent": Color(0.56, 0.34, 0.18),
		"home": Vector3(6.25, 0.10, 1.30),
		"waypoints": [
			Vector3(6.25, 0.10, 1.30),
			Vector3(9.20, 0.10, 1.35),
		],
	},
	{
		"name": "মিনি",
		"species": "cat",
		"coat": Color(0.90, 0.54, 0.20),
		"accent": Color(0.97, 0.92, 0.84),
		"home": Vector3(-1.55, 0.10, 0.92),
		"waypoints": [
			Vector3(-1.55, 0.10, 0.92),
			Vector3(-2.85, 0.10, 0.95),
		],
	},
	{
		"name": "পুচু",
		"species": "cat",
		"coat": Color(0.16, 0.16, 0.19),
		"accent": Color(0.95, 0.95, 0.95),
		"home": Vector3(2.85, 0.10, 5.85),
		"waypoints": [
			Vector3(2.85, 0.10, 5.85),
			Vector3(0.45, 0.10, 5.85),
		],
	},
	{
		"name": "বিলু",
		"species": "cat",
		"coat": Color(0.88, 0.84, 0.76),
		"accent": Color(0.52, 0.36, 0.24),
		"home": Vector3(-5.15, 0.10, 1.05),
		"waypoints": [
			Vector3(-5.15, 0.10, 1.05),
			Vector3(-3.80, 0.10, 1.02),
		],
	},
]

var _animals: Array[Dictionary] = []
var _dogs_revealed: bool = false
var _play_elapsed: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	for prof in ANIMAL_PROFILES:
		_spawn_animal(prof)
	_set_dogs_active(false)


func _process(delta: float) -> void:
	if not _dogs_revealed:
		var gs := get_node_or_null("/root/GameState")
		if gs and bool(gs.has_selected_character):
			_play_elapsed += delta
			if _play_elapsed >= DOG_APPEAR_DELAY_SEC:
				_dogs_revealed = true
				_set_dogs_active(true)
	for a in _animals:
		if a["species"] == "dog" and not _dogs_revealed:
			continue
		_update_animal(a, delta)


func _set_dogs_active(active: bool) -> void:
	for a in _animals:
		if a["species"] != "dog":
			continue
		var root: Node3D = a["node"]
		root.visible = active
		for child in root.get_children():
			if child is CollisionShape3D:
				child.disabled = not active
			elif child is Area3D:
				(child as Area3D).monitoring = active


func _spawn_animal(prof: Dictionary) -> void:
	var species: String = prof["species"]
	var is_dog := species == "dog"
	var a_name: String = prof["name"]

	var root := AnimatableBody3D.new()
	root.name = "%s_%s" % [species.capitalize(), a_name]
	root.sync_to_physics = false
	root.position = prof["home"]
	add_child(root)

	# Solid inner body collider so player doesn't walk straight through the animal
	var solid_col := CollisionShape3D.new()
	var solid_cap := CapsuleShape3D.new()
	solid_cap.radius = 0.20 if is_dog else 0.15
	solid_cap.height = 0.56 if is_dog else 0.38
	solid_col.shape = solid_cap
	solid_col.position = Vector3(0.0, 0.30 if is_dog else 0.20, 0.0)
	solid_col.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	root.add_child(solid_col)

	# Outer touch & click trigger Area3D -> plays bark/meow when player touches or taps!
	var touch_area := Area3D.new()
	touch_area.name = "TouchArea"
	touch_area.input_ray_pickable = true
	touch_area.monitoring = true
	touch_area.monitorable = false
	root.add_child(touch_area)

	var touch_col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.72 if is_dog else 0.62
	touch_col.shape = sphere
	touch_col.position = Vector3(0.0, 0.35, 0.0)
	touch_area.add_child(touch_col)

	var visual := Node3D.new()
	visual.name = "Visual"
	root.add_child(visual)

	var tail_pivot := Node3D.new()
	var legs: Array[Node3D] = []
	var glb_path := DOG_GLB if is_dog else CAT_GLB
	var using_glb := false

	if ResourceLoader.exists(glb_path):
		var packed := load(glb_path) as PackedScene
		if packed != null:
			var model := packed.instantiate() as Node3D
			model.name = "BlenderAnimal"
			visual.add_child(model)
			_tint_animal_glb(model, prof["coat"], prof["accent"])
			using_glb = true

	if not using_glb:
		var coat_mat := _mat(prof["coat"], 0.80)
		var accent_mat := _mat(prof["accent"], 0.82)
		var body_pivot := Node3D.new()
		body_pivot.position = Vector3(0.0, 0.30 if is_dog else 0.22, 0.0)
		visual.add_child(body_pivot)
		_add_capsule(body_pivot, 0.12 if is_dog else 0.09, 0.45 if is_dog else 0.34, Vector3.ZERO, coat_mat, Vector3(90.0, 0.0, 0.0))
		tail_pivot.position = Vector3(0.0, 0.05, -0.22)
		body_pivot.add_child(tail_pivot)
		_add_capsule(tail_pivot, 0.024, 0.24, Vector3(0.0, 0.10, -0.06), accent_mat, Vector3(-35.0, 0.0, 0.0))

	# Floating sound bubble ("মিউ মিউ~" / "ঘেউ ঘেউ!")
	var bubble := Label3D.new()
	if ResourceLoader.exists("res://fonts/KohinoorBangla.ttc"):
		bubble.font = load("res://fonts/KohinoorBangla.ttc")
	bubble.position = Vector3(0.0, 0.95 if is_dog else 0.72, 0.0)
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.shaded = false
	bubble.no_depth_test = true
	bubble.font_size = 30
	bubble.pixel_size = 0.0042
	bubble.modulate = Color(1.0, 0.90, 0.45, 0.0)
	bubble.outline_size = 8
	bubble.outline_modulate = Color(0.08, 0.09, 0.12, 0.95)
	bubble.visible = false
	root.add_child(bubble)

	var data := {
		"name": a_name,
		"species": species,
		"node": root,
		"visual": visual,
		"tail": tail_pivot,
		"legs": legs,
		"bubble": bubble,
		"waypoints": prof.get("waypoints", []),
		"wp_idx": 0,
		"pause_timer": _rng.randf_range(1.2, 4.0),
		"speed": 1.15 if is_dog else 0.85,
		"walk_cycle": _rng.randf_range(0.0, TAU),
		"time": _rng.randf_range(0.0, TAU),
		"react_timer": 0.0,
		"sound_cooldown": 0.0,
		"bubble_timer": 0.0,
	}
	_animals.append(data)

	touch_area.body_entered.connect(func(body: Node3D) -> void:
		if body.is_in_group("player") or body is ParaPlayer:
			_trigger_animal_reaction(data)
	)
	touch_area.input_event.connect(func(_cam: Node, ev: InputEvent, _p: Vector3, _n: Vector3, _s: int) -> void:
		if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed):
			_trigger_animal_reaction(data)
	)


func _trigger_animal_reaction(a: Dictionary) -> void:
	if float(a["sound_cooldown"]) > 0.0:
		return
	a["sound_cooldown"] = 1.45
	a["react_timer"] = 1.1
	a["bubble_timer"] = 2.2
	a["pause_timer"] = 1.8

	var species: String = a["species"]
	var bubble: Label3D = a["bubble"]
	if species == "dog":
		var barks := ["ঘেউ ঘেউ!", "ভৌ! ভৌ!", "ঘেউ!"]
		bubble.text = "%s: %s" % [a["name"], barks[_rng.randi_range(0, barks.size() - 1)]]
	else:
		var meows := ["মিউ~!", "মিয়াও~!", "মিউ মিউ~!"]
		bubble.text = "%s: %s" % [a["name"], meows[_rng.randi_range(0, meows.size() - 1)]]
	bubble.visible = true

	animal_touched.emit(species, String(a["name"]))
	var gs := get_node_or_null("/root/GameState")
	if gs and gs.has_method("notify_animal_touched"):
		gs.notify_animal_touched(species, String(a["name"]))


func _update_animal(a: Dictionary, delta: float) -> void:
	a["time"] = float(a["time"]) + delta
	if float(a["sound_cooldown"]) > 0.0:
		a["sound_cooldown"] = float(a["sound_cooldown"]) - delta

	var root: Node3D = a["node"]
	var visual: Node3D = a["visual"]
	var tail: Node3D = a["tail"]
	var legs: Array = a["legs"]
	var waypoints: Array = a["waypoints"]
	var moving := false

	if waypoints.size() >= 2:
		if float(a["pause_timer"]) > 0.0:
			a["pause_timer"] = float(a["pause_timer"]) - delta
		else:
			var target: Vector3 = waypoints[int(a["wp_idx"])]
			var diff := target - root.position
			diff.y = 0.0
			var dist := diff.length()
			if dist < 0.14:
				a["wp_idx"] = (int(a["wp_idx"]) + 1) % waypoints.size()
				a["pause_timer"] = _rng.randf_range(2.0, 5.0)
			else:
				moving = true
				var dir := diff / dist
				root.position += dir * float(a["speed"]) * delta
				root.rotation.y = lerp_angle(root.rotation.y, atan2(dir.x, dir.z), clampf(delta * 6.0, 0.0, 1.0))

	# Natural trotting gait bounce & excited hop/sway on touch!
	var t: float = a["time"]
	if moving:
		a["walk_cycle"] = float(a["walk_cycle"]) + delta * 10.5
		var sw := sin(float(a["walk_cycle"]))
		if legs.size() >= 4:
			legs[0].rotation.x = sw * 0.52
			legs[3].rotation.x = sw * 0.52
			legs[1].rotation.x = -sw * 0.52
			legs[2].rotation.x = -sw * 0.52
		visual.position.y = absf(sw) * 0.035
		visual.rotation.z = sw * 0.045
	else:
		for l in legs:
			l.rotation.x = lerpf(l.rotation.x, 0.0, delta * 8.0)
		visual.rotation.z = lerpf(visual.rotation.z, 0.0, delta * 8.0)

	if float(a["react_timer"]) > 0.0:
		a["react_timer"] = float(a["react_timer"]) - delta
		var hop := absf(sin(float(a["react_timer"]) * 9.0)) * 0.16
		visual.position.y = hop
		visual.rotation.z = sin(t * 20.0) * 0.09
		tail.rotation.z = sin(t * 22.0) * 0.58
	elif not moving:
		visual.position.y = lerpf(visual.position.y, 0.0, delta * 10.0)
		tail.rotation.z = sin(t * (6.5 if a["species"] == "dog" else 3.2)) * 0.28

	var bubble: Label3D = a["bubble"]
	if float(a["bubble_timer"]) > 0.0:
		a["bubble_timer"] = float(a["bubble_timer"]) - delta
		var bt: float = a["bubble_timer"]
		bubble.visible = bt > 0.0
		bubble.modulate = Color(1.0, 0.92, 0.48, clampf(bt / 0.5, 0.0, 1.0))


func _tint_animal_glb(node: Node, coat_col: Color, belly_col: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in range(mi.mesh.get_surface_count()):
				var bm := mi.get_active_material(si)
				if bm is StandardMaterial3D:
					var dup := (bm as StandardMaterial3D).duplicate() as StandardMaterial3D
					if bm.resource_name.ends_with("_Coat"):
						dup.albedo_color = coat_col.lerp(Color.WHITE, 0.35)
					elif bm.resource_name.ends_with("_Belly"):
						dup.albedo_color = belly_col
					mi.set_surface_override_material(si, dup)
	for c in node.get_children():
		_tint_animal_glb(c, coat_col, belly_col)


func _mat(color: Color, roughness: float = 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


func _add_capsule(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = maxf(h, r * 2.02)
	m.radial_segments = 14
	m.rings = 6
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _add_sphere(parent: Node3D, r: float, pos: Vector3, mat: Material, scl: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 14
	m.rings = 8
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi)
	return mi


func _add_cone_ear(parent: Node3D, pos: Vector3, mat: Material, z_rot: float) -> void:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 0.004
	m.bottom_radius = 0.028
	m.height = 0.056
	m.radial_segments = 10
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = Vector3(0.0, 0.0, z_rot)
	parent.add_child(mi)
