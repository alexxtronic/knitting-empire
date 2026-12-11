extends Node
## Christmas lights (the town revival, 2026-12-11; docs/TOWN_REVIVAL.md part 5). While `xmas_ok`
## (Winter, and the first snow done when that module is on) she can string lights on a town business
## (a row on the ground ring near it) and on any tree (its menu). Bulbs are one MultiMesh per building
## or tree (small emissive spheres in red, green, gold and white), twinkling by a per-instance phase and
## brighter at night; no OmniLights. Packed away (hidden) outside Winter. Each purchase adds a little
## reputation. State: Game.flags["xmas_lights"] = {"b": {building key: day}, "t": {"kind@x,z": day}}.
## Every number and line is a draft (data/xmas_lights.json).

static var on := true

const Data = preload("res://scripts/data.gd")
const Town = preload("res://scripts/town.gd")
const Forage = preload("res://scripts/forage.gd")

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
uniform float glow = 1.2;
uniform float speed = 2.2;
varying vec3 v_col;
varying float v_tw;
void vertex() {
	v_col = COLOR.rgb;
	float ph = INSTANCE_CUSTOM.x * 6.2831;
	float sp = 0.7 + INSTANCE_CUSTOM.y * 0.8;
	v_tw = 0.55 + 0.45 * sin(TIME * speed * sp + ph);
}
void fragment() {
	ALBEDO = v_col * glow * v_tw;
}
"""

var main: Node
var cfg: Dictionary = {}
var root: Node3D
var mat: ShaderMaterial
var mesh: SphereMesh
var bnodes := {} # building key -> MultiMeshInstance3D
var tnodes := {} # tree key -> MultiMeshInstance3D
var tree_els := {} # tree key -> El
var _t := 0.0
var _ok := false
var _winter := false
var _tree_scan := -99.0


func _ready() -> void:
	on = bool(main.module_on.get("xmas_lights", true)) if main != null else true
	cfg = Data.load_json("xmas_lights")
	root = Node3D.new()
	root.name = "XmasLights"
	main.add_child(root)
	var sh := Shader.new()
	sh.code = SHADER
	mat = ShaderMaterial.new()
	mat.shader = sh
	mesh = SphereMesh.new()
	mesh.radius = 0.09
	mesh.height = 0.18
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = mat
	if not on:
		return
	main.extra_ground_rows.append(_ground_rows)
	main.extra_ground_actions.append(_ground_action)
	main.extra_tree_rows.append(_tree_rows)
	main.extra_tree_actions.append(_tree_action)
	_refresh_ok()


# --- state ---------------------------------------------------------------------------------------

func st() -> Dictionary:
	var s: Variant = Game.flags.get("xmas_lights", null)
	if not (s is Dictionary):
		s = {}
	var d: Dictionary = s
	for k in ["b", "t"]:
		if not (d.get(k) is Dictionary):
			d[k] = {}
	Game.flags["xmas_lights"] = d
	return d


func count() -> int:
	var s := st()
	return (s["b"] as Dictionary).size() + (s["t"] as Dictionary).size()


func _line(k: String, fallback: String) -> String:
	return str((cfg.get("lines", {}) as Dictionary).get(k, fallback))


## Winter, and the first snow done (when that module is on).
func _refresh_ok() -> bool:
	_winter = Game.season_name() == "Winter"
	var snow_on: bool = bool(main.module_on.get("first_snow", false))
	var ok: bool = on and Game.flag("act1_done") == true and _winter and (not snow_on or Game.flag("first_snow_done") == true)
	if ok != _ok or Game.flags.get("xmas_ok") != ok:
		Game.flags["xmas_ok"] = ok
	_ok = ok
	return ok


# --- the rows ------------------------------------------------------------------------------------

func _price_of(key: String) -> int:
	if key.begins_with("co_"):
		return int(cfg.get("company_price", 150))
	var b: Dictionary = (cfg.get("buildings", {}) as Dictionary).get(key, {})
	return int(b.get("price", cfg.get("default_price", 150)))


func _name_of(key: String, fallback: String) -> String:
	var b: Dictionary = (cfg.get("buildings", {}) as Dictionary).get(key, {})
	return str(b.get("name", fallback))


## Every business she can light: [key, node, label, rects (ground), centre].
func businesses() -> Array:
	var out: Array = []
	for e in Town.built:
		var kind := str(e[1])
		if not (kind.begins_with("building_") or kind == "market_stall"):
			continue
		if not is_instance_valid(e[0]) or not (e[0] as Node3D).is_inside_tree():
			continue
		var rects: Array = e[3] if e.size() > 3 else []
		out.append({"key": kind, "node": e[0], "name": _name_of(kind, str(e[2])), "rects": rects})
	var tg = main.get("towngrowth")
	if tg != null:
		var list: Dictionary = (Game.flags.get("companies", {}) as Dictionary).get("list", {})
		for f in tg.companies():
			if not is_instance_valid(f) or not f.has_meta("co"):
				continue
			var n := str(f.get_meta("co"))
			var nm := "your shop"
			if list.has(n):
				nm = str((list[n] as Dictionary).get("name", nm))
			out.append({"key": "co_" + n, "node": f, "name": nm, "rects": []})
	return out


func _dist_to(b: Dictionary, g: Vector3) -> float:
	var p := Vector2(g.x, g.z)
	var best := 1e9
	for r in b["rects"]:
		var rr := r as Rect2
		var cx := clampf(p.x, rr.position.x, rr.end.x)
		var cy := clampf(p.y, rr.position.y, rr.end.y)
		best = minf(best, p.distance_to(Vector2(cx, cy)))
	if best < 1e8:
		return best
	var n: Node3D = b["node"] # a company has no rects of its own: its middle, less its half width
	return p.distance_to(Vector2(n.global_position.x, n.global_position.z)) - 4.0


func nearest_business(g: Vector3) -> Dictionary:
	var best := {}
	var bd := float(cfg.get("reach", 8.0))
	for b in businesses():
		var d := _dist_to(b, g)
		if d <= bd:
			bd = d
			best = b
	return best


func _ground_rows(g: Vector3) -> Array:
	if not on or not _refresh_ok():
		return []
	var rows: Array = _tree_ground_rows(g)
	var b := nearest_business(g)
	if b.is_empty() or (st()["b"] as Dictionary).has(str(b["key"])):
		return rows
	var price := _price_of(str(b["key"]))
	var label := _line("building_row", "String Christmas lights on %s  (%dc)") % [str(b["name"]), price]
	var enough: bool = Game.coins >= price
	if not enough:
		label += "  ·  " + _line("short", "Need %dc more") % (price - Game.coins)
	rows.append(main._act("xmas_b:" + str(b["key"]), label, enough))
	return rows


## The nearest tree that isn't lit yet within `tree_ground_reach` of a ground click (the axe in hand
## fells a tree on a click, so its own menu can't be reached then).
func nearest_unlit_tree(g: Vector3):
	if main.god == null:
		return null
	var lit: Dictionary = st()["t"]
	var best = null
	var bd := float(cfg.get("tree_ground_reach", 3.0))
	for el in main.god.els:
		if not el.scenery or el.cut or el.deleted or not Forage.is_tree(str(el.kind)):
			continue
		var d := Vector2(el.xf.origin.x - g.x, el.xf.origin.z - g.z).length()
		if d <= bd and not lit.has(Forage.key_of(el)):
			bd = d
			best = el
	return best


func _tree_ground_rows(g: Vector3) -> Array:
	var el = nearest_unlit_tree(g)
	if el == null:
		return []
	var cap := int(cfg.get("tree_max", 60))
	if (st()["t"] as Dictionary).size() >= cap:
		return [main._act("xmas_none", _line("full", "You have lit %d trees already") % cap, false)]
	var price := int(cfg.get("tree_price", 40))
	var label := _line("tree_ground_row", "String Christmas lights on that tree  (%dc)") % price
	var enough: bool = Game.coins >= price
	if not enough:
		label += "  ·  " + _line("short", "Need %dc more") % (price - Game.coins)
	return [main._act("xmas_tree_g", label, enough)]


func _ground_action(id: String, g: Vector3) -> bool:
	if id == "xmas_tree_g":
		var el = nearest_unlit_tree(g)
		if el != null:
			buy_tree(el)
		return true
	if not id.begins_with("xmas_b:"):
		return false
	buy_building(id.substr(7))
	return true


func _tree_rows(tree) -> Array:
	if not on or not _refresh_ok() or tree == null:
		return []
	var key: String = Forage.key_of(tree)
	if (st()["t"] as Dictionary).has(key):
		return []
	var price := int(cfg.get("tree_price", 40))
	var cap := int(cfg.get("tree_max", 60))
	if (st()["t"] as Dictionary).size() >= cap:
		return [main._act("xmas_none", _line("full", "You have lit %d trees already") % cap, false)]
	var label := _line("tree_row", "String Christmas lights on this tree  (%dc)") % price
	var enough: bool = Game.coins >= price
	if not enough:
		label += "  ·  " + _line("short", "Need %dc more") % (price - Game.coins)
	return [main._act("xmas_tree", label, enough)]


func _tree_action(id: String, tree) -> bool:
	if id != "xmas_tree":
		return false
	buy_tree(tree)
	return true


# --- buying --------------------------------------------------------------------------------------

func buy_building(key: String) -> bool:
	if not _refresh_ok() or (st()["b"] as Dictionary).has(key):
		return false
	var price := _price_of(key)
	var nm := key
	for b in businesses():
		if str(b["key"]) == key:
			nm = str(b["name"])
	if not Game.spend(price):
		return false
	(st()["b"] as Dictionary)[key] = Game.day
	_after_purchase(_line("done_building", "%s glows with Christmas lights.") % (nm[0].to_upper() + nm.substr(1)))
	return true


func buy_tree(tree) -> bool:
	if not _refresh_ok() or tree == null:
		return false
	var key: String = Forage.key_of(tree)
	var s := st()
	if (s["t"] as Dictionary).has(key) or (s["t"] as Dictionary).size() >= int(cfg.get("tree_max", 60)):
		return false
	if not Game.spend(int(cfg.get("tree_price", 40))):
		return false
	(s["t"] as Dictionary)[key] = Game.day
	tree_els[key] = tree
	_after_purchase(_line("done_tree", "A tree twinkles with Christmas lights."))
	return true


func _after_purchase(msg: String) -> void:
	var rep = main.get("reputation")
	if rep != null and rep.has_method("add"):
		rep.add("lights", float(cfg.get("rep", 0.5)))
	main.hud.show_toast(msg)
	_sync()


# --- the bulbs -----------------------------------------------------------------------------------

func _colour(i: int, seed_: int) -> Color:
	var cols: Array = cfg.get("colors", ["#e8372c", "#2fae4a", "#ffc83a", "#fff1d6"])
	return Color.html(str(cols[(i + seed_) % cols.size()]))


func _mm(pts: Array, seed_: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = pts.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ + 17
	for i in pts.size():
		mm.set_instance_transform(i, Transform3D(Basis(), pts[i] as Vector3))
		mm.set_instance_color(i, _colour(i, seed_))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 0, 0))
	return mm


func _mmi(mm: MultiMesh, nm: String) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.name = nm
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = float(cfg.get("view", 80.0))
	mi.set_meta("xmas", true)
	return mi


## Children that aren't the building's own model: the revival's Rundown boards, weeds and bags, its
## Restored dressing, furnishings and our own bulbs.
func _not_building(c: Node) -> bool:
	var nm := str(c.name)
	return nm.begins_with("Rundown") or nm == "Restored" or nm.begins_with("Lights_") or c.has_meta("furnishing") or c.has_meta("xmas")


## The combined box of a building's meshes in its own space, and where its roof starts (the eaves).
func _outline(node: Node3D) -> Dictionary:
	var inv := node.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	var eave := INF
	var stack: Array = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			if c.get_meta("xmas", false) == true or _not_building(c):
				continue
			stack.append(c)
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and not str(n.name).to_lower().contains("sign"):
			var mi := n as MeshInstance3D
			var b: AABB = (inv * mi.global_transform) * mi.mesh.get_aabb()
			box = b if first else box.merge(b)
			first = false
			if str(mi.name).to_lower().contains("roof") or str(mi.get_parent().name).to_lower().contains("roof"):
				eave = minf(eave, b.position.y)
	if first:
		box = AABB(Vector3(-3, 0, -3), Vector3(6, 3, 6))
	if eave == INF or eave < box.position.y + box.size.y * 0.3 or eave > box.end.y:
		eave = box.position.y + box.size.y * 0.62
	return {"box": box, "eave": eave}


## Bulbs along the front and both sides of a building at its eaves, sagging between hooks.
func building_points(node: Node3D) -> Array:
	var o := _outline(node)
	var box: AABB = o["box"]
	var y: float = float(o["eave"]) - 0.12
	var x0 := box.position.x - 0.1
	var x1 := box.end.x + 0.1
	var z0 := box.position.z - 0.1
	var z1 := box.end.z + 0.1
	var runs := [[Vector3(x0, y, z1), Vector3(x1, y, z1)], [Vector3(x1, y, z1), Vector3(x1, y, z0)], [Vector3(x0, y, z1), Vector3(x0, y, z0)]]
	var pts: Array = []
	var hook := float(cfg.get("hook", 2.4))
	var sag := float(cfg.get("sag", 0.22))
	var sp := float(cfg.get("spacing", 0.45))
	for r in runs:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var len_ := a.distance_to(b)
		var spans := maxi(1, int(round(len_ / hook)))
		for sI in spans:
			var sa := a.lerp(b, float(sI) / spans)
			var sb := a.lerp(b, float(sI + 1) / spans)
			var n := maxi(2, int(round(sa.distance_to(sb) / sp)))
			for i in n:
				var t := float(i) / n
				var p := sa.lerp(sb, t)
				p.y -= sag * sin(PI * t)
				pts.append(p)
	return pts


## Bulbs in a spiral round a tree's crown, in the tree's own space.
func tree_points(el) -> Array:
	var bx: AABB = el.bounds
	var n := int(cfg.get("tree_bulbs", 70))
	var turns := float(cfg.get("tree_turns", 5.0))
	var cx := bx.position.x + bx.size.x * 0.5
	var cz := bx.position.z + bx.size.z * 0.5
	var rad := maxf(bx.size.x, bx.size.z) * 0.38
	var y0 := bx.position.y + bx.size.y * 0.22
	var hh := bx.size.y * 0.7
	var pts: Array = []
	for i in n:
		var t := float(i) / (n - 1)
		var r := rad * (1.0 - 0.8 * t) + 0.05
		var a := t * turns * TAU
		pts.append(Vector3(cx + cos(a) * r, y0 + hh * t, cz + sin(a) * r))
	return pts


func _find_tree(key: String):
	if tree_els.has(key) and is_instance_valid_el(tree_els[key]):
		return tree_els[key]
	var now := Time.get_ticks_msec() / 1000.0
	if now - _tree_scan > 2.0 and main.god != null:
		_tree_scan = now
		tree_els.clear()
		for el in main.god.els:
			if el.scenery and Forage.is_tree(str(el.kind)):
				tree_els[Forage.key_of(el)] = el
	return tree_els.get(key, null)


func is_instance_valid_el(el) -> bool:
	return el != null


## Brings the nodes in line with the state: builds what's missing, drops what's gone, hides what's
## felled or packed away.
func _sync() -> void:
	var s := st()
	var show: bool = on and _winter and not (main.god != null and main.god.active)
	root.visible = show
	# buildings
	var live := {}
	for b in businesses():
		live[str(b["key"])] = b
	for key in (s["b"] as Dictionary).keys():
		if not live.has(key):
			continue
		var node: Node3D = (live[key] as Dictionary)["node"]
		var mi: MultiMeshInstance3D = bnodes.get(key, null)
		if mi == null or not is_instance_valid(mi) or mi.get_parent() != node:
			if mi != null and is_instance_valid(mi):
				mi.queue_free()
			mi = _mmi(_mm(building_points(node), hash(key)), "Lights_" + str(key))
			node.add_child(mi)
			bnodes[key] = mi
		mi.visible = show
	for key in bnodes.keys():
		if not (s["b"] as Dictionary).has(key) or not live.has(key):
			if is_instance_valid(bnodes[key]):
				(bnodes[key] as Node).queue_free()
			bnodes.erase(key)
	# trees: a cleared tree drops its lights for good, a felled one hides them
	var cleared: Dictionary = Game.flag("cleared", {})
	for key in (s["t"] as Dictionary).keys():
		if cleared.has(key):
			(s["t"] as Dictionary).erase(key)
			continue
		var el = _find_tree(key)
		if el == null:
			continue
		var mi: MultiMeshInstance3D = tnodes.get(key, null)
		if mi == null or not is_instance_valid(mi):
			mi = _mmi(_mm(tree_points(el), hash(key)), "Lights_tree")
			root.add_child(mi)
			tnodes[key] = mi
		mi.global_transform = el.xf
		# a tree faded out of the camera's way (see_through.gd) takes its lights with it, or they float
		mi.visible = show and not el.cut and not el.deleted and (main.see_through == null or main.see_through.fade_of(el) < 0.5)
	for key in tnodes.keys():
		if not (s["t"] as Dictionary).has(key):
			if is_instance_valid(tnodes[key]):
				(tnodes[key] as Node).queue_free()
			tnodes.erase(key)


func _process(delta: float) -> void:
	if not on or main == null:
		return
	_t += delta
	if _t < 0.4:
		return
	_t = 0.0
	_refresh_ok()
	var night := 1.0 - Game.daylight()
	mat.set_shader_parameter("glow", lerpf(float(cfg.get("glow_day", 1.2)), float(cfg.get("glow_night", 3.6)), night))
	_sync()
