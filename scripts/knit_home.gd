class_name KnitHome
extends Node
## Knitted things for the house (Alex, 2026-12-09): "customizable knitted items for the house (can
## choose from drop down when choosing wool types what kind of item you want to knit): 1. Knitted rugs
## similar to the rectangle main rug in grandmas house and a circle rug 2. Knitted pillow cases (comes
## with pillow, can place wherever you want) 3. Knitted blanket 4. Knitted tapestry for the wall with
## tassles on the end, artistic style. Any time you finish knitting a house item you choose where to
## place it. These can not be sold, just for cosmetics."
##
## The knit menu (knit_craft.gd) lists the kinds once Act 1's guided part is done; main._finish_knit()
## hands a finished one to knitted(). Each piece has a LOOK, a small JSON-safe dictionary:
##   {"n": its number, "k": kind, "t": tier id, "s": stars, "c": [hex colours, the yarn she used most
##    first], "m": motif id, "y": [the yarn ids], "p": {"w", "h", "cells", "name"} when it was knitted
##    in one of her own charts (a snapshot: the pattern book can change after)}
## The look rides on the Furniture as the meta "kh" (Furniture.set_look()), in her save as the entry's
## "kh" (main.furniture_entry()), and while the piece isn't out in the house, in the store:
## Game.flags["knit_home"] = {"seq": the last number given, "store": [looks]}.
## THE RULE: a piece's number is either in the store or on exactly one placed Furniture, never both and
## never neither (check_rule() says what breaks it). A finished knit goes into the store first; it
## leaves the store only when the piece actually goes down (placed()), so Esc while holding it loses
## nothing. Taken up again (Del in Build & Buy) it goes back into the store: never sold, never lost.
##
## The cloth is shaders/knit_home.gdshader: a colour map made here from the look, one texel a stitch
## (image()), over the sweaters' own knit tiles. The models (art/world_assets/knit_home/build.py) carry
## a material named *_knit for the cloth and *_trim for tassels, fringe, cord and piping, which takes
## the look's second colour. Every name, line and number is a DRAFT (data/knit_home.json).

const Data = preload("res://scripts/data.gd")
const Tiers = preload("res://scripts/tiers.gd")
const Stars = preload("res://scripts/stars.gd")
const Patterns = preload("res://scripts/patterns.gd")
const SHADER := preload("res://shaders/knit_home.gdshader")
const TEX := "res://assets/sweaters/textures/"
const ROUND_COLS := 128 # the round rug's colour map: this many sectors round, one row a round
const MAX_COLOURS := 5

static var on := true
## Tests: the reveal-free placement starts at once and the list is built as in the game.
var main: Node
var _placing := -1 # the number of the piece in her hands from the store (-1: none)
var _auto_build := false # build mode was opened for this piece: it shuts again when the piece is down or put by
var _may_begin := false
var _list: PanelContainer
var _list_box: VBoxContainer
var _list_sig := ""
var list_btns: Array = [] # [{"button", "n"}] (the check presses them)


# --- data ----------------------------------------------------------------------------------------

static func cfg() -> Dictionary:
	return Data.load_json("knit_home")


static func kinds() -> Array:
	return cfg().get("order", [])


static func kind_cfg(kind: String) -> Dictionary:
	return (cfg().get("kinds", {}) as Dictionary).get(kind, {})


static func is_kind(id: String) -> bool:
	return (cfg().get("kinds", {}) as Dictionary).has(id)


static func slots(kind: String) -> int:
	return maxi(1, int(kind_cfg(kind).get("slots", 3)))


static func kind_name(kind: String) -> String:
	return str(kind_cfg(kind).get("name", kind))


static func noun(kind: String) -> String:
	return str(kind_cfg(kind).get("noun", "piece"))


static func line(key: String, fallback := "") -> String:
	return str((cfg().get("lines", {}) as Dictionary).get(key, fallback))


## A yarn's colour for these pieces, as a hex string without the #.
static func yarn_hex(id: String) -> String:
	var over: Dictionary = cfg().get("yarn_colours", {})
	if over.has(id):
		return Color.html(str(over[id])).to_html(false)
	var f: Dictionary = (Data.load_json("wildlife").get("fibres", {}) as Dictionary).get(id, {})
	return Color.html(str(f.get("color", "#a08060"))).to_html(false)


static func motif_name(look: Dictionary) -> String:
	if look.has("p"):
		var nm := str((look["p"] as Dictionary).get("name", ""))
		return nm if nm != "" else "your own pattern"
	return str((cfg().get("motif_names", {}) as Dictionary).get(str(look.get("m", "")), str(look.get("m", "")).capitalize()))


## "Rare ★★★ wall tapestry".
static func label(look: Dictionary) -> String:
	return "%s %s" % [Tiers.label(str(look.get("t", "common")), int(look.get("s", 1))), noun(str(look.get("k", "")))]


# --- making a look ---------------------------------------------------------------------------------

