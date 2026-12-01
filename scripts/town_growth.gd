extends Node
## The town expansion (Alex, 2026-12-01: "we want townspeople to allude that they want to expand the
## town to attract more tourists ... building new roads and placing new buildings along the road.
## Players can buy more coffee shops, bakeries etc. We should also add a restaurant, clothing stores,
## and ice cream parlor as purchaseable companies in the build tab. To do this the player must first
## buy a plot of land from gary and then build roads. At the end of a road they can place companies
## ... Roads must be connected to the main town somehow. After a new area is built, populate it with
## new NPCs ... The companies come with workers built in ... Players can customize their purchased
## companies with build mode"). data/companies.json has every name, line and number: all DRAFTS.
##
## Roads: a road "reaches town" when painted road surface (god_mode.gd's road map, her own Ground
## paint included; anything but grass) runs unbroken, cell to cell (1 m cells, corners touching
## count), to a road inside Maple Grove (Town.TOWN). The road out to Bretton Oaks is on the same map
## and joins the town's, so it counts. scan() floods it from the town's roads over a rectangle round
## the town and the large plots, only when the map has changed; each cell keeps the cell it was
## reached from, so a route back to town is a walk up those (route_to_town()). The surface alone is
## followed, not the walking grid (Alex's layout has a Bretton Oaks house standing on Eastfield
## Acres where the road meets it); that people can get there is asked apart: walk_ok(), a path on
## the walking grid from the company's door to the town square.
##
## Companies: catalogue entries co_<kind> in Build & Buy's Town tab (Catalog.TOWN, so build_plus.gd
## lists them with the other town pieces: Act 2 and a large plot). One goes down only on her large
## plot (build_plus.gd town_ok()) with a road that reaches town within "reach" of its door
## (refusal()); held, a line under the banner says what's wrong and the roads round it are drawn
## (green reaches town, orange doesn't). Placed, it is an ordinary Furniture in her save, with its
## number in the "co" meta (main.gd furniture_entry()), and sync() opens it: Interiors.furnish() makes
## it a walk-in shop like the town's (door, roof lifting, walls cut toward the camera), its walls go
## on the walking grid turned as it stands (grid_rects(), from main._rebuild_grid()), it's furnished
## once with real furniture of hers, lettered with its name, and its keeper stands behind the counter:
## the town's own keeper recoloured (shaders/recolour.gdshader) under another name. Picked up in
## build mode it carries its furniture with it. What each is, is Game.flags["companies"].
##
## A company pays nothing by itself (every coin comes from a sweater): it brings newcomers to town
## (visitors.gd part below), who buy sweaters only once "tourists_buy" is true in the data.

const Catalog = preload("res://scripts/catalog.gd")
const Data = preload("res://scripts/data.gd")
const Town = preload("res://scripts/town.gd")
const Interiors = preload("res://scripts/interiors.gd")
const BuildingSkin = preload("res://scripts/building_skin.gd")
const HouseBuilder = preload("res://scripts/house_builder.gd")
const RECOLOUR := preload("res://shaders/recolour.gdshader")

## Off in the autotest but for --only=town: no talk of growing the town, no objectives, no newcomers.
## Companies themselves always open (a save's company must stand).
static var on := true

var main: Node
var cfg: Dictionary = {}
var kinds: Dictionary = {} # kind id -> its entry in data/companies.json
var opened: Dictionary = {} # Furniture -> {"co", "sid", "rects", "keeper", "xf", "kind"}
var last_why := ""
var _grass_dirty := false # a company opened, moved or went: no grass through its floor (main._rebuild_grass)
var _tick := 0.0
var _note: Label
var _note_box: PanelContainer
var _overlay: MultiMeshInstance3D
var _overlay_stamp := -1


# --- data --------------------------------------------------------------------------------------

func setup(m: Node) -> void:
	main = m
	cfg = Data.load_json("companies")
	for k in cfg.get("kinds", []):
		kinds[str(k["id"])] = k


static func prices() -> Dictionary:
	return Data.economy().get("companies", {})


