extends RefCounted
## --only=stars: each animal's own star quality (scripts/stars.gd, data/wildlife.json "stars"; Alex,
## 2026-12-01). The roll's shares over many animals (50 / 20 / 15 / 10 / 5), the same animal always
## the same stars, one star for everyone with the switch off; every wild animal starred without
## being moved, the same after a rebuild; the stars kept through catching, the pen, the save and a
## rebuild, another roll for the animal that turns up after; an animal penned before there were
## stars rolled once and kept; fibre and wool carrying their animal's stars in her bag, the plainest
## yarn used first by everything else; a sweater at least its best yarn's stars with a failed
## knitting game, the game still able to raise it, plain yarn changing nothing; a stray's stars
## kept with its place; a kid's armful and a granny's basket carrying them into her sweater; the
## stars over an animal's head, and the golden glow on five stars only, with no light, hidden with
## the animal when it's culled. Saves 94_stars_sheep.png and 94_stars_wild.png. Leaves the flags,
## her bag, her sweaters and the flock's stars as it found them, and clears the wildlife again.

const Stars = preload("res://scripts/stars.gd")
const KnitGame = preload("res://scripts/knit_game.gd")

var m: Node


class FakeKid: # what workers.gd's _shear reads of a kid
	var vid := "wk_kid_test"
	var carry := {}


