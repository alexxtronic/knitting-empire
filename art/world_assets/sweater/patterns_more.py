"""The hundred designs added on 2026-12-03 (Alex: "create 100 more designs and spread them out amongst the
six rarities so that there are around 40% common, progressively less up to fabled ... For the higher
rarity designs, make them more silly like hamburgers and weird surreal painting vibe and Mona Lisa, van
gogh, portrait of a farmer and things like that").

patterns.py imports this and adds designs() to its SWEATERS. Common and Rare are proper knitwear (stripes,
tweeds, peerie bands, Nordic yokes, checks, little intarsia motifs); Ultra Rare are bold pictures; Legendary
are giant foods; Mythic are famous public-domain paintings and surreal scenes of our own; Fabled are the
silliest mash-ups. Every picture is drawn here stitch by stitch from shapes, nothing traced or downloaded.

The pictures sit in the part of the torso that shows from the front (measured on Nora in the game on
2026-12-03 with a striped calibration map: columns 67 +- 24, rows 9 to 58 of the 135 x 80 torso). Pic
works in units across that window: x -10 (her right) .. 10, y 0 (top) .. 17.4, one unit about 2.2 cm,
so a circle is round on the knit (a stitch is 9 mm wide and 7.5 mm tall).

Names, about lines and tiers are drafts until Alex approves them. The paintings copied are all long in the
public domain (Leonardo, Van Gogh, Hokusai, Munch, Vermeer, Grant Wood's American Gothic (1930, public
domain in the US), Whistler, Monet, Botticelli, David); the surreal ones (melting clocks, floating apples, a
pipe, an eye moon) are our own scenes, with no titles or compositions taken from anyone in copyright.
"""
import math

import numpy as np

P = None   # the patterns module, set by designs()

TOP, WIN_W, WIN_H = 9, 48, 50      # the front window in stitches (see above)
UX, UY = 2.4, 2.88                 # stitches and rows per unit


