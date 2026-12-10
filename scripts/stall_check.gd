extends RefCounted
## --only=stall: selling before the computer (Alex, 2026-11-29). No shipping without a computer (the
## mailbox's row greyed with the reason, nothing paid), shipping through her shop with one; the
## pinned goal to save up for it, its coins against the price, done once she owns one, and its place
## in the Objectives list; then the market stall (market_stall.gd): its click box on the town's stall
## and moving with it, Rosa's mornings and the closing hour, no row before Rosa's market morning on
## the story farm, the day's fee paid once, behind it in locked first person, a customer walking up
## with an offer above their own top price face to face, the fibre they're after first and worth
## more, another sweater shown, a no, a sale (worn, the ledger's "stall" channel, one a day each),
## asking for more both ways, someone walking up by themselves, a story scene packing her up, Esc, the
## closing hour, and a save. Saves 85_stall_mailbox.png, 85_stall_row.png,
## 85_stall_behind.png, 85_stall_offer.png and 85_stall_sold.png. Leaves the game as it found it.

const SweaterSale = preload("res://scripts/sweater_sale.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")
const MarketStall = preload("res://scripts/market_stall.gd")
const OnlineStore = preload("res://scripts/online_store.gd")
const Sweaters = preload("res://scripts/sweaters.gd")

var m: Node


func _wait_for(cond: Callable, most: float) -> float:
	var t := 0.0
	while not cond.call() and t < most:
		await m._wait(0.2)
		t += 0.2
	return t


func _computers() -> Array:
	return m.furniture.filter(func(x): return is_instance_valid(x) and x.item_id == "computer")


func _today(channel: String) -> int:
	return int((EmpireGoals.ledger()["today"] as Dictionary).get(channel, 0))


