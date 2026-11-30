extends RefCounted
## --only=workers: the grannies and kids she hires (scripts/workers.gd, data/workers.json, 2026-11-30).
## Nobody downtown before Act 2; in Act 2 a granny and a kid in town in their own models (real eyes,
## SitKnit and Work among their loops); asking a granny, her fee, hiring her (the shelter paid, built on
## the farm, the next granny turning up downtown); her walking over and sitting down; wool given, a knit
## started that takes the data's hours, a fibre knit taking longer and coming out at its floor; the clock
## passing and the sweater in the wardrobe with its fibre, the toast; a full wardrobe holding it back until
## there's room; her share taken when one of hers sells, and none when Nora's own sells; a kid hired for
## the wage, the next kid downtown, the kid walking to a woolly sheep, kneeling, shearing it and carrying
## the wool to the granny; the morning's wage, and a kid who isn't paid going home; a shelter left empty
## taking the next granny for nothing; the state rebuilt from the flags (a load).
## Needles and food (2026-11-30): no knitting before Nora buys her a pair, the pair in her hands while
## she knits, a belly lasting the data's hours, a hungry granny's sweater waiting and a hungry kid
## shearing nothing, the meter over their heads, feeding from her bag, the act skip.
## Saves 91_workers_needles.png, 91_workers_hungry.png, 91_workers_downtown.png, 91_workers_shelter.png, 91_workers_knitting.png, 91_workers_kid.png
## and 91_workers_carry.png. Leaves the flags, the act, her things and coins as it found them.

const Workers = preload("res://scripts/workers.gd")

var m: Node


func _look(at: Vector3, dist: float, pitch: float, secs := 1.5) -> void: # pitch in degrees, as cam_glide takes it
	m.hud.hide_dialogue()
	m.cam_glide = {"pos": at, "dist": dist, "pitch": pitch}
	await m._wait(secs)


