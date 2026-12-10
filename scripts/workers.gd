extends Node
## Hired hands (Alex, 2026-11-30: "grannies we hire to knit for us automatically (for a % fee of sales)
## ... the kids are also downtown wandering around, can be hired for a daily fee of 30 coins each. They
## hang out by our pens and shear the animals when they're ready and bring the yarn to the grannies").
## Every number and line is data/workers.json, all drafts.
##
## Once Nora has knitted `unlock_knits` (30) sweaters herself after Act 1's guided part (Alex, 2026-12-06:
## "set up the hired granny and kids mechanic and tutorial to happen when player has made over 30 total
## sweaters. the gran will appear on a park bench"; it was Act 2), the first granny sits on a park bench
## in Maple Grove with the first kid standing beside it, and tutorial.gd's "helpers" lesson walks her
## through hiring both. After that one granny and one kid ("downtown") stroll Maple Grove by day, name
## tags showing, waiting to be asked. Hire one and the next turns up: there are always more.
##
## Automation starts slow and ramps up (Alex, the same day: "small profit, large upfront cost but higher
## profit margins after scaling and upgrading"; "automation" in data/workers.json, all drafts): each hire
## has a fee up front; a new granny takes a big share and knits slowly (`slow_start`); every sweater she
## finishes makes her a little quicker (`xp_speed`, up to `xp_max`); upgrades bought on her menu
## (`levels`) make her quicker and cut her share; and each other granny in the circle cuts every share a
## little more (`circle_cut`, up to `circle_max`). share_now() and knit_hours() are the whole of it.
##
## A granny: asked, she names her share of what her sweaters sell for (rolled per granny). She knits
## indoors (Alex, 2026-11-30: "when i said the gran's need shelter i meant space within a house of some
## kind"): she needs a knitting chair (a rocking chair) of her own, standing inside a house of
## Nora's (her farm house or a room she built), with one always left over for Nora. Hired, she walks
## over and sits down; a click on her chair opens her menu. With no chair (it was sold or carried
## outside) she waits by the front door and her sweater waits with her. Nora gives
## her yarn (3 wool, or 2 wool and a wild fibre; the kids bring it too) and she knits by herself on the
## game's clock, longer the rarer the fibre ("hours" by its knit floor). A finished sweater goes into
## Nora's wardrobe (Game.add_sweater, tagged with its fibre) with a toast and the journal chime, while
## there's room: each wardrobe in her house holds "holds" sweaters (Game.sweaters counts), so she buys
## more wardrobes to produce more. With no room the granny keeps it and waits. Her share is taken when
## one of her sweaters is paid for (EmpireGoals.took's hook, below).
##
## A kid: hired for "wage" a day (paid on hiring and each morning; unpaid, they go home). They stand by
## her biggest pen, walk to any farm sheep that's woolly or penned animal whose coat is back, kneel
## (the Work loop) and shear or comb it, then carry the yarn to the granny with the least (or into
## Nora's basket when no granny has room) and go back to the pen.
##
## Needles and food (Alex, 2026-11-30: "users want me to provide knitting sticks for the granny's, will
## also need to feed them and the kids to keep them active (not often just once every two days or so,
## hunger meter over the granny and kids)"). A granny knits only once Nora has bought her a pair of
## needles ("needles" "price"; a granny hired before this has hers). They're in her hands as Nora's
## are: her model's own KnitProps mesh and curled fingers in SitKnit (tools/add_knit_hands.py), which
## body.gd shows with that loop. Everyone hired gets hungry:
## a full belly lasts "food" "hours" game hours (two days), kept as `fed_at`, the game hour they were
## last full (acts.gd moves it on with a skip). Hungry, a granny's sweater waits where it is (its hours
## are pushed on) and a kid shears nothing, until fed from Nora's bag ("food" "foods": how much of a
## belly each fills). A small meter rides over each hired head, near her or when it runs low.
##
## State: Game.flags["workers"] (see st()). The nodes are built from it twice a second (sync()), so a
## load, a new game or a check needs nothing more. `on` is off in the autotest but for --only=workers.

const Data = preload("res://scripts/data.gd")
const Stars = preload("res://scripts/stars.gd")
const Town = preload("res://scripts/town.gd")
const Interiors = preload("res://scripts/interiors.gd")
const Sweaters = preload("res://scripts/sweaters.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")
const KnitGame = preload("res://scripts/knit_game.gd")
const Tiers = preload("res://scripts/tiers.gd")
const Worker = preload("res://scripts/worker.gd")
const Catalog = preload("res://scripts/catalog.gd")
const WorldLabel = preload("res://scripts/world_label.gd")
const TICK := 0.5
const CULL := 60.0
const SEAT_IDS := ["rocking_chair"] # what a granny will knit in: a knitting chair, as Nora does (Alex, 2026-11-30)
const METER_W := 0.5 # the hunger meter's width, m
const BENCH_SIDE := 0.7 # the first kid stands this far past the bench's end

static var on := true
var _carry_stars := {} # kid id -> the stars of what it carries (a stars.gd ledger; like `carry`, not saved)

var main: Node
var data: Dictionary = {}
var people := {} # id -> Worker
var _chairs := {} # granny id -> the Furniture she knits in (worked out from the house each tick; her record's "seat" is where it stood, for a load)
var _tick := 0.0
var _claimed := {} # animal instance id -> kid id
const BENCH_FORWARD := 0.1 # the waiting granny sits this far forward of a townsperson's bench seat
const BENCH_LIFT := 0.04 # and this much higher
var _bench_of := {} # the first granny's id -> [the bench, the end she sits at]; the first kid's -> [the bench, its far end]


func _ready() -> void:
	data = Data.load_json("workers")
	EmpireGoals.after_took = _on_took
	Game.day_started.connect(_on_day_started)


func cfg(kind: String, key: String, default: Variant) -> Variant:
	return (data.get(kind, {}) as Dictionary).get(key, default)


func line(key: String) -> String:
	var l: Variant = (data.get("lines", {}) as Dictionary).get(key, "")
	if l is Array:
		return str(l[randi() % (l as Array).size()]) if not (l as Array).is_empty() else ""
	return str(l)


static func now_h() -> float:
	return float(Game.day - 1) * 24.0 + Game.hour


## A number in 0..1 fixed for this id and question.
static func roll(id: String, what: String) -> float:
	return float(absi(("%s:%s" % [id, what]).hash()) % 10000) / 10000.0


## The state, made whole: {"next": {granny, kid}, "grannies": [...], "kids": [...],
## "made": [{design, q, fibre, who, share}], "pending": [{who, share, day}], "asked": {id: day},
## "cuts": coins her grannies took, "wages": coins paid to kids}.
func st() -> Dictionary:
	var d: Variant = Game.flags.get("workers")
	if not d is Dictionary:
		d = {}
		Game.flags["workers"] = d
	for k in ["grannies", "kids", "made", "pending"]:
		if not (d as Dictionary).get(k) is Array:
			d[k] = []
	if not (d as Dictionary).get("next") is Dictionary:
		d["next"] = {"granny": 0, "kid": 0}
	if not (d as Dictionary).get("asked") is Dictionary:
		d["asked"] = {}
	return d


func grannies() -> Array:
	return st()["grannies"]


func kids() -> Array:
	return st()["kids"]


func record(id: String) -> Dictionary:
	for g in grannies():
		if str(g["id"]) == id:
			return g
	for k in kids():
		if str(k["id"]) == id:
			return k
	return {}


# --- who's downtown ----------------------------------------------------------------------------

## The ids waiting downtown now: the next "downtown" of each kind not yet hired.
func candidates() -> Array:
	var out: Array = []
	if not unlocked():
		return out
	var h: Array = data.get("hours", [7.0, 20.0])
	if Game.hour < float(h[0]) or Game.hour >= float(h[1]):
		return out
	var down: Dictionary = data.get("downtown", {"granny": 1, "kid": 1})
	for kind in ["granny", "kid"]:
		var n0 := int((st()["next"] as Dictionary).get(kind, 0))
		for i in int(down.get(kind, 1)):
			out.append("wk_%s_%d" % [kind, n0 + i])
	return out


## Whether hired hands are about: `unlock_knits` sweaters of her own knitted after Act 1's guided part, once
## and for good (`met`), or anyone ever hired (a save from when it was Act 2).
func unlocked() -> bool:
	var s := st()
	if s.get("met", false) == true:
		return true
	var nx: Dictionary = s["next"]
	if int(nx.get("granny", 0)) > 0 or int(nx.get("kid", 0)) > 0 or not grannies().is_empty() or not kids().is_empty():
		s["met"] = true
		return true
	if Game.flag("act1_done") == true and Game.knit_xp >= unlock_knits():
		s["met"] = true
		return true
	return false


func unlock_knits() -> int:
	return int(data.get("unlock_knits", 30))


## The first of each kind waits on a park bench (the granny sitting, the kid beside it) for the lesson.
static func on_bench(id: String) -> bool:
	return index_of(id) == 0


static func kind_of(id: String) -> String:
	return "granny" if id.begins_with("wk_granny_") else "kid"


static func index_of(id: String) -> int:
	return int(id.get_slice("_", 2))


func look_of(id: String) -> String:
	if kind_of(id) == "granny":
		return str(cfg("granny", "look", "granny"))
	var looks: Array = cfg("kid", "looks", ["kid_girl", "kid_boy"])
	return str(looks[index_of(id) % looks.size()])


