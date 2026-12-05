extends Node
## Her axe and shears out in the world (Alex, 2026-11-14). The axe fells any tree for wood (2026-12-01:
## every land's, not only the farm's; fell_problem() keeps the town's and Bretton Oaks'), and the
## shears trim a bush, a tuft, a clover patch or a flower clump down to the ground for leaves. What
## she cut grows back after a while (data/economy.json "forage").
##
## The trees and plants are the world editor's scenery (god_mode.gd's El). A cut one is hidden
## with `El.cut`, never `deleted`, so it never ends up in data/world_layout.json. What she has cut
## is kept in Game.flags["cut"] (key "kind@x,z" -> the day she cut it), so it saves with the game.

const Town = preload("res://scripts/town.gd")
const Data = preload("res://scripts/data.gd")
const World = preload("res://scripts/world.gd")
const Interiors = preload("res://scripts/interiors.gd")

## The scenery the shears take, by the start of its kind's name (the tree kinds are the axe's).
const PLANTS := ["bush_", "flowers_", "tuft_", "clover"]

## What a felled tree leaves behind until it grows back (Alex, 2026-12-01: "a felled tree leaves this
## stump behind until it rebuilds the next day"; art/world_assets/tree_stump).
const STUMP := "res://assets/props/tree_stump.glb"
## A stump's size against the model's (made for a maple or a spruce), by the start of the tree's model name.
const STUMP_SIZE := {"tree_palm_small": 0.4, "tree_palm": 0.55, "tree_sapling": 0.35, "tree_willow": 1.15, "tree_oak": 1.25}
const STUMP_BLOCK := 0.3 # metres: half the square a stump of size 1 blocks on the walking grid

var main # main.gd
var _econ := {}
var stumps := {} # key_of(tree) -> {"node": Node3D, "rect": Rect2}: every felled tree's stump, while it's down


func _ready() -> void:
	_econ = Data.load_json("economy").get("forage", {})


func econ(key: String, fallback):
	return _econ.get(key, fallback)


## Where a thing stood when she cut it: its name in Game.flags["cut"].
static func key_of(el) -> String:
	return "%s@%.1f,%.1f" % [el.kind, el.xf.origin.x, el.xf.origin.z]


## The plant under the mouse (the nearest the ray hits), or null.
func plant_at(mpos: Vector2):
	for prefix in PLANTS:
		var el = main.god.pick_kind(mpos, prefix)
		if el != null:
			return el
	return null


## Whether a scenery kind is a tree the axe fells: the farm's and the layout's own (tree_maple_green,
## tree_oak, tree_willow...) and every land's (gloamwood-tree_spruce, beach-tree_palm: the kind is the
## part after the land's name). A Christmas tree is furniture, not one of these.
static func is_tree(kind: String) -> bool:
	return kind.get_slice("-", kind.get_slice_count("-") - 1).begins_with("tree_")


## The tree under the mouse, or null. `low` takes only a hit on its trunk or lowest branches (the
## bottom LOW_SHARE of it), so a click through a wood's crowns still walks her there.
const LOW_SHARE := 0.45

func tree_at(mpos: Vector2, low := false):
	if main == null or main.god == null:
		return null
	var hit := {}
	var el = main.god.pick_if(mpos, func(e): return is_tree(e.kind), hit)
	if el == null or not low:
		return el
	var top: float = (el.xf * el.bounds).end.y
	var foot: float = el.xf.origin.y
	return el if (hit["at"] as Vector3).y - foot <= maxf(1.6, (top - foot) * LOW_SHARE) else null


## Why she can't fell this tree ("" if she can). Since 2026-12-01 (Alex: "she should be able to cut
## down any tree for wood after getting an axe") every tree on the map is hers to fell but the ones
## that are someone else's: Maple Grove's own (Town.TOWN) and Bretton Oaks' (suburb.clears()), the same
## two places Build & Buy never lets her change (house_builder.gd can_edit_at()).
func fell_problem(el) -> String:
	var at: Vector3 = el.xf.origin
	if Town.TOWN.has_point(Vector2(at.x, at.z)):
		return "Maple Grove's trees aren't hers to fell."
	if main != null and main.suburb != null and main.suburb.clears(at):
		return "Bretton Oaks' trees aren't hers to fell."
	return ""


