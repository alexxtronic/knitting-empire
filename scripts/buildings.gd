extends Node
## Build & Buy's Buildings tab (Alex, 2026-12-01: "Add 'buildings' option to the build screen where she
## can purchase a whole new starter house (similar to grandmas just a bed fireplace and chair) or one
## of the town buildings including a new farm, basically any building should be included").
##
## The tab (Catalog.BUILD_CAT, Catalog.BUILDINGS) is always there and holds, in this order:
##   - The starter house, a KIT ("kit_house"): a 6 x 4 m house put down in one piece. It is not a
##     second house system: placing it writes ten walls into house_builder.gd's own
##     Game.flags["built_walls"] (a door in the middle of the front, a window either side), each paid
##     and recorded in "built_paid" exactly as if she had laid it with the Wall tool, plus the
##     foundations a new house always pays ("building" "new_house_fee"), and spawns a bed, a fireplace
##     and a knitting chair inside as ordinary Furniture. So it gets the builder's plank floor and
##     gable roof, she walks in through its door, and the wall tools extend it, cut windows in it,
##     floor it, paint it and take it down like any room she built. It goes on her farm (clear of her
##     own house) or on any plot from Gary.
##   - The farm, a KIT ("kit_farm", 7 x 12 m: the barn measures 7 x 6.1 m): the barn with a 6 x 5 m pen in front of it, a gate in the pen's
##     front. The pen is real fence in homestead.gd's Game.flags["fences"], so it holds animals and the
##     pen builder (F) edits it; the barn is the town's own barn model as an ordinary piece of hers
##     and shelters nothing by itself (Lars's barn and its rent are what stalls come from). On her farm
##     or any plot it fits.
##   - The barn alone, as an ordinary outdoor piece (it was a town piece until today).
##   - Every town building and company (Catalog.TOWN: the shops, the café, the Mayor's Office, the
##     Bretton Oaks house, town_growth.gd's companies), under the gate they already had: Act 2 and a
##     large plot (build_plus.gd town_open()), a company a road as well. Until then their cards are
##     greyed with the reason (locked_why()), not hidden.
## Prices are drafts: a kit's is the sum of its parts at the prices they already had ("building"
## "wall", "openings", "new_house_fee", the furniture's own, the barn's, a fence panel's wood), and its
## walls or fence are paid in wood when she has enough, as the wall tools do. What a kit is made of is
## data/economy.json "buildings". Everything placed is in her save, never in data/world_layout.json.

const Catalog = preload("res://scripts/catalog.gd")
const Data = preload("res://scripts/data.gd")
const HouseBuilder = preload("res://scripts/house_builder.gd")
const Homestead = preload("res://scripts/homestead.gd")

const HOUSE := "kit_house"
const FARM := "kit_farm"
const BARN := "w_barn"

var main # main.gd
var last_why := "" # why the kit in her hands can't go where it is ("" if it can)


static func econ() -> Dictionary:
	return Data.economy().get("buildings", {})


static func def(kit: String) -> Dictionary:
	return econ().get(kit, {})


# --- the catalogue -------------------------------------------------------------------------------

