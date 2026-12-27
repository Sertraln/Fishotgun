"""Sculpte Scarabourg, le village des scarabées au pied du volcan, avec les outils de scarabee.py : trois maisons en
carapace, la cabane de Scarabosse dans sa coquille d'œuf, la forge, le lampadaire, l'enseigne, l'œuf et le phénix.
À relancer depuis godot/ si un modèle change :
blender --background --python tools/scarabourg.py [-- maisons cabane forge petits]
L'avant de chaque bâtiment regarde vers +Y ici, donc vers -Z dans Godot ; un mètre vaut un mètre."""
import math, os, random, sys
from mathutils import Vector, Matrix, noise

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from scarabee import ball, tube, lathe, patch, curve, group, export, reset, obj
from scarabees_village import rot, bloom
import bmesh

LAVA, HOT, NIGHT = "ff7a2a", "ffd257", "1a1520"
BASALT = ["4b434c", "5a505b", "40383f", "554a52"]
CLAY, CLAY2 = "e6c79c", "c9a271"
WOOD, WOOD2, WOOD3 = "8a5a3a", "6b412c", "a8734a"
IRON, IRON2, IRON3 = "6f6c7c", "4a4654", "a9a6b6"


def rock(at, size, color, seed=0, turn=None):
    """Un caillou taillé en facettes."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1)
    for w in bm.verts:
        p = w.co * (1 + 0.32 * noise.noise(w.co * 1.7 + Vector((seed * 3.1, seed, 0))))
        p = Vector((p.x * size[0], p.y * size[1], p.z * size[2]))
        w.co = (turn @ p if turn else p) + Vector(at)
    return obj(bm, color, True)


def box(at, size, color, turn=None, taper=1.0):
    """Une planche ou un bloc ; taper : le dessus par rapport au dessous."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for w in bm.verts:
        k = taper if w.co.z > 0 else 1.0
        p = Vector((w.co.x * size[0] * k, w.co.y * size[1] * k, w.co.z * size[2]))
        w.co = (turn @ p if turn else p) + Vector(at)
    return obj(bm, color, True)


def prism(at, r, h, color, sides=6, turn=0.0):
    """Un orgue de basalte."""
    x, y, z = at
    return tube([(x, y, z), (x, y, z + h - 0.06), (x, y, z + h)], [r, r * 0.97, r * 0.86], color, sides=sides, flat=True)


def footing(r, dice, gap=0.0):
    """Le tour de pierres au pied d'un mur, ouvert devant la porte."""
    parts = []
    n = int(r * 5.2)
    for k in range(n):
        a = math.tau * k / n
        if abs(math.atan2(math.sin(a), math.cos(a))) < gap:
            continue
        parts.append(rock((r * math.sin(a), r * math.cos(a), 0.12), (0.34 + 0.10 * dice.random(), 0.30, 0.26 + 0.12 * dice.random()), dice.choice(BASALT), k, rot(0, 0, -a)))
    return parts


def porthole(a, z, r_wall, size, frame=WOOD2, glow=HOT):
    """Une fenêtre ronde, allumée, posée sur un mur rond à l'angle a."""
    out = Vector((math.sin(a), math.cos(a), 0))
    flat = out.to_track_quat("Z", "Y").to_matrix()
    c = out * r_wall + Vector((0, 0, z))
    parts = [lathe([(0.0, 0.0), (size, 0.0)], c + out * 0.03, glow, flat, 18)]
    parts.append(lathe([(size * 0.92, -0.05), (size * 0.96, 0.08), (size * 1.22, 0.08), (size * 1.28, -0.05)], c, frame, flat, 18))
    for turn in (0.0, math.pi / 2):
        d = flat @ Vector((math.cos(turn), math.sin(turn), 0)) * size
        parts.append(tube([c - d + out * 0.05, c + d + out * 0.05], 0.035, frame, sides=5))
    # Le rebord et son pot de fleurs de braise.
    parts.append(box(c + out * 0.14 - Vector((0, 0, size * 1.28)), (size * 2.3, 0.26, 0.09), WOOD3, rot(0, 0, -a)))
    return parts


