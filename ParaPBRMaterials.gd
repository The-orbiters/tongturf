class_name ParaPBRMaterials
extends RefCounted
## Lightweight Procedural PBR Material & Tiled Texture Library for "Tong & Turf"
## (Godot 4.3+, Compatibility renderer — WebGL 2.0 & Android friendly).
##
## Generates crisp, cached 128x128 tiled textures (albedo + subtle normal/bump feel)
## for realistic goli asphalt, Dhaka rooftop terrazzo/mosaic concrete, weathered plaster
## buildings, mossy pond ghat bricks, animated shimmering pond water, badminton court grip,
## and patterned Bengali indoor tiles.

static var _cache: Dictionary = {}


static func get_asphalt_road() -> StandardMaterial3D:
	if _cache.has("asphalt"):
		return _cache["asphalt"]
	var tex := _make_tiled_tex(128, func(u: float, v: float) -> Color:
		var grain := sin(u * 290.0) * cos(v * 270.0) * 0.028 + sin((u + v) * 140.0) * 0.015
		var tire := absf(v - 0.30) < 0.09 or absf(v - 0.70) < 0.09
		var base := 0.17 if tire else 0.21
		return Color(base + grain, base + grain, base + 0.015 + grain)
	)
	var m := _pbr(tex, Vector3(14.0, 2.2, 1.0), 0.90, 0.0)
	_cache["asphalt"] = m
	return m


static func get_concrete_sidewalk() -> StandardMaterial3D:
	if _cache.has("sidewalk"):
		return _cache["sidewalk"]
	var tex := _make_tiled_tex(128, func(u: float, v: float) -> Color:
		var seam := (fmod(u * 4.0, 1.0) < 0.035) or (fmod(v * 2.0, 1.0) < 0.035)
		var grit := sin(u * 180.0 + v * 160.0) * 0.025
		var moss := maxf(0.0, sin(u * 19.0) * cos(v * 17.0)) * 0.08
		var b := 0.36 if seam else 0.54
		return Color(b + grit - moss * 0.5, b - 0.01 + grit + moss * 0.35, b - 0.05 + grit - moss * 0.4)
	)
	var m := _pbr(tex, Vector3(12.0, 2.0, 1.0), 0.92, 0.0)
	_cache["sidewalk"] = m
	return m


static func get_rooftop_terrazzo() -> StandardMaterial3D:
	if _cache.has("rooftop_terrazzo"):
		return _cache["rooftop_terrazzo"]
	var tex := _make_tiled_tex(128, func(u: float, v: float) -> Color:
		# Classic Dhaka cement-mosaic rooftop tiles with subtle monsoon weathering
		var grout := (fmod(u * 6.0, 1.0) < 0.04) or (fmod(v * 6.0, 1.0) < 0.04)
		var speck := sin(u * 230.0) * cos(v * 210.0) * 0.038
		var damp := maxf(0.0, sin(u * 11.0 + cos(v * 9.0))) * 0.06
		var base := 0.42 if grout else 0.62
		return Color(base + speck - damp, base - 0.02 + speck - damp * 0.7, base - 0.06 + speck - damp)
	)
	var m := _pbr(tex, Vector3(3.5, 3.0, 1.0), 0.86, 0.0)
	_cache["rooftop_terrazzo"] = m
	return m


static func get_weathered_plaster(key: String, tint: Color) -> StandardMaterial3D:
	var ck := "plaster_" + key
	if _cache.has(ck):
		return _cache[ck]
	var tex := _make_tiled_tex(128, func(u: float, v: float) -> Color:
		var stucco := sin(u * 150.0) * cos(v * 130.0) * 0.026
		var streak := maxf(0.0, sin(u * 29.0)) * (1.0 - v) * 0.09
		var c := Color(
			clampf(tint.r + stucco - streak, 0.0, 1.0),
			clampf(tint.g + stucco - streak * 0.85, 0.0, 1.0),
			clampf(tint.b + stucco - streak * 0.75, 0.0, 1.0)
		)
		return c
	)
	var m := _pbr(tex, Vector3(2.2, 2.2, 1.0), 0.90, 0.0)
	_cache[ck] = m
	return m


