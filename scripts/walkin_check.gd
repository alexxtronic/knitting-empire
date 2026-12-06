extends RefCounted
## Marcus's house, the one you can walk into (--only=walkin, and part of the full run; split_house.gd,
## data/split_house.json): Nora walks in at the front door to the living room on the ground, up the
## half flight to the kids' room and each bedroom on the bedroom floor, down the flight beside it into
## the basement's green den (the basement takes over the house's cells on the walking grid, the
## floors above are hidden and the ground over the house isn't drawn), its bathroom and through to
## the rec room, then back up. Saves
## 67_walkin_living.png, 67_walkin_upstairs.png, 67_walkin_basement.png and 67_walkin_fps.png. The
## stairs set the floors' heights (_stair_checks): 67_walkin_stairs_up.png, 67_walkin_stairs_outside.png.

var main: Node
var wi = null


func run(m: Node) -> void:
	main = m
	wi = main.suburb.walk_in if main.suburb != null else null
	main._check("one Bretton Oaks house can be walked into", wi != null and wi.house != null)
	if wi == null:
		return
	var rooms := 0
	for k in ["main", "upper", "basement"]:
		for n in (wi.roots[k] as Node3D).get_children():
			if n is MeshInstance3D and str(n.name).begins_with("Floor_"):
				rooms += 1
	var pieces := 0
	for k in wi.roots:
		for n in (wi.roots[k] as Node3D).get_children():
			if n.has_meta("item_id") and n.get_child_count() > 0:
				pieces += 1
	var want: int = (wi.cfg["furniture"] as Array).size()
	main._check("its three floors are laid with their rooms' floors (%d) and furnished (%d of %d)" % [rooms, pieces, want], rooms >= (wi.cfg["rooms"] as Array).size() and pieces >= want) # a saved layout may add pieces of Alex's own
	var nora0: Vector3 = main.player.position
	var dog0: Vector3 = main.dog.position if main.dog else Vector3.ZERO
	var hour0: float = Game.hour
	Game.hour = 12.0
	main._set_cam_lock(false)
	# in at the front door to the living room
	main.player.position = wi.house.global_transform * Vector3(-2.5, 0, 4.8)
	if main.dog:
		main.dog.position = main.player.position + Vector3(1, 0, 0)
	await main._wait(0.3)
	var ok: bool = await _walk(Vector3(-2.0, 0, -1.0))
	main._check("in at the front door to the living room (inside %s, at %.2f m, the roof lifted %s)" % [wi.inside, main.player.position.y, not (wi.parts["roof"] as Node3D).visible],
		ok and wi.inside and absf(main.player.position.y) < 0.05 and not (wi.parts["roof"] as Node3D).visible)
	await _picture(Vector3(-2.4, 0, -0.6), 15.0, 58.0, "67_walkin_living.png")
	# up the half flight: every bedroom off the hall, as in Alex's plan
	ok = await _walk(Vector3(4.8, 0, -1.0))
	main._check("up the half flight to the kids' room (at %.2f m)" % main.player.position.y, ok and absf(main.player.position.y - wi.upper_y) < 0.05)
	await _picture(Vector3(3.4, 0.85, -0.6), 14.0, 62.0, "67_walkin_upstairs.png")
	var rooms_ok := true
	for r in [["baby", Vector3(1.9, 0, -2.7)], ["master", Vector3(4.6, 0, 0.8)], ["ensuite", Vector3(3.05, 0, 2.7)], ["kids", Vector3(4.8, 0, -1.0)]]:
		var got: bool = await _walk(r[1])
		if not got:
			for zi in range(0, 9):
				var line := ""
				for xi in range(0, 14):
					var q := Vector3(2.5 + xi * 0.2, 0, 1.5 + zi * 0.2)
					line += "." if main._walkable(main._cell(wi.house.global_transform * q)) else "#"
				print("WALKIN grid z %.2f %s" % [1.5 + zi * 0.2, line])
		if not got:
			print("WALKIN couldn't reach the ", r[0])
		if got and r[0] == "ensuite":
			# the ensuite runs on over the basement stairs, its tub on the floor laid over the flight
			await _picture(Vector3(2.0, 0.85, 3.0), 6.5, 82.0, "67_walkin_ensuite.png")
		rooms_ok = rooms_ok and got
	main._check("the baby's room and the master are each through their own door off the hall, and the ensuite (with its bathtub) through the master's", rooms_ok)
	# first person upstairs: the roof off, the bedroom floor's ceiling on
	main.fps.enter()
	await main._wait(0.8)
	main._check("in first person upstairs the roof stays on and the bedroom ceilings are on", main.fps.active and (wi.parts["roof"] as Node3D).visible and (wi.ceilings[0] as Node3D).visible)
	await main._shot("67_walkin_fps.png")
	main.fps.pitch = deg_to_rad(35.0)
	await main._wait(0.4)
	await main._shot("67_walkin_fps_up.png")
	main.fps.leave()
	await main._wait(0.5)
	# down the flight beside it: halfway down, the basement takes over; at the foot, the green den
	ok = await _walk(Vector3(1.5, 0, 2.7))
	main._check("down the stairs to the basement (level %d, at %.2f m)" % [wi.level, main.player.position.y], ok and wi.level == wi.BASEMENT and main.player.position.y < -1.2)
	ok = await _walk(Vector3(3.5, 0, 1.2))
	main._check("off the stairs straight into the green shag den (at %.2f m)" % main.player.position.y, ok and absf(main.player.position.y - wi.basement_y) < 0.05)
	var areas := {}
	for room in wi.cfg["rooms"]:
		var a := 0.0
		for r in room["rects"]:
			a += float(r[2]) * float(r[3])
		areas[str(room["id"])] = a
	# the same size in Alex's plan (the 2 m the rec room ran on with the house's back went again on 2026-11-25)
	main._check("the basement's black-tile rec room is the den's size (%.1f and %.1f m2)" % [areas.get("den", 0.0), areas.get("rec_room", 0.0)],
		areas.has("den") and absf(float(areas["den"]) - float(areas.get("rec_room", 0.0))) < 0.5)
	# the bathroom, to the right at the foot of the stairs: its door swings open as she comes up to it
	ok = await _walk(Vector3(2.9, 0, 2.8))
	await main._wait(0.8)
	var bdoor: Dictionary = {}
	for d in wi.doors:
		if (d["c"] as Vector2).distance_to(Vector2(2.9, 3.4)) < 0.2:
			bdoor = d
	main._check("up to the basement bathroom beside the stairs, whose door swings open for her (%.2f open)" % (float(bdoor.get("open", 0.0))),
		ok and not bdoor.is_empty() and float(bdoor["open"]) > 0.6)
	ok = await _walk(Vector3(3.4, 0, -2.5))
	main._check("through the den's door to the rec room (at %.2f m), the floors above hidden and the ground over the house cut away" % main.player.position.y,
		ok and absf(main.player.position.y - wi.basement_y) < 0.05 and (wi.roots["basement"] as Node3D).visible and not (wi.roots["main"] as Node3D).visible and wi._hole_on)
	await _picture(Vector3(3.4, -2.4, 0.0), 13.0, 64.0, "67_walkin_basement.png")
	# and back up: to the top of the flight, then the living room
	ok = await _walk(Vector3(0.75, 0, 2.7))
	var well_only: bool = wi.hole_rects.size() == 1 and (wi.hole_rects[0] as Rect2).get_area() < 4.0
	main._check("back up the stairs, the main floor shown again and the ground whole but for the flight down (%s)" % str(wi.hole_rects), ok and wi.level == wi.UPPER and (wi.roots["main"] as Node3D).visible and well_only)
	# the model's own floor is open over the flight (she used to sink through a flat brown floor), every tread has its nosing, and no roof or low ceiling of the model's hangs in the bedrooms
	var noses := 0
	for n in (wi.roots["all"] as Node3D).get_children() + (wi.roots["main"] as Node3D).get_children():
		if str(n.name).begins_with("Nose_"):
			noses += 1
	var low := 0
	var rf: MeshInstance3D = wi.parts["roof"]
	var rxf: Transform3D = wi.house.global_transform.affine_inverse() * rf.global_transform
	for si in rf.mesh.get_surface_count():
		var arr: Array = rf.mesh.surface_get_arrays(si)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for t in range(0, ix.size(), 3):
			var cen: Vector3 = rxf * ((vs[ix[t]] + vs[ix[t + 1]] + vs[ix[t + 2]]) / 3.0)
			if cen.x > 0.8 and cen.x < 6.0 and cen.z > -3.7 and cen.z < 3.9 and cen.y > 2.41 and cen.y < 3.4:
				low += 1
	var up_steps: int = int(wi._ramp("up").get("steps", 5))
	var down_steps: int = int(wi._ramp("down").get("steps", 10))
	main._check("the stairs: a nosing on every tread (%d of %d), and nothing of the model's roof or ceiling hanging in the bedrooms (%d faces)" % [noses, up_steps + down_steps, low],
		noses >= up_steps + down_steps and low == 0)
	ok = await _walk(Vector3(-2.0, 0, -1.0))
	main._check("and on into the living room", ok and absf(main.player.position.y) < 0.05)
	# out through the sliding door at the back of the dining room, and in again
	ok = await _walk(Vector3(-2.8, 0, -5.4))
	var sdoor: Dictionary = {}
	for d in wi.doors:
		if str(d["kind"]) == "slide" and (d["c"] as Vector2).distance_to(Vector2(-2.8, -4.16)) < 0.2:
			sdoor = d
	main._check("out to the back garden through the dining room's sliding door, which slides open for her (%.2f open)" % float(sdoor.get("open", 0.0)),
		ok and not wi.inside and not sdoor.is_empty() and float(sdoor["open"]) > 0.6)
	await _picture(Vector3(-2.8, 0, -4.2), 9.0, 30.0, "67_walkin_back_door.png", 190.0)
	ok = await _walk(Vector3(-2.0, 0, -1.0))
	main._check("and back in to the living room", ok and wi.inside)
	# out of the door again
	ok = await _walk(Vector3(-2.5, 0, 5.2))
	main._check("out of the front door, the roof back on", ok and not wi.inside and (wi.parts["roof"] as Node3D).visible)
	# in at any hour (Alex, 2026-11-17: "she should be able to go into house at any time"): from the
	# middle of the cul-de-sac late at night, all the way to the living room
	Game.hour = 22.5
	main.suburb.update_lights(true)
	main.player.position = main.suburb.centre
	await main._wait(0.3)
	ok = await _walk(Vector3(-2.0, 0, -1.0), 60.0)
	main._check("in from the turning circle at half past ten at night, to the living room (inside %s)" % wi.inside, ok and wi.inside)
	ok = await _walk(Vector3(-2.5, 0, 5.2))
	Game.hour = 12.0
	main.suburb.update_lights(true)
	await _fps_stairs_checks(false)
	await _fps_stairs_checks(true)
	await _door_checks()
	await _editor_checks()
	await _stair_checks()
	main.player.position = nora0
	if main.dog:
		main.dog.position = dog0
	Game.hour = hour0
	main.cam_glide = {}
	main._set_cam_lock(true)


