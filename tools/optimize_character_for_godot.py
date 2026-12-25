"""
optimize_character_for_godot.py
Blender 4.x+ Technical Artist Pipeline for Godot 4 (Compatibility / WebGL 2.0 / Android).

Prepares the currently selected character mesh (and optional parent Armature) for Godot 4:
  1. Applies Location, Rotation, and Scale transforms and places the origin cleanly
     at the bottom-center between the character's feet on the Z=0 ground plane (Y=0 in Godot).
  2. Adds and applies a Collapse Decimate modifier if triangle count exceeds 7,500 tris,
     preserving UV seams and sharp boundaries.
  3. Adjusts every Principled BSDF material (looked up by node type, never localized name)
     so Roughness >= 0.78 and Specular IOR Level = 0.25 for natural skin & cotton under point lights.
  4. Downscales any packed or loaded textures larger than 1024x1024 down to max 1024x1024
     and re-packs them to keep the final .glb under 2 MB.
  5. Exports directly as glTF 2.0 (.glb) with Draco mesh compression and Y-up enabled for Godot 4.

Usage inside Blender:
  - Select your imported character mesh (or Armature + mesh) in Object Mode.
  - Run this script in Blender's Scripting workspace, or import and call:
        optimize_and_export_selected("/absolute/path/to/character.glb")
"""

import os
import bpy
from mathutils import Vector

MAX_TRIS = 7500
MIN_ROUGHNESS = 0.78
TARGET_SPECULAR_IOR = 0.25
MAX_TEXTURE_SIZE = 1024
DEFAULT_EXPORT_DIR = "/Users/safayetjamil/tongturf/models"


def _ensure_object_mode() -> None:
    if bpy.context.active_object and bpy.context.active_object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")


def _get_evaluated_tri_count(obj: bpy.types.Object) -> int:
    depsgraph = bpy.context.evaluated_depsgraph_get()
    eval_obj = obj.evaluated_get(depsgraph)
    eval_mesh = eval_obj.to_mesh()
    eval_mesh.calc_loop_triangles()
    tri_count = len(eval_mesh.loop_triangles)
    eval_obj.to_mesh_clear()
    return tri_count


def _apply_transforms_and_ground_origin(mesh_objs: list[bpy.types.Object], armature_obj: bpy.types.Object | None) -> None:
    """Applies Location/Rotation/Scale and shifts origin to bottom-center between the feet (Z = 0)."""
    bpy.ops.object.select_all(action="DESELECT")

    targets = list(mesh_objs)
    if armature_obj is not None:
        targets.insert(0, armature_obj)

    for obj in targets:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = targets[0]

    # Step 1a: Apply all transforms cleanly (evaluate in REST pose if rigged so NLA strips don't skew bounds)
    prev_pose_pos = None
    if armature_obj is not None:
        prev_pose_pos = armature_obj.data.pose_position
        armature_obj.data.pose_position = "REST"
        bpy.context.view_layer.update()

    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Step 1b: Compute combined world-space bounding box of all character meshes
    min_x = min_y = min_z = float("inf")
    max_x = max_y = float("-inf")
    for obj in mesh_objs:
        for corner in obj.bound_box:
            wc = obj.matrix_world @ Vector(corner)
            min_x = min(min_x, wc.x)
            max_x = max(max_x, wc.x)
            min_y = min(min_y, wc.y)
            max_y = max(max_y, wc.y)
            min_z = min(min_z, wc.z)

    feet_center = Vector(((min_x + max_x) * 0.5, (min_y + max_y) * 0.5, min_z))

    # Step 1c: Shift geometry/rig so feet center sits at world (0, 0, 0), then set origin to (0, 0, 0)
    if armature_obj is not None:
        armature_obj.location -= feet_center
        bpy.ops.object.select_all(action="DESELECT")
        armature_obj.select_set(True)
        for obj in mesh_objs:
            if obj.parent != armature_obj:
                obj.location -= feet_center
            obj.select_set(True)
        bpy.context.view_layer.objects.active = armature_obj
        bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    else:
        for obj in mesh_objs:
            obj.location -= feet_center
        bpy.ops.object.select_all(action="DESELECT")
        for obj in mesh_objs:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = mesh_objs[0]
        bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)

    saved_cursor = bpy.context.scene.cursor.location.copy()
    bpy.context.scene.cursor.location = Vector((0.0, 0.0, 0.0))
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.context.scene.cursor.location = saved_cursor
    if armature_obj is not None and prev_pose_pos is not None:
        armature_obj.data.pose_position = prev_pose_pos
        bpy.context.view_layer.update()
    print(f"[GodotOpt] Grounded origin at bottom-center between feet (shifted by {-feet_center}).")