def door(r_wall, tall, wide, color, color2):
    """Une porte ronde du haut, en planches, avec son heurtoir en corne."""
    parts = []
    y = r_wall + 0.02
    arch = [(-wide, 0.0)] + [(-wide * math.cos(t), tall - wide + wide * math.sin(t)) for t in [math.pi * i / 14 for i in range(15)]] + [(wide, 0.0)]
    bm = bmesh.new()
    front = [bm.verts.new((x, y + 0.10, z)) for x, z in arch]
    bm.faces.new(front)
    parts.append(obj(bm, color, True))
    bm = bmesh.new()
    bm.faces.new([bm.verts.new((x, y + 0.095, z)) for x, z in reversed(arch)])
    parts.append(obj(bm, color, True))
    parts.append(tube([(x * 1.06, y + 0.06, z * 1.02) for x, z in arch], 0.11, color2, sides=8))
    for x in (-0.5, 0.0, 0.5):
        top = tall - wide + wide * math.sqrt(1 - x * x)
        parts.append(tube([(x * wide, y + 0.105, 0.03), (x * wide, y + 0.105, top - 0.03)], 0.016, color2, sides=4))
    for z in (tall * 0.26, tall * 0.62):
        parts.append(tube([(-wide * 0.95, y + 0.11, z), (wide * 0.30, y + 0.11, z)], 0.035, IRON2, sides=5))
    parts.append(ball((wide * 0.62, y + 0.15, tall * 0.44), (0.07, 0.07, 0.07), "ffc93c"))
    # Le paillasson.
    parts.append(box((0, y + 0.62, 0.03), (wide * 1.9, 0.75, 0.05), "b8493f"))
    parts.append(box((0, y + 0.62, 0.06), (wide * 1.6, 0.52, 0.02), "d8875a"))
    return parts


def shell(at, r, colors, spots=0, seed=1, split=0.05):
    """Un toit en carapace : deux élytres bombés qui descendent plus bas que le mur, leur reflet, leurs taches."""
    dark, mid, light = colors
    x, y, z = at
    parts = []
    dome = lambda s, a, k, puff: Vector((x + s * split + math.sin(a) * (r[0] + puff) * math.cos(k), y + math.cos(a) * (r[1] + puff) * math.cos(k), z + (r[2] + puff) * math.sin(k)))
    for s in (-1, 1):
        # Un élytre par côté : d'arrière (pi) à l'avant (0), la couture au milieu.
        lift = lambda a: -0.16 + 0.10 * math.sin(abs(a) * 3.0 + seed)
        parts.append(patch(lambda u, v, s=s: dome(s, s * math.pi * u, lift(math.pi * u) + (math.pi / 2 - lift(math.pi * u)) * v, 0.0), dark, 26, 12))
        parts.append(patch(lambda u, v, s=s: dome(s, s * math.pi * (1 - u), lift(math.pi * (1 - u)) + (math.pi / 2 - lift(math.pi * (1 - u))) * v, -0.10), "2b2230", 26, 6))
        # Le bord, ourlé.
        parts.append(tube([dome(s, s * math.pi * u, lift(math.pi * u), -0.02) for u in [i / 24 for i in range(25)]], 0.085, mid, sides=7))
        for inset, col, low, high, wide in ((0.012, mid, 0.42, 1.05, 0.62), (0.022, light, 0.66, 0.96, 0.24)):
            parts.append(patch(lambda u, v, s=s, low=low, high=high, wide=wide, inset=inset: dome(s, s * (0.95 + (u - 0.5) * wide * (1 - 0.5 * abs(2 * v - 1))), low + (high - low) * v, inset), col, 12, 6))
    parts.append(tube([dome(0, 0, k, 0.0) if k < math.pi / 2 else dome(0, math.pi, math.pi - k, 0.0) for k in [-0.10 + (math.pi + 0.2) * i / 24 for i in range(25)]], 0.075, NIGHT, sides=6))
    dice = random.Random(seed)
    for k in range(spots):
        s = 1 if k % 2 else -1
        a, h = s * (0.5 + 2.2 * dice.random()), 0.12 + 0.75 * dice.random()
        p = dome(s, a, h, 0.0)
        n = Vector(((p.x - x) / r[0] ** 2, (p.y - y) / r[1] ** 2, (p.z - z) / r[2] ** 2)).normalized()
        size = 0.24 + 0.20 * dice.random()
        parts.append(ball(p, (size, size, 0.05), NIGHT, turn=n.to_track_quat("Z", "Y").to_matrix(), u=14, v=6))
    return parts


def feelers(z, y, color, spread=0.9, tall=1.0):
    """Deux antennes sur le toit, une lanterne au bout de chacune."""
    parts = []
    for s in (-1, 1):
        line = curve((0.30 * s, y, z), (0.55 * s, y + 0.35, z + tall), ((0.55 + spread) * s, y + 0.55, z + tall * 0.62), 9)
        parts.append(tube(line, 0.065, NIGHT, sides=7))
        end = Vector(line[-1])
        parts.append(ball(end - Vector((0, 0, 0.13)), (0.16, 0.16, 0.18), color, u=12, v=8))
        parts.append(lathe([(0.0, 0.10), (0.13, 0.06), (0.15, 0.0)], end - Vector((0, 0, 0.05)), IRON2, None, 12))
    return parts