func name_of(id: String) -> String:
	var i := index_of(id)
	if kind_of(id) == "granny":
		var names: Array = cfg("granny", "names", ["Mabel"])
		return str(names[i % names.size()])
	var look := look_of(id)
	var all: Dictionary = cfg("kid", "names", {})
	var names2: Array = all.get(look, ["Sam"])
	var looks: Array = cfg("kid", "looks", ["kid_girl", "kid_boy"])
	return str(names2[(i / looks.size()) % names2.size()])


## Her share of each sale, for this granny: rolled between the two and rounded to 5%.
func share_of(id: String) -> float:
	var r: Array = cfg("granny", "share", [0.15, 0.3])
	var s := lerpf(float(r[0]), float(r[1]), roll(id, "share"))
	return roundf(s * 20.0) / 20.0


func skill_of(id: String) -> int:
	var r: Array = cfg("granny", "skill", [1, 3])
	return clampi(int(r[0]) + int(roll(id, "skill") * float(int(r[1]) - int(r[0]) + 1)), 1, 5)


func wage() -> int:
	return int(cfg("kid", "wage", 30))


# --- automation: fees, levels, the circle ---------------------------------------------------------

func auto(key: String, default: Variant) -> Variant:
	return (data.get("automation", {}) as Dictionary).get(key, default)


## What hiring one costs up front ("hire_fee"): the granny's on top of her chair and needles, the kid's on top of the first day's wage.
func hire_fee(kind: String) -> int:
	return int((auto("hire_fee", {}) as Dictionary).get(kind, 0))


func levels() -> Array:
	var l: Array = auto("levels", [])
	return l if not l.is_empty() else [{"price": 0, "share_cut": 0.0, "speed": 1.0}]


## Her level, 0 for a new hire.
func level_of(g: Dictionary) -> int:
	return clampi(int(g.get("level", 0)), 0, levels().size() - 1)


## Coins for her next upgrade, or -1 at the top.
func upgrade_price(g: Dictionary) -> int:
	var l := level_of(g) + 1
	return int((levels()[l] as Dictionary).get("price", 0)) if l < levels().size() else -1


## The cut every granny's share takes for each other granny she knits beside (the circle shares tips).
func circle_cut() -> float:
	return minf(float(auto("circle_cut", 0.02)) * float(maxi(0, grannies().size() - 1)), float(auto("circle_max", 0.08)))


## Her share now: what she asked for, less her level's cut and the circle's, never under the floor.
func share_now(g: Dictionary) -> float:
	var base := float(g.get("share", 0.4))
	var cut := float((levels()[level_of(g)] as Dictionary).get("share_cut", 0.0)) + circle_cut()
	return snappedf(maxf(float(auto("share_floor", 0.1)), base - cut), 0.01)


## How much quicker she is than a new hire: her level times what her own sweaters have taught her.
func speed_of(g: Dictionary) -> float:
	var lv := float((levels()[level_of(g)] as Dictionary).get("speed", 1.0))
	var xp := minf(float(auto("xp_speed", 0.01)) * float(int(g.get("made_n", 0))), float(auto("xp_max", 0.2)))
	return lv * (1.0 + xp)


func upgrade(id: String) -> bool:
	var g := record(id)
	var price := upgrade_price(g) if not g.is_empty() else -1
	if price < 0 or not Game.spend(price):
		return false
	g["level"] = level_of(g) + 1
	st()["upgrades"] = int(st().get("upgrades", 0)) + price
	var k: Dictionary = g.get("knit", {})
	if not k.is_empty(): # the sweater on her needles speeds up too
		var left := maxf(0.0, float(k["until"]) - now_h())
		var was := float((levels()[level_of(g) - 1] as Dictionary).get("speed", 1.0))
		var now := float((levels()[level_of(g)] as Dictionary).get("speed", 1.0))
		k["until"] = now_h() + left * was / maxf(now, 0.01)
	main.hud.show_toast("Granny %s is now level %d: she knits faster and takes %d%% of her sweaters' sales." % [str(g["name"]), level_of(g) + 1, int(roundf(share_now(g) * 100.0))])
	return true


## What one shipped sweater of this rarity fetches, by the data the mailbox uses: the plain price by its
## stars, or haggle ship_share of its fair face-to-face price (market_base, star_price, wants value), the more.
func ship_price(tier: String, stars := -1) -> float:
	var eco: Dictionary = Data.economy()
	var e: Dictionary = auto("estimate", {})
	var st_n := clampi(stars if stars > 0 else int(e.get("stars", 2)), 1, 5)
	var share := float((eco.get("star_price", [0.6, 0.8, 1.0, 1.5, 2.4]) as Array)[st_n - 1])
	var plain := float((eco.get("sell_prices", {}) as Dictionary).get("sweater", 70)) * share
	var fair := float((eco.get("market_base", {}) as Dictionary).get("sweater", 96)) * share * float(((eco.get("wants", {}) as Dictionary).get("value", {}) as Dictionary).get(tier, 1.0))
	return maxf(plain, fair * float((eco.get("haggle", {}) as Dictionary).get("ship_share", 0.55))) if tier != "common" else plain


## What one granny brings in a day, by the data's own estimate: {"sweaters", "gross", "hers", "net",
## "share", "hours"} at level `lv` with `made` sweaters behind her, `n` grannies in the circle, knitting
## sweaters of rarity `tier` (its usual fibre's hours), shipped. The checks and the lesson's words read it.
func estimate(lv: int, made: int, n: int, share := -1.0, tier := "common") -> Dictionary:
	var e: Dictionary = auto("estimate", {})
	var sr: Array = cfg("granny", "share", [0.3, 0.4])
	var g := {"share": share if share >= 0.0 else lerpf(float(sr[0]), float(sr[1]), 0.5), "level": lv, "made_n": made}
	var fl := str((e.get("floor", {}) as Dictionary).get(tier, "wool"))
	var hrs: Dictionary = cfg("granny", "hours", {})
	var per := float(hrs.get(fl, 4)) * float(auto("slow_start", 1.0)) / maxf(speed_of(g), 0.01)
	var sw := float(e.get("hours", 24.0)) / maxf(per, 0.01)
	var gross := sw * ship_price(tier)
	var cut := minf(float(auto("circle_cut", 0.02)) * float(maxi(0, n - 1)), float(auto("circle_max", 0.08)))
	var lvd: Dictionary = levels()[clampi(lv, 0, levels().size() - 1)]
	var sh := maxf(float(auto("share_floor", 0.1)), float(g["share"]) - float(lvd.get("share_cut", 0.0)) - cut)
	var eat := float(e.get("food_coins", 0)) * 24.0 / float(food("hours", 48))
	return {"sweaters": sw, "gross": gross, "hers": gross * sh, "net": gross * (1.0 - sh) - eat, "share": sh, "hours": per}


## A whole farm's day, shipped: `herd` {species: how many penned}, `grannies` at level `lv`, `kids`.
## Each animal gives its yarn once its coat is back (regrow_days; a wild sheep one lamb wool, "flock" sheep two), a kid shears
## at most shears_a_day, a granny knits a fibre with two lamb wool (its rarity, 70% the fibre's) or
## three lamb wool, and what she can't knit waits. Returns {"shears", "kids_need", "sweaters", "grannies_need", "gross", "shares", "wages", "food", "net", "by_tier"}.
func farm_day(herd: Dictionary, n_grannies: int, lv: int, n_kids: int) -> Dictionary:
	var animals: Dictionary = main.wildlife.data.get("animals", {}) if main.wildlife else {}
	var shears := 0.0
	var wool := 0.0
	var fibre := {} # tier -> units a day
	for sp in herd:
		var info: Dictionary = animals.get(sp, {})
		var per := float(herd[sp]) / maxf(1.0, float(info.get("regrow_days", 1)))
		shears += per
		var f := str(info.get("fibre", "wool"))
		if f == "wool" or f == "":
			# a combed wild sheep gives one lamb wool (wildlife.combed); only the flock's own sheep, "flock" here,
			# are shorn for two (review 2026-12-09, economy 5: this counted two for every sheep)
			wool += per * (2.0 if sp == "flock" else 1.0)
		else:
			var t := str(info.get("tier", "common"))
			fibre[t] = float(fibre.get(t, 0.0)) + per
	var done := minf(1.0, float(n_kids * shears_a_day()) / maxf(shears, 0.01)) # what the kids get round to
	wool *= done
	var by_tier := {}
	var count := 0.0
	var hours_need := 0.0
	var tiers: Array = Tiers.IDS.duplicate()
	tiers.reverse()
	for t in tiers: # the rarest fibre first, two lamb wool each
		var u := minf(float(fibre.get(t, 0.0)) * done, wool / 2.0)
		if u <= 0.0:
			continue
		wool -= u * 2.0
		var lower: String = Tiers.IDS[maxi(0, Tiers.IDS.find(t) - 1)]
		by_tier[t] = float(by_tier.get(t, 0.0)) + u * 0.7
		by_tier[lower] = float(by_tier.get(lower, 0.0)) + u * 0.3
		count += u
		hours_need += u * float(estimate(lv, 20, n_grannies, -1.0, t)["hours"])
	var plain := wool / 3.0
	by_tier["common"] = float(by_tier.get("common", 0.0)) + plain
	count += plain
	hours_need += plain * float(estimate(lv, 20, n_grannies)["hours"])
	var can := minf(1.0, float(n_grannies) * 24.0 / maxf(hours_need, 0.01)) # what the grannies get round to
	var gross := 0.0
	for t in by_tier:
		gross += float(by_tier[t]) * can * ship_price(str(t))
	var sh := float(estimate(lv, 20, n_grannies)["share"])
	var e: Dictionary = auto("estimate", {})
	var eat := float(n_grannies + n_kids) * float(e.get("food_coins", 0)) * 24.0 / float(food("hours", 48))
	var wages := float(n_kids * wage())
	return {"shears": shears, "kids_need": ceili(shears / float(shears_a_day())), "sweaters": count * can, "grannies_need": ceili(hours_need / 24.0),
		"gross": gross, "shares": gross * sh, "wages": wages, "food": eat, "net": gross * (1.0 - sh) - wages - eat, "by_tier": by_tier}


