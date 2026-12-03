"""The luxury interior pack: fourteen pieces from one Tripo export of fifteen, cut into one game model each.

    Blender --background --factory-startup --python-exit-code 1 --python art/world_assets/luxury_decor/build.py -- <folder with base.obj> [--render] [--only id,id]

Alex (2026-12-01) sent a Tripo export (base.obj with diffuse, normal, roughness, metallic and emissive maps,
from a zip in his Downloads, not the repo): mid-century "luxury interior" pieces in leather, green velvet,
bouclé, walnut, oak, brass and glass, standing in a 5 x 3 grid. "One pack of items are 'luxury interior'
items that will all be priced 40% more than average". Copied from art/world_assets/tripo_decor/build.py:
  1. imports the export with its colour and normal maps;
  2. sorts its loose parts into the grid's cells by where each part's middle lies (ROW_Z, COL_X; GRID);
  3. turns a piece Tripo set at an angle to face the front (YAW, degrees about the up axis);
     squashes the two Tripo made far too deep (DEPTH: the sideboard, the mirror);
  4. stands each on the ground, origin under the middle (a wall piece: at the bottom of its back, so
     "hang" in data/furniture.json lifts it), scaled to SIZE (metres: the height, or ("w", width));
  5. thins a copy to FACES triangles, unwraps it and bakes the colour and normal detail at TEX, and for
     the two lamps (GLOW) the emissive map too: Tripo's emissive map also lit the vase, the clock's face
     and the mirror, which would glow in the dark;
  6. exports assets/props/<id>.glb (never Draco: Godot can't read it).
--render saves review/lineup.png, the fourteen as the game will have them (DROP is left out).
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
argv = sys.argv[sys.argv.index("--") + 1:]
SRC = os.path.abspath(argv[0])
RENDER = "--render" in argv
ONLY = argv[argv.index("--only") + 1].split(",") if "--only" in argv else None
OUT = os.path.join(HERE, "out")

# rows top to bottom, five pieces each, left to right (as the export stands, seen from the front)
GRID = [
    ["egg_chair_leather", "footstool_leather", "lounge_chair_velvet", "wishbone_chair", "sideboard_tambour"],
    ["pendant_tiered", "mushroom_lamp_cream", "vase_glass", "relief_panel", "cushions_velvet"],
    ["coffee_table_pedestal", "wall_clock_brass", "mirror_pebble", "swan_chair_velvet", "nesting_tables"],
]
ROW_Z = [0.74, 0.36]           # a part whose middle is above the first is the top row, and so on
COL_X = [-0.585, -0.21, 0.17, 0.555]
WALL = {"relief_panel", "wall_clock_brass", "mirror_pebble"}
GLOW = {"pendant_tiered", "mushroom_lamp_cream"}
# cut from the export but not built: two pillows standing upright on the floor by themselves (kiln log)
DROP = {"cushions_velvet"}
# the height in metres, or ("w", width) for a piece sized across (real pieces' sizes: kiln log)
SIZE = {
    "egg_chair_leather": 1.07, "footstool_leather": 0.40, "lounge_chair_velvet": 0.80,
    "wishbone_chair": 0.76, "sideboard_tambour": 0.80,
    "pendant_tiered": 0.62, "mushroom_lamp_cream": 0.50, "vase_glass": 0.36,
    "relief_panel": ("w", 0.80), "cushions_velvet": 0.48,
    "coffee_table_pedestal": 0.44, "wall_clock_brass": ("w", 0.40), "mirror_pebble": 0.95,
    "swan_chair_velvet": 0.80, "nesting_tables": 0.52,
}
# degrees about the up axis: Tripo set these at an angle (the turn that gives the smallest footprint,
# checked by eye in review/views_top.png; the cushions and nesting tables are fanned out on purpose)
YAW = {"egg_chair_leather": -52, "lounge_chair_velvet": -29, "wishbone_chair": 13, "mirror_pebble": -20,
       "swan_chair_velvet": -18}
# depth front to back in metres, squashed to (Tripo made these far deeper than the real thing)
DEPTH = {"sideboard_tambour": 0.46, "mirror_pebble": 0.035}
ROUGH = {"vase_glass": 0.15, "mirror_pebble": 0.25, "egg_chair_leather": 0.55, "footstool_leather": 0.55,
         "wall_clock_brass": 0.4, "pendant_tiered": 0.5}
FACES = 10000
TEX = 1024


def activate(*obs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]


def import_export():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.wm.obj_import(filepath=os.path.join(SRC, "base.obj"))
    ob = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]
    ob.data.transform(ob.matrix_world)
    ob.matrix_world = Matrix()
    m = bpy.data.materials.new("tripo_src")
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    col = nt.nodes.new("ShaderNodeTexImage")
    col.image = bpy.data.images.load(os.path.join(SRC, "texture_diffuse.png"))
    nt.links.new(col.outputs["Color"], bsdf.inputs["Base Color"])
    nt_img = nt.nodes.new("ShaderNodeTexImage")
    nt_img.image = bpy.data.images.load(os.path.join(SRC, "texture_normal.png"))
    nt_img.image.colorspace_settings.name = "Non-Color"
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(nt_img.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    em = nt.nodes.new("ShaderNodeTexImage")
    em.image = bpy.data.images.load(os.path.join(SRC, "texture_emissive.png"))
    nt.links.new(em.outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = 1.0
    bsdf.inputs["Metallic"].default_value = 0.0
    ob.data.materials.clear()
    ob.data.materials.append(m)
    print("IMPORTED base.obj: %d faces" % len(ob.data.polygons))
    return ob


def cell_of(c):
    row = 0 if c.z > ROW_Z[0] else (1 if c.z > ROW_Z[1] else 2)
    col = sum(1 for x in COL_X if c.x > x)
    return GRID[row][col]


def split(ob):
    """Each loose part goes to the cell its middle lies in."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.faces.ensure_lookup_table()
    owner = {}
    seen = set()
    for f0 in bm.faces:
        if f0.index in seen:
            continue
        stack, part = [f0], []
        seen.add(f0.index)
        while stack:
            f = stack.pop()
            part.append(f.index)
            for e in f.edges:
                for g in e.link_faces:
                    if g.index not in seen:
                        seen.add(g.index)
                        stack.append(g)
        vs = {v for i in part for v in bm.faces[i].verts}
        lo = Vector([min(v.co[k] for v in vs) for k in range(3)])
        hi = Vector([max(v.co[k] for v in vs) for k in range(3)])
        pid = cell_of((lo + hi) / 2)
        for i in part:
            owner[i] = pid
    bm.free()
    parts = {}
    for pid in [p for row in GRID for p in row]:
        if (ONLY and pid not in ONLY) or pid in DROP:
            continue
        dup = ob.copy()
        dup.data = ob.data.copy()
        dup.name = dup.data.name = pid + "_src"
        bpy.context.scene.collection.objects.link(dup)
        b = bmesh.new()
        b.from_mesh(dup.data)
        b.faces.ensure_lookup_table()
        bmesh.ops.delete(b, geom=[f for f in b.faces if owner[f.index] != pid], context="FACES")
        b.to_mesh(dup.data)
        b.free()
        print("PART %s: %d faces" % (pid, len(dup.data.polygons)))
        parts[pid] = dup
    bpy.data.objects.remove(ob)
    return parts


