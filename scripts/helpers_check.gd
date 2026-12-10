extends RefCounted
## --only=helpers: the hired-hands lesson and the automation ramp (Alex, 2026-12-06: "set up the hired
## granny and kids mechanic and tutorial to happen when player has made over 30 total sweaters. the gran
## will appear on a park bench and main objective will guide user there and walk through the hire
## process for granny and kids with explainer pop ups, introducing concept of automation as a mechanic,
## make it so automation starts slow but ramps up over time (small profit, large upfront cost but higher
## profit margins after scaling and upgrading"). workers.gd, tutorial.gd's "helpers" lesson,
## data/workers.json "automation". Nothing before 30 sweaters; at 30 the lesson starts with the granny on
## the bench as its target; asking her waits before the next card so her fee can be read; the chair,
## the hire (its fee), the needles, the wool, the kid (fee and wage) and her first sweater each move it
## on; the outro gives the ramp's numbers; the day sums by the data (payback, margins, the top against the
## start); an upgrade cutting her share and her hours, refused when short. Saves 99_helpers_*.png.
## Leaves the game as it found it.

const Workers = preload("res://scripts/workers.gd")
const Tutorial = preload("res://scripts/tutorial.gd")
const Objectives = preload("res://scripts/objectives.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")

var m: Node
var tu
var wk
var _added: Array = []
var _parked := {}


func _step() -> String:
	return str(tu.current_step().get("id", ""))


func _tick(secs := 0.3) -> void:
	wk.sync()
	tu.tick()
	m.objectives._refresh()
	await m._wait(secs)


func _look(at: Vector3, dist: float, pitch: float, secs := 1.5) -> void:
	m.cam_glide = {"pos": at, "dist": dist, "pitch": pitch}
	await m._wait(secs)


