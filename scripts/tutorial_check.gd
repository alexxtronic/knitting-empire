extends RefCounted
## --only=tutorial: the learn-the-ropes lessons (tutorial.gd, data/tutorial.json; Alex, 2026-12-06).
## After Act 1's guided part each lesson is the first main objective, one step at a time: crops (seeds,
## plant, water), knitting (yarn, the menu, the knit, the reveal), building (B, Walls, a first wall, a
## closed room, a door, a floor, paint), the bonfire (waits for 6 PM, then supplies and the fire) and
## the harvest (waits for a ripe crop). Each step is done by performing the real action. Cards explain
## each step with the game's real numbers; the objective points somewhere; a veteran's save skips what
## it has learnt. Then the 2026-12-08 lessons (_new_lessons): "A tidy town" (reputation.gd's litter),
## "The bell" (quests.gd), Rosa's winding card and Gary's four town cards, each with its module switched
## on for the check and off again: started by its condition, each step by the real action, each card
## once with its speaker, a lesson stepping down to a side line while a story step leads, a veteran's
## save skipping it. Saves 99_tutorial_*.png. Leaves the game as it found it.

const Tutorial = preload("res://scripts/tutorial.gd")
const Objectives = preload("res://scripts/objectives.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")
const Plot = preload("res://scripts/plot.gd")
const HouseBuilder = preload("res://scripts/house_builder.gd")
const Reputation = preload("res://scripts/reputation.gd")
const Quests = preload("res://scripts/quests.gd")
const TownGrowth = preload("res://scripts/town_growth.gd")
const Town = preload("res://scripts/town.gd")

var m: Node
var tu: Tutorial


func _ob_text() -> String:
	for o in m.objectives.items:
		if str(o["id"]) == "tutorial":
			return str(o["text"])
	return ""


## The step-by-step lessons of 2026-12-10 (ids a_*, b_*): --only=onboard checks them, so this check marks them done.
func _guide_ids() -> Array:
	return tu.lessons().map(func(l): return str(l.get("id", ""))).filter(func(i): return i.begins_with("a_") or i.begins_with("b_"))


## What the lesson card says now (the guide card since 2026-12-10), or the dialogue box.
func _said() -> String:
	var w: String = tu.card_words()
	return w if w != "" else str(m.hud.dlg_text.text)


func _shown() -> bool:
	return tu.card != null and tu.card.visible


func _who() -> String:
	return str(tu.card._name.text) if _shown() else str(m.hud.dlg_name.text)


func _tick(secs := 0.3) -> void:
	tu.tick()
	m.objectives._refresh()
	await m._wait(secs)


func _step_id() -> String:
	return str(tu.current_step().get("id", ""))


