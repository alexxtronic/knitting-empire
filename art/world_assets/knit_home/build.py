"""The five things Nora knits for her house (Alex, 2026-12-09; scripts/knit_home.gd): a rectangular
rug like Gran's, a round rug worked in rounds, a cushion in a knitted case, a throw folded in thirds
and a wall tapestry on a dowel with a row of tassels.

Each is one mesh with a few materials:
  <id>_knit    the knitted cloth. Its UVs run 0..1 over the whole piece of knitting (u across the
               stitches of a row, v down the rows; the round rug's are flat across its disc and the
               game's shader winds the rounds itself). The game swaps this material for
               shaders/knit_home.gdshader with a colour map made from her yarn, one texel a stitch.
               The texture baked in here is only the default look (god mode, Blender's review).
  <id>_trim    tassels, fringe, cord and piping: a pale plied-yarn texture the game tints.
  <id>_wood    the tapestry's dowel and peg, the cushion's buttons.

    Blender --background --factory-startup --python-exit-code 1 --python art/world_assets/knit_home/build.py [-- id ...]

Writes out/<id>/<id>.glb (+ .blend, stats.json) and copies the GLB to assets/props/. Front faces -Y
here (+Z in Godot); metres. GRIDS (stitches across, rows) must match data/knit_home.json "grid".
"""
import math
import os
import random
import shutil
import sys

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import craftlib as CL  # noqa: E402
import kelib as K  # noqa: E402
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "house_furniture"))
import knit  # noqa: E402

PROPS = os.path.join(K.PROJECT, "assets", "props")
GRIDS = {"knit_rug": (88, 60), "knit_rug_round": (212, 34), "knit_cushion": (40, 40), "knit_blanket": (50, 122), "knit_tapestry": (62, 88)}
ITEM = ""
TEX = ""


# --- materials -----------------------------------------------------------------------------------

def default_pattern(cols, rows, border=4):
    """The default look: plain with a frame and a few stripes (True = the contrast yarn)."""
    p = np.zeros((rows, cols), dtype=bool)
    p[border, border:cols - border] = p[rows - 1 - border, border:cols - border] = True
    p[border:rows - border, border] = p[border:rows - border, cols - 1 - border] = True
    for r in range(border + 6, rows - border - 6, 8):
        p[r, border + 4:cols - border - 4] = True
    return p


def knit_mat(cols, rows, px=8, round_=False):
    if round_:
        n = 512
        yy, xx = np.mgrid[0:n, 0:n]
        r = np.hypot(xx - n / 2, yy - n / 2) / (n / 2)
        ring = np.floor(r * rows).astype(int)
        base, alt = CL.C("#e9dfc8"), CL.C("#b9a886")
        rgb = np.where((ring % 6 == 5)[..., None], alt, base) * (0.9 + 0.1 * np.cos(r * rows * 2 * np.pi))[..., None]
        hgt = 0.5 + 0.5 * np.cos(r * rows * 2 * np.pi)
    else:
        rgb, hgt = knit.stitch_maps(default_pattern(cols, rows), (CL.C("#e9dfc8"), CL.C("#b9a886")), px=px)
    img = K.save_image(ITEM + "_knit", rgb, TEX)
    nm = K.save_image(ITEM + "_knit_n", K.normal_from_height(hgt, 2.0), TEX)
    return K.textured(ITEM + "_knit", img, rough=1.0, normal=nm, normal_strength=1.0)


def trim_mat():
    ci, cn = CL.yarn_maps(ITEM + "_trim", TEX, "#f1ece2", plies=5, twists=1.5)
    return K.textured(ITEM + "_trim", ci, rough=1.0, normal=cn, normal_strength=1.0)


def wood_mat():
    i, n = CL.plank_maps(ITEM + "_wood", TEX, base="#b0703a", light="#cf9150", dark="#7c4a22", seams=0, knots=0, seed=7)
    return K.textured(ITEM + "_wood", i, rough=0.6, normal=n, normal_strength=0.6)


# --- meshes --------------------------------------------------------------------------------------