## First person up the half flight, down the long flight to the basement and back (2026-12-06: she
## froze on the steps). With `own_floors` she also owns a house with upper floors (builder.max_level),
## whose steer_ok once refused every step off the ground floor, Marcus's stairs included.
## Walks with W held (fps.key_down) toward each waypoint of the house's space; false if she ever stays
## put for a second or fails to arrive.
func _fps_to(to: Vector3, label: String) -> bool:
	var w: Vector3 = wi.house.global_transform * Vector3(to.x, 0, to.z)
	var still := 0
	var last: Vector3 = main.player.position
	var t := 0.0
	while t < 14.0:
		var d: Vector3 = w - main.player.position
		d.y = 0
		if d.length() < 0.25:
			break
		main.fps.yaw = atan2(-d.x, -d.z)
		main.fps.key_down[KEY_W] = true
		await main._wait(0.1)
		t += 0.1
		still = still + 1 if main.player.position.distance_to(last) < 0.015 else 0
		last = main.player.position
		if still >= 10:
			print("WALKIN fps %s: stuck for a second at %s (y %.2f)" % [label, wi.local(main.player.position), main.player.position.y])
			break
	main.fps.key_down.clear()
	await main._wait(0.2)
	var dd: Vector3 = w - main.player.position
	dd.y = 0
	return dd.length() < 0.35


