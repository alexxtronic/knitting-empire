extends RefCounted
## --only=stress (2026-12-09; a tool: it prints STRESS rows and has no pass or fail of its own): the
## frame time at the scale Alex wants the endgame to reach, which nothing had measured: 25, 50 and 100
## animals on bought land north-west of her house (ten 10 x 10 m pens, ten animals each, every species with a model of
## its own in turn), then twelve dogs with them, at the computer's default graphics level and at Low,
## Nora standing among the pens with the camera where the game puts it and then pulled back to see them
## all. It also times one rebuild of the walking grid and one path across the map. Each row is taken
## twice, with a calibration row (Low at the farm, as --only=perf) at the start and the end: compare
## runs only when those agree. Saves 98_stress_<n>.png. Leaves the farm as it found it.
##
## Not measured here: hired grannies and kids, townsfolk, a furnished multi-floor house, three towns.

const PerfCheck = preload("res://scripts/perf_check.gd")
const SPECIES := ["sheep", "rabbit", "fox", "raccoon", "beaver", "coyote", "mink", "sable", "lynx", "chinchilla"]
const PEN := 10 # metres a side: 40 fence edges, ten places (wildlife.pen_places)

var m: Node
var perf


func run(main: Node) -> void:
	m = main
	perf = PerfCheck.new()
	perf.main = m
	perf.vp_rid = m.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(perf.vp_rid, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var hs = m.homestead
	var wl = m.wildlife
	var keep := {"fences": hs.fences.duplicate(), "flags": {}, "sheep": Game.sheep_count, "gfx": m.gfx,
		"fast": Game.fast_clock, "run": Game.time_running, "hour": Game.hour, "pos": m.player.position, "coins": Game.coins}
	for f in ["fences", "home_pen", "penned", "wild_gone", "pen_n", "dogs", "catches", "land"]:
		keep["flags"][f] = Game.flag(f, null)
	if wl.get_child_count() == 0:
		wl.build()
	Game.fast_clock = false
	Game.time_running = false
	m.hud.visible = true
	var d: int = m.default_graphics()
	print("STRESS window %s, %s, default level %s" % [m.get_window().size, RenderingServer.get_video_adapter_name(), m.GFX_NAMES[d]])
	await perf._calibrate("start")
	# ten pens on a piece of land bought for them north-west of her house (pens only count on her own
	# land; bought land is cleared and levelled by land.gd as a real purchase is)
	Game.set_flag("land", [[-40.0, -50.0, 62.0, 26.0]])
	await m._wait(2.0)
	var spots: Array = []
	for j in 2:
		for i in 5:
			spots.append(Vector2i(-39 + i * 12, -49 + j * 12))
	hs.fences = {}
	for s in spots:
		_pen(hs, s.x, s.y)
	Game.set_flag("home_pen", "%d,%d" % [spots[0].x, spots[0].y])
	Game.sheep_count = 0
	Game.set_flag("penned", [])
	var t0 := Time.get_ticks_usec()
	hs._changed()
	print("STRESS fences changed (%d edges): %.1f ms" % [hs.fences.size(), (Time.get_ticks_usec() - t0) / 1000.0])
	await m._wait(1.0)
	var mid := Vector3.ZERO
	for s in spots:
		mid += Vector3(s.x + PEN * 0.5, 0.0, s.y + PEN * 0.5)
	mid /= float(spots.size())
	var stand: Vector3 = m._open_near(mid, 1.0)
	print("STRESS %d pens found by the game, %d places in all; standing at %s" % [wl.pens().size(), wl.pen_capacity(), str(stand)])
	print("STRESS %-8s %-7s %-6s %7s %6s %7s %6s %7s %7s %6s" % ["animals", "dogs", "level", "med ms", "fps", "p95 ms", "cpu ms", "draws", "prims k", "objs"])
	var n_now := 0
	var id := 5000
	for target in [0, 25, 50, 100]:
		while n_now < mini(target, spots.size() * 10):
			var s: Vector2i = spots[(n_now / 10) % spots.size()]
			var a: Node3D = wl._spawn(SPECIES[n_now % SPECIES.size()], id, Vector3(s.x + 2.0 + (n_now % 5) * 1.5, 0.0, s.y + 2.0 + ((n_now / 5) % 2) * 3.0))
			id += 1
			wl.pen_it(a)
			n_now += 1
		m.hud.hide_dialogue()
		await m._wait(2.0)
		for lv in [d, 0]:
			await _row(stand, 23.0, lv, n_now, 1)
		if target > 0:
			await m._shot("98_stress_%d.png" % target)
	# pulled back to see every pen, and twelve dogs
	await _row(stand, 60.0, d, n_now, 1, "camera at 60 m")
	await m._shot("98_stress_100_wide.png")
	var pack: Array = []
	for i in 11:
		pack.append({"name": "Stress%d" % i, "coat": ["cream", "red", "chocolate", "black", "grey"][i % 5]})
	Game.set_flag("dogs", pack)
	m.kennel.sync()
	await m._wait(2.0)
	for lv in [d, 0]:
		await _row(stand, 23.0, lv, n_now, 12)
	await m._shot("98_stress_100_dogs.png")
	# the walking grid and a long path, with all of it standing
	t0 = Time.get_ticks_usec()
	m._rebuild_grid()
	print("STRESS walking grid rebuilt: %.1f ms" % [(Time.get_ticks_usec() - t0) / 1000.0])
	t0 = Time.get_ticks_usec()
	var path: Array = m._find_path(stand, Vector3(240.0, 0.0, -80.0))
	print("STRESS a path from the pens to the far corner of the downs (%d points): %.1f ms" % [path.size(), (Time.get_ticks_usec() - t0) / 1000.0])
	t0 = Time.get_ticks_usec()
	var save: Dictionary = Game.to_dict()
	var text: String = JSON.stringify(save)
	print("STRESS the save with %d penned animals: %d kB as JSON, built in %.1f ms" % [wl.penned_list().size(), text.length() / 1024, (Time.get_ticks_usec() - t0) / 1000.0])
	# as it was
	for a in wl.penned():
		wl.animals.erase(a)
		a.queue_free()
	hs.fences = keep["fences"]
	for f in keep["flags"]:
		if keep["flags"][f] == null:
			Game.flags.erase(f)
		else:
			Game.flags[f] = keep["flags"][f]
	Game.sheep_count = keep["sheep"]
	Game.coins = keep["coins"]
	hs._changed()
	m.kennel.sync()
	await m._wait(0.5)
	await perf._calibrate("end")
	Game.fast_clock = keep["fast"]
	Game.time_running = keep["run"]
	Game.hour = keep["hour"]
	m.player.position = keep["pos"]
	m.gfx = keep["gfx"]
	m.apply_graphics()
	m._set_cam_lock(false)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	m._check("the stress run finished with %d animals penned at its peak" % n_now, n_now > 0)


## One row, measured twice.
func _row(stand: Vector3, dist: float, lv: int, animals: int, dogs: int, note := "") -> void:
	perf._set_level(lv)
	perf._stand(["stress", stand, 11.0])
	m.cam_dist = dist
	await m._wait(1.5)
	for i in 2:
		var r: Dictionary = await perf.measure()
		print("STRESS %-8d %-7d %-6s %7.2f %6.1f %7.2f %6.2f %7d %7d %6d%s%s" % [animals, dogs, m.GFX_NAMES[lv], r.med, 1000.0 / r.med, r.p95, r.cpu, r.draws, r.prims / 1000, r.objs,
			"" if r.ok else " covered", ("  " + note) if note != "" else ""])


## Up to `n` free PEN x PEN squares (a metre clear all round), nearest `home` first, none overlapping.
func _pen_spots(home: Vector3, n: int) -> Array:
	var cands: Array = []
	for zz in range(-60, 50, 2):
		for xx in range(-40, 140, 2):
			cands.append(Vector2i(xx, zz))
	cands.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a.x + PEN * 0.5 - home.x, a.y + PEN * 0.5 - home.z).length_squared() < Vector2(b.x + PEN * 0.5 - home.x, b.y + PEN * 0.5 - home.z).length_squared())
	var out: Array = []
	for c in cands:
		var r := Rect2(c.x - 1, c.y - 1, PEN + 2, PEN + 2)
		var clash := false
		for o in out:
			if r.intersects(Rect2(o.x - 1, o.y - 1, PEN + 2, PEN + 2)):
				clash = true
				break
		if clash:
			continue
		var ok := true
		for i in range(-1, PEN + 1):
			for j in range(-1, PEN + 1):
				if not m._walkable(m._cell(Vector3(c.x + i + 0.5, 0, c.y + j + 0.5))):
					ok = false
					break
			if not ok:
				break
		if ok:
			out.append(c)
			if out.size() >= n:
				break
	return out


func _pen(hs, x: int, z: int) -> void:
	for i in PEN:
		hs.fences[hs.edge_key(x + i, z, true)] = "fence"
		hs.fences[hs.edge_key(x + i, z + PEN, true)] = "gate" if i == PEN / 2 else "fence"
		hs.fences[hs.edge_key(x, z + i, false)] = "fence"
		hs.fences[hs.edge_key(x + PEN, z + i, false)] = "fence"