def shell(name, top, bot, uv, mat):
    """A closed slab of cloth from two grids of points (rows of columns): `top` and `bot`, with the
    same UV for both (godot-style: v down the rows), joined round the edge."""
    ny, nx = len(top) - 1, len(top[0]) - 1
    w = nx + 1
    verts = [p for row in top for p in row] + [p for row in bot for p in row]
    uvv = [uv[j][i] for j in range(ny + 1) for i in range(nx + 1)] * 2
    off = (ny + 1) * w
    faces = []
    for j in range(ny):
        for i in range(nx):
            a, b, c, d = j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i
            faces.append((a, b, c, d))
            faces.append((off + d, off + c, off + b, off + a))
    ring = [i for i in range(nx)] + [nx + j * w for j in range(ny)] + [ny * w + nx - i for i in range(nx)] + [(ny - j) * w for j in range(ny)]
    for n, k in enumerate(ring):
        k2 = ring[(n + 1) % len(ring)]
        faces.append((k, off + k, off + k2, k2))
    uvs = [(uvv[k][0], 1.0 - uvv[k][1]) for f in faces for k in f]
    return CL._finish_mesh(name, verts, faces, uvs, mat, recalc=True)


def tassel(name, mat, loc, length, rot, rng, flat=1.0):
    """A wrapped head and a skirt of strands (lathed, its own +Z along the tassel)."""
    prof = [(0.0, 0.0), (0.017, 0.007), (0.019, 0.026), (0.011, 0.036), (0.021, 0.058), (0.028, length), (0.0, length)]
    t = K.lathe(name, prof, mat, steps=8, loc=loc, v_rep=2.0, sharp=60)
    t.rotation_euler = rot
    t.scale = (flat, 1.0, 1.0)
    return t


def knit_rug():
    """2.2 x 1.5 m of chunky knitting lying flat, a little uneven, its edge rolled soft; the ribbed
    border stands a few millimetres proud. A row of tassels at each short end, as on Gran's rug."""
    L, W, top, low = 2.2, 1.5, 0.026, 0.002
    cols, rows = GRIDS[ITEM]
    mat, trim = knit_mat(cols, rows), trim_mat()
    nx, ny = 26, 18
    rng = random.Random(11)
    T, B, UV = [], [], []
    for j in range(ny + 1):
        tr, br, ur = [], [], []
        for i in range(nx + 1):
            u, v = i / nx, j / ny
            x, y = (u - 0.5) * L, (0.5 - v) * W
            e = min(u, 1 - u) * L, min(v, 1 - v) * W
            d = min(e)                                         # metres in from the edge
            z = top + (0.004 if d < 0.1 else 0.0) + (rng.uniform(-0.002, 0.003) if d > 0.001 else 0.0)
            if d < 0.001:                                      # the selvedge rolls down
                z = 0.016
                x += math.copysign(0.006, x) * (e[0] < 0.001)
                y += math.copysign(0.006, y) * (e[1] < 0.001)
            tr.append((x, y, z))
            br.append((x, y, low))
            ur.append((u, v))
        T.append(tr), B.append(br), UV.append(ur)
    shell("knit", T, B, UV, mat)
    count = 13
    for end in (-1, 1):
        for k in range(count):
            y = (k / (count - 1) - 0.5) * (W - 0.08)
            tassel("tassel", trim, (end * (L / 2 + 0.002), y, 0.019), rng.uniform(0.15, 0.17),
                   (0.0, math.radians(90) * end, math.radians(rng.uniform(-7, 7))), rng, flat=0.62)


def knit_rug_round():
    """1.7 m across, worked in rounds from the middle: a low dome of a few millimetres where the
    rounds pull, and a plied cord whipped round the rim."""
    R, top, low = 0.85, 0.024, 0.002
    cols, rows = GRIDS[ITEM]
    mat, trim = knit_mat(cols, rows, round_=True), trim_mat()
    rings, segs = 12, 56
    rng = random.Random(5)
    verts, uvv, faces = [(0.0, 0.0, top + 0.004)], [(0.5, 0.5)], []
    for k in range(1, rings + 1):
        r = R * k / rings
        for s in range(segs):
            a = 2 * math.pi * s / segs
            z = top + 0.004 * (1 - k / rings) + rng.uniform(-0.0015, 0.002)
            if k == rings:
                z = 0.015
            verts.append((r * math.cos(a), r * math.sin(a), z))
            uvv.append((0.5 + 0.5 * k / rings * math.cos(a), 0.5 - 0.5 * k / rings * math.sin(a)))
    for s in range(segs):
        faces.append((0, 1 + s, 1 + (s + 1) % segs))
    for k in range(1, rings):
        for s in range(segs):
            a, b = 1 + (k - 1) * segs + s, 1 + (k - 1) * segs + (s + 1) % segs
            faces.append((a, a + segs, b + segs, b))
    lowv = len(verts)
    for s in range(segs):                                       # the skirt under the rim, and the underside
        a = 2 * math.pi * s / segs
        verts.append(((R + 0.004) * math.cos(a), (R + 0.004) * math.sin(a), low))
        uvv.append(uvv[1 + (rings - 1) * segs + s])
    for s in range(segs):
        a, b = 1 + (rings - 1) * segs + s, 1 + (rings - 1) * segs + (s + 1) % segs
        faces.append((a, lowv + s, lowv + (s + 1) % segs, b))
    faces.append(tuple(lowv + segs - 1 - s for s in range(segs)))
    uvs = [(uvv[k][0], 1.0 - uvv[k][1]) for f in faces for k in f]
    CL._finish_mesh("knit", verts, faces, uvs, mat, recalc=True)
    path = [(R * math.cos(2 * math.pi * s / 64), R * math.sin(2 * math.pi * s / 64), 0.014) for s in range(65)]
    CL.tube("cord", path, [0.013] * len(path), trim, sides=7, v_scale=9.0, caps=False)


