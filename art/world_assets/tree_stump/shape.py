"""The tree stump's surface as one function of (angle, row), in plain numpy.

build.py (Blender) makes the HIGH and LOW meshes from it, fit.py (plain Python) projects it through the
reference camera to tune the constants against ref/stump.png. One surface, sampled coarsely for LOW and
densely with the bark, cracks, rings and knots displaced into it for HIGH, so the bake cage is tight.

Axes are Blender's: Z up, the front (the side the reference shows) is -Y. The angle `th` is 0 at the
front and grows toward +X (the right of the picture). Every length is metres.
Constants say where they were read from: "ref" is ref/stump.png through the fitted camera
(az 0, elevation EL, lens LENS), "task" is the size the game asked for, "inferred" was never seen.
"""
import numpy as np

# --- camera the reference was fitted with (fit.py) ----------------------------------------------
EL = 18.6          # ref: top ellipse 737 x 243 px gives asin(0.33) = 19.3 deg; fitted by IoU
LENS = 85.0        # ref: little convergence; 50, 70, 85, 110, 150 tried, 85 gives the best IoU

# --- sizes --------------------------------------------------------------------------------------
H = 0.42           # task; ref gives 0.41 with the top at 0.62 (ellipse centre to ground centre)
R_TOP = 0.31       # task: cut top with its bark rim 0.62 m across (737 px in ref = the scale, 1189 px/m)
RIM_W = 0.044      # ref: bark ring about 40 px wide on the front rim
RIM_H = 0.020      # ref: "a rim of bark stands a little proud"
SKIRT = 0.03       # task: root skirt sunk into the ground
Z_FLARE = 0.635    # ref: the sides run straight down to 0.61 H (rows 300 to 425 px are 735 px wide)
A_CREASE = 0.149   # ref: between the front roots the bark meets the ground 0.37 m out
P_CREASE = 1.93
P_ROOT = 3.57      # ref: root crest profile, widths at rows 500..700 px
BUTTRESS = 0.034   # ref: every root reads as a rounded rib well up the trunk, with a crease between
LOBE = 2.7         # ref: roots are fat and round-backed with pinched creases between (2 would be a plain bell)
TOE_Z = 0.055      # ref: root toes are fat, rolling over the last 5 cm
TOE_R = 0.04

# --- roots: (angle deg, reach beyond the crease m, half-width deg at the ground, twist deg) ------
# The six in front are read from the tips on the lower contour of ref; the four behind are inferred.
ROOTS = [
    (-68.6, 0.162, 12.9, -4.0),   # ref: far left tip at x 178
    (-49.2, 0.166, 8.0, 3.0),     # ref: small step at x 300..330
    (-29.5, 0.178, 13.1, -3.0),   # ref: broad front-left root, x 388..540
    (15.6, 0.136, 11.0, 4.0),     # ref: front-right root, x 898..988
    (49.7, 0.175, 11.0, -3.0),    # ref: broad right-front root, x 1018..1228
    (74.2, 0.185, 12.4, 4.0),     # ref: far right tip at x 1353
    (126.5, 0.125, 10.5, -3.0),   # ref for its flank on the right silhouette only; the rest inferred
    (156.0, 0.165, 11.0, 3.0),    # inferred
    (-158.0, 0.150, 10.0, -3.0),  # inferred
    (-125.0, 0.125, 11.0, 4.0),   # ref for its flank on the left silhouette only; the rest inferred
]

# --- bark columns: the rim's cracks (deg, multiples of 3 so LOW's 3 degree columns land on them) --
# and how far each crack runs in across the cut face (fraction of the radius).
# Front ones from the notches on the front rim of ref; the three furthest back are inferred.
# Realism pass: the six short ones were 0.18 to 0.24 long and made a thirteen-spoke star; a real
# stump has a few long drying checks and the rest barely leave the bark, as in ref.
CRACKS = [
    (-174, 0.12), (-147, 0.50), (-111, 0.11), (-81, 0.42), (-51, 0.58), (-24, 0.13), (-6, 0.86),
    (15, 0.11), (39, 0.62), (75, 0.34), (102, 0.10), (129, 0.14), (159, 0.48),
]
SCALLOP = 0.060    # ref: each rim segment bulges about 1.5 cm between its cracks
NOTCH_R = 0.022    # ref: cracks notch the rim
NOTCH_Z = 0.022
# The top is not a circle: ref's back rim runs 15 to 25 px under an ellipse at the rear left shoulder.
# (angle deg, change in radius as a fraction, half-width deg)
TOP_DENTS = [(-130.0, -0.08, 25.0)]
PITH = (0.03, 0.0)  # ref: the rings' centre sits about 35 px right of the top's centre
RINGS = 13          # ref: counted across the front radius