## Makes the kits' entries and fills the Buildings tab. main.gd calls it after build_plus.gd's and
## town_growth.gd's register(), before the HUD is built.
func register() -> void:
	Catalog.BUILDINGS.clear()
	var hd := def("starter_house")
	if not hd.is_empty():
		var cells: Array = hd.get("cells", [3, 2])
		var c := house_cost()
		Catalog.ITEMS[HOUSE] = {"id": HOUSE, "name": str(hd.get("name", "Starter House")), "price": int(c["coins"]), "wood": int(c["wood"]), "wood_coins": int(c["wood_coins"]),
			"size": Vector2(int(cells[0]) * HouseBuilder.STEP, int(cells[1]) * HouseBuilder.STEP), "height": 2.6, "where": "out", "shop": "yard",
			"cat": Catalog.BUILD_CAT, "kit": "house", "grid": HouseBuilder.STEP, "world": true}
		_list(HOUSE)
	var fd := def("farm")
	if not fd.is_empty() and Catalog.ITEMS.has(BARN):
		var c := farm_cost()
		var pen: Array = fd.get("pen", [-3.5, 1, 6, 5])
		Catalog.ITEMS[FARM] = {"id": FARM, "name": str(fd.get("name", "New Farm")), "price": int(c["coins"]), "wood": int(c["wood"]), "wood_coins": int(c["wood_coins"]),
			"size": Data.vec2(fd.get("size", [7, 12])), "height": 4.0, "where": "out", "shop": "yard", "cat": Catalog.BUILD_CAT, "kit": "farm", "grid": 1,
			"barn_model": str(Catalog.ITEMS[BARN].get("model", "")), "barn_at": Data.vec2(fd.get("barn_at", [0, -2.9])),
			"pen": Rect2(float(pen[0]), float(pen[1]), float(pen[2]), float(pen[3])), "world": true}
		_list(FARM)
	if Catalog.ITEMS.has(BARN): # the barn is a farm building: hers to put up wherever a piece may go, in any act
		var bi: Dictionary = Catalog.ITEMS[BARN]
		bi.erase("town")
		bi["cat"] = Catalog.BUILD_CAT
		Catalog.TOWN.erase(BARN)
		_list(BARN)
	for id in Catalog.TOWN: # the town's buildings and her companies: still town pieces, shown here
		if is_building(str(id)):
			Catalog.ITEMS[id]["cat"] = Catalog.BUILD_CAT
			Catalog.BUILDINGS.append(str(id))


func _list(id: String) -> void:
	Catalog.BUILDINGS.append(id)
	if not Catalog.OUTDOOR.has(id):
		Catalog.OUTDOOR.append(id)


## Whether a town piece is a building (the Buildings tab) rather than a sign, a stall, the bus or the
## post box (the Town tab).
static func is_building(id: String) -> bool:
	var info: Dictionary = Catalog.ITEMS.get(id, {})
	return info.has("company") or str(info.get("model", "")).get_file().begins_with("building_")


static func is_kit_id(id: String) -> bool:
	return Catalog.ITEMS.get(id, {}).has("kit")


func is_kit(f) -> bool:
	return f != null and is_kit_id(str(f.item_id))


## Why a Buildings card can't be used yet ("" if it can): shown on the greyed card and as the
## click's toast.
func locked_why(id: String) -> String:
	var info: Dictionary = Catalog.ITEMS.get(id, {})
	if str(info.get("kit", "")) == "farm" and main.homestead != null and not main.homestead.story_farm():
		return "Its pen is already built"
	if info.get("town", false) == true and main.buildplus != null and not main.buildplus.town_listed:
		if not Game.unlocked("town"):
			return "From Act 2, on a large plot"
		return "Needs a large plot: ask Gary"
	return ""


# --- what a kit costs ----------------------------------------------------------------------------

## The starter house's walls on a 6 x 4 m rectangle whose north-west corner is (x0, z0), front
## toward quarter turn `rot` (0 +z, 1 +x, 2 -z, 3 -x): [[edge key, kind]], the door in the middle of
## the front and a window in each of its other edges.
static func house_walls(r: Rect2, rot: int) -> Array:
	var out: Array = []
	var x0 := roundi(r.position.x)
	var z0 := roundi(r.position.y)
	var x1 := roundi(r.end.x)
	var z1 := roundi(r.end.y)
	var s := HouseBuilder.STEP
	var sides := [[], [], [], []] # +z, +x, -z, -x
	for x in range(x0, x1, s):
		sides[0].append(HouseBuilder.key(x, z1, true))
		sides[2].append(HouseBuilder.key(x, z0, true))
	for z in range(z0, z1, s):
		sides[1].append(HouseBuilder.key(x1, z, false))
		sides[3].append(HouseBuilder.key(x0, z, false))
	for i in 4:
		var ks: Array = sides[i]
		for j in ks.size():
			var kind := "wall"
			if i == posmod(rot, 4):
				kind = "hdoor" if j == ks.size() / 2 else "window"
			out.append([str(ks[j]), kind])
	return out


