extends Node
## Global game state (autoloaded as `Game`): money, inventory, needs, clock, story flags.
## Prices and limits come from res://data/economy.json (see scripts/data.gd).

const Data = preload("res://scripts/data.gd")
const Sweaters = preload("res://scripts/sweaters.gd")
const Patterns = preload("res://scripts/patterns.gd")
const Stars = preload("res://scripts/stars.gd")
const Tiers = preload("res://scripts/tiers.gd")

signal toast(text: String)
signal day_started(day: int)

const HOUR_SECONDS := 10.0 # real seconds per in-game hour on the fast clock (the autotest's)
## A day is 20 real minutes (Alex, 2026-11-15): 14 of daytime, 6:00 to 20:00, and 6 of night.
const HUNGER := 0.0433 # fullness lost a real second: a full bar lasts about three days (Alex, 2026-11-29: "3x as long"; it was 0.13, one bar a day)
const DAY_START := 6.0
const DAY_END := 20.0
const DAY_SECONDS := 840.0
const NIGHT_SECONDS := 360.0
const SEASONS := ["Spring", "Summer", "Autumn", "Winter"]
const MAX_HOUSE_LEVEL := 3
## Save files carry a version; migrate() upgrades older ones step by step.
## v1: first prototype (no version field). v2: adds story flags.
## v3: friendship points become three relationship stats: familiarity, trust, romance.
## v4: adds the needs happiness, love, warmth and fitness, knitting skill and the sweater she wears.
## v5: adds typed chats with villagers (the last lines of each conversation).
## v6: every sweater has a rarity (1 Common .. 5 Legendary), kept in `sweaters` (scripts/knit_game.gd).
## v7: Daniel is Max. v8: tools are bought. v9: the act (1..4, scripts/acts.gd); an older save is Act 1.
## v10 (2026-12-03): a sweater's rarity is one of the six animal tiers (`sweater_tiers`, from its yarn)
## and `sweaters` holds its stars (1..5, the knit's quality): an old sweater's grade becomes its stars
## and its tier comes from the fibre it was tagged with (plain wool: Common). The dog's scarves too.
const SAVE_VERSION := 10
## Relationship stats and their ranges. Familiarity drives hearts (20 per heart).
const STATS := {"familiarity": [0, 100], "trust": [-50, 100], "romance": [0, 100]}

# --- tuning, loaded from data/economy.json --------------------------------------
var SELL_PRICES := {}
var EXPAND_COSTS: Array = []
## Maplewood market: base prices that drift up and down every morning.
var MARKET_BASE := {}
var WOOL_PACK_PRICE := 0
var SHEEP_PRICE := 0
var START_SHEEP := 3
var MAX_SHEEP := 6
var COTTAGE_PRICE := 0
var MAX_HEARTS := 5
var START_COINS := 250
var START_INVENTORY := {}
## What a sweater of each star (1..5) sells for, as a fraction of the economy.json price (which is for
## a three-star Common one), before its tier's value (economy.json "wants" "value", sweater_sale.gd).
var STAR_PRICE: Array = [0.6, 0.8, 1.0, 1.5, 2.4]
## A sweater that wasn't knitted in the game (a gift, a story, an old save) has this many stars.
const BASE_STARS := 3

var save_path := "user://knitting_empire_save.json"

