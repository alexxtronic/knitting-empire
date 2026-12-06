"""Five hanging chandeliers for her house (Alex, 2026-12-06: "make 5 different chandeliers ... that you
can hang from ceiling and they give off a light"), script-built from the ChatGPT sheet
`ref/chandeliers_chatgpt.png` (five in a row, left to right):

    chandelier_wagon     a dark-oak wagon wheel on three iron chains, iron straps, six candle cups
    chandelier_brass     a brass candelabra, two tiers of curved arms, cream fabric shades over bulbs
    chandelier_lantern   a wrought-iron ring hung with five glass lanterns
    chandelier_crystal   a gold two-tier chandelier with candle sleeves and crystal drops
    chandelier_rattan    a woven rattan globe lit from inside

The origin is the TOP of the ceiling cap, so each hangs DOWN from y=0 (every vertex at y <= 0 in
Godot); the front faces +Z. The game hangs them at the room's ceiling (data/furniture.json "ceiling":
true, scripts/catalog.gd CEILING_H). Glowing surfaces are materials named *_glow (a lit shade, bulb or
lantern pane) so the game can find them; the wagon wheel's candles are the game's own lit candles
(furniture.json "candles", printed as CANDLES when the wagon is built), standing in iron cups.

    Blender --background --factory-startup --python-exit-code 1 --python art/world_assets/chandeliers/build.py -- <kind> ... | all

Writes out/<kind>/<kind>.{blend,glb} (gitignored) and copies the GLB to assets/props/. Hanging pieces
aren't light-baked (like the wall pieces).
"""
import json
import math
import os
import shutil
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import craftlib as CL  # noqa: E402
import kelib as K  # noqa: E402

PROPS = os.path.join(K.PROJECT, "assets", "props")
OUT = os.path.join(HERE, "out")
TEX = os.path.join(OUT, "tex")
M = {}
INFO = {}  # printed at the end: where the game puts its lights and candles


def C(h):
    return np.array(K.hex_rgb(h))


# --- materials -----------------------------------------------------------------------------------

def metal(name, hexcol, rough, metallic):
    m = K.plain(name, hexcol, rough)
    m.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = metallic
    return m


def wood(name, base, light, dark, seed):
    i, n = CL.plank_maps(name, TEX, base=base, light=light, dark=dark, seams=0, seed=seed, knots=0)
    return K.textured(name, i, rough=0.7, normal=n, normal_strength=0.6)


def glow_tex(name, hexcol, emit, n=256):
    """A fabric or paper shade, lit from inside: a soft weave over the colour, glowing."""
    fib = K.grain_noise(n, 6.0, 1.0, 31)
    rgb = C(hexcol) * (0.93 + 0.07 * fib[..., None] + 0.04 * K.tile_noise(n, 1.6, 32)[..., None])
    return K.textured(name, K.save_image(name, rgb, TEX), 0.8, emit=emit)


def shared():
    M.clear()
    os.makedirs(TEX, exist_ok=True)
    M["oak"] = wood("chandelier_wagon_oak", "#6a4226", "#85572f", "#43271a", 61)
    M["iron"] = metal("chandelier_iron", "#2e2926", 0.5, 0.65)
    M["iron_hot"] = metal("chandelier_iron_dark", "#403632", 0.45, 0.7)
    M["brass"] = metal("chandelier_brass", "#c9a04a", 0.28, 0.85)
    M["gold"] = metal("chandelier_gold", "#d6aa4c", 0.22, 0.9)
    M["wax"] = K.plain("chandelier_wax", "#f1e6c8", 0.55)


# --- shape helpers -------------------------------------------------------------------------------

def rod(name, a, b, r1, r2, mat, verts=10):
    """A tapered rod from a (radius r1) to b (radius r2)."""
    a, b = Vector(a), Vector(b)
    d = b - a
    ob = K.cyl(name, r1, r2, d.length, (a + b) / 2, mat, verts=verts)
    ob.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    bpy.context.view_layer.update()
    return ob


def ball(name, r, loc, mat, scale=(1, 1, 1), u=12, v=8):
    return K.ball(name, r, loc, mat, scale=scale, u=u, v=v)


