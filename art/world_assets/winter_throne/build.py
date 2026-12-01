"""The Spirit of Winter's throne (Alex, 2026-12-01: "Spirit of Winter usually sitting on a large wooden
throne when she comes to him (make it in blender with kiln workflow)"). It stands in Rimefall, the ice
hamlet (data/hamlets.json "throne"), and he sits on it (scripts/winter_spirit.gd).

Built like a real joined chair, large: the back posts run from the floor to the finials in one piece, the
front legs rise to carry the arms, the seat boards lie on four aprons tenoned into the legs, low side and
back stretchers brace it, and the arms are tenoned into the back posts with a panel under each. It stands
on a dais of boards on a frame, so his feet rest on the dais when he sits. Weathered dark oak with
wooden pegs at the joints, a birch snowflake let into the crest rail, and a white sheepskin thrown over the
left arm. Script-built and painted (numpy maps), like cozy_decor.

The seat's numbers come from his SitIdle loop (assets/winter_hyper_eyes.glb): seated, his soles are
0.37 m under his origin and his hips 0.32 m behind it, so the seat top is SEAT_H above the dais and the
game sets his origin at SIT (in the throne's space) - see winter_throne_log.md.

Front faces -Y here (+Z in Godot); the origin is on the floor under the middle of the dais.

    Blender --background --factory-startup --python-exit-code 1 --python art/world_assets/winter_throne/build.py [-- --render]

Writes out/winter_throne.{blend,glb} (gitignored) and copies the GLB to assets/props/; --render also
writes review renders (review.py).
"""
import math
import os
import random
import shutil
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import craftlib as CL  # noqa: E402
import kelib as K  # noqa: E402

NAME = "winter_throne"
OUT = os.path.join(HERE, "out")
TEX = os.path.join(OUT, "tex")
PROPS = os.path.join(K.PROJECT, "assets", "props")

DAIS_W, DAIS_D, DAIS_H = 1.70, 1.45, 0.16
Z0 = DAIS_H                 # the throne stands on the dais
SEAT_H = 0.38               # seat top above the dais: his soles sit 0.37 m under his origin
SEAT_TOP = Z0 + SEAT_H
ARM_Z = SEAT_TOP + 0.28     # the arms' top
POST_X = 0.60               # the legs' and posts' centres, each side
FRONT_Y, BACK_Y = -0.34, 0.36
LEG = 0.11                  # front legs, square
POST = 0.14                 # back posts, square
POST_TOP = 2.42
SIT = (0.0, -0.14, SEAT_TOP)  # where his origin goes (Godot: x, SEAT_TOP, 0.14 toward the front)


def C(h):
    return np.array(K.hex_rgb(h))


def oak():
    col, nrm = CL.plank_maps("throne_oak", TEX, base="#6f4a2d", light="#946640", dark="#3d2616", knots=2, n=512, seed=17)
    return K.textured("throne_oak", col, rough=0.78, normal=nrm, normal_strength=0.8)


def oak_end():
    col, nrm = CL.endgrain_maps("throne_endgrain", TEX, base="#7b5534", light="#9a6f47", dark="#3d2616")
    return K.textured("throne_endgrain", col, rough=0.8, normal=nrm, normal_strength=0.6)


def birch():
    g = K.grain_noise(256, 16.0, 1.6, 5)
    rgb = CL.mix(C("#e8dfcd"), C("#cfc2a8"), g[..., None] * 0.6)
    return K.textured("throne_birch", K.save_image("throne_birch", rgb, TEX), rough=0.6)


