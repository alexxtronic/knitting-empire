"""Fifteen fun house pieces from one Tripo export, cut into one game model each.

    Blender --background --factory-startup --python-exit-code 1 --python art/world_assets/fun_decor/build.py -- <folder with base.obj> [--render] [--only id,id]

Alex (2026-12-01) sent a Tripo export (base.obj with its diffuse, normal, roughness and metallic maps, from a
zip in his Downloads, not the repo) of fifteen "fun things for around the house" standing in a 5 x 3 grid:
a stereo with tower speakers, an aquarium, a dome lamp, a globe, an espresso machine, a bar cart, a boucle
armchair, an arched bookcase, a record stand, a brass arc lamp, a chess set, a diffuser, a dog bed (dropped: DROP), a
knitting basket and a portable speaker. Copied from art/world_assets/tripo_decor/build.py (the same steps):
  1. imports the export and gives it Tripo's colour and normal maps;
  2. sorts its loose parts into the grid's cells by where each part's middle lies (ROW_Z, COL_X);
  3. stands each on the ground facing +Z (Blender -Y), origin under the middle, scaled to SIZE (metres: the
     height, or for "w" the width);
  4. thins a copy to FACES triangles, unwraps it and bakes Tripo's colour and normal detail onto it at TEX;
  5. exports assets/props/<id>.glb (never Draco: Godot can't read it).
--render saves review/lineup.png, the fifteen as the game will have them.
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

# rows top to bottom (as the sheet reads), five pieces each, left to right
GRID = [
    ["stereo_set", "aquarium", "dome_lamp", "desk_globe", "espresso_machine"],
    ["bar_cart", "boucle_chair", "arch_bookcase", "record_stand", "arc_lamp_brass"],
    ["chess_set", "aroma_diffuser", "dog_bed", "knit_basket", "retro_speaker"],
]
ROW_Z = [0.73, 0.33]           # a part whose middle is above the first is the top row, and so on
COL_X = [-0.56, -0.18, 0.22, 0.61]
# cut with the rest but not built: the dog bed has a sleeping retriever statue fused into it (realism pass)
DROP = {"dog_bed"}
RUGS = set()
WALL = set()
# the height in metres, or ("w", width) for a piece sized across
SIZE = {
    "stereo_set": 1.05, "aquarium": 0.95, "dome_lamp": 0.55, "desk_globe": 0.6, "espresso_machine": 0.42,
    "bar_cart": 1.0, "boucle_chair": 0.78, "arch_bookcase": 1.75, "record_stand": ("w", 0.85),
    "arc_lamp_brass": 1.95, "chess_set": ("w", 0.48), "aroma_diffuser": 0.22, "dog_bed": ("w", 0.85),
    "knit_basket": ("w", 0.55), "retro_speaker": 0.32,
}
RUG_THICK = {}
LEAN = {}
LEVEL = {"chess_set"}      # Tripo tilted the board about 20 degrees: its plane is turned flat
# depth front to back in metres, squashed to (Tripo made these far deeper than the real thing)
DEPTH = {"stereo_set": 0.5, "arch_bookcase": 0.42, "bar_cart": 0.55}
SHINY = {"desk_globe": 0.4, "espresso_machine": 0.4, "aquarium": 0.25, "arc_lamp_brass": 0.4, "retro_speaker": 0.5}
FACES = 10000
RUG_FACES = 5000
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
    nrm_path = os.path.join(SRC, "texture_normal.png")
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


def lay_flat(me):
    """Turn a rug's thinnest direction up (its face up, not down) and its longest along x."""
    co = [v.co.copy() for v in me.vertices]
    c = sum(co, Vector()) / len(co)
    cov = [[0.0] * 3 for _ in range(3)]
    for p in co:
        d = p - c
        for i in range(3):
            for j in range(3):
                cov[i][j] += d[i] * d[j]
    # power iteration for the axes, largest first
    axes = []
    m = [row[:] for row in cov]
    for _ in range(2):
        v = Vector((0.3, 0.5, 0.8))
        for _i in range(200):
            v = Vector([sum(m[i][j] * v[j] for j in range(3)) for i in range(3)]).normalized()
        lam = sum(v[i] * sum(m[i][j] * v[j] for j in range(3)) for i in range(3))
        axes.append(v)
        for i in range(3):
            for j in range(3):
                m[i][j] -= lam * v[i] * v[j]
    long_ax = axes[0]
    up = axes[0].cross(axes[1]).normalized()
    if up.dot(Vector((0, -1, 1))) < 0: # the side that faced the camera and the sky is the top
        up = -up
    side = up.cross(long_ax).normalized()
    rot = Matrix((long_ax, side, up)).to_4x4() # rows: world x, y, z in the rug's own directions
    me.transform(rot @ Matrix.Translation(-c))