func _fps_stairs_checks(own_floors: bool) -> void:
	var tag := " (owning an upper floor)" if own_floors else ""
	var lv0: int = main.builder.max_level
	if own_floors:
		main.builder.max_level = 1
	var up_foot := Vector3(0.1, 0, 1.3)
	main.player.position = wi.house.global_transform * up_foot
	await main._wait(0.3)
	main.fps.enter()
	await main._wait(0.5)
	var ok: bool = await _fps_to(Vector3(2.4, 0, 1.3), "up")
	main._check("first person: W up the half flight to the bedroom floor%s (at %.2f m)" % [tag, main.player.position.y], ok and absf(main.player.position.y - wi.upper_y) < 0.06)
	await main._shot("67_walkin_fps_stairs_up%s.png" % ("_own" if own_floors else ""))
	ok = await _fps_to(Vector3(0.1, 0, 1.3), "up back")
	main._check("first person: and back down the half flight%s (at %.2f m)" % [tag, main.player.position.y], ok and absf(main.player.position.y) < 0.06)
	main.player.position = wi.house.global_transform * Vector3(0.1, 0, 2.7)
	await main._wait(0.3)
	ok = await _fps_to(Vector3(2.5, 0, 2.7), "down")
	main._check("first person: W down the long flight into the basement%s (level %d, at %.2f m)" % [tag, wi.level, main.player.position.y], ok and wi.level == wi.BASEMENT and absf(main.player.position.y - wi.basement_y) < 0.06)
	await main._shot("67_walkin_fps_stairs_down%s.png" % ("_own" if own_floors else ""))
	ok = await _fps_to(Vector3(0.1, 0, 2.7), "down back")
	main._check("first person: and back up the long flight%s (at %.2f m)" % [tag, main.player.position.y], ok and absf(main.player.position.y) < 0.06)
	if own_floors:
		main._check("(the builder still had its upper floor all through that walk: max_level %d)" % main.builder.max_level, main.builder.max_level == 1)
	main.fps.leave()
	main.builder.max_level = lv0
	await main._wait(0.4)


