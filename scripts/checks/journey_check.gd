extends RefCounted
## --only=journey: the later game played as a player gets it, with every module of 2026-12-08 on at
## once (Objectives, Empire goals, reputation, quests, Act 2's story, Act 3's frame, the finale; the
## tutorial off so it doesn't lead). From the end of Act 1: a few days of free play (Rowan's bell, the
## first coloured-animal hunt offered, litter, the reputation chip), the skip to Act 2 through the bed's
## row and acts.scene, Act 2's spine to Wren's confession and the moonstone needles, its goals met, the
## skip to Act 3 (its story is another agent's: its goals are marked done through the goal system), the
## skip to Act 4, the finale to the "fold" ending and "Keep playing", and a morning after. At each stage:
## no scene left playing, the top-right and top-left HUD not overlapping, at most six side objectives
## with quests and reputation one line each, a JSON save round trip, and a screenshot. Prints
## "JOURNEY objectives <stage>: ..." for a human to read the pacing. Saves 99_journey_*.png.

const Story = preload("res://scripts/story.gd")
const Saga2 = preload("res://scripts/saga2.gd")
const Saga3 = preload("res://scripts/saga3.gd")
const Finale = preload("res://scripts/finale.gd")
const Quests = preload("res://scripts/quests.gd")
const Reputation = preload("res://scripts/reputation.gd")
const Objectives = preload("res://scripts/objectives.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")
const Tutorial = preload("res://scripts/tutorial.gd")
const Furniture = preload("res://scripts/furniture.gd")

var m: Node
var toasts: Array = [] # [time, text]
var t0 := 0


func _until_free(limit: float) -> bool:
	var t := 0.0
	while t < limit and (m.story.is_playing() or m.act_frame.card_open or (m.finale != null and (m.finale.card_open or m.finale._knitting))):
		await m._wait(0.1)
		t += 0.1
	return t < limit


func _talk(vid: String) -> String:
	var v = m._villager(vid)
	if v == null:
		return ""
	m._villager_action(v, "talk")
	var sid: String = m.story.playing
	await _until_free(90.0)
	m.hud.hide_dialogue()
	return sid


func _ids(rows: Array) -> Array:
	return rows.map(func(r): return str(r.get("id", "")))


func _bed() -> Node:
	for f in m.furniture:
		if is_instance_valid(f) and f is Furniture and f.item_id == "bed":
			return f
	return null


func _next_day(hour := 9.0) -> void:
	Game.day += 1
	Game.hour = hour
	Game.day_started.emit(Game.day)
	await m._wait(1.2)
	await _until_free(90.0)
	m.hud.hide_dialogue()


func _rect(c) -> Rect2:
	if c == null or not is_instance_valid(c) or not (c is Control) or not (c as Control).is_visible_in_tree():
		return Rect2()
	return (c as Control).get_global_rect()


