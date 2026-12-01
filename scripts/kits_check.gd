extends RefCounted
## --only=kits: Alex's play-test notes of 2026-12-01 on wood and building.
##  - Felling (forage.gd): a click on a tree's trunk without an axe shows the fell row greyed with what's
##    missing; with one, any tree comes down, a far land's too, and grows back in a fortnight like the
##    farm's; Maple Grove's and Bretton Oaks' stay. data/world_layout.json is never written.

const Forage = preload("res://scripts/forage.gd")
const Town = preload("res://scripts/town.gd")
const Catalog = preload("res://scripts/catalog.gd")
const HouseBuilder = preload("res://scripts/house_builder.gd")

const LAYOUT := "res://data/world_layout.json"

var m: Node


func _check(label: String, ok: bool) -> void:
	m._check("kits: " + label, ok)


func run(main: Node) -> void:
	m = main
	var layout0 := FileAccess.get_md5(LAYOUT)
	await _felling()
	_check("data/world_layout.json is untouched", FileAccess.get_md5(LAYOUT) == layout0)


## The nearest standing tree to `near` that `want` says yes to.
func _tree(near: Vector3, want: Callable):
	var best = null
	var d := INF
	for el in m.god.els:
		if el.deleted or el.cut or not Forage.is_tree(el.kind) or not want.call(el):
			continue
		var dd: float = el.xf.origin.distance_to(near)
		if dd < d:
			d = dd
			best = el
	return best


func _stand_by(el) -> void:
	m.player.position = Vector3(el.xf.origin.x, 0, el.xf.origin.z) + Vector3(0, 0, 3.0)
	m.player.route.clear() if m.player.get("route") != null else null
	await m._wait(1.4) # the camera comes over


