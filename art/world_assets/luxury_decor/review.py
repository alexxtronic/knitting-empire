"""Review sheet for the luxury pack: each piece from the front, the right side and above, orthographic.

    Blender --background --factory-startup --python-exit-code 1 --python art/world_assets/luxury_decor/review.py [-- id,id]

Loads assets/props/<id>.glb as the game will, so it shows what was exported. Saves review/views_front.png,
views_side.png and views_top.png (orthographic, one column per piece) and review/closeups.png (each piece
from the front-left, five to a row), and prints each piece's size.
"""
import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
IDS = ["egg_chair_leather", "footstool_leather", "lounge_chair_velvet", "wishbone_chair", "sideboard_tambour",
       "pendant_tiered", "mushroom_lamp_cream", "vase_glass", "relief_panel",
       "coffee_table_pedestal", "wall_clock_brass", "mirror_pebble", "swan_chair_velvet", "nesting_tables"]
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if argv:
    IDS = argv[0].split(",")
STEP = 2.0

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
for i, pid in enumerate(IDS):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(PROJECT, "assets", "props", pid + ".glb"))
    new = [o for o in bpy.data.objects if o not in before]
    for o in new:
        if o.parent is None:
            o.location.x += i * STEP
    meshes = [o for o in new if o.type == "MESH"]
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ Vector(c) for o in meshes for c in o.bound_box]
    lo = Vector([min(p[k] for p in pts) for k in range(3)])
    hi = Vector([max(p[k] for p in pts) for k in range(3)])
    print("SIZE %s: %.2f wide x %.2f deep x %.2f high" % (pid, hi.x - lo.x, hi.y - lo.y, hi.z - lo.z))
world = bpy.data.worlds.new("w")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.8, 0.8, 0.82, 1)
sc.world = world
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sun.data.energy = 3.0
sun.rotation_euler = (math.radians(40), 0, math.radians(-25))
sc.collection.objects.link(sun)
sc.render.engine = "BLENDER_EEVEE"
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam)
sc.camera = cam
cam.data.type = "ORTHO"
n = len(IDS)
os.makedirs(os.path.join(HERE, "review"), exist_ok=True)
# front: the whole row; side and top: the same row seen from +x is a pile, so each piece is shot on its own
cam.data.ortho_scale = n * STEP
sc.render.resolution_x, sc.render.resolution_y = 200 * n, 240
cam.location = ((n - 1) * STEP / 2, -20, 0.6)
cam.rotation_euler = (math.radians(90), 0, 0)
sc.render.filepath = os.path.join(HERE, "review", "views_front.png")
bpy.ops.render.render(write_still=True)
cam.location = ((n - 1) * STEP / 2, 0, 20)
cam.rotation_euler = (0, 0, 0)
sc.render.resolution_y = 200
sc.render.filepath = os.path.join(HERE, "review", "views_top.png")
bpy.ops.render.render(write_still=True)
# side: turn every piece a quarter so its right side faces the front camera
for o in bpy.data.objects:
    if o.parent is None and o.type != "CAMERA" and o.type != "LIGHT":
        o.rotation_mode = "XYZ"
        o.rotation_euler.z += math.radians(90)
cam.location = ((n - 1) * STEP / 2, -20, 0.6)
cam.rotation_euler = (math.radians(90), 0, 0)
sc.render.resolution_y = 240
sc.render.filepath = os.path.join(HERE, "review", "views_side.png")
bpy.ops.render.render(write_still=True)
print("RENDERED review/views_front.png, views_side.png, views_top.png")

# close-ups: each piece alone from the front-left, a little above, as the game's camera sees it
for o in bpy.data.objects:
    if o.parent is None and o.type not in ("CAMERA", "LIGHT"):
        o.rotation_euler.z -= math.radians(90)
cam.data.type = "PERSP"
cam.data.lens = 50
sc.render.resolution_x = sc.render.resolution_y = 480
for i, pid in enumerate(IDS):
    roots = [o for o in bpy.data.objects if o.parent is None and o.type not in ("CAMERA", "LIGHT")]
    for o in roots:
        o.hide_render = abs(o.location.x - i * STEP) > 0.5
    pts = [o.matrix_world @ Vector(c) for o in bpy.data.objects if o.type == "MESH" and not o.hide_render
           for c in o.bound_box]
    if not pts: # a mesh under a hidden root still renders hidden
        pts = [Vector((i * STEP, 0, 0)), Vector((i * STEP, 0, 1))]
    lo = Vector([min(p[k] for p in pts) for k in range(3)])
    hi = Vector([max(p[k] for p in pts) for k in range(3)])
    mid = (lo + hi) / 2
    r = max((hi - lo).length / 2, 0.15)
    d = Vector((-0.55, -1.0, 0.55)).normalized()
    cam.location = mid + d * r * 2.9
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(HERE, "review", "close_%s.png" % pid)
    bpy.ops.render.render(write_still=True)
# tile them five to a row into review/closeups.png (numpy ships with Blender), and drop the singles
import numpy as np
W = 480
rows = (len(IDS) + 4) // 5
sheet = np.ones((rows * W, 5 * W, 4), dtype=np.float32)
for i, pid in enumerate(IDS):
    path = os.path.join(HERE, "review", "close_%s.png" % pid)
    img = bpy.data.images.load(path)
    px = np.array(img.pixels[:], dtype=np.float32).reshape(W, W, 4)
    r = rows - 1 - i // 5 # Blender's pixels run bottom up
    sheet[r * W:(r + 1) * W, (i % 5) * W:(i % 5 + 1) * W] = px
    bpy.data.images.remove(img)
    os.remove(path)
out = bpy.data.images.new("closeups", 5 * W, rows * W, alpha=True)
out.pixels = sheet.ravel()
out.filepath_raw = os.path.join(HERE, "review", "closeups.png")
out.file_format = "PNG"
out.save()
print("RENDERED review/closeups.png")
