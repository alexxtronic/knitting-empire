"""Her fists on finger bones, for the game to lay over any loop (scripts/hand_pose.gd): the right hand round
a tool's handle ("grip") and the left round the lantern's ring ("hold"). The knitting fists are keyed in
SitKnit by tools/add_knit_hands.py; this is for the hands while she walks, works and stands.

The old Nora had no finger bones, so her fists were shape keys (tools/add_grip.py). A rig with finger
bones (Alex's Hyper3D Nora, 2026-12-01) curls them instead. Each finger joint turns about (its bone's
direction x the palm's normal), as add_knit_hands.py curls them; each thumb joint turns toward the handle.
The turns are worked out here, at rest, and written as an axis in the model's own space (Godot's: x, z, -y
of Blender's) and an angle, so the game turns each bone about the same axis whatever its own frame is.

  Blender -b tools/character_build/<id>_eyes/<id>_eyes.blend -P tools/hand_poses.py -- "$PWD" <id> [--render DIR] [--write]

--write puts "hands" in data/characters.json, one line after the character's "model": "res://assets/<id>_eyes.glb" line (the turns, and
the fist's centre, the handle's direction and the hanging side for scripts/main.gd's TOOL_HOLD). --render
draws each fist at rest with a handle (a cylinder of the tool's thickness) and a ring through it, and the
SitKnit hands, close up. Nothing in the blend is changed or saved.
"""
import json
import math
import os
import sys

import bpy
from mathutils import Matrix, Quaternion, Vector

argv = sys.argv[sys.argv.index("--") + 1:]
PROJECT, CID = argv[0], argv[1]
RENDER = argv[argv.index("--render") + 1] if "--render" in argv else None
WRITE = "--write" in argv

FINGERS = ("Index", "Middle", "Ring", "Pinky")
# curl: degrees at each of a finger's three joints; thumb: degrees at each thumb joint; r: the handle's
# radius; tunnel: where its axis passes the fist, metres from the knuckles' middle along the fingers and
# out of the palm (the side the fingers close toward)
SETUP = {
    "nora_hyper": {
        "grip": dict(side="Right", r=0.016, tunnel=(0.012, 0.024),
                     curl={"Index": (62, 74, 46), "Middle": (66, 78, 50), "Ring": (68, 80, 50), "Pinky": (72, 80, 50)},
                     thumb=(22, 26, 18)),
        "hold": dict(side="Left", r=0.006, tunnel=(0.010, 0.016),
                     curl={"Index": (60, 80, 55), "Middle": (66, 84, 58), "Ring": (70, 84, 58), "Pinky": (74, 84, 58)},
                     thumb=(20, 22, 16)),
    },
}


def gd(v):
    """Blender (z up, -y forward) to Godot (y up, +z forward)."""
    return [round(v.x, 5), round(v.z, 5), round(-v.y, 5)]


rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
body = max([o for o in bpy.data.objects if o.type == "MESH" and o.name != "KnitProps"], key=lambda o: len(o.data.vertices))
assert (rig.matrix_world.to_3x3() - Matrix.Identity(3)).median_scale < 1e-4, "the rig is turned or scaled"


def rest(name):
    b = rig.data.bones[name]
    return b.head_local.copy(), b.tail_local.copy()


def hand_frame(side, P):
    K = [rest(side + "Hand" + f + "1")[0] for f in FINGERS]
    mid = sum(K, Vector()) / 4.0
    a = (K[0] - K[3]).normalized()                     # little finger to index
    f = (mid - rest(side + "Hand")[0]).normalized()
    f = (f - a * f.dot(a)).normalized()                # along the fingers
    n = a.cross(f).normalized()                        # out of the palm: the thumb's root lies that side
    if (rest(side + "HandThumb1")[0] - mid).dot(n) < 0.0:
        n = -n
    c = mid + f * P["tunnel"][0] + n * P["tunnel"][1]
    return dict(mid=mid, a=a, f=f, n=n, c=c)


def turns(P):
    """[(bone, axis at rest in armature space, degrees)] for one fist."""
    side = P["side"]
    H = hand_frame(side, P)
    out = []
    for fi in FINGERS:
        for j in range(3):
            name = "%sHand%s%d" % (side, fi, j + 1)
            h, t = rest(name)
            d = (t - h).normalized()
            out.append((name, d.cross(H["n"]).normalized(), P["curl"][fi][j]))
    for j in range(3):
        name = "%sHandThumb%d" % (side, j + 1)
        h, t = rest(name)
        d = (t - h).normalized()
        to = (H["c"] + H["a"] * 0.012 - h).normalized()
        w = d.cross(to)
        if w.length > 1e-6:
            out.append((name, w.normalized(), P["thumb"][j]))
    return out, H