var coins: int = 250
## The count the HUD last showed: when coins rise past it, hud.gd pops up "+N" with the cha-ching.
## A new game and a loaded save set it, so a save's coins don't pop up.
var coins_shown: int = 250
var inv := {}
## Where each carried thing sits: item ids, "" for an empty slot. The first nine are the hotbar,
## the rest the bag (hud.gd). Counts stay in `inv`; sync_slots() keeps the two in step.
const SLOTS := 36
## Her tools (one each, never used up). main.gd says what each does (_tool_click). A new game
## starts with START_TOOLS (Gran's garden shears) and Builder's Delight sells the rest
## (economy.json "store"; Alex, 2026-11-14). Saves from before version 8 keep all six.
const TOOLS := ["hoe", "watering_can", "shears", "shovel", "axe", "scythe"]
const START_TOOLS := ["shears"]
var slots: Array = []
# --- needs, 0..100 (100 = fully met). Shown in the needs panel (hud.gd). ---------
var energy: float = 100.0
var fullness: float = 80.0 # shown as "Hunger"
var happiness: float = 70.0 # knitting, animals, reading, good food; sinks when other needs are low
var love: float = 50.0 # time with people: talking, gifts, story moments
var warmth: float = 70.0 # drifts toward warmth_target (main.gd: weather, night, indoors, her sweater)
var fitness: float = 45.0 # walking and farm work
var warmth_target: float = 70.0
## Set each frame by hazards.gd from where she stands: in a cold land (Frostfell Vale, Rimefall) her
## warmth moves this many times as fast, and being cold costs this many times the energy.
var warmth_rate := 1.0
var cold_bite := 1.0
## Knitting skill: sweaters knit so far. Quality (1..5 stars) grows with it.
var knit_xp: int = 0
## The stars (1..5, the knit's quality) of each sweater she carries; its length is inv["sweater"].
var sweaters: Array = []
## The rarity of each of those sweaters, one of the six animal tiers ("common" .. "fabled",
## scripts/tiers.gd), from its yarn (knit_craft.gd), in the same order.
var sweater_tiers: Array = []
## The design of each of those sweaters (data/sweaters.json), in the same order.
var sweater_designs: Array = []
## The wild fibre each of those sweaters was knitted with (a data/wildlife.json "fibres" id, "" for
## plain wool), in the same order. The online store's orders want a fibre (scripts/online_store.gd).
var sweater_fibres: Array = []
## Every design she has ever knit (design id -> the most stars she knit it in): the Lookbook's count.
## Not what's in the wardrobe in her house: that holds the sweaters she has now (stored()), and one
## she sells is gone from it (Alex, 2026-11-28).
var wardrobe: Dictionary = {}
## Quality of the warmest thing she owns to wear: 1 = the thin city coat she arrived in.
var worn_quality: int = 1
## The design of the sweater she wears (data/sweaters.json, scripts/sweaters.gd); "" in the city coat.
var worn_design: String = ""
const NEEDS := ["energy", "fullness", "happiness", "love", "warmth", "fitness"]
var day: int = 1
var hour: float = 8.0
var clock_frozen := false # god mode (settings): the hour stands still, everything else carries on
var fast_clock := false # the autotest: 10 seconds an hour, as the game ran before the 20-minute day
var house_level: int = 0
var time_running := true
var friends := {} # villager id -> {"familiarity", "trust", "romance", "talk" (last day talked), "gift" (last day gifted), "n" (times talked)}
var owns_cottage := false
var sheep_count: int = 3
## Story progress: named flags set by scenes and choices ("met_rowan", "act1_done", ...).
var flags := {}
## The act, 1 to 4 (Alex, 2026-11-24: four acts across one life, Nora 25, 50, 75 and 100). The skip
## to the next is hers to start (scripts/acts.gd); everything she owns carries over.
var act: int = 1
const AGES := [25, 50, 75, 100]
const LAST_ACT := 4


func _init() -> void:
	load_tuning()
	reset()


func load_tuning() -> void:
	var e := Data.economy()
	SELL_PRICES = Data.int_dict(e.get("sell_prices", {}))
	MARKET_BASE = Data.int_dict(e.get("market_base", {}))
	EXPAND_COSTS = []
	for c in e.get("expand_costs", []):
		EXPAND_COSTS.append(int(c))
	WOOL_PACK_PRICE = int(e.get("wool_pack_price", 36))
	SHEEP_PRICE = int(e.get("sheep_price", 400))
	START_SHEEP = int(e.get("start_sheep", 3))
	MAX_SHEEP = int(e.get("max_sheep", 6))
	COTTAGE_PRICE = int(e.get("cottage_price", 2500))
	MAX_HEARTS = int(e.get("max_hearts", 5))
	START_COINS = int(e.get("start_coins", 250))
	START_INVENTORY = Data.int_dict(e.get("start_inventory", {}))
	STAR_PRICE = e.get("star_price", STAR_PRICE)


func reset() -> void:
	Patterns.forget()
	Sweaters.forget_custom()
	energy_cost_mult = 1.0
	work_time_mult = 1.0
	knit_warmth = 0.0
	coins = START_COINS
	coins_shown = coins
	inv = START_INVENTORY.duplicate()
	give_tools(START_TOOLS)
	slots = []
	energy = 100.0
	fullness = 80.0
	happiness = 70.0
	love = 50.0
	warmth = 70.0
	warmth_target = 70.0
	fitness = 45.0
	knit_xp = 0
	worn_quality = 1
	worn_design = ""
	sweaters = []
	sweater_designs = []
	sweater_fibres = []
	sweater_tiers = []
	wardrobe = {}
	sync_sweaters()
	day = 1
	hour = 8.0
	house_level = 0
	time_running = true
	friends = {}
	owns_cottage = false
	sheep_count = START_SHEEP
	flags = {}
	act = 1


## Every drain on her energy is scaled by this (Alex, 2026-11-17: "make the energy meter more
## forgiving, takes 50% more to empty it"): tools, chores, jobs, hunger and the cold all cost 1/1.5
## of what they're written as. Rest and sleep give back as before. Halved again on 2026-12-01
## ("energy is still going down way too fast, make it 50% slower at going down"): now 1/3.
const ENERGY_DRAIN := 1.0 / 3.0

## What her knitted hat and gloves do while she wears them (knitwear.gd sets these every frame from
## what she has on; 1, 1 and 0 with nothing on): every energy cost times this, hand work (the
## activities named in work_activities) taking this share of its time, and warmth out of doors.
var energy_cost_mult := 1.0
var work_time_mult := 1.0
var work_activities: Array = []
var knit_warmth := 0.0
## On her horse (horse.gd sets it; 1 on foot): the tiredness of going hungry and of the cold times this.
var ride_energy_mult := 1.0


## The Esc menu or one of its panels is open (main.gd sets it every frame): the game is paused, so the
## clock, her needs and a wolf raid's countdown wait (the tech review of 2026-12-09, S3: Settings during
## a raid could lose an animal). Apart from time_running, which the knitting, scenes and checks set.
var paused := false