def fur():
    """Sheepskin: cream locks, streaky and soft, darker in the hollows between them."""
    n = 512
    locks = K.tile_noise(n, 1.1, 31)
    streak = K.grain_noise(n, 10.0, 1.0, 32)
    t = np.clip(locks * 0.6 + streak * 0.6 - 0.1, 0, 1)
    rgb = CL.mix(C("#b9ab92"), C("#f2ebdc"), t[..., None])
    nrm = K.normal_from_height(0.6 * locks + 0.3 * streak, 3.0)
    return K.textured("throne_fur", K.save_image("throne_fur", rgb, TEX), rough=0.95,
                      normal=K.save_image("throne_fur_n", nrm, TEX), normal_strength=1.2)


def iron():
    return K.plain("throne_iron", "#2b2a2a", rough=0.55)


def wood_box(name, size, loc, grain, mat, bevel=0.012):
    ob = K.box(name, size, loc, mat, bevel=bevel, seg=2)
    K.uv_box(ob, 0.9, grain=grain)
    return ob


def peg(name, at, axis, mat):
    """A round wooden peg through a joint, its end proud of the face by a few mm."""
    rot = {"y": (90, 0, 0), "x": (0, 90, 0)}[axis]
    ob = K.cyl(name, 0.011, 0.011, 0.02, at, mat, verts=10, rot=rot)
    return ob


