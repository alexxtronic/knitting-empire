extends RefCounted
## --only=pens: a pen holds as many as its shorter side (Alex, 2026-12-02: "A 5x5 pen can hold 5
## max, 6x6 holds 6"; wildlife.pen_places()), and the "3/5" label over each pen, red when full.
## Saves 97_pen_label.png and 97_pen_label_full.png. Leaves the game as it found it.


func run(m: Node) -> void:
	var wl = m.wildlife
	var hs = m.homestead
	var pens0: Array = hs.pens.duplicate()
	var sheep0: int = Game.sheep_count
	var r3 := Rect2(18, -3, 3, 3)
	var r5 := Rect2(18, -3, 5, 5)
	m._check("a 3 x 3 pen holds 3 (%d), a 5 x 5 holds 5 (%d), a 6 x 6 holds 6 (%d), a 3 x 6 holds 3 (%d), a 1 x 1 holds 1 (%d)" % [
		wl.pen_places(r3), wl.pen_places(r5), wl.pen_places(Rect2(0, 0, 6, 6)), wl.pen_places(Rect2(0, 0, 3, 6)), wl.pen_places(Rect2(0, 0, 1, 1))],
		wl.pen_places(r3) == 3 and wl.pen_places(r5) == 5 and wl.pen_places(Rect2(0, 0, 6, 6)) == 6 and wl.pen_places(Rect2(0, 0, 3, 6)) == 3 and wl.pen_places(Rect2(0, 0, 1, 1)) == 1)
	var extra: int = 4 if wl.stalls_rented() else 0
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
	m._check("with three in it the label reads \"%s\" and turns red" % l.text, l.text.begins_with("3/3") and l.modulate.g < 0.5 and wl.pen_room() + extra <= 0)
	await m._shot("97_pen_label_full.png")
	hs.pens = [r5]
	await m._wait(0.4)
	m._check("the pen built out to 5 x 5 holds 5 (%d) and its label reads \"%s\" in white" % [wl.pen_capacity() - extra, l.text],
		wl.pen_capacity() - extra == 5 and l.text == "3/5" and l.modulate.g > 0.9)
	Game.sheep_count = 7
	await m._wait(0.4)
	m._check("a save over the limit keeps them all, shown full: \"%s\" in red" % l.text, l.text == "7/5" and l.modulate.g < 0.5 and Game.sheep_count == 7)
	m.title_on = true
	await m._wait(0.4)
	m._check("hidden on the title (%s)" % str(l.visible), not l.visible)
	m.title_on = false
	hs.pens = pens0
	Game.sheep_count = sheep0
	await m._wait(0.4)
