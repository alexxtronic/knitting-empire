"""Tree stump (PR_TreeStump): builds the meshes into the kiln master, or exports the baked one.

  Blender --background --factory-startup --python-exit-code 1 --python build.py -- meshes
      opens out/PR_TreeStump_master.blend (made by the skill's init_master.py) and rebuilds what it owns:
        HIGH       PR_TreeStump_High    the dense surface with bark, cracks, rings and knots, vertex-coloured
        LOW        PR_TreeStump_LOD0    the delivery mesh: 120 columns x 16 rings, UVs, triangulated
        GATE_LOW   PR_TreeStump_GateLow    LOW without the skirt that goes under the ground (for the
        GATE_HIGH  PR_TreeStump_GateHigh   silhouette gates: the reference stands on its ground)
  Blender ... --python build.py -- export
      opens out/PR_TreeStump_baked.blend (written by the skill's bake_maps.py), names things the way the
      game's props are named, exports out/tree_stump.glb and copies it to assets/props/tree_stump.glb.

The surface itself, and every measured constant, is in shape.py. The whole chain is rebuild.sh.
"""
import bpy, bmesh, json, os, shutil, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import shape  # noqa: E402

REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(HERE, "out")
MASTER = os.path.join(OUT, "PR_TreeStump_master.blend")
BAKED = os.path.join(OUT, "PR_TreeStump_baked.blend")
N_LOW = 120        # 3 degree columns: every crack in shape.CRACKS lands on one
N_HIGH = 1024
MIN_TRIS, MAX_TRIS = 3000, 6000


def collection(name):
    c = bpy.data.collections.get(name)
    if not c:
        c = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(c)
    return c


def drop(name):
    ob = bpy.data.objects.get(name)
    if ob:
        me = ob.data
        bpy.data.objects.remove(ob, do_unlink=True)
        if me and me.users == 0:
            bpy.data.meshes.remove(me)


def grid_mesh(name, P):
    """A mesh from rings P[rows, n, 3] whose first row is the single centre point of the top.
    Returns (mesh, vertex index [rows, n]) with row 0 all pointing at the centre vertex."""
    R, N = P.shape[:2]
    verts = np.concatenate([P[0, :1], P[1:].reshape(-1, 3)])
    idx = np.zeros((R, N), np.int64)
    idx[1:] = 1 + np.arange((R - 1) * N).reshape(R - 1, N)
    j = np.arange(N)
    k = (j + 1) % N
    fan = np.stack([np.zeros(N, np.int64), idx[1, j], idx[1, k]], 1)             # counter-clockwise from above
    a, b = idx[1:-1], idx[2:]
    quads = np.stack([a[:, j], b[:, j], b[:, k], a[:, k]], -1).reshape(-1, 4)    # outward normals
    loops = np.concatenate([fan.ravel(), quads.ravel()])
    starts = np.concatenate([np.arange(N) * 3, N * 3 + np.arange(len(quads)) * 4])
    totals = np.concatenate([np.full(N, 3), np.full(len(quads), 4)])
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(verts))
    me.vertices.foreach_set("co", verts.ravel())
    me.loops.add(len(loops))
    me.loops.foreach_set("vertex_index", loops)
    me.polygons.add(len(starts))
    me.polygons.foreach_set("loop_start", starts)
    me.polygons.foreach_set("loop_total", totals)
    me.update(calc_edges=True)
    me.polygons.foreach_set("use_smooth", np.ones(len(starts), bool))
    if me.validate():
        raise SystemExit(name + ": the mesh needed repair")
    return me, idx


def link(me, name, coll):
    ob = bpy.data.objects.new(name, me)
    collection(coll).objects.link(ob)
    return ob


