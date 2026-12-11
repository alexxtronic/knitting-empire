extends Node
## Building walls (Alex, 2026-11-15): in build mode (B) she lays walls one at a time on a 2 m grid,
## paying for each as it goes up. A run of walls that closes a room against her house joins it: the
## house wall between them opens in a doorway, and the room gets the house's plank floor and gable
## roof. On a plot bought from Gary at Willow Homes she can start a whole new house; its first wall
## pays for the foundations too. Prices and plots are in data/economy.json "building".
##
## Openings (Alex, 2026-11-17: "all houses get build mode wall edits for a cost of wood or coin ...
## I want to be able to fully customize homes we build in the future also can place windows and
## doors"): the Doorway, Door, Sliding door and Window tools put one in any wall of hers, her house's
## own walls included (not the front door), or build a new wall with one in it. Each piece is paid in
## wood when she has enough for it, else coins (data/economy.json "building" "wall_wood" and
## "openings"), and what it was paid with is kept (Game.flags["built_paid"]: edge -> {"wall": [coins,
## wood], "open": [coins, wood]}), so taking it out gives half back in the same: wood paid back as
## wood, never as coins. Her house's own edges with an opening are Game.flags["house_openings"]
## (edge -> kind). Doors swing and sliding doors slide as she or the dog comes up (_process()).
##
## What she built is Game.flags["built_walls"]: edge key -> a kind in KINDS ("wall", "door" a doorway,
## "hdoor", "slide", "window"). An edge key is
## "x,z,h" for the wall from (x, z) to (x + 2, z), or "x,z,v" for (x, z) to (x, z + 2), x and z in
## metres on the even grid. The plots she owns are Game.flags["plots_owned"] (their ids). Rooms
## aren't saved: they're worked out from the walls (compute()), so a wall taken down opens its room.
##
## Floors (Alex, 2026-11-17, "fully customize homes"): the Floor tool lays the floor picked in its
## list (carpets, tiles, oak boards) over a whole room at a click: her house, or a room she built.
## Each 2 m cell is paid for ("building" "floors", in wood when she has enough, else coins) and kept
## in Game.flags["floors"] ("cx,cz" -> kind) with what paid in Game.flags["floors_paid"]; "planks",
## the floor the house was built with, takes it up again for half back. Drawn over the planks by
## _draw_floors(), only where the cell is still indoors.
##
## Paint (Alex, 2026-11-20: "should be able to paint interior and exterior walls for small coin
## cost"): the Paint tool colours one face of a wall, the face toward the camera, so inside from in
## the room (or first person) and outside from the garden. A click paints the whole straight run of
## standing wall that edge is part of (the house's long walls are drawn as one piece). Kept in
## Game.flags["wall_paint"]: "edge:p" or "edge:n" (the face looking +z/+x, or -z/-x) -> a colour in
## PAINTS. "none" washes it back to the plaster or boards as built. Coins only, per 2 m of wall
## ("building" "paint"), nothing back. main._wall() reads it through paint_for().
##
## main.gd draws it all in _rebuild_house() through build_into(), so the walls, floors and roofs
## are the house's own (_wall, _plank_floor, _house_roof), cut down and lifted by the same rules.

const Data = preload("res://scripts/data.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Town = preload("res://scripts/town.gd")
const Planks = preload("res://scripts/planks.gd")
const HouseSkin = preload("res://scripts/house_skin.gd")

const STEP := 2 # metres between grid lines
const DOORWAY := 1.4 # metres across a doorway (her front door's is 1.4)
const KINDS := ["wall", "door", "hdoor", "slide", "window"]
const LABELS := {"wall": "Wall", "door": "Doorway", "hdoor": "Door", "slide": "Sliding door", "window": "Window", "stairs": "Stairs"}
## What the Walls list offers: the wall kinds, then the stairs (Alex, 2026-12-05: "building up without limit").
const WALL_TOOLS := ["wall", "door", "hdoor", "slide", "window", "stairs"]
## Levels (Alex, 2026-12-05, play-test note 5: "a 20+ floor skyscraper in theory"). Level 0 is the ground floor and
## every key written before levels existed. A wall on a higher level has "@L" on its key ("x,z,h@2"); every
## floor, paint face and paid record of it too. Each level stands FLOOR_H over the one below (walls 2.6 m, a 0.2 m slab).
const FLOOR_H := 2.8
const RUN := 3.0 # metres a flight of stairs climbs one FLOOR_H over; a metre of landing follows it in the second cell
const BLOCK_FROM := 0.7 # the flight is solid to walk through from here on (its foot is open)
const STAIR_STEPS := 16
const DIRS := [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)] # which way a flight climbs: +z, +x, -z, -x
const LG_CELL := 0.5 # the upper levels' own walking grids
const GAPS := {"door": DOORWAY, "hdoor": 1.2, "slide": 1.6} # metres across each kind's gap, its jambs inside (over 1.1, or no cell of the walking grid is free in it: walls block 0.2 m past their faces)
const DOOR_GLB := "res://assets/props/door_interior.glb" # origin at the foot of its hinge edge, slab along +X
const SLIDE_GLB := "res://assets/props/sliding_door.glb" # "frame" and "slide", glass named glass
const DOOR_W := 0.85 # the door model's width
const SLIDE_W := 1.8 # the sliding door model's width
const SplitHouse = preload("res://scripts/split_house.gd") # its drawn tiles and boards
const FLOORS := ["planks", "carpet_grey", "carpet_blue", "carpet_cream", "tile_beige", "tile_white", "tile_black", "wood_oak"]
const FLOOR_LABELS := {"planks": "Plank boards (as built)", "carpet_grey": "Grey carpet", "carpet_blue": "Blue carpet", "carpet_cream": "Cream carpet",
	"tile_beige": "Beige tile", "tile_white": "White tile", "tile_black": "Black tile", "wood_oak": "Oak boards"}
const FLOOR_Y := 0.035 # the top of a laid floor, just over the planks (0.02)
const PAINTS := ["none", "white", "cream", "butter", "sage", "sky", "blush", "terracotta", "charcoal"]
const PAINT_LABELS := {"none": "No paint (as built)", "white": "Chalk white", "cream": "Cream", "butter": "Butter yellow", "sage": "Sage green",
	"sky": "Sky blue", "blush": "Blush pink", "terracotta": "Terracotta", "charcoal": "Charcoal",
	"garish": "Garish lime"} # garish: a sore man's prank (partners.gd), not in PAINTS, so not in the picker

const PAINT_COLOURS := {"white": Color(0.97, 0.96, 0.93), "cream": Color(0.96, 0.9, 0.76), "butter": Color(0.98, 0.86, 0.52),
	"sage": Color(0.64, 0.75, 0.6), "sky": Color(0.6, 0.76, 0.9), "blush": Color(0.94, 0.71, 0.71), "terracotta": Color(0.8, 0.47, 0.34), "charcoal": Color(0.3, 0.31, 0.33),
	"garish": Color(0.66, 1.0, 0.08)}

var main
var tool := "" # "" (furniture), or a kind in KINDS: what a click in build mode lays
var doors: Array = [] # {"node", "part", "kind", "at": Vector2 (world), "rot0", "x0", "w", "open"}: _process() swings them
var hover := "" # the edge under the pointer
var hover_ok := false
var hover_note := ""
var rooms: Array = [] # {"cells": Array of Vector2i, "rects": Array of Rect2, "joined": bool, "plot": String}
var room_cells := {} # Vector2i -> index in rooms
var open_house := {} # house edges a joined room opens by itself (edge key -> true): only rooms from saves made before the door was her choice (Game.flags["legacy_doors"])
var shared_house := {} # every house edge a joined room shares (edge key -> true), doorway or not
var wall_nodes: Array = [] # Node3D per built edge (meta "edge", "kind"), for the world editor
var wall_rects: Array = [] # the ground each built wall stands on
var _ghost: MeshInstance3D
var _mats := {}
var floor_kind := "carpet_grey" # what the Floor tool lays
var hover_cells: Array = [] # the cells the Floor tool would lay (Vector2i)
var _floor_ghost: Node3D
var _floor_mats := {}
var _plot_root: Node3D
var paint_kind := "sage" # what the Paint tool puts on
var hover_paint: Array = [] # the face keys ("edge:p") the Paint tool would colour
var sel_level := 0 # the level the tools act on (the Level row in Build & Buy)
var stair_angle := 0 # which way the next flight of stairs climbs (ANGLES: eighths of a turn)
var _stairs_ghost: Node3D = null # the see-through flight that follows the pointer while the Stairs tool is up
var _last_g: Variant = null # where the pointer last was (hover_at), so a turn of the stairs shows at once
var hover_stairs := "" # the stairs the Take down tool is pointing at
var lv_cells := {} # level (1 and up) -> {Vector2i: room index}: the rooms her upper walls close
var lv_rooms := {} # level -> Array of {"cells", "rects"}
var upper_rects := {} # level -> Array of Rect2: the ground each upper wall stands on (filled by main._wall)
var upper_furn := {} # level -> Array of Rect2: her pieces standing on that level (main._rebuild_grid)
var max_level := 0 # the highest level with a wall or a flight of stairs
var _stairs: Array = [] # the flights, worked out from Game.flags["stairs"] (_parse_stairs)
var _level_nodes := {} # level -> Node3D under main.house_root
var _lg := {} # level -> AStarGrid2D on the walking grid of the level
var _lg_lo := Vector2.ZERO
var _lg_n := Vector2i.ZERO
var _view_t := 0.0
var _view_cap := 999


# --- the data ----------------------------------------------------------------------------------

static func econ() -> Dictionary:
	return Data.economy().get("building", {})


## Coins for a new wall of this kind (the wall and what's in it).
static func price(kind: String) -> int:
	return int(econ().get("wall", 80)) + int(opening_cost(kind)[0])


## [coins, wood] for the opening of a kind alone ([0, 0] for a plain wall).
static func opening_cost(kind: String) -> Array:
	var o: Dictionary = econ().get("openings", {}).get(kind, {})
	return [int(o.get("coins", 0)), int(o.get("wood", 0))]


## [coins, wood] for the wall alone.
static func wall_cost() -> Array:
	return [int(econ().get("wall", 80)), int(econ().get("wall_wood", 10))]


static func label(kind: String) -> String:
	return str(LABELS.get(kind, "Wall"))


static func new_house_fee() -> int:
	return int(econ().get("new_house_fee", 600))


static func plots() -> Array:
	return econ().get("plots", [])


static func plot_rect(p: Dictionary) -> Rect2:
	var r: Array = p["rect"]
	return Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))


static func plot_def(id: String) -> Dictionary:
	for p in plots():
		if str(p["id"]) == id:
			return p
	return {}


func owned() -> Array:
	return Game.flag("plots_owned", [])


func owns(id: String) -> bool:
	return owned().has(id)


func plot_price(p: Dictionary) -> int:
	return int(round(float(p["price"]) * (1.0 - 0.04 * Game.hearts("gary"))))


## Gary sells her a plot: it's cleared of trees and scrub (forage.gd hides them) and staked out.
func buy_plot(id: String) -> bool:
	var p := plot_def(id)
	if p.is_empty() or owns(id) or not Game.spend(plot_price(p)):
		return false
	var o: Array = owned().duplicate()
	o.append(id)
	Game.set_flag("plots_owned", o)
	refresh_world()
	return true


## Whether she owns a large plot ("large": true in "building" "plots"): room for a town of her own,
## which opens Build & Buy's town pieces from Act 2 (build_plus.gd town_open()).
func owns_large() -> bool:
	for id in owned():
		if plot_def(str(id)).get("large", false) == true:
			return true
	return false


## The large plot of hers a ground point is on ("" for none).
func large_plot_at(q: Vector2) -> String:
	var id := plot_at(q)
	return id if id != "" and plot_def(id).get("large", false) == true else ""


## The plot a ground point is on ("" for none of hers).
func plot_at(q: Vector2) -> String:
	for id in owned():
		var p := plot_def(str(id))
		if not p.is_empty() and plot_rect(p).has_point(q):
			return str(id)
	return ""


## Whether she may change the world at a spot in Build & Buy (build_plus.gd: buying and placing
## scenery and props, taking the world's own up, painting the ground): "" if she may, else why not.
## Hers are her farm, the plots she owns, and the open lands round them; never Maple Grove's town or
## Bretton Oaks, but for the inside of Marcus's house once she owns it (Alex, 2026-11-24).
func can_edit_at(at: Vector3) -> String:
	var q := Vector2(at.x, at.z)
	if plot_at(q) != "":
		return ""
	var sb = main.suburb
	if sb != null and sb.walk_in != null and sb.walk_in.in_footprint(sb.walk_in.local(at)):
		return "" if Game.flag("marcus_house_owned") == true else "That's Marcus's house, not yours."
	if Town.TOWN.has_point(q):
		return "Maple Grove's streets aren't yours to change."
	if sb != null and sb.clears(at):
		return "Bretton Oaks isn't yours to change."
	if main.LOT.has_point(q) or main.whole_map().has_point(q):
		return ""
	return "That's past the edge of the map."


## Scenery standing on a plot she owns is cleared (forage.apply hides it, like a felled tree).
func clears(at: Vector3) -> bool:
	return plot_at(Vector2(at.x, at.z)) != "" or (main.land != null and main.land.clears(at)) # and land from Steve (land.gd)


func edges() -> Dictionary:
	return Game.flag("built_walls", {})


func _set_edges(d: Dictionary) -> void:
	if d.is_empty():
		Game.flags.erase("built_walls")
	else:
		Game.set_flag("built_walls", d)


static func key(x: int, z: int, h: bool) -> String:
	return "%d,%d,%s" % [x, z, "h" if h else "v"]


## The level an edge key is on (0 for every key without "@L").
static func lvl(k: String) -> int:
	var i := k.find("@")
	return 0 if i < 0 else int(k.substr(i + 1))


## The key without its level: the edge on the ground grid.
static func base(k: String) -> String:
	var i := k.find("@")
	return k if i < 0 else k.substr(0, i)


## The same edge on level l.
static func lkey(k: String, l: int) -> String:
	var b := base(k)
	return b if l <= 0 else "%s@%d" % [b, l]


static func level_name(l: int) -> String:
	return "Ground floor" if l <= 0 else "Floor %d" % (l + 1)


## Her walls on one level (level 0: every key without a level).
func edges_at(l: int) -> Dictionary:
	var out := {}
	var all := edges()
	for k in all:
		if lvl(str(k)) == l:
			out[k] = all[k]
	return out


## Every wall she has above the ground.
func edges_above() -> Dictionary:
	var out := {}
	var all := edges()
	for k in all:
		if lvl(str(k)) > 0:
			out[k] = all[k]
	return out


## [Vector2 from, Vector2 to, bool horizontal]
static func ends(k: String) -> Array:
	var p := base(k).split(",")
	var x := float(p[0])
	var z := float(p[1])
	var h := p[2] == "h"
	return [Vector2(x, z), Vector2(x + STEP, z) if h else Vector2(x, z + STEP), h]


## The ground a wall on this edge stands on.
static func edge_rect(k: String, thick := 0.2) -> Rect2:
	var e := ends(k)
	var a: Vector2 = e[0]
	var b: Vector2 = e[1]
	return Rect2(minf(a.x, b.x) - thick * 0.5, minf(a.y, b.y) - thick * 0.5, absf(b.x - a.x) + thick, absf(b.y - a.y) + thick)


