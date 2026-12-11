extends RefCounted
## --only=revival_all: the town revival played through with all five modules on at once (revival, town_vote,
## first_snow, xmas_lights, tourists; docs/TOWN_REVIVAL.md), using their real rows and functions. From the
## arrival (Act 1, the town run down, litter, no pitch) to the end of Act 2: act1_done and the pitch, the
## bakery fixed up through Giorgio's row and the stall through the ground ring, the next morning's income on
## the card, the act skip from her bed, no snow before the first snow, the first snow on its first free
## morning (Act 2's story on: after a2_morning), the café's hiders and a sweater each through the real row,
## the charter and the first vote (held only after Wren's confession, lost), the tourists one by one with a
## sale to one, Christmas lights on a business and a tree, tourism() and the morning's income rising, the
## rest of the town fixed up, Barbara's early vote won (the Act 3 contract), the mayor's office restored free,
## and a JSON round trip of the flags. Prints "REVIVAL_ALL <stage>: ..." lines. Saves 99_revival_all_rundown.png,
## 99_revival_all_cafe.png, 99_revival_all_vote.png and 99_revival_all_lights.png. Act 2's story (saga2) is on,
## its a2_morning marked seen by hand so the first snow isn't held up by it; everything else of the later
## acts is off. Leaves the game as it found it.

const Interiors = preload("res://scripts/interiors.gd")
const Weather = preload("res://scripts/weather.gd")
const Saga2 = preload("res://scripts/saga2.gd")
const Reputation = preload("res://scripts/reputation.gd")
const Objectives = preload("res://scripts/objectives.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")
const Tutorial = preload("res://scripts/tutorial.gd")
const Town = preload("res://scripts/town.gd")
const Forage = preload("res://scripts/forage.gd")
const Furniture = preload("res://scripts/furniture.gd")
const Story = preload("res://scripts/story.gd")

const VOTERS := ["rowan", "rosa", "giorgio", "sabrina", "steve", "barbara", "lars", "gary", "rebecca"]

var m: Node
var rv: Node
var tv: Node
var fs: Node
var xl: Node
var tr: Node


func _c(label: String, ok: bool) -> void:
	m._check("revival_all: " + label, ok)


func _say(stage: String, text: String) -> void:
	print("REVIVAL_ALL %s: %s" % [stage, text])


func _until_free(limit: float) -> void:
	var t := 0.0
	while t < limit and (m.story.is_playing() or m.act_frame.card_open):
		m.hud.story_next.emit()
		await m._wait(0.2)
		t += 0.2
	m.hud.hide_dialogue()


func _next_day(hour := 11.0) -> void:
	Game.day += 1
	Game.hour = hour
	Game.day_started.emit(Game.day)
	await m._wait(1.1)
	await _until_free(60.0)


func _rows(v, prefix: String) -> Array:
	return (m._villager_actions(v) as Array).filter(func(r): return str(r.get("id", "")).begins_with(prefix))


func _hearts(n: int, hearts: int) -> void:
	for i in VOTERS.size():
		Game.friend(VOTERS[i])["familiarity"] = hearts * 20 if i < n else 0


func _bed() -> Node:
	for f in m.furniture:
		if is_instance_valid(f) and f is Furniture and f.item_id == "bed":
			return f
	return null


func _obj_ids() -> Array:
	return (m.objectives.build_list() as Array).map(func(o): return str(o.get("id", "")))


## What the shops should pay on morning `day`: each restored shop's share at today's tourism.
func _expected(day: int) -> int:
	var tour: float = rv.tourism()
	var total := 0
	var rs: Dictionary = rv.st()["restored"]
	for id in rv.ids():
		if not rs.has(id):
			continue
		var rd := int(rs[id])
		if rd <= 0 or rd > day - 1:
			continue
		total += roundi(float(rv.B(id).get("share", 0)) * tour)
	return total


func _look_at(node: Node3D, dist: float, yaw_deg: float, off := Vector3(0, 1.5, 0)) -> void:
	m._set_cam_lock(false)
	m.player.position = node.global_position + Vector3(0, 0, 12)
	m.player.position.y = 0.0
	m.cam_target = node.global_position + off
	m.cam_dist = dist
	m.cam_yaw = node.global_rotation.y + deg_to_rad(yaw_deg)
	m.cam_yaw_goal = m.cam_yaw
	await m._wait(1.6)


