extends Control
## The "you got something" screen (Alex, 2026-12-05, note 32: "whenever receiving any item from shop or
## chest or digging the ground or anything, put it in a screen similar to when we finish knitting and get
## a new sweater ... a happy chime sound (scaled for how rare the item is just like the sweaters) and
## details about the item"). One screen per transaction, listing everything it brought: a shop buy (a
## shift-buy of 5 is one screen, "x5"), a chest, a treasure patch, a letter's enclosure, a job's loot.
##
## How it is wired: the code that hands things over takes `ItemReveal.snap()` first and calls
## `ItemReveal.grant(snap, source)` after; the difference in her bag (and in the pieces given her, and the
## starred yarn ledger) is the list. Coins alone never get a screen, nor do the small frequent pickups
## (felling, trimming, harvesting, shearing: they never go through grant()). Screens queue: the next shows
## when one closes, and while a story scene, the knitting game, first person locked, sleep or the title
## is up the queue waits. The chime is the sweater reveal's, by the item's rarity (data/knit.json
## "item_reveal"; every line and number is a draft). The clock waits while it's open.
##
## Off in the autotest unless `main.item_reveal_in_tests` is set (item_reveal_check via --only=reveal).

const Data = preload("res://scripts/data.gd")
const Tiers = preload("res://scripts/tiers.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Hud = preload("res://scripts/hud.gd")

const GOLD := Color(0.95, 0.80, 0.46)
const TEXT := Color(0.97, 0.93, 0.85)
const DIM := Color(0.78, 0.72, 0.62)
const ICON := 240

static var inst: Control = null

var main: Node
var active := false
var queue: Array = [] # {"items": [...], "source": String}
var shown: Dictionary = {} # what the open screen shows (the checks read it)
var sound_played := ""
var screens_opened := 0
var _cfg: Dictionary = {}
var _clock_was := true
var _age := 0.0
var _tier_id := "common"

var _panel: PanelContainer
var _title: Label
var _name: Label
var _tier: Label
var _stars: Label
var _count: Label
var _desc: Label
var _more: Label
var _ok: Button
var _icon: TextureRect
var _token: ColorRect
var _glow: TextureRect
var _sparks: CPUParticles2D


func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Data.load_json("knit").get("item_reveal", {})
	return _cfg


func _line(key: String, fallback: String) -> String:
	return str(cfg().get(key, fallback))


func setup(m: Node) -> void:
	main = m
	inst = self
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_panel = PanelContainer.new()
	add_child(_panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	_panel.add_child(h)
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(ICON, ICON)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(stage)
	_glow = TextureRect.new()
	_glow.texture = preload("res://scripts/knit_reveal.gd")._soft_dot(256)
	_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_glow.stretch_mode = TextureRect.STRETCH_SCALE
	_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_glow)
	_token = ColorRect.new()
	_token.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_token.custom_minimum_size = Vector2(ICON * 0.5, ICON * 0.5)
	_token.size = Vector2(ICON * 0.5, ICON * 0.5)
	_token.position = Vector2(ICON * 0.25, ICON * 0.25)
	_token.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_token)
	_icon = TextureRect.new()
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_icon)
	_sparks = CPUParticles2D.new()
	_sparks.position = Vector2(ICON, ICON) * 0.5
	_sparks.amount = 28
	_sparks.lifetime = 1.6
	_sparks.texture = preload("res://scripts/knit_reveal.gd")._soft_dot(32)
	_sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RING
	_sparks.emission_ring_radius = ICON * 0.46
	_sparks.emission_ring_inner_radius = ICON * 0.28
	_sparks.direction = Vector2(0, -1)
	_sparks.spread = 30.0
	_sparks.gravity = Vector2.ZERO
	_sparks.initial_velocity_min = 8.0
	_sparks.initial_velocity_max = 26.0
	_sparks.scale_amount_min = 0.25
	_sparks.scale_amount_max = 0.6
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.25, Color(1, 1, 1, 1))
	_sparks.color_ramp = fade
	_sparks.emitting = false
	stage.add_child(_sparks)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(340, 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 8)
	h.add_child(v)
	_title = _label(_line("title", "You got something!"), 16, DIM)
	v.add_child(_title)
	_name = _label("", 30, TEXT)
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name.custom_minimum_size = Vector2(340, 0)
	v.add_child(_name)
	_tier = _label("", 22, GOLD)
	v.add_child(_tier)
	_stars = _label("", 26, GOLD)
	v.add_child(_stars)
	_count = _label("", 22, TEXT)
	v.add_child(_count)
	_desc = _label("", 16, DIM)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size = Vector2(340, 0)
	v.add_child(_desc)
	_more = _label("", 15, GOLD)
	_more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_more.custom_minimum_size = Vector2(340, 0)
	v.add_child(_more)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	v.add_child(gap)
	_ok = Button.new()
	_ok.text = _line("ok", "Nice!")
	_ok.focus_mode = Control.FOCUS_NONE
	_ok.custom_minimum_size = Vector2(150, 40)
	_ok.add_theme_font_size_override("font_size", 17)
	_ok.pressed.connect(close)
	v.add_child(_ok)


