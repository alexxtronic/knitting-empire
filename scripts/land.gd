extends Node
## Her land, and Steve's land sales (Alex, 2026-12-02: "Users can only build pens on their land, which
## extends around 20 pen lengths around the granny starter house. Encourage users to buy more land from
## Steven when they try to build outside the limits. Steve sells land anywhere on the map ... When talking
## to steve we see a map where we can click anywhere to designate where we want to buy, can set the square
## meters as a square on the map ... from 1 square meter all the way up to 40,000 square meters").
##
## Hers is: her home land (the house's walls grown by data "land" "home_reach" each way, less Maple
## Grove's streets), Gary's plots she owns (house_builder.gd), and the squares she bought from Steve,
## Game.flags["land"] = [[x, z, w, h], ...] (never data/world_layout.json). Pens and the farm kit go only
## on her land (homestead.edge_problem(), buildings._why()). Bought land is cleared of scenery through
## builder.clears() (forage.apply()) and its hills are levelled (regions.reflatten(), read by relief()).
## The map picker is world_map.gd in its land mode (world_map.open_land()). Every number and line is a draft.

const Data = preload("res://scripts/data.gd")
const Town = preload("res://scripts/town.gd")

var main: Node
var _applied := "-" # the flag as last applied, so a load or a new game is picked up by itself
var _t := 0.0


static func cfg() -> Dictionary:
	return Data.economy().get("land_sales", {})


static func line(key: String, fallback: String) -> String:
	return str(cfg().get("lines", {}).get(key, fallback))


func home_rect() -> Rect2:
	return (main.house_rect() as Rect2).grow(float(cfg().get("home_reach", 20)))


func bought() -> Array:
	var out: Array = []
	for r in Game.flag("land", []):
		out.append(Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])))
	return out


func area_bought() -> int:
	var a := 0.0
	for r in bought():
		a += (r as Rect2).get_area()
	return int(round(a))


func cap() -> int:
	var caps: Array = cfg().get("cap_by_act", [2000])
	return int(caps[clampi(Game.act - 1, 0, caps.size() - 1)])


func price(area: float) -> int:
	return int(round(float(cfg().get("fee", 40)) + float(cfg().get("per_m2", 1.5)) * area))


func on_bought(q: Vector2) -> bool:
	for r in bought():
		if (r as Rect2).has_point(q):
			return true
	return false


## Whether a ground point is hers.
func owns(q: Vector2) -> bool:
	if on_bought(q):
		return true
	if main.builder != null and main.builder.plot_at(q) != "":
		return true
	return home_rect().has_point(q) and not Town.TOWN.has_point(q)


## Whether a whole rectangle is on her land (its corners and middle).
func encloses(r: Rect2) -> bool:
	for p in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y), r.get_center()]:
		if not owns(p):
			return false
	return true


## Scenery on land she bought is cleared (forage.apply() through builder.clears()).
## Out to the edge where its levelled hills fade (regions.LAND_FADE), so nothing hangs in the air there.
func clears(at: Vector3) -> bool:
	var q := Vector2(at.x, at.z)
	for r in bought():
		if (r as Rect2).grow(4.0).has_point(q):
			return true
	return false


## A square of `side` metres centred on a ground point, snapped to whole metres.
static func square(c: Vector3, side: int) -> Rect2:
	var s := float(side)
	return Rect2(roundf(c.x - s * 0.5), roundf(c.z - s * 0.5), s, s)


