extends Node
## Act 1's farm work (Alex's design, 2026-11-12). A new game starts Nora at Gran's farm with no
## pen, no sheep and no money. Gran's note (on the table in the house) leaves her 3 wool and her needles and
## asks for a little rent in the tin each week. Two stray sheep graze past the pond; to keep them
## she buys wood from Steve at Builder's Delight, builds a pen panel by panel (the fence builder, F) and
## crafts a gate (G), then herds them in. Sheep shy away from whoever is herding them: Nora for
## now. Alex is making the dog in a separate chat; it herds by joining `herders`.
##
## Story events fired here (data/scenes/act1.scene): "yarn_bought" (her first yarn from Rosa),
## "wood_bought" (her first wood from Steve), "pen_built" (a closed pen with a gate; the dog's cue),
## "sheep_penned" (both strays inside).
##
## What survives a save lives in Game.flags: "story_farm", "fences" (edge key -> "fence"/"gate"),
## "strays" ([[x, z], ...] still loose), "rent_due" (the day rent is next added), "rent_owed",
## "barn_rent_due" and "barn_rent_owed" (Lars's barn rent, the same way).
## The autotest's sandbox farm (the old pen and three sheep) is put back by reset_sandbox().

const Catalog = preload("res://scripts/catalog.gd")
const World = preload("res://scripts/world.gd")
const Sheep = preload("res://scripts/sheep.gd")
const Data = preload("res://scripts/data.gd")
const PlayUi = preload("res://scripts/play_ui.gd")

const STRAYS_AT := Vector3(13.5, 0, -14.0) # where the two strays graze, east of the pond
const HERD_RADIUS := 2.6 # sheep move off when Nora is this close
const FLEE_SPEED := 1.7
const NOTE_ITEM := "gran_note"
## The note Gran left on the table. A DRAFT for Alex.
const NOTE_TEXT := """My darling Nora,

By the time you read this I'll be in Florida at your great-aunt Dot's, sitting in her garden with my feet up, complaining about the heat. The doctor says my chest can't take another winter in this valley, and for once I've done as I'm told.

So the house is yours to look after while I'm gone: the third stair that creaks, the roses that sulk every June, the chair by the fire that still remembers the shape of me. Keep it warm for me.

Put a little in the tin each week, for the house. Not because it needs the money. Because a home you pay into is a home you stay in.

My needles are by the rocking chair, with the last of my wool. Make something with your hands. It always helped me. It will help you. When the wool runs out, Rosa at the Yarn Barn has more.

The beds out front are still dug. Steve at Builder's Delight sells seed: grow yourself some supper.

Whatever happened out there, love, it stays out there. In here it's just you and the kettle.

I'll write. Barbara brings the post up the lane at nine every morning, so mind you look in the box.

All my love, always,
Gran"""
## The note folded inside Gran's seed tin. A DRAFT for Alex.
const SEED_NOTE := """Nora love,

These are the last of my seeds. The turnips are quick: dig a bed, plant them in the morning and they're ready by supper. The pumpkins take their time but keep all winter.

You'll need a hoe to break the ground. Mine finally went to pieces, so see Steve at Builder's Delight. He has everything for the house, and he won't overcharge you.

Gran x"""

var main: Node
var ui: PlayUi
const UNDO_MAX := 40
var undo_stack: Array = [] # {"op": "place"|"remove", "key", "kind"}: the pen builder's undo
var takeup := false # the Take up tool: a left click removes the piece too (right click always does)
var fences := {} # "x,z,h" (from x,z to x+1,z) or "x,z,v" (to x,z+1) -> "fence" or "gate"
var pen_cells := {} # Vector2i -> true: the 1 m cells inside the pen ({} = no pen yet)
var pens: Array = [] # every pen's inner Rect2, the biggest (the pen, where the sheep live) first
var pen_caps: Array = [] # how many each pen in `pens` holds (_pen_cap), same order
var pen_comps: Array = [] # each pen's cells (Vector2i -> true), same order, so a cell finds its pen
var pen_inner := Rect2() # the largest rectangle of the pen's cells: where penned sheep graze
var strays: Array = [] # the loose sheep, not yet penned
var herders: Array = [] # what the sheep move away from (Nora; the dog joins when it's in)
var building := false # the fence builder is on
const GATE_REACH := 1.8 # metres from a gate's middle at which it swings open for someone
var tool := "fence" # what a click puts down: "fence" or "gate"
var tin: Node3D # Gran's tin on the table: pay the rent
var seed_tin: Node3D # Gran's seed tin on the kitchen counter, until she opens it
var note_prop: Node3D
var _fence_root: Node3D
var _blocks: Array = [] # Rect2s this file added to main.grid_blockers
var _ghost: Node3D
var _hover = null # the edge key under the mouse in the builder
var _hidden_pen := false
var _sandbox_pen := Rect2()
var _last_sel := ""
var _save_t := 0.0
var _settle_t := 0.0
var _econ := {}
var _ui_sig := ""


func _ready() -> void:
	_econ = Data.load_json("economy").get("story", {})
	_sandbox_pen = main.pen_rect
	_fence_root = Node3D.new()
	_fence_root.name = "Fences"
	main.add_child(_fence_root)
	herders = [main.player]
	ui = PlayUi.new()
	ui.home = self
	add_child(ui)
	_build_ghost()
	Game.day_started.connect(_on_day)
	# villagers with a round to walk (the postman)
	for d in Data.villagers():
		if d.has("route"):
			var v = main._villager(str(d["id"]))
			if v:
				v.route = d["route"]
				v._next_stop()


func econ(key: String, default: int) -> int:
	return int(_econ.get(key, default))


func story_farm() -> bool:
	return Game.flag("story_farm") == true


func has_pen() -> bool:
	return not pen_cells.is_empty()


# --- the story farm --------------------------------------------------------------------

## A new game's Act 1: Gran's farm as Nora finds it. Called before the opening scene plays.
func start_story() -> void:
	Game.set_flag("story_farm")
	Game.coins = 0
	for id in ["wool", "turnip", "pumpkin", "sweater", "turnip_seeds", "pumpkin_seeds", "leaves"]:
		Game.inv.erase(id)
	Game.sheep_count = 0
	Game.flags.erase("fences")
	Game.flags.erase("home_pen")
	Game.flags.erase("strays")
	apply()