func _process(delta: float) -> void:
	if not time_running or paused:
		return
	if not clock_frozen:
		hour += delta / hour_seconds()
	fullness = maxf(0.0, fullness - delta * HUNGER) # about one full bar over three days
	if fullness <= 0.0:
		energy = maxf(0.0, energy - delta * 0.4 * ENERGY_DRAIN * energy_cost_mult * ride_energy_mult)
	warmth = move_toward(warmth, warmth_target, delta * 1.2 * warmth_rate)
	if warmth < 25.0:
		energy = maxf(0.0, energy - delta * 0.08 * ENERGY_DRAIN * energy_cost_mult * ride_energy_mult * cold_bite) # shivering is tiring
	# happiness slips slowly, faster when she's hungry, cold, exhausted or lonely
	var low := 0.0
	for v in [fullness, warmth, energy, love]:
		if v < 25.0:
			low += 0.07
	happiness = clampf(happiness - delta * (0.05 + low), 0.0, 100.0)
	love = maxf(0.0, love - delta * 0.035)
	fitness = maxf(0.0, fitness - delta * 0.02)


## Adds to a need (energy, fullness, happiness, love, warmth, fitness), kept within 0..100.
func add_need(need: String, amount: float) -> void:
	set(need, clampf(float(get(need)) + amount, 0.0, 100.0))


## Quality (1..5) of the next sweater she knits when it isn't played for: better with every few she's made.
func knit_quality() -> int:
	return clampi(2 + knit_xp / 3, 2, 5)


## Records a finished sweater of these stars (0 = by skill alone) and this rarity (a tier id, from its
## yarn) and adds it to her sweaters, in a design of its tier, so it hangs in her wardrobe until she
## sells it. Returns its stars. She puts it on if it's warmer than what she's wearing.
func knit_sweater(stars := 0, tier := "common") -> int:
	var q := clampi(stars, 1, 5) if stars > 0 else knit_quality()
	knit_xp += 1
	var design := Sweaters.design_for(tier, randi())
	var mine := Patterns.chosen() # a pattern of her own on the needles (patterns.gd)
	if mine != "":
		design = mine
		Patterns.note_knitted(mine)
		Patterns.choose("") # used up: it was for this knit alone (Alex, 2026-12-01); the next is the town's again
	add_sweater(q, design, tier)
	if not Patterns.is_custom(design): # the Lookbook counts the town's fifty designs
		wardrobe[design] = maxi(q, int(wardrobe.get(design, 0)))
	if q > worn_quality:
		wear(design)
	return q


## Puts on a design from her wardrobe (a sweater she has now), or nothing for "". False if she
## hasn't one in that design.
func wear(design: String) -> bool:
	if design == "":
		worn_design = ""
		worn_quality = 1
		return true
	var have := stored()
	if not have.has(design):
		return false
	worn_design = design
	worn_quality = clampi(int(have[design]), 1, 5)
	return true


## What hangs in her wardrobe: the sweaters she has now, by design (design id -> the most stars of
## those she has in it). Selling, posting or giving one away takes it out (Alex, 2026-11-28). Gran's
## old sweater (Sweaters.KEEPSAKE) is always among them (Alex, 2026-11-30), in old saves too.
func stored() -> Dictionary:
	_sync_designs()
	var out := {Sweaters.KEEPSAKE: 1} # Gran's old one is always there: a keepsake, not hers to sell
	for i in sweaters.size():
		var d := str(sweater_designs[i])
		out[d] = maxi(int(sweaters[i]), int(out.get(d, 0)))
	return out


## The sweater she wears came off with the last one of its design (sold, posted, given): she takes it off.
func _check_worn() -> void:
	if worn_design != "" and not stored().has(worn_design):
		worn_design = ""
		worn_quality = 1


static func stars(q: int) -> String:
	return "★".repeat(q) + "☆".repeat(maxi(0, 5 - q))


# --- clock -------------------------------------------------------------------

## The season: the act's own when data/weather.json "act_seasons" fixes one (Act 2 is winter from
## start to finish, Alex 2026-11-30), otherwise the calendar's (a season every 28 days from autumn).
## Snow lies whenever this says Winter (weather.gd).
func season_name() -> String:
	var fixed: Variant = Data.load_json("weather").get("act_seasons", {})
	if fixed is Dictionary and str((fixed as Dictionary).get(str(act), "")) in SEASONS:
		return str((fixed as Dictionary)[str(act)])
	return SEASONS[(2 + int((day - 1) / 28.0)) % 4]


func day_of_season() -> int:
	return ((day - 1) % 28) + 1


func clock_text() -> String:
	var h := int(hour) % 24
	var m := int((hour - floorf(hour)) * 6.0) * 10
	var ampm := "AM" if h < 12 else "PM"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, m, ampm]


