# python inject.py <model> [dest_dir]: put new/<model>_color.jpg and _normal.jpg into assets/wildlife/<model>.glb
import sys, json, struct, os, shutil
SP = os.path.dirname(os.path.abspath(__file__))
R = "/Users/alexdamore/Desktop/Vibe_Code/knitting-empire/assets/wildlife/"
model = sys.argv[1]; dest = sys.argv[2] if len(sys.argv) > 2 else R
src = os.path.join(R, model + ".glb")
d = open(src, "rb").read()
jl, _ = struct.unpack("<II", d[12:20]); j = json.loads(d[20:20 + jl]); off = 20 + jl
bl, _ = struct.unpack("<II", d[off:off + 8]); binb = d[off + 8:off + 8 + bl]
repl = {}
for im in j["images"]:
    kind = im["name"].rsplit("_", 1)[1]
    p = os.path.join(SP, "new", model + "_" + kind + ".jpg")
    if os.path.exists(p) and im["name"] == model + "_" + kind:
        repl[im["bufferView"]] = open(p, "rb").read()
order = sorted(range(len(j["bufferViews"])), key=lambda i: j["bufferViews"][i].get("byteOffset", 0))
nb = bytearray()
for i in order:
    bv = j["bufferViews"][i]; o = bv.get("byteOffset", 0)
    data = repl.get(i, binb[o:o + bv["byteLength"]])
    while len(nb) % 4: nb.append(0)
    bv["byteOffset"] = len(nb); bv["byteLength"] = len(data); nb += data
while len(nb) % 4: nb.append(0)
j["buffers"][0]["byteLength"] = len(nb)
js = json.dumps(j, separators=(",", ":")).encode()
while len(js) % 4: js += b" "
total = 12 + 8 + len(js) + 8 + len(nb)
out = struct.pack("<4sII", b"glTF", 2, total) + struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(nb), b"BIN\0") + bytes(nb)
open(os.path.join(dest, model + ".glb"), "wb").write(out)
print("INJECT", model, len(d), "->", len(out))
