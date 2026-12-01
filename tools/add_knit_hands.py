"""Knitting hands for a character whose rig HAS finger bones (the hired granny, from Hyper3D), set up
the way tools/add_grip.py sets up Nora's: three fingers of each hand curled round a needle, the index
finger nearly straight, the thumb on top; a needle through each fist with the tips crossing, the work
hanging from the left needle, the yarn over her right index finger down to a ball in her lap. The
needles, work and yarn are one skinned mesh, KnitProps, which scripts/body.gd shows only while the
SitKnit loop plays.

Nora has no finger bones, so her fists are shape keys (knit_R, knit_L). Here the fingers are bones: the
curl is keyed on them in SitKnit, and every other loop keys them at rest (Godot's AnimationPlayer
leaves a bone no track names where the last loop put it).

Run it on the eyes model's blend (after tools/add_eyes.py, which starts that blend afresh), then
import. It saves the blend and exports assets/<id>_eyes.glb with add_eyes.py's export settings.

    Blender -b tools/character_build/<id>_eyes/<id>_eyes.blend -P tools/add_knit_hands.py -- "$PWD" <id> [--review]

The needle, swatch and yarn materials come from Nora's blend (tools/character_build/nora_tripo_eyes).
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector

argv = sys.argv[sys.argv.index("--") + 1:]
PROJECT, CID = argv[0], argv[1]
REVIEW = "--review" in argv

FINGERS = ("Index", "Middle", "Ring", "Pinky")
# Per character. curl: degrees at each of a finger's three joints. thumb: degrees each thumb joint
# swings onto the needle. tunnel: where the needle passes the fist, metres from the knuckles' middle
# along the fingers and toward the palm. cross: where the two needles cross, from the point midway
# between the fists (x to her left, y toward her back, z up). ball_at: the yarn ball's (x, y) on her
# lap in the SitKnit pose. apart: degrees each upper arm swings out in SitKnit, to part the fists. palm: the way her palms face as she knits.
SETUP = {
    "granny_hyper": dict(
        curl={"Index": (28, 38, 24), "Middle": (62, 78, 55), "Ring": (66, 80, 55), "Pinky": (70, 80, 55)},
        thumb=(16, 14, 12), tunnel=(0.016, 0.017), cross=(0.0, -0.045, 0.065), ball_at=(-0.13, -0.37), apart=14.0, palm=(0.0, 0.35, -1.0), palm_up=False,
        mirror_hand=("Left", "Right")),
    # Nora in Alex's Hyper3D model (2026-12-01): slimmer hands than the granny's, both hands rigged well
    "nora_hyper": dict(
        curl={"Index": (28, 38, 24), "Middle": (62, 78, 55), "Ring": (66, 80, 55), "Pinky": (70, 80, 55)},
        thumb=(16, 14, 12), tunnel=(0.014, 0.015), cross=(0.0, -0.045, 0.065), ball_at=(-0.12, -0.33), apart=10.0, palm=(0.0, 0.35, -1.0), palm_up=False),
}
NEEDLE = dict(past=0.05, butt=0.085, r=0.0042)
YARN = dict(r=0.0018, color=(0.48, 0.58, 0.40, 1.0), ball_r=0.032)


def body_mesh():
    return max([o for o in bpy.data.objects if o.type == "MESH" and o.name != "KnitProps"], key=lambda o: len(o.data.vertices))


def rig_obj():
    return next(o for o in bpy.data.objects if o.type == "ARMATURE")


def smooth01(t):
    t = min(1.0, max(0.0, t))
    return t * t * (3 - 2 * t)


def use_action(rig, act):
    ad = rig.animation_data
    for t in ad.nla_tracks:
        t.mute = True
    ad.action = act
    if act.slots:
        ad.action_slot = act.slots[0]


def rest(rig, name):
    b = rig.data.bones[name]
    return rig.matrix_world @ b.head_local, rig.matrix_world @ b.tail_local


def hand_frame(rig, side, S):
    """The hand at rest, world space: the knuckles' middle, the axis from little finger to index, the
    fingers' direction, the palm's normal (out of the palm), and where the needle passes the fist."""
    K = [rest(rig, side + "Hand" + f + "1")[0] for f in FINGERS]
    mid = sum(K, Vector()) / 4.0
    a = (K[0] - K[3]).normalized()
    f = (mid - rest(rig, side + "Hand")[0]).normalized()
    f = (f - a * f.dot(a)).normalized()
    n = a.cross(f).normalized()
    if (n.z > 0.0) != bool(S["palm_up"]):
        n = -n
    c = mid + f * S["tunnel"][0] + n * S["tunnel"][1]
    return dict(mid=mid, a=a, f=f, n=n, c=c)


def mirror_hand(rig, src, dst):
    """Hyper3D's auto-rig can get one hand wrong (the granny's right: the thumb bone lying along the
    fingers, most of the fingers' skin on the hand bone, so a curl tears them). The two hands are near
    mirror images, so the good hand's finger bones are mirrored across and each point of the bad hand
    takes its split between hand and finger bones from the nearest points of the good one. The share
    each point gives the arm is left alone."""
    from mathutils import kdtree
    body = body_mesh()
    me = body.data
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    eb = rig.data.edit_bones
    for b in list(eb):
        if b.name.startswith(src + "Hand") and b.name != src + "Hand":
            o = eb[dst + b.name[len(src):]]
            o.head = Vector((-b.head.x, b.head.y, b.head.z))
            o.tail = Vector((-b.tail.x, b.tail.y, b.tail.z))
            o.roll = -b.roll
    bpy.ops.object.mode_set(mode="OBJECT")
    names = {g.index: g.name for g in body.vertex_groups}
    mw = body.matrix_world

    def hand_w(v, side):
        return {names[g.group]: g.weight for g in v.groups if names[g.group].startswith(side + "Hand") and g.weight > 0.0}

    good = [v for v in me.vertices if sum(hand_w(v, src).values()) > 0.05]
    kd = kdtree.KDTree(len(good))
    for k, v in enumerate(good):
        q = mw @ v.co
        kd.insert(Vector((-q.x, q.y, q.z)), k)
    kd.balance()
    moved = 0
    for v in me.vertices:
        mine = hand_w(v, dst)
        total = sum(mine.values())
        if total <= 0.0:
            continue
        mix = {}
        for _co, k, dist in kd.find_n(mw @ v.co, 3):
            w = 1.0 / (dist + 0.002)
            hw = hand_w(good[k], src)
            t = sum(hw.values())
            for n, x in hw.items():
                mix[dst + n[len(src):]] = mix.get(dst + n[len(src):], 0.0) + w * x / t
        t = sum(mix.values())
        for n in mine:
            body.vertex_groups[n].remove([v.index])
        for n, x in mix.items():
            if x / t > 0.01:
                body.vertex_groups[n].add([v.index], total * x / t, "REPLACE")
        moved += 1
    print("[knit] %s hand: finger bones and %d points' weights mirrored from the %s" % (dst.lower(), moved, src.lower()))


def set_rot(pb, q):
    if pb.rotation_mode == "QUATERNION":
        pb.rotation_quaternion = q
        return "rotation_quaternion"
    if pb.rotation_mode == "AXIS_ANGLE":
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = q
        return "rotation_quaternion"
    pb.rotation_euler = q.to_euler(pb.rotation_mode)
    return "rotation_euler"


def finger_pose(rig, S):
    """Each finger bone's turn (in its own rest frame) for the knitting fist."""
    out = {}
    for side in ("Right", "Left"):
        H = hand_frame(rig, side, S)
        for f in FINGERS:
            for j in range(3):
                name = "%sHand%s%d" % (side, f, j + 1)
                h, t = rest(rig, name)
                d = (t - h).normalized()
                w = d.cross(H["n"]).normalized()  # a positive turn about w carries d toward the palm
                m = (rig.matrix_world.to_3x3() @ rig.data.bones[name].matrix_local.to_3x3()).inverted()
                out[name] = Quaternion(m @ w, math.radians(S["curl"][f][j]))
        for j in range(3):
            name = "%sHandThumb%d" % (side, j + 1)
            h, t = rest(rig, name)
            d = (t - h).normalized()
            to = (H["c"] + H["a"] * 0.02 - h).normalized()
            w = d.cross(to)
            if w.length < 1e-6:
                continue
            m = (rig.matrix_world.to_3x3() @ rig.data.bones[name].matrix_local.to_3x3()).inverted()
            out[name] = Quaternion(m @ w.normalized(), math.radians(S["thumb"][j]))
    return out


