extends RefCounted
## --only=party: the town's events (town_events.gd, data/town_events.json; Alex, 2026-11-30). An
## event every tenth day and no other, the same one for the same day, birthdays in turn with silly
## holidays between; none during Act 1's guided part, none the day before. On day 10 the square is dressed
## from the morning (the "Celebration!" banner with the event's name under it, the mirror ball, the
## bonfires laid but unlit, on open ground, on the walking grid) with nobody gathered; at five the
## fires are lit, confetti falls and the cast and the townsfolk walk over, each to a spot of their
## own on open ground, the birthday person under the banner; the fires warm her but aren't hers
## (not in bonfire.fires or the save, and they don't keep her up); the other routines leave a guest
## alone; guests say something about the day and a birthday present counts double; joining makes
## her happier once; a story scene sends everyone back as they were and they come again after; a
## save and a load keep it; at eleven the fires are out and everyone is as they were before, so
## Bretton Oaks takes them home from their own spots; next morning the square and the grid are as
## they were. No dancing (2026-12-03): the guests under the ball talk in random pairs, facing each
## other and taking turns. Saves 89_party_dressed.png, 89_party_evening.png, 89_party_night.png,
## 89_party_ball.png, 89_party_pairs.png, 89_party_pairs_2.png and 89_party_holiday.png, and prints the frame time with and without it.

const TownEvents = preload("res://scripts/town_events.gd")
const Town = preload("res://scripts/town.gd")


func _ms(m: Node, frames := 90) -> Array:
	var cpu := []
	var wall := []
	var last := Time.get_ticks_usec()
	for i in frames:
		await m.get_tree().process_frame
		var now := Time.get_ticks_usec()
		wall.append(float(now - last) / 1000.0)
		last = now
		cpu.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	cpu.sort()
	wall.sort()
	return [float(wall[wall.size() / 2]), float(cpu[cpu.size() / 2])]


func _look(m: Node, at: Vector3, dist: float) -> void:
	m.cam_target = at
	m.cam_dist = dist


## The hour, moved on without the events seeing a jump of the clock.
func _hour(ev, h: float, update := true) -> void:
	Game.hour = h
	ev._last_now = ev.now_h()
	ev.main.townsfolk._last_now = ev.now_h() # nor the townsfolk
	if update:
		ev.update()


func _as_was(m: Node, was: Dictionary) -> Array:
	var wrong := []
	for id in was:
		var v = m._villager(id)
		var w: Dictionary = was[id]
		if v == null or v.home.distance_to(w["home"]) > 0.05 or v.roam != w["roam"] or v.route != w["route"] or v.rest_yaw != w["rest"] or v.talk_spot != w["talk"] or v.anim_override != "" or absf(v._model.position.y) > 0.001:
			wrong.append(id)
	return wrong


## The guests standing in pairs under the ball: [[id, id], ...], two of one station both there.
func _pairs(ev) -> Array:
	var by := {}
	for id in ev.guests:
		var rec: Dictionary = ev.guests[id]
		if str(rec["state"]) == "there" and bool(rec["spot"].get("dance", false)):
			var k: int = int(rec["spot"]["station"])
			by[k] = by.get(k, [])
			(by[k] as Array).append(id)
	var out := []
	for k in by:
		if (by[k] as Array).size() == 2:
			out.append(by[k])
	return out


func _mates(pairs: Array) -> Array:
	return pairs.map(func(pr): return "%s+%s" % [pr[0], pr[1]])


