extends RefCounted
## --only=knit (after knit_flow_check.gd): the knit menu (Alex, 2026-12-02; knit_craft.gd). The
## rocking chair's four rows; Alex's three example mixes giving his numbers exactly; 2★, 2★, 4★
## making a 3★ knit; the menu's cards, slots and live meter (97_knit_menu.png); plain wool alone
## filling the slots by itself; the chosen units spent and no others; the autopilot's roll the same
## for the same save; playing the game for better odds. Leaves the game as it found it.

const KnitCraft = preload("res://scripts/knit_craft.gd")
const Stars = preload("res://scripts/stars.gd")
const KnitGame = preload("res://scripts/knit_game.gd")


func run(m: Node) -> void:
	var keep := {"flags": Game.flags.duplicate(true), "inv": Game.inv.duplicate(true), "s": Game.sweaters.duplicate(), "d": Game.sweater_designs.duplicate(),
		"f": Game.sweater_fibres.duplicate(), "w": Game.wardrobe.duplicate(), "wd": Game.worn_design, "wq": Game.worn_quality, "xp": Game.knit_xp,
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
	# --- four rows
	var ids: Array = m._actions_for(chair).map(func(a): return str(a["id"]))
	m._check("knit menu: the rocking chair has four rows, Rest, Knit, Read, Design (%s)" % str(ids), ids == ["rest", "knit", "read_book", "design_pattern"])
	# --- Alex's numbers
	var w := {"id": "wool", "stars": 1}
	var fx := {"id": "fox_fibre", "stars": 1}
	var a: Array = m.knit_odds([w, w, w], false)
	var b: Array = m.knit_odds([w, w, fx], false)
	var c: Array = m.knit_odds([w, fx, fx], false)
	m._check("knit menu: Alex's mixes (chance of at least Common / Rare / Ultra rare): 3 wool %s, 2 wool + 1 fox %s, 1 wool + 2 fox %s" % [[a[0], a[2], a[3]], [b[0], b[2], b[3]], [c[0], c[2], c[3]]],
		[a[0], a[2], a[3]] == [100.0, 40.0, 10.0] and [b[0], b[2], b[3]] == [100.0, 80.0, 70.0] and [c[0], c[2], c[3]] == [100.0, 90.0, 85.0])
	var mono := true
	for o in [a, b, c]:
		for g in range(1, 5):
			mono = mono and float(o[g]) <= float(o[g - 1])
	m._check("knit menu: the chances never rise with the grade (%s)" % str([a, b, c]), mono)
	var s224 := KnitCraft.stars_of([{"stars": 2}, {"stars": 2}, {"stars": 4}])
	m._check("knit menu: 2★, 2★ and 4★ make a %d★ knit (1,2,2 -> %d; 2,3 -> %d)" % [s224, KnitCraft.stars_of([{"stars": 1}, {"stars": 2}, {"stars": 2}]), KnitCraft.stars_of([{"stars": 2}, {"stars": 3}])],
		s224 == 3 and KnitCraft.stars_of([{"stars": 1}, {"stars": 2}, {"stars": 2}]) == 2 and KnitCraft.stars_of([{"stars": 2}, {"stars": 3}]) == 3)
	var bonus: Array = m.knit_odds([w, w, fx], false, 5)
	var poor: Array = m.knit_odds([w, w, fx], false, 1)
	m._check("knit menu: a Legendary game raises the odds (Rare %d -> %d) and a Common one lowers them a little (%d)" % [b[2], bonus[2], poor[2]], bonus[2] > b[2] and poor[2] < b[2] and bonus[0] == 100.0)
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
	var cleared: bool = menu.units().size() == 2 and menu._auto_btn.disabled
	menu.add_unit("wool", 1)
	var cards: int = menu.card_btns.size()
	m._check("knit menu: with fibre in the bag the slots start empty (%s); %d cards by kind and star; the meter shows the odds live (%s, as knit_odds %s); a click on a slot empties it and Knit waits for it (%s)" % [empty_at_first, cards, str(live), str(want), cleared],
		empty_at_first and cards == 4 and live == want and cleared)
	# --- autopilot: exactly the chosen units, the same roll for the same save
	var units: Array = menu.units() # wool ★2, ★4, ★1
	var flags0: Dictionary = Game.flags.duplicate(true)
	var inv0: Dictionary = Game.inv.duplicate(true)
	var sw0 := Game.sweaters.size()
	var expect: int = m.knit_roll(m.knit_odds(units, false))
	Game.energy = 80.0
	menu.confirm(false)
	var t := 0.0
	await m._wait(0.3)
	var on_bar: bool = m.knit.active and m.knit.state == KnitGame.State.SKIP
	while m.knit.active and t < 15.0:
		await m._wait(0.1)
		t += 0.1
	await m._wait(0.3)
	var got1: int = int(Game.sweaters[-1]) if Game.sweaters.size() == sw0 + 1 else 0
	var left: Array = Game.star_counts("wool")
	m._check("knit menu: autopilot goes straight to the bar (%s) and spends exactly the chosen wool ★2, ★4, ★1 (left %s, of [3,1,0,2,0]), fox untouched (%d): a %s sweater, the roll's %s" % [on_bar, str(left), Game.count("fox_fibre"), KnitGame.rarity_name(got1), KnitGame.rarity_name(expect)],
		on_bar and left == [2, 0, 0, 1, 0] and Game.count("fox_fibre") == 2 and got1 == expect and got1 >= 2 and int(Game.flags.get("knit_rolls", 0)) == int(flags0.get("knit_rolls", 0)) + 1)
	# the same save again: the same sweater
	Game.flags = flags0.duplicate(true)
	Game.inv = inv0.duplicate(true)
	m._knit_units = units.duplicate(true)
	m._knit_scarf = false
	m._knit_fibre = ""
	var again: int = m.knit_roll(m.knit_odds(units, false))
	m._knit_units = []
	m._check("knit menu: the same save rolls the same (%s and %s), the next knit rolls afresh (counter %d)" % [KnitGame.rarity_name(again), KnitGame.rarity_name(got1), int(Game.flags.get("knit_rolls", 0))], again == got1)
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
	var got2: int = int(Game.sweaters[-1]) if Game.sweaters.size() == sw0 + 1 else 0
	m._check("knit menu: playing the game (auto) knits from the chosen yarn: a %s sweater tagged %s, fox spent (%d left)" % [KnitGame.rarity_name(got2), str(Game.sweater_fibres[-1]) if not Game.sweater_fibres.is_empty() else "", Game.count("fox_fibre")],
		got2 >= 3 and str(Game.sweater_fibres[-1]) == "fox_fibre" and Game.count("fox_fibre") == 0)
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
	var no_switch: bool = not menu._kind_btns["scarf"].visible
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
	m.knit_menu_in_tests = false
	Stars.on = bool(keep["stars"])
	Game.flags = keep["flags"]
	Game.inv = keep["inv"]
	Game.sweaters = keep["s"]
	Game.sweater_designs = keep["d"]
	Game.sweater_fibres = keep["f"]
	Game.wardrobe = keep["w"]
	Game.worn_design = keep["wd"]
	Game.worn_quality = keep["wq"]
	Game.knit_xp = keep["xp"]
	Game.energy = keep["energy"]
	Game.time_running = keep["clock"]
	m.scarves.update()
