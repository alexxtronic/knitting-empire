extends RefCounted
## --only=workers: the grannies and kids she hires (scripts/workers.gd, data/workers.json, 2026-11-30).
## Nobody downtown before Act 2; in Act 2 a granny and a kid in town in their own models (real eyes,
## SitKnit and Work among their loops); asking a granny, her fee, hiring her (refused until a chair of her own
## stands in Nora's house, the next granny turning up downtown); her walking over and sitting down; wool given, a knit
## started that takes the data's hours, a fibre knit taking longer and coming out at its floor; the clock
## passing and the sweater in the wardrobe with its fibre, the toast; a full wardrobe holding it back until
## there's room; her share taken when one of hers sells, and none when Nora's own sells; a kid hired for
## the wage, the next kid downtown, the kid walking to a woolly sheep, kneeling, shearing it and carrying
## the wool to the granny; the morning's wage, and a kid who isn't paid going home; a freed chair
## taking the next granny, a chair moved and carried outside; the state rebuilt from the flags (a load).
## Needles and food (2026-11-30): no knitting before Nora buys her a pair, the pair in her hands while
## she knits, a belly lasting the data's hours, a hungry granny's sweater waiting and a hungry kid
## shearing nothing, the meter over their heads, feeding from her bag, the act skip.
## Saves 91_workers_needles.png, 91_workers_hungry.png, 91_workers_downtown.png, 91_workers_indoors.png, 91_workers_knitting.png, 91_workers_kid.png
## and 91_workers_carry.png. Leaves the flags, the act, her things and coins as it found them.

const Workers = preload("res://scripts/workers.gd")

const Catalog = preload("res://scripts/catalog.gd")
const Town = preload("res://scripts/town.gd")
var m: Node
var _added: Array = [] # chairs the check put in her house
var _parked := {} # her own extra chairs, set outside meanwhile -> where they stood


func _look(at: Vector3, dist: float, pitch: float, secs := 1.5) -> void: # pitch in degrees, as cam_glide takes it
	m.hud.hide_dialogue()
	m.cam_glide = {"pos": at, "dist": dist, "pitch": pitch}
	await m._wait(secs)


