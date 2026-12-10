extends RefCounted
## --only=autoship: the mailbox's standing order (Game.flags["auto_ship"]) ships every sweater at dawn
## but the one she is wearing (the best of its design, so she stays dressed) and any in a pattern of
## her own ("my_" designs). Review 2026-12-09, docs/review_2026-12-09/loop.md RF5. Leaves the game as
## it found it.

const Sweaters = preload("res://scripts/sweaters.gd")

var m: Node


func _c(label: String, ok: bool) -> void:
	m._check("autoship: " + label, ok)


func run(main_node: Node) -> void:
	m = main_node
	var coins_was: int = Game.coins
	var flag_was: Variant = Game.flags.get("auto_ship", null)
	var worn_was: String = Game.worn_design
	var wq_was: int = Game.worn_quality
	var saved: Array[Dictionary] = []
	while Game.sweaters.size() > 0:
		saved.append(Game.remove_sweater(0))
	var pc: Node = null
	if not m.shipping_open():
		pc = m._spawn_furniture("computer", Vector3(5.6, 0, 5.3), 2)
		await m._wait(0.2)
	_c("a computer opens shipping", m.shipping_open())
	# two of the worn design (2 and 4 stars), one plain, one of her own pattern, one more plain
	var worn: String = Sweaters.design_for("common", 7)
	var other: String = Sweaters.design_for("rare", 3)
	if other == worn:
		other = Sweaters.design_for("rare", 4)
	Game.add_sweater(2, worn, "common")
	Game.add_sweater(4, worn, "common")
	Game.add_sweater(3, other, "rare")
	Game.add_sweater(1, "my_99", "common")
	Game.sweater_fibres[3] = "angora"
	Game.add_sweater(5, other, "rare")
	Game.worn_design = worn
	Game.worn_quality = 4
	var keeps: Array[int] = m.auto_ship_keeps()
	keeps.sort()
	_c("keeps the best of the worn design and her own pattern (%s)" % str(keeps), keeps == [1, 3])
	Game.flags["auto_ship"] = true
	var c0: int = Game.coins
	m._on_day_started(Game.day)
	var designs: Array = Game.sweater_designs.duplicate()
	_c("dawn shipped the other three and paid (+%dc, left %s)" % [Game.coins - c0, str(designs)],
		Game.sweaters.size() == 2 and Game.coins > c0)
	_c("the worn design's best is still hers", designs.has(worn) and Game.sweaters.has(4))
	_c("her own pattern is still hers, fibre kept", designs.has("my_99") and str(Game.sweater_fibres[designs.find("my_99")]) == "angora")
	_c("she is still wearing it (%s, %d)" % [Game.worn_design, Game.worn_quality], Game.worn_design == worn and Game.worn_quality == 4)
	var c1: int = Game.coins
	m._on_day_started(Game.day)
	_c("the next dawn ships nothing more (%d left, +%dc)" % [Game.sweaters.size(), Game.coins - c1], Game.sweaters.size() == 2)
	# put everything back
	while Game.sweaters.size() > 0:
		Game.remove_sweater(0)
	for h in saved:
		Game.add_sweater(int(h.get("stars", 1)), str(h.get("design", "")), str(h.get("tier", "common")))
		Game.sweater_fibres[Game.sweater_fibres.size() - 1] = str(h.get("fibre", ""))
	Game.worn_design = worn_was
	Game.worn_quality = wq_was
	Game.coins = coins_was
	if flag_was == null:
		Game.flags.erase("auto_ship")
	else:
		Game.flags["auto_ship"] = flag_was
	if pc != null:
		m.furniture.erase(pc)
		pc.queue_free()