## The row a click on a tree shows (main._live_click): the label, and whether she can fell it now.
## Without an axe it is greyed and says what's missing (Alex, 2026-12-01: "even before an axe it
## should show the option greyed out").
func fell_row(el) -> Dictionary:
	var wood := int(econ("tree_wood", 5))
	if not Game.count("axe") > 0:
		return {"label": "Fell it for wood  ·  Needs an axe: Steve sells one", "enabled": false}
	var why := fell_problem(el)
	if why != "":
		return {"label": "Fell it for wood  ·  %s" % why, "enabled": false}
	if Game.wood_room() <= 0: # her bag holds no more (Game.wood_cap(); Steve sells a bigger one)
		return {"label": "Fell it for wood  ·  Your bag is full of wood (%d): Steve sells a bigger bag" % Game.wood_cap(), "enabled": false}
	return {"label": "Fell it for wood  (+%d wood)" % mini(wood, Game.wood_room()), "enabled": true}


## She fells the tree: it's gone until it grows back, and she gets its wood. Returns the wood.
func fell(el) -> int:
	_record(el)
	_set_cut(el, true)
	sync_stumps() # its stump stands where it stood
	main.goals.note("trees_felled") # (instance call: forage.gd and empire_goals.gd must not name each other) the goal list's lifetime count: a felled tree grows back next day
	main._rebuild_grid() # its trunk no longer stands in the way (its stump does)
	return Game.add_wood(int(econ("tree_wood", 5))) # only what her bag still holds


## How many leaves trimming this plant gives.
func leaves_for(el) -> int:
	var by: Dictionary = econ("leaves", {})
	for prefix in by:
		if el.kind.begins_with(str(prefix)):
			return int(by[prefix])
	return 1


## She trims the plant to the ground: it's gone until it grows back. Returns the leaves.
func trim(el) -> int:
	_record(el)
	_set_cut(el, true)
	var n := leaves_for(el)
	Game.add_item("leaves", n)
	return n


## Every building's floor on the ground, as Rect2s: her house, the rooms she built, the barn, the
## shops' and companies' floors, and the footprints the town and the hamlets registered. Nothing
## grows inside one (Alex, 2026-12-01: "trees and grass should never enter buildings, right now
## they poke through the ground and roof"): apply() hides the scenery standing in them and
## main._rebuild_grass() hands them to the grass as floors that always stay bare.
func footprints() -> Array:
	var out: Array = []
	if main == null:
		return out
	out.append(main.house_rect())
	if main.builder != null:
		for room in main.builder.rooms:
			for rr in room["rects"]:
				out.append(rr)
	out.append_array(World.barn_floor())
	out.append_array(Interiors.floors())
	for b in Town.built:
		var kind := str(b[1])
		if not (kind.begins_with("building_") or kind == "hamlet") or not is_instance_valid(b[0]) or not (b[0] as Node3D).visible:
			continue
		for r in b[3]:
			if r is Rect2:
				out.append(r)
	return out


## True if scenery of this kind standing at `at` is inside a building: a tree by its trunk and the
## roots round it, anything else by where it stands.
static func in_building(kind: String, at: Vector3, prints: Array) -> bool:
	var m := 0.6 if kind.begins_with("tree_") else 0.25
	var q := Vector2(at.x, at.z)
	for r in prints:
		if (r as Rect2).grow(m).has_point(q):
			return true
	return false


