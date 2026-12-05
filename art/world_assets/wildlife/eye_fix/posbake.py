# Blender: for each glb render a flat front view (1400px, ortho 0.5 m, centred on the head bone) and bake world positions to a float UV map.
import bpy, sys, os, math, json
import numpy as np
from mathutils import Vector
argv = sys.argv[sys.argv.index("--")+1:]
OUT = argv[0]; ids = argv[1:]
R = "/Users/alexdamore/Desktop/Vibe_Code/knitting-empire/"
for pid in ids:   # pid like assets/wildlife/raccoon.glb
    name = os.path.basename(pid).replace(".glb", "")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=R + pid)
    arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
    meshes = [o for o in bpy.data.objects if o.type == 'MESH' and o.visible_get()]
    hb = [b for b in arm.pose.bones if 'head' in b.name.lower()][0]
    hp = arm.matrix_world @ hb.head
    tip = arm.matrix_world @ hb.tail
    sc = bpy.context.scene
    sc.view_settings.view_transform = 'Standard'; sc.view_settings.look = 'None'
    sc.render.engine = 'BLENDER_WORKBENCH'
    sc.display.shading.light = 'FLAT'; sc.display.shading.color_type = 'TEXTURE'
    sc.render.resolution_x = sc.render.resolution_y = 1400
    sc.render.film_transparent = True
    cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = 'ORTHO'; cam.data.ortho_scale = 0.5
    ctr = hp + Vector((0, 0, 0.02))
    cam.location = ctr + Vector((0, -3, 0))
    cam.rotation_euler = (math.radians(90), 0, 0)
    sc.render.filepath = os.path.join(OUT, name + "_flat.png")
    bpy.ops.render.render(write_still=True)
    # position bake
    me = meshes[0]
    mat = bpy.data.materials.new('pos'); mat.use_nodes = True
    nt = mat.node_tree
    for n in list(nt.nodes): nt.nodes.remove(n)
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    em = nt.nodes.new("ShaderNodeEmission"); out = nt.nodes.new("ShaderNodeOutputMaterial")
    tex = nt.nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.new("pos", 2048, 2048, alpha=False, float_buffer=True)
    img.colorspace_settings.name = "Non-Color"
    tex.image = img; nt.nodes.active = tex
    nt.links.new(geo.outputs["Position"], em.inputs["Color"]); nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    for o in meshes:
        o.data.materials.clear(); o.data.materials.append(mat)
        o.hide_render = False
    sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 1
    bpy.ops.object.select_all(action='DESELECT')
    me.select_set(True); bpy.context.view_layer.objects.active = me
    print('ME',me.name,me.visible_get(),me.hide_viewport,me.hide_get(),me.select_get(),[o.name for o in bpy.context.selected_objects], bpy.app.version_string)
    sc.render.bake.margin = 6
    bpy.ops.object.bake(type='EMIT')
    a = np.array(img.pixels[:], dtype=np.float32).reshape(2048, 2048, 4)[:, :, :3]
    np.save(os.path.join(OUT, name + "_pos.npy"), a[::-1].copy())
    json.dump({"hp": list(hp), "ctr": list(ctr)}, open(os.path.join(OUT, name + "_meta.json"), "w"))
    print("DONE", name, tuple(hp), len(meshes))