## Makes the companies' catalogue entries (after build_plus.gd's register(), before the HUD builds
## its cards). A kind that "replaces" its model's set-dressing shell takes its place in the Town tab.
func register() -> void:
	for id in kinds:
		var k: Dictionary = kinds[id]
		var path := Town.MODEL_DIR + "building_%s.glb" % str(k["model"])
		if not ResourceLoader.exists(path):
			continue
		var cid := "co_" + str(id)
		var sz: Vector2 = Data.vec2(k["size"])
		var skin := {}
		for part in ["walls", "roof", "trim"]:
			if k.has(part):
				skin[part] = Color.html(str(k[part]))
		Catalog.ITEMS[cid] = {"id": cid, "name": str(k["name"]), "price": int(prices().get(id, 6000)), "size": sz, "height": 4.5,
			"where": "out", "shop": "yard", "cat": Catalog.TOWN_CAT, "model": path, "town": true, "shell": true, "company": str(id), "skin": skin,
			"world": true} # "world": not one of god mode's own Place options (god_mode.gd place_options())
		if not Catalog.TOWN.has(cid):
			Catalog.TOWN.append(cid)
		if k.get("replaces", false) == true:
			var shell := "w_building_" + str(k["model"])
			Catalog.TOWN.erase(shell)
			if main.buildplus != null and Catalog.ITEMS.has(shell):
				main.buildplus.hidden[shell] = cid


func st() -> Dictionary:
	var d: Variant = Game.flag("companies", null)
	if not d is Dictionary:
		d = {"next": 1, "list": {}}
		Game.set_flag("companies", d)
	if not (d as Dictionary).has("list"):
		d["list"] = {}
	return d


func is_company(f) -> bool:
	return f != null and is_instance_valid(f) and Catalog.ITEMS.get(str(f.item_id), {}).has("company")


func kind_of(f) -> Dictionary:
	return kinds.get(str(Catalog.ITEMS.get(str(f.item_id), {}).get("company", "")), {})


## Her companies standing now (the one in her hands in build mode too).
func companies() -> Array:
	var out: Array = []
	for f in main.furniture:
		if is_company(f):
			out.append(f)
	if main.ghost != null and main.ghost_from != null and is_company(main.ghost):
		out.append(main.ghost)
	return out


func count() -> int:
	return companies().size()


# --- roads -------------------------------------------------------------------------------------

var _rect := Rect2()
var _w := 0
var _h := 0
var _cell := 1.0
var _state := PackedByteArray() # per cell: 0 no road, 1 road, 2 road that reaches town
var _from := PackedInt32Array() # the cell each connected cell was reached from (-1 for a town road)
var _sig := ""
var _paint_ref: Variant = null # her ground paint as it was at the last scan (build_plus.gd makes a new one each stroke)
var scans := 0
var scan_us := 0


func _road_cfg(key: String, default: float) -> float:
	return float((cfg.get("road", {}) as Dictionary).get(key, default))


## The ground roads are followed over: Maple Grove and every large plot, with room round them.
func scan_rect() -> Rect2:
	var r: Rect2 = Town.TOWN
	for p in HouseBuilder.plots():
		if (p as Dictionary).get("large", false) == true:
			r = r.merge(HouseBuilder.plot_rect(p))
	return r.grow(_road_cfg("margin", 16.0))


func _is_road(x: float, z: float) -> bool:
	var god = main.god
	if god != null and god.roads_on:
		return god.road_at(x, z) != ""
	var q := Vector2(x, z)
	if Town.PLAZA.has_point(q):
		return true
	for r in Town.PATHS:
		if (r as Rect2).has_point(q):
			return true
	return false


## Says the road map may have changed (the next roads() looks again).
func dirty() -> void:
	_sig = ""


## Brings the road cells up to date if the road map or the walking grid changed since the last scan.
## Cheap to ask: her paint is told apart by its record in the save, which build_plus.gd makes anew
## with every stroke, undo and load.
func roads() -> void:
	var god = main.god
	var paint: Variant = Game.flag("ground_paint", null)
	var sig := str(god != null and god.roads_on)
	if god != null and god.get("active") == true:
		sig = "" # the world editor is open: the map changes under it
	if sig != "" and sig == _sig and is_same(paint, _paint_ref):
		return
	_sig = sig
	_paint_ref = paint
	scan()


func _idx(x: int, y: int) -> int:
	return y * _w + x


func cell_pos(i: int) -> Vector3:
	return Vector3(_rect.position.x + (i % _w + 0.5) * _cell, 0, _rect.position.y + (i / _w + 0.5) * _cell)


func cell_at(p: Vector3) -> int:
	var x := int(floorf((p.x - _rect.position.x) / _cell))
	var y := int(floorf((p.z - _rect.position.y) / _cell))
	return _idx(x, y) if x >= 0 and y >= 0 and x < _w and y < _h else -1


