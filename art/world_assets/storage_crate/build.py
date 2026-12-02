"""The storage crate that stands outside Nora's house by the door (scripts/food.gd), after the
ChatGPT reference ref/crate.jpg (2026-12-02): a chunky honey-orange produce chest, three wide boards
a side with gaps, a stout post outside each corner with dome-headed bolts, a thick three-plank lid
propped open on two iron stays with iron bands and a ring hasp, a rope handle through iron eyes at
each end, and the food showing inside (turnips, carrots, a pumpkin, tomatoes).

    Blender --background --factory-startup --python-exit-code 1 --python art/world_assets/storage_crate/build.py
    ... -- review   also renders review/hero.png, back.png, top.png, game.png and clay.png (Cycles, CPU)

Front is -Y, the origin at the centre of the base on the ground, 1 unit = 1 m. Writes
out/storage_crate.glb and copies it to assets/props/. The kiln log is storage_crate_log.md.
"""
import math
import os
import random
import shutil
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
WA = os.path.dirname(HERE)
sys.path.insert(0, WA)
import kelib as K  # noqa: E402
import craftlib as CL  # noqa: E402

TEX = os.path.join(HERE, "tex")
PROPS = os.path.join(K.PROJECT, "assets", "props")
NAME = "storage_crate"
L, D = 1.0, 0.62  # the body, x by y
FOOT = 0.05  # the posts lift the floor this far off the ground
BODY = 0.5  # the boarded sides' height
T = 0.03  # board thickness
POST = 0.095
OPEN = 52.0  # how far the lid stands open, degrees


def wood(name, seed, base, light, dark, knots=1, rough=0.75, strength=1.1):
    i, n = CL.plank_maps(name, TEX, base=base, light=light, dark=dark, seams=0, seed=seed, knots=knots)
    return K.textured(name, i, rough=rough, normal=n, normal_strength=strength)


def made(before):
    return [o for o in bpy.data.objects if o not in before]


def move(obs, m):
    bpy.context.view_layer.update()
    for o in obs:
        o.matrix_world = m @ o.matrix_world
    bpy.context.view_layer.update()


def veg(mats):
    """The food inside, the bag icons' own vegetables (item_icons/make_icons.py) and the crops'."""
    path = os.path.join(WA, "item_icons", "make_icons.py")
    ns = {"__file__": path, "__name__": "borrowed"}
    exec(compile(open(path).read().split("VEG = {")[0], path, "exec"), ns)
    bed = FOOT + BODY - 0.1  # the pile's top: what lies under it can't be seen

    def put(fn, loc, rot=(0, 0, 0), scale=1.0):
        before = set(bpy.data.objects)
        fn()
        m = Matrix.Translation(Vector(loc)) @ Matrix.Rotation(math.radians(rot[2]), 4, "Z") @ Matrix.Rotation(
            math.radians(rot[1]), 4, "Y") @ Matrix.Rotation(math.radians(rot[0]), 4, "X") @ Matrix.Scale(scale, 4)
        move(made(before), m)

    cm = ns["CROPS"]["materials"]()
    rng = random.Random(7)

    def turnip():
        ns["CROPS"]["turnip_bulb"](0.0, 0.0, 0.0, 0.09, cm, rng)
        for k in range(5):
            CL.strap_leaf("tleaf", (0, 0, 0.085), 72 * k + rng.uniform(-14, 14), 0.2 * rng.uniform(0.85, 1.05), 0.065, cm["tleaf"],
                          petiole=0.34, lift=rng.uniform(62, 80), droop=rng.uniform(15, 35), fold=0.3, wave=0.12, lobes=0.16, ns=7,
                          petiole_mat=cm["tstalk"], petiole_r=0.007)

    def pumpkin():
        ns["CROPS"]["pumpkin_fruit"](0.0, 0.0, 0.16, 0.22, cm["pumpkin"], cm, rng, stem=1.0, hook_yaw=200)

    # left: turnips leaning on each other, leaves up; middle: carrots lying tips forward;
    # right: the pumpkin at the back with tomatoes in front of it
    put(turnip, (-0.34, 0.1, bed + 0.1), rot=(14, -8, 0))
    put(turnip, (-0.2, -0.02, bed + 0.09), rot=(-22, 12, 40))
    put(turnip, (-0.37, -0.14, bed + 0.08), rot=(-30, -18, 100), scale=0.9)
    put(turnip, (-0.21, -0.19, bed + 0.07), rot=(-40, 10, 200), scale=0.8)
    for k, (x, yaw) in enumerate(((-0.07, -14), (0.0, 2), (0.06, 16), (-0.02, -4))):
        put(ns["carrot"], (x, -0.2 + 0.02 * (k == 3), bed + 0.03 + 0.03 * (k == 3)), rot=(-62, 0, yaw), scale=1.35)
    put(pumpkin, (0.28, 0.08, bed - 0.03))
    for x, y, z in ((0.14, -0.13, 0), (0.26, -0.18, 0), (0.38, -0.14, 0), (0.2, -0.05, 0.01), (0.31, -0.11, 0.07), (0.08, 0.1, 0)):
        put(ns["tomato"], (x, y, bed + z), rot=(rng.uniform(-14, 14), rng.uniform(-14, 14), rng.uniform(0, 360)), scale=0.82)
    # a bed of straw under it all, so no bare floor shows between them
    K.uv_box(K.box("straw", (L - 0.03, D - 0.03, 0.02), (0, 0, bed), mats["straw"], bevel=0.0, seg=1), 2.0)


