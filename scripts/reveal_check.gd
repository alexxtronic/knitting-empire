extends RefCounted
## --only=reveal: the finished-knit reveal (knit_reveal.gd, Alex 2026-12-03). In the autotest's own
## knits nothing opens (only the chime is played); with reveal_in_tests set, a knit opens the panel with
## the clock stopped and the tier's chime played, the sweater's name, tier, stars and price right, a
## better sweater NOT put on by itself; a drag turns it and the wheel looks closer; Esc keeps it in
## storage; a Fabled one has its own chime, glow and sparkles, and "Wear it" puts it on. Saves
## 98_reveal_common.png, 98_reveal_turned.png and 98_reveal_fabled.png. Leaves the game as it found it.

const Tiers = preload("res://scripts/tiers.gd")
const Sweaters = preload("res://scripts/sweaters.gd")
const SweaterSale = preload("res://scripts/sweater_sale.gd")
const KnitCraft = preload("res://scripts/knit_craft.gd")


func run(m: Node) -> void:
	var keep := {"flags": Game.flags.duplicate(true), "inv": Game.inv.duplicate(true), "s": Game.sweaters.duplicate(), "d": Game.sweater_designs.duplicate(),
		"f": Game.sweater_fibres.duplicate(), "t": Game.sweater_tiers.duplicate(), "w": Game.wardrobe.duplicate(), "wd": Game.worn_design, "wq": Game.worn_quality, "xp": Game.knit_xp,
		"clock": Game.time_running, "act": Game.act, "fibre_on": SweaterSale.fibre_on}
	m.hud.hide_dialogue()
	var r = m.reveal
	m._check("reveal: the panel is built", r != null)
	if r == null:
		return
	Game.flags["act1_done"] = true
	Game.time_running = true
	# --- the other checks' knits: no panel, the chime only
	m.reveal_in_tests = false
	var played0 := int(m.audio.played.get("knit_done_common", 0))
	Game.add_item("wool", 3)
	var n0 := Game.sweaters.size()
	m._finish_knit(2, "common")
	await m._wait(0.3)
	m._check("reveal: an autotest knit opens nothing (%s) but knits (%d -> %d) and chimes (%d -> %d)" % [r.active, n0, Game.sweaters.size(), played0, int(m.audio.played.get("knit_done_common", 0))],
		not r.active and Game.sweaters.size() == n0 + 1 and int(m.audio.played.get("knit_done_common", 0)) == played0 + 1)
	await m._wait(1.0) # its knit_done trigger
	m.hud.hide_dialogue()
	m.hud.toast_panel.visible = false # its toast, so the pictures show the panel alone
	# --- a Common one, better than what she wears: the panel, and she doesn't put it on by herself
	m.reveal_in_tests = true
	Game.worn_design = ""
	Game.worn_quality = 1
	Game.add_item("wool", 3)
	m._finish_knit(4, "common")
	await m._wait(0.6)
	var i := Game.sweaters.size() - 1
	var des := str(Game.sweater_designs[i])
	var nm := str(Sweaters.design(des).get("name", ""))
	var price: int = m.sale.fair(4, "common")
	m._check("reveal: a knit opens it with the clock stopped (%s, clock %s) and the Common chime (%s)" % [r.active, Game.time_running, r.sound_played],
		r.active and r.visible and not Game.time_running and r.sound_played == "knit_done_common")
	m._check("reveal: it shows '%s' (%s), '%s', '%s', '%s' (fair %dc)" % [r._name.text, nm, r._tier.text, r._stars.text, r._price.text, price],
		r._name.text == nm and nm != "" and r._tier.text == Tiers.name_of("common") and r._stars.text == "★★★★☆" and r._price.text.contains(str(price)) and r.price == price)
	m._check("reveal: a warmer sweater isn't put on by itself while it's open (worn '%s', q %d), Wear it is offered" % [Game.worn_design, Game.worn_quality],
		Game.worn_design == "" and Game.worn_quality == 1 and r._wear_btn.visible)
	await m._shot("98_reveal_common.png")
	# a drag turns it, the wheel looks closer
	var y0: float = r.yaw
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	r._on_view_input(down)
	var mv := InputEventMouseMotion.new()
	mv.relative = Vector2(130, 10)
	r._on_view_input(mv)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	r._on_view_input(up)
	var d0: float = r.cam_dist
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	r._on_view_input(wheel)
	r._on_view_input(wheel)
	m._check("reveal: a drag turns it (%.2f -> %.2f rad) and the wheel looks closer (%.2f -> %.2f m)" % [y0, r.yaw, d0, r.cam_dist], r.yaw - y0 > 1.0 and r.cam_dist < d0)
	await m._wait(0.2)
	await m._shot("98_reveal_turned.png")
	# Esc: into storage
	await m._key_tap(KEY_ESCAPE)
	await m._wait(0.3)
	m._check("reveal: Esc closes it (%s), the clock runs again (%s), the sweater stays in storage (worn '%s', in the bag %s)" % [r.active, Game.time_running, Game.worn_design, Game.sweater_designs.has(des)],
		not r.active and not r.visible and Game.time_running and Game.worn_design == "" and Game.sweater_designs.has(des) and Game.stored().has(des))
	await m._wait(0.8)
	m.hud.hide_dialogue()
	# --- a Fabled one in Act 4 with buyers' tiers on: its own chime, price, a glow and sparkles; Wear it puts it on
	SweaterSale.fibre_on = true
	Game.act = 4
	Game.add_item("wool", 3)
	m._finish_knit(5, "fabled")
	await m._wait(1.2)
	var fi := Game.sweaters.size() - 1
	var fd := str(Game.sweater_designs[fi])
	var fprice: int = m.sale.fair(5, "fabled")
	m._check("reveal: a Fabled knit chimes its own sound (%s), reads '%s' '%s' '%s' (fair %dc, a 5-star Common %dc), with a glow (%s) and sparkles (%s)" % [r.sound_played, r._tier.text, r._stars.text, r._price.text, fprice, m.sale.fair(5, "common"), r._glow.visible, r._sparks.emitting],
		r.active and r.sound_played == "knit_done_fabled" and r._tier.text == Tiers.name_of("fabled") and r._stars.text == "★★★★★" and r.price == fprice and fprice > m.sale.fair(5, "common") and r._glow.visible and r._sparks.emitting)
	var sounds := {}
	for t in Tiers.IDS:
		sounds[t] = str((r.cfg().get("sound", {}) as Dictionary).get(t, ""))
	var distinct := {}
	for t in sounds:
		distinct[sounds[t]] = true
	var loaded: bool = Tiers.IDS.all(func(t): return not (m.audio._sfx.get(str(sounds[t]), []) as Array).is_empty())
	m._check("reveal: six tiers, six chimes, all loaded (%s)" % str(sounds), distinct.size() == 6 and loaded)
	await m._shot("98_reveal_fabled.png")
	r._wear_btn.pressed.emit()
	await m._wait(0.3)
	m._check("reveal: Wear it puts it on (worn '%s' = '%s') and closes (%s)" % [Game.worn_design, fd, r.active], Game.worn_design == fd and not r.active and Game.time_running)
	await m._wait(0.8)
	m.hud.hide_dialogue()
	SweaterSale.fibre_on = bool(keep["fibre_on"])
	Game.act = int(keep["act"])
	# --- one put by for a local's request: no Wear it, only Close
	r.show_parts(fd, "rare", 3, "fox_fibre", "Wren", 240)
	await m._wait(0.3)
	m._check("reveal: a sweater put by for someone says so ('%s'), with no Wear it (%s) and Close (%s)" % [r._note.text, r._wear_btn.visible, r._store_btn.text],
		r._note.visible and r._note.text.contains("Wren") and not r._wear_btn.visible and r._store_btn.text == str(r.cfg().get("close", "Close")))
	r.store_it()
	await m._wait(0.2)
	# --- the real way: the knit menu on autopilot, then the reveal; the story's knit_done waits for it
	var chair = null
	for f in m.furniture:
		if is_instance_valid(f) and f.item_id == "rocking_chair":
			chair = f
	if chair != null:
		Game.inv.erase("wool")
		Game.flags.erase("yarn_stars")
		Game.add_item("wool", 3)
		Game.energy = 80.0
		m.knit_menu_in_tests = true
		m._perform(chair, "knit")
		await m._wait(0.3)
		var played_before := 0
		for tb in Tiers.IDS:
			played_before += int(m.audio.played.get("knit_done_" + tb, 0))
		var n1 := Game.sweaters.size()
		m.knit_menu.confirm(false)
		var waited := 0.0
		await m._wait(0.2)
		while m.knit.active and waited < 25.0:
			await m._wait(0.1)
			waited += 0.1
		await m._wait(0.5)
		var played_after := 0
		for tt in Tiers.IDS:
			played_after += int(m.audio.played.get("knit_done_" + tt, 0))
		var waiting: int = r.closed.get_connections().size()
		await m._wait(1.0)
		m._check("reveal: knitting on autopilot from the menu opens it (%s) after the knit (%d -> %d), one chime (%d -> %d), the story waiting for it (%d waiting, no scene: %s)" % [r.active, n1, Game.sweaters.size(), played_before, played_after, waiting, not m.story.is_playing()],
			r.active and Game.sweaters.size() == n1 + 1 and played_after == played_before + 1 and waiting >= 1 and not m.story.is_playing())
		r.store_it()
		await m._wait(0.6)
		m._check("reveal: closed, the story's knit_done is let go (%d waiting)" % r.closed.get_connections().size(), r.closed.get_connections().size() == 0 and not r.active)
		m.knit_menu_in_tests = false
		await m._wait(0.8)
		m.hud.hide_dialogue()
	else:
		m._check("reveal: there is a rocking chair for the real knit", false)
	m.reveal_in_tests = false
	Game.flags = keep["flags"]
	Game.inv = keep["inv"]
	Game.sweaters = keep["s"]
	Game.sweater_designs = keep["d"]
	Game.sweater_fibres = keep["f"]
	Game.sweater_tiers = keep["t"]
	Game.wardrobe = keep["w"]
	Game.worn_design = keep["wd"]
	Game.worn_quality = keep["wq"]
	Game.knit_xp = keep["xp"]
	Game.time_running = keep["clock"]
