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
## Newcomers (Alex, 2026-12-01: "a general rule: for every one public building in our town one NPC
## will appear and visit, sit on benches, shop etc"): each open company brings one of the data's
## "people" to town: the townsfolk's models in other clothes under other names (Guest). In
## "visitor_hours" each turns up at one of the town's ways in, walks out along her road to a company
## (the road's own cells back to town give the way: _road_walk()), goes in for a while, then sits on
## a bench (the town's, or one she has put out by her street), strolls the square or visits another;
## at the end of the day they leave. Hidden and still beyond "visitor_cull" of her and the camera, and
## out of shot in a story scene. Nothing of them is saved: where each is follows from the hour.
##
## A company pays nothing by itself (every coin comes from a sweater). With "tourists_buy" true in
## the data the newcomers buy sweaters as the townsfolk do; it is false until Alex decides.

const Catalog = preload("res://scripts/catalog.gd")
const Data = preload("res://scripts/data.gd")
const Town = preload("res://scripts/town.gd")
const Interiors = preload("res://scripts/interiors.gd")
const BuildingSkin = preload("res://scripts/building_skin.gd")
const HouseBuilder = preload("res://scripts/house_builder.gd")
const SweaterSale = preload("res://scripts/sweater_sale.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")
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
	var hall: Dictionary = (cfg.get("hall", {}) as Dictionary).duplicate()
	if not hall.is_empty(): # the town hall: a company of a kind of its own (no room, no keeper)
		hall["hall"] = true
		hall["visitors"] = 0
		hall["replaces"] = true # the Mayor's Office shell gives way to it in the Town tab
		kinds[str(hall.get("id", "townhall"))] = hall
	EmpireGoals.extra_card = commission_card
	if not Game.day_started.is_connected(_on_day_started):
		Game.day_started.connect(_on_day_started)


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


	# partitions for dividing a room: catalogue pieces like any other (Catalog._partition)
	var pp: Dictionary = prices()
	for e in [["partition_wall", "Partition Wall", Vector2(2.0, 0.2), false], ["partition_door", "Partition Doorway", Vector2(1.2, 0.2), true]]:
		var pid := str(e[0])
		Catalog.ITEMS[pid] = {"id": pid, "name": str(e[1]), "price": int(pp.get(pid, 40)), "size": e[2], "height": 2.6,
			"where": "in", "shop": "homegoods", "cat": "Shop & Town", "world": true}
		if e[3]:
			Catalog.ITEMS[pid]["flat"] = true # walked through: it doesn't block the way (nor does a rug under it)
		if not Catalog.INDOOR.has(pid):
			Catalog.INDOOR.append(pid)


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


func is_hall(f) -> bool:
	return is_company(f) and kind_of(f).get("hall", false) == true


## Her companies that are shops (everything but the town hall).
func shops() -> Array:
	return companies().filter(func(f): return not is_hall(f))


## Her town hall, standing (null if she has none): on large plot `plot`, or her first town's (any,
## for an old save) when `plot` is "". Each large plot is a town of its own with one hall
## (towns.gd, 2026-12-08).
func hall(plot := ""):
	if plot == "":
		var first = hall(first_plot())
		if first != null:
			return first
	for f in companies():
		if is_hall(f) and (plot == "" or plot_of(f) == plot):
			return f
	return null


## Every hall standing.
func halls() -> Array:
	return companies().filter(func(f): return is_hall(f))


## The large plot a company stands on ("" if none: it shouldn't happen).
func plot_of(f, at: Variant = null) -> String:
	var p: Vector3 = f.position if at == null else at
	return plot_at(p)


func plot_at(p: Vector3) -> String:
	for d in HouseBuilder.plots():
		if (d as Dictionary).get("large", false) == true and HouseBuilder.plot_rect(d).has_point(Vector2(p.x, p.z)):
			return str(d["id"])
	return ""


## The first town's plot: the first large plot in the data (Eastfield Acres). Its name is the old
## Game.flags["town_name"], so a save from before there were several towns reads as it did.
func first_plot() -> String:
	for d in HouseBuilder.plots():
		if (d as Dictionary).get("large", false) == true:
			return str(d["id"])
	return ""


## The large plots of hers with a town hall on them, the first town first.
func town_plots() -> Array:
	var out: Array = []
	for f in halls():
		var pl := plot_of(f)
		if pl != "" and not out.has(pl):
			out.append(pl)
	out.sort_custom(func(a, b): return (a == first_plot()) and b != first_plot())
	return out


## Her shops on a plot.
func shops_on(plot: String) -> Array:
	return shops().filter(func(f): return plot_of(f) == plot)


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
	var key := "%d|%s" % [scans, str(r)]
	if _toward_key == key:
		return _toward
	_toward_key = key
	_toward = _road_toward(r)
	return _toward


var _toward_key := ""
var _toward := {}


func _road_toward(r: Rect2) -> Dictionary:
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
	var pl := plot_of(f, at)
	var others := shops().filter(func(o): return o != f and plot_of(o) == pl)
	var most := int(cfg.get("max", 8))
	if is_hall(f):
		for h in halls():
			if h != f and plot_of(h) == pl:
				return "This town has its town hall already."
	elif others.size() >= most:
		return "This town has %d companies: that's the most one town can hold." % most
	var near := nearest_road(door_point(f, at), _road_cfg("reach", 3.0))
	match int(near["state"]):
		0:
			return "No road at its door: paint one up to its front with Ground (the Paint row)."
		1:
			return "The road at its door doesn't reach Maple Grove yet: join it to the town's road, the Bretton Oaks road or a road of your own that does."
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