def _decimate_if_needed(mesh_objs: list[bpy.types.Object], max_tris: int = MAX_TRIS) -> None:
    """Adds and applies a Decimate modifier preserving UV seams if total tris exceed max_tris."""
    total_tris = sum(_get_evaluated_tri_count(o) for o in mesh_objs)
    print(f"[GodotOpt] Initial triangle count: {total_tris}")
    if total_tris <= max_tris:
        print(f"[GodotOpt] Under {max_tris} tris budget — skipping decimation.")
        return

    ratio = max(0.05, min(0.99, float(max_tris) / float(total_tris)))
    for obj in mesh_objs:
        # Mark UV island boundaries as seams before Collapse decimation so UVs stay crisp
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        if obj.data.uv_layers:
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.select_all(action="SELECT")
            try:
                bpy.ops.uv.seams_from_islands()
            except RuntimeError:
                pass
            bpy.ops.object.mode_set(mode="OBJECT")

        mod = obj.modifiers.new(name="Godot_Decimate", type="DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = ratio
        mod.use_collapse_triangulate = False

        # Place Decimate above any Armature modifier so skin weights & deformation remain intact
        arm_idx = next((i for i, m in enumerate(obj.modifiers) if m.type == "ARMATURE"), -1)
        if arm_idx != -1:
            bpy.ops.object.modifier_move_to_index(modifier=mod.name, index=arm_idx)

        bpy.ops.object.modifier_apply(modifier=mod.name)

    final_tris = sum(_get_evaluated_tri_count(o) for o in mesh_objs)
    print(f"[GodotOpt] Decimated with ratio {ratio:.3f} -> final triangle count: {final_tris}")


def _optimize_materials_for_godot(mesh_objs: list[bpy.types.Object]) -> set[bpy.types.Image]:
    """Sets Principled BSDF Roughness >= 0.78 and Specular IOR Level = 0.25; collects used images."""
    used_images: set[bpy.types.Image] = set()
    visited_mats: set[bpy.types.Material] = set()

    for obj in mesh_objs:
        for slot in obj.material_slots:
            mat = slot.material
            if mat is None or mat in visited_mats or not mat.use_nodes or not mat.node_tree:
                continue
            visited_mats.add(mat)

            nt = mat.node_tree
            nodes = nt.nodes
            links = nt.links

            # Collect all texture images used in this material
            for node in nodes:
                if node.type == "TEX_IMAGE" and node.image is not None:
                    used_images.add(node.image)

            # Look up Principled BSDF strictly by node type (never localized name)
            bsdf = next((n for n in nodes if n.type == "BSDF_PRINCIPLED"), None)
            if bsdf is None:
                continue

            # 1. Roughness >= 0.78 (handles both unlinked float and linked Roughness texture!)
            rough_in = bsdf.inputs.get("Roughness")
            if rough_in is not None:
                if rough_in.is_linked:
                    src_socket = rough_in.links[0].from_socket
                    if src_socket.node.type != "MATH" or src_socket.node.operation != "MAXIMUM":
                        clamp_node = nodes.new(type="ShaderNodeMath")
                        clamp_node.operation = "MAXIMUM"
                        clamp_node.inputs[1].default_value = MIN_ROUGHNESS
                        clamp_node.location = (bsdf.location.x - 220, bsdf.location.y - 120)
                        links.remove(rough_in.links[0])
                        links.new(src_socket, clamp_node.inputs[0])
                        links.new(clamp_node.outputs[0], rough_in)
                    else:
                        src_socket.node.inputs[1].default_value = max(
                            src_socket.node.inputs[1].default_value, MIN_ROUGHNESS
                        )
                else:
                    rough_in.default_value = max(float(rough_in.default_value), MIN_ROUGHNESS)

            # 2. Specular IOR Level = 0.25 (Blender 4.x+ name, with Blender 3.x fallback)
            spec_in = bsdf.inputs.get("Specular IOR Level") or bsdf.inputs.get("Specular")
            if spec_in is not None:
                if spec_in.is_linked:
                    for lk in list(spec_in.links):
                        links.remove(lk)
                spec_in.default_value = TARGET_SPECULAR_IOR

    print(f"[GodotOpt] Optimized {len(visited_mats)} material(s): Roughness >= {MIN_ROUGHNESS}, Specular IOR = {TARGET_SPECULAR_IOR}.")
    return used_images


def _resize_large_textures(images: set[bpy.types.Image], max_dim: int = MAX_TEXTURE_SIZE) -> None:
    """Resizes any packed or loaded texture larger than 1024x1024 down to <= 1024x1024."""
    resized_count = 0
    for img in images:
        w, h = img.size[0], img.size[1]
        if w <= max_dim and h <= max_dim:
            continue
        if w == 0 or h == 0:
            continue

        scale = float(max_dim) / float(max(w, h))
        new_w = max(2, int(round(w * scale)))
        new_h = max(2, int(round(h * scale)))

        was_packed = img.packed_file is not None
        img.scale(new_w, new_h)
        if was_packed:
            img.pack()
        resized_count += 1
        print(f"[GodotOpt] Resized texture '{img.name}': {w}x{h} -> {new_w}x{new_h}")

    if resized_count == 0:
        print(f"[GodotOpt] All {len(images)} texture(s) already <= {max_dim}x{max_dim}.")


def optimize_and_export_selected(
    output_path: str | None = None,
    use_draco: bool = True,
    max_tris: int = MAX_TRIS,
) -> str:
    """Runs the full Godot 4 optimization & glTF 2.0 (.glb) export on the selected character."""
    _ensure_object_mode()

    selected = list(bpy.context.selected_objects)
    if not selected and bpy.context.active_object:
        selected = [bpy.context.active_object]

    if not selected:
        raise RuntimeError("No character object selected! Select a mesh or Armature in Object Mode.")

    armature_obj = next((o for o in selected if o.type == "ARMATURE"), None)
    mesh_objs = [o for o in selected if o.type == "MESH"]

    # If only an Armature was selected, include its child skinned meshes automatically
    if armature_obj is not None and not mesh_objs:
        mesh_objs = [c for c in armature_obj.children_recursive if c.type == "MESH"]
    # If only a Mesh was selected and it has a parent Armature, include the Armature automatically
    elif armature_obj is None and mesh_objs:
        for m in mesh_objs:
            if m.parent and m.parent.type == "ARMATURE":
                armature_obj = m.parent
                break

    if not mesh_objs:
        raise RuntimeError("Selection contains no MESH objects to optimize.")

    # 1. Transforms + Grounded Bottom-Center Origin
    _apply_transforms_and_ground_origin(mesh_objs, armature_obj)

    # 2. Triangle Budget Decimation (<= 7,500 tris, UV-preserving)
    _decimate_if_needed(mesh_objs, max_tris=max_tris)

    # 3. Non-Plastic Matte Skin & Cotton Materials
    used_images = _optimize_materials_for_godot(mesh_objs)

    # 4. Texture Downscaling (<= 1024x1024 for < 2 MB GLB)
    _resize_large_textures(used_images, max_dim=MAX_TEXTURE_SIZE)

    # Validate geometry cleanly before glTF export
    for m in mesh_objs:
        m.data.validate(verbose=False)

    # 5. glTF 2.0 (.glb) Export with Draco Compression & Y-Up for Godot 4
    # Note: Stock Godot 4 without a Draco GLTFDocumentExtension plugin requires use_draco=False;
    # keep use_draco=True when targeting Web/Draco-enabled pipelines.
    if output_path is None:
        os.makedirs(DEFAULT_EXPORT_DIR, exist_ok=True)
        base_name = (armature_obj or mesh_objs[0]).name.replace(" ", "_").lower()
        output_path = os.path.join(DEFAULT_EXPORT_DIR, f"{base_name}.glb")
    else:
        os.makedirs(os.path.dirname(os.path.abspath(output_path)), exist_ok=True)

    bpy.ops.object.select_all(action="DESELECT")
    if armature_obj is not None:
        armature_obj.select_set(True)
    for m in mesh_objs:
        m.select_set(True)
    bpy.context.view_layer.objects.active = armature_obj or mesh_objs[0]

    export_kwargs = {
        "filepath": output_path,
        "export_format": "GLB",
        "use_selection": True,
        "export_yup": True,
        "export_apply": True,
        "export_texcoords": True,
        "export_normals": True,
        "export_materials": "EXPORT",
        "export_image_format": "AUTO",
        "export_skins": True,
        "export_animations": True,
        "export_draco_mesh_compression_enable": use_draco,
    }
    if use_draco:
        export_kwargs["export_draco_mesh_compression_level"] = 6
        export_kwargs["export_draco_position_quantization"] = 14
        export_kwargs["export_draco_normal_quantization"] = 10
        export_kwargs["export_draco_texcoord_quantization"] = 12

    bpy.ops.export_scene.gltf(**export_kwargs)

    size_kb = os.path.getsize(output_path) / 1024.0
    print(f"[GodotOpt] Exported '{output_path}' ({size_kb:.1f} KB, Draco={use_draco}, Y-up=True).")
    return output_path


if __name__ == "__main__":
    optimize_and_export_selected()
