class_name CatchLimitCheck
extends RefCounted

const Coach = preload("res://scripts/coach.gd")
## The daily catch limit (wildlife.gd catch_limit(), Alex 2026-12-02), run at the end of --only=empire:
## three rabbits give in on one day in Act 1 (each penned to make room in the herd), a fourth barked at
## only bolts, its meter saying "Enough for today: 3 of 3 caught" and the coach saying so; the next
## morning another gives in; Act 2's limit is higher; a save keeps the count. Saves 60_catch_limit.png.
## Leaves the game as it found it.


func run(m: Node) -> void:
	var wl = m.wildlife
	var keep := {"day": Game.day, "act": Game.act, "sheep": Game.sheep_count, "penned": Game.flag("penned", []), "catches": Game.flag("catches", {})}
	Game.act = 1
	Game.flags.erase("penned")
	Game.flags.erase("wild_gone")
	Game.flags.erase("catches")
	Game.sheep_count = 0
	wl.build()
	await m._wait(0.5)
	var rabbits: Array = wl.animals.filter(func(a): return a.species == "rabbit" and not a.penned)
	var lim: int = wl.catch_limit()
	if rabbits.size() < 5 or wl.pens().is_empty():
		m._check("catch limit: five rabbits and a pen to try it with (%d, %d pens)" % [rabbits.size(), wl.pens().size()], false)
		_restore(m, keep)
		return
	m.toggle_dog(true)
	var field := Vector3(-6.0, 0, 22.0)
	m.player.position = field + Vector3(0, 0, 9.0)
	m.dog.position = field
	m.dog.path = []
	m.cam_target = field
	var caught := 0
	for i in 3:
		var r = rabbits[i]
		r.position = field + Vector3(2.0, 0, 0)
		r.hold(5.0)
		for k in 20:
			if r.caught:
				break
			wl.barked(m.dog.position, 5.0)
		if r.caught:
			caught += 1
			wl.pen_it(r) # in the pen: room again in his herd of two
	Game.sheep_count = 0
	var fourth = rabbits[3]
	fourth.position = field + Vector3(2.0, 0, 0)
	fourth.hold(5.0)
	for k in 20:
		wl.barked(m.dog.position, 5.0)
	await m._wait(0.1)
	var fm = fourth.get_node_or_null("Fright/Word")
	var word: String = (fm as Label3D).text if fm else ""
	var why: String = wl.round_up_problem(fourth)
	var step: Array = Coach.next_step(m)
	m.cam_target = fourth.position
	await m._shot("60_catch_limit.png")
	m._check("Act 1 allows %d catches a day: %d gave in (count %d), a fourth only bolts (caught %s, fright %.2f), its meter says '%s', round_up_problem '%s', the coach says '%s'" % [lim, caught, wl.caught_today(), fourth.caught, fourth.fright, word, why, step[1] if step.size() > 1 else ""],
		lim == 3 and caught == 3 and wl.caught_today() == 3 and not fourth.caught and word == "Enough for today: 3 of 3 caught" and why.contains("3 of 3") and (step.is_empty() or str(step[0]) != "catch"))
	# a save keeps it
	var saved: Dictionary = JSON.parse_string(JSON.stringify(Game.flags["catches"]))
	Game.flags["catches"] = saved
	var kept: bool = wl.caught_today() == 3
	# the next morning another gives in
	Game.day += 1
	for k in 20:
		if fourth.caught:
			break
		wl.barked(m.dog.position, 5.0)
	m._check("the count survives a save (%s), and the next morning starts again: the fourth gives in (%s, %d today)" % [kept, fourth.caught, wl.caught_today()],
		kept and fourth.caught and wl.caught_today() == 1)
	Game.act = 2
	var lim2: int = wl.catch_limit()
	m._check("Act 2's limit is higher (%d against %d)" % [lim2, lim], lim2 > lim)
	_restore(m, keep)


func _restore(m: Node, keep: Dictionary) -> void:
	m.toggle_dog(false)
	wl_clear(m)
	Game.day = keep["day"]
	Game.act = keep["act"]
	Game.sheep_count = keep["sheep"]
	Game.flags["penned"] = keep["penned"]
	Game.flags["catches"] = keep["catches"]


func wl_clear(m: Node) -> void:
	if m.wildlife.has_method("clear"):
		m.wildlife.clear()