def lathe(name, profile, mat, loc=(0, 0, 0), steps=24, u_rep=1.0, v_rep=1.0):
    return K.lathe(name, profile, mat, steps=steps, loc=loc, u_rep=u_rep, v_rep=v_rep)


def shell(name, profile, mat, loc=(0, 0, 0), steps=24, inner=0.004):
    back = [(max(0.0, r - inner), z) for r, z in reversed(profile)]
    return K.lathe(name, list(profile) + back, mat, steps=steps, loc=loc)


def pt(R, a, z):
    return Vector((R * math.cos(a), R * math.sin(a), z))


def pipe(name, pts, r, mat, sides=8):
    return CL.tube(name, [Vector(p) for p in pts], r if isinstance(r, list) else [r] * len(pts), mat, sides=sides)


def link_chain(a, b, mat, w=0.014, r=0.0052, pitch=0.034, first=0):
    """Oval links from a to b along any direction, alternate links turned a quarter, so it hangs like a chain."""
    a, b = Vector(a), Vector(b)
    d = b - a
    n = max(1, int(round(d.length / pitch)))
    q = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    for i in range(n):
        p = a + d * ((i + 0.5) / n)
        ob = K.torus("link", w, r, (0, 0, 0), mat, major=8, minor=4)
        S = Matrix.Diagonal((1.0, 1.7 * d.length / (n * 2 * w) * 0.62, 1.0, 1.0)) if False else Matrix.Diagonal((1.0, 1.55, 1.0, 1.0))
        ob.matrix_world = Matrix.Translation(p) @ q @ Matrix.Rotation(math.radians(90 * ((i + first) % 2)), 4, "Z") @ Matrix.Rotation(math.radians(90), 4, "X") @ S
    return b


def canopy(mat, r=0.075):
    """The ceiling cap: a shallow dish whose top is the origin, with a rim and a collar."""
    lathe("cap", [(0.0, -0.05), (r * 0.55, -0.05), (r * 0.8, -0.046), (r * 0.95, -0.034), (r, -0.018), (r, 0.0), (0.0, 0.0)], mat, steps=28)
    lathe("collar", [(0.0, -0.075), (0.016, -0.075), (0.022, -0.065), (0.02, -0.05), (0.0, -0.05)], mat, steps=14)
    return -0.07


def bulb(name, loc, r=0.022):
    return ball(name, r, loc, M["bulb"], scale=(1, 1, 1.25), u=10, v=7)


# --- 1 the wagon wheel ---------------------------------------------------------------------------

WAGON_RIM_Z = -0.52  # the top of the rim
WAGON_CANDLES = []