## Puts the story farm in place: after start_story, or after loading a game that has it.
func apply() -> void:
	if not story_farm():
		return
	if not _hidden_pen and World.pen and is_instance_valid(World.pen):
		World.pen.visible = false
		for r in World.pen_blocks:
			main.grid_blockers.erase(r)
			main.place_blockers.erase(r)
		# the old pen's no-build ground goes with it (Alex, 2026-12-07: a fence wouldn't go down by the house)
		while main.place_blockers.has((main.PEN as Rect2).grow(0.3)):
			main.place_blockers.erase((main.PEN as Rect2).grow(0.3))
		if main.god != null:
			main.place_blockers.erase(main.god._pen_place)
		_hidden_pen = true
	while main.sheep_list.size() > Game.sheep_count:
		var s = main.sheep_list.pop_back()
		s.queue_free()
	fences = {}
	var saved = Game.flag("fences", {})
	if saved is Dictionary:
		for k in saved:
			fences[str(k)] = str(saved[k])
	_rebuild_fences()
	for s in main.sheep_list:
		_put_in_pen(s)
	for s in strays:
		if is_instance_valid(s):
			s.queue_free()
	strays.clear()
	var loose = Game.flag("strays", [])
	if loose is Array:
		for p in loose:
			_add_stray(Vector3(float(p[0]), 0, float(p[1])), int(p[2]) if (p as Array).size() > 2 else 0)
	_place_note_and_tin()
	ui.refresh()


## The autotest's sandbox farm again: the old pen, three sheep, no fences or strays.
func reset_sandbox() -> void:
	Game.flags.erase("story_farm")
	Game.flags.erase("fences")
	Game.flags.erase("home_pen")
	Game.flags.erase("strays")
	set_builder(false)
	fences = {}
	_rebuild_fences()
	for s in strays:
		if is_instance_valid(s):
			s.queue_free()
	strays.clear()
	if _hidden_pen and World.pen and is_instance_valid(World.pen):
		World.pen.visible = true
		for r in World.pen_blocks:
			main.grid_blockers.append(r)
			main.place_blockers.append(r)
		if main.god != null and main.god._pen_place.size != Vector2.ZERO:
			main.place_blockers.append(main.god._pen_place)
		_hidden_pen = false
	main.pen_rect = _sandbox_pen
	Game.sheep_count = Game.START_SHEEP # exactly three: Act 1 pens two strays (Rowan's task)
	while main.sheep_list.size() > Game.sheep_count:
		main.sheep_list.pop_back().queue_free()
	for s in main.sheep_list:
		s.pen = Rect2(main.pen_rect.position + Vector2(0.7, 0.7), main.pen_rect.size - Vector2(1.4, 1.4))
		s.place(Vector3(main.pen_rect.get_center().x, 0, main.pen_rect.get_center().y), false)
	while main.sheep_list.size() < Game.sheep_count:
		main._add_sheep()
	for n in [note_prop, tin]:
		if n and is_instance_valid(n):
			n.queue_free()
	note_prop = null
	tin = null
	main._rebuild_grid()
	ui.refresh()


# --- fences ----------------------------------------------------------------------------

static func edge_key(x: int, z: int, horizontal: bool) -> String:
	return "%d,%d,%s" % [x, z, "h" if horizontal else "v"]


static func edge_ends(key: String) -> Array:
	var p := key.split(",")
	var a := Vector2(float(p[0]), float(p[1]))
	return [a, a + (Vector2(1, 0) if p[2] == "h" else Vector2(0, 1))]


## The grid edge nearest a point on the ground.
static func nearest_edge(g: Vector3) -> String:
	var dh := absf(g.z - roundf(g.z)) # to the nearest east-west line
	var dv := absf(g.x - roundf(g.x))
	if dh <= dv:
		return edge_key(floori(g.x), roundi(g.z), true)
	return edge_key(roundi(g.x), floori(g.z), false)


## Why a panel can't go on this edge ("" if it can).
func edge_problem(key: String) -> String:
	var ends := edge_ends(key)
	var mid: Vector2 = (ends[0] + ends[1]) * 0.5
	if main.land != null:
		if not main.land.owns(mid): # her land: round the house, Gary's plots, Steve's squares (land.gd)
			return main.land.line("not_yours", "That's not your land. Gary at Willow Homes sells land.")
	elif not main.LOT.grow(-1.0).has_point(mid) and not _on_plot(mid): # her farm, or a plot of hers (2026-12-01)
		return "That's off your land."
	if main.house_rect().grow(0.6).has_point(mid):
		return "Too close to the house."
	for r in main.grid_blockers:
		if _blocks.has(r):
			continue
		if (r as Rect2).grow(0.15).has_point(mid):
			return "Something's in the way."
	for f in main.furniture:
		if not f.is_flat() and (f.footprint() as Rect2).grow(0.1).has_point(mid):
			return "Something's in the way."
	for p in main.plots:
		if Rect2(p.position.x - 0.6, p.position.z - 0.6, 1.2, 1.2).has_point(mid):
			return "That's a vegetable bed."
	return ""


## Whether a point is on a plot she bought from Gary (house_builder.gd): fences go there too.
func _on_plot(q: Vector2) -> bool:
	return main.builder != null and main.builder.plot_at(q) != ""


## The ground pens are looked for on: her farm, and out to every plot she owns.
func _pen_ground() -> Rect2:
	var lot: Rect2 = main.LOT
	if main.builder != null:
		for id in main.builder.owned():
			var p: Dictionary = main.builder.plot_def(str(id))
			if not p.is_empty():
				lot = lot.merge(main.builder.plot_rect(p).grow(1.0))
	if main.land != null: # her home land and the land she bought from Steve (land.gd)
		lot = lot.merge(main.land.home_rect().grow(1.0))
		for r in main.land.bought():
			lot = lot.merge((r as Rect2).grow(1.0))
	return lot


## Puts a fence panel (1 wood) or a gate (2 wood, `gate_wood`; Alex, 2026-12-03: no crafting) on an edge.
## A gate crafted in an older save is used first. Returns what went wrong, or "".
func place(key: String, kind: String, record := true) -> String:
	if fences.has(key):
		return "There's already a %s there." % fences[key]
	var why := edge_problem(key)
	if why != "":
		return why
	if kind == "gate":
		if not Game.take_item("gate") and not Game.take_item("wood", econ("gate_wood", 2)):
			return "A gate takes %d wood. Steve sells wood, or fell a tree with an axe." % econ("gate_wood", 2)
	elif not Game.take_item("wood", econ("fence_wood", 1)):
		return "You need wood. Steve at Builder's Delight sells it."
	fences[key] = kind
	if record:
		_push_undo({"op": "place", "key": key, "kind": kind})
	_changed()
	return ""


