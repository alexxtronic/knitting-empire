extends RefCounted
## --only=land: her land and Steve's land sales (land.gd). A pen panel by the house is allowed; one 25 m
## out from the house is refused with Steve's hint; Steve's "Buy land…" opens the map picker; 100 m² bought
## there over a hill and a tree in Larkspur Downs clears the tree and levels the hill, and a pen panel
## there is then allowed; Act 1 can't pass its cap; a save's flag lays it all back. Saves
## 97_land_picker.png, 97_land_before.png and 97_land_after.png (the minimap's outline in it). Puts the flags back.

var m: Node


func _edge_at(x: float, z: float) -> String:
	return m.homestead.edge_key(int(floor(x)), int(floor(z)), false)


func _tree_near(r: Rect2):
	for el in m.god.els:
		if el.scenery and not el.cut and str(el.kind).contains("tree") and r.has_point(Vector2(el.xf.origin.x, el.xf.origin.z)):
			return el
	return null


func run(main: Node) -> void:
	m = main
	var land = m.land
	m._check("land: there is her land", land != null)
	if land == null:
		return
	var keep_land = Game.flags.get("land", null)
	var keep_coins: int = Game.coins
	var keep_act: int = Game.act
	Game.act = 1
	Game.flags.erase("land")
	await m._wait(0.8)
	# --- her home land
	var hr: Rect2 = m.house_rect()
	var near := _edge_at(hr.end.x + 6.0, hr.get_center().y)
	var why_near: String = m.homestead.edge_problem(near)
	m._check("land: a pen panel 6 m from the house is on her land (%s)" % why_near, not why_near.contains("not your land"))
	var far := _edge_at(hr.get_center().x, hr.position.y - 25.0)
	var why_far: String = m.homestead.edge_problem(far)
	m._check("land: 25 m out it's refused with Gary's hint (%s)" % why_far, why_far.contains("not your land") and why_far.contains("Gary"))
	# --- Steve's row
	var steve = m._villager("gary") # Gary sells land (the name is the old one)
	var rows: Array = m._villager_actions(steve).filter(func(a): return a["id"] == "land_buy")
	m._check("land: Gary's menu has Buy land", rows.size() == 1)
	# --- a hill with a tree in the downs
	Game.coins = 100000
	var pick := Rect2()
	var tree = null
	var top := Vector2.ZERO
	for md in m.regions.mounds:
		var c := Vector2(float(md[0]), float(md[1]))
		if float(md[4]) < 0.6:
			continue
		for off in [Vector2.ZERO, Vector2(4, 0), Vector2(-4, 0), Vector2(0, 4), Vector2(0, -4), Vector2(8, 0), Vector2(0, 8)]:
			var r: Rect2 = land.square(Vector3(c.x + off.x, 0, c.y + off.y), 10)
			var t = _tree_near(r)
			if t != null and land.problem(r) == "" and m.regions.relief(r.get_center().x, r.get_center().y) > 0.4:
				pick = r
				tree = t
				top = r.get_center()
				break
		if tree != null:
			break
	m._check("land: found a hill with a tree to buy (%s)" % str(pick), tree != null)
	if tree == null:
		_restore(keep_land, keep_coins, keep_act)
		return
	var h_before: float = m.regions.relief(top.x, top.y)
	m.player.position = Vector3(pick.position.x - 3.0, m.regions.relief(pick.position.x - 3.0, top.y), top.y)
	await _look(Vector3(top.x, 0, top.y))
	await m._shot("97_land_before.png")
	var inside := _edge_at(top.x + 1.2, top.y + 1.2)
	var why_in: String = m.homestead.edge_problem(inside)
	m._check("land: before buying, a pen there is refused (%s)" % why_in, why_in.contains("not your land"))
	# --- Steve's map
	# the real click path: the ring's rows (as the pie menu shows them), then the click's own walk and arrival
	var ring_ids: Array = m.ring_rows(steve).map(func(a): return str(a["id"]))
	m._check("land: Gary's ring has one Buy land row (%s)" % str(ring_ids), ring_ids.count("land_buy") == 1)
	var ring_labels: Array = m.ring_rows(steve).map(func(a): return str(a["label"]))
	m._check("land: and no other land rows beside it (%s)" % str(ring_labels), ring_labels.filter(func(l): return l.to_lower().contains("land")).size() == 1)
	m.player.position = steve.position + Vector3(0.0, 0.0, 2.5)
	var wm = m.world_map
	# from her eyes first (Alex's play-test: the row did nothing in first person, where the map refuses to open)
	m.fps.enter()
	await m._wait(0.4)
	m._check("land: she is in first person for the click (%s)" % str(m.fps.active), m.fps.active)
	m._do_action(steve, "land_buy")
	var tf := 0.0
	while not wm.active and tf < 12.0:
		await m._wait(0.25)
		tf += 0.25
	m._check("land: Buy land in Gary's ring opens the map even from first person (%.1fs, first person now %s)" % [tf, str(m.fps.active)], wm.active and wm.land_mode == land)
	wm.close()
	if m.fps.active:
		m.fps.leave()
	await m._wait(0.3)
	m._do_action(steve, "land_buy")
	var tw := 0.0
	while not wm.active and tw < 12.0:
		await m._wait(0.25)
		tw += 0.25
	m._check("land: clicking Buy land in Gary's ring walks to him and opens the map (%.1fs)" % tw, wm.active and wm.land_mode == land)
	await m._shot("97_land_ring_map.png")
	wm.close()
	# his shop menu has it too: the same row, run from the card
	m.shop_menu.open(steve)
	await m._wait(0.3)
	var card_ids: Array = m.shop_menu.rows().map(func(a): return str(a["id"]))
	m._check("land: Gary's shop menu has a Buy land card (%s)" % str(card_ids), card_ids.has("land_buy"))
	m.shop_menu.buy("land_buy")
	await m._wait(0.5)
	m._check("land: the card opens the map in land mode and closes the shop", wm.active and wm.land_mode == land and not m.shop_menu.visible)
	wm.close()
	m._villager_action(steve, "land_buy")
	await m._wait(0.5)
	m._check("land: Buy land opens the map in land mode", wm.active and wm.land_mode == land)
	var t0 := 0.0
	while wm.is_drawing() and t0 < 25.0:
		await m._wait(0.25)
		t0 += 0.25
	wm.zoom_at(wm.to_screen(Vector3(top.x, 0, top.y)), 3.0)
	m._check("land: a click on the map sets the spot", wm.click(wm.to_screen(Vector3(top.x, 0, top.y))))
	wm.land_spot = Vector3(top.x, 0, top.y) # exactly the square looked at (the click rounds through the screen)
	wm._land_slider.value = 10
	m._check("land: the slider sets a 10 m side (100 m²)", wm.land_side == 10 and is_equal_approx(wm.land_rect().get_area(), 100.0))
	await m._wait(0.3)
	await m._shot("97_land_picker.png")
	var coins0: int = Game.coins
	var ok: bool = wm.land_buy()
	m._check("land: Buy bought it for %dc" % (coins0 - Game.coins), ok and coins0 - Game.coins == land.price(100.0) and land.area_bought() == 100)
	await m._wait(0.8)
	m._check("land: the tree on it is cleared", tree.cut)
	var h_after: float = m.regions.relief(top.x, top.y)
	m._check("land: the hill under it is levelled (%.2f m -> %.2f m)" % [h_before, h_after], h_after < 0.02)
	why_in = m.homestead.edge_problem(inside)
	m._check("land: a pen there is now allowed (%s)" % why_in, why_in == "")
	m.player.position = Vector3(pick.position.x - 3.0, m.regions.relief(pick.position.x - 3.0, top.y), top.y)
	await _look(Vector3(top.x, 0, top.y))
	await m._shot("97_land_after.png")
	# --- Act 1's cap
	var big: Rect2 = land.square(Vector3(top.x, 0, top.y + 60.0), 44) # 1,936 m² more: past 2,000
	var why_cap: String = land.problem(big)
	m._check("land: Act 1 can't pass 2,000 m² (%s)" % why_cap, why_cap.contains("Act 1"))
	var one: Rect2 = land.square(Vector3(-150, 0, 0), 45) # 2,025 m² on its own
	m._check("land: nor buy 2,025 m² at once", land.problem(one).contains("Act 1"))
	Game.act = 2
	m._check("land: Act 2's cap is higher", not land.problem(big).contains("Act"))
	Game.act = 1
	m._check("land: Maple Grove isn't for sale", land.problem(land.square(Vector3(50, 0, 0), 4)).contains("Maple Grove"))
	m._check("land: nor her own land again", land.problem(land.square(Vector3(4, 0, 0), 4)) != "")
	# --- the save keeps it
	var d = JSON.parse_string(JSON.stringify(Game.to_dict()))
	Game.flags.erase("land")
	await m._wait(1.0)
	m._check("land: without the flag the hill and the tree are back", m.regions.relief(top.x, top.y) > 0.3 and not tree.cut)
	Game.set_flag("land", d["flags"]["land"])
	await m._wait(1.0)
	m._check("land: a save's flag lays it back (cleared, levelled, %d m²)" % land.area_bought(), tree.cut and m.regions.relief(top.x, top.y) < 0.02 and land.area_bought() == 100)
	_restore(keep_land, keep_coins, keep_act)
	await m._wait(1.0)


func _restore(keep_land, coins: int, act: int) -> void:
	if keep_land == null:
		Game.flags.erase("land")
	else:
		Game.flags["land"] = keep_land
	Game.coins = coins
	Game.act = act


func _look(p: Vector3, dist := 22.0) -> void:
	m._set_cam_lock(false)
	m.cam_target = p
	m.cam_dist = dist
	await m._wait(1.2)
