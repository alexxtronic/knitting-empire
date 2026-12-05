extends RefCounted
## --only=kits: Alex's play-test notes of 2026-12-01 on wood and building.
##  - The panel (hud.gd): one category a line (Walls, Floor, Paint, Ground, Pens), each with its list;
##    Ground a category of its own; Undo in the heading; the Buildings tab; no bigger than it was
##    (494 x 806 at 1280 x 800). 80_kits_panel.png, 80_kits_buildings_tab.png.
##  - Wood (house_builder.gd): the hint says which of the two prices pays; a wall on a house she
##    bought as a kit is paid in wood; a piece built from wood gives wood back, not coins.
##  - The starter house (buildings.gd): bought on a plot, placed on the walls' grid, a room with a
##    bed, a fire and a chair, walked into, extended with the Wall tool, undone in one step.
##    80_kits_house.png, 80_kits_house_inside.png.
##  - The farm: greyed on a farm whose pen was built for her; on a story farm the barn and a real,
##    gated pen go down, her flock's own pen still its home. 80_kits_farm.png.
##  - A town building: greyed with the reason in Act 1, bought from the Buildings tab in Act 2 on
##    Eastfield Acres.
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
	if "--kitspanel" in OS.get_cmdline_user_args():
		await _panel()
		return
	await _felling()
	await _panel_checks()
	await _wood_and_house()
	await _farm()
	await _town_building()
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
		var stump: Dictionary = m.forage.stumps.get(key, {})
		var stump_node = stump.get("node")
		var stood: bool = stump_node != null and is_instance_valid(stump_node) and (stump_node as Node3D).global_position.distance_to(far.xf.origin) < 0.05 and m.grid_blockers.has(stump.get("rect"))
		var has_model: bool = ResourceLoader.exists(Forage.STUMP)
		var day0: int = Game.day
		var days: int = int(m.forage.econ("tree_regrow_days", 1))
		Game.day = day0 + days
		m.forage.apply()
		var back: bool = not far.cut
		await m._wait(0.1)
		var gone: bool = not m.forage.stumps.has(key) and (stump.is_empty() or not m.grid_blockers.has(stump.get("rect")))
		Game.day = day0
		_check("the axe fells a far land's tree (%s at %s: '%s', clicked %s, +%d wood, cut %s); its stump stands where it stood and blocks the way (%s; the model is there: %s); %d day on the tree is back (%s) and the stump gone (%s)" % [far.kind, far.xf.origin.round(), why, used, Game.count("wood"), felled, stood, has_model, days, back, gone],
			why == "" and used and Game.count("wood") == wood and felled and (stood or not has_model) and back and gone)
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


## A look at the panel (a probe while it's being built).
func _panel() -> void:
	m.set_mode(m.Mode.BUILD)
	await m._wait(0.8)
	print("PANEL ", m.hud.catalog_panel.size, " at ", m.hud.catalog_panel.position, " window ", m.get_viewport().get_visible_rect().size)
	await m._shot("80_kits_panel.png")
	(m.hud.cat_tabs[Catalog.BUILD_CAT] as Button).pressed.emit()
	(m.hud.cat_tabs[Catalog.BUILD_CAT] as Button).button_pressed = true
	await m._wait(2.5)
	await m._shot("80_kits_buildings_tab.png")
	m.set_mode(m.Mode.LIVE)


func _look(p: Vector3, dist := 14.0) -> void:
	m._set_cam_lock(false)
	m.cam_target = p
	m.cam_dist = dist
	await m._wait(0.7)


func _tab(name: String) -> void:
	(m.hud.cat_tabs[name] as Button).pressed.emit()
	(m.hud.cat_tabs[name] as Button).button_pressed = true


## Holds a kit over ground point p (it snaps to its grid) and says whether it could go down.
func _hold(id: String, p: Vector3) -> bool:
	if m.ghost == null or m.ghost.item_id != id:
		m._begin_place(id)
	if m.ghost == null:
		return false
	m.ghost.position = m.buildings.snap(m.ghost, p)
	m.ghost_valid = m._placement_valid(m.ghost, m.ghost.position)
	return m.ghost_valid


## The first spot in rect r (stepping 1 m) where the kit could go down, or Vector3.INF.
func _spot(id: String, r: Rect2) -> Vector3:
	for turn in (4 if id == "kit_farm" else 1): # the farm is long: try it each way round
		for j in range(0, int(r.size.y)):
			for i in range(0, int(r.size.x)):
				var q := Vector3(r.position.x + i, 0, r.position.y + j)
				if _hold(id, q):
					return m.ghost.position
		if m.ghost != null:
			m._rotate_ghost()
	return Vector3.INF


