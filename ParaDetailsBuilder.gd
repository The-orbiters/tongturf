@tool
class_name ParaDetailsBuilder
extends Node3D
## Modular procedural neighborhood detail builder and Time-of-Day controller
## for the "ParaTongWorld" 3D scene (Godot 4.3+, Compatibility / WebGL 2.0 / Android).
##
## Attach this script to any Node3D child inside ParaTongWorld. All props are
## generated purely from built-in 3D primitives (BoxMesh, CylinderMesh, SphereMesh)
## with shared materials and low polygon budgets for mobile and web performance.

enum TimeOfDayMood {
	AFTERNOON_SUN,
	EVENING_ADDA,
	WINTER_FOG_NIGHT,
}

#region Exported Configuration

@export_group("Time of Day & Weather")
## One-click mood switcher (updates live in the Godot Editor and at runtime).
@export var mood: TimeOfDayMood = TimeOfDayMood.AFTERNOON_SUN:
	set(value):
		mood = value
		if is_inside_tree():
			apply_mood(mood)

## Creates a fallback DirectionalLight3D / WorldEnvironment if the scene lacks one.
@export var create_fallback_environment_if_missing: bool = true

## Adds a subtle, cozy tungsten voltage fluctuation at runtime during evening/night.
@export var enable_subtle_bulb_flicker: bool = true

@export_group("Scene References (Optional)")
## Leave empty to auto-discover the first DirectionalLight3D in the current scene.
@export var sun_light_path: NodePath
## Leave empty to auto-discover the first WorldEnvironment in the current scene.
@export var world_environment_path: NodePath
## Optional: link an existing Tong OmniLight3D to sync alongside the built-in hanging bulb.
@export var external_tong_bulb_path: NodePath

@export_group("Tong Stall Anchors")
## Surface center of the Tong counter top (props rest directly on this Y plane).
@export var tong_counter_pos: Vector3 = Vector3(0.0, 0.92, 0.0)
## Underside of the Tong tin roof eaves where bananas and the tungsten bulb hang.
@export var tong_roof_underside_pos: Vector3 = Vector3(0.0, 2.35, 0.35)
## Position of the hanging glowing menu board near the Tong front.
@export var tong_menu_board_pos: Vector3 = Vector3(-1.18, 1.92, 0.48)
## Build the hanging bare tungsten bulb + cord under the Tong roof.
@export var build_tong_tungsten_bulb: bool = true

@export_group("Goli & Para Street Anchors")
## Parked cycle rickshaw position along the goli road edge.
@export var rickshaw_pos: Vector3 = Vector3(3.35, 0.0, 2.05)
@export_range(-180.0, 180.0, 1.0) var rickshaw_yaw_deg: float = -14.0

## Local grocery (Mudir Dokan) shutter storefront next to the Tong stall.
@export var mudir_dokan_pos: Vector3 = Vector3(-4.1, 0.0, -0.35)
@export_range(-180.0, 180.0, 1.0) var mudir_dokan_yaw_deg: float = 0.0

## Concrete speed breaker center positions along the goli road.
@export var speed_breaker_positions: Array[Vector3] = [
	Vector3(-1.4, 0.0, 3.65),
	Vector3(6.6, 0.0, 3.65),
]
## Width of the goli road used to span each speed breaker.
@export_range(1.8, 8.0, 0.1) var goli_road_width: float = 3.8
## Yaw rotation (degrees) for speed breakers (0 = spans X axis, 90 = spans Z axis).
@export_range(-180.0, 180.0, 1.0) var speed_breaker_yaw_deg: float = 90.0

## Electric pole base position and height of the warm streetlamp fixture.
@export var electric_pole_pos: Vector3 = Vector3(4.35, 0.0, 1.35)
@export_range(2.8, 8.0, 0.1) var streetlamp_height: float = 4.6
@export_range(-180.0, 180.0, 1.0) var streetlamp_arm_yaw_deg: float = 0.0
## Uncheck if your scene already includes an electric pole mesh and you only want the lamp + glow.
@export var build_electric_pole_mesh: bool = true

## Roadside potted plants and shrubs along goli edges.
@export var roadside_plant_positions: Array[Vector3] = [
	Vector3(-2.15, 0.0, 0.65),
	Vector3(1.85, 0.0, 0.55),
	Vector3(-6.05, 0.0, 0.72),
	Vector3(5.6, 0.0, 5.45),
]

## Potted trees and bougainvillea perched on surrounding para building rooftops.
@export var rooftop_plant_positions: Array[Vector3] = [
	Vector3(-6.2, 6.2, -1.95),
	Vector3(-2.1, 6.2, -1.95),
	Vector3(2.2, 6.2, -2.0),
	Vector3(6.8, 6.2, -2.0),
	Vector3(-5.2, 6.2, 7.2),
]

@export_group("Editor Utilities")
## Toggle this checkbox in the Inspector to rebuild all procedural props after editing positions.
@export var rebuild_now: bool = false:
	set(value):
		rebuild_now = false
		if value and is_inside_tree():
			rebuild_all()

## Show generated props inside the Godot Editor viewport.
@export var preview_in_editor: bool = true:
	set(value):
		preview_in_editor = value
		if is_inside_tree():
			rebuild_all()

#endregion

#region Internal State & Caches

const CONTAINER_NAME := "_ParaDetailsGenerated"
const FALLBACK_SUN_NAME := "_ParaFallbackSun"
const FALLBACK_ENV_NAME := "_ParaFallbackEnv"

var _container: Node3D
var _materials: Dictionary = {}
var _meshes: Dictionary = {}

# Dynamic lighting & mood-controlled references
var _tong_bulb_light: OmniLight3D
var _tong_bulb_mat: StandardMaterial3D
var _tong_halo_mesh: MeshInstance3D
var _tong_halo_mat: StandardMaterial3D

var _streetlamp_light: OmniLight3D
var _streetlamp_bulb_mat: StandardMaterial3D
var _streetlamp_halo_mesh: MeshInstance3D
var _streetlamp_halo_mat: StandardMaterial3D

var _menu_face_mat: StandardMaterial3D
var _kettle_steam_particles: CPUParticles3D
var _mudir_light: OmniLight3D

# 3D Atmospheric Mood Particles (Sunlit dust, Evening fireflies, Winter mist wisps)
var _sun_dust_particles: CPUParticles3D
var _evening_firefly_particles: CPUParticles3D
var _winter_mist_particles: CPUParticles3D

var _base_tong_energy: float = 2.6
var _flicker_time: float = 0.0

# Realistic Celestial Sky Shader (Sun, Clouds, Moon with craters & halo, Twinkling Stars, Night View)
var _sky_shader_mat: ShaderMaterial
var _sky_evening_cur: float = 0.0
var _sky_night_cur: float = 0.0
var _sky_evening_tgt: float = 0.0
var _sky_night_tgt: float = 0.0

#endregion


func _ready() -> void:
	rebuild_all()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	# Smoothly blend sky shader between Afternoon -> Sunset Evening -> Moonlit Starry Night!
	if is_instance_valid(_sky_shader_mat):
		var step := clampf(delta * 0.45, 0.0, 1.0)
		if absf(_sky_evening_cur - _sky_evening_tgt) > 0.001 or absf(_sky_night_cur - _sky_night_tgt) > 0.001:
			_sky_evening_cur = lerpf(_sky_evening_cur, _sky_evening_tgt, step)
			_sky_night_cur = lerpf(_sky_night_cur, _sky_night_tgt, step)
			_sky_shader_mat.set_shader_parameter("u_evening", _sky_evening_cur)
			_sky_shader_mat.set_shader_parameter("u_night", _sky_night_cur)

	if not enable_subtle_bulb_flicker or mood == TimeOfDayMood.AFTERNOON_SUN:
		return

	_flicker_time += delta
	# Lightweight organic tungsten micro-flicker (no allocations).
	var wave := sin(_flicker_time * 7.3) * 0.03 + sin(_flicker_time * 19.1) * 0.015
	var energy := maxf(0.0, _base_tong_energy * (1.0 + wave))
	if is_instance_valid(_tong_bulb_light):
		_tong_bulb_light.light_energy = energy
	var ext_bulb := _get_external_tong_bulb()
	if is_instance_valid(ext_bulb):
		ext_bulb.light_energy = energy


#region Public API

## Clears and regenerates all Tong stall props, goli street props, and applies the active mood.
func rebuild_all() -> void:
	_clear_generated()
	if Engine.is_editor_hint() and not preview_in_editor:
		apply_mood(mood)
		return

	_materials.clear()
	_meshes.clear()

	_container = Node3D.new()
	_container.name = CONTAINER_NAME
	add_child(_container)

	build_tong_stall_props(_container)
	build_goli_and_para_props(_container)
	_build_weather_atmosphere(_container)
	apply_mood(mood)


## Builds all Tong tea stall props under the provided parent node.
func build_tong_stall_props(parent: Node3D) -> void:
	var tong_root := Node3D.new()
	tong_root.name = "TongStallProps"
	parent.add_child(tong_root)

	# 1. Two hanging Sagar Kola banana bunches dangling under the front tin eaves
	_build_hanging_banana_bunch(tong_root, "BananaBunchLeft", tong_roof_underside_pos + Vector3(-0.62, 0.0, 0.10), 18.0, 0)
	_build_hanging_banana_bunch(tong_root, "BananaBunchRight", tong_roof_underside_pos + Vector3(0.68, 0.0, 0.06), -24.0, 1)

	# 2. Stacked terracotta clay cups (bhar) & roadside glass tea cups on the counter
	_build_tea_cups_and_tray(tong_root, tong_counter_pos + Vector3(-0.22, 0.0, 0.08))

	# 3. Aluminum kettle on a small burner with lightweight CPUParticles3D steam
	_build_steaming_kettle(tong_root, tong_counter_pos + Vector3(0.46, 0.0, -0.04))

	# 4. Classic wooden cash box (Cash Baksho) + red credit ledger (Baki Khata)
	_build_wooden_cash_box(tong_root, tong_counter_pos + Vector3(-0.78, 0.0, -0.08))

	# 5. Small glowing menu board mounted near the stall front
	_build_glowing_menu_board(tong_root, tong_menu_board_pos)

	# 6. Hanging bare tungsten bulb under the tin roof
	if build_tong_tungsten_bulb:
		_build_tong_tungsten_bulb(tong_root, tong_roof_underside_pos + Vector3(0.0, 0.0, -0.18))


## Builds all Goli & Para street props under the provided parent node.
func build_goli_and_para_props(parent: Node3D) -> void:
	var street_root := Node3D.new()
	street_root.name = "GoliAndParaProps"
	parent.add_child(street_root)

	# 1. Parked Bangladeshi/Indian cycle rickshaw along the road edge
	_build_cycle_rickshaw(street_root, rickshaw_pos, rickshaw_yaw_deg)

	# 2. Mudir Dokan (local grocery) corrugated shutter storefront next to the Tong
	_build_mudir_dokan_storefront(street_root, mudir_dokan_pos, mudir_dokan_yaw_deg)

	# 3. Concrete speed breakers with yellow/white warning stripes
	var breakers_root := Node3D.new()
	breakers_root.name = "SpeedBreakers"
	street_root.add_child(breakers_root)
	for i in range(speed_breaker_positions.size()):
		_build_speed_breaker(
			breakers_root,
			"SpeedBreaker_%d" % i,
			speed_breaker_positions[i],
			goli_road_width,
			speed_breaker_yaw_deg
		)

	# 4. Scattered roadside potted shrubs & bougainvillea + rooftop potted trees
	var plants_root := Node3D.new()
	plants_root.name = "ParaPlants"
	street_root.add_child(plants_root)
	for i in range(roadside_plant_positions.size()):
		_build_potted_plant(plants_root, "RoadsidePlant_%d" % i, roadside_plant_positions[i], false, i)
	for i in range(rooftop_plant_positions.size()):
		_build_potted_plant(plants_root, "RooftopTree_%d" % i, rooftop_plant_positions[i], true, i + 10)

	# 5. Electric pole with warm sodium-vapor streetlamp glow
	_build_streetlamp(street_root, electric_pole_pos, streetlamp_height, streetlamp_arm_yaw_deg)

	# 6. Roadside overhead & standing local Bangladeshi ad banners
	_build_roadside_ad_banners(street_root)