## 1.0 in full daylight, 0.0 at night, smooth at dawn and dusk.
## Real seconds an in-game hour takes now: a day hour is a little longer than a night hour, so the
## day lasts 14 minutes and the night 6. The autotest keeps the old fast clock (`fast_clock`).
func hour_seconds(h := -1.0) -> float:
	if fast_clock:
		return HOUR_SECONDS
	h = fposmod(hour if h < 0.0 else h, 24.0)
	if h >= DAY_START and h < DAY_END:
		return DAY_SECONDS / (DAY_END - DAY_START)
	return NIGHT_SECONDS / (24.0 - (DAY_END - DAY_START))


func daylight() -> float:
	var h := hour
	if h < 5.5 or h >= 20.5:
		return 0.0
	if h < 7.5:
		return smoothstep(5.5, 7.5, h)
	if h < 18.0:
		return 1.0
	return 1.0 - smoothstep(18.0, 20.5, h)


func sleep() -> void:
	# up past midnight by a bonfire (stay_up()), the day has turned already: no second new day
	var turned: bool = int(flags.get("stayed_up", 0)) == day and hour < DAY_START
	flags.erase("stayed_up")
	if not turned:
		day += 1
	hour = 6.0
	energy = 100.0
	fullness = maxf(15.0, fullness - 8.0) # a night's hunger, a third of what it was (2026-11-29)
	happiness = clampf(happiness + 10.0, 0.0, 100.0) # a fresh morning
	warmth = maxf(warmth, 70.0) # under the quilt all night
	if not turned:
		day_started.emit(day)


## Midnight with a bonfire burning (bonfire.gd): the night goes on and the day turns over without
## sleep, so none of sleep's rest. Game.flags["stayed_up"] marks the day she began awake.
func stay_up() -> void:
	day += 1
	hour = maxf(0.0, hour - 24.0)
	flags["stayed_up"] = day
	day_started.emit(day)


# --- money & items -------------------------------------------------------------

func spend(amount: int) -> bool:
	if coins < amount:
		toast.emit("Not enough coins (need %d)." % amount)
		return false
	coins -= amount
	return true


## The wood her bag holds (data/economy.json "story" "wood_bag"; Alex, 2026-12-03): 20 to start, more
## with each of Steve's five bigger bags (flags "wood_bag", the level). Off (no limit) in the autotest
## but for its own check (woodbag_check.gd), so the other checks' wood is as before.
var wood_cap_on := true


func wood_bag() -> Dictionary:
	return ((Data.economy().get("story", {}) as Dictionary).get("wood_bag", {}) as Dictionary)


func wood_bag_level() -> int:
	return int(flags.get("wood_bag", 0))


func wood_cap() -> int:
	if not wood_cap_on:
		return 1000000
	var caps: Array = wood_bag().get("caps", [20])
	return int(caps[clampi(wood_bag_level(), 0, caps.size() - 1)])


func wood_room() -> int:
	return maxi(0, wood_cap() - count("wood"))


## Adds wood she has gathered or bought, only as much as her bag still holds. Returns how much went in.
func add_wood(n: int) -> int:
	var k := mini(n, wood_room())
	if k > 0:
		add_item("wood", k)
	return k


func add_item(id: String, n: int = 1) -> void:
	if flags.has("yarn_stars"): # these come in plain: the starred ones are only those still in the stack (stars.gd)
		Stars.clamp_to(flags["yarn_stars"], id, count(id))
	inv[id] = int(inv.get(id, 0)) + n
	if id == "sweater":
		sync_sweaters()


## A sweater she has knitted, of these stars, design (one of its tier if not given) and tier.
func add_sweater(stars: int, design := "", tier := "common") -> void:
	_sync_designs()
	sweaters.append(clampi(stars, 1, 5))
	sweater_designs.append(design if design != "" else Sweaters.design_for(tier, randi()))
	sweater_fibres.append("")
	sweater_tiers.append(Tiers.norm(tier))
	inv["sweater"] = sweaters.size()


## Takes the i-th sweater out of what she carries: {stars, tier, design, fibre}.
func remove_sweater(i: int) -> Dictionary:
	_sync_designs()
	if i < 0 or i >= sweaters.size():
		return {}
	var out := {"stars": int(sweaters[i]), "tier": str(sweater_tiers[i]), "design": str(sweater_designs[i]), "fibre": str(sweater_fibres[i])}
	sweaters.remove_at(i)
	sweater_designs.remove_at(i)
	sweater_fibres.remove_at(i)
	sweater_tiers.remove_at(i)
	inv["sweater"] = sweaters.size()
	_check_worn()
	return out


## The designs, fibres and tiers lists as long as the stars list (code that sets `sweaters`
## directly, old saves): a sweater with no tier is Common.
func _sync_designs() -> void:
	while sweater_tiers.size() < sweaters.size():
		sweater_tiers.append("common")
	if sweater_tiers.size() > sweaters.size():
		sweater_tiers = sweater_tiers.slice(0, sweaters.size())
	while sweater_designs.size() < sweaters.size():
		sweater_designs.append(Sweaters.design_for(str(sweater_tiers[sweater_designs.size()]), knit_xp + sweater_designs.size()))
	if sweater_designs.size() > sweaters.size():
		sweater_designs = sweater_designs.slice(0, sweaters.size())
	while sweater_fibres.size() < sweaters.size():
		sweater_fibres.append("")
	if sweater_fibres.size() > sweaters.size():
		sweater_fibres = sweater_fibres.slice(0, sweaters.size())


