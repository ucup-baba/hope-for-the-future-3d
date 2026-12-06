#!/usr/bin/env python3
"""Headless Blender 5.3 generator for Runehold-style low-poly pixel-textured 3D diorama models."""

import math
import random
from pathlib import Path
import bpy
import bmesh
from mathutils import Euler, Vector

ROOT_DIR = Path(__file__).resolve().parent.parent
TEX_DIR = ROOT_DIR / "assets" / "textures"
OUT_DIR = ROOT_DIR / "assets" / "models"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def get_principled(mat: bpy.types.Material) -> bpy.types.Node:
    for node in mat.node_tree.nodes:
        if node.type == "BSDF_PRINCIPLED":
            return node
    raise RuntimeError(f"No BSDF_PRINCIPLED in material {mat.name}")


def set_socket(node: bpy.types.Node, names: list[str], value) -> None:
    for n in names:
        if n in node.inputs:
            node.inputs[n].default_value = value
            return


def make_pixel_material(
    name: str,
    tex_name: str | None = None,
    color: tuple[float, float, float, float] = (0.5, 0.5, 0.5, 1.0),
    roughness: float = 0.88,
    metallic: float = 0.0,
    emission_color: tuple[float, float, float, float] | None = None,
    emission_strength: float = 0.0,
    alpha_clip: bool = False,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    bsdf = get_principled(mat)
    set_socket(bsdf, ["Roughness"], roughness)
    set_socket(bsdf, ["Metallic"], metallic)

    if tex_name:
        tex_path = TEX_DIR / tex_name
        img = bpy.data.images.load(str(tex_path), check_existing=True)
        img.colorspace_settings.name = "sRGB"
        tex_node = mat.node_tree.nodes.new("ShaderNodeTexImage")
        tex_node.image = img
        tex_node.interpolation = "Closest"
        mat.node_tree.links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
        if alpha_clip and "Alpha" in bsdf.inputs:
            mat.node_tree.links.new(tex_node.outputs["Alpha"], bsdf.inputs["Alpha"])
            if hasattr(mat, "blend_method"):
                mat.blend_method = "CLIP"
    else:
        set_socket(bsdf, ["Base Color"], color)

    if emission_color is not None and emission_strength > 0.0:
        set_socket(bsdf, ["Emission Color", "Emission"], emission_color)
        set_socket(bsdf, ["Emission Strength"], emission_strength)
    return mat


def apply_box_uv(mesh: bpy.types.Mesh, scale: float = 0.8) -> None:
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co * scale
            if az >= ax and az >= ay:
                u, v = co.x + 0.5, co.y + 0.5
            elif ax >= ay and ax >= az:
                u, v = co.y + 0.5, co.z + 0.5
            else:
                u, v = co.x + 0.5, co.z + 0.5
            loop[uv_layer].uv = (u, v)
    bm.to_mesh(mesh)
    bm.free()


def create_box(
    name: str,
    size: tuple[float, float, float],
    loc: tuple[float, float, float],
    mat: bpy.types.Material,
    parent: bpy.types.Object | None = None,
    rot_deg: tuple[float, float, float] = (0.0, 0.0, 0.0),
    uv_scale: float = 0.85,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= size[0]
        v.co.y *= size[1]
        v.co.z *= size[2]
    bm.to_mesh(mesh)
    bm.free()
    apply_box_uv(mesh, uv_scale)

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    if parent is not None:
        obj.parent = parent
    return obj


def create_cone(
    name: str,
    r1: float,
    r2: float,
    depth: float,
    segments: int,
    loc: tuple[float, float, float],
    mat: bpy.types.Material,
    parent: bpy.types.Object | None = None,
    rot_deg: tuple[float, float, float] = (0.0, 0.0, 0.0),
    uv_scale: float = 0.7,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=r1,
        radius2=r2,
        depth=depth,
    )
    bm.to_mesh(mesh)
    bm.free()
    apply_box_uv(mesh, uv_scale)

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    if parent is not None:
        obj.parent = parent
    return obj


def create_empty(
    name: str,
    loc: tuple[float, float, float] = (0.0, 0.0, 0.0),
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_size = 0.25
    bpy.context.collection.objects.link(obj)
    obj.location = Vector(loc)
    if parent is not None:
        obj.parent = parent
    return obj


def export_glb(root: bpy.types.Object, filename: str) -> None:
    bpy.context.view_layer.update()
    for obj in bpy.context.scene.objects:
        obj.select_set(False)
    items = [root]

    def walk(o: bpy.types.Object) -> None:
        for ch in o.children:
            items.append(ch)
            walk(ch)

    walk(root)
    for o in items:
        o.select_set(True)
    bpy.context.view_layer.objects.active = root

    out_path = OUT_DIR / filename
    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
    )
    tris = sum(
        sum(max(0, len(p.vertices) - 2) for p in o.data.polygons)
        for o in items
        if o.type == "MESH"
    )
    print(f"[EXPORT] {filename:22s} | objects={len(items):2d} | tris={tris:4d} | size={out_path.stat().st_size / 1024.0:5.1f} KB")


def build_stone_wall_ruin() -> None:
    reset_scene()
    rng = random.Random(11)
    m_stone = make_pixel_material("M_StoneRuinWall", tex_name="tex_stone_ruin.png", roughness=0.92)
    m_moss = make_pixel_material("M_StoneMoss", color=(0.32, 0.54, 0.20, 1.0), roughness=0.95)

    root = create_empty("StoneWallRuinRoot")
    # Crumbling stacked masonry blocks (2.2m wide)
    create_box("BasePlinth", (2.20, 0.78, 0.36), (0.0, 0.0, 0.18), m_stone, root)
    specs = [
        (-0.72, -0.04, 0.54, (0.76, 0.68, 0.42), (0, 0, 2)),
        (0.02, 0.03, 0.56, (0.74, 0.70, 0.44), (0, 0, -2)),
        (0.75, -0.02, 0.52, (0.72, 0.64, 0.38), (0, 0, 3)),
        (-0.56, 0.02, 0.94, (0.68, 0.62, 0.42), (1, 0, -3)),
        (0.18, -0.03, 0.98, (0.78, 0.64, 0.44), (-1, 0, 2)),
        (0.84, 0.04, 0.88, (0.50, 0.58, 0.34), (0, 2, -5)),
        (-0.14, 0.01, 1.34, (0.82, 0.56, 0.36), (0, 0, 1)),
        (-0.78, -0.02, 1.24, (0.44, 0.52, 0.24), (2, -3, 4)),
    ]
    for i, (px, py, pz, sz, rot) in enumerate(specs):
        create_box(f"Block_{i}", sz, (px, py, pz), m_stone, root, rot)

    # Mossy cap clusters
    for i in range(4):
        create_box(
            f"Moss_{i}",
            (rng.uniform(0.32, 0.52), rng.uniform(0.30, 0.45), 0.10),
            (-0.65 + i * 0.45, rng.uniform(-0.08, 0.08), 1.48 if i in (1, 2) else 1.08),
            m_moss,
            root,
            (0.0, 0.0, rng.uniform(-12, 12)),
        )
    export_glb(root, "stone_wall_ruin.glb")


def build_spike_barricade() -> None:
    reset_scene()
    m_wood = make_pixel_material("M_BarricadeWood", tex_name="tex_wood_palisade.png", roughness=0.90)
    m_bark = make_pixel_material("M_BarricadeBark", tex_name="tex_pine_bark.png", roughness=0.92)

    root = create_empty("SpikeBarricadeRoot")
    # Support X-frames
    for sx in (-0.82, 0.82):
        create_box(f"LegA_{sx}", (0.16, 0.16, 1.10), (sx, 0.08, 0.44), m_bark, root, (26.0, 0.0, 0.0))
        create_box(f"LegB_{sx}", (0.16, 0.16, 1.05), (sx, -0.06, 0.42), m_bark, root, (-26.0, 0.0, 0.0))

    # Main horizontal beam
    create_box("CrossLog", (2.35, 0.28, 0.28), (0.0, 0.0, 0.60), m_wood, root, (0.0, 0.0, 0.0))
    create_box("LowerLog", (2.25, 0.22, 0.22), (0.0, 0.18, 0.22), m_bark, root)

    # 6 angled forward spikes jutting toward -Y (front)
    for i in range(6):
        px = -0.95 + i * 0.38
        pitch = -48.0 if i % 2 == 0 else -34.0
        create_cone(f"Spike_{i}", 0.13, 0.02, 1.25, 5, (px, -0.14, 0.68), m_wood, root, (pitch, 0.0, 0.0))

    export_glb(root, "spike_barricade.glb")


def build_harvester_hut() -> None:
    reset_scene()
    m_wood = make_pixel_material("M_HutWood", tex_name="tex_wood_palisade.png", roughness=0.90)
    m_bark = make_pixel_material("M_HutBark", tex_name="tex_pine_bark.png", roughness=0.92)
    m_hay = make_pixel_material("M_HutHay", color=(0.76, 0.58, 0.24, 1.0), roughness=0.94)
    m_lantern = make_pixel_material(
        "M_HutLantern",
        color=(1.0, 0.65, 0.22, 1.0),
        emission_color=(1.0, 0.62, 0.18, 1.0),
        emission_strength=3.6,
    )

    root = create_empty("HarvesterHutRoot")
    # 4 corner timber posts
    for sx in (-1.05, 1.05):
        for sy in (-0.85, 0.85):
            create_box(f"Post_{sx}_{sy}", (0.18, 0.18, 1.68), (sx, sy, 0.84), m_bark, root)

    # Back & side timber rails
    create_box("BackWall", (2.15, 0.14, 0.85), (0.0, 0.86, 0.55), m_wood, root)
    create_box("SideWallL", (0.14, 1.72, 0.72), (-1.05, 0.0, 0.48), m_wood, root)
    create_box("BeamFront", (2.30, 0.18, 0.18), (0.0, -0.85, 1.62), m_bark, root)
    create_box("BeamBack", (2.30, 0.18, 0.18), (0.0, 0.85, 1.62), m_bark, root)

    # Sloped pitched roof with rustic weathered plank sections
    create_box("RoofL_Back", (1.28, 1.15, 0.12), (-0.54, 0.44, 1.98), m_wood, root, (0.0, -24.0, 0.0))
    create_box("RoofL_Front", (1.28, 0.96, 0.12), (-0.54, -0.58, 1.98), m_wood, root, (0.0, -24.0, 0.0))
    create_box("RoofR_Full", (1.28, 2.24, 0.12), (0.54, 0.0, 1.98), m_wood, root, (0.0, 24.0, 0.0))
    create_box("RidgeBeam", (0.20, 2.38, 0.20), (0.0, 0.0, 2.24), m_bark, root)

    # Crate, hay bundle & small front lantern
    create_box("Crate", (0.56, 0.52, 0.48), (0.52, 0.22, 0.24), m_wood, root, (0.0, 0.0, 14.0))
    create_box("HayBale", (0.64, 0.56, 0.46), (-0.48, 0.25, 0.23), m_hay, root, (0.0, 0.0, -10.0))
    create_box("Lantern", (0.18, 0.18, 0.24), (0.85, -0.92, 1.38), m_lantern, root)

    export_glb(root, "harvester_hut.glb")


def build_wheat_plot() -> None:
    reset_scene()
    m_soil = make_pixel_material("M_TilledSoil", tex_name="tex_tilled_soil.png", roughness=0.96)

    root = create_empty("WheatPlotRoot")
    # Frameless soft furrowed dark earth bed blending directly into grass
    create_box("SoilBed", (2.55, 2.55, 0.08), (0.0, 0.0, 0.04), m_soil, root)
    for i in range(4):
        ry = -0.84 + i * 0.56
        w_len = 2.38 if i in (1, 2) else 2.24
        create_box(f"Furrow_{i}", (w_len, 0.38, 0.14), (0.0, ry, 0.12), m_soil, root, (0.0, 0.0, 1.5 if i % 2 else -1.5))

    export_glb(root, "wheat_plot.glb")


def build_bonfire() -> None:
    reset_scene()
    m_stone = make_pixel_material("M_BonfireStone", tex_name="tex_stone_ruin.png", roughness=0.92)
    m_logs = make_pixel_material("M_BonfireLogs", tex_name="tex_bonfire_logs.png", roughness=0.88)
    m_ember = make_pixel_material(
        "M_BonfireEmber",
        color=(1.0, 0.45, 0.08, 1.0),
        emission_color=(1.0, 0.48, 0.10, 1.0),
        emission_strength=3.8,
    )

    root = create_empty("BonfireRoot")
    for i in range(8):
        ang = (2.0 * math.pi * i) / 8.0
        r = 1.08
        sx = 0.54 + (i % 2) * 0.10
        sy = 0.44
        sz = 0.32 + (i % 3) * 0.06
        create_box(
            f"Stone_{i}",
            (sx, sy, sz),
            (math.cos(ang) * r, math.sin(ang) * r, sz * 0.45),
            m_stone,
            root,
            (0.0, 0.0, math.degrees(ang) + 90.0),
        )

    for i in range(6):
        ang = (2.0 * math.pi * i) / 6.0 + 0.25
        r = 0.40
        create_box(
            f"Log_{i}",
            (0.24, 0.24, 1.18),
            (math.cos(ang) * r, math.sin(ang) * r, 0.44),
            m_logs,
            root,
            (40.0, 0.0, math.degrees(ang) + 90.0),
        )

    create_cone("EmberCore", 0.62, 0.20, 0.36, 8, (0.0, 0.0, 0.18), m_ember, root)
    export_glb(root, "bonfire.glb")


def create_bough_card(
    name: str,
    width: float,
    length: float,
    loc: tuple[float, float, float],
    rot_deg: tuple[float, float, float],
    mat: bpy.types.Material,
    parent: bpy.types.Object,
) -> bpy.types.Object:
    """Flat pixel-bough quad extending outward from local origin (0,0,0) along -Y and sloping slightly down."""
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm = bmesh.new()
    v0 = bm.verts.new((-width * 0.5, 0.0, 0.12))
    v1 = bm.verts.new((width * 0.5, 0.0, 0.12))
    v2 = bm.verts.new((width * 0.55, -length, -0.35))
    v3 = bm.verts.new((-width * 0.55, -length, -0.35))
    face = bm.faces.new((v0, v1, v2, v3))
    uv_layer = bm.loops.layers.uv.verify()
    uvs = [(0.0, 1.0), (1.0, 1.0), (1.0, 0.0), (0.0, 0.0)]
    for loop, uv in zip(face.loops, uvs):
        loop[uv_layer].uv = uv
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in rot_deg), "XYZ")
    obj.parent = parent
    return obj


