extends RefCounted
## --only=town: the town expansion (scripts/town_growth.gd, data/companies.json, Alex 2026-12-01).
## Roads: Maple Grove's own roads and the Bretton Oaks road reach town, the scan's time; the town's
## talk of growing from Act 2 (the scenes, the townsfolk's flagged lines, none in Act 1); the
## Objectives steps (Gary, the road, the first company). Companies: the seven in the Town tab with the
## shells they replace hidden; one held away from any road refused ("No road"), with a stub of road
## that isn't joined up refused ("doesn't reach"), with the road painted through to the Bretton Oaks
## road allowed, the hint and the green road shown; bought at its price; opened as a walk-in shop
## (walls on the walking grid, a path from the town square in through its door, the roof off and the
## door open with her inside), furnished with her own furniture, lettered with its name, its keeper
## behind the counter recoloured and renamed with the town's own keeper and building untouched; a
## piece from the catalogue placed inside it; moved and turned with its furniture and keeper; a save
## and a load; sold, with nothing left behind. data/world_layout.json untouched.
## Saves 95_town_road.png, 95_town_company.png, 95_town_inside.png, 95_town_keeper.png and
## 95_town_street.png. Leaves the flags, coins, furniture and road map as it found them.

const Catalog = preload("res://scripts/catalog.gd")
const Town = preload("res://scripts/town.gd")
const Interiors = preload("res://scripts/interiors.gd")
const TownGrowth = preload("res://scripts/town_growth.gd")
const Story = preload("res://scripts/story.gd")

const LAYOUT := "res://data/world_layout.json"

var m: Node
var tg


func _check(label: String, ok: bool) -> void:
	m._check("town: " + label, ok)


func _look(p: Vector3, dist := 14.0) -> void:
	m._set_cam_lock(false)
	m.cam_target = p
	m.cam_dist = dist
	await m._wait(0.7)


func _click(p: Vector3) -> void:
	var sp: Vector2 = m.cam.unproject_position(p)
	m._last_mouse = sp
	m._build_click(sp, false)


## Paints a straight stroke of gravel with Build & Buy's Ground tool.
func _paint(a: Vector3, b: Vector3) -> void:
	m.builder.set_tool("ground")
	m.buildplus.ground_kind = "gravel"
	m.builder.click(a)
	var n := maxi(1, ceili(a.distance_to(b) / 1.5))
	for i in range(1, n + 1):
		m.builder.hover_at(a.lerp(b, float(i) / n))
	m.buildplus.paint_end()
	m.builder.set_tool("")


## Holds a company over a spot: "" if it could go down, else why not.
func _why_at(id: String, p: Vector3, rot := 0) -> String:
	m.ghost_rot = rot
	m._begin_place(id)
	if m.ghost == null:
		return "not held"
	m.ghost.set_rot(rot)
	m.ghost.position = Vector3(p.x, 0, p.z)
	var ok: bool = m._placement_valid(m.ghost, m.ghost.position)
	var why: String = "" if ok else (tg.refusal(m.ghost) if tg.refusal(m.ghost) != "" else "refused: " + str(m.buildplus.town_why(m.ghost, m.ghost.position)))
	m._cancel_ghost()
	return why


func _overrides(n: Node) -> int:
	var c := 0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		for i in (mi as MeshInstance3D).get_surface_override_material_count():
			if (mi as MeshInstance3D).get_surface_override_material(i) is ShaderMaterial and ((mi as MeshInstance3D).get_surface_override_material(i) as ShaderMaterial).shader == TownGrowth.RECOLOUR:
				c += 1
	return c


func _skin_ids(n: Node) -> Array:
	var out: Array = []
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		for i in (mi as MeshInstance3D).get_surface_override_material_count():
			var mat := (mi as MeshInstance3D).get_surface_override_material(i)
			out.append(mat.get_instance_id() if mat != null else 0)
	return out


