extends RefCounted
## --only=finale: Act 4, "Cast Off" (scripts/finale.gd, data/finale.json, data/scenes/act4.scene,
## data/goals_act4.json). From a bare Act 4 state: Barbara's row and Gran's last letter (the bell
## handed over too); the floorboard by Gran's chair; the giant at the pass; the bell rung on the farm
## and at noon (hints, no lamb) and at dawn in the vale (the Everlamb comes, restyled and glowing);
## combing three everfleece; the God Sweater knitted in the game at its hardest, then again on
## autopilot after a first go; the porch choice down every ending from one saved state (wear: exactly
## 10% of her coins kept, 25; fold: 100, the next morning on the porch with control back; give to
## Rebecca; give to Lily when the children stayed small; "Not tonight"); "Remember…"; every Act 4
## scene played to its end under three flag sets; every speaker has a portrait; the Objectives line
## at each step. Saves 99_finale_letter.png, 99_finale_lamb.png, 99_finale_knit.png,
## 99_finale_porch.png and 99_finale_card.png. Leaves flags, coins, act, day, hour and her place as it found them.

const Finale = preload("res://scripts/finale.gd")
const Story = preload("res://scripts/story.gd")

var m: Node
var fin: Node


func _until_free(limit: float) -> bool:
	var t := 0.0
	while (m.story.is_playing() or fin.card_open or fin._knitting) and t < limit:
		await m._wait(0.1)
		t += 0.1
	return t < limit


func _obj() -> String:
	var o: Array = fin.objectives()
	return str(o[0]["id"]) if not o.is_empty() else ""


func _ids(rows: Array) -> Array:
	return rows.map(func(r): return str(r["id"]))