def build_pine_tree() -> None:
    reset_scene()
    m_bark = make_pixel_material("M_PineBark", tex_name="tex_pine_bark.png", roughness=0.92)
    m_bough = make_pixel_material("M_PineBoughs", tex_name="tex_pine_bough.png", roughness=0.88, alpha_clip=True)

    root = create_empty("PineTreeRoot")
    create_cone("Trunk", 0.36, 0.16, 4.30, 6, (0.0, 0.0, 2.15), m_bark, root)
    # 5 stacked tiers of jagged alpha-cutout pixel pine boughs
    tiers = [
        (1.65, 1.85, 2.15, 6, 0.0),
        (2.40, 1.65, 1.90, 6, 28.0),
        (3.15, 1.40, 1.60, 6, 12.0),
        (3.85, 1.12, 1.28, 6, 40.0),
        (4.50, 0.80, 0.96, 6, 20.0),
    ]
    for t_idx, (tz, bw, bl, count, yaw_off) in enumerate(tiers):
        for i in range(count):
            ang = yaw_off + (360.0 * i) / count
            create_bough_card(
                f"Bough_T{t_idx}_{i}",
                bw,
                bl,
                (0.0, 0.0, tz),
                (-12.0, 0.0, ang),
                m_bough,
                root,
            )
    create_cone("ApexTuft", 0.42, 0.04, 0.85, 5, (0.0, 0.0, 5.02), make_pixel_material("M_PineApex", tex_name="tex_pine_needles.png", roughness=0.88), root)
    export_glb(root, "pine_tree.glb")


