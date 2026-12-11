class_name KnitCraft
extends Control
## The knit menu (Alex, 2026-12-02; rarity and stars apart since 2026-12-03): "Knit…" on the rocking
## chair opens it. She picks what to knit (a sweater, or a scarf for the dog once Act 1 is done), then
## fills the slots from her yarn, shown as cards by kind and by star (a click adds one unit, a click on
## a slot empties it). A meter along the bottom shows, live, the chance of each rarity (the six animal
## tiers, from the yarn alone) and the stars the knit will have (its quality). Then she chooses:
## "Knit on autopilot" (the stars are the yarn's average) or "Play the knitting game" (the stars are
## how well she plays, never more than a star under the average; the game is harder the rarer the
## yarn and easier with better needles). main.gd does the knitting (_begin_craft, _finish_knit); this
## is the page and the maths.
##
## The numbers are data (data/knit.json "craft" and "difficulty"; their _about says how they're
## read). tier_odds() is the one function both the meter and the roll use.
## Every line here is a DRAFT until Alex approves it.

const Data = preload("res://scripts/data.gd")
const KnitGame = preload("res://scripts/knit_game.gd")
const Stars = preload("res://scripts/stars.gd")
const Tiers = preload("res://scripts/tiers.gd")

signal chosen(chair: Node, units: Array, scarf: bool, play: bool)

const GOLD := Color(0.95, 0.80, 0.46)
const TEXT := Color(0.97, 0.93, 0.85)
const DIM := Color(0.78, 0.72, 0.62)

## Tests: the draw (0..100) every tier roll takes; below 0, the seeded one. The autotest sets 50 (the
## yarn's own tier, whatever the mix) for every check but the knit menu's own.
static var force_roll := -1.0

var main: Node
var scarf := false
## What she is knitting: "sweater", "scarf" (for the dog), or one of the pieces for the house
## (knit_home.gd: "knit_rug", "knit_cushion"...). `scarf` is kept in step with it. It keeps its value
## after the menu shuts, so main._begin_craft() can read it.
var kind := "sweater"
var _kind_pick: OptionButton
var _kind_ids: Array = []
var slots: Array = [] # [{"id", "stars"}] or {} for an empty slot
var chair = null
var _panel: PanelContainer
var _cards: GridContainer
var _slot_box: HBoxContainer
var _meter: Control
var _note: Label
var _auto_btn: Button
var _play_btn: Button
var _auto_lbl: Label
var _play_lbl: Label
var card_btns: Array = [] # [{"button", "id", "stars"}] (the checks press them)
var slot_btns: Array = []


# --- the maths ---------------------------------------------------------------------------------

static func cfg() -> Dictionary:
	return Data.load_json("knit").get("craft", {})


static func difficulty_cfg() -> Dictionary:
	return Data.load_json("knit").get("difficulty", {})


## The tier of a unit of yarn, 0 (Common: sheep's wool, angora) .. 5 (Fabled).
static func unit_rank(id: String) -> int:
	return Tiers.rank(Tiers.of_fibre(id))


## The rarest tier among the units, 0..5.
static func top_rank(units: Array) -> int:
	var r := 0
	for u in units:
		r = maxi(r, unit_rank(str(u.get("id", "wool"))))
	return r


## How many of the units are of the rarest tier there.
static func top_count(units: Array) -> int:
	var top := top_rank(units)
	var n := 0
	for u in units:
		if unit_rank(str(u.get("id", "wool"))) == top:
			n += 1
	return n


## The rarest fibre in the slots ("" for plain wool): the sweater is tagged with it.
static func top_fibre(units: Array) -> String:
	var best := ""
	var g := -1
	for u in units:
		var id := str(u.get("id", ""))
		if id != "wool" and id != "" and unit_rank(id) > g:
			best = id
			g = unit_rank(id)
	return best


## The stars the knit will have on autopilot: the units' average, to the nearest, a half going up
## (2,2,4 -> 3).
static func stars_of(units: Array) -> int:
	if units.is_empty():
		return 1
	var s := 0
	for u in units:
		s += clampi(int(u.get("stars", 1)), 1, 5)
	return clampi(int(floor((2.0 * s + units.size()) / (2.0 * units.size()))), 1, 5)


## The least the knitting game can make of these units: a star (game_floor) under the average.
static func game_floor(units: Array) -> int:
	return clampi(stars_of(units) - int(cfg().get("game_floor", 1)), 1, 5)