## Keeps the list of sweaters as long as the sweater count: any the list doesn't know about are
## ordinary ones (Common, BASE_STARS), and if there are too many, the plainest go first.
func sync_sweaters() -> void:
	_sync_designs()
	var n := int(inv.get("sweater", 0))
	while sweaters.size() < n:
		sweaters.append(BASE_STARS)
	_sync_designs()
	if sweaters.size() > n:
		var order := range(sweaters.size())
		order.sort_custom(func(a, b): return plainness(a) < plainness(b) or (plainness(a) == plainness(b) and a < b))
		order = order.slice(order.size() - n)
		sweaters = order.map(func(i): return sweaters[i])
		sweater_designs = order.map(func(i): return sweater_designs[i])
		sweater_fibres = order.map(func(i): return sweater_fibres[i])
		sweater_tiers = order.map(func(i): return sweater_tiers[i])


## How plain her i-th sweater is, to pick the plainest first: its tier, then its stars.
func plainness(i: int) -> int:
	if i < 0 or i >= sweaters.size():
		return 0
	return Tiers.rank(str(sweater_tiers[i]) if i < sweater_tiers.size() else "common") * 10 + int(sweaters[i])


## Her i-th sweater's tier ("common" if it has none).
func tier_of(i: int) -> String:
	return str(sweater_tiers[i]) if i >= 0 and i < sweater_tiers.size() else "common"


## Her i-th sweater as players read it: "Rare ★★★".
func sweater_label(i: int) -> String:
	if i < 0 or i >= sweaters.size():
		return ""
	return Tiers.label(tier_of(i), int(sweaters[i]))


## What all her sweaters would sell for by their stars alone, if a three-star one sells for `unit`.
func sweater_worth(unit: int) -> int:
	var total := 0
	for r in sweaters:
		total += star_price(unit, int(r))
	return total


## A sweater of these stars at `unit` for three stars (STAR_PRICE).
func star_price(unit: int, stars: int) -> int:
	return int(round(float(unit) * float(STAR_PRICE[clampi(stars, 1, 5) - 1])))


## The most stars of any sweater she carries (0 if none).
func best_sweater() -> int:
	var b := 0
	for r in sweaters:
		b = maxi(b, int(r))
	return b


## Gives every carried thing a slot (the first empty one) and empties the slots of things used up.
func sync_slots() -> void:
	if slots.size() != SLOTS:
		slots.resize(SLOTS)
		for i in SLOTS:
			if slots[i] == null:
				slots[i] = ""
	for i in SLOTS:
		if slots[i] != "" and count(str(slots[i])) <= 0:
			slots[i] = ""
	for id in inv:
		if int(inv[id]) > 0 and not slots.has(id):
			var free := slots.find("")
			if free >= 0:
				slots[free] = id


## Gives her these tools (all six when none are named: old saves, and the autotest's tool checks).
func give_tools(which: Array = TOOLS) -> void:
	for t in which:
		inv[t] = 1


func swap_slots(a: int, b: int) -> void:
	var t = slots[a]
	slots[a] = slots[b]
	slots[b] = t


func count(id: String) -> int:
	return int(inv.get(id, 0))


func has_item(id: String, n: int = 1) -> bool:
	return count(id) >= n


func take_item(id: String, n: int = 1) -> bool:
	if not has_item(id, n):
		return false
	inv[id] = count(id) - n
	if flags.has("yarn_stars"): # the plainest yarn goes first (stars.gd)
		Stars.clamp_to(flags["yarn_stars"], id, count(id))
	if id == "sweater":
		sync_sweaters() # the lowest rarities go first
		_check_worn()
	return true


# --- the stars her yarn carries (scripts/stars.gd) -------------------------------------------
# Wool and fibre from a starred animal keep its stars in her bag: flags["yarn_stars"] says how many
# units of each stack have two stars or more; the rest are one star (Gran's, Rosa's, the post's).

func yarn_stars() -> Dictionary:
	if not flags.has("yarn_stars") or not (flags["yarn_stars"] is Dictionary):
		flags["yarn_stars"] = {}
	return flags["yarn_stars"]


## Wool or fibre from an animal of this many stars.
func add_starred(id: String, n: int, stars: int) -> void:
	add_item(id, n)
	if Stars.on and stars >= 2:
		Stars.add(yarn_stars(), id, n, stars)


## The stars of the best unit of this yarn in her bag (1 when it's all plain, or she has none).
func best_stars(id: String) -> int:
	if not Stars.on or not flags.has("yarn_stars"): # reading never makes the ledger
		return 1
	return Stars.best(yarn_stars(), id, count(id))


## A sweater (or anything knitted) is about to take `need` of this yarn: the best unit is one of
## them, and its stars are the least the knit can be. Marks that unit used and returns its stars;
## the caller takes the yarn itself right after, and the rest comes from the plainest. Without
## enough yarn nothing is used and it returns 1.
func spend_star_yarn(id: String, need: int) -> int:
	if not has_item(id, need) or not Stars.on or not flags.has("yarn_stars"):
		return 1
	return Stars.take_best(yarn_stars(), id, count(id))


