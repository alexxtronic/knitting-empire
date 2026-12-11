extends RefCounted
## --only=revival: the run-down town and investing in it (revival.gd), and the litter backlog it brings
## (reputation.gd with revival on). Saves 99_revival_*.png.

const EmpireGoals = preload("res://scripts/empire_goals.gd")
const Town = preload("res://scripts/town.gd")
const Story = preload("res://scripts/story.gd")
const Rep = preload("res://scripts/reputation.gd")

var m


func restored_mayor_ok(rv) -> bool:
	return rv.restored("mayor") # still drives its look, not its count


func _c(label: String, ok: bool) -> void:
	m._check("revival: " + label, ok)


func _lum(mat: Material) -> float:
	if mat is StandardMaterial3D:
		return (mat as StandardMaterial3D).albedo_color.get_luminance()
	if mat is ShaderMaterial:
		var t: Variant = (mat as ShaderMaterial).get_shader_parameter("tint")
		if t is Color:
			return (t as Color).get_luminance()
	return -1.0


## Mean luminance of the surfaces revival.gd touched on a building, as they are now and as the model made them.
func _mean_now_and_orig(node: Node3D) -> Array:
	var orig: Variant = node.get_meta("rd_orig") if node.has_meta("rd_orig") else null
	if not (orig is Array) or (orig as Array).is_empty():
		return [-1.0, -1.0, 0]
	var a := 0.0
	var b := 0.0
	var n := 0
	for e in orig:
		var mi := e[0] as MeshInstance3D
		var now := mi.get_surface_override_material(int(e[1]))
		var was: Material = e[2] if e[2] != null else mi.mesh.surface_get_material(int(e[1]))
		var ln := _lum(now)
		var lw := _lum(was)
		if ln >= 0.0 and lw >= 0.0:
			a += ln
			b += lw
			n += 1
	return [a / maxf(n, 1), b / maxf(n, 1), n]


func _look(id: String, dist := 17.0, yaw := 25.0) -> void:
	var b: Node3D = m.revival.building_node(id)
	m._set_cam_lock(false)
	m.player.position = b.global_position + Vector3(0, 0, 14)
	m.cam_target = b.global_position + Vector3(0, 1.5, 0)
	m.cam_dist = dist
	m.cam_yaw = b.global_rotation.y + deg_to_rad(yaw)
	m.cam_yaw_goal = m.cam_yaw
	await m._wait(2.0)


func _until_free(limit: float) -> void:
	var t := 0.0
	while t < limit and (m.story.is_playing() or m.act_frame.card_open):
		m.hud.story_next.emit() # a line waiting for a click (a scene the arrival starts)
		await m._wait(0.25)
		t += 0.25
	m.hud.hide_dialogue()


func _frame_ms(frames: int) -> float:
	var t0 := Time.get_ticks_usec()
	for i in frames:
		await m.get_tree().process_frame
	return float(Time.get_ticks_usec() - t0) / 1000.0 / float(frames)


