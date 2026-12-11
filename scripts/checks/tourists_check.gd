extends RefCounted
## --only=tourists: the four tourists (scripts/tourists.gd, data/tourists.json, data/scenes/tourists.scene,
## townsfolk.gd's from_flag, unless_flag and own lines, house_sale.gd's wait for Marcus).
## Builds the townsfolk for itself and clears them after. Saves 99_tourists_arrival.png.

const Town = preload("res://scripts/town.gd")
const Story = preload("res://scripts/story.gd")
const Sweaters = preload("res://scripts/sweaters.gd")
const HouseSale = preload("res://scripts/house_sale.gd")

var m: Node


func _c(label: String, ok: bool) -> void:
	m._check("tourists: " + label, ok)


func _out(id: String) -> bool:
	var p = m.townsfolk.find("tf_" + id)
	return p != null and m.townsfolk.should_be_out(p)


func run(main_node: Node) -> void:
	m = main_node
	var tr = m.tourists
	var keep: Dictionary = Game.flags.duplicate(true)
	var keep_day: int = Game.day
	var keep_hour: float = Game.hour
	var keep_act: int = Game.act
	var keep_coins: int = Game.coins
	var keep_pos: Vector3 = m.player.position
	var keep_sw: Array = Game.sweaters.duplicate()
	_c("the module is on for this check", bool(m.module_on.get("tourists", false)) and tr != null)
	if tr == null:
		return
	m.hud.hide_dialogue()
	m.townsfolk.build()
	var tf = m.townsfolk
	for id in ["tourist_theo", "tourist_hank", "tourist_dev", "tourist_marcus", "tourists_n", "tourists_st", "marcus_task", "marcus_house_owned", "first_snow_done", "town_rundown", "revival_three"]:
		Game.flags.erase(id)
	Game.set_flag("act1_done")
	Game.act = 2
	Game.day = 40
	Game.hour = 11.0
	m.player.position = Vector3(Town.TOWN_ARRIVE)
	tf._last_now = -1.0
	tr.st()["judged"] = 1
	await m._wait(1.0)
	# none of the four about before
	var before := ["theo", "hank", "dev", "marcus"].filter(func(i): return _out(i) or tf.find("tf_" + i).visible)
	var others_ok := ["lily", "jake", "pip"].any(func(i): return tf.find("tf_" + i) != null)
	_c("none of the four is about before they arrive (%s), the others still are" % str(before), before.is_empty() and others_ok and tf.people.size() == 7)
	_c("no flags and nobody wants a sweater yet", tr.count() == 0 and not Game.flags.has("tourists_n") and not Game.flags.has("tf_want_tf_theo"))

	# arrivals, in order, on their days
	await m._wait(0.8)
	var open_day: int = int(tr.st()["open_day"])
	_c("the first snow being done (or Act 2 with that module off) opens it on day %d" % open_day, open_day == 40)
	_c("nobody on the day it opens (first_delay 1)", tr.count() == 0)
	Game.day = 41
	Game.hour = 11.0
	await m._wait(0.9)
	_c("Theo, the skater, arrives first (flags %s, n %s)" % [str(Game.flag("tourist_theo")), str(Game.flags.get("tourists_n"))], Game.flag("tourist_theo") == true and Game.flag("tourist_hank") != true and int(Game.flags.get("tourists_n", 0)) == 1)
	_c("the toast names him", str(m.hud.toast_label.text).contains("Theo") if m.hud.get("toast_label") != null else true)
	Game.hour = 11.0
	tf._last_now = tf.now_h()
	tf.place_all()
	await m._wait(1.5)
	var theo = tf.find("tf_theo")
	_c("Theo is out in town now (state %s)" % str(theo.state), _out("theo") and theo.visible)
	_c("he wants a sweater today: the red pin's flag, wants() true", int(Game.flag("tf_want_tf_theo", -1)) == 41 and tf.wants(theo))
	Game.day = 42
	Game.hour = 11.0
	await m._wait(0.9)
	_c("no one the next day (one every two days)", Game.flag("tourist_hank") != true)
	_c("his want carries over to the new day", int(Game.flag("tf_want_tf_theo", -1)) == 42)
	Game.day = 43
	Game.hour = 11.0
	await m._wait(0.9)
	_c("Hank arrives two days on", Game.flag("tourist_hank") == true and Game.flag("tourist_dev") != true)
	Game.hour = 20.0
	Game.day = 45
	await m._wait(0.9)
	_c("nothing arrives after hours (20:00)", Game.flag("tourist_dev") != true)
	Game.hour = 12.0
	await m._wait(0.9)
	_c("Dev arrives on his day", Game.flag("tourist_dev") == true and Game.flag("tourist_marcus") != true)
	Game.day = 47
	Game.hour = 12.0
	await m._wait(0.9)
	_c("Marcus arrives last, tourists_n is 4", Game.flag("tourist_marcus") == true and int(Game.flags.get("tourists_n", 0)) == 4 and tr.next_id() == "")

	# the picture: Theo walking in
	Game.hour = 12.0
	tf._last_now = tf.now_h()
	tf.place_all()
	m._set_cam_lock(false)
	var hank = tf.find("tf_hank")
	if hank != null and hank.visible:
		m.player.position = hank.position + Vector3(0, 0, 3.0)
		m.cam_target = hank.position
		m.cam_dist = 9.0
	await m._wait(0.8)
	await m._shot("99_tourists_arrival.png")

	# the scene on first talk
	Game.flags.erase("seen_tourist_theo")
	tf.action(theo, "talk")
	await m._wait(0.5)
	var playing: bool = m.story.is_playing()
	_c("the first word with Theo plays his scene (%s)" % str(m.story.playing), playing and str(m.story.playing) == "tourist_theo")
	var guard := 0
	while m.story.is_playing() and guard < 40:
		m.hud.story_next.emit()
		await m._wait(0.15)
		guard += 1
	m.hud.hide_dialogue()
	_c("it ends, is seen once, and sets tourist_met_theo", not m.story.is_playing() and Game.flag("seen_tourist_theo") == true and Game.flag("tourist_met_theo") == true)
	tf.action(theo, "talk")
	await m._wait(0.3)
	_c("the second talk is the usual one (no scene)", not m.story.is_playing())
	m.hud.hide_dialogue()

	# the lines: run-down, grateful, tourist
	var lily = tf.find("tf_lily")
	Game.flags.erase("town_rundown")
	Game.flags.erase("revival_three")
	var plain := []
	for _i in 12:
		plain.append(tf.line_for(lily))
	Game.set_flag("town_rundown")
	var sad := []
	for _i in 12:
		sad.append(tf.line_for(lily))
	var sad_ok: bool = sad.any(func(t): return str(t).contains("Mum says the town was pretty once") or str(t).contains("The beach was the best") or str(t).contains("since the cold") or str(t).contains("full every summer"))
	var plain_sad: bool = plain.any(func(t): return str(t).contains("Mum says the town was pretty once") or str(t).contains("The beach was the best") or str(t).contains("since the cold"))
	_c("while town_rundown the folk are sad about the town (and not before)", sad_ok and not plain_sad)
	Game.set_flag("revival_three")
	var happy := []
	for _i in 12:
		happy.append(tf.line_for(lily))
	var still_sad: bool = happy.any(func(t): return str(t).contains("The beach was the best") or str(t).contains("since the cold") or str(t).contains("Mum says the town was pretty once"))
	var grateful: bool = happy.any(func(t): return str(t).contains("starting to feel like itself") or str(t).contains("nearly like the old summers") or str(t).contains("lights in the windows"))
	_c("once revival_three the sad lines stop (unless_flag) and grateful ones come", not still_sad and grateful)
	Game.flags.erase("town_rundown")
	Game.flags.erase("revival_three")
	var theo_lines := []
	for _i in 6:
		theo_lines.append(tf.line_for(theo))
	_c("Theo's own lines: cold before a sweater (%s)" % str(theo_lines[0]), theo_lines.all(func(t): return str(t).contains("hoodie") or str(t).contains("sweater") or str(t).contains("cold") or str(t).contains("board")))

	# buying a sweater from one ends the want
	while not Game.sweaters.is_empty():
		Game.remove_sweater(0)
	Game.inv["sweater"] = 0
	var design: String = Sweaters.design_for("common", 3)
	Game.add_sweater(3, design, "common")
	Game.set_flag("tf_want_tf_hank", Game.day)
	_c("Hank wants one (pin up) while she has one", tf.wants(hank) and not tr.dressed("hank"))
	var coins0 := Game.coins
	var sold: bool = m.sell_sweater_to(hank, 0, 80)
	m.hud.hide_dialogue()
	_c("selling Hank a sweater: paid, he has one of hers", sold and Game.coins == coins0 + 80 and tr.dressed("hank"))
	_c("it ends the want today (wants() false)", not tf.wants(hank))
	Game.day += 1
	Game.hour = 11.0
	await m._wait(1.0)
	_c("and it stays ended: no want flag the next day for Hank, still for Theo", int(Game.flag("tf_want_tf_hank", -1)) != Game.day and int(Game.flag("tf_want_tf_theo", -1)) == Game.day)
	var hl: Array = []
	for _i in 6:
		hl.append(tf.line_for(hank))
	_c("a dressed Hank talks cosy (%s)" % str(hl[0]), hl.all(func(t): return str(t).contains("cosy") or str(t).contains("warm") or str(t).contains("sweater") or str(t).contains("campfire")))
	var objs: Array = tr.objectives()
	_c("the Objectives side lines list the cold three, not Hank (%d)" % objs.size(), objs.size() == 3 and not objs.any(func(o): return str(o["id"]) == "tourist_hank"))

	# Marcus's rows wait for him
	var marcus = tf.find("tf_marcus")
	var ids := func() -> Array: return tf.actions(marcus).map(func(a): return str(a["id"]))
	_c("Marcus has arrived: his favour row is there", ids.call().has("mh_ask"))
	Game.flags.erase("tourist_marcus")
	_c("without tourist_marcus his favour waits (no mh_ rows)", not ids.call().any(func(i): return str(i).begins_with("mh_")) and not m.house_sale.wants_sweater(marcus))
	Game.set_flag("tourist_marcus")
	tf.action(marcus, "mh_ask")
	var said := ""
	if m.hud.get("dialogue_label") != null:
		said = str(m.hud.dialogue_label.text)
	m.hud.hide_dialogue()
	_c("asked: task 'asked' and the red pin; the holiday-home lore%s" % (" (" + said.left(40) + ")" if said != "" else ""), HouseSale.task() == "asked" and m.house_sale.wants_sweater(marcus) and (said == "" or said.contains("holiday home")))
	Game.flags.erase("marcus_task")

	# old saves
	for id in ["tourist_theo", "tourist_hank", "tourist_dev", "tourist_marcus", "tourists_n", "tourists_st", "marcus_task", "marcus_house_owned"]:
		Game.flags.erase(id)
	Game.act = 3
	var s: Dictionary = tr.st()
	tr._seen_secs = 0.0
	await m._wait(2.4)
	_c("an Act 3 save finds all four already here", tr.count() == 4 and int(Game.flags.get("tourists_n", 0)) == 4 and int(tr.st()["judged"]) == 1)
	for id in ["tourist_theo", "tourist_hank", "tourist_dev", "tourist_marcus", "tourists_n", "tourists_st"]:
		Game.flags.erase(id)
	Game.act = 2
	Game.set_flag("marcus_house_owned")
	tr._seen_secs = 0.0
	await m._wait(2.4)
	_c("a save that owns Marcus's house has him already (and only him)", Game.flag("tourist_marcus") == true and Game.flag("tourist_theo") != true)
	Game.flags.erase("marcus_house_owned")
	for id in ["tourist_marcus", "tourists_n", "tourists_st"]:
		Game.flags.erase(id)
	Game.set_flag("first_snow_done")
	tr._seen_secs = 0.0
	await m._wait(2.4)
	_c("an Act 2 save with first_snow_done marked finds all four here", tr.count() == 4)
	Game.flags.erase("first_snow_done")

	# a JSON round trip
	var js: String = JSON.stringify(Game.flags)
	var back: Variant = JSON.parse_string(js)
	_c("the flags survive a JSON round trip", back is Dictionary and (back as Dictionary).get("tourist_marcus") == true and int((back as Dictionary).get("tourists_n", 0)) == 4 and int(((back as Dictionary).get("tourists_st", {}) as Dictionary).get("judged", 0)) == 1)
	var d: Dictionary = (back as Dictionary).get("tourists_st", {}) as Dictionary
	var before_shift := int(tr.st().get("last_day", 0))
	tr.st()["last_day"] = 50
	tr.shift_days(28)
	_c("the act skip moves the schedule on", int(tr.st()["last_day"]) == 78 and before_shift >= 0 and d.has("open_day"))

	# restore
	tf.clear()
	Game.flags = keep
	Game.day = keep_day
	Game.hour = keep_hour
	Game.act = keep_act
	Game.coins = keep_coins
	Game.sweaters = keep_sw
	m.player.position = keep_pos