## The colours of a knit from its units: the yarn she used most first (a tie goes to the one put on
## the needles first), then the others by how much of each.
static func colours_of(units: Array) -> Array:
	var order: Array = []
	var n := {}
	for u in units:
		var id := str((u as Dictionary).get("id", "wool"))
		if not n.has(id):
			n[id] = 0
			order.append(id)
		n[id] = int(n[id]) + 1
	var ids := order.duplicate()
	ids.sort_custom(func(a, b): return int(n[a]) > int(n[b]) or (int(n[a]) == int(n[b]) and order.find(a) < order.find(b)))
	return ids


## The motif a kind comes out in at this tier (data "motifs"): one of the tier's, by the piece's number.
static func motif_for(kind: String, tier: String, serial: int) -> String:
	var by: Dictionary = (cfg().get("motifs", {}) as Dictionary).get(kind, {})
	var r := Tiers.rank(tier)
	while r >= 0:
		var lst: Array = by.get(Tiers.at(r), [])
		if not lst.is_empty():
			return str(lst[posmod(serial, lst.size())])
		r -= 1
	return "plain"


## The look of a finished knit. `chart` is one of her own patterns (patterns.gd) or {}.
static func make_look(kind: String, units: Array, tier: String, stars: int, serial: int, chart := {}) -> Dictionary:
	var ids := colours_of(units)
	var look := {"n": serial, "k": kind, "t": Tiers.norm(tier), "s": clampi(stars, 1, 5), "y": ids,
		"c": ids.slice(0, 4).map(func(id): return yarn_hex(str(id))), "m": motif_for(kind, tier, serial)}
	if not chart.is_empty():
		var cols: Array = []
		for i in mini(MAX_COLOURS, Patterns.colour_count(chart)):
			cols.append(Color(Patterns.colour_hex(chart, i)).to_html(false))
		look["c"] = cols
		look["m"] = "chart"
		look["p"] = {"w": int(chart.get("w", 8)), "h": int(chart.get("h", 8)), "cells": str(chart.get("cells", "")), "name": str(chart.get("name", ""))}
	return look


## The look a piece wears with none of its own (the world editor's Place list, an old entry).
static func default_look(kind: String) -> Dictionary:
	var cols: Array = (cfg().get("default_colours", ["#e9dfc8", "#b9a886"]) as Array).map(func(h): return Color.html(str(h)).to_html(false))
	return {"n": 0, "k": kind, "t": "common", "s": 1, "c": cols, "m": motif_for(kind, "common", 1), "y": ["wool"]}


## Five colours for a look: its own, and where it has fewer, shades of them, so a one-yarn knit still
## shows its stripes and motifs (tone on tone, as an aran does).
static func palette(look: Dictionary) -> Array:
	var out: Array = []
	for h in look.get("c", []):
		out.append(Color.html(str(h)))
	if out.is_empty():
		out.append(Color.html("#e9dfc8"))
	var i := 0
	while out.size() < MAX_COLOURS:
		out.append(shade_of(out[i], out.size()))
		i += 1
	return out


## A second colour from one yarn: a pale yarn goes deeper and warmer, a dark one paler.
static func shade_of(c: Color, step := 1) -> Color:
	var k := 0.62 if step <= 1 else (0.8 if step == 2 else 0.45)
	if c.get_luminance() > 0.42:
		return Color(c.r * k, c.g * k * 0.96, c.b * k * 0.88)
	return c.lerp(Color(0.96, 0.92, 0.84), 1.0 - k * 0.75)


# --- the stitches: each motif fills a grid of colour numbers (0 the main yarn) ---------------------------

static func _grid(w: int, h: int) -> PackedByteArray:
	var g := PackedByteArray()
	g.resize(w * h)
	return g


const SHEEP := ["...####....", "..######.XX", ".########XX", ".########X.", ".########..", "..######...", "..X....X...", "..X....X..."]