## Walks her to `to` (the house's space) and waits; true if she got there.
func _walk(to: Vector3, limit := 40.0) -> bool:
	var w: Vector3 = wi.house.global_transform * Vector3(to.x, 0, to.z)
	var path: Array = main._find_path(main.player.position, w)
	if path.is_empty():
		print("WALKIN no path to ", to)
		return false
	main.player.walk(path)
	var t := 0.0
	while t < limit and not main.player.path.is_empty():
		await main._wait(0.25)
		t += 0.25
	var at: Vector3 = main.player.position
	var d := Vector2(at.x - w.x, at.z - w.z).length()
	if d > 0.8:
		print("WALKIN stopped %.2f m short of %s at %s" % [d, to, wi.local(at)])
	return d <= 0.8


## Doors read as doors (Alex, 2026-12-06: they blended into the wall, the knob stuck out of flat wall):
## every hinged door's opening is at least door_min_w wide, its slab is not the wall's colour, and a
## casing stands round it. Pictures: 67_walkin_doors.png (first person in the upstairs hall, facing
## the doors) and 67_walkin_doors_side.png.
## Whether any blocking wall of the main floor covers the point (x, -0.5) of the house's space.
func _wall_blocks(x: float) -> bool:
	for ww in wi.walls:
		if str(ww["level"]) == "main" and bool(ww.get("block", true)) and (wi._wall_strip(ww["a"], ww["b"]) as Rect2).has_point(Vector2(x, -0.5)):
			return true
	return false


