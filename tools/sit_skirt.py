"""A seated shape for a long bell skirt: the shape key 'sit', which scripts/body.gd turns on with the
seated loops (SitIdle, SitKnit).

A wide skirt skinned to swing as one bell (tools/skirt_weights.py) mostly hangs from the hips, so when
the character sits her thighs and shins come forward through its front and the faces under the hem
stretch into streaks. Cloth would fall onto her lap and hang from her knees. This key puts each skirt
point there: its height down the skirt at rest becomes a distance along the seated legs (hips to knees,
then down the shins), its offset from the skirt's middle is kept across (x), flattened onto the lap over
the thighs and kept as a narrower bell below the knees. The boots are left alone. The key is solved
through the skin (each point's blended bone matrices in the seated pose), so it is right in that pose only.

Run it on the eyes model's blend, after tools/add_eyes.py and tools/add_knit_hands.py; it saves the blend
and exports assets/<id>_eyes.glb.

    Blender -b tools/character_build/<id>_eyes/<id>_eyes.blend -P tools/sit_skirt.py -- "$PWD" <id> [--review]
"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:]
PROJECT, CID = argv[0], argv[1]
REVIEW = "--review" in argv

# top: rest heights between which the key fades in (none above the first, all below the second).
# lap: how far the skirt's top lies above the thighs' line, at the middle and out at the bell's front.
# under: the most it hangs under the thighs and behind the shins. bell: how much of the bell's front
# is kept below the knees. wide: how much of its width is kept over the thighs and below the knees.
# boot: a point (boot, or bare shin under a shorter dress) within the first distance of a shin or foot bone below `hem` is boot and stays; the
# key fades in to the second.
SETUP = {
    "granny_hyper": dict(top=(0.90, 0.76), lap=(0.07, 0.09), under=0.06, bell=0.3, wide=(0.85, 0.72),
                         boot=(0.10, 0.15), hem=0.27, pose="SitIdle"),
    # a knee-length dress: her hands hang beside its top at rest, and her shins show below it
    "kid_girl_hyper": dict(top=(0.80, 0.70), lap=(0.06, 0.08), under=0.05, bell=0.3, wide=(0.85, 0.75),
                           boot=(0.085, 0.13), hem=0.39, pose="SitIdle"),
    # the Spirit of Winter's long coat (2026-12-01): open down the front over his trousers, its hem at the boots
    "winter_hyper": dict(top=(1.04, 0.90), lap=(0.08, 0.10), under=0.07, bell=0.3, wide=(0.9, 0.8),
                         boot=(0.10, 0.15), hem=0.23, pose="SitIdle"),
}


def smooth(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def seg_dist(p, a, b):
    ab = b - a
    t = min(1.0, max(0.0, (p - a).dot(ab) / ab.length_squared))
    return (p - (a + ab * t)).length


def main():
    S = SETUP[CID]
    rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    body = max([o for o in bpy.data.objects if o.type == "MESH" and o.name != "KnitProps"], key=lambda o: len(o.data.vertices))
    me = body.data
    mw, rw = body.matrix_world, rig.matrix_world

    def rest(n):
        b = rig.data.bones[n]
        return rw @ b.head_local, rw @ b.tail_local

    hipL, kneeL = rest("LeftUpperLeg")
    hipR, kneeR = rest("RightUpperLeg")
    ankL, ankR = rest("LeftLowerLeg")[1], rest("RightLowerLeg")[1]
    H0, K0 = (hipL + hipR) / 2, (kneeL + kneeR) / 2
    boots = [(rest(s + b)) for s in ("Left", "Right") for b in ("LowerLeg", "Foot")]

    ad = rig.animation_data
    for t in ad.nla_tracks:
        t.mute = True
    act = bpy.data.actions[S["pose"]]
    ad.action = act
    if act.slots:
        ad.action_slot = act.slots[0]
    sc = bpy.context.scene
    sc.frame_set(1)
    sc.frame_set(0)
    bpy.context.view_layer.update()

    def posed(n):
        pb = rig.pose.bones[n]
        return rw @ pb.head, rw @ pb.tail

    Hp = (posed("LeftUpperLeg")[0] + posed("RightUpperLeg")[0]) / 2
    Kp = (posed("LeftLowerLeg")[0] + posed("RightLowerLeg")[0]) / 2
    Ap = (posed("LeftLowerLeg")[1] + posed("RightLowerLeg")[1]) / 2
    Lt = (Kp - Hp).length
    t1, t2 = (Kp - Hp).normalized(), (Ap - Kp).normalized()
    X = Vector((1, 0, 0))
    b1, b2 = X.cross(t1).normalized(), X.cross(t2).normalized()
    skin = {b.name: rw @ rig.pose.bones[b.name].matrix @ b.matrix_local.inverted() @ rw.inverted() for b in rig.data.bones}
    names = {g.index: g.name for g in body.vertex_groups}

    if not me.shape_keys:
        body.shape_key_add(name="Basis", from_mix=False)
    if "sit" in me.shape_keys.key_blocks:
        body.shape_key_remove(me.shape_keys.key_blocks["sit"])
    key = body.shape_key_add(name="sit", from_mix=False)
    inv = mw.inverted()
    moved = 0
    for v in me.vertices:
        p = mw @ v.co
        g = smooth(S["top"][0], S["top"][1], p.z)
        if p.z < S["hem"]:
            d = min(seg_dist(p, a, b) for a, b in boots)
            g *= smooth(S["boot"][0], S["boot"][1], d)
        if g > 0.0 and sum(vg.weight for vg in v.groups if "Arm" in names[vg.group] or "Hand" in names[vg.group]) > 0.2:
            g = 0.0  # an arm or hand hanging beside the skirt at rest
        if g <= 0.0:
            continue
        M = Matrix(((0, 0, 0, 0),) * 4)
        tot = 0.0
        for vg in v.groups:
            if vg.weight > 0.0 and names[vg.group] in skin:
                M += skin[names[vg.group]] * vg.weight
                tot += vg.weight
        if tot <= 0.0:
            continue
        M = M * (1.0 / tot)
        now = M @ p
        s = max(0.0, H0.z - p.z)
        # the legs' middle line at rest, at this height
        k = min(1.0, s / max(1e-6, H0.z - K0.z))
        cy = H0.y + (K0.y - H0.y) * k
        dx, dy = p.x - H0.x, p.y - cy
        u = smooth(Lt - 0.12, Lt + 0.06, s)  # 0 over the thighs, 1 below the knees
        c = Hp + t1 * s if s <= Lt else Kp + t2 * (s - Lt)
        b = (b1 * (1 - u) + b2 * u).normalized()
        if dy < 0.0:  # the skirt's front: the lap, then the bell below the knees
            lap = -(S["lap"][0] + (S["lap"][1] - S["lap"][0]) * min(1.0, -dy / 0.3)) * smooth(0.0, 0.05, -dy)
            lap *= 1.0 - 0.55 * min(1.0, abs(dx) / 0.4) ** 2  # rounded over the two thighs, not a table top
            oy = lap * (1 - u) + dy * S["bell"] * u
        else:  # its back: under the thighs, behind the shins
            oy = min(dy * 0.3, S["under"])
        ox = dx * (S["wide"][0] * (1 - u) + S["wide"][1] * u)
        want = c + X * ox + b * oy
        try:
            q = M.inverted() @ (now.lerp(want, g))
        except ValueError:
            continue
        key.data[v.index].co = inv @ q
        moved += 1
    key.value = 0.0
    print("[sit] %d skirt points laid over the seated legs (hips %s, knees %s, ankles %s)" % (moved, tuple(round(x, 2) for x in Hp), tuple(round(x, 2) for x in Kp), tuple(round(x, 2) for x in Ap)))
    return body


body = main()
if REVIEW:
    body.data.shape_keys.key_blocks["sit"].value = 1.0
else:
    OUT = os.path.join(PROJECT, "tools", "character_build", CID + "_eyes")
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, CID + "_eyes.blend"))
    bpy.ops.export_scene.gltf(filepath=os.path.join(PROJECT, "assets", CID + "_eyes.glb"), export_format="GLB", export_apply=False,
                              export_yup=True, export_cameras=False, export_lights=False, export_skins=True,
                              export_morph=True, export_animations=True, export_animation_mode="ACTIONS",
                              export_force_sampling=True)
    print("[sit] exported", os.path.join("assets", CID + "_eyes.glb"))