func run(main: Node) -> void:
	m = main
	var wk = m.workers
	var keep := {"flags": Game.flags.duplicate(true), "inv": Game.inv.duplicate(true), "coins": Game.coins, "day": Game.day,
		"hour": Game.hour, "clock": Game.time_running, "act": Game.act, "pos": m.player.position,
		"sweaters": Game.sweaters.duplicate(), "designs": Game.sweater_designs.duplicate(), "fibres": Game.sweater_fibres.duplicate(), "xp": Game.knit_xp}
	Game.time_running = false
	Game.hour = 10.0
	m.hud.hide_dialogue()
	Game.flags.erase("workers")
	Workers.on = true

	# --- nobody before she has knitted 30 sweaters of her own (Alex, 2026-12-06; it was Act 2)
	Game.act = 2
	Game.flags["act1_done"] = true
	Game.knit_xp = wk.unlock_knits() - 1
	wk.sync()
	m._check("no hired hands with %d sweaters knitted, even in Act 2 (%d)" % [Game.knit_xp, wk.people.size()], wk.people.is_empty())
	Game.act = 1
	Game.flags.erase("act1_done")
	Game.knit_xp = wk.unlock_knits()
	wk.sync()
	m._check("none during Act 1's guided part, %d sweaters or not (%d)" % [Game.knit_xp, wk.people.size()], wk.people.is_empty())

	# --- 30 sweaters, Act 1 done: the first granny on a park bench and the first kid beside it
	Game.flags["act1_done"] = true
	wk.sync()
	var g = wk.people.get("wk_granny_0")
	var k = wk.people.get("wk_kid_0")
	m._check("with %d sweaters knitted a granny and a kid are about, in Act 1 too (%s)" % [Game.knit_xp, str(wk.people.keys())], g != null and k != null and wk.people.size() == 2)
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
	var bench: Array = wk.meet_bench()
	if not bench.is_empty():
		var seat: Vector3 = m.townsfolk.bench_seat(bench[0], float(bench[1]))
		m._check("the first granny sits on a park bench in Maple Grove (%s, %s, %.2f m off its seat) and the kid stands beside it on open ground (%.1f m)" % [g.state, g.anim_override, g.global_position.distance_to(seat), k.position.distance_to(bench[0].global_position)],
			g.state == "bench" and g.anim_override == "SitIdle" and g.global_position.distance_to(seat) < 0.1 and k.state == "bench" and m._walkable(m._cell(k.position)) and k.position.distance_to(bench[0].global_position) < 4.5 and Town.TOWN.has_point(Vector2(bench[0].global_position.x, bench[0].global_position.z)))
		m._check("the bench is hers: no townsperson is given her end (%s)" % str(m.townsfolk._benches.get(m.townsfolk._bench_key(bench[0], float(bench[1])))), m.townsfolk._benches.get(m.townsfolk._bench_key(bench[0], float(bench[1]))) == g)
	else:
		m._check("no bench in town: both stand in town on open ground", m._walkable(m._cell(g.position)) and m._walkable(m._cell(k.position)))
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
	# a chair of her own, indoors: with only Nora's the row is greyed
	var chairs0: Array = wk.seats()
	if chairs0.is_empty():
		chairs0 = [m._spawn_furniture("rocking_chair", _indoor_spot([]), 0)]
		_added.append(chairs0[0])
	for f in chairs0.slice(1): # the layout may have more: out of doors for the check
		_parked[f] = f.position
		f.position = Vector3(-30, 0, -30)
	wk.sync()
	m._check("asked, she names her share (%d%%); with only Nora's own chair indoors the hire row is greyed and says she needs one (%s)" % [int(share * 100), hire_row["label"]],
		share >= 0.4 and share <= 0.5 and not bool(hire_row["enabled"]) and str(hire_row["label"]).contains("chair") and not wk.hire_granny("wk_granny_0"))
	var ch: Node3D = m._spawn_furniture("rocking_chair", _indoor_spot([chairs0[0].global_position]), 0)
	_added.append(ch)
	m._rebuild_grid()
	hire_row = wk.actions(g).filter(func(r): return r["id"] == "hire")[0]
	var fee: int = wk.hire_fee("granny")
	Game.coins = fee - 1
	var broke_row: Dictionary = wk.actions(g).filter(func(r): return r["id"] == "hire")[0]
	m._check("a second knitting chair put in her house, but %dc short of her %dc fee: greyed, saying so (%s)" % [1, fee, str(broke_row.get("hint", ""))],
		not bool(broke_row["enabled"]) and str(broke_row.get("hint", "")).contains("1c") and not wk.hire_granny("wk_granny_0"))
	Game.coins = 2000
	hire_row = wk.actions(g).filter(func(r): return r["id"] == "hire")[0]
	m._check("with the coins: the row offers her for %dc up front and her share (%s)" % [fee, hire_row["label"]],
		fee > 0 and bool(hire_row["enabled"]) and str(hire_row["label"]).contains("%d%%" % int(roundf(share * 100))) and str(hire_row["label"]).contains("%dc" % fee))
	wk.action(g, "hire")
	wk.sync()
	var rec: Dictionary = wk.record("wk_granny_0")
	m._check("hired: her fee paid, off the bench, her record kept, the new chair hers and Gran's left for Nora (%d coins, %s, %s)" % [Game.coins, str(rec.get("seat")), g.state],
		Game.coins == 2000 - fee and g.state != "bench" and not wk._bench_of.has("wk_granny_0") and not rec.is_empty() and wk.chair_of("wk_granny_0") == ch and wk.sitter(chairs0[0]) == null and wk.sitter(ch) == g)
	var nora_rows: Array = m._actions_for(chairs0[0]).map(func(r): return r["id"])
	var her_rows: Array = m._actions_for(ch).map(func(r): return r["id"])
	m._check("Nora's chair still knits for Nora; a click on the granny's opens the granny's menu (%s)" % str(her_rows), nora_rows.has("knit") and her_rows.has("give_wool") and not her_rows.has("knit"))
	var arm: Node3D = m._spawn_furniture("armchair", _indoor_spot([chairs0[0].global_position, ch.global_position]), 0)
	_added.append(arm)
	var arm_rows: Array = m._actions_for(arm).map(func(r): return r["id"])
	m._check("knitting is for knitting chairs: an armchair has no knit rows and seats no granny (%s; %d seats)" % [str(arm_rows), wk.seats().size()], not arm_rows.has("knit") and arm_rows.has("rest") and not wk.seats().has(arm))
	m._check("the shop sells it as the Knitting Chair, for a little more than it was (%s, %dc)" % [str(Catalog.ITEMS["rocking_chair"]["name"]), int(Catalog.ITEMS["rocking_chair"]["price"])], str(Catalog.ITEMS["rocking_chair"]["name"]) == "Knitting Chair" and int(Catalog.ITEMS["rocking_chair"]["price"]) > 180)
	m._check("her chair stands indoors (%s)" % str(ch.global_position), wk.indoors(ch.global_position))
	m._check("the next granny turns up downtown (%s)" % str(wk.people.keys()), wk.people.has("wk_granny_1") and not wk.people["wk_granny_1"].hired)
	# she walks over; put her in front of it for the check
	var stand: Vector3 = m._stand_point(ch) * Vector3(1, 0, 1)
	m._check("she sets off for it (%s)" % g.state, g.state in ["to_seat", "seated"])
	g.global_position = stand
	g.position = stand
	await m._wait(0.6)
	m._check("she sits in her chair in the house (%s, %s)" % [g.state, g.anim_override], g.state == "seated" and g.anim_override == "SitIdle" and absf(g.position.y - m._seat_point(ch).y) < 0.05)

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
	m._check("with needles, the 3 wool given start a sweater that takes a new granny's hours: the data's wool hours times slow_start (%s)" % str(kn),
		Game.count("wool") == 7 and not kn.is_empty() and absf(float(kn["until"]) - float(kn["from"]) - float(wk.cfg("granny", "hours", {})["wool"]) * float(wk.auto("slow_start", 1.0))) < 0.15)
	await m._wait(0.6)
	m._check("knitting, she plays SitKnit", g.anim_override == "SitKnit")
	var props: Node3D = g.body.props
	var hands_mid: Vector3 = g.global_position
	var fingers := 0.0
	if g.body.skeleton:
		var sk: Skeleton3D = g.body.skeleton
		hands_mid = ((sk.global_transform * sk.get_bone_global_pose(sk.find_bone("LeftHand"))).origin + (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightHand"))).origin) * 0.5
		fingers = sk.get_bone_pose_rotation(sk.find_bone("RightHandMiddle1")).angle_to(sk.get_bone_rest(sk.find_bone("RightHandMiddle1")).basis.get_rotation_quaternion())
	m._check("her needles are in her hands as Nora's are: her model's own KnitProps showing, her fingers curled round them (%.2f rad), no loose prop (%s)" % [fingers, str(g.get_node_or_null("Needles"))],
		props != null and props.visible and fingers > 0.6 and g.get_node_or_null("Needles") == null)
	var sit_mi: Array = g.body._sit_meshes
	m._check("seated, her skirt takes its seated shape, laid over her lap and hanging from her knees (the 'sit' key on)",
		not sit_mi.is_empty() and (sit_mi[0] as MeshInstance3D).get_blend_shape_value((sit_mi[0] as MeshInstance3D).find_blend_shape_by_name("sit")) > 0.99)
	m.player.position = m._stand_point(ch) * Vector3(1, 0, 1) + ch.front() * 0.5 # in the room with her, so the roof lifts
	await _look(ch.global_position + Vector3(0, 0.8, 0), 6.0, 38.0, 2.5)
	await m._shot("91_workers_indoors.png")
	m.player.position = ch.global_position + ch.front().cross(Vector3.UP) * 1.4 + ch.front() * 0.6 # beside her, out of the close-ups
	var yaw0: float = m.cam_yaw_goal
	m._check("seated, she faces the way her chair does after being talked to (%.2f, %.2f)" % [g.rotation.y, wk._seat_yaw(ch)], absf(angle_difference(g.rotation.y, wk._seat_yaw(ch))) < 0.05)
	m.cam_yaw_goal = wk._seat_yaw(ch) # from in front of her chair
	await _look(g.global_position + Vector3(0, 0.6, 0), 4.2, 16.0, 2.0)
	await m._shot("91_workers_knitting.png")
	await _look(g.global_position + Vector3(0, 0.1, 0), 3.0, 20.0, 2.0)
	await m._shot("91_workers_needles.png")
	m.cam_yaw_goal = yaw0
	Game.coins += np # the rest of the check counts coins from before the needles
	var n0 := Game.sweaters.size()
	Game.hour += float(kn["until"]) - float(kn["from"]) + 0.1
	wk._knit_all()
	m._check("the hours passed, the sweater is in her wardrobe, knitted like the autopilot from plain wool (%d -> %d, %s %d★)" % [n0, Game.sweaters.size(), Game.tier_of(Game.sweaters.size() - 1) if Game.sweaters.size() > n0 else "", int(Game.sweaters[-1]) if Game.sweaters.size() > n0 else 0],
		Game.sweaters.size() == n0 + 1 and int(Game.sweaters[-1]) == 1 and ["common", "rare"].has(Game.tier_of(Game.sweaters.size() - 1)) and (wk.st()["made"] as Array).size() == 1)
	# a fibre knit
	Game.inv["angora"] = 1
	wk.action(g, "give_fibre:angora") # the fibre first: with 3 wool she'd start a plain one
	wk.action(g, "give_wool")
	wk._knit_all()
	rec = wk.record("wk_granny_0")
	kn = rec.get("knit", {})
	var fibre_hours: float = wk.knit_hours("angora", rec)
	m._check("angora given: her next is an angora sweater that takes longer (%.0f h against %.0f), knitted like the autopilot (%s, %s★)" % [fibre_hours, wk.knit_hours("", rec), str(kn.get("tier", "")), str(kn.get("q", ""))],
		not kn.is_empty() and str(kn["fibre"]) == "angora" and fibre_hours > wk.knit_hours("", rec) and int(kn["q"]) >= 1 and preload("res://scripts/tiers.gd").IDS.has(str(kn.get("tier", ""))))
	Game.hour += fibre_hours + 0.1
	wk._knit_all()
	m._check("it comes out with its fibre, in the wardrobe (%s)" % str(Game.sweater_fibres[-1]), str(Game.sweater_fibres[-1]) == "angora")

	# --- hunger: a belly lasts the data's hours; hungry, the sweater on her needles waits
	var span: float = float(wk.food("hours", 48.0))
	Game.hour = 10.0 # a new granny's slow knits above ran the clock on toward midnight: back to the morning, so nothing below crosses it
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
	m.cam_yaw_goal = wk._seat_yaw(ch)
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
	m._check("a kid: asked, hired for %dc up front and %dc paid today (%s)" % [wk.hire_fee("kid"), wk.wage(), str(k_rows)], k_rows == ["talk", "ask"] and Game.coins == c0 - wk.wage() - wk.hire_fee("kid") and not wk.record("wk_kid_0").is_empty())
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

	# --- a chair freed, more grannies, a chair moved and carried out, a load
	wk.dismiss("wk_granny_0")
	wk.sync()
	m._check("a granny let go: her yarn comes back and her chair is free again", wk.sitter(ch) == null and wk.can_seat() and Game.count("wool") >= 2)
	Game.coins = 1000 + wk.hire_fee("granny")
	var g1 = wk.people["wk_granny_1"]
	wk.action(g1, "ask")
	wk.action(g1, "hire")
	wk.sync()
	m._check("the next granny takes the free chair (%d coins)" % Game.coins, Game.coins == 1000 and wk.chair_of("wk_granny_1") == ch)
	var g2 = wk.people["wk_granny_2"]
	wk.action(g2, "ask")
	m._check("a third chair is needed for a second granny: refused while there's only hers and Nora's", not wk.can_seat() and not wk.hire_granny("wk_granny_2") and wk.record("wk_granny_2").is_empty())
	var ch2: Node3D = m._spawn_furniture("rocking_chair", _indoor_spot([chairs0[0].global_position, ch.global_position]), 0)
	_added.append(ch2)
	wk.action(g2, "hire")
	wk.sync()
	m._check("with another rocking chair indoors she's hired into it", wk.chair_of("wk_granny_2") == ch2 and wk.chair_of("wk_granny_1") == ch and wk.sitter(chairs0[0]) == null)
	g1 = wk.people["wk_granny_1"]
	g1.position = m._stand_point(ch) * Vector3(1, 0, 1)
	await m._wait(0.7)
	ch.position += Vector3(0.3, 0, 0)
	await m._wait(0.7)
	m._check("her chair moved in Build & Buy: she moves with it (%s, %.2f m off)" % [g1.state, g1.global_position.distance_to(m._seat_point(ch))], g1.state == "seated" and g1.global_position.distance_to(m._seat_point(ch)) < 0.06)
	wk.record("wk_granny_1")["needles"] = true
	Game.inv["wool"] = 3
	wk.give("wk_granny_1", "wool", 3)
	var k1: Dictionary = wk.record("wk_granny_1").get("knit", {})
	var until1 := float(k1.get("until", 0.0))
	var inside: Vector3 = ch.position
	ch.position = Vector3(-30, 0, -30)
	await m._wait(0.7)
	Game.hour += 2.0
	await m._wait(0.7)
	k1 = wk.record("wk_granny_1").get("knit", {})
	m._check("her chair carried out of the house: she waits by the door, her sweater waits with her and the Objectives list says so (%s, %s, +%.1f h)" % [g1.state, str(wk.wants().map(func(x): return x["id"])), float(k1.get("until", 0.0)) - until1],
		not k1.is_empty() and g1.state == "waiting" and g1.anim_override == "" and wk.chair_of("wk_granny_1") == null and wk.wants().map(func(x): return str(x["id"])).has("chair:wk_granny_1") and absf(float(k1.get("until", 0.0)) - until1 - 2.0) < 0.1)
	ch.position = inside
	await m._wait(0.7)
	m._check("put back indoors, it's hers again", wk.chair_of("wk_granny_1") == ch and wk.wants().filter(func(x): return str(x["id"]).begins_with("chair:")).is_empty())
	var saved: Dictionary = Game.flags["workers"].duplicate(true)
	wk.clear()
	Game.flags["workers"] = JSON.parse_string(JSON.stringify(saved)) # a save's numbers come back as floats
	wk.sync()
	m._check("a load builds them again from the flags, each in the chair she had (%d people)" % wk.people.size(),
		wk.people.has("wk_granny_1") and wk.people.has("wk_granny_2") and wk.people["wk_granny_1"].hired and wk.chair_of("wk_granny_1") == ch and wk.chair_of("wk_granny_2") == ch2 and wk.people["wk_granny_1"].state == "seated")
	Game.flags["workers"]["grannies"][0].erase("seat") # a save from when she had an outdoor shelter
	Game.flags["workers"]["grannies"][0]["nook"] = 0
	Game.flags["workers"]["nooks"] = [[10.0, 10.0, 0.0]]
	wk.clear()
	wk.sync()
	m._check("a save from the outdoor shelters loads with her in a free chair indoors", wk.chair_of("wk_granny_1") != null and wk.get_child_count() == 0)

	wk.clear()
	_restore(keep)


## Open floor inside her house for a chair, clear of her furniture and of `skip`.
func _indoor_spot(skip: Array) -> Vector3:
	var r: Rect2 = m.interior_rect()
	var best := Vector3(r.get_center().x, 0, r.get_center().y)
	var best_d := -1.0
	var z := r.position.y + 0.9
	while z < r.end.y - 0.9:
		var x := r.position.x + 0.9
		while x < r.end.x - 0.9:
			var p := Vector3(x, 0, z)
			var open := true
			for o in [Vector3.ZERO, Vector3(0.5, 0, 0), Vector3(-0.5, 0, 0), Vector3(0, 0, 0.5), Vector3(0, 0, -0.5), Vector3(0, 0, 1.0)]:
				if not m._walkable(m._cell(p + o)):
					open = false
			var d := INF
			for f in m.furniture:
				if is_instance_valid(f):
					d = minf(d, f.global_position.distance_to(p))
			for q in skip:
				d = minf(d, (q as Vector3).distance_to(p) - 0.6)
			if open and d > best_d:
				best_d = d
				best = p
			x += 0.5
		z += 0.5
	return best


func _restore(keep: Dictionary) -> void:
	Workers.on = false
	m.workers.clear()
	for f in _added:
		m.furniture.erase(f)
		f.queue_free()
	_added.clear()
	for f in _parked:
		if is_instance_valid(f):
			f.position = _parked[f]
	_parked.clear()
	m._rebuild_grid()
	Game.flags = keep["flags"]
	Game.knit_xp = int(keep.get("xp", Game.knit_xp))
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
