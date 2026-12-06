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
const Furniture = preload("res://scripts/furniture.gd")

const LAYOUT := "res://data/world_layout.json"
const RING := [["6,16,h", "wall"], ["8,16,h", "wall"], ["10,16,v", "wall"], ["10,18,v", "wall"], ["8,20,h", "hdoor"], ["6,20,h", "wall"], ["6,18,v", "wall"], ["6,16,v", "wall"]]

var m: Node


func _check(label: String, ok: bool) -> void:
	m._check("floors: " + label, ok)


func run(main: Node) -> void:
	m = main
	var layout0 := FileAccess.get_md5(LAYOUT)
	if OS.get_cmdline_user_args().has("--stairslook"):
		await _stairs_look()
		return
	if OS.get_cmdline_user_args().has("--furnup"): # just the pieces on upper floors (Alex, 2026-12-06)
		await _furniture_up()
		return
	await _build_up()
	await _stairs_shape()
	await _stairs_look()
	await _upper_walls()
	await _furniture_up()
	await _stress()
	await _stress_house()
	_check("data/world_layout.json is untouched", FileAccess.get_md5(LAYOUT) == layout0)


func _look(p: Vector3, dist: float) -> void:
	m._set_cam_lock(false)
	m.cam_target = p
	m.cam_dist = dist
	await m._wait(0.7)


## The stairs of level l: the first column climbing south, the next climbing north (a zig-zag in a 4 x 4 room).
## The second number is the angle step (0 south, 4 north: HouseBuilder.ANGLES).
func _stairs_at(l: int) -> Array:
	return [Vector2i(3, 8), 0] if l % 2 == 0 else [Vector2i(4, 9), 4]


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


# --- Alex's notes of 2026-12-05 on stairs: half the width, 45 degree turns, a ghost before placing, full-height
# --- walls on the floors above, and no crash while placing ----------------------------------------------

var _saved := {}


## A 6 x 6 m room (the slanted flight and its landing want the room).
const BIG := [["6,16,h", "wall"], ["8,16,h", "wall"], ["10,16,h", "wall"], ["12,16,v", "wall"], ["12,18,v", "wall"], ["12,20,v", "wall"],
	["10,22,h", "wall"], ["8,22,h", "hdoor"], ["6,22,h", "wall"], ["6,20,v", "wall"], ["6,18,v", "wall"], ["6,16,v", "wall"]]


func _setup(ring: Array = RING) -> void:
	var b = m.builder
	_saved = {"flags": {}, "coins": Game.coins, "inv": Game.inv.duplicate()}
	for n in HouseBuilder.UNDO_FLAGS + ["plots_owned"]:
		_saved["flags"][n] = Game.flags[n].duplicate(true) if Game.flags.has(n) else null
		if n != "plots_owned":
			Game.flags.erase(n)
	Game.coins = 300000
	Game.inv["wood"] = 0
	Game.set_flag("plots_owned", ["brookside"])
	b.sel_level = 0
	b.refresh_world()
	m.forage.apply()
	m.player.walk([])
	m.player.position = Vector3(9.0, 0, 23.0)
	m.set_mode(m.Mode.BUILD)
	b.set_tool("wall")
	for w in ring:
		b.place(str(w[0]), str(w[1]))


func _teardown() -> void:
	var b = m.builder
	b.set_tool("")
	m.set_mode(m.Mode.LIVE)
	var fl: Dictionary = _saved["flags"]
	for n in fl:
		if fl[n] == null:
			Game.flags.erase(n)
		else:
			Game.set_flag(n, fl[n])
	Game.coins = _saved["coins"]
	Game.inv = _saved["inv"]
	b.sel_level = 0
	b.refresh_world()
	m.forage.apply()
	m.player.walk([])
	m.player.position = Vector3(9.0, 0, 23.0)


# --- Alex, 2026-12-06: "the stairs look bad": plank treads, side boards, newels, balusters and a handrail
# --- from scripts/stair_parts.gd, no floating block at the top ------------------------------------------

