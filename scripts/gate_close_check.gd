extends RefCounted
## --only=gateclose: Alex, 2026-12-03: "When hovering over a gate, add option to close it". A 3 x 3 m pen
## with a gate on open farm ground: the gate's own click box under the pointer, a left click on it (no ring, Alex
## 2026-12-05) shutting it, closing it keeping it shut with Nora beside it, the walking grid treating it as fence (no way
## from inside the pen to outside), a stray turned aside by it, a penned rabbit staying in, a second
## click opening it, a save keeping it, opening it bringing the swing and the way back, and a
## gate taken up and undone coming back open. Saves 98_gate_ring.png and 98_gate_closed.png. Leaves the
## farm as it found it.

func run(m: Node) -> void:
	var hs = m.homestead
	var wl = m.wildlife
	var keep := {"fences": hs.fences.duplicate(), "flags": {}}
	for f in ["fences", "home_pen", "penned", "wild_gone", "pen_n", "gates_shut"]:
		keep["flags"][f] = Game.flag(f, null)
	var wood_was := Game.count("wood")
	wl.build()
	var x0 := 0
	var z0 := 0
	var found := false
	for zz in range(-17, 6):
		for xx in range(-4, 14):
			var ok := true
			for i in range(-1, 5):
				for j in range(-1, 8):
					if not m._walkable(m._cell(Vector3(xx + i + 0.5, 0, zz + j + 0.5))):
						ok = false
						break
				if not ok:
					break
			if ok:
				x0 = xx
				z0 = zz
				found = true
				break
		if found:
			break
	m._check("open ground on the farm for a pen (at %d,%d: %s)" % [x0, z0, found], found)
	hs.fences = {}
	var gate_key: String = hs.edge_key(x0 + 1, z0 + 3, true)
	for i in 3:
		hs.fences[hs.edge_key(x0 + i, z0, true)] = "fence"
		hs.fences[hs.edge_key(x0 + i, z0 + 3, true)] = "gate" if i == 1 else "fence"
		hs.fences[hs.edge_key(x0, z0 + i, false)] = "fence"
		hs.fences[hs.edge_key(x0 + 3, z0 + i, false)] = "fence"
	Game.flags.erase("gates_shut")
	Game.set_flag("home_pen", "%d,%d" % [x0, z0])
	hs._changed()
	await m._wait(0.5)
	var inside := Vector3(x0 + 1.5, 0, z0 + 1.5)
	var outside := Vector3(x0 + 1.5, 0, z0 + 6.0)
	var spot = _spot(hs, gate_key)
	m._check("the gate has its own click box (%s)" % [spot != null], spot != null)
	if spot == null:
		_restore(m, hs, wl, keep, wood_was)
		return
	var cam := {"d": m.cam_dist, "p": m.cam_pitch}
	m.cam_dist = 9.0
	m.player.walk([])
	m.player.position = outside + Vector3(1.6, 0, -0.4)
	m.cam_target = spot.global_position
	await m._wait(0.8)
	var sp: Vector2 = m.cam.unproject_position(spot.global_position + Vector3(0, 0.45, 0))
	var hit = m._ray_target(sp)
	m._check("pointing at the gate finds it (what's under the pointer: %s)" % [hit.display_name() if hit != null and hit.has_method("display_name") else str(hit)], hit == spot)
	await m._shot("98_gate_ring.png")
	var way: Array = m._find_path(inside, outside)
	var open_way: bool = not way.is_empty() and (way.back() as Vector3).distance_to(outside) < 0.6
	var stray_before: bool = hs._crosses_fence(Vector3(x0 + 1.5, 0, z0 + 2.7), Vector3(x0 + 1.5, 0, z0 + 3.3))
	m._check("open, there is a way out of the pen through the gate (%s) and a stray may pass it (fence in the way: %s)" % [open_way, stray_before], open_way and not stray_before)
	# close it, with Nora standing right by it
	var shut_before: bool = hs.gate_shut(gate_key)
	m._live_click(sp) # a plain left click on the open gate shuts it: no ring
	await m._wait(0.3)
	m._check("a left click on the gate shuts it with no ring (was shut: %s, now: %s)" % [shut_before, hs.gate_shut(gate_key)],
		not shut_before and hs.gate_shut(gate_key))
	spot = _spot(hs, gate_key)
	var stand: Vector3 = spot.stand_point() if spot != null else Vector3.ZERO
	m.player.walk([])
	m.player.position = _mid(hs, gate_key) + Vector3(0, 0, 0.9)
	await m._wait(1.5)
	var swing := _swing(hs, gate_key)
	m._check("closed, it stays shut with Nora beside it (swung %.2f rad; flag %s)" % [swing, Game.flag("gates_shut", {})], hs.gate_shut(gate_key) and swing < 0.15)
	await m._shot("98_gate_closed.png")
	var mid := _mid(hs, gate_key)
	way = m._find_path(inside, outside)
	var reached: bool = not way.is_empty() and (way.back() as Vector3).distance_to(outside) < 0.6
	m._check("the walking grid takes the shut gate as fence: its cell is solid (%s) and no way leads out of the pen (%s)" % [not m._walkable(m._cell(mid)), not reached],
		not m._walkable(m._cell(mid)) and not reached)
	m._check("she stands off it on open ground to use it (%s walkable: %s)" % [stand, m._walkable(m._cell(stand))], m._walkable(m._cell(stand)))
	m._check("a stray is turned aside by it (%s)" % hs._crosses_fence(Vector3(x0 + 1.5, 0, z0 + 2.7), Vector3(x0 + 1.5, 0, z0 + 3.3)),
		hs._crosses_fence(Vector3(x0 + 1.5, 0, z0 + 2.7), Vector3(x0 + 1.5, 0, z0 + 3.3)))
	# a penned rabbit stays in, Nora at the gate the while
	var rabbit: Node3D = wl._spawn("rabbit", 950, Vector3(x0 + 1.5, 0, z0 + 2.2))
	wl.pen_it(rabbit)
	var pen_r := Rect2(x0, z0, 3, 3)
	var out_frames := 0
	var saved_ts := Engine.time_scale
	Engine.time_scale = 4.0
	var t := 0.0
	while t < 8.0:
		await m.get_tree().process_frame
		t += m.get_process_delta_time() / 4.0
		if not pen_r.grow(0.3).has_point(Vector2(rabbit.position.x, rabbit.position.z)):
			out_frames += 1
	Engine.time_scale = saved_ts
	m._check("a penned rabbit stays in with the gate shut and Nora beside it (%d frames out)" % out_frames, out_frames == 0)
	# a save keeps it
	var d := JSON.parse_string(JSON.stringify(Game.to_dict())) as Dictionary
	Game.flags.erase("gates_shut")
	hs._rebuild_fences()
	var lost: bool = not hs.gate_shut(gate_key)
	Game.from_dict(d)
	hs.fences = keep_fences(hs)
	hs._rebuild_fences()
	await m._wait(0.3)
	m._check("a save keeps it shut (gone with the flag cleared: %s; back: %s, cell solid %s)" % [lost, hs.gate_shut(gate_key), not m._walkable(m._cell(mid))],
		lost and hs.gate_shut(gate_key) and not m._walkable(m._cell(mid)))
	# open it again: the swing and the way back
	spot = _spot(hs, gate_key)
	m.player.walk([])
	m.player.position = outside + Vector3(1.6, 0, -0.4)
	m.cam_target = spot.global_position
	await m._wait(0.8)
	m._live_click(m.cam.unproject_position(spot.global_position + Vector3(0, 0.45, 0))) # a second click opens it again
	m._check("a second left click opens it again (%s)" % hs.gate_shut(gate_key), not hs.gate_shut(gate_key))
	m.player.walk([])
	m.player.position = mid + Vector3(0, 0, 1.2)
	await m._wait(1.5)
	swing = _swing(hs, gate_key)
	way = m._find_path(inside, outside)
	reached = not way.is_empty() and (way.back() as Vector3).distance_to(outside) < 0.6
	m._check("opened, it swings for her again (%.2f rad) and the way out is back (%s)" % [swing, reached], not hs.gate_shut(gate_key) and swing > 1.0 and reached)
	# a closed gate taken up and put back by undo comes back open
	hs.set_gate_shut(gate_key, true)
	hs.remove(gate_key, true, false)
	var forgot: bool = not (Game.flag("gates_shut", {}) as Dictionary).has(gate_key) if Game.flag("gates_shut", {}) is Dictionary else true
	hs.undo()
	m._check("a shut gate taken up forgets it (%s) and comes back open by undo (%s)" % [forgot, hs.fences.get(gate_key, "") == "gate" and not hs.gate_shut(gate_key)],
		forgot and hs.fences.get(gate_key, "") == "gate" and not hs.gate_shut(gate_key))
	m.cam_dist = cam["d"]
	m.cam_pitch = cam["p"]
	_restore(m, hs, wl, keep, wood_was)


