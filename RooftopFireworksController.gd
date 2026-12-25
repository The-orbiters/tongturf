class_name RooftopFireworksController
extends Node3D
## Festive Rooftop Fireworks Launch Pad ("ছাদের আতশবাজি মঞ্চ") with
## Sky-Tracking Camera Movement for "Tong & Turf"!
##
## - Builds a permanent wooden rocket launch rack & sparkler crate on the West Party Roof.
## - Launches firecrackers bought from Mudir Dokan:
##     * আকাশ রকেট (firework_rocket)
##     * রঙিন তারা-বাজি (firework_star)
##     * রাজকীয় আতশবাজি (firework_grand — 3-rocket festival volley!)
## - Smoothly sweeps the camera up into the open sky to follow each rising rocket
##   and multi-layered glittering explosion, then gently eases back to the rooftop!

signal fireworks_closed
signal open_shop_requested

const LAUNCH_PAD_POS := Vector3(-1.85, 6.20, -4.95)
const PLAYER_STAND_POS := Vector3(-1.85, 6.20, -3.75)

const COL_GLASS := Color(0.06, 0.10, 0.14, 0.90)
const COL_GOLD := Color(0.95, 0.74, 0.22, 1.0)
const COL_TEAL := Color(0.08, 0.46, 0.42, 1.0)
const COL_CRIMSON := Color(0.78, 0.16, 0.24, 1.0)
const COL_CREAM := Color(0.98, 0.95, 0.86, 1.0)
const COL_INK := Color(0.07, 0.08, 0.09, 1.0)

var is_open: bool = false
var _player: ParaPlayer
var _camera: FollowCamera
var _rng := RandomNumberGenerator.new()

# Active flying rockets, sky bursts & delayed Crossette sub-bursts
var _rockets: Array[Dictionary] = []
var _bursts: Array[Dictionary] = []
var _queued_shots: Array[Dictionary] = []
var _delayed_sub_bursts: Array[Dictionary] = []
var _cam_track_target: Vector3 = LAUNCH_PAD_POS + Vector3(0.0, 4.0, -4.0)
var _cam_look_current: Vector3 = LAUNCH_PAD_POS + Vector3(0.0, 4.0, -4.0)
var _cam_return_timer: float = 0.0
var _sky_flash_light: OmniLight3D

# Compact pure-Bangla HUD
var _hud: CanvasLayer
var _status_lbl: Label
var _btn_rocket: Button
var _btn_star: Button
var _btn_grand: Button


func _ready() -> void:
	_rng.randomize()
	_build_launch_pad_3d()
	_build_hud()
	_hud.visible = false


func open_fireworks() -> void:
	_resolve_refs()
	is_open = true
	_hud.visible = true

	if is_instance_valid(_player):
		_player.teleport_to(PLAYER_STAND_POS)
		_player.rotation.y = PI # Face North (-Z) toward the launch rack & open sky!
		_player.ui_blocks_movement = true

	_cam_track_target = LAUNCH_PAD_POS + Vector3(0.0, 3.8, -4.2)
	_cam_look_current = _cam_track_target
	_cam_return_timer = 0.0
	_update_sky_camera(1.0)
	_refresh_buttons()