## Whether a spot inside any open company's walls (its floor is indoors: no snow, no flakes).
func inside_at(p: Vector3) -> bool:
	for f in opened:
		if is_instance_valid(f) and room_world(f).grow(Interiors.T).has_point(Vector2(p.x, p.z)):
			return true
	return false


## The ground a company may stand on: all of footprint `r` on a large plot of hers, hers to edit,
## clear of her walls and of whatever blocks the walking grid. build_plus.gd's town_ok() asks the
## same of any town piece; a company in her hands is asked here because its own furniture, which it
## carries, and its own walls are still on the grid where they stood.
func site_ok(f, r: Rect2) -> bool:
	var bp = main.buildplus
	var b = main.builder
	if bp == null or b == null or not bp.town_listed:
		return false
	var on := false
	for id in b.owned():
		var p: Dictionary = b.plot_def(str(id))
		if p.get("large", false) == true and b.plot_rect(p).encloses(r):
			on = true
	if not on or b.blocks(r.grow(0.25)):
		return false
	# picked up, the grid still has its furniture where it stood: that ground is its own
	var was := Rect2()
	if f == main.ghost and main.ghost_from != null:
		var sz: Vector2 = f.info()["size"]
		if int(main.ghost_from["rot"]) % 2 == 1:
			sz = Vector2(sz.y, sz.x)
		var at: Vector3 = main.ghost_from["pos"]
		was = Rect2(at.x - sz.x * 0.5, at.z - sz.y * 0.5, sz.x, sz.y).grow(0.6)
	for q in [r.get_center(), r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
		if b.can_edit_at(Vector3(q.x, 0, q.y)) != "":
			return false
		if main.regions and main.regions.relief(q.x, q.y) > main.regions.RELIEF_BLOCK:
			return false
		if not main._walkable(main._cell(Vector3(q.x, 0, q.y))) and not was.has_point(q):
			return false
	return true


## What a click says when the company in her hands can't go down for want of a road ("" otherwise:
## not a company, or refused for the plot's own reasons, which build_plus.gd's town_why() gives).
func refusal(f) -> String:
	if not is_company(f) or main.buildplus == null:
		return ""
	if not site_ok(f, f.footprint_at(f.position)):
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
	if k.get("hall", false) == true: # the town hall: a solid building with a click box of its own, no room to walk into
		var hs: Vector2 = f.info()["size"]
		opened[f] = {"co": co, "sid": sid, "rects": [Rect2(-hs * 0.5, hs)], "keeper": null, "xf": f.global_transform, "kind": str(k["id"])}
		_hall_spot(f)
		_hall_sign(f)
		_dress(f)
		dirty()
		return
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
	_dress(f)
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
		if not Catalog.ITEMS.has(id) or float(e.get("y", 0.0)) > 0.0 or id == "candle" or id.begins_with("book_"):
			continue # the small things stood on tables, the candles and the books are left out
		var at: Vector2 = Data.vec2(e["at"])
		var p: Vector3 = f.global_transform * Vector3(at.x, 0, at.y)
		var piece = main._spawn_furniture(id, Vector3(p.x, 0, p.z), posmod(int(roundf(float(e.get("turn", 0.0)) / 90.0)) + int(f.rot), 4))
		piece.set_meta("w", true) # came with the company: worth nothing sold apart from it


# --- her own floor and colours -----------------------------------------------------------------

## Build & Buy's Floor and Paint tools clicked at ground point `g` (house_builder.gd click()): inside
## a company of hers the Floor tool lays `kind` over its whole room, and on one the Paint tool
## colours its outside walls. True if the click was a company's (handled or refused with a toast).
func tool_click(tool: String, g: Variant, kind: String) -> bool:
	if g == null:
		return false
	var q := Vector2((g as Vector3).x, (g as Vector3).z)
	for f in opened:
		if not is_instance_valid(f) or f.is_ghost:
			continue
		var rec: Dictionary = record_of(int(opened[f]["co"]))
		if tool == "floor" and room_world(f).has_point(q):
			var room := room_world(f)
			var cells := maxi(1, ceili(room.get_area() / 4.0))
			# wood when she has enough for the room, else coins, as in her own house (house_builder.gd _pay())
			var fc: Array = [0, 0] if kind == "planks" else HouseBuilder.floor_cost(kind)
			var parts := {"floor": [int(fc[0]) * cells, int(fc[1]) * cells]}
			if str(rec.get("floor", "planks")) == kind:
				main.hud.show_toast("That floor's already down here.")
			else:
				var paid: Dictionary = main.builder._pay(parts, 0)
				if paid.is_empty():
					main.hud.show_toast("That floor is %s for this room. You have %dc and %d wood." % [main.builder._cost_text(parts, 0), Game.coins, Game.count("wood")])
				else:
					rec["floor"] = kind
					_dress(f)
					main.hud.show_toast("Laid %s through %s (%s)." % [HouseBuilder.floor_label(kind).to_lower(), str(rec.get("name", "the shop")), main.builder._paid_text(paid, 0)] if kind != "planks" else "Took the floor back to its boards.")
			return true
		if tool == "paint" and (f.footprint() as Rect2).grow(0.6).has_point(q):
			var around: float = 2.0 * (f.info()["size"].x + f.info()["size"].y)
			var cost: int = 0 if kind == "none" else HouseBuilder.paint_cost() * ceili(around / 2.0)
			if str(rec.get("paint", "none")) == kind:
				main.hud.show_toast("It's that colour already.")
			elif not Game.spend(cost):
				main.hud.show_toast("Not enough coins: painting it is %dc." % cost)
			else:
				rec["paint"] = kind
				_dress(f)
				main.hud.show_toast("Painted %s %s (%dc)." % [str(rec.get("name", "the shop")), HouseBuilder.paint_label(kind).to_lower(), cost] if kind != "none" else "Back to its own colours.")
			return true
	return false


## A company's own floor and outside colour, from its record.
func _dress(f) -> void:
	if not opened.has(f):
		return
	var rec: Dictionary = record_of(int(opened[f]["co"]))
	var old := (f as Node).get_node_or_null("CompanyFloor")
	if old:
		old.free()
	var fk := str(rec.get("floor", "planks"))
	var s = Interiors.shops.get(str(opened[f]["sid"]))
	if fk != "planks" and s != null and main.builder != null:
		var rm: Rect2 = (s.room as Rect2).grow(-Interiors.T)
		var mi := MeshInstance3D.new()
		mi.name = "CompanyFloor"
		var pm := PlaneMesh.new()
		pm.size = rm.size
		mi.mesh = pm
		mi.material_override = main.builder.floor_mat(fk)
		mi.position = Vector3(rm.get_center().x, 0.04, rm.get_center().y)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.add_child(mi)
	var skin: Dictionary = (f.info().get("skin", {}) as Dictionary).duplicate()
	var pk := str(rec.get("paint", "none"))
	if HouseBuilder.PAINT_COLOURS.has(pk):
		skin["walls"] = HouseBuilder.PAINT_COLOURS[pk]
	if not skin.is_empty():
		BuildingSkin.reskin(f, skin)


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


## The villager whose buying rows a keeper offers ("sells" in the kind's data), or null.
func _seller(h):
	var k: Dictionary = kinds.get(str(record_of(h.co).get("kind", "")), {})
	return main._villager(str(k["sells"])) if k.has("sells") else null


## A keeper's menu: a word, and the same goods the town's own shop of that kind sells (Alex,
## 2026-12-01: "they just sell their own usual items, pastries coffee etc. Same as in the main
## town"): that shopkeeper's own buying rows, at the same prices and daily limits. Never sweaters,
## and never a sheep (those are Rosa's own).
func hand_actions(h) -> Array:
	var acts := [{"id": "talk", "label": "Talk", "enabled": true}]
	var seller = _seller(h)
	if seller != null:
		for a in main._villager_actions(seller):
			var id := str((a as Dictionary).get("id", ""))
			var label := str((a as Dictionary).get("label", ""))
			if (id.begins_with("buy_") and id != "buy_sheep") or id.begins_with("ex_") or (id == "noop" and label.begins_with("Buy 3 lamb wool")) or (id == "noop" and label.contains("you have one")):
				acts.append(a)
	return ShopMenu.collapse(acts, h) # one "Buy from <Name>…" row: the shop panel (shop_menu.gd)


func hand_action(h, id: String) -> void:
	h.face_point(main.player.position, 6.0)
	if id == "shop_open": # the shop panel, with the town's own shopkeeper's goods (shop_menu.gd)
		if _seller(h) != null:
			main.shop_menu.open(_seller(h), h, ["buy_sheep", "Sheep"])
		return
	if id != "talk":
		var seller = _seller(h)
		if seller != null and (id.begins_with("buy_") or id.begins_with("ex_")) and id != "buy_sheep":
			main._villager_action(seller, id) # the town's own shopkeeper's sale, word for word
		return
	var k: Dictionary = kinds.get(str(record_of(h.co).get("kind", "")), {})
	var lines: Array = (k.get("keeper", {}) as Dictionary).get("lines", ["..."])
	h.talks += 1
	var text := str(lines[(Game.day + h.talks) % maxi(1, lines.size())])
	if h.talks == 1 and Game.flag("co_met_%d" % h.co) != true:
		Game.set_flag("co_met_%d" % h.co)
		text = "Welcome to %s. I'm %s. Thank you for the job, boss.  %s" % [str(record_of(h.co).get("name", "the shop")), h.title, text]
	main.hud.show_dialogue(h.display_name(), -1, text, h.vid)


# --- the town hall: her town's name, and her share of what it sells ------------------------------

## The town hall's click box: its menu names the town and says what it took.
class HallSpot extends Node3D:
	var growth # town_growth.gd
	var hall_f # the hall's Furniture

	func display_name() -> String:
		return growth.hall_title(growth.plot_of(hall_f))

	func ke_actions() -> Array:
		return growth.hall_rows(growth.plot_of(hall_f))

	func ke_action(id: String) -> void:
		growth.hall_action(id, growth.plot_of(hall_f))

	func stand_point() -> Vector3:
		var p: Vector3 = growth.door_point(hall_f)
		return Vector3(p.x, 0, p.z)


func _hall_spot(f) -> void:
	if (f as Node).get_node_or_null("HallSpot") != null:
		return
	var sp := HallSpot.new()
	sp.name = "HallSpot"
	sp.growth = self
	sp.hall_f = f
	f.add_child(sp)
	var sz: Vector2 = f.info()["size"]
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(sz.x, 4.0, sz.y)
	cs.shape = bs
	cs.position.y = 2.0
	body.add_child(cs)
	body.set_meta("target", sp)
	sp.add_child(body)


## Her town's name on a signboard by the hall's path (nothing until she has named it). Plain shapes:
## a stand-in (docs/DIRECTION.md "Models still needed").
func _hall_sign(f) -> void:
	var old := (f as Node).get_node_or_null("TownName")
	if old:
		old.free()
	var pl := plot_of(f)
	if town_name(pl) == "":
		return
	var sz: Vector2 = f.info()["size"]
	var board := Node3D.new()
	board.name = "TownName"
	board.position = Vector3(-sz.x * 0.5 + 2.2, 0, sz.y * 0.5 - 0.5)
	f.add_child(board)
	for sx in [-1.0, 1.0]:
		Catalog.box(board, Vector3(0.12, 1.7, 0.12), Vector3(sx * 1.45, 0.85, 0), Catalog.WOOD_DARK)
	Catalog.box(board, Vector3(3.1, 0.62, 0.07), Vector3(0, 1.32, 0), Catalog.WOOD_LIGHT)
	var l := Label3D.new()
	l.name = "Text"
	l.text = "%s\nTOWN HALL" % town_name(pl).to_upper()
	l.font_size = 44
	l.pixel_size = 0.005
	l.outline_size = 0
	l.line_spacing = -6.0
	l.modulate = Color(0.28, 0.16, 0.08)
	l.position = Vector3(0, 1.32, 0.045)
	board.add_child(l)


## A town's name ("" before she has named it): the first town's is Game.flags["town_name"], as it
## always was; the others' are Game.flags["towns"][plot]["name"].
func town_name(plot := "") -> String:
	if plot == "" or plot == first_plot():
		var n: Variant = Game.flag("town_name", "")
		return str(n) if n is String else ""
	var t: Variant = Game.flag("towns", {})
	if t is Dictionary and (t as Dictionary).get(plot, {}) is Dictionary:
		return str(((t as Dictionary).get(plot, {}) as Dictionary).get("name", ""))
	return ""


## A town's name for a line of text: its own, else the plot's ("Eastfield Acres").
func town_label(plot := "") -> String:
	var n := town_name(plot)
	if n != "":
		return n
	if plot == "" or plot == first_plot():
		return "Your town"
	return str(HouseBuilder.plot_def(plot).get("name", "Your new town"))


func hall_title(plot := "") -> String:
	return "%s Town Hall" % town_name(plot) if town_name(plot) != "" else "Town Hall"


## What a name must be to go on the map: "" if it will do, else why not.
func name_why(text: String) -> String:
	var t := text.strip_edges()
	if t.length() < 2:
		return "A town needs a name of two letters or more."
	if t.length() > int((cfg.get("hall", {}) as Dictionary).get("max_letters", 22)):
		return "That's too long for the sign."
	return ""


## Names her town, for good (false if it has a name already, or the name won't do).
func name_town(text: String, plot := "") -> bool:
	if plot == "":
		plot = first_plot()
	if town_name(plot) != "" or hall(plot) == null or plot_of(hall(plot)) != plot or name_why(text) != "":
		return false
	var t := text.strip_edges()
	for other in town_plots():
		if other != plot and town_name(other).to_lower() == t.to_lower():
			return false
	if plot == first_plot():
		Game.set_flag("town_name", t)
		Game.set_flag("town_named_day", Game.day)
	else:
		var all: Dictionary = (Game.flag("towns", {}) as Dictionary).duplicate(true) if Game.flag("towns", {}) is Dictionary else {}
		var rec: Dictionary = all.get(plot, {}) if all.get(plot, {}) is Dictionary else {}
		rec["name"] = t
		rec["day"] = Game.day
		all[plot] = rec
		Game.set_flag("towns", all)
	_hall_sign(hall(plot))
	main.hud.show_toast("Your town is %s, now and for good." % t)
	return true


func rate(plot := "") -> float:
	var r := float(cfg.get("commission", 0.2))
	var t = main.get("towns") if main != null else null
	if plot != "" and t != null and t.on and t.has_method("rate_bonus"):
		r += float(t.rate_bonus(plot)) # a town's rank lifts it a little (towns.gd)
	return r


## What company `co` of kind `k` sells to the town on `day` (coins): its "sales", give or take
## "sales_swing", the same for the same day every time.
func sales_on(k: Dictionary, co: int, day: int) -> int:
	var swing := float(cfg.get("sales_swing", 0.15))
	var r := float(absi(("%d:%d:sales" % [day, co]).hash()) % 10000) / 10000.0
	return roundi(float(k.get("sales", 0)) * (1.0 - swing + 2.0 * swing * r))


## What the town sold on `day` and her share of it: {"day", "sales", "coins", "by": [[name, sales, coins]]}.
## Only companies that stood the whole of that day count, and only with a town hall that did.
## Every town of hers counts apart (each needs its own hall); "towns" lists each:
## {"plot", "name", "sales", "coins", "rate", "by"}, the first town first. With `plot` given, only it.
func commission_for(day: int, plot := "*") -> Dictionary:
	var out := {"day": day, "sales": 0, "coins": 0, "by": [], "towns": []}
	for pl in town_plots():
		if plot != "*" and pl != plot:
			continue
		var t := _town_commission(day, pl)
		if int(t["coins"]) <= 0:
			continue
		out["sales"] = int(out["sales"]) + int(t["sales"])
		out["coins"] = int(out["coins"]) + int(t["coins"])
		(out["by"] as Array).append_array(t["by"])
		(out["towns"] as Array).append(t)
	return out


func _town_commission(day: int, plot: String) -> Dictionary:
	var out := {"plot": plot, "name": town_label(plot), "sales": 0, "coins": 0, "rate": rate(plot), "by": []}
	var h = hall(plot)
	if h == null or not opened.has(h) or plot_of(h) != plot:
		return out
	if int(record_of(int(opened[h]["co"])).get("day", day + 1)) > day:
		return out
	var r := rate(plot)
	for f in open_list():
		if plot_of(f) != plot:
			continue
		var co := int(opened[f]["co"])
		var rec: Dictionary = record_of(co)
		if int(rec.get("day", day + 1)) > day:
			continue
		var sold := sales_on(kind_of(f), co, day)
		var mine := roundi(sold * r * _rep_lift(f)) # the town's reputation and the staff she found it (reputation.gd)
		if mine <= 0:
			continue
		out["sales"] = int(out["sales"]) + sold
		out["coins"] = int(out["coins"]) + mine
		(out["by"] as Array).append([str(rec.get("name", "")), sold, mine])
	return out


## What the town's reputation and a company's staff multiply her commission by (1 with reputation.gd off).
func _rep_lift(f) -> float:
	var rep = main.get("reputation") if main != null else null
	if rep == null or not rep.on or not rep.has_method("mult"):
		return 1.0
	return maxf(1.0, float(rep.mult())) * float(rep.sales_lift(f)) # never less than before there was a meter


## Each morning: her share of what her town sold the day before, paid into her coins and kept for
## the morning card (Game.flags["town_take"]). Not a sweater's takings: it doesn't go through the
## sweater ledger, so Thistle's curse and the grannies' shares leave it alone.
func _on_day_started(day: int) -> void:
	if main == null or main.get("furniture") == null:
		return
	sync()
	var c := commission_for(day - 1)
	if int(c["coins"]) <= 0:
		Game.flags.erase("town_take")
		return
	Game.coins += int(c["coins"])
	Game.set_flag("town_take", c)
	var d := st()
	d["earned"] = int(d.get("earned", 0)) + int(c["coins"])
	var ts: Array = c["towns"]
	if main.hud != null and ts.size() == 1:
		main.hud.show_toast("%s sold %sc yesterday: your %d%% comes to %sc." % [str(ts[0]["name"]), _thousands(int(c["sales"])), roundi(float(ts[0]["rate"]) * 100.0), _thousands(int(c["coins"]))])
	elif main.hud != null:
		main.hud.show_toast("Your %d towns sold %sc yesterday: your share comes to %sc." % [ts.size(), _thousands(int(c["sales"])), _thousands(int(c["coins"]))])


static func _thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


## For the morning card (empire_goals.gd ledger_text()): yesterday's commission, company by company.
func commission_card() -> Dictionary:
	var lines: Array = []
	var coins := 0
	var c: Variant = Game.flag("town_take", null)
	if c is Dictionary and int((c as Dictionary).get("day", -1)) == Game.day - 1 and int(c.get("coins", 0)) > 0:
		var ts: Array = c.get("towns", [])
		if ts.is_empty(): # kept before there were several towns
			ts = [{"name": town_label(), "sales": c["sales"], "coins": c["coins"], "rate": rate(), "by": c.get("by", [])}]
		for t in ts:
			lines.append("%s: its companies sold %sc" % [str(t["name"]), _thousands(int(t["sales"]))])
			for e in t.get("by", []):
				lines.append("   %s   %sc of %sc" % [str(e[0]), _thousands(int(e[2])), _thousands(int(e[1]))])
			lines.append("Town hall's %d%%   %sc" % [roundi(float(t.get("rate", rate())) * 100.0), _thousands(int(t["coins"]))])
		coins += int(c["coins"])
	var tw = main.get("towns") if main != null else null
	if tw != null and tw.has_method("share_card"): # her shares in Maple Grove's shops (towns.gd)
		var sc: Dictionary = tw.share_card()
		lines.append_array(sc.get("lines", []))
		coins += int(sc.get("coins", 0))
	if coins <= 0:
		return {}
	return {"lines": lines, "coins": coins}


func hall_rows(plot := "") -> Array:
	if plot == "":
		plot = first_plot()
	var rows: Array = []
	if town_name(plot) == "":
		rows.append({"id": "hall_name", "label": "Name your town…  (for good)", "enabled": true})
	var n := shops_on(plot).size()
	var c: Variant = Game.flag("town_take", null)
	if c is Dictionary and int((c as Dictionary).get("day", -1)) == Game.day - 1:
		for t in c.get("towns", [{"plot": first_plot(), "sales": c["sales"], "coins": c["coins"]}]):
			if str(t.get("plot", "")) == plot:
				rows.append({"id": "noop", "label": "Yesterday: %sc sold, %sc to you" % [_thousands(int(t["sales"])), _thousands(int(t["coins"]))], "enabled": false})
	rows.append({"id": "noop", "label": "Takes %d%% of what your %d compan%s sell, each morning" % [roundi(rate(plot) * 100.0), n, "y" if n == 1 else "ies"], "enabled": false})
	var tw = main.get("towns") if main != null else null
	if tw != null and tw.on:
		rows.append({"id": "towns_ledger", "label": "Your towns…", "enabled": true})
	return rows


func hall_action(id: String, plot := "") -> void:
	if id == "hall_name":
		open_naming(plot)
	elif id == "towns_ledger" and main.get("towns") != null:
		main.towns.open_panel()


# the naming panel
var _name_box: PanelContainer
var _name_edit: LineEdit
var _name_note: Label


func naming_open() -> bool:
	return _name_box != null and _name_box.visible


var naming_plot := ""


func open_naming(plot := "") -> void:
	if plot == "":
		plot = first_plot()
	if town_name(plot) != "" or hall(plot) == null or plot_of(hall(plot)) != plot:
		return
	naming_plot = plot
	if _name_box == null:
		_name_box = PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.13, 0.11, 0.1, 0.95)
		sb.set_corner_radius_all(10)
		sb.set_content_margin_all(16)
		_name_box.add_theme_stylebox_override("panel", sb)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 10)
		_name_box.add_child(vb)
		var title := Label.new()
		title.text = "Name your town"
		title.add_theme_font_size_override("font_size", 22)
		vb.add_child(title)
		_name_note = Label.new()
		_name_note.add_theme_font_size_override("font_size", 13)
		_name_note.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
		vb.add_child(_name_note)
		_name_edit = LineEdit.new()
		_name_edit.custom_minimum_size = Vector2(320, 0)
		_name_edit.max_length = int((cfg.get("hall", {}) as Dictionary).get("max_letters", 22))
		_name_edit.text_submitted.connect(func(_t): _name_confirm())
		vb.add_child(_name_edit)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		vb.add_child(hb)
		var ok := Button.new()
		ok.text = "Name it for good"
		ok.pressed.connect(_name_confirm)
		hb.add_child(ok)
		var no := Button.new()
		no.text = "Not yet  (Esc)"
		no.pressed.connect(close_naming)
		hb.add_child(no)
		main.hud.add_child(_name_box)
	var sug: Array = (cfg.get("hall", {}) as Dictionary).get("suggest", ["Larkfield"])
	_name_edit.text = str(sug[absi(Game.day) % maxi(1, sug.size())])
	_name_note.text = "It goes over the town hall's door and on your morning takings.\nChoose well: a town's name can't be changed."
	_name_box.visible = true
	_name_box.reset_size()
	var vp: Vector2 = main.get_viewport().get_visible_rect().size
	_name_box.position = (vp - _name_box.size) * 0.5
	_name_edit.grab_focus()
	_name_edit.select_all()