func _door_checks() -> void:
	var narrow := 0
	var same := 0
	var count := 0
	for w in wi.cfg["walls"]:
		for d in w.get("doors", []):
			if str(d[2]) == "door" and wi.door_w(d) < wi.door_min_w - 0.001:
				narrow += 1
	for d in wi.doors:
		if str(d["kind"]) != "door":
			continue
		count += 1
		var slab_col := Color(0, 0, 0, 0)
		for mi in (d["node"] as Node3D).find_children("*", "MeshInstance3D", true, false):
			var m: Material = (mi as MeshInstance3D).get_surface_override_material(0)
			if m is StandardMaterial3D:
				slab_col = (m as StandardMaterial3D).albedo_color
				break
		var wall_col: Color = wi._wall_colour((d["c"] as Vector2), str(d["lv"]))
		var dist := absf(slab_col.r - wall_col.r) + absf(slab_col.g - wall_col.g) + absf(slab_col.b - wall_col.b)
		if slab_col.a == 0.0 or dist < 0.25:
			same += 1
			print("WALKIN door at %s: slab %s against wall %s" % [d["c"], slab_col, wall_col])
	main._check("every interior door's opening is at least %.2f m wide (%d too narrow)" % [wi.door_min_w, narrow], count > 0 and narrow == 0)
	main._check("every door slab (%d) is a different colour from the wall it stands in (%d the same)" % [count, same], count > 0 and same == 0)
	var cas := 0
	for n in (wi.roots["upper"] as Node3D).get_children():
		if n is MeshInstance3D and (n.material_override is StandardMaterial3D) and (n.material_override as StandardMaterial3D).albedo_color == Color("#f6f3ec"):
			cas += 1
	main._check("a casing (%d boards) stands round the upstairs doors" % cas, cas >= 3 * 5)
	main.player.position = wi.house.global_transform * Vector3(1.9, 0, 0.78)
	await main._wait(0.4)
	main.fps.enter()
	var dir: Vector3 = wi.house.global_transform.basis * Vector3(1, 0, 0)
	main.fps.yaw = atan2(-dir.x, -dir.z)
	main.fps.pitch = 0.0
	await main._wait(0.6)
	await main._shot("67_walkin_doors.png")
	main.fps.leave()
	await main._wait(0.3)
	await _picture(Vector3(3.4, 0.85, 0.78), 5.0, 28.0, "67_walkin_doors_side.png")


func _picture(local_at: Vector3, dist: float, pitch: float, fname: String, yaw := 10.0) -> void:
	var p: Vector3 = wi.house.global_transform * local_at
	main.cam_target = p
	main.cam_dist = dist
	main.cam_pitch = pitch
	main.cam_glide = {"pos": p, "dist": dist, "pitch": pitch}
	main.cam_yaw = wi.house.global_rotation.y + deg_to_rad(yaw)
	main.cam_yaw_goal = main.cam_yaw
	await main._wait(2.0)
	await main._shot(fname)
	main.cam_glide = {}


