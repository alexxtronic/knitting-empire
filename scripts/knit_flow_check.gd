extends RefCounted
## --only=knit (after main._knit_checks): the knitting game is optional (Alex, 2026-12-01).
## The skip bar's seconds per rarity (longer for rarer, never over 20); what she settles for is what
## a failed knitting game gives, with Gran's needles, with better ones, with a wild fibre and for a
## scarf; a knit at the chair asks "play or skip?" with Nora sitting knitting in the clear part of
## the screen; Esc there spends nothing; Skip knits behind a bar of the right length and the
## sweater is exactly what she settled for; Esc on the bar spends nothing; Play goes to the song
## list and the lanes with Nora still in view, and Esc backs out to the question. Saves
## 95_knit_ask.png, 95_knit_skip.png, 95_knit_songs.png and 95_knit_play.png. Leaves the game as it
## found it. (The star part of the settle is in --only=stars: stars are off in every other check.)

const KnitGame = preload("res://scripts/knit_game.gd")
const KnitCraft = preload("res://scripts/knit_craft.gd")
const Stars = preload("res://scripts/stars.gd")


func run(m: Node) -> void:
	var keep := {"flags": Game.flags.duplicate(true), "inv": Game.inv.duplicate(true), "s": Game.sweaters.duplicate(), "d": Game.sweater_designs.duplicate(),
		"f": Game.sweater_fibres.duplicate(), "t": Game.sweater_tiers.duplicate(), "w": Game.wardrobe.duplicate(), "wd": Game.worn_design, "wq": Game.worn_quality, "xp": Game.knit_xp,
		"energy": Game.energy, "happy": Game.happiness, "clock": Game.time_running, "pos": m.player.position, "cd": m.cam_dist, "yaw": m.cam_yaw_goal}
	m.hud.hide_dialogue()
	m.hud.tip_panel.visible = false
	var knit: KnitGame = m.knit
	# --- the bar: seconds for each rarity (2026-12-03: the six animal tiers)
	var secs := []
	for r in range(0, 6):
		secs.append(m.knit_skip_seconds(r))
	var rising := true
	for i in range(1, secs.size()):
		rising = rising and float(secs[i]) >= float(secs[i - 1])
	m._check("knit skip: the bar takes %s seconds for Common to Fabled: longer for rarer, never over %d" % [secs, int(KnitGame.SKIP_MAX)],
		rising and float(secs[5]) > float(secs[0]) and secs.all(func(v): return float(v) > 0.0 and float(v) <= KnitGame.SKIP_MAX) and KnitGame.SKIP_MAX <= 20.0)
	knit.open({"ask": true, "settle": 5, "skip_seconds": 500.0, "silent": true})
	var clamped: float = knit.skip_len
	knit.finished.disconnect(m._on_knit_finished)
	knit._finish(true)
	knit.finished.connect(m._on_knit_finished)
	m._check("knit skip: a bar asked to take 500 seconds takes %.0f" % clamped, clamped <= 20.0)
	# --- what she settles for (2026-12-03): the yarn's average stars; a failed game never under it (game_floor 0, 2026-12-10)
	Game.flags.erase("needles")
	Game.flags.erase("pranks")
	var plain := _settle_and_fail(m, "", false)
	Game.set_flag("needles", "steel")
	var steel := _settle_and_fail(m, "", false)
	var lynx := _settle_and_fail(m, "lynx_fibre", false)
	var scarf := _settle_and_fail(m, "lynx_fibre", true)
	Game.flags.erase("needles")
	m._check("knit skip: plain wool settles for one star whatever the needles (Gran's %s, steel %s), lynx fluff %s, a lynx scarf %s (settle, failed game, skipped)" % [plain, steel, lynx, scarf],
		plain == [1, 1, 1] and steel == [1, 1, 1] and lynx == [1, 1, 1] and scarf == [1, 1, 1])
	var stars_was: bool = Stars.on
	Stars.on = true
	var starred := _settle_and_fail(m, "", false, 3)
	Stars.on = stars_was
	Game.flags.erase("yarn_stars")
	m._check("knit skip: three ★★★ wool settle for exactly ★★★, and a failed game gives no fewer (%s)" % [starred], starred == [3, 3, 3])
	# --- at the chair: the question, with Nora knitting behind it
	var chair = null
	for f in m.furniture:
		if is_instance_valid(f) and f.item_id == "rocking_chair":
			chair = f
	if chair == null:
		m._check("knit skip: there is a rocking chair", false)
		_restore(m, keep)
		return
	m.knit_ask_in_tests = true
	Game.inv.erase("wool")
	Game.add_item("wool", 3)
	Game.energy = 60.0
	var sw0 := Game.sweaters.size()
	var cd0: float = m.cam_dist
	m._perform(chair, "knit")
	await m._wait(3.0) # the camera comes round to her
	var lines: Array = knit.ask_lines()
	var seen := _nora(m)
	await m._shot("95_knit_ask.png")
	m._check("knit skip: a knit at the chair asks first (\"%s\" / \"%s\"), the day waits, she sits knitting (%s) with her head at %s on a %s screen: in the clear part, between the panel and the readout" % [str(lines[0][0]), str(lines[1][0]), m.player.body.current(), seen["at"], seen["size"]],
		knit.active and knit.state == KnitGame.State.ASK and knit.settle == 1 and str(lines[1][0]) == "Skip the game and settle for ★?" and not Game.time_running
		and m.player.body.current() == "SitKnit" and bool(seen["clear"]))
	await m._key_tap(KEY_ESCAPE)
	await m._wait(0.4)
	m._check("knit skip: Esc at the question spends nothing (wool %d, energy %.0f, sweaters %d to %d) and the camera goes back (%.1f to %.1f)" % [Game.count("wool"), Game.energy, sw0, Game.sweaters.size(), cd0, m.cam_dist],
		not knit.active and Game.count("wool") == 3 and absf(Game.energy - 60.0) < 0.01 and Game.sweaters.size() == sw0 and is_equal_approx(m.cam_dist, cd0) and not m.player.busy)
	# --- skip: the bar, then exactly the sweater she settled for
	m._perform(chair, "knit")
	await m._wait(0.3)
	knit.fast = 0.0 # hold the bar still for the picture
	await m._key_tap(KEY_DOWN)
	await m._key_tap(KEY_ENTER)
	await m._wait(2.2)
	var on_bar: bool = knit.state == KnitGame.State.SKIP
	var bar_len: float = knit.skip_len
	var knitting: String = m.player.body.current()
	var clicks: bool = not m.player.quiet_needles
	knit.skip_t = bar_len * 0.4
	await m._wait(0.2)
	await m._shot("95_knit_skip.png")
	var none_yet: bool = Game.count("wool") == 3 and Game.sweaters.size() == sw0
	knit.fast = 40.0
	var t := 0.0
	while knit.active and t < 10.0:
		await m._wait(0.1)
		t += 0.1
	await m._wait(0.3)
	var got: int = Game.sweaters[-1] if Game.sweaters.size() == sw0 + 1 else 0
	m._check("knit skip: Down and Enter skip the game: a bar of %.0f seconds (Common's) with her knitting (%s, her needles clicking %s), nothing made till it fills (%s), then a %s sweater from the 3 wool (wool %d), the day running again (%s)" % [bar_len, knitting, clicks, none_yet, KnitGame.rarity_name(got), Game.count("wool"), Game.time_running == bool(keep["clock"])],
		on_bar and is_equal_approx(bar_len, float(secs[0])) and bar_len <= 20.0 and knitting == "SitKnit" and clicks and none_yet and got == 1 and Game.count("wool") == 0
		and not knit.active and Game.time_running == bool(keep["clock"]))
	# --- Esc on the bar
	Game.add_item("wool", 3)
	Game.energy = 60.0
	var sw1 := Game.sweaters.size()
	m._perform(chair, "knit")
	await m._wait(0.3)
	knit.fast = 0.0
	knit.answer(1)
	await m._wait(0.3)
	knit.skip_t = knit.skip_len * 0.9
	await m._key_tap(KEY_ESCAPE)
	await m._wait(0.4)
	m._check("knit skip: Esc with the bar nearly full puts it down: no sweater (%d to %d), the wool and the energy back (%d, %.0f)" % [sw1, Game.sweaters.size(), Game.count("wool"), Game.energy],
		not knit.active and Game.sweaters.size() == sw1 and Game.count("wool") == 3 and absf(Game.energy - 60.0) < 0.01)
	# --- play: the song list and the lanes, Nora still in view
	m._perform(chair, "knit")
	await m._wait(2.6)
	knit.fast = 0.0
	await m._key_tap(KEY_ENTER)
	await m._wait(0.3)
	var listed: bool = knit.state == KnitGame.State.SELECT
	var seen_list := _nora(m)
	await m._shot("95_knit_songs.png")
	await m._key_tap(KEY_ESCAPE)
	await m._wait(0.2)
	var back: bool = knit.active and knit.state == KnitGame.State.ASK
	await m._key_tap(KEY_ENTER)
	await m._key_tap(KEY_ENTER)
	await m._wait(0.4)
	var playing: bool = knit.state == KnitGame.State.PLAYING
	var seen_play := _nora(m)
	var loop: String = m.player.body.current()
	await m._shot("95_knit_play.png")
	await m._key_tap(KEY_ESCAPE)
	await m._key_tap(KEY_ESCAPE)
	await m._wait(0.4)
	m._check("knit skip: Enter plays instead: the song list (%s, her head at %s), Esc back to the question (%s), then the lanes with her still knitting behind them (%s, %s, her head at %s); Esc twice puts it down with the wool kept (%d)" % [listed, seen_list["at"], back, playing, loop, seen_play["at"], Game.count("wool")],
		listed and bool(seen_list["clear"]) and back and playing and loop == "SitKnit" and bool(seen_play["clear"]) and not knit.active and Game.count("wool") == 3)
	# --- a clear view of her wherever the chair stands (Alex, 2026-12-02: "often obstructed")
	var fire = null
	for f in m.furniture:
		if is_instance_valid(f) and f.item_id == "fireplace":
			fire = f
	var xf0: Transform3D = chair.global_transform
	if fire != null:
		var fwd: Vector3 = fire.global_transform.basis.z.normalized() # the fireplace's front
		var at: Vector3 = fire.global_position + fwd * 1.6
		# the chair faces away from the hearth, so the camera in front of her looks through it
		await _blocked_case(m, chair, at, atan2(fwd.x, fwd.z), "behind the fireplace", "95_knit_fireplace.png")
	var hb := AABB()
	var first := true
	for mi in m.house_root.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi.global_transform * mi.get_aabb()).abs()
		hb = b if first else hb.merge(b)
		first = false
	if not first:
		var corner := Vector3(hb.position.x + 0.9, 0.0, hb.position.z + 0.9)
		await _blocked_case(m, chair, corner, atan2(1.0, 1.0) + PI, "in the house's corner facing the walls", "95_knit_corner.png")
	chair.global_transform = xf0
	m.knit_ask_in_tests = false
	_restore(m, keep)