## Every stage: no scene left, the HUD corners clear of each other, the Objectives sane, a save round trip.
func _stage(name: String) -> void:
	await m._wait(0.6)
	var free: bool = not m.story.is_playing() and not m.act_frame.card_open
	m._check("journey %s: no scene left playing, she has control (story '%s', path ok)" % [name, m.story.playing], free)
	# the corners
	var parts := {"rep": m.reputation.chip if m.reputation != null else null, "coins": m.hud.coin_chip, "minimap": m.hud.minimap,
		"menu": m.hud.menu_btn, "objbox": m.objectives.box}
	var rects := {}
	for k in parts:
		var r := _rect(parts[k])
		if r.size != Vector2.ZERO:
			rects[k] = r
	var clash: Array = []
	var ks: Array = rects.keys()
	for i in ks.size():
		for j in range(i + 1, ks.size()):
			if (rects[ks[i]] as Rect2).grow(-1.0).intersects((rects[ks[j]] as Rect2).grow(-1.0)):
				clash.append("%s/%s" % [ks[i], ks[j]])
	var vp: Vector2 = m.get_viewport().get_visible_rect().size
	var off: Array = []
	for k in rects:
		var r: Rect2 = rects[k]
		if r.position.x < 0 or r.position.y < 0 or r.end.x > vp.x + 1 or r.end.y > vp.y + 1:
			off.append(k)
	m._check("journey %s: the HUD's corners don't overlap (%s shown; clash %s, off screen %s)" % [name, str(ks), str(clash), str(off)], clash.is_empty() and off.is_empty())
	# the Objectives
	var lst: Array = m.objectives.build_list()
	var mains: Array = lst.filter(func(o): return str(o.get("kind", "")) == "main")
	var sides: Array = lst.filter(func(o): return str(o.get("kind", "")) == "side")
	var top: Array = mains.slice(0, 3).map(func(o): return "[%s] %s" % [o["id"], o["text"]])
	var sl: Array = sides.map(func(o): return "[%s] %s" % [o["id"], o["text"]])
	print("JOURNEY objectives %s: day %d act %d | MAIN %s | SIDE %s" % [name, Game.day, Game.act, " || ".join(top), " || ".join(sl)])
	var qn: int = sides.filter(func(o): return str(o["id"]).begins_with("q_") or str(o["id"]).begins_with("quest")).size()
	var rn: int = sides.filter(func(o): return str(o["id"]).begins_with("rep")).size()
	var tn: int = sides.filter(func(o): return str(o["id"]).begins_with("talk:")).size()
	var story_ids := {2: "a2_", 4: "a4_"}
	var story_at := -1
	for i in mains.size():
		if story_ids.has(Game.act) and str(mains[i]["id"]).begins_with(story_ids[Game.act]) and not str(mains[i]["id"]).begins_with("goal:"):
			story_at = i
			break
	print("JOURNEY story main %s: at %d of %d mains (%s)" % [name, story_at, mains.size(), str(mains[story_at]["text"]) if story_at >= 0 else "-"])
	m._check("journey %s: a first main objective ('%s'); %d side lines, %d of them other than the 'talk to' list (at most 4; quests %d, reputation %d, each at most 1)" % [name, str(mains[0]["text"]) if not mains.is_empty() else "", sides.size(), sides.size() - tn, qn, rn],
		not mains.is_empty() and sides.size() - tn <= 4 and qn <= 1 and rn <= 1)
	# toasts in the last few seconds
	var recent: Array = toasts.filter(func(x): return Time.get_ticks_msec() - int(x[0]) < 4000)
	if recent.size() > 1:
		print("JOURNEY toasts %s: %s" % [name, str(recent.map(func(x): return x[1]))])
	# a save and load
	var d: Dictionary = Game.to_dict()
	var back = JSON.parse_string(JSON.stringify(d))
	var same := false
	if back is Dictionary:
		var keep: Dictionary = Game.flags.duplicate(true)
		Game.from_dict(back)
		await m._wait(0.5)
		var a: Dictionary = JSON.parse_string(JSON.stringify(Game.flags))
		var b: Dictionary = JSON.parse_string(JSON.stringify(keep))
		var diff: Array = []
		for k in a.keys() + b.keys():
			if k != "play_secs" and JSON.stringify(a.get(k)) != JSON.stringify(b.get(k)) and not k in diff:
				diff.append(k)
		same = diff.is_empty()
		if not same:
			print("JOURNEY save diff %s: %s" % [name, str(diff.map(func(k): return "%s: %s -> %s" % [k, str(b.get(k)).left(80), str(a.get(k)).left(80)]))])
	m._check("journey %s: a JSON save and load round-trips the flags" % name, same)
	m.cam_target = m.player.position
	await m._wait(0.3)
	await m._shot("99_journey_%s.png" % name)