## Follows the roads out from Maple Grove's own.
func scan() -> void:
	var t0 := Time.get_ticks_usec()
	_cell = _road_cfg("cell", 1.0)
	_rect = scan_rect()
	_w = ceili(_rect.size.x / _cell)
	_h = ceili(_rect.size.y / _cell)
	_state.resize(_w * _h)
	_state.fill(0)
	_from.resize(_w * _h)
	_from.fill(-1)
	var queue: PackedInt32Array = []
	for y in _h:
		var z := _rect.position.y + (y + 0.5) * _cell
		for x in _w:
			var wx := _rect.position.x + (x + 0.5) * _cell
			if not _is_road(wx, z):
				continue
			var i := _idx(x, y)
			if Town.TOWN.has_point(Vector2(wx, z)):
				_state[i] = 2
				queue.append(i)
			else:
				_state[i] = 1
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var x := i % _w
		var y := i / _w
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var nx: int = x + d.x
			var ny: int = y + d.y
			if nx < 0 or ny < 0 or nx >= _w or ny >= _h:
				continue
			var j := _idx(nx, ny)
			if _state[j] == 1:
				_state[j] = 2
				_from[j] = i
				queue.append(j)
	scans += 1
	scan_us = Time.get_ticks_usec() - t0
	_overlay_stamp = -1


## 0 no road, 1 a road that doesn't reach town, 2 one that does, at a spot.
func road_state(p: Vector3) -> int:
	roads()
	var i := cell_at(p)
	return int(_state[i]) if i >= 0 else 0


## The best road cell within `reach` of `p`: {"state", "i", "pos", "dist"}; state 0 when there's none.
## A road that reaches town wins over a nearer one that doesn't.
func nearest_road(p: Vector3, reach: float) -> Dictionary:
	roads()
	var best := {"state": 0, "i": -1, "pos": p, "dist": INF}
	var n := ceili(reach / _cell)
	var cx := int(floorf((p.x - _rect.position.x) / _cell))
	var cy := int(floorf((p.z - _rect.position.y) / _cell))
	for y in range(maxi(cy - n, 0), mini(cy + n + 1, _h)):
		for x in range(maxi(cx - n, 0), mini(cx + n + 1, _w)):
			var i := _idx(x, y)
			var s := int(_state[i])
			if s == 0:
				continue
			var q := cell_pos(i)
			var d := Vector2(q.x - p.x, q.z - p.z).length()
			if d > reach:
				continue
			if s > int(best["state"]) or (s == int(best["state"]) and d < float(best["dist"])):
				best = {"state": s, "i": i, "pos": q, "dist": d}
	return best


## The way along the road from a connected cell back to Maple Grove: points every few cells, the
## town's end last. [] if the cell doesn't reach town.
func route_to_town(i: int) -> Array:
	var out: Array = []
	if i < 0 or i >= _state.size() or _state[i] != 2:
		return out
	var n := 0
	while i >= 0 and n < 4000:
		if n % 3 == 0 or _from[i] < 0:
			out.append(cell_pos(i))
		i = _from[i]
		n += 1
	return out


## The road cell that reaches town nearest to rect `r` ({} if no road reaches town at all), and
## whether it is on or beside it.
func road_toward(r: Rect2) -> Dictionary:
	roads()
	var best := {}
	var best_d := INF
	for i in _state.size():
		if _state[i] != 2:
			continue
		var q := cell_pos(i)
		var v := Vector2(q.x, q.z)
		var d: float = 0.0 if r.has_point(v) else (v.clamp(r.position, r.end) - v).length()
		if d < best_d:
			best_d = d
			best = {"i": i, "pos": q, "dist": d}
	return best


# --- placing a company -------------------------------------------------------------------------

## Just outside the middle of its front, where the door is.
func door_point(f, at: Variant = null) -> Vector3:
	var sz: Vector2 = f.info()["size"]
	var p: Vector3 = f.position if at == null else at
	return p + f.front() * (sz.y * 0.5 + 0.8)


## Why company `f` can't open where it stands ("" if it can): too many, no road at its door, or a
## road that doesn't reach town.
func road_why(f, at: Variant = null) -> String:
	var others := companies().filter(func(o): return o != f)
	var most := int(cfg.get("max", 8))
	if others.size() >= most:
		return "You have %d companies: that's the most for now." % most
	var near := nearest_road(door_point(f, at), _road_cfg("reach", 3.0))
	match int(near["state"]):
		0:
			return "No road at its door: paint one up to its front with Ground (the Paint row)."
		1:
			return "The road at its door doesn't reach Maple Grove yet: join it to the town's road or the Bretton Oaks road."
	if not walk_ok(door_point(f, at)):
		return "Nobody could walk to its door from Maple Grove: something stands in the way."
	return ""


var _walk_cache := {}
var _walk_stamp := -1