func close_naming() -> void:
	if _name_box != null:
		_name_box.visible = false
		_name_edit.release_focus()


func _name_confirm() -> void:
	var why := name_why(_name_edit.text)
	if why != "":
		_name_note.text = why
		return
	for other in town_plots():
		if other != naming_plot and town_name(other).to_lower() == _name_edit.text.strip_edges().to_lower():
			_name_note.text = "You have a town called that already."
			return
	if name_town(_name_edit.text, naming_plot):
		close_naming()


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
		_guest_tick()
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
			f.body.collision_layer = 2 if building and (is_hall(f) or (s != null and not s.inside)) else 0
		var spot := (f as Node).get_node_or_null("HallSpot")
		if spot != null: # the town hall's own click box: in play, not while building or in her hands
			(spot.get_child(0) as StaticBody3D).collision_layer = 0 if building or f.is_ghost else 2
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
	var out: Array = []
	for g in guests:
		if is_instance_valid(g) and g.visible:
			out.append(g.position)
	return out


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
	if main.buildplus != null and not site_ok(held, held.footprint_at(held.position)):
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
		if p.get("large", false) == true and plot == Rect2():
			plot = b.plot_rect(p)
	var n := shops().size()
	for h in halls():
		var pl := plot_of(h)
		if pl != first_plot() and town_name(pl) == "":
			out.append({"id": "growth_name_" + pl, "text": "Name your new town at its town hall", "target": h})
	if n >= 1 and hall() == null:
		out.append({"id": "growth_hall", "text": "Build a town hall (Build & Buy, Town tab): name your town, and take a share of what your street sells", "target": Vector3(plot.get_center().x, 0, plot.get_center().y)})
	elif hall() != null and town_name() == "":
		out.append({"id": "growth_name", "text": "Name your town at its town hall", "target": hall()})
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