func _panel_checks() -> void:
	m.set_mode(m.Mode.BUILD)
	await m._wait(0.8)
	var hud = m.hud
	var size: Vector2 = hud.catalog_panel.size
	var win: Vector2 = m.get_viewport().get_visible_rect().size
	await m._shot("80_kits_panel.png")
	_check("the panel is no bigger than it was at 1280 x 800 (%s in %s; it was 494 x 806)" % [size, win], size.x <= 494.5 and size.y <= 806.5)
	var heads: Array = []
	for l in hud.catalog_panel.find_children("*", "Label", true, false):
		if (l as Label).text in ["Walls", "Floor", "Paint", "Ground", "Pens"]:
			heads.append((l as Label).text)
	_check("one category a line: %s, Ground its own" % [heads], heads == ["Walls", "Floor", "Paint", "Ground", "Pens"]
		and hud.wall_btns["ground"].get_parent() != hud.wall_btns["paint"].get_parent() and hud.ground_pick.get_parent() == hud.wall_btns["ground"].get_parent())
	# every tool is still there: the Walls list picks each kind up, the other buttons their own
	var got: Array = []
	for i in HouseBuilder.KINDS.size():
		hud.wall_pick.select(i)
		hud.wall_pick.item_selected.emit(i)
		got.append(m.builder.tool)
	var lit: bool = hud.wall_btns["walls"].button_pressed
	var items: Array = []
	for i in hud.wall_pick.item_count:
		items.append(hud.wall_pick.get_item_text(i))
	for t in ["deconstruct", "floor", "paint", "ground"]:
		hud.wall_tool_chosen.emit(t)
		got.append(m.builder.tool if hud.wall_btns[t].button_pressed else "unlit " + t)
	hud.ground_pick.select(2)
	hud.ground_pick.item_selected.emit(2)
	var surface: String = m.buildplus.ground_kind
	hud.wall_tool_chosen.emit("")
	var widest: float = hud.wall_pick.get_theme_font("font").get_string_size(str(items[3]), HORIZONTAL_ALIGNMENT_LEFT, -1, hud.wall_pick.get_theme_font_size("font_size")).x
	var fits: bool = widest < hud.wall_pick.size.x - 26.0 # the list's arrow and padding
	print("KITS wall list: widest entry %.0f px in a %.0f px list" % [widest, hud.wall_pick.size.x])
	_check("the Walls list picks up every kind with both prices (%s; %s), and Take down, Floor, Paint and Ground their own (%s); the Ground list sets the surface (%s)" % [items, lit, got, surface],
		got == ["wall", "door", "hdoor", "slide", "window", "deconstruct", "floor", "paint", "ground"] and lit and "wood" in str(items[0]) and "c /" in str(items[2]) and fits and surface == str(hud.ground_pick.get_item_metadata(2)))
	# F still lays fences, and Undo is in the heading
	var why: String = m.homestead.builder_problem()
	hud.fence_btn.pressed.emit()
	var fences: bool = m.homestead.building or why != ""
	m.homestead.set_builder(false)
	_check("Fences still answers (%s), and Undo sits in the heading beside the title" % [("on" if why == "" else why)], fences and hud.build_undo_btn.get_parent() == hud.expand_btn.get_parent())
	# the Buildings tab: every building, the ones she can't use yet greyed with the reason
	_tab(Catalog.BUILD_CAT)
	await m._wait(2.5)
	await m._shot("80_kits_buildings_tab.png")
	var missing: Array = Catalog.BUILDINGS.filter(func(id): return not hud.item_buttons.has(id))
	var town_b: Array = Catalog.BUILDINGS.filter(func(id): return Catalog.ITEMS[id].get("town", false) == true)
	var act0: int = Game.act
	Game.act = 1
	m.buildplus.sync_town()
	await m._wait(0.3)
	var greyed: Array = town_b.filter(func(id): return hud.item_buttons[id].disabled and "Act 2" in hud.item_buttons[id].text)
	Game.coins = 50000
	await m._wait(0.2)
	var house_on: bool = not hud.item_buttons["kit_house"].disabled
	_check("the Buildings tab holds %d buildings (missing a card: %s): the starter house (%s, live %s), the farm (%s), the barn, and %d town buildings and companies greyed in Act 1 with 'From Act 2' (%d of them)" % [
		Catalog.BUILDINGS.size(), missing, Catalog.price_text("kit_house"), house_on, Catalog.price_text("kit_farm"), town_b.size(), greyed.size()],
		missing.is_empty() and Catalog.BUILDINGS.has("kit_house") and Catalog.BUILDINGS.has("kit_farm") and Catalog.BUILDINGS.has("w_barn") and house_on
		and town_b.size() >= 8 and greyed.size() == town_b.size() and not hud.town_buttons.has(town_b[0]))
	m._begin_place(str(town_b[0]))
	_check("a greyed building isn't picked up, and the toast says why ('%s')" % [hud.toast_label.text], m.ghost == null and "Act 2" in hud.toast_label.text)
	Game.act = act0
	m.set_mode(m.Mode.LIVE)


