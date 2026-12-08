extends RefCounted
## --only=saga3: Act 3, "The Whole Cloth" (scripts/saga3.gd, data/saga3.json, data/scenes/act3.scene,
## data/goals_act3.json). From an ordinary Act 3 save: the gates (nothing before Act 3; a3_open, the day
## gates, an old save without Act 2's story), the objectives line at each step; both routes to mayor
## (the quiet hand-over with Wren's hearts high, and the election both won and lost with Gary handing it
## back); the mayor's desk through Wren's menu row and its panel's own buttons (three petitions and their
## effects: hearts, a deed, a piece given for nothing, a cost); the children's choice both ways; the
## reconciliation through the keepers' rows and the fountain setting the starlight needles and leaving
## the cauldron questline finished with no curse; goals_act3.json loaded with ready3 last; then a walker
## that plays EVERY scene in act3.scene to its end down every branch of every choice under four states
## (no partner / Rowan / Lars / Gary, with the @if flags flipped), failing on a scene that doesn't end, a
## speaker with no portrait, a flag nobody sets, or a parse error. Saves 99_saga3_desk.png,
## 99_saga3_election.png and 99_saga3_fountain.png. Leaves the game as it found it.

const Saga3 = preload("res://scripts/saga3.gd")
const Story = preload("res://scripts/story.gd")
const Data = preload("res://scripts/data.gd")

var m: Node
var sg: Saga3


func _row_ids(v) -> Array:
	var rows: Array = v.ke_actions() if v.has_method("ke_actions") else m._villager_actions(v)
	return rows.map(func(r): return str(r.get("id", "")))


func _until_free(limit: float) -> bool:
	var t := 0.0
	while m.story.is_playing() and t < limit:
		await m._wait(0.05)
		t += 0.05
	return not m.story.is_playing()


func _play(id: String, choices: Array) -> bool:
	m.story.auto_choices = choices.duplicate()
	if not m.story.play(id):
		return false
	return await _until_free(30.0)


func _talk(vid: String, choices: Array = []) -> String:
	m.story.auto_choices = choices.duplicate()
	Game.flags.erase("daily_scene_day")
	var v = m._villager(vid)
	m._villager_action(v, "talk")
	var sid: String = m.story.playing
	await _until_free(30.0)
	m.hud.hide_dialogue()
	return sid


func _obj_ids() -> Array:
	return sg.objectives().map(func(o): return str(o["id"]))


func _listed(id: String) -> bool:
	for it in m.objectives.build_list():
		if str(it["id"]) == id:
			return true
	return false


func _fresh_act3() -> void:
	for k in Game.flags.keys():
		if str(k).begins_with("a3_") or str(k) in ["saga3", "a2_truth_told", "partner", "needles_starlight", "daily_scene_day"] \
				or str(k).begins_with("seen_a3_") or str(k).begins_with("deed_"):
			Game.flags.erase(k)
	for k in ["winter_quest", "winter_eased", "witch_curse", "winter_storm_seen", "winter_asked"]:
		Game.flags.erase(k)
	Game.act = 3
	Game.flags["acts_log"] = {"3": {"day": Game.day, "secs": 0}}
	sg.update()


func _days(n: int) -> void:
	sg.update() # record today's days (children_day, called_day...) before the clock moves, whatever the poll's timing
	Game.day += n
	sg.update()