# --- newcomers ---------------------------------------------------------------------------------

## One of the people her companies bring to town: a villager body with a menu of its own.
class Guest extends "res://scripts/villager.gd":
	var growth # town_growth.gd
	var tags: Array = []
	var state := "away" # away, to_shop, in_shop, to_town, stroll, to_bench, bench, leaving
	var bench = null # the bench (a Furniture) they're on or heading for
	var bench_end := 0.0
	var until := 0.0 # the game hour (now_h) this state ends by
	var goal := Vector3.ZERO
	var shop = null # the company (its Furniture) they're going to or in
	var talks := 0

	func ke_actions() -> Array:
		return growth.guest_actions(self)

	func ke_action(id: String) -> void:
		growth.guest_action(self, id)


var guests: Array = [] # Guest nodes, in the data's order
var guests_paused := false # a story scene is on
var _guest_now := -1.0
var _hooked := false


static func now_h() -> float:
	return (Game.day - 1) * 24.0 + Game.hour


## How many newcomers her open companies bring (not one in her hands, not more than the data has).
func guests_wanted() -> int:
	if not on or Game.flag("act1_done") != true:
		return 0
	var n := 0
	for f in opened:
		if is_instance_valid(f) and not f.is_ghost:
			n += int(kind_of(f).get("visitors", 2))
	return mini(n, (cfg.get("people", []) as Array).size())