func run(main: Node) -> void:
	m = main
	var wk = m.workers
	var keep := {"flags": Game.flags.duplicate(true), "inv": Game.inv.duplicate(true), "coins": Game.coins, "day": Game.day,
		"hour": Game.hour, "clock": Game.time_running, "act": Game.act, "pos": m.player.position,
		"sweaters": Game.sweaters.duplicate(), "designs": Game.sweater_designs.duplicate(), "fibres": Game.sweater_fibres.duplicate()}
	Game.time_running = false
	Game.hour = 10.0
	m.hud.hide_dialogue()
	Game.flags.erase("workers")
	Workers.on = true

	# --- nobody before Act 2
	Game.act = 1
	wk.sync()
	m._check("no hired hands downtown in Act 1 (%d)" % wk.people.size(), wk.people.is_empty())

	# --- Act 2: a granny and a kid downtown
	Game.act = 2
	wk.sync()
	var g = wk.people.get("wk_granny_0")
	var k = wk.people.get("wk_kid_0")
	m._check("in Act 2 a granny and a kid wait downtown (%s)" % str(wk.people.keys()), g != null and k != null and wk.people.size() == 2)
	var loops_ok := true
	for w in [g, k]:
		if w == null or w.body == null or w.body.anim == null:
			loops_ok = false
			continue
		for l in ["Idle", "Walk", "Talk", "SitIdle", "SitKnit", "Work"]:
			if not w.body.anim.has_animation(l):
				loops_ok = false
	m._check("each wears its own model with our loops (Idle, Walk, Talk, SitIdle, SitKnit, Work) and real eyes (%s, %s)" % [g.look if g else "-", k.look if k else "-"],
		loops_ok and g.body.face != null and k.body.face != null)
	m._check("both stand in town on open ground", g != null and m._walkable(m._cell(g.position)) and m._walkable(m._cell(k.position)))
	if g == null or k == null:
		_restore(keep)
		return
	m.player.position = m._open_near(g.position + Vector3(1.6, 0, 1.6), 3.0)
	await _look(g.position + Vector3(0, 0.8, 0), 6.5, 18.0, 2.5)
	await m._shot("91_workers_downtown.png")

	# --- hiring a granny
	var rows: Array = wk.actions(g).map(func(r): return r["id"])
	m._check("a granny's menu: Talk and Ask, no Hire before asking (%s)" % str(rows), rows == ["talk", "ask"])
	wk.action(g, "ask")
	var share: float = wk.share_of("wk_granny_0")
	var hire_row: Dictionary = wk.actions(g).filter(func(r): return r["id"] == "hire")[0]
	m._check("asked, she names her share (%d%%) and the hire row shows it with the shelter's price (%s)" % [int(share * 100), hire_row["label"]],
		share >= 0.15 and share <= 0.3 and str(hire_row["label"]).contains("%d%%" % int(roundf(share * 100))) and str(hire_row["label"]).contains("600c"))
	Game.coins = 100
	m._check("the hire row is greyed while she's short of the shelter", not bool(wk.actions(g).filter(func(r): return r["id"] == "hire")[0]["enabled"]))
	Game.coins = 2000
	wk.action(g, "hire")
	wk.sync()
	var rec: Dictionary = wk.record("wk_granny_0")
	m._check("hired: 600c paid, her record kept with a shelter (%d coins left, %d shelters)" % [Game.coins, wk.nooks.size()],
		Game.coins == 1400 and not rec.is_empty() and wk.nooks.size() == 1)
	var nook: Node3D = wk.nooks[0] if not wk.nooks.is_empty() else null
	m._check("her shelter stands on the farm, out of the pens (%s)" % str(nook.global_position if nook else null),
		nook != null and m.LOT.has_point(Vector2(nook.global_position.x, nook.global_position.z)) and not wk._pen_rect().has_point(Vector2(nook.global_position.x, nook.global_position.z)))
	m._check("the next granny turns up downtown (%s)" % str(wk.people.keys()), wk.people.has("wk_granny_1") and not wk.people["wk_granny_1"].hired)
	# she walks over; put her there for the check
	g.global_position = Vector3(nook.global_position.x, 0, nook.global_position.z) + Vector3(0.01, 0, 0)
	g.position = g.global_position
	await m._wait(0.6)
	m._check("she sits in her shelter's rocking chair (%s, %s)" % [g.state, g.anim_override], g.state == "seated" and g.anim_override == "SitIdle" and absf(g.position.y - wk.SEAT_Y) < 0.05)

	# --- knitting
	Game.inv["wool"] = 10
	var row_ids: Array = wk.actions(g).map(func(r): return r["id"])
	m._check("her menu: what she's doing, give wool, talk, let her go (%s)" % str(row_ids), row_ids.has("give_wool") and row_ids.has("dismiss"))
	wk.action(g, "give_wool")
	rec = wk.record("wk_granny_0")
	var np: int = wk.needles_price()
	var c_n := Game.coins
	var no_start: bool = (rec.get("knit", {}) as Dictionary).is_empty() and not wk.has_needles(rec) and row_ids.has("needles")
	var asks: Array = wk.wants().map(func(x): return str(x["id"]))
	wk.action(g, "needles")
	m.hud.hide_dialogue()
	rec = wk.record("wk_granny_0")
	m._check("without needles she holds the wool and doesn't start, and the Objectives list says so (%s, %s); a pair bought for %dc (%d -> %d) and the row is gone" % [no_start, str(asks), np, c_n, Game.coins],
		no_start and asks == ["needles:wk_granny_0"] and wk.has_needles(rec) and Game.coins == c_n - np and not wk.actions(g).map(func(r): return r["id"]).has("needles") and wk.wants().is_empty())
	var kn: Dictionary = rec.get("knit", {})
	m._check("with needles, the 3 wool given start a sweater that takes the data's wool hours (%s)" % str(kn),
		Game.count("wool") == 7 and not kn.is_empty() and is_equal_approx(float(kn["until"]) - float(kn["from"]), float(wk.cfg("granny", "hours", {})["wool"])))
	await m._wait(0.6)
	m._check("knitting, she plays SitKnit", g.anim_override == "SitKnit")
	var nd: Node3D = g.get_node_or_null("Needles")
	var hands_mid: Vector3 = g.global_position
	if g.body.skeleton:
		var sk: Skeleton3D = g.body.skeleton
		hands_mid = ((sk.global_transform * sk.get_bone_global_pose(sk.find_bone("LeftHand"))).origin + (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightHand"))).origin) * 0.5
	m._check("her needles are in her hands while she knits: the real pair, between her two hands (%.2f m from the middle)" % (nd.global_position.distance_to(hands_mid) if nd else -1.0),
		nd != null and nd.visible and nd.get_child_count() > 0 and nd.global_position.distance_to(hands_mid) < 0.15)
	m.player.position = m._open_near(nook.global_position + Vector3(0, 0, 2.2), 2.0)
	await _look(nook.global_position + Vector3(0, 1.0, 0), 7.0, 24.0, 2.5)
	await m._shot("91_workers_shelter.png")
	var yaw0: float = m.cam_yaw_goal
	m._check("seated, she faces the way her chair does after being talked to (%.2f, %.2f)" % [g.rotation.y, nook.rotation.y], absf(angle_difference(g.rotation.y, nook.rotation.y)) < 0.05)
	m.cam_yaw_goal = nook.rotation.y # from in front of her chair
	await _look(g.global_position + Vector3(0, 0.6, 0), 4.2, 16.0, 2.0)
	await m._shot("91_workers_knitting.png")
	await _look(g.global_position + Vector3(0, 0.1, 0), 3.0, 20.0, 2.0)
	await m._shot("91_workers_needles.png")
	m.cam_yaw_goal = yaw0
	Game.coins += np # the rest of the check counts coins from the shelter's price
	var n0 := Game.sweaters.size()
	Game.hour += float(wk.cfg("granny", "hours", {})["wool"]) + 0.1
	wk._knit_all()
	m._check("the hours passed, the sweater is in her wardrobe at least at the granny's skill (%d -> %d, quality %d >= %d)" % [n0, Game.sweaters.size(), int(Game.sweaters[-1]) if Game.sweaters.size() > n0 else 0, int(rec["skill"])],
		Game.sweaters.size() == n0 + 1 and int(Game.sweaters[-1]) >= int(rec["skill"]) and (wk.st()["made"] as Array).size() == 1)
	# a fibre knit
	Game.inv["angora"] = 1
	wk.action(g, "give_fibre:angora") # the fibre first: with 3 wool she'd start a plain one
	wk.action(g, "give_wool")
	wk._knit_all()
	rec = wk.record("wk_granny_0")
	kn = rec.get("knit", {})
	var fibre_hours: float = wk.knit_hours("angora")
	m._check("angora given: her next is an angora sweater that takes longer (%.0f h against %.0f)" % [fibre_hours, wk.knit_hours("")],
		not kn.is_empty() and str(kn["fibre"]) == "angora" and fibre_hours > wk.knit_hours("") and int(kn["q"]) >= m.wildlife.knit_floor("angora"))
	Game.hour += fibre_hours + 0.1
	wk._knit_all()
	m._check("it comes out with its fibre, in the wardrobe (%s)" % str(Game.sweater_fibres[-1]), str(Game.sweater_fibres[-1]) == "angora")

	# --- hunger: a belly lasts the data's hours; hungry, the sweater on her needles waits
	var span: float = float(wk.food("hours", 48.0))
	for f in ["turnip", "pumpkin", "pastry"]:
		Game.inv[f] = 0
	rec = wk.record("wk_granny_0")
	rec["fed_at"] = Workers.now_h()
	rec["wool"] = 3
	rec["knit"] = {}
	wk._knit_all()
	kn = rec.get("knit", {})
	var until0: float = float(kn.get("until", 0.0))
	var full0: float = wk.fullness(rec)
	var t_keep := [Game.day, Game.hour]
	Game.hour += 2.0
	wk._hunger_all()
	var half_meter: float = wk.fullness(rec)
	rec["fed_at"] = Workers.now_h() - span + 1.0 # an hour of belly left
	Game.hour += 4.0 # one hour fed, three hungry
	wk._hunger_all()
	wk._knit_all()
	kn = rec.get("knit", {})
	m._check("just fed she's full (%.2f), two hours on a little less (%.2f); hungry, her sweater waits: three hungry hours push it on three (%.1f -> %.1f)" % [full0, half_meter, until0, float(kn.get("until", 0.0))],
		full0 > 0.99 and half_meter < full0 and half_meter > 0.9 and wk.hungry(rec) and is_equal_approx(float(kn.get("until", 0.0)), until0 + 3.0))
	await m._wait(0.7)
	var hm: Node3D = g.get_node_or_null("Hunger")
	var feed_ids: Array = wk.actions(g).map(func(r): return r["id"])
	m._check("hungry: she stops knitting (%s), the meter over her head says so (%s), her menu and the Objectives list too (%s, %s)" % [g.anim_override, (hm.get_child(0) as Label3D).text if hm else "-", str(wk.actions(g)[0]["label"]), str(wk.wants().map(func(x): return x["id"]))],
		g.anim_override == "SitIdle" and hm != null and hm.visible and (hm.get_child(0) as Label3D).text == "Hungry!" and str(wk.actions(g)[0]["label"]).contains("hungry")
		and wk.wants().map(func(x): return str(x["id"])) == ["feed:wk_granny_0"] and not feed_ids.any(func(i): return str(i).begins_with("feed:")))
	m.cam_yaw_goal = nook.rotation.y
	await _look(g.global_position + Vector3(0, 1.0, 0), 4.6, 14.0, 1.6)
	await m._shot("91_workers_hungry.png")
	m.cam_yaw_goal = yaw0
	Game.inv["turnip"] = 1
	Game.inv["pastry"] = 1
	wk.action(g, "feed:turnip")
	m.hud.hide_dialogue()
	var after_turnip: float = wk.fullness(rec)
	wk.action(g, "feed:pastry")
	m.hud.hide_dialogue()
	await m._wait(0.7)
	m._check("a turnip fills half (%.2f), a pastry the rest (%.2f), both out of her bag, and she knits again (%s) with no feed row while she's full" % [after_turnip, wk.fullness(rec), g.anim_override],
		absf(after_turnip - 0.5) < 0.02 and wk.fullness(rec) > 0.99 and Game.count("turnip") == 0 and Game.count("pastry") == 0 and g.anim_override == "SitKnit"
		and not wk.actions(g).any(func(r): return str(r["id"]).begins_with("feed:")) and wk.wants().is_empty())
	var fed0: float = float(rec["fed_at"])
	wk.shift_days(28)
	var moved: bool = is_equal_approx(float(rec["fed_at"]), fed0 + 28 * 24.0)
	wk.shift_days(-28)
	m._check("an act skip moves her belly and her sweater on with it (%s)" % moved, moved)
	rec["knit"] = {}
	rec["wool"] = 0
	Game.day = t_keep[0]
	Game.hour = t_keep[1]
	rec["fed_at"] = Workers.now_h()

	# --- the wardrobe cap
	var cap: int = wk.capacity()
	m._check("each wardrobe holds 10 (%d wardrobes, room for %d)" % [wk.wardrobes(), cap], cap == wk.wardrobes() * 10)
	while Game.sweaters.size() < cap:
		Game.add_sweater(1)
	rec = wk.record("wk_granny_0")
	rec["knit"] = {"fibre": "", "q": 2, "from": Workers.now_h() - 7.0, "until": Workers.now_h() - 0.1}
	wk._knit_all()
	rec = wk.record("wk_granny_0")
	m._check("wardrobes full: the finished sweater waits with her (%d of %d, %d waiting)" % [Game.sweaters.size(), cap, (rec["done"] as Array).size()],
		Game.sweaters.size() == cap and (rec["done"] as Array).size() == 1)
	var waits: bool = str(wk.actions(g)[0]["label"]).contains("wardrobes are full")
	Game.remove_sweater(0)
	wk._knit_all()
	m._check("her menu says so, and once there's room it goes in (%s)" % str(waits), waits and (rec["done"] as Array).is_empty() and Game.sweaters.size() == cap)
	while Game.sweaters.size() > n0 + 2: # back to as many as before the fillers
		Game.remove_sweater(Game.sweaters.size() - 1)
	wk._reconcile()
	wk.st()["pending"] = [] # the fillers and the ones taken out above aren't sales

	Game.hour = 22.0 # the knits above ran the clock on: nobody waits downtown after dark
	wk.sync()
	var night: Array = wk.people.keys().filter(func(id): return not wk.people[id].hired)
	Game.hour = 10.0
	wk.sync()
	var day: Array = wk.people.keys().filter(func(id): return not wk.people[id].hired)
	m._check("after dark nobody waits downtown (%s), by day they're back (%s)" % [str(night), str(day)], night.is_empty() and day.size() == 2)
	k = wk.people.get("wk_kid_0") # the night sent the old one home: this is the one waiting now
	# --- her share
	var v = m.villagers[0]
	var mine_i := -1
	rec = wk.record("wk_granny_0")
	(rec["done"] as Array).append({"q": 2, "fibre": ""}) # one more of hers, just finished
	wk._knit_all()
	var made: Array = (wk.st()["made"] as Array).slice(-1)
	for i in Game.sweaters.size():
		if str(Game.sweater_designs[i]) == str(made[0]["design"]) and int(Game.sweaters[i]) == int(made[0]["q"]):
			mine_i = i
	var c0 := Game.coins
	m.sell_sweater_to(v, mine_i, 100, "face")
	var cut := int(roundf(100.0 * float(made[0]["share"])))
	m._check("one of hers sold for 100c: she takes her %dc (%d -> %d)" % [cut, c0, Game.coins], Game.coins == c0 + 100 - cut and int(wk.st().get("cuts", 0)) == cut)
	Game.add_sweater(3, "")
	c0 = Game.coins
	m.sell_sweater_to(v, Game.sweaters.size() - 1, 100, "face")
	m._check("Nora's own sold: nothing taken (%d -> %d)" % [c0, Game.coins], Game.coins == c0 + 100)

	# --- a kid
	var k_rows: Array = wk.actions(k).map(func(r): return r["id"])
	wk.action(k, "ask")
	c0 = Game.coins
	wk.action(k, "hire")
	wk.sync()
	m._check("a kid: asked, hired for %dc, paid today (%s)" % [wk.wage(), str(k_rows)], k_rows == ["talk", "ask"] and Game.coins == c0 - wk.wage() and not wk.record("wk_kid_0").is_empty())
	m._check("the next kid turns up downtown (%s)" % str(wk.people.keys()), wk.people.has("wk_kid_1"))
	var spot: Vector3 = wk._kid_spot(k)
	k.position = spot
	k.dest = spot
	k.state = "idle"
	k.settle_at(spot)
	var sheep: Node3D = null
	for s in m.sheep_list:
		if is_instance_valid(s) and s.visible:
			s.wool = 0.2 if sheep != null else 1.0
			if sheep == null:
				sheep = s
	rec = wk.record("wk_granny_0")
	rec["wool"] = 0
	rec["knit"] = {}
	var wool0 := Game.count("wool")
	m._check("there's a woolly sheep in the pen", sheep != null and sheep.is_woolly())
	rec["fed_at"] = Workers.now_h()
	var krec: Dictionary = wk.record("wk_kid_0")
	krec["fed_at"] = Workers.now_h() - float(wk.food("hours", 48.0)) - 1.0
	await m._wait(2.0)
	var idle_hungry: bool = k.state == "idle" and sheep.is_woolly() and str(wk.actions(k)[0]["label"]).contains("hungry")
	Game.inv["pastry"] = 1
	wk.action(k, "feed:pastry")
	m.hud.hide_dialogue()
	m._check("a hungry kid shears nothing (%s); fed a pastry, off they go (%.2f)" % [idle_hungry, wk.fullness(krec)], idle_hungry and wk.fullness(krec) > 0.99)
	await _look(spot, 7.0, 28.0, 0.5)
	var t := 0.0
	var saw_work := false
	var shot_work := false
	while t < 60.0 and (sheep != null and sheep.is_woolly()):
		await m._wait(0.25)
		t += 0.25
		m.cam_glide = {"pos": k.global_position + Vector3(0, 0.5, 0), "dist": 5.5, "pitch": 26.0}
		if k.anim_override == "Work":
			saw_work = true
			if not shot_work:
				shot_work = true
				m.hud.hide_dialogue()
				await m._wait(0.6)
				await m._shot("91_workers_kid.png")
	m._check("the kid walks to the woolly sheep, kneels (Work) and shears it (%.1f s)" % t, saw_work and sheep != null and not sheep.is_woolly())
	var t2 := 0.0
	var shot_carry := false
	while t2 < 60.0 and int(wk.record("wk_granny_0").get("wool", 0)) < 2:
		await m._wait(0.25)
		t2 += 0.25
		m.cam_glide = {"pos": k.global_position + Vector3(0, 0.5, 0), "dist": 5.5, "pitch": 26.0}
		if not shot_carry and k.state == "carrying" and t2 > 2.0:
			shot_carry = true
			await m._shot("91_workers_carry.png")
	rec = wk.record("wk_granny_0")
	m._check("and carries the 2 wool to the granny, not into Nora's basket (%.1f s, granny has %d wool, Nora %d -> %d)" % [t2, int(rec.get("wool", 0)), wool0, Game.count("wool")],
		int(rec.get("wool", 0)) == 2 and Game.count("wool") == wool0)

	# --- wages
	Game.coins = 500
	Game.day += 1
	Game.day_started.emit(Game.day)
	m._check("the next morning the kid is paid (%d)" % Game.coins, Game.coins == 500 - wk.wage() and not wk.record("wk_kid_0").is_empty())
	Game.coins = 5
	Game.day += 1
	Game.day_started.emit(Game.day)
	wk.sync()
	m._check("a morning she can't pay, the kid goes home", wk.record("wk_kid_0").is_empty() and not wk.people.has("wk_kid_0"))

	# --- an empty shelter, more grannies, a load
	wk.dismiss("wk_granny_0")
	wk.sync()
	m._check("a granny let go: her yarn comes back and her shelter stands empty (%d free)" % wk.free_nook(), wk.free_nook() == 0 and Game.count("wool") >= 2)
	Game.coins = 1000
	var g1 = wk.people["wk_granny_1"]
	wk.action(g1, "ask")
	m._check("the empty shelter makes the next hire free (%s)" % wk.actions(g1)[1]["label"], wk.shelter_cost() == 0)
	wk.action(g1, "hire")
	m._check("hired for nothing into the empty shelter (%d coins, %d shelters)" % [Game.coins, wk.nooks.size()], Game.coins == 1000 and wk.nooks.size() == 1)
	wk.action(wk.people["wk_granny_2"], "hire")
	wk.sync()
	m._check("another granny gets a second shelter, apart from the first (%d)" % wk.nooks.size(), wk.nooks.size() == 2 and wk.nooks[0].global_position.distance_to(wk.nooks[1].global_position) > 3.0)
	var saved: Dictionary = Game.flags["workers"].duplicate(true)
	wk.clear()
	Game.flags["workers"] = JSON.parse_string(JSON.stringify(saved)) # a save's numbers come back as floats
	wk.sync()
	m._check("a load builds them all again from the flags (%d people, %d shelters)" % [wk.people.size(), wk.nooks.size()],
		wk.people.has("wk_granny_1") and wk.people.has("wk_granny_2") and wk.people["wk_granny_1"].hired and wk.nooks.size() == 2)

	wk.clear()
	_restore(keep)


func _restore(keep: Dictionary) -> void:
	Workers.on = false
	m.workers.clear()
	Game.flags = keep["flags"]
	Game.inv = keep["inv"]
	Game.coins = keep["coins"]
	Game.day = keep["day"]
	Game.hour = keep["hour"]
	Game.time_running = keep["clock"]
	Game.act = keep["act"]
	Game.sweaters = keep["sweaters"]
	Game.sweater_designs = keep["designs"]
	Game.sweater_fibres = keep["fibres"]
	m.player.position = keep["pos"]
	m.cam_glide = {}
	m.hud.hide_dialogue()
