"""Coordinate descent on shape.py's constants against ref/stump_matte.png (the width-registered IoU of
fit.py, skirt left out since it is under the ground). Prints the constants it ends on; copy the ones
worth keeping into shape.py by hand. uv run --no-project --with numpy --with pillow python tune.py [rounds]"""
import sys, time
import numpy as np
from PIL import Image
import shape, fit

ref = Image.open(fit.HERE + "/ref/stump_matte.png").getchannel("A").point(lambda v: 255 if v > 127 else 0)
rows = [r for r in shape.rows_high(nf=2, nr=3, ns=48, nk=1) if r[0] != "skirt"]


def score(p):
    shape.H, shape.EL, shape.A_CREASE, shape.P_ROOT, shape.Z_FLARE, shape.P_CREASE = p[:6]
    n = len(shape.ROOTS)
    shape.ROOTS = [(p[6 + 3 * i], p[7 + 3 * i], p[8 + 3 * i], shape.ROOTS[i][3]) for i in range(n)]
    P = shape.surface(240, rows)
    ren = fit.raster(fit.project(P, shape.EL, shape.LENS), ss=1)
    return fit.iou_width(ref, ren)[0]


p = [shape.H, shape.EL, shape.A_CREASE, shape.P_ROOT, shape.Z_FLARE, shape.P_CREASE]
for a, l, h, t in shape.ROOTS:
    p += [a, l, h]
step = [0.01, 1.0, 0.02, 0.2, 0.03, 0.2] + [3.0, 0.012, 1.0] * len(shape.ROOTS)
lo = [0.42, 18.6, 0.1, 1.5, 0.45, 1.2] + [-400, 0.06, 6.0] * len(shape.ROOTS)
hi = [0.42, 18.6, 0.4, 4.0, 0.80, 3.5] + [400, 0.24, 16.0] * len(shape.ROOTS)
FRONT = 6                                             # only the roots the picture shows are tuned
active = list(range(6)) + list(range(6, 6 + 3 * FRONT)) + [6 + 3 * 6, 7 + 3 * 6, 6 + 3 * 9, 7 + 3 * 9]   # and the two at the sides' backs, whose flanks show
best = score(p)
print("start", round(best, 4))
for rnd in range(int(sys.argv[1]) if len(sys.argv) > 1 else 3):
    for i in active:
        for sgn in (1, -1):
            q = list(p)
            q[i] = min(hi[i], max(lo[i], q[i] + sgn * step[i]))
            s = score(q)
            if s > best + 1e-4:
                best, p = s, q
                break
    step = [s * 0.6 for s in step]
    print("round", rnd, round(best, 4), [round(v, 3) for v in p[:6]], flush=True)
score(p)
print("H EL A_CREASE P_ROOT Z_FLARE P_CREASE", [round(v, 3) for v in p[:6]])
for r in shape.ROOTS:
    print("   ", tuple(round(v, 3) for v in r))