func run(main: Node) -> void:
	m = main
	var keep := {"flags": Game.flags.duplicate(true), "day": Game.day, "hour": Game.hour, "coins": Game.coins, "clock": Game.time_running,
		"act": Game.act, "pos": m.player.position, "xp": Game.knit_xp, "friends": Game.friends.duplicate(true), "inv": Game.inv.duplicate(true)}
	var ons := [Objectives.on, EmpireGoals.on, Tutorial.on, Reputation.on, Quests.on, Saga2.on, Saga3.on, Finale.on]
	Objectives.on = true
	EmpireGoals.on = true
	Tutorial.on = false
	Reputation.on = true
	Quests.on = true
	Saga2.on = true
	Saga3.on = true
	Finale.on = true
	Game.time_running = false
	m.story.auto = true
	m.story.auto_line = 0.01
	m.hud.hide_dialogue()
	for k in Game.flags.keys():
		var s := str(k)
		if s.begins_with("a2_") or s.begins_with("a3_") or s.begins_with("a4_") or s.begins_with("seen_a") or s.begins_with("deed_") \
				or s in ["quests", "reputation", "has_bell", "needles_moonstone", "needles_starlight", "needles_evergreen", "partner", "act_ready", "empire_goals", "empire_stats", "acts_log", "gran_passed", "daily_scene_day"]:
			Game.flags.erase(k)
	Game.set_flag("act1_done")
	Game.act = 1
	Game.hour = 9.0
	Game.coins = 800
	m.goals.sync_act()
	await m._wait(1.0)

	# --- Act 1's free play
	await _stage("act1_day0")
	var rowan = m._villager("rowan")
	var rrows: Array = _ids(m._villager_actions(rowan))
	var bell_row := ""
	for r in rrows:
		if "bell" in str(r):
			bell_row = str(r)
	m._check("Rowan offers his bell after Act 1 (%s)" % str(rrows), bell_row != "")
	if bell_row != "":
		m._villager_action(rowan, bell_row)
		await _until_free(30.0)
		m.hud.hide_dialogue()
	m._check("she has the bell", Game.flag("has_bell") == true)
	for i in 3:
		await _next_day()
	var lying: int = m.reputation.lying().size()
	m._check("litter lies about town by day %d (%d pieces) and the chip shows (%s)" % [Game.day, lying, str(m.reputation.chip.visible)], lying > 0 and m.reputation.chip.visible)
	var offer: Array = m.objectives.build_list().filter(func(o): return str(o["id"]).begins_with("quest_offer"))
	m._check("the first coloured-animal hunt is pointed at (%s)" % str(offer.map(func(o): return o["text"])), not offer.is_empty())
	# the bell: not as the dog
	m.dog.controlled = true
	var why: String = m.quests.ring_problem()
	m.dog.controlled = false
	m._check("no bell while she plays the dog ('%s')" % why, why != "" and why == m.quests.B("dog"))
	# the litter from the game's own camera
	var lp: Array = m.reputation.pieces.filter(func(p): return is_instance_valid(p))
	if not lp.is_empty():
		m.player.path = []
		m.player.position = lp[0].position + Vector3(2.5, 0, 2.5)
		m.cam_target = m.player.position
		await m._wait(1.0)
		await m._shot("99_journey_litter.png")
	await _stage("act1_day3")
	print("JOURNEY quests ", JSON.stringify(Game.flags.get("quests")).left(600))

	# --- the skip to Act 2, from her bed
	await _skip(1)
	m._check("Act 2 begun (act %d, age %d)" % [Game.act, Game.age()], Game.act == 2 and Game.age() == 50)
	await _next_day()
	m._check("the morning after plays by itself (seen %s)" % str(Game.flag("seen_a2_morning")), Game.flag("seen_a2_morning") == true)
	await _stage("act2_start")
	# --- Act 2's spine, by talking
	await _talk_until("rebecca", "a2_notes0", "seen_a2_rebecca_1")
	await _talk_until("barbara", "", "a2_clue_letters")
	await _next_day()
	var giorgio = m._villager("giorgio")
	if "a2_photo" in _ids(m._villager_actions(giorgio)):
		m._villager_action(giorgio, "a2_photo")
		await _until_free(60.0)
	var lily := FakeTf.new()
	m.saga2.action(lily, "a2_lily")
	await m._wait(0.2)
	m.hud.hide_dialogue()
	m.saga2.update()
	await _talk_until("rebecca", "", "a2_notes1")
	await _stage("act2_clues")
	await _next_day()
	await _talk_until("barbara", "", "a2_gran_letter")
	await _talk_until("lars", "", "a2_clue_age")
	var office: Node3D = m.saga2.mayors_office()
	if office != null:
		m.saga2.ground_action("a2_stone", office.global_position + Vector3(0, 0, 6))
		await _until_free(60.0)
	m.saga2.update()
	await _talk_until("rebecca", "", "a2_notes2")
	await _talk_until("wren", "", "a2_fountain_asked", 4)
	await _stage("act2_wren")
	var f: Node3D = m.saga2.fountain()
	Game.hour = 21.0
	m.player.path = []
	m.player.position = f.global_position + Vector3(0, 0, 4)
	m.story.auto_choices = [1]
	var tt := 0.0
	while not m.story.is_playing() and tt < 5.0:
		await m._wait(0.2)
		tt += 0.2
	await _until_free(120.0)
	m.story.auto_choices = []
	m._check("the fountain at night: the truth (%s)" % str(Game.flag("a2_truth_told")), Game.flag("a2_truth_told") == true)
	await _next_day()
	Game.knit_xp += 6
	m.saga2.update()
	await _talk_until("rosa", "", "needles_moonstone", 4)
	m._check("the moonstone needles (%s), and quests knows (%s)" % [str(Game.flag("needles_moonstone")), str(m.quests.has_needles("moonstone"))], Game.flag("needles_moonstone") == true)
	await _stage("act2_truth")
	# --- Act 2's goals: the story ones should be met by now; the grind ones are set
	for i in 3:
		await _next_day()
	m.story.auto_choices = [0]
	await _talk_until("gary", "", "a2_giant_settled", 4)
	m.story.auto_choices = []
	var g: Node = m.goals
	var gd: Dictionary = g.state()["done"]
	for x in g.defs: # the grind goals (catches, sales, plots) are set; the story ones must come from play
		if str(x.get("check", "")) != "flag" and not str(x["id"]).begins_with("ready"):
			gd[str(x["id"])] = {"day": Game.day, "secs": 0}
	for i in 20: # the list shows three at a time and ticks those off; let it work down the act
		g.check_now()
		await m._wait(0.05)
	var undone: Array = g.defs.filter(func(x): return not g.is_done(str(x["id"]))).map(func(x): return str(x["id"]))
	print("JOURNEY act2 goals not met by play: ", undone)
	m._check("every Act 2 story goal is met by playing, and the act is ready (left: %s, act_ready %s)" % [str(undone), str(Game.flags.get("act_ready"))], undone.is_empty() and int(Game.flag("act_ready", 0)) == 1)
	await _skip(2)
	m._check("Act 3 begun (act %d)" % Game.act, Game.act == 3)
	await _next_day()
	await _stage("act3_start")
	await _skip(3)
	m._check("Act 4 begun (act %d, age %d)" % [Game.act, Game.age()], Game.act == 4 and Game.age() == 100)
	await _next_day()
	await _stage("act4_start")
	await _finale()
	await _next_day()
	await _stage("act4_after")
	# --- put it back
	Game.flags = keep["flags"]
	Game.day = keep["day"]
	Game.hour = keep["hour"]
	Game.coins = keep["coins"]
	Game.time_running = keep["clock"]
	Game.act = keep["act"]
	Game.knit_xp = keep["xp"]
	Game.friends = keep["friends"]
	Game.inv = keep["inv"]
	m.player.position = keep["pos"]
	m.goals.sync_act()
	m.act_frame.apply_model()
	Objectives.on = ons[0]
	EmpireGoals.on = ons[1]
	Tutorial.on = ons[2]
	Reputation.on = ons[3]
	Quests.on = ons[4]
	Saga2.on = ons[5]
	Saga3.on = ons[6]
	Finale.on = ons[7]
	m.story.auto_choices = []


