class_name ParaCharacterAppearance
extends RefCounted
## Smooth, human-like Bangladeshi & Indian character and dress-up builder for
## "Tong & Turf" (Godot 4.3+, Compatibility renderer — WebGL 2.0 & Android).
##
## Uses smooth CapsuleMesh, SphereMesh, and high-segment CylinderMesh primitives
## for organic human proportions (neck, oval head, eyes, brows, nose, smile, ears,
## rounded shoulders, tapered limbs, hands, and flowing South Asian outfits).

const MALE_GLB_PATH := "res://models/para_male_bhai.glb"
const FEMALE_GLB_PATH := "res://models/para_female_apu.glb"

const MALE_OUTFITS: Array[Dictionary] = [
	{
		"id": "dhaka_panjabi",
		"name": "Dhaka Panjabi",
		"tag": "Classic Teal",
		"style": "panjabi",
		"pattern": "stripe",
		"top": Color(0.11, 0.48, 0.44),
		"bottom": Color(0.93, 0.90, 0.82),
		"accent": Color(0.94, 0.77, 0.30),
		"swatch": Color(0.11, 0.48, 0.44),
		"has_vest": false,
		"has_shawl": false,
		"has_gamcha": false,
	},
	{
		"id": "festive_kurta_vest",
		"name": "Kurta & Vest",
		"tag": "Festive Gold",
		"style": "panjabi",
		"pattern": "brocade",
		"top": Color(0.92, 0.64, 0.16),
		"bottom": Color(0.95, 0.93, 0.88),
		"accent": Color(0.56, 0.12, 0.16),
		"swatch": Color(0.92, 0.64, 0.16),
		"has_vest": true,
		"has_shawl": false,
		"has_gamcha": false,
	},
	{
		"id": "para_lungi_tee",
		"name": "Para Lungi",
		"tag": "Adda Street",
		"style": "lungi",
		"pattern": "plaid",
		"top": Color(0.86, 0.88, 0.90),
		"bottom": Color(0.16, 0.28, 0.52),
		"accent": Color(0.76, 0.18, 0.22),
		"swatch": Color(0.16, 0.28, 0.52),
		"has_vest": false,
		"has_shawl": false,
		"has_gamcha": true,
	},
	{
		"id": "kolkata_shawl",
		"name": "Panjabi & Shawl",
		"tag": "Winter Adda",
		"style": "panjabi",
		"pattern": "stripe",
		"top": Color(0.92, 0.88, 0.78),
		"bottom": Color(0.22, 0.24, 0.30),
		"accent": Color(0.68, 0.14, 0.18),
		"swatch": Color(0.68, 0.14, 0.18),
		"has_vest": false,
		"has_shawl": true,
		"has_gamcha": false,
		"has_tupi": true,
	},
	{
		"id": "royal_sherwani_blue",
		"name": "Royal Indigo",
		"tag": "Evening Chic",
		"style": "panjabi",
		"pattern": "brocade",
		"top": Color(0.14, 0.26, 0.58),
		"bottom": Color(0.94, 0.92, 0.86),
		"accent": Color(0.96, 0.80, 0.28),
		"swatch": Color(0.14, 0.26, 0.58),
		"has_vest": true,
		"has_shawl": false,
		"has_gamcha": false,
	},
	{
		"id": "sylhet_maroon_panjabi",
		"name": "Sylhet Maroon",
		"tag": "Adda Special",
		"style": "panjabi",
		"pattern": "stripe",
		"top": Color(0.56, 0.12, 0.20),
		"bottom": Color(0.92, 0.88, 0.80),
		"accent": Color(0.95, 0.78, 0.32),
		"swatch": Color(0.56, 0.12, 0.20),
		"has_vest": false,
		"has_shawl": false,
		"has_gamcha": false,
		"has_shades": true,
	},
	{
		"id": "cricket_jersey_bd",
		"name": "Deshi Sports",
		"tag": "Turf & Court",
		"style": "panjabi",
		"pattern": "jersey",
		"top": Color(0.06, 0.44, 0.24),
		"bottom": Color(0.12, 0.16, 0.22),
		"accent": Color(0.86, 0.14, 0.18),
		"swatch": Color(0.06, 0.44, 0.24),
		"has_vest": false,
		"has_shawl": false,
		"has_gamcha": false,
		"has_headband": true,
	},
	{
		"id": "chittagong_olive_fatua",
		"name": "Olive Fatua",
		"tag": "Party DJ",
		"style": "panjabi",
		"pattern": "plaid",
		"top": Color(0.36, 0.46, 0.22),
		"bottom": Color(0.18, 0.20, 0.26),
		"accent": Color(0.96, 0.62, 0.18),
		"swatch": Color(0.36, 0.46, 0.22),
		"has_vest": false,
		"has_shawl": false,
		"has_gamcha": false,
		"has_shades": true,
	},
]

