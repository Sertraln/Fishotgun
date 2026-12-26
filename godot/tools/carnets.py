"""Fabrique le Fishodex et le Lapinodex : les images sont peintes pixel par pixel ici,
avec les poissons (assets/textures/fish) et les têtes (assets/ui) du jeu, puis posées sur des livres en 3D.
Après tools/famille.py, qui dessine les portraits. À relancer depuis godot/ si un dessin change :
blender --background --python tools/carnets.py -- fishodex lapinodex
La couverture tourne sur l'objet Couverture ; la croix du Lapinodex est l'objet Barre_petits, à montrer quand le Don la trace."""
import bpy, bmesh, math, os, sys
import numpy as np
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scarabee import reset, ball, tube, curve, lathe, patch, group, export, paint, OUT
from magouille import fin, slab, turn_x, turn_y, turn_z, FONT, GOLD

ART = os.path.join(OUT, "..")
PW, PH = 240, 312          # une page, en pixels
W, H = 0.66, 0.858         # la même, en mètres
INK, VIOLET = "2a1a24", "4a2a78"
rgb = lambda code: np.array([int(code[i:i + 2], 16) for i in (0, 2, 4)], float)
PARCH = ["c9a86c", "dcc690", "e9d9ac", "f3e7c6"]


# --- Peinture -------------------------------------------------------------------------