static func get_pond_grass() -> StandardMaterial3D:
	if _cache.has("pond_grass"):
		return _cache["pond_grass"]
	var tex := _make_tiled_tex(128, func(u: float, v: float) -> Color:
		var blade := sin(u * 240.0 + sin(v * 60.0)) * 0.045 + cos(v * 190.0) * 0.03
		var patch := sin(u * 14.0) * cos(v * 14.0) * 0.06
		return Color(0.18 + blade * 0.6 + patch * 0.5, 0.40 + blade + patch, 0.16 + blade * 0.4)
	)
	var m := _pbr(tex, Vector3(4.5, 4.5, 1.0), 0.94, 0.0)
	_cache["pond_grass"] = m
	return m


static func get_ghat_brick() -> StandardMaterial3D:
	if _cache.has("ghat_brick"):
		return _cache["ghat_brick"]
	var tex := _make_tiled_tex(128, func(u: float, v: float) -> Color:
		var row := int(floor(v * 8.0))
		var off := 0.5 if (row % 2 == 1) else 0.0
		var mortar := (fmod(v * 8.0, 1.0) < 0.09) or (fmod(u * 4.0 + off, 1.0) < 0.06)
		var moss := maxf(0.0, sin(u * 17.0) * cos(v * 13.0)) * 0.14
		if mortar:
			return Color(0.46 - moss * 0.3, 0.45 + moss * 0.2, 0.41 - moss * 0.3)
		var grit := sin(u * 190.0) * cos(v * 170.0) * 0.03
		return Color(0.62 + grit - moss * 0.5, 0.31 + grit + moss * 0.35, 0.22 + grit - moss * 0.3)
	)
	var m := _pbr(tex, Vector3(2.5, 1.5, 1.0), 0.90, 0.0)
	_cache["ghat_brick"] = m
	return m


static func get_pond_water() -> StandardMaterial3D:
	if _cache.has("pond_water"):
		return _cache["pond_water"]
	# Shimmering animated ripple albedo + normal texture (scrolled in ParaPondAndSports._process!)
	var col_tex := _make_tiled_tex(128, func(u: float, v: float) -> Color:
		var w1 := sin(u * TAU * 4.0 + sin(v * TAU * 3.0) * 0.8)
		var w2 := cos(v * TAU * 5.0 - sin(u * TAU * 3.0) * 0.7)
		var caust := clampf((w1 + w2) * 0.25 + 0.5, 0.0, 1.0)
		return Color(0.05 + caust * 0.08, 0.34 + caust * 0.16, 0.38 + caust * 0.16, 0.82)
	, true)
	var norm_tex := _make_water_normal_tex(128)
	var m := StandardMaterial3D.new()
	m.albedo_texture = col_tex
	m.normal_enabled = true
	m.normal_texture = norm_tex
	m.normal_scale = 0.55
	m.roughness = 0.14
	m.metallic = 0.18
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.uv1_scale = Vector3(4.0, 4.0, 1.0)
	_cache["pond_water"] = m
	return m


static func get_badminton_court() -> StandardMaterial3D:
	if _cache.has("badminton_court"):
		return _cache["badminton_court"]
	var tex := _make_tiled_tex(128, func(u: float, v: float) -> Color:
		var grip := sin(u * 320.0) * cos(v * 320.0) * 0.020 + sin((u - v) * 90.0) * 0.012
		return Color(0.06 + grip, 0.44 + grip, 0.28 + grip)
	)
	var m := _pbr(tex, Vector3(4.0, 7.0, 1.0), 0.76, 0.0)
	_cache["badminton_court"] = m
	return m


static func get_indoor_bengali_tile() -> StandardMaterial3D:
	if _cache.has("indoor_tile"):
		return _cache["indoor_tile"]
	var tex := _make_tiled_tex(128, func(u: float, v: float) -> Color:
		var tx := fmod(u * 4.0, 1.0)
		var ty := fmod(v * 4.0, 1.0)
		var border := tx < 0.05 or ty < 0.05 or tx > 0.95 or ty > 0.95
		var checker := (int(floor(u * 4.0)) + int(floor(v * 4.0))) % 2 == 0
		if border:
			return Color(0.32, 0.26, 0.20)
		var motif := absf(tx - 0.5) + absf(ty - 0.5) < 0.18
		if motif:
			return Color(0.74, 0.42, 0.24)
		return Color(0.84, 0.78, 0.66) if checker else Color(0.74, 0.66, 0.54)
	)
	var m := _pbr(tex, Vector3(3.2, 2.6, 1.0), 0.68, 0.0)
	_cache["indoor_tile"] = m
	return m