## How many units of a stack she has at each star, [★1, ★2, ★3, ★4, ★5] (the knit menu's cards).
## Reading never makes the ledger.
func star_counts(id: String) -> Array:
	var total := count(id)
	var out := [total, 0, 0, 0, 0]
	if not Stars.on or not flags.has("yarn_stars") or total <= 0:
		return out
	var led: Dictionary = (flags["yarn_stars"] as Dictionary).duplicate(true)
	Stars.clamp_to(led, id, total)
	var r := Stars._row(led, id)
	for i in 4:
		out[i + 1] = int(r[i])
		out[0] -= int(r[i])
	return out


## The knit menu's chosen units ([{"id", "stars"}]) are spent: exactly those stars come out of the
## ledger, then the units out of the stacks. Nothing is spent unless she has them all.
func spend_units(units: Array) -> bool:
	var need := {} # id -> [n at ★1..★5]
	for u in units:
		var id := str(u.get("id", ""))
		if not need.has(id):
			need[id] = [0, 0, 0, 0, 0]
		need[id][clampi(int(u.get("stars", 1)), 1, 5) - 1] += 1
	for id in need:
		var have := star_counts(id)
		for s in 5:
			if int(need[id][s]) > int(have[s]):
				return false
	for id in need:
		var n := 0
		for s in 5:
			n += int(need[id][s])
		if flags.has("yarn_stars") and (flags["yarn_stars"] as Dictionary).has(id):
			var led: Dictionary = flags["yarn_stars"]
			Stars.clamp_to(led, id, count(id))
			var r := Stars._row(led, id).duplicate()
			for s in range(1, 5):
				r[s - 1] = int(r[s - 1]) - int(need[id][s])
			led[id] = r
			Stars.clamp_to(led, id, count(id))
		take_item(id, n)
	return true


## "★★★★★ ×2 · ★★★ ×1" for the starred units of a stack ("" when it's all plain).
func star_summary(id: String) -> String:
	if not Stars.on or not flags.has("yarn_stars"):
		return ""
	return Stars.summary(yarn_stars(), id, count(id))


## The stars of a sheep that joins her flock (a stray, one from Rosa, one in a save from before
## animals had stars): rolled from a number kept in the save, so a reload can't roll it again, and
## from a salt of this game's own, so no two games get the same flock.
func roll_flock_stars() -> int:
	if not Stars.on:
		return 1
	if not flags.has("star_salt"):
		flags["star_salt"] = randi() % 1000000
	var n := int(flags.get("star_n", 0)) + 1
	flags["star_n"] = n
	return Stars.roll("flock:%d:%d" % [int(flags["star_salt"]), n])


func use_energy(amount: float) -> bool:
	amount *= ENERGY_DRAIN * energy_cost_mult
	if energy < amount:
		toast.emit("You're too tired. Rest in a chair or sleep in your bed.")
		return false
	energy -= amount
	return true


# --- town: market & friendships ------------------------------------------------

## Today's Maplewood market price for an item: 80%..130% of base, new every morning.
func market_price(item: String) -> int:
	var h := absi(("%d:%s" % [day, item]).hash())
	var f := 0.8 + float(h % 1000) / 1000.0 * 0.5
	return int(round(float(MARKET_BASE[item]) * f))


func friend(id: String) -> Dictionary:
	if not friends.has(id):
		friends[id] = {"familiarity": 0, "trust": 0, "romance": 0, "talk": 0, "gift": 0, "n": 0}
		for d in Data.villagers(): # some start cool: villagers.json "start" (Sabrina's trust)
			if str(d["id"]) == id:
				var start: Dictionary = d.get("start", {})
				for k in start:
					if STATS.has(k):
						friends[id][k] = int(start[k])
	return friends[id]


## 0..5 hearts; every 20 familiarity is one heart.
func hearts(id: String) -> int:
	return mini(MAX_HEARTS, int(friend(id)["familiarity"]) / 20)


## How well you know someone (talking, gifts). Shown as hearts.
func add_friendship(id: String, pts: int) -> void:
	add_stat(id, "familiarity", pts)


func stat(id: String, stat_name: String) -> int:
	return int(friend(id).get(stat_name, 0))


## Changes familiarity, trust or romance, kept within its range. Returns the new value.
func add_stat(id: String, stat_name: String, amount: int) -> int:
	if not STATS.has(stat_name):
		push_error("Unknown relationship stat '%s'" % stat_name)
		return 0
	var f := friend(id)
	var lim: Array = STATS[stat_name]
	f[stat_name] = clampi(int(f.get(stat_name, 0)) + amount, int(lim[0]), int(lim[1]))
	return int(f[stat_name])


# --- the acts ------------------------------------------------------------------

## Nora's age in this act: 25, 50, 75 or 100.
func age() -> int:
	if str(flags.get("a4_ending", "")) == "wear": # the God Sweater worn: 25 again, for good (finale.gd)
		return int(AGES[0])
	return int(AGES[clampi(act, 1, LAST_ACT) - 1])