## The parts house_builder.gd's _pay() takes for those walls: "edge|wall" and "edge|open" -> [coins, wood].
static func house_parts(walls: Array) -> Dictionary:
	var parts := {}
	for w in walls:
		parts[str(w[0]) + "|wall"] = HouseBuilder.wall_cost()
		if str(w[1]) != "wall":
			parts[str(w[0]) + "|open"] = HouseBuilder.opening_cost(str(w[1]))
	return parts


## Coins the starter house's furniture costs (the pieces' own catalogue prices).
static func house_furniture_cost() -> int:
	var c := 0
	for p in def("starter_house").get("furniture", []):
		c += int(Catalog.ITEMS.get(str(p[0]), {}).get("price", 0))
	return c


## {"coins": all in coins, "wood": the wood that can pay for its walls, "wood_coins": the coins still
## due then (the foundations and the furniture)}.
static func house_cost() -> Dictionary:
	var cells: Array = def("starter_house").get("cells", [3, 2])
	var parts := house_parts(house_walls(Rect2(0, 0, int(cells[0]) * HouseBuilder.STEP, int(cells[1]) * HouseBuilder.STEP), 0))
	var fee := HouseBuilder.new_house_fee() + house_furniture_cost()
	var coins := fee
	var wood := 0
	for k in parts:
		coins += int(parts[k][0])
		wood += int(parts[k][1])
	return {"coins": coins, "wood": wood, "wood_coins": fee}


## The pen's fence in wood: a panel for each metre but the gate's, and the gate.
static func farm_wood() -> int:
	var fd := def("farm")
	var pen: Array = fd.get("pen", [-3.5, 1, 6, 5])
	var edges := 2 * (int(pen[2]) + int(pen[3]))
	var story: Dictionary = Data.economy().get("story", {})
	return (edges - 1) * int(story.get("fence_wood", 1)) + int(fd.get("gate_wood", 2))


static func farm_cost() -> Dictionary:
	var barn := int(Catalog.ITEMS.get(BARN, {}).get("price", 2400))
	var wood := farm_wood()
	return {"coins": barn + wood * int(def("farm").get("wood_coin", 3)), "wood": wood, "wood_coins": barn}


# --- where a kit may go --------------------------------------------------------------------------

## Where the kit in her hands snaps to under ground point g: its corners on the walls' 2 m grid (the
## house) or the fences' 1 m grid (the farm).
func snap(f, g: Vector3) -> Vector3:
	var s: Vector2 = f.size_rotated()
	var step := float(f.info().get("grid", 1))
	return Vector3(roundf((g.x - s.x * 0.5) / step) * step + s.x * 0.5, 0, roundf((g.z - s.y * 0.5) / step) * step + s.y * 0.5)


## A point of the kit's own space (x right, z toward its front) in the world, for a kit at `pos`
## turned `rot` quarter turns.
static func to_world(pos: Vector3, rot: int, local: Vector2) -> Vector3:
	var v := Vector3(local.x, 0, local.y).rotated(Vector3.UP, posmod(rot, 4) * PI * 0.5)
	return Vector3(pos.x + v.x, 0, pos.z + v.z)


## main._placement_valid() for a kit: sets last_why.
func kit_ok(f, pos: Vector3) -> bool:
	last_why = _why(f, pos)
	return last_why == ""