static func get_chess_maple_wood() -> StandardMaterial3D:
	if _cache.has("chess_maple"):
		return _cache["chess_maple"]
	# Warm natural Honey Maple / Birch woodgrain matching reference photo (#EAD0B2 / #DCBA94)
	var tex := _make_tiled_tex(128, func(u: float, v: float) -> Color:
		var streak := sin(u * 42.0 + sin(v * 6.0) * 1.4) * 0.032 + sin(u * 135.0) * 0.014
		var pores := sin(v * 180.0 + u * 30.0) * 0.008
		return Color(
			clampf(0.91 + streak + pores, 0.0, 1.0),
			clampf(0.80 + streak * 0.95 + pores, 0.0, 1.0),
			clampf(0.67 + streak * 0.85 + pores, 0.0, 1.0)
		)
	)
	var m := _pbr(tex, Vector3(1.0, 1.0, 1.0), 0.34, 0.02)
	_cache["chess_maple"] = m
	return m


static func get_chess_walnut_wood() -> StandardMaterial3D:
	if _cache.has("chess_walnut"):
		return _cache["chess_walnut"]
	# Rich American Black Walnut woodgrain matching reference photo (#5B3E2B / #3E2719)
	var tex := _make_tiled_tex(128, func(u: float, v: float) -> Color:
		var grain := sin(u * 38.0 + sin(v * 5.0) * 1.8) * 0.036 + cos(u * 120.0) * 0.016
		var band := sin(u * 12.0) * 0.024
		return Color(
			clampf(0.35 + grain + band, 0.0, 1.0),
			clampf(0.24 + grain * 0.78 + band * 0.75, 0.0, 1.0),
			clampf(0.17 + grain * 0.62 + band * 0.55, 0.0, 1.0)
		)
	)
	var m := _pbr(tex, Vector3(1.0, 1.0, 1.0), 0.36, 0.02)
	_cache["chess_walnut"] = m
	return m


static func get_chess_oak_table() -> StandardMaterial3D:
	if _cache.has("chess_oak"):
		return _cache["chess_oak"]
	# Light natural golden Oak tabletop underneath the Walnut/Maple chessboard
	var tex := _make_tiled_tex(128, func(u: float, v: float) -> Color:
		var grain := sin(v * 46.0 + sin(u * 4.0) * 1.2) * 0.030 + sin(v * 140.0) * 0.012
		return Color(
			clampf(0.83 + grain, 0.0, 1.0),
			clampf(0.69 + grain * 0.90, 0.0, 1.0),
			clampf(0.52 + grain * 0.75, 0.0, 1.0)
		)
	)
	var m := _pbr(tex, Vector3(2.0, 2.0, 1.0), 0.50, 0.0)
	_cache["chess_oak"] = m
	return m


static func _pbr(tex: ImageTexture, uv_scale: Vector3, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.uv1_scale = uv_scale
	m.roughness = rough
	m.metallic = metal
	return m


static func _make_tiled_tex(sz: int, fn: Callable, with_alpha: bool = false) -> ImageTexture:
	var fmt := Image.FORMAT_RGBA8 if with_alpha else Image.FORMAT_RGB8
	var img := Image.create(sz, sz, false, fmt)
	for y in range(sz):
		var v := float(y) / float(sz)
		for x in range(sz):
			var u := float(x) / float(sz)
			img.set_pixel(x, y, fn.call(u, v))
	return ImageTexture.create_from_image(img)


static func _make_water_normal_tex(sz: int) -> ImageTexture:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	for y in range(sz):
		var v := float(y) / float(sz)
		for x in range(sz):
			var u := float(x) / float(sz)
			var dx := cos(u * TAU * 4.0 + v * TAU * 2.0) * 0.35 + cos(u * TAU * 7.0) * 0.15
			var dy := sin(v * TAU * 5.0 - u * TAU * 2.0) * 0.35 + sin(v * TAU * 6.0) * 0.15
			var n := Vector3(-dx, -dy, 1.0).normalized()
			img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	return ImageTexture.create_from_image(img)