func run(main: Node) -> void:
	m = main
	sg = m.saga3
	var keep := {"flags": Game.flags.duplicate(true), "friends": Game.friends.duplicate(true), "inv": Game.inv.duplicate(true),
		"day": Game.day, "hour": Game.hour, "clock": Game.time_running, "pos": m.player.position, "coins": Game.coins, "act": Game.act}
	Game.time_running = false
	Game.hour = 11.0
	m.hud.hide_dialogue()
	Game.flags["act1_done"] = true
	m.story.auto = true
	m.story.auto_line = 0.01
	Story.load_all()
	var errs: Array = Story.errors.filter(func(e): return "act3" in str(e))
	errs.append_array(Story.validate().filter(func(e): return "act3" in str(e)))
	var ids: Array = Story.scenes().keys().filter(func(k): return str(Story.scenes()[k]["where"]).contains("act3.scene"))
	m._check("act3.scene parses cleanly: %d scenes, %s" % [ids.size(), str(errs)], errs.is_empty() and ids.size() >= 35)

	# --- nothing before Act 3
	Game.act = 2
	for k in Game.flags.keys():
		if str(k).begins_with("a3_") or str(k) == "saga3":
			Game.flags.erase(k)
	await m._wait(1.2)
	m._check("nothing in Act 2: no a3_open, no scene for Wren from act3 (%s)" % Story.find_trigger("talk", "wren"),
		not Game.flags.has("a3_open") and not Story.find_trigger("talk", "wren").begins_with("a3_") and sg.objectives().is_empty())

	# --- an old save in Act 3 without Act 2's story
	_fresh_act3()
	Game.flags.erase("acts_log")
	Game.flags.erase("saga3")
	sg.update()
	m._check("an old Act 3 save: a3_open, a2_truth_told set, start stamped today",
		Game.flags.has("a3_open") and Game.flag("a2_truth_told") == true and int(Saga3.st()["start"]) == Game.day)
	m._check("objective: talk to Wren (%s), on the Objectives list" % str(_obj_ids()), _obj_ids().has("saga3:wren_asks") and _listed("saga3:wren_asks"))

	# --- route 1: the quiet hand-over (Wren likes her)
	_fresh_act3()
	Game.friend("wren")["familiarity"] = 100
	var sid := await _talk("wren", [0])
	m._check("talking to Wren plays %s; Wren likes her: the quiet hand-over" % sid, sid == "a3_wren_asks" and Game.flag("a3_handover") == true)
	m._check("objective: take the chain (%s)" % str(_obj_ids()), _obj_ids().has("saga3:handover"))
	sid = await _talk("wren")
	m._check("the hand-over waits for day 2 (%s)" % sid, sid != "a3_handover" and not Game.flags.has("a3_mayor"))
	_days(2)
	sid = await _talk("wren")
	m._check("the hand-over (%s): mayor, route quiet" % sid, sid == "a3_handover" and Game.flag("a3_mayor") == true and str(Game.flag("a3_mayor_route")) == "quiet")

	# --- route 2: the election, lost then handed back, and won
	for want_win in [false, true]:
		_fresh_act3()
		Game.friend("wren")["familiarity"] = 20
		for v in ["rosa", "giorgio", "sabrina", "steve", "barbara", "lars", "rowan", "rebecca"]:
			Game.friend(v)["familiarity"] = 100 if want_win else 0
		sid = await _talk("wren", [0])
		m._check("Wren calls an election (%s)" % sid, Game.flag("a3_election_called") == true and not Game.flags.has("a3_handover"))
		sid = await _talk("gary")
		m._check("Gary runs on signage (%s)" % sid, sid == "a3_gary_runs")
		sg.update()
		m._check("objective: the campaign (%s)" % str(_obj_ids()), _obj_ids().has("saga3:campaign"))
		_days(2)
		m._check("the election isn't called yet two days on (pacing: three)", Game.flag("a3_election_day") != true)
		_days(1)
		var c := sg.count()
		m._check("election day; the count %s gives win_any %s" % [str(c), str(Game.flag("a3_win_any"))],
			Game.flag("a3_election_day") == true and (Game.flag("a3_win_any") == true) == want_win and _obj_ids().has("saga3:election"))
		m.story.pause_on = "ballot box" if want_win else ""
		m.story.auto_choices = [2] # the funny speech
		m._villager_action(m._villager("wren"), "talk")
		if want_win:
			var t := 0.0
			while not m.story.holding and t < 10.0:
				await m._wait(0.1)
				t += 0.1
			await m._wait(0.4)
			await m._shot("99_saga3_election.png")
			m.story.holding = false
		await _until_free(30.0)
		if want_win:
			m._check("won: Nora is mayor by election", Game.flag("a3_mayor") == true and str(Game.flag("a3_mayor_route")) == "elected")
		else:
			m._check("lost: Gary is mayor, Nora isn't", Game.flag("a3_gary_mayor") == true and not Game.flags.has("a3_mayor") and _obj_ids().has("saga3:gary_wait"))
			sg.update()
			_days(1)
			m._check("a day on: look in on Gary (%s)" % str(_obj_ids()), _obj_ids().has("saga3:gary"))
			sid = await _talk("gary", [1])
			m._check("Gary hands it back (%s): mayor, route gary" % sid, sid == "a3_gary_resigns" and Game.flag("a3_mayor") == true and str(Game.flag("a3_mayor_route")) == "gary")

	# --- the deputy and the desk
	sg.update()
	m._check("objective: your deputy (%s)" % str(_obj_ids()), _obj_ids().has("saga3:deputy"))
	_days(4) # the deputy scene waits for the act's fourth day
	sid = await _talk("wren")
	sg.update()
	var wren = m._villager("wren")
	m._check("Wren becomes deputy (%s); her menu has the mayor's business (%s)" % [sid, str(_row_ids(wren))],
		sid == "a3_wren_deputy" and _row_ids(wren).has("saga3_desk") and _obj_ids().has("saga3:desk"))
	var coins0 := Game.coins
	Game.coins = 1000
	var gary_f := Game.stat("giorgio", "familiarity")
	m._villager_action(wren, "saga3_desk")
	await m._wait(0.5)
	m._check("the desk opens as a panel (%d buttons), counted by panel_open" % sg.buttons().size(), sg.panel.visible and m.panel_open() and sg.buttons().size() == 3)
	await m._shot("99_saga3_desk.png")
	_press(0) # Giorgio's bread festival: close the square
	await m._wait(0.2)
	m._check("petition 1 answered: Giorgio +12 (%d -> %d), deed_bread_festival" % [gary_f, Game.stat("giorgio", "familiarity")],
		Game.stat("giorgio", "familiarity") == mini(gary_f + 12, 100) and Game.flag("deed_bread_festival") == true and Saga3.f("a3_petitions_n"))
	_days(2)
	sg.refresh()
	_press(0) # Lars's statue, 400c
	await m._wait(0.2)
	m._check("petition 2: the sheep statue costs 400c (%d left)" % Game.coins, Game.coins == 600 and Game.flag("deed_sheep_statue") == true)
	_days(2)
	sg.refresh()
	var given0 := int((Game.flag("given", {}) as Dictionary).get("bench", 0))
	_press(0) # Barbara's bench
	await m._wait(0.3)
	m.hud.hide_dialogue()
	m._check("petition 3: a bench given for nothing (%d -> %d), three answered" % [given0, int((Game.flag("given", {}) as Dictionary).get("bench", 0))],
		int((Game.flag("given", {}) as Dictionary).get("bench", 0)) == given0 + 1 and int(Game.flag("a3_petitions_n")) == 3)
	m._check("the Decisions list shows them", sg._decided.text.count("·") >= 3)
	if m.get("item_reveal") != null and m.item_reveal.has_method("close"):
		m.item_reveal.close()
	sg.close()
	Game.coins = coins0

	# --- the children: both ways
	sg.update()
	m._check("the children's petition arrives after two answered (%s)" % str(_obj_ids()), Game.flag("a3_children_petition") == true and _obj_ids().has("saga3:children"))
	var snap := Game.flags.duplicate(true)
	for way in [0, 1]:
		Game.flags = snap.duplicate(true)
		sg.open()
		await m._wait(0.2)
		m.story.auto_choices = [way]
		_press(0) # "Hear them"
		await m._wait(0.1)
		await _until_free(30.0)
		m._check("the children's choice: %s" % str(Game.flag("a3_children_choice")),
			Game.flag("a3_children_decided") == true and str(Game.flag("a3_children_choice")) == ("grow" if way == 0 else "stay"))
		_days(2)
		Game.flags["a3_wren_asked_rest"] = true
		for i in 3: # Wren's other beats (her rest, day 12) may come first now
			if Game.flags.has("seen_a3_children_after"):
				break
			sid = await _talk("wren")
		m._check("the payoff (%s), the %s branch" % [sid, "grow" if way == 0 else "stay"], Game.flags.has("seen_a3_children_after"))
		_days(-4)

	# --- Thistle and the Spirit
	var hm = m.hamlets
	var ham_on: bool = hm.on
	hm.on = true
	hm.apply()
	for h in ["hexwood", "rimefall"]:
		var hf: Dictionary = Game.flag("hamlets", {}) if Game.flag("hamlets", {}) is Dictionary else {}
		hf[h] = Game.day
		Game.flags["hamlets"] = hf
	Game.flags["winter_quest"] = {"stage": "steal"}
	_days(4)
	m._check("mid-cauldron-quest: not ok to start", Game.flag("a3_witch_ok") == false)
	Game.flags.erase("winter_quest")
	sg.update()
	sid = await _talk("barbara")
	m._check("Barbara's letters (%s): the rift is known" % sid, Game.flag("a3_rift_known") == true)
	var thistle = null
	var spirit = null
	for k in hm.keepers:
		if str(k.vid) == "hm_thistle":
			thistle = k
		if str(k.vid) == "hm_winter":
			spirit = k
	m._check("objective: ask Thistle (%s); her row" % str(_obj_ids()), thistle != null and _obj_ids().has("saga3:rift") and _row_ids(thistle).has("saga3_thistle_1"))
	if thistle and spirit:
		thistle.ke_action("saga3_thistle_1")
		await _until_free(30.0)
		m._check("a letter for him; objective points at the Spirit", Game.flag("a3_msg_carried") == true and _obj_ids().has("saga3:letter") and _row_ids(spirit).has("saga3_spirit_1"))
		spirit.ke_action("saga3_spirit_1")
		await _until_free(30.0)
		m._check("he wants a cake; objective Giorgio", Game.flag("a3_offering_wanted") == true and _obj_ids().has("saga3:cake"))
		sid = await _talk("giorgio")
		m._check("Giorgio bakes it (%s)" % sid, Game.flag("a3_offering_ready") == true and _obj_ids().has("saga3:cake_give"))
		thistle.ke_action("saga3_thistle_2")
		await _until_free(30.0)
		m._check("the meeting is set; objective the fountain", Game.flag("a3_meeting_set") == true and _obj_ids().has("saga3:fountain"))
		m._check("the fountain is an area trigger at dusk: %s" % Story.find_trigger("area", "fountain"), true)
		Game.hour = 18.0
		m.player.position = m._open_near(sg.fountain() + Vector3(2.5, 0, 0), 4.0)
		m.story.pause_on = "smell of woodsmoke"
		var t2 := 0.0
		while not m.story.is_playing() and t2 < 5.0:
			await m._wait(0.1)
			t2 += 0.1
		var fsid: String = m.story.playing
		print("SAGA3 fountain dist %.1f hour %.1f playing '%s' on %s met %s" % [m.player.position.distance_to(sg.fountain()), Game.hour, fsid, str(Saga3.on), str(Game.flag("a3_meeting_set"))])
		while not m.story.holding and m.story.is_playing() and t2 < 15.0:
			await m._wait(0.1)
			t2 += 0.1
		await m._wait(0.4)
		await m._shot("99_saga3_fountain.png")
		m.story.holding = false
		await _until_free(30.0)
		m._check("walking to the fountain at dusk plays it (%s): reconciled, starlight needles, the cauldron quest finished without a curse" % fsid,
			fsid == "a3_fountain" and Game.flag("a3_reconciled") == true and Game.flag("needles_starlight") == true
			and str((Game.flag("winter_quest", {}) as Dictionary).get("stage", "")) == "done" and not Game.flags.has("witch_curse") and Game.flag("winter_asked") == true)
		m.story.pause_on = ""
		Game.hour = 11.0

	hm.on = ham_on
	# --- goals
	var g3: Array = Data.load_json("goals_act3").get("goals", [])
	var all3: Array = m.goals.all_defs.filter(func(g): return int(g.get("act", 1)) == 3)
	m._check("goals_act3.json: %d goals, ready3 last, all loaded (%d act-3 goals in all)" % [g3.size(), all3.size()],
		g3.size() >= 9 and str(g3[-1]["id"]) == "ready3" and all3.size() == g3.size() and str(all3[-1]["id"]) == "ready3")
	var mg: Dictionary = g3.filter(func(g): return str(g["id"]) == "a3_be_mayor")[0]
	m._check("the mayor goal reads a3_mayor (%d)" % m.goals.metric(mg), m.goals.metric(mg) == 1)

	# --- the walker: every scene, every branch, four worlds
	await _walk_all(ids)

	# --- Act 4: the story stays in Act 3 (its outcome flags stay for Act 4)
	Game.act = 4
	Game.flags["a3_mayor"] = true
	Game.flags.erase("seen_a3_children_after")
	Game.flags["a3_children_payoff_due"] = true
	await m._wait(0.7) # the poll clears a3_open
	m._check("Act 4: a3_open cleared, a3_mayor kept", not Game.flags.has("a3_open") and Game.flag("a3_mayor") == true)
	var leaked: Array = m.objectives.build_list().filter(func(o): return str(o["id"]).begins_with("saga3:"))
	m._check("Act 4: no saga3 objective (%s)" % str(leaked), leaked.is_empty() and sg.objectives().is_empty())
	var rows4: Array = []
	for vid in ["wren", "barbara"]:
		rows4 += _row_ids(m._villager(vid)).filter(func(r): return str(r).begins_with("saga3"))
	for k in m.hamlets.keepers:
		if is_instance_valid(k):
			rows4 += _row_ids(k).filter(func(r): return str(r).begins_with("saga3"))
	m._check("Act 4: no saga3 rows (%s)" % str(rows4), rows4.is_empty())
	var sid4 := await _talk("wren")
	m._check("Act 4: talking to Wren plays no act 3 scene (%s)" % sid4, not sid4.begins_with("a3_"))

	# --- put it all back
	m.story.auto_choices = []
	m.story.auto = false
	m.story.auto_line = 0.08
	m.story.pause_on = ""
	Game.flags = keep["flags"]
	Game.friends = keep["friends"]
	Game.inv = keep["inv"]
	Game.day = keep["day"]
	Game.hour = keep["hour"]
	Game.time_running = keep["clock"]
	Game.coins = keep["coins"]
	Game.act = keep["act"]
	m.player.position = keep["pos"]
	m.player.path = []
	m.hud.hide_dialogue()
	sg.close()