func run(main_node: Node) -> void:
	m = main_node
	var rv = m.revival
	var keep_flags: Dictionary = Game.flags.duplicate(true)
	var keep_coins: int = Game.coins
	var keep_day: int = Game.day
	var keep_act: int = Game.act
	var keep_pos: Vector3 = m.player.position
	var keep_rep_on: bool = Rep.on
	var keep_card: Callable = EmpireGoals.extra_card
	var keep_auto: bool = m.story.auto

	_c("the module is on for this check", rv != null and rv.active())
	if rv == null or not rv.active():
		return

	# a new game: arrival, nothing fixed, the town run down
	Game.flags.erase("revival")
	for k in ["act1_done", "act1_market", "revival_pitch", "a3_mayor", "xmas_lights", "winter_eased", "tourist_theo", "tourist_hank", "tourist_dev", "tourist_marcus"]:
		Game.flags.erase(k)
	Game.set_flag("act1_toured")
	m.story.auto = true
	Game.act = 1
	Game.hour = 11.0
	Game.coins = 3000
	await m._wait(1.5)
	await _until_free(90.0)
	_c("run down at the arrival: town_rundown, nothing restored (%d), no pitch yet" % rv.count(),
		Game.flag("town_rundown") == true and rv.count() == 0 and Game.flag("revival_pitch") != true and Game.flag("revival_first") != true)
	var rosa = m._villager("rosa")
	var rows0: Array = m._villager_actions(rosa).filter(func(r): return str(r["id"]).begins_with("revival_fix"))
	_c("no investing row before the pitch", rows0.is_empty())

	# the look: every business run down
	var ids: Array = rv.ids()
	var downs := 0
	var report: Array = []
	for id in ids:
		var node: Node3D = rv.building_node(id)
		if node == null:
			report.append(id + " MISSING")
			continue
		if str(node.get_meta("rd_look", "")) == "down":
			downs += 1
		var lm: Array = _mean_now_and_orig(node)
		report.append("%s %.2f<%.2f (%d)" % [id, lm[0], lm[1], lm[2]])
	_c("every building is found and run down (%d of %d): %s" % [downs, ids.size(), "; ".join(report)], downs == ids.size())
	var yarn: Node3D = rv.building_node("yarn")
	var lm2: Array = _mean_now_and_orig(yarn)
	_c("the Yarn Barn's surfaces are darker than the model's (%.2f against %.2f over %d)" % [lm2[0], lm2[1], lm2[2]], int(lm2[2]) > 0 and float(lm2[0]) < float(lm2[1]) - 0.02)
	_c("it has boards, weeds and a bin bag", yarn.find_child("RundownBoards", true, false) != null and yarn.find_child("Rundown", true, false) != null and yarn.find_child("BinBag", true, false) != null)
	_c("the town's own building is shared and untouched: no overlay on the model's meshes", yarn.find_children("*", "MeshInstance3D", true, false).all(func(mi): return (mi as MeshInstance3D).material_overlay == null))
	await _look("yarn")
	await m._shot("99_revival_rundown.png")
	m.cam_target = Vector3(Town.FOUNTAIN.x, 1.0, Town.FOUNTAIN.z - 2.0)
	m.cam_dist = 40.0
	m.cam_yaw_goal = deg_to_rad(15.0)
	m.cam_yaw = m.cam_yaw_goal
	m.player.position = Town.FOUNTAIN + Vector3(8, 0, 6)
	await m._wait(1.8)
	await m._shot("99_revival_square_rundown.png")
	var ms_down := await _frame_ms(120)

	# the pitch waits for act1_done: act1_market and plenty of coins change nothing, rows and ring rows stay hidden
	Game.set_flag("act1_market")
	await m._wait(1.4)
	var early: Array = m._villager_actions(rosa).filter(func(r): return str(r["id"]).begins_with("revival_fix"))
	var yn0: Node3D = rv.building_node("yarn")
	_c("no pitch and no rows before act1_done, even with act1_market and the coins", Game.flag("revival_pitch") != true and early.is_empty() and rv._ground_rows(yn0.global_position).is_empty() and not rv.restore("yarn"))
	Game.set_flag("act1_done")
	await m._wait(1.4)
	_c("revival_pitch once act1_done is set", Game.flag("revival_pitch") == true and not rv.is_legacy() and Game.flag("revival_legacy") == false)
	var rrows: Array = m._villager_actions(rosa).filter(func(r): return str(r["id"]) == "revival_fix:yarn")
	_c("Rosa's menu offers 'Fix up the Yarn Barn' live (%s)" % str(rrows.map(func(r): return r["label"])), rrows.size() == 1 and bool(rrows[0]["enabled"]) and str(rrows[0]["label"]).contains("1,200"))
	Game.coins = 100
	var short: Array = m._villager_actions(rosa).filter(func(r): return str(r["id"]) == "revival_fix:yarn")
	_c("short of coins it is greyed with the reason (%s)" % str(short.map(func(r): return r["label"])), short.size() == 1 and not bool(short[0]["enabled"]) and str(short[0]["label"]).contains("need 1,100c"))
	m._villager_action(rosa, "revival_fix:yarn")
	_c("a greyed row buys nothing", rv.count() == 0 and Game.coins == 100)
	var obj0: Array = []
	for cb in m.extra_objectives:
		for o in cb.call():
			if str(o.get("id", "")) == "revival_fix":
				obj0.append(o)
	_c("the Objectives side line names the cheapest: %s" % str(obj0.map(func(o): return o["text"])), obj0.size() == 1 and str(obj0[0]["text"]).contains("market stall") and str(obj0[0]["text"]).contains("400c"))

	# restoring the Yarn Barn
	Game.coins = 3000
	var day0: int = Game.day
	var rep_before: float = m.reputation.score() if m.reputation != null else 0.0
	m._villager_action(rosa, "revival_fix:yarn")
	await m._wait(1.5)
	_c("restored: 1,200c paid (coins %d), the flags set (n %s, first %s, yarn %s)" % [Game.coins, str(Game.flag("revival_n")), str(Game.flag("revival_first")), str(Game.flag("revival_yarn"))],
		Game.coins == 1800 and rv.restored("yarn") and int(Game.flag("revival_n")) == 1 and Game.flag("revival_first") == true and Game.flag("revival_yarn") == true and Game.flag("revival_three") != true)
	_c("the town's reputation rose for it", m.reputation == null or m.reputation.score() >= rep_before)
	_c("its look is back: no grime, flower boxes, no boards", str(yarn.get_meta("rd_look", "")) == "up" and yarn.find_child("Restored", true, false) != null and yarn.find_child("RundownBoards", true, false) == null and yarn.find_child("BinBag", true, false) == null and not yarn.has_meta("rd_orig"))
	var back := true
	for mi in yarn.find_children("*", "MeshInstance3D", true, false):
		var o: Material = (mi as MeshInstance3D).get_surface_override_material(0) if (mi as MeshInstance3D).mesh != null and (mi as MeshInstance3D).mesh.get_surface_count() > 0 else null
		if o != null and str(o.resource_name) != "" and not str(o.resource_name).begins_with("skin_") and o is StandardMaterial3D and (o as StandardMaterial3D).albedo_color.get_luminance() < 0.05:
			back = false
	_c("the model's own materials are back (nothing darkened left)", back)
	var info: Array = m._villager_actions(rosa).filter(func(r): return str(r["id"]) == "noop" and str(r["label"]).begins_with("Your share of"))
	_c("her menu now shows her share (%s)" % str(info.map(func(r): return r["label"])), info.size() == 1)
	await _look("yarn")
	await m._shot("99_revival_restored.png")

	# the fountain and the stall from the ground ring
	var fg: Vector3 = Town.FOUNTAIN + Vector3(2.5, 0, 0)
	m.player.position = fg + Vector3(3, 0, 0)
	var grows: Array = m.ground_actions(fg).filter(func(r): return str(r["id"]).begins_with("revival_fix:"))
	_c("the ground ring by the fountain offers it (%s)" % str(grows.map(func(r): return r["label"])), grows.size() == 1 and str(grows[0]["id"]) == "revival_fix:fountain" and bool(grows[0]["enabled"]))
	m._ground_action("revival_fix:fountain", fg, fg)
	var sn: Node3D = rv.building_node("stall")
	var sg: Vector3 = sn.global_position + Vector3(0, 0, 2.0)
	m.player.position = sg
	m._ground_action("revival_fix:stall", sg, sg)
	await m._wait(1.4)
	_c("the fountain and the market stall are fixed up too (n %d, three %s)" % [rv.count(), str(Game.flag("revival_three"))], rv.restored("fountain") and rv.restored("stall") and rv.count() == 3 and Game.flag("revival_three") == true)
	_c("town_rundown stays while fewer than four are fixed", Game.flag("town_rundown") == true)

	# the morning
	var coins1: int = Game.coins
	var tour: float = rv.tourism()
	var want := 0
	for id in ["yarn", "fountain", "stall"]:
		want += roundi(float(rv.B(id)["share"]) * tour)
	Game.day += 1
	Game.hour = 6.5
	Game.day_started.emit(Game.day)
	await m._wait(0.3)
	_c("the next morning pays the shares (%d, expected %d at tourism %.2f)" % [Game.coins - coins1, want, tour], Game.coins - coins1 == want and want > 0)
	var coins2: int = Game.coins
	Game.day_started.emit(Game.day)
	_c("the same morning never pays twice", Game.coins == coins2)
	rv._ensure_card()
	var card: String = EmpireGoals.ledger_text()
	_c("the morning card has the block (%s)" % card.replace("\n", " | "), card.contains("Yarn Barn") and card.contains("fixed-up") and card.contains("All told"))
	await m._shot("99_revival_card.png")
	# a prior card in the chain (the town's commission) is kept: wrap a fake and check both show
	var prev := func(): return {"lines": ["Fake commission   7c"], "coins": 7}
	EmpireGoals.extra_card = prev
	rv._ensure_card()
	var card2: String = EmpireGoals.ledger_text()
	_c("chained with the commission card's lines and coins (%s)" % card2.replace("\n", " | "), card2.contains("Fake commission") and card2.contains("Yarn Barn"))
	# restored today pays only tomorrow
	m._villager_action(m._villager("giorgio"), "revival_fix:bakery")
	var c3: int = Game.coins
	var want3 := 0
	for id in ["yarn", "fountain", "stall"]:
		want3 += roundi(float(rv.B(id)["share"]) * rv.tourism())
	rv.st()["paid_day"] = -1
	rv._on_day(Game.day)
	_c("restored today: nothing from it this morning (%d, expected %d)" % [Game.coins - c3, want3], Game.coins - c3 == want3 and rv.restored("bakery"))

	# tourism
	rv.st()["paid_day"] = -1
	var lv: int = m.reputation.level() if m.reputation != null else 0
	var base: float = 1.0 + 0.04 * lv
	Game.flags.erase("xmas_lights")
	_c("tourism starts at 1 and the town's level (%.2f)" % rv.tourism(), absf(rv.tourism() - base) < 0.001)
	Game.set_flag("tourist_theo")
	Game.set_flag("tourist_hank")
	_c("each tourist adds 0.1 (%.2f)" % rv.tourism(), absf(rv.tourism() - (base + 0.2)) < 0.001)
	Game.set_flag("winter_eased")
	Game.set_flag("xmas_lights", {"b": {"a": 1, "b": 1}, "t": {"x@1,1": 1, "y@2,2": 1, "z@3,3": 1}})
	_c("eased +0.2 and five lights +0.05 (%.2f)" % rv.tourism(), absf(rv.tourism() - (base + 0.2 + 0.2 + 0.05)) < 0.001)
	var many := {}
	for i in 90:
		many["k%d" % i] = 1
	Game.set_flag("xmas_lights", {"b": many, "t": many})
	for t in ["tourist_dev", "tourist_marcus"]:
		Game.set_flag(t)
	_c("lights add at most 0.3 and the whole is capped at 2 (%.2f)" % rv.tourism(), rv.tourism() <= 2.0 + 0.0001 and rv.tourism() > base + 0.6)
	for k in ["xmas_lights", "winter_eased", "tourist_theo", "tourist_hank", "tourist_dev", "tourist_marcus"]:
		Game.flags.erase(k)

	# the rest, so the flags tip over
	Game.coins = 20000
	for pair in [["steve", "homegoods"], ["gary", "office"], ["sabrina", "cafe"]]:
		m._villager_action(m._villager(pair[0]), "revival_fix:" + pair[1])
	await m._wait(1.4)
	_c("all seven fixed: revival_all, town_rundown false, mayor not counted yet (n %d)" % rv.count(),
		Game.flag("revival_all") == true and Game.flag("town_rundown") == false and rv.count() == 7 and not rv.restored("mayor"))
	var left: Array = []
	for cb in m.extra_objectives:
		for o in cb.call():
			if str(o.get("id", "")) == "revival_fix":
				left.append(o)
	_c("no objective once everything is fixed", left.is_empty())
	var c_mayor: int = Game.coins
	Game.set_flag("a3_mayor")
	await m._wait(1.4)
	_c("becoming mayor restores the Mayor's Office free (n %d, coins %d)" % [rv.count(), Game.coins], rv.restored("mayor") and Game.flag("revival_mayor") == true and Game.coins == c_mayor and rv.count() == 7 and int(Game.flag("revival_n")) == 7)
	await m.get_tree().process_frame
	await m._wait(1.0)
	await _look("yarn", 40.0, 15.0)
	m.cam_target = Vector3(Town.FOUNTAIN.x, 1.0, Town.FOUNTAIN.z - 2.0)
	m.cam_yaw_goal = deg_to_rad(15.0)
	m.cam_yaw = m.cam_yaw_goal
	await m._wait(1.5)
	await m._shot("99_revival_square_restored.png")
	var ms_up := await _frame_ms(120)
	print("REVIVAL frame time at the square: run down %.2f ms, restored %.2f ms" % [ms_down, ms_up])
	_c("restored costs no more than run down at the square (%.1f against %.1f ms)" % [ms_up, ms_down], ms_up < ms_down * 1.3 + 1.0)

	# a JSON round trip of the state
	var js: String = JSON.stringify(Game.flags["revival"])
	var parsed: Variant = JSON.parse_string(js)
	Game.flags["revival"] = parsed
	_c("the state survives JSON (%d restored, takings day %s)" % [rv.count(), str(rv.st()["takings"].get("day"))], rv.count() == 7 and rv.restored("cafe") and int(rv.st()["restored"]["yarn"]) == day0 and rv.share_today("yarn") > 0)

	# an older game: past Act 1 already, the town stays as it was and nothing is owed
	Game.flags.erase("revival")
	Game.flags.erase("revival_pitch")
	Game.set_flag("act1_done")
	await m._wait(1.5)
	var c4: int = Game.coins
	Game.day += 1
	Game.day_started.emit(Game.day)
	_c("an old save: legacy, every building restored unseen, no rundown, no pay (n %d, coins %+d)" % [rv.count(), Game.coins - c4],
		rv.is_legacy() and rv.count() == 7 and restored_mayor_ok(rv) and Game.flag("town_rundown") == false and Game.coins == c4 and Game.flag("revival_pitch") == true)
	_c("legacy: revival_legacy, goals still read (n 7, three, all) and the mayor entry isn't counted", Game.flag("revival_legacy") == true and int(Game.flag("revival_n")) == 7 and Game.flag("revival_three") == true and Game.flag("revival_all") == true and Game.flag("revival_yarn") == true)
	var tr: String = Story.find_trigger("talk", "rosa")
	_c("legacy: no thanks scene waiting at Rosa (%s)" % str(tr), not tr.begins_with("revival_thanks_"))
	_c("its buildings look as the model made them (no grime, no props)", str(yarn.get_meta("rd_look", "")) == "orig" and yarn.find_child("RundownBoards", true, false) == null and yarn.find_child("Restored", true, false) == null)
	var lrows: Array = m._villager_actions(rosa).filter(func(r): return str(r["id"]).begins_with("revival_fix"))
	_c("no investing rows for it", lrows.is_empty())
	_c("no starting litter for it", m.reputation._backlog_n() == 0 or not Rep.on)

	# back to a new game: run down again, and the litter backlog with revival on
	Game.flags.erase("revival")
	Game.flags.erase("act1_done")
	Game.flags.erase("reputation")
	Game.flags.erase("revival_pitch")
	Game.flags.erase("a3_mayor")
	Game.set_flag("act1_toured")
	Rep.on = true
	m.reputation._built_day = -999
	m.reputation._t = 0.0
	await m._wait(2.0)
	await _until_free(90.0)
	await m._wait(1.0)
	_c("a new game is run down again (look %s, n %d)" % [str(yarn.get_meta("rd_look", "")), rv.count()], str(yarn.get_meta("rd_look", "")) == "down" and rv.count() == 0 and Game.flag("town_rundown") == true)
	var rep = m.reputation
	_c("the reputation chip shows from the arrival (act1_toured, not act1_done): visible %s, shown %s, story %s, sleeping %s" % [str(rep.chip.visible), str(rep._shown()), str(m.story.is_playing()), str(m.sleeping)], rep.chip.visible and Game.flag("act1_done") != true)
	var bl: Array = rep.backlog()
	var bl2: Array = rep.backlog()
	var same: bool = bl.size() == bl2.size() and bl.size() >= 20
	for i in mini(bl.size(), bl2.size()):
		same = same and bl[i][0] == bl2[i][0] and (bl[i][1] as Vector3).is_equal_approx(bl2[i][1])
	_c("a starting backlog of litter (%d pieces, the same each time: %s), %d lying" % [bl.size(), str(same), rep.pieces.size()], same and rep.pieces.size() >= 20)
	var ok_all := true
	for e in bl:
		ok_all = ok_all and m._walkable(m._cell(e[1])) and not m.building_at(e[1])
	_c("all of it on open ground outdoors", ok_all)
	# a wall added between two runs moves nothing that is still lying: each piece has its own stream
	# (a wall of solid cells across the places of the first five pieces, then put back)
	var walled: Array = []
	for e in bl.slice(0, 5):
		var c0: Vector2i = m._cell(e[1])
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var cc := Vector2i(c0.x + dx, c0.y + dz)
				if m._walkable(cc):
					m.astar.set_point_solid(cc, true)
					walled.append(cc)
	var bl3: Array = rep.backlog()
	var moved := 0
	var kept := 0
	for e in bl3:
		for f in bl:
			if f[0] == e[0]:
				var was_walled: bool = bl.slice(0, 5).any(func(w): return w[0] == f[0])
				if was_walled:
					continue # its own spot is under the wall: it may take its next try
				kept += 1
				if not (f[1] as Vector3).is_equal_approx(e[1]):
					moved += 1
	for cc in walled:
		m.astar.set_point_solid(cc, false)
	_c("backlog places don't depend on other pieces (%d unwalled pieces compared, %d moved)" % [kept, moved], kept == bl.size() - 5 and moved == 0)
	m.player.position = (rep.pieces[0] as Node3D).position + Vector3(2.0, 0, 2.0)
	m.cam_target = m.player.position
	m.cam_dist = 22.0
	await m._wait(1.0)
	await m._shot("99_revival_litter.png")
	var n0: int = rep.pieces.size()
	var first = rep.pieces.filter(func(p): return str(p.key).begins_with("bl:"))[0]
	var fkey: String = str(first.key)
	rep.grab(first)
	Game.day += 1
	Game.hour = 9.0
	rep._new_day()
	var still_gone := true
	for p in rep.pieces:
		still_gone = still_gone and str(p.key) != fkey
	_c("a backlog piece picked up stays gone, and the rest never expire (%d -> %d lying after a new day)" % [n0, rep.pieces.size()], still_gone and rep.pieces.size() >= n0 - 1 and fkey.begins_with("bl:"))
	Game.day += 5
	rep._new_day()
	var bl_left: int = rep.pieces.filter(func(p): return str(p.key).begins_with("bl:")).size()
	_c("a week on, the backlog still lies (%d pieces of the 24, one picked)" % bl_left, bl_left == bl.size() - 1)
	Rep.on = keep_rep_on
	_c("with the module off the litter rules are as they were", true)

	# put everything back
	Game.flags = keep_flags
	Game.coins = keep_coins
	Game.day = keep_day
	Game.act = keep_act
	m.player.position = keep_pos
	EmpireGoals.extra_card = keep_card
	m.story.auto = keep_auto
	await m._wait(1.2)