def apply(tr, weight=1.0):
    for name, w, deg in tr:
        pb = rig.pose.bones[name]
        m = rig.data.bones[name].matrix_local.to_3x3().inverted()
        q = Quaternion(m @ w, math.radians(deg * weight))
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = pb.rotation_quaternion @ q
    bpy.context.view_layer.update()


S = SETUP[CID]
grip, Hg = turns(S["grip"])
hold, Hh = turns(S["hold"])
data = {
    "_about": "Her fists on finger bones (tools/hand_poses.py, scripts/hand_pose.gd): each [bone, axis in the model's space at rest, degrees]. fist_c, fist_axis and fist_down are main.gd's FIST_C, FIST_AXIS and FIST_DOWN for this model (the tool handle's centre, its direction, the side that hangs); fist_c_l is the left fist's, for the lantern.",
    "grip": [[n, gd(w), d] for n, w, d in grip],
    "hold": [[n, gd(w), d] for n, w, d in hold],
    "fist_c": gd(Hg["c"]), "fist_axis": gd(Hg["a"]), "fist_down": gd(Hg["f"]),
    "fist_c_l": gd(Hh["c"]),
}
print("HANDS", json.dumps({k: v for k, v in data.items() if k.startswith("fist")}))

if WRITE:
    # one line of its own, after the character's "model" line, so the rest of the file stays as it is
    path = os.path.join(PROJECT, "data", "characters.json")
    lines = open(path).read().split("\n")
    at = next(i for i, l in enumerate(lines) if l.strip().startswith('"model": "res://assets/%s_eyes.glb"' % CID))
    indent = lines[at][:len(lines[at]) - len(lines[at].lstrip())]
    end = at + 1
    while end < len(lines) and lines[end].strip().startswith('"hands":'):
        del lines[end]
    lines.insert(at + 1, indent + '"hands": ' + json.dumps(data, ensure_ascii=False) + ",")
    json.loads("\n".join(lines))  # still JSON
    open(path, "w").write("\n".join(lines))
    print("WROTE hands after line", at + 1)

if RENDER:
    os.makedirs(RENDER, exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "TEXTURE"
    sc.render.resolution_x = sc.render.resolution_y = 500
    if rig.animation_data:
        rig.animation_data.action = None
        for t in rig.animation_data.nla_tracks:
            t.mute = True
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
    for o in bpy.data.objects:
        if o.name == "KnitProps":
            o.hide_render = True
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.lens = 50
    cam.data.clip_start = 0.01

    def shoot(name, at, frm):
        cam.location = at + frm
        cam.rotation_euler = (-frm).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(RENDER, name + ".png")
        bpy.ops.render.render(write_still=True)

    def handle(c, a, r, length, name):
        bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=length, location=c)
        o = bpy.context.active_object
        o.name = name
        o.rotation_euler = a.to_track_quat("Z", "Y").to_euler()
        return o

    modes = {pb.name: pb.rotation_mode for pb in rig.pose.bones}
    apply(grip)
    apply(hold)
    hg = handle(Hg["c"], Hg["a"], S["grip"]["r"], 0.3, "Handle")
    hh = handle(Hh["c"], Hh["a"], S["hold"]["r"], 0.12, "Ring")
    for side, H in (("R", Hg), ("L", Hh)):
        for k, frm in enumerate((H["a"] * 0.22 + H["f"] * 0.05, -H["n"] * 0.22 + H["a"] * 0.05, H["n"] * 0.22 + H["a"] * 0.08,
                                 -H["a"] * 0.22 + H["n"] * 0.06)):
            shoot("fist_%s_%d" % (side, k), H["c"], frm)
    bpy.data.objects.remove(hg)
    bpy.data.objects.remove(hh)
    # knitting: the SitKnit loop as the game plays it, KnitProps shown
    for pb in rig.pose.bones:
        pb.matrix_basis = Matrix.Identity(4)
        pb.rotation_mode = modes[pb.name]
    for o in bpy.data.objects:
        if o.name == "KnitProps":
            o.hide_render = False
    act = bpy.data.actions.get("SitKnit")
    if act:
        rig.animation_data.action = act
        if act.slots:
            rig.animation_data.action_slot = act.slots[0]
        sc.frame_set(int(act.frame_range[0]) + 5)
        bpy.context.view_layer.update()
        mid = (rig.pose.bones["RightHand"].head + rig.pose.bones["LeftHand"].head) / 2
        for k, frm in enumerate((Vector((0, -0.55, 0.25)), Vector((0.35, -0.35, 0.3)), Vector((-0.2, -0.25, 0.45)))):
            shoot("knit_%d" % k, mid, frm)
    print("RENDERED", RENDER)