func keep_fences(hs) -> Dictionary:
	var out := {}
	var saved = Game.flag("fences", {})
	if saved is Dictionary:
		for k in saved:
			out[str(k)] = str(saved[k])
	return out


func _spot(hs, key: String):
	for c in hs._fence_root.get_children():
		if not c.is_queued_for_deletion() and "key" in c and str(c.key) == key and c.has_method("stand_point"):
			return c
	return null


func _hinge(hs, key: String):
	for c in hs._fence_root.get_children():
		if not c.is_queued_for_deletion() and c.has_meta("mid") and str(c.get_meta("key", "")) == key:
			return c
	return null


func _mid(hs, key: String) -> Vector3:
	var g = _hinge(hs, key)
	return g.get_meta("mid") if g != null else Vector3.ZERO


func _swing(hs, key: String) -> float:
	var g = _hinge(hs, key)
	if g == null:
		return -1.0
	return absf(angle_difference(g.rotation.y, g.get_meta("yaw", g.rotation.y)))


func _restore(m: Node, hs, wl, keep: Dictionary, wood_was: int) -> void:
	wl.clear()
	for f in keep["flags"]:
		if keep["flags"][f] == null:
			Game.flags.erase(f)
		else:
			Game.set_flag(f, keep["flags"][f])
	hs.fences = keep["fences"]
	hs._changed()
	Game.inv["wood"] = wood_was
	if wood_was <= 0:
		Game.inv.erase("wood")
