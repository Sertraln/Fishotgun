"""Sculpte les trois scarabées du village du volcan, avec les outils de scarabee.py (Scarabert) :
Scarabienvenue qui accueille, Scarabosse le vieux fou aux œufs de phénix, Scarabraise le forgeron.
À relancer depuis godot/ si un modèle change :
blender --background --python tools/scarabees_village.py [-- accueil ancien forgeron]
Chacun a les nœuds « Corps », « Tete » et « Bras » (le bras qui bouge, pivot à l'épaule)."""
import math, os, sys
from mathutils import Vector, Matrix

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import scarabee as s_
from scarabee import ball, tube, lathe, patch, curve, group, export, reset, obj

BLACK, WHITE = "1a1520", "fff9ea"


def rot(x=0.0, y=0.0, z=0.0):
    return Matrix.Rotation(z, 3, "Z") @ Matrix.Rotation(y, 3, "Y") @ Matrix.Rotation(x, 3, "X")


def shape(at, r):
    """La tête sur laquelle travaillent on_head et face."""
    s_.HEAD_AT, s_.HEAD_R = at, r


def pear(at, r, taper):
    """Un corps en poire, et la fonction de sa surface à l'angle a (0 = devant), à la hauteur z."""
    def skin(a, z, puff):
        k = max(-1.0, min(1.0, (z - at[2]) / r[2]))
        q = math.sqrt(1 - k * k) * (1 - taper * k)
        return Vector((at[0] + math.sin(a) * (r[0] * q + puff), at[1] + math.cos(a) * (r[1] * q + puff), z))
    return skin


def torso(at, r, taper, color):
    return ball(at, r, color, bend=lambda p: Vector((p.x * (1 - taper * p.z), p.y * (1 - taper * p.z), p.z)), u=26, v=18)


def belly(skin, low, high, wide, puff, color):
    return patch(lambda u, v: skin((u - 0.5) * 2 * wide * math.sqrt(max(0.0, 1 - (2 * v - 1) ** 2 * 0.75)), low + (high - low) * v, puff), color, 16, 10)


def eye(x, z, r, out_lift=0.0):
    """Le repère d'un œil posé sur la tête : disc(cran, rayon, couleur, décalage)."""
    c = s_.on_head(x, z, -0.012 + out_lift)
    n = Vector((c.x / s_.HEAD_R[0] ** 2, (c.y - s_.HEAD_AT[1]) / s_.HEAD_R[1] ** 2, 0.1)).normalized()
    flat = n.to_track_quat("Z", "Y").to_matrix()

    def disc(k, size, col, dx=0.0, dz=0.0, tall=1.08):
        return ball(c + n * (0.010 * k) + flat @ Vector((dx, dz, 0)), (size, size * tall, 0.016), col, turn=flat, u=22, v=10)

    def at(dx, dz, k):
        return c + n * (0.010 * k) + flat @ Vector((dx, dz, 0))
    return disc, at


def legs(skin, x, boot, top=0.5, thick=0.095):
    parts = []
    for s in (-1, 1):
        parts.append(tube([(x * s, 0, top), (x * 1.05 * s, 0, 0.15)], [thick, thick * 0.9], skin))
        parts.append(ball((x * 1.08 * s, 0.045, 0.085), (thick * 1.25, thick * 1.8, 0.10), boot, bend=lambda p: Vector((p.x, p.y, max(p.z, -0.75)))))
    return parts


def wings(at, r, colors, spread=0.13, lean=-0.10):
    """Deux élytres qui s'écartent en bas, chacun avec ses deux reflets."""
    parts = []
    dark, mid, light = colors
    x, y, z = at
    for s in (-1, 1):
        turn = rot(lean, spread * s)
        parts.append(ball((x + 0.035 * s, y, z), r, dark, turn=turn, keep=lambda p, s=s: p.x * s > 0.0 and p.y < 0.30, u=28, v=18))
        parts.append(ball((x + 0.045 * s, y - 0.012, z), (r[0], r[1] + 0.005, r[2] - 0.01), mid, turn=turn, keep=lambda p, s=s: 0.30 < p.x * s < 0.62 and p.y < -0.1 and -0.55 < p.z < 0.72, u=28, v=18))
        parts.append(ball((x + 0.05 * s, y - 0.022, z), (r[0], r[1] + 0.01, r[2] - 0.01), light, turn=turn, keep=lambda p, s=s: 0.38 < p.x * s < 0.55 and p.y < -0.1 and 0.25 < p.z < 0.66, u=36, v=22))
    return parts


def sheet(at, color, nu, nv):
    """Une surface qui se voit des deux côtés : posée à plat sur une autre, son sens est ambigu."""
    return [patch(at, color, nu, nv), patch(lambda u, v: at(1 - u, v) - Vector((0, 0.002, 0)), color, nu, nv)]


def bloom(at, out, size, petal, heart="ffd257"):
    """Une fleur à cinq pétales, tournée vers « out »."""
    flat = Vector(out).normalized().to_track_quat("Z", "Y").to_matrix()
    parts = []
    for k in range(5):
        a = math.tau * k / 5
        parts.append(ball(Vector(at) + flat @ Vector((math.cos(a) * size * 0.62, math.sin(a) * size * 0.62, 0)), (size * 0.52, size * 0.52, size * 0.22), petal, turn=flat, u=10, v=6))
    parts.append(ball(Vector(at) + flat @ Vector((0, 0, size * 0.16)), (size * 0.32, size * 0.32, size * 0.24), heart, turn=flat, u=10, v=6))
    return parts