## The two cells either side of an edge: [north or west, south or east].
static func sides(k: String) -> Array:
	var p := base(k).split(",")
	var cx := int(p[0]) / STEP
	var cz := int(p[1]) / STEP
	if p[2] == "h":
		return [Vector2i(cx, cz - 1), Vector2i(cx, cz)]
	return [Vector2i(cx - 1, cz), Vector2i(cx, cz)]


static func cell_of(q: Vector2) -> Vector2i:
	return Vector2i(floori(q.x / STEP), floori(q.y / STEP))


static func cell_rect(c: Vector2i) -> Rect2:
	return Rect2(c.x * STEP, c.y * STEP, STEP, STEP)


## The four edges round a cell and the cell across each: [[edge, neighbour], ...].
static func around(c: Vector2i) -> Array:
	var x := c.x * STEP
	var z := c.y * STEP
	return [[key(x, z, true), c + Vector2i(0, -1)], [key(x, z + STEP, true), c + Vector2i(0, 1)],
		[key(x, z, false), c + Vector2i(-1, 0)], [key(x + STEP, z, false), c + Vector2i(1, 0)]]


# --- her house as edges ------------------------------------------------------------------------

## Nora's house's own walls on the grid: x 0..8, z from the back (main._zmin()) to the front (6).
## Her front door is the edge "8,2,v": it stays as it is.
func house_edges() -> Dictionary:
	var out := {}
	var z0: int = int(main._zmin())
	var w := int(main.HOUSE_W)
	var d := int(main.HOUSE_FRONT)
	for x in range(0, w, STEP):
		out[key(x, z0, true)] = "house"
		out[key(x, d, true)] = "house"
	for z in range(z0, d, STEP):
		out[key(0, z, false)] = "house"
		out[key(w, z, false)] = "house"
	return out


func house_cells() -> Dictionary:
	var out := {}
	for x in range(0, int(main.HOUSE_W) / STEP):
		for z in range(int(main._zmin()) / STEP, int(main.HOUSE_FRONT) / STEP):
			out[Vector2i(x, z)] = true
	return out


const FRONT_DOOR := "8,2,v"


## The stretches of each of the house's walls that a joined room shares, for main._rebuild_house:
## {"back": [[from, to], ...], "front": ..., "left": ..., "right": ...}, along x for back and front
## and along z for the sides. A doorway opens in the middle of each.
func house_spans() -> Dictionary:
	var out := {"back": [], "front": [], "left": [], "right": []}
	if shared_house.is_empty():
		return out
	var z0: int = int(main._zmin())
	var lines := {"back": [], "front": [], "left": [], "right": []}
	for k in shared_house:
		var p := str(k).split(",")
		var x := int(p[0])
		var z := int(p[1])
		if p[2] == "h":
			lines["back" if z == z0 else "front"].append([x, open_house.has(k)])
		else:
			lines["left" if x == 0 else "right"].append([z, open_house.has(k)])
	for side in lines:
		var ts: Array = lines[side]
		ts.sort_custom(func(a, b): return int(a[0]) < int(b[0]))
		var run: Array = []
		for t in ts:
			if not run.is_empty() and int(run[1]) == int(t[0]) and bool(run[2]) == bool(t[1]):
				run[1] = int(t[0]) + STEP
			else:
				if not run.is_empty():
					out[side].append(run)
				run = [int(t[0]), int(t[0]) + STEP, bool(t[1])]
		if not run.is_empty():
			out[side].append(run)
	return out


# --- rooms --------------------------------------------------------------------------------------

## Works out the rooms from the walls: every patch of cells shut in by walls (her own and the
## house's), outside the house. A room that shares a wall with the house joins it.
func compute() -> void:
	rooms.clear()
	room_cells.clear()
	open_house.clear()
	shared_house.clear()
	var built := edges_at(0)
	if built.is_empty():
		if not Game.flags.has("doors_v2"):
			Game.set_flag("doors_v2", 1) # rooms closed from now on get no doorway of their own: she chooses where the door goes
		Game.flags.erase("legacy_doors")
		Game.flags.erase("door_pending")
		_compute_levels()
		return
	var walls := house_edges()
	walls.merge(built, true)
	var hc := house_cells()
	var lo := Vector2i(1 << 20, 1 << 20)
	var hi := -lo
	for k in walls:
		for c in sides(k):
			lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
			hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	lo -= Vector2i.ONE
	hi += Vector2i.ONE
	# flood in from the border: whatever it can't reach is shut in
	var seen := {}
	var todo: Array = []
	for x in range(lo.x, hi.x + 1):
		todo.append(Vector2i(x, lo.y))
		todo.append(Vector2i(x, hi.y))
	for z in range(lo.y, hi.y + 1):
		todo.append(Vector2i(lo.x, z))
		todo.append(Vector2i(hi.x, z))
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if seen.has(c) or c.x < lo.x or c.y < lo.y or c.x > hi.x or c.y > hi.y:
			continue
		seen[c] = true
		for a in around(c):
			if not walls.has(a[0]) and not seen.has(a[1]):
				todo.append(a[1])
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			var c := Vector2i(x, z)
			if seen.has(c) or hc.has(c) or room_cells.has(c):
				continue
			# a room: the shut-in cells joined to this one, through anything but a wall or doorway
			var cells: Array = []
			var q: Array = [c]
			var idx := rooms.size()
			while not q.is_empty():
				var d: Vector2i = q.pop_back()
				if room_cells.has(d) or seen.has(d) or hc.has(d):
					continue
				room_cells[d] = idx
				cells.append(d)
				for a in around(d):
					if not walls.has(a[0]):
						q.append(a[1])
			var joined := false
			var shared: Array = []
			var low := cells[0] as Vector2i
			for d in cells:
				low = Vector2i(mini(low.x, d.x), mini(low.y, d.y))
				for a in around(d):
					if hc.has(a[1]) and str(a[0]) != FRONT_DOOR and str(walls.get(a[0], "")) == "house":
						shared_house[a[0]] = true
						shared.append(a[0])
						joined = true
			var centre := cell_rect(cells[0]).get_center()
			rooms.append({"cells": cells, "rects": _rects(cells), "joined": joined, "plot": plot_at(centre), "shared": shared, "key": "%d,%d" % [low.x, low.y]})
	_doors_after_compute()
	_compute_levels()


# --- the levels above the ground ---------------------------------------------------------------

func stairs() -> Dictionary:
	return Game.flag("stairs", {})


static func stair_key(l: int, c: Vector2i) -> String:
	return "%d:%d,%d" % [l, c.x, c.y]


static func stairs_cost() -> Array:
	var o: Dictionary = econ().get("stairs", {})
	return [int(o.get("coins", 240)), int(o.get("wood", 24))]


## The eight ways a flight can climb, 45 degrees apart: south (+z), south-east, east (+x), north-east, north (-z),
## north-west, west (-x), south-west. A flight put in before the diagonals (a record with only "d" 0 to 3) is angle d * 2.
const ANGLES := [Vector2(0, 1), Vector2(0.70710678, 0.70710678), Vector2(1, 0), Vector2(0.70710678, -0.70710678),
	Vector2(0, -1), Vector2(-0.70710678, -0.70710678), Vector2(-1, 0), Vector2(-0.70710678, 0.70710678)]
const ANGLE_NAMES := ["south", "south-east", "east", "north-east", "north", "north-west", "west", "south-west"]
const STAIR_W := 1.0 # metres across a flight (Alex, 2026-12-05: half what it was)
const STAIR_ROW := 0.2 # a slanted flight's hole and its solid part are cut in rows this deep (the grids are square)


## The angle step a flight record was put in at.
static func angle_of(rec: Dictionary) -> int:
	return posmod(int(rec["a"]) if rec.has("a") else int(rec.get("d", 0)) * 2, 8)


## A flight's geometry in the ground plane: the cell it starts in and the way it climbs (a: 0 to 7, ANGLES).
## A flight that climbs along the grid starts at the middle of its cell's near edge and takes that cell and the
## next; a slanted one starts at the middle of its cell. "poly" is its oriented footprint, "flight" the box round
## it, "strips" a cover of it in axis-aligned rectangles (exactly the box when it climbs along the grid; what the
## floor above is cut by and nobody walks through), "bstrips" the same for its solid part.
static func flight_geo(l: int, c: Vector2i, a: int) -> Dictionary:
	a = posmod(a, 8)
	var v: Vector2 = ANGLES[a]
	var cr := cell_rect(c)
	var start := cr.get_center()
	if a % 2 == 0:
		match a:
			0: start = Vector2(cr.position.x + 1.0, cr.position.y)
			2: start = Vector2(cr.position.x, cr.position.y + 1.0)
			4: start = Vector2(cr.position.x + 1.0, cr.end.y)
			_: start = Vector2(cr.end.x, cr.position.y + 1.0)
	var side := Vector2(-v.y, v.x) * (STAIR_W * 0.5)
	var poly := PackedVector2Array([start - side, start + side, start + side + v * RUN, start - side + v * RUN])
	var bpoly := PackedVector2Array([start - side + v * BLOCK_FROM, start + side + v * BLOCK_FROM, start + side + v * RUN, start - side + v * RUN])
	var cells: Array = []
	var bb := _bounds(poly)
	for x in range(floori(bb.position.x / STEP), ceili(bb.end.x / STEP)):
		for z in range(floori(bb.position.y / STEP), ceili(bb.end.y / STEP)):
			if _poly_hits_rect(poly, cell_rect(Vector2i(x, z)).grow(-0.02)):
				cells.append(Vector2i(x, z))
	var hit := Geometry2D.offset_polygon(poly, 0.45)
	return {"l": l, "c": c, "a": a, "v": v, "start": start, "poly": poly, "flight": bb, "strips": _cover(poly, a), "bstrips": _cover(bpoly, a),
		"hit": hit[0] if not hit.is_empty() else poly, "cells": cells,
		"foot": start + v * 0.35, "top": start + v * (RUN - 0.2), "land": start + v * (RUN + 0.5), "key": stair_key(l, c),
		"ap": [start + v * 0.6 + side * 1.8, start + v * 0.6 - side * 1.8]} # the foot is stepped on from either side


static func _bounds(poly: PackedVector2Array) -> Rect2:
	var r := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		r = r.expand(p)
	return r


static func _poly_hits_rect(poly: PackedVector2Array, r: Rect2) -> bool:
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return false
	var rp := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	return not Geometry2D.intersect_polygons(poly, rp).is_empty()


## A polygon as axis-aligned rectangles that cover it: itself when the flight runs along the grid, else rows.
static func _cover(poly: PackedVector2Array, a: int) -> Array:
	var bb := _bounds(poly)
	if a % 2 == 0:
		return [bb]
	var out: Array = []
	var y := bb.position.y
	while y < bb.end.y - 0.001:
		var h := minf(STAIR_ROW, bb.end.y - y)
		var rp := PackedVector2Array([Vector2(bb.position.x, y), Vector2(bb.end.x, y), Vector2(bb.end.x, y + h), Vector2(bb.position.x, y + h)])
		var pieces := Geometry2D.intersect_polygons(poly, rp)
		if not pieces.is_empty():
			var rb := _bounds(pieces[0])
			for i in range(1, pieces.size()):
				for p in pieces[i]:
					rb = rb.expand(p)
			out.append(Rect2(rb.position, Vector2(maxf(rb.size.x, 0.01), h)))
		y += h
	return out