func run(mm: Node) -> void:
	m = mm
	tu = m.tutorial
	var keep := {"flags": Game.flags.duplicate(true), "inv": Game.inv.duplicate(true), "coins": Game.coins, "hour": Game.hour,
		"on": Tutorial.on, "ob_on": Objectives.on, "goals_on": EmpireGoals.on, "clock": Game.time_running, "pos": m.player.position,
		"reveal": m.reveal_in_tests, "xp": Game.knit_xp}
	var furn_moved: Array = []
	var plots_was: Array = []
	Game.time_running = false
	m.hud.hide_dialogue()
	m.hud.tip_panel.visible = false
	Tutorial.on = true
	Objectives.on = true
	EmpireGoals.on = false
	m.reveal_in_tests = true
	for k in ["tutorial", "built_walls", "built_paid", "house_openings", "floors", "floors_paid", "wall_paint", "door_pending", "legacy_doors",
			"empire_stats", "objective", "tutorial_bonfire_lit", "bonfires"]:
		Game.flags.erase(k)
	Game.flags["act1_done"] = true
	Game.flags["story_farm"] = true
	Game.hour = 11.0
	Game.coins = 5000
	for k in Game.inv.keys():
		if str(k).ends_with("_seeds") or str(k) in ["wool", "wood", "matches"]:
			Game.inv.erase(k)
	tu.st()["done"] = _guide_ids() # the guide lessons have their own check (--only=onboard)
	m.set_mode(0)
	for p in m.plots: # no other bed is planted or wet, so each step is the one she does here
		plots_was.append(p.to_dict())
		p.clear_crop()
		p.watered = false
	m.player.position = Vector3(10.5, 0, 7.5)
	m.builder.refresh_world()
	m.objectives.untrack()
	await m._wait(0.3)

	# --- the lessons come one at a time as the first main objective
	await _tick()
	m._check("after Act 1 the first lesson starts: Crops, step 1 (lesson '%s', step '%s')" % [str(tu.st().get("lesson")), _step_id()],
		str(tu.st().get("lesson")) == "crops" and _step_id() == "seeds")
	var mains: Array = m.objectives.items.filter(func(o): return str(o["kind"]) == "main")
	m._check("it is the first main objective, ahead of the Next line and the goals (\"%s\")" % _ob_text(),
		not mains.is_empty() and str(mains[0]["id"]) == "tutorial" and _ob_text().begins_with("Crops 1/3") and "Builder's Delight" in _ob_text())
	var tgt: Variant = m.objectives.items[0].get("target")
	m._check("and it points at Steve to buy seeds (%s)" % str(tgt), tgt != null and tgt == m._villager("steve"))
	var card: String = _said()
	m._check("its card says crops take different times, from the data: turnips 1 day, honey melons 10 (\"%s\")" % card.substr(0, 150),
		_shown() and "turnips 1" in card and "honey melons 10" in card and "carrots 2" in card)
	await m._shot("99_tutorial_card_crops.png")
	m.objectives.track("main")
	await m._wait(0.6)
	await m._shot("99_tutorial_box.png")
	# crops: seeds, plant, water
	Game.add_item("turnip_seeds", 3)
	await _tick()
	m._check("holding seed packets moves it on to planting (step '%s', \"%s\")" % [_step_id(), _ob_text()], _step_id() == "plant" and "Crops 2/3" in _ob_text())
	m._check("the planting step points at a bed", m.objectives.items[0].get("target") is Node3D)
	var plot = null
	for p in m.plots:
		if str(p.crop) == "":
			plot = p
			break
	m._check("there is an empty bed to plant", plot != null)
	if plot != null:
		plot.watered = false
		m._finish_plant(plot, "turnip")
		await _tick()
		m._check("planting through the real finish moves it on to watering (step '%s')" % _step_id(), _step_id() == "water" and "24 game hours" in _said())
		await m._shot("99_tutorial_card_water.png")
		m._finish_water(plot)
		await _tick()
		m._check("watering it ends the Crops lesson (done %s) with its closing card" % str(tu.st().get("done")), tu.is_done("crops") and "farming loop" in _said())
		tu.gap = 0.0

	# --- knitting
	await _tick()
	m._check("the next lesson is Knitting (lesson '%s', step '%s')" % [str(tu.st().get("lesson")), _step_id()], str(tu.st().get("lesson")) == "knits" and _step_id() == "yarn")
	m._check("its first card explains rarity: the six tiers like the animals (\"%s\")" % _said().substr(0, 120), "Common, Rare, Ultra Rare, Legendary, Mythic and Fabled" in _said())
	await m._shot("99_tutorial_card_rarity.png")
	m._check("the yarn step points at a sheep to shear", m.objectives.items[0].get("target") != null)
	m._check("the bonfire waits: it is 11 in the morning, so Knitting came before it", not tu.is_done("bonfire") and str(tu.st().get("lesson")) == "knits")
	Game.add_item("wool", 3)
	await _tick()
	m._check("lamb wool in the bag moves it on to the knit menu (step '%s')" % _step_id(), _step_id() == "menu")
	var card2: String = _said()
	m._check("the next card explains the odds (75%%, 25%%, 70%%) and that stars are 1 to 5 (\"%s\")" % card2.substr(0, 100), "75%" in card2 and "70%" in card2 and "1 to 5" in card2)
	await m._shot("99_tutorial_card_stars.png")
	m._check("the knit steps point at the rocking chair", m.objectives.items[0].get("target") == m.objectives._chair())
	m.knit_menu.visible = true
	await _tick()
	m._check("opening the knit menu moves on to the knit (step '%s')" % _step_id(), _step_id() == "knit")
	m._check("that card explains autopilot against the game and the price (\"%s\")" % _said().substr(0, 90), "autopilot" in _said() and "four times" in _said())
	m.knit_menu.visible = false
	m._finish_knit(2, "common")
	await m._wait(0.5)
	await _tick()
	m._check("knitting a sweater through the real finish shows the reveal and waits at the reveal step (step '%s', reveal %s)" % [_step_id(), str(m.reveal.visible)], _step_id() == "reveal" and m.reveal.visible)
	await m._shot("99_tutorial_reveal.png")
	m.reveal._close(false)
	await m._wait(0.3)
	await _tick()
	m._check("closing the reveal ends the Knitting lesson (done %s)" % str(tu.st().get("done")), tu.is_done("knits") and "knitting loop" in _said())
	tu.gap = 0.0

	# --- building: the lesson that can be done now goes next, the bonfire still waits
	await _tick()
	m._check("the bonfire still waits in the morning, so Building starts (lesson '%s', step '%s')" % [str(tu.st().get("lesson")), _step_id()],
		str(tu.st().get("lesson")) == "build" and _step_id() == "open")
	m._check("its card names the build key (%s) and walks through the room (\"%s\")" % [_said().substr(0, 20), _said().substr(0, 100)], "Press B" in _said())
	await m._shot("99_tutorial_build_open.png")
	await m._key_tap(KEY_B)
	await m._wait(0.3)
	await _tick()
	m._check("pressing B opens Build and Buy and moves on to Walls (mode %s, step '%s')" % [str(m.mode), _step_id()], int(m.mode) == 1 and _step_id() == "tool")
	m._check("the Walls card gives the real prices (80c or 10 wood: \"%s\")" % _said().substr(0, 160), "80c or 10 wood" in _said())
	m.hud.wall_tool_chosen.emit("wall")
	await m._wait(0.2)
	await _tick()
	m._check("choosing the wall tool moves on to the first wall (step '%s')" % _step_id(), _step_id() == "wall1")
	await m._shot("99_tutorial_build_wall.png")
	# the first room that fits against the house
	var furn_in_way: Array = []
	for f in m.furniture:
		if is_instance_valid(f) and m.interior_rect().grow(0.6).intersects(f.footprint()):
			furn_in_way.append([f, f.position])
			f.position = Vector3(-40.0 - 2.0 * furn_in_way.size(), 0, 24.0)
	furn_moved = furn_in_way
	m._rebuild_grid()
	var candidates := [["2,6,v", "2,8,h", "4,8,h", "6,6,v"], ["-2,2,h", "-2,2,v", "-2,4,v", "-2,6,h"], ["0,6,v", "0,8,h", "2,8,h", "4,6,v"]]
	var room: Array = []
	for cand in candidates:
		var ok := true
		var trial := {}
		for k in cand:
			var c: Dictionary = m.builder.check(k)
			if not c["ok"]:
				ok = false
				break
			trial[k] = "wall"
			Game.set_flag("built_walls", trial.duplicate())
		Game.flags.erase("built_walls")
		if ok:
			room = cand
			break
	m.builder.compute()
	m._check("there is room for a room against the house (%s)" % str(room), not room.is_empty())
	if not room.is_empty():
		m.builder.place(room[0])
		await _tick()
		m._check("a first wall moves on to closing a room (step '%s', %d wall)" % [_step_id(), (Game.flags.get("built_walls", {}) as Dictionary).size()], _step_id() == "room")
		await m._shot("99_tutorial_build_room.png")
		for i in range(1, room.size()):
			m.builder.place(room[i])
		await m._wait(0.3)
		await _tick()
		m._check("a closed room moves on to the door (rooms %d, step '%s')" % [m.builder.rooms.size(), _step_id()], m.builder.rooms.size() >= 1 and _step_id() == "door")
		m._check("the door card says the first one is free (\"%s\")" % _said().substr(0, 100), "first door is free" in _said())
		var r: Dictionary = m.builder.rooms[0]
		var shared_k: String = str((r["shared"] as Array)[0]) if not (r.get("shared", []) as Array).is_empty() else room[0]
		for sk in (r.get("shared", []) as Array):
			var oc: Dictionary = m.builder.opening_check(str(sk), "hdoor")
			if not oc.is_empty() and bool(oc["ok"]):
				shared_k = str(sk)
				break
		m.builder.set_opening(shared_k, "hdoor")
		await m._wait(0.3)
		await _tick()
		m._check("a door moves on to the floor (step '%s')" % _step_id(), _step_id() == "floor")
		await m._shot("99_tutorial_build_floor.png")
		m.builder.lay_floor(r["cells"], "carpet_grey")
		await m._wait(0.3)
		await _tick()
		m._check("a laid floor moves on to the optional paint step (step '%s')" % _step_id(), _step_id() == "paint")
		await m._shot("99_tutorial_build_paint.png")
		m.set_mode(0)
		await m._wait(0.2)
		await _tick()
		m._check("leaving Build and Buy ends the Building lesson, paint optional (done %s)" % str(tu.st().get("done")), tu.is_done("build") and "same tools work" in _said())
		tu.gap = 0.0

	# --- the bonfire: waits for evening, then supplies and the fire
	await _tick()
	m._check("nothing is running in the morning with only the harvest and the bonfire left (lesson '%s')" % str(tu.st().get("lesson")), str(tu.st().get("lesson")) == "")
	m._check("and no tutorial objective shows (\"%s\")" % _ob_text(), _ob_text() == "")
	Game.hour = 19.0
	await _tick()
	m._check("from 7 PM the Bonfires lesson starts at its supplies step (lesson '%s', step '%s')" % [str(tu.st().get("lesson")), _step_id()], str(tu.st().get("lesson")) == "bonfire" and _step_id() == "supplies")
	var bt: String = _said()
	m._check("its card gives the real numbers: 10 wood, a match, 20 matches for 30c (\"%s\")" % bt.substr(0, 140), "10 wood" in bt and "20 matches for 30c" in bt)
	m._check("the supplies step sends her to Steve", m.objectives.items[0].get("target") == m._villager("steve"))
	await m._shot("99_tutorial_bonfire_supplies.png")
	Game.add_item("wood", 10)
	Game.add_item("matches", 1)
	await _tick()
	m._check("wood and a match move on to lighting it (step '%s')" % _step_id(), _step_id() == "light")
	m._check("that step points at open ground by the house", m.objectives.items[0].get("target") is Vector3)
	await m._shot("99_tutorial_bonfire_light.png")
	var spot := Vector3(16.0, 0, 14.0)
	m.bonfire._finish(spot)
	await m._wait(0.3)
	await _tick()
	m._check("lighting a fire ends the Bonfires lesson (fires %d, done %s)" % [m.bonfire.fires.size(), str(tu.st().get("done"))], tu.is_done("bonfire") and "burns until dawn" in _said())
	tu.gap = 0.0
	await m._shot("99_tutorial_bonfire_done.png")
	for f in m.bonfire.fires.duplicate():
		f.queue_free()
	m.bonfire.fires.clear()
	Game.flags.erase("bonfires")

	# --- the harvest waits for a ripe crop
	Game.hour = 11.0
	await _tick()
	m._check("the harvest lesson waits while no crop is ripe (lesson '%s')" % str(tu.st().get("lesson")), str(tu.st().get("lesson")) == "")
	if plot != null:
		plot.growth = 9999.0
		plot.refresh()
		await _tick()
		m._check("a ripe crop starts the harvest lesson (ripe %s, step '%s')" % [str(plot.is_ready()), _step_id()], plot.is_ready() and str(tu.st().get("lesson")) == "harvest" and _step_id() == "harvest")
		m._check("and points at that bed", m.objectives.items[0].get("target") == plot)
		m._finish_harvest(plot)
		await _tick()
		m._check("harvesting it finishes every lesson (done %s)" % str(tu.st().get("done")), ["crops", "knits", "build", "bonfire", "harvest"].all(func(x): return tu.is_done(x)) and str(tu.st().get("lesson")) == "")
	await _tick()
	m._check("with every lesson done no tutorial objective is left", _ob_text() == "" and tu.objective().is_empty())

	await _new_lessons()

	# --- a veteran's save: what she has learnt is skipped
	Game.flags.erase("tutorial")
	tu.gap = 0.0
	Game.flags["built_walls"] = {"0,0,h": "wall", "2,0,h": "wall", "4,0,h": "wall", "6,0,h": "wall"}
	Game.flags["empire_stats"] = {"harvested": 9}
	Game.knit_xp = 20
	Game.hour = 11.0
	await _tick()
	m._check("an old save that has built walls, harvested a lot and knitted a lot skips those lessons (done %s, lesson '%s')" % [str(tu.st().get("done")), str(tu.st().get("lesson"))],
		tu.is_done("build") and tu.is_done("crops") and tu.is_done("knits") and not str(tu.st().get("lesson")) in ["build", "crops", "knits"])
	# skipping them all
	Game.flags.erase("tutorial")
	Game.flags["built_walls"] = {}
	Game.flags["empire_stats"] = {}
	Game.knit_xp = 0
	tu.skip_all()
	await _tick()
	m._check("skip_all() ends the lessons for good (objective \"%s\")" % _ob_text(), _ob_text() == "" and not tu.active())
	# during Act 1's guided part nothing shows
	Game.flags.erase("tutorial")
	Game.flags.erase("act1_done")
	await _tick()
	m._check("nothing starts during Act 1's guided part", str(tu.st().get("lesson")) == "" and tu.objective().is_empty())

	# --- put the game back
	for pair in furn_moved:
		if is_instance_valid(pair[0]):
			(pair[0] as Node3D).position = pair[1]
	Game.flags = keep["flags"]
	Game.inv = keep["inv"]
	Game.coins = keep["coins"]
	Game.hour = keep["hour"]
	Game.knit_xp = keep["xp"]
	Tutorial.on = keep["on"]
	Objectives.on = keep["ob_on"]
	EmpireGoals.on = keep["goals_on"]
	Game.time_running = keep["clock"]
	m.reveal_in_tests = keep["reveal"]
	m.player.position = keep["pos"]
	for i in mini(plots_was.size(), m.plots.size()):
		m.plots[i].from_dict(plots_was[i])
	m.builder.refresh_world()
	m.hud.hide_dialogue()
	m.objectives.untrack()
	_drop_litter()