def build():
    K.reset(NAME)
    os.makedirs(TEX, exist_ok=True)
    slat = wood("crate_board", 211, "#c9792f", "#e59c4e", "#8f4c1c")
    lidw = wood("crate_lid", 223, "#c67227", "#e39447", "#8a4618", knots=2)
    post = wood("crate_post", 229, "#bd6c26", "#dc8d42", "#84421a", knots=0)
    dark = K.plain("crate_inside", "#2a1d14", rough=1.0)
    iron = K.plain("crate_iron", "#4a4a4e", rough=0.5)
    rope = K.plain("crate_rope", "#c99a52", rough=0.95)
    i, n = CL.straw_maps("crate_straw", TEX)
    straw = K.textured("crate_straw", i, rough=0.9, normal=n, normal_strength=0.8)
    top = FOOT + BODY

    # a stout post outside each corner, from the ground to the rim: the feet that keep the boards dry
    px, py = L / 2 + T - POST / 2 + 0.012, D / 2 + T - POST / 2 + 0.012
    for sx in (-1, 1):
        for sy in (-1, 1):
            K.uv_box(K.box("post", (POST, POST, top), (sx * px, sy * py, top / 2), post, bevel=0.012, seg=2), 2.0)
    # three wide boards a side with a gap between them, let in between the posts
    n_slats, gap = 3, 0.03
    h = (BODY - gap * (n_slats - 1)) / n_slats
    for k in range(n_slats):
        z = FOOT + h / 2 + k * (h + gap)
        for sy in (-1, 1):
            K.uv_box(K.box("slat", (L, T, h), (0, sy * (D / 2 + T / 2), z), slat, bevel=0.009, seg=2), 1.5, grain="x")
            for sx in (-1, 1):  # a dome-headed bolt through the post into each board's end
                K.ball("bolt", 0.014, (sx * px, sy * (py + POST / 2 - 0.002), z), iron, scale=(1, 0.5, 1), u=10, v=6)
        for sx in (-1, 1):
            K.uv_box(K.box("slat_end", (T, D, h), (sx * (L / 2 + T / 2), 0, z), slat, bevel=0.009, seg=2), 1.5, grain="y")
    # the floor, and a thin dark lining inside the boards so the gaps show shadow, not daylight
    K.uv_box(K.box("floor", (L, D, T), (0, 0, FOOT + T / 2), slat, bevel=0.004, seg=1), 1.5, grain="x")
    for sy in (-1, 1):
        K.box("inside", (L - 0.004, 0.006, BODY - 0.02), (0, sy * (D / 2 - 0.004), FOOT + BODY / 2), dark, bevel=0.0, seg=1)
    for sx in (-1, 1):
        K.box("inside", (0.006, D - 0.004, BODY - 0.02), (sx * (L / 2 - 0.004), 0, FOOT + BODY / 2), dark, bevel=0.0, seg=1)
    before = set(bpy.data.objects)
    veg({"straw": straw})
    for o in made(before):  # a part of its own, "food": the game hides it while the crate is empty
        o.name = "food"

    # the lid, built shut and then swung open on its hinges: three thick planks the long way, an
    # iron band over each end wrapping the front edge, the hasp and its ring in the middle
    before = set(bpy.data.objects)
    lid_l, lid_d, lid_t = L + 2 * T + 0.07, D + 2 * T + 0.05, 0.05
    y_back = D / 2 + T  # the hinge line
    y0 = y_back - lid_d
    bw = lid_d / 3
    for k in range(3):
        K.uv_box(K.box("lid_board", (lid_l - 0.02 * (k == 1), bw - 0.006, lid_t), (0, y0 + bw * (k + 0.5), top + lid_t / 2), lidw,
                       bevel=0.012, seg=2), 1.3, grain="x")
    lid_top = top + lid_t
    for sx in (-1, 1):
        x = sx * 0.36
        K.box("band", (0.07, lid_d + 0.012, 0.007), (x, y0 + lid_d / 2 - 0.006, lid_top + 0.0035), iron, bevel=0.003, seg=1)
        K.box("band_front", (0.07, 0.007, lid_t + 0.02), (x, y0 - 0.0035, top + lid_t / 2 - 0.006), iron, bevel=0.003, seg=1)
        for dy in (0.06, lid_d * 0.5, lid_d - 0.07):
            K.ball("band_stud", 0.012, (x, y0 + dy, lid_top + 0.007), iron, scale=(1, 1, 0.5), u=10, v=6)
        K.cyl("hinge_pin", 0.014, 0.014, 0.1, (x, y_back + 0.004, top + 0.002), iron, verts=10, rot=(0, 90, 0))
    K.box("hasp_top", (0.075, 0.1, 0.007), (0, y0 + 0.05, lid_top + 0.0035), iron, bevel=0.003, seg=1)
    K.box("hasp_drop", (0.075, 0.007, 0.13), (0, y0 - 0.0035, top - 0.01), iron, bevel=0.003, seg=1)
    K.torus("hasp_ring", 0.026, 0.007, (0, y0 - 0.012, top - 0.085), iron, rot=(90, 0, 0), major=16, minor=6)
    K.ball("hasp_stud", 0.011, (0, y0 + 0.05, lid_top + 0.007), iron, scale=(1, 1, 0.5), u=10, v=6)
    hinge = Vector((0, y_back, top))
    move(made(before), Matrix.Translation(hinge) @ Matrix.Rotation(math.radians(-OPEN), 4, "X") @ Matrix.Translation(-hinge))
    # the hinge leaves down the back board
    for sx in (-1, 1):
        K.box("hinge_back", (0.07, 0.006, 0.12), (sx * 0.36, y_back + 0.003, top - 0.06), iron, bevel=0.003, seg=1)
        K.ball("hinge_stud", 0.011, (sx * 0.36, y_back + 0.006, top - 0.085), iron, scale=(1, 0.5, 1), u=10, v=6)
    # what holds it open: a flat iron stay inside each end, from the rim up to the lid's underside
    a = math.radians(OPEN)
    for sx in (-1, 1):
        x = sx * (L / 2 - 0.02)
        foot = Vector((x, -0.02, top - 0.03))
        r = 0.36  # how far along the lid from the hinge the stay meets it
        head = Vector((x, y_back - r * math.cos(a), top + r * math.sin(a)))
        CL.tube("stay", [foot, head], [0.008, 0.008], iron, sides=6, caps=True)
        K.ball("stay_pin", 0.012, tuple(foot), iron, u=8, v=6)
        K.ball("stay_pin", 0.012, tuple(head), iron, u=8, v=6)

    # a rope handle at each end: through two iron eyes in the middle board, hanging in a loop
    for sx in (-1, 1):
        x0 = sx * (L / 2 + T)
        z0 = FOOT + h / 2 + (h + gap) + 0.04
        pts = []
        for i in range(13):
            t = i / 12.0
            sag = math.sin(math.pi * t)
            pts.append(Vector((x0 + sx * (0.014 + 0.05 * sag), -0.14 + 0.28 * t, z0 - 0.12 * sag)))
        CL.tube("rope", pts, [0.016] * len(pts), rope, sides=8, caps=True, v_scale=14.0)
        for y in (-0.14, 0.14):
            K.torus("rope_eye", 0.024, 0.008, (x0 + sx * 0.004, y, z0), iron, rot=(0, 90, 0), major=14, minor=6)

    out = os.path.join(HERE, "out")
    K.finish(NAME, out, max_tris=20000, parts={"food": ("food", (0, 0, 0))})
    shutil.copy(os.path.join(out, NAME + ".glb"), os.path.join(PROPS, NAME + ".glb"))
    print("COPIED", NAME)


