extends RefCounted
## --only=spirit: the Spirit of Winter and his questline (scripts/winter_spirit.gd, data/winter_spirit.json,
## data/scenes/winter.scene, 2026-12-01). Rimefall's keeper is the Spirit in Alex's Hyper3D model, with every
## loop and real eyes, seated on his throne (assets/props/winter_throne.glb) facing its way; Act 1's snow
## starts nothing; Act 2's first storm sets winter_storm_seen and the town (Wren, Rosa, Giorgio) has the
## scene to ask her; asked, he wants Thistle's cauldron; a click on it in Hexwood takes it (the pot gone from
## the Hollow); handed over, the storms ease (fewer snow days in data/weather.json's eased chance) and the
## cauldron stands by his throne; Thistle's curse takes a fifth of every sweater payment (EmpireGoals.took,
## through a real face-to-face sale) and pauses her errands; Nora pays in instalments and then the rest,
## the curse lifts, Thistle has a pot again and sets errands again; every step on the Objectives list.
## Saves 94_spirit_throne.png, 94_spirit_close.png, 94_spirit_lap.png, 94_spirit_lap_2.png, 94_spirit_lap_side.png,
## 94_spirit_hollow_empty.png and 94_spirit_cauldron.png.
## Leaves the flags, her things, coins, the act, the clock and where she stood as it found them.

const Hamlets = preload("res://scripts/hamlets.gd")
const WinterSpirit = preload("res://scripts/winter_spirit.gd")
const Weather = preload("res://scripts/weather.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")
const Story = preload("res://scripts/story.gd")

var m: Node


func _ids(k) -> Array:
	return k.ke_actions().map(func(r): return str(r["id"]))


func _listed(prefix: String) -> bool:
	for it in m.objectives.build_list():
		if str(it["id"]).begins_with(prefix):
			return true
	return false


func _snow_days(n: int) -> int:
	var c := 0
	for d in range(1, n + 1):
		if not Weather.spells(d, "Winter").is_empty():
			c += 1
	return c


