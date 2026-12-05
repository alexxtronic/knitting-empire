extends RefCounted
## --only=food: what she grows, eats, stores and sells (scripts/food.gd, data/crops.json, 2026-12-01).
## Ten crops, each with a sell price, what it gives back and a seed packet at Steve's; the dearer
## the crop the rarer its seeds and the more it gives; eating one from the bag, by its hotbar
## number and by a right-click; not eating when she's full; an ember pepper keeping her warm and a
## honey melon keeping her happy for days; a bed offering every crop she has seeds for, planting
## one of the new crops and its yield; the storage crate by her door, food put in and taken out,
## its limit of 100; a townsperson told to come for some, the food promised, collected after the
## data's hours and paid for, once a day each; the same over a night's sleep.
## Saves 92_food_crate.png and 92_food_menu.png. Leaves her things, coins, flags and needs as it found them.

const Food = preload("res://scripts/food.gd")
const Plot = preload("res://scripts/plot.gd")
const Hud = preload("res://scripts/hud.gd")

var m: Node


func run(main: Node) -> void:
	m = main
	var food = m.food
	var keep := {"flags": Game.flags.duplicate(true), "inv": Game.inv.duplicate(true), "slots": Game.slots.duplicate(), "coins": Game.coins,
		"day": Game.day, "hour": Game.hour, "clock": Game.time_running, "energy": Game.energy, "fullness": Game.fullness,
		"happiness": Game.happiness, "warmth": Game.warmth, "pos": m.player.position}
	Game.time_running = false
	Game.hour = 10.0
	m.hud.hide_dialogue()

	# --- the data
	var crops: Dictionary = Food.CROPS
	var seeds: Dictionary = m._store().get("seeds", {})
	var whole := crops.keys().all(func(id): return Food.is_food(id) and Food.price(id) > 0 and seeds.has(id) and int(crops[id].get("yield", 0)) >= 1)
	m._check("food: ten crops, each one food with a price, a yield and a seed packet at Steve's (%d: %s)" % [crops.size(), ", ".join(crops.keys())], crops.size() >= 10 and whole)
	m._check("food: a turnip and a pumpkin sell for more than the old 5c and 15c now they take days to grow (%d, %d)" % [Food.price("turnip"), Food.price("pumpkin")], Food.price("turnip") > 5 and Food.price("pumpkin") > 15)
	var hrs: Array = crops.keys().map(func(id): return float(crops[id]["hours"]))
	m._check("food: growing times run from one day (24 h) to ten days (240 h): turnip %.0f h, honey melon %.0f h" % [float(crops["turnip"]["hours"]), float(crops["honey_melon"]["hours"])], is_equal_approx(hrs.min(), 24.0) and is_equal_approx(hrs.max(), 240.0))
	var by_price: Array = crops.keys()
	by_price.sort_custom(func(a, b): return Food.price(a) < Food.price(b))
	var rising := true
	for i in range(1, by_price.size()):
		var lo: Dictionary = crops[by_price[i - 1]]
		var hi: Dictionary = crops[by_price[i]]
		if float(hi["stock"]) > float(lo["stock"]) + 0.001 or float(hi["energy"]) < float(lo["energy"]) or float(hi["hours"]) < float(lo["hours"]):
			rising = false
	m._check("food: the dearer the crop, the rarer its seeds, the longer it grows and the more energy it gives (%s)" % " < ".join(by_price), rising)
	var days_in := 0
	for d in 200:
		if Food.in_stock("honey_melon", d):
			days_in += 1
	m._check("food: Steve always has turnip seeds, and honey melon seeds only some days (%d days of 200)" % days_in,
		Food.in_stock("turnip", 3) and days_in > 5 and days_in < 60)
	var lasting: Array = crops.keys().filter(func(id): return float(crops[id].get("warm_days", 0)) > 0.0 or float(crops[id].get("happy_days", 0)) > 0.0)
	m._check("food: the rare crops keep her warm or happy for days (%s)" % ", ".join(lasting), lasting.size() >= 2 and lasting.all(func(id): return str(crops[id]["rarity"]) == "rare"))
	m._check("food: every food and its seeds has a name in the bag (%s, %s)" % [Hud.Slot.item_name("ember_pepper"), Hud.Slot.item_name("carrot_seeds")],
		crops.keys().all(func(id): return Hud.Slot.item_name(id) != str(id).capitalize() or id in ["turnip", "pumpkin", "carrot", "potato", "cabbage", "tomato", "strawberry"]) and Hud.Slot.food.has("carrot"))

	# --- eating
	Game.flags.erase("food_buff")
	Game.inv["turnip"] = 3
	Game.inv["carrot"] = 2
	Game.sync_slots()
	Game.energy = 50.0
	Game.fullness = 40.0
	var ate: bool = m.eat_item("turnip")
	m._check("food: she eats a turnip from her bag (energy 50→%.0f, hunger 40→%.0f, %d left; '%s')" % [Game.energy, Game.fullness, Game.count("turnip"), m.hud.toast_label.text],
		ate and is_equal_approx(Game.energy, 54.0) and is_equal_approx(Game.fullness, 48.0) and Game.count("turnip") == 2)
	var slot := Game.slots.find("carrot")
	var was_sel: int = m.hud.hot_sel
	if slot >= 0 and slot < 9:
		m.hud.hotbar_key(slot + 1)
	m._check("food: the number of the square a carrot is in eats one, and her hand stays as it was (square %d; hunger %.0f, %d left)" % [slot + 1, Game.fullness, Game.count("carrot")],
		slot >= 0 and slot < 9 and Game.count("carrot") == 1 and is_equal_approx(Game.fullness, 58.0) and m.hud.hot_sel == was_sel)
	var btn: Hud.Slot = m.hud.slot_btns[slot] if slot >= 0 else null
	if btn != null:
		m.hud._update_slots()
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_RIGHT
		click.pressed = true
		btn._gui_input(click)
	m._check("food: a right-click on the carrot eats the other (%d left, hunger %.0f)" % [Game.count("carrot"), Game.fullness], Game.count("carrot") == 0 and is_equal_approx(Game.fullness, 68.0))
	Game.energy = 100.0
	Game.fullness = 100.0
	var full: bool = m.eat_item("turnip")
	m._check("food: full and rested, she doesn't eat another (%d turnips still; '%s')" % [Game.count("turnip"), m.hud.toast_label.text], not full and Game.count("turnip") == 2)
	Game.inv["ember_pepper"] = 1
	Game.inv["honey_melon"] = 1
	var cold: float = m.warmth_target()
	var floor_w := float(Food.cfg("warm_floor", 78))
	m.player.position = Vector3(14.0, 0, 9.0) # out in the yard
	var out_t: float = m.warmth_target()
	m.eat_item("ember_pepper")
	var warm_t: float = m.warmth_target()
	m._check("food: an ember pepper keeps her warm outdoors for two days (target %.0f→%.0f, %.0f hrs left)" % [out_t, warm_t, food.buff_left("warm")],
		warm_t >= minf(floor_w, 100.0) - 0.01 and warm_t >= out_t and absf(food.buff_left("warm") - 48.0) < 0.1 and cold >= 0.0)
	m.eat_item("honey_melon")
	Game.happiness = 20.0
	food._t = 2.0
	food._process(0.1)
	m._check("food: a honey melon keeps her happy for three days (happiness held at %.0f, %.0f hrs left)" % [Game.happiness, food.buff_left("happy")],
		Game.happiness >= float(Food.cfg("happy_floor", 80)) - 0.01 and absf(food.buff_left("happy") - 72.0) < 0.1)
	var day0 := Game.day
	Game.day += 4
	m._check("food: both have worn off four days on (%.0f, %.0f hrs left; target %.0f)" % [food.buff_left("warm"), food.buff_left("happy"), m.warmth_target()],
		food.buff_left("warm") == 0.0 and food.buff_left("happy") == 0.0 and is_equal_approx(m.warmth_target(), out_t))
	Game.day = day0
	Game.flags.erase("food_buff")

	# --- growing
	Game.inv["carrot_seeds"] = 2
	Game.inv["turnip_seeds"] = 0
	var bed = null
	for p in m.plots:
		if p.crop == "":
			bed = p
			break
	if bed == null:
		m._check("food: an empty bed to plant", false)
	else:
		var rows: Array = m._actions_for(bed)
		var ids: Array = rows.map(func(r): return r["id"])
		m._check("food: a bare bed offers carrots, and turnips and pumpkins with where to get seeds (%s)" % ", ".join(rows.map(func(r): return str(r["label"]))),
			ids.has("plant_carrot") and ids.has("plant_turnip") and ids.has("plant_pumpkin") and not ids.has("plant_tomato") and bool(rows[ids.find("plant_carrot")]["enabled"]) and not bool(rows[ids.find("plant_turnip")]["enabled"]))
		Game.energy = 80.0
		m.player.position = bed.position + Vector3(0, 0, 0.9)
		m._perform(bed, "plant_carrot")
		await m._tool_wait(func(): return bed.crop != "", 20.0)
		m._check("food: she plants carrots with one of her seeds (%s, %d seeds left)" % [bed.crop, Game.count("carrot_seeds")], bed.crop == "carrot" and Game.count("carrot_seeds") == 1)
		bed.growth = bed.hours_needed()
		bed.refresh()
		await m._wait(0.3)
		var c0 := Game.count("carrot")
		m._finish_harvest(bed)
		m._check("food: a ripe bed of carrots gives its yield (%d→%d; '%s')" % [c0, Game.count("carrot"), m.hud.toast_label.text], Game.count("carrot") - c0 == int(crops["carrot"]["yield"]) and bed.crop == "")

	# --- every crop has a model in the bed at every stage (Alex's Tripo plants, 2026-12-02)
	var bare: Array = []
	for id in crops:
		for st in 4:
			if Plot.crop_model_for(str(id), st).is_empty():
				bare.append("%s %d" % [str(id), st])
	m._check("food: every crop has a model in the bed at each of its four stages (%d crops; without: %s)" % [crops.size(), ", ".join(bare)], bare.is_empty())
	var new_ids: Array = crops.keys().filter(func(k): return not ["turnip", "pumpkin"].has(str(k)))
	var was: Array = m.plots.map(func(p): return [p.crop, p.growth])
	for part in [1.0, 0.7]:
		var mid := Vector3.ZERO
		var n := mini(m.plots.size(), new_ids.size())
		for i in n:
			var p = m.plots[i]
			p.crop = str(new_ids[i])
			p.growth = p.hours_needed() * part
			p.refresh()
			mid += p.position / float(n)
		await m._wait(0.4)
		if n > 0:
			await m._cast_frame(mid, 3.2, 7.0, m.CAM_PITCH_LOW)
			await m._shot("92_food_beds_ripe.png" if part == 1.0 else "92_food_beds_growing.png")
	for i in m.plots.size():
		m.plots[i].crop = str(was[i][0])
		m.plots[i].growth = float(was[i][1])
		m.plots[i].refresh()

	await _water_checks()

	# --- the crate
	Game.flags.erase("crate")
	Game.flags.erase("crate_orders")
	Game.flags.erase("crate_asked")
	var crate: Node3D = food.crate
	var mdl := crate.get_child(0) if crate != null and crate.get_child_count() > 0 else null
	var is_model: bool = mdl != null and str(mdl.scene_file_path).ends_with("storage_crate.glb")
	var house: Rect2 = m.house_rect()
	var at := Vector2(crate.position.x, crate.position.z)
	m._check("food: the storage crate stands outside her house by the door, on the walking grid's blockers (%s; its own model %s)" % [str(crate.position), str(is_model)],
		crate != null and not house.has_point(at) and house.grow(1.4).has_point(at) and not m._walkable(m._cell(crate.position)) and m._walkable(m._cell(crate.stand_point())))
	for id in Food.CROPS:
		Game.inv[id] = 0
	Game.inv["turnip"] = 14
	Game.inv["pumpkin"] = 3
	Game.inv["strawberry"] = 2
	var rows0: Array = m._actions_for(crate)
	m._check("food: a click on the crate offers to put her food in (%s)" % ", ".join(rows0.map(func(r): return str(r["label"]))),
		rows0.size() >= 2 and str(rows0[0]["id"]) == "crate_put" and bool(rows0[0]["enabled"]) and "19" in str(rows0[0]["label"]))
	var heap := crate.find_child("food", true, false) as Node3D
	food._show_food()
	var heap_empty: bool = heap != null and heap.visible
	var stored_before: int = food.stored_n()
	food.crate_action("crate_put")
	food._show_food()
	m._check("food: the crate's heap of vegetables shows only while it holds food (empty with %d inside: shown %s; with %d: shown %s)" % [stored_before, str(heap_empty), food.stored_n(), str(heap != null and heap.visible)],
		heap != null and stored_before == 0 and not heap_empty and heap.visible)
	await m._cast_frame(crate.global_position, 1.6, 5.0, m.CAM_PITCH_LOW)
	food.crate.find_child("food", true, false).visible = false
	await m._shot("92_food_crate_empty.png")
	food._show_food()
	m._check("food: her food goes in (%d inside, worth %dc; %d turnips left in the bag; '%s')" % [food.stored_n(), food.worth(), Game.count("turnip"), m.hud.toast_label.text],
		food.stored_n() == 19 and food.worth() == 14 * Food.price("turnip") + 3 * Food.price("pumpkin") + 2 * Food.price("strawberry") and Game.count("turnip") == 0 and Game.count("strawberry") == 0)
	Game.inv["turnip"] = 200
	food.crate_action("crate_put")
	m._check("food: the crate holds no more than %d (%d inside, %d turnips left in the bag)" % [food.cap(), food.stored_n(), Game.count("turnip")], food.stored_n() == food.cap() and food.cap() == 100 and Game.count("turnip") == 119)
	var full_rows: Array = m._actions_for(crate)
	var take_rows: Array = full_rows.filter(func(r): return str(r["id"]).begins_with("crate_take:"))
	m._check("food: full, it says so and has ONE 'Take out food…' row, not one a kind (%s)" % ", ".join(full_rows.map(func(r): return str(r["label"]))),
		not bool(full_rows[0]["enabled"]) and take_rows.is_empty() and full_rows.filter(func(r): return str(r["id"]) == "crate_menu").size() == 1)
	var pump0: int = Game.count("pumpkin")
	var sm = m.shop_menu
	m.player.position = crate.stand_point()
	m._perform(crate, "crate_menu") # the ring's click, once she's there
	await m._wait(0.4)
	var cards: Dictionary = sm.cards()
	var pumpkin_card = cards.get("crate_take:pumpkin")
	m._check("food: it opens a build-style panel with a card a kind, each with a picture and its count (%s; pumpkin: %s)" % [", ".join(cards.keys()), str(pumpkin_card.text).replace("\n", " / ") if pumpkin_card else "-"],
		sm.visible and sm.provider == food and cards.size() >= 2 and pumpkin_card != null and pumpkin_card.icon != null and str(pumpkin_card.text).contains("inside"))
	await m._shot("92_food_take_menu.png")
	sm.buy("crate_take:pumpkin")
	m._check("food: a click on a card takes out one piece (pumpkins %d -> %d, %d in the crate)" % [pump0, Game.count("pumpkin"), food.stored_n("pumpkin")], Game.count("pumpkin") == pump0 + 1)
	sm.buy("crate_take:pumpkin", 5)
	m._check("food: shift-click takes up to five, here the last two (pumpkins now %d, %d left in the crate)" % [Game.count("pumpkin"), food.stored_n("pumpkin")], Game.count("pumpkin") == pump0 + 3 and food.stored_n("pumpkin") == 0) # three were inside: one, then the other two
	sm.buy("crate_take:pumpkin", 50)
	sm.close()
	m._check("food: she takes the pumpkins back out (%d in the bag, %d in the crate)" % [Game.count("pumpkin"), food.stored_n("pumpkin")], Game.count("pumpkin") == 3 and food.stored_n("pumpkin") == 0)
	await m._cast_frame(crate.global_position, 1.6, 5.0, m.CAM_PITCH_LOW)
	await m._shot("92_food_crate.png")

	# --- selling from it
	var v = m._villager("rosa")
	var none_yet := Game.flags.duplicate(true)
	Game.flags.erase("crate")
	m._check("food: with an empty crate nobody is offered anything", food.rows_for(v).is_empty())
	Game.flags = none_yet
	var want: Dictionary = food.wants("rosa")
	var vrows: Array = m._villager_actions(v)
	var row: Dictionary = {}
	for r in vrows:
		if str(r["id"]) == "crate_offer":
			row = r
	m._check("food: Rosa's menu offers food from the crate, with what she'd take and pay (%s)" % str(row.get("label", "")),
		not row.is_empty() and int(want["n"]) >= 1 and int(want["n"]) <= int(Food.cfg("max_take", 3)) and int(want["pay"]) == int(want["n"]) * Food.price(str(want["item"])))
	var coins0 := Game.coins
	var in0: int = food.stored_n(str(want["item"]))
	m._villager_action(v, "crate_offer")
	await m._wait(0.3)
	await m._shot("92_food_menu.png")
	m._check("food: she tells Rosa to come for it: promised, not yet paid (%d promised)" % food.promised(str(want["item"])),
		food.orders().size() == 1 and food.promised(str(want["item"])) == int(want["n"]) and Game.coins == coins0 and food.asked_today("rosa"))
	m.hud.hide_dialogue()
	var again: Array = food.rows_for(v)
	m._check("food: once a day each (%s)" % str(again[0]["label"]), again.size() == 1 and not bool(again[0]["enabled"]))
	food.collect_due()
	m._check("food: nothing changes before she has come (%d orders, %dc)" % [food.orders().size(), Game.coins], food.orders().size() == 1 and Game.coins == coins0)
	Game.hour += float(Food.cfg("pickup_hours", 2.0)) + 0.1
	var pops: int = m.hud.coin_pops
	food.collect_due()
	m._check("food: %s hours on she has collected it and left the coins (%d→%d in the crate, %d→%dc; '%s')" % [str(Food.cfg("pickup_hours", 2.0)), in0, food.stored_n(str(want["item"])), coins0, Game.coins, m.hud.toast_label.text],
		food.orders().is_empty() and food.stored_n(str(want["item"])) == in0 - int(want["n"]) and Game.coins == coins0 + int(want["pay"]) and m.hud.coin_pops == pops + 1)
	var v2 = m._villager("steve")
	var c1 := Game.coins
	var w2: Dictionary = food.wants("steve")
	m._villager_action(v2, "crate_offer")
	m.hud.hide_dialogue()
	food.collect_due(true)
	m._check("food: an order still waiting at bedtime is settled by the morning (%d→%dc)" % [c1, Game.coins], food.orders().is_empty() and Game.coins == c1 + int(w2["pay"]))

	# --- coffee goes in the bag, and eating or drinking has a hand to the mouth and the munch
	await _coffee_checks(keep)

	Game.flags = keep["flags"]
	Game.inv = keep["inv"]
	Game.slots = keep["slots"]
	Game.coins = keep["coins"]
	Game.day = keep["day"]
	Game.hour = keep["hour"]
	Game.time_running = keep["clock"]
	Game.energy = keep["energy"]
	Game.fullness = keep["fullness"]
	Game.happiness = keep["happiness"]
	Game.warmth = keep["warmth"]
	m.player.position = keep["pos"]
	Game.sync_slots()


