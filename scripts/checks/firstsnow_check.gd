extends RefCounted
## --only=firstsnow: Act 2's first snow and the café (scripts/first_snow.gd, data/first_snow.json,
## data/scenes/first_snow.scene; docs/TOWN_REVIVAL.md part 4).

const Interiors = preload("res://scripts/interiors.gd")
const Weather = preload("res://scripts/weather.gd")
const Saga2 = preload("res://scripts/saga2.gd")
const Hamlets = preload("res://scripts/hamlets.gd")
const Sweaters = preload("res://scripts/sweaters.gd")
const Story = preload("res://scripts/story.gd")

var m
var fs


func _c(label: String, ok: bool) -> void:
	m._check("firstsnow: " + label, ok)


func _until_free(limit: float) -> bool:
	var t := 0.0
	while m.story.is_playing() and t < limit:
		await m._wait(0.1)
		t += 0.1
	return not m.story.is_playing()


func _in_cafe(v) -> bool:
	return Interiors.inside_of(Vector3(v.position.x, 0.0, v.position.z)) == "cafe"


func _all_in(ids: Array, limit: float) -> bool:
	var t := 0.0
	while t < limit:
		var ok := true
		for id in ids:
			var rec: Variant = fs.recs.get(id)
			ok = ok and rec != null and str(rec["state"]) == "there"
		if ok:
			return true
		await m._wait(0.25)
		t += 0.25
	return false


