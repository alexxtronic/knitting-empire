extends RefCounted
## --only=goals: Act 1's sense of progress (scripts/empire_goals.gd, data/goals.json, field_guide.gd,
## lookbook.gd). No goals during Act 1; the first after act1_done; a goal met pays, logs its day and
## play time, and the next comes on; the save keeps them; the last sets act_ready; the Field Guide
## marking seen (near her), caught and combed through the wildlife's own calls; the Lookbook's count;
## the ledger counting by channel and rolling over at a new day, its morning card, and the 1,000c day
## reading it. Saves 70_goals.png, 70_field_guide.png, 70_lookbook.png and 70_ledger.png.
## Leaves the flags, the coins, the day, her things and the wildlife as it found them.

const EmpireGoals = preload("res://scripts/empire_goals.gd")
const Lookbook = preload("res://scripts/lookbook.gd")
const Forage = preload("res://scripts/forage.gd")

var m: Node


func _ids(w: Array) -> Array:
	return w.map(func(g): return str(g["id"]))


func run(main: Node) -> void:
	m = main
	var g: Node = m.goals
	var keep := {"flags": Game.flags.duplicate(true), "day": Game.day, "hour": Game.hour, "coins": Game.coins, "clock": Game.time_running,
		"wardrobe": Game.wardrobe.duplicate(), "inv": Game.inv.duplicate(true), "pos": m.player.position}
	Game.time_running = false
	Game.hour = 11.0
	var beds_start: Array = m.plots.map(func(pl): return str(pl.crop)) # bare beds, so "Plant a seed" is still to do (put back at the end)
	for pl in m.plots:
		pl.crop = ""
	m.hud.hide_dialogue()
	m.hud.tip_panel.visible = false
	EmpireGoals.on = true
	for k in ["empire_goals", "empire_stats", "guide", "ledger", "act_ready", "act1_done"]:
		Game.flags.erase(k)
	# --- no goals during Act 1
	await m._wait(1.0)
	m._check("no goals during Act 1 (live %s, panel %s, done %d)" % [str(g.live()), str(g._panel.visible), (g.state()["done"] as Dictionary).size()],
		not g.live() and not g._panel.visible and (g.state()["done"] as Dictionary).is_empty() and (g.state()["base"] as Dictionary).is_empty())
	# --- the first goal once Act 1's guided part is done
	Game.set_flag("act1_done")
	await m._wait(1.0)
	var w: Array = _ids(g.window())
	var first_row := "" # the first goal: the row after the "Empire goals" heading (the "Next" line comes before it, coach.gd)
	var labels: Array = g._rows.get_children().filter(func(c): return c is Label and not c.is_queued_for_deletion())
	for i in labels.size() - 1:
		if (labels[i] as Label).text == "Empire goals":
			first_row = (labels[i + 1] as Label).text
	m._check("after act1_done the list shows %s, first '%s'" % [str(w), first_row],
		g.live() and g._panel.visible and w == ["catch", "plant", "pen"] and first_row.contains("Catch a wild animal") and g.defs.size() >= 20 and str(g.defs[-1]["id"]) == "ready")
	m._check("every goal has a line, a check and a reward of 0 to 150c", g.defs.all(func(d): return str(d.get("line", "")) != "" and str(d.get("check", "")) != "" and int(d.get("reward", -1)) >= 0 and int(d.get("reward", 0)) <= 150))
	# --- a goal met pays and the next comes on (a caught animal)
	m.wildlife.build()
	await m._wait(0.6)
	var c0 := Game.coins
	var secs0 := int(float(Game.flags.get("play_secs", 0.0)))
	var near: Node3D = null
	for a in m.wildlife.animals:
		if near == null or a.global_position.distance_to(m.player.global_position) < near.global_position.distance_to(m.player.global_position):
			near = a
	EmpireGoals.mark(near.species, "caught") # the call wildlife.frightened() makes (tested on its own below)
	await m._wait(1.0)
	var done: Dictionary = g.state()["done"]
	var entry: Dictionary = done.get("catch", {})
	w = _ids(g.window())
	m._check("catching a %s does the first goal: +%dc, logged day %s at %ss of play, and %s come on" % [near.species, Game.coins - c0, str(entry.get("day")), str(entry.get("secs")), str(w)],
		g.is_done("catch") and Game.coins - c0 == 20 and int(entry.get("day", 0)) == Game.day and int(entry.get("secs", -1)) >= secs0 and w == ["plant", "pen", "bakery"])
	m.cam_target = m.player.position
	await m._wait(0.5)
	await m._shot("70_goals.png")
	# --- the save keeps them
	var saved: Dictionary = JSON.parse_string(JSON.stringify(Game.to_dict()))
	Game.flags.erase("empire_goals")
	var lost: Array = _ids(g.window())
	Game.flags["empire_goals"] = (saved.get("flags", {}) as Dictionary).get("empire_goals", {})
	m._check("the save keeps the goals (cleared: %s; loaded: %s)" % [str(lost), str(_ids(g.window()))],
		lost[0] == "catch" and g.is_done("catch") and _ids(g.window()) == ["plant", "pen", "bakery"])
	# --- the Field Guide: seen near her, caught and combed
	Game.flags.erase("guide")
	m.player.position = near.global_position + Vector3(6.0, 0.0, 0.0)
	m.player.walk([])
	await m._wait(1.2)
	var far := 0
	for a in m.wildlife.animals:
		if a.global_position.distance_to(m.player.position) > 40.0 and not EmpireGoals.guide_entry(a.species).has("seen"):
			far += 1
	m._check("a %s 6 m from her is seen (%s), animals far off aren't (%d)" % [near.species, str(EmpireGoals.guide_entry(near.species)), far],
		EmpireGoals.guide_entry(near.species).has("seen") and far > 0)
	var fur: bool = near.has_fur()
	m.wildlife.frightened(near)
	m.wildlife.pen_it(near) # shorn only in a pen (2026-12-05)
	m.wildlife.combed(near)
	var e: Dictionary = EmpireGoals.guide_entry(near.species)
	m._check("combing (fur %s) and catching mark it combed %s and caught %s" % [str(fur), str(e.get("combed")), str(e.get("caught"))],
		(int(e.get("combed", 0)) >= 1 or not fur) and int(e.get("caught", 0)) >= 1)
	# a second species seen, caught and combed by the guide's own marks, a third only seen
	var others: Array = m.wildlife.data.get("animals", {}).keys().filter(func(id): return str(id) != near.species)
	EmpireGoals.mark(str(others[0]), "caught")
	EmpireGoals.mark(str(others[0]), "combed")
	EmpireGoals.mark(str(others[1]), "seen")
	m.hud.guide.call("open")
	var t := 0.0
	while (m.hud.guide.rendering or m.hud.guide.pics.is_empty()) and t < 20.0:
		await m._wait(0.2)
		t += 0.2
	await m._wait(0.3)
	var unseen := ""
	for id in m.wildlife.data.get("animals", {}):
		if not EmpireGoals.guide_entry(str(id)).has("seen"):
			unseen = str(id)
	var pic := m.hud.guide.find_child("Pic_" + unseen, true, false) as TextureRect
	var count_text: String = m.hud.guide._count.text
	var kinds: int = (m.wildlife.data.get("animals", {}) as Dictionary).size()
	m._check("the Field Guide lists every species (%d pictures), counts '%s', and a %s not yet seen is a silhouette" % [m.hud.guide.pics.size(), count_text, unseen],
		m.hud.guide.pics.size() == kinds and count_text.begins_with("Seen 3 of %d" % kinds) and count_text.contains("Caught 2") and pic != null and pic.modulate.r < 0.01 and pic.texture != null)
	await m._shot("70_field_guide.png")
	m.hud.guide.call("close")
	# --- the Lookbook
	Game.wardrobe = {}
	var ds: Array = preload("res://scripts/sweaters.gd").designs()
	for i in 4:
		Game.wardrobe[str(ds[i * 7]["id"])] = 1
	m.hud.lookbook.call("open")
	await m._wait(0.6)
	var lb_text: String = m.hud.lookbook._count.text
	m._check("the Lookbook shows the %d designs and counts '%s'" % [ds.size(), lb_text], ds.size() >= 150 and Lookbook.knitted() == 4 and lb_text == "Knitted 4 of %d designs" % ds.size())
	await m._shot("70_lookbook.png")
	m.hud.lookbook.call("close")
	# --- the ledger: takings by channel, rolled over at a new day
	Game.flags.erase("ledger")
	var d0 := Game.day
	var c1 := Game.coins
	var rosa: Variant = m._villager("rosa")
	Game.add_sweater(1)
	m.sell_sweater_to(rosa, Game.sweaters.size() - 1, 120)
	EmpireGoals.took("rosa", 80)
	var today: Dictionary = EmpireGoals.ledger()["today"]
	m._check("a sale face to face and Rosa's count by channel (%s)" % str(today), int(today.get("face", 0)) == 120 and int(today.get("rosa", 0)) == 80 and Game.coins - c1 == 120)
	Game.day = d0 + 1
	var l1: Dictionary = EmpireGoals.ledger().duplicate(true) # a copy: the ledger is changed in place
	EmpireGoals.took("mail", 300)
	EmpireGoals.took("store", 50)
	Game.day = d0 + 2
	g._on_day_started(Game.day)
	await m._wait(1.6)
	var card: String = g._card_text.text
	var l2: Dictionary = EmpireGoals.ledger()
	m._check("the day rolls over: day one's 200c become yesterday (%s), then the day before (%s); yesterday %dc" % [str(l1["yesterday"]), str(l2["before"]), EmpireGoals.sum(l2["yesterday"])],
		EmpireGoals.sum(l1["yesterday"]) == 200 and (l1["today"] as Dictionary).is_empty() and EmpireGoals.sum(l2["before"]) == 200 and EmpireGoals.sum(l2["yesterday"]) == 350 and (l2["today"] as Dictionary).is_empty())
	m._check("the morning card shows yesterday by channel and the change ('%s')" % card.replace("\n", " | "),
		g._card.visible and card.contains("Mail orders   300c") and card.contains("Online store   50c") and card.contains("Total 350c") and card.contains("+150c"))
	await m._shot("70_ledger.png")
	Game.day = d0 + 5
	m._check("a gap of days leaves nothing to compare", EmpireGoals.ledger_text() == "" and EmpireGoals.sum(EmpireGoals.ledger()["yesterday"]) == 0)
	# --- the 1,000c day reads the ledger
	var day_goal: Dictionary = g.defs.filter(func(x): return str(x["id"]) == "day1000")[0]
	var before_k := int(g.metric(day_goal))
	EmpireGoals.took("face", 600)
	EmpireGoals.took("store", 450)
	m._check("'Earn 1,000c in one day' reads the ledger's best day (%d, then %d)" % [before_k, int(g.metric(day_goal))], before_k == 350 and g.met(day_goal))
	# --- the varied Act 1 goals (Alex, 2026-12-05, note 30): each reads its own state and points somewhere
	var by_id := {}
	for x in g.defs + g.pins:
		by_id[str(x["id"])] = x
	var new_checks := ["planted", "harvested", "bakery", "trees_felled", "mail_coins", "stall_sales", "star_penned", "books_done", "bonfire", "lantern", "horse"]
	var have_kinds: Array = (g.defs + g.pins).map(func(x): return str(x["check"]))
	m._check("Act 1 has a goal for each of %d mechanics (%s)" % [new_checks.size(), str(new_checks.filter(func(k): return not have_kinds.has(k)))], new_checks.all(func(k): return have_kinds.has(k)))
	var worst := 0 # sell/knit goals among any three in a row
	for i in g.defs.size() - 2:
		var run := 0
		for j in 3:
			if str(g.defs[i + j]["check"]) in ["face_sales", "fibre_knits", "best_day", "designs"]:
				run += 1
		worst = maxi(worst, run)
	m._check("no three goals in a row are all sweater goals (at most %d of three)" % worst, worst <= 2)
	var plot0: Node3D = m.plots[0]
	for pl in m.plots: # an empty bed, so planting it adds one
		if str(pl.crop) == "":
			plot0 = pl
			break
	var crop0 := str(plot0.crop)
	plot0.crop = ""
	var crop_was := crop0
	var cut0: Variant = Game.flags.get("cut", null)
	var pen0: Variant = Game.flags.get("penned", null)
	var mv := func(id: String) -> int: return int(g.metric(by_id[id]))
	var b := {}
	for k in by_id:
		b[k] = mv.call(k)
	plot0.crop = "turnip"
	Game.add_item("pastry", 1)
	Game.add_item("turnip", 1)
	Game.add_item("lantern", 1)
	var cut: Dictionary = (Game.flags.get("cut", {}) as Dictionary).duplicate()
	cut["meadow-tree_maple_green@1.00,1.00"] = Game.day
	cut["bush_hedge@2.00,2.00"] = Game.day # a bush isn't a tree
	Game.flags["cut"] = cut
	EmpireGoals.took("mail", 40)
	var stall_st: Dictionary = Game.flags.get("stall", {"paid": -1, "seen": {}, "sold": 0, "earned": 0})
	stall_st["sold"] = int(stall_st.get("sold", 0)) + 1
	Game.flags["stall"] = stall_st
	var penned: Array = (Game.flag("penned", []) as Array).duplicate()
	penned.append({"species": "fox", "key": "t1", "stars": 2})
	Game.flags["penned"] = penned
	var two: int = mv.call("star3")
	penned.append({"species": "fox", "key": "t2", "stars": 4})
	Game.flags["penned"] = penned
	var books: Dictionary = (Game.flag("books", {}) as Dictionary).duplicate(true)
	books["t_read"] = {"page": 3, "done": false}
	books["t_done"] = {"page": 9, "done": true}
	Game.flags["books"] = books
	var read_now: int = mv.call("book")
	Game.flags["bonfires"] = [[1.0, 1.0, 99.0]]
	Game.flags["horse"] = [0.0, 0.0, 0.0]
	m._check("each new goal's state moves by one: plant %d>%d, bakery %d>%d, harvest %d>%d, tree %d>%d, mail %d>%d, stall %d>%d, 3-star %d>%d (the 2-star one left it at %d), book %d>%d, bonfire %d, lantern %d, horse %d" % [
			b["plant"], mv.call("plant"), b["bakery"], mv.call("bakery"), b["harvest"], mv.call("harvest"), b["fell"], mv.call("fell"), b["mail_order"], mv.call("mail_order"),
			b["stall"], mv.call("stall"), b["star3"], mv.call("star3"), two, b["book"], read_now, mv.call("bonfire"), mv.call("lantern"), mv.call("horse")],
		mv.call("plant") == b["plant"] + 1 and mv.call("bakery") == b["bakery"] + 1 and mv.call("harvest") == b["harvest"] + 1 and mv.call("fell") == b["fell"] + 1
		and mv.call("mail_order") == b["mail_order"] + 40 and mv.call("stall") == b["stall"] + 1 and two == b["star3"] and mv.call("star3") == b["star3"] + 1
		and read_now == b["book"] + 1 and mv.call("bonfire") == 1 and mv.call("lantern") == 1 and mv.call("horse") == 1)
	var lost_t: Array = []
	for k in ["plant", "harvest", "bakery", "fell", "lantern", "horse", "mail_order", "stall", "star3", "book"]:
		if m.objectives.goal_target(by_id[k]) == null:
			lost_t.append(k)
	m._check("each new goal has somewhere to point (none missing: %s)" % str(lost_t), lost_t.is_empty())
	# --- the same goals through the real game actions (Alex, 2026-12-05: "kept telling me to plant a seed
	# even after I did it": the beds were full when the goal showed, so a count from then never rose)
	var stats0: Variant = Game.flags.get("empire_stats", null)
	var beds_was: Array = m.plots.map(func(pl): return str(pl.crop))
	var growth_was: Array = m.plots.map(func(pl): return float(pl.growth))
	Game.flags["empire_stats"] = {}
	Game.flags["cut"] = {}
	Game.take_item("pastry", Game.count("pastry"))
	Game.take_item("turnip", Game.count("turnip"))
	for pl in m.plots:
		pl.crop = ""
	var full_goals := ["plant", "harvest", "bakery", "fell"]
	var met_before: Array = full_goals.filter(func(k): return g.met(by_id[k]))
	m._check("with empty beds and nothing done, planting, harvest, bakery and felling are not met (%s)" % str(met_before), met_before.is_empty())
	Game.give_tools()
	Game.energy = 90.0
	Game.add_item("turnip_seeds", 2)
	var bed: Node3D = m.plots[0]
	m.player.position = bed.position + Vector3(0, 0, 0.9)
	m._perform(bed, "plant_turnip")
	await m._tool_wait(func(): return bed.crop != "", 20.0)
	m._check("planting through the real action (%s) ticks 'Plant a seed' at once (metric %d)" % [bed.crop, int(g.metric(by_id["plant"]))], bed.crop == "turnip" and g.met(by_id["plant"]))
	bed.crop = ""
	m._check("and it stays done after the bed is dug up or harvested (stat %d)" % EmpireGoals.stat("planted"), g.met(by_id["plant"]))
	bed.plant("turnip")
	bed.growth = bed.hours_needed()
	bed.refresh()
	m._finish_harvest(bed)
	Game.take_item("turnip", Game.count("turnip"))
	m._check("harvesting through the real finish ticks 'Harvest a crop' and sticks once the crop is eaten or sold (stat %d)" % EmpireGoals.stat("harvested"), g.met(by_id["harvest"]))
	Game.coins = maxi(Game.coins, 200)
	var giorgio: Node = m._villager("giorgio")
	if giorgio != null:
		m._buy_bake(giorgio, "bread_loaf")
		Game.take_item("bread_loaf", Game.count("bread_loaf"))
	m._check("buying from Giorgio's bakery ticks its goal and sticks once eaten (giorgio %s, stat %d)" % [str(giorgio != null), EmpireGoals.stat("bakery")], giorgio != null and g.met(by_id["bakery"]))
	var felled_tree = null
	for el in m.god.els:
		if Forage.is_tree(str(el.kind)) and not el.deleted and not el.cut and m.forage.fell_problem(el) == "":
			felled_tree = el
			break
	if felled_tree != null:
		m._finish_chop(felled_tree)
		Game.flags["cut"] = {} # it grows back at dawn: the goal must not need the tree to stay down
		m._check("felling through the real finish ticks 'Fell a tree' and sticks once it has grown back (stat %d)" % EmpireGoals.stat("trees_felled"), g.met(by_id["fell"]))
	else:
		m._check("found a tree to fell", false)
	# she had planted beds already when the goal first showed: they count too, so it is never stuck
	Game.flags["empire_stats"] = {}
	for pl in m.plots:
		pl.crop = "turnip"
	m._check("beds planted before the goal showed count (full beds, no counter: met %s)" % str(g.met(by_id["plant"])), g.met(by_id["plant"]))
	if stats0 == null:
		Game.flags.erase("empire_stats")
	else:
		Game.flags["empire_stats"] = stats0
	for i in m.plots.size():
		m.plots[i].crop = str(beds_was[i])
		m.plots[i].growth = float(growth_was[i])
		m.plots[i].refresh()
	if cut0 == null:
		Game.flags.erase("cut")
	else:
		Game.flags["cut"] = cut0
	m.forage.apply()
	plot0.crop = crop0
	Game.take_item("pastry", 1)
	Game.take_item("turnip", 1)
	Game.take_item("lantern", 1)
	if cut0 == null:
		Game.flags.erase("cut")
	else:
		Game.flags["cut"] = cut0
	if pen0 == null:
		Game.flags.erase("penned")
	else:
		Game.flags["penned"] = pen0
	Game.flags.erase("bonfires")
	Game.flags.erase("horse")
	# --- the last goal opens the next chapter
	for x in g.defs:
		if str(x["id"]) != "ready":
			(g.state()["done"] as Dictionary)[str(x["id"])] = {"day": Game.day, "secs": 0}
	var c2 := Game.coins
	g.check_now()
	m._check("with every other goal done, 'Ready for the next chapter' sets act_ready (%s) and pays nothing (%d)" % [str(Game.flags.get("act_ready")), Game.coins - c2],
		int(Game.flags.get("act_ready", 0)) == 1 and g.is_done("ready") and g.window().is_empty() and Game.coins == c2)
	# put it all back
	for i in m.plots.size():
		m.plots[i].crop = str(beds_start[i])
		m.plots[i].refresh()
	m.wildlife.clear()
	g._card.visible = false
	g._card_t = 0.0
	EmpireGoals.on = false
	Game.flags = keep["flags"]
	Game.day = keep["day"]
	Game.hour = keep["hour"]
	Game.coins = keep["coins"]
	Game.wardrobe = keep["wardrobe"]
	Game.inv = keep["inv"]
	Game.time_running = keep["clock"]
	m.player.position = keep["pos"]
	m.player.walk([])
	await m._wait(0.6)
	m._check("with the check done, the list is off again", not g._panel.visible)
