@tool
class_name ParaWorldGeometry
extends Node3D
## Procedural architecture, solid collision geometry, and connected Rooftop Party
## sky-bridges for "ParaTongWorld" (Godot 4.3+, Compatibility renderer).
##
## Features:
## - Narrow goli asphalt road, sidewalks, Tong stall & tin roof, Adda bench & Carrom table.
## - 4 connected surrounding Para buildings at y = 6.2m with walkable bamboo/wood roof-to-roof
##   sky-bridges so the player can walk freely from roof to roof using WASD or touch joystick!
## - Festive Bangladeshi/Indian Chhad Party setup: overhead fairy string lights (moricbati),
##   party flags/bunting, glowing DJ speaker stack, charcoal BBQ grill with smoke, and shatranji lounge.

const ARCH_CONTAINER := "_ParaArchitectureGenerated"
const ROOF_Y := 6.2

@export var rebuild_now: bool = false:
	set(value):
		rebuild_now = false
		if value and is_inside_tree():
			rebuild()

var _mats: Dictionary = {}
var _party_bulbs: Array[StandardMaterial3D] = []
var _rooftop_lights: Array[OmniLight3D] = []
var _window_warm_mat: StandardMaterial3D
var _bbq_ember_light: OmniLight3D
var _bbq_smoke: CPUParticles3D
var _bbq_sparks: CPUParticles3D
var _bbq_skewer_rack: Node3D
var _bbq_sizzle_timer: float = 0.0
var _is_daytime: bool = false
var _party_time: float = 0.0


func _ready() -> void:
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
	_party_time += delta

	# Gentle festive rooftop fairy-light shimmer (turns OFF cleanly in daytime!)
	if not _is_daytime:
		for i in range(_party_bulbs.size()):
			var mat := _party_bulbs[i]
			if is_instance_valid(mat):
				var pulse := 1.8 + 1.4 * (0.5 + 0.5 * sin(_party_time * 3.4 + float(i) * 1.4))
				mat.emission_energy_multiplier = pulse

	# Live Rooftop Barbeque Party Simulation (flickering coals, basting skewers & flare-up sizzle!)
	if _bbq_sizzle_timer > 0.0:
		_bbq_sizzle_timer = maxf(0.0, _bbq_sizzle_timer - delta)
		if is_instance_valid(_bbq_sparks):
			_bbq_sparks.emitting = true
		if is_instance_valid(_bbq_smoke):
			_bbq_smoke.scale_amount_max = 1.85
	else:
		if is_instance_valid(_bbq_sparks):
			_bbq_sparks.emitting = not _is_daytime
		if is_instance_valid(_bbq_smoke):
			_bbq_smoke.scale_amount_max = 1.15

	if is_instance_valid(_bbq_ember_light):
		var boost := 1.8 if _bbq_sizzle_timer > 0.0 else 1.0
		var base_e := 0.8 if _is_daytime else 2.1
		_bbq_ember_light.light_energy = (base_e + sin(_party_time * 13.0) * 0.35 + cos(_party_time * 21.0) * 0.2) * boost
	if is_instance_valid(_bbq_skewer_rack):
		var rot_spd := 2.6 if _bbq_sizzle_timer > 0.0 else 0.7
		_bbq_skewer_rack.rotation.x = sin(_party_time * rot_spd) * 0.35


func trigger_bbq_party_sizzle() -> void:
	_bbq_sizzle_timer = 5.5


func _apply_time_of_day_lights(mood_idx: int) -> void:
	_is_daytime = (mood_idx == 0)
	for l in _rooftop_lights:
		if is_instance_valid(l):
			l.visible = not _is_daytime
			l.light_energy = 0.0 if _is_daytime else (2.4 if mood_idx == 1 else 3.2)
	if _is_daytime:
		for mat in _party_bulbs:
			if is_instance_valid(mat):
				mat.emission_energy_multiplier = 0.0
	if is_instance_valid(_window_warm_mat):
		_window_warm_mat.emission_energy_multiplier = 0.0 if _is_daytime else (0.85 if mood_idx == 1 else 1.45)


func rebuild() -> void:
	var old := get_node_or_null(ARCH_CONTAINER)
	if is_instance_valid(old):
		remove_child(old)
		old.queue_free()

	_mats.clear()
	_party_bulbs.clear()
	_rooftop_lights.clear()
	_window_warm_mat = null
	_bbq_ember_light = null
	_bbq_smoke = null
	_bbq_sparks = null
	_bbq_skewer_rack = null
	var root := Node3D.new()
	root.name = ARCH_CONTAINER
	add_child(root)

	_build_goli_road_and_sidewalks(root)
	_build_tong_stall_structure(root)
	_build_adda_bench_and_table(root)
	_build_surrounding_para_buildings(root)
	_build_rooftop_bridges_and_party(root)
	_build_tea_stall_internal_playzone(root)


func _build_goli_road_and_sidewalks(parent: Node3D) -> void:
	var asphalt := ParaPBRMaterials.get_asphalt_road()
	var sidewalk := ParaPBRMaterials.get_concrete_sidewalk()
	var curb := _mat("curb", Color(0.42, 0.41, 0.39), 0.95)
	var ground := ParaPBRMaterials.get_pond_grass()

	# Carve a true open 3D basin for the East Para Pond (X: 15.8..23.4, Z: -1.85..6.65) so nothing buries the water!
	_add_static_box(parent, "GroundBaseWest", Vector3(49.8, 0.4, 28.0), Vector3(-9.1, -0.2, 3.0), Vector3.ZERO, ground, false)
	_add_static_box(parent, "GroundBaseEast", Vector3(10.6, 0.4, 28.0), Vector3(28.7, -0.2, 3.0), Vector3.ZERO, ground, false)
	_add_static_box(parent, "GroundBasePondNorth", Vector3(7.8, 0.4, 9.15), Vector3(19.6, -0.2, -6.425), Vector3.ZERO, ground, false)
	_add_static_box(parent, "GroundBasePondSouth", Vector3(7.8, 0.4, 10.35), Vector3(19.6, -0.2, 11.825), Vector3.ZERO, ground, false)

	# Goli Road stops cleanly at the Badminton apron (X=-14.5) and Pond Ghat approach (X=+13.5) — zero asphalt over the pond!
	_add_static_box(parent, "GoliRoad", Vector3(28.0, 0.04, 3.8), Vector3(-0.5, 0.01, 3.65), Vector3.ZERO, asphalt, false)

	_add_static_box(parent, "NorthSidewalk", Vector3(26.0, 0.06, 2.2), Vector3(-1.5, 0.03, 0.65), Vector3.ZERO, sidewalk, false)
	_add_static_box(parent, "NorthCurb", Vector3(26.0, 0.06, 0.14), Vector3(-1.5, 0.03, 1.72), Vector3.ZERO, curb, false)

	_add_static_box(parent, "SouthSidewalk", Vector3(26.0, 0.06, 1.3), Vector3(-1.5, 0.03, 6.20), Vector3.ZERO, sidewalk, false)
	_add_static_box(parent, "SouthCurb", Vector3(26.0, 0.06, 0.14), Vector3(-1.5, 0.03, 5.58), Vector3.ZERO, curb, false)

	# Expanded outer Moholla bounds (enclosing Badminton Court on West & Para Pond on East!)
	_add_invisible_wall(parent, "WestLaneBound", Vector3(0.4, 5.0, 24.0), Vector3(-24.8, 2.5, 3.0))
	_add_invisible_wall(parent, "EastLaneBound", Vector3(0.4, 5.0, 24.0), Vector3(25.2, 2.5, 3.0))