def build_torch_post() -> None:
    reset_scene()
    m_wood = make_pixel_material("M_TorchWood", tex_name="tex_pine_bark.png", roughness=0.9)
    m_iron = make_pixel_material("M_TorchIron", color=(0.24, 0.26, 0.30, 1.0), roughness=0.5, metallic=0.6)
    m_flame = make_pixel_material(
        "M_TorchFlame",
        color=(1.0, 0.56, 0.14, 1.0),
        emission_color=(1.0, 0.58, 0.16, 1.0),
        emission_strength=4.2,
    )

    root = create_empty("TorchPostRoot")
    create_box("Post", (0.18, 0.18, 1.75), (0.0, 0.0, 0.875), m_wood, root)
    create_box("Arm", (0.14, 0.34, 0.14), (0.0, -0.14, 1.66), m_wood, root)
    create_box("Brazier", (0.28, 0.28, 0.20), (0.0, -0.25, 1.76), m_iron, root)
    create_box("Ember", (0.20, 0.20, 0.22), (0.0, -0.25, 1.92), m_flame, root)
    export_glb(root, "torch_post.glb")


def build_stone_ruin() -> None:
    reset_scene()
    m_stone = make_pixel_material("M_RuinStone", tex_name="tex_stone_ruin.png", roughness=0.92)
    m_rune = make_pixel_material(
        "M_ArcaneRune",
        color=(0.22, 0.72, 1.0, 1.0),
        emission_color=(0.24, 0.78, 1.0, 1.0),
        emission_strength=4.2,
    )

    root = create_empty("StoneRuinRoot")
    create_box("BaseStep", (3.20, 2.20, 0.36), (0.0, 0.0, 0.18), m_stone, root)
    create_box("PillarL", (0.78, 0.90, 2.60), (-1.05, 0.0, 1.50), m_stone, root, (0.0, 6.0, 0.0))
    create_box("PillarR", (0.78, 0.90, 2.60), (1.05, 0.0, 1.50), m_stone, root, (0.0, -6.0, 0.0))
    create_box("ArchTop", (2.80, 0.94, 0.72), (0.0, 0.0, 3.02), m_stone, root)
    create_box("CapStone", (1.60, 0.80, 0.42), (0.0, 0.0, 3.54), m_stone, root)
    create_box("RuneGlyphTop", (0.44, 0.98, 0.44), (0.0, 0.0, 3.02), m_rune, root, (0.0, 45.0, 0.0))
    create_box("RuneGlyphL", (0.22, 0.94, 0.90), (-1.05, 0.0, 1.55), m_rune, root, (0.0, 6.0, 0.0))
    create_box("RuneGlyphR", (0.22, 0.94, 0.90), (1.05, 0.0, 1.55), m_rune, root, (0.0, -6.0, 0.0))
    export_glb(root, "stone_ruin.glb")


def build_wood_wall() -> None:
    reset_scene()
    m_wood = make_pixel_material("M_WallWood", tex_name="tex_wood_palisade.png", roughness=0.90)
    m_bark = make_pixel_material("M_WallBark", tex_name="tex_pine_bark.png", roughness=0.92)
    m_iron = make_pixel_material("M_WallIron", color=(0.25, 0.28, 0.34, 1.0), roughness=0.55, metallic=0.65)

    root = create_empty("WoodWallRoot")
    create_box("PlinthBeam", (2.30, 0.42, 0.24), (0.0, 0.0, 0.12), m_bark, root)
    for i in range(6):
        px = -0.95 + i * 0.38
        h = 1.38 + (i % 2) * 0.16
        create_box(f"Stake_{i}", (0.30, 0.28, h), (px, 0.0, h * 0.5), m_wood, root)
        create_cone(f"StakeTip_{i}", 0.17, 0.02, 0.26, 4, (px, 0.0, h + 0.13), m_bark, root)
    create_box("CrossUpper", (2.34, 0.34, 0.16), (0.0, 0.0, 1.02), m_iron, root)
    create_box("CrossLower", (2.34, 0.34, 0.16), (0.0, 0.0, 0.46), m_iron, root)
    export_glb(root, "wood_wall.glb")


def build_watchtower() -> None:
    reset_scene()
    m_stone = make_pixel_material("M_TowerStone", tex_name="tex_stone_ruin.png", roughness=0.92)
    m_wood = make_pixel_material("M_TowerWood", tex_name="tex_wood_palisade.png", roughness=0.88)
    m_bark = make_pixel_material("M_TowerBark", tex_name="tex_pine_bark.png", roughness=0.92)
    m_banner = make_pixel_material("M_TowerBanner", color=(0.78, 0.16, 0.20, 1.0), roughness=0.84)
    m_gold = make_pixel_material("M_TowerGold", color=(0.94, 0.74, 0.26, 1.0), metallic=0.6, roughness=0.35)
    m_brazier = make_pixel_material(
        "M_TowerBrazier",
        color=(1.0, 0.58, 0.16, 1.0),
        emission_color=(1.0, 0.62, 0.18, 1.0),
        emission_strength=3.8,
    )

    root = create_empty("WatchtowerRoot")
    create_box("StoneBase", (1.85, 1.85, 0.48), (0.0, 0.0, 0.24), m_stone, root)
    for sx in (-0.68, 0.68):
        for sy in (-0.68, 0.68):
            create_box(f"Stilt_{sx}_{sy}", (0.20, 0.20, 2.55), (sx, sy, 1.45), m_bark, root)
    create_box("BraceL", (0.14, 1.48, 0.16), (-0.68, 0.0, 1.35), m_wood, root)
    create_box("BraceR", (0.14, 1.48, 0.16), (0.68, 0.0, 1.35), m_wood, root)
    create_box("Deck", (2.04, 2.04, 0.20), (0.0, 0.0, 2.46), m_wood, root)
    # Age of Empires / Warcraft open crenellated battlement deck so garrisoned Archers stand clearly visible
    create_box("ParapetN", (2.08, 0.14, 0.38), (0.0, -0.95, 2.75), m_wood, root)
    create_box("ParapetS", (2.08, 0.14, 0.38), (0.0, 0.95, 2.75), m_wood, root)
    create_box("ParapetW", (0.14, 1.90, 0.38), (-0.95, 0.0, 2.75), m_wood, root)
    create_box("ParapetE", (0.14, 1.90, 0.38), (0.95, 0.0, 2.75), m_wood, root)
    for cx in (-0.90, 0.90):
        for cy in (-0.90, 0.90):
            create_box(f"Merlon_{cx}_{cy}", (0.26, 0.26, 0.58), (cx, cy, 2.86), m_bark, root)
    # Slim war-banner flagpole & pennant on back-NW corner (never occludes balcony Archers)
    create_box("BannerPole", (0.08, 0.08, 1.75), (-0.88, -0.88, 3.72), m_bark, root)
    create_box("BannerFinial", (0.14, 0.14, 0.14), (-0.88, -0.88, 4.62), m_gold, root)
    create_box("BannerPennant", (0.62, 0.06, 0.44), (-0.54, -0.88, 4.22), m_banner, root)
    create_box("Brazier", (0.28, 0.28, 0.28), (-0.96, 0.0, 2.84), m_brazier, root)
    export_glb(root, "watchtower.glb")


