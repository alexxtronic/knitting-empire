extends RefCounted
## Buying her own sweater back (Alex, 2026-12-03: "should always be able to buy your sweater back if a
## local is wearing it"). Anyone she sold or gave a sweater to (a named villager, a townsperson, a hamlet
## keeper, a company's keeper or newcomer) has "Buy your sweater back (Nc)" on their menu for as long as
## they keep it. What they hold is `Game.flags["npc_sweater_info"]`: vid -> {design, stars, tier, fibre,
## paid}, written when the sweater changes hands (main.sell_sweater_to, empire.give) beside the older
## `npc_sweaters` (vid -> design, which dresses the ones with a fitted model). A save from before it has
## only the design: Common, one star, nothing paid, so its price is the plain fair price.
## The price (data/economy.json "haggle" "buy_back", drafts): what they paid, times `mult`, up to the
## haggle step. A markup, so selling and buying back can't be looped for the sale's friendship, and
## what they paid rather than today's fair price so a sweater she sold dear isn't cheap to get back.
## Buying back is not a sale: no ledger, no goals; they can't be sold another the same day
## (`npc_sweater_day` is today), and it isn't an act of friendship either way.
## Every line and number is a draft.

const Data = preload("res://scripts/data.gd")
const Sweaters = preload("res://scripts/sweaters.gd")
const Tiers = preload("res://scripts/tiers.gd")
const SweaterSale = preload("res://scripts/sweater_sale.gd")

const LINES := ["Oh, you want it back? Of course. Here you are.", "I'll miss it, but it's yours. Take it.", "It's been so warm. Go on, then, it's only fair."]


static func cfg() -> Dictionary:
	return (Data.economy().get("haggle", {}) as Dictionary).get("buy_back", {}) as Dictionary


static func info() -> Dictionary:
	var f: Variant = Game.flag("npc_sweater_info", {})
	return f if f is Dictionary else {}


## Written when `vid` is given a sweater: `sw` as Game.remove_sweater() returns it, and what they paid.
static func note(vid: String, sw: Dictionary, paid: int) -> void:
	var all: Dictionary = info().duplicate()
	all[vid] = {"design": str(sw.get("design", "")), "stars": int(sw.get("stars", 1)), "tier": Tiers.norm(str(sw.get("tier", "common"))),
		"fibre": str(sw.get("fibre", "")), "paid": paid}
	Game.set_flag("npc_sweater_info", all)


## What `vid` has of hers, as {design, stars, tier, fibre, paid}; {} if nothing.
static func record(vid: String) -> Dictionary:
	var r: Variant = info().get(vid, null)
	if r is Dictionary:
		return (r as Dictionary).duplicate()
	var design := str((Game.flag("npc_sweaters", {}) as Dictionary).get(vid, ""))
	if design == "":
		return {}
	var d := Sweaters.design(design)
	return {"design": design, "stars": 1, "tier": Tiers.norm(str(d.get("tier", "common"))), "fibre": "", "paid": 0}


static func price(rec: Dictionary, main: Node) -> int:
	var base := int(rec.get("paid", 0))
	if base <= 0:
		base = main.sale.fair(int(rec.get("stars", 1)), str(rec.get("tier", "common")))
	var step := maxi(1, int(SweaterSale.cfg("step", 5)))
	return maxi(step, int(ceil(float(base) * float(cfg().get("mult", 1.25)) / float(step))) * step)


static func rows_for(v, main: Node) -> Array:
	var rec := record(v.vid)
	if rec.is_empty():
		return []
	var p := price(rec, main)
	var ok: bool = Game.coins >= p
	var label := "Buy your sweater back  (%dc)" % p if ok else "Buy your sweater back  (%dc · need %dc more)" % [p, p - Game.coins]
	return [{"id": "buyback", "label": label, "enabled": ok}]


## She pays; they take it off and she has it again as itself. Returns whether it went through.
static func buy(v, main: Node) -> bool:
	var rec := record(v.vid)
	if rec.is_empty():
		return false
	var p := price(rec, main)
	if Game.coins < p:
		main.hud.show_toast("You need %dc more to buy it back." % (p - Game.coins))
		return false
	Game.coins -= p
	var all: Dictionary = info().duplicate()
	all.erase(v.vid)
	Game.set_flag("npc_sweater_info", all)
	var worn: Dictionary = (Game.flag("npc_sweaters", {}) as Dictionary).duplicate()
	worn.erase(v.vid)
	Game.set_flag("npc_sweaters", worn) # main._update_sweater() takes it off them
	var days: Dictionary = (Game.flag("npc_sweater_day", {}) as Dictionary).duplicate()
	days[v.vid] = Game.day # no new sweater for them today, and the rebuy wait starts again
	Game.set_flag("npc_sweater_day", days)
	var design := str(rec.get("design", ""))
	Game.add_sweater(int(rec.get("stars", 1)), design, str(rec.get("tier", "common")))
	Game.sweater_fibres[Game.sweater_fibres.size() - 1] = str(rec.get("fibre", ""))
	var name := str(Sweaters.design(design).get("name", "your sweater"))
	main._say(v, str(LINES[(Game.day + str(v.vid).length()) % LINES.size()]))
	main.hud.show_toast("Bought back %s from %s for %dc." % [name, v.title, p])
	return true