## Applies lighting, sky, depth fog, Tong tungsten bulb, streetlamp, and steam mood presets.
func apply_mood(target_mood: TimeOfDayMood) -> void:
	var sun := _resolve_directional_light()
	var world_env := _resolve_world_environment()
	var env := _ensure_environment(world_env) if is_instance_valid(world_env) else null
	var sky_mat := _ensure_celestial_sky(env) if is_instance_valid(env) else null

	# Preset values tailored for Compatibility renderer (depth fog + low light count).
	var sun_rot_deg: Vector3
	var sun_color: Color
	var sun_energy: float
	var sun_shadow_opacity: float

	var sky_top: Color
	var sky_horizon: Color
	var ground_bottom: Color
	var ground_horizon: Color
	var ambient_color: Color
	var ambient_energy: float

	var fog_enabled: bool
	var fog_color: Color
	var fog_energy: float
	var fog_density: float
	var fog_begin: float
	var fog_end: float
	var fog_curve: float
	var fog_sky_affect: float

	var tong_energy: float
	var tong_color: Color
	var tong_filament_emission: float
	var tong_halo_alpha: float
	var tong_halo_scale: float

	var lamp_energy: float
	var lamp_color: Color
	var lamp_bulb_emission: float
	var lamp_halo_alpha: float
	var lamp_halo_scale: float

	var menu_emission: float
	var steam_alpha_peak: float

	match target_mood:
		TimeOfDayMood.AFTERNOON_SUN:
			# Warm golden late-afternoon sun ("Bikeler Rod")
			sun_rot_deg = Vector3(-34.0, -48.0, 0.0)
			sun_color = Color(1.0, 0.91, 0.76)
			sun_energy = 1.45
			sun_shadow_opacity = 0.78

			sky_top = Color(0.24, 0.52, 0.80)
			sky_horizon = Color(0.92, 0.84, 0.70)
			ground_bottom = Color(0.24, 0.21, 0.18)
			ground_horizon = Color(0.70, 0.63, 0.54)
			ambient_color = Color(0.95, 0.89, 0.80)
			ambient_energy = 0.55

			fog_enabled = true
			fog_color = Color(0.91, 0.84, 0.73)
			fog_energy = 0.85
			fog_density = 0.35
			fog_begin = 28.0
			fog_end = 120.0
			fog_curve = 1.25
			fog_sky_affect = 0.25

			tong_energy = 0.0
			tong_color = Color(1.0, 0.82, 0.55)
			tong_filament_emission = 0.0
			tong_halo_alpha = 0.0
			tong_halo_scale = 0.5

			lamp_energy = 0.0
			lamp_color = Color(1.0, 0.72, 0.35)
			lamp_bulb_emission = 0.0
			lamp_halo_alpha = 0.0
			lamp_halo_scale = 0.6

			menu_emission = 0.08
			steam_alpha_peak = 0.30

		TimeOfDayMood.EVENING_ADDA:
			# Golden-violet dusk ("Shondhya Adda") — warm Tong & streetlamps come alive
			sun_rot_deg = Vector3(-11.0, -68.0, 0.0)
			sun_color = Color(1.0, 0.54, 0.28)
			sun_energy = 0.58
			sun_shadow_opacity = 0.62

			sky_top = Color(0.14, 0.17, 0.35)
			sky_horizon = Color(0.84, 0.44, 0.28)
			ground_bottom = Color(0.11, 0.09, 0.14)
			ground_horizon = Color(0.36, 0.24, 0.26)
			ambient_color = Color(0.45, 0.35, 0.48)
			ambient_energy = 0.38

			fog_enabled = true
			fog_color = Color(0.42, 0.28, 0.36)
			fog_energy = 0.65
			fog_density = 0.58
			fog_begin = 16.0
			fog_end = 74.0
			fog_curve = 1.1
			fog_sky_affect = 0.22

			tong_energy = 2.65
			tong_color = Color(1.0, 0.70, 0.32)
			tong_filament_emission = 4.2
			tong_halo_alpha = 0.16
			tong_halo_scale = 1.0

			lamp_energy = 2.25
			lamp_color = Color(1.0, 0.66, 0.26)
			lamp_bulb_emission = 3.6
			lamp_halo_alpha = 0.20
			lamp_halo_scale = 1.0

			menu_emission = 1.35
			steam_alpha_peak = 0.42

		TimeOfDayMood.WINTER_FOG_NIGHT:
			# Starry moonlit winter night ("Kuasha Shiter Raat") — crisp moon & stars above, misty para streets below!
			sun_rot_deg = Vector3(-42.0, 26.0, 0.0)
			sun_color = Color(0.62, 0.76, 0.98)
			sun_energy = 0.30
			sun_shadow_opacity = 0.40

			sky_top = Color(0.015, 0.028, 0.068)
			sky_horizon = Color(0.08, 0.13, 0.21)
			ground_bottom = Color(0.02, 0.03, 0.05)
			ground_horizon = Color(0.07, 0.11, 0.17)
			ambient_color = Color(0.18, 0.25, 0.38)
			ambient_energy = 0.30

			fog_enabled = true
			fog_color = Color(0.16, 0.22, 0.32)
			fog_energy = 0.58
			fog_density = 0.88
			fog_begin = 5.5
			fog_end = 34.0
			fog_curve = 0.95
			fog_sky_affect = 0.16

			tong_energy = 3.75
			tong_color = Color(1.0, 0.63, 0.24)
			tong_filament_emission = 6.2
			tong_halo_alpha = 0.32
			tong_halo_scale = 1.45

			lamp_energy = 3.35
			lamp_color = Color(1.0, 0.60, 0.22)
			lamp_bulb_emission = 5.5
			lamp_halo_alpha = 0.36
			lamp_halo_scale = 1.55

			menu_emission = 1.85
			steam_alpha_peak = 0.56

	# 1. Apply DirectionalLight3D
	if is_instance_valid(sun):
		sun.rotation_degrees = sun_rot_deg
		sun.light_color = sun_color
		sun.light_energy = sun_energy
		sun.shadow_opacity = sun_shadow_opacity

	# 2. Apply Realistic Celestial Sky (Sun, Clouds, Moon & Twinkling Stars) & Distance Fog
	_sky_evening_tgt = 1.0 if target_mood == TimeOfDayMood.EVENING_ADDA else 0.0
	_sky_night_tgt = 1.0 if target_mood == TimeOfDayMood.WINTER_FOG_NIGHT else 0.0
	if is_instance_valid(sky_mat):
		if Engine.is_editor_hint() or not is_inside_tree() or _flicker_time <= 0.01:
			_sky_evening_cur = _sky_evening_tgt
			_sky_night_cur = _sky_night_tgt
		sky_mat.set_shader_parameter("u_evening", _sky_evening_cur)
		sky_mat.set_shader_parameter("u_night", _sky_night_cur)
		sky_mat.set_shader_parameter("u_day_top", sky_top if target_mood == TimeOfDayMood.AFTERNOON_SUN else Color(0.20, 0.48, 0.82))
		sky_mat.set_shader_parameter("u_day_horizon", sky_horizon if target_mood == TimeOfDayMood.AFTERNOON_SUN else Color(0.94, 0.85, 0.70))
		sky_mat.set_shader_parameter("u_ground_bottom", ground_bottom)
		sky_mat.set_shader_parameter("u_ground_horizon", ground_horizon)

	if is_instance_valid(env):
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = ambient_color
		env.ambient_light_energy = ambient_energy
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

		env.fog_enabled = fog_enabled
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_light_color = fog_color
		env.fog_light_energy = fog_energy
		env.fog_density = fog_density
		env.fog_depth_begin = fog_begin
		env.fog_depth_end = fog_end
		env.fog_depth_curve = fog_curve
		env.fog_sky_affect = fog_sky_affect

	# 3. Apply Tong Tungsten Bulb Brightness
	_base_tong_energy = tong_energy
	if is_instance_valid(_tong_bulb_light):
		_tong_bulb_light.light_color = tong_color
		_tong_bulb_light.light_energy = tong_energy
		_tong_bulb_light.visible = tong_energy > 0.01

	var ext_bulb := _get_external_tong_bulb()
	if is_instance_valid(ext_bulb):
		ext_bulb.light_color = tong_color
		ext_bulb.light_energy = tong_energy

	if is_instance_valid(_tong_bulb_mat):
		_tong_bulb_mat.emission = tong_color
		_tong_bulb_mat.emission_energy_multiplier = tong_filament_emission

	if is_instance_valid(_tong_halo_mesh) and is_instance_valid(_tong_halo_mat):
		_tong_halo_mesh.visible = tong_halo_alpha > 0.01
		_tong_halo_mesh.scale = Vector3.ONE * tong_halo_scale
		_tong_halo_mat.albedo_color = Color(tong_color.r, tong_color.g, tong_color.b, tong_halo_alpha)

	# 4. Apply Streetlamp Glow
	if is_instance_valid(_streetlamp_light):
		_streetlamp_light.light_color = lamp_color
		_streetlamp_light.light_energy = lamp_energy
		_streetlamp_light.visible = lamp_energy > 0.01

	if is_instance_valid(_streetlamp_bulb_mat):
		_streetlamp_bulb_mat.emission = lamp_color
		_streetlamp_bulb_mat.emission_energy_multiplier = lamp_bulb_emission

	if is_instance_valid(_streetlamp_halo_mesh) and is_instance_valid(_streetlamp_halo_mat):
		_streetlamp_halo_mesh.visible = lamp_halo_alpha > 0.01
		_streetlamp_halo_mesh.scale = Vector3.ONE * lamp_halo_scale
		_streetlamp_halo_mat.albedo_color = Color(lamp_color.r, lamp_color.g, lamp_color.b, lamp_halo_alpha)

	# 5. Apply Menu Board, Mudir Interior Glow, Kettle Steam & 3D Atmospheric Weather
	if is_instance_valid(_menu_face_mat):
		_menu_face_mat.emission_energy_multiplier = menu_emission

	if is_instance_valid(_mudir_light):
		var is_day := (target_mood == TimeOfDayMood.AFTERNOON_SUN)
		_mudir_light.visible = not is_day
		_mudir_light.light_energy = 0.0 if is_day else (1.75 if target_mood == TimeOfDayMood.EVENING_ADDA else 2.45)
		_mudir_light.light_color = Color(1.0, 0.86, 0.56)

	if is_instance_valid(_kettle_steam_particles) and _kettle_steam_particles.color_ramp:
		var grad := _kettle_steam_particles.color_ramp
		if grad.get_point_count() >= 3:
			grad.set_color(1, Color(0.95, 0.96, 0.98, steam_alpha_peak))

	if is_instance_valid(_sun_dust_particles):
		var is_sun := target_mood == TimeOfDayMood.AFTERNOON_SUN
		_sun_dust_particles.visible = is_sun
		_sun_dust_particles.emitting = is_sun

	if is_instance_valid(_evening_firefly_particles):
		var is_eve := target_mood == TimeOfDayMood.EVENING_ADDA
		_evening_firefly_particles.visible = is_eve
		_evening_firefly_particles.emitting = is_eve

	if is_instance_valid(_winter_mist_particles):
		var is_win := target_mood == TimeOfDayMood.WINTER_FOG_NIGHT
		_winter_mist_particles.visible = is_win
		_winter_mist_particles.emitting = is_win

#endregion

#region Tong Stall Prop Builders

func _build_hanging_banana_bunch(parent: Node3D, node_name: String, anchor: Vector3, yaw_deg: float, variant: int) -> void:
	var root := Node3D.new()
	root.name = node_name
	root.position = anchor
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	parent.add_child(root)

	var rope_mat := _get_mat("jute_rope", Color(0.58, 0.45, 0.28), 0.92)
	var stalk_mat := _get_mat("banana_stalk", Color(0.32, 0.42, 0.16), 0.85)
	var ripe_mat := _get_mat("banana_ripe", Color(0.95, 0.78, 0.18), 0.55)
	var green_yellow_mat := _get_mat("banana_greenish", Color(0.78, 0.76, 0.22), 0.62)
	var tip_mat := _get_mat("banana_tip", Color(0.22, 0.14, 0.08), 0.9)

	# Hanging jute cord from tin roof beam
	_add_cylinder(root, "Rope", 0.008, 0.008, 0.26, Vector3(0.0, -0.13, 0.0), Vector3.ZERO, rope_mat, 6, false)
	# Central green stem
	_add_cylinder(root, "Stalk", 0.020, 0.015, 0.30, Vector3(0.0, -0.36, 0.0), Vector3.ZERO, stalk_mat, 7, false)

	# 3 tiered "hands" of bananas arranged radially around the stalk
	var tiers := [
		{ "y": -0.27, "count": 7, "radius": 0.032, "tilt": -18.0, "mat": green_yellow_mat },
		{ "y": -0.36, "count": 7, "radius": 0.034, "tilt": -22.0, "mat": ripe_mat },
		{ "y": -0.45, "count": 5, "radius": 0.028, "tilt": -26.0, "mat": ripe_mat },
	]
	var body_mesh := _get_shared_cylinder("banana_body", 0.017, 0.014, 0.095, 7)
	var lower_mesh := _get_shared_cylinder("banana_lower", 0.014, 0.007, 0.055, 7)
	var tip_mesh := _get_shared_sphere("banana_tip_sphere", 0.007, 6, 3)

	for t_idx in range(tiers.size()):
		var tier: Dictionary = tiers[t_idx]
		var count: int = tier["count"]
		var phase: float = (t_idx * 0.45) + (variant * 0.7)
		for i in range(count):
			var angle := (TAU * float(i) / float(count)) + phase
			var finger := Node3D.new()
			finger.position = Vector3(cos(angle) * tier["radius"], tier["y"], sin(angle) * tier["radius"])
			finger.rotation = Vector3(0.0, -angle, deg_to_rad(tier["tilt"]))
			root.add_child(finger)

			# Upper segment angling outward & downward from the stalk
			var upper := _spawn_mesh(finger, body_mesh, tier["mat"], Vector3(0.036, -0.024, 0.0), Vector3.ZERO, false)
			upper.rotation_degrees = Vector3(0.0, 0.0, 48.0)

			# Curved lower segment + dark blossom tip
			var lower := _spawn_mesh(finger, lower_mesh, tier["mat"], Vector3(0.072, -0.068, 0.0), Vector3.ZERO, false)
			lower.rotation_degrees = Vector3(0.0, 0.0, 14.0)
			_spawn_mesh(finger, tip_mesh, tip_mat, Vector3(0.078, -0.096, 0.0), Vector3.ZERO, false)