def build_guard_post() -> None:
    reset_scene()
    m_stone = make_pixel_material("M_PostStone", tex_name="tex_stone_ruin.png", roughness=0.92)
    m_wood = make_pixel_material("M_PostWood", tex_name="tex_wood_palisade.png", roughness=0.90)
    m_bark = make_pixel_material("M_PostBark", tex_name="tex_pine_bark.png", roughness=0.92)
    m_banner = make_pixel_material("M_PostBanner", color=(0.74, 0.16, 0.20, 1.0), roughness=0.85)
    m_lantern = make_pixel_material(
        "M_PostLantern",
        color=(1.0, 0.64, 0.22, 1.0),
        emission_color=(1.0, 0.62, 0.18, 1.0),
        emission_strength=3.5,
    )

    root = create_empty("GuardPostRoot")
    create_box("Plinth", (2.15, 1.75, 0.22), (0.0, 0.0, 0.11), m_stone, root)
    for sx in (-0.88, 0.88):
        for sy in (-0.68, 0.68):
            create_box(f"Post_{sx}_{sy}", (0.16, 0.16, 1.52), (sx, sy, 0.86), m_bark, root)
    create_box("BackWall", (1.88, 0.14, 1.05), (0.0, 0.68, 0.72), m_wood, root)
    create_box("Roof", (2.25, 1.82, 0.14), (0.0, 0.0, 1.66), m_wood, root, (14.0, 0.0, 0.0))
    create_box("FlagPole", (0.10, 0.10, 2.45), (-0.88, -0.68, 1.32), m_bark, root)
    create_box("Pennant", (0.06, 0.66, 0.42), (-0.88, -1.00, 2.22), m_banner, root)
    create_box("Lantern", (0.18, 0.18, 0.22), (0.86, -0.78, 1.40), m_lantern, root)
    export_glb(root, "guard_post.glb")


def build_forest_shrine() -> None:
    reset_scene()
    m_stone = make_pixel_material("M_ShrineStone", tex_name="tex_stone_ruin.png", roughness=0.92)
    m_moss = make_pixel_material("M_ShrineMoss", color=(0.30, 0.56, 0.20, 1.0), roughness=0.95)
    m_crystal = make_pixel_material(
        "M_ShrineCrystal",
        color=(0.28, 0.82, 1.0, 1.0),
        emission_color=(0.24, 0.78, 1.0, 1.0),
        emission_strength=4.5,
    )

    root = create_empty("ForestShrineRoot")
    create_box("BaseStep", (1.85, 1.85, 0.24), (0.0, 0.0, 0.12), m_stone, root)
    create_box("AltarPedestal", (1.15, 1.15, 0.72), (0.0, 0.0, 0.58), m_stone, root)
    create_box("MossCap", (1.20, 1.20, 0.10), (0.0, 0.0, 0.96), m_moss, root)
    create_box("RuneCrystal", (0.36, 0.36, 0.62), (0.0, 0.0, 1.52), m_crystal, root, (18.0, 22.0, 45.0))
    export_glb(root, "forest_shrine.glb")


def build_treasure_chest() -> None:
    reset_scene()
    m_wood = make_pixel_material("M_ChestWood", tex_name="tex_wood_palisade.png", roughness=0.88)
    m_gold = make_pixel_material(
        "M_ChestGold",
        color=(0.96, 0.76, 0.24, 1.0),
        metallic=0.75,
        roughness=0.35,
        emission_color=(0.96, 0.72, 0.20, 1.0),
        emission_strength=1.2,
    )

    root = create_empty("TreasureChestRoot")
    create_box("Body", (1.06, 0.72, 0.46), (0.0, 0.0, 0.23), m_wood, root)
    create_box("Lid", (1.10, 0.76, 0.28), (0.0, 0.0, 0.58), m_wood, root)
    create_box("BandL", (0.12, 0.78, 0.70), (-0.36, 0.0, 0.42), m_gold, root)
    create_box("BandR", (0.12, 0.78, 0.70), (0.36, 0.0, 0.42), m_gold, root)
    create_box("LockClasp", (0.20, 0.12, 0.22), (0.0, -0.39, 0.46), m_gold, root)
    export_glb(root, "treasure_chest.glb")


def build_stone_outcrop() -> None:
    reset_scene()
    m_stone = make_pixel_material("M_OutcropStone", tex_name="tex_stone_ruin.png", roughness=0.94)
    m_dark = make_pixel_material("M_OutcropDark", color=(0.24, 0.27, 0.31, 1.0), roughness=0.96)
    m_moss = make_pixel_material("M_OutcropMoss", color=(0.30, 0.52, 0.20, 1.0), roughness=0.95)

    root = create_empty("StoneOutcropRoot")
    # Faceted layered boulder cluster grounded at z=0
    create_box("BaseCrevice", (1.68, 1.48, 0.22), (0.0, 0.0, 0.11), m_dark, root, (0.0, 0.0, 14.0))
    create_cone("MainBoulder", 0.78, 0.46, 1.24, 6, (-0.10, 0.04, 0.62), m_stone, root, (4.0, -5.0, 18.0))
    create_cone("SideBoulderR", 0.54, 0.30, 0.88, 6, (0.52, -0.22, 0.44), m_stone, root, (-6.0, 9.0, 42.0))
    create_cone("SideBoulderL", 0.48, 0.22, 0.74, 5, (-0.56, -0.34, 0.37), m_stone, root, (8.0, -8.0, -25.0))
    create_box("CrystalVein", (0.36, 0.26, 0.34), (0.20, -0.38, 0.42), m_dark, root, (14.0, 12.0, 30.0))
    create_box("MossCap", (0.72, 0.58, 0.10), (-0.12, 0.08, 1.18), m_moss, root, (4.0, -5.0, 22.0))
    export_glb(root, "stone_outcrop.glb")


def build_tree_stump() -> None:
    reset_scene()
    m_bark = make_pixel_material("M_StumpBark", tex_name="tex_pine_bark.png", roughness=0.94)
    m_cut = make_pixel_material("M_StumpCut", tex_name="tex_bonfire_logs.png", roughness=0.90)
    m_chip = make_pixel_material("M_StumpChip", tex_name="tex_wood_palisade.png", roughness=0.90)

    root = create_empty("TreeStumpRoot")
    create_cone("StumpBody", 0.44, 0.34, 0.52, 7, (0.0, 0.0, 0.26), m_bark, root)
    create_cone("StumpTop", 0.33, 0.32, 0.06, 7, (0.0, 0.0, 0.52), m_cut, root)
    # Roots flaring at base
    for i in range(4):
        ang = 25.0 + i * 90.0
        rad = math.radians(ang)
        create_box(
            f"RootFlare_{i}",
            (0.22, 0.38, 0.20),
            (math.cos(rad) * 0.34, math.sin(rad) * 0.34, 0.10),
            m_bark,
            root,
            (18.0, 0.0, ang + 90.0),
        )
    # 2 fallen wood chips beside stump
    create_box("ChipA", (0.34, 0.12, 0.10), (0.62, -0.28, 0.05), m_chip, root, (0.0, 0.0, 24.0))
    create_box("ChipB", (0.28, 0.10, 0.09), (-0.54, -0.35, 0.045), m_chip, root, (0.0, 0.0, -32.0))
    export_glb(root, "tree_stump.glb")