## Whether the ground point q lies on a flight.
static func in_flight(s: Dictionary, q: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(q, s["poly"])


static func _in_any(rects: Array, q: Vector2) -> bool:
	for r in rects:
		if (r as Rect2).has_point(q):
			return true
	return false


func _parse_stairs() -> void:
	_stairs.clear()
	var all := stairs()
	for k in all:
		var p := str(k).split(":")
		var cp := p[1].split(",")
		var rec: Dictionary = all[k]
		_stairs.append(flight_geo(int(p[0]), Vector2i(int(cp[0]), int(cp[1])), angle_of(rec)))


## The cells a wall of level l can stand over, or a flight start in: the rooms (and her house) one level down.
func _support(l: int) -> Dictionary:
	if l <= 0:
		var out := house_cells()
		for c in room_cells:
			out[c] = true
		return out
	return lv_cells.get(l, {})


## The rooms her walls close on each level above the ground (no house walls up there).
func _compute_levels() -> void:
	lv_cells.clear()
	lv_rooms.clear()
	_parse_stairs()
	max_level = 0
	var by_level := {}
	for k in edges_above():
		var l := lvl(str(k))
		if not by_level.has(l):
			by_level[l] = {}
		by_level[l][base(str(k))] = true
		max_level = maxi(max_level, l)
	for s in _stairs:
		max_level = maxi(max_level, int(s["l"]))
	for l in by_level:
		var groups := _enclosed(by_level[l])
		var cells_of := {}
		var rl: Array = []
		for g in groups:
			var idx := rl.size()
			for c in g:
				cells_of[c] = idx
			rl.append({"cells": g, "rects": _rects(g)})
		lv_cells[l] = cells_of
		lv_rooms[l] = rl


## The groups of cells shut in by a set of base edge keys, not counting the house.
func _enclosed(walls: Dictionary) -> Array:
	var lo := Vector2i(1 << 20, 1 << 20)
	var hi := -lo
	for k in walls:
		for c in sides(k):
			lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
			hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	lo -= Vector2i.ONE
	hi += Vector2i.ONE
	var seen := {}
	var todo: Array = []
	for x in range(lo.x, hi.x + 1):
		todo.append(Vector2i(x, lo.y))
		todo.append(Vector2i(x, hi.y))
	for z in range(lo.y, hi.y + 1):
		todo.append(Vector2i(lo.x, z))
		todo.append(Vector2i(hi.x, z))
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if seen.has(c) or c.x < lo.x or c.y < lo.y or c.x > hi.x or c.y > hi.y:
			continue
		seen[c] = true
		for a in around(c):
			if not walls.has(a[0]) and not seen.has(a[1]):
				todo.append(a[1])
	var out: Array = []
	var done := {}
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			var c0 := Vector2i(x, z)
			if seen.has(c0) or done.has(c0):
				continue
			var cells: Array = []
			var q: Array = [c0]
			while not q.is_empty():
				var d: Vector2i = q.pop_back()
				if done.has(d) or seen.has(d):
					continue
				done[d] = true
				cells.append(d)
				for a in around(d):
					if not walls.has(a[0]):
						q.append(a[1])
			out.append(cells)
	return out


## Which joined rooms open to the house by themselves, and which still wait for her to choose a door.
## A save made before the door was her choice keeps the doorways it had (Game.flags["legacy_doors"],
## taken from the rooms standing when it first loads); every room closed after that has none until
## she puts a door in one of its walls (the first is free: Game.flags["door_pending"], room key -> true).
func _doors_after_compute() -> void:
	if not Game.flags.has("doors_v2"):
		Game.set_flag("doors_v2", 1)
		if not shared_house.is_empty():
			Game.set_flag("legacy_doors", shared_house.duplicate())
	var legacy: Dictionary = Game.flag("legacy_doors", {})
	if not legacy.is_empty():
		var keep := {}
		for k in legacy:
			if shared_house.has(k):
				keep[k] = true
				open_house[k] = true
		if keep.size() != legacy.size():
			if keep.is_empty():
				Game.flags.erase("legacy_doors")
			else:
				Game.set_flag("legacy_doors", keep)
	var pend: Dictionary = Game.flag("door_pending", {})
	if not pend.is_empty():
		var kept := {}
		for rm in rooms:
			if pend.has(rm["key"]) and bool(rm["joined"]) and not room_has_door(rm):
				kept[rm["key"]] = true
		if kept.size() != pend.size():
			if kept.is_empty():
				Game.flags.erase("door_pending")
			else:
				Game.set_flag("door_pending", kept)


## Whether any wall of the room has a doorway, door or sliding doors in it (or a legacy opening to the house).
func room_has_door(rm: Dictionary) -> bool:
	for c in rm["cells"]:
		for a in around(c):
			var k := str(a[0])
			if GAPS.has(str(edges().get(k, ""))) or GAPS.has(str(house_openings().get(k, ""))) or open_house.has(k) or (shared_house.has(k) and house_gone().has(k)):
				return true
	return false


## The key of the new room (waiting for its door) that a door of `kind` on edge k would be the first of, or "".
func free_door_room(k: String, kind: String) -> String:
	if not GAPS.has(kind) or lvl(k) > 0:
		return ""
	var pend: Dictionary = Game.flag("door_pending", {})
	if pend.is_empty():
		return ""
	for s in sides(k):
		if room_cells.has(s):
			var rm: Dictionary = rooms[int(room_cells[s])]
			if pend.has(rm["key"]):
				return str(rm["key"])
	return ""


## Which sides of a roof over `rr` lie against the house or a room: {"xn", "xp", "zn", "zp": true}.
## Its eaves are cut off there (main._house_roof), or they would hang into the next roof's rooms.
func roof_trim(rr: Rect2) -> Dictionary:
	var out := {}
	var hc := house_cells()
	var x0 := roundi(rr.position.x / STEP)
	var x1 := x0 + roundi(rr.size.x / STEP)
	var z0 := roundi(rr.position.y / STEP)
	var z1 := z0 + roundi(rr.size.y / STEP)
	for z in range(z0, z1):
		for pair in [["xn", Vector2i(x0 - 1, z)], ["xp", Vector2i(x1, z)]]:
			if hc.has(pair[1]) or room_cells.has(pair[1]):
				out[pair[0]] = true
	for x in range(x0, x1):
		for pair in [["zn", Vector2i(x, z0 - 1)], ["zp", Vector2i(x, z1)]]:
			if hc.has(pair[1]) or room_cells.has(pair[1]):
				out[pair[0]] = true
	return out


## The same for the house's own roof: the sides a room she built stands against.
func house_roof_trim() -> Dictionary:
	var out := {}
	var hc := house_cells()
	for c in room_cells:
		if hc.has(c + Vector2i(1, 0)):
			out["xn"] = true
		if hc.has(c + Vector2i(-1, 0)):
			out["xp"] = true
		if hc.has(c + Vector2i(0, 1)):
			out["zn"] = true
		if hc.has(c + Vector2i(0, -1)):
			out["zp"] = true
	return out


## Cells as a few rectangles (in metres): rows of cells, then rows stacked where they match.
static func _rects(cells: Array) -> Array:
	var have := {}
	for c in cells:
		have[c] = true
	var used := {}
	var out: Array = []
	var sorted := cells.duplicate()
	sorted.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
	for c in sorted:
		if used.has(c):
			continue
		var w := 1
		while have.has(c + Vector2i(w, 0)) and not used.has(c + Vector2i(w, 0)):
			w += 1
		var h := 1
		while true:
			var ok := true
			for i in w:
				var n: Vector2i = c + Vector2i(i, h)
				if not have.has(n) or used.has(n):
					ok = false
					break
			if not ok:
				break
			h += 1
		for i in w:
			for j in h:
				used[c + Vector2i(i, j)] = true
		out.append(Rect2(c.x * STEP, c.y * STEP, w * STEP, h * STEP))
	return out


## Whether a ground point is inside one of the rooms she built.
func indoors(q: Vector2) -> bool:
	return room_cells.has(cell_of(q))


## Whether a footprint sits wholly inside one room she built, clear of its walls.
func encloses(r: Rect2) -> bool:
	if room_cells.is_empty():
		return false
	var room := -1
	for p in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var c := cell_of(p)
		if not room_cells.has(c) or (room >= 0 and int(room_cells[c]) != room):
			return false
		room = int(room_cells[c])
	for w in wall_rects:
		if (w as Rect2).intersects(r):
			return false
	return true


## Whether a footprint outdoors would run into what she built (a room or a wall).
func blocks(r: Rect2) -> bool:
	for w in wall_rects:
		if (w as Rect2).intersects(r):
			return true
	for room in rooms:
		for rr in room["rects"]:
			if (rr as Rect2).intersects(r):
				return true
	return false


# --- drawing -------------------------------------------------------------------------------------

## Builds the walls, and each room's floor and roof, under main.house_root (called from
## main._rebuild_house after the house's own walls).
func build_into() -> void:
	wall_nodes.clear()
	wall_rects.clear()
	upper_rects.clear()
	_level_nodes.clear()
	var built := edges()
	for k in built:
		_build_wall(str(k), str(built[k]))
	for i in rooms.size():
		var room: Dictionary = rooms[i]
		var group := "house" if room["joined"] else "room%d" % i
		var top := _top_cells(0, room["cells"])
		var roof_rects: Array = room["rects"] if top.size() == (room["cells"] as Array).size() else _rects(top) # a room with floors over it keeps no roof there
		for r in room["rects"]:
			var rr := r as Rect2
			Catalog.box(main.house_root, Vector3(rr.size.x + 0.3, 0.1, rr.size.y + 0.3), Vector3(rr.get_center().x, -0.04, rr.get_center().y), Catalog.STONE)
			main._plank_floor(rr, 11 + i * 7 + int(rr.position.x * 3.0 + rr.position.y), "house")
		for r in roof_rects:
			var rr := r as Rect2
			main._house_roof(rr, rr.size.y >= rr.size.x, group, roof_trim(rr))
	_build_upper()
	_draw_floors()
	_draw_stairs()
	_draw_plots()
	_build_level_grids()
	_view_cap = -1
	apply_level_view()
	_refresh_level_ui()


## The cells of a level's room with nothing built over them.
func _top_cells(l: int, cells: Array) -> Array:
	var up: Dictionary = lv_cells.get(l + 1, {})
	if up.is_empty():
		return cells
	return cells.filter(func(c): return not up.has(c))


## Whether floors above her house hide its own gable roof (main._rebuild_house then roofs the rest by pieces).
func house_covered() -> bool:
	var up: Dictionary = lv_cells.get(1, {})
	if up.is_empty():
		return false
	for c in house_cells():
		if up.has(c):
			return true
	return false


## The roofs the house still gets when floors stand over part of it.
func house_roof_rects() -> Array:
	var up: Dictionary = lv_cells.get(1, {})
	var cells: Array = []
	for c in house_cells():
		if not up.has(c):
			cells.append(c)
	return _rects(cells) if not cells.is_empty() else []


func _level_root(l: int) -> Node3D:
	if l <= 0:
		return main.house_root
	if not _level_nodes.has(l) or not is_instance_valid(_level_nodes[l]):
		var n := Node3D.new()
		n.name = "Level%d" % l
		main.house_root.add_child(n)
		_level_nodes[l] = n
	return _level_nodes[l]


## The slab each upper room stands on (with the stairwell cut out of it), its plank floor and the roof over
## whatever has nothing built above it.
func _build_upper() -> void:
	var ls: Array = lv_cells.keys()
	ls.sort()
	for l in ls:
		var root := _level_root(l)
		var y: float = l * FLOOR_H
		var holes: Array = []
		for s in _stairs:
			if int(s["l"]) == l - 1:
				holes.append_array(s["strips"])
		var rl: Array = lv_rooms[l]
		for i in rl.size():
			var room: Dictionary = rl[i]
			for r in room["rects"]:
				var pieces: Array = [(r as Rect2).grow(0.1)]
				for hole in holes:
					pieces = Planks._cut(pieces, hole)
				for pr in pieces:
					var q := pr as Rect2
					if q.size.x < 0.05 or q.size.y < 0.05:
						continue
					HouseSkin.on(Catalog.box(root, Vector3(q.size.x, 0.2, q.size.y), Vector3(q.get_center().x, y - 0.1, q.get_center().y), Color(0.9, 0.87, 0.8)), "plaster")
					Planks.lay(root, "floor", Vector3(q.position.x, y + 0.005, q.position.y), Vector3(1, 0, 0), Vector3(0, 0, 1), q.size, Vector3.UP, [], 31 + l * 5 + i, "house")
			var top := _top_cells(l, room["cells"])
			if top.is_empty():
				continue
			var roof_rects: Array = room["rects"] if top.size() == (room["cells"] as Array).size() else _rects(top)
			main.build_level = l
			main._lift = y
			for r in roof_rects:
				var rr := r as Rect2
				var node: Node3D = main._house_roof(rr, rr.size.y >= rr.size.x, "up%d_%d" % [l, i], _roof_trim_up(rr, l))
				node.reparent(root, true)
			main.build_level = 0
			main._lift = 0.0


## The sides of an upper roof that lie against another room on the same level (eaves cut off there).
func _roof_trim_up(rr: Rect2, l: int) -> Dictionary:
	var out := {}
	var cells: Dictionary = lv_cells.get(l, {})
	var x0 := roundi(rr.position.x / STEP)
	var x1 := x0 + roundi(rr.size.x / STEP)
	var z0 := roundi(rr.position.y / STEP)
	var z1 := z0 + roundi(rr.size.y / STEP)
	for z in range(z0, z1):
		for pair in [["xn", Vector2i(x0 - 1, z)], ["xp", Vector2i(x1, z)]]:
			if cells.has(pair[1]):
				out[pair[0]] = true
	for x in range(x0, x1):
		for pair in [["zn", Vector2i(x, z0 - 1)], ["zp", Vector2i(x, z1)]]:
			if cells.has(pair[1]):
				out[pair[0]] = true
	return out


func _build_wall(k: String, kind: String) -> void:
	var l := lvl(k)
	var e := ends(k)
	var a: Vector2 = e[0]
	var b: Vector2 = e[1]
	var h: bool = e[2]
	var s := sides(k)
	var cells: Dictionary = room_cells if l == 0 else lv_cells.get(l, {})
	var in0 := cells.has(s[0])
	var in1 := cells.has(s[1])
	var across := Vector3(0, 0, 1) if h else Vector3(1, 0, 0)
	var normal := -across if (in1 and not in0) else across # out of the room
	var divider := in0 and in1
	var mid := (a + b) * 0.5
	var node := Node3D.new()
	node.name = "BuiltWall"
	node.position = Vector3(mid.x, 0, mid.y)
	node.set_meta("edge", k)
	node.set_meta("kind", kind)
	node.set_meta("level", l)
	_level_root(l).add_child(node)
	if l == 0:
		wall_nodes.append(node)
	# an outside wall of a room gets a window on every other grid step, like the house's
	var wins: Array = []
	if kind == "wall" and (in0 != in1) and posmod(int(a.x + a.y) / STEP, 2) == 0:
		wins.append(mid.x if h else mid.y)
	main.build_level = l
	main._lift = l * FLOOR_H
	main._edge_piece(a, b, normal, kind, wins, divider, node)
	main.build_level = 0
	main._lift = 0.0
	if l == 0:
		wall_rects.append(edge_rect(k))


# --- stairs: drawing ---------------------------------------------------------------------------

## Every flight: sixteen solid steps rising FLOOR_H over RUN metres, standing in the level it starts on.
func _draw_stairs() -> void:
	for s in _stairs:
		var l := int(s["l"])
		var root := _level_root(l)
		var node := Node3D.new()
		node.name = "Stairs"
		var st: Vector2 = s["start"]
		var v: Vector2 = s["v"]
		node.position = Vector3(st.x, l * FLOOR_H, st.y)
		node.rotation.y = atan2(v.x, v.y)
		root.add_child(node)
		_stair_steps(node, false)
		_stair_guard(s)


## The steps of a flight in its own space (it climbs along +z from the origin, STAIR_W across). The placing ghost is
## plain boxes for a see-through material to be laid over; a real flight is StairParts' plank treads, side boards,
## newels, balusters and sloped handrails (Alex, 2026-12-06), five meshes in all.
func _stair_steps(node: Node3D, ghost: bool) -> void:
	var tread := RUN / STAIR_STEPS
	var rise := FLOOR_H / STAIR_STEPS
	if ghost:
		for i in STAIR_STEPS:
			var hgt := rise * (i + 1)
			Catalog.box(node, Vector3(STAIR_W - 0.06, hgt, tread + 0.01), Vector3(0, hgt * 0.5, (i + 0.5) * tread), Catalog.WOOD)
		return
	var parts := StairParts.new(STAIR_STEPS, RUN, FLOOR_H, STAIR_W)
	parts.build(node)
	node.set_meta("parts", parts.parts)


## The guard round a flight's stairwell on the floor above it, when that floor stands there: a rail either side and
## one across the far end, so nobody walks into the hole from the side.
func _stair_guard(s: Dictionary) -> void:
	var l := int(s["l"]) + 1
	var cells: Dictionary = lv_cells.get(l, {})
	if cells.is_empty():
		return
	var st: Vector2 = s["start"]
	var v: Vector2 = s["v"]
	var side := Vector2(-v.y, v.x)
	var need := [st + v * (RUN + 0.5), st + v * 1.5 + side * 0.9, st + v * 1.5 - side * 0.9]
	for q in need:
		if not cells.has(Vector2i(floori((q as Vector2).x / STEP), floori((q as Vector2).y / STEP))):
			return
	var q0 := st - v * 0.4 # behind the flight's far end: a rail across only where there is floor to stand it on
	var closed := not cells.has(Vector2i(floori(q0.x / STEP), floori(q0.y / STEP)))
	var node := Node3D.new()
	node.name = "StairGuard"
	node.position = Vector3(st.x, l * FLOOR_H, st.y)
	node.rotation.y = atan2(v.x, v.y)
	_level_root(l).add_child(node)
	var parts := StairParts.new(STAIR_STEPS, RUN, FLOOR_H, STAIR_W)
	parts.build_guard(node, not closed)
	node.set_meta("parts", parts.parts)


## The solid part of every flight that starts on level l (nobody walks through the steps).
func stair_blocks(l: int) -> Array:
	var out: Array = []
	for s in _stairs:
		if int(s["l"]) == l:
			out.append_array(s["bstrips"])
	return out


# --- stairs: placing -----------------------------------------------------------------------------

## Whether a flight of stairs can start in cell c on level l and climb at angle step a (0 to 7, ANGLES):
## {"ok", "why", "key", "geo"}.
func check_stairs(c: Vector2i, a: int, l: int) -> Dictionary:
	var geo := flight_geo(l, c, a)
	var out := {"ok": false, "why": "", "key": str(geo["key"]), "geo": geo}
	var sup := _support(l)
	for cc in geo["cells"]:
		if not sup.has(cc):
			out["why"] = "Stairs go inside a room: a flight is 1 m wide and 3 m long." if l == 0 else "Stairs go inside a room of this floor: a flight is 1 m wide and 3 m long."
			return out
	if stairs().has(out["key"]):
		out["why"] = "There are stairs there already."
		return out
	for s in _stairs:
		var sl := int(s["l"])
		if sl != l and sl != l - 1:
			continue
		for cc in s["cells"]:
			if (geo["cells"] as Array).has(cc):
				out["why"] = "That's where another flight comes through." if sl == l - 1 else "That's where another flight starts."
				return out
	if _walls_cross(l, geo["poly"]):
		out["why"] = "A wall is in the way of the flight."
		return out
	if l == 0:
		for f in main.furniture:
			if not f.is_flat() and _poly_hits_rect(geo["poly"], f.footprint().grow(0.1)):
				out["why"] = "Move the %s out of the way first." % f.display_name()
				return out
	out["ok"] = true
	return out


## Whether a wall of level l runs through a flight's footprint (shrunk a little: the rail's width).
func _walls_cross(l: int, poly: PackedVector2Array) -> bool:
	var inner := Geometry2D.offset_polygon(poly, -0.15)
	var p: PackedVector2Array = inner[0] if not inner.is_empty() else poly
	for k in edges_at(l):
		if _poly_hits_rect(p, edge_rect(base(str(k))).grow(-0.01)):
			return true
	return false


## Stairs in the level l cell under q, or "".
func stair_key_at(q: Vector2, l: int) -> String:
	for s in _stairs:
		if int(s["l"]) != l:
			continue
		if Geometry2D.is_point_in_polygon(q, s["hit"]):
			return str(s["key"])
	return ""


func place_stairs(c: Vector2i, a: int) -> bool:
	var before := _snap()
	var ok: bool = _place_stairs(c, a)
	if ok:
		_record(before, "stairs")
	return ok


func _place_stairs(c: Vector2i, a: int) -> bool:
	var chk := check_stairs(c, a, sel_level)
	if not chk["ok"]:
		main.hud.show_toast(str(chk["why"]))
		return false
	var paid := _pay({"stairs": stairs_cost()}, 0)
	if paid.is_empty():
		return false
	var all: Dictionary = stairs().duplicate(true)
	all[str(chk["key"])] = {"a": posmod(a, 8), "paid": paid["stairs"]}
	Game.set_flag("stairs", all)
	refresh_world()
	_refresh_level_ui()
	main.hud.show_toast("Stairs up to %s (%s). Build its walls from the Level row." % [level_name(sel_level + 1), _paid_text(paid, 0)])
	return true


func remove_stairs(key: String) -> bool:
	var before := _snap()
	var ok: bool = _remove_stairs(key)
	if ok:
		_record(before, "remove_stairs")
	return ok


func _remove_stairs(key: String) -> bool:
	var all: Dictionary = stairs().duplicate(true)
	if not all.has(key):
		return false
	var back := _refund(all[key].get("paid", stairs_cost()))
	all.erase(key)
	if all.is_empty():
		Game.flags.erase("stairs")
	else:
		Game.set_flag("stairs", all)
	refresh_world()
	_refresh_level_ui()
	main.hud.show_toast("Took the stairs out (%s back)." % _back_text(back))
	return true


# --- levels: what's shown, which one the tools use --------------------------------------------

## The highest level the Level row may select: one above the highest flight, or the highest wall.
func top_selectable() -> int:
	var top := max_level
	for s in _stairs:
		top = maxi(top, int(s["l"]) + 1)
	return top


func step_level(d: int) -> void:
	var to := clampi(sel_level + d, 0, top_selectable())
	set_level(to)


func set_level(l: int) -> void:
	sel_level = clampi(l, 0, top_selectable())
	hover = ""
	hover_cells = []
	hover_paint = []
	hover_stairs = ""
	_hide_stairs_ghost()
	if _ghost != null:
		_ghost.visible = false
	if _floor_ghost != null:
		_floor_ghost.visible = false
	_view_cap = -1
	apply_level_view()
	_refresh_level_ui()


func _refresh_level_ui() -> void:
	sel_level = clampi(sel_level, 0, top_selectable())
	if main != null and main.hud != null:
		main.hud.set_level_text(level_name(sel_level), sel_level > 0, sel_level < top_selectable())


## The highest level that stays shown: the one being built on in Build & Buy, else the one she is
## on while she's inside a room of a taller building (from above), else all of them.
func level_cap() -> int:
	if max_level <= 0 and _stairs.is_empty():
		return 999
	if main.mode == main.Mode.BUILD:
		return sel_level
	if main.fps != null and main.fps.active:
		return 999
	var l := level_at(main.player.position)
	var q := Vector2(main.player.position.x, main.player.position.z)
	if l >= top_selectable() and _flight_under(main.player.position).is_empty():
		return 999
	var inside := room_cells.has(cell_of(q)) or house_cells().has(cell_of(q)) if l == 0 else (lv_cells.get(l, {}) as Dictionary).has(cell_of(q))
	return l if inside else 999


func apply_level_view() -> void:
	var cap := level_cap()
	if cap == _view_cap:
		return
	_view_cap = cap
	for l in _level_nodes:
		if is_instance_valid(_level_nodes[l]):
			(_level_nodes[l] as Node3D).visible = int(l) <= cap
	_show_furniture(cap)


## Her pieces on a floor above the one in view hide with it (the others are never touched).
func _show_furniture(cap: int) -> void:
	for f in main.furniture:
		if is_instance_valid(f) and f.lv() > 0:
			var up_here: bool = f.lv() <= cap
			(f as Node3D).visible = up_here
			if f.body != null:
				f.body.collision_layer = 2 if up_here else 0 # a hidden floor's pieces take no clicks


## main._rebuild_grid hands over where her pieces stand on each upper level: they block that level's own
## walking grid (walk_ok), which is made again when they changed.
func set_upper_furniture(by_level: Dictionary) -> void:
	var same := by_level.size() == upper_furn.size()
	if same:
		for l in by_level:
			if not upper_furn.has(l) or str(upper_furn[l]) != str(by_level[l]):
				same = false
				break
	if not same:
		upper_furn = by_level
		_build_level_grids()
	_view_cap = -1
	apply_level_view()


## Whether a walker at p (on an upper floor) is inside one of her rooms of that level.
func indoors_up(p: Vector3) -> bool:
	var l := level_of(p.y)
	return l > 0 and (lv_cells.get(l, {}) as Dictionary).has(cell_of(Vector2(p.x, p.z)))


# --- walking up and down ---------------------------------------------------------------------------

static func level_of(y: float) -> int:
	return maxi(0, roundi(y / FLOOR_H))


## The level a walker at p stands on: its height's, if there's a room of that level under it.
func level_at(p: Vector3) -> int:
	var l := level_of(p.y)
	if l <= 0:
		return 0
	if (lv_cells.get(l, {}) as Dictionary).has(cell_of(Vector2(p.x, p.z))) or not _flight_under(p).is_empty():
		return l
	return 0


static func flight_y(s: Dictionary, q: Vector2) -> float:
	var t := clampf((q - (s["start"] as Vector2)).dot(s["v"] as Vector2), 0.0, RUN)
	return int(s["l"]) * FLOOR_H + FLOOR_H * t / RUN


## The flight a walker at p is partway up (its height near the flight's there, and not on a floor), or {}.
func _flight_under(p: Vector3) -> Dictionary:
	var q := Vector2(p.x, p.z)
	var best := {}
	var bd := 0.7
	for s in _stairs:
		if in_flight(s, q):
			var d := absf(flight_y(s, q) - p.y)
			if d < bd:
				bd = d
				best = s
	return best


## SplitHouse.follow's hook (split_house.gd floors): the height of the floor under p for someone who stood
## at `prev` last frame, or null for the ground (other rules decide there).
func floor_hook(p: Vector3, prev: float) -> Variant:
	if _stairs.is_empty():
		return null
	var q := Vector2(p.x, p.z)
	var fl := _flight_under(Vector3(p.x, prev, p.z))
	if not fl.is_empty():
		return flight_y(fl, q)
	var l := level_of(prev)
	if l <= 0:
		return null
	if (lv_cells.get(l, {}) as Dictionary).has(cell_of(q)):
		return l * FLOOR_H
	return null


## Whether level l's floor can be stood on at q (inside a room of the level, off its walls and its stairwell and
## clear of the steps).
func walk_ok(l: int, q: Vector2, r := 0.2, furn := true) -> bool:
	if l <= 0:
		return true
	if not (lv_cells.get(l, {}) as Dictionary).has(cell_of(q)):
		return false
	for w in upper_rects.get(l, []):
		if (w as Rect2).grow(r).has_point(q):
			return false
	for fr in upper_furn.get(l, []) if furn else []:
		if (fr as Rect2).grow(r).has_point(q):
			return false
	for s in _stairs:
		var sl := int(s["l"])
		if sl == l - 1 and _in_any(s["strips"], q):
			return false
		if sl == l and _in_any(s["bstrips"], q):
			return false
	return true


## First person's steer_ok on the upper levels: null where the ground's own walking grid decides.
func steer_ok(from: Vector3, p: Vector3) -> Variant:
	if _stairs.is_empty() and max_level <= 0:
		return null
	var q := Vector2(p.x, p.z)
	var l := level_of(from.y)
	var between := absf(from.y - l * FLOOR_H) > 0.2
	for s in _stairs:
		if in_flight(s, q):
			var dy := flight_y(s, q) - from.y
			if (absf(dy) < 0.7) if between else (dy > -0.4 and dy < 0.7):
				return true # onto the foot of a flight from the side, along it, off its top
	if between:
		# partway up one of HER flights: only along it. Anyone else off the ground (Marcus's stairs, the café's
		# loft, a hill) isn't ours: the ground's own rules decide (first person froze on Marcus's flights, 2026-12-06)
		return false if not _flight_under(from).is_empty() else null
	if l <= 0 or level_at(from) != l:
		return null
	return walk_ok(l, q)


## Where a click lands while she's on an upper level: that level's floor. null when she isn't on one.
func level_pick(who: Vector3, from: Vector3, dir: Vector3) -> Variant:
	var l := level_at(who)
	if l <= 0 or absf(who.y - l * FLOOR_H) > 0.2:
		return null
	var hit: Variant = Plane(Vector3.UP, l * FLOOR_H).intersects_ray(from, dir)
	if hit == null:
		return null
	var h: Vector3 = hit
	if not walk_ok(l, Vector2(h.x, h.z), 0.0) and not (lv_cells.get(l, {}) as Dictionary).has(cell_of(Vector2(h.x, h.z))):
		return null
	return h


func _build_level_grids() -> void:
	_lg.clear()
	if lv_cells.is_empty():
		return
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for l in lv_cells:
		for c in lv_cells[l]:
			var r := cell_rect(c)
			lo = Vector2(minf(lo.x, r.position.x), minf(lo.y, r.position.y))
			hi = Vector2(maxf(hi.x, r.end.x), maxf(hi.y, r.end.y))
	if lo.x > 1e8:
		return # no level has a cell yet (a first wall that closes nothing)
	_lg_lo = lo - Vector2(1, 1)
	_lg_n = Vector2i(ceili((hi.x - lo.x + 2.0) / LG_CELL), ceili((hi.y - lo.y + 2.0) / LG_CELL))
	for l in lv_cells:
		if (lv_cells[l] as Dictionary).is_empty():
			continue
		var g := AStarGrid2D.new()
		g.region = Rect2i(Vector2i.ZERO, _lg_n)
		g.cell_size = Vector2(LG_CELL, LG_CELL)
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.update()
		for x in _lg_n.x:
			for y in _lg_n.y:
				g.set_point_solid(Vector2i(x, y), not walk_ok(int(l), _lg_center(Vector2i(x, y))))
		_lg[l] = g


func _lg_center(c: Vector2i) -> Vector2:
	return _lg_lo + (Vector2(c) + Vector2(0.5, 0.5)) * LG_CELL


func _lg_cell(q: Vector2) -> Vector2i:
	var c := (q - _lg_lo) / LG_CELL
	return Vector2i(int(floorf(c.x)), int(floorf(c.y)))


func _lg_near(l: int, q: Vector2) -> Variant:
	var g: AStarGrid2D = _lg.get(l)
	if g == null:
		return null
	var c := _lg_cell(q)
	for radius in range(0, 10):
		for dx in range(-radius, radius + 1):
			for dy in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dy)) == radius:
					var n := c + Vector2i(dx, dy)
					if g.is_in_boundsv(n) and not g.is_point_solid(n):
						return n
	return null


