## A sweater's rarity (Alex, 2026-12-03: "the animal tiers & the sweater grade should use the exact
## same language"): the six animal tiers, Common, Rare, Ultra Rare, Legendary, Mythic, Fabled, with
## their names and colours from data/wildlife.json "tier_names" and "tier_colors". A sweater's tier
## comes from its yarn (knit_craft.gd); its stars (1..5) are the knit's quality, a separate thing.
## Preload it: const Tiers = preload("res://scripts/tiers.gd").

const Data = preload("res://scripts/data.gd")

const IDS := ["common", "rare", "ultra_rare", "legendary", "mythic", "fabled"]


static func _wild() -> Dictionary:
	return Data.load_json("wildlife")


## 0 (Common) .. 5 (Fabled); an unknown id (or "plain", sheep's wool) is Common.
static func rank(t: String) -> int:
	return maxi(0, IDS.find(t))


static func at(r: int) -> String:
	return IDS[clampi(r, 0, IDS.size() - 1)]


## A tier id as it is written ("plain" and "" are Common).
static func norm(t: String) -> String:
	return IDS[rank(t)]


static func name_of(t: String) -> String:
	var n: Dictionary = _wild().get("tier_names", {})
	return str(n.get(norm(t), norm(t).capitalize().replace("_", " ")))


static func color_of(t: String) -> Color:
	var c: Dictionary = _wild().get("tier_colors", {})
	return Color(str(c.get(norm(t), "#c9c2b4")))


## The tier of a yarn: sheep's wool ("wool", "") is Common, a wild fibre its own.
static func of_fibre(fibre: String) -> String:
	if fibre == "" or fibre == "wool":
		return "common"
	return norm(str(((_wild().get("fibres", {}) as Dictionary).get(fibre, {}) as Dictionary).get("tier", "common")))


## "Rare ★★★": a sweater as players read it.
static func label(t: String, stars: int) -> String:
	return "%s %s" % [name_of(t), "★".repeat(clampi(stars, 1, 5))]