## A flat piece's field (inside its border), w stitches by h rows.
static func motif_grid(m: String, w: int, h: int, chart := {}) -> PackedByteArray:
	var g := _grid(w, h)
	var cx := w / 2
	var cy := h / 2
	for y in h:
		for x in w:
			var c := 0
			var dx := x - cx
			var dy := y - cy
			match m:
				"chart":
					var pw := maxi(1, int(chart.get("w", 8)))
					var ph := maxi(1, int(chart.get("h", 8)))
					c = Patterns.cell(chart, posmod(dx + pw / 2, pw), posmod(dy + ph / 2, ph))
				"plain":
					c = 1 if (x == 2 or x == w - 3 or y == 2 or y == h - 3) and x >= 2 and x <= w - 3 and y >= 2 and y <= h - 3 else 0
				"stripes":
					var k := posmod(y - cy, 12)
					c = 1 if k < 3 else (2 if k == 5 or k == 9 else 0)
				"bands":
					var k2 := posmod(y, 22)
					if k2 < 6:
						c = 1
					elif k2 >= 9 and k2 < 13:
						c = 2 if posmod(x + (k2 - 9 if k2 < 11 else 12 - k2), 4) < 2 else 0
					elif k2 == 16 or k2 == 19:
						c = 3
					elif k2 == 17 or k2 == 18:
						c = 1 if posmod(x, 4) == 0 else 0
				"checks":
					var s := maxi(3, w / 12)
					var a := posmod(floori(float(dx) / s), 2) + posmod(floori(float(dy) / s), 2)
					c = [0, 2, 1][a]
				"chevron":
					var z := posmod(y + absi(posmod(dx, 12) - 6), 10)
					c = 1 if z < 3 else (2 if z == 6 else 0)
				"diamonds":
					var ax := absi(posmod(dx, 16) - 8)
					var ay := absi(posmod(dy, 16) - 8)
					var d := ax + ay
					c = 1 if d == 8 or d == 7 else (2 if d <= 1 else (1 if d == 4 else 0))
				"star":
					var lx := posmod(dx + 13, 26) - 13
					var ly := posmod(dy + 13, 26) - 13
					c = 1 if _selbu(lx, ly) else 0
					if absi(absi(lx) - 13) + absi(absi(ly) - 13) <= 2:
						c = 2
				"flock":
					var row := floori(float(y) / 15.0)
					var ry := posmod(y, 15)
					var sx := posmod(x + row * 8, 16)
					if ry >= 11:
						c = 2 if posmod(x + (ry - 11 if ry < 13 else 14 - ry), 4) < 2 and ry != 14 else 0
					elif ry >= 2 and ry < 10 and sx >= 2 and sx < 13:
						var ch := (SHEEP[ry - 2] as String)[sx - 2]
						c = 1 if ch == "#" else (3 if ch == "X" else 0)
				"sunrise":
					c = _sunrise(x, y, w, h)
				"peaks":
					var py := posmod(y, 14)
					var pxx := absi(posmod(x + (7 if posmod(floori(float(y) / 14.0), 2) == 1 else 0), 14) - 7)
					if py >= 2 and pxx <= py - 2:
						c = 2 if py <= 5 else 1
					elif py == 0:
						c = 3
				"sunset":
					c = _sunset(x, y, w, h)
				"tree":
					c = _tree(x, y, w, h)
				"night":
					c = _night(x, y, w, h, false)
				"aurora":
					c = _night(x, y, w, h, true)
			g[y * w + x] = c
	return g


## A selburose: the eight-petalled star of Nordic knitting, about 21 stitches across, round (0, 0).
static func _selbu(dx: int, dy: int) -> bool:
	var ax := absi(dx)
	var ay := absi(dy)
	if ax <= 1 and ay <= 1:
		return ax + ay == 0
	if ax <= 10 and ay <= minf(ax, 10 - ax) * 0.55 + 0.5 and ay < ax:
		return true
	if ay <= 10 and ax <= minf(ay, 10 - ay) * 0.55 + 0.5 and ax < ay:
		return true
	var u := absi(dx + dy)
	var v := absi(dx - dy)
	if u <= 14 and v <= minf(u, 14 - u) * 0.42 and v < u and u >= 3:
		return true
	if v <= 14 and u <= minf(v, 14 - v) * 0.42 and u < v and v >= 3:
		return true
	return false


static func _sunrise(x: int, y: int, w: int, h: int) -> int:
	var cx := w * 0.5
	var hy := h * 0.62
	var dx := x - cx
	var dy := y - hy
	var r := sqrt(dx * dx + dy * dy)
	var sun := minf(w, h) * 0.24
	var hill := hy + 3.0 * sin(x * TAU / w * 1.5 + 0.6)
	if y > hill + h * 0.14 + 2.5 * sin(x * 0.21 + 2.0):
		return 3 if posmod(x + y, 4) != 0 else 2 # the near field, flecked
	if y > hill:
		return 2 # the far hill
	if r <= sun:
		return 1
	var a := atan2(dy, dx)
	if r <= sun * 2.3 and r >= sun + 2.0 and posmod(floori((a + PI) / TAU * 28.0), 2) == 0:
		return 1 # rays
	if posmod(y, 9) == 0 and posmod(x + y / 9 * 3, 7) < 3 and y < hy - sun * 1.6:
		return 2 # a few thin clouds
	return 0


static func _sunset(x: int, y: int, w: int, h: int) -> int:
	var cx := w * 0.5
	var sy := h * 0.4
	var dx := x - cx
	var dy := y - sy
	var r := sqrt(dx * dx + dy * dy)
	var sun := w * 0.2
	var far := h * 0.6 + 5.0 * sin(x * TAU / w + 0.4)
	var near := h * 0.74 + 4.0 * sin(x * TAU / w * 1.7 + 2.4)
	if x < 2 or x >= w - 2 or y < 2 or y >= h - 2:
		return 3 if posmod(x + y, 2) == 0 else 0 # a broken frame
	if y > h * 0.88:
		return 1 if posmod(y, 3) == 0 and posmod(x + y, 6) < 4 else 3 # water at the foot, glinting
	if y > near:
		return 3
	if y > far:
		return 2
	if r <= sun:
		return 1
	var a := atan2(dy, dx)
	if r >= sun + 2.5 and r <= sun * 2.1 and posmod(floori((a + PI) / TAU * 24.0), 2) == 0:
		return 1
	if absi(posmod(y, 12) - 6) == 0 and y < sy - sun * 1.2 and posmod(x, 9) < 5:
		return 2
	return 0