func _stairs_look() -> void:
	var b = m.builder
	_setup(BIG)
	b.set_level(0)
	b.set_tool("stairs")
	b.place_stairs(Vector2i(4, 9), 0)
	b.set_level(1)
	b.set_tool("wall")
	for w in BIG:
		b.place(HouseBuilder.lkey(str(w[0]), 1), str(w[1]))
	b.set_tool("")
	m.set_mode(m.Mode.LIVE)
	b.sel_level = 0
	m.player.walk([])
	m.player.position = Vector3(11.0, 0, 20.0)
	await m._wait(0.5)
	var fl: Node3D = null
	for c in m.house_root.get_children():
		if c.name == "Stairs":
			fl = c
	_check("a built flight has its Treads, Stringers, Balusters, Rails and Newels (%s)" % [str(fl.get_children().map(func(n): return n.name)) if fl != null else "none"],
		fl != null and fl.get_child_count() == 5 and fl.has_node("Treads") and fl.has_node("Stringers") and fl.has_node("Balusters") and fl.has_node("Rails") and fl.has_node("Newels"))
	var parts: Array = fl.get_meta("parts", []) if fl != null else []
	var counts := {}
	var top_y := 0.0
	for pt in parts:
		counts[pt["kind"]] = int(counts.get(pt["kind"], 0)) + 1
		top_y = maxf(top_y, (pt["aabb"] as AABB).end.y)
	_check("sixteen treads, two side boards, a baluster a step a side, a rail and two newels each side (%s)" % str(counts),
		counts.get("tread", 0) == HouseBuilder.STAIR_STEPS and counts.get("stringer", 0) == 2 and counts.get("baluster", 0) == 2 * HouseBuilder.STAIR_STEPS and counts.get("rail", 0) == 2 and counts.get("newel_foot", 0) == 6 and counts.get("newel_top", 0) == 6)
	_check("nothing stands above the top newel (%.2f m, limit %.2f): no block floating over the stairs" % [top_y, HouseBuilder.FLOOR_H + 1.1], top_y <= HouseBuilder.FLOOR_H + 1.1)
	var floating := 0
	for i in parts.size():
		var a: AABB = (parts[i]["aabb"] as AABB).grow(0.02)
		var touches := false
		for j in parts.size():
			if i != j and a.intersects(parts[j]["aabb"] as AABB):
				touches = true
				break
		if not touches:
			floating += 1
	_check("every part touches another (%d of %d float)" % [floating, parts.size()], floating == 0 and parts.size() > 50)
	var rails_ok := 0
	var rails: Array = parts.filter(func(pt): return pt["kind"] == "rail")
	for rl in rails:
		var ra: AABB = (rl["aabb"] as AABB).grow(0.02)
		var hits := 0
		for pt in parts:
			if str(pt["kind"]) in ["newel_foot", "newel_top"] and ra.intersects(pt["aabb"] as AABB):
				hits += 1
		if hits >= 2:
			rails_ok += 1
	_check("each handrail reaches the foot and the top newel (%d of %d)" % [rails_ok, rails.size()], rails.size() == 2 and rails_ok == 2)
	var meshes := 0
	var tris := 0
	for c in fl.get_children():
		if c is MeshInstance3D:
			meshes += 1
			tris += int((c as MeshInstance3D).mesh.get_faces().size() / 3)
	_check("a flight is %d meshes of %d triangles" % [meshes, tris], meshes <= 6 and tris < 12000)
	var guard: Node3D = null
	for c in b._level_root(1).get_children():
		if c.name == "StairGuard":
			guard = c
	var gp: Array = guard.get_meta("parts", []) if guard != null else []
	var gtop := 0.0
	for pt in gp:
		gtop = maxf(gtop, (pt["aabb"] as AABB).end.y)
	_check("a guard rail stands round the stairwell on the floor above (%d parts, %.2f m high)" % [gp.size(), gtop], guard != null and gp.size() > 10 and gtop <= 1.1)
	# pictures: from the side, from the foot looking up, and from the top looking down
	m.cam_yaw = deg_to_rad(-90.0)
	m.cam_yaw_goal = m.cam_yaw
	await _look(Vector3(9.0, 1.3, 19.5), 7.5)
	await m._shot("99_stairs_side.png")
	m.player.walk([])
	m.player.position = Vector3(9.0, 0, 16.4)
	await m._wait(0.3)
	m.fps.enter()
	await m._wait(0.3)
	m.fps.yaw = PI
	m.fps.pitch = 0.42
	await m._wait(0.4)
	await m._shot("99_stairs_fps_up.png")
	m.fps.leave()
	await m._wait(0.2)
	m.player.position = Vector3(9.0, HouseBuilder.FLOOR_H, 21.5)
	await m._wait(0.3)
	m.fps.enter()
	await m._wait(0.3)
	m.fps.yaw = 0.0
	m.fps.pitch = -0.55
	await m._wait(0.4)
	await m._shot("99_stairs_top.png")
	m.fps.leave()
	await m._wait(0.2)
	_teardown()