func run(main_node: Node) -> void:
	m = main_node
	tg = m.towngrowth
	var god = m.god
	var b = m.builder
	var bytes0 := FileAccess.get_file_as_bytes(LAYOUT)
	var lay0 := JSON.stringify(god.layout())
	var coins0: int = Game.coins
	var hour0: float = Game.hour
	var act0: int = Game.act
	var flags0: Dictionary = Game.flags.duplicate(true)
	var furn0: Array = m.furniture.duplicate()
	var pos0: Vector3 = m.player.position
	TownGrowth.on = true
	Game.hour = 11.0
	m.set_mode(m.Mode.LIVE)

	# --- Act 1: nothing of it
	Game.act = 1
	Game.flags.erase("town_growth_talk")
	Game.flags.erase("town_growth_asked")
	Game.set_flag("act1_done")
	await m._wait(0.7)
	var fake := {"tags": ["adult", "man"], "vid": "tf_test", "talks": 0}
	var heard1 := {}
	m.townsfolk.data = preload("res://scripts/data.gd").load_json("townsfolk")
	for i in 60:
		heard1[m.townsfolk.line_for(fake)] = true
	var flagged: Array = (m.townsfolk.data.get("lines", []) as Array).filter(func(l): return (l as Dictionary).has("flag")).map(func(l): return str(l["text"]))
	var said1: Array = flagged.filter(func(t): return heard1.has(t))
	_check("Act 1: no talk of growing the town (flag %s, Wren's scene waiting: %s, flagged townsfolk lines heard %d of %d), no objective (%d)" % [Game.flag("town_growth_talk") == true, Story.find_trigger("talk", "wren") == "growth_wren", said1.size(), flagged.size(), tg.objectives().size()],
		Game.flag("town_growth_talk") != true and said1.is_empty() and flagged.size() >= 3 and tg.objectives().is_empty())

	# --- Act 2: the town talks of it
	Game.act = 2
	Game.set_flag("plots_owned", [])
	b.refresh_world()
	await m._wait(0.8)
	var heard2 := {}
	for i in 80:
		heard2[m.townsfolk.line_for(fake)] = true
	var said2: Array = flagged.filter(func(t): return heard2.has(t))
	var scenes_ok: bool = Story.has_scene("growth_wren") and Story.has_scene("growth_gary") and Story.has_scene("growth_giorgio") and Story.has_scene("growth_sabrina")
	var wren_scene: String = Story.find_trigger("talk", "wren")
	scenes_ok = scenes_ok and wren_scene == "growth_wren"
	_check("Act 2: the town talks of growing (flag %s; scenes read and Wren's is the one waiting %s; a grown man hears %d flagged lines, e.g. '%s')" % [Game.flag("town_growth_talk") == true, scenes_ok, said2.size(), str(said2[0]) if not said2.is_empty() else "-"],
		Game.flag("town_growth_talk") == true and scenes_ok and said2.size() >= 2)
	var o0: Array = tg.objectives()
	Game.set_flag("town_growth_asked")
	var o1: Array = tg.objectives()
	_check("no step before Wren has asked (%d); after, 'ask Gary about a large plot' pointing at Gary (%s)" % [o0.size(), str(o1[0]["text"]) if not o1.is_empty() else "-"],
		o0.is_empty() and o1.size() == 1 and str(o1[0]["id"]) == "growth_plot" and o1[0]["target"] == m._villager("gary"))

	# --- the roads that reach town
	var large: Dictionary = {}
	for p in b.plots():
		if p.get("large", false) == true and large.is_empty(): # the first: Eastfield Acres (towns.gd added more on 2026-12-08)
			large = p
	var plot: Rect2 = b.plot_rect(large)
	tg.dirty()
	tg.roads()
	var reach := 0
	var roadn := 0
	for i in tg._state.size():
		if tg._state[i] == 2:
			reach += 1
		if tg._state[i] != 0:
			roadn += 1
	var plaza := 0 # road cells in Maple Grove itself that count as town road
	for i in tg._state.size():
		if tg._state[i] == 2 and Town.TOWN.has_point(Vector2(tg.cell_pos(i).x, tg.cell_pos(i).z)):
			plaza += 1
	var toward: Dictionary = tg.road_toward(plot)
	print("TOWN scan: %d x %d cells, %d road, %d reach town, %.1f ms; nearest town road to %s is %.1f m off at %s" % [tg._w, tg._h, roadn, reach, tg.scan_us / 1000.0, str(large.get("name", "")), float(toward.get("dist", -1.0)), str(toward.get("pos", "-"))])
	var route: Array = tg.route_to_town(int(toward.get("i", -1)))
	_check("roads: %d cells reach Maple Grove (%d of them in the town itself), the Bretton Oaks road among them, %.1f m from %s; a route back to town along it (%d points, ending in town %s); scanned in %.1f ms" % [reach, plaza, float(toward.get("dist", -1.0)), str(large.get("name", "")), route.size(), not route.is_empty() and Town.TOWN.has_point(Vector2(route[-1].x, route[-1].z)), tg.scan_us / 1000.0],
		reach > 200 and plaza > 50 and not toward.is_empty() and float(toward["dist"]) < 12.0 and route.size() > 8 and Town.TOWN.has_point(Vector2(route[-1].x, route[-1].z)) and tg.scan_us < 200000)

	# --- the cards
	var want := ["co_yarn", "co_bakery", "co_homegoods", "co_cafe", "co_restaurant", "co_clothing", "co_icecream"]
	var missing: Array = want.filter(func(i): return not Catalog.TOWN.has(i) or not (m.hud.town_buttons.has(i) or m.hud.item_buttons.has(i))) # their cards are in the Buildings tab since 2026-12-01 (buildings.gd)
	var shells: Array = ["w_building_shop", "w_building_bakery", "w_building_homegoods", "w_building_cafe"].filter(func(i): return Catalog.TOWN.has(i))
	print("TOWN companies: ", ", ".join(want.map(func(i): return "%s %dc" % [str(Catalog.ITEMS[i]["name"]), int(Catalog.ITEMS[i]["price"])])))
	m.buildplus.sync_town()
	var hidden_now: bool = not Catalog.OUTDOOR.has("co_cafe") and m.buildings.locked_why("co_cafe") != "" # its card is there, greyed with the reason
	_check("seven companies are town pieces with a card each (missing %s), the shells they replace left out (%s still listed), the office shell kept (%s); none for sale without a large plot (%s)" % [str(missing), str(shells), Catalog.TOWN.has("w_building_office"), hidden_now],
		missing.is_empty() and shells.is_empty() and Catalog.TOWN.has("w_building_office") and hidden_now)

	# --- the plot, and the road step
	Game.coins = 60000
	b.buy_plot(str(large["id"]))
	m.buildplus.sync_town()
	await m._wait(0.6)
	var o2: Array = tg.objectives()
	m.set_mode(m.Mode.BUILD)
	if m.hud.town_tab != null:
		m.hud.town_tab.pressed.emit()
		m.hud.town_tab.button_pressed = true
	var cid := "co_bakery"
	var sz: Vector2 = Catalog.ITEMS[cid]["size"]
	# a spot well inside the plot, its front to the south (toward the Bretton Oaks road)
	# (the saved layout has a Bretton Oaks house on the plot: the first spot west of the road's end with room for two)
	var tp: Vector3 = toward["pos"]
	var edge_z: float = plot.end.y - 1.3 # the strip along the plot's south edge, where her road runs
	var spot := Vector3.INF
	for i in range(8, 30):
		var q := Vector3(snappedf(tp.x - i, 0.5) + 0.25, 0, snappedf(edge_z - 2.2 - sz.y * 0.5, 0.5))
		if spot == Vector3.INF and q.x > plot.position.x + 4.0 and m.buildplus.town_ok(Rect2(q.x - sz.x * 0.5 - 8.5, q.z - sz.y * 0.5 - 0.5, sz.x + 9.0, sz.y + 3.5), false):
			spot = q
	if spot == Vector3.INF:
		_check("found a clear spot for a company on %s" % str(large["name"]), false)
		await _restore(flags0, furn0, coins0, hour0, act0, pos0, bytes0, lay0)
		return
	var door: Vector3 = spot + Vector3(0, 0, sz.y * 0.5 + 0.8)
	var why0 := _why_at(cid, spot)
	_check("the road step shows once she owns %s ('%s'); a bakery held %0.f m from any road is refused: '%s'" % [str(large["name"]), str(o2[0]["text"]) if not o2.is_empty() else "-", Vector2(tp.x - door.x, tp.z - door.z).length(), why0],
		not o2.is_empty() and str(o2[0]["id"]) == "growth_road" and why0.begins_with("No road"))
	# a stub of road at its door that goes nowhere
	_paint(door + Vector3(-1.5, 0, 0.6), door + Vector3(1.5, 0, 0.6))
	var why1 := _why_at(cid, spot)
	_check("with a stub of road at its door that isn't joined up: '%s' (the stub %d)" % [why1, tg.road_state(door + Vector3(0, 0, 0.6))],
		why1.contains("doesn't reach") and tg.road_state(door + Vector3(0, 0, 0.6)) == 1)
	# the road painted through: along the plot, then down to the town's road
	var c0 := Game.coins
	var corner := Vector3(tp.x, 0, door.z + 0.6)
	_paint(door + Vector3(1.0, 0, 0.6), corner)
	_paint(corner, Vector3(tp.x, 0, edge_z + 0.3))
	var road_cost := c0 - Game.coins
	var why2 := _why_at(cid, spot)
	var o3: Array = tg.objectives()
	_check("with the road painted through to the town's (%dc of gravel): allowed ('%s'), the stub now reaches town (%d), and the step is 'open your first company' ('%s')" % [road_cost, why2, tg.road_state(door + Vector3(0, 0, 0.6)), str(o3[0]["id"]) if not o3.is_empty() else "-"],
		why2 == "" and tg.road_state(door + Vector3(0, 0, 0.6)) == 2 and road_cost > 0 and not o3.is_empty() and str(o3[0]["id"]) == "growth_first")
	# held: the hint and the road drawn
	await _look(spot + Vector3(4, 0, 2), 34.0)
	m._begin_place(cid)
	m.ghost.position = spot
	await m._wait(0.3)
	var note_ok: bool = tg._note_box != null and tg._note_box.visible and tg._note.text.begins_with("Good")
	var drawn: int = tg._overlay.multimesh.instance_count if tg._overlay != null and tg._overlay.visible else 0
	m.ghost.position = spot + Vector3(0, 0, -6)
	m._update_ghost(m.cam.unproject_position(spot + Vector3(0, 0, -6)))
	await m._wait(0.3)
	var note_bad: String = tg._note.text if tg._note != null else ""
	m.ghost.position = spot
	m._update_ghost(m.cam.unproject_position(spot))
	await m._wait(0.2)
	await m._shot("95_town_road.png")
	m._cancel_ghost()
	await m._wait(0.2)
	_check("held: the hint says it's good there (%s) and why not 6 m back from the road ('%s'), %d road cells drawn; put down, both go (%s)" % [note_ok, note_bad, drawn, not tg._note_box.visible and not tg._overlay.visible],
		note_ok and note_bad.begins_with("No road") and drawn > 20 and not tg._note_box.visible and not tg._overlay.visible)

	# --- buying it
	var giorgio = m._villager("giorgio")
	var g_over0 := _overrides(giorgio) if giorgio != null else -1
	var town_bakery: Node = Interiors.shops["bakery"].node if Interiors.shops.has("bakery") else null
	var skin0: Array = _skin_ids(town_bakery) if town_bakery != null else []
	c0 = Game.coins
	var n0: int = m.furniture.size()
	m._begin_place(cid)
	_click(spot)
	m._cancel_ghost()
	var f = null
	for x in m.furniture:
		if is_instance_valid(x) and x.item_id == cid:
			f = x
	await m._wait(0.8)
	if f == null:
		_check("the bakery goes down (toast '%s')" % m.hud.toast_label.text, false)
		await _restore(flags0, furn0, coins0, hour0, act0, pos0, bytes0, lay0)
		return
	var o: Dictionary = tg.opened.get(f, {})
	var rec: Dictionary = tg.record_of(int(f.get_meta("co", 0)))
	var s = Interiors.shops.get(str(o.get("sid", "")))
	var inside_n := 0
	for x in m.furniture:
		if x != f and tg.carries(f, x):
			inside_n += 1
	_check("bought for its %dc (paid %d): opened as company %d '%s' (walk-in %s), furnished with %d pieces of hers, lettered (%s)" % [int(Catalog.ITEMS[cid]["price"]), c0 - Game.coins, int(f.get_meta("co", 0)), str(rec.get("name", "")), s != null, inside_n, s != null and s.parts["wall_front"].get_node_or_null("CompanySign") != null],
		c0 - Game.coins == int(Catalog.ITEMS[cid]["price"]) and s != null and inside_n >= 4 and str(rec.get("name", "")) != "" and s.parts["wall_front"].get_node_or_null("CompanySign") != null)
	var h = o.get("keeper")
	var k: Dictionary = Interiors.keeper(str(o.get("sid", "")))
	var skin1: Array = _skin_ids(town_bakery) if town_bakery != null else []
	var own_skin := 0
	for mi in f.find_children("*", "MeshInstance3D", true, false):
		for i in (mi as MeshInstance3D).get_surface_override_material_count():
			var mat := (mi as MeshInstance3D).get_surface_override_material(i)
			if mat != null and not skin0.has(mat.get_instance_id()):
				own_skin += 1
	_check("its keeper is %s (%s's model, %d surfaces recoloured) behind the counter (%.1f m from the post, inside %s); Giorgio himself untouched (%d recoloured before, %d now); the building in its own colours (%d surfaces) with Heart Bakery's as they were (%s)" % [h.display_name() if h != null else "-", "giorgio", _overrides(h) if h != null else 0, h.position.distance_to(k["pos"]) if h != null and not k.is_empty() else -1.0, Interiors.inside_of(h.position) if h != null else "-", g_over0, _overrides(giorgio) if giorgio != null else -1, own_skin, skin0 == skin1],
		h != null and h.title == str(rec.get("keeper", "?")) and _overrides(h) >= 1 and not k.is_empty() and h.position.distance_to(k["pos"]) < 0.6 and Interiors.inside_of(h.position) == str(o["sid"])
		and g_over0 == 0 and _overrides(giorgio) == 0 and own_skin >= 3 and skin0 == skin1)

	# --- the walking grid, and walking in
	var xf: Transform3D = f.global_transform
	var rm: Rect2 = s.room
	var wall_p: Vector3 = xf * Vector3(rm.position.x + 0.1, 0, rm.get_center().y)
	var door_in: Vector3 = Interiors.door_in(str(o["sid"]))
	var door_out: Vector3 = xf * Vector3(float(s.info.get("door_x", 0.0)), 0, rm.end.y + 0.9)
	var path: Array = m._find_path(Vector3(Town.TOWN_ARRIVE), door_in)
	var end: Vector3 = path[-1] if not path.is_empty() else Vector3.ZERO
	_check("on the walking grid: its side wall solid (%s), the floor inside the door open (%s), and a path from Maple Grove's square in through the door (%d points, ends %.1f m from the spot, inside %s)" % [not m._walkable(m._cell(wall_p)), m._walkable(m._cell(door_in)), path.size(), end.distance_to(door_in), Interiors.inside_of(end)],
		not m._walkable(m._cell(wall_p)) and m._walkable(m._cell(door_in)) and path.size() >= 2 and end.distance_to(door_in) < 0.8 and Interiors.inside_of(end) == str(o["sid"]))
	m.set_mode(m.Mode.LIVE)
	m.player.position = door_out + Vector3(0, 0, 1.5)
	await _look(spot + Vector3(0, 0, 2), 16.0)
	var roof_out: bool = (s.parts["roof"] as Node3D).visible
	await m._shot("95_town_company.png")
	m.player.position = door_in
	await _look(spot, 9.0)
	await m._wait(0.6)
	var roof_in: bool = (s.parts["roof"] as Node3D).visible
	_check("from outside its roof is on (%s); with her inside it's off (%s), the door open (%.1f) and its click box out of the way (%d)" % [roof_out, not roof_in, s.open, f.body.collision_layer],
		roof_out and not roof_in and s.open > 0.5 and f.body.collision_layer == 0)
	await m._shot("95_town_inside.png")
	# winter (all of Act 2): the snow overlay takes its roof only, and it is indoors for the snowfall
	if m.get("weather") != null:
		var roots: Array = m.weather._roots()
		var whole: bool = roots.has(f)
		var pieces_in: int = roots.filter(func(n): return n is Node3D and n != f and m.furniture.has(n) and tg.carries(f, n)).size()
		var roof_snow: bool = roots.any(func(n): return n is Node and str((n as Node).name).begins_with("roof") and f.is_ancestor_of(n))
		_check("snow: the overlay is offered its roof (%s), not the whole building (%s) nor the %d pieces inside (%d of them), and inside counts as indoors for the snowfall (%s)" % [roof_snow, whole, inside_n, pieces_in, m.weather._indoors(door_in)],
			roof_snow and not whole and pieces_in == 0 and m.weather._indoors(door_in))
	tg.hand_action(h, "talk")
	await m._wait(0.3)
	var said: String = m.hud.dlg_text.text
	_check("talking to %s: '%s'" % [h.display_name(), said], said.contains(str(rec.get("name", "?"))) and m.hud.dlg_name.text == h.display_name())
	m.cam_target = h.position + Vector3(0, 1.3, 0)
	m.cam_dist = 3.2
	var pitch0: float = m.cam_pitch
	var yaw0: float = m.cam_yaw
	m.cam_pitch = deg_to_rad(20.0)
	m.cam_yaw = h.rotation.y
	m.cam_yaw_goal = h.rotation.y
	await m._wait(0.7)
	await m._shot("95_town_keeper.png")
	m.cam_pitch = pitch0
	m.cam_yaw = yaw0
	m.cam_yaw_goal = yaw0
	if m.hud.has_method("hide_dialogue"):
		m.hud.hide_dialogue()

	# --- furniture of hers inside it
	m.set_mode(m.Mode.BUILD)
	var free_spot := Vector3.INF
	var room_w: Rect2 = tg.room_world(f)
	for j in range(1, int(room_w.size.y * 2.0) - 1):
		for i in range(1, int(room_w.size.x * 2.0) - 1):
			var q := Vector3(room_w.position.x + i * 0.5, 0, room_w.position.y + j * 0.5)
			if free_spot == Vector3.INF and _valid("pouf", q):
				free_spot = q
	var out_ok := _valid("pouf", spot + Vector3(5, 0, -1))
	_check("a pouf from the catalogue can go inside it (%s) and not out on the plot's grass (%s)" % [free_spot != Vector3.INF, out_ok], free_spot != Vector3.INF and not out_ok)

	# --- remodelling: a partition and a doorway, her own floor, her own colour outside
	var part = null
	var dway = null
	c0 = Game.coins
	await _look(spot, 9.0)
	for j in range(1, int(room_w.size.y * 2.0) - 1):
		for i in range(2, int(room_w.size.x * 2.0) - 2):
			var q := Vector3(room_w.position.x + i * 0.5, 0, room_w.position.y + j * 0.5)
			if part == null and _valid("partition_wall", q):
				m.ghost_rot = 0
				m._begin_place("partition_wall")
				_click(q)
				m._cancel_ghost()
				for x in m.furniture:
					if is_instance_valid(x) and x.item_id == "partition_wall":
						part = x
	var paid_part := c0 - Game.coins
	var solid: bool = part != null and not m._walkable(m._cell(part.position))
	if part != null:
		dway = m._spawn_furniture("partition_door", part.position, 0)
		m.furniture.erase(part)
		part.queue_free()
		m._rebuild_grid()
	var through: bool = dway != null and m._walkable(m._cell(dway.position))
	_check("a partition wall from the catalogue goes up inside it (%s, %dc) and blocks the way (%s); a partition doorway in its place can be walked through (%s)" % [part != null, paid_part, solid, through],
		part != null and paid_part == int(Catalog.ITEMS["partition_wall"]["price"]) and solid and through)
	if dway != null:
		m.furniture.erase(dway)
		dway.queue_free()
		m._rebuild_grid()
	var walls_before: Array = _skin_ids(f)
	c0 = Game.coins
	m.builder.set_tool("floor")
	m.builder.floor_kind = "tile_white"
	m.builder.click(Interiors.door_in(str(o["sid"])))
	var floor_paid := c0 - Game.coins
	c0 = Game.coins
	m.builder.set_tool("paint")
	m.builder.paint_kind = "sky"
	m.builder.click(f.position + Vector3(0, 0, sz.y * 0.5 + 0.3))
	var paint_paid := c0 - Game.coins
	m.builder.set_tool("")
	await m._wait(0.3)
	rec = tg.record_of(int(f.get_meta("co", 0)))
	_check("the Floor tool inside lays white tile through its room (%dc, floor '%s', drawn %s); the Paint tool on it paints its outside sky blue (%dc, '%s', its wall surfaces changed %s); Heart Bakery's still its own (%s)" % [floor_paid, str(rec.get("floor", "")), f.get_node_or_null("CompanyFloor") != null, paint_paid, str(rec.get("paint", "")), _skin_ids(f) != walls_before, _skin_ids(town_bakery) == skin0],
		floor_paid > 0 and str(rec.get("floor", "")) == "tile_white" and f.get_node_or_null("CompanyFloor") != null and paint_paid > 0 and str(rec.get("paint", "")) == "sky" and _skin_ids(f) != walls_before and _skin_ids(town_bakery) == skin0)
	m.set_mode(m.Mode.LIVE)
	m.player.position = door_out + Vector3(0.8, 0, 2.0)
	await _look(spot + Vector3(0, 0, 1.5), 13.0)
	await m._shot("95_town_remodel.png")
	m.set_mode(m.Mode.BUILD)

	# --- moved and turned: its furniture and its keeper go too
	var inside: Array = m.furniture.filter(func(x): return x != f and tg.carries(f, x))
	var rel0: Array = inside.map(func(x): return (f.global_transform.affine_inverse() * x.position).snapped(Vector3.ONE * 0.01))
	f.position += Vector3(-3.0, 0, -1.0)
	f.set_rot(1)
	m._rebuild_grid()
	await m._wait(0.3)
	var rel1: Array = inside.map(func(x): return (f.global_transform.affine_inverse() * x.position).snapped(Vector3.ONE * 0.01))
	var k2: Dictionary = Interiors.keeper(str(o["sid"]))
	var wall2: Vector3 = f.global_transform * Vector3(rm.position.x + 0.1, 0, rm.get_center().y)
	_check("moved 3 m and turned a quarter: its %d pieces keep their places inside (%s), the keeper is behind the counter again (%.1f m), its wall is solid where it stands now (%s) and open where it stood (%s)" % [inside.size(), rel0 == rel1, h.position.distance_to(k2["pos"]), not m._walkable(m._cell(wall2)), m._walkable(m._cell(wall_p))],
		rel0 == rel1 and h.position.distance_to(k2["pos"]) < 0.6 and not m._walkable(m._cell(wall2)) and m._walkable(m._cell(wall_p)))
	f.position -= Vector3(-3.0, 0, -1.0)
	f.set_rot(0)
	m._rebuild_grid()
	await m._wait(0.3)

	# --- picked up, turned and set down again with the game's own clicks
	m.set_mode(m.Mode.BUILD)
	m.player.position = door_out + Vector3(3.0, 0, 4.0)
	await _look(spot, 20.0)
	await m._wait(0.5)
	var rel_a: Array = inside.map(func(x): return (f.global_transform.affine_inverse() * x.position).snapped(Vector3.ONE * 0.01))
	_click(spot + Vector3(0, 3.6, 0)) # its roof: the click box only takes clicks from outside, in build mode
	var held: bool = m.ghost == f
	var back_ok := false
	var turned_ok := false
	if held:
		m._update_ghost(m.cam.unproject_position(spot))
		back_ok = m._placement_valid(f, f.position)
		for _q in 4: # all the way round in quarter turns (Shift+R): R alone turns 15 degrees since 2026-12-05
			m._turn_ghost(15.0, true)
		m._update_ghost(m.cam.unproject_position(spot))
		turned_ok = m.ghost_valid
		_click(spot)
		if m.ghost != null:
			m._cancel_ghost()
	await m._wait(0.6)
	var rel_b: Array = inside.map(func(x): return (f.global_transform.affine_inverse() * x.position).snapped(Vector3.ONE * 0.01))
	_check("picked up by a click on it in build mode (%s), it can go back where it stood with its own furniture on the grid (%s, after a full turn %s); set down, it is hers again (%s) with its pieces in place (%s) and its keeper at the counter (%.1f m)" % [held, back_ok, turned_ok, m.furniture.has(f), rel_a == rel_b, h.position.distance_to(Interiors.keeper(str(o["sid"]))["pos"])],
		held and back_ok and turned_ok and m.furniture.has(f) and m.ghost == null and rel_a == rel_b and h.position.distance_to(Interiors.keeper(str(o["sid"]))["pos"]) < 0.6)

	# --- the world editor, opened and closed with a company standing: none of it in the layout
	if god.is_admin():
		god.set_active(true)
		await m._wait(0.4)
		var during: String = JSON.stringify(god.layout())
		var no_co: bool = not during.contains("co_bakery") and not during.contains("\"co\"")
		god.set_active(false)
		await m._wait(0.4)
		_check("the world editor opened and closed with a company standing: the layout it would save has none of it (%s; same as before her town: %s), and the company is still open (%s)" % [no_co, during == lay0, tg.opened.has(f)],
			no_co and tg.opened.has(f))
	m.set_mode(m.Mode.BUILD)

	# --- a save and a load
	var name0 := str(rec.get("name", ""))
	var keeper0 := str(rec.get("keeper", ""))
	var count0: int = m.furniture.size()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(Game.to_dict()))
	var entries: Array = JSON.parse_string(JSON.stringify(m.furniture.map(func(x): return m.furniture_entry(x))))
	var has_co: bool = entries.any(func(e): return int((e as Dictionary).get("co", 0)) == int(f.get_meta("co", 0)))
	for x in m.furniture.duplicate():
		if not furn0.has(x):
			m.furniture.erase(x)
			x.queue_free()
	Game.flags.erase("companies")
	m._rebuild_grid()
	await m._wait(0.7)
	var gone: bool = tg.opened.is_empty() and not Interiors.shops.has(str(o["sid"])) and not is_instance_valid(h)
	Game.from_dict(saved)
	for e in entries:
		var found := false
		for x in m.furniture:
			if JSON.stringify(JSON.parse_string(JSON.stringify(m.furniture_entry(x)))) == JSON.stringify(e):
				found = true
		if not found:
			m._spawn_entry(e)
	m.buildplus.apply_saved()
	b.refresh_world()
	m._rebuild_grid()
	await m._wait(0.8)
	var f2 = null
	for x in m.furniture:
		if is_instance_valid(x) and x.item_id == cid:
			f2 = x
	var o2b: Dictionary = tg.opened.get(f2, {}) if f2 != null else {}
	var rec2: Dictionary = tg.record_of(int(f2.get_meta("co", 0))) if f2 != null else {}
	var h2 = o2b.get("keeper")
	_check("the save keeps its number (%s); with it gone nothing is left (%s); loaded, it is '%s' with %s again (was '%s', %s), its tile and paint kept, no furniture twice (%d pieces, %d before), her road still reaching town (%d)" % [has_co, gone, str(rec2.get("name", "")), h2.title if h2 != null else "-", name0, keeper0, m.furniture.size(), count0, tg.road_state(door + Vector3(0, 0, 0.6))],
		has_co and gone and f2 != null and str(rec2.get("name", "")) == name0 and str(rec2.get("floor", "")) == "tile_white" and str(rec2.get("paint", "")) == "sky" and f2.get_node_or_null("CompanyFloor") != null and h2 != null and h2.title == keeper0 and m.furniture.size() == count0 and tg.road_state(door + Vector3(0, 0, 0.6)) == 2)

	# --- a second one, a stand-in kind, for the street's picture
	if f2 != null:
		var spot2 := spot + Vector3(-7.5, 0, 0)
		var door2: Vector3 = spot2 + Vector3(0, 0, Catalog.ITEMS["co_icecream"]["size"].y * 0.5 + 0.8)
		_paint(door + Vector3(-1.0, 0, 0.6), Vector3(door2.x - 1.5, 0, door.z + 0.6))
		m.set_mode(m.Mode.BUILD)
		await _look(spot + Vector3(-3, 0, 2), 26.0)
		m._begin_place("co_icecream")
		_click(spot2)
		m._cancel_ghost()
		await m._wait(0.8)
		var ice = null
		for x in m.furniture:
			if is_instance_valid(x) and x.item_id == "co_icecream":
				ice = x
		var o4: Array = tg.objectives()
		_check("an ice cream parlour beside it on the same road (%s, toast '%s'): two companies, the steps now %s" % [ice != null, m.hud.toast_label.text, str(o4.map(func(x): return str(x["id"])))],
			ice != null and tg.count() == 2 and o4.any(func(x): return str(x["id"]) == "growth_more") and o4.any(func(x): return str(x["id"]) == "growth_hall"))
		m.set_mode(m.Mode.LIVE)
		m.player.position = door + Vector3(-3, 0, 2)
		await _look(spot + Vector3(-3.5, 0, 1), 20.0)
		await m._shot("95_town_street.png")

	# --- the town hall: her town's name, her share of what the street sells, the keepers' own goods
	if f2 != null:
		await _hall_checks(f2, plot, door)

	# --- the newcomers her companies bring
	if f2 != null:
		Game.hour = 11.5
		await m._wait(1.3)
		var want_n: int = tg.guests_wanted()
		var inside_g := 0
		var dressed := 0
		var names: Array = []
		for g in tg.guests:
			names.append(g.title)
			if str(Interiors.inside_of(g.position)).begins_with("co_"):
				inside_g += 1
			if _overrides(g) >= 1:
				dressed += 1
		var theo = m.townsfolk.find("tf_theo") if m.townsfolk.built else null
		_check("two companies bring %d newcomers, one each (%s): %d built, each a townsperson's model in other clothes (%d recoloured), %d already inside a company (far off, nobody watches them walk); no sweater row while 'tourists_buy' is off (%d rows)" % [want_n, ", ".join(names), tg.guests.size(), dressed, inside_g, tg.guest_actions(tg.guests[0]).size() if not tg.guests.is_empty() else -1],
			want_n == 2 and tg.guests.size() == 2 and dressed == 2 and inside_g >= 1 and tg.guest_actions(tg.guests[0]).size() == 1 and (theo == null or _overrides(theo) == 0))
		var walk: Array = tg._road_walk(Vector3(Town.TOWN_ARRIVE), tg.door_point(f2), false)
		var on_road := 0
		for q in walk:
			if tg.road_state(q) != 0 or tg.nearest_road(q, 1.6)["state"] != 0:
				on_road += 1
		var w_end: Vector3 = walk[-1] if not walk.is_empty() else Vector3.ZERO
		_check("the walk out from Maple Grove keeps to the road: %d points, %d%% of them on or beside road, ending %.1f m from the bakery's door" % [walk.size(), roundi(100.0 * on_road / maxi(1, walk.size())), w_end.distance_to(tg.door_point(f2))],
			walk.size() > 6 and on_road >= walk.size() * 0.7 and w_end.distance_to(tg.door_point(f2)) < 1.2)
		m.player.position = door + Vector3(-3, 0, 3)
		await _look(spot + Vector3(-3.5, 0, 0), 15.0)
		await m._wait(0.8)
		await m._shot("95_town_visitors.png")
		var g0 = tg.guests[0]
		tg.guest_action(g0, "talk")
		await m._wait(0.2)
		var gline: String = m.hud.dlg_text.text
		if m.hud.has_method("hide_dialogue"):
			m.hud.hide_dialogue()
		# a bench she has put out by her street: one of them sits down on it
		var bench = m._spawn_furniture("bench", door + Vector3(1.0, 0, 3.4), 2)
		m._rebuild_grid()
		g0.position = door + Vector3(0, 0, 1.0)
		var sent: bool = tg._to_bench(g0) and g0.bench == bench
		print("TOWN bench: stand walkable %s, chosen %s" % [m._walkable(m._cell(m.townsfolk.bench_stand(bench, 0.45))), str(g0.bench.position) if g0.bench != null else "-"])
		g0.position = g0.goal
		await m._wait(1.3)
		var sat: bool = g0.state == "bench" and g0.anim_override == "SitIdle" and g0.position.distance_to(bench.position) < 1.2
		await _look(bench.position, 8.0)
		await m._shot("95_town_bench.png")
		_check("a bench put out by the street: %s walks over (%s) and sits on it (%s, %.1f m from it)" % [g0.title, sent, sat, g0.position.distance_to(bench.position)], sent and sat)
		Game.hour = 19.6
		await m._wait(1.5)
		var going := 0
		for g in tg.guests:
			if g.state in ["to_town", "stroll", "leaving", "away"]:
				going += 1
		_check("%s says '%s'; after their hours they head back (%d of %d on their way or gone)" % [g0.title, gline, going, tg.guests.size()], gline.length() > 10 and m.hud.dlg_name.text == g0.title and going == tg.guests.size())
		Game.hour = 11.5

	# --- sold
	if f2 != null:
		var sid2 := str(o2b.get("sid", ""))
		m.furniture.erase(f2)
		f2.queue_free()
		m._rebuild_grid()
		await m._wait(0.7)
		_check("sold: no walk-in left (%s), its keeper gone (%s), the ground open again (%s), the newcomers down to the other company's %d" % [not Interiors.shops.has(sid2), not is_instance_valid(h2), m._walkable(m._cell(wall_p)), tg.guests.size()],
			not Interiors.shops.has(sid2) and not is_instance_valid(h2) and m._walkable(m._cell(wall_p)) and tg.guests.size() == 1)

	# --- every kind: opened, its keeper at a post she can walk to, its furniture clear of itself
	await _all_kinds(plot, furn0)

	await _restore(flags0, furn0, coins0, hour0, act0, pos0, bytes0, lay0)