const FEMALE_OUTFITS: Array[Dictionary] = [
	{
		"id": "jamdani_sharee",
		"name": "Jamdani Sharee",
		"tag": "Crimson & Gold",
		"style": "sharee",
		"pattern": "jamdani",
		"top": Color(0.76, 0.11, 0.18),
		"bottom": Color(0.82, 0.14, 0.20),
		"accent": Color(0.96, 0.78, 0.24),
		"swatch": Color(0.76, 0.11, 0.18),
		"hair_style": "khopa",
	},
	{
		"id": "salwar_kameez",
		"name": "Salwar Kameez",
		"tag": "Teal & Orna",
		"style": "kameez",
		"pattern": "stripe",
		"top": Color(0.08, 0.50, 0.52),
		"bottom": Color(0.94, 0.90, 0.80),
		"accent": Color(0.90, 0.24, 0.48),
		"swatch": Color(0.08, 0.50, 0.52),
		"hair_style": "braid",
		"has_orna": true,
	},
	{
		"id": "basanta_sharee",
		"name": "Basanta Sharee",
		"tag": "Marigold & Green",
		"style": "sharee",
		"pattern": "jamdani",
		"top": Color(0.12, 0.46, 0.24),
		"bottom": Color(0.95, 0.72, 0.14),
		"accent": Color(0.78, 0.14, 0.16),
		"swatch": Color(0.95, 0.72, 0.14),
		"hair_style": "khopa",
	},
	{
		"id": "indigo_kurti",
		"name": "Indigo Kurti",
		"tag": "Indo-Fusion",
		"style": "kameez",
		"pattern": "brocade",
		"top": Color(0.24, 0.22, 0.58),
		"bottom": Color(0.95, 0.91, 0.84),
		"accent": Color(0.94, 0.68, 0.22),
		"swatch": Color(0.24, 0.22, 0.58),
		"hair_style": "braid",
		"has_orna": true,
	},
	{
		"id": "royal_purple_banarasi",
		"name": "Banarasi Purple",
		"tag": "Party Queen",
		"style": "sharee",
		"pattern": "brocade",
		"top": Color(0.46, 0.12, 0.52),
		"bottom": Color(0.54, 0.16, 0.58),
		"accent": Color(0.98, 0.82, 0.28),
		"swatch": Color(0.46, 0.12, 0.52),
		"hair_style": "khopa",
	},
	{
		"id": "rose_pink_anarkali",
		"name": "Rose Anarkali",
		"tag": "Chhad Glam",
		"style": "kameez",
		"pattern": "jamdani",
		"top": Color(0.86, 0.24, 0.48),
		"bottom": Color(0.96, 0.88, 0.90),
		"accent": Color(0.98, 0.80, 0.24),
		"swatch": Color(0.86, 0.24, 0.48),
		"hair_style": "braid",
		"has_orna": true,
	},
	{
		"id": "peacock_teal_sharee",
		"name": "Peacock Sharee",
		"tag": "Dhaka Classic",
		"style": "sharee",
		"pattern": "jamdani",
		"top": Color(0.06, 0.42, 0.52),
		"bottom": Color(0.08, 0.50, 0.56),
		"accent": Color(0.96, 0.62, 0.16),
		"swatch": Color(0.06, 0.42, 0.52),
		"hair_style": "khopa",
	},
	{
		"id": "mint_coral_kameez",
		"name": "Mint & Coral",
		"tag": "Evening Breeze",
		"style": "kameez",
		"pattern": "stripe",
		"top": Color(0.24, 0.64, 0.50),
		"bottom": Color(0.96, 0.94, 0.88),
		"accent": Color(0.94, 0.40, 0.30),
		"swatch": Color(0.24, 0.64, 0.50),
		"hair_style": "braid",
		"has_orna": true,
	},
]

static var _fabric_tex_cache: Dictionary = {}

const SKIN_TONES: Array[Color] = [
	Color(0.78, 0.58, 0.44),
	Color(0.70, 0.49, 0.36),
	Color(0.84, 0.65, 0.50),
	Color(0.62, 0.43, 0.31),
]


static func get_outfits_for_gender(gender: String) -> Array[Dictionary]:
	return FEMALE_OUTFITS if gender == "female" else MALE_OUTFITS


static func get_outfit_data(gender: String, outfit_id: String) -> Dictionary:
	var list := get_outfits_for_gender(gender)
	for entry in list:
		if entry["id"] == outfit_id:
			return entry
	return list[0]


## Builds a skinned 3D Blender GLB character (with live Desi outfit tinting &
## Idle/Walk/Sit AnimationPlayer), falling back gracefully if GLB is unavailable.
static func build_character(
	parent: Node3D,
	gender: String,
	outfit_id: String,
	skin_tone_idx: int = 0,
	include_cup_holder: bool = false,
	has_mustache: bool = false
) -> Dictionary:
	var glb_path := FEMALE_GLB_PATH if gender == "female" else MALE_GLB_PATH
	if ResourceLoader.exists(glb_path):
		var glb_rig := _build_from_blender_glb(parent, glb_path, gender, outfit_id, skin_tone_idx, include_cup_holder)
		if not glb_rig.is_empty():
			return glb_rig

	return _build_primitive_fallback(parent, gender, outfit_id, skin_tone_idx, include_cup_holder, has_mustache)


