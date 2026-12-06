extends RefCounted
## --only=store and the full run (main._store_checks): Nora's own shop on the web (online_store.gd,
## data/store_orders.json; Alex, 2026-12-07: she lists what she knits at her own price, lowers it if
## nobody buys, and posts what sells from her mailbox). The computer in the catalogue; nothing to list
## and no List button before she owns one; the price picker from the finished-knit reveal, the
## wardrobe from her eyes and the computer's page; a listed sweater out of her wardrobe and back as
## itself when taken down; the price moved on the page; buyers by the hour, the same roll for the same
## hour, a dear one waiting and a cheaper one selling; the sale waiting at the mailbox, posted, scored
## and paid the next morning; one not posted in time cancelled and back in her wardrobe; a late one
## scoring less; the rating's visitors and shop size; the shop full; a granny's share waiting for the
## payment; an old save's requests dropped and its coins kept; a save. Prints STORE sell-through.
## Saves 63_store_picker.png, 63_store_wardrobe_list.png, 63_store_screen.png, 63_store_sold.png and
## 63_store_after.png.

const OnlineStore = preload("res://scripts/online_store.gd")
const Catalog = preload("res://scripts/catalog.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")

var m: Node
var s: Node


func _new_sweater(stars: int, tier := "common", fibre := "") -> int:
	Game.add_sweater(stars, "", tier)
	var i := Game.sweaters.size() - 1
	Game.sweater_fibres[i] = fibre
	return i


