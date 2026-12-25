@tool
class_name ParaPondAndSports
extends Node3D
## Builds the nearby Bangladeshi Para Pond (Pukur Ghat with shimmering water,
## lotus blossoms, palm trees & animated 3D swimming fish) on the East side of the goli,
## and the Floodlit Winter-Evening Para Badminton Court on the West side!

const SPORTS_CONTAINER := "_ParaPondAndSportsGen"

var _mats: Dictionary = {}
var _swimming_fish: Array[Dictionary] = []
var _floating_lotuses: Array[Dictionary] = []
var _ripple_rings: Array[Dictionary] = []
var _water_mesh: MeshInstance3D
var _water_shader_mat: ShaderMaterial
var _ghat_light: OmniLight3D
var _ghat_bulb_mat: StandardMaterial3D
var _badminton_light: OmniLight3D
var _flood_glow_mat: StandardMaterial3D
var _flood_cones: Array[MeshInstance3D] = []
var _t: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	rebuild()
	if not Engine.is_editor_hint():
		var gs := get_node_or_null("/root/GameState")
		if gs:
			if gs.has_signal("mood_changed"):
				gs.mood_changed.connect(_apply_time_of_day_lights)
			_apply_time_of_day_lights(int(gs.current_mood_index))


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_t += delta

	# Gently bob lotus pads & blossoms on the live pond waves!
	for lt in _floating_lotuses:
		var lnode: Node3D = lt["node"]
		if not is_instance_valid(lnode):
			continue
		var ph: float = lt["phase"]
		var base_y: float = lt["base_y"]
		lnode.position.y = base_y + sin(_t * 1.9 + ph) * 0.018 + cos(_t * 1.2 + ph * 1.4) * 0.010
		lnode.rotation.x = sin(_t * 1.5 + ph) * 0.055
		lnode.rotation.z = cos(_t * 1.3 + ph) * 0.055

	# Animate expanding water ripple rings from surfacing/floating fish!
	for rp in _ripple_rings:
		var rnode: MeshInstance3D = rp["node"]
		var rmat: StandardMaterial3D = rp["mat"]
		if not is_instance_valid(rnode):
			continue
		var age: float = float(rp["age"]) + delta
		var dur: float = float(rp["dur"])
		if age >= dur:
			rnode.visible = false
			rp["active"] = false
		else:
			rp["age"] = age
			var u := age / dur
			var sc := lerpf(0.28, 2.35, u)
			rnode.scale = Vector3(sc, 1.0, sc)
			rmat.albedo_color.a = (1.0 - u) * (1.0 - u) * 0.52

	# Animate 3D floating & surfacing fishes gliding near the top of the Para Pond!
	for f in _swimming_fish:
		var node: Node3D = f["node"]
		if not is_instance_valid(node):
			continue
		var ang: float = _t * float(f["speed"]) + float(f["phase"])
		var cx: float = f["cx"]
		var cz: float = f["cz"]
		var rx: float = f["rx"]
		var rz: float = f["rz"]
		var nx := cx + cos(ang) * rx
		var nz := cz + sin(ang) * rz
		var dx := -sin(ang) * rx
		var dz := cos(ang) * rz

		# Periodic playful surfacing / floating bob near water top (y = -0.04)
		var surf_wave := sin(_t * float(f["bob_speed"]) + float(f["phase"]) * 2.1)
		var base_depth: float = float(f["depth"])
		var leap_y := 0.0
		if surf_wave > 0.88:
			# Gentle surfacing splash & expanding ripple ring!
			leap_y = (surf_wave - 0.88) / 0.12 * 0.14
			if not bool(f["surfaced_flag"]):
				f["surfaced_flag"] = true
				_trigger_pond_ripple(Vector3(nx, -0.025, nz))
		else:
			f["surfaced_flag"] = false

		node.position = Vector3(nx, base_depth + surf_wave * 0.045 + leap_y, nz)
		# Add lively swimming tail-sway yaw oscillation + upward pitch when surfacing
		var swim_wiggle := sin(_t * 8.5 + float(f["phase"])) * 0.12
		node.rotation.y = atan2(dx, dz) + swim_wiggle
		node.rotation.x = -leap_y * 1.4
		node.rotation.z = sin(_t * 4.2 + float(f["phase"])) * 0.08


