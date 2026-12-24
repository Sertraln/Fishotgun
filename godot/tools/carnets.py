"""Fabrique le Fishodex, le Lapinodex et le tableau des parents : les images sont peintes pixel par pixel ici,
avec les poissons (assets/textures/fish) et les têtes (assets/ui) du jeu, puis posées sur des livres en 3D.
Après tools/famille.py, qui dessine les portraits. À relancer depuis godot/ si un dessin change :
blender --background --python tools/carnets.py -- fishodex lapinodex tableau
La couverture tourne sur l'objet Couverture ; les croix du Lapinodex sont des objets Barre_<nom>, à montrer une par une."""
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

def leather(s, ramp, pattern):
    """Cuir : du plus sombre au plus clair, avec un motif estampé."""
    n = s.blobs(17, 3) * 0.6 + s.blobs(7, 4) * 0.4
    s.bands(np.ones((s.h, s.w), bool), (n - 0.22) * 1.5, ramp[1:4])
    if pattern == "scales":
        for j in range(-1, s.h // 14 + 2):
            for i in range(-1, s.w // 26 + 2):
                cx, cy = i * 26 + (13 if j % 2 else 0), j * 14
                d = np.hypot((s.xs - cx) / 13.0, (s.ys - cy) / 15.0)
                m = (s.ys >= cy) & (np.abs(d - 0.97) < 0.05)
                s.shade(m, 0.80)
                s.shade((s.ys >= cy) & (np.abs(d - 0.86) < 0.045) & (s.xs < cx), 1.13)
    else:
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

def cute_fish(s, cx, cy, clip):
    """La mascotte : une petite carpe ronde, ravie, qui va mordre."""
    parts = []
    def add(m, *tones):
        parts.append((m & clip, tones))
    tail = s.poly([(cx + 26, cy + 1), (cx + 44, cy - 20), (cx + 54, cy - 19), (cx + 48, cy), (cx + 54, cy + 19), (cx + 44, cy + 20)])
    top = s.poly([(cx - 12, cy - 20), (cx - 2, cy - 36), (cx + 12, cy - 35), (cx + 22, cy - 16)])
    low = s.poly([(cx + 2, cy + 20), (cx + 10, cy + 33), (cx + 20, cy + 30), (cx + 18, cy + 15)])
    body = s.disc(cx, cy, 36, 26)
    whole = tail | top | low | body
    s.put(grow(whole, 3, True) & clip, "5a2417")
    for m in (tail, top, low):
        s.put(m & clip, "f08a35")
        s.put(m & clip & ((s.xs * 2 + s.ys) % 9 < 2), "d9651f")
    s.put(grow(body, 1) & ~body & (tail | top | low) & clip, "5a2417")
    s.put(body & clip, "ff9f3f")
    s.put(body & (s.ys < cy - 13) & clip, "f5832a")
    s.put(body & s.disc(cx - 6, cy + 18, 33, 17) & clip, "ffe6ad")
    for k in range(3):
        m = body & s.disc(cx + 14 + k * 9, cy - 2, 5, 17 - k * 3) & ~s.disc(cx + 9 + k * 9, cy - 2, 5, 18 - k * 3)
        s.put(m & (s.ys < cy + 12) & clip, "e0701f")
    s.put(s.disc(cx - 10, cy - 19, 9, 2.6) & body & clip, "ffd08a")
    # Nageoire de côté, œil immense, joue rose, sourire.
    wing = s.poly([(cx + 2, cy + 6), (cx + 18, cy + 4), (cx + 20, cy + 14), (cx + 8, cy + 17)])
    s.put(grow(wing, 1) & clip, "5a2417"); s.put(wing & clip, "f08a35")
    s.put(s.disc(cx - 14, cy - 3, 10.5, 12) & clip, "3a1a1c"); s.put(s.disc(cx - 14, cy - 3, 8.8, 10.3) & clip, "fffdf6")
    s.put(s.disc(cx - 16, cy - 2, 6.8, 8.6) & clip, "2a1a24")
    s.put(s.disc(cx - 18, cy - 6, 2.8) & clip, "ffffff"); s.put(s.disc(cx - 13.5, cy + 2, 1.5) & clip, "ffffff")
    s.put(s.disc(cx - 5, cy + 11, 5, 3) & clip, "ff8f86")
    s.put(s.line(arc(cx - 25, cy + 7, 5.5, 4.5, 10, 150), 2) & clip, "5a2417")


def fishodex_cover():
    s = Sheet()
    leather(s, ["3c2015", "633c22", "7c4c2b", "8f5a34", "b98550"], "scales")
    spine(s, None)
    stitches(s, 8, "f3dfae", "3c2015")
    s.title("FISHODEX", 129, 50, 28, 15.5, 9, ["fff6cf", "ffe27a", "ffc93c", "f7a02c", "9a4b16"], gap=4)
    cx, cy, r = 133, 164, 84
    glass = porthole(s, cx, cy, r)
    s.bands(glass, (s.ys - cy + r) / (2 * r), ["9be3dc", "6fcbd0", "49adc2", "3a8fb0", "2f6f98"])
    # Rais de lumière, fond de sable, algues et bulles.
    for k, (a, w) in enumerate(((-46, 9), (-14, 14), (24, 7))):
        m = glass & (np.abs(s.xs - (cx + a) - (s.ys - cy + r) * 0.33) < w) & (s.ys < cy + 34 - k * 8)
        s.c[m] = s.c[m] * 0.78 + 255 * 0.22
    floor = glass & (s.ys > cy + 49 + 4 * np.sin(s.xs * 0.09))
    s.put(floor, "f0d28c"); s.put(floor & (s.ys < cy + 52 + 4 * np.sin(s.xs * 0.09)), "fff0bd"); s.put(floor & (s.blobs(4, 2) > 0.72), "d9b366")
    for x, high, col in ((-52, 40, "3f9a5f"), (-44, 27, "5fbf6f"), (50, 34, "3f9a5f"), (42, 22, "5fbf6f")):
        weed = s.line([(cx + x + 4 * math.sin(i * 0.9), cy + 58 - high * i / 8) for i in range(9)], 5.5)
        s.put(grow(weed, 1) & glass, "1f5a48"); s.put(weed & glass, col)
    star = [(cx + 20 + (8 if i % 2 == 0 else 3.6) * math.sin(math.tau * i / 10), cy + 61 - (8 if i % 2 == 0 else 3.6) * math.cos(math.tau * i / 10)) for i in range(10)]
    s.put(grow(s.poly(star), 1) & glass, "8f3a2a"); s.put(s.poly(star) & glass, "ff7f5c")
    for x, y, q in ((-26, -34, 5), (-37, -46, 3.4), (-20, -52, 2.6), (46, -30, 4), (53, -42, 2.6), (28, -50, 3)):
        s.put(s.disc(cx + x, cy + y, q) & glass, "e2fbf6"); s.put(s.disc(cx + x + 0.8, cy + y + 0.8, q - 1.4) & glass, "8fd9dc")
    cute_fish(s, cx + 14, cy + 6, glass)
    # L'hameçon, appâté d'une carotte.
    hx = cx - 47
    s.put(grow(s.line([(hx, cy - 74), (hx, cy - 8)], 2), 1) & glass, "3a5a6e"); s.put(s.line([(hx, cy - 74), (hx, cy - 8)], 2) & glass, "fffdf6")
    hook = s.line([(hx, cy - 8), (hx, cy + 10)] + arc(hx + 7, cy + 10, 7, 8, 180, 0) + [(hx + 14, cy + 5)], 3.4)
    s.put(grow(hook, 2) & glass, "2a3a4a"); s.put(hook & glass, "dfe6ee"); s.put(hook & (s.xs < hx) & glass, "ffffff")
    root = s.poly([(hx - 7, cy + 3), (hx + 6, cy + 3), (hx + 3, cy + 20), (hx - 1, cy + 29), (hx - 4, cy + 20)])
    leaf = s.line([(hx - 1, cy + 3), (hx - 7, cy - 7)], 4) | s.line([(hx, cy + 3), (hx + 5, cy - 8)], 4) | s.line([(hx, cy + 3), (hx - 1, cy - 11)], 4)
    s.put(grow(root | leaf, 2, True) & glass, "4a2414"); s.put(leaf & glass, "6fbf4f"); s.put(root & glass, "ff8f35")
    s.put(root & (s.xs < hx - 3) & glass, "ffb767"); s.put(root & np.isin(s.ys - int(cy), (8, 9, 15, 21)) & (s.xs > hx - 1) & glass, "d9651f")
    # Reflet du hublot.
    shine = glass & s.disc(cx - 22, cy - 22, 60) & ~s.disc(cx - 16, cy - 15, 62)
    s.c[shine] = s.c[shine] * 0.35 + 255 * 0.65
    # Étiquette collée.
    s.put(s.box(64, 268, 142, 27, 3), INK); s.put(s.box(66, 270, 138, 23, 2), "f7ecd0"); s.shade(s.box(66, 290, 138, 3), 0.86)
    s.text("Carnet de voyage", 135, 280, 17, "5a3420", most=118)
    tape(s, 54, 264, 20, 12); tape(s, 196, 264, 20, 12)
    return s.save("fishodex_couverture")


def palm(s, x, y, high, lean, clip):
    trunk = [(x + lean * (i / 8) ** 2, y - high * i / 8) for i in range(9)]
    m = np.zeros((s.h, s.w), bool)
    for i, (a, b) in enumerate(zip(trunk, trunk[1:])):
        m |= s.line([a, b], 9 - i * 0.5)
    s.put(grow(m, 2) & clip, INK); s.put(m & clip, "a9703c"); s.put(m & (s.ys % 7 < 2) & clip, "7d4c28")
    tx, ty = trunk[-1]
    leaves = np.zeros_like(m)
    for a, r in ((200, 34), (232, 30), (275, 24), (318, 31), (348, 35), (165, 26), (22, 27)):
        ex, ey = tx + r * math.cos(math.radians(a)), ty + r * 0.75 * math.sin(math.radians(a)) + 9
        mx, my = tx + r * 0.55 * math.cos(math.radians(a)), ty + r * 0.8 * math.sin(math.radians(a)) - 3
        leaves |= s.line([(tx, ty), (mx, my)], 7) | s.line([(mx, my), (ex, ey)], 5)
    s.put(grow(leaves, 2) & clip, INK); s.put(leaves & clip, "4fa85a")
    s.put(leaves & ~np.roll(leaves, 2, 0) & clip, "9be07a"); s.put(leaves & ~np.roll(leaves, -2, 0) & clip, "2f7a4f")
    for dx, dy in ((-4, 4), (4, 5), (0, 8)):
        s.put(s.disc(tx + dx, ty + dy, 4.6) & clip, INK); s.put(s.disc(tx + dx, ty + dy, 3.2) & clip, "8a5230"); s.put(s.disc(tx + dx - 1, ty + dy - 1, 1.2) & clip, "d9a066")


def fishodex_promise():
    """Page de garde : une affiche de vacances, trop belle pour être honnête."""
    s = parchment(11)
    x0, y0, w, h = 15, 17, 210, 222
    s.shade(s.box(x0 + 3, y0 + 4, w, h), 0.80)
    s.put(s.box(x0, y0, w, h), INK); s.put(s.box(x0 + 2, y0 + 2, w - 4, h - 4), "fff3cf")
    pic = s.box(x0 + 7, y0 + 7, w - 14, h - 14)
    s.put(s.box(x0 + 6, y0 + 6, w - 12, h - 12), INK)
    sea = 152
    s.bands(pic, (s.ys - y0) / (sea - y0), ["2f7f9f", "46a6b4", "7fcfc0", "ffe39a", "ffc46b", "ff9f66"])
    ang = np.degrees(np.arctan2(sea - s.ys, s.xs - 120.0))
    rays = pic & (s.ys < sea) & (ang % 20 < 9)
    s.c[rays] = s.c[rays] * 0.72 + rgb("fff6c8") * 0.28
    s.put(s.disc(120, sea, 47) & pic, "ffe9a0"); s.put(s.disc(120, sea, 41) & pic, "ffcf4a"); s.put(s.disc(120, sea, 41) & (s.ys > sea - 14) & pic, "ffb23c")
    water = pic & (s.ys >= sea)
    s.bands(water, (s.ys - sea) / 46.0, ["6fd0cf", "49b3c4", "3896b4"])
    s.put(water & (np.abs(s.xs - 120) < 30 - (s.ys - sea) * 0.5) & (s.ys % 5 < 2), "ffe9a0")
    s.put(water & (s.ys % 7 == 3) & ((s.xs + s.ys * 5) % 34 < 11), "c8f3ea")
    # Nuages et mouettes.
    for cx, cy in ((44, 112), (200, 108)):
        cloud = s.disc(cx, cy, 15, 6) | s.disc(cx - 7, cy - 5, 8, 6) | s.disc(cx + 5, cy - 7, 9, 8)
        s.put(cloud & pic, "fffaf0"); s.put(cloud & (s.ys > cy + 1) & pic, "f6d9b8")
    for cx, cy in ((70, 118), (82, 126), (172, 122)):
        s.put((s.line([(cx - 6, cy - 3), (cx, cy), (cx + 6, cy - 3)], 1.8)) & pic, "3a5a6e")
    sand = pic & (s.ys > 186 + 5 * np.sin((s.xs - 30) * 0.028))
    foam = pic & (s.ys > 182 + 5 * np.sin((s.xs - 30) * 0.028)) & ~sand
    s.put(foam, "fffdf6"); s.put(sand, "f6d88f"); s.put(sand & (s.blobs(4, 6) > 0.74), "e2bb6c"); s.put(sand & (s.ys > 222), "eac77a")
    palm(s, 40, 214, 84, 13, pic); palm(s, 206, 216, 70, -15, pic)
    # Le FishoBus en personne, et le panneau du bout du monde.
    s.put(s.disc(118, 224, 56, 5) & pic, "d3a95c")
    s.paste(sprite("textures/fish/fishobus.png"), 60, 176)
    s.rect(177, 180, 6, 46, INK); s.rect(179, 180, 2, 45, "a9703c")
    s.put(s.box(151, 166, 61, 18, 2), INK); s.put(s.box(153, 168, 57, 14, 1), "c98a4f"); s.shade(s.box(153, 179, 57, 3), 0.82)
    s.text("Terminus", 181, 174, 13, "fff6dc", most=50)
    s.title("LE PARADIS", 120, 45, 20, 13, 7, ["ffffff", "fff3c0", "ffe07a", "ffc93c", "b4441f"], gap=3, deep=3)
    s.text("vous attend", 120, 73, 22, "fffdf0", rim=INK)
    s.text("au Terminus !", 120, 93, 22, "fffdf0", rim=INK)
    for x, y in ((8, 11), (206, 11), (8, 230), (206, 230)):
        tape(s, x, y, 26, 14)
    s.text("Carnet complet", 116, 256, 19, VIOLET, most=180)
    s.text("= un aller simple !", 116, 275, 19, VIOLET, most=180)
    s.text("(retour non prévu)", 116, 293, 13, "a5895a")
    return s.save("fishodex_promesse")


def stamp(s, x, y, w, h, back, px, name, cancel=False):
    """Timbre dentelé, un vrai poisson du jeu dessus."""
    paper = s.box(x, y, w, h)
    for i in range(0, w, 7):
        paper &= ~s.disc(x + i + 3.5, y, 2.2) & ~s.disc(x + i + 3.5, y + h, 2.2)
    for i in range(0, h, 7):
        paper &= ~s.disc(x, y + i + 3.5, 2.2) & ~s.disc(x + w, y + i + 3.5, 2.2)
    s.shade(np.roll(np.roll(paper, 3, 0), 2, 1) & ~paper, 0.78)
    s.put(paper, "fffaf0")
    pic = s.box(x + 6, y + 6, w - 12, h - 24)
    s.put(pic, back[0]); s.put(pic & (s.ys > y + 6 + (h - 24) * 0.62 + 2 * np.sin(s.xs * 0.35)), back[1])
    s.put(pic & (((s.xs - x) + (s.ys - y) * 2) % 23 < 2) & (s.ys < y + 26), back[2])
    ph, pw = px.shape[:2]
    s.paste(px, x + w // 2 - pw // 2, y + 6 + (h - 24) // 2 - ph // 2)
    s.text(name, x + w / 2, y + h - 11, 13, "4a3a34")
    if cancel:
        cx, cy = x + w - 14, y + 14
        ring = (s.disc(cx, cy, 15) & ~s.disc(cx, cy, 13)) | (s.disc(cx, cy, 9.5) & ~s.disc(cx, cy, 8.3))
        for k in range(3):
            ring |= (np.abs(s.ys - (cy - 6 + k * 6) - 1.5 * np.sin((s.xs - cx) * 0.45)) < 1) & (s.xs > cx - 44) & (s.xs < cx - 15)
        s.c[ring] = s.c[ring] * 0.35 + rgb(VIOLET) * 0.65


def fishodex_page():
    s = parchment(23)
    s.title("POISSONS", 129, 27, 15, 10, 5, ["8fe0c4", "5fbfa6", "3e9a8a", "3e7f77", "1f4a47"], gap=3, deep=2)
    fish = [("poisson_clown", "Clown", ("bfe9e2", "8fd2d0", "e6faf5")), ("crabe", "Crabe", ("ffe0a6", "f2c277", "fff2cf")), ("sardine", "Sardine", ("cfe0f6", "a5c3e8", "eaf3ff")),
            ("baby_shark", "???", None), ("koi_magma", "???", None), ("poisson_radioactif", "???", None)]
    for i, (name, label, back) in enumerate(fish):
        x, y = 27 + (i % 2) * 104, 50 + (i // 2) * 84
        px = sprite("textures/fish/%s.png" % name)
        if back:
            stamp(s, x, y, 98, 78, back, px, label, i == 0)
            continue
        # Place vide : une ombre, et tout reste à pêcher.
        rim = s.box(x + 2, y + 2, 94, 74, 3) & ~s.box(x + 4, y + 4, 90, 70, 3)
        s.put(rim & ((s.xs + s.ys) % 9 < 5), "b8965a")
        if px.shape[1] > 88 or px.shape[0] > 54:
            px = px[::2, ::2]
        ph, pw = px.shape[:2]
        s.paste(px, x + 49 - pw // 2, y + 31 - ph // 2, "d2b67c")
        s.text("???", x + 49, y + 66, 14, "a5895a")
    ring = sprite("ui/carnet/coffee.png")[::3, ::3]
    m = np.zeros((PH, PW), bool); h, w = ring.shape[:2]
    m[268:268 + h, 196:196 + w][ring[:PH - 268, :PW - 196, 3] > 0.3] = True
    s.shade(m, 0.88)
    return s.save("fishodex_page")


# --- Lapinodex ------------------------------------------------------------------------------------------

def lapinodex_cover():
    s = Sheet()
    leather(s, ["1f1238", "3a2163", "4a2a78", "57348c", "8a62c0"], "quilt")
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
    s.paste(sprite("ui/peche/lapin_peur.png"), cx - 33, cy - 38)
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


BROOD = [("pruneau", "Pruneau", "ui/peche/lapin_calme.png"), ("civet", "Civet", "ui/portraits/civet.png"), ("terrine", "Terrine", "ui/portraits/terrine.png"), ("moutarde", "Moutarde", "ui/portraits/moutarde.png")]
SPOTS = [(20, 46), (128, 46), (20, 178), (128, 178)]


def lapinodex_next():
    s = parchment(47)
    s.text("À venir", 128, 21, 25, VIOLET)
    s.put(s.line([(92, 36), (128, 38), (166, 35)], 2.4), "c4322e")
    for (who, name, path), (x, y), back in zip(BROOD, SPOTS, (("f6c9b8", "e5a796", "c98476"), ("ffe3a0", "eec674", "cfa04e"), ("f8d3dc", "e6afbd", "c98a9c"), ("c9e4c0", "a3caa0", "7aa87e"))):
        photo(s, x, y, sprite(path), name, back)
        tape(s, x + 34, y - 6, 28, 12)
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


def book(name, hide, dark, cover, promise, page, ribbon, rings, extra=None):
    D, T, M = 0.125, 0.040, 0.030
    e = W / 2
    back = [board(W, H, T, (0, -D / 2 - T / 2, 0), hide)]
    for i in range(7):
        y = -D / 2 + 0.009 + (D - 0.018) * i / 6
        back.append(board(W - 2 * M + (0.006 if i % 2 else 0), H - 2 * M + (0.006 if i % 2 else 0), D / 7, (0.004, y, M), "f3e7c6" if i % 2 else "cdb27a", 0.035, 0.002))
    back.append(sheet((W - 2 * M, H - 2 * M), (0.004, D / 2 + 0.0015, M), page))
    for sz, z in ((1, 0), (-1, H)):
        corner(back, -e - 0.004, z - 0.004 * sz, 1, sz, -D / 2 - T / 2)
    # Marque-page qui dépasse en bas.
    back.append(patch(lambda u, v: Vector((-0.02 + 0.05 * u + 0.012 * math.sin(v * 5), 0.01 + 0.17 * v, 0.032 - 0.028 * min(1, v * 2.2) + 0.008 * math.sin(v * 9))), ribbon, 2, 12))
    if rings:
        for i in range(8):
            z = 0.075 + (H - 0.15) * i / 7
            back.append(tube([(e - 0.040 + 0.072 * math.cos(a), 0.012 + 0.098 * math.sin(a), z) for a in [-2.75 + 5.5 * k / 16 for k in range(17)]], 0.0135, "dfe3ea", sides=8))
    else:
        # Dos rond à nerfs dorés.
        back.append(tube([(e - 0.012, 0.0, 0.006), (e - 0.012, 0.0, H - 0.006)], 0.074, dark, sides=22))
        for z in (0.10, 0.27, H / 2, H - 0.27, H - 0.10):
            back.append(tube([(e - 0.012, 0.0, z - 0.013), (e - 0.012, 0.0, z + 0.013)], 0.081, GOLD, sides=22))
    front = [board(W, H, T, (0, D / 2 + T / 2 + 0.004, 0), hide)]
    y = D / 2 + T + 0.004
    front.append(sheet((W - 0.020, H - 0.020), (0, y + 0.0012, 0.010), cover))
    front.append(sheet((W - 2 * M, H - 2 * M), (0.004, D / 2 + 0.0028, M), promise, -1))
    for sz, z in ((1, 0), (-1, H)):
        corner(front, -e - 0.004, z - 0.004 * sz, 1, sz, y - 0.004)
    # Le cadre du hublot, en relief sur le dessin.
    px = (W - 0.020) / PW
    at = Vector((W / 2 - 0.010 - 133 * px, y + 0.004, 0.010 + (PH - (164 if rings else 168)) * (H - 0.020) / PH))
    front.append(tube([at + Vector((0.2205 * math.cos(a), 0, 0.2215 * math.sin(a))) for a in [math.tau * i / 44 for i in range(45)]], 0.0145, GOLD, sides=8))
    group("Livre", back)
    group("Couverture", front, (e - 0.012, D / 2 + 0.002, 0))
    if extra:
        extra(D, e, M)
    export(name + ".glb")


def carrot_pencil(D, e, M):
    """Le crayon-carotte, glissé dans sa boucle de cuir."""
    x, y = -e - 0.030, -0.030
    p = [tube([(x, y, 0.72), (x, y, 0.62), (x, y, 0.30)], [0.026, 0.036, 0.022], "ff8f35", sides=12), tube([(x, y, 0.30), (x, y, 0.255)], [0.022, 0.009], "f3d9a0", sides=12), tube([(x, y, 0.258), (x, y, 0.232)], [0.009, 0.002], INK, sides=8)]
    for k, h in ((-1, 0.10), (0, 0.15), (1, 0.11)):
        p.append(tube(curve((x, y, 0.715), (x + 0.02 * k, y, 0.715 + h * 0.6), (x + 0.055 * k, y + 0.01, 0.715 + h), 6), [0.010, 0.016, 0.019, 0.017, 0.012, 0.002], "6fbf4f", sides=8))
    for z in (0.66, 0.58, 0.50, 0.42):
        p.append(tube([(x + 0.034 * math.cos(a), y + 0.034 * math.sin(a), z) for a in (0.6, 1.1, 1.6, 2.1)], 0.0035, "d9651f", sides=5))
    p.append(tube([(x, y, 0.445), (x, y, 0.500)], 0.040, "7c4c2b", sides=14))
    group("Crayon", p, (x, y, 0.47))


def quill(D, e, M):
    """La plume du Don, et les croix qui attendent sur la page « À venir »."""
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
    for i, ((who, _, _), (sx, sy)) in enumerate(zip(BROOD, SPOTS)):
        im = cross(seed=5 + i).save("barre_" + who)
        cx, cy = sx + 48, sy + 50
        size = 92 * k
        at = (0.004 + (W - 2 * M) / 2 - cx * k, D / 2 + 0.0040, M + (PH - cy) * (H - 2 * M) / PH - size / 2)
        o = sheet((size, size), at, im, 1, True)
        group("Barre_" + who, [o], at)


def fishodex():
    reset()
    book("fishodex", "7c4c2b", "4d3020", fishodex_cover(), fishodex_promise(), fishodex_page(), "d8483f", True, carrot_pencil)


def lapinodex():
    reset()
    book("lapinodex", "4a2a78", "2c1a49", lapinodex_cover(), lapinodex_done(), lapinodex_next(), "ffc93c", False, quill)


# --- Le tableau des parents --------------------------------------------------------------------------------------

def tableau():
    reset()
    s = Sheet(196, 172)
    everywhere = np.ones((s.h, s.w), bool)
    s.bands(everywhere, 1.05 - np.hypot((s.xs - 98) / 150, (s.ys - 70) / 130), ["7a4a3a", "a5664a", "c98a5c", "e5b27a", "f3cf98"])
    s.put((s.blobs(5, 3) > 0.74) & (s.blobs(9, 8) > 0.5), "d9a06a")
    def bust(cx, fur, light, dark):
        m = s.disc(cx, 158, 37, 74) & (s.ys > 80)
        s.put(grow(m, 2), "43282f"); s.put(m, fur); s.put(s.disc(cx, 158, 21, 60) & m, light); s.put(m & (s.xs > cx + 27), dark)
    bust(58, "a9744c", "fbf3e4", "8a5a38"); bust(139, "fbe7b8", "fffdf6", "e6cd94")
    # Cravate et perles.
    tie = s.poly([(54, 100), (62, 100), (66, 122), (58, 131), (50, 122)])
    s.put(grow(tie, 1), "43282f"); s.put(tie, "4f78bf"); s.put(tie & ((s.xs + s.ys) % 9 < 3), "8fb0e6")
    for k in range(9):
        a = math.pi * (0.12 + 0.76 * k / 8)
        x, y = 139 + 24 * math.cos(a), 97 + 13 * math.sin(a)
        s.put(s.disc(x, y, 3.6), "43282f"); s.put(s.disc(x, y, 2.6), "fffaf0")
    s.paste(sprite("ui/portraits/papa.png"), 22, 8); s.paste(sprite("ui/portraits/maman.png"), 104, 10)
    # Le panier et la portée.
    cx, cy = 98, 158
    for i, fur in enumerate(("fffdf6", "8a5638", "8798b8", "e6b23c")):
        x = cx - 39 + 26 * i
        y = cy - 15 - (3 if i in (1, 2) else 0)
        ears = s.line([(x - 5, y - 6), (x - 7, y - 19)], 6) | s.line([(x + 5, y - 6), (x + 7, y - 19)], 6)
        head = s.disc(x, y, 13, 11)
        s.put(grow(ears | head, 2, True), "43282f"); s.put(ears | head, fur)
        s.put(s.line([(x - 5.4, y - 8), (x - 7, y - 18)], 2) | s.line([(x + 5.4, y - 8), (x + 7, y - 18)], 2), "f0a9a0")
        for q in (-5, 5):
            s.put(s.line([(x + q - 2.6, y + 1.6), (x + q, y - 0.8), (x + q + 2.6, y + 1.6)], 1.8), "3b3336")
        s.put(s.disc(x, y + 4, 1.6, 1.2), "e58a8a"); s.put(s.disc(x - 9, y + 4, 2, 1.4) | s.disc(x + 9, y + 4, 2, 1.4), "f3a9a4")
    basket = s.disc(cx, cy - 4, 56, 24) & (s.ys > cy - 6)
    s.put(grow(basket, 2), "43282f"); s.put(basket, "c98a4f")
    s.put(basket & ((s.xs // 7 + s.ys // 5) % 2 == 0), "a96c38"); s.put(basket & (s.ys < cy - 1), "e3ac6c")
    art = s.save("tableau_parents")
    k = 0.0062
    w, h = s.w * k, s.h * k
    parts = [slab((w + 0.05, 0.03, h + 0.05), (0, 0, 0.09 + h / 2), "5f3b2c"), sheet((w, h), (0, 0.022, 0.09), art)]
    # Cadre de rondins, comme celui de la minicarte, noué aux coins.
    x, z0, z1 = w / 2 + 0.035, 0.055, 0.125 + h
    for a, b in (((-x - 0.09, z0), (x + 0.09, z0)), ((-x - 0.09, z1), (x + 0.09, z1)), ((-x, z0 - 0.09), (-x, z1 + 0.09)), ((x, z0 - 0.09), (x, z1 + 0.09))):
        flat = a[1] == b[1]
        n = 7
        line = [(a[0] + (b[0] - a[0]) * i / n, 0.030 + (0.018 if flat else 0), a[1] + (b[1] - a[1]) * i / n) for i in range(n + 1)]
        parts.append(tube(line, [0.050, 0.054, 0.051, 0.055, 0.052, 0.054, 0.051, 0.050], "a86a45" if flat else "96593a", sides=9))
        for e_, f in ((line[0], line[1]), (line[-1], line[-2])):
            way = (Vector(e_) - Vector(f)).normalized()
            parts.append(tube([Vector(e_) - way * 0.002, Vector(e_) + way * 0.006], [0.042, 0.038], "e9bd82", sides=9))
    for sx in (-1, 1):
        for z in (z0, z1):
            for q in (-0.028, 0.0, 0.028):
                parts.append(tube([(sx * x - 0.055, 0.060 + 0.0, z - 0.055 + q), (sx * x, 0.112, z + q), (sx * x + 0.055, 0.060, z + 0.055 + q)], 0.013, "f0d9a0", sides=6))
    # Cordon et clou.
    top = z1 + 0.26
    parts += [tube([(-x * 0.55, 0.02, z1 + 0.04), (0, 0.0, top), (x * 0.55, 0.02, z1 + 0.04)], 0.012, "f0d9a0", sides=6), ball((0, 0.01, top), (0.032, 0.032, 0.032), GOLD)]
    group("Tableau", parts)
    export("tableau_parents.glb")


MADE = {"fishodex": fishodex, "lapinodex": lapinodex, "tableau": tableau}
if __name__ == "__main__":
    asked = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for what in asked or MADE:
        MADE[what]()