def build():
    K.reset(NAME)
    wood, end, light, metal = oak(), oak_end(), birch(), iron()
    rng = random.Random(3)

    # --- the dais: a frame of four beams under boards running across
    for s in (-1, 1):
        wood_box("dais_side_%d" % s, (0.08, DAIS_D, DAIS_H - 0.035), (s * (DAIS_W / 2 - 0.04), 0.0, (DAIS_H - 0.035) / 2), "y", wood)
        wood_box("dais_end_%d" % s, (DAIS_W - 0.16, 0.08, DAIS_H - 0.035), (0.0, s * (DAIS_D / 2 - 0.04), (DAIS_H - 0.035) / 2), "x", wood)
    wood_box("dais_joist", (DAIS_W - 0.16, 0.08, DAIS_H - 0.05), (0.0, 0.05, (DAIS_H - 0.05) / 2), "x", wood)
    boards = 8
    bw = DAIS_D / boards
    for i in range(boards):
        y = -DAIS_D / 2 + bw * (i + 0.5)
        dz = rng.uniform(-0.002, 0.002)
        wood_box("dais_board_%d" % i, (DAIS_W + 0.02, bw - 0.008, 0.035), (0.0, y, DAIS_H - 0.0175 + dz), "x", wood, bevel=0.006)
        for s in (-1, 1):  # two iron nails a board end, into the side beams
            for dy in (-0.035, 0.035):
                K.cyl("nail_%d_%d_%.2f" % (i, s, dy), 0.008, 0.007, 0.006, (s * (DAIS_W / 2 - 0.04), y + dy, DAIS_H + 0.002), metal, verts=8)

    # --- legs and back posts
    arm_leg_top = ARM_Z - 0.02
    for s in (-1, 1):
        wood_box("leg_%d" % s, (LEG, LEG, arm_leg_top - Z0), (s * POST_X, FRONT_Y, Z0 + (arm_leg_top - Z0) / 2), "z", wood)
        wood_box("post_%d" % s, (POST, POST, POST_TOP - Z0), (s * POST_X, BACK_Y, Z0 + (POST_TOP - Z0) / 2), "z", wood, bevel=0.016)
        # turned finial: a collar, then an acorn-like knob
        K.lathe("finial_%d" % s, [(0.082, 0.0), (0.082, 0.03), (0.06, 0.045), (0.05, 0.07), (0.07, 0.11), (0.074, 0.15),
                                  (0.06, 0.19), (0.035, 0.22), (0.012, 0.24), (0.0, 0.245)],
                wood, steps=18, loc=(s * POST_X, BACK_Y, POST_TOP), v_rep=0.6)
        # a carved band round each post where the arm meets it
        wood_box("post_band_%d" % s, (POST + 0.02, POST + 0.02, 0.05), (s * POST_X, BACK_Y, ARM_Z + 0.09), "x", wood, bevel=0.01)

    # --- aprons under the seat, tenoned into the legs (pegs show on the faces)
    ap_h, ap_t = 0.11, 0.035
    ap_z = SEAT_TOP - 0.045 - ap_h / 2
    inner = POST_X - LEG / 2
    wood_box("apron_front", (2 * inner, ap_t, ap_h), (0.0, FRONT_Y, ap_z), "x", wood)
    wood_box("apron_back", (2 * (POST_X - POST / 2), ap_t, ap_h), (0.0, BACK_Y, ap_z), "x", wood)
    for s in (-1, 1):
        wood_box("apron_side_%d" % s, (ap_t, BACK_Y - FRONT_Y - LEG / 2 - POST / 2, ap_h), (s * POST_X, (FRONT_Y + BACK_Y) / 2 + (LEG - POST) / 4, ap_z), "y", wood)
        peg("peg_front_%d" % s, (s * POST_X, FRONT_Y - LEG / 2 - 0.004, ap_z), "y", end)
        peg("peg_side_%d" % s, (s * (POST_X + LEG / 2 + 0.004), FRONT_Y, ap_z), "x", end)
    # --- seat boards: four, front to back, lying on the aprons, a rounded front edge
    seat_y0, seat_y1 = FRONT_Y - 0.03, BACK_Y - POST / 2
    n_seat = 4
    sb = (seat_y1 - seat_y0) / n_seat
    for i in range(n_seat):
        y = seat_y0 + sb * (i + 0.5)
        wood_box("seat_%d" % i, (2 * inner + 0.06, sb - 0.006, 0.045), (0.0, y, SEAT_TOP - 0.0225), "x", wood, bevel=0.014 if i == 0 else 0.006)

    # --- low stretchers: both sides and across the back (none at the front: his feet go there)
    st_z = Z0 + 0.10
    for s in (-1, 1):
        wood_box("stretch_side_%d" % s, (0.05, BACK_Y - FRONT_Y - 0.05, 0.06), (s * POST_X, (FRONT_Y + BACK_Y) / 2, st_z), "y", wood)
    wood_box("stretch_back", (2 * POST_X - POST, 0.05, 0.06), (0.0, BACK_Y, st_z), "x", wood)

    # --- the arms: a rail from the front leg into the back post, a rounded scroll at the front, a
    # framed panel under it down to the seat
    arm_w, arm_h = 0.13, 0.065
    arm_len = BACK_Y - FRONT_Y + 0.10
    for s in (-1, 1):
        x = s * POST_X
        wood_box("arm_%d" % s, (arm_w, arm_len, arm_h), (x, (FRONT_Y + BACK_Y) / 2 - 0.05, ARM_Z - arm_h / 2), "y", wood, bevel=0.018)
        scroll = K.cyl("arm_scroll_%d" % s, 0.06, 0.06, arm_w + 0.004, (x, FRONT_Y - 0.10, ARM_Z - 0.045), wood, verts=16, rot=(0, 90, 0), bevel=0.01)
        K.uv_box(scroll, 0.9, grain="y")  # carved from the arm's own board: side grain, running front to back
        peg("peg_arm_%d" % s, (x, FRONT_Y, ARM_Z + 0.002), "y", end)
        pz0, pz1 = SEAT_TOP + 0.01, ARM_Z - arm_h
        py0, py1 = FRONT_Y + LEG / 2, BACK_Y - POST / 2
        wood_box("panel_%d" % s, (0.025, py1 - py0, pz1 - pz0), (x, (py0 + py1) / 2, (pz0 + pz1) / 2), "z", wood, bevel=0.004)
        # the panel's raised frame (rails and stiles) on its outer face
        ox = x + s * 0.02
        for zz in (pz0 + 0.025, pz1 - 0.025):
            wood_box("pframe_h_%d_%.2f" % (s, zz), (0.02, py1 - py0, 0.05), (ox, (py0 + py1) / 2, zz), "y", wood, bevel=0.006)
        for yy in (py0 + 0.03, py1 - 0.03, (py0 + py1) / 2):
            # the stiles stand a few mm behind the rails' faces, so no two faces lie in one plane
            wood_box("pframe_v_%d_%.2f" % (s, yy), (0.016, 0.05, pz1 - pz0 - 0.004), (ox - s * 0.003, yy, (pz0 + pz1) / 2), "z", wood, bevel=0.006)

    # --- the back: a bottom rail just over the seat, five upright boards, a middle rail and an arched
    # crest rail, all between the posts
    bx = POST_X - POST / 2
    rail_t = 0.06
    wood_box("back_rail_low", (2 * bx, rail_t, 0.09), (0.0, BACK_Y, SEAT_TOP + 0.08), "x", wood)
    crest_z0, crest_z1, crest_peak = 2.02, 2.16, 2.40
    wood_box("back_rail_mid", (2 * bx, rail_t, 0.08), (0.0, BACK_Y, 1.38), "x", wood)
    n_b = 5
    gap = 0.012
    bwid = (2 * bx - gap * (n_b + 1)) / n_b
    for i in range(n_b):
        x = -bx + gap + bwid / 2 + i * (bwid + gap)
        for (za, zb) in ((SEAT_TOP + 0.125, 1.34), (1.42, crest_z0)):
            wood_box("back_board_%d_%.1f" % (i, za), (bwid, 0.03, zb - za), (x, BACK_Y + 0.01, (za + zb) / 2), "z", wood, bevel=0.005)
    # crest rail: flat bottom, a shallow arch on top between the posts
    pts = []
    steps = 14
    for k in range(steps + 1):
        t = k / steps
        x = -bx + 2 * bx * t
        pts.append((x, crest_z1 + (crest_peak - crest_z1) * math.sin(math.pi * t) ** 1.3))
    outline = [(-bx, crest_z0), (bx, crest_z0)] + pts[::-1]
    crest = K.extrude_xz("crest", outline, BACK_Y - 0.04, BACK_Y + 0.04, wood, bevel=0.012)
    K.uv_box(crest, 0.9, grain="x")
    # birch snowflake let into the crest's face: six arms with two barbs each
    cz = (crest_z0 + crest_peak) / 2 + 0.02
    cy = BACK_Y - 0.042
    for k in range(6):
        a = math.pi / 2 + k * math.pi / 3
        d = Vector((math.cos(a), 0, math.sin(a)))
        mid = Vector((0, cy, cz)) + d * 0.07
        arm = K.box("flake_arm_%d" % k, (0.014, 0.008, 0.14), tuple(mid), light, bevel=0.003, rot=(0, -math.degrees(a) + 90, 0))
        for side in (-1, 1):
            b = a + side * math.radians(45)
            bd = Vector((math.cos(b), 0, math.sin(b)))
            root = Vector((0, cy, cz)) + d * 0.09
            K.box("flake_barb_%d_%d" % (k, side), (0.011, 0.008, 0.05), tuple(root + bd * 0.025), light, bevel=0.002, rot=(0, -math.degrees(b) + 90, 0))
    K.cyl("flake_hub", 0.02, 0.02, 0.008, (0, cy, cz), light, verts=12, rot=(90, 0, 0))
    for s in (-1, 1):  # pegs through the crest's tenons into the posts
        peg("peg_crest_%d" % s, (s * POST_X, BACK_Y - POST / 2 - 0.004, (crest_z0 + crest_z1) / 2), "y", end)
        peg("peg_mid_%d" % s, (s * POST_X, BACK_Y - POST / 2 - 0.004, 1.38), "y", end)

    # --- iron corner straps on the dais's front corners, nailed
    for s in (-1, 1):
        K.box("strap_%d" % s, (0.16, 0.006, 0.05), (s * (DAIS_W / 2 - 0.08), -DAIS_D / 2 - 0.003, DAIS_H * 0.5), metal, bevel=0.002)
        K.box("strap_side_%d" % s, (0.006, 0.16, 0.05), (s * (DAIS_W / 2 + 0.003), -DAIS_D / 2 + 0.08, DAIS_H * 0.5), metal, bevel=0.002)

    # --- a sheepskin thrown over the left arm
    sheepskin(fur())