func run(main: Node) -> void:
	m = main
	var wl = m.wildlife
	var keep := {"flags": Game.flags.duplicate(true), "inv": Game.inv.duplicate(true), "coins": Game.coins, "day": Game.day,
		"hour": Game.hour, "clock": Game.time_running, "pos": m.player.position, "cam_dist": m.cam_dist, "xp": Game.knit_xp,
		"sweaters": Game.sweaters.duplicate(), "designs": Game.sweater_designs.duplicate(), "fibres": Game.sweater_fibres.duplicate(),
		"wardrobe": Game.wardrobe.duplicate(), "worn": [Game.worn_design, Game.worn_quality], "sheep": Game.sheep_count,
		"flock": m.sheep_list.map(func(s): return s.stars)}
	Game.time_running = false
	Game.hour = 11.0
	m.hud.hide_dialogue()
	m.hud.tip_panel.visible = false
	m._set_cam_lock(false)

	# --- the roll
	var n := 20000
	var got := [0, 0, 0, 0, 0]
	for i in n:
		got[Stars.roll("check:%d" % i) - 1] += 1
	var want: Array = Stars.weights()
	var shares: Array = got.map(func(c): return 100.0 * c / n)
	var close := true
	for i in 5:
		close = close and absf(float(shares[i]) - float(want[i])) < 1.5
	m._check("the data's shares are Alex's 50 / 20 / 15 / 10 / 5 (%s) and %d rolls come out within 1.5 points of them (%s)" % [str(want), n, str(shares.map(func(x): return snappedf(x, 0.1)))],
		want.map(func(x): return int(x)) == [50, 20, 15, 10, 5] and close)
	var same := true
	for i in 200:
		same = same and Stars.roll("fox_%d" % i) == Stars.roll("fox_%d" % i)
	Stars.on = false
	var off_all_one := true
	for i in 200:
		off_all_one = off_all_one and Stars.roll("check:%d" % i) == 1
	Stars.on = true
	m._check("the same animal always rolls the same stars, and with the switch off every animal is one star", same and off_all_one)

	# --- the wild animals
	Stars.on = false
	wl.build()
	await m._wait(0.3)
	var plain_at := {}
	for a in wl.animals:
		plain_at[a.key] = a.position
	var plain_all_one: bool = wl.animals.all(func(a): return a.stars == 1 and a.get_node_or_null("StarBadge") == null)
	Stars.on = true
	wl.build()
	await m._wait(0.5)
	var first := {}
	var moved := 0
	var in_range := true
	var by := [0, 0, 0, 0, 0]
	for a in wl.animals:
		first[a.key] = a.stars
		in_range = in_range and a.stars >= 1 and a.stars <= 5
		by[a.stars - 1] += 1
		if not plain_at.has(a.key) or (plain_at[a.key] as Vector3).distance_to(a.position) > 0.01:
			moved += 1
	m._check("every wild animal has its stars (%d animals: %s by stars) and none stands anywhere else for it (%d moved; unstarred with the switch off: %s)" % [wl.animals.size(), str(by), moved, str(plain_all_one)],
		in_range and wl.animals.size() > 20 and by[0] > by[4] and by[1] + by[2] + by[3] + by[4] > 0 and moved == 0 and plain_all_one)
	wl.build()
	await m._wait(0.3)
	var again: bool = wl.animals.all(func(a): return first.get(a.key, 0) == a.stars)
	m._check("built again, each has the stars it had", again and wl.animals.size() == first.size())

	# --- catching one, the pen, the save
	Game.sheep_count = 2 # room in the pen
	Game.flags.erase("penned")
	var rabbits: Array = wl.animals.filter(func(a): return a.species == "rabbit" and not a.penned)
	if rabbits.is_empty():
		m._check("a rabbit to catch", false)
		_restore(keep)
		return
	var r = rabbits[0]
	for a in rabbits: # one with stars to lose, if there is one
		if a.stars >= 2:
			r = a
			break
	var wild_key: String = r.key
	var s0: int = r.stars
	wl.frightened(r)
	var following_stars: int = r.stars
	wl.pen_it(r)
	var entry: Dictionary = wl.penned_list()[-1]
	m._check("caught and penned, the rabbit keeps its stars (%d wild, %d following, %d in the pen, %d in the save's list) and its heading shows them ('%s')" % [s0, following_stars, r.stars, int(entry.get("stars", 0)), r.display_name()],
		r.penned and following_stars == s0 and r.stars == s0 and int(entry.get("stars", 0)) == s0 and r.display_name().ends_with(Stars.text(s0)))
	var next_roll: int = wl.stars_for(wild_key)
	var differs := 0
	for i in 300:
		if Stars.roll("%d:x_%d:0" % [wl.SEED, i]) != Stars.roll("%d:x_%d:%d" % [wl.SEED, i, Game.day]):
			differs += 1
	m._check("the animal that turns up in its place is another, with a roll of its own (%d star, from the day this one was caught; of 300 places %d change)" % [next_roll, differs],
		next_roll == Stars.roll("%d:%s:%d" % [wl.SEED, wild_key, Game.day]) and differs > 100)
	m.sheep_list[0].stars = 5
	m.sheep_list[1].stars = 3
	m._save_game()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Game.save_path))
	var saved_pen: Array = (d.get("flags", {}) as Dictionary).get("penned", [])
	var saved_flock: Array = d.get("sheep_stars", [])
	Game.flags["penned"] = saved_pen # as a load brings it back: numbers as floats
	wl.build()
	await m._wait(0.4)
	var back: Array = wl.penned()
	m._check("the save keeps them (penned %s, flock %s) and a rebuild from it gives the rabbit its stars back (%d)" % [str(saved_pen.map(func(e): return int(e.get("stars", 0)))), str(saved_flock.map(func(x): return int(x))), back[0].stars if not back.is_empty() else 0],
		saved_pen.size() == 1 and int(saved_pen[0].get("stars", 0)) == s0 and saved_flock.size() >= 2 and int(saved_flock[0]) == 5 and int(saved_flock[1]) == 3
		and back.size() == 1 and back[0].stars == s0)
	# penned before animals had stars
	(wl.penned_list()[0] as Dictionary).erase("stars")
	wl.build()
	await m._wait(0.3)
	var old1: int = wl.penned()[0].stars
	var kept1 := int((wl.penned_list()[0] as Dictionary).get("stars", 0))
	wl.build()
	await m._wait(0.3)
	m._check("one penned before there were stars is rolled once and keeps it (%d, written to the list: %d, the same again: %d)" % [old1, kept1, wl.penned()[0].stars],
		old1 >= 1 and old1 <= 5 and kept1 == old1 and wl.penned()[0].stars == old1)

	# --- its fibre carries its stars, and the knit can't be less
	var pet = wl.penned()[0]
	pet.stars = 4
	Game.flags.erase("wild")
	Game.flags.erase("yarn_stars")
	Game.flags.erase("pranks")
	Game.inv.erase("angora")
	Game.inv.erase("wool")
	var comb_row: Dictionary = pet.ke_actions()[0]
	wl.combed(pet)
	m._check("combed, a four-star rabbit gives four-star angora ('%s'; bag: %d, %s)" % [str(comb_row["label"]), Game.count("angora"), Game.star_summary("angora")],
		Game.count("angora") == 1 and Game.best_stars("angora") == 4 and str(comb_row["label"]).contains(Stars.text(4)))
	# --- note 11 and 27 (2026-12-05): no shearing in the wild; penned animals and the sheep show a coat meter
	await m._wait(2.8) # the coat is looked at every couple of seconds
	var meter := pet.get_node_or_null("CoatMeter") as Node3D
	var pf: float = float(meter.get_meta("frac", -1.0)) if meter else -1.0
	m._check("a just-combed penned rabbit shows a coat meter, empty-ish and not gold (frac %.2f)" % pf, meter != null and pf < 1.0 and not pet.has_fur())
	var wild_one: Node3D = null
	for a in wl.animals:
		if is_instance_valid(a) and not a.penned and not a.caught:
			wild_one = a
			break
	if wild_one != null:
		var wrows: Array = wild_one.ke_actions()
		m._check("a wild animal's menu has no shear row, only a greyed 'bring it home' (%s), and no coat meter" % str(wrows.map(func(r): return r["label"])),
			not wrows.any(func(r): return r["id"] == "comb") and not wrows[0]["enabled"] and wild_one.get_node_or_null("CoatMeter") == null)
		var wild0 := Game.count(wild_one.fibre())
		wl.combed(wild_one)
		m._check("combing a wild animal does nothing", Game.count(wild_one.fibre()) == wild0)
	var wild_flags: Dictionary = (Game.flag("wild", {}) as Dictionary).duplicate()
	wild_flags[pet.key] = Game.day - 5
	Game.set_flag("wild", wild_flags)
	await m._wait(2.8)
	meter = pet.get_node_or_null("CoatMeter") as Node3D
	m._check("once its coat is back the meter is full (gold)", pet.has_fur() and meter != null and float(meter.get_meta("frac", 0.0)) >= 1.0)
	var ewe_m := m.sheep_list[0].get_node_or_null("CoatMeter") as Node3D
	m._check("the farm's sheep show the coat meter too", ewe_m != null)
	m.cam_target = pet.global_position
	m.cam_dist = 6.0
	await m._wait(0.5)
	await m._shot("97_coat_meters.png")
	Game.add_item("wool", 2)
	var rows: Array = wl.knit_rows().filter(func(x): return x["id"] == "knit_fibre:angora")
	var sw0 := Game.sweaters.size()
	m._knit_fibre = "angora"
	m._knit_units = m._auto_units("angora", 2)
	var settle1: int = m.knit_settle() # autopilot (2026-12-03): the units' average, ★★★★ + ★ + ★ = ★★
	m._finish_knit(settle1)
	var q1: int = Game.sweaters[-1] if Game.sweaters.size() == sw0 + 1 else 0
	var t1: String = str(Game.sweater_tiers[-1]) if Game.sweaters.size() == sw0 + 1 else ""
	m._check("the chair's row says so ('%s'), and on autopilot the sweater is the units' average (%s, %s from ★★★★ angora and two plain wool), tagged angora, the yarn used (%d wool, %d angora, ledger '%s')" % [str(rows[0]["label"]) if not rows.is_empty() else "no row", Stars.text(q1), t1, Game.count("wool"), Game.count("angora"), Game.star_summary("angora")],
		not rows.is_empty() and str(rows[0]["label"]).contains(Stars.text(4)) and str(rows[0]["label"]).contains("Common")
		and q1 == 2 and settle1 == q1 and t1 == "common" and str(Game.sweater_fibres[-1]) == "angora" and Game.count("wool") == 0 and Game.count("angora") == 0 and Game.star_summary("angora") == "")

	# --- a sheep's wool
	var ewe = m.sheep_list[0]
	ewe.stars = 5
	ewe.wool = 1.0
	m._finish_shear(ewe)
	Game.add_item("wool", 4) # Rosa's: plain
	# The knit menu (knit_craft.gd) shows the stars as the units' average: two five-star balls and a plain one make four.
	var counts: Array = Game.star_counts("wool")
	var menu_stars: int = preload("res://scripts/knit_craft.gd").stars_of([{"id": "wool", "stars": 5}, {"id": "wool", "stars": 5}, {"id": "wool", "stars": 1}])
	var chair_label := "%s units by star, menu stars %d" % [str(counts), menu_stars]
	m._check("a five-star sheep's two balls of wool are five-star among plain ones (%d wool: %s), and the knit menu counts them (%s)" % [Game.count("wool"), Game.star_summary("wool"), chair_label],
		Game.count("wool") == 6 and Game.star_summary("wool") == "%s ×2" % Stars.text(5) and counts == [4, 0, 0, 0, 2] and menu_stars == 4)
	var bag_back: Dictionary = JSON.parse_string(JSON.stringify(Game.to_dict()))
	var led_back: Dictionary = (bag_back.get("flags", {}) as Dictionary).get("yarn_stars", {})
	m._check("the bag's stars go through a save (read back: '%s')" % Stars.summary(led_back, "wool", 6), Stars.summary(led_back, "wool", 6) == "%s ×2" % Stars.text(5))
	Game.take_item("wool", 1) # anything else that takes wool takes the plainest
	var after_take := Game.star_summary("wool")
	m._knit_fibre = ""
	m._knit_units = m._auto_units("", 3)
	m._finish_knit(m.knit_settle())
	var q2: int = Game.sweaters[-1]
	var left := Game.star_summary("wool")
	Game.add_item("wool", 1)
	m._knit_fibre = ""
	m._knit_units = m._auto_units("", 3)
	m._finish_knit(m.knit_settle())
	var q3: int = Game.sweaters[-1]
	m._check("wool taken for something else is the plainest (still %s); the old rows take one starred ball and two plain, so two autopilot knits give two %s sweaters (%s, then %s: ★★★★★ + ★ + ★ averaged; one starred ball left between them: '%s'; %d wool left, '%s')" % [after_take, Stars.text(2), Stars.text(q2), Stars.text(q3), left, Game.count("wool"), Game.star_summary("wool")],
		after_take == "%s ×2" % Stars.text(5) and q2 == 2 and q3 == 2 and left == "%s ×1" % Stars.text(5) and Game.count("wool") == 0 and Game.star_summary("wool") == "")
	Game.add_item("wool", 3) # Gran's three, Act 1's: plain
	var plain_best := Game.best_stars("wool")
	m._knit_fibre = ""
	m._knit_units = m._auto_units("", 3)
	var settle4: int = m.knit_settle()
	m._finish_knit(settle4)
	var q4: int = Game.sweaters[-1]
	Game.add_starred("wool", 3, 2)
	m._knit_fibre = ""
	m._knit_units = m._auto_units("", 3)
	var played5: int = preload("res://scripts/knit_craft.gd").final_stars(m._knit_units, 4)
	m._finish_knit(played5)
	var q5: int = Game.sweaters[-1]
	m._check("plain wool (Gran's, Rosa's) knits one star on autopilot (%s, best %d star); and the knitting game raises three ★★ balls' sweater to what she played (%s)" % [Stars.text(q4), plain_best, Stars.text(q5)],
		plain_best == 1 and q4 == 1 and q5 == 4)
	Game.flags.erase("yarn_stars")
	Game.inv.erase("wool")

	# --- a stray's stars stay with it
	var strays0: Array = m.homestead.strays.duplicate()
	var strays_flag = Game.flags.get("strays", null)
	m.homestead._add_stray(Vector3(13.5, 0, -14.0), 4)
	m.homestead._add_stray(Vector3(14.5, 0, -14.0))
	m.homestead._save_strays()
	var sf: Array = Game.flag("strays", [])
	var rolled: int = m.homestead.strays[-1].stars
	m._check("strays are starred and their stars are kept with their places (%s)" % str(sf),
		sf.size() == strays0.size() + 2 and int(sf[-2][2]) == 4 and int(sf[-1][2]) == rolled and rolled >= 1 and rolled <= 5)
	for s in m.homestead.strays.duplicate():
		if not strays0.has(s):
			m.homestead.strays.erase(s)
			s.queue_free()
	if strays_flag == null:
		Game.flags.erase("strays")
	else:
		Game.flags["strays"] = strays_flag

	# --- a kid's armful, a granny's basket
	var wk = m.workers
	var kid := FakeKid.new()
	ewe.stars = 5
	ewe.wool = 1.0
	wk._shear(kid, ewe)
	var granny := {"id": "wk_granny_test", "name": "Test", "skill": 1, "wool": 1, "fibres": {}, "knit": {}, "done": []}
	wk._add_yarn(granny, "wool", int(kid.carry.get("wool", 0)))
	wk._unload_stars(kid.vid, wk._stars_of(granny))
	var basket: String = wk._yarn_text(granny)
	wk._start(granny)
	var gk: Dictionary = granny.get("knit", {})
	m._check("a kid shearing the five-star sheep carries five-star wool to a granny (%s), and she knits like the autopilot: her sweater is the average of ★★★★★, ★★★★★ and her plain ball, %s (all three balls used: %d left)" % [basket, Stars.text(int(gk.get("q", 0))), int(granny["wool"])],
		int(kid.carry.get("wool", 0)) == 2 and basket.contains(Stars.text(5)) and int(gk.get("q", 0)) == 4 and int(gk.get("star", 0)) == 5 and int(granny["wool"]) == 0)
	Game.flags.erase("yarn_stars")
	Game.inv["wool"] = 5
	Game.add_starred("wool", 1, 3)
	var to := {}
	Stars.move_best(Game.yarn_stars(), to, "wool", Game.count("wool"), 3)
	Game.take_item("wool", 3)
	m._check("wool given to a granny takes her best ball with it (granny's: '%s', left in the bag: '%s')" % [Stars.summary(to, "wool", 3), Game.star_summary("wool")],
		Stars.summary(to, "wool", 3) == "%s ×1" % Stars.text(3) and Game.star_summary("wool") == "")

	# --- what shows: the stars over its head, and the glow
	var other = m.sheep_list[1]
	other.stars = 4
	ewe.stars = 5
	ewe.wool = 1.0
	await m._wait(0.2)
	var word := ewe.get_node_or_null("StarBadge/Stars") as Label3D
	var glow := ewe.get_node_or_null("StarBadge/StarGlow") as MeshInstance3D
	var lights: int = ewe.find_children("*", "Light3D", true, false).size()
	var mat: StandardMaterial3D = (glow.mesh as QuadMesh).material if glow else null
	m._check("a five-star sheep shows its stars ('%s') and a light golden glow: one unshaded, additive quad, no shadow, no light (%d lights); a four-star one shows '%s' and no glow" % [word.text if word else "-", lights, (other.get_node("StarBadge/Stars") as Label3D).text if other.get_node_or_null("StarBadge/Stars") else "-"],
		word != null and word.text == Stars.text(5) and glow != null and lights == 0 and mat != null and mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
		and mat.blend_mode == BaseMaterial3D.BLEND_MODE_ADD and glow.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and mat.albedo_color.g > 0.6 and mat.albedo_color.b < 0.5
		and other.get_node_or_null("StarBadge/StarGlow") == null and (other.get_node("StarBadge/Stars") as Label3D).text == Stars.text(4))
	Stars.show_labels(m.get_tree(), false)
	var hid: bool = not word.visible and glow.visible
	Stars.show_labels(m.get_tree(), true)
	m._check("the stars over heads can be hidden at once, as in a story scene, on the title and in the photo camera, the glow staying (%s), and they aren't drawn through walls" % str(hid), hid and word.visible and not word.no_depth_test)
	Game.flags.erase("yarn_stars")
	Stars.on = false
	var read := [Game.best_stars("wool"), Game.star_summary("wool"), Game.spend_star_yarn("wool", 0)]
	Game.add_starred("wool", 0, 5)
	Stars.on = true
	var read_on := Game.best_stars("wool")
	m._check("reading the bag's stars never writes a flag (off: %s, on: %d; flag there: %s)" % [str(read), read_on, str(Game.flags.has("yarn_stars"))], not Game.flags.has("yarn_stars") and read == [1, "", 1] and read_on == 1)
	ewe.hold(6.0)
	other.hold(6.0)
	m.player.walk([])
	m.player.position = m._open_near(ewe.position + Vector3(2.2, 0, 2.2), 2.0)
	m.cam_target = ewe.position + Vector3(0, 0.4, 0)
	m.cam_dist = 7.0
	await m._wait(1.0)
	await m._shot("94_stars_sheep.png")
	# a wild one: its glow goes with it when it's culled
	var wild: Array = wl.animals.filter(func(a): return not a.penned and a.species == "fox")
	if wild.is_empty():
		wild = wl.animals.filter(func(a): return not a.penned)
	var fox = wild[0]
	fox.stars = 5
	var far: Vector3 = m._open_near(fox.position + Vector3(0, 0, 0), 2.0)
	m.player.position = m._open_near(Vector3(6, 0, 2.5) if fox.position.distance_to(Vector3(6, 0, 2.5)) > 90.0 else fox.position + Vector3(-110, 0, 0), 8.0)
	if m.player.position.distance_to(fox.position) < 80.0: # the map's edge: the other way
		m.player.position = m._open_near(fox.position + Vector3(110, 0, 0), 8.0)
	m.cam_target = m.player.position
	await m._wait(0.6)
	wl._cull(true)
	var fglow := fox.get_node_or_null("StarBadge/StarGlow") as MeshInstance3D
	var hidden: bool = fglow != null and not fox.visible and not fglow.is_visible_in_tree() and fox.process_mode == Node.PROCESS_MODE_DISABLED
	var gap: float = m.player.position.distance_to(fox.position)
	fox.hold(8.0)
	m.player.position = m._open_near(far + Vector3(3.0, 0, 3.0), 3.0)
	m.cam_target = fox.position + Vector3(0, 0.3, 0)
	m.cam_dist = 6.0
	await m._wait(0.8)
	wl._cull(true)
	fox.fleeing = 0.0
	fox.hold(8.0)
	await m._wait(0.6)
	m._check("a five-star wild animal glows too, and its glow is hidden and still with it past the cull distance (%.0f m off: hidden %s; back beside it: shown %s)" % [gap, str(hidden), str(fglow != null and fglow.is_visible_in_tree())],
		hidden and gap > wl.CULL and fglow.is_visible_in_tree())
	await m._shot("94_stars_wild.png")
	_restore(keep)


func _restore(keep: Dictionary) -> void:
	m.wildlife.clear()
	Game.flags = keep["flags"]
	Game.inv = keep["inv"]
	Game.coins = keep["coins"]
	Game.day = keep["day"]
	Game.hour = keep["hour"]
	Game.time_running = keep["clock"]
	Game.knit_xp = keep["xp"]
	Game.sweaters = keep["sweaters"]
	Game.sweater_designs = keep["designs"]
	Game.sweater_fibres = keep["fibres"]
	Game.wardrobe = keep["wardrobe"]
	Game.worn_design = keep["worn"][0]
	Game.worn_quality = keep["worn"][1]
	Game.sheep_count = keep["sheep"]
	for i in mini(m.sheep_list.size(), (keep["flock"] as Array).size()):
		m.sheep_list[i].stars = int(keep["flock"][i])
	m.player.position = keep["pos"]
	m.cam_dist = keep["cam_dist"]
	Game.sync_slots()