## Takes a panel or gate back up, and gives back what it cost in full: a panel's wood as wood, a
## gate as the gate (Alex, 2026-11-29: she made mistakes and couldn't delete them).
func remove(key: String, record := true, toast := true) -> bool:
	if not fences.has(key):
		return false
	var kind := str(fences[key])
	Game.add_item("wood", econ("gate_wood", 2) if kind == "gate" else econ("fence_wood", 1))
	fences.erase(key)
	if record:
		_push_undo({"op": "remove", "key": key, "kind": kind})
	_changed()
	if toast and main.hud != null:
		main.hud.show_toast("Took the gate up: it's back in your bag." if kind == "gate" else "Took the panel up: +%d wood back (all of it)." % econ("fence_wood", 1))
	return true


## Her last UNDO_MAX placements and removals in the pen builder, newest last.
func _push_undo(d: Dictionary) -> void:
	undo_stack.append(d)
	while undo_stack.size() > UNDO_MAX:
		undo_stack.pop_front()


## Takes back her last fence piece or removal (Ctrl/Cmd+Z, or the bar's Undo), with exactly what
## it cost: the wood (or gate) back after a placement, taken out of her bag again after a removal.
func undo() -> bool:
	if undo_stack.is_empty():
		main.hud.show_toast("Nothing to undo.")
		return false
	var u: Dictionary = undo_stack.pop_back()
	var key := str(u["key"])
	var kind := str(u["kind"])
	if str(u["op"]) == "place":
		if remove(key, false, false):
			main.hud.show_toast("Undid the %s." % ("gate" if kind == "gate" else "panel"))
			return true
		return false
	var why := place(key, kind, false)
	if why != "":
		undo_stack.append(u)
		main.hud.show_toast(why)
		return false
	main.hud.show_toast("Put the %s back." % ("gate" if kind == "gate" else "panel"))
	return true


## A gate she closed from its menu (Alex, 2026-12-03: "When hovering over a gate, add option to close
## it"): Game.flags["gates_shut"] (edge key -> 1). Shut, it doesn't swing for anyone, the walking grid
## takes it as fence and a stray can't slip through it, until she opens it again from the same menu.
## Open is the gate as it always was: it swings for her, the dogs and what follows him, and shuts
## behind them (penned animals never pass a gate, wild_animal.gd), so there is no "latched open".
func gate_shut(key: String) -> bool:
	var shut = Game.flag("gates_shut", {})
	return fences.get(key, "") == "gate" and shut is Dictionary and (shut as Dictionary).has(key)


func set_gate_shut(key: String, shut: bool) -> void:
	if fences.get(key, "") != "gate" or gate_shut(key) == shut:
		return
	var d: Dictionary = (Game.flag("gates_shut", {}) as Dictionary).duplicate() if Game.flag("gates_shut", {}) is Dictionary else {}
	if shut:
		d[key] = 1
	else:
		d.erase(key)
	Game.set_flag("gates_shut", d)
	_rebuild_fences()
	if main.hud != null:
		main.hud.show_toast(gate_line("closed" if shut else "opened"))


func gate_line(id: String) -> String:
	var lines = _econ.get("gate_lines", {})
	return str((lines as Dictionary).get(id, id)) if lines is Dictionary else id


## The rect a fence edge blocks on the walking grid: a panel's is short of its posts (the grid grows
## it by 0.2 m, which meets the next panel), a shut gate's runs post to post so no cell is left open.
static func _edge_block(a: Vector2, b: Vector2, full := false) -> Rect2:
	var along := (b - a).abs()
	var inset := 0.0 if full else 0.25
	var len_share := 1.0 if full else 0.5
	return Rect2(minf(a.x, b.x) + along.x * inset - 0.08 * along.y, minf(a.y, b.y) + along.y * inset - 0.08 * along.x,
		along.x * len_share + 0.16 * along.y, along.y * len_share + 0.16 * along.x)


func _changed() -> void:
	Game.set_flag("fences", fences.duplicate())
	_rebuild_fences()
	ui.refresh()
	if has_pen() and Game.flag("act1_wood") == true and Game.flag("pen_done") != true and not main.story.is_playing():
		Game.set_flag("pen_done")
		main.hud.show_toast("The pen is closed, with a gate. That'll hold them.")
		set_builder(false)
		main.story.trigger("event", "pen_built")


func _rebuild_fences() -> void:
	for c in _fence_root.get_children():
		c.queue_free()
	for r in _blocks:
		main.grid_blockers.erase(r)
		main.place_blockers.erase(r)
	_blocks.clear()
	# a gate taken up (the builder, its undo, a kit's undo, a new game) forgets that it was shut
	var shut_now = Game.flag("gates_shut", {})
	if shut_now is Dictionary and not (shut_now as Dictionary).is_empty():
		var keep := {}
		for k in shut_now:
			if fences.get(str(k), "") == "gate":
				keep[str(k)] = 1
		if keep.size() != (shut_now as Dictionary).size():
			if keep.is_empty():
				Game.flags.erase("gates_shut")
			else:
				Game.set_flag("gates_shut", keep)
	var posts := {}
	for key in fences:
		var ends := edge_ends(key)
		var a: Vector2 = ends[0]
		var b: Vector2 = ends[1]
		var yaw := atan2(-(b.y - a.y), b.x - a.x)
		for p in [a, b]:
			var pk := Vector2i(roundi(p.x), roundi(p.y))
			if not posts.has(pk):
				posts[pk] = true
				var post := Catalog.model(World.PEN_POST, _fence_root)
				if post:
					post.position = Vector3(p.x, 0, p.y)
					post.rotation.y = yaw
				else:
					Catalog.box(_fence_root, Vector3(0.12, 0.9, 0.12), Vector3(p.x, 0.45, p.y), Color(0.5, 0.38, 0.25))
		if fences[key] == "gate":
			var hinge := _gate(a, yaw)
			hinge.set_meta("key", key)
			_fence_root.add_child(hinge)
			var spot := _Pickable.new() # its own click box, still while the gate swings
			spot.home = self
			spot.kind = "gate"
			spot.key = key
			spot.position = Vector3((a.x + b.x) * 0.5, 0, (a.y + b.y) * 0.5)
			spot.rotation.y = yaw
			_fence_root.add_child(spot)
			spot.add_hitbox(Vector3(0.9, 0.85, 0.22))
			if gate_shut(key):
				var g := _edge_block(a, b, true)
				_blocks.append(g)
				main.grid_blockers.append(g)
				main.place_blockers.append(g)
			continue
		var rails := Catalog.model(World.PEN_RAILS, _fence_root)
		if rails:
			rails.position = Vector3(a.x, 0, a.y)
			rails.rotation.y = yaw
		else:
			var mid := (a + b) * 0.5
			for y in [0.35, 0.7]:
				Catalog.box(_fence_root, Vector3(1.0, 0.07, 0.05), Vector3(mid.x, y, mid.y), Color(0.62, 0.48, 0.32), Vector3(0, rad_to_deg(yaw), 0))
		# a thin box along the panel, short of the posts: the path grid grows it by 0.2 m, which closes
		# the gap to the next panel but leaves a gate's metre open to walk through
		var along := (b - a).abs()
		var r := Rect2(minf(a.x, b.x) + along.x * 0.25 - 0.08 * along.y, minf(a.y, b.y) + along.y * 0.25 - 0.08 * along.x,
			along.x * 0.5 + 0.16 * along.y, along.y * 0.5 + 0.16 * along.x)
		_blocks.append(r)
		main.grid_blockers.append(r)
		main.place_blockers.append(r)
	main._rebuild_grid()
	_find_pen()


