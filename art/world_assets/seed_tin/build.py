"""Gran's seed tin: an old oval biscuit-style tin, cream enamel with a green lid, a faded seed-packet
label band round the body, paint rubbed through to bare tin at the rims, a few dents, a fitted lid with a
rolled edge, and a small paper tag tied on with string ("Seeds", a scribble at this size).

    Blender --background --factory-startup --python-exit-code 1 --python art/world_assets/seed_tin/build.py

Writes out/seed_tin.glb and copies it to assets/props/seed_tin.glb; then the light bake and import.
Size 0.20 x 0.14 m oval, 0.15 m tall (the code-built stand-in was 0.2 x 0.14 x 0.15). Origin at the centre
of the base, front -Y here (+Z in Godot): the label faces the front. Two materials, painted by numpy into
1024 px colour maps (body, lid) and a 256 px tag; the wear is in the maps, which also carry roughness
(green channel) is NOT used: one roughness value per material keeps the glTF simple.
Review renders: review.py beside this file. Log: seed_tin_log.md.
"""
import math
import os
import shutil

import bmesh
import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(HERE, "out")
rng = np.random.default_rng(7)

RX, RY = 0.100, 0.070   # half width, half depth of the oval (m)
H_BODY, H_LID = 0.118, 0.032
SEG = 48

bpy.ops.wm.read_factory_settings(use_empty=True)


