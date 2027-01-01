"""Les fleurs de la Ruche, en matières peintes : cinq géantes hautes comme des arbres, les plantes des champs où l'on se perd
(tools/bake_semis.gd les sème en rangs), et le sous-bois. Les plantes de champ sont très légères : on en voit des centaines.
À relancer depuis godot/ si un modèle change :
blender --background --python tools/fleurs.py [-- geantes champs sousbois]
Chaque géante a sa version légère, « …_loin », que semis.gd montre passé quelques dizaines de mètres."""
import math, os, random, sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import batir
from miel import *
from byzzance import ROSE, ROSE2, ROSE3, PRUNE, PRUNE2
from scarabee import rot


def fin(name, objects, *more, **how):
    """Comme batir.fin, et en plus la version de loin pour les géantes."""
    batir.fin(name, objects, *more, **how)
    if not name.startswith("fleur_"):
        return
    for o in objects:
        thin = o.modifiers.new("loin", "DECIMATE")
        thin.ratio = 0.36
    bpy.ops.export_scene.gltf(filepath=os.path.join(batir.OUT, name + "_loin.glb"), export_format="GLB", use_selection=True,
        export_yup=True, export_apply=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False)


def verdure():
    feuille_art("feuille", 72, 26)
    feuille_art("feuille_b", 72, 26, "7fae3c", "4c7a34", "c6df72")
    tige_art("tige", 64, 24)


def pied(parts, tall, bend, r=0.20, sides=9, leaves=(), base=5, wide=0.30, long=1.35, seed=0):
    """La tige d'une géante, son épaississement au sol, ses feuilles, sa rosette. Rend la ligne de la tige."""
    line = smooth([(0, 0, -0.25), (bend * 0.10, 0.02, tall * 0.35), (bend * 0.45, 0.10, tall * 0.72), (bend, 0.30, tall)], 4)
    parts.append(pipe(line, [r * 1.45, r * 1.02, r * 0.88, r * 0.74, r * 0.66], "tige", sides=sides, repeat=3))
    for t, a, l in leaves:
        i = int(t * (len(line) - 1))
        p, out = line[i], V((math.sin(a), math.cos(a), 0))
        parts.append(feuille(p - out * 0.05, p + out * l + V((0, 0, l * 0.18)), l * 0.27, "feuille", 0.30, 0.30, 6))
    for i in range(base):
        a = TAU * i / base + seed
        out = V((math.sin(a), math.cos(a), 0))
        parts.append(feuille(out * 0.06 + V((0, 0, 0.02)), out * long * (1.0 - 0.18 * (i % 2)) + V((0, 0, 0.16)), wide, "feuille_b" if i % 2 else "feuille", 0.36, 0.28, 6))
    return line


def corolle(parts, at, way, r, petals, art, heart, layers=2, cup=0.30, nv=6, seeds=True, back=None, wide=1.0):
    """La tête d'une géante : des couronnes de pétales en coupe, un cœur en dôme, un calice."""
    turn = V(way).normalized().to_track_quat("Z", "Y").to_matrix()
    at = V(at)
    for lay in range(layers):
        for i in range(petals):
            a = TAU * (i + 0.5 * lay) / petals
            out, side = V((math.sin(a), math.cos(a), 0)), V((math.cos(a), -math.sin(a), 0))
            far = r * (1.0 - 0.20 * lay)
            def point(u, v, out=out, side=side, far=far, lay=lay):
                w = math.pi * far / petals * wide * math.sin(math.pi * min(1.0, 0.16 + 0.80 * v)) ** 0.65
                if v > 0.80:
                    w *= math.sqrt(max(0.0, 1 - ((v - 0.80) / 0.20) ** 2)) if v < 1 else 0.0
                lift = cup * far * math.sin(v * 1.9) - 0.16 * far * v ** 5 + 0.07 * r * lay
                return at + turn @ (out * (r * 0.16 + (far - r * 0.16) * v) + side * u * w + V((0, 0, lift + 0.05 * r * u + 0.06 * r * u * u)))
            parts.append(lame(point, art, back, 2, nv, 0.05 * r))
    z = 0.06 * r * layers
    parts.append(tourne([(r * 0.24, z - 0.04 * r), (r * 0.33, z + 0.05 * r), (r * 0.30, z + 0.15 * r), (r * 0.17, z + 0.22 * r), (0.0, z + 0.235 * r)], heart, n=16, at=tuple(at), turn=turn))
    parts.append(tourne([(0.0, -0.26 * r), (r * 0.13, -0.24 * r), (r * 0.26, -0.06 * r), (r * 0.34, 0.09 * r), (r * 0.22, 0.10 * r)], "tige", n=12, at=tuple(at), turn=turn))