func run(main: Node) -> void:
	m = main
	var st: MarketStall = m.stall
	var who := ["rowan", "barbara", "wren", "rebecca", "sabrina", "lars"]
	var keep := {"flags": Game.flags.duplicate(true), "coins": Game.coins, "s": Game.sweaters.duplicate(), "d": Game.sweater_designs.duplicate(),
		"f": Game.sweater_fibres.duplicate(), "inv": Game.inv.duplicate(true), "day": Game.day, "hour": Game.hour, "clock": Game.time_running,
		"friends": Game.friends.duplicate(true), "goals_on": EmpireGoals.on, "fibre_on": SweaterSale.fibre_on, "wd": Game.worn_design, "wq": Game.worn_quality,
		"w": Game.wardrobe.duplicate(), "pos": m.player.position, "people": {}}
	for vid in who:
		var pv = m._villager(vid)
		if pv:
			keep["people"][vid] = {"pos": pv.position, "home": pv.home, "roam": pv.roam, "rest": pv.rest_yaw, "route": pv.route.duplicate()}
	Game.time_running = false
	Game.hour = 13.0
	m.hud.hide_dialogue()
	m.hud.tip_panel.visible = false
	for f in _computers():
		m.furniture.erase(f)
		f.queue_free()
	Game.flags.erase("store")
	Game.flags.erase("stall")
	Game.flags.erase("sweater_asked")
	Game.flags.erase("npc_sweater_day")
	Game.flags.erase("pranks")
	Game.flags.erase("story_farm")
	Game.flags["act1_done"] = true
	while Game.sweaters.size() > 0:
		Game.remove_sweater(0)
	await m._wait(0.3)

	# --- no shipping before the computer
	Game.add_sweater(1, "")
	Game.coins = 500
	var rows: Array = m.mail.actions()
	var ship: Dictionary = rows[-1]
	m._ship("ship_sweater")
	m._check("no computer: the mailbox's shipping row is greyed and says why ('%s': %s), and shipping pays nothing (coins %d, sweaters %d)" % [str(ship["label"]), str(ship.get("hint", "")), Game.coins, Game.count("sweater")],
		str(ship["id"]) == "ship_sweater" and not bool(ship["enabled"]) and str(ship.get("hint", "")).contains("computer") and not str(ship["label"]).contains("Etsy")
		and Game.coins == 500 and Game.count("sweater") == 1 and not m.shipping_open())
	m.cam_glide = {"pos": m.mail.box.global_position, "dist": 9.0, "pitch": 42.0}
	await m._wait(1.0)
	m.hud.pie.open(m.get_viewport().get_visible_rect().size * 0.5, "Mailbox", rows, func(_id): pass)
	await m._wait(0.4)
	await m._shot("85_stall_mailbox.png")
	m.hud.pie.close()
	# --- the goal to save up for it
	EmpireGoals.on = true
	var g: EmpireGoals = m.goals
	var price: int = EmpireGoals.computer_price()
	var pins: Array = g.pinned().map(func(x): return str(x["id"]))
	var win: Array = g.window().map(func(x): return str(x["id"]))
	var pc_pin: Array = g.pinned().filter(func(x): return str(x["id"]) == "computer") # the horse is pinned beside it since 2026-12-05
	var text: String = g.label(pc_pin[0]) if not pc_pin.is_empty() else ""
	m._check("a pinned goal to save up for a computer, beside the three (%s; the three: %s), showing her coins against its price: \"%s\"" % [str(pins), str(win), text],
		pins.has("computer") and not win.has("computer") and text.contains("500c of %sc" % g._commas(price)) and price >= 1500)
	g.check_now()
	await m._wait(0.6)
	var row_shown: bool = g._rows.get_children().any(func(c): return c is Label and (c as Label).text.contains("computer"))
	var list: Array = m.objectives.build_list()
	var item: Array = list.filter(func(o): return str(o["id"]) == "goal:computer")
	var short_target = item[0]["target"] if not item.is_empty() else null
	Game.coins = price + 10
	var item2: Array = m.objectives.build_list().filter(func(o): return str(o["id"]) == "goal:computer")
	var rich_target = item2[0]["target"] if not item2.is_empty() else null
	var rich_text: String = g.label(pc_pin[0]) if not pc_pin.is_empty() else ""
	m._check("with the coins the goal says to buy it, not to save up: \"%s\"" % rich_text,
		rich_text.begins_with("Buy a computer") and not rich_text.contains("Save up") and rich_text.contains("Bed & Study"))
	m._check("it's on the goal list (%s) and in Objectives: short of the coins it points at her next sale (%s: \"%s\"), with them at home (%s: \"%s\")" % [row_shown, str(short_target), str(item[0]["detail"]) if not item.is_empty() else "", str(rich_target), str(item2[0]["detail"]) if not item2.is_empty() else ""],
		row_shown and not item.is_empty() and short_target != null and not item2.is_empty() and rich_target is Node3D and "item_id" in rich_target and str(rich_target.item_id).contains("bed")
		and str(item2[0]["detail"]).contains("Build & Buy") and not g.is_done("computer"))
	Game.coins = 500
	# --- with a computer: the goal is done and the mailbox ships
	var pc = m._spawn_furniture("computer", Vector3(5.6, 0, 5.3), 2)
	await m._wait(0.3)
	g.check_now()
	var ship2: Dictionary = m.mail.actions()[-1]
	var plain: int = Game.sweater_worth(int(Game.SELL_PRICES["sweater"]))
	m._ship("ship_sweater")
	m._check("with a computer in the house the goal is done (%s) and the mailbox ships through her shop ('%s', +%dc, the ledger's mailbox channel %dc)" % [g.is_done("computer"), str(ship2["label"]), Game.coins - 500, _today("mailbox")],
		g.is_done("computer") and not g.pinned().map(func(x): return str(x["id"])).has("computer") and bool(ship2["enabled"]) and str(ship2["label"]).contains(OnlineStore.SHOP_NAME)
		and Game.coins == 500 + plain and plain > 0 and Game.count("sweater") == 0 and _today("mailbox") >= plain)
	m.furniture.erase(pc)
	pc.queue_free()
	Game.flags.erase("store")
	EmpireGoals.on = false
	await m._wait(0.3)

	# --- the stall: where it is, and when
	st.auto = false
	var node: Node3D = st.node()
	var in_built: bool = node != null and is_instance_valid(st.spot) and st.spot.get_parent() == node
	var god_has: bool = m.god != null and m.god.by_key.keys().any(func(k): return str(k).contains("market_stall"))
	var at0: Vector3 = st._w(MarketStall.CUSTOMER)
	var stand0: Vector3 = st.spot.stand_point() if is_instance_valid(st.spot) else Vector3.ZERO
	var hit = null
	if node:
		m.cam_glide = {"pos": node.global_position, "dist": 11.0, "pitch": 42.0}
		await m._wait(1.2)
		hit = m._ray_target(m.cam.unproject_position(node.global_position + Vector3(0, 0.6, 0)))
		node.position.x += 2.0
		await m._wait(0.2)
	var moved: Vector3 = st._w(MarketStall.CUSTOMER) - at0
	var stand_moved: Vector3 = (st.spot.stand_point() - stand0) if is_instance_valid(st.spot) else Vector3.ZERO
	if node:
		node.position.x -= 2.0
	m._check("the stall's click box is on the town's market stall (%s), a click on the stall finds it (%s), the world editor still lists the stall (%s), and moved 2 m its spots go with it (%.1f m, where she walks to %.1f m; on open ground %s)" % [in_built, str(hit), god_has, moved.length(), stand_moved.length(), m._walkable(m._cell(stand0))],
		in_built and hit == st.spot and god_has and absf(moved.x - 2.0) < 0.05 and stand_moved.length() > 1.0 and m._walkable(m._cell(stand0)))
	Game.coins = 500
	Game.hour = 9.0
	var early: Dictionary = st.rows()[0]
	Game.hour = 19.0
	var late: Dictionary = st.rows()[0]
	Game.hour = 13.0
	var none: Dictionary = st.rows()[0]
	Game.add_sweater(3, "")
	Game.add_sweater(3, "")
	Game.add_sweater(1, "")
	Game.add_sweater(3, "")
	Game.sweater_fibres[3] = "fox_fibre"
	Game.sweater_tiers[3] = "rare" # fox fluff's tier
	Game.coins = 5
	var poor: Dictionary = st.rows()[0]
	Game.coins = 500
	var ready: Dictionary = st.rows()[0]
	Game.flags["story_farm"] = true
	Game.flags.erase("act1_done")
	var story_locked: Dictionary = st.rows()[0]
	Game.flags["act1_market"] = true
	var story_open: Dictionary = st.rows()[0]
	Game.flags.erase("story_farm")
	Game.flags.erase("act1_market")
	Game.flags["act1_done"] = true
	m._check("in the morning it's Rosa's ('%s'), after six it's shut ('%s'), with no sweaters or without the fee there's nothing to do ('%s', '%s'), otherwise: '%s' (%s)" % [str(early.get("hint", "")), str(late.get("hint", "")), str(none.get("hint", "")), str(poor.get("hint", "")), str(ready["label"]), str(ready.get("hint", ""))],
		not bool(early["enabled"]) and str(early.get("hint", "")).contains("Rosa") and not bool(late["enabled"]) and str(late.get("hint", "")).contains("shut")
		and not bool(none["enabled"]) and not bool(poor["enabled"]) and bool(ready["enabled"]) and str(ready["id"]) == "stall_open" and str(ready.get("hint", "")).contains("%dc" % MarketStall.fee()))
	m._check("on the story farm there's no row before Rosa's market morning ('%s'), and one after it ('%s')" % [str(story_locked["label"]), str(story_open["label"])],
		str(story_locked["id"]) == "noop" and not bool(story_locked["enabled"]) and str(story_open["id"]) == "stall_open" and bool(story_open["enabled"]))
	m.hud.pie.open(m.get_viewport().get_visible_rect().size * 0.5, "Market stall", st.rows(), func(_id): pass)
	await m._wait(0.4)
	await m._shot("85_stall_row.png")
	m.hud.pie.close()

	# --- behind it: the fee, first person
	SweaterSale.fibre_on = true
	SweaterSale.force_fibre = "wool"
	SweaterSale.force_looking = ["rowan"]
	var near: Vector3 = st.spot.stand_point() + Vector3(0, 0, 2.0)
	m.player.position = Vector3(near.x, m.player.position.y, near.z)
	await m._wait(0.3)
	m._do_action(st.spot, "stall_open")
	var t: float = await _wait_for(func(): return st.active, 20.0)
	await m._wait(0.8)
	var stand: Vector3 = st._w(MarketStall.STAND)
	m._check("'Rent the stall for today' takes the %dc fee and stands her behind it in locked first person (%.1f s, active %s, first person %s, locked %s, coins %d, %.2f m from her spot)" % [MarketStall.fee(), t, st.active, m.fps.active, m.fps.locked, Game.coins, m.player.position.distance_to(Vector3(stand.x, m.player.position.y, stand.z))],
		st.active and m.fps.active and m.fps.locked and Game.coins == 500 - MarketStall.fee() and MarketStall.paid_today() and m.player.position.distance_to(Vector3(stand.x, m.player.position.y, stand.z)) < 0.2)
	await m._shot("85_stall_behind.png")
	var yaw0: float = m.fps.yaw
	var pan := InputEventPanGesture.new()
	pan.delta = Vector2(-40.0, 0.0) # two fingers to the left: the view turns left
	st.handle_mouse(pan)
	await m._wait(1.0)
	var turned: float = rad_to_deg(angle_difference(yaw0, m.fps.yaw))
	await m._shot("85_stall_look.png")
	for i in 40:
		st.look(Vector2(-400.0, 0.0))
	var cap: float = rad_to_deg(st.look_yaw)
	var still: bool = st.active and m.fps.locked and m.player.position.distance_to(Vector3(stand.x, m.player.position.y, stand.z)) < 0.2 and st._layer.visible
	m._check("the mouse looks round behind the stall: a drag turned the view %.0f degrees, held to %.0f at most, her still at her spot with the panel up (%s)" % [turned, cap, still],
		turned > 20.0 and absf(cap - float(MarketStall.cfg("look_turn", 120.0))) < 0.5 and still)
	st.look_yaw = 0.0
	st.look_pitch = 0.0
	await m._wait(0.6)
	st.handle_key(KEY_ESCAPE)
	await m._wait(0.5)
	var out_ok: bool = not st.active and not m.fps.active and not m.fps.locked and m._walkable(m._cell(m.player.position))
	var again: Dictionary = st.rows()[0]
	st.open()
	await m._wait(0.5)
	m._check("Esc packs up with the overhead camera back and her on open ground (%s); stepping back behind it the same day costs nothing ('%s': %s, coins %d)" % [out_ok, str(again["label"]), str(again.get("hint", "")), Game.coins],
		out_ok and str(again.get("hint", "")).contains("Paid") and st.active and Game.coins == 500 - MarketStall.fee())

	# --- a customer, an offer, a no
	var called: bool = st.call_customer("rowan")
	t = await _wait_for(func(): return st.waiting(), 40.0)
	await m._wait(0.6)
	var offers: Array = st.offers.duplicate(true)
	var better := not offers.is_empty()
	var detail := []
	for o in offers:
		var res: int = m.sale.reserve("rowan", int(o[1]), str(o[3]))
		detail.append("%s %d: %dc over %dc" % [str(o[3]), int(o[1]), int(o[4]), res])
		better = better and int(o[4]) > res
	var first: Array = st.current()
	var fox: Array = offers.filter(func(o): return str(o[3]) == "fox_fibre")
	m._check("Rowan walks up and names a price (%s, %.1f s: %s); every offer is over his own top price face to face (%s), the wool he's after first and the fox one, which he isn't, for the less it's worth to him" % [called, t, st.line, str(detail)],
		called and st.waiting() and better and st.line.contains("c") and str(first[3]) == "wool" and int(first[1]) == 3 and not fox.is_empty()
		and int(fox[0][4]) > m.sale.reserve("rowan", 3, "fox_fibre") and m.sale.reserve("rowan", 3, "fox_fibre") < int(round(m.sale.fair(3, "fox_fibre") * 1.0)) + 200)
	await m._shot("85_stall_offer.png")
	var p0: int = st.pick
	st.handle_key(KEY_RIGHT)
	var p1: int = st.pick
	st.handle_key(KEY_LEFT)
	var c0: int = Game.coins
	var n0: int = Game.sweaters.size()
	st.handle_key(KEY_Q)
	await m._wait(0.3)
	m._check("Right and Left show him another sweater (%d -> %d -> %d); Q says no: he goes, nothing sold, and he won't come up again today (customer %s, seen %s, would come %s)" % [p0, p1, st.pick, not st.customer.is_empty(), MarketStall.seen_today("rowan"), st.would_come("rowan")],
		p1 != p0 and st.customer.is_empty() and Game.coins == c0 and Game.sweaters.size() == n0 and MarketStall.seen_today("rowan") and not st.would_come("rowan"))

	# --- a sale
	st.call_customer("barbara")
	t = await _wait_for(func(): return st.waiting(), 40.0)
	await m._wait(0.4)
	var o1: Array = st.current().duplicate()
	var face0: int = EmpireGoals.stat("face_sales")
	var design := str(o1[2]) if not o1.is_empty() else ""
	st.handle_key(KEY_E)
	await m._wait(0.6)
	var barbara = m._villager("barbara")
	var worn := str((Game.flag("npc_sweaters", {}) as Dictionary).get("barbara", ""))
	m._check("E takes Barbara's offer: +%dc, the sweater gone (%d left), she wears it (%s), the ledger's stall channel %dc and none under face to face (%dc), a face-to-face sale counted (%d), and she's had her one for today (%s)" % [Game.coins - c0, Game.sweaters.size(), worn, _today("stall"), _today("face"), EmpireGoals.stat("face_sales") - face0, SweaterSale.bought_today("barbara")],
		not o1.is_empty() and Game.coins - c0 == int(o1[4]) and Game.sweaters.size() == n0 - 1 and _today("stall") == int(o1[4]) and _today("face") == 0
		and EmpireGoals.stat("face_sales") == face0 + 1 and SweaterSale.bought_today("barbara") and not st.would_come("barbara")
		and (worn == design or not Sweaters.fits("barbara")) and st.sold == 1 and st.earned == int(o1[4]) and EmpireGoals.CHANNELS.has("stall"))
	await m._wait(1.0)
	await m._shot("85_stall_sold.png")
	var row_b: Array = m.sale.rows_for(barbara)
	m._check("in the street she says the same: '%s'" % (str(row_b[0]["label"]) if not row_b.is_empty() else ""), not row_b.is_empty() and str(row_b[0]["label"]).contains("today") and not bool(row_b[0]["enabled"]))

	# --- asking for more, both ways
	st.call_customer("wren")
	t = await _wait_for(func(): return st.waiting(), 40.0)
	var before: int = int(st.current()[4]) if st.waiting() else 0
	st.force_roll = 0.0
	st.handle_key(KEY_R)
	var after: int = int(st.current()[4]) if st.waiting() else 0
	var twice: String = st.ask_more()
	c0 = Game.coins
	st.handle_key(KEY_ENTER)
	await m._wait(0.4)
	m._check("R asks Wren for more, once: she goes up from %dc to %dc (a second ask: '%s'), and pays it (+%dc)" % [before, after, twice, Game.coins - c0],
		before > 0 and after > before and twice == "" and Game.coins - c0 == after)
	st.call_customer("rebecca")
	t = await _wait_for(func(): return st.waiting(), 40.0)
	st.force_roll = 0.99
	c0 = Game.coins
	n0 = Game.sweaters.size()
	var res2: String = st.ask_more() if st.waiting() else "nobody"
	st.force_roll = -1.0
	await m._wait(0.3)
	var rebecca = m._villager("rebecca")
	var row_r: Array = m.sale.rows_for(rebecca) if rebecca else []
	m._check("asked for more, Rebecca walks off (%s): nothing sold, and she's done haggling for today in the street too ('%s')" % [res2, str(row_r[0]["label"]) if not row_r.is_empty() else ""],
		res2 == "gone" and st.customer.is_empty() and Game.coins == c0 and Game.sweaters.size() == n0 and not row_r.is_empty() and not bool(row_r[0]["enabled"]) and not st.would_come("rebecca"))
	var pool: Array = st.pool().map(func(v): return str(v.vid))
	m._check("nobody who's been up comes again, and Rosa never does (who could come now: %s)" % str(pool),
		not pool.has("rowan") and not pool.has("barbara") and not pool.has("wren") and not pool.has("rebecca") and not pool.has("rosa"))

	# --- customers come up by themselves, and a story scene packs her up
	st.auto = true
	st.next_customer_t = 0.5
	t = await _wait_for(func(): return st.waiting(), 50.0)
	var came := str(st.customer.get("vid", ""))
	var came_offer: int = int(st.current()[4]) if st.waiting() else 0
	m._check("left to itself, someone from the pool walks up and makes an offer (%s after %.1f s, %dc)" % [came, t, came_offer],
		pool.has(came) and st.waiting() and came_offer > 0)
	st.auto = false
	var scene_was: String = m.story.playing
	m.story.playing = "stall_check" # as a scene starting would (a sale in Act 1 starts Rowan's next one)
	await m._wait(0.4)
	var shut: bool = not st.active and not m.fps.locked and not m.fps.active and st.customer.is_empty()
	m.story.playing = scene_was
	await m._wait(0.2)
	m._check("a story scene starting packs her up: out from behind the stall, first person off, on open ground (%s, walkable %s)" % [shut, m._walkable(m._cell(m.player.position))],
		shut and m._walkable(m._cell(m.player.position)))
	st.open()
	await m._wait(0.4)
	# --- a save, and the closing hour
	var d := JSON.parse_string(JSON.stringify(Game.to_dict())) as Dictionary
	var stall_today: int = _today("stall")
	Game.flags.erase("stall")
	Game.flags.erase("ledger")
	var lost: bool = not MarketStall.paid_today()
	Game.from_dict(d)
	await m._wait(0.3)
	m._check("a save keeps the day's fee, who has been up and the takings (gone with the flags cleared: %s; back: paid %s, Rowan seen %s, stall %dc, %d sold in all)" % [lost, MarketStall.paid_today(), MarketStall.seen_today("rowan"), _today("stall"), int(MarketStall.state().get("sold", 0))],
		lost and MarketStall.paid_today() and MarketStall.seen_today("rowan") and _today("stall") == stall_today and stall_today > 0 and int(MarketStall.state().get("sold", 0)) == 2)
	Game.time_running = false
	if not st.active:
		st.open()
		await m._wait(0.4)
	var was_active: bool = st.active
	Game.hour = float(MarketStall.hours()[1]) + 0.1
	await m._wait(0.6)
	m._check("at the closing hour she packs up by herself (behind it %s, then %s; first person %s)" % [was_active, st.active, m.fps.active],
		was_active and not st.active and not m.fps.active and not m.fps.locked)

	# --- as it was
	st.close()
	st.auto = true
	SweaterSale.force_fibre = ""
	SweaterSale.force_looking = []
	SweaterSale.fibre_on = bool(keep["fibre_on"])
	EmpireGoals.on = bool(keep["goals_on"])
	for vid in keep["people"]:
		var pv = m._villager(vid)
		var k: Dictionary = keep["people"][vid]
		pv.settle_at(k["pos"])
		pv.home = k["home"]
		pv.roam = k["roam"]
		pv.rest_yaw = k["rest"]
		pv.route = k["route"]
	Game.flags = keep["flags"]
	Game.coins = int(keep["coins"])
	Game.sweaters = keep["s"]
	Game.sweater_designs = keep["d"]
	Game.sweater_fibres = keep["f"]
	Game.inv = keep["inv"]
	Game.friends = keep["friends"]
	Game.wardrobe = keep["w"]
	Game.worn_design = str(keep["wd"])
	Game.worn_quality = int(keep["wq"])
	Game.day = int(keep["day"])
	Game.hour = float(keep["hour"])
	Game.time_running = bool(keep["clock"])
	m.player.position = keep["pos"]
	await m._wait(0.3)