func close_fireworks() -> void:
	is_open = false
	_hud.visible = false
	if is_instance_valid(_player):
		_player.ui_blocks_movement = false
	if is_instance_valid(_camera):
		_camera.clear_custom_camera_pose()
	fireworks_closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		close_fireworks()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	# Process staggered grand-volley rocket queue
	for i in range(_queued_shots.size() - 1, -1, -1):
		var q: Dictionary = _queued_shots[i]
		q["delay"] = float(q["delay"]) - delta
		if float(q["delay"]) <= 0.0:
			_spawn_rocket(String(q["kind"]), Vector3(q["x_off"], 0.0, 0.0))
			_queued_shots.remove_at(i)

	# Update rising glowing rockets (each firework type has its own flight trajectory!)
	var focus_pt := Vector3.ZERO
	var has_focus := false
	for i in range(_rockets.size() - 1, -1, -1):
		var rk: Dictionary = _rockets[i]
		rk["t"] = float(rk["t"]) + delta
		var u := clampf(float(rk["t"]) / float(rk["dur"]), 0.0, 1.0)
		var kind: String = String(rk["kind"])
		var p: Vector3 = (rk["start"] as Vector3).lerp(rk["peak"], 1.0 - pow(1.0 - u, 1.7))
		if kind == "star":
			# Graceful corkscrew spiral ascent for রঙিন তারা-বাজি!
			var ang := u * TAU * 2.5 + float(rk["wobble"])
			var rad := 0.72 * sin(u * PI)
			p.x += cos(ang) * rad
			p.z += sin(ang) * rad * 0.5
		elif kind == "grand":
			p.x += sin(u * PI * 2.0 + float(rk["wobble"])) * 0.45
		else:
			p.x += sin(u * PI * 3.0 + float(rk["wobble"])) * 0.18
		var node: Node3D = rk["node"]
		if is_instance_valid(node):
			node.global_position = p
		focus_pt = p
		has_focus = true
		if u >= 1.0:
			_explode_rocket(rk)
			if is_instance_valid(node):
				node.queue_free()
			_rockets.remove_at(i)

	# Process delayed Royal Crossette secondary mini-bursts!
	for i in range(_delayed_sub_bursts.size() - 1, -1, -1):
		var sb: Dictionary = _delayed_sub_bursts[i]
		sb["delay"] = float(sb["delay"]) - delta
		if float(sb["delay"]) <= 0.0:
			_spawn_crossette_sub_burst(sb["pos"], sb["col"])
			_delayed_sub_bursts.remove_at(i)

	# Update expanding glittering sky bursts
	for i in range(_bursts.size() - 1, -1, -1):
		var b: Dictionary = _bursts[i]
		b["age"] = float(b["age"]) + delta
		if not has_focus:
			focus_pt = b["center"]
			has_focus = true
		if float(b["age"]) >= float(b["life"]):
			var bnode: Node3D = b["node"]
			if is_instance_valid(bnode):
				bnode.queue_free()
			_bursts.remove_at(i)

	# Fade colorful sky illumination flash
	if is_instance_valid(_sky_flash_light) and _sky_flash_light.light_energy > 0.01:
		_sky_flash_light.light_energy = move_toward(_sky_flash_light.light_energy, 0.0, delta * 9.5)

	# Smooth Sky-Tracking Camera Movement while player is at the Fireworks Station!
	if is_open:
		if has_focus:
			_cam_track_target = focus_pt
			_cam_return_timer = 1.6
		elif _cam_return_timer > 0.0:
			_cam_return_timer -= delta
		else:
			_cam_track_target = LAUNCH_PAD_POS + Vector3(0.0, 3.8, -4.2)
		_update_sky_camera(delta)


func _update_sky_camera(delta: float) -> void:
	if not is_instance_valid(_camera):
		return
	var blend := clampf(delta * 4.2, 0.0, 1.0)
	_cam_look_current = _cam_look_current.lerp(_cam_track_target, blend)
	# As the firework climbs high into the sky, pull camera gently lower & wider for a sweeping sky vista!
	var sky_ratio := clampf((_cam_look_current.y - 9.0) / 14.0, 0.0, 1.0)
	var cam_pos := Vector3(
		lerpf(LAUNCH_PAD_POS.x + 0.4, LAUNCH_PAD_POS.x + 0.9, sky_ratio),
		lerpf(7.85, 7.25, sky_ratio),
		lerpf(-1.35, -0.45, sky_ratio)
	)
	var target_fov := lerpf(56.0, 66.0, sky_ratio)
	_camera.set_custom_camera_pose(cam_pos, _cam_look_current, target_fov)


