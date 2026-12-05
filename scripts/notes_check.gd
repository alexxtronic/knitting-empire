extends RefCounted
## --only=notes: Alex's play-test notes of 2026-12-01.
## The needs in two columns; the furniture's light bake read with the right UV map (no forced flag
## on the surfaces the import swapped); a room joined to the house gets a hinged door in its
## doorway; Take down finds the wall she points at high up its face; nothing of the world's scenery
## stands inside a building's footprint and its floor is bare of grass; an animal in a small pen
## walks to its spot without its heading flipping; the party's cake sits on the table, with no jug
## of flowers under it; a party fire is laid without embers, hers to light, and warms her once lit;
## indoors on Low the sky's fill is taken down. Saves 93_notes_room.png and 93_notes_party.png.
## Leaves the flags, the clock and the graphics level as it found them.

const Lighting = preload("res://scripts/lighting.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Forage = preload("res://scripts/forage.gd")
const Grass = preload("res://scripts/grass.gd")
const HouseBuilder = preload("res://scripts/house_builder.gd")

var m: Node


func run(main: Node) -> void:
	m = main
	var keep := {"flags": Game.flags.duplicate(true), "hour": Game.hour, "clock": Game.time_running, "pos": m.player.position, "coins": Game.coins}
	Game.time_running = false
	Game.hour = 11.0
	m.hud.hide_dialogue()

	# --- the needs
	var grid := m.hud.needs_cells["energy"].get_parent() as GridContainer
	m._check("notes: the six needs stand two across and three down (%d columns)" % grid.columns, grid.columns == 2 and grid.get_child_count() == 6)

	# --- the furniture's light bake
	var holder := Node3D.new()
	m.add_child(holder)
	var bad: Array = []
	var swapped := 0
	for id in ["filing_cabinet", "bookshelf", "nightstand", "wardrobe"]:
		var inst := Catalog.model("res://assets/props/%s.glb" % id, holder)
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = (mi as MeshInstance3D).mesh
			for i in mesh.get_surface_count():
				var mat := mesh.surface_get_material(i) as BaseMaterial3D
				if mat == null or mat.ao_texture == null:
					continue
				var uv: PackedVector2Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV2 if mat.ao_on_uv2 else Mesh.ARRAY_TEX_UV]
				var inside := true # the bake's own map is packed inside 0..1; the model's other map isn't
				for u in uv:
					if u.x < -0.01 or u.x > 1.01 or u.y < -0.01 or u.y > 1.01:
						inside = false
						break
				if Lighting.bake_swapped(mesh, i):
					swapped += 1
				if not inside:
					bad.append("%s/%s" % [id, mat.resource_name])
	holder.queue_free()
	m._check("notes: every baked surface of the drawers, bookshelf, nightstand and wardrobe reads its bake with the bake's own UV map (%d swapped by the import left as they came; wrong: %s)" % [swapped, ", ".join(bad)],
		bad.is_empty() and swapped >= 10)

	# --- a room joined to the house, as in Alex's save
	var b: HouseBuilder = m.builder
	Game.flags["built_walls"] = {"4,-2,v": "wall", "4,-4,h": "wall", "4,-4,v": "wall", "6,-4,h": "wall", "8,-2,v": "hdoor", "8,-4,v": "wall"}
	Game.flags.erase("house_openings")
	b.refresh_world()
	Game.flags["legacy_doors"] = b.shared_house.duplicate() # Alex's save is from before the door was her choice: its doorway is kept
	b.refresh_world()
	await m._wait(0.5)
	var back: Array = b.doors.filter(func(d): return str(d["kind"]) == "hdoor" and absf((d["at"] as Vector2).y) < 0.3)
	m._check("notes: the doorway the room opens in the house's back wall has a hinged door of its own (%d rooms, %d doors, %d in the back wall at %s)" % [b.rooms.size(), b.doors.size(), back.size(), str(back[0]["at"]) if not back.is_empty() else "-"],
		b.rooms.size() == 1 and not b.open_house.is_empty() and back.size() == 1 and is_instance_valid(back[0]["node"]))
	if not back.is_empty():
		var door: Dictionary = back[0]
		m.player.position = Vector3((door["at"] as Vector2).x, 0, 0.8)
		await m._wait(1.2)
		var open_now := float(door["open"])
		m.player.position = Vector3(2.0, 0, 4.0)
		await m._wait(1.5)
		m._check("notes: it swings open as she comes up and shuts behind her (%.2f, then %.2f)" % [open_now, float(door["open"])], open_now > 0.8 and float(door["open"]) < 0.2)

	# take down: a ray down onto the far wall's face, two metres up
	b.tool = "deconstruct"
	var from := Vector3(5.0, 14.0, 8.0)
	var face := Vector3(5.0, 2.0, -3.88)
	var dir := (face - from).normalized()
	var ground: Vector3 = Plane(Vector3.UP, 0.0).intersects_ray(from, dir)
	var plain := HouseBuilder.edge_at(ground)
	var aimed: Variant = b.aim(ground, from, dir)
	var got := HouseBuilder.edge_at(aimed) if aimed != null else ""
	m._check("notes: pointing two metres up the far wall, the ground behind it is on no wall of hers (%s) and Take down still finds the wall (%s)" % [plain, got],
		not b.edges().has(plain) and got == "4,-4,h")
	var foot: Variant = b.aim(Vector3(5.0, 0, -4.05), Vector3(5.0, 10.0, 2.0), (Vector3(5.0, 0, -4.05) - Vector3(5.0, 10.0, 2.0)).normalized())
	m._check("notes: pointing at a wall's foot picks that wall as before (%s)" % HouseBuilder.edge_at(foot), HouseBuilder.edge_at(foot) == "4,-4,h")
	b.hover_at(aimed)
	var n0 := b.edges().size()
	b.click(aimed)
	m._check("notes: a click there takes it down (%d→%d walls)" % [n0, b.edges().size()], b.edges().size() == n0 - 1 and not b.edges().has("4,-4,h"))
	b.tool = ""
	b.hover_at(null)
	Game.flags["built_walls"] = {"4,-2,v": "wall", "4,-4,h": "wall", "4,-4,v": "wall", "6,-4,h": "wall", "8,-2,v": "hdoor", "8,-4,v": "wall"}
	b.refresh_world()
	Game.flags.erase("legacy_doors")
	await m._wait(0.4)

	# --- nothing grows in a building
	var prints: Array = m.forage.footprints()
	var in_room := Forage.in_building("tuft_a", Vector3(6.0, 0, -2.0), prints)
	var in_house := Forage.in_building("tree_oak", Vector3(4.0, 0, 3.0), prints)
	var in_yard := Forage.in_building("tree_oak", Vector3(16.0, 0, 9.0), prints)
	var standing: Array = []
	var hidden := 0
	for el in m.god.els:
		if not el.scenery:
			continue
		if Forage.in_building(str(el.kind), el.xf.origin, prints):
			if el.cut:
				hidden += 1
			else:
				standing.append("%s@%.0f,%.0f" % [el.kind, el.xf.origin.x, el.xf.origin.z])
	m._check("notes: her house, the room she built, the barn and the town's buildings are footprints (%d); the room and the house count, the yard doesn't" % prints.size(),
		prints.size() >= 6 and in_room and in_house and not in_yard)
	m._check("notes: no tree, bush, tuft or flower of the world's stands inside any of them (%d hidden; still standing: %s)" % [hidden, ", ".join(standing.slice(0, 8))], standing.is_empty())
	var g: float = m.grass.mask_img.get_pixelv(Vector2i(((Vector2(6.0, -2.0) - Grass.REGION.position) * Grass.PX_PER_M).floor())).r if m.get("grass") != null and m.grass.mask_img != null else -1.0
	var far_room := Rect2(100.0, 10.0, 4.7, 4.7)
	Grass.floors.append(Rect2(100.35, 10.35, 4.0, 4.0))
	var kept_bare := Grass._is_floor(far_room)
	Grass.floors.pop_back()
	m._check("notes: the room's floor is bare of grass (mask %.2f), and a square room far out in the lands is a floor, not a tree's crown (%s, and %s without its footprint)" % [g, kept_bare, Grass._is_floor(far_room)],
		g >= 0.0 and g < 0.2 and kept_bare and not Grass._is_floor(far_room))
	await m._cast_frame(Vector3(6.0, 0, -1.0), 0.0, 11.0)
	await m._shot("93_notes_room.png")

	# --- an animal in a small pen
	var wl = m.wildlife
	var pen := Rect2(30.45, 20.45, 4.1, 1.1) # a five by two pen's inside (homestead.gd keeps 0.45 m off the fence)
	var a = wl._spawn("sheep", 99, Vector3(31.0, 0, 21.0))
	a.make_penned("pen_check", pen)
	a.set_process(false)
	var worst := 0.0
	var flips := 0
	var last_turn := 0.0
	var walked := 0.0
	var out_of_pen := false
	var trips := 0
	var was_going := false
	for i in 60 * 90:
		var yaw0: float = a.rotation.y
		var p0: Vector3 = a.position
		a._process(1.0 / 60.0)
		var turn := angle_difference(yaw0, a.rotation.y)
		worst = maxf(worst, absf(turn))
		if absf(turn) > 0.004 and absf(last_turn) > 0.004 and signf(turn) != signf(last_turn):
			flips += 1
		if absf(turn) > 0.004:
			last_turn = turn
		walked += a.position.distance_to(p0)
		if a._going and not was_going:
			trips += 1
		was_going = a._going
		if not pen.grow(0.3).has_point(Vector2(a.position.x, a.position.z)):
			out_of_pen = true
	m._check("notes: a sheep in a five-by-two pen strolls for ninety seconds without its heading flipping (%d trips, %.1f m walked, %d flips, sharpest turn %.1f° a frame, left the pen %s)" % [trips, walked, flips, rad_to_deg(worst), out_of_pen],
		trips >= 3 and walked > 2.0 and flips <= trips and worst < deg_to_rad(10.0) and not out_of_pen)
	wl.animals.erase(a)
	a.queue_free()

	# --- the party's table and fires
	var ev = m.events
	var old_root: Node3D = ev.root
	var old_fires: Array = ev.fires
	var old_blocks: Array = ev._blocks
	ev.root = Node3D.new()
	m.add_child(ev.root)
	ev.fires = []
	ev._blocks = []
	var at := Vector3(17.0, 0, 9.5) # open ground in her yard: only the table and a fire are looked at
	ev._table(at, [Color.RED, Color.GOLD, Color.GREEN, Color.BLUE, Color.PINK], false)
	var table: Node3D = ev.root.get_node("Table")
	var mats: Array = []
	var cake_low := INF
	var model_top := 0.0
	for mi in table.find_children("*", "MeshInstance3D", true, false):
		var mm := mi as MeshInstance3D
		if mm.mesh is ArrayMesh and mm.mesh.get_surface_count() > 1: # the table itself
			for i in mm.mesh.get_surface_count():
				mats.append(str(mm.mesh.surface_get_material(i).resource_name))
			model_top = (table.global_transform.affine_inverse() * mm.global_transform * mm.get_aabb()).end.y
		elif mm.mesh is CylinderMesh:
			cake_low = minf(cake_low, mm.position.y - (mm.mesh as CylinderMesh).height * 0.5)
	m._check("notes: the party's table has no jug of flowers on it (%d materials: %s) and the cake's board sits on the runner (%.2f m; the candles' tops at %.2f m)" % [mats.size(), ", ".join(mats), cake_low, model_top],
		mats.size() >= 5 and not mats.has("dining_table_ceramic") and not mats.has("dining_table_petal") and absf(cake_low - ev.TABLE_TOP) < 0.02)
	var rng := RandomNumberGenerator.new()
	ev._fire(at + Vector3(4.0, 0, 0), rng)
	var f = ev.fires[0]
	var acts: Array = m._actions_for(f)
	var flames: Array = f.get_children().filter(func(c): return c is MeshInstance3D and (c as MeshInstance3D).material_override is ShaderMaterial)
	m._check("notes: a party fire is laid unlit: no flames, light or embers in its logs, and hers to light (%s)" % ", ".join(acts.map(func(r): return str(r["label"]))),
		not f.lit and not f._char.emission_enabled and not f.light.visible and flames.size() >= 3 and flames.all(func(c): return not c.visible) and acts.size() == 1 and str(acts[0]["id"]) == "light_party")
	await m._cast_frame(at + Vector3(2.0, 0, 0), 0.0, 7.0)
	await m._shot("93_notes_party.png")
	f.ke_action("light_party")
	m.player.position = f.position + Vector3(1.5, 0, 0)
	var acts2: Array = m._actions_for(f)
	m._check("notes: she lights it herself: flames, light and embers, and it warms her (%s; '%s')" % [", ".join(acts2.map(func(r): return str(r["label"]))), m.hud.toast_label.text],
		f.lit and f._char.emission_enabled and f.light.visible and flames.all(func(c): return c.visible) and m.bonfire.extra.has(f) and m.bonfire.warms(m.player.position) and str(acts2[0]["id"]) == "warm_up")
	await m._wait(0.6)
	await m._shot("93_notes_party_lit.png")
	m.bonfire.extra.erase(f)
	ev.root.queue_free()
	ev.root = old_root
	ev.fires = old_fires
	ev._blocks = old_blocks

	# --- indoors on Low
	var lt = m.lighting
	var level: int = lt.gfx
	lt.gfx = 0
	m.player.position = Vector3(16.0, 0, 9.0)
	await m._wait(1.6)
	var out_amb: float = lt.env.ambient_light_energy
	var out_dim: float = lt.indoor_dim
	m.player.position = Vector3(4.0, 0, 3.0)
	await m._wait(1.6)
	var in_amb: float = lt.env.ambient_light_energy
	var in_dim: float = lt.indoor_dim
	lt.gfx = 2
	await m._wait(1.6)
	var high_dim: float = lt.indoor_dim
	lt.gfx = level
	m._check("notes: on Low the sky's fill is taken down while she's indoors (%.2f in the yard, %.2f in her house; eased %.2f→%.2f) and High is left alone (%.2f)" % [out_amb, in_amb, out_dim, in_dim, high_dim],
		out_dim < 0.05 and in_dim > 0.95 and in_amb < out_amb * 0.75 and high_dim < 0.05)

	Game.flags = keep["flags"]
	Game.hour = keep["hour"]
	Game.time_running = keep["clock"]
	Game.coins = keep["coins"]
	m.player.position = keep["pos"]
	b.refresh_world()