def greeter():
    """L'accueil : chemise à fleurs, collier de fleurs, visière. En vacances toute l'année."""
    reset()
    shape((0, 0.02, 1.44), (0.55, 0.47, 0.45))
    SKIN, SKIN2 = "2c6a73", "4a98a0"
    SHIRT, SHIRT2 = "e8553f", "b93a30"
    at, r, taper = (0, 0, 0.74), (0.37, 0.33, 0.42), 0.20
    skin = pear(at, r, taper)
    parts = legs(SKIN, 0.15, "e9c27a")
    # Bermuda clair, sandales : la mer est loin, mais on ne sait jamais.
    for s in (-1, 1):
        parts.append(tube([(0.145 * s, 0, 0.52), (0.155 * s, 0, 0.27)], [0.145, 0.150], "f2e2b8", sides=14))
        parts.append(tube([(0.155 * s, 0, 0.295), (0.155 * s, 0, 0.262)], 0.156, "cfae6e", sides=14))
        parts.append(tube([(0.075 * s, 0.10, 0.12), (0.162 * s, 0.12, 0.185), (0.25 * s, 0.10, 0.12)], 0.022, "8a5636", sides=6))
    parts.append(torso(at, r, taper, SKIN))
    parts.append(belly(skin, 0.44, 1.02, 0.62, 0.012, "f7ead0"))
    # Chemise ouverte sur le ventre, avec son liseré et ses fleurs.
    gap = lambda v: 0.42 + 0.22 * abs(2 * v - 1)
    parts.append(patch(lambda u, v: skin(gap(v) * (1 - u) + (math.tau - gap(v)) * u, 0.42 + 0.62 * v, 0.040 - 0.012 * v), SHIRT, 34, 12))
    for s in (-1, 1):
        parts.append(tube([skin(gap(v) * s, 0.42 + 0.62 * v, 0.040 - 0.012 * v) for v in [i / 12 for i in range(13)]], 0.016, SHIRT2, sides=5))
        for a, z, size, col in ((0.95, 0.62, 0.075, "fff4d8"), (1.45, 0.86, 0.065, "ffd257"), (0.92, 0.92, 0.05, "ffd257"), (1.6, 0.56, 0.06, "fff4d8")):
            p = skin(a * s, z, 0.040)
            parts += bloom(p, p - Vector((0, 0, z)), size, col, "e8553f" if col == "ffd257" else "ffb03c")
    # Le collier de fleurs, rose, blanc et jaune.
    for k in range(13):
        a = math.tau * k / 13
        p = Vector((0.29 * math.sin(a), 0.02 + 0.285 * math.cos(a), 1.045 - 0.075 * math.cos(a)))
        parts += bloom(p, (math.sin(a), math.cos(a), 0.35), 0.092, ("ff8fb1", "fff4d8", "ffd257")[k % 3], "e8553f" if k % 3 == 2 else "ffb03c")
    parts += wings((0, -0.18, 0.74), (0.42, 0.33, 0.56), ("c9791c", "f3b13a", "ffe59a"))
    parts.append(tube([(0, -0.455, 1.06), (0, -0.512, 0.80), (0, -0.485, 0.52)], 0.012, BLACK, sides=6))
    # À gauche, un plateau avec une noix de coco et sa paille.
    parts.append(tube(curve((-0.29, 0.0, 0.98), (-0.52, 0.02, 0.86), (-0.46, 0.26, 0.80), 8), [0.075, 0.082, 0.082, 0.080, 0.078, 0.076, 0.074, 0.06], SKIN))
    parts.append(tube([(-0.29, 0.0, 0.985), (-0.43, 0.015, 0.915)], [0.115, 0.125], SHIRT, sides=12))
    parts.append(ball((-0.455, 0.30, 0.79), (0.085, 0.085, 0.075), SKIN2))
    parts.append(lathe([(0.0, 0.0), (0.20, 0.0), (0.215, 0.03), (0.195, 0.022), (0.0, 0.014)], (-0.455, 0.335, 0.862), "d8a65a", n=28))
    parts.append(ball((-0.455, 0.335, 0.965), (0.115, 0.115, 0.10), "7a4a2e", keep=lambda p: p.z < 0.62))
    parts.append(lathe([(0.0, 0.055), (0.085, 0.055), (0.095, 0.062)], (-0.455, 0.335, 0.965), "fff9ea", n=20))
    parts.append(tube([(-0.43, 0.33, 0.98), (-0.40, 0.335, 1.17), (-0.34, 0.345, 1.20)], 0.014, "e8553f", sides=6))
    parts.append(tube([(-0.50, 0.34, 0.99), (-0.545, 0.35, 1.16)], 0.007, "8a5636", sides=5))
    parts.append(lathe([(0.0, 0.05), (0.105, 0.0), (0.10, -0.006)], (-0.547, 0.35, 1.14), "46c08c", rot(0.25, -0.25), 10))
    # Le sifflet de l'animation, au bout de son cordon.
    parts.append(ball(skin(0.12, 0.84, 0.05), (0.045, 0.032, 0.032), "ffc93c"))
    group("Corps", parts)

    # Le bras droit, levé : il salue.
    parts = [tube(curve((0.29, 0.0, 0.98), (0.55, 0.02, 0.98), (0.60, 0.06, 1.30), 8), [0.075, 0.082, 0.082, 0.080, 0.078, 0.076, 0.074, 0.06], SKIN)]
    parts.append(tube([(0.29, 0.0, 0.985), (0.45, 0.015, 0.985)], [0.115, 0.13], SHIRT, sides=12))
    parts.append(ball((0.605, 0.065, 1.36), (0.10, 0.075, 0.10), SKIN2))
    for a in (-0.55, 0.0, 0.55):
        parts.append(ball((0.605 + 0.105 * math.sin(a), 0.065, 1.36 + 0.115 * math.cos(a)), (0.040, 0.040, 0.055), SKIN2, turn=rot(0, a)))
    group("Bras", parts, (0.29, 0.0, 0.98))

    parts = [ball(s_.HEAD_AT, s_.HEAD_R, SKIN, u=32, v=20)]
    # Museau clair, joues roses.
    def mask(u, v):
        a = (u - 0.5) * 2 * 1.6
        top = 1.40 - 0.07 * math.exp(-(a / 0.16) ** 2) - 0.15 * (abs(a) / 1.6) ** 3
        return s_.face(a, 1.03 + (top - 1.03) * v, 0.007)
    parts.append(patch(mask, "f7ead0", 44, 10))
    for s in (-1, 1):
        disc, on = eye(0.215 * s, 1.465, 0.15)
        parts += [disc(0, 0.158, BLACK), disc(1, 0.138, WHITE), disc(2, 0.094, BLACK, -0.022 * s, -0.004), disc(3, 0.066, "3b8f7a", -0.022 * s, -0.016), disc(3.4, 0.040, BLACK, -0.022 * s, -0.004), disc(4.4, 0.034, WHITE, 0.012, 0.036), disc(4.4, 0.015, WHITE, -0.042, -0.040)]
        # Sourcils tout en haut : ravi de te voir, vraiment.
        parts.append(tube([s_.on_head((0.10 + 0.21 * t) * s, 1.655 + 0.045 * math.sin(t * math.pi), 0.012) for t in [i / 6 for i in range(7)]], [0.010, 0.018, 0.021, 0.021, 0.018, 0.014, 0.008], BLACK, sides=6))
        cheek = s_.on_head(0.365 * s, 1.315, 0.006)
        flat = (cheek - Vector(s_.HEAD_AT)).normalized().to_track_quat("Z", "Y").to_matrix()
        parts.append(ball(cheek, (0.062, 0.042, 0.012), "ff9d8a", turn=flat, u=14, v=8))
        # Antennes de hanneton : un éventail au bout.
        parts.append(tube(curve((0.22 * s, 0.16, 1.80), (0.34 * s, 0.30, 2.02), (0.50 * s, 0.24, 2.05), 8), 0.018, BLACK, sides=6))
        for k in range(5):
            parts.append(ball((0.52 * s + 0.012 * k * s, 0.235 - 0.012 * k, 2.075 + 0.0 * k), (0.026, 0.020, 0.105), "ffb03c", turn=rot(0, (0.25 + 0.36 * k) * s), u=10, v=8) if k else ball((0.50 * s, 0.24, 2.05), (0.032, 0.032, 0.032), "ffb03c", u=10, v=8))
    parts.append(ball(s_.on_head(0, 1.375, 0.012), (0.042, 0.03, 0.028), BLACK))
    # Un grand sourire ouvert.
    def smile(u, v):
        x = (2 * u - 1) * 0.165
        low = 1.225 - 0.105 * math.sqrt(max(0.0, 1 - (x / 0.166) ** 2))
        top = 1.225 + 0.9 * x * x
        return s_.on_head(x, low + (top - low) * v, 0.034)
    parts += sheet(smile, "7a2430", 18, 6)
    parts += sheet(lambda u, v: s_.on_head((2 * u - 1) * 0.085, 1.128 + 0.050 * v * math.sqrt(max(0.0, 1 - (2 * u - 1) ** 2)) + 0.018 * (2 * u - 1) ** 2, 0.042), "ff8a86", 12, 3)
    parts += sheet(lambda u, v: s_.on_head((2 * u - 1) * 0.135, 1.225 + 0.9 * ((2 * u - 1) * 0.135) ** 2 - 0.034 * v, 0.040), WHITE, 14, 2)
    # Visière de plage, une fleur sur le côté.
    band = rot(0.10)
    top = Vector((0, 0.0, 1.755))
    parts.append(lathe([(0.415, -0.045), (0.440, 0.0), (0.405, 0.050), (0.385, 0.045)], top, "fff4d8", band, 32, (1.02, 0.92)))
    parts.append(patch(lambda u, v: top + band @ Vector((math.sin((u - 0.5) * 2.1) * (0.43 + 0.24 * v) * 1.02, math.cos((u - 0.5) * 2.1) * (0.40 + 0.27 * v), -0.020 - 0.045 * v * v)), "3fae8a", 20, 5))
    parts.append(tube([top + band @ Vector((math.sin((u - 0.5) * 2.1) * 0.67 * 1.02, math.cos((u - 0.5) * 2.1) * 0.67, -0.066)) for u in [i / 16 for i in range(17)]], 0.012, "2c7a62", sides=5))
    parts += bloom((0.42, 0.12, 1.77), (0.9, 0.35, 0.35), 0.125, "ff8fb1", "ffd257")
    group("Tete", parts, (0, 0, 1.08))
    export("scarabienvenue.glb")