def build_wagon():
    """A wagon wheel laid flat: oak felloes with iron tyre straps, eight spokes into a banded hub, six
    iron cups round the rim for candles, and three chains meeting in a ring under the ceiling cap."""
    R_OUT, R_IN, H = 0.42, 0.335, 0.095
    z_top, z_bot = WAGON_RIM_Z, WAGON_RIM_Z - H
    zc = (z_top + z_bot) / 2
    canopy(M["iron"], 0.07)
    # three chains: cap -> a ring -> three legs out to eyes on the rim
    junction = Vector((0, 0, -0.2))
    link_chain((0, 0, -0.07), junction + Vector((0, 0, 0.012)), M["iron"])
    K.torus("junction", 0.022, 0.006, tuple(junction), M["iron"], rot=(90, 0, 0), major=12, minor=5)
    for k in range(3):
        a = math.radians(90 + 120 * k)
        eye = pt(0.385, a, z_top + 0.012)
        link_chain(junction + Vector((0, 0, -0.01)), eye + Vector((0, 0, 0.012)), M["iron"], first=k)
        K.cyl("eye_plate", 0.03, 0.03, 0.01, (eye.x, eye.y, z_top + 0.004), M["iron"], verts=14, bevel=0.002)
        K.torus("eye", 0.014, 0.004, (eye.x, eye.y, z_top + 0.016), M["iron"], rot=(90, 0, math.degrees(a)), major=10, minor=4)
    # the rim: eight oak felloes, each a little different in tone, with a sunk groove between
    seg = 8
    for i in range(seg):
        a0, a1 = math.tau * i / seg + 0.004, math.tau * (i + 1) / seg - 0.004
        prof = []
        steps = 6
        verts, faces, uvs = [], [], []
        # build a curved block: outer arc, inner arc, top and bottom
        for j in range(steps + 1):
            a = a0 + (a1 - a0) * j / steps
            for r, z in ((R_OUT, z_bot), (R_OUT, z_top), (R_IN, z_top), (R_IN, z_bot)):
                verts.append((r * math.cos(a), r * math.sin(a), z))
        for j in range(steps):
            for s in range(4):
                s2 = (s + 1) % 4
                a_, b_ = j * 4 + s, j * 4 + s2
                faces.append((a_, (j + 1) * 4 + s, (j + 1) * 4 + s2, b_))
                uvs += [(j / steps, s / 4), ((j + 1) / steps, s / 4), ((j + 1) / steps, (s + 1) / 4), (j / steps, (s + 1) / 4)]
        # end caps
        faces.append((0, 1, 2, 3))
        uvs += [(0, 0), (0, 1), (1, 1), (1, 0)]
        e = steps * 4
        faces.append((e + 3, e + 2, e + 1, e))
        uvs += [(0, 0), (0, 1), (1, 1), (1, 0)]
        ob = CL._finish_mesh("felloe", verts, faces, uvs, M["oak"], recalc=True, smooth=False)
        _fix_normals(ob)
    # iron: a tyre band round the outside, straps over each candle cup, rivets
    lathe("tyre", [(R_OUT + 0.006, z_bot + 0.012), (R_OUT + 0.012, z_bot + 0.02), (R_OUT + 0.012, z_bot + 0.03), (R_OUT + 0.006, z_bot + 0.036), (R_OUT + 0.006, z_bot + 0.012)][:4]
          + [(R_OUT + 0.006, z_bot + 0.036)], M["iron"], steps=48)
    for k in range(6):
        a = math.tau * k / 6
        ca = pt(1, a, 0)
        # a vertical strap over the outer face and the top of the rim, and a cup on it
        s = K.box("strap_out", (0.014, 0.062, H + 0.01), (R_OUT + 0.004, 0, zc), M["iron"], bevel=0.003)
        s.rotation_euler = (0, 0, a)
        s.location = (R_OUT * math.cos(a) + 0.004 * math.cos(a), R_OUT * math.sin(a) + 0.004 * math.sin(a), zc)
        t = K.box("strap_top", (R_OUT - R_IN + 0.012, 0.062, 0.014), (0, 0, 0), M["iron"], bevel=0.003)
        t.rotation_euler = (0, 0, a)
        mid = (R_OUT + R_IN) / 2
        t.location = (mid * math.cos(a), mid * math.sin(a), z_top + 0.006)
        for dr in (-0.025, 0.02):
            rv = ball("rivet", 0.007, (0, 0, 0), M["iron_hot"], u=8, v=5)
            rr = (R_OUT + 0.012) if False else mid + dr * 2
            rv.location = (rr * math.cos(a), rr * math.sin(a), z_top + 0.014)
        rv = ball("rivet", 0.007, (0, 0, 0), M["iron_hot"], u=8, v=5)
        rv.location = ((R_OUT + 0.012) * math.cos(a), (R_OUT + 0.012) * math.sin(a), zc + 0.03)
        # the candle cup on a short stem, a little inboard of the outer edge so it stands on the strap
        rc = 0.382
        cx, cy_ = rc * math.cos(a), rc * math.sin(a)
        lathe("cup", [(0.012, z_top + 0.012), (0.02, z_top + 0.02), (0.03, z_top + 0.032), (0.046, z_top + 0.05), (0.05, z_top + 0.058), (0.04, z_top + 0.055), (0.026, z_top + 0.04), (0.0, z_top + 0.038)],
              M["iron"], loc=(cx, cy_, 0), steps=16)
        WAGON_CANDLES.append((cx, z_top + 0.052, cy_))
    # eight spokes from the hub to the inside of the rim, and a banded hub
    for k in range(8):
        a = math.tau * k / 8 + math.pi / 8
        rod("spoke", (0.065 * math.cos(a), 0.065 * math.sin(a), zc), (R_IN * math.cos(a) * 1.01, R_IN * math.sin(a) * 1.01, zc), 0.016, 0.011, M["oak"], verts=8)
    lathe("hub", [(0.07, zc - 0.07), (0.082, zc - 0.06), (0.085, zc - 0.03), (0.082, zc + 0.04), (0.074, zc + 0.07), (0.0, zc + 0.07)], M["oak"], steps=24)
    lathe("hub_bottom", [(0.0, zc - 0.082), (0.04, zc - 0.082), (0.07, zc - 0.07), (0.0, zc - 0.07)], M["iron"], steps=18)
    for dz in (-0.052, 0.055):
        K.torus("hub_band", 0.083, 0.0065, (0, 0, zc + dz), M["iron"], major=24, minor=5)
    ball("boss", 0.026, (0, 0, zc - 0.082), M["iron"], scale=(1, 1, 0.7))
    INFO["wagon"] = {"candles": [[round(x, 3), round(y, 3), round(-z, 3)] for x, y, z in WAGON_CANDLES],
                     "light": [0, round(z_top + 0.14, 3), 0]}