func _guest_build(n: int) -> void:
	var people: Array = cfg.get("people", [])
	while guests.size() > n:
		var g = guests.pop_back()
		if is_instance_valid(g):
			_off_bench(g)
			g.queue_free()
	while guests.size() < n:
		var d: Dictionary = people[guests.size()]
		var like: Dictionary = Data.character(str(d.get("like", "tf_theo")))
		var g := Guest.new()
		g.growth = self
		g.tags = d.get("tags", [])
		g.walk_speed = float(like.get("walk_speed", g.WALK_SPEED))
		g.setup(str(d["id"]), str(d["name"]), "", "", Vector3(Town.TOWN_ARRIVE), {"model": str(d.get("like", "tf_theo")), "scale": float(like.get("scale", 1.0))})
		g.roam = Vector2.ZERO
		if g.tag:
			g.tag.visible = false # strangers, like the townsfolk
		g.visible = false
		g.process_mode = Node.PROCESS_MODE_DISABLED
		main.add_child(g)
		recolour(g, d)
		guests.append(g)
	if not _hooked and main.get("story") != null:
		_hooked = true
		main.story.scene_started.connect(func(_id): _guests_hide())
		main.story.scene_finished.connect(func(_id): guests_paused = false)


func _guests_hide() -> void:
	guests_paused = true
	for g in guests:
		if is_instance_valid(g):
			_off_bench(g)
			g.state = "away"
			g.visible = false
			g.process_mode = Node.PROCESS_MODE_DISABLED


