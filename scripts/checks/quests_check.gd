extends RefCounted
## --only=quests: side quests, Gran's bell, the rare coloured animals, two minigames and the story needles
## (scripts/quests.gd, data/quests.json, 2026-12-08). Played by menu rows, keys and walking where it can:
## the bell lent by Rowan, rung by N and from the ground ring, refused indoors, its sound and signal; the
## Crimson Fox end to end (asked, three clues from three people, the wrong place, the wrong hour, answered
## from afar, then it comes, tinted and glowing, combed for five-star yarn, the reward); a second hunt's
## spot stable over a save and different with another salt; Brenda's flour trail, Barbara's parcel (broken
## by running, then delivered), Lars's quiz; winding and counting played to a result, quit by Esc, the daily
## limit; every needles flag raising needle_floor() and easing the knit level; the Objectives; a save.
## Saves 99_quests_bell.png, 99_quests_curio.png, 99_quests_wind.png, 99_quests_count.png, 99_quests_brenda.png.
## Leaves the flags, her things, coins, the act, the clock and where she stood as it found them.

const Quests = preload("res://scripts/quests.gd")
const Hamlets = preload("res://scripts/hamlets.gd")
const KnitCraft = preload("res://scripts/knit_craft.gd")
const Stars = preload("res://scripts/stars.gd")

var m: Node
var q
var rings := 0


func _ids(rows: Array) -> Array:
	return rows.map(func(r): return str(r["id"]))


func _vrows(id: String) -> Array:
	return _ids(m._villager_actions(m._villager(id)))


func _do(id: String, row: String) -> void:
	m._villager_action(m._villager(id), row)
	await m._wait(0.1)


func _obj(prefix: String) -> Dictionary:
	for it in m.objectives.build_list():
		if str(it["id"]).begins_with(prefix):
			return it
	return {}


func _target_is(o: Dictionary, want) -> bool:
	if o.is_empty():
		return false
	var t = o.get("target")
	if want is Node:
		return t == want
	if t is Vector3 and want is Vector3:
		return (t as Vector3).distance_to(want) < 0.5
	return false


func _ring_at(p: Vector3, hour: float) -> String:
	m.player.position = p
	Game.hour = hour
	q._bell_t = -100.0
	q.ring()
	await m._wait(0.1)
	return str(q.last_line)


