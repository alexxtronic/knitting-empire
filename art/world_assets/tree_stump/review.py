"""Review pictures of the DELIVERED file, out/tree_stump.glb, loaded into an empty scene.

  Blender --background --factory-startup --python-exit-code 1 --python review.py

Writes to review/final/: ref_material.png and ref_clay.png from the camera fitted to ref/stump.png
(az 0, shape.EL, shape.LENS, framed as the skill's review_render.py frames), game.png from the game's camera
(az 30, elevation 50, 50 mm) with game_90px.png at the size it has on screen, and back.png, top.png, left_seam.png, right_seam.png
(the bark's two UV strips meet at the sides).
A holdout plane at z = 0 hides the 3 cm skirt, as the game's ground does; the ground stays transparent.
One sun and an even sky, Standard view transform, so the base colour reads as painted."""
import bpy, math, os, sys
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import shape  # noqa: E402

OUT = os.path.join(HERE, "review", "final")


def view_direction(az, el):
    az, el = math.radians(az), math.radians(el)
    return Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))


def fit_camera(cam, corners, centre, dirv, W, H, lens, margin=1.15):
    q = (-dirv).to_track_quat("-Z", "Y")
    cam.rotation_mode = "QUATERNION"
    cam.rotation_quaternion = q
    R = q.to_matrix()
    xa, ya = R @ Vector((1, 0, 0)), R @ Vector((0, 1, 0))
    cam.data.sensor_fit = "HORIZONTAL"
    cam.data.sensor_width = 36.0
    cam.data.lens = lens
    th = math.atan(36.0 / (2 * lens))
    tv = math.atan((36.0 / (W / H)) / (2 * lens))
    d = 0.0
    for p in corners:
        r = p - centre
        d = max(d, r.dot(dirv) + abs(r.dot(xa)) * margin / math.tan(th), r.dot(dirv) + abs(r.dot(ya)) * margin / math.tan(tv))
    cam.location = centre + dirv * d
    cam.data.clip_start, cam.data.clip_end = 0.01, 1000


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    bpy.ops.import_scene.gltf(filepath=os.path.join(HERE, "out", "tree_stump.glb"))
    ob = next(o for o in scene.objects if o.type == "MESH")
    mat = ob.data.materials[0]
    # the gate box: the stump above the ground (the skirt is under it)
    pts = [ob.matrix_world @ v.co for v in ob.data.vertices]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), 0.0))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    corners = [Vector((x, y, z)) for x in (lo.x, hi.x) for y in (lo.y, hi.y) for z in (lo.z, hi.z)]
    centre = (lo + hi) / 2

    g = bpy.data.meshes.new("ground")
    g.from_pydata([(-4, -4, 0), (4, -4, 0), (4, 4, 0), (-4, 4, 0)], [], [(0, 1, 2, 3)])
    hold = bpy.data.materials.new("holdout")
    nt = hold.node_tree
    out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
    nt.links.new(nt.nodes.new("ShaderNodeHoldout").outputs[0], out.inputs["Surface"])
    g.materials.append(hold)
    scene.collection.objects.link(bpy.data.objects.new("ground", g))

    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 2.6
    sun.data.angle = math.radians(8)
    sun.rotation_euler = (math.radians(40), 0, math.radians(-35))       # from the upper front left, as in ref
    scene.collection.objects.link(sun)
    world = bpy.data.worlds.new("w")
    scene.world = world
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (1, 1, 1, 1)
    bg.inputs["Strength"].default_value = 0.38

    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 64
    scene.cycles.use_denoising = True
    scene.render.film_transparent = True
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    os.makedirs(OUT, exist_ok=True)

    clay = bpy.data.materials.new("clay")
    cb = next(n for n in clay.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    cb.inputs["Base Color"].default_value = (0.45, 0.45, 0.45, 1)
    cb.inputs["Roughness"].default_value = 0.9

    def shot(name, az, el, lens, W, H, material=mat):
        ob.data.materials[0] = material
        scene.render.resolution_x, scene.render.resolution_y = W, H
        fit_camera(cam, corners, centre, view_direction(az, el), W, H, lens)
        scene.render.filepath = os.path.join(OUT, name)
        bpy.ops.render.render(write_still=True)

    shot("ref_material.png", 0, shape.EL, shape.LENS, 1536, 1024)
    shot("ref_clay.png", 0, shape.EL, shape.LENS, 1536, 1024, clay)      # geometry only: LOW's own shape
    shot("game.png", 30, 50, 50, 1024, 1024)
    shot("back.png", 180, 25, 50, 1024, 1024)
    shot("left_seam.png", 270, 25, 50, 1024, 1024)      # the UV seams run down the two sides
    shot("right_seam.png", 90, 25, 50, 1024, 1024)
    shot("top.png", 0, 89.9, 50, 1024, 1024)
    # the size on screen: the stump about 90 px tall from the game's camera
    scene.render.resolution_x = scene.render.resolution_y = 256
    fit_camera(cam, corners, centre, view_direction(30, 50), 256, 256, 50)
    ob.data.materials[0] = mat
    scene.render.filepath = os.path.join(OUT, "_game_small.png")
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