## Whether someone could walk from the town square to `p` (a company's door) on the walking grid.
func walk_ok(p: Vector3) -> bool:
	if _walk_stamp != int(main.grid_stamp):
		_walk_stamp = int(main.grid_stamp)
		_walk_cache.clear()
	var c: Vector2i = main._cell(p)
	if _walk_cache.has(c):
		return _walk_cache[c]
	var ok := false
	if main._walkable(c):
		var path: Array = main._find_path_ground(Vector3(Town.TOWN_ARRIVE), p)
		ok = not path.is_empty() and Vector2(path[-1].x - p.x, path[-1].z - p.z).length() < 1.0
	_walk_cache[c] = ok
	return ok


## What a click says when the company in her hands can't go down for want of a road ("" otherwise:
## not a company, or refused for the plot's own reasons, which build_plus.gd's town_why() gives).
func refusal(f) -> String:
	if not is_company(f) or main.buildplus == null:
		return ""
	if not main.buildplus.town_ok(f.footprint_at(f.position), false):
		return ""
	return road_why(f)


## main._placement_valid(): a company that passed the town pieces' own rule.
func placement_ok(f, pos: Vector3) -> bool:
	last_why = road_why(f, pos)
	return last_why == ""


## Whether piece `o` is inside company `f`'s room (so it goes with it when it's moved).
func carries(f, o) -> bool:
	if not opened.has(f) or o == f or is_company(o):
		return false
	return room_world(f).has_point(Vector2(o.position.x, o.position.z))


## The room inside company `f`'s walls, on the ground.
func room_world(f) -> Rect2:
	var s = Interiors.shops.get(str(opened[f]["sid"])) if opened.has(f) else null
	if s == null:
		return Rect2()
	return _to_world(f.global_transform, (s.room as Rect2).grow(-Interiors.T))


## The company whose room holds all of rect `r` (null if none): its floor is indoors for furniture.
func room_holding(r: Rect2):
	for f in opened:
		if is_instance_valid(f) and not f.is_ghost and room_world(f).grow(0.02).encloses(r):
			return f
	return null


## main._placement_valid(): whether company `o` stands in the way of footprint `r` (anything but a
## piece wholly inside its room does).
func clash(o, r: Rect2) -> bool:
	if not (o.footprint() as Rect2).intersects(r):
		return false
	return not (opened.has(o) and room_world(o).grow(0.02).encloses(r))


static func _to_world(xf: Transform3D, r: Rect2) -> Rect2:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for c in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
		var p: Vector3 = xf * Vector3(c.x, 0, c.y)
		lo = lo.min(Vector2(p.x, p.z))
		hi = hi.max(Vector2(p.x, p.z))
	return Rect2(lo, hi - lo)


# --- open companies ----------------------------------------------------------------------------

## What stands in the way inside and round her companies, for the walking grid (main._rebuild_grid).
func grid_rects() -> Array:
	sync()
	var out: Array = []
	for f in opened:
		if not is_instance_valid(f) or f.is_ghost:
			continue
		for r in opened[f]["rects"]:
			out.append(_to_world(f.global_transform, r))
	return out


## Opens every company of hers that isn't yet, and shuts the ones that are gone (sold, a load, a new
## game). Cheap when nothing changed.
func sync() -> void:
	if main == null or main.get("furniture") == null:
		return
	var live := {}
	for f in companies():
		live[f] = true
		if not opened.has(f):
			_open(f)
	for f in opened.keys():
		if not live.has(f):
			_shut(f)


func _open(f) -> void:
	var k := kind_of(f)
	if k.is_empty():
		return
	var d := st()
	var co := int(f.get_meta("co", 0))
	var fresh := co <= 0
	if fresh:
		co = int(d["next"])
		d["next"] = co + 1
		f.set_meta("co", co)
	d["next"] = maxi(int(d["next"]), co + 1)
	var list: Dictionary = d["list"]
	if not list.has(str(co)):
		var n := 0
		for r in list.values():
			if str((r as Dictionary).get("kind", "")) == str(k["id"]):
				n += 1
		var names: Array = k.get("names", [str(k["name"])])
		var kn: Array = (k.get("keeper", {}) as Dictionary).get("names", ["Sam"])
		list[str(co)] = {"kind": str(k["id"]), "name": str(names[n % names.size()]), "keeper": str(kn[n % kn.size()]), "day": Game.day}
	var rec: Dictionary = list[str(co)]
	var sid := "co_%d" % co
	var model := str(k["model"])
	var info: Dictionary = (Data.load_json("interiors").get(model, {}) as Dictionary).duplicate(true)
	var pieces: Array = k.get("furniture", info.get("furniture", []))
	info["furniture"] = []
	info.erase("visits")
	info.erase("loft") # the café's upstairs isn't open in a company of hers yet
	var kd: Dictionary = k.get("keeper", {})
	var keep: Dictionary = (info.get("keeper", {}) as Dictionary).duplicate()
	for key in ["spot", "talk", "face", "roam"]:
		if kd.has(key):
			keep[key] = kd[key]
	if not keep.has("spot"):
		keep = {"spot": [0.0, -1.0], "talk": [0.0, 0.4], "face": 0}
	info["keeper"] = keep
	var sz: Vector2 = f.info()["size"]
	var rects: Array = Interiors.furnish(f, sid, sz, info)
	if f.has_meta("walk_in"):
		f.remove_meta("walk_in") # the world editor's own walk-in buildings are the layout's; this one is hers
	if rects.is_empty():
		return
	var s = Interiors.shops[sid]
	_sign(s, k, rec, sz)
	opened[f] = {"co": co, "sid": sid, "rects": rects, "keeper": null, "xf": f.global_transform, "kind": str(k["id"])}
	if rec.get("furnished", false) != true and not f.is_ghost:
		rec["furnished"] = true
		_furnish(f, pieces)
	_keeper(f)
	dirty()
	_grass_dirty = true