func _build_tong_stall_structure(parent: Node3D) -> void:
	var tong := Node3D.new()
	tong.name = "TongTeaStall"
	parent.add_child(tong)

	# Load realistic Blender-sculpted Tong Tea Stall (wavy corrugated rusted tin roof, bamboo posts, weathered teak!)
	const TONG_GLB := "res://models/tong_tea_stall.glb"
	if ResourceLoader.exists(TONG_GLB):
		var packed := load(TONG_GLB) as PackedScene
		if packed != null:
			var model := packed.instantiate() as Node3D
			model.name = "BlenderTongStall"
			tong.add_child(model)
	else:
		var wood_counter := _mat("tong_counter_wood", Color(0.42, 0.27, 0.15), 0.80)
		var stall_paint := _mat("tong_teal_paint", Color(0.11, 0.38, 0.36), 0.78)
		var tin_roof := _mat("tong_tin_roof", Color(0.44, 0.47, 0.49), 0.56, 0.45)
		_add_visual_box(tong, "FallbackCounter", Vector3(2.74, 0.92, 0.76), Vector3(0.0, 0.46, 0.02), wood_counter)
		_add_visual_box(tong, "FallbackBack", Vector3(2.75, 2.35, 0.10), Vector3(0.0, 1.28, -1.45), stall_paint)
		_add_visual_box(tong, "FallbackRoof", Vector3(3.35, 0.08, 2.75), Vector3(0.0, 2.52, -0.32), tin_roof)

	# Solid invisible physics colliders aligned tightly to the Blender Tong Tea Stall (for player + FollowCamera roof!)
	_add_invisible_wall(tong, "StallDeckCol", Vector3(2.86, 0.12, 1.88), Vector3(0.0, 0.06, -0.56))
	_add_invisible_wall(tong, "BackWallCol", Vector3(2.78, 2.40, 0.14), Vector3(0.0, 1.24, -1.44))
	_add_invisible_wall(tong, "LeftWallCol", Vector3(0.14, 2.36, 1.70), Vector3(-1.36, 1.22, -0.62))
	_add_invisible_wall(tong, "RightWallCol", Vector3(0.14, 1.20, 1.70), Vector3(1.36, 0.62, -0.62))
	_add_invisible_wall(tong, "CounterCol", Vector3(2.78, 0.92, 0.78), Vector3(0.0, 0.46, 0.02))
	_add_invisible_wall(tong, "TinRoofCol", Vector3(3.45, 0.14, 2.86), Vector3(0.0, 2.56, -0.32))


func _build_adda_bench_and_table(parent: Node3D) -> void:
	var adda := Node3D.new()
	adda.name = "AddaBenchAndTable"
	parent.add_child(adda)

	# Realistic Blender wooden Adda bench + Carrom table set with aligned solid physics colliders!
	var has_bench := _try_spawn_glb(adda, "res://models/wooden_adda_bench.glb", "BlenderAddaBench", Vector3(2.05, 0.0, 0.82), Vector3.ZERO, Vector3.ONE)
	var has_table := _try_spawn_glb(adda, "res://models/carrom_table_set.glb", "BlenderAddaCarromTable", Vector3(2.05, 0.0, 1.56), Vector3.ZERO, Vector3(0.86, 0.94, 0.78))

	if has_bench:
		_add_invisible_wall(adda, "AddaBenchCol", Vector3(1.56, 0.48, 0.48), Vector3(2.05, 0.24, 0.82))
	else:
		var bench_wood := _mat("bench_wood", Color(0.46, 0.30, 0.16), 0.84)
		var bench_leg := _mat("bench_leg", Color(0.24, 0.16, 0.10), 0.88)
		_add_static_box(adda, "BenchPlank", Vector3(1.55, 0.07, 0.42), Vector3(2.05, 0.46, 0.82), Vector3.ZERO, bench_wood, true)
		_add_static_box(adda, "BenchLegL", Vector3(0.08, 0.44, 0.36), Vector3(1.42, 0.22, 0.82), Vector3.ZERO, bench_leg, false)
		_add_static_box(adda, "BenchLegR", Vector3(0.08, 0.44, 0.36), Vector3(2.68, 0.22, 0.82), Vector3.ZERO, bench_leg, false)

	if has_table:
		_add_invisible_wall(adda, "AddaTableCol", Vector3(1.06, 0.78, 0.82), Vector3(2.05, 0.39, 1.56))
	else:
		var bench_wood := _mat("bench_wood", Color(0.46, 0.30, 0.16), 0.84)
		var carrom_frame := _mat("carrom_frame", Color(0.22, 0.12, 0.07), 0.65)
		var carrom_surface := _mat("carrom_board", Color(0.92, 0.83, 0.64), 0.42)
		_add_static_box(adda, "AddaTableTop", Vector3(1.05, 0.72, 0.78), Vector3(2.05, 0.36, 1.56), Vector3.ZERO, bench_wood, true)
		_add_static_box(adda, "CarromFrame", Vector3(0.66, 0.035, 0.66), Vector3(2.05, 0.768, 1.56), Vector3.ZERO, carrom_frame, false)
		_add_static_box(adda, "CarromSurface", Vector3(0.56, 0.012, 0.56), Vector3(2.05, 0.786, 1.56), Vector3.ZERO, carrom_surface, false)


func _build_surrounding_para_buildings(parent: Node3D) -> void:
	var bldg_ochre := ParaPBRMaterials.get_weathered_plaster("ochre", Color(0.80, 0.68, 0.50))
	var bldg_mint := ParaPBRMaterials.get_weathered_plaster("mint", Color(0.64, 0.76, 0.70))
	var bldg_terracotta := ParaPBRMaterials.get_weathered_plaster("terra", Color(0.76, 0.54, 0.44))
	var bldg_blue := ParaPBRMaterials.get_weathered_plaster("slate", Color(0.58, 0.67, 0.75))
	var parapet := ParaPBRMaterials.get_weathered_plaster("parapet", Color(0.56, 0.55, 0.52))
	var window_warm := _mat("window_warm", Color(0.95, 0.78, 0.46), 0.4)
	window_warm.emission_enabled = true
	window_warm.emission = Color(1.0, 0.74, 0.36)
	window_warm.emission_energy_multiplier = 0.85
	_window_warm_mat = window_warm

	var buildings := Node3D.new()
	buildings.name = "ParaBuildings"
	parent.add_child(buildings)

	# 4 connected Para Party Buildings sharing ROOF_Y = 6.2m and aligned X/Z axes for seamless roof-to-roof walking!
	# 1. West Roof: x [-6.8..-0.8], z [-5.75..-1.35] (center x = -3.8)
	_build_para_block(buildings, "ParaBuildingWest", Vector3(-3.8, 0.0, -3.55), Vector3(6.0, ROOF_Y, 4.4), bldg_ochre, parapet, window_warm, { "east": true, "south": true })

	# 2. East Roof: x [1.5..7.7], z [-5.75..-1.35] (center x = 4.6)
	_build_para_block(buildings, "ParaBuildingEast", Vector3(4.6, 0.0, -3.55), Vector3(6.2, ROOF_Y, 4.4), bldg_mint, parapet, window_warm, { "west": true, "south": true })

	# 3. South-Left Roof: x [-7.1..-0.5], z [6.6..11.8] (center x = -3.8 — laser-aligned with West Roof!)
	_build_para_block(buildings, "ParaBuildingSouthLeft", Vector3(-3.8, 0.0, 9.2), Vector3(6.6, ROOF_Y, 5.2), bldg_terracotta, parapet, window_warm, { "north": true, "east": true })

	# 4. South-Right Roof: x [1.3..7.9], z [6.6..11.8] (center x = 4.6 — laser-aligned with East Roof!)
	_build_para_block(buildings, "ParaBuildingSouthRight", Vector3(4.6, 0.0, 9.2), Vector3(6.6, ROOF_Y, 5.2), bldg_blue, parapet, window_warm, { "north": true, "west": true })

	# Distant framing skyline blocks (set back nicely so Pond & Badminton walkways stay wide open!)
	_build_para_block(buildings, "ParaBuildingFarWest", Vector3(-11.4, 0.0, -5.2), Vector3(5.4, 7.0, 4.4), bldg_blue, parapet, window_warm, {})
	_build_para_block(buildings, "ParaBuildingFarEast", Vector3(11.6, 0.0, -5.2), Vector3(5.4, 6.8, 4.4), bldg_terracotta, parapet, window_warm, {})