# --- a chair of her own, indoors -------------------------------------------------------------------

func indoors(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	return main.interior_rect().has_point(q) or main.builder.indoors(q)


## Every chair a granny could knit in: Nora's knitting chairs (rocking chairs) that stand inside a house of hers.
func seats() -> Array:
	return main.furniture.filter(func(f): return is_instance_valid(f) and not f.is_queued_for_deletion() and str(f.item_id) in SEAT_IDS and indoors(f.global_position))


func chair_of(id: String):
	var f = _chairs.get(id)
	return f if f != null and is_instance_valid(f) else null


## The granny (her Worker) who knits in this chair, or null.
func sitter(f):
	for id in _chairs:
		if _chairs[id] == f and people.has(id) and is_instance_valid(people[id]):
			return people[id]
	return null


func free_seats() -> Array:
	return seats().filter(func(f): return not _chairs.values().has(f))


## Whether another granny could be seated: a free chair for her and one left over for Nora.
func can_seat() -> bool:
	return free_seats().size() >= 2


## Who sits where, worked out from the chairs in the house: a granny keeps her chair while it stands
## indoors (wherever it's moved), finds it again after a load by where it stood, and one without takes
## a free chair while that leaves one for Nora (the last placed first, so Gran's own stays hers).
func _assign_seats() -> void:
	var all := seats()
	var taken: Array = []
	for g in grannies():
		var id := str(g["id"])
		var f = _chairs.get(id)
		if f != null and (not is_instance_valid(f) or not all.has(f) or taken.has(f)):
			f = null
		if f == null and g.get("seat") is Array:
			for c in all:
				if not taken.has(c) and Vector2(c.global_position.x - float(g["seat"][0]), c.global_position.z - float(g["seat"][1])).length() < 0.3:
					f = c
					break
		if f != null:
			taken.append(f)
			_chairs[id] = f
		else:
			_chairs.erase(id)
	for g in grannies():
		var id := str(g["id"])
		if not _chairs.has(id):
			var free := all.filter(func(c): return not taken.has(c))
			if free.size() < 2:
				break
			_chairs[id] = free[free.size() - 1]
			taken.append(free[free.size() - 1])
	for id in _chairs.keys():
		if record(id).is_empty():
			_chairs.erase(id)
	for g in grannies():
		var f = _chairs.get(str(g["id"]))
		if f != null:
			g["seat"] = [f.global_position.x, f.global_position.z]
		else:
			g.erase("seat")


## Where a granny without a chair waits: by Nora's front door.
func _wait_spot() -> Vector3:
	var r: Rect2 = main.interior_rect()
	return main._open_near(Vector3(r.get_center().x, 0, r.end.y + 2.6), 3.0)


func _seat_yaw(f) -> float:
	var fr: Vector3 = f.front()
	return atan2(fr.x, fr.z)


## Puts each hired granny where she belongs: walking to her chair, in it (wherever it's moved), or waiting.
func _place_grannies() -> void:
	for g in grannies():
		var w = people.get(str(g["id"]))
		if w == null or not is_instance_valid(w):
			continue
		var f = chair_of(w.vid)
		if f == null:
			if w.state != "waiting":
				var spot := _wait_spot()
				w.anim_override = ""
				w.rest_yaw = null
				if w.state == "seated" or w.global_position.distance_to(main.player.global_position) > CULL:
					w.settle_at(spot)
				else:
					w.walk_to(spot, main._find_path(w.position, spot))
				w.state = "waiting"
			continue
		var seat: Vector3 = main._seat_point(f)
		if w.state == "seated":
			if w.global_position.distance_to(seat) > 0.05 or w.rest_yaw == null or absf(angle_difference(float(w.rest_yaw), _seat_yaw(f))) > 0.01:
				_seat(w)
			continue
		var stand: Vector3 = main._stand_point(f)
		stand.y = 0.0
		if w.state == "to_seat" and _secs() < float(w.get_meta("seat_by", 0.0)):
			continue
		var path: Array = main._find_path(w.position, stand)
		if w.state == "to_seat" or path.is_empty() or _arrived_xz(w, stand) or w.global_position.distance_to(main.player.global_position) > CULL:
			_seat(w) # there, or too far off to be watched walking, or no way through: she's in her chair
			continue
		w.anim_override = ""
		w.rest_yaw = null
		w.walk_to(stand, path)
		w.state = "to_seat"
		w.set_meta("seat_by", _secs() + 6.0 + w.position.distance_to(stand) / maxf(0.3, float(w.walk_speed)) * 1.5)


# --- the wardrobes -------------------------------------------------------------------------------

func wardrobes() -> int:
	var n := 0
	for f in main.furniture:
		if is_instance_valid(f) and str(f.item_id) == "wardrobe":
			n += 1
	return n


func capacity() -> int:
	return wardrobes() * int((data.get("wardrobe", {}) as Dictionary).get("holds", 10))


func room() -> int:
	return capacity() - Game.sweaters.size()


# --- the loop ----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = TICK
	if not on or main.title_on:
		return
	sync()
	_place_grannies()
	_hunger_all()
	_knit_all()
	_reconcile()
	for id in people:
		var w = people[id]
		if not w.hired:
			_wander(w)
		elif w.kind == "kid":
			_kid_step(w)
	_cull()
	_meters()


## Builds and frees the nodes so they match the state: the candidates downtown and every hired hand; and who sits in which chair.
func sync() -> void:
	_assign_seats()
	var want := {}
	for id in candidates():
		want[id] = false
	for g in grannies():
		want[str(g["id"])] = true
	for k in kids():
		want[str(k["id"])] = true
	for id in people.keys():
		if not want.has(id) or not is_instance_valid(people[id]):
			if is_instance_valid(people[id]):
				_release(people[id])
				_unbench(people[id])
				people[id].queue_free()
			people.erase(id)
	for id in want:
		if not people.has(id):
			people[id] = _spawn(id, want[id])
		elif want[id] and not people[id].hired: # hired while standing downtown
			_unbench(people[id])
			people[id].hired = true


func _spawn(id: String, hired: bool):
	var kind := kind_of(id)
	var w = Worker.new()
	w.crew = self
	w.kind = kind
	w.look = look_of(id)
	w.hired = hired
	w.walk_speed = float(cfg(kind, "walk_speed", w.WALK_SPEED))
	var at := _town_spot() if not hired else _home_of(id)
	w.setup(id, name_of(id), "", "", at, {"model": w.look, "scale": float(cfg(kind, "scale", 1.0))})
	w.job = str(cfg("granny", "title", "Granny")) if kind == "granny" else ""
	if w.tag:
		w.tag.text = w.display_name()
	main.add_child(w)
	if hired:
		if kind == "granny":
			if chair_of(id) != null:
				_seat(w)
		else:
			w.settle_at(_kid_spot(w))
			w.state = "idle"
	else:
		w.roam = Vector2(2.5, 2.5)
		w.wander_at = _secs() + randf_range(25.0, 60.0)
		if on_bench(id):
			_keep_on_bench(w)
	return w


# --- the park bench (the first granny and kid, for the lesson) -------------------------------------

## The bench the first granny waits on: a long bench in Maple Grove, the one nearest the town's middle
## with an end nobody else has; null with no bench (she then strolls like the rest).
func meet_bench() -> Array:
	var tf = main.townsfolk
	if tf == null:
		return []
	for id in _bench_of:
		var b: Array = _bench_of[id]
		if kind_of(str(id)) == "granny" and b[0] != null and is_instance_valid(b[0]):
			return b
	var mid: Vector2 = Town.TOWN.get_center()
	var best: Array = []
	var bd := INF
	for f in tf.benches():
		var ends: Array = tf.bench_ends(f)
		if ends.size() < 2:
			continue
		for e in ends:
			var who = tf._benches.get(tf._bench_key(f, float(e)))
			if who != null and is_instance_valid(who) and not (who in people.values()):
				continue
			var d := Vector2(f.global_position.x, f.global_position.z).distance_to(mid)
			if d < bd:
				bd = d
				best = [f, float(e)]
			break
	return best


## Sits the first granny on the bench (or stands the first kid beside it), and keeps her there.
func _keep_on_bench(w) -> void:
	var b := meet_bench()
	if b.is_empty():
		_bench_of.erase(w.vid)
		return
	var f = b[0]
	var end := float(b[1])
	var tf = main.townsfolk
	var side: Vector3 = f.front().cross(Vector3.UP).normalized()
	var fr: Vector3 = f.front()
	if w.kind == "granny":
		_bench_of[w.vid] = [f, end]
		tf._benches[tf._bench_key(f, end)] = w
		# her full skirt sat through the boards and the backrest at the townsfolk's seat (Alex, 2026-12-07): a little
		# forward and up, so it lies on the seat
		var seat: Vector3 = tf.bench_seat(f, end) + fr * BENCH_FORWARD + Vector3(0, BENCH_LIFT, 0)
		if w.state != "bench" or w.global_position.distance_to(seat) > 0.05:
			w.settle_at(seat)
			w.rotation.y = atan2(fr.x, fr.z)
			w.rest_yaw = atan2(fr.x, fr.z)
			w.anim_override = "SitIdle"
			w.state = "bench"
	else:
		_bench_of[w.vid] = [f, -end]
		var at: Vector3 = f.global_position + side * (-end / absf(end) if end != 0.0 else 1.0) * (float(f.info().get("size", [1.6, 0.6])[0]) * 0.5 + BENCH_SIDE) + fr * 0.6
		at = main._open_near(Vector3(at.x, 0, at.z), 2.0)
		if w.state != "bench" or Vector2(w.position.x - at.x, w.position.z - at.z).length() > 0.3:
			w.settle_at(at)
			var to: Vector3 = tf.bench_seat(f, end) - at
			w.rotation.y = atan2(to.x, to.z)
			w.rest_yaw = atan2(to.x, to.z)
			w.state = "bench"


## Up off the bench: the seat is free again and she stands in front of it, on open ground.
func _unbench(w) -> void:
	if w == null or not is_instance_valid(w) or not _bench_of.has(w.vid):
		return
	var b: Array = _bench_of[w.vid]
	_bench_of.erase(w.vid)
	var tf = main.townsfolk
	if tf != null:
		for k in tf._benches.keys():
			if tf._benches[k] == w:
				tf._benches.erase(k)
	if w.state == "bench":
		if w.anim_override == "SitIdle":
			w.anim_override = ""
		if w.kind == "granny" and b[0] != null and is_instance_valid(b[0]) and tf != null:
			w.settle_at(tf.bench_stand(b[0], float(b[1])))
		w.position.y = 0.0
		w.rest_yaw = null
		w.state = "idle"


func _secs() -> float:
	return Time.get_ticks_msec() / 1000.0


func _wander(w) -> void:
	if _bench_of.has(w.vid):
		_keep_on_bench(w)
		return
	if _secs() < w.wander_at or main.story.is_playing():
		return
	w.wander_at = _secs() + randf_range(40.0, 90.0)
	var to := _town_spot()
	w.walk_to(to, main._find_path(w.position, to))


## A spot in town she could walk to, outdoors (as townsfolk.gd's town_spot()).
func _town_spot() -> Vector3:
	var r: Rect2 = Town.TOWN
	for _i in 40:
		var q := Vector3(randf_range(r.position.x, r.end.x), 0, randf_range(r.position.y, r.end.y))
		if main._walkable(main._cell(q)) and not _in_shop(q):
			return q
	return Vector3(Town.TOWN_ARRIVE)


func _in_shop(q: Vector3) -> bool:
	for id in Interiors.shops:
		var s = Interiors.shops[id]
		if s.node and is_instance_valid(s.node):
			var local: Vector3 = (s.node as Node3D).global_transform.affine_inverse() * q
			var half: Vector2 = s.size * 0.5
			if absf(local.x) < half.x and absf(local.z) < half.y:
				return true
	return false


func _home_of(id: String) -> Vector3:
	var r := record(id)
	if kind_of(id) == "granny":
		var f = chair_of(id)
		return main._stand_point(f) * Vector3(1, 0, 1) if f != null else _wait_spot()
	return _pen_side(0)


func _cull() -> void:
	var p: Vector3 = main.player.global_position
	for id in people:
		var w = people[id]
		var near: bool = w.global_position.distance_to(p) < CULL
		w.visible = near or w.hired
		if not w.hired:
			w.process_mode = Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED


func _release(w) -> void:
	if w.animal and is_instance_valid(w.animal):
		_claimed.erase(w.animal.get_instance_id())
	w.animal = null


# --- the menus ---------------------------------------------------------------------------------

func _row(id: String, label: String, enabled := true) -> Dictionary:
	return {"id": id, "label": label, "enabled": enabled}


func actions(w) -> Array:
	if w == null:
		return []
	if not w.hired:
		var rows := [_row("talk", "Talk")]
		var asked := (st()["asked"] as Dictionary).has(w.vid)
		if w.kind == "granny":
			if not asked:
				rows.append(_row("ask", "Ask her to knit for you"))
			else:
				var pct := int(roundf(share_of(w.vid) * 100.0))
				var fee := hire_fee("granny")
				if not can_seat():
					rows.append(_row("hire", "Hire %s  (she needs a knitting chair of her own in your house)" % w.title, false))
				else:
					var r := _row("hire", "Hire %s  (%dc up front, then %d%% of her sweaters' sales)" % [w.title, fee, pct], Game.coins >= fee)
					if Game.coins < fee:
						r["hint"] = "Need %dc more" % (fee - Game.coins)
					rows.append(r)
		else:
			if not asked:
				rows.append(_row("ask", "Ask %s to mind your animals" % w.title))
			else:
				var cost := hire_fee("kid") + wage()
				var r2 := _row("hire", "Hire %s  (%dc up front with today's pay, then %dc a day)" % [w.title, cost, wage()], Game.coins >= cost)
				if Game.coins < cost:
					r2["hint"] = "Need %dc more" % (cost - Game.coins)
				rows.append(r2)
		return rows
	if w.kind == "granny":
		return _granny_rows(w)
	var status := "Minding your animals"
	match str(w.state):
		"to_animal", "working":
			status = "Shearing"
		"carrying":
			var g := record(w.for_granny)
			status = "Taking yarn to %s" % ("Granny " + str(g.get("name", "")) if not g.is_empty() else "your basket")
	var kr := record(w.vid)
	if shorn_today(kr) >= shears_a_day():
		status = "Done for today (%d of %d shorn)" % [shorn_today(kr), shears_a_day()]
	if hungry(kr):
		status = "Too hungry to work"
	var st_row := _row("noop", status, false)
	st_row["hint"] = "%d of %d shorn today · collects from %s · brings it to %s" % [shorn_today(kr), shears_a_day(), _only_label(str(kr.get("only", ""))), _to_label(str(kr.get("to", "")))]
	return [st_row] + _feed_rows(w, kr) + _assign_rows(kr) + [_row("talk", "Talk"), _row("dismiss", "Send %s home" % w.title)]


# --- directing a kid (Alex, 2026-12-06: "you can direct the kids to collect from specific animals") ----

## The kinds of animal she has that a kid could be sent to: "sheep" for her flock (and penned wild sheep), else each penned species.
func herd_kinds() -> Array:
	var out: Array = []
	if not main.sheep_list.is_empty():
		out.append("sheep")
	if main.wildlife:
		for a in main.wildlife.penned():
			if is_instance_valid(a) and not out.has(str(a.species)):
				out.append(str(a.species))
	return out


func _kind_of_animal(a: Node3D) -> String:
	return str(a.species) if "species" in a and str(a.species) != "" else "sheep"


func _only_label(sp: String) -> String:
	if sp == "":
		return "any animal"
	if sp == "sheep":
		return "the sheep"
	var info: Dictionary = (main.wildlife.data.get("animals", {}) as Dictionary).get(sp, {}) if main.wildlife else {}
	return "the " + str(info.get("name", sp)).to_lower() + "s"


func _to_label(gid: String) -> String:
	if gid == "" or record(gid).is_empty():
		return "whichever granny needs it"
	return "Granny " + str(record(gid)["name"])


func _assign_rows(kr: Dictionary) -> Array:
	var rows: Array = []
	var only := str(kr.get("only", ""))
	for sp in [""] + herd_kinds():
		var r := _row("kid_only:" + str(sp), "Collect from " + _only_label(str(sp)) + ("  (now)" if only == str(sp) else ""), only != str(sp))
		r["group"] = "Collect from…"
		rows.append(r)
	var to := str(kr.get("to", ""))
	for gid in [""] + grannies().map(func(g): return str(g["id"])):
		var r2 := _row("kid_to:" + str(gid), "Bring it to " + _to_label(str(gid)) + ("  (now)" if to == str(gid) else ""), to != str(gid))
		r2["group"] = "Bring it to…"
		rows.append(r2)
	return rows


func shears_a_day() -> int:
	return int(cfg("kid", "shears_a_day", 8))


## How many animals this kid has shorn or combed today.
func shorn_today(kr: Dictionary) -> int:
	var t: Variant = kr.get("today", {})
	return int((t as Dictionary).get("n", 0)) if t is Dictionary and int((t as Dictionary).get("day", -1)) == Game.day else 0


func _count_shear(kr: Dictionary) -> void:
	kr["today"] = {"day": Game.day, "n": shorn_today(kr) + 1}


func _granny_rows(w) -> Array:
	var g := record(w.vid)
	var rows: Array = []
	var k: Dictionary = g.get("knit", {})
	if not k.is_empty():
		var a := float(k["from"])
		var b := float(k["until"])
		var r := _row("noop", "Knitting a %s sweater" % _fibre_label(str(k["fibre"])), false)
		r["progress"] = clampf((now_h() - a) / maxf(b - a, 0.01), 0.0, 1.0)
		r["hint"] = "%d hours to go" % ceili(maxf(0.0, b - now_h()))
		rows.append(r)
	elif not (g.get("done", []) as Array).is_empty():
		rows.append(_row("noop", "A sweater waits: your wardrobes are full (%d of %d)" % [Game.sweaters.size(), capacity()], false))
	else:
		rows.append(_row("noop", "No needles: she can't knit without a pair" if not has_needles(g) else "Out of yarn: give her 3 lamb wool", false))
	if hungry(g):
		rows[0] = _row("noop", "Too hungry to knit: bring her something to eat", false)
	var lv := _row("noop", "Level %d of %d  ·  takes %d%%  ·  a lamb wool sweater every %.1f h" % [level_of(g) + 1, levels().size(), int(roundf(share_now(g) * 100.0)), knit_hours("", g)], false)
	lv["hint"] = "Her share falls and she quickens as she levels up, knits, and works beside more grannies"
	rows.append(lv)
	var up := upgrade_price(g)
	if up >= 0:
		var nxt: Dictionary = levels()[level_of(g) + 1]
		var ur := _row("upgrade", "Upgrade her to level %d  (%dc): %d%% quicker, a smaller share" % [level_of(g) + 2, up, int(roundf((float(nxt.get("speed", 1.0)) / float((levels()[level_of(g)] as Dictionary).get("speed", 1.0)) - 1.0) * 100.0))], Game.coins >= up)
		if Game.coins < up:
			ur["hint"] = "Need %dc more" % (up - Game.coins)
		rows.append(ur)
	if not has_needles(g):
		rows.append(_row("needles", "Buy her a pair of needles  (%dc)" % needles_price(), Game.coins >= needles_price()))
	rows.append_array(_feed_rows(w, g))
	var cap := int(cfg("granny", "yarn_cap", 12))
	var wool := int(g.get("wool", 0))
	rows.append(_row("give_wool", "Give her 3 lamb wool  (she has %d)" % wool, Game.has_item("wool", 3) and wool + 3 <= cap))
	var n := mini(Game.count("wool"), cap - wool)
	if n > 3:
		rows.append(_row("give_all", "Give her %d lamb wool" % n))
	for f in main.wildlife.fibres():
		if Game.count(f) > 0 and f != "wool":
			rows.append(_row("give_fibre:" + str(f), "Give her %s  (knits a likely %s)" % [main.wildlife.item_name(f), Tiers.name_of(Tiers.of_fibre(str(f)))]))
	rows.append(_row("talk", "Talk"))
	rows.append(_row("dismiss", "Let her go"))
	return rows


func _fibre_label(f: String) -> String:
	return "lamb wool" if f == "" or f == "wool" else main.wildlife.item_name(f).to_lower()


func action(w, id: String) -> void:
	if w == null:
		return
	if w.state != "seated" and w.state != "bench": # in her rocking chair (or on the bench) she stays facing the way it does
		w.face_point(main.player.position, 6.0)
	var who: String = w.look
	match id:
		"talk":
			var key := "%s_%s" % [w.kind, "hello" if not w.hired else ("working" if w.kind == "kid" or not (record(w.vid).get("knit", {}) as Dictionary).is_empty() else "idle")]
			if not w.hired and w.kind == "granny" and w.state == "bench":
				key = "granny_bench"
			if w.hired and hungry(record(w.vid)):
				key = "%s_hungry" % w.kind
			elif w.hired and w.kind == "granny" and not has_needles(record(w.vid)):
				key = "granny_no_needles"
			main.hud.show_dialogue(w.display_name(), -1, line(key), who)
		"ask":
			(st()["asked"] as Dictionary)[w.vid] = Game.day
			var t := line("%s_fee" % w.kind).replace("{share}", str(int(roundf(share_of(w.vid) * 100.0)))).replace("{wage}", str(wage())).replace("{fee}", str(hire_fee(w.kind)))
			main.hud.show_dialogue(w.display_name(), -1, t, who)
		"hire":
			if w.kind == "granny":
				hire_granny(w.vid)
			else:
				hire_kid(w.vid)
			if w.hired:
				main.hud.show_dialogue(w.display_name(), -1, line("%s_hired" % w.kind), who)
		"give_wool":
			give(w.vid, "wool", 3)
		"give_all":
			give(w.vid, "wool", mini(Game.count("wool"), int(cfg("granny", "yarn_cap", 12)) - int(record(w.vid).get("wool", 0))))
		"dismiss":
			main.hud.show_dialogue(w.display_name(), -1, line("%s_bye" % w.kind), who)
			dismiss(w.vid)
		"upgrade":
			upgrade(w.vid)
		"needles":
			if give_needles(w.vid):
				main.hud.show_dialogue(w.display_name(), -1, line("granny_needles"), who)
		_:
			if id.begins_with("kid_only:"):
				record(w.vid)["only"] = id.get_slice(":", 1)
				main.hud.show_toast("%s will collect from %s." % [w.title, _only_label(id.get_slice(":", 1))])
			elif id.begins_with("kid_to:"):
				record(w.vid)["to"] = id.get_slice(":", 1)
				main.hud.show_toast("%s will bring it to %s." % [w.title, _to_label(id.get_slice(":", 1))])
			elif id.begins_with("feed:"):
				if feed(w.vid, id.get_slice(":", 1)):
					main.hud.show_dialogue(w.display_name(), -1, line("%s_fed" % w.kind), who)
			elif id.begins_with("give_fibre:"):
				give(w.vid, id.get_slice(":", 1), 1)


# --- hiring --------------------------------------------------------------------------------------

func hire_granny(id: String) -> bool:
	if not record(id).is_empty():
		return false
	if not can_seat():
		return false
	if not Game.spend(hire_fee("granny")):
		return false
	st()["fees"] = int(st().get("fees", 0)) + hire_fee("granny")
	if people.has(id):
		_unbench(people[id])
	grannies().append({"id": id, "name": name_of(id), "share": share_of(id), "skill": skill_of(id),
		"wool": 0, "fibres": {}, "knit": {}, "done": [], "day": Game.day, "needles": false, "fed_at": now_h(), "level": 0, "made_n": 0})
	_next("granny")
	sync()
	var w = people.get(id)
	if w:
		w.hired = true
	_place_grannies()
	main.hud.show_toast("Granny %s will knit for you (%dc paid), in a knitting chair of her own in your house. She needs a pair of needles and lamb wool." % [name_of(id), hire_fee("granny")])
	return true


func hire_kid(id: String) -> bool:
	if not record(id).is_empty() or not Game.spend(wage() + hire_fee("kid")):
		return false
	st()["wages"] = int(st().get("wages", 0)) + wage()
	st()["fees"] = int(st().get("fees", 0)) + hire_fee("kid")
	if people.has(id):
		_unbench(people[id])
	kids().append({"id": id, "name": name_of(id), "look": look_of(id), "paid": Game.day, "day": Game.day, "fed_at": now_h()})
	_next("kid")
	sync()
	var w = people.get(id)
	if w:
		w.hired = true
		w.state = "returning"
		var spot := _kid_spot(w)
		w.dest = spot
		w.walk_to(spot, main._find_path(w.position, spot))
	main.hud.show_toast("%s will mind your animals for %dc a day." % [name_of(id), wage()])
	return true


func _next(kind: String) -> void:
	var nx: Dictionary = st()["next"]
	nx[kind] = int(nx.get(kind, 0)) + 1


func dismiss(id: String) -> void:
	var g := record(id)
	if g.is_empty():
		return
	if kind_of(id) == "granny":
		Game.add_item("wool", int(g.get("wool", 0)))
		for f in (g.get("fibres", {}) as Dictionary):
			Game.add_item(str(f), int(g["fibres"][f]))
		if Stars.on and not _stars_of(g).is_empty(): # and its stars with it
			for item in _stars_of(g).keys():
				Stars.clamp_to(_stars_of(g), str(item), _yarn_count(g, str(item)))
			Stars.merge(_stars_of(g), Game.yarn_stars())
		var k: Dictionary = g.get("knit", {})
		if not k.is_empty(): # the yarn on her needles comes back too
			var ks := int(k.get("star", 1))
			if str(k["fibre"]) != "":
				Game.add_item("wool", 2)
				Game.add_starred(str(k["fibre"]), 1, ks)
			else:
				Game.add_item("wool", 2)
				Game.add_starred("wool", 1, ks)
		for d in (g.get("done", []) as Array):
			_deposit(g, d, true)
		grannies().erase(g)
	else:
		for f in (people[id].carry if people.has(id) else {}):
			Game.add_item(str(f), int(people[id].carry[f]))
		_unload_stars(id, Game.yarn_stars())
		kids().erase(g)
	sync()


# --- the grannies' knitting ----------------------------------------------------------------------

func give(id: String, item: String, n: int) -> bool:
	var g := record(id)
	if g.is_empty() or n <= 0 or not Game.has_item(item, n):
		return false
	if Stars.on and Game.flags.has("yarn_stars"):
		Stars.move_best(Game.yarn_stars(), _stars_of(g), item, Game.count(item), n) # she gets Nora's best first, stars and all (stars.gd)
	Game.take_item(item, n)
	_add_yarn(g, item, n)
	main.audio.play("ui_click")
	main.hud.show_toast("Granny %s: %s" % [str(g["name"]), _yarn_text(g)])
	_knit_all()
	return true


func _add_yarn(g: Dictionary, item: String, n: int) -> void:
	if item == "wool":
		g["wool"] = int(g.get("wool", 0)) + n
	else:
		var fb: Dictionary = g.get("fibres", {})
		fb[item] = int(fb.get(item, 0)) + n
		g["fibres"] = fb


## The stars her yarn carries: a ledger like the bag's (stars.gd), kept in her record.
func _stars_of(g: Dictionary) -> Dictionary:
	if not (g.get("stars", null) is Dictionary):
		g["stars"] = {}
	return g["stars"]


func _yarn_count(g: Dictionary, item: String) -> int:
	return int(g.get("wool", 0)) if item == "wool" else int((g.get("fibres", {}) as Dictionary).get(item, 0))


func _yarn_text(g: Dictionary) -> String:
	var parts := ["%d lamb wool" % int(g.get("wool", 0))]
	var ws := Stars.summary(_stars_of(g), "wool", int(g.get("wool", 0)))
	if ws != "":
		parts[0] += " (%s)" % ws
	for f in (g.get("fibres", {}) as Dictionary):
		if int(g["fibres"][f]) > 0:
			var fs := Stars.summary(_stars_of(g), str(f), int(g["fibres"][f]))
			parts.append("%d %s%s" % [int(g["fibres"][f]), main.wildlife.item_name(f).to_lower(), (" (%s)" % fs) if fs != "" else ""])
	return "she has " + ", ".join(parts)


## Game hours a sweater of this fibre takes her: the data's hours for the fibre, times `slow_start`, over her speed (speed_of()).
func knit_hours(fibre: String, g: Dictionary = {}) -> float:
	var hrs: Dictionary = cfg("granny", "hours", {})
	var key := "wool" if fibre == "" or fibre == "wool" else str(main.wildlife.knit_floor(fibre))
	var base := float(hrs.get(key, 8)) * float(auto("slow_start", 1.0))
	return snappedf(base / maxf(speed_of(g), 0.01), 0.1) if not g.is_empty() else snappedf(base, 0.1)


## Finishes what's due and starts what she has the yarn for, for every granny.
func _knit_all() -> void:
	for g in grannies():
		var k: Dictionary = g.get("knit", {})
		_account(g) # hungry hours first, so a sweater that waited isn't finished by them
		if not k.is_empty() and now_h() >= float(k["until"]):
			(g["done"] as Array).append({"q": int(k["q"]), "tier": str(k.get("tier", Tiers.of_fibre(str(k["fibre"])))), "fibre": str(k["fibre"])})
			g["knit"] = {}
		var done: Array = g.get("done", [])
		while not done.is_empty() and room() > 0:
			_deposit(g, done.pop_front())
		if (g.get("knit", {}) as Dictionary).is_empty() and done.is_empty() and has_needles(g) and not hungry(g) and chair_of(str(g["id"])) != null:
			_start(g)
		var w = people.get(str(g["id"]))
		if w and w.state == "seated":
			w.anim_override = "SitKnit" if not (g.get("knit", {}) as Dictionary).is_empty() and not hungry(g) else "SitIdle"


func _start(g: Dictionary) -> void:
	var wool := int(g.get("wool", 0))
	var fb: Dictionary = g.get("fibres", {})
	var best := ""
	for f in fb:
		if int(fb[f]) > 0 and (best == "" or main.wildlife.knit_floor(f) > main.wildlife.knit_floor(best)):
			best = str(f)
	var led := _stars_of(g)
	var star := 1 # the best-starred unit that goes in (stars.gd): it comes back if she's let go
	var units: Array = [] # she knits like the knit menu's autopilot (2026-12-03): the units' average stars, the tier rule
	if best != "" and wool >= 2:
		star = Stars.take_best(led, best, int(fb[best]))
		fb[best] = int(fb[best]) - 1
		if int(fb[best]) <= 0:
			fb.erase(best)
		units.append({"id": best, "stars": star})
		for x in _plainest(led, "wool", wool, 2):
			units.append({"id": "wool", "stars": x})
		g["wool"] = wool - 2
	elif wool >= 3:
		best = ""
		star = Stars.take_best(led, "wool", wool)
		units.append({"id": "wool", "stars": star})
		for x in _plainest(led, "wool", wool - 1, 2):
			units.append({"id": "wool", "stars": x})
		g["wool"] = wool - 3
	else:
		return
	Stars.clamp_to(led, "wool", int(g["wool"])) # the rest of it is her plainest wool
	var seq := int(g.get("knits", 0)) + 1
	g["knits"] = seq
	var tier := KnitCraft.roll_tier(KnitCraft.tier_odds(units), "granny:%s:%d" % [str(g["id"]), seq])
	g["knit"] = {"fibre": best, "q": KnitCraft.stars_of(units), "tier": tier, "star": star, "from": now_h(), "until": now_h() + knit_hours(best, g)}


## The stars of the `n` plainest units of a stack of `total` in a ledger (plain ones are one star).
static func _plainest(led: Dictionary, id: String, total: int, n: int) -> Array:
	var out: Array = []
	var plain := maxi(0, total - Stars.tracked(led, id))
	var r: Array = Stars._row(led, id).duplicate()
	for k in n:
		if plain > 0:
			plain -= 1
			out.append(1)
			continue
		var got := 1
		for i in r.size():
			if int(r[i]) > 0:
				r[i] = int(r[i]) - 1
				got = i + 2
				break
		out.append(got)
	return out


## Hangs a finished sweater in her wardrobe (over the cap only when a granny is let go) and remembers whose it is.
func _deposit(g: Dictionary, d: Dictionary, quiet := false) -> void:
	var q := int(d["q"])
	var fibre := str(d["fibre"])
	var tier := str(d.get("tier", Tiers.of_fibre(fibre)))
	var design := Sweaters.design_for(tier, randi())
	Game.add_sweater(q, design, tier)
	if fibre != "":
		Game.sweater_fibres[Game.sweater_fibres.size() - 1] = fibre
	Game.wardrobe[design] = maxi(q, int(Game.wardrobe.get(design, 0)))
	(st()["made"] as Array).append({"design": design, "q": q, "tier": tier, "fibre": fibre, "who": str(g["id"]), "share": share_now(g)})
	g["made_n"] = int(g.get("made_n", 0)) + 1
	st()["made_total"] = int(st().get("made_total", 0)) + 1
	if not quiet:
		main.audio.play("journal")
		main.hud.show_toast("Granny %s finished a %s %s sweater. It's in your wardrobe (%d of %d)." % [str(g["name"]), Tiers.label(tier, q), _fibre_label(fibre), Game.sweaters.size(), capacity()])


# --- needles and food ----------------------------------------------------------------------------

func needles_price() -> int:
	return int((data.get("needles", {}) as Dictionary).get("price", 40))


## A granny hired before needles were hers to buy has a pair already.
func has_needles(g: Dictionary) -> bool:
	return bool(g.get("needles", true))


func give_needles(id: String) -> bool:
	var g := record(id)
	if g.is_empty() or has_needles(g) or not Game.spend(needles_price()):
		return false
	g["needles"] = true
	main.audio.play("ui_click")
	_knit_all()
	return true


func food(key: String, default: Variant) -> Variant:
	return (data.get("food", {}) as Dictionary).get(key, default)


## How full a hired hand is, 1 just fed to 0 hungry: a belly lasts "food" "hours" game hours.
func fullness(rec: Dictionary) -> float:
	if rec.is_empty():
		return 1.0
	var span := maxf(1.0, float(food("hours", 48.0)))
	return clampf(1.0 - (now_h() - float(rec.get("fed_at", now_h()))) / span, 0.0, 1.0)


func hungry(rec: Dictionary) -> bool:
	return not rec.is_empty() and fullness(rec) <= 0.0


## The foods in her bag a hired hand will take: [item id, how much of a belly it fills].
func foods_held() -> Array:
	var out: Array = []
	var foods: Dictionary = food("foods", {"pastry": 1.0, "pumpkin": 1.0, "turnip": 0.5})
	for f in foods:
		if Game.count(str(f)) > 0:
			out.append([str(f), float(foods[f])])
	return out


func _feed_rows(w, rec: Dictionary) -> Array:
	var rows: Array = []
	var full := fullness(rec)
	var who: String = "her" if w.kind == "granny" or w.look == "kid_girl" else "him"
	if full > float(food("full_at", 0.9)):
		return rows
	var held := foods_held()
	for f in held:
		rows.append(_row("feed:" + str(f[0]), "Give %s a %s  (fed %d%%)" % [who, str(f[0]).replace("_", " "), int(roundf(full * 100.0))]))
	if held.is_empty():
		rows.append(_row("noop", "Nothing to feed %s: a pastry, a pumpkin or a turnip  (fed %d%%)" % [who, int(roundf(full * 100.0))], false))
	return rows


## Feeds a hired hand one `item` from her bag.
func feed(id: String, item: String) -> bool:
	var rec := record(id)
	var foods: Dictionary = food("foods", {})
	if rec.is_empty() or not foods.has(item) or not Game.take_item(item):
		return false
	_account(rec) # the hungry hours so far are lost for good, not made up by eating
	var span := maxf(1.0, float(food("hours", 48.0)))
	var full := minf(1.0, fullness(rec) + float(foods[item]))
	rec["fed_at"] = now_h() - (1.0 - full) * span
	main.audio.play("ui_click")
	_knit_all()
	_meters()
	return true


## Hunger's bookkeeping for one record: a first sight is a full belly, and the hours a granny has sat
## hungry since it was last looked at are added to the sweater on her needles, so it waits.
func _account(rec: Dictionary) -> void:
	if not rec.has("fed_at"):
		rec["fed_at"] = now_h()
	var k: Variant = rec.get("knit", {})
	if not k is Dictionary or (k as Dictionary).is_empty():
		return
	var seen := float(k.get("seen", k["from"]))
	var starved_from := float(rec["fed_at"]) + maxf(1.0, float(food("hours", 48.0)))
	var lost := maxf(0.0, now_h() - maxf(seen, starved_from))
	if rec.has("share") and chair_of(str(rec["id"])) == null: # a granny with no chair to sit in knits nothing either
		lost = maxf(lost, now_h() - seen)
	if lost > 0.0:
		k["from"] = float(k["from"]) + lost
		k["until"] = float(k["until"]) + lost
	k["seen"] = now_h()


func _hunger_all() -> void:
	for g in grannies():
		_account(g)
		_pantry(g)
	for k in kids():
		_account(k)
		_pantry(k)


## The crate by her door is their pantry (Alex, 2026-12-06: "full farm automation with passive income"):
## anyone hired whose belly is under `pantry_at` eats one thing from it by themselves, what she hasn't
## promised a customer, their own foods first, else any crop (`crop_fill`). With an empty crate she feeds them by hand as before.
func _pantry(rec: Dictionary) -> void:
	if main.food == null or fullness(rec) >= float(food("pantry_at", 0.35)):
		return
	var d: Dictionary = (Game.flag("crate", {}) as Dictionary).duplicate()
	var foods: Dictionary = food("foods", {})
	var pick := ""
	for f in foods:
		if int(d.get(f, 0)) - main.food.promised(str(f)) > 0:
			pick = str(f)
			break
	if pick == "":
		for f in d:
			if int(d[f]) - main.food.promised(str(f)) > 0:
				pick = str(f)
				break
	if pick == "":
		return
	d[pick] = int(d[pick]) - 1
	if int(d[pick]) <= 0:
		d.erase(pick)
	Game.set_flag("crate", d)
	_account(rec)
	var span := maxf(1.0, float(food("hours", 48.0)))
	var full := minf(1.0, fullness(rec) + float(foods.get(pick, food("crop_fill", 0.5))))
	rec["fed_at"] = now_h() - (1.0 - full) * span
	st()["pantry"] = int(st().get("pantry", 0)) + 1


## What her hired hands are waiting on her for, for the Objectives list: [{"id", "text", "target"}].
func wants() -> Array:
	var out: Array = []
	for rec in grannies() + kids():
		var w = people.get(str(rec["id"]))
		if w == null or not is_instance_valid(w):
			continue
		if kind_of(str(rec["id"])) == "granny" and chair_of(str(rec["id"])) == null:
			out.append({"id": "chair:" + str(rec["id"]), "text": "%s has no chair: she needs a knitting chair of her own indoors" % w.display_name(), "target": w})
		elif hungry(rec):
			out.append({"id": "feed:" + str(rec["id"]), "text": "%s is hungry: bring a pastry, a pumpkin or a turnip" % w.display_name(), "target": w})
		elif kind_of(str(rec["id"])) == "granny" and not has_needles(rec):
			out.append({"id": "needles:" + str(rec["id"]), "text": "%s needs a pair of needles before she can knit (%dc)" % [w.display_name(), needles_price()], "target": w})
	return out


## The act skip (acts.gd): nobody starves over the years between, and a sweater on the needles keeps its place.
func shift_days(n: int) -> void:
	for rec in grannies() + kids():
		if rec.has("fed_at"):
			rec["fed_at"] = float(rec["fed_at"]) + n * 24.0
		var k: Variant = rec.get("knit", {})
		if k is Dictionary and not (k as Dictionary).is_empty():
			for key in ["from", "until", "seen"]:
				if (k as Dictionary).has(key):
					k[key] = float(k[key]) + n * 24.0


## The hunger meter over each hired head: a small bar, shown when she's near or it has run low.
func _meters() -> void:
	var near := float(food("meter_within", 22.0))
	var low := float(food("low", 0.3))
	for id in people:
		var w = people[id]
		if not is_instance_valid(w):
			continue
		var m: Node3D = w.get_node_or_null("Hunger")
		var rec := record(id) if w.hired else {}
		var full := fullness(rec)
		var show: bool = w.hired and not rec.is_empty() and w.visible and (full <= low or w.global_position.distance_to(main.player.global_position) < near)
		if m == null:
			if not show:
				continue
			m = _build_meter(w)
		m.visible = show
		if not show:
			continue
		var q: QuadMesh = (m.get_child(2) as MeshInstance3D).mesh
		q.size.x = maxf(0.001, METER_W * full)
		q.center_offset.x = -METER_W * 0.5 * (1.0 - full)
		(q.material as StandardMaterial3D).albedo_color = Color(1.0, 0.3, 0.2).lerp(Color(0.5, 0.84, 0.36), smoothstep(0.1, 0.6, full))
		var word := m.get_child(0) as Label3D
		word.text = "Hungry!" if full <= 0.0 else "Fed"
		word.modulate = Color(1.0, 0.6, 0.5) if full <= 0.0 else Color(1.0, 0.95, 0.82)


func _build_meter(w) -> Node3D:
	var m := Node3D.new()
	m.name = "Hunger"
	m.position.y = (w.tag.position.y if w.tag else 2.0) + 0.3 # over the name tag
	w.add_child(m)
	var word := Label3D.new()
	word.font_size = 36
	word.pixel_size = 0.004
	word.outline_size = 10
	WorldLabel.solid(word)
	word.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	word.position.y = 0.16
	m.add_child(word)
	for i in 2: # the dark back, then the fill on top of it
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(METER_W + 0.06, 0.13) if i == 0 else Vector2(METER_W, 0.07)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.no_depth_test = false
		mat.render_priority = i
		mat.albedo_color = Color(0.14, 0.1, 0.08, 0.85)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		q.material = mat
		mi.mesh = q
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.add_child(mi)
	return m


# --- her share of the sales --------------------------------------------------------------------

## A granny's sweater no longer among hers is waiting to be paid for: it's moved to "pending".
func _reconcile() -> void:
	var have := {}
	for i in Game.sweaters.size():
		var key := "%s|%d" % [str(Game.sweater_designs[i]), int(Game.sweaters[i])]
		have[key] = int(have.get(key, 0)) + 1
	if main != null and main.store != null: # on her shop or sold and not yet posted: still hers (online_store.gd)
		for l in main.store.held():
			var key := "%s|%d" % [str(l.get("design", "")), int(l.get("stars", 1))]
			have[key] = int(have.get(key, 0)) + 1
	var made: Array = st()["made"]
	var keep: Array = []
	for m in made:
		var key := "%s|%d" % [str(m["design"]), int(m["q"])]
		if int(have.get(key, 0)) > 0:
			have[key] = int(have[key]) - 1
			keep.append(m)
		else:
			(st()["pending"] as Array).append({"who": str(m["who"]), "share": float(m["share"]), "day": Game.day,
				"q": int(m.get("q", 1)), "tier": str(m.get("tier", "common"))})
	st()["made"] = keep
	# given away, or never paid for: forgotten after a couple of days (a posted one is paid the next morning)
	st()["pending"] = (st()["pending"] as Array).filter(func(p): return Game.day - int(p["day"]) <= 2)


## EmpireGoals.took's hook: a payment for sweaters came in. Each granny's sweater that left with it takes
## her share of its part of the payment.
func _on_took(channel: String, coins: int) -> void:
	_reconcile()
	var pend: Array = st()["pending"]
	if pend.is_empty() or coins <= 0:
		return
	# Each granny sweater's own part of the payment, not an equal split of it: a shipment that also held
	# Nora's own sweaters used to charge the granny's share on all of them (review 2026-12-09, economy 4).
	var parts: Array = []
	var total := 0.0
	for p in pend:
		var q := int(p.get("q", 1))
		var t := str(p.get("tier", "common"))
		var v := ship_price(t, q)
		if channel != "ship" and channel != "mail" and main != null and main.sale != null:
			v = maxf(v, float(main.sale.fair(q, t)))
		parts.append(v)
		total += v
	var scale := minf(1.0, float(coins) / maxf(total, 1.0)) # never more than the payment itself
	var cut := 0
	var names: Array = []
	for i in pend.size():
		var p: Dictionary = pend[i]
		cut += int(roundf(float(parts[i]) * scale * float(p["share"])))
		var g := record(str(p["who"]))
		var nm := str(g.get("name", name_of(str(p["who"]))))
		if not names.has(nm):
			names.append(nm)
	st()["pending"] = []
	if cut <= 0:
		return
	Game.coins = maxi(0, Game.coins - cut)
	st()["cuts"] = int(st().get("cuts", 0)) + cut
	main.hud.show_toast("Granny %s's share: %dc" % [" and ".join(names), cut])


# --- the kids ------------------------------------------------------------------------------------

func _on_day_started(_day: int) -> void:
	if not on:
		return
	for k in kids().duplicate():
		if int(k.get("paid", 0)) >= Game.day:
			continue
		if Game.coins >= wage():
			Game.coins -= wage()
			k["paid"] = Game.day
			st()["wages"] = int(st().get("wages", 0)) + wage()
		else:
			main.hud.show_toast(line("kid_quit").replace("{name}", str(k["name"])))
			dismiss(str(k["id"]))


func _pen_rect() -> Rect2:
	var pens: Array = main.wildlife.pens() if main.wildlife else []
	return pens[0] if not pens.is_empty() else main.pen_rect


## Where kid number i stands: just outside the south side of her biggest pen, spread along it.
func _pen_side(i: int) -> Vector3:
	var r := _pen_rect()
	var x := r.position.x + r.size.x * (0.25 + 0.5 * fposmod(float(i) * 0.37, 1.0))
	var p := Vector3(x, 0, r.end.y + float(cfg("kid", "spot", 1.6)))
	return p if main._walkable(main._cell(p)) else main._open_near(p, 4.0)


func _kid_spot(w) -> Vector3:
	var i := 0
	for k in kids():
		if str(k["id"]) == w.vid:
			break
		i += 1
	return _pen_side(i)


## The farm sheep and penned animals whose coats are ready, that no other kid is on.
func _ready_animals(only := "") -> Array:
	var out: Array = []
	if only == "" or only == "sheep":
		for s in main.sheep_list:
			if is_instance_valid(s) and s.visible and s.is_woolly() and not _claimed.has(s.get_instance_id()):
				out.append(s)
	if main.wildlife:
		for a in main.wildlife.penned():
			if a.visible and a.has_fur() and not _claimed.has(a.get_instance_id()) and (only == "" or _kind_of_animal(a) == only):
				out.append(a)
	return out


func _arrived(w) -> bool:
	return Vector2(w.position.x - w.dest.x, w.position.z - w.dest.z).length() < 0.35


func _go(w, to: Vector3) -> bool:
	var path: Array = main._find_path(w.position, to)
	if path.is_empty() and w.position.distance_to(to) > 0.5:
		return false
	w.dest = path[path.size() - 1] if not path.is_empty() else to
	w.walk_to(w.dest, path)
	return true


func _kid_step(w) -> void:
	match str(w.state):
		"idle":
			var spot := _kid_spot(w)
			if w.position.distance_to(spot) > 2.0:
				w.state = "returning"
				_go(w, spot)
				return
			if hungry(record(w.vid)) or shorn_today(record(w.vid)) >= shears_a_day():
				return
			var list := _ready_animals(str(record(w.vid).get("only", "")))
			if list.is_empty():
				return
			list.sort_custom(func(a, b): return a.global_position.distance_to(w.position) < b.global_position.distance_to(w.position))
			var a: Node3D = list[0]
			var wp: Vector3 = w.position
			var near: Vector3 = a.global_position + (wp - a.global_position).normalized() * 0.9
			if not _go(w, near if main._walkable(main._cell(near)) else a.global_position):
				return
			w.animal = a
			_claimed[a.get_instance_id()] = w.vid
			w.state = "to_animal"
			w.until = _secs() + 60.0 # give up if it never gets there
		"to_animal":
			var a: Node3D = w.animal
			if a == null or not is_instance_valid(a) or not _coat_ready(a) or _secs() > w.until:
				_release(w)
				w.state = "idle"
				return
			if w.position.distance_to(a.global_position) < 1.6 or _arrived(w):
				if w.position.distance_to(a.global_position) > 2.6: # it wandered off: after it again
					_go(w, a.global_position)
					return
				var secs := float(cfg("kid", "work_secs", 4.0))
				a.hold(secs + 1.0)
				w.settle_at(Vector3(w.position.x, 0, w.position.z))
				w.face_point(a.global_position, secs + 1.0)
				w.anim_override = "Work"
				if main.player.global_position.distance_to(w.position) < 20.0: # her clippers, quieter, only within earshot
					main.audio.play("shear", -14.0, 0.04)
				w.state = "working"
				w.until = _secs() + secs
		"working":
			if _secs() < w.until:
				return
			w.anim_override = ""
			var a: Node3D = w.animal
			_release(w)
			if a and is_instance_valid(a) and _coat_ready(a):
				_shear(w, a)
				_count_shear(record(w.vid))
			_carry_on(w)
		"carrying":
			if _arrived(w):
				var g := record(w.for_granny)
				if not g.is_empty():
					for f in w.carry:
						_add_yarn(g, str(f), int(w.carry[f]))
					_unload_stars(w.vid, _stars_of(g))
					_knit_all()
				else:
					for f in w.carry:
						Game.add_item(str(f), int(w.carry[f]))
					_unload_stars(w.vid, Game.yarn_stars())
				w.carry = {}
				w.for_granny = ""
				w.state = "returning"
				_go(w, _kid_spot(w))
		"returning":
			if _arrived(w) or w.position.distance_to(_kid_spot(w)) < 1.0:
				w.state = "idle"
				w.settle_at(w.position)


func _coat_ready(a: Node3D) -> bool:
	return a.is_woolly() if a.has_method("is_woolly") else a.has_fur()


func _shear(w, a: Node3D) -> void:
	if not _carry_stars.has(w.vid):
		_carry_stars[w.vid] = {}
	if a.has_method("is_woolly"): # a farm sheep
		a.shear()
		w.carry["wool"] = int(w.carry.get("wool", 0)) + 2
		Stars.add(_carry_stars[w.vid], "wool", 2, int(a.stars)) # the animal's stars go with what the kid carries (stars.gd)
	else:
		a.comb()
		var f: String = a.fibre()
		w.carry[f] = int(w.carry.get(f, 0)) + 1
		Stars.add(_carry_stars[w.vid], f, 1, int(a.stars))
		EmpireGoals.mark(a.species, "combed")


## What a kid's armful carries in stars goes into a basket's ledger (a granny's, or Nora's bag's).
func _unload_stars(vid: String, to: Dictionary) -> void:
	if _carry_stars.has(vid) and not (_carry_stars[vid] as Dictionary).is_empty():
		Stars.merge(_carry_stars[vid], to)
		_carry_stars.erase(vid)


## Takes what it's carrying to the granny with the least wool who has room, or into Nora's basket.
func _carry_on(w) -> void:
	var cap := int(cfg("granny", "yarn_cap", 12))
	var best := {}
	var mine := record(str(record(w.vid).get("to", "")))
	if not mine.is_empty() and has_needles(mine) and int(mine.get("wool", 0)) + int(w.carry.get("wool", 0)) <= cap:
		best = mine # the granny she sent this kid to
	for g in grannies():
		if not best.is_empty() and best == mine:
			break
		if has_needles(g) and int(g.get("wool", 0)) + int(w.carry.get("wool", 0)) <= cap and (best.is_empty() or int(g.get("wool", 0)) < int(best.get("wool", 0))):
			best = g
	var gw = people.get(str(best["id"])) if not best.is_empty() else null
	if gw != null and is_instance_valid(gw):
		var f = chair_of(str(best["id"]))
		var by: Vector3 = (main._stand_point(f) if f != null else gw.global_position) * Vector3(1, 0, 1)
		w.for_granny = str(best["id"])
		w.state = "carrying"
		if _go(w, main._open_near(by, 2.0)):
			return
	for f in w.carry:
		Game.add_item(str(f), int(w.carry[f]))
	_unload_stars(w.vid, Game.yarn_stars())
	main.hud.show_toast("%s put %s in your basket." % [w.title, ", ".join(w.carry.keys().map(func(f): return "%d %s" % [int(w.carry[f]), "lamb wool" if f == "wool" else main.wildlife.item_name(f).to_lower()]))])
	w.carry = {}
	w.state = "returning"
	_go(w, _kid_spot(w))


# --- sitting down --------------------------------------------------------------------------------

func _seat(w) -> void:
	var g := record(w.vid)
	var f = chair_of(w.vid)
	if f == null:
		return
	w.settle_at(main._seat_point(f))
	w.rotation.y = _seat_yaw(f)
	w.rest_yaw = _seat_yaw(f)
	w.state = "seated"
	w.anim_override = "SitKnit" if not (g.get("knit", {}) as Dictionary).is_empty() and not hungry(g) else "SitIdle"


func _physics_process(_delta: float) -> void:
	for id in people:
		var w = people[id]
		if w.hired and w.kind == "granny" and w.state == "to_seat":
			var f = chair_of(id)
			if f != null and _arrived_xz(w, main._stand_point(f)):
				_seat(w)


func _arrived_xz(w, p: Vector3) -> bool:
	return Vector2(w.position.x - p.x, w.position.z - p.z).length() < 0.4


## Everything off (a new game, a check putting things back): frees the nodes; the state stays in the flags.
func clear() -> void:
	for id in people:
		if is_instance_valid(people[id]):
			_unbench(people[id])
			people[id].queue_free()
	people.clear()
	_chairs.clear()
	_claimed.clear()
	_bench_of.clear()