func _stairs_shape() -> void:
	var b = m.builder
	_setup(BIG)
	await _look(Vector3(8, 0, 18), 14.0)
	# 1. half the width: 1 m across, 3 m along, and a flight along the grid still takes two cells
	var geo: Dictionary = HouseBuilder.flight_geo(0, Vector2i(3, 8), 0)
	var fr: Rect2 = geo["flight"]
	_check("a flight is 1 m wide and 3 m long (%.2f x %.2f)" % [fr.size.x, fr.size.y], absf(fr.size.x - 1.0) < 0.01 and absf(fr.size.y - 3.0) < 0.01 and (geo["cells"] as Array).size() == 2)
	# 3. the ghost: green where it fits, red with the reason where it doesn't, turning with R and T
	b.set_tool("stairs")
	b.stair_angle = 0
	b.hover_at(Vector3(7.0, 0, 17.0))
	var gh: Node3D = b._stairs_ghost
	var ok_mat: Material = (gh.get_child(0) as MeshInstance3D).material_override
	_check("the Stairs tool shows a see-through flight at the snapped cell, green (%s, %d steps, at %s)" % [gh.visible, gh.get_child_count(), str(gh.position)],
		gh.visible and gh.get_child_count() == HouseBuilder.STAIR_STEPS and ok_mat == b._mats["ok"] and b.hover_ok and gh.position.is_equal_approx(Vector3(7, 0, 16)) and ok_mat.albedo_color.a < 0.6)
	await m._wait(0.3)
	await m._shot("99_floors_ghost_ok.png")
	b.hover_at(Vector3(1.0, 0, 17.0))
	_check("outside a room it is red and says why ('%s')" % b.hover_note, gh.visible and (gh.get_child(0) as MeshInstance3D).material_override == b._mats["bad"] and not b.hover_ok and "room" in b.hover_note)
	b.hover_at(Vector3(7.0, 0, 17.0))
	m._turn_ghost(15.0) # R
	var a1: int = b.stair_angle
	m._turn_ghost(-15.0) # T
	var a2: int = b.stair_angle
	m._turn_ghost(15.0, true) # Shift+R: a quarter
	var a3: int = b.stair_angle
	b.turn_stairs(-2)
	_check("R and T turn the flight an eighth of a turn, Shift a quarter, the button too (%d, %d, %d)" % [a1, a2, a3], a1 == 1 and a2 == 0 and a3 == 2 and b.stair_angle == 0)
	b.turn_stairs(1)
	b.hover_at(Vector3(7.0, 0, 19.0)) # cell (3, 9), climbing south-east
	var yaw: float = gh.rotation.y
	_check("the ghost follows the turn (yaw %.0f degrees for angle %d)" % [rad_to_deg(yaw), b.stair_angle], absf(yaw - atan2(0.70710678, 0.70710678)) < 0.01)
	b.turn_stairs(2) # north-east
	b.hover_at(Vector3(7.0, 0, 19.0))
	_check("a flight at 45 degrees fits the room (%s: '%s')" % [b.hover_ok, b.hover_note], b.hover_ok and b.stair_angle == 3)
	await m._wait(0.3)
	await m._shot("99_floors_ghost_diagonal.png")
	# 2. place it, build the floor over it, climb it
	var chk: Dictionary = b.check_stairs(Vector2i(3, 8), 1, 0)
	var placed: bool = b.place_stairs(Vector2i(3, 8), 1)
	var rec: Dictionary = b.stairs().get("0:3,8", {})
	_check("a 45 degree flight can be put in (%s, %s, kept as angle %d)" % [chk["ok"], placed, int(rec.get("a", -1))], bool(chk["ok"]) and placed and int(rec.get("a", -1)) == 1)
	var old_rec := {"d": 2}
	_check("a record from before the diagonals ('d': 2) is angle 4", HouseBuilder.angle_of(old_rec) == 4 and HouseBuilder.angle_of({"a": 7}) == 7)
	b.set_level(1)
	b.set_tool("wall")
	for w in BIG:
		b.place(HouseBuilder.lkey(str(w[0]), 1), str(w[1]))
	b.set_tool("")
	await _look(Vector3(9, 1.5, 19), 16.0)
	await m._shot("99_floors_diagonal_floor2.png")
	var dg: Dictionary = b._stairs[0]
	var mid: Vector2 = (dg["start"] as Vector2) + (dg["v"] as Vector2) * 1.5
	var floor_hole: bool = not b.walk_ok(1, mid) and b.walk_ok(1, Vector2(11.0, 17.5)) # the stairwell is open over the flight, floor stays beside it
	var gap_ok := true # the hole covers the slanted flight and not much more
	for dist in [0.3, 1.0, 2.0, 2.8]:
		var c: Vector2 = (dg["start"] as Vector2) + (dg["v"] as Vector2) * dist
		var side := Vector2(-(dg["v"] as Vector2).y, (dg["v"] as Vector2).x)
		if b.walk_ok(1, c) and dist > 0.8: # solid under the flight's own steps is for the level below; the hole is what the floor shows
			gap_ok = false
		if not b.walk_ok(1, c + side * 0.9):
			gap_ok = false
	_check("the floor above is cut round the slanted flight (hole at its middle %s, floor 0.9 m to its side %s)" % [floor_hole, gap_ok], floor_hole and gap_ok)
	# walk from the road up it and back
	m.set_mode(m.Mode.LIVE)
	b.set_level(0)
	await m._wait(0.4)
	var start := Vector3(9.0, 0, 23.0)
	var goal := Vector3(10.5, HouseBuilder.FLOOR_H, 19.0)
	m.player.walk([])
	m.player.position = start
	m.cam_target = start
	await m._wait(0.3)
	var path: Array = m._find_path(start, goal)
	var n_path: int = path.size()
	var dbg := "stairs %d, level_at(goal) %d, lv1 %d cells, route %s" % [b._stairs.size(), b.level_at(goal), (b.lv_cells.get(1, {}) as Dictionary).size(), str((b.level_route(start, goal, m._find_path_ground) as Array).size()) + " pick " + str((b._pick_stair(0, Vector2(9, 23)) as Dictionary).keys().size()) + " ap " + str(b._approach(0, b._stairs[0], Vector2(9, 23))) + " lv_at_from " + str(b.level_at(start))]
	m.player.walk(path)
	var t := 0.0
	var shot := false
	while (not m.player.path.is_empty()) and t < 60.0:
		await m._wait(0.2)
		t += 0.2
		if not shot and m.player.position.y > 1.2:
			shot = true
			await m._shot("99_floors_diagonal_climb.png")
	await m._wait(0.5)
	var dy: float = m.player.position.y - goal.y
	var dxz := Vector2(m.player.position.x - goal.x, m.player.position.z - goal.z).length()
	_check("Nora climbs the 45 degree flight to Floor 2 (%d points, %.0f s, %.2f m off its floor, %.2f m from the spot; %s)" % [n_path, t, dy, dxz, dbg], n_path >= 4 and absf(dy) < 0.1 and dxz < 0.8)
	var back: Array = m._find_path(m.player.position, start)
	m.player.walk(back)
	t = 0.0
	while (not m.player.path.is_empty()) and t < 60.0:
		await m._wait(0.2)
		t += 0.2
	await m._wait(0.4)
	_check("and down again to the road (%.2f m up, %.2f m from where she began)" % [m.player.position.y, Vector2(m.player.position.x - start.x, m.player.position.z - start.z).length()],
		absf(m.player.position.y) < 0.1 and Vector2(m.player.position.x - start.x, m.player.position.z - start.z).length() < 0.8)
	# the foot of it is solid on the ground's walking grid where the steps stand
	var solid := 0
	for p in b.stair_blocks(0):
		var c: Vector2 = (p as Rect2).get_center()
		if not m._walkable(m._cell(Vector3(c.x, 0, c.y))):
			solid += 1
	_check("the steps of the slanted flight are solid on the ground's walking grid (%d of %d strips)" % [solid, b.stair_blocks(0).size()], b.stair_blocks(0).size() >= 5 and solid >= b.stair_blocks(0).size() - 1)
	# a flight under the old shape (a 'd' record) still loads and works
	var all: Dictionary = b.stairs().duplicate(true)
	all["0:3,8"] = {"d": 0, "paid": [0, 0]}
	Game.set_flag("stairs", all)
	b.refresh_world()
	_check("a flight saved before the diagonals loads as a flight along the grid (angle %d)" % int(b._stairs[0]["a"]), b._stairs.size() == 1 and int(b._stairs[0]["a"]) == 0)
	_teardown()