def chimney(at, tall, r=0.26):
    x, y, z = at
    parts = [tube([(x, y, z), (x, y, z + tall * 0.6), (x + 0.12, y, z + tall)], [r, r * 0.95, r * 0.9], IRON2, sides=10)]
    parts.append(tube([(x + 0.12, y, z + tall - 0.06), (x + 0.12, y, z + tall + 0.08)], r * 1.2, IRON, sides=10))
    for k in (0.25, 0.55):
        parts.append(tube([(x, y, z + tall * k), (x, y, z + tall * k + 0.07)], r * 1.1, IRON, sides=10))
    return parts


def house(name, colors, spots, seed, paint_, dress):
    """Une maison ronde : mur d'argile, toit en carapace, porte et hublots allumés."""
    reset()
    dice = random.Random(seed)
    R = 2.15
    parts = footing(R + 0.05, dice, 0.34)
    parts.append(lathe([(R + 0.04, 0.0), (R + 0.02, 0.5), (R - 0.06, 1.3), (R - 0.12, 2.0)], (0, 0, 0), CLAY, None, 40))
    parts.append(lathe([(R + 0.055, 0.34), (R + 0.06, 0.46), (R + 0.035, 0.50)], (0, 0, 0), CLAY2, None, 40))
    parts += door(R, 1.72, 0.56, paint_, WOOD2)
    parts += porthole(1.05, 1.12, R - 0.03, 0.34)
    parts += porthole(-1.05, 1.12, R - 0.03, 0.34)
    parts += porthole(math.pi, 1.15, R - 0.03, 0.30)
    # Le toit dépasse d'un auvent au-dessus de la porte.
    parts += shell((0, 0, 1.78), (2.72, 2.80, 1.95), colors, spots, seed)
    parts += feelers(3.42, 0.95, HOT)
    parts += chimney((1.05, -1.05, 2.9), 1.15)
    if dress == "linge":
        # Une corde à linge, trois chaussettes par scarabée.
        parts.append(tube([(-2.5, 0.5, 0), (-2.75, 0.9, 1.9)], 0.06, WOOD2, sides=6))
        parts.append(tube([(-2.75, 0.9, 1.85), (-3.3, 2.2, 1.62), (-3.75, 3.4, 1.85)], 0.018, "f2e2b8", sides=4))
        parts.append(tube([(-3.75, 3.4, 0), (-3.75, 3.4, 1.95)], 0.06, WOOD2, sides=6))
        for k, col in enumerate(("e8553f", "fff4d8", "3fae8a", "ffb03c", "8a6592")):
            t = 0.14 + 0.18 * k
            x, y, z = -2.75 - 1.0 * t, 0.9 + 2.5 * t, 1.80 - 0.62 * t * (1 - t) * 1.5
            parts.append(tube([(x, y, z), (x, y, z - 0.30), (x - 0.05, y + 0.15, z - 0.40)], [0.075, 0.075, 0.055], col, sides=7, squash=0.5))
    elif dress == "tonneaux":
        for x, y, s in ((-2.55, 0.75, 1.0), (-2.75, -0.05, 0.8)):
            parts.append(lathe([(0.30 * s, 0.0), (0.38 * s, 0.35 * s), (0.30 * s, 0.72 * s), (0.0, 0.70 * s)], (x, y, 0), WOOD, None, 16))
            for z in (0.16, 0.54):
                parts.append(lathe([(0.365 * s, (z - 0.03) * s), (0.385 * s, z * s), (0.365 * s, (z + 0.03) * s)], (x, y, 0), IRON2, None, 16))
        parts += [rock((-2.5, 0.72, 0.80), (0.16, 0.15, 0.13), "e8a02c", 4), rock((-2.68, 0.85, 0.79), (0.13, 0.13, 0.11), "d8483f", 5), rock((-2.58, 0.92, 0.78), (0.12, 0.13, 0.11), "e8a02c", 6)]
    elif dress == "jardin":
        # Des cactus en pot : c'est ce qui tient le mieux ici.
        for x, y, s in ((2.55, 0.65, 1.0), (2.75, -0.15, 0.75), (-2.60, 0.55, 0.85)):
            parts.append(lathe([(0.0, 0.0), (0.20 * s, 0.0), (0.28 * s, 0.34 * s), (0.30 * s, 0.40 * s), (0.25 * s, 0.40 * s), (0.22 * s, 0.34 * s), (0.0, 0.34 * s)], (x, y, 0), "c9563f", None, 14))
            parts.append(ball((x, y, 0.62 * s), (0.19 * s, 0.19 * s, 0.34 * s), "4f9a5e", u=12, v=9))
            parts.append(tube(curve((x, y, 0.62 * s), (x + 0.34 * s, y, 0.58 * s), (x + 0.32 * s, y, 0.90 * s), 6), 0.075 * s, "4f9a5e", sides=7))
            parts += bloom((x, y, 0.98 * s), (0, 0.2, 1), 0.10 * s, "ff8fb1")
    group("Maison", parts)
    export(name)