def build_construction_scaffold() -> None:
    reset_scene()
    m_pole = make_pixel_material("M_ScaffoldPole", tex_name="tex_pine_bark.png", roughness=0.92)
    m_plank = make_pixel_material("M_ScaffoldPlank", tex_name="tex_wood_palisade.png", roughness=0.88)
    m_stone = make_pixel_material("M_ScaffoldStone", tex_name="tex_stone_ruin.png", roughness=0.94)
    m_rope = make_pixel_material("M_ScaffoldRope", color=(0.72, 0.56, 0.30, 1.0), roughness=0.95)
    m_lantern = make_pixel_material(
        "M_ScaffoldLantern",
        color=(1.0, 0.68, 0.24, 1.0),
        emission_color=(1.0, 0.62, 0.18, 1.0),
        emission_strength=3.2,
    )

    root = create_empty("ConstructionScaffoldRoot")
    tier0 = create_empty("Tier0_Base", (0.0, 0.0, 0.0), root)
    tier1 = create_empty("Tier1_Mid", (0.0, 0.0, 0.0), root)
    tier2 = create_empty("Tier2_Top", (0.0, 0.0, 0.0), root)

    # Tier 0: Ground stakes, stacked timber pile & cut stone blocks at base
    for sx in (-1.08, 1.08):
        for sy in (-1.08, 1.08):
            create_box(f"Stake_{sx}_{sy}", (0.16, 0.16, 0.42), (sx, sy, 0.21), m_pole, tier0)
    create_box("LogPile_1", (0.78, 0.18, 0.18), (-0.72, -1.24, 0.09), m_pole, tier0, (0.0, 0.0, 8.0))
    create_box("LogPile_2", (0.76, 0.18, 0.18), (-0.70, -1.04, 0.09), m_pole, tier0, (0.0, 0.0, 6.0))
    create_box("LogPile_3", (0.72, 0.18, 0.18), (-0.71, -1.14, 0.24), m_pole, tier0, (0.0, 0.0, 7.0))
    create_box("StonePile_1", (0.46, 0.36, 0.22), (0.86, -1.22, 0.11), m_stone, tier0, (0.0, 0.0, -12.0))
    create_box("StonePile_2", (0.38, 0.30, 0.20), (0.84, -1.20, 0.31), m_stone, tier0, (0.0, 0.0, 8.0))

    # Tier 1: Vertical poles, mid rails, diagonal braces & plank deck
    for sx in (-1.08, 1.08):
        for sy in (-1.08, 1.08):
            create_box(f"Pole_{sx}_{sy}", (0.13, 0.13, 2.38), (sx, sy, 1.19), m_pole, tier1)
            create_box(f"RopeMid_{sx}_{sy}", (0.18, 0.18, 0.10), (sx, sy, 1.16), m_rope, tier1)
    create_box("MidBeamW", (0.11, 2.26, 0.12), (-1.08, 0.0, 1.16), m_plank, tier1)
    create_box("MidBeamE", (0.11, 2.26, 0.12), (1.08, 0.0, 1.16), m_plank, tier1)
    create_box("MidBeamS", (2.26, 0.11, 0.12), (0.0, -1.08, 1.16), m_plank, tier1)
    create_box("BraceL", (0.08, 1.95, 0.10), (-1.12, 0.0, 0.78), m_plank, tier1, (36.0, 0.0, 0.0))
    create_box("BraceR", (0.08, 1.95, 0.10), (1.12, 0.0, 0.78), m_plank, tier1, (-36.0, 0.0, 0.0))
    create_box("PlankDeck", (0.44, 2.18, 0.08), (-1.18, 0.0, 1.24), m_plank, tier1)

    # Tier 2: Upper tie beams, hoist cross-bar, work lantern
    for sx in (-1.08, 1.08):
        for sy in (-1.08, 1.08):
            create_box(f"RopeTop_{sx}_{sy}", (0.18, 0.18, 0.10), (sx, sy, 2.16), m_rope, tier2)
    create_box("TopBeamN", (2.26, 0.11, 0.12), (0.0, 1.08, 2.16), m_plank, tier2)
    create_box("TopBeamS", (2.26, 0.11, 0.12), (0.0, -1.08, 2.16), m_plank, tier2)
    create_box("TopBeamW", (0.11, 2.26, 0.12), (-1.08, 0.0, 2.16), m_plank, tier2)
    create_box("TopBeamE", (0.11, 2.26, 0.12), (1.08, 0.0, 2.16), m_plank, tier2)
    create_box("HoistArm", (0.14, 0.65, 0.14), (0.98, -1.32, 2.22), m_pole, tier2)
    create_box("WorkLantern", (0.18, 0.18, 0.22), (0.98, -1.52, 1.98), m_lantern, tier2)
    export_glb(root, "construction_scaffold.glb")


def build_lumber_camp() -> None:
    reset_scene()
    m_wood = make_pixel_material("M_LumberWood", tex_name="tex_wood_palisade.png", roughness=0.88)
    m_bark = make_pixel_material("M_LumberBark", tex_name="tex_pine_bark.png", roughness=0.92)
    m_steel = make_pixel_material("M_LumberSteel", color=(0.74, 0.78, 0.84, 1.0), metallic=0.65, roughness=0.38)
    m_lantern = make_pixel_material(
        "M_LumberLantern",
        color=(1.0, 0.65, 0.22, 1.0),
        emission_color=(1.0, 0.62, 0.18, 1.0),
        emission_strength=3.5,
    )

    root = create_empty("LumberCampRoot")
    for sx in (-1.02, 1.02):
        for sy in (-0.82, 0.82):
            create_box(f"Post_{sx}_{sy}", (0.18, 0.18, 1.62), (sx, sy, 0.81), m_bark, root)
    create_box("BackWall", (2.10, 0.14, 0.90), (0.0, 0.82, 0.52), m_wood, root)
    create_box("RoofL", (1.28, 2.18, 0.12), (-0.54, 0.0, 1.88), m_wood, root, (0.0, -24.0, 0.0))
    create_box("RoofR", (1.28, 2.18, 0.12), (0.54, 0.0, 1.88), m_wood, root, (0.0, 24.0, 0.0))
    create_box("Ridge", (0.20, 2.30, 0.20), (0.0, 0.0, 2.14), m_bark, root)
    # Stacked pine logs under shelter & front chopping block with axe
    for lz in (0.14, 0.14, 0.34):
        ly = 0.22 if lz < 0.25 else 0.32
        lx = -0.35 if lz > 0.25 else -0.45
        create_box(f"LogStack_{lx}_{lz}", (0.76, 0.20, 0.20), (lx, ly, lz), m_bark, root, (0.0, 0.0, 8.0))
    create_box("LogBase2", (0.76, 0.20, 0.20), (-0.42, 0.44, 0.14), m_bark, root, (0.0, 0.0, 8.0))
    create_cone("ChopBlock", 0.30, 0.28, 0.48, 7, (0.58, -0.42, 0.24), m_bark, root)
    create_box("AxeHandle", (0.08, 0.08, 0.56), (0.60, -0.42, 0.68), m_wood, root, (18.0, 15.0, 0.0))
    create_box("AxeBlade", (0.06, 0.24, 0.18), (0.58, -0.50, 0.52), m_steel, root, (18.0, 15.0, 0.0))
    create_box("Lantern", (0.18, 0.18, 0.22), (0.86, -0.88, 1.36), m_lantern, root)
    export_glb(root, "lumber_camp.glb")