def lathe(name, prof, v0, v1):
    """Revolve a (r, z) profile (r as a fraction of the oval) into an oval ring of SEG segments, UV: u round, v along the profile height."""
    bm = bmesh.new()
    rings = []
    zs = [p[1] for p in prof]
    zmin, zmax = min(zs), max(zs)
    for r, z in prof:
        ring = []
        for i in range(SEG):
            a = 2 * math.pi * i / SEG
            ring.append(bm.verts.new((math.sin(a) * RX * r, -math.cos(a) * RY * r, z)))
        rings.append(ring)
    uvl = bm.loops.layers.uv.new("UVMap")
    for k in range(len(prof) - 1):
        for i in range(SEG):
            j = (i + 1) % SEG
            f = bm.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]))
            f.smooth = True
            for loop, (ui, k2) in zip(f.loops, ((i, k), (i + 1, k), (i + 1, k + 1), (i, k + 1))):
                z = prof[k2][1]
                loop[uvl].uv = (ui / SEG, v0 + (v1 - v0) * (z - zmin) / (zmax - zmin))
    # cap the top (or bottom) with a fan
    for ring_i, up in ((0, False), (len(prof) - 1, True)):
        if prof[ring_i][0] > 0.02:
            c = bm.verts.new((0, 0, prof[ring_i][1]))
            for i in range(SEG):
                j = (i + 1) % SEG
                f = bm.faces.new((c, rings[ring_i][j], rings[ring_i][i]) if up else (c, rings[ring_i][i], rings[ring_i][j]))
                for loop in f.loops:
                    loop[uvl].uv = (0.5, v1 if up else v0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def dent(ob, centers):
    """Press a few soft dents into the shell (centre x, y, z, radius, depth) in metres."""
    for v in ob.data.vertices:
        p = v.co
        for cx, cy, cz, rad, dep in centers:
            d = math.dist((p.x, p.y, p.z), (cx, cy, cz))
            if d < rad:
                w = (1 - d / rad) ** 2 * dep
                n = Vector((p.x / RX ** 2, p.y / RY ** 2, 0)).normalized()
                p.x -= n.x * w
                p.y -= n.y * w


# --- profiles: (radius fraction, z). Body: rolled bead at the foot, slightly proud middle, a stepped neck
# the lid's skirt fits over. Lid: dome top, a rolled rim, a skirt that overlaps the neck.
bz = H_BODY
body_prof = [(0.0, 0.0), (0.93, 0.0), (0.985, 0.003), (1.0, 0.008), (0.995, 0.014), (0.97, 0.018),
             (0.975, 0.03), (0.985, 0.06), (0.985, bz - 0.022), (0.97, bz - 0.014), (0.95, bz - 0.008), (0.94, bz)]
lid_z0 = bz - 0.02   # skirt overlaps the neck by 2 cm
lid_prof = [(0.945, lid_z0), (1.012, lid_z0), (1.02, lid_z0 + 0.004), (1.014, lid_z0 + 0.012),
            (1.022, lid_z0 + 0.018), (1.03, lid_z0 + 0.023), (1.02, lid_z0 + 0.028), (0.985, lid_z0 + 0.0315),
            (0.95, lid_z0 + 0.0325), (0.6, lid_z0 + 0.036), (0.3, lid_z0 + 0.0385), (0.0, lid_z0 + 0.039)]
body = lathe("body", body_prof, 0.0, 1.0)
lid = lathe("lid", lid_prof, 0.0, 1.0)
dent(body, [(0.094, -0.02, 0.07, 0.03, 0.0028), (-0.1, 0.01, 0.045, 0.025, 0.0022), (0.02, 0.07, 0.025, 0.02, 0.002)])
dent(lid, [(0.09, -0.03, lid_z0 + 0.02, 0.025, 0.0025)])

# --- the tag: a small card on a string loop round the lid's rim, front right
tag_me = bpy.data.meshes.new("tag")
w, h, t = 0.034, 0.022, 0.0012
verts = [(-w / 2, 0, -h / 2), (w / 2, 0, -h / 2), (w / 2, 0, h / 2), (-w / 2, 0, h / 2)]
verts = [(x, 0, z) for x, _, z in verts]
bm = bmesh.new()
vs = [bm.verts.new((x, -t / 2, z)) for x, _, z in verts] + [bm.verts.new((x, t / 2, z)) for x, _, z in verts]
bm.faces.new(vs[0:4][::-1])
bm.faces.new(vs[4:8])
for i in range(4):
    j = (i + 1) % 4
    bm.faces.new((vs[i], vs[j], vs[j + 4], vs[i + 4]))
uvl = bm.loops.layers.uv.new("UVMap")
for f in bm.faces:
    for loop in f.loops:
        loop[uvl].uv = ((loop.vert.co.x + w / 2) / w, (loop.vert.co.z + h / 2) / h)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
bm.to_mesh(tag_me)
bm.free()
tag = bpy.data.objects.new("tag", tag_me)
bpy.context.scene.collection.objects.link(tag)
# hangs from the body's neck, front right, leaning on the shell, turned to face front-right
ang = math.radians(35)   # from the front (-Y) toward +X
tag.location = (math.sin(ang) * (RX * 0.99), -math.cos(ang) * (RY * 0.99) - 0.002, bz - 0.036)
tag.rotation_euler = (math.radians(-6), 0, math.radians(-math.degrees(ang) * 0.55))
# string: a thin torus round the neck would be hidden under the lid; use a short cylinder from the tag's top to the neck
bm = bmesh.new()
bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=0.0009, radius2=0.0009, depth=0.02)
me = bpy.data.meshes.new("string")
bm.to_mesh(me)
bm.free()
st = bpy.data.objects.new("string", me)
bpy.context.scene.collection.objects.link(st)
st.location = tag.location + Vector((0, -0.0015, h / 2 + 0.007))
st.rotation_euler = (math.radians(8), 0, 0)
uvm = st.data.uv_layers.new(name="UVMap")