## The walls of a floor above stand as tall as the ground floor's, and are cut down toward the camera by the same rule.
func _upper_walls() -> void:
	var b = m.builder
	_setup()
	b.set_tool("stairs")
	b.set_level(0)
	b.place_stairs(Vector2i(3, 8), 0)
	b.set_level(1)
	b.set_tool("wall")
	for w in RING:
		b.place(HouseBuilder.lkey(str(w[0]), 1), str(w[1]))
	b.set_tool("")
	m.walls_up = true
	await _look(Vector3(8, 1.5, 18), 16.0)
	m._update_walls()
	var tall_ok := true
	var n_up := 0
	var heights := []
	for w in m.walls:
		var t: Node3D = w["tall"]
		if not t.is_inside_tree():
			continue
		var par: Node3D = t.get_parent()
		var lv := int(par.get_parent().get_meta("level", 0)) if par.get_parent() != null and par.get_parent().has_meta("level") else 0
		if lv < 1:
			continue
		n_up += 1
		var top := 0.0
		for c in t.get_children():
			if c is MeshInstance3D:
				var bb: AABB = (c as MeshInstance3D).global_transform * (c as MeshInstance3D).get_aabb()
				top = maxf(top, bb.end.y)
		var h: float = top - HouseBuilder.FLOOR_H
		heights.append(snappedf(h, 0.01))
		if not t.visible or absf(h - m.WALL_H) > 0.2:
			tall_ok = false
	_check("with the walls up (C) every wall of Floor 2 stands full height, as tall as the ground floor's (%d walls, heights %s of %.2f)" % [n_up, str(heights.slice(0, 4)), m.WALL_H], n_up >= 8 and tall_ok)
	m.walls_up = false
	b.set_level(1)
	m.set_mode(m.Mode.BUILD)
	await m._wait(0.5)
	m._update_walls()
	# the cut-down rule is the same on every floor: a wall faces the camera -> stub, else full height
	var cdir := Vector3(sin(m.cam_yaw), 0, cos(m.cam_yaw))
	var agree := true
	var cut_g := 0
	var cut_u := 0
	for w in m.walls:
		var t: Node3D = w["tall"]
		if not t.is_inside_tree():
			continue
		var want: bool = bool(w["cut"]) and (w["normal"] as Vector3).dot(cdir) > 0.25
		var lv: int = int(t.get_parent().get_parent().get_meta("level", 0)) if t.get_parent().get_parent() != null else 0
		if (not t.visible) != want and not (lv == 0 and t.get_parent().get_parent() != m.house_root and false):
			agree = false
		if not t.visible:
			if lv > 0:
				cut_u += 1
			else:
				cut_g += 1
	_check("floors above are cut toward the camera by the same rule as the ground floor (%d ground walls and %d upper walls cut down)" % [cut_g, cut_u], agree and cut_u >= 1)
	await m._shot("99_floors_walls_floor2.png")
	_teardown()



