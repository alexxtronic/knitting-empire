extends RefCounted
## --only=redflags: three fixes from the review of 2026-12-09 (docs/REVIEW_2026-12-09.md section 1).
## Safe saves: written through a .tmp file and read back, the save before kept as .prev and a day's
## first as .day1; an unreadable save loads its newest readable backup and is kept as .broken; with
## none readable it's a new farm and nothing is overwritten; a missing save never loads a backup.
## Requests: from Act 3, with every new request filled, a local asks again (the least repeated first)
## and it counts. The bed: Sleep until morning greyed before 6 PM, refused there, there at 6 PM and in
## the small hours. Uses its own save file; leaves the game as it found it.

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