## Each of the seven kinds stood on the plot in turn (no road asked: this is about what's inside).
func _all_kinds(plot: Rect2, furn0: Array) -> void:
	m.set_mode(m.Mode.LIVE)
	for id in tg.kinds:
		if tg.kinds[id].get("hall", false) == true:
			continue
		var cid := "co_" + str(id)
		for x in m.furniture.duplicate():
			if not furn0.has(x):
				m.furniture.erase(x)
				x.queue_free()
		m._rebuild_grid()
		await m._wait(0.3)
		var sz: Vector2 = Catalog.ITEMS[cid]["size"]
		var at := Vector3.INF
		m._begin_place(cid)
		if m.ghost != null:
			for i in range(0, int(plot.size.x - sz.x) * 2):
				var q := Vector3(plot.position.x + 0.5 + sz.x * 0.5 + i * 0.5, 0, plot.end.y - 0.6 - sz.y * 0.5)
				if at == Vector3.INF and tg.site_ok(m.ghost, m.ghost.footprint_at(q)):
					at = q
			m._cancel_ghost()
		if at == Vector3.INF:
			_check("%s: a clear spot on the plot (lot %s)" % [cid, str(sz)], false)
			continue
		var f = m._spawn_furniture(cid, at, 0)
		m._rebuild_grid()
		await m._wait(0.8)
		var o: Dictionary = tg.opened.get(f, {})
		var sid := str(o.get("sid", ""))
		var s = Interiors.shops.get(sid)
		var h = o.get("keeper")
		var k: Dictionary = Interiors.keeper(sid)
		var pieces: Array = m.furniture.filter(func(x): return x != f and not furn0.has(x))
		var room: Rect2 = tg.room_world(f) if s != null else Rect2()
		var clash: Array = []
		var outside_n := 0
		for i in pieces.size():
			if not room.grow(Interiors.T + 0.1).encloses(pieces[i].footprint()): # the town's own layouts stand pieces against the walls
				outside_n += 1
			for j in range(i + 1, pieces.size()):
				if not pieces[i].is_flat() and not pieces[j].is_flat() and (pieces[i].footprint() as Rect2).grow(-0.02).intersects(pieces[j].footprint()):
					clash.append("%s/%s" % [pieces[i].item_id, pieces[j].item_id])
		var door_in: Vector3 = Interiors.door_in(sid) if s != null else Vector3.ZERO
		var talk: Vector3 = k.get("talk", Vector3.ZERO)
		var way: Array = m._find_path(tg.door_point(f), talk) if not k.is_empty() else []
		var w_end: Vector3 = way[-1] if not way.is_empty() else Vector3.INF
		var post_ok: bool = not k.is_empty() and m._walkable(m._cell(k["pos"])) and m._walkable(m._cell(talk))
		_check("%s '%s': walk-in (%s), keeper %s at a post on open floor (%s), reached from the door outside (%.1f m short), %d pieces all inside its room (%d out) and none on another (%s)" % [str(Catalog.ITEMS[cid]["name"]), str(tg.record_of(int(f.get_meta("co", 0))).get("name", "")), s != null, h.display_name() if h != null else "-", post_ok, w_end.distance_to(talk) if w_end != Vector3.INF else -1.0, pieces.size(), outside_n, str(clash)],
			s != null and h != null and post_ok and w_end != Vector3.INF and w_end.distance_to(talk) < 0.9 and pieces.size() >= 3 and outside_n == 0 and clash.is_empty())
		m.player.position = door_in
		m.set_mode(m.Mode.LIVE)
		await _look(Vector3(at.x, 0, at.z - (2.0 if sz.y > 8.0 else 0.0)), 10.0 if sz.y < 8.0 else 19.0)
		await m._wait(1.5)
		await m._shot("95_town_kind_%s.png" % str(id))


