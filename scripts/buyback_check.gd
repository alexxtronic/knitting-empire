extends RefCounted
## --only=buyback: buying her own sweater back from whoever wears it (scripts/buyback.gd; Alex,
## 2026-12-03). A sweater sold to Steve and one to a townsperson each leave a "Buy your sweater back
## (Nc)" row (what they paid times the data's mult, up to the haggle step), greyed with how much she is
## short when she's broke; buying it back takes it off them and returns the same sweater (design,
## stars, tier, fibre), is no sale (ledger, goals) and no new sweater for them the same day; a request's
## sweater and an old save's worn one (design only) are offered too; a save and load keeps both states.
## Saves 98_buyback_row.png and 98_buyback_broke.png. Puts her coins, bag and flags back.

const Sweaters = preload("res://scripts/sweaters.gd")
const SweaterSale = preload("res://scripts/sweater_sale.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")
const Buyback = preload("res://scripts/buyback.gd")

var m: Node


func _row(rows: Array) -> Dictionary:
	for r in rows:
		if str(r["id"]) == "buyback":
			return r
	return {}


func _sum(d) -> float:
	var t := 0.0
	for k in (d as Dictionary):
		t += float(d[k])
	return t


func _near(v) -> void:
	v.hold(30.0)
	m.player.position = m._stand_point(v)
	m.player.face_point(v.global_position)
	await m._wait(0.5)