func _line_clear(l: int, a: Vector2, b: Vector2) -> bool:
	var steps := int(ceilf(a.distance_to(b) / 0.1))
	for i in range(1, steps + 1):
		if not walk_ok(l, a.lerp(b, float(i) / steps)):
			return false
	return true


## A path on level l's walking grid from a to b (ground-plane points), smoothed; [] if none.
func _level_path(l: int, a: Vector2, b: Vector2) -> Array:
	var g: AStarGrid2D = _lg.get(l)
	var ca: Variant = _lg_near(l, a)
	var cb: Variant = _lg_near(l, b)
	if g == null or ca == null or cb == null:
		return [b]
	var ids := g.get_id_path(ca, cb, true)
	var pts: Array = []
	for i in range(1, ids.size()):
		pts.append(_lg_center(ids[i]))
	if not ids.is_empty() and ids[ids.size() - 1] == cb and walk_ok(l, b):
		if pts.is_empty():
			pts.append(b)
		else:
			pts[pts.size() - 1] = b
	var out: Array = []
	var cur := a
	var i := 0
	while i < pts.size():
		var j := pts.size() - 1
		while j > i and not _line_clear(l, cur, pts[j]):
			j -= 1
		out.append(pts[j])
		cur = pts[j]
		i = j + 1
	return out


func _seg(l: int, a: Vector2, b: Vector2, ground: Callable) -> Array:
	var out: Array = []
	if l <= 0:
		out.append_array(ground.call(Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y)))
	else:
		for v in _level_path(l, a, b):
			out.append(Vector3(v.x, 0, v.y))
	return out


func _pick_stair(l: int, near: Vector2) -> Dictionary:
	var best := {}
	var bd := INF
	for s in _stairs:
		if int(s["l"]) == l:
			var d := (s["foot"] as Vector2).distance_to(near)
			if d < bd:
				bd = d
				best = s
	return best


## A walk that starts or ends above the ground (or on a flight): along each level's own grid and up or down the
## flights between, joined to main's grid at the ground (`ground` is main._find_path_ground). null when it's all
## on the ground.
func level_route(from: Vector3, to: Vector3, ground: Callable) -> Variant:
	if _stairs.is_empty():
		return null
	var on := _flight_under(from)
	if absf(from.y - level_of(from.y) * FLOOR_H) < 0.2:
		on = {} # at the foot or the top she's on a floor
	var lf := level_at(from)
	var lt := level_at(to)
	if lf == 0 and lt == 0 and on.is_empty():
		return null
	var out: Array = []
	var cur_l := lf
	var cur := Vector2(from.x, from.z)
	if not on.is_empty():
		var v := (on["v"] as Vector2)
		if lt > int(on["l"]):
			out.append(_p3(on["top"]))
			cur_l = int(on["l"]) + 1
			cur = on["land"]
		else:
			out.append(_p3(on["foot"]))
			cur_l = int(on["l"])
			cur = on["foot"]
			if v == Vector2.ZERO:
				return null
	var guard := 0
	while cur_l != lt and guard < 200:
		guard += 1
		var up := lt > cur_l
		var s := _pick_stair(cur_l if up else cur_l - 1, cur)
		if s.is_empty():
			return []
		if up:
			var ap := _approach(cur_l, s, cur)
			out.append_array(_seg(cur_l, cur, ap, ground))
			out.append(_p3(s["foot"]))
			out.append(_p3(s["top"]))
			out.append(_p3(s["land"]))
			cur_l += 1
			cur = s["land"]
		else:
			out.append_array(_seg(cur_l, cur, s["land"], ground))
			out.append(_p3(s["top"]))
			out.append(_p3(s["foot"]))
			cur_l -= 1
			cur = _approach(cur_l, s, s["foot"])
			out.append(_p3(cur))
	out.append_array(_seg(cur_l, cur, Vector2(to.x, to.z), ground))
	return out