func _wood_and_house() -> void:
	var b = m.builder
	var flags0 := {}
	for n in HouseBuilder.UNDO_FLAGS + ["plots_owned"]:
		flags0[n] = Game.flags[n].duplicate(true) if Game.flags.has(n) else null
	var coins0: int = Game.coins
	var inv0: Dictionary = Game.inv.duplicate()
	var furn0: Array = m.furniture.duplicate()
	var pos0: Vector3 = m.player.position
	# a plot from Gary, and a starter house on it
	Game.set_flag("plots_owned", ["brookside"])
	b.refresh_world()
	m.forage.apply()
	var plot: Rect2 = b.plot_rect(b.plot_def("brookside"))
	m.set_mode(m.Mode.BUILD)
	await _look(Vector3(plot.get_center().x, 0, plot.get_center().y), 22.0)
	Game.coins = 10000
	Game.inv["wood"] = 0
	var cost: Dictionary = m.buildings.house_cost()
	var off: bool = _hold("kit_house", Vector3(plot.end.x + 6.0, 0, plot.end.y + 6.0)) # past her plot, off her farm
	var off_why: String = m.buildings.last_why
	var near_house: bool = _hold("kit_house", Vector3(m.house_rect().end.x + 2.0, 0, m.house_rect().get_center().y))
	var near_why: String = m.buildings.last_why
	_check("the starter house is refused off her land ('%s') and against her own house ('%s')" % [off_why, near_why], not off and off_why != "" and not near_house and near_why != "")
	var spot := _spot("kit_house", plot)
	var on_grid: bool = spot != Vector3.INF and is_zero_approx(fmod(absf(spot.x - 3.0), 2.0)) and is_zero_approx(fmod(absf(spot.z - 2.0), 2.0))
	var walls0: int = b.edges().size()
	var rooms0: int = b.rooms.size()
	if spot != Vector3.INF:
		m._last_mouse = m.cam.unproject_position(spot)
		m._build_click(m.cam.unproject_position(spot), false)
	await m._wait(0.8)
	await m._shot("80_kits_house.png")
	var mine: Array = m.furniture.filter(func(f): return not furn0.has(f))
	var ids: Array = mine.map(func(f): return f.item_id)
	ids.sort()
	var room: Dictionary = b.rooms.back() if b.rooms.size() > rooms0 else {}
	var inside := true
	for f in mine:
		if not b.encloses(f.footprint()):
			inside = false
	var kinds := {}
	for k in b.edges():
		kinds[b.edges()[k]] = int(kinds.get(b.edges()[k], 0)) + 1
	_check("bought from the Buildings tab it goes down on Brookside in one piece, on the 2 m grid (%s, on grid %s): %d walls (%s), a room of %d cells with floor and roof (not joined to her house: %s), %s inside it (%s), for %dc (paid %d, the ghost let go %s)" % [
		spot, on_grid, b.edges().size() - walls0, kinds, (room.get("cells", []) as Array).size(), not room.get("joined", true), ids, inside, int(cost["coins"]), 10000 - Game.coins, m.ghost == null],
		on_grid and b.edges().size() - walls0 == 10 and int(kinds.get("hdoor", 0)) == 1 and int(kinds.get("window", 0)) == 2 and (room.get("cells", []) as Array).size() == 6 and room.get("joined", true) == false
		and str(room.get("plot", "")) == "brookside" and ids == ["bed", "fireplace", "rocking_chair"] and inside and 10000 - Game.coins == int(cost["coins"]) and m.ghost == null)
	# walked into: a way from outside the plot to the rug before the fire, through its own door
	var door: Vector3 = Vector3.ZERO
	for k in b.edges():
		if str(b.edges()[k]) == "hdoor":
			var e: Array = HouseBuilder.ends(str(k))
			door = Vector3(((e[0] as Vector2).x + (e[1] as Vector2).x) * 0.5, 0, ((e[0] as Vector2).y + (e[1] as Vector2).y) * 0.5)
	var mid: Vector3 = spot + Vector3(0.6, 0, 0.6)
	var outside: Vector3 = door + (door - spot).normalized() * 2.5
	m.set_mode(m.Mode.LIVE)
	m.player.position = outside
	await m._wait(0.3)
	var path: Array = m._find_path(outside, mid)
	var steps: int = path.size() # walk() uses the path up as she goes
	m.player.walk(path)
	var t := 0.0
	while t < 12.0 and Vector2(m.player.position.x - mid.x, m.player.position.z - mid.z).length() > 0.7:
		await m._wait(0.2)
		t += 0.2
	await m._wait(0.6)
	await m._shot("80_kits_house_inside.png")
	var at := Vector2(m.player.position.x, m.player.position.z)
	_check("she walks in through its door (a path of %d steps, standing at %s, indoors %s)" % [steps, at.snapped(Vector2(0.1, 0.1)), b.indoors(at)], steps > 0 and b.indoors(at))
	m.player.position = outside
	# extended with the Wall tool, in wood: no new foundations, the hint says the wood pays, and it's refunded as wood
	m.set_mode(m.Mode.BUILD)
	var r := Rect2(spot.x - 3.0, spot.z - 2.0, 6.0, 4.0)
	var cand: Array = [HouseBuilder.key(roundi(r.end.x), roundi(r.position.y), true), HouseBuilder.key(roundi(r.position.x) - 2, roundi(r.position.y), true),
		HouseBuilder.key(roundi(r.position.x), roundi(r.end.y), false), HouseBuilder.key(roundi(r.position.x), roundi(r.position.y) - 2, false)]
	var ext := ""
	for k in cand:
		if b.check(str(k), "wall")["ok"]:
			ext = str(k)
			break
	var chk: Dictionary = b.check(ext, "wall") if ext != "" else {"ok": false, "fee": -1}
	Game.inv["wood"] = 14
	var c1: int = Game.coins
	m.hud.wall_tool_chosen.emit("wall")
	var e2: Array = HouseBuilder.ends(ext) if ext != "" else [Vector2.ZERO, Vector2.ZERO]
	var g := Vector3(((e2[0] as Vector2).x + (e2[1] as Vector2).x) * 0.5, 0, ((e2[0] as Vector2).y + (e2[1] as Vector2).y) * 0.5)
	b.hover_at(g)
	var note_wood: String = b.hover_note
	b.click(g)
	var paid: Array = (Game.flag("built_paid", {}) as Dictionary).get(ext, {}).get("wall", [])
	var wood_left: int = Game.count("wood")
	_check("a wall added to it with the Wall tool is paid in wood (edge %s ok %s, no foundations again: fee %d; hint '%s'; wood 14 -> %d, coins unchanged %s, recorded %s)" % [ext, chk["ok"], int(chk["fee"]), note_wood, wood_left, Game.coins == c1, paid],
		ext != "" and chk["ok"] and int(chk["fee"]) == 0 and "your wood pays" in note_wood and b.edges().has(ext) and wood_left == 14 - int(HouseBuilder.wall_cost()[1]) and Game.coins == c1 and paid == [0, int(HouseBuilder.wall_cost()[1])])
	Game.inv["wood"] = 3
	var next := ""
	for k in cand:
		if not b.edges().has(k) and b.check(str(k), "wall")["ok"]:
			next = str(k)
	if next != "":
		var e3: Array = HouseBuilder.ends(next)
		b.hover_at(Vector3(((e3[0] as Vector2).x + (e3[1] as Vector2).x) * 0.5, 0, ((e3[0] as Vector2).y + (e3[1] as Vector2).y) * 0.5))
	_check("short of wood the hint says coins pay ('%s')" % [b.hover_note], next != "" and "coins pay" in b.hover_note and "wood short" in b.hover_note)
	m.hud.wall_tool_chosen.emit("deconstruct")
	b.hover_at(g)
	b.click(g)
	_check("taken down it gives all its wood back as wood (%d wood, coins unchanged %s)" % [Game.count("wood"), Game.coins == c1], not b.edges().has(ext) and Game.count("wood") == 3 + int(HouseBuilder.wall_cost()[1]) and Game.coins == c1)
	m.hud.wall_tool_chosen.emit("")
	# undo: the wall coming down, the wall, then the whole house in one step
	m.buildplus.undo()
	m.buildplus.undo()
	Game.coins = 10000 - int(cost["coins"])
	m.buildplus.undo()
	await m._wait(0.3)
	var left: Array = m.furniture.filter(func(f): return not furn0.has(f))
	_check("Undo takes the whole house back in one step: its walls (%d left), its furniture (%d left) and its price (%dc)" % [b.edges().size() - walls0, left.size(), Game.coins],
		b.edges().size() == walls0 and left.is_empty() and Game.coins == 10000)
	# a new building is coins only (Alex, 2026-12-05): wood in her bag pays for none of it
	Game.inv["wood"] = 500
	Game.coins = 10000
	if _hold("kit_house", spot):
		m._build_click(m.cam.unproject_position(spot), false)
	var all_coins := true
	for k in b.edges():
		var wp: Array = (Game.flag("built_paid", {}) as Dictionary).get(k, {}).get("wall", [0, 1])
		if wp[1] != 0:
			all_coins = false
	_check("with 500 wood in her bag the house is still coins only (%s: %dc and %d wood taken, no wall paid in wood %s)" % [Catalog.price_text("kit_house"), 10000 - Game.coins, 500 - Game.count("wood"), all_coins],
		10000 - Game.coins == int(cost["coins"]) and Game.count("wood") == 500 and all_coins and b.edges().size() - walls0 == 10 and not "wood" in Catalog.price_text("kit_house"))
	m.buildplus.undo()
	# on her own farm, the only ground a new player has: placed clear of her house, a room of its own, walked into
	m._cancel_ghost()
	Game.coins = 10000
	Game.inv["wood"] = 0
	var fspot := _spot("kit_house", m.LOT)
	var rooms1: int = b.rooms.size()
	if fspot != Vector3.INF:
		await _look(fspot, 26.0)
		m._build_click(m.cam.unproject_position(fspot), false)
	await m._wait(0.8)
	m.set_mode(m.Mode.LIVE)
	await m._wait(0.6)
	await m._shot("80_kits_house_farm.png")
	var froom: Dictionary = b.rooms.back() if b.rooms.size() > rooms1 else {}
	var fdoor := Vector3.ZERO
	for k in b.edges():
		if str(b.edges()[k]) == "hdoor":
			var fe: Array = HouseBuilder.ends(str(k))
			fdoor = Vector3(((fe[0] as Vector2).x + (fe[1] as Vector2).x) * 0.5, 0, ((fe[0] as Vector2).y + (fe[1] as Vector2).y) * 0.5)
	var fpath: Array = m._find_path(fdoor + (fdoor - fspot).normalized() * 2.5, fspot + Vector3(0.6, 0, 0.6)) if fspot != Vector3.INF else []
	_check("on her own farm it goes down at %s, clear of her house (%.1f m off), a room of its own (%d cells, joined %s), for %dc, and there's a way in through its door (%d steps)" % [
		fspot, (m.house_rect() as Rect2).get_center().distance_to(Vector2(fspot.x, fspot.z)) if fspot != Vector3.INF else -1.0, (froom.get("cells", []) as Array).size(), froom.get("joined", true), 10000 - Game.coins, fpath.size()],
		fspot != Vector3.INF and (froom.get("cells", []) as Array).size() == 6 and froom.get("joined", true) == false and str(froom.get("plot", "x")) == "" and 10000 - Game.coins == int(cost["coins"]) and not fpath.is_empty())
	m.set_mode(m.Mode.BUILD)
	m.buildplus.undo()
	_check("and one undo clears it off the farm again (%d walls of it left)" % [b.edges().size() - walls0], b.edges().size() == walls0)
	# a catalogue piece is coins only (Alex, 2026-12-05): wood in her bag pays for none of it, and taking it up gives its coins
	Game.inv["wood"] = 100
	Game.coins = 500
	var bench_at := Vector3(plot.position.x + 2.0, 0, plot.position.y + 2.0)
	m._begin_place("bench")
	var bench_ok := false
	if m.ghost != null:
		for j in range(1, 9):
			for i in range(1, 9):
				if not bench_ok:
					bench_at = Vector3(plot.position.x + i, 0, plot.position.y + j)
					m.ghost.position = bench_at
					bench_ok = m._placement_valid(m.ghost, bench_at)
		m._build_click(m.cam.unproject_position(bench_at), false)
		m._cancel_ghost()
	var bench = null
	for f in m.furniture:
		if not furn0.has(f) and f.item_id == "bench":
			bench = f
	var bprice: int = int(Catalog.ITEMS["bench"]["price"])
	var entry: Dictionary = m.furniture_entry(bench) if bench != null else {}
	_check("a bench is %s, no wood alternative (wood_also %d); with 100 wood in her bag it took %dc and no wood (wood %d)" % [Catalog.price_text("bench"), Catalog.wood_also("bench"), 500 - Game.coins, Game.count("wood")],
		bench != null and Catalog.wood_also("bench") == 0 and Catalog.price_text("bench") == "%dc" % bprice and 500 - Game.coins == bprice and Game.count("wood") == 100 and not entry.has("pw") and not entry.has("pa"))
	if bench != null:
		await _look(bench.position, 10.0)
		m._build_click(m.cam.unproject_position(bench.position + Vector3(0, 0.3, 0)), false)
		var label: String = m.hud.sell_btn.text
		m._sell_ghost()
		_check("the bench sells back for its full coins ('%s': coins %d, wood %d)" % [label, Game.coins, Game.count("wood")], Game.coins == 500 and Game.count("wood") == 100 and not "wood" in label)
	# a super-rare piece takes coins AND wood: the stereo
	var sp: int = int(Catalog.ITEMS["stereo_set"]["price"])
	var sw: int = Catalog.wood_also("stereo_set")
	Game.inv["wood"] = sw - 1
	Game.coins = sp + 50
	var short_ok: bool = not Catalog.affordable("stereo_set", Game.coins, Game.count("wood")) and Catalog.short_why("stereo_set", Game.coins, Game.count("wood")) != ""
	var refused: bool = not m._pay_for("stereo_set") and Game.coins == sp + 50 and Game.count("wood") == sw - 1
	Game.inv["wood"] = sw
	Game.coins = sp - 1
	var short_coins: bool = not Catalog.affordable("stereo_set", Game.coins, Game.count("wood"))
	Game.coins = sp + 50
	var st_paid: bool = Catalog.affordable("stereo_set", Game.coins, Game.count("wood")) and m._pay_for("stereo_set") and Game.coins == 50 and Game.count("wood") == 0
	_check("the stereo is '%s': short of its wood (%s, refused with nothing taken %s), short of its coins (%s), and with both it takes both (%s)" % [Catalog.price_text("stereo_set"), short_ok, refused, short_coins, st_paid],
		sw > 0 and Catalog.price_text("stereo_set") == "%dc + %d wood" % [sp, sw] and short_ok and refused and short_coins and st_paid)
	# as it was
	m._cancel_ghost()
	for f in m.furniture.duplicate():
		if not furn0.has(f):
			m.furniture.erase(f)
			f.queue_free()
	for n in flags0:
		if flags0[n] == null:
			Game.flags.erase(n)
		else:
			Game.set_flag(n, flags0[n])
	m.buildplus.undo_stack.clear()
	Game.coins = coins0
	Game.inv = inv0
	b.refresh_world()
	m.forage.apply()
	m._rebuild_grid()
	m.set_mode(m.Mode.LIVE)
	m.player.position = pos0
	await m._wait(0.4)