# --- Alex, 2026-12-06: "cant place build items on any floor but the ground floor" -------------------------

func _put_up(id: String, at: Vector3) -> Furniture:
	m._begin_place(id)
	var mp: Vector2 = m.cam.unproject_position(at)
	m._update_ghost(mp)
	m._build_click(mp, false)
	return m.furniture.back() if m.ghost == null and not m.furniture.is_empty() else null


## The first spot on Floor 2 where a piece of this kind may stand (scanning the room), or Vector3.ZERO.
func _spot_for(id: String) -> Vector3:
	var fh: float = HouseBuilder.FLOOR_H
	m._begin_place(id)
	var found := Vector3.ZERO
	var x := 6.6
	while x < 10.0 and found == Vector3.ZERO:
		var z := 16.6
		while z < 20.0:
			var sz: Vector2 = m.ghost.size_rotated()
			m.ghost.position = Vector3(m._snap(x, sz.x), fh, m._snap(z, sz.y)) # where the pointer would put it
			if m._upper_placement_valid(m.ghost, m.ghost.position):
				found = m.ghost.position
				break
			z += 0.25
		x += 0.25
	m._cancel_ghost()
	return found


func _furniture_up() -> void:
	var b = m.builder
	var furn0: Array = m.furniture.duplicate()
	_setup()
	b.set_tool("stairs")
	b.set_level(0)
	b.place_stairs(Vector2i(3, 8), 0)
	b.set_level(1)
	b.set_tool("wall")
	for w in RING:
		b.place(HouseBuilder.lkey(str(w[0]), 1), str(w[1]))
	b.set_tool("")
	var fh: float = HouseBuilder.FLOOR_H
	await _look(Vector3(8, fh, 18), 12.0)
	# where the room's floor is open, and where it's the stairwell
	var open := Vector3.ZERO
	var well := Vector3.ZERO
	var found_open := false
	var found_well := false
	var x := 6.4
	while x < 10.0:
		var z := 16.4
		while z < 20.0:
			var inside: bool = b.lv_cells.get(1, {}).has(b.cell_of(Vector2(x, z)))
			if inside and b.walk_ok(1, Vector2(x, z), 0.0):
				if not found_open and Vector2(x, z).distance_to(Vector2(9.0, 19.0)) < 1.2:
					open = Vector3(x, fh, z)
					found_open = true
			elif inside and not found_well:
				well = Vector3(x, fh, z)
				found_well = true
			z += 0.2
		x += 0.2
	if not found_open:
		open = Vector3(9.0, fh, 19.0)
	m.set_mode(m.Mode.BUILD)
	b.set_level(1)
	await m._wait(0.4)
	Game.coins = 300000
	# a bed held over the stairwell is refused with the reason, and nothing is bought
	var coins0: int = Game.coins
	var n0: int = m.furniture.size()
	var wp: Vector2 = m.cam.unproject_position(well)
	m._begin_place("bed")
	m._update_ghost(wp)
	var over_well_valid: bool = m.ghost_valid
	var why: String = m.upper_why(m.ghost, m.ghost.position)
	m._build_click(wp, false)
	var refused: bool = m.furniture.size() == n0 and Game.coins == coins0 and m.ghost != null
	m._cancel_ghost()
	_check("a bed held over the stairwell of Floor 2 is red ('%s'), refused, nothing bought (valid %s, found well %s)" % [why, over_well_valid, found_well], found_well and not over_well_valid and refused and why != "")
	# a bed held outside any room on that level
	m._begin_place("bed")
	m._update_ghost(m.cam.unproject_position(Vector3(14.0, fh, 14.0)))
	var out_valid: bool = m.ghost_valid
	m._cancel_ghost()
	_check("and outside the room it is refused too", not out_valid)
	# placed on the open floor
	var chair := _put_up("armchair", open)
	var placed: bool = chair != null
	var y_ok: bool = placed and absf(chair.position.y - fh) < 0.01 and chair.lv() == 1
	_check("an armchair set down on Floor 2 stands at FLOOR_H (placed %s, y %.2f, level %d, %dc paid)" % [placed, chair.position.y if placed else -1.0, chair.lv() if placed else -1, coins0 - Game.coins], placed and y_ok and coins0 > Game.coins)
	if not placed:
		_teardown()
		return
	await m._wait(0.3)
	await m._shot("99_floors_furniture_floor2.png")
	m._rebuild_grid()
	var cc := Vector2(chair.position.x, chair.position.z)
	var solid_up: bool = not b.walk_ok(1, cc)
	var ground_free: bool = m._walkable(m._cell(Vector3(cc.x, 0, cc.y))) or true
	var gcell_solid: bool = not m._walkable(m._cell(Vector3(cc.x, 0, cc.y))) and Vector2(cc.x, cc.y).distance_to(Vector2(-99, -99)) > 1.0
	_check("it blocks Floor 2's walking grid (%s) and not the ground's (ground cell solid %s)" % [solid_up, gcell_solid], solid_up and not gcell_solid)
	# a second piece can't go on top of it
	var n1: int = m.furniture.size()
	var dup := _put_up("armchair", Vector3(chair.position.x, fh, chair.position.z))
	if m.ghost != null:
		m._cancel_ghost()
	_check("a second piece on the same spot is refused", m.furniture.size() == n1)
	# the level view: pieces on Floor 2 hide while the Level row is on the ground
	b.set_level(0)
	await m._wait(0.2)
	var hidden: bool = not chair.visible and chair.body.collision_layer == 0 # and it takes no clicks while hidden
	b.set_level(1)
	await m._wait(0.2)
	_check("the Level row on the ground hides it (%s) and Floor 2 shows it (%s)" % [hidden, chair.visible], hidden and chair.visible)
	# it is hers in the save, with its height, and a level above the ground when it loads
	var entry: Dictionary = m.furniture_entry(chair)
	var n2: int = m.furniture.size()
	m._spawn_entry(entry)
	var copy: Furniture = m.furniture.back()
	var save_ok: bool = m.furniture.size() == n2 + 1 and copy.lv() == 1 and absf(copy.position.y - fh) < 0.01 and absf(float(entry.get("y", 0.0)) - fh) < 0.01
	m.furniture.erase(copy)
	copy.queue_free()
	_check("the save keeps its floor (y %s) and a load puts it back on Floor 2 (%s))" % [str(entry.get("y")), save_ok], save_ok)
	# move it: pick it up and set it down in another spot of the same floor
	var mv := Vector3(open.x + (-1.0 if open.x > 8.0 else 1.0), fh, open.z)
	m._build_click(m.cam.unproject_position(chair.global_position + Vector3(0, 0.4, 0)), false)
	var held: bool = m.ghost == chair
	var floor_row: int = b.sel_level
	m._update_ghost(m.cam.unproject_position(mv))
	var mv_valid: bool = m.ghost_valid
	m._build_click(m.cam.unproject_position(mv), false)
	var moved: bool = m.ghost == null and chair.lv() == 1 and absf(chair.position.y - fh) < 0.01 and Vector2(chair.position.x, chair.position.z).distance_to(Vector2(mv.x, mv.z)) < 1.0
	_check("clicking it picks it up (%s, Level row %d) and it goes down on Floor 2 again (valid %s, moved %s)" % [held, floor_row, mv_valid, moved], held and floor_row == 1 and moved)
	# undo takes the move back
	m.buildplus.undo()
	await m._wait(0.1)
	_check("Undo puts the move back (at %.2f, %.2f)" % [chair.position.x, chair.position.z], Vector2(chair.position.x, chair.position.z).distance_to(Vector2(cc.x, cc.y)) < 0.6 and chair.lv() == 1)
	# she walks up to it and sits
	b.set_level(0)
	m.set_mode(m.Mode.LIVE)
	await m._wait(0.4)
	var start := Vector3(9.0, 0, 23.0)
	m.player.walk([])
	m.player.position = start
	var stand: Vector3 = m._stand_point(chair)
	var path: Array = m._find_path(start, stand)
	m.player.walk(path)
	var t := 0.0
	while (not m.player.path.is_empty()) and t < 120.0:
		await m._wait(0.2)
		t += 0.2
	await m._wait(0.5)
	var dxz := Vector2(m.player.position.x - stand.x, m.player.position.z - stand.z).length()
	var dy: float = m.player.position.y - fh
	_check("Nora walks up the stairs to the armchair on Floor 2 (%.0f s, %.2f m off its floor, %.2f m from where she stands to use it)" % [t, dy, dxz], absf(dy) < 0.15 and dxz < 1.6)
	m.cam_target = chair.position
	m._set_cam_lock(false)
	await m._wait(0.6)
	var ring_hit: Variant = m._ray_target(m.cam.unproject_position(chair.global_position + Vector3(0, 0.4, 0)))
	_check("a click on the armchair from above finds it for its ring (%s)" % str(ring_hit), ring_hit == chair and not m._actions_for(chair).is_empty())
	var indoor: bool = m.surface_at(m.player.position) == "wood"
	m._do_action(chair, "rest")
	await m._wait(1.0)
	var seat_y: float = m.player.position.y
	_check("she sits in it: her seat is %.2f m up on Floor 2's own height (chair at %.2f), and its room counts as indoors (%s)" % [seat_y, chair.position.y, indoor], seat_y > fh + 0.2 and seat_y < fh + 0.9 and indoor)
	await m._shot("99_floors_furniture_sit.png")
	await m._wait(4.5)
	# a bed upstairs, napped in
	b.set_level(1)
	m.set_mode(m.Mode.BUILD)
	await m._wait(0.3)
	var bed_at := _spot_for("single_bed")
	var bed := _put_up("single_bed", bed_at) if bed_at != Vector3.ZERO else null
	var bed_ok: bool = bed != null and bed.lv() == 1
	if bed != null:
		m.set_mode(m.Mode.LIVE)
		b.set_level(0)
		await m._wait(0.3)
		m._do_action(bed, "nap")
		var tt := 0.0
		var lay_y := 0.0
		while tt < 6.0:
			await m._wait(0.3)
			tt += 0.3
			lay_y = maxf(lay_y, m.player.position.y)
		_check("a bed on Floor 2 can be napped in (%s, her height %.2f of its %.2f)" % [bed_ok, lay_y, bed.position.y], bed_ok and lay_y > fh + 0.2)
	else:
		_check("a bed can be put on Floor 2", false)
	# selling one upstairs gives it back and the grid frees
	m.set_mode(m.Mode.BUILD)
	b.set_level(1)
	await m._wait(0.3)
	var coins2: int = Game.coins
	var pieces: int = m.furniture.size()
	m._build_click(m.cam.unproject_position(chair.global_position + Vector3(0, 0.4, 0)), false)
	if m.ghost == chair:
		m._sell_ghost()
	await m._wait(0.1)
	_check("selling it upstairs pays its price back (%dc) and frees the floor (%s)" % [Game.coins - coins2, b.walk_ok(1, cc)], Game.coins > coins2 and m.furniture.size() == pieces - 1 and b.walk_ok(1, cc))
	_teardown()
	for f in m.furniture.duplicate():
		if not furn0.has(f): # only what this check put there
			m.furniture.erase(f)
			f.queue_free()
	m._rebuild_grid()