func run(main: Node) -> void:
	m = main
	var tf = m.townsfolk
	var coins0: int = Game.coins
	var flags0: Dictionary = Game.flags.duplicate(true)
	var sw0: Array = Game.sweaters.duplicate()
	var sd0: Array = Game.sweater_designs.duplicate()
	var sf0: Array = Game.sweater_fibres.duplicate()
	var st0: Array = Game.sweater_tiers.duplicate()
	var inv0: int = int(Game.inv.get("sweater", 0))
	Game.hour = 11.0
	tf.build()
	await m._wait(0.6)
	var mult := float(Buyback.cfg().get("mult", 1.25))
	var step := int(SweaterSale.cfg("step", 5))

	# her bag: a plain 2-star sweater and a Rare 4-star one knitted with fox fluff
	Game.sweaters = []
	Game.sweater_designs = []
	Game.sweater_fibres = []
	Game.sweater_tiers = []
	Game.inv["sweater"] = 0
	var ds: Array = Sweaters.designs()
	var d1 := str(ds[0]["id"])
	var d2 := str(ds[1]["id"])
	Game.add_sweater(2, d1, "common")
	Game.add_sweater(4, d2, "rare")
	Game.sweater_fibres[1] = "fox_fluff"
	Game.set_flag("npc_sweaters", {})
	Game.set_flag("npc_sweater_info", {})
	Game.set_flag("npc_sweater_day", {})
	Game.coins = 1000

	var steve = m._villager("steve")
	var theo = tf.find("tf_theo")
	m._check("Steve and a townsperson are there (%s, %s)" % [str(steve != null), str(theo != null)], steve != null and theo != null)
	m._check("before a sale neither has a buy-back row", _row(m.ring_rows(steve)).is_empty() and _row(m._actions_for(theo)).is_empty())

	var led0: Dictionary = EmpireGoals.ledger().duplicate(true)
	# --- Steve buys the plain one for 100c, Theo the fox one for 230c
	m.sell_sweater_to(steve, 0, 100)
	m.sell_sweater_to(theo, 0, 230)
	await m._wait(0.4)
	var led1: Dictionary = EmpireGoals.ledger().duplicate(true)
	var want_steve := int(ceil(100.0 * mult / step)) * step
	var want_theo := int(ceil(230.0 * mult / step)) * step
	var rs := _row(m.ring_rows(steve))
	var rt := _row(m._actions_for(theo))
	m._check("Steve's ring: '%s' at %dc, enabled" % [str(rs.get("label", "-")), want_steve], not rs.is_empty() and str(rs["label"]) == "Buy your sweater back  (%dc)" % want_steve and rs["enabled"] == true)
	m._check("the townsperson's ring: '%s' at %dc, enabled (a person with no fitted sweater still holds it)" % [str(rt.get("label", "-")), want_theo], not rt.is_empty() and str(rt["label"]) == "Buy your sweater back  (%dc)" % want_theo and rt["enabled"] == true)
	m._check("Steve wears it (npc_sweaters %s)" % str((Game.flag("npc_sweaters", {}) as Dictionary).get("steve", "-")), str((Game.flag("npc_sweaters", {}) as Dictionary).get("steve", "")) == d1)
	await _near(steve)
	m.hud.pie.open(m.get_viewport().get_visible_rect().size * 0.5, "Steve", m.ring_rows(steve), func(_id): pass)
	await m._wait(0.4)
	await m._shot("98_buyback_row.png")
	m.hud.pie.close()

	# --- broke: greyed, says how much, buying does nothing
	Game.coins = 40
	var rb := _row(m.ring_rows(steve))
	m._check("broke: '%s' greyed, short %dc" % [str(rb.get("label", "-")), want_steve - 40], not rb.is_empty() and rb["enabled"] == false and str(rb["label"]).contains("need %dc more" % (want_steve - 40)))
	m.hud.pie.open(m.get_viewport().get_visible_rect().size * 0.5, "Steve", m.ring_rows(steve), func(_id): pass)
	await m._wait(0.4)
	await m._shot("98_buyback_broke.png")
	m.hud.pie.close()
	var bag_n: int = Game.sweaters.size()
	m._perform(steve, "buyback")
	m._check("broke: asking to buy back changes nothing (%dc, %d sweaters in bag)" % [Game.coins, Game.sweaters.size()], Game.coins == 40 and Game.sweaters.size() == bag_n)

	# --- a save and a load keep who holds what
	var saved: Dictionary = JSON.parse_string(JSON.stringify(Game.to_dict()))
	Game.set_flag("npc_sweater_info", {})
	Game.set_flag("npc_sweaters", {})
	m._check("with the record gone there is no row", _row(m.ring_rows(steve)).is_empty())
	Game.from_dict(saved.duplicate(true))
	await m._wait(0.3)
	Game.coins = 1000
	var rs2 := _row(m.ring_rows(steve))
	var rec_t := Buyback.record("tf_theo")
	m._check("after a save and load both rows are back (Steve %s, Theo %s, tier %s, fibre %s, %d stars)" % [str(rs2.get("label", "-")), str(not _row(m._actions_for(theo)).is_empty()), str(rec_t.get("tier")), str(rec_t.get("fibre")), int(rec_t.get("stars", 0))],
		not rs2.is_empty() and str(rs2["label"]).contains("(%dc)" % want_steve) and not _row(m._actions_for(theo)).is_empty()
		and str(rec_t.get("tier")) == "rare" and str(rec_t.get("fibre")) == "fox_fluff" and int(rec_t.get("stars", 0)) == 4)

	# --- buy Steve's back: same sweater in her bag, off him, a toast, no sale
	steve = m._villager("steve")
	theo = tf.find("tf_theo")
	var c0: int = Game.coins
	var n0: int = Game.sweaters.size()
	await _near(steve)
	m._perform(steve, "buyback")
	await m._wait(0.6)
	var i := Game.sweater_designs.find(d1)
	var back_ok: bool = i >= 0 and int(Game.sweaters[i]) == 2 and str(Game.sweater_tiers[i]) == "common" and str(Game.sweater_fibres[i]) == ""
	m._check("bought back: %dc paid, the same sweater (design %s, 2 stars, Common) is in her bag (%d -> %d)" % [c0 - Game.coins, d1, n0, Game.sweaters.size()],
		c0 - Game.coins == want_steve and Game.sweaters.size() == n0 + 1 and back_ok)
	m._check("Steve no longer wears it (worn '%s', npc_sweaters %s)" % [Sweaters.worn(steve.body), str((Game.flag("npc_sweaters", {}) as Dictionary).has("steve"))],
		Sweaters.worn(steve.body) == "" and not (Game.flag("npc_sweaters", {}) as Dictionary).has("steve") and _row(m.ring_rows(steve)).is_empty())
	var led2: Dictionary = EmpireGoals.ledger()
	m._check("a buy-back is no sale: the ledger is as the two sales left it (%s, then %s; before %s)" % [JSON.stringify(led1.get("today")), JSON.stringify(led2.get("today")), JSON.stringify(led0.get("today"))],
		_sum(led2.get("today")) == 330.0 and _sum(led1.get("today")) == 330.0 and _sum(led0.get("today")) == 0.0)
	var sale_row: Array = m.sale.rows_for(steve)
	m._check("and he won't be sold another today ('%s')" % str(sale_row[0]["label"] if sale_row.size() > 0 else "-"), SweaterSale.bought_today("steve") and sale_row.size() > 0 and sale_row[0]["enabled"] == false)

	# --- the townsperson's, with its fibre and stars
	c0 = Game.coins
	await _near(theo)
	m._perform(theo, "buyback")
	await m._wait(0.3)
	var j := Game.sweater_designs.find(d2)
	m._check("the townsperson's comes back as itself (%d stars, %s, fibre %s) for %dc" % [int(Game.sweaters[j]) if j >= 0 else 0, str(Game.sweater_tiers[j]) if j >= 0 else "-", str(Game.sweater_fibres[j]) if j >= 0 else "-", c0 - Game.coins],
		j >= 0 and int(Game.sweaters[j]) == 4 and str(Game.sweater_tiers[j]) == "rare" and str(Game.sweater_fibres[j]) == "fox_fluff" and c0 - Game.coins == want_theo and _row(m._actions_for(theo)).is_empty())

	# --- an old save: a villager wearing a design with no record is offered it at the plain fair price
	var rowan = m._villager("rowan")
	var fair: int = m.sale.fair(1, "common")
	var cheap := ""
	for d in ds:
		if str(d.get("tier", "")) == "common":
			cheap = str(d["id"])
			break
	var worn: Dictionary = (Game.flag("npc_sweaters", {}) as Dictionary).duplicate()
	worn["rowan"] = cheap
	Game.set_flag("npc_sweaters", worn)
	var ro := _row(m.ring_rows(rowan))
	var want_old := maxi(step, int(ceil(float(fair) * mult / step)) * step)
	m._check("an old save's worn sweater (no record) is offered at the fair price: '%s' (fair %dc)" % [str(ro.get("label", "-")), fair], not ro.is_empty() and str(ro["label"]).contains("(%dc)" % want_old))
	m._perform(rowan, "buyback")
	m._check("and bought back as a Common one-star", Game.sweater_designs.has(cheap) and not (Game.flag("npc_sweaters", {}) as Dictionary).has("rowan"))

	# --- a request's sweater is held too
	var rec_q := {"design": d1, "stars": 3, "tier": "rare", "fibre": "fox_fluff"}
	Buyback.note("wren", rec_q, 300)
	m._check("a sweater noted at 300c costs %dc to buy back" % (int(ceil(300.0 * mult / step)) * step), Buyback.price(Buyback.record("wren"), m) == int(ceil(300.0 * mult / step)) * step)
	Buyback.note("wren", rec_q, 0) # nothing paid on record: the fair price for its tier and stars
	m._check("with nothing paid on record the price is the fair one (%dc)" % Buyback.price(Buyback.record("wren"), m), Buyback.price(Buyback.record("wren"), m) >= int(ceil(float(m.sale.fair(3, "rare")) * mult / step)) * step)

	# --- put everything back
	tf.clear()
	Game.sweaters = sw0
	Game.sweater_designs = sd0
	Game.sweater_fibres = sf0
	Game.sweater_tiers = st0
	Game.inv["sweater"] = inv0
	Game.flags = flags0
	Game.coins = coins0
