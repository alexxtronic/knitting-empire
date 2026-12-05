# uv run --no-project --with numpy --with pillow python compose.py <model> ...
# Paints a clean eye over each listed eye of a baked colour texture by copying a good eye's pixels from a flat front render
import sys, io, json, struct, os
import numpy as np
from PIL import Image
SP = os.path.dirname(os.path.abspath(__file__))
R = "/Users/alexdamore/Desktop/Vibe_Code/knitting-empire/assets/wildlife/"
# eye: dst (x,y) in the 700px frame of the head render, radii, source model, source centre, scale k (dst size / src size), mirror
CFG = json.load(open(os.path.join(SP, "eyes.json")))

def glb_images(path):
    d = open(path, "rb").read()
    jl, _ = struct.unpack("<II", d[12:20])
    j = json.loads(d[20:20 + jl])
    off = 20 + jl
    bl, _ = struct.unpack("<II", d[off:off + 8])
    binb = d[off + 8:off + 8 + bl]
    return d, j, binb

def get_image(path, nm):
    d, j, binb = glb_images(path)
    for im in j["images"]:
        if im["name"] == nm:
            bv = j["bufferViews"][im["bufferView"]]
            o = bv.get("byteOffset", 0)
            return Image.open(io.BytesIO(binb[o:o + bv["byteLength"]])).convert("RGB")
    raise KeyError(nm)

def bilinear(img, u, v):
    h, w, _ = img.shape
    u = np.clip(u, 0, w - 1.001); v = np.clip(v, 0, h - 1.001)
    u0 = np.floor(u).astype(int); v0 = np.floor(v).astype(int)
    fu = (u - u0)[..., None]; fv = (v - v0)[..., None]
    a = img[v0, u0]; b = img[v0, u0 + 1]; c = img[v0 + 1, u0]; e = img[v0 + 1, u0 + 1]
    return (a * (1 - fu) + b * fu) * (1 - fv) + (c * (1 - fu) + e * fu) * fv

def run(model):
    path = R + model + ".glb"
    col = np.array(get_image(path, model + "_color"), dtype=np.float32)
    nor = np.array(get_image(path, model + "_normal"), dtype=np.float32)
    pos = np.load(os.path.join(SP, model + "_pos.npy"))
    meta = json.load(open(os.path.join(SP, model + "_meta.json")))
    ctr = meta["ctr"]
    x, y, z = pos[..., 0], pos[..., 1], pos[..., 2]
    U = 350 + (x - ctr[0]) * 1400.0
    V = 350 - (z - ctr[2]) * 1400.0
    valid = (np.abs(pos).sum(-1) > 1e-6)
    out_c, out_n = col.copy(), nor.copy()
    for e in CFG[model]:
        dx, dy = e["d"]; rx, ry = e["r"]
        sm = e["src"]; gx, gy = e["g"]; k = e.get("k", 1.0); mir = -1.0 if e.get("mirror", True) else 1.0
        flat = np.array(Image.open(os.path.join(SP, sm + "_flat.png")).convert("RGB"), dtype=np.float32)
        du = U - dx; dv = V - dy
        dd = np.sqrt((du / rx) ** 2 + (dv / ry) ** 2)
        inside = valid & (dd < 1.0)
        if not inside.any():
            print("NO TEXELS", model, e); continue
        ymin = y[inside].min()
        front = y < ymin + e.get("depth", 0.06)
        m = np.clip((1.0 - dd) / 0.3, 0, 1); m = m * m * (3 - 2 * m)
        m = m * (valid & front)
        su = (gx + mir * du / k) * 2; sv = (gy + dv / k) * 2
        s = bilinear(flat, su, sv)
        mm = m[..., None]
        out_c = out_c * (1 - mm) + s * mm
        out_n = out_n * (1 - 0.8 * mm) + np.array([128, 128, 255], np.float32) * 0.8 * mm
        print("EYE", model, e["d"], "texels", int(inside.sum()))
    Image.fromarray(np.clip(out_c, 0, 255).astype(np.uint8)).save(os.path.join(SP, "new", model + "_color.jpg"), quality=93)
    Image.fromarray(np.clip(out_n, 0, 255).astype(np.uint8)).save(os.path.join(SP, "new", model + "_normal.jpg"), quality=93)

for mname in sys.argv[1:]:
    run(mname)