func _try_launch(item_id: String) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or not gs.consume_item(item_id):
		_status_lbl.text = "এই আতশবাজি শেষ হয়ে গেছে, মুদির দোকান থেকে আরও কিনে আনি!"
		_play_fw_voice("empty")
		if gs and gs.has_signal("toast_requested"):
			gs.toast_requested.emit("এই আতশবাজি শেষ হয়ে গেছে, মুদির দোকান থেকে আরও কিনে আনি!", true)
		_refresh_buttons()
		return

	_refresh_buttons()
	if item_id == "firework_grand":
		_status_lbl.text = "অসাধারণ! রাজকীয় আতশবাজিতে পুরো আকাশ আলোয় ভরে গেল!"
		_play_fw_voice("grand")
		_spawn_rocket("grand", Vector3(-1.4, 0.0, 0.0))
		_queued_shots.append({ "kind": "grand", "delay": 0.42, "x_off": 1.6 })
		_queued_shots.append({ "kind": "grand", "delay": 0.88, "x_off": 0.1 })
	elif item_id == "firework_star":
		_status_lbl.text = "দারুণ! রঙিন তারা-বাজি আকাশে সোনালি ঝর্ণার মতো ঝরছে!"
		_play_fw_voice("star")
		_spawn_rocket("star", Vector3.ZERO)
	else:
		_status_lbl.text = "চমৎকার! আকাশ রকেট উড়ে গেছে, কী সুন্দর লাল আলোর বলয়!"
		_play_fw_voice("rocket")
		_spawn_rocket("rocket", Vector3.ZERO)


func _spawn_rocket(kind: String, offset: Vector3) -> void:
	var start_pos := LAUNCH_PAD_POS + Vector3(0.0, 0.72, 0.0) + offset * 0.25
	var peak_y := _rng.randf_range(20.5, 24.5) if kind == "grand" else (_rng.randf_range(19.0, 22.0) if kind == "star" else _rng.randf_range(17.5, 20.5))
	var peak_pos := Vector3(
		LAUNCH_PAD_POS.x + offset.x * 2.5 + _rng.randf_range(-2.2, 2.2),
		peak_y,
		LAUNCH_PAD_POS.z - _rng.randf_range(5.5, 9.2)
	)

	var rnode := Node3D.new()
	add_child(rnode)
	rnode.global_position = start_pos

	# Distinct rocket glow & trail color per firework type!
	var tip_col := Color(1.0, 0.42, 0.18)
	var tail_col := Color(1.0, 0.74, 0.20)
	if kind == "star":
		tip_col = Color(0.28, 0.96, 1.0)
		tail_col = Color(0.88, 0.42, 1.0)
	elif kind == "grand":
		tip_col = Color(1.0, 0.92, 0.44)
		tail_col = Color(0.96, 0.26, 0.64)

	var tip := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.14 if kind == "grand" else 0.11
	sm.height = sm.radius * 2.0
	var tmat := StandardMaterial3D.new()
	tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tmat.albedo_color = tip_col
	tip.mesh = sm
	tip.material_override = tmat
	rnode.add_child(tip)

	var tail := CPUParticles3D.new()
	tail.emitting = true
	tail.amount = 32 if kind == "grand" else 24
	tail.lifetime = 0.65 if kind == "star" else 0.50
	tail.direction = Vector3(0.0, -1.0, 0.0)
	tail.spread = 28.0 if kind == "star" else 18.0
	tail.gravity = Vector3(0.0, -2.5, 0.0)
	tail.initial_velocity_min = 1.5
	tail.initial_velocity_max = 3.0
	var pm := SphereMesh.new()
	pm.radius = 0.065
	pm.height = 0.13
	pm.radial_segments = 6
	pm.rings = 3
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = tail_col
	pm.material = pmat
	tail.mesh = pm
	rnode.add_child(tail)

	var dur := 1.05 if kind == "rocket" else (1.32 if kind == "star" else 1.24)
	_rockets.append({
		"node": rnode,
		"start": start_pos,
		"peak": peak_pos,
		"t": 0.0,
		"dur": dur,
		"kind": kind,
		"wobble": _rng.randf_range(0.0, TAU),
	})
	_play_fw_sfx("launch")