func _build_tea_cups_and_tray(parent: Node3D, anchor: Vector3) -> void:
	var root := Node3D.new()
	root.name = "TeaCupsAndTray"
	root.position = anchor
	parent.add_child(root)

	var tray_mat := _get_mat("steel_tray", Color(0.68, 0.70, 0.72), 0.35, 0.65)
	var clay_mat := _get_mat("terracotta_clay", Color(0.72, 0.36, 0.22), 0.88)
	var tea_mat := _get_mat("dudh_cha", Color(0.68, 0.42, 0.22), 0.25)
	var glass_mat := _get_glass_mat("tea_glass", Color(0.84, 0.93, 0.94, 0.42))
	var jar_lid_mat := _get_mat("red_plastic", Color(0.78, 0.14, 0.14), 0.42)
	var sugar_mat := _get_mat("sugar_fill", Color(0.95, 0.93, 0.88), 0.85)

	# Serving tray resting flat on counter
	_add_box(root, "TrayBase", Vector3(0.46, 0.014, 0.28), Vector3(0.0, 0.007, 0.0), Vector3.ZERO, tray_mat, false)
	_add_box(root, "TrayRimFront", Vector3(0.46, 0.022, 0.012), Vector3(0.0, 0.015, 0.134), Vector3.ZERO, tray_mat, false)
	_add_box(root, "TrayRimBack", Vector3(0.46, 0.022, 0.012), Vector3(0.0, 0.015, -0.134), Vector3.ZERO, tray_mat, false)

	# Shared cup meshes for batching
	var clay_cup_mesh := _get_shared_cylinder("clay_bhar", 0.036, 0.024, 0.064, 10)
	var glass_cup_mesh := _get_shared_cylinder("glass_cup", 0.031, 0.024, 0.072, 10)

	# Stack 1: 4 nested clay bhar cups
	for i in range(4):
		var c := _spawn_mesh(
			root,
			clay_cup_mesh,
			clay_mat,
			Vector3(-0.14 + float(i % 2) * 0.003, 0.046 + float(i) * 0.032, -0.04),
			Vector3(0.0, float(i) * 25.0, float(i - 1) * 1.6),
			false
		)
		c.name = "ClayCupStackA_%d" % i

	# Stack 2: 3 nested clay bhar cups
	for i in range(3):
		var c := _spawn_mesh(
			root,
			clay_cup_mesh,
			clay_mat,
			Vector3(-0.04, 0.046 + float(i) * 0.032, 0.045),
			Vector3(float(i) * 1.2, float(i) * 40.0, 0.0),
			false
		)
		c.name = "ClayCupStackB_%d" % i

	# Stacked glass cups (2 nested) + 1 freshly poured Dudh Cha cup
	for i in range(2):
		var g := _spawn_mesh(
			root,
			glass_cup_mesh,
			glass_mat,
			Vector3(0.075, 0.050 + float(i) * 0.038, -0.035),
			Vector3.ZERO,
			false
		)
		g.name = "GlassCupStack_%d" % i

	# Fresh cup of Dudh Cha ready to serve
	_spawn_mesh(root, glass_cup_mesh, glass_mat, Vector3(0.155, 0.050, 0.045), Vector3.ZERO, false)
	_add_cylinder(root, "MilkTeaLiquid", 0.026, 0.021, 0.044, Vector3(0.155, 0.042, 0.045), Vector3.ZERO, tea_mat, 10, false)

	# Glass sugar / biscuit jar with classic red screw lid beside the tray
	_add_cylinder(root, "SugarJarGlass", 0.052, 0.050, 0.145, Vector3(-0.31, 0.073, -0.05), Vector3.ZERO, glass_mat, 10, false)
	_add_cylinder(root, "SugarContents", 0.045, 0.044, 0.095, Vector3(-0.31, 0.052, -0.05), Vector3.ZERO, sugar_mat, 10, false)
	_add_cylinder(root, "SugarJarLid", 0.054, 0.054, 0.026, Vector3(-0.31, 0.156, -0.05), Vector3.ZERO, jar_lid_mat, 10, false)


func _build_steaming_kettle(parent: Node3D, anchor: Vector3) -> void:
	var root := Node3D.new()
	root.name = "SteamingKettle"
	root.position = anchor
	parent.add_child(root)

	var stove_mat := _get_mat("stove_iron", Color(0.18, 0.19, 0.21), 0.72, 0.45)
	var flame_mat := _get_emissive_mat("burner_flame", Color(0.25, 0.58, 1.0), Color(0.25, 0.62, 1.0), 2.2)
	var alu_mat := _get_mat("kettle_aluminum", Color(0.76, 0.78, 0.80), 0.32, 0.74)
	var handle_mat := _get_mat("bakelite_black", Color(0.10, 0.10, 0.11), 0.5)

	# Compact kerosene / gas stove burner
	_add_cylinder(root, "StoveBase", 0.115, 0.125, 0.075, Vector3(0.0, 0.038, 0.0), Vector3.ZERO, stove_mat, 12, false)
	_add_cylinder(root, "BurnerRing", 0.068, 0.068, 0.012, Vector3(0.0, 0.080, 0.0), Vector3.ZERO, flame_mat, 10, false)

	# Kettle resting on top of the burner
	var kettle := Node3D.new()
	kettle.name = "AluminumKettle"
	kettle.position = Vector3(0.0, 0.084, 0.0)
	kettle.rotation_degrees = Vector3(0.0, -22.0, 0.0)
	root.add_child(kettle)

	# Tapered pot body
	_add_cylinder(kettle, "KettleBody", 0.082, 0.105, 0.155, Vector3(0.0, 0.078, 0.0), Vector3.ZERO, alu_mat, 12, true)
	# Domed lid + knob
	var lid := _add_sphere(kettle, "KettleLid", 0.078, Vector3(0.0, 0.155, 0.0), alu_mat, 10, 5, false)
	lid.scale = Vector3(1.0, 0.36, 1.0)
	_add_sphere(kettle, "LidKnob", 0.016, Vector3(0.0, 0.186, 0.0), handle_mat, 8, 4, false)

	# Angled pouring spout
	_add_cylinder(kettle, "Spout", 0.014, 0.024, 0.135, Vector3(0.112, 0.105, 0.0), Vector3(0.0, 0.0, -48.0), alu_mat, 8, false)

	# Arched top handle (3 simple primitive segments)
	_add_box(kettle, "HandleLeft", Vector3(0.012, 0.095, 0.016), Vector3(-0.082, 0.185, 0.0), Vector3(0.0, 0.0, -14.0), handle_mat, false)
	_add_box(kettle, "HandleRight", Vector3(0.012, 0.095, 0.016), Vector3(0.082, 0.185, 0.0), Vector3(0.0, 0.0, 14.0), handle_mat, false)
	_add_box(kettle, "HandleGrip", Vector3(0.155, 0.018, 0.022), Vector3(0.0, 0.232, 0.0), Vector3.ZERO, handle_mat, false)

	# Lightweight CPUParticles3D steam puff rising from the kettle spout
	var steam := CPUParticles3D.new()
	steam.name = "KettleSteam"
	steam.position = Vector3(0.165, 0.155, 0.0)
	steam.emitting = true
	steam.amount = 14
	steam.lifetime = 1.75
	steam.preprocess = 1.0
	steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	steam.emission_sphere_radius = 0.018
	steam.direction = Vector3(0.35, 1.0, 0.0)
	steam.spread = 22.0
	steam.gravity = Vector3(0.0, 0.28, 0.0)
	steam.initial_velocity_min = 0.10
	steam.initial_velocity_max = 0.22
	steam.damping_min = 0.06
	steam.damping_max = 0.12
	steam.scale_amount_min = 0.7
	steam.scale_amount_max = 1.15

	var steam_mesh := SphereMesh.new()
	steam_mesh.radius = 0.026
	steam_mesh.height = 0.052
	steam_mesh.radial_segments = 6
	steam_mesh.rings = 3

	var steam_mat := StandardMaterial3D.new()
	steam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam_mat.vertex_color_use_as_albedo = true
	steam_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	steam_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	steam_mesh.material = steam_mat
	steam.mesh = steam_mesh

	var scale_curve := Curve.new()
	scale_curve.add_point(Vector2(0.0, 0.45))
	scale_curve.add_point(Vector2(0.45, 1.45))
	scale_curve.add_point(Vector2(1.0, 2.75))
	steam.scale_amount_curve = scale_curve

	var color_grad := Gradient.new()
	color_grad.set_offset(0, 0.0)
	color_grad.set_color(0, Color(0.95, 0.96, 0.98, 0.0))
	color_grad.set_offset(1, 0.28)
	color_grad.set_color(1, Color(0.95, 0.96, 0.98, 0.42))
	color_grad.add_point(1.0, Color(0.92, 0.94, 0.98, 0.0))
	steam.color_ramp = color_grad

	kettle.add_child(steam)
	_kettle_steam_particles = steam


func _build_wooden_cash_box(parent: Node3D, anchor: Vector3) -> void:
	var root := Node3D.new()
	root.name = "WoodenCashBox"
	root.position = anchor
	root.rotation_degrees = Vector3(0.0, 14.0, 0.0)
	parent.add_child(root)

	var wood_mat := _get_mat("cash_box_wood", Color(0.32, 0.18, 0.09), 0.78)
	var trim_mat := _get_mat("cash_box_trim", Color(0.22, 0.12, 0.06), 0.82)
	var slot_mat := _get_mat("dark_recess", Color(0.04, 0.03, 0.03), 0.95)
	var brass_mat := _get_mat("aged_brass", Color(0.80, 0.64, 0.22), 0.35, 0.75)
	var khata_mat := _get_mat("baki_khata_red", Color(0.68, 0.14, 0.14), 0.75)
	var paper_mat := _get_mat("ledger_pages", Color(0.92, 0.88, 0.78), 0.9)

	# Main cash box body
	_add_box(root, "BoxBody", Vector3(0.28, 0.135, 0.20), Vector3(0.0, 0.068, 0.0), Vector3.ZERO, wood_mat, true)
	# Overhanging hinged lid + coin slot
	_add_box(root, "BoxLid", Vector3(0.296, 0.022, 0.216), Vector3(0.0, 0.144, 0.0), Vector3.ZERO, trim_mat, false)
	_add_box(root, "CoinSlot", Vector3(0.065, 0.005, 0.012), Vector3(0.0, 0.156, 0.01), Vector3.ZERO, slot_mat, false)

	# Brass latch hasp and tiny padlock on front face
	_add_box(root, "BrassHasp", Vector3(0.026, 0.048, 0.008), Vector3(0.0, 0.118, 0.104), Vector3.ZERO, brass_mat, false)
	_add_box(root, "PadlockBody", Vector3(0.024, 0.028, 0.014), Vector3(0.0, 0.088, 0.112), Vector3.ZERO, brass_mat, false)
	_add_cylinder(root, "PadlockShackle", 0.004, 0.004, 0.020, Vector3(0.0, 0.106, 0.112), Vector3.ZERO, brass_mat, 6, false)

	# Iconic red "Baki Khata" (credit notebook) tucked right beside the cash box
	_add_box(root, "BakiKhataCover", Vector3(0.14, 0.022, 0.19), Vector3(0.23, 0.011, 0.03), Vector3(0.0, -18.0, 0.0), khata_mat, false)
	_add_box(root, "BakiKhataPages", Vector3(0.132, 0.016, 0.182), Vector3(0.232, 0.011, 0.032), Vector3(0.0, -18.0, 0.0), paper_mat, false)


