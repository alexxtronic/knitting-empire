extends RefCounted
## --only=knitwear: knitted hats and gloves (knitwear.gd; Alex, 2026-11-30). No rows on the chair
## during Act 1's guided part, one for each kind after it; a hat takes its wool, goes on, and every
## energy cost is cut by its quality's share; gloves make hand work quicker; both warm her a little;
## neither is in her bag or among her sweaters; a worse one is kept without replacing the one she
## has on; the wardrobe takes each off (the power goes) and puts the best back; the hat sits on her
## Head bone and a mitten on each hand; the flags keep them. Saves 88_knit_hat.png,
## 88_knit_hat_side.png and 88_knit_gloves.png. Leaves the game as it found it.

const KnitGame = preload("res://scripts/knit_game.gd")
const Knitwear = preload("res://scripts/knitwear.gd")


func run(m: Node) -> void:
	var kw = m.knitwear
	var keep := {"flags": Game.flags.duplicate(true), "inv": Game.inv.duplicate(true), "energy": Game.energy, "xp": Game.knit_xp, "happy": Game.happiness,
		"clock": Game.time_running, "cd": m.cam_dist, "pos": m.player.position, "sweaters": Game.sweaters.size(), "hour": Game.hour}
	m.hud.hide_dialogue()
	m.hud.tip_panel.visible = false
	Game.time_running = false
	Game.hour = 11.0
	Game.flags.erase("knitwear")
	Game.flags.erase("knit_worn")
	var chair = null
	for f in m.furniture:
		if is_instance_valid(f) and f.item_id == "rocking_chair":
			chair = f
	var ids := func() -> Array: return m._actions_for(chair).map(func(a): return str(a["id"])) if chair else []
	# out of the game for now (Knitwear.on false): a save that has them shows and does nothing
	var was_on: bool = Knitwear.on
	Knitwear.on = false
	Game.flags["act1_done"] = true
	Game.flags["knitwear"] = {"hat": [{"q": 5, "colour": "#c0261d", "trim": "#f1e3c2"}], "gloves": [{"q": 5, "colour": "#c0261d", "trim": "#f1e3c2"}]}
	Game.flags["knit_worn"] = {"hat": {"q": 5, "colour": "#c0261d", "trim": "#f1e3c2"}, "gloves": {"q": 5, "colour": "#c0261d", "trim": "#f1e3c2"}}
	kw.update()
	await m._wait(0.2)
	var off_rows: Array = (ids.call() as Array).filter(func(i): return str(i).begins_with("knit_wear"))
	var off_nodes: bool = m.player.body.skeleton.get_node_or_null("KnitHat") != null
	m._check("knitwear: switched off, a save wearing a Legendary hat and gloves has no rows to knit them (%s) or wear them (%d), nothing on her (%s) and no power (%s)" % [str(off_rows), kw.wardrobe_rows().size(), not off_nodes, str([Game.energy_cost_mult, Game.work_time_mult, Game.knit_warmth])],
		off_rows.is_empty() and kw.wardrobe_rows().is_empty() and not off_nodes and [Game.energy_cost_mult, Game.work_time_mult, Game.knit_warmth] == [1.0, 1.0, 0.0] and not kw.action("wear_knit:hat"))
	Knitwear.on = true # the rest checks them as built, for when they come back
	Game.flags.erase("knitwear")
	Game.flags.erase("knit_worn")
	kw.update()
	Game.flags.erase("act1_done")
	var early: Array = ids.call()
	Game.flags["act1_done"] = true
	var late: Array = ids.call()
	m._check("knitwear: no hat or gloves on the chair during Act 1's guided part, both after it (%s)" % str(late.filter(func(i): return str(i).begins_with("knit_wear"))),
		not early.has("knit_wear:hat") and late.has("knit_wear:hat") and late.has("knit_wear:gloves"))
	# --- a hat
	kw.update()
	var plain := [Game.energy_cost_mult, Game.work_time_mult, Game.knit_warmth]
	Game.inv["wool"] = 10
	m.player.position = Vector3(8.0, 0, 12.0) # out of doors
	var warm0: float = m.warmth_target()
	var q: int = kw.knitted("hat", 3)
	kw.update()
	await m._wait(0.3)
	var hat_mult: float = Game.energy_cost_mult
	Game.energy = 80.0
	Game.use_energy(10.0)
	var cost := 80.0 - Game.energy
	var want_cost: float = 10.0 * Game.ENERGY_DRAIN * float(kw.kind("hat")["by_quality"][2])
	var hat_node = m.player.body.skeleton.get_node_or_null("KnitHat")
	m._check("knitwear: with nothing on nothing changes (%s); a %s hat takes 2 wool (%d left), goes on (on her Head bone: %s) and 10 energy of work costs %.2f (%.2f)" % [str(plain), KnitGame.rarity_name(q), Game.count("wool"), hat_node != null, cost, want_cost],
		plain == [1.0, 1.0, 0.0] and q == 3 and Game.count("wool") == 8 and int(kw.worn("hat").get("q", 0)) == 3 and hat_node != null and absf(cost - want_cost) < 0.01 and hat_mult < 1.0)
	m.player.position = Vector3(8.0, 0, 12.0) # out in the yard, in the light
	await m._wait(0.6)
	var c1 := _front_cam(m, m.player, 2.2, 1.45)
	await m._wait(0.5)
	await m._shot("88_knit_hat.png")
	c1.global_position = m.player.global_position + Vector3(0, 1.5, 0) - m.player.body.global_transform.basis.x * 2.2
	c1.look_at(m.player.global_position + Vector3(0, 1.45, 0), Vector3.UP)
	await m._wait(0.3)
	await m._shot("88_knit_hat_side.png")
	c1.queue_free()
	m.cam.current = true
	# --- gloves
	var q2: int = kw.knitted("gloves", 4)
	kw.update()
	await m._wait(0.3)
	m.player.start_activity("Shearing", 2.0, func(): pass)
	var total: float = m.player._activity_total
	m.player.cancel_activity()
	m.player.start_activity("Resting", 2.0, func(): pass)
	var rest: float = m.player._activity_total
	m.player.cancel_activity()
	var sk: Skeleton3D = m.player.body.skeleton
	var mittens := 0
	for b in ["LeftHand", "RightHand"]:
		if sk.get_node_or_null("KnitGlove" + b) != null:
			mittens += 1
	var warm1: float = m.warmth_target()
	m._check("knitwear: %s gloves make 2 s of shearing take %.2f s and leave a rest alone (%.1f s); a mitten on each hand (%d); hat and gloves warm her (%.0f to %.0f)" % [KnitGame.rarity_name(q2), total, rest, mittens, warm0, warm1],
		q2 == 4 and absf(total - 2.0 * float(kw.kind("gloves")["by_quality"][3])) < 0.01 and absf(rest - 2.0) < 0.01 and mittens == 2 and warm1 > warm0 + 5.0)
	var c2 := _front_cam(m, m.player, 2.6, 1.0)
	await m._wait(0.5)
	await m._shot("88_knit_gloves.png")
	c2.queue_free()
	m.cam.current = true
	m._check("knitwear: neither is in her bag or among her sweaters (%d sweaters, %s)" % [Game.sweaters.size(), str(Game.inv.keys())],
		Game.sweaters.size() == int(keep["sweaters"]) and not Game.inv.has("hat") and not Game.inv.has("gloves"))
	# a worse one is kept, not worn
	kw.knitted("hat", 1)
	m._check("knitwear: a plainer hat is kept (%d hats) and the better one stays on (%d stars)" % [kw.owned("hat").size(), int(kw.worn("hat").get("q", 0))], kw.owned("hat").size() == 2 and int(kw.worn("hat").get("q", 0)) == 3)
	# --- the wardrobe takes them off and puts them on
	var wp = m._wardrobe_piece()
	if wp:
		var rows: Array = m._actions_for(wp).map(func(a): return str(a["id"]))
		m._perform(wp, "off_knit:hat")
		kw.update()
		await m._wait(0.2)
		var off_mult: float = Game.energy_cost_mult
		var gone: bool = m.player.body.skeleton.get_node_or_null("KnitHat") == null or m.player.body.skeleton.get_node_or_null("KnitHat").is_queued_for_deletion()
		var rows2: Array = m._actions_for(wp).map(func(a): return str(a["id"]))
		m._perform(wp, "wear_knit:hat")
		kw.update()
		await m._wait(0.2)
		m._check("knitwear: the wardrobe offers to take each off (%s); off, the hat's power goes (x%.2f) and it's off her head (%s); it offers it again (%s) and puts the best back (%d stars, x%.2f)" % [str(rows.filter(func(i): return "knit" in str(i))), off_mult, gone, rows2.has("wear_knit:hat"), int(kw.worn("hat").get("q", 0)), Game.energy_cost_mult],
			rows.has("off_knit:hat") and rows.has("off_knit:gloves") and absf(off_mult - 1.0) < 0.001 and gone and rows2.has("wear_knit:hat") and int(kw.worn("hat").get("q", 0)) == 3 and Game.energy_cost_mult < 1.0)
	# a real save and load
	var saved_txt := JSON.stringify(Game.to_dict())
	Game.flags.erase("knitwear")
	Game.flags.erase("knit_worn")
	kw.update()
	await m._wait(0.3)
	var bare: bool = absf(Game.energy_cost_mult - 1.0) < 0.001 and absf(Game.work_time_mult - 1.0) < 0.001
	Game.from_dict(JSON.parse_string(saved_txt) as Dictionary)
	kw.update()
	await m._wait(0.3)
	var hat_back = m.player.body.skeleton.get_node_or_null("KnitHat")
	m._check("knitwear: after a save and a load she still has them on (hat %d stars, gloves %d, powers x%.2f and x%.2f; bare in between %s) and they're on her again (hat %s)" % [int(kw.worn("hat").get("q", 0)), int(kw.worn("gloves").get("q", 0)), Game.energy_cost_mult, Game.work_time_mult, bare, hat_back != null],
		bare and int(kw.worn("hat").get("q", 0)) == 3 and int(kw.worn("gloves").get("q", 0)) == 4 and Game.energy_cost_mult < 1.0 and Game.work_time_mult < 1.0 and hat_back != null and kw.owned("hat").size() == 2)
	# she knits bare-handed
	m.player.start_activity("Knitting", 5.0, func(): pass)
	kw.update()
	var hidden := true
	for b in ["LeftHand", "RightHand"]:
		var g = m.player.body.skeleton.get_node_or_null("KnitGlove" + b)
		hidden = hidden and g != null and not g.visible
	m.player.cancel_activity()
	kw.update()
	m._check("knitwear: her mittens are off while she knits (%s)" % hidden, hidden)
	# as it was
	Game.flags = keep["flags"]
	Game.inv = keep["inv"]
	Game.energy = keep["energy"]
	Game.knit_xp = keep["xp"]
	Game.happiness = keep["happy"]
	Game.hour = keep["hour"]
	Game.time_running = keep["clock"]
	m.cam_dist = keep["cd"]
	m.player.position = keep["pos"]
	m.cam_target = m.player.position
	Knitwear.on = was_on
	kw.update()


## A camera in front of someone, for a picture of what they wear (free it and give main's back).
func _front_cam(m: Node, who: Node3D, dist: float, height: float) -> Camera3D:
	var cam2 := Camera3D.new()
	m.add_child(cam2)
	cam2.fov = 30.0
	var body: Node3D = who.body if who.get("body") != null else who
	var fwd: Vector3 = body.global_transform.basis.z.normalized()
	var mid: Vector3 = who.global_position + Vector3(0, height, 0)
	cam2.global_position = mid + fwd.rotated(Vector3.UP, 0.35) * dist + Vector3(0, 0.25, 0)
	cam2.look_at(mid, Vector3.UP)
	cam2.current = true
	return cam2