func _build_para_block(
	parent: Node3D,
	b_name: String,
	base_pos: Vector3,
	size: Vector3,
	wall_mat: Material,
	trim_mat: Material,
	win_mat: Material,
	openings: Dictionary
) -> void:
	var block := Node3D.new()
	block.name = b_name
	block.position = base_pos
	parent.add_child(block)

	_add_static_box(block, "Body", size, Vector3(0.0, size.y * 0.5, 0.0), Vector3.ZERO, wall_mat, true)
	# Realistic Dhaka terrazzo/mosaic cement rooftop flooring cap!
	_add_visual_box(block, "RooftopTerrazzoCap", Vector3(size.x - 0.24, 0.016, size.z - 0.24), Vector3(0.0, size.y + 0.008, 0.0), ParaPBRMaterials.get_rooftop_terrazzo())

	# Safety rooftop parapet walls (0.85m tall) with 2.0m bridge entry gaps where specified!
	var ph := 0.85
	var pt := 0.18
	var py := size.y + ph * 0.5
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var gap := 2.0

	# North (-Z) and South (+Z) parapets
	_add_parapet_edge_x(block, "ParapetNorth", size.x, ph, pt, Vector3(0.0, py, -hz + pt * 0.5), trim_mat, openings.get("north", false), gap)
	_add_parapet_edge_x(block, "ParapetSouth", size.x, ph, pt, Vector3(0.0, py, hz - pt * 0.5), trim_mat, openings.get("south", false), gap)
	# West (-X) and East (+X) parapets
	_add_parapet_edge_z(block, "ParapetWest", size.z, ph, pt, Vector3(-hx + pt * 0.5, py, 0.0), trim_mat, openings.get("west", false), gap)
	_add_parapet_edge_z(block, "ParapetEast", size.z, ph, pt, Vector3(hx - pt * 0.5, py, 0.0), trim_mat, openings.get("east", false), gap)

	# Warm apartment windows on goli-facing facade
	var face_z := hz + 0.03 if base_pos.z < 3.65 else -hz - 0.03
	var floors := maxi(1, int(size.y / 3.0))
	for fl in range(1, floors):
		var wy := float(fl) * 2.85 + 1.15
		for wx in [-size.x * 0.25, size.x * 0.25]:
			_add_visual_box(block, "Win_%d" % fl, Vector3(0.95, 1.15, 0.04), Vector3(wx, wy, face_z), win_mat)


func _add_parapet_edge_x(parent: Node3D, p_name: String, length: float, h: float, t: float, center: Vector3, mat: Material, has_gap: bool, gap: float) -> void:
	if not has_gap or length <= gap + 0.5:
		_add_static_box(parent, p_name, Vector3(length, h, t), center, Vector3.ZERO, mat, false)
	else:
		var seg := (length - gap) * 0.5
		_add_static_box(parent, p_name + "L", Vector3(seg, h, t), center + Vector3(-(gap + seg) * 0.5, 0.0, 0.0), Vector3.ZERO, mat, false)
		_add_static_box(parent, p_name + "R", Vector3(seg, h, t), center + Vector3((gap + seg) * 0.5, 0.0, 0.0), Vector3.ZERO, mat, false)


func _add_parapet_edge_z(parent: Node3D, p_name: String, length: float, h: float, t: float, center: Vector3, mat: Material, has_gap: bool, gap: float) -> void:
	if not has_gap or length <= gap + 0.5:
		_add_static_box(parent, p_name, Vector3(t, h, length), center, Vector3.ZERO, mat, false)
	else:
		var seg := (length - gap) * 0.5
		_add_static_box(parent, p_name + "A", Vector3(t, h, seg), center + Vector3(0.0, 0.0, -(gap + seg) * 0.5), Vector3.ZERO, mat, false)
		_add_static_box(parent, p_name + "B", Vector3(t, h, seg), center + Vector3(0.0, 0.0, (gap + seg) * 0.5), Vector3.ZERO, mat, false)


#region Connected Rooftop Bridges & Chhad Party Environment

