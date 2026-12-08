extends RefCounted
## --only=wiring (2026-12-08): the lead's own edits to shared files, run with the modules ON, which no
## module's check does: reputation lifting buyers' offers and the town's commission, real townsfolk's
## menus through main.extra_rows with every module registered, and announcements queueing.

const Reputation = preload("res://scripts/reputation.gd")
const Quests = preload("res://scripts/quests.gd")
const Saga2 = preload("res://scripts/saga2.gd")
const Saga3 = preload("res://scripts/saga3.gd")
const Finale = preload("res://scripts/finale.gd")


func run(m) -> void:
	var flags0: Dictionary = Game.flags.duplicate(true)
	var act0: int = Game.act
	Game.flags["act1_done"] = true
	# --- reputation's lift
	Reputation.on = false
	var off: int = m.sale.reserve("steve", 3)
	var lift_off: float = m.towngrowth._rep_lift(m.player)
	Reputation.on = true
	var low: int = m.sale.reserve("steve", 3)
	var lift_low: float = m.towngrowth._rep_lift(m.player)
	for i in 40:
		Game.flags["deed_wiring_%d" % i] = true
	m.reputation.add("wiring", 200.0)
	Game.flags["hamlets"] = {"a": 1, "b": 1, "c": 1, "d": 1}
	var mult: float = m.reputation.mult()
	var high: int = m.sale.reserve("steve", 3)
	var lift_high: float = m.towngrowth._rep_lift(m.player)
	print("WIRING reputation level %d, mult %.2f: Steve's top price off %d, sleepy %d, raised %d; commission lift %.2f / %.2f / %.2f" % [m.reputation.level(), mult, off, low, high, lift_off, lift_low, lift_high])
	m._check("with the meter off or the town still sleepy nobody pays less and the commission is as it was (%d, %d; %.2f, %.2f)" % [off, low, lift_off, lift_low],
		low == off and is_equal_approx(lift_off, 1.0) and is_equal_approx(lift_low, 1.0))
	m._check("a town people talk about (mult %.2f) pays more for a sweater (%d > %d) and a bigger commission (%.2f)" % [mult, high, off, lift_high],
		mult > 1.0 and high > off and lift_high > 1.0 and lift_high <= 1.3)
	# --- real townsfolk's and villagers' menus with every module on
	Quests.on = true
	Saga2.on = true
	Saga3.on = true
	Finale.on = true
	var rows := 0
	var bad: Array = []
	for act in [1, 2, 3, 4]:
		Game.act = act
		await m._wait(0.7) # the modules' own ticks set their gates for this act
		m.townsfolk.build()
		await m._wait(0.3)
		for p in m.townsfolk.people:
			var acts: Array = m.townsfolk.actions(p)
			rows += acts.size()
			for a in acts:
				if not (a is Dictionary and a.has("id") and a.has("label")):
					bad.append("%s act %d: %s" % [p.vid, act, str(a)])
		m.townsfolk.clear()
		for v in m.villagers:
			var va: Array = m._villager_actions(v)
			rows += va.size()
			for a in va:
				if not (a is Dictionary and a.has("id") and a.has("label")):
					bad.append("%s act %d: %s" % [v.vid, act, str(a)])
		var objs: Array = m.objectives.build_list()
		rows += objs.size()
	m._check("every townsperson's and villager's menu builds in each act with all the modules on (%d rows and objectives, malformed %s)" % [rows, str(bad.slice(0, 3))], rows > 40 and bad.is_empty())
	# --- announcements queue, feedback doesn't
	m.hud.toast_queue_on = true
	m.hud.show_toast("first")
	m.hud.announce("second")
	m.hud.announce("third")
	var held: bool = m.hud.toast_label.text == "first" and m.hud._toast_queue.size() == 2
	m.hud.show_toast("feedback")
	var at_once: bool = m.hud.toast_label.text == "feedback"
	await m._wait(2.6)
	var then_second: bool = m.hud.toast_label.text == "second"
	await m._wait(2.6)
	var then_third: bool = m.hud.toast_label.text == "third" and m.hud._toast_queue.is_empty()
	m.hud.toast_queue_on = false
	m._check("an announcement waits behind a toast being read (%s), feedback shows at once (%s), then each announcement in turn (%s, %s)" % [held, at_once, then_second, then_third],
		held and at_once and then_second and then_third)
	# --- as found
	Reputation.on = false
	Quests.on = false
	Saga2.on = false
	Saga3.on = false
	Finale.on = false
	Game.act = act0
	Game.flags = flags0
