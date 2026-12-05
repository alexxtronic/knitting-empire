extends RefCounted
## --only=floors: building up (Alex, 2026-12-05, play-test note 5: "a 20+ floor skyscraper in theory").
##  - house_builder.gd's levels: a 4 x 4 m room on Brookside, a flight of stairs up (Stairs in the Walls list),
##    walls on Floor 2 over it, stairs again, and so on up to Floor 6 (level 5); a wall above the ground
##    refused until there are stairs up to it; the roof only on the top, a slab and the stairwell under each floor.
##  - The Level row hides the floors over the one being built on; Nora walks from the ground floor up to
##    Floor 6 and back (her own path up the flights, the hook that stands her on each floor), clicks on a
##    floor above land on it, first person climbs the flight, the save keeps it (flags only), undo takes the
##    last wall away. 99_floors_*.png.

const HouseBuilder = preload("res://scripts/house_builder.gd")

const LAYOUT := "res://data/world_layout.json"
const RING := [["6,16,h", "wall"], ["8,16,h", "wall"], ["10,16,v", "wall"], ["10,18,v", "wall"], ["8,20,h", "hdoor"], ["6,20,h", "wall"], ["6,18,v", "wall"], ["6,16,v", "wall"]]

var m: Node


func _check(label: String, ok: bool) -> void:
	m._check("floors: " + label, ok)


func run(main: Node) -> void:
	m = main
	var layout0 := FileAccess.get_md5(LAYOUT)
	await _build_up()
	_check("data/world_layout.json is untouched", FileAccess.get_md5(LAYOUT) == layout0)


func _look(p: Vector3, dist: float) -> void:
	m._set_cam_lock(false)
	m.cam_target = p
	m.cam_dist = dist
	await m._wait(0.7)


## The stairs of level l: the first column climbing south, the next climbing north (a zig-zag in a 4 x 4 room).
func _stairs_at(l: int) -> Array:
	return [Vector2i(3, 8), 0] if l % 2 == 0 else [Vector2i(4, 9), 2]