func _build_rooftop_bridges_and_party(parent: Node3D) -> void:
	var party := Node3D.new()
	party.name = "RooftopPartyAndBridges"
	parent.add_child(party)

	# 4 Solid Walkable Roof-to-Roof Sky Bridges aligned cleanly with the 2.0m parapet openings!
	# 1) West Roof <-> East Roof (spans X: -0.85 to +1.55 at Z = -3.55)
	_build_sky_bridge(party, "BridgeNorth", Vector3(0.35, ROOF_Y, -3.55), 2.6, 1.85, 0.0)
	# 2) West Roof <-> South-Left Roof across the Goli! (spans Z: -1.4 to +6.65 at X = -3.8)
	_build_sky_bridge(party, "BridgeWestCross", Vector3(-3.8, ROOF_Y, 2.62), 8.2, 1.85, 90.0)
	# 3) East Roof <-> South-Right Roof across the East Goli! (spans Z: -1.4 to +6.65 at X = 4.6)
	_build_sky_bridge(party, "BridgeEastCross", Vector3(4.6, ROOF_Y, 2.62), 8.2, 1.85, 90.0)
	# 4) South-Left Roof <-> South-Right Roof (spans X: -0.55 to +1.35 at Z = 9.2)
	_build_sky_bridge(party, "BridgeSouth", Vector3(0.40, ROOF_Y, 9.2), 2.1, 1.85, 0.0)

	# --- CHHAD PARTY DECORATIONS ON ALL 4 ROOFTOPS ---
	var rug_red := _mat("party_rug_red", Color(0.68, 0.14, 0.18), 0.9)
	var rug_gold := _mat("party_rug_gold", Color(0.92, 0.72, 0.22), 0.85)
	var cushion_teal := _mat("cushion_teal", Color(0.10, 0.54, 0.50), 0.82)
	var cushion_pink := _mat("cushion_pink", Color(0.86, 0.22, 0.48), 0.82)
	var speaker_mat := _mat("dj_speaker_dark", Color(0.10, 0.11, 0.13), 0.55)
	var eq_cyan := _emissive_mat("eq_cyan", Color(0.16, 0.86, 0.94), 2.4)
	var eq_magenta := _emissive_mat("eq_magenta", Color(0.96, 0.22, 0.68), 2.4)
	var grill_iron := _mat("bbq_iron", Color(0.18, 0.18, 0.20), 0.72, 0.5)
	var coal_glow := _emissive_mat("bbq_coals", Color(1.0, 0.36, 0.08), 3.6)

	# WEST ROOF: Shatranji Party Lounge + 3D Ludo Board Table + Cushions + Fairy Lights
	_add_visual_box(party, "WestPartyRug", Vector3(2.8, 0.03, 2.2), Vector3(-4.5, ROOF_Y + 0.02, -3.7), rug_red)
	_add_visual_box(party, "WestRugBorder", Vector3(2.3, 0.035, 1.7), Vector3(-4.5, ROOF_Y + 0.022, -3.7), rug_gold)
	_add_static_box(party, "WestLudoTable", Vector3(1.15, 0.42, 0.92), Vector3(-4.5, ROOF_Y + 0.21, -3.7), Vector3.ZERO, _mat("party_wood", Color(0.42, 0.26, 0.14), 0.8), true)
	# Colorful 3D Ludo Board sitting right on the rooftop party table!
	_add_visual_box(party, "LudoBase", Vector3(0.76, 0.03, 0.76), Vector3(-4.5, ROOF_Y + 0.435, -3.7), _mat("ludo_white", Color(0.96, 0.95, 0.90), 0.4))
	_add_visual_box(party, "LudoQRed", Vector3(0.28, 0.034, 0.28), Vector3(-4.70, ROOF_Y + 0.438, -3.50), _mat("ludo_r", Color(0.84, 0.18, 0.20), 0.4))
	_add_visual_box(party, "LudoQGreen", Vector3(0.28, 0.034, 0.28), Vector3(-4.70, ROOF_Y + 0.438, -3.90), _mat("ludo_g", Color(0.14, 0.64, 0.28), 0.4))
	_add_visual_box(party, "LudoQYellow", Vector3(0.28, 0.034, 0.28), Vector3(-4.30, ROOF_Y + 0.438, -3.90), _mat("ludo_y", Color(0.95, 0.76, 0.14), 0.4))
	_add_visual_box(party, "LudoQBlue", Vector3(0.28, 0.034, 0.28), Vector3(-4.30, ROOF_Y + 0.438, -3.50), _mat("ludo_b", Color(0.16, 0.44, 0.86), 0.4))
	for c_pos in [Vector3(-5.3, ROOF_Y + 0.12, -3.7), Vector3(-3.7, ROOF_Y + 0.12, -3.7), Vector3(-4.5, ROOF_Y + 0.12, -4.4)]:
		_add_smooth_sphere(party, "PartyCushion", 0.24, c_pos, cushion_teal if c_pos.x < -4.2 else cushion_pink, Vector3(1.2, 0.55, 1.2))

	_build_fairy_light_canopy(party, "WestFairyLights", Vector3(-4.2, ROOF_Y, -3.55), 4.6, 3.4)

	var bn_font_p: Font = load("res://fonts/KohinoorBangla.ttc") if ResourceLoader.exists("res://fonts/KohinoorBangla.ttc") else null
	var party_sign := Label3D.new()
	if bn_font_p:
		party_sign.font = bn_font_p
	party_sign.text = "★ ছাদ পার্টি • সেতু পেরিয়ে সব ছাদে ঘুরুন ★"
	party_sign.position = Vector3(-4.2, ROOF_Y + 2.55, -5.25)
	party_sign.font_size = 34
	party_sign.pixel_size = 0.0046
	party_sign.shaded = false
	party_sign.modulate = Color(1.0, 0.88, 0.36)
	party_sign.outline_size = 8
	party_sign.outline_modulate = Color(0.32, 0.06, 0.16)
	party.add_child(party_sign)

	# EAST ROOF: Realistic Blender DJ Speaker Stack + Charcoal Drum BBQ Grill + 3D Rooftop Chess Table!
	if _try_spawn_glb(party, "res://models/rooftop_dj_speaker.glb", "DJSpeakerL", Vector3(6.2, ROOF_Y, -4.5), Vector3(0.0, -55.0, 0.0), Vector3.ONE):
		_add_invisible_wall(party, "DJSpeakerLCol", Vector3(0.62, 1.25, 0.56), Vector3(6.2, ROOF_Y + 0.625, -4.5))
	else:
		_add_static_box(party, "DJSpeakerL", Vector3(0.58, 1.25, 0.52), Vector3(6.2, ROOF_Y + 0.625, -4.5), Vector3(0.0, -25.0, 0.0), speaker_mat, true)
		_add_visual_box(party, "DJSpeakerGlowL", Vector3(0.42, 0.12, 0.04), Vector3(6.08, ROOF_Y + 0.92, -4.24), eq_cyan)

	if _try_spawn_glb(party, "res://models/rooftop_dj_speaker.glb", "DJSpeakerR", Vector3(6.2, ROOF_Y, -2.6), Vector3(0.0, -125.0, 0.0), Vector3.ONE):
		_add_invisible_wall(party, "DJSpeakerRCol", Vector3(0.62, 1.25, 0.56), Vector3(6.2, ROOF_Y + 0.625, -2.6))
	else:
		_add_static_box(party, "DJSpeakerR", Vector3(0.58, 1.25, 0.52), Vector3(6.2, ROOF_Y + 0.625, -2.6), Vector3(0.0, -155.0, 0.0), speaker_mat, true)
		_add_visual_box(party, "DJSpeakerGlowR", Vector3(0.42, 0.12, 0.04), Vector3(6.08, ROOF_Y + 0.92, -2.86), eq_magenta)

	# 3D Rooftop Chess Table Pedestal in Light Natural Oak (matching reference photo!)
	var chess_pos := Vector3(3.15, ROOF_Y, -3.55)
	var oak_mat := ParaPBRMaterials.get_chess_oak_table()
	var leg_wood := ParaPBRMaterials.get_chess_walnut_wood()
	_add_static_box(party, "RooftopChessTable", Vector3(1.30, 0.08, 1.30), chess_pos + Vector3(0.0, 0.68, 0.0), Vector3.ZERO, oak_mat, true)
	_add_static_box(party, "RooftopChessBase", Vector3(1.12, 0.64, 1.12), chess_pos + Vector3(0.0, 0.32, 0.0), Vector3.ZERO, leg_wood, true)

	# Realistic Blender Halved-Drum Charcoal BBQ Party Station (sizzling embers, sparks, rotating skewers & buffet!)
	var bbq_pos := Vector3(4.2, ROOF_Y, -4.85)
	if _try_spawn_glb(party, "res://models/rooftop_bbq_grill.glb", "BlenderBBQGrill", bbq_pos, Vector3.ZERO, Vector3.ONE):
		_add_invisible_wall(party, "BBQGrillCol", Vector3(1.16, 0.92, 0.62), bbq_pos + Vector3(0.0, 0.46, 0.0))
	else:
		_add_static_box(party, "BBQGrillBody", Vector3(1.10, 0.82, 0.54), bbq_pos + Vector3(0.0, 0.41, 0.0), Vector3.ZERO, grill_iron, true)
		_add_visual_box(party, "BBQCoals", Vector3(0.96, 0.06, 0.42), bbq_pos + Vector3(0.0, 0.83, 0.0), coal_glow)

	# Rotating sizzling kabab skewers + glowing charcoal ember light + flying sparks!
	_bbq_skewer_rack = Node3D.new()
	_bbq_skewer_rack.position = bbq_pos + Vector3(0.0, 0.90, 0.0)
	party.add_child(_bbq_skewer_rack)
	var kabab_m := _mat("bbq_kabab", Color(0.58, 0.22, 0.10), 0.52)
	var skewer_m := _mat("bbq_steel", Color(0.82, 0.84, 0.86), 0.3, 0.8)
	for ki in range(4):
		var kx := -0.32 + float(ki) * 0.21
		_add_visual_box(_bbq_skewer_rack, "Skewer", Vector3(0.014, 0.014, 0.54), Vector3(kx, 0.0, 0.0), skewer_m)
		for kz in [-0.14, 0.0, 0.14]:
			_add_smooth_sphere(_bbq_skewer_rack, "Tikka", 0.036, Vector3(kx, 0.0, kz), kabab_m, Vector3(1.0, 0.85, 1.35))

	_bbq_ember_light = OmniLight3D.new()
	_bbq_ember_light.position = bbq_pos + Vector3(0.0, 1.05, 0.05)
	_bbq_ember_light.light_color = Color(1.0, 0.44, 0.12)
	_bbq_ember_light.light_energy = 2.1
	_bbq_ember_light.omni_range = 5.2
	_bbq_ember_light.shadow_enabled = false
	party.add_child(_bbq_ember_light)

	_add_bbq_smoke(party, bbq_pos + Vector3(0.0, 0.96, 0.0))
	_add_bbq_sparks(party, bbq_pos + Vector3(0.0, 0.90, 0.0))

	# Side BBQ Party Serving Table with plates & chilled drinks!
	var buf_pos := Vector3(5.45, ROOF_Y, -5.05)
	_add_static_box(party, "BBQBuffetTable", Vector3(0.95, 0.72, 0.52), buf_pos + Vector3(0.0, 0.36, 0.0), Vector3.ZERO, _mat("party_wood", Color(0.42, 0.26, 0.14), 0.8), true)
	for plx in [-0.24, 0.04]:
		_add_smooth_sphere(party, "BBQPlate", 0.12, buf_pos + Vector3(plx, 0.74, 0.0), _mat("plate_white", Color(0.96, 0.95, 0.92), 0.35), Vector3(1.0, 0.18, 1.0))
		_add_smooth_sphere(party, "PlateKabab", 0.045, buf_pos + Vector3(plx, 0.77, 0.0), kabab_m, Vector3(1.4, 0.7, 0.9))
	_add_visual_box(party, "BBQJuiceBottle", Vector3(0.08, 0.24, 0.08), buf_pos + Vector3(0.30, 0.84, 0.0), _mat("mango_bottle", Color(0.96, 0.68, 0.12), 0.25))

	_build_fairy_light_canopy(party, "EastFairyLights", Vector3(4.5, ROOF_Y, -3.55), 5.0, 3.4)

	# SOUTH-LEFT ROOF: Colorful 3D সাপ-লুডু (Snakes & Ladders) Board Game Table + Lounge Bench!
	_add_visual_box(party, "SouthLeftRug", Vector3(3.2, 0.03, 2.4), Vector3(-3.8, ROOF_Y + 0.02, 9.2), cushion_teal)
	var sl_pos := Vector3(-3.8, ROOF_Y, 9.2)
	_add_static_box(party, "ShapLudoTable", Vector3(1.18, 0.64, 1.18), sl_pos + Vector3(0.0, 0.32, 0.0), Vector3.ZERO, _mat("party_wood", Color(0.42, 0.26, 0.14), 0.8), true)
	_add_visual_box(party, "ShapLudoBoard", Vector3(0.86, 0.03, 0.86), sl_pos + Vector3(0.0, 0.655, 0.0), _mat("sl_board_gold", Color(0.96, 0.88, 0.56), 0.45))
	_add_visual_box(party, "ShapLudoLadder", Vector3(0.08, 0.036, 0.62), sl_pos + Vector3(-0.18, 0.66, 0.0), _mat("sl_ladder", Color(0.56, 0.32, 0.12), 0.6))
	_add_visual_box(party, "ShapLudoSnake", Vector3(0.09, 0.036, 0.56), sl_pos + Vector3(0.20, 0.66, 0.04), _mat("sl_snake", Color(0.12, 0.68, 0.28), 0.5))
	if _try_spawn_glb(party, "res://models/wooden_adda_bench.glb", "SouthLeftBench", Vector3(-3.8, ROOF_Y, 10.55), Vector3(0.0, 180.0, 0.0), Vector3.ONE):
		_add_invisible_wall(party, "SouthLeftBenchCol", Vector3(1.56, 0.48, 0.48), Vector3(-3.8, ROOF_Y + 0.24, 10.55))
	_build_fairy_light_canopy(party, "SouthLeftLights", Vector3(-3.8, ROOF_Y, 9.2), 5.2, 4.0)

	# SOUTH-RIGHT ROOF: Traditional Bengali ষোল গুটি (Sholo Guti — 16 Beads) Table + Chill Bench!
	_add_visual_box(party, "SouthRightRug", Vector3(3.2, 0.03, 2.4), Vector3(4.6, ROOF_Y + 0.02, 9.2), rug_red)
	var sg_pos := Vector3(4.6, ROOF_Y, 9.2)
	_add_static_box(party, "SholoGutiTable", Vector3(1.22, 0.64, 1.10), sg_pos + Vector3(0.0, 0.32, 0.0), Vector3.ZERO, _mat("party_wood", Color(0.42, 0.26, 0.14), 0.8), true)
	_add_visual_box(party, "SholoGutiBoard", Vector3(0.94, 0.03, 0.74), sg_pos + Vector3(0.0, 0.655, 0.0), ParaPBRMaterials.get_chess_maple_wood())
	var sg_red := _mat("sg_bead_r", Color(0.84, 0.16, 0.22), 0.35)
	var sg_teal := _mat("sg_bead_t", Color(0.08, 0.56, 0.50), 0.35)
	for bi in range(4):
		_add_smooth_sphere(party, "SGRed", 0.028, sg_pos + Vector3(-0.24 + float(bi) * 0.16, 0.685, 0.22), sg_red, Vector3(1.0, 0.6, 1.0))
		_add_smooth_sphere(party, "SGTeal", 0.028, sg_pos + Vector3(-0.24 + float(bi) * 0.16, 0.685, -0.22), sg_teal, Vector3(1.0, 0.6, 1.0))
	if _try_spawn_glb(party, "res://models/wooden_adda_bench.glb", "SouthRightBench", Vector3(4.6, ROOF_Y, 10.55), Vector3(0.0, 180.0, 0.0), Vector3.ONE):
		_add_invisible_wall(party, "SouthRightBenchCol", Vector3(1.56, 0.48, 0.48), Vector3(4.6, ROOF_Y + 0.24, 10.55))
	_build_fairy_light_canopy(party, "SouthRightLights", Vector3(4.6, ROOF_Y, 9.2), 5.2, 4.0)

	# Two lightweight shadowless warm festive rooftop OmniLights (automatically turn OFF in daytime!)
	for l_pos in [Vector3(-4.2, ROOF_Y + 2.4, -3.5), Vector3(4.6, ROOF_Y + 2.4, -3.5)]:
		var p_light := OmniLight3D.new()
		p_light.position = l_pos
		p_light.light_color = Color(1.0, 0.72, 0.46)
		p_light.light_energy = 2.4
		p_light.omni_range = 13.0
		p_light.shadow_enabled = false
		party.add_child(p_light)
		_rooftop_lights.append(p_light)

	# Pure Bangla Rooftop Ad Billboards mounted on steel rooftop frames!
	_build_rooftop_billboard(party, "WestRoofAd", Vector3(-6.45, ROOF_Y + 2.35, -3.55), Vector3(0.0, 90.0, 0.0), Vector2(3.4, 1.35), Color(0.74, 0.12, 0.24), Color(1.0, 0.82, 0.24), "বল্টু মামার গলি উৎসব\nছাদে লাইভ আড্ডা ও লুডু!")
	_build_rooftop_billboard(party, "EastRoofAd", Vector3(7.25, ROOF_Y + 2.35, -3.55), Vector3(0.0, -90.0, 0.0), Vector2(3.4, 1.35), Color(0.92, 0.54, 0.08), Color(0.14, 0.62, 0.24), "দেশি আমের জুস\nঠান্ডা ঠান্ডা মিষ্টি স্বাদ")
	_build_rooftop_billboard(party, "KnowwMeRoofAd", Vector3(-3.8, ROOF_Y + 2.35, 11.45), Vector3(0.0, 180.0, 0.0), Vector2(4.4, 1.40), Color(0.18, 0.10, 0.42), Color(0.40, 0.92, 1.0), "KnowwMe অ্যাপ • knowwme.com\nবন্ধুদের সাথে শান্ত ফোকাস ও কাজের পরিবেশ!")
	_build_rooftop_billboard(party, "SouthRightRoofAd", Vector3(4.6, ROOF_Y + 2.35, 11.45), Vector3(0.0, 180.0, 0.0), Vector2(4.2, 1.35), Color(0.46, 0.10, 0.42), Color(0.24, 0.90, 0.88), "ছাদ বারবিকিউ ও গানের আসর\nগরম কাবাব ও জমে ওঠা আড্ডা")