func run(m: Node) -> void:
	var ev = m.events
	var tf = m.townsfolk
	var keep := {"flags": Game.flags.duplicate(true), "day": Game.day, "hour": Game.hour, "clock": Game.time_running, "on": TownEvents.on,
		"friends": Game.friends.duplicate(true), "inv": Game.inv.duplicate(true), "happy": Game.happiness, "pos": m.player.position, "cd": m.cam_dist, "ct": m.cam_target}
	m.hud.hide_dialogue()
	m.hud.tip_panel.visible = false
	Game.time_running = false
	m._set_cam_lock(false)
	TownEvents.on = true
	Game.flags["act1_done"] = true

	# --- the calendar (every tenth day since 2026-12-03)
	var E: int = int(ev.cfg("every", 10))
	var days := []
	for d in range(1, 4 * E + 1):
		if not ev.event_for(d).is_empty():
			days.append(d)
	var e5: Dictionary = ev.event_for(E)
	var e10: Dictionary = ev.event_for(2 * E)
	var e15: Dictionary = ev.event_for(3 * E)
	var e105: Dictionary = ev.event_for(21 * E)
	m._check("party: an event every tenth day and no other (%s); day 10 is %s for %s, day 20 %s, day 30 %s for %s; the same day gives the same event (%s); day 210 comes round to %s for %s again" % [str(days), e5.get("id"), e5.get("who"), e10.get("id"), e15.get("id"), e15.get("who"), ev.event_for(2 * E) == e10, e105.get("id"), e105.get("who")],
		E == 10 and days == [10, 20, 30, 40] and e5.get("id") == "birthday" and e5.get("who") == "rosa" and str(e5.get("title")) == "Happy Birthday, Rosa!" and e10.get("id") == "odd_socks"
		and e15.get("id") == "birthday" and e15.get("who") == "wren" and ev.event_for(2 * E) == e10 and e105.get("who") == "rosa")
	Game.day = E
	Game.flags.erase("act1_done")
	var guided: bool = ev.today().is_empty()
	Game.flags["act1_done"] = true
	Game.day = E - 1
	Game.hour = 18.0
	ev._last_now = -1.0
	ev.update()
	m._check("party: none during Act 1's guided part (%s), and on day %d the square is as it always is (%s)" % [guided, E - 1, ev.root == null], guided and ev.root == null and not ev.party)

	# --- the first event day, the morning: the square is dressed
	Game.hour = 11.0
	m.player.position = Vector3(Town.TOWN_ARRIVE)
	tf.build()
	await m._wait(0.6)
	tf._last_now = tf.now_h()
	var was := {} # the cast as they stand on an ordinary day
	for v in m.villagers:
		was[str(v.vid)] = {"home": v.home, "roam": v.roam, "route": v.route.duplicate(), "rest": v.rest_yaw, "talk": v.talk_spot}
	var fires0: int = m.bonfire.fires.size()
	var saved0: bool = Game.flags.has("bonfires")
	Game.day = E
	ev._last_now = -1.0
	ev.update()
	await m._wait(0.6)
	var banner = ev.root.get_node_or_null("Banner/Text") if ev.root else null
	var title = ev.root.get_node_or_null("Title/Text") if ev.root else null
	var ball = ev.root.get_node_or_null("MirrorBall/Ball") if ev.root else null
	var in_town: bool = Town.TOWN.has_point(Vector2(ev.centre.x, ev.centre.z)) and m._walkable(m._cell(ev.centre))
	m._check("party: on day %d the square is dressed from the morning: a banner reading '%s' with '%s' under it, a mirror ball (%s), on open ground in town (%s, %.1f m clear each way)" % [E, banner.text if banner else "", title.text if title else "", ball != null, in_town, ev.half],
		banner != null and banner.text == "Celebration!" and title != null and title.text == "Happy Birthday, Rosa!" and ball != null and in_town and ev.half >= TownEvents.MIN_CLEAR)
	var unlit: bool = ev.fires.all(func(f): return f.light != null and not f.light.visible)
	var blocked: bool = ev.fires.all(func(f): return not m._walkable(m._cell(f.position)))
	var apart := true
	for a in ev.fires:
		for b in ev.fires:
			if a != b and a.position.distance_to(b.position) < 4.0:
				apart = false
	m._check("party: %d bonfires laid and unlit (%s), apart from each other (%s) and solid on the walking grid (%s); nobody gathered and no confetti before five (%d guests)" % [ev.fires.size(), unlit, apart, blocked, ev.guests.size()],
		ev.fires.size() >= 3 and ev.fires.size() <= int(ev.cfg("fires", 5)) and unlit and apart and blocked and not ev.party and ev.guests.is_empty() and not ev._confetti.emitting)
	var ob: Dictionary = ev.objective()
	m._check("party: the day's toast is given once and the Objectives list would point at it ('%s')" % str(ob.get("text", "")),
		int(Game.flag("party_told", 0)) == E and str(ob.get("text", "")).contains("starts at 5:00 PM") and ob.get("target") == ev.centre)
	_look(m, ev.centre, 24.0)
	await m._wait(0.8)
	await m._shot("89_party_dressed.png")

	# --- five o'clock: the party
	_hour(ev, 17.1)
	await m._wait(0.3)
	var lit: bool = ev.fires.all(func(f): return f.light.visible)
	var by_fire: Vector3 = ev.fires[0].position + Vector3(1.6, 0, 0)
	m.player.position = by_fire
	var warm: bool = m.bonfire.warms(by_fire) and m.warmth_target() >= m.bonfire.warmth()
	m._check("party: at five the fires are lit (%s), confetti falls (%s) and they warm her (%s); they aren't hers: none among her bonfires (%d) or in the save (%s), and they wouldn't keep her up at midnight (%s)" % [lit, ev._confetti.emitting, warm, m.bonfire.fires.size(), Game.flags.has("bonfires"), not m.bonfire.keeps_her_up()],
		ev.party and lit and ev._confetti.emitting and warm and m.bonfire.fires.size() == fires0 and Game.flags.has("bonfires") == saved0 and not m.bonfire.keeps_her_up())
	m.player.position = Vector3(Town.TOWN_ARRIVE)
	await m._wait(4.0)
	ev.update()
	var walking := 0
	for id in ev.guests:
		if str(ev.guests[id]["state"]) == "walking":
			walking += 1
	var invited: int = ev.guests.size()
	ev.gather_now()
	await m._wait(0.6)
	var cast_n := 0
	var tf_n := 0
	var placed := true
	var seen := {}
	for id in ev.guests:
		var rec: Dictionary = ev.guests[id]
		var v = rec["v"]
		var to: Vector3 = rec["spot"]["pos"]
		if bool(rec["tf"]):
			tf_n += 1
		else:
			cast_n += 1
		if str(rec["state"]) != "there" or Vector2(v.position.x - to.x, v.position.z - to.z).length() > 0.5 or not m._walkable(m._cell(to)) or seen.has(to) or not v.visible:
			placed = false
		seen[to] = true
	var rosa = m._villager("rosa")
	var host_ok: bool = ev.guests.has("rosa") and bool(ev.guests["rosa"]["spot"]["host"])
	var dancers: int = _pairs(ev).size() * 2
	m._check("party: the town walks over (%d invited, %d on the way a moment later) and gathers: %d of the cast and %d townsfolk, each at a spot of their own on open ground (%s), Rosa under the banner (%s), %d of them standing in pairs" % [invited, walking, cast_n, tf_n, placed, host_ok, dancers],
		invited >= 12 and walking >= 6 and cast_n >= 8 and tf_n == tf.people.size() and placed and host_ok and dancers >= 4)
	var a_guest := "wren" if ev.guests.has("wren") else str(ev.guests.keys()[0])
	var pool_ids: Array = m.stall.pool().map(func(v): return str(v.vid)) if m.stall != null else []
	m._check("party: the town's other routines leave a guest be: not to bed (%s), not to the café (%s), not to her stall (%s)" % [not m.suburb._free_to_go(a_guest, m._villager(a_guest)), not m.cafe_visits.can_visit(a_guest), not pool_ids.any(func(i): return ev.guests.has(i))],
		ev.holds(a_guest) and not m.suburb._free_to_go(a_guest, m._villager(a_guest)) and not m.cafe_visits.can_visit(a_guest) and not pool_ids.any(func(i): return ev.guests.has(i)))
	_hour(ev, 18.4, false)
	_look(m, ev.centre, 26.0)
	await m._wait(1.2)
	await m._shot("89_party_evening.png")

	# --- talking, a present, joining in
	var host_line: String = ev.talk_line(rosa)
	var someone = tf.people[0]
	var a_line: String = ev.talk_line(someone)
	var lines: Array = (e5["lines"] as Array).map(func(l): return str(l).format({"name": "Rosa"}))
	Game.friends["rosa"] = {"familiarity": 0, "trust": 0, "romance": 0, "talk": 0, "gift": 0, "n": 3}
	Game.inv["turnip"] = 1
	m._villager_action(rosa, "gift_turnip")
	var gained: int = Game.stat("rosa", "familiarity")
	var plain_gift := 25 if rosa.loves == "turnip" else (16 if "turnip" in rosa.likes else 10)
	m.hud.hide_dialogue()
	Game.day = E + 1
	var plain_day: int = ev.gift_mult("rosa")
	Game.day = E
	print("PARTY a guest's line: '%s'; a table: %s" % [a_line, ev.root.get_node_or_null("Table") != null])
	m._check("party: Rosa says something of her own (%s), a guest something about the day (%s), and a present on her birthday counts double (a turnip %d, x%d on another day)" % [host_line in (e5["host_lines"] as Array), a_line in lines, gained, plain_day],
		host_line in (e5["host_lines"] as Array) and a_line in lines and gained == plain_gift * 2 and plain_day == 1 and ev.gift_mult("wren") == 1)
	Game.happiness = 40.0
	Game.flags.erase("party_joined")
	m.player.position = ev.centre + Vector3(1.2, 0, ev.half + 1.5)
	ev.update()
	var joined: float = Game.happiness
	ev.update()
	m._check("party: joining in makes her happier once (40 to %.0f, then %.0f)" % [joined, Game.happiness], is_equal_approx(joined, 40.0 + float(ev.cfg("happiness", 12))) and is_equal_approx(Game.happiness, joined))

	# --- no dancing (Alex, 2026-12-03): no "Dance" row at the party and no dancing state on her; the
	# guests under the ball stand in random pairs facing each other and take turns talking
	var rows: Array = m.ground_actions(m.player.position)
	var no_dance: bool = not rows.any(func(a): return str(a["id"]).begins_with("dance")) and not ("dancing" in m.player)
	m._check("party: Nora has no 'Dance' row at the party and no dancing state (%s)" % no_dance, no_dance)
	var pairs: Array = _pairs(ev)
	var sw := {}
	var faced := 0
	var talking_one := true
	var apart_ok := true
	var shot_pair: Array = []
	for i in 70: # about 6 s: they take turns
		await m._wait(0.09)
		for pr in pairs:
			var a = ev.guests[pr[0]]["v"]
			var b = ev.guests[pr[1]]["v"]
			var ta: bool = a.anim_override == "Talk"
			var tb: bool = b.anim_override == "Talk"
			if ta == tb:
				talking_one = false
			sw[pr[0]] = sw.get(pr[0], {})
			sw[pr[0]][ta] = true
			if i == 69:
				var da := Vector3(b.position.x - a.position.x, 0, b.position.z - a.position.z)
				if absf(angle_difference(a.rotation.y, atan2(da.x, da.z))) < 0.6 and absf(angle_difference(b.rotation.y, atan2(-da.x, -da.z))) < 0.6:
					faced += 1
				if da.length() < 0.8 or da.length() > 1.5:
					apart_ok = false
		if i == 5 and not pairs.is_empty():
			shot_pair = pairs[0]
	var swapped: int = pairs.filter(func(pr): return sw.get(pr[0], {}).size() == 2).size()
	m._check("party: %d pairs stand under the ball, 1.1 m apart (%s), facing each other (%d of them), one talking while the other listens (%s) and taking turns (%d of them swapped in 6 s)" % [pairs.size(), apart_ok, faced, talking_one, swapped],
		pairs.size() >= 2 and apart_ok and faced >= pairs.size() - 1 and talking_one and swapped >= maxi(1, pairs.size() - 1))
	var icons: int = 0
	for pr in pairs:
		for gid in pr:
			if is_instance_valid(ev.guests[gid]["v"]) and ev.guests[gid]["v"].get_node_or_null("TalkIcon") != null:
				icons += 1
	m._check("party: a small speech-bubble icon shows over every guest standing in a pair (%d of %d)" % [icons, pairs.size() * 2], icons == pairs.size() * 2 and icons > 0)
	var mates_now := _mates(pairs)
	if not pairs.is_empty():
		var pa = ev.guests[pairs[0][0]]["v"]
		var pb = ev.guests[pairs[0][1]]["v"]
		var mid: Vector3 = (pa.global_position + pb.global_position) * 0.5
		var side: Vector3 = (pb.global_position - pa.global_position).cross(Vector3.UP).normalized()
		var cam3 := Camera3D.new()
		m.add_child(cam3)
		cam3.fov = 45.0
		cam3.global_position = mid + side * 3.4 + Vector3(0, 3.2, 0)
		cam3.look_at(mid + Vector3(0, 1.0, 0), Vector3.UP)
		cam3.current = true
		await m._wait(0.5)
		await m._shot("89_party_pairs.png")
		await m._wait(2.6)
		await m._shot("89_party_pairs_2.png")
		cam3.queue_free()
		m.cam.current = true
	m.player.position = ev.centre + Vector3(1.2, 0, ev.half + 1.5)
	m.player.walk([])

	# --- after dark
	_hour(ev, 21.5)
	_look(m, ev.centre, 26.0)
	await m._wait(1.5)
	await m._shot("89_party_night.png")
	var with_it: Array = await _ms(m)
	ev.root.visible = false
	await m._wait(0.3)
	var without: Array = await _ms(m)
	ev.root.visible = true
	print("PARTY frame time at night in the square (graphics level %d): %.1f ms with the party's props, lights and fires (CPU %.1f), %.1f ms with them hidden (CPU %.1f); %d guests in both" % [int(m.gfx), with_it[0], with_it[1], without[0], without[1], ev.guests.size()])
	var cam2 := Camera3D.new()
	m.add_child(cam2)
	cam2.fov = 40.0
	cam2.global_position = ev.centre + Vector3(2.5, 2.2, ev.half + 4.5)
	cam2.look_at(ev.centre + Vector3(0, 2.9, -1.0), Vector3.UP)
	cam2.current = true
	await m._wait(0.8)
	await m._shot("89_party_ball.png")
	cam2.queue_free()
	await m._wait(0.2)

	# --- a story scene somewhere else: everyone is back at their own spot for it, and comes again after
	var wired: bool = m.story.scene_started.get_connections().any(func(c): return (c["callable"] as Callable).get_object() == ev)
	m.player.position = Vector3(8.0, 0, 12.0) # home on the farm
	m.story.scene_started.emit("party_check")
	var back: Array = _as_was(m, was)
	# a post inside something solid on the grid (Barbara's beside a lamp post) is stood at from the nearest open cell
	var post_ok := func(v) -> bool: return v.position.distance_to(v.home) < (0.6 if m._walkable(m._cell(v.home)) else 1.1)
	var at_post: bool = m.villagers.all(post_ok)
	for v in m.villagers:
		if not post_ok.call(v):
			print("PARTY off post: %s %.2f m (at %s, home %s)" % [v.vid, v.position.distance_to(v.home), str(v.position), str(v.home)])
	m.story.scene_finished.emit("party_check")
	tf._last_now = tf.now_h()
	ev.update()
	ev.gather_now()
	m._check("party: a story scene on the farm sends everyone back as they were, at their own spot (%s: wrong %s, at their posts %s), and they come again after (%d guests)" % [wired, str(back), at_post, ev.guests.size()],
		wired and back.is_empty() and at_post and ev.guests.size() >= 12)
	# --- a scene she starts at the party (talking to a guest with a gold star): the party stays round it
	m.player.position = ev.centre + Vector3(1.2, 0, ev.half + 1.5)
	var n0: int = ev.guests.size()
	var where := {}
	for id in ev.guests:
		where[id] = ev.guests[id]["v"].position
	m.story.scene_started.emit("party_check")
	var stayed := true
	for id in where:
		var g = ev.guests[id]["v"] if ev.guests.has(id) else null
		if g == null or not g.visible or g.position.distance_to(where[id]) > 0.3:
			stayed = false
	var still: bool = ev.guests.values().all(func(r): return r["v"].anim_override == "" and absf(r["v"]._model.position.y) < 0.001)
	var lit_still: bool = ev.root.visible and ev.fires.all(func(f): return f.light.visible)
	m.story.scene_finished.emit("party_check")
	tf._last_now = tf.now_h()
	ev.update()
	ev.update()
	await m._wait(0.6)
	var again: int = _pairs(ev).size() * 2
	m._check("party: a scene started at the party leaves it as it is: all %d guests where they stood (%s), the talking stopped for it (%s), the fires lit (%s); after it %d stand in pairs again" % [ev.guests.size(), stayed, still, lit_still, again],
		ev.guests.size() == n0 and stayed and still and lit_still and again >= 4)
	# --- someone a scene walks off: their own post is still what they go back to
	var taken := "rebecca" if ev.guests.has("rebecca") else str(ev.guests.keys().filter(func(i): return not bool(ev.guests[i]["tf"]))[0])
	var tv = m._villager(taken)
	tv.walk_to(tv.position + Vector3(3.0, 0, 0), [])
	ev._step_guest(taken)
	var let_go: bool = not ev.guests.has(taken) and ev._lost.has(taken)
	ev.update()
	var kept_post: bool = (ev._originals[taken]["home"] as Vector3).distance_to(was[taken]["home"]) < 0.05 and ev._originals[taken]["route"] == was[taken]["route"]
	m._check("party: %s walked off by another routine is let go (%s) and asked back (%s), with her own post and round still on record, not the party's spot (%s)" % [taken, let_go, ev.guests.has(taken), kept_post],
		let_go and ev.guests.has(taken) and kept_post)
	ev.gather_now()
	var n_before: int = ev.guests.size()
	Game.from_dict(JSON.parse_string(JSON.stringify(Game.to_dict())))
	Game.time_running = false
	ev.update()
	m._check("party: a save and a load in the middle of it and it's still the party (%s, %d guests, '%s'), with no bonfire of hers in the save (%s)" % [ev.party, ev.guests.size(), ev.title_text, not Game.flags.has("bonfires")],
		ev.party and ev.guests.size() == n_before and ev.title_text == "Happy Birthday, Rosa!" and Game.flags.has("bonfires") == saved0)

	# --- eleven: over
	_hour(ev, 23.1)
	await m._wait(0.4)
	var out: bool = ev.fires.all(func(f): return not f.light.visible)
	var after: Array = _as_was(m, was)
	var tf_free: bool = tf.people.all(func(p): return str(p.state) != "party")
	m._check("party: at eleven the fires are out (%s), nobody is held (%d) and every one of the cast is as they were before it (wrong: %s); the townsfolk have their own day back (%s); the square stays dressed till morning (%s)" % [out, ev.guests.size(), str(after), tf_free, ev.root != null],
		not ev.party and out and ev.guests.is_empty() and after.is_empty() and tf_free and ev.root != null and m.bonfire.extra.is_empty())
	var res := "wren"
	var wv = m._villager(res)
	m.suburb.go_home(wv)
	var bed_from: Vector3 = m.suburb.sleepers[res]["home"] if m.suburb.sleepers.has(res) else Vector3.INF
	m.suburb.wake(wv, true)
	m._check("party: Bretton Oaks then takes Wren home from her own spot, not the square (%s)" % (bed_from.distance_to(was[res]["home"]) < 0.05), bed_from.distance_to(was[res]["home"]) < 0.05)

	# --- the next morning, and a holiday
	var cells: Array = ev._marked.duplicate()
	Game.day = E + 1
	Game.hour = 8.0
	ev.update()
	await m._wait(0.3)
	var open_again: bool = cells.all(func(c): return m._walkable(c))
	m._check("party: next morning the square is as it was: nothing of the party's left (%s) and its %d cells walkable again (%s)" % [ev.root == null and m.get_node_or_null("Party") == null, cells.size(), open_again],
		ev.root == null and ev.fires.is_empty() and cells.size() > 0 and open_again)
	Game.day = 2 * E
	Game.hour = 19.2
	ev._last_now = -1.0
	ev.update()
	ev.gather_now()
	var t10 = ev.root.get_node_or_null("Title/Text") if ev.root else null
	m._check("party: day %d is a holiday, '%s', come to after dark with everyone already there (%d guests)" % [2 * E, t10.text if t10 else "", ev.guests.size()],
		t10 != null and t10.text == "Odd Sock Day" and ev.party and ev.guests.size() >= 12)
	await m._wait(0.3)
	var mates_holiday := _mates(_pairs(ev))
	m._check("party: the pairs under the ball are shuffled again on another event day (day %d: %s; day %d: %s)" % [E, str(mates_now), 2 * E, str(mates_holiday)],
		not mates_holiday.is_empty() and mates_holiday != mates_now)
	_look(m, ev.centre, 17.0)
	await m._wait(1.5)
	await m._shot("89_party_holiday.png")
	TownEvents.on = false
	ev.update() # switched off, update() leaves things alone; clear() is what a real day change does
	var off_today: bool = ev.today().is_empty()
	ev.clear()
	m._check("party: switched off there are no events (%s), and clearing it leaves the cast as they were (wrong: %s)" % [off_today, str(_as_was(m, was))], off_today and ev.root == null and _as_was(m, was).is_empty())

	# as it was
	tf.clear()
	Game.flags = keep["flags"]
	Game.friends = keep["friends"]
	Game.inv = keep["inv"]
	Game.happiness = keep["happy"]
	Game.day = keep["day"]
	Game.hour = keep["hour"]
	Game.time_running = keep["clock"]
	TownEvents.on = keep["on"]
	ev._last_now = -1.0
	m.player.position = keep["pos"]
	m.cam_dist = keep["cd"]
	m.cam_target = keep["ct"]
	m.hud.hide_dialogue()
