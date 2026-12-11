extends RefCounted
## --only=shopmenu: "Buy from <Name>…" (shop_menu.gd; Alex, 2026-12-02). Every seller's ring has one
## buying row and none of the old ones; it opens the panel with its tabs; a card buys through the
## seller's own code (Steve's wood, Giorgio's bread, Rosa's wool with her day's packs counting down);
## shift-click buys several; broke, a card is greyed with how much she's short; the new baked goods
## are eaten from her hand; a company's keeper's row opens the same panel without Rosa's sheep; Esc
## closes it. Saves 97_shop_steve.png, 97_shop_steve_seeds.png, 97_shop_giorgio.png and
## 97_shop_broke.png. Puts her coins and bag back as they were.

var m: Node


func _near(v) -> void:
	v.hold(30.0)
	m.player.position = m._stand_point(v)
	m.player.face_point(v.global_position)
	await m._wait(0.6)


func _open(v) -> void:
	await _near(v)
	m.shop_menu.close()
	m._villager_action(v, "shop_open")
	await m._wait(0.4)


func run(main: Node) -> void:
	m = main
	var coins0: int = Game.coins
	var bag0: Array = Game.slots.duplicate(true)
	var inv0: Dictionary = Game.inv.duplicate(true)
	var wool_flag = Game.flag("wool_bought", null)
	Game.coins = 2000
	# each seller: one "Buy from" row in the ring, no buying rows of their own
	for id in ["steve", "giorgio", "rosa", "sabrina", "gary"]:
		var v = m._villager(id)
		if v == null:
			m._check("%s is in town" % id, false)
			continue
		var ring: Array = m.ring_rows(v)
		var opens := ring.filter(func(a): return str(a["id"]) == "shop_open")
		var left := ring.filter(func(a): return (a as Dictionary).has("shop"))
		m._check("%s's ring has one '%s' and no buying rows (%d rows)" % [id, str(opens[0]["label"]) if opens.size() > 0 else "-", ring.size()],
			opens.size() == 1 and left.is_empty() and str(opens[0]["label"]).begins_with("Buy from "))
	var sm = m.shop_menu
	# Steve: the panel and its tabs
	var steve = m._villager("steve")
	await _open(steve)
	var tabs: Array = sm.tab_names()
	m._check("Steve's shop opens with its tabs (%s)" % ", ".join(tabs),
		sm.visible and tabs.has("Tools") and tabs.has("Seeds") and tabs.has("Building") and tabs.has("Gear"))
	sm.show_tab("Tools")
	await m._wait(0.3)
	m._check("the Tools tab has a card each with a picture (%d)" % sm.cards().size(),
		sm.cards().size() >= 3 and sm.cards().values().all(func(b): return b.icon != null))
	await m._shot("97_shop_steve.png")
	var vr: Rect2 = Rect2(Vector2.ZERO, sm.get_viewport().get_visible_rect().size)
	var gr: Rect2 = sm.get_global_rect()
	m._check("the shop panel is wholly on screen (%s in %s)" % [str(gr), str(vr)], vr.grow(0.5).encloses(gr))
	m._check("cards are at least 15 in font and two to a row", sm.NAME_SIZE >= 15 and sm._grid.columns == 2 and sm.card_list().all(func(b): return b.get_theme_font_size("font_size") >= 15))
	sm.show_tab("Seeds")
	await m._wait(0.3)
	await m._shot("97_shop_steve_seeds.png")
	sm.show_tab("Building")
	var w0: int = Game.count("wood")
	var c0: int = Game.coins
	sm.buy("buy_wood")
	await m._wait(0.3)
	var n: int = int(m.homestead.econ("wood_pack", 10))
	var wp: int = int(m.homestead.econ("wood_pack_price", 30))
	m._check("a card buys Steve's wood through his own sale (wood %d -> %d, %dc -> %dc), the panel still open" % [w0, Game.count("wood"), c0, Game.coins],
		Game.count("wood") == w0 + n and Game.coins == c0 - wp and sm.visible)
	c0 = Game.coins
	w0 = Game.count("wood")
	sm.buy("buy_wood", 3)
	await m._wait(0.3)
	m._check("shift-click buys three packs (wood %d -> %d)" % [w0, Game.count("wood")], Game.count("wood") == w0 + 3 * n and Game.coins == c0 - 3 * wp)
	Game.coins = 5
	sm._sig = ""
	sm._refresh()
	await m._wait(0.4)
	var card = sm.cards().get("buy_wood")
	m._check("broke, the wood card is greyed with the reason ('%s')" % (str(card.text).replace("\n", " / ") if card else "-"),
		card != null and card.disabled and str(card.text).contains("Need %dc more" % (wp - 5)))
	await m._shot("97_shop_broke.png")
	w0 = Game.count("wood")
	sm.buy("buy_wood")
	m._check("and buys nothing (wood %d, %dc)" % [Game.count("wood"), Game.coins], Game.count("wood") == w0 and Game.coins == 5)
	Game.coins = 2000
	# Esc closes it
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	esc.set_meta("ke_test", true)
	m._input(esc)
	await m._wait(0.2)
	m._check("Esc closes the panel", not sm.visible)
	# Giorgio: the new goods, bought and eaten
	var gio = m._villager("giorgio")
	await _open(gio)
	tabs = sm.tab_names()
	m._check("Giorgio's shop has its tabs (%s) and more than the pastry (%d goods)" % [", ".join(tabs), m.bakery_goods().size()],
		sm.visible and tabs.has("Pastries") and tabs.has("Bread") and m.bakery_goods().size() >= 4)
	sm.show_tab("Pastries")
	await m._wait(0.3)
	await m._shot("97_shop_giorgio.png")
	for bid in m.bakery_goods():
		m._check("%s has its picture" % bid, load("res://scripts/hud.gd").Slot.icon(str(bid)) != null)
	var b0: int = Game.count("bread_loaf")
	c0 = Game.coins
	sm.buy("buy_bake:bread_loaf")
	await m._wait(0.3)
	m._check("a bread loaf bought from Giorgio (%d -> %d, %dc)" % [b0, Game.count("bread_loaf"), c0 - Game.coins],
		Game.count("bread_loaf") == b0 + 1 and Game.coins == c0 - m._bake_price("bread_loaf"))
	sm.close()
	m.hud.hide_dialogue()
	Game.energy = 40.0
	Game.fullness = 40.0
	var ate: bool = m.eat_item("bread_loaf")
	var g: Dictionary = m.bakery_goods()["bread_loaf"]
	m._check("eaten from her hand (+%.0f hunger)" % (Game.fullness - 40.0), ate and absf(Game.fullness - 40.0 - float(g["food"])) < 1.0 and Game.count("bread_loaf") == b0)
	# Rosa: wool, her day's packs counting down
	var rosa = m._villager("rosa")
	await _open(rosa)
	var packs: int = m._wool_packs_left()
	var wl0: int = Game.count("wool")
	sm.buy("buy_wool")
	await m._wait(0.3)
	m._check("Rosa's wool through her own sale (wool %d -> %d, packs left %d -> %d)" % [wl0, Game.count("wool"), packs, m._wool_packs_left()],
		packs <= 0 or (Game.count("wool") == wl0 + 3 and m._wool_packs_left() == packs - 1))
	m._check("Rosa's tabs (%s)" % ", ".join(sm.tab_names()), sm.tab_names().has("Yarn") and sm.tab_names().has("Needles"))
	# Rosa's needles: four pairs at rising prices, a card each that fits its box
	var nflag = Game.flag("needles", null)
	Game.flags.erase("needles")
	Game.coins = 56 # broke: the longest card text (the reason line is added)
	sm._sig = ""
	sm.show_tab("Needles")
	await m._wait(0.4)
	var ncards: Array = sm.card_list()
	var defs: Array = m.empire.needle_defs()
	var prices: Array = defs.map(func(d): return int(d["price"]))
	var rising: bool = prices.size() >= 4 and range(1, prices.size()).all(func(i): return prices[i] > prices[i - 1])
	m._check("Rosa sells at least four needles at rising prices (%s) and the Needles tab has a card each (%d)" % [str(prices), ncards.size()], rising and ncards.size() >= prices.size())
	var fits := true
	var worst := ""
	for b in ncards:
		var font: Font = b.get_theme_font("font")
		var th: float = font.get_multiline_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, b.custom_minimum_size.x - 16.0, b.get_theme_font_size("font_size")).y # wrapped at the card's inner width
		if th + 64.0 + 12.0 > b.custom_minimum_size.y: # the icon (64) and the button's own padding
			fits = false
			worst = "%s = %.0f px of text" % [b.text.replace("\n", " / "), th]
	m._check("every needles card's text fits its box (%s)" % ("yes" if fits else worst), fits)
	await m._shot("97_shop_rosa_needles_broke.png")
	Game.coins = 2000
	sm._sig = ""
	sm._refresh()
	var steel_n: int = Game.coins
	sm.buy("buy_needles")
	await m._wait(0.3)
	m._check("buying takes the first pair up (steel: %s, -%dc) and the next card is now the live one" % [str(Game.flag("needles", "")), steel_n - Game.coins],
		str(Game.flag("needles", "")) == str(defs[0]["id"]) and steel_n - Game.coins == int(defs[0]["price"]) and sm.cards().has("buy_needles"))
	await m._shot("97_shop_rosa_needles.png")
	if nflag == null:
		Game.flags.erase("needles")
	else:
		Game.flags["needles"] = nflag
	# Gary: land is one card that opens the map
	var gary = m._villager("gary")
	await _open(gary)
	m._check("Gary's shop has a Land tab with one Buy land card and no old listings (%s)" % ", ".join(sm.tab_names()),
		sm.tab_names().has("Land") and sm.rows().filter(func(a): return str(a["shop"]) == "Land").size() == 1 and sm.rows().filter(func(a): return str(a.get("group", "")) == "Land for sale").is_empty())
	sm.close()
	# Sabrina: coffee is hers to sell
	var sab = m._villager("sabrina")
	await _open(sab)
	m._check("Sabrina's shop lists coffee", sm.visible and sm.rows().any(func(a): return str(a["id"]) == "buy_coffee"))
	sm.close()
	# walking off closes it
	await _open(steve)
	m.player.position += Vector3(12, 0, 0)
	await m._wait(0.5)
	m._check("walking off closes it", not sm.visible)
	m.hud.hide_dialogue()
	Game.coins = coins0
	Game.inv = inv0
	Game.slots = bag0
	Game.set_flag("wool_bought", wool_flag if wool_flag != null else [0, 0])
	Game.sync_slots()
