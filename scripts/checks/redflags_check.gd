extends RefCounted
## --only=redflags: three fixes from the review of 2026-12-09 (docs/REVIEW_2026-12-09.md section 1).
## Safe saves: written through a .tmp file and read back, the save before kept as .prev and a day's
## first as .day1; an unreadable save loads its newest readable backup and is kept as .broken; with
## none readable it's a new farm and nothing is overwritten; a missing save never loads a backup.
## Requests: from Act 3, with every new request filled, a local asks again (the least repeated first)
## and it counts. The bed: Sleep until morning greyed before 6 PM, refused there, there at 6 PM and in
## the small hours. A save during a story scene writes the state from just before it (S8), and the
## Esc menu stops the clock (S3); the grid's rectangles filled in one call mark the same cells (R6). Uses its own save file; leaves the game as it found it.

const Furniture = preload("res://scripts/furniture.gd")

var m: Node


func _c(label: String, ok: bool) -> void:
	m._check("redflags: " + label, ok)


func _put(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func run(main_node: Node) -> void:
	m = main_node
	await _saves()
	await _requests()
	await _bed()
	await _scene_save()
	await _pause()
	_grid_fill()


func _saves() -> void:
	var keep_path: String = Game.save_path
	var keep_day: int = Game.day
	var keep_bday: int = m._backup_day
	Game.save_path = "user://redflags_save.json"
	var p := ProjectSettings.globalize_path(Game.save_path)
	for suf in ["", ".prev", ".day1", ".day2", ".day3", ".tmp", ".broken", ".prev.broken", ".day1.broken", ".day2.broken", ".day3.broken"]:
		if FileAccess.file_exists(p + suf):
			DirAccess.remove_absolute(p + suf)
	m._backup_day = -1
	_c("a missing save is a new game (read_save {})", m.read_save().is_empty())
	Game.day = 5
	var ok1: bool = m.write_save(JSON.stringify({"v": 1}))
	var ok2: bool = m.write_save(JSON.stringify({"v": 2}))
	_c("written through a temp file (%s %s), none left over, the one before kept as .prev" % [ok1, ok2],
		ok1 and ok2 and not FileAccess.file_exists(p + ".tmp") and FileAccess.file_exists(p + ".prev")
		and JSON.parse_string(FileAccess.get_file_as_string(p))["v"] == 2.0 and JSON.parse_string(FileAccess.get_file_as_string(p + ".prev"))["v"] == 1.0)
	_c("the day's first save kept the one before as .day1 (v1)", FileAccess.file_exists(p + ".day1") and JSON.parse_string(FileAccess.get_file_as_string(p + ".day1"))["v"] == 1.0)
	Game.day = 6
	m.write_save(JSON.stringify({"v": 3}))
	Game.day = 7
	m.write_save(JSON.stringify({"v": 4}))
	_c("a new day moves the days along (.day1 v3, .day2 v2)", JSON.parse_string(FileAccess.get_file_as_string(p + ".day1"))["v"] == 3.0
		and JSON.parse_string(FileAccess.get_file_as_string(p + ".day2"))["v"] == 2.0)
	var got: Dictionary = m.read_save()
	_c("a good save loads as itself (from '%s')" % str(got.get("from", "-")), str(got.get("from", "-")) == "" and got["data"]["v"] == 4.0)
	_put(p, "{\"v\": 5, half a fil")
	got = m.read_save()
	_c("a torn save loads its .prev (from '%s', v %s), kept as .broken, with a note (\"%s\")" % [str(got.get("from", "-")), str(got.get("data", {}).get("v", "-")), m._load_note.left(60)],
		str(got.get("from", "")) == ".prev" and got["data"]["v"] == 3.0 and FileAccess.file_exists(p + ".broken") and m._load_note != "")
	m._load_note = ""
	_put(p + ".prev", "nonsense")
	got = m.read_save()
	_c("with .prev torn too, the newest day backup (from '%s')" % str(got.get("from", "-")), str(got.get("from", "")) == ".day1")
	for suf in [".day1", ".day2", ".day3"]:
		if FileAccess.file_exists(p + suf):
			_put(p + suf, "x")
	got = m.read_save()
	_c("with nothing readable it's a new farm, every file kept (.broken), and a note", got.is_empty() and FileAccess.file_exists(p + ".day1.broken") and m._load_note != "")
	m._load_note = ""
	_put(p + ".tmp", "")
	var before := FileAccess.get_file_as_string(p)
	var bad: bool = m.write_save("not json")
	_c("a save that can't be read back isn't put in place (%s) and the old file is untouched" % str(bad), not bad and FileAccess.get_file_as_string(p) == before)
	for suf in ["", ".prev", ".day1", ".day2", ".day3", ".tmp", ".broken", ".prev.broken", ".day1.broken", ".day2.broken", ".day3.broken"]:
		if FileAccess.file_exists(p + suf):
			DirAccess.remove_absolute(p + suf)
	Game.save_path = keep_path
	Game.day = keep_day
	m._backup_day = keep_bday
	await m._wait(0.1)


func _requests() -> void:
	var em = m.empire
	var keep: Dictionary = Game.flags.duplicate(true)
	var keep_act: int = Game.act
	var defs: Array = em.request_defs()
	var all_ids: Array = defs.map(func(d): return str(d.get("id", "")))
	Game.set_flag("act1_done")
	Game.flags.erase("request")
	Game.flags["request_day"] = 0
	Game.flags["requests_filled"] = all_ids.duplicate()
	Game.flags.erase("request_repeats")
	for d in defs:
		Game.add_friendship(str(d["who"]), 1000)
	Game.act = 2
	_c("in Act 2 with every request filled, nobody asks (due %s)" % str(em.due().get("id", "-")), em.due().is_empty())
	Game.act = 3
	var d1: Dictionary = em.due()
	_c("in Act 3 a local asks again for one she filled (%s)" % str(d1.get("id", "-")), not d1.is_empty() and all_ids.has(str(d1.get("id", ""))))
	# fill it as the game does: asked, the sweater made, handed over
	var before: int = em.requests_done()
	var v = m._villager(str(d1["who"]))
	em.ask(v)
	var r: Dictionary = em.request()
	if r.has("fibre"):
		r["made"] = 5
		Game.flags["request"] = r
	else:
		Game.add_sweater(5, "")
	var gave: bool = em.give(v)
	_c("given through give() (%s), the repeat is counted apart (%s)" % [gave, str(Game.flags.get("request_repeats"))],
		gave and int((Game.flags.get("request_repeats", {}) as Dictionary).get(str(d1["id"]), 0)) == 1 and (em.filled() as Array).count(str(d1["id"])) == 1)
	Game.flags["request_day"] = 0
	var d2: Dictionary = em.due()
	_c("the next repeat goes round to another (%s after %s), and it counts (%d -> %d)" % [str(d2.get("id", "-")), str(d1.get("id")), before, em.requests_done()],
		not d2.is_empty() and str(d2.get("id")) != str(d1.get("id")) and em.requests_done() == before + 1)

	Game.flags = keep
	Game.act = keep_act


func _bed() -> void:
	var keep_hour: float = Game.hour
	var keep_day: int = Game.day
	var bed = null
	for f in m.furniture:
		if is_instance_valid(f) and f is Furniture and f.item_id == "bed":
			bed = f
			break
	_c("there is a bed", bed != null)
	if bed == null:
		return
	var row := func() -> Dictionary:
		for r in m._actions_for(bed):
			if str(r.get("id", "")) == "sleep":
				return r
		return {}
	Game.flags.erase("stayed_up")
	Game.hour = 14.0
	var r14: Dictionary = row.call()
	_c("at 2 PM Sleep until morning is greyed with its hour (\"%s\")" % str(r14.get("label", "")), not r14.is_empty() and r14["enabled"] == false and "6 PM" in str(r14["label"]))
	m._perform(bed, "sleep")
	await m._wait(0.3)
	_c("and choosing it anyway doesn't turn the day (day %d)" % Game.day, Game.day == keep_day and not m.sleeping)
	var nap: bool = m._actions_for(bed).any(func(r): return str(r.get("id", "")) == "nap" and r.get("enabled", true) == true)
	_c("a nap is there all day", nap)
	Game.hour = 18.0
	_c("at 6 PM it's open", row.call().get("enabled", false) == true)
	Game.hour = 2.0
	_c("in the small hours it's open", row.call().get("enabled", false) == true)
	Game.hour = keep_hour


## S8: a save while a story scene plays writes what was true just before it started, so a reload plays
## it again without its gifts given twice; the autosave waits for the scene's end.
func _scene_save() -> void:
	var keep_path: String = Game.save_path
	Game.save_path = "user://redflags_scene.json"
	var p := ProjectSettings.globalize_path(Game.save_path)
	Game.flags.erase("redflags_mid")
	var coins0: int = Game.coins
	m.story.playing = "redflags_scene"
	m.story.scene_started.emit("redflags_scene")
	Game.set_flag("redflags_mid", 1) # what a scene's @flag would do
	Game.coins += 40 # and a gift
	m._save_game()
	var text := FileAccess.get_file_as_string(p)
	var d = JSON.parse_string(text)
	var mid_ok: bool = d is Dictionary and not (d.get("flags", {}) as Dictionary).has("redflags_mid") and int(d.get("coins", -1)) == coins0
	m.story.playing = ""
	m.story.scene_finished.emit("redflags_scene")
	m._save_game()
	var d2 = JSON.parse_string(FileAccess.get_file_as_string(p))
	var after_ok: bool = d2 is Dictionary and (d2.get("flags", {}) as Dictionary).has("redflags_mid") and int(d2.get("coins", -1)) == coins0 + 40
	_c("a save mid-scene keeps the state from before it (no scene flag, coins %d), and after it the scene's" % coins0, mid_ok and after_ok)
	Game.flags.erase("redflags_mid")
	Game.coins = coins0
	for suf in ["", ".prev", ".day1", ".tmp"]:
		if FileAccess.file_exists(p + suf):
			DirAccess.remove_absolute(p + suf)
	Game.save_path = keep_path


## S3: the Esc menu (and Settings) stop the clock; closed, it runs again.
func _pause() -> void:
	var keep_run: bool = Game.time_running
	var keep_fast: bool = Game.fast_clock
	Game.time_running = true
	Game.fast_clock = true
	Game.hour = 10.0
	m.hud.toggle_game_menu()
	await m._wait(0.6)
	var h0: float = Game.hour
	await m._wait(1.0)
	var held: bool = Game.paused and absf(Game.hour - h0) < 0.0001
	m.hud.game_menu.visible = false
	m.hud.settings_panel.visible = true
	await m._wait(0.6)
	var held2: bool = Game.paused
	m.hud.settings_panel.visible = false
	await m._wait(0.3)
	var h1: float = Game.hour
	await m._wait(1.0)
	var runs: bool = not Game.paused and Game.hour > h1 + 0.01
	_c("the Esc menu and Settings stop the clock (%.4f -> %.4f, paused %s %s) and it runs again when they shut (%.3f -> %.3f)" % [h0, Game.hour, held, held2, h1, Game.hour], held and held2 and runs)
	Game.time_running = keep_run
	Game.fast_clock = keep_fast


## R6: main._fill_rect() marks exactly the cells the old cell-by-cell loop did (centre in the rect),
## for rects on and off the cell lines, at the grid's edges and past them, and its time against the loop.
func _grid_fill() -> void:
	var real: AStarGrid2D = m.astar
	var a := AStarGrid2D.new()
	a.region = real.region
	a.cell_size = real.cell_size
	a.update()
	var b := AStarGrid2D.new()
	b.region = real.region
	b.cell_size = real.cell_size
	b.update()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1211
	var rects: Array = [Rect2(-160.0, -148.0, 424.0, 210.0), Rect2(-170.0, -150.0, 30.0, 20.0), Rect2(250.0, 50.0, 40.0, 40.0), Rect2(10.0, 10.0, 0.5, 0.5), Rect2(10.25, 10.25, 0.5, 0.5), Rect2(3.0, 3.0, 0.0, 2.0)]
	for i in 60:
		rects.append(Rect2(rng.randf_range(-170.0, 260.0), rng.randf_range(-150.0, 60.0), rng.randf_range(0.05, 30.0), rng.randf_range(0.05, 30.0)))
	var t_loop := 0
	var t_fill := 0
	for i in rects.size():
		var r: Rect2 = rects[i]
		var solid := i % 2 == 0
		var t0 := Time.get_ticks_usec()
		var c0: Vector2i = m._cell(Vector3(r.position.x, 0, r.position.y))
		var c1: Vector2i = m._cell(Vector3(r.end.x, 0, r.end.y))
		for x in range(c0.x, c1.x + 1):
			for y in range(c0.y, c1.y + 1):
				var id := Vector2i(x, y)
				if not a.is_in_boundsv(id):
					continue
				var cc: Vector3 = m._cell_center(id)
				if r.has_point(Vector2(cc.x, cc.z)):
					a.set_point_solid(id, solid)
		t_loop += Time.get_ticks_usec() - t0
		m.astar = b
		t0 = Time.get_ticks_usec()
		m._fill_rect(r, solid)
		t_fill += Time.get_ticks_usec() - t0
		m.astar = real
	var diff := 0
	for x in range(a.region.position.x, a.region.end.x):
		for y in range(a.region.position.y, a.region.end.y):
			if a.is_point_solid(Vector2i(x, y)) != b.is_point_solid(Vector2i(x, y)):
				diff += 1
	_c("the grid's rectangles in one call mark the same cells as cell by cell (%d rects, %d cells differ; %.1f ms against %.1f ms)" % [rects.size(), diff, t_fill / 1000.0, t_loop / 1000.0], diff == 0 and m.astar == real)