# --- knots: (angle deg, height m, half-width m, half-height m, strength) --------------------------
KNOTS = [
    (-44.0, 0.215, 0.040, 0.058, 1.0),   # ref: the oval knot, centre at (487, 530)
    (-84.0, 0.265, 0.030, 0.050, 0.7),   # ref: a second one seen edge-on at the left silhouette
]

# --- colours, sRGB 0..1, medians sampled from ref and evened out (no light in the base colour) ----
C_FACE = (0.970, 0.600, 0.220)
C_RING = (0.870, 0.470, 0.140)
C_CRACK = (0.520, 0.240, 0.070)
C_BARK = (0.700, 0.310, 0.060)
C_BARK_HI = (0.800, 0.420, 0.130)
C_BARK_LO = (0.360, 0.150, 0.030)
C_MOSS = (0.560, 0.500, 0.100)


def _wrap(d):
    return (d + np.pi) % (2 * np.pi) - np.pi


def _noise(th, v, seed, lo, hi, n=14, vfreq=2.2):
    """Periodic in th: a sum of waves with whole numbers of cycles round the trunk, drifting slowly in v."""
    rng = np.random.RandomState(seed)
    out = np.zeros(np.broadcast(th, v).shape)
    tot = 0.0
    for _ in range(n):
        k = rng.randint(lo, hi + 1)
        m = rng.uniform(-vfreq, vfreq)
        a = rng.uniform(0.5, 1.0) / (1.0 + 0.02 * k)
        out += a * np.cos(k * th + 2 * np.pi * m * v + rng.uniform(0, 2 * np.pi))
        tot += a * a
    return out / np.sqrt(tot / 2.0) / 1.6


def _columns(th):
    """(bump 0..1 across each bark column, notch 0..1 at each crack, crack depth weight)."""
    cs = np.radians(np.array([c for c, _ in CRACKS], float))
    order = np.argsort(cs)
    cs = cs[order]
    nxt = np.roll(cs, -1)
    nxt[-1] += 2 * np.pi
    t = (th - cs[0]) % (2 * np.pi) + cs[0]
    i = np.clip(np.searchsorted(cs, t, side="right") - 1, 0, len(cs) - 1)
    v = (t - cs[i]) / (nxt[i] - cs[i])
    bump = np.sin(np.pi * np.clip(v, 0, 1)) ** 0.6
    d = np.minimum(np.abs(_wrap(th[..., None] - cs)).min(-1), np.pi)
    notch = np.clip(1.0 - d / np.radians(3.0), 0, 1)
    return bump, notch


def _roots(th, u):
    """(reach in metres, lobe weight 0..1) at angle th and flare coordinate u (0 where the flare
    starts, 1 at the ground)."""
    reach = np.zeros(np.broadcast(th, u).shape)
    wt = np.zeros_like(reach)
    ridge = np.zeros_like(reach)
    for ang, length, half, twist in ROOTS:
        c = np.radians(ang + twist * u * u)
        sig = np.radians(half) * (2.3 - 1.3 * u)          # a wide buttress up the trunk, a narrow toe
        g = np.exp(-0.5 * np.abs(_wrap(th - c) / sig) ** LOBE)
        reach = np.maximum(reach, length * g)
        wt = np.maximum(wt, g)
        ridge = np.maximum(ridge, np.exp(-0.5 * np.abs(_wrap(th - c) / (np.radians(half) * 1.25)) ** LOBE))
    return reach, wt, ridge


def _trunk_r(th, zfrac, bump):
    """Radius of the straight part: the column scallops fade a little toward the ground."""
    dent = np.zeros_like(th)
    for ang, amt, half in TOP_DENTS:
        dent = dent + amt * np.exp(-0.5 * (_wrap(th - np.radians(ang)) / np.radians(half)) ** 2)
    return R_TOP * (1.0 + dent + SCALLOP * (bump - 0.80) * (0.30 + 0.70 * zfrac))


def _side(th, z):
    """Radius of the bark at height z (0..H - RIM_H), before detail. Returns (r, lobe weight, u)."""
    bump, notch = _columns(th)
    zf = z / H
    u = np.clip((Z_FLARE - zf) / Z_FLARE, 0, 1)
    reach, wt, ridge = _roots(th, u)
    r = _trunk_r(th, zf, bump) * (1.0 + A_CREASE * u ** P_CREASE) + reach * u ** P_ROOT
    rise = np.clip(u * 2.2, 0, 1)
    r = r + BUTTRESS * (ridge - 0.45) * rise * rise * (3 - 2 * rise)   # each root runs up the trunk as a rib
    k = np.clip(1.0 - z / TOE_Z, 0, 1)
    r = r - TOE_R * (0.35 + 0.65 * wt) * (1.0 - np.sqrt(np.clip(1.0 - k * k, 0, 1)))
    top = np.clip(1.0 - (H - RIM_H - z) / 0.07, 0, 1)      # the crack notches die out 7 cm down
    r = r - NOTCH_R * notch * top ** 1.5
    return r, wt, u