## The stars a knit comes out with: on autopilot (game_stars 0) the average; played, what the game
## gave, never under game_floor(). A sore man's hidden needles (penalty) take a star off after.
static func final_stars(units: Array, game_stars := 0, penalty := 0) -> int:
	var s := stars_of(units) if game_stars <= 0 else maxi(clampi(game_stars, 1, 5), game_floor(units))
	if penalty > 0:
		s -= int(cfg().get("penalty_stars", 1)) * penalty
	return clampi(s, 1, 5)


## The chance (0..100) of each of the six tiers, Common first, for these units: the rarest tier
## there and how many slots hold it (data "by_count").
static func tier_odds(units: Array) -> Array:
	var out: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	if units.is_empty():
		out[0] = 100.0
		return out
	var top := top_rank(units)
	var row: Dictionary = (cfg().get("by_count", {}) as Dictionary).get(str(clampi(top_count(units), 1, 3)), {"at": 100})
	for k in [["below", -1], ["at", 0], ["above", 1]]:
		var r := clampi(top + int(k[1]), 0, 5)
		out[r] += float(row.get(k[0], 0.0))
	var total := 0.0
	for v in out:
		total += float(v)
	if total <= 0.0:
		out[top] = 100.0
	elif absf(total - 100.0) > 0.01:
		for i in 6:
			out[i] = float(out[i]) * 100.0 / total
	return out


## One draw from the odds: a tier id.
static func roll_tier(odds: Array, seed_text: String) -> String:
	var u := force_roll
	if u < 0.0:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(seed_text)
		u = rng.randf() * 100.0
	var acc := 0.0
	for i in 6:
		acc += float(odds[i])
		if u < acc:
			return Tiers.at(i)
	for i in range(5, -1, -1):
		if float(odds[i]) > 0.0:
			return Tiers.at(i)
	return "common"


## The likeliest tier, its rank (0..5).
static func likely(odds: Array) -> int:
	var r := 0
	for i in 6:
		if float(odds[i]) > float(odds[r]):
			r = i
	return r


## The knitting game's level for these units, 1 (Common yarn) .. 6 (Fabled), eased by her needles:
## `needle_step` is her needles' "floor" (1 for Gran's), and each step above Gran's takes
## needle_ease levels off.
static func level(units: Array, needle_step := 1) -> int:
	var ease := int(difficulty_cfg().get("needle_ease", 1)) * maxi(0, needle_step - 1)
	return clampi(top_rank(units) + 1 - ease, 1, 6)


## Needle steps left over once the level is already 1 (the story needles, floors 6 to 8): each widens the
## timing window and slows the notes a little more ("spare_window", "spare_approach", at most "spare_max"),
## so a rarer pair is always felt.
static func spare(units: Array, needle_step := 1) -> int:
	var ease := int(difficulty_cfg().get("needle_ease", 1)) * maxi(0, needle_step - 1)
	return clampi(ease - top_rank(units), 0, int(difficulty_cfg().get("spare_max", 5)))


## What the level means to the game: {"song_difficulty", "window_scale", "approach_scale"}; `spare_steps`
## (spare()) eases it further.
static func level_opts(lv: int, spare_steps := 0) -> Dictionary:
	var o := _level_opts(lv)
	if spare_steps > 0:
		o["window_scale"] = float(o["window_scale"]) * (1.0 + spare_steps * float(difficulty_cfg().get("spare_window", 0.06)))
		o["approach_scale"] = float(o["approach_scale"]) * (1.0 + spare_steps * float(difficulty_cfg().get("spare_approach", 0.03)))
	return o


static func _level_opts(lv: int) -> Dictionary:
	var d := difficulty_cfg()
	var i := clampi(lv, 1, 6) - 1
	var pick := func(key: String, dflt: Array) -> Variant:
		var a: Array = d.get(key, dflt)
		return a[mini(i, a.size() - 1)] if not a.is_empty() else dflt[i]
	return {"level": lv, "song_difficulty": int(pick.call("song_difficulty", [1, 2, 3, 4, 4, 4])),
		"window_scale": float(pick.call("window_scale", [1.35, 1.15, 1.0, 1.0, 0.85, 0.72])),
		"approach_scale": float(pick.call("approach_scale", [1.2, 1.08, 1.0, 1.0, 0.9, 0.82]))}


## "a level easier", "2 levels easier": what needles of this step (their "floor") do to the game.
static func ease_text(step: int) -> String:
	var n := maxi(0, step - 1) * int(difficulty_cfg().get("needle_ease", 1))
	return "as it is" if n <= 0 else ("a level easier" if n == 1 else "%d levels easier" % n)


# --- the page ----------------------------------------------------------------------------------