## The side of a flight's foot that's open to stand on, nearest to `near`: where the way on from it, or to it, starts.
func _approach(l: int, s: Dictionary, near: Vector2) -> Vector2:
	var best := (s["ap"] as Array)[0] as Vector2
	var bd := INF
	for a in s["ap"]:
		var v := a as Vector2
		var open: bool = main._walkable(main._cell(Vector3(v.x, 0, v.y))) if l <= 0 else walk_ok(l, v)
		var d := v.distance_to(near) + (0.0 if open else 1000.0)
		if d < bd:
			bd = d
			best = v
	return best


static func _p3(v: Vector2) -> Vector3:
	return Vector3(v.x, 0, v.y)


## Each plot she owns is staked out at its corners, with a little board.
func _draw_plots() -> void:
	if _plot_root != null and is_instance_valid(_plot_root):
		_plot_root.free()
	_plot_root = Node3D.new()
	_plot_root.name = "Plots"
	main.house_root.add_child(_plot_root)
	for id in owned():
		var p := plot_def(str(id))
		if p.is_empty():
			continue
		var r := plot_rect(p)
		for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
			Catalog.cyl(_plot_root, 0.05, 0.06, 0.7, Vector3(c.x, 0.35, c.y), Catalog.WOOD)
			Catalog.box(_plot_root, Vector3(0.14, 0.08, 0.14), Vector3(c.x, 0.72, c.y), Color(0.85, 0.25, 0.2))


# --- laying walls ------------------------------------------------------------------------------

## The edge nearest a ground point.
static func edge_at(g: Vector3) -> String:
	var hz := roundf(g.z / STEP) * STEP
	var vx := roundf(g.x / STEP) * STEP
	var hx := floorf(g.x / STEP) * STEP
	var vz := floorf(g.z / STEP) * STEP
	if absf(g.z - hz) <= absf(g.x - vx):
		return key(int(hx), int(hz), true)
	return key(int(vx), int(vz), false)


## The grid points walls already reach on her farm or on a plot: where a new wall may start.
func _anchors(on_plot: String) -> Dictionary:
	var out := {}
	var built := edges()
	var src: Dictionary = built.duplicate()
	if on_plot == "":
		src.merge(house_edges())
	for k in src:
		var e := ends(k)
		var a: Vector2 = e[0]
		if plot_at(a + (e[1] - a) * 0.5) != on_plot:
			continue
		out[Vector2i(roundi(a.x), roundi(a.y))] = true
		var b: Vector2 = e[1]
		out[Vector2i(roundi(b.x), roundi(b.y))] = true
	return out


## Whether a wall can go on this edge now, and what it would cost: {"ok", "why", "cost", "plot", "fee"}.
func check(k: String, kind := "wall") -> Dictionary:
	if lvl(k) > 0:
		return _check_upper(k, kind)
	var out := {"ok": false, "why": "", "cost": price(kind), "plot": "", "fee": 0} # cost: in coins
	var e := ends(k)
	var a: Vector2 = e[0]
	var b: Vector2 = e[1]
	var mid := (a + b) * 0.5
	if edges().has(k):
		out["why"] = "There's a wall there already."
		return out
	if house_edges().has(k) or (house_cells().has(sides(k)[0]) and house_cells().has(sides(k)[1])):
		out["why"] = "That's your house."
		return out
	var plot := plot_at(mid)
	out["plot"] = plot
	var r := edge_rect(k)
	if plot == "":
		if not main.LOT.encloses(r):
			out["why"] = _not_here_why(mid)
			return out
	elif not plot_rect(plot_def(plot)).grow(0.11).encloses(r):
		out["why"] = "Keep inside your plot."
		return out
	var anchors := _anchors(plot)
	var touches := anchors.has(Vector2i(roundi(a.x), roundi(a.y))) or anchors.has(Vector2i(roundi(b.x), roundi(b.y)))
	if plot != "" and anchors.is_empty():
		out["fee"] = new_house_fee() # the first wall of a new house lays its foundations
	elif not touches:
		out["why"] = "Walls go up against your house, or against a wall you've built." if plot == "" else "Build on from the walls you've started."
		return out
	out["cost"] = int(out["cost"]) + int(out["fee"])
	var why := _blocked(r)
	if why != "":
		out["why"] = why
		return out
	out["ok"] = true
	return out


## The same for a wall on a level above the ground: it stands over a room (or her house) one level down, and the
## floor below needs a flight of stairs to it.
func _check_upper(k: String, kind: String) -> Dictionary:
	var l := lvl(k)
	var out := {"ok": false, "why": "", "cost": price(kind), "plot": "", "fee": 0}
	var e := ends(k)
	var mid: Vector2 = ((e[0] as Vector2) + (e[1] as Vector2)) * 0.5
	if edges().has(k):
		out["why"] = "There's a wall there already."
		return out
	var plot := plot_at(mid)
	out["plot"] = plot
	var r := edge_rect(k)
	if plot == "":
		if not main.LOT.encloses(r):
			out["why"] = _not_here_why(mid)
			return out
	elif not plot_rect(plot_def(plot)).grow(0.11).encloses(r):
		out["why"] = "Keep inside your plot."
		return out
	var has_flight := false
	for s in _stairs:
		if int(s["l"]) == l - 1:
			has_flight = true
	if not has_flight:
		out["why"] = "Put a flight of stairs up from %s first (Stairs in the Walls list), then build its walls." % level_name(l - 1).to_lower()
		return out
	var sup := _support(l - 1)
	var s2 := sides(k)
	if not (sup.has(s2[0]) or sup.has(s2[1])):
		out["why"] = "%s is built over a room of %s: close one in first." % [level_name(l), level_name(l - 1).to_lower()]
		return out
	for s in _stairs:
		var sl := int(s["l"])
		if (sl == l - 1 or sl == l) and _walls_cross_rect(s["poly"], r):
			out["why"] = "That's the stairwell."
			return out
	out["ok"] = true
	return out


func _walls_cross_rect(poly: PackedVector2Array, r: Rect2) -> bool:
	var inner := Geometry2D.offset_polygon(poly, -0.15)
	return _poly_hits_rect(inner[0] if not inner.is_empty() else poly, r.grow(-0.01))


## What's in the way of a wall on this ground, or "".
func _blocked(r: Rect2) -> String:
	var rr := r.grow(-0.02)
	for f in main.furniture:
		if not f.is_flat() and f.footprint().intersects(rr):
			return "Move the %s out of the way first." % f.display_name()
	for p in main.plots:
		if Rect2(p.position.x - 0.75, p.position.z - 0.75, 1.5, 1.5).intersects(rr):
			return "There's a crop bed in the way."
	if (main.pen_rect as Rect2).grow(0.3).intersects(rr):
		return "The pen's in the way."
	for g in main.grid_blockers + main.place_blockers:
		if (g as Rect2).intersects(rr):
			return "Something's in the way."
	if r.grow(0.3).has_point(Vector2(main.player.position.x, main.player.position.z)):
		return "Nora's standing there."
	return ""


## place, remembered for undo (build_plus.gd's Ctrl/Cmd+Z and Undo button).
func place(k: String, kind := "wall") -> bool:
	var before := _snap()
	var ok: bool = _place(k, kind)
	if ok:
		_record(before, "place")
	return ok


## Puts a wall up on an edge, with an opening of `kind` in it unless it's a plain "wall", and takes
## its price: in wood if she has enough for it all, else coins. False if it can't go there.
func _place(k: String, kind := "wall") -> bool:
	var c := check(k, kind)
	if not c["ok"]:
		main.hud.show_toast(str(c["why"]))
		return false
	var parts := _parts(kind)
	var paid := _pay(parts, int(c["fee"]))
	if paid.is_empty():
		return false
	var rooms_before := rooms.size() + _upper_room_count()
	var d: Dictionary = edges().duplicate()
	d[k] = kind
	_set_edges(d)
	for part in paid:
		_set_paid(k, part, paid[part])
	refresh_world()
	_refresh_level_ui()
	var what := "wall" if kind == "wall" else "wall with a %s" % label(kind).to_lower()
	if lvl(k) > 0:
		if rooms.size() + _upper_room_count() > rooms_before:
			main.hud.show_toast("The room's closed in on %s! Floor and roof are on." % level_name(lvl(k)))
		else:
			main.hud.show_toast("Built a %s on %s (%s)." % [what, level_name(lvl(k)), _paid_text(paid, 0)])
	elif rooms.size() + _upper_room_count() > rooms_before:
		var rm := _room_by(k)
		var joined: bool = rm.get("joined", false)
		if joined and not rm.is_empty() and not room_has_door(rm):
			# she chooses where the door goes (Alex, 2026-12-05: the auto doorway landed in a useless spot)
			var pend: Dictionary = (Game.flag("door_pending", {}) as Dictionary).duplicate()
			pend[rm["key"]] = true
			Game.set_flag("door_pending", pend)
			main.hud.show_toast("The room's closed in! Floor and roof are on. Click a wall of the new room to put its door (the first one is free).")
			set_tool("hdoor")
		else:
			main.hud.show_toast("The room's closed in! Floor and roof are on.")
	elif int(c["fee"]) > 0:
		main.hud.show_toast("Foundations laid for a new house, and the first %s is up (%s)." % [what, _paid_text(paid, int(c["fee"]))])
	else:
		main.hud.show_toast("Built a %s (%s)." % [what, _paid_text(paid, 0)])
	return true


func _room_by(k: String) -> Dictionary:
	for s in sides(k):
		if room_cells.has(s):
			return rooms[int(room_cells[s])]
	return {}


func _upper_room_count() -> int:
	var n := 0
	for l in lv_rooms:
		n += (lv_rooms[l] as Array).size()
	return n


## remove, remembered for undo (build_plus.gd's Ctrl/Cmd+Z and Undo button).
func remove(k: String) -> bool:
	var before := _snap()
	var ok: bool = _remove(k)
	if ok:
		_record(before, "remove")
	return ok


## Takes a wall she built down again, with whatever is in it, for half of what it cost, given
## back in what it was paid with.
func _remove(k: String) -> bool:
	var d: Dictionary = edges().duplicate()
	if not d.has(k):
		return false
	var kind := str(d[k])
	var back := [0, 0]
	for part in ["wall", "open"]:
		if part == "open" and kind == "wall":
			continue
		var b := _refund(_paid_part(k, part, kind))
		back = [back[0] + b[0], back[1] + b[1]]
	d.erase(k)
	_set_edges(d)
	_set_paid(k, "wall", null)
	_set_paid(k, "open", null)
	refresh_world()
	main.hud.show_toast("Took the wall down (%s back)." % _back_text(back))
	return true


# --- openings ------------------------------------------------------------------------------------

func house_openings() -> Dictionary:
	return Game.flag("house_openings", {})


## The parts a new wall of this kind is paid for: {"wall": [coins, wood], "open": [coins, wood]}.
static func _parts(kind: String) -> Dictionary:
	var out := {"wall": wall_cost()}
	if kind != "wall":
		out["open"] = opening_cost(kind)
	return out


## Whether an opening of `kind` can go in the standing wall on edge k (hers or the house's):
## {"ok", "why", "undo" (it's there already: a click takes it out), "house", "now" (what's in it)},
## or {} if no wall stands there.
func opening_check(k: String, kind: String) -> Dictionary:
	var out := {"ok": false, "why": "", "undo": false, "house": false, "now": "wall"}
	if edges().has(k):
		out["now"] = str(edges()[k])
	elif house_edges().has(k):
		if house_gone().has(k):
			return {}
		out["house"] = true
		out["now"] = str(house_openings().get(k, "wall"))
		if k == FRONT_DOOR:
			out["why"] = "That's your front door."
			return out
		if open_house.has(k):
			out["why"] = "That wall's open to the room you built."
			return out
	else:
		return {}
	out["undo"] = str(out["now"]) == kind
	if not out["undo"] and GAPS.has(kind) and lvl(k) == 0:
		var why := _furniture_in_doorway(k)
		if why != "":
			out["why"] = why
			return out
	out["ok"] = true
	return out


## A piece standing where a doorway on edge k would let her through, or "".
func _furniture_in_doorway(k: String) -> String:
	var e := ends(k)
	var mid: Vector2 = (e[0] + e[1]) * 0.5
	var r := Rect2(mid - Vector2(0.5, 0.5), Vector2(1.0, 1.0)).grow_individual(0, 0.5, 0, 0.5) if e[2] \
		else Rect2(mid - Vector2(0.5, 0.5), Vector2(1.0, 1.0)).grow_individual(0.5, 0, 0.5, 0)
	for f in main.furniture:
		if not f.is_flat() and f.footprint().intersects(r):
			return "Move the %s out of the way first." % f.display_name()
	return ""


## set_opening, remembered for undo (build_plus.gd's Ctrl/Cmd+Z and Undo button).
func set_opening(k: String, kind: String) -> bool:
	var before := _snap()
	var ok: bool = _set_opening(k, kind)
	if ok:
		_record(before, "set_opening")
	return ok


## Puts an opening of `kind` in the wall on edge k, or takes it out if that's what's there. What
## was in it before comes out first, half paid back in what it was paid with.
func _set_opening(k: String, kind: String) -> bool:
	var c := opening_check(k, kind)
	if c.is_empty():
		return false
	if not c["ok"]:
		main.hud.show_toast(str(c["why"]))
		return false
	var now := str(c["now"])
	var to := "wall" if bool(c["undo"]) else kind
	var free_room := "" if to == "wall" else free_door_room(k, to) # the first door of a new room costs nothing
	if to != "wall" and free_room == "" and not _can_pay({"open": opening_cost(to)}, 0):
		main.hud.show_toast("Not enough: a %s costs %s." % [label(to).to_lower(), _cost_text({"open": opening_cost(to)}, 0)])
		return false
	var back := [0, 0]
	if now != "wall":
		back = _refund(_paid_part(k, "open", now))
		_set_paid(k, "open", null)
	var paid := {}
	if to != "wall" and free_room != "":
		paid = {"open": [0, 0]}
		_set_paid(k, "open", [0, 0])
	elif to != "wall":
		paid = _pay({"open": opening_cost(to)}, 0)
		_set_paid(k, "open", paid.get("open", null))
	if bool(c["house"]):
		var h: Dictionary = house_openings().duplicate()
		if to == "wall":
			h.erase(k)
		else:
			h[k] = to
		if h.is_empty():
			Game.flags.erase("house_openings")
		else:
			Game.set_flag("house_openings", h)
	else:
		var d: Dictionary = edges().duplicate()
		d[k] = to
		_set_edges(d)
	refresh_world()
	if to == "wall":
		main.hud.show_toast("Took the %s out (%s back)." % [label(now).to_lower(), _back_text(back)])
	elif now != "wall":
		main.hud.show_toast("Swapped the %s for a %s (%s, %s back)." % [label(now).to_lower(), label(to).to_lower(), _paid_text(paid, 0), _back_text(back)])
	else:
		main.hud.show_toast("Put a %s in (%s)." % [label(to).to_lower(), "free: the new room's first door" if free_room != "" else _paid_text(paid, 0)])
	return true


## The house grew and its back wall moved: openings in house walls that are gone come out, paid back.
func prune_house() -> void:
	var h: Dictionary = house_openings().duplicate()
	var he := house_edges()
	var back := [0, 0]
	for k in h.keys():
		if not he.has(k):
			var b := _refund(_paid_part(str(k), "open", str(h[k])))
			back = [back[0] + b[0], back[1] + b[1]]
			_set_paid(str(k), "open", null)
			h.erase(k)
	if h.is_empty():
		Game.flags.erase("house_openings")
	else:
		Game.set_flag("house_openings", h)
	var gone: Dictionary = house_gone().duplicate()
	for k in gone.keys():
		if not he.has(k):
			gone.erase(k)
	if gone.size() != house_gone().size():
		if gone.is_empty():
			Game.flags.erase("house_gone")
		else:
			Game.set_flag("house_gone", gone)


