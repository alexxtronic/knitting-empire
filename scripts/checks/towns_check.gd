extends RefCounted
## --only=towns: her towns (towns.gd, town_growth.gd): each new large plot's rect valid on the map;
## an old save's one town paying exactly what it did; ranks and their reward; the Objectives line;
## a second plot bought from Gary in Act 2, a road joined to the first town's counting as reaching
## town, a company and a second hall there, named apart; both commissions on the morning card; the
## Towns panel; shares in Maple Grove's shops (refused in Act 2 and when short, paid the next
## morning, all four giving deed_conglomerate); a JSON save round trip. Prints TOWNS plots,
## TOWNS scan and TOWNS payback. Saves 99_towns_second.png, 99_towns_panel.png, 99_towns_morning.png.

const Town = preload("res://scripts/town.gd")
const Catalog = preload("res://scripts/catalog.gd")
const TownGrowth = preload("res://scripts/town_growth.gd")
const Towns = preload("res://scripts/towns.gd")
const HouseBuilder = preload("res://scripts/house_builder.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")
const LAYOUT := "res://data/world_layout.json"

var m
var tg
var tw


func _c(label: String, ok: bool) -> void:
	m._check("towns: " + label, ok)


func _paint(a: Vector3, b: Vector3) -> void:
	var mode0 = m.mode
	m.set_mode(m.Mode.BUILD)
	var c0: int = Game.coins
	m.builder.set_tool("ground")
	m.buildplus.ground_kind = "gravel"
	m.builder.click(a)
	var n := maxi(1, ceili(a.distance_to(b) / 1.5))
	for i in range(1, n + 1):
		m.builder.hover_at(a.lerp(b, float(i) / n))
	m.buildplus.paint_end()
	m.builder.set_tool("")
	m.set_mode(mode0)
	tg.dirty()
	print("TOWNS paint %s -> %s: %dc, road states %d .. %d (%s)" % [a, b, c0 - Game.coins, tg.road_state(a), tg.road_state(b), m.hud.toast_label.text])


## A spot in `r` where `id` could stand (site_ok, clear of her furniture); door to the south (rot 0).
## With `door_z` set, only spots whose door is just north of that line.
func _site(id: String, r: Rect2, door_z := INF) -> Vector3:
	m._begin_place(id)
	if m.ghost == null:
		return Vector3.INF
	var sz: Vector2 = Catalog.ITEMS[id]["size"]
	var found := Vector3.INF
	var zs: Array = []
	if door_z != INF:
		zs = [door_z - 0.6 - 0.8 - sz.y * 0.5]
	else:
		var z := r.position.y + sz.y * 0.5 + 0.6
		while z < r.end.y - sz.y * 0.5 - 1.6:
			zs.append(z)
			z += 1.0
	for z in zs:
		var x := r.position.x + sz.x * 0.5 + 0.6
		while x < r.end.x - sz.x * 0.5 - 0.6 and found == Vector3.INF:
			var q := Vector3(snappedf(x, 0.5), 0, snappedf(float(z), 0.5))
			var fr: Rect2 = m.ghost.footprint_at(q)
			if tg.site_ok(m.ghost, fr) and not m.furniture.any(func(o): return is_instance_valid(o) and (o.footprint() as Rect2).grow(1.2).intersects(fr)):
				found = q
			x += 1.0
		if found != Vector3.INF:
			break
	m._cancel_ghost()
	return found


func _spawn(id: String, at: Vector3):
	var f = m._spawn_furniture(id, at, 0)
	m._rebuild_grid()
	tg.sync()
	return f