func _why(f, pos: Vector3) -> String:
	var b = main.builder
	var r: Rect2 = f.footprint_at(pos)
	var farm := str(f.info()["kit"]) == "farm"
	var lock := locked_why(str(f.item_id))
	if lock != "":
		return lock + "."
	var plot: String = b.plot_at(r.get_center())
	if plot == "":
		var mine: bool = main.land.encloses(r.grow(-1.0)) if (farm and main.land != null) else (main.LOT as Rect2).grow(-1.0 if farm else 0.0).encloses(r) # the farm kit: anywhere on her land (land.gd)
		if not mine:
			return "That's not your land. It goes on your farm, a plot from Gary at Willow Homes, or land from Steve at Builder's Delight." if farm else "That's not your land. It goes on your farm, or on a plot from Gary at Willow Homes."
		if (main.house_rect() as Rect2).grow(0.7 if farm else 1.9).intersects(r):
			return "Leave some room round your house."
	elif not b.plot_rect(b.plot_def(plot)).grow(0.11).encloses(r):
		return "Keep it inside your plot (it needs %d x %d m)." % [int(r.size.x), int(r.size.y)]
	if b.blocks(r.grow(0.25)):
		return "Your walls are in the way."
	if not farm:
		for w in house_walls(r, f.rot):
			if b.edges().has(w[0]) or b.house_edges().has(w[0]):
				return "There's a wall there already."
		var hc: Dictionary = b.house_cells()
		for x in range(roundi(r.position.x), roundi(r.end.x), HouseBuilder.STEP):
			for z in range(roundi(r.position.y), roundi(r.end.y), HouseBuilder.STEP):
				var c := HouseBuilder.cell_of(Vector2(x + 1.0, z + 1.0))
				if hc.has(c) or b.room_cells.has(c):
					return "That's indoors already."
	if main.homestead != null:
		for k in main.homestead.fences:
			var e: Array = Homestead.edge_ends(str(k))
			if r.grow(0.3).has_point(((e[0] as Vector2) + (e[1] as Vector2)) * 0.5):
				return "A fence is in the way."
	var blocked: String = b._blocked(r)
	if blocked != "":
		return blocked
	for g in main.divider_rects:
		if (g as Rect2).intersects(r):
			return "Something's in the way."
	return ""


# --- putting one down ----------------------------------------------------------------------------

## Puts the kit in her hands down where it stands and takes its price. True if it went down (main.gd
## then lets the ghost go).
func place(f) -> bool:
	if not kit_ok(f, f.position):
		main.hud.show_toast(last_why)
		return false
	return _place_farm(f) if str(f.info()["kit"]) == "farm" else _place_house(f)


func _place_house(f) -> bool:
	var b = main.builder
	var r: Rect2 = f.footprint_at(f.position)
	var walls := house_walls(r, f.rot)
	var parts := house_parts(walls)
	var fee := HouseBuilder.new_house_fee() + house_furniture_cost()
	var before: Dictionary = b._snap()
	var paid: Dictionary = b._pay(parts, fee)
	if paid.is_empty():
		main.hud.show_toast("A starter house is %s. You have %dc and %d wood." % [Catalog.price_text(HOUSE), Game.coins, Game.count("wood")])
		return false
	var d: Dictionary = b.edges().duplicate()
	for w in walls:
		d[w[0]] = w[1]
	b._set_edges(d)
	var rec: Dictionary = (Game.flag("built_paid", {}) as Dictionary).duplicate(true)
	for k in paid: # each wall keeps what paid for it, so taking it down gives half back in the same
		var edge := str(k).get_slice("|", 0)
		var e: Dictionary = rec.get(edge, {})
		e[str(k).get_slice("|", 1)] = [int(paid[k][0]), int(paid[k][1])]
		rec[edge] = e
	Game.set_flag("built_paid", rec)
	b.refresh_world()
	var nodes: Array = []
	for p in def("starter_house").get("furniture", []):
		if not Catalog.ITEMS.has(str(p[0])):
			continue
		var n = main._spawn_furniture(str(p[0]), to_world(f.position, f.rot, Vector2(float(p[1]), float(p[2]))), posmod(int(p[3]) + f.rot, 4))
		nodes.append(n.get_instance_id())
	main._rebuild_grid()
	var wood: int = int(before["wood"]) - Game.count("wood")
	var coins: int = int(before["coins"]) - Game.coins
	main.buildplus.push_undo("kit", {"flags": before["flags"], "coins": coins, "wood": wood, "nodes": nodes, "what": "starter house"})
	main.hud.show_toast("Your starter house is up (%s): a bed, a fire and a chair inside. The wall tools extend it." % ("%d wood and %dc" % [wood, coins] if wood > 0 else "%dc" % coins))
	return true


