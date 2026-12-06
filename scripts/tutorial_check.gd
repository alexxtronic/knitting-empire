extends RefCounted
## --only=tutorial: the learn-the-ropes lessons (tutorial.gd, data/tutorial.json; Alex, 2026-12-06).
## After Act 1's guided part each lesson is the first main objective, one step at a time: crops (seeds,
## plant, water), knitting (yarn, the menu, the knit, the reveal), building (B, Walls, a first wall, a
## closed room, a door, a floor, paint), the bonfire (waits for 6 PM, then supplies and the fire) and
## the harvest (waits for a ripe crop). Each step is done by performing the real action. Cards explain
## each step with the game's real numbers; the objective points somewhere; a veteran's save skips what
## it has learnt. Saves 99_tutorial_*.png. Leaves the game as it found it.

const Tutorial = preload("res://scripts/tutorial.gd")
const Objectives = preload("res://scripts/objectives.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")
const Plot = preload("res://scripts/plot.gd")
const HouseBuilder = preload("res://scripts/house_builder.gd")

var m: Node
var tu: Tutorial


func _ob_text() -> String:
	for o in m.objectives.items:
		if str(o["id"]) == "tutorial":
			return str(o["text"])
	return ""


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
	var card: String = m.hud.dlg_text.text
	m._check("its card says crops take different times, from the data: turnips 1 day, honey melons 10 (\"%s\")" % card.substr(0, 150),
		m.hud.dlg_panel.visible and "turnips 1" in card and "honey melons 10" in card and "carrots 2" in card)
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
		m._check("planting through the real finish moves it on to watering (step '%s')" % _step_id(), _step_id() == "water" and "24 game hours" in m.hud.dlg_text.text)
		await m._shot("99_tutorial_card_water.png")
		m._finish_water(plot)
		await _tick()
		m._check("watering it ends the Crops lesson (done %s) with its closing card" % str(tu.st().get("done")), tu.is_done("crops") and "farming loop" in m.hud.dlg_text.text)
		tu.gap = 0.0

	# --- knitting
	await _tick()
	m._check("the next lesson is Knitting (lesson '%s', step '%s')" % [str(tu.st().get("lesson")), _step_id()], str(tu.st().get("lesson")) == "knits" and _step_id() == "yarn")
	m._check("its first card explains rarity: the six tiers like the animals (\"%s\")" % m.hud.dlg_text.text.substr(0, 120), "Common, Rare, Ultra Rare, Legendary, Mythic and Fabled" in m.hud.dlg_text.text)
	await m._shot("99_tutorial_card_rarity.png")
	m._check("the yarn step points at a sheep to shear", m.objectives.items[0].get("target") != null)
	m._check("the bonfire waits: it is 11 in the morning, so Knitting came before it", not tu.is_done("bonfire") and str(tu.st().get("lesson")) == "knits")
	Game.add_item("wool", 3)
	await _tick()
	m._check("lamb wool in the bag moves it on to the knit menu (step '%s')" % _step_id(), _step_id() == "menu")
	var card2: String = m.hud.dlg_text.text
	m._check("the next card explains the odds (75%%, 25%%, 70%%) and that stars are 1 to 5 (\"%s\")" % card2.substr(0, 100), "75%" in card2 and "70%" in card2 and "1 to 5" in card2)
	await m._shot("99_tutorial_card_stars.png")
	m._check("the knit steps point at the rocking chair", m.objectives.items[0].get("target") == m.objectives._chair())
	m.knit_menu.visible = true
	await _tick()
	m._check("opening the knit menu moves on to the knit (step '%s')" % _step_id(), _step_id() == "knit")
	m._check("that card explains autopilot against the game and the price (\"%s\")" % m.hud.dlg_text.text.substr(0, 90), "autopilot" in m.hud.dlg_text.text and "four times" in m.hud.dlg_text.text)
	m.knit_menu.visible = false
	m._finish_knit(2, "common")
	await m._wait(0.5)
	await _tick()
	m._check("knitting a sweater through the real finish shows the reveal and waits at the reveal step (step '%s', reveal %s)" % [_step_id(), str(m.reveal.visible)], _step_id() == "reveal" and m.reveal.visible)
	await m._shot("99_tutorial_reveal.png")
	m.reveal._close(false)
	await m._wait(0.3)
	await _tick()
	m._check("closing the reveal ends the Knitting lesson (done %s)" % str(tu.st().get("done")), tu.is_done("knits") and "knitting loop" in m.hud.dlg_text.text)
	tu.gap = 0.0

	# --- building: the lesson that can be done now goes next, the bonfire still waits
	await _tick()
	m._check("the bonfire still waits in the morning, so Building starts (lesson '%s', step '%s')" % [str(tu.st().get("lesson")), _step_id()],
		str(tu.st().get("lesson")) == "build" and _step_id() == "open")
	m._check("its card names the build key (%s) and walks through the room (\"%s\")" % [tu.main.hud.dlg_text.text.substr(0, 20), m.hud.dlg_text.text.substr(0, 100)], "Press B" in m.hud.dlg_text.text)
	await m._shot("99_tutorial_build_open.png")
	await m._key_tap(KEY_B)
	await m._wait(0.3)
	await _tick()
	m._check("pressing B opens Build and Buy and moves on to Walls (mode %s, step '%s')" % [str(m.mode), _step_id()], int(m.mode) == 1 and _step_id() == "tool")
	m._check("the Walls card gives the real prices (80c or 10 wood: \"%s\")" % m.hud.dlg_text.text.substr(0, 160), "80c or 10 wood" in m.hud.dlg_text.text)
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
		m._check("the door card says the first one is free (\"%s\")" % m.hud.dlg_text.text.substr(0, 100), "first door is free" in m.hud.dlg_text.text)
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
		m._check("leaving Build and Buy ends the Building lesson, paint optional (done %s)" % str(tu.st().get("done")), tu.is_done("build") and "same tools work" in m.hud.dlg_text.text)
		tu.gap = 0.0

	# --- the bonfire: waits for evening, then supplies and the fire
	await _tick()
	m._check("nothing is running in the morning with only the harvest and the bonfire left (lesson '%s')" % str(tu.st().get("lesson")), str(tu.st().get("lesson")) == "")
	m._check("and no tutorial objective shows (\"%s\")" % _ob_text(), _ob_text() == "")
	Game.hour = 19.0
	await _tick()
	m._check("from 7 PM the Bonfires lesson starts at its supplies step (lesson '%s', step '%s')" % [str(tu.st().get("lesson")), _step_id()], str(tu.st().get("lesson")) == "bonfire" and _step_id() == "supplies")
	var bt: String = m.hud.dlg_text.text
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
	m._check("lighting a fire ends the Bonfires lesson (fires %d, done %s)" % [m.bonfire.fires.size(), str(tu.st().get("done"))], tu.is_done("bonfire") and "burns until dawn" in m.hud.dlg_text.text)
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
		m._check("harvesting it finishes every lesson (done %s)" % str(tu.st().get("done")), tu.is_done("harvest") and (tu.st().get("done") as Array).size() == 5)
	await _tick()
	m._check("with every lesson done no tutorial objective is left", _ob_text() == "" and tu.objective().is_empty())

	# --- a veteran's save: what she has learnt is skipped
	Game.flags.erase("tutorial")
	tu.gap = 0.0
	Game.flags["built_walls"] = {"0,0,h": "wall", "2,0,h": "wall", "4,0,h": "wall", "6,0,h": "wall"}
	Game.flags["empire_stats"] = {"harvested": 9}
	Game.knit_xp = 20
	Game.hour = 11.0
	await _tick()
	m._check("an old save that has built walls, harvested a lot and knitted a lot skips those lessons (done %s, lesson '%s')" % [str(tu.st().get("done")), str(tu.st().get("lesson"))],
		tu.is_done("build") and tu.is_done("crops") and tu.is_done("knits") and str(tu.st().get("lesson")) == "")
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