func run(main_node: Node) -> void:
	m = main_node
	tg = m.towngrowth
	tw = m.towns
	var b = m.builder
	var bytes0 := FileAccess.get_file_as_bytes(LAYOUT)
	var flags0: Dictionary = Game.flags.duplicate(true)
	var furn0: Array = m.furniture.duplicate()
	var coins0: int = Game.coins
	var day0: int = Game.day
	var act0: int = Game.act
	var hour0: float = Game.hour
	var pos0: Vector3 = m.player.position
	TownGrowth.on = true
	Towns.on = true
	Game.set_flag("act1_done")
	Game.act = 2
	Game.hour = 11.0
	Game.set_flag("plots_owned", [])
	b.refresh_world()
	m.set_mode(m.Mode.LIVE)
	await m._wait(0.6)

	# --- each new large plot: on the map, clear of the town, Bretton Oaks, hamlets, huts and water
	var first: String = tg.first_plot()
	var news: Array = []
	for p in HouseBuilder.plots():
		if p.get("large", false) == true and str(p["id"]) != first:
			news.append(p)
	var plots_ok := news.size() >= 2
	for p in news:
		var r: Rect2 = HouseBuilder.plot_rect(p)
		var bad: Array = []
		var walk := 0
		var n := 0
		var relief := 0.0
		if not m.whole_map().encloses(r):
			bad.append("past the map")
		var x := r.position.x
		while x <= r.end.x:
			var z := r.position.y
			while z <= r.end.y:
				var q := Vector3(x, 0, z)
				n += 1
				if Town.TOWN.has_point(Vector2(x, z)):
					bad.append("town")
				if m.suburb != null and m.suburb.clears(q):
					bad.append("suburb")
				if m.hamlets != null and m.hamlets.clears(q):
					bad.append("hamlet")
				if m.explore != null and m.explore.clears(q):
					bad.append("hut")
				if m.regions != null and m.regions.water_depth(x, z) > 0.05:
					bad.append("water")
				if m._walkable(m._cell(q)):
					walk += 1
				if m.regions != null:
					relief = maxf(relief, m.regions.relief(x, z))
				z += 2.0
			x += 2.0
		for o in HouseBuilder.plots():
			if o != p and HouseBuilder.plot_rect(o).intersects(r):
				bad.append("plot " + str(o["id"]))
		var uniq := {}
		for w in bad:
			uniq[w] = true
		print("TOWNS plot %s %s rect %s, %dc from Act %d: %d%% walkable before it's cleared, relief up to %.2f m, problems %s" % [str(p["id"]), str(p["name"]), str(r), int(p["price"]), int(p.get("from_act", 1)), roundi(100.0 * walk / maxi(1, n)), relief, str(uniq.keys())])
		plots_ok = plots_ok and uniq.is_empty() and relief < 0.3
	_c("%d more large plots, each on open, dry, flat ground clear of Maple Grove, Bretton Oaks, the hamlets, the huts and the other plots" % news.size(), plots_ok)

	# --- payback table
	var lines: Array = []
	var rate: float = tg.rate()
	var co_build := 0
	var co_day := 0.0
	for id in ["bakery", "yarn", "cafe"]:
		co_build += int(Catalog.ITEMS["co_" + id]["price"])
		co_day += float(tg.kinds[id]["sales"]) * rate
	co_build += int(Catalog.ITEMS["co_townhall"]["price"])
	for p in [HouseBuilder.plot_def(first)] + news:
		var cost := int(p["price"]) + co_build
		lines.append("%s %dc + %dc of build (hall, bakery, yarn shop, cafe) = %.0f days at %dc a day" % [str(p["name"]), int(p["price"]), co_build, cost / co_day, roundi(co_day)])
	for s in tw.cfg.get("shares", []):
		lines.append("share in %s %dc at %dc a day = %.1f days" % [str(s["shop"]), int(s["price"]), roundi(float(s["sales"]) * float(s["cut"])), float(s["price"]) / (float(s["sales"]) * float(s["cut"]))])
	print("TOWNS payback:\n  " + "\n  ".join(lines))
	var share_days: Array = (tw.cfg.get("shares", []) as Array).map(func(s): return float(s["price"]) / (float(s["sales"]) * float(s["cut"])))
	_c("each share in Maple Grove pays back in about three weeks (%s days)" % str(share_days.map(func(d): return snappedf(d, 0.1))), share_days.all(func(d): return d > 17.0 and d < 25.0))

	# --- the first town, as an old save has it: a hall and one company on Eastfield Acres
	Game.coins = 900000
	b.buy_plot(first)
	m.buildplus.sync_town()
	await m._wait(0.4)
	var r1: Rect2 = HouseBuilder.plot_rect(HouseBuilder.plot_def(first))
	var rep = m.reputation
	var rb0: float = float((rep.st()["bonus"] as Dictionary).get("towns", 0.0)) if rep != null else 0.0
	# her road: from where the Bretton Oaks road meets the plot, along its south edge to a column she
	# may paint all the way north (a Bretton Oaks house stands on part of the plot), then north
	var toward: Dictionary = tg.road_toward(r1)
	var tpx: float = float((toward.get("pos", Vector3(r1.get_center().x, 0, r1.end.y)) as Vector3).x)
	var r2p: Rect2 = HouseBuilder.plot_rect(news[0])
	var tx := INF
	for i in range(0, 80):
		for sgn in [-1.0, 1.0]:
			var cx: float = snappedf(tpx + sgn * i, 1.0)
			if tx != INF or cx < maxf(r1.position.x, r2p.position.x) + 3.0 or cx > minf(r1.end.x, r2p.end.x) - 3.0:
				continue
			var ok := true
			var z: float = r1.end.y - 1.0
			while z > r2p.end.y - 3.0 and ok:
				for dx in [-1.5, 0.0, 1.5]:
					var q3 := Vector3(cx + dx, 0, z)
					if b.can_edit_at(q3) != "" or m.suburb.clears(q3):
						ok = false
				z -= 1.0
			if ok:
				tx = cx
	if tx == INF:
		tx = clampf(tpx, r1.position.x + 2.0, r1.end.x - 2.0)
	_paint(Vector3(tx, 0, r1.position.y + 1.0), Vector3(tx, 0, r1.end.y - 1.0)) # each stroke starts away from Bretton Oaks
	_paint(Vector3(tx, 0, r1.end.y - 1.0), Vector3(tpx, 0, r1.end.y - 1.0))
	tg.dirty()
	var h_at: Vector3 = _site("co_townhall", r1)
	var hall1 = _spawn("co_townhall", h_at) if h_at != Vector3.INF else null
	var k_at: Vector3 = _site("co_bakery", r1)
	var bak1 = _spawn("co_bakery", k_at) if k_at != Vector3.INF else null
	await m._wait(0.6)
	if hall1 == null or bak1 == null:
		_c("a hall and a bakery stand on %s (%s, %s)" % [first, h_at, k_at], false)
		await _restore(flags0, furn0, coins0, day0, act0, hour0, pos0, bytes0)
		return
	Game.set_flag("town_name", "Larkfield")
	var want := 0
	for f in tg.open_list():
		var co := int(tg.opened[f]["co"])
		want += roundi(tg.sales_on(tg.kind_of(f), co, Game.day) * 0.2)
	tw.update_ranks()
	var got: Dictionary = tg.commission_for(Game.day)
	Towns.on = false
	var got_off: Dictionary = tg.commission_for(Game.day)
	Towns.on = true
	_c("an old save's one town: a Hamlet (%s), its commission today %dc as the old sum %dc (and %dc with towns.gd off), named by the old flag ('%s')" % [tw.rank_name(tw.announced(first)), int(got["coins"]), want, int(got_off["coins"]), tg.town_label(first)],
		want > 0 and int(got["coins"]) == want and int(got_off["coins"]) == want and tw.announced(first) == 0 and tg.town_label(first) == "Larkfield")
	# an old morning record (no "towns" list) still makes its card
	Game.set_flag("town_take", {"day": Game.day - 1, "sales": 1000, "coins": 200, "by": [["Old Bakery", 1000, 200]]})
	var oc: Dictionary = tg.commission_card()
	_c("an old save's morning record still makes its card (%s)" % str(oc.get("lines", [])), int(oc.get("coins", 0)) == 200 and (oc["lines"] as Array).size() == 3 and str(oc["lines"][0]).begins_with("Larkfield"))
	Game.flags.erase("town_take")

	# --- ranking up: two more companies, two benches and a road
	for id in ["co_icecream", "co_yarn"]:
		var at: Vector3 = _site(id, r1)
		if at != Vector3.INF:
			_spawn(id, at)
	for i in 2:
		var at2: Vector3 = _site("bench", r1)
		if at2 != Vector3.INF:
			_spawn("bench", at2)
	await m._wait(0.6)
	var t1: Dictionary = tw.tally(first)
	var o_two: Array = tw._objectives().filter(func(o): return str(o["id"]) == "towns_second")
	tw.update_ranks()
	var rb1: float = float((rep.st()["bonus"] as Dictionary).get("towns", 0.0)) if rep != null else 0.0
	_c("with %s she ranks up to %s with a toast ('%s'), reputation (+%.0f) and %d%% commission from now; the Objectives line 'Found a second town' points at Gary (%s)" % [str(t1), tw.rank_name(tw.announced(first)), tw.last_toast, rb1 - rb0, roundi(tg.rate(first) * 100.0), str(o_two.map(func(o): return o["text"]))],
		tw.announced(first) == 1 and tw.last_toast.contains("Village") and rb1 > rb0 and is_equal_approx(tg.rate(first), 0.21) and o_two.size() == 1 and o_two[0]["target"] == m._villager("gary"))

	# --- a second plot from Gary, in Act 2
	var gary = m._villager("gary")
	var second: Dictionary = news[0]
	var sid := str(second["id"])
	var rows: Array = m._villager_actions(gary).map(func(x): return str(x["id"]))
	m._villager_action(gary, "buy_plot:" + sid)
	m.buildplus.sync_town()
	await m._wait(0.4)
	_c("Gary sells %s (row there %s): it's hers (%s)" % [str(second["name"]), rows.has("buy_plot:" + sid), b.owns(sid)], rows.has("buy_plot:" + sid) and b.owns(sid))
	var r2: Rect2 = HouseBuilder.plot_rect(second)
	# her road: on from the first town's, north to the new plot, then along its south side
	var spur_z: float = r2.end.y - 2.0
	_paint(Vector3(tx, 0, spur_z), Vector3(tx, 0, r1.position.y + 1.0))
	var sx: float = clampf(tx, r2.position.x + 2.0, r2.end.x - 2.0)
	_paint(Vector3(sx, 0, spur_z), Vector3(r2.position.x + 1.5, 0, spur_z))
	_paint(Vector3(sx, 0, spur_z), Vector3(r2.end.x - 1.5, 0, spur_z))
	tg.dirty()
	tg.roads()
	print("TOWNS scan: %d x %d cells, %.1f ms" % [tg._w, tg._h, tg.scan_us / 1000.0])
	var st2: int = tg.road_state(Vector3(r2.position.x + 3.0, 0, spur_z))
	_c("a road laid on from the first town's into %s reaches Maple Grove (%d); the scan covers every large plot (%d x %d cells) in %.1f ms" % [str(second["name"]), st2, tg._w, tg._h, tg.scan_us / 1000.0], st2 == 2 and tg.scan_us < 250000)
	# a company there, through the ghost and a click
	var c_at: Vector3 = _site("co_bakery", r2, spur_z)
	m.set_mode(m.Mode.BUILD)
	m._begin_place("co_bakery")
	var ok_here := false
	if m.ghost != null and c_at != Vector3.INF:
		m.ghost.position = c_at
		ok_here = m._placement_valid(m.ghost, c_at)
	m._cancel_ghost()
	var bak2 = _spawn("co_bakery", c_at) if ok_here else null
	var h2_at: Vector3 = _site("co_townhall", r2, spur_z)
	m._begin_place("co_townhall")
	var hall_why := "-"
	if m.ghost != null and h2_at != Vector3.INF:
		m.ghost.position = h2_at
		hall_why = tg.road_why(m.ghost, h2_at)
	m._cancel_ghost()
	var hall2 = _spawn("co_townhall", h2_at) if hall_why == "" else null
	m._begin_place("co_townhall")
	var third_why := "-"
	if m.ghost != null:
		m.ghost.position = h_at
		third_why = tg.road_why(m.ghost, h_at)
	m._cancel_ghost()
	m.set_mode(m.Mode.LIVE)
	await m._wait(0.8)
	_c("on %s a bakery may open (%s) and a second town hall too ('%s'), while another on Eastfield is refused ('%s'); she has two towns (%s)" % [sid, ok_here, hall_why, third_why, str(tg.town_plots())],
		bak2 != null and hall2 != null and third_why.contains("already") and tg.town_plots() == [first, sid])
	if hall2 == null or bak2 == null:
		await _restore(flags0, furn0, coins0, day0, act0, hour0, pos0, bytes0)
		return
	# naming it, from its own hall
	var spot = hall2.get_node_or_null("HallSpot")
	var hrows: Array = (spot.ke_actions() as Array).map(func(x): return str(x["id"])) if spot != null else []
	spot.ke_action("hall_name")
	await m._wait(0.3)
	var opened: bool = tg.naming_open() and tg.naming_plot == sid
	tg._name_edit.text = "larkfield"
	tg._name_confirm()
	var dup_refused: bool = tg.naming_open() and tg.town_name(sid) == ""
	tg._name_edit.text = "Brackenby"
	tg._name_confirm()
	await m._wait(0.3)
	var sign: Node = hall2.get_node_or_null("TownName")
	_c("its hall's menu (%s) names it apart: '%s' refused as a name she has (%s), then '%s' (first town still '%s'), over its door (%s)" % [str(hrows), "larkfield", dup_refused, tg.town_name(sid), tg.town_name(first), sign != null],
		hrows.has("hall_name") and hrows.has("towns_ledger") and opened and dup_refused and tg.town_name(sid) == "Brackenby" and tg.town_name(first) == "Larkfield" and sign != null)
	tw.update_ranks()
	_c("the second town is a Hamlet (%s) and towns_two is set (%s)" % [tw.rank_name(tw.announced(sid)), Game.flag("towns_two") == true], tw.announced(sid) == 0 and Game.flag("towns_two") == true)
	m.player.position = Vector3(c_at.x, 0, spur_z + 2.0)
	m._set_cam_lock(false)
	m.cam_target = Vector3(r2.get_center().x, 0, r2.get_center().y)
	m.cam_dist = 34.0
	await m._wait(1.0)
	await m._shot("99_towns_second.png")

	# --- the next morning: both commissions on the card
	var day1: int = Game.day
	Game.day = day1 + 1
	var c0: int = Game.coins
	var expect: Dictionary = tg.commission_for(day1)
	tg._on_day_started(Game.day)
	tw._on_day_started(Game.day)
	var text: String = EmpireGoals.ledger_text()
	_c("next morning both towns pay (%dc, %d towns): %s" % [Game.coins - c0, (expect["towns"] as Array).size(), text.replace("\n", " | ")],
		Game.coins - c0 == int(expect["coins"]) and (expect["towns"] as Array).size() == 2 and text.contains("Larkfield:") and text.contains("Brackenby:") and text.contains("Town hall's 21%") and text.contains("Town hall's 20%"))
	m.goals.show_ledger()
	await m._wait(0.3)
	await m._shot("99_towns_morning.png")

	# --- the panel, from the hall and the ground ring
	var grows: Array = tw._ground_rows(m.player.position).map(func(x): return str(x["id"]))
	spot.ke_action("towns_ledger")
	await m._wait(0.4)
	var ptext: String = tw._text.text if tw._text != null else ""
	_c("the hall's 'Your towns…' opens the panel (%s; the ground ring has it too: %s) listing both: %s" % [tw.panel != null and tw.panel.visible, grows.has("towns_ledger"), ptext.replace("\n", " | ")],
		tw.panel != null and tw.panel.visible and grows.has("towns_ledger") and ptext.contains("Larkfield") and ptext.contains("Brackenby") and ptext.contains("Village") and ptext.contains("Hamlet") and m.panel_open())
	await m._shot("99_towns_panel.png")
	tw._key(KEY_ESCAPE, false)
	_c("Esc closes it", not tw.panel.visible)

	# --- shares in Maple Grove's shops
	var rosa = m._villager("rosa")
	var r_act2: Array = tw._rows(rosa)
	var why2: String = tw.share_why("rosa")
	Game.act = 3
	var o_share: Array = tw._objectives().filter(func(o): return str(o["id"]) == "towns_share")
	var price: int = int(tw.share_def("rosa")["price"])
	Game.coins = price - 1
	var r_short: Array = tw._rows(rosa)
	m._villager_action(rosa, "town_share:rosa")
	var short_refused: bool = not tw.owns_share("rosa") and m.hud.toast_label.text.contains("You have")
	_c("Act 2: no share row on Rosa (%d) and a refusal ('%s'); Act 3: the Objectives line (%s), a row greyed 1c short (%s) and refused (%s)" % [r_act2.size(), why2, str(o_share.map(func(o): return o["text"])), str(r_short.map(func(x): return [x["label"], x["enabled"]])), short_refused],
		r_act2.is_empty() and why2 != "" and o_share.size() == 1 and r_short.size() == 1 and r_short[0]["enabled"] == false and short_refused)
	Game.coins = price + 500
	m._villager_action(rosa, "town_share:rosa")
	await m._wait(0.3)
	var said: String = m.hud.dlg_text.text
	_c("bought: %dc left, Rosa says '%s', shops_one (%s), the Objectives line gone (%d)" % [Game.coins, said, Game.flag("shops_one") == true, tw._objectives().filter(func(o): return str(o["id"]) == "towns_share").size()],
		tw.owns_share("rosa") and Game.coins == 500 and said.contains("proud") and Game.flag("shops_one") == true and tw._objectives().filter(func(o): return str(o["id"]) == "towns_share").is_empty())
	var day2: int = Game.day
	Game.day = day2 + 1
	c0 = Game.coins
	var sw: Dictionary = tw.shares_for(day2)
	tg._on_day_started(Game.day)
	tw._on_day_started(Game.day)
	text = EmpireGoals.ledger_text()
	_c("next morning her cut of the Yarn Barn is paid (%dc of %dc in all, share %dc) and on the card: %s" % [Game.coins - c0, int(sw["coins"]), int(sw["coins"]), text.replace("\n", " | ")],
		int(sw["coins"]) > 0 and Game.coins - c0 == int(sw["coins"]) + int(tg.commission_for(day2)["coins"]) and text.contains("Yarn Barn") and text.contains("shares"))
	Game.set_flag("a3_mayor")
	Game.coins = 999999
	for vid in ["giorgio", "sabrina", "steve"]:
		m._villager_action(m._villager(vid), "town_share:" + vid)
	_c("all four: shops_all and deed_conglomerate (%s, %s), Steve's mayor line ('%s')" % [Game.flag("shops_all") == true, Game.flag("deed_conglomerate") == true, m.hud.dlg_text.text],
		Game.flag("shops_all") == true and Game.flag("deed_conglomerate") == true and m.hud.dlg_text.text.contains("mayor"))
	Game.flags.erase("a3_mayor")

	# --- a save and a load (the flags through JSON)
	var back: Variant = JSON.parse_string(JSON.stringify(Game.flags))
	Game.flags = back
	_c("through a save: the towns' names (%s, %s), ranks (%d, %d), four shares (%d) and a day's cut (%dc)" % [tg.town_name(first), tg.town_name(sid), tw.announced(first), tw.announced(sid), tw.shares().size(), int(tw.shares_for(Game.day)["coins"])],
		tg.town_name(first) == "Larkfield" and tg.town_name(sid) == "Brackenby" and tw.announced(first) == 1 and tw.announced(sid) == 0 and tw.shares().size() == 4 and int(tw.shares_for(Game.day)["coins"]) > 0)

	await _restore(flags0, furn0, coins0, day0, act0, hour0, pos0, bytes0)


func _restore(flags0: Dictionary, furn0: Array, coins0: int, day0: int, act0: int, hour0: float, pos0: Vector3, bytes0: PackedByteArray) -> void:
	if tw.panel != null:
		tw.panel.visible = false
	tg.close_naming()
	for x in m.furniture.duplicate():
		if not furn0.has(x):
			m.furniture.erase(x)
			x.queue_free()
	Game.flags = flags0
	m.buildplus.apply_saved()
	m.forage.apply()
	Game.act = act0
	Game.day = day0
	m.builder.refresh_world()
	m.buildplus.sync_town()
	m._rebuild_grid()
	m.set_mode(m.Mode.LIVE)
	Game.coins = coins0
	Game.hour = hour0
	m.player.position = pos0
	TownGrowth.on = false
	await m._wait(0.7)
	_c("left as found: no company open (%d), data/world_layout.json untouched (%s)" % [tg.opened.size(), FileAccess.get_file_as_bytes(LAYOUT) == bytes0],
		tg.opened.is_empty() and FileAccess.get_file_as_bytes(LAYOUT) == bytes0)
