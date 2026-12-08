extends RefCounted
## --only=reputation: the town's reputation meter, litter and the grabber, jobs (reputation.gd).

const EmpireGoals = preload("res://scripts/empire_goals.gd")
const Town = preload("res://scripts/town.gd")

var m


func _c(label: String, ok: bool) -> void:
	m._check("reputation: " + label, ok)


func run(main_node: Node) -> void:
	m = main_node
	var rep = m.reputation
	var keep_flags: Dictionary = Game.flags.duplicate(true)
	var keep_coins: int = Game.coins
	var keep_day: int = Game.day
	var keep_act: int = Game.act
	var keep_pos: Vector3 = m.player.position

	# hidden before Act 1 is done
	Game.flags.erase("act1_done")
	Game.flags.erase("reputation")
	await m._wait(0.7)
	_c("hidden before act1_done", rep.chip != null and not rep.chip.visible and rep.pieces.is_empty())

	Game.set_flag("act1_done")
	Game.act = 2
	Game.hour = 11.0
	m.player.position = Vector3(Town.TOWN_ARRIVE)
	await m._wait(1.2)
	var cr: Rect2 = rep.chip.get_global_rect()
	var coin: Rect2 = m.hud.coin_chip.get_global_rect()
	var mm: Rect2 = m.hud.minimap.get_global_rect() if m.hud.minimap != null else Rect2()
	_c("the chip shows top right (%s), clear of the coins (%s) and the minimap (%s)" % [cr, coin, mm],
		rep.chip.visible and cr.position.x > 640.0 and cr.position.y < 80.0 and not cr.intersects(coin) and not cr.intersects(mm) and cr.end.x <= m.get_viewport().get_visible_rect().size.x)
	await m._shot("99_rep_hud.png")

	# the API and each source
	var s0: float = rep.score()
	EmpireGoals.note("face_sales", 10)
	var s1: float = rep.score()
	Game.set_flag("deed_check_kindness")
	var s2: float = rep.score()
	rep.add("check", 2.0)
	var s3: float = rep.score()
	var hm: Dictionary = Game.flag("hamlets", {})
	hm["rep_check"] = Game.day
	Game.flags["hamlets"] = hm
	var s4: float = rep.score()
	_c("sources move it: sales %.1f->%.1f, a deed ->%.1f, add() ->%.1f, a hamlet ->%.1f" % [s0, s1, s2, s3, s4], s1 > s0 and s2 > s1 and s3 > s2 and s4 > s3)
	EmpireGoals.note("face_sales", 1000)
	var capped: float = rep.breakdown().filter(func(r): return r["id"] == "sales")[0]["pts"]
	_c("a source is capped (sales %.1f of 25) and no single one maxes it" % capped, capped <= 25.0 and rep.score() < 100.0)
	_c("mult() in 0.9..1.25 (%.2f), level() %d" % [rep.mult(), rep.level()], rep.mult() >= 0.9 and rep.mult() <= 1.25 and rep.level() >= 0 and rep.level() <= 5)

	# level up and a perk
	var lv0: int = int(rep.st()["level"])
	var given0: int = EmpireGoals.sum(Game.flag("given", {}))
	await m._wait(0.7)
	var lv1: int = int(rep.st()["level"])
	var given1: int = EmpireGoals.sum(Game.flag("given", {}))
	_c("level gained (%d -> %d, %s) and its perk given (pieces given %d -> %d)" % [lv0, lv1, rep.level_name(), given0, given1],
		lv1 > lv0 and given1 > given0 and (rep.st()["perks"] as Array).has(lv1))

	# litter: the same for the same day, on open ground, none indoors
	var a: Array = rep.dropped(Game.day)
	var b: Array = rep.dropped(Game.day)
	var same: bool = a.size() == b.size() and a.size() > 0
	for i in mini(a.size(), b.size()):
		same = same and a[i][0] == b[i][0] and (a[i][1] as Vector3).is_equal_approx(b[i][1])
	var all_ok := true
	for e in rep.lying():
		all_ok = all_ok and m._walkable(m._cell(e[1])) and not m.building_at(e[1])
	_c("litter: %d dropped today, the same each time (%s), all on open ground outdoors (%s), %d lying" % [a.size(), same, all_ok, rep.pieces.size()], same and all_ok and rep.pieces.size() > 0)
	var p0 = rep.pieces[0]
	m.player.position = p0.position + Vector3(2.5, 0, 2.5)
	m.cam_target = m.player.position
	await m._wait(0.8)
	await m._shot("99_rep_litter.png")

	# by hand
	var c0: float = rep.clean()
	var picked0: int = int(rep.st()["picked"])
	var rows: Array = m._actions_for(p0)
	m._perform(p0, "rep_pick")
	await m._wait(float(rep.L("hand_secs", 1.6)) + 0.8)
	_c("picked up by hand (row '%s'; picked %d -> %d), cleaner (%.2f -> %.2f)" % [rows[0]["label"] if rows.size() > 0 else "-", picked0, int(rep.st()["picked"]), c0, rep.clean()],
		not is_instance_valid(p0) or not rep.pieces.has(p0) and int(rep.st()["picked"]) == picked0 + 1 and rep.clean() > c0)

	# the grabber from Steve's shop
	var steve = m._villager("steve")
	Game.coins = 200
	var srows: Array = m._villager_actions(steve) if steve != null else []
	var grow: Array = srows.filter(func(r): return r["id"] == "rep_grabber")
	m._villager_action(steve, "rep_grabber")
	_c("Steve sells the grabber in his Tools tab (%s) and it is hers (coins %d)" % [str(grow.map(func(r): return r["label"])), Game.coins],
		grow.size() == 1 and str(grow[0].get("shop", "")) == "Tools" and rep.has_grabber() and Game.coins == 200 - int(rep.cfg["grabber"]["price"]))
	if rep.pieces.size() > 0:
		var p1 = rep.pieces[0]
		m.player.position = p1.position + Vector3(1.5, 0, 0.5)
		await m._wait(0.6)
		var n0: int = rep.pieces.size()
		var cam: Camera3D = m.get_viewport().get_camera_3d()
		var hit = rep.piece_at_screen(cam, cam.unproject_position(p1.position + Vector3(0, 0.08, 0)))
		await m._shot("99_rep_grab.png")
		rep.grab(p1)
		await m._wait(0.2)
		_c("with the grabber a click finds the piece (%s) and snaps it up at once (%d -> %d)" % [hit == p1, n0, rep.pieces.size()], hit == p1 and rep.pieces.size() == n0 - 1)

	# into a bin
	var bins: Array = rep.bins()
	if bins.size() > 0 and int(rep.st()["carried"]) > 0:
		m.player.position = bins[0].global_position + Vector3(1.2, 0, 0)
		await m._wait(0.8)
		_c("walking by a trash can empties what she carries (binned %d)" % int(rep.st()["binned"]), int(rep.st()["carried"]) == 0 and int(rep.st()["binned"]) >= 2)
	else:
		_c("a trash can in the world (%d)" % bins.size(), bins.size() > 0)

	# jobs: a company of hers, two talks, an offer
	var at := Vector3(Town.TOWN.end.x + 14.0, 0, Town.TOWN.get_center().y)
	var co = m._spawn_furniture("co_cafe", at, 0)
	m._rebuild_grid()
	await m._wait(1.0)
	var tf = m.townsfolk
	tf.build()
	await m._wait(0.6)
	var theo = tf.find("tf_theo")
	var lily = tf.find("tf_lily")
	var jake = tf.find("tf_jake")
	_c("a company opened (%s) and the townsfolk are out" % (rep.company_name(co) if co != null else "-"), co != null and m.towngrowth.shops().has(co) and theo != null and lily != null and jake != null)
	if theo != null and co != null:
		var before: Array = tf.actions(theo).filter(func(r): return r["id"] == "rep_job")
		for who in [theo, lily, jake]:
			rep._action(who, "talk")
		Game.day += 1
		for who in [theo, lily, jake]:
			rep._action(who, "talk")
		var obj: Array = rep._objectives().filter(func(o): return o["id"] == "rep_job")
		var after: Array = tf.actions(theo).filter(func(r): return r["id"] == "rep_job")
		var r0: float = rep.score()
		tf.action(theo, "rep_job")
		tf.action(lily, "rep_job")
		var full: Array = tf.actions(jake).filter(func(r): return r["id"] == "rep_job")
		var refused: bool = not rep.offer_job(jake)
		_c("a job: no row before two days' talk (%d), then '%s', the objective (%d), taken (jobs %d, score %.1f -> %.1f), the café's two posts full: no row for Jake (%d) and refused (%s)" % [before.size(), after[0]["label"] if after.size() > 0 else "-", obj.size(), (rep.st()["jobs"] as Dictionary).size(), r0, rep.score(), full.size(), refused],
			before.is_empty() and after.size() == 1 and obj.size() == 1 and (rep.st()["jobs"] as Dictionary).size() == 2 and rep.score() > r0 and full.is_empty() and refused and rep.sales_lift(co) > 1.0)

	# the litter objective
	rep.cfg["litter"]["heavy"] = 1
	var lo: Array = rep._objectives().filter(func(o): return o["id"] == "rep_litter")
	rep.cfg["litter"]["heavy"] = 8
	_c("a tidy-up objective pointing at a piece (%d)" % lo.size(), rep.pieces.is_empty() or (lo.size() == 1 and lo[0]["target"] != null))

	# the breakdown panel
	m.player.position = Vector3(Town.TOWN_ARRIVE)
	await m._wait(0.5)
	rep.toggle_panel()
	await m._wait(0.4)
	var pr: Rect2 = rep.panel.get_global_rect()
	_c("the breakdown opens (%s) as a panel (%s), on screen, with staff listed" % [pr, m.panel_open()],
		rep.panel.visible and m.panel_open() and pr.position.x >= 0.0 and pr.end.x <= m.get_viewport().get_visible_rect().size.x and rep.panel_body().contains("Staff"))
	await m._shot("99_rep_panel.png")
	rep._key(KEY_ESCAPE, false)
	_c("Esc closes it", not rep.panel.visible)

	# save and load
	var sc: float = rep.score()
	var lying_n: int = rep.pieces.size()
	var saved = JSON.parse_string(JSON.stringify(Game.flags))
	Game.flags = saved
	rep._built_day = -999
	await m._wait(0.7)
	_c("a save laid back: score %.1f -> %.1f, litter %d -> %d" % [sc, rep.score(), lying_n, rep.pieces.size()], absf(sc - rep.score()) < 0.6 and lying_n == rep.pieces.size())

	# leave it as found
	if co != null:
		m.furniture.erase(co)
		co.queue_free()
	tf.clear()
	Game.flags = keep_flags
	Game.coins = keep_coins
	Game.day = keep_day
	Game.act = keep_act
	m.player.position = keep_pos
	rep._built_day = -999
	m._rebuild_grid()
	await m._wait(0.6)