func _build_rooftop_billboard(parent: Node3D, b_name: String, pos: Vector3, rot_deg: Vector3, dims: Vector2, bg_col: Color, trim_col: Color, text_str: String) -> void:
	var bb := Node3D.new()
	bb.name = b_name
	bb.position = pos
	bb.rotation_degrees = rot_deg
	parent.add_child(bb)

	var steel := _mat("billboard_steel", Color(0.25, 0.28, 0.30), 0.6, 0.5)
	var bg_m := _emissive_mat("bb_bg_" + b_name, bg_col, 0.45)
	var tr_m := _emissive_mat("bb_tr_" + b_name, trim_col, 0.95)

	# Twin steel legs anchored down to rooftop floor
	_add_visual_box(bb, "LegL", Vector3(0.10, 2.35, 0.10), Vector3(-dims.x * 0.36, -1.18, 0.0), steel)
	_add_visual_box(bb, "LegR", Vector3(0.10, 2.35, 0.10), Vector3(dims.x * 0.36, -1.18, 0.0), steel)
	_add_visual_box(bb, "Border", Vector3(dims.x + 0.14, dims.y + 0.14, 0.10), Vector3.ZERO, tr_m)
	_add_visual_box(bb, "Board", Vector3(dims.x, dims.y, 0.12), Vector3.ZERO, bg_m)

	var bn_font: Font = load("res://fonts/KohinoorBangla.ttc") if ResourceLoader.exists("res://fonts/KohinoorBangla.ttc") else null
	for dir_z in [0.075, -0.075]:
		var lbl := Label3D.new()
		if bn_font:
			lbl.font = bn_font
		lbl.text = text_str
		lbl.position = Vector3(0.0, 0.0, dir_z)
		if dir_z < 0.0:
			lbl.rotation_degrees.y = 180.0
		lbl.font_size = 38
		lbl.pixel_size = 0.0046
		lbl.shaded = false
		lbl.modulate = Color(1.0, 0.98, 0.90)
		lbl.outline_size = 7
		lbl.outline_modulate = Color(0.06, 0.07, 0.09)
		bb.add_child(lbl)


