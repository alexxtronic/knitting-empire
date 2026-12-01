extends RefCounted
## --only=explore: the bigger world of 2026-11-26 (scripts/explore.gd, horse.gd, crabs.gd,
## data/explore.json, data/horse.json, the new lands in data/regions.json and their animals in
## data/wildlife.json). The huts and their chests, the treasure patches on open ground, digging one
## with the shovel (Gran's first, a refill one greening over again, a one-off staying dug), a chest's
## found needles lifting the needle floor, the Deep Mire out of reach until Steve's waders, the tent
## (pitched, a short night without a fire, every bar full with one, packed up), the horse (bought from
## Lars, G on and off, faster in the saddle, whistled over), the crabs digging in, the far lands'
## animals and their fibres only wanted once seen, and the save keeping it all.
## Saves 75_explore_*.png. Leaves the flags, her things, the coins and where she stood as it found them.

const EmpireGoals = preload("res://scripts/empire_goals.gd")
const SweaterSale = preload("res://scripts/sweater_sale.gd")
const Town = preload("res://scripts/town.gd")
const Stars = preload("res://scripts/stars.gd")
const KnitGame = preload("res://scripts/knit_game.gd")
const Explore = preload("res://scripts/explore.gd")
const Regions = preload("res://scripts/regions.gd")
const Catalog = preload("res://scripts/catalog.gd")

var m: Node


func _look(at: Vector3, dist: float, pitch: float, secs := 2.0) -> void:
	m.player.position = m._open_near(at, 3.0) if not m._walkable(m._cell(at)) else at
	m.cam_glide = {"pos": at, "dist": dist, "pitch": pitch}
	await m._wait(secs)


## Whether a walk from `a` gets all the way to `b` (_find_path gives a partial path to an unreachable goal).
func _reaches(a: Vector3, b: Vector3) -> bool:
	var path: Array = m._find_path(a, b)
	return not path.is_empty() and Vector2((path[path.size() - 1] as Vector3).x - b.x, (path[path.size() - 1] as Vector3).z - b.z).length() < 1.2