def _bark(th, z):
    """Bark relief in metres (HIGH only): broad soft vertical ridges with creased grooves between."""
    v = z / H
    f = _noise(th, v, 11, 9, 24, n=10, vfreq=0.8)
    g = _noise(th, v, 23, 30, 60, n=12, vfreq=2.5)
    soft = np.sqrt(f * f + 0.03)                         # rounded ridges, a soft groove where f crosses zero
    return 0.0100 * (soft - 0.50) + 0.0008 * g, f


def _knots(th, z, r):
    """(relief m, ring weight, hollow weight)."""
    rel = np.zeros(np.broadcast(th, z).shape)
    ring = np.zeros_like(rel)
    hollow = np.zeros_like(rel)
    for ang, kz, hw, hh, s in KNOTS:
        dx = _wrap(th - np.radians(ang)) * r / hw
        dz = (z - kz) / hh
        d = np.sqrt(dx * dx + dz * dz)
        rg = np.exp(-0.5 * ((d - 1.0) / 0.22) ** 2)
        hl = np.exp(-0.5 * (d / 0.55) ** 2)
        rel += s * (0.018 * rg - 0.012 * hl)
        ring = np.maximum(ring, s * rg)
        hollow = np.maximum(hollow, s * hl)
    return rel, ring, hollow


