extends RefCounted
## --only=knit (after knit_flow_check.gd): the knit menu (Alex, 2026-12-02; knit_craft.gd). The
## rocking chair's two rows (Knit, Design); the menu from first person keeps the pointer; Alex's three example mixes giving his numbers exactly; 2★, 2★, 4★
## making a 3★ knit; the menu's cards, slots and live meter (97_knit_menu.png); plain wool alone
## filling the slots by itself; the chosen units spent and no others; the autopilot's roll the same
## for the same save; playing the game for better odds. Leaves the game as it found it.

const KnitCraft = preload("res://scripts/knit_craft.gd")
const Stars = preload("res://scripts/stars.gd")
const KnitGame = preload("res://scripts/knit_game.gd")
const Data = preload("res://scripts/data.gd")
const SweaterSale = preload("res://scripts/sweater_sale.gd")


func run(m: Node) -> void:
	var keep := {"flags": Game.flags.duplicate(true), "inv": Game.inv.duplicate(true), "s": Game.sweaters.duplicate(), "d": Game.sweater_designs.duplicate(),
		"f": Game.sweater_fibres.duplicate(), "t": Game.sweater_tiers.duplicate(), "w": Game.wardrobe.duplicate(), "wd": Game.worn_design, "wq": Game.worn_quality, "xp": Game.knit_xp,
		"energy": Game.energy, "clock": Game.time_running, "stars": Stars.on}
	m.hud.hide_dialogue()
	var chair = null
	for f in m.furniture:
		if is_instance_valid(f) and f.item_id == "rocking_chair":
			chair = f
	if chair == null:
		m._check("knit menu: there is a rocking chair", false)
		return
	Game.flags.erase("needles")
	Game.flags.erase("pranks")
	Game.flags["act1_done"] = true
	Game.knit_xp = maxi(Game.knit_xp, 1)
	# --- two rows (Alex, 2026-12-03: no Rest or Read on the rocking chair; the armchair keeps them)
	var ids: Array = m._actions_for(chair).map(func(a): return str(a["id"]))
	m._check("knit menu: the rocking chair has two rows, Knit and Design (%s)" % str(ids), ids == ["knit", "design_pattern"])
	# --- the rarity from the yarn (Alex, 2026-12-03): the rarest tier in the slots and how many hold it
	var w := {"id": "wool", "stars": 1}
	var fx := {"id": "fox_fibre", "stars": 1}
	var cm := {"id": "cashmere", "stars": 1}
	var a: Array = m.knit_odds([w, w, w], false)
	var b: Array = m.knit_odds([w, w, fx], false)
	var c: Array = m.knit_odds([w, fx, fx], false)
	var d3: Array = m.knit_odds([fx, fx, fx], false)
	var top: Array = m.knit_odds([cm, cm, cm], false)
	m._check("knit menu: the odds by tier (Common, Rare, Ultra Rare ...): 3 wool %s, 1 fox %s, 2 fox %s, 3 fox %s, 3 cashmere %s" % [a.slice(0, 3), b.slice(0, 3), c.slice(0, 3), d3.slice(0, 3), top.slice(4, 6)],
		a.slice(0, 3) == [75.0, 25.0, 0.0] and b.slice(0, 3) == [30.0, 70.0, 0.0] and c.slice(0, 3) == [0.0, 100.0, 0.0] and d3.slice(0, 3) == [0.0, 75.0, 25.0] and top[5] == 100.0)
	var rolls := []
	for case in [[[w, w, fx], 20.0], [[w, w, fx], 50.0], [[w, fx, fx], 99.0], [[fx, fx, fx], 50.0], [[fx, fx, fx], 80.0], [[w, w, w], 80.0], [[cm, cm, cm], 99.0]]:
		KnitCraft.force_roll = float(case[1])
		rolls.append(KnitCraft.roll_tier(m.knit_odds(case[0], false), "x"))
	KnitCraft.force_roll = 50.0
	m._check("knit menu: forced rolls land where the odds say (%s)" % str(rolls),
		rolls == ["common", "rare", "rare", "rare", "ultra_rare", "rare", "fabled"])
	var s224 := KnitCraft.stars_of([{"stars": 2}, {"stars": 2}, {"stars": 4}])
	m._check("knit menu: on autopilot 2★, 2★ and 4★ make exactly a %d★ knit (1,2,2 -> %d; 2,3 -> %d)" % [s224, KnitCraft.stars_of([{"stars": 1}, {"stars": 2}, {"stars": 2}]), KnitCraft.stars_of([{"stars": 2}, {"stars": 3}])],
		s224 == 3 and KnitCraft.final_stars([{"stars": 2}, {"stars": 2}, {"stars": 4}]) == 3 and KnitCraft.stars_of([{"stars": 1}, {"stars": 2}, {"stars": 2}]) == 2 and KnitCraft.stars_of([{"stars": 2}, {"stars": 3}]) == 3)
	var u4 := [{"stars": 4}, {"stars": 4}, {"stars": 4}]
	var played := [KnitCraft.final_stars(u4, 1), KnitCraft.final_stars(u4, 2), KnitCraft.final_stars(u4, 5), KnitCraft.final_stars([w, w, w], 1)]
	m._check("knit menu: played, the game sets the stars but never under the average less one (4★ yarn: a failed game %d, a poor one %d, a perfect one %d; plain wool failed %d)" % played, played == [3, 3, 5, 1])
	var lv := []
	for unit in [w, fx, {"id": "beaver_fibre", "stars": 1}, {"id": "lynx_fibre", "stars": 1}, {"id": "chinchilla_fibre", "stars": 1}, cm]:
		lv.append(KnitCraft.level([unit], 1))
	var eased := [KnitCraft.level([cm], 2), KnitCraft.level([cm], 3), KnitCraft.level([w], 5)]
	var o1: Dictionary = KnitCraft.level_opts(1)
	var o6: Dictionary = KnitCraft.level_opts(6)
	m._check("knit menu: the game is harder the rarer the yarn (levels %s; windows %.2f -> %.2f, notes %.2f -> %.2f) and better needles ease it (cashmere with steel %d, silver %d; wool never under 1: %d)" % [str(lv), float(o1["window_scale"]), float(o6["window_scale"]), float(o1["approach_scale"]), float(o6["approach_scale"]), eased[0], eased[1], eased[2]],
		lv == [1, 2, 3, 4, 5, 6] and float(o6["window_scale"]) < float(o1["window_scale"]) and float(o6["approach_scale"]) < float(o1["approach_scale"]) and eased == [5, 4, 1])
	# --- price: the tier's value times the stars' price
	var act0 := Game.act
	var fon := SweaterSale.fibre_on
	Game.act = 4
	SweaterSale.fibre_on = true
	var vals: Dictionary = (Data.load_json("economy").get("wants", {}) as Dictionary).get("value", {})
	var prices := []
	var want_p := []
	for pair in [[1, "common"], [3, "common"], [5, "common"], [1, "rare"], [3, "legendary"], [5, "rare"]]:
		prices.append(m.sale.fair(int(pair[0]), str(pair[1])))
		want_p.append(int(round(float(m._wear_price(int(pair[0]))) * (float(vals.get(str(pair[1]), 1.0)) if str(pair[1]) != "common" else 1.0))))
	Game.act = act0
	SweaterSale.fibre_on = fon
	m._check("knit menu: a sweater's price is its tier's value times its stars' price (1/3/5★ Common, 1★ Rare, 3★ Legendary, 5★ Rare: %s, by the data %s)" % [str(prices), str(want_p)],
		prices == want_p and prices[0] < prices[1] and prices[1] < prices[2] and prices[3] > prices[0])
	# --- an old save's sweater and scarf (v9: one grade for both)
	var old := {"version": 9, "sweaters": [3, 5], "sweater_designs": ["", ""], "sweater_fibres": ["", "fox_fibre"],
		"flags": {"dog_scarves": [{"q": 4, "fibre": "lynx_fibre", "n": 1}], "dog_scarf": {"q": 2, "fibre": ""}, "request": {"who": "wren", "rarity": 3}}}
	var mig: Dictionary = Game.migrate(old)
	var sc: Dictionary = (mig["flags"]["dog_scarves"] as Array)[0]
	m._check("knit menu: an old save splits each grade: sweaters %s with tiers %s, a lynx scarf %s, the plain scarf %s, a request %s (version %d)" % [str(mig["sweaters"]), str(mig.get("sweater_tiers", [])), str(sc), str(mig["flags"]["dog_scarf"]), str(mig["flags"]["request"]), int(mig["version"])],
		mig["sweaters"] == [3, 5] and mig.get("sweater_tiers", []) == ["common", "rare"] and int(sc["stars"]) == 4 and str(sc["tier"]) == "legendary" and int(sc["q"]) == 4
		and int(mig["flags"]["dog_scarf"]["stars"]) == 2 and int(mig["flags"]["dog_scarf"]["q"]) == 1 and int(mig["flags"]["request"].get("stars", 0)) == 3 and not mig["flags"]["request"].has("rarity") and int(mig["version"]) >= 10)
	# --- the page, with stars on
	Stars.on = true
	Game.inv.erase("wool")
	Game.inv.erase("fox_fibre")
	Game.flags.erase("yarn_stars")
	Game.add_item("wool", 3)
	m.knit_menu_in_tests = true
	m._perform(chair, "knit")
	await m._wait(0.3)
	var menu: KnitCraft = m.knit_menu
	var prefill: int = menu.units().size()
	m._check("knit menu: \"Knit…\" opens the menu, and with plain wool alone the three slots are filled for her (%d) and Knit is one button away (%s)" % [prefill, not menu._auto_btn.disabled],
		menu.visible and prefill == 3 and not menu._auto_btn.disabled)
	menu.close_menu()
	# a mixed bag: plain wool, starred wool, fox fluff
	Game.inv.erase("wool")
	Game.flags.erase("yarn_stars")
	Game.add_item("wool", 3)
	Game.add_starred("wool", 2, 4)
	Game.add_starred("wool", 1, 2)
	Game.add_starred("fox_fibre", 2, 3)
	m._perform(chair, "knit")
	await m._wait(0.2)
	var empty_at_first: bool = menu.units().is_empty()
	menu.add_unit("wool", 2)
	menu.add_unit("wool", 4)
	menu.add_unit("fox_fibre", 3)
	await m._wait(0.3)
	await m._shot("97_knit_menu.png")
	var live: Array = menu._meter.get_meta("cum", [])
	var want: Array = m.knit_odds(menu.units(), false)
	menu.clear_slot(2)
	var two_ok: bool = menu.units().size() == 2 and not menu._auto_btn.disabled and not menu._play_btn.disabled \
		and (menu._meter.get_meta("cum", []) as Array) == m.knit_odds(menu.units(), false) and bool(menu._meter.get_meta("full", false))
	menu.clear_slot(1)
	var cleared: bool = two_ok and menu.units().size() == 1 and menu._auto_btn.disabled
	menu.add_unit("wool", 4)
	menu.add_unit("wool", 1)
	var cards: int = menu.card_btns.size()
	m._check("knit menu: with fibre in the bag the slots start empty (%s); %d cards by kind and star; the meter shows the odds live (%s, as knit_odds %s); a click on a slot empties it; two units are enough to knit with the odds shown, one is not (%s)" % [empty_at_first, cards, str(live), str(want), cleared],
		empty_at_first and cards == 4 and live == want and cleared)
	# --- autopilot: exactly the chosen units, the same roll for the same save
	var units: Array = menu.units() # wool ★2, ★4, ★1
	var flags0: Dictionary = Game.flags.duplicate(true)
	var inv0: Dictionary = Game.inv.duplicate(true)
	var sw0 := Game.sweaters.size()
	KnitCraft.force_roll = -1.0 # a real roll from here to the same-save check
	var expect: String = m.knit_roll(m.knit_odds(units, false))
	Game.energy = 80.0
	menu.confirm(false)
	var t := 0.0
	await m._wait(0.3)
	var on_bar: bool = m.knit.active and m.knit.state == KnitGame.State.SKIP
	while m.knit.active and t < 15.0:
		await m._wait(0.1)
		t += 0.1
	await m._wait(0.3)
	var made := Game.sweaters.size() == sw0 + 1
	var got1: String = str(Game.sweater_tiers[-1]) if made else ""
	var st1: int = int(Game.sweaters[-1]) if made else 0
	var left: Array = Game.star_counts("wool")
	m._check("knit menu: autopilot goes straight to the bar (%s) and spends exactly the chosen wool ★2, ★4, ★1 (left %s, of [3,1,0,2,0]), fox untouched (%d): a %s sweater of %d★ (the average), the roll's %s" % [on_bar, str(left), Game.count("fox_fibre"), got1, st1, expect],
		on_bar and left == [2, 0, 0, 1, 0] and Game.count("fox_fibre") == 2 and got1 == expect and st1 == 2 and int(Game.flags.get("knit_rolls", 0)) == int(flags0.get("knit_rolls", 0)) + 1)
	# the same save again: the same sweater
	Game.flags = flags0.duplicate(true)
	Game.inv = inv0.duplicate(true)
	m._knit_units = units.duplicate(true)
	m._knit_scarf = false
	m._knit_fibre = ""
	var again: String = m.knit_roll(m.knit_odds(units, false))
	KnitCraft.force_roll = 50.0
	m._knit_units = []
	m._check("knit menu: the same save rolls the same (%s and %s), the next knit rolls afresh (counter %d)" % [again, got1, int(Game.flags.get("knit_rolls", 0))], again == got1)
	# --- playing the game: a fox sweater tagged with its fibre
	m._perform(chair, "knit")
	await m._wait(0.2)
	menu.add_unit("wool", 1)
	menu.add_unit("fox_fibre", 3)
	menu.add_unit("fox_fibre", 3)
	sw0 = Game.sweaters.size()
	Game.energy = 80.0
	menu.confirm(true)
	t = 0.0
	while m.knit.active and t < 60.0:
		await m._wait(0.2)
		t += 0.2
	await m._wait(0.3)
	var made2 := Game.sweaters.size() == sw0 + 1
	var got2: int = int(Game.sweaters[-1]) if made2 else 0
	var tier2: String = str(Game.sweater_tiers[-1]) if made2 else ""
	m._check("knit menu: playing the game (auto, perfectly) knits from the chosen yarn: a %s sweater of %d★ (the game's, over the yarn's 2★) tagged %s, fox spent (%d left)" % [tier2, got2, str(Game.sweater_fibres[-1]) if not Game.sweater_fibres.is_empty() else "", Game.count("fox_fibre")],
		got2 == 5 and tier2 == "rare" and str(Game.sweater_fibres[-1]) == "fox_fibre" and Game.count("fox_fibre") == 0)
	# --- two units are enough (Alex, 2026-12-03: a knit needs 2 yarn, the third slot is optional)
	Game.inv.erase("wool")
	Game.inv.erase("fox_fibre")
	Game.flags.erase("yarn_stars")
	Game.add_item("wool", 2)
	m._perform(chair, "knit")
	await m._wait(0.2)
	var two_units: int = menu.units().size()
	var two_odds: Array = menu._meter.get_meta("cum", [])
	await m._shot("97_knit_menu_two.png")
	var view := Rect2(Vector2.ZERO, m.get_viewport().get_visible_rect().size)
	var pr: Rect2 = menu._panel.get_global_rect()
	m._check("knit menu: opened on lamb wool alone, the panel fits the screen (%s in %s) with one slot button a slot (%d for %d)" % [str(pr), str(view.size), menu._slot_box.get_child_count(), menu.slots.size()],
		view.encloses(pr.grow(-1.0)) and menu._slot_box.get_child_count() == menu.slots.size())
	m._check("knit menu: with only 2 lamb wool the 3-slot menu has 2 filled and a free third (%d of %d), the odds are shown (%s: Common %s%%), both buttons are live, and the ring's Knit row is on with 2 yarn (%s)" % [two_units, menu.slots.size(), str(two_odds), str(two_odds[0] if not two_odds.is_empty() else "-"), str(m._actions_for(chair)[0].get("enabled", true))],
		two_units == 2 and menu.slots.size() == 3 and not two_odds.is_empty() and is_equal_approx(float(two_odds[0]), 100.0) and not menu._auto_btn.disabled and not menu._play_btn.disabled and bool(menu._meter.get_meta("full", false)) and bool(m._actions_for(chair)[0].get("enabled", true)))
	var sw2 := Game.sweaters.size()
	Game.energy = 80.0
	menu.confirm(false)
	t = 0.0
	await m._wait(0.3)
	while m.knit.active and t < 15.0:
		await m._wait(0.1)
		t += 0.1
	await m._wait(0.3)
	m._check("knit menu: autopilot on 2 units makes one sweater and spends exactly those 2 wool (sweaters %d -> %d, wool left %d)" % [sw2, Game.sweaters.size(), Game.count("wool")],
		Game.sweaters.size() == sw2 + 1 and Game.count("wool") == 0)
	# --- the wardrobes' cap: the chair's knit menu refuses with the reason, a sweater added elsewhere still goes in
	var cap_keep := [Game.sweaters.duplicate(), Game.sweater_designs.duplicate(), Game.sweater_fibres.duplicate(), Game.sweater_tiers.duplicate()]
	while m.workers.room() > 0:
		Game.add_sweater(1, "", "common")
	var over_ok: bool = m.workers.room() == 0
	Game.add_item("wool", 3)
	m._perform(chair, "knit")
	await m._wait(0.2)
	var why: String = menu.full_reason()
	var greyed: bool = menu._auto_btn.disabled and menu._play_btn.disabled
	await m._shot("97_knit_menu_full.png")
	var n_full := Game.sweaters.size()
	menu.confirm(false)
	var refused: bool = Game.sweaters.size() == n_full and not m.knit.active and menu.visible
	Game.add_sweater(1, "", "common") # buy-back, requests and checks add directly: not refused
	var direct_ok: bool = Game.sweaters.size() == n_full + 1
	menu.close_menu()
	m._check("knit menu: with every wardrobe full (%d of %d) the Knit buttons are greyed (%s), the menu says why ('%s'), confirming knits nothing (%s), and Game.add_sweater still works (%s)" % [n_full, m.workers.capacity(), greyed, why, refused, direct_ok],
		over_ok and greyed and why != "" and refused and direct_ok)
	Game.sweaters = cap_keep[0]
	Game.sweater_designs = cap_keep[1]
	Game.sweater_fibres = cap_keep[2]
	Game.sweater_tiers = cap_keep[3]
	Game.inv.erase("wool")
	Game.flags.erase("yarn_stars")
	# --- a scarf from the menu
	Game.flags.erase("dog_scarves")
	Game.inv.erase("wool")
	Game.flags.erase("yarn_stars")
	Game.add_item("wool", 2)
	m._perform(chair, "knit")
	await m._wait(0.2)
	menu.set_kind(true)
	var scarf_slots: int = menu.slots.size()
	await m._shot("97_knit_menu_scarf.png")
	menu.confirm(false)
	t = 0.0
	await m._wait(0.2)
	while m.knit.active and t < 15.0:
		await m._wait(0.1)
		t += 0.1
	await m._wait(0.3)
	m._check("knit menu: \"Scarf for the dog\" takes %d slots and knits a scarf (%d scarves, wool %d)" % [scarf_slots, m.scarves.owned().size(), Game.count("wool")],
		scarf_slots == m.scarves.wool() and m.scarves.owned().size() == 1 and Game.count("wool") == 0)
	# --- Act 1's first knit: Gran's three wool, before act1_done, through the menu
	Game.flags.erase("act1_done")
	Game.inv.erase("wool")
	Game.inv.erase("fox_fibre")
	Game.flags.erase("yarn_stars")
	Game.add_item("wool", 3)
	m._perform(chair, "knit")
	await m._wait(0.2)
	var pre: int = menu.units().size()
	var no_switch: bool = not menu.kind_listed("scarf") and not menu._kind_pick.visible # the drop-down lists only a sweater in Act 1
	await m._wait(0.3)
	await m._shot("97_knit_menu_act1.png")
	sw0 = Game.sweaters.size()
	Game.energy = 80.0
	menu.confirm(false)
	t = 0.0
	await m._wait(0.2)
	while m.knit.active and t < 15.0:
		await m._wait(0.1)
		t += 0.1
	await m._wait(1.2)
	m._check("knit menu: Act 1's first knit through the menu: Gran's 3 wool already in the slots (%d), no scarf switch (%s), one press knits a sweater (%d -> %d, wool %d)" % [pre, no_switch, sw0, Game.sweaters.size(), Game.count("wool")],
		pre == 3 and no_switch and Game.sweaters.size() == sw0 + 1 and Game.count("wool") == 0)
	# --- from her eyes (Alex, 2026-12-03: "cursor wasn't showing up at the knit screen"): the knit menu
	# opened in first person frees the pointer, clicks past it don't look round or use, and closing it
	# gives the mouse back to looking round. The real pointer is set for these few frames only.
	Game.add_item("wool", 3)
	m.player.position = chair.global_position + chair.front() * 1.2
	var fps_on := false
	if m.fps.can_enter():
		m.fps.enter()
		fps_on = m.fps.active
	m.fps.mouse_in_tests = true
	m.fps._mouse(Input.MOUSE_MODE_CAPTURED)
	await m._wait(0.2)
	m._perform(chair, "knit")
	await m._wait(0.3)
	var open_mode: int = Input.mouse_mode
	var open_want: int = m.fps.mouse_wanted
	var listed: bool = m.panel_open()
	var yaw0: float = m.fps.yaw
	var mv := InputEventMouseMotion.new()
	mv.relative = Vector2(200, 0)
	m.fps.handle_mouse(mv)
	var still: bool = is_equal_approx(m.fps.yaw, yaw0)
	await m._shot("97_knit_menu_fps.png")
	m.fps.mouse_in_tests = false # closing wants it captured again: recorded, the real pointer left alone
	menu.close_menu()
	await m._wait(0.3)
	var back_want: int = m.fps.mouse_wanted
	m._check("knit menu from first person: the pointer shows while it's open (Input %d, wanted %d, visible %d; listed in panel_open %s), the mouse doesn't turn her view past it (%s), and closing it wants the mouse captured again for looking round (%d, captured %d; first person %s -> %s)" % [open_mode, open_want, Input.MOUSE_MODE_VISIBLE, listed, still, back_want, Input.MOUSE_MODE_CAPTURED, fps_on, m.fps.active],
		fps_on and open_mode == Input.MOUSE_MODE_VISIBLE and open_want == Input.MOUSE_MODE_VISIBLE and listed and still and back_want == Input.MOUSE_MODE_CAPTURED and m.fps.active)
	# every other panel that can open from her eyes is listed too: the reveal, the world map, the objectives
	var others := {}
	if not Game.sweaters.is_empty():
		m.reveal.show_sweater(Game.sweaters.size() - 1, "")
		await m._wait(0.2)
		others["reveal"] = m.reveal.visible and m.panel_open()
		m.reveal._close(false)
	if m.objectives.panel != null: # Objectives.on is off in the autotest: its panel shown by hand
		m.objectives.panel.visible = true
		others["objectives"] = m.objectives.is_open() and m.panel_open()
		m.objectives.panel.visible = false
	await m._wait(0.2)
	m._check("knit menu from first person: the knit reveal and the objectives panel also count as panels that want the pointer (%s), and with them shut nothing does (%s)" % [str(others), not m.panel_open()],
		not others.values().has(false) and not m.panel_open())
	m.fps.leave()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	m.knit_menu_in_tests = false
	Stars.on = bool(keep["stars"])
	Game.flags = keep["flags"]
	Game.inv = keep["inv"]
	Game.sweaters = keep["s"]
	Game.sweater_designs = keep["d"]
	Game.sweater_fibres = keep["f"]
	Game.sweater_tiers = keep["t"]
	Game.wardrobe = keep["w"]
	Game.worn_design = keep["wd"]
	Game.worn_quality = keep["wq"]
	Game.knit_xp = keep["xp"]
	Game.energy = keep["energy"]
	Game.time_running = keep["clock"]
	m.scarves.update()