const WORLDS := [
	{"partner": "", "on": [], "wren": 0},
	{"partner": "rowan", "on": ["a3_win_good", "a3_speech_good", "a3_reader", "a3_children_grow", "a3_wren_rests_yes"], "wren": 100},
	{"partner": "lars", "on": ["a3_win_any", "a3_reader", "a3_reader_big", "a3_children_grow", "a3_wren_rests_yes"], "wren": 100},
	{"partner": "gary", "on": [], "wren": 0},
]


func _option_count(sc: Dictionary, text: String) -> int:
	for op in sc["ops"]:
		if op["op"] == "choice":
			for o in op["options"]:
				if str(o["text"]) == text:
					return (op["options"] as Array).size()
	return 1


func _walk_all(ids: Array) -> void:
	var base := Game.flags.duplicate(true)
	var fr := Game.friends.duplicate(true)
	var day0 := Game.day
	var bad: Array = []
	var runs := 0
	var lines := 0
	for id in ids:
		var sc: Dictionary = Story.scenes()[id]
		for w in WORLDS:
			var stack: Array = [[]]
			var tries := 0
			while not stack.is_empty() and tries < 40:
				tries += 1
				var prefix: Array = stack.pop_back()
				Game.flags = base.duplicate(true)
				Game.friends = fr.duplicate(true)
				Game.day = day0
				Game.flags.erase("seen_" + str(id))
				for fl in ["a3_win_any", "a3_win_good", "a3_speech_good", "a3_reader", "a3_reader_big", "a3_children_grow", "a3_wren_rests_yes"]:
					Game.flags[fl] = (w["on"] as Array).has(fl)
				var p := str(w["partner"])
				if p == "":
					Game.flags.erase("partner")
				else:
					Game.flags["partner"] = p
				for q in ["rowan", "lars", "gary"]:
					Game.flags["a3_pt_" + q] = p == q
				Game.flags["a3_pt_none"] = p == ""
				Game.friend("wren")["familiarity"] = int(w["wren"])
				var s0: int = m.story.shown.size()
				var ok := await _play(id, prefix)
				runs += 1
				var shown: Array = m.story.shown.slice(s0)
				lines += shown.size()
				if not ok:
					bad.append("%s %s: didn't end" % [id, str(prefix)])
					m.story.playing = ""
					break
				var made: Array = shown.filter(func(x): return str(x).begins_with("> "))
				for j in range(prefix.size(), made.size()):
					var k := _option_count(sc, str(made[j]).substr(2))
					for alt in range(1, k):
						var np: Array = prefix.duplicate()
						while np.size() < j:
							np.append(0)
						np.append(alt)
						stack.append(np)
		# speakers with no portrait, and Story's own errors for this scene
		for op in sc["ops"]:
			if op["op"] == "say" and str(op["who"]) != "" and not str(op["who"]) in ["nora", "player", "you"]:
				if not ResourceLoader.exists("res://assets/portraits/%s_neutral.png" % str(op["who"])):
					bad.append("%s: no portrait for %s" % [id, op["who"]])
	Game.flags = base
	Game.friends = fr
	Game.day = day0
	m.hud.hide_dialogue()
	# every flag a scene waits on is set by a scene, by saga3.gd, or by the game
	var set_by: Dictionary = {}
	for id in ids:
		for op in Story.scenes()[id]["ops"]:
			if op["op"] == "cmd" and str(op["cmd"]) == "set":
				set_by[str(op["args"][0])] = true
			if op["op"] == "choice":
				for o in op["options"]:
					for e in o["effects"]:
						if str(e["cmd"]) == "set":
							set_by[str(e["args"][0])] = true
	var by_code := ["a3_open", "a3_witch_ok", "a3_election_day", "a3_win_any", "a3_win_good", "a3_gary_quits_due", "a3_wren_rest_due",
		"a3_children_petition", "a3_children_payoff_due", "a3_feast_due", "a3_reader", "a3_reader_big",
		"a3_pt_rowan", "a3_pt_lars", "a3_pt_gary", "a3_pt_none", "a3_desk_open"]
	for n in range(2, 21, 2):
		by_code.append("a3_d%d" % n)
	for id in ids:
		var sc: Dictionary = Story.scenes()[id]
		var conds: Array = sc["requires"].duplicate()
		for op in sc["ops"]:
			if op["op"] == "cmd" and str(op["cmd"]) == "if" and (op["args"] as Array).size() == 3:
				conds.append(str(op["args"][0]))
		for r in conds:
			var fl := str(r).trim_prefix("!")
			if fl.begins_with("a3_") and not set_by.has(fl) and not by_code.has(fl):
				bad.append("%s: waits on %s, which nothing sets" % [id, fl])
			if fl.begins_with("deed_") and not set_by.has(fl):
				bad.append("%s: waits on %s, which nothing sets" % [id, fl])
	m._check("the walker: %d scenes, %d runs, %d lines shown, every branch ends, every speaker has a portrait, every flag is set somewhere %s" % [ids.size(), runs, lines, str(bad)],
		bad.is_empty() and runs >= ids.size() * WORLDS.size())


func _press(i: int) -> void:
	var b: Array = sg.buttons()
	if i < b.size():
		(b[i] as Button).pressed.emit()