static func _tree(x: int, y: int, w: int, h: int) -> int:
	var cx := w / 2
	var top := h * 0.36
	var dx := x - cx
	var dy := y - top
	var r := sqrt(dx * dx + dy * dy * 0.85)
	var crown := w * 0.4
	if x < 2 or x >= w - 2 or y < 2 or y >= h - 2:
		return 1 if posmod(x + y, 3) == 0 else 0
	var ground := h * 0.84 + 2.0 * sin(x * 0.3)
	if y > ground:
		return 2 if posmod(x * 3 + y, 5) != 0 else 3
	if y > top + crown * 0.55 and absf(dx) <= 1.5 + (y - top) * 0.045:
		return 3 # the trunk, flaring to its roots
	if r <= crown:
		var lim := absf(absf(dx) - (top + crown * 0.75 - y) * 0.62)
		if lim < 1.0 and y > top - crown * 0.3 and y < top + crown * 0.75:
			return 3 # two great boughs
		if absf(dx) < 1.0 and y > top - crown * 0.5:
			return 3
		var leaf := (posmod(x + y, 6) < 3) != (posmod(x - y, 6) < 3)
		return (1 if leaf else 2) if r <= crown - 1.5 else 1
	if posmod(x, 11) == 5 and posmod(y, 13) == 4 and y < top + crown:
		return 2 # leaves on the wind
	return 0


static func _night(x: int, y: int, w: int, h: int, aurora: bool) -> int:
	if x < 2 or x >= w - 2 or y < 2 or y >= h - 2:
		return 1 if posmod(x + y, 4) < 2 else 0
	var hill := h * 0.8 + 3.0 * sin(x * TAU / w + 1.0)
	if y > hill:
		for k in (3 if aurora else 1): # the flock on the hill
			var sx := int(w * (0.5 if not aurora else 0.22 + 0.28 * k)) - 5
			var sy := int(hill) + 3 + (k % 2) * 2
			if x >= sx and x < sx + 11 and y >= sy and y < sy + 8:
				var ch := (SHEEP[y - sy] as String)[x - sx]
				if ch == "#":
					return 1
				if ch == "X":
					return 0
		return 3
	var m1 := h * 0.8 - (w * 0.34 - absf(x - w * 0.3)) * 1.1
	var m2 := h * 0.8 - (w * 0.3 - absf(x - w * 0.72)) * 1.25
	var peak := minf(m1, m2)
	if y > peak:
		var cap := y < peak + 5.0 + 1.5 * sin(x * 1.3)
		return 1 if cap else 2
	var mx := w * 0.74
	var my := h * 0.16
	var md := Vector2(x - mx, y - my).length()
	if md <= w * 0.11 and Vector2(x - mx - w * 0.05, y - my + w * 0.02).length() > w * 0.095:
		return 1 # a crescent moon
	if aurora:
		for k in 3:
			var wave := h * (0.2 + 0.09 * k) + 4.0 * sin(x * TAU / w * (1.0 + 0.4 * k) + k * 1.9)
			if y >= wave and y < wave + 3.0 - k * 0.5 and md > w * 0.16:
				return 2 if (k != 1) else 1
			if y >= wave + 3.0 and y < wave + 9.0 and posmod(x + k, 3) == 0 and posmod(y, 2) == 0 and md > w * 0.16:
				return 2 # the light hanging down in threads
	if hash(x * 131 + y * 7919 + 5) % 41 == 0 and md > w * 0.15:
		return 1 # stars
	return 0