def _fix_normals(ob):
    """Points every face of a closed hand-built block outwards (from its own middle)."""
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()


# --- 2 the brass candelabra ----------------------------------------------------------------------

def socket_light(x, y, z, shade_mat, r_top=0.04, r_bot=0.078, h=0.105):
    """A brass socket cup, a bulb and a cream shade over it (the shade glows)."""
    lathe("socket", [(0.012, z - 0.06), (0.016, z - 0.04), (0.026, z - 0.014), (0.03, z), (0.02, z + 0.004), (0.0, z + 0.004)], M["brass"], loc=(x, y, 0), steps=14)
    bulb("bulb", (x, y, z + 0.032), 0.019)
    s = shell("shade", [(r_bot, z + 0.012), (r_top * 1.15, z + 0.012 + h * 0.65), (r_top, z + 0.012 + h)], shade_mat, loc=(x, y, 0), steps=22, inner=0.003)
    K.torus("shade_trim", r_bot, 0.0035, (x, y, z + 0.012), M["brass"], major=22, minor=4)
    rod("shade_stay", (x, y, z + 0.004), (x, y, z + 0.012 + h * 0.8), 0.003, 0.003, M["brass"], verts=5)


def build_brass():
    canopy(M["brass"], 0.075)
    shade = glow_tex("chandelier_brass_shade_glow", "#f3dcb0", 0.7)
    M["bulb"] = K.plain("chandelier_brass_bulb_glow", "#ffe2a8", 0.3, emit=3.0)
    link_chain((0, 0, -0.07), (0, 0, -0.27), M["brass"], w=0.015, r=0.0055, pitch=0.036)
    lathe("top_ball", [(0.0, -0.29), (0.022, -0.285), (0.034, -0.265), (0.03, -0.25), (0.016, -0.245), (0.0, -0.245)], M["brass"], steps=16)
    # the column: vase-turned, ending in a ball and a pointed finial
    lathe("column", [(0.0, -0.99), (0.018, -0.975), (0.03, -0.945), (0.036, -0.91), (0.026, -0.875), (0.02, -0.85), (0.022, -0.8), (0.04, -0.77),
                     (0.052, -0.74), (0.04, -0.71), (0.022, -0.69), (0.016, -0.62), (0.016, -0.5), (0.03, -0.46), (0.034, -0.42), (0.022, -0.395), (0.014, -0.38),
                     (0.014, -0.3), (0.02, -0.29), (0.0, -0.29)], M["brass"], steps=20)
    ball("finial_ball", 0.05, (0, 0, -0.935), M["brass"], u=16, v=10)
    lathe("finial_tip", [(0.0, -1.03), (0.008, -1.0), (0.02, -0.97), (0.0, -0.96)], M["brass"], steps=10)
    bulbs = []
    for tier, (n, R, z0, yaw, sr) in enumerate(((5, 0.34, -0.50, 0.0, 0.082), (5, 0.24, -0.72, math.pi / 5, 0.058))):
        # a boss where the arms leave the column
        K.torus("boss", 0.035 if tier == 0 else 0.032, 0.012, (0, 0, z0 + 0.0), M["brass"], major=20, minor=6)
        for k in range(n):
            a = yaw + math.tau * k / n
            p0, p3 = Vector((0.03 * math.cos(a), 0.03 * math.sin(a), z0)), pt(R, a, z0 - 0.045)
            p1, p2 = pt(R * 0.35, a, z0 - 0.17), pt(R * 0.92, a, z0 - 0.19)
            pipe("arm", CL.bezier(p0, p1, p2, p3, n=14), [0.011 - 0.003 * i / 14 for i in range(15)], M["brass"], sides=8)
            ball("arm_knuckle", 0.014, tuple(p3), M["brass"], u=8, v=6)
            socket_light(p3.x, p3.y, p3.z + 0.012, shade, r_top=sr * 0.52, r_bot=sr, h=sr * 1.3)
            bulbs.append(p3.z + 0.05)
    INFO["brass"] = {"light": [0, round(sum(bulbs) / len(bulbs) - 0.02, 3), 0]}