def elder():
    """L'ancien : bossu, barbu, une coquille d'œuf en guise de chapeau et des plumes plein le col."""
    reset()
    shape((0, 0.20, 1.12), (0.47, 0.41, 0.38))
    SKIN, SKIN2 = "7a6f8f", "9a8fb0"
    BEARD, BEARD2 = "f4efe4", "cfc6c4"
    at, r, taper = (0, 0.0, 0.56), (0.36, 0.33, 0.40), 0.16
    skin = pear(at, r, taper)
    parts = legs(SKIN, 0.14, SKIN2, 0.34, 0.080)
    parts.append(torso(at, r, taper, SKIN))
    # Un poncho râpé, frangé, rapiécé.
    hem = lambda a: 0.235 + 0.030 * math.sin(a * 9.0) + 0.018 * math.sin(a * 17.0)
    parts.append(patch(lambda u, v: skin(math.tau * u, hem(math.tau * u) + (0.90 - hem(math.tau * u)) * v, 0.050 + 0.035 * (1 - v)), "8b5b3c", 60, 8))
    parts.append(patch(lambda u, v: skin(math.tau * u, 0.385 + 0.055 * v, 0.082 - 0.006 * v), "d8a65a", 40, 2))
    parts.append(patch(lambda u, v: skin(math.tau * u, 0.305 + 0.022 * v, 0.088), "c9563f", 40, 1))
    for a, z, col in ((0.75, 0.60, "6b8f5e"), (-1.1, 0.53, "b8493f")):
        parts.append(patch(lambda u, v, a=a, z=z: skin(a + (u - 0.5) * 0.40, z + (v - 0.5) * 0.15, 0.086), col, 5, 4))
        for k in range(4):
            p = skin(a + (k / 3 - 0.5) * 0.36, z + 0.075, 0.088)
            parts.append(tube([p, p + Vector((0, 0, 0.032))], 0.007, "f2e2b8", sides=4))
    # La bosse : deux élytres trop grands, ternis, un éclat en moins et une croix de plâtre.
    parts += wings((0, -0.20, 0.72), (0.46, 0.40, 0.56), ("5b3f63", "8a6592", "c4a3c8"), 0.10, -0.42)
    parts.append(tube([(0, -0.29, 1.27), (0, -0.55, 1.08), (0, -0.665, 0.78), (0, -0.575, 0.46)], 0.013, BLACK, sides=6))
    crack = [(0.17, -0.545, 1.03), (0.22, -0.585, 0.93), (0.16, -0.625, 0.87), (0.24, -0.62, 0.78), (0.19, -0.63, 0.70)]
    parts.append(tube(crack, [0.004, 0.012, 0.013, 0.011, 0.003], BLACK, sides=5))
    for turn in (0.7, -0.75):
        c = Vector((-0.21, -0.60, 0.87))
        d = Vector((math.cos(turn), 0.10 * math.cos(turn), math.sin(turn))) * 0.13
        parts.append(tube([c - d, c + Vector((0, -0.022, 0)), c + d], 0.036, "f2e2b8", sides=4, squash=0.35))
    # Un col de plumes de phénix, ramassées une par une.
    for k in range(15):
        a = math.tau * k / 15 + 0.2
        base = Vector((0.23 * math.sin(a), 0.08 + 0.22 * math.cos(a), 0.905))
        out = Vector((math.sin(a), math.cos(a), 0.10 - 0.30 * (k % 2)))
        size = 0.20 if k % 2 else 0.25
        parts.append(tube([base, base + out * size * 0.45, base + out * size * 0.80, base + out * size + Vector((0, 0, -0.03))], [0.022, 0.050, 0.040, 0.004], ("e2542a", "ffa62e", "c9312a")[k % 3], sides=7, squash=0.35))
        parts.append(tube([base, base + out * size * 0.72], [0.008, 0.004], "ffe08a", sides=4))
    # Le bras gauche serre un œuf de pierre contre lui.
    parts.append(tube(curve((-0.27, 0.05, 0.80), (-0.46, 0.20, 0.62), (-0.24, 0.42, 0.56), 8), [0.055, 0.060, 0.062, 0.060, 0.058, 0.056, 0.054, 0.045], SKIN))
    parts.append(ball((-0.17, 0.445, 0.60), (0.098, 0.090, 0.125), "9b9096", bend=lambda p: Vector((p.x * (1 - 0.18 * p.z), p.y * (1 - 0.18 * p.z), p.z))))
    parts.append(tube([(-0.12, 0.525, 0.66), (-0.15, 0.535, 0.60), (-0.12, 0.532, 0.56)], 0.007, "5c5158", sides=4))
    parts.append(ball((-0.225, 0.475, 0.545), (0.066, 0.064, 0.058), SKIN2))
    group("Corps", parts)

    # Le bras droit et sa canne tordue, une plume pendue au bout.
    parts = [tube(curve((0.27, 0.05, 0.80), (0.46, 0.12, 0.72), (0.50, 0.32, 0.72), 8), [0.055, 0.060, 0.062, 0.060, 0.058, 0.056, 0.054, 0.045], SKIN)]
    parts.append(tube([(0.52, 0.36, 0.02), (0.50, 0.35, 0.35), (0.525, 0.36, 0.70), (0.50, 0.36, 1.05), (0.53, 0.35, 1.36), (0.60, 0.35, 1.52), (0.70, 0.35, 1.50), (0.71, 0.35, 1.40), (0.65, 0.35, 1.38)], [0.030, 0.030, 0.034, 0.032, 0.036, 0.036, 0.032, 0.026, 0.016], "6b412c", sides=8))
    parts.append(tube([(0.70, 0.35, 1.42), (0.72, 0.36, 1.28)], 0.008, "f2e2b8", sides=4))
    parts.append(tube([(0.72, 0.36, 1.29), (0.735, 0.36, 1.19), (0.72, 0.36, 1.09), (0.70, 0.36, 0.98)], [0.012, 0.045, 0.038, 0.004], "ffa62e", sides=7, squash=0.35))
    parts.append(tube([(0.72, 0.352, 1.29), (0.722, 0.350, 1.04)], [0.009, 0.004], "e2542a", sides=4))
    parts.append(ball((0.515, 0.355, 0.72), (0.070, 0.070, 0.070), SKIN2))
    group("Bras", parts, (0.27, 0.05, 0.80))

    parts = [ball(s_.HEAD_AT, s_.HEAD_R, SKIN, u=32, v=20)]
    # Un œil grand ouvert où tout tourne, l'autre plissé.
    disc, on = eye(-0.185, 1.20, 0.17)
    parts += [disc(0, 0.172, BLACK), disc(1, 0.152, WHITE)]
    parts.append(tube([on(0.118 * t * math.cos(t * math.tau * 2.6), 0.122 * t * math.sin(t * math.tau * 2.6), 2.6) for t in [0.04 + 0.96 * i / 46 for i in range(47)]], [0.020 - 0.010 * i / 46 for i in range(47)], "c9312a", sides=5))
    disc, on = eye(0.20, 1.175, 0.11)
    parts += [disc(0, 0.118, BLACK), disc(1, 0.100, WHITE), disc(2, 0.040, BLACK, -0.01, -0.012), disc(3, 0.013, WHITE, 0.004, 0.006)]
    for z, thick in ((1.098, 0.013), (1.068, 0.010)):
        parts.append(tube([s_.on_head(0.20 + x, z + 1.4 * x * x, 0.008) for x in (-0.09, -0.045, 0, 0.045, 0.09)], thick, "5c5170", sides=5))
    # Sourcils en bataille.
    for s, z, up in ((-1, 1.385, 0.05), (1, 1.300, -0.02)):
        for k in range(5):
            a = s_.on_head((0.075 + 0.060 * k) * s, z + up * math.sin(k / 4 * math.pi), 0.02)
            parts.append(tube([a, a + Vector((0.035 * s, 0.075, 0.055 - 0.012 * k)), a + Vector((0.095 * s, 0.10, 0.045 - 0.030 * k))], [0.034, 0.028, 0.004], BEARD if k % 2 else BEARD2, sides=6))
    # Le gros nez, puis la barbe : des mèches jusqu'aux genoux.
    parts.append(ball(s_.on_head(0, 1.085, 0.035), (0.082, 0.075, 0.066), SKIN2))
    for k in range(11):
        t = k / 10 * 2 - 1
        a = s_.on_head(0.33 * t, 0.985 + 0.10 * t * t, 0.0)
        low = 0.40 + 0.34 * abs(t) ** 1.4 + 0.03 * (k % 2)
        mid = Vector((0.27 * t, 0.63 - 0.10 * abs(t), (a.z + low) / 2 + 0.05))
        tip = Vector((0.19 * t + 0.03 * math.sin(k * 2.1), 0.565 - 0.05 * abs(t), low))
        parts.append(tube(curve(a, mid, tip, 8), [0.058, 0.072, 0.074, 0.068, 0.058, 0.044, 0.026, 0.004], BEARD if k % 2 == 0 else BEARD2, sides=8))
    for s in (-1, 1):
        parts.append(tube(curve(s_.on_head(0.03 * s, 1.022, 0.04), Vector((0.20 * s, 0.72, 0.99)), Vector((0.40 * s, 0.56, 0.93 + 0.04 * s)), 8), [0.040, 0.050, 0.050, 0.046, 0.038, 0.030, 0.018, 0.004], BEARD, sides=8))
    # Trois dents qui restent, sous la moustache.
    parts.append(tube([s_.on_head(x, 0.960, 0.055) for x in (-0.075, 0, 0.075)], 0.030, "5b2430", sides=8))
    for x in (-0.045, 0.030):
        parts.append(ball(s_.on_head(x, 0.965, 0.084), (0.018, 0.010, 0.022), "ffe9b8", u=8, v=6))
    # Antennes : l'une pend, l'autre a pris la foudre.
    parts.append(tube([(-0.28, 0.20, 1.40), (-0.46, 0.26, 1.58), (-0.40, 0.28, 1.70), (-0.56, 0.30, 1.80), (-0.52, 0.31, 1.92)], [0.018, 0.018, 0.017, 0.016, 0.012], BLACK, sides=6))
    parts.append(tube(curve((0.28, 0.20, 1.40), (0.54, 0.30, 1.62), (0.62, 0.36, 1.26), 8), 0.017, BLACK, sides=6))
    parts.append(ball((0.622, 0.36, 1.235), (0.046, 0.046, 0.052), "c4a3c8"))
    # Une demi-coquille en guise de chapeau, cassée en dents de scie, encore tachetée de braise.
    shell = Vector((0.03, 0.16, 1.33))
    tip = rot(-0.12, 0.16)
    jag = lambda a: 0.02 + 0.075 * abs(((a * 11 / math.tau) % 1.0) * 2 - 1)
    dome = lambda a, k, puff: shell + tip @ Vector((math.cos(a) * (0.375 + puff) * math.cos(k), math.sin(a) * (0.355 + puff) * math.cos(k), (0.47 + puff) * math.sin(k)))
    parts.append(patch(lambda u, v: dome(math.tau * u, jag(math.tau * u) + (math.pi / 2 - jag(math.tau * u)) * v, 0.018), "ffe9c4", 66, 12))
    parts.append(patch(lambda u, v: dome(math.tau * (1 - u), jag(math.tau * u) + 0.5 * v, 0.0), "e0b98a", 66, 4))
    for a, k, size in ((1.2, 0.55, 0.050), (1.9, 0.95, 0.036), (0.4, 0.75, 0.042), (2.7, 0.55, 0.050), (4.2, 0.65, 0.055), (5.2, 0.9, 0.036), (1.65, 0.30, 0.030), (3.5, 1.05, 0.040)):
        p = dome(a, k, 0.020)
        flat = (p - shell).normalized().to_track_quat("Z", "Y").to_matrix()
        parts.append(ball(p, (size, size * 1.2, 0.010), "f0702c", turn=flat, u=10, v=6))
        parts.append(ball(p + (p - shell).normalized() * 0.006, (size * 0.5, size * 0.6, 0.010), "ffc93c", turn=flat, u=8, v=6))
    group("Tete", parts, (0, 0.10, 0.92))
    export("scarabosse.glb")