static func _build_from_blender_glb(
	parent: Node3D,
	glb_path: String,
	gender: String,
	outfit_id: String,
	skin_tone_idx: int,
	include_cup_holder: bool
) -> Dictionary:
	var packed := load(glb_path) as PackedScene
	if packed == null:
		return {}

	var visual_root := Node3D.new()
	visual_root.name = "VisualRoot"
	parent.add_child(visual_root)

	var model := packed.instantiate() as Node3D
	model.name = "BlenderCharacter"
	# Blender -Y exports directly to +Z forward in Godot Y-up (no 180-degree flip!)
	model.rotation_degrees.y = 0.0
	visual_root.add_child(model)

	# Apply rich patterned South Asian fabric textures & skin-tone diversity onto the Blender GLB materials!
	var outfit := get_outfit_data(gender, outfit_id)
	var skin_mults: Array[Color] = [
		Color(1.0, 1.0, 1.0),
		Color(0.92, 0.89, 0.86),
		Color(1.08, 1.04, 1.00),
		Color(0.84, 0.80, 0.76),
	]
	var skin_tint := skin_mults[posmod(skin_tone_idx, skin_mults.size())]
	_tint_glb_materials(model, outfit, skin_tint)

	# Attach authentic 3D Desi wearable accessories onto the Blender skeleton (Gamcha, Shawl, Tupi, Shades, Headband, Orna, Bangles)!
	var skel_acc := _find_skeleton(model)
	_attach_glb_accessories(model, skel_acc, gender, outfit)

	# Configure looping on Blender-baked Idle / Walk / Sit animations
	var anim_player := _find_anim_player(model)
	if is_instance_valid(anim_player):
		for anim_name in anim_player.get_animation_list():
			var anim := anim_player.get_animation(anim_name)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR
		if anim_player.has_animation("Idle"):
			anim_player.play("Idle")

	# Optional held tea/mango-juice cup attached cleanly to the character's right hand bone!
	var held_cup: Node3D = null
	var held_tea_mat: StandardMaterial3D = null
	if include_cup_holder:
		var cup_parent: Node3D = model
		var skel := _find_skeleton(model)
		if is_instance_valid(skel) and skel.find_bone("LowerArm.R") != -1:
			var attach := BoneAttachment3D.new()
			attach.bone_name = "LowerArm.R"
			skel.add_child(attach)
			cup_parent = attach

		held_cup = Node3D.new()
		held_cup.name = "HeldChaCup"
		held_cup.position = Vector3(0.0, 0.24, 0.04) if cup_parent is BoneAttachment3D else Vector3(0.28, 0.84, 0.14)
		held_cup.visible = false
		cup_parent.add_child(held_cup)
		_add_cyl(held_cup, 0.040, 0.028, 0.074, Vector3.ZERO, _mat(Color(0.72, 0.36, 0.22), 0.82), Vector3.ZERO, 16)
		held_tea_mat = _mat(Color(0.68, 0.43, 0.23), 0.22)
		_add_cyl(held_cup, 0.034, 0.032, 0.014, Vector3(0.0, 0.028, 0.0), held_tea_mat, Vector3.ZERO, 14)

	return {
		"is_glb": true,
		"visual_root": visual_root,
		"model_root": model,
		"anim_player": anim_player,
		"body_pivot": model,
		"head_pivot": null,
		"left_arm": null,
		"right_arm": null,
		"left_thigh": null,
		"right_thigh": null,
		"left_shin": null,
		"right_shin": null,
		"held_cup": held_cup,
		"held_tea_mat": held_tea_mat,
	}