# --- 3 the iron lantern ring ---------------------------------------------------------------------

def lantern(x, y, z_top, mat_glass, scale=1.0):
    """A hanging square lantern: a pyramid roof with a ring, four corner posts, X bracing and a lit
    pane inside, a base plate. z_top is where its ring starts; it hangs below."""
    s = scale
    W, Hh = 0.092 * s, 0.17 * s
    zr = z_top - 0.02 * s  # the roof's apex
    K.torus("lantern_ring", 0.016 * s, 0.0036, (x, y, z_top - 0.013 * s), M["iron"], rot=(90, 0, 0), major=10, minor=4)
    ob = K.cyl("roof", W * 0.88, 0.016 * s, 0.05 * s, (x, y, zr - 0.04 * s), M["iron"], verts=4, rot=(0, 0, 45))
    K.cyl("roof_cap", 0.02 * s, 0.014 * s, 0.014 * s, (x, y, zr - 0.012 * s), M["iron"], verts=8)
    z0 = zr - 0.065 * s  # the roof's lip
    K.box("roof_lip", (W * 1.08, W * 1.08, 0.012 * s), (x, y, z0), M["iron"], bevel=0.003)
    zb = z0 - Hh  # the base plate
    K.box("base", (W * 1.06, W * 1.06, 0.014 * s), (x, y, zb), M["iron"], bevel=0.003)
    K.cyl("foot", 0.012 * s, 0.006 * s, 0.022 * s, (x, y, zb - 0.017 * s), M["iron"], verts=8)
    gz = (z0 + zb) / 2
    K.box("pane", (W * 0.86, W * 0.86, Hh - 0.012), (x, y, gz), mat_glass, bevel=0.004)
    for sx in (-1, 1):
        for sy in (-1, 1):
            K.box("post", (0.009 * s, 0.009 * s, Hh), (x + sx * W * 0.47, y + sy * W * 0.47, gz), M["iron"], bevel=0.0)
    # X bracing on all four faces
    for face in range(4):
        fa = face * math.pi / 2
        n = Vector((math.cos(fa), math.sin(fa), 0))
        for d in (1, -1):
            ln = math.hypot(W * 0.9, Hh - 0.02)
            ang = math.atan2(Hh - 0.02, W * 0.9)
            b = K.box("brace", (0.006 * s, ln, 0.006 * s), (0, 0, 0), M["iron"], bevel=0.0)
            # a bar lying across the face, tilted by +-ang
            b.rotation_euler = (0, 0, 0)
            m = Matrix.Translation((x + n.x * W * 0.45, y + n.y * W * 0.45, gz)) @ Matrix.Rotation(fa, 4, "Z") @ Matrix.Rotation(d * ang, 4, "X") @ Matrix.Rotation(math.radians(0), 4, "Y")
            b.matrix_world = m
    return zb - 0.03 * s