## Why she can't buy this square ("" if she can). Looked at every 2 m over it.
func problem(r: Rect2) -> String:
	var area := r.get_area()
	if area > float(cap() - area_bought()) + 0.01:
		var left := maxi(0, cap() - area_bought())
		return "In Act %d you can own %s m² bought land in all (%s m² left)." % [Game.act, main._thousands(cap()), main._thousands(left)]
	if Game.coins < price(area):
		return "That's %sc. You have %sc." % [main._thousands(price(area)), main._thousands(Game.coins)]
	var whole: Rect2 = main.whole_map()
	if not whole.encloses(r):
		return "That runs past the edge of the map, or into the sea."
	for g in main.builder.plots():
		if (main.builder.plot_rect(g) as Rect2).intersects(r):
			return "That's one of Gary's plots: he sells those."
	for b in bought():
		if (b as Rect2).intersects(r):
			return "You already own part of that."
	if home_rect().intersects(r):
		return "That's your own land already."
	var n := maxi(1, ceili(r.size.x / 2.0))
	var m := maxi(1, ceili(r.size.y / 2.0))
	for j in m + 1:
		for i in n + 1:
			var x := r.position.x + r.size.x * float(i) / n
			var z := r.position.y + r.size.y * float(j) / m
			var q := Vector2(x, z)
			var at := Vector3(x, 0, z)
			if Town.TOWN.has_point(q):
				return "That's Maple Grove: the town's not for sale."
			if main.suburb != null and main.suburb.clears(at):
				return "That's Bretton Oaks: the houses are people's homes."
			if main.hamlets != null and main.hamlets.clears(at):
				return "Someone lives there already."
			if main.explore != null and main.explore.clears(at):
				return "There's a hut there that isn't for sale."
			if main.regions != null and main.regions.water_depth(x, z) > 0.05:
				return "That's water. Gary sells dry land."
	return ""


## Buys the square: pays, keeps it, clears it and levels its hills. Returns what went wrong, or "".
func buy(r: Rect2) -> String:
	var why := problem(r)
	if why != "":
		return why
	if not Game.spend(price(r.get_area())):
		return "You can't afford that."
	var l: Array = (Game.flag("land", []) as Array).duplicate()
	l.append([r.position.x, r.position.y, r.size.x, r.size.y])
	Game.set_flag("land", l)
	apply()
	Game.toast.emit(line("toast_bought", "It's yours: %d m² of cleared ground.") % int(r.get_area()))
	return ""


## Lays her bought land over the world: the hills flattened, the scenery cleared, the grid rebuilt.
func apply() -> void:
	_applied = JSON.stringify(Game.flag("land", []))
	if main.regions != null:
		main.regions.reflatten(bought())
		if main.grass != null: # the lands' blades stand on the hills (grass.gd): replant where they were levelled
			main.grass.set_relief(main.regions.mounds, main.regions.flats, main.regions.land_flats)
			for r in bought():
				main.grass.replant((r as Rect2).grow(main.regions.LAND_FADE + 1.0))
	if main.builder != null:
		main.builder.refresh_world()


func _process(delta: float) -> void:
	_t += delta
	if _t < 0.5:
		return
	_t = 0.0
	if JSON.stringify(Game.flag("land", [])) != _applied:
		if _applied == "-" and (Game.flag("land", []) as Array).is_empty():
			_applied = "[]" # nothing bought: nothing to lay down at launch
			return
		apply()


# --- Gary's row (Alex, 2026-12-02: "the real estate agent sells the land", not Steve) ---

func rows_for(v) -> Array:
	if v == null or str(v.vid) != "gary":
		return []
	var row: Dictionary = main._act("land_buy", line("row", "Buy land…"))
	return [row]


func open_picker() -> void:
	main.world_map.open_land(self)


# --- the maps ---------------------------------------------------------------------------------

## Her land's outline on a map (`to` turns a world point into the map's): home in gold, bought in green.
func outlines(c: CanvasItem, to: Callable, width := 2.0) -> void:
	_rect_on(c, to, home_rect(), Color(0.95, 0.78, 0.3), width)
	for r in bought():
		_rect_on(c, to, r, Color(0.55, 0.95, 0.45), width)


func _rect_on(c: CanvasItem, to: Callable, r: Rect2, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for p in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]:
		pts.append(to.call(Vector3(p.x, 0, p.y)))
	c.draw_polyline(pts, Color(0.1, 0.08, 0.04, 0.7), width + 2.0)
	c.draw_polyline(pts, col, width)