## The chests of 2026-12-01: Alex's closed model on every one and his open one once it's opened,
## three more that stand by themselves, each chest's stars and what a starred one adds.
func _chest_checks(ex, beach_chest, farm: Vector3) -> void:
	var alone: Array = ex.chests.filter(func(c): return c.alone)
	var listed: int = Town.built.filter(func(b): return b[1] == "chest" and alone.has(b[0])).size()
	var reach: bool = alone.all(func(c): return _reaches(farm, m._open_near(c.global_position + c.global_transform.basis.z * 0.9, 0.6)))
	m._check("three chests stand by themselves (%s), each in the world editor (%d) and walkable to from the farm (%s): ten chests where there were seven" % [str(alone.map(func(c): return c.hut_id)), listed, str(reach)],
		alone.size() == 3 and listed == 3 and reach and ex.chests.size() == 10)
	var modelled: bool = ex.chests.all(func(c): return c.shut != null and c.opened != null and c.lid == null and not c.shut.find_children("*", "MeshInstance3D", true, false).is_empty() and not c.opened.find_children("*", "MeshInstance3D", true, false).is_empty())
	var shut_ok: bool = ex.chests.all(func(c): return c == beach_chest or (c.shut.visible and not c.opened.visible))
	m._check("every chest is the closed chest model (%s), shut until it's opened (%s); the opened one shows the open model" % [str(modelled), str(shut_ok)],
		modelled and shut_ok and beach_chest.opened.visible and not beach_chest.shut.visible)
	for c in ex.chests: # what a load does (explore.apply())
		c.refresh()
	m._check("... and still does after a load", beach_chest.opened.visible and not beach_chest.shut.visible)
	# --- stars
	var plain: bool = ex.chests.all(func(c): return c.stars == 1 and c.get_node_or_null("StarBadge") == null)
	var on0: bool = Stars.on
	Stars.on = true
	ex.restar()
	var rolls := {}
	for c in ex.chests:
		rolls[c.hut_id] = c.stars
	ex.restar()
	var same: bool = ex.chests.all(func(c): return int(rolls[c.hut_id]) == c.stars and c.stars >= 1 and c.stars <= 5)
	print("EXPLORE chest stars ", rolls)
	var badged: bool = ex.chests.all(func(c): return (c.get_node_or_null("StarBadge") == null) == c.is_open())
	m._check("with the stars off every chest is one star with nothing over it (%s); on, each rolls its own from its id, the same again (%s), and wears them until it's opened (%s)" % [str(plain), str(same), str(badged)],
		plain and same and badged and str(beach_chest.display_name()) != "")
	var by_id := {}
	for c in ex.chests:
		by_id[c.hut_id] = c
	Explore.force_stars = {"hills_chest": 3, "meadow_chest": 5, "dunes_north_chest": 1}
	ex.restar()
	var five = by_id["meadow_chest"]
	var glow: bool = five.get_node_or_null("StarBadge/StarGlow") != null and by_id["hills_chest"].get_node_or_null("StarBadge/StarGlow") == null
	Game.hour = 20.5
	await _look(five.global_position + five.global_transform.basis.z * 1.3, 5.0, 24.0)
	await m._shot("75_explore_chest_five_star.png")
	Game.hour = 11.0
	await _look(five.global_position + five.global_transform.basis.z * 1.3, 4.5, 30.0, 1.2)
	await m._shot("75_explore_chest_closed.png")
	# one star: only what's in it
	var wool0: int = Game.count("wool")
	var fen0: int = Game.count("fennec_fibre")
	var coins0: int = Game.coins
	ex.open_chest(by_id["dunes_north_chest"])
	var one_ok: bool = Game.count("wool") == wool0 and Game.count("fennec_fibre") == fen0 + 2 and Game.coins == coins0 + 180
	# three stars: 250c, two three-star balls of wool and one of the land's fibre on top
	var coy0: int = Game.count("coyote_fibre")
	coins0 = Game.coins
	ex.open_chest(by_id["hills_chest"])
	var three_ok: bool = Game.count("wool") == wool0 + 2 and Game.best_stars("wool") == 3 and Game.count("coyote_fibre") == coy0 + 2 and Game.coins == coins0 + 120 + 250
	m._check("a one-star chest gives its own contents (%s); a three-star one 250c, two ★★★ wool and the land's fibre on top (%s)" % [str(one_ok), str(three_ok)], one_ok and three_ok)
	var two: Array = ex.star_bonus(2, "hills")
	var four: Array = ex.star_bonus(4, "hills")
	m._check("two stars add 150c and 2 two-star wool (%s), four 500c and 2 Legendary wool (%s)" % [str(two), str(four)],
		two == [["coins", 150, 0], ["starred", "wool", 2, 2]] and four == [["coins", 500, 0], ["starred", "wool", 2, 5]])
	# five stars: 1,000c, two Legendary wool and the golden needles
	var floor1: int = m.empire.needle_floor()
	coins0 = Game.coins
	ex.open_chest(five)
	await m._wait(0.3)
	var led: Array = (Game.flags.get("yarn_stars", {}) as Dictionary).get("wool", [0, 0, 0, 0])
	m._check("a five-star chest glows (%s) and gives 1,000c on top of its own 100c (%d), two ★★★★★ wool (best %d, ledger %s) and the golden needles: every knit %s now (floor %d -> %d)" % [str(glow), Game.coins - coins0, Game.best_stars("wool"), str(led), KnitGame.rarity_name(m.empire.needle_floor()), floor1, m.empire.needle_floor()],
		glow and Game.coins == coins0 + 1100 and Game.count("wool") == wool0 + 4 and Game.best_stars("wool") == 5 and int(led[3]) == 2 and int(led[1]) == 2
		and Game.has_item("golden_needles") and m.empire.needle_floor() == 5 and five.opened.visible and five.get_node_or_null("StarBadge") == null)
	await m._shot("75_explore_chest_open.png")
	m.hud.hide_dialogue()
	Explore.force_stars = {}
	Stars.on = on0
	ex.restar()