func _build_glowing_menu_board(parent: Node3D, anchor: Vector3) -> void:
	var root := Node3D.new()
	root.name = "GlowingMenuBoard"
	root.position = anchor
	root.rotation_degrees = Vector3(0.0, 12.0, 0.0)
	parent.add_child(root)

	var frame_mat := _get_mat("menu_frame_teal", Color(0.08, 0.30, 0.28), 0.65)
	var wire_mat := _get_mat("hanging_wire", Color(0.20, 0.20, 0.22), 0.6, 0.5)

	# Unique emissive material so Time-of-Day dynamically modulates the lightbox brightness
	_menu_face_mat = StandardMaterial3D.new()
	_menu_face_mat.albedo_color = Color(0.98, 0.92, 0.74)
	_menu_face_mat.roughness = 0.45
	_menu_face_mat.emission_enabled = true
	_menu_face_mat.emission = Color(1.0, 0.85, 0.52)
	_menu_face_mat.emission_energy_multiplier = 1.35

	# Hanging cords up to the tin roof overhang
	_add_cylinder(root, "CordLeft", 0.005, 0.005, 0.42, Vector3(-0.34, 0.46, 0.0), Vector3.ZERO, wire_mat, 6, false)
	_add_cylinder(root, "CordRight", 0.005, 0.005, 0.42, Vector3(0.34, 0.46, 0.0), Vector3.ZERO, wire_mat, 6, false)

	# Lightbox frame + glowing front panel
	_add_box(root, "BoardFrame", Vector3(0.86, 0.56, 0.055), Vector3.ZERO, Vector3.ZERO, frame_mat, true)
	_add_box(root, "GlowingFace", Vector3(0.78, 0.48, 0.016), Vector3(0.0, 0.0, 0.025), Vector3.ZERO, _menu_face_mat, false)

	var bn_font: Font = load("res://fonts/KohinoorBangla.ttc") if ResourceLoader.exists("res://fonts/KohinoorBangla.ttc") else null
	var header := Label3D.new()
	header.name = "MenuHeader"
	if bn_font:
		header.font = bn_font
	header.text = "বল্টু মামার চায়ের টং"
	header.font_size = 34
	header.pixel_size = 0.0024
	header.modulate = Color(0.72, 0.12, 0.08)
	header.outline_size = 4
	header.outline_modulate = Color(1.0, 0.94, 0.78)
	header.position = Vector3(0.0, 0.155, 0.036)
	header.shaded = false
	root.add_child(header)

	var items := Label3D.new()
	items.name = "MenuItems"
	if bn_font:
		items.font = bn_font
	items.text = "দুধ চা ....... ১৫৳\nলাল চা ....... ১০৳\nমালাই চা ..... ২৫৳\nআমের জুস ..... ২০৳"
	items.font_size = 24
	items.pixel_size = 0.0020
	items.line_spacing = 4.0
	items.modulate = Color(0.10, 0.12, 0.14)
	items.outline_size = 0
	items.position = Vector3(0.0, -0.055, 0.036)
	items.shaded = false
	root.add_child(items)


func _build_tong_tungsten_bulb(parent: Node3D, anchor: Vector3) -> void:
	var root := Node3D.new()
	root.name = "TongTungstenBulb"
	root.position = anchor
	parent.add_child(root)

	var cord_mat := _get_mat("bulb_cord", Color(0.10, 0.10, 0.10), 0.85)
	var holder_mat := _get_mat("bulb_holder", Color(0.86, 0.84, 0.78), 0.55)

	_tong_bulb_mat = StandardMaterial3D.new()
	_tong_bulb_mat.albedo_color = Color(1.0, 0.92, 0.76)
	_tong_bulb_mat.emission_enabled = true
	_tong_bulb_mat.emission = Color(1.0, 0.70, 0.32)
	_tong_bulb_mat.emission_energy_multiplier = 4.2

	# Drop cord + Bakelite holder + bare incandescent bulb
	_add_cylinder(root, "Cord", 0.006, 0.006, 0.34, Vector3(0.0, -0.17, 0.0), Vector3.ZERO, cord_mat, 6, false)
	_add_cylinder(root, "Holder", 0.024, 0.028, 0.045, Vector3(0.0, -0.35, 0.0), Vector3.ZERO, holder_mat, 8, false)
	_add_sphere(root, "BulbGlass", 0.042, Vector3(0.0, -0.40, 0.0), _tong_bulb_mat, 10, 6, false)

	# Lightweight mist-scatter halo sphere (Compatibility-friendly bloom substitute)
	_tong_halo_mat = _create_halo_material(Color(1.0, 0.68, 0.28, 0.18))
	_tong_halo_mesh = _add_sphere(root, "BulbMistHalo", 0.22, Vector3(0.0, -0.40, 0.0), _tong_halo_mat, 10, 6, false)

	# Warm Tong OmniLight3D (shadows disabled for WebGL 2.0 / Android performance)
	_tong_bulb_light = OmniLight3D.new()
	_tong_bulb_light.name = "TongTungstenLight"
	_tong_bulb_light.position = Vector3(0.0, -0.44, 0.0)
	_tong_bulb_light.light_color = Color(1.0, 0.70, 0.32)
	_tong_bulb_light.light_energy = 2.65
	_tong_bulb_light.omni_range = 7.5
	_tong_bulb_light.omni_attenuation = 1.45
	_tong_bulb_light.shadow_enabled = false
	root.add_child(_tong_bulb_light)

#endregion

#region Goli & Para Street Prop Builders

func _build_cycle_rickshaw(parent: Node3D, anchor: Vector3, yaw_deg: float) -> void:
	var root := Node3D.new()
	root.name = "CycleRickshaw"
	root.position = anchor
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	parent.add_child(root)

	# Prefer realistic Blender-sculpted Bangladeshi Cycle Rickshaw (.glb with folk-art texture!)
	const RICKSHAW_GLB := "res://models/bangla_cycle_rickshaw.glb"
	if ResourceLoader.exists(RICKSHAW_GLB):
		var packed := load(RICKSHAW_GLB) as PackedScene
		if packed != null:
			var model := packed.instantiate() as Node3D
			model.name = "BlenderCycleRickshaw"
			root.add_child(model)
			_add_box_collider(root, "RickshawCabinCol", Vector3(1.16, 1.65, 1.35), Vector3(0.0, 0.85, -0.45))
			_add_box_collider(root, "RickshawFrontCol", Vector3(0.56, 1.15, 0.96), Vector3(0.0, 0.58, 0.62))
			return

	var frame_mat := _get_mat("rickshaw_frame", Color(0.10, 0.14, 0.18), 0.45, 0.55)
	var chrome_mat := _get_mat("chrome_metal", Color(0.82, 0.84, 0.86), 0.22, 0.85)
	var seat_red_mat := _get_mat("rickshaw_vinyl_red", Color(0.76, 0.11, 0.14), 0.38)
	var art_teal_mat := _get_mat("rickshaw_teal", Color(0.06, 0.56, 0.54), 0.45)
	var art_yellow_mat := _get_mat("rickshaw_yellow", Color(0.96, 0.78, 0.12), 0.45)
	var art_magenta_mat := _get_mat("rickshaw_magenta", Color(0.84, 0.16, 0.48), 0.45)
	var hood_green_mat := _get_mat("rickshaw_hood_green", Color(0.08, 0.44, 0.26), 0.65)
	var wood_deck_mat := _get_mat("rickshaw_wood", Color(0.36, 0.24, 0.14), 0.85)

	# 3 spoked wheels (radius 0.36m, grounded cleanly at y = 0)
	_build_rickshaw_wheel(root, "FrontWheel", Vector3(0.0, 0.36, 0.96), 0.36)
	_build_rickshaw_wheel(root, "RearWheelLeft", Vector3(-0.54, 0.36, -0.58), 0.36)
	_build_rickshaw_wheel(root, "RearWheelRight", Vector3(0.54, 0.36, -0.58), 0.36)

	# Rear axle & chassis bars
	_add_cylinder(root, "RearAxle", 0.018, 0.018, 1.12, Vector3(0.0, 0.36, -0.58), Vector3(0.0, 0.0, 90.0), frame_mat, 8, false)
	_add_box(root, "ChassisLeft", Vector3(0.03, 0.03, 1.05), Vector3(-0.36, 0.42, -0.26), Vector3.ZERO, frame_mat, false)
	_add_box(root, "ChassisRight", Vector3(0.03, 0.03, 1.05), Vector3(0.36, 0.42, -0.26), Vector3.ZERO, frame_mat, false)

	# Bicycle front frame, fork, handlebars & rider saddle
	_add_cylinder(root, "TopTube", 0.016, 0.016, 0.62, Vector3(0.0, 0.86, 0.48), Vector3(84.0, 0.0, 0.0), frame_mat, 8, false)
	_add_cylinder(root, "DownTube", 0.018, 0.018, 0.72, Vector3(0.0, 0.62, 0.48), Vector3(44.0, 0.0, 0.0), frame_mat, 8, false)
	_add_cylinder(root, "SeatTube", 0.016, 0.016, 0.56, Vector3(0.0, 0.64, 0.22), Vector3(-12.0, 0.0, 0.0), frame_mat, 8, false)
	_add_cylinder(root, "HeadTube", 0.018, 0.018, 0.56, Vector3(0.0, 0.88, 0.78), Vector3(-18.0, 0.0, 0.0), frame_mat, 8, false)
	_add_cylinder(root, "ForkLeft", 0.012, 0.010, 0.48, Vector3(-0.045, 0.56, 0.88), Vector3(-18.0, 0.0, 0.0), frame_mat, 6, false)
	_add_cylinder(root, "ForkRight", 0.012, 0.010, 0.48, Vector3(0.045, 0.56, 0.88), Vector3(-18.0, 0.0, 0.0), frame_mat, 6, false)
	_add_cylinder(root, "Handlebar", 0.013, 0.013, 0.54, Vector3(0.0, 1.12, 0.72), Vector3(0.0, 0.0, 90.0), chrome_mat, 8, false)
	_add_sphere(root, "BrassBell", 0.022, Vector3(0.14, 1.14, 0.72), _get_mat("aged_brass", Color(0.80, 0.64, 0.22), 0.35, 0.75), 8, 4, false)
	_add_box(root, "RiderSaddle", Vector3(0.17, 0.055, 0.24), Vector3(0.0, 0.94, 0.18), Vector3.ZERO, frame_mat, false)

	# Passenger cabin: wooden footboard, padded red seat, and colorful rickshaw-art back panel
	_add_box(root, "Footboard", Vector3(0.84, 0.045, 0.46), Vector3(0.0, 0.46, -0.06), Vector3.ZERO, wood_deck_mat, true)
	_add_box(root, "SeatBaseBox", Vector3(0.88, 0.28, 0.52), Vector3(0.0, 0.62, -0.54), Vector3.ZERO, art_teal_mat, true)
	_add_box(root, "SeatCushion", Vector3(0.88, 0.09, 0.50), Vector3(0.0, 0.80, -0.52), Vector3.ZERO, seat_red_mat, true)
	_add_box(root, "BackrestCushion", Vector3(0.88, 0.46, 0.08), Vector3(0.0, 1.05, -0.74), Vector3(-8.0, 0.0, 0.0), seat_red_mat, true)

	# Side armrests
	_add_box(root, "ArmrestLeft", Vector3(0.05, 0.24, 0.54), Vector3(-0.43, 0.92, -0.52), Vector3.ZERO, art_teal_mat, false)
	_add_box(root, "ArmrestRight", Vector3(0.05, 0.24, 0.54), Vector3(0.43, 0.92, -0.52), Vector3.ZERO, art_teal_mat, false)

	# Decorative Bangladeshi rickshaw art rear board (layered color blocks)
	_add_box(root, "ArtPanelBase", Vector3(0.90, 0.50, 0.03), Vector3(0.0, 0.98, -0.81), Vector3(-8.0, 0.0, 0.0), art_teal_mat, false)
	_add_box(root, "ArtPanelBorder", Vector3(0.76, 0.36, 0.015), Vector3(0.0, 0.98, -0.825), Vector3(-8.0, 0.0, 0.0), art_yellow_mat, false)
	_add_box(root, "ArtPanelCenter", Vector3(0.56, 0.22, 0.015), Vector3(0.0, 0.98, -0.835), Vector3(-8.0, 0.0, 0.0), art_magenta_mat, false)

	# Iconic colorful collapsible hood (canopy ribs + striped fabric segments)
	_add_box(root, "HoodTop", Vector3(0.92, 0.04, 0.72), Vector3(0.0, 1.66, -0.44), Vector3(10.0, 0.0, 0.0), hood_green_mat, true)
	_add_box(root, "HoodStripe", Vector3(0.93, 0.045, 0.16), Vector3(0.0, 1.68, -0.26), Vector3(10.0, 0.0, 0.0), art_yellow_mat, false)
	_add_box(root, "HoodRearSlope", Vector3(0.92, 0.44, 0.04), Vector3(0.0, 1.44, -0.78), Vector3(-16.0, 0.0, 0.0), seat_red_mat, true)
	_add_box(root, "HoodSideLeft", Vector3(0.03, 0.42, 0.58), Vector3(-0.45, 1.44, -0.52), Vector3.ZERO, hood_green_mat, false)
	_add_box(root, "HoodSideRight", Vector3(0.03, 0.42, 0.58), Vector3(0.45, 1.44, -0.52), Vector3.ZERO, hood_green_mat, false)

	# Canopy support struts
	_add_cylinder(root, "HoodStrutL", 0.010, 0.010, 0.68, Vector3(-0.44, 1.32, -0.26), Vector3(14.0, 0.0, 0.0), chrome_mat, 10, false)
	_add_cylinder(root, "HoodStrutR", 0.010, 0.010, 0.68, Vector3(0.44, 1.32, -0.26), Vector3(14.0, 0.0, 0.0), chrome_mat, 10, false)

	# Solid physics colliders so the player cannot walk through the parked cycle rickshaw!
	_add_box_collider(root, "RickshawCabinCol", Vector3(1.16, 1.65, 1.35), Vector3(0.0, 0.85, -0.45))
	_add_box_collider(root, "RickshawFrontCol", Vector3(0.56, 1.15, 0.96), Vector3(0.0, 0.58, 0.62))