## The town hall (Alex, 2026-12-01): one only, naming the town for good, a share of what the companies
## sold the day before paid each morning and shown on the morning card, the companies paying for
## themselves in about two weeks (the café soonest, the bakery last), and the keepers selling Nora
## what the town's own shop of that kind sells.
func _hall_checks(bakery, plot: Rect2, door: Vector3) -> void:
	const EmpireGoals = preload("res://scripts/empire_goals.gd")
	var day0: int = Game.day
	var rate: float = tg.rate()
	var days := {}
	var take := {}
	for id in tg.kinds:
		var k: Dictionary = tg.kinds[id]
		if k.get("hall", false) == true:
			continue
		take[id] = float(k.get("sales", 0)) * rate
		days[id] = float(Catalog.ITEMS["co_" + str(id)]["price"]) / maxf(1.0, float(take[id]))
	var avg := 0.0
	for id in days:
		avg += float(days[id]) / days.size()
	var most := ""
	var least := ""
	for id in take:
		if most == "" or float(take[id]) > float(take[most]):
			most = id
		if least == "" or float(take[id]) < float(take[least]):
			least = id
	print("TOWN payback: ", ", ".join(days.keys().map(func(i): return "%s %dc a day, %.1f days" % [i, roundi(take[i]), days[i]])))
	_check("at %d%% a company pays for itself in %.1f days on average (each between 11 and 18), the %s taking most a day (%dc) and the %s least (%dc)" % [roundi(rate * 100), avg, most, roundi(take[most]), least, roundi(take[least])],
		avg > 13.0 and avg < 15.0 and days.values().all(func(d): return d > 11.0 and d < 18.0) and most == "cafe" and least == "bakery")
	var none: Dictionary = tg.commission_for(day0)
	_check("without a town hall she takes nothing (%dc), and the hall is a town piece in place of the Mayor's Office shell (%s, shell listed %s) at %dc" % [int(none["coins"]), Catalog.TOWN.has("co_townhall"), Catalog.TOWN.has("w_building_mayor"), int(Catalog.ITEMS["co_townhall"]["price"])],
		int(none["coins"]) == 0 and Catalog.TOWN.has("co_townhall") and not Catalog.TOWN.has("w_building_mayor") and int(Catalog.ITEMS["co_townhall"]["price"]) > 0)
	# the hall goes up (stood on the plot directly: its road rule is the companies' own, checked above)
	var sz: Vector2 = Catalog.ITEMS["co_townhall"]["size"]
	var at := Vector3.INF
	m.set_mode(m.Mode.BUILD)
	m._begin_place("co_townhall")
	if m.ghost != null:
		for i in range(0, int(plot.size.x - sz.x) * 2):
			var q := Vector3(plot.end.x - 0.5 - sz.x * 0.5 - i * 0.5, 0, plot.position.y + 0.6 + sz.y * 0.5)
			var fr: Rect2 = m.ghost.footprint_at(q)
			if at == Vector3.INF and tg.site_ok(m.ghost, fr) and not m.furniture.any(func(x): return (x.footprint() as Rect2).grow(2.0).intersects(fr)):
				at = q
		m._cancel_ghost()
	if at == Vector3.INF:
		_check("a clear spot for the town hall (lot %s)" % str(sz), false)
		return
	var hall = m._spawn_furniture("co_townhall", at, 0)
	m._rebuild_grid()
	await m._wait(0.7)
	m._begin_place("co_townhall")
	var second: String = tg.road_why(m.ghost) if m.ghost != null else "-"
	m._cancel_ghost()
	m.set_mode(m.Mode.LIVE)
	var spot = hall.get_node_or_null("HallSpot")
	var rows: Array = (spot.ke_actions() as Array).map(func(r): return str(r["label"])) if spot != null else []
	_check("the town hall stands (%s) with a menu of its own (%s), solid on the walking grid (%s), and a second is refused ('%s')" % [tg.hall() == hall, str(rows), not m._walkable(m._cell(at)), second],
		tg.hall() == hall and spot != null and rows.size() >= 2 and str(rows[0]).begins_with("Name your town") and not m._walkable(m._cell(at)) and second.contains("already"))
	# naming it
	var o_name: Array = tg.objectives().filter(func(x): return str(x["id"]) == "growth_name")
	var short_why: String = tg.name_why("a")
	spot.ke_action("hall_name")
	await m._wait(0.3)
	var open_ok: bool = tg.naming_open()
	m.player.position = tg.door_point(hall) + Vector3(0, 0, 2.0)
	await _look(at + Vector3(0, 0, 3.0), 22.0)
	await m._shot("95_town_naming.png")
	tg._name_edit.text = "Larkfield"
	tg._name_confirm()
	await m._wait(0.3)
	var again: bool = tg.name_town("Otherton")
	var sign: Node = hall.get_node_or_null("TownName")
	rows = (spot.ke_actions() as Array).map(func(r): return str(r["label"]))
	_check("naming: the step shows (%d), 'a' is refused ('%s'), the panel opens (%s) and closes on a name (%s); she is in %s for good (a second name refused: %s), it is over the door ('%s') and the menu no longer offers it (%s)" % [o_name.size(), short_why, open_ok, not tg.naming_open(), tg.town_name(), not again, str(sign.get_node("Text").text).replace("\n", " ") if sign != null else "-", str(rows)],
		o_name.size() == 1 and short_why != "" and open_ok and not tg.naming_open() and tg.town_name() == "Larkfield" and not again and sign != null and str(sign.get_node("Text").text).contains("LARKFIELD") and not rows.any(func(r): return str(r).begins_with("Name your town")))
	await m._shot("95_town_hall.png")
	# the morning after: her share of what stood all of yesterday
	var early: Dictionary = tg.commission_for(day0 - 1)
	Game.day = day0 + 1
	var want := 0
	var sold := 0
	for f in tg.open_list():
		var co := int(tg.opened[f]["co"])
		sold += tg.sales_on(tg.kind_of(f), co, day0)
		want += roundi(tg.sales_on(tg.kind_of(f), co, day0) * rate)
	var c0: int = Game.coins
	tg._on_day_started(Game.day)
	var got: int = Game.coins - c0
	var card: Dictionary = tg.commission_card()
	var text: String = EmpireGoals.ledger_text()
	_check("nothing for a day before they stood (%dc); the next morning her %d%% of the %dc two companies sold is paid (%dc, wanted %dc), with a toast ('%s')" % [int(early["coins"]), roundi(rate * 100), sold, got, want, m.hud.toast_label.text],
		int(early["coins"]) == 0 and want > 0 and got == want and m.hud.toast_label.text.contains("Larkfield"))
	_check("the morning card has it, company by company: %s" % text.replace("\n", " | "),
		int(card.get("coins", 0)) == want and (card.get("lines", []) as Array).size() == 4 and text.contains("Larkfield") and text.contains("Town hall's") and text.contains("All told") and text.contains(str(tg.record_of(int(bakery.get_meta("co", 0))).get("name", "?"))))
	m.goals.show_ledger()
	await m._wait(0.3)
	await m._shot("95_town_morning.png")
	# the keepers sell what the town's own shop of that kind sells
	var bk = tg.opened[bakery]["keeper"]
	var b_rows: Array = (tg.hand_actions(bk) as Array).map(func(r): return str(r["id"]))
	var ice_rows: Array = []
	for f in tg.open_list():
		if str(tg.opened[f]["kind"]) == "icecream":
			ice_rows = (tg.hand_actions(tg.opened[f]["keeper"]) as Array).map(func(r): return str(r["id"]))
	var p0: int = Game.count("pastry")
	c0 = Game.coins
	tg.hand_action(bk, "buy_pastry") # what the shop panel's card does (its rows are folded into shop_open since 2026-12-02)
	_check("the bakery's keeper sells pastries as Giorgio does (rows %s; one bought: %d -> %d pastries for %dc, Giorgio's price %dc), no sweater row; the ice cream parlour's has nothing to sell yet (%s)" % [str(b_rows), p0, Game.count("pastry"), c0 - Game.coins, m._pastry_price(), str(ice_rows)],
		b_rows == ["talk", "shop_open"] and not b_rows.has("sell_sweater") and Game.count("pastry") == p0 + 1 and c0 - Game.coins == m._pastry_price() and ice_rows == ["talk"])
	Game.take_item("pastry", 1)
	Game.day = day0


