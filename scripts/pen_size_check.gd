extends RefCounted
## --only=pens: a pen holds its fence edges used divided by four, never more than its cells (Alex,
## 2026-12-02: "A 5x5 pen can hold 5 max, 6x6 holds 6"; 2026-12-05: any closed shape with a gate is a
## pen, capacity from the edges used; wildlife.pen_places(), homestead._pen_cap()), a pen never takes
## more than it holds (the herd waits with the dog, the barn's stalls don't add room for animals), and
## the "3/5" label over each pen, red when full.
## Saves 97_pen_label.png and 97_pen_label_full.png. Leaves the game as it found it.


func run(m: Node) -> void:
	var wl = m.wildlife
	var hs = m.homestead
	var pens0: Array = hs.pens.duplicate()
	var caps0: Array = hs.pen_caps.duplicate()
	var fences0: Dictionary = hs.fences.duplicate()
	hs.pen_caps = [] # the rects below are looked up as plain rectangles
	var sheep0: int = Game.sheep_count
	var r3 := Rect2(18, -3, 3, 3)
	var r5 := Rect2(18, -3, 5, 5)
	m._check("a 3 x 3 pen holds 3 (%d), a 5 x 5 holds 5 (%d), a 6 x 6 holds 6 (%d), a 3 x 6 holds 4 (18 edges, %d), a 1 x 1 holds 1 (%d)" % [
		wl.pen_places(r3), wl.pen_places(r5), wl.pen_places(Rect2(0, 0, 6, 6)), wl.pen_places(Rect2(0, 0, 3, 6)), wl.pen_places(Rect2(0, 0, 1, 1))],
		wl.pen_places(r3) == 3 and wl.pen_places(r5) == 5 and wl.pen_places(Rect2(0, 0, 6, 6)) == 6 and wl.pen_places(Rect2(0, 0, 3, 6)) == 4 and wl.pen_places(Rect2(0, 0, 1, 1)) == 1)
	var extra: int = 4 if wl.stalls_rented() else 0
	# odd shapes: capacity from the edges used (4 to a place), never more than the cells inside
	var shapes := {
		"L of 8 cells (12 edges)": [[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(0, 2), Vector2i(1, 2)], 3],
		"strip 1 x 3 (8 edges: the starter pen's 7 panels and gate is a 2 x 2)": [[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)], 2],
		"strip 1 x 8 (18 edges)": [[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0), Vector2i(6, 0), Vector2i(7, 0)], 4],
		"2 x 2 (8 edges)": [[Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)], 2],
		"5 x 5 (20 edges)": [_square(5), 5],
		"6 x 6 (24 edges)": [_square(6), 6],
	}
	for name in shapes:
		var comp := {}
		for c in shapes[name][0]:
			comp[(c as Vector2i) + Vector2i(300, 300)] = true
		hs.fences = {}
		for c in comp:
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if not comp.has(c + d):
					hs.fences[hs._edge_between(c, c + d, 0, 0)] = "fence"
		var cap: int = hs._pen_cap(comp)
		m._check("%s holds %d (%d)" % [name, int(shapes[name][1]), cap], cap == int(shapes[name][1]))
	hs.fences = fences0
	hs.pens = [r3]
	Game.sheep_count = 2
	await m._wait(0.4)
	var l: Label3D = wl._pen_labels[0] if not wl._pen_labels.is_empty() else null
	var stall: int = wl.pen_capacity() - extra
	m._check("one 3 x 3 pen: %d places, its label reads \"%s\" in white over its middle" % [stall, l.text if l else "none"],
		stall == 3 and l != null and l.visible and l.text == "%d/3" % (2 + wl.penned_list().size()) and l.modulate.g > 0.9)
	m.cam_glide = {"pos": Vector3(r5.get_center().x, 0, r5.get_center().y), "dist": 12.0, "pitch": 45.0}
	await m._wait(1.0)
	await m._shot("97_pen_label.png")
	Game.sheep_count = 3
	await m._wait(0.4)
	m._check("with three in it the label reads \"%s\" and turns red" % l.text, l.text.begins_with("3/3") and l.modulate.g < 0.5 and wl.pen_room() <= 0)
	await m._shot("97_pen_label_full.png")
	hs.pens = [r5]
	await m._wait(0.4)
	m._check("the pen built out to 5 x 5 holds 5 (%d) and its label reads \"%s\" in white" % [wl.pen_capacity() - extra, l.text],
		wl.pen_capacity() - extra == 5 and l.text == "3/5" and l.modulate.g > 0.9)
	Game.sheep_count = 7
	await m._wait(0.4)
	m._check("a save over the limit keeps them all, shown full: \"%s\" in red" % l.text, l.text == "7/5" and l.modulate.g < 0.5 and Game.sheep_count == 7)
	# a pen never takes more than it holds: a herd brought to a full pen waits with the dog
	Game.sheep_count = 3
	hs.pens = [r3]
	var kept_flags := {}
	for f in ["penned", "wild_gone", "pen_n"]:
		kept_flags[f] = Game.flag(f, null)
	var rab: Node3D = wl._spawn("rabbit", 970, Vector3(r3.get_center().x, 0, r3.get_center().y))
	rab.caught = true
	rab.follow_seq = 1
	wl._update_home()
	m._check("a full pen (3/3) turns the herd away: it stays following, none penned (%s)" % [str(wl.penned_list().size())], rab.caught and not rab.penned)
	Game.sheep_count = 2
	wl._update_home()
	m._check("with room it goes in, in the pen it was brought to", rab.penned and (rab.habitats[0] as Rect2) == r3)
	wl.animals.erase(rab)
	rab.queue_free()
	for f in kept_flags:
		if kept_flags[f] == null:
			Game.flags.erase(f)
		else:
			Game.set_flag(f, kept_flags[f])
	m.title_on = true
	await m._wait(0.4)
	m._check("hidden on the title (%s)" % str(l.visible), not l.visible)
	m.title_on = false
	hs.pens = pens0
	hs.pen_caps = caps0
	Game.sheep_count = sheep0
	await m._wait(0.4)


func _square(n: int) -> Array:
	var out: Array = []
	for i in n:
		for j in n:
			out.append(Vector2i(i, j))
	return out