func _build_rickshaw_wheel(parent: Node3D, wheel_name: String, pos: Vector3, radius: float) -> void:
	var wheel := Node3D.new()
	wheel.name = wheel_name
	wheel.position = pos
	parent.add_child(wheel)

	var tire_mat := _get_mat("rubber_tire", Color(0.09, 0.09, 0.10), 0.9)
	var rim_mat := _get_mat("chrome_metal", Color(0.82, 0.84, 0.86), 0.22, 0.85)

	var tire_mesh := _get_shared_cylinder("wheel_tire", radius, radius, 0.042, 22)
	var rim_mesh := _get_shared_cylinder("wheel_rim", radius * 0.86, radius * 0.86, 0.046, 22)
	var hub_mesh := _get_shared_cylinder("wheel_hub", 0.045, 0.045, 0.068, 12)
	var spoke_mesh := _get_shared_box("wheel_spoke", Vector3(0.012, radius * 1.66, 0.012))

	_spawn_mesh(wheel, tire_mesh, tire_mat, Vector3.ZERO, Vector3(0.0, 0.0, 90.0), true)
	_spawn_mesh(wheel, rim_mesh, rim_mat, Vector3.ZERO, Vector3(0.0, 0.0, 90.0), false)
	_spawn_mesh(wheel, hub_mesh, rim_mat, Vector3.ZERO, Vector3(0.0, 0.0, 90.0), false)

	# 4 crossed spokes for crisp silhouette with minimal triangles
	for i in range(4):
		_spawn_mesh(wheel, spoke_mesh, rim_mat, Vector3.ZERO, Vector3(float(i) * 45.0, 0.0, 0.0), false)


func _build_mudir_dokan_storefront(parent: Node3D, anchor: Vector3, yaw_deg: float) -> void:
	var root := Node3D.new()
	root.name = "MudirDokanStorefront"
	root.position = anchor
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	parent.add_child(root)

	# Prefer realistic Blender-sculpted Open Mudir Dokan (.glb with weathered plaster, tin awning, jars & sacks!)
	const MUDIR_GLB := "res://models/mudir_dokan_shop.glb"
	if ResourceLoader.exists(MUDIR_GLB):
		var packed := load(MUDIR_GLB) as PackedScene
		if packed != null:
			var model := packed.instantiate() as Node3D
			model.name = "BlenderMudirDokan"
			root.add_child(model)

			var glb_sign := Label3D.new()
			glb_sign.name = "DokanSignText"
			if ResourceLoader.exists("res://fonts/KohinoorBangla.ttc"):
				glb_sign.font = load("res://fonts/KohinoorBangla.ttc")
			glb_sign.text = "মায়ের দোয়া মুদির দোকান\nসকাল-সন্ধ্যা খোলা"
			glb_sign.font_size = 34
			glb_sign.pixel_size = 0.0040
			glb_sign.modulate = Color(1.0, 0.92, 0.34)
			glb_sign.outline_size = 6
			glb_sign.outline_modulate = Color(0.05, 0.10, 0.22)
			glb_sign.position = Vector3(0.0, 2.94, 0.16)
			glb_sign.shaded = false
			root.add_child(glb_sign)

			_mudir_light = OmniLight3D.new()
			_mudir_light.name = "MudirInteriorLight"
			_mudir_light.position = Vector3(0.0, 2.18, -0.52)
			_mudir_light.light_color = Color(1.0, 0.88, 0.60)
			_mudir_light.light_energy = 1.75
			_mudir_light.omni_range = 6.5
			_mudir_light.shadow_enabled = false
			root.add_child(_mudir_light)

			_add_box_collider(root, "ShopBackCol", Vector3(3.50, 3.20, 1.55), Vector3(0.0, 1.60, -0.92))
			_add_box_collider(root, "ShopCounterCol", Vector3(3.48, 0.98, 0.62), Vector3(0.0, 0.50, -0.10))
			_add_box_collider(root, "ShopStepSacksCol", Vector3(0.95, 0.65, 0.50), Vector3(-0.88, 0.34, 0.25))
			_add_box_collider(root, "ShopCrateCol", Vector3(0.50, 0.55, 0.40), Vector3(1.10, 0.28, 0.25))
			return

	var wall_mat := _get_mat("dokan_plaster", Color(0.82, 0.76, 0.65), 0.90)
	var interior_wall := _get_mat("dokan_interior_cream", Color(0.92, 0.88, 0.76), 0.88)
	var concrete_mat := _get_mat("weathered_concrete", Color(0.46, 0.45, 0.43), 0.94)
	var shutter_mat := _get_mat("shutter_teal", Color(0.18, 0.42, 0.44), 0.55, 0.35)
	var awning_mat := _get_mat("corrugated_tin", Color(0.45, 0.47, 0.48), 0.55, 0.48)
	var sign_bg_mat := _get_mat("dokan_sign_blue", Color(0.09, 0.24, 0.48), 0.55)
	var sign_trim_mat := _get_mat("dokan_sign_yellow", Color(0.95, 0.78, 0.16), 0.52)
	var wood_mat := _get_mat("dokan_shelf_wood", Color(0.42, 0.27, 0.14), 0.78)
	var sack_mat := _get_mat("burlap_sack", Color(0.68, 0.56, 0.38), 0.95)
	var rice_mat := _get_mat("miniket_rice", Color(0.96, 0.94, 0.88), 0.9)
	var dal_mat := _get_mat("moshur_dal", Color(0.88, 0.44, 0.16), 0.88)
	var crate_mat := _get_mat("plastic_crate_red", Color(0.76, 0.16, 0.14), 0.48)
	var glass_mat := _get_glass_mat("jar_glass", Color(0.86, 0.94, 0.96, 0.45))
	var oil_mat := _get_mat("cooking_oil", Color(0.92, 0.68, 0.12), 0.22)
	var green_cap := _get_mat("bottle_green", Color(0.14, 0.58, 0.28), 0.4)
	var red_cap := _get_mat("red_plastic", Color(0.82, 0.15, 0.15), 0.42)
	var blue_box := _get_mat("prod_blue", Color(0.14, 0.40, 0.78), 0.55)
	var yellow_box := _get_mat("prod_yellow", Color(0.95, 0.76, 0.14), 0.55)
	var magenta_box := _get_mat("prod_pink", Color(0.84, 0.18, 0.46), 0.55)
	var tubelight_mat := _get_emissive_mat("dokan_tube", Color(1.0, 0.98, 0.90), Color(1.0, 0.95, 0.80), 3.2)

	# OPEN Mudir Dokan Shell (back, left, right, roof, floor, rolled-up shutter!)
	_add_box(root, "ShopFloor", Vector3(3.40, 0.18, 1.80), Vector3(0.0, 0.09, -0.78), Vector3.ZERO, concrete_mat, false)
	_add_box(root, "ShopBackWall", Vector3(3.40, 3.05, 0.16), Vector3(0.0, 1.62, -1.62), Vector3.ZERO, interior_wall, true)
	_add_box(root, "ShopLeftWall", Vector3(0.24, 3.05, 1.72), Vector3(-1.58, 1.62, -0.78), Vector3.ZERO, wall_mat, true)
	_add_box(root, "ShopRightWall", Vector3(0.24, 3.05, 1.72), Vector3(1.58, 1.62, -0.78), Vector3.ZERO, wall_mat, true)
	_add_box(root, "ShopRoofSlab", Vector3(3.48, 0.68, 1.85), Vector3(0.0, 2.82, -0.78), Vector3.ZERO, wall_mat, true)
	_add_box(root, "ConcreteStep", Vector3(3.48, 0.16, 0.55), Vector3(0.0, 0.08, 0.24), Vector3.ZERO, concrete_mat, true)

	# Rolled-up open teal metal shutter neatly tucked at top of opening!
	_add_cylinder(root, "RolledUpShutter", 0.14, 0.14, 2.92, Vector3(0.0, 2.34, 0.06), Vector3(0.0, 0.0, 90.0), shutter_mat, 14, false)
	_add_box(root, "InteriorTubeLight", Vector3(1.45, 0.05, 0.06), Vector3(0.0, 2.38, -0.68), Vector3.ZERO, tubelight_mat, false)

	# Front Wooden Grocery Counter & 3-Tier Product Display Shelves inside!
	_add_box(root, "FrontCounterBase", Vector3(2.85, 0.82, 0.48), Vector3(0.0, 0.54, -0.15), Vector3.ZERO, wood_mat, true)
	_add_box(root, "FrontCounterTop", Vector3(2.94, 0.06, 0.58), Vector3(0.0, 0.96, -0.12), Vector3.ZERO, _get_mat("dokan_counter_top", Color(0.56, 0.38, 0.20), 0.72), true)

	for sy in [0.92, 1.42, 1.92]:
		_add_box(root, "BackShelf", Vector3(2.86, 0.045, 0.34), Vector3(0.0, sy, -1.36), Vector3.ZERO, wood_mat, false)

	# --- PRODUCTS SHOWCASE ---
	# 1. Countertop Glass Biscuit & Chanachur Jars with colorful lids
	for ji in range(4):
		var jx := -1.05 + float(ji) * 0.42
		_add_cylinder(root, "SnackJar_%d" % ji, 0.072, 0.068, 0.22, Vector3(jx, 1.10, -0.10), Vector3.ZERO, glass_mat, 14, false)
		var fill_m := yellow_box if ji % 2 == 0 else dal_mat
		_add_cylinder(root, "SnackFill_%d" % ji, 0.060, 0.058, 0.15, Vector3(jx, 1.07, -0.10), Vector3.ZERO, fill_m, 12, false)
		_add_cylinder(root, "SnackLid_%d" % ji, 0.075, 0.075, 0.032, Vector3(jx, 1.22, -0.10), Vector3.ZERO, red_cap if ji % 2 == 0 else green_cap, 12, false)

	# 2. Shelf Row 1: Golden Cooking Oil & Mango Juice Bottles
	for bi in range(8):
		var bx := -1.18 + float(bi) * 0.33
		var b_col := oil_mat if bi < 4 else (green_cap if bi % 2 == 0 else magenta_box)
		_add_cylinder(root, "Bottle_%d" % bi, 0.055, 0.062, 0.28, Vector3(bx, 1.08, -1.35), Vector3.ZERO, b_col, 12, false)
		_add_cylinder(root, "BottleCap_%d" % bi, 0.025, 0.028, 0.05, Vector3(bx, 1.24, -1.35), Vector3.ZERO, red_cap, 10, false)

	# 3. Shelf Row 2 & 3: Colorful Detergent, Tea & Spice Cartons
	var prod_mats := [blue_box, yellow_box, magenta_box, green_cap, red_cap]
	for si in range(9):
		var sx := -1.20 + float(si) * 0.30
		_add_box(root, "CartonA_%d" % si, Vector3(0.20, 0.28, 0.16), Vector3(sx, 1.58, -1.36), Vector3.ZERO, prod_mats[si % prod_mats.size()], false)
		_add_box(root, "CartonB_%d" % si, Vector3(0.18, 0.24, 0.16), Vector3(sx, 2.06, -1.36), Vector3.ZERO, prod_mats[(si + 2) % prod_mats.size()], false)

	# 4. Iconic Bangladeshi Hanging Chips & Shampoo Sachet Strips under the front awning!
	for strip_x in [-1.18, 0.0, 1.18]:
		for pi in range(5):
			var py := 2.22 - float(pi) * 0.16
			_add_box(root, "Sachet_%d" % pi, Vector3(0.12, 0.13, 0.025), Vector3(strip_x, py, 0.22), Vector3(0.0, 0.0, float((pi % 2) * 4 - 2)), prod_mats[(pi + int(absf(strip_x))) % prod_mats.size()], false)

	# 5. Open Burlap Rice & Moshur Dal Sacks + Cold Drink Crate on the Veranda Step
	var sack_a := _add_sphere(root, "RiceSackA", 0.25, Vector3(-1.12, 0.38, 0.24), sack_mat, 16, 10, true)
	sack_a.scale = Vector3(0.95, 1.12, 0.85)
	_add_cylinder(root, "RiceTop", 0.17, 0.19, 0.06, Vector3(-1.12, 0.62, 0.24), Vector3.ZERO, rice_mat, 14, false)

	var sack_b := _add_sphere(root, "DalSackB", 0.23, Vector3(-0.62, 0.34, 0.26), sack_mat, 16, 10, true)
	sack_b.scale = Vector3(1.02, 0.92, 0.88)
	_add_cylinder(root, "DalTop", 0.15, 0.17, 0.06, Vector3(-0.62, 0.54, 0.26), Vector3.ZERO, dal_mat, 14, false)

	_add_box(root, "GroceryCrate", Vector3(0.46, 0.28, 0.34), Vector3(1.10, 0.30, 0.25), Vector3(0.0, -8.0, 0.0), crate_mat, true)
	for ci in range(4):
		_add_cylinder(root, "SodaBottle_%d" % ci, 0.032, 0.036, 0.22, Vector3(0.96 + float(ci) * 0.09, 0.48, 0.25), Vector3.ZERO, green_cap if ci % 2 == 0 else oil_mat, 10, false)

	# Sloped tin rain-shed overhang & Classic Signboard ("MAYER DOA MUDIR DOKAN • OPEN")
	_add_box(root, "TinAwning", Vector3(3.52, 0.045, 0.84), Vector3(0.0, 2.52, 0.36), Vector3(14.0, 0.0, 0.0), awning_mat, true)
	_add_box(root, "SignFrame", Vector3(2.96, 0.58, 0.06), Vector3(0.0, 2.92, 0.08), Vector3.ZERO, sign_trim_mat, false)
	_add_box(root, "SignFace", Vector3(2.84, 0.48, 0.04), Vector3(0.0, 2.92, 0.10), Vector3.ZERO, sign_bg_mat, false)

	var sign_label := Label3D.new()
	sign_label.name = "DokanSignText"
	if ResourceLoader.exists("res://fonts/KohinoorBangla.ttc"):
		sign_label.font = load("res://fonts/KohinoorBangla.ttc")
	sign_label.text = "মায়ের দোয়া মুদির দোকান\nসকাল-সন্ধ্যা খোলা"
	sign_label.font_size = 34
	sign_label.pixel_size = 0.0040
	sign_label.modulate = Color(1.0, 0.90, 0.32)
	sign_label.outline_size = 6
	sign_label.outline_modulate = Color(0.06, 0.10, 0.22)
	sign_label.position = Vector3(0.0, 2.92, 0.13)
	sign_label.shaded = false
	root.add_child(sign_label)

	# Solid physics colliders for the open shop walls, counter & front step
	_add_box_collider(root, "ShopBackCol", Vector3(3.50, 3.20, 1.55), Vector3(0.0, 1.60, -0.92))
	_add_box_collider(root, "ShopCounterCol", Vector3(3.48, 0.98, 0.62), Vector3(0.0, 0.50, -0.10))
	_add_box_collider(root, "ShopStepSacksCol", Vector3(0.95, 0.65, 0.50), Vector3(-0.88, 0.34, 0.25))
	_add_box_collider(root, "ShopCrateCol", Vector3(0.50, 0.55, 0.40), Vector3(1.10, 0.28, 0.25))


