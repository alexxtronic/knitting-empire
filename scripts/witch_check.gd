extends RefCounted
## --only=witch: Hexwood's witch (scripts/witch.gd, data/witch.json, 2026-12-01). Thistle, the
## hamlet's keeper, stands in Alex's Hyper3D witch model with real eyes, every loop and her gems
## glowing; no errand before Act 1 is done; asking sets the first (a pastry from Giorgio), the
## Objectives list points at Giorgio while Nora is short and at her once she has one; handing it over
## gives the potion for the bag; no new errand while she carries it; drinking it fills all six needs
## and keeps them full as they drain; a second won't go down on top; seven days on it wears off; the
## next errand waits for the rest days, then it's the wool. Saves 92_witch.png and 92_witch_hollow.png.
## Leaves the flags, her things, the clock, her needs and where she stood as it found them.

const Hamlets = preload("res://scripts/hamlets.gd")
const Witch = preload("res://scripts/witch.gd")

var m: Node


func run(main: Node) -> void:
	m = main
	var hm = m.hamlets
	var keep := {"flags": Game.flags.duplicate(true), "inv": Game.inv.duplicate(true), "day": Game.day, "hour": Game.hour,
		"clock": Game.time_running, "pos": m.player.position, "needs": Game.NEEDS.map(func(n): return float(Game.get(n)))}
	Game.time_running = false
	Game.hour = 11.0
	m.hud.hide_dialogue()
	m.hud.tip_panel.visible = false
	Game.flags.erase("witch")
	Game.flags.erase("potion_until")
	Game.take_item(Witch.POTION, Game.count(Witch.POTION))
	Hamlets.on = true
	hm.apply()
	var w: Witch = hm.witch
	var th = null
	for k in hm.keepers:
		if hm.is_witch(k):
			th = k
	m._check("Hexwood's keeper is the witch (%s) with her errands (%d)" % [th.display_name() if th else "none", w.errands().size() if w else 0],
		th != null and w != null and w.errands().size() >= 3 and th.hamlet_id == "hexwood")
	if th == null or w == null:
		return
	# --- her model
	var body = th.body
	var loops: Array = []
	var eyes := false
	var glow := false
	if body and body.anim:
		loops = Array(body.anim.get_animation_list())
	if body:
		for mi in body.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			for si in (m3.mesh.get_surface_count() if m3.mesh else 0):
				var mat := m3.get_surface_override_material(si) as StandardMaterial3D
				if mat and mat.emission_enabled and mat.emission_texture != null:
					glow = true
	eyes = body != null and body.face != null
	var want_loops := ["Idle", "Walk", "Talk", "SitIdle", "Work"]
	m._check("she plays in her own model (%s), every loop (%s), real eyes (%s), her gems glowing (%s), at 0.9" % [str(body.model_path) if body else "none", str(loops), str(eyes), str(glow)],
		body != null and want_loops.all(func(l): return loops.has(l)) and eyes and glow and absf(th._model.scale.x - 0.9) < 0.01)
	# --- no errand in Act 1
	var act1: Variant = Game.flags.get("act1_done")
	Game.flags.erase("act1_done")
	var ids: Array = th.ke_actions().map(func(r): return str(r["id"]))
	m._check("no errand before Act 1 is done (%s)" % str(ids), not ids.has("witch_ask") and not ids.has("witch_give"))
	Game.flags["act1_done"] = true
	# --- the first errand
	m.player.position = m._open_near(th.position + Vector3(0, 0, 2.2), 3.0)
	m.cam_glide = {"pos": th.position + Vector3(0, 1.3, 0), "dist": 3.0, "pitch": 6.0}
	await m._wait(1.2)
	ids = th.ke_actions().map(func(r): return str(r["id"]))
	m._check("after Act 1 she'll ask (%s)" % str(ids), ids.has("witch_ask"))
	th.ke_action("witch_ask")
	var e := w.current()
	var give: Array = th.ke_actions().filter(func(r): return str(r["id"]) == "witch_give")
	m._check("asked, she wants a pastry from Giorgio (%s), the row greyed with none in the bag" % str(e.get("id", "")),
		str(e.get("id", "")) == "pastry" and give.size() == 1 and give[0]["enabled"] == false and m.hud.dlg_panel.visible)
	await m._shot("92_witch.png")
	m.hud.hide_dialogue()
	var o: Dictionary = w.objective()
	var giorgio = m._villager("giorgio")
	m._check("the Objectives side quest points at Giorgio while she's short (%s)" % str(o.get("text", "")), not o.is_empty() and o["target"] == giorgio and giorgio != null)
	var listed := false
	for it in m.objectives.build_list():
		listed = listed or str(it["id"]).begins_with("witch:")
	m._check("and it's on the Objectives list", listed)
	Game.take_item("pastry", Game.count("pastry"))
	var accepts: Array = w.accepted(e)
	m._check("any of Giorgio's goods does for her pastry (%s)" % str(accepts), accepts.has("pastry") and m.bakery_goods().keys().all(func(k): return accepts.has(str(k))))
	Game.add_item("cinnamon_roll") # a cinnamon roll from Heart Bakery, no plain pastry (Alex's play-test: it said "you have 0")
	var give2: Array = th.ke_actions().filter(func(r): return str(r["id"]) == "witch_give")
	m._check("carrying only a cinnamon roll her row is live and names it (%s)" % (str(give2[0]["label"]) if give2.size() == 1 else "no row"),
		give2.size() == 1 and give2[0]["enabled"] == true and str(give2[0]["label"]).contains("cinnamon roll") and str(give2[0]["label"]).contains("you have 1"))
	await m._shot("92_witch_bakery_good.png")
	o = w.objective()
	m._check("with it in the bag the Objectives point at the witch", o.get("target") == th)
	th.ke_action("witch_give")
	m._check("handed over: a potion in the bag, the roll gone, the errand done (%d potion, %d roll, %d pastry)" % [Game.count(Witch.POTION), Game.count("cinnamon_roll"), Game.count("pastry")],
		Game.count(Witch.POTION) == 1 and Game.count("cinnamon_roll") == 0 and w.current().is_empty() and w.objective().is_empty())
	m.hud.hide_dialogue()
	ids = th.ke_actions().map(func(r): return str(r["id"]))
	m._check("no new errand while she carries it (%s)" % str(ids), not ids.has("witch_ask") and w.why_not() != "")
	# --- drinking it
	for n in Game.NEEDS:
		Game.set(n, 30.0)
	var drank: bool = m.eat_item(Witch.POTION)
	var full: bool = Game.NEEDS.all(func(n): return float(Game.get(n)) >= 99.9)
	m._check("drunk from her hand: every need full (%s), %.1f days on it" % [str(drank), Witch.days_left()],
		drank and full and Game.count(Witch.POTION) == 0 and absf(Witch.days_left() - 7.0) < 0.05)
	Game.energy = 20.0
	Game.fullness = 10.0
	await m._wait(0.3)
	m._check("drained, they fill again while it works (energy %.0f, food %.0f)" % [Game.energy, Game.fullness], Game.energy >= 99.9 and Game.fullness >= 99.9)
	Game.add_item(Witch.POTION)
	var second: bool = m.eat_item(Witch.POTION)
	m._check("a second won't go down on top of the first", not second and Game.count(Witch.POTION) == 1)
	Game.take_item(Witch.POTION)
	ids = th.ke_actions().map(func(r): return str(r["id"]))
	m._check("no new errand while it works (%s)" % str(ids), not ids.has("witch_ask"))
	# --- it wears off; the next waits for her rest
	Game.day += 7
	Game.hour = 11.5
	await m._wait(0.3)
	Game.energy = 50.0
	await m._wait(0.3)
	m._check("seven days on it has worn off (energy left at %.0f)" % Game.energy, not Witch.active() and Game.energy < 60.0)
	ids = th.ke_actions().map(func(r): return str(r["id"]))
	m._check("the cauldron rests: no errand yet a week on (%s)" % w.why_not(), not ids.has("witch_ask") and w.why_not() != "")
	Game.day += 3
	ids = th.ke_actions().map(func(r): return str(r["id"]))
	th.ke_action("witch_ask")
	m.hud.hide_dialogue()
	m._check("after her rest the next errand is the wool (%s)" % str(w.current().get("id", "")), ids.has("witch_ask") and str(w.current().get("id", "")) == "wool")
	# --- the Hollow
	var hex: Node3D = hm.node_of("hexwood")
	m.cam_glide = {"pos": hex.global_position + Vector3(0, 1.0, 2.0), "dist": 13.0, "pitch": 24.0}
	await m._wait(1.5)
	await m._shot("92_witch_hollow.png")
	# --- as it was
	Game.flags = keep["flags"]
	Game.inv = keep["inv"]
	Game.day = keep["day"]
	Game.hour = keep["hour"]
	Game.time_running = keep["clock"]
	for i in Game.NEEDS.size():
		Game.set(Game.NEEDS[i], keep["needs"][i])
	m.player.position = keep["pos"]
	m.cam_glide = {}
	Hamlets.on = false
	hm.apply()