## A plank gate on its hinge post: three boards and a brace. (Boxes until the farm props have a gate model.)
func _gate(a: Vector2, yaw: float) -> Node3D:
	var hinge := Node3D.new()
	hinge.name = "Gate"
	hinge.position = Vector3(a.x, 0, a.y)
	# found by this meta, never by name: a second "Gate" added beside one still being freed is renamed by
	# Godot, and the gates of a pen built later never swung (Alex, 2026-12-02)
	hinge.set_meta("mid", Vector3(a.x + cos(yaw) * 0.5, 0, a.y - sin(yaw) * 0.5))
	hinge.rotation.y = yaw
	var wood := Color(0.6, 0.45, 0.3)
	for y in [0.25, 0.5, 0.75]:
		Catalog.box(hinge, Vector3(0.88, 0.09, 0.04), Vector3(0.5, y, 0), wood)
	for x in [0.1, 0.9]:
		Catalog.box(hinge, Vector3(0.07, 0.72, 0.05), Vector3(x, 0.5, 0), wood.darkened(0.15))
	Catalog.box(hinge, Vector3(0.95, 0.07, 0.035), Vector3(0.5, 0.5, 0.03), wood.darkened(0.1), Vector3(0, 0, 32))
	return hinge


## Which cells the fences close in. Every closed-in patch of at least four cells with a gate in its
## fence is a pen (Alex, 2026-11-15: she can build many, and each holds four animals: wildlife.gd);
## the biggest is the pen, where her sheep live.
func _find_pen() -> void:
	pen_cells = {}
	pen_inner = Rect2()
	pens = []
	pen_caps = []
	pen_comps = []
	if fences.is_empty():
		_after_pen_change()
		return
	var lot: Rect2 = _pen_ground()
	var x0 := floori(lot.position.x)
	var z0 := floori(lot.position.y)
	var w := ceili(lot.size.x)
	var h := ceili(lot.size.y)
	var outside := {}
	var todo: Array = []
	for i in w:
		for j in h:
			if i == 0 or j == 0 or i == w - 1 or j == h - 1:
				outside[Vector2i(i, j)] = true
				todo.append(Vector2i(i, j))
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for n in _open_neighbours(c, x0, z0, w, h):
			if not outside.has(n):
				outside[n] = true
				todo.append(n)
	var seen := {}
	var best := {}
	var home := {} # the pen her flock already lives in (Game.flags["home_pen"]: a cell of it), if it still stands
	var home_cell: Variant = null
	var hp := str(Game.flag("home_pen", ""))
	if hp != "":
		home_cell = Vector2i(int(hp.get_slice(",", 0)), int(hp.get_slice(",", 1)))
	var found: Array = [] # every pen's cells
	for i in w:
		for j in h:
			var c := Vector2i(i, j)
			if outside.has(c) or seen.has(c):
				continue
			var comp := {}
			var stack := [c]
			seen[c] = true
			var gated := false
			while not stack.is_empty():
				var q: Vector2i = stack.pop_back()
				comp[Vector2i(q.x + x0, q.y + z0)] = true
				for n in _open_neighbours(q, x0, z0, w, h):
					if not seen.has(n) and not outside.has(n):
						seen[n] = true
						stack.append(n)
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if fences.get(_edge_between(q, q + d, x0, z0), "") == "gate":
						gated = true
			if gated and comp.size() >= 4:
				found.append(comp)
				if home_cell != null and comp.has(home_cell):
					home = comp
				# the biggest, a pen on the farm before one out on a plot
				var on_farm: bool = main.LOT.has_point(Vector2(comp.keys()[0]) + Vector2(0.5, 0.5))
				var best_farm: bool = not best.is_empty() and main.LOT.has_point(Vector2(best.keys()[0]) + Vector2(0.5, 0.5))
				if best.is_empty() or (on_farm and not best_farm) or (on_farm == best_farm and comp.size() > best.size()):
					best = comp
	# her flock's pen stays her flock's pen: a second, bigger one (a farm bought in Build & Buy,
	# buildings.gd) is one more pen, not a new home for every sheep (2026-12-01)
	if not home.is_empty():
		best = home
	elif not best.is_empty():
		var c0: Vector2i = best.keys()[0]
		Game.set_flag("home_pen", "%d,%d" % [c0.x, c0.y])
	pen_cells = best
	pen_inner = _largest_rect(best)
	found.sort_custom(func(a, b): return (a as Dictionary).size() > (b as Dictionary).size())
	if not best.is_empty():
		pens.append(pen_inner)
		pen_comps.append(best)
	for comp in found:
		if comp != best:
			pens.append(_largest_rect(comp))
			pen_comps.append(comp)
	for comp in pen_comps:
		pen_caps.append(_pen_cap(comp))
	_after_pen_change()


## How many animals a pen holds (Alex, 2026-12-05): any closed shape with a gate is a pen; it holds
## its fence edges used (panels and the gate, one each, round the shape's outside) divided by
## `pen_fence_per_place` in data/wildlife.json (4), never more than its 1 m cells, at least `pen_min`.
func _pen_cap(comp: Dictionary) -> int:
	var edges := 0
	for c in comp:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not comp.has(c + d) and fences.has(_edge_between(c, c + d, 0, 0)):
				edges += 1
	var wl: Dictionary = main.wildlife.data if main.wildlife != null else {}
	var per := maxi(1, int(wl.get("pen_fence_per_place", 4)))
	return maxi(int(wl.get("pen_min", 1)), mini(int(edges / per), comp.size()))