## The round rug's rounds: `cols` sectors round by `rounds` rows, the middle first.
static func round_grid(m: String, cols: int, rounds: int, chart := {}) -> PackedByteArray:
	var g := _grid(cols, rounds)
	for k in rounds:
		var rr := (k + 0.5) / rounds
		for x in cols:
			var th := (x + 0.5) / cols
			var c := 0
			match m:
				"chart":
					var pw := maxi(1, int(chart.get("w", 8)))
					var ph := maxi(1, int(chart.get("h", 8)))
					c = Patterns.cell(chart, posmod(int(th * pw * maxi(2, int(round(40.0 / pw)))), pw), posmod(k, ph))
				"rounds":
					var q := posmod(k, 7)
					c = 1 if q >= 5 else (2 if q == 2 else 0)
				"wedges":
					c = [0, 1][posmod(floori(th * 12.0) + floori(k / 4.0), 2)]
					if posmod(k, 4) == 3:
						c = 2 if c == 1 else 0
				"pinwheel":
					c = 1 if fposmod(th * 8.0 + rr * 1.15, 1.0) < 0.5 else 0
					if rr < 0.1:
						c = 2
				"flower":
					var pet := 0.32 + 0.5 * pow(absf(cos(th * TAU * 4.0)), 0.7)
					c = 2 if rr < 0.16 else (1 if rr < pet else 0)
					if rr > 0.6 and rr < pet and absf(cos(th * TAU * 4.0)) > 0.97:
						c = 0 # a vein down each petal's tip
				"sunburst":
					var tip := 0.3 + 0.5 * (1.0 - absf(fposmod(th * 16.0, 1.0) - 0.5) * 2.0)
					c = 1 if rr < 0.22 else (2 if rr < tip else 0)
					if rr > 0.26 and rr < 0.3:
						c = 3
				"mandala":
					var p8 := absf(cos(th * TAU * 4.0))
					var p16 := 1.0 - absf(fposmod(th * 16.0, 1.0) - 0.5) * 2.0
					if rr < 0.1:
						c = 3
					elif rr < 0.14 + 0.2 * pow(p8, 0.8):
						c = 1
					elif rr < 0.4:
						c = 0
					elif rr < 0.46:
						c = 3
					elif rr < 0.64:
						c = 2 if absf(rr - 0.55) < 0.09 * p16 else 0
					elif rr < 0.69:
						c = 3
					else:
						c = 1 if rr - 0.69 < 0.2 * pow(absf(cos(th * TAU * 12.0)), 0.6) else 0
			g[k * cols + x] = c
	if m != "chart" and m != "rounds":
		for x in cols: # a plain round at the rim, where the cord is whipped on
			g[(rounds - 1) * cols + x] = 0
	return g


static var _images := {}
static var _mats := {}
static var _trims := {}


static func _key(look: Dictionary) -> String:
	return "%s|%s|%s|%d|%s" % [str(look.get("k", "")), str(look.get("m", "")), ",".join(PackedStringArray(look.get("c", []))), int(look.get("n", 0)),
		str((look.get("p", {}) as Dictionary).get("cells", "")).md5_text() if look.has("p") else ""]


## The colour map of a look: one texel a stitch, alpha where it's ribbed (the shader reads it), each
## stitch a touch lighter or darker than the next, as hand-spun yarn is.
static func image(look: Dictionary) -> Image:
	var kind := str(look.get("k", ""))
	var kc := kind_cfg(kind)
	var grid: Array = kc.get("grid", [40, 40])
	var is_round := bool(kc.get("round", false))
	var w := ROUND_COLS if is_round else int(grid[0])
	var h := int(grid[1])
	var rib := int(kc.get("rib", 0))
	var chart: Dictionary = look.get("p", {})
	var m := str(look.get("m", "plain"))
	var idx: PackedByteArray
	var alpha := PackedByteArray()
	alpha.resize(w * h)
	if is_round:
		idx = round_grid(m, w, h, chart)
		for k in range(maxi(0, h - rib), h):
			for x in w:
				alpha[k * w + x] = 128
	else:
		idx = _grid(w, h)
		var sides := bool(kc.get("rib_sides", true))
		var bx := rib if sides else (2 if rib > 0 else 0)
		var by := rib
		var gap := 1 if rib > 0 else 0 # a plain stitch, then a line of the second yarn, between the border and the field
		var fx := bx + gap * 2
		var fy := by + gap * 2
		var field := motif_grid(m, w - fx * 2, h - fy * 2, chart)
		for y in range(fy, h - fy):
			for x in range(fx, w - fx):
				idx[y * w + x] = field[(y - fy) * (w - fx * 2) + (x - fx)]
		if gap > 0:
			for x in range(bx, w - bx):
				idx[by * w + x] = 1
				idx[(h - 1 - by) * w + x] = 1
			for y in range(by, h - by):
				idx[y * w + bx] = 1
				idx[y * w + w - 1 - bx] = 1
		for y in h:
			for x in w:
				if y < by or y >= h - by:
					alpha[y * w + x] = 128
				elif sides and (x < bx or x >= w - bx):
					alpha[y * w + x] = 255
	var pal := palette(look)
	var data := PackedByteArray()
	data.resize(w * h * 4)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("kh%d" % int(look.get("n", 0)))
	for i in w * h:
		var col: Color = pal[mini(int(idx[i]), pal.size() - 1)]
		var k := rng.randf_range(0.955, 1.035)
		data[i * 4] = clampi(int(col.r8 * k), 0, 255)
		data[i * 4 + 1] = clampi(int(col.g8 * k), 0, 255)
		data[i * 4 + 2] = clampi(int(col.b8 * k), 0, 255)
		data[i * 4 + 3] = alpha[i]
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)
	img.generate_mipmaps()
	return img


