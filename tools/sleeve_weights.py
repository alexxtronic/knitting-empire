"""Give wide hanging sleeves to the arms that wear them.

Hyper3D's auto-rig skins the bell of a wide sleeve (the cloth that hangs under the forearm at rest) partly to
the hips, the spine and the collar bone. In any loop the arm comes down and those points stay where the rest
pose had them: the sleeves stick out from the wrists like horns (the Spirit of Winter, 2026-12-01).

For every point further out than --from metres from the body's middle (x) and above --above metres, this
fades out every weight that isn't an arm, hand or finger bone of that side (fully past --full) and
normalises what's left; a point left with nothing follows that side's lower arm. Run it on the character's
.blend after tools/import_hyper3d.py (and tools/skirt_weights.py), before tools/retarget_anims.py:

  Blender -b tools/character_build/<id>/<id>.blend -P tools/sleeve_weights.py -- <project_dir> <id> \
      [--from 0.38] [--full 0.46] [--above 1.0]

It saves the .blend in place.
"""
import bpy, os, sys

argv = sys.argv[sys.argv.index("--") + 1:]
PROJECT, ID = os.path.abspath(argv[0]), argv[1]


def opt(name, default):
    return float(argv[argv.index(name) + 1]) if name in argv else default


X0, X1, ABOVE = opt("--from", 0.38), opt("--full", 0.46), opt("--above", 1.0)
ARM_WORDS = ("UpperArm", "LowerArm", "Hand", "Thumb", "Index", "Middle", "Ring", "Pinky")

rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
body = max((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: len(o.data.vertices))
names = {g.index: g.name for g in body.vertex_groups}
fore = {s: body.vertex_groups.get(s + "LowerArm") for s in ("Left", "Right")}
moved = 0
for v in body.data.vertices:
    p = body.matrix_world @ v.co
    if p.z < ABOVE or abs(p.x) < X0:
        continue
    side = "Left" if p.x > 0 else "Right"
    f = min(1.0, (abs(p.x) - X0) / max(1e-6, X1 - X0))
    arm = {g.group: g.weight for g in v.groups if names[g.group].startswith(side) and any(w in names[g.group] for w in ARM_WORDS)}
    other = {g.group: g.weight for g in v.groups if g.group not in arm and g.weight > 0.0}
    if not other:
        continue
    if not arm:
        arm = {fore[side].index: 1.0}
    tot_arm = sum(arm.values())
    tot = sum(g.weight for g in v.groups)
    new = {gi: w * (1.0 - f) for gi, w in other.items()}
    for gi, w in arm.items():
        new[gi] = w * (1.0 - f) + (w / tot_arm) * tot * f  # its own weight, plus the others' share past --from
    s = sum(new.values())
    for gi, w in new.items():
        body.vertex_groups[gi].add([v.index], w / s, "REPLACE")
    for gi in other:
        if new.get(gi, 0.0) <= 1e-6:
            body.vertex_groups[gi].remove([v.index])
    moved += 1
print("SLEEVES %s: %d points given to the arms (x past %.2f, fully past %.2f, above %.2f m)" % (ID, moved, X0, X1, ABOVE))
bpy.ops.wm.save_mainfile()