func _coffee_checks(keep: Dictionary) -> void:
	var sab = m._villager("sabrina")
	Game.inv.erase("coffee")
	Game.sync_slots()
	Game.coins = maxi(Game.coins, 100)
	Game.energy = 30.0
	Game.fullness = 30.0
	Game.warmth = 50.0
	var c0 := Game.coins
	m._villager_action(sab, "buy_coffee")
	m.hud.hide_dialogue()
	m._check("food: a coffee from Sabrina goes in her bag and leaves her needs alone (%d coffee, %dc spent, energy %.0f, hunger %.0f, warmth %.0f)" % [Game.count("coffee"), c0 - Game.coins, Game.energy, Game.fullness, Game.warmth],
		Game.count("coffee") == 1 and Game.coins < c0 and is_equal_approx(Game.energy, 30.0) and is_equal_approx(Game.fullness, 30.0) and is_equal_approx(Game.warmth, 50.0))
	m._check("food: the coffee has a name, a picture and its number drinks it (%s, icon %s)" % [Hud.Slot.item_name("coffee"), str(ResourceLoader.exists("res://assets/icons/coffee.png"))],
		Hud.Slot.item_name("coffee") == "Coffee" and Hud.Slot.food.has("coffee") and ResourceLoader.exists("res://assets/icons/coffee.png"))
	var keep_cam := [m.cam_dist, m.cam_yaw]
	m.player.position = keep["pos"] # out on open ground, away from the crate and the house wall
	m.player.rotation.y = 0.0
	await m._wait(0.3)
	await m._cast_frame(m.player.global_position, m.player.rotation.y, 2.8, m.CAM_PITCH_LOW)
	var munch0 := int(m.audio.played.get("munch", 0)) if m.audio else 0
	var muted_ok: bool = m.audio != null and m.audio._sfx.has("munch")
	m.eat_item("coffee")
	m._check("food: drinking it gives the lift (energy %.0f, hunger %.0f, warmth %.0f, %d left)" % [Game.energy, Game.fullness, Game.warmth, Game.count("coffee")],
		Game.count("coffee") == 0 and is_equal_approx(Game.energy, 30.0 + m.COFFEE_LIFT) and is_equal_approx(Game.fullness, 30.0 + m.COFFEE_LIFT) and Game.warmth > 50.0)
	m._check("food: the munch plays as she drinks (%d plays, loaded %s)" % [int(m.audio.played.get("munch", 0)) - munch0, str(muted_ok)], muted_ok and int(m.audio.played.get("munch", 0)) == munch0 + 1)
	# the game's own camera, brought in close on her front, while her hand is up
	var t := 0.0
	while t < 0.55:
		await m.get_tree().process_frame
		t += m.get_process_delta_time()
	await m._shot("97_drink_coffee.png")
	m._check("food: her right hand comes up to her mouth with the cup (rose %.2f m, gap %.2f m, cup shown %s)" % [m.eat_anim.peak_move, m.eat_anim._ik.hand_gap if m.eat_anim._ik else -1.0, str(is_instance_valid(m.eat_anim._prop))],
		m.eat_anim.peak_move > 0.25 and is_instance_valid(m.eat_anim._prop))
	t = 0.0
	while m.eat_anim.active() and t < 4.0:
		await m.get_tree().process_frame
		t += m.get_process_delta_time()
	m.cam_dist = keep_cam[0]
	m.cam_yaw = keep_cam[1]
	m._check("food: and goes back down, the cup gone (%.1f s)" % t, not m.eat_anim.active() and not is_instance_valid(m.eat_anim._prop))
	Game.inv["turnip"] = 1
	Game.energy = 50.0
	Game.inv["shears"] = 1
	Game.sync_slots()
	m.hud.hot_sel = maxi(0, Game.slots.find("shears"))
	await m.get_tree().process_frame
	m.eat_item("turnip")
	await m.get_tree().process_frame
	await m.get_tree().process_frame
	m._check("food: a tool in her hand is put away while she eats (shown %s)" % str(m._tool_hand != null and m._tool_hand.visible), m._tool_hand == null or not m._tool_hand.visible)
	m._check("food: eating from her bag plays it too (%d munches)" % (int(m.audio.played.get("munch", 0)) - munch0), int(m.audio.played.get("munch", 0)) == munch0 + 2 and m.eat_anim.active())
	m.eat_anim.stop()