func _build_roadside_ad_banners(parent: Node3D) -> void:
	var ads := Node3D.new()
	ads.name = "RoadsideAdBanners"
	parent.add_child(ads)

	var pole_mat := _get_mat("ad_steel_pole", Color(0.28, 0.32, 0.35), 0.55, 0.55)

	# 1. Overhead Goli Arch Banner spanning across the road!
	var arch_x := 0.2
	_add_cylinder(ads, "ArchPoleN", 0.055, 0.065, 4.65, Vector3(arch_x, 2.32, 1.65), Vector3.ZERO, pole_mat, 12, false)
	_add_cylinder(ads, "ArchPoleS", 0.055, 0.065, 4.65, Vector3(arch_x, 2.32, 5.65), Vector3.ZERO, pole_mat, 12, false)
	_add_cylinder_collider(ads, "ArchPoleNCol", 0.09, 4.5, Vector3(arch_x, 2.25, 1.65))
	_add_cylinder_collider(ads, "ArchPoleSCol", 0.09, 4.5, Vector3(arch_x, 2.25, 5.65))
	_spawn_ad_board(
		ads,
		"OverheadKnowwMeBanner",
		Vector3(arch_x, 4.28, 3.65),
		Vector3(0.0, 90.0, 0.0),
		Vector2(3.95, 0.78),
		Color(0.14, 0.12, 0.34),
		Color(0.32, 0.90, 0.96),
		"KnowwMe অ্যাপ • knowwme.com\nশান্ত মন, ফোকাস ও একসাথে কাজের সঙ্গী",
		true
	)

	# 2. East Roadside Standing Ad Board ("Shonar Bangla Sweets")
	_add_cylinder(ads, "EastAdPole", 0.045, 0.055, 2.65, Vector3(7.45, 1.32, 1.35), Vector3.ZERO, pole_mat, 12, false)
	_add_cylinder_collider(ads, "EastAdPoleCol", 0.08, 2.6, Vector3(7.45, 1.30, 1.35))
	_spawn_ad_board(
		ads,
		"SweetsRoadBanner",
		Vector3(7.45, 2.52, 1.35),
		Vector3(0.0, -18.0, 0.0),
		Vector2(1.95, 0.92),
		Color(0.09, 0.26, 0.56),
		Color(1.0, 0.84, 0.24),
		"সোনার বাংলা মিষ্টান্ন\nগরম রসগোল্লা ও সন্দেশ",
		true
	)

	# 3. South Sidewalk Ad Board ("KnowwMe App")
	_add_cylinder(ads, "SouthAdPole", 0.045, 0.055, 2.55, Vector3(-4.65, 1.28, 6.28), Vector3.ZERO, pole_mat, 12, false)
	_add_cylinder_collider(ads, "SouthAdPoleCol", 0.08, 2.5, Vector3(-4.65, 1.25, 6.28))
	_spawn_ad_board(
		ads,
		"KnowwMeRoadBanner",
		Vector3(-4.65, 2.45, 6.28),
		Vector3(0.0, 180.0, 0.0),
		Vector2(2.25, 0.94),
		Color(0.06, 0.24, 0.36),
		Color(0.98, 0.72, 0.28),
		"KnowwMe • ফোকাস ও ভাইব স্টুডিও\nনিরিবিলি কাজ ও পড়াশোনার সেরা অ্যাপ",
		true
	)

	# 4. West Goli Entrance Ad Board ("Para Turf Booking")
	_add_cylinder(ads, "WestAdPole", 0.045, 0.055, 2.60, Vector3(-7.65, 1.30, 1.45), Vector3.ZERO, pole_mat, 12, false)
	_add_cylinder_collider(ads, "WestAdPoleCol", 0.08, 2.55, Vector3(-7.65, 1.28, 1.45))
	_spawn_ad_board(
		ads,
		"TurfRoadBanner",
		Vector3(-7.65, 2.48, 1.45),
		Vector3(0.0, 16.0, 0.0),
		Vector2(2.05, 0.90),
		Color(0.10, 0.44, 0.18),
		Color(0.98, 0.92, 0.40),
		"ঢাকা পাড়া খেলার মাঠ\nবিকেলের আড্ডা ও খেলা চলছে!",
		true
	)


func _spawn_ad_board(
	parent: Node3D,
	b_name: String,
	pos: Vector3,
	rot_deg: Vector3,
	dims: Vector2,
	bg_col: Color,
	border_col: Color,
	text_str: String,
	double_sided: bool
) -> void:
	var b := Node3D.new()
	b.name = b_name
	b.position = pos
	b.rotation_degrees = rot_deg
	parent.add_child(b)

	var border_m := _get_emissive_mat("ad_border_" + b_name, border_col, border_col, 0.65)
	var bg_m := _get_emissive_mat("ad_bg_" + b_name, bg_col, bg_col, 0.32)

	_add_box(b, "Frame", Vector3(dims.x + 0.10, dims.y + 0.10, 0.06), Vector3.ZERO, Vector3.ZERO, border_m, false)
	_add_box(b, "Face", Vector3(dims.x, dims.y, 0.075), Vector3.ZERO, Vector3.ZERO, bg_m, false)

	var bn_font: Font = load("res://fonts/KohinoorBangla.ttc") if ResourceLoader.exists("res://fonts/KohinoorBangla.ttc") else null
	var lbl_f := Label3D.new()
	if bn_font:
		lbl_f.font = bn_font
	lbl_f.text = text_str
	lbl_f.position = Vector3(0.0, 0.0, 0.048)
	lbl_f.font_size = 32
	lbl_f.pixel_size = 0.0038
	lbl_f.shaded = false
	lbl_f.modulate = Color(1.0, 0.97, 0.88)
	lbl_f.outline_size = 6
	lbl_f.outline_modulate = Color(0.05, 0.06, 0.08)
	b.add_child(lbl_f)

	if double_sided:
		var lbl_b := Label3D.new()
		if bn_font:
			lbl_b.font = bn_font
		lbl_b.text = text_str
		lbl_b.position = Vector3(0.0, 0.0, -0.048)
		lbl_b.rotation_degrees.y = 180.0
		lbl_b.font_size = 32
		lbl_b.pixel_size = 0.0038
		lbl_b.shaded = false
		lbl_b.modulate = Color(1.0, 0.97, 0.88)
		lbl_b.outline_size = 6
		lbl_b.outline_modulate = Color(0.05, 0.06, 0.08)
		b.add_child(lbl_b)


func _build_speed_breaker(parent: Node3D, node_name: String, anchor: Vector3, width: float, yaw_deg: float) -> void:
	var root := Node3D.new()
	root.name = node_name
	root.position = anchor
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	parent.add_child(root)

	var asphalt_mat := _get_mat("speed_breaker_concrete", Color(0.32, 0.32, 0.33), 0.94)
	var yellow_paint := _get_mat("warning_yellow", Color(0.92, 0.74, 0.12), 0.78)
	var white_paint := _get_mat("warning_white", Color(0.86, 0.85, 0.82), 0.82)

	# Rounded low-profile concrete hump spanning the goli road
	var hump := _add_cylinder(root, "ConcreteHump", 0.26, 0.26, width, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, 90.0), asphalt_mat, 12, false)
	hump.scale = Vector3(0.38, 1.0, 1.0) # Gently flattened profile (~0.10m peak height)

	# Alternating yellow and white warning stripes along the breaker
	var stripe_count := maxi(4, int(round(width / 0.48)))
	var stripe_len := width / float(stripe_count)
	for i in range(stripe_count):
		var x_offset := -width * 0.5 + stripe_len * (float(i) + 0.5)
		var mat := yellow_paint if (i % 2 == 0) else white_paint
		var stripe := _add_cylinder(
			root,
			"Stripe_%d" % i,
			0.266,
			0.266,
			stripe_len * 0.82,
			Vector3(x_offset, 0.003, 0.0),
			Vector3(0.0, 0.0, 90.0),
			mat,
			10,
			false
		)
		stripe.scale = Vector3(0.38, 1.0, 1.0)


func _build_potted_plant(parent: Node3D, node_name: String, anchor: Vector3, is_rooftop_tree: bool, seed_idx: int) -> void:
	var root := Node3D.new()
	root.name = node_name
	root.position = anchor
	root.rotation_degrees = Vector3(0.0, float((seed_idx * 53) % 360), 0.0)
	parent.add_child(root)

	var pot_mat := _get_mat("terracotta_pot", Color(0.68, 0.34, 0.20), 0.86)
	var drum_mat := _get_mat("rooftop_cement_pot", Color(0.56, 0.58, 0.55), 0.90)
	var soil_mat := _get_mat("potting_soil", Color(0.20, 0.14, 0.09), 0.96)
	var trunk_mat := _get_mat("plant_wood", Color(0.34, 0.24, 0.15), 0.90)
	var leaf_dark := _get_mat("foliage_dark", Color(0.14, 0.36, 0.15), 0.82)
	var leaf_bright := _get_mat("foliage_bright", Color(0.24, 0.48, 0.18), 0.78)
	var flower_pink := _get_mat("bougainvillea_magenta", Color(0.86, 0.16, 0.46), 0.65)

	if is_rooftop_tree:
		# Larger rooftop planter / cut-drum tub with a leafy para dwarf tree (guava/mango style)
		_add_cylinder(root, "PlanterTub", 0.30, 0.25, 0.46, Vector3(0.0, 0.23, 0.0), Vector3.ZERO, drum_mat, 10, true)
		_add_cylinder(root, "Soil", 0.27, 0.27, 0.02, Vector3(0.0, 0.45, 0.0), Vector3.ZERO, soil_mat, 8, false)

		# Slightly crooked trunk + side branch
		_add_cylinder(root, "Trunk", 0.045, 0.068, 0.95, Vector3(0.0, 0.90, 0.0), Vector3(4.0, 0.0, -5.0), trunk_mat, 7, true)
		_add_cylinder(root, "Branch", 0.026, 0.036, 0.48, Vector3(0.16, 1.18, 0.08), Vector3(12.0, 0.0, -36.0), trunk_mat, 6, false)

		# Layered smooth foliage canopy
		var canopy_mesh := _get_shared_sphere("tree_canopy_puff", 0.38, 16, 10)
		var puffs := [
			{ "p": Vector3(0.0, 1.48, 0.0), "s": Vector3(1.25, 1.0, 1.2), "m": leaf_dark },
			{ "p": Vector3(0.30, 1.38, 0.16), "s": Vector3(0.95, 0.85, 0.95), "m": leaf_bright },
			{ "p": Vector3(-0.28, 1.36, -0.14), "s": Vector3(0.92, 0.82, 0.95), "m": leaf_dark },
			{ "p": Vector3(0.05, 1.72, -0.06), "s": Vector3(0.82, 0.72, 0.82), "m": leaf_bright },
		]
		for puff in puffs:
			var m := _spawn_mesh(root, canopy_mesh, puff["m"], puff["p"], Vector3.ZERO, true)
			m.scale = puff["s"]

		# Occasional bougainvillea bloom cluster on alternate rooftops
		if seed_idx % 2 == 0:
			var bloom_mesh := _get_shared_sphere("bloom_puff", 0.12, 12, 8)
			_spawn_mesh(root, bloom_mesh, flower_pink, Vector3(0.34, 1.50, 0.28), Vector3.ZERO, false)
			_spawn_mesh(root, bloom_mesh, flower_pink, Vector3(-0.24, 1.56, 0.20), Vector3.ZERO, false)
		_add_cylinder_collider(root, "PlanterCol", 0.32, 1.60, Vector3(0.0, 0.80, 0.0))
	else:
		# Roadside terracotta potted shrub (tulsi / bougainvillea / hibiscus style)
		_add_cylinder(root, "ClayPot", 0.19, 0.13, 0.28, Vector3(0.0, 0.14, 0.0), Vector3.ZERO, pot_mat, 16, true)
		_add_cylinder(root, "PotRim", 0.205, 0.195, 0.036, Vector3(0.0, 0.275, 0.0), Vector3.ZERO, pot_mat, 16, false)
		_add_cylinder(root, "Soil", 0.17, 0.17, 0.016, Vector3(0.0, 0.275, 0.0), Vector3.ZERO, soil_mat, 12, false)
		_add_cylinder(root, "Stem", 0.018, 0.024, 0.28, Vector3(0.0, 0.40, 0.0), Vector3(0.0, 0.0, 5.0), trunk_mat, 10, false)

		var bush_mesh := _get_shared_sphere("shrub_puff", 0.21, 14, 9)
		_spawn_mesh(root, bush_mesh, leaf_dark, Vector3(0.0, 0.56, 0.0), Vector3.ZERO, false)
		var b1 := _spawn_mesh(root, bush_mesh, leaf_bright, Vector3(0.14, 0.48, 0.08), Vector3.ZERO, false)
		b1.scale = Vector3(0.75, 0.72, 0.75)
		var b2 := _spawn_mesh(root, bush_mesh, leaf_bright, Vector3(-0.12, 0.52, -0.09), Vector3.ZERO, false)
		b2.scale = Vector3(0.70, 0.75, 0.70)

		if seed_idx % 2 == 1:
			var flower_mesh := _get_shared_sphere("shrub_flower", 0.065, 10, 6)
			_spawn_mesh(root, flower_mesh, flower_pink, Vector3(0.14, 0.64, 0.12), Vector3.ZERO, false)
			_spawn_mesh(root, flower_mesh, flower_pink, Vector3(-0.10, 0.68, 0.08), Vector3.ZERO, false)
		_add_cylinder_collider(root, "PotCol", 0.24, 0.78, Vector3(0.0, 0.39, 0.0))