func rebuild() -> void:
	var old := get_node_or_null(SPORTS_CONTAINER)
	if is_instance_valid(old):
		remove_child(old)
		old.queue_free()

	_mats.clear()
	_swimming_fish.clear()
	_floating_lotuses.clear()
	_ripple_rings.clear()
	_flood_cones.clear()
	_ghat_light = null
	_ghat_bulb_mat = null
	_badminton_light = null
	_flood_glow_mat = null

	var root := Node3D.new()
	root.name = SPORTS_CONTAINER
	add_child(root)

	_build_para_pond(root)
	_build_badminton_court(root)


#region East Side: Bangladeshi Para Pond (Pukur Ghat) for 3D Fishing

func _build_para_pond(parent: Node3D) -> void:
	var pond := Node3D.new()
	pond.name = "ParaPondArea"
	parent.add_child(pond)

	var grass := ParaPBRMaterials.get_pond_grass()
	var brick := ParaPBRMaterials.get_ghat_brick()
	var concrete := ParaPBRMaterials.get_concrete_sidewalk()
	var lily_mat := _mat("lily_pad", Color(0.16, 0.52, 0.20), 0.72)
	var lotus_pink := _mat("lotus_pink", Color(0.95, 0.36, 0.58), 0.55)
	var wood_rail := _mat("pond_bamboo", Color(0.46, 0.32, 0.16), 0.85)
	var fish_silver := _mat("fish_rui", Color(0.76, 0.84, 0.88), 0.28, 0.35)
	var rock_granite := _mat("pond_granite", Color(0.48, 0.47, 0.44), 0.88)
	var shore_moss := _mat("pond_shore_moss", Color(0.28, 0.56, 0.16), 0.86)

	# Real-time 3D Water Wave & Watercolor Depth Simulation Shader (Compatibility / WebGL 2.0 safe!)
	_water_shader_mat = _create_pond_water_shader()
	var w_plane := PlaneMesh.new()
	w_plane.size = Vector2(7.85, 8.65)
	w_plane.subdivide_width = 44
	w_plane.subdivide_depth = 44
	_water_mesh = MeshInstance3D.new()
	_water_mesh.name = "PondWaterSurface"
	_water_mesh.mesh = w_plane
	_water_mesh.material_override = _water_shader_mat
	_water_mesh.position = Vector3(19.6, -0.02, 2.4)
	_water_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pond.add_child(_water_mesh)

	# Pooled 3D expanding water ripple rings triggered whenever floating fish surface!
	var torus := TorusMesh.new()
	torus.inner_radius = 0.18
	torus.outer_radius = 0.22
	torus.rings = 18
	torus.ring_segments = 6
	for ri in range(6):
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.albedo_color = Color(0.86, 0.98, 0.96, 0.0)
		var rmi := MeshInstance3D.new()
		rmi.name = "WaterRipple_%d" % ri
		rmi.mesh = torus
		rmi.material_override = rmat
		rmi.visible = false
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pond.add_child(rmi)
		_ripple_rings.append({ "node": rmi, "mat": rmat, "active": false, "age": 0.0, "dur": 1.35 })

	# Bright clear turquoise-sandy pond bed so crystal-clear water & fish pop just like the reference photo!
	_add_visual_box(pond, "PondBed", Vector3(8.2, 0.10, 9.0), Vector3(19.6, -0.58, 2.4), _mat("pond_bed", Color(0.22, 0.62, 0.68), 0.92))

	# Flush walkable banks & wide obstacle-free approach from Goli Road straight onto the Ghat!
	_add_static_box(pond, "PondWalkApronW", Vector3(4.2, 0.20, 11.4), Vector3(13.9, -0.07, 2.8), Vector3.ZERO, grass, false)
	_add_static_box(pond, "PondBankNorth", Vector3(9.4, 0.42, 1.4), Vector3(19.6, 0.12, -2.5), Vector3.ZERO, grass, false)
	_add_static_box(pond, "PondBankSouth", Vector3(9.4, 0.42, 1.4), Vector3(19.6, 0.12, 7.3), Vector3.ZERO, grass, false)
	_add_static_box(pond, "PondBankEast", Vector3(1.4, 0.42, 10.4), Vector3(24.1, 0.12, 2.4), Vector3.ZERO, grass, false)
	# Invisible solid water barrier safely past the Ghat edge so player walks straight onto the Ghat!
	_add_invisible_wall(pond, "PondWaterGuard", Vector3(7.2, 2.0, 8.4), Vector3(20.0, 0.8, 2.4))

	# Traditional Bangladeshi Stepped Concrete & Brick Pukur Ghat (wide 4.2m straight entry, flush with road!)
	_add_static_box(pond, "GhatDeck", Vector3(2.4, 0.20, 4.4), Vector3(15.2, -0.06, 2.8), Vector3.ZERO, concrete, true)
	_add_static_box(pond, "GhatBrickRimL", Vector3(2.4, 0.34, 0.22), Vector3(15.2, 0.17, 0.48), Vector3.ZERO, brick, true)
	_add_static_box(pond, "GhatBrickRimR", Vector3(2.4, 0.34, 0.22), Vector3(15.2, 0.17, 5.12), Vector3.ZERO, brick, true)
	_add_visual_box(pond, "GhatStep1", Vector3(0.45, 0.16, 4.0), Vector3(16.45, -0.03, 2.8), concrete)
	_add_visual_box(pond, "GhatStep2", Vector3(0.45, 0.16, 4.0), Vector3(16.85, -0.15, 2.8), concrete)

	# Weathered wooden mooring posts + sculpted grey granite shore boulders with bright green moss bushes (matching reference photo!)
	_add_cyl(pond, "MooringPostL", 0.075, 0.085, 0.95, Vector3(16.35, 0.34, 0.56), Vector3(0.0, 0.0, 4.0), wood_rail, 10)
	_add_cyl(pond, "MooringPostR", 0.075, 0.085, 0.95, Vector3(16.35, 0.34, 5.04), Vector3(0.0, 0.0, -3.0), wood_rail, 10)
	var boulder_spots := [
		Vector3(17.1, 0.12, -1.75), Vector3(18.7, 0.16, -1.85), Vector3(20.6, 0.15, -1.80), Vector3(22.4, 0.14, -1.65),
		Vector3(23.4, 0.12, 0.6), Vector3(23.3, 0.15, 2.8), Vector3(23.2, 0.12, 5.1), Vector3(17.5, 0.10, 6.55), Vector3(20.8, 0.12, 6.60),
	]
	for bi in range(boulder_spots.size()):
		var bp: Vector3 = boulder_spots[bi]
		_add_sphere(pond, "PondBoulder_%d" % bi, 0.48, bp, rock_granite, Vector3(1.35, 0.62, 1.12))
		if bi % 2 == 0:
			_add_sphere(pond, "ShoreMossBush_%d" % bi, 0.34, bp + Vector3(-0.22, 0.30, -0.18), shore_moss, Vector3(1.15, 0.85, 1.05))
	if ResourceLoader.exists("res://models/wooden_adda_bench.glb"):
		var b_pack := load("res://models/wooden_adda_bench.glb") as PackedScene
		if b_pack != null:
			var pb := b_pack.instantiate() as Node3D
			pb.name = "PondsideBench"
			pb.position = Vector3(13.85, 0.04, 6.35)
			pb.rotation_degrees.y = 180.0
			pond.add_child(pb)
			_add_invisible_wall(pond, "PondsideBenchCol", Vector3(1.56, 0.48, 0.48), Vector3(13.85, 0.28, 6.35))

	# Wooden Ghat Signboard (pure crisp Bangla — zero technical words!)
	_add_cyl(pond, "SignPost", 0.05, 0.06, 2.4, Vector3(14.8, 1.2, 0.42), Vector3.ZERO, wood_rail, 10)
	_add_visual_box(pond, "PondSignBoard", Vector3(2.2, 0.72, 0.08), Vector3(14.8, 2.32, 0.42), _mat("pond_sign", Color(0.06, 0.36, 0.48), 0.55))
	var lbl := Label3D.new()
	if ResourceLoader.exists("res://fonts/KohinoorBangla.ttc"):
		lbl.font = load("res://fonts/KohinoorBangla.ttc")
	lbl.text = "পাড়ার পুকুর ঘাট\nবড়শি দিয়ে মাছ ধরার আসর"
	lbl.position = Vector3(14.8, 2.32, 0.48)
	lbl.font_size = 30
	lbl.pixel_size = 0.0038
	lbl.shaded = false
	lbl.modulate = Color(1.0, 0.94, 0.58)
	lbl.outline_size = 6
	lbl.outline_modulate = Color(0.04, 0.08, 0.10)
	pond.add_child(lbl)

	# Floating Lotus Pads & Pink/White Lotus Blossoms gently bobbing on the live water waves!
	var lotus_spots := [
		Vector3(17.8, -0.015, 0.4),
		Vector3(20.6, -0.015, 4.8),
		Vector3(21.4, -0.015, 1.1),
		Vector3(18.6, -0.015, 5.2),
		Vector3(22.2, -0.015, 3.2),
		Vector3(17.5, -0.015, 3.9),
		Vector3(21.8, -0.015, -0.6),
	]
	var lotus_white := _mat("lotus_white", Color(0.98, 0.95, 0.92), 0.50)
	var lotus_gold := _mat("lotus_stamen", Color(0.98, 0.80, 0.18), 0.45)
	for idx in range(lotus_spots.size()):
		var lp: Vector3 = lotus_spots[idx]
		var l_group := Node3D.new()
		l_group.name = "FloatingLotus_%d" % idx
		l_group.position = lp
		pond.add_child(l_group)
		_add_cyl(l_group, "LilyPad", 0.34, 0.34, 0.022, Vector3.ZERO, Vector3.ZERO, lily_mat, 16)
		if idx % 2 == 0:
			var petal_mat := lotus_pink if (idx % 4 == 0) else lotus_white
			_add_sphere(l_group, "LotusCenter", 0.055, Vector3(0.0, 0.055, 0.0), lotus_gold, Vector3(1.0, 0.8, 1.0))
			for pi in range(6):
				var pa := TAU * float(pi) / 6.0
				_add_sphere(l_group, "Petal", 0.055, Vector3(cos(pa) * 0.075, 0.052, sin(pa) * 0.075), petal_mat, Vector3(0.85, 0.55, 1.35))
		_floating_lotuses.append({ "node": l_group, "base_y": lp.y, "phase": float(idx) * 1.15 })

	# 3 Swaying Coconut / Palm Trees framing the Pond Banks!
	for tp in [Vector3(16.8, 0.2, -2.4), Vector3(23.6, 0.2, -1.8), Vector3(23.5, 0.2, 6.8)]:
		_build_coconut_palm(pond, tp)

	# 9 Vibrant Floating & Surfacing 3D Fishes (Silver Rui, Golden Koi/Katla, Orange Puti, Shimmering Ilish!)
	var fish_packed: PackedScene = load("res://models/deshi_fish_rui.glb") if ResourceLoader.exists("res://models/deshi_fish_rui.glb") else null
	var fish_configs := [
		{ "cx": 18.6, "cz": 2.2, "rx": 1.65, "rz": 1.45, "speed": 0.62, "phase": 0.0, "scale": 1.25, "depth": -0.075, "bob_speed": 1.45, "tint": Color(0.92, 0.96, 1.00) },
		{ "cx": 20.4, "cz": 3.2, "rx": 1.85, "rz": 1.65, "speed": -0.50, "phase": 1.2, "scale": 1.15, "depth": -0.065, "bob_speed": 1.65, "tint": Color(1.00, 0.62, 0.16) },
		{ "cx": 19.2, "cz": 1.3, "rx": 1.40, "rz": 1.25, "speed": 0.74, "phase": 2.4, "scale": 1.10, "depth": -0.085, "bob_speed": 1.30, "tint": Color(0.74, 0.96, 0.92) },
		{ "cx": 21.1, "cz": 2.1, "rx": 1.55, "rz": 2.05, "speed": -0.58, "phase": 3.5, "scale": 1.35, "depth": -0.070, "bob_speed": 1.55, "tint": Color(1.00, 0.84, 0.26) },
		{ "cx": 18.3, "cz": 3.7, "rx": 1.25, "rz": 1.15, "speed": 0.68, "phase": 4.6, "scale": 0.95, "depth": -0.060, "bob_speed": 1.85, "tint": Color(0.98, 0.40, 0.22) },
		{ "cx": 19.8, "cz": 4.2, "rx": 1.50, "rz": 1.10, "speed": -0.66, "phase": 5.4, "scale": 1.05, "depth": -0.080, "bob_speed": 1.50, "tint": Color(0.86, 0.92, 0.98) },
		{ "cx": 17.6, "cz": 2.5, "rx": 0.95, "rz": 1.35, "speed": 0.78, "phase": 0.8, "scale": 0.92, "depth": -0.055, "bob_speed": 1.90, "tint": Color(1.00, 0.72, 0.24) },
		{ "cx": 21.6, "cz": 4.4, "rx": 1.15, "rz": 1.20, "speed": -0.54, "phase": 2.9, "scale": 1.22, "depth": -0.078, "bob_speed": 1.40, "tint": Color(0.96, 0.94, 0.88) },
		{ "cx": 19.4, "cz": 0.4, "rx": 1.35, "rz": 0.95, "speed": 0.60, "phase": 4.1, "scale": 1.02, "depth": -0.062, "bob_speed": 1.75, "tint": Color(1.00, 0.50, 0.18) },
	]
	for fi in range(fish_configs.size()):
		var fc: Dictionary = fish_configs[fi]
		var fish := Node3D.new()
		fish.name = "SwimFish_%d" % fi
		pond.add_child(fish)
		if fish_packed != null:
			var fm := fish_packed.instantiate() as Node3D
			fm.scale = Vector3.ONE * float(fc["scale"])
			_tint_fish_model(fm, fc["tint"])
			fish.add_child(fm)
		else:
			_add_capsule(fish, 0.075, 0.34, Vector3.ZERO, fish_silver, Vector3(90.0, 0.0, 0.0))
		fc["node"] = fish
		fc["surfaced_flag"] = false
		_swimming_fish.append(fc)

	# Warm lantern post right by the Pond Ghat (automatically turns OFF during daytime!)
	_ghat_bulb_mat = _emissive_mat("ghat_lamp", Color(1.0, 0.82, 0.42), 3.8)
	_add_cyl(pond, "GhatLampPole", 0.04, 0.05, 3.2, Vector3(14.8, 1.6, 5.15), Vector3.ZERO, wood_rail, 10)
	_add_sphere(pond, "GhatLampBulb", 0.10, Vector3(14.8, 3.25, 5.15), _ghat_bulb_mat, Vector3.ONE)
	_ghat_light = OmniLight3D.new()
	_ghat_light.position = Vector3(14.8, 3.1, 5.15)
	_ghat_light.light_color = Color(1.0, 0.80, 0.46)
	_ghat_light.light_energy = 2.4
	_ghat_light.omni_range = 12.0
	_ghat_light.shadow_enabled = false
	pond.add_child(_ghat_light)