## Sunscald Dunes a fifth bigger, its cactuses and palms, the beach's palms, and every new tree on
## the world editor's Place list (2026-12-01).
func _desert_checks(ex, farm: Vector3) -> void:
	var rg = m.regions
	var walk: Rect2 = Regions._rect(rg.defs["dunes"]["walk"])
	var was := 110.0 * 54.0
	var inside: bool = Regions.BOUNDS.encloses(walk) and walk.encloses(Rect2(150.0, -4.0, 110.0, 54.0))
	var sunwell: Node3D = m.hamlets.node_of("sunwell") if m.get("hamlets") else null
	var kept: bool = (sunwell == null or walk.has_point(Vector2(sunwell.global_position.x, sunwell.global_position.z)))
	for h in ex.huts:
		if str(h[1].get("id", "")) == "dune_ruin":
			kept = kept and walk.has_point(Vector2((h[0] as Node3D).global_position.x, (h[0] as Node3D).global_position.z))
	for p in ex.patches:
		if str(p.id).begins_with("dunes_"):
			kept = kept and walk.has_point(Vector2(p.position.x, p.position.z)) and _reaches(farm, p.position)
	var corners: bool = true
	for c in [Vector3(walk.position.x + 2.0, 0, walk.position.y + 2.0), Vector3(walk.end.x - 3.0, 0, walk.position.y + 2.0), Vector3(walk.position.x + 2.0, 0, walk.end.y - 2.0)]:
		corners = corners and _reaches(farm, m._open_near(c, 4.0))
	m._check("Sunscald Dunes is a fifth bigger (%.0f m2, was %.0f: +%.1f%%), inside the map and round the old dunes (%s), its ruin, patches and Sunwell still in it and reachable (%s), the new corners walkable to (%s)" % [walk.get_area(), was, 100.0 * (walk.get_area() / was - 1.0), str(inside), str(kept), str(corners)],
		walk.get_area() >= was * 1.195 and walk.get_area() <= was * 1.22 and inside and kept and corners)
	# what grows there now
	var counts := {}
	var stray := 0
	var grounds := {"dunes": Regions._rect(rg.defs["dunes"]["ground"]), "beach": Regions._rect(rg.defs["beach"]["ground"])}
	var a_palm = null
	var a_cactus = null
	for el in m.god.els:
		if not el.scenery or el.deleted:
			continue
		var land: String = str(el.kind).get_slice("-", 0)
		if not grounds.has(land) or not ("tree_palm" in el.kind or "cactus_" in el.kind):
			continue
		counts[el.kind] = int(counts.get(el.kind, 0)) + 1
		if not (grounds[land] as Rect2).has_point(Vector2(el.xf.origin.x, el.xf.origin.z)):
			stray += 1
		if el.kind == "dunes-tree_palm" and a_palm == null:
			a_palm = el
		if el.kind == "dunes-cactus_saguaro" and not el.cut and a_cactus == null and rg.relief(el.xf.origin.x, el.xf.origin.z) < 0.3:
			a_cactus = el
	print("EXPLORE desert plants ", counts)
	var want := ["dunes-tree_palm", "dunes-tree_palm_small", "dunes-cactus_saguaro", "dunes-cactus_barrel", "dunes-cactus_prickly", "dunes-cactus_organ", "beach-tree_palm", "beach-tree_palm_small"]
	m._check("palms along the beach and in the dunes, four kinds of cactus in the dunes (%s), none off its land (%d)" % [str(counts), stray],
		want.all(func(k): return int(counts.get(k, 0)) >= 8) and stray == 0)
	var trunk: Array = m.god._block_rects(a_palm) if a_palm != null else []
	m._check("a palm blocks the walking grid by its trunk only (%s)" % str(trunk), trunk.size() == 1 and (trunk[0] as Rect2).size.x <= 1.2)
	# the world editor's Place list has every tree of the three packs, the cactuses and the chests
	var opts := {}
	for o in m.god.place_options():
		opts[str(o[0])] = str(o[2])
	var trees := ["tree_palm", "tree_palm_small", "tree_willow", "tree_maple_red", "tree_oak", "tree_fir", "tree_sapling"]
	var others := ["cactus_saguaro", "cactus_barrel", "cactus_prickly", "cactus_organ", "chest_closed", "chest_open"]
	m._check("all seven new trees are under Trees in the world editor's Place list, the cactuses and chests listed too",
		trees.all(func(t): return str(opts.get("scenery:" + t, "")) == "Trees") and others.all(func(t): return opts.has("scenery:" + t)))
	if a_cactus != null:
		await _look(a_cactus.xf.origin, 15.0, 22.0, 2.5)
		await m._shot("75_explore_cactus.png")
	if a_palm != null:
		await _look(a_palm.xf.origin, 22.0, 20.0, 2.5)
		await m._shot("75_explore_dunes_palms.png")
	await _look(Vector3(30, 0, 46), 30.0, 24.0, 2.5)
	await m._shot("75_explore_beach_palms.png")
	await _look(Vector3(200, 0, -8), 40.0, 40.0, 2.5)
	await m._shot("75_explore_dunes_north.png")