def stand(ob, pid):
    me = ob.data
    co = [v.co for v in me.vertices]
    c = Vector([(min(p[k] for p in co) + max(p[k] for p in co)) / 2 for k in range(3)])
    me.transform(Matrix.Rotation(math.radians(YAW.get(pid, 0.0)), 4, "Z") @ Matrix.Translation(-c))
    co = [v.co for v in me.vertices]
    lo = Vector([min(c[k] for c in co) for k in range(3)])
    hi = Vector([max(c[k] for c in co) for k in range(3)])
    want = SIZE[pid]
    s = want[1] / (hi.x - lo.x) if isinstance(want, tuple) else want / (hi.z - lo.z)
    back = hi.y if pid in WALL else (lo.y + hi.y) / 2
    me.transform(Matrix.Scale(s, 4) @ Matrix.Translation(Vector((-(lo.x + hi.x) / 2, -back, -lo.z))))
    if pid in DEPTH: # squashed toward the back (a wall piece) or about the middle
        dy = (hi.y - lo.y) * s
        me.transform(Matrix.Diagonal((1, DEPTH[pid] / dy, 1, 1)))
    me.update()
    co = [v.co for v in me.vertices]
    print("PIECE %s: %.2f wide x %.2f deep x %.2f high" % (pid, max(c.x for c in co) - min(c.x for c in co),
                                                         max(c.y for c in co) - min(c.y for c in co), max(c.z for c in co)))