func _build_coconut_palm(parent: Node3D, base_pos: Vector3) -> void:
	var palm := Node3D.new()
	palm.position = base_pos
	parent.add_child(palm)
	var trunk_m := _mat("palm_trunk", Color(0.42, 0.30, 0.18), 0.90)
	var frond_m := _mat("palm_leaf", Color(0.14, 0.46, 0.18), 0.78)
	var coco_m := _mat("coconut_green", Color(0.26, 0.52, 0.16), 0.55)

	_add_cyl(palm, "PalmTrunk", 0.11, 0.17, 4.6, Vector3(0.0, 2.3, 0.0), Vector3(4.0, 0.0, -4.0), trunk_m, 12)
	for i in range(6):
		var ang := TAU * float(i) / 6.0
		var frond := Node3D.new()
		frond.position = Vector3(-0.14, 4.55, 0.14)
		frond.rotation = Vector3(0.0, ang, deg_to_rad(28.0))
		palm.add_child(frond)
		var leaf := _add_capsule(frond, 0.14, 1.95, Vector3(0.85, -0.15, 0.0), frond_m, Vector3(0.0, 0.0, 90.0))
		leaf.scale = Vector3(0.28, 1.0, 1.25)
	for ci in range(3):
		var ca := TAU * float(ci) / 3.0
		_add_sphere(palm, "Coconut_%d" % ci, 0.11, Vector3(-0.14 + cos(ca) * 0.16, 4.35, 0.14 + sin(ca) * 0.16), coco_m, Vector3.ONE)

