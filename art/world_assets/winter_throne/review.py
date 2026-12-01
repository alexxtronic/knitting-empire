"""Cycles review renders of the throne, empty and with the Spirit of Winter seated on it (his SitIdle loop,
his coat's 'sit' shape on), from the front right, the front, the side and close up.

    Blender -b --factory-startup --python art/world_assets/winter_throne/review.py

Writes review/throne_<view>.png and review/sheet.png. Env: REVIEW_SAMPLES (32).
"""
import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
REVIEW = os.path.join(HERE, "review")
os.makedirs(REVIEW, exist_ok=True)
SIT = Vector((0.0, -0.14, 0.54))  # build.py SIT


def stage():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = int(os.environ.get("REVIEW_SAMPLES", 32))
    sc.cycles.use_denoising = True
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x, sc.render.resolution_y = 640, 800
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.82, 0.86, 0.92, 1)
    w.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9
    sc.world = w
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.0
    sun.data.angle = math.radians(12)
    sun.rotation_euler = (math.radians(48), 0, math.radians(-30))
    sc.collection.objects.link(sun)
    gm = bpy.data.materials.new("snow")
    gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.86, 0.88, 0.92, 1)
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, -0.001))
    bpy.context.object.data.materials.append(gm)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    return sc, cam


def load(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    return [o for o in bpy.data.objects if o not in before]


def spirit(objs):
    rig = next(o for o in objs if o.type == "ARMATURE")
    root = rig
    while root.parent:
        root = root.parent
    root.location = SIT
    act = bpy.data.actions["SitIdle"]
    rig.animation_data.action = act
    if act.slots:
        rig.animation_data.action_slot = act.slots[0]
    for o in objs:
        if o.type == "MESH" and o.data.shape_keys and "sit" in o.data.shape_keys.key_blocks:
            o.data.shape_keys.key_blocks["sit"].value = 1.0
    bpy.context.scene.frame_set(10)
    return objs


def shot(sc, cam, name, loc, look, lens=40):
    cam.location = Vector(loc)
    cam.rotation_euler = (Vector(look) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens
    sc.render.filepath = os.path.join(REVIEW, "throne_%s.png" % name)
    bpy.ops.render.render(write_still=True)
    return sc.render.filepath


def main():
    sc, cam = stage()
    load(os.path.join(PROJECT, "assets", "props", "winter_throne.glb"))
    shots = [shot(sc, cam, "empty_34", (2.6, -3.6, 1.7), (0, 0, 1.15)),
             shot(sc, cam, "empty_back", (-2.4, 3.4, 1.9), (0, 0.3, 1.5)),
             shot(sc, cam, "joint_close", (1.3, -1.1, 1.0), (0.6, -0.2, 0.65), 50)]
    objs = spirit(load(os.path.join(PROJECT, "assets", "winter_hyper_eyes.glb")))
    shots += [shot(sc, cam, "seated_front", (0.0, -4.2, 1.3), (0, 0, 1.15)),
              shot(sc, cam, "seated_side", (4.0, -0.6, 1.2), (0, 0, 1.1)),
              shot(sc, cam, "seated_34", (2.4, -3.0, 1.5), (0, 0, 1.1))]
    try:
        import numpy as np
        ims = []
        for p in shots:
            im = bpy.data.images.load(p)
            a = np.array(im.pixels[:]).reshape(im.size[1], im.size[0], 4)
            ims.append(a)
        sheet = np.concatenate([np.concatenate(ims[:3], axis=1), np.concatenate(ims[3:], axis=1)], axis=0)
        out = bpy.data.images.new("sheet", sheet.shape[1], sheet.shape[0])
        out.pixels.foreach_set(sheet.astype(np.float32).ravel())
        out.filepath_raw = os.path.join(REVIEW, "sheet.png")
        out.file_format = "PNG"
        out.save()
    except Exception as e:  # noqa: BLE001
        print("sheet failed", e)


main()