def sprite(path):
    im = bpy.data.images.load(os.path.join(ART, path))
    im.colorspace_settings.name = "Non-Color"
    w, h = im.size
    px = np.array(im.pixels[:]).reshape(h, w, 4)[::-1].copy()
    bpy.data.images.remove(im)
    px[..., :3] *= 255
    ys, xs = np.nonzero(px[..., 3] > 0.5)
    return px[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def grow(m, n=1, round_=False):
    for i in range(n):
        out = m.copy()
        out[1:] |= m[:-1]; out[:-1] |= m[1:]; out[:, 1:] |= m[:, :-1]; out[:, :-1] |= m[:, 1:]
        if round_ and i % 2:
            out[1:, 1:] |= m[:-1, :-1]; out[:-1, :-1] |= m[1:, 1:]; out[1:, :-1] |= m[:-1, 1:]; out[:-1, 1:] |= m[1:, :-1]
        m = out
    return m


class Sheet:
    def __init__(self, w=PW, h=PH, fill=None, seed=1):
        self.w, self.h = w, h
        self.c = np.zeros((h, w, 3))
        self.a = np.zeros((h, w), bool)
        self.ys, self.xs = np.mgrid[0:h, 0:w]
        self.rng = np.random.default_rng(seed)
        if fill:
            self.put(np.ones((h, w), bool), fill)

    def put(self, mask, color):
        self.c[mask], self.a[mask] = rgb(color), True

    def rect(self, x, y, w, h, color):
        self.put(self.box(x, y, w, h), color)

    def box(self, x, y, w, h, cut=0):
        X, Y = self.xs, self.ys
        m = (X >= x) & (X < x + w) & (Y >= y) & (Y < y + h)
        if cut:
            dx = np.minimum(X - x, x + w - 1 - X)
            dy = np.minimum(Y - y, y + h - 1 - Y)
            m &= dx + dy >= cut
        return m

    def disc(self, x, y, rx, ry=None):
        return ((self.xs + 0.5 - x) / rx) ** 2 + ((self.ys + 0.5 - y) / (ry or rx)) ** 2 <= 1

    def line(self, points, width):
        m = np.zeros((self.h, self.w), bool)
        X, Y = self.xs + 0.5, self.ys + 0.5
        for (ax, ay), (bx, by) in zip(points, points[1:]):
            dx, dy = bx - ax, by - ay
            k = np.clip(((X - ax) * dx + (Y - ay) * dy) / max(1e-6, dx * dx + dy * dy), 0, 1)
            m |= np.hypot(X - ax - k * dx, Y - ay - k * dy) <= width / 2
        return m

    def poly(self, points):
        m = np.zeros((self.h, self.w), bool)
        X, Y = self.xs + 0.5, self.ys + 0.5
        for (ax, ay), (bx, by) in zip(points, points[1:] + points[:1]):
            m ^= ((ay > Y) != (by > Y)) & (X < (bx - ax) * (Y - ay) / ((by - ay) or 1e-9) + ax)
        return m

    def blobs(self, cell, seed=0):
        """Taches à bords en marches, entre 0 et 1."""
        rng = np.random.default_rng(seed)
        g = rng.random((self.h // cell + 3, self.w // cell + 3))
        y, x = self.ys / cell, self.xs / cell
        i, j = y.astype(int), x.astype(int)
        fy, fx = y - i, x - j
        fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
        return (g[i, j] * (1 - fx) + g[i, j + 1] * fx) * (1 - fy) + (g[i + 1, j] * (1 - fx) + g[i + 1, j + 1] * fx) * fy

    def bands(self, mask, value, colors):
        """Dégradé en aplats, avec un tramage d'un pixel à chaque passage."""
        k = np.clip(value, 0, 0.9999) * len(colors) - 0.5
        step = np.where((k % 1 > 0.40) & (k % 1 < 0.60), np.floor(k) + ((self.xs + self.ys) % 2), np.round(k))
        step = np.clip(step, 0, len(colors) - 1).astype(int)
        table = np.array([rgb(c) for c in colors])
        self.c[mask], self.a[mask] = table[step][mask], True

    def paste(self, px, x, y, tint=None):
        h, w = px.shape[:2]
        x0, y0, x1, y1 = max(x, 0), max(y, 0), min(x + w, self.w), min(y + h, self.h)
        part = px[y0 - y:y1 - y, x0 - x:x1 - x]
        m = part[..., 3] > 0.5
        self.c[y0:y1, x0:x1][m] = rgb(tint) if tint else part[..., :3][m]
        self.a[y0:y1, x0:x1] |= m

    def shade(self, mask, k):
        self.c[mask] = np.clip(self.c[mask] * k, 0, 255)

    def text(self, words, x, y, size, color, rim=None, align=0.5, most=None):
        """Police du jeu, sans lissage. y = milieu des petites lettres ; most = largeur à ne pas dépasser."""
        m = letters(words, size)
        while most and m.shape[1] > most:
            size -= 0.5
            m = letters(words, size)
        h, w = m.shape
        full = np.zeros((self.h, self.w), bool)
        x0, y0 = int(round(x - w * align)), int(round(y - h / 2))
        ys, xs = np.nonzero(m)
        ys, xs = ys + y0, xs + x0
        ok = (ys >= 0) & (ys < self.h) & (xs >= 0) & (xs < self.w)
        full[ys[ok], xs[ok]] = True
        if rim:
            self.put(grow(full, 2, True), rim)
        self.put(full, color)

    def title(self, words, x, y, high, wide, brush, ramp, gap=3, rim=INK, deep=3, jump=2):
        """Lettres rebondies : contour, épaisseur, dégradé en bandes et reflet."""
        total = sum(LETTERS[c][0] * wide + gap + brush - 1 if c != " " else wide * 0.55 for c in words) - gap
        at = x - total / 2 + brush / 2
        face = np.zeros((self.h, self.w), bool)
        rows = np.zeros((self.h, self.w))
        for i, c in enumerate(words):
            if c == " ":
                at += wide * 0.55
                continue
            k, strokes = LETTERS[c]
            top = y - high / 2 + (jump if i % 2 else -jump) * 0.5
            m = np.zeros((self.h, self.w), bool)
            for s in strokes:
                m |= self.line([(at + px * k * wide, top + py * high) for px, py in s], brush)
            face |= m
            rows[m] = ((self.ys - top + brush / 2) / (high + brush))[m]
            at += k * wide + gap + brush - 1
        body = face.copy()
        for d in range(1, deep + 1):
            body[d:] |= face[:-d]
        self.put(grow(body, 2, True), rim)
        self.put(body, ramp[-1])
        self.bands(face, rows, ramp[:-1])
        # Reflet en haut à gauche de chaque trait.
        edge = face & ~np.roll(face, 1, 0)
        self.put(np.roll(edge, 1, 0) & face & (rows < 0.55), "fffdf0")
        under = face & ~np.roll(face, -1, 0)
        self.shade(under, 0.86)

    def save(self, name):
        im = bpy.data.images.new(name, self.w, self.h, alpha=True)
        im.pixels = np.concatenate([self.c[::-1] / 255, self.a[::-1, :, None].astype(float)], -1).ravel()
        im.pack()
        return im


def arc(cx, cy, rx, ry, a, b, n=10):
    return [(cx + rx * math.cos(math.radians(a + (b - a) * i / n)), cy + ry * math.sin(math.radians(a + (b - a) * i / n))) for i in range(n + 1)]


# Chaque lettre : sa largeur, puis ses traits, dans un carré de 0 à 1 (y vers le bas).
LETTERS = {
    "A": (1.0, [[(0, 1), (0.5, 0), (1, 1)], [(0.22, 0.66), (0.78, 0.66)]]),
    "D": (0.95, [[(0, 0), (0, 1)], [(0, 0), (0.35, 0)] + arc(0.35, 0.5, 0.65, 0.5, -90, 90) + [(0, 1)]]),
    "E": (0.8, [[(1, 0), (0, 0), (0, 1), (1, 1)], [(0, 0.5), (0.8, 0.5)]]),
    "F": (0.8, [[(1, 0), (0, 0), (0, 1)], [(0, 0.5), (0.78, 0.5)]]),
    "H": (0.9, [[(0, 0), (0, 1)], [(1, 0), (1, 1)], [(0, 0.5), (1, 0.5)]]),
    "I": (0.0, [[(0, 0), (0, 1)]]),
    "L": (0.75, [[(0, 0), (0, 1), (1, 1)]]),
    "N": (0.95, [[(0, 1), (0, 0), (1, 1), (1, 0)]]),
    "O": (1.05, [arc(0.5, 0.5, 0.5, 0.5, 0, 360, 20)]),
    "P": (0.85, [[(0, 1), (0, 0), (0.45, 0)] + arc(0.45, 0.28, 0.55, 0.28, -90, 90) + [(0, 0.56)]]),
    "R": (0.9, [[(0, 1), (0, 0), (0.45, 0)] + arc(0.45, 0.27, 0.50, 0.27, -90, 90) + [(0, 0.54)], [(0.45, 0.54), (1, 1)]]),
    "S": (0.85, [arc(0.5, 0.26, 0.48, 0.26, -25, -270, 12) + arc(0.5, 0.75, 0.50, 0.25, -90, 155, 12)]),
    "M": (1.2, [[(0, 1), (0, 0), (0.5, 0.65), (1, 0), (1, 1)]]),
    "T": (0.85, [[(0, 0), (1, 0)], [(0.5, 0), (0.5, 1)]]),
    "U": (0.95, [[(0, 0), (0, 0.62)] + arc(0.5, 0.62, 0.5, 0.38, 180, 0) + [(1, 0)]]),
    "V": (1.0, [[(0, 0), (0.5, 1), (1, 0)]]),
    "!": (0.0, [[(0, 0), (0, 0.62)], [(0, 1), (0, 1.02)]]),
    "X": (0.95, [[(0, 0), (1, 1)], [(1, 0), (0, 1)]]),
}


def letters(words, size, fine=4):
    """Le texte dans la police du jeu, en pixels pleins ou vides."""
    c = bpy.data.curves.new("t", "FONT")
    c.font = bpy.data.fonts.load(FONT, check_existing=True)
    c.body, c.size, c.resolution_u = words, 1.0, 2
    o = bpy.data.objects.new("t", c)
    bpy.context.collection.objects.link(o)
    bpy.context.view_layer.update()
    mesh = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(o)
    mesh.calc_loop_triangles()
    p = np.array([v.co[:2] for v in mesh.vertices]) * size
    p[:, 0] -= p[:, 0].min()
    top, low = size * 0.95, -size * 0.32
    w, h = int(p[:, 0].max()) + 3, int(top - low) + 1
    big = np.zeros((h * fine, w * fine), bool)
    for t in mesh.loop_triangles:
        q = np.stack([(p[list(t.vertices), 0] + 1) * fine, (top - p[list(t.vertices), 1]) * fine], -1)
        x0, y0 = np.maximum(np.floor(q.min(0)).astype(int), 0)
        x1, y1 = np.ceil(q.max(0)).astype(int) + 1
        ys, xs = np.mgrid[y0:min(y1, h * fine), x0:min(x1, w * fine)]
        s = [(q[(i + 1) % 3][0] - q[i][0]) * (ys + 0.5 - q[i][1]) - (q[(i + 1) % 3][1] - q[i][1]) * (xs + 0.5 - q[i][0]) for i in range(3)]
        big[y0:min(y1, h * fine), x0:min(x1, w * fine)] |= ((s[0] >= 0) & (s[1] >= 0) & (s[2] >= 0)) | ((s[0] <= 0) & (s[1] <= 0) & (s[2] <= 0))
    return big.reshape(h, fine, w, fine).mean((1, 3)) > 0.34


# --- Matières communes ----------------------------------------------------------------------

def leather(s, ramp):
    """Cuir matelassé : du plus sombre au plus clair."""
    n = s.blobs(17, 3) * 0.6 + s.blobs(7, 4) * 0.4
    s.bands(np.ones((s.h, s.w), bool), (n - 0.22) * 1.5, ramp[1:4])
    a, b = (s.xs + s.ys) % 36, (s.xs - s.ys) % 36
    s.shade((a < 2) | (b < 2), 0.72)
    s.shade((a == 2) | (b == 34), 1.22)
    for y in range(0, s.h, 18):
        for x in range(0, s.w + 36, 36):
            cx = x + (18 if (y // 18) % 2 else 0)
            s.put(s.disc(cx + 1, y + 1, 4), ramp[0])
            s.put(s.disc(cx + 0.5, y, 3), "c98a2e")
            s.put(s.disc(cx, y - 0.5, 1.5), "ffe08a")
    # Bords usés : clair en haut, sombre en bas.
    edge = np.minimum(np.minimum(s.xs, s.w - 1 - s.xs), np.minimum(s.ys, s.h - 1 - s.ys))
    s.shade(edge < 5, 0.80)
    s.shade((s.ys < 3) | (s.xs > s.w - 4), 1.45)
    scuff = (s.blobs(5, 9) > 0.72) & (edge < 13) & (edge > 2)
    s.put(scuff & (s.blobs(3, 5) > 0.45), ramp[4])


def stitches(s, inset, thread, dark):
    def dash(x, y, flat):
        w, h = (8, 3) if flat else (3, 8)
        s.rect(x - 1, y - 1, w + 2, h + 3, dark)
        s.rect(x, y, w, h, thread)
        s.shade(s.box(x, y + h - 1, w, 1), 0.78)
    for x in range(inset + 22, s.w - inset - 26, 14):
        dash(x, inset, True); dash(x, s.h - inset - 3, True)
    for y in range(inset + 22, s.h - inset - 26, 14):
        dash(s.w - inset - 3, y, False)


def spine(s, ramp):
    """Bande de reliure, du côté gauche."""
    m = s.xs < 26
    s.shade(m, 0.70)
    s.shade(s.xs == 26, 0.45)
    s.shade((s.xs == 27) | (s.xs == 28), 1.30)
    s.shade((s.xs > 8) & (s.xs < 12), 1.25)


def porthole(s, cx, cy, r):
    """Hublot doré à rivets. Rend le masque de la vitre."""
    s.put(s.disc(cx + 2, cy + 5, r + 2), INK)
    s.put(s.disc(cx, cy, r + 2), INK)
    ring = s.disc(cx, cy, r)
    lean = (-(s.xs - cx) * 0.55 - (s.ys - cy) * 0.85) / r
    s.bands(ring, lean * 0.5 + 0.5, ["8f5418", "c07a22", "e5a534", "ffc93c", "ffe48f"])
    s.put(s.disc(cx, cy, r - 4) & ~s.disc(cx, cy, r - 5.4), "a86a1e")
    for k in range(10):
        a = math.tau * k / 10 + 0.31
        x, y = cx + (r - 7.5) * math.cos(a), cy + (r - 7.5) * math.sin(a)
        s.put(s.disc(x + 0.6, y + 1, 3.6), "7a4514"); s.put(s.disc(x, y, 2.8), "ffd75e"); s.put(s.disc(x - 0.8, y - 0.8, 1.2), "fffbe0")
    s.put(s.disc(cx, cy, r - 11), INK)
    return s.disc(cx, cy, r - 13)


def parchment(seed):
    s = Sheet(seed=seed)
    n = s.blobs(34, seed) * 0.65 + s.blobs(12, seed + 7) * 0.35
    s.bands(np.ones((PH, PW), bool), 0.40 + (n - 0.5) * 0.9, PARCH[1:])
    s.c = s.c * 0.45 + rgb(PARCH[2]) * 0.55
    edge = np.minimum(np.minimum(s.xs, PW - 1 - s.xs), np.minimum(s.ys, PH - 1 - s.ys)) + (s.blobs(6, seed + 2) - 0.5) * 9
    s.put(edge < 3.5, PARCH[0]); s.put((edge >= 3.5) & (edge < 6), PARCH[1])
    speck = s.rng.random((PH, PW)) > 0.9965
    s.put(speck, "cdb27a")
    return s


def tape(s, x, y, w, h, color="e9cf86"):
    m = s.box(x, y, w, h)
    m &= ~((s.xs == x) & (s.ys % 4 < 2)) & ~((s.xs == x + w - 1) & (s.ys % 4 >= 2))
    s.c[m] = s.c[m] * 0.25 + rgb(color) * 0.75
    s.shade(m & (s.ys == y + h - 1), 0.85); s.shade(m & (s.ys == y + 1), 1.10)


# --- Fishodex ------------------------------------------------------------------------------------
# Un vieux carnet relié, dessiné à la main : des aplats, un trait d'encre qui tremble un peu, rien qui brille.

HIDE, CLOTH, BIND, PAPER, PEN = "1f5f70", "b8433a", "4a2a1c", "f6ead0", "33231f"


def hand(points, seed=0, shake=1.1):
    """Le tremblé de la main : la même ligne, repassée pas à pas."""
    rng, out = np.random.default_rng(seed), []
    for (ax, ay), (bx, by) in zip(points, points[1:]):
        n = max(1, int(math.hypot(bx - ax, by - ay) / 9))
        out += [(ax + (bx - ax) * i / n, ay + (by - ay) * i / n) for i in range(n)]
    out.append(points[-1])
    push = rng.normal(0, shake, (len(out), 2))
    push = (push + np.roll(push, 1, 0)) / 2
    if points[0] == points[-1]:
        push[-1] = push[0]
    return [(x + dx, y + dy) for (x, y), (dx, dy) in zip(out, push)]


def frame(x, y, w, h, seed=0, shake=1.1):
    return hand([(x, y), (x + w, y), (x + w, y + h), (x, y + h), (x, y)], seed, shake)


def crayon(s, mask, color, step=9, width=2.2, lean=0.7, seed=0):
    """Quelques hachures dans une forme, comme au crayon de couleur."""
    wave = 1.6 * np.sin(s.xs * 0.11 + seed) + 1.2 * np.sin(s.ys * 0.17)
    s.put(mask & ((s.ys + s.xs * lean + wave) % step < width) & (s.blobs(max(6, int(step * 2)), seed) > 0.34), color)


def ink_fish(s, cx, cy, k=1.0, pen=3.2, fine=True):
    """Le poisson de la couverture, à l'encre et au crayon. k = sa taille ; fine : avec ses écailles."""
    P = lambda pts: [(cx + x * k, cy + y * k) for x, y in pts]
    back = [(-58 + 94 * t, -31 * math.sin(math.pi * t ** 0.80) ** 0.85 - 3 * t) for t in [i / 16 for i in range(17)]]
    belly = [(-58 + 94 * t, 29 * math.sin(math.pi * t ** 0.86) ** 0.85 + 5 * t) for t in [i / 16 for i in range(16, -1, -1)]]
    body = back + belly
    tail = [(34, -4), (46, -18), (63, -27), (59, -10), (56, 2), (60, 14), (62, 29), (45, 19), (34, 6)]
    top = [(-22, -27), (-10, -43), (6, -46), (20, -40), (24, -22)]
    low = [(-8, 28), (0, 40), (12, 42), (16, 22)]
    for part in (tail, top, low):
        m = s.poly(P(part))
        s.put(m, "e2752f"); crayon(s, m, "c95a24", 8 * k, 2.4 * k, -1.6)
    m = s.poly(P(body))
    s.put(m, "f2953f")
    s.put(m & s.poly(P([(-60, 6), (-30, 11), (10, 12), (40, 6), (40, 40), (-60, 40)])), "fbe3b4")
    crayon(s, m & (s.ys < cy - 8 * k), "e2752f", 9 * k, 2.4 * k, 0.8, 3)
    draw = lambda pts, wide=1.0: s.put(s.line(P(pts), pen * wide), PEN)
    draw(tail); draw(top); draw(low); draw(body + body[:1])
    for y in (-14, -4, 14, 22) if fine else ():
        draw([(42, y * 0.5), (55, y)], 0.6)
    # L'ouïe, quelques écailles, la nageoire, l'œil rond et le sourire.
    draw(arc(-34, 0, 16, 24, -52, 52), 0.8)
    for x, y in ((-6, -14), (8, -14), (22, -10), (1, -4), (15, -3), (28, 0)) if fine else ():
        draw(arc(x, y, 5, 5, 20, 160, 6), 0.7)
    wing = arc(-10, 12, 15, 9, -80, 80, 8)
    m = s.poly(P(wing + [(-14, 12)]))
    s.put(m, "e2752f"); draw([(-14, 12)] + wing + [(-14, 12)], 0.8)
    if fine:
        draw([(-8, 10), (0, 9)], 0.6); draw([(-8, 14), (0, 15)], 0.6)
    s.put(s.disc(cx - 38 * k, cy - 7 * k, 7.5 * k), PEN); s.put(s.disc(cx - 38 * k, cy - 7 * k, 5.6 * k), "fffdf6")
    s.put(s.disc(cx - 39 * k, cy - 6 * k, 3.3 * k), PEN)
    draw(arc(-52, 5, 8, 6, 20, 120, 6), 0.8)


def fishodex_cover():
    """Le cuir du plat, frotté et éraflé ; tout le reste de la couverture est en relief (grimoire)."""
    s = Sheet(fill=HIDE)
    crayon(s, np.ones((PH, PW), bool), "1b5262", 15, 2.2, 0.75, 3)
    worn = s.blobs(34, 9) > 0.70
    s.put(worn, "2b6f80")
    for i in range(16):
        x, y = s.rng.integers(14, PW - 30), s.rng.integers(14, PH - 14)
        s.put(s.line(hand([(x, y), (x + s.rng.integers(8, 24), y + s.rng.integers(-7, 8))], i, 0.8), 1.6), "3b8494" if i % 2 else BIND)
    return s.save("fishodex_couverture")


def old_paper(seed, gutter):
    """Le vieux papier du carnet : crème passé, bords roussis, l'ombre de la reliure du côté « gutter » (0 ou PW)."""
    s = Sheet(fill="ecdcb6", seed=seed)
    s.put(s.blobs(40, seed) > 0.64, "e6d3a8")
    edge = np.minimum(np.abs(PW - gutter - s.xs), np.minimum(s.ys, PH - 1 - s.ys)) + (s.blobs(22, seed + 2) - 0.5) * 7 + (s.blobs(5, seed + 4) - 0.5) * 2
    s.put(edge < 3.5, "dcc592"); s.put(edge < 0.8, "bf9f68")
    near = np.abs(s.xs - gutter)
    s.shade(near < 13, 0.90); s.shade(near < 6, 0.84)
    return s


def block(s, words, x, y, high, wide, brush, color, shade=None, drop=2, gap=3):
    """Lettres d'affiche, à bouts carrés et d'une seule couleur ; « shade » : la deuxième encre, décalée."""
    size = [LETTERS[c][0] * wide + brush + gap if c != " " else wide * 0.6 for c in words]
    at, m = x - (sum(size) - gap) / 2 + brush / 2, np.zeros((s.h, s.w), bool)
    for c, step in zip(words, size):
        for stroke in LETTERS[c][1] if c != " " else ():
            m |= s.line([(at + px * LETTERS[c][0] * wide, y - high / 2 + py * high) for px, py in stroke], brush)
        at += step
    if shade:
        under = np.zeros_like(m)
        for d in range(1, drop + 1):
            under[d:, d:] |= m[:-d, :-d]
        s.put(under, shade)
    s.put(m, color)


def palm(s, clip, x, y, lean, high, k, dark, light):
    """Un palmier d'affiche : un tronc qui penche, des palmes dentelées, deux encres."""
    trunk = [(x + lean * t * t, y - high * t) for t in [i / 8 for i in range(9)]]
    s.put(s.poly([(px - 4.5 + 2 * i / 8, py) for i, (px, py) in enumerate(trunk)] + [(px + 4.5 - 2 * i / 8, py) for i, (px, py) in reversed(list(enumerate(trunk)))]) & clip, dark)
    tx, ty = trunk[-1]
    for i, (dx, up, down) in enumerate(((-30, 4, 40), (28, 4, 42), (-48, 12, 24), (46, 13, 22), (-42, 22, 2), (40, 23, 0), (-20, 24, -14), (19, 24, -15))):
        rib = [(tx + dx * k * t, ty - up * k * 4 * t * (1 - t) + down * k * t * t) for t in [j / 12 for j in range(13)]]
        fat = lambda t: 13 * k * math.sin(math.pi * min(1, t * 0.9 + 0.08)) ** 0.7
        low = [(px, py + fat(j / 12) * (1 if j % 2 else 0.5)) for j, (px, py) in enumerate(rib)]
        s.put(s.poly([(px, py - fat(j / 12) * 0.35) for j, (px, py) in enumerate(rib)] + low[::-1]) & clip, dark)
        s.put(s.line(rib[1:-2], 1.6) & clip, light)
    for dx, dy in ((-4, 5), (4, 6), (0, 9)):
        s.put(s.disc(tx + dx, ty + dy, 4.2) & clip, dark); s.put(s.disc(tx + dx - 0.6, ty + dy - 0.8, 2) & clip, light)


def fishodex_promise():
    """La réclame du Terminus : une affiche de voyage à l'ancienne, imprimée en six encres, collée sur la page et usée au pli."""
    s = old_paper(11, PW)
    NIGHT, CREAM, RED, GOLDEN, SKY, SEA = "15424a", "fbefcb", "cf4430", "efab45", "f6cb74", "1f8088"
    sheet_ = s.poly(hand([(13, 10), (222, 13), (220, 300), (11, 297)], 4, 0.5))
    s.shade(np.roll(sheet_, (3, 2), (0, 1)), 0.80)
    s.put(sheet_, CREAM)
    pic = s.poly([(20, 17), (215, 20), (213, 281), (18, 278)])
    # Le ciel en rayons, le soleil rouge, la mer rayée de son reflet.
    cx, hor = 117, 196
    way = np.degrees(np.arctan2(s.ys - hor + 6, s.xs - cx))
    s.put(pic, SKY); s.put(pic & ((way + 184) % 16 < 8), GOLDEN)
    s.put(pic & s.disc(cx, hor - 16, 55), CREAM); s.put(pic & s.disc(cx, hor - 16, 50), RED)
    sea = pic & (s.ys >= hor)
    s.put(sea, SEA)
    for i, (y, half) in enumerate(((199, 46), (203, 34), (208, 40), (213, 24), (218, 30))):
        s.rect(cx - half + (i % 2) * 5, y, half * 2, 2, RED if i % 2 == 0 else GOLDEN)
    for x, y, w in ((26, 201, 24), (176, 205, 30), (30, 211, 16), (190, 214, 20)):
        s.rect(x, y, w, 2, "7cc0b6")
    shore = 219 + 3 * np.sin(s.xs * 0.06)
    s.put(pic & (s.ys > shore), CREAM); s.put(pic & (s.ys > shore + 3), SKY)
    s.put(pic & (s.ys > 236), NIGHT)
    palm(s, pic, 36, 246, 16, 122, 0.98, NIGHT, SEA)
    palm(s, pic, 203, 246, -12, 96, 0.80, NIGHT, SEA)
    s.paste(sprite("textures/fish/fishobus.png"), 62, 199)
    block(s, "LE PARADIS", 118, 43, 28, 11, 6.5, NIGHT, None)
    block(s, "VOUS ATTEND", 118, 72, 11, 7, 3.2, RED, None, gap=3.4)
    # Le bandeau : la seule chose que Mamie en a retenue.
    s.put(s.poly([(18, 247), (215, 249), (213, 281), (18, 278)]), RED)
    s.put(s.line([(18, 246), (215, 248)], 2.4), CREAM)
    block(s, "AU TERMINUS !", 117, 264, 17, 9.5, 4.6, CREAM, "8f2a20")
    s.text("Aller simple, retour non prévu", 117, 290, 14, NIGHT, most=190)
    # Pliée en quatre pendant des années : l'encre est partie aux plis et au coin.
    fold = (np.abs(s.xs - 118 - 1.2 * np.sin(s.ys * 0.09)) < 1) | (np.abs(s.ys - 150 - 1.2 * np.sin(s.xs * 0.07)) < 1)
    s.put(fold & sheet_ & (s.blobs(5, 3) > 0.42), CREAM)
    s.shade(np.roll(fold, 1, 1) & sheet_, 0.93)
    s.put(sheet_ & (s.blobs(4, 8) > 0.90), CREAM)
    curl = s.poly([(222, 13), (222, 36), (199, 13)])
    s.put(curl, "ecdcb6"); s.put(s.poly([(199, 13), (222, 36), (203, 33)]), "d9c28e"); s.put(s.line([(199, 13), (222, 36)], 1.6), "b9985f")
    for x, y, a in ((14, 11, 1), (219, 298, 1), (13, 296, -1)):
        s.put(s.poly([(x - 13, y + 9 * a - 5), (x + 9, y - 9 * a - 5), (x + 13, y - 9 * a + 5), (x - 9, y + 9 * a + 5)]), "c9b27a")
    return s.save("fishodex_promesse")


def fishodex_page():
    """Le registre à remplir : une ligne par poisson, son ombre pour seul indice, et rien d'écrit."""
    s = old_paper(23, 0)
    PRINT, GHOST = "4a3527", "c0a270"
    block(s, "POISSONS", 126, 24, 20, 10, 4.6, PRINT)
    s.text("à collecter", 126, 49, 20, "a8402f")
    s.put(s.line(hand([(19, 63), (226, 64)], 60, 0.5), 3), PRINT); s.put(s.line(hand([(21, 68), (224, 68)], 61, 0.5), 1.2), PRINT)
    rows = ["sardine", "crabe", "baby_shark", "requin_blanc", "poisson_lune", "barracuda", "raie_ectoplasme"]
    for i, name in enumerate(rows):
        y = 69 + i * 31
        px = sprite("textures/fish/%s.png" % name)
        k = max(px.shape[1] / 60, px.shape[0] / 27)
        px = px[(np.arange(int(px.shape[0] / k)) * k).astype(int)][:, (np.arange(int(px.shape[1] / k)) * k).astype(int)]
        s.paste(px, 77 - px.shape[1] // 2, y + 16 - px.shape[0] // 2, GHOST)
        # La case à cocher, puis la place du nom : une ligne vide.
        s.put(s.line(frame(22 + i % 2, y + 8 + (i * 2) % 3, 15, 14, 40 + i, 1.1), 2.2), PRINT)
        s.put((s.ys == y + 21) & (s.xs >= 116) & (s.xs < 222) & (s.xs % 4 < 2), PRINT)
        s.put(s.line(hand([(20, y + 30), (225, y + 31)], 70 + i, 0.6), 1.2), "a98f62")
    s.text("la suite au dos", 222, 299, 13, "8d7449", align=1)
    return s.save("fishodex_page")


# --- Lapinodex ------------------------------------------------------------------------------------------

def lapinodex_cover():
    s = Sheet()
    leather(s, ["1f1238", "3a2163", "4a2a78", "57348c", "8a62c0"])
    spine(s, None)
    stitches(s, 8, "ffc93c", "1f1238")
    s.put(s.box(34, 26, 192, 50, 8), "1f1238")
    s.title("LAPINODEX", 130, 50, 28, 13.5, 8, ["fff6cf", "ffe27a", "ffc93c", "f7a02c", "7a3c12"], gap=3)
    cx, cy, r = 133, 168, 84
    glass = porthole(s, cx, cy, r)
    s.bands(glass, (s.ys - cy + r) / (2 * r), ["2a1a4a", "3a2466", "4a2f80"])
    # Un projecteur braqué sur le pauvre lapin.
    beam = glass & (np.abs(s.xs - cx) < 20 + (s.ys - cy + r) * 0.36)
    s.put(beam, "7a58b0"); s.put(beam & (np.abs(s.xs - cx) < 10 + (s.ys - cy + r) * 0.28), "a785d6")
    s.put(s.disc(cx, cy + 54, 56, 10) & glass, "f3e2a8"); s.put(s.disc(cx, cy + 56, 40, 6) & glass, "d9c07a")
    s.paste(sprite("ui/portraits/pruneau_peur.png"), cx - 33, cy - 38)
    for dx, dy in ((40, -16), (-43, -8), (46, 8)):
        drop = s.disc(cx + dx, cy + dy, 3.2, 4.2) | s.poly([(cx + dx - 3, cy + dy - 1), (cx + dx, cy + dy - 9), (cx + dx + 3, cy + dy - 1)])
        s.put(grow(drop, 1) & glass, INK); s.put(drop & glass, "9be3f0"); s.put(s.disc(cx + dx - 1, cy + dy, 1.1) & glass, "ffffff")
    # Vu depuis la gueule du brochet : ses dents tout autour.
    for k in range(22):
        a = math.tau * (k + 0.5) / 22
        big = 17 if k % 2 else 11
        q = lambda ang, rad: (cx + rad * math.cos(ang), cy + rad * math.sin(ang))
        tooth = s.poly([q(a - 0.115, r - 11), q(a + 0.115, r - 11), q(a, r - 13 - big)])
        s.put(grow(tooth, 1) & glass, INK); s.put(tooth & glass, "fff8e6"); s.put(tooth & ((s.xs - cx) * math.sin(a) - (s.ys - cy) * math.cos(a) > 1) & glass, "dccaa6")
    s.put(s.box(70, 268, 130, 27, 3), "1f1238"); s.put(s.box(72, 270, 126, 23, 2), "ffc93c"); s.put(s.box(72, 270, 126, 3, 1), "ffe99a"); s.shade(s.box(72, 289, 126, 4), 0.78)
    s.text("Collection privée", 135, 280, 16, "3a2163", most=112)
    return s.save("lapinodex_couverture")


def photo(s, x, y, px, name, back):
    """Photo d'identité : toise derrière, nom à l'encre violette."""
    w, h = 96, 118
    s.shade(s.box(x + 3, y + 4, w, h, 1), 0.74)
    s.put(s.box(x, y, w, h, 1), "b9a888"); s.put(s.box(x + 1, y + 1, w - 2, h - 2, 1), "fffdf6")
    pic = s.box(x + 6, y + 6, w - 12, 90)
    s.put(pic, back[0]); s.put(pic & ((s.ys - y - 6) % 15 < 1), back[1]); s.put(pic & ((s.ys - y - 6) % 15 < 1) & ((s.xs - x) % 84 < 12), back[2])
    s.put(pic & (s.xs > x + w - 20) & (s.ys < y + 96), back[1])
    ph, pw = px.shape[:2]
    keep = s.a.copy()
    part = px[:max(1, 90 - max(0, 90 - ph))]
    s.paste(part, x + w // 2 - pw // 2, y + 96 - part.shape[0])
    s.a = keep | s.a
    s.text(name, x + w / 2, y + 106, 16, VIOLET, most=86)


def cross(w=92, h=92, seed=1):
    """Deux coups de plume rouges, un peu baveux."""
    s = Sheet(w, h, seed=seed)
    for a, b, k in (((9, 11), (w - 9, h - 9), 0), ((w - 11, 8), (10, h - 12), 1)):
        n = 14
        pts = [(a[0] + (b[0] - a[0]) * i / n + 1.6 * math.sin(i * 1.3 + k), a[1] + (b[1] - a[1]) * i / n + 1.6 * math.cos(i * 1.7 + k)) for i in range(n + 1)]
        for i, (p, q) in enumerate(zip(pts, pts[1:])):
            m = s.line([p, q], 8.5 - 4.0 * i / n)
            s.put(m, "c4322e")
        s.put(s.line([(x - 1, y - 2) for x, y in pts[1:-3]], 2) & s.a, "ec6a58")
    for x, y, r in ((w - 7, h - 20, 2.2), (14, h - 6, 1.6), (w * 0.56, h * 0.62, 2.0)):
        s.put(s.disc(x, y, r), "c4322e")
    return s


GREY = ("cfe0de", "a9c2c4", "7f9ea6")


def lapinodex_done():
    s = parchment(31)
    s.text("Déjà livrés", 112, 21, 25, VIOLET)
    s.put(s.line([(48, 36), (84, 38), (132, 35), (176, 37)], 2.4), "c4322e")
    for x, who, name in ((10, "papa", "Papa"), (114, "maman", "Maman")):
        photo(s, x, 46, sprite("ui/portraits/%s.png" % who), name, GREY)
        x_ = cross(seed=2)
        s.paste(np.concatenate([x_.c, x_.a[..., None].astype(float)], -1), x + 2, 50)
        tape(s, x + 34, 40, 28, 12)
    photo(s, 10, 180, sprite("ui/portraits/mamie_clapier.png"), "Mamie", ("f3dcc0", "dfc09c", "c49f78"))
    tape(s, 44, 174, 28, 12)
    for i, words in enumerate(("Ne pêche pas.", "Allergique", "au poisson.")):
        s.text(words, 163, 196 + i * 18, 16, VIOLET, most=98)
    s.text("Dommage.", 163, 258, 20, "c4322e", most=98)
    s.put(s.line([(122, 271), (158, 273), (202, 270)], 2), "c4322e")
    # Une petite arête, dessinée dans la marge.
    s.put(s.line([(143, 288), (181, 288)], 2) | s.poly([(181, 281), (193, 288), (181, 295)]) | s.poly([(143, 288), (134, 282), (134, 294)]), "9a86b8")
    for x in (151, 159, 167, 175):
        s.put(s.line([(x, 283), (x, 293)], 2), "9a86b8")
    return s.save("lapinodex_livres")


BROOD = ["ui/portraits/civet.png", "ui/portraits/moutarde.png", "ui/portraits/pruneau.png", "ui/portraits/terrine.png"]
## La photo des petits sur sa page : x, y, largeur, hauteur de l'image, sans la marge du nom.
PHOTO = (18, 46, 204, 136)


def lapinodex_next():
    """Une seule photo pour toute la portée : le Don les raye d'un coup, qu'on joue seul ou à quatre."""
    s = parchment(47)
    s.text("À venir", 128, 21, 25, VIOLET)
    s.put(s.line([(92, 36), (128, 38), (166, 35)], 2.4), "c4322e")
    x, y, w, h = PHOTO
    s.shade(s.box(x + 3, y + 4, w, h + 34, 1), 0.74)
    s.put(s.box(x, y, w, h + 34, 1), "b9a888"); s.put(s.box(x + 1, y + 1, w - 2, h + 32, 1), "fffdf6")
    pic = s.box(x + 6, y + 6, w - 12, h - 6)
    s.bands(pic, (s.ys - y - 6) / (h - 6), ["9ed9ee", "b8e6f0", "d6f1ec"])
    s.put(pic & (s.ys > y + 92 + 5 * np.sin(s.xs * 0.045)), "8fce74"); s.put(pic & (s.ys > y + 114 + 3 * np.sin(s.xs * 0.07 + 1)), "74b860")
    # Les deux grands derrière, les deux autres devant : chacun coupé par le bas de la photo.
    for path, cx, foot in zip(BROOD, (52, 152, 80, 124), (118, 118, h, h)):
        px = sprite(path)
        ph, pw = px.shape[:2]
        keep = s.a.copy()
        cut = min(ph, foot - 8)
        s.paste(px[:cut], x + cx - pw // 2, y + foot - cut)
        s.a = keep | s.a
    # Le bas de la photo par-dessus tout ce qui dépasse.
    s.put(s.box(x + 1, y + h, w - 2, 33), "fffdf6")
    s.text("Les petits Clapier", x + w / 2, y + h + 16, 20, VIOLET, most=w - 20)
    for tx in (x + 22, x + w - 52):
        tape(s, tx, y - 6, 30, 12)
    s.text("Adorent la pêche.", 120, 243, 17, VIOLET, most=200)
    s.text("Parfait.", 120, 268, 22, "c4322e", most=200)
    s.put(s.line([(84, 281), (120, 283), (158, 280)], 2), "c4322e")
    return s.save("lapinodex_suivants")


# --- Livres en 3D ------------------------------------------------------------------------------------------

def skin(image):
    m = bpy.data.materials.new(image.name)
    m.use_nodes = True
    tex = m.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image, tex.interpolation = image, "Closest"
    shader = m.node_tree.nodes["Principled BSDF"]
    m.node_tree.links.new(tex.outputs["Color"], shader.inputs["Base Color"])
    shader.inputs["Roughness"].default_value = 1
    return m


def sheet(size, at, image, face=1, clear=False):
    """Image à plat ; face = 1 se lit depuis +Y, -1 depuis -Y."""
    w, h = size
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    corners = [(-w / 2, 0), (w / 2, 0), (w / 2, h), (-w / 2, h)]
    f = bm.faces.new([bm.verts.new(Vector(at) + Vector((x, 0, z))) for x, z in corners])
    for l, (x, z) in zip(f.loops, corners):
        l[uv].uv = (0.5 - x / w if face > 0 else 0.5 + x / w, z / h)
    f.normal_update()
    if f.normal.y * face < 0:
        f.normal_flip()
    mesh = bpy.data.meshes.new("m")
    bm.to_mesh(mesh); bm.free()
    m = skin(image)
    if clear:
        # Découpe nette : ces images ont des pixels vides.
        tex = next(n for n in m.node_tree.nodes if n.type == "TEX_IMAGE")
        cut = m.node_tree.nodes.new("ShaderNodeMath")
        cut.operation = "GREATER_THAN"
        cut.inputs[1].default_value = 0.5
        m.node_tree.links.new(tex.outputs["Alpha"], cut.inputs[0])
        m.node_tree.links.new(cut.outputs[0], m.node_tree.nodes["Principled BSDF"].inputs["Alpha"])
    mesh.materials.append(m)
    o = bpy.data.objects.new("o", mesh)
    bpy.context.collection.objects.link(o)
    return o


def board(w, h, d, at, color, r=0.045, soft=0.010, left=False):
    """Plat de couverture : coins arrondis côté tranche (partout si left), arêtes douces."""
    def outline(shrink):
        pts = []
        for cx, cz, a0, rr in ((-w / 2 + r, h - r, 90, r), (-w / 2 + r, r, 180, r), (w / 2 - (r if left else 0.008), r if left else 0.008, 270, r if left else 0.008), (w / 2 - (r if left else 0.008), h - (r if left else 0.008), 0, r if left else 0.008)):
            for i in range(6):
                a = math.radians(a0 + 18 * i)
                pts.append((cx + (rr - min(shrink, rr * 0.9)) * math.cos(a), cz + (rr - min(shrink, rr * 0.9)) * math.sin(a)))
        return pts
    bm = bmesh.new()
    rows = [[bm.verts.new(Vector(at) + Vector((x, y, z))) for x, z in outline(k)] for y, k in ((-d / 2, soft), (-d / 2 + soft, 0), (d / 2 - soft, 0), (d / 2, soft))]
    n = len(rows[0])
    for a, b in zip(rows, rows[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    bm.faces.new(rows[0]); bm.faces.new(rows[-1])
    from scarabee import obj
    return obj(bm, color, True)


def corner(parts, x, z, sx, sz, y):
    """Coin de métal bombé, avec son rivet."""
    parts.append(fin([(0, 0), (0.150 * sx, 0), (0.138 * sx, 0.030 * sz), (0.085 * sx, 0.048 * sz), (0.048 * sx, 0.085 * sz), (0.030 * sx, 0.138 * sz), (0, 0.150 * sz)], (x, y, z), GOLD, None, 0.018))
    parts.append(ball((x + 0.040 * sx, y + 0.016, z + 0.040 * sz), (0.017, 0.010, 0.017), "fff0b0", u=12, v=8))
    parts.append(ball((x + 0.040 * sx, y + 0.012, z + 0.040 * sz), (0.023, 0.008, 0.023), "a86a1e", u=12, v=8))


def book(name, hide, dark, cover, promise, page, ribbon, plain, extra=None, relief=None):
    """« plain » : sans les coins, les nerfs ni le hublot du Lapinodex ; relief(y) : ce qu'on pose sur le plat."""
    D, T, M = 0.125, 0.040, 0.030
    e = W / 2
    back = [board(W, H, T, (0, -D / 2 - T / 2, 0), hide)]
    for i in range(7):
        y = -D / 2 + 0.009 + (D - 0.018) * i / 6
        back.append(board(W - 2 * M + (0.006 if i % 2 else 0), H - 2 * M + (0.006 if i % 2 else 0), D / 7, (0.004, y, M), "f3e7c6" if i % 2 else "cdb27a", 0.035, 0.002))
    back.append(sheet((W - 2 * M, H - 2 * M), (0.004, D / 2 + 0.0015, M), page))
    for sz, z in () if plain else ((1, 0), (-1, H)):
        corner(back, -e - 0.004, z - 0.004 * sz, 1, sz, -D / 2 - T / 2)
    # Marque-page qui dépasse en bas.
    back.append(patch(lambda u, v: Vector((-0.02 + 0.05 * u + 0.012 * math.sin(v * 5), 0.01 + 0.17 * v, 0.032 - 0.028 * min(1, v * 2.2) + 0.008 * math.sin(v * 9))), ribbon, 2, 12))
    # Dos rond ; à nerfs dorés pour le Don.
    back.append(tube([(e - 0.012, 0.0, 0.006), (e - 0.012, 0.0, H - 0.006)], 0.074, dark, sides=22))
    for z in () if plain else (0.10, 0.27, H / 2, H - 0.27, H - 0.10):
        back.append(tube([(e - 0.012, 0.0, z - 0.013), (e - 0.012, 0.0, z + 0.013)], 0.081, GOLD, sides=22))
    front = [board(W, H, T, (0, D / 2 + T / 2 + 0.004, 0), hide)]
    y = D / 2 + T + 0.004
    front.append(sheet((W - 0.020, H - 0.020), (0, y + 0.0012, 0.010), cover))
    front.append(sheet((W - 2 * M, H - 2 * M), (0.004, D / 2 + 0.0028, M), promise, -1))
    if relief:
        front += relief(y + 0.002)
        # La réclame du Terminus, collée au dos : c'est là que Mamie l'a lue.
        back.append(sheet((W - 0.085, H - 0.105), (-0.012, -D / 2 - T - 0.0016, 0.052), promise, -1))
        # Le dos, ficelé à la grosse corde.
        for z in (0.13, 0.31, 0.55, 0.73):
            for k in range(3):
                back.append(tube([(e - 0.012, 0.0, z + 0.021 * k - 0.010), (e - 0.012, 0.0, z + 0.021 * k + 0.009)], 0.081 - 0.002 * (k % 2), "e2c88f" if k % 2 else "c9a662", sides=16))
        # Quelques pages dépassent, jamais coupées droit.
        for q, drop, lean in ((-0.035, 0.012, 0.012), (0.010, 0.006, -0.016), (0.040, 0.016, 0.008)):
            leaf = board(W - 2 * M, H - 2 * M, 0.003, (-0.012, q, M + drop), "f7ecd0", 0.02, 0.001)
            for v in leaf.data.vertices:
                v.co.z += lean * v.co.x / W
            back.append(leaf)
    if not plain:
        for sz, z in ((1, 0), (-1, H)):
            corner(front, -e - 0.004, z - 0.004 * sz, 1, sz, y - 0.004)
        # Le cadre du hublot, en relief sur le dessin.
        px = (W - 0.020) / PW
        at = Vector((W / 2 - 0.010 - 133 * px, y + 0.004, 0.010 + (PH - 168) * (H - 0.020) / PH))
        front.append(tube([at + Vector((0.2205 * math.cos(a), 0, 0.2215 * math.sin(a))) for a in [math.tau * i / 44 for i in range(45)]], 0.0145, GOLD, sides=8))
    group("Livre", back)
    group("Couverture", front, (e - 0.012, D / 2 + 0.002, 0))
    if extra:
        extra(D, e, M)
    export(name + ".glb")


def grimoire(y):
    """La couverture du Fishodex : ce que le Don a martelé, cousu, cloué et tordu à la main, sans une règle.
    Un poisson de laiton enroulé autour d'une perle, et un hameçon à la place du I. « y » : le dessus du plat."""
    rng = np.random.default_rng(7)
    # u : du dos à la tranche ; v : de haut en bas ; h : au-dessus du cuir.
    P = lambda u, v, h=0.0: Vector((W / 2 - u * W, y + h, H * (1 - v)))
    OLD, LIT, DIM, CORD = "d9982f", "f6cd62", "8f5a1c", "f1dfb0"
    parts = []
    def nail(p, r=0.013):
        parts.append(ball(p, (r, r * 0.7, r), LIT, u=10, v=6))
    def plate(points, color=OLD, high=0.012, nails=()):
        """Une plaque découpée à la cisaille : bord sombre, dessus plus petit et bombé."""
        parts.append(fin([(p.x, p.z) for p in points], (0, y, 0), DIM, None, high * 0.9))
        mid = sum(points, Vector()) / len(points)
        parts.append(fin([tuple((mid + (p - mid) * 0.86)[i] for i in (0, 2)) for p in points], (0, y + high * 0.55, 0), color, None, high))
        for p in nails:
            nail(p + Vector((0, high * 0.7, 0)))
    # Des coins jamais pareils, avec deux clous chacun.
    for u, v, su, sv in ((0.10, 0, 1, 1), (1, 0, -1, 1), (0.10, 1, 1, -1), (1, 1, -1, -1)):
        j = lambda: 0.012 * rng.uniform(-1, 1)
        at = lambda a, b: P(u + su * a * 0.72, v + sv * b * 0.72)
        plate([at(-0.012, -0.010), at(0.235 + j(), -0.010), at(0.215 + j(), 0.045 + j()), at(0.115 + j(), 0.070 + j()), at(0.060 + j(), 0.150 + j()), at(-0.012, 0.172 + j())],
              nails=[at(0.155, 0.026), at(0.034, 0.105)])
    # Couture au gros fil tout autour : des points de travers.
    def stitch(a, b):
        way = (b - a)
        a = a + Vector((rng.uniform(-1, 1), 0, rng.uniform(-1, 1))) * 0.005
        parts.append(tube([a, a + way * 0.5 + Vector((0, 0.007, 0)), a + way], [0.004, 0.0065, 0.004], CORD, sides=6))
    for v in (0.045, 0.955):
        for i in range(7):
            stitch(P(0.355 + 0.062 * i, v), P(0.392 + 0.062 * i, v + 0.006))
    for u in (0.140, 0.955):
        for i in range(13):
            if u < 0.5 or not 5 <= i <= 8:
                stitch(P(u, 0.165 + 0.0505 * i), P(u + 0.006, 0.196 + 0.0505 * i))
    # Le titre : du fil de laiton tordu à la pince, chaque lettre un peu à sa façon.
    words, wide, tall = "FISHODEX", 0.047, 0.088
    x = 0.195
    for i, c in enumerate(words):
        k, strokes = LETTERS[c]
        lean, up = rng.uniform(-0.13, 0.13), 0.010 * math.sin(i * 2.3) - 0.022 * math.sin(math.pi * (i + 0.5) / 8)
        spot = lambda px, py, h: P(x, 0.185 + up, h) + Vector((-(px * k * wide), 0, -(py - 0.5) * tall)) @ turn_y(lean)
        if c == "I":
            # Un hameçon : l'œillet en haut, la tige, et la pointe à ardillon qui remonte sous la barre du F.
            q = lambda dx, dz, h: P(x, 0.185 + up, h) + Vector((-(0.026 + dx), 0, dz))
            bend = [q(0.0, 0.052 - 0.105 * n / 4, 0) for n in range(5)] + [q(-0.021 + 0.021 * math.cos(a), -0.056 - 0.021 * math.sin(a), 0) for a in (0.6, 1.2, 1.8, 2.4, 3.0)] + [q(-0.043, -0.036, 0)]
            for thick, color, h in ((0.0125, DIM, 0.008), (0.0088, "eef3f2", 0.017)):
                lift = Vector((0, h, 0))
                parts.append(tube([p + lift for p in bend], [thick] * 9 + [thick * 0.7, 0.002], color, sides=8))
                parts.append(tube([q(-0.043, -0.036, h), q(-0.030, -0.050, h)], [0.002, thick * 0.6], color, sides=6))
                parts.append(tube([q(0.0, 0.066, h) + Vector((0.014 * math.cos(a), 0, 0.014 * math.sin(a))) for a in [math.tau * n / 14 for n in range(15)]], thick * 0.62, color, sides=6))
            x += (0.052 + 0.020) / W
            continue
        for line in strokes:
            parts.append(tube([spot(px, py, 0.006) for px, py in line], 0.0125, DIM, sides=8))
            parts.append(tube([spot(px, py, 0.014) for px, py in line], 0.0088, LIT, sides=8))
        x += (k * wide + 0.0235) / W
    # Le poisson, couché en rond, qui se mord la queue.
    hub, ring = P(0.545, 0.590), 0.172
    def body(t, a, puff=0.0):
        """t : de la queue (0) au museau (1) ; a : autour du corps, 0 vers l'extérieur du rond."""
        turn = math.radians(96 - 296 * t)
        r = float(np.interp(t, [0, 0.10, 0.30, 0.62, 0.80, 0.90, 0.97, 1.0], [0.014, 0.022, 0.042, 0.058, 0.066, 0.062, 0.040, 0.006])) + puff
        out = ring + r * math.cos(a) * 1.05
        return hub + Vector((-math.cos(turn) * out, 0.012 + max(-0.4, math.sin(a)) * r * 0.75, math.sin(turn) * out))
    parts.append(patch(lambda u, v: body(v, math.tau * u), OLD, 14, 60))
    parts.append(patch(lambda u, v: body(0.10 + 0.86 * v, math.pi * (0.70 + 0.36 * u), 0.002), LIT, 4, 48))
    for i in range(8):
        t = 0.20 + 0.075 * i
        for k, a in enumerate((0.55, 1.10, 1.65)):
            at = t + (0.037 if k % 2 else 0.0)
            parts.append(tube([body(at - 0.020 * math.cos(q), a + 0.24 * math.sin(q), 0.0015) for q in (-1.35, -0.7, 0, 0.7, 1.35)], 0.0036, DIM, sides=5))
    # L'ouïe, l'œil, la bouche.
    parts.append(tube([body(0.815 - 0.018 * math.sin(math.pi * q), 0.35 + 1.9 * q, 0.002) for q in [i / 8 for i in range(9)]], 0.0055, DIM, sides=6))
    eye = body(0.895, 1.02)
    parts += [ball(eye, (0.026, 0.014, 0.026), "fff8e6", u=14, v=8), ball(eye + Vector((0, 0.010, 0)), (0.014, 0.010, 0.014), INK, u=12, v=8), ball(eye + Vector((0.005, 0.018, 0.006)), (0.004, 0.003, 0.004), "ffffff", u=8, v=6)]
    parts.append(tube([body(0.985 - 0.045 * q, 1.75, 0.002) for q in (0, 0.5, 1)], 0.0042, DIM, sides=6))
    # Nageoires taillées dans la même tôle.
    def blade(points, color=OLD):
        parts.append(fin([(p.x, p.z) for p in points], (0, y + 0.012, 0), color, None, 0.010))
    edge = lambda t, far: hub + (body(t, 0) - hub) * Vector((1, 0, 1)).length / math.sqrt(2) * far
    back = [body(0.34 + 0.40 * i / 10, 0) for i in range(11)]
    high = [hub + (p - hub) * (1.0 + (0.19 if i % 2 else 0.09) * math.sin(math.pi * (0.12 + 0.8 * i / 10))) for i, p in enumerate(back)]
    for i in range(10):
        blade([back[i], back[i + 1], high[i + 1], high[i]], DIM if i % 2 else OLD)
    # La queue prolonge le rond : deux lobes qui s'ouvrent en éventail, une nervure dans chacun.
    q = math.radians(96)
    way, wide = Vector((math.sin(q), 0, math.cos(q))), Vector((-math.cos(q), 0, math.sin(q)))
    root = hub + wide * ring - way * 0.012
    for s, k in ((1, 1.0), (-1, 0.88)):
        at = lambda a, b: root + way * a * k + wide * b * s * k
        blade([at(0.0, -0.008), at(0.0, 0.016), at(0.030, 0.036), at(0.075, 0.066), at(0.118, 0.080), at(0.104, 0.046), at(0.078, 0.012), at(0.070, -0.002)], OLD if s > 0 else "c4832a")
        for a, b in ((0.092, 0.062), (0.080, 0.032)):
            parts.append(tube([at(0.022, 0.012) + Vector((0, 0.022, 0)), at(a, b) + Vector((0, 0.022, 0))], [0.0055, 0.003], DIM, sides=5))
    parts.append(tube([root + wide * 0.022 + Vector((0, 0.020, 0)), root + Vector((0, 0.028, 0)), root - wide * 0.022 + Vector((0, 0.020, 0))], 0.008, LIT, sides=6))
    # La perle, dans sa griffe de fil.
    parts.append(tube([hub + Vector((0.083 * math.cos(a), 0.010, 0.083 * math.sin(a) + 0.002 * math.sin(a * 5))) for a in [math.tau * i / 30 for i in range(31)]], 0.012, DIM, sides=7))
    # Coupée au ras du cuir : entière, elle perçait la première page.
    parts.append(ball(hub, (0.077, 0.050, 0.077), "8fe3d6", u=24, v=14, keep=lambda p: p.y > -0.4))
    parts.append(ball(hub + Vector((0.012, 0.012, 0.014)), (0.056, 0.042, 0.056), "c9fbef", u=20, v=12))
    parts.append(ball(hub + Vector((0.026, 0.036, 0.030)), (0.017, 0.012, 0.013), "ffffff", u=12, v=8))
    for a in (40, 160, 280):
        q = math.radians(a)
        parts.append(tube([hub + Vector((r * math.cos(q), h, r * math.sin(q))) for r, h in ((0.098, 0.004), (0.082, 0.030), (0.060, 0.046))], [0.011, 0.010, 0.005], LIT, sides=6))
    # La patte de cuir passe par-dessus la tranche ; un gros hameçon la retient.
    strap = [P(0.815, 0.560, 0.006), P(0.90, 0.562, 0.016), P(1.0, 0.563, 0.012), P(1.045, 0.563, -0.02), P(1.05, 0.563, -0.12)]
    def along(v):
        i = min(3, int(v * 4))
        return strap[i].lerp(strap[i + 1], v * 4 - i)
    for color, w, lift in ((BIND, 0.052, 0.0), ("8a4d2b", 0.042, 0.003)):
        parts.append(patch(lambda u, v: along(v) + Vector((-lift * (v > 0.6), lift * (v <= 0.6), (u - 0.5) * 2 * w)), color, 2, 16))
    # Un gros bouton de laiton la tient.
    parts.append(ball(P(0.862, 0.561, 0.016), (0.030, 0.016, 0.030), DIM, u=16, v=8))
    parts.append(ball(P(0.862, 0.561, 0.024), (0.022, 0.014, 0.022), LIT, u=16, v=8))
    return parts


def quill(D, e, M):
    """La plume du Don, et la croix qui attend sur la page « À venir »."""
    x, y = -e - 0.030, -0.025
    line = curve((x, y, 0.20), (x - 0.015, y, 0.60), (x - 0.10, y, 0.98), 12)
    p = [tube(line, [0.007] * 10 + [0.005, 0.002], "f3e7c6", sides=7), tube([(x, y, 0.21), (x, y, 0.15)], [0.012, 0.002], GOLD, sides=7)]
    for s, col in ((-1, "6d43a8"), (1, "8a62c0")):
        def vane(u, v):
            i = 3 + v * 8
            a, b = line[int(i)], line[min(11, int(i) + 1)]
            q = a + (b - a) * (i - int(i))
            wide = 0.070 * math.sin(math.pi * min(1, 0.10 + v * 0.93)) ** 0.7 * (1 - 0.18 * (int(v * 16) % 4 == 0))
            return q + Vector((s * u * wide, 0.012 * u, -0.045 * u))
        p.append(patch(vane, col, 3, 32))
    p.append(tube([(x, y, 0.44), (x, y, 0.49)], 0.026, "3a2163", sides=12))
    group("Plume", p, (x, y, 0.20))
    k = (W - 2 * M) / PW
    x, y, w, h = PHOTO
    wide, tall = w - 14, h + 4
    im = cross(wide, tall, 5).save("barre_petits")
    cx, cy = x + w / 2, y + h / 2 + 4
    size = (wide * k, tall * (H - 2 * M) / PH)
    at = (0.004 + (W - 2 * M) / 2 - cx * k, D / 2 + 0.0040, M + (PH - cy) * (H - 2 * M) / PH - size[1] / 2)
    group("Barre_petits", [sheet(size, at, im, 1, True)], at)


def fishodex():
    reset()
    book("fishodex", HIDE, BIND, fishodex_cover(), fishodex_promise(), fishodex_page(), "e8743a", True, relief=grimoire)


def lapinodex():
    reset()
    book("lapinodex", "4a2a78", "2c1a49", lapinodex_cover(), lapinodex_done(), lapinodex_next(), "ffc93c", False, quill)


MADE = {"fishodex": fishodex, "lapinodex": lapinodex}
if __name__ == "__main__":
    asked = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for what in asked or MADE:
        MADE[what]()