func _build_streetlamp(parent: Node3D, anchor: Vector3, lamp_height: float, arm_yaw_deg: float) -> void:
	var root := Node3D.new()
	root.name = "ElectricPoleStreetlamp"
	root.position = anchor
	root.rotation_degrees = Vector3(0.0, arm_yaw_deg, 0.0)
	parent.add_child(root)

	var pole_mat := _get_mat("concrete_pole", Color(0.54, 0.55, 0.54), 0.90)
	var steel_mat := _get_mat("galvanized_steel", Color(0.42, 0.45, 0.48), 0.55, 0.55)
	var insulator_mat := _get_mat("ceramic_insulator", Color(0.78, 0.78, 0.80), 0.35)
	var hood_mat := _get_mat("lamp_hood", Color(0.22, 0.26, 0.28), 0.48, 0.5)

	if build_electric_pole_mesh:
		var total_h := lamp_height + 0.75
		_add_cylinder(root, "PoleShaft", 0.085, 0.135, total_h, Vector3(0.0, total_h * 0.5, 0.0), Vector3.ZERO, pole_mat, 16, true)
		_add_cylinder(root, "PoleBaseCollar", 0.17, 0.19, 0.35, Vector3(0.0, 0.175, 0.0), Vector3.ZERO, pole_mat, 16, false)
		_add_cylinder_collider(root, "ElectricPoleCol", 0.21, total_h, Vector3(0.0, total_h * 0.5, 0.0))
		# Overhead electric cross-arm + 3 ceramic insulators
		_add_box(root, "CrossArm", Vector3(1.15, 0.065, 0.065), Vector3(0.0, total_h - 0.25, 0.0), Vector3.ZERO, steel_mat, false)
		for x_off in [-0.46, 0.0, 0.46]:
			_add_cylinder(root, "Insulator", 0.032, 0.040, 0.095, Vector3(x_off, total_h - 0.17, 0.0), Vector3.ZERO, insulator_mat, 8, false)

	# Outstretched steel streetlamp bracket arm extending over the goli road (+Z)
	_add_cylinder(root, "LampArm", 0.022, 0.026, 1.12, Vector3(0.0, lamp_height, 0.48), Vector3(74.0, 0.0, 0.0), steel_mat, 8, false)
	_add_cylinder(root, "LampBrace", 0.014, 0.014, 0.66, Vector3(0.0, lamp_height - 0.18, 0.28), Vector3(45.0, 0.0, 0.0), steel_mat, 6, false)

	# Lamp hood & warm glowing bulb
	var fixture_pos := Vector3(0.0, lamp_height + 0.11, 1.02)
	_add_cylinder(root, "LampHood", 0.075, 0.20, 0.11, fixture_pos, Vector3.ZERO, hood_mat, 10, false)

	_streetlamp_bulb_mat = StandardMaterial3D.new()
	_streetlamp_bulb_mat.albedo_color = Color(1.0, 0.90, 0.68)
	_streetlamp_bulb_mat.emission_enabled = true
	_streetlamp_bulb_mat.emission = Color(1.0, 0.66, 0.26)
	_streetlamp_bulb_mat.emission_energy_multiplier = 3.6
	_add_sphere(root, "StreetlampBulb", 0.075, fixture_pos + Vector3(0.0, -0.055, 0.0), _streetlamp_bulb_mat, 10, 6, false)

	# Soft warm sodium-vapor mist halo (looks atmospheric in Evening Adda & Winter Fog Night)
	_streetlamp_halo_mat = _create_halo_material(Color(1.0, 0.65, 0.24, 0.22))
	_streetlamp_halo_mesh = _add_sphere(root, "StreetlampGlowHalo", 0.48, fixture_pos + Vector3(0.0, -0.06, 0.0), _streetlamp_halo_mat, 10, 6, false)

	# Lightweight warm streetlamp OmniLight3D (no shadows for WebGL 2.0 / Android performance)
	_streetlamp_light = OmniLight3D.new()
	_streetlamp_light.name = "StreetlampLight"
	_streetlamp_light.position = fixture_pos + Vector3(0.0, -0.18, 0.0)
	_streetlamp_light.light_color = Color(1.0, 0.66, 0.26)
	_streetlamp_light.light_energy = 2.25
	_streetlamp_light.omni_range = 12.5
	_streetlamp_light.omni_attenuation = 1.35
	_streetlamp_light.shadow_enabled = false
	root.add_child(_streetlamp_light)


func _build_weather_atmosphere(parent: Node3D) -> void:
	var atmo := Node3D.new()
	atmo.name = "WeatherAtmosphere3D"
	parent.add_child(atmo)

	# 1. AFTERNOON_SUN: Warm sunlit golden dust motes & gentle drifting breeze specks
	var sun_p := CPUParticles3D.new()
	sun_p.name = "SunlitDustParticles"
	sun_p.position = Vector3(0.0, 3.8, 2.2)
	sun_p.amount = 36
	sun_p.lifetime = 5.5
	sun_p.preprocess = 2.5
	sun_p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sun_p.emission_box_extents = Vector3(15.0, 3.2, 8.5)
	sun_p.direction = Vector3(0.8, -0.18, 0.25)
	sun_p.spread = 35.0
	sun_p.gravity = Vector3(0.0, -0.02, 0.0)
	sun_p.initial_velocity_min = 0.22
	sun_p.initial_velocity_max = 0.55
	sun_p.scale_amount_min = 0.7
	sun_p.scale_amount_max = 1.4
	var sun_m := SphereMesh.new()
	sun_m.radius = 0.032
	sun_m.height = 0.064
	sun_m.radial_segments = 6
	sun_m.rings = 3
	var sun_mat := StandardMaterial3D.new()
	sun_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sun_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sun_mat.vertex_color_use_as_albedo = true
	sun_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sun_m.material = sun_mat
	sun_p.mesh = sun_m
	var sun_g := Gradient.new()
	sun_g.set_offset(0, 0.0)
	sun_g.set_color(0, Color(1.0, 0.92, 0.65, 0.0))
	sun_g.set_offset(1, 0.45)
	sun_g.set_color(1, Color(1.0, 0.90, 0.58, 0.42))
	sun_g.add_point(1.0, Color(1.0, 0.88, 0.50, 0.0))
	sun_p.color_ramp = sun_g
	atmo.add_child(sun_p)
	_sun_dust_particles = sun_p

	# 2. EVENING_ADDA: Warm twilight fireflies (Jonaki Poka) drifting over goli, pond & rooftops
	var ff_p := CPUParticles3D.new()
	ff_p.name = "EveningFireflies"
	ff_p.position = Vector3(2.0, 2.8, 2.4)
	ff_p.amount = 34
	ff_p.lifetime = 4.6
	ff_p.preprocess = 2.0
	ff_p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ff_p.emission_box_extents = Vector3(19.0, 3.6, 9.5)
	ff_p.direction = Vector3(0.0, 1.0, 0.0)
	ff_p.spread = 180.0
	ff_p.gravity = Vector3(0.0, 0.01, 0.0)
	ff_p.initial_velocity_min = 0.08
	ff_p.initial_velocity_max = 0.24
	var ff_m := SphereMesh.new()
	ff_m.radius = 0.036
	ff_m.height = 0.072
	ff_m.radial_segments = 6
	ff_m.rings = 3
	var ff_mat := StandardMaterial3D.new()
	ff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ff_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ff_mat.vertex_color_use_as_albedo = true
	ff_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ff_m.material = ff_mat
	ff_p.mesh = ff_m
	var ff_g := Gradient.new()
	ff_g.set_offset(0, 0.0)
	ff_g.set_color(0, Color(0.85, 1.0, 0.42, 0.0))
	ff_g.set_offset(1, 0.5)
	ff_g.set_color(1, Color(1.0, 0.94, 0.44, 0.85))
	ff_g.add_point(1.0, Color(0.85, 1.0, 0.42, 0.0))
	ff_p.color_ramp = ff_g
	atmo.add_child(ff_p)
	_evening_firefly_particles = ff_p

	# 3. WINTER_FOG_NIGHT: Low-lying drifting 3D Winter Mist / Kuasha wisps rolling over road & pond
	var mist_p := CPUParticles3D.new()
	mist_p.name = "WinterKuashaMist"
	mist_p.position = Vector3(1.5, 1.25, 2.8)
	mist_p.amount = 34
	mist_p.lifetime = 6.8
	mist_p.preprocess = 3.0
	mist_p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist_p.emission_box_extents = Vector3(18.0, 1.15, 8.5)
	mist_p.direction = Vector3(1.0, 0.06, 0.18)
	mist_p.spread = 22.0
	mist_p.gravity = Vector3.ZERO
	mist_p.initial_velocity_min = 0.25
	mist_p.initial_velocity_max = 0.60
	mist_p.scale_amount_min = 0.85
	mist_p.scale_amount_max = 1.65
	var mist_m := SphereMesh.new()
	mist_m.radius = 0.88
	mist_m.height = 0.72
	mist_m.radial_segments = 8
	mist_m.rings = 4
	var mist_mat := StandardMaterial3D.new()
	mist_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_mat.vertex_color_use_as_albedo = true
	mist_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mist_m.material = mist_mat
	mist_p.mesh = mist_m
	var mist_g := Gradient.new()
	mist_g.set_offset(0, 0.0)
	mist_g.set_color(0, Color(0.72, 0.82, 0.94, 0.0))
	mist_g.set_offset(1, 0.45)
	mist_g.set_color(1, Color(0.74, 0.84, 0.96, 0.14))
	mist_g.add_point(1.0, Color(0.72, 0.82, 0.94, 0.0))
	mist_p.color_ramp = mist_g
	atmo.add_child(mist_p)
	_winter_mist_particles = mist_p

#endregion

#region Scene Discovery & Cleanup Helpers

func _clear_generated() -> void:
	var existing := get_node_or_null(CONTAINER_NAME)
	if is_instance_valid(existing):
		remove_child(existing)
		existing.queue_free()

	_container = null
	_tong_bulb_light = null
	_tong_bulb_mat = null
	_tong_halo_mesh = null
	_tong_halo_mat = null
	_streetlamp_light = null
	_streetlamp_bulb_mat = null
	_streetlamp_halo_mesh = null
	_streetlamp_halo_mat = null
	_menu_face_mat = null
	_kettle_steam_particles = null
	_mudir_light = null
	_sun_dust_particles = null
	_evening_firefly_particles = null
	_winter_mist_particles = null


func _get_scene_root() -> Node:
	if is_instance_valid(owner):
		return owner
	if Engine.is_editor_hint() and get_tree() and get_tree().edited_scene_root:
		return get_tree().edited_scene_root
	if get_tree() and get_tree().current_scene:
		return get_tree().current_scene
	return get_parent() if get_parent() else self


func _resolve_directional_light() -> DirectionalLight3D:
	if not sun_light_path.is_empty():
		var node := get_node_or_null(sun_light_path)
		if node is DirectionalLight3D:
			return node

	var root := _get_scene_root()
	if is_instance_valid(root):
		var found := _find_first_of_type(root, DirectionalLight3D)
		if found is DirectionalLight3D:
			return found

	if not create_fallback_environment_if_missing:
		return null

	var fallback := get_node_or_null(FALLBACK_SUN_NAME) as DirectionalLight3D
	if not is_instance_valid(fallback):
		fallback = DirectionalLight3D.new()
		fallback.name = FALLBACK_SUN_NAME
		fallback.shadow_enabled = true
		add_child(fallback)
	return fallback