def egg_point(a, k, r):
    """Surface d'un œuf debout."""
    s = math.sin(k)
    return Vector((math.sin(a) * r[0] * math.cos(k) * (1 - 0.16 * s), math.cos(a) * r[1] * math.cos(k) * (1 - 0.16 * s), r[2] * s))


def shack():
    """La cabane de l'ancien : une énorme coquille cassée, rafistolée de planches, et un nid tout prêt devant."""
    reset()
    dice = random.Random(5)
    lean = rot(0.05, -0.13)
    r = (2.15, 2.10, 2.75)
    base = Vector((0, 0, 1.25))
    parts = footing(2.05, dice, 0.36)
    jag = lambda a: 0.62 + 0.20 * abs(((a * 9 / math.tau) % 1.0) * 2 - 1) + 0.10 * math.sin(a * 2 + 1)
    at = lambda a, k, puff: base + lean @ egg_point(a, k, (r[0] + puff, r[1] + puff, r[2] + puff))
    parts.append(patch(lambda u, v: at(math.tau * u, -0.52 + (jag(math.tau * u) + 0.52) * v, 0.0), "ffe9c4", 72, 14))
    parts.append(patch(lambda u, v: at(math.tau * (1 - u), -0.52 + (jag(math.tau * (1 - u)) + 0.52) * v, -0.10), "e0b98a", 72, 8))
    parts.append(tube([at(math.tau * u, jag(math.tau * u), -0.05) for u in [i / 72 for i in range(73)]], 0.055, "f2d2a4", sides=5))
    for k in range(17):
        a, h, size = dice.random() * math.tau, -0.32 + 0.85 * dice.random(), 0.12 + 0.16 * dice.random()
        if abs(math.atan2(math.sin(a), math.cos(a))) < 0.42 and h < 0.35:
            continue
        p = at(a, h, 0.0)
        n = (p - base).normalized().to_track_quat("Z", "Y").to_matrix()
        parts.append(ball(p, (size, size * 1.2, 0.035), "f0702c", turn=n, u=12, v=6))
        parts.append(ball(p + (p - base).normalized() * 0.018, (size * 0.5, size * 0.6, 0.035), "ffc93c", turn=n, u=10, v=6))
    # Un toit de planches et de plumes, posé sur la cassure.
    for k in range(11):
        a = math.tau * k / 11 + 0.2
        out = Vector((math.sin(a), math.cos(a), 0))
        top = base + lean @ Vector((0, 0, 3.35)) + out * 0.18
        low = base + lean @ (out * 2.15 + Vector((0, 0, 1.55 + 0.12 * math.sin(k * 2.3))))
        parts.append(tube([low + out * 0.35 - Vector((0, 0, 0.16)), top], [0.30, 0.10], (WOOD, WOOD2, WOOD3)[k % 3], sides=4, flat=True, squash=0.28))
    peak = base + lean @ Vector((0, 0, 3.35))
    for k in range(7):
        a = math.tau * k / 7
        out = Vector((math.sin(a) * 0.5, math.cos(a) * 0.5, 1)).normalized()
        parts.append(tube([peak, peak + out * 0.40, peak + out * 0.72, peak + out * 0.98 + Vector((math.sin(a), math.cos(a), -0.4)) * 0.12], [0.03, 0.13, 0.10, 0.01], ("e2542a", "ffa62e", "c9312a")[k % 3], sides=6, squash=0.35))
    parts += door(2.0, 1.55, 0.55, "7a6f8f", WOOD2)
    parts += porthole(1.15, 1.35, 2.06, 0.30, WOOD2, "ffa62e")
    parts += porthole(-1.25, 1.65, 2.10, 0.24, WOOD2, "ffa62e")
    # Des rustines : planches clouées sur les fentes.
    for a, h, turn in ((0.72, 0.42, 0.5), (-0.62, 0.30, -0.4), (2.4, 0.15, 0.2)):
        p = at(a, h, 0.04)
        n = (p - base).normalized().to_track_quat("Y", "Z").to_matrix()
        for s in (-0.13, 0.13):
            parts.append(box(p + n @ Vector((0, 0, s)), (0.95, 0.06, 0.19), WOOD3 if s > 0 else WOOD, n @ rot(0, turn)))
    # Le tuyau de poêle, plié deux fois.
    parts.append(tube([at(2.6, 0.35, 0.0), at(2.6, 0.35, 0.55), at(2.6, 0.35, 0.60) + Vector((0, 0, 0.9)), at(2.6, 0.35, 0.85) + Vector((0, 0, 1.15)), at(2.6, 0.35, 0.85) + Vector((0, 0, 1.75))], 0.17, IRON2, sides=9))
    group("Cabane", parts)
    export("cabane_scarabosse.glb")