func _shut(f) -> void:
	var o: Dictionary = opened[f]
	opened.erase(f)
	_grass_dirty = true
	Interiors.shops.erase(str(o["sid"]))
	if o["keeper"] != null and is_instance_valid(o["keeper"]):
		(o["keeper"] as Node).queue_free()


## Its name on the front wall (the café's model has its own plaque: the name goes over the door).
func _sign(s, k: Dictionary, rec: Dictionary, sz: Vector2) -> void:
	var front: Node3D = s.parts["wall_front"]
	var old := front.get_node_or_null("CompanySign")
	if old:
		old.free()
	var l := Label3D.new()
	l.name = "CompanySign"
	l.text = str(rec["name"]).to_upper()
	l.font_size = 60
	l.pixel_size = 0.005 if l.text.length() <= 16 else 0.004
	l.outline_size = 10
	l.outline_modulate = Color(0.98, 0.95, 0.86)
	l.modulate = Color(0.3, 0.18, 0.1)
	var rm: Rect2 = s.room
	# on the model's sign board; the café's front is behind its terrace, so there it goes over the door
	var z: float = rm.end.y + 0.1 if str(k["model"]) in Town.OWN_SIGN else sz.y * 0.5 + 0.095
	var at: Vector3 = (s.node as Node3D).global_transform * Vector3(float(s.info.get("door_x", rm.get_center().x)), Town.BUILDING_SIGN_Y, z)
	l.position = front.global_transform.affine_inverse() * at
	front.add_child(l)


## Its starting furniture: real pieces of hers, each where the data puts it in the building's space.
func _furnish(f, pieces: Array) -> void:
	for e in pieces:
		var id := str((e as Dictionary).get("id", ""))
		if not Catalog.ITEMS.has(id) or float(e.get("y", 0.0)) > 0.0:
			continue # the small things stood on tables are left out
		var at: Vector2 = Data.vec2(e["at"])
		var p: Vector3 = f.global_transform * Vector3(at.x, 0, at.y)
		var piece = main._spawn_furniture(id, Vector3(p.x, 0, p.z), posmod(int(roundf(float(e.get("turn", 0.0)) / 90.0)) + int(f.rot), 4))
		piece.set_meta("w", true) # came with the company: worth nothing sold apart from it


# --- keepers -----------------------------------------------------------------------------------

## A company's worker: a villager body with a menu of its own (main._actions_for asks ke_actions).
class Hand extends "res://scripts/villager.gd":
	var growth # town_growth.gd
	var co := 0
	var talks := 0

	func ke_actions() -> Array:
		return growth.hand_actions(self)

	func ke_action(id: String) -> void:
		growth.hand_action(self, id)


func _keeper(f) -> void:
	var o: Dictionary = opened[f]
	var k := kind_of(f)
	var kd: Dictionary = k.get("keeper", {})
	var rec: Dictionary = st()["list"][str(o["co"])]
	var h := Hand.new()
	h.growth = self
	h.co = int(o["co"])
	h.job = str(kd.get("title", ""))
	h.setup("co_%d_keeper" % int(o["co"]), str(rec.get("keeper", "Sam")), str(rec["name"]), "", Vector3(f.position), {"model": str(kd.get("model", "rosa"))})
	main.add_child(h)
	if h.tag:
		h.tag.text = h.display_name()
	recolour(h, kd)
	o["keeper"] = h
	_post(f)