class FakeTf:
	var vid := "tf_lily"
	var title := "Lily"


## Talks to vid up to n times until flag is set; prints what played each time.
func _talk_until(vid: String, _unused: String, flag: String, n := 3) -> void:
	var got: Array = []
	for i in n:
		if Game.flag(flag) == true:
			break
		got.append(await _talk(vid))
		m.saga2.update()
	print("JOURNEY talk %s -> %s (%s %s)" % [vid, str(got), flag, str(Game.flag(flag))])
	m._check("talking to %s reaches %s (scenes %s)" % [vid, flag, str(got)], Game.flag(flag) == true)


## Meets the act's goals (any still open marked done through the goal system) and begins the next act from her bed.
func _skip(from_act: int) -> void:
	var g: Node = m.goals
	g.check_now()
	var done: Dictionary = g.state()["done"]
	for x in g.defs:
		var id := str(x["id"])
		if not id.begins_with("ready") and not g.is_done(id):
			done[id] = {"day": Game.day, "secs": 0}
	g.check_now()
	await m._wait(0.6)
	g.check_now()
	var bed := _bed()
	var rows: Array = m._actions_for(bed) if bed != null else []
	var row: Array = rows.filter(func(r): return str(r["id"]) == "next_chapter")
	m._check("Act %d: act_ready (%s) and the bed offers the next chapter (%s)" % [from_act, str(Game.flags.get("act_ready")), str(row)], not row.is_empty() and bool(row[0].get("enabled", false)))
	m.story.auto_choices = [0]
	m._perform(bed, "next_chapter")
	await m._wait(0.5)
	await _until_free(60.0)
	m.story.auto_choices = []
	m.hud.hide_dialogue()


