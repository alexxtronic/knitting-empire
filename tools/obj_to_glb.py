"""An unrigged Hyper3D (Rodin) character export (base.obj + texture_diffuse.png, no .mtl, no skeleton)
as a textured GLB that tools/rig_sculpt.py can take.

    Blender -b --factory-startup --python-exit-code 1 -P tools/obj_to_glb.py -- <export folder> <out.glb>

The OBJ is Y up and faces +Z, which Blender's importer turns into Z up, facing -Y: what rig_sculpt.py
expects. Only the base colour goes along (rig_sculpt.py keeps nothing else); the export's normal,
roughness and metallic maps are left behind. The mesh is not thinned here: rig_sculpt.py welds and
decimates it (--faces).
"""
import os
import sys

import bpy

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = os.path.abspath(argv[0]), os.path.abspath(argv[1])

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.wm.obj_import(filepath=os.path.join(SRC, "base.obj"))
ob = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]
img = bpy.data.images.load(os.path.join(SRC, "texture_diffuse.png"))
m = bpy.data.materials.new("body")
m.use_nodes = True
tex = m.node_tree.nodes.new("ShaderNodeTexImage")
tex.image = img
bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
m.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
ob.data.materials.clear()
ob.data.materials.append(m)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True, export_animations=False)
print("WROTE", OUT, "verts", len(ob.data.vertices), "faces", len(ob.data.polygons), "texture", tuple(img.size))