static func texture(look: Dictionary) -> ImageTexture:
	var k := _key(look)
	if not _images.has(k):
		_images[k] = ImageTexture.create_from_image(image(look))
	return _images[k]


## The cloth's material for a look (shared by pieces with the same look).
static func material(look: Dictionary) -> ShaderMaterial:
	var k := _key(look)
	if not _mats.has(k):
		var kc := kind_cfg(str(look.get("k", "")))
		var grid: Array = kc.get("grid", [40, 40])
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("design", texture(look))
		m.set_shader_parameter("grid", Vector2(float(grid[0]), float(grid[1])))
		m.set_shader_parameter("rounds", bool(kc.get("round", false)))
		m.set_shader_parameter("stock", load(TEX + "knit_stockinette.png"))
		m.set_shader_parameter("stock_n", load(TEX + "knit_stockinette_n.png"))
		m.set_shader_parameter("rib", load(TEX + "knit_rib.png"))
		m.set_shader_parameter("rib_n", load(TEX + "knit_rib_n.png"))
		_mats[k] = m
	return _mats[k]


## The colour of the tassels, fringe, cord and piping: the second yarn (or the shade that stands in for it).
static func trim_colour(look: Dictionary) -> Color:
	return palette(look)[1]


static func _trim(base: Material, c: Color) -> Material:
	if not base is BaseMaterial3D:
		return base
	var k := "%d|%s" % [base.get_instance_id(), c.to_html(false)]
	if not _trims.has(k):
		var m := base.duplicate() as BaseMaterial3D
		m.albedo_color = c
		_trims[k] = m
	return _trims[k]


## Dresses a piece (a Furniture, or any node holding one of the models) in a look; {} is the kind's default.
static func dress(node: Node3D, look: Dictionary, kind := "") -> void:
	if look.is_empty():
		look = default_look(kind if kind != "" else str(node.get("item_id")))
	for n in node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(i)
			var nm := base.resource_name if base != null else ""
			if nm.ends_with("_knit"):
				mi.set_surface_override_material(i, material(look))
			elif nm.ends_with("_trim"):
				mi.set_surface_override_material(i, _trim(base, trim_colour(look)))


# --- the store -----------------------------------------------------------------------------------------

func setup(m: Node) -> void:
	main = m


func st() -> Dictionary:
	if not Game.flags.has("knit_home") or not (Game.flags["knit_home"] is Dictionary):
		Game.flags["knit_home"] = {"seq": 0, "store": []}
	var s: Dictionary = Game.flags["knit_home"]
	if not s.has("store") or not (s["store"] is Array):
		s["store"] = []
	return s


## The pieces she has knitted that aren't out in the house (looks). Reading never writes the save.
func stored() -> Array:
	var s = Game.flags.get("knit_home")
	return (s as Dictionary).get("store", []) if s is Dictionary else []


func _serial(look) -> int:
	return int((look as Dictionary).get("n", 0)) if look is Dictionary else 0


func in_store(n: int) -> bool:
	for l in stored():
		if _serial(l) == n:
			return true
	return false


## The placed piece with this number, or null.
func placed_piece(n: int):
	for f in main.furniture:
		if is_instance_valid(f) and f.has_meta("kh") and _serial(f.get_meta("kh")) == n:
			return f
	return null


func look_of(n: int) -> Dictionary:
	for l in stored():
		if _serial(l) == n:
			return l
	return {}


## The next number: past every one in the store and out in the house (a layout's piece may carry one).
func next_serial() -> int:
	var top := int(st().get("seq", 0))
	for l in stored():
		top = maxi(top, _serial(l))
	for f in main.furniture:
		if is_instance_valid(f) and f.has_meta("kh"):
			top = maxi(top, _serial(f.get_meta("kh")))
	st()["seq"] = top + 1
	return top + 1


## Puts a look into the store (a new knit, or a piece taken up). Never twice, and never one that is out.
func keep(look: Dictionary, except = null) -> bool:
	var n := _serial(look)
	if n <= 0 or in_store(n):
		return false
	var out = placed_piece(n)
	if out != null and out != except:
		return false
	(st()["store"] as Array).append(look.duplicate(true))
	return true


## Takes a number out of the store (its piece has gone down).
func take(n: int) -> bool:
	var lst: Array = st()["store"] if Game.flags.has("knit_home") else []
	for i in lst.size():
		if _serial(lst[i]) == n:
			lst.remove_at(i)
			return true
	return false


## What breaks THE RULE just now, in words ("" when it holds): for the check.
func check_rule() -> String:
	var seen := {}
	for l in stored():
		var n := _serial(l)
		if n <= 0:
			return "a stored piece has no number"
		if seen.has(n):
			return "number %d is in the store twice" % n
		seen[n] = "store"
	for f in main.furniture:
		if is_instance_valid(f) and f.has_meta("kh"):
			var n2 := _serial(f.get_meta("kh"))
			if n2 <= 0:
				continue # the world editor's own, no number
			if seen.has(n2):
				return "number %d is %s and placed" % [n2, "in the store" if seen[n2] == "store" else "placed twice"]
			seen[n2] = "placed"
	return ""