## Hides what she has cut and brings back what has grown again. main.gd calls it once the world
## and the save are loaded, and every morning.
func apply() -> void:
	if main == null or main.god == null:
		return
	var cut: Dictionary = Game.flag("cut", {})
	var kept := {}
	for k in cut:
		var day := int(cut[k])
		var tree := is_tree(str(k).get_slice("@", 0)) # a land's own trees too (gloamwood-tree_spruce)
		var regrow := int(econ("tree_regrow_days" if tree else "plant_regrow_days", 14 if tree else 2))
		if Game.day - day < regrow:
			kept[k] = day
	if kept.size() != cut.size():
		Game.set_flag("cut", kept)
	var cleared: Dictionary = Game.flag("cleared", {}) # the world's scenery she took up in Build & Buy (build_plus.gd): gone for good
	var grid := false
	var prints := footprints()
	for el in main.god.els:
		if not el.scenery:
			continue
		var on: bool = kept.has(key_of(el)) or in_building(str(el.kind), el.xf.origin, prints) or cleared.has(key_of(el)) or (not el.keep and zone_clears(el.xf.origin)) # a plot she bought is cleared (and Bretton Oaks' ground), but never what Alex placed there by hand
		if el.cut != on:
			_set_cut(el, on)
			grid = true # trees, rocks and the rest stand in the walking grid's way
	if sync_stumps():
		grid = true
	if grid:
		main._rebuild_grid()


## Ground where the world's own scattered scenery is cleared: a plot she bought, Bretton Oaks, the huts,
## the hamlets. Scenery the editor placed or moved (`El.keep`) is never cut by it (Alex, 2026-12-05).
func zone_clears(at: Vector3) -> bool:
	return (main.builder != null and main.builder.clears(at)) or (main.suburb != null and main.suburb.clears(at)) or (main.explore != null and main.explore.clears(at)) or (main.hamlets != null and main.hamlets.clears(at))


## How big a tree's stump is, against the model.
static func stump_size(el) -> float:
	var model: String = el.kind.get_slice("-", el.kind.get_slice_count("-") - 1)
	var k := 1.0
	var best := 0
	for prefix in STUMP_SIZE:
		if model.begins_with(str(prefix)) and str(prefix).length() > best:
			best = str(prefix).length()
			k = float(STUMP_SIZE[prefix])
	return k * clampf((el.xf.basis.get_scale() as Vector3).x, 0.7, 1.5)


## A stump for every tree she has felled that hasn't grown back, and none for the rest: called when
## one falls and from apply() (every morning, after a load). A tree taken up for good in Build & Buy,
## or cleared with a plot, leaves none. Stumps block the walking grid by a small square, are in her
## save only through Game.flags["cut"], and never reach the world editor or data/world_layout.json.
## True if any stump came or went.
func sync_stumps() -> bool:
	if main == null or main.god == null:
		return false
	var cut: Dictionary = Game.flag("cut", {})
	var want := {}
	for el in main.god.els:
		if el.scenery and el.cut and not el.deleted and is_tree(el.kind) and cut.has(key_of(el)):
			want[key_of(el)] = el
	var changed := false
	for k in stumps.keys():
		if want.has(k):
			continue
		var s: Dictionary = stumps[k]
		main.grid_blockers.erase(s["rect"])
		main.place_blockers.erase(s["rect"])
		if is_instance_valid(s["node"]):
			(s["node"] as Node3D).queue_free()
		stumps.erase(k)
		changed = true
	if not ResourceLoader.exists(STUMP):
		return changed
	for k in want:
		if stumps.has(k):
			continue
		var el = want[k]
		var node := (load(STUMP) as PackedScene).instantiate() as Node3D
		var size := stump_size(el)
		var at: Vector3 = el.xf.origin
		node.name = "Stump"
		main.add_child(node)
		node.global_transform = Transform3D(Basis(Vector3.UP, fposmod(float(hash(k)) * 0.001, TAU)).scaled(Vector3.ONE * size), at)
		for mi in node.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).visibility_range_end = 110.0 # not drawn from across the map
		var half := STUMP_BLOCK * size
		var rect := Rect2(at.x - half, at.z - half, half * 2.0, half * 2.0)
		main.grid_blockers.append(rect)
		main.place_blockers.append(rect)
		stumps[k] = {"node": node, "rect": rect}
		changed = true
	return changed


func _record(el) -> void:
	var cut: Dictionary = Game.flag("cut", {}).duplicate()
	cut[key_of(el)] = Game.day
	Game.set_flag("cut", cut)


func _set_cut(el, on: bool) -> void:
	el.cut = on
	main.god._apply(el)
	main.god._reblock(el)