func _felling() -> void:
	var inv0: Dictionary = Game.inv.duplicate()
	var cut0 = Game.flags.get("cut", {}).duplicate()
	var pos0: Vector3 = m.player.position
	var energy0 = Game.needs.duplicate() if Game.get("needs") != null else null
	# no axe: the row is there, greyed, and says what's missing
	Game.inv.erase("axe")
	var farm = _tree(Vector3(9, 0, 8), func(el): return m.forage.fell_problem(el) == "" and m.LOT.grow(12.0).has_point(Vector2(el.xf.origin.x, el.xf.origin.z)))
	await _stand_by(farm)
	var trunk: Vector2 = m.cam.unproject_position(farm.xf.origin + Vector3(0, 0.8, 0))
	var opened: bool = m.tree_menu(trunk)
	var labels: Array = m.hud.pie.labels()
	var row: Dictionary = m.forage.fell_row(farm)
	await m._wait(0.3)
	await m._shot("80_kits_fell_greyed.png")
	_check("without an axe a click on a tree's trunk shows the fell row greyed, with the reason (opened %s, %s, enabled %s)" % [opened, labels, row["enabled"]],
		opened and labels.size() == 1 and "Needs an axe" in str(labels[0]) and "Steve" in str(labels[0]) and row["enabled"] == false)
	m.hud.pie.key(1) # a click on the greyed row does nothing
	await m._wait(0.3)
	_check("the greyed row fells nothing (%s)" % [not farm.cut], not farm.cut and m.player.activity_text() == "")
	m.hud.hide_menu()
	# a click on its crown, high up, is still a walk: no ring
	var top: Vector3 = (farm.xf * farm.bounds).end
	var crown: bool = m.tree_menu(m.cam.unproject_position(Vector3(farm.xf.origin.x, top.y - 0.3, farm.xf.origin.z)))
	_check("a click high in its crown opens no ring, so she can still walk through a wood (%s)" % [not crown], not crown)
	m.hud.hide_menu()
	# with an axe in the bag (not in hand) the row is live and fells it
	Game.give_tools(["axe"])
	Game.inv["wood"] = 0
	m.hud.hot_sel = maxi(0, Game.slots.find("shears"))
	opened = m.tree_menu(m.cam.unproject_position(farm.xf.origin + Vector3(0, 0.8, 0)))
	labels = m.hud.pie.labels()
	m.hud.pie.key(1)
	await m._tool_wait(func(): return Game.count("wood") > 0, 45.0)
	var wood: int = int(m.forage.econ("tree_wood", 8))
	_check("with an axe in her bag the row is live and fells it (%s, +%d wood, cut %s)" % [labels, Game.count("wood"), farm.cut],
		opened and "+%d wood" % wood in str(labels[0]) and farm.cut and Game.count("wood") == wood)
	# a far land's tree: Gloamwood's spruce, with the axe in hand
	var far = _tree(Vector3(-200, 0, 0), func(el): return el.kind.begins_with("gloamwood-") or el.kind.begins_with("frostfell-"))
	if far == null:
		far = _tree(Vector3(200, 0, 40), func(el): return "-" in el.kind)
	_check("there's a tree of a far land to fell (%s)" % [far.kind if far else "none"], far != null)
	if far != null:
		await _stand_by(far)
		Game.inv["wood"] = 0
		m.hud.hot_sel = Game.slots.find("axe")
		var why: String = m.forage.fell_problem(far)
		var used: bool = m._tool_click("axe", null, m.cam.unproject_position(far.xf.origin + Vector3(0, 0.8, 0)))
		await m._tool_wait(func(): return Game.count("wood") > 0, 45.0)
		await m._wait(0.4)
		await m._shot("80_kits_fell_far.png")
		var key := Forage.key_of(far)
		var felled: bool = far.cut and Game.flag("cut", {}).has(key)
		var day0: int = Game.day
		Game.day = day0 + int(m.forage.econ("plant_regrow_days", 2)) + 1
		m.forage.apply()
		var still: bool = far.cut # a tree, not a bush: a couple of days don't bring it back
		Game.day = day0 + int(m.forage.econ("tree_regrow_days", 14))
		m.forage.apply()
		var back: bool = not far.cut
		Game.day = day0
		_check("the axe fells a far land's tree (%s at %s: '%s', clicked %s, +%d wood, cut %s), still down after three days (%s), back in a fortnight (%s)" % [far.kind, far.xf.origin.round(), why, used, Game.count("wood"), felled, still, back],
			why == "" and used and Game.count("wood") == wood and felled and still and back)
	# the town's and Bretton Oaks' stay
	var town = _tree(Vector3(Town.TOWN.get_center().x, 0, Town.TOWN.get_center().y), func(el): return Town.TOWN.has_point(Vector2(el.xf.origin.x, el.xf.origin.z)))
	if town != null:
		await _stand_by(town)
		Game.inv["wood"] = 0
		var used: bool = m._tool_click("axe", null, m.cam.unproject_position(town.xf.origin + Vector3(0, 0.8, 0)))
		await m._wait(0.8)
		var row2: Dictionary = m.forage.fell_row(town)
		_check("a tree in Maple Grove's square stays: the click is taken, nothing falls, and its row is greyed (%s, '%s')" % [used, row2["label"]],
			used and not town.cut and Game.count("wood") == 0 and row2["enabled"] == false and "Maple Grove" in str(row2["label"]))
	else:
		_check("a tree in Maple Grove's square stays (no tree stands there in this layout)", true)
	var oaks = _tree(Vector3(110, 0, 0), func(el): return m.suburb != null and m.suburb.clears(el.xf.origin))
	_check("a tree in Bretton Oaks stays (%s)" % [m.forage.fell_problem(oaks) if oaks else "its ground is cleared: no tree stands there"], oaks == null or m.forage.fell_problem(oaks) != "")
	# as it was
	if cut0.is_empty():
		Game.flags.erase("cut")
	else:
		Game.set_flag("cut", cut0)
	Game.inv = inv0
	m.forage.apply()
	m.player.position = pos0
	m.hud.hide_menu()
	await m._wait(0.5)
