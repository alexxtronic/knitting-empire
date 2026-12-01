"""Bring a character rigged on Hyper3D (hyper3d.ai, Rodin) into the game's pipeline.

Hyper3D's auto-rig exports a GLB with a Mixamo-named skeleton (no "mixamorig:" prefix, 52 bones with
fingers), every vertex weighted, a few of its own clips (walk, idle, sit, run ...), and a very heavy mesh
(400k points). Its "base.glb" may carry no texture at all, with the maps in the zip beside it.

  Blender -b --factory-startup -P tools/import_hyper3d.py -- <project_dir> <base.glb> <out_id>
      [--texture <texture_diffuse.png>] [--faces 30000] [--height m] [--rig-name Name] [--tidy]

It:
  1. imports the GLB, drops Hyper3D's clips (tools/retarget_anims.py puts our loops on next), bakes any
     transform into the rig, and scales rig and mesh about the feet to --height (the top of the head or hat);
  2. renames the bones the game knows to ours, as tools/import_mixamo.py does (fingers keep Mixamo's names);
  3. thins the mesh to about --faces with a collapse decimate, which carries the UVs and the bone weights
     along (each kept point's weights are interpolated), then keeps four influences a point, normalised;
     --tidy then drops the split normals the heavy mesh carried through the thinning (they no longer fit the
     thinned faces and shade them in facets) and irons out the thinning's crumples: a face folded back
     against two of its neighbours is relaxed with the ring round it (Lars had one under his right eye,
     a dark smear in any light but flat);
  4. gives it a plain material with the base colour packed in: --texture, else the GLB's own;
  5. makes the head rigid (tools/rigid_head.py);
  6. saves tools/character_build/<out_id>/<out_id>.blend and exports assets/<out_id>.glb (no loops yet).
"""
import bpy, os, sys
from mathutils import Matrix

argv = sys.argv[sys.argv.index("--") + 1:]
PROJECT, SRC, OUT_ID = os.path.abspath(argv[0]), os.path.abspath(argv[1]), argv[2]
def opt(name, default=None):
    return argv[argv.index(name) + 1] if name in argv else default
TEXTURE = opt("--texture")
FACES = int(opt("--faces", "30000"))
HEIGHT = float(opt("--height")) if opt("--height") else None
RIG_NAME = opt("--rig-name", "Rig")
TIDY = "--tidy" in argv

NAMES = {
    "Hips": "Hips", "Spine": "Spine", "Spine1": "Chest", "Spine2": "UpperChest", "Neck": "Neck", "Head": "Head",
    "LeftShoulder": "LeftShoulder", "LeftArm": "LeftUpperArm", "LeftForeArm": "LeftLowerArm", "LeftHand": "LeftHand",
    "RightShoulder": "RightShoulder", "RightArm": "RightUpperArm", "RightForeArm": "RightLowerArm", "RightHand": "RightHand",
    "LeftUpLeg": "LeftUpperLeg", "LeftLeg": "LeftLowerLeg", "LeftFoot": "LeftFoot", "LeftToeBase": "LeftToes",
    "RightUpLeg": "RightUpperLeg", "RightLeg": "RightLowerLeg", "RightFoot": "RightFoot", "RightToeBase": "RightToes",
}

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.render.fps = 30
bpy.ops.import_scene.gltf(filepath=SRC)
rig = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
body = max((o for o in bpy.context.scene.objects if o.type == "MESH"), key=lambda o: len(o.data.vertices)) # the biggest mesh (an export can carry a stray icosphere)
for o in list(bpy.context.scene.objects):
    if o not in (rig, body):
        bpy.data.objects.remove(o)
clips = [a.name for a in bpy.data.actions]
rig.animation_data_clear()
for a in list(bpy.data.actions):
    bpy.data.actions.remove(a)
print("HYPER3D clips dropped:", clips)

# ---- 1. transforms and height
mw = body.matrix_world.copy()
body.parent = None
body.matrix_world = mw
if HEIGHT:
    k = HEIGHT / max((mw @ v.co).z for v in body.data.vertices)
    for o in (rig, body):
        o.matrix_world = Matrix.Scale(k, 4) @ o.matrix_world
    print("SCALED by", round(k, 4), "to", HEIGHT, "m")
for o in (rig, body):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
body.parent = rig
body.matrix_parent_inverse = Matrix.Identity(4)
for pb in rig.pose.bones:
    pb.rotation_mode = "XYZ"
    pb.matrix_basis = Matrix.Identity(4)