def nest():
    """Un nid de branches brûlées et de braises : devant la cabane, dans l'arbre et sur le nuage."""
    reset()
    dice = random.Random(9)
    parts = [lathe([(0.0, 0.05), (0.55, 0.07), (0.78, 0.24), (0.86, 0.40)], (0, 0, 0), "4a332e", None, 20)]
    for k in range(46):
        a, z = math.tau * k / 46 * 2, 0.08 + 0.34 * (k / 46)
        r = 0.70 + 0.24 * (k / 46) + 0.05 * dice.random()
        side = Vector((math.cos(a), math.sin(a), 0))
        along = Vector((-math.sin(a), math.cos(a), 0.45 * (dice.random() - 0.5)))
        parts.append(tube([side * r - along * 0.36, side * (r + 0.07) + Vector((0, 0, 0.03)), side * r + along * 0.36], [0.030, 0.045, 0.015], dice.choice(["3a2f33", "5b4038", "6b412c", "4a332e"]), sides=5, flat=True))
        parts[-1].data.transform(Matrix.Translation((0, 0, z)))
    for k in range(9):
        a, r = dice.random() * math.tau, 0.55 * math.sqrt(dice.random())
        parts.append(rock((r * math.cos(a), r * math.sin(a), 0.13), (0.11, 0.10, 0.07), LAVA if k % 3 else HOT, k))
    for k in range(5):
        a = 1.1 * k + 0.4
        base = Vector((0.80 * math.cos(a), 0.80 * math.sin(a), 0.38))
        out = Vector((math.cos(a), math.sin(a), 0.8)).normalized()
        parts.append(tube([base, base + out * 0.18, base + out * 0.32, base + out * 0.44], [0.015, 0.060, 0.046, 0.005], ("e2542a", "ffa62e", "c9312a")[k % 3], sides=6, squash=0.35))
    group("Nid", parts)
    export("nid.glb")