func _farm() -> void:
	var hs = m.homestead
	var coins0: int = Game.coins
	var inv0: Dictionary = Game.inv.duplicate()
	var furn0: Array = m.furniture.duplicate()
	var why: String = m.buildings.locked_why("kit_farm")
	m.set_mode(m.Mode.BUILD)
	await m._wait(0.3)
	_check("on a farm whose pen was built for her the farm card is greyed with the reason ('%s', disabled %s)" % [why, m.hud.item_buttons["kit_farm"].disabled],
		hs.story_farm() or (why != "" and m.hud.item_buttons["kit_farm"].disabled and why in m.hud.item_buttons["kit_farm"].text))
	# a story farm (a new game's): her own small pen first, then the farm bought beside it
	var story0: bool = hs.story_farm()
	Game.set_flag("story_farm")
	hs.apply()
	await m._wait(0.4)
	Game.coins = 10000
	Game.inv["wood"] = 0
	var own := {}
	var o := Vector2i(roundi(m.LOT.position.x) + 3, roundi(m.LOT.end.y) - 6)
	for i in 3:
		own[hs.edge_key(o.x + i, o.y, true)] = "fence"
		own[hs.edge_key(o.x + i, o.y + 3, true)] = "fence"
		own[hs.edge_key(o.x, o.y + i, false)] = "fence"
		own[hs.edge_key(o.x + 3, o.y + i, false)] = "fence"
	own[hs.edge_key(o.x + 1, o.y, true)] = "gate"
	hs.fences = own.duplicate()
	hs._changed()
	var home: Rect2 = hs.pen_inner
	var pens0: int = hs.pens.size()
	var flock_pen: Rect2 = m.sheep_list[0].pen if not m.sheep_list.is_empty() else home
	var cost: Dictionary = m.buildings.farm_cost()
	var spot := _spot("kit_farm", m.LOT)
	if spot != Vector3.INF:
		await _look(spot, 24.0)
		_hold("kit_farm", spot)
		m._build_click(m.cam.unproject_position(spot), false)
	await m._wait(0.8)
	await m._shot("80_kits_farm.png")
	var barn = null
	for f in m.furniture:
		if not furn0.has(f) and f.item_id == "w_barn":
			barn = f
	var added: int = hs.fences.size() - own.size()
	var gates := 0
	for k in hs.fences:
		if not own.has(k) and str(hs.fences[k]) == "gate":
			gates += 1
	var flock_now: Rect2 = m.sheep_list[0].pen if not m.sheep_list.is_empty() else hs.pen_inner
	_check("the farm goes down on her land at %s: the barn (%s), %d m of real fence with %d gate, one more pen (%d -> %d), for %dc with no wood (paid %d); her flock's pen is still its home (%s, pen_inner the same %s)" % [
		spot, barn != null, added, gates, pens0, hs.pens.size(), int(cost["coins"]), 10000 - Game.coins, flock_now == flock_pen, hs.pen_inner == home],
		spot != Vector3.INF and barn != null and added == 22 and gates == 1 and pens0 == 1 and hs.pens.size() == 2 and 10000 - Game.coins == int(cost["coins"]) and hs.pen_inner == home and flock_now == flock_pen)
	var bsz: Vector2 = Catalog.ITEMS["w_barn"]["size"]
	var turned: int = barn.rot if barn != null else 0
	var pen_r: Rect2 = m.buildings.farm_pen(spot, turned)["rect"] if spot != Vector3.INF else Rect2()
	var ksz := Vector2(12.0, 7.0) if turned % 2 == 1 else Vector2(7.0, 12.0)
	var kit_r := Rect2(spot.x - ksz.x * 0.5, spot.z - ksz.y * 0.5, ksz.x, ksz.y)
	_check("the barn (measured %s) stands inside the farm's 7 x 12 m ground and clear of its pen (barn %s, pen %s)" % [bsz, barn.footprint() if barn != null else Rect2(), pen_r],
		barn != null and kit_r.grow(0.3).encloses(barn.footprint()) and not pen_r.intersects((barn.footprint() as Rect2).grow(-0.05)))
	# a panel taken up with the pen builder (refunded there) and the kit can't be undone for a second refund
	var some_key: String = ""
	for k in hs.fences:
		if not own.has(k) and str(hs.fences[k]) == "fence" and some_key == "":
			some_key = str(k)
	var wood_b: int = Game.count("wood")
	if some_key != "":
		hs.remove(some_key, false, false)
	var coins_b: int = Game.coins
	m.buildplus.undo()
	_check("with one of its panels taken up (wood %d -> %d) the kit's undo is refused (coins unchanged %s, the barn still there %s)" % [wood_b, Game.count("wood"), Game.coins == coins_b, m.furniture.has(barn) if barn != null else false],
		Game.count("wood") == wood_b + 1 and Game.coins == coins_b and barn != null and m.furniture.has(barn))
	if some_key != "":
		hs.fences[some_key] = "fence"
		Game.take_item("wood", 1)
		hs._changed()
	m.buildplus.undo()
	await m._wait(0.3)
	_check("Undo takes the farm back: the barn gone (%s), her own fence as it was (%d panels), the coins back (%d)" % [not m.furniture.has(barn) if barn != null else true, hs.fences.size(), Game.coins],
		(barn == null or not m.furniture.has(barn)) and hs.fences.size() == own.size() and Game.coins == 10000 and hs.pens.size() == 1)
	# a fence panel on a plot of hers is hers to lay (the pen builder's own rule)
	var plots0 = Game.flags.get("plots_owned", []).duplicate()
	Game.set_flag("plots_owned", ["brookside"])
	var pr: Rect2 = m.builder.plot_rect(m.builder.plot_def("brookside"))
	var on_plot: String = hs.edge_problem(hs.edge_key(roundi(pr.get_center().x), roundi(pr.get_center().y), true))
	var off_land: String = hs.edge_problem(hs.edge_key(roundi(pr.end.x) + 8, roundi(pr.end.y) + 8, true))
	_check("fence panels go on a plot of hers ('%s') and not past it ('%s')" % [on_plot, off_land], (on_plot == "" or not "land" in on_plot) and "land" in off_land)
	Game.set_flag("plots_owned", plots0)
	await _pen_undo()
	# as it was
	for f in m.furniture.duplicate():
		if not furn0.has(f):
			m.furniture.erase(f)
			f.queue_free()
	hs.fences = {}
	Game.flags.erase("home_pen")
	hs._changed()
	if not story0:
		hs.reset_sandbox()
	m.buildplus.undo_stack.clear()
	Game.coins = coins0
	Game.inv = inv0
	m._rebuild_grid()
	m.set_mode(m.Mode.LIVE)
	await m._wait(0.3)