# ---- 2. bone names
for b in rig.data.bones:
    short = b.name.split(":")[-1]
    b.name = NAMES.get(short, short)
missing = [n for n in NAMES.values() if n not in rig.data.bones]
assert not missing, "bones not found: %s" % missing
rig.name = rig.data.name = RIG_NAME
body.name = body.data.name = OUT_ID + "Mesh"
for m in list(body.modifiers):
    body.modifiers.remove(m)
mod = body.modifiers.new("Armature", "ARMATURE")
mod.object = rig

# ---- 3. thin it
before = len(body.data.polygons)
bpy.ops.object.select_all(action="DESELECT")
body.select_set(True)
bpy.context.view_layer.objects.active = body
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.remove_doubles(threshold=1e-5)
bpy.ops.object.mode_set(mode="OBJECT")
tris = sum(len(p.vertices) - 2 for p in body.data.polygons)
dec = body.modifiers.new("Thin", "DECIMATE")
dec.decimate_type = "COLLAPSE"
dec.ratio = min(1.0, FACES / max(1, tris))
dec.use_collapse_triangulate = True
bpy.ops.object.modifier_move_to_index(modifier="Thin", index=0)
bpy.ops.object.modifier_apply(modifier="Thin")
bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
for p in body.data.polygons:
    p.use_smooth = True
print("THINNED", before, "faces ->", len(body.data.polygons))
if TIDY:
    import bmesh
    from mathutils import Vector
    if "custom_normal" in body.data.attributes:
        body.data.attributes.remove(body.data.attributes["custom_normal"])
    bm = bmesh.new()
    bm.from_mesh(body.data)
    folded = [f for f in bm.faces
              if sum(1 for e in f.edges for g in e.link_faces if g is not f and g.normal.dot(f.normal) < -0.2) >= 2]
    ring = {v for f in folded for v in f.verts}
    ring |= {e.other_vert(v) for v in ring for e in v.link_edges}
    ring = [v for v in ring if not v.is_boundary]
    for _ in range(10):
        to = {v: sum((e.other_vert(v).co for e in v.link_edges), Vector()) / len(v.link_edges) for v in ring}
        for v, c in to.items():
            v.co = v.co.lerp(c, 0.5)
    bm.normal_update()
    left = sum(1 for f in bm.faces
               if sum(1 for e in f.edges for g in e.link_faces if g is not f and g.normal.dot(f.normal) < -0.2) >= 2)
    bm.to_mesh(body.data)
    bm.free()
    print("TIDY normals fresh;", len(folded), "folded faces relaxed with", len(ring), "points;", left, "still folded")

# ---- 4. material
if TEXTURE:
    img = bpy.data.images.load(os.path.abspath(TEXTURE))
else:
    img = next((i for i in bpy.data.images if i.size[0] > 0 and "diffuse" in i.name.lower()), None) \
        or next((i for i in bpy.data.images if i.size[0] > 0 and "normal" not in i.name.lower()
                 and "metal" not in i.name.lower()), None)
assert img is not None, "no base colour: pass --texture"
img.name = OUT_ID + "_albedo"
img.pack()
img.filepath_raw = "//" + OUT_ID + "_albedo.png"
m = bpy.data.materials.new(OUT_ID.split("_")[0].capitalize())
m.use_nodes = True
nt = m.node_tree
bsdf = nt.nodes["Principled BSDF"]
bsdf.inputs["Roughness"].default_value = 0.85
bsdf.inputs["Metallic"].default_value = 0.0
tex = nt.nodes.new("ShaderNodeTexImage")
tex.image = img
nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
body.data.materials.clear()
body.data.materials.append(m)
for i in list(bpy.data.images):
    if i != img and i.users == 0:
        bpy.data.images.remove(i)

# ---- 5. rigid head
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rigid_head  # noqa: E402
rigid_head.make_rigid(body, rig)
rig.animation_data_create()

# ---- 6. save, export
build = os.path.join(PROJECT, "tools", "character_build", OUT_ID)
os.makedirs(build, exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(build, OUT_ID + ".blend"))
bpy.ops.export_scene.gltf(filepath=os.path.join(PROJECT, "assets", OUT_ID + ".glb"), export_format="GLB",
                          export_apply=True, export_yup=True, export_cameras=False, export_lights=False,
                          export_skins=True, export_animations=False)
top = max((body.matrix_world @ v.co).z for v in body.data.vertices)
print("SAVED", OUT_ID, "bones", len(rig.data.bones), "faces", len(body.data.polygons), "height", round(top, 3))