def review():
    """Four small Cycles pictures of the GLB the game gets."""
    out = os.path.join(HERE, "review")
    os.makedirs(out, exist_ok=True)
    for clay in (False, True):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=os.path.join(HERE, "out", NAME + ".glb"))
        sc = bpy.context.scene
        sc.render.engine = "CYCLES"
        sc.cycles.device = "CPU"
        sc.cycles.samples = 48
        sc.render.resolution_x, sc.render.resolution_y = 900, 700
        sc.view_settings.view_transform = "Standard"
        if clay:
            m = bpy.data.materials.new("clay")
            m.use_nodes = True
            m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.6, 0.58, 0.55, 1)
            for o in sc.objects:
                if o.type == "MESH":
                    for s in o.material_slots:
                        s.material = m
        w = bpy.data.worlds.new("w")
        sc.world = w
        w.use_nodes = True
        w.node_tree.nodes["Background"].inputs[0].default_value = (0.8, 0.84, 0.9, 1)
        w.node_tree.nodes["Background"].inputs[1].default_value = 0.6
        bpy.ops.mesh.primitive_plane_add(size=12)
        g = bpy.context.object
        gm = bpy.data.materials.new("ground")
        gm.use_nodes = True
        gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.32, 0.42, 0.2, 1)
        g.data.materials.append(gm)
        sun = bpy.data.lights.new("sun", "SUN")
        sun.energy = 3.2
        sun.angle = math.radians(6)
        so = bpy.data.objects.new("sun", sun)
        so.rotation_euler = (math.radians(52), 0, math.radians(-35))
        sc.collection.objects.link(so)
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        cam.data.lens = 50
        sc.collection.objects.link(cam)
        sc.camera = cam
        views = {"clay": ((1.5, -1.9, 1.25),)} if clay else {"hero": ((1.5, -1.9, 1.25),), "back": ((-1.4, 2.0, 1.1),), "top": ((0.3, -0.9, 2.6),), "game": ((3.2, -3.6, 4.6),)}
        for name, (pos,) in views.items():
            cam.location = pos
            d = Vector((0, 0, 0.42)) - Vector(pos)
            cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
            sc.render.filepath = os.path.join(out, name + ".png")
            bpy.ops.render.render(write_still=True)
            print("RENDERED", name)


args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
build()
if "review" in args:
    review()
