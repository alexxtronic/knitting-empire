class_name StairParts
extends RefCounted
## What a flight of stairs looks like (Alex, 2026-12-06): plank treads with rounded nosings and risers, a board
## either side, chunky newel posts with caps, a square baluster to each step and a sloped handrail, drawn from
## Alex's ChatGPT staircase (art/world_assets/stairs/ref/stairs_chatgpt.png) in the honey-oak plank map
## (assets/textures/stairs/stair_planks.png, made by art/world_assets/stairs/build.py). Parts are built in code
## from boxes and extruded profiles with UVs in metres, so the grain always runs along each board. A flight is
## five meshes (Treads, Stringers, Balusters, Rails, Newels); `parts` keeps each piece's box for the checks.
## Only how a flight LOOKS lives here: where it stands and what blocks is house_builder.gd's.

const TEX := "res://assets/textures/stairs/stair_planks.png"
const TEX_N := "res://assets/textures/stairs/stair_planks_n.png"
const TILE_U := 1.2 # metres along the grain one tile covers
const TILE_V := 0.9 # metres across it (six boards of 15 cm)

const TREAD_TH := 0.035
const NOSE := 0.025 # how far a tread overhangs its riser
const RISER_TH := 0.02
const STRING_W := 0.04 # the side boards' thickness
const NEWEL := 0.09 # the posts' square
const BAL := 0.035 # a baluster's square
const RAIL_W := 0.07
const RAIL_H := 0.06
const RAIL_UP := 0.84 # the handrail's middle over the line of the nosings
const NEWEL_UP := 1.02 # a post's height over the floor it stands on (cap and top come on that)
const CAP_UP := 0.07 # what the cap and top add over the post
const GUARD_UP := 0.9 # the landing guard rail's middle over the upper floor

static var _mat: StandardMaterial3D = null

var steps: int
var run: float
var rise_total: float
var width: float
var parts: Array = [] # {"kind": String, "aabb": AABB} in the flight's own space
var _sets: Dictionary = {} # kind -> {"v","n","uv","i"}


func _init(p_steps: int, p_run: float, p_rise: float, p_width: float) -> void:
	steps = p_steps
	run = p_run
	rise_total = p_rise
	width = p_width


static func material() -> StandardMaterial3D:
	if _mat != null:
		return _mat
	_mat = StandardMaterial3D.new()
	_mat.albedo_texture = load(TEX) as Texture2D
	_mat.albedo_color = Color(0.9, 0.86, 0.8)
	_mat.normal_enabled = true
	_mat.normal_texture = load(TEX_N) as Texture2D
	_mat.normal_scale = 0.8
	_mat.roughness = 0.82
	_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return _mat


## Builds the whole flight under node. Returns the meshes by kind.
func build(node: Node3D) -> Dictionary:
	var t := run / steps
	var r := rise_total / steps
	var hw := width * 0.5
	var slope := r / t
	for i in steps:
		_tread(i, t, r, hw)
	for sx in [-1.0, 1.0]:
		_stringer(sx * (hw - STRING_W * 0.5), t, r)
		var nx: float = sx * (hw - NEWEL * 0.5)
		# the rail's line: y over the nosings' line at z
		var za := -NEWEL * 0.5 - 0.03
		var zb := run - NEWEL * 0.5
		var ya := r + slope * za + RAIL_UP
		var yb := r + slope * zb + RAIL_UP
		_newel("newel_foot", Vector3(nx, 0.0, za), NEWEL_UP)
		_newel("newel_top", Vector3(nx, rise_total, zb), NEWEL_UP)
		_rail(Vector3(nx, ya, za), Vector3(nx, yb, zb), "rail")
		for i in steps:
			var zc := i * t + t * 0.5
			var base := r * (i + 1)
			var top := r + slope * zc + RAIL_UP - RAIL_H * 0.5 + 0.01
			_box("baluster", Vector3(nx, (base + top) * 0.5, zc), Vector3(BAL, top - base, BAL), Basis.IDENTITY, 1)
	return _emit(node)


## The guard round the stairwell's open edges on the floor above: a rail either side of the hole and one across its
## far end, standing on the floor just outside it. Built in the flight's own space (y 0 is the upper floor).
func build_guard(node: Node3D, across: bool = true) -> Dictionary:
	var hw := width * 0.5
	var gx := hw + 0.055
	var z0 := -0.06 if across else NEWEL * 0.5
	var z1 := run - NEWEL * 0.5
	var ry := GUARD_UP
	var gn := 0.08
	for sx in [-1.0, 1.0]:
		_newel("guard_newel", Vector3(sx * gx, 0.0, z0), ry - 0.02, gn)
		_newel("guard_newel", Vector3(sx * gx, 0.0, z1), ry - 0.02, gn)
		_rail(Vector3(sx * gx, ry, z0), Vector3(sx * gx, ry, z1), "guard_rail")
		var z := z0 + 0.2
		while z < z1 - 0.1:
			_box("guard_baluster", Vector3(sx * gx, (ry - RAIL_H * 0.5) * 0.5, z), Vector3(BAL, ry - RAIL_H * 0.5, BAL), Basis.IDENTITY, 1)
			z += 0.2
	if not across: # a wall closes the far end
		return _emit(node)
	# across the far end, between the two corner posts
	_rail(Vector3(-gx, ry, z0), Vector3(gx, ry, z0), "guard_rail")
	var x := -gx + 0.2
	while x < gx - 0.1:
		_box("guard_baluster", Vector3(x, (ry - RAIL_H * 0.5) * 0.5, z0), Vector3(BAL, ry - RAIL_H * 0.5, BAL), Basis.IDENTITY, 1)
		x += 0.2
	return _emit(node)


