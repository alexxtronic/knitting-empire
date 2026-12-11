extends RefCounted
## --only=xmaslights: Christmas lights on the town's businesses and on trees (xmas_lights.gd).

const Town = preload("res://scripts/town.gd")
const Forage = preload("res://scripts/forage.gd")

var m


func _c(label: String, ok: bool) -> void:
	m._check("xmaslights: " + label, ok)


func _rows(g: Vector3) -> Array:
	return (m.ground_actions(g) as Array).filter(func(r): return str(r["id"]).begins_with("xmas_"))


func _median_ms(frames: int) -> float:
	var xs: Array = []
	var last := Time.get_ticks_usec()
	for i in frames:
		await m.get_tree().process_frame
		var now := Time.get_ticks_usec()
		xs.append((now - last) / 1000.0)
		last = now
	xs.sort()
	return float(xs[xs.size() / 2])


func _bakery() -> Dictionary:
	for b in m.xmas_lights.businesses():
		if str(b["key"]) == "building_bakery":
			return b
	return {}


func run(main_node: Node) -> void:
	m = main_node
	var xl = m.xmas_lights
	var keep_flags: Dictionary = Game.flags.duplicate(true)
	var keep_coins: int = Game.coins
	var keep_day: int = Game.day
	var keep_act: int = Game.act
	var keep_hour: float = Game.hour
	var keep_pos: Vector3 = m.player.position
	var shots_ok := true

	Game.set_flag("act1_done")
	Game.flags["first_snow_done"] = true
	Game.flags.erase("xmas_lights")
	Game.coins = 5000
	Game.hour = 12.0
	await m._wait(0.8)

	var bk := _bakery()
	_c("the bakery is a business to light", not bk.is_empty())
	var bn: Node3D = bk["node"]
	var br: Rect2 = (bk["rects"] as Array)[0]
	var g := Vector3(br.get_center().x, 0, br.end.y + 0.3) # just in front of the bakery's door
	for b in xl.businesses():
		var o: Dictionary = xl._outline(b["node"])
		print("XMAS business %s box %s eave %.2f" % [b["key"], o["box"], o["eave"]])

	# outside Winter: nothing
	Game.act = 1
	Game.day = 1
	await m._wait(0.9)
	_c("Act 1 day 1 is not Winter (%s)" % Game.season_name(), Game.season_name() != "Winter")
	_c("no rows and xmas_ok false outside Winter", _rows(g).is_empty() and Game.flags.get("xmas_ok") == false)

	# Winter (Act 2 is winter whatever the day)
	Game.act = 2
	await m._wait(0.9)
	_c("Winter: xmas_ok true", Game.flags.get("xmas_ok") == true and xl._ok)
	var rows := _rows(g)
	print("XMAS rows at bakery front: ", rows)
	_c("a row for the bakery with its price", rows.size() == 1 and str(rows[0]["id"]) == "xmas_b:building_bakery" and str(rows[0]["label"]).contains("150c") and bool(rows[0]["enabled"]))
	var far := _rows(Vector3(g.x, 0, g.z + 60.0))
	_c("no row 60 m from every business", far.is_empty())

	# the first snow not yet done, with that module on, blocks it
	var was: bool = bool(m.module_on.get("first_snow", false))
	m.module_on["first_snow"] = true
	Game.flags.erase("first_snow_done")
	xl._refresh_ok()
	_c("with the first snow module on and not done, no lights", not xl._ok and _rows(g).is_empty())
	Game.flags["first_snow_done"] = true
	m.module_on["first_snow"] = was
	xl._refresh_ok()

	# buying a building's lights
	var c0: int = Game.coins
	var r0: Dictionary = _rows(g)[0]
	m._ground_action(str(r0["id"]), g, g)
	await m._wait(0.9)
	var st: Dictionary = xl.st()
	_c("coins paid (150) and the flag set", Game.coins == c0 - 150 and (st["b"] as Dictionary).has("building_bakery"))
	var mi: MultiMeshInstance3D = xl.bnodes.get("building_bakery", null)
	_c("a MultiMesh child of the building with bulbs (%d)" % (mi.multimesh.instance_count if mi else 0), mi != null and mi.get_parent() == bn and mi.multimesh.instance_count > 30 and mi.visible)
	var phases := {}
	for i in mi.multimesh.instance_count:
		phases[snappedf(mi.multimesh.get_instance_custom_data(i).r, 0.01)] = 1
	var cols := {}
	for i in mi.multimesh.instance_count:
		cols[mi.multimesh.get_instance_color(i).to_html()] = 1
	_c("per-bulb twinkle phases differ (%d) and four colours (%d)" % [phases.size(), cols.size()], phases.size() > 20 and cols.size() == 4)
	_c("the material is the twinkle shader, no OmniLight in it", mi.multimesh.mesh.material is ShaderMaterial and (mi.multimesh.mesh.material as ShaderMaterial).shader.code.contains("INSTANCE_CUSTOM") and mi.find_children("*", "OmniLight3D", true, false).is_empty())
	_c("lit shops lose their row", _rows(g).is_empty())
	_c("count() = 1", xl.count() == 1)
	var first_h := (mi.multimesh.get_instance_transform(0).origin.y)
	_c("bulbs hang at the eaves (y %.2f)" % first_h, first_h > 1.0 and first_h < 8.0)
	# poor
	Game.coins = 10
	var g2 := _bakery()
	var other: Dictionary = {}
	for b in xl.businesses():
		if str(b["key"]) != "building_bakery":
			other = b
			break
	var og: Vector3 = (other["node"] as Node3D).global_position + Vector3(0, 0, 6)
	var prow := _rows(og)
	_c("too poor: the row is greyed with what is short", prow.size() >= 1 and not bool(prow[0]["enabled"]) and str(prow[0]["label"]).contains("Need"))
	Game.coins = 5000

	# trees
	var tree = null
	var best := 1e9
	for el in m.god.els:
		if el.scenery and Forage.is_tree(str(el.kind)) and not el.cut and not el.deleted:
			var d: float = Vector2(el.xf.origin.x, el.xf.origin.z).distance_to(Vector2(m.player.position.x, m.player.position.z))
			if d < best and d > 3.0:
				best = d
				tree = el
	_c("found a tree (%.0f m away)" % best, tree != null)
	var trows: Array = []
	for cb in m.extra_tree_rows:
		trows.append_array(cb.call(tree))
	_c("the tree menu has the lights row", trows.any(func(r): return str(r["id"]) == "xmas_tree" and str(r["label"]).contains("40c")))
	# the ground ring near a tree (the axe in hand fells on a click, so the tree menu can't be reached)
	var tg := Vector3(tree.xf.origin.x + 1.0, 0, tree.xf.origin.z)
	var grows := _rows(tg).filter(func(r): return str(r["id"]) == "xmas_tree_g")
	_c("ground ring near a tree has the lights row", grows.size() == 1 and str(grows[0]["label"]).contains("40c") and bool(grows[0]["enabled"]))
	_c("no tree row 12 m from the tree", _rows(Vector3(tg.x + 12.0, 0, tg.z)).filter(func(r): return str(r["id"]) == "xmas_tree_g").size() <= 1)
	var cg: int = Game.coins
	m._ground_action("xmas_tree_g", tg, tg)
	await m._wait(0.9)
	var tkey: String = Forage.key_of(tree)
	_c("bought through the ground ring: 40c and lit", Game.coins == cg - 40 and (xl.st()["t"] as Dictionary).has(tkey) and xl.tnodes.has(tkey))
	_c("that tree's ground row is gone", _rows(tg).filter(func(r): return str(r["id"]) == "xmas_tree_g" and Forage.key_of(xl.nearest_unlit_tree(tg)) == tkey).is_empty())
	(xl.st()["t"] as Dictionary).erase(tkey)
	Game.coins = cg
	await m._wait(0.9)
	_c("unlit again: its lights node is dropped", not xl.tnodes.has(tkey))

	# a building's outline ignores revival's Rundown dressing
	var o1: Dictionary = xl._outline(bn)
	var rd := Node3D.new()
	rd.name = "Rundown"
	var junk := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1, 1, 1)
	junk.mesh = bm
	junk.position = Vector3(30, 40, 30)
	rd.add_child(junk)
	bn.add_child(rd)
	var o2: Dictionary = xl._outline(bn)
	_c("outline the same with a Rundown child", (o1["box"] as AABB).is_equal_approx(o2["box"]) and is_equal_approx(float(o1["eave"]), float(o2["eave"])))
	bn.remove_child(rd)
	rd.free()

	m.player.position = Vector3(tree.xf.origin.x, 0, tree.xf.origin.z + 7.0) # south of it, so it isn't faded out of the camera's way
	await m._wait(0.6)
	var c1: int = Game.coins
	var handled := false
	for cb in m.extra_tree_actions:
		if bool(cb.call("xmas_tree", tree)):
			handled = true
	await m._wait(0.9)
	var key: String = Forage.key_of(tree)
	var tm: MultiMeshInstance3D = xl.tnodes.get(key, null)
	_c("tree bought: 40c, flag, node with 70 bulbs", handled and Game.coins == c1 - 40 and (xl.st()["t"] as Dictionary).has(key) and tm != null and tm.multimesh.instance_count == 70 and tm.visible)
	var pos0: Vector3 = tm.multimesh.get_instance_transform(0).origin
	_c("bulbs are round the crown, up the tree", tm.multimesh.get_instance_transform(69).origin.y > pos0.y + 1.0)
	_c("count() = 2", xl.count() == 2)
	# felled hides, regrown shows
	m.forage._set_cut(tree, true)
	await m._wait(0.9)
	_c("felled: its lights hide", not tm.visible)
	m.forage._set_cut(tree, false)
	await m._wait(0.9)
	_c("grown back: its lights show", tm.visible)
	# faded out of the camera's way (see_through.gd keeps a stand-in for the tree): the lights go with it
	var ghost := MeshInstance3D.new()
	ghost.set_meta("mats", [])
	ghost.set_meta("fade", 1.0)
	m.add_child(ghost)
	m.see_through._ghosts[tree] = ghost
	xl._sync()
	var hid: bool = not tm.visible
	m.see_through._ghosts.erase(tree)
	ghost.queue_free()
	xl._sync()
	_c("faded out of the camera's way: its lights hide, and come back with it", hid and tm.visible)
	# cleared for good drops them
	var cl: Dictionary = Game.flag("cleared", {}).duplicate()
	cl[key] = 1
	Game.flags["cleared"] = cl
	await m._wait(0.9)
	_c("cleared for good: the lights are dropped", not (xl.st()["t"] as Dictionary).has(key) and not xl.tnodes.has(key))
	cl.erase(key)
	Game.flags["cleared"] = cl

	# outside Winter, packed away
	Game.act = 1
	await m._wait(0.9)
	_c("outside Winter the building's lights are hidden", not mi.visible and not xl.root.visible)
	Game.act = 2
	await m._wait(0.9)
	_c("back in Winter they show again", mi.visible and xl.root.visible)

	# a JSON round trip
	var snap: String = JSON.stringify(xl.st())
	var parsed: Variant = JSON.parse_string(snap)
	Game.flags["xmas_lights"] = parsed
	for k in xl.bnodes.keys():
		if is_instance_valid(xl.bnodes[k]):
			xl.bnodes[k].free()
	xl.bnodes.clear()
	await m._wait(0.9)
	_c("after a JSON round trip the bakery is lit again", xl.bnodes.has("building_bakery") and xl.count() == 1)

	# the cap
	var capd: Dictionary = {}
	for i in 60:
		capd["fake@%d,0" % i] = 1
	(xl.st())["t"] = capd
	var tr2: Array = []
	for cb in m.extra_tree_rows:
		tr2.append_array(cb.call(tree))
	_c("60 trees: the row is greyed", tr2.size() == 1 and not bool(tr2[0]["enabled"]))
	var okb: bool = xl.buy_tree(tree)
	_c("a 61st is refused", not okb and (xl.st()["t"] as Dictionary).size() == 60)
	(xl.st())["t"] = {}
	for k in xl.tnodes.keys():
		if is_instance_valid(xl.tnodes[k]):
			xl.tnodes[k].queue_free()
	xl.tnodes.clear()

	# --- pictures at night: the shop, a tree, the square ------------------------------------------
	Game.hour = 21.0
	Game.coins = 20000
	for b in xl.businesses():
		xl.buy_building(str(b["key"]))
	await m._wait(0.6)
	m.player.position = bn.global_position + Vector3(0, 0, 9.0)
	await m._wait(1.6)
	await m._shot("99_lights_shop_night.png")
	# the trees nearest the square
	var sq := Vector3(52, 0, -1)
	var trees: Array = []
	for el in m.god.els:
		if el.scenery and Forage.is_tree(str(el.kind)) and not el.cut and not el.deleted:
			trees.append(el)
	trees.sort_custom(func(a, b): return Vector2(a.xf.origin.x - sq.x, a.xf.origin.z - sq.z).length() < Vector2(b.xf.origin.x - sq.x, b.xf.origin.z - sq.z).length())
	var nlit := 0
	for el in trees:
		if nlit >= 40:
			break
		if xl.buy_tree(el):
			nlit += 1
	await m._wait(1.0)
	_c("%d trees lit round the square, count() %d" % [nlit, xl.count()], nlit == 40 and xl.count() >= 45)
	# a lit tree close up
	var t0 = trees[0]
	m.player.position = Vector3(t0.xf.origin.x, 0, t0.xf.origin.z + 7.0)
	await m._wait(1.6)
	await m._shot("99_lights_tree_night.png")
	m.player.position = Vector3(Town.TOWN_ARRIVE)
	await m._wait(1.6)
	await m._shot("99_lights_square.png")

	# frame time, lit against unlit (vsync off, the square at night)
	var vs := DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await m._wait(0.5)
	var lit: float = await _median_ms(120)
	xl.root.visible = false
	for k in xl.bnodes:
		(xl.bnodes[k] as Node3D).visible = false
	xl.on = false # keep _sync from showing them again
	await m._wait(0.3)
	var unlit: float = await _median_ms(120)
	xl.on = true
	var lit2: float = 0.0
	await m._wait(0.9)
	lit2 = await _median_ms(120)
	DisplayServer.window_set_vsync_mode(vs)
	var draws := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	print("XMAS frame time at night, the square: lit %.2f ms and %.2f ms, unlit %.2f ms (%d lit things, %.0f draw calls)" % [lit, lit2, unlit, xl.count(), draws])
	_c("lit frames within 4 ms of unlit (%.2f / %.2f vs %.2f)" % [lit, lit2, unlit], minf(lit, lit2) - unlit < 4.0)

	# put everything back
	for k in xl.bnodes.keys():
		if is_instance_valid(xl.bnodes[k]):
			xl.bnodes[k].queue_free()
	for k in xl.tnodes.keys():
		if is_instance_valid(xl.tnodes[k]):
			xl.tnodes[k].queue_free()
	xl.bnodes.clear()
	xl.tnodes.clear()
	Game.flags = keep_flags
	Game.coins = keep_coins
	Game.day = keep_day
	Game.act = keep_act
	Game.hour = keep_hour
	m.player.position = keep_pos