func _guest_tick() -> void:
	var want := guests_wanted()
	if want != guests.size():
		_guest_build(want)
	if guests.is_empty() or guests_paused:
		return
	var now := now_h()
	if _guest_now >= 0.0 and absf(now - _guest_now) > 0.5: # the clock jumped (sleep, a load): everyone starts the hour afresh
		_guests_hide()
		guests_paused = false
	_guest_now = now
	for g in guests:
		if is_instance_valid(g):
			_guest_step(g)
	_guest_cull()


func _guest_out(g) -> bool:
	var hrs: Array = cfg.get("visitor_hours", [8.0, 19.0])
	var late := float(absi(("%d:%s:late" % [Game.day, g.vid]).hash()) % 100) / 100.0 * 1.5
	return Game.hour >= float(hrs[0]) + late and Game.hour < float(hrs[1]) - late * 0.5 and not open_list().is_empty()


## Her companies that are open for people (standing, not in her hands).
func open_list() -> Array:
	var out: Array = []
	for f in opened:
		if is_instance_valid(f) and not f.is_ghost and not is_hall(f):
			out.append(f)
	return out


func _exit_spot(g) -> Vector3:
	var ex: Array = Data.load_json("townsfolk").get("exits", [[30.0, 3.0]])
	var e: Array = ex[absi(str(g.vid).hash()) % ex.size()]
	return Vector3(float(e[0]), 0, float(e[1]))