def knit_cushion():
    """A 46 cm pillow in a knitted case: plump in the middle, pinched at the corners, a piped seam
    round the edge, and across the top a buttoned flap (the case's opening) with three wooden buttons."""
    S, H = 0.46, 0.15
    cols, rows = GRIDS[ITEM]
    mat, trim, wood = knit_mat(cols, rows, px=10), trim_mat(), wood_mat()
    n = 20
    rng = random.Random(3)
    FLAP = 0.27                                                  # the flap's lip, as v down from the back edge

    def pt(a, b, side):
        x = a * S / 2 * (1 - 0.045 * (1 - b * b))               # the edges draw in between the corners
        y = b * S / 2 * (1 - 0.045 * (1 - a * a))
        puff = ((1 - a * a) * (1 - b * b)) ** 0.34
        if side > 0:
            z = 0.062 + (H - 0.062) * puff
            v = (1 - b) / 2
            lip = 1.0 / (1.0 + math.exp((v - FLAP) * 90))        # the flap lies over the rest
            z += 0.005 * lip * puff ** 0.5 + rng.uniform(-0.0008, 0.0008) * puff
        else:
            z = 0.058 - 0.056 * puff ** 0.22                     # it rests on its underside
        return (x, y, z)

    T = [[pt(-1 + 2 * i / n, 1 - 2 * j / n, 1) for i in range(n + 1)] for j in range(n + 1)]
    B = [[pt(-1 + 2 * i / n, 1 - 2 * j / n, -1) for i in range(n + 1)] for j in range(n + 1)]
    UV = [[(i / n, j / n) for i in range(n + 1)] for j in range(n + 1)]
    shell("knit", T, B, UV, mat)
    edge = [T[0][i] for i in range(n)] + [T[j][n] for j in range(n)] + [T[n][n - i] for i in range(n)] + [T[n - j][0] for j in range(n)]
    path = [(x * 1.004, y * 1.004, 0.060) for x, y, _ in edge]
    path.append(path[0])
    CL.tube("piping", path, [0.0075] * len(path), trim, sides=6, v_scale=14.0, caps=False)
    for a in (-0.52, 0.0, 0.52):                                 # buttons through the flap, just above its lip
        b = 1 - 2 * (FLAP - 0.075)
        x, y, z = pt(a, b, 1)
        dz = (pt(a, b + 0.02, 1)[2] - pt(a, b - 0.02, 1)[2]) / (0.04 * S / 2)
        tilt = math.atan(dz)
        K.cyl("button", 0.019, 0.019, 0.006, (x, y, z + 0.004), wood, verts=14, rot=(math.degrees(tilt), 0, 0), bevel=0.002, seg=1)
        for sx in (-1, 1):                                       # the yarn that sews it on
            CL.tube("thread", [(x + sx * 0.005, y - 0.006, z + 0.0078), (x + sx * 0.005, y + 0.006, z + 0.0078)], [0.0016, 0.0016], trim, sides=4, caps=True)