func run(main: Node) -> void:
	m = main
	var hm = m.hamlets
	var keep := {"flags": Game.flags.duplicate(true), "inv": Game.inv.duplicate(true), "day": Game.day, "hour": Game.hour,
		"clock": Game.time_running, "pos": m.player.position, "coins": Game.coins, "act": Game.act,
		"sweaters": Game.sweaters.duplicate(true), "designs": Game.sweater_designs.duplicate(true), "fibres": Game.sweater_fibres.duplicate(true)}
	Game.time_running = false
	Game.hour = 11.0
	m.hud.hide_dialogue()
	m.hud.tip_panel.visible = false
	for f in ["winter_quest", "winter_eased", "witch_curse", "winter_storm_seen", "winter_asked", "witch", "potion_until"]:
		Game.flags.erase(f)
	Game.flags["act1_done"] = true
	Hamlets.on = true
	WinterSpirit.on = true
	hm.apply()
	var sp: WinterSpirit = hm.spirit
	var ws = sp.keeper() if sp else null
	m._check("Rimefall's keeper is the Spirit of Winter (%s), Bramwell gone" % (ws.display_name() if ws else "none"),
		ws != null and ws.display_name() == "The Spirit of Winter" and hm.keepers.filter(func(k): return str(k.vid) == "hm_bramwell").is_empty())
	if ws == null:
		return
	# --- his model, his throne
	var body = ws.body
	var loops: Array = Array(body.anim.get_animation_list()) if body and body.anim else []
	var want_loops := ["Idle", "Walk", "Talk", "SitIdle", "Work"]
	m._check("he plays in his own model (%s), every loop (%s), real eyes (%s)" % [str(body.model_path) if body else "none", str(loops), str(body != null and body.face != null)],
		body != null and str(body.model_path).contains("winter_hyper_eyes") and want_loops.all(func(l): return loops.has(l)) and body.face != null)
	var th: Node3D = sp.throne()
	var seat: Vector3 = th.global_transform * Hamlets.THRONE_SEAT if th else Vector3.ZERO
	m._check("his throne stands in Rimefall (%s) and he sits on it: SitIdle, %.2f m up, %.2f m from its seat, facing its way (%.0f against %.0f deg)" % [
			str(th != null and th.get_child_count() > 0), ws.position.y, ws.position.distance_to(seat), rad_to_deg(ws.rotation.y), rad_to_deg(th.global_rotation.y) if th else 0.0],
		th != null and th.get_child_count() > 0 and ws.anim_override == "SitIdle" and absf(ws.position.y - 0.54) < 0.05 and ws.position.distance_to(seat) < 0.05 and absf(ws.rotation.y - th.global_rotation.y) < 0.05)
	var front: Vector3 = th.global_transform * Vector3(0, 0, 1.3)
	front.y = 0.0
	m._check("the throne is solid on the walking grid and the ground in front of it is open", not m._walkable(m._cell(th.global_position)) and m._walkable(m._cell(front)))
	m.player.position = m._open_near(front + Vector3(0, 0, 0.6), 3.0)
	m.cam_yaw = th.global_rotation.y + deg_to_rad(20.0) # from in front of the throne
	m.cam_yaw_goal = m.cam_yaw
	m.cam_glide = {"pos": ws.position + Vector3(0, 0.9, 0), "dist": 6.5, "pitch": 12.0}
	await m._wait(2.0)
	await m._shot("94_spirit_throne.png")
	m.cam_glide = {"pos": ws.position + Vector3(0, 0.25, 0), "dist": 2.6, "pitch": 4.0}
	await m._wait(1.2)
	await m._shot("94_spirit_close.png")
	# his lap, knees and shins close up, a moment apart and from the side: his coat lies over his legs on the
	# throne, nothing torn (Alex, 2026-12-01: "glitching a lot especially his legs on the chair")
	var fwd := Vector3(sin(th.global_rotation.y), 0, cos(th.global_rotation.y))
	var knees: Vector3 = ws.position + fwd * 0.15 + Vector3(0, 0.05, 0)
	m.cam_glide = {"pos": knees - Vector3(0, 0.6, 0), "dist": 1.5, "pitch": 24.0}
	await m._wait(1.5)
	await m._shot("94_spirit_lap.png")
	await m._wait(1.7)
	await m._shot("94_spirit_lap_2.png")
	m.cam_yaw = th.global_rotation.y + deg_to_rad(70.0)
	m.cam_yaw_goal = m.cam_yaw
	await m._wait(1.0)
	await m._shot("94_spirit_lap_side.png")
	# --- Act 1's snow starts nothing; Act 2's first storm does
	Game.act = 1
	Game.flags["weather"] = "snow"
	await m._wait(1.3)
	m._check("snow in Act 1 starts nothing", not Game.flags.has("winter_storm_seen"))
	Game.act = 2
	await m._wait(1.3)
	m._check("Act 2's first storm: winter_storm_seen (day %s)" % str(Game.flag("winter_storm_seen")), Game.flags.has("winter_storm_seen"))
	Game.flags["weather"] = "clear"
	var asks := ["wren", "rosa", "giorgio"].filter(func(id): return Story.can_play("winter_ask_" + id)) # (Giorgio may have his seed gift waiting first: seeds.scene)
	m._check("the town asks: Wren, Rosa and Giorgio each have the scene (%s)" % str(asks), asks.size() == 3)
	m._check("nothing on his menu before the town asks (%s)" % str(_ids(ws)), not _ids(ws).has("spirit_ask"))
	Game.flags["winter_asked"] = true # what the scene sets
	await m._wait(1.3)
	m._check("asked: stage %s, the town's errand on the Objectives list, his row there" % WinterSpirit.stage(),
		WinterSpirit.stage() == "asked" and _listed("spirit:ask") and _ids(ws).has("spirit_ask"))
	m._check("the others don't ask again once one has", Story.find_trigger("talk", "rosa") != "winter_ask_rosa")
	# --- he wants the cauldron
	ws.ke_action("spirit_ask")
	m._check("he asks for Thistle's cauldron (stage %s), dialogue up" % WinterSpirit.stage(), WinterSpirit.stage() == "steal" and m.hud.dlg_panel.visible)
	m.hud.hide_dialogue()
	var spot = sp._hex_cauldron.get_node_or_null("CauldronSpot") if sp._hex_cauldron else null
	var o: Array = sp.objectives()
	m._check("the Objectives list points at Thistle's cauldron (%s)" % str(o.map(func(x): return x["text"])),
		spot != null and o.size() == 1 and str(o[0]["id"]) == "spirit:steal" and _listed("spirit:steal"))
	# --- taking it
	var take_rows: Array = spot.ke_actions().map(func(r): return str(r["id"])) if spot else []
	spot.ke_action("spirit_take")
	var pot_gone := true
	for c in sp._hex_cauldron.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).visible:
			pot_gone = false
	m._check("a click on it takes it (%s; stage %s), the pot gone from the Hollow" % [str(take_rows), WinterSpirit.stage()],
		take_rows.has("spirit_take") and WinterSpirit.stage() == "carrying" and pot_gone and spot.ke_actions().is_empty())
	m.cam_glide = {"pos": sp._hex_cauldron.global_position + Vector3(0, 0.8, 0), "dist": 7.0, "pitch": 22.0}
	await m._wait(1.5)
	await m._shot("94_spirit_hollow_empty.png")
	o = sp.objectives()
	m._check("now it points back at him", o.size() == 1 and str(o[0]["id"]) == "spirit:give" and (o[0]["target"] == ws or not hm.is_found("rimefall")))
	# --- handing it over: the storms ease, the curse starts
	var before := _snow_days(300)
	var coins0 := Game.coins
	ws.ke_action("spirit_give")
	m.hud.hide_dialogue()
	var after := _snow_days(300)
	m._check("handed over (stage %s): the storms ease, %d snowy winter days in 300 before and %d after" % [WinterSpirit.stage(), before, after],
		WinterSpirit.stage() == "done" and Game.flag("winter_eased") == true and after < before * 0.6)
	m._check("Thistle's curse is on: %dc owed, nothing taken from her yet" % WinterSpirit.owing(), WinterSpirit.cursed() and WinterSpirit.owing() == 5000 and Game.coins == coins0)
	var by_throne: Node3D = sp._by_throne
	m._check("the cauldron stands by his throne (%.1f m from him, shown %s)" % [by_throne.global_position.distance_to(ws.position) if by_throne else -1.0, str(by_throne.is_visible_in_tree()) if by_throne else "-"],
		by_throne != null and is_instance_valid(by_throne) and by_throne.get_child_count() > 0 and by_throne.is_visible_in_tree() and by_throne.global_position.distance_to(ws.position) < 3.0)
	m.cam_yaw = th.global_rotation.y + deg_to_rad(25.0) # in front, the cauldron in view
	m.cam_yaw_goal = m.cam_yaw
	m.cam_glide = {"pos": (ws.position + (by_throne.global_position if by_throne else ws.position)) * 0.5 + Vector3(0, 0.6, 0), "dist": 5.5, "pitch": 14.0}
	m.hud.hide_dialogue()
	await m._wait(3.0)
	await m._shot("94_spirit_cauldron.png")
	# --- the curse: a fifth of every sweater payment
	var steve = m._villager("steve")
	Game.coins = 1000
	Game.add_sweater(1, "")
	var day_face := int(EmpireGoals.ledger().get("today", {}).get("face", 0))
	var sold: bool = m.sell_sweater_to(steve, Game.sweaters.size() - 1, 100, "face")
	var day_face2 := int(EmpireGoals.ledger().get("today", {}).get("face", 0))
	m._check("cursed, a 100c sale to Steve pays 80c (coins %d, ledger +%d, curse took %d)" % [Game.coins, day_face2 - day_face, int(WinterSpirit.curse().get("taken", 0))],
		sold and Game.coins == 1080 and day_face2 - day_face == 80 and int(WinterSpirit.curse().get("taken", 0)) == 20)
	Game.coins = 1000
	Game.coins += 300
	EmpireGoals.took("store", 300)
	m._check("and an online order's 300c pays 240c (coins %d)" % Game.coins, Game.coins == 1240)
	# --- Thistle while she curses
	var thistle = sp.witch_keeper()
	var w = hm.witch
	var trows := _ids(thistle)
	m._check("Thistle sets no errands while she curses (%s; she says: %s)" % [str(trows), w.why_not()],
		not trows.has("witch_ask") and trows.has("curse_pay_250") and trows.has("curse_pay_1000") and trows.has("curse_pay_all") and w.why_not() != "" and w.objective().is_empty())
	thistle.ke_action("talk")
	m._check("talked to, she's angry about her pot", m.hud.dlg_panel.visible)
	m.hud.hide_dialogue()
	o = sp.objectives()
	m._check("the Objectives list has the curse to pay off, pointing at her (%s)" % str(o.map(func(x): return x["text"])),
		o.size() == 1 and str(o[0]["id"]) == "spirit:curse" and _listed("spirit:curse"))
	# --- paying it off
	Game.coins = 1240
	thistle.ke_action("curse_pay_250")
	m.hud.hide_dialogue()
	m._check("250c paid: %dc owed, %dc left in her purse" % [WinterSpirit.owing(), Game.coins], WinterSpirit.owing() == 4750 and Game.coins == 990 and WinterSpirit.cursed())
	var all_row: Array = thistle.ke_actions().filter(func(r): return str(r["id"]) == "curse_pay_all")
	m._check("the rest greyed while she's short", all_row.size() == 1 and all_row[0]["enabled"] == false)
	Game.coins = 6000
	thistle.ke_action("curse_pay_all")
	m.hud.hide_dialogue()
	var pot_back := false
	for c in sp._hex_cauldron.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).visible:
			pot_back = true
	m._check("the rest paid: the curse lifted (%dc left), Thistle has a pot again" % Game.coins, not WinterSpirit.cursed() and Game.coins == 1250 and pot_back)
	Game.add_sweater(1, "")
	var c0 := Game.coins
	m.sell_sweater_to(m._villager("barbara"), Game.sweaters.size() - 1, 100, "face")
	m._check("sales pay in full again (%d)" % (Game.coins - c0), Game.coins - c0 == 100)
	m._check("and she sets errands again (%s)" % str(_ids(thistle)), _ids(thistle).has("witch_ask") and not _listed("spirit:"))
	m.hud.hide_dialogue()
	# --- as it was
	Game.flags = keep["flags"]
	Game.inv = keep["inv"]
	Game.day = keep["day"]
	Game.hour = keep["hour"]
	Game.time_running = keep["clock"]
	Game.coins = keep["coins"]
	Game.act = keep["act"]
	Game.sweaters = keep["sweaters"]
	Game.sweater_designs = keep["designs"]
	Game.sweater_fibres = keep["fibres"]
	m.player.position = keep["pos"]
	m.cam_glide = {}
	sp.refresh()
	Hamlets.on = false
	WinterSpirit.on = false
	hm.apply()