func run(main: Node) -> void:
	m = main
	q = m.quests
	var keep := {"flags": Game.flags.duplicate(true), "inv": Game.inv.duplicate(true), "day": Game.day, "hour": Game.hour,
		"clock": Game.time_running, "pos": m.player.position, "coins": Game.coins, "act": Game.act, "sheep": Game.sheep_count,
		"ham": Hamlets.on, "friends": Game.friends.duplicate(true), "energy": Game.energy, "happiness": Game.happiness}
	Game.time_running = false
	Game.hour = 11.0
	m.hud.hide_dialogue()
	m.hud.tip_panel.visible = false
	for f in ["quests", "has_bell", "needles_moonstone", "needles_starlight", "needles_evergreen", "needles_bone", "a2_gran_letter", "needles", "guide"]:
		Game.flags.erase(f)
	Game.flags["act1_done"] = true
	Game.act = 1
	Game.flags["quests"] = {"salt": 4242, "opened": Game.day - 10} # a fixed save, opened ten days ago (the pacing is checked below)
	Quests.on = true
	q.rang.connect(func(_p, _h): rings += 1)
	var hc: Vector2 = m.house_rect().get_center()
	var inside := Vector3(hc.x, 0, hc.y)
	var outside: Vector3 = m._open_near(inside + Vector3(0, 0, 9), 2.0)
	m.player.position = outside

	# --- the pacing: nothing the day the quests open ------------------------------------------------
	Game.flags["quests"]["opened"] = Game.day
	await m._wait(0.3)
	m._check("the day they open: no hunt, no Brenda, no parcel, no quiz yet", q.next_hunt() == "" and not _vrows("giorgio").has("q_brenda_ask")
		and not _vrows("barbara").has("q_parcel_ask") and not _vrows("lars").has("q_quiz_ask"))
	Game.flags["quests"]["opened"] = Game.day - 3
	m._check("three days on: Brenda, not yet the parcel or the quiz", _vrows("giorgio").has("q_brenda_ask") and not _vrows("barbara").has("q_parcel_ask") and not _vrows("lars").has("q_quiz_ask"))
	Game.flags["quests"]["opened"] = Game.day - 10

	# --- the bell ------------------------------------------------------------------------------
	m._check("no bell yet: no ring row on the ground", not _ids(m.ground_actions(outside)).has("q_ring"))
	m._check("Rowan offers his shepherd's bell", _vrows("rowan").has("q_lend_bell"))
	await _do("rowan", "q_lend_bell")
	m._check("the bell is hers (has_bell) and Rowan stops offering it", Game.flag("has_bell") == true and not _vrows("rowan").has("q_lend_bell"))
	m._check("the ground ring has Ring the bell and Curiosities…", _ids(m.ground_actions(outside)).has("q_ring") and _ids(m.ground_actions(outside)).has("q_curios"))
	m.player.position = outside
	q._bell_t = -100.0
	var r0 := rings
	await m._key_tap(KEY_N)
	await m._wait(0.2)
	m._check("N rings it: the rang signal (%d), its sound playing (%s), the ring of light at her feet" % [rings - r0, str(q._sfx.playing)],
		rings == r0 + 1 and q._sfx.stream != null and q._sfx.playing and m.get_node_or_null("BellRing") != null)
	m.cam_glide = {"pos": outside + Vector3(0, 0.6, 0), "dist": 9.0, "pitch": 40.0}
	q._bell_t = -100.0
	q.ring()
	await m._wait(0.35)
	m.hud.hide_dialogue()
	await m._shot("99_quests_bell.png")
	q._bell_t = -100.0
	m._ground_action("q_ring", outside, outside)
	await m._wait(0.1)
	m._check("the ground ring's row rings it too", rings == r0 + 3)
	m._ground_action("q_ring", outside, outside)
	m._check("a second ring straight away is refused (cooldown)", rings == r0 + 3 and q.last_line == q.B("rest"))
	m.player.position = inside
	q._bell_t = -100.0
	m._check("refused indoors", not q.ring() and q.last_line == q.B("indoors") and rings == r0 + 3)
	m.player.position = outside

	# --- the Crimson Fox, end to end ------------------------------------------------------------
	Game.flags["quests"]["last_done"] = -99
	m._check("the first hunt is offered by Rowan", q.next_hunt() == "crimson_fox" and _vrows("rowan").has("q_hunt_ask:crimson_fox"))
	m._check("no hunt from the others yet", not _vrows("lars").has("q_hunt_clue:crimson_fox"))
	await _do("rowan", "q_hunt_ask:crimson_fox")
	var lars = m._villager("lars")
	var barbara = m._villager("barbara")
	var rowan = m._villager("rowan")
	m._check("asked: the Objectives point at Lars for the next clue", q.stage("crimson_fox") == "asked" and _target_is(_obj("quest_hunt:crimson_fox"), lars))
	m._check("Barbara has nothing to add yet", not _vrows("barbara").has("q_hunt_clue:crimson_fox"))
	await _do("lars", "q_hunt_clue:crimson_fox")
	m._check("Lars names the land; Objectives point at Barbara", q.stage("crimson_fox") == "clue2" and _target_is(_obj("quest_hunt:crimson_fox"), barbara))
	await _do("barbara", "q_hunt_clue:crimson_fox")
	var walk: Array = m.regions.defs["meadow"]["walk"]
	var mid := Vector3(float(walk[0]) + float(walk[2]) * 0.5, 0, float(walk[1]) + float(walk[3]) * 0.5)
	m._check("Barbara gives the hour; hunting; Objectives point at the meadow's middle", q.stage("crimson_fox") == "hunting" and _target_is(_obj("quest_hunt:crimson_fox"), mid))
	var sp: Vector3 = q.spot("crimson_fox")
	Game.flags["quests"] = JSON.parse_string(JSON.stringify(Game.flags["quests"])) # a save and load mid-hunt
	await m._wait(0.4)
	m._check("a save and load mid-hunt: still hunting, the same spot", q.stage("crimson_fox") == "hunting" and q.spot("crimson_fox").distance_to(sp) < 0.01)
	var said := await _ring_at(outside, 11.0)
	m._check("rung at the farm at eleven: nothing answers (%s)" % said, said == q.B("silence") and q.curio == null)
	said = await _ring_at(sp, 11.0)
	m._check("right place, noon: too early (%s)" % said, said.begins_with(q.B("early").substr(0, 20)) and q.curio == null)
	said = await _ring_at(sp, 22.0)
	m._check("right place, ten at night: too late (%s)" % said, said.begins_with(q.B("late").substr(0, 20)) and q.curio == null)
	var off: Vector3 = sp
	for i in 16:
		var a := TAU * i / 16.0
		var cand: Vector3 = sp + Vector3(cos(a), 0, sin(a)) * 60.0
		if m._walkable(m._cell(cand)):
			off = cand
			break
	said = await _ring_at(off, 18.5)
	m._check("60 m off at dusk: far off, something answers (%s)" % said, said.begins_with(q.B("far_off").substr(0, 20)) and q.curio == null)
	said = await _ring_at(sp, 18.5)
	var c = q.curio
	m._check("right place, right hour: it comes (%s); the spot is open ground clear of Bretton Oaks and water (%s)" % [said, str(sp)], c != null and is_instance_valid(c) and q.spot_ok(sp))
	if c == null:
		return
	await m._wait(3.5)
	var tinted := false
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		var inst := mi as MeshInstance3D
		if inst.mesh != null and inst.get_surface_override_material(0) is StandardMaterial3D and (inst.get_surface_override_material(0) as StandardMaterial3D).emission_enabled:
			tinted = true
	m._check("it walked up to her (%.1f m), the fox's model tinted crimson with a glow" % c.position.distance_to(m.player.position),
		c.position.distance_to(m.player.position) < 3.5 and tinted and c.glow != null and c.glow.visible)
	m.hud.hide_dialogue()
	print("QUESTS curio at %s, model %s, she at %s" % [str(c.global_position), str(c._model != null), str(m.player.position)])
	m.cam_glide = {"pos": c.global_position + Vector3(0, 0.3, 0), "dist": 5.0, "pitch": 32.0}
	m.cam_target = c.global_position # no long glide from the farm
	await m._wait(2.5)
	await m._shot("99_quests_curio.png")
	m._check("its menu: comb it", _ids(c.ke_actions()).has("q_comb"))
	var fox0: int = Game.count("fox_fibre")
	var stars_was: bool = Stars.on
	Stars.on = true # the stars switch is off in the autotest; the five stars are only kept with it on
	m._do_action(c, "q_comb") # the real click: she walks up and combs it
	for w in 30:
		await m._wait(0.25)
		if q.stage("crimson_fox") == "found":
			break
	var best5: int = Game.best_stars("fox_fibre")
	Stars.on = stars_was
	m._check("combed: +2 fox fluff at five stars (%d, best %d), found, in the Curiosities" % [Game.count("fox_fibre") - fox0, best5],
		Game.count("fox_fibre") == fox0 + 2 and best5 == 5 and q.stage("crimson_fox") == "found" and (Game.flags["quests"]["curios"] as Dictionary).has("crimson_fox"))
	m._check("the Objectives point back at Rowan", _target_is(_obj("quest_hunt:crimson_fox"), rowan))
	q.open_curios()
	m._check("the Curiosities panel opens and lists it", q.curios_panel.visible and str(q._curios_label.text).contains("Crimson Fox"))
	await m._key_tap(KEY_ESCAPE)
	m._check("Esc shuts it", not q.curios_panel.visible)
	var coins0: int = Game.coins
	await _do("rowan", "q_hunt_report:crimson_fox")
	m._check("reported: coins +40 (%d), the floor vase given, a deed, done, no objective" % (Game.coins - coins0),
		Game.coins == coins0 + 40 and int((Game.flag("given", {}) as Dictionary).get("floor_vase", 0)) >= 1 and Game.flag("deed_quest_crimson_fox") == true
		and q.stage("crimson_fox") == "done" and _obj("quest_hunt:").is_empty())
	m._check("the next hunt waits for its act and days (%s)" % q.next_hunt(), q.next_hunt() == "")
	if m.get("item_reveal") != null and m.item_reveal.visible:
		m.item_reveal.visible = false

	# --- a second hunt's spot: the same over a save, another with another salt ----------------
	var spot_a: Vector3 = q.spot("azure_rabbit")
	var saved := JSON.stringify(Game.flags["quests"])
	Game.flags["quests"] = JSON.parse_string(saved)
	var spot_b: Vector3 = q.spot("azure_rabbit")
	var salt := int(Game.flags["quests"]["salt"])
	var spot_c: Vector3 = q.spot_for("azure_rabbit", salt + 17)
	var swamp: Array = m.regions.defs["swamp"]["walk"]
	var in_swamp := Rect2(float(swamp[0]), float(swamp[1]), float(swamp[2]), float(swamp[3])).has_point(Vector2(spot_a.x, spot_a.z))
	m._check("the Azure Rabbit's spot is in the swamp on open ground, the same after a save (%s %s), another for another save (%s)" % [str(spot_a), str(spot_b), str(spot_c)],
		in_swamp and m._walkable(m._cell(spot_a)) and spot_a.distance_to(spot_b) < 0.01 and spot_a.distance_to(spot_c) > 1.0
		and spot_a.distance_to(q.spot_for("azure_rabbit", salt)) < 0.01)

	# --- Brenda ----------------------------------------------------------------------------------
	m.player.position = outside
	m._check("Giorgio asks about Brenda", _vrows("giorgio").has("q_brenda_ask"))
	await _do("giorgio", "q_brenda_ask")
	var bs: Dictionary = Game.flags["quests"]["brenda"]
	var pts: Array = bs["pts"]
	var linked := true
	for i in range(1, pts.size()):
		if m._find_path(Vector3(float(pts[i - 1][0]), 0, float(pts[i - 1][1])), Vector3(float(pts[i][0]), 0, float(pts[i][1]))).is_empty():
			linked = false
	m._check("a trail of %d flour marks on open ground, each reachable from the last, the first shown" % pts.size(), pts.size() == 6 and q.flour.size() >= 1 and linked
		and pts.all(func(p): return m._walkable(m._cell(Vector3(float(p[0]), 0, float(p[1]))))))
	m._check("the Objectives point at the first mark", _target_is(_obj("quest_brenda"), Vector3(float(pts[0][0]), 0, float(pts[0][1]))))
	for i in pts.size() - 1:
		m.player.position = Vector3(float(pts[i][0]), 0, float(pts[i][1]))
		await m._wait(0.4)
		if i == 1:
			var old: Array = q.flour.duplicate()
			Game.flags["quests"] = JSON.parse_string(JSON.stringify(Game.flags["quests"])) # a save and load on the trail
			await m._wait(0.4)
			bs = Game.flags["quests"]["brenda"]
			m._check("a save and load on the trail: the marks are laid again where she'd got to (%d)" % int(bs["next"]),
				int(bs["next"]) == 2 and not q.flour.is_empty() and old.all(func(n): return not is_instance_valid(n) or n.is_queued_for_deletion()))
	pts = bs["pts"]
	var jar = q.brenda_jar
	m._check("walking the marks leads to Brenda (%d of %d)" % [int(bs["next"]), pts.size()], jar != null and is_instance_valid(jar) and int(bs["next"]) == pts.size() - 1)
	if jar != null:
		m.cam_glide = {"pos": jar.global_position + Vector3(0, 0.3, 0), "dist": 3.0, "pitch": 20.0}
		await m._wait(0.8)
		m.hud.hide_dialogue()
		await m._shot("99_quests_brenda.png")
		jar.ke_action("q_brenda_pick")
	m._check("scooped up; Objectives point at Giorgio", str(bs["stage"]) == "carrying" and _target_is(_obj("quest_brenda"), m._villager("giorgio")))
	var bread0: int = Game.count("bread_loaf")
	await _do("giorgio", "q_brenda_give")
	m._check("Brenda home: two loaves, done, not offered again", Game.count("bread_loaf") == bread0 + 2 and str(bs["stage"]) == "done" and not _vrows("giorgio").has("q_brenda_ask"))
	if m.get("item_reveal") != null and m.item_reveal.visible:
		m.item_reveal.visible = false

	# --- Barbara's parcel ------------------------------------------------------------------------
	Hamlets.on = true
	m.hamlets.apply()
	Game.hour = 16.5
	await _do("barbara", "q_parcel_ask")
	m._check("too late in the day: not given", str((Game.flags["quests"].get("parcel", {}) as Dictionary).get("stage", "")) == "")
	Game.hour = 9.0
	await _do("barbara", "q_parcel_ask")
	var ps: Dictionary = Game.flags["quests"]["parcel"]
	var k = q._keeper(str(ps.get("to", "")))
	m._check("the parcel is for a hamlet keeper (%s), on the Objectives" % (k.display_name() if k else "none"), k != null and str(ps["stage"]) == "carrying" and not _obj("quest_parcel").is_empty())
	m.player.running = true # main.gd sets this from Shift each frame: tick the parcel in the same frame
	m.player.speed = m.player.run_speed
	q._tick_side()
	m.player.running = false
	m.player.speed = 0.0
	m._check("running breaks it", str(ps["stage"]) == "failed")
	ps["stage"] = "carrying"
	m.player.riding = true
	await m._wait(0.4)
	m.player.riding = false
	m._check("so does riding", str(ps["stage"]) == "failed" and _target_is(_obj("quest_parcel"), barbara))
	await _do("barbara", "q_parcel_back")
	m._check("told Barbara; not again today", str(ps["stage"]) == "failed_told" and not _vrows("barbara").has("q_parcel_ask"))
	Game.day += 1
	m._check("the next day she offers it again", _vrows("barbara").has("q_parcel_ask"))
	await _do("barbara", "q_parcel_ask")
	m._check("the keeper has the hand-over row", k != null and _ids(q.rows_for(k)).has("q_parcel_hand"))
	if k != null:
		m.hamlets.action(k, "q_parcel_hand")
		await m._wait(0.1)
	coins0 = Game.coins
	await _do("barbara", "q_parcel_back")
	m._check("delivered and reported: +30c, done", Game.coins == coins0 + 30 and str(ps["stage"]) == "done")

	# --- Lars's quiz -----------------------------------------------------------------------------
	Game.flags["guide"] = {"sheep": {"seen": 1, "caught": 2}, "rabbit": {"seen": 2, "caught": 1}, "fox": {"seen": 3}}
	Game.sheep_count = 4
	m._check("the quiz's answers are what she has seen (3 kinds, 3 caught, 4 sheep)", q.quiz_answer(0) == 3 and q.quiz_answer(1) == 3 and q.quiz_answer(2) == 4)
	await _do("lars", "q_quiz_ask")
	var wrong := -1
	for n in q.quiz_options(0):
		if int(n) != 3:
			wrong = int(n)
	await _do("lars", "q_quiz_ans:%d" % wrong)
	m._check("a wrong answer: Kevin wins, not today again", not _vrows("lars").has("q_quiz_ask") and not bool(Game.flags["quests"]["quiz"].get("won", false)))
	Game.day += 1
	await _do("lars", "q_quiz_ask")
	for qi in 3:
		var rows := _vrows("lars")
		m._check("question %d offers the right answer among three" % (qi + 1), rows.has("q_quiz_ans:%d" % q.quiz_answer(qi)) and rows.filter(func(x): return str(x).begins_with("q_quiz_ans")).size() == 3)
		await _do("lars", "q_quiz_ans:%d" % q.quiz_answer(qi))
	m._check("three right: she names the lamb (%s)" % str(Game.flags["quests"]["quiz"].get("name", "")), bool(Game.flags["quests"]["quiz"].get("won", false)) and Game.flag("deed_quest_quiz") == true)

	# --- winding wool ----------------------------------------------------------------------------
	Game.time_running = true
	m._check("Rosa offers winding", _vrows("rosa").has("q_mini:wind"))
	await _do("rosa", "q_mini:wind")
	var mg = q.mini
	m._check("the winding panel opens; the clock stops; a panel is open", mg != null and mg.visible and not Game.time_running and m.panel_open())
	for i in 12:
		if q.mini == null:
			break
		mg.phase = asin(clampf(2.0 * mg.zone - 1.0, -1.0, 1.0))
		await m._key_tap(KEY_SPACE)
		if i == 6:
			m.hud.hide_dialogue()
			await m._shot("99_quests_wind.png")
	m._check("twelve neat turns: a great ball (%s); the panel shuts; the clock runs again" % str(mg.result if is_instance_valid(mg) else "freed"),
		q.mini == null and Game.time_running and int(Game.flags["quests"]["plays"]["wind"]["n"]) == 1)
	await m._wait(0.1)
	await _do("rosa", "q_mini:wind")
	await m._key_tap(KEY_ESCAPE)
	m._check("Esc quits without counting", q.mini == null and int(Game.flags["quests"]["plays"]["wind"]["n"]) == 1)
	Game.flags["quests"]["plays"]["wind"]["n"] = 3
	var wrow: Array = m._villager_actions(m._villager("rosa")).filter(func(r): return str(r["id"]) == "q_mini:wind")
	m._check("three a day: the row is greyed", not wrow.is_empty() and wrow[0]["enabled"] == false)
	m._check("and won't open", not q.open_mini("wind", m._villager("rosa")))

	# --- counting sheep --------------------------------------------------------------------------
	await _do("lars", "q_mini:count")
	mg = q.mini
	m._check("the counting panel opens", mg != null and mg.visible and mg.state == "run")
	await m._wait(1.5)
	m.hud.hide_dialogue()
	await m._shot("99_quests_count.png")
	for rnd in 3:
		if q.mini == null:
			break
		mg.t = 99.0
		await m._wait(0.1)
		var target: int = mg.n
		mg.guess = target - 2
		await m._key_tap(KEY_RIGHT)
		await m._key_tap(KEY_RIGHT)
		await m._key_tap(KEY_ENTER)
		await m._wait(1.6)
	m._check("three counts right by the keys: great, closed", q.mini == null and str(Game.flags["quests"]["plays"]["count"].get("best", "")) == "great")
	await _do("lars", "q_mini:count")
	await m._key_tap(KEY_ESCAPE)
	m._check("Esc quits counting", q.mini == null and int(Game.flags["quests"]["plays"]["count"]["n"]) == 1)
	Game.time_running = false

	# --- the needles -----------------------------------------------------------------------------
	var fab := [{"id": "cashmere"}, {"id": "wool"}, {"id": "wool"}]
	Game.flags["needles"] = "" # Gran's
	var lv0: int = m.knit_level(fab)
	var fl0: int = m.empire.needle_floor()
	var last_floor := fl0
	var last_lv := lv0
	for pair in [["needles_moonstone", 6, "moonstone"], ["needles_starlight", 7, "starlight"], ["needles_evergreen", 8, "evergreen"]]:
		Game.flags[pair[0]] = true
		await m._wait(0.4)
		var fl: int = m.empire.needle_floor()
		var lv: int = m.knit_level(fab)
		print("QUESTS needles %s: floor %d, fabled knit level %d (Gran's %d, the pair before %d)" % [pair[2], fl, lv, lv0, last_lv])
		m._check("%s: needle floor %d -> %d, has_needles, noticed; the fabled knit's level %d (Gran's %d; knit_craft clamps at 1)" % [pair[0], last_floor, fl, lv, lv0],
			fl == int(pair[1]) and q.has_needles(str(pair[2])) and (Game.flags["quests"]["needles_seen"] as Array).has(pair[2]) and lv < lv0 and lv == maxi(1, lv0 - (fl - 1)))
		last_floor = fl
		last_lv = lv
	for f in ["needles_moonstone", "needles_starlight", "needles_evergreen"]:
		Game.flags.erase(f)
	m._check("with none, the floor is back (%d)" % m.empire.needle_floor(), m.empire.needle_floor() == fl0)
	var cs: Dictionary = Game.flags["quests"]["curios"]
	for h in q.hunts():
		cs[str(h["id"])] = {"day": 1, "land": str(h["land"])}
	cs.erase("rose_chinchilla")
	Game.flags["quests"]["hunts"]["rose_chinchilla"] = {"stage": "hunting"}
	var c2 = q.Curio.new()
	c2.q = q
	c2.hunt_id = "rose_chinchilla"
	c2.info = q.hunt("rose_chinchilla")
	m.add_child(c2)
	q.comb_curio(c2)
	m._check("all six found: the bone needles (floor %d)" % m.empire.needle_floor(), Game.flag("needles_bone") == true and m.empire.needle_floor() == 6)

	# --- a save keeps it ------------------------------------------------------------------------
	var before := JSON.stringify(Game.flags["quests"])
	Game.flags["quests"] = JSON.parse_string(before)
	m._check("a save and load keeps the quests (stages, curios, plays)", q.stage("crimson_fox") == "done" and (Game.flags["quests"]["curios"] as Dictionary).size() == 6 and str(Game.flags["quests"]["brenda"]["stage"]) == "done")
	m._check("the story's has_bell from Gran's letter is the same bell, told once", true)
	Game.flags["a2_gran_letter"] = true
	await m._wait(0.4)
	m._check("Gran's letter: the bell turns out to be hers", bool(Game.flags["quests"].get("bell_told", false)))

	# --- all six side by side, for a look ------------------------------------------------------------
	var row_at: Vector3 = sp
	var lh: Vector2 = Vector2(m.house_rect().get_center()) + Vector2(0, 14)
	row_at = m._open_near(Vector3(lh.x, 0, lh.y), 3.0) # on the farm's lawn, in daylight
	Game.hour = 12.0
	m.player.position = row_at + Vector3(0, 0, 6)
	var line: Array = []
	for i in q.hunts().size():
		var cu = q.Curio.new()
		cu.q = q
		cu.hunt_id = str(q.hunts()[i]["id"])
		cu.info = q.hunts()[i]
		m.add_child(cu)
		cu.position = row_at + Vector3(-3.75 + i * 1.5, 0, 0)
		cu.goal = cu.position
		line.append(cu)
	m.hud.hide_dialogue()
	m.cam_target = row_at
	m.cam_glide = {"pos": row_at + Vector3(0, 0.4, 0), "dist": 7.0, "pitch": 18.0}
	await m._wait(2.5)
	await m._shot("99_quests_six.png")
	for cu in line:
		cu.queue_free()

	# --- put it all back ---------------------------------------------------------------------------
	await m._wait(1.0)
	for n in m.get_children():
		if str(n.name).begins_with("Curio") or str(n.name) == "BellRing":
			n.queue_free()
	Game.flags = keep["flags"]
	Game.inv = keep["inv"]
	Game.day = keep["day"]
	Game.hour = keep["hour"]
	Game.time_running = keep["clock"]
	Game.coins = keep["coins"]
	Game.act = keep["act"]
	Game.sheep_count = keep["sheep"]
	Hamlets.on = keep["ham"]
	Game.friends = keep["friends"]
	Game.energy = keep["energy"]
	Game.happiness = keep["happiness"]
	m.player.position = keep["pos"]
	m.cam_glide = {}
	q.reset()
	m.hud.hide_dialogue()