# --- a finished knit -----------------------------------------------------------------------------------

## Nora has knitted one (main._finish_knit(): the yarn is spent). It goes into the store, the chime
## plays, and she is handed it to place. Returns its look.
func knitted(kind: String, units: Array, tier: String, stars: int) -> Dictionary:
	var chart := {}
	var mine := Patterns.chosen() # a pattern of her own on the needles (patterns.gd): used up by this knit
	if mine != "":
		chart = Patterns.pattern(mine)
		Patterns.note_knitted(mine)
		Patterns.choose("")
	var look := make_look(kind, units, tier, stars, next_serial(), chart)
	keep(look)
	Game.add_need("happiness", float(cfg().get("happiness", 10)))
	if main.reveal != null:
		main.reveal.chime(str(look["t"]))
	var text := (line("made_chart") if look.has("p") else line("made")) % [Tiers.label(str(look["t"]), int(look["s"])), noun(kind), motif_name(look)]
	main.hud.show_toast(text)
	var n := int(look["n"])
	var wait := 0.0 if main._autotest_dir != "" else float(cfg().get("place_delay", 0.6))
	if wait <= 0.0:
		begin_place(n)
	else:
		get_tree().create_timer(wait).timeout.connect(func(): begin_place(n))
	return look


## Hands her a stored piece to place (Build & Buy's own placing, for nothing). False if she can't just now.
func begin_place(n: int) -> bool:
	var look := look_of(n)
	if look.is_empty() or main.story.is_playing() or main.sleeping or main.title_on or main.knit.active or main.god.active:
		return false
	if main.fps != null and main.fps.active:
		main.fps.leave() # placing is done from above
	var was_build: bool = main.mode == main.Mode.BUILD
	_may_begin = true
	main._begin_place(str(look["k"]))
	_may_begin = false
	if main.ghost == null or main.ghost.item_id != str(look["k"]):
		return false
	main.ghost.set_look(look)
	_placing = n
	_auto_build = not was_build
	if was_build:
		main.hud.show_toast("%s: %s. Esc keeps it for later." % [label(look).capitalize(), str(kind_cfg(str(look["k"])).get("place", "indoors"))])
	return true


## main._begin_place() asks: a knitted piece never comes from nothing, only from the store (begin_place()).
func may_begin(id: String) -> bool:
	if not is_kind(id) or _may_begin:
		return true
	return main.god != null and main.god.active # the world editor places the plain models


## main._build_click(): a piece has gone down. A new one leaves the store.
func placed(f, bought: bool) -> void:
	if not f.has_meta("kh"):
		return
	var n := _serial(f.get_meta("kh"))
	if bought:
		take(n)
		main.hud.show_toast(line("placed"))
	if _placing == n:
		_placing = -1


## main._sell_ghost(): a placed piece taken up (Del). It is folded away into the store, never sold.
func put_away(f) -> bool:
	if not f.has_meta("kh"):
		return false
	var look: Dictionary = f.get_meta("kh")
	if _serial(look) <= 0:
		return false # the world editor's plain model: nothing to keep
	keep(look, f)
	return true


## Why a held piece of hers can't go here ("" when the usual rules decide): the tapestry hangs only on a wall.
func why_not(f, pos: Vector3) -> String:
	if not is_kind(str(f.item_id)):
		return ""
	if f.is_wall() and f.lv() == 0 and main.buildplus != null:
		var ws: Dictionary = main.buildplus.wall_snap(f, pos)
		if ws.is_empty() or Vector2(float(ws["pos"].x) - pos.x, float(ws["pos"].z) - pos.z).length() > 0.08:
			return line("wall_only")
	return ""


# --- lying on seats and beds ---------------------------------------------------------------------------

## Where a cushion or the folded throw lies on this piece (data "rest_on": [height, x0, z0, x1, z1] in
## the piece's own space): [the height, the rectangle in the world], [0, ...] if it offers none.
static func rest_on(h) -> Array:
	var r = (cfg().get("rest_on", {}) as Dictionary).get(str(h.item_id))
	if not (r is Array) or (r as Array).size() < 5:
		return [0.0, Rect2()]
	var k: float = h.scale.x
	var a: Vector3 = h.position + (Vector3(float(r[1]), 0, float(r[2])) * k).rotated(Vector3.UP, h.rotation.y)
	var b: Vector3 = h.position + (Vector3(float(r[3]), 0, float(r[4])) * k).rotated(Vector3.UP, h.rotation.y)
	var c: Vector3 = h.position + (Vector3(float(r[1]), 0, float(r[4])) * k).rotated(Vector3.UP, h.rotation.y)
	var d: Vector3 = h.position + (Vector3(float(r[3]), 0, float(r[2])) * k).rotated(Vector3.UP, h.rotation.y)
	var lo := Vector2(minf(minf(a.x, b.x), minf(c.x, d.x)), minf(minf(a.z, b.z), minf(c.z, d.z)))
	var hi := Vector2(maxf(maxf(a.x, b.x), maxf(c.x, d.x)), maxf(maxf(a.z, b.z), maxf(c.z, d.z)))
	if absf(fposmod(h.rotation.y, PI * 0.5)) > 0.02 and absf(fposmod(h.rotation.y, PI * 0.5) - PI * 0.5) > 0.02:
		return [0.0, Rect2()] # a seat turned off the quarter: its seat isn't a square to the world
	return [float(r[0]) * k, Rect2(lo, hi - lo)]