## The house's own walls she took down (edge key -> true; Alex, 2026-12-05: Take down works on any piece
## of wall but the front door's). They're drawn as nothing (main._wall_line, kind "gone") and don't block.
func house_gone() -> Dictionary:
	return Game.flag("house_gone", {})


## Whether Take down can bring down the house's own wall on edge k.
func house_removable(k: String) -> bool:
	return house_edges().has(k) and k != FRONT_DOOR and not house_gone().has(k)


func _record_house_restore(k: String) -> void:
	var before := _snap()
	if _restore_house(k):
		_record(before, "restore_house")


## remove_house, remembered for undo.
func remove_house(k: String) -> bool:
	var before := _snap()
	var ok: bool = _remove_house(k)
	if ok:
		_record(before, "remove_house")
	return ok


## Takes one of the house's own 2 m walls down (nothing back: it came with the house). What was in it
## (a door she put there) comes out first, paid back as always.
func _remove_house(k: String) -> bool:
	if not house_removable(k):
		return false
	if house_openings().has(k):
		return _set_opening(k, str(house_openings()[k]))
	var g: Dictionary = house_gone().duplicate()
	g[k] = true
	Game.set_flag("house_gone", g)
	var legacy: Dictionary = (Game.flag("legacy_doors", {}) as Dictionary).duplicate()
	if legacy.erase(k): # a doorway an older save's room opened here goes with the wall (so the wall's gap is drawn as nothing)
		if legacy.is_empty():
			Game.flags.erase("legacy_doors")
		else:
			Game.set_flag("legacy_doors", legacy)
	refresh_world()
	main.hud.show_toast("Took the house wall down (nothing back: it came with the house).")
	return true


## Puts a house wall she took down back (the Wall tool on its gap): free.
func _restore_house(k: String) -> bool:
	var g: Dictionary = house_gone().duplicate()
	if not g.has(k):
		return false
	var why := _blocked(edge_rect(k))
	if why != "":
		main.hud.show_toast(why)
		return false
	g.erase(k)
	if g.is_empty():
		Game.flags.erase("house_gone")
	else:
		Game.set_flag("house_gone", g)
	refresh_world()
	main.hud.show_toast("Put the house wall back.")
	return true


## The openings in the house's own wall line on `side` ("back", "front", "left", "right"):
## {metres along the line where the edge starts: kind}, for main._wall_line().
func line_edits(side: String) -> Dictionary:
	var out := {}
	var he := house_edges()
	var z0: int = int(main._zmin())
	var h: Dictionary = house_openings().duplicate()
	for k in house_gone():
		if he.has(k) and not h.has(k):
			h[k] = "gone"
	for k in h:
		if not he.has(k) or str(k) == FRONT_DOOR or (open_house.has(k) and str(h[k]) != "gone"):
			continue
		var e := ends(str(k))
		var a: Vector2 = e[0]
		var s := ("back" if roundi(a.y) == z0 else "front") if e[2] else ("left" if roundi(a.x) == 0 else "right")
		if s == side:
			out[roundi(a.x if e[2] else a.y)] = str(h[k])
	return out


# --- undo ------------------------------------------------------------------------------------------

const UNDO_FLAGS := ["built_walls", "built_paid", "house_openings", "floors", "floors_paid", "wall_paint", "house_gone", "door_pending", "legacy_doors", "stairs"]


## What undo needs to put a build action back: the flags the tools write, and her coins and wood.
func _snap() -> Dictionary:
	var f := {}
	for n in UNDO_FLAGS:
		f[n] = (Game.flags[n].duplicate(true) if Game.flags.has(n) else null)
	return {"flags": f, "coins": Game.coins, "wood": Game.count("wood")}


## Pushes the action just done onto Build & Buy's undo stack, with what it cost (or gave back) in
## coins and in wood, so undoing it gives back exactly that.
func _record(before: Dictionary, what: String) -> void:
	if main.buildplus == null:
		return
	main.buildplus.push_undo("house", {"flags": before["flags"], "coins": int(before["coins"]) - Game.coins,
		"wood": int(before["wood"]) - Game.count("wood"), "what": what})


## Puts the actions' flags back and its coins and wood as they were. False (and nothing changed) if
## she can no longer afford to give back what it refunded.
func undo_record(u: Dictionary) -> bool:
	var dc := int(u["coins"]) # coins the action cost: negative if it paid her
	var dw := int(u["wood"])
	if Game.coins + dc < 0 or Game.count("wood") + dw < 0:
		main.hud.show_toast("You'd need %s back to undo that." % _back_text([maxi(-dc, 0), maxi(-dw, 0)]).replace("+", ""))
		return false
	Game.coins += dc
	if dw > 0:
		Game.add_item("wood", dw)
	elif dw < 0:
		Game.take_item("wood", -dw)
	var f: Dictionary = u["flags"]
	for n in UNDO_FLAGS:
		if f[n] == null:
			Game.flags.erase(n)
		else:
			Game.set_flag(n, (f[n] as Dictionary).duplicate(true))
	refresh_world()
	return true


# --- paying ----------------------------------------------------------------------------------------

func _can_pay(parts: Dictionary, fee: int) -> bool:
	var coins := fee
	var wood := 0
	for p in parts:
		coins += int(parts[p][0])
		wood += int(parts[p][1])
	return (wood > 0 and Game.count("wood") >= wood and Game.coins >= fee) or Game.coins >= coins


## Takes the parts' price, all in wood when she has enough for them all (the foundations' `fee` is
## coins either way), else all in coins. What each part was paid with ({part: [coins, wood]}), or
## {} if she can't pay.
func _pay(parts: Dictionary, fee: int) -> Dictionary:
	var coins := fee
	var wood := 0
	for p in parts:
		coins += int(parts[p][0])
		wood += int(parts[p][1])
	var out := {}
	if wood > 0 and Game.count("wood") >= wood and Game.coins >= fee:
		if fee > 0 and not Game.spend(fee):
			return {}
		Game.take_item("wood", wood)
		for p in parts:
			out[p] = [0, int(parts[p][1])]
		return out
	if not Game.spend(coins):
		return {}
	for p in parts:
		out[p] = [int(parts[p][0]), 0]
	return out


## What a part on edge k was paid with: from the record, or for walls built before it was kept,
## coins at today's price.
func _paid_part(k: String, part: String, kind: String) -> Array:
	var rec: Dictionary = (Game.flag("built_paid", {}) as Dictionary).get(k, {})
	if rec.has(part):
		return [int(rec[part][0]), int(rec[part][1])]
	return [int(wall_cost()[0]) if part == "wall" else int(opening_cost(kind)[0]), 0]


func _set_paid(k: String, part: String, v: Variant) -> void:
	var all: Dictionary = (Game.flag("built_paid", {}) as Dictionary).duplicate(true)
	var rec: Dictionary = all.get(k, {})
	if v == null:
		rec.erase(part)
	else:
		rec[part] = [int(v[0]), int(v[1])]
	if rec.is_empty():
		all.erase(k)
	else:
		all[k] = rec
	if all.is_empty():
		Game.flags.erase("built_paid")
	else:
		Game.set_flag("built_paid", all)


## Gives back the refund share of what was paid, in the same: [coins, wood] given.
func _refund(paid: Array) -> Array:
	var share := float(econ().get("refund", 0.5))
	var c := int(round(int(paid[0]) * share))
	var w := int(paid[1]) # wood comes back whole (Alex, 2026-12-01: "wood should refund 100% when taken back"); coins by the share
	Game.coins += c
	if w > 0:
		Game.add_item("wood", w)
	return [c, w]


func _cost_text(parts: Dictionary, fee: int) -> String:
	var coins := fee
	var wood := 0
	for p in parts:
		coins += int(parts[p][0])
		wood += int(parts[p][1])
	if wood <= 0:
		return "%dc" % coins
	return "%dc or %d wood%s" % [coins, wood, " and %dc" % fee if fee > 0 else ""]


## Which of the two prices a click would take now, for the hint under the tools (Alex, 2026-12-01:
## wood in place of coins, and she should see which): "" for a coins-only price.
func pays_text(parts: Dictionary, fee: int) -> String:
	var coins := fee
	var wood := 0
	for p in parts:
		coins += int(parts[p][0])
		wood += int(parts[p][1])
	if wood <= 0:
		return ""
	var have := Game.count("wood")
	if have >= wood and Game.coins >= fee:
		return "  ·  your wood pays (you have %d)" % have
	if Game.coins >= coins:
		return "  ·  coins pay (%d wood short)" % (wood - have)
	return "  ·  you have %dc and %d wood" % [Game.coins, have]


## A price with which of its two she'd pay now: "80c or 10 wood  ·  your wood pays (you have 14)".
func cost_line(parts: Dictionary, fee: int) -> String:
	return _cost_text(parts, fee) + pays_text(parts, fee)


func _paid_text(paid: Dictionary, fee: int) -> String:
	var coins := fee
	var wood := 0
	for p in paid:
		coins += int(paid[p][0])
		wood += int(paid[p][1])
	if wood > 0:
		return "%d wood%s" % [wood, ", %dc" % coins if coins > 0 else ""]
	return "%dc" % coins


func _back_text(back: Array) -> String:
	var out: Array = []
	if int(back[0]) > 0:
		out.append("+%dc" % int(back[0]))
	if int(back[1]) > 0:
		out.append("+%d wood" % int(back[1]))
	return ", ".join(out) if not out.is_empty() else "nothing"


## Rebuilds the house, its rooms and the walking grid after a change.
func refresh_world() -> void:
	compute()
	main._rebuild_house()
	main._rebuild_grid()
	if main.forage != null:
		main.forage.apply() # a plot she just bought is cleared
	if main.god != null:
		main.god.sync_built()


## Why a wall can't stand off her farm and off a plot. Land she bought square by square (land.gd) and
## the land round her house are hers, but they're for pens: walls want her farm or a building plot (the
## economy review of 2026-12-09: on land she had bought, it said "That's not your land").
func _not_here_why(mid: Vector2) -> String:
	if main.land != null and main.land.owns(mid):
		return "Walls go on your farm or a building plot; this land is for pens. Gary at Willow Homes sells plots."
	return "That's not your land. Gary at Willow Homes sells building plots."


# --- doors -----------------------------------------------------------------------------------------

## A door or sliding doors in the gap from a to b (world, on the ground), hung under `tall` (the
## lintel's node, at the gap's middle) so they hide with the wall when it's cut down.
func hang_door(tall: Node3D, kind: String, a: Vector2, b: Vector2) -> void:
	var horizontal := absf(b.x - a.x) > absf(b.y - a.y)
	var along := Vector3(1, 0, 0) if horizontal else Vector3(0, 0, 1)
	var clear := a.distance_to(b) - 0.16 # inside the jambs
	var pivot := Node3D.new()
	pivot.name = "Door" if kind == "hdoor" else "SlidingDoor"
	tall.add_child(pivot)
	pivot.rotation.y = 0.0 if horizontal else -PI * 0.5 # a model laid along +X turned to lie along the wall
	var holder := Node3D.new()
	pivot.add_child(holder)
	var part: Node3D = pivot
	if kind == "hdoor":
		pivot.position = -along * clear * 0.5 # hinged on the gap's low end
		holder.scale = Vector3(clear / DOOR_W, 1, 1)
		if ResourceLoader.exists(DOOR_GLB):
			var dm: Node3D = (load(DOOR_GLB) as PackedScene).instantiate()
			holder.add_child(dm)
			SplitHouse.skin_door(dm) # a walnut slab, not the wall's own white
		else:
			Catalog.box(holder, Vector3(DOOR_W, 2.02, 0.04), Vector3(DOOR_W * 0.5, 1.01, 0), Catalog.WOOD)
	else:
		holder.scale = Vector3(clear / SLIDE_W, 1, 1)
		if ResourceLoader.exists(SLIDE_GLB):
			var m: Node3D = (load(SLIDE_GLB) as PackedScene).instantiate()
			holder.add_child(m)
			for mi in m.find_children("*", "MeshInstance3D", true, false):
				var mesh: Mesh = (mi as MeshInstance3D).mesh
				for si in mesh.get_surface_count():
					var mat := mesh.surface_get_material(si)
					if mat != null and "glass" in str(mat.resource_name).to_lower():
						(mi as MeshInstance3D).set_surface_override_material(si, Catalog.window_glass())
			var sl := m.find_child("slide", true, false)
			part = sl if sl is Node3D else holder
		else:
			var g := Catalog.box(holder, Vector3(SLIDE_W, 2.0, 0.03), Vector3(0, 1.0, 0), Color(0.7, 0.85, 0.95))
			g.material_override = Catalog.window_glass()
	var mid := (a + b) * 0.5
	doors.append({"node": pivot, "part": part, "kind": kind, "at": mid, "rot0": pivot.rotation.y, "x0": part.position.x, "open": 0.0, "y": main._lift})


## Doors swing open and sliding doors slide as Nora or the dog comes up to one, and shut behind.
func _process(delta: float) -> void:
	if main == null:
		return
	_view_t -= delta
	if _view_t <= 0.0:
		_view_t = 0.2
		apply_level_view()
	if doors.is_empty():
		return
	var who: Array = []
	if main.player != null:
		who.append((main.player as Node3D).position)
	if main.dog != null and is_instance_valid(main.dog):
		who.append((main.dog as Node3D).position)
	for d in doors:
		var node: Node3D = d["node"]
		if not is_instance_valid(node):
			continue
		var at: Vector2 = d["at"]
		var near := false
		for p in who:
			if Vector2((p as Vector3).x, (p as Vector3).z).distance_to(at) < 1.5 and absf((p as Vector3).y - float(d.get("y", 0.0))) < 1.8:
				near = true
		d["open"] = move_toward(float(d["open"]), 1.0 if near else 0.0, delta * 2.2)
		var s := smoothstep(0.0, 1.0, float(d["open"]))
		if str(d["kind"]) == "hdoor":
			node.rotation.y = float(d["rot0"]) - deg_to_rad(95.0) * s
		elif is_instance_valid(d["part"]):
			(d["part"] as Node3D).position.x = float(d["x0"]) - SLIDE_W * 0.47 * s


# --- floors ----------------------------------------------------------------------------------------

func floors() -> Dictionary:
	return Game.flag("floors", {})


static func cell_key(c: Vector2i, l := 0) -> String:
	return "%d,%d" % [c.x, c.y] if l <= 0 else "%d,%d@%d" % [c.x, c.y, l]


static func floor_label(kind: String) -> String:
	return str(FLOOR_LABELS.get(kind, kind))


## [coins, wood] for one 2 m cell of a floor kind ([0, 0] for the planks).
static func floor_cost(kind: String) -> Array:
	var f: Dictionary = econ().get("floors", {}).get(kind, {})
	return [int(f.get("coins", 0)), int(f.get("wood", 0))]


## The room the cell under q belongs to: a room she built, or her house. [] outside.
func floor_cells_at(q: Vector2) -> Array:
	var c := cell_of(q)
	if sel_level > 0:
		var cl: Dictionary = lv_cells.get(sel_level, {})
		if cl.has(c):
			return ((lv_rooms[sel_level][int(cl[c])] as Dictionary)["cells"] as Array).duplicate()
		return []
	if room_cells.has(c):
		return (rooms[int(room_cells[c])]["cells"] as Array).duplicate()
	var hc := house_cells()
	if hc.has(c):
		return hc.keys()
	return []