func _explode_rocket(rk: Dictionary) -> void:
	var center: Vector3 = rk["peak"]
	var kind: String = rk["kind"]

	var bnode := Node3D.new()
	add_child(bnode)
	bnode.global_position = center

	var flash_col := Color(1.0, 0.45, 0.22)
	var life_total := 3.0

	if kind == "rocket":
		# 1. আকাশ রকেট — Crisp Fiery Ruby-Gold Hollow Ring + Bright Peony Core!
		var ruby := Color(1.0, 0.18, 0.28)
		var amber := Color(1.0, 0.80, 0.18)
		_add_ring_burst(bnode, ruby, 44, 7.2, 2.2, 0.16, Vector3(0.18, 1.0, 0.32).normalized())
		_add_burst_layer(bnode, amber, 36, 4.4, 1.9, 0.12, -2.4, 2.0)
		_add_burst_layer(bnode, Color(1.0, 0.98, 0.88), 20, 2.5, 1.2, 0.10, -1.8, 2.4)
		flash_col = ruby
		life_total = 2.6

	elif kind == "star":
		# 2. রঙিন তারা-বাজি — 6-Pointed Electric Cyan-Violet Geometric Star + Long Golden Willow Waterfall!
		var cyan := Color(0.16, 0.95, 1.0)
		var violet := Color(0.92, 0.28, 1.0)
		var willow_gold := Color(1.0, 0.86, 0.36)
		# 6 sharp radiant star spikes arranged evenly like a sky star!
		_add_star_points_burst(bnode, cyan, violet, 6, 9.6, 2.1, 0.16)
		# Long cascading weeping golden willow waterfall trails!
		_add_burst_layer(bnode, willow_gold, 68, 6.4, 3.6, 0.13, -5.4, 1.2)
		_add_burst_layer(bnode, Color(0.86, 0.96, 1.0), 34, 4.6, 3.2, 0.10, -4.8, 1.4)
		flash_col = cyan
		life_total = 4.0

	else:
		# 3. রাজকীয় আতশবাজি — Giant Double Tilted Saturn Rings + Royal Crown + Delayed Crossette Sub-Bursts!
		var royal_cols := [
			[Color(0.76, 0.24, 1.0), Color(0.18, 0.98, 0.68), Color(1.0, 0.86, 0.22)],
			[Color(1.0, 0.22, 0.62), Color(0.24, 0.92, 1.0), Color(1.0, 0.90, 0.32)],
			[Color(1.0, 0.66, 0.12), Color(0.32, 1.0, 0.46), Color(0.96, 0.36, 1.0)],
		]
		var pal: Array = royal_cols[_rng.randi_range(0, royal_cols.size() - 1)]
		# Horizontal + tilted intersecting Saturn rings!
		_add_ring_burst(bnode, pal[0], 54, 10.2, 2.7, 0.17, Vector3(0.0, 1.0, 0.20).normalized())
		_add_ring_burst(bnode, pal[1], 54, 9.4, 2.6, 0.16, Vector3(0.78, 0.56, 0.22).normalized())
		# Giant sparkling golden chrysanthemum sphere!
		_add_burst_layer(bnode, pal[2], 64, 8.2, 2.9, 0.15, -3.2, 1.5)
		_add_burst_layer(bnode, Color(1.0, 0.98, 0.90), 36, 11.4, 2.2, 0.12, -2.0, 2.2)

		# Queue 4 delayed Crossette crackling sub-bursts around the main explosion!
		for si in range(4):
			var sa := (TAU * float(si) / 4.0) + _rng.randf_range(-0.25, 0.25)
			var sub_p := center + Vector3(cos(sa) * 4.4, _rng.randf_range(-1.0, 2.2), sin(sa) * 3.0)
			_delayed_sub_bursts.append({
				"pos": sub_p,
				"col": pal[si % pal.size()],
				"delay": 0.44 + float(si) * 0.08,
			})
		flash_col = pal[0]
		life_total = 3.6

	# Bright colorful sky flash illuminating the Dhaka rooftops below!
	if is_instance_valid(_sky_flash_light):
		_sky_flash_light.global_position = center
		_sky_flash_light.light_color = flash_col
		_sky_flash_light.light_energy = 10.5 if kind == "grand" else 8.2

	_bursts.append({ "node": bnode, "center": center, "age": 0.0, "life": life_total })
	_play_fw_sfx("boom")


