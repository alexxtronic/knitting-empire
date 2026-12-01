extends RefCounted
## --only=worldmap: the full-screen map on M (world_map.gd, Alex 2026-12-01). M opens it and draws the
## whole of Regions.BOUNDS from above; the town's buildings are pinned and named where their nodes
## stand; a hamlet she hasn't found has no name and one she has does; a far land is fogged and nameless
## until she has been there; a click walks her there and closes it; Esc closes it. Saves
## 92_worldmap.png, 92_worldmap_zoom.png and 92_worldmap_explored.png. Leaves the fog and the flags as
## it found them.

const Town = preload("res://scripts/town.gd")


func _poi(wm, kind: String, name: String) -> Dictionary:
	for p in wm.pois:
		if str(p["kind"]) == kind and (name == "" or str(p["name"]) == name):
			return p
	return {}


func _land(wm, name: String) -> bool:
	for l in wm.lands:
		if str(l["name"]) == name:
			return true
	return false


func _reopen(m: Node) -> void:
	m.world_map.close()
	m.world_map.open()
	await m._wait(0.2)


func run(m: Node) -> void:
	var keep := {"explored": Game.flags.get("explored", null), "hamlets": Game.flags.get("hamlets", null), "fog": m.fog.enabled}
	var wm = m.world_map
	m._check("there is a world map", wm != null)
	if wm == null:
		return
	m.fog.enabled = true
	m.fog.reset() # a fresh, unexplored map round the farm and the town
	Game.flags.erase("hamlets")
	m.player.cancel_activity()
	m.player.walk([])
	m.player.position = Vector3(10.5, 0, 6.5)
	await m._wait(0.6)
	# --- M opens it and draws the world
	await m._key_tap(KEY_M)
	m._check("M opens the world map", wm.active and wm.visible)
	var t := 0.0
	while wm.is_drawing() and t < 20.0:
		await m._wait(0.25)
		t += 0.25
	m._check("it draws the whole map from above in %.1f s" % t, not wm.is_drawing() and wm._img != null)
	if wm._img != null:
		var img: Image = wm._img
		var lo := 9.0
		var hi := -9.0
		for i in 100:
			var c := img.get_pixel(int((i % 10 + 0.5) * img.get_width() / 10.0), int((i / 10 + 0.5) * img.get_height() / 10.0))
			lo = minf(lo, c.get_luminance())
			hi = maxf(hi, c.get_luminance())
		m._check("the picture is the world, not a blank sheet (%dx%d px, brightness %.2f..%.2f)" % [img.get_width(), img.get_height(), lo, hi], hi - lo > 0.1)
	# --- the town's buildings, named where they stand
	var named := 0
	var placed := true
	for e in Town.built:
		if str(e[1]).begins_with("building_") and is_instance_valid(e[0]):
			var p := _poi(wm, "building", str(e[2]))
			if p.is_empty():
				placed = false
				continue
			named += 1
			if (p["pos"] as Vector3).distance_to((e[0] as Node3D).global_position) > 0.1:
				placed = false
	m._check("every town building has a pin with its name, where its node stands (%d)" % named, named >= 4 and placed)
	m._check("Nora's house, the barn and Maple Grove are named", not _poi(wm, "home", "").is_empty() and not _poi(wm, "building", "The barn").is_empty()
		and not _poi(wm, "place", "Maple Grove").is_empty())
	var bp: Vector3 = _poi(wm, "place", "Maple Grove").get("pos", Vector3.ZERO)
	var s: Vector2 = wm.to_screen(bp)
	m._check("a point on the map and back is the same ground (%s)" % wm.to_world(s), wm.to_world(s).distance_to(bp) < 0.05)
	await m._wait(0.3)
	await m._shot("92_worldmap.png")
	# --- the lands and hamlets she hasn't found
	var dunes := Vector3(205, 0, 23)
	m._check("the far lands are fogged and nameless until she's been there (dunes fog %.2f)" % m.fog.fog_at(dunes),
		m.fog.fog_at(dunes) > 0.9 and not _land(wm, "Sunscald Dunes") and not _land(wm, "Larkspur Downs"))
	var hid := ""
	var hnode: Node3D = null
	if m.hamlets != null and not m.hamlets.hamlets.is_empty():
		hid = str(m.hamlets.hamlets[0]["cfg"].get("id", ""))
		hnode = m.hamlets.hamlets[0]["node"]
	m._check("no hamlet is named before she finds it", _poi(wm, "hamlet", "").is_empty())
	m.fog.reveal(dunes, 20.0)
	if hid != "":
		Game.flags["hamlets"] = {hid: Game.day}
	await _reopen(m)
	m._check("a land she has set foot in is named", _land(wm, "Sunscald Dunes"))
	m._check("Bretton Oaks isn't named before she's been there", _poi(wm, "place", "Bretton Oaks").is_empty())
	var bo := Vector3.ZERO # the middle of its houses, wherever the world editor put them
	var nh := 0
	for e in Town.built:
		if str(e[1]) == "suburb_house" and is_instance_valid(e[0]):
			bo += (e[0] as Node3D).global_position
			nh += 1
	m.fog.reveal(bo / maxf(nh, 1), 30.0)
	await _reopen(m)
	m._check("Bretton Oaks is named once she's been there", not _poi(wm, "place", "Bretton Oaks").is_empty())
	if hid != "":
		var hp := _poi(wm, "hamlet", "")
		m._check("a hamlet she has found is named where it stands (%s)" % hp.get("name", "none"),
			not hp.is_empty() and hnode != null and (hp["pos"] as Vector3).distance_to(hnode.global_position) < 0.1)
	while wm.is_drawing():
		await m._wait(0.25)
	await m._shot("92_worldmap_explored.png")
	# --- zoom round the town
	var tc := Town.TOWN.get_center()
	for i in 6:
		wm.zoom_at(wm.to_screen(Vector3(tc.x, 0, tc.y)), 1.2)
	await m._wait(0.3)
	m._check("the wheel zooms in round the mouse (%.1fx)" % (wm._k / wm._k_fit), wm._k > wm._k_fit * 2.5)
	await m._shot("92_worldmap_zoom.png")
	# --- a click walks her there and closes it
	var aim := Vector3(10.5, 0, 11.5)
	var went: bool = wm.click(wm.to_screen(aim))
	m._check("a click on the map walks her there and closes it (path %d)" % m.player.path.size(), went and not wm.active and not m.player.path.is_empty())
	await m._wait(0.3)
	m.player.walk([])
	# --- Esc and M close it
	await m._key_tap(KEY_M)
	await m._key_tap(KEY_ESCAPE)
	m._check("Esc closes it", not wm.active and not wm.visible)
	await m._key_tap(KEY_M)
	await m._key_tap(KEY_M)
	m._check("M again closes it", not wm.active)
	while wm.is_drawing():
		await m._wait(0.25)
	# put things back
	if keep["explored"] == null:
		Game.flags.erase("explored")
	else:
		Game.flags["explored"] = keep["explored"]
	if keep["hamlets"] == null:
		Game.flags.erase("hamlets")
	else:
		Game.flags["hamlets"] = keep["hamlets"]
	m.fog.load_from_flags()
	m.fog.enabled = keep["fog"]