## Stands the chair at `at` turned to `yaw`, sits her in it for a knit and checks that nothing lies
## between the camera and her head and chest; then puts the needles down.
func _blocked_case(m: Node, chair, at: Vector3, yaw: float, what: String, shot: String) -> void:
	chair.global_position = at
	chair.rotation.y = yaw
	Game.inv.erase("wool")
	Game.add_item("wool", 3)
	m.player.position = at
	m._begin_knit(chair)
	await m._wait(3.0)
	var hidden: int = m._knit_hidden.size()
	var left: Array = m.knit_view_blockers()
	var seen := _nora(m)
	await m._shot(shot)
	m._check("knit view: her chair %s, the camera finds her (head at %s, %d in the way hidden) and nothing lies between it and her head and chest (%s)" % [what, seen["at"], hidden, left.map(func(x): return str(x.get_path()))],
		left.is_empty() and bool(seen["clear"]))
	await m._key_tap(KEY_ESCAPE)
	await m._wait(0.4)
	if m.knit.active:
		await m._key_tap(KEY_ESCAPE)
		await m._wait(0.3)
	m._check("knit view: put down, everything hidden for the view is back (%d hidden)" % m._knit_hidden.size(), m._knit_hidden.is_empty() and not m.knit.active)


## [what she'd settle for, what a failed knitting game gives, what the skipped knit gives], in
## stars, for a sweater of plain wool (every ball `wool_stars`) or a fibre, or a scarf.
func _settle_and_fail(m: Node, fibre: String, scarf: bool, wool_stars := 1) -> Array:
	var out := []
	for pass_n in 2:
		Game.inv.erase("wool")
		Game.flags.erase("yarn_stars")
		if wool_stars > 1:
			Game.add_starred("wool", 3, wool_stars)
		else:
			Game.add_item("wool", 3)
		if fibre != "":
			Game.inv.erase(fibre)
			Game.add_item(fibre)
		Game.flags.erase("dog_scarf")
		Game.flags.erase("dog_scarves")
		var n: int = (m.scarves.fibre_wool() if fibre != "" else m.scarves.wool()) if scarf else (2 if fibre != "" else 3)
		m._knit_units = m._auto_units(fibre, n)
		m._knit_fibre = fibre
		m._knit_scarf = scarf
		m._knit_wear = ""
		var settle: int = m.knit_settle()
		var failed: int = KnitCraft.final_stars(m._knit_units, 1, 0)
		if pass_n == 0:
			out.append(settle)
		var n0 := Game.sweaters.size()
		m._finish_knit(failed if pass_n == 0 else settle)
		if scarf:
			var owned: Array = m.scarves.owned()
			out.append(int(owned[0].get("stars", 0)) if not owned.is_empty() else 0)
		else:
			out.append(int(Game.sweaters[-1]) if Game.sweaters.size() == n0 + 1 else 0)
	m.hud.hide_dialogue()
	return out


