extends RefCounted
## --only=weather: the weather and winter (weather.gd; Alex, 2026-11-30). The same day and hour give
## the same weather; about a third of autumn days have a wet spell and it's never snow; winter's are
## never rain. With the weather running, a wet hour brings rain and a dry one clears it; a held
## weather stays; nothing changes during Act 1's guided part. Act 2 is winter whatever the day: snow
## lies (the shaders' snow_cover goes to 1), the world's outdoor meshes take the overlay and nothing
## indoors does, a wet hour snows with flakes falling and the sky greyed, and she'd be colder. Back
## in Act 1 the snow goes and the overlay comes off. Saves 87_weather_rain.png, 87_winter_farm.png,
## 87_winter_town.png, 87_winter_indoors.png, 87_winter_night.png and 87_winter_snowfall.png, and
## prints the frame time with and without the snow. Leaves the game as it found it.

const Weather = preload("res://scripts/weather.gd")
const Interiors = preload("res://scripts/interiors.gd")


func _ms(m: Node, frames := 90) -> float:
	var t := []
	for i in frames:
		await m.get_tree().process_frame
		t.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	t.sort()
	return float(t[t.size() / 2])


func run(m: Node) -> void:
	var w = m.weather
	var keep := {"flags": Game.flags.duplicate(true), "day": Game.day, "hour": Game.hour, "act": Game.act, "on": Weather.on, "clock": Game.time_running,
		"pos": m.player.position, "cd": m.cam_dist, "rain": m.rain}
	m.hud.hide_dialogue()
	m.hud.tip_panel.visible = false
	Game.time_running = false
	# --- the roll
	var same := true
	var wet_days := 0
	var snow_in_autumn := 0
	var rain_in_winter := 0
	for d in range(1, 201):
		same = same and str(Weather.spells(d, "Autumn")) == str(Weather.spells(d, "Autumn"))
		if not Weather.spells(d, "Autumn").is_empty():
			wet_days += 1
		for h in range(0, 24):
			if Weather.at(d, float(h) + 0.5, "Autumn") == "snow":
				snow_in_autumn += 1
			if Weather.at(d, float(h) + 0.5, "Winter") == "rain":
				rain_in_winter += 1
	m._check("weather: the same day gives the same weather; %d of 200 autumn days have a wet spell; no snow in autumn (%d) and no rain in winter (%d)" % [wet_days, snow_in_autumn, rain_in_winter],
		same and wet_days > 35 and wet_days < 90 and snow_in_autumn == 0 and rain_in_winter == 0)
	# a wet day and hour, and a dry hour the same day
	var wet_day := 1
	while Weather.spells(wet_day, "Autumn").is_empty():
		wet_day += 1
	var sp: Array = Weather.spells(wet_day, "Autumn")[0]
	var wet_hour := (float(sp[0]) + float(sp[1])) * 0.5
	var dry_hour := maxf(0.2, float(sp[0]) - 1.0)
	if Weather.at(wet_day, dry_hour, "Autumn") != "clear":
		dry_hour = 0.2
	# --- it runs by itself after the guided opening, not during it
	Game.act = 1
	Game.day = wet_day
	Game.hour = wet_hour
	Game.set_flag("weather", "clear")
	Game.flags.erase("act1_done")
	Weather.on = true
	w.hold = ""
	w._t = 0.0
	await m._wait(1.3)
	var guided := str(Game.flag("weather"))
	Game.flags["act1_done"] = true
	w._t = 0.0
	await m._wait(1.3)
	var rains := str(Game.flag("weather"))
	await m._wait(2.5)
	var wet: float = m.rain
	var bed = null
	for pl in m.plots:
		if is_instance_valid(pl) and pl.crop == "":
			bed = pl
			break
	var watered := false
	if bed:
		bed.crop = "turnip"
		bed.watered = false
		w._t = 0.0
		await m._wait(1.2)
		watered = bed.watered
		bed.watered = false
		bed.crop = ""
	m._check("weather: rain waters a planted bed for her (%s)" % watered, bed == null or watered)
	m.cam_target = m.player.position
	m.cam_dist = 14.0
	await m._wait(0.6)
	await m._shot("87_weather_rain.png")
	# no drops fall indoors (Alex, 2026-12-05): not in her house even close up, nor in a walk-in shop
	var p0: Vector3 = m.player.position
	var pc: Vector2 = m.pen_rect.get_center()
	m.player.position = Vector3(pc.x, 0.0, pc.y)
	m.cam_target = m.player.position
	await m._wait(0.4)
	var out_drops: bool = m.rain_fx.emitting
	var room_c: Vector2 = m.interior_rect().get_center()
	var drops_in := {}
	var spots := {"house": Vector3(room_c.x, 0.0, room_c.y)}
	for sid in Interiors.shops:
		var sh = Interiors.shops[sid]
		if is_instance_valid(sh.node) and sh.node.visible:
			var rc: Rect2 = sh.room
			spots["shop " + str(sid)] = sh.node.global_transform * Vector3(rc.get_center().x, 0.0, rc.get_center().y)
			break
	var cam0: float = m.cam_dist
	for k in spots:
		m.player.position = spots[k]
		m.cam_target = spots[k]
		m.cam_dist = 3.0
		await m._wait(0.4)
		drops_in[k] = m.rain_fx.emitting or m.rain_splash.emitting
	m.cam_dist = cam0
	m.player.position = p0
	m.cam_target = m.player.position
	await m._wait(0.4)
	m._check("weather: raining, drops fall outside (%s) and none indoors (%s)" % [out_drops, str(drops_in)],
		out_drops and not drops_in.values().any(func(b): return b))
	Game.hour = dry_hour
	w._t = 0.0
	await m._wait(1.3)
	var clears := str(Game.flag("weather"))
	m._check("weather: during Act 1's guided part it leaves the sky alone (%s); after it a wet hour rains (%s, rain %.2f) and a dry one clears (%s)" % [guided, rains, wet, clears],
		guided == "clear" and rains == "rain" and wet > 0.5 and clears == "clear")
	Game.hour = wet_hour
	w.hold = "clear"
	w._t = 0.0
	await m._wait(1.3)
	m._check("weather: held clear, it stays clear through a wet hour (%s)" % str(Game.flag("weather")), str(Game.flag("weather")) == "clear")
	w.hold = ""
	# --- winter: Act 2
	Game.hour = 11.0
	m.player.position = Vector3(8.0, 0, 12.0) # out of doors
	var warm_autumn: float = m.warmth_target()
	Game.act = 2
	var season := Game.season_name()
	w.snap()
	w.tag()
	await m._wait(0.5)
	var cover: float = w.cover
	var tagged: int = w.snowed()
	var indoor_snow := 0
	for f in m.furniture:
		if is_instance_valid(f) and m.interior_rect().has_point(Vector2(f.global_position.x, f.global_position.z)):
			for g in f.find_children("*", "GeometryInstance3D", true, false):
				if g.has_meta("snowed"):
					indoor_snow += 1
	var skinned_snow := 0
	for mi in m.player.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta("snowed"):
			skinned_snow += 1
	var warm_winter: float = m.warmth_target()
	var parts: Dictionary = w.breakdown()
	var keys: Array = parts.keys()
	keys.sort_custom(func(a, b): return int(parts[a]) > int(parts[b]))
	print("WEATHER overlay on: ", ", ".join(keys.slice(0, 14).map(func(k): return "%s %d" % [k, int(parts[k])])))
	m._check("winter: Act 2 is %s whatever the day; snow lies (cover %.2f), %d outdoor meshes wear it, none of her indoor furniture (%d) and nothing on her (%d); she'd be colder out of doors (%.0f against %.0f)" % [season, cover, tagged, indoor_snow, skinned_snow, warm_winter, warm_autumn],
		season == "Winter" and cover > 0.99 and tagged > 20 and indoor_snow == 0 and skinned_snow == 0 and warm_winter < warm_autumn - 10.0)
	m.player.position = Vector3(8.0, 0, 12.0)
	m.cam_target = m.player.position
	m.cam_dist = 16.0
	await m._wait(1.5)
	await m._shot("87_winter_farm.png")
	# the snow's own housekeeping: the full gather (now and then) and the look at who's near (every 2.5 s)
	w._gather_t = 0.0
	var t0 := Time.get_ticks_usec()
	w.tag()
	var gather_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	w.tag()
	var look_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	print("WEATHER housekeeping at the farm: gathering %d candidates %.1f ms, a look at who's near %.2f ms" % [w._candidates.size(), gather_ms, look_ms])
	# a snowed thing carried indoors loses its snow at the next gather
	var carried: Node3D = null
	for f in m.furniture:
		if is_instance_valid(f) and f.find_children("*", "GeometryInstance3D", true, false).any(func(g): return g.has_meta("snowed")):
			carried = f
			break
	if carried != null:
		var was_at: Vector3 = carried.position
		carried.position = Vector3(4.0, 0, 3.0) # inside her house
		w._gather_t = 0.0
		w.tag()
		var still := 0
		for g in carried.find_children("*", "GeometryInstance3D", true, false):
			if g.has_meta("snowed") or (g as GeometryInstance3D).material_overlay != null:
				still += 1
		m._check("winter: a snowy piece carried indoors (%s) loses its snow (%d meshes still white)" % [str(carried.item_id), still], still == 0)
		carried.position = was_at
		w._gather_t = 0.0
		w.tag()
	else:
		print("WEATHER no snowed outdoor furniture to carry in")
	# what the snow costs: the same view with it and without, back to back, twice
	var times := []
	for i in 2:
		var with_ms: float = await _ms(m)
		w.hold_cover = 0.0
		w.snap()
		w.untag()
		await m._wait(0.4)
		var without_ms: float = await _ms(m)
		w.hold_cover = -1.0
		w.snap()
		w.tag()
		await m._wait(0.4)
		w.untag()
		w._tag_t = 99.0
		await m._wait(0.4)
		var bare_ms: float = await _ms(m)
		w.tag()
		await m._wait(0.4)
		times.append("%.1f ms with snow, %.1f ms without, %.1f ms with snow but no overlay (%d meshes)" % [with_ms, without_ms, bare_ms, w.snowed()])
	print("WEATHER frame time at the farm (graphics level %d): %s" % [int(m.gfx), "; ".join(times)])
	# indoors, looking out
	m.player.position = Vector3(4.0, 0, 3.0)
	m.cam_target = m.player.position
	m.cam_dist = 9.0
	await m._wait(1.5)
	await m._shot("87_winter_indoors.png")
	# the town
	var town_at := Vector3(46.0, 0, -5.0)
	m.player.position = town_at
	m.cam_target = town_at
	m.cam_dist = 22.0
	await m._wait(2.0)
	w.tag()
	await m._wait(0.5)
	await m._shot("87_winter_town.png")
	# a bush close up: frost, not a lid of white paper (Alex, 2026-12-05)
	var bush_at := Vector3.INF
	for mmi in m.nature.find_children("*", "MultiMeshInstance3D", true, false):
		var nm := str(mmi.name).to_lower()
		if ("bush" in nm or "hedge" in nm) and mmi.visible and mmi.multimesh != null:
			var home: Vector3 = keep["pos"]
			for i in mmi.multimesh.instance_count:
				var xf: Transform3D = mmi.multimesh.get_instance_transform(i)
				if xf.basis.get_scale().x < 0.05: # cut or cleared
					continue
				var p: Vector3 = mmi.global_transform * xf.origin
				if bush_at == Vector3.INF or p.distance_to(home) < bush_at.distance_to(home):
					bush_at = p
	if bush_at != Vector3.INF:
		# she stands between the camera and the bush, so the bush is never in the way and never fades
		m.player.position = bush_at + Vector3(sin(m.cam_yaw), 0, cos(m.cam_yaw)) * 2.5
		m.cam_glide = {"pos": bush_at + Vector3(0, 0.6, 0), "dist": 4.5, "pitch": 30.0}
		await m._wait(2.5)
		w._gather_t = 0.0
		w.tag()
		await m._wait(0.5)
		await m._shot("87_winter_bush.png")
		var g: GeometryInstance3D = null
		for mmi in m.nature.find_children("*", "MultiMeshInstance3D", true, false):
			if ("bush" in str(mmi.name).to_lower()) and mmi.material_overlay != null:
				g = mmi
				break
		m._check("weather: a bush with leaf cards wears no overlay (its leaves are frosted through their materials)", g == null)
		# the leaf cards wear their own frost, never an overlay over their whole card
		var leafy := 0
		var cardsheets := 0
		for mmi in m.nature.find_children("*", "MultiMeshInstance3D", true, false):
			if "bush" in str(mmi.name).to_lower() and mmi.multimesh != null and mmi.multimesh.mesh != null and mmi.has_meta("leafy"):
				for si in mmi.multimesh.mesh.get_surface_count():
					var bm := mmi.multimesh.mesh.surface_get_material(si) as BaseMaterial3D
					if bm != null and bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
						leafy += 1
						if bm.next_pass == null or mmi.material_overlay != null:
							cardsheets += 1
		m._check("weather: bush leaf cards (%d surfaces) are frosted through their own cut-out, no overlay sheets (%d wrong)" % [leafy, cardsheets], leafy > 0 and cardsheets == 0)
		# a maple crown close up
		var maple_at := Vector3.INF
		for mmi in m.get_tree().root.find_children("*", "MultiMeshInstance3D", true, false):
			if "maple_autumn" in str(mmi.name).to_lower() and mmi.multimesh != null and mmi.multimesh.instance_count > 0:
				maple_at = mmi.global_transform * mmi.multimesh.get_instance_transform(0).origin
				break
		if maple_at != Vector3.INF:
			m.player.position = maple_at + Vector3(sin(m.cam_yaw), 0, cos(m.cam_yaw)) * 18.0
			m.cam_glide = {"pos": maple_at + Vector3(0, 3.8, 0), "dist": 15.0, "pitch": 22.0}
			await m._wait(2.5)
			await m._shot("87_winter_maple.png")
		m.cam_glide = {}
		m.cam_pitch = m.CAM_PITCH
		m.player.position = town_at
		m.cam_target = town_at
		m.cam_dist = 22.0
	w._gather_t = 0.0
	t0 = Time.get_ticks_usec()
	w.tag()
	print("WEATHER housekeeping in town: gathering %d candidates %.1f ms" % [w._candidates.size(), float(Time.get_ticks_usec() - t0) / 1000.0])
	# a wet hour snows
	var wd := 1
	while Weather.spells(wd, "Winter").is_empty():
		wd += 1
	var ws: Array = Weather.spells(wd, "Winter")[0]
	Game.day = wd
	Game.hour = (float(ws[0]) + float(ws[1])) * 0.5
	w._t = 0.0
	await m._wait(1.3)
	var snows := str(Game.flag("weather"))
	await m._wait(3.0)
	m._check("winter: a wet hour snows (%s): flakes fall (snowfall %.2f, emitting %s) and it isn't raining (rain %.2f)" % [snows, w.snowfall, w._flakes.emitting, m.rain],
		snows == "snow" and w.snowfall > 0.9 and w._flakes.emitting and m.rain < 0.05)
	await m._shot("87_winter_snowfall.png")
	w.hold = "clear"
	Game.hour = 22.5
	await m._wait(2.5)
	await m._shot("87_winter_night.png")
	w.hold = ""
	# --- and gone again
	Game.act = 1
	Game.day = 3
	Game.hour = 11.0
	Game.set_flag("weather", "clear")
	w.snap()
	await m._wait(0.6)
	m._check("winter: back in Act 1's autumn (%s) the snow has gone (cover %.2f) and the overlay is off (%d meshes)" % [Game.season_name(), w.cover, w.snowed()],
		Game.season_name() == "Autumn" and w.cover < 0.01 and w.snowed() == 0)
	# as it was
	Game.flags = keep["flags"]
	Game.day = keep["day"]
	Game.hour = keep["hour"]
	Game.act = keep["act"]
	Weather.on = keep["on"]
	Game.time_running = keep["clock"]
	m.player.position = keep["pos"]
	m.cam_dist = keep["cd"]
	m.cam_target = m.player.position
	m.rain = keep["rain"]
	w.snap()
