"""A single Hyper3D (Rodin) animal export (base.obj + texture_diffuse.png + texture_normal.png) as a GLB
tripo_split.py can take: one textured mesh, Z up, facing -X (the lineups' "picture's left").

    Blender --background --factory-startup --python-exit-code 1 --python art/world_assets/wildlife/hyper_to_glb.py -- <export folder> <out.glb>

Made for the cashmere goat (Alex, 2026-12-01: the rarest animal in the game). Hyper3D's OBJ is Y up and
has no .mtl; the head is found as the end of the body's long axis that holds its highest points (the
horns), so the export's own facing doesn't matter. Then:

    Blender ... --python art/world_assets/wildlife/tripo_split.py -- <out.glb> cashmere_goat
    Blender ... --python art/world_assets/wildlife/tripo_build.py -- cashmere_goat --render
"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = os.path.abspath(argv[0]), os.path.abspath(argv[1])

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.wm.obj_import(filepath=os.path.join(SRC, "base.obj"), forward_axis="NEGATIVE_Z", up_axis="Y")
ob = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]
ob.data.transform(ob.matrix_world)
ob.matrix_world = Matrix()
me = ob.data
co = [v.co for v in me.vertices]
z0, z1 = min(c.z for c in co), max(c.z for c in co)
# the long axis of the body in plan, from where the feet stand
low = [c for c in co if c.z < z0 + 0.05 * (z1 - z0)]
mx = sum(c.x for c in low) / len(low)
my = sum(c.y for c in low) / len(low)
sxx = sum((c.x - mx) ** 2 for c in low)
syy = sum((c.y - my) ** 2 for c in low)
sxy = sum((c.x - mx) * (c.y - my) for c in low)
ang = 0.5 * math.atan2(2 * sxy, sxx - syy)
ax = Vector((math.cos(ang), math.sin(ang), 0.0))
top = [c for c in co if c.z > z1 - 0.08 * (z1 - z0)]
tc = sum(top, Vector()) / len(top)
if (tc - Vector((mx, my, tc.z))).dot(ax) < 0:
    ax = -ax  # pointing at the head
# turn so the head points -X
yaw = math.atan2(ax.y, ax.x)
me.transform(Matrix.Rotation(math.pi - yaw, 4, "Z"))
print("HYPER %s: %d faces, %.2f m tall; head was %.0f deg from +X" % (os.path.basename(SRC), len(me.polygons), z1 - z0, math.degrees(yaw)))

m = bpy.data.materials.new("hyper")
m.use_nodes = True
nt = m.node_tree
bsdf = nt.nodes["Principled BSDF"]
bsdf.inputs["Roughness"].default_value = 0.9
col = nt.nodes.new("ShaderNodeTexImage")
col.image = bpy.data.images.load(os.path.join(SRC, "texture_diffuse.png"))
nt.links.new(col.outputs["Color"], bsdf.inputs["Base Color"])
npath = os.path.join(SRC, "texture_normal.png")
if os.path.exists(npath):
    nimg = nt.nodes.new("ShaderNodeTexImage")
    nimg.image = bpy.data.images.load(npath)
    nimg.image.colorspace_settings.name = "Non-Color"
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(nimg.outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
me.materials.clear()
me.materials.append(m)
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_yup=True,
                          export_image_format="AUTO", export_draco_mesh_compression_enable=False)
print("WROTE", OUT)