# --- the 2026-12-08 lessons and cards ------------------------------------------------------------------

func _drop_litter() -> void:
	var rep = m.reputation
	for p in rep.pieces:
		if is_instance_valid(p):
			p.queue_free()
	rep.pieces.clear()
	rep._built_day = -999


func _ob(id: String) -> Dictionary:
	for o in m.objectives.items:
		if str(o["id"]) == id:
			return o
	return {}


## A clean slate for the next lesson: the box shut, no gap or hold.
func _quiet() -> void:
	m.hud.hide_dialogue()
	tu.gap = 0.0
	tu.hold = 0.0
	if tu.card != null and tu.card.shown_key.begins_with("done:"): # a closing card on the guide card, as the dialogue box was cleared
		tu.card.hide_card()
		tu._done_t = 0.0


func _new_lessons() -> void:
	var rep = m.reputation
	var q = m.quests
	var tg = m.towngrowth
	var ons := [Reputation.on, Quests.on, TownGrowth.on]
	var flags0: Dictionary = Game.flags.duplicate(true)
	var act0 := Game.act
	var coins0 := Game.coins
	var pos0: Vector3 = m.player.position
	var furn0: Array = m.furniture.duplicate()
	var s: Dictionary = tu.st()
	s["done"] = ["crops", "knits", "build", "bonfire", "harvest", "helpers"] + _guide_ids()
	s["lesson"] = ""
	s["told"] = []
	s["cards_seen"] = true
	for k in ["reputation", "quests", "rep_grabber", "has_bell", "town_name"]:
		Game.flags.erase(k)
	Game.act = 1
	Game.hour = 11.0
	_quiet()

	# --- A tidy town
	await _tick()
	m._check("tidy: no litter lesson while the reputation module is off (lesson '%s')" % str(s.get("lesson")), str(s.get("lesson")) == "")
	Reputation.on = true
	m.player.position = Town.TOWN_ARRIVE
	m.cam_target = m.player.position
	await m._wait(1.2)
	_quiet()
	await _tick()
	m._check("tidy: litter lying in town (%d) starts 'A tidy town' at picking up (lesson '%s', step '%s')" % [rep.pieces.size(), str(s.get("lesson")), _step_id()],
		rep.pieces.size() > 0 and str(s.get("lesson")) == "tidy" and _step_id() == "rep_pick")
	m._check("tidy: Officer Bekka says it (\"%s: %s\")" % [_who(), _said().substr(0, 80)], _shown() and _who() == "Officer Bekka" and "litter" in _said())
	var mains: Array = m.objectives.items.filter(func(o): return str(o["kind"]) == "main")
	m._check("tidy: it is the first main objective (\"%s\") and points at a piece of litter" % _ob_text(),
		not mains.is_empty() and str(mains[0]["id"]) == "tutorial" and _ob_text().begins_with("A tidy town 1/4") and mains[0].get("target") is Vector3 and rep.pieces.any(func(p): return p.global_position.distance_to(mains[0]["target"]) < 0.01))
	await m._shot("99_tutorial_card_tidy.png")
	# a story step leads: the lesson steps down to a side line
	var fake := func() -> Array: return [{"id": "story_check", "kind": "main", "text": "A story step for the check", "target": null}]
	m.extra_objectives.append(fake)
	await _tick()
	mains = m.objectives.items.filter(func(o): return str(o["kind"]) == "main")
	var side: Dictionary = _ob("tutorial_side")
	m._check("tidy: while a story step leads (\"%s\") the lesson yields to a side line (\"%s\")" % [str(mains[0]["text"]) if not mains.is_empty() else "-", str(side.get("text", "-"))],
		not mains.is_empty() and str(mains[0]["id"]) == "story_check" and _ob_text() == "" and str(side.get("kind", "")) == "side" and "A tidy town" in str(side.get("text", "")))
	m.extra_objectives.erase(fake)
	await _tick()
	m._check("tidy: and leads again once the story has nothing (\"%s\")" % _ob_text(), _ob_text().begins_with("A tidy town") and _ob("tutorial_side").is_empty())
	# by hand
	var p0 = rep.pieces[0]
	m.player.position = p0.position + Vector3(1.5, 0, 1.0)
	m._perform(p0, "rep_pick")
	await m._wait(float(rep.L("hand_secs", 1.6)) + 0.8)
	_quiet()
	await _tick()
	var steve = m._villager("steve")
	m._check("tidy: picking a piece up by hand moves on to the grabber (picked %d, step '%s')" % [int(rep.st()["picked"]), _step_id()], _step_id() == "rep_grabber")
	m._check("tidy: its card gives Steve's real price (\"%s\") and the objective points at Steve" % _said().substr(0, 120),
		("%dc" % int(rep.cfg["grabber"]["price"])) in _said() and _ob("tutorial").get("target") == steve)
	Game.coins = 500
	m._villager_action(steve, "rep_grabber")
	_quiet()
	await _tick()
	m._check("tidy: buying the grabber through Steve's row moves on to the bin (step '%s', \"%s\")" % [_step_id(), _ob_text()], rep.has_grabber() and _step_id() == "rep_bin" and "5 pieces" in _ob_text())
	var n := 0
	for p in rep.pieces.duplicate():
		if n >= 5:
			break
		rep.grab(p)
		n += 1
	await _tick()
	m._check("tidy: carrying litter, the objective points at a bin", rep.bins().has(_ob("tutorial").get("target")))
	var bins: Array = rep.bins()
	if not bins.is_empty():
		m.player.position = bins[0].global_position + Vector3(1.2, 0, 0)
		await m._wait(0.8)
	_quiet()
	await _tick()
	m._check("tidy: %d pieces in a bin move on to the reputation panel (binned %d, step '%s')" % [n, int(rep.st()["binned"]), _step_id()], _step_id() == "rep_panel")
	rep.toggle_panel()
	_quiet()
	await _tick()
	m._check("tidy: opening the panel ends the lesson with Bekka's card on what reputation does (\"%s\")" % _said().substr(0, 120),
		tu.is_done("tidy") and _who() == "Officer Bekka" and "face to face" in _said() and "good deed" in _said())
	await m._shot("99_tutorial_tidy_done.png")
	rep.toggle_panel()
	# a veteran: reputation already at level 2
	s["done"] = (s["done"] as Array).filter(func(x): return x != "tidy")
	s["told"] = []
	rep.add("tutorial_check", 40.0)
	_quiet()
	await _tick()
	m._check("tidy: a save already at reputation level %d skips the lesson untaught" % rep.level(), tu.is_done("tidy") and not (s["told"] as Array).has("tidy:rep_pick") and str(s.get("lesson")) == "")
	(rep.st()["bonus"] as Dictionary).erase("tutorial_check")
	Reputation.on = false
	_drop_litter()

	# --- The bell
	Quests.on = true
	Game.flags["quests"] = {"salt": 4242, "opened": Game.day - 10}
	m.player.position = pos0
	await m._wait(0.6)
	_quiet()
	await _tick()
	var rowan = m._villager("rowan")
	m._check("bell: with a hunt to ask for (%s) 'The bell' starts at Rowan's bell (lesson '%s', step '%s')" % [q.next_hunt(), str(s.get("lesson")), _step_id()],
		str(s.get("lesson")) == "bell" and _step_id() == "q_bell")
	m._check("bell: Shepherd Rowan says it and the objective points at him (\"%s\")" % _ob_text(),
		_who() == "Shepherd Rowan" and _ob_text().begins_with("The bell 1/3") and _ob("tutorial").get("target") == rowan)
	await m._shot("99_tutorial_card_bell.png")
	m._villager_action(rowan, "q_lend_bell")
	var lend: String = m.hud.dlg_text.text
	await _tick()
	m._check("bell: taking the bell moves on to ringing it (step '%s') and Rowan's own line isn't covered by the next card (\"%s\")" % [_step_id(), lend.substr(0, 60)],
		Game.flag("has_bell") == true and _step_id() == "q_ring" and m.hud.dlg_text.text == lend and not (s["told"] as Array).has("bell:q_ring"))
	_quiet()
	await _tick()
	m._check("bell: once the box is free the card names the bell key (\"%s\")" % _said().substr(0, 60), _shown() and "with N" in _said())
	var hr: Rect2 = m.house_rect()
	m.player.position = Vector3(hr.get_center().x, 0, hr.end.y + 6.0)
	await m._wait(0.3)
	var rang: bool = q.ring()
	_quiet()
	await _tick()
	_quiet() # the step's hold (so a line just said can be read) ran from that tick
	await _tick()
	m._check("bell: ringing it out of doors (%s) moves on to asking (step '%s', \"%s\")" % [str(rang), _step_id(), _ob_text()],
		rang and _step_id() == "q_ask" and "Shepherd Rowan" in _ob_text() and _ob("tutorial").get("target") == rowan)
	m._check("bell: Rowan's card sends her to himself (\"%s\")" % _said().substr(0, 140), "me, as it happens" in _said())
	var hid: String = q.next_hunt()
	m._villager_action(rowan, "q_hunt_ask:" + hid)
	var ask: String = m.hud.dlg_text.text
	await _tick()
	m._check("bell: asking ends the lesson, but the closing card waits behind the hunt's first clue (\"%s\")" % ask.substr(0, 60),
		tu.is_done("bell") and m.hud.dlg_text.text == ask and not tu.pending_outro.is_empty())
	_quiet()
	await _tick()
	m._check("bell: then the closing card explains the clues, the near misses and the bell (\"%s\")" % _said().substr(0, 120),
		"land" in _said() and "hour" in _said() and "bell" in _said() and tu.pending_outro.is_empty())
	await m._shot("99_tutorial_bell_done.png")
	s["done"] = (s["done"] as Array).filter(func(x): return x != "bell")
	s["told"] = []
	(q.hstate(hid) as Dictionary)["stage"] = "done"
	_quiet()
	await _tick()
	m._check("bell: a save that has found a coloured animal skips it untaught", tu.is_done("bell") and str(s.get("lesson")) == "" and not _shown())

	# --- Rosa's winding card
	Game.flags["quests"] = {"salt": 4242, "opened": Game.day - 10}
	var rosa = m._villager("rosa")
	s["told"] = []
	_quiet()
	await _tick()
	m._check("wind: no winding card far from Rosa", not tu.card_told("mini_wind"))
	m.player.position = rosa.global_position + Vector3(2.0, 0, 1.0)
	m.cam_target = m.player.position
	await m._wait(0.4)
	_quiet()
	await _tick()
	m._check("wind: near Rosa her winding card shows once (\"%s: %s\")" % [m.hud.dlg_name.text, m.hud.dlg_text.text.substr(0, 80)],
		tu.card_told("mini_wind") and m.hud.dlg_name.text == "Rosa" and "Space" in m.hud.dlg_text.text and str(s.get("lesson")) == "" and _ob_text() == "")
	await m._shot("99_tutorial_card_wind.png")
	_quiet()
	await _tick()
	m._check("wind: and not again", not m.hud.dlg_panel.visible)
	s["told"] = []
	s["cards_seen"] = false
	(Game.flags["quests"] as Dictionary)["plays"] = {"wind": {"day": Game.day - 3, "n": 1}}
	_quiet()
	await _tick()
	m._check("wind: an old save that has wound wool before marks it told unseen", tu.card_told("mini_wind") and not m.hud.dlg_panel.visible)
	Quests.on = false

	# --- Gary's town cards
	TownGrowth.on = true
	Game.act = 2
	s["told"] = []
	s["cards_seen"] = true
	var plot: String = tg.first_plot()
	Game.set_flag("plots_owned", [plot])
	m.builder.refresh_world()
	var pr: Rect2 = HouseBuilder.plot_rect(HouseBuilder.plot_def(plot))
	m.player.position = Vector3(pr.get_center().x, 0, pr.end.y + 3.0)
	_quiet()
	await _tick()
	m._check("town: a large plot of hers in Act 2 brings Gary's card on roads (\"%s: %s\")" % [m.hud.dlg_name.text, m.hud.dlg_text.text.substr(0, 80)],
		tu.card_told("town_plot") and m.hud.dlg_name.text == "Gary" and "road" in m.hud.dlg_text.text and _ob_text() == "")
	await m._shot("99_tutorial_card_town.png")
	var co = m._spawn_furniture("co_cafe", Vector3(pr.get_center().x - 12.0, 0, pr.get_center().y), 0)
	m._rebuild_grid()
	tg.sync()
	_quiet()
	await _tick()
	m._check("town: her first company brings the card on the town hall (shops %d)" % tg.shops().size(), tu.card_told("town_first") and "town hall" in m.hud.dlg_text.text)
	var hall = m._spawn_furniture("co_townhall", Vector3(pr.get_center().x + 10.0, 0, pr.get_center().y), 0)
	m._rebuild_grid()
	tg.sync()
	_quiet()
	await _tick()
	m._check("town: a town hall brings the card on its commission and naming (hall %s)" % str(tg.hall() != null), tu.card_told("town_hall") and "name" in m.hud.dlg_text.text)
	Game.set_flag("town_name", "Tickleby")
	_quiet()
	await _tick()
	m._check("town: naming it brings the card on ranks and the Towns panel (\"%s\")" % m.hud.dlg_text.text.substr(0, 100), tu.card_told("town_named") and "Your towns" in m.hud.dlg_text.text and "Village" in m.hud.dlg_text.text)
	s["told"] = []
	s["cards_seen"] = false
	_quiet()
	await _tick()
	m._check("town: an old save with a town hall standing marks every town card told unseen",
		tu.card_told("town_plot") and tu.card_told("town_named") and not m.hud.dlg_panel.visible)
	for x in m.furniture.duplicate():
		if not furn0.has(x):
			m.furniture.erase(x)
			x.queue_free()
	TownGrowth.on = false

	# --- put it back
	Reputation.on = ons[0]
	Quests.on = ons[1]
	TownGrowth.on = ons[2]
	Game.flags = flags0
	Game.act = act0
	Game.coins = coins0
	m.player.position = pos0
	tg.sync()
	m.builder.refresh_world()
	m._rebuild_grid()
	q.reset()
	_drop_litter()
	_quiet()
	tu = m.tutorial