def forge():
    """La forge : un auvent en carapace noire sur quatre orgues, le four, l'enclume, le soufflet, l'eau et le charbon."""
    reset()
    dice = random.Random(3)
    parts = []
    # Sol dallé.
    for k in range(26):
        a, r = k * 2.4, 0.62 * math.sqrt(k + 0.5)
        x, y = r * math.cos(a), r * math.sin(a)
        parts.append(tube([(x, y, -0.05), (x, y, 0.07)], [0.40, 0.37], dice.choice(BASALT), sides=6, flat=True))
    # Quatre piliers en faisceaux d'orgues.
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = 2.55 * sx, 2.0 * sy
            for i, (dx, dy, h) in enumerate(((0, 0, 2.72 if sy > 0 else 2.92), (0.30, 0.10, 1.1), (-0.26, 0.18, 0.75), (0.05, -0.30, 1.45), (-0.18, -0.24, 0.45))):
                parts.append(prism((x + dx, y + dy, 0), 0.23, h, BASALT[i % 4]))
    parts += shell((0, -0.1, 2.62), (3.35, 2.95, 1.35), ("2f2530", "4a3440", "7a4a4c"), 0, 2)
    # La braise passe par les fentes du toit.
    dome = lambda a, k, puff: Vector((math.sin(a) * (3.35 + puff) * math.cos(k), -0.1 + math.cos(a) * (2.95 + puff) * math.cos(k), 2.62 + (1.35 + puff) * math.sin(k)))
    for s in (-1, 1):
        for start, bend in ((0.45, 0.10), (1.15, -0.13), (2.1, 0.12)):
            line = [dome(s * (start + bend * math.sin(i * 1.9)), 0.06 + 0.19 * i, 0.02) for i in range(7)]
            parts.append(tube(line, [0.02, 0.055, 0.045, 0.060, 0.045, 0.035, 0.01], LAVA, sides=5))
            parts.append(tube([p + Vector((0, 0, 0.03)) for p in line[1:6]], [0.008, 0.022, 0.028, 0.020, 0.006], HOT, sides=4))
    # Le four, au fond : une gueule ronde et sa cheminée.
    parts.append(lathe([(1.18, 0.0), (1.22, 0.5), (1.05, 1.25), (0.70, 1.85), (0.46, 2.3)], (0, -1.45, 0), "6d5a58", None, 18, (1.0, 0.86)))
    for k in range(34):
        a, z = 0.62 * k, 0.14 + 0.048 * k
        rr = 1.22 - 0.10 * z - 0.16 * max(0.0, z - 0.9)
        if abs(math.sin(a / 2)) < 0.36 and z < 1.35:
            continue
        parts.append(rock((rr * math.sin(a), -1.45 + 0.86 * rr * math.cos(a), z), (0.24, 0.16, 0.15), dice.choice(["7d6a66", "8d7872", "655350", "57484c"]), k, rot(0, 0, -a)))
    parts.append(ball((0, -0.52, 0.78), (0.52, 0.14, 0.46), LAVA, u=20, v=12))
    parts.append(ball((0, -0.44, 0.70), (0.36, 0.12, 0.30), HOT, u=16, v=10))
    parts.append(tube([(0.60 * math.cos(t), -0.42, 0.72 + 0.60 * math.sin(t)) for t in [-0.35 + (math.pi + 0.7) * i / 16 for i in range(17)]], 0.135, "4b3f45", sides=7, flat=True))
    parts.append(tube([(0, -1.45, 2.1), (0, -1.45, 4.5), (0, -1.45, 5.3)], [0.50, 0.42, 0.38], "5a4a4c", sides=10, flat=True))
    parts.append(tube([(0, -1.45, 5.22), (0, -1.45, 5.45)], 0.50, IRON2, sides=10))
    for z in (4.35, 4.85):
        parts.append(tube([(0, -1.45, z), (0, -1.45, z + 0.09)], 0.46, IRON, sides=10))
    # Le lit de charbon, à droite du four : c'est chaud, et on n'y regarde jamais.
    parts.append(box((1.72, -1.35, 0.26), (1.35, 1.15, 0.52), "655350"))
    parts.append(box((1.72, -1.35, 0.53), (1.18, 0.98, 0.06), NIGHT))
    for k in range(30):
        x, y = 1.72 + 0.52 * (2 * dice.random() - 1), -1.35 + 0.42 * (2 * dice.random() - 1)
        # Un creux au milieu : la place de l'œuf (scripts/phoenix.gd).
        if (x - 1.72) ** 2 + (y + 1.30) ** 2 < 0.055:
            continue
        parts.append(rock((x, y, 0.60 + 0.07 * dice.random()), (0.13, 0.12, 0.10), dice.choice(["2b2230", "3a2f33", LAVA, "c9452a"]), k))
    # Le soufflet.
    parts.append(box((-1.70, -1.55, 0.35), (0.16, 0.55, 0.70), WOOD2))
    for k, (z, w) in enumerate(((0.78, 0.36), (0.86, 0.42), (0.94, 0.45), (1.02, 0.42), (1.10, 0.36))):
        parts.append(ball((-1.65, -1.45, z), (0.62, w, 0.055), "a8432f" if k % 2 else "8a3230", u=18, v=6))
    for z in (0.72, 1.17):
        parts.append(ball((-1.65, -1.45, z), (0.68, 0.46, 0.045), WOOD3, u=18, v=6))
    parts.append(tube([(-2.25, -1.45, 1.18), (-2.62, -1.45, 1.34)], 0.045, WOOD2, sides=6))
    parts.append(tube([(-1.05, -1.45, 0.92), (-0.70, -1.40, 0.82)], [0.14, 0.07], IRON2, sides=8))
    # Le tonneau d'eau et sa pince.
    parts.append(lathe([(0.40, 0.0), (0.50, 0.42), (0.42, 0.88), (0.36, 0.88), (0.36, 0.76), (0.0, 0.76)], (-2.05, 0.45, 0), WOOD, None, 18))
    for z in (0.18, 0.66):
        parts.append(lathe([(0.47, z - 0.04), (0.505, z), (0.47, z + 0.04)], (-2.05, 0.45, 0), IRON2, None, 18))
    parts.append(ball((-2.05, 0.45, 0.775), (0.35, 0.35, 0.02), "6fd0dc", u=16, v=6))
    parts.append(tube([(-1.95, 0.55, 0.55), (-1.75, 0.62, 1.25)], 0.028, IRON3, sides=6))
    parts.append(tube([(-2.02, 0.60, 0.55), (-1.95, 0.70, 1.26)], 0.028, IRON3, sides=6))
    # L'enclume sur sa souche, devant le four.
    parts.append(lathe([(0.52, 0.0), (0.44, 0.12), (0.42, 0.42), (0.0, 0.42)], (0.0, 0.62, 0), WOOD2, None, 14))
    parts.append(box((0, 0.62, 0.52), (0.56, 0.36, 0.20), IRON2, None, 0.62))
    parts.append(box((0, 0.62, 0.68), (0.34, 0.22, 0.18), IRON2))
    parts.append(box((0.02, 0.62, 0.84), (0.80, 0.34, 0.18), IRON))
    parts.append(tube([(-0.38, 0.62, 0.85), (-0.60, 0.62, 0.89), (-0.80, 0.62, 0.92)], [0.15, 0.10, 0.02], IRON, sides=8))
    parts.append(box((0.02, 0.62, 0.935), (0.76, 0.30, 0.015), IRON3))
    # Le râtelier, à droite : pinces, marteaux, et une lame ratée.
    for y in (0.15, 1.45):
        parts.append(tube([(2.35, y, 0), (2.35, y, 1.55)], 0.06, WOOD2, sides=6))
    for z in (0.85, 1.45):
        parts.append(tube([(2.35, 0.05, z), (2.35, 1.55, z)], 0.045, WOOD, sides=6))
    for k, y in enumerate((0.32, 0.62, 0.92, 1.22)):
        parts.append(tube([(2.27, y, 1.48), (2.24, y, 0.62)], 0.030, WOOD3 if k % 2 else IRON3, sides=6))
        parts.append(box((2.24, y, 0.60), (0.12, 0.30 if k % 2 else 0.10, 0.15 if k % 2 else 0.24), IRON if k % 2 else IRON2))
    # L'enseigne : un marteau, pendu devant.
    parts.append(tube([(0, 2.78, 2.86), (0, 2.80, 2.52)], 0.025, IRON2, sides=5))
    parts.append(tube([(-0.32, 2.80, 2.30), (0.32, 2.80, 2.62)], 0.045, WOOD3, sides=6))
    parts.append(box((0.27, 2.80, 2.60), (0.20, 0.22, 0.42), IRON, rot(0, -0.46)))
    group("Forge", parts)
    export("forge.glb")