func _skip() -> void:
	var g: Node = m.goals
	g.check_now()
	var done: Dictionary = g.state()["done"]
	for x in g.defs:
		var id := str(x["id"])
		if not id.begins_with("ready") and not g.is_done(id):
			done[id] = {"day": Game.day, "secs": 0}
	g.check_now()
	await m._wait(0.6)
	g.check_now()
	var bed := _bed()
	var rows: Array = m._actions_for(bed) if bed != null else []
	var row: Array = rows.filter(func(r): return str(r["id"]) == "next_chapter")
	_c("Act 1 is ready and the bed offers the next chapter (%s)" % str(row), not row.is_empty() and bool(row[0].get("enabled", false)))
	m.story.auto_choices = [0]
	m._perform(bed, "next_chapter")
	await m._wait(0.5)
	await _until_free(60.0)
	m.story.auto_choices = []
	m.hud.hide_dialogue()


func run(main_node: Node) -> void:
	m = main_node
	rv = m.revival
	tv = m.town_vote
	fs = m.first_snow
	xl = m.xmas_lights
	tr = m.tourists
	_c("all five modules are loaded and on", rv != null and tv != null and fs != null and xl != null and tr != null \
		and rv.active() and bool(m.module_on.get("town_vote", false)) and bool(m.module_on.get("first_snow", false)) \
		and bool(m.module_on.get("xmas_lights", false)) and bool(m.module_on.get("tourists", false)))
	if rv == null or tv == null or fs == null or xl == null or tr == null:
		return
	var keep := {"flags": Game.flags.duplicate(true), "day": Game.day, "hour": Game.hour, "coins": Game.coins, "clock": Game.time_running,
		"act": Game.act, "pos": m.player.position, "friends": Game.friends.duplicate(true), "inv": Game.inv.duplicate(true),
		"sw": Game.sweaters.duplicate(), "swt": Game.sweater_tiers.duplicate(), "swd": Game.sweater_designs.duplicate(),
		"swf": Game.sweater_fibres.duplicate(), "auto": m.story.auto, "line": m.story.auto_line,
		"ons": [Objectives.on, EmpireGoals.on, Tutorial.on, Reputation.on, Saga2.on, Weather.on]}
	Objectives.on = true
	EmpireGoals.on = true
	Tutorial.on = false
	Reputation.on = true
	Saga2.on = true
	Weather.on = false
	Game.time_running = false
	m.story.auto = true
	m.story.auto_line = 0.01
	m.hud.hide_dialogue()
	m.townsfolk.build()
	var tf = m.townsfolk
	for k in Game.flags.keys():
		var s := str(k)
		if s.begins_with("revival") or s.begins_with("vote") or s.begins_with("first_snow") or s.begins_with("cafe_rescued_") or s.begins_with("tourist") \
				or s.begins_with("xmas") or s.begins_with("a2_") or s.begins_with("a3_") or s.begins_with("seen_a") or s.begins_with("seen_vote") \
				or s.begins_with("seen_first_snow") or s.begins_with("seen_tourist") or s.begins_with("tf_want") or s.begins_with("deed_") \
				or s in ["town_rundown", "winter_storm_seen", "winter_asked", "winter_eased", "winter_quest", "weather", "tf_off", "npc_sweaters", "npc_sweater_info",
				"npc_sweater_day", "act1_done", "act1_toured", "act1_market", "act_ready", "empire_goals", "empire_stats", "acts_log", "gran_passed",
				"reputation", "town_mayor_day", "daily_scene_day", "workers", "partner", "tf_off", "town_take", "stayed_up"]:
			Game.flags.erase(k)
	Game.sweaters = []
	Game.sweater_tiers = []
	Game.sweater_designs = []
	Game.sweater_fibres = []
	Game.inv["sweater"] = 0
	_hearts(0, 0)
	Game.act = 1
	Game.day = 20
	Game.hour = 11.0
	Game.coins = 5000
	Game.set_flag("act1_toured")
	m.goals.sync_act()

	# ---- 1. the arrival: run down, litter, no pitch -------------------------------------------------------
	await m._wait(1.8)
	await _until_free(30.0)
	var lying: int = m.reputation.lying().size()
	_c("the arrival: the town is run down, nothing fixed (%d), no pitch, litter lies about (%d), the chip shows (%s)" % [rv.count(), lying, str(m.reputation.chip.visible)],
		Game.flag("town_rundown") == true and rv.count() == 0 and Game.flag("revival_pitch") != true and lying >= 10 and m.reputation.chip.visible)
	var rosa = m._villager("rosa")
	var giorgio = m._villager("giorgio")
	_c("no investing row at the arrival, even with 5,000c", _rows(rosa, "revival_fix").is_empty() and _rows(giorgio, "revival_fix").is_empty() and not rv.restore("yarn"))
	var downs := 0
	for id in rv.ids():
		var node: Node3D = rv.building_node(id)
		if node != null and str(node.get_meta("rd_look", "")) == "down":
			downs += 1
	_c("every business looks run down (%d of %d)" % [downs, rv.ids().size()], downs == rv.ids().size())
	_say("arrival", "coins %d, litter %d, run down %d, tourism %.2f" % [Game.coins, lying, downs, rv.tourism()])
	m._set_cam_lock(false)
	m.cam_target = Vector3(Town.FOUNTAIN.x, 1.0, Town.FOUNTAIN.z - 2.0)
	m.cam_dist = 40.0
	m.cam_yaw_goal = deg_to_rad(15.0)
	m.cam_yaw = m.cam_yaw_goal
	m.player.position = Town.FOUNTAIN + Vector3(8, 0, 6)
	await m._wait(1.8)
	await m._shot("99_revival_all_rundown.png")

	# ---- 2. Act 1 done: the pitch, the first fix-up, the morning's income -------------------------------------
	Game.set_flag("act1_done")
	await m._wait(1.6)
	_c("act1_done: the pitch opens and the old game isn't 'legacy'", Game.flag("revival_pitch") == true and not rv.is_legacy() and Game.flag("revival_legacy") == false)
	var brow: Array = _rows(giorgio, "revival_fix:bakery")
	_c("Giorgio's menu offers Heart Bakery live (%s)" % str(brow.map(func(r): return r["label"])), brow.size() == 1 and bool(brow[0]["enabled"]))
	var c0: int = Game.coins
	m._villager_action(giorgio, "revival_fix:bakery")
	await m._wait(1.3)
	m.hud.hide_dialogue()
	var price_b: int = int(rv.B("bakery")["price"])
	_c("the bakery is fixed up through his row: %dc paid, revival_bakery and revival_first set, count %d, look '%s'" % [c0 - Game.coins, rv.count(), str((rv.building_node("bakery") as Node3D).get_meta("rd_look", ""))],
		c0 - Game.coins == price_b and Game.flag("revival_bakery") == true and Game.flag("revival_first") == true and rv.count() == 1 \
		and str((rv.building_node("bakery") as Node3D).get_meta("rd_look", "")) == "up")
	var sn: Node3D = rv.building_node("stall")
	var sg: Vector3 = sn.global_position + Vector3(0, 0, 2.0)
	m.player.position = sg
	var gr: Array = (m.ground_actions(sg) as Array).filter(func(r): return str(r["id"]) == "revival_fix:stall")
	_c("the market stall has a ground-ring row", gr.size() == 1 and bool(gr[0]["enabled"]))
	m._ground_action("revival_fix:stall", sg, sg)
	await m._wait(1.2)
	_c("both fixed (count %d), the Objectives name the next cheapest (%s)" % [rv.count(), str(_obj_ids().has("revival_fix"))], rv.restored("stall") and rv.count() == 2 and _obj_ids().has("revival_fix"))
	var day1: int = Game.day + 1
	var want1: int = _expected(day1)
	var coins_b: int = Game.coins
	await _next_day(7.0)
	var tk: Dictionary = rv.st()["takings"]
	_say("morning1", "coins %d -> %d, takings %s, expected %d, tourism %.2f" % [coins_b, Game.coins, str(tk.get("coins")), want1, rv.tourism()])
	_c("the next morning pays the two shares (%d, expected %d) and never the day itself" % [int(tk.get("coins", -1)), want1], want1 > 0 and int(tk.get("coins", -1)) == want1 and Game.coins >= coins_b + want1)
	rv._ensure_card()
	var card: String = EmpireGoals.ledger_text()
	_c("the morning card shows the shops' block", card.contains("Heart Bakery") and card.contains("fixed-up"))
	Game.coins = 20000

	# ---- 3. the act skip -----------------------------------------------------------------------------------
	var restored_before: Array = (rv.st()["restored"] as Dictionary).keys()
	await _skip()
	_c("Act 2 begun (act %d, age %d, day %d), the shops still fixed (%s)" % [Game.act, Game.age(), Game.day, str(rv.count())],
		Game.act == 2 and Game.age() == 50 and rv.count() == 2 and (rv.st()["restored"] as Dictionary).keys() == restored_before)
	_c("Winter, Act 2: no vote or charter yet and no snow lies", Game.season_name() == "Winter" and not Game.flags.has("vote_called") and tv.next_day() == -1)
	Weather.on = true
	m.weather.snap()
	Game.flags.erase("weather")
	await m._wait(1.6)
	var cover_before: float = m.weather.cover
	_c("no snow before the first snow: cover %.2f, the weather waits (%s)" % [cover_before, str(Game.flag("weather", "clear"))],
		m.weather.first_snow_waits() and cover_before < 0.001 and str(Game.flag("weather", "clear")) != "snow")
	Weather.on = false
	Game.hour = 10.0
	await m._wait(0.8)
	await _until_free(30.0)
	_c("with Act 2's story on, the snow waits for a2_morning (can_start %s, seen %s)" % [str(fs._can_start()), str(Game.flag("seen_a2_morning"))], not fs._can_start() and Game.flag("first_snow_seen") != true)

	# ---- 4. the first snow -------------------------------------------------------------------------------------
	var hiders: Array = (fs.cfg.get("hiders", []) as Array).duplicate()
	Game.set_flag("seen_a2_morning")
	Game.hour = 10.0
	await m._wait(0.9)
	var started: bool = Game.flag("first_snow_seen") == true or m.story.is_playing()
	_c("after a2_morning, at 10:00 the first snow starts by itself (scene '%s')" % m.story.playing, started)
	await _until_free(120.0)
	var hid: Array = fs.hiding_ids()
	_c("the cutscene ends with %d in the café, Barbara and Lars not among them" % hid.size(), hid.size() >= 2 and not hid.has("barbara") and not hid.has("lars") and Game.flag("first_snow_seen") == true and Game.flag("first_snow_hiding") == true)
	var t_in := 0.0
	var all_in := false
	while t_in < 150.0 and not all_in:
		all_in = true
		for id in hid:
			var rec: Variant = fs.recs.get(id)
			all_in = all_in and rec != null and str(rec["state"]) == "there"
		if not all_in:
			await m._wait(0.5)
			t_in += 0.5
	var in_cafe := 0
	for id in hid:
		var v = m._villager(str(id))
		if v != null and Interiors.inside_of(Vector3(v.position.x, 0.0, v.position.z)) == "cafe":
			in_cafe += 1
	_c("they are all in the café (%d of %d), held (holds true, town events hold them), the townsfolk stay home (tf_off)" % [in_cafe, hid.size()],
		in_cafe == hid.size() and hid.all(func(i): return fs.holds(str(i)) and m.events.holds(str(i))) and Game.flag("tf_off") == true)
	_c("the Objectives' first main line is the café's (%s)" % str(_obj_ids().slice(0, 3)), _obj_ids().size() > 0 and _obj_ids()[0] == "first_snow")
	_c("the Spirit's storm and the charter wait: winter_storm_seen %s, vote_called %s" % [str(Game.flags.has("winter_storm_seen")), str(Game.flag("vote_called"))],
		not Game.flags.has("winter_storm_seen") and Game.flag("vote_called") != true and not Game.flags.has("first_snow_done"))
	var cafe_shop = Interiors.shops["cafe"]
	m.player.position = (cafe_shop.node as Node3D).global_transform * Vector3(0.0, 0.0, 1.6)
	m.player.position.y = 0.0
	m.cam_target = m.player.position
	await m._wait(1.2)
	await m._shot("99_revival_all_cafe.png")
	# a sweater each, through the real row
	for k in hid.size() + 8:
		Game.add_sweater(2 + (k % 3), "", "common")
	Game.inv["sweater"] = Game.sweaters.size()
	var given := 0
	for id in hid:
		var v = m._villager(str(id))
		var rows: Array = _rows(v, "fs_give")
		if rows.size() == 1 and bool(rows[0]["enabled"]):
			m._villager_action(v, "fs_give")
			await m._wait(0.35)
			m.hud.hide_dialogue()
			given += 1
	await m._wait(1.0)
	await _until_free(30.0)
	_c("a sweater given to each through the café row (%d), everyone out: first_snow_done, winter_storm_seen set, hiding over" % given,
		given == hid.size() and Game.flag("first_snow_done") == true and Game.flags.has("winter_storm_seen") and fs.hiding_ids().is_empty() \
		and Game.flag("first_snow_hiding") != true and Game.flag("tf_off") != true)
	var S: int = Game.day
	_say("first_snow", "day %d, hid %d, given %d, coins %d, sweaters left %d" % [S, hid.size(), given, Game.coins, Game.sweaters.size()])
	var t_none: float = rv.tourism()

	# ---- 5. the charter, the tourists, the lights ----------------------------------------------------------------
	Game.hour = 11.0
	await m._wait(1.6)
	await _until_free(60.0)
	_c("the charter is called on first_snow_done: vote_called, the first vote on day %d (day %d + 7), no vote held" % [tv.next_day(), S],
		Game.flag("vote_called") == true and tv.next_day() == S + 7 and int(Game.flags.get("vote_n", 0)) == 0)
	_c("the Spirit's trigger is free now: winter_storm_seen is the café's doing", Game.flags.has("winter_storm_seen"))
	_c("lights can be bought: xmas_ok %s" % str(Game.flags.get("xmas_ok")), Game.flags.get("xmas_ok") == true)
	# the lights on the bakery (ground ring) and on a tree
	var bk: Dictionary = {}
	for b in xl.businesses():
		if str(b["key"]) == "building_bakery":
			bk = b
	var br: Rect2 = (bk["rects"] as Array)[0]
	var bg := Vector3(br.get_center().x, 0, br.end.y + 0.3)
	m.player.position = bg + Vector3(0, 0, 3)
	var lrows: Array = (m.ground_actions(bg) as Array).filter(func(r): return str(r["id"]).begins_with("xmas_"))
	_c("a Christmas-lights row for the bakery (%s)" % str(lrows.map(func(r): return r["label"])), lrows.size() >= 1 and str(lrows[0]["id"]) == "xmas_b:building_bakery" and bool(lrows[0]["enabled"]))
	var cl0: int = Game.coins
	var rep0: float = m.reputation.score()
	m._ground_action("xmas_b:building_bakery", bg, bg)
	await m._wait(0.9)
	_c("the bakery's lights bought (%dc), count %d" % [cl0 - Game.coins, xl.count()], cl0 - Game.coins == 150 and xl.count() == 1)
	var tree = null
	var bestd := 1e9
	for el in m.god.els:
		if el.scenery and Forage.is_tree(str(el.kind)) and not el.cut and not el.deleted:
			var d: float = Vector2(el.xf.origin.x, el.xf.origin.z).distance_to(Vector2(bg.x, bg.z))
			if d < bestd and d > 3.0:
				bestd = d
				tree = el
	_c("a tree was found (%.0f m from the bakery)" % bestd, tree != null)
	var tg := Vector3(tree.xf.origin.x + 1.0, 0, tree.xf.origin.z)
	m.player.position = tg + Vector3(0, 0, 2)
	var trows: Array = (m.ground_actions(tg) as Array).filter(func(r): return str(r["id"]) == "xmas_tree_g")
	_c("the ground ring offers lights for that tree", trows.size() == 1 and bool(trows[0]["enabled"]))
	var cl1: int = Game.coins
	m._ground_action("xmas_tree_g", tg, tg)
	await m._wait(0.9)
	_c("the tree is lit (%dc), two strings in all" % (cl1 - Game.coins), cl1 - Game.coins == int(xl.cfg.get("tree_price", 40)) and xl.count() == 2)
	var tour_lights: float = rv.tourism()
	_c("the lights raised the town's reputation (%.2f -> %.2f) and tourism (%.2f -> %.2f)" % [rep0, m.reputation.score(), t_none, tour_lights],
		m.reputation.score() > rep0 and tour_lights > t_none)
	# night, from the game's camera
	Game.hour = 20.5
	var bn: Node3D = bk["node"]
	await _look_at(bn, 16.0, 25.0)
	await m._shot("99_revival_all_lights.png")
	Game.hour = 11.0

	# tourists: Theo first, a sweater sold to him
	await _next_day()
	_c("day %d: Theo arrives first (flags theo %s, hank %s)" % [Game.day, str(Game.flag("tourist_theo")), str(Game.flag("tourist_hank"))],
		Game.flag("tourist_theo") == true and Game.flag("tourist_hank") != true and Game.day == S + 1)
	Game.hour = 11.0
	tf._last_now = tf.now_h()
	tf.place_all()
	await m._wait(1.2)
	var theo = tf.find("tf_theo")
	_c("he wants a sweater (the pin's flag %s) and is on the Objectives (%s)" % [str(Game.flag("tf_want_tf_theo")), str(_obj_ids().has("tourist_theo"))],
		theo != null and int(Game.flag("tf_want_tf_theo", -1)) == Game.day and tf.wants(theo) and _obj_ids().has("tourist_theo"))
	var tour1: float = rv.tourism()
	var coins_t: int = Game.coins
	var swi: int = 0
	var sold: bool = m.sell_sweater_to(theo, swi, int(m.sale.fair(int(Game.sweaters[swi]), Game.tier_of(swi))))
	m.hud.hide_dialogue()
	_c("a sweater sold to Theo (+%dc): he has one of hers now, his want ends and he leaves the list" % (Game.coins - coins_t), sold and tr.dressed("theo") and not tf.wants(theo) and not _obj_ids().has("tourist_theo"))
	_c("tourism rose with Theo here (%.2f -> %.2f)" % [t_none + (tour_lights - t_none), tour1], tour1 > tour_lights - 0.0001 and tour1 >= 1.0)
	_say("tourists", "day %d tourism %.2f, tourists %d, lights %d" % [Game.day, tour1, tr.count(), xl.count()])
	var arrivals := {"theo": Game.day}
	while Game.day < S + 7:
		await _next_day()
		for id in ["hank", "dev", "marcus"]:
			if Game.flag("tourist_" + id) == true and not arrivals.has(id):
				arrivals[id] = Game.day
	_c("tourists come every two days: %s (Theo S+1, Hank S+3, Dev S+5, Marcus S+7)" % str(arrivals), arrivals.get("hank") == S + 3 and arrivals.get("dev") == S + 5 and arrivals.get("marcus") == S + 7 and tr.count() == 4)
	var tour4: float = rv.tourism()
	_c("tourism rose again as each came (%.2f)" % tour4, tour4 > tour1)

	# ---- 6. the first vote: waits for Wren's confession, then is lost -------------------------------------------------
	_c("day %d, vote day: nothing held while Wren's confession is still to come (a2_truth_told %s, vote_n %s)" % [Game.day, str(Game.flag("a2_truth_told")), str(Game.flags.get("vote_n"))],
		Game.day == tv.next_day() and Game.flag("a2_truth_told") != true and int(Game.flags.get("vote_n", 0)) == 0 and not tv.due())
	var p0: Dictionary = tv.preview()
	_c("the count uses the real figures: restored %d (count %d), reputation %d (level %d), friends/helpers per the data" % [int(p0["parts"][1][1]), rv.count(), int(p0["parts"][2][1]), m.reputation.level()],
		int(p0["parts"][1][1]) == mini(7, rv.count()) and int(p0["parts"][2][1]) == mini(5, m.reputation.level()))
	Game.set_flag("a2_truth_told")
	Game.hour = 11.0
	await m._wait(1.0)
	await _until_free(120.0)
	await m._wait(0.6)
	_c("Wren's confession done, the vote is held: Nora %s to Wren %s (need %d), lost, vote_n %s, the next vote day %d" % [str(Game.flags.get("vote_last_nora")), str(Game.flags.get("vote_last_wren")), int(p0["need"]), str(Game.flags.get("vote_n")), tv.next_day()],
		int(Game.flags.get("vote_n", 0)) == 1 and Game.flag("vote_won") != true and int(Game.flags.get("vote_last_nora", 99)) == int(p0["nora"]) and int(p0["nora"]) < int(p0["need"]) \
		and tv.next_day() == Game.day + 28 and Game.flag("a3_mayor") != true)
	_say("vote1", "day %d: Nora %s, Wren %s, parts %s" % [Game.day, str(Game.flags.get("vote_last_nora")), str(Game.flags.get("vote_last_wren")), tv.parts_text(p0)])
	var lost_day: int = Game.day

	# ---- 7. fix up the rest, win friends, call the early vote -------------------------------------------------------------
	var restore_ok := true
	for id in rv.ids():
		if int(rv.B(id).get("price", 0)) <= 0 or rv.restored(id):
			continue
		var kp := str(rv.B(id).get("keeper", ""))
		if kp != "":
			var kv = m._villager(kp)
			m._villager_action(kv, "revival_fix:" + id)
		else:
			var nd: Node3D = rv.building_node(id)
			var g: Vector3 = nd.global_position + Vector3(0, 0, 2.0) if id == "stall" else Town.FOUNTAIN + Vector3(2.5, 0, 0)
			m.player.position = g
			m._ground_action("revival_fix:" + id, g, g)
		await m._wait(0.5)
		m.hud.hide_dialogue()
		restore_ok = restore_ok and rv.restored(id)
	await m._wait(1.2)
	_c("every business fixed up through its row (count %d of 7), revival_all %s, town_rundown %s" % [rv.count(), str(Game.flag("revival_all")), str(Game.flag("town_rundown"))],
		restore_ok and rv.count() == 7 and Game.flag("revival_all") == true and Game.flag("revival_three") == true and Game.flag("town_rundown") == false)
	_hearts(6, 4)
	var p1: Dictionary = tv.preview()
	var why: String = tv.early_why()
	_c("the count is %d of %d now; a vote lost doesn't hold the early vote back (only an early vote waits a week): Barbara's row is live (%s)" % [int(p1["nora"]), int(p1["need"]), why],
		int(p1["nora"]) >= int(p1["need"]) and why == "" and _rows(m._villager("barbara"), "town_vote_early").size() == 1 and bool(_rows(m._villager("barbara"), "town_vote_early")[0]["enabled"]))
	var inc_before: int = _expected(Game.day + 1)
	await _next_day() # a day on, as a player would
	var erow: Array = _rows(m._villager("barbara"), "town_vote_early")
	_c("a day on, her menu offers it live (%s)" % str(erow.map(func(r): return r["label"])), erow.size() == 1 and bool(erow[0]["enabled"]) and tv.early_why() == "")
	_c("the Objectives point to Barbara (%s)" % str(_obj_ids().has("town_vote:early")), _obj_ids().has("town_vote:early"))
	m._villager_action(m._villager("barbara"), "town_vote_early")
	await m._wait(0.8)
	await _until_free(120.0)
	await m._wait(0.8)
	_c("the early vote is won (Nora %s of %s): vote_won, a3_mayor, route '%s', a3_win_any, town_mayor_day, the count scenes' flags" % [str(Game.flags.get("vote_last_nora")), str(Game.flags.get("vote_last_wren")), str(Game.flag("a3_mayor_route"))],
		Game.flag("vote_won") == true and Game.flag("a3_mayor") == true and str(Game.flag("a3_mayor_route")) == "elected" and Game.flag("a3_win_any") == true \
		and Game.flags.has("town_mayor_day") and int(Game.flags.get("vote_n", 0)) == 2 and Game.flag("a3_mayor_asked") == true)
	await m._wait(1.4)
	_c("the Mayor's Office is restored free (restored %s, count still %d)" % [str(rv.restored("mayor")), rv.count()], rv.restored("mayor") and rv.count() == 7)
	_c("no more votes, and the vote leaves the Objectives (%s)" % str(_obj_ids().filter(func(i): return i.begins_with("town_vote"))), not tv.due() and _obj_ids().filter(func(i): return i.begins_with("town_vote")).is_empty())
	var bar = m._villager("barbara")
	_c("Barbara's vote rows are gone", _rows(bar, "town_vote").is_empty())
	# a look at the square and the panel
	tv.open_panel()
	await m._wait(0.6)
	m._set_cam_lock(false)
	m.cam_target = Vector3(Town.FOUNTAIN.x, 1.0, Town.FOUNTAIN.z - 2.0)
	m.cam_dist = 36.0
	m.cam_yaw_goal = deg_to_rad(20.0)
	m.cam_yaw = m.cam_yaw_goal
	m.player.position = Town.FOUNTAIN + Vector3(6, 0, 6)
	Game.hour = 12.0
	await m._wait(1.6)
	await m._shot("99_revival_all_vote.png")
	tv.close()

	# ---- 8. the morning with everything --------------------------------------------------------------------------------
	var day_f: int = Game.day + 1
	var want_f: int = _expected(day_f)
	var tour_f: float = rv.tourism()
	var coins_f: int = Game.coins
	await _next_day(7.0)
	var tkf: Dictionary = rv.st()["takings"]
	rv._ensure_card()
	var cardf: String = EmpireGoals.ledger_text()
	_say("final", "day %d: coins %d -> %d, takings %s (expected %d), tourism %.2f (first morning %.2f), tourists %d, lights %d, rep level %d, first morning's expected %d" \
		% [Game.day, coins_f, Game.coins, str(tkf.get("coins")), want_f, tour_f, 1.0, tr.count(), xl.count(), m.reputation.level(), inc_before])
	_c("the morning pays all seven shares at the grown tourism (%d, expected %d at %.2f) and is far over the first morning (%d)" % [int(tkf.get("coins", -1)), want_f, tour_f, want1],
		int(tkf.get("coins", -1)) == want_f and want_f > want1 * 3 and Game.coins >= coins_f + want_f)
	_c("the card lists the bakery and the others, with tourism '%.1f'" % tour_f, cardf.contains("Heart Bakery") and cardf.contains("Cafe") and cardf.contains("Yarn Barn"))
	_c("tourism: tourists, lights, reputation and level all count (%.2f > the arrival's 1.00)" % tour_f, tour_f > 1.3)
	# the lights: still strung, the tree lit
	_c("the lights are still up and counted (%d)" % xl.count(), xl.count() == 2)
	# act 3's contract through the whole save
	var flags_keys := ["revival_n", "revival_all", "vote_won", "a3_mayor", "first_snow_done", "tourists_n", "town_mayor_day", "winter_storm_seen"]
	var snap := {}
	for k in flags_keys:
		snap[k] = Game.flags.get(k)
	var d: Dictionary = Game.to_dict()
	var back: Variant = JSON.parse_string(JSON.stringify(d))
	var same := false
	if back is Dictionary:
		var keep_f: Dictionary = Game.flags.duplicate(true)
		Game.from_dict(back)
		await m._wait(0.6)
		var a: Dictionary = JSON.parse_string(JSON.stringify(Game.flags))
		var b: Dictionary = JSON.parse_string(JSON.stringify(keep_f))
		var diff: Array = []
		for k in a.keys() + b.keys():
			if k != "play_secs" and JSON.stringify(a.get(k)) != JSON.stringify(b.get(k)) and not k in diff:
				diff.append(k)
		same = diff.is_empty()
		if not same:
			print("REVIVAL_ALL save diff: ", str(diff.map(func(k): return "%s: %s -> %s" % [k, str(b.get(k)).left(80), str(a.get(k)).left(80)])))
		var kept := true
		for k in flags_keys:
			kept = kept and JSON.stringify(JSON.parse_string(JSON.stringify(Game.flags.get(k)))) == JSON.stringify(JSON.parse_string(JSON.stringify(snap[k])))
		_c("a JSON save and load keeps the revival flags (%s)" % str(snap), kept)
	_c("a JSON round trip gives the same flags", same)

	# ---- put it back ---------------------------------------------------------------------------------------------------
	tf.clear()
	Game.flags = keep["flags"]
	Game.day = keep["day"]
	Game.hour = keep["hour"]
	Game.coins = keep["coins"]
	Game.time_running = keep["clock"]
	Game.act = keep["act"]
	Game.friends = keep["friends"]
	Game.inv = keep["inv"]
	Game.sweaters = keep["sw"]
	Game.sweater_tiers = keep["swt"]
	Game.sweater_designs = keep["swd"]
	Game.sweater_fibres = keep["swf"]
	m.story.auto = keep["auto"]
	m.story.auto_line = keep["line"]
	m.player.position = keep["pos"]
	m.cam_target = m.player.position
	m.goals.sync_act()
	m.act_frame.apply_model()
	var ons: Array = keep["ons"]
	Objectives.on = ons[0]
	EmpireGoals.on = ons[1]
	Tutorial.on = ons[2]
	Reputation.on = ons[3]
	Saga2.on = ons[4]
	Weather.on = ons[5]
	m.story.auto_choices = []