func _spawn_crossette_sub_burst(center: Vector3, col: Color) -> void:
	var bnode := Node3D.new()
	add_child(bnode)
	bnode.global_position = center
	_add_burst_layer(bnode, col, 28, 5.2, 1.7, 0.13, -3.4, 2.0)
	_add_burst_layer(bnode, Color(1.0, 0.98, 0.85), 14, 3.4, 1.3, 0.10, -2.8, 2.2)
	if is_instance_valid(_sky_flash_light):
		_sky_flash_light.global_position = center
		_sky_flash_light.light_color = col
		_sky_flash_light.light_energy = 6.0
	_bursts.append({ "node": bnode, "center": center, "age": 0.0, "life": 1.9 })
	_play_fw_sfx("boom")


## Spawns a crisp planar Saturn/Halo Ring of glowing firework particles!
func _add_ring_burst(parent: Node3D, col: Color, count: int, speed: float, life: float, rad: float, ring_normal: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.98
	p.emitting = true
	p.amount = count
	p.lifetime = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_radius = 0.42
	p.emission_ring_inner_radius = 0.38
	p.emission_ring_height = 0.04
	p.emission_ring_axis = ring_normal
	p.direction = Vector3.ZERO
	p.spread = 0.0
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 0.0
	p.radial_accel_min = speed * 2.1
	p.radial_accel_max = speed * 2.4
	p.gravity = Vector3(0.0, -2.2, 0.0)
	p.damping_min = 1.9
	p.damping_max = 2.3
	p.mesh = _make_spark_mesh(col, rad)
	p.color_ramp = _make_spark_gradient(col)
	parent.add_child(p)


## Spawns a geometric N-pointed sky star using tight directional spark jets!
func _add_star_points_burst(parent: Node3D, col_a: Color, col_b: Color, num_points: int, speed: float, life: float, rad: float) -> void:
	for i in range(num_points):
		var ang := TAU * float(i) / float(num_points)
		var jet_dir := Vector3(cos(ang), sin(ang), 0.12 * cos(ang * 2.0)).normalized()
		var col := col_a if (i % 2 == 0) else col_b
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.explosiveness = 0.94
		p.emitting = true
		p.amount = 14
		p.lifetime = life
		p.direction = jet_dir
		p.spread = 5.5
		p.gravity = Vector3(0.0, -2.0, 0.0)
		p.damping_min = 1.5
		p.damping_max = 2.1
		p.initial_velocity_min = speed * 0.45
		p.initial_velocity_max = speed * 1.05
		p.mesh = _make_spark_mesh(col, rad)
		p.color_ramp = _make_spark_gradient(col)
		parent.add_child(p)


func _add_burst_layer(parent: Node3D, col: Color, amount: int, speed: float, life: float, rad: float, grav_y: float = -2.6, damp: float = 2.0) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.96
	p.emitting = true
	p.amount = amount
	p.lifetime = life
	p.spread = 180.0
	p.gravity = Vector3(0.0, grav_y, 0.0)
	p.damping_min = damp * 0.8
	p.damping_max = damp * 1.2
	p.initial_velocity_min = speed * 0.65
	p.initial_velocity_max = speed * 1.12
	p.mesh = _make_spark_mesh(col, rad)
	p.color_ramp = _make_spark_gradient(col)
	parent.add_child(p)


func _make_spark_mesh(col: Color, rad: float) -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = rad
	sm.height = rad * 2.0
	sm.radial_segments = 6
	sm.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_color = col
	sm.material = mat
	return sm


func _make_spark_gradient(col: Color) -> Gradient:
	var g := Gradient.new()
	g.set_offset(0, 0.0)
	g.set_color(0, Color(1.0, 1.0, 0.96, 1.0))
	g.set_offset(1, 0.25)
	g.set_color(1, Color(col.r, col.g, col.b, 1.0))
	g.add_point(1.0, Color(col.r, col.g, col.b, 0.0))
	return g


func _build_launch_pad_3d() -> void:
	var pad := Node3D.new()
	pad.name = "RooftopFireworksPad"
	pad.position = LAUNCH_PAD_POS
	add_child(pad)

	var wood_m := _mat(Color(0.36, 0.22, 0.12), 0.82)
	var red_m := _mat(Color(0.84, 0.16, 0.20), 0.45)
	var gold_m := _mat(Color(0.95, 0.76, 0.20), 0.40)
	var purple_m := _mat(Color(0.58, 0.18, 0.78), 0.45)

	# Festive wooden firework crate & launcher tubes with colorful rocket cones poking out!
	_add_box(pad, Vector3(0.92, 0.48, 0.56), Vector3(0.0, 0.24, 0.0), wood_m)
	_add_box(pad, Vector3(0.96, 0.06, 0.60), Vector3(0.0, 0.49, 0.0), red_m)

	var tube_cols := [red_m, gold_m, purple_m, red_m]
	for i in range(4):
		var tx := -0.28 + float(i) * 0.185
		_add_cyl(pad, 0.042, 0.045, 0.44, Vector3(tx, 0.68, 0.0), Vector3(-6.0, 0.0, float(i - 1.5) * 4.0), tube_cols[i])
		_add_cyl(pad, 0.004, 0.044, 0.14, Vector3(tx, 0.96, -0.02), Vector3(-6.0, 0.0, float(i - 1.5) * 4.0), gold_m)

	# Pure Bangla glowing rooftop fireworks signboard
	var lbl := Label3D.new()
	if ResourceLoader.exists("res://fonts/KohinoorBangla.ttc"):
		lbl.font = load("res://fonts/KohinoorBangla.ttc")
	lbl.text = "ছাদের আতশবাজি মঞ্চ\nআকাশে রঙিন বাজি ওড়ান"
	lbl.position = Vector3(0.0, 1.55, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.shaded = false
	lbl.font_size = 28
	lbl.pixel_size = 0.0038
	lbl.modulate = Color(1.0, 0.90, 0.42)
	lbl.outline_size = 7
	lbl.outline_modulate = Color(0.18, 0.05, 0.10)
	pad.add_child(lbl)

	# Reusable sky flash OmniLight3D
	_sky_flash_light = OmniLight3D.new()
	_sky_flash_light.light_energy = 0.0
	_sky_flash_light.omni_range = 34.0
	_sky_flash_light.shadow_enabled = false
	add_child(_sky_flash_light)


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 33
	add_child(_hud)

	var anchor := MarginContainer.new()
	anchor.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	anchor.grow_vertical = Control.GROW_DIRECTION_BEGIN
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_theme_constant_override("margin_bottom", 18)
	_hud.add_child(anchor)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(center)

	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = COL_GLASS
	st.border_color = COL_GOLD
	st.set_border_width_all(2)
	st.set_corner_radius_all(18)
	st.content_margin_left = 18
	st.content_margin_right = 18
	st.content_margin_top = 12
	st.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", st)
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)

	var ttl := Label.new()
	ttl.text = "ছাদের আতশবাজি মঞ্চ • আকাশে রঙিন উৎসব"
	ttl.add_theme_font_size_override("font_size", 17)
	ttl.add_theme_color_override("font_color", COL_GOLD)
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(ttl)

	_status_lbl = Label.new()
	_status_lbl.text = "পছন্দের আতশবাজি বেছে নিন — আকাশে রঙিন আলোর খেলা দেখুন!"
	_status_lbl.add_theme_font_size_override("font_size", 13)
	_status_lbl.add_theme_color_override("font_color", COL_CREAM)
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_status_lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)

	_btn_rocket = _mk_btn("আকাশ রকেট", COL_CRIMSON, COL_CREAM)
	_btn_rocket.pressed.connect(func() -> void: _try_launch("firework_rocket"))
	row.add_child(_btn_rocket)

	_btn_star = _mk_btn("রঙিন তারা-বাজি", COL_GOLD, COL_INK)
	_btn_star.pressed.connect(func() -> void: _try_launch("firework_star"))
	row.add_child(_btn_star)

	_btn_grand = _mk_btn("রাজকীয় আতশবাজি", Color(0.56, 0.18, 0.78), COL_CREAM)
	_btn_grand.pressed.connect(func() -> void: _try_launch("firework_grand"))
	row.add_child(_btn_grand)

	var buy_btn := _mk_btn("মুদির দোকান থেকে কিনুন", COL_TEAL, COL_CREAM)
	buy_btn.pressed.connect(func() -> void:
		close_fireworks()
		open_shop_requested.emit()
	)
	row.add_child(buy_btn)

	var exit_b := _mk_btn("ছাদে ফিরুন", Color(0.28, 0.30, 0.34), COL_CREAM)
	exit_b.pressed.connect(close_fireworks)
	row.add_child(exit_b)