def axes_of(me):
    """The mesh's middle and its two longest directions (power iteration on the spread)."""
    co = [v.co.copy() for v in me.vertices]
    c = sum(co, Vector()) / len(co)
    m = [[sum((p - c)[i] * (p - c)[j] for p in co) for j in range(3)] for i in range(3)]
    axes = []
    for _ in range(2):
        v = Vector((0.3, 0.5, 0.8))
        for _i in range(200):
            v = Vector([sum(m[i][j] * v[j] for j in range(3)) for i in range(3)]).normalized()
        lam = sum(v[i] * sum(m[i][j] * v[j] for j in range(3)) for i in range(3))
        axes.append(v)
        for i in range(3):
            for j in range(3):
                m[i][j] -= lam * v[i] * v[j]
    return c, axes[0], axes[1]


def stand_up(me, lean):
    """A leaning panel (the mirror): its longest direction up, its face to the front, leaning back by lean."""
    c, lng, wid = axes_of(me)
    if lng.z < 0:
        lng = -lng
    nrm = lng.cross(wid).normalized()
    if nrm.y > 0: # the face looks at the front (-y)
        nrm = -nrm
    wid = nrm.cross(lng).normalized()
    a = math.radians(lean)
    up = Vector((0, math.sin(a), math.cos(a)))
    front = Vector((0, -math.cos(a), math.sin(a)))
    S = Matrix((wid, nrm, lng))
    T = Matrix((front.cross(up), front, up))
    me.transform((T.transposed() @ S).to_4x4() @ Matrix.Translation(-c))


def level(me):
    """Turn a board flat by its underside: the area-weighted normal of the faces looking down becomes -z."""
    for _ in range(3): # again, now that "looking down" is nearer the truth
        acc = Vector()
        for p in me.polygons:
            if p.normal.z < -0.6:
                acc += p.normal * p.area
        q = (-acc.normalized()).rotation_difference(Vector((0, 0, 1)))
        c = sum((v.co for v in me.vertices), Vector()) / len(me.vertices)
        me.transform(q.to_matrix().to_4x4() @ Matrix.Translation(-c))
        me.update()
    print("LEVELLED by %.1f degrees on the last pass" % math.degrees(q.angle))


def flat_mat(name, rgb, rough=0.5, metal=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m


def turntable(ob):
    """Tripo's record player came out a crumpled grey lid: cut what stands on the cabinet between the
    speakers and set a turntable there instead (walnut plinth, black platter, record, label, tonearm)."""
    me = ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    cab = [f.calc_center_median() for f in bm.faces if abs(f.calc_center_median().x) < 0.3 and 0.45 < f.calc_center_median().z < 0.62]
    top = max(c.z for c in cab)
    y0, y1 = min(c.y for c in cab), max(c.y for c in cab)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if -0.37 < f.calc_center_median().x < 0.42 and f.calc_center_median().z > top + 0.01], context="FACES")
    bm.to_mesh(me)
    bm.free()
    cx, cy = 0.02, (y0 + y1) / 2
    parts = []

    def add(prim, mat, loc, **kw):
        getattr(bpy.ops.mesh, prim)(location=loc, **kw)
        o = bpy.context.active_object
        o.data.materials.append(mat)
        parts.append(o)
        return o
    walnut = flat_mat("tt_walnut", (0.16, 0.08, 0.04), 0.45)
    black = flat_mat("tt_black", (0.02, 0.02, 0.02), 0.35)
    vinyl = flat_mat("tt_vinyl", (0.01, 0.01, 0.012), 0.25)
    label = flat_mat("tt_label", (0.62, 0.12, 0.08), 0.6)
    steel = flat_mat("tt_steel", (0.75, 0.75, 0.76), 0.25, 1.0)
    pl = add("primitive_cube_add", walnut, (cx, cy, top + 0.04), size=1)
    pl.scale = (0.46, min(0.36, y1 - y0 - 0.02), 0.08)
    add("primitive_cylinder_add", black, (cx - 0.05, cy, top + 0.088), radius=0.15, depth=0.016, vertices=48)
    add("primitive_cylinder_add", vinyl, (cx - 0.05, cy, top + 0.098), radius=0.148, depth=0.004, vertices=48)
    add("primitive_cylinder_add", label, (cx - 0.05, cy, top + 0.101), radius=0.05, depth=0.003, vertices=32)
    add("primitive_cylinder_add", steel, (cx + 0.17, cy + 0.11, top + 0.1), radius=0.018, depth=0.04, vertices=16)
    arm = add("primitive_cylinder_add", steel, (cx + 0.10, cy + 0.03, top + 0.118), radius=0.005, depth=0.22, vertices=12)
    arm.rotation_euler = (math.radians(90), 0, math.radians(-38))
    add("primitive_cube_add", black, (cx + 0.035, cy - 0.04, top + 0.112), size=1).scale = (0.03, 0.02, 0.012)
    for o in parts:
        o.select_set(True)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.join()
    print("TURNTABLE on the cabinet at %.2f m" % top)


