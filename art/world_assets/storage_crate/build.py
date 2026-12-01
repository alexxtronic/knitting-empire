"""The storage crate that stands outside Nora's house by the door (scripts/food.gd): a lidded
wooden produce chest, slatted for air, on four posts that keep it off the wet ground, with iron
strap hinges, a hasp on the front and a rope handle at each end.

    Blender --background --factory-startup --python-exit-code 1 --python art/world_assets/storage_crate/build.py
    ... -- review   also renders review/hero.png, back.png, top.png and clay.png (Cycles, CPU)

Front is -Y, the origin at the centre of the base on the ground, 1 unit = 1 m. Writes
out/storage_crate.glb and copies it to assets/props/. No ChatGPT reference picture yet (the browser
pane wasn't signed in on 2026-12-01): built from how a real lidded vegetable crate is made. The
kiln log is storage_crate_log.md.
"""
import math
import os
import shutil
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import kelib as K  # noqa: E402
import craftlib as CL  # noqa: E402

TEX = os.path.join(HERE, "tex")
PROPS = os.path.join(K.PROJECT, "assets", "props")
NAME = "storage_crate"
L, D = 1.0, 0.62  # the body, x by y
FOOT = 0.05  # the posts lift the floor this far off the ground
BODY = 0.56  # the slatted sides' height
T = 0.022  # board thickness
POST = 0.06


def wood(name, seed, base, light, dark, knots=1, rough=0.8, strength=1.1):
    i, n = CL.plank_maps(name, TEX, base=base, light=light, dark=dark, seams=0, seed=seed, knots=knots)
    return K.textured(name, i, rough=rough, normal=n, normal_strength=strength)