func _town_spot() -> Vector3:
	if main.get("townsfolk") != null:
		return main.townsfolk.town_spot()
	return Vector3(Town.TOWN_ARRIVE)


func _guest_step(g) -> void:
	var out := _guest_out(g)
	var now := now_h()
	match g.state:
		"away":
			if out:
				g.settle_at(_exit_spot(g))
				g.position = _exit_spot(g)
				g.visible = true
				_to_shop(g)
		"to_shop":
			if g.shop == null or not opened.has(g.shop) or g.shop.is_ghost:
				_to_town(g)
			elif _there(g) or now > g.until:
				g.state = "in_shop"
				var vh: Array = cfg.get("visit_hours", [0.25, 0.6])
				g.until = now + randf_range(float(vh[0]), float(vh[1]))
		"in_shop":
			if now >= g.until or g.shop == null or not opened.has(g.shop):
				if not out or randf() >= float(cfg.get("bench_chance", 0.4)) or not _to_bench(g):
					_to_town(g)
		"to_bench":
			if g.bench == null or not is_instance_valid(g.bench) or now > g.until:
				_off_bench(g)
				_to_town(g)
			elif Vector2(g.position.x - g.goal.x, g.position.z - g.goal.z).length() < 1.0: # the spot in front of a bench is inside its own block on the grid
				var tf = main.townsfolk
				g.settle_at(tf.bench_seat(g.bench, g.bench_end))
				g.position = tf.bench_seat(g.bench, g.bench_end)
				var fr: Vector3 = g.bench.front()
				g.rotation.y = atan2(fr.x, fr.z)
				g.anim_override = "SitIdle"
				g.state = "bench"
				var bh: Array = cfg.get("bench_hours", [0.3, 0.9])
				g.until = now + randf_range(float(bh[0]), float(bh[1]))
		"bench":
			if not out or now >= g.until or g.bench == null or not is_instance_valid(g.bench):
				_off_bench(g)
				if out and randf() < 0.5:
					_to_shop(g)
				else:
					_to_town(g)
		"to_town":
			if _there(g) or now > g.until:
				g.state = "stroll"
				g.until = now + randf_range(0.15, 0.5)
		"stroll":
			if not out:
				g.goal = _exit_spot(g)
				g.walk_to(g.goal, main._find_path(g.position, g.goal))
				g.state = "leaving"
				g.until = now + 2.0
			elif now >= g.until:
				_to_shop(g)
		"leaving":
			if _there(g) or now > g.until:
				g.state = "away"
				g.visible = false


## Sends `g` to the nearest free end of a bench: the town's, or one she has put out. False if none.
func _to_bench(g) -> bool:
	var tf = main.get("townsfolk")
	if tf == null:
		return false
	var all: Array = (tf.benches() as Array).duplicate()
	for f in main.furniture:
		if str(f.item_id) in tf.BENCH_IDS and not all.has(f):
			all.append(f)
	var best = null
	var best_end := 0.0
	var best_d := 60.0
	for f in all:
		for e in tf.bench_ends(f):
			if tf._benches.has(tf._bench_key(f, e)):
				continue
			var st_p: Vector3 = tf.bench_stand(f, e)
			var d: float = st_p.distance_to(g.position)
			if d < best_d:
				best = f
				best_end = e
				best_d = d
	if best == null:
		return false
	tf._benches[tf._bench_key(best, best_end)] = g # the townsfolk's own record: nobody else takes it
	g.bench = best
	g.bench_end = best_end
	g.shop = null
	g.goal = tf.bench_stand(best, best_end)
	g.walk_to(g.goal, main._find_path(g.position, g.goal))
	g.state = "to_bench"
	g.until = now_h() + 1.5
	return true