#endregion

#region West Side: Floodlit Para Badminton Court (Center: X = -18.5, Z = 2.8)

func _build_badminton_court(parent: Node3D) -> void:
	var court := Node3D.new()
	court.name = "ParaBadmintonCourt"
	court.position = Vector3(-18.5, 0.0, 2.8)
	parent.add_child(court)

	var surface_m := ParaPBRMaterials.get_badminton_court()
	var apron_m := ParaPBRMaterials.get_concrete_sidewalk()
	var line_m := _mat("court_white_line", Color(0.96, 0.96, 0.94), 0.65)
	var post_m := _mat("court_steel", Color(0.32, 0.36, 0.40), 0.5, 0.6)
	_flood_glow_mat = _emissive_mat("court_floodlight", Color(1.0, 0.96, 0.84), 4.5)

	# Concrete court apron + Emerald painted playing floor (Width X = 5.6m, Length Z = 10.6m)
	_add_static_box(court, "CourtApron", Vector3(8.2, 0.14, 12.8), Vector3(0.0, 0.04, 0.0), Vector3.ZERO, apron_m, false)
	_add_visual_box(court, "CourtFloor", Vector3(5.6, 0.025, 10.6), Vector3(0.0, 0.115, 0.0), surface_m)

	# Crisp White Badminton Court Boundary & Service Lines
	var ly := 0.132
	_add_visual_box(court, "LineN", Vector3(5.6, 0.01, 0.07), Vector3(0.0, ly, -5.3), line_m)
	_add_visual_box(court, "LineS", Vector3(5.6, 0.01, 0.07), Vector3(0.0, ly, 5.3), line_m)
	_add_visual_box(court, "LineW", Vector3(0.07, 0.01, 10.6), Vector3(-2.8, ly, 0.0), line_m)
	_add_visual_box(court, "LineE", Vector3(0.07, 0.01, 10.6), Vector3(2.8, ly, 0.0), line_m)
	_add_visual_box(court, "ServiceN", Vector3(5.6, 0.01, 0.06), Vector3(0.0, ly, -1.75), line_m)
	_add_visual_box(court, "ServiceS", Vector3(5.6, 0.01, 0.06), Vector3(0.0, ly, 1.75), line_m)
	_add_visual_box(court, "CenterLineN", Vector3(0.06, 0.01, 3.55), Vector3(0.0, ly, -3.52), line_m)
	_add_visual_box(court, "CenterLineS", Vector3(0.06, 0.01, 3.55), Vector3(0.0, ly, 3.52), line_m)

	# Twin Steel Net Posts + Center Badminton Net (at Z = 0, height 1.52m)
	_add_cyl(court, "NetPostW", 0.035, 0.04, 1.62, Vector3(-2.95, 0.90, 0.0), Vector3.ZERO, post_m, 10)
	_add_cyl(court, "NetPostE", 0.035, 0.04, 1.62, Vector3(2.95, 0.90, 0.0), Vector3.ZERO, post_m, 10)
	_add_visual_box(court, "NetTopTape", Vector3(5.90, 0.06, 0.035), Vector3(0.0, 1.56, 0.0), line_m)

	var net_mat := StandardMaterial3D.new()
	net_mat.albedo_color = Color(0.95, 0.96, 0.98, 0.36)
	net_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_visual_box(court, "NetMesh", Vector3(5.85, 0.72, 0.015), Vector3(0.0, 1.18, 0.0), net_mat)
	# Crisp 3D woven badminton net grid cords!
	var cord_m := _mat("net_cord", Color(0.94, 0.95, 0.96), 0.7)
	for ny in [0.92, 1.10, 1.28, 1.44]:
		_add_visual_box(court, "NetCordH", Vector3(5.84, 0.012, 0.02), Vector3(0.0, ny, 0.0), cord_m)
	for nx in range(-10, 11, 2):
		_add_visual_box(court, "NetCordV", Vector3(0.012, 0.72, 0.02), Vector3(float(nx) * 0.28, 1.18, 0.0), cord_m)

	# Courtside players' wooden bench!
	if ResourceLoader.exists("res://models/wooden_adda_bench.glb"):
		var cb_pack := load("res://models/wooden_adda_bench.glb") as PackedScene
		if cb_pack != null:
			var cb := cb_pack.instantiate() as Node3D
			cb.name = "CourtsideBench"
			cb.position = Vector3(3.65, 0.11, 2.2)
			cb.rotation_degrees.y = -90.0
			court.add_child(cb)
			_add_invisible_wall(court, "CourtsideBenchCol", Vector3(0.48, 0.48, 1.56), Vector3(3.65, 0.35, 2.2))

	# Twin Tall Para Floodlight Poles + Volumetric Evening Light Cones (turn OFF in daytime!)
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mat.albedo_color = Color(1.0, 0.94, 0.76, 0.075)
	for fx in [-3.5, 3.5]:
		_add_cyl(court, "FloodPole", 0.06, 0.08, 5.2, Vector3(fx, 2.6, -0.2), Vector3.ZERO, post_m, 12)
		_add_visual_box(court, "FloodHead", Vector3(0.55, 0.24, 0.22), Vector3(fx, 5.25, -0.2), _flood_glow_mat)
		var tilt_z := -22.0 if fx < 0.0 else 22.0
		var cone := _add_cyl(court, "FloodCone", 0.22, 2.35, 4.9, Vector3(fx * 0.62, 2.8, -0.2), Vector3(0.0, 0.0, tilt_z), beam_mat, 16)
		_flood_cones.append(cone)

	_badminton_light = OmniLight3D.new()
	_badminton_light.position = Vector3(0.0, 4.9, 0.0)
	_badminton_light.light_color = Color(1.0, 0.95, 0.85)
	_badminton_light.light_energy = 2.8
	_badminton_light.omni_range = 16.0
	_badminton_light.shadow_enabled = false
	court.add_child(_badminton_light)

	# Illuminated Court Sign Banner at North End (pure crisp Bangla!)
	_add_visual_box(court, "CourtBannerBg", Vector3(4.6, 0.92, 0.08), Vector3(0.0, 2.65, -5.8), _mat("court_banner", Color(0.08, 0.26, 0.44), 0.55))
	var clbl := Label3D.new()
	if ResourceLoader.exists("res://fonts/KohinoorBangla.ttc"):
		clbl.font = load("res://fonts/KohinoorBangla.ttc")
	clbl.text = "পাড়ার ব্যাডমিন্টন কোর্ট\nশীতের সন্ধ্যার জমজমাট খেলা"
	clbl.position = Vector3(0.0, 2.65, -5.73)
	clbl.font_size = 34
	clbl.pixel_size = 0.0042
	clbl.shaded = false
	clbl.modulate = Color(1.0, 0.92, 0.40)
	clbl.outline_size = 6
	clbl.outline_modulate = Color(0.05, 0.08, 0.10)
	court.add_child(clbl)