def smith():
    """Le forgeron : un lucane tout en épaules, tablier de cuir, et la braise qui passe entre les plaques."""
    reset()
    shape((0, 0.06, 1.62), (0.50, 0.44, 0.40))
    SKIN, SKIN2 = "5b2f36", "834850"
    HORN, HORN2 = "38222c", "6b3d42"
    LAVA, HOT = "ff7a2a", "ffd257"
    LEATHER, LEATHER2 = "8a5636", "5f3b2c"
    at, r, taper = (0, 0, 0.84), (0.46, 0.38, 0.50), -0.14
    skin = pear(at, r, taper)
    parts = legs(SKIN, 0.20, "2b2230", 0.50, 0.125)
    parts.append(torso(at, r, taper, SKIN))
    # Le tablier : du cou aux genoux, brûlé, avec sa poche à outils.
    wide = lambda v: 0.98 - 0.42 * max(0.0, v - 0.62) / 0.38
    parts.append(patch(lambda u, v: skin((u - 0.5) * 2 * wide(v), 0.42 + 0.78 * v, 0.030), LEATHER, 26, 14))
    def skirt(u, v):
        p = skin((u - 0.5) * 2 * 0.98, 0.60, 0.036)
        return Vector((p.x * (1 + 0.05 * (1 - v)), p.y * (1 + 0.05 * (1 - v)), 0.20 + 0.40 * v + 0.018 * math.sin(u * 21) * (1 - v)))
    parts += sheet(skirt, LEATHER, 26, 5)
    parts.append(tube([skin((u - 0.5) * 2 * wide(1.0), 1.20, 0.032) for u in [i / 10 for i in range(11)]], 0.018, LEATHER2, sides=6))
    parts.append(tube([skin(math.tau * i / 28, 0.60, 0.034) for i in range(29)], 0.030, LEATHER2, sides=7))
    parts.append(ball(skin(0, 0.60, 0.055), (0.062, 0.028, 0.055), "ffc93c", u=12, v=8))
    for s in (-1, 1):
        parts.append(tube([skin(0.56 * s, 1.19, 0.030), skin(0.95 * s, 1.28, 0.034), (0.20 * s, -0.10, 1.40)], 0.026, LEATHER2, sides=6))
    parts.append(patch(lambda u, v: skin((u - 0.5) * 0.92, 0.72 + 0.20 * v, 0.052), "a06a44", 12, 5))
    parts.append(tube([skin((u - 0.5) * 0.92, 0.92, 0.053) for u in [i / 8 for i in range(9)]], 0.012, LEATHER2, sides=5))
    # Pince et clou qui dépassent de la poche.
    parts.append(tube([skin(-0.24, 0.88, 0.052), skin(-0.24, 1.03, 0.060), skin(-0.16, 1.10, 0.060)], 0.018, "8d8a98", sides=6))
    parts.append(tube([skin(-0.10, 0.88, 0.052), skin(-0.12, 1.03, 0.060), skin(-0.22, 1.10, 0.066)], 0.018, "6f6c7c", sides=6))
    parts.append(tube([skin(0.22, 0.88, 0.052), skin(0.22, 1.05, 0.060)], 0.014, "c9c4d0", sides=6))
    parts.append(ball(skin(0.22, 1.06, 0.060), (0.034, 0.034, 0.014), "c9c4d0", u=10, v=6))
    # Trous de brûlure.
    for a, z, size in ((0.52, 0.68, 0.026), (-0.48, 0.50, 0.032), (0.12, 0.50, 0.020), (-0.62, 0.98, 0.022)):
        p = skin(a, z, 0.034)
        flat = Vector((p.x, p.y, 0)).normalized().to_track_quat("Z", "Y").to_matrix()
        parts.append(ball(p, (size, size * 0.8, 0.008), "2b1a14", turn=flat, u=10, v=6))
    # Élytres de basalte ; la braise court dans les fentes.
    parts += wings((0, -0.21, 0.86), (0.54, 0.38, 0.66), ("2b2230", "4a3440", "8a5a52"), 0.12, -0.06)
    parts.append(tube([(0, -0.545, 1.26), (0, -0.602, 0.92), (0, -0.565, 0.52)], 0.020, LAVA, sides=6))
    parts.append(tube([(0, -0.560, 1.20), (0, -0.618, 0.92), (0, -0.582, 0.60)], 0.009, HOT, sides=5))
    for s in (-1, 1):
        for path in (((0.05, -0.590, 1.10), (0.15, -0.585, 1.06), (0.20, -0.560, 0.98), (0.31, -0.515, 0.96)), ((0.05, -0.610, 0.80), (0.14, -0.590, 0.74), (0.24, -0.555, 0.76), (0.31, -0.505, 0.68))):
            parts.append(tube([(x * s, y - 0.012, z) for x, y, z in path], [0.016, 0.017, 0.013, 0.004], LAVA, sides=5))
    # Épaulières de métal martelé.
    for s in (-1, 1):
        parts.append(ball((0.47 * s, 0.0, 1.20), (0.19, 0.20, 0.17), "6f6c7c", keep=lambda p: p.z > -0.15, turn=rot(0, 0.45 * s)))
        for a in (-0.6, 0.2, 1.0):
            parts.append(ball(Vector((0.47 * s, 0, 1.20)) + rot(0, 0.45 * s) @ Vector((0.185 * math.sin(a) * s, 0.12, 0.10 + 0.05 * math.cos(a))), (0.022, 0.022, 0.022), "c9c4d0", u=8, v=6))
    # Le bras gauche, poing sur la hanche.
    parts.append(tube(curve((-0.46, 0.0, 1.16), (-0.86, 0.02, 0.92), (-0.50, 0.20, 0.66), 9), [0.115, 0.125, 0.130, 0.125, 0.122, 0.125, 0.128, 0.115, 0.09], SKIN))
    parts.append(tube([(-0.655, 0.115, 0.775), (-0.555, 0.175, 0.695)], [0.142, 0.146], LEATHER2, sides=12))
    parts.append(ball((-0.475, 0.225, 0.645), (0.115, 0.110, 0.105), SKIN2))
    group("Corps", parts)

    # Le bras droit et le marteau, posé sur l'épaule.
    parts = [tube(curve((0.46, 0.0, 1.16), (0.82, 0.06, 0.92), (0.66, 0.34, 1.02), 9), [0.115, 0.128, 0.134, 0.130, 0.126, 0.128, 0.130, 0.118, 0.09], SKIN)]
    parts.append(tube([(0.755, 0.19, 0.955), (0.70, 0.28, 0.985)], [0.146, 0.142], LEATHER2, sides=12))
    grip = Vector((0.655, 0.36, 1.04))
    way = Vector((0.10, -0.42, 0.90)).normalized()
    head = grip + way * 0.86
    parts.append(tube([grip - way * 0.24, grip + way * 0.30, head], [0.036, 0.034, 0.040], "6b412c", sides=8))
    parts.append(ball(grip, (0.118, 0.118, 0.112), SKIN2))
    for k in range(3):
        parts.append(tube([grip + way * (-0.05 + 0.05 * k) + Vector((0.02, 0.105, 0.01)), grip + way * (-0.05 + 0.05 * k) + Vector((-0.09, 0.06, 0.0))], 0.030, SKIN2, sides=7))
    side = way.cross(Vector((1, 0, 0))).normalized()
    parts.append(tube([head - side * 0.20, head - side * 0.17, head + side * 0.17, head + side * 0.20], [0.115, 0.138, 0.138, 0.115], "6f6c7c", sides=8, flat=True))
    parts.append(tube([head - side * 0.045, head + side * 0.045], 0.150, "4a4654", sides=8, flat=True))
    parts.append(ball(head + side * 0.203, (0.080, 0.080, 0.080), LAVA, u=10, v=8, keep=lambda p: True))
    group("Bras", parts, (0.46, 0.0, 1.16))

    parts = [ball(s_.HEAD_AT, s_.HEAD_R, SKIN, u=32, v=20)]
    def mask(u, v):
        a = (u - 0.5) * 2 * 1.45
        top = 1.56 - 0.06 * math.exp(-(a / 0.18) ** 2) - 0.13 * (abs(a) / 1.45) ** 3
        return s_.face(a, 1.27 + (top - 1.27) * v, 0.008)
    parts.append(patch(mask, "e0b08c", 40, 10))
    for s in (-1, 1):
        disc, on = eye(0.180 * s, 1.625, 0.12)
        parts += [disc(0, 0.112, BLACK), disc(1, 0.094, WHITE), disc(2, 0.056, "c9563f", -0.016 * s, -0.012), disc(2.8, 0.034, BLACK, -0.016 * s, -0.012), disc(3.6, 0.018, WHITE, 0.006, 0.012)]
        # Sourcil épais, qui rougeoie au bout.
        parts.append(tube([s_.on_head((0.055 + 0.075 * k) * s, 1.722 + 0.020 * k, 0.020) for k in range(4)], [0.030, 0.040, 0.036, 0.016], HORN, sides=8))
        parts.append(ball(s_.on_head(0.300 * s, 1.795, 0.018), (0.022, 0.020, 0.020), LAVA, u=8, v=6))
        # Les grandes mandibules du lucane, qui montent de chaque côté du museau, avec leurs dents.
        jaw = curve((0.26 * s, 0.38, 1.40), (0.78 * s, 0.86, 1.52), (0.32 * s, 0.86, 2.06), 14)
        sizes = [0.090, 0.092, 0.092, 0.090, 0.087, 0.083, 0.078, 0.073, 0.067, 0.060, 0.052, 0.042, 0.030, 0.006]
        parts.append(tube(jaw, sizes, HORN, sides=12))
        parts.append(tube([p + Vector((0.030 * s, 0.045, 0.018)) for p in jaw[2:12]], [0.018, 0.030, 0.034, 0.034, 0.032, 0.030, 0.027, 0.022, 0.016, 0.005], HORN2, sides=6))
        for i, size in ((6, 0.13), (9, 0.10), (11, 0.09)):
            a = Vector(jaw[i])
            parts.append(tube([a, a + Vector((-0.6 * size * s, 0.0, 0.20 * size)), a + Vector((-1.15 * size * s, -0.01, 0.55 * size))], [0.048, 0.034, 0.004], HORN, sides=8))
        parts.append(tube(curve((0.20 * s, 0.20, 1.92), (0.34 * s, 0.24, 2.10), (0.52 * s, 0.14, 2.10), 7), 0.018, BLACK, sides=6))
        for k in range(3):
            parts.append(ball((0.53 * s + 0.020 * k * s, 0.135, 2.115 - 0.045 * k), (0.055, 0.032, 0.024), LAVA, turn=rot(0, 0.4 * s), u=10, v=6))
    parts.append(ball(s_.on_head(0, 1.520, 0.018), (0.062, 0.045, 0.042), HORN))
    parts.append(tube([s_.on_head(x, 1.365 + 0.9 * x * x + 0.25 * x, 0.012) for x in (-0.11, -0.055, 0, 0.055, 0.11)], [0.006, 0.013, 0.014, 0.013, 0.006], BLACK, sides=5))
    # Traces de suie.
    for x, z, size in ((0.26, 1.46, 0.050), (0.31, 1.42, 0.030), (-0.24, 1.40, 0.034)):
        p = s_.on_head(x, z, 0.010)
        flat = (p - Vector(s_.HEAD_AT)).normalized().to_track_quat("Z", "Y").to_matrix()
        parts.append(ball(p, (size, size * 0.55, 0.008), "8a5f50", turn=flat, u=10, v=6))
    # Bandana noué derrière, lunettes de soudeur relevées dessus.
    tilt = rot(-0.12)
    c = Vector((0, 0.05, 1.83))
    parts.append(lathe([(0.0, 0.235), (0.16, 0.22), (0.30, 0.165), (0.395, 0.075), (0.425, -0.03), (0.418, -0.055)], c, "b8493f", tilt, 32, (1.16, 1.10)))
    parts.append(lathe([(0.420, -0.060), (0.438, -0.035), (0.428, 0.010), (0.410, 0.012)], c, "8a3230", tilt, 32, (1.16, 1.10)))
    for x, y in ((0.10, 0.20), (-0.16, 0.12), (0.22, -0.05), (-0.05, -0.18), (-0.26, -0.10)):
        parts.append(ball(c + tilt @ Vector((x, y, 0.240 - 1.0 * (x * x + y * y))), (0.030, 0.030, 0.012), "ffe08a", u=8, v=6))
    parts.append(ball((0, -0.415, 1.80), (0.060, 0.050, 0.050), "8a3230"))
    for a, b in (((0.03, -0.40, 1.77), (0.13, -0.50, 1.56)), ((-0.03, -0.40, 1.77), (-0.07, -0.53, 1.52))):
        parts.append(tube([a, tuple((Vector(a) + Vector(b)) / 2 + Vector((0, -0.02, 0.01))), b], [0.026, 0.050, 0.010], "b8493f", sides=7, squash=0.4))
    for s in (-1, 1):
        g = c + tilt @ Vector((0.135 * s, 0.440, 0.060))
        turn = tilt @ rot(0, 0, -0.32 * s) @ rot(-1.22)
        parts.append(lathe([(0.0, 0.05), (0.075, 0.05)], g, "4a8f8a", turn, 18))
        parts.append(lathe([(0.075, 0.046), (0.088, 0.066), (0.112, 0.055), (0.116, 0.0), (0.108, -0.04)], g, "4a4654", turn, 18))
        parts.append(ball(g + turn @ Vector((-0.024, 0.026, 0.054)), (0.022, 0.014, 0.006), "c8f0e4", turn=turn, u=8, v=6))
    parts.append(tube([c + tilt @ Vector((-0.06, 0.47, 0.065)), c + tilt @ Vector((0.06, 0.47, 0.065))], 0.024, "4a4654", sides=6))
    group("Tete", parts, (0, 0, 1.30))
    export("scarabraise.glb")


if __name__ == "__main__":
    wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["accueil", "ancien", "forgeron"]
    for one, make in (("accueil", greeter), ("ancien", elder), ("forgeron", smith)):
        if one in wanted:
            make()