func run(mm: Node) -> void:
	m = mm
	tu = m.tutorial
	wk = m.workers
	var keep := {"flags": Game.flags.duplicate(true), "inv": Game.inv.duplicate(true), "coins": Game.coins, "hour": Game.hour, "act": Game.act,
		"clock": Game.time_running, "pos": m.player.position, "xp": Game.knit_xp, "t_on": Tutorial.on, "w_on": Workers.on,
		"ob_on": Objectives.on, "goals_on": EmpireGoals.on, "sweaters": Game.sweaters.duplicate(), "designs": Game.sweater_designs.duplicate(),
		"fibres": Game.sweater_fibres.duplicate(), "tiers": Game.sweater_tiers.duplicate()}
	Game.time_running = false
	Game.hour = 10.0
	Game.act = 2
	m.hud.hide_dialogue()
	Tutorial.on = true
	Workers.on = true
	Objectives.on = true
	EmpireGoals.on = false
	Game.flags.erase("workers")
	Game.flags["act1_done"] = true
	# every other lesson learnt, so this one is next
	var others: Array = tu.lessons().map(func(l): return str(l.get("id", ""))).filter(func(i): return i != "helpers")
	Game.flags["tutorial"] = {"done": others, "lesson": "", "step": 0, "base": {}, "told": []}
	tu.gap = 0.0
	tu.hold = 0.0
	m.objectives.untrack()

	# --- nothing at 29 sweaters
	Game.knit_xp = wk.unlock_knits() - 1
	await _tick()
	m._check("helpers: with %d sweaters knitted nobody waits and no lesson starts (%d about, lesson '%s')" % [Game.knit_xp, wk.people.size(), str(tu.st().get("lesson"))],
		wk.people.is_empty() and str(tu.st().get("lesson")) == "")

	# --- 30: the granny on the bench, the lesson pointing at her
	Game.knit_xp = wk.unlock_knits()
	await _tick()
	await _tick()
	var g = wk.people.get("wk_granny_0")
	var k = wk.people.get("wk_kid_0")
	var ob: Dictionary = tu.objective()
	var card := str(tu.card_words())
	m._check("helpers: at %d sweaters the lesson starts on meeting her: '%s', pointing at her on the bench (%s), its card about automation (\"%s\")" % [Game.knit_xp, str(ob.get("text", "")), g.state if g else "-", card.left(90)],
		g != null and str(tu.st().get("lesson")) == "helpers" and _step() == "w_meet" and ob.get("target") == g and g.state == "bench"
		and str(ob.get("text", "")).contains("Granny") and card.contains("automation") and card.contains(str(wk.unlock_knits())))
	var first_main := ""
	for o in m.objectives.items:
		if str(o["kind"]) == "main":
			first_main = str(o["id"])
			break
	m._check("helpers: it is the first main objective (%s)" % first_main, first_main == "tutorial")
	if g == null or k == null:
		_restore(keep)
		return
	var bfront: Vector3 = (wk.meet_bench()[0] as Node3D).front() if not wk.meet_bench().is_empty() else Vector3.BACK
	m.player.position = m._open_near(g.global_position + bfront * 5.0, 3.0)
	print("HELPERS bench at %s front %s, granny at %s" % [str((wk.meet_bench()[0] as Node3D).global_position) if not wk.meet_bench().is_empty() else "-", str(bfront), str(g.global_position)])
	m.cam_yaw_goal = atan2(bfront.x, bfront.z) # the camera out in front of the bench
	await _look(g.global_position + Vector3(0, 0.6, 0), 6.0, 32.0, 2.0)
	await m._shot("99_helpers_bench.png")
	# from the side, low and close: she sits on the boards, not sunk into them (Alex, 2026-12-07)
	m.hud.hide_dialogue()
	var bside: Vector3 = bfront.cross(Vector3.UP).normalized()
	m.cam_yaw_goal = atan2(bside.x - bfront.x * 0.6, bside.z - bfront.z * 0.6) # from behind and to the side, as Alex saw it
	await _look(g.global_position + Vector3(0, 0.1, 0), 4.5, 4.0, 2.0)
	await m._shot("99_helpers_bench_side.png")
	var bh: Node3D = wk.meet_bench()[0] if not wk.meet_bench().is_empty() else null
	var hips := INF
	if g.body != null and g.body.skeleton != null:
		var sk: Skeleton3D = g.body.skeleton
		var hb := sk.find_bone("Hips")
		if hb >= 0:
			hips = (sk.global_transform * sk.get_bone_global_pose(hb)).origin.y
	print("HELPERS granny on the bench: origin y %.3f, hips y %.3f, bench at %.3f" % [g.global_position.y, hips, bh.global_position.y if bh else -1.0])

	# --- asking her: her fee is said, and the next card waits
	wk.action(g, "ask")
	var fee_line := str(m.hud.dlg_text.text)
	await _tick()
	var still := str(m.hud.dlg_text.text)
	m._check("helpers: asked, she names her fee (\"%s\") and the next card holds back so it can be read (step '%s', %.1f s held)" % [fee_line.left(80), _step(), tu.hold],
		fee_line.contains(str(wk.hire_fee("granny"))) and still == fee_line and _step() == "w_chair" and tu.hold > 0.0)
	tu.hold = 0.0
	await _tick()
	m._check("helpers: then the chair's card (\"%s\")" % str(tu.card_words()).left(80), str(tu.card_words()).contains("Knitting Chair"))

	# --- a second chair indoors
	var chairs0: Array = wk.seats()
	if chairs0.is_empty():
		chairs0 = [m._spawn_furniture("rocking_chair", _indoor_spot([]), 0)]
		_added.append(chairs0[0])
	for f in chairs0.slice(1):
		_parked[f] = f.position
		f.position = Vector3(-30, 0, -30)
	var ch: Node3D = m._spawn_furniture("rocking_chair", _indoor_spot([chairs0[0].global_position]), 0)
	_added.append(ch)
	m._rebuild_grid()
	tu.hold = 0.0
	await _tick()
	tu.hold = 0.0
	await _tick()
	m._check("helpers: a second knitting chair moves it on to hiring her (step '%s', '%s')" % [_step(), str(tu.objective().get("text", ""))],
		_step() == "w_hire" and str(tu.objective().get("text", "")).contains("%dc" % wk.hire_fee("granny")))
	var hire_card := str(tu.card_words())
	m._check("helpers: the hire card gives the fee, her share, her slow start and the days to pay back (\"%s\")" % hire_card,
		hire_card.contains(str(wk.hire_fee("granny"))) and hire_card.contains("%") and hire_card.contains("days"))

	# --- hire, needles, wool
	Game.coins = 10000
	wk.action(g, "ask")
	wk.action(g, "hire")
	tu.hold = 0.0
	await _tick()
	m._check("helpers: hired (fee paid: %dc left), on to her needles (step '%s')" % [Game.coins, _step()], Game.coins == 10000 - wk.hire_fee("granny") and _step() == "w_needles")
	wk.action(g, "needles")
	tu.hold = 0.0
	await _tick()
	m._check("helpers: needles bought, on to the wool (step '%s')" % _step(), _step() == "w_wool")
	Game.inv["wool"] = 6
	wk.action(g, "give_wool")
	tu.hold = 0.0
	await _tick()
	var kt = tu.objective().get("target")
	m._check("helpers: wool given, on to the kid by the bench, the objective pointing at the kid (step '%s', %s)" % [_step(), str(kt.vid) if kt else "-"],
		_step() == "w_kid" and kt == k and k.state == "bench")
	await _look(k.global_position + Vector3(0, 0.6, 0), 6.0, 16.0)
	await m._shot("99_helpers_kid.png")

	# --- the kid: fee and wage
	var c0 := Game.coins
	wk.action(k, "ask")
	wk.action(k, "hire")
	tu.hold = 0.0
	await _tick()
	m._check("helpers: the kid hired for %dc up front and %dc today (%d -> %d), on to her first sweater (step '%s')" % [wk.hire_fee("kid"), wk.wage(), c0, Game.coins, _step()],
		Game.coins == c0 - wk.hire_fee("kid") - wk.wage() and _step() == "w_first")

	# --- her first sweater ends the lesson
	var rec: Dictionary = wk.record("wk_granny_0")
	var kn: Dictionary = rec.get("knit", {})
	var h_new: float = float(kn.get("until", 0.0)) - float(kn.get("from", 0.0))
	m._check("helpers: a new granny is slow: her first lamb wool sweater takes %.1f h (the data's %.1f h times slow_start %.1f)" % [h_new, float(wk.cfg("granny", "hours", {}).get("wool", 4)), float(wk.auto("slow_start", 1.0))],
		not kn.is_empty() and absf(h_new - float(wk.cfg("granny", "hours", {}).get("wool", 4)) * float(wk.auto("slow_start", 1.0))) < 0.2)
	while Game.sweaters.size() > 0:
		Game.remove_sweater(0)
	kn["until"] = Worker_now() - 0.1
	wk._knit_all()
	tu.hold = 0.0
	await _tick()
	var outro := str(tu.card_words())
	m._check("helpers: her first sweater hangs in the wardrobe and the lesson is done, its outro on the ramp (\"%s\")" % outro.left(120),
		int(wk.record("wk_granny_0").get("made_n", 0)) == 1 and (tu.st().get("done", []) as Array).has("helpers") and outro.contains("Big costs first"))

	# --- the ramp, by the data
	var e0: Dictionary = wk.estimate(0, 0, 1)
	var top: Dictionary = wk.estimate(wk.levels().size() - 1, 20, 5)
	var chair := int(preload("res://scripts/catalog.gd").ITEMS["rocking_chair"]["price"])
	var start: int = wk.hire_fee("granny") + chair + wk.needles_price()
	var payback := float(start) / maxf(1.0, float(e0["net"]))
	var ups := 0
	for l in wk.levels():
		ups += int(l.get("price", 0))
	print("WORKERS ramp: day one %.1f sweaters, %dc gross, she keeps %d%%, %dc a day for Nora; %dc to start, %.1f days to pay back. Top (level %d, 20 knitted, 5 grannies) %.1f sweaters, %dc gross, she keeps %d%%, %dc a day; upgrades %dc in all, paid back in %.1f days of the difference" % [
		e0["sweaters"], int(e0["gross"]), int(roundf(e0["share"] * 100)), int(e0["net"]), start, payback, wk.levels().size(), top["sweaters"], int(top["gross"]), int(roundf(top["share"] * 100)), int(top["net"]), ups, float(ups) / maxf(1.0, float(top["net"]) - float(e0["net"]))])
	m._check("helpers: the ramp by the data: a small profit at first (%dc a day) on a big outlay (%dc), %.1f days to pay back" % [int(e0["net"]), start, payback],
		float(e0["net"]) > 0.0 and payback >= 4.0 and payback <= 12.0)
	m._check("helpers: trained and in a circle the margin is far better (she keeps %d%% against %d%%) and the day %.1f times the start (%dc against %dc)" % [int(roundf(top["share"] * 100)), int(roundf(e0["share"] * 100)), float(top["net"]) / maxf(1.0, float(e0["net"])), int(top["net"]), int(e0["net"])],
		float(top["share"]) <= float(e0["share"]) - 0.25 and float(top["net"]) >= 2.5 * float(e0["net"]))
	var e5: Dictionary = wk.estimate(0, 0, 5)
	m._check("helpers: scaling alone (five grannies) cuts each share (%d%% against %d%%)" % [int(roundf(e5["share"] * 100)), int(roundf(e0["share"] * 100))], float(e5["share"]) < float(e0["share"]))

	# --- an upgrade
	rec = wk.record("wk_granny_0")
	var s0: float = wk.share_now(rec)
	var h0: float = wk.knit_hours("", rec)
	var price: int = wk.upgrade_price(rec)
	Game.coins = price - 1
	var up_row: Array = wk.actions(g).filter(func(r): return r["id"] == "upgrade")
	m._check("helpers: her menu offers an upgrade for %dc, greyed while short (%s)" % [price, str(up_row.map(func(r): return r["label"]))],
		up_row.size() == 1 and not bool(up_row[0]["enabled"]) and not wk.upgrade("wk_granny_0"))
	Game.coins = price
	wk.action(g, "upgrade")
	rec = wk.record("wk_granny_0")
	m._check("helpers: upgraded to level 2 for %dc: her share %d%% -> %d%%, a sweater %.1f h -> %.1f h" % [price, int(roundf(s0 * 100)), int(roundf(wk.share_now(rec) * 100)), h0, wk.knit_hours("", rec)],
		Game.coins == 0 and wk.level_of(rec) == 1 and wk.share_now(rec) < s0 and wk.knit_hours("", rec) < h0)
	await _look(ch.global_position + Vector3(0, 0.8, 0), 4.5, 22.0)
	await m._shot("99_helpers_granny.png")

	# --- directing a kid, a day's limit, the crate as pantry, shipping every morning (Alex, 2026-12-06:
	# "hiring 20+ grans and kids in a full farm automation with passive income ... direct the kids to collect from specific animals")
	var krec: Dictionary = wk.record("wk_kid_0")
	var k_rows: Array = wk.actions(k)
	var collect: Array = k_rows.filter(func(r): return str(r.get("group", "")) == "Collect from…")
	var bring: Array = k_rows.filter(func(r): return str(r.get("group", "")) == "Bring it to…")
	m._check("helpers: a kid's menu sends her to one kind of animal and one granny (%s | %s)" % [str(collect.map(func(r): return r["label"])), str(bring.map(func(r): return r["label"]))],
		collect.size() >= 2 and bring.size() == 2 and collect.any(func(r): return str(r["id"]) == "kid_only:sheep"))
	wk.action(k, "kid_only:sheep")
	wk.action(k, "kid_to:wk_granny_0")
	var only_sheep: Array = wk._ready_animals("sheep")
	var only_fox: Array = wk._ready_animals("fox")
	m._check("helpers: sent to the sheep and to Granny Mabel (%s, %s): she looks only at sheep (%d ready) and at no fox (%d)" % [str(krec.get("only")), str(krec.get("to")), only_sheep.size(), only_fox.size()],
		str(krec.get("only")) == "sheep" and str(krec.get("to")) == "wk_granny_0" and only_fox.is_empty() and only_sheep.all(func(a): return wk._kind_of_animal(a) == "sheep"))
	krec["today"] = {"day": Game.day, "n": wk.shears_a_day()}
	k.state = "idle"
	k.position = wk._kid_spot(k)
	wk._kid_step(k)
	m._check("helpers: after %d animals in a day she's done till tomorrow (%s, '%s')" % [wk.shears_a_day(), k.state, str(wk.actions(k)[0]["label"])],
		k.state == "idle" and str(wk.actions(k)[0]["label"]).begins_with("Done for today"))
	Game.day += 1
	m._check("helpers: the next day she starts again (%d shorn today)" % wk.shorn_today(krec), wk.shorn_today(krec) == 0)
	Game.day -= 1
	Game.set_flag("crate", {"turnip": 3})
	rec = wk.record("wk_granny_0")
	rec["fed_at"] = Workers.now_h() - float(wk.food("hours", 48.0)) * 0.9
	wk._hunger_all()
	m._check("helpers: hungry, she eats from the crate by herself (%.2f full, %s left in the crate)" % [wk.fullness(rec), str(Game.flag("crate", {}))],
		wk.fullness(rec) > 0.5 and int((Game.flag("crate", {}) as Dictionary).get("turnip", 0)) == 2)
	var comp: Node3D = m._spawn_furniture("computer", _indoor_spot([chairs0[0].global_position, ch.global_position]), 0)
	_added.append(comp)
	var ship_ids: Array = m.ship_rows().map(func(r): return str(r["id"]))
	m._ship("ship_auto")
	wk.st()["made"] = [] # the sweaters this check took out of her wardrobe above aren't hers to be paid for
	wk.st()["pending"] = []
	while Game.sweaters.size() > 0:
		Game.remove_sweater(0)
	Game.add_sweater(2, "", "common")
	Game.add_sweater(2, "", "legendary")
	Game.sync_sweaters()
	var c1 := Game.coins
	var worth: int = m.sale.bulk_worth(int(Game.SELL_PRICES["sweater"]), "ship_share")
	m._on_day_started(Game.day)
	m._check("helpers: with a computer the mailbox offers to ship every morning (%s); turned on, dawn ships the wardrobe (%d sweaters left, +%dc of %dc)" % [str(ship_ids), Game.sweaters.size(), Game.coins - c1, worth],
		ship_ids.has("ship_auto") and Game.flag("auto_ship") == true and Game.sweaters.is_empty() and Game.coins - c1 == worth and worth > 0)
	m._ship("ship_auto")
	m._check("helpers: and off again", Game.flag("auto_ship") != true)

	# --- the sums, by the data
	for t in ["common", "rare", "ultra_rare", "legendary"]:
		var a0: Dictionary = wk.estimate(0, 0, 1, -1.0, t)
		var a4: Dictionary = wk.estimate(wk.levels().size() - 1, 20, 5, -1.0, t)
		print("WORKERS granny %s: a sweater ships for %dc; new %.1f a day, %dc gross, %dc hers, %dc Nora's; trained %.1f a day, %dc gross, %dc hers, %dc Nora's" % [t, int(wk.ship_price(t)), a0["sweaters"], int(a0["gross"]), int(a0["hers"]), int(a0["net"]), a4["sweaters"], int(a4["gross"]), int(a4["hers"]), int(a4["net"])])
	var leg0: Dictionary = wk.estimate(0, 0, 1, -1.0, "legendary")
	var com0: Dictionary = wk.estimate(0, 0, 1, -1.0, "common")
	m._check("helpers: rarer wool makes a granny's day worth more, shipped (legendary %dc against lamb wool %dc)" % [int(leg0["net"]), int(com0["net"])], float(leg0["net"]) > 2.0 * float(com0["net"]))
	var farms := [
		["a starter: 6 flock sheep and 2 wild, 1 granny, 1 kid", {"flock": 6, "sheep": 2}, 1, 0, 1],
		["Act 2: 20 sheep, 10 rabbits, 8 foxes, 6 grannies, 4 kids", {"flock": 6, "sheep": 14, "rabbit": 10, "fox": 8}, 6, 1, 4],
		["full: 60 sheep, 30 rabbits, 40 rare, 20 ultra, 8 legendary, 20 grannies, 20 kids", {"flock": 6, "sheep": 54, "rabbit": 30, "fox": 20, "raccoon": 20, "beaver": 10, "mink": 10, "lynx": 4, "sable": 4}, 20, 4, 20]]
	var full: Dictionary = {}
	for f in farms:
		var d: Dictionary = wk.farm_day(f[1], f[2], f[3], f[4])
		print("WORKERS farm %s (level %d): %.0f shears a day (%d kids' worth), %.1f sweaters (%d grannies' worth), %dc gross, shares %dc, wages %dc, food %dc, net %dc a day" % [f[0], int(f[3]) + 1, d["shears"], d["kids_need"], d["sweaters"], d["grannies_need"], int(d["gross"]), int(d["shares"]), int(d["wages"]), int(d["food"]), int(d["net"])])
		full = d
	m._check("helpers: a full farm of 20 grannies and 20 kids keeps the kids busy and most grannies (%d kids', %d grannies' worth: lamb wool, not grannies, runs short) and nets over 1,500c a day passively (%dc)" % [full["kids_need"], full["grannies_need"], int(full["net"])],
		int(full["kids_need"]) >= 18 and int(full["grannies_need"]) >= 10 and float(full["net"]) > 1500.0)
	_restore(keep)


func Worker_now() -> float:
	return Workers.now_h()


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
	Workers.on = keep["w_on"]
	Tutorial.on = keep["t_on"]
	Objectives.on = keep["ob_on"]
	EmpireGoals.on = keep["goals_on"]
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
	Game.inv = keep["inv"]
	Game.coins = keep["coins"]
	Game.hour = keep["hour"]
	Game.act = keep["act"]
	Game.knit_xp = keep["xp"]
	Game.time_running = keep["clock"]
	Game.sweaters = keep["sweaters"]
	Game.sweater_designs = keep["designs"]
	Game.sweater_fibres = keep["fibres"]
	Game.sweater_tiers = keep["tiers"]
	Game.inv["sweater"] = Game.sweaters.size()
	m.player.position = keep["pos"]
	m.hud.hide_dialogue()
	m.cam_glide = {}