func _resolve_world_environment() -> WorldEnvironment:
	if not world_environment_path.is_empty():
		var node := get_node_or_null(world_environment_path)
		if node is WorldEnvironment:
			return node

	var root := _get_scene_root()
	if is_instance_valid(root):
		var found := _find_first_of_type(root, WorldEnvironment)
		if found is WorldEnvironment:
			return found

	if not create_fallback_environment_if_missing:
		return null

	var fallback := get_node_or_null(FALLBACK_ENV_NAME) as WorldEnvironment
	if not is_instance_valid(fallback):
		fallback = WorldEnvironment.new()
		fallback.name = FALLBACK_ENV_NAME
		add_child(fallback)
	return fallback


func _get_external_tong_bulb() -> OmniLight3D:
	if external_tong_bulb_path.is_empty():
		return null
	return get_node_or_null(external_tong_bulb_path) as OmniLight3D


func _ensure_environment(world_env: WorldEnvironment) -> Environment:
	if world_env.environment == null:
		world_env.environment = Environment.new()
	return world_env.environment


func _ensure_celestial_sky(env: Environment) -> ShaderMaterial:
	env.background_mode = Environment.BG_SKY
	if env.sky == null:
		env.sky = Sky.new()
	if is_instance_valid(_sky_shader_mat) and env.sky.sky_material == _sky_shader_mat:
		return _sky_shader_mat

	var sh := Shader.new()
	sh.code = """
shader_type sky;

uniform float u_evening : hint_range(0.0, 1.0) = 0.0;
uniform float u_night : hint_range(0.0, 1.0) = 0.0;
uniform vec3 u_day_top : source_color = vec3(0.20, 0.48, 0.82);
uniform vec3 u_day_horizon : source_color = vec3(0.94, 0.85, 0.70);
uniform vec3 u_ground_bottom : source_color = vec3(0.18, 0.16, 0.14);
uniform vec3 u_ground_horizon : source_color = vec3(0.55, 0.50, 0.44);

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float hash31(vec3 p) {
	p = fract(p * vec3(443.897, 441.423, 437.195));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) {
		v += a * vnoise(p);
		p = p * 2.07 + vec2(13.1, 7.7);
		a *= 0.5;
	}
	return v;
}

vec3 star_layer(vec3 dir, float grid_scale, float threshold, float time_val) {
	vec3 p = dir * grid_scale;
	vec3 id = floor(p);
	vec3 f = fract(p) - 0.5;
	float rnd = hash31(id);
	if (rnd < threshold) {
		return vec3(0.0);
	}
	vec3 jitter = (vec3(hash31(id + 1.7), hash31(id + 5.3), hash31(id + 9.1)) - 0.5) * 0.62;
	float d = length(f - jitter);
	float mag = (rnd - threshold) / (1.0 - threshold);
	float sz = mix(0.032, 0.088, mag * mag);
	float core = smoothstep(sz, 0.0, d);
	float halo = smoothstep(sz * 3.2, 0.0, d) * 0.28 * mag;
	float twinkle = 0.72 + 0.28 * sin(time_val * (1.8 + mag * 3.6) + rnd * 62.83);
	// Realistic star color temperature: blue-white, silver-white, warm gold
	vec3 tint = mix(vec3(0.74, 0.86, 1.0), vec3(1.0, 0.90, 0.72), hash31(id + 17.3));
	return tint * (core + halo) * twinkle * mix(0.55, 1.45, mag);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float elev = clamp(dir.y, 0.0, 1.0);
	float day_w = clamp(1.0 - u_evening - u_night, 0.0, 1.0);

	// 1. Sky Dome Gradient across Afternoon, Sunset Evening, and Starry Winter Night
	vec3 day_col = mix(u_day_horizon, u_day_top, pow(elev, 0.55));
	vec3 eve_mid = vec3(0.58, 0.28, 0.38);
	vec3 eve_top = vec3(0.07, 0.10, 0.26);
	vec3 eve_hor = vec3(0.94, 0.45, 0.22);
	vec3 eve_col = mix(eve_hor, eve_mid, smoothstep(0.0, 0.26, elev));
	eve_col = mix(eve_col, eve_top, smoothstep(0.20, 0.85, elev));
	vec3 night_top = vec3(0.012, 0.022, 0.058);
	vec3 night_mid = vec3(0.028, 0.052, 0.115);
	vec3 night_hor = vec3(0.095, 0.145, 0.235);
	vec3 night_col = mix(night_hor, night_mid, smoothstep(0.0, 0.25, elev));
	night_col = mix(night_col, night_top, smoothstep(0.22, 0.82, elev));

	vec3 col = day_col * day_w + eve_col * u_evening + night_col * u_night;

	// 2. Afternoon & Sunset Sun Disc + Warm Atmospheric Glow
	vec3 sun_day_dir = normalize(vec3(-0.62, 0.48, -0.62));
	vec3 sun_eve_dir = normalize(vec3(-0.88, 0.13, -0.45));
	vec3 sun_dir = normalize(mix(sun_day_dir, sun_eve_dir, u_evening));
	float sdot = max(dot(dir, sun_dir), 0.0);
	float sun_vis = clamp(day_w + u_evening * 0.95, 0.0, 1.0);
	vec3 sun_tint = mix(vec3(1.0, 0.96, 0.84), vec3(1.0, 0.52, 0.20), u_evening);
	float sun_disc = smoothstep(0.9982, 0.9994, sdot);
	float sun_glow = pow(sdot, 16.0) * 0.42 + pow(sdot, 4.0) * 0.16;
	col += sun_tint * (sun_disc * 2.4 + sun_glow) * sun_vis * smoothstep(-0.02, 0.04, dir.y);

	// 3. Soft Drifting Clouds (Day gold, Sunset rose-orange, Night silver-blue)
	if (dir.y > 0.02) {
		vec2 cuv = dir.xz / (dir.y + 0.18) * 1.45 + vec2(TIME * 0.008, TIME * 0.004);
		float cl = fbm(cuv);
		float cloud_mask = smoothstep(0.50, 0.82, cl) * smoothstep(0.02, 0.18, dir.y) * smoothstep(0.96, 0.35, dir.y);
		vec3 cl_day = mix(vec3(0.95, 0.94, 0.92), vec3(1.0, 0.92, 0.78), pow(sdot, 3.0));
		vec3 cl_eve = mix(vec3(0.24, 0.18, 0.30), vec3(1.0, 0.54, 0.28), pow(sdot, 2.2) * 0.85 + 0.15);
		vec3 cl_night = vec3(0.11, 0.17, 0.27);
		vec3 cl_col = cl_day * day_w + cl_eve * u_evening + cl_night * u_night;
		float cl_alpha = mix(0.62, 0.22, u_night) * cloud_mask;
		col = mix(col, cl_col, cl_alpha);
	}

	// 4. Night Sky: Subtle Milky Way Band + Dual-Layer Realistic Twinkling Stars
	float star_vis = clamp(u_night * 1.0 + u_evening * 0.24, 0.0, 1.0) * smoothstep(0.03, 0.24, dir.y);
	if (star_vis > 0.01) {
		// Subtle diagonal Milky Way starlight haze arching across zenith
		float mw_band = exp(-pow(dot(dir, normalize(vec3(0.58, 0.32, -0.75))) * 3.8, 2.0));
		float mw_tex = fbm(dir.xz * 4.5 + dir.y * 3.2);
		col += vec3(0.06, 0.09, 0.16) * mw_band * mw_tex * u_night * smoothstep(0.08, 0.40, dir.y);

		vec3 stars = star_layer(dir, 58.0, 0.915, TIME);
		stars += star_layer(dir + vec3(0.31, 0.17, 0.23), 108.0, 0.945, TIME * 0.85) * 0.78;
		col += stars * star_vis;
	}

	// 5. Realistic Luminous Full/Winter Moon with Craters & Atmospheric Halo!
	vec3 moon_dir = normalize(vec3(0.28, 0.44, -0.85));
	float moon_vis = clamp(u_night * 1.0 + u_evening * 0.42, 0.0, 1.0) * smoothstep(0.0, 0.08, dir.y);
	if (moon_vis > 0.01) {
		float mdot = max(dot(dir, moon_dir), 0.0);
		// Wide soft winter-mist lunar corona + tight silver halo
		float moon_halo = pow(mdot, 95.0) * 0.65 + pow(mdot, 14.0) * 0.20 + pow(mdot, 4.0) * 0.05;
		col += vec3(0.62, 0.76, 0.98) * moon_halo * moon_vis;

		// Crisp luminous Moon disc with gentle lunar maria (craters) & limb shading
		float moon_cos = 0.99855;
		if (mdot > moon_cos - 0.0005) {
			float disc = smoothstep(moon_cos - 0.0004, moon_cos + 0.00025, mdot);
			vec3 up_ref = vec3(0.0, 1.0, 0.0);
			vec3 m_right = normalize(cross(up_ref, moon_dir));
			vec3 m_up = cross(moon_dir, m_right);
			vec2 m_uv = vec2(dot(dir - moon_dir, m_right), dot(dir - moon_dir, m_up)) / 0.054;
			float r2 = clamp(dot(m_uv, m_uv), 0.0, 1.0);
			float limb = mix(0.76, 1.0, sqrt(max(0.0, 1.0 - r2)));
			float maria = fbm(m_uv * 2.8 + vec2(3.4, 1.9));
			float crater_shade = mix(0.78, 1.04, smoothstep(0.32, 0.72, maria));
			vec3 moon_col = vec3(0.98, 0.96, 0.89) * limb * crater_shade * 1.55;
			col = mix(col, moon_col, disc * moon_vis);
		}
	}

	// Ground hemisphere
	if (dir.y < 0.0) {
		float g = clamp(-dir.y, 0.0, 1.0);
		col = mix(u_ground_horizon, u_ground_bottom, pow(g, 0.55));
	}

	COLOR = col;
}
"""
	var smat := ShaderMaterial.new()
	smat.shader = sh
	_sky_shader_mat = smat
	env.sky.sky_material = smat
	return smat


func _find_first_of_type(node: Node, target_type: Variant) -> Node:
	if is_instance_of(node, target_type):
		return node
	for child in node.get_children():
		var match_node := _find_first_of_type(child, target_type)
		if match_node != null:
			return match_node
	return null

#endregion

#region Primitive & Shared Material Builders

func _get_mat(key: String, color: Color, roughness: float = 0.85, metallic: float = 0.0) -> StandardMaterial3D:
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	_materials[key] = mat
	return mat


func _get_emissive_mat(key: String, albedo: Color, emission: Color, energy: float) -> StandardMaterial3D:
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.emission_enabled = true
	mat.emission = emission
	mat.emission_energy_multiplier = energy
	_materials[key] = mat
	return mat


func _get_glass_mat(key: String, color: Color) -> StandardMaterial3D:
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.12
	mat.metallic = 0.05
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_materials[key] = mat
	return mat


func _create_halo_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mat.albedo_color = color
	return mat


func _get_shared_box(key: String, size: Vector3) -> BoxMesh:
	if _meshes.has(key):
		return _meshes[key]
	var mesh := BoxMesh.new()
	mesh.size = size
	_meshes[key] = mesh
	return mesh


func _get_shared_cylinder(key: String, top_r: float, bottom_r: float, height: float, radial_segs: int) -> CylinderMesh:
	if _meshes.has(key):
		return _meshes[key]
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bottom_r
	mesh.height = height
	mesh.radial_segments = radial_segs
	mesh.rings = 1
	_meshes[key] = mesh
	return mesh


func _get_shared_sphere(key: String, radius: float, radial_segs: int, rings: int) -> SphereMesh:
	if _meshes.has(key):
		return _meshes[key]
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = radial_segs
	mesh.rings = rings
	_meshes[key] = mesh
	return mesh


func _spawn_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3, cast_shadows: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, rot_deg: Vector3, mat: Material, cast_shadows: bool = true) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := _spawn_mesh(parent, mesh, mat, pos, rot_deg, cast_shadows)
	mi.name = node_name
	return mi


func _add_cylinder(parent: Node3D, node_name: String, top_r: float, bottom_r: float, height: float, pos: Vector3, rot_deg: Vector3, mat: Material, radial_segs: int = 10, cast_shadows: bool = true) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bottom_r
	mesh.height = height
	mesh.radial_segments = radial_segs
	mesh.rings = 1
	var mi := _spawn_mesh(parent, mesh, mat, pos, rot_deg, cast_shadows)
	mi.name = node_name
	return mi


func _add_sphere(parent: Node3D, node_name: String, radius: float, pos: Vector3, mat: Material, radial_segs: int = 16, rings: int = 10, cast_shadows: bool = true) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = radial_segs
	mesh.rings = rings
	var mi := _spawn_mesh(parent, mesh, mat, pos, Vector3.ZERO, cast_shadows)
	mi.name = node_name
	return mi


func _add_box_collider(parent: Node3D, col_name: String, size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = col_name
	body.position = pos
	parent.add_child(body)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)


func _add_cylinder_collider(parent: Node3D, col_name: String, radius: float, height: float, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = col_name
	body.position = pos
	parent.add_child(body)
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	col.shape = shape
	body.add_child(col)

#endregion
