extends RefCounted
## --only=goat: the cashmere goat of 2026-12-01 (scripts/wildlife.gd goat_area(), goat_hours(),
## goat_out(); data/wildlife.json "cashmere_goat", "_about_goat"). One goat, Fabled, a tier above
## Mythic, in its own model with its loops; standing inside its grazing circle; its hours the same
## for the same day and round dawn; hidden outside them (no bark reaches it) and out inside them;
## bolting from Nora at a walk inside `wary` but letting the dog come up and bark; Cashmere the
## Fabled fibre at the top knit floor; buyers asking for it only once one is combed in Act 4.
## Saves 92_goat.png and 92_goat_close.png. Leaves the flags, the hour and where she stood as it
## found them, and clears the wildlife again (the rest of the autotest runs without it).

const Wildlife = preload("res://scripts/wildlife.gd")
const SweaterSale = preload("res://scripts/sweater_sale.gd")

var m: Node


func run(main: Node) -> void:
	m = main
	var wl = m.wildlife
	var keep := {"flags": Game.flags.duplicate(true), "day": Game.day, "hour": Game.hour, "clock": Game.time_running,
		"pos": m.player.position, "act": Game.act, "cam_dist": m.cam_dist}
	Game.time_running = false
	m.hud.hide_dialogue()
	m.hud.tip_panel.visible = false
	m._set_cam_lock(false)
	wl.build()
	await m._wait(0.6)
	var goats: Array = wl.animals.filter(func(a): return a.species == "cashmere_goat")
	m._check("one cashmere goat in the world (%d)" % goats.size(), goats.size() == 1)
	if goats.is_empty():
		_restore(keep)
		return
	var g = goats[0]
	var tiers: Array = wl.data.get("tiers", [])
	m._check("it is Fabled, a tier above Mythic (%s, tiers %s)" % [wl.tier_name(g.tier()), str(tiers)],
		g.tier() == "fabled" and tiers.find("fabled") == tiers.find("mythic") + 1 and tiers.back() == "fabled")
	m._check("its own model with Idle, Walk and Run", g.ok() and str(g.info.get("model", "")).ends_with("cashmere_goat.glb"))
	# --- where and when
	var area: Dictionary = Wildlife.goat_area()
	var centre := Vector3(float(area.get("x", 0.0)), 0.0, float(area.get("z", 0.0)))
	var r := float(area.get("r", 0.0))
	var placed := Vector2(g.position.x - centre.x, g.position.z - centre.z).length()
	m._check("its grazing circle (%s) and it stands inside it (%.1f m from the middle)" % [str(area), placed],
		r > 0.0 and str(area.get("land", "")) != "" and placed <= r and wl.has_method("goat_area") and wl.has_method("goat_hours"))
	var same := true
	var inside := true
	var starts := {}
	for d in range(1, 41):
		var h: Vector2i = Wildlife.goat_hours(d)
		same = same and h == Wildlife.goat_hours(d)
		inside = inside and h.x >= 5 and h.x <= 7 and h.y - h.x >= 2 and h.y - h.x <= 3
		starts[h.x] = true
	m._check("its hours: the same for the same day, round %s (from 5 to 7, two or three hours), not every day alike (%s)" % [Wildlife.goat_time(), str(starts.keys())],
		same and inside and starts.size() > 1 and Wildlife.goat_time() == "dawn")
	Game.flags.erase("goat_force")
	var today: Vector2i = Wildlife.goat_hours(Game.day)
	Game.hour = float(today.x) + 0.5
	var out_then := Wildlife.goat_out()
	Game.hour = float(today.y) + 0.5
	m._check("out during today's hours (%d to %d), gone after" % [today.x, today.y], out_then and not Wildlife.goat_out())
	# out of hours she can stand by its circle and find nothing
	m.player.position = m._open_near(centre + Vector3(0, 0, r + 6.0), 6.0)
	m.cam_target = centre
	Game.flags["goat_force"] = 0
	wl._cull(true)
	await m._wait(0.5)
	var hidden: bool = not g.visible
	g.fright = 0.0
	g.fleeing = 0.0
	wl.barked(g.global_position)
	m._check("outside its hours it isn't there (shown %s, a bark beside it: fright %.2f, fleeing %.1f s)" % [str(g.visible), g.fright, g.fleeing],
		hidden and g.fright == 0.0 and g.fleeing == 0.0)
	# its hours: it's out, grazing
	Game.flags["goat_force"] = 1
	Game.hour = float(today.x) + 0.5
	wl._cull(true)
	await m._wait(0.5)
	m._check("in its hours it's out (shown %s)" % str(g.visible), g.visible)
	g.fleeing = 0.0
	g.hold(5.0)
	m.player.walk([])
	m.player.position = m._open_near(g.position + Vector3(0, 0, 5.0), 3.0)
	m.cam_target = g.position + Vector3(0, 0.3, 0)
	m.cam_dist = 6.0
	await m._wait(0.5)
	var to: Vector3 = m.cam.global_position - g.global_position
	g.rotation.y = atan2(to.x, to.z) + 0.7
	await m._wait(0.3)
	await m._shot("92_goat.png")
	m.cam_dist = 3.4
	await m._wait(0.5)
	await m._shot("92_goat_close.png")
	# it scares easily: she can't walk up to it
	m.player.position = m._open_near(g.position + Vector3(0, 0, 4.0), 2.0)
	var d_nora := Vector2(m.player.position.x - g.position.x, m.player.position.z - g.position.z).length()
	g.hold(0.0)
	await m._wait(0.4)
	m._check("it bolts from her at a walk (%.1f m off, inside %.0f m: fleeing %.1f s)" % [d_nora, float(g.info.get("wary", 0.0)), g.fleeing],
		g.fleeing > 0.0 and d_nora < float(g.info.get("wary", 0.0)))
	# the dog can come up and bark: it takes the most barks of any animal
	m.player.position = m._open_near(g.position + Vector3(0, 0, 20.0), 4.0)
	g.fleeing = 0.0
	await m._wait(0.3)
	var most := 0.0
	for a in wl.animals:
		if a.species != "cashmere_goat":
			most = maxf(most, wl.barks_for(a))
	var hit: int = wl.barked(g.global_position + Vector3(1.5, 0, 0))
	m._check("a bark reaches it (%d) and it takes the most barks of any animal (%.0f, the next %.0f)" % [hit, wl.barks_for(g), most],
		hit >= 1 and wl.barks_for(g) > most)
	g.fright = 0.0
	# its fibre
	var f: Dictionary = wl.fibre_info("cashmere")
	m._check("Cashmere is the Fabled fibre at the top knit floor (%s, floor %d)" % [str(f.get("tier", "")), wl.knit_floor("cashmere")],
		str(f.get("tier", "")) == "fabled" and wl.knit_floor("cashmere") == 5 and str(g.fibre()) == "cashmere")
	# buyers: not before one is combed, even in Act 4
	Game.flags["act1_done"] = true
	Game.act = 4
	var guide: Dictionary = (Game.flags.get("guide", {}) as Dictionary).duplicate(true)
	guide.erase("cashmere_goat")
	Game.flags["guide"] = guide
	var before: bool = SweaterSale.open_tiers().has("fabled")
	guide["cashmere_goat"] = {"seen": Game.day, "caught": 1, "combed": 1}
	Game.flags["guide"] = guide
	var after: bool = SweaterSale.open_tiers().has("fabled")
	m._check("buyers ask for cashmere only once she has combed the goat, in Act 4 (before %s, after %s)" % [str(before), str(after)],
		not before and after)
	_restore(keep)


func _restore(keep: Dictionary) -> void:
	m.wildlife.clear()
	Game.flags = keep["flags"]
	Game.day = keep["day"]
	Game.hour = keep["hour"]
	Game.act = keep["act"]
	Game.time_running = keep["clock"]
	m.player.position = keep["pos"]
	m.cam_dist = keep["cam_dist"]
