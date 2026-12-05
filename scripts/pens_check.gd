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
	await _bring_checks(m, hs, wl, x0, z0)
	# put it all back
	wl.clear()
	for f in keep["flags"]:
		if keep["flags"][f] == null:
			Game.flags.erase(f)
		else:
			Game.set_flag(f, keep["flags"][f])
	hs.fences = keep["fences"]
	hs._changed()


## Alex, 2026-12-05 (notes 43, 42, 14): the dog brings an animal to a pen and it goes into THAT pen,
## also after a save and a load (not reshuffled to the first pen with room); a full pen turns the herd away;
## animals following him walk single file, none standing on another.
func _bring_checks(m: Node, hs, wl, x0: int, z0: int) -> void:
	var sheep0: int = Game.sheep_count
	for a in wl.penned():
		wl.animals.erase(a)
		a.queue_free()
	Game.set_flag("penned", [])
	Game.sheep_count = 0
	hs._changed()
	await m._wait(0.6)
	var pens: Array = wl.pens()
	var c_at := -1
	for i in pens.size():
		if (pens[i] as Rect2).position.x > x0 + 7.0:
			c_at = i
	m._check("three empty pens for the herd (%d), the third is the one he leads to (%d)" % [pens.size(), c_at], pens.size() == 3 and c_at >= 0)
	if c_at < 0:
		Game.sheep_count = sheep0
		return
	var rc: Rect2 = pens[c_at]
	var rab: Node3D = wl._spawn("rabbit", 960, Vector3(rc.get_center().x, 0, rc.get_center().y))
	rab.caught = true
	rab.follow_seq = 1
	m.dog.visible = true
	m.dog.position = Vector3(rc.get_center().x, 0, rc.end.y + 1.5)
	wl._update_home()
	var in_c: bool = rab.penned and not rab.habitats.is_empty() and (rab.habitats[0] as Rect2) == rc
	m._check("brought to the third pen it goes into that pen, not the first with room (%s)" % [str(rab.habitats)], in_c)
	# a save keeps the pen: the entry carries its cell, and a rebuild from the list puts it back there
	var entry: Dictionary = (wl.penned_list()[0] as Dictionary)
	m._check("its entry on the penned list names the pen (%s)" % str(entry.get("pen", "")), str(entry.get("pen", "")) != "")
	wl.clear()
	wl.build()
	await m._wait(0.8)
	var back = wl.penned()
	var still: bool = back.size() == 1 and not back[0].habitats.is_empty() and (back[0].habitats[0] as Rect2) == rc
	m._check("after a rebuild from the saved list it is still in that pen (%d penned)" % back.size(), still)
	# a pen that is full turns the herd away, whichever pen he is at
	for a in wl.penned():
		wl.animals.erase(a)
		a.queue_free()
	Game.set_flag("penned", [])
	for k in wl.pen_places(rc):
		var filler: Node3D = wl._spawn("rabbit", 980 + k, Vector3(rc.get_center().x, 0, rc.get_center().y))
		wl.pen_it(filler, c_at)
	var full: Node3D = wl._spawn("rabbit", 961, Vector3(rc.get_center().x, 0, rc.get_center().y))
	full.caught = true
	full.follow_seq = 1
	wl._update_home()
	m._check("a full third pen (%d of %d) turns the herd away: the new animal stays following, never over the limit (penned %s, free %d)" % [
		wl.pen_places(rc), wl.pen_places(rc), str(full.penned), wl.pen_free(c_at)], not full.penned and full.caught and wl.pen_free(c_at) == 0)
	wl.animals.erase(full)
	full.queue_free()
	for a in wl.penned():
		wl.animals.erase(a)
		a.queue_free()
	Game.set_flag("penned", [])
	# single file: three follow him 15 m, each keeps its gap, none on another
	var lane := Vector3.ZERO
	var found := false
	for zz in range(z0 + 12, z0 + 30):
		for xx in range(x0, x0 + 6):
			var ok := true
			for i in range(0, 20):
				for j in range(0, 3):
					if not m._walkable(m._cell(Vector3(xx + i + 0.5, 0, zz + j + 0.5))):
						ok = false
						break
				if not ok:
					break
			if ok:
				lane = Vector3(xx, 0, zz + 1.5)
				found = true
				break
		if found:
			break
	m._check("open ground for a lane to walk him along (%s)" % [found], found)
	if found:
		var herd: Array = []
		for i in 3:
			var h: Node3D = wl._spawn("rabbit", 970 + i, lane + Vector3(1.5 + i * 0.15, 0, 0.2 * i)) # a clump behind him
			h.caught = true
			h.follow_seq = i + 1
			herd.append(h)
		m.dog.position = lane + Vector3(4.5, 0, 0)
		m.dog.walk([lane + Vector3(18.0, 0, 0)])
		var saved := Engine.time_scale
		Engine.time_scale = 4.0
		var t := 0.0
		while t < 14.0:
			await m.get_tree().process_frame
			t += m.get_process_delta_time() / 4.0
		Engine.time_scale = saved
		var close := 9.0
		for i in 3:
			for j in range(i + 1, 3):
				close = minf(close, Vector2(herd[i].position.x - herd[j].position.x, herd[i].position.z - herd[j].position.z).length())
		var walked: float = herd[0].position.distance_to(lane + Vector3(1.5, 0, 0))
		m._check("three followers walked %.0f m behind him in single file: the closest pair is %.2f m apart (at least 0.9)" % [walked, close], walked > 8.0 and close >= 0.9)
		for h in herd:
			wl.animals.erase(h)
			h.queue_free()
	Game.sheep_count = sheep0


func _pen(hs, x: int, z: int) -> void:
	for i in 3:
		hs.fences[hs.edge_key(x + i, z, true)] = "fence"
		hs.fences[hs.edge_key(x + i, z + 3, true)] = "gate" if i == 1 else "fence"
		hs.fences[hs.edge_key(x, z + i, false)] = "fence"
		hs.fences[hs.edge_key(x + 3, z + i, false)] = "fence"