func setup(m: Node) -> void:
	main = m
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(780, 0)
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_panel.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var title := _label("Knit", 26, GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	# what to knit: a drop-down (Alex, 2026-12-09), like Build & Buy's lists: no focus, so the game's keys stay the game's
	_kind_pick = OptionButton.new()
	_kind_pick.focus_mode = Control.FOCUS_NONE
	_kind_pick.custom_minimum_size = Vector2(230, 0)
	_kind_pick.item_selected.connect(func(i: int): set_kind(str(_kind_ids[i]) if i >= 0 and i < _kind_ids.size() else "sweater"))
	head.add_child(_kind_pick)
	var close := Button.new()
	close.text = "✕"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(close_menu)
	head.add_child(close)
	v.add_child(_label("Your yarn: click a ball to put it on the needles", 15, DIM))
	_cards = GridContainer.new()
	_cards.columns = 5
	_cards.add_theme_constant_override("h_separation", 8)
	_cards.add_theme_constant_override("v_separation", 8)
	v.add_child(_cards)
	v.add_child(_label("On the needles: click one to take it off", 15, DIM))
	_slot_box = HBoxContainer.new()
	_slot_box.add_theme_constant_override("separation", 10)
	_slot_box.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_slot_box)
	_meter = Control.new()
	_meter.custom_minimum_size = Vector2(740, 120)
	_meter.draw.connect(_draw_meter)
	v.add_child(_meter)
	_note = _label("", 14, DIM)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_note)
	var cols := HBoxContainer.new()
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	cols.add_theme_constant_override("separation", 16)
	v.add_child(cols)
	_auto_btn = Button.new()
	_auto_btn.text = "Knit on autopilot"
	_auto_btn.focus_mode = Control.FOCUS_NONE
	_auto_btn.custom_minimum_size = Vector2(340, 48)
	_auto_btn.pressed.connect(confirm.bind(false))
	_play_btn = Button.new()
	_play_btn.text = "Play the knitting game"
	_play_btn.focus_mode = Control.FOCUS_NONE
	_play_btn.custom_minimum_size = Vector2(340, 48)
	_play_btn.pressed.connect(confirm.bind(true))
	_auto_lbl = _label("", 16, GOLD)
	_play_lbl = _label("", 16, GOLD)
	for pair in [[_auto_btn, _auto_lbl], [_play_btn, _play_lbl]]:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		col.add_child(pair[0])
		var lb: Label = pair[1]
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.custom_minimum_size = Vector2(340, 44)
		lb.add_theme_font_size_override("font_size", 15)
		col.add_child(lb)
		cols.add_child(col)