static func _tint_glb_materials(node: Node, outfit: Dictionary, skin_tint: Color) -> void:
	var oid: String = String(outfit.get("id", "default"))
	var pat: String = String(outfit.get("pattern", "stripe"))
	var top_col: Color = outfit["top"]
	var bot_col: Color = outfit["bottom"]
	var acc_col: Color = outfit["accent"]

	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for surf_idx in range(mi.mesh.get_surface_count()):
				var base_mat := mi.get_active_material(surf_idx)
				if base_mat is StandardMaterial3D:
					var dup := (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					var m_name := base_mat.resource_name
					if m_name.ends_with("_Skin"):
						dup.albedo_color = skin_tint
					elif m_name.ends_with("_TopCloth"):
						dup.albedo_texture = _get_patterned_fabric_tex(oid + "_top", top_col, acc_col, pat)
						dup.albedo_color = Color.WHITE
						dup.uv1_scale = Vector3(2.2, 2.2, 1.0)
					elif m_name.ends_with("_BottomCloth"):
						var bot_pat := "plaid" if outfit.get("style", "") == "lungi" else ("jamdani" if outfit.get("style", "") == "sharee" else "weave")
						dup.albedo_texture = _get_patterned_fabric_tex(oid + "_bot", bot_col, acc_col, bot_pat)
						dup.albedo_color = Color.WHITE
						dup.uv1_scale = Vector3(2.2, 2.2, 1.0)
					elif m_name.ends_with("_Accent"):
						dup.albedo_color = acc_col
					dup.roughness = maxf(dup.roughness, 0.78)
					mi.set_surface_override_material(surf_idx, dup)
	for child in node.get_children():
		_tint_glb_materials(child, outfit, skin_tint)


static func _get_patterned_fabric_tex(cache_key: String, base_col: Color, acc_col: Color, pattern: String) -> ImageTexture:
	if _fabric_tex_cache.has(cache_key):
		return _fabric_tex_cache[cache_key]
	const SZ := 64
	var img := Image.create(SZ, SZ, false, Image.FORMAT_RGB8)
	for y in range(SZ):
		var v := float(y) / float(SZ)
		for x in range(SZ):
			var u := float(x) / float(SZ)
			var weave := (sin(u * TAU * 24.0) * cos(v * TAU * 24.0)) * 0.032
			var c := Color(
				clampf(base_col.r + weave, 0.0, 1.0),
				clampf(base_col.g + weave, 0.0, 1.0),
				clampf(base_col.b + weave, 0.0, 1.0)
			)
			match pattern:
				"jamdani":
					# Woven gold/accent Jamdani diamond motif & border
					var border := v < 0.14 or v > 0.86
					var dx := absf(fmod(u * 4.0, 1.0) - 0.5)
					var dy := absf(fmod(v * 4.0, 1.0) - 0.5)
					if border and (fmod(u * 12.0, 1.0) < 0.45):
						c = c.lerp(acc_col, 0.78)
					elif dx + dy < 0.18:
						c = c.lerp(acc_col, 0.62)
				"plaid":
					# Authentic Bangladeshi checkered lungi / gamcha weave
					var sx := fmod(u * 4.0, 1.0) < 0.18
					var sy := fmod(v * 4.0, 1.0) < 0.18
					if sx and sy:
						c = c.lerp(acc_col, 0.80)
					elif sx or sy:
						c = c.lerp(acc_col, 0.42)
				"brocade":
					# Rich festive kurta/banarasi subtle paisley dots
					var bx := absf(fmod(u * 6.0, 1.0) - 0.5)
					var by := absf(fmod(v * 6.0, 1.0) - 0.5)
					if bx * bx + by * by < 0.025:
						c = c.lerp(acc_col, 0.72)
				"jersey":
					# Deshi sports jersey shoulder & chest stripe
					if absf(v - 0.50) < 0.09:
						c = c.lerp(acc_col, 0.85)
				"stripe":
					if fmod(u * 8.0, 1.0) < 0.10:
						c = c.lerp(acc_col, 0.36)
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_fabric_tex_cache[cache_key] = tex
	return tex


static func _attach_glb_accessories(model: Node3D, skel: Skeleton3D, gender: String, outfit: Dictionary) -> void:
	if not is_instance_valid(skel):
		return
	var acc_mat := _mat(outfit["accent"], 0.76)
	var gold_mat := _mat(Color(0.95, 0.78, 0.24), 0.32, 0.72)

	# Authentic Bangladeshi Checkered Lungi Wrap attached to Hips/Pelvis when style == "lungi"!
	if outfit.get("style", "") == "lungi":
		var hip_bone := "Hips" if skel.find_bone("Hips") != -1 else ("Pelvis" if skel.find_bone("Pelvis") != -1 else ("Root" if skel.find_bone("Root") != -1 else ""))
		var lungi_parent: Node3D = model
		var lungi_y := 0.48
		if not hip_bone.is_empty():
			var lba := BoneAttachment3D.new()
			lba.bone_name = hip_bone
			skel.add_child(lba)
			lungi_parent = lba
			lungi_y = -0.34
		var lungi_tex := _get_patterned_fabric_tex("bangla_lungi_wrap", outfit["bottom"], outfit["accent"], "plaid")
		var l_mat := StandardMaterial3D.new()
		l_mat.albedo_texture = lungi_tex
		l_mat.uv1_scale = Vector3(3.0, 2.2, 1.0)
		l_mat.roughness = 0.86
		# Main draped checkered Lungi tube skirt + classic folded waist knot band!
		var skirt := _add_cyl(lungi_parent, 0.175, 0.215, 0.72, Vector3(0.0, lungi_y, 0.0), l_mat, Vector3.ZERO, 20)
		skirt.scale = Vector3(1.06, 1.0, 0.86)
		var waist_fold := _add_cyl(lungi_parent, 0.188, 0.184, 0.10, Vector3(0.0, lungi_y + 0.34, 0.0), l_mat, Vector3.ZERO, 20)
		waist_fold.scale = Vector3(1.08, 1.0, 0.88)

	# Chest-mounted accessories: Shoulder Gamcha, Winter Shawl/Muffler, or Female Orna/Dupatta
	var chest_bone := "Chest" if skel.find_bone("Chest") != -1 else ("Spine" if skel.find_bone("Spine") != -1 else "")
	if not chest_bone.is_empty():
		var has_chest_acc := bool(outfit.get("has_gamcha", false)) or bool(outfit.get("has_shawl", false)) or bool(outfit.get("has_orna", false))
		if has_chest_acc:
			var ba := BoneAttachment3D.new()
			ba.bone_name = chest_bone
			skel.add_child(ba)
			if bool(outfit.get("has_gamcha", false)):
				var gamcha_tex := _get_patterned_fabric_tex("gamcha_red", Color(0.82, 0.14, 0.16), Color(0.96, 0.94, 0.88), "plaid")
				var gm := StandardMaterial3D.new()
				gm.albedo_texture = gamcha_tex
				gm.roughness = 0.86
				var g1 := _add_capsule(ba, 0.055, 0.42, Vector3(-0.145, 0.05, 0.03), gm, Vector3(8.0, 0.0, 8.0))
				g1.scale = Vector3(0.85, 1.0, 1.35)
			if bool(outfit.get("has_shawl", false)):
				var s_ring := _add_cyl(ba, 0.195, 0.215, 0.13, Vector3(0.0, 0.14, 0.0), acc_mat, Vector3.ZERO, 16)
				s_ring.scale = Vector3(1.06, 1.0, 0.78)
				var s_tail := _add_capsule(ba, 0.068, 0.44, Vector3(-0.12, -0.06, 0.125), acc_mat, Vector3(0.0, 0.0, 10.0))
				s_tail.scale = Vector3(1.0, 1.0, 0.38)
			if bool(outfit.get("has_orna", false)):
				var o_neck := _add_capsule(ba, 0.038, 0.34, Vector3(0.0, 0.13, 0.105), acc_mat, Vector3(0.0, 0.0, 90.0))
				o_neck.scale = Vector3(1.0, 1.0, 0.52)
				for sx in [-0.14, 0.14]:
					var dr := _add_capsule(ba, 0.036, 0.42, Vector3(sx, -0.05, -0.10), acc_mat, Vector3(8.0, 0.0, 0.0))
					dr.scale = Vector3(1.0, 1.0, 0.42)

	# Head-mounted accessories: Tupi cap, Sporty Headband, Stylish Sunglasses, or Gold Forehead Bindi
	if skel.find_bone("Head") != -1:
		var has_head_acc := bool(outfit.get("has_tupi", false)) or bool(outfit.get("has_headband", false)) or bool(outfit.get("has_shades", false)) or (gender == "female")
		if has_head_acc:
			var hba := BoneAttachment3D.new()
			hba.bone_name = "Head"
			skel.add_child(hba)
			if bool(outfit.get("has_tupi", false)):
				var tupi_m := _mat(Color(0.96, 0.94, 0.88), 0.82)
				_add_cyl(hba, 0.118, 0.126, 0.075, Vector3(0.0, 0.20, -0.005), tupi_m, Vector3.ZERO, 18)
				_add_cyl(hba, 0.122, 0.122, 0.015, Vector3(0.0, 0.175, -0.005), gold_mat, Vector3.ZERO, 18)
			if bool(outfit.get("has_headband", false)):
				var hb := _add_cyl(hba, 0.126, 0.126, 0.036, Vector3(0.0, 0.165, 0.0), acc_mat, Vector3.ZERO, 18)
				hb.scale = Vector3(0.98, 1.0, 1.06)
			if bool(outfit.get("has_shades", false)):
				var shade_m := _mat(Color(0.06, 0.07, 0.10), 0.18, 0.45)
				for lx in [-0.044, 0.044]:
					var lens := _add_sphere(hba, 0.028, Vector3(lx, 0.125, 0.118), shade_m, 10, 6)
					lens.scale = Vector3(1.18, 0.72, 0.36)
				_add_capsule(hba, 0.006, 0.10, Vector3(0.0, 0.130, 0.118), gold_mat, Vector3(0.0, 0.0, 90.0))
			if gender == "female":
				_add_sphere(hba, 0.011, Vector3(0.0, 0.152, 0.122), acc_mat, 8, 5)

	# Gold Bangles on Female wrist!
	if gender == "female" and skel.find_bone("LowerArm.R") != -1:
		var wba := BoneAttachment3D.new()
		wba.bone_name = "LowerArm.R"
		skel.add_child(wba)
		_add_cyl(wba, 0.042, 0.042, 0.034, Vector3(0.0, 0.19, 0.0), gold_mat, Vector3.ZERO, 14)


static func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var found := _find_anim_player(c)
		if found != null:
			return found
	return null


static func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var found := _find_skeleton(c)
		if found != null:
			return found
	return null


static func _build_primitive_fallback(
	parent: Node3D,
	gender: String,
	outfit_id: String,
	skin_tone_idx: int = 0,
	include_cup_holder: bool = false,
	has_mustache: bool = false
) -> Dictionary:
	var outfit := get_outfit_data(gender, outfit_id)
	var is_female := gender == "female"
	var skin_col := SKIN_TONES[posmod(skin_tone_idx, SKIN_TONES.size())]

	var skin_mat := _mat(skin_col, 0.66)
	var hair_mat := _mat(Color(0.07, 0.06, 0.07), 0.80)
	var eye_white := _mat(Color(0.97, 0.97, 0.96), 0.25)
	var eye_pupil := _mat(Color(0.06, 0.05, 0.06), 0.15)
	var lip_mat := _mat(Color(0.64, 0.26, 0.28) if is_female else Color(0.56, 0.34, 0.28), 0.52)
	var top_mat := _mat(outfit["top"], 0.72)
	var bottom_mat := _mat(outfit["bottom"], 0.78)
	var accent_mat := _mat(outfit["accent"], 0.48)
	var sandal_mat := _mat(Color(0.24, 0.15, 0.09), 0.82)
	var gold_mat := _mat(Color(0.94, 0.77, 0.26), 0.28, 0.78)

	var visual_root := Node3D.new()
	visual_root.name = "VisualRoot"
	parent.add_child(visual_root)

	# Upper body pivot (hips at y = 0.86)
	var body_pivot := Node3D.new()
	body_pivot.name = "BodyPivot"
	body_pivot.position = Vector3(0.0, 0.86, 0.0)
	visual_root.add_child(body_pivot)

	var style: String = outfit.get("style", "panjabi")

	# Smooth organic torso (elliptical CapsuleMesh instead of blocky box!)
	var chest_r := 0.142 if is_female else 0.168
	var chest := _add_capsule(body_pivot, chest_r, 0.52, Vector3(0.0, 0.27, 0.0), top_mat)
	chest.scale = Vector3(1.16 if not is_female else 1.06, 1.0, 0.74)

	# Smooth rounded hips / pelvis blend
	var hips := _add_sphere(body_pivot, 0.155 if is_female else 0.150, Vector3(0.0, 0.02, 0.0), bottom_mat, 16, 10)
	hips.scale = Vector3(1.15 if is_female else 1.10, 0.72, 0.80)

	# Smooth organic ethnic garment layers
	if is_female:
		if style == "sharee":
			# Graceful flared sharee pleats skirt
			_add_cyl(body_pivot, 0.162, 0.255, 0.48, Vector3(0.0, -0.18, 0.0), bottom_mat, Vector3.ZERO, 18)
			_add_cyl(body_pivot, 0.244, 0.262, 0.058, Vector3(0.0, -0.40, 0.0), accent_mat, Vector3.ZERO, 18)
			# Smooth curved diagonal aanchal (pallu) draped over torso & left shoulder
			var pallu := _add_capsule(body_pivot, 0.068, 0.56, Vector3(-0.04, 0.29, 0.095), bottom_mat, Vector3(0.0, 0.0, 26.0))
			pallu.scale = Vector3(1.0, 1.0, 0.45)
			var pallu_trim := _add_capsule(body_pivot, 0.024, 0.52, Vector3(-0.08, 0.31, 0.115), accent_mat, Vector3(0.0, 0.0, 26.0))
			pallu_trim.scale = Vector3(1.0, 1.0, 0.45)
			var back_pallu := _add_capsule(body_pivot, 0.072, 0.50, Vector3(-0.12, 0.24, -0.11), bottom_mat, Vector3(8.0, 0.0, -8.0))
			back_pallu.scale = Vector3(1.0, 1.0, 0.42)
		else:
			# Long sculpted Kameez / Kurti flared hem + embroidered yoke + smooth Orna
			_add_cyl(body_pivot, 0.162, 0.235, 0.36, Vector3(0.0, -0.10, 0.0), top_mat, Vector3.ZERO, 18)
			_add_cyl(body_pivot, 0.228, 0.242, 0.042, Vector3(0.0, -0.26, 0.0), accent_mat, Vector3.ZERO, 18)
			var yoke := _add_capsule(body_pivot, 0.068, 0.22, Vector3(0.0, 0.39, 0.096), accent_mat)
			yoke.scale = Vector3(1.0, 1.0, 0.35)
			# Soft rounded Orna / Dupatta collar & twin shoulder drapes
			var orna_front := _add_capsule(body_pivot, 0.042, 0.36, Vector3(0.0, 0.42, 0.112), accent_mat, Vector3(0.0, 0.0, 90.0))
			orna_front.scale = Vector3(1.0, 1.0, 0.55)
			for sx in [-0.155, 0.155]:
				var drape := _add_capsule(body_pivot, 0.042, 0.48, Vector3(sx, 0.24, -0.105), accent_mat, Vector3(8.0, 0.0, 0.0))
				drape.scale = Vector3(1.0, 1.0, 0.45)
	else:
		if style == "panjabi":
			# Smooth long Panjabi / Kurta skirt + embroidered front placket + mandarin collar
			_add_cyl(body_pivot, 0.185, 0.215, 0.32, Vector3(0.0, -0.07, 0.0), top_mat, Vector3.ZERO, 18)
			var placket := _add_capsule(body_pivot, 0.036, 0.24, Vector3(0.0, 0.39, 0.118), accent_mat)
			placket.scale = Vector3(1.0, 1.0, 0.35)
			_add_cyl(body_pivot, 0.088, 0.096, 0.055, Vector3(0.0, 0.53, 0.0), accent_mat, Vector3.ZERO, 16)
			if outfit.get("has_vest", false):
				var vest := _add_capsule(body_pivot, chest_r + 0.014, 0.44, Vector3(0.0, 0.27, 0.0), accent_mat)
				vest.scale = Vector3(1.18, 1.0, 0.78)
				var vest_split := _add_capsule(body_pivot, 0.024, 0.38, Vector3(0.0, 0.27, 0.132), top_mat)
				vest_split.scale = Vector3(1.0, 1.0, 0.32)
			if outfit.get("has_shawl", false):
				var shawl_ring := _add_cyl(body_pivot, 0.215, 0.235, 0.16, Vector3(0.0, 0.44, 0.0), accent_mat, Vector3.ZERO, 18)
				shawl_ring.scale = Vector3(1.08, 1.0, 0.78)
				var shawl_tail := _add_capsule(body_pivot, 0.075, 0.48, Vector3(-0.13, 0.23, 0.125), accent_mat, Vector3(0.0, 0.0, 10.0))
				shawl_tail.scale = Vector3(1.0, 1.0, 0.42)
		elif style == "lungi":
			# Smooth draped traditional checkered Lungi + optional shoulder Gamcha
			_add_cyl(body_pivot, 0.175, 0.215, 0.48, Vector3(0.0, -0.20, 0.0), bottom_mat, Vector3.ZERO, 18)
			_add_cyl(body_pivot, 0.194, 0.204, 0.065, Vector3(0.0, -0.22, 0.0), accent_mat, Vector3.ZERO, 18)
			_add_cyl(body_pivot, 0.208, 0.218, 0.048, Vector3(0.0, -0.40, 0.0), accent_mat, Vector3.ZERO, 18)
			if outfit.get("has_gamcha", false):
				var gamcha := _add_capsule(body_pivot, 0.056, 0.44, Vector3(-0.155, 0.34, 0.02), accent_mat, Vector3(0.0, 0.0, 6.0))
				gamcha.scale = Vector3(0.9, 1.0, 1.35)

	# Smooth sculpted Neck
	_add_cyl(body_pivot, 0.054, 0.062, 0.11, Vector3(0.0, 0.56, 0.0), skin_mat, Vector3.ZERO, 14)

	# Sculpted Human Head + Facial Features + Smooth Hair
	var head_pivot := Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 0.60, 0.0)
	body_pivot.add_child(head_pivot)

	var head_r := 0.138 if is_female else 0.146
	var head_mesh := _add_sphere(head_pivot, head_r, Vector3(0.0, 0.135, 0.0), skin_mat, 18, 12)
	head_mesh.scale = Vector3(0.94, 1.06, 0.98)

	# Soft ears on sides of head
	for ex in [-head_r * 0.92, head_r * 0.92]:
		var ear := _add_sphere(head_pivot, 0.026, Vector3(ex, 0.13, -0.005), skin_mat, 10, 6)
		ear.scale = Vector3(0.48, 1.15, 0.85)
		if is_female:
			_add_sphere(head_pivot, 0.013, Vector3(ex, 0.098, 0.002), gold_mat, 8, 5) # Gold jhumka earrings

	# Expressive Eyes + Brows + Nose + Warm Smile
	var face_z := head_r * 0.90
	for ex in [-0.044, 0.044]:
		_add_sphere(head_pivot, 0.018, Vector3(ex, 0.152, face_z), eye_white, 10, 6)
		_add_sphere(head_pivot, 0.011, Vector3(ex, 0.152, face_z + 0.011), eye_pupil, 8, 5)
		var brow := _add_capsule(head_pivot, 0.007, 0.036, Vector3(ex, 0.180, face_z + 0.004), hair_mat, Vector3(0.0, 0.0, 90.0))
		brow.scale = Vector3(1.0, 1.0, 0.5)

	# Gentle sculpted nose & friendly smile
	var nose := _add_sphere(head_pivot, 0.016, Vector3(0.0, 0.126, face_z + 0.015), skin_mat, 10, 6)
	nose.scale = Vector3(0.75, 1.15, 0.95)
	var smile := _add_capsule(head_pivot, 0.008, 0.046, Vector3(0.0, 0.088, face_z + 0.006), lip_mat, Vector3(0.0, 0.0, 90.0))
	smile.scale = Vector3(1.0, 1.0, 0.55)

	if has_mustache and not is_female:
		var stache := _add_capsule(head_pivot, 0.011, 0.056, Vector3(0.0, 0.104, face_z + 0.012), hair_mat, Vector3(0.0, 0.0, 90.0))
		stache.scale = Vector3(1.0, 1.0, 0.6)

	# Smooth Layered Hair (Male styled / Female khopa with gajra or beni braid + forehead tip)
	if is_female:
		var crown := _add_sphere(head_pivot, head_r + 0.010, Vector3(0.0, 0.168, -0.022), hair_mat, 18, 10)
		crown.scale = Vector3(1.02, 0.94, 1.06)
		# Soft side hair framing face
		for sx in [-0.105, 0.105]:
			var lock := _add_capsule(head_pivot, 0.036, 0.16, Vector3(sx, 0.10, -0.02), hair_mat)
			lock.scale = Vector3(0.65, 1.0, 0.95)
		# Traditional forehead tip (bindi)
		_add_sphere(head_pivot, 0.011, Vector3(0.0, 0.180, face_z + 0.009), accent_mat, 8, 5)

		var hair_style: String = outfit.get("hair_style", "khopa")
		if hair_style == "khopa":
			_add_sphere(head_pivot, 0.074, Vector3(0.0, 0.105, -0.148), hair_mat, 14, 8)
			# Jasmine gajra flower garland around the khopa bun
			var gajra_mat := _mat(Color(0.99, 0.98, 0.92), 0.65)
			for gi in range(8):
				var ga := TAU * float(gi) / 8.0
				_add_sphere(head_pivot, 0.016, Vector3(cos(ga) * 0.068, 0.105 + sin(ga) * 0.068, -0.122), gajra_mat, 6, 4)
		else:
			_add_capsule(head_pivot, 0.036, 0.40, Vector3(0.0, -0.07, -0.132), hair_mat, Vector3(12.0, 0.0, 0.0))
			_add_sphere(head_pivot, 0.024, Vector3(0.0, -0.26, -0.172), accent_mat, 8, 5)
	else:
		var hair := _add_sphere(head_pivot, head_r + 0.008, Vector3(0.0, 0.175, -0.016), hair_mat, 18, 10)
		hair.scale = Vector3(0.98, 0.84, 1.03)
		var front_wave := _add_capsule(head_pivot, 0.036, 0.13, Vector3(0.015, 0.245, 0.055), hair_mat, Vector3(0.0, 0.0, 84.0))
		front_wave.scale = Vector3(0.75, 1.0, 0.85)

	# Smooth Rounded Shoulders, Articulated Arms & Hands
	var arm_x := 0.205 if is_female else 0.240
	var sleeve_len := 0.20 if (is_female and style == "sharee") else 0.28

	var left_arm := _build_smooth_arm(body_pivot, Vector3(-arm_x, 0.46, 0.0), sleeve_len, top_mat, skin_mat, gold_mat, is_female)
	var right_arm := _build_smooth_arm(body_pivot, Vector3(arm_x, 0.46, 0.0), sleeve_len, top_mat, skin_mat, gold_mat, is_female)

	# Optional held clay tea cup on right hand
	var held_cup: Node3D = null
	var held_tea_mat: StandardMaterial3D = null
	if include_cup_holder:
		held_cup = Node3D.new()
		held_cup.name = "HeldChaCup"
		held_cup.position = Vector3(0.0, -0.50, 0.068)
		held_cup.visible = false
		right_arm.add_child(held_cup)
		_add_cyl(held_cup, 0.038, 0.026, 0.072, Vector3.ZERO, _mat(Color(0.72, 0.36, 0.22), 0.82), Vector3.ZERO, 16)
		held_tea_mat = _mat(Color(0.68, 0.43, 0.23), 0.22)
		_add_cyl(held_cup, 0.032, 0.030, 0.012, Vector3(0.0, 0.026, 0.0), held_tea_mat, Vector3.ZERO, 14)

	# Smooth Articulated Legs (Capsule thighs/shins + rounded sandals)
	var leg_x := 0.092 if is_female else 0.108
	var lower_leg_mat := skin_mat if style == "lungi" else bottom_mat

	var left_leg := _build_smooth_leg(visual_root, Vector3(-leg_x, 0.86, 0.0), bottom_mat, lower_leg_mat, sandal_mat)
	var right_leg := _build_smooth_leg(visual_root, Vector3(leg_x, 0.86, 0.0), bottom_mat, lower_leg_mat, sandal_mat)

	return {
		"visual_root": visual_root,
		"body_pivot": body_pivot,
		"head_pivot": head_pivot,
		"left_arm": left_arm,
		"right_arm": right_arm,
		"left_thigh": left_leg["thigh"],
		"right_thigh": right_leg["thigh"],
		"left_shin": left_leg["shin"],
		"right_shin": right_leg["shin"],
		"held_cup": held_cup,
		"held_tea_mat": held_tea_mat,
	}