# --- paint: numpy colour maps ---------------------------------------------------------------------------
def noise(n, scale, seed):
    r = np.random.default_rng(seed)
    g = r.random((n // scale + 2, n // scale + 2))
    from_big = np.kron(g, np.ones((scale, scale)))[:n, :n]
    # cheap bilinear-ish smoothing
    k = np.ones(scale) / scale
    sm = np.apply_along_axis(lambda v: np.convolve(v, k, "same"), 0, from_big)
    sm = np.apply_along_axis(lambda v: np.convolve(v, k, "same"), 1, sm)
    return (sm - sm.min()) / (sm.max() - sm.min() + 1e-9)


def hexc(s):
    return np.array([int(s[i:i + 2], 16) / 255 for i in (1, 3, 5)])


def save_img(name, arr):
    arr = np.clip(arr, 0, 1)
    h, w, _ = arr.shape
    img = bpy.data.images.new(name, w, h, alpha=False)
    rgba = np.concatenate([arr, np.ones((h, w, 1))], axis=2)
    img.pixels = rgba[::-1].reshape(-1).tolist()  # image rows bottom-up
    img.pack()
    img.filepath_raw = os.path.join(OUT, name + ".png")
    img.file_format = "PNG"
    img.save()
    return img


def disc(img, cx, cy, r, col, soft=1.0):
    h, w, _ = img.shape
    ys, xs = np.mgrid[0:h, 0:w]
    m = np.clip((r - np.hypot(xs - cx, ys - cy)) / soft, 0, 1)[..., None]
    img[:] = img * (1 - m) + np.array(col) * m


W, HH = 1024, 512
CREAM, GREEN, BARE = hexc("#e8dcb8"), hexc("#5c7d4e"), hexc("#a39f96")
RUST = hexc("#8a5a3a")

# Body: v runs up the profile; the body spans z 0..H_BODY over v 0..1 -> y pixel = (1 - v) * HH
body_img = np.ones((HH, W, 3)) * CREAM
n1, n2 = noise(512, 8, 1), noise(512, 32, 2)
nw = np.kron(n1, np.ones((1, 2)))[:HH, :W] if False else np.repeat(n1[:, :], 2, axis=1)[:HH, :W]
body_img *= (0.94 + 0.08 * nw)[..., None]
body_img = body_img * (0.97 + 0.05 * np.repeat(n2, 2, axis=1)[:HH, :W])[..., None]
# the front faces -Y: u = 0 at angle 0 -> vertex (0, -RY) is the front, so the front is u=0 and u=1 (seam). Put the label at both
# sides of the seam by shifting: draw the label centred on u=0.0 wrapping.
def paint_label(img):
    h, w, _ = img.shape
    # label band: from z 0.03..0.092 -> v 0.25..0.78
    y0, y1 = int((1 - 0.80) * h), int((1 - 0.24) * h)
    band = hexc("#d9c58a")
    u_half = int(0.22 * w)   # label spans 44% of the circumference
    cols = np.arange(-u_half, u_half + 1) % w
    img[y0:y1, cols] = band * (0.92 + 0.08 * noise(512, 16, 5)[y0 // 1:y1, :len(cols)][..., None]) if False else band
    # thin green border lines
    for yy in (y0, y0 + 6, y1 - 7, y1 - 1):
        img[yy:yy + 3, cols] = GREEN
    # a seed packet scene: green sprig stems with leaves and a few pink/red flowers
    cx = 0
    for k in range(-3, 4):
        x = (cx + k * 52) % w
        top = y0 + 40 + (abs(k) % 3) * 12
        for y in range(top, y1 - 18):
            img[y, (x + int(3 * math.sin(y / 17 + k))) % w] = GREEN * 0.9
        for j in range(3):
            ly = top + 30 + j * 28
            disc(img, (x + 9 + 3 * j) % w, ly, 7, GREEN)
            disc(img, (x - 9 - 3 * j) % w, ly + 12, 7, GREEN)
        col = [hexc("#c4574a"), hexc("#d79a3b"), hexc("#b46a8a")][k % 3]
        disc(img, x, top, 12, col, 1.5)
        disc(img, x, top, 4, hexc("#f2e3a0"), 1.5)
    # "SEEDS" blocky title across the top of the label (stencil-ish bars), faded
    for i in range(5):
        x = int((-60 + i * 30)) % w
        img[y0 + 12:y0 + 30, x:x + 18] = hexc("#6b4a2c")
        img[y0 + 17:y0 + 22, x:x + 18] = band


paint_label(body_img)
# fade the label (ageing) and add stains
yy, xx = np.mgrid[0:HH, 0:W]
stain = noise(512, 24, 9)
stain = np.repeat(stain, 2, axis=1)[:HH, :W]
body_img = body_img * (0.92 + 0.12 * stain)[..., None] + (stain[..., None] > 0.78) * (RUST - body_img) * 0.18
# paint rubbed through to bare tin at the foot bead and the neck shoulder, plus chips
v = 1 - yy / HH
edge = np.exp(-((v - 0.07) / 0.03) ** 2) + np.exp(-((v - 0.82) / 0.03) ** 2) * 0.6 + np.exp(-(v / 0.02) ** 2)
chip = noise(512, 4, 11)
chip = np.repeat(chip, 2, axis=1)[:HH, :W]
mask = ((edge * (0.5 + chip)) > 0.9)[..., None]
body_img = np.where(mask, BARE * (0.85 + 0.2 * chip[..., None]), body_img)
# dent scuffs: a few rubbed oval patches
for (cu, cv_) in ((0.12, 0.6), (0.62, 0.38), (0.88, 0.2)):
    m = (np.hypot((xx / W - cu) * 12, (v - cv_) * 8) < 0.5)[..., None]
    body_img = np.where(m & (chip[..., None] > 0.45), BARE, body_img)
body_tex = save_img("seed_tin_body", body_img)

# Lid: green enamel, lighter rubbed rim, a fine rust speckle, a few chips
lid_img = np.ones((HH, W, 3)) * GREEN
ln = np.repeat(noise(512, 8, 21), 2, axis=1)[:HH, :W]
lid_img *= (0.9 + 0.2 * ln)[..., None]
vv = 1 - yy / HH   # v 0 at skirt hem .. 1 at top centre (z 0.039)
rim = np.exp(-((vv - 0.62) / 0.05) ** 2) + np.exp(-((vv - 0.0) / 0.03) ** 2)
lc = np.repeat(noise(512, 4, 23), 2, axis=1)[:HH, :W]
lid_img = np.where(((rim * (0.4 + lc)) > 0.85)[..., None], BARE * (0.8 + 0.25 * lc[..., None]), lid_img)
lid_img = np.where((lc > 0.93)[..., None] & (vv > 0.8)[..., None], RUST, lid_img)
# a faint pale ring of faded lettering on the dome
ring = (np.abs(np.hypot((xx / W - 0.5) * 2, (vv - 1.0) * 6) - 0.6) < 0.025)
lid_img = np.where(ring[..., None], lid_img * 0.8 + hexc("#d9c58a") * 0.2, lid_img)
lid_tex = save_img("seed_tin_lid", lid_img)

# Tag: manila card, a hand-written scribble "Seeds" in ink, a punched hole at top
tg = np.ones((128, 256, 3)) * hexc("#e6d3a3")
tn = noise(256, 8, 31)[:128, :256]
tg *= (0.92 + 0.12 * tn)[..., None]
ink = hexc("#2d2a3a")
for i, x0 in enumerate((40, 78, 108, 140, 176)):
    for t_ in np.linspace(0, 1, 40):
        x = int(x0 + 26 * t_)
        y = int(66 + 22 * math.sin(t_ * 6.28 * (1 + i % 2)) * (0.6 if i % 2 else 1) )
        tg[max(0, y - 2):y + 3, x:x + 3] = ink
disc(tg, 128, 14, 5, hexc("#5a4630"), 1.0)
tag_tex = save_img("seed_tin_tag", tg)


def mat(name, tex, rough, metal):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bs = nt.nodes["Principled BSDF"]
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = tex
    nt.links.new(t.outputs["Color"], bs.inputs["Base Color"])
    bs.inputs["Roughness"].default_value = rough
    bs.inputs["Metallic"].default_value = metal
    return m


m_body = mat("seed_tin_body", body_tex, 0.5, 0.0)
m_lid = mat("seed_tin_lid", lid_tex, 0.45, 0.0)
m_tag = mat("seed_tin_tag", tag_tex, 0.9, 0.0)
m_string = bpy.data.materials.new("seed_tin_string")
m_string.use_nodes = True
m_string.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.55, 0.42, 0.28, 1)
m_string.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 1.0
for ob, m in ((body, m_body), (lid, m_lid), (tag, m_tag), (st, m_string)):
    ob.data.materials.append(m)

# parent to one root for a single node named seed_tin; origin at the base centre, +Z up in Blender
root = bpy.data.objects.new("seed_tin", None)
bpy.context.scene.collection.objects.link(root)
for ob in (body, lid, tag, st):
    ob.parent = root

# stats
tris = 0
dg = bpy.context.evaluated_depsgraph_get()
for ob in (body, lid, tag, st):
    tris += sum(len(p.vertices) - 2 for p in ob.data.polygons)
print("seed_tin triangles:", tris)

path = os.path.join(OUT, "seed_tin.glb")
bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True,
                          export_image_format="AUTO", use_selection=False)
shutil.copy(path, os.path.join(ROOT, "assets", "props", "seed_tin.glb"))
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "seed_tin.blend"))
print("done", path)
