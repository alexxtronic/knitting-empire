"""Cycles renders of the built chandeliers hanging in a row (light grey, from the front a little
below, like the ChatGPT reference), plus sheet.png with the reference above them.

    Blender -b --factory-startup --python art/world_assets/chandeliers/review.py -- [kind ...]

Writes review/<kind>.png (one, closer) and review/lineup.png; `uv run --with pillow python
art/world_assets/chandeliers/sheet.py` stacks the reference and the lineup into review/sheet.png.
Env: REVIEW_AZ (default 15), REVIEW_EL (default 0), REVIEW_SAMPLES (48).
"""
import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out")
REVIEW = os.path.join(HERE, "review")
KINDS = ["wagon", "brass", "lantern", "crystal", "rattan"]
AZ = math.radians(float(os.environ.get("REVIEW_AZ", 15)))
EL = math.radians(float(os.environ.get("REVIEW_EL", 0)))


def stage():
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = int(os.environ.get("REVIEW_SAMPLES", 48))
    sc.cycles.use_denoising = True
    sc.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.66, 0.65, 0.65, 1)
    w.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9
    sc.world = w
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 2.2
    sun.data.angle = math.radians(20)
    sun.rotation_euler = (math.radians(55), 0, math.radians(-30))
    sc.collection.objects.link(sun)
    return sc


def append_model(kind):
    path = os.path.join(OUT, "chandelier_" + kind, "chandelier_" + kind + ".blend")
    with bpy.data.libraries.load(path) as (src, dst):
        dst.objects = [n for n in src.objects]
    obs = []
    for o in dst.objects:
        if o is not None and o.type == "MESH":
            bpy.context.scene.collection.objects.link(o)
            obs.append(o)
    return obs


def bounds(obs):
    co = [o.matrix_world @ v.co for o in obs for v in o.data.vertices]
    lo = Vector((min(c.x for c in co), min(c.y for c in co), min(c.z for c in co)))
    hi = Vector((max(c.x for c in co), max(c.y for c in co), max(c.z for c in co)))
    return lo, hi


def shoot(sc, obs, path, w, h, dist):
    lo, hi = bounds(obs)
    ctr = (lo + hi) / 2
    size = max((hi - lo).x, (hi - lo).z)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.lens = 55
    cam.data.clip_start = 0.01
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.location = ctr + Vector((math.sin(AZ) * math.cos(EL), -math.cos(AZ) * math.cos(EL), math.sin(EL))) * size * dist
    cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.resolution_x, sc.render.resolution_y = w, h
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
os.makedirs(REVIEW, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = stage()
kinds = args or KINDS
allobs, x = [], 0.0
for k in kinds:
    g = append_model(k)
    lo, hi = bounds(g)
    for o in g:
        o.location.x += x - (lo.x + hi.x) / 2
        o.location.z += 0.0
    bpy.context.view_layer.update()
    x += (hi.x - lo.x) + 0.18
    allobs += g
if len(kinds) == 1:
    shoot(sc, allobs, os.path.join(REVIEW, kinds[0] + ".png"), 700, 700, 2.4)
else:
    # centre the row, then one wide picture
    lo, hi = bounds(allobs)
    for o in allobs:
        o.location.x -= (lo.x + hi.x) / 2
    bpy.context.view_layer.update()
    shoot(sc, allobs, os.path.join(REVIEW, "lineup.png"), 2172, 724, 1.55)
