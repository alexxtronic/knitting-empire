extends RefCounted
## --only=pengates: Alex's play-test notes of 2026-12-02: "Animals are roaming out of the pen after I built a
## second pen near the first, they were walking through the wood from one to another and all over the
## yard" and "Gate doors weren't opening for the new pen just walking through it". One pen with four
## rabbits in it, then a second pen built against it (sharing a fence) and a third a few metres off: the
## rabbits are shared out among them (wildlife._assign_pens), and over a minute of game time every one
## stays inside its own pen and never crosses a fence. Each new pen's gate swings open as Nora walks up to
## it and shuts after. Saves 97_pens_two.png and 97_pens_gate.png. Leaves the farm as it found it.

func run(m: Node) -> void:
	var hs = m.homestead
	var wl = m.wildlife
	var keep := {"fences": hs.fences.duplicate(), "flags": {}}
	for f in ["fences", "home_pen", "penned", "wild_gone", "pen_n"]:
		keep["flags"][f] = Game.flag(f, null)
	wl.build()
	# open ground on the farm for three 3 x 3 m pens: A and B side by side, C two metres on
	var x0 := 0
	var z0 := 0
	var found := false
	for zz in range(-17, 6):
		for xx in range(-4, 14):
			var ok := true
			for i in range(-1, 15):
				for j in range(-1, 5):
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
	m._check("open ground on the farm for three pens (at %d,%d: %s)" % [x0, z0, found], found)
	hs.fences = {}
	_pen(hs, x0, z0)
	Game.set_flag("home_pen", "%d,%d" % [x0, z0])
	hs._changed()
	var rabbits: Array = []
	for i in 4:
		var a: Node3D = wl._spawn("rabbit", 900 + i, Vector3(x0 + 1.5, 0, z0 + 1.5))
		wl.pen_it(a)
		rabbits.append(a)
	await m._wait(1.0)
	# a second pen against the first, sharing its fence, and a third a little way off
	_pen(hs, x0 + 3, z0)
	_pen(hs, x0 + 8, z0)
	hs._changed()
	await m._wait(1.0)
	var pens: Array = wl.pens()
	m._check("three pens found, A and B sharing a fence (%d)" % pens.size(), pens.size() == 3)
	var own := {}
	var spread := {}
	for a in rabbits:
		own[a] = (a.habitats[0] as Rect2) if not a.habitats.is_empty() else Rect2()
		spread[str(own[a])] = true
	m._check("the rabbits are shared out over more than one pen (%d pens used)" % spread.size(), spread.size() >= 2)
	var stray := 0
	var crossed := 0
	var last := {}
	for a in rabbits:
		last[a] = a.position
	var saved := Engine.time_scale
	Engine.time_scale = 4.0
	var t := 0.0
	while t < 15.0:
		await m.get_tree().process_frame
		t += m.get_process_delta_time() / 4.0
		for a in rabbits:
			if not (own[a] as Rect2).grow(0.5).has_point(Vector2(a.position.x, a.position.z)):
				stray += 1
			if hs.crosses_any_fence(last[a], a.position):
				crossed += 1
			last[a] = a.position
	Engine.time_scale = saved
	m._check("over a minute of game time every rabbit stays in its own pen (%d frames out of it) and never crosses a fence (%d)" % [stray, crossed], stray == 0 and crossed == 0)
	var cam := {"d": m.cam_dist, "p": m.cam_pitch}
	m.cam_dist = 16.0
	m.player.position = Vector3(x0 + 5.5, 0, z0 + 6.0)
	await m._wait(0.6)
	await m._shot("97_pens_two.png")
	# each new pen's gate opens as Nora comes up to it, and shuts after
	var all_ok := true
	var notes := []
	for g in hs._fence_root.get_children():
		if not g.has_meta("mid") or g.is_queued_for_deletion():
			continue
		var mid: Vector3 = g.get_meta("mid")
		var base: float = g.get_meta("yaw", g.rotation.y)
		m.player.walk([])
		m.player.position = mid + Vector3(0, 0, 1.2)
		await m._wait(1.5)
		var opened := absf(angle_difference(g.rotation.y, base))
		if notes.is_empty():
			await m._shot("97_pens_gate.png")
		m.player.position = mid + Vector3(0, 0, 7.0)
		await m._wait(2.5)
		var shut := absf(angle_difference(g.rotation.y, base))
		notes.append("%.2f/%.2f" % [opened, shut])
		if opened < 1.0 or shut > 0.15:
			all_ok = false
	m._check("every pen's gate swings open as Nora walks up and shuts after she's gone (open/shut, radians: %s)" % ", ".join(notes), all_ok and notes.size() == 3)
	m.cam_dist = cam["d"]
	m.cam_pitch = cam["p"]
	# put it all back
	wl.clear()
	for f in keep["flags"]:
		if keep["flags"][f] == null:
			Game.flags.erase(f)
		else:
			Game.set_flag(f, keep["flags"][f])
	hs.fences = keep["fences"]
	hs._changed()


func _pen(hs, x: int, z: int) -> void:
	for i in 3:
		hs.fences[hs.edge_key(x + i, z, true)] = "fence"
		hs.fences[hs.edge_key(x + i, z + 3, true)] = "gate" if i == 1 else "fence"
		hs.fences[hs.edge_key(x, z + i, false)] = "fence"
		hs.fences[hs.edge_key(x + 3, z + i, false)] = "fence"