def build_stone_quarry() -> None:
    reset_scene()
    m_stone = make_pixel_material("M_QuarryStone", tex_name="tex_stone_ruin.png", roughness=0.92)
    m_wood = make_pixel_material("M_QuarryWood", tex_name="tex_wood_palisade.png", roughness=0.88)
    m_bark = make_pixel_material("M_QuarryBark", tex_name="tex_pine_bark.png", roughness=0.92)
    m_iron = make_pixel_material("M_QuarryIron", color=(0.30, 0.34, 0.40, 1.0), metallic=0.55, roughness=0.55)
    m_lantern = make_pixel_material(
        "M_QuarryLantern",
        color=(1.0, 0.66, 0.24, 1.0),
        emission_color=(1.0, 0.62, 0.18, 1.0),
        emission_strength=3.5,
    )

    root = create_empty("StoneQuarryRoot")
    create_box("StonePlinth", (2.25, 1.95, 0.28), (0.0, 0.0, 0.14), m_stone, root)
    create_box("StepBlock", (1.65, 1.45, 0.22), (0.0, 0.15, 0.39), m_stone, root)
    # Timber A-frame hoist crane
    create_box("CraneLegL", (0.18, 0.18, 2.35), (-0.68, 0.0, 1.32), m_bark, root, (0.0, 18.0, 0.0))
    create_box("CraneLegR", (0.18, 0.18, 2.35), (0.68, 0.0, 1.32), m_bark, root, (0.0, -18.0, 0.0))
    create_box("CraneCrossBeam", (1.35, 0.20, 0.20), (0.0, 0.0, 2.36), m_wood, root)
    create_box("HoistChain", (0.07, 0.07, 0.72), (0.0, -0.45, 1.94), m_iron, root)
    create_box("HoistArm", (0.18, 1.15, 0.18), (0.0, -0.22, 2.38), m_wood, root)
    create_box("SuspendedBlock", (0.56, 0.52, 0.46), (0.0, -0.45, 1.42), m_stone, root, (0.0, 0.0, 12.0))
    # Stacked cut masonry bricks & lantern
    create_box("CutBlock1", (0.52, 0.44, 0.34), (-0.64, -0.52, 0.45), m_stone, root, (0.0, 0.0, 6.0))
    create_box("CutBlock2", (0.50, 0.42, 0.32), (0.66, 0.38, 0.44), m_stone, root, (0.0, 0.0, -10.0))
    create_box("CutBlock3", (0.44, 0.38, 0.28), (0.64, 0.40, 0.74), m_stone, root, (0.0, 0.0, 16.0))
    create_box("Lantern", (0.18, 0.18, 0.22), (0.68, -0.78, 1.12), m_lantern, root)
    export_glb(root, "stone_quarry.glb")


def build_blacksmith() -> None:
    reset_scene()
    m_stone = make_pixel_material("M_SmithStone", tex_name="tex_stone_ruin.png", roughness=0.92)
    m_wood = make_pixel_material("M_SmithWood", tex_name="tex_wood_palisade.png", roughness=0.88)
    m_bark = make_pixel_material("M_SmithBark", tex_name="tex_pine_bark.png", roughness=0.92)
    m_iron = make_pixel_material("M_SmithIron", color=(0.24, 0.26, 0.32, 1.0), metallic=0.80, roughness=0.40)
    m_forge = make_pixel_material(
        "M_SmithForgeGlow",
        color=(1.0, 0.45, 0.10, 1.0),
        emission_color=(1.0, 0.50, 0.12, 1.0),
        emission_strength=4.5,
    )

    root = create_empty("BlacksmithRoot")
    create_box("Plinth", (2.35, 2.05, 0.20), (0.0, 0.0, 0.10), m_stone, root)
    for sx in (-1.04, 1.04):
        for sy in (-0.84, 0.84):
            create_box(f"Post_{sx}_{sy}", (0.18, 0.18, 1.65), (sx, sy, 0.92), m_bark, root)
    create_box("RoofL", (1.32, 2.18, 0.12), (-0.56, 0.0, 1.98), m_wood, root, (0.0, -22.0, 0.0))
    create_box("RoofR", (1.32, 2.18, 0.12), (0.56, 0.0, 1.98), m_wood, root, (0.0, 22.0, 0.0))
    create_box("Ridge", (0.20, 2.28, 0.18), (0.0, 0.0, 2.22), m_bark, root)

    # Stone hearth + chimney + glowing embers
    create_box("HearthBase", (0.98, 0.86, 0.92), (-0.48, 0.34, 0.66), m_stone, root)
    create_box("Chimney", (0.64, 0.62, 1.55), (-0.52, 0.42, 1.88), m_stone, root)
    create_box("ForgeFire", (0.58, 0.24, 0.42), (-0.46, -0.04, 0.72), m_forge, root)
    # Anvil on oak stump + quench barrel
    create_cone("AnvilStump", 0.28, 0.26, 0.44, 7, (0.48, -0.26, 0.42), m_bark, root)
    create_box("AnvilBase", (0.34, 0.24, 0.14), (0.48, -0.26, 0.68), m_iron, root)
    create_box("AnvilHorn", (0.62, 0.26, 0.18), (0.48, -0.26, 0.82), m_iron, root, (0.0, 0.0, -12.0))
    create_cone("QuenchBarrel", 0.28, 0.26, 0.56, 8, (0.64, 0.48, 0.48), m_wood, root)
    export_glb(root, "blacksmith.glb")


def build_town_hall() -> None:
    reset_scene()
    m_stone = make_pixel_material("M_HallStone", tex_name="tex_stone_ruin.png", roughness=0.92)
    m_wood = make_pixel_material("M_HallWood", tex_name="tex_wood_palisade.png", roughness=0.88)
    m_bark = make_pixel_material("M_HallBark", tex_name="tex_pine_bark.png", roughness=0.92)
    m_slate = make_pixel_material("M_HallSlate", color=(0.16, 0.28, 0.48, 1.0), roughness=0.82)
    m_gold = make_pixel_material("M_HallGold", color=(0.90, 0.70, 0.22, 1.0), metallic=0.65, roughness=0.35)
    m_hearth = make_pixel_material(
        "M_HallHearth",
        color=(1.0, 0.62, 0.22, 1.0),
        emission_color=(1.0, 0.56, 0.16, 1.0),
        emission_strength=3.6,
    )

    root = create_empty("TownHallRoot")
    # Stepped fortress stone plinth (~3.2 x 2.8m)
    create_box("PlinthBase", (3.20, 2.80, 0.24), (0.0, 0.0, 0.12), m_stone, root)
    # Main keep timber & stone hall body
    create_box("KeepHall", (2.65, 2.25, 1.45), (0.0, 0.08, 0.96), m_wood, root)
    create_box("FrontTowerL", (0.72, 0.72, 2.25), (-1.15, -0.82, 1.28), m_stone, root)
    create_box("FrontTowerR", (0.72, 0.72, 2.25), (1.15, -0.82, 1.28), m_stone, root)
    # Tower spires in royal blue slate
    create_cone("SpireL", 0.54, 0.06, 0.78, 4, (-1.15, -0.82, 2.75), m_slate, root, (0.0, 0.0, 45.0))
    create_cone("SpireR", 0.54, 0.06, 0.78, 4, (1.15, -0.82, 2.75), m_slate, root, (0.0, 0.0, 45.0))
    # Steep grand pitched slate roof
    create_box("RoofL", (1.68, 2.55, 0.16), (-0.68, 0.08, 2.15), m_slate, root, (0.0, -32.0, 0.0))
    create_box("RoofR", (1.68, 2.55, 0.16), (0.68, 0.08, 2.15), m_slate, root, (0.0, 32.0, 0.0))
    create_box("RidgeBeam", (0.24, 2.66, 0.22), (0.0, 0.08, 2.62), m_gold, root)
    # Glowing hearth arch doorway + Royal banners
    create_box("DoorFrame", (0.95, 0.24, 1.15), (0.0, -1.04, 0.72), m_stone, root)
    create_box("HearthGlow", (0.62, 0.18, 0.88), (0.0, -1.08, 0.62), m_hearth, root)
    create_box("BannerL", (0.22, 0.08, 0.68), (-1.15, -1.20, 1.65), m_slate, root)
    create_box("BannerR", (0.22, 0.08, 0.68), (1.15, -1.20, 1.65), m_slate, root)
    # Smoke chimney
    create_box("Chimney", (0.48, 0.48, 1.15), (0.72, 0.65, 2.65), m_stone, root)
    create_box("TimberBrace", (2.75, 0.18, 0.18), (0.0, -0.96, 1.62), m_bark, root)
    export_glb(root, "town_hall.glb")


