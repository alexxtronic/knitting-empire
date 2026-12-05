import bpy, sys, os, math
from mathutils import Vector
argv = sys.argv[sys.argv.index("--")+1:]
OUT = argv[0]; ids = argv[1:]
for pid in ids:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    path = pid if pid.startswith("/") else "/Users/alexdamore/Desktop/Vibe_Code/knitting-empire/" + pid
    bpy.ops.import_scene.gltf(filepath=path)
    arm = [o for o in bpy.data.objects if o.type=='ARMOR' or o.type=='ARMATURE'][0]
    meshes=[o for o in bpy.data.objects if o.type=='MESH']
    head=[b for b in arm.pose.bones if 'head' in b.name.lower()]
    hb = head[0] if head else None
    hp = arm.matrix_world @ hb.head if hb else Vector((0,0,1))
    # forward: from the 'head' bone tail direction
    tip = arm.matrix_world @ hb.tail
    fwd = (tip-hp); fwd.z=0
    if fwd.length<1e-4: fwd=Vector((0,-1,0))
    fwd.normalize()
    # head size from mesh verts near head
    sc=bpy.context.scene
    sc.render.engine='BLENDER_WORKBENCH'
    sc.display.shading.light='FLAT'; sc.display.shading.color_type='TEXTURE'
    sc.render.resolution_x=sc.render.resolution_y=700
    sc.world=bpy.data.worlds.new('w'); sc.world.color=(0.6,0.7,0.6)
    cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam
    cam.data.type='ORTHO'
    bb=[ (o.matrix_world@Vector(c)) for o in meshes for c in o.bound_box]
    size=max(v.length for v in [Vector((max(b.x for b in bb)-min(b.x for b in bb),max(b.y for b in bb)-min(b.y for b in bb),0))])
    for name,ang in (("front",0),("q",40),("side",90)):
        a=math.radians(ang)
        d=Vector((fwd.x*math.cos(a)-fwd.y*math.sin(a), fwd.x*math.sin(a)+fwd.y*math.cos(a),0))
        c=hp+Vector((0,0,0.02))+d*3
        cam.location=c
        look=(hp+Vector((0,0,0.02))-c).normalized()
        cam.rotation_euler=look.to_track_quat('-Z','Y').to_euler()
        cam.data.ortho_scale=float(os.environ.get("SCALE","0.5"))
        sc.render.filepath=os.path.join(OUT,os.path.basename(pid).replace('.glb','')+"_"+name+".png")
        bpy.ops.render.render(write_still=True)
    print("HEAD",pid,hb.name if hb else None,tuple(hp),tuple(fwd))