func _label(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func n_slots() -> int:
	if KnitHome.is_kind(kind):
		return KnitHome.slots(kind) # a rug takes more yarn than a cushion (data/knit_home.json)
	return int(main.scarves.wool()) if scarf else 3


## What the drop-down lists now: a sweater always; the dog's scarf and the pieces for the house once
## Act 1's guided part is done.
func kinds_listed() -> Array:
	var out: Array = ["sweater"]
	if Game.flag("act1_done") == true:
		out.append("scarf")
		out.append_array(KnitHome.kinds())
	return out


func kind_listed(k: String) -> bool:
	return kinds_listed().has(k)


func kind_name(k: String) -> String:
	return "Sweater" if k == "sweater" else ("Scarf for the dog" if k == "scarf" else KnitHome.kind_name(k))


## The word for what's on the needles, in a sentence.
func kind_noun() -> String:
	return "sweater" if kind == "sweater" else ("scarf" if scarf else KnitHome.noun(kind))


func _fill_kinds() -> void:
	_kind_ids = kinds_listed()
	_kind_pick.clear()
	for k in _kind_ids:
		_kind_pick.add_item(kind_name(str(k)))
	_kind_pick.select(maxi(0, _kind_ids.find(kind)))
	_kind_pick.visible = _kind_ids.size() > 1


## With nothing but lamb wool in her bag the slots fill themselves, the best balls first.
func _autofill() -> void:
	if not _yarn().filter(func(y): return y["id"] != "wool").is_empty():
		return
	var wool := _yarn().filter(func(y): return y["id"] == "wool")
	wool.sort_custom(func(a, b): return int(a["stars"]) > int(b["stars"]))
	for y in wool:
		for i in int(y["n"]):
			add_unit("wool", int(y["stars"]))


## Opens it for this chair. With nothing but plain wool the slots are filled for her (Act 1's first
## knit is one button).
func open(c) -> void:
	chair = c
	scarf = false
	kind = "sweater"
	slots = []
	visible = true
	_fill_kinds()
	_set_slots()
	_autofill()
	refresh()
	if full_reason() != "":
		main.hud.show_toast(full_reason() + ".")
	_panel.reset_size()
	_panel.position = (get_viewport_rect().size - _panel.size) * 0.5


func close_menu() -> void:
	visible = false
	chair = null


## Chooses what to knit: a kind's id, or (as before the drop-down) true for the dog's scarf and false
## for a sweater. What's on the needles stays there as far as the new kind has slots.
func set_kind(k: Variant) -> void:
	var want: String = ("scarf" if bool(k) else "sweater") if k is bool else str(k)
	kind = want if kind_listed(want) else "sweater"
	scarf = kind == "scarf"
	var keep := units()
	_set_slots()
	for u in keep:
		add_unit(str(u["id"]), int(u["stars"]))
	if keep.is_empty():
		_autofill()
	if _kind_pick != null and _kind_ids.find(kind) >= 0:
		_kind_pick.select(_kind_ids.find(kind))
	refresh()
	if visible:
		_panel.reset_size()
		_panel.position = (get_viewport_rect().size - _panel.size) * 0.5


func _set_slots() -> void:
	slots = []
	for i in n_slots():
		slots.append({})


func units() -> Array:
	return slots.filter(func(s): return not (s as Dictionary).is_empty())


## Her yarn by kind and star: [{"id", "stars", "n"}] with what's on the needles taken off.
func _yarn() -> Array:
	var out: Array = []
	var ids: Array = ["wool"] + main.wildlife.fibres().keys()
	for id in ids:
		if Game.count(id) <= 0:
			continue
		var c: Array = Game.star_counts(id)
		for s in range(5, 0, -1):
			var n := int(c[s - 1])
			for u in units():
				if u["id"] == id and int(u["stars"]) == s:
					n -= 1
			if int(c[s - 1]) > 0:
				out.append({"id": id, "stars": s, "n": n})
	return out


func add_unit(id: String, stars: int) -> bool:
	for y in _yarn():
		if y["id"] == id and int(y["stars"]) == stars and int(y["n"]) > 0:
			for i in slots.size():
				if (slots[i] as Dictionary).is_empty():
					slots[i] = {"id": id, "stars": stars}
					refresh()
					return true
	return false


func clear_slot(i: int) -> void:
	if i >= 0 and i < slots.size():
		slots[i] = {}
	refresh()


## The same number before any slots exist (the ring's Knit row: a sweater's two).
static func min_units_default() -> int:
	return int(cfg().get("min_slots", 2))


## The fewest units a knit needs (data "craft" "min_slots", 2): the last slot of a sweater is optional,
## a third unit only improves the odds. A scarf's own slots (fewer than that) all need filling.
func min_units() -> int:
	if KnitHome.is_kind(kind):
		return slots.size() # a piece for the house takes all of its yarn
	return mini(int(cfg().get("min_slots", 2)), slots.size())


## Why a sweater can't be knitted now: her wardrobes are full ("" when she can). A scarf never hangs.
func full_reason() -> String:
	if kind != "sweater" or main == null or main.workers == null:
		return "" # (a scarf or a piece for the house never hangs in a wardrobe)
	if main.workers.room() > 0:
		return ""
	return "Your wardrobes are full (%d of %d): sell some sweaters or buy another wardrobe" % [Game.sweaters.size(), main.workers.capacity()]


func ready_to_knit() -> bool:
	return units().size() >= min_units() and full_reason() == ""


## The chance of each tier for what's on the needles now (main.knit_odds()).
func current_odds() -> Array:
	return main.knit_odds(units(), scarf)


func refresh() -> void:
	if not visible:
		return
	for ch in _cards.get_children(): # out of the row at once: queue_free() alone left them in it till the frame's end,
		_cards.remove_child(ch) # so the autofill's three refreshes stacked twelve slots and open() sized the panel past the screen (2026-12-10)
		ch.queue_free()
	card_btns = []
	for y in _yarn():
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(140, 58)
		b.text = "%s\n%s  ×%d" % [main.wildlife.item_name(y["id"]) if y["id"] != "wool" else "Lamb wool", Stars.text(int(y["stars"])), int(y["n"])]
		b.add_theme_font_size_override("font_size", 13)
		var tex := "res://assets/icons/%s.png" % y["id"]
		if ResourceLoader.exists(tex):
			b.icon = load(tex)
			b.expand_icon = false
			b.add_theme_constant_override("icon_max_width", 34)
		b.disabled = int(y["n"]) <= 0
		b.pressed.connect(add_unit.bind(str(y["id"]), int(y["stars"])))
		_cards.add_child(b)
		card_btns.append({"button": b, "id": y["id"], "stars": int(y["stars"])})
	for ch in _slot_box.get_children():
		_slot_box.remove_child(ch)
		ch.queue_free()
	slot_btns = []
	for i in slots.size():
		var s: Dictionary = slots[i]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(minf(170.0, 740.0 / maxi(1, slots.size()) - 10.0), 62)
		b.add_theme_font_size_override("font_size", 13 if slots.size() > 4 else 16)
		b.clip_text = true
		b.text = "empty" if s.is_empty() else "%s\n%s" % [main.wildlife.item_name(s["id"]) if s["id"] != "wool" else "Lamb wool", Stars.text(int(s["stars"]))]
		b.pressed.connect(clear_slot.bind(i))
		_slot_box.add_child(b)
		slot_btns.append(b)
	var full := ready_to_knit()
	var enough := units().size() >= min_units()
	_auto_btn.disabled = not full
	_play_btn.disabled = not full
	var cum := current_odds()
	_auto_lbl.text = ""
	_play_lbl.text = ""
	if enough:
		var pen: int = main.knit_penalty_for(scarf)
		var auto := final_stars(units(), 0, pen)
		var lo := final_stars(units(), 1, pen)
		var secs: float = main.knit_skip_seconds(KnitCraft.likely(current_odds()))
		_auto_lbl.text = "Autopilot: %s, about %d s" % [Stars.text(auto), int(round(secs))]
		_play_lbl.text = "Play: %s to %s, harder with rare yarn" % [Stars.text(lo), Stars.text(final_stars(units(), 5, pen))]
	var fib := top_fibre(units())
	_note.text = ("%s %s" % [main.wildlife.item_name(fib), kind_noun()]) if fib != "" else ""
	if not enough:
		_note.text = ("A %s takes %d balls of yarn: the one you use most is its main colour" % [kind_noun(), slots.size()]) if KnitHome.is_kind(kind) else "Put at least %d on the needles%s" % [min_units(), "" if min_units() >= slots.size() else " (a third is optional)"]
	elif full_reason() != "":
		_note.text = full_reason()
	elif KnitHome.is_kind(kind):
		_note.text = "For the house: you choose where it goes, and it can't be sold"
	elif units().size() < slots.size():
		_note.text = "A third ball is optional: it can better the odds"
	_meter.set_meta("cum", cum)
	_meter.set_meta("full", enough)
	_meter.queue_redraw()


func _draw_meter() -> void:
	var cum: Array = _meter.get_meta("cum", [100, 0, 0, 0, 0, 0])
	var full: bool = _meter.get_meta("full", false)
	var font := ThemeDB.fallback_font
	var w := _meter.size.x / 6.0
	for g in 6:
		var x := g * w
		var col: Color = Tiers.color_of(Tiers.at(g))
		var bar := Rect2(x + 10, 30, w - 20, 22)
		_meter.draw_rect(bar, Color(0.18, 0.14, 0.12))
		var p: float = float(cum[g]) if full else 0.0
		_meter.draw_rect(Rect2(bar.position, Vector2(bar.size.x * p / 100.0, bar.size.y)), col)
		_meter.draw_rect(bar, Color(0.45, 0.33, 0.22), false, 1.5)
		_meter.draw_string(font, Vector2(x, 20), Tiers.name_of(Tiers.at(g)), HORIZONTAL_ALIGNMENT_CENTER, w, 15, col)
		_meter.draw_string(font, Vector2(x, 82), ("%d%%" % roundi(p)) if full else "–", HORIZONTAL_ALIGNMENT_CENTER, w, 22, TEXT)
	_meter.draw_string(font, Vector2(0, 112), "The chance of each rarity: it comes from the yarn alone", HORIZONTAL_ALIGNMENT_CENTER, _meter.size.x, 13, DIM)


## Knit what's on the needles: on autopilot (the yarn's stars), or playing the game for the stars.
func confirm(play: bool) -> void:
	if not ready_to_knit():
		if full_reason() != "" and main != null:
			main.hud.show_toast(full_reason() + ".")
		return
	var u := units()
	var s := scarf
	var c = chair
	close_menu()
	chosen.emit(c, u, s, play)


func _input(e: InputEvent) -> void:
	if not visible:
		return
	if e is InputEventKey:
		var k := e as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_ESCAPE:
				close_menu()
			elif k.keycode in [KEY_ENTER, KEY_KP_ENTER] and ready_to_knit():
				confirm(false)
		get_viewport().set_input_as_handled()