def build_lantern():
    canopy(M["iron"], 0.07)
    glass = K.plain("chandelier_lantern_glass_glow", "#ffc46a", 0.3, emit=2.6)
    link_chain((0, 0, -0.07), (0, 0, -0.30), M["iron"], w=0.015, r=0.0055, pitch=0.036)
    # the crown: a collar, four arched struts down to a plain ring, scrolls at the ring's quarters
    zc = -0.31
    lathe("hub", [(0.0, zc - 0.075), (0.02, zc - 0.07), (0.03, zc - 0.05), (0.034, zc - 0.02), (0.026, zc), (0.0, zc)], M["iron"], steps=14)
    RR, zr = 0.28, -0.46
    K.uv_box(K.torus("ring", RR, 0.012, (0, 0, zr), M["iron"], major=48, minor=7), 3)
    for k in range(4):
        a = math.tau * k / 4 + math.pi / 4
        pts = CL.bezier(Vector((0.02 * math.cos(a), 0.02 * math.sin(a), zc - 0.045)), pt(RR * 0.2, a, zc + 0.04), pt(RR * 0.95, a, zr + 0.17), pt(RR, a, zr), n=14)
        pipe("strut", pts, 0.0095, M["iron"], sides=8)
        # a scroll curling out and down from the ring at the strut's foot
        sp = [pt(RR + 0.012 + 0.03 * math.sin(t / 8 * math.pi * 1.2), a, zr + 0.025 + 0.05 * math.sin(t / 8 * math.pi) - 0.05 * (t / 8) ** 2) for t in range(9)]
        sp = [Vector(p) for p in sp]
        ball("scroll_end", 0.012, tuple(sp[-1]), M["iron"], u=8, v=6)
        pipe("scroll", sp, 0.006, M["iron"], sides=6)
    K.torus("strap", RR, 0.0045, (0, 0, zr + 0.02), M["iron_hot"], major=48, minor=4)
    for k in range(4):
        a = math.tau * k / 4 + math.pi / 4
        K.box("band", (0.03, 0.026, 0.036), (RR * math.cos(a), RR * math.sin(a), zr), M["iron_hot"], bevel=0.004).rotation_euler = (0, 0, a)
    # five lanterns on short chains, the middle ones lowest
    drops = [0.10, 0.20, 0.30, 0.20, 0.10]
    bottoms = []
    for k, drop in enumerate(drops):
        a = -math.pi / 2 + math.radians(-72 + 36 * k) * 1.0 if False else math.tau * k / 5 + math.pi / 2
        ax = pt(RR, a, zr - 0.012)
        ring_z = zr - 0.02 - drop
        K.torus("hook", 0.009, 0.0035, (ax.x, ax.y, zr - 0.008), M["iron"], rot=(90, 0, math.degrees(a)), major=8, minor=4)
        link_chain((ax.x, ax.y, zr - 0.012), (ax.x, ax.y, ring_z + 0.006), M["iron"], w=0.008, r=0.003, pitch=0.021, first=k)
        zb = lantern(ax.x, ax.y, ring_z, glass, scale=1.0 if k in (0, 2, 4) else 0.86)
        bottoms.append(zb)
    INFO["lantern"] = {"light": [0, round(zr - 0.2, 3), 0]}


# --- 4 the crystal chandelier --------------------------------------------------------------------

def crystal(x, y, z, size=1.0):
    """One teardrop prism hanging from its eye at z: a six-sided faceted drop."""
    s = size
    lathe("drop", [(0.0, z - 0.06 * s), (0.007 * s, z - 0.05 * s), (0.0125 * s, z - 0.033 * s), (0.0135 * s, z - 0.019 * s), (0.009 * s, z - 0.006 * s), (0.0, z)],
          M["crystal"], loc=(x, y, 0), steps=6)
    K.torus("drop_eye", 0.0045, 0.0014, (x, y, z + 0.002), M["gold"], rot=(90, 0, 0), major=6, minor=3)


def candle_arm(a, R, z0, drop, flames, curl=0.0):
    """A scrolled gold arm out from the stem to a drip pan, a cream sleeve and a flame bulb."""
    p0 = Vector((0.025 * math.cos(a), 0.025 * math.sin(a), z0))
    p3 = pt(R, a, z0 - drop)
    p1, p2 = pt(R * 0.3, a, z0 - drop * 1.9), pt(R * 0.85, a, z0 - drop * 2.0)
    pipe("arm", CL.bezier(p0, p1, p2, p3, n=14), [0.0075 - 0.002 * i / 14 for i in range(15)], M["gold"], sides=6)
    # a little curl of wire over the arm
    cp = [pt(R * (0.55 + 0.4 * t / 8), a, z0 - drop * 1.65 + 0.045 * math.sin(math.pi * t / 8)) for t in range(9)]
    pipe("scroll", cp, 0.0035, M["gold"], sides=5)
    lathe("pan", [(0.01, p3.z), (0.024, p3.z + 0.008), (0.042, p3.z + 0.022), (0.044, p3.z + 0.03), (0.03, p3.z + 0.026), (0.016, p3.z + 0.02), (0.0, p3.z + 0.02)], M["gold"], loc=(p3.x, p3.y, 0), steps=16)
    lathe("sleeve", [(0.021, p3.z + 0.02), (0.022, p3.z + 0.075), (0.02, p3.z + 0.085), (0.0, p3.z + 0.085)], M["wax"], loc=(p3.x, p3.y, 0), steps=12)
    ball("flame", 0.014, (p3.x, p3.y, p3.z + 0.112), M["flame"], scale=(1, 1, 1.9), u=8, v=6)
    flames.append(p3.z + 0.11)
    return p3