def build_house() -> None:
    reset_scene()
    m_stone = make_pixel_material("M_HouseStone", tex_name="tex_stone_ruin.png", roughness=0.92)
    m_wood = make_pixel_material("M_HouseWood", tex_name="tex_wood_palisade.png", roughness=0.88)
    m_bark = make_pixel_material("M_HouseBark", tex_name="tex_pine_bark.png", roughness=0.92)
    m_shingle = make_pixel_material("M_HouseRoof", color=(0.56, 0.26, 0.18, 1.0), roughness=0.88)
    m_win = make_pixel_material(
        "M_HouseWin",
        color=(1.0, 0.80, 0.36, 1.0),
        emission_color=(1.0, 0.76, 0.32, 1.0),
        emission_strength=3.0,
    )

    root = create_empty("HouseRoot")
    create_box("Base", (1.85, 1.85, 0.20), (0.0, 0.0, 0.10), m_stone, root)
    create_box("Walls", (1.58, 1.56, 1.12), (0.0, 0.0, 0.74), m_wood, root)
    create_box("RoofL", (1.06, 1.84, 0.12), (-0.42, 0.0, 1.56), m_shingle, root, (0.0, -34.0, 0.0))
    create_box("RoofR", (1.06, 1.84, 0.12), (0.42, 0.0, 1.56), m_shingle, root, (0.0, 34.0, 0.0))
    create_box("Ridge", (0.16, 1.92, 0.16), (0.0, 0.0, 1.88), m_bark, root)
    create_box("Chimney", (0.34, 0.34, 0.72), (0.44, 0.42, 1.82), m_stone, root)
    create_box("Door", (0.42, 0.12, 0.78), (0.0, -0.78, 0.56), m_bark, root)
    create_box("WindowL", (0.30, 0.10, 0.32), (-0.48, -0.78, 0.86), m_win, root)
    create_box("WindowR", (0.10, 0.34, 0.32), (0.80, 0.0, 0.86), m_win, root)
    export_glb(root, "house.glb")


def build_barracks() -> None:
    reset_scene()
    m_stone = make_pixel_material("M_BrkStone", tex_name="tex_stone_ruin.png", roughness=0.92)
    m_wood = make_pixel_material("M_BrkWood", tex_name="tex_wood_palisade.png", roughness=0.88)
    m_bark = make_pixel_material("M_BrkBark", tex_name="tex_pine_bark.png", roughness=0.92)
    m_iron = make_pixel_material("M_BrkIron", color=(0.56, 0.64, 0.76, 1.0), metallic=0.72, roughness=0.38)
    m_blue = make_pixel_material("M_BrkBlue", color=(0.20, 0.40, 0.78, 1.0), roughness=0.80)

    root = create_empty("BarracksRoot")
    create_box("Plinth", (2.50, 2.25, 0.22), (0.0, 0.0, 0.11), m_stone, root)
    create_box("MainHall", (2.15, 1.85, 1.25), (0.0, 0.08, 0.84), m_wood, root)
    create_box("RoofL", (1.42, 2.15, 0.14), (-0.58, 0.08, 1.78), m_blue, root, (0.0, -28.0, 0.0))
    create_box("RoofR", (1.42, 2.15, 0.14), (0.58, 0.08, 1.78), m_blue, root, (0.0, 28.0, 0.0))
    create_box("Ridge", (0.20, 2.24, 0.18), (0.0, 0.08, 2.14), m_bark, root)
    create_box("GateArch", (0.88, 0.26, 0.98), (0.0, -0.84, 0.66), m_stone, root)
    # Mounted shields & sword rack outside
    create_box("ShieldMountL", (0.36, 0.10, 0.44), (-0.68, -0.86, 0.98), m_blue, root)
    create_box("ShieldRimL", (0.42, 0.06, 0.50), (-0.68, -0.84, 0.98), m_iron, root)
    create_box("ShieldMountR", (0.36, 0.10, 0.44), (0.68, -0.86, 0.98), m_blue, root)
    create_box("ShieldRimR", (0.42, 0.06, 0.50), (0.68, -0.84, 0.98), m_iron, root)
    create_box("WeaponRack", (0.62, 0.18, 0.72), (0.98, -0.68, 0.52), m_bark, root)
    create_box("SwordBlade", (0.08, 0.08, 0.82), (0.98, -0.68, 0.78), m_iron, root, (0.0, 0.0, 15.0))
    export_glb(root, "barracks.glb")


def build_archery_range() -> None:
    reset_scene()
    m_stone = make_pixel_material("M_ArcStone", tex_name="tex_stone_ruin.png", roughness=0.92)
    m_wood = make_pixel_material("M_ArcWood", tex_name="tex_wood_palisade.png", roughness=0.88)
    m_bark = make_pixel_material("M_ArcBark", tex_name="tex_pine_bark.png", roughness=0.92)
    m_green = make_pixel_material("M_ArcGreen", color=(0.20, 0.48, 0.28, 1.0), roughness=0.84)
    m_straw = make_pixel_material("M_ArcStraw", color=(0.82, 0.68, 0.30, 1.0), roughness=0.94)
    m_red = make_pixel_material("M_ArcBullseye", color=(0.82, 0.20, 0.20, 1.0), roughness=0.82)

    root = create_empty("ArcheryRangeRoot")
    create_box("Plinth", (2.45, 2.25, 0.18), (0.0, 0.0, 0.09), m_stone, root)
    for sx in (-0.98, 0.98):
        for sy in (-0.86, 0.86):
            create_box(f"Post_{sx}_{sy}", (0.18, 0.18, 1.65), (sx, sy, 0.92), m_bark, root)
    create_box("BackWall", (2.15, 0.18, 1.35), (0.0, 0.86, 0.80), m_wood, root)
    create_box("RoofL", (1.36, 2.20, 0.12), (-0.54, 0.0, 1.92), m_green, root, (0.0, -24.0, 0.0))
    create_box("RoofR", (1.36, 2.20, 0.12), (0.54, 0.0, 1.92), m_green, root, (0.0, 24.0, 0.0))
    create_box("Ridge", (0.18, 2.28, 0.16), (0.0, 0.0, 2.18), m_bark, root)
    # 2 Straw Archery Bullseye Targets & Arrow Quiver Barrel
    for tx in (-0.54, 0.54):
        create_cone(f"Target_{tx}", 0.34, 0.34, 0.18, 10, (tx, -0.78, 0.78), m_straw, root, (90.0, 0.0, 0.0))
        create_cone(f"TargetRing_{tx}", 0.16, 0.16, 0.20, 10, (tx, -0.80, 0.78), m_red, root, (90.0, 0.0, 0.0))
        create_box(f"Stand_{tx}", (0.14, 0.14, 0.65), (tx, -0.74, 0.42), m_bark, root)
    create_cone("QuiverBarrel", 0.24, 0.22, 0.56, 8, (0.0, 0.15, 0.42), m_wood, root)
    export_glb(root, "archery_range.glb")


def build_gold_vein() -> None:
    reset_scene()
    m_stone = make_pixel_material("M_GoldRock", tex_name="tex_stone_ruin.png", roughness=0.94)
    m_gold = make_pixel_material(
        "M_GoldOre",
        color=(0.98, 0.78, 0.20, 1.0),
        metallic=0.72,
        roughness=0.28,
        emission_color=(1.0, 0.78, 0.22, 1.0),
        emission_strength=1.4,
    )

    root = create_empty("GoldVeinRoot")
    create_box("BaseBoulder", (1.42, 1.28, 0.72), (0.0, 0.0, 0.36), m_stone, root, (4.0, -5.0, 15.0))
    create_cone("UpperRock", 0.58, 0.22, 0.68, 6, (-0.18, 0.12, 0.74), m_stone, root, (6.0, 4.0, 20.0))
    # Gleaming crystal gold nuggets erupting out of rock
    create_cone("GoldClusterA", 0.24, 0.08, 0.68, 5, (0.28, -0.24, 0.78), m_gold, root, (18.0, -14.0, 0.0))
    create_cone("GoldClusterB", 0.20, 0.06, 0.56, 5, (-0.36, -0.18, 0.64), m_gold, root, (-15.0, 22.0, 0.0))
    create_cone("GoldClusterC", 0.18, 0.06, 0.52, 5, (0.10, 0.34, 0.66), m_gold, root, (12.0, 18.0, 25.0))
    export_glb(root, "gold_vein.glb")