def srgb_to_lin(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def bark_material():
    """HIGH's material: the painted vertex colours, matte. The bake reads its colour pass only."""
    m = bpy.data.materials.get("PR_TreeStump_Paint") or bpy.data.materials.new("PR_TreeStump_Paint")
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    for n in [n for n in nt.nodes if n.type == "VERTEX_COLOR"]:
        nt.nodes.remove(n)
    col = nt.nodes.new("ShaderNodeVertexColor")
    col.layer_name = "Col"
    nt.links.new(col.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.85
    return m


def low_uvs(me, idx, rows, P):
    """Top (face and rim) looked at from above, a disc at the top left of the sheet; the bark in two
    strips under it, the front half (-90..90 degrees) below the back half, seams at the two sides."""
    R, N = idx.shape
    n_top, vrow = shape.uv_layout(rows, N)
    S = 0.6                                               # UV per metre on the top: 614 px/m at 1024
    top_u = 0.205 + P[..., 0] * S
    top_v = 0.790 + P[..., 1] * S
    th = np.arange(N) * (2 * np.pi / N) - np.pi
    dth = 2 * np.pi / N
    row_of = np.zeros(len(me.vertices), np.int64)
    col_of = np.zeros(len(me.vertices), np.int64)
    for i in range(1, R):
        row_of[idx[i]] = i
        col_of[idx[i]] = np.arange(N)
    uv = me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        vs = list(poly.vertices)
        rws = [int(row_of[v]) for v in vs]
        if max(rws) <= n_top - 1:                         # the top island
            for li, v in zip(poly.loop_indices, vs):
                r, c = int(row_of[v]), int(col_of[v])
                uv.data[li].uv = (top_u[r, c], top_v[r, c]) if v else (0.205 + P[0, 0, 0] * S, 0.790 + P[0, 0, 1] * S)
            continue
        cols = [int(col_of[v]) for v in vs]
        j = min(cols) if max(cols) - min(cols) == 1 else max(cols)   # the quad's first column, across the wrap too
        tj = th[j]
        front = -np.pi / 2 - 1e-6 <= tj < np.pi / 2 - 1e-6
        if not front and tj < 0:
            tj += 2 * np.pi
        base = -np.pi / 2 if front else np.pi / 2
        v0 = 0.006 if front else 0.296
        for li, v in zip(poly.loop_indices, vs):
            c = int(col_of[v])
            t = tj + (0.0 if c == j else dth)
            u = 0.004 + (t - base) / np.pi * 0.992
            vv = v0 + (1.0 - vrow[int(row_of[v]) - (n_top - 1)]) * 0.280
            uv.data[li].uv = (u, vv)


def triangulate(me):
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=bm.faces[:], quad_method="SHORT_EDGE", ngon_method="BEAUTY")
    bm.to_mesh(me)
    bm.free()
    me.update()


def ground():
    """A holdout plane at ground level for the material review renders: it hides the skirt that the game's
    ground hides, and stays transparent in the picture. Its own collection, never exported."""
    me = bpy.data.meshes.new("REF_Ground")
    s = 3.0
    me.from_pydata([(-s, -s, 0), (s, -s, 0), (s, s, 0), (-s, s, 0)], [], [(0, 1, 2, 3)])
    m = bpy.data.materials.get("REF_Holdout") or bpy.data.materials.new("REF_Holdout")
    nt = m.node_tree
    for n in list(nt.nodes):
        if n.type != "OUTPUT_MATERIAL":
            nt.nodes.remove(n)
    out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
    nt.links.new(nt.nodes.new("ShaderNodeHoldout").outputs[0], out.inputs["Surface"])
    me.materials.append(m)
    link(me, "REF_Ground", "GROUND")


def build_meshes():
    bpy.ops.wm.open_mainfile(filepath=MASTER)
    for n in ("PR_TreeStump_High", "PR_TreeStump_LOD0", "PR_TreeStump_GateLow", "PR_TreeStump_GateHigh", "REF_Ground"):
        drop(n)
    bpy.context.scene.view_settings.view_transform = "Standard"   # painted colours as painted (AgX washes them out)
    ground()

    rows = shape.rows_low()
    P = shape.surface(N_LOW, rows)
    me, idx = grid_mesh("PR_TreeStump_LOD0", P)
    low_uvs(me, idx, rows, P)
    triangulate(me)
    low = link(me, "PR_TreeStump_LOD0", "LOW")
    tris = len(me.polygons)
    if not MIN_TRIS <= tris <= MAX_TRIS:
        raise SystemExit("LOW has %d triangles, outside %d..%d" % (tris, MIN_TRIS, MAX_TRIS))
    gate_rows = [r for r in rows if r[0] != "skirt"]
    gme, _ = grid_mesh("PR_TreeStump_GateLow", shape.surface(N_LOW, gate_rows))
    link(gme, "PR_TreeStump_GateLow", "GATE_LOW")

    rows = shape.rows_high()
    P, C = shape.surface(N_HIGH, rows, detail=True, colour=True)
    me, idx = grid_mesh("PR_TreeStump_High", P)
    cols = np.concatenate([C[0, :1], C[1:].reshape(-1, 3)])
    rgba = np.concatenate([srgb_to_lin(cols), np.ones((len(cols), 1))], 1)
    attr = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    attr.data.foreach_set("color", rgba.ravel())
    me.materials.append(bark_material())
    link(me, "PR_TreeStump_High", "HIGH")
    n_gate = sum(1 for r in rows if r[0] != "skirt")
    gme, _ = grid_mesh("PR_TreeStump_GateHigh", P[:n_gate])
    gattr = gme.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    gattr.data.foreach_set("color", rgba[:len(gme.vertices)].ravel())
    gme.materials.append(bark_material())
    link(gme, "PR_TreeStump_GateHigh", "GATE_HIGH")

    co = np.array([v.co[:] for v in low.data.vertices])
    print("[stump] LOW %d triangles, %d verts, size %s, min %s, max %s" % (
        tris, len(co), np.round(co.max(0) - co.min(0), 3), np.round(co.min(0), 3), np.round(co.max(0), 3)))
    print("[stump] HIGH %d faces" % len(me.polygons))
    bpy.ops.wm.save_as_mainfile(filepath=MASTER)


def export():
    bpy.ops.wm.open_mainfile(filepath=BAKED)
    ob = bpy.data.objects["PR_TreeStump_LOD0"]
    ob.name = "tree_stump"
    ob.data.name = "tree_stump"
    if len(ob.data.materials) != 1:
        raise SystemExit("expected one material, found %d" % len(ob.data.materials))
    mat = ob.data.materials[0]
    mat.name = "tree_stump"
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.85          # dry bark and sawn wood, matte
    bsdf.inputs["Metallic"].default_value = 0.0
    names = {"basecolor": "tree_stump_color", "normal": "tree_stump_normal"}
    for n in mat.node_tree.nodes:
        if n.type == "TEX_IMAGE" and n.image:
            for key, new in names.items():
                if n.image.name.endswith(key):
                    dst = os.path.join(HERE, "tex", new + ".png")
                    os.makedirs(os.path.dirname(dst), exist_ok=True)
                    shutil.copyfile(bpy.path.abspath(n.image.filepath_raw), dst)
                    n.image.name = new                     # the GLB names its images after their files
                    n.image.filepath = dst
                    n.image.reload()
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    ob.hide_set(False)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    path = os.path.join(OUT, "tree_stump.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True,
                              export_yup=True, export_draco_mesh_compression_enable=False,
                              export_animations=False)
    co = np.array([v.co[:] for v in ob.data.vertices])           # the baked file is left as the bake wrote it
    stats = {
        "name": "tree_stump", "triangles": sum(len(p.vertices) - 2 for p in ob.data.polygons),
        "materials": [m.name for m in ob.data.materials],
        "size_m_blender_xyz": [round(float(v), 3) for v in co.max(0) - co.min(0)],
        "min_m": [round(float(v), 3) for v in co.min(0)], "max_m": [round(float(v), 3) for v in co.max(0)],
        "images": sorted(names.values()), "glb_bytes": os.path.getsize(path),
        "front": "-Y in Blender, +Z in Godot", "origin": "centre of the trunk on the ground",
    }
    with open(os.path.join(OUT, "stats.json"), "w", encoding="utf-8") as f:
        json.dump(stats, f, indent=2)
    print("[stump] " + json.dumps(stats))
    if not MIN_TRIS <= stats["triangles"] <= MAX_TRIS:
        raise SystemExit("triangle count outside the budget")
    shutil.copyfile(path, os.path.join(REPO, "assets", "props", "tree_stump.glb"))


if __name__ == "__main__":
    stage = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "meshes"
    {"meshes": build_meshes, "export": export}[stage]()