## True once the act that opens `what` has come: data/economy.json "acts" "unlocks" (drafts: dogs,
## workers and town at 2; mayor and shops at 3; god_sweater at 4). Unknown names are never unlocked.
func unlocked(what: String) -> bool:
	var u: Dictionary = (Data.economy().get("acts", {}) as Dictionary).get("unlocks", {})
	if not u.has(what):
		return false
	return act >= int(u[what])


# --- story flags ---------------------------------------------------------------

func set_flag(flag_name: String, value: Variant = true) -> void:
	flags[flag_name] = value


func flag(flag_name: String, default: Variant = false) -> Variant:
	return flags.get(flag_name, default)


## Her journal: what the story has written down, oldest first. Kept in the flags, so it saves.
func journal() -> Array:
	return flags.get("journal", [])


func add_journal(kind: String, title: String, text: String) -> void:
	var j: Array = journal().duplicate()
	j.append({"kind": kind, "title": title, "text": text, "day": day})
	flags["journal"] = j


# --- save data -----------------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION, "flags": flags, "act": act,
		"coins": coins, "inv": inv, "slots": slots, "energy": energy, "fullness": fullness,
		"happiness": happiness, "love": love, "warmth": warmth, "fitness": fitness,
		"knit_xp": knit_xp, "worn_quality": worn_quality, "worn_design": worn_design, "sweaters": sweaters,
		"sweater_designs": sweater_designs, "sweater_fibres": sweater_fibres, "sweater_tiers": sweater_tiers, "wardrobe": wardrobe,
		"day": day, "hour": hour, "house_level": house_level,
		"friends": friends, "owns_cottage": owns_cottage, "sheep_count": sheep_count,
	}


## Upgrades a save dictionary from any older version to SAVE_VERSION, one step at a time.
## Add a new `if v < N` step whenever the save format changes; never edit old steps.
static func migrate(d: Dictionary) -> Dictionary:
	var v := int(d.get("version", 1))
	if v < 2:
		d["flags"] = {} # v1 saves predate the story system
		v = 2
	if v < 3:
		# friendship points become familiarity; trust and romance start at zero
		var fr: Dictionary = d.get("friends", {})
		for id in fr:
			var e: Dictionary = fr[id]
			e["familiarity"] = int(e.get("pts", e.get("familiarity", 0)))
			e.erase("pts")
			e["trust"] = int(e.get("trust", 0))
			e["romance"] = int(e.get("romance", 0))
		v = 3
	if v < 4:
		# new needs start at comfortable values; skill counts sweaters already made by guessing none
		d["happiness"] = 70.0
		d["love"] = 50.0
		d["warmth"] = 70.0
		d["fitness"] = 45.0
		d["knit_xp"] = 0
		d["worn_quality"] = 1
		v = 4
	if v < 5:
		v = 5 # v5 added typed chats with villagers, since removed
	if v < 6:
		d["sweaters"] = [] # the sweaters she carries are ordinary (Rare) ones; sync_sweaters fills them in
		v = 6
	if v < 7:
		_rename_daniel(d.get("flags", {})) # Nora's ex is Max now (Alex, 2026-11-13), not Daniel
		v = 7
	if v < 8:
		# tools are bought now (Alex, 2026-11-14): a game that started when she had all six keeps them
		var inv8: Dictionary = d.get("inv", {})
		for t in TOOLS:
			inv8[t] = 1
		# and planting takes a seed now, not coins: a handful to go on with
		inv8["turnip_seeds"] = int(inv8.get("turnip_seeds", 0)) + 6
		inv8["pumpkin_seeds"] = int(inv8.get("pumpkin_seeds", 0)) + 2
		d["inv"] = inv8
		v = 8
	if v < 9:
		d["act"] = 1 # the acts came in (Alex, 2026-11-24): every game before them is in Act 1
		v = 9
	if v < 10:
		_split_rarity(d) # a sweater's rarity is its yarn's tier, its old grade its stars (2026-12-03)
		v = 10
	d["version"] = v
	return d


## v10: every sweater she carries keeps its old grade (1..5) as its stars and takes its tier from the
## fibre it was tagged with (sheep's wool, or none: Common). The dog's scarves the same: their old
## "q" becomes "stars", their tier comes from their fibre, and "q" is the tier's rank + 1 (scarves.gd).
## A local's request asked for a grade: it now asks for that many stars.
static func _split_rarity(d: Dictionary) -> void:
	var fib: Array = d.get("sweater_fibres", [])
	var tiers: Array = []
	for i in (d.get("sweaters", []) as Array).size():
		tiers.append(Tiers.of_fibre(str(fib[i]) if i < fib.size() else ""))
	d["sweater_tiers"] = tiers
	var f: Dictionary = d.get("flags", {})
	var fix_scarf := func(sc: Variant) -> void:
		if sc is Dictionary and (sc as Dictionary).has("q") and not (sc as Dictionary).has("stars"):
			var t := Tiers.of_fibre(str(sc.get("fibre", "")))
			sc["stars"] = clampi(int(sc["q"]), 1, 5)
			sc["tier"] = t
			sc["q"] = Tiers.rank(t) + 1
	if f.get("dog_scarves") is Array:
		for sc in f["dog_scarves"]:
			fix_scarf.call(sc)
	fix_scarf.call(f.get("dog_scarf"))
	if f.get("dogs") is Array:
		for row in f["dogs"]:
			if row is Dictionary:
				fix_scarf.call(row.get("scarf"))
	var req: Variant = f.get("request")
	if req is Dictionary and (req as Dictionary).has("rarity"):
		req["stars"] = clampi(int(req["rarity"]), 1, 5)
		req.erase("rarity")