def key_fingers(rig, S):
    pose = finger_pose(rig, S)
    sc = bpy.context.scene
    for act in bpy.data.actions:
        use_action(rig, act)
        a, b = (int(round(x)) for x in act.frame_range)
        for name, q in pose.items():
            pb = rig.pose.bones[name]
            path = set_rot(pb, q if act.name == "SitKnit" else Quaternion())
            for fr in (a, b):
                pb.keyframe_insert(path, frame=fr)
    use_action(rig, bpy.data.actions["SitKnit"])
    sc.frame_set(1)
    sc.frame_set(0)
    bpy.context.view_layer.update()
    print("[knit] fingers keyed on %d bones in %d loops" % (len(pose), len(bpy.data.actions)))


def deform(rig, bone):
    """Rest -> the current pose, world space, for points riding on that bone alone."""
    pb = rig.pose.bones[bone]
    return rig.matrix_world @ pb.matrix @ pb.bone.matrix_local.inverted() @ rig.matrix_world.inverted()


def part_hands(rig, S):
    """Swings SitKnit's upper arms out about the upright axis through each shoulder, on every key, so
    her fists sit a needle's working length apart (the borrowed loop has them almost touching on her
    build). Records the angle on the action, so a second run adds only the difference."""
    act = bpy.data.actions["SitKnit"]
    use_action(rig, act)
    delta = math.radians(S["apart"] - float(act.get("knit_apart", 0.0)))
    if abs(delta) < 1e-9:
        return
    sc = bpy.context.scene
    fcs = [fc for layer in act.layers for strip in layer.strips for cb in strip.channelbags for fc in cb.fcurves]
    for side, sx in (("Right", -1.0), ("Left", 1.0)):
        pb = rig.pose.bones[side + "UpperArm"]
        quat = pb.rotation_mode == "QUATERNION"
        path = 'pose.bones["%sUpperArm"].%s' % (side, "rotation_quaternion" if quat else "rotation_euler")
        comp = {fc.array_index: fc for fc in fcs if fc.data_path == path}
        assert len(comp) == (4 if quat else 3), "SitKnit has no full rotation keys on " + side + "UpperArm"
        frames = [kp.co[0] for kp in comp[0].keyframe_points]
        new, prev = [], None
        for fr in frames:
            sc.frame_set(int(round(fr)))
            bpy.context.view_layer.update()
            m = pb.matrix.copy()
            R = Matrix.Translation(m.translation) @ Matrix.Rotation(sx * delta, 4, "Z") @ Matrix.Translation(-m.translation)
            pb.matrix = R @ m
            bpy.context.view_layer.update()
            if quat:
                new.append(list(pb.rotation_quaternion))
            else:
                e = pb.rotation_euler.copy()
                if prev is not None:
                    e.make_compatible(prev)
                prev = e
                new.append(list(e))
        for k, vals in enumerate(new):
            for j, v in zip(sorted(comp), vals):
                comp[j].keyframe_points[k].co[1] = v
        for fc in comp.values():
            fc.update()
    act["knit_apart"] = S["apart"]
    print("[knit] SitKnit hands parted: upper arms out %.0f degrees" % S["apart"])


