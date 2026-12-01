"""Review sheet for the fun house pieces: each GLB from assets/props, a three-quarter view and a side view.

    Blender --background --factory-startup --python-exit-code 1 --python art/world_assets/fun_decor/review.py [-- id ...]

Writes review/_<id>_a.png and _<id>_s.png; then sheet.py joins them into review/<id>.png and review/sheet.png:
    uv run --no-project --with pillow python art/world_assets/fun_decor/sheet.py
"""
import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
IDS = ["stereo_set", "aquarium", "dome_lamp", "desk_globe", "espresso_machine",
       "bar_cart", "boucle_chair", "arch_bookcase", "record_stand", "arc_lamp_brass",
       "chess_set", "aroma_diffuser", "knit_basket", "retro_speaker"]
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if argv:
    IDS = argv
OUT = os.path.join(HERE, "review")
os.makedirs(OUT, exist_ok=True)


def setup():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 24
    sc.render.resolution_x = sc.render.resolution_y = 480
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.78, 0.78, 0.8, 1)
    w.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.8
    sc.world = w
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(50), 0, math.radians(-35))
    sc.collection.objects.link(sun)
    bpy.ops.mesh.primitive_plane_add(size=40)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    sc.collection.objects.link(cam)
    sc.camera = cam
    return cam


def look(cam, target, yaw, pitch, scale):
    d = Vector((math.sin(yaw) * math.cos(pitch), -math.cos(yaw) * math.cos(pitch), math.sin(pitch)))
    cam.location = target + d * 10
    cam.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    cam.data.ortho_scale = scale


def main():
    cam = setup()
    sc = bpy.context.scene
    tiles = []
    for pid in IDS:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(PROJECT, "assets", "props", pid + ".glb"))
        new = [o for o in bpy.data.objects if o not in before]
        pts = [o.matrix_world @ Vector(c) for o in new if o.type == "MESH" for c in o.bound_box]
        lo = Vector([min(p[k] for p in pts) for k in range(3)])
        hi = Vector([max(p[k] for p in pts) for k in range(3)])
        size = max(hi - lo) * 1.35
        tgt = (lo + hi) / 2
        paths = []
        for name, yaw, pitch in (("a", math.radians(-30), math.radians(22)), ("s", math.radians(-90), math.radians(5))):
            look(cam, tgt, yaw, pitch, size)
            p = os.path.join(OUT, "_%s_%s.png" % (pid, name))
            sc.render.filepath = p
            bpy.ops.render.render(write_still=True)
            paths.append(p)
        print("REVIEW %s %.2f x %.2f x %.2f" % (pid, hi.x - lo.x, hi.y - lo.y, hi.z - lo.z))
        tiles.append((pid, paths))
        for o in new:
            bpy.data.objects.remove(o)


main()