func _build_sky_bridge(parent: Node3D, b_name: String, center: Vector3, length: float, width: float, yaw_deg: float) -> void:
	var br := Node3D.new()
	br.name = b_name
	br.position = center
	br.rotation_degrees.y = yaw_deg
	parent.add_child(br)

	var plank_mat := _mat("bridge_bamboo_wood", Color(0.48, 0.32, 0.17), 0.84)
	var rail_mat := _mat("bridge_rail", Color(0.24, 0.30, 0.32), 0.65, 0.35)

	# Solid walkable deck flush with ROOF_Y!
	_add_static_box(br, "Deck", Vector3(length, 0.14, width), Vector3(0.0, -0.07, 0.0), Vector3.ZERO, plank_mat, true)

	# Solid side safety guardrails (prevents player from ever slipping off while crossing roofs!)
	for sz in [-width * 0.5 + 0.06, width * 0.5 - 0.06]:
		_add_static_box(br, "Rail", Vector3(length, 0.92, 0.10), Vector3(0.0, 0.46, sz), Vector3.ZERO, rail_mat, false)

	# Festive overhead fairy bulbs along the bridge so it glows brightly at night!
	var bulb_count := maxi(3, int(length / 1.4))
	var colors := [Color(1.0, 0.80, 0.25), Color(0.98, 0.28, 0.56), Color(0.22, 0.88, 0.86), Color(0.36, 0.94, 0.42)]
	for i in range(bulb_count):
		var bx := -length * 0.42 + (length * 0.84) * (float(i) / float(maxi(1, bulb_count - 1)))
		var b_mat := _emissive_mat("bridge_bulb_%d" % (i % colors.size()), colors[i % colors.size()], 2.4)
		if not _party_bulbs.has(b_mat):
			_party_bulbs.append(b_mat)
		_add_smooth_sphere(br, "BridgeLight_%d" % i, 0.075, Vector3(bx, 1.05, -width * 0.5 + 0.06), b_mat, Vector3.ONE)
		_add_smooth_sphere(br, "BridgeLightB_%d" % i, 0.075, Vector3(bx, 1.05, width * 0.5 - 0.06), b_mat, Vector3.ONE)


func _build_fairy_light_canopy(parent: Node3D, c_name: String, center: Vector3, span_x: float, span_z: float) -> void:
	var canopy := Node3D.new()
	canopy.name = c_name
	canopy.position = center
	parent.add_child(canopy)

	var pole_mat := _mat("party_pole", Color(0.28, 0.24, 0.20), 0.78)
	var colors := [Color(1.0, 0.82, 0.24), Color(0.98, 0.24, 0.54), Color(0.18, 0.88, 0.92), Color(0.32, 0.94, 0.42)]

	# 4 thin corner poles holding up string lights
	for sx in [-span_x * 0.5, span_x * 0.5]:
		for sz in [-span_z * 0.5, span_z * 0.5]:
			_add_visual_box(canopy, "CornerPole", Vector3(0.06, 2.6, 0.06), Vector3(sx, 1.3, sz), pole_mat)

	# 2 crisscrossing overhead strings of colorful Moricbati bulbs + party bunting flags!
	var steps := 7
	for strand in range(2):
		for i in range(steps):
			var u := float(i) / float(steps - 1)
			var px := lerpf(-span_x * 0.48, span_x * 0.48, u)
			var pz := lerpf(-span_z * 0.48, span_z * 0.48, u if strand == 0 else (1.0 - u))
			var sag := -sin(PI * u) * 0.36
			var b_mat := _emissive_mat("party_bulb_%d" % ((i + strand) % colors.size()), colors[(i + strand) % colors.size()], 2.6)
			if not _party_bulbs.has(b_mat):
				_party_bulbs.append(b_mat)
			_add_smooth_sphere(canopy, "Bulb", 0.075, Vector3(px, 2.52 + sag, pz), b_mat, Vector3.ONE)


func _add_bbq_smoke(parent: Node3D, pos: Vector3) -> void:
	var smoke := CPUParticles3D.new()
	smoke.name = "BBQSmoke"
	smoke.position = pos
	smoke.emitting = true
	smoke.amount = 10
	smoke.lifetime = 2.0
	smoke.direction = Vector3(0.15, 1.0, 0.0)
	smoke.spread = 28.0
	smoke.gravity = Vector3(0.0, 0.30, 0.0)
	smoke.initial_velocity_min = 0.14
	smoke.initial_velocity_max = 0.28

	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	sm.radial_segments = 8
	sm.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_color = Color(0.92, 0.90, 0.88, 0.30)
	sm.material = mat
	smoke.mesh = sm
	parent.add_child(smoke)
	_bbq_smoke = smoke