def fists(rig, S):
    """In the current pose: each fist's needle point and knuckle line, and where the needles cross."""
    C, A, N = {}, {}, {}
    for side in ("Right", "Left"):
        H = hand_frame(rig, side, S)
        Dm = deform(rig, side + "Hand")
        C[side] = Dm @ H["c"]
        A[side] = (Dm.to_3x3() @ H["a"]).normalized()
        N[side] = (Dm.to_3x3() @ H["n"]).normalized()
    X = (C["Right"] + C["Left"]) / 2.0 + Vector(S["cross"])
    return C, A, N, X


def align_hands(rig, S):
    """Turns each hand, on every SitKnit key, so the line of its knuckles (the way a needle lies in a
    fist) points at where the needles cross. The turn is the smallest one that does it, worked out in
    the loop's first frame; run again on a hand already in line it does nothing."""
    act = bpy.data.actions["SitKnit"]
    use_action(rig, act)
    sc = bpy.context.scene
    fcs = [fc for layer in act.layers for strip in layer.strips for cb in strip.channelbags for fc in cb.fcurves]
    for _pass in range(3):
        sc.frame_set(1)
        sc.frame_set(0)
        bpy.context.view_layer.update()
        C, A, N, X = fists(rig, S)
        for side in ("Right", "Left"):
            pb = rig.pose.bones[side + "Hand"]
            mq = (rig.matrix_world.to_3x3() @ pb.matrix.to_3x3()).to_quaternion()
            d = (X - C[side]).normalized()
            w1 = A[side].rotation_difference(d)
            # then round the needle, so the palm faces down and a little toward her, as Nora's do
            n1 = w1 @ N[side]
            n1 = (n1 - d * n1.dot(d)).normalized()
            t = Vector(S["palm"])
            t = (t - d * t.dot(d)).normalized()
            ang = math.atan2(n1.cross(t).dot(d), n1.dot(t))
            qd = mq.inverted() @ (Quaternion(d, ang) @ w1) @ mq
            quat = pb.rotation_mode == "QUATERNION"
            path = 'pose.bones["%sHand"].%s' % (side, "rotation_quaternion" if quat else "rotation_euler")
            comp = {fc.array_index: fc for fc in fcs if fc.data_path == path}
            assert len(comp) == (4 if quat else 3), "SitKnit has no full rotation keys on " + side + "Hand"
            prev = None
            for k in range(len(comp[0].keyframe_points)):
                vals = [comp[j].keyframe_points[k].co[1] for j in sorted(comp)]
                q = Quaternion(vals) if quat else pb.rotation_euler.__class__(vals, pb.rotation_mode).to_quaternion()
                q = q @ qd
                if quat:
                    new = list(q)
                else:
                    e = q.to_euler(pb.rotation_mode, prev) if prev is not None else q.to_euler(pb.rotation_mode)
                    prev = e
                    new = list(e)
                for j, v in zip(sorted(comp), new):
                    comp[j].keyframe_points[k].co[1] = v
            for fc in comp.values():
                fc.update()
            if _pass == 0:
                print("[knit] %s hand turned %.0f degrees to lie along its needle" % (side, math.degrees(qd.angle)))
    sc.frame_set(1)
    sc.frame_set(0)
    bpy.context.view_layer.update()