func run(main_node: Node) -> void:
	m = main_node
	fs = m.first_snow
	var keep := {"flags": Game.flags.duplicate(true), "day": Game.day, "hour": Game.hour, "coins": Game.coins, "clock": Game.time_running,
		"act": Game.act, "pos": m.player.position, "sw": Game.sweaters.duplicate(), "swt": Game.sweater_tiers.duplicate(),
		"swd": Game.sweater_designs.duplicate(), "swf": Game.sweater_fibres.duplicate(), "line": m.story.auto_line, "auto": m.story.auto,
		"weather_on": Weather.on, "spirit_on": Hamlets.WinterSpirit.on, "saga": Saga2.on}
	var hiders: Array = (fs.cfg.get("hiders", []) as Array).duplicate()
	var homes := {}
	for id in hiders:
		var v = m._villager(str(id))
		if v != null:
			homes[str(id)] = {"home": v.home, "roam": v.roam, "rest": v.rest_yaw}
	Game.time_running = false
	Game.hour = 10.0
	m.hud.hide_dialogue()
	m.story.auto = true
	m.story.auto_line = 0.01
	for k in Game.flags.keys():
		if str(k).begins_with("first_snow") or str(k).begins_with("cafe_rescued_") or str(k) in ["winter_storm_seen", "winter_asked", "tf_off", "npc_sweaters", "seen_first_snow", "winter_quest", "weather"]:
			Game.flags.erase(k)
	Game.set_flag("act1_done")
	Game.act = 2
	Game.set_flag("npc_sweaters", {})
	Game.sweaters = []
	Game.sweater_tiers = []
	Game.sweater_designs = []
	Game.sweater_fibres = []
	Game.inv["sweater"] = 0
	_c("the module is on for this check and its scene reads", fs != null and fs.on and Story.has_scene("first_snow") \
		and Story.validate().filter(func(e): return "first_snow.scene" in str(e)).is_empty())
	var errs: Array = Story.validate().filter(func(e): return "first_snow.scene" in str(e))
	if not errs.is_empty():
		print("FIRSTSNOW scene problems: ", errs)

	# --- no snow before it (at 7:30, before the cutscene's hours, on a day the season's script makes snowy)
	Game.hour = 7.5
	var snowy := -1
	for d in range(1, 400):
		if Weather.at(d, 7.5, "Winter") == "snow":
			snowy = d
			break
	if snowy > 0:
		Game.day = snowy
	_c("found a snowy day for the script to try (day %d)" % snowy, snowy > 0)
	m.weather.snap()
	_c("Act 2 in winter, nothing yet: no snow lies (cover %.2f) and the weather waits" % m.weather.cover, Game.season_name() == "Winter" and m.weather.first_snow_waits() and m.weather.cover < 0.001)
	Weather.on = true
	Game.flags.erase("weather")
	await m._wait(1.6)
	_c("the season's script gives no snow (weather %s, cover %.2f, flakes %.2f)" % [str(Game.flag("weather", "clear")), m.weather.cover, m.weather.snowfall], str(Game.flag("weather", "clear")) != "snow" and m.weather.cover < 0.001)
	Weather.on = false
	Game.hour = 10.0
	# the Spirit's own first-storm trigger waits for it
	Hamlets.WinterSpirit.on = true
	Game.hour = 7.5
	Game.set_flag("weather", "snow")
	await m._wait(1.6)
	_c("the Spirit's first storm waits for the cutscene (winter_storm_seen unset: %s)" % [str(Game.flags.has("winter_storm_seen"))], not Game.flags.has("winter_storm_seen"))
	Hamlets.WinterSpirit.on = false
	Game.flags.erase("weather")
	Game.hour = 10.0

	# --- the trigger
	Saga2.on = true
	_c("with saga2 on, not before a2_morning has played", not fs._can_start())
	Game.set_flag("seen_a2_morning")
	_c("after a2_morning, 10:00: it can start", fs._can_start())
	Game.hour = 8.0
	var early: bool = fs._can_start()
	Game.hour = 17.0
	var late: bool = fs._can_start()
	Game.hour = 10.0
	_c("not at 8:00 (%s) or 17:00 (%s)" % [early, late], not early and not late)
	Game.act = 1
	var a1: bool = fs._can_start()
	Game.act = 3
	var a3: bool = fs._can_start()
	Game.act = 2
	_c("only in Act 2", not a1 and not a3)
	var keep_day := Game.day
	Game.act = 1
	Game.day = 40 # a long Act 1 into the calendar's winter
	var w1: bool = Game.season_name() == "Winter" and m.weather.first_snow_waits()
	Game.day = keep_day
	Game.act = 2
	_c("a long Act 1 in the calendar's winter waits for the first snow too (no snow on the town before it)", w1)
	Saga2.on = false

	# --- run it: Rebecca is already in her sweater, Barbara and Lars are never in
	# (nobody is warm yet: Rebecca has no fitted sweater, so she must hide and be released by a plain sale below)
	# sweaters sold in Act 1 don't keep anyone out: Wren (fitted) and Giorgio bought one weeks ago
	Game.flags["npc_sweaters"] = {"wren": "flock"}
	Game.flags["npc_sweater_info"] = {"wren": {"design": "flock"}, "giorgio": {"design": "flock"}}
	Game.flags["npc_sweater_day"] = {"wren": Game.day - 20, "giorgio": Game.day - 12}
	var want: Array = hiders.duplicate()
	m.player.position = Vector3(30.0, 0.0, 2.0)
	var dummies: Array = []
	var all_seats: Array = Interiors.read_spots("cafe").filter(func(r): return r.kind == "seat" and not r.upstairs)
	var free_n := 4
	for i in range(free_n, all_seats.size()):
		var dn := Node3D.new()
		m.add_child(dn)
		all_seats[i].occupant = dn
		dummies.append([all_seats[i], dn])
	_c("the café has seats to spare (%d reading seats downstairs, %d left free for them)" % [all_seats.size(), mini(free_n, all_seats.size())], all_seats.size() >= 4)
	var vwren = m._villager("wren")
	m.story.pause_on = "Is that snow"
	fs._t = 0.0
	var t := 0.0
	while not m.story.is_playing() and t < 4.0:
		await m._wait(0.1)
		t += 0.1
	_c("the cutscene plays by itself on a free morning (%s)" % m.story.playing, m.story.playing == "first_snow")
	var hid: Array = fs.hiding_ids()
	hid.sort()
	var want_sorted: Array = want.duplicate()
	want_sorted.sort()
	_c("every listed hider, Rebecca too, and Wren and Giorgio with their Act 1 sweaters, but never Barbara or Lars, hides: %s" % [str(hid)], hid == want_sorted and hid.has("wren") and hid.has("giorgio") and not hid.has("barbara") and not hid.has("lars"))
	_c("tf_off holds the townsfolk home, first_snow_hiding is set", Game.flag("tf_off") == true and Game.flag("first_snow_hiding") == true)
	var held_ok := true
	for id in hid:
		held_ok = held_ok and fs.holds(str(id)) and m.events.holds(str(id))
	_c("holds() is true for each, and town_events.holds() answers it", held_ok and not fs.holds("barbara") and fs.holds("rebecca"))
	t = 0.0
	while not m.story.holding and t < 20.0:
		await m._wait(0.1)
		t += 0.1
	_c("snow starts in the scene (first_snow_seen set: %s, weather %s)" % [str(Game.flag("first_snow_seen")), str(Game.flag("weather", ""))], Game.flag("first_snow_seen") == true and str(Game.flag("weather", "")) == "snow")
	await m._wait(5.5)
	_c("snow begins to lie on the square (cover %.2f)" % m.weather.cover, m.weather.cover > 0.2)
	await m._shot("99_firstsnow_square.png")
	m.story.holding = false
	_c("the scene ends", await _until_free(60.0))
	await m._wait(0.6)

	# --- in the café, seated or standing, out of everyone else's way
	_c("all of them reach the café and settle", await _all_in(hid, 60.0))
	var inside := true
	var seated := 0
	var spots := {}
	for id in hid:
		var v = m._villager(str(id))
		inside = inside and v != null and _in_cafe(v)
		if v != null and v.anim_override == "SitIdle":
			seated += 1
	_c("every hider is inside the café room (%d sit on reading seats)" % seated, inside)
	var seats_ok := true
	for id in hid:
		var rec: Dictionary = fs.recs[id]
		if rec["seat"] != null:
			seats_ok = seats_ok and rec["seat"].occupant == rec["v"]
			spots["s" + str(rec["seat"].get_instance_id())] = true
	_c("a seated hider marks the seat's occupant, no two on one seat", seats_ok and spots.size() == seated)
	var stand_ok := true
	var stood: Array = []
	for id in hid:
		var rec: Dictionary = fs.recs[id]
		if rec["seat"] == null:
			var p: Vector3 = (rec["v"] as Node3D).position
			for q in stood:
				if Vector2(p.x - q.x, p.z - q.z).length() < 0.6:
					stand_ok = false
			stood.append(p)
	var stand_in := true
	for q in stood:
		stand_in = stand_in and Interiors.inside_of(Vector3(q.x, 0.0, q.z)) == "cafe" and m._walkable(m._cell(q))
	_c("those who stand don't stand on each other (%d standing) and stand on open cells inside" % stood.size(), stand_ok and stand_in and stood.size() >= 2)
	for pair in dummies:
		pair[0].occupant = null
		pair[1].queue_free()
	# overnight: bedtime, a coffee, a party leave them be
	Game.hour = 23.5
	m.suburb.update()
	var left_alone := true
	for id in hid:
		var v = m._villager(str(id))
		left_alone = left_alone and not m.suburb.sleepers.has(str(id)) and not m.suburb._free_to_go(str(id), v) \
			and not m.cafe_visits.can_visit(str(id)) and not m.events._free_to_come(str(id), v)
	await m._wait(1.2)
	var still_in := true
	for id in hid:
		still_in = still_in and _in_cafe(m._villager(str(id)))
	_c("at bedtime nobody goes to Bretton Oaks, takes a coffee seat or joins a party; they stay in the café", left_alone and still_in)
	Game.hour = 10.0
	# Barbara and Lars are not held, Rebecca stays out
	_c("Barbara and Lars are free (not held)", not m.events.holds("barbara") and not m.events.holds("lars"))

	# --- the Objectives list
	var o: Array = fs._objectives()
	_c("the Objectives main line counts them: %s" % [str(o[0]["text"]) if not o.is_empty() else "none"],
		o.size() == 1 and o[0]["kind"] == "main" and "0 of %d" % hid.size() in str(o[0]["text"]) and m.extra_objectives[0] == fs._objectives)

	# --- Nora in the café, to look at it
	var shop = Interiors.shops["cafe"]
	m.player.position = (shop.node as Node3D).global_transform * Vector3(0.0, 0.0, 1.6)
	m.player.position.y = 0.0
	m.cam_target = m.player.position
	await m._wait(1.0)
	await m._shot("99_firstsnow_cafe.png")

	# --- the rows: greyed with no sweater, live with one
	var v1 = m._villager(str(hid[0]))
	var rows: Array = m._villager_actions(v1).filter(func(r): return str(r.get("id", "")) == "fs_give")
	_c("with no sweater the give row is greyed and says why: %s" % [str(rows[0]["label"]) if not rows.is_empty() else "missing"],
		rows.size() == 1 and rows[0]["enabled"] == false and "knit one" in str(rows[0]["label"]))
	var designs: Array = ["oatmeal_stripe"]
	for k in 8:
		Game.add_sweater(2 + (k % 2), "", "common")
	Game.inv["sweater"] = Game.sweaters.size()
	await m._wait(0.2)
	var idx: int = fs.plainest()
	var price: int = fs.price_of(idx)
	var fair: int = m.sale.fair(int(Game.sweaters[idx]), Game.tier_of(idx))
	rows = m._villager_actions(v1).filter(func(r): return str(r.get("id", "")) == "fs_give")
	_c("with sweaters the row is live and names the fair price %dc: %s" % [fair, str(rows[0]["label"]) if not rows.is_empty() else "missing"],
		rows.size() == 1 and rows[0]["enabled"] == true and price == fair and ("%dc" % fair) in str(rows[0]["label"]))
	var coins0: int = Game.coins
	var n0: int = Game.sweaters.size()
	var id1 := str(v1.vid)
	m._villager_action(v1, "fs_give")
	await m._wait(0.3)
	var sold: Dictionary = Game.flag("npc_sweaters", {})
	_c("giving: coins +%dc (%d), a sweater gone (%d -> %d), npc_sweaters has them (%s), cafe_rescued flag set" % [price, Game.coins - coins0, n0, Game.sweaters.size(), str(sold.has(id1))],
		Game.coins - coins0 == price and Game.sweaters.size() == n0 - 1 and (sold.has(id1) or not Sweaters.fits(id1)) and Game.flag("cafe_rescued_" + id1) == true)
	_c("they're released: holds() false, and their old post is theirs again (%s)" % [str((v1.home as Vector3).distance_to(homes[id1]["home"]))],
		not fs.holds(id1) and not m.events.holds(id1) and (v1.home as Vector3).distance_to(homes[id1]["home"]) < 0.05 and (v1.roam as Vector2).is_equal_approx(homes[id1]["roam"]))
	o = fs._objectives()
	_c("the objective counts 1 of %d: %s" % [hid.size(), str(o[0]["text"]) if not o.is_empty() else "none"], not o.is_empty() and ("1 of %d" % hid.size()) in str(o[0]["text"]))
	await m._wait(0.2)
	m.hud.hide_dialogue()

	# --- a sweater sold the usual way counts too
	var v2 = m._villager(str(hid[1]))
	m.sell_sweater_to(v2, fs.plainest(), 50, "face")
	await m._wait(1.1)
	_c("a sweater sold through the haggle panel's route lets them out too", not fs.holds(str(hid[1])) and Game.flag("cafe_rescued_" + str(hid[1])) == true)

	# --- Rebecca has no fitted sweater: a plain sale (the haggle route) still lets her out and counts
	if fs.holds("rebecca"):
		var vr = m._villager("rebecca")
		var before: int = (fs.st()["out"] as Array).size()
		m.sell_sweater_to(vr, fs.plainest(), 50, "face")
		await m._wait(1.1)
		o = fs._objectives()
		_c("a plain sale to Rebecca (no fitted sweater) releases her and the count moves (%d -> %d)" % [before, (fs.st()["out"] as Array).size()],
			not fs.holds("rebecca") and Game.flag("cafe_rescued_rebecca") == true and (fs.st()["out"] as Array).size() == before + 1)
	# the start-of-hiding test is the same one
	var keep_days: Dictionary = (Game.flag("npc_sweater_day", {}) as Dictionary).duplicate()
	Game.flags["npc_sweater_info"] = {"zz_test": {}}
	Game.flags["npc_sweater_day"] = {"zz_old": 3, "zz_new": 10}
	_c("_is_warm: a sweater from before the hiding doesn't count, one since does, a stranger doesn't", not fs._is_warm("zz_test", 5) and not fs._is_warm("zz_old", 5) and fs._is_warm("zz_new", 5) and not fs._is_warm("zz_other", 5))
	Game.flags["npc_sweater_info"] = {}
	Game.flags["npc_sweater_day"] = keep_days

	# --- a save laid back mid-hiding: they are still held and are put back in the café at once
	var left: Array = fs.hiding_ids()
	var saved = JSON.parse_string(JSON.stringify(Game.flags))
	Game.flags = saved
	fs.recs.clear()
	var v3 = m._villager(str(left[0]))
	v3.position = Vector3(20.0, 0.0, 10.0) # as a load would leave them: at their own post
	await m._wait(1.3)
	var l_ok := true
	for id in left:
		l_ok = l_ok and fs.holds(str(id)) and _in_cafe(m._villager(str(id)))
	_c("a JSON round trip mid-hiding: %d still held, all back inside the café" % left.size(), l_ok and fs.hiding_ids().size() == left.size())

	# --- a plain walk-through of the rest
	for id in left:
		var vv = m._villager(str(id))
		_c("give %s a sweater" % id, fs.give(vv))
	await m._wait(0.4)
	m.hud.hide_dialogue()
	_c("all out: first_snow_done, winter_storm_seen set, hiding flag gone", Game.flag("first_snow_done") == true and Game.flags.has("winter_storm_seen") and Game.flag("first_snow_hiding") != true and fs.hiding_ids().is_empty())
	_c("tf_off is back as it was (absent: %s)" % [str(Game.flags.has("tf_off"))], not Game.flags.has("tf_off"))
	_c("the objective is gone and the hold on the weather is let go", fs._objectives().is_empty() and m.weather.hold == "")
	var back := true
	for id in hiders:
		if id == "rebecca":
			continue
		var vv = m._villager(str(id))
		back = back and fs.recs.get(id) == null and vv.anim_override != "SitIdle"
	_c("nobody left sitting, and the Spirit's gold stars have their flag (winter_storm_seen = day %s)" % [str(Game.flags.get("winter_storm_seen", ""))], back)
	m.player.position = Vector3(40.0, 0.0, 4.0)
	m.cam_target = m.player.position
	await m._wait(5.0)
	await m._shot("99_firstsnow_out.png")
	_c("snow lies on the square now (cover %.2f)" % m.weather.cover, m.weather.cover > 0.5)
	_c("the cutscene doesn't come round again", not fs._can_start())

	# --- a reload mid-cutscene: hiders, no story playing, first_snow_seen unset
	fs.st()["hiding"] = {"rowan": fs._snapshot(m._villager("rowan"))}
	fs.st()["total"] = 1
	Game.flags.erase("first_snow_seen")
	Game.flags["first_snow_hiding"] = true
	await m._wait(1.3)
	_c("mid-cutscene reload: the after-scene step runs (seen set, snow)", Game.flag("first_snow_seen") == true and str(Game.flag("weather", "")) == "snow")
	fs._release("rowan", false, true)
	await m._wait(0.8)

	# --- old saves
	for k in Game.flags.keys():
		if str(k).begins_with("first_snow") or str(k) in ["winter_storm_seen"]:
			Game.flags.erase(k)
	Game.act = 3
	await m._wait(0.8)
	_c("an Act 3 save: seen and done unseen, nobody hides", Game.flag("first_snow_seen") == true and Game.flag("first_snow_done") == true and fs.hiding_ids().is_empty())
	for k in Game.flags.keys():
		if str(k).begins_with("first_snow"):
			Game.flags.erase(k)
	Game.act = 2
	Game.flags["winter_storm_seen"] = 3
	await m._wait(0.8)
	_c("an Act 2 save with winter_storm_seen: seen and done unseen, nobody hides", Game.flag("first_snow_seen") == true and Game.flag("first_snow_done") == true and fs.hiding_ids().is_empty() and Game.flag("first_snow_hiding") != true)
	_c("and it doesn't start", not fs._can_start())

	# --- leave it as found
	fs.recs.clear()
	Game.flags = keep["flags"]
	Game.coins = keep["coins"]
	Game.day = keep["day"]
	Game.hour = keep["hour"]
	Game.act = keep["act"]
	Game.sweaters = keep["sw"]
	Game.sweater_tiers = keep["swt"]
	Game.sweater_designs = keep["swd"]
	Game.sweater_fibres = keep["swf"]
	Game.inv["sweater"] = Game.sweaters.size()
	Game.time_running = keep["clock"]
	m.story.auto_line = keep["line"]
	m.story.auto = keep["auto"]
	Weather.on = keep["weather_on"]
	Hamlets.WinterSpirit.on = keep["spirit_on"]
	Saga2.on = keep["saga"]
	m.player.position = keep["pos"]
	m.cam_target = m.player.position
	for id in homes:
		var v = m._villager(str(id))
		if v != null:
			v.anim_override = ""
			v.position.y = 0.0
			v.settle_at(homes[id]["home"])
			v.roam = homes[id]["roam"]
			v.rest_yaw = homes[id]["rest"]
	m.weather.snap()
	await m._wait(0.4)