func _off_bench(g) -> void:
	var tf = main.get("townsfolk")
	if g.anim_override == "SitIdle":
		g.anim_override = ""
		g.position.y = 0.0
		if tf != null and g.bench != null and is_instance_valid(g.bench):
			g.position = tf.bench_stand(g.bench, g.bench_end)
	if tf != null:
		for k in tf._benches.keys():
			if tf._benches[k] == g:
				tf._benches.erase(k)
	g.bench = null


func _there(g) -> bool:
	return Vector2(g.position.x - g.goal.x, g.position.z - g.goal.z).length() < 0.5


## Off to one of her companies: along the road to its door, then in to a spot on its floor.
func _to_shop(g) -> void:
	var shops := open_list()
	if shops.is_empty():
		g.state = "stroll"
		g.until = now_h() + 0.3
		return
	var f = shops[randi() % shops.size()]
	var s = Interiors.shops.get(str(opened[f]["sid"]))
	if s == null:
		return
	var door: Vector3 = Interiors.door_in(str(opened[f]["sid"]))
	var rm: Rect2 = (s.room as Rect2).grow(-0.9)
	var spot := door
	for _i in 8: # somewhere free on its floor, in front of the counter
		var q: Vector3 = (s.node as Node3D).global_transform * Vector3(randf_range(rm.position.x, rm.end.x), 0, randf_range(rm.get_center().y, rm.end.y))
		if main._walkable(main._cell(q)):
			spot = Vector3(q.x, 0, q.z)
			break
	g.shop = f
	g.goal = spot
	var via: Array = _road_walk(g.position, door_point(f), false)
	via.append_array(main._find_path(via[-1] if not via.is_empty() else g.position, spot))
	g.walk_to(spot, via)
	g.state = "to_shop"
	g.until = now_h() + 3.0


func _to_town(g) -> void:
	var from: Vector3 = g.position
	var out_door: Vector3 = door_point(g.shop) if g.shop != null and is_instance_valid(g.shop) else from
	g.shop = null
	g.goal = _town_spot()
	var via: Array = main._find_path(from, out_door)
	via.append_array(_road_walk(via[-1] if not via.is_empty() else from, g.goal, true))
	g.walk_to(g.goal, via)
	g.state = "to_town"
	g.until = now_h() + 3.0


## A walk between Maple Grove and a company's door that keeps to her road: the road's own cells from
## the door back to town are the waypoints (every 10 m or so), each leg found on the walking grid.
## `to_town`: from the door end to `to` in town; else from `from` (in town) out to the door `to`.
func _road_walk(from: Vector3, to: Vector3, to_town: bool) -> Array:
	roads()
	var door: Vector3 = from if to_town else to
	var near := nearest_road(door, _road_cfg("reach", 3.0) + 1.5)
	var way: Array = route_to_town(int(near["i"])) if int(near["state"]) == 2 else []
	var stops: Array = []
	for i in range(0, way.size(), 3): # route_to_town() gives a point every third cell
		if main._walkable(main._cell(way[i])):
			stops.append(way[i])
	if not to_town:
		stops.reverse()
	stops.append(to)
	var out: Array = []
	var at := from
	for sp in stops:
		var leg: Array = main._find_path(at, sp)
		if leg.is_empty():
			continue
		out.append_array(leg)
		at = leg[-1]
	return out


func _guest_cull() -> void:
	var eyes: Array = [main.player.global_position]
	var cam := get_viewport().get_camera_3d()
	if cam:
		eyes.append(cam.global_position)
	var reach := float(cfg.get("visitor_cull", 55.0))
	for g in guests:
		var near := false
		if g.state != "away":
			for e in eyes:
				if Vector2(g.position.x - e.x, g.position.z - e.z).length() < reach:
					near = true
					break
		g.visible = near
		g.process_mode = Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED
		if not near and g.state in ["to_shop", "to_town", "leaving", "to_bench"]:
			g.settle_at(g.goal) # far off nobody sees them walk: they are simply there
			g.position = g.goal
		_guest_pin(g)


func guest_wants(g) -> bool:
	if cfg.get("tourists_buy", false) != true:
		return false
	var roll := float(absi(("%d:%s:want" % [Game.day, g.vid]).hash()) % 10000) / 10000.0
	return roll < float(cfg.get("want_chance", 0.35)) and not SweaterSale.bought_today(g.vid)


func _guest_pin(g) -> void:
	var pin: Node = g.get_node_or_null("SweaterPin")
	var want: bool = guest_wants(g) and g.visible
	if want and pin == null and main.get("townsfolk") != null:
		pin = main.townsfolk._make_pin(g)
	if pin != null:
		(pin as Node3D).visible = want


func guest_actions(g) -> Array:
	var acts := [{"id": "talk", "label": "Talk", "enabled": true}]
	if cfg.get("tourists_buy", false) == true and Game.count("sweater") > 0 and not SweaterSale.bought_today(g.vid):
		var row := {"id": "sale", "label": "Show them a sweater" if guest_wants(g) else "Offer them a sweater", "enabled": SweaterSale.considers(g.vid)}
		row["group"] = SweaterSale.GROUP
		acts.append(row)
	return acts


func guest_action(g, id: String) -> void:
	g.face_point(main.player.position, 6.0)
	match id:
		"talk":
			var lines: Array = cfg.get("visitor_lines", ["..."])
			g.talks += 1
			main.hud.show_dialogue(g.title, -1, str(lines[(absi(str(g.vid).hash()) + g.talks) % maxi(1, lines.size())]), g.vid)
		"sale":
			if Game.count("sweater") == 0 or not SweaterSale.considers(g.vid):
				return
			if SweaterSale.asked(g.vid).is_empty():
				SweaterSale._note(g.vid, {"yes": true, "tries": 0})
			main.sale.open(g)