# --- the list of what she has put by, in Build & Buy -----------------------------------------------------

func _build_list() -> void:
	_list = PanelContainer.new()
	_list.visible = false
	_list.mouse_filter = Control.MOUSE_FILTER_STOP
	main.hud.root.add_child(_list)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_list.add_child(v)
	var t := Label.new()
	t.text = line("list_title", "Your knits")
	t.add_theme_font_size_override("font_size", 17)
	t.add_theme_color_override("font_color", Color(0.95, 0.80, 0.46))
	v.add_child(t)
	var hint := Label.new()
	hint.text = line("list_hint")
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.78, 0.72, 0.62))
	v.add_child(hint)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(300, 0)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list_box)
	sc.set_meta("scroll", true)


func _refresh_list() -> void:
	var lst := stored()
	var show: bool = main.mode == main.Mode.BUILD and not lst.is_empty() and main.ghost == null and not main.god.active \
		and not main.story.is_playing() and not main.title_on
	if _list == null:
		if not show:
			return
		_build_list()
	_list.visible = show
	if not show:
		return
	var sig := ";".join(PackedStringArray(lst.map(func(l): return _key(l))))
	if sig != _list_sig:
		_list_sig = sig
		for ch in _list_box.get_children():
			ch.queue_free()
		list_btns = []
		for l in lst:
			var look: Dictionary = l
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.text = "%s\n%s" % [label(look).capitalize(), motif_name(look)]
			b.add_theme_font_size_override("font_size", 13)
			b.icon = _swatch(look)
			b.add_theme_constant_override("icon_max_width", 40)
			b.pressed.connect(begin_place.bind(_serial(look)))
			_list_box.add_child(b)
			list_btns.append({"button": b, "n": _serial(look)})
		var sc := _list_box.get_parent() as ScrollContainer
		sc.custom_minimum_size.y = minf(260.0, 50.0 * lst.size())
		_list.reset_size()
	var vp := _list.get_viewport_rect().size
	_list.position = Vector2(14.0, vp.y - _list.size.y - 100.0) # bottom left, over the need bars: clear of the Build & Buy panel


static var _swatches := {}


## A small picture of a look's knitting for its button: the colour map itself, blown up.
func _swatch(look: Dictionary) -> Texture2D:
	var k := _key(look)
	if not _swatches.has(k):
		var img := image(look)
		img.clear_mipmaps()
		img.convert(Image.FORMAT_RGB8)
		var side := mini(img.get_width(), img.get_height())
		var crop := img.get_region(Rect2i((img.get_width() - side) / 2, (img.get_height() - side) / 2 if not bool(kind_cfg(str(look.get("k", ""))).get("round", false)) else 0, side, mini(side, img.get_height())))
		crop.resize(80, 80, Image.INTERPOLATE_NEAREST)
		_swatches[k] = ImageTexture.create_from_image(crop)
	return _swatches[k]


var _t := 0.0


func _process(delta: float) -> void:
	if main == null or main.hud == null:
		return
	if _placing >= 0 and main.ghost == null: # the piece in her hands went down, or she pressed Esc
		if in_store(_placing):
			main.hud.show_toast(line("kept"))
		_placing = -1
	if _auto_build and _placing < 0 and main.ghost == null:
		_auto_build = false
		if main.mode == main.Mode.BUILD:
			main.set_mode(main.Mode.LIVE)
	_t -= delta
	if _t <= 0.0:
		_t = 0.2
		_refresh_list()
		_settle()


## A cushion or throw whose seat, bed or table has gone from under it (moved, turned or sold) is folded
## away into her store rather than left in the air.
func _settle() -> void:
	if main.ghost != null or main.buildplus == null:
		return
	for f in main.furniture.duplicate():
		if not is_instance_valid(f) or not f.has_meta("kh") or not f.is_tabletop() or f.lv() != 0 or f.rel_y() < 0.04:
			continue
		if main.buildplus.on_surface(f, f.footprint()):
			continue
		var look: Dictionary = f.get_meta("kh")
		if _serial(look) <= 0:
			continue
		main.furniture.erase(f)
		keep(look, f)
		f.queue_free()
		main.hud.show_toast(line("fell") % noun(str(look.get("k", ""))))