## The index in `pens` of the pen holding this 1 m cell, -1 if none.
func pen_at_cell(c: Vector2i) -> int:
	for i in pen_comps.size():
		if (pen_comps[i] as Dictionary).has(c):
			return i
	return -1


func _after_pen_change() -> void:
	if has_pen():
		main.pen_rect = pen_inner.grow(0.6)
		for s in main.sheep_list:
			s.pen = pen_inner
			# the pen was edited under her (a fence line through it, a panel taken up): a sheep left outside
			# the flock's pen is set back in it, not walked straight through the fence (Alex, 2026-12-06)
			if not s.housed and not s.heading_in and s.route.is_empty() and not s.has_meta("loose") and not in_pen(s.position):
				_put_in_pen(s)
	elif story_farm():
		main.pen_rect = Rect2(-100, -100, 1, 1)


## The edge between two neighbouring cells (in lot cell coordinates).
static func _edge_between(a: Vector2i, b: Vector2i, x0: int, z0: int) -> String:
	if a.y == b.y:
		return edge_key(maxi(a.x, b.x) + x0, a.y + z0, false)
	return edge_key(a.x + x0, maxi(a.y, b.y) + z0, true)


func _open_neighbours(c: Vector2i, x0: int, z0: int, w: int, h: int) -> Array:
	var out := []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = c + d
		if n.x < 0 or n.y < 0 or n.x >= w or n.y >= h:
			continue
		if fences.has(_edge_between(c, n, x0, z0)):
			continue # fences and gates both close a pen in
		out.append(n)
	return out


## The biggest rectangle made only of the pen's cells, inset from the fences.
static func _largest_rect(cells: Dictionary) -> Rect2:
	if cells.is_empty():
		return Rect2()
	var lo := Vector2i(1 << 20, 1 << 20)
	var hi := Vector2i(-(1 << 20), -(1 << 20))
	for c in cells:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	var best := Rect2i()
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			for x1 in range(x, hi.x + 1):
				for z1 in range(z, hi.y + 1):
					var area := (x1 - x + 1) * (z1 - z + 1)
					if area <= best.get_area():
						continue
					var full := true
					for i in range(x, x1 + 1):
						for j in range(z, z1 + 1):
							if not cells.has(Vector2i(i, j)):
								full = false
								break
						if not full:
							break
					if full:
						best = Rect2i(x, z, x1 - x + 1, z1 - z + 1)
	return Rect2(Vector2(best.position) + Vector2(0.45, 0.45), Vector2(best.size) - Vector2(0.9, 0.9))


func in_pen(p: Vector3) -> bool:
	return pen_cells.has(Vector2i(floori(p.x), floori(p.z)))


func _put_in_pen(s) -> void:
	if not has_pen():
		return
	s.pen = pen_inner
	if not pen_inner.grow(0.3).has_point(Vector2(s.position.x, s.position.z)):
		s.place(Vector3(randf_range(pen_inner.position.x, pen_inner.end.x), 0, randf_range(pen_inner.position.y, pen_inner.end.y)), false)


# --- the fence builder -----------------------------------------------------------------

## Build & Buy's Fences button and F in build mode: the pen builder on or off, or why not.
func toggle_builder() -> void:
	if building:
		set_builder(false)
		return
	var why := builder_problem()
	if why != "":
		main.hud.show_toast(why)
		return
	if main.ghost:
		main._cancel_ghost()
	if main.builder != null and main.builder.tool != "":
		main.builder.set_tool("")
	set_builder(true)


## "" when she can lay fences now, else the reason.
func builder_problem() -> String:
	if main.story.is_playing():
		return "Not during a scene."
	if not story_farm():
		return "This farm's pen is already built."
	if Game.flag("act1_wood") != true:
		return "You need wood for fences first: Steve sells it, or fell a tree with an axe."
	return ""


func set_builder(on: bool) -> void:
	if on and (main.story.is_playing() or not story_farm()):
		return
	building = on
	_ghost.visible = false
	_hover = null
	if on:
		main.hud.show_toast("Pen builder.  Click: a panel (1 wood)  ·  T: a gate (2 wood)  ·  Right click: take one up  ·  Ctrl/Cmd+Z: undo  ·  F: done")
	ui.refresh()


func _build_ghost() -> void:
	_ghost = Node3D.new()
	_ghost.visible = false
	main.add_child(_ghost)
	var bar := Catalog.box(_ghost, Vector3(1.0, 0.75, 0.08), Vector3(0.5, 0.42, 0), Color(0.6, 0.95, 0.5))
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.6, 0.95, 0.5, 0.45)
	bar.material_override = m
	_ghost.set_meta("bar", bar)