## Where Nora's head is on the screen, and whether that is in the clear part of the knitting game:
## right of the left panel, left of the readout, on the screen.
func _nora(m: Node) -> Dictionary:
	var sk: Skeleton3D = m.player.body.skeleton
	var head: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head")).origin
	var at: Vector2 = m.cam.unproject_position(head)
	var view: Vector2 = m.get_viewport().get_visible_rect().size
	var sc := minf(view.x / 1280.0, view.y / 720.0)
	var x0 := (view.x - 1280.0 * sc) * 0.5
	var clear: bool = not m.cam.is_position_behind(head) and at.x > x0 + (KnitGame.PANEL_W + 60.0) * sc and at.x < x0 + (KnitGame.SIDE_X - 40.0) * sc and at.y > 40.0 and at.y < view.y - 40.0
	return {"at": Vector2i(at), "size": Vector2i(view), "clear": clear}


func _restore(m: Node, keep: Dictionary) -> void:
	Game.flags = keep["flags"]
	Game.inv = keep["inv"]
	Game.sweaters = keep["s"]
	Game.sweater_designs = keep["d"]
	Game.sweater_fibres = keep["f"]
	Game.sweater_tiers = keep["t"]
	Game.wardrobe = keep["w"]
	Game.worn_design = keep["wd"]
	Game.worn_quality = keep["wq"]
	Game.knit_xp = keep["xp"]
	Game.energy = keep["energy"]
	Game.happiness = keep["happy"]
	Game.time_running = keep["clock"]
	m.player.position = keep["pos"]
	m.cam_dist = keep["cd"]
	m.cam_yaw_goal = keep["yaw"]
	m.scarves.update()