func _add_bbq_sparks(parent: Node3D, pos: Vector3) -> void:
	var sp := CPUParticles3D.new()
	sp.name = "BBQEmberSparks"
	sp.position = pos
	sp.emitting = true
	sp.amount = 14
	sp.lifetime = 1.15
	sp.direction = Vector3(0.0, 1.0, 0.0)
	sp.spread = 36.0
	sp.gravity = Vector3(0.0, -0.45, 0.0)
	sp.initial_velocity_min = 0.55
	sp.initial_velocity_max = 1.15
	var sm := SphereMesh.new()
	sm.radius = 0.022
	sm.height = 0.044
	sm.radial_segments = 6
	sm.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.58, 0.14)
	sm.material = mat
	sp.mesh = sm
	parent.add_child(sp)
	_bbq_sparks = sp

#endregion

#region Tea Stall Internal Playzone (Indoor Back-Room Carrom & Adda Lounge)

func _build_tea_stall_internal_playzone(parent: Node3D) -> void:
	var room := Node3D.new()
	room.name = "TeaStallInternalPlayzone"
	room.position = Vector3(0.0, 0.0, -10.0)
	parent.add_child(room)

	var floor_mat := ParaPBRMaterials.get_indoor_bengali_tile()
	var wall_mat := ParaPBRMaterials.get_weathered_plaster("indoor_cream", Color(0.84, 0.74, 0.58))
	var wainscot_mat := _mat("indoor_wood_panel", Color(0.11, 0.36, 0.34), 0.78)
	var trim_wood := _mat("indoor_trim_teak", Color(0.26, 0.15, 0.08), 0.72)
	var ceiling_mat := _mat("indoor_ceiling", Color(0.30, 0.22, 0.16), 0.90)
	var wood_mat := _mat("indoor_furniture_wood", Color(0.42, 0.26, 0.14), 0.76)
	var rug_mat := _mat("indoor_rug", Color(0.68, 0.16, 0.20), 0.88)
	var rug_gold := _mat("indoor_rug_gold", Color(0.92, 0.72, 0.22), 0.85)
	var carrom_frame := _mat("indoor_carrom_frame", Color(0.20, 0.11, 0.06), 0.58)
	var carrom_board := _mat("indoor_carrom_surface", Color(0.94, 0.85, 0.66), 0.38)
	var poster_gold := _mat("poster_gold", Color(0.92, 0.72, 0.20), 0.55)
	var poster_crimson := _mat("poster_crimson", Color(0.76, 0.14, 0.22), 0.6)
	var door_mat := _mat("indoor_door_wood", Color(0.34, 0.20, 0.11), 0.8)
	var shade_green := _mat("enamel_lamp_green", Color(0.08, 0.42, 0.24), 0.38, 0.25)

	# Room shell: 7.4m wide x 3.4m tall x 5.8m deep (floor top at y = 0.12)
	_add_static_box(room, "Floor", Vector3(7.6, 0.24, 6.0), Vector3(0.0, 0.0, 0.0), Vector3.ZERO, floor_mat, false)
	_add_static_box(room, "Ceiling", Vector3(7.6, 0.16, 6.0), Vector3(0.0, 3.48, 0.0), Vector3.ZERO, ceiling_mat, false)

	# Architectural dark teak ceiling rafters!
	for rx in [-2.6, -1.3, 0.0, 1.3, 2.6]:
		_add_visual_box(room, "CeilingRafter", Vector3(0.14, 0.16, 5.7), Vector3(rx, 3.34, 0.0), trim_wood)

	# 4 Solid enclosing walls + teal lower paneling + wooden chair-rail molding
	_add_static_box(room, "NorthWall", Vector3(7.6, 3.4, 0.20), Vector3(0.0, 1.80, -2.90), Vector3.ZERO, wall_mat, false)
	_add_static_box(room, "SouthWall", Vector3(7.6, 3.4, 0.20), Vector3(0.0, 1.80, 2.90), Vector3.ZERO, wall_mat, false)
	_add_static_box(room, "WestWall", Vector3(0.20, 3.4, 5.8), Vector3(-3.70, 1.80, 0.0), Vector3.ZERO, wall_mat, false)
	_add_static_box(room, "EastWall", Vector3(0.20, 3.4, 5.8), Vector3(3.70, 1.80, 0.0), Vector3.ZERO, wall_mat, false)

	_add_visual_box(room, "PanelN", Vector3(7.3, 1.15, 0.04), Vector3(0.0, 0.68, -2.78), wainscot_mat)
	_add_visual_box(room, "PanelS", Vector3(7.3, 1.15, 0.04), Vector3(0.0, 0.68, 2.78), wainscot_mat)
	_add_visual_box(room, "PanelW", Vector3(0.04, 1.15, 5.5), Vector3(-3.58, 0.68, 0.0), wainscot_mat)
	_add_visual_box(room, "PanelE", Vector3(0.04, 1.15, 5.5), Vector3(3.58, 0.68, 0.0), wainscot_mat)
	_add_visual_box(room, "RailN", Vector3(7.3, 0.06, 0.07), Vector3(0.0, 1.26, -2.77), trim_wood)
	_add_visual_box(room, "RailS", Vector3(7.3, 0.06, 0.07), Vector3(0.0, 1.26, 2.77), trim_wood)
	_add_visual_box(room, "RailW", Vector3(0.07, 0.06, 5.5), Vector3(-3.57, 1.26, 0.0), trim_wood)
	_add_visual_box(room, "RailE", Vector3(0.07, 0.06, 5.5), Vector3(3.57, 1.26, 0.0), trim_wood)

	# Cozy woven floor mat + realistic Blender 3D Carrom Table Set at center!
	_add_visual_box(room, "CenterRug", Vector3(3.0, 0.02, 2.6), Vector3(0.0, 0.13, 0.0), rug_mat)
	_add_visual_box(room, "CenterRugTrim", Vector3(2.6, 0.024, 2.2), Vector3(0.0, 0.132, 0.0), rug_gold)
	if _try_spawn_glb(room, "res://models/carrom_table_set.glb", "BlenderIndoorCarrom", Vector3(0.0, 0.12, 0.0), Vector3.ZERO, Vector3(1.06, 1.0, 1.06)):
		_add_invisible_wall(room, "IndoorCarromTableCol", Vector3(1.30, 0.80, 1.30), Vector3(0.0, 0.52, 0.0))
	else:
		_add_static_box(room, "IndoorCarromTable", Vector3(1.26, 0.72, 1.26), Vector3(0.0, 0.48, 0.0), Vector3.ZERO, wood_mat, true)
		_add_visual_box(room, "IndoorCarromFrame", Vector3(0.92, 0.05, 0.92), Vector3(0.0, 0.865, 0.0), carrom_frame)
		_add_visual_box(room, "IndoorCarromBoard", Vector3(0.78, 0.02, 0.78), Vector3(0.0, 0.892, 0.0), carrom_board)
		_add_smooth_sphere(room, "IndoorCarromQueen", 0.04, Vector3(0.0, 0.915, 0.0), poster_crimson, Vector3(1.0, 0.4, 1.0))

	# Realistic Blender Wooden Adda Benches (North Opponent, East Lounge, South-West Chill Corner!)
	if _try_spawn_glb(room, "res://models/wooden_adda_bench.glb", "OpponentBench", Vector3(0.0, 0.12, -1.08), Vector3.ZERO, Vector3.ONE):
		_add_invisible_wall(room, "OpponentBenchCol", Vector3(1.56, 0.48, 0.48), Vector3(0.0, 0.36, -1.08))
	else:
		_add_static_box(room, "OpponentBench", Vector3(1.45, 0.42, 0.42), Vector3(0.0, 0.33, -1.05), Vector3.ZERO, wood_mat, true)

	if _try_spawn_glb(room, "res://models/wooden_adda_bench.glb", "SideBenchEast", Vector3(2.45, 0.12, -0.25), Vector3(0.0, -90.0, 0.0), Vector3(1.12, 1.0, 1.0)):
		_add_invisible_wall(room, "SideBenchEastCol", Vector3(0.48, 0.48, 1.78), Vector3(2.45, 0.36, -0.25))
	else:
		_add_static_box(room, "SideBenchEast", Vector3(0.45, 0.42, 1.85), Vector3(2.35, 0.33, -0.25), Vector3.ZERO, wood_mat, true)

	if _try_spawn_glb(room, "res://models/wooden_adda_bench.glb", "LoungeBenchSW", Vector3(-1.65, 0.12, 2.05), Vector3(0.0, 180.0, 0.0), Vector3.ONE):
		_add_invisible_wall(room, "LoungeBenchSWCol", Vector3(1.56, 0.48, 0.48), Vector3(-1.65, 0.36, 2.05))

	# Realistic Blender Indoor Tea Bar & Glowing Glass Snack Showcase on West Wall!
	if _try_spawn_glb(room, "res://models/indoor_tea_bar.glb", "BlenderIndoorTeaBar", Vector3(-2.85, 0.12, -0.35), Vector3(0.0, 90.0, 0.0), Vector3(1.06, 1.0, 1.0)):
		_add_invisible_wall(room, "IndoorTeaBarCol", Vector3(0.84, 1.18, 2.48), Vector3(-2.85, 0.71, -0.35))
	else:
		_add_static_box(room, "IndoorTeaBar", Vector3(0.72, 0.90, 2.55), Vector3(-2.85, 0.57, -0.35), Vector3.ZERO, wood_mat, true)
	_add_visual_box(room, "WallShelf", Vector3(0.32, 0.06, 2.4), Vector3(-3.42, 1.92, -0.35), trim_wood)

	# Decorative Indoor Corner Potted Plants!
	var pot_m := _mat("indoor_pot", Color(0.68, 0.34, 0.20), 0.85)
	var leaf_m := _mat("indoor_leaf", Color(0.16, 0.48, 0.20), 0.78)
	for pp in [Vector3(3.15, 0.12, -2.35), Vector3(-3.15, 0.12, 2.30)]:
		_add_visual_box(room, "CornerPot", Vector3(0.36, 0.38, 0.36), pp + Vector3(0.0, 0.19, 0.0), pot_m)
		_add_smooth_sphere(room, "CornerPlantA", 0.30, pp + Vector3(0.0, 0.62, 0.0), leaf_m, Vector3(1.0, 1.25, 1.0))
		_add_smooth_sphere(room, "CornerPlantB", 0.22, pp + Vector3(0.12, 0.82, 0.08), leaf_m, Vector3(1.0, 1.0, 1.0))

	# Framed Para Posters, Vintage Wall Clock & Glowing Indoor Playzone Signboard
	_add_visual_box(room, "PosterFrame1", Vector3(1.15, 0.82, 0.04), Vector3(-1.95, 2.05, -2.76), poster_gold)
	_add_visual_box(room, "PosterArt1", Vector3(1.02, 0.70, 0.05), Vector3(-1.95, 2.05, -2.75), poster_crimson)
	_add_visual_box(room, "PosterFrame2", Vector3(1.15, 0.82, 0.04), Vector3(1.95, 2.05, -2.76), poster_gold)
	_add_visual_box(room, "PosterArt2", Vector3(1.02, 0.70, 0.05), Vector3(1.95, 2.05, -2.75), wainscot_mat)
	# Vintage round brass wall clock on East Wall
	_add_smooth_sphere(room, "WallClockRim", 0.26, Vector3(3.56, 2.25, -0.25), poster_gold, Vector3(0.18, 1.0, 1.0))
	_add_smooth_sphere(room, "WallClockFace", 0.22, Vector3(3.54, 2.25, -0.25), _mat("clock_face", Color(0.96, 0.94, 0.88), 0.5), Vector3(0.16, 1.0, 1.0))

	var sign_lbl := Label3D.new()
	if ResourceLoader.exists("res://fonts/KohinoorBangla.ttc"):
		sign_lbl.font = load("res://fonts/KohinoorBangla.ttc")
	sign_lbl.text = "বল্টু মামার টং প্লে-জোন\nক্যারম • চা • আড্ডা"
	sign_lbl.position = Vector3(0.0, 2.48, -2.72)
	sign_lbl.font_size = 34
	sign_lbl.pixel_size = 0.0042
	sign_lbl.shaded = false
	sign_lbl.modulate = Color(1.0, 0.88, 0.40)
	sign_lbl.outline_size = 8
	sign_lbl.outline_modulate = Color(0.18, 0.08, 0.04)
	room.add_child(sign_lbl)

	# Exit Doorway frame on South-East wall
	_add_visual_box(room, "ExitDoorFrame", Vector3(1.30, 2.30, 0.12), Vector3(2.35, 1.27, 2.76), trim_wood)
	_add_visual_box(room, "ExitDoor", Vector3(1.12, 2.18, 0.08), Vector3(2.35, 1.22, 2.78), door_mat)
	var exit_lbl := Label3D.new()
	if ResourceLoader.exists("res://fonts/KohinoorBangla.ttc"):
		exit_lbl.font = load("res://fonts/KohinoorBangla.ttc")
	exit_lbl.text = "পাড়ার রাস্তায় ফিরুন"
	exit_lbl.position = Vector3(2.35, 2.52, 2.70)
	exit_lbl.rotation_degrees.y = 180.0
	exit_lbl.font_size = 26
	exit_lbl.pixel_size = 0.0040
	exit_lbl.shaded = false
	exit_lbl.modulate = Color(0.95, 0.90, 0.56)
	room.add_child(exit_lbl)

	# Hanging green enamel dome lampshades + warm bulbs + 2 lightweight indoor OmniLights
	var bulb_mat := _emissive_mat("indoor_bulb_glow", Color(1.0, 0.84, 0.48), 4.4)
	for lx in [-1.45, 1.45]:
		_add_visual_box(room, "LampCord", Vector3(0.02, 0.50, 0.02), Vector3(lx, 3.22, 0.0), trim_wood)
		_add_smooth_sphere(room, "LampShade", 0.22, Vector3(lx, 2.98, 0.0), shade_green, Vector3(1.0, 0.42, 1.0))
		_add_smooth_sphere(room, "IndoorBulb", 0.075, Vector3(lx, 2.90, 0.0), bulb_mat, Vector3.ONE)
		var l := OmniLight3D.new()
		l.position = Vector3(lx, 2.72, 0.0)
		l.light_color = Color(1.0, 0.78, 0.44)
		l.light_energy = 2.65
		l.omni_range = 9.5
		l.shadow_enabled = false
		room.add_child(l)

#endregion

#region Material & Primitive Helpers

func _try_spawn_glb(parent: Node3D, res_path: String, node_name: String, pos: Vector3, rot_deg: Vector3, scl: Vector3) -> bool:
	if not ResourceLoader.exists(res_path):
		return false
	var packed := load(res_path) as PackedScene
	if packed == null:
		return false
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return false
	inst.name = node_name
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.scale = scl
	parent.add_child(inst)
	return true


func _mat(key: String, color: Color, roughness: float = 0.88, metallic: float = 0.0) -> StandardMaterial3D:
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


func _add_static_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, rot_deg: Vector3, mat: Material, cast_shadows: bool) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.rotation_degrees = rot_deg
	parent.add_child(body)

	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mi)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	return body


func _add_invisible_wall(parent: Node3D, node_name: String, size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	parent.add_child(body)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)


func _add_visual_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _add_smooth_sphere(parent: Node3D, node_name: String, radius: float, pos: Vector3, mat: Material, scl: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 14
	mesh.rings = 8
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

#endregion