## Alex, 2026-12-02: "Said 'nothing to undo' even though i just did something while making pen walls".
## With the pen builder up in Build & Buy, the heading's Undo and Ctrl/Cmd+Z both take back her last
## panel (Ctrl/Cmd+Z used to go to Build & Buy's own stack), and only an empty stack says so.
func _pen_undo() -> void:
	var hs = m.homestead
	var wood_flag = Game.flag("act1_wood")
	Game.set_flag("act1_wood", true)
	# a pen already stands here: unset, pen_done would be set by the first panel and put the builder down
	var pen_flag = Game.flag("pen_done")
	Game.set_flag("pen_done", true)
	Game.inv["wood"] = 10
	m.buildplus.undo_stack.clear()
	m.set_mode(m.Mode.BUILD)
	await m._wait(0.2)
	hs.undo_stack.clear()
	await m._key_tap(KEY_F)
	await m._wait(0.3)
	var on: bool = hs.building
	# two open edges side by side on her land (pens go only there since land.gd): looked for, not assumed
	var keys := []
	var hr: Rect2 = m.house_rect()
	for dz in range(3, 18):
		for dx in range(-12, 12):
			var bx := roundi(hr.get_center().x) + dx
			var bz := roundi(hr.end.y) + dz
			var a: String = hs.edge_key(bx, bz, true)
			var b: String = hs.edge_key(bx + 1, bz, true)
			if hs.edge_problem(a) == "" and hs.edge_problem(b) == "" and not hs.fences.has(a) and not hs.fences.has(b):
				keys = [a, b]
				break
		if not keys.is_empty():
			break
	if keys.is_empty():
		keys = [hs.edge_key(0, 0, true), hs.edge_key(1, 0, true)]
	var placed := 0
	for k in keys:
		var why_p: String = hs.place(k, "fence")
		if why_p == "":
			placed += 1
	var w2: int = Game.count("wood")
	m.hud.build_undo_btn.pressed.emit()
	await m._wait(0.2)
	var after_btn: int = Game.count("wood")
	var one_gone: bool = not hs.fences.has(keys[1]) and hs.fences.has(keys[0])
	await m._cmd_z_tap()
	await m._wait(0.2)
	var both_gone: bool = not hs.fences.has(keys[0]) and not hs.fences.has(keys[1])
	var after_z: int = Game.count("wood")
	await m._cmd_z_tap()
	await m._wait(0.2)
	var said: String = m.hud.toast_label.text
	await m._shot("80_kits_pen_undo.png")
	_check("pen builder on in Build & Buy (%s): two panels (%d, wood 10 -> %d), the heading's Undo takes one (wood %d), Ctrl/Cmd+Z the other (wood %d), a third undo has nothing ('%s')" % [on, placed, w2, after_btn, after_z, said],
		on and placed == 2 and one_gone and after_btn == w2 + 1 and both_gone and after_z == 10 and hs.undo_stack.is_empty() and "Nothing to undo" in said)
	hs.set_builder(false)
	if pen_flag == null:
		Game.flags.erase("pen_done")
	else:
		Game.set_flag("pen_done", pen_flag)
	if wood_flag == null:
		Game.flags.erase("act1_wood")
	else:
		Game.set_flag("act1_wood", wood_flag)


