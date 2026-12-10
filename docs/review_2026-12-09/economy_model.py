#!/usr/bin/env python3
"""Knitting Empire economy model, 2026-12-09 (reviewer `economy`). Reads data/*.json; no game code is run.
Formulas copied from: sweater_sale.gd fair()/tier_value()/bulk_worth(), knit_craft.gd tier_odds()/stars_of(),
workers.gd estimate()/farm_day()/ship_price(), town_growth.gd _town_commission(), towns.gd shares_for(),
wildlife.gd catch_limit()/pen_places(), land.gd price(), kennel.gd price_of().
Sections: 1 sweater worth, 2 the wild map, 3 one granny, 4 towns and shares, 5 three players day by day,
6 endgame targets, 7 the automated farm by species (workers.gd farm_day's rule), 8 the crate, 9 all one-off sinks.
Section 5's granny column is a rough per-tier estimate; section 7 is the exact farm sum."""
import json, sys, math, itertools
R = sys.argv[1] if len(sys.argv) > 1 else '.'
J = lambda n: json.load(open(f'{R}/data/{n}.json'))
eco, wl, wk, co, tw, st = J('economy'), J('wildlife'), J('workers'), J('companies'), J('towns'), J('store_orders')
TIERS = wl['tiers']; VAL = eco['wants']['value']; SP = eco['star_price']
F = eco['market_base']['sweater'] * 1.05          # Rosa's price, mean of the 0.8..1.3 daily drift, 0 hearts (+4% a heart)
OVER = eco['wants']['over_cap_share']
def open_top(act, combed_next=True):               # sweater_sale.gd open_tiers(): the act's tier, +1 once an animal of the next is combed
    cap = TIERS.index(eco['wants']['by_act'][str(act)]); return min(cap + (1 if combed_next else 0), 5)
def tv(tier, act):                                 # tier_value()
    top = open_top(act); r = TIERS.index(tier)
    return VAL[tier] if r <= top else VAL[TIERS[top]] + OVER * (VAL[tier] - VAL[TIERS[top]])
def ev_fibre(tier, act):                           # 1 fibre + 1 lamb wool: 70% its tier, 30% one below (knit.json by_count "1")
    r = TIERS.index(tier); return 0.7 * tv(tier, act) + 0.3 * tv(TIERS[max(0, r - 1)], act)