func _emit(node: Node3D) -> Dictionary:
	var out: Dictionary = {}
	for kind in _sets:
		var s: Dictionary = _sets[kind]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = PackedVector3Array(s["v"])
		arr[Mesh.ARRAY_NORMAL] = PackedVector3Array(s["n"])
		arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array(s["uv"])
		arr[Mesh.ARRAY_INDEX] = PackedInt32Array(s["i"])
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.name = String(kind).capitalize().replace(" ", "")
		mi.mesh = mesh
		mi.material_override = material()
		node.add_child(mi)
		out[kind] = mi
	return out


# --- pieces -------------------------------------------------------------------------------------

## One step: tread (rounded nosing) and riser as one extruded L, grain along x.
func _tread(i: int, t: float, r: float, hw: float) -> void:
	var y := r * (i + 1)
	var z0 := i * t
	var z1 := (i + 1) * t + (RISER_TH if i < steps - 1 else 0.0)
	var o := NOSE
	var th := TREAD_TH
	var poly := PackedVector2Array([
		Vector2(z0, y - r), Vector2(z0 + RISER_TH, y - r), Vector2(z0 + RISER_TH, y - th), Vector2(z1, y - th), Vector2(z1, y),
		Vector2(z0 - o + 0.016, y), Vector2(z0 - o + 0.005, y - 0.004), Vector2(z0 - o, y - 0.016), Vector2(z0 - o, y - th), Vector2(z0, y - th)])
	var x0 := -hw + STRING_W - 0.005
	var x1 := hw - STRING_W + 0.005
	_prism("tread", poly, x0, x1, func(p: Vector2) -> Vector2: return Vector2(p.y / TILE_U, p.x / TILE_V), 0)


## The board either side: top edge on the line of the nosings, a hand under it, standing on the floor.
func _stringer(cx: float, t: float, r: float) -> void:
	var s := r / t
	var h := 0.30
	var zt := run - t # where the line reaches the upper floor
	# the bottom edge runs parallel to the top line, h below it (top line y = r + s z)
	var poly := PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.0, r), Vector2(zt, rise_total), Vector2(run, rise_total), Vector2(run, r + s * run - h),
		Vector2((h - r) / s, 0.0)])
	var dir := Vector2(1.0, s).normalized()
	var perp := Vector2(-dir.y, dir.x)
	_prism("stringer", poly, cx - STRING_W * 0.5, cx + STRING_W * 0.5,
		func(p: Vector2) -> Vector2: return Vector2(p.dot(dir) / TILE_U, p.dot(perp) / TILE_V), 0)


## A post with a collar, a cap and a small top block, base centre c, height h of post.
func _newel(kind: String, c: Vector3, h: float, w: float = NEWEL) -> void:
	_box(kind, c + Vector3(0, h * 0.5, 0), Vector3(w, h, w), Basis.IDENTITY, 1)
	_box(kind, c + Vector3(0, h + 0.015, 0), Vector3(w + 0.025, 0.03, w + 0.025), Basis.IDENTITY, 0)
	_box(kind, c + Vector3(0, h + 0.045, 0), Vector3(w - 0.015, 0.03, w - 0.015), Basis.IDENTITY, 0)


## A handrail between two centre points, its length along the grain.
func _rail(a: Vector3, b: Vector3, kind: String) -> void:
	var d := b - a
	var len := d.length()
	var zdir := d / len
	var xdir := Vector3(1, 0, 0)
	if absf(zdir.x) > 0.9:
		xdir = Vector3(0, 0, 1)
	var ydir := zdir.cross(xdir).normalized()
	if ydir.y < 0.0:
		ydir = -ydir
	xdir = ydir.cross(zdir).normalized()
	var basis := Basis(xdir, ydir, zdir)
	_box(kind, (a + b) * 0.5, Vector3(RAIL_W, RAIL_H, len + 0.0), basis, 2)


# --- geometry ----------------------------------------------------------------------------------

func _mset(kind: String) -> Dictionary:
	if not _sets.has(kind):
		_sets[kind] = {"v": [], "n": [], "uv": [], "i": []}
	return _sets[kind]