func _label(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


# --- what's a transaction ---------------------------------------------------------------------

## Whether a screen would show for a grant right now (off in the autotest unless its check is on,
## off by data/knit.json "item_reveal" "on").
func enabled() -> bool:
	return main != null and bool(cfg().get("on", true)) and (main._autotest_dir == "" or main.item_reveal_in_tests)


## Take this before handing things over; {} when screens are off (so grant() does nothing).
static func snap() -> Dictionary:
	if inst == null or not inst.enabled():
		return {}
	return {"inv": Game.inv.duplicate(), "given": (Game.flag("given", {}) as Dictionary).duplicate(),
		"ys": (Game.flag("yarn_stars", {}) as Dictionary).duplicate(true)}


## After handing things over: what's new in her bag and her given pieces is one screen.
static func grant(s: Dictionary, source := "") -> void:
	if s.is_empty() or inst == null:
		return
	inst.show_items(inst.diff(s), source)


## The items gained since the snap: [{"id", "n", "kind": "item"|"piece", "stars"}], best first.
func diff(s: Dictionary) -> Array:
	var out: Array = []
	var skip: Array = cfg().get("skip", ["sweater"])
	var inv0: Dictionary = s["inv"]
	for id in Game.inv:
		var n := int(Game.inv[id]) - int(inv0.get(id, 0))
		if n > 0 and not skip.has(str(id)):
			var e := {"id": str(id), "n": n, "kind": "item", "stars": _stars_gained(s, str(id))}
			out.append(e)
	var g0: Dictionary = s["given"]
	var g1: Dictionary = Game.flag("given", {})
	for id in g1:
		var n2 := int(g1[id]) - int(g0.get(id, 0))
		if n2 > 0:
			out.append({"id": str(id), "n": n2, "kind": "piece", "stars": 1})
	out.sort_custom(func(a, b): return rarity_rank(a) > rarity_rank(b))
	return out


## The best stars among the units that came in: the highest bucket of the yarn ledger that grew.
func _stars_gained(s: Dictionary, id: String) -> int:
	var now: Dictionary = Game.flag("yarn_stars", {})
	var a: Array = (s["ys"] as Dictionary).get(id, [])
	var b: Array = now.get(id, [])
	for i in range(b.size() - 1, -1, -1):
		var before := int(a[i]) if i < a.size() else 0
		if int(b[i]) > before:
			return i + 2
	return 1


# --- rarity ---------------------------------------------------------------------------------

## A tier for an entry (drafts, data/knit.json "item_reveal"): a fibre its own, found needles by their
## step, furniture by price band, anything else Common.
func tier_of(e: Dictionary) -> String:
	var id := str(e["id"])
	if str(e["kind"]) == "piece":
		return _price_tier(int((Catalog.ITEMS.get(id, {}) as Dictionary).get("price", 0)))
	if (Data.load_json("wildlife").get("fibres", {}) as Dictionary).has(id):
		return Tiers.of_fibre(id)
	var nd: Dictionary = load("res://scripts/explore.gd").needle_defs()
	if nd.has(id):
		return Tiers.at(int((nd[id] as Dictionary).get("floor", 1)) - 1)
	var fixed: Dictionary = cfg().get("tiers", {})
	if fixed.has(id):
		return Tiers.norm(str(fixed[id]))
	if Catalog.ITEMS.has(id): # a catalogue piece bought in a shop
		return _price_tier(int((Catalog.ITEMS[id] as Dictionary).get("price", 0)))
	return "common"


func _price_tier(price: int) -> String:
	var bands: Array = cfg().get("furniture_bands", [100, 300, 700, 1500, 3000])
	var r := 0
	for b in bands:
		if price >= int(b):
			r += 1
	return Tiers.at(r)


func rarity_rank(e: Dictionary) -> int:
	return Tiers.rank(tier_of(e)) * 10 + int(e.get("stars", 1))


# --- showing -------------------------------------------------------------------------------

## Queues one screen for these items (nothing if there are none or screens are off).
func show_items(items: Array, source := "") -> void:
	if items.is_empty() or not enabled():
		return
	queue.append({"items": items, "source": source})


## Free to show one: not mid-story, not knitting, not in a locked first-person view, not asleep.
func can_show() -> bool:
	if main == null or main.title_on or main.sleeping or main.story.is_playing() or main.knit.active or main.cinema.active:
		return false
	if main.fps != null and main.fps.locked:
		return false
	if main.reveal != null and main.reveal.active:
		return false
	if main.knit_menu != null and main.knit_menu.visible:
		return false
	return true


func _process(delta: float) -> void:
	if active:
		_age += delta
		if _glow.visible:
			var col := Tiers.color_of(_tier_id)
			_glow.modulate = Color(col.r, col.g, col.b, (0.35 + 0.08 * Tiers.rank(_tier_id)) * (0.85 + 0.15 * sin(_age * 2.2)))
		return
	if not queue.is_empty() and can_show():
		_open(queue.pop_front())


func _open(q: Dictionary) -> void:
	var items: Array = q["items"]
	var top: Dictionary = items[0]
	var id := str(top["id"])
	var is_piece := str(top["kind"]) == "piece"
	_tier_id = tier_of(top)
	var col := Tiers.color_of(_tier_id)
	var nm: String = str((Catalog.ITEMS.get(id, {}) as Dictionary).get("name", id.capitalize())) if is_piece else Hud.Slot.item_name(id)
	_name.text = nm
	_tier.text = Tiers.name_of(_tier_id)
	_tier.add_theme_color_override("font_color", col.lightened(0.15))
	var st := int(top.get("stars", 1))
	_stars.visible = st > 1
	_stars.text = "★".repeat(st) + "☆".repeat(5 - st)
	var n := int(top["n"])
	_count.visible = n > 1
	_count.text = _line("count", "× %d") % n
	var d: String = Hud.Slot.describe(id) if not is_piece else str(_line("piece_desc", "For the house: it's yours to place from Build & Buy."))
	var parts: PackedStringArray = d.split("\n", false)
	_desc.text = "\n".join(parts.slice(1)) if not is_piece else d
	var src := str(q.get("source", ""))
	_title.text = str((cfg().get("titles", {}) as Dictionary).get(src, _line("title", "You got something!")))
	var rest: Array = items.slice(1)
	_more.visible = not rest.is_empty()
	var bits: Array = []
	for e in rest:
		var en: String = str((Catalog.ITEMS.get(str(e["id"]), {}) as Dictionary).get("name", str(e["id"]).capitalize())) if str(e["kind"]) == "piece" else Hud.Slot.item_name(str(e["id"]))
		bits.append("%s%s" % [en, (" × %d" % int(e["n"])) if int(e["n"]) > 1 else ""])
	_more.text = _line("also", "Also: %s") % ", ".join(bits)
	var pic: Texture2D = null if is_piece else Hud.Slot.icon(id)
	if pic == null and is_piece and ResourceLoader.exists("res://assets/icons/%s.png" % id):
		pic = load("res://assets/icons/%s.png" % id)
	_icon.texture = pic
	_icon.visible = pic != null
	_token.visible = pic == null
	_token.color = (Hud.Slot.ITEM_INFO[id][1] if Hud.Slot.ITEM_INFO.has(id) else (Hud.Slot.extra[id][1] if Hud.Slot.extra.has(id) else Color.from_hsv(float(id.hash() % 360) / 360.0, 0.45, 0.85))) if not is_piece else Color(0.7, 0.55, 0.4)
	var r := Tiers.rank(_tier_id)
	_glow.visible = r >= Tiers.rank(str(cfg().get("glow_from", "rare")))
	_sparks.color = col.lightened(0.35)
	_sparks.amount = 14 + 6 * r
	_sparks.emitting = r >= Tiers.rank(str(cfg().get("sparkle_from", "ultra_rare")))
	shown = {"name": nm, "tier": _tier_id, "n": n, "stars": st, "items": items, "source": src, "id": id}
	_age = 0.0
	if not active:
		_clock_was = Game.time_running
	Game.time_running = false
	active = true
	visible = true
	screens_opened += 1
	chime(_tier_id)
	_center()
	_center.call_deferred()


## The sweater reveal's chime for this tier.
func chime(t: String) -> void:
	var c: Dictionary = main.reveal.cfg() if main.reveal != null else {}
	var nm := str((c.get("sound", {}) as Dictionary).get(Tiers.norm(t), "knit_done_common"))
	var db := float((c.get("sound_db", {}) as Dictionary).get(Tiers.norm(t), 0.0)) + float(cfg().get("db_offset", -2.0))
	sound_played = nm
	if main != null and main.audio != null:
		main.audio.play(nm, db)


func _center() -> void:
	_panel.reset_size()
	_panel.position = ((size if size.x > 0.0 else get_viewport_rect().size) - _panel.size) * 0.5


func close() -> void:
	if not active:
		return
	active = false
	visible = false
	_sparks.emitting = false
	Game.time_running = _clock_was


func _input(e: InputEvent) -> void:
	if not active:
		return
	if e is InputEventKey:
		var k := e as InputEventKey
		if k.pressed and not k.echo and k.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			close()
		get_viewport().set_input_as_handled()