#endregion

#region Helpers

func _trigger_pond_ripple(pos: Vector3) -> void:
	for rp in _ripple_rings:
		if not bool(rp["active"]):
			var rnode: MeshInstance3D = rp["node"]
			rnode.position = pos
			rnode.scale = Vector3(0.28, 1.0, 0.28)
			rnode.visible = true
			rp["active"] = true
			rp["age"] = 0.0
			return


func _tint_fish_model(node: Node, tint: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in range(mi.mesh.get_surface_count()):
				var bm := mi.get_active_material(si)
				if bm is StandardMaterial3D:
					var dup := (bm as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.albedo_color = tint
					dup.roughness = 0.22
					dup.metallic = 0.28
					mi.set_surface_override_material(si, dup)
	for c in node.get_children():
		_tint_fish_model(c, tint)


func _apply_time_of_day_lights(mood_idx: int) -> void:
	var is_day := (mood_idx == 0)
	if is_instance_valid(_ghat_light):
		_ghat_light.visible = not is_day
		_ghat_light.light_energy = 0.0 if is_day else (2.3 if mood_idx == 1 else 3.2)
	if is_instance_valid(_ghat_bulb_mat):
		_ghat_bulb_mat.emission_energy_multiplier = 0.0 if is_day else (3.6 if mood_idx == 1 else 5.2)
	if is_instance_valid(_badminton_light):
		_badminton_light.visible = not is_day
		_badminton_light.light_energy = 0.0 if is_day else (2.7 if mood_idx == 1 else 3.6)
	if is_instance_valid(_flood_glow_mat):
		_flood_glow_mat.emission_energy_multiplier = 0.0 if is_day else (4.2 if mood_idx == 1 else 6.0)
	for cone in _flood_cones:
		if is_instance_valid(cone):
			cone.visible = not is_day


func _create_pond_water_shader() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

// Crystal-clear glacial turquoise-cerulean spring pond matching reference photo!
uniform vec3 shallow_color : source_color = vec3(0.32, 0.80, 0.90);
uniform vec3 deep_color : source_color = vec3(0.04, 0.45, 0.52);
uniform vec3 sky_reflect_color : source_color = vec3(0.62, 0.88, 0.96);
uniform vec3 foam_color : source_color = vec3(0.92, 0.99, 1.00);

varying vec2 v_uv;
varying float v_crest;

float wave_height(vec2 p, float t) {
	float w1 = sin(p.x * 2.2 + t * 1.45 + p.y * 0.85) * 0.018;
	float w2 = cos(p.y * 2.6 - t * 1.25 + p.x * 1.05) * 0.014;
	float w3 = sin((p.x - p.y) * 4.0 + t * 2.1) * 0.007;
	float r = length(p);
	float ripple = sin(r * 5.0 - t * 2.4) * 0.006 * exp(-r * 0.28);
	return w1 + w2 + w3 + ripple;
}

void vertex() {
	v_uv = UV;
	vec2 p = VERTEX.xz;
	float h = wave_height(p, TIME);
	VERTEX.y += h;
	v_crest = h;

	float eps = 0.08;
	float hx = wave_height(p + vec2(eps, 0.0), TIME);
	float hz = wave_height(p + vec2(0.0, eps), TIME);
	vec3 n = normalize(vec3(h - hx, eps, h - hz));
	NORMAL = n;
}

void fragment() {
	vec2 edge_d = min(v_uv, 1.0 - v_uv);
	float shore = smoothstep(0.0, 0.26, min(edge_d.x, edge_d.y));

	// Organic canopy/rock reflection shadow patches + crystal turquoise caustics
	float t = TIME;
	float c1 = sin(v_uv.x * 24.0 + t * 1.25 + sin(v_uv.y * 16.0 - t * 1.0));
	float c2 = cos(v_uv.y * 28.0 - t * 1.45 + cos(v_uv.x * 18.0 + t * 0.85));
	float caustics = smoothstep(0.30, 1.0, (c1 * c2) * 0.5 + 0.5);
	float depth_patch = smoothstep(0.25, 0.85, sin(v_uv.x * 4.2 + 0.6) * cos(v_uv.y * 3.8 - 0.4) * 0.5 + 0.5);

	vec3 water_col = mix(shallow_color, deep_color, clamp(shore * 0.55 + depth_patch * 0.45, 0.0, 1.0));
	water_col += vec3(0.14, 0.28, 0.30) * caustics * 0.55;

	// Crisp glassy mirror reflection & bright sky fresnel
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.6);
	water_col = mix(water_col, sky_reflect_color, fresnel * 0.54);

	float rim_foam = (1.0 - smoothstep(0.0, 0.045, min(edge_d.x, edge_d.y))) * (0.40 + 0.60 * sin(t * 2.2 + v_uv.x * 24.0 + v_uv.y * 24.0));
	float crest_glint = smoothstep(0.018, 0.036, v_crest) * 0.32;
	water_col = mix(water_col, foam_color, clamp(rim_foam * 0.35 + crest_glint, 0.0, 0.65));

	ALBEDO = water_col;
	EMISSION = water_col * 0.24;
	ROUGHNESS = mix(0.05, 0.14, rim_foam);
	METALLIC = 0.12;
	SPECULAR = 0.82;
	// High crystal clarity so swimming & floating fishes beneath the surface remain vividly visible!
	ALPHA = mix(0.56, 0.78, shore * 0.6 + depth_patch * 0.4);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	return sm


func _mat(key: String, color: Color, roughness: float = 0.85, metallic: float = 0.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	_mats[key] = m
	return m


func _emissive_mat(key: String, color: Color, energy: float) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	_mats[key] = m
	return m


func _add_static_box(parent: Node3D, n: String, size: Vector3, pos: Vector3, rot: Vector3, mat: Material, cast_sh: bool) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = n
	b.position = pos
	b.rotation_degrees = rot
	parent.add_child(b)
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(mi)
	var col := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	col.shape = s
	b.add_child(col)
	return b


func _add_invisible_wall(parent: Node3D, n: String, size: Vector3, pos: Vector3) -> void:
	var b := StaticBody3D.new()
	b.name = n
	b.position = pos
	parent.add_child(b)
	var col := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	col.shape = s
	b.add_child(col)


func _add_visual_box(parent: Node3D, n: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, n: String, tr: float, br: float, h: float, pos: Vector3, rot: Vector3, mat: Material, segs: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var m := CylinderMesh.new()
	m.top_radius = tr
	m.bottom_radius = br
	m.height = h
	m.radial_segments = segs
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


func _add_capsule(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = maxf(h, r * 2.02)
	m.radial_segments = 12
	m.rings = 5
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi


func _add_sphere(parent: Node3D, n: String, r: float, pos: Vector3, mat: Material, scl: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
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

#endregion
