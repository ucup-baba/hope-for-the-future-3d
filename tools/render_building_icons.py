#!/usr/bin/env python3
"""Headless Blender script rendering 128x128 transparent isometric thumbnails for all 11 buildings."""

import math
from pathlib import Path
import bpy
from mathutils import Vector

ROOT_DIR = Path(__file__).resolve().parent.parent
MODELS_DIR = ROOT_DIR / "assets" / "models"
ICONS_DIR = ROOT_DIR / "assets" / "icons" / "buildings"
ICONS_DIR.mkdir(parents=True, exist_ok=True)

ICON_MAP = {
    "town_hall": "town_hall.glb",
    "house": "house.glb",
    "lumber_camp": "lumber_camp.glb",
    "stone_quarry": "stone_quarry.glb",
    "windmill": "windmill.glb",
    "wheat_field": "wheat_plot.glb",
    "fishing_pier": "fishing_pier.glb",
    "barracks": "barracks.glb",
    "archery": "archery_range.glb",
    "watchtower": "watchtower.glb",
    "wooden_wall": "wood_wall.glb",
    "blacksmith": "blacksmith.glb",
}


def compute_scene_bbox() -> tuple[Vector, Vector]:
    mins = Vector((1e9, 1e9, 1e9))
    maxs = Vector((-1e9, -1e9, -1e9))
    found = False
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        found = True
        for corner in obj.bound_box:
            wc = obj.matrix_world @ Vector(corner)
            mins.x = min(mins.x, wc.x)
            mins.y = min(mins.y, wc.y)
            mins.z = min(mins.z, wc.z)
            maxs.x = max(maxs.x, wc.x)
            maxs.y = max(maxs.y, wc.y)
            maxs.z = max(maxs.z, wc.z)
    if not found:
        return Vector((-1, -1, 0)), Vector((1, 1, 2))
    return mins, maxs


def render_icon(bid: str, glb_name: str) -> None:
    glb_path = MODELS_DIR / glb_name
    out_path = ICONS_DIR / f"icon_{bid}.png"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(glb_path))

    mins, maxs = compute_scene_bbox()
    center = (mins + maxs) * 0.5
    ext = maxs - mins

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16
    scene.cycles.use_denoising = False
    scene.render.resolution_x = 128
    scene.render.resolution_y = 128
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"

    # Neutral bright ambient world so shadows stay crisp & legible in small thumbnails
    world = bpy.data.worlds.new("StudioWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.55, 0.58, 0.62, 1.0)
        bg.inputs["Strength"].default_value = 0.72

    # Key light matching game's +X/+Y/+Z isometric sunlit angle + soft cool fill
    key_data = bpy.data.lights.new("KeySun", type="SUN")
    key_data.energy = 3.6
    key_data.color = (1.0, 0.95, 0.86)
    key_obj = bpy.data.objects.new("KeySun", key_data)
    scene.collection.objects.link(key_obj)
    key_obj.rotation_euler = (math.radians(48.0), math.radians(16.0), math.radians(-38.0))

    fill_data = bpy.data.lights.new("FillSun", type="SUN")
    fill_data.energy = 1.4
    fill_data.color = (0.72, 0.84, 1.0)
    fill_obj = bpy.data.objects.new("FillSun", fill_data)
    scene.collection.objects.link(fill_obj)
    fill_obj.rotation_euler = (math.radians(55.0), 0.0, math.radians(135.0))

    # Isometric orthographic camera facing the model's front-right (+X, -Y Blender == +X, +Z Godot)
    cam_data = bpy.data.cameras.new("IsoIconCam")
    cam_data.type = "ORTHO"
    cam_obj = bpy.data.objects.new("IsoIconCam", cam_data)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    view_dir = Vector((0.72, -0.78, 0.64)).normalized()
    cam_obj.location = center + view_dir * 12.0
    direction = (center - cam_obj.location).normalized()
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()

    # Compute exact projected screen extents so model fills ~82% cleanly without clipping
    depsgraph = bpy.context.evaluated_depsgraph_get()
    cam_inv = cam_obj.matrix_world.inverted()
    proj_x = []
    proj_y = []
    for obj in scene.objects:
        if obj.type != "MESH":
            continue
        for corner in obj.bound_box:
            wc = obj.matrix_world @ Vector(corner)
            lc = cam_inv @ wc
            proj_x.append(lc.x)
            proj_y.append(lc.y)
    if proj_x and proj_y:
        span_x = max(proj_x) - min(proj_x)
        span_y = max(proj_y) - min(proj_y)
        mid_x = (max(proj_x) + min(proj_x)) * 0.5
        mid_y = (max(proj_y) + min(proj_y)) * 0.5
        right = cam_obj.matrix_world.to_3x3() @ Vector((1, 0, 0))
        up = cam_obj.matrix_world.to_3x3() @ Vector((0, 1, 0))
        cam_obj.location = center + right * mid_x + up * mid_y + view_dir * 12.0
        cam_data.ortho_scale = max(span_x, span_y) * 1.18
    else:
        cam_data.ortho_scale = max(ext.x, ext.y, ext.z) * 1.45

    scene.render.filepath = str(out_path)
    bpy.ops.render.render(write_still=True)
    print(f"[ICON] Rendered {out_path.name} (ortho_scale={cam_data.ortho_scale:.2f})")


def main() -> None:
    for bid, glb_name in ICON_MAP.items():
        render_icon(bid, glb_name)


if __name__ == "__main__":
    main()
