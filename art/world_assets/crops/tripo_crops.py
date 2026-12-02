"""The eight crops of 2026-12-01 as they stand ripe in a bed, from Alex's Tripo export of the ChatGPT
sheet ref/new_crops.jpg (2026-12-02; a base.obj with its maps, from a zip in his Downloads, not the repo).

    Blender --background --factory-startup --python-exit-code 1 --python art/world_assets/crops/tripo_crops.py -- <folder with base.obj> [--render] [--only id,id]

The export is eight plants in a 4 x 2 grid, each on a mound of soil. Steps copied from
art/world_assets/nature_packs/build.py:
  1. imports the export with Tripo's colour and normal maps;
  2. sorts its loose parts into the grid's cells by where each part's middle lies;
  3. stands each plant on the ground, HEIGHT tall, sunk SINK of its height so most of Tripo's mound
     of soil is in the bed's own soil (realism pass: a mound a plant on a tilled bed reads as a toy's base);
  4. thins a copy so that a whole plot of them stays near 12k triangles, unwraps it and bakes
     Tripo's colour and normal detail onto it at 1024 px;
  5. sets COUNT copies out on the 1 x 1 m plot (dirt_plot: furrows along Y at x = -0.283, 0, 0.283),
     each turned a little and sized a little differently (never turned round: the backs are plain), joins them and exports assets/props/crop_<id>_3.glb.
Only the ripe stage is made: scripts/plot.gd shows the turnip's seedlings and young leaves for stages
0 and 1 and this model at PART_GROWN of its size for stage 2.
"""
import math
import os
import random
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

GRID = [["carrot", "potato", "cabbage", "tomato"], ["corn", "strawberry", "ember_pepper", "honey_melon"]]
ROW_Z = [0.62]
COL_X = [-0.49, -0.03, 0.45]
HEIGHT = {"carrot": 0.36, "potato": 0.42, "cabbage": 0.32, "tomato": 0.66, "corn": 0.82, "strawberry": 0.3,
          "ember_pepper": 0.5, "honey_melon": 0.6}
SINK = {"carrot": 0.09, "potato": 0.07, "cabbage": 0.1, "tomato": 0.1, "corn": 0.1, "strawberry": 0.13,
        "ember_pepper": 0.11, "honey_melon": 0.09}
# where the copies stand on the plot (x, y); the rows are the bed's three ridges
R = 0.283
SPOTS = {
    "carrot": [(-R, -0.22), (-R, 0.22), (0, -0.25), (0, 0.2), (R, -0.2), (R, 0.24)],
    "potato": [(-0.2, -0.21), (0.21, -0.2), (-0.21, 0.22), (0.2, 0.2)],
    "cabbage": [(-0.21, -0.21), (0.21, -0.2), (-0.2, 0.22), (0.22, 0.21)],
    "tomato": [(-0.2, 0.0), (0.21, 0.02)],
    "corn": [(-0.2, -0.2), (0.2, -0.21), (-0.2, 0.21), (0.21, 0.2)],
    "strawberry": [(-R, -0.22), (-R, 0.22), (0, -0.24), (0, 0.22), (R, -0.21), (R, 0.23)],
    "ember_pepper": [(-0.2, -0.2), (0.2, -0.21), (-0.21, 0.2), (0.2, 0.21)],
    "honey_melon": [(0.0, 0.0)],
}
PLOT_TRIS = 12000


def ground(x):
    """Height of the plot's furrows (build.py's ground())."""
    u = (x + 0.425) / 0.85
    if u <= 0 or u >= 1:
        return 0.0
    w = (u * 3) % 1.0
    return 0.085 * max(0.0, math.sin(math.pi * w)) ** 0.7 - 0.005


def activate(*obs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]