def lathe(bm, a, b, r, segs=10):
    """A needle from butt a to tip b: a round stick tapering to a point, a bead cap on the butt."""
    axis = (b - a).normalized()
    q = Vector((0, 0, 1)).rotation_difference(axis)
    L = (b - a).length
    prof = [(-0.009, 0.0), (-0.0085, 0.0045), (-0.006, 0.0078), (-0.002, 0.0085), (0.0, r), (L - 0.035, r), (L - 0.012, r * 0.55), (L, 0.0)]
    rings = []
    for z, rr in prof:
        if rr == 0.0:
            rings.append([bm.verts.new(a + q @ Vector((0, 0, z)))])
            continue
        rings.append([bm.verts.new(a + q @ Vector((rr * math.cos(2 * math.pi * k / segs), rr * math.sin(2 * math.pi * k / segs), z))) for k in range(segs)])
    faces = []
    for i in range(len(rings) - 1):
        A, B = rings[i], rings[i + 1]
        cap = i < 4
        for k in range(segs):
            if len(A) == 1:
                f = bm.faces.new((A[0], B[(k + 1) % segs], B[k]))
            elif len(B) == 1:
                f = bm.faces.new((A[k], A[(k + 1) % segs], B[0]))
            else:
                f = bm.faces.new((A[k], A[(k + 1) % segs], B[(k + 1) % segs], B[k]))
            f.material_index = 1 if cap else 0
            f.smooth = True
            faces.append(f)
    return faces


def materials():
    """Needle, NeedleCap and Swatch from Nora's blend (the swatch's texture is packed there), and the yarn."""
    names = ("Needle", "NeedleCap", "Swatch")
    if any(bpy.data.materials.get(n) is None for n in names):
        src = os.path.join(PROJECT, "tools", "character_build", "nora_tripo_eyes", "nora_tripo_eyes.blend")
        with bpy.data.libraries.load(src, link=False) as (have, want):
            want.materials = [n for n in names if n in have.materials and bpy.data.materials.get(n) is None]
    for img in bpy.data.images:
        if img.name.startswith("swatch") and img.packed_file is None and img.has_data:
            img.pack()
    m = bpy.data.materials.get("Yarn") or bpy.data.materials.new("Yarn")
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = YARN["color"]
    bsdf.inputs["Roughness"].default_value = 0.95
    return [bpy.data.materials.get(n) for n in names] + [m]