func _tri(s: Dictionary, a: Vector3, b: Vector3, c: Vector3, n: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0: # Godot's front is clockwise
		var tp := b
		b = c
		c = tp
		var tu := ub
		ub = uc
		uc = tu
	var base: int = (s["v"] as Array).size()
	(s["v"] as Array).append_array([a, b, c])
	(s["n"] as Array).append_array([n, n, n])
	(s["uv"] as Array).append_array([ua, ub, uc])
	(s["i"] as Array).append_array([base, base + 1, base + 2])


## The part's kind decides the mesh: treads and stringers each have their own, the rest are grouped.
func _group(kind: String) -> String:
	match kind:
		"tread": return "treads"
		"stringer": return "stringers"
		"baluster", "guard_baluster": return "balusters"
		"rail", "guard_rail": return "rails"
		_: return "newels"


func _box(kind: String, c: Vector3, size: Vector3, basis: Basis, grain: int) -> void:
	var s := _mset(("guard_" if kind.begins_with("guard") else "") + _group(kind))
	var half := size * 0.5
	var lo := c
	var hi := c
	var first := true
	var jitter := float(absi(hash(Vector3i(roundi(c.x * 100.0), roundi(c.y * 100.0), roundi(c.z * 100.0)))) % 6) / 6.0
	for n in 3:
		for sg in [-1.0, 1.0]:
			var pa := (n + 1) % 3
			var qa := (n + 2) % 3
			var nrm: Vector3 = basis[n] * sg
			var fc: Vector3 = c + nrm * half[n]
			var ea: Vector3 = basis[pa] * half[pa]
			var eb: Vector3 = basis[qa] * half[qa]
			var corners := [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]
			var pts: Array = []
			var uvs: Array = []
			for cr in corners:
				var p: Vector3 = fc + ea * cr[0] + eb * cr[1]
				var lp: float = cr[0] * half[pa]
				var lq: float = cr[1] * half[qa]
				var uv := Vector2(lp / TILE_U, lq / TILE_V)
				if grain == qa:
					uv = Vector2(lq / TILE_U, lp / TILE_V)
				uv += Vector2(jitter * 0.37, jitter)
				pts.append(p)
				uvs.append(uv)
				if first:
					lo = p
					hi = p
					first = false
				lo = lo.min(p)
				hi = hi.max(p)
			_tri(s, pts[0], pts[1], pts[2], nrm, uvs[0], uvs[1], uvs[2])
			_tri(s, pts[0], pts[2], pts[3], nrm, uvs[0], uvs[2], uvs[3])
	parts.append({"kind": kind, "aabb": AABB(lo, hi - lo)})


## A profile in (z, y) extruded along x from x0 to x1. cap_uv maps a profile point to the caps' UV; the sides get
## their u along x (the grain) and v along the profile's edge.
func _prism(kind: String, poly: PackedVector2Array, x0: float, x1: float, cap_uv: Callable, _grain: int) -> void:
	var s := _mset(_group(kind))
	var idx := Geometry2D.triangulate_polygon(poly)
	var jv := float(absi(hash(poly[0])) % 6) / 6.0
	for k in range(0, idx.size(), 3):
		for end in 2:
			var x: float = x1 if end == 1 else x0
			var nrm := Vector3(1 if end == 1 else -1, 0, 0)
			var a := poly[idx[k]]
			var b := poly[idx[k + 1]]
			var c := poly[idx[k + 2]]
			_tri(s, Vector3(x, a.y, a.x), Vector3(x, b.y, b.x), Vector3(x, c.y, c.x), nrm,
				cap_uv.call(a) + Vector2(0, jv), cap_uv.call(b) + Vector2(0, jv), cap_uv.call(c) + Vector2(0, jv))
	var area := 0.0
	for k in poly.size():
		var pa := poly[k]
		var pb := poly[(k + 1) % poly.size()]
		area += pa.x * pb.y - pb.x * pa.y
	var run_len := 0.0
	var lo := Vector3(x0, 1e9, 1e9)
	var hi := Vector3(x1, -1e9, -1e9)
	for k in poly.size():
		var a := poly[k]
		var b := poly[(k + 1) % poly.size()]
		lo.y = minf(lo.y, a.y)
		lo.z = minf(lo.z, a.x)
		hi.y = maxf(hi.y, a.y)
		hi.z = maxf(hi.z, a.x)
		var e := b - a
		var el := e.length()
		if el < 0.0005:
			continue
		var outn2 := Vector2(e.y, -e.x).normalized() # outward for a counter-clockwise profile
		if area < 0.0:
			outn2 = -outn2
		var nrm3 := Vector3(0, outn2.y, outn2.x)
		var u0 := x0 / TILE_U
		var u1 := x1 / TILE_U
		var v0 := run_len / TILE_V + jv
		var v1 := (run_len + el) / TILE_V + jv
		var p0 := Vector3(x0, a.y, a.x)
		var p1 := Vector3(x1, a.y, a.x)
		var p2 := Vector3(x1, b.y, b.x)
		var p3 := Vector3(x0, b.y, b.x)
		_tri(s, p0, p1, p2, nrm3, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1))
		_tri(s, p0, p2, p3, nrm3, Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1))
		run_len += el
	parts.append({"kind": kind, "aabb": AABB(lo, hi - lo)})