def import_export(src):
    bpy.ops.wm.obj_import(filepath=os.path.join(src, "base.obj"))
    ob = bpy.context.selected_objects[0]
    ob.data.transform(ob.matrix_world)
    ob.matrix_world = Matrix()
    m = bpy.data.materials.new("tripo_src")
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    col = nt.nodes.new("ShaderNodeTexImage")
    col.image = bpy.data.images.load(os.path.join(src, "texture_diffuse.png"))
    nt.links.new(col.outputs["Color"], bsdf.inputs["Base Color"])
    nrm_path = os.path.join(src, "texture_normal.png")
    if os.path.exists(nrm_path):
        nt_img = nt.nodes.new("ShaderNodeTexImage")
        nt_img.image = bpy.data.images.load(nrm_path)
        nt_img.image.colorspace_settings.name = "Non-Color"
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(nt_img.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Metallic"].default_value = 0.0
    ob.data.materials.clear()
    ob.data.materials.append(m)
    print("IMPORTED %s: %d faces" % (src, len(ob.data.polygons)))
    return ob


def split(ob):
    def cell_of(c):
        return GRID[sum(1 for z in ROW_Z if c.z < z)][sum(1 for x in COL_X if c.x > x)]
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.faces.ensure_lookup_table()
    owner, seen = {}, set()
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
        if ONLY and pid not in ONLY:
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
    lo = Vector([min(c[k] for c in co) for k in range(3)])
    hi = Vector([max(c[k] for c in co) for k in range(3)])
    h = hi.z - lo.z
    s = HEIGHT[pid] / h
    # the stem's foot: the middle of what stands a little above the mound
    band = [c for c in co if lo.z + 0.2 * h < c.z < lo.z + 0.3 * h]
    xs, ys = sorted(c.x for c in band), sorted(c.y for c in band)
    foot = Vector(((xs[0] + xs[-1]) / 2, (ys[0] + ys[-1]) / 2, lo.z + SINK[pid] * h))
    if pid in ("honey_melon", "cabbage"):  # they sprawl: the box's middle
        foot.x, foot.y = (lo.x + hi.x) / 2, (lo.y + hi.y) / 2
    me.transform(Matrix.Scale(s, 4) @ Matrix.Translation(-foot))
    me.update()
    co = [v.co for v in me.vertices]
    print("PIECE %s: %.2f wide x %.2f deep x %.2f high" % (pid, max(c.x for c in co) - min(c.x for c in co),
                                                         max(c.y for c in co) - min(c.y for c in co), max(c.z for c in co)))


def low_copy(src, pid):
    low = src.copy()
    low.data = src.data.copy()
    bpy.context.scene.collection.objects.link(low)
    low.name = low.data.name = pid
    want = PLOT_TRIS // len(SPOTS[pid])
    mod = low.modifiers.new("decimate", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = min(1.0, want / max(1, len(src.data.polygons)))
    activate(low)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bm = bmesh.new()
    bm.from_mesh(low.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if max(v.co.z for v in f.verts) < -0.004], context="FACES")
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
    tex_px = 1024
    H = HEIGHT[pid]
    activate(low)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.003, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    col = bpy.data.images.new("crop_%s_color" % pid, tex_px, tex_px, alpha=False)
    nor = bpy.data.images.new("crop_%s_normal" % pid, tex_px, tex_px, alpha=False)
    nor.colorspace_settings.name = "Non-Color"
    m = bpy.data.materials.new("crop_" + pid)
    m.use_nodes = True
    low.data.materials.clear()
    low.data.materials.append(m)
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tex = nt.nodes.new("ShaderNodeTexImage")
    ntex = nt.nodes.new("ShaderNodeTexImage")
    ntex.image = nor
    for img, kind, extra in ((col, "DIFFUSE", {"pass_filter": {"COLOR"}}), (nor, "NORMAL", {"normal_space": "TANGENT"})):
        tex.image = img
        nt.nodes.active = tex
        activate(low, src)
        bpy.context.view_layer.objects.active = low
        bpy.ops.object.bake(type=kind, use_selected_to_active=True, cage_extrusion=0.012 * H,
                            max_ray_distance=0.04 * H, margin=8, **extra)
    tex.image = col
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(ntex.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Roughness"].default_value = 0.7
    bsdf.inputs["Metallic"].default_value = 0.0
    os.makedirs(os.path.join(OUT, "tripo", pid), exist_ok=True)
    for img in (col, nor):
        img.filepath_raw = os.path.join(OUT, "tripo", pid, img.name + ".png")
        img.file_format = "PNG"
        img.save()
    print("BAKED %s colour and normal at %d px" % (pid, tex_px))


def lay_out(low, pid):
    """COUNT copies on the plot, joined into one mesh named for the game's file."""
    rng = random.Random(sum(ord(c) for c in pid))
    copies = []
    for (x, y) in SPOTS[pid]:
        c = low.copy()
        c.data = low.data.copy()
        bpy.context.scene.collection.objects.link(c)
        s = rng.uniform(0.88, 1.08)
        # Tripo's plants are made to be seen from the front: their backs are plain, so none is turned round
        yaw = rng.uniform(-25, 25)
        z = ground(x) - 0.004 if pid != "honey_melon" else 0.02
        c.matrix_world = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Scale(s, 4)
        copies.append(c)
    activate(*copies)
    bpy.ops.object.join()
    j = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    j.name = j.data.name = "crop_%s_3" % pid
    bpy.data.objects.remove(low)
    return j


def export(ob, pid):
    path = os.path.join(PROJECT, "assets", "props", "crop_%s_3.glb" % pid)
    activate(ob)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True,
                              export_image_format="JPEG", export_jpeg_quality=90,
                              export_draco_mesh_compression_enable=False)
    co = [v.co for v in ob.data.vertices]
    print("EXPORTED %s: %d triangles, %.2f x %.2f x %.2f m -> %s" % (pid, len(ob.data.polygons),
          max(c.x for c in co) - min(c.x for c in co), max(c.y for c in co) - min(c.y for c in co), max(c.z for c in co),
          os.path.relpath(path, PROJECT)))


def render(obs):
    """The eight plots in a row of 1 x 1 m soil squares, from the game's kind of angle."""
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 32
    sc.render.resolution_x, sc.render.resolution_y = 2000, 1100
    sc.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.8, 0.85, 0.92, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.7
    soil = bpy.data.materials.new("soil")
    soil.use_nodes = True
    soil.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.13, 0.07, 0.035, 1)
    grass = bpy.data.materials.new("grass")
    grass.use_nodes = True
    grass.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.2, 0.33, 0.1, 1)
    bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, -0.03))
    bpy.context.object.data.materials.append(grass)
    for i, ob in enumerate(obs):
        x, y = (i % 4) * 1.25 - 1.875, -(i // 4) * 1.4 + 0.7
        ob.location = (x, y, 0)
        bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, -0.02), scale=(1, 1, 0.04))
        bpy.context.object.data.materials.append(soil)
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 3.0
    so = bpy.data.objects.new("sun", sun)
    so.rotation_euler = (math.radians(50), 0, math.radians(-30))
    sc.collection.objects.link(so)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.lens = 45
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.location = (0, -5.2, 4.2)
    cam.rotation_euler = (Vector((0, -0.1, 0.2)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    os.makedirs(os.path.join(HERE, "renders"), exist_ok=True)
    sc.render.filepath = os.path.join(HERE, "renders", "tripo_crops.png")
    bpy.ops.render.render(write_still=True)
    for ob in obs:
        ob.location = (0, 0, 0)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    srcs = split(import_export(SRC))
    done = []
    for pid, src in srcs.items():
        stand(src, pid)
        low = low_copy(src, pid)
        bake(src, low, pid)
        j = lay_out(low, pid)
        export(j, pid)
        done.append(j)
    for src in srcs.values():
        bpy.data.objects.remove(src)
    if RENDER:
        render(done)


main()