def sheepskin(mat):
    """A sheepskin thrown over the left arm: a little of it falls inside toward the seat, the rest hangs
    down the outside of the arm's panel in soft folds, its edge uneven like a real pelt's. Laid out from
    the arm's own section (a cloth simulation lost it off the narrow crest rail)."""
    x_in, x_out = -(POST_X - 0.065), -(POST_X + 0.065)  # the arm rail's two edges
    top = ARM_Z + 0.012
    y0, y1 = FRONT_Y - 0.02, BACK_Y - POST / 2 - 0.03
    nu, nv = 28, 30  # along the arm, across the section
    rng = random.Random(11)
    drop_out = [0.40 + 0.07 * math.sin(k * 1.7) + rng.uniform(-0.03, 0.03) for k in range(nu + 1)]
    drop_in = [0.09 + 0.03 * math.sin(k * 2.3 + 1.0) for k in range(nu + 1)]
    verts, uvs_v = [], []
    for i in range(nu + 1):
        u = i / nu
        y = y0 + (y1 - y0) * u
        # the pelt narrows toward its two ends (neck and tail), so the hang is shorter there
        taper = 0.55 + 0.45 * math.sin(math.pi * u)
        d_out, d_in = drop_out[i] * taper, drop_in[i] * taper
        sec = []  # the section: inside drop, over the rounded top, down the outside
        for t in np.linspace(0, 1, 5):
            sec.append((x_in + 0.014 * (1 - t), top - d_in * (1 - t)))
        for t in np.linspace(0, 1, 6)[1:]:
            a = math.pi * t
            sec.append(((x_in + x_out) / 2 - (x_out - x_in) / 2 * math.cos(a), top + 0.012 * math.sin(a)))
        for t in np.linspace(0, 1, nv - len(sec) + 1)[1:]:
            fold = 0.018 * math.sin(u * math.pi * 5 + t * 2.0) * t  # soft vertical folds, deeper lower down
            sec.append((x_out - 0.012 - 0.02 * t - fold, top - d_out * t))
        for k, (x, z) in enumerate(sec):
            verts.append(Vector((x, y, z)))
            uvs_v.append((u * 1.2, k / (len(sec) - 1) * 1.4))
    n = len(sec)
    faces, uvs = [], []
    for i in range(nu):
        for k in range(n - 1):
            f = (i * n + k, (i + 1) * n + k, (i + 1) * n + k + 1, i * n + k + 1)
            faces.append(f)
            uvs.extend(uvs_v[q] for q in f)
    ob = CL._finish_mesh("pelt", verts, faces, uvs, mat, recalc=True)
    sol = ob.modifiers.new("thick", "SOLIDIFY")
    sol.thickness = 0.022
    sol.offset = 1.0
    K.apply_mods(ob)
    K.smooth(ob, keep_sharp=False)
    lo = min(v.co.z for v in ob.data.vertices)
    print("[throne] sheepskin over the left arm: lowest point %.2f m" % lo)
    return ob


def main():
    os.makedirs(TEX, exist_ok=True)
    build()
    bpy.context.preferences.filepaths.save_version = 0
    K.finish(NAME, OUT, max_tris=16000)
    os.makedirs(PROPS, exist_ok=True)
    shutil.copy(os.path.join(OUT, NAME + ".glb"), os.path.join(PROPS, NAME + ".glb"))
    print("[throne] copied to assets/props/%s.glb; seat top %.3f m, his origin at %s" % (NAME, SEAT_TOP, SIT))


main()