## Puts a company's keeper behind its counter, wherever it stands now.
func _post(f) -> void:
	var o: Dictionary = opened[f]
	var h = o["keeper"]
	if h == null or not is_instance_valid(h):
		return
	var k: Dictionary = Interiors.keeper(str(o["sid"]))
	if k.is_empty():
		return
	h.talk_spot = k["talk"]
	h.rest_yaw = k["yaw"]
	h.settle_at(k["pos"])
	h.position = k["pos"]
	h.roam = Vector2.ZERO
	h.rotation.y = float(k["yaw"])
	h.visible = not f.is_ghost


## Draws a character in other clothes: the hue of its clothing turned, its skin, hair and eyes as the
## model has them (Alex, 2026-12-01: "do not change character skin color only clothing";
## shaders/recolour.gdshader). The body mesh is swapped for a copy that marks, in its vertex colours,
## what follows the head, neck and hand bones (never recoloured), and the model's own skin colour is
## read from its hands. Per-instance: the town's own keeper, who shares the model, is untouched.
static var _marked := {} # source mesh -> {"mesh": the copy with vertex colours, "skin": Color}

static func recolour(v: Node3D, d: Dictionary) -> int:
	var n := 0
	for mi in v.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or m.skin == null:
			continue
		var wanted: Array = []
		for i in m.mesh.get_surface_count():
			var mat := m.get_active_material(i) as BaseMaterial3D
			if mat == null or mat.albedo_texture == null:
				continue
			var path := mat.albedo_texture.resource_path
			if path.contains("eyes_iris") or path.contains("eyes_skin") or path.contains("swatch"):
				continue
			wanted.append([i, mat])
		if wanted.is_empty():
			continue
		var mk: Dictionary = _mark(m)
		if mk.is_empty():
			continue
		m.mesh = mk["mesh"]
		var sk: Color = mk["skin"]
		for w in wanted:
			var mat: BaseMaterial3D = w[1]
			var sm := ShaderMaterial.new()
			sm.shader = RECOLOUR
			sm.set_shader_parameter("albedo_tex", mat.albedo_texture)
			if mat.normal_enabled and mat.normal_texture != null:
				sm.set_shader_parameter("normal_tex", mat.normal_texture)
				sm.set_shader_parameter("normal_on", 1.0)
				sm.set_shader_parameter("normal_depth", mat.normal_scale)
			sm.set_shader_parameter("roughness_v", mat.roughness)
			sm.set_shader_parameter("hue_shift", float(d.get("hue", 0.0)) / 360.0)
			sm.set_shader_parameter("skin_ref", Vector3(sk.r, sk.g, sk.b))
			sm.set_shader_parameter("skin_reach", float(d.get("skin_reach", 0.16)))
			m.set_surface_override_material(int(w[0]), sm)
			n += 1
	return n