# stars on autopilot: the two units' average, half up; an animal's stars are 50/20/15/10/5
W = [w / 100 for w in wl['stars']['weights']]
auto2 = sum(W[a] * W[b] * SP[min(5, int((2 * (a + b + 2) + 2) // 4)) - 1] for a in range(5) for b in range(5))
print(f"fair base F = {F:.1f}c (3-star Common, 0 hearts).  E[star price] of a 2-unit autopilot knit from two animals = {auto2:.2f};"
      f" from Rosa's 1-star wool = {SP[0]}; a 4-star game = {SP[3]}; 5-star = {SP[4]}")
print("\n== 1. what one sweater is worth (c), 3 stars, by act (tier_value with the act's cap) ==")
print("tier        " + "".join(f"act{a:>7}" for a in (1, 2, 3, 4)) + "   Rosa/ship share of fair")
for t in TIERS:
    print(f"{t:11s} " + "".join(f"{F * tv(t, a):10.0f}" for a in (1, 2, 3, 4)) + ("   Rosa 1.00, mailbox %.2f" % (eco['sell_prices']['sweater'] / F) if t == 'common' else f"   Rosa {eco['haggle']['rosa_share']}, mailbox {eco['haggle']['ship_share']}"))
print("lamb wool per wool: 2-wool knit = 0.50 F;  3-wool knit (75%% Common, 25%% Rare) = %.2f F in Act 1 before a Rare is combed, %.2f F after" % ((0.75 + 0.25 * (1 + OVER * (VAL['rare'] - 1))) / 3, (0.75 + 0.25 * VAL['rare']) / 3))

# ---- the wild map -------------------------------------------------------------------------------
A = {k: v for k, v in wl['animals'].items() if isinstance(v, dict)}
stock = {t: sum(a['count'] for a in A.values() if a['tier'] == t) for t in TIERS}
regrow = {t: sum(a['count'] / a['regrow_days'] for a in A.values() if a['tier'] == t) / max(1, stock[t]) for t in TIERS}
resp = wl['respawn_days']
print("\n== 2. the wild map ==")
print("tier        on map  respawn_d  new/day  coats/day per animal")
for t in TIERS: print(f"{t:11s} {stock[t]:6d} {resp[t]:9d} {stock[t] / resp[t]:8.2f} {regrow[t]:8.2f}")
print(f"TOTAL on the map at once: {sum(stock.values())};  steady supply {sum(stock[t] / resp[t] for t in TIERS):.1f} new animals a day")
def herd_units(h):                                  # units of yarn a day by tier; flock sheep (max 6) give 2 wool, penned wild 1 a coat
    return {t: h.get(t, 0) * regrow[t] for t in TIERS}
def herd_value(h, flock, act, rosa_wool=0):         # F-units a day, best recipe: each fibre + 1 wool, spare commons 2 and 2
    u = herd_units(h); common = u['common'] + 2 * flock + rosa_wool
    fib = sum(u[t] for t in TIERS[1:]); val = sum(u[t] * ev_fibre(t, act) for t in TIERS[1:])
    use = min(common, fib); spare = max(0.0, common - use); k = use / fib if fib else 0
    lone = sum(u[t] * (1 - k) * tv(t, act) / 2 for t in TIERS[1:])           # fibres with no wool partner: two of a tier, 100% that tier
    return val * k + lone + spare / 2, use + fib * (1 - k) / 2 + spare / 2   # (F-units, sweaters)
fullmap = dict(stock)
for a in (1, 2, 3, 4):
    v, n = herd_value(fullmap, 6, a)
    print(f"every animal on the map penned once (90) + 6 flock sheep, act {a}: {n:.1f} sweaters/day worth {v:.1f} F = {v * F * auto2:,.0f}c/day at autopilot stars and fair price, {v * F * SP[3]:,.0f}c if every one were a 4-star game")

# ---- grannies and kids (workers.gd estimate/farm_day, with the yields the game really gives) -----
au = wk['automation']; gr = wk['granny']; est = au['estimate']
def ship(tier, stars=2):
    plain = eco['sell_prices']['sweater'] * SP[stars - 1]
    return plain if tier == 'common' else max(plain, eco['market_base']['sweater'] * SP[stars - 1] * VAL[tier] * eco['haggle']['ship_share'])
def granny(lv, made, n, tier='common'):
    share = sum(gr['share']) / 2; L = au['levels'][lv]
    speed = L['speed'] * (1 + min(au['xp_speed'] * made, au['xp_max']))
    per = gr['hours'][est['floor'][tier]] * au['slow_start'] / speed
    sh = max(au['share_floor'], share - L['share_cut'] - min(au['circle_cut'] * max(0, n - 1), au['circle_max']))
    sw = 24 / per; gross = sw * ship(tier); eat = est['food_coins'] * 24 / wk['food']['hours']
    return dict(sw=sw, gross=gross, net=gross * (1 - sh) - eat, share=sh, hours=per)
print("\n== 3. hired hands (shipped at the mailbox's price, as the game's own estimate does) ==")
up = sum(l['price'] for l in au['levels'])
for t in ('common', 'rare', 'ultra_rare', 'legendary'):
    a, b = granny(0, 0, 1, t), granny(4, 20, 5, t)
    print(f"granny on {t:10s}: new {a['sw']:.1f}/day net {a['net']:4.0f}c (her share {a['share']:.0%});  trained {b['sw']:.1f}/day net {b['net']:4.0f}c (share {b['share']:.0%})")
print(f"one granny costs {au['hire_fee']['granny']} fee + 210 chair + {wk['needles']['price']} needles = {au['hire_fee']['granny'] + 210 + wk['needles']['price']}c, +{up}c to train fully; a kid {au['hire_fee']['kid']}c + {wk['kid']['wage']}c/day, {wk['kid']['shears_a_day']} shears/day")
g0 = granny(0, 0, 1); print(f"lamb wool given to a NEW granny nets {g0['net'] / (g0['sw'] * 3):.0f}c per wool; the same wool knitted by hand 2-and-2 and sold to Rosa at fair = {F * auto2 / 2:.0f}c per wool")
# (the whole-farm sums are in section 7 below: farm_day() ported species by species)

# ---- towns ------------------------------------------------------------------------------------
print("\n== 4. towns, commission and shares ==")
price = eco['companies']; kinds = {k['id']: k for k in co['kinds']}; rate = co['commission']
print("kind        price  sales/day  her 20%/day  payback_days   size")
for k in kinds.values():
    print(f"{k['id']:10s} {price[k['id']]:6d} {k['sales']:9d} {k['sales'] * rate:10.0f} {price[k['id']] / (k['sales'] * rate):10.1f}     {k['size'][0]}x{k['size'][1]} m")
one_each = sum(k['sales'] for k in kinds.values()); cost_each = sum(price[k] for k in kinds)
print(f"one of each of the 7 kinds: {one_each} sales -> {one_each * rate:,.0f}c/day for {cost_each:,}c + hall {price['townhall']:,}c  (payback {(cost_each + price['townhall']) / (one_each * rate):.1f} days, {(cost_each + price['townhall'] + 18000) / (one_each * rate):.1f} with Eastfield's 18,000c)")
best = max(kinds.values(), key=lambda k: k['sales'] / (k['size'][0] * k['size'][1])); n = co['max']
print(f"nothing stops 8 of one kind (town_growth.gd road_why counts shops only): 8 x {best['id']} = {8 * best['sales']:,} sales -> {8 * best['sales'] * rate:,.0f}c/day for {8 * price[best['id']] + price['townhall']:,}c")
plots = [p for p in eco['building']['plots'] if p.get('large')]
for p in plots:
    w, d = p['rect'][2], p['rect'][3]; hall_w = 11.6 + 0.5; rows = int(d // 5.5); per_row = int((w - hall_w) // 6.0)
    print(f"plot {p['name']:16s} {w}x{d} m = {w * d} m2, {p['price']:,}c, from act {p.get('from_act', 1)} (town pieces from act {eco['acts']['unlocks']['town']}): hall + {min(n, rows * per_row)} small shops fit in {rows} rows; a 14x14 cafe {'fits' if d >= 14.5 else 'does NOT fit'}")
ranks = tw['ranks']; print("ranks:", ", ".join(f"{r['name']} {r['companies']} shops/{r['decor']} decor/{r['roads']} road cells -> {rate + r['bonus']:.0%}" for r in ranks))
sh = tw['shares']; print("shares: " + "; ".join(f"{s['vid']} {s['price']:,}c -> {s['sales'] * s['cut']:,.0f}c/day ({s['price'] / (s['sales'] * s['cut']):.1f} d)" for s in sh) + f";  all four {sum(s['price'] for s in sh):,}c -> {sum(s['sales'] * s['cut'] for s in sh):,.0f}c/day")
three = 3 * one_each - kinds['cafe']['sales'] + kinds['restaurant']['sales']
print(f"3 towns, one of each kind (Saltmeadow swaps its cafe for a second restaurant): {three:,} sales -> {three * rate:,.0f}c/day at 20%, {three * (rate + 0.04):,.0f} as Boroughs, x1.25 reputation = {three * (rate + 0.04) * 1.25:,.0f}c/day")
tot3 = sum(p['price'] for p in plots) + 3 * price['townhall'] + 3 * cost_each - price['cafe'] + price['restaurant']
print(f"   cost: plots {sum(p['price'] for p in plots):,} + halls {3 * price['townhall']:,} + companies = {tot3:,}c")

# ---- a played game: one player, day by day -------------------------------------------------------
print("\n== 5. a player, day by day ==")
ACT_DAYS = {1: 25, 2: 28, 3: 28, 4: 12}
def play(label, HAND, GAME, CATCH, herd_cap, towns=True, verbose=True):
    coins = 0.0; herd = {t: 0.0 for t in TIERS}; flock = 2; wild = dict(stock); day = 0; dogs = 1
    grannies = 0; kids = 0; comps = []; halls = 0; shares = []; bought = []; log = []; first = {}
    WATCH = dict(computer=2000, horse=1500, **{'second dog': 1500, 'Eastfield Acres': 18000, 'town hall': 5000, 'Northfield Rise': 30000, 'cheapest share': 20000, 'Saltmeadow Front': 60000})
    def want(name, cost, cond=True):
        nonlocal coins
        if name in bought or not cond or coins < cost: return False
        coins -= cost; bought.append(name); log.append((day, name, cost)); return True
    out = []
    for act in (1, 2, 3, 4):
        rows = []
        for d in range(1, ACT_DAYS[act] + 1):
            day += 1; inc = dict(sweaters=0.0, grannies=0.0, commission=0.0, shares=0.0, goals=0.0, crate=0.0)
            if act == 1 and d <= 5:                              # the guided opening: about 250c in all (Wren >= 75c, Rosa at the market)
                inc['sweaters'] = 50; coins += 50; rows.append((day, 0, 0, inc)); continue
            for t in TIERS: wild[t] = min(stock[t], wild[t] + stock[t] / resp[t])
            lim = wl['catch_per_day'][act - 1] + wl['catch_per_extra_dog'] * (dogs - 1)
            n = min(lim * CATCH[act], max(0.0, herd_cap - sum(herd.values())))
            if act == 1 and d <= 7: n = 0                          # the pen, the strays and Rowan's tasks come first
            half = n / 2                                           # half the day's catch Common (wool partners), half the rarest open
            x = min(half, wild['common']); herd['common'] += x; wild['common'] -= x; n -= x; coins -= 12 * x
            for t in reversed(TIERS[:open_top(act) + 1]):
                x = min(n, wild[t]); herd[t] += x; wild[t] -= x; n -= x; coins -= 12 * x   # 4 fence edges = 12c of Steve's wood a place
            rosa = 6 if act == 1 else 0                            # Rosa's two packs a day (72c)
            v, sw = herd_value(herd, flock, act, rosa); per = v / sw if sw else 0
            hand = min(sw, HAND[act]); g4 = min(GAME, hand)
            inc['sweaters'] = F * per * ((hand - g4) * auto2 + g4 * SP[3]) - (72 if rosa else 0)   # at fair: Rosa (Common), her shop, face to face
            if grannies and sw > hand:                             # what she can't knit herself goes to the grannies and ships at dawn
                g = granny(2, 20, grannies); can = min(sw - hand, grannies * g['sw'] * 0.8)
                inc['grannies'] = can * F * per * auto2 * 0.6 * (1 - g['share']) - kids * wk['kid']['wage'] - (grannies + kids) * 7.5
            if halls: inc['commission'] = sum(kinds[k]['sales'] for k in comps) * rate
            inc['shares'] = sum(s['sales'] * s['cut'] for s in sh if s['vid'] in shares)
            inc['goals'] = {1: 1155, 2: 11000, 3: 14500, 4: 8500}[act] / ACT_DAYS[act]
            inc['crate'] = 60 if act > 1 else 20                   # a few crops a day through the crate
            upkeep = 20 + (90 / 7 if act == 1 else 0) + eco['story']['barn_rent_by_act'].get(str(act), eco['story']['barn_rent']) / 28
            coins += sum(inc.values()) - upkeep
            for k, c in WATCH.items():
                if k not in first and coins >= c and (k not in ('second dog', 'town hall') or act >= 2) and (k != 'cheapest share' or act >= 3) and (k != 'Northfield Rise' or act >= 2) and (k != 'Saltmeadow Front' or act >= 3): first[k] = day
            want('axe', 80); want('steel needles', 150); want('lantern', 45); want('computer', 2000); want('horse', 1500); want('rosewood needles', 500)
            if want('2 more sheep', 800): flock += 2
            want('silver needles', 1500); want("Marcus's house", 1000, day > 12)
            if act >= 2:
                if want('dog 2', 1500): dogs += 1
                if want('3 grannies + 2 kids', 3 * 850 + 240): grannies, kids = 3, 2
                want('Eastfield Acres', 18000)                      # Act 2 cannot end without it (goals_act2.json a2_large_plot)
                if towns:
                    if 'Eastfield Acres' in bought and want('town hall 1', 5000): halls += 1
                    for k in ('cafe', 'restaurant', 'clothing', 'yarn', 'icecream', 'homegoods', 'bakery'):
                        if halls >= 1 and want(f'{k} (town 1)', price[k]): comps.append(k)
                    if len(comps) >= 3: want('Northfield Rise', 30000)
                    if 'Northfield Rise' in bought and want('town hall 2', 5000): halls += 1
                    for k in ('restaurant', 'clothing', 'yarn', 'icecream', 'homegoods', 'bakery', 'restaurant2'):
                        if halls >= 2 and want(f'{k} (town 2)', price[k.rstrip('2')]): comps.append(k.rstrip('2'))
                if act >= 2 and want('5 more grannies + 4 kids, trained a little', 5 * 850 + 480 + 8 * 500, sw > HAND[act] + 6): grannies, kids = 8, 6
            if act >= 3:
                if not towns:                                        # the least Act 3's goals ask for: a second hall and one share
                    if want('town hall 1', 5000): halls += 1
                    want('Northfield Rise', 30000)
                    if 'Northfield Rise' in bought and want('town hall 2', 5000): halls += 1
                    if want('share: giorgio', 20000): shares.append('giorgio')
                else:
                    for s in sh:
                        if want(f"share: {s['vid']}", s['price']): shares.append(s['vid'])
                    want('Saltmeadow Front', 60000)
                    if 'Saltmeadow Front' in bought and want('town hall 3', 5000): halls += 1
                    for k in ('restaurant', 'clothing', 'yarn', 'icecream', 'homegoods', 'bakery', 'restaurant2', 'restaurant3'):
                        if halls >= 3 and want(f'{k} (town 3)', price[k.rstrip('23')]): comps.append(k.rstrip('23'))
            rows.append((day, sum(herd.values()), sw, inc))
        tot = {k: sum(r[3][k] for r in rows) for k in rows[-1][3]}
        out.append((act, rows, tot, coins))
        if verbose:
            print(f"-- {label}, Act {act} ({ACT_DAYS[act]} days): by source, coins over the act --")
            print("   " + ", ".join(f"{k} {v:,.0f}" for k, v in tot.items()) + f"  | mean {sum(tot.values()) / len(rows):,.0f}c/day | first day {sum(rows[5 if act == 1 else 0][3].values()):,.0f}c, last day {sum(rows[-1][3].values()):,.0f}c | herd {rows[-1][1]:.0f}, {rows[-1][2]:.0f} sweaters/day possible | coins in hand {coins:,.0f}")
    if verbose:
        print("   bought: " + "; ".join(f"d{dd} {nm} {c:,}" for dd, nm, c in log))
        print("   first day she could afford (holding everything else): " + ", ".join(f"{k} d{v}" for k, v in first.items()))
    return out
A = {1: 1.0, 2: 0.6, 3: 0.5, 4: 0.3}
play("COMPETENT: 10 then 14 hand-sold sweaters a day, 3 of them 4-star games, builds towns, herd capped at 100", {1: 10, 2: 14, 3: 14, 4: 14}, 3, A, 100)
play("CASUAL: 5 then 7 a day, all on autopilot, builds towns", {1: 5, 2: 7, 3: 7, 4: 7}, 0, {1: 0.5, 2: 0.3, 3: 0.3, 4: 0.2}, 100)
play("SWEATERS ONLY: competent, buys only what the acts' goals force (no companies)", {1: 10, 2: 14, 3: 14, 4: 14}, 3, A, 100, towns=False)

# ---- the four endgame targets ---------------------------------------------------------------------
print("\n== 6. endgame targets ==")
for act in (1, 2, 3, 4):
    for dg in (1, 12):
        if act == 1 and dg > 1: continue
        lim = wl['catch_per_day'][act - 1] + wl['catch_per_extra_dog'] * (dg - 1)
        print(f"catch limit act {act}, {dg} dog(s): {lim}/day -> 100 animals in {math.ceil(100 / lim)} days of catching flat out (supply {sum(stock[t] / resp[t] for t in TIERS[:open_top(act) + 2]):.0f}/day of tiers she'd want)")
dp = [eco['dogs']['price'] * eco['dogs']['price_mult'] ** i for i in range(11)]; dp = [round(p / 50) * 50 for p in dp]
print(f"11 more dogs: {dp} = {sum(dp):,}c")
per = wl['pen_fence_per_place']; print(f"pens: {per} fence edges a place -> 100 places = {100 * per} edges = about {100 * per + 10} wood = {(100 * per + 10) * 3:,}c at Steve's (30c per 10) or {math.ceil((100 * per + 10) / eco['forage']['tree_wood'])} trees; wood bag holds {eco['story']['wood_bag']['caps']} (upgrades {sum(eco['story']['wood_bag']['prices']):,}c)")
ls = eco['land_sales']; print("land: " + "; ".join(f"act {i + 1} cap {c:,} m2 = {40 + ls['per_m2'] * c:,.0f}c" for i, c in enumerate(ls['cap_by_act'])) + ";  the whole walking grid is 424 x 210 = 89,040 m2, the open part about 68,700 m2")
b = eco['building']; e = 2 * (8 + 6) + 20
print(f"a house floor of 16 x 12 m, 6 rooms: about {e} wall edges = {e * b['wall']:,}c or {e * b['wall_wood']} wood ({e * b['wall_wood'] * 3:,}c of Steve's wood), stairs {b['stairs']['coins']}c, 48 floor cells {48 * 14}c; three such floors about {3 * (e * b['wall'] + 48 * 14) + 2 * b['stairs']['coins']:,}c in coins, {3 * (e * b['wall_wood'] * 3 + 48 * 14) + 2 * b['stairs']['wood'] * 3:,}c by buying wood")
fu = [i for i in J('furniture')['items'] if isinstance(i, dict) and i.get('shop')]
print(f"the whole catalogue, one of each of {len(fu)} pieces: {sum(i.get('price', 0) for i in fu):,}c")
# ==== 7. the farm BY SPECIES, as workers.gd farm_day() has it (added after review) ====================
# A granny knits 1 fibre + 2 lamb wool (70% the fibre's tier, 30% one below) or 3 lamb wool (workers.gd _start()).
# Angora and hare fibre are FIBRES: they need two lamb wool each. Lamb wool comes only from sheep:
# a flock sheep 2 a day (max_sheep 6), a penned wild sheep 1 a coat (wildlife.gd combed()), Rosa 6 a day.
print("\n== 7. the automated farm by species (workers.gd farm_day's own rule) ==")
AN = {k: v for k, v in wl['animals'].items() if isinstance(v, dict)}
def est_tier(t): return t if t in est['floor'] else 'legendary'
def ship2(tier, share, plain_c, stars=2):
    plain = plain_c * SP[stars - 1]
    return plain if tier == 'common' else max(plain, eco['market_base']['sweater'] * SP[stars - 1] * VAL[tier] * share)
def farm2(herd, flock, lv, wild_wool=1.0, units=3, share=None, plain_c=None, ng=None, nk=None):
    share = eco['haggle']['ship_share'] if share is None else share; plain_c = eco['sell_prices']['sweater'] if plain_c is None else plain_c
    shears = float(flock); wool = 2.0 * flock; fib = {}
    for sp, n in herd.items():
        a = AN[sp]; per = n / max(1, a['regrow_days']); shears += per
        if a.get('fibre', 'wool') in ('wool', ''): wool += per * wild_wool
        else: fib[a['tier']] = fib.get(a['tier'], 0) + per
    kids_need = math.ceil(shears / wk['kid']['shears_a_day']); nk = kids_need if nk is None else nk
    done = min(1.0, nk * wk['kid']['shears_a_day'] / max(shears, .01)); wool *= done; wool0 = wool
    by = {}; hours = 0.0; count = 0.0; wper = units - 1; idle = 0.0
    n_for_share = ng if ng else 8
    for t in reversed(TIERS):
        have = fib.get(t, 0) * done; u = min(have, wool / wper); idle += have - u
        if u <= 0: continue
        wool -= u * wper; lo = TIERS[max(0, TIERS.index(t) - 1)]
        by[t] = by.get(t, 0) + .7 * u; by[lo] = by.get(lo, 0) + .3 * u; count += u
        hours += u * granny(lv, 20, n_for_share, est_tier(t))['hours']
    plain = wool / units; by['common'] = by.get('common', 0) + plain; count += plain; hours += plain * granny(lv, 20, n_for_share)['hours']
    gr_need = math.ceil(hours / 24); ng = gr_need if ng is None else ng
    can = min(1.0, ng * 24 / max(hours, .01)); gross = sum(n * can * ship2(t, share, plain_c) for t, n in by.items())
    sh = granny(lv, 20, ng)['share']; eat = (ng + nk) * est['food_coins'] * 24 / wk['food']['hours']
    return dict(shears=shears, kids=nk, grannies=ng, sweaters=count * can, wool=wool0, idle=idle, gross=gross, net=gross * (1 - sh) - nk * wk['kid']['wage'] - eat)
def show(name, d): print(f"{name}: {d['shears']:.0f} shears/day ({d['kids']} kids), lamb wool {d['wool']:.0f}/day, {d['sweaters']:.1f} sweaters/day ({d['grannies']} grannies), {d['idle']:.1f} fibre units a day left without wool, gross {d['gross']:,.0f}c, NET {d['net']:,.0f}c/day")
wholemap = {sp: a['count'] for sp, a in AN.items()}
show("whole map (90, 16 of them sheep) + 6 flock, trained (lv 4)", farm2(wholemap, 6, 4))
show("whole map + 6 flock, NEW grannies (lv 0)", farm2(wholemap, 6, 0))
chk = dict(sheep=60, rabbit=30, fox=20, raccoon=20, beaver=10, mink=10, lynx=4, sable=4)
show("helpers check's 'full farm' as farm_day() counts it (every sheep 2 wool), 20 grannies 20 kids", farm2(chk, 0, 4, wild_wool=2.0, ng=20, nk=20))
chk2 = dict(chk, sheep=54)
show("the same herd with the game's real yield (6 flock sheep at 2, 54 wild at 1), 20 grannies 20 kids", farm2(chk2, 6, 4, ng=20, nk=20))
rare44 = dict(cashmere_goat=1, chinchilla=1, vicuna=1, sea_otter=1, sable=2, lynx=2, otter=2, sand_cat=2, alpaca=2, beaver=3, mink=3, coyote=3, muskrat=3, jackal=3, fox=5, raccoon=5, nutria=5)
tuned = dict(rare44, sheep=50)
show("100 animals tuned for grannies: 6 flock + 50 wild sheep + the map's 44 rarest, trained", farm2(tuned, 6, 4))
show("100 animals, sheep-heavy: 6 flock + 94 wild sheep, trained", farm2(dict(sheep=94), 6, 4))
print("-- the proposal: haggle.ship_share 0.75, sell_prices.sweater 85, grannies knit two units (1 fibre + 1 wool, or 2 wool) --")
show("whole map + 6 flock, trained", farm2(wholemap, 6, 4, units=2, share=0.75, plain_c=85))
show("100 tuned, trained", farm2(tuned, 6, 4, units=2, share=0.75, plain_c=85))
show("whole map + 6 flock, trained, prices only (no recipe change)", farm2(wholemap, 6, 4, share=0.75, plain_c=85))
show("whole map + 6 flock, trained, recipe only (no price change)", farm2(wholemap, 6, 4, units=2))
for a in (2, 3, 4):
    v, n = herd_value(dict(stock), 6, a); print(f"by hand, the same whole map, act {a}: {n:.1f} sweaters/day = {v * F * auto2:,.0f}c/day at fair price on autopilot stars (nobody can knit and sell 34 a day by hand)")

# ==== 8. the crate ===================================================================================
print("\n== 8. crops through the crate ==")
cr = J('crops'); seeds = eco['store']['seeds']; buyers = 10; mean_take = (1 + cr['crate']['max_take']) / 2
print(f"buyers: the cast's {buyers} villagers, once a day each (main.gd _villager_actions -> food.rows_for), 1..{cr['crate']['max_take']} units of one kind (mean {mean_take:.0f}); crate holds {cr['crate']['cap']}")
print("crop          days  yield sell stock  seed c/bed  c per bed-day   demand/day  beds to meet it  coins/day net of seed")
for v in cr['crops']:
    s = seeds.get(v['id'], [1, 0]); seed = s[1] / s[0]; days = v['hours'] / 24; dem = buyers * mean_take
    beds = dem / (v['yield'] / days); net = dem * v['sell'] - beds * seed / days
    print(f"{v['id']:13s} {days:4.0f} {v['yield']:5} {v['sell']:5} {v.get('stock', 1):5}  {seed:8.1f} {(v['yield'] * v['sell'] - seed) / days:10.1f} {dem:12.0f} {beds:12.0f} {net:16,.0f}")

# ==== 9. every one-off sink, summed ==================================================================
print("\n== 9. all one-off sinks ==")
dogs11 = sum(round(eco['dogs']['price'] * eco['dogs']['price_mult'] ** i / eco['dogs'].get('round', 50)) * eco['dogs'].get('round', 50) for i in range(11))
town_full = sum(price[k] for k in kinds) + price['restaurant']        # one of each + a second restaurant = 8 shops
town_nocafe = town_full - price['cafe'] + price['restaurant']
S = [("needles steel..ebony", 5650), ("computer, horse, Marcus's house", 4500), ("wood bags", sum(eco['story']['wood_bag']['prices'])), ("11 more dogs", dogs11),
     ("20 grannies fully trained", 20 * (au['hire_fee']['granny'] + 210 + wk['needles']['price'] + up)), ("all five plots", sum(p['price'] for p in eco['building']['plots'])),
     ("3 halls", 3 * price['townhall']), ("24 companies (8 a town; no cafe on Saltmeadow)", 2 * town_full + town_nocafe), ("4 shop shares", sum(s['price'] for s in sh)),
     ("land to Act 3's cap (40,000 m2)", 40 + int(1.5 * 40000)), ("one of every catalogue piece", 39355), ("an 18-room, 3-floor house in coins", 14016), ("the giant's goat ground", 2000)]
for n, c in S: print(f"  {n:50s} {c:9,}")
print(f"  {'TOTAL':50s} {sum(c for _, c in S):9,}   (+120,000 if she buys land to Act 4's 120,000 m2 cap, which is more than the map)")
