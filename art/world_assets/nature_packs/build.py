"""Trees, palms, cactuses and the treasure chest from three Tripo exports, one game model each.

    Blender --background --factory-startup --python-exit-code 1 --python art/world_assets/nature_packs/build.py -- \
        desert <folder> closed <folder> open <folder> maple_hq <folder> oak_hq <folder> fir_hq <folder> [--render] [--only id,id]

Alex (2026-12-01) sent three Tripo exports (each a base.obj with its diffuse and normal maps, from zips in his
Downloads, not the repo), every one a few models standing in a grid:
  desert  two coconut palms and four cactuses (a saguaro, a prickly pear, a barrel and an organ-pipe clump)
  closed  a weeping willow, a red maple and a treasure chest, shut
  open    the same chest with its lid up, an oak, a fir and a slim young tree
Later the same day he sent "higher quality models" of the red maple, the oak and the fir, one model to an
export (maple_hq, oak_hq, fir_hq): those three are built from them, at HQ triangles. Any pack may be left out. Copied from art/world_assets/fun_decor/build.py (the same steps):
  1. imports the export and gives it Tripo's colour and normal maps;
  2. sorts its loose parts into the grid's cells by where each part's middle lies (PACKS);
  3. stands each on the ground facing +Z (Blender -Y), scaled to SIZE. A plant's origin is under the FOOT
     of its trunk (the game blocks the walking grid round a tree's origin, and a leaning palm's box
     middle is beside its trunk); a chest's is under the middle of its box, and both chests are scaled
     by the box's width, so the open one is the shut one with its lid up;
  4. sinks it SINK of its height (more for the two that stand on a thick mat), so Tripo's little disc of ground under each plant lies in the ground
     and only its pebbles and tufts show (realism pass: a tan disc on grass reads as a toy's base);
  5. thins a copy to FACES triangles, unwraps it and bakes Tripo's colour and normal detail onto it at TEX;
  6. exports assets/props/<id>.glb, one mesh and one material (never Draco: Godot can't read it).
--render saves review/<pack>.png, the pieces as the game will have them.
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
RENDER = "--render" in argv
ONLY = argv[argv.index("--only") + 1].split(",") if "--only" in argv else None
OUT = os.path.join(HERE, "out")

# rows top to bottom as the sheet reads, left to right; row_z and col_x are the lines between cells
PACKS = {
    "desert": {"grid": [["tree_palm", "tree_palm_small", "cactus_saguaro"],
                        ["cactus_prickly", "cactus_barrel", "cactus_organ"]],
               "row_z": [0.645], "col_x": [-0.252, 0.375]},
    "closed": {"grid": [["tree_willow", "_maple_red_first", "chest_closed"]],
               "row_z": [], "col_x": [-0.295, 0.453]},
    "open": {"grid": [["chest_open", "_oak_first"], ["_fir_first", "tree_sapling"]],
             "row_z": [0.807], "col_x": [-0.027]},
    # one model to an export, at full detail: they replace the three first tries above (ids starting
    # "_" are cut from their sheet but not built)
    "maple_hq": {"grid": [["tree_maple_red"]], "row_z": [], "col_x": []},
    "oak_hq": {"grid": [["tree_oak"]], "row_z": [], "col_x": []},
    "fir_hq": {"grid": [["tree_fir"]], "row_z": [], "col_x": []},
}
# the height in metres, or ("w", width) for a piece sized across
SIZE = {
    "tree_palm": 6.2, "tree_palm_small": 3.8, "cactus_saguaro": 3.0, "cactus_prickly": 1.5,
    "cactus_barrel": 0.75, "cactus_organ": 2.6, "tree_willow": 6.6, "tree_maple_red": 6.6,
    "tree_oak": 7.4, "tree_fir": 7.6, "tree_sapling": 5.6,
    "chest_closed": ("w", 0.86), "chest_open": ("w", 0.86),
}
CHESTS = {"chest_closed", "chest_open"}
# of the height: how far a plant is sunk, so the disc of ground under it goes into the ground. The
# willow and the red maple stand on thick mats (the maple's bright red) and go deeper
SINK = {"": 0.012, "tree_maple_red": 0.03, "tree_willow": 0.034, "tree_oak": 0.022, "tree_fir": 0.022, "tree_sapling": 0.018}
# The three trees that have an export to themselves. Each is one closed surface with thousands of
# holes between its leaves (the maple about 5,000, the oak 2,000, the fir 400), and thinning can't
# close a hole: under these counts the trunk collapses first and the leaves turn to shards.
HQ = {"tree_maple_red": 120000, "tree_oak": 80000, "tree_fir": 40000}
FACES = {"tree_": 8000, "tree_palm": 6000, "cactus_": 4000, "chest_": 5000}
FACES.update(HQ)
if "--faces" in argv:   # to try another budget: --faces tree_oak=30000,tree_fir=16000
    for _kv in argv[argv.index("--faces") + 1].split(","):
        FACES[_kv.split("=")[0]] = int(_kv.split("=")[1])
TEX = {"tree_": 2048, "cactus_": 1024, "chest_": 1024}
ROUGH = {"chest_": 0.6}


def by_prefix(table, pid, default):
    best = ""
    for k in table:
        if pid.startswith(k) and len(k) > len(best):
            best = k
    return table[best] if best else default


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


def split(ob, pack):
    """Each loose part goes to the cell its middle lies in."""
    grid, row_z, col_x = pack["grid"], pack["row_z"], pack["col_x"]

    def cell_of(c):
        return grid[sum(1 for z in row_z if c.z < z)][sum(1 for x in col_x if c.x > x)]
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
    for pid in [p for row in grid for p in row]:
        if (ONLY and pid not in ONLY) or pid.startswith("_"):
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
    want = SIZE[pid]
    h = hi.z - lo.z
    if pid in CHESTS:
        # the box, not the lid: the widest part of the bottom third
        low = [c for c in co if c.z < lo.z + 0.3 * (h if pid == "chest_closed" else h * 0.6)]
        bx0, bx1 = min(c.x for c in low), max(c.x for c in low)
        by0, by1 = min(c.y for c in low), max(c.y for c in low)
        s = want[1] / (bx1 - bx0)
        foot = Vector(((bx0 + bx1) / 2, (by0 + by1) / 2, lo.z))
    else:
        s = want / h
        # the trunk's foot: the middle of what stands in the lowest slice, the disc of ground left out
        band = [c for c in co if lo.z + 0.03 * h < c.z < lo.z + 0.07 * h]
        xs = sorted(c.x for c in band)
        ys = sorted(c.y for c in band)
        foot = Vector(((xs[0] + xs[-1]) / 2, (ys[0] + ys[-1]) / 2, lo.z + SINK.get(pid, SINK[""]) * h))
        mid = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, 0))
        print("FOOT %s: %.2f m from the box's middle" % (pid, (Vector((foot.x, foot.y, 0)) - mid).length * s))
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
    want = by_prefix(FACES, pid, 6000)
    mod = low.modifiers.new("decimate", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = min(1.0, want / max(1, len(src.data.polygons)))
    activate(low)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bm = bmesh.new()
    bm.from_mesh(low.data)
    # what the sinking put under the ground is never seen
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if max(v.co.z for v in f.verts) < -0.002], context="FACES")
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(low.data)
    bm.free()
    for p in low.data.polygons:
        p.use_smooth = True
    print("THINNED %s: %d -> %d triangles" % (pid, len(src.data.polygons), len(low.data.polygons)))
    return low


def keep_texture(src, low, pid):
    """The three single-export trees keep Tripo's own UVs and maps (the thinning carries the UVs
    along): no re-bake. Baked onto a thinned copy their thousands of small leaves blurred, and
    folded leaves came out black."""
    m = src.data.materials[0].copy()
    m.name = pid
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 0.85
    bsdf.inputs["Metallic"].default_value = 0.0
    low.data.materials.clear()
    low.data.materials.append(m)
    print("KEPT %s: Tripo's own texture and UVs" % pid)


def bake(src, low, pid):
    if pid in HQ:
        return keep_texture(src, low, pid)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 1
    tex_px = by_prefix(TEX, pid, 1024)
    co = [v.co for v in src.data.vertices]
    H = max(max(c.z for c in co), max(c.x for c in co) - min(c.x for c in co))
    activate(low)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.003, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    col = bpy.data.images.new(pid + "_color", tex_px, tex_px, alpha=False)
    nor = bpy.data.images.new(pid + "_normal", tex_px, tex_px, alpha=False)
    nor.colorspace_settings.name = "Non-Color"
    m = bpy.data.materials.new(pid)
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
        far = 2.5 if pid in HQ else 1.0  # among loose leaves the thin copy lies further from the source
        bpy.ops.object.bake(type=kind, use_selected_to_active=True, cage_extrusion=0.01 * H * far,
                            max_ray_distance=0.03 * H * far, margin=8, **extra)
    tex.image = col
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(ntex.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Roughness"].default_value = by_prefix(ROUGH, pid, 0.85)
    bsdf.inputs["Metallic"].default_value = 0.0
    os.makedirs(os.path.join(OUT, pid), exist_ok=True)
    for img in (col, nor):
        img.filepath_raw = os.path.join(OUT, pid, img.name + ".png")
        img.file_format = "PNG"
        img.save()
    print("BAKED %s colour and normal at %d px" % (pid, tex_px))


def export(low, pid):
    path = os.path.join(PROJECT, "assets", "props", pid + ".glb")
    activate(low)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True,
                              export_image_format="JPEG", export_jpeg_quality=90,
                              export_draco_mesh_compression_enable=False)
    print("EXPORTED %s: %d triangles -> %s" % (pid, len(low.data.polygons), os.path.relpath(path, PROJECT)))


def render(name, lows):
    """The pack's pieces in a row beside a 1.7 m post (Nora's height), on grass-green ground."""
    sc = bpy.context.scene
    x = 0.0
    extras = []
    tall = 1.0
    for low in lows:
        co = [v.co for v in low.data.vertices]
        w = max(c.x for c in co) - min(c.x for c in co)
        low.location = (x - min(c.x for c in co), 0, 0)
        x += w + 0.6
        tall = max(tall, max(c.z for c in co))
    bpy.ops.mesh.primitive_cylinder_add(radius=0.18, depth=1.7, location=(-0.8, 0, 0.85))
    extras.append(bpy.context.active_object)
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, 0))
    g = bpy.context.active_object
    gm = bpy.data.materials.new("ground")
    gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.42, 0.36, 0.2, 1) if name == "desert" else (0.12, 0.2, 0.06, 1)
    g.data.materials.append(gm)
    extras.append(g)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.data.lens = 50
    span = max(x + 1.5, tall * 1.9)
    dist = span * 50 / 36 * 1.02
    cam.location = ((x - 1.4) / 2, -dist * math.cos(math.radians(14)), tall * 0.5 + dist * math.sin(math.radians(14)))
    cam.rotation_euler = (math.radians(90 - 14), 0, 0)
    sc.camera = cam
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.5
    sun.rotation_euler = (math.radians(45), 0, math.radians(-30))
    sc.collection.objects.link(sun)
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.75, 0.8, 0.9, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9
    sc.world = world
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 24
    sc.render.resolution_x, sc.render.resolution_y = 1800, 1000
    os.makedirs(os.path.join(HERE, "review"), exist_ok=True)
    sc.render.filepath = os.path.join(HERE, "review", name + ".png")
    bpy.ops.render.render(write_still=True)
    print("RENDERED review/%s.png" % name)
    for o in extras + [cam, sun]:
        bpy.data.objects.remove(o)
    for low in lows:
        bpy.data.objects.remove(low)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for name, pack in PACKS.items():
        if name not in argv:
            continue
        if ONLY and not any(p in ONLY for row in pack["grid"] for p in row):
            continue
        srcs = split(import_export(os.path.abspath(argv[argv.index(name) + 1])), pack)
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
            render(name, lows)


main()