func run(main: Node) -> void:
	m = main
	var ex = m.explore
	var keep := {"flags": Game.flags.duplicate(true), "inv": Game.inv.duplicate(true), "coins": Game.coins, "day": Game.day,
		"hour": Game.hour, "energy": Game.energy, "fullness": Game.fullness, "happiness": Game.happiness, "warmth": Game.warmth,
		"clock": Game.time_running, "pos": m.player.position}
	Game.time_running = false
	Game.hour = 11.0
	m.hud.hide_dialogue()
	m.hud.tip_panel.visible = false
	Game.flags.erase("explore")
	Game.flags.erase("tent")
	Game.flags.erase("horse")
	Game.inv.erase("waders")
	Game.inv.erase("tent")
	for id in ex.needle_defs():
		Game.inv.erase(str(id))
	m._rebuild_grid()
	ex.apply()
	# --- the huts and their chests
	var kinds := {}
	for h in ex.huts:
		kinds[str(h[1].get("kind", ""))] = int(kinds.get(str(h[1].get("kind", "")), 0)) + 1
	var listed: int = Town.built.filter(func(b): return ex.huts.any(func(h): return h[0] == b[0])).size()
	var solid: bool = ex.huts.all(func(h): return not m._walkable(m._cell((h[0] as Node3D).global_position)))
	m._check("the huts stand (%s), each in the world editor (%d) and solid on the walking grid (%s), with %d chests" % [str(kinds), listed, str(solid), ex.chests.size()],
		int(kinds.get("beach_hut", 0)) == 5 and kinds.has("stilt_hut") and kinds.has("ruin") and kinds.has("bothy") and kinds.has("stone_circle") and kinds.has("cairn") and listed == ex.huts.size() and solid and ex.chests.size() == 10)
	var open_chests: bool = ex.chests.all(func(c): return m._walkable(m._cell(c.global_position + c.global_transform.basis.z * 0.9)))
	m._check("every chest can be walked up to (not: %s)" % str(ex.chests.filter(func(c): return not m._walkable(m._cell(c.global_position + c.global_transform.basis.z * 0.9))).map(func(c): return c.hut_id)), open_chests)
	# --- the patches
	var on_open: bool = ex.patches.all(func(p): return m._walkable(m._cell(p.position)))
	m._check("%d treasure patches, each on open ground" % ex.patches.size(), ex.patches.size() == (ex.data.get("patches", []) as Array).size() and on_open)
	var sparkly: bool = ex.patches.all(func(p): return p.sparks.size() == 4 and p.sparks.all(func(e): return (e[0] as MeshInstance3D).visible == ex.can_dig(p)))
	m._check("every patch she can dig has a sparkle over it (%s), and one material draws them all" % str(sparkly),
		sparkly and ex.patches.all(func(p): return (p.sparks[0][0] as MeshInstance3D).material_override == ex.sparkle_material()))
	var mire_p = ex.patches.filter(func(p): return p.id == "deep_mire")
	var mire_hut = ex.huts.filter(func(h): return str(h[1].get("id", "")) == "mire_hut")
	var farm := Vector3(10, 0, -3)
	# nothing on the map is shut by an item (Alex, 2026-12-01): the moat is waded, at a cost
	var way0: bool = not mire_p.is_empty() and _reaches(farm, mire_p[0].position)
	m._check("without waders the Deep Mire's island can still be reached (its patch: %s)" % ("a path" if way0 else "no path!"), way0 and m.regions.mire_zone(mire_p[0].position.x, mire_p[0].position.z) == 0)
	var pools_open: bool = m.regions.pools.all(func(p): return m._walkable(m._cell(Vector3(p.x, 0, p.y))) or not m._find_path(farm, m._open_near(Vector3(p.x, 0, p.y), 2.0)).is_empty())
	m._check("every one of the swamp's %d pools can be walked into" % m.regions.pools.size(), pools_open and m.regions.pools.size() > 0)
	var mc: Vector2 = m.regions.mire["centre"]
	var in_moat := Vector3(mc.x + float(m.regions.mire["half"].x) + float(m.regions.mire["moat"]) * 0.55, 0, mc.y)
	var back: Vector3 = m.player.position
	var dry_drop: float = m.hazards.drop()
	m.player.walk([])
	m.player.position = in_moat
	await m._wait(0.9)
	var e0 := Game.energy
	var running0: bool = Game.time_running
	Game.time_running = true
	m.player.walk([in_moat + Vector3(0.0, 0, 1.2), in_moat]) # along the moat and back
	await m._wait(0.5)
	Game.time_running = running0
	m._check("in the moat she stands %.2f m deep (y %.2f), walks at %.0f%% speed, the cold takes %.0f more off her warmth and it tires her (%.2f energy in half a second of walking)" % [
		m.regions.water_depth(in_moat.x, in_moat.z), m.player.position.y, m.player.wade_mult * 100.0, m.hazards.drop() - dry_drop, e0 - Game.energy],
		m.regions.mire_zone(in_moat.x, in_moat.z) == 1 and m.regions.water_depth(in_moat.x, in_moat.z) > 0.3 and m.player.position.y < -0.25 and m.player.wade_mult < 0.6 and m.hazards.drop() > dry_drop + 5.0 and Game.energy < e0)
	await m._shot("75_explore_wading.png")
	Game.add_item("waders", 1)
	await m._wait(0.9)
	m._check("in waders she wades at %.0f%% speed and the water costs her nothing more" % (m.player.wade_mult * 100.0), m.player.wade_mult > 0.8 and is_equal_approx(m.hazards.drop(), dry_drop))
	Game.inv.erase("waders")
	m.player.walk([])
	m.player.position = back
	await m._wait(0.3)
	# --- digging: Gran's first, with the shovel
	Game.add_item("shovel", 1)
	var gran = ex.patches.filter(func(p): return p.id == "gran_first")[0]
	await _look(gran.position + Vector3(0, 0, 2.5), 6.0, 40.0)
	await m._shot("75_explore_patch.png")
	await _look(gran.position + Vector3(5.0, 0, 7.0), 17.0, 34.0, 1.5) # from as far as the game's camera usually stands
	await m._shot("75_explore_patch_far.png")
	Game.hour = 21.5
	await m._wait(1.5)
	await m._shot("75_explore_patch_night.png")
	Game.hour = 11.0
	var acts: Array = m._actions_for(gran)
	var c0 := Game.coins
	var used: bool = m._tool_click("shovel", gran, Vector2.ZERO)
	var waited := 0.0
	while ex.can_dig(gran) and waited < 10.0:
		await m._wait(0.25)
		waited += 0.25
	m._check("a click with the shovel digs Gran's first patch (menu '%s'; %.1f s): +%dc, her note, and it's dug" % [str(acts[0]["label"]) if not acts.is_empty() else "?", waited, Game.coins - c0],
		used and not acts.is_empty() and acts[0]["id"] == "dig" and Game.coins - c0 == 40 and not ex.can_dig(gran) and m.hud.dlg_panel.visible)
	m.hud.hide_dialogue()
	# a refill patch and a one-off
	var refill = ex.patches.filter(func(p): return p.refill > 0)[0]
	var once = ex.patches.filter(func(p): return p.refill == 0 and p.id != "gran_first" and p.id != "deep_mire")[0]
	var before := Game.inv.duplicate(true)
	var c1 := Game.coins
	ex.dug(refill)
	ex.dug(once)
	var got: bool = Game.coins > c1 or Game.inv.hash() != before.hash()
	var day0 := Game.day
	Game.day = day0 + refill.refill
	ex.refresh()
	m._check("a dug patch loses its sparkle (%s), and a refilled one has it back (%s)" % [str(not (once.sparks[0][0] as MeshInstance3D).visible), str((refill.sparks[0][0] as MeshInstance3D).visible)],
		not (once.sparks[0][0] as MeshInstance3D).visible and (refill.sparks[0][0] as MeshInstance3D).visible)
	m._check("digging gives something (%s); after %d days %s greens over again, %s stays dug" % [str(got), refill.refill, refill.id, once.id],
		got and ex.can_dig(refill) and not ex.can_dig(once) and refill.green.visible and not once.green.visible)
	Game.day = day0
	ex.refresh()
	# --- a chest's found needles
	var floor0: int = m.empire.needle_floor()
	var beach_chest = ex.chests.filter(func(c): return c.hut_id == "beach_hut_5")[0]
	await _look(beach_chest.global_position + Vector3(0, 0, -3.0), 16.0, 30.0)
	await m._shot("75_explore_beach_huts.png")
	ex.open_chest(beach_chest)
	m._check("the beach hut's chest holds driftwood needles: the floor goes %d -> %d (%s), and it stays empty" % [floor0, m.empire.needle_floor(), m.empire.needle_name()],
		Game.has_item("driftwood_needles") and m.empire.needle_floor() == maxi(floor0, 2) and beach_chest.is_open() and m._actions_for(beach_chest)[0]["id"] == "noop")
	await _chest_checks(ex, beach_chest, farm)
	# --- Steve's waders (they make the wading easy; the island was never shut)
	var steve = m._villager("steve")
	var rows: Array = m._villager_actions(steve).map(func(a): return str(a["id"]))
	m._check("Steve sells waders and a tent (%s)" % str(rows.filter(func(r): return r.begins_with("ex_"))), rows.has("ex_waders") and rows.has("ex_tent"))
	Game.coins = 5000
	m._villager_action(steve, "ex_waders")
	await m._wait(0.3)
	var way: bool = _reaches(farm, mire_p[0].position)
	m._check("Steve's waders are bought, and the island's patch and its hut's chest are reachable", Game.has_item("waders") and way
		and _reaches(farm, m._open_near(ex.chests.filter(func(c): return c.hut_id == "mire_hut")[0].global_position, 1.0)))
	await _look((mire_hut[0][0] as Node3D).global_position + Vector3(0, 0, -4.0), 12.0, 32.0)
	await m._shot("75_explore_mire_hut.png")
	# the far huts
	for h in ex.huts:
		var kind := str(h[1].get("kind", ""))
		if kind == "ruin" or kind == "bothy":
			await _look((h[0] as Node3D).global_position + (h[0] as Node3D).global_transform.basis.z * 4.0, 12.0, 30.0, 2.5)
			await m._shot("75_explore_%s.png" % kind)
	# --- the tent
	m._villager_action(steve, "ex_tent")
	var spot: Vector3 = m._open_near(Vector3(-9.0, 0, 6.0), 2.0)
	var trows: Array = m.ground_actions(spot).map(func(a): return str(a["label"]))
	ex.pitch(spot, 0.0)
	await m._wait(0.3)
	var tacts: Array = m._actions_for(ex.tent).map(func(a): return str(a["label"])) if ex.tent else []
	m._check("bought, the tent pitches from the ground ring (%s) and has its menu (%s)" % [str(trows.filter(func(l): return l.begins_with("Pitch"))), str(tacts)],
		trows.has("Pitch your tent here") and ex.tent != null and Game.flags.has("tent") and not Game.has_item("tent") and tacts.size() == 2)
	Game.energy = 20.0
	Game.hour = 22.0
	await ex.sleep_in_tent()
	var short := Game.energy
	Game.hour = 22.0
	var f = m.bonfire.light(ex.tent.position + Vector3(2.6, 0, 1.0))
	Game.energy = 20.0
	Game.fullness = 30.0
	Game.happiness = 30.0
	Game.warmth = 30.0
	var full: bool = ex.fire_by_tent()
	await _look(ex.tent.position + Vector3(0, 0, 3.0), 7.0, 28.0, 2.5)
	await m._shot("75_explore_tent.png")
	await ex.sleep_in_tent()
	m._check("in the tent without a fire: %.0f energy (20 + %.0f); with a bonfire by it (%s) every bar is full (%.0f %.0f %.0f %.0f)" % [short, ex.tent_rest(), str(full), Game.energy, Game.fullness, Game.happiness, Game.warmth],
		is_equal_approx(short, 20.0 + ex.tent_rest()) and full and Game.energy >= 99.9 and Game.fullness >= 99.9 and Game.happiness >= 99.9 and Game.warmth >= 99.9)
	m.bonfire.put_out(f)
	ex.pack_up()
	m._check("packed up, the tent is back in her bag", Game.has_item("tent") and ex.tent == null and not Game.flags.has("tent"))
	# --- the horse
	var hz = m.horse
	var lars = m._villager("lars")
	var lrows: Array = m._villager_actions(lars).map(func(a): return str(a["id"]))
	Game.hour = 11.0
	m.player.position = m._open_near(Vector3(14.0, 0, 4.0), 1.0)
	m._villager_action(lars, "horse_buy")
	await m._wait(0.3)
	m._check("Lars sells a horse (%s): bought, she stands by Nora" % str(lrows.filter(func(r): return r.begins_with("horse"))),
		lrows.has("horse_buy") and hz.owned and hz.visible and Game.flags.has("horse") and hz.position.distance_to(m.player.position) < 4.5)
	hz.key()
	m._check("G beside her: Nora rides (x%.1f speed, sat in the saddle)" % m.player.ride_mult, hz.riding and m.player.riding and m.player.ride_mult > 2.0)
	var start: Vector3 = m.player.position
	var dest: Vector3 = m._open_near(start + Vector3(-24.0, 0, 0), 1.0)
	m.player.walk(m._find_path(start, dest))
	var t0 := Time.get_ticks_msec()
	waited = 0.0
	while not m.player.path.is_empty() and waited < 20.0:
		await m._wait(0.2)
		waited += 0.2
	var secs := float(Time.get_ticks_msec() - t0) / 1000.0
	var ride_speed: float = start.distance_to(m.player.position) / maxf(secs, 0.01)
	await _look(m.player.position, 6.0, 22.0, 0.8)
	await m._shot("75_explore_horse.png")
	m._check("riding she covers ground at %.1f m/s (her walk is %.1f), the horse under her" % [ride_speed, m.player.walk_speed],
		ride_speed > m.player.walk_speed * 1.6 and hz.position.distance_to(m.player.position) < 0.1)
	hz.key()
	m._check("G again: she's off, standing beside her", not hz.riding and not m.player.riding and is_equal_approx(m.player.ride_mult, 1.0))
	m.player.position = m._open_near(hz.position + Vector3(20.0, 0, 0), 1.0)
	hz.key()
	waited = 0.0
	while not hz._coming.is_empty() and waited < 15.0:
		await m._wait(0.25)
		waited += 0.25
	m._check("from 20 m off, G whistles her over (%.1f s, %.1f m off now)" % [waited, hz.position.distance_to(m.player.position)], hz._coming.is_empty() and hz.position.distance_to(m.player.position) < 4.0)
	# a game without a horse, loaded while she rides: on foot, at her own speed, no horse about
	hz.key()
	var horse_flag = Game.flags.get("horse")
	var mounted: bool = hz.riding and m.player.riding
	Game.flags.erase("horse")
	hz.apply()
	await m._wait(1.2)
	m._check("a horseless game loaded while she rides: on foot at her own speed, no horse (was riding: %s)" % str(mounted),
		mounted and not hz.owned and not hz.visible and not m.player.riding and is_equal_approx(m.player.ride_mult, 1.0) and not Game.flags.has("horse"))
	Game.flags["horse"] = horse_flag
	hz.apply()
	# --- the far lands' animals, the crabs, and who wants their fibre
	m.wildlife.build()
	await m._wait(0.6)
	var lands := {}
	for a in m.wildlife.animals:
		var land := str(a.info.get("land", ""))
		if land != "":
			lands[land] = int(lands.get(land, 0)) + 1
	m._check("the far lands have their own animals (%s)" % str(lands), lands.has("dunes") and lands.has("downs") and lands.has("swamp") and lands.has("beach"))
	Game.flags.erase("guide")
	var closed: bool = not EmpireGoals.fibre_open("vicuna_fibre") and EmpireGoals.fibre_open("fox_fibre")
	EmpireGoals.mark("vicuna", "seen")
	m._check("nobody asks for vicuna before she has seen one (%s), and they may once she has" % str(closed), closed and EmpireGoals.fibre_open("vicuna_fibre"))
	Game.flags.erase("guide")
	var crabs: Array = m.wildlife.crabs
	if not crabs.is_empty():
		var g: Node3D = crabs[0]
		await _look(g.global_position + Vector3(0, 0, -6.0), 7.0, 30.0, 1.5)
		await m._shot("75_explore_crabs.png")
		var b0: int = g.burrows
		m.player.position = g.global_position + Vector3(0.3, 0, 0.2)
		await m._wait(3.0)
		m._check("crabs on the beach (%d groups) dig in when she walks among them (%d)" % [crabs.size(), g.burrows - b0], g.burrows > b0)
	else:
		m._check("crabs on the beach", false)
	for spot2 in [[Vector3(200, 0, 20), "75_explore_dunes.png"], [Vector3(200, 0, -55), "75_explore_downs.png"]]:
		var w: Vector3 = spot2[0]
		await _look(w, 34.0, 34.0, 2.5)
		await m._shot(spot2[1])
	await _desert_checks(ex, farm)
	# --- over the hills (Alex, 2026-11-27: the hills and dunes were invisible walls)
	var rg = m.regions
	var hill: Array = []
	for md in rg.mounds: # the gentlest tall one
		if float(md[4]) > 2.5 and (hill.is_empty() or float(md[4]) / minf(float(md[2]), float(md[3])) < float(hill[4]) / minf(float(hill[2]), float(hill[3]))):
			hill = md
	var top := Vector3(float(hill[0]), 0, float(hill[1]))
	var foot: Vector3 = m._open_near(top + Vector3(-maxf(float(hill[2]), float(hill[3])) - 3.0, 0, 0), 6.0)
	var open_top: Vector3 = m._open_near(top, 3.0)
	var blocked_cells := 0
	var hill_cells := 0
	var steep_open := 0
	for gx in range(0, m.GRID_SIZE.x, 2):
		for gy in range(0, m.GRID_SIZE.y, 2):
			var cc: Vector3 = m._cell_center(Vector2i(gx, gy))
			if rg.relief(cc.x, cc.z) > rg.RELIEF_BLOCK:
				hill_cells += 1
				if not m._walkable(Vector2i(gx, gy)):
					blocked_cells += 1
				elif rg.slope(cc.x, cc.z) > rg.RELIEF_STEEP:
					steep_open += 1
	m._check("the hills and dunes can be walked over: a path from a hill's foot to its top (%.1f m up), %d%% of the hills' ground blocked (it was all of it), no face steeper than %.1f open (%d)" % [float(hill[4]), int(100.0 * blocked_cells / maxi(1, hill_cells)), rg.RELIEF_STEEP, steep_open],
		_reaches(foot, open_top) and float(blocked_cells) / maxf(1.0, float(hill_cells)) < 0.3 and steep_open == 0)
	m.player.position = foot
	m.player.walk(m._find_path(foot, open_top))
	m.autotest_jog = true
	m.cam_glide = {"pos": top, "dist": 26.0, "pitch": 28.0}
	var climb_t := 0.0
	while climb_t < 25.0 and Vector2(m.player.position.x - open_top.x, m.player.position.z - open_top.z).length() > 0.8:
		await m._wait(0.5)
		climb_t += 0.5
	m.autotest_jog = false
	await m._wait(0.6)
	var want_y: float = rg.relief(m.player.position.x, m.player.position.z)
	m._check("walking up it she stands on the hill, not in it (at %.2f m, the ground there %.2f m), the dog with her (%.2f m)" % [m.player.position.y, want_y, m.dog.position.y],
		want_y > 1.5 and absf(m.player.position.y - want_y) < 0.1 and m.dog.position.y > 0.3)
	await m._shot("75_explore_hilltop.png")
	# a click on the hillside lands on the hill, not on the flat ground behind it
	m.cam_glide = {}
	await m._wait(1.2)
	var side := Vector3(float(hill[0]) - float(hill[2]) * 0.45, 0, float(hill[1]))
	side.y = rg.relief(side.x, side.z)
	var sp: Vector2 = m.cam.unproject_position(side)
	var gp: Variant = m._ground_point(sp)
	var flat: Variant = Plane(Vector3.UP, 0.0).intersects_ray(m.cam.project_ray_origin(sp), m.cam.project_ray_normal(sp))
	m._check("a click on the hillside lands on it (%.1f m from the spot; the flat ground behind is %.1f m off)" % [Vector2(gp.x - side.x, gp.z - side.z).length() if gp != null else -1.0, Vector2(flat.x - side.x, flat.z - side.z).length() if flat != null else -1.0],
		gp != null and Vector2(gp.x - side.x, gp.z - side.z).length() < 1.2)
	# --- the save keeps it
	var saved: Dictionary = JSON.parse_string(JSON.stringify(Game.to_dict()))
	var sf: Dictionary = saved.get("flags", {})
	m._check("the save keeps what she dug and opened, and her horse (%s)" % str((sf.get("explore", {}) as Dictionary).get("dug", {}).keys()),
		(sf.get("explore", {}) as Dictionary).get("dug", {}).has("gran_first") and (sf.get("explore", {}) as Dictionary).get("opened", {}).has("beach_hut_5") and sf.has("horse"))
	# --- put it all back
	m.wildlife.clear()
	Game.flags = keep["flags"]
	Game.inv = keep["inv"]
	Game.coins = int(keep["coins"])
	Game.day = int(keep["day"])
	Game.hour = float(keep["hour"])
	for k in ["energy", "fullness", "happiness", "warmth"]:
		Game.set(k, float(keep[k]))
	Game.time_running = bool(keep["clock"])
	hz.apply()
	ex.apply()
	m._rebuild_grid()
	m.player.position = keep["pos"]
	m.cam_glide = {}
	m.cam_target = m.player.position
	m.hud.hide_dialogue()