## A copy of a skinned mesh whose vertex colours say what may be recoloured (1) and what follows the
## head, neck or hands (0), with the skin colour its hands have in the colour map.
static func _mark(m: MeshInstance3D) -> Dictionary:
	if _marked.has(m.mesh):
		return _marked[m.mesh]
	var src := m.mesh as ArrayMesh
	var out := {}
	if src == null:
		return out
	var skel := m.get_node_or_null(m.skeleton) as Skeleton3D
	var keep := {} # bind index -> true for the head, neck, eyes and hands
	var hands := {}
	for j in m.skin.get_bind_count():
		var bn := str(m.skin.get_bind_name(j))
		if bn == "" and skel != null and m.skin.get_bind_bone(j) >= 0:
			bn = skel.get_bone_name(m.skin.get_bind_bone(j))
		if bn.contains("Head") or bn.contains("Neck") or bn.contains("Eye") or bn.contains("Hand"):
			keep[j] = true
		if bn.contains("Hand"):
			hands[j] = true
	var copy := ArrayMesh.new()
	var sum := Vector3.ZERO
	var cnt := 0
	for bs in src.get_blend_shape_count():
		copy.add_blend_shape(src.get_blend_shape_name(bs))
	copy.blend_shape_mode = src.blend_shape_mode
	for i in src.get_surface_count():
		var arr: Array = src.surface_get_arrays(i)
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES] if arr[Mesh.ARRAY_BONES] != null else PackedInt32Array()
		var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS] if arr[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var per := bones.size() / maxi(1, verts.size())
		var cols := PackedColorArray()
		cols.resize(verts.size())
		var img: Image = null
		var mat := src.surface_get_material(i) as BaseMaterial3D
		if mat != null and mat.albedo_texture != null and not hands.is_empty() and uvs.size() == verts.size():
			img = mat.albedo_texture.get_image()
			if img != null and img.is_compressed():
				img.decompress()
		for vi in verts.size():
			var kept := 0.0
			var hand := 0.0
			for k in per:
				var b := bones[vi * per + k]
				var w := weights[vi * per + k]
				if keep.has(b):
					kept += w
				if hands.has(b):
					hand += w
			var c := clampf(1.0 - kept * 1.5, 0.0, 1.0)
			cols[vi] = Color(c, c, c, 1.0)
			if img != null and hand > 0.9:
				var px := img.get_pixel(clampi(int(fposmod(uvs[vi].x, 1.0) * img.get_width()), 0, img.get_width() - 1), clampi(int(fposmod(uvs[vi].y, 1.0) * img.get_height()), 0, img.get_height() - 1))
				sum += Vector3(px.r, px.g, px.b)
				cnt += 1
		arr[Mesh.ARRAY_COLOR] = cols
		var fmt := src.surface_get_format(i)
		var flags := fmt & (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS | Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
		copy.add_surface_from_arrays(src.surface_get_primitive_type(i), arr, src.surface_get_blend_shape_arrays(i), {}, flags)
		copy.surface_set_material(i, src.surface_get_material(i))
		copy.surface_set_name(i, src.surface_get_name(i))
	var skin := Color(0.85, 0.62, 0.5)
	if cnt > 0:
		skin = Color(sum.x / cnt, sum.y / cnt, sum.z / cnt)
	out = {"mesh": copy, "skin": skin}
	_marked[m.mesh] = out
	_marked[copy] = out
	return out


func record_of(co: int) -> Dictionary:
	return (st()["list"] as Dictionary).get(str(co), {})


func hand_actions(_h) -> Array:
	return [{"id": "talk", "label": "Talk", "enabled": true}]


func hand_action(h, id: String) -> void:
	h.face_point(main.player.position, 6.0)
	if id != "talk":
		return
	var k: Dictionary = kinds.get(str(record_of(h.co).get("kind", "")), {})
	var lines: Array = (k.get("keeper", {}) as Dictionary).get("lines", ["..."])
	h.talks += 1
	var text := str(lines[(Game.day + h.talks) % maxi(1, lines.size())])
	if h.talks == 1 and Game.flag("co_met_%d" % h.co) != true:
		Game.set_flag("co_met_%d" % h.co)
		text = "Welcome to %s. I'm %s. Thank you for the job, boss.  %s" % [str(record_of(h.co).get("name", "the shop")), h.title, text]
	main.hud.show_dialogue(h.display_name(), -1, text, h.vid)


# --- every frame -------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if main == null or main.get("furniture") == null:
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.5
		sync()
		if _grass_dirty and not (main.ghost != null and is_company(main.ghost)):
			_grass_dirty = false
			main._rebuild_grass() # Interiors.floors() has her companies' floors where they stand now
		if on and Game.flag("act1_done") == true and Game.unlocked("town") and Game.flag("town_growth_talk") != true:
			Game.set_flag("town_growth_talk") # from Act 2 the town talks of growing (data/scenes/growth.scene)
	var building: bool = main.mode == main.Mode.BUILD
	var movers: Array = []
	for f in opened:
		if not is_instance_valid(f):
			continue
		var o: Dictionary = opened[f]
		var s = Interiors.shops.get(str(o["sid"]))
		# its own click box only takes clicks in build mode from outside (to move or sell it): in play a
		# click goes to the floor, the keeper and the furniture inside
		if f.body != null and not f.is_ghost:
			f.body.collision_layer = 2 if building and s != null and not s.inside else 0
		var h = o["keeper"]
		if not (f.global_transform as Transform3D).is_equal_approx(o["xf"]):
			_moved(f, o)
		if h != null and is_instance_valid(h):
			h.visible = not f.is_ghost
			if h.visible:
				movers.append(h.position)
	Interiors.extra_movers = movers + _visitor_movers()
	_held_hint()


## A company moved (in her hands in build mode, or set down): its furniture and its keeper go too.
func _moved(f, o: Dictionary) -> void:
	var was: Transform3D = o["xf"]
	var now: Transform3D = f.global_transform
	var s = Interiors.shops.get(str(o["sid"]))
	if s != null:
		var old_room := _to_world(was, (s.room as Rect2).grow(-Interiors.T))
		var turn := int(roundf(angle_difference(was.basis.get_euler().y, now.basis.get_euler().y) / (PI * 0.5)))
		var d := now * was.affine_inverse()
		for p in main.furniture:
			if p == f or is_company(p) or not old_room.has_point(Vector2(p.position.x, p.position.z)):
				continue
			var q: Vector3 = d * p.position
			p.position = Vector3(q.x, 0, q.z)
			if turn != 0:
				p.set_rot(int(p.rot) + turn)
	o["xf"] = now
	_grass_dirty = true
	_post(f)


func _visitor_movers() -> Array:
	return []


# --- the hint while one is held ----------------------------------------------------------------

func _held_hint() -> void:
	var held = main.ghost if main.mode == main.Mode.BUILD and is_company(main.ghost) else null
	if held == null:
		if _note_box != null:
			_note_box.visible = false
		if _overlay != null:
			_overlay.visible = false
		return
	if _note_box == null:
		_note_box = PanelContainer.new()
		_note_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.12, 0.1, 0.09, 0.82)
		sb.set_corner_radius_all(8)
		sb.set_content_margin_all(8)
		_note_box.add_theme_stylebox_override("panel", sb)
		_note = Label.new()
		_note.add_theme_font_size_override("font_size", 14)
		_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_note_box.add_child(_note)
		main.hud.add_child(_note_box)
	var why := ""
	if main.buildplus != null and not main.buildplus.town_ok(held.footprint_at(held.position), false):
		why = main.buildplus.town_why(held, held.position)
		if why == "":
			why = "Not there."
	else:
		why = road_why(held)
	_note.text = why if why != "" else "Good: the road at its door reaches Maple Grove. Click to open it here.  (Green road reaches town, orange doesn't yet.)"
	_note.add_theme_color_override("font_color", Color(1.0, 0.82, 0.6) if why != "" else Color(0.75, 0.95, 0.7))
	_note_box.visible = true
	_note_box.reset_size()
	var vp: Vector2 = main.get_viewport().get_visible_rect().size
	_note_box.position = Vector2((vp.x - _note_box.size.x) * 0.5, 132.0)
	_show_overlay()


## The roads drawn over the ground while a company is held: green where they reach town.
func _show_overlay() -> void:
	roads()
	if _overlay == null:
		_overlay = MultiMeshInstance3D.new()
		_overlay.name = "RoadReach"
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var pm := PlaneMesh.new()
		pm.size = Vector2.ONE * 0.92
		mm.mesh = pm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.vertex_color_use_as_albedo = true
		mat.render_priority = 4
		pm.material = mat
		_overlay.multimesh = mm
		_overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		main.add_child(_overlay)
	_overlay.visible = true
	if _overlay_stamp == scans:
		return
	_overlay_stamp = scans
	var cells: Array = []
	for i in _state.size():
		if _state[i] != 0 and not Town.TOWN.has_point(Vector2(cell_pos(i).x, cell_pos(i).z)):
			cells.append(i)
	var mm := _overlay.multimesh
	mm.instance_count = cells.size()
	for n in cells.size():
		var p := cell_pos(cells[n])
		var y: float = main.regions.relief(p.x, p.z) if main.regions != null else 0.0
		mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * _cell), Vector3(p.x, y + 0.08, p.z)))
		mm.set_instance_color(n, Color(0.35, 0.9, 0.4, 0.5) if _state[cells[n]] == 2 else Color(1.0, 0.6, 0.15, 0.55))