def build():
    K.reset(NAME)
    os.makedirs(TEX, exist_ok=True)
    slat = wood("crate_board", 211, "#b9814a", "#d9a56c", "#7f5229")
    lidw = wood("crate_lid", 223, "#a8733f", "#cb965c", "#724822", knots=2)
    post = wood("crate_post", 229, "#96643a", "#b88450", "#5f3d20", knots=0)
    dark = K.plain("crate_inside", "#2a1d14", rough=1.0)
    iron = K.plain("crate_iron", "#2f3136", rough=0.55)
    rope = K.plain("crate_rope", "#c9b182", rough=0.95)
    top = FOOT + BODY

    # four posts from the ground to just under the lid: the feet that keep the boards out of the wet
    for sx in (-1, 1):
        for sy in (-1, 1):
            K.uv_box(K.box("post", (POST, POST, top - 0.004), (sx * (L / 2 - POST / 2), sy * (D / 2 - POST / 2), (top - 0.004) / 2), post, bevel=0.008, seg=1), 2.0)
    # slatted sides: four boards a side with a finger's gap between them, nailed outside the posts' line
    n_slats, gap = 4, 0.014
    h = (BODY - gap * (n_slats - 1)) / n_slats
    for k in range(n_slats):
        z = FOOT + h / 2 + k * (h + gap)
        for sy in (-1, 1):
            K.uv_box(K.box("slat", (L - 0.004, T, h), (0, sy * (D / 2 + T / 2 - 0.004), z), slat, bevel=0.006, seg=1), 1.6, grain="x")
        for sx in (-1, 1):
            K.uv_box(K.box("slat_end", (T, D - 0.004, h), (sx * (L / 2 + T / 2 - 0.004), 0, z), slat, bevel=0.006, seg=1), 1.6, grain="y")
    # two nail heads where each board crosses a post
    for k in range(n_slats):
        z = FOOT + h / 2 + k * (h + gap)
        for sx in (-1, 1):
            for dz in (-0.035, 0.035):
                for sy in (-1, 1):
                    K.cyl("nail", 0.006, 0.006, 0.004, (sx * (L / 2 - POST / 2), sy * (D / 2 + T - 0.003), z + dz), iron, verts=8, rot=(90, 0, 0))
                    K.cyl("nail", 0.006, 0.006, 0.004, (sx * (L / 2 + T - 0.003), sy * (D / 2 - POST / 2), z + dz), iron, verts=8, rot=(0, 90, 0))
    # the floor boards, and a dark lining a little inside the slats so the gaps show shadow, not daylight
    K.uv_box(K.box("floor", (L - 0.01, D - 0.01, T), (0, 0, FOOT + T / 2), slat, bevel=0.004, seg=1), 1.6, grain="x")
    K.box("inside", (L - 0.02, D - 0.02, BODY - 0.03), (0, 0, FOOT + T + (BODY - 0.03) / 2), dark, bevel=0.0, seg=1)

    # the lid: five boards front to back on two battens, overhanging the body a thumb's width
    lid_l, lid_d, lid_t = L + 0.07, D + 0.07, 0.026
    n_b = 5
    bw = lid_d / n_b
    for k in range(n_b):
        y = -lid_d / 2 + bw * (k + 0.5)
        K.uv_box(K.box("lid_board", (lid_l, bw - 0.004, lid_t), (0, y, top + lid_t / 2), lidw, bevel=0.007, seg=1), 1.4, grain="x")
    for sx in (-1, 1):
        K.uv_box(K.box("lid_batten", (0.075, lid_d - 0.05, 0.022), (sx * 0.31, 0, top + lid_t + 0.011), post, bevel=0.006, seg=1), 2.0, grain="y")
    # strap hinges: a leaf on the lid's top running forward from the back edge, its knuckle on the
    # back edge, the other leaf down the back board
    lid_top = top + lid_t
    for sx in (-1, 1):
        x = sx * 0.31
        K.box("hinge_lid", (0.045, 0.24, 0.005), (x, lid_d / 2 - 0.12, lid_top + 0.022 + 0.0025), iron, bevel=0.002, seg=1)
        K.cyl("hinge_pin", 0.011, 0.011, 0.07, (x, lid_d / 2 + 0.004, top + 0.004), iron, verts=10, rot=(0, 90, 0))
        K.box("hinge_back", (0.045, 0.005, 0.13), (x, D / 2 + T - 0.001, top - 0.07), iron, bevel=0.002, seg=1)
        for dy in (0.05, 0.13, 0.21):
            K.cyl("hinge_stud", 0.007, 0.007, 0.004, (x, lid_d / 2 - dy, lid_top + 0.029), iron, verts=8)
    # the hasp on the front: a strap off the lid's front edge over a staple on the top board
    K.box("hasp_top", (0.05, 0.07, 0.005), (0, -lid_d / 2 + 0.035, lid_top + 0.0025), iron, bevel=0.002, seg=1)
    K.box("hasp_drop", (0.05, 0.005, 0.11), (0, -lid_d / 2 - 0.0025, top - 0.03), iron, bevel=0.002, seg=1)
    K.torus("hasp_staple", 0.016, 0.004, (0, -D / 2 - T - 0.006, top - 0.062), iron, rot=(0, 90, 0), major=12, minor=5)
    # a rope handle at each end: through two holes in the third board, knotted inside, hanging in a loop
    for sx in (-1, 1):
        x0 = sx * (L / 2 + T - 0.002)
        z0 = FOOT + h / 2 + 2 * (h + gap) + 0.02
        pts = []
        for i in range(11):
            t = i / 10.0
            y = -0.13 + 0.26 * t
            sag = math.sin(math.pi * t)
            pts.append(Vector((x0 + sx * (0.012 + 0.035 * sag), y, z0 - 0.085 * sag)))
        CL.tube("rope", pts, [0.011] * len(pts), rope, sides=8, caps=True, v_scale=14.0)
        for y in (-0.13, 0.13):
            K.ball("rope_knot", 0.017, (x0 + sx * 0.008, y, z0), rope, u=8, v=6)

    out = os.path.join(HERE, "out")
    K.finish(NAME, out, max_tris=9000)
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
            d = Vector((0, 0, 0.33)) - Vector(pos)
            cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
            sc.render.filepath = os.path.join(out, name + ".png")
            bpy.ops.render.render(write_still=True)
            print("RENDERED", name)


args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
build()
if "review" in args:
    review()