func _floor_now(c: Vector2i) -> String:
	return str(floors().get(cell_key(c, sel_level), "planks"))


## Whether `kind` can go down over these cells: {"ok", "why", "n" (cells it changes), "parts"
## (what they cost), "back" ([coins, wood] the floors taken up give back)}.
func floor_check(cells: Array, kind: String) -> Dictionary:
	var out := {"ok": false, "why": "", "n": 0, "parts": {}, "back": [0, 0]}
	if cells.is_empty():
		out["why"] = "Floors go down inside your house or a room you've built."
		return out
	var n := 0
	var back := [0, 0]
	var share := float(econ().get("refund", 0.5))
	var paid: Dictionary = Game.flag("floors_paid", {})
	for c in cells:
		var now := _floor_now(c)
		if now == kind:
			continue
		n += 1
		if now != "planks":
			var p: Array = paid.get(cell_key(c, sel_level), floor_cost(now))
			back = [back[0] + int(round(int(p[0]) * share)), back[1] + int(p[1])]
	out["n"] = n
	out["back"] = back
	if n == 0:
		out["why"] = "This room's floor is %s already." % floor_label(kind).to_lower()
		return out
	var one := floor_cost(kind)
	out["parts"] = {"floor": [int(one[0]) * n, int(one[1]) * n]}
	if kind != "planks" and not _can_pay(out["parts"], 0):
		out["why"] = "You need %s for %d m² of %s." % [_cost_text(out["parts"], 0), n * STEP * STEP, floor_label(kind).to_lower()]
		return out
	out["ok"] = true
	return out


## lay_floor, remembered for undo (build_plus.gd's Ctrl/Cmd+Z and Undo button).
func lay_floor(cells: Array, kind: String) -> bool:
	var before := _snap()
	var ok: bool = _lay_floor(cells, kind)
	if ok:
		_record(before, "lay_floor")
	return ok


## Lays `kind` over the cells (a room), paying for each cell it changes; what it covers comes up
## for half back in what paid for it. "planks" just takes them up.
func _lay_floor(cells: Array, kind: String) -> bool:
	var chk := floor_check(cells, kind)
	if not bool(chk["ok"]):
		main.hud.show_toast(str(chk["why"]))
		return false
	var each := [0, 0]
	if kind != "planks":
		var got := _pay(chk["parts"], 0)
		if got.is_empty():
			main.hud.show_toast(str(chk["why"]) if str(chk["why"]) != "" else "You can't afford that.")
			return false
		var one := floor_cost(kind)
		each = [int(one[0]), 0] if int(got["floor"][0]) > 0 else [0, int(one[1])]
	var fl: Dictionary = floors().duplicate()
	var paid: Dictionary = (Game.flag("floors_paid", {}) as Dictionary).duplicate()
	var back := [0, 0]
	for c in cells:
		var k := cell_key(c, sel_level)
		var now := _floor_now(c)
		if now == kind:
			continue
		if now != "planks":
			var b := _refund(paid.get(k, floor_cost(now)))
			back = [back[0] + b[0], back[1] + b[1]]
		if kind == "planks":
			fl.erase(k)
			paid.erase(k)
		else:
			fl[k] = kind
			paid[k] = each
	for pair in [["floors", fl], ["floors_paid", paid]]:
		if (pair[1] as Dictionary).is_empty():
			Game.flags.erase(pair[0])
		else:
			Game.set_flag(pair[0], pair[1])
	main._rebuild_house()
	var got_back := "" if back == [0, 0] else " (%s for the old floor)" % _back_text(back)
	if kind == "planks":
		main.hud.show_toast("The floor's up: plank boards again%s." % got_back)
	else:
		main.hud.show_toast("%s laid: %d m²%s." % [floor_label(kind), int(chk["n"]) * STEP * STEP, got_back])
	return true


## The laid floors, a tile over the planks per cell that's still indoors (a room opened up keeps
## its floor in the save and gets it back when it's closed again).
func _draw_floors() -> void:
	var hc := house_cells()
	var fl := floors()
	for k in fl:
		var fl_l := lvl(str(k))
		var p := base(str(k)).split(",")
		var c := Vector2i(int(p[0]), int(p[1]))
		if fl_l > 0:
			if not (lv_cells.get(fl_l, {}) as Dictionary).has(c):
				continue
		elif not (hc.has(c) or room_cells.has(c)):
			continue
		var mi := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(STEP, 0.012, STEP)
		mi.mesh = m
		mi.position = Vector3(c.x * STEP + STEP * 0.5, fl_l * FLOOR_H + FLOOR_Y - 0.006, c.y * STEP + STEP * 0.5)
		mi.material_override = floor_mat(str(fl[k]))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "LaidFloor"
		mi.set_meta("floor", str(fl[k]))
		_level_root(fl_l).add_child(mi)


## The floor's material: Marcus's house's tiles, boards and carpets (split_house.gd), laid in world
## space so neighbouring cells meet without a seam.
func floor_mat(kind: String) -> StandardMaterial3D:
	if _floor_mats.has(kind):
		return _floor_mats[kind]
	var m := StandardMaterial3D.new()
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.roughness = 0.95
	var img: Image = null
	var carpet := {"carpet_grey": Color("#9a9a97"), "carpet_blue": Color("#6a8cb6"), "carpet_cream": Color("#f0e6cf")}
	match kind:
		"tile_beige":
			img = SplitHouse._tiles(Color("#d8c7a4"), Color("#b9a988"), 4)
			m.uv1_scale = Vector3.ONE / 1.2
			m.roughness = 0.45
		"tile_black":
			img = SplitHouse._tiles(Color("#1d1d20"), Color("#47474a"), 4)
			m.uv1_scale = Vector3.ONE / 1.2
			m.roughness = 0.3
		"tile_white":
			img = SplitHouse._tiles(Color("#eceae4"), Color("#c3c0b8"), 8)
			m.uv1_scale = Vector3.ONE / 1.2
			m.roughness = 0.35
		"wood_oak":
			img = SplitHouse._boards(Color("#b98a55"), 6)
			m.roughness = 0.55
		_:
			var tint: Color = carpet.get(kind, Color("#9a9a97"))
			var base := "res://assets/textures/carpet/carpet_pile"
			if ResourceLoader.exists(base + ".png"):
				m.albedo_texture = load(base + ".png")
				m.albedo_color = tint
				if ResourceLoader.exists(base + "_n.png"):
					m.normal_enabled = true
					m.normal_texture = load(base + "_n.png")
					m.normal_scale = 0.8
				m.uv1_scale = Vector3.ONE / 0.6
				m.roughness = 0.97
			else:
				img = SplitHouse._noise(tint, 0.1, 5)
	if img != null:
		img.generate_mipmaps()
		m.albedo_texture = ImageTexture.create_from_image(img)
	_floor_mats[kind] = m
	return m


func _show_floor_ghost(cells: Array, mat: String) -> void:
	if _floor_ghost == null:
		_floor_ghost = Node3D.new()
		main.add_child(_floor_ghost)
	for ch in _floor_ghost.get_children():
		ch.queue_free()
	for c in cells:
		var mi := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(STEP - 0.06, 0.03, STEP - 0.06)
		mi.mesh = m
		mi.position = Vector3(c.x * STEP + STEP * 0.5, sel_level * FLOOR_H + FLOOR_Y + 0.02, c.y * STEP + STEP * 0.5)
		mi.material_override = _mats[mat]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_floor_ghost.add_child(mi)
	_floor_ghost.visible = not cells.is_empty()


func set_floor_kind(kind: String) -> void:
	floor_kind = kind
	hover_cells = []
	if main.hud.floor_pick != null and main.hud.floor_pick.selected != FLOORS.find(kind):
		main.hud.floor_pick.select(FLOORS.find(kind))


func _hover_floor(g: Variant) -> void:
	_ghost.visible = false
	hover = ""
	if g == null:
		if _floor_ghost != null:
			_floor_ghost.visible = false
		return
	var q := Vector2((g as Vector3).x, (g as Vector3).z)
	var cells := floor_cells_at(q)
	var chk := floor_check(cells, floor_kind)
	hover_ok = bool(chk["ok"])
	var mat := "bad"
	if not hover_ok:
		hover_note = str(chk["why"])
	elif floor_kind == "planks":
		hover_note = "Click to take this room's floor up (%s back)." % _back_text(chk["back"])
		mat = "down"
	else:
		hover_note = "%s here: %d m², %s%s" % [floor_label(floor_kind), int(chk["n"]) * STEP * STEP, cost_line(chk["parts"], 0),
			" (the old floor comes up, %s)" % _back_text(chk["back"]) if chk["back"] != [0, 0] else ""]
		mat = "ok"
	if cells != hover_cells or _floor_ghost == null or not _floor_ghost.visible:
		hover_cells = cells
		_show_floor_ghost(cells, mat)
	elif _floor_ghost.get_child_count() > 0:
		for ch in _floor_ghost.get_children():
			(ch as MeshInstance3D).material_override = _mats[mat]
	main.hud.set_wall_note(hover_note)


# --- paint ------------------------------------------------------------------------------------

func paints() -> Dictionary:
	return Game.flag("wall_paint", {})


static func paint_label(kind: String) -> String:
	return str(PAINT_LABELS.get(kind, kind))


## Coins for painting one 2 m face of wall.
static func paint_cost() -> int:
	return int(econ().get("paint", 5))


## The paint on the face of the wall from a to b (world metres, on the grid) that looks along
## `face`, or "" for none. A wall drawn in one piece over several edges takes its middle edge's.
func paint_for(a: Vector2, b: Vector2, face: Vector3) -> String:
	var pp := paints()
	if pp.is_empty():
		return ""
	var h := absf(b.x - a.x) > absf(b.y - a.y)
	var mid := (a + b) * 0.5
	var k := key(int(floorf(mid.x / STEP) * STEP), int(roundf(mid.y)), true) if h \
		else key(int(roundf(mid.x)), int(floorf(mid.y / STEP) * STEP), false)
	k = lkey(k, int(main.build_level))
	var sgn := face.z if h else face.x
	return str(pp.get(k + (":p" if sgn > 0.0 else ":n"), ""))


## Every edge with a wall standing on it: hers and the house's own.
func standing() -> Dictionary:
	var out := house_edges()
	for k in edges():
		out[k] = true
	return out


## The face keys a click on edge k paints: the straight run of standing wall it's part of, on the
## side the camera is.
func paint_faces(k: String) -> Array:
	var st := standing()
	if k == "" or not st.has(k):
		return []
	var e := ends(k)
	var h: bool = e[2]
	var a: Vector2 = e[0]
	var cam: Vector3 = main.cam.global_position if main.cam != null else Vector3.ZERO
	var side := ":p" if ((cam.z > a.y) if h else (cam.x > a.x)) else ":n"
	var run := [k]
	for dir in [-1, 1]:
		var at := a
		while true:
			at += (Vector2(STEP, 0) if h else Vector2(0, STEP)) * dir
			var nk := lkey(key(int(at.x), int(at.y), h), lvl(k))
			if not st.has(nk):
				break
			run.append(nk)
	return run.map(func(x): return str(x) + side)


## paint, remembered for undo (build_plus.gd's Ctrl/Cmd+Z and Undo button).
func paint(faces: Array, kind: String) -> bool:
	var before := _snap()
	var ok: bool = _paint(faces, kind)
	if ok:
		_record(before, "paint")
	return ok


## Paints the faces (paint_faces()) for coins; "none" washes them back for nothing.
func _paint(faces: Array, kind: String) -> bool:
	var pp: Dictionary = paints().duplicate()
	var todo := faces.filter(func(f): return str(pp.get(f, "none")) != kind and not (kind == "none" and not pp.has(f)))
	if faces.is_empty():
		main.hud.show_toast("Point at a wall of your house, or one you've built, to paint it.")
		return false
	if todo.is_empty():
		main.hud.show_toast("That wall is %s already." % paint_label(kind).to_lower())
		return false
	var cost := 0 if kind == "none" else paint_cost() * todo.size()
	if Game.coins < cost:
		main.hud.show_toast("You need %dc to paint %d m of wall." % [cost, todo.size() * STEP])
		return false
	Game.coins -= cost
	for f in todo:
		if kind == "none":
			pp.erase(f)
		else:
			pp[f] = kind
	if pp.is_empty():
		Game.flags.erase("wall_paint")
	else:
		Game.set_flag("wall_paint", pp)
	main._rebuild_house()
	main.hud.show_toast("Paint washed off %d m of wall." % (todo.size() * STEP) if kind == "none" \
		else "%s on %d m of wall (%dc)." % [paint_label(kind), todo.size() * STEP, cost])
	return true


func set_paint_kind(kind: String) -> void:
	paint_kind = kind
	if main.hud.paint_pick != null and main.hud.paint_pick.selected != PAINTS.find(kind):
		main.hud.paint_pick.select(PAINTS.find(kind))


## A thin slab of the colour over the faces the Paint tool would cover.
func _hover_paint(g: Variant) -> void:
	if _floor_ghost != null:
		_floor_ghost.visible = false
	hover = "" if g == null else lkey(edge_at(g), sel_level)
	hover_paint = paint_faces(hover)
	if hover_paint.is_empty():
		_ghost.visible = false
		hover_ok = false
		hover_note = "Point at a wall of your house, or one you've built: the side you see is the side you paint."
		main.hud.set_wall_note(hover_note)
		return
	var first: Array = ends(str(hover_paint[0]).split(":")[0])
	var plv := lvl(str(hover_paint[0]).split(":")[0])
	var lo: Vector2 = first[0]
	var hi: Vector2 = first[1]
	for f in hover_paint:
		var e := ends(str(f).split(":")[0])
		lo = Vector2(minf(lo.x, e[0].x), minf(lo.y, e[0].y))
		hi = Vector2(maxf(hi.x, e[1].x), maxf(hi.y, e[1].y))
	var h: bool = first[2]
	var sgn := 1.0 if str(hover_paint[0]).ends_with(":p") else -1.0
	var mid := (lo + hi) * 0.5
	var span := hi.x - lo.x if h else hi.y - lo.y
	(_ghost.mesh as BoxMesh).size = Vector3(span, main.WALL_H - 0.1, 0.04) if h else Vector3(0.04, main.WALL_H - 0.1, span)
	_ghost.position = Vector3(mid.x, main.WALL_H * 0.5 + plv * FLOOR_H, mid.y) + (Vector3(0, 0, sgn) if h else Vector3(sgn, 0, 0)) * 0.19
	_ghost.visible = true
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var col: Color = PAINT_COLOURS.get(paint_kind, Color(1, 1, 1))
	m.albedo_color = Color(col.r, col.g, col.b, 0.6)
	_ghost.material_override = m
	var n := hover_paint.filter(func(f): return str(paints().get(f, "none")) != paint_kind).size()
	hover_ok = n > 0
	if paint_kind == "none":
		hover_note = "Click to wash the paint off this side of the wall (%d m)." % (n * STEP) if n > 0 else "This side of the wall has no paint."
	else:
		hover_note = "%s on this side of the wall: %d m, %dc." % [paint_label(paint_kind), n * STEP, n * paint_cost()] if n > 0 \
			else "This side of the wall is %s already." % paint_label(paint_kind).to_lower()
	main.hud.set_wall_note(hover_note)


# --- the tool in build mode -------------------------------------------------------------------

func set_tool(t: String) -> void:
	if tool == "ground" and t != "ground" and main.buildplus != null:
		main.buildplus.paint_off()
	tool = t
	hover = ""
	hover_cells = []
	hover_paint = []
	_last_g = null
	_hide_stairs_ghost()
	if _ghost != null:
		_ghost.visible = false
	if _floor_ghost != null:
		_floor_ghost.visible = false
	main.hud.set_wall_tool(t)


