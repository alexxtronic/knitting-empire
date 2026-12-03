extends RefCounted
## --only=woodbag: how much wood her bag holds (Alex, 2026-12-03; Game.wood_cap(), data/economy.json
## "story" "wood_bag"). 20 to start; Steve's wood row sells only what fits (a part pack at the pack's
## rate) and is greyed when the bag is full; felling is greyed when full and gives only what fits;
## a chest's wood stops at the cap; wood given back (a fence panel taken up) is hers past the cap;
## Steve sells five bigger bags in turn, each holding more, then none; the level is kept in the save's
## flags. Puts her coins, wood and bag level back as they were.

const Forage = preload("res://scripts/forage.gd")

var m: Node


func _row(v, id: String) -> Dictionary:
	for a in m._villager_actions(v):
		if str(a["id"]) == id:
			return a
	return {}


func run(main: Node) -> void:
	m = main
	var coins0: int = Game.coins
	var wood0: int = Game.count("wood")
	var lv0 = Game.flags.get("wood_bag", null)
	var caps: Array = Game.wood_bag().get("caps", [])
	var prices: Array = Game.wood_bag().get("prices", [])
	var steve = m._villager("steve")
	Game.coins = 100000
	Game.flags.erase("wood_bag")
	Game.take_item("wood", Game.count("wood"))

	m._check("woodbag: on, and a new bag holds 20 (%d)" % Game.wood_cap(), Game.wood_cap_on and Game.wood_cap() == 20 and caps.size() == 6 and prices.size() == 5)
	m._villager_action(steve, "buy_wood")
	m._villager_action(steve, "buy_wood")
	m._check("woodbag: two packs fill it to 20 (%d)" % Game.count("wood"), Game.count("wood") == 20)
	var full_row := _row(steve, "buy_wood")
	var c1 := Game.coins
	m._villager_action(steve, "buy_wood")
	m._check("woodbag: full, Steve's row is greyed ('%s') and a third pack takes nothing (wood %d, coins %d)" % [str(full_row.get("label", "")), Game.count("wood"), c1 - Game.coins],
		not bool(full_row.get("enabled", true)) and Game.count("wood") == 20 and Game.coins == c1)
	Game.take_item("wood", 4)
	var part_row := _row(steve, "buy_wood")
	c1 = Game.coins
	m._villager_action(steve, "buy_wood")
	m._check("woodbag: with room for 4, he sells 4 at the pack's rate ('%s', paid %d)" % [str(part_row.get("label", "")), c1 - Game.coins],
		Game.count("wood") == 20 and c1 - Game.coins == m.wood_price(4) and str(part_row.get("label", "")).begins_with("Buy 4 wood"))
	m.hud.hide_dialogue()

	# felling: greyed when full, only what fits when nearly full
	var tree = null
	for el in m.god.els:
		if Forage.is_tree(str(el.kind)) and not el.deleted and not el.cut and m.forage.fell_problem(el) == "":
			tree = el
			break
	Game.give_tools()
	if tree != null:
		var frow: Dictionary = m.forage.fell_row(tree)
		m._check("woodbag: felling greyed when full ('%s')" % str(frow["label"]), not bool(frow["enabled"]) and str(frow["label"]).contains("bag is full"))
		Game.take_item("wood", 3)
		var got: int = m.forage.fell(tree)
		m._check("woodbag: a tree felled with room for 3 gives 3 (%d, bag %d)" % [got, Game.count("wood")], got == 3 and Game.count("wood") == 20)
	else:
		m._check("woodbag: found a tree to fell", false)

	# a chest's wood stops at the cap
	Game.take_item("wood", 2)
	var line: String = m.explore.give(["item", "wood", 6])
	m._check("woodbag: a chest's 6 wood with room for 2 gives 2 ('%s', bag %d)" % [line, Game.count("wood")], Game.count("wood") == 20 and line.contains("full"))

	# wood given back is hers whatever the cap
	Game.add_item("wood", 2)
	m._check("woodbag: wood given back goes past the cap (%d of %d)" % [Game.count("wood"), Game.wood_cap()], Game.count("wood") == 22)
	Game.take_item("wood", 2)

	# five bigger bags in turn
	var held := []
	for i in 5:
		var brow := _row(steve, "buy_wood_bag")
		c1 = Game.coins
		m._villager_action(steve, "buy_wood_bag")
		held.append(Game.wood_cap())
		if not bool(brow.get("enabled", false)) or c1 - Game.coins != int(prices[i]):
			held.append("row %s paid %d" % [str(brow.get("label", "")), c1 - Game.coins])
	m.hud.hide_dialogue()
	var none := _row(steve, "buy_wood_bag")
	var last := _row(steve, "noop")
	m._check("woodbag: five bigger bags, each holding more (%s), then no more to buy ('%s')" % [str(held), str(last.get("label", ""))],
		held == [int(caps[1]), int(caps[2]), int(caps[3]), int(caps[4]), int(caps[5])] and none.is_empty() and Game.wood_bag_level() == 5)
	await m._wait(0.2)

	# put things back
	Game.take_item("wood", Game.count("wood"))
	Game.add_item("wood", wood0)
	if lv0 == null:
		Game.flags.erase("wood_bag")
	else:
		Game.flags["wood_bag"] = lv0
	Game.coins = coins0