def lap_top(body, x, y, below):
    dg = bpy.context.evaluated_depsgraph_get()
    ev = body.evaluated_get(dg)
    m = ev.to_mesh()
    zs = [p.z for p in (body.matrix_world @ v.co for v in m.vertices) if abs(p.x - x) < 0.03 and abs(p.y - y) < 0.03 and p.z < below]
    ev.to_mesh_clear()
    return max(zs) if zs else below - 0.12


def build_props(rig, S):
    """The KnitProps mesh, laid out in SitKnit's first frame and carried back to rest on the bones it rides."""
    body = body_mesh()
    use_action(rig, bpy.data.actions["SitKnit"])
    sc = bpy.context.scene
    sc.frame_set(1)
    sc.frame_set(0)
    bpy.context.view_layer.update()
    D = {b: deform(rig, b) for b in ("LeftHand", "RightHand", "RightUpperLeg")}
    C, A, _n, X = fists(rig, S)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    groups = {}
    posed = {}
    for side, sx in (("Right", 1.0), ("Left", -1.0)):
        x = X + Vector((0, -0.005 * sx, 0))  # the tips pass a finger's width apart, the right one in front
        d = (x - C[side]).normalized()
        print("[knit] %s needle: fist at (%.3f, %.3f, %.3f), %.0f degrees off the knuckles' line" % ((side,) + tuple(C[side]) + (math.degrees(d.angle(A[side])),)))
        butt = C[side] - d * NEEDLE["butt"]
        tip = x + d * NEEDLE["past"]
        Dinv = D[side + "Hand"].inverted()
        for f in lathe(bm, Dinv @ butt, Dinv @ tip, NEEDLE["r"]):
            for v in f.verts:
                groups[v] = {side + "Hand": 1.0}
        posed[side] = (butt, tip)
    # the work: a small knitted piece hanging off the left needle's front half, toward her lap
    pb, pt = posed["Left"]
    Dinv = D["LeftHand"].inverted()
    across = pt - pb
    top_a, top_b = pb + across * 0.46, pb + across * 0.84
    down, toward = Vector((0, 0, -1)), Vector((0, 1, 0))
    nu, nv, depth = 8, 6, 0.085
    grid = []
    for j in range(nv + 1):
        v = j / nv
        row = []
        for i in range(nu + 1):
            u = i / nu
            p = top_a + (top_b - top_a) * u + down * depth * v + toward * (0.02 * math.sin(math.pi * v) + 0.025 * v)
            p += toward * 0.006 * math.sin(math.pi * u) + down * 0.004 * math.sin(math.pi * u) * v
            vert = bm.verts.new(Dinv @ p)
            groups[vert] = {"LeftHand": 1.0}
            row.append(vert)
        grid.append(row)
    for j in range(nv):
        for i in range(nu):
            for flip in (False, True):
                vs = (grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i])
                uvs = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                if flip:
                    vs, uvs = tuple(reversed(vs)), list(reversed(uvs))
                try:
                    f = bm.faces.new(vs)
                except ValueError:
                    continue
                f.material_index = 2
                f.smooth = True
                for loop, (uu, vv) in zip(f.loops, uvs):
                    loop[uv].uv = (uu / nu, 1.0 - vv / nv)
    # the yarn: from the last stitch, over her right index finger, down to a ball in her lap
    ipb = rig.pose.bones["RightHandIndex2"]
    a = top_b + Vector((0, 0, -0.004))
    b = (rig.matrix_world @ ipb.matrix).translation + Vector((0, 0, 0.012))
    lx, ly = S["ball_at"]
    ball = Vector((lx, ly, lap_top(body, lx, ly, min(C["Right"].z, C["Left"].z) - 0.07) + YARN["ball_r"] * 0.85))
    e = ball + Vector((0, 0, YARN["ball_r"] * 0.9))

    def bez(p0, p1, p2, t):
        return p0 * (1 - t) ** 2 + p1 * 2 * t * (1 - t) + p2 * t * t

    pts, wts = [], []
    m1 = (a + b) / 2 + Vector((0, -0.004, -0.012))
    for i in range(14):
        t = i / 13
        pts.append(bez(a, m1, b, t))
        u = smooth01(t)
        wts.append({"LeftHand": 1 - u, "RightHand": u})
    m2 = Vector((b.x - 0.02, b.y - 0.01, b.z + 0.01))
    for i in range(1, 19):
        t = i / 18
        pts.append(bez(b, m2 + (e - b) * 0.15, e, t))
        u = smooth01(t)
        wts.append({"RightHand": 1 - u, "RightUpperLeg": u})

    def to_rest(p, w):
        M = Matrix(((0, 0, 0, 0),) * 4)
        for name, x in w.items():
            M += D[name] * x
        return M.inverted() @ p

    segs, r = 6, YARN["r"]
    prev_n, rings = None, []
    for i, p in enumerate(pts):
        tang = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        n = prev_n if prev_n is not None else tang.orthogonal().normalized()
        n = (n - tang * n.dot(tang)).normalized()
        prev_n = n
        bn = tang.cross(n)
        ring = []
        for k in range(segs):
            ang = 2 * math.pi * k / segs
            v = bm.verts.new(to_rest(p + (n * math.cos(ang) + bn * math.sin(ang)) * r, wts[i]))
            groups[v] = wts[i]
            ring.append(v)
        rings.append(ring)
    for P, Q in zip(rings, rings[1:]):
        for k in range(segs):
            f = bm.faces.new((P[k], P[(k + 1) % segs], Q[(k + 1) % segs], Q[k]))
            f.material_index = 3
            f.smooth = True
    R = YARN["ball_r"]
    nu2, nv2 = 24, 14
    Linv = D["RightUpperLeg"].inverted()
    top = bm.verts.new(Linv @ (ball + Vector((0, 0, R))))
    bot = bm.verts.new(Linv @ (ball - Vector((0, 0, R))))
    groups[top] = groups[bot] = {"RightUpperLeg": 1.0}
    rows = []
    for j in range(1, nv2):
        th = math.pi * j / nv2
        row = []
        for i in range(nu2):
            ph = 2 * math.pi * i / nu2
            d = Vector((math.sin(th) * math.cos(ph), math.sin(th) * math.sin(ph), math.cos(th)))
            wound = 1.0 + 0.04 * math.sin(5 * th + 3 * ph) + 0.03 * math.sin(7 * ph - 2 * th)
            v = bm.verts.new(Linv @ (ball + d * R * wound))
            groups[v] = {"RightUpperLeg": 1.0}
            row.append(v)
        rows.append(row)
    for i in range(nu2):
        j2 = (i + 1) % nu2
        fs = [bm.faces.new((top, rows[0][i], rows[0][j2])), bm.faces.new((bot, rows[-1][j2], rows[-1][i]))]
        for P, Q in zip(rows, rows[1:]):
            fs.append(bm.faces.new((P[i], Q[i], Q[j2], P[j2])))
        for f in fs:
            f.material_index = 3
            f.smooth = True
    bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces if f.material_index != 2])
    me = bpy.data.meshes.new("KnitProps")
    bm.verts.index_update()
    order = list(bm.verts)
    bm.to_mesh(me)
    bm.free()
    for m in materials():
        me.materials.append(m)
    old = bpy.data.objects.get("KnitProps")
    if old is not None:
        bpy.data.objects.remove(old, do_unlink=True)
    ob = bpy.data.objects.new("KnitProps", me)
    body.users_collection[0].objects.link(ob)
    ob.parent = rig
    mod = ob.modifiers.new("Armature", "ARMATURE")
    mod.object = rig
    for k, v in enumerate(order):
        for name, w in groups.get(v, {}).items():
            if w > 1e-4:
                (ob.vertex_groups.get(name) or ob.vertex_groups.new(name=name)).add([k], w, "REPLACE")
    me.transform(ob.matrix_world.inverted())
    print("[knit] needles through the fists, crossing at (%.3f, %.3f, %.3f); ball at (%.3f, %.3f, %.3f)" % (tuple(X) + tuple(ball)))


def main():
    S = SETUP[CID]
    rig = rig_obj()
    if S.get("mirror_hand"):
        mirror_hand(rig, *S["mirror_hand"])
    key_fingers(rig, S)
    part_hands(rig, S)
    align_hands(rig, S)
    build_props(rig, S)


main()
if not REVIEW:
    OUT = os.path.join(PROJECT, "tools", "character_build", CID + "_eyes")
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, CID + "_eyes.blend"))
    bpy.ops.export_scene.gltf(filepath=os.path.join(PROJECT, "assets", CID + "_eyes.glb"), export_format="GLB", export_apply=False,
                              export_yup=True, export_cameras=False, export_lights=False, export_skins=True,
                              export_morph=True, export_animations=True, export_animation_mode="ACTIONS",
                              export_force_sampling=True)
    print("[knit] exported", os.path.join("assets", CID + "_eyes.glb"))