def low_copy(src, pid):
    low = src.copy()
    low.data = src.data.copy()
    bpy.context.scene.collection.objects.link(low)
    low.name = low.data.name = pid
    mod = low.modifiers.new("decimate", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = min(1.0, FACES / max(1, len(src.data.polygons)))
    activate(low)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bm = bmesh.new()
    bm.from_mesh(low.data)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(low.data)
    bm.free()
    for p in low.data.polygons:
        p.use_smooth = True
    print("THINNED %s: %d -> %d triangles" % (pid, len(src.data.polygons), len(low.data.polygons)))
    return low


def bake(src, low, pid):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 1
    co = [v.co for v in src.data.vertices]
    H = max(max(c.z for c in co), max(c.x for c in co) - min(c.x for c in co))
    activate(low)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.004, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    col = bpy.data.images.new(pid + "_color", TEX, TEX, alpha=False)
    nor = bpy.data.images.new(pid + "_normal", TEX, TEX, alpha=False)
    nor.colorspace_settings.name = "Non-Color"
    passes = [(col, "DIFFUSE", {"pass_filter": {"COLOR"}}), (nor, "NORMAL", {"normal_space": "TANGENT"})]
    emi = None
    if pid in GLOW:
        emi = bpy.data.images.new(pid + "_emissive", TEX, TEX, alpha=False)
        passes.append((emi, "EMIT", {}))
    m = bpy.data.materials.new(pid)
    m.use_nodes = True
    low.data.materials.clear()
    low.data.materials.append(m)
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tex = nt.nodes.new("ShaderNodeTexImage")
    ntex = nt.nodes.new("ShaderNodeTexImage")
    ntex.image = nor
    for img, kind, extra in passes:
        tex.image = img
        nt.nodes.active = tex
        activate(low, src)
        bpy.context.view_layer.objects.active = low
        bpy.ops.object.bake(type=kind, use_selected_to_active=True, cage_extrusion=0.01 * H,
                            max_ray_distance=0.03 * H, margin=8, **extra)
    tex.image = col
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(ntex.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    if emi is not None:
        etex = nt.nodes.new("ShaderNodeTexImage")
        etex.image = emi
        nt.links.new(etex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 1.0
    bsdf.inputs["Roughness"].default_value = ROUGH.get(pid, 0.8)
    bsdf.inputs["Metallic"].default_value = 0.0
    os.makedirs(os.path.join(OUT, pid), exist_ok=True)
    for img in [p[0] for p in passes]:
        img.filepath_raw = os.path.join(OUT, pid, img.name + ".png")
        img.file_format = "PNG"
        img.save()
    print("BAKED %s %s at %d px" % (pid, "colour, normal and emissive" if emi else "colour and normal", TEX))


def export(low, pid):
    path = os.path.join(PROJECT, "assets", "props", pid + ".glb")
    activate(low)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True,
                              export_image_format="JPEG", export_jpeg_quality=92,
                              export_draco_mesh_compression_enable=False)
    print("EXPORTED %s: %d triangles -> %s" % (pid, len(low.data.polygons), os.path.relpath(path, PROJECT)))


def render(lows):
    sc = bpy.context.scene
    for i, low in enumerate(lows):
        low.location = ((i % 5) * 2.0, (i // 5) * 2.2, 0)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.data.lens = 40
    cam.location = (4.0, -9.5, 6.5)
    cam.rotation_euler = (math.radians(58), 0, 0)
    sc.camera = cam
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.5
    sun.rotation_euler = (math.radians(45), 0, math.radians(-30))
    sc.collection.objects.link(sun)
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.75, 0.76, 0.78, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9
    sc.world = world
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 24
    sc.render.resolution_x, sc.render.resolution_y = 1600, 1000
    os.makedirs(os.path.join(HERE, "review"), exist_ok=True)
    sc.render.filepath = os.path.join(HERE, "review", "lineup.png")
    bpy.ops.render.render(write_still=True)
    print("RENDERED review/lineup.png")


def main():
    srcs = split(import_export())
    lows = []
    for pid, src in srcs.items():
        stand(src, pid)
        low = low_copy(src, pid)
        bake(src, low, pid)
        export(low, pid)
        lows.append(low)
    for src in srcs.values():
        bpy.data.objects.remove(src)
    if RENDER:
        render(lows)


main()