def coeur_art(name, base, dark, light, w=48, h=40):
    a = zone(name, w, h, base)
    a.put((a.x + 2 * (a.y // 4 % 2)) % 4 + a.y % 4 < 1.5, dark)
    a.put(((a.x + 2 * (a.y // 4 % 2)) % 4 == 2) & (a.y % 4 == 1), light)
    a.put(a.y > h * 0.72, mix(base, dark, 0.6))
    a.put((a.y > h * 0.72) & (a.x % 3 == 0), dark)
    return a


def marguerite(name="fleur_a", teints=(ROSE, ROSE2, ROSE3), heart=("ffc93f", "d9841f", "ffeb9a")):
    debut(name)
    verdure()
    petale_art("petale", 84, 34, *teints)
    coeur_art("coeur", *heart)
    parts = []
    line = pied(parts, 5.2, 0.7, 0.21, leaves=((0.34, 1.7, 1.55), (0.52, -1.3, 1.40), (0.68, 0.3, 1.05)))
    corolle(parts, line[-1] + V((0, 0.02, 0.10)), (0.16, 0.42, 1), 1.75, 11, "petale", "coeur")
    fin(name, [group("Fleur", parts)], 0.6, 0.36)


def marguerites():
    """La même, en trois robes : rose, violette, et blanche au cœur d'or."""
    marguerite()
    marguerite("fleur_f", ("9a6be8", "6238b0", "e2ccff"), ("ffd24a", "e08a24", "fff0a8"))
    marguerite("fleur_g", ("fff6ea", "e6b6a0", "ffffff"), ("ffb52e", "cf6f1c", "ffe08a"))


def tulipes():
    tulipe()
    tulipe("fleur_h", ("f06aa8", "a02a6c", "ffe0ee"), ("ffc0d8", "8a2a58", "fff0f6"))
    tulipe("fleur_i", ("e23b3f", "861c30", "ff9a6a"), ("ff8a5a", "6e1a2c", "ffd0a0"))


def tulipe(name="fleur_b", dehors=("f2563f", "a82a34", "ffd58a"), dedans=("ffb35a", "8a2a38", "ffe6b0")):
    """Une tulipe à la coupe fermée, flammée de clair."""
    debut(name)
    verdure()
    petale_art("petale", 72, 44, *dehors, 2, 0.14, 0.82)
    petale_art("dedans", 40, 24, *dedans, 1, 0.40)
    parts = []
    line = pied(parts, 3.7, -0.35, 0.18, base=5, wide=0.20, long=0.80, seed=0.4)
    # De longues feuilles qui montent le long de la tige et s'ourlent.
    for a, l, h, w in ((0.9, 1.05, 2.3, 0.34), (-1.2, 0.95, 1.9, 0.32), (2.8, 1.0, 2.6, 0.30), (-2.7, 0.8, 1.3, 0.28)):
        out, side = V((math.sin(a), math.cos(a), 0)), V((math.cos(a), -math.sin(a), 0))
        def point(u, v, out=out, side=side, l=l, h=h, w=w):
            wide = w * math.sin(math.pi * min(1.0, 0.20 + 0.80 * v)) ** 0.8 if v < 1 else 0.0
            return out * (0.18 + l * v ** 2.3 + 0.08 * u * u) + side * u * wide + V((0, 0, h * math.sin(v * 1.8) / math.sin(1.8) - 0.05))
        parts.append(lame(point, "feuille", None, 4, 8, 0.05))
    at, way = line[-1] - V((0, 0, 0.05)), V((-0.10, 0.12, 1)).normalized()
    turn = way.to_track_quat("Z", "Y").to_matrix()
    for lay in (1, 0):
        for i in range(3):
            a = TAU * (i + 0.5 * lay) / 3 + 0.3
            out, side = V((math.sin(a), math.cos(a), 0)), V((math.cos(a), -math.sin(a), 0))
            grow = 0.90 if lay else 1.0
            def point(u, v, out=out, side=side, grow=grow):
                r = (0.10 + 0.62 * math.sin(math.pi * min(1.0, v * 0.76 + 0.03)) ** 0.72 + 0.16 * max(0.0, v - 0.75)) * grow
                half = 1.12 * math.sin(math.pi * min(1.0, 0.26 + 0.74 * v)) ** 0.6 if v < 1 else 0.0
                th = half * u
                return at + turn @ (out * math.cos(th) * r + side * math.sin(th) * r + V((0, 0, 1.70 * v - 0.12 * u * u)))
            parts.append(lame(point, "petale", "dedans", 6, 9, 0.05))
    parts.append(tourne([(0.0, -0.12), (0.12, -0.10), (0.24, 0.02), (0.22, 0.14)], "tige", n=12, at=tuple(at), turn=turn))
    fin(name, [group("Fleur", parts)], 0.6, 0.36)


def clochettes():
    """Une crosse et ses clochettes bleues, de la plus grande à la plus petite."""
    debut("fleur_c")
    verdure()
    a = zone("cloche", 120, 48, "6f8df0")
    a.put(a.x % 20 < 2, "4a63cc")
    a.put(np.abs(a.x % 20 - 11) < 1.2, "a9bcff")
    a.put(a.y > 38, "cfdcff")
    a.put(a.y < 8, "4a63cc")
    zone("dedans", 8, 8, "3c4fae")
    zone("battant", 8, 8, "ffd257")
    parts = []
    line = smooth([(0, 0, -0.25), (-0.45, 0.05, 1.9), (-0.25, 0.05, 3.9), (1.50, 0.05, 4.75), (3.20, 0.05, 3.70)], 6)
    parts.append(pipe(line, [0.26, 0.17, 0.14, 0.10, 0.055], "tige", sides=9, repeat=3))
    for i, size in ((24, 0.62), (20, 0.78), (16, 0.84)):
        p = V(line[i])
        q = p + V((0.06, 0.0, -0.42 * size))
        parts.append(pipe([p, p.lerp(q, 0.4) + V((0.10, 0, 0)), q], 0.040, "tige", sides=5))
        n = 20
        rings = []
        for r, z, wave in ((0.05, 0.02, 0), (0.24, -0.06, 0), (0.36, -0.26, 0), (0.40, -0.55, 0), (0.50, -0.80, 0.03), (0.68, -0.98, 0.10)):
            rings.append([q + V((math.sin(TAU * j / n) * r, math.cos(TAU * j / n) * r, z - wave * math.cos(5 * TAU * j / n))) * size for j in range(n)])
        inner = [[c + (V((q.x, q.y, c.z)) - c).normalized() * 0.02 * size for c in ring] for ring in rings[::-1]]
        o = sheet([ring for ring in rings], "cloche", us=[0.0, 0.1, 0.35, 0.6, 0.85, 1.0], caps=(True, False))
        # u descend le long de la cloche : on tourne l'image.
        layer = o.data.uv_layers["UVMap"]
        for p_ in o.data.polygons:
            for l in p_.loop_indices:
                c = o.data.vertices[o.data.loops[l].vertex_index].co - q
                a_ = (math.atan2(c.x, c.y) / TAU) % 1.0
                mid = p_.center - q
                b_ = (math.atan2(mid.x, mid.y) / TAU) % 1.0
                if a_ - b_ > 0.5:
                    a_ -= 1
                elif b_ - a_ > 0.5:
                    a_ += 1
                layer.data[l].uv = k.A.uv("cloche", a_, min(1.0, -c.z / size / 1.05))
        parts.append(o)
        parts.append(sheet(inner, "dedans", caps=(False, True)))
        parts.append(sheet([rings[-1], inner[0]], "cloche", us=[0.99, 1.0], caps=(False, False)))
        parts.append(pipe([q + V((0, 0, -0.2)) * size, q + V((0, 0, -1.0)) * size], 0.035 * size, "battant", sides=5))
        parts.append(boule(q + V((0, 0, -1.05)) * size, (0.12 * size,) * 3, "battant", u=8, v=6))
    for i in range(6):
        a = TAU * i / 6 + 0.2
        out = V((math.sin(a), math.cos(a), 0))
        parts.append(feuille(out * 0.08, out * (1.5 - 0.3 * (i % 2)) + V((0, 0, 0.45)), 0.27, "feuille_b" if i % 2 else "feuille", 0.42, 0.3, 6))
    fin("fleur_c", [group("Fleur", parts)], 0.6, 0.36)


def tournesol():
    debut("fleur_d")
    verdure()
    petale_art("petale", 60, 26, "ffc832", "e07f1a", "fff0a0", 1, 0.24)
    coeur_art("coeur", "7a4a24", "4f2c18", "b87a34")
    parts = []
    line = pied(parts, 6.3, 0.45, 0.24, leaves=((0.24, 1.2, 1.7), (0.36, -1.7, 1.75), (0.50, 0.4, 1.5), (0.62, 2.6, 1.35), (0.74, -0.9, 1.1)), base=4)
    corolle(parts, line[-1] + V((0, 0.10, 0.0)), (0.10, 1.0, 0.55), 1.65, 15, "petale", "coeur", 2, 0.12, 5, wide=1.05)
    fin("fleur_d", [group("Fleur", parts)], 0.6, 0.36)


def ail():
    """Un ail géant : une boule violette toute hérissée de petites étoiles."""
    debut("fleur_e")
    verdure()
    a = zone("etoile", 40, 40, "a873ea")
    r_ = np.hypot(a.x - 19.5, a.y - 19.5)
    t_ = np.arctan2(a.y - 19.5, a.x - 19.5)
    a.put(np.abs(((t_ * 6 / TAU) % 1) - 0.5) > 0.40, "7a45c4")
    a.put(r_ > 14.5, "d9b8ff")
    a.put(r_ < 5.5, "ffe08a")
    a.put(r_ < 2.6, "f0a83a")
    coeur_art("coeur", "6c3cb0", "4a2484", "8a58d0")
    parts = []
    line = pied(parts, 4.6, -0.45, 0.16, 8, (), 6, 0.30, 1.5, 0.4)
    c = V(line[-1]) + V((0, 0, 0.55))
    parts.append(boule(c, (0.86, 0.86, 0.82), "coeur", u=16, v=11))
    n = 54
    dice = random.Random(4)
    for i in range(n):
        z = 1 - 2 * (i + 0.5) / n
        if z < -0.90:
            continue
        a = i * 2.39996
        q = math.sqrt(1 - z * z)
        way = V((q * math.cos(a), q * math.sin(a), z))
        turn = way.to_track_quat("Z", "Y").to_matrix() @ tour_z(dice.random() * TAU)
        high = 0.80 + 0.14 * dice.random()
        size = 0.30 + 0.05 * dice.random()
        bm = bmesh.new()
        layer = bm.loops.layers.uv.new("UVMap")
        # Six pointes relevées, leur envers fermé sur le cœur.
        spot = lambda m: (size * (1.0 if m % 2 == 0 else 0.46), TAU * m / 12)
        hub, low = bm.verts.new(c + way * (high + 0.05)), bm.verts.new(c + way * (high - 0.14))
        rim = [bm.verts.new(c + turn @ V((spot(m)[0] * math.cos(spot(m)[1]), spot(m)[0] * math.sin(spot(m)[1]), high + (0.15 if m % 2 == 0 else 0.05)))) for m in range(12)]
        for tip, flip in ((hub, False), (low, True)):
            for m in range(12):
                ids = (m, (m + 1) % 12)
                vs = [tip, rim[ids[0]], rim[ids[1]]]
                uv = [(0.5, 0.5)] + [(0.5 + 0.48 * spot(j)[0] / size * math.cos(spot(j)[1]), 0.5 + 0.48 * spot(j)[0] / size * math.sin(spot(j)[1])) for j in ids]
                f = bm.faces.new(vs[::-1] if flip else vs)
                for l, w in zip(f.loops, uv[::-1] if flip else uv):
                    l[layer].uv = k.A.uv("etoile", *w)
        parts.append(cru(bm))
    fin("fleur_e", [group("Fleur", parts)], 0.35, 0.22)


def feuillage():
    """De grandes feuilles rondes au pied des géantes : l'étage du milieu, où l'on se cache."""
    debut("feuillage")
    a = feuille_art("feuille", 96, 60)
    a = feuille_art("feuille_b", 96, 60, "7fae3c", "4c7a34", "c6df72")
    tige_art("tige", 64, 24)
    parts = []
    for i, (a, l, h, w) in enumerate(((0.2, 1.50, 1.55, 0.62), (1.35, 1.35, 1.05, 0.56), (2.4, 1.55, 1.35, 0.60), (3.5, 1.30, 0.95, 0.54), (4.45, 1.50, 1.60, 0.60), (5.5, 1.35, 1.10, 0.56), (0.9, 0.60, 2.15, 0.50), (3.9, 0.55, 1.95, 0.48))):
        out = V((math.sin(a), math.cos(a), 0))
        # Un pétiole, puis le limbe qui retombe.
        root, neck = out * 0.10 + V((0, 0, -0.1)), out * l * 0.42 + V((0, 0, h * 0.80))
        parts.append(pipe(smooth([root, out * l * 0.16 + V((0, 0, h * 0.45)), neck], 3), 0.045, "tige", sides=5))
        parts.append(feuille(neck - out * 0.03, out * (l + 0.55) + V((0, 0, h * 0.62)), w, "feuille_b" if i % 3 == 1 else "feuille", 0.42, 0.24, 7))
    fin("feuillage", [group("Plante", parts)], 0.5, 0.36)


def bouton():
    """Une géante encore petite : un bouton rose bien fermé, qui dort."""
    debut("bouton")
    verdure()
    petale_art("petale", 48, 30, ROSE, ROSE2, ROSE3, 1, 0.18, 0.80)
    parts = []
    line = pied(parts, 1.75, 0.22, 0.13, 8, ((0.45, 1.6, 0.80), (0.62, -1.4, 0.70)), 5, 0.22, 0.80, 0.7)
    at = V(line[-1]) + V((0, 0, 0.02))
    turn = V((0.10, 0.10, 1)).normalized().to_track_quat("Z", "Y").to_matrix()
    for i in range(5):
        a = TAU * i / 5
        out, side = V((math.sin(a), math.cos(a), 0)), V((math.cos(a), -math.sin(a), 0))
        def point(u, v, out=out, side=side):
            r = 0.36 * math.sin(math.pi * min(1.0, 0.10 + v * 0.88)) ** 0.8 + 0.012
            th = 0.80 * u * (1 - 0.2 * v) + 0.35 * v
            return at + turn @ ((out * math.cos(th) + side * math.sin(th)) * r * (1 + 0.05 * u) + V((0, 0, 0.98 * v)))
        parts.append(lame(point, "petale", None, 3, 5, 0.03))
    parts.append(tourne([(0.0, -0.10), (0.12, -0.08), (0.28, 0.06), (0.33, 0.22), (0.27, 0.23)], "tige", n=12, at=tuple(at), turn=turn))
    fin("bouton", [group("Plante", parts)], 0.4, 0.34)


# --- Les champs ------------------------------------------------------------------------------------------

def brin(points, wide, name, face=0.0, fold=0.0):
    """Une feuille d'herbe en une seule peau, vue des deux côtés ; l'image court du pied à la pointe."""
    bm = bmesh.new()
    layer = bm.loops.layers.uv.new("UVMap")
    side = V((math.cos(face), -math.sin(face), 0))
    n = len(points) - 1
    rows = []
    for i, p in enumerate(points):
        w = wide * (1 - (i / n) ** 2.2) * (0.72 + 0.28 * math.sin(math.pi * i / n)) if i < n else 0.0
        rows.append([bm.verts.new(V(p) - side * w), bm.verts.new(V(p) + side * w)] if w else [bm.verts.new(V(p))])
    for i in range(n):
        a, b_ = rows[i], rows[i + 1]
        vs = [a[0], a[1], b_[1], b_[0]] if len(b_) == 2 else [a[0], a[1], b_[0]]
        uv = [(i / n, 0), (i / n, 1), ((i + 1) / n, 1), ((i + 1) / n, 0)] if len(b_) == 2 else [(i / n, 0), (i / n, 1), (1, 0.5)]
        f = bm.faces.new(vs)
        for l, w in zip(f.loops, uv):
            l[layer].uv = k.A.uv(name, *w)
    return cru(bm)


def tiges(p, tip, r=0.030):
    return pipe([p, V(p).lerp(V(tip), 0.55) + V((0.02, 0.02, 0)), tip], r, "tige", sides=3)


def champ_tulipes():
    """Trois tulipes et leurs feuilles, plus hautes qu'un lapin. Une par couleur."""
    for name, base, dark, light in (("champ_tulipe_a", "e8453f", "9c2234", "ffc27a"), ("champ_tulipe_b", "ffb92e", "d9741a", "fff0a8"), ("champ_tulipe_c", "a24fc0", "5f2a86", "f0b8f2")):
        debut(name)
        verdure()
        a = petale_art("petale", 40, 24, base, dark, light, 1, 0.16, 0.80)
        a = zone("coupe", 48, 30, base)
        x = np.abs(a.x % 16 - 7.5)
        a.put(x > 6.5, dark)
        a.put((x < 3.5) & (a.y > 5), mix(base, light, 0.30))
        a.put(a.y < 5 - x * 0.2, light)
        a.put(a.y > 24, mix(base, dark, 0.55))
        parts = []
        dice = random.Random(5)
        for i, (x, y, h) in enumerate(((0.0, 0.10, 2.25), (0.36, -0.22, 1.85), (-0.36, -0.16, 2.02))):
            tip = V((x * 1.15, y * 1.15, h - 0.42))
            parts.append(tiges((x, y, -0.1), tip, 0.034))
            n = 6
            rings = []
            for r, z in ((0.05, -0.02), (0.19, 0.08), (0.225, 0.24), (0.17, 0.44)):
                rings.append([tip + V((r * math.sin(TAU * j / n + i), r * math.cos(TAU * j / n + i), z + (0.09 if z > 0.4 and j % 2 else 0.0))) for j in range(n)])
            o = sheet(rings, "coupe", caps=(False, True))
            layer = o.data.uv_layers["UVMap"]
            for q in o.data.polygons:
                if len(q.vertices) > 4:
                    for l in q.loop_indices:
                        layer.data[l].uv = k.A.uv("petale", 0.1, 0.5)
                    continue
                mid = q.center - tip
                b_ = ((math.atan2(mid.x, mid.y) - i) / TAU) % 1.0
                for l in q.loop_indices:
                    c = o.data.vertices[o.data.loops[l].vertex_index].co - tip
                    a_ = ((math.atan2(c.x, c.y) - i) / TAU) % 1.0
                    a_ += 1 if b_ - a_ > 0.5 else -1 if a_ - b_ > 0.5 else 0
                    layer.data[l].uv = k.A.uv("coupe", a_, 1 - (c.z + 0.02) / 0.55)
            parts.append(o)
            for s_ in (1, -1):
                a = i * 2.1 + s_ * 1.4
                out = V((math.sin(a), math.cos(a), 0))
                l = 0.46 + 0.1 * dice.random()
                parts.append(brin([V((x, y, 0)), V((x, y, 0.62 * h * 0.75)) + out * l * 0.28, V((x, y, h * 0.70)) + out * l * 0.72, V((x, y, h * 0.62)) + out * l * 1.1], 0.105, "feuille", a))
        fin(name, [group("Champ", parts)], 0.5, 0.30)


def champ_tournesol():
    debut("champ_tournesol")
    verdure()
    petale_art("petale", 40, 16, "ffc832", "e07f1a", "fff0a0", 1, 0.24)
    coeur_art("coeur", "7a4a24", "4f2c18", "b87a34", 32, 24)
    parts = []
    for x, y, h, turn_, r in ((0.0, 0.0, 2.75, 0.1, 0.52), (0.42, 0.34, 2.15, -0.5, 0.40)):
        tip = V((x + 0.06, y + 0.10, h - 0.25))
        parts.append(pipe([(x, y, -0.1), (x + 0.02, y, h * 0.6), tip], [0.055, 0.045, 0.038], "tige", sides=4))
        way = V((math.sin(turn_), math.cos(turn_), 0.42)).normalized()
        turn = way.to_track_quat("Z", "Y").to_matrix()
        c = tip + way * 0.05
        # Une étoile de pétales : deux triangles chacun.
        bm = bmesh.new()
        layer = bm.loops.layers.uv.new("UVMap")
        n = 12
        for j in range(n):
            a = TAU * j / n
            d = lambda ang, q, z: c + turn @ V((q * math.sin(ang), q * math.cos(ang), z))
            w = TAU / n * 0.56
            vs = [bm.verts.new(d(a, r * 0.30, 0.0)), bm.verts.new(d(a - w, r * 0.68, 0.05)), bm.verts.new(d(a, r, 0.09)), bm.verts.new(d(a + w, r * 0.68, 0.03))]
            f = bm.faces.new(vs)
            for l, u in zip(f.loops, ((0, 0.5), (0.6, 0), (1, 0.5), (0.6, 1))):
                l[layer].uv = k.A.uv("petale", *u)
        parts.append(cru(bm))
        parts.append(tourne([(r * 0.44, 0.02), (r * 0.36, 0.11), (0.0, 0.15)], "coeur", n=9, at=tuple(c), turn=turn))
        parts.append(tourne([(0.0, -0.08), (r * 0.42, 0.015)], "tige", n=6, at=tuple(c), turn=turn))
        for t, a in ((0.30, 0.4), (0.46, 2.6), (0.62, -1.7), (0.74, 1.4)):
            out = V((math.sin(a + x * 5), math.cos(a + x * 5), 0))
            p = V((x, y, h * t))
            l = 0.62 * (1.1 - t * 0.5)
            parts.append(brin([p, p + out * l * 0.5 + V((0, 0, 0.16)), p + out * l + V((0, 0, -0.02))], 0.20 * l / 0.6, "feuille", a + x * 5))
    fin("champ_tournesol", [group("Champ", parts)], 0.5, 0.30)


def champ_lavande():
    """Une touffe de lavande : des épis serrés sur un coussin gris-vert."""
    debut("champ_lavande")
    tige_art("tige", 64, 16, "7f9c6a", "54734e", "aebf8e")
    a = zone("epi", 24, 48, "8a63d8")
    # De grands aplats : de loin, un champ entier de détails grésillerait.
    a.put(a.y > 30, "6a45b8")
    a.put(a.y < 16, "a98bf0")
    a.put(a.y < 6, "d9c6ff")
    a.put((a.y > 15) & (a.y < 18), "6a45b8")
    a = zone("herbe", 48, 12, "8fae78")
    a.put(np.abs(a.y - 5.5) < 1, "c2d3a4")
    a.put(a.x < 10, "54734e")
    parts = []
    dice = random.Random(8)
    for i in range(5):
        a = i * 2.4
        r = 0.46 * math.sqrt((i + 0.3) / 5)
        out = V((math.sin(a), math.cos(a), 0))
        h = 2.18 - 0.55 * r + 0.22 * dice.random()
        foot, low, tip = out * r * 0.5, out * r * 1.05 + V((0, 0, h * 0.58)), out * r * 1.5 + V((0, 0, h))
        parts.append(pipe([foot + V((0, 0, -0.05)), low], 0.022, "tige", sides=3))
        d = tip - low
        prof = [(0.03, 0.0), (0.175, 0.14), (0.135, 0.58), (0.0, 1.0)]
        turn = d.normalized().to_track_quat("Z", "Y").to_matrix()
        parts.append(tourne([(q, z * d.length) for q, z in prof], "epi", n=4, at=tuple(low), turn=turn))
    for i in range(8):
        a = TAU * i / 8
        out = V((math.sin(a), math.cos(a), 0))
        parts.append(brin([out * 0.10, out * 0.42 + V((0, 0, 0.55)), out * 0.72 + V((0, 0, 0.62 + 0.2 * (i % 2)))], 0.055, "herbe", a))
    fin("champ_lavande", [group("Champ", parts)], 0.5, 0.30)


def champ_coquelicot():
    """Des coquelicots et du blé : on marche dedans jusqu'aux genoux."""
    debut("champ_coquelicot")
    verdure()
    a = zone("coupe", 48, 20, "ee4a33")
    a.put(np.abs(a.x % 12 - 6) > 4.5, "b32a2a")
    a.put(a.y < 4, "ff8a66")
    a.put(a.y > 15, "3a1a22")
    a = zone("ble", 16, 40, "f0c258")
    a.put((a.x + a.y) % 6 < 2, "c98f34")
    a.put(((a.x - a.y) % 6 < 1), "ffe69a")
    parts = []
    dice = random.Random(2)
    for i in range(5):
        a = i * 2.4 + 0.5
        r = 0.55 * math.sqrt((i + 0.4) / 5)
        x, y, h = r * math.sin(a), r * math.cos(a), 0.72 + 0.34 * dice.random()
        parts.append(tiges((x, y, -0.05), (x * 1.1, y * 1.1, h), 0.016))
        turn = rot(0.45 * dice.uniform(-1, 1), 0.45 * dice.uniform(-1, 1))
        n = 6
        rings = [[V((x * 1.1, y * 1.1, h)) + turn @ V((q * math.sin(TAU * j / n), q * math.cos(TAU * j / n), z + (0.035 if q > 0.15 and j % 2 else 0))) for j in range(n)] for q, z in ((0.03, -0.01), (0.15, 0.05), (0.205, 0.15))]
        o = sheet(rings, "coupe", caps=(True, False))
        layer = o.data.uv_layers["UVMap"]
        for q in o.data.polygons:
            for l in q.loop_indices:
                c = turn.transposed() @ (o.data.vertices[o.data.loops[l].vertex_index].co - V((x * 1.1, y * 1.1, h)))
                m = turn.transposed() @ (q.center - V((x * 1.1, y * 1.1, h)))
                a_, b_ = (math.atan2(c.x, c.y) / TAU) % 1.0, (math.atan2(m.x, m.y) / TAU) % 1.0
                a_ += 1 if b_ - a_ > 0.5 else -1 if a_ - b_ > 0.5 else 0
                layer.data[l].uv = k.A.uv("coupe", a_, 1 - math.hypot(c.x, c.y) / 0.21)
        parts.append(o)
    for i in range(5):
        a = i * 2.4 + 1.6
        r = 0.62 * math.sqrt((i + 0.5) / 5)
        x, y, h = r * math.sin(a), r * math.cos(a), 0.80 + 0.30 * dice.random()
        parts.append(tiges((x, y, -0.05), (x * 1.15, y * 1.15, h), 0.012))
        parts.append(tourne([(0.0, 0.0), (0.05, 0.07), (0.045, 0.20), (0.0, 0.30)], "ble", n=4, at=(x * 1.15, y * 1.15, h - 0.02)))
    for i in range(7):
        a = i * 0.9
        out = V((math.sin(a), math.cos(a), 0))
        parts.append(brin([out * 0.1, out * 0.26 + V((0, 0, 0.36)), out * 0.52 + V((0, 0, 0.42))], 0.05, "feuille_b" if i % 2 else "feuille", a))
    fin("champ_coquelicot", [group("Champ", parts)], 0.3, 0.26)


def tour_z(a):
    """Un quart de tour ou plus autour de l axe debout."""
    return __import__("mathutils").Matrix.Rotation(a, 3, "Z")


# --- Le sous-bois -----------------------------------------------------------------------------------------

def fougere():
    """De grandes feuilles qui retombent : ce qui bouche les vides entre les tiges des géantes."""
    debut("fougere")
    a = zone("palme", 80, 30, "4f9c48")
    c = (a.y - 14.5) / 15
    teeth = (a.x - np.abs(c) * 14) % 8
    a.put(teeth < 2, "2b6636")
    a.put((teeth > 5) & (c < 0), "86c65c")
    a.put(c > 0.08, "3d8240")
    a.put((teeth < 2) & (c > 0.08), "245530")
    a.put(np.abs(c) < 0.09, "b5dd7a")
    parts = []
    for i in range(9):
        a = i * 2.4
        out = V((math.sin(a), math.cos(a), 0))
        l, h = 1.05 + 0.35 * (i % 3) / 2, 0.85 + 0.45 * ((i * 2) % 3) / 2
        parts.append(brin([out * 0.03, out * l * 0.22 + V((0, 0, h * 0.62)), out * l * 0.55 + V((0, 0, h)), out * l * 0.86 + V((0, 0, h * 0.86)), out * l * 1.12 + V((0, 0, h * 0.52))], 0.21, "palme", a))
    fin("fougere", [group("Semis", parts)], 0.5, 0.40)


def fleurettes():
    for name, seed, petals in (("fleurettes_a", 1, (("ffffff", "dfe4f2"), (ROSE, ROSE2), ("ffe9f2", ROSE))), ("fleurettes_b", 2, (("9a7ae0", "5f45ac"), ("ffd84a", "e0962a"), ("cbb6ff", "8a6ad0")))):
        debut(name)
        verdure()
        for i, (base, dark) in enumerate(petals):
            a = zone("p%d" % i, 26, 26, base)
            t = np.arctan2(a.y - 12.5, a.x - 12.5)
            a.put(np.abs(np.sin(t * 3)) < 0.22, dark)
            a.put(np.hypot(a.x - 12.5, a.y - 12.5) < 4.6, "ffc23c" if base != "ffd84a" else "b8602a")
        parts = []
        dice = random.Random(seed)
        for i in range(8):
            a = TAU * i / 8
            out = V((math.sin(a), math.cos(a), 0))
            h = 0.32 + 0.22 * dice.random()
            parts.append(brin([out * 0.12, out * 0.30 + V((0, 0, h)), out * 0.55 + V((0, 0, h * 0.9))], 0.055, "feuille" if i % 2 else "feuille_b", a))
        for i in range(7):
            a, r, h = TAU * i / 7 + dice.random(), 0.12 + 0.44 * dice.random(), 0.40 + 0.40 * dice.random()
            x, y = r * math.cos(a), r * math.sin(a)
            parts.append(tiges((x, y, -0.05), (x * 1.12, y * 1.12, h), 0.014))
            size = 0.13 + 0.045 * dice.random()
            bm = bmesh.new()
            layer = bm.loops.layers.uv.new("UVMap")
            hub = bm.verts.new((x * 1.12, y * 1.12, h))
            tilt = rot(0.4 * dice.uniform(-1, 1), 0.4 * dice.uniform(-1, 1))
            rim = [bm.verts.new(V((x * 1.12, y * 1.12, h)) + tilt @ V((math.cos(TAU * j / 12) * size * (1.0 if j % 2 else 0.62), math.sin(TAU * j / 12) * size * (1.0 if j % 2 else 0.62), size * 0.28))) for j in range(12)]
            for j in range(12):
                f = bm.faces.new((hub, rim[j], rim[(j + 1) % 12]))
                q = [(0.5, 0.5)] + [(0.5 + 0.48 * math.cos(TAU * m / 12) * (1 if m % 2 else 0.62), 0.5 + 0.48 * math.sin(TAU * m / 12) * (1 if m % 2 else 0.62)) for m in (j, j + 1)]
                for l, w in zip(f.loops, q):
                    l[layer].uv = k.A.uv("p%d" % (i % 3), *w)
            parts.append(cru(bm))
        fin(name, [group("Semis", parts)], 0.3, 0.22)


def touffe():
    """L'herbe de miel : des brins verts dont la pointe a doré."""
    debut("touffe_miel")
    a = zone("brin", 48, 10, "86b04a")
    a.put(a.x < 12, "4c7a34")
    a.put(a.x > 28, "d8b44a")
    a.put(a.x > 38, "ffdf7e")
    a.put(np.abs(a.y - 4.5) < 1, mix("86b04a", "ffe69a", 0.5))
    parts = []
    dice = random.Random(5)
    for i in range(18):
        a = i * 2.4
        r = 0.36 * math.sqrt(i / 18)
        out = V((math.sin(a), math.cos(a), 0))
        h = 0.42 + 0.34 * dice.random()
        parts.append(brin([out * r + V((0, 0, -0.16)), out * (r + 0.09) + V((0, 0, h * 0.62)), out * (r + 0.26) + V((0, 0, h))], 0.050, "brin", a))
    fin("touffe_miel", [group("Semis", parts)], 0.3, 0.26)


def champignon():
    """Un champignon au chapeau de miel et ses petits."""
    debut("champignon")
    a = zone("pied", 24, 24, "fff0d2")
    a.put(a.x % 6 < 1, "e4cda2")
    a.put(a.y < 5, "d9bd90")
    a = zone("chapeau", 72, 28, "e2762a")
    a.put(a.y < 7, "f59a3c")
    a.put(a.y > 24, "a8481e")
    for x, y, r in ((8, 14, 4.4), (26, 9, 3.6), (30, 19, 3.0), (46, 14, 4.6), (62, 9, 3.4), (66, 20, 2.6)):
        a.put(a.disc(x, y, r), "ffe6b0")
        a.put(a.disc(x, y + 1, r) & ~a.disc(x, y - 0.5, r), "e8b878")
    a = zone("lames", 32, 10, "f6dcae")
    a.put(a.x % 3 < 1, "c99a62")
    parts = []
    for x, y, s_ in ((0, 0, 1.0), (0.46, 0.20, 0.62), (-0.34, 0.34, 0.50)):
        parts.append(tourne([(0.15 * s_, -0.05), (0.11 * s_, 0.20 * s_), (0.10 * s_, 0.60 * s_)], "pied", n=8, at=(x, y, 0)))
        parts.append(tourne([(0.10 * s_, 0.55 * s_), (0.42 * s_, 0.50 * s_)], "lames", n=12, at=(x, y, 0), wrap=3))
        parts.append(tourne([(0.42 * s_, 0.50 * s_), (0.44 * s_, 0.58 * s_), (0.36 * s_, 0.78 * s_), (0.20 * s_, 0.91 * s_), (0.0, 0.95 * s_)], "chapeau", n=12, at=(x, y, 0)))
    fin("champignon", [group("Semis", parts)], 0.3, 0.32)


def cire_sauvage():
    """Des colonnes de cire qui sortent de terre entre les fleurs, comme celles de la muraille."""
    debut("cire_sauvage")
    a = alveoles_art("pan", 23 * 3, 92, 23, seed=9, fills=("f5a02a", "7a451c", "ffdc84"), odds=(0.40, 0.18, 0.42))
    a.put(a.x % 23 == 0, "ffe9ae")
    a.put(a.x % 23 == 22, "c08428")
    a = zone("miel", 24, 24, "f7a52c")
    a.put(np.hypot(a.x - 8, a.y - 9) < 4, "ffd978")
    zone("bord", 8, 8, "ffe39a")
    parts = []
    dice = random.Random(3)
    size, step = 0.40, 0.40 * 1.7321 * 1.01
    for i, (q, r_) in enumerate(((0, 0), (1, 0), (0, 1), (-1, 1), (-1, 0), (1, -1))):
        x, y = (q + r_ / 2) * step, r_ * step * 0.866
        h = (1.75, 1.05, 1.30, 0.55, 0.85, 0.40)[i]
        parts.append(tour([(size, -0.35), (size, h - 0.04), (size * 0.92, h)], "pan", 6, 2, at=(x, y, 0), flat=True))
        parts.append(tourne([(size * 0.92, h), (size * 0.72, h), (size * 0.68, h - 0.09)], "bord", n=6, at=(x, y, 0), flat=True))
        parts.append(tourne([(size * 0.68, h - 0.09), (0.0, h - 0.07)], "miel", n=6, at=(x, y, 0), flat=True))
    fin("cire_sauvage", [group("Semis", parts)], 0.4, 0.34)


if __name__ == "__main__":
    TOUT = {"geantes": [marguerites, tulipes, clochettes, tournesol, ail], "champs": [champ_tulipes, champ_tournesol, champ_lavande, champ_coquelicot], "sousbois": [fougere, fleurettes, touffe, champignon, cire_sauvage], "massif": [feuillage, bouton], "ail": [ail]}
    for one in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else TOUT:
        for make in TOUT[one]:
            make()