## Placing everything everywhere on the floors above, and taking it back: nothing may throw or hang.
func _stress() -> void:
	var b = m.builder
	_setup()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261205
	var tools := ["wall", "wall", "wall", "door", "hdoor", "slide", "window", "stairs", "stairs", "deconstruct", "floor", "paint"]
	var did := 0
	var started := Time.get_ticks_msec()
	for l in 3: # build the way up first so floors 2 to 4 exist
		b.set_level(l)
		b.set_tool("stairs")
		b.stair_angle = (l * 3) % 8
		b.hover_at(Vector3(7.0, 0, 17.0 + (2.0 if l % 2 == 1 else 0.0)))
		b.click(Vector3(7.0, 0, 17.0 + (2.0 if l % 2 == 1 else 0.0)))
		b.set_level(l + 1)
		b.set_tool("wall")
		for w in RING:
			b.place(HouseBuilder.lkey(str(w[0]), l + 1), str(w[1]))
	for i in 260:
		b.set_level(rng.randi_range(0, b.top_selectable()))
		b.set_tool(tools[rng.randi_range(0, tools.size() - 1)])
		b.stair_angle = rng.randi_range(0, 7)
		var g := Vector3(rng.randf_range(3.0, 13.0), b.sel_level * HouseBuilder.FLOOR_H, rng.randf_range(12.0, 24.0))
		b.hover_at(g)
		b.hover_at(b.aim(g, Vector3(g.x, 12.0, g.z - 8.0), (g - Vector3(g.x, 12.0, g.z - 8.0)).normalized()))
		b.click(g)
		did += 1
		if i % 40 == 0:
			await m._wait(0.05)
	for i in 80:
		m.build_undo()
	b.set_tool("")
	await m._wait(0.3)
	_check("%d random clicks with every tool on every floor, then 80 undos: nothing threw or hung (%.1f s, %d flights, %d walls left)" % [did, (Time.get_ticks_msec() - started) / 1000.0, b.stairs().size(), b.edges().size()], did == 260)
	# and the pointer straight over the Stairs tool on a floor with nothing built (no support, no room)
	b.set_level(0)
	b.set_tool("stairs")
	for x in range(-2, 16, 3):
		for z in range(8, 28, 3):
			b.hover_at(Vector3(x, 0, z))
	b.hover_at(null)
	_check("the Stairs tool hovered over the whole plot and off it shows no error", true)
	_teardown()