def knit_blanket():
    """A throw 0.6 m wide and about 1.5 m long, folded in thirds and laid down: the layers lie
    loosely on one another with rounded folds front and back, the top layer's fringed end at the
    front hanging over the fold beneath it, the bottom layer's on the floor behind."""
    Wd, L3, gap, t = 0.60, 0.46, 0.027, 0.014
    cols, rows = GRIDS[ITEM]
    mat, trim = knit_mat(cols, rows), trim_mat()
    r = gap / 2
    z1 = t / 2 + 0.004
    # the centre line in (y, z): bottom back -> front, fold, middle front -> back, fold, top back -> front
    path = []
    seg = 12
    for k in range(seg + 1):
        path.append((L3 / 2 - L3 * k / seg, z1))
    for k in range(1, 8):
        a = math.pi * k / 8
        path.append((-L3 / 2 - r * math.sin(a), z1 + r - r * math.cos(a)))
    for k in range(1, seg + 1):
        path.append((-L3 / 2 + L3 * k / seg, z1 + gap))
    for k in range(1, 8):
        a = math.pi * k / 8
        path.append((L3 / 2 + r * math.sin(a), z1 + gap + r - r * math.cos(a)))
    for k in range(1, seg + 1):
        path.append((L3 / 2 - (L3 - 0.012) * k / seg, z1 + 2 * gap))
    lens = [0.0]
    for a, b in zip(path, path[1:]):
        lens.append(lens[-1] + math.hypot(b[0] - a[0], b[1] - a[1]))
    nx = 12
    rng = random.Random(8)
    T, B, UV = [], [], []
    for j, (y, z) in enumerate(path):
        y0, zp = path[max(j - 1, 0)]
        y1, zn = path[min(j + 1, len(path) - 1)]
        ty, tz = y1 - y0, zn - zp
        ln = math.hypot(ty, tz)
        ny_, nz_ = -tz / ln, ty / ln                             # the cloth's normal in the (y, z) plane
        if j <= seg:                                             # the bottom layer runs toward -y: flip so +n is up
            pass
        tr, br, ur = [], [], []
        for i in range(nx + 1):
            u = i / nx
            x = (u - 0.5) * Wd
            layer = 0 if j <= seg else (1 if j <= 2 * seg + 7 else 2)
            wob = 0.004 * math.sin(u * 7.0 + layer * 2.1) * (1 if layer else 0) + rng.uniform(-0.001, 0.001)
            xo = 0.006 * math.sin(lens[j] * 9.0 + layer) * (u - 0.5) * 2   # the edges don't stack dead true
            c = (x + xo, y, z + wob * (layer > 0))
            e = t / 2 * (0.55 if i in (0, nx) else 1.0)          # thinner at the selvedge: a soft edge
            tr.append((c[0], c[1] + ny_ * e, c[2] + nz_ * e))
            br.append((c[0], c[1] - ny_ * e, c[2] - nz_ * e))
            ur.append((u, lens[j] / lens[-1]))
        T.append(tr), B.append(br), UV.append(ur)
    shell("knit", T, B, UV, mat)
    n = 19
    ye, ze = path[-1]
    for k in range(n):                                           # the top end's fringe, over the front fold
        x = (k / (n - 1) - 0.5) * (Wd - 0.03)
        j = rng.uniform(-0.004, 0.004)
        pts = [(x, ye + 0.004, ze), (x + j, ye - 0.016, ze - 0.004), (x + j * 2, ye - 0.030, ze - 0.022), (x + j * 2.5, ye - 0.034, ze - 0.05 - rng.uniform(0, 0.012))]
        CL.tube("fringe", pts, [0.0045, 0.0045, 0.0042, 0.0036], trim, sides=5, v_scale=18.0)
    ys, zs = path[0]
    for k in range(n):                                           # the bottom end's fringe, on the floor behind
        x = (k / (n - 1) - 0.5) * (Wd - 0.03)
        j = rng.uniform(-0.006, 0.006)
        pts = [(x, ys - 0.004, zs), (x + j, ys + 0.03, 0.006), (x + j * 2, ys + 0.062 + rng.uniform(0, 0.012), 0.0045)]
        CL.tube("fringe", pts, [0.0045, 0.0043, 0.0036], trim, sides=5, v_scale=18.0)