## The world editor's house tools (house_edit.gd) on the main floor: a wall drawn across the kitchen
## and living room, a door, a window and sliding doors put in it, an oak floor laid in the dining room,
## the wall picked and deleted; then everything undone. The layout goes to a test file of its own.
func _editor_checks() -> void:
	var god = main.god
	if not god.is_admin():
		return
	var path0: String = god.layout_path
	god.layout_path = "user://autotest_walkin_layout.json"
	var walls0: int = (wi.cfg["walls"] as Array).size()
	var rooms0: int = (wi.cfg["rooms"] as Array).size()
	var undo0: int = god.undo_stack.size()
	god.set_active(true)
	await main._wait(0.3)
	await main._god_look(wi.house.global_transform * Vector3(-3.5, 0, -1.0), 14.0)
	await main._wait(0.8)
	var ht = god.house_tools
	god.set_tool("h_wall")
	await _drag_at("h_wall", Vector3(-6.3, 0, -0.5), Vector3(-1.5, 0, -0.5))
	var drew: bool = (wi.cfg["walls"] as Array).size() == walls0 + 1
	var mid: Vector2i = main._cell(wi.house.global_transform * Vector3(-3.6, 0, -0.5))
	main._check("house editor: a wall drawn across the main floor (%s) blocks the way there (%s)" % [drew, not main._walkable(mid)], drew and not main._walkable(mid))
	for t in [["h_door", -5.8], ["h_window", -4.6], ["h_slide", -2.6]]:
		god.set_tool(str(t[0]))
		ht.press(str(t[0]), _screen(Vector3(float(t[1]), 0, -0.5)))
		ht.release()
	var ops: Array = wi.cfg["walls"][walls0]["doors"] if drew else []
	var kinds := ops.map(func(o): return str(o[2]))
	await main._wait(0.4) # the grid is made again a moment after the last click
	var door_at: float = float(ops[0][0]) if ops.size() > 0 else -5.8
	var win_at: float = float(ops[1][0]) if ops.size() > 1 else -4.6
	# by the walls themselves (the kitchen's furniture stands in the doorway cell, so the grid can't say)
	var door_open: bool = not _wall_blocks(door_at)
	var win_shut: bool = _wall_blocks(win_at)
	main._check("house editor: a door, a window and sliding doors in it (%s; %d doors built), the door's way open (%s) and the window's shut (%s)" % [kinds, wi.doors.size(), door_open, win_shut],
		kinds == ["door", "window", "slide"] and door_open and win_shut and wi.doors.size() >= 5)
	god.set_tool("h_floor")
	ht.floor_kind = "wood_oak"
	await _drag_at("h_floor", Vector3(-6.0, 0, -3.8), Vector3(-4.0, 0, -2.0))
	var patch: Dictionary = wi.cfg["rooms"][-1]
	main._check("house editor: an oak floor laid over the dining room's tiles (%s)" % str(patch.get("floor", "")),
		(wi.cfg["rooms"] as Array).size() == rooms0 + 1 and bool(patch.get("patch", false)) and str(patch["floor"]) == "wood_oak")
	await main._wait(0.4)
	await main._shot("67_walkin_editor.png")
	var saved: Dictionary = god.layout()
	var in_file: bool = saved.has("split_house") and (saved["split_house"]["walls"] as Array).size() == walls0 + 1
	god.set_tool("h_wall")
	# picked by a click on its top, as it's seen from above (Alex, 2026-11-17: clicks there used to
	# land on the floor behind it and start a new wall instead)
	var top := _wall_top(walls0)
	ht.press("h_wall", main.cam.unproject_position(top))
	ht.release()
	var picked: bool = wi.selected_wall == walls0 and (wi.cfg["walls"] as Array).size() == walls0 + 1
	var deleted: bool = ht.delete_selected() and (wi.cfg["walls"] as Array).size() == walls0
	while god.undo_stack.size() > undo0:
		god.undo()
	main._check("house editor: the layout keeps the house's walls and floors (%s); the wall picked (%s) and deleted (%s); undo puts the house back as it was (%d walls, %d rooms)" % [in_file, picked, deleted, (wi.cfg["walls"] as Array).size(), (wi.cfg["rooms"] as Array).size()],
		in_file and picked and deleted and (wi.cfg["walls"] as Array).size() == walls0 and (wi.cfg["rooms"] as Array).size() == rooms0)
	god.set_tool("select")
	god.house_split_edited = false
	god.unsaved = false
	god.set_active(false)
	god.layout_path = path0
	await main._wait(0.3)


## The top middle of wall `i` as it stands shown (full height, or cut down low toward the camera).
func _wall_top(i: int) -> Vector3:
	for w in wi.walls:
		if int(w.get("i", -1)) != i:
			continue
		for part in ["full", "low"]:
			var mi = w.get(part)
			if mi is MeshInstance3D and is_instance_valid(mi) and (mi as MeshInstance3D).is_visible_in_tree():
				var b: AABB = (mi as MeshInstance3D).get_aabb()
				return (mi as MeshInstance3D).global_transform * (b.get_center() + Vector3(0, b.size.y * 0.5 - 0.02, 0))
	return wi.house.global_transform * Vector3(-3.3, 2.0, -0.5)


func _screen(local_at: Vector3) -> Vector2:
	return main.cam.unproject_position(wi.house.global_transform * local_at)