# --- objectives --------------------------------------------------------------------------------

## The town expansion's steps for the Objectives list (objectives.gd): [{"id", "text", "target"}].
func objectives() -> Array:
	var out: Array = []
	if not on or Game.flag("act1_done") != true or not Game.unlocked("town") or main.builder == null:
		return out
	var b = main.builder
	if not b.owns_large():
		if Game.flag("town_growth_asked") == true:
			out.append({"id": "growth_plot", "text": "The town wants to grow: ask Gary about a large plot for a new street", "target": main._villager("gary")})
		return out
	var plot := Rect2()
	for id in b.owned():
		var p: Dictionary = b.plot_def(str(id))
		if p.get("large", false) == true:
			plot = b.plot_rect(p)
	var n := count()
	if n >= 3:
		return out
	var near := road_toward(plot.grow(-2.0)) # a road that runs into the plot, not one that only touches its edge
	var at: Variant = near.get("pos", Vector3(plot.get_center().x, 0, plot.get_center().y))
	if near.is_empty() or float(near["dist"]) > 0.6:
		out.append({"id": "growth_road", "text": "Lay a road into your plot: paint it on from the nearest town road with Ground (Build & Buy, Paint row)", "target": at})
	elif n == 0:
		out.append({"id": "growth_first", "text": "Open your first company: Build & Buy (B), Town tab, with its door on your road", "target": at})
	else:
		out.append({"id": "growth_more", "text": "Grow your new street: open three companies (%d of 3)" % n, "target": at})
	return out