class Pic:
    """Shapes drawn onto the torso's stitch grid in the front window's units; every shape is a mask."""

    def __init__(self, grid):
        self.g = grid
        H, W = grid.shape
        rr, cc = np.mgrid[0:H, 0:W]
        d = cc + 0.5 - W / 2.0
        d = ((d + W / 2.0) % W) - W / 2.0
        self.X = d / UX
        self.Y = (rr + 0.5 - TOP) / UY
        self.H = WIN_H / UY
        self.box = (np.abs(self.X) <= 10.0) & (self.Y >= 0) & (self.Y <= self.H)

    # shapes
    def c(self, x, y, r):
        return (self.X - x) ** 2 + (self.Y - y) ** 2 <= r * r

    def e(self, x, y, rx, ry, a=0.0):
        ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
        dx, dy = self.X - x, self.Y - y
        u, v = dx * ca + dy * sa, -dx * sa + dy * ca
        return (u / rx) ** 2 + (v / ry) ** 2 <= 1.0

    def r(self, x0, y0, x1, y1):
        return (self.X >= min(x0, x1)) & (self.X <= max(x0, x1)) & (self.Y >= min(y0, y1)) & (self.Y <= max(y0, y1))

    def ring(self, x, y, r0, r1):
        d = (self.X - x) ** 2 + (self.Y - y) ** 2
        return (d <= r1 * r1) & (d >= r0 * r0)

    def poly(self, pts):
        x, y = self.X, self.Y
        inside = np.zeros(x.shape, dtype=bool)
        n = len(pts)
        for i in range(n):
            x0, y0 = pts[i]
            x1, y1 = pts[(i + 1) % n]
            if y0 == y1:
                continue
            cross = (y0 > y) != (y1 > y)
            xi = x0 + (y - y0) * (x1 - x0) / (y1 - y0)
            inside ^= cross & (x < xi)
        return inside

    def ln(self, pts, w):
        out = np.zeros(self.X.shape, dtype=bool)
        for (x0, y0), (x1, y1) in zip(pts[:-1], pts[1:]):
            px, py = self.X - x0, self.Y - y0
            dx, dy = x1 - x0, y1 - y0
            L = dx * dx + dy * dy or 1e-9
            t = np.clip((px * dx + py * dy) / L, 0, 1)
            out |= np.hypot(px - t * dx, py - t * dy) <= w / 2.0
        return out

    def spiral(self, x, y, r0, r1, turns, w, start=0.0, sign=1):
        n = int(40 * turns) + 2
        pts = []
        for i in range(n):
            f = i / (n - 1)
            a = start + sign * f * turns * 2 * math.pi
            rad = r0 + (r1 - r0) * f
            pts.append((x + rad * math.cos(a), y + rad * math.sin(a)))
        return self.ln(pts, w)

    def wave(self, y, amp, period, w, phase=0.0, x0=-11, x1=11):
        pts = [(xx, y + amp * math.sin((xx + phase) / period * 2 * math.pi)) for xx in np.linspace(x0, x1, 60)]
        return self.ln(pts, w)

    def below_wave(self, y, amp, period, phase=0.0):
        return self.Y >= y + amp * np.sin((self.X + phase) / period * 2 * math.pi)

    def inner(self, m):
        return (np.abs(self.X) <= 10.0 - m) & (self.Y >= m) & (self.Y <= self.H - m)

    # painting
    def put(self, mask, c, clip=True):
        if clip:
            mask = mask & self.box
        self.g[mask] = c

    def fill(self, c):
        self.g[self.box] = c

    def frame(self, c, t=0.75, inner_c=None):
        self.put(self.box & ~self.inner(t), c)
        if inner_c is not None:
            self.put(self.inner(t) & ~self.inner(t + 0.35), inner_c)

    def dots(self, mask, c, every=(3, 2), seed=0):
        """Every few stitches inside mask (a stitch pattern: seeds, sprinkles)."""
        H, W = self.g.shape
        rr, cc = np.mgrid[0:H, 0:W]
        m = mask & ((cc + (rr // every[1]) * 2 + seed) % every[0] == 0) & (rr % every[1] == 0)
        self.put(m, c)

    def speckle(self, mask, colours, rate, seed):
        rng = np.random.default_rng(seed)
        m = mask & (rng.random(self.g.shape) < rate) & self.box
        self.g[m] = rng.choice(colours, size=int(m.sum()))


# --- small motifs (one string a row; letters are mapped to colours per design) ------------------------

ACORN = ["..b..", ".ccc.", "ccccc", ".aaa.", ".aaa.", "..a.."]
CHERRY = ["....gg.", "...g...", "..g.g..", ".g...g.", "rr..rr.", "rrr.rrr", ".r...r."]
CARROT = ["g.g.g", ".ggg.", "ooooo", ".ooo.", ".ooo.", "..o..", "..o.."]
PUMPKIN = ["...g...", ".ooOoo.", "ooOoOoo", "ooOoOoo", ".ooOoo."]
HOLLY = ["g.......g", "gg.....gg", ".ggg.ggg.", "..gg.gg..", "...rrr...", "....r...."]
SNOWMAN = ["..kkk..", ".kkkkk.", "..www..", ".wwoww.", ".rrrrr.", ".wwwww.", "wwwkwww", "wwwwwww", ".wwwww."]
CANE = [".rwr.", "w...w", "r...r", "w....", "r....", "w....", "r...."]
APPLE = ["...b.gg", "...b...", ".rr.rr.", "rrrrrrr", "rrrrrrr", "rrrrrrr", ".rrrrr.", "..r.r.."]
BUNNY = ["...w.w...", "...w.w...", "...w.w...", "..wwwww..", "..wkwkw..", "..wwpww..", ".wwwwwww.",
         "wwwwwwwww", "wwwwwwwww", ".ww...ww."]
DUCK = [".yyy.....", "yykyoo...", ".yyy.....", "..yyy..y.", ".yyyyyyy.", ".yyyyyyy.", "..yyyyy..", "...o.o..."]
HEDGEHOG = ["...bbbb....", "..bBbBbb...", ".bBbBbBbtt.", "bBbBbBbtttk", ".bbbbbbtt..", "..t...t...."]
WHALE = [".........b.b", "..bbbbb...b.", ".bbbbbbbbbb.", "bkbbbbbbbb..", "bbbbbbbbb...", ".wwwwww....."]
CLOVER = [".gg.gg.", "ggggggg", ".ggggg.", "ggggggg", ".gg.gg.", "...g...", "....g.."]
CAT = ["k...k..", "kk.kk..", "kkkkk..", "kykyk..", "kkkkk.k", ".kkkk.k", ".kkkkkk", ".k.k.k."]
BIRD = ["..bb....", ".bkbb...", "obbbbb..", "..bbbbbb", "..rrbbb.", "...rr...", "...o.o.."]
MITTEN = ["..rrr...", ".rrrrr..", ".rrrrr.r", ".rwrwrrr", ".rrrrrrr", ".rrrrrr.", ".wwwww..", ".wwwww.."]
ANCHOR = ["...x...", "..x.x..", "...x...", ".xxxxx.", "...x...", "...x...", "x..x..x", "xx.x.xx", ".xxxxx."]
APPLETREE = ["..ggggg..", ".gggrggg.", "ggrggggrg", "gggggrggg", ".grggggg.", "..ggggg..", "....b....",
             "....b....", "...bbb..."]
CHALET = ["....r....", "...rrr...", "..rrrrr..", ".rrrrrrr.", "rrrrrrrrr", ".bbbbbbb.", ".bybbbyb.",
          ".bbbdbbb.", ".bbbdbbb."]
SELBU = [".....x.....", "....xxx....", ".x..xxx..x.", ".xx.xxx.xx.", "..xx.x.xx..", "xxxxx.xxxxx",
         "..xx.x.xx..", ".xx.xxx.xx.", ".x..xxx..x.", "....xxx....", ".....x....."]
LEAF = ["...g..", "..ggg.", ".ggggg", "gggggg", ".gggg.", "..g...", ".g...."]
FISH = ["..xx...x", ".xxxx.xx", "xkxxxxx.", ".xxxx.xx", "..xx...x"]
HEART = [".xx.xx.", "xxxxxxx", "xxxxxxx", ".xxxxx.", "..xxx..", "...x..."]
SESAME = ["x"]

# peerie rows: periodic across the round, one string a row
P_ZIG = ["x.......", ".x.....x", "..x...x.", "...x.x..", "....x..."]
P_DIAMOND = ["...x....", "..x.x...", ".x...x..", "x.....x.", ".x...x..", "..x.x...", "...x...."]
P_CROSS = [".x..", "xxx.", ".x.."]
P_DOTS = ["x...", "....", "..x.", "...."]
P_XO = ["...x....", "..x.x...", ".x...x..", "x..x..x.", ".x...x..", "..x.x...", "...x...."]
P_STEP = ["xx..", ".xx.", "..xx", "x..x"]
P_CHECK = ["xx..", "xx..", "..xx", "..xx"]
P_TREE = ["...x....", "..xxx...", ".xxxxx..", "xxxxxxx.", "...x...."]


def bm(rows, **key):
    return P.bitmap(rows, {k: v for k, v in key.items()})


def periodic(grid, rows, y, c, shift=0):
    """A peerie band: rows repeat round the whole grid, centred on the front, from row y down."""
    H, W = grid.shape
    n = len(rows[0])
    for j, row in enumerate(rows):
        yy = y + j
        if not 0 <= yy < H:
            continue
        for x in range(W):
            if row[(x - W // 2 + n // 2 + shift) % n] == "x":
                grid[yy, x] = c


def stripe_rows(a, seq, start=0):
    """Stripes from the bottom up: seq is (rows, colour) repeated; rows above `start` from the top stay."""
    H = a.shape[0]
    period = sum(n for n, _ in seq)
    for y in range(start, H):
        k = (H - 1 - y) % period
        acc = 0
        for n, c in seq:
            if k < acc + n:
                if c is not None:
                    a[y, :] = c
                break
            acc += n


# --- common ------------------------------------------------------------------------------------------

def stripes(seq, rib=None, sleeves=True, start=0):
    def draw(parts, marks):
        g = P._plain(parts, 0)
        t, s = P._body(g)
        stripe_rows(t, seq, start)
        if sleeves:
            stripe_rows(s, seq, 6)
        if rib is not None:
            P._ribs(g, rib)
        return g
    return draw


def rugby(parts, marks):
    g = P._plain(parts, 0)
    t, s = P._body(g)
    c = marks["chest"]
    t[c - 2:c + 9, :] = 1
    t[c - 2, :] = t[c + 8, :] = 2
    s[18:26, :] = 1
    P._ribs(g, 1)
    g["collar"][:, :] = 2
    return g


def sunset_bands(parts, marks):
    g = P._plain(parts, 0)
    t, s = P._body(g)
    for a in (t, s):
        H = a.shape[0]
        for i, c in enumerate((1, 2, 3, 4)):
            a[H - 4 * (i + 1) - 2:H - 4 * i - 2, :] = c
    P._ribs(g, 1)
    return g


def raglan_tip(parts, marks):
    g = P._plain(parts, 0)
    t, s = P._body(g)
    t[:12, :] = 1
    t[12, :] = 2
    s[:10, :] = 1
    s[10, :] = 2
    g["collar"][:, :] = 1
    return g


def ticking(parts, marks):
    g = P._plain(parts, 0)
    for a in P._body(g):
        W = a.shape[1]
        for x in range(W):
            k = (x - W // 2) % 8
            if k in (0, 2):
                a[:, x] = 1
            elif k == 1:
                a[:, x] = 2
    return g


def guernsey(parts, marks):
    """Tonal, like a fisherman's guernsey: seed stitch over the yoke (here a darker shade stitch by
    stitch), a ridge under it, plain below with a ladder up each side."""
    g = P._plain(parts, 0)
    t, s = P._body(g)
    H, W = t.shape
    yk = marks["chest"] + 2
    for y in range(0, yk):
        for x in range(W):
            if (x + y) % 2 == 0:
                t[y, x] = 1
    t[yk:yk + 2, :] = 1
    for side in (W // 4, 3 * W // 4):
        for y in range(yk + 2, H):
            if y % 3 == 0:
                t[y, side - 1:side + 2] = 1
    for y in range(0, 12):
        for x in range(s.shape[1]):
            if (x + y) % 2 == 0:
                s[y, x] = 1
    P._ribs(g, 1)
    return g


def cable_rope(parts, marks):
    """Rope cables up the front and sleeves, drawn as a darker and a lighter shade of the yarn."""
    g = P._plain(parts, 0)
    for a in P._body(g):
        H, W = a.shape
        for cx in range(W // 2 % 12, W, 12):
            for y in range(H):
                for i in range(6):
                    x = (cx - 3 + i) % W
                    k = (i + y) % 8
                    if k in (0, 1):
                        a[y, x] = 1
                    elif k == 4:
                        a[y, x] = 2
            for y in range(H):
                a[y, (cx - 5) % W] = 1
                a[y, (cx + 4) % W] = 1
    return g


def peerie_bands(motifs, cols, every=11, rib=None):
    """Bands of little Fair Isle motifs stacked down the body, each in its own colour."""
    def draw(parts, marks):
        g = P._plain(parts, 0)
        t, s = P._body(g)
        for a, y0 in ((t, 4), (s, 6)):
            y, i = y0, 0
            while y < a.shape[0] - 6:
                m = motifs[i % len(motifs)]
                periodic(a, m, y, cols[i % len(cols)])
                y += len(m) + every - 6
                i += 1
        if rib is not None:
            P._ribs(g, rib)
        return g
    return draw


def fair_yoke(motif, c1, c2, rib=None):
    """A simple Fair Isle yoke: peerie, a band of motifs, peerie; a peerie border above each cuff."""
    def draw(parts, marks):
        g = P._plain(parts, 0)
        t, s = P._body(g)
        top = 2
        periodic(t, P_CROSS, top, c2)
        periodic(t, motif, top + 5, c1)
        periodic(t, P_CROSS, top + 6 + len(motif), c2)
        Hs = s.shape[0]
        periodic(s, motif if len(motif) < 6 else P_ZIG, Hs - 12, c1)
        if rib is not None:
            P._ribs(g, rib)
        return g
    return draw


def border(motif, c1, c2):
    """A deep Nordic border round the hem and above the cuffs, the rest plain."""
    def draw(parts, marks):
        g = P._plain(parts, 0)
        t, s = P._body(g)
        for a in (t, s):
            H = a.shape[0]
            periodic(a, P_DOTS, H - 22, c2)
            periodic(a, motif, H - 18, c1)
            periodic(a, P_STEP, H - 8, c2)
        P._ribs(g, c1)
        return g
    return draw


def star_yoke(parts, marks):
    g = P._plain(parts, 0)
    t, s = P._body(g)
    star = bm(SELBU, x=1)
    W = t.shape[1]
    periodic(t, P_STEP, 2, 2)
    P._band(t, star, 8, round(W / 15))
    for i in range(round(W / 15)):
        x = round(i * W / round(W / 15) + W / 2 + W / round(W / 15) / 2) % W
        t[13, x] = 2
    periodic(t, P_STEP, 21, 2)
    P._band(s, star, 10, 3)
    P._ribs(g, 1)
    return g


def lice(parts, marks):
    """Norwegian lice: tiny dots of a second colour all over, under a patterned yoke."""
    g = P._plain(parts, 0)
    t, s = P._body(g)
    for a, y0 in ((t, 16), (s, 12)):
        H, W = a.shape
        for y in range(y0, H, 4):
            for x in range(W):
                if (x + (y // 4) * 3) % 6 == 0:
                    a[y, x] = 1
    periodic(t, P_DIAMOND, 4, 1)
    t[12, :] = 2
    periodic(s, P_CROSS, 4, 2)
    P._ribs(g, 1)
    return g


def scatter_design(motifs, density, seed, rib=None, sleeves=True, rows=None):
    """Little motifs dropped all over without touching."""
    def draw(parts, marks):
        g = P._plain(parts, 0)
        t, s = P._body(g)
        P._scatter(t, motifs, density, seed, rows=rows, pad=2)
        if sleeves:
            P._scatter(s, motifs, density * 1.3, seed + 1, rows=(4, s.shape[0] - 4), pad=2)
        if rib is not None:
            P._ribs(g, rib)
        return g
    return draw


def chest_motif(motif, k=2, row=None, scatter=None, rib=None, sleeve=None):
    """One motif big on the chest; optional little scatter round it and on the sleeves."""
    def draw(parts, marks):
        g = P._plain(parts, 0)
        t, s = P._body(g)
        if scatter:
            P._scatter(t, scatter[0], scatter[1], scatter[2], pad=2)
            P._scatter(s, scatter[0], scatter[1] * 1.3, scatter[2] + 1, rows=(4, s.shape[0] - 4), pad=2)
        m = P.big(motif, k) if k > 1 else motif
        h, w = m.shape
        y = (marks["chest"] + 4) if row is None else row
        H, W = t.shape
        t[y - 2:y + h + 2, (W // 2 - w // 2 - 3) % W:(W // 2 - w // 2 - 3) % W + w + 6] = 0
        P.stamp(t, m, W // 2 - w // 2, y)
        if sleeve is not None:
            P.stamp(s, sleeve, s.shape[1] // 2 - sleeve.shape[1] // 2, 12)
        if rib is not None:
            P._ribs(g, rib)
        return g
    return draw


def motif_band(motif, rows_at, n, stripe_c, rib=None, flip=False, sleeve_motif=None):
    """A row of motifs across the chest between two lines, the same smaller on the sleeves."""
    def draw(parts, marks):
        g = P._plain(parts, 0)
        t, s = P._body(g)
        y = marks["chest"] + rows_at
        h = motif.shape[0]
        t[y - 3, :] = t[y + h + 2, :] = stripe_c
        P._band(t, motif, y, n, flip=flip)
        sm = sleeve_motif if sleeve_motif is not None else motif
        s[10, :] = s[12 + sm.shape[0] + 1, :] = stripe_c
        P._band(s, sm, 12, 3, flip=flip)
        if rib is not None:
            P._ribs(g, rib)
        return g
    return draw


def checks(size, c1, c2=None, line=None):
    """Gingham and buffalo checks: c1 where a band crosses one way, c2 where both cross."""
    def draw(parts, marks):
        g = P._plain(parts, 0)
        for a in P._body(g):
            H, W = a.shape
            rr, cc = np.mgrid[0:H, 0:W]
            bx = ((cc - W // 2) // size) % 2 == 0
            by = ((H - 1 - rr) // size) % 2 == 0
            a[bx ^ by] = c1
            if c2 is not None:
                a[bx & by] = c2
        return g
    return draw


def windowpane(parts, marks):
    g = P._plain(parts, 0)
    for a in P._body(g):
        H, W = a.shape
        for x in range(W):
            if (x - W // 2) % 14 == 7:
                a[:, x] = 1
        for y in range(H):
            if (H - 1 - y) % 12 == 6:
                a[y, :] = 1
    return g


def harlequin(parts, marks):
    g = P._plain(parts, 0)
    for a in P._body(g):
        H, W = a.shape
        rr, cc = np.mgrid[0:H, 0:W]
        u = (cc - W // 2) / 6.0
        v = (H - 1 - rr) / 6.0
        k = (np.floor(u + v) + np.floor(u - v)) % 2 == 0
        a[k] = 1
    P._ribs(g, 2)
    return g


# --- rare --------------------------------------------------------------------------------------------

def fair_isle_all(parts, marks):
    """Fair Isle all over: OXO bands and peeries in four colours, a different ground for each band."""
    g = P._plain(parts, 0)
    for a in P._body(g):
        H, W = a.shape
        y, i = 2, 0
        while y < H - 2:
            if i % 2 == 0:
                a[y:y + 9, :] = 1
                periodic(a, P_XO, y + 1, 2)
                y += 9
            else:
                periodic(a, P_CROSS, y + 1, 3)
                y += 5
            i += 1
    P._ribs(g, 2)
    return g


def selbu_all(parts, marks):
    g = P._plain(parts, 0)
    star = bm(SELBU, x=1)
    for a in P._body(g):
        H, W = a.shape
        for row, y in enumerate(range(3, H - 10, 15)):
            n = max(1, round(W / 18))
            for i in range(n):
                x = round(i * W / n + W / 2 - 5 + (row % 2) * W / n / 2) % W
                P.stamp(a, star, x, y)
                a[y + 5, (x + 5 + round(W / n / 2)) % W] = 2
    P._ribs(g, 1)
    return g


def sanquhar(parts, marks):
    """A Sanquhar check: squares of a small two-colour pattern framed by lines, all over."""
    g = P._plain(parts, 0)
    for a in P._body(g):
        H, W = a.shape
        for y in range(H):
            for x in range(W):
                u, v = (x - W // 2) % 12, (H - 1 - y) % 12
                if u in (0, 1) or v in (0, 1):
                    a[y, x] = 1
                elif u in (2, 11) or v in (2, 11):
                    continue
                elif (u + v) % 4 == 0 or (u - v) % 4 == 0:
                    a[y, x] = 1
    P._ribs(g, 1)
    return g


def greek_key(parts, marks):
    KEY = ["xxxxxxxx", "x.....x.", "x.xxx.x.", "x.x...x.", "x.xxxxx.", "x.......", "xxxxxxxx"]
    g = P._plain(parts, 0)
    t, s = P._body(g)
    c = marks["chest"]
    periodic(t, KEY, c, 1)
    periodic(t, KEY, t.shape[0] - 12, 2)
    periodic(s, KEY, s.shape[0] - 12, 1)
    P._ribs(g, 1)
    return g


def yoke_of(motif, c_band, n=None, rib=None, sleeve=True, flip=True):
    """A deep picture yoke: a coloured band round the shoulders with the motif going round it."""
    def draw(parts, marks):
        g = P._plain(parts, 0)
        t, s = P._body(g)
        H, W = t.shape
        h = motif.shape[0]
        t[0:h + 10, :] = c_band
        periodic(t, P_DOTS, 1, 0)
        P._band(t, motif, 5, n or round(W / (motif.shape[1] + 6)), flip=flip)
        periodic(t, P_STEP, h + 7, 0)
        if sleeve:
            s[8:8 + h + 6, :] = c_band
            P._band(s, motif, 11, 2, flip=flip)
        if rib is not None:
            P._ribs(g, rib)
        return g
    return draw


def aran_diamonds(parts, marks):
    """Aran diamonds and moss stitch in one yarn, drawn as two shades of it."""
    g = P._plain(parts, 0)
    for a in P._body(g):
        H, W = a.shape
        rr, cc = np.mgrid[0:H, 0:W]
        u = (cc - W // 2) % 16 - 8
        v = (H - 1 - rr) % 20 - 10
        d = np.abs(u) * 1.25 + np.abs(v)
        a[(np.abs(d - 9) < 1.1)] = 1
        a[(d < 7.5) & ((rr + cc) % 2 == 0)] = 2
        a[(np.abs(u) == 8)] = 1
    P._ribs(g, 1)
    return g


def orchard(parts, marks):
    g = P._plain(parts, 0)
    t, s = P._body(g)
    tree = bm(APPLETREE, g=1, r=2, b=3)
    H, W = t.shape
    t[H - 20:, :] = 4
    periodic(t, P_ZIG, H - 20, 1)
    P._band(t, tree, H - 32, round(W / 14))
    P._scatter(t, bm(["x"], x=2), 90, 71, rows=(2, H - 36), pad=3)
    P._band(s, tree, 14, 2)
    P._ribs(g, 4)
    return g


def chalet(parts, marks):
    g = P._plain(parts, 0)
    t, s = P._body(g)
    H, W = t.shape
    house = bm(CHALET, r=1, b=2, y=3, d=4)
    pine = bm(P.PINE, x=5, t=2)
    c = marks["chest"]
    t[c - 4:c + 14, :] = 6
    for i in range(round(W / 22)):
        x = round(i * W / round(W / 22) + W / 2) % W
        P.stamp(t, house, x - 4, c + 2)
        P.stamp(t, pine, x + 7, c + 1)
        P.stamp(t, pine, x - 15, c + 1)
    periodic(t, P_DOTS, c - 3, 7)
    P._scatter(s, bm(["x"], x=6), 30, 72, pad=2)
    P._ribs(g, 5)
    return g


# --- the picture designs -----------------------------------------------------------------------------

def picture(paint, rib=None, sleeves=None, collar=None):
    """A picture on the front (paint(Pic, grid dict)), and whatever sleeves() does to the sleeves."""
    def draw(parts, marks):
        g = P._plain(parts, 0)
        t, s = P._body(g)
        p = Pic(t)
        paint(p, g)
        if sleeves is not None:
            sleeves(s)
        if rib is not None:
            P._ribs(g, rib)
        if collar is not None:
            g["collar"][:, :] = collar
        return g
    return draw


def sl_scatter(motif, density, seed):
    def f(s):
        P._scatter(s, motif, density, seed, rows=(3, s.shape[0] - 3), pad=2)
    return f


def sl_stripes(seq, start=8):
    def f(s):
        stripe_rows(s, seq, start)
    return f


def sl_swirl(c1, c2):
    def f(s):
        H, W = s.shape
        for y in range(H):
            for x in range(W):
                k = math.sin(x / W * 2 * math.pi * 3 + y / 5.0) + math.sin(y / 3.0 - x / 7.0)
                if k > 1.2:
                    s[y, x] = c1
                elif k < -1.3:
                    s[y, x] = c2
    return f


def sl_band(motif, y=12):
    def f(s):
        s[y - 3:y + motif.shape[0] + 3, :] = s[0, 0]
        P._band(s, motif, y, 2)
    return f


# ultra rare

def big_fox(p, g):
    o, w, k, e = 1, 2, 3, 4
    p.put(p.poly([(-8.5, 1), (-3, 6), (-6.5, 8)]), o)
    p.put(p.poly([(8.5, 1), (3, 6), (6.5, 8)]), o)
    p.put(p.poly([(-7.2, 3), (-4.2, 6.5), (-6.0, 7.4)]), k)
    p.put(p.poly([(7.2, 3), (4.2, 6.5), (6.0, 7.4)]), k)
    p.put(p.e(0, 9.5, 7.3, 5.2), o)
    p.put(p.poly([(-7.3, 9.5), (0, 16.5), (7.3, 9.5), (4, 12), (0, 12.5), (-4, 12)]), w)
    p.put(p.poly([(-7.3, 9.5), (-3.5, 11.5), (-1.2, 10.5), (-2.5, 13)]) & p.e(0, 9.5, 7.3, 5.2), w)
    p.put(p.poly([(7.3, 9.5), (3.5, 11.5), (1.2, 10.5), (2.5, 13)]) & p.e(0, 9.5, 7.3, 5.2), w)
    p.put(p.e(-2.8, 8.6, 0.9, 1.0), k)
    p.put(p.e(2.8, 8.6, 0.9, 1.0), k)
    p.put(p.c(-2.5, 8.3, 0.35), e)
    p.put(p.c(3.1, 8.3, 0.35), e)
    p.put(p.e(0, 15.0, 1.3, 0.9), k)


def night_owl(p, g):
    p.put(p.c(6.5, 3, 2.2), 6)
    p.put(p.c(7.3, 2.5, 1.9), 0)
    p.speckle(p.Y < 9, [6], 0.03, 3)
    p.put(p.r(-11, 13.2, 11, 14.2), 5)
    p.put(p.e(0, 9, 5.2, 6.2), 1)
    p.put(p.e(0, 11, 3.6, 3.8), 2)
    for yy in (9.5, 11, 12.5):
        p.put(p.wave(yy, 0.3, 1.6, 0.4, x0=-3, x1=3) & p.e(0, 11, 3.6, 3.8), 1)
    p.put(p.poly([(-5, 3.5), (-4.2, 1.2), (-2.5, 3.6)]), 1)
    p.put(p.poly([(5, 3.5), (4.2, 1.2), (2.5, 3.6)]), 1)
    for sx in (-2.1, 2.1):
        p.put(p.c(sx, 6.0, 1.9), 3)
        p.put(p.c(sx, 6.0, 0.9), 4)
        p.put(p.c(sx + 0.3, 5.7, 0.3), 3)
    p.put(p.poly([(-0.6, 7.2), (0.6, 7.2), (0, 8.8)]), 6)
    p.put(p.e(-1.5, 14.0, 0.9, 0.5) | p.e(1.5, 14.0, 0.9, 0.5), 6)


def highland_cow(p, g):
    p.fill(1)
    p.put(p.Y > 12.5, 2)
    p.put(p.poly([(-9.5, 3.5), (-6, 5.5), (-4.5, 4.6), (-7, 3), (-9.3, 1.2)]), 3)
    p.put(p.poly([(9.5, 3.5), (6, 5.5), (4.5, 4.6), (7, 3), (9.3, 1.2)]), 3)
    p.put(p.e(-6.2, 6.3, 1.8, 1.0, -20) | p.e(6.2, 6.3, 1.8, 1.0, 20), 4)
    p.put(p.e(0, 8.5, 5.0, 6.0), 4)
    p.speckle(p.e(0, 8.5, 5.0, 6.0), [5], 0.25, 9)
    p.put(p.e(0, 5.5, 4.8, 2.5), 5)
    for x in np.linspace(-4, 4, 9):
        p.put(p.ln([(x, 4.5), (x * 0.8, 8.2)], 0.5), 4)
    p.put(p.e(0, 13.0, 3.4, 2.3), 6)
    p.put(p.c(-1.3, 13.2, 0.55) | p.c(1.3, 13.2, 0.55), 7)
    p.put(p.e(-2.2, 8.4, 0.6, 0.5) | p.e(2.2, 8.4, 0.6, 0.5), 7)


def whale_song(p, g):
    p.put(p.Y > 8, 1)
    for yy in (10, 12.5, 15):
        p.put(p.wave(yy, 0.35, 3, 0.45, phase=yy), 2)
    p.put(p.e(-1, 8.2, 7.5, 3.4), 3)
    p.put(p.e(-1, 9.8, 6.8, 1.9) & p.e(-1, 8.2, 7.5, 3.4) & (p.Y > 8.9), 4)
    p.put(p.poly([(6, 7.5), (9.5, 4.6), (8.8, 7.2), (10, 9.8), (6.2, 9)]), 3)
    p.put(p.c(-5.6, 7.4, 0.5), 5)
    for xs in np.linspace(-7, 3, 6):
        p.put(p.ln([(xs, 9.3), (xs + 0.6, 11)], 0.3) & p.e(-1, 9.8, 6.8, 1.9), 3)
    p.put(p.ln([(-3, 4.5), (-3.6, 2.8)], 0.4) | p.ln([(-3, 4.5), (-2.2, 2.6)], 0.4), 4)
    p.put(p.c(-3.9, 2.2, 0.45) | p.c(-1.8, 2.0, 0.45) | p.c(-2.9, 1.2, 0.4), 4)
    p.put(p.c(6.8, 2.2, 1.3), 6)


def balloons(p, g):
    for x, y, r, c1, c2 in ((-4.5, 4.5, 3.6, 1, 2), (4.5, 7.5, 3.0, 3, 4), (0.5, 12.5, 2.2, 2, 3)):
        p.put(p.e(x, y, r, r * 1.15), c1)
        for k in (-1, 1):
            p.put(p.e(x + k * r * 0.45, y, r * 0.16, r * 1.1) & p.e(x, y, r, r * 1.15), c2)
        p.put(p.ln([(x - r * 0.5, y + r * 1.05), (x - r * 0.3, y + r * 1.6)], 0.25)
              | p.ln([(x + r * 0.5, y + r * 1.05), (x + r * 0.3, y + r * 1.6)], 0.25), 6)
        p.put(p.r(x - r * 0.33, y + r * 1.55, x + r * 0.33, y + r * 1.95), 6)
    for cx, cy in ((-7, 14), (7, 2), (7.5, 15)):
        p.put(p.e(cx, cy, 2.0, 0.8) | p.e(cx + 1, cy - 0.5, 1.2, 0.8), 5)


def tractor(p, g):
    p.put(p.Y > 13.5, 1)
    p.put(p.wave(13.5, 0.4, 5, 0.6), 2)
    p.put(p.r(-6.5, 6.5, 3.5, 10.8), 3)
    p.put(p.r(-1.5, 2.5, 3.5, 6.5) & ~p.r(-0.8, 3.2, 2.8, 6.5), 3)
    p.put(p.r(-0.8, 3.2, 2.8, 6.0), 4)
    p.put(p.r(-6, 4.5, -5.2, 6.5), 5)
    p.put(p.c(1.8, 12.0, 3.4), 5)
    p.put(p.c(1.8, 12.0, 1.8), 6)
    p.put(p.c(1.8, 12.0, 0.7), 5)
    p.put(p.c(-5.3, 13.0, 2.2), 5)
    p.put(p.c(-5.3, 13.0, 1.1), 6)
    p.put(p.r(3.5, 8.5, 6.5, 10.8), 3)
    p.put(p.c(7.6, 2.4, 1.6), 7)


def teapot(p, g):
    p.put(p.r(-11, 14.5, 11, 15.3), 5)
    p.put(p.e(-1.5, 9.5, 5.2, 4.4), 1)
    p.put(p.e(-1.5, 5.3, 2.5, 0.9), 1)
    p.put(p.c(-1.5, 4.2, 0.7), 1)
    p.put(p.ln([(3.5, 8.5), (6.2, 6.0), (7.0, 5.2)], 1.0), 1)
    p.put(p.ring(-6.6, 9.4, 1.4, 2.4) & (p.X < -6.0), 1)
    for x in (-4.2, -1.5, 1.2):
        p.put(p.c(x, 9.8, 1.0), 2)
    p.put(p.e(-1.5, 13.0, 4.0, 0.5), 3)
    p.put(p.r(5.0, 11.3, 8.6, 14.2) & p.e(6.8, 11.5, 2.0, 3.0), 4)
    p.put(p.ring(9.1, 12.4, 0.5, 1.0) & (p.X > 9.0), 4)
    p.put(p.e(6.8, 14.5, 2.8, 0.45), 3)
    p.put(p.ln([(7.0, 2.5), (7.5, 4.5), (6.8, 6.5)], 0.35) | p.ln([(-1.0, 0.5), (-0.4, 2.2), (-1.0, 3.6)], 0.35), 3)


def koi(p, g):
    p.fill(1)
    for x, y, r in ((-6.5, 3, 2.2), (6, 13.5, 2.6), (7.5, 3.5, 1.6)):
        p.put(p.c(x, y, r), 2)
        p.put(p.ln([(x, y), (x + r * 0.7, y - r * 0.5)], 0.3), 1)
    for (x, y, a, c1) in ((-2.0, 5.0, 15, 3), (2.5, 12.6, 195, 4)):
        p.put(p.e(x, y, 3.6, 1.4, a), c1)
        ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
        tx, ty = x - 4.2 * ca, y - 4.2 * sa
        p.put(p.poly([(x - 3.2 * ca, y - 3.2 * sa), (tx - 1.4 * sa, ty + 1.4 * ca), (tx + 1.4 * sa, ty - 1.4 * ca)]), c1)
        p.put(p.c(x + 1.5 * ca - 0.6 * sa, y + 1.5 * sa + 0.6 * ca, 0.8), 5 if c1 == 3 else 6)
        p.put(p.c(x - 0.8 * ca, y - 0.8 * sa, 0.7), 5 if c1 == 3 else 6)
        p.put(p.c(x + 2.6 * ca, y + 2.6 * sa, 0.3), 7)
    p.put(p.ring(-6, 13, 1.0, 1.4) | p.ring(0, 2.5, 0.8, 1.2), 5)


# legendary: giant food

def hamburger(p, g):
    p.put(p.e(0, 6.0, 8.5, 4.2) & (p.Y < 7.6), 1)
    p.dots(p.e(0, 5.5, 7.5, 3.0), 2, every=(5, 3))
    p.put(p.wave(8.2, 0.45, 2.2, 1.1, x0=-9, x1=9), 3)
    p.put(p.poly([(-8, 8.8), (8, 8.8), (9, 9.8), (5, 10.4), (6.5, 11.8), (3, 10.6), (-2, 11.3), (-5.5, 10.4), (-9, 10.2)]), 4)
    p.put(p.r(-8.4, 10.5, 8.4, 12.6) & p.e(0, 11.5, 8.6, 1.6), 5)
    p.put(p.wave(12.9, 0.3, 1.5, 0.6, x0=-7, x1=7), 6)
    p.put(p.e(0, 14.0, 8.3, 1.6) | (p.r(-8.3, 13.6, 8.3, 14.3)), 1)


def pizza(p, g):
    tri = p.poly([(-8, 2.0), (8, 2.0), (0, 16.8)])
    p.put(tri, 1)
    p.put(p.poly([(-6.8, 3.6), (6.8, 3.6), (0, 15.5)]), 2)
    p.put(p.e(0, 2.4, 8.6, 1.4) | p.r(-8.4, 1.4, 8.4, 3.4) & p.e(0, 2.6, 8.8, 1.8), 3)
    for x, y in ((-3.5, 5.5), (2.8, 6.2), (-0.5, 9.0), (2.0, 11.5), (-2.4, 8.0)):
        p.put(p.c(x, y, 1.2), 4)
        p.put(p.c(x - 0.3, y - 0.3, 0.3), 5)
    p.put(p.ln([(-1.5, 12), (-1.2, 14.0), (-1.6, 16.0)], 0.6), 2, clip=False)
    p.put(p.c(-1.6, 16.6, 0.6), 2, clip=False)
    p.put(p.c(4.8, 4.6, 0.55) | p.c(0.5, 6.5, 0.5), 6)


def fried_egg(p, g):
    p.put(p.e(0, 9, 8.6, 6.8) | p.c(-5, 5.5, 4.3) | p.c(4.5, 12.5, 4.5) | p.c(5.5, 5, 3.4), 1)
    p.put(p.c(0.6, 8.5, 3.4), 2)
    p.put(p.c(-0.6, 7.4, 0.9), 3)
    p.put(p.ring(0.6, 8.5, 3.0, 3.4) & (p.Y > 9.5), 4)


def donut(p, g):
    p.put(p.e(0, 8.8, 8.4, 7.0), 1)
    p.put(p.poly([(-7.8, 7.5), (-6, 3), (-2, 2.0), (3, 2.0), (7, 3.5), (8.0, 8), (7.0, 11.5), (5.5, 10.0),
                  (3.5, 12.6), (1.5, 11.0), (-1.5, 13.0), (-3.5, 11.0), (-6.0, 12.3), (-7.0, 10.3)]) & p.e(0, 8.8, 8.4, 7.0), 2)
    rng = np.random.default_rng(13)
    for _ in range(26):
        a, rr = rng.uniform(0, 2 * math.pi), rng.uniform(3.6, 6.8)
        x, y = rr * math.cos(a), 8.6 + rr * math.sin(a) * 0.8
        b = rng.uniform(0, math.pi)
        p.put(p.ln([(x, y), (x + 0.8 * math.cos(b), y + 0.8 * math.sin(b))], 0.45) & p.e(0, 7.8, 8.0, 5.0), int(rng.integers(3, 6)))
    p.put(p.e(0, 8.6, 2.6, 2.1), 0)


def taco(p, g):
    shell = p.e(0, 7.0, 8.4, 8.6) & (p.Y > 7.0) & ~p.e(0, 7.0, 6.8, 7.0)
    for x, c in ((-6, 3), (-3.6, 4), (-1.2, 3), (1.4, 5), (3.8, 3), (6.0, 4), (-4.8, 5), (2.6, 4)):
        p.put(p.c(x, 6.4 + (abs(x) % 1.3) * 0.6, 1.7), c)
    p.put(p.e(0, 7.0, 6.8, 7.0) & (p.Y > 7.0), 6)
    p.put(p.wave(8.6, 0.5, 2.0, 1.2, x0=-6.4, x1=6.4), 3)
    p.put(p.wave(10.2, 0.4, 1.6, 1.0, x0=-6.0, x1=6.0), 4)
    p.put(p.wave(11.8, 0.4, 2.2, 1.0, x0=-5.0, x1=5.0), 5)
    p.put(shell, 1)
    p.speckle(shell, [2], 0.15, 31)


def ice_cream(p, g):
    cone = p.poly([(-4.5, 8.5), (4.5, 8.5), (0, 17.2)])
    p.put(cone, 1)
    H, W = p.g.shape
    rr, cc = np.mgrid[0:H, 0:W]
    p.put(cone & (((cc + rr) % 6 == 0) | ((cc - rr) % 6 == 0)), 2)
    p.put(p.c(0, 7.0, 4.6) | p.e(0, 8.6, 5.4, 1.4), 3)
    p.put(p.c(0, 2.8, 3.6) | p.e(0, 4.6, 4.4, 1.1), 4)
    p.put(p.c(0.5, -0.4, 1.3), 5, clip=False)
    p.put(p.ln([(0.8, -1.4), (1.6, -2.6)], 0.4), 6, clip=False)
    p.put(p.ln([(3.5, 9.6), (3.8, 11.4)], 0.8) | p.c(3.8, 11.8, 0.55), 4)
    rng = np.random.default_rng(7)
    for _ in range(12):
        x, y, b = rng.uniform(-3.5, 3.5), rng.uniform(5, 9), rng.uniform(0, 3)
        p.put(p.ln([(x, y), (x + 0.6 * math.cos(b), y + 0.6 * math.sin(b))], 0.4) & p.c(0, 7.0, 4.4), int(rng.integers(5, 8)))


def sushi(p, g):
    for x0, fish, stripe in ((-4.6, 2, 3), (4.6, 4, 5)):
        p.put(p.e(x0, 11, 4.0, 3.0), 1)
        p.speckle(p.e(x0, 11, 4.0, 3.0), [6], 0.18, int(x0 * 10) + 50)
        p.put(p.e(x0, 8.6, 4.6, 2.6) & (p.Y < 10.2), fish)
        for k in range(-2, 3):
            p.put(p.ln([(x0 + k * 1.6 - 0.8, 6.4), (x0 + k * 1.6 + 0.6, 10.0)], 0.35) & p.e(x0, 8.6, 4.6, 2.6) & (p.Y < 10.2), stripe)
    p.put(p.r(-11, 14.6, 11, 15.4), 7)
    for x, y in ((-6.0, 4.0), (6.0, 4.2)):
        p.put(p.e(x, y, 1.0, 0.6), 8)
        p.put(p.e(x, y, 0.5, 0.3), 9)
    p.put(p.c(0, 3.2, 0.7) | p.c(0, 1.6, 0.4), 8)


def banana(p, g):
    outer, inner = p.c(1.5, 1.0, 13.0), p.c(2.0, -2.6, 12.6)
    peel = outer & ~inner & (p.Y > 3.5) & (p.Y < 15.5)
    p.put(peel, 1)
    p.put(p.ring(1.5, 1.0, 12.3, 13.0) & peel, 2)
    p.put(p.e(-6.6, 4.0, 0.9, 0.6), 3)
    p.put(p.c(-4.6, 15.0, 1.0) & outer, 3)
    p.put(p.ln([(-6.6, 4.1), (-7.4, 2.5)], 0.6), 3)
    p.put(p.e(1.3, 11.0, 0.5, 0.7) | p.e(3.3, 10.5, 0.5, 0.7), 3)
    p.put(p.ln([(0.8, 12.6), (2.4, 13.0), (4.0, 12.3)], 0.35), 3)


def avocado(p, g):
    shape = p.c(0, 11.5, 6.0) | p.c(0, 5.5, 3.8) | p.poly([(-3.8, 5.5), (3.8, 5.5), (5.9, 11), (-5.9, 11)])
    p.put(shape, 1)
    inner = p.c(0, 11.5, 5.0) | p.c(0, 5.5, 2.9) | p.poly([(-2.9, 5.5), (2.9, 5.5), (4.9, 11), (-4.9, 11)])
    p.put(inner, 2)
    p.put(p.c(0, 11.6, 4.0) & inner & ~p.c(0, 11.6, 3.0), 3)
    p.put(p.c(0, 11.6, 2.9), 4)
    p.put(p.c(-0.9, 10.6, 0.6), 5)
    p.put(p.e(-1.4, 7.2, 0.4, 0.5) | p.e(1.4, 7.2, 0.4, 0.5), 6)
    p.put(p.ring(0, 7.6, 0.8, 1.2) & (p.Y > 7.9), 6)


def hot_dog(p, g):
    p.put(p.e(0, 10.5, 9.0, 3.6), 1)
    p.put(p.e(0, 8.4, 9.6, 1.6), 2)
    p.put(p.c(-9.4, 8.4, 1.0) | p.c(9.4, 8.4, 1.0), 2)
    p.put(p.e(0, 9.4, 8.6, 2.0) & (p.Y > 9.6), 1)
    p.put(p.wave(7.8, 0.45, 2.0, 0.6, x0=-8, x1=8), 3)
    p.put(p.e(0, 13.4, 8.4, 1.0), 4)


# mythic: the paintings, and surreal scenes of our own

def mona_lisa(p, g):
    sky, land, skin, hair, dress, mark, road, shade, frame = 1, 2, 3, 4, 5, 6, 7, 8, 9
    p.fill(sky)
    p.put(p.below_wave(7.5, 0.6, 7), land)
    p.put(p.ln([(-9, 9), (-7.5, 10.5), (-8.5, 12), (-6.6, 13.5)], 0.5) | p.ln([(9, 8.5), (8, 10), (9.2, 11)], 0.4), road)
    p.put(p.e(0, 6.4, 4.2, 6.0), hair)
    p.put(p.r(-4.6, 6.0, 4.6, 11.0) & p.e(0, 8, 4.8, 6.0), hair)
    p.put(p.e(0, 6.3, 2.8, 3.8), skin)
    p.put(p.e(1.8, 6.8, 1.0, 3.0) & p.e(0, 6.3, 2.8, 3.8), shade)
    p.put(p.e(-1.1, 5.6, 0.55, 0.32) | p.e(1.1, 5.6, 0.55, 0.32), mark)
    p.put(p.ln([(-0.9, 8.2), (0, 8.45), (0.9, 8.15)], 0.32), mark)
    p.put(p.r(-1.0, 9.0, 1.0, 10.6), skin)
    p.put(p.e(0, 16.6, 7.6, 6.6), dress)
    p.put(p.poly([(-3.4, 10.4), (3.4, 10.4), (2.3, 12.6), (-2.3, 12.6)]), skin)
    p.put(p.ln([(-3.6, 10.6), (-2.4, 12.8), (2.4, 12.8), (3.6, 10.6)], 0.3), shade)
    p.put(p.e(-1.2, 15.3, 3.2, 1.05, -8), skin)
    p.put(p.e(1.6, 14.6, 2.8, 0.95, 6), skin)
    p.frame(frame, 0.75)


def starry_night(p, g):
    navy, blue, pale, yellow, cream, cypress, hill, light = 0, 1, 2, 3, 4, 5, 6, 7
    p.fill(navy)
    p.put(p.wave(6.2, 1.1, 9, 1.2, phase=2), blue)
    p.put(p.wave(6.4, 1.1, 9, 0.5, phase=2), pale)
    p.put(p.spiral(-0.5, 5.2, 0.4, 3.2, 2.0, 0.6), pale)
    p.put(p.spiral(4.5, 7.0, 0.3, 2.0, 1.6, 0.5, start=1.0), blue)
    p.put(p.wave(2.5, 0.6, 6, 0.5, phase=1), blue)
    for x, y, r in ((-6.5, 2.2, 0.8), (5.0, 2.8, 0.7), (-3.0, 9.2, 0.6), (2.2, 10.0, 0.6), (8.6, 9.5, 0.6), (-8.6, 7.4, 0.6)):
        p.put(p.c(x, y, r + 0.7), cream)
        p.put(p.c(x, y, r), yellow)
    p.put(p.c(7.8, 2.6, 1.9), yellow)
    p.put(p.c(8.6, 2.0, 1.6), navy)
    p.put(p.ring(7.8, 2.6, 1.9, 2.5) & ~p.c(8.6, 2.0, 1.9), cream)
    p.put(p.below_wave(12.0, 0.7, 6), hill)
    for x in (-1.0, 1.6, 4.0, 6.2):
        p.put(p.r(x, 12.8, x + 1.4, 13.8), light)
    p.put(p.poly([(2.6, 12.6), (3.0, 9.6), (3.4, 12.6)]), hill)
    p.put(p.poly([(-7.6, 17.4), (-8.8, 12), (-7.8, 8), (-7.0, 3.0), (-6.2, 8.5), (-5.4, 12.5), (-4.6, 17.4)]), cypress)


def sunflower_vase(p, g):
    p.fill(1)
    p.put(p.Y > 13.2, 2)
    p.put(p.e(0, 12.2, 3.4, 3.6) | p.r(-2.6, 8.4, 2.6, 13), 3)
    p.put(p.r(-3.4, 11.0, 3.4, 11.6) & p.e(0, 12.2, 3.6, 4), 4)
    for x0, y0, r in ((-4.6, 4.5, 2.4), (0.5, 2.6, 2.6), (5.0, 5.2, 2.3), (-1.8, 8.2, 2.0), (3.8, 9.6, 1.9), (-6.4, 9.8, 1.8)):
        p.put(p.ln([(x0, y0), (x0 * 0.3, 9.2)], 0.4), 5)
    for x0, y0, r in ((-4.6, 4.5, 2.4), (0.5, 2.6, 2.6), (5.0, 5.2, 2.3), (-1.8, 8.2, 2.0), (3.8, 9.6, 1.9), (-6.4, 9.8, 1.8)):
        petals = np.zeros(p.X.shape, dtype=bool)
        for k in range(10):
            a = k / 10 * 2 * math.pi
            petals |= p.c(x0 + r * 0.72 * math.cos(a), y0 + r * 0.72 * math.sin(a), r * 0.38)
        p.put(petals, 6 if (x0 > 0) else 7)
        p.put(p.c(x0, y0, r * 0.45), 8)
    p.frame(9, 0.6)


def great_wave(p, g):
    sky, deep, mid, foam, fuji, boat = 0, 1, 2, 3, 4, 5
    p.put(p.below_wave(13.0, 0.5, 4), mid)
    p.put(p.poly([(4.5, 13.2), (7.5, 9.2), (10.5, 13.2)]), fuji)
    p.put(p.poly([(6.5, 10.4), (7.5, 9.2), (8.5, 10.4), (7.9, 10.0), (7.5, 10.6), (7.0, 10.0)]), foam)
    body = p.poly([(-10.5, 17.4), (-10.5, 6.5), (-8, 2.5), (-4, 0.6), (0.5, 0.6), (4.2, 2.4), (5.4, 5.2), (3.6, 4.6),
                   (1.6, 4.0), (-0.6, 4.8), (-2.0, 7.0), (-1.2, 10.0), (1.5, 13.0), (5.5, 15.5), (10.5, 17.4)])
    p.put(body, deep)
    for k, w in ((1.4, 0.55), (2.8, 0.45)):
        p.put(p.ln([(-9.5, 13 - k), (-8.5, 7 - k * 0.5), (-5.5, 3.0 + k * 0.4), (-1.5, 2.0 + k * 0.6), (2.5, 2.8 + k * 0.5)], w) & body, mid)
    for (x, y) in ((5.4, 5.2), (4.4, 3.2), (3.0, 1.8), (1.2, 1.0), (-1.0, 0.8), (3.6, 4.6), (2.0, 4.1)):
        p.put(p.c(x, y, 0.7), foam)
    for (x, y) in ((6.0, 5.8), (4.6, 6.0), (6.2, 7.2)):
        p.put(p.c(x, y, 0.45), foam)
    p.put(p.e(-3.2, 13.8, 3.0, 0.6, -25), boat)
    p.put(p.e(6.0, 16.4, 2.6, 0.5, 8), boat)
    p.put(p.wave(15.2, 0.35, 2.5, 0.5, x0=-2, x1=11), foam)


def the_scream(p, g):
    sky1, sky2, fjord, bridge, pale, coat, dark, rail = 1, 2, 3, 4, 5, 6, 7, 8
    for k in range(9):
        p.put(p.below_wave(k * 1.0 - 1.0, 0.5, 5 + k % 3, phase=k), (0, sky1, sky2)[k % 3])
    p.put(p.below_wave(7.0, 0.6, 8) & (p.X < 2.0 + 0.5 * p.Y), fjord)
    p.put(p.wave(8.6, 0.4, 3, 0.35, x0=-10, x1=0), sky1)
    deck = p.poly([(-10.5, 17.4), (10.5, 6.8), (10.5, 9.4), (-3.0, 17.4)])
    p.put(deck, bridge)
    p.put(p.ln([(-10.5, 13.5), (10.5, 5.6)], 0.5), rail)
    for x in np.linspace(-9, 9, 8):
        p.put(p.ln([(x, 13.5 - (x + 10.5) * 0.376), (x, 14.6 - (x + 10.5) * 0.376)], 0.35), rail)
    p.put(p.e(6.8, 6.5, 0.5, 1.2) | p.e(8.2, 6.0, 0.5, 1.2), coat)
    body = p.poly([(-1.6, 11.6), (1.6, 11.6), (2.6, 14.0), (1.6, 17.4), (-2.4, 17.4), (-2.8, 14.5)])
    p.put(body, coat)
    p.put(p.e(0, 8.8, 2.1, 2.9), pale)
    p.put(p.e(-2.4, 9.8, 0.75, 2.3, 10) | p.e(2.4, 9.8, 0.75, 2.3, -10), pale)
    p.put(p.e(-0.8, 8.0, 0.5, 0.7) | p.e(0.8, 8.0, 0.5, 0.7), dark)
    p.put(p.e(0, 10.4, 0.45, 0.85), dark)


def pearl_earring(p, g):
    blue, yellow, skin, shade, pearl, jacket, eye, lips, frame, grey = 1, 2, 3, 4, 5, 6, 7, 8, 9, 10
    p.put(p.poly([(-5.5, 17.4), (-4.5, 13.2), (0, 12.2), (4.5, 13.0), (6.5, 17.4)]), jacket)
    p.put(p.e(0.6, 12.6, 1.5, 0.6), pearl)
    p.put(p.e(-0.4, 8.2, 3.3, 4.1), skin)
    p.put(p.e(2.0, 8.6, 1.6, 3.6) & p.e(-0.4, 8.2, 3.3, 4.1), shade)
    p.put(p.poly([(1.5, 3.6), (4.4, 4.5), (5.0, 9.5), (4.2, 12.8), (2.8, 9.0)]), yellow)
    p.put(p.e(0.2, 4.4, 4.0, 2.4, -8), blue)
    p.put(p.e(-0.4, 2.6, 2.8, 1.1, -6), yellow)
    p.put(p.e(-2.0, 7.2, 0.6, 0.45) | p.e(0.6, 7.0, 0.55, 0.42), eye)
    p.put(p.e(-0.6, 10.6, 0.8, 0.4), lips)
    p.put(p.c(2.3, 10.3, 0.7), pearl)
    p.put(p.c(2.5, 10.6, 0.3), grey)
    p.frame(frame, 0.7)


def farmer_couple(p, g):
    sky, house, black, skin, brown, fork, tree, frame, dark, shirt = 1, 2, 3, 4, 5, 6, 7, 8, 9, 10
    p.fill(sky)
    p.put(p.c(-9, 5, 2.2) | p.c(9.2, 4.0, 2.0), tree)
    p.put(p.poly([(-4.5, 4.0), (0.5, 0.2), (5.5, 4.0), (5.5, 9), (-4.5, 9)]), house)
    p.put(p.poly([(-0.8, 3.6), (0.5, 1.4), (1.8, 3.6), (1.8, 6.0), (-0.8, 6.0)]), dark)
    p.put(p.e(-4.2, 7.6, 1.8, 2.3), skin)
    p.put(p.e(-4.2, 6.0, 2.0, 1.2) & (p.Y < 6.6), brown)
    p.put(p.e(-4.9, 7.4, 0.3, 0.25) | p.e(-3.5, 7.4, 0.3, 0.25), dark)
    p.put(p.poly([(-7.8, 17.4), (-7.0, 11.2), (-4.2, 9.8), (-1.4, 11.2), (-1.0, 17.4)]), black)
    p.put(p.poly([(-5.4, 9.8), (-3.0, 9.8), (-4.2, 11.6)]), shirt)
    p.put(p.c(-4.2, 10.6, 0.45), brown)
    p.put(p.e(4.2, 6.0, 1.9, 2.6), skin)
    p.put(p.e(4.2, 4.0, 1.6, 0.6), shirt)
    p.put(p.ring(3.5, 6.0, 0.45, 0.75) | p.ring(4.9, 6.0, 0.45, 0.75), dark)
    p.put(p.ln([(3.4, 7.8), (5.0, 7.8)], 0.3), dark)
    p.put(p.poly([(0.6, 17.4), (1.2, 10.6), (4.2, 8.8), (7.2, 10.6), (7.8, 17.4)]), black)
    p.put(p.poly([(3.2, 8.8), (5.2, 8.8), (4.6, 12.5), (3.8, 12.5)]), shirt)
    p.put(p.r(1.4, 9.8, 1.9, 17.4), fork)
    p.put(p.r(0.0, 11.8, 3.3, 12.3), fork)
    for x in (0.0, 1.6, 3.2):
        p.put(p.r(x - 0.05, 9.0, x + 0.4, 12.3), fork)
    p.put(p.e(1.6, 14.0, 1.0, 0.7), skin)
    p.frame(frame, 0.6)


def whistlers_mother(p, g):
    wall, black, cap, face, curtain, floor, frame, pic = 1, 2, 3, 4, 5, 6, 7, 8
    p.fill(wall)
    p.put(p.Y > 14.2, floor)
    p.put(p.r(-10, 0, -6.4, 14.2), curtain)
    p.speckle(p.r(-10, 0, -6.4, 14.2), [cap], 0.12, 4)
    p.put(p.r(-1.0, 2.0, 6.5, 7.2), black)
    p.put(p.r(-0.4, 2.6, 5.9, 6.6), pic)
    p.put(p.poly([(-2.0, 17.0), (-1.0, 9.0), (1.5, 8.0), (3.8, 10.5), (5.0, 15.0), (6.6, 17.0)]), black)
    p.put(p.e(1.5, 8.0, 1.4, 1.9), black)
    p.put(p.e(0.8, 7.2, 1.2, 1.3), face)
    p.put(p.e(1.7, 6.6, 1.4, 1.2) & (p.X > 0.9), cap)
    p.put(p.ln([(2.2, 7.4), (2.2, 9.4)], 0.5), cap)
    p.put(p.e(0.6, 12.8, 0.8, 0.5), cap)
    p.put(p.r(5.0, 16.4, 9.0, 17.4) | p.r(5.0, 12.5, 5.5, 17.4), black)
    p.frame(frame, 0.6)


def water_lilies(p, g):
    water, dark, pad, pink, white, sky, bridge, frame = 1, 2, 3, 4, 5, 6, 7, 8
    p.fill(water)
    for yy in range(1, 17, 2):
        p.put(p.wave(yy, 0.3, 3, 0.3, phase=yy), sky if yy < 8 else dark)
    p.put(p.ring(0, 13.5, 10.8, 12.0) & (p.Y < 6.0), bridge)
    p.put(p.ring(0, 13.5, 12.6, 13.2) & (p.Y < 5.5), bridge)
    for x in np.linspace(-8.5, 8.5, 9):
        p.put(p.ln([(x, 13.5 - math.sqrt(max(0.0, 12.9 ** 2 - x * x))), (x, 13.5 - math.sqrt(max(0.0, 11.4 ** 2 - x * x)))], 0.3)
              & (p.Y < 6), bridge)
    rng = np.random.default_rng(17)
    for _ in range(16):
        x, y, r = rng.uniform(-9, 9), rng.uniform(7, 16.8), rng.uniform(0.9, 1.8)
        p.put(p.e(x, y, r * 1.5, r * 0.6), pad)
        if rng.random() < 0.6:
            p.put(p.c(x + 0.3, y - 0.2, 0.55), pink if rng.random() < 0.6 else white)
    p.frame(frame, 0.6)


def runny_time(p, g):
    """Our own surreal scene: farm clocks going soft in the heat."""
    sky, field, clock, rim, hand, wood, shadow, hay = 1, 2, 3, 4, 5, 6, 7, 8
    p.fill(sky)
    p.put(p.Y > 10.5, field)
    for x in (-8.5, -1.5, 5.5):
        p.put(p.r(x - 0.5, 6.0, x + 0.5, 12.5), wood)
    p.put(p.r(-11, 6.4, 11, 7.2), wood)
    p.put(p.e(-3.0, 7.4, 3.6, 1.9) | p.poly([(-5.2, 7.6), (-4.4, 12.8), (-3.4, 13.2), (-2.6, 8.4)]), rim)
    p.put(p.e(-3.0, 7.4, 3.0, 1.4) | p.poly([(-4.6, 8.2), (-4.0, 12.3), (-3.6, 12.4), (-3.2, 8.6)]), clock)
    for a in range(12):
        t = a / 12 * 2 * math.pi
        p.put(p.c(-3.0 + 2.5 * math.cos(t), 7.4 + 1.1 * math.sin(t), 0.22), hand)
    p.put(p.ln([(-3.0, 7.4), (-1.6, 6.9)], 0.3) | p.ln([(-3.0, 7.4), (-3.3, 6.5)], 0.3), hand)
    p.put(p.e(6.0, 15.6, 3.6, 0.6), shadow)
    p.put(p.e(6.0, 13.0, 3.2, 2.6), hay)
    p.put(p.ring(6.0, 13.0, 1.0, 1.4) | p.ring(6.0, 13.0, 2.0, 2.3), wood)
    p.put(p.e(4.6, 10.6, 1.6, 0.8, 15) | p.poly([(3.2, 10.8), (2.6, 14.6), (3.2, 14.8), (4.0, 11.2)]), clock)
    p.put(p.ring(4.6, 10.6, 0.9, 1.3) & p.e(4.6, 10.6, 1.6, 0.8, 15), rim)
    p.put(p.c(7.5, 2.5, 1.4), clock)


def apples_adrift(p, g):
    sky, cloud, red, green, stem, leaf, sea = 1, 2, 3, 4, 5, 6, 7
    p.fill(sky)
    p.put(p.Y > 14.5, sea)
    for cx, cy in ((-5, 13.5), (6, 3.0)):
        p.put(p.e(cx, cy, 3.0, 1.0) | p.c(cx - 0.8, cy - 0.6, 1.1) | p.c(cx + 0.8, cy - 0.9, 1.3), cloud)
    for x, y, r, c in ((-4.8, 4.8, 2.3, green), (3.2, 8.6, 2.7, red), (-1.2, 12.6, 1.6, red), (6.8, 13.0, 1.5, green), (-7.6, 9.6, 1.3, red), (1.0, 2.2, 1.2, red)):
        p.put(p.c(x - r * 0.3, y, r * 0.8) | p.c(x + r * 0.3, y, r * 0.8) | p.e(x, y + r * 0.25, r * 0.9, r * 0.75), c)
        p.put(p.ln([(x, y - r * 0.6), (x + 0.2, y - r * 1.05)], 0.3), stem)
        p.put(p.e(x + r * 0.45, y - r * 0.95, r * 0.35, r * 0.18, -25), leaf)
        p.put(p.e(x - r * 0.35, y - r * 0.2, r * 0.18, r * 0.28), cloud)


def floating_pipe(p, g):
    sky, cloud, bowl, dark, stem, smoke = 1, 2, 3, 4, 5, 6
    p.fill(sky)
    for cx, cy in ((-6, 3.2), (6.5, 14.5), (-7.5, 14.8)):
        p.put(p.e(cx, cy, 2.6, 0.9) | p.c(cx - 0.6, cy - 0.5, 1.0) | p.c(cx + 0.9, cy - 0.7, 1.2), cloud)
    p.put(p.poly([(-2.0, 6.5), (2.6, 6.5), (2.3, 10.0), (1.4, 11.6), (-0.6, 11.8), (-1.6, 10.6)]), bowl)
    p.put(p.e(0.3, 6.6, 2.3, 0.6), dark)
    p.put(p.ln([(1.8, 10.8), (5.0, 11.4), (8.2, 10.2)], 1.1), bowl)
    p.put(p.ln([(7.0, 10.6), (8.6, 10.0)], 1.1), stem)
    p.put(p.ln([(-0.8, 8.5), (-0.6, 10.8)], 0.3), dark)
    p.put(p.spiral(0.4, 3.4, 0.3, 1.8, 1.2, 0.45) | p.spiral(-1.0, 1.0, 0.2, 1.2, 1.0, 0.4, start=2), smoke)


def moon_eye(p, g):
    night, white, iris, pupil, sand, cactus, star = 0, 1, 2, 3, 4, 5, 6
    p.speckle(p.Y < 11, [star], 0.05, 21)
    p.put(p.c(0, 5.4, 4.2), white)
    p.put(p.c(0.4, 5.6, 2.3), iris)
    p.put(p.c(0.4, 5.6, 1.1), pupil)
    p.put(p.c(-0.2, 5.0, 0.45), white)
    p.put(p.ring(0, 5.4, 4.2, 4.8) & (p.Y < 3.4), white)
    for a in np.linspace(-2.4, -0.7, 6):
        p.put(p.ln([(4.6 * math.cos(a), 5.4 + 4.6 * math.sin(a)), (5.8 * math.cos(a), 5.4 + 5.8 * math.sin(a))], 0.35), white)
    p.put(p.below_wave(12.0, 0.8, 9), sand)
    p.put(p.r(5.6, 9.0, 6.6, 14), cactus)
    p.put(p.r(4.4, 10.4, 5.6, 11.2) | p.r(4.4, 9.6, 5.0, 11.2) | p.r(6.6, 11.0, 7.8, 11.8) | p.r(7.2, 10.0, 7.8, 11.8), cactus)
    p.put(p.e(-5.0, 15.8, 4.0, 0.6), night)


def farmer_portrait(p, g):
    bg, hat, band, skin, beard, shirt, overall, eye, straw, frame = 1, 2, 3, 4, 5, 6, 7, 8, 9, 10
    p.fill(bg)
    p.put(p.poly([(-7.5, 17.4), (-6.5, 12.6), (6.5, 12.6), (7.5, 17.4)]), shirt)
    p.put(p.poly([(-4.5, 17.4), (-4.0, 13.2), (4.0, 13.2), (4.5, 17.4)]), overall)
    p.put(p.c(-2.8, 14.2, 0.45) | p.c(2.8, 14.2, 0.45), band)
    p.put(p.r(-1.3, 9.6, 1.3, 12.8), skin)
    p.put(p.e(0, 7.8, 3.2, 3.8), skin)
    p.put(p.e(0, 10.4, 3.0, 2.4) & (p.Y > 9.1), beard)
    p.put(p.e(0, 9.4, 1.1, 0.4), skin)
    p.put(p.e(-1.2, 7.0, 0.45, 0.4) | p.e(1.2, 7.0, 0.45, 0.4), eye)
    p.put(p.e(0, 8.2, 0.55, 0.7), beard)
    p.put(p.e(0, 4.4, 6.4, 1.1), hat)
    p.put(p.e(0, 3.0, 3.3, 2.2) & (p.Y < 4.4), hat)
    p.put(p.r(-3.3, 3.4, 3.3, 4.0), band)
    p.put(p.ln([(0.8, 9.8), (4.8, 8.4)], 0.3), straw)
    p.frame(frame, 0.7)


def straw_hat_painter(p, g):
    bg, swirl, hat, band, skin, beard, coat, eye, frame = 1, 2, 3, 4, 5, 6, 7, 8, 9
    p.fill(bg)
    for k in range(-2, 18, 2):
        p.put(p.wave(k, 0.6, 3.0, 0.45, phase=k * 0.7), swirl)
    p.put(p.poly([(-7.5, 17.4), (-6.0, 12.8), (6.0, 12.8), (7.5, 17.4)]), coat)
    p.speckle(p.poly([(-7.5, 17.4), (-6.0, 12.8), (6.0, 12.8), (7.5, 17.4)]), [swirl], 0.15, 2)
    p.put(p.r(-1.3, 10.0, 1.3, 13.0), skin)
    p.put(p.e(0, 8.0, 3.0, 3.8), skin)
    p.put(p.e(0, 10.6, 2.9, 2.0) & (p.Y > 9.6), beard)
    p.put(p.ln([(-1.6, 9.6), (1.6, 9.6)], 0.4), beard)
    p.put(p.e(-1.2, 7.3, 0.5, 0.4) | p.e(1.2, 7.3, 0.5, 0.4), eye)
    p.put(p.e(0, 4.8, 6.0, 1.1), hat)
    p.put(p.e(0, 3.4, 3.2, 2.0) & (p.Y < 4.8), hat)
    p.put(p.r(-3.2, 3.8, 3.2, 4.3), band)
    p.frame(frame, 0.6)


# fabled: the silliest

def cat_crown(p, g):
    fur, dark, gold, jewel, eye, pink, cape, ermine, spot = 1, 2, 3, 4, 5, 6, 7, 8, 9
    p.put(p.poly([(-8.5, 17.4), (-6, 12.6), (6, 12.6), (8.5, 17.4)]), cape)
    p.put(p.r(-6.2, 12.0, 6.2, 13.6) & p.e(0, 12.8, 6.6, 1.3), ermine)
    p.dots(p.r(-6.2, 12.0, 6.2, 13.6) & p.e(0, 12.8, 6.6, 1.3), spot, every=(4, 2))
    p.put(p.poly([(-5.2, 5.2), (-4.4, 1.4), (-1.8, 4.6)]) | p.poly([(5.2, 5.2), (4.4, 1.4), (1.8, 4.6)]), fur)
    p.put(p.e(0, 8.0, 5.6, 4.4), fur)
    for x in (-3.0, 0.0, 3.0):
        p.put(p.ln([(x, 4.0), (x * 0.9, 5.4)], 0.45) & p.e(0, 8.0, 5.6, 4.4), dark)
    p.put(p.e(-2.0, 7.6, 1.1, 1.0) | p.e(2.0, 7.6, 1.1, 1.0), eye)
    p.put(p.e(-2.0, 7.6, 0.3, 0.8) | p.e(2.0, 7.6, 0.3, 0.8), dark)
    p.put(p.poly([(-0.6, 9.3), (0.6, 9.3), (0, 10.0)]), pink)
    p.put(p.ln([(-0.9, 10.6), (0, 10.2), (0.9, 10.6)], 0.3), dark)
    for k in (-1, 1):
        p.put(p.ln([(k * 1.6, 9.8), (k * 5.6, 9.2)], 0.22) | p.ln([(k * 1.6, 10.2), (k * 5.4, 10.6)], 0.22), dark, clip=False)
    crown = p.poly([(-3.6, 3.6), (-3.8, 0.0), (-2.0, 1.8), (0, -0.5), (2.0, 1.8), (3.8, 0.0), (3.6, 3.6)])
    p.put(crown, gold, clip=False)
    p.put(p.c(0, 2.4, 0.55) | p.c(-2.2, 2.8, 0.4) | p.c(2.2, 2.8, 0.4), jewel, clip=False)


def sheep_suit(p, g):
    wool, face, suit, shirt, tie, eye, ear = 1, 2, 3, 4, 5, 6, 7
    p.put(p.poly([(-8.5, 17.4), (-7.5, 12.0), (-3.0, 10.5), (3.0, 10.5), (7.5, 12.0), (8.5, 17.4)]), suit)
    p.put(p.poly([(-2.6, 10.6), (2.6, 10.6), (0, 17.4)]), shirt)
    p.put(p.poly([(-0.7, 11.0), (0.7, 11.0), (1.0, 15.5), (0, 16.6), (-1.0, 15.5)]), tie)
    p.put(p.poly([(-2.6, 10.6), (-0.9, 14.8), (-3.8, 12.0)]) | p.poly([(2.6, 10.6), (0.9, 14.8), (3.8, 12.0)]), suit)
    p.put(p.c(-3.6, 15.0, 0.3) | p.c(-3.6, 16.4, 0.3), shirt)
    for x, y, r in ((0, 4.0, 2.4), (-2.6, 5.0, 2.0), (2.6, 5.0, 2.0), (-1.4, 2.6, 1.8), (1.4, 2.6, 1.8), (-3.4, 7.0, 1.8), (3.4, 7.0, 1.8), (0, 9.2, 2.2)):
        p.put(p.c(x, y, r), wool)
    p.put(p.e(-3.9, 6.6, 1.6, 0.7, 20) | p.e(3.9, 6.6, 1.6, 0.7, -20), ear)
    p.put(p.e(0, 7.4, 2.4, 3.0), face)
    p.put(p.c(-1.0, 6.6, 0.55) | p.c(1.0, 6.6, 0.55), eye)
    p.put(p.c(-0.8, 6.4, 0.2) | p.c(1.2, 6.4, 0.2), wool)
    p.put(p.ln([(-0.6, 9.0), (0, 9.4), (0.6, 9.0)], 0.3), eye)


def mona_fleece(p, g):
    sky, land, wool, face, eye, dress, road, frame = 1, 2, 3, 4, 5, 6, 7, 8
    p.fill(sky)
    p.put(p.below_wave(7.5, 0.6, 7), land)
    p.put(p.ln([(-9, 9), (-7.5, 10.5), (-8.5, 12), (-6.6, 13.5)], 0.5), road)
    p.put(p.e(0, 16.6, 7.6, 6.6), dress)
    for x, y, r in ((0, 2.6, 2.0), (-2.4, 3.6, 1.9), (2.4, 3.6, 1.9), (-3.4, 6.2, 1.8), (3.4, 6.2, 1.8), (-3.0, 9.0, 1.6), (3.0, 9.0, 1.6)):
        p.put(p.c(x, y, r), wool)
    p.put(p.e(-3.6, 5.2, 1.4, 0.6, 30) | p.e(3.6, 5.2, 1.4, 0.6, -30), face)
    p.put(p.e(0, 6.4, 2.2, 3.4), face)
    p.put(p.e(-0.9, 5.6, 0.45, 0.32) | p.e(0.9, 5.6, 0.45, 0.32), eye)
    p.put(p.ln([(-0.7, 8.4), (0, 8.65), (0.7, 8.35)], 0.3), eye)
    p.put(p.e(-1.2, 15.3, 3.0, 1.0, -8) | p.e(1.6, 14.6, 2.6, 0.9, 6), face)
    p.frame(frame, 0.75)


def ufo_burger(p, g):
    star, bun, seed, lettuce, patty, cheese, beam, cow, spot, grass = 1, 2, 3, 4, 5, 6, 7, 8, 9, 10
    p.speckle(p.box, [star], 0.04, 5)
    p.put(p.poly([(-2.2, 6.0), (2.2, 6.0), (6.0, 15.2), (-6.0, 15.2)]), beam)
    p.put(p.Y > 15.2, grass)
    p.put(p.e(0, 2.8, 6.4, 2.4) & (p.Y < 3.6), bun)
    p.dots(p.e(0, 2.4, 5.6, 1.6), seed, every=(5, 3))
    p.put(p.wave(4.0, 0.35, 1.8, 0.7, x0=-6.6, x1=6.6), lettuce)
    p.put(p.poly([(-6.4, 4.4), (6.4, 4.4), (7.0, 5.2), (4.0, 5.6), (-6.8, 5.2)]), cheese)
    p.put(p.e(0, 5.6, 6.6, 0.9), patty)
    p.put(p.e(0, 6.8, 6.2, 0.8), bun)
    for x in (-5.0, -2.5, 0.0, 2.5, 5.0):
        p.put(p.c(x, 7.0, 0.35), star)
    p.put(p.e(0, 11.8, 2.6, 1.5), cow)
    p.put(p.e(-2.6, 11.0, 1.1, 0.8), cow)
    p.put(p.c(0.6, 11.4, 0.7) | p.c(-0.9, 12.4, 0.5), spot)
    for x in (-1.6, -0.4, 1.0, 2.0):
        p.put(p.r(x - 0.25, 13.0, x + 0.25, 14.2), cow)
    p.put(p.c(-3.0, 10.8, 0.22), spot)


def the_bleat(p, g):
    sky1, sky2, fjord, bridge, wool, face, dark, rail = 1, 2, 3, 4, 5, 6, 7, 8
    for k in range(9):
        p.put(p.below_wave(k * 1.0 - 1.0, 0.5, 5 + k % 3, phase=k), (0, sky1, sky2)[k % 3])
    p.put(p.below_wave(7.0, 0.6, 8) & (p.X < 2.0 + 0.5 * p.Y), fjord)
    p.put(p.poly([(-10.5, 17.4), (10.5, 6.8), (10.5, 9.4), (-3.0, 17.4)]), bridge)
    p.put(p.ln([(-10.5, 13.5), (10.5, 5.6)], 0.5), rail)
    for x, y, r in ((0, 12.6, 2.2), (-1.8, 14.2, 2.0), (1.8, 14.2, 2.0), (0, 16.2, 2.3), (-1.6, 11.0, 1.4), (1.6, 11.0, 1.4)):
        p.put(p.c(x, y, r), wool)
    p.put(p.e(0, 8.8, 2.0, 2.8), face)
    p.put(p.e(-2.6, 7.6, 1.4, 0.6, 25) | p.e(2.6, 7.6, 1.4, 0.6, -25), face)
    p.put(p.e(-2.2, 9.8, 0.8, 2.0, 10) | p.e(2.2, 9.8, 0.8, 2.0, -10), wool)
    p.put(p.e(-0.8, 8.0, 0.5, 0.7) | p.e(0.8, 8.0, 0.5, 0.7), dark)
    p.put(p.e(0, 10.4, 0.45, 0.85), dark)
    p.put(p.c(0, 6.0, 1.4) | p.c(-1.2, 6.4, 1.0) | p.c(1.2, 6.4, 1.0), wool)


def pearl_ewe(p, g):
    blue, yellow, wool, face, pearl, jacket, eye, frame, grey = 1, 2, 3, 4, 5, 6, 7, 8, 9
    p.put(p.poly([(-5.5, 17.4), (-4.5, 13.2), (0, 12.2), (4.5, 13.0), (6.5, 17.4)]), jacket)
    for x, y, r in ((-2.4, 6.2, 1.6), (2.6, 6.0, 1.6), (-2.6, 9.0, 1.5), (2.4, 9.4, 1.5), (0, 11.4, 1.8)):
        p.put(p.c(x, y, r), wool)
    p.put(p.e(-0.2, 8.6, 2.2, 3.2), face)
    p.put(p.e(-3.2, 7.0, 1.4, 0.6, 25), face)
    p.put(p.poly([(1.5, 3.6), (4.4, 4.5), (5.0, 9.5), (4.2, 12.8), (2.8, 9.0)]), yellow)
    p.put(p.e(0.2, 4.4, 4.0, 2.4, -8), blue)
    p.put(p.e(-0.4, 2.6, 2.8, 1.1, -6), yellow)
    p.put(p.e(-1.2, 7.8, 0.55, 0.45) | p.e(0.8, 7.6, 0.5, 0.42), eye)
    p.put(p.ln([(-0.8, 10.6), (-0.2, 10.9), (0.4, 10.6)], 0.3), eye)
    p.put(p.c(3.0, 8.3, 0.75), pearl)
    p.put(p.c(3.2, 8.6, 0.3), grey)
    p.frame(frame, 0.7)


def ewenus(p, g):
    sky, sea, shell, rib, wool, face, eye, foam, wind = 1, 2, 3, 4, 5, 6, 7, 8, 9
    p.fill(sky)
    p.put(p.Y > 9.5, sea)
    for yy in (11, 13, 15.5):
        p.put(p.wave(yy, 0.3, 1.6, 0.35, phase=yy), foam)
    shell_m = p.e(0, 15.6, 7.6, 3.6) & (p.Y < 15.8)
    p.put(shell_m, shell)
    for a in np.linspace(-1.2, 1.2, 9):
        p.put(p.ln([(0, 15.6), (7.6 * math.sin(a), 15.6 - 3.6 * math.cos(a))], 0.3) & shell_m, rib)
    for x, y, r in ((0, 9.5, 2.6), (-2.6, 10.6, 2.2), (2.6, 10.6, 2.2), (-1.4, 12.4, 2.0), (1.4, 12.4, 2.0)):
        p.put(p.c(x, y, r), wool)
    for x in (-1.6, -0.5, 0.6, 1.7):
        p.put(p.r(x - 0.3, 13.0, x + 0.3, 14.6), face)
    p.put(p.e(0, 6.2, 1.9, 2.4), face)
    p.put(p.c(0, 4.0, 1.4) | p.c(-1.2, 4.6, 1.0) | p.c(1.2, 4.6, 1.0), wool)
    p.put(p.ln([(1.8, 4.4), (4.6, 7.2), (5.6, 10.0)], 0.6) | p.ln([(-1.8, 4.4), (-4.2, 6.8)], 0.6), wool)
    p.put(p.e(-0.7, 5.8, 0.4, 0.5) | p.e(0.7, 5.8, 0.4, 0.5), eye)
    p.put(p.spiral(-7.5, 4.0, 0.3, 1.6, 1.3, 0.35) | p.spiral(7.5, 3.0, 0.3, 1.4, 1.2, 0.35, sign=-1), wind)


def corgi_alps(p, g):
    sky, snow, rock, fur, white, dark, hat, cape, gold = 1, 2, 3, 4, 5, 6, 7, 8, 9
    p.fill(sky)
    p.put(p.poly([(-10.5, 17.4), (-10.5, 10), (-6, 5.5), (-2.5, 9), (1.5, 4.0), (6.5, 9.5), (10.5, 7.0), (10.5, 17.4)]), rock)
    p.put(p.poly([(-7.6, 7.2), (-6, 5.5), (-4.4, 7.2), (-5.5, 6.8)]) | p.poly([(0.0, 6.0), (1.5, 4.0), (3.2, 6.2), (1.6, 5.6)]), snow)
    p.put(p.Y > 14.2, snow)
    p.put(p.poly([(-5.5, 9.5), (0.5, 8.2), (6.5, 6.0), (4.5, 10.5), (-1.0, 11.0), (-5.0, 11.4)]), cape)
    p.put(p.e(0, 12.6, 4.6, 2.2), fur)
    p.put(p.e(0.5, 13.2, 3.0, 1.2), white)
    for x in (-3.4, -1.6, 1.8, 3.4):
        p.put(p.r(x - 0.5, 13.8, x + 0.5, 15.4), fur)
    p.put(p.e(3.6, 9.4, 2.0, 1.8), fur)
    p.put(p.e(4.2, 10.4, 1.4, 0.8), white)
    p.put(p.poly([(2.0, 8.4), (2.4, 5.8), (3.4, 8.0)]) | p.poly([(4.4, 7.9), (5.4, 5.6), (5.6, 8.4)]), fur)
    p.put(p.c(3.4, 9.0, 0.3) | p.c(5.6, 10.2, 0.35), dark)
    p.put(p.e(3.8, 7.2, 3.4, 0.9) | p.e(3.8, 6.4, 1.6, 1.1), hat)
    p.put(p.c(3.8, 5.6, 0.4), gold)
    p.put(p.ln([(-4.2, 12.0), (-6.4, 9.2)], 0.5), fur)
    p.put(p.ln([(5.6, 11.6), (8.0, 9.0), (8.4, 5.8)], 0.45), gold)


def toast_ascends(p, g):
    sky, crust, bread, face, jam, wing, cloud, ray = 1, 2, 3, 4, 5, 6, 7, 8
    p.fill(sky)
    for a in np.linspace(0, 2 * math.pi, 12, endpoint=False):
        p.put(p.ln([(0, 8.5), (12 * math.cos(a), 8.5 + 12 * math.sin(a))], 1.0), ray)
    p.put(p.e(-6.8, 7.6, 3.4, 1.6, 20) | p.e(6.8, 7.6, 3.4, 1.6, -20), wing)
    for k in (-1, 1):
        for i in range(3):
            p.put(p.ln([(k * (4.6 + i * 1.2), 8.4 + i * 0.3), (k * (6.0 + i * 1.4), 9.6 + i * 0.4)], 0.3), cloud)
    toast = p.poly([(-4.2, 5.0), (-4.8, 2.8), (-3.4, 1.0), (-1.0, 0.8), (0, 1.6), (1.0, 0.8), (3.4, 1.0), (4.8, 2.8), (4.2, 5.0), (4.2, 13.0), (-4.2, 13.0)])
    p.put(toast, crust)
    p.put(p.poly([(-3.4, 5.0), (-3.9, 3.0), (-2.9, 1.8), (-1.0, 1.7), (0, 2.4), (1.0, 1.7), (2.9, 1.8), (3.9, 3.0), (3.4, 5.0), (3.4, 12.2), (-3.4, 12.2)]), bread)
    p.put(p.e(0.6, 10.4, 2.0, 1.0) | p.c(1.8, 11.4, 0.6), jam)
    p.put(p.e(-1.4, 6.4, 0.5, 0.7) | p.e(1.4, 6.4, 0.5, 0.7), face)
    p.put(p.ln([(-1.2, 8.2), (0, 8.9), (1.2, 8.2)], 0.4), face)
    for cx, cy in ((-6.5, 15.5), (6.0, 15.6), (0, 16.4)):
        p.put(p.e(cx, cy, 3.0, 1.0) | p.c(cx - 0.8, cy - 0.6, 1.1) | p.c(cx + 0.8, cy - 0.8, 1.3), cloud)


def spaghetti_wave(p, g):
    sky, sauce, noodle, meat, basil, cheese = 0, 1, 2, 3, 4, 5
    p.put(p.poly([(4.5, 13.2), (7.5, 9.0), (10.5, 13.2)]), meat)
    p.put(p.c(7.5, 10.6, 2.2), meat)
    p.put(p.e(7.5, 9.2, 1.6, 0.6), cheese)
    body = p.poly([(-10.5, 17.4), (-10.5, 6.5), (-8, 2.5), (-4, 0.6), (0.5, 0.6), (4.2, 2.4), (5.4, 5.2), (3.6, 4.6),
                   (1.6, 4.0), (-0.6, 4.8), (-2.0, 7.0), (-1.2, 10.0), (1.5, 13.0), (5.5, 15.5), (10.5, 17.4)])
    p.put(body, sauce)
    for k in range(9):
        p.put(p.spiral(-6 + (k % 3) * 3.0, 4 + (k // 3) * 4.0, 0.3, 1.6, 1.6, 0.3, start=k) & body, noodle)
    for (x, y) in ((5.4, 5.2), (4.4, 3.2), (3.0, 1.8), (1.2, 1.0), (-1.0, 0.8), (3.6, 4.6)):
        p.put(p.c(x, y, 0.7), noodle)
    p.put(p.c(-4.0, 9.5, 0.9) | p.c(-6.0, 13.0, 0.8), meat)
    p.put(p.e(-2.0, 13.4, 0.9, 0.4, 30) | p.e(2.6, 15.2, 0.9, 0.4, -20), basil)
    p.put(p.below_wave(15.6, 0.35, 2.5) & (p.X > -2), noodle)


def disco_llama(p, g):
    floor1, floor2, ball, ballshade, wool, face, eye, beam, glasses = 1, 2, 3, 4, 5, 6, 7, 8, 9
    H, W = p.g.shape
    rr, cc = np.mgrid[0:H, 0:W]
    p.put((p.Y > 13.5) & (((cc // 4) + (rr // 3)) % 2 == 0), floor1)
    p.put((p.Y > 13.5) & (((cc // 4) + (rr // 3)) % 2 == 1), floor2)
    for a in (-0.9, -0.3, 0.4, 1.0):
        p.put(p.ln([(-5.5, 2.5), (-5.5 + 12 * math.sin(a), 2.5 + 12 * math.cos(a))], 0.5), beam)
    p.put(p.c(-5.5, 2.5, 2.4), ball)
    p.put(((cc + rr) % 2 == 0) & p.c(-5.5, 2.5, 2.4), ballshade)
    p.put(p.ln([(-5.5, 0.1), (-5.5, -1.5)], 0.3), ballshade, clip=False)
    p.put(p.e(3.0, 11.0, 4.0, 2.6), wool)
    for x in (0.4, 1.8, 4.2, 5.6):
        p.put(p.r(x - 0.45, 12.4, x + 0.45, 16.2), wool)
    p.put(p.ln([(5.6, 9.8), (6.4, 6.4), (6.4, 4.0)], 1.6), wool)
    p.put(p.e(6.6, 3.4, 1.4, 1.6), wool)
    p.put(p.e(7.6, 4.2, 1.0, 0.7), face)
    p.put(p.e(5.8, 1.4, 0.4, 1.0, -10) | p.e(7.0, 1.4, 0.4, 1.0, 10), wool)
    p.put(p.r(5.6, 2.8, 8.0, 3.4), glasses)
    p.put(p.ln([(1.4, 9.0), (-1.0, 6.8)], 0.6) | p.ln([(4.6, 9.2), (2.6, 7.0), (3.6, 5.6)], 0.6), wool)


def teacup_whale(p, g):
    sky, cup, rim, saucer, tea, whale, belly, spout, eye = 1, 2, 3, 4, 5, 6, 7, 8, 9
    p.fill(sky)
    p.put(p.e(0, 15.4, 9.0, 1.6), saucer)
    cup_m = p.e(0, 10.0, 6.4, 5.0) & (p.Y > 8.0)
    p.put(cup_m, cup)
    p.put(p.ring(7.0, 11.0, 1.0, 1.8) & (p.X > 6.2), cup)
    p.put(p.e(0, 8.0, 6.4, 1.1), rim)
    p.put(p.e(0, 8.0, 5.8, 0.8), tea)
    p.put(p.e(-0.5, 6.2, 4.4, 2.3) & (p.Y < 8.0), whale)
    p.put(p.e(-0.5, 7.4, 3.6, 0.9) & (p.Y < 8.0), belly)
    p.put(p.poly([(3.2, 6.6), (6.2, 3.6), (6.0, 5.6), (7.6, 6.0)]), whale)
    p.put(p.c(-3.0, 5.8, 0.4), eye)
    for a in (-0.5, 0.0, 0.5):
        p.put(p.ln([(-1.0, 3.8), (-1.0 + 2.6 * math.sin(a), 1.2)], 0.4), spout)
    for x in (-4.0, -1.0, 2.0):
        p.put(p.c(x, 12.0, 0.6), rim)


def pizza_cat_space(p, g):
    space, star, crust, cheese, pep, fur, dark, eye, planet, ring = 0, 1, 2, 3, 4, 5, 6, 7, 8, 9
    p.speckle(p.box, [star], 0.05, 77)
    p.put(p.c(-7.0, 3.0, 2.0), planet)
    p.put(p.ring(-7.0, 3.0, 2.4, 2.9) & p.e(-7.0, 3.0, 3.4, 0.9, -15) & ~p.c(-7.0, 2.4, 2.2), ring)
    slice_m = p.poly([(-7.5, 13.0), (7.5, 10.0), (-2.0, 16.6)])
    p.put(slice_m, cheese)
    p.put(p.ln([(-7.5, 13.0), (7.5, 10.0)], 1.0), crust)
    for x, y in ((-3.5, 14.0), (0.0, 13.5), (-1.8, 15.2), (3.0, 12.4)):
        p.put(p.c(x, y, 0.6) & slice_m, pep)
    p.put(p.e(0.5, 8.6, 3.0, 2.4), fur)
    p.put(p.e(0.5, 5.0, 2.4, 2.0), fur)
    p.put(p.poly([(-1.6, 4.0), (-1.4, 1.8), (0.0, 3.4)]) | p.poly([(2.6, 4.0), (2.4, 1.8), (1.0, 3.4)]), fur)
    for x in (-1.2, 0.4, 2.0):
        p.put(p.ln([(x, 7.0), (x + 0.4, 10.2)], 0.4) & p.e(0.5, 8.6, 3.0, 2.4), dark)
    p.put(p.c(-0.4, 4.8, 0.45) | p.c(1.4, 4.8, 0.45), eye)
    p.put(p.c(-0.4, 4.9, 0.18) | p.c(1.4, 4.9, 0.18), dark)
    p.put(p.ln([(3.2, 9.4), (5.6, 8.0), (6.0, 6.0)], 0.6), fur)
    p.put(p.ln([(-2.0, 10.0), (-2.8, 11.6)], 0.6) | p.ln([(2.4, 10.2), (3.0, 11.2)], 0.6), fur)
    p.put(p.c(0.5, 5.0, 3.1) & ~p.c(0.5, 5.0, 2.6) & (p.Y < 5.0), ring)


def goose_wizard(p, g):
    night, star, hat, moon, goose, beak, eye, spark, wand = 0, 1, 2, 3, 4, 5, 6, 7, 8
    p.speckle(p.box, [star], 0.04, 9)
    p.put(p.e(-1.0, 12.6, 4.4, 3.2), goose)
    p.put(p.poly([(2.0, 11.0), (7.0, 12.6), (3.0, 14.4)]), goose)
    p.put(p.ln([(-3.0, 11.0), (-3.4, 7.6), (-2.6, 5.8)], 1.6), goose)
    p.put(p.e(-2.2, 5.2, 1.6, 1.3), goose)
    p.put(p.poly([(-1.0, 4.8), (1.6, 5.4), (-0.8, 6.2)]), beak)
    p.put(p.c(-2.2, 4.8, 0.35), eye)
    p.put(p.poly([(-4.6, 4.4), (-1.6, -1.8), (0.4, 4.0)]), hat, clip=False)
    p.put(p.e(-2.1, 4.2, 2.8, 0.6), hat)
    p.put(p.c(-1.8, 1.4, 0.35) | p.c(-2.5, 3.0, 0.3), moon, clip=False)
    p.put(p.r(-1.4, 15.4, -1.0, 16.8) | p.r(0.6, 15.4, 1.0, 16.8), beak)
    p.put(p.ln([(2.4, 11.6), (7.2, 6.0)], 0.4), wand)
    for (x, y, r) in ((7.6, 5.4, 0.8), (6.0, 3.6, 0.4), (8.8, 3.6, 0.45), (8.2, 7.6, 0.35), (5.4, 2.0, 0.3)):
        p.put(p.c(x, y, r), spark)
    p.put(p.c(7.0, 1.6, 1.6), moon)
    p.put(p.c(7.7, 1.2, 1.4), night)


def octopus_knits(p, g):
    sea, octo, spot, eye, needle, yarn1, yarn2, yarn3, bubble = 0, 1, 2, 3, 4, 5, 6, 7, 8
    for (x, y) in ((-8, 2), (-6.5, 4.5), (7.5, 1.5), (8.5, 4)):
        p.put(p.ring(x, y, 0.4, 0.75), bubble)
    p.put(p.e(0, 5.6, 4.0, 4.2), octo)
    p.put(p.c(-1.3, 2.8, 0.5) | p.c(1.6, 3.4, 0.4) | p.c(-0.4, 4.2, 0.35), spot)
    p.put(p.c(-1.5, 6.6, 0.9) | p.c(1.5, 6.6, 0.9), eye)
    p.put(p.c(-1.3, 6.8, 0.4) | p.c(1.7, 6.8, 0.4), octo)
    for i, a in enumerate(np.linspace(-2.6, -0.5, 4)):
        for k in (-1, 1):
            x0 = k * 2.6
            pts = [(x0 + k * (i * 0.7 + j * 0.9), 8.6 + i * 1.6 + 0.6 * math.sin(j * 1.3 + i)) for j in range(6)]
            p.put(p.ln(pts, 0.7), octo)
    for (x, y, c) in ((-7.5, 11.0, yarn1), (7.6, 12.4, yarn2), (-6.8, 16.0, yarn3), (6.8, 16.4, yarn1)):
        p.put(p.c(x, y, 1.2), c)
        p.put(p.ln([(x - 1.2, y - 1.4), (x + 1.4, y + 1.2)], 0.25) | p.ln([(x + 1.2, y - 1.4), (x - 1.4, y + 1.2)], 0.25), needle)
    p.put(p.r(-2.4, 13.2, 2.4, 16.4), yarn2)
    p.dots(p.r(-2.4, 13.2, 2.4, 16.4), yarn3, every=(3, 2))
    p.put(p.ln([(-3.0, 12.6), (3.0, 12.6)], 0.3), needle)


def _sw(id, name, stars, draw, colours, about):
    d = P._sw(id, name, stars, draw, *colours)
    d["about"] = about
    return d


def designs(patterns):
    """The hundred, made with the patterns module's helpers (passed in, so this file can be imported
    from patterns.py as it loads)."""
    global P
    P = patterns
    b = bm
    out = []
    add = lambda *a: out.append(_sw(*a))

    # common: 40
    add("seaside_stripe", "Seaside Stripe", 1, stripes([(3, 1), (3, None)], rib=1), ["#f4efe3", "#2f6fa8"], "Cream with three-row blue stripes all over, blue ribs.")
    add("barn_stripe", "Barn Stripe", 1, stripes([(2, 1), (2, None), (1, 2), (5, None)]), ["#9e2b25", "#f1e6d0", "#2a2320"], "Barn red with cream and charcoal stripes.")
    add("rugby_band", "Rugby Band", 1, rugby, ["#22304f", "#c99a2e", "#f4efe3"], "Navy with a broad gold chest band edged in cream, gold ribs.")
    add("sunset_bands", "Sunset Bands", 1, sunset_bands, ["#f1e2c8", "#e8873a", "#d9534f", "#a13d63", "#5b2a6e"], "Cream with sunset stripes rising from the hem and cuffs.")
    add("tri_stripe", "Three Bars", 1, stripes([(2, 1), (2, 2), (2, 3), (8, None)], start=20), ["#ece4d4", "#2f5a3a", "#c9a24a", "#9e2b25"], "Oatmeal with green, gold and red bars below the chest.")
    add("ticking", "Ticking Stripe", 1, ticking, ["#f4efe3", "#3b5a80", "#9fb4cc"], "Mattress ticking: fine blue stripes on cream.")
    add("raglan_tip", "Raglan Tip", 1, raglan_tip, ["#9aa4a8", "#2a2320", "#e9dcc2"], "Grey with charcoal shoulders and a cream line under them.")
    add("moss_tweed", "Moss Tweed", 1, P._tweed(51, [1, 2, 3]), ["#556b3a", "#c9a24a", "#2f3a24", "#d9c9a8"], "Moss green tweed flecked with gold and cream.")
    add("oatmeal_fleck", "Oatmeal Fleck", 1, P._tweed(52, [1, 2]), ["#d8cbb0", "#6b4a33", "#f6f2e6"], "Oatmeal with brown and white flecks.")
    add("blueberry_tweed", "Blueberry Tweed", 1, P._tweed(53, [1, 2, 3], 0.08), ["#3d3a6e", "#7a6ab0", "#c06a9a", "#e9dcc2"], "Deep blueberry tweed with violet, pink and cream flecks.")
    add("guernsey", "Fisherman's Guernsey", 1, guernsey, ["#25324d", "#3a4c72"], "Navy guernsey: seed stitch over the yoke, ladders up the sides.")
    add("cable_rope", "Rope Cables", 1, cable_rope, ["#efe6d2", "#d2c3a4", "#fbf8f0"], "Cream rope cables up the front and sleeves.")
    add("cable_rope_grey", "Granite Cables", 1, cable_rope, ["#8d8f93", "#6c6e72", "#b2b4b8"], "Granite grey rope cables.")
    add("shetland_peerie", "Shetland Peerie", 1, peerie_bands([P_CROSS, P_ZIG, P_DOTS], [1, 2, 3]), ["#e3d3b4", "#8a3a2a", "#3f6a4a", "#33507a"], "Small Shetland peerie bands all the way down.")
    add("oxo_band", "OXO", 1, peerie_bands([P_XO, P_CROSS], [1, 2], every=12, rib=1), ["#2f4a5a", "#efe3c8", "#e0b43c"], "Slate blue with cream OXO bands and gold crosses.")
    add("zigzag_peerie", "Zigzag Peerie", 1, peerie_bands([P_ZIG], [1, 2], every=8), ["#f3ead6", "#d2691e", "#2b4a35"], "Cream with orange and green zigzags.")
    add("diamond_peerie", "Diamond Rows", 1, peerie_bands([P_DIAMOND, P_DOTS], [1, 2], every=10, rib=1), ["#6d3b47", "#f1e2c8", "#e0a0a8"], "Plum with cream diamonds and pink dots.")
    add("simple_yoke", "Simple Yoke", 1, fair_yoke(P_DIAMOND, 1, 2, rib=1), ["#4a6b8a", "#f4efe3", "#c9a24a"], "Blue with a cream Fair Isle yoke.")
    add("nordic_border", "Nordic Border", 1, border(P_TREE, 1, 2), ["#f4efe3", "#2f5a3a", "#9e2b25"], "Cream with a border of green pines and red steps at the hem and cuffs.")
    add("nordic_star_yoke", "Nordic Star", 1, star_yoke, ["#9e2b25", "#f4efe3", "#2a2320"], "Red with a yoke of white eight-point stars.")
    add("lice", "Lusekofte", 1, lice, ["#2a2320", "#f4efe3", "#9e2b25"], "Black with white lice dots and a patterned yoke.")
    add("snow_dots", "Snow Day", 1, scatter_design([b(P.SNOWFLAKE, x=1), b(P.STAR3, x=1)], 120, 54), ["#5b7fa6", "#f4efe3"], "Blue with white snowflakes falling all over.")
    add("buffalo_check", "Buffalo Check", 1, checks(8, 1, 2), ["#b8322a", "#7a1f1a", "#1d1a18"], "Red and black buffalo check.")
    add("windowpane", "Windowpane", 1, windowpane, ["#c9b48a", "#6b4a33"], "Camel with a brown windowpane check.")
    add("harlequin", "Harlequin", 1, harlequin, ["#3f6a4a", "#a8c48a", "#f4efe3"], "Green harlequin diamonds.")
    add("little_lamb", "Little Lamb", 1, chest_motif(b(P.SHEEP, w=1, k=2), k=2, rib=3), ["#a9cfe6", "#f8f4ea", "#2a2320", "#f4efe3"], "Sky blue with one big lamb on the chest.")
    add("pocket_fox", "Pocket Fox", 1, chest_motif(b(P.FOX, o=1, w=2, k=3), k=1, row=14), ["#3f5a3a", "#d2691e", "#f3ead6", "#2a2320"], "Forest green with a little fox over the heart.")
    add("acorns", "Acorns", 1, scatter_design([b(ACORN, b=1, c=1, a=2)], 110, 55), ["#d9c9a0", "#5b3a26", "#a8762e"], "Wheat with acorns all over.")
    add("cherries", "Cherries", 1, scatter_design([b(CHERRY, g=1, r=2)], 120, 56, rib=2), ["#f4efe3", "#3f7a3f", "#c8302c"], "Cream with pairs of cherries.")
    add("carrots", "Carrot Patch", 1, scatter_design([b(CARROT, g=1, o=2)], 110, 57), ["#6b4a33", "#5fae5a", "#ee8a3a"], "Soil brown with carrots all over.")
    add("pumpkin_patch", "Pumpkin Patch", 1, scatter_design([b(PUMPKIN, g=1, o=2, O=3)], 110, 58), ["#2f3a24", "#5f8a4a", "#e0782a", "#b8501e"], "Dark green with orange pumpkins.")
    add("holly", "Holly Sprigs", 1, scatter_design([b(HOLLY, g=1, r=2)], 120, 59, rib=1), ["#f4efe3", "#2f6a3a", "#c8302c"], "Cream with holly sprigs and red berries.")
    add("snowmen", "Snowmen", 1, scatter_design([b(SNOWMAN, k=1, w=2, o=3, r=4)], 150, 60), ["#5b7fa6", "#2a2320", "#f8f6f0", "#ee8a3a", "#c8302c"], "Blue with little snowmen in scarves.")
    add("candy_canes", "Candy Canes", 1, scatter_design([b(CANE, r=1, w=2)], 90, 61, rib=1), ["#3f6a4a", "#c8302c", "#f8f6f0"], "Green with candy canes.")
    add("apples", "Apple a Day", 1, scatter_design([b(APPLE, b=1, g=2, r=3)], 120, 62, rib=3), ["#f4efe3", "#6b4a33", "#4f8a3a", "#c8302c"], "Cream with red apples.")
    add("bunnies", "Bunnies", 1, scatter_design([b(BUNNY, w=1, k=2, p=3)], 160, 63), ["#a3c9a0", "#f8f6f0", "#2a2320", "#e79aa6"], "Mint with white bunnies.")
    add("ducklings", "Ducklings", 1, scatter_design([b(DUCK, y=1, k=2, o=3)], 140, 64), ["#9cc9e6", "#f2cf4a", "#2a2320", "#ee8a3a"], "Sky blue with yellow ducklings.")
    add("hedgehogs", "Hedgehogs", 1, scatter_design([b(HEDGEHOG, b=1, B=2, t=3, k=4)], 150, 65), ["#e3d3b4", "#5b3a26", "#8a5a32", "#d8b48a", "#2a2320"], "Oatmeal with hedgehogs.")
    add("whales", "Little Whales", 1, scatter_design([b(WHALE, b=1, k=2, w=3)], 150, 66, rib=1), ["#a9d3d8", "#2f5a7a", "#f8f6f0", "#f8f6f0"], "Sea green with little blue whales.")
    add("clovers", "Lucky Clover", 1, scatter_design([b(CLOVER, g=1)], 110, 67), ["#f4efe3", "#3f8a4a"], "Cream with four-leaf clovers.")

    # rare: 12
    add("fair_isle_all", "Fair Isle", 2, fair_isle_all, ["#e3d3b4", "#8a3a2a", "#f2cf4a", "#33507a"], "Fair Isle all over: OXO bands on rust and blue crosses between.")
    add("selbu_all", "Selbu Stars", 2, selbu_all, ["#22304f", "#f4efe3", "#c8302c"], "Navy covered in white Selbu stars with red seeds.")
    add("sanquhar", "Sanquhar Check", 2, sanquhar, ["#efe6d2", "#2a2320"], "A Sanquhar check of framed squares in black and cream.")
    add("greek_key", "Meander", 2, greek_key, ["#f4efe3", "#2f5a7a", "#c99a2e"], "Cream with a blue key band across the chest and a gold one at the hem.")
    add("bluebird_yoke", "Bluebird Yoke", 2, yoke_of(b(BIRD, b=1, k=2, o=3, r=4), 5, rib=5), ["#f4efe3", "#3d6fb8", "#2a2320", "#e0a03a", "#d9534f", "#cfe3f0"], "Cream with bluebirds flying round a pale blue yoke.")
    add("sheep_yoke", "Sheep Yoke", 2, yoke_of(b(P.SHEEP, w=1, k=2), 3, rib=3), ["#7f9a6d", "#f8f4ea", "#2a2320", "#3f5a3a"], "Sage with a dark green yoke of sheep.")
    add("cat_yoke", "Cat Yoke", 2, yoke_of(b(CAT, k=1, y=2), 3, rib=1), ["#e79aa6", "#2a2320", "#f2cf4a", "#f8f4ea"], "Pink with black cats on a cream yoke.")
    add("mitten_garland", "Mitten Garland", 2, motif_band(b(MITTEN, r=1, w=2), 0, 6, 2, rib=1), ["#2f5a3a", "#c8302c", "#f8f4ea"], "Green with a garland of red mittens.")
    add("anchors", "Anchors Aweigh", 2, motif_band(b(ANCHOR, x=1), 0, 6, 2, rib=1, sleeve_motif=b(ANCHOR, x=1)), ["#f4efe3", "#22304f", "#c8302c"], "Cream with navy anchors between red lines.")
    add("aran_diamonds", "Aran Diamonds", 2, aran_diamonds, ["#efe6d2", "#cdbd9c", "#f9f5ec"], "Aran diamonds and moss stitch in cream.")
    add("orchard", "Orchard", 2, orchard, ["#cfe3ec", "#4f8a3a", "#c8302c", "#6b4a33", "#7aa85a"], "Apple trees in a row over a green hem.")
    add("chalet", "Ski Chalet", 2, chalet, ["#f4efe3", "#c8302c", "#6b4a33", "#f2cf4a", "#3a2a20", "#2f5a3a", "#cfe3ec", "#22304f"], "Red chalets and pines in the snow.")

    # ultra rare: 8
    add("big_fox", "Fox Face", 3, picture(big_fox, rib=1, sleeves=sl_stripes([(2, 1), (6, None)])),
        ["#2b4a35", "#d2691e", "#f3ead6", "#2a2320", "#f8f6f0"], "A big fox face on forest green.")
    add("night_owl", "Night Owl", 3, picture(night_owl, rib=1, sleeves=sl_scatter(b(P.STAR3, x=6), 60, 81)),
        ["#1f2c4a", "#8a5a32", "#d8b48a", "#f2cf4a", "#2a2320", "#3a2a20", "#f4efe3"], "An owl on a branch under the moon.")
    add("highland_cow", "Highland Coo", 3, picture(highland_cow, rib=4, sleeves=sl_stripes([(3, 4), (5, None)])),
        ["#8a9a6a", "#cfe3ec", "#7aa85a", "#e8dcc2", "#b8642a", "#d9894a", "#e0b48a", "#2a2320"], "A shaggy highland cow, fringe in its eyes.")
    add("whale_song", "Whale Song", 3, picture(whale_song, rib=1, sleeves=sl_stripes([(2, 2), (4, None)])),
        ["#cfe3ec", "#2f5a7a", "#8ab8d8", "#22304f", "#e6eef2", "#f4efe3", "#f2cf4a"], "A whale spouting in the sea.")
    add("balloons", "Up, Up and Away", 3, picture(balloons, rib=3, sleeves=sl_scatter(b(CLOUD_SMALL, x=5), 80, 82)),
        ["#9cc9e6", "#d9534f", "#f2cf4a", "#3d6fb8", "#5fae5a", "#f8f6f0", "#6b4a33"], "Three hot-air balloons among the clouds.")
    add("red_tractor", "Red Tractor", 3, picture(tractor, rib=2, sleeves=sl_stripes([(2, 2), (6, None)])),
        ["#cfe3ec", "#6b4a33", "#5fae5a", "#c8302c", "#cfe3ec", "#2a2320", "#9a9a9a", "#f2cf4a"], "A red tractor in the furrows.")
    add("teapot", "Tea for Two", 3, picture(teapot, rib=1, sleeves=sl_scatter(b(HEART, x=2), 90, 83)),
        ["#f2d6dc", "#4f7fb8", "#f4efe3", "#2a2320", "#e0b43c", "#8a5a32"], "A blue teapot and a gold cup.")
    add("koi", "Koi Pond", 3, picture(koi, rib=1, sleeves=sl_swirl(2, 0)),
        ["#2f5a4a", "#3f7a8a", "#4f8a3a", "#e8782a", "#f4efe3", "#f8f6f0", "#c8302c", "#2a2320"], "Two koi circling among the lily pads.")

    # legendary: 10 giant foods
    add("hamburger", "The Big Burger", 4, picture(hamburger, rib=5, sleeves=sl_scatter(b(SESAME, x=2), 25, 91)),
        ["#e9c46a", "#d99a3a", "#f8f0d8", "#5fae3a", "#e8b830", "#6b3a1e", "#c8302c"], "One enormous hamburger: sesame bun, lettuce, cheese, patty, ketchup.")
    add("pizza_slice", "Slice of Life", 4, picture(pizza, rib=4, sleeves=sl_scatter(b(P.DOT, x=4), 50, 92)),
        ["#2f6a3a", "#d9a04a", "#f2cf4a", "#c8862a", "#b8322a", "#8a1f1a", "#3f7a3f"], "A huge pepperoni slice with the cheese dripping off it.")
    add("fried_egg", "Sunny Side Up", 4, picture(fried_egg, rib=2, sleeves=sl_scatter(b(P.DOT, x=1), 40, 93)),
        ["#4f7fb8", "#f8f6f0", "#f2b02a", "#fff2b8", "#d98a1a"], "A giant fried egg, yolk and all.")
    add("glazed_donut", "Sprinkle Donut", 4, picture(donut, rib=2, sleeves=sl_scatter(b(["xx"], x=3), 18, 94)),
        ["#9fd3bf", "#d9a04a", "#e98aa8", "#f8f6f0", "#3d6fb8", "#f2cf4a"], "A pink-glazed donut covered in sprinkles.")
    add("taco", "Taco Tuesday", 4, picture(taco, rib=1, sleeves=sl_stripes([(2, 1), (2, 2), (6, None)])),
        ["#e8873a", "#f2c14a", "#c88a2a", "#5fae3a", "#c8302c", "#6b3a1e", "#f8f0d8"], "One huge taco, overflowing.")
    add("ice_cream", "Double Scoop", 4, picture(ice_cream, rib=3, sleeves=sl_scatter(b(["x"], x=5), 20, 95)),
        ["#9cc9e6", "#d9a04a", "#a8762e", "#f8f0d8", "#e98aa8", "#c8302c", "#3d6fb8", "#5fae3a"], "Vanilla and strawberry on a waffle cone, a cherry on top.")
    add("sushi", "Nigiri Night", 4, picture(sushi, rib=0, sleeves=sl_stripes([(2, 7), (6, None)])),
        ["#2a2a3a", "#f8f6f0", "#e8783a", "#f8c8a0", "#c8302c", "#e88a8a", "#d8d8cc", "#5a3a2a", "#5fae3a", "#8ac85a"], "Salmon and tuna nigiri side by side.")
    add("bananas", "Big Banana", 4, picture(banana, rib=2, sleeves=sl_stripes([(3, 1), (5, None)])),
        ["#5b7fa6", "#f2cf4a", "#d9a82a", "#5a3a1e"], "One giant banana, smiling.")
    add("avocado", "Avocado Pal", 4, picture(avocado, rib=1, sleeves=sl_scatter(b(HEART, x=2), 70, 96)),
        ["#f2d6dc", "#3f5a24", "#c8d86a", "#e8eca0", "#8a5a32", "#b8865a", "#2a2320"], "A half avocado with a happy face.")
    add("hot_dog", "Hot Diggity", 4, picture(hot_dog, rib=3, sleeves=sl_stripes([(2, 3), (2, 4), (6, None)])),
        ["#f2cf4a", "#e0a050", "#b8422a", "#d9a82a", "#c8302c"], "A whole hot dog with mustard.")

    # mythic: 15 paintings and surreal scenes
    gold = "#c9a24a"
    add("mona_lisa", "La Gioconda", 5, picture(mona_lisa, rib=9, sleeves=sl_stripes([(2, 9), (8, None)])),
        ["#3a2f22", "#8fa77e", "#5f6b45", "#e0b07a", "#3b2414", "#2a2018", "#5a3420", "#a68a5a", "#b98552", gold],
        "That smile, in a gold frame: the Mona Lisa knitted big.")
    add("starry_night", "Starry Knit", 5, picture(starry_night, rib=1, sleeves=sl_swirl(1, 2)),
        ["#1b2a5a", "#3d5fa8", "#9fc3e8", "#f2d34a", "#f7efc0", "#1d2016", "#2f3e2a", "#f2b84a"],
        "Van Gogh's swirling night sky, a cypress and the moon.")
    add("sunflower_vase", "Fourteen-ish Sunflowers", 5, picture(sunflower_vase, rib=9, sleeves=sl_scatter(b(P.DAISY, w=7, y=8), 60, 101)),
        ["#5a3a1e", "#f0d77a", "#d9b04a", "#d98c2a", "#3d6fb8", "#4f7a3a", "#e8a92a", "#f2c94c", "#7a4a1e", gold],
        "Van Gogh's sunflowers in their yellow vase.")
    add("great_wave", "The Big Wave", 5, picture(great_wave, rib=1, sleeves=sl_stripes([(1, 1), (1, 2), (4, None)])),
        ["#efe6cf", "#1d3b6e", "#4f7fb0", "#f7f4ea", "#8a9aab", "#d8c49a"],
        "Hokusai's great wave curling over little Mount Fuji.")
    add("the_scream", "The Shriek", 5, picture(the_scream, rib=6, sleeves=sl_stripes([(2, 1), (2, 2), (2, None)])),
        ["#c9502a", "#e8873a", "#f2c14a", "#2f4f86", "#5b3a22", "#e9dcb5", "#2a2622", "#1a1a1a", "#7a5a3a"],
        "Munch's screamer on the bridge under a blood-orange sky.")
    add("pearl_earring", "Girl with a Pearl", 5, picture(pearl_earring, rib=9),
        ["#1a1a1e", "#2d5aa8", "#e8c45a", "#e8c9a2", "#b89070", "#f5f3ea", "#a9873e", "#3a2418", "#b23a3a", gold, "#8a8a8a"],
        "Vermeer's girl in the blue turban, pearl and all.")
    add("farmer_couple", "Farm Gothic", 5, picture(farmer_couple, rib=3, sleeves=sl_stripes([(1, 3), (5, None)])),
        ["#e8e0cc", "#a9c4dc", "#f3efe2", "#22201e", "#e0b48a", "#6b4a2e", "#8a8a8a", "#5f7a4a", gold, "#3a2a2a", "#f8f6f0"],
        "The farmer, his daughter, the pitchfork and the pointy window.")
    add("whistlers_mother", "Mum, Sitting", 5, picture(whistlers_mother, rib=2),
        ["#5a5550", "#8a857c", "#2a2826", "#efe9dc", "#d9b48f", "#3d3a37", "#b8a98a", gold, "#7a756b"],
        "Whistler's mother sits for her portrait, very still.")
    add("water_lilies", "Lily Pond Bridge", 5, picture(water_lilies, rib=3, sleeves=sl_swirl(1, 3)),
        ["#3f6f6a", "#5f9a8a", "#2f5a4a", "#4f8a4a", "#e9a3b8", "#f6efe6", "#7fb0c8", "#5f8a3a", gold],
        "Monet's footbridge over the water lilies.")
    add("runny_time", "Runny Time", 5, picture(runny_time, rib=4, sleeves=sl_stripes([(2, 2), (6, None)])),
        ["#c9a46a", "#9cc9e6", "#8ab85a", "#e8c84a", "#8a6a2a", "#2a2320", "#8a5a32", "#5f8a3a", "#e8c870"],
        "A pocket watch gone soft over a fence rail, another sliding off a hay bale. Too hot for clocks.")
    add("apples_adrift", "Apples Adrift", 5, picture(apples_adrift, rib=7, sleeves=sl_scatter(b(APPLE, b=5, g=6, r=3), 140, 102)),
        ["#2f4a6e", "#9cc9e6", "#f8f6f0", "#c8302c", "#7aa83a", "#5a3a1e", "#3f7a3f", "#3d6fb8"],
        "Apples hanging in the sky, going nowhere.")
    add("floating_pipe", "Just a Pipe", 5, picture(floating_pipe, rib=3, sleeves=sl_scatter(b(CLOUD_SMALL, x=2), 80, 103)),
        ["#3d6fb8", "#9cc9e6", "#f8f6f0", "#8a4a22", "#3a2014", "#2a2320", "#d8d8d8"],
        "A briar pipe floating in a summer sky. It is only a picture of one.")
    add("moon_eye", "The Moon Is Watching", 5, picture(moon_eye, rib=4, sleeves=sl_scatter(b(P.STAR3, x=6), 50, 104)),
        ["#141a33", "#f4efe3", "#3d8ab8", "#141414", "#c9a46a", "#4f7a3a", "#f2d34a"],
        "A desert night where the moon is a great blue eye.")
    add("farmer_portrait", "Portrait of a Farmer", 5, picture(farmer_portrait, rib=10, sleeves=sl_stripes([(1, 10), (7, None)])),
        ["#4a3a2a", "#6b5a3a", "#e8c870", "#8a2a2a", "#e0b08a", "#b8a898", "#c8302c", "#3d5a8a", "#2a2320", "#d8b84a", gold],
        "A grand oil portrait of a farmer in his straw hat, chewing a stalk.")
    add("straw_hat_painter", "Painter in a Straw Hat", 5, picture(straw_hat_painter, rib=9, sleeves=sl_swirl(2, 1)),
        ["#2d4a7a", "#4a6ea8", "#8ab0d8", "#e8c870", "#3d5a8a", "#e8b890", "#d2691e", "#3a5a9a", "#2a5a3a", gold],
        "A ginger-bearded painter in a straw hat, all brushstrokes.")

    # fabled: 15 of the silliest
    add("cat_crown", "His Majesty the Cat", 6, picture(cat_crown, rib=3, sleeves=sl_scatter(b(P.STAR3, x=3), 40, 111), collar=3),
        ["#7a2a5a", "#e8a24a", "#7a4a1e", "#f2c94c", "#3db8a0", "#9ad86a", "#e88aa0", "#c8302c", "#f8f6f0", "#2a2320"],
        "A ginger cat in a gold crown and an ermine cape. Bow.")
    add("sheep_suit", "Sheep in a Suit", 6, picture(sheep_suit, rib=3, sleeves=sl_stripes([(1, 3), (5, None)])),
        ["#cfd8e0", "#f8f4ea", "#2a2320", "#3a3f4a", "#f8f6f0", "#c8302c", "#141414", "#3a2a20"],
        "A sheep in a sharp suit and red tie, off to a very important meeting.")
    add("mona_fleece", "Mona Fleece", 6, picture(mona_fleece, rib=8, sleeves=sl_scatter(b(P.SHEEP, w=3, k=4), 220, 112)),
        ["#3a2f22", "#8fa77e", "#5f6b45", "#f8f4ea", "#2a2320", "#3a2418", "#2a2018", "#a68a5a", gold],
        "The Mona Lisa, but she is a sheep. The smile is the same.")
    add("ufo_burger", "Burger From Space", 6, picture(ufo_burger, rib=7, sleeves=sl_scatter(b(P.STAR3, x=1), 50, 113)),
        ["#141a33", "#f4efe3", "#d99a3a", "#f8f0d8", "#5fae3a", "#6b3a1e", "#f2c14a", "#9ad8b8", "#f8f6f0", "#2a2320", "#3f6a3a"],
        "A hamburger-shaped flying saucer beaming up a cow.")
    add("the_bleat", "The Bleat", 6, picture(the_bleat, rib=6, sleeves=sl_stripes([(2, 1), (2, 2), (2, None)])),
        ["#c9502a", "#e8873a", "#f2c14a", "#2f4f86", "#5b3a22", "#f8f4ea", "#e9dcb5", "#1a1a1a", "#7a5a3a"],
        "The Scream, but a sheep, but bleating.")
    add("pearl_ewe", "Ewe with a Pearl Earring", 6, picture(pearl_ewe, rib=8),
        ["#1a1a1e", "#2d5aa8", "#e8c45a", "#f8f4ea", "#2a2320", "#f5f3ea", "#a9873e", "#e8e0d0", gold, "#8a8a8a"],
        "Vermeer's girl, but a ewe, the pearl hanging from her ear.")
    add("ewenus", "The Birth of Ewe-nus", 6, picture(ewenus, rib=3, sleeves=sl_stripes([(1, 8), (1, 2), (4, None)])),
        ["#e8dcc8", "#b8d8d8", "#5f9ab0", "#e8b8a0", "#c88a7a", "#f8f4ea", "#2a2320", "#141414", "#f8f6f0", "#8ab0c8"],
        "A sheep rising from the sea on a scallop shell, hair blowing.")
    add("corgi_alps", "Corgi Crossing the Alps", 6, picture(corgi_alps, rib=7, sleeves=sl_scatter(b(P.STAR3, x=9), 60, 114)),
        ["#2f4a6e", "#9cc0d8", "#f8f6f0", "#6a6a72", "#e8963a", "#f8f4ea", "#2a2320", "#1d1d2a", "#c8302c", "#e8c84a"],
        "A corgi in a bicorne hat and a red cape, crossing the mountains.")
    add("toast_ascends", "Toast Ascending", 6, picture(toast_ascends, rib=2, sleeves=sl_scatter(b(HEART, x=5), 70, 115)),
        ["#7ab0d8", "#a8c8e8", "#b8742a", "#f0d090", "#2a2320", "#c8302c", "#f8f6f0", "#f8f6f0", "#f8e8a0"],
        "A slice of toast with a happy face, rising to heaven on little wings.")
    add("spaghetti_wave", "The Great Spaghetti Wave", 6, picture(spaghetti_wave, rib=1, sleeves=sl_swirl(2, 1)),
        ["#efe6cf", "#c8302c", "#f2d27a", "#6b3a1e", "#3f8a3a", "#f8f6f0"],
        "Hokusai's wave in tomato sauce and noodles, a meatball for Mount Fuji.")
    add("disco_llama", "Disco Llama", 6, picture(disco_llama, rib=3, sleeves=sl_scatter(b(P.STAR3, x=8), 40, 116)),
        ["#2a1a3a", "#e84a9a", "#4ab8e8", "#d8d8e0", "#8a8a9a", "#f8f4ea", "#e8dcc8", "#2a2320", "#f2e86a", "#141414"],
        "A llama in sunglasses busting moves under a mirror ball.")
    add("teacup_whale", "Whale in a Teacup", 6, picture(teacup_whale, rib=2, sleeves=sl_scatter(b(HEART, x=6), 90, 117)),
        ["#f2d6dc", "#cfe3f0", "#f8f6f0", "#e8c870", "#a9c4dc", "#b8742a", "#3d6fb8", "#cfe3ec", "#9cc9e6", "#141414"],
        "A blue whale having a soak in a teacup.")
    add("pizza_cat_space", "Pizza Cat in Space", 6, picture(pizza_cat_space, rib=8, sleeves=sl_scatter(b(P.STAR3, x=1), 40, 118)),
        ["#141433", "#f4efe3", "#c8862a", "#f2cf4a", "#c8302c", "#8a8a8a", "#2a2320", "#5fd86a", "#e8873a", "#d8b8f0"],
        "A cat surfing through space on a pepperoni slice.")
    add("goose_wizard", "The Goose Wizard", 6, picture(goose_wizard, rib=2, sleeves=sl_scatter(b(P.STAR3, x=1), 40, 119)),
        ["#1d1a4a", "#f4efe3", "#5a3aa8", "#f2d34a", "#f8f6f0", "#e8963a", "#141414", "#f2e86a", "#8a5a32"],
        "A goose in a starry wizard's hat, casting something it shouldn't.")
    add("octopus_knits", "Eight Needles", 6, picture(octopus_knits, rib=1, sleeves=sl_scatter(b(["xx", "xx"], x=8), 40, 120)),
        ["#1f4a6e", "#e8784a", "#c8502a", "#f8f6f0", "#d8c8a0", "#c8302c", "#f2cf4a", "#5fae5a", "#cfe3ec"],
        "An octopus knitting four things at once, as one does.")
    return out


CLOUD_SMALL = ["..xx...", ".xxxxx.", "xxxxxxx"]