def small():
    """Lampadaire, enseigne du village, œuf, phénix."""
    reset()
    parts = [prism((0, 0, 0), 0.24, 0.30, BASALT[0]), prism((0.22, 0.10, 0), 0.16, 0.18, BASALT[1])]
    line = curve((0, 0, 0.2), (0, 0.05, 2.9), (0.0, 0.85, 2.72), 12)
    parts.append(tube(line, [0.075] * 6 + [0.068, 0.062, 0.056, 0.050, 0.044, 0.038], NIGHT, sides=8))
    end = Vector(line[-1])
    parts.append(tube([end, end - Vector((0, 0, 0.16))], 0.016, IRON2, sides=4))
    parts.append(lathe([(0.0, 0.05), (0.17, -0.03), (0.21, -0.10)], end - Vector((0, 0, 0.16)), IRON2, None, 12))
    parts.append(ball(end - Vector((0, 0, 0.40)), (0.18, 0.18, 0.20), "ffb84a", u=14, v=10))
    parts.append(ball(end - Vector((0, 0, 0.41)), (0.105, 0.19, 0.12), HOT, u=12, v=8))
    parts.append(lathe([(0.10, 0.0), (0.13, -0.05), (0.0, -0.09)], end - Vector((0, 0, 0.56)), IRON2, None, 12))
    group("Lampe", parts)
    export("lampe_scarabee.glb")

    # L'arche : deux grandes mandibules de basalte, et la planche entre les deux (le nom est écrit par le jeu).
    reset()
    parts = []
    for s in (-1, 1):
        for i, (dx, dy, h) in enumerate(((0, 0, 1.4), (0.40, 0.12, 0.8), (-0.34, 0.20, 0.55), (0.10, -0.38, 0.95))):
            parts.append(prism((3.1 * s + dx, dy, 0), 0.30, h, BASALT[i % 4]))
        jaw = curve((3.1 * s, 0, 0.9), (4.4 * s, 0, 3.6), (0.85 * s, 0, 4.75), 16)
        parts.append(tube(jaw, [0.34, 0.36, 0.37, 0.37, 0.36, 0.35, 0.33, 0.31, 0.29, 0.27, 0.24, 0.21, 0.17, 0.13, 0.08, 0.01], "38222c", sides=12))
        parts.append(tube([p + Vector((0.10 * s, 0.17, 0.12)) for p in jaw[2:13]], [0.03, 0.09, 0.11, 0.11, 0.10, 0.10, 0.09, 0.08, 0.06, 0.04, 0.01], "6b3d42", sides=6))
        for i, size in ((9, 0.55), (11, 0.42)):
            a = Vector(jaw[i])
            parts.append(tube([a, a + Vector((-0.35 * size * s, 0, -0.55 * size)), a + Vector((-0.30 * size * s, 0, -1.1 * size))], [0.17, 0.11, 0.01], "38222c", sides=8))
        parts.append(tube([(1.55 * s, 0, 4.18), (1.45 * s, 0, 3.62)], 0.035, "e0b36a", sides=5))
    for k, z in enumerate((3.18, 3.52)):
        parts.append(box((0, 0, z), (3.7 - 0.25 * k, 0.12, 0.33), WOOD3 if k else WOOD, rot(0, 0.012 * (1 - 2 * k))))
    for x in (-1.45, 1.45):
        parts.append(box((x, 0.02, 3.35), (0.14, 0.17, 0.80), WOOD2))
    group("Arche", parts)
    export("arche_scarabourg.glb")

    # L'œuf de phénix : crème, tacheté de braise, une fêlure qui luit.
    reset()
    r = (0.30, 0.30, 0.40)
    parts = [patch(lambda u, v: egg_point(math.tau * u, -math.pi / 2 + math.pi * v, r), "ffe9c4", 28, 18)]
    dice = random.Random(2)
    for k in range(13):
        a, h, size = k * 2.4, -0.9 + 1.9 * (k / 12), 0.045 + 0.04 * dice.random()
        p = egg_point(a, h, r)
        n = p.normalized().to_track_quat("Z", "Y").to_matrix()
        parts.append(ball(p, (size, size * 1.2, 0.012), "f0702c", turn=n, u=10, v=6))
        parts.append(ball(p + p.normalized() * 0.006, (size * 0.5, size * 0.6, 0.012), "ffc93c", turn=n, u=8, v=6))
    parts.append(tube([egg_point(0.25 * ((i % 2) * 2 - 1), -0.35 + 0.17 * i, (0.303, 0.303, 0.404)) for i in range(6)], [0.004, 0.013, 0.015, 0.014, 0.011, 0.003], LAVA, sides=5))
    group("Oeuf", parts, (0, 0, 0))
    export("oeuf_phenix.glb")

    # Le petit phénix : tout rond, trois plumes sur la tête, une queue de comète.
    reset()
    parts = [ball((0, 0, 0.30), (0.25, 0.27, 0.26), "f0702c", u=22, v=14)]
    parts.append(ball((0, 0.075, 0.26), (0.19, 0.21, 0.20), "ffc96a", u=18, v=12))
    parts.append(ball((0, 0.09, 0.56), (0.20, 0.19, 0.18), "f58a3c", u=20, v=14))
    for s in (-1, 1):
        parts.append(ball((0.085 * s, 0.245, 0.585), (0.050, 0.030, 0.056), NIGHT, u=12, v=8))
        parts.append(ball((0.075 * s, 0.272, 0.605), (0.018, 0.010, 0.020), "fff9ea", u=8, v=6))
        parts.append(ball((0.135 * s, 0.215, 0.525), (0.034, 0.018, 0.022), "ffd98a", u=8, v=6))
        parts.append(tube([(0.09 * s, 0.03, 0.10), (0.09 * s, 0.05, 0.02), (0.09 * s, 0.14, 0.012)], [0.024, 0.022, 0.016], "ffc93c", sides=6))
    parts.append(tube([(0, 0.255, 0.555), (0, 0.325, 0.535), (0, 0.350, 0.505)], [0.046, 0.030, 0.004], "ffc93c", sides=7))
    for k, (x, lean) in enumerate(((-0.05, -0.45), (0.0, 0.0), (0.05, 0.45))):
        up = Vector((math.sin(lean), -0.25, math.cos(lean))).normalized()
        a = Vector((x, 0.06, 0.70))
        parts.append(tube([a, a + up * 0.11, a + up * 0.20, a + up * (0.30 if k == 1 else 0.24)], [0.020, 0.046, 0.034, 0.003], ("e2542a", HOT, "e2542a")[k], sides=6, squash=0.5))
    for k in range(5):
        a = (k - 2) * 0.32
        out = Vector((math.sin(a), -math.cos(a), 0.55)).normalized()
        b = Vector((0, -0.20, 0.30))
        parts.append(tube([b, b + out * 0.22, b + out * 0.42, b + out * 0.60 + Vector((0, 0, 0.06))], [0.030, 0.062, 0.050, 0.004], ("c9312a", "ffa62e", HOT, "ffa62e", "c9312a")[k], sides=6, squash=0.4))
    group("Corps", parts)
    for s, name in ((-1, "AileG"), (1, "AileD")):
        parts = []
        root = Vector((0.20 * s, 0.02, 0.40))
        for k in range(4):
            a = 0.10 + 0.34 * k
            out = Vector((math.cos(a) * s, -0.35 * math.sin(a), -math.sin(a) * 0.75)).normalized()
            size = 0.52 - 0.07 * k
            parts.append(tube([root, root + out * size * 0.45, root + out * size * 0.8, root + out * size], [0.050, 0.070, 0.050, 0.004], ("ffd257", "ffa62e", "f0702c", "c9312a")[k], sides=7, squash=0.35))
        group(name, parts, tuple(root))
    export("phenix.glb")


if __name__ == "__main__":
    wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["maisons", "cabane", "forge", "petits"]
    if "maisons" in wanted:
        house("maison_scarabee_a.glb", ("b8372c", "e2604a", "ffb09a"), 9, 1, "3fae8a", "linge")
        house("maison_scarabee_b.glb", ("1f7a74", "3fae9e", "b4ecd8"), 0, 2, "c9563f", "tonneaux")
        house("maison_scarabee_c.glb", ("c9791c", "f3b13a", "ffe59a"), 6, 3, "5361a6", "jardin")
    if "cabane" in wanted:
        shack()
        nest()
    if "forge" in wanted:
        forge()
    if "petits" in wanted:
        small()