func _build_up() -> void:
	var b = m.builder
	var flags0 := {}
	for n in HouseBuilder.UNDO_FLAGS + ["plots_owned"]:
		flags0[n] = Game.flags[n].duplicate(true) if Game.flags.has(n) else null
	var coins0: int = Game.coins
	var inv0: Dictionary = Game.inv.duplicate()
	Game.coins = 300000
	Game.inv["wood"] = 0
	Game.set_flag("plots_owned", ["brookside"])
	b.refresh_world()
	m.forage.apply()
	m.player.walk([])
	m.player.position = Vector3(9.0, 0, 23.0)
	m.set_mode(m.Mode.BUILD)
	await _look(Vector3(8, 0, 18), 20.0)
	# the ground floor: a 4 x 4 m room with a door
	b.set_tool("wall")
	for w in RING:
		b.place(str(w[0]), str(w[1]))
	var room_ok: bool = b.rooms.size() == 1 and (b.rooms[0]["cells"] as Array).size() == 4
	_check("a 4 x 4 m room closes on Brookside (%d rooms, %d walls)" % [b.rooms.size(), b.edges().size()], room_ok and b.edges().size() == 8)
	var no_stairs: Dictionary = b.check("6,16,h@1", "wall")
	_check("a wall on the floor above is refused until there are stairs up to it ('%s')" % no_stairs["why"], not no_stairs["ok"] and "stairs" in str(no_stairs["why"]).to_lower())
	_check("the Level row can't go up yet (top %d)" % b.top_selectable(), b.top_selectable() == 0)
	# stairs and floors up to level 5
	var coins1: int = Game.coins
	for l in 5:
		b.set_level(l)
		var st: Array = _stairs_at(l)
		b.set_tool("stairs")
		var chk: Dictionary = b.check_stairs(st[0], st[1], l)
		if not bool(chk["ok"]):
			_check("stairs fit on %s (%s)" % [HouseBuilder.level_name(l), chk["why"]], false)
		b.place_stairs(st[0], st[1])
		b.set_level(l + 1)
		b.set_tool("wall")
		for w in RING:
			b.place(HouseBuilder.lkey(str(w[0]), l + 1), str(w[1]))
		if l == 0:
			await m._wait(0.3)
			await m._shot("99_floors_floor2.png")
	var cells_ok := true
	for l in range(1, 6):
		if not b.lv_cells.has(l) or (b.lv_cells[l] as Dictionary).size() != 4:
			cells_ok = false
	_check("five floors stand over the room: %d walls above the ground, %d flights, each floor a closed room of four cells (%s), top selectable %d, paid %dc" % [b.edges_above().size(), b.stairs().size(), cells_ok, b.top_selectable(), coins1 - Game.coins],
		b.edges_above().size() == 40 and b.stairs().size() == 5 and cells_ok and b.top_selectable() == 5 and b.sel_level == 5)
	var key_walls := true
	for k in b.edges_above():
		if HouseBuilder.lvl(str(k)) < 1 or not "@" in str(k):
			key_walls = false
	_check("wall keys above the ground carry their level ('x,z,h@2') and every older key means the ground floor (%d on the ground)" % b.edges_at(0).size(), key_walls and b.edges_at(0).size() == 8 and b.edges_at(0).keys().all(func(k): return not "@" in str(k)))
	# the roof sits on the top; each floor under it is a slab
	var roofs_by: Dictionary = {}
	for r in m.roofs:
		var par: Node = (r["node"] as Node).get_parent()
		roofs_by[par.name] = int(roofs_by.get(par.name, 0)) + 1
	var top_roof_y := -1.0
	for r in m.roofs:
		if (r["node"] as Node).get_parent().name == "Level5":
			top_roof_y = (r["node"] as Node3D).position.y
	_check("the only roof is on the top floor (%s; its ridge base at %.2f m)" % [str(roofs_by), top_roof_y],
		roofs_by.get("Level5", 0) >= 1 and not roofs_by.has("Level1") and not roofs_by.has("Level4") and not m.roofs.any(func(r): return str(r["group"]) == "room0") and absf(top_roof_y - (5.0 * HouseBuilder.FLOOR_H + m.WALL_H)) < 0.01)
	var slabs := 0
	for l in range(1, 6):
		var root: Node = b._level_root(l)
		for c in root.get_children():
			if c is MeshInstance3D and absf((c as MeshInstance3D).position.y - (l * HouseBuilder.FLOOR_H - 0.1)) < 0.01:
				slabs += 1
	_check("every floor has its slab, cut round the stairwell (%d slab pieces)" % slabs, slabs >= 5)
	# the level selector hides what's above the floor she builds on
	var vis := func() -> String:
		var s := ""
		for l in range(1, 6):
			s += "1" if (b._level_nodes[l] as Node3D).visible else "0"
		return s
	b.set_level(2)
	var v2: String = vis.call()
	await _look(Vector3(8, 5.6, 18), 17.0)
	await m._shot("99_floors_selected_floor3.png")
	b.set_level(0)
	var v0: String = vis.call()
	await _look(Vector3(8, 0, 18), 17.0)
	await m._shot("99_floors_selected_ground.png")
	b.set_level(5)
	var v5: String = vis.call()
	await _look(Vector3(8, 7.0, 18), 24.0)
	await m._shot("99_floors_top.png")
	_check("the Level row shows only the floors up to the one built on (Floor 3: %s, ground: %s, Floor 6: %s)" % [v2, v0, v5], v2 == "11000" and v0 == "00000" and v5 == "11111")
	_check("the HUD row names it (%s)" % m.hud.level_label.text, m.hud.level_label.text == "Floor 6" and not m.hud.level_up_btn.disabled == false)
	# the stairs' own tool: refused where it doesn't fit
	b.set_level(1)
	b.set_tool("stairs")
	var again: Dictionary = b.check_stairs(Vector2i(3, 8), 0, 1)
	_check("a second flight where the first comes through is refused ('%s')" % again["why"], not again["ok"])
	b.set_tool("")
	# first person: a ground-floor flight climbed with W
	m.set_mode(m.Mode.LIVE)
	b.set_level(0)
	await m._wait(0.5)
	# walking: from the road outside up to Floor 6 and back down
	var start := Vector3(9.0, 0, 23.0)
	var goal := Vector3(9.0, 5.0 * HouseBuilder.FLOOR_H, 18.0)
	m.player.walk([])
	m.player.position = start
	m.cam_target = start
	await m._wait(0.3)
	var path: Array = m._find_path(start, goal)
	_check("there's a way from outside to Floor 6 (%d points)" % path.size(), path.size() >= 12)
	m.player.walk(path)
	var t := 0.0
	var seen := {}
	var top_y := 0.0
	var shot1 := false
	while (not m.player.path.is_empty()) and t < 150.0:
		await m._wait(0.2)
		t += 0.2
		top_y = maxf(top_y, m.player.position.y)
		seen[int(roundf(m.player.position.y / HouseBuilder.FLOOR_H))] = true
		if not shot1 and m.player.position.y > 1.2 and m.player.position.y < 1.8:
			shot1 = true
			await m._shot("99_floors_climbing.png")
	await m._wait(0.6)
	var dy: float = m.player.position.y - goal.y
	var dxz := Vector2(m.player.position.x - goal.x, m.player.position.z - goal.z).length()
	_check("Nora climbs from the ground to Floor 6 (%.0f s, floors passed %s, %.2f m off its floor, %.2f m from the spot)" % [t, str(seen.keys()), dy, dxz], absf(dy) < 0.1 and dxz < 0.8 and seen.size() >= 6)
	m.cam_target = m.player.position
	await m._wait(0.8)
	await m._shot("99_floors_nora_top.png")
	var inside: String = str(m.builder.level_cap())
	_check("up on Floor 6 she sees all of it (cap %s)" % inside, int(inside) >= 5)
	# a click on that floor lands on it
	var spot := Vector3(9.0, goal.y, 18.0)
	var mp: Vector2 = m.cam.unproject_position(spot)
	var hit: Variant = m._ground_point(mp)
	_check("a click on the floor she stands on lands on it (%s)" % str(hit), hit != null and absf((hit as Vector3).y - goal.y) < 0.01 and Vector2((hit as Vector3).x - spot.x, (hit as Vector3).z - spot.z).length() < 0.2)
	# and back down
	var path2: Array = m._find_path(m.player.position, start)
	m.player.walk(path2)
	t = 0.0
	while (not m.player.path.is_empty()) and t < 150.0:
		await m._wait(0.2)
		t += 0.2
	await m._wait(0.6)
	var dxz2 := Vector2(m.player.position.x - start.x, m.player.position.z - start.z).length()
	_check("and back down to the road (%.0f s, %.2f m up, %.2f m from where she began)" % [t, m.player.position.y, dxz2], absf(m.player.position.y) < 0.1 and dxz2 < 0.8)
	# first person up the ground floor's flight: W from the foot
	var geo: Dictionary = HouseBuilder.flight_geo(0, Vector2i(3, 8), 0)
	var ap: Vector2 = geo["start"] + (geo["v"] as Vector2) * 0.6 + Vector2(1.4, 0) # east of the foot, on the ground
	m.player.walk([])
	m.player.position = Vector3(ap.x, 0, ap.y)
	await m._wait(0.3)
	m.fps.enter()
	await m._wait(0.3)
	m.fps.yaw = atan2(1.0, 0.0) # facing west (-x)
	m.fps.pitch = 0.0
	m.fps.key_down[KEY_W] = true
	var tf := 0.0
	var fy := 0.0
	while tf < 6.0:
		await m._wait(0.1)
		tf += 0.1
		fy = maxf(fy, m.player.position.y)
		if m.player.position.y > 0.5:
			break
	m.fps.key_down.clear()
	await m._wait(0.2)
	_check("in first person W steps onto the foot of the flight and up it (%.2f m up after %.1f s)" % [fy, tf], fy > 0.4)
	m.fps.leave()
	await m._wait(0.2)
	# save and load keep it all (flags only: nothing goes in the world layout)
	var snap_walls: Dictionary = b.edges().duplicate(true)
	var snap_stairs: Dictionary = b.stairs().duplicate(true)
	m.player.position = start
	b.refresh_world()
	_check("rebuilt from the flags it's all there (%d walls, %d flights, top %d)" % [b.edges().size(), b.stairs().size(), b.top_selectable()], b.edges() == snap_walls and b.stairs() == snap_stairs and b.top_selectable() == 5)
	# undo takes the last wall away
	m.set_mode(m.Mode.BUILD)
	b.set_level(5)
	var walls_before: int = b.edges().size()
	var up_before: int = b.edges_above().size()
	b.set_tool("wall")
	b.place("6,16,h@6", "wall") # no stairs up from Floor 6: refused
	var refused: bool = b.edges().size() == walls_before
	# the last wall of the top floor, taken down then undone
	var last_k := "10,18,v@5"
	b.set_tool("deconstruct")
	b.sel_level = 5
	b.hover = last_k
	b.remove(last_k)
	var gone: bool = not b.edges().has(last_k) and b.lv_cells.get(5, {}).is_empty()
	var coins_gone: int = Game.coins
	m.build_undo()
	await m._wait(0.3)
	_check("a wall above Floor 6 is refused with no stairs up to it (%s); taking the last of the top floor down opens its room (%s) and Undo puts it back (%s, %d walls above, %d before)" % [refused, gone, b.edges().has(last_k), b.edges_above().size(), up_before],
		refused and gone and b.edges().has(last_k) and b.edges_above().size() == up_before and Game.coins < coins_gone)
	var undo_stairs_before: int = b.stairs().size()
	b.set_level(4)
	b.remove_stairs(HouseBuilder.stair_key(4, Vector2i(3, 8)))
	var removed: bool = b.stairs().size() == undo_stairs_before - 1
	m.build_undo()
	await m._wait(0.2)
	_check("the Take down tool takes a flight out (%s) and Undo puts it back (%d flights)" % [removed, b.stairs().size()], removed and b.stairs().size() == undo_stairs_before)
	# leave the farm as found
	b.set_tool("")
	m.set_mode(m.Mode.LIVE)
	for n in flags0:
		if flags0[n] == null:
			Game.flags.erase(n)
		else:
			Game.set_flag(n, flags0[n])
	Game.coins = coins0
	Game.inv = inv0
	b.sel_level = 0
	b.refresh_world()
	m.forage.apply()
	m.player.position = Vector3(9.0, 0, 23.0)