func _drag_at(tool: String, a: Vector3, b: Vector3) -> void:
	var ht = main.god.house_tools
	ht.press(tool, _screen(a))
	for i in 5:
		ht.move(_screen(a.lerp(b, float(i + 1) / 5.0)))
		await main._wait(0.05)
	ht.release()
	await main._wait(0.2)


## The stairs set how high the floors are (Alex, 2026-11-23): two steps more on the half flight lift
## the bedroom floor two risers, the ensuite's tub with it; a third is refused (the roof's eave); one
## more on the basement flight lowers the basement. She walks up and lands on the new floor, then down
## to the deeper basement. A step taken away, the layout kept and laid back over the data file's house,
## then everything undone.
func _stair_checks() -> void:
	var god = main.god
	if not god.is_admin():
		return
	var path0: String = god.layout_path
	god.layout_path = "user://autotest_walkin_layout.json"
	var s0: Dictionary = wi.stairs()
	var saved0: Dictionary = god.house_split_saved
	var up0: float = wi.upper_y
	var down0: float = wi.basement_y
	var undo0: int = god.undo_stack.size()
	var walls0: Array = (wi.cfg["walls"] as Array).duplicate(true)
	var rooms0: Array = (wi.cfg["rooms"] as Array).duplicate(true)
	var tub: Node3D = null
	for n in (wi.roots["upper"] as Node3D).get_children():
		if str(n.get_meta("item_id", "")) == "bathtub":
			tub = n
	var tub_el = null
	for el in god.els:
		if el.node == tub:
			tub_el = el
	god.set_active(true)
	await main._wait(0.3)
	await main._god_look(wi.house.global_transform * Vector3(1.2, 0, 1.6), 11.0)
	await main._wait(0.8)
	var ht = god.house_tools
	var up_at := Vector3(1.125, (up0) * 0.5, 1.275)
	var down_at := Vector3(1.3, down0 * 0.5, 2.72)
	var found_up: String = ht.flight_at(_screen(up_at))
	var found_down: String = ht.flight_at(_screen(down_at))
	god.set_tool("h_step_add")
	ht.press("h_step_add", _screen(up_at))
	ht.release()
	ht.press("h_step_add", _screen(Vector3(1.125, wi.upper_y * 0.5, 1.275)))
	ht.release()
	var two: Dictionary = wi.stairs()
	var up2: float = wi.upper_y
	var third: bool = ht.step("up", 1)
	var why: String = wi.stairs_fit(int(two["up"]) + 1, int(two["down"]))
	ht.press("h_step_add", _screen(down_at))
	ht.release()
	var deeper: float = wi.basement_y
	var tub_y: float = tub.position.y if tub else -9.0
	var el_ok: bool = tub_el != null and absf(float(tub_el.xf.origin.y) - tub.global_position.y) < 0.01
	main._check("stairs: the flights found under the pointer (%s, %s); two steps more on the half flight (%d) lift the bedroom floor to %.2f m (2 x %.2f m), the tub with it (%.2f m, the editor's record too: %s); a third refused (%s: '%s'); one more down lowers the basement to %.2f m" % [
		found_up, found_down, int(two["up"]), up2, wi.RISER, tub_y, el_ok, not third, why, deeper],
		found_up == "up" and found_down == "down" and int(two["up"]) == int(s0["up"]) + 2 and absf(up2 - (up0 + 2.0 * wi.RISER)) < 0.001
		and tub != null and absf(tub_y - (up2 + 0.045)) < 0.01 and el_ok and not third and int(wi.stairs()["up"]) == int(two["up"]) and "eave" in why
		and absf(deeper - (down0 - wi.RISER)) < 0.001 and absf(float(wi.cfg["switch_y"]) - deeper * 0.5) < 0.001)
	await main._wait(0.4)
	await main._shot("67_walkin_stairs_editor.png")
	god.set_tool("select")
	god.set_active(false)
	await main._wait(0.3)
	# up the longer half flight, onto the raised floor; down the longer flight to the deeper basement
	main.player.position = wi.house.global_transform * Vector3(-2.0, 0, -1.0)
	await main._wait(0.3)
	var ok: bool = await _walk(Vector3(4.8, 0, -1.0))
	var y_up: float = main.player.position.y - wi.house.global_position.y
	main._check("stairs: up the half flight of %d steps she lands on the raised bedroom floor (at %.2f m, the floor at %.2f m)" % [int(wi.stairs()["up"]), y_up, wi.upper_y],
		ok and absf(y_up - wi.upper_y) < 0.05)
	await _picture(Vector3(3.0, wi.upper_y, 0.4), 12.0, 58.0, "67_walkin_stairs_up.png")
	ok = await _walk(Vector3(1.5, 0, 2.7))
	ok = ok and await _walk(Vector3(3.5, 0, 1.2))
	var y_down: float = main.player.position.y - wi.house.global_position.y
	main._check("stairs: down the flight of %d steps to the deeper basement (level %d, at %.2f m, the floor at %.2f m)" % [int(wi.stairs()["down"]), wi.level, y_down, wi.basement_y],
		ok and wi.level == wi.BASEMENT and absf(y_down - wi.basement_y) < 0.05)
	ok = await _walk(Vector3(0.75, 0, 2.7))
	ok = ok and await _walk(Vector3(-2.0, 0, -1.0))
	ok = ok and await _walk(Vector3(-2.5, 0, 5.2))
	main._check("stairs: back up and out of the house", ok and wi.level == wi.UPPER and not wi.inside)
	# the upper wing's windows from outside: they stay where they are in the brick
	await _picture(Vector3(6.4, 1.7, -1.0), 9.0, 10.0, "67_walkin_stairs_outside.png", 90.0)
	# one taken away again, the layout kept and laid back after a load, then everything undone
	god.set_active(true)
	await main._wait(0.3)
	await main._god_look(wi.house.global_transform * Vector3(1.2, 0, 1.6), 11.0)
	await main._wait(0.5)
	god.set_tool("h_step_del")
	ht.press("h_step_del", _screen(Vector3(1.125, wi.upper_y * 0.5, 1.275)))
	ht.release()
	var one_less: Dictionary = wi.stairs()
	var up1: float = wi.upper_y
	var saved: Dictionary = god.layout()
	var kept: Dictionary = saved.get("split_house", {}).get("stairs", {})
	wi.set_layout(walls0.duplicate(true), rooms0.duplicate(true), s0)
	var reset: bool = absf(wi.upper_y - up0) < 0.001
	god.apply_split_house(saved.get("split_house", {}))
	var loaded: bool = int(wi.stairs()["up"]) == int(one_less["up"]) and int(wi.stairs()["down"]) == int(one_less["down"]) and absf(wi.upper_y - up1) < 0.001
	var tub_loaded: bool = tub != null and absf(tub.position.y - (up1 + 0.045)) < 0.01
	while god.undo_stack.size() > undo0:
		god.undo()
	var back: bool = int(wi.stairs()["up"]) == int(s0["up"]) and int(wi.stairs()["down"]) == int(s0["down"]) and absf(wi.upper_y - up0) < 0.001 and absf(wi.basement_y - down0) < 0.001
	var tub_back: bool = tub != null and absf(tub.position.y - (up0 + 0.045)) < 0.01
	main._check("stairs: a step taken away (%d, the floor at %.2f m); the layout keeps the step counts (%s), laid back after a load (%s, the tub %s); undo puts the stairs and floors back (%s, the tub %s)" % [
		int(one_less["up"]), up1, str(kept), loaded, tub_loaded, back, tub_back],
		int(one_less["up"]) == int(two["up"]) - 1 and absf(up1 - (up0 + wi.RISER)) < 0.001 and int(kept.get("up", 0)) == int(one_less["up"]) and int(kept.get("down", 0)) == int(one_less["down"])
		and reset and loaded and tub_loaded and back and tub_back)
	god.set_tool("select")
	god.house_split_edited = false
	god.house_split_saved = saved0
	god.unsaved = false
	god.set_active(false)
	god.layout_path = path0
	await main._wait(0.3)