func _refresh_buttons() -> void:
	var gs := get_node_or_null("/root/GameState")
	var c1: int = gs.get_item_count("firework_rocket") if gs else 0
	var c2: int = gs.get_item_count("firework_star") if gs else 0
	var c3: int = gs.get_item_count("firework_grand") if gs else 0
	if is_instance_valid(_btn_rocket):
		_btn_rocket.text = "আকাশ রকেট (%d)" % c1
	if is_instance_valid(_btn_star):
		_btn_star.text = "রঙিন তারা-বাজি (%d)" % c2
	if is_instance_valid(_btn_grand):
		_btn_grand.text = "রাজকীয় আতশবাজি (%d)" % c3


func _resolve_refs() -> void:
	var ps := get_tree().get_nodes_in_group("player")
	if ps.size() > 0 and ps[0] is ParaPlayer:
		_player = ps[0]
	var cam := get_viewport().get_camera_3d()
	if cam is FollowCamera:
		_camera = cam as FollowCamera


func _play_fw_sfx(kind: String) -> void:
	var sc := get_tree().current_scene
	var audio := sc.get_node_or_null("MohollaAudio") if is_instance_valid(sc) else null
	if audio == null:
		return
	if kind == "launch" and audio.has_method("play_firework_launch"):
		audio.play_firework_launch()
	elif kind == "boom" and audio.has_method("play_firework_boom"):
		audio.play_firework_boom()


func _play_fw_voice(kind: String) -> void:
	var sc := get_tree().current_scene
	var audio := sc.get_node_or_null("MohollaAudio") if is_instance_valid(sc) else null
	if audio and audio.has_method("play_firework_voice"):
		audio.play_firework_voice(kind)


func _mat(col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


func _add_box(p: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = sz
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	p.add_child(mi)


func _add_cyl(p: Node3D, tr: float, br: float, h: float, pos: Vector3, rot: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = tr
	m.bottom_radius = br
	m.height = h
	m.radial_segments = 12
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	p.add_child(mi)


func _mk_btn(txt: String, bg: Color, tc: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(118, 42)
	b.add_theme_font_size_override("font_size", 13)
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
