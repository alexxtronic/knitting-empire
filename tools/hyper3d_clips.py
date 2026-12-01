"""Keep the clips Alex made on Hyper3D (a dance, say) as a library tools/retarget_anims.py can read.

tools/import_hyper3d.py drops an export's own clips. This takes the same export and writes its clips on
the same skeleton with our bone names, at the same height, so retarget_anims.py --same-bones can copy any
of them onto the imported character beside the library's loops:

  Blender -b --factory-startup -P tools/hyper3d_clips.py -- <base.glb> <out.glb> [--height m]
      [--names human_000085=Dance,...] [--probe DIR]

  ... -P tools/retarget_anims.py -- "$PWD" <out.glb> <id> --same-bones --map Dance=lib_Dance

--height scales the rig about the feet as import_hyper3d.py does, and the hips' location keys with it.
--probe prints each clip's length, how far the hips travel and bob and how high the hands go, and renders
four frames of each from the front into DIR (clip names from Hyper3D say nothing: human_000085).
"""
import bpy, math, os, sys
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = os.path.abspath(argv[0]), os.path.abspath(argv[1])
def opt(name, default=None):
    return argv[argv.index(name) + 1] if name in argv else default
HEIGHT = float(opt("--height")) if opt("--height") else None
RENAME = dict(kv.split("=") for kv in opt("--names").split(",")) if opt("--names") else {}
PROBE = opt("--probe")

NAMES = {
    "Hips": "Hips", "Spine": "Spine", "Spine1": "Chest", "Spine2": "UpperChest", "Neck": "Neck", "Head": "Head",
    "LeftShoulder": "LeftShoulder", "LeftArm": "LeftUpperArm", "LeftForeArm": "LeftLowerArm", "LeftHand": "LeftHand",
    "RightShoulder": "RightShoulder", "RightArm": "RightUpperArm", "RightForeArm": "RightLowerArm", "RightHand": "RightHand",
    "LeftUpLeg": "LeftUpperLeg", "LeftLeg": "LeftLowerLeg", "LeftFoot": "LeftFoot", "LeftToeBase": "LeftToes",
    "RightUpLeg": "RightUpperLeg", "RightLeg": "RightLowerLeg", "RightFoot": "RightFoot", "RightToeBase": "RightToes",
}

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = 30
bpy.ops.import_scene.gltf(filepath=SRC)
rig = next(o for o in scene.objects if o.type == "ARMATURE")
body = max((o for o in scene.objects if o.type == "MESH"), key=lambda o: len(o.data.vertices))


def fcurves(action):
    out = []
    for layer in action.layers:
        for strip in layer.strips:
            for slot in action.slots:
                cb = strip.channelbag(slot)
                if cb:
                    out += list(cb.fcurves)
    return out


actions = list(bpy.data.actions)
print("CLIPS", [(a.name, round((a.frame_range[1] - a.frame_range[0]) / scene.render.fps, 2)) for a in actions])

# ---- height: scale about the feet, and the location keys with it
k = 1.0
if HEIGHT:
    mw = body.matrix_world
    k = HEIGHT / max((mw @ v.co).z for v in body.data.vertices)
    for o in (rig, body):
        if o.parent is None:
            o.matrix_world = Matrix.Scale(k, 4) @ o.matrix_world
    bpy.context.view_layer.update()
    for o in (rig,):
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for a in actions:
        for fc in fcurves(a):
            if fc.data_path.endswith(".location"):
                for kp in fc.keyframe_points:
                    kp.co.y *= k
                    kp.handle_left.y *= k
                    kp.handle_right.y *= k
    print("SCALED by", round(k, 4), "to", HEIGHT)

# ---- bone names (the paths in every clip too, whether or not Blender fixed them)
for b in rig.data.bones:
    short = b.name.split(":")[-1]
    b.name = NAMES.get(short, short)
for a in actions:
    for fc in fcurves(a):
        for old, new in NAMES.items():
            if fc.data_path.startswith(f'pose.bones["{old}"]') and old != new:
                fc.data_path = fc.data_path.replace(f'pose.bones["{old}"]', f'pose.bones["{new}"]', 1)
                break

# ---- clip names
for a in actions:
    base = a.name.split("_Armature")[0].split(".")[0]
    for key, new in RENAME.items():
        if base.startswith(key):
            a.name = new
    a.use_fake_user = True
print("NAMED", sorted(a.name for a in actions))

# ---- probe
if PROBE:
    os.makedirs(PROBE, exist_ok=True)
    rig.animation_data_create()
    for t in list(rig.animation_data.nla_tracks):
        rig.animation_data.nla_tracks.remove(t)
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.render.resolution_x, scene.render.resolution_y = 240, 360
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 2.6
    cam.location = (0, -6, 1.0)
    cam.rotation_euler = (math.radians(90), 0, 0)
    for a in actions:
        rig.animation_data.action = a
        if a.slots:
            rig.animation_data.action_slot = a.slots[0]
        f0, f1 = int(a.frame_range[0]), int(a.frame_range[1])
        hips, hands = [], []
        for f in range(f0, f1 + 1, 2):
            scene.frame_set(f)
            hips.append(rig.matrix_world @ rig.pose.bones["Hips"].head)
            hands.append(max((rig.matrix_world @ rig.pose.bones[h].head).z for h in ("LeftHand", "RightHand")))
        xy = max((Vector((p.x, p.y)) - Vector((hips[0].x, hips[0].y))).length for p in hips)
        zs = [p.z for p in hips]
        print(f"PROBE {a.name}: {(f1 - f0) / 30:.2f} s, hips travel {xy:.2f} m, hips z {min(zs):.2f}..{max(zs):.2f},"
              f" hands up to {max(hands):.2f} (mean {sum(hands) / len(hands):.2f})")
        for i, frac in enumerate((0.1, 0.35, 0.6, 0.85)):
            scene.frame_set(int(f0 + (f1 - f0) * frac))
            scene.render.filepath = os.path.join(PROBE, f"{a.name}_{i}.png")
            bpy.ops.render.render(write_still=True)
    rig.animation_data.action = None

# ---- export: the rig and its clips, no mesh needed
bpy.data.objects.remove(body)
for pb in rig.pose.bones:
    pb.matrix_basis = Matrix.Identity(4)
if rig.animation_data:
    rig.animation_data.action = None
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True, export_cameras=False,
                          export_lights=False, export_skins=True, export_animations=True,
                          export_animation_mode="ACTIONS", export_force_sampling=True)
print("EXPORTED", OUT)