## Watering (Alex, 2026-12-05): one watering is 24 game hours of growth, a dry bed doesn't grow, rain
## waters, a small drop floats over a dry planted bed. Plot._process is driven by hand, an hour at a time.
func _water_checks() -> void:
	var wb = m.plots[0]
	var keep: Array = [wb.crop, wb.growth, wb.water_left]
	wb.crop = "carrot"
	wb.growth = 0.0
	wb.water_left = 0.0
	wb.refresh()
	var hour_s: float = Game.hour_seconds()
	var was_running: bool = Game.time_running
	Game.time_running = true
	wb._process(hour_s)
	var dry_growth: float = wb.growth
	var drop_dry: bool = wb._drop != null and wb._drop.visible and wb.needs_water()
	wb.water()
	for i in 5:
		wb._process(hour_s)
	var after5: float = wb.growth
	var left5: float = wb.water_left
	for i in 30:
		wb._process(hour_s)
	var after30: float = wb.growth
	var dry_again: bool = not wb.watered and wb.needs_water()
	Game.time_running = was_running
	m._check("water: a dry bed doesn't grow (%.1f h) and a drop floats over it (%s)" % [dry_growth, drop_dry], dry_growth == 0.0 and drop_dry)
	m._check("water: a watered bed grows an hour per game hour and the water runs down (%.1f h grown, %.1f h of water left)" % [after5, left5], is_equal_approx(after5, 5.0) and is_equal_approx(left5, 19.0))
	m._check("water: one watering lasts 24 game hours, then it stops growing and is dry again (grown %.1f)" % after30, is_equal_approx(after30, Plot.WATER_HOURS) and dry_again)
	m.rain_on_beds()
	m._check("water: rain waters a dry planted bed (%.0f h of water)" % wb.water_left, wb.watered and is_equal_approx(wb.water_left, Plot.WATER_HOURS))
	var d: Dictionary = wb.to_dict()
	var held: float = wb.water_left
	wb.water_left = 0.0
	wb.from_dict(d)
	m._check("water: the water left is kept by a save (%.1f of %.1f)" % [wb.water_left, held], is_equal_approx(wb.water_left, held))
	# a picture: four dry growing beds, each with its drop
	var was: Array = []
	var mid := Vector3.ZERO
	var n := mini(4, m.plots.size())
	for i in n:
		var p = m.plots[i]
		was.append([p.crop, p.growth, p.water_left])
		p.crop = ["carrot", "tomato", "corn", "turnip"][i]
		p.growth = p.hours_needed() * 0.4
		p.water_left = 0.0 if i != 2 else 10.0
		p.refresh()
		mid += p.position / float(n)
	Plot.show_drops = true
	await m._wait(0.5)
	await m._cast_frame(mid, 4.0, 7.0, m.CAM_PITCH_LOW)
	await m._shot("97_water_drops.png")
	for i in n:
		var p = m.plots[i]
		p.crop = str(was[i][0])
		p.growth = float(was[i][1])
		p.water_left = float(was[i][2])
		p.refresh()
	wb.crop = str(keep[0])
	wb.growth = float(keep[1])
	wb.water_left = float(keep[2])
	wb.refresh()
	# tilling: the ground ring offers it with the hoe and by hand without one (Alex, 2026-12-05)
	var hoes: int = Game.count("hoe")
	var near: Vector3 = wb.position + Vector3(0, 0, 3.0)
	Game.inv["hoe"] = maxi(hoes, 1)
	var with_hoe: Array = m.ground_actions(near).filter(func(a): return a["id"] == "dig").map(func(a): return str(a["label"]))
	Game.inv.erase("hoe")
	var by_hand: Array = m.ground_actions(near).filter(func(a): return a["id"] == "dig").map(func(a): return str(a["label"]))
	if hoes > 0:
		Game.inv["hoe"] = hoes
	else:
		Game.inv.erase("hoe")
	m._check("till: the ground ring offers 'Till the land' with a hoe and 'by hand' without (%s / %s)" % [str(with_hoe), str(by_hand)],
		with_hoe.size() == 1 and with_hoe[0] == "Till the land" and by_hand.size() == 1 and by_hand[0].contains("by hand"))