def build_crystal():
    canopy(M["gold"], 0.07)
    M["crystal"] = K.plain("chandelier_crystal_drop", "#dcecf4", 0.06, alpha=0.5)
    M["flame"] = K.plain("chandelier_crystal_flame_glow", "#ffd88a", 0.3, emit=3.2)
    link_chain((0, 0, -0.07), (0, 0, -0.22), M["gold"], w=0.014, r=0.0052, pitch=0.034)
    # the stem: a hanging scroll cap, then two tiers joined by a faceted crystal baluster
    lathe("stem_top", [(0.0, -0.31), (0.012, -0.3), (0.026, -0.275), (0.03, -0.25), (0.016, -0.232), (0.0, -0.225)], M["gold"], steps=14)
    # two scrolled brackets under the chain, as in the picture
    for sgn in (-1, 1):
        pipe("bracket", CL.bezier(Vector((0, 0, -0.235)), Vector((sgn * 0.05, 0, -0.2)), Vector((sgn * 0.07, 0, -0.25)), Vector((sgn * 0.045, 0, -0.29)), n=10), 0.005, M["gold"], sides=6)
    lathe("upper_col", [(0.0, -0.5), (0.012, -0.495), (0.026, -0.475), (0.022, -0.45), (0.012, -0.43), (0.014, -0.33), (0.024, -0.31), (0.0, -0.31)], M["gold"], steps=16)
    lathe("balu", [(0.0, -0.66), (0.012, -0.655), (0.028, -0.62), (0.036, -0.585), (0.028, -0.55), (0.012, -0.52), (0.0, -0.5)], M["crystal"], steps=8)
    lathe("mid_col", [(0.0, -0.72), (0.014, -0.715), (0.03, -0.69), (0.024, -0.665), (0.012, -0.655), (0.0, -0.655)], M["gold"], steps=16)
    flames = []
    # upper tier: four arms; lower tier: five longer ones
    tiers = ((4, 0.22, -0.42, 0.05, math.pi / 4), (5, 0.37, -0.69, 0.07, math.pi / 5 * 0.0))
    for n, R, z0, drop, yaw in tiers:
        K.torus("tier_collar", 0.03, 0.01, (0, 0, z0 + 0.008), M["gold"], major=16, minor=5)
        for k in range(n):
            a = yaw + math.tau * k / n
            p3 = candle_arm(a, R, z0, drop, flames)
            # drops: a string of three along the arm's underside and one at the pan
            for j, t in enumerate((0.5, 0.78)):
                crystal(math.cos(a) * R * t, math.sin(a) * R * t, z0 - drop * 1.7 * (1 - abs(t - 0.5)) - 0.025 + 0.01, size=1.6)
            crystal(p3.x, p3.y, p3.z - 0.004, size=2.1)
    # the long drop hanging from the bottom, a ball on top, and a strand up the column
    ball("bottom_ball", 0.026, (0, 0, -0.735), M["gold"], u=12, v=8)
    lathe("long_drop", [(0.0, -1.05), (0.01, -1.03), (0.03, -0.93), (0.04, -0.86), (0.028, -0.8), (0.0, -0.76)], M["crystal"], steps=6)
    for k in range(5):
        a = math.tau * k / 5
        crystal(0.06 * math.cos(a), 0.06 * math.sin(a), -0.74, size=2.2)
    for k in range(6):
        a = math.tau * k / 6 + 0.3
        crystal(0.04 * math.cos(a), 0.04 * math.sin(a), -0.5, size=1.6)
    INFO["crystal"] = {"light": [0, round(sum(flames) / len(flames) + 0.05, 3), 0]}