static func _build_smooth_arm(
	parent: Node3D,
	pivot_pos: Vector3,
	sleeve_len: float,
	top_mat: Material,
	skin_mat: Material,
	gold_mat: Material,
	add_bangles: bool
) -> Node3D:
	var arm := Node3D.new()
	arm.position = pivot_pos
	parent.add_child(arm)

	# Rounded shoulder joint cap (eliminates blocky arm gaps!)
	_add_sphere(arm, 0.058, Vector3.ZERO, top_mat, 12, 8)
	# Smooth upper sleeve + forearm capsules
	_add_capsule(arm, 0.048, sleeve_len + 0.04, Vector3(0.0, -sleeve_len * 0.5, 0.0), top_mat)
	var fore_len := 0.46 - sleeve_len
	_add_capsule(arm, 0.038, fore_len + 0.05, Vector3(0.0, -sleeve_len - fore_len * 0.5, 0.0), skin_mat)
	# Rounded palm/hand
	var hand := _add_sphere(arm, 0.042, Vector3(0.0, -0.49, 0.01), skin_mat, 12, 8)
	hand.scale = Vector3(0.82, 1.15, 0.92)
	if add_bangles:
		_add_cyl(arm, 0.042, 0.042, 0.038, Vector3(0.0, -0.43, 0.0), gold_mat, Vector3.ZERO, 14)
	return arm