## The farm's pen in the world: {"rect": Rect2 on the 1 m grid, "fences": {edge key: "fence"|"gate"}}.
func farm_pen(pos: Vector3, rot: int) -> Dictionary:
	var pen: Rect2 = Catalog.ITEMS[FARM]["pen"]
	var a := to_world(pos, rot, pen.position)
	var c := to_world(pos, rot, pen.end)
	var x0 := roundi(minf(a.x, c.x))
	var x1 := roundi(maxf(a.x, c.x))
	var z0 := roundi(minf(a.z, c.z))
	var z1 := roundi(maxf(a.z, c.z))
	var out := {}
	for x in range(x0, x1):
		out[Homestead.edge_key(x, z0, true)] = "fence"
		out[Homestead.edge_key(x, z1, true)] = "fence"
	for z in range(z0, z1):
		out[Homestead.edge_key(x0, z, false)] = "fence"
		out[Homestead.edge_key(x1, z, false)] = "fence"
	var gate := ""
	match posmod(rot, 4): # the gate: the middle of the side away from the barn
		0: gate = Homestead.edge_key(x0 + (x1 - x0) / 2, z1, true)
		1: gate = Homestead.edge_key(x1, z0 + (z1 - z0) / 2, false)
		2: gate = Homestead.edge_key(x0 + (x1 - x0) / 2, z0, true)
		_: gate = Homestead.edge_key(x0, z0 + (z1 - z0) / 2, false)
	out[gate] = "gate"
	return {"rect": Rect2(x0, z0, x1 - x0, z1 - z0), "fences": out}


func _place_farm(f) -> bool:
	var b = main.builder
	var hs = main.homestead
	var c := farm_cost()
	var before: Dictionary = b._snap()
	var fences0: Dictionary = hs.fences.duplicate()
	var paid: Dictionary = b._pay({"fence": [int(c["coins"]) - int(c["wood_coins"]), int(c["wood"])]}, int(c["wood_coins"]))
	if paid.is_empty():
		main.hud.show_toast("A farm is %s. You have %dc and %d wood." % [Catalog.price_text(FARM), Game.coins, Game.count("wood")])
		return false
	var barn = main._spawn_furniture(BARN, to_world(f.position, f.rot, Catalog.ITEMS[FARM]["barn_at"]), f.rot)
	var pen := farm_pen(f.position, f.rot)
	for k in pen["fences"]:
		hs.fences[k] = pen["fences"][k]
	hs._changed()
	main._rebuild_grid()
	var wood: int = int(before["wood"]) - Game.count("wood")
	var coins: int = int(before["coins"]) - Game.coins
	main.buildplus.push_undo("kit", {"flags": before["flags"], "coins": coins, "wood": wood, "nodes": [barn.get_instance_id()], "fences": fences0, "laid": (pen["fences"] as Dictionary).keys(), "what": "farm"})
	main.hud.show_toast("The barn's up and its pen is fenced, gate and all (%s). F edits the fence." % ("%d wood and %dc" % [wood, coins] if wood > 0 else "%dc" % coins))
	return true


## Ctrl/Cmd+Z on a kit (build_plus.gd undo()): its walls or fence, its pieces and its price all go
## back as they were. False (and nothing changed) if a piece of it has gone since.
func undo(u: Dictionary) -> bool:
	var nodes: Array = []
	for id in u.get("nodes", []):
		var n = instance_from_id(int(id))
		if n == null or not is_instance_valid(n) or not main.furniture.has(n):
			main.hud.show_toast("That %s isn't as it was any more: take it down with the tools instead." % str(u["what"]))
			return false
		nodes.append(n)
	for k in u.get("laid", []): # a panel taken up with the pen builder was refunded there: no second refund here
		if main.homestead == null or not main.homestead.fences.has(k):
			main.hud.show_toast("That %s isn't as it was any more: take it down with the tools instead." % str(u["what"]))
			return false
	if not main.builder.undo_record(u):
		return false
	for n in nodes:
		main.furniture.erase(n)
		n.queue_free()
	if u.has("fences") and main.homestead != null:
		main.homestead.fences = (u["fences"] as Dictionary).duplicate()
		main.homestead._changed()
	main._rebuild_grid()
	return true