func _town_building() -> void:
	var b = m.builder
	var coins0: int = Game.coins
	var act0: int = Game.act
	var plots0 = Game.flags.get("plots_owned", []).duplicate()
	var opened0 = Game.flags.get("town_pieces_open")
	var furn0: Array = m.furniture.duplicate()
	Game.act = 2
	Game.set_flag("plots_owned", ["eastfield"])
	b.refresh_world()
	m.forage.apply()
	m.buildplus.sync_town()
	m.set_mode(m.Mode.BUILD)
	_tab(Catalog.BUILD_CAT)
	Game.coins = 40000
	await m._wait(0.4)
	var id := "w_building_office"
	var card: Button = m.hud.item_buttons.get(id)
	var live: bool = card != null and not card.disabled and m.buildings.locked_why(id) == ""
	var plot: Rect2 = b.plot_rect(b.plot_def("eastfield"))
	var spot := Vector3.INF
	m._begin_place(id)
	if m.ghost != null:
		for j in range(4, int(plot.size.y) - 3, 2):
			for i in range(4, int(plot.size.x) - 3, 2):
				if spot == Vector3.INF:
					var q := Vector3(plot.position.x + i, 0, plot.position.y + j)
					m.ghost.position = q
					if m._placement_valid(m.ghost, q):
						spot = q
	if spot != Vector3.INF:
		await _look(spot, 30.0)
		m._build_click(m.cam.unproject_position(spot), false)
	m._cancel_ghost()
	var placed = null
	for f in m.furniture:
		if not furn0.has(f) and f.item_id == id:
			placed = f
	_check("in Act 2 with Eastfield Acres a town building's card in the Buildings tab is live (%s) and it goes down there for its %dc (placed %s at %s, paid %d)" % [live, int(Catalog.ITEMS[id]["price"]), placed != null, spot, 40000 - Game.coins],
		live and placed != null and 40000 - Game.coins == int(Catalog.ITEMS[id]["price"]))
	var co: Array = Catalog.BUILDINGS.filter(func(i): return Catalog.ITEMS[i].has("company"))
	_check("her companies are in the Buildings tab too (%d: %s), with the gate they had (a road at the door: town_growth.gd)" % [co.size(), co], co.size() >= 7 and co.all(func(i): return m.hud.item_buttons.has(i) and not m.hud.town_buttons.has(i)))
	for f in m.furniture.duplicate():
		if not furn0.has(f):
			m.furniture.erase(f)
			f.queue_free()
	Game.act = act0
	Game.set_flag("plots_owned", plots0)
	if opened0 == null:
		Game.flags.erase("town_pieces_open")
	m.buildplus.undo_stack.clear()
	b.refresh_world()
	m.forage.apply()
	m.buildplus.sync_town()
	Game.coins = coins0
	m._rebuild_grid()
	m.set_mode(m.Mode.LIVE)
	await m._wait(0.3)