func _update_ghost(mpos: Vector2) -> void:
	var g = main._ground_point(mpos)
	if g == null:
		_ghost.visible = false
		_hover = null
		return
	_hover = nearest_edge(g)
	var ends := edge_ends(_hover)
	var a: Vector2 = ends[0]
	var b: Vector2 = ends[1]
	_ghost.position = Vector3(a.x, 0, a.y)
	_ghost.rotation.y = atan2(-(b.y - a.y), b.x - a.x)
	_ghost.visible = true
	var ok: bool = fences.has(_hover) or edge_problem(_hover) == ""
	var col := Color(0.6, 0.95, 0.5, 0.45) if ok else Color(0.95, 0.4, 0.35, 0.45)
	if fences.has(_hover):
		col = Color(0.95, 0.8, 0.4, 0.45) # right-click takes this one up
	((_ghost.get_meta("bar") as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = col


func _unhandled_input(e: InputEvent) -> void:
	if main.story.is_playing() or main.sleeping or main.title_on:
		return
	if e is InputEventKey and e.pressed and not e.echo:
		var kc: Key = e.keycode if e.keycode != KEY_NONE else e.physical_keycode
		if main._autotest_dir != "" and not e.has_meta("ke_test"):
			return
		match kc:
			KEY_F:
				# fences are laid only from Build & Buy (Alex, 2026-12-01): F there, or its Fences button
				if building or main.mode == main.Mode.BUILD:
					toggle_builder()
					get_viewport().set_input_as_handled()
			KEY_Z:
				if building and (e as InputEventKey).is_command_or_control_pressed():
					undo()
					get_viewport().set_input_as_handled()
			KEY_T:
				if building:
					# T cycles fence, gate, take up (Alex, 2026-12-01)
					if takeup:
						takeup = false
						tool = "fence"
					elif tool == "fence":
						tool = "gate"
					else:
						takeup = true
					ui.refresh()
					get_viewport().set_input_as_handled()
			KEY_ESCAPE:
				if building:
					set_builder(false)
					get_viewport().set_input_as_handled()
				elif ui.is_open():
					ui.close_all()
					get_viewport().set_input_as_handled()
		return
	if not building:
		return
	if main._autotest_dir != "" and e is InputEventMouse:
		return
	if e is InputEventMouseMotion:
		_update_ghost((e as InputEventMouseMotion).position)
		if (e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT and _hover != null and not takeup and not fences.has(_hover):
			place(_hover, tool) # drag to lay a run of panels
	elif e is InputEventMouseButton and e.pressed:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_update_ghost(mb.position)
			if _hover != null and takeup:
				if not remove(_hover):
					main.hud.show_toast("Nothing to take up there.")
			elif _hover != null:
				var why := place(_hover, tool)
				if why != "" and not fences.has(_hover):
					main.hud.show_toast(why)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_update_ghost(mb.position)
			if _hover != null:
				remove(_hover)
			get_viewport().set_input_as_handled()


# --- crafting --------------------------------------------------------------------------

func recipes() -> Array:
	return Data.load_json("recipes").get("recipes", [])


func can_craft(r: Dictionary) -> bool:
	var needs: Dictionary = r.get("needs", {})
	for id in needs:
		if Game.count(str(id)) < int(needs[id]):
			return false
	return true


func craft(id: String) -> bool:
	for r in recipes():
		if str(r["id"]) == id and can_craft(r):
			var needs: Dictionary = r["needs"]
			for item in needs:
				Game.take_item(str(item), int(needs[item]))
			Game.add_item(id)
			main.hud.show_toast("Made: %s" % str(r["name"]))
			if main.audio:
				main.audio.play("journal", -10.0)
			ui.refresh()
			return true
	return false


# --- the strays and herding ------------------------------------------------------------

## The strays come to graze east of the pond (@farm strays in the story): `strays` in
## data/economy.json "story" (two: four on 2026-11-20, back to two on 2026-11-24, Alex: "keep the economy as-is").
func spawn_strays(n := -1) -> void:
	if n < 0:
		n = econ("strays", 2)
	for i in n:
		_add_stray(STRAYS_AT + Vector3((i % 2) * 1.6 - 0.8, 0, (i / 2) * 1.4 + (i % 2) * 0.5))
	_save_strays()


func _add_stray(p: Vector3, stars := 0) -> void:
	var s = Sheep.new()
	s.stars = stars if stars > 0 else Game.roll_flock_stars() # her own stars, kept with her place (stars.gd)
	s.position = p
	s.pen = Rect2(p.x - 1.5, p.z - 1.5, 3.0, 3.0)
	s.set_meta("stray", true)
	main.add_child(s)
	strays.append(s)


func _save_strays() -> void:
	var out := []
	for s in strays:
		if is_instance_valid(s):
			out.append([snappedf(s.position.x, 0.01), snappedf(s.position.z, 0.01), int(s.stars)])
	Game.set_flag("strays", out)


func _process(delta: float) -> void:
	_swing_gates(delta)
	if not story_farm():
		return
	_herd(delta)
	_save_t -= delta
	if _save_t <= 0.0:
		_save_t = 2.0
		if not strays.is_empty():
			_save_strays()
	_settle_t -= delta
	if _settle_t <= 0.0:
		_settle_t = 1.0
		var sig := "%s|%s|%s|%s" % [building, Game.flag("act1_wood") == true, Game.count("wood") + Game.count("gate") > 0, main.story.is_playing()]
		if sig != _ui_sig: # the reminder buttons come and go with the story and her bag
			_ui_sig = sig
			ui.refresh()
		for s in main.sheep_list: # a sheep Rosa sold her stands in the pen, wherever it is
			if not s.housed and not s.heading_in and s.route.is_empty() and not s.has_meta("loose"): # loose: a sore man's prank (partners.gd)
				_put_in_pen(s)
	# the note in her hand: open it to read
	var sel: String = main.hud.selected_item()
	if sel != _last_sel:
		_last_sel = sel
		if sel == NOTE_ITEM:
			ui.show_note(NOTE_TEXT)

## Every gate swings open while strays are loose or someone is walking through it; runs on any farm,
## not only the story farm, since a pen she builds herself has gates on an old save too.
func _swing_gates(delta: float) -> void:
	# the gate stands open while there are strays to bring in
	var walkers := _gate_walkers()
	for g in _fence_root.get_children():
		if g.has_meta("mid"):
			var open_for: bool = not strays.is_empty() or (main.partners != null and main.partners.loose_out()) # a stray, or a sheep a sore man let out
			var mid: Vector3 = g.get_meta("mid", g.position)
			var shut := gate_shut(str(g.get_meta("key", ""))) # she closed it: shut for everyone
			if shut:
				open_for = false
			for w in ([] if shut else walkers):
				if w != null and is_instance_valid(w) and (w as Node3D).visible and Vector2(w.position.x - mid.x, w.position.z - mid.z).length() < GATE_REACH:
					open_for = true
					break
			var want := -1.35 if open_for else 0.0
			var base: float = g.get_meta("yaw", g.rotation.y)
			g.set_meta("yaw", base)
			g.rotation.y = lerp_angle(g.rotation.y, base + want, 1.0 - exp(-delta * 3.0))


## Strays shy away from whoever is herding them; one that ends up inside the pen is home.
func _herd(_delta: float) -> void:
	_flock_from_wild()
	for s in strays.duplicate():
		if not is_instance_valid(s):
			strays.erase(s)
			continue
		var push := Vector3.ZERO
		for h in herders:
			if h == null or not is_instance_valid(h):
				continue
			var r: float = h.scare_radius() if h.has_method("scare_radius") else HERD_RADIUS
			var away: Vector3 = s.position - h.position
			away.y = 0.0
			var d := away.length()
			if d < r and d > 0.01:
				push += away / d * (1.0 - d / r + 0.35)
		if push != Vector3.ZERO:
			var dir := _free_dir(s.position, push.normalized())
			if dir != Vector3.ZERO:
				s.flee = dir * FLEE_SPEED * clampf(push.length(), 0.5, 1.0)
				s.pen = Rect2(s.position.x - 0.7, s.position.z - 0.7, 1.4, 1.4) # she grazes where she's driven to
		if has_pen() and in_pen(s.position) and pen_inner.grow(0.4).has_point(Vector2(s.position.x, s.position.z)):
			_pen_stray(s)


## The way she can go: straight away, or turned a little either side if a fence, a wall or the
## edge of the farm is in the way. Gates are open while she's loose.
func _free_dir(from: Vector3, dir: Vector3) -> Vector3:
	for turn in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
		var d := dir.rotated(Vector3.UP, turn)
		var to := from + d * 0.7
		if not main.LOT.grow(-0.5).has_point(Vector2(to.x, to.z)):
			continue
		if not main._walkable(main._cell(to)):
			continue
		if _crosses_fence(from, from + d * 0.35):
			continue
		return d
	return Vector3.ZERO


## Any fence or gate between a and b: a penned animal never walks through one (wild_animal.gd).
func crosses_any_fence(a: Vector3, b: Vector3) -> bool:
	for key in fences:
		var ends := edge_ends(key)
		if Geometry2D.segment_intersects_segment(Vector2(a.x, a.z), Vector2(b.x, b.z), ends[0], ends[1]) != null:
			return true
	return false


## Who a gate swings open for: Nora, her dog and his pack, an animal following him, a sheep on its
## way in (Alex, 2026-12-02: "gate doors weren't opening for the new pen just walking through it").
func _gate_walkers() -> Array:
	var out: Array = [main.player, main.dog]
	if main.kennel != null:
		out.append_array(main.kennel.pack)
	if main.wildlife:
		out.append_array(main.wildlife.following())
	for s in main.sheep_list:
		if s.heading_in or not s.route.is_empty():
			out.append(s)
	return out


func _crosses_fence(a: Vector3, b: Vector3) -> bool:
	for key in fences:
		if fences[key] == "gate" and not gate_shut(key): # a gate she closed is fence to a stray too
			continue
		var ends := edge_ends(key)
		if Geometry2D.segment_intersects_segment(Vector2(a.x, a.z), Vector2(b.x, b.z), ends[0], ends[1]) != null:
			return true
	return false


## Rowan's second task is animals in her pen, whichever she brought (Alex, 2026-11-29: he penned
## three wild sheep and a rabbit, and the goal still waited for the two strays). Once she has
## penned as many wild animals as there are strays left, the strays follow them in where there's
## room, and the story moves on either way.
func _flock_from_wild() -> void:
	if strays.is_empty() or not has_pen() or main.wildlife == null:
		return
	if Game.flag("act1_flock") == true or Game.flag("act1_wood") != true:
		return
	if main.story.is_playing() or main.wildlife.penned_list().size() < strays.size():
		return
	for s in strays.duplicate():
		if is_instance_valid(s) and main.wildlife.pen_room() > 0:
			_pen_stray(s)
			_put_in_pen(s)
	if Game.flag("act1_flock") != true: # no room for them all: they stay loose, to bring in later
		Game.set_flag("act1_flock")
		start_barn_rent()
		main.story.trigger("event", "sheep_penned")


func _pen_stray(s) -> void:
	strays.erase(s)
	s.remove_meta("stray")
	s.flee = Vector3.ZERO
	s.pen = pen_inner
	main.sheep_list.append(s)
	Game.sheep_count += 1
	_save_strays()
	main.hud.show_toast("One's in! (%d in the pen)" % main.sheep_list.size())
	if strays.is_empty():
		Game.set_flag("act1_flock")
		start_barn_rent()
		main.story.trigger("event", "sheep_penned")


# --- rent and Gran's tin ---------------------------------------------------------------

## Rent starts once she's read Gran's note (@set rent_on in the story).
func start_rent() -> void:
	if Game.flag("rent_due", null) == null:
		Game.set_flag("rent_due", Game.day + econ("rent_days", 7))
		Game.set_flag("rent_owed", 0)
	ui.refresh()


func rent_owed() -> int:
	return int(Game.flag("rent_owed", 0)) if not farm_hers() else 0


## From Act 2 the farm is Nora's: Gran has passed (scripts/acts.gd sets the flag on the skip; her
## last letter comes in the post), and there is no more rent for her tin.
static func farm_hers() -> bool:
	return Game.flag("gran_passed") == true


func _on_day(day: int) -> void:
	_barn_rent_day(day)
	if Game.flag("rent_on") != true or farm_hers():
		return
	var due := int(Game.flag("rent_due", day + econ("rent_days", 7)))
	if day >= due:
		Game.set_flag("rent_owed", rent_owed() + econ("rent", 20))
		Game.set_flag("rent_due", due + econ("rent_days", 7))
		main.hud.show_toast("Rent for Gran's house is due: %dc in her tin." % rent_owed())
	ui.refresh()


func pay_rent() -> bool:
	var owed := rent_owed()
	if owed <= 0 or not Game.spend(owed):
		return false
	Game.set_flag("rent_owed", 0)
	main.hud.show_toast("Paid %dc into Gran's tin." % owed)
	ui.refresh()
	return true


# --- the barn's rent: Lars's monthly fee -------------------------------------------------

## Lars, next door, owns the barn and rents Nora its stalls for her animals: 'barn_rent' coins every
## 'barn_rent_days' days (data/economy.json "story"). It starts the day her first sheep are penned (a farm
## that already has its flock, the sandbox's or an old save's, starts on its next morning), and she pays
## him in person (his menu in main.gd). Nothing happens if she's late yet: it just adds up.
func barn_rent_on() -> bool:
	return Game.flag("barn_rent_due", null) != null


func start_barn_rent() -> void:
	if not barn_rent_on():
		Game.set_flag("barn_rent_due", Game.day + econ("barn_rent_days", 28))
		Game.set_flag("barn_rent_owed", 0)


func barn_rent_owed() -> int:
	return int(Game.flag("barn_rent_owed", 0))


## The barn's rent now (2026-12-01 balance pass): "barn_rent" in Act 1, then "barn_rent_by_act" for the
## act ({"2": ..}), so it keeps pace with what she earns. Shepherd Rowan's fee is a share of it.
static func barn_rent_now() -> int:
	var story: Dictionary = Data.economy().get("story", {})
	var by_act: Dictionary = story.get("barn_rent_by_act", {})
	return int(by_act.get(str(clampi(Game.act, 1, 4)), story.get("barn_rent", 120)))


func _barn_rent_day(day: int) -> void:
	if not barn_rent_on():
		if not story_farm() and Game.sheep_count > 0:
			start_barn_rent()
		return
	var due := int(Game.flag("barn_rent_due", day))
	if day >= due:
		Game.set_flag("barn_rent_owed", barn_rent_owed() + barn_rent_now())
		Game.set_flag("barn_rent_due", due + econ("barn_rent_days", 28))
		main.hud.show_toast("The barn rent is due: %dc to Lars, next door." % barn_rent_owed())


func pay_barn_rent() -> bool:
	var owed := barn_rent_owed()
	if owed <= 0 or not Game.spend(owed):
		return false
	Game.set_flag("barn_rent_owed", 0)
	main.hud.show_toast("Paid Lars %dc for the barn." % owed)
	return true


## The note and Gran's tin on the coffee table (wherever it stands now).
func _place_note_and_tin() -> void:
	var top := Vector3(4.0, 0.6, 3.0)
	for f in main.furniture:
		if f.item_id == "coffee_table":
			top = f.position + Vector3(0, 0.6, 0)
			break
	if tin == null or not is_instance_valid(tin):
		tin = _Pickable.new()
		tin.home = self
		tin.kind = "tin"
		main.add_child(tin)
		Catalog.cyl(tin, 0.09, 0.09, 0.13, Vector3(0, 0.065, 0), Color(0.36, 0.48, 0.55))
		Catalog.cyl(tin, 0.095, 0.095, 0.025, Vector3(0, 0.14, 0), Color(0.75, 0.62, 0.35))
		tin.add_hitbox(Vector3(0.5, 0.5, 0.5))
	tin.position = top + Vector3(0.28, 0.0, -0.18)
	var read: bool = Game.has_item(NOTE_ITEM) or Game.flag("read_gran_note") == true
	if read:
		if note_prop and is_instance_valid(note_prop):
			note_prop.queue_free()
		note_prop = null
	elif note_prop == null or not is_instance_valid(note_prop):
		note_prop = Node3D.new()
		main.add_child(note_prop)
		Catalog.box(note_prop, Vector3(0.22, 0.008, 0.16), Vector3(0, 0.005, 0), Color(0.97, 0.94, 0.86), Vector3(0, 12, 0))
		note_prop.position = top + Vector3(-0.1, 0.0, 0.05)
	_place_seed_tin()


## Gran's seed tin on the kitchen counter, on the story farm until she opens it. It waits for the
## end of Act 1 (Alex, 2026-11-16): the opening teaches buying seed from Steve with her first coins.
func _place_seed_tin() -> void:
	var opened: bool = Game.flag("seed_tin_opened") == true
	var have = null # the tin is a piece of furniture now (Alex, 2026-12-04: it must move in god mode and build mode)
	for f in main.furniture:
		if is_instance_valid(f) and f.item_id == "seed_tin":
			have = f
			break
	if opened or not story_farm() or Game.flag("act1_done") != true:
		if have != null:
			main.furniture.erase(have)
			have.queue_free()
			main._rebuild_grid()
		seed_tin = null
		return
	if have != null: # where she or Alex has put it stays
		seed_tin = have
		return
	var kitchen = null
	for f in main.furniture:
		if f.item_id == "kitchen":
			kitchen = f
			break
	if kitchen == null:
		return
	var h: float = kitchen.surface_top()
	var at: Vector3 = kitchen.position + kitchen.basis * Vector3(0.35, 0, 0.0)
	var tin = main._spawn_furniture("seed_tin", Vector3(at.x, h, at.z), kitchen.rot)
	seed_tin = tin
	main._rebuild_grid()


## She opens Gran's seed tin: its seeds are hers, and Gran's note inside tells her what to do with them.
func open_seed_tin() -> void:
	if Game.flag("seed_tin_opened") == true:
		return
	Game.set_flag("seed_tin_opened")
	var gives: Dictionary = Data.economy().get("store", {}).get("seed_tin", {"turnip": 6, "pumpkin": 2})
	var got := []
	for crop in gives:
		Game.add_item(str(crop) + "_seeds", int(gives[crop]))
		got.append("%d %s" % [int(gives[crop]), crop])
	main.hud.show_toast("Gran's seeds: %s" % ", ".join(got))
	ui.show_note(SEED_NOTE)
	_place_seed_tin()
	main._story_event_soon("seed_tin_opened")


## The story has handed her the note: it leaves the table.
func take_note() -> void:
	Game.set_flag("read_gran_note")
	_place_note_and_tin()


## Something small in the world you can click (Gran's tin). main.gd asks it for its actions.
class _Pickable extends Node3D:
	var home
	var kind := ""
	var key := "" # a gate's edge (kind "gate")

	func add_hitbox(size: Vector3) -> void:
		var body := StaticBody3D.new()
		body.collision_layer = 2
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		cs.position.y = size.y * 0.5
		body.add_child(cs)
		body.set_meta("target", self)
		add_child(body)

	func display_name() -> String:
		if kind == "gate":
			return home.gate_line("name")
		return "Gran's seed tin" if kind == "seeds" else "Gran's tin"

	## A gate: she stands a metre off it on her own side, never on the gate's own (blocked) cells.
	func stand_point() -> Vector3:
		var n := global_transform.basis.z
		n.y = 0.0
		n = n.normalized()
		var side := 1.0 if (home.main.player.position - global_position).dot(n) >= 0.0 else -1.0
		return global_position + n * side * 1.0

	func ke_actions() -> Array:
		var acts := []
		if kind == "gate":
			if home.building: # the pen builder's clicks are its own
				return []
			return [{"id": "gate_open", "label": home.gate_line("open"), "enabled": true}] if home.gate_shut(key) \
				else [{"id": "gate_close", "label": home.gate_line("close"), "enabled": true}]
		if kind == "seeds":
			return [{"id": "open_seeds", "label": "Open the seed tin", "enabled": true}]
		var owed: int = home.rent_owed()
		if Game.flag("rent_on") == true and not home.farm_hers():
			if owed > 0:
				acts.append({"id": "pay_rent", "label": "Pay rent  (%dc)" % owed, "enabled": Game.coins >= owed})
			else:
				acts.append({"id": "noop", "label": "Rent's paid. Next %dc on day %d" % [home.econ("rent", 20), int(Game.flag("rent_due", 0))], "enabled": false})
		if Game.has_item(home.NOTE_ITEM):
			acts.append({"id": "read_note", "label": "Read Gran's note", "enabled": true})
		return acts

	## A left click on a gate toggles it, no ring (Alex, 2026-12-05): shut it if open, open it if shut.
	## True if it was a gate click that did something (the pen builder's clicks are its own).
	func click_toggle() -> bool:
		if kind != "gate" or home.building:
			return false
		home.set_gate_shut(key, not home.gate_shut(key))
		return true

	func ke_action(id: String) -> void:
		match id:
			"gate_close":
				home.set_gate_shut(key, true)
			"gate_open":
				home.set_gate_shut(key, false)
			"open_seeds":
				home.open_seed_tin()
			"pay_rent":
				home.pay_rent()
			"read_note":
				home.ui.show_note(home.NOTE_TEXT)