def _mix(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return np.asarray(a) * (1 - t) + np.asarray(b) * t


def rows_low():
    """LOW's rings from the top's centre to the bottom of the skirt: (kind, parameter)."""
    side = [0.0, 0.03, 0.08, 0.16, 0.27, 0.40, 0.54, 0.65, 0.74, 0.82, 0.885, 0.935, 0.97, 1.0]
    return ([("face", 0.0), ("face", 0.55), ("face", 1.0), ("rim", 0.5), ("rim", 1.0)]
            + [("side", s) for s in side[1:]] + [("skirt", 1.0)])


def rows_high(nf=150, nr=28, ns=330, nk=8):
    return ([("face", i / nf) for i in range(nf + 1)] + [("rim", i / nr) for i in range(1, nr + 1)]
            + [("side", i / ns) for i in range(1, ns + 1)] + [("skirt", i / nk) for i in range(1, nk + 1)])


def side_z(s):
    """Rows crowd toward the ground, where the roots turn."""
    return (H - RIM_H) * (1.0 - s) ** 1.7


def surface(n_theta, rows, detail=False, colour=False):
    """Points [rows, n_theta, 3] and, with colour, sRGB [rows, n_theta, 3]."""
    th = np.arange(n_theta) * (2 * np.pi / n_theta) - np.pi
    bump, notch = _columns(th)
    clen = np.zeros_like(th)                                   # how far in the nearest crack runs
    cdist = np.full_like(th, np.pi)
    for ang, ln in CRACKS:
        d = np.abs(_wrap(th - np.radians(ang)))
        near = d < cdist
        cdist = np.where(near, d, cdist)
        clen = np.where(near, ln, clen)
    r_out = _trunk_r(th, 1.0, bump)                            # the rim's outer edge
    P = np.zeros((len(rows), n_theta, 3))
    C = np.zeros((len(rows), n_theta, 3)) if colour else None
    sn, cs = np.sin(th), np.cos(th)
    for i, (kind, q) in enumerate(rows):
        if kind == "face":
            r = q * (r_out - RIM_W)
            z = np.full_like(th, H - RIM_H)
            x, y = r * sn, -r * cs
            pr = np.hypot(x - PITH[0], y - PITH[1]) / (R_TOP - RIM_W)
            wob = 0.022 * _noise(np.arctan2(x - PITH[0], -(y - PITH[1])), 0.0 * pr, 5, 2, 5, n=6, vfreq=0.0) * np.minimum(pr * 2.0, 1.0)   # rings a little out of round, about the pith
            ph = 2 * np.pi * RINGS * np.maximum(pr + wob, 0.0) ** 0.92
            # a crack: a groove along its angle, from the rim inward for its length, narrowing
            inward = np.clip((q - (1.0 - clen)) / np.maximum(clen, 1e-3), 0, 1)
            width = np.radians(0.5) + np.radians(2.1) * inward ** 1.3
            crack = np.exp(-0.5 * (cdist * np.maximum(q, 0.05) / (width * 0.6)) ** 2) * (inward > 0) * np.minimum(inward * 6, 1)
            r = r - NOTCH_R * notch * q ** 8
            x, y = r * sn, -r * cs
            if detail:
                z = z + 0.00012 * np.cos(ph) - 0.010 * crack + 0.0005 * _noise(th, pr, 9, 3, 12, n=8)
            if colour:
                band = 0.5 + 0.5 * np.cos(ph)
                c = _mix(C_FACE, C_RING, 0.80 * band ** 1.5 + 0.12 * pr)
                c = c * (1.0 + 0.05 * _noise(th, pr * 3, 31, 3, 16, n=10)[..., None])
                c = _mix(c, C_CRACK, np.sqrt(crack) * 1.3)                    # the stain spreads wider than the groove
                C[i] = c
        elif kind == "rim":
            r = r_out - RIM_W * (1.0 - q)
            arc = max(np.sin(np.pi * q), 0.0)
            z = H - RIM_H + RIM_H * arc ** 0.8 - NOTCH_Z * notch * arc ** 0.5
            r = r - NOTCH_R * notch
            if detail:
                b, _ = _bark(th, np.full_like(th, H))
                r = r + b * q
                z = z + b * 0.5 * np.sin(np.pi * q)
            x, y = r * sn, -r * cs
            if colour:
                b, f = _bark(th, np.full_like(th, H))
                c = _mix(C_BARK, C_BARK_HI, 0.55 + 40 * b)
                c = _mix(c, C_FACE, 0.75 * (1 - q) ** 3)
                c = _mix(c, C_BARK_LO, notch ** 2 * 0.8)
                C[i] = c
        else:
            if kind == "side":
                zz = np.full_like(th, side_z(q))
                r, wt, u = _side(th, zz)
                z = zz
            else:
                zz = np.zeros_like(th)
                r, wt, u = _side(th, zz)
                r = r - 0.012 * q
                z = np.full_like(th, -SKIRT * q)
            b, f = _bark(th, zz)
            kr, kring, khol = _knots(th, zz, r)
            if detail:
                r = r + b + kr
            else:
                r = r + 0.4 * kr
            x, y = r * sn, -r * cs
            if colour:
                cav = (1.0 - wt) ** 0.8 * u ** 0.9                                   # deep between the roots
                groove = np.clip(0.8 - bump, 0, 1) * (1 - u) + notch * (1 - u)
                streak = _noise(th, zz / H, 77, 36, 110, n=16, vfreq=3.0)        # dry-brush streaks down the bark
                mottle = _noise(th, zz / H, 78, 2, 6, n=8, vfreq=1.2)
                c = _mix(C_BARK_LO, C_BARK, 1.15 + 70 * np.minimum(b, 0) + 0.30 * np.minimum(streak, 0))
                c = _mix(c, C_BARK_HI, 0.20 + 60 * b + 0.45 * wt * u + 0.22 * streak + 0.09 * mottle)
                c = _mix(c, C_BARK_LO, 0.95 * cav + 0.65 * groove + 0.95 * khol)
                c = _mix(c, C_BARK_HI, 0.95 * kring)
                mn = 0.5 + 0.5 * _noise(th, zz / H * 2.0, 41, 3, 11, n=10, vfreq=1.5)
                moss = np.clip((cav - 0.20) * 3.0, 0, 1) * np.clip(1.0 - zz / 0.20, 0, 1) * np.clip(mn * 1.8 - 0.30, 0, 1)
                c = _mix(c, C_MOSS, 0.70 * moss)
                C[i] = c
        P[i, :, 0], P[i, :, 1], P[i, :, 2] = x, y, z
    return (P, C) if colour else P


def uv_layout(rows, n_theta):
    """UVs per (row, column) for LOW, one array per island, and which island each quad row uses.
    Top (face and rim rows): looked at from above, a disc top left. Side and skirt rows: two strips,
    the front half (th -90..90) below the back half, the seams at the two sides."""
    kinds = [k for k, _ in rows]
    n_top = sum(1 for k in kinds if k in ("face", "rim"))
    P = surface(n_theta, rows)
    # mean path length down the side, per row, so v follows the surface
    side = P[n_top - 1:]
    seg = np.sqrt((np.diff(np.hypot(side[..., 0], side[..., 1]), axis=0) ** 2 + np.diff(side[..., 2], axis=0) ** 2)).mean(1)
    v = np.concatenate([[0.0], np.cumsum(seg)])
    v = v / v[-1]
    return n_top, v