static func _build_smooth_leg(
	parent: Node3D,
	pivot_pos: Vector3,
	thigh_mat: Material,
	shin_mat: Material,
	sandal_mat: Material
) -> Dictionary:
	var thigh := Node3D.new()
	thigh.position = pivot_pos
	parent.add_child(thigh)
	_add_capsule(thigh, 0.068, 0.44, Vector3(0.0, -0.21, 0.0), thigh_mat)

	var shin := Node3D.new()
	shin.position = Vector3(0.0, -0.42, 0.0)
	thigh.add_child(shin)
	_add_capsule(shin, 0.052, 0.42, Vector3(0.0, -0.20, 0.0), shin_mat)
	# Smooth rounded shoe/sandal
	var foot := _add_capsule(shin, 0.046, 0.21, Vector3(0.0, -0.405, 0.045), sandal_mat, Vector3(90.0, 0.0, 0.0))
	foot.scale = Vector3(1.05, 1.0, 0.62)
	return { "thigh": thigh, "shin": shin }


static func _mat(color: Color, roughness: float = 0.78, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m


static func _add_capsule(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = maxf(height, radius * 2.02)
	m.radial_segments = 14
	m.rings = 6
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _add_cyl(parent: Node3D, top_r: float, bottom_r: float, h: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, segs: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bottom_r
	m.height = h
	m.radial_segments = segs
	m.rings = 1
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _add_sphere(parent: Node3D, radius: float, pos: Vector3, mat: Material, segs: int = 14, rings: int = 8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = segs
	m.rings = rings
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi
