extends RefCounted
## Her own sweater patterns (Alex, 2026-11-30: "draw their own pattern in the game, and then knit it
## themselves and then wear it"), kept the way knitters keep them: a colour chart, one square a
## stitch, a repeat `w` stitches wide and `h` rows tall, in a main colour (0) and up to four contrast
## colours (1..4; "colours" lists only the ones she has put in, the main colour first), repeated round the sweater with one repeat centred on the front, so the break
## falls at the back seam. Where the chart goes is its `place`: all over, a band round the yoke, a
## band across the chest, a border above the hem and cuffs, or yoke and border. The ribs (hem, collar,
## cuffs) take one of the five colours.
##
## Her patterns are Game.flags["patterns"] (id -> {"name", "w", "h", "cells" (a digit a stitch, the
## top row first), "colours" (five hex), "place", "ribs", "knit" (how many she has knitted)}), so they
## save with the game. Ids start "my_": Sweaters.design() and Sweaters.material() ask here for those,
## so a sweater in one of her patterns is worn, hung, sold and put on a villager like any other. The
## one her NEXT sweater is knitted in is Game.flags["knit_design"] ("" or missing: one of the fifty,
## as before); Game.knit_sweater() clears it, so it is used once (Alex, 2026-12-01).
## A pattern she has knitted can still be edited or thrown away (Alex, 2026-12-05) without changing the
## sweaters already made: the sweaters keep the old id, which stays in the book as a frozen, hidden
## entry ("hidden": true, never listed, chosen or edited), and the edit carries on under a fresh id
## with the same name (keep() returns it; the queued pattern follows). A pattern thrown away after
## being knitted is hidden the same way; one never knitted is erased.
##
## image() paints the fitted sweater's colour map from a pattern the way
## art/world_assets/sweater/build.py's design_map() does for the fifty: each stitch a block of `px`
## pixels in its part's rectangle (data/pattern_designer.json, a copy of the sweater's layout.json),
## a touch lighter or darker stitch by stitch, as hand-spun yarn is.
##
## notes() reads a chart as a knitter would: a row with more than two colours means carrying three
## strands, and a long run of one colour in a two-colour row leaves a long float behind the work.
## It is advice on the page; it stops nothing.

const Data = preload("res://scripts/data.gd")
const PREFIX := "my_"
const SLOTS := 5 # the main colour and four contrast colours
const PLACES := ["allover", "yoke", "chest", "border", "yoke_border"]


static func cfg() -> Dictionary:
	return Data.load_json("pattern_designer")


static func is_custom(id: String) -> bool:
	return id.begins_with(PREFIX)


## Every pattern she has, id -> pattern.
static func all() -> Dictionary:
	var v: Variant = Game.flags.get("patterns", {})
	return v if v is Dictionary else {}


static func pattern(id: String) -> Dictionary:
	var v: Variant = all().get(id, {})
	return v if v is Dictionary else {}


## Her patterns' ids, in the order she made them.
static func ids() -> Array:
	var out: Array = []
	for k in all().keys():
		if not bool(pattern(str(k)).get("hidden", false)):
			out.append(k)
	out.sort_custom(func(a, b): return int(str(a).trim_prefix(PREFIX)) < int(str(b).trim_prefix(PREFIX)))
	return out


static func max_count() -> int:
	return int(cfg().get("max", 24))


static func yarns() -> Array:
	return cfg().get("yarns", [])


## A new, empty chart in cream with a navy to draw in; she adds more from the yarn shelf, up to SLOTS.
static func blank(w := 8, h := 8) -> Dictionary:
	return {"name": "", "w": w, "h": h, "cells": "0".repeat(w * h), "colours": ["#f1e3c2", "#1f2f52"],
		"place": "allover", "ribs": 0, "knit": 0}


## How many colours a pattern has (1..SLOTS).
static func colour_count(p: Dictionary) -> int:
	var cols: Variant = p.get("colours", [])
	return clampi((cols as Array).size(), 1, SLOTS) if cols is Array else 1


## A pattern's i-th colour as hex (cream for one it hasn't got).
static func colour_hex(p: Dictionary, i: int) -> String:
	var cols: Variant = p.get("colours", [])
	return str((cols as Array)[i]) if cols is Array and i >= 0 and i < (cols as Array).size() else "#f1e3c2"


## The index of a yarn among a pattern's colours, or -1.
static func colour_index(p: Dictionary, hex: String) -> int:
	for i in colour_count(p):
		if colour_hex(p, i).to_lower() == hex.to_lower():
			return i
	return -1


## The pattern with colour i changed to another yarn: every stitch drawn in it changes with it,
## since stitches are kept by colour number. If the pattern already has that yarn the two become
## one colour (the lower number), so no two of its colours are ever the same yarn and the knitter's
## notes count strands rightly. Returns [pattern, the colour's number now].
static func recoloured(p: Dictionary, i: int, hex: String) -> Array:
	var out := p.duplicate(true)
	var cols: Array = (out.get("colours", []) as Array).duplicate()
	if i < 0 or i >= cols.size():
		return [out, clampi(i, 0, maxi(cols.size() - 1, 0))]
	var twin := colour_index(p, hex)
	cols[i] = hex
	out["colours"] = cols
	if twin < 0 or twin == i:
		return [out, i]
	var into := mini(i, twin)
	var from := maxi(i, twin)
	var s := str(out.get("cells", ""))
	var t := ""
	for k in s.length():
		var c := s.unicode_at(k) - 48
		t += str(into if c == from else (c - 1 if c > from else c))
	out["cells"] = t
	cols[into] = hex
	cols.remove_at(from)
	out["colours"] = cols
	var ribs := int(out.get("ribs", 0))
	out["ribs"] = into if ribs == from else (ribs - 1 if ribs > from else ribs)
	return [out, into]


## The colour index (0..4) of the chart's stitch at column x, row y (row 0 the top).
static func cell(p: Dictionary, x: int, y: int) -> int:
	var w := int(p.get("w", 1))
	var i := y * w + x
	var s := str(p.get("cells", ""))
	return clampi(s.unicode_at(i) - 48, 0, SLOTS - 1) if i >= 0 and i < s.length() else 0


## The chart with the stitch at (x, y) set to colour c.
static func with_cell(p: Dictionary, x: int, y: int, c: int) -> Dictionary:
	var w := int(p.get("w", 1))
	var h := int(p.get("h", 1))
	if x < 0 or y < 0 or x >= w or y >= h:
		return p
	var s := str(p.get("cells", "")).rpad(w * h, "0")
	var i := y * w + x
	p["cells"] = s.substr(0, i) + str(clampi(c, 0, SLOTS - 1)) + s.substr(i + 1)
	return p


## The chart resized to w by h, keeping what fits from the top left.
static func resized(p: Dictionary, w: int, h: int) -> Dictionary:
	var out := p.duplicate(true)
	var s := ""
	for y in h:
		for x in w:
			s += str(cell(p, x, y) if x < int(p.get("w", 0)) and y < int(p.get("h", 0)) else 0)
	out["w"] = w
	out["h"] = h
	out["cells"] = s
	return out


## Keeps a pattern (a new id if it has none) and returns its id, or "" if her book is full.
static func keep(p: Dictionary, id := "") -> String:
	var book: Dictionary = all().duplicate()
	if id == "":
		if ids().size() >= max_count():
			return ""
		id = _next_id()
	elif int(pattern(id).get("knit", 0)) > 0 and not _same_chart(pattern(id), p):
		# Sweaters are already knitted in it: they keep this id and its chart as it was; the edit goes
		# on under a new id (queued, if it was queued).
		var old := id
		var frozen: Dictionary = (book[old] as Dictionary).duplicate(true)
		frozen["hidden"] = true
		book[old] = frozen
		id = _next_id()
		p = p.duplicate(true)
		p["knit"] = 0
		p.erase("hidden")
		if str(Game.flags.get("knit_design", "")) == old:
			Game.flags["knit_design"] = id
	var q := p.duplicate(true)
	if str(q.get("name", "")).strip_edges() == "":
		q["name"] = "My pattern %s" % id.trim_prefix(PREFIX)
	q["name"] = str(q["name"]).strip_edges().left(28)
	book[id] = q
	Game.flags["patterns"] = book
	_dirty(id)
	return id


static func _next_id() -> String:
	var n := int(Game.flags.get("pattern_seq", 0)) + 1
	Game.flags["pattern_seq"] = n
	return PREFIX + str(n)


## Whether two patterns draw the same sweater (the name and the count knitted aside).
static func _same_chart(a: Dictionary, b: Dictionary) -> bool:
	for k in ["w", "h", "cells", "colours", "place", "ribs"]:
		if str(a.get(k, "")) != str(b.get(k, "")):
			return false
	return true


## Every pattern in her book may be changed or thrown away, knitted or not (see the header).
static func editable(id: String) -> bool:
	return id == "" or (all().has(id) and not bool(pattern(id).get("hidden", false)))


## Throws a pattern away. One she has knitted stays in her save, hidden, so those sweaters look as
## they did; one she never knitted is erased.
static func remove(id: String) -> bool:
	if not all().has(id) or not editable(id):
		return false
	var book: Dictionary = all().duplicate()
	if int(pattern(id).get("knit", 0)) > 0:
		var frozen: Dictionary = (book[id] as Dictionary).duplicate(true)
		frozen["hidden"] = true
		book[id] = frozen
		Game.flags["patterns"] = book
		if str(Game.flags.get("knit_design", "")) == id:
			Game.flags.erase("knit_design")
		return true
	book.erase(id)
	Game.flags["patterns"] = book
	if str(Game.flags.get("knit_design", "")) == id:
		Game.flags.erase("knit_design")
	_dirty(id)
	return true


## The pattern her next sweater is knitted in ("" for one of the fifty designs).
static func chosen() -> String:
	var id := str(Game.flags.get("knit_design", ""))
	return id if id != "" and editable(id) and all().has(id) else ""


static func choose(id: String) -> void:
	if id == "" or not all().has(id) or not editable(id):
		Game.flags.erase("knit_design")
	else:
		Game.flags["knit_design"] = id


## She has knitted one in this pattern: from now on it can't be changed.
static func note_knitted(id: String) -> void:
	if not all().has(id):
		return
	var book: Dictionary = all().duplicate()
	var p: Dictionary = (book[id] as Dictionary).duplicate(true)
	p["knit"] = int(p.get("knit", 0)) + 1
	book[id] = p
	Game.flags["patterns"] = book


## What Sweaters.design() gives for one of hers: a name, its colours, and stars from the best one
## she has in it (one star until she has knitted it well).
static func design(id: String) -> Dictionary:
	var p := pattern(id)
	if p.is_empty():
		return {}
	var best := 1
	for i in Game.sweater_designs.size():
		if str(Game.sweater_designs[i]) == id and i < Game.sweaters.size():
			best = maxi(best, int(Game.sweaters[i]))
	return {"id": id, "name": str(p.get("name", "My pattern")), "stars": [1, 1, 2, 3, 4][clampi(best, 1, 5) - 1],
		"colours": used_colours(p), "custom": true, "about": "A pattern of her own."}


## The colours a chart really uses (hex), the main colour first.
static func used_colours(p: Dictionary) -> Array:
	var seen := {0: true, clampi(int(p.get("ribs", 0)), 0, SLOTS - 1): true}
	var s := str(p.get("cells", ""))
	for i in s.length():
		seen[clampi(s.unicode_at(i) - 48, 0, SLOTS - 1)] = true
	var cols: Array = p.get("colours", [])
	var out := []
	for i in SLOTS:
		if seen.has(i) and i < cols.size():
			out.append(str(cols[i]))
	return out


## The colour index of every stitch of one part of the sweater ("torso", "sleeve", "hem", "collar",
## "cuff"), row by row from the top: W * H bytes. The chart's repeat is centred on the front (on a
## sleeve, its outer side); bands sit where patterns.py's own designs put theirs.
static func part_grid(p: Dictionary, part: String) -> PackedByteArray:
	var reg: Dictionary = cfg()["regions"][part]
	var W := int(reg["w"])
	var H := int(reg["h"])
	var out := PackedByteArray()
	out.resize(W * H)
	if part == "hem" or part == "collar" or part == "cuff":
		out.fill(clampi(int(p.get("ribs", 0)), 0, SLOTS - 1))
		return out
	var w := maxi(1, int(p.get("w", 1)))
	var h := maxi(1, int(p.get("h", 1)))
	var place := str(p.get("place", "allover"))
	var off := int(W / 2.0) - int(w / 2.0)
	# the rows the chart covers: [first row, how many rows, the chart row the first one shows]
	var spans := []
	if place == "allover":
		spans.append([0, H, 0])
	else:
		if part == "torso":
			var marks: Dictionary = cfg().get("marks", {})
			if place == "yoke" or place == "yoke_border":
				spans.append([int(marks.get("yoke_top", 0)) + 2, h, 0])
			if place == "chest":
				spans.append([int(marks.get("chest", 21)), h, 0])
			if place == "border" or place == "yoke_border":
				spans.append([H - 1 - h, h, 0])
		elif place == "border" or place == "yoke_border":
			spans.append([H - 2 - h, h, 0])
	for sp in spans:
		for r in range(maxi(0, int(sp[0])), mini(H, int(sp[0]) + int(sp[1]))):
			var cy := posmod(r - int(sp[0]) + int(sp[2]), h)
			for c in W:
				out[r * W + c] = cell(p, posmod(c - off, w), cy)
	return out


## The fitted sweater's colour map for a pattern (the atlas the sweater's UVs read).
static func image(p: Dictionary) -> Image:
	var c := cfg()
	var aw := int(c["atlas"][0])
	var ah := int(c["atlas"][1])
	var px := int(c.get("px", 4))
	var cols := _colours(p)
	var data := PackedByteArray()
	data.resize(aw * ah * 3)
	var mc: Color = cols[0]
	var i := 0
	var r0 := int(mc.r8)
	var g0 := int(mc.g8)
	var b0 := int(mc.b8)
	while i < data.size():
		data[i] = r0
		data[i + 1] = g0
		data[i + 2] = b0
		i += 3
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for part in c["regions"]:
		var reg: Dictionary = c["regions"][part]
		var W := int(reg["w"])
		var H := int(reg["h"])
		var x0 := int(reg["x"])
		var y0 := int(reg["y"])
		var grid := part_grid(p, str(part))
		for r in H:
			for s in W:
				var col: Color = cols[grid[r * W + s]]
				var k := rng.randf_range(0.95, 1.04) # hand-spun: no two stitches quite alike
				var cr := clampi(int(col.r8 * k), 0, 255)
				var cg := clampi(int(col.g8 * k), 0, 255)
				var cb := clampi(int(col.b8 * k), 0, 255)
				for py in px:
					var at := ((y0 + r * px + py) * aw + x0 + s * px) * 3
					for _px in px:
						data[at] = cr
						data[at + 1] = cg
						data[at + 2] = cb
						at += 3
	var img := Image.create_from_data(aw, ah, false, Image.FORMAT_RGB8, data)
	img.generate_mipmaps()
	return img


## A small picture of the sweater's front laid flat, one pixel a stitch: the body between its two
## sleeves, ribs and all. For the designer's preview and for cards.
static func flat_image(p: Dictionary) -> Image:
	var c: Dictionary = cfg()["regions"]
	var cols := _colours(p)
	var tw := int(c["torso"]["w"])
	var th := int(c["torso"]["h"])
	var sw := int(c["sleeve"]["w"])
	var sh := int(c["sleeve"]["h"])
	var hem_h := int(c["hem"]["h"])
	var cuff_h := int(c["cuff"]["h"])
	var front := int(tw / 2.0) + 1 # the front half of the body
	var arm := int(sw / 2.0) + 1
	var gap := 3
	var img := Image.create(arm * 2 + gap * 2 + front, th + hem_h + 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var torso := part_grid(p, "torso")
	var sleeve := part_grid(p, "sleeve")
	var ribs: Color = cols[clampi(int(p.get("ribs", 0)), 0, SLOTS - 1)]
	var bx := arm + gap
	for r in th:
		for s in front:
			img.set_pixel(bx + s, r, cols[torso[r * tw + int(tw / 4.0) + s]])
	for r in hem_h:
		for s in range(1, front - 1):
			img.set_pixel(bx + s, th + r, ribs.darkened(0.12 if s % 4 >= 2 else 0.0))
	for side in 2:
		var ax := 0 if side == 0 else bx + front + gap
		for r in sh:
			for s in arm:
				var sc := int(sw / 4.0) + (s if side == 0 else arm - 1 - s)
				img.set_pixel(ax + s, 4 + r, cols[sleeve[r * sw + sc]])
		for r in mini(cuff_h, th + hem_h - 4 - sh):
			for s in range(3, arm - 3):
				img.set_pixel(ax + s, 4 + sh + r, ribs.darkened(0.12 if s % 4 >= 2 else 0.0))
	return img


## A knitter's read of the chart: {"over": rows with more than two colours, "floats": rows with a
## run of one colour longer than float_max beside another colour, "longest": that longest run,
## "colours": how many colours the chart uses}.
static func notes(p: Dictionary) -> Dictionary:
	var w := maxi(1, int(p.get("w", 1)))
	var h := maxi(1, int(p.get("h", 1)))
	var limit := int(cfg().get("float_max", 5))
	var over := 0
	var floats := 0
	var longest := 0
	var all_seen := {}
	for y in h:
		var seen := {}
		for x in w:
			seen[cell(p, x, y)] = true
		for k in seen:
			all_seen[k] = true
		if seen.size() > 2:
			over += 1
		if seen.size() < 2:
			continue
		# the longest run of one colour, going round (the repeat joins itself)
		var run := 1
		var best := 1
		for x in range(1, w * 2):
			if cell(p, x % w, y) == cell(p, (x - 1) % w, y):
				run += 1
			else:
				run = 1
			best = maxi(best, mini(run, w))
		longest = maxi(longest, best)
		if best > limit:
			floats += 1
	return {"over": over, "floats": floats, "longest": longest, "colours": all_seen.size()}


## The notes as a line or two for the page (a DRAFT).
static func notes_text(p: Dictionary) -> String:
	var n := notes(p)
	var lines := []
	if int(n["colours"]) <= 1:
		return "A plain sweater so far. Pick a contrast colour and draw."
	if int(n["over"]) > 0:
		lines.append("%d row%s with three colours or more: a knitter carries two strands a row." % [int(n["over"]), "" if int(n["over"]) == 1 else "s"])
	if int(n["floats"]) > 0:
		lines.append("%d row%s with a float over %d stitches (the longest %d): long floats snag." % [int(n["floats"]), "" if int(n["floats"]) == 1 else "s", int(cfg().get("float_max", 5)), int(n["longest"])])
	if lines.is_empty():
		return "Two colours a row and short floats: this knits like a real Fair Isle chart."
	return "\n".join(lines)


static func _colours(p: Dictionary) -> Array:
	var out := []
	var cols: Array = p.get("colours", [])
	for i in SLOTS:
		out.append(Color(str(cols[i])) if i < cols.size() else Color("#f1e3c2"))
	return out


# --- the look, cached -------------------------------------------------------------------------------

static var _textures := {} # pattern id -> ImageTexture


## The colour map texture of one of her patterns.
static func texture(id: String) -> ImageTexture:
	if not _textures.has(id):
		var p := pattern(id)
		if p.is_empty():
			return null
		_textures[id] = ImageTexture.create_from_image(image(p))
	return _textures[id]


## A pattern changed or went: its texture is painted again (the same ImageTexture, so sweaters
## already wearing it follow).
static func _dirty(id: String) -> void:
	if not _textures.has(id):
		return
	var p := pattern(id)
	if p.is_empty():
		_textures.erase(id)
	else:
		(_textures[id] as ImageTexture).set_image(image(p))


## A load or a new game: other saves' patterns have the same ids.
static func forget() -> void:
	_textures.clear()