# --- 5 the rattan globe --------------------------------------------------------------------------

def band(name, pts, w, mat):
    """A flat reed strap along pts."""
    return CL.tube(name, pts, [w] * len(pts), mat, sides=6, v_scale=8.0, flat=0.45)


def build_rattan():
    M["rattan"] = K.textured("chandelier_rattan", CL.wicker_maps("chandelier_rattan", TEX)[0], 0.75, normal=CL.wicker_maps("chandelier_rattan", TEX)[1], normal_strength=0.8)
    M["inner"] = K.plain("chandelier_rattan_inner_glow", "#ffbf6e", 0.5, emit=2.4)
    canopy(M["brass"], 0.07)
    link_chain((0, 0, -0.07), (0, 0, -0.29), M["brass"], w=0.014, r=0.0052, pitch=0.034)
    R, zc = 0.285, -0.29 - 0.285 * 0.97
    # a brass collar and a woven cap where the chain enters
    lathe("collar", [(0.0, -0.31), (0.03, -0.305), (0.04, -0.285), (0.034, -0.265), (0.0, -0.265)], M["brass"], steps=14)
    # the lit core: a warm ball, seen through the gaps
    ball("inner", R * 0.88, (0, 0, zc), M["inner"], u=24, v=14)
    ball("socket", 0.03, (0, 0, zc + R * 0.5), M["brass"], u=10, v=6)
    # lattice: two crossing sets of diagonal straps (left- and right-handed), pole to pole, on the sphere
    nb = 11
    for hand in (1, -1):
        for k in range(nb):
            ph = math.tau * k / nb
            pts = []
            for j in range(33):
                t = j / 32
                th = math.radians(14 + 152 * t)  # polar angle from the top
                az = ph + hand * 2.1 * (t - 0.5) * math.pi
                pts.append(Vector((R * math.sin(th) * math.cos(az), R * math.sin(th) * math.sin(az), zc + R * math.cos(th) * 0.97)))
            band("strap", pts, 0.0105, M["rattan"])
    # the horizontal hoops that bind it: a thick one at the equator, two either side, a rim round the top and bottom openings
    for polar, w in ((90, 0.016), (62, 0.012), (118, 0.012), (36, 0.012), (144, 0.012)):
        th = math.radians(polar)
        rr = R * math.sin(th) * 1.012
        pts = [Vector((rr * math.cos(math.tau * i / 40), rr * math.sin(math.tau * i / 40), zc + R * math.cos(th) * 0.97)) for i in range(41)]
        band("hoop", pts[:-1] + [pts[0]], w, M["rattan"])
    # a woven plug closing the bottom and a wider cap on top
    lathe("bottom", [(0.0, zc - R * 0.97 - 0.006), (0.03, zc - R * 0.97 - 0.002), (0.062, zc - R * 0.93), (0.0, zc - R * 0.9)], M["rattan"], steps=18, u_rep=3, v_rep=1)
    lathe("top_cap", [(0.07, zc + R * 0.9), (0.06, zc + R * 0.97), (0.04, zc + R * 0.99 + 0.014), (0.0, zc + R * 0.99 + 0.016)], M["rattan"], steps=18, u_rep=3, v_rep=1)
    INFO["rattan"] = {"light": [0, round(zc, 3), 0]}


KINDS = {"wagon": build_wagon, "brass": build_brass, "lantern": build_lantern, "crystal": build_crystal, "rattan": build_rattan}
BUDGET = {"wagon": 14000, "brass": 14000, "lantern": 14000, "crystal": 14000, "rattan": 14000}


def make(kind):
    name = "chandelier_" + kind
    K.reset(name)
    shared()
    KINDS[kind]()
    bpy.context.view_layer.update()
    out = os.path.join(OUT, name)
    K.finish(name, out, max_tris=BUDGET[kind])
    # Godot's axes: x, up, -y (front -Y here is +Z there)
    print("CHANDELIER", kind, json.dumps(INFO.get(kind, {})))
    os.makedirs(PROPS, exist_ok=True)
    shutil.copy(os.path.join(out, name + ".glb"), os.path.join(PROPS, name + ".glb"))
    print("COPIED", name)


args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
for k in (list(KINDS) if args == ["all"] else args):
    make(k)