func run(main: Node) -> void:
	m = main
	s = m.store
	m.hud.tip_panel.visible = false
	m.hud.hide_dialogue()
	Game.hour = 11.0
	var keep := {"coins": Game.coins, "s": Game.sweaters.duplicate(), "d": Game.sweater_designs.duplicate(),
		"f": Game.sweater_fibres.duplicate(), "t": Game.sweater_tiers.duplicate(), "inv": Game.inv.duplicate(),
		"store": Game.flags.get("store", null), "workers": Game.flags.get("workers", null), "auto": Game.flags.get("auto_ship", null),
		"day": Game.day, "hour": Game.hour, "wq": Game.worn_quality, "wd": Game.worn_design, "reveal": m.reveal_in_tests}
	Game.flags.erase("store")
	while Game.sweaters.size() > 0:
		Game.remove_sweater(0)
	var info: Dictionary = Catalog.ITEMS.get("computer", {})
	m._check("the computer is a catalogue piece and a big purchase (%s, %dc)" % [str(info.get("cat", "?")), int(info.get("price", 0))],
		str(info.get("shop", "")) == "indoors" and int(info.get("price", 0)) >= 2000 and Catalog.has_builder("computer"))
	for f in m.furniture.filter(func(x): return is_instance_valid(x) and x.item_id == "computer"):
		m.furniture.erase(f)
		f.queue_free()
	await m._wait(0.2)

	# no computer: no shop
	var a := _new_sweater(3)
	m.reveal_in_tests = true
	m.reveal.show_sweater(a, "")
	await m._wait(0.3)
	var no_btn: bool = not m.reveal._list_btn.visible
	m.reveal.store_it()
	m._check("without a computer the reveal has no List button, nothing can be listed, and the mailbox has no orders to post (%s)" % s.list_problem(a),
		no_btn and s.list_problem(a) != "" and not s.list_sweater(a, 100) and Game.sweaters.size() == 1
		and m.ship_rows().filter(func(r): return str(r["id"]) == "ship_store").is_empty())

	var comp: Node3D = m._spawn_furniture("computer", Vector3(5.6, 0, 5.3), 2)
	m._rebuild_grid()
	await m._wait(0.2)
	m._check("the computer has a screen to look at", comp.find_child("screen", true, false) != null)
	var acts: Array = m._actions_for(comp)
	m._check("its menu says 'Use the computer…' (%s)" % str(acts.map(func(x): return x["label"])),
		acts.size() == 1 and str(acts[0]["id"]) == "computer" and str(acts[0]["label"]).begins_with("Use the computer…"))

	# the reveal's List button and the price picker
	m.reveal.show_sweater(a, "")
	await m._wait(0.3)
	var btn: bool = m.reveal._list_btn.visible
	m.reveal.list_it()
	await m._wait(0.3)
	var sug: int = s.suggested(3, "common")
	m._check("with a computer the reveal offers 'List it online', and it opens the price picker at the suggested %dc (open %s, price %d, a panel %s)" % [sug, s.picker_open(), s._pk_price, m.panel_open()],
		btn and not m.reveal.visible and s.picker_open() and s._pk_price == sug and m.panel_open())
	await m._shot("63_store_picker.png")
	s.picker_key(KEY_RIGHT, false)
	var up1: int = s._pk_price
	s.picker_key(KEY_RIGHT, true)
	var up2: int = s._pk_price
	s.picker_key(KEY_LEFT, false)
	m._check("the picker's keys move the price by %dc, Shift by five times that (%d, %d, %d)" % [s.step(), up1, up2, s._pk_price],
		up1 == sug + s.step() and up2 == up1 + 5 * s.step() and s._pk_price == up2 - s.step())
	s.picker_key(KEY_ESCAPE, false)
	m._check("Esc closes the picker and the sweater stays in her wardrobe", not s.picker_open() and Game.sweaters.size() == 1 and s.listings().is_empty())
	var price_a := sug + 10
	s.ask_list(a)
	s._pk_price = price_a
	s.picker_confirm()
	var la: Dictionary = s.listings()[0] if s.listings().size() > 0 else {}
	m._check("listed: out of her wardrobe and on the shop at %dc, with its stars and tier kept (%s)" % [price_a, str(la)],
		not s.picker_open() and Game.sweaters.is_empty() and int(la.get("price", 0)) == price_a and int(la.get("stars", 0)) == 3 and str(la.get("tier", "")) == "common")

	# the wardrobe from her eyes: L lists the one in front
	var wr: Node3D = null
	for f in m.furniture:
		if is_instance_valid(f) and str(f.item_id) == "wardrobe":
			wr = f
			break
	var fox := _new_sweater(4, "rare", "fox_fibre")
	var fox_design := str(Game.sweater_designs[fox])
	if wr != null:
		m.player.walk([])
		m.player.position = m._stand_point(wr)
		await m._wait(0.3)
		m._perform(wr, "wardrobe")
		await m._wait(1.0)
		if m.wview.active:
			var hi: int = m.wview.hangers.map(func(h): return h["design"]).find(fox_design)
			m.wview.focus = maxi(0, hi)
			m.wview._refresh_text()
			var hint: String = m.wview._hint.text
			m.wview.handle_key(KEY_L)
			await m._wait(0.3)
			await m._shot("63_store_wardrobe_list.png")
			var opened: bool = s.picker_open()
			s.picker_confirm()
			await m._wait(0.3)
			var still: bool = m.wview.hangers.map(func(h): return h["design"]).has(fox_design)
			m._check("at the wardrobe, L on the fox sweater opens the picker and lists it; the rail is hung again without it (hint '%s', open %s, still hanging %s)" % [hint, opened, still],
				hint.contains("L  list it online") and opened and not still and s.listings().size() == 2 and str(s.listings()[1].get("fibre", "")) == "fox_fibre")
			m.wview.handle_key(KEY_ESCAPE)
			await m._wait(1.0)
		else:
			m._check("the wardrobe opened from her eyes", false)
	else:
		m._check("there's no wardrobe in her house to list from: skipped", true)
		s.list_sweater(fox, s.suggested(4, "rare"))

	# the page
	_new_sweater(2)
	m.player.walk([])
	m.player.position = m._stand_point(comp)
	await m._wait(0.3)
	m._perform(comp, "computer")
	await m._wait(1.2)
	var r: Rect2 = s.screen_rect()
	m._check("'Use the computer…' puts her at the screen with the shop's page (active %s, first person %s, page %s, %d rows)" % [s.active, m.fps.active, str(r), s._rows.size()],
		s.active and m.fps.active and m.fps.locked and r.size.x >= 480.0 and s._rows.size() == 3)
	s.select(0)
	await m._wait(0.3)
	await m._shot("63_store_screen.png")
	var p0 := int(s.listings()[0]["price"])
	await m._key_tap(KEY_RIGHT)
	var p1 := int(s.listings()[0]["price"])
	await m._key_tap(KEY_LEFT)
	await m._key_tap(KEY_LEFT)
	var p2 := int(s.listings()[0]["price"])
	m._check("on the page Right raises the price and Left lowers it (%d -> %d -> %d)" % [p0, p1, p2], p1 == p0 + s.step() and p2 == p0 - s.step())
	s.select(2) # the plain sweater in her wardrobe
	await m._key_tap(KEY_ENTER)
	var from_page: bool = s.picker_open()
	s.picker_confirm()
	m._check("Enter on a sweater in her wardrobe lists it from the page", from_page and s.listings().size() == 3 and Game.sweaters.is_empty())
	s.select(2)
	await m._key_tap(KEY_X)
	m._check("X takes a listing down: back in her wardrobe as itself (%d listed, %d in the bag, %s)" % [s.listings().size(), Game.sweaters.size(), Game.sweater_label(0) if Game.sweaters.size() > 0 else "-"],
		s.listings().size() == 2 and Game.sweaters.size() == 1 and int(Game.sweaters[0]) == 2)

	# buyers
	var now: float = OnlineStore.now_h()
	var hour := floorf(now)
	var l0: Dictionary = s.listings()[0]
	var v0: int = s.value_of(int(l0["stars"]), str(l0["tier"]))
	var r1 = s._visit(l0.duplicate(), hour)
	var r2 = s._visit(l0.duplicate(), hour)
	m._check("the same listing in the same hour rolls the same (%d, %d)" % [r1, r2], r1 == r2)
	s.force_top = 1.2
	l0["price"] = int(v0 * 1.35)
	var l1: Dictionary = s.listings()[1]
	l1["price"] = s.value_of(int(l1["stars"]), str(l1["tier"]))
	for l in s.listings():
		l["rolled"] = hour - 30.0
	var coins0 := Game.coins
	s.update()
	m._check("buyers by the hour: one priced at its value sells, one at 1.35 times its value waits (%d listed, %d sold, %d views on the dear one, coins unchanged %s)" % [s.listings().size(), s.sold().size(), int(l0.get("views", 0)), Game.coins == coins0],
		s.listings().size() == 1 and s.sold().size() == 1 and s.listings()[0] == l0 and int(l0.get("views", 0)) > 0 and Game.coins == coins0
		and str(s.sold()[0].get("fibre", "")) == "fox_fibre")
	await m._wait(0.3)
	await m._shot("63_store_sold.png")
	l0["price"] = v0
	l0["rolled"] = hour - 30.0
	s.update()
	s.force_top = -1.0
	m._check("lowered to its value, the dear one sells too (%d sold)" % s.sold().size(), s.listings().is_empty() and s.sold().size() == 2)
	for o in s.sold(): # caught up over a day of hours: as if they had sold just now
		o["sold"] = OnlineStore.now_h()
	var rows: Array = m.ship_rows().filter(func(x): return str(x["id"]) == "ship_store")
	var due := int(s.sold()[0]["price"]) + int(s.sold()[1]["price"])
	m._check("the mailbox offers to post them (%s)" % (str(rows[0]["label"]) if not rows.is_empty() else "none"),
		rows.size() == 1 and bool(rows[0]["enabled"]) and str(rows[0]["label"]).contains("%dc" % due))
	s.handle_key(KEY_ESCAPE)
	await m._wait(0.5)
	m._check("Esc steps her back from the computer, where she can walk", not s.active and not m.fps.active and m._walkable(m._cell(m.player.position)))
	var rate0: float = s.rating()
	m._ship("ship_store")
	m._check("posted at once: both score five stars, %dc to come with the morning post and none yet (rating %.2f -> %.2f)" % [s.coming(), rate0, s.rating()],
		s.sold().is_empty() and s.coming() == due and Game.coins == coins0 and is_equal_approx(float(s.state().get("last_score", 0.0)), 5.0) and s.rating() >= rate0)
	var led0 := int(EmpireGoals.ledger().get("today", {}).get("store", 0))
	s._on_day_started(Game.day)
	var led1 := int(EmpireGoals.ledger().get("today", {}).get("store", 0))
	m._check("the next morning's post brings the coins (+%d), counted as the store's (+%d)" % [Game.coins - coins0, led1 - led0],
		Game.coins - coins0 == due and s.coming() == 0 and int(s.state().get("earned", 0)) == due)

	# late and cancelled
	var lt := {"id": 900, "design": str(Game.sweater_designs[0]), "stars": 2, "tier": "common", "fibre": "", "price": 80, "who": "Tom from Leeds", "note": "", "sold": OnlineStore.now_h() - s.ship_hours() * 0.7}
	var late: float = s.score_for(lt)
	m._check("an order posted late scores fewer stars (%.1f)" % late, late > 1.0 and late < 3.5)
	var gone := {"id": 901, "design": "flock", "stars": 4, "tier": "rare", "fibre": "fox_fibre", "price": 300, "who": "Harriet P.", "note": "", "sold": OnlineStore.now_h() - s.ship_hours() - 1.0}
	s.state()["sold"] = [gone]
	var n_bag := Game.sweaters.size()
	var rate1: float = s.rating()
	s.update()
	var back := Game.sweaters.size() == n_bag + 1 and str(Game.sweater_designs[n_bag]) == "flock" and int(Game.sweaters[n_bag]) == 4 and Game.tier_of(n_bag) == "rare" and str(Game.sweater_fibres[n_bag]) == "fox_fibre"
	m._check("not posted in time, the buyer cancels: the sweater is back in her wardrobe as itself and her rating drops (%.2f -> %.2f)" % [rate1, s.rating()],
		s.sold().is_empty() and back and s.rating() < rate1 and int(s.state().get("cancelled", 0)) == 1)

	# the rating and the shop's size
	var sc0: Array = s.scores().duplicate()
	s.state()["scores"] = [1.0]
	var few: float = s.visitors()
	var small: int = s.max_listings()
	s.state()["scores"] = [5.0]
	var many: float = s.visitors()
	var big: int = s.max_listings()
	m._check("a five-star shop gets %.2f visitors an hour a listing and shows %d; a one-star shop %.2f and %d" % [many, big, few, small], many > few and big > small)
	s.state()["scores"] = [1.0]
	var fill: Array = []
	for k in small:
		fill.append({"id": 950 + k, "design": "flock", "stars": 1, "tier": "common", "fibre": "", "price": 999, "listed": OnlineStore.now_h(), "rolled": floorf(OnlineStore.now_h()), "views": 0})
	s.state()["listings"] = fill
	m._check("the shop full (%d), nothing more can go up (%s)" % [small, s.list_problem(0)], s.list_problem(0).contains("full"))
	s.state()["listings"] = []
	s.state()["scores"] = sc0

	# a granny's sweater on the shop: her share waits for the payment
	if m.workers != null:
		var wst: Dictionary = m.workers.st()
		var made0: Array = (wst["made"] as Array).duplicate()
		var pend0: Array = (wst["pending"] as Array).duplicate()
		var gi := _new_sweater(3)
		wst["made"] = [{"design": str(Game.sweater_designs[gi]), "q": 3, "tier": "common", "fibre": "", "who": "wk_granny_0", "share": 0.3}]
		wst["pending"] = []
		s.list_sweater(gi, 100)
		m.workers._reconcile()
		var waits: bool = (wst["pending"] as Array).is_empty() and (wst["made"] as Array).size() == 1
		m._check("a granny's sweater on the shop is still hers to answer for: no share is taken until it's paid (%d pending)" % (wst["pending"] as Array).size(), waits)
		s.unlist(s.listings().size() - 1)
		Game.remove_sweater(Game.sweaters.size() - 1)
		wst["made"] = made0
		wst["pending"] = pend0

	# an old save's requests: dropped, its coins still to come kept
	Game.flags["store"] = {"orders": [{"id": 1, "fibre": "fox_fibre", "tier": "rare", "stars": 2, "pay": 200, "placed": 3.0}], "next_at": 9.0,
		"scores": [4.0, 5.0], "pending": [{"id": 1, "coins": 210, "who": "Priya K."}], "filled": 3, "expired": 1}
	var old: Dictionary = s.state()
	m._check("an old save's open requests are dropped; its rating and the 210c still to come are kept (%s)" % str(old.keys()),
		not old.has("orders") and not old.has("next_at") and s.coming() == 210 and is_equal_approx(s.rating(), 4.5) and s.listings().is_empty())

	# a save
	Game.flags.erase("store")
	s.list_sweater(0, 123)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(s.state()))
	Game.flags["store"] = saved
	m._check("the shop keeps through a save (%s)" % str(s.listings().map(func(x): return [x["design"], int(x["price"])])),
		s.listings().size() == 1 and int(s.listings()[0]["price"]) == 123 and s.listings()[0]["design"] == str(saved["listings"][0]["design"]))

	# the sums
	var sc1: Array = s.scores().duplicate()
	var line := "STORE sell-through (game hours on average to sell, by price against its value):"
	for rt in [1.0, 3.0, 4.0, 5.0]:
		s.state()["scores"] = [rt]
		var parts: Array = []
		for ratio in [0.8, 1.0, 1.2, 1.35, 1.45]:
			var hrs: float = _hours_at(ratio)
			parts.append("%.2fx %s" % [ratio, "never" if hrs == INF else "%.0f h" % hrs])
		line += "\n  rating %.0f (%.2f visitors/h): %s" % [rt, s.visitors(), ", ".join(parts)]
	s.state()["scores"] = sc1
	print(line)
	m._check("dearer sells slower and past 1.4 times its value never (printed)", _hours_at(1.0) < _hours_at(1.2) and _hours_at(1.45) == INF)

	await m._wait(0.3)
	m.cam_target = m.player.position + Vector3(0, 0.9, 0)
	await m._wait(0.5)
	await m._shot("63_store_after.png")

	# put it all back
	m.furniture.erase(comp)
	comp.queue_free()
	m._rebuild_grid()
	m.reveal_in_tests = keep["reveal"]
	Game.coins = keep["coins"]
	Game.sweaters = keep["s"]
	Game.sweater_designs = keep["d"]
	Game.sweater_fibres = keep["f"]
	Game.sweater_tiers = keep["t"]
	Game.inv = keep["inv"]
	Game.worn_quality = keep["wq"]
	Game.worn_design = keep["wd"]
	for key in ["store", "workers", "auto"]:
		var fk: String = "auto_ship" if key == "auto" else key
		if keep[key] == null:
			Game.flags.erase(fk)
		else:
			Game.flags[fk] = keep[key]
	Game.day = keep["day"]
	Game.hour = keep["hour"]
	await m._wait(0.2)


## Game hours to sell a sweater priced `ratio` times its value, at the rating now.
func _hours_at(ratio: float) -> float:
	var p: float = s.buy_chance(int(round(1000.0 * ratio)), 1000)
	if p <= 0.0:
		return INF
	return 1.0 / (1.0 - exp(-s.visitors() * p))