def stand(ob, pid):
    me = ob.data
    if pid in LEVEL:
        level(me)
    if pid in RUGS:
        lay_flat(me)
    if pid in LEAN:
        stand_up(me, LEAN[pid])
    co = [v.co for v in me.vertices]
    lo = Vector([min(c[k] for c in co) for k in range(3)])
    hi = Vector([max(c[k] for c in co) for k in range(3)])
    want = SIZE[pid]
    s = want[1] / (hi.x - lo.x) if isinstance(want, tuple) else want / (hi.z - lo.z)
    back = hi.y if pid in WALL else (lo.y + hi.y) / 2
    me.transform(Matrix.Scale(s, 4) @ Matrix.Translation(Vector((-(lo.x + hi.x) / 2, -back, -lo.z))))
    if pid in DEPTH:
        dy = max(v.co.y for v in me.vertices) - min(v.co.y for v in me.vertices)
        me.transform(Matrix.Diagonal((1, DEPTH[pid] / dy, 1, 1)))
    if pid in RUG_THICK:
        hz = max(v.co.z for v in me.vertices)
        me.transform(Matrix.Diagonal((1, 1, RUG_THICK[pid] / hz, 1)))
    me.update()
    co = [v.co for v in me.vertices]
    print("PIECE %s: %.2f wide x %.2f deep x %.2f high" % (pid, max(c.x for c in co) - min(c.x for c in co),
                                                         max(c.y for c in co) - min(c.y for c in co), max(c.z for c in co)))


def low_copy(src, pid):
    low = src.copy()
    low.data = src.data.copy()
    bpy.context.scene.collection.objects.link(low)
    low.name = low.data.name = pid
    want = RUG_FACES if pid in RUGS else FACES
    mod = low.modifiers.new("decimate", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = min(1.0, want / max(1, len(src.data.polygons)))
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
        bpy.ops.object.bake(type=kind, use_selected_to_active=True, cage_extrusion=0.01 * H,
                            max_ray_distance=0.03 * H, margin=8, **extra)
    tex.image = col
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(ntex.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Roughness"].default_value = SHINY.get(pid, 0.8)
    bsdf.inputs["Metallic"].default_value = 0.0
    os.makedirs(os.path.join(OUT, pid), exist_ok=True)
    for img in (col, nor):
        img.filepath_raw = os.path.join(OUT, pid, img.name + ".png")
        img.file_format = "PNG"
        img.save()
    print("BAKED %s colour and normal at %d px" % (pid, TEX))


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
    parts = import_export()
    srcs = split(parts)
    lows = []
    for pid, src in srcs.items():
        stand(src, pid)
        if pid == "stereo_set":
            turntable(src)
        low = low_copy(src, pid)
        bake(src, low, pid)
        export(low, pid)
        lows.append(low)
    for src in srcs.values():
        bpy.data.objects.remove(src)
    if RENDER:
        render(lows)


main()