def build_fishing_pier() -> None:
    reset_scene()
    m_wood = make_pixel_material("M_PierWood", tex_name="tex_wood_palisade.png", roughness=0.86)
    m_bark = make_pixel_material("M_PierBark", tex_name="tex_pine_bark.png", roughness=0.92)
    m_stone = make_pixel_material("M_PierStone", tex_name="tex_stone_ruin.png", roughness=0.92)
    m_rope = make_pixel_material("M_PierRope", color=(0.76, 0.62, 0.36, 1.0), roughness=0.92)
    m_iron = make_pixel_material("M_PierBucket", color=(0.30, 0.34, 0.42, 1.0), metallic=0.55, roughness=0.45)
    m_lantern = make_pixel_material(
        "M_PierLantern",
        color=(1.0, 0.72, 0.24, 1.0),
        emission_color=(1.0, 0.68, 0.20, 1.0),
        emission_strength=4.0,
    )

    root = create_empty("FishingPierRoot")
    # Shore abutment steps (+Y = shore side in Blender, -Y = water side = Godot +Z)
    create_box("ShoreSill", (2.18, 0.56, 0.32), (0.0, 1.18, 0.14), m_stone, root)
    # Main longitudinal stringers & 8 planked timber boards
    create_box("StringerL", (0.16, 3.05, 0.16), (-0.78, -0.22, 0.18), m_bark, root)
    create_box("StringerR", (0.16, 3.05, 0.16), (0.78, -0.22, 0.18), m_bark, root)
    for i in range(8):
        py = 1.06 - i * 0.37
        create_box(f"Plank_{i}", (2.02, 0.31, 0.10), (0.0, py, 0.28), m_wood, root)

    # 6 sturdy pilings planted deep into lakebed + corner bollards
    for px in (-0.90, 0.90):
        for py in (0.95, -0.35, -1.58):
            create_box(f"Piling_{px}_{py}", (0.20, 0.20, 1.24), (px, py, -0.02), m_bark, root)

    # Low side guard rails (keeps front water edge wide open for Hero & Workers to cast lines)
    create_box("SideRailL", (0.12, 2.35, 0.12), (-0.90, 0.28, 0.52), m_wood, root)
    create_box("SideRailR", (0.12, 2.35, 0.12), (0.90, 0.28, 0.52), m_wood, root)

    # Shore-left warm lantern post + dock bucket & rope coil
    create_box("LanternPost", (0.12, 0.12, 1.48), (-0.88, 1.02, 0.96), m_bark, root)
    create_box("LanternArm", (0.34, 0.10, 0.10), (-0.74, 1.02, 1.66), m_bark, root)
    create_box("LanternLamp", (0.20, 0.20, 0.24), (-0.62, 1.02, 1.48), m_lantern, root)
    create_cone("FishBucket", 0.20, 0.16, 0.34, 8, (0.70, -1.25, 0.48), m_iron, root)
    create_cone("RopeCoil", 0.24, 0.20, 0.12, 10, (-0.64, -1.32, 0.38), m_rope, root)
    export_glb(root, "fishing_pier.glb")


def build_windmill() -> None:
    reset_scene()
    m_stone = make_pixel_material("M_WindmillStone", tex_name="tex_stone_ruin.png", roughness=0.92)
    m_plaster = make_pixel_material("M_WindmillPlaster", color=(0.88, 0.82, 0.70, 1.0), roughness=0.90)
    m_wood = make_pixel_material("M_WindmillWood", tex_name="tex_wood_palisade.png", roughness=0.88)
    m_bark = make_pixel_material("M_WindmillBark", tex_name="tex_pine_bark.png", roughness=0.92)
    m_roof = make_pixel_material("M_WindmillRoof", color=(0.44, 0.24, 0.18, 1.0), roughness=0.88)
    m_sail = make_pixel_material("M_WindmillSail", color=(0.96, 0.91, 0.78, 1.0), roughness=0.84)
    m_window = make_pixel_material(
        "M_WindmillWindow",
        color=(1.0, 0.78, 0.32, 1.0),
        emission_color=(1.0, 0.72, 0.24, 1.0),
        emission_strength=3.0,
    )

    root = create_empty("WindmillRoot")
    # Heavy octagonal stone plinth & tapered mill tower
    create_box("StonePlinth", (1.96, 1.96, 0.50), (0.0, 0.0, 0.25), m_stone, root)
    create_cone("LowerTower", 1.02, 0.78, 1.72, 8, (0.0, 0.0, 1.34), m_stone, root)
    create_cone("UpperTower", 0.78, 0.64, 0.80, 8, (0.0, 0.0, 2.56), m_plaster, root)
    create_cone("ConicalRoof", 0.88, 0.06, 0.94, 8, (0.0, 0.0, 3.38), m_roof, root)
    create_box("Finial", (0.14, 0.14, 0.34), (0.0, 0.0, 3.92), m_wood, root)

    # Timber framing collar & front door + glowing window + flour sacks
    create_box("CollarRing", (1.62, 1.62, 0.14), (0.0, 0.0, 2.18), m_bark, root)
    create_box("DoorFrame", (0.64, 0.20, 0.92), (0.0, -0.84, 0.64), m_bark, root)
    create_box("DoorPanel", (0.48, 0.16, 0.82), (0.0, -0.88, 0.60), m_wood, root)
    create_box("WindowGlow", (0.34, 0.18, 0.36), (0.58, -0.60, 1.48), m_window, root, (0.0, 0.0, 38.0))
    create_box("SackA", (0.34, 0.28, 0.38), (-0.64, -0.78, 0.42), m_sail, root, (4.0, -8.0, 15.0))
    create_box("SackB", (0.28, 0.24, 0.32), (0.62, -0.82, 0.38), m_sail, root, (-6.0, 5.0, -18.0))
    create_box("AxleDormer", (0.34, 0.56, 0.30), (0.0, -0.72, 2.52), m_wood, root)

    # Rotating blades empty facing -Y (Godot +Z) clear of the roof eaves
    blades = create_empty("WindmillBlades", (0.0, -0.96, 2.52), root)
    create_box("AxleHub", (0.28, 0.24, 0.28), (0.0, 0.04, 0.0), m_bark, blades)
    create_box("HubCap", (0.18, 0.14, 0.18), (0.0, -0.06, 0.0), m_stone, blades)
    for k in range(4):
        arm = create_empty(f"Arm_{k}", (0.0, 0.0, 0.0), blades)
        arm.rotation_euler = Euler((0.0, math.radians(90.0 * k), 0.0), "XYZ")
        create_box(f"Spar_{k}", (1.50, 0.09, 0.09), (0.75, 0.0, 0.0), m_bark, arm)
        create_box(f"SailCanvas_{k}", (1.16, 0.04, 0.42), (0.86, 0.02, 0.24), m_sail, arm, (10.0, 0.0, 0.0))
        for b_idx, bx in enumerate((0.46, 0.86, 1.26)):
            create_box(f"LatticeBar_{k}_{b_idx}", (0.05, 0.07, 0.48), (bx, 0.0, 0.22), m_wood, arm)

    export_glb(root, "windmill.glb")


def main() -> None:
    build_stone_wall_ruin()
    build_spike_barricade()
    build_wood_wall()
    build_watchtower()
    build_guard_post()
    build_harvester_hut()
    build_wheat_plot()
    build_bonfire()
    build_pine_tree()
    build_torch_post()
    build_stone_ruin()
    build_forest_shrine()
    build_treasure_chest()
    build_stone_outcrop()
    build_tree_stump()
    build_construction_scaffold()
    build_lumber_camp()
    build_stone_quarry()
    build_blacksmith()
    build_town_hall()
    build_house()
    build_barracks()
    build_archery_range()
    build_gold_vein()
    build_fishing_pier()
    build_windmill()


if __name__ == "__main__":
    main()