func _ensure_ghost() -> void:
	if _ghost != null:
		return
	_ghost = MeshInstance3D.new()
	_ghost.mesh = BoxMesh.new()
	_ghost.visible = false
	main.add_child(_ghost)
	for n in ["ok", "bad", "down"]:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = {"ok": Color(0.35, 0.95, 0.45, 0.45), "bad": Color(1.0, 0.3, 0.25, 0.45), "down": Color(1.0, 0.7, 0.2, 0.45)}[n]
		_mats[n] = m


## The pointer moved over the ground at g: show the edge under it.
func hover_at(g: Variant) -> void:
	_ensure_ghost()
	_last_g = g
	_hide_stairs_ghost()
	if tool == "ground": # painting the ground (build_plus.gd)
		main.buildplus.paint_hover(g)
		return
	if tool == "floor":
		_hover_floor(g)
		return
	if tool == "paint":
		_hover_paint(g)
		return
	if _floor_ghost != null:
		_floor_ghost.visible = false
	if tool == "" or g == null:
		_ghost.visible = false
		hover = ""
		return
	if tool == "deconstruct":
		_hover_deconstruct(g)
		return
	if tool == "stairs":
		_hover_stairs(g)
		return
	hover = lkey(edge_at(g), sel_level)
	var e := ends(hover)
	var a: Vector2 = e[0]
	var b: Vector2 = e[1]
	var mid := (a + b) * 0.5
	var h: bool = e[2]
	(_ghost.mesh as BoxMesh).size = Vector3(STEP, main.WALL_H, 0.24) if h else Vector3(0.24, main.WALL_H, STEP)
	_ghost.position = Vector3(mid.x, main.WALL_H * 0.5 + sel_level * FLOOR_H, mid.y)
	_ghost.visible = true
	var mat := "bad"
	if tool == "wall" and house_gone().has(hover):
		hover_ok = true
		hover_note = "Click to put the house wall back (free)."
		mat = "down"
	elif tool == "wall" and edges().has(hover):
		var kind := str(edges()[hover])
		var back := [0, 0]
		for part in ["wall", "open"]:
			if part == "open" and kind == "wall":
				continue
			var p := _paid_part(hover, part, kind)
			var share := float(econ().get("refund", 0.5))
			back = [back[0] + int(round(int(p[0]) * share)), back[1] + int(p[1])]
		hover_ok = false
		hover_note = "Click to take this wall down (%s back)." % _back_text(back)
		mat = "down"
	elif tool != "wall" and (edges().has(hover) or (house_edges().has(hover) and not house_gone().has(hover))):
		var c := opening_check(hover, tool)
		hover_ok = bool(c["ok"])
		if not hover_ok:
			hover_note = str(c["why"])
		elif bool(c["undo"]):
			var p := _paid_part(hover, "open", tool)
			var share := float(econ().get("refund", 0.5))
			hover_note = "Click to take the %s out (%s back)." % [label(tool).to_lower(), _back_text([int(round(int(p[0]) * share)), int(p[1])])]
			mat = "down"
		else:
			hover_note = "%s here: %s%s" % [label(tool), "free: the new room's first door" if free_door_room(hover, tool) != "" else cost_line({"open": opening_cost(tool)}, 0), " (the %s comes out: what you paid for it comes back)" % label(str(c["now"])).to_lower() if str(c["now"]) != "wall" else ""]
			mat = "ok"
	else:
		var c := check(hover, tool)
		hover_ok = c["ok"]
		var what := "Wall" if tool == "wall" else "Wall with a %s" % label(tool).to_lower()
		hover_note = ("%s here: %s%s" % [what, cost_line(_parts(tool), int(c["fee"])), " (with %dc for the foundations)" % int(c["fee"]) if int(c["fee"]) > 0 else ""]) if hover_ok else str(c["why"])
		mat = "ok" if hover_ok else "bad"
	_ghost.material_override = _mats[mat]
	main.hud.set_wall_note(hover_note)


## What the Take down tool would do at the pointer: a wall she built or an opening in her house's
## own (the edge nearest), else the laid floor of the room under it. Sets `hover`, the ghost and the note.
## Take down aims at the wall she points at, not at the ground behind it (Alex, 2026-12-01: "the
## take down option didn't work for some walls"). The mouse's ground point is under a standing
## wall only at its foot: anywhere higher up the face, the ray meets the ground up to a wall's
## height beyond it, on another edge or on none. So when the ground point's own edge is nothing of
## hers, the ray is tried against every wall and opening she built, and the nearest one it meets
## answers with its middle. Every other tool keeps the ground point.
func aim(g: Variant, from: Vector3, dir: Vector3) -> Variant:
	if tool != "deconstruct" or main == null:
		return g
	# a wall between the camera and the ground point is what she's pointing at (Alex, 2026-12-05: Take
	# down didn't work on interior walls: the ground behind a partition lies on another edge of hers, so
	# the old "is the ground point's edge hers?" test took the wrong one); the ground point stands only
	# when the ray reaches the ground before any wall, or the wall is further off than it
	var reach := INF
	if g != null:
		reach = (g as Vector3).distance_to(from) + 0.35
	var hit := _ray_wall(from, dir, reach)
	if hit.is_empty():
		return g
	var e := ends(str(hit["k"]))
	var mid: Vector2 = ((e[0] as Vector2) + (e[1] as Vector2)) * 0.5
	return Vector3(mid.x, 0.0, mid.y)


## Every edge Take down can act on: her walls, her openings, and the house's own walls but the front door's.
func takedown_keys() -> Array:
	var out: Array = edges_at(sel_level).keys()
	if sel_level > 0:
		return out
	out.append_array(house_openings().keys())
	for k in house_edges():
		if house_removable(str(k)) and not out.has(k):
			out.append(k)
	return out


## How tall a wall's standing part is now: a wall cut down toward the camera (or its roof lifted) is
## only a stub, so a ray through the air above it isn't pointing at it.
func _stand_h(mid: Vector2) -> float:
	for w in main.walls:
		var t: Node3D = w["tall"]
		if w.has("rect") and (w["rect"] as Rect2).grow(0.05).has_point(mid) and is_instance_valid(t) and t.is_inside_tree() and not t.visible:
			return 0.4
	return float(main.WALL_H)


## The nearest wall or opening of hers a ray meets within `reach`: {"k", "d"}, or {}.
func _ray_wall(from: Vector3, dir: Vector3, reach: float) -> Dictionary:
	var best := {}
	for k in takedown_keys():
		var r := edge_rect(str(k), 0.24)
		var h := _stand_h(r.get_center()) if sel_level == 0 else float(main.WALL_H)
		var box := AABB(Vector3(r.position.x, sel_level * FLOOR_H, r.position.y), Vector3(r.size.x, h, r.size.y))
		var p: Variant = box.intersects_ray(from, dir)
		if p == null:
			continue
		var d := (p as Vector3).distance_to(from)
		if d < reach and (best.is_empty() or d < float(best["d"])):
			best = {"k": str(k), "d": d}
	return best


func _hover_deconstruct(g: Variant) -> void:
	hover = ""
	hover_cells = []
	_ghost.visible = false
	if g == null:
		return
	hover_stairs = ""
	var q := Vector2((g as Vector3).x, (g as Vector3).z)
	var k := lkey(edge_at(g), sel_level)
	var back := [0, 0]
	var what := ""
	var sk := stair_key_at(q, sel_level)
	if sk != "" and not (edges().has(k) and edge_rect(k, 0.9).has_point(q)):
		hover_stairs = sk
		var rec: Dictionary = stairs().get(sk, {})
		var geo: Dictionary = flight_geo(sel_level, Vector2i(int(sk.split(":")[1].split(",")[0]), int(sk.split(":")[1].split(",")[1])), angle_of(rec))
		_show_stairs_ghost(geo, "down")
		hover_ok = true
		hover_note = "Click to take these stairs out (%s back)." % _back_text(_refund_preview(rec.get("paid", stairs_cost())))
		main.hud.set_wall_note(hover_note)
		return
	if edges().has(k):
		var kind := str(edges()[k])
		for part in ["wall", "open"]:
			if part == "open" and kind == "wall":
				continue
			var b := _refund_preview(_paid_part(k, part, kind))
			back = [back[0] + b[0], back[1] + b[1]]
		what = "the wall" if kind == "wall" else "the wall and its %s" % label(kind).to_lower()
	elif house_openings().has(k):
		what = "the %s" % label(str(house_openings()[k])).to_lower()
		back = _refund_preview(_paid_part(k, "open", str(house_openings()[k])))
	elif house_removable(k) and edge_rect(k, 0.7).has_point(q): # the house's own wall only when she points at its foot
		what = "the house's own wall"
	elif k == FRONT_DOOR and edge_rect(k, 0.7).has_point(q):
		hover_ok = false
		hover_note = "That's your front door: it stays."
		main.hud.set_wall_note(hover_note)
		return
	if what != "":
		hover = k
		var e := ends(k)
		var mid: Vector2 = ((e[0] as Vector2) + (e[1] as Vector2)) * 0.5
		var h: bool = e[2]
		(_ghost.mesh as BoxMesh).size = Vector3(STEP, main.WALL_H, 0.24) if h else Vector3(0.24, main.WALL_H, STEP)
		_ghost.position = Vector3(mid.x, main.WALL_H * 0.5 + lvl(k) * FLOOR_H, mid.y)
		_ghost.material_override = _mats["down"]
		_ghost.visible = true
		hover_ok = true
		hover_note = "Click to take down %s (%s back)." % [what, _back_text(back)] if not house_removable(k) or house_openings().has(k) else "Click to take down %s (nothing back: it came with the house)." % what
	else:
		var cells := floor_cells_at(q)
		if not cells.is_empty() and _floor_now(cells[0]) != "planks":
			hover_cells = cells
			hover_ok = true
			hover_note = "Click to take up this floor (what you paid comes back)."
		else:
			hover_ok = false
			hover_note = "Nothing of yours to take down here. Point at a wall or opening you built, or a laid floor."
	main.hud.set_wall_note(hover_note)


## Turns the next flight an eighth of a turn (45 degrees) the way d says: the Level row's button, R and T.
func turn_stairs(d := 1) -> void:
	stair_angle = posmod(stair_angle + d, 8)
	main.hud.show_toast("The flight will climb %s." % ANGLE_NAMES[stair_angle])
	if tool == "stairs" and _last_g != null:
		hover_at(_last_g)


## The see-through copy of a flight at its place (mat: "ok" green, "bad" red, "down" orange), made once and moved.
func _show_stairs_ghost(geo: Dictionary, mat: String) -> void:
	if _stairs_ghost == null or not is_instance_valid(_stairs_ghost):
		_stairs_ghost = Node3D.new()
		_stairs_ghost.name = "StairsGhost"
		main.add_child(_stairs_ghost)
		_stairs_ghost.visible = false
		_stair_steps(_stairs_ghost, true)
	var st: Vector2 = geo["start"]
	var v: Vector2 = geo["v"]
	_stairs_ghost.position = Vector3(st.x, int(geo["l"]) * FLOOR_H, st.y)
	_stairs_ghost.rotation = Vector3(0, atan2(v.x, v.y), 0)
	for c in _stairs_ghost.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).material_override = _mats[mat]
	_stairs_ghost.visible = true
	_ghost.visible = false


func _hide_stairs_ghost() -> void:
	if _stairs_ghost != null and is_instance_valid(_stairs_ghost):
		_stairs_ghost.visible = false


func _hover_stairs(g: Variant) -> void:
	hover = ""
	hover_stairs = ""
	var c := cell_of(Vector2((g as Vector3).x, (g as Vector3).z))
	var chk := check_stairs(c, stair_angle, sel_level)
	hover_ok = bool(chk["ok"])
	_show_stairs_ghost(chk["geo"], "ok" if hover_ok else "bad")
	if hover_ok:
		hover_note = "Stairs up to %s, climbing %s: %s  (R or T turns them)" % [level_name(sel_level + 1), ANGLE_NAMES[stair_angle], cost_line({"stairs": stairs_cost()}, 0)]
	else:
		hover_note = str(chk["why"])
	main.hud.set_wall_note(hover_note)


func _refund_preview(paid: Array) -> Array:
	var share := float(econ().get("refund", 0.5))
	return [int(round(int(paid[0]) * share)), int(paid[1])]


## A click in build mode with a wall tool: the Wall tool builds on the edge or takes one of her walls
## down; the others put their opening in a standing wall (hers or the house's), take it out again,
## or build a new wall with it in.
func click(g: Variant) -> void:
	if g == null:
		return
	if tool == "ground":
		main.buildplus.paint_begin(g)
		return
	if (tool == "floor" or tool == "paint") and main.get("towngrowth") != null and main.towngrowth.tool_click(tool, g, floor_kind if tool == "floor" else paint_kind):
		return # in or on a company of hers: its own floor, its outside colour (town_growth.gd)
	hover_at(g)
	if tool == "stairs":
		var sc := cell_of(Vector2((g as Vector3).x, (g as Vector3).z))
		place_stairs(sc, stair_angle)
		hover_at(g)
		return
	if tool == "deconstruct":
		if hover_stairs != "":
			remove_stairs(hover_stairs)
			hover_stairs = ""
		elif hover != "" and edges().has(hover):
			remove(hover)
		elif hover != "" and house_openings().has(hover):
			set_opening(hover, str(house_openings()[hover])) # the same kind again takes it out
		elif hover != "" and house_removable(hover):
			remove_house(hover) # one of the house's own walls
		elif not hover_cells.is_empty():
			lay_floor(hover_cells, "planks")
		else:
			main.hud.show_toast(hover_note)
		hover_cells = []
	elif tool == "floor":
		lay_floor(floor_cells_at(Vector2((g as Vector3).x, (g as Vector3).z)), floor_kind)
		hover_cells = []
	elif tool == "paint":
		paint(hover_paint, paint_kind)
	elif tool == "wall" and house_gone().has(hover):
		_record_house_restore(hover)
	elif tool == "wall" and edges().has(hover):
		remove(hover)
	elif tool != "wall" and (edges().has(hover) or (house_edges().has(hover) and not house_gone().has(hover))):
		set_opening(hover, tool)
	else:
		place(hover, tool)
	hover_at(g)


# --- the world editor --------------------------------------------------------------------------

## The world editor moved or deleted some of her walls: each goes back on the grid edge nearest
## where it was left (turned a quarter turn, it lies the other way), and deleted ones come down.
## els: [{"edge": key it was, "kind": ..., "pos": Vector3, "yaw": float, "deleted": bool}]
func from_editor(els: Array) -> void:
	var d := {}
	for el in els:
		if el["deleted"]:
			continue
		var h0: bool = str(el["edge"]).ends_with("h")
		var turned := posmod(roundi(float(el["yaw"]) / (PI * 0.5)), 2) == 1
		var h := h0 != turned
		var p: Vector3 = el["pos"]
		var k := key(int(roundf((p.x - STEP * 0.5) / STEP) * STEP), int(roundf(p.z / STEP) * STEP), true) if h \
			else key(int(roundf(p.x / STEP) * STEP), int(roundf((p.z - STEP * 0.5) / STEP) * STEP), false)
		d[k] = el["kind"]
	d.merge(edges_above()) # the floors above the ground aren't in the world editor: they stay as they are
	if d == edges():
		return
	_set_edges(d)
	compute()
	main._rebuild_house()
	main._rebuild_grid()