func _finale() -> void:
	var fin: Node = m.finale
	await m._wait(1.0)
	var barbara = m._villager("barbara")
	var brows: Array = _ids(m._villager_actions(barbara))
	m._check("Act 4: one letter row on Barbara (%s)" % str(brows), brows.filter(func(r): return "letter" in str(r)).size() <= 1 and "a4_letter" in brows)
	m._villager_action(barbara, "a4_letter")
	await m._wait(0.5)
	await _until_free(90.0)
	fin.spot.ke_action("a4_lift")
	await _until_free(60.0)
	var vs: Vector3 = fin.vale_spot()
	m.player.path = []
	m.player.position = vs
	m.cam_target = vs
	await m._wait(1.5)
	await _until_free(60.0)
	Game.hour = 5.5
	m.quests._bell_t = -100.0
	m.quests.ring()
	await m._wait(0.3)
	m._check("the bell by N's path (quests.ring) brings the Everlamb at dawn (%s)" % fin.last_hint, fin.lamb != null)
	if fin.lamb == null:
		fin.ring(vs, 5.5)
	var t := 0.0
	while fin.lamb != null and fin.lamb.arriving and t < 20.0:
		await m._wait(0.1)
		t += 0.1
	await _until_free(60.0)
	var cd: float = m.cam_dist
	m.cam_dist = 9.0
	await m._wait(0.8)
	await m._shot("99_journey_lamb.png")
	m.cam_dist = cd
	if fin.lamb != null:
		fin.lamb.ke_action("a4_comb")
	await _until_free(60.0)
	await _stage("act4_fleece")
	m.player.position = fin.chair.global_position + Vector3(0, 0, 1.2)
	m.cam_target = m.player.position
	fin.spot.ke_action("a4_knit")
	await m._wait(0.5)
	await _until_free(150.0)
	m._check("the God Sweater knitted", Game.flag("a4_god_sweater") == true)
	Game.hour = 18.5
	m.player.position = fin.porch()
	m.story.auto_choices = [1]
	fin.hold_card = true
	fin.begin_choice()
	t = 0.0
	while not fin.card_open and t < 120.0:
		await m._wait(0.1)
		t += 0.1
	await m._wait(0.8)
	m._check("the fold card comes up (%s, visible %s)" % [str(fin.card_open), str(fin.card != null and fin.card.is_visible_in_tree())], fin.card_open and fin.card.is_visible_in_tree())
	await m._shot("99_journey_card.png")
	fin.hold_card = false
	fin.close_card()
	await _until_free(60.0)
	m.story.auto_choices = []
	m._check("fold: still 100, the next morning, control back (ending %s)" % fin.ending(), fin.ending() == "fold" and Game.age() == 100 and not m.story.is_playing())