func run(main: Node) -> void:
	m = main
	fin = m.finale
	var keep := {"flags": Game.flags.duplicate(true), "coins": Game.coins, "act": Game.act, "day": Game.day, "hour": Game.hour,
		"clock": Game.time_running, "pos": m.player.position, "sweaters": Game.sweaters.size(), "xp": Game.knit_xp}
	Game.time_running = false
	Finale.on = true
	m.story.auto = true
	for k in Game.flags.keys():
		if str(k).begins_with("a4_") or str(k) in ["has_bell", "needles_evergreen", "a2_truth_told", "a3_children_choice"]:
			Game.flags.erase(k)
	Game.set_flag("act1_done")
	Game.act = 4
	Game.hour = 11.0
	await m._wait(1.2)
	m._check("Act 4 starts the finale (a4_started, a2_truth_told set for a save that skipped it, age %d)" % Game.age(),
		Game.flag("a4_started") == true and Game.flag("a2_truth_told") == true and Game.age() == 100)
	var errs: Array = Story.errors.filter(func(e): return "act4" in str(e))
	m._check("act4.scene reads without errors (%s)" % str(errs), errs.is_empty())
	m._check("the Objectives point at Barbara first (%s)" % _obj(), _obj() == "a4_letter" and fin.objectives()[0]["target"] == m._villager("barbara"))

	# 1. the letter
	var barbara = m._villager("barbara")
	m._check("Barbara's menu has the letter row", "a4_letter" in _ids(m._villager_actions(barbara)))
	m._villager_action(barbara, "a4_letter")
	await m._wait(1.0)
	await m._shot("99_finale_letter.png")
	var ended := await _until_free(40.0)
	m._check("the letter scene ends (a4_gran_letter, has_bell, %s)" % str(ended), ended and Game.flag("a4_gran_letter") == true and Game.flag("has_bell") == true)
	m._check("Barbara's row is gone once read", not "a4_letter" in _ids(m._villager_actions(barbara)))

	# 2. the floorboard
	m._check("the Objectives point at the floorboard (%s)" % _obj(), _obj() == "a4_floor" and fin.spot != null)
	m._check("the floorboard sits by a rocking chair", fin.spot != null and fin.chair != null and str(fin.chair.get("item_id")) == "rocking_chair")
	m._check("its menu lifts the board", "a4_lift" in _ids(fin.spot.ke_actions()))
	fin.spot.ke_action("a4_lift")
	ended = await _until_free(20.0)
	m._check("Gran's needles found (a4_needles, needles_evergreen)", ended and Game.flag("a4_needles") == true and Game.flag("needles_evergreen") == true)

	# 3. the vale, the giant, the bell
	m._check("the Objectives send her to the vale (%s)" % _obj(), _obj() == "a4_vale" and fin.in_vale(fin.objectives()[0]["target"]))
	fin.ring(m.player.position, 5.5)
	m._check("rung on the farm: the place hint, no lamb (%s)" % fin.last_hint, fin.last_hint == "place" and fin.lamb == null)
	var vs: Vector3 = fin.vale_spot()
	m.player.path = []
	m.player.position = vs
	m.cam_target = vs
	await m._wait(1.5)
	m._check("the giant meets her at the pass", Game.flag("a4_giant_met") == true)
	ended = await _until_free(30.0)
	m._check("the giant's scene ends", ended)
	m._check("the ground ring in the vale has the bell", "a4_ring" in _ids(fin._ground_rows(vs)) or (m.get("quests") != null and m.quests.has_signal("rang")))
	Game.hour = 12.0
	fin._ground_action("a4_ring", vs)
	m._check("rung at noon: the hour hint, no lamb (%s)" % fin.last_hint, fin.last_hint == "hour" and fin.lamb == null)
	Game.hour = 5.5
	fin._ground_action("a4_ring", vs)
	m._check("rung at dawn: the Everlamb comes", fin.last_hint == "came" and fin.lamb != null)
	var lamb = fin.lamb
	var restyled := false
	if lamb != null:
		for c in lamb.get_children():
			if c is Node3D and c.scale.x < 0.9 and c.scale.x > 0.3:
				restyled = true
	m._check("it is the lamb restyled small, with the five-star glow", restyled and lamb.glows())
	var t := 0.0
	while lamb.arriving and t < 20.0:
		await m._wait(0.1)
		t += 0.1
	var cd: float = m.cam_dist
	m.cam_dist = 9.0 # close in: from the game's usual height a lamb at dawn is a speck
	m.cam_target = m.player.position
	await m._wait(0.9)
	await m._shot("99_finale_lamb.png")
	m.cam_dist = cd
	ended = await _until_free(30.0)
	m._check("it walks up to her and its scene plays to the end", not lamb.arriving and ended and Game.flag("seen_a4_everlamb") == true)
	m._check("the Objectives say comb it (%s)" % _obj(), _obj() == "a4_comb")
	m._check("its menu combs it", "a4_comb" in _ids(lamb.ke_actions()))
	lamb.ke_action("a4_comb")
	ended = await _until_free(20.0)
	m._check("three everfleece (%s)" % str(Game.flags.get("a4_everfleece")), ended and int(Game.flags.get("a4_everfleece", 0)) == 3)
	fin.ring(vs, 5.6)
	m._check("rung again: it doesn't come twice (%s)" % fin.last_hint, fin.last_hint == "done")

	# 4. the knit
	m.player.position = fin.chair.global_position + Vector3(0, 0, 1.2)
	m.cam_target = m.player.position
	Game.hour = 20.0
	m._check("the Objectives say knit (%s)" % _obj(), _obj() == "a4_knit")
	m._check("the floorboard offers the God Sweater", "a4_knit" in _ids(fin.spot.ke_actions()))
	var sw0: int = Game.sweaters.size()
	fin.spot.ke_action("a4_knit")
	await m._wait(0.8)
	m._check("the knitting game opens at its hardest, on the hardest song (level %d, %s)" % [m.knit.level, Finale.hardest_song()], m.knit.active and m.knit.level == 6)
	await m._shot("99_finale_knit.png")
	ended = await _until_free(120.0)
	m._check("knitted: a4_god_sweater, %s stars, its scene ended" % str(Game.flags.get("a4_knit_stars")), ended and Game.flag("a4_god_sweater") == true and Game.flag("seen_a4_knit_done") == true)
	m._check("it isn't an ordinary sweater (bag %d -> %d)" % [sw0, Game.sweaters.size()], Game.sweaters.size() == sw0)
	m._check("main's knit handler is wired back", m.knit.finished.is_connected(m._on_knit_finished) and not m.knit.finished.is_connected(fin._on_knit))
	Game.flags.erase("a4_god_sweater")
	fin.spot.ke_action("a4_knit")
	await m._wait(0.5)
	m._check("a second go may be skipped (autopilot)", m.knit.active and int(m.knit.state) == 5 or Game.flag("a4_god_sweater") == true)
	ended = await _until_free(60.0)
	m._check("autopilot knits it too", ended and Game.flag("a4_god_sweater") == true)
	# 4b. the goodbyes: the porch waits for five closing talks (or six days after the knit)
	for id in Finale.GOODBYES:
		Game.flags.erase("seen_" + str(id))
	Game.flags["a4_god_day"] = Game.day
	var otext: String = str(fin.objectives()[0]["text"]) if not fin.objectives().is_empty() else ""
	m._check("the Objectives say goodbyes first (%s: '%s')" % [_obj(), otext], _obj() == "a4_goodbyes" and "0 of 5" in otext and fin.objectives()[0]["target"] != null)
	Game.hour = 18.5
	var prow: Array = fin.spot_rows().filter(func(r): return str(r["id"]) == "a4_porch")
	m._check("the porch row is greyed with the reason (%s)" % str(prow), not prow.is_empty() and not bool(prow[0].get("enabled", true)) and "goodbyes" in str(prow[0].get("sub", "")))
	fin.begin_choice()
	m._check("the choice doesn't start before the goodbyes", not m.story.is_playing())
	Game.flags["a4_god_day"] = Game.day - 6
	m._check("six days after the knit it may (never a deadlock)", fin.goodbyes_ok())
	Game.flags["a4_god_day"] = Game.day
	var heard: Array = []
	for vid in ["wren", "rowan", "lars", "gary", "giorgio", "sabrina"]:
		if fin.goodbyes() >= 5:
			break
		Game.day += 1 # one closing talk a day (@daily)
		var v = m._villager(vid)
		m._villager_action(v, "talk")
		heard.append(m.story.playing)
		await _until_free(30.0)
		m.hud.hide_dialogue()
	m._check("five goodbyes heard by talking (%s), one a day: %d" % [str(heard), fin.goodbyes()], fin.goodbyes() >= 5)
	m._check("the Objectives say the porch (%s)" % _obj(), _obj() == "a4_porch")

	# 5. the choice, down every ending from one saved state
	var pre: Dictionary = Game.flags.duplicate(true)
	var day0: int = Game.day
	var cases := [["later", 3, false], ["wear", 0, false], ["fold", 1, false], ["give", 2, false], ["lily", 3, true]]
	var shot_porch := false
	for cs in cases:
		Game.flags = pre.duplicate(true)
		Game.day = day0
		Game.coins = 12345
		Game.hour = 18.5
		if cs[2]:
			Game.flags["a3_children_choice"] = "stay"
		fin.start()
		m.player.position = fin.porch()
		m.story.auto_choices = [cs[1]]
		fin.hold_card = cs[0] in ["wear", "fold", "give"]
		fin.begin_choice()
		if not shot_porch:
			await m._wait(1.6)
			await m._shot("99_finale_porch.png")
			shot_porch = true
		if cs[0] in ["wear", "fold", "give"]:
			var tt := 0.0
			while not fin.card_open and tt < 120.0:
				await m._wait(0.1)
				tt += 0.1
			m._check("the %s card comes up (after %.1f s)" % [cs[0], tt], fin.card_open)
			await m._wait(0.8)
			await m._shot("99_finale_card.png" if cs[0] == "wear" else "99_finale_card_%s.png" % cs[0]) # awaited: without it the card was closed before the frame was taken
			fin.hold_card = false
			fin.close_card()
			await m._wait(0.3) # the card's own loop ends on the next frame and then "Keep playing" runs
		ended = await _until_free(60.0)
		match cs[0]:
			"later":
				m._check("'Not tonight' changes nothing", ended and fin.ending() == "" and Game.coins == 12345)
			"wear":
				m._check("wear: 10%% kept exactly (%d), %s given, 25 again (%d)" % [Game.coins, str(Game.flags.get("a4_paid")), Game.age()],
					ended and fin.ending() == "wear" and Game.coins == 1234 and int(Game.flags.get("a4_paid", 0)) == 11111 and Game.age() == 25)
				m._check("the ending scene played, and 'Remember' offers it again", Game.flag("seen_a4_end_wear") == true and "a4_remember_wear" in _ids(fin.spot.ke_actions()))
				fin.choose("wear")
				m._check("it is never taken twice (%d)" % Game.coins, Game.coins == 1234)
				fin.spot.ke_action("a4_remember_wear")
				ended = await _until_free(30.0)
				m._check("'Remember' replays it and takes nothing (%d)" % Game.coins, ended and Game.coins == 1234)
			"fold":
				m._check("fold: a hundred, coins kept (%d, %d)" % [Game.age(), Game.coins], ended and fin.ending() == "fold" and Game.age() == 100 and Game.coins == 12345)
				m._check("Keep playing: the next morning on the porch, control back (day %d -> %d)" % [day0, Game.day],
					Game.day == day0 + 1 and not m.story.is_playing() and not fin.card_open and Vector2(m.player.position.x, m.player.position.z).distance_to(fin.porch2()) < 1.0)
			"give":
				m._check("give: to Rebecca, she stays 100", ended and fin.ending() == "give" and str(Game.flags.get("a4_given_to")) == "rebecca" and Game.age() == 100 and Game.flag("deed_gave_rebecca") == true)
			"lily":
				m._check("give, the hidden option: to Lily", ended and fin.ending() == "give" and str(Game.flags.get("a4_given_to")) == "lily" and Game.flag("deed_gave_lily") == true)
		m._check("the Objectives are done after '%s' (%s)" % [cs[0], _obj()], cs[0] == "later" or _obj() == "")
	m.act_frame.apply_model()

	# 6. every Act 4 scene to its end, under three flag sets
	var ids: Array = Story.scenes().keys().filter(func(k): return str(k).begins_with("a4_"))
	ids.sort()
	var sets := [{}, {"a3_reconciled": true, "a3_wren_rests_yes": true, "a3_mayor": true, "a3_partner_ages_yes": true, "a4_end_wear": true, "a4_kids_grew": true, "a4_knit_great": true, "a3_lars_knows": true, "a3_gary_clerk": true, "deed_mayors_feast": true, "a3_sabrina_reader": true, "a3_rowan_tried": true},
		{"a4_end_give": true, "a4_gave_lily": true, "a4_kids_stay": true, "a4_knit_poor": true, "partner": "rowan"}]
	var bad: Array = []
	for st in sets:
		for id in ids:
			Game.flags = pre.duplicate(true)
			for k in st:
				Game.flags[k] = st[k]
			m.story.auto_choices = [0]
			fin.prime(str(id))
			m.story.play(str(id))
			var ok := await _until_free(40.0)
			if not ok:
				bad.append(id)
				m.story.playing = ""
	m._check("every Act 4 scene (%d) ends under three flag sets (stuck: %s)" % [ids.size(), str(bad)], bad.is_empty() and ids.size() >= 30)
	var missing: Array = []
	for id in ids:
		for op in Story.scenes()[id]["ops"]:
			if str(op.get("op")) == "say" and str(op["who"]) != "" and str(op["who"]) != "gran" \
					and not ResourceLoader.exists("res://assets/portraits/%s_neutral.png" % ("nora" if op["who"] == "nora" else str(op["who"]))):
				if not str(op["who"]) in missing:
					missing.append(str(op["who"]))
	m._check("every Act 4 speaker has a portrait (missing: %s)" % str(missing), missing.is_empty())
	var leftover: Array = []
	for line in m.story.shown:
		if "{" in str(line):
			leftover.append(line)
	m._check("no unfilled {token} in any line shown (%s)" % str(leftover.slice(0, 2)), leftover.is_empty())

	# leave it as it was
	fin._drop_lamb()
	Game.flags = keep["flags"]
	Game.coins = keep["coins"]
	Game.act = keep["act"]
	Game.day = keep["day"]
	Game.hour = keep["hour"]
	Game.time_running = keep["clock"]
	m.player.position = keep["pos"]
	m.act_frame.apply_model()
	Finale.on = false
	m.story.auto_choices = []