## Saves from before Nora's ex was renamed keep their place in his story: his flags, his letter (so
## it isn't posted again) and the journal pages that name him all say Max.
static func _rename_daniel(f: Dictionary) -> void:
	for k in f.keys():
		var nk := str(k).replace("daniel", "max")
		if nk != str(k):
			if not f.has(nk):
				f[nk] = f[k]
			f.erase(k)
	var m: Variant = f.get("mail")
	if m is Dictionary:
		var sent: Dictionary = (m as Dictionary).get("sent", {})
		if sent.has("daniel_1"):
			sent["max_1"] = sent["daniel_1"]
			sent.erase("daniel_1")
		for key in ["box", "got"]:
			for l in (m as Dictionary).get(key, []):
				if l is Dictionary and str(l.get("id", "")) == "daniel_1":
					l["id"] = "max_1"
					l["from"] = "Max"
					l["body"] = str(l.get("body", "")).replace("\n\nD.", "\n\nM.")
	for e in f.get("journal", []):
		if e is Dictionary:
			for key in ["title", "text"]:
				if (e as Dictionary).has(key):
					e[key] = str(e[key]).replace("Daniel", "Max")


func from_dict(d: Dictionary) -> void:
	d = migrate(d)
	Patterns.forget() # another save's own patterns have the same ids
	Sweaters.forget_custom()
	coins = int(d.get("coins", START_COINS))
	coins_shown = coins
	inv = START_INVENTORY.duplicate()
	for k in inv.keys():
		inv[k] = 0
	var saved_inv: Dictionary = d.get("inv", {})
	for k in saved_inv:
		inv[str(k)] = int(saved_inv[k])
	if not has_item("shears"): # Gran's shears: she always has them
		inv["shears"] = 1
	slots = []
	var seen := {}
	for id in d.get("slots", []):
		var sid := str(id)
		slots.append(sid if not seen.has(sid) else "") # an id sits in one slot only
		if sid != "":
			seen[sid] = true
	sync_slots()
	energy = float(d.get("energy", 100.0))
	fullness = float(d.get("fullness", 80.0))
	happiness = float(d.get("happiness", 70.0))
	love = float(d.get("love", 50.0))
	warmth = float(d.get("warmth", 70.0))
	warmth_target = warmth
	fitness = float(d.get("fitness", 45.0))
	knit_xp = int(d.get("knit_xp", 0))
	worn_quality = clampi(int(d.get("worn_quality", 1)), 1, 5)
	worn_design = str(d.get("worn_design", ""))
	if worn_quality > 1 and not Patterns.is_custom(worn_design) and Sweaters.design(worn_design).is_empty(): # a save from before the designs
		worn_design = Sweaters.design_for("common", knit_xp)
	sweaters = []
	for r in d.get("sweaters", []):
		sweaters.append(clampi(int(r), 1, 5))
	sweater_designs = []
	for x in d.get("sweater_designs", []):
		sweater_designs.append(str(x))
	sweater_fibres = []
	for x in d.get("sweater_fibres", []):
		sweater_fibres.append(str(x))
	sweater_tiers = []
	for x in d.get("sweater_tiers", []):
		sweater_tiers.append(Tiers.norm(str(x)))
	wardrobe = {}
	var wd = d.get("wardrobe", {})
	if wd is Dictionary:
		for k in wd:
			wardrobe[str(k)] = clampi(int(wd[k]), 1, 5)
	if worn_design != "" and worn_design != Sweaters.KEEPSAKE and not Patterns.is_custom(worn_design) and not wardrobe.has(worn_design): # what she has knit is always in the Lookbook
		wardrobe[worn_design] = worn_quality
	sync_sweaters()
	if worn_design != "" and not stored().has(worn_design): # a save from before the wardrobe held her sweaters: the one she has on is hers
		add_sweater(worn_quality, worn_design)
	day = int(d.get("day", 1))
	hour = float(d.get("hour", 8.0))
	house_level = int(d.get("house_level", 0))
	friends = {}
	var saved_friends: Dictionary = d.get("friends", {})
	for id in saved_friends:
		var e: Dictionary = saved_friends[id]
		friends[id] = {"familiarity": int(e.get("familiarity", 0)), "trust": int(e.get("trust", 0)), "romance": int(e.get("romance", 0)),
			"talk": int(e.get("talk", 0)), "gift": int(e.get("gift", 0)), "n": int(e.get("n", 0))}
	owns_cottage = bool(d.get("owns_cottage", false))
	sheep_count = clampi(int(d.get("sheep_count", START_SHEEP)), 0, MAX_SHEEP) # Act 1 starts with none
	flags = (d.get("flags", {}) as Dictionary).duplicate(true)
	act = clampi(int(d.get("act", 1)), 1, LAST_ACT)