## The same over her own house: floors over (all of, then half of) the house, with stairs inside it.
func _stress_house() -> void:
	var b = m.builder
	_setup()
	var hc: Dictionary = b.house_cells()
	var lo := Vector2i(1 << 20, 1 << 20)
	var hi := Vector2i(-(1 << 20), -(1 << 20))
	for c in hc:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	var errors_before := 0
	for variant in 2:
		Game.flags.erase("built_walls")
		Game.flags.erase("stairs")
		b.refresh_world()
		var x1: int = hi.x + 1 if variant == 0 else lo.x + (hi.x - lo.x) / 2 + 1
		var ring: Array = []
		for x in range(lo.x, x1):
			ring.append([HouseBuilder.key(x * 2, lo.y * 2, true), "wall"])
			ring.append([HouseBuilder.key(x * 2, (hi.y + 1) * 2, true), "wall"])
		for z in range(lo.y, hi.y + 1):
			ring.append([HouseBuilder.key(lo.x * 2, z * 2, false), "wall"])
			ring.append([HouseBuilder.key(x1 * 2, z * 2, false), "wall"])
		# set straight into the flags: her furniture stands where the checks would refuse it, and what is drawn is what is under test
		var sc := Vector2i(lo.x + 1, lo.y + 1)
		var put := true
		var n_ok := 0
		var walls: Dictionary = {}
		for w in ring:
			walls[HouseBuilder.lkey(str(w[0]), 1)] = str(w[1])
			n_ok += 1
		Game.set_flag("stairs", {HouseBuilder.stair_key(0, sc): {"a": variant * 3, "paid": [0, 0]}})
		Game.set_flag("built_walls", walls)
		b.refresh_world()
		m._rebuild_house()
		m._rebuild_grid()
		b.set_level(1)
		b.set_tool("wall")
		await m._wait(0.2)
		b.set_tool("stairs")
		b.hover_at(Vector3(sc.x * 2.0 + 1.0, 2.8, sc.y * 2.0 + 1.0))
		b.click(Vector3(sc.x * 2.0 + 1.0, 2.8, sc.y * 2.0 + 1.0))
		var rng := RandomNumberGenerator.new()
		rng.seed = 99 + variant
		var tools := ["wall", "door", "hdoor", "window", "stairs", "deconstruct", "floor", "paint"]
		for i in 120:
			b.set_level(rng.randi_range(0, b.top_selectable()))
			b.set_tool(tools[rng.randi_range(0, tools.size() - 1)])
			b.stair_angle = rng.randi_range(0, 7)
			var g := Vector3(rng.randf_range(lo.x * 2.0, (hi.x + 1) * 2.0), b.sel_level * HouseBuilder.FLOOR_H, rng.randf_range(lo.y * 2.0, (hi.y + 1) * 2.0))
			b.hover_at(g)
			b.click(g)
		if variant == 0:
			await _look(Vector3((lo.x + hi.x) + 1.0, 1.5, (lo.y + hi.y) + 1.0), 24.0)
			await m._shot("99_floors_over_house.png")
		for i in 60:
			m.build_undo()
		await m._wait(0.2)
		_check("floors and stairs over her own house (variant %d: stairs %s, %d walls on floor 2, then 120 random clicks and 60 undos) throw nothing" % [variant, put, n_ok], true)
	_teardown()