def knit_tapestry():
    """A knitted hanging 0.78 m wide and about a metre long: its top edge is a sleeve over a wooden
    dowel with turned ends, a plied cord runs from the dowel up to a peg in the wall, and nine
    tassels hang along the bottom edge. It hangs nearly flat, bellying a few millimetres.
    The wall is at y = +0.04; z = 0 is the tassels' tips."""
    Wd, Ht, drop = 0.78, 1.06, 0.135
    cols, rows = GRIDS[ITEM]
    mat, trim, wood = knit_mat(cols, rows), trim_mat(), wood_mat()
    rd = 0.014                                                   # the dowel
    zt = drop + Ht                                               # the dowel's centre height
    yc = 0.012
    nx, ny, t = 14, 22, 0.007
    sleeve = 4                                                   # rows of the grid that go over the dowel
    T, B, UV = [], [], []
    rng = random.Random(2)
    for j in range(ny + 1):
        tr, br, ur = [], [], []
        for i in range(nx + 1):
            u, v = i / nx, j / ny
            x = (u - 0.5) * Wd
            if j < sleeve:                                       # over the dowel, from its back to its front
                a = math.pi * (1 - j / sleeve)                   # pi (back) .. 0 (front)
                y, z = yc - (rd + t / 2) * math.cos(a), zt + (rd + t / 2) * math.sin(a)
                n = (0.0, -math.cos(a), math.sin(a))
            else:
                f = (j - sleeve) / (ny - sleeve)
                z = zt - f * Ht
                belly = 0.006 * math.sin(f * math.pi) * math.cos((u - 0.5) * math.pi)
                curl = 0.010 * f ** 3 * (abs(u - 0.5) * 2) ** 2  # the bottom corners curl forward a touch
                y = yc - (rd + t / 2) - belly - curl + 0.002 * math.sin(f * 11 + u * 5)
                x *= 1.0 - 0.012 * math.sin(f * math.pi)         # the sides draw in a hair, as knitting does
                n = (0.0, -1.0, 0.0)
            e = t / 2
            tr.append((x + n[0] * e, y + n[1] * e, z + n[2] * e))
            br.append((x - n[0] * e, y - n[1] * e, z - n[2] * e))
            ur.append((u, v))
        T.append(tr), B.append(br), UV.append(ur)
    shell("knit", T, B, UV, mat)
    half = Wd / 2 + 0.07
    K.cyl("dowel", rd, rd, half * 2, (0, yc, zt), wood, verts=12, rot=(0, 90, 0))
    for sx in (-1, 1):
        K.ball("finial", 0.024, (sx * (half + 0.012), yc, zt), wood, u=12, v=8)
        K.cyl("collar", 0.019, 0.019, 0.01, (sx * (half - 0.006), yc, zt), wood, verts=12, rot=(0, 90, 0))
    peg_z = zt + 0.2
    K.cyl("peg", 0.011, 0.013, 0.05, (0, 0.016, peg_z), wood, verts=10, rot=(90, 0, 0))
    K.ball("pegknob", 0.016, (0, -0.012, peg_z), wood, u=10, v=6)
    for sx in (-1, 1):                                           # the cord: tied round the dowel, up over the peg
        x0 = sx * (Wd / 2 + 0.03)
        pts = [Vector((x0, yc, zt + rd)), Vector((x0 * 0.66, yc - 0.004, zt + rd + 0.072)), Vector((x0 * 0.33, 0.004, zt + rd + 0.134)), Vector((0, 0.002, peg_z + 0.012))]
        CL.tube("cord", pts, [0.005] * 4, trim, sides=6, v_scale=16.0)
        K.torus("tie", rd + 0.004, 0.005, (x0, yc, zt), trim, rot=(0, 90, 0), major=12, minor=5)
    count = 9
    yb = yc - (rd + t / 2) - 0.004
    for k in range(count):
        x = (k / (count - 1) - 0.5) * (Wd - 0.06) * 0.988
        tassel("tassel", trim, (x, yb, drop + 0.004), drop - 0.004 + rng.uniform(-0.008, 0.0), (math.radians(180 + rng.uniform(-3, 3)), 0, 0), rng)


BUILDERS = {"knit_rug": knit_rug, "knit_rug_round": knit_rug_round, "knit_cushion": knit_cushion,
            "knit_blanket": knit_blanket, "knit_tapestry": knit_tapestry}


def main(item):
    global ITEM, TEX
    ITEM = item
    TEX = os.path.join(HERE, "out", item, "tex")
    K.reset(item)
    BUILDERS[item]()
    bpy.context.view_layer.update()
    bpy.context.preferences.filepaths.save_version = 0
    K.finish(item, os.path.join(HERE, "out", item))
    shutil.copy(os.path.join(HERE, "out", item, item + ".glb"), os.path.join(PROPS, item + ".glb"))
    print("BUILT", item, open(os.path.join(HERE, "out", item, "stats.json")).read())


names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(BUILDERS)
for nm in names:
    main(nm)