func _valid(id: String, p: Vector3) -> bool:
	m._begin_place(id)
	if m.ghost == null:
		return false
	m.ghost.position = Vector3(p.x, 0, p.z)
	var ok: bool = m._placement_valid(m.ghost, m.ghost.position)
	m._cancel_ghost()
	return ok


func _restore(flags0: Dictionary, furn0: Array, coins0: int, hour0: float, act0: int, pos0: Vector3, bytes0: PackedByteArray, lay0: String) -> void:
	for x in m.furniture.duplicate():
		if not furn0.has(x):
			m.furniture.erase(x)
			x.queue_free()
	Game.flags = flags0
	m.buildplus.apply_saved()
	m.forage.apply()
	Game.act = act0
	m.builder.refresh_world()
	m.buildplus.sync_town()
	m._rebuild_grid()
	m.set_mode(m.Mode.LIVE)
	Game.coins = coins0
	Game.hour = hour0
	m.player.position = pos0
	TownGrowth.on = false
	await m._wait(0.7)
	var bytes1 := FileAccess.get_file_as_bytes(LAYOUT)
	_check("left as found: no company open (%d), no newcomer (%d), data/world_layout.json untouched (%s), god mode's layout as before (%s)" % [m.towngrowth.opened.size(), m.towngrowth.guests.size(), bytes1 == bytes0, JSON.stringify(m.god.layout()) == lay0],
		m.towngrowth.opened.is_empty() and m.towngrowth.guests.is_empty() and bytes1 == bytes0 and JSON.stringify(m.god.layout()) == lay0)
