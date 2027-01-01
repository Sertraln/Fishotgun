"""Les plantes du village, en matières peintes (batir.py) : cinq arbres à feuilles qui vont avec les sapins, deux buissons, des
rochers moussus, une souche, et ce qui pousse au ras du sol. tools/bake_semis.gd les sème par coins de pays (Pays.CORNERS).
À relancer depuis godot/ si un modèle change :
blender --background --python tools/verger.py [-- arbres buissons sol eau]"""
import bmesh, math, os, random, sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from batir import *
from miel import cru, feuille, feuille_art, tige_art
from fleurs import brin, tiges
from scarabourg import roche


# --- Matières ---------------------------------------------------------------------------------------

def houppe_art(name, base, dark, light, w=96, h=64, seed=1, dots=()):
    """Du feuillage au feutre : des rangs de feuilles qui se recouvrent, sombres au bord, claires au bout. dots : des fleurs."""
    a = zone(name, w, h, base)
    dice = random.Random(seed)
    step = 12
    for row in range(int(h / 6) + 2):
        for col in range(int(w / step) + 2):
            x, y = (col + 0.5 * (row % 2)) * step + dice.uniform(-1.6, 1.6), row * 6 + dice.uniform(-1, 1)
            d = np.hypot((a.x - x) / 6.5, (a.y - y) / 6.0)
            low = a.y > y
            tone = dice.choice((base, base, mix(base, light, 0.35), mix(base, dark, 0.30)))
            a.put((d < 1) & low, mix(base, dark, 0.85))
            a.put((d < 0.80) & low, tone)
            if dice.random() < 0.55:
                a.put((d < 0.72) & (d > 0.42) & low & (a.x < x), mix(base, light, 0.75))
    # Le haut prend le soleil, le bas reste à l'ombre.
    a.put((a.y < h * 0.16) & ((a.x + a.y) % 5 < 2), light)
    a.put((a.y > h * 0.86) & ((a.x + a.y) % 3 < 2), mix(base, dark, 0.8))
    for i, color in enumerate(dots):
        for _ in range(w * h // 340):
            x, y = dice.randrange(3, w - 3), dice.randrange(3, h - 3)
            a.put(np.abs(a.x - x) + np.abs(a.y - y) < 2.4, color)
            a.put((a.x == x) & (a.y == y), "fff6c8")
    return a


def bouleau_art(name="ecorce"):
    a = zone(name, 64, 40, "f2ead8")
    dice = random.Random(9)
    for i in range(20):
        x, y, l = dice.randrange(64), dice.randrange(40), dice.randint(4, 12)
        a.put((np.abs(a.x - x) < dice.choice((0.9, 1.6))) & (a.y >= y) & (a.y < y + l), dice.choice(("4a3a3c", "6f5c5a", "cdbfae")))
    a.put(a.y > 33, "d8cbb8")
    return a


# --- Formes -----------------------------------------------------------------------------------------

def houppe(parts, at, r, high, art="houppe", teeth=11, seed=0, squash=1.0, low=0.34):
    """Une boule de feuillage dont le bas s'effrange en pointes, comme les jupes des sapins."""
    n = teeth * 2
    dice = random.Random(seed)
    turn = dice.random() * TAU
    bump = [1 + dice.uniform(-0.07, 0.07) for _ in range(n)]
    rings = []
    for q, z in ((0.0, 1.0), (0.42, 0.93), (0.76, 0.70), (0.97, 0.36), (1.0, 0.06)):
        rings.append([V(at) + V((q * r * bump[i] * math.sin(TAU * i / n + turn), q * r * bump[i] * squash * math.cos(TAU * i / n + turn), z * high)) for i in range(n)])
    # Une pointe sur deux descend et s'écarte.
    rings.append([V(at) + V(((1.05 if i % 2 else 0.86) * r * bump[i] * math.sin(TAU * i / n + turn), (1.05 if i % 2 else 0.86) * r * bump[i] * squash * math.cos(TAU * i / n + turn), (-low if i % 2 else -low * 0.30) * high)) for i in range(n)])
    rings.append([V(at) + V((0.55 * r * math.sin(TAU * i / n + turn), 0.55 * r * squash * math.cos(TAU * i / n + turn), -0.10 * high)) for i in range(n)])
    rings.append([V(at) + V((0, 0, -0.02 * high))] * n)
    bm = bmesh.new()
    layer = bm.loops.layers.uv.new("UVMap")
    rows = [[bm.verts.new(ring[0])] * n if (ring[0] - ring[n // 2]).length < 1e-6 else [bm.verts.new(p) for p in ring] for ring in rings]
    vs = (0.0, 0.18, 0.42, 0.66, 0.84, 1.0, 1.0, 1.0)
    for j in range(len(rows) - 1):
        for i in range(n):
            q = (i + 1) % n
            corners = [(rows[j][i], (i / n * 2, vs[j])), (rows[j + 1][i], (i / n * 2, vs[j + 1])), (rows[j + 1][q], ((i + 1) / n * 2, vs[j + 1])), (rows[j][q], ((i + 1) / n * 2, vs[j]))]
            keep = [c for k_, c in enumerate(corners) if c[0] is not corners[k_ - 1][0]]
            if len(keep) > 2:
                keep.reverse()
                f = bm.faces.new([c[0] for c in keep])
                for l, c in zip(f.loops, keep):
                    # L'image va et vient autour de la boule : pas de raccord.
                    u = c[1][0]
                    l[layer].uv = k.A.uv(art if j < 5 else "dessous", 1 - abs(u - 1), c[1][1])
    parts.append(cru(bm))


def tronc(parts, points, sizes, art="ecorce", sides=8, roots=5, seed=0):
    line = smooth(points, 3)
    parts.append(pipe(line, sizes, art, sides=sides, repeat=2))
    for i in range(roots):
        a = TAU * i / roots + seed
        out = V((math.sin(a), math.cos(a), 0))
        r = sizes[0]
        parts.append(pipe(smooth([out * r * 0.3 + V((0, 0, r * 1.5)), out * r * 1.0 + V((0, 0, r * 0.45)), out * r * 1.9 + V((0, 0, -0.10))], 2), [r * 0.55, r * 0.42, r * 0.16], art, sides=5))
    return line


def dessous(color):
    zone("dessous", 8, 8, color)


# --- Les arbres -------------------------------------------------------------------------------------

def chene():
    """Large et rond : l'arbre des prairies."""
    debut("arbre_chene")
    ecorce("ecorce", "7a4a34", "4e2c2a", 64, 40)
    houppe_art("houppe", "4c9a45", "236b3a", "9bd35a")
    dessous("24603a")
    parts = []
    line = tronc(parts, [(0, 0, -0.2), (0.05, 0, 0.9), (-0.06, 0.03, 1.9), (0, 0, 2.7)], [0.42, 0.33, 0.30, 0.26])
    for to in ((1.35, 0.2, 3.0), (-1.30, -0.35, 2.95), (0.1, 1.2, 3.1)):
        parts.append(pipe(smooth([(0, 0, 1.75), (to[0] * 0.5, to[1] * 0.5, 2.35), to], 3), [0.20, 0.16, 0.10], "ecorce", sides=6))
    for i, (at, r, h) in enumerate((((1.35, 0.15, 3.0), 1.35, 1.25), ((-1.35, -0.35, 2.95), 1.40, 1.25), ((0.05, 1.30, 3.15), 1.30, 1.20), ((0.20, -1.25, 3.20), 1.30, 1.20), ((0.0, 0.0, 3.95), 1.70, 1.55))):
        houppe(parts, at, r, h, seed=i)
    fin("arbre_chene", [group("Arbre", parts)], 0.9, 0.42)


def bouleau():
    """Mince et clair, l'écorce blanche : les bois de l'ouest."""
    debut("arbre_bouleau")
    bouleau_art()
    houppe_art("houppe", "86bf4a", "4a8a3c", "d3e87a", seed=4)
    dessous("4a8038")
    parts = []
    tronc(parts, [(0, 0, -0.2), (0.10, 0.02, 1.6), (0.02, -0.04, 3.4), (0.10, 0, 5.0)], [0.24, 0.19, 0.15, 0.08], sides=7, roots=4)
    for to in ((0.85, 0.2, 3.1), (-0.75, -0.25, 3.7)):
        parts.append(pipe(smooth([(0.06, 0, to[2] - 0.9), (to[0] * 0.55, to[1] * 0.5, to[2] - 0.35), to], 3), [0.085, 0.07, 0.04], "ecorce", sides=5))
    for i, (at, r, h) in enumerate((((0.75, 0.20, 3.05), 0.92, 0.95), ((-0.70, -0.22, 3.60), 0.95, 1.0), ((0.25, -0.15, 4.40), 1.10, 1.15), ((0.05, 0.10, 5.30), 0.78, 1.05))):
        houppe(parts, at, r, h, teeth=9, seed=i + 5, low=0.42)
    fin("arbre_bouleau", [group("Arbre", parts)], 0.7, 0.40)


def cerisier():
    """Tout rose, ses pétales tombés au pied : un seul par endroit, pour qu'on aille le voir."""
    debut("arbre_cerisier")
    ecorce("ecorce", "6e4640", "47292e", 64, 40, 5)
    houppe_art("houppe", "f3a3bf", "c9648f", "ffe1ea", seed=7, dots=("fff4f6",))
    dessous("b9587f")
    zone("petale", 8, 8, "ffc4d6")
    parts = []
    tronc(parts, [(0, 0, -0.2), (0.22, 0.05, 0.8), (-0.12, -0.05, 1.7), (0.10, 0, 2.4)], [0.36, 0.27, 0.24, 0.20], seed=0.6)
    for to in ((1.45, 0.3, 2.75), (-1.45, 0.25, 2.55), (0.15, -1.25, 2.85)):
        parts.append(pipe(smooth([(-0.02, 0, 1.55), (to[0] * 0.5, to[1] * 0.5, 2.0), to], 3), [0.17, 0.13, 0.08], "ecorce", sides=6))
    for i, (at, r, h) in enumerate((((1.50, 0.35, 2.70), 1.25, 1.05), ((-1.50, 0.25, 2.55), 1.30, 1.05), ((0.10, -1.30, 2.85), 1.25, 1.05), ((-0.10, 1.15, 3.00), 1.20, 1.05), ((0.05, 0.0, 3.55), 1.45, 1.25))):
        houppe(parts, at, r, h, seed=i + 11, low=0.30)
    dice = random.Random(3)
    for i in range(26):
        a, r = dice.random() * TAU, 0.8 + 1.9 * dice.random()
        x, y, q, t = r * math.sin(a), r * math.cos(a), 0.055 + 0.03 * dice.random(), dice.random() * TAU
        bm = bmesh.new()
        bm.faces.new([bm.verts.new((x + q * math.cos(t + b_), y + q * math.sin(t + b_), 0.065)) for b_ in (0, 1.6, 3.1, 4.7)])
        parts.append(habille(cru(bm, True), "petale", i))
    fin("arbre_cerisier", [group("Arbre", parts)], 0.8, 0.36)


def pommier():
    """Petit et trapu, chargé de pommes : les jardins du hameau."""
    debut("arbre_pommier")
    ecorce("ecorce", "80533a", "523026", 64, 40, 6)
    houppe_art("houppe", "5fae4c", "2f7a3e", "b4de6a", seed=9)
    dessous("2c6a3a")
    a = zone("pomme", 24, 16, "e2453a")
    a.put(a.y < 4, "ff8a5c")
    a.put(a.y > 12, "a82a34")
    a.put((np.abs(a.x - 6) < 1.5) & (np.abs(a.y - 5) < 1.5), "ffe0c0")
    parts = []
    tronc(parts, [(0, 0, -0.2), (-0.08, 0, 0.7), (0.05, 0, 1.5)], [0.30, 0.24, 0.20], roots=4)
    heads = (((0.80, 0.10, 1.75), 1.05, 1.0), ((-0.80, 0.25, 1.70), 1.05, 1.0), ((0.0, -0.75, 1.85), 1.0, 0.95), ((0.0, 0.15, 2.45), 1.25, 1.15))
    for i, (at, r, h) in enumerate(heads):
        houppe(parts, at, r, h, seed=i + 21, teeth=10)
    # Posées sur le feuillage, à demi dedans : jamais au bout de rien.
    for i, (which, a, up) in enumerate(((0, 1.3, 0.30), (0, 2.3, 0.45), (0, 0.5, 0.55), (1, -1.2, 0.35), (1, -2.2, 0.50), (1, -0.4, 0.40), (2, 3.0, 0.40), (2, 2.4, 0.25), (3, 0.6, 0.35), (3, -0.8, 0.45), (3, 2.9, 0.50), (3, 1.8, 0.30))):
        at, r, h = heads[which]
        q = math.sqrt(max(0.0, 1 - up * up)) * r * 0.98
        p = V(at) + V((q * math.sin(a), q * math.cos(a), up * h))
        parts.append(boule(p, (0.13, 0.13, 0.12), "pomme", u=8, v=6))
    fin("arbre_pommier", [group("Arbre", parts)], 0.7, 0.40)


def saule():
    """Au bord de l'eau : de longs rideaux qui retombent."""
    debut("arbre_saule")
    ecorce("ecorce", "7c6146", "4c3a32", 64, 40, 7)
    houppe_art("houppe", "7db35a", "437f48", "cde58a", seed=13)
    dessous("3c6e40")
    a = zone("rideau", 96, 20, "79b058")
    # De toutes petites feuilles, en deux rangs : une grande palme lirait comme un bananier.
    side = np.abs(a.y - 9.5) / 9.5
    teeth = (a.x + side * 4) % 5
    a.put(teeth < 1.4, "568f4c")
    a.put((teeth > 3.4) & (a.y < 9), "9ccb68")
    a.put(a.x > 84, "a9d06c")
    parts = []
    tronc(parts, [(0, 0, -0.2), (0.30, 0, 1.0), (0.05, 0.05, 2.1), (0.25, 0, 3.0)], [0.44, 0.34, 0.30, 0.24], seed=0.3)
    for to in ((1.5, 0.35, 3.5), (-1.25, -0.3, 3.4), (0.2, 1.3, 3.5), (0.3, -1.35, 3.45)):
        parts.append(pipe(smooth([(0.12, 0, 2.2), (to[0] * 0.5, to[1] * 0.5, 3.0), to], 3), [0.20, 0.15, 0.09], "ecorce", sides=5))
    for i, (at, r, h) in enumerate((((1.35, 0.30, 3.35), 1.20, 0.95), ((-1.15, -0.30, 3.30), 1.25, 0.95), ((0.15, 1.20, 3.35), 1.15, 0.95), ((0.25, -1.25, 3.35), 1.15, 0.95), ((0.15, 0.0, 3.80), 1.55, 1.25))):
        houppe(parts, at, r, h, seed=i + 31, low=0.25)
    dice = random.Random(17)
    n = 40
    for i in range(n):
        a = TAU * i / n + dice.uniform(-0.06, 0.06)
        out = V((math.sin(a), math.cos(a), 0))
        r = (2.28 if i % 2 else 1.95) + dice.uniform(-0.10, 0.10)
        # Assez haut devant pour laisser passer un lapin.
        end = dice.uniform(0.75, 1.55)
        parts.append(brin([out * (r - 0.75) + V((0, 0, 3.75)), out * (r - 0.12) + V((0, 0, 3.45)), out * (r + 0.10) + V((0, 0, 2.7)), out * (r + 0.02) + V((0, 0, (2.7 + end) / 2)), out * (r - 0.10) + V((0, 0, end))], 0.17, "rideau", a))
    fin("arbre_saule", [group("Arbre", parts)], 0.8, 0.38)


# --- Buissons, rochers, souche --------------------------------------------------------------------------

def buissons():
    for name, tones, dots, seed in (("buisson_baies", ("3f8f4a", "1f5f3a", "8fcc58"), ("e2453a",), 41), ("buisson_rose", ("57a24a", "2c6e3c", "a6d862"), ("ff9fc0", "ffd9e6"), 43), ("buisson_bleu", ("4f9a52", "27653f", "9cd36a"), ("8fa6ff", "d9e0ff"), 45)):
        debut(name)
        houppe_art("houppe", *tones, seed=seed)
        dessous(tones[1])
        parts = []
        heads = (((0.0, 0.05, 0.22), 0.72, 0.72), ((0.58, -0.10, 0.16), 0.52, 0.50), ((-0.56, 0.02, 0.15), 0.55, 0.52))
        for i, (at, r, h) in enumerate(heads):
            houppe(parts, at, r, h, teeth=8, seed=seed + i, low=0.40)
        for i, d in enumerate(dots):
            zone("fleur%d" % i, 8, 8, d)
        zone("coeur", 8, 8, "ffe08a")
        dice = random.Random(seed)
        for i in range(15 if name == "buisson_baies" else 13):
            at, r, h = heads[(0, 0, 1, 2)[i % 4]]
            a, up = i * 2.4 + dice.uniform(-0.3, 0.3), dice.uniform(0.25, 0.92)
            q = math.sqrt(1 - up * up) * r
            p = V(at) + V((q * math.sin(a), q * math.cos(a), up * h))
            # Jamais une fleur au milieu de la boule d'à côté.
            if any((p - V(o[0])).length < min(o[1], o[2]) * 0.9 for o in heads if o[0] != at):
                continue
            if name == "buisson_baies":
                parts.append(boule(p, (0.060, 0.060, 0.060), "fleur0", u=6, v=5))
                continue
            way = (p - V(at) + V((0, 0, 0.15))).normalized()
            turn = way.to_track_quat("Z", "Y").to_matrix()
            bm = bmesh.new()
            hub = bm.verts.new(p + way * 0.05)
            rim = [bm.verts.new(p + turn @ V((math.cos(TAU * j / 10) * (0.15 if j % 2 else 0.085), math.sin(TAU * j / 10) * (0.15 if j % 2 else 0.085), 0.045 if j % 2 else 0.02))) for j in range(10)]
            for j in range(10):
                bm.faces.new((hub, rim[j], rim[(j + 1) % 10]))
            parts.append(habille(cru(bm, True), "fleur%d" % (i % len(dots)), i))
            parts.append(boule(p + way * 0.055, (0.040, 0.040, 0.034), "coeur", u=6, v=4))
        fin(name, [group("Buisson", parts)], 0.5, 0.40)


def caillou(at, size, seed, name="pierre", top=None, turn=0.0):
    o = s.obj(roche(1.0, seed), "ffffff", True)
    o.data.transform(Matrix.Translation(V(at)) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Diagonal((*size, 1)))
    return habille(o, name, seed, top=top)


def rochers():
    for name in ("rocher_mousse", "galets_pre"):
        debut(name)
        pierre("pierre", "a7a2aa", "817c88", "c9c4ca", 64, 64, 3)
        pierre("pierre_b", "b0a69e", "8b817b", "d0c7bd", 48, 48, 5)
        a = pierre("mousse", "6da84a", "47803c", "a3d062", 48, 48, 8)
        if name == "rocher_mousse":
            parts = [caillou((0, 0, 0.36), (0.88, 0.70, 0.68), 2, top="mousse", turn=0.4), caillou((0.80, 0.42, 0.15), (0.40, 0.34, 0.32), 5, "pierre_b", "mousse", 1.1), caillou((-0.72, 0.50, 0.08), (0.28, 0.24, 0.20), 8)]
        else:
            parts = [caillou((0, 0, 0.05), (0.26, 0.21, 0.15), 3), caillou((0.36, 0.14, 0.03), (0.15, 0.13, 0.10), 6, "pierre_b"), caillou((-0.20, 0.28, 0.02), (0.11, 0.10, 0.07), 9)]
        fin(name, [group("Semis", parts)], 0.4, 0.38)


def souche():
    """Un tronc couché, moussu, trois champignons à son bout."""
    debut("tronc_mousse")
    ecorce("ecorce", "7a5038", "4e2f2a", 72, 40, 8)
    rondin("rondin", "7a5038", "e2b676", "b4824a", 24)
    pierre("mousse", "6da84a", "47803c", "a3d062", 48, 48, 8)
    a = zone("chapeau", 32, 16, "e8553f")
    for x, y in ((4, 5), (13, 9), (22, 5), (29, 10)):
        a.put(np.hypot(a.x - x, a.y - y) < 2.1, "fff4e4")
    a.put(a.y > 13, "b23a34")
    zone("pied", 8, 8, "f6e6cc")
    parts = buche((-1.15, 0.0, 0.30), (1.10, 0.10, 0.27), 0.33, "ecorce", "rondin", 9, 1)
    parts.append(pipe([(0.35, 0.06, 0.42), (0.52, 0.10, 0.86)], [0.10, 0.07], "ecorce", sides=6))
    # La mousse épouse le dessus du tronc.
    for x0, x1, a0, a1 in ((-0.80, -0.05, -0.9, 0.7), (0.62, 0.98, -0.6, 0.9)):
        bm = bmesh.new()
        rows = []
        for i in range(6):
            t = i / 5
            row = []
            for j in range(6):
                a = a0 + (a1 - a0) * j / 5
                edge = 0.345 if i in (0, 5) or j in (0, 5) else 0.385
                wob = 0.05 * math.sin(j * 2.1 + i)
                x = x0 + (x1 - x0) * t + (wob if i in (0, 5) else 0)
                row.append(bm.verts.new((x, 0.05 + 0.044 * x + edge * math.sin(a), 0.285 - 0.013 * x + edge * math.cos(a))))
            rows.append(row)
        for i in range(5):
            for j in range(5):
                bm.faces.new((rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j + 1]))
        parts.append(habille(cru(bm), "mousse", 3))
    for x, y, q in ((-1.02, 0.55, 1.0), (-1.30, 0.42, 0.72), (-0.78, 0.66, 0.62)):
        parts.append(tourne([(0.055 * q, -0.05), (0.045 * q, 0.20 * q), (0.03 * q, 0.26 * q)], "pied", n=7, at=(x, y, 0)))
        parts.append(tourne([(0.03 * q, 0.20 * q), (0.17 * q, 0.19 * q), (0.155 * q, 0.27 * q), (0.09 * q, 0.34 * q), (0.0, 0.365 * q)], "chapeau", n=9, at=(x, y, 0)))
    fin("tronc_mousse", [group("Semis", parts)], 0.4, 0.38)


# --- Au ras du sol ---------------------------------------------------------------------------------------

def herbe_art():
    for name, base, dark, light in (("brin", "4fa84f", "2f7a44", "a6d95e"), ("brin_b", "74b84a", "3f8a42", "cbe676")):
        a = zone(name, 48, 12, base)
        a.put(a.x < 12, dark)
        a.put((a.y < 5) & (a.x > 16), mix(base, light, 0.55))
        a.put(a.x > 40, light)


def touffe(parts, n, h, spread, wide, seed, lean=0.45):
    dice = random.Random(seed)
    for i in range(n):
        a = i * 2.4 + seed
        out = V((math.sin(a), math.cos(a), 0))
        r, t = spread * math.sqrt((i + 0.3) / n), h * dice.uniform(0.65, 1.1)
        parts.append(brin([out * r + V((0, 0, -0.04)), out * (r + lean * t * 0.30) + V((0, 0, t * 0.62)), out * (r + lean * t) + V((0, 0, t))], wide, "brin_b" if i % 3 == 0 else "brin", a + 0.5))


def fleurette(parts, at, size, art, seed, petals=6, inner=0.55):
    """Une petite fleur ouverte : une étoile de triangles, l'image à plat dessus."""
    dice = random.Random(seed)
    turn = Matrix.Rotation(0.45 * dice.uniform(-1, 1), 3, "X") @ Matrix.Rotation(0.45 * dice.uniform(-1, 1), 3, "Y")
    bm = bmesh.new()
    layer = bm.loops.layers.uv.new("UVMap")
    n = petals * 2
    hub = bm.verts.new(V(at))
    way = lambda m: (math.cos(TAU * m / n) * (1.0 if m % 2 else inner), math.sin(TAU * m / n) * (1.0 if m % 2 else inner))
    rim = [bm.verts.new(V(at) + turn @ V((way(m)[0] * size, way(m)[1] * size, size * 0.25))) for m in range(n)]
    for m in range(n):
        f = bm.faces.new((hub, rim[m], rim[(m + 1) % n]))
        for l, w in zip(f.loops, ((0, 0), way(m), way(m + 1))):
            l[layer].uv = k.A.uv(art, 0.5 + 0.48 * w[0], 0.5 + 0.48 * w[1])
    parts.append(cru(bm))


def corolle_art(name, base, dark, heart):
    a = zone(name, 24, 24, base)
    r_, t_ = np.hypot(a.x - 11.5, a.y - 11.5), np.arctan2(a.y - 11.5, a.x - 11.5)
    a.put(np.abs(np.sin(t_ * 3)) < 0.20, dark)
    a.put(r_ < 5.0, dark)
    a.put(r_ < 4.2, heart)


def sol():
    debut("herbe_haute")
    herbe_art()
    parts = []
    touffe(parts, 13, 0.52, 0.34, 0.055, 1)
    fin("herbe_haute", [group("Semis", parts)], 0.3, 0.26)
    debut("herbe_folle")
    herbe_art()
    tige_art("tige", 32, 12, "a9b45a", "7a8a42", "dcd98a")
    a = zone("epi", 12, 24, "e6cf7e")
    a.put((a.x + a.y) % 5 < 2, "b9964c")
    parts = []
    touffe(parts, 10, 0.70, 0.30, 0.05, 2, 0.35)
    dice = random.Random(6)
    for i in range(5):
        a = i * 2.4 + 0.8
        x, y, h = 0.22 * math.sin(a), 0.22 * math.cos(a), dice.uniform(0.85, 1.10)
        parts.append(tiges((x, y, -0.04), (x * 2.0, y * 2.0, h), 0.012))
        parts.append(tourne([(0.0, -0.02), (0.040, 0.06), (0.032, 0.17), (0.0, 0.26)], "epi", n=4, at=(x * 2.0, y * 2.0, h)))
    fin("herbe_folle", [group("Semis", parts)], 0.3, 0.26)
    for name, seed, robes, high in (("fleurs_pre_a", 1, (("fffdf4", "d9dcef", "ffc23c"), ("fffdf4", "d9dcef", "ffc23c"), ("ffe27a", "e0a030", "c8762a")), 0.42),
            ("fleurs_pre_b", 2, (("ee5440", "a92a34", "3a1c26"), ("ee5440", "a92a34", "3a1c26"), ("6f8df0", "4560c8", "dfe6ff")), 0.56),
            ("fleurs_pre_c", 3, (("c08af0", "7e4ec0", "ffe08a"), ("ff9fc0", "cf5f90", "fff0c0"), ("c08af0", "7e4ec0", "ffe08a")), 0.48)):
        debut(name)
        herbe_art()
        tige_art("tige", 32, 12)
        for i, robe in enumerate(robes):
            corolle_art("robe%d" % i, *robe)
        parts = []
        touffe(parts, 7, 0.34, 0.36, 0.05, seed)
        dice = random.Random(seed * 7)
        for i in range(7):
            a, r = i * 2.4 + seed, 0.48 * math.sqrt((i + 0.4) / 7)
            x, y, h = r * math.sin(a), r * math.cos(a), high * dice.uniform(0.75, 1.15)
            parts.append(tiges((x, y, -0.04), (x * 1.1, y * 1.1, h), 0.011))
            fleurette(parts, (x * 1.1, y * 1.1, h), dice.uniform(0.105, 0.145), "robe%d" % (i % 3), seed * 20 + i)
        fin(name, [group("Semis", parts)], 0.3, 0.22)


def eau():
    debut("roseaux")
    herbe_art()
    tige_art("tige", 32, 12, "8aa456", "5c7a40", "c3cf80")
    a = zone("massette", 16, 24, "7a4a2c")
    a.put(a.x % 5 == 0, "57311f")
    a.put(a.y < 3, "b07a48")
    parts = []
    dice = random.Random(4)
    for i in range(12):
        a, r = i * 2.4, 0.42 * math.sqrt((i + 0.3) / 12)
        out = V((math.sin(a), math.cos(a), 0))
        t = dice.uniform(1.0, 1.55)
        parts.append(brin([out * r + V((0, 0, -0.45)), out * (r + 0.05) + V((0, 0, t * 0.6)), out * (r + 0.28) + V((0, 0, t))], 0.055, "brin_b" if i % 3 == 0 else "brin", a + 0.6))
    for i, (x, y, h) in enumerate(((0.05, 0.08, 1.72), (0.26, -0.12, 1.42), (-0.24, 0.05, 1.55), (-0.05, -0.28, 1.28))):
        parts.append(tiges((x, y, -0.45), (x * 1.2, y * 1.2, h), 0.016))
        parts.append(tourne([(0.0, -0.30), (0.055, -0.27), (0.060, -0.05), (0.0, 0.0)], "massette", n=6, at=(x * 1.2, y * 1.2, h)))
    fin("roseaux", [group("Semis", parts)], 0.3, 0.30)
    for name, flower in (("nenuphar", False), ("nenuphar_fleur", True)):
        debut(name)
        a = zone("feuille", 48, 48, "4fa556")
        r_, t_ = np.hypot(a.x - 23.5, a.y - 23.5), np.arctan2(a.y - 23.5, a.x - 23.5)
        a.put(np.abs(np.sin(t_ * 5)) < 0.10, "2f7a46")
        a.put(r_ > 20.5, "2f7a46")
        a.put((r_ > 8) & (r_ < 17) & (np.sin(t_ * 5 + 0.6) > 0.80), "8fcf66")
        petal = zone("petale", 24, 12, "ffb8d0")
        petal.put(petal.x < 7, "fff0f4")
        petal.put(petal.x > 18, "f07aa6")
        zone("coeur", 8, 8, "ffd257")
        parts = []
        pads = ((0.0, 0.0, 0.62, 0.3), (0.98, 0.42, 0.44, 2.2), (-0.62, 0.88, 0.38, 4.0)) if not flower else ((0.0, 0.0, 0.56, 1.2), (-0.92, -0.36, 0.42, 5.0))
        for x, y, r, turn in pads:
            bm = bmesh.new()
            layer = bm.loops.layers.uv.new("UVMap")
            n = 14
            # Une part de tarte manque : c'est à ça qu'on la reconnaît.
            pts = [(math.cos(turn + 0.28 + (TAU - 0.56) * i / n), math.sin(turn + 0.28 + (TAU - 0.56) * i / n)) for i in range(n + 1)]
            hub = bm.verts.new((x, y, 0.035))
            rim = [bm.verts.new((x + r * c, y + r * q, 0.055)) for c, q in pts]
            for i in range(n):
                f = bm.faces.new((hub, rim[i], rim[i + 1]))
                for l, w in zip(f.loops, ((0, 0), pts[i], pts[i + 1])):
                    l[layer].uv = k.A.uv("feuille", 0.5 + 0.49 * w[0], 0.5 + 0.49 * w[1])
            parts.append(cru(bm))
        if flower:
            for ring, n, out_, up, wide in ((0, 8, 0.34, 0.16, 0.10), (1, 6, 0.24, 0.27, 0.085)):
                for i in range(n):
                    a = TAU * (i + 0.5 * ring) / n
                    out = V((math.sin(a), math.cos(a), 0))
                    parts.append(feuille(out * 0.03 + V((0, 0, 0.07)), out * out_ + V((0, 0, 0.07 + up)), wide, "petale", 0.10, 0.25, 3))
            parts.append(boule((0, 0, 0.15), (0.075, 0.075, 0.06), "coeur", u=7, v=5))
        fin(name, [group("Semis", parts)], 0.25, 0.22)


ALL = {"arbres": (chene, bouleau, cerisier, pommier, saule), "buissons": (buissons, rochers, souche), "sol": (sol,), "eau": (eau,)}
wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(ALL)
for lot in wanted:
    for one in ALL[lot]:
        one()
