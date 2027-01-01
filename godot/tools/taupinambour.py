"""Sculpte la Mine : entrées, taupinières, chevalement, wagons, rails, cristaux d'argent, étais, lampes, la Grande Boîte ;
et les arches des passages, une par zone. Mêmes outils et même sens que scarabourg.py.
À relancer depuis godot/ si un modèle change :
blender --background --python tools/taupinambour.py [-- mine objets arches bache grotte]"""
import math, os, random, sys
from mathutils import Vector, Matrix

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from scarabee import ball, tube, lathe, patch, curve, group, export, reset, obj
from scarabees_village import rot
from scarabourg import rock, box, LAVA, HOT, BASALT
from byzzance import put, frame, arch_door, drip
import bmesh

STONE = ["6d7890", "7f8aa3", "5c667e", "909bb4"]
WOOD, WOOD2, WOOD3 = "8a5c38", "5c3a24", "ab7a4c"
EARTH, EARTH2, EARTH3 = "7a5236", "63412b", "93674a"
SILVER, SILVER2, SILVER3 = "cfdbe8", "f4faff", "9fb2c8"
IRON, IRON2, RUST = "7c8494", "4f5666", "a5603c"
LIGHT, NIGHT, RED, GOLD = "ffe08a", "171420", "c8412f", "f2b63a"


def lantern(at, s=1.0):
    x, y, z = at
    return [tube([(x, y, z), (x, y, z - 0.16 * s)], 0.02 * s, IRON2, sides=4), lathe([(0.0, 0.0), (0.13 * s, -0.05 * s), (0.15 * s, -0.10 * s)], (x, y, z - 0.14 * s), IRON2, None, 8),
            ball((x, y, z - 0.38 * s), (0.12 * s, 0.12 * s, 0.17 * s), LIGHT, u=10, v=8), lathe([(0.14 * s, 0.0), (0.12 * s, -0.06 * s), (0.0, -0.06 * s)], (x, y, z - 0.52 * s), IRON2, None, 8)]


def crystals(at, s, seed, n=6):
    """Un bouquet d'argent."""
    dice, parts = random.Random(seed), []
    for k in range(n):
        a = math.tau * k / n
        r, h = (0.0 if k == 0 else 0.32) * s, (1.25 if k == 0 else 0.45 + 0.5 * dice.random()) * s
        way = Vector((math.cos(a) * 0.55, math.sin(a) * 0.55, 1)).normalized() if k else Vector((0.1, 0, 1)).normalized()
        b = Vector(at) + Vector((r * math.cos(a), r * math.sin(a), -0.08 * s))
        w = (0.20 if k == 0 else 0.13) * s
        parts.append(tube([b, b + way * h * 0.75, b + way * h], [w, w * 0.95, 0.01], (SILVER, SILVER2, SILVER3)[k % 3], sides=5, flat=True))
    return parts


def rails(y0, y1, z=0.0, x=0.0):
    parts = []
    n = max(1, round((y1 - y0) / 0.7))
    for k in range(n):
        parts.append(box((x, y0 + (y1 - y0) * (k + 0.5) / n, z + 0.05), (1.65, 0.24, 0.11), (WOOD, WOOD2)[k % 2], rot(0, 0, 0.04 * math.sin(k * 5))))
    for s in (-0.52, 0.52):
        parts.append(box((x + s, (y0 + y1) / 2, z + 0.16), (0.09, y1 - y0, 0.13), IRON))
        parts.append(box((x + s, (y0 + y1) / 2, z + 0.23), (0.15, y1 - y0, 0.04), "a7afbf"))
    return parts


def wagon(load, seed=1):
    dice = random.Random(seed)
    parts = [box((0, 0, 0.86), (1.25, 1.7, 0.86), RUST, None, 1.22), box((0, 0, 1.30), (1.36, 1.86, 0.04), NIGHT)]
    for z, k in ((1.31, 1.22), (0.90, 1.12)):
        for s in (-1, 1):
            parts.append(box((s * 0.625 * k, 0, z), (0.09, 1.7 * k, 0.10), IRON2))
            parts.append(box((0, s * 0.85 * k, z), (1.25 * k + 0.09, 0.09, 0.10), IRON2))
    parts.append(box((0, 0, 0.40), (0.95, 1.6, 0.12), IRON2))
    for s in (-1, 1):
        for y in (-0.5, 0.5):
            parts.append(lathe([(0.0, -0.06), (0.24, -0.06), (0.24, 0.04), (0.08, 0.06), (0.0, 0.06)], (s * 0.56, y, 0.44), IRON, rot(0, math.pi / 2), 14))
    if load:
        for k in range(12):
            a, r = k * 2.4, 0.62 * math.sqrt((k + 0.5) / 12)
            parts.append(rock((r * math.cos(a) * 0.9, r * math.sin(a) * 1.15, 1.36 + 0.26 * (1 - r)), (0.24 + 0.08 * dice.random(),) * 3, dice.choice([SILVER, STONE[1], SILVER2, STONE[3]]), k))
        parts += crystals((0.1, 0.1, 1.55), 0.45, 4, 5)
    return parts


def mine():
    # L'entrée : un arc de blocs dans la montagne, l'étai de bois, la lanterne, les rails qui sortent.
    reset()
    dice = random.Random(2)
    parts = [box((0, -0.9, 1.6), (4.3, 0.1, 3.6), NIGHT)]
    for s in (-1, 1):
        parts.append(box((s * 2.0, 0.1, 1.6), (0.1, 2.1, 3.6), NIGHT))
    parts.append(box((0, 0.1, 3.35), (4.2, 2.1, 0.1), NIGHT))
    parts.append(box((0, 0.1, 0.01), (4.2, 2.1, 0.03), NIGHT))
    for row in range(2):
        for k in range(13):
            a = math.pi * k / 12
            w = 2.95 + 0.95 * row
            s = 0.85 + 0.35 * dice.random() + 0.18 * row
            parts.append(rock((-math.cos(a) * w, 0.45 - 0.95 * row, 0.15 + math.sin(a) * (3.45 + 0.8 * row)), (s, s * 0.9, s * 0.85), STONE[(k + row) % 4], k + row * 13))
    for s in (-1, 1):
        parts.append(box((s * 1.78, 1.05, 1.5), (0.40, 0.40, 3.1), WOOD, rot(0, 0.05 * s)))
        parts.append(box((s * 1.25, 1.05, 2.72), (0.24, 0.26, 1.25), WOOD2, rot(0, -0.75 * s)))
        parts.append(rock((s * 3.7, 1.35, 0.25), (0.65, 0.55, 0.5), STONE[2], 31 + s))
        parts += lantern((s * 1.05, 1.32, 2.92), 1.1)
    parts.append(box((0, 1.05, 3.12), (4.5, 0.46, 0.44), WOOD))
    for x in (-1.8, 1.8):
        for z in (3.02, 3.22):
            parts.append(ball((x, 1.30, z), (0.05, 0.04, 0.05), IRON2, u=8, v=5))
    parts.append(box((0, 1.34, 3.62), (2.7, 0.10, 0.62), WOOD3, rot(0, 0.03)))
    parts += crystals((-3.15, 1.1, 0.35), 0.8, 5) + crystals((3.0, 0.7, 2.6), 0.6, 9)
    parts += rails(-0.8, 3.6)
    group("Entree", parts)
    export("mine_entree.glb")
    # La taupinière où l'on habite : une butte, une porte ronde, deux hublots, une cheminée de brique.
    for name, r, h, seed in (("taupiniere_a.glb", 2.6, 2.35, 1), ("taupiniere_b.glb", 2.1, 1.95, 2)):
        reset()
        dice = random.Random(seed)
        parts = [ball((0, 0, 0), (r, r, h), EARTH, keep=lambda p: p.z > -0.02, u=36, v=20)]
        for k in range(22):
            a, t = dice.random() * math.tau, 0.05 + 1.1 * dice.random()
            if abs(math.atan2(math.sin(a), math.cos(a))) < 0.55:
                continue
            p = Vector((r * math.sin(a) * math.cos(t), r * math.cos(a) * math.cos(t), h * math.sin(t)))
            parts.append(rock(p, (0.26 + 0.22 * dice.random(), 0.26 + 0.2 * dice.random(), 0.14), dice.choice([EARTH2, EARTH3, EARTH3]), k, Vector((p.x, p.y, p.z)).to_track_quat("Z", "Y").to_matrix()))
        arch = [(math.sin(t) * 0.86, 0.80 - math.cos(t) * 0.86) for t in [math.tau * k / 24 for k in range(25)]]
        parts.append(tube([(x * 1.02, r + 0.04, z) for x, z in arch], 0.17, WOOD2, sides=8))
        bm = bmesh.new()
        bm.faces.new([bm.verts.new((x, r + 0.02, z)) for x, z in arch[:-1]])
        parts.append(obj(bm, (RED, "4a7fae")[seed - 1], True))
        bm = bmesh.new()
        bm.faces.new([bm.verts.new((x, r + 0.01, z)) for x, z in arch[:-1][::-1]])
        parts.append(obj(bm, (RED, "4a7fae")[seed - 1], True))
        parts.append(lathe([(0.0, 0.05), (0.26, 0.05)], (0, r + 0.04, 0.98), LIGHT, rot(-math.pi / 2), 16))
        parts.append(tube([(0.28 * math.cos(math.tau * k / 16), r + 0.09, 0.98 + 0.28 * math.sin(math.tau * k / 16)) for k in range(17)], 0.045, WOOD2, sides=5))
        parts.append(ball((0.52, r + 0.10, 0.72), (0.07,) * 3, GOLD, u=8, v=6))
        parts.append(box((0, r - 0.45, 0.8), (1.35, 1.0, 1.5), EARTH2))
        for s in (-1, 1):
            a = 0.95 * s
            p = Vector((r * math.sin(a) * 0.86, r * math.cos(a) * 0.86, h * 0.50))
            flat = Vector((math.sin(a), math.cos(a), 0.45)).normalized().to_track_quat("Z", "Y").to_matrix()
            parts.append(lathe([(0.0, 0.07), (0.32, 0.07)], p, LIGHT, flat, 16))
            parts.append(lathe([(0.30, -0.12), (0.32, 0.12), (0.43, 0.12), (0.47, -0.12)], p, WOOD2, flat, 16))
        x, y = -0.95, -0.55
        for k in range(5):
            parts.append(box((x, y, h * 0.72 + 0.26 * k), (0.62, 0.62, 0.24), (RUST, "b8704a")[k % 2], rot(0, 0, 0.06 * (k % 2))))
        parts.append(box((x, y, h * 0.72 + 1.22), (0.78, 0.78, 0.14), STONE[2]))
        parts.append(box((0, r + 0.75, 0.03), (1.5, 0.9, 0.06), STONE[3]))
        group("Taupiniere", parts)
        export(name)
    # Le chevalement : la grande roue au-dessus du puits.
    reset()
    parts = []
    for s in (-1, 1):
        for y0, y1 in ((-1.6, -0.45), (1.6, 0.45)):
            parts.append(box_between((1.7 * s, y0, -0.1), (0.62 * s, y1, 7.0), 0.26, WOOD))
        parts.append(box_between((1.5 * s, -1.35, 1.6), (1.5 * s, 1.35, 1.6), 0.18, WOOD2))
        parts.append(box_between((1.16 * s, -0.95, 3.8), (1.16 * s, 0.95, 3.8), 0.16, WOOD2))
        parts.append(box_between((1.52 * s, -1.4, 1.5), (1.18 * s, 1.0, 3.7), 0.12, WOOD3))
        parts.append(box_between((1.7 * s, -5.2, -0.1), (0.62 * s, -0.4, 6.5), 0.24, WOOD))
    for y in (-1, 1):
        parts.append(box_between((-1.5, 1.35 * y, 1.6), (1.5, 1.35 * y, 1.6), 0.18, WOOD2))
        parts.append(box_between((-1.16, 0.95 * y, 3.8), (1.16, 0.95 * y, 3.8), 0.16, WOOD2))
        parts.append(box_between((-1.45, 1.38 * y, 1.7), (1.12, 0.98 * y, 3.7), 0.12, WOOD3))
    parts.append(box((0, 0, 7.02), (1.9, 1.5, 0.16), WOOD3))
    hub = Vector((0, 0, 7.55))
    parts.append(tube([hub + Vector((0, 1.35 * math.cos(math.tau * k / 28), 1.35 * math.sin(math.tau * k / 28))) for k in range(29)], 0.12, RED, sides=7))
    for k in range(4):
        a = math.pi * k / 4
        parts.append(tube([hub + Vector((0, 1.3 * math.cos(a), 1.3 * math.sin(a))), hub - Vector((0, 1.3 * math.cos(a), 1.3 * math.sin(a)))], 0.06, RED, sides=5))
    parts.append(tube([hub - Vector((0.75, 0, 0)), hub + Vector((0.75, 0, 0))], 0.13, IRON2, sides=8))
    parts.append(tube([hub + Vector((0, 1.35, 0)), (0, 1.35, 0.9)], 0.035, IRON2, sides=4))
    parts.append(tube([hub + Vector((0, -1.0, 0.92)), (0, -4.9, 1.1)], 0.035, IRON2, sides=4))
    # Le puits, son garde-corps, et le treuil.
    parts.append(lathe([(0.0, 0.05), (1.0, 0.05)], (0, 1.35, 0), NIGHT, None, 18))
    for k in range(14):
        a = math.tau * k / 14
        parts.append(rock((1.12 * math.cos(a), 1.35 + 1.12 * math.sin(a), 0.14), (0.30, 0.24, 0.22), STONE[k % 4], k, rot(0, 0, a)))
    parts.append(lathe([(0.0, -0.75), (0.46, -0.75), (0.46, -0.66), (0.30, -0.62), (0.30, 0.62), (0.46, 0.66), (0.46, 0.75), (0.0, 0.75)], (0, -4.9, 0.85), WOOD3, rot(0, math.pi / 2), 16))
    for s in (-1, 1):
        parts.append(box((0.95 * s, -4.9, 0.5), (0.20, 0.9, 1.1), WOOD))
    parts += lantern((0.9, 1.0, 3.7), 1.2) + lantern((-0.9, 1.0, 3.7), 1.2)
    group("Chevalement", parts)
    export("chevalement.glb")


def box_between(a, b, w, color):
    a, b = Vector(a), Vector(b)
    return box((a + b) / 2, (w, w, (b - a).length), color, (b - a).to_track_quat("Z", "Y").to_matrix())


def things():
    for name, load in (("wagon.glb", True), ("wagon_vide.glb", False)):
        reset()
        group("Wagon", wagon(load))
        export(name)
    reset()
    group("Rails", rails(-1.05, 1.05))
    export("rails.glb")
    reset()
    group("Argent", crystals((0, 0, 0), 1.5, 3, 7) + [rock((0.5, -0.2, 0.1), (0.7, 0.55, 0.4), STONE[2], 3), rock((-0.45, 0.3, 0.05), (0.6, 0.5, 0.35), STONE[0], 4)])
    export("argent.glb")
    reset()
    dice = random.Random(6)
    parts = [rock((0, 0, 0.55), (1.15, 1.0, 0.95), STONE[0], 1), rock((1.05, 0.35, 0.3), (0.65, 0.6, 0.55), STONE[1], 2), rock((-0.8, 0.65, 0.25), (0.6, 0.5, 0.45), STONE[2], 3), rock((0.2, 0.95, 0.15), (0.35, 0.35, 0.28), STONE[3], 4)]
    group("Rocher", parts)
    export("rocher_mine.glb")
    # Une petite taupinière de rien du tout, la terre encore fraîche.
    reset()
    parts = [ball((0, 0, 0), (0.75, 0.75, 0.42), EARTH, keep=lambda p: p.z > -0.02, u=18, v=10), ball((0, 0, 0.36), (0.26, 0.26, 0.10), NIGHT, u=14, v=6)]
    for k in range(12):
        a, r = dice.random() * math.tau, 0.35 + 0.75 * dice.random()
        parts.append(rock((r * math.cos(a), r * math.sin(a), 0.30 * max(0, 1 - r) + 0.04), (0.13, 0.11, 0.09), dice.choice([EARTH2, EARTH3]), k))
    group("Butte", parts)
    export("butte_taupe.glb")
    # Le lampadaire, un étai tout seul avec sa lanterne.
    reset()
    parts = [box((0, 0, 1.45), (0.24, 0.24, 3.0), WOOD), box((0, 0.35, 2.78), (0.18, 1.0, 0.18), WOOD), box_between((0, 0.08, 2.2), (0, 0.6, 2.72), 0.12, WOOD2)] + lantern((0, 0.72, 2.70), 1.35)
    for k in range(5):
        a = math.tau * k / 5
        parts.append(rock((0.28 * math.cos(a), 0.28 * math.sin(a), 0.08), (0.20, 0.17, 0.15), STONE[k % 4], k))
    group("Lampe", parts)
    export("lampe_mine.glb")
    # L'étai du labyrinthe : deux montants, une poutre, une lanterne au milieu.
    reset()
    parts = [box((0, 0, 3.55), (4.9, 0.36, 0.36), WOOD)] + lantern((0, 0, 3.36), 1.4)
    for s in (-1, 1):
        parts.append(box((2.15 * s, 0, 1.75), (0.34, 0.34, 3.5), WOOD))
        parts.append(box_between((2.05 * s, 0, 2.5), (1.25 * s, 0, 3.4), 0.18, WOOD2))
    group("Etai", parts)
    export("etai.glb")
    # Le panneau « Par ici ».
    reset()
    parts = [box((0, 0, 0.85), (0.16, 0.16, 1.8), WOOD2)]
    bm = bmesh.new()
    line = [(-0.85, 1.25), (0.55, 1.25), (0.95, 1.58), (0.55, 1.91), (-0.85, 1.91)]
    f = [bm.verts.new((x, 0.09, z)) for x, z in line]
    b = [bm.verts.new((x, 0.17, z)) for x, z in line]
    bm.faces.new(f[::-1])
    bm.faces.new(b)
    for k in range(5):
        bm.faces.new((f[k], f[(k + 1) % 5], b[(k + 1) % 5], b[k]))
    parts.append(obj(bm, WOOD3, True))
    parts.append(rock((0.18, 0.05, 0.05), (0.26, 0.22, 0.18), STONE[1], 1))
    parts.append(rock((-0.2, -0.05, 0.05), (0.22, 0.2, 0.15), STONE[2], 2))
    group("Panneau", parts)
    export("par_ici.glb")
    # Le grand panneau du village.
    reset()
    parts = []
    for x in (-1.75, 1.75):
        parts.append(box((x, 0, 1.35), (0.30, 0.30, 2.9), WOOD))
        parts.append(rock((x, 0.1, 0.12), (0.42, 0.36, 0.28), STONE[1], int(x)))
    parts.append(box((0, 0, 2.72), (4.4, 0.34, 0.30), WOOD))
    parts.append(box((0, 0.02, 1.95), (3.1, 0.14, 0.95), WOOD3))
    for x in (-1.2, 1.2):
        parts.append(tube([(x, 0.02, 2.6), (x, 0.02, 2.40)], 0.035, IRON2, sides=5))
    parts += crystals((-1.75, 0.0, 2.80), 0.55, 2, 5) + crystals((1.75, 0.0, 2.80), 0.45, 7, 5)
    group("Panneau", parts)
    export("panneau_mine.glb")
    # La Grande Boîte : un colis de la taille d'une maison, sanglé, son étiquette, un coin déjà rongé.
    reset()
    parts = [box((0, 0, 2.1), (5.4, 4.2, 4.2), "b98a58"), box((0, 0, 4.24), (5.5, 4.3, 0.12), "cda06c")]
    for x in (-1.35, 1.35):
        parts.append(box((x, 0, 2.14), (0.34, 4.28, 4.34), "5b3a8c"))
    parts.append(box((0, 0, 2.6), (5.48, 4.28, 0.30), "5b3a8c"))
    parts.append(box((0, 2.13, 1.45), (1.9, 0.06, 1.35), "fff4d8"))
    for k in range(3):
        parts.append(box((-0.15 + 0.12 * (k % 2), 2.17, 1.82 - 0.30 * k), (1.2, 0.03, 0.08), "5b3a8c"))
    parts.append(lathe([(0.0, 0.0), (0.26, 0.0)], (0.62, 2.17, 1.05), RED, rot(-math.pi / 2), 18))
    parts.append(ball((2.75, 1.9, 0.55), (0.75, 0.6, 0.85), NIGHT, u=16, v=10))
    for k in range(6):
        parts.append(rock((2.75 + 0.3 * math.sin(k * 2.1), 2.5 + 0.25 * k % 0.7, 0.06), (0.18, 0.14, 0.07), "cda06c", k))
    group("Boite", parts)
    export("grande_boite.glb")
    # La porte violette, au fond d'une galerie : deux battants de fer, leur cadenas, et le tampon des livraisons.
    reset()
    V, V2, V3 = "6b3fa0", "8a5cc4", "4a2a78"
    parts = [box((0, -0.25, 1.75), (4.6, 0.3, 3.5), NIGHT)]
    for s in (-1, 1):
        parts.append(box((1.02 * s, 0.0, 1.5), (1.94, 0.22, 3.0), V if s < 0 else V2))
        for z in (0.45, 1.5, 2.55):
            parts.append(box((1.02 * s, 0.13, z), (1.94, 0.08, 0.16), V3))
        for z in (0.45, 1.5, 2.55):
            for x in (0.25, 1.8):
                parts.append(ball((x * s, 0.19, z), (0.06, 0.05, 0.06), "c9b6ee", u=8, v=6))
        parts.append(box((2.2 * s, 0.05, 1.7), (0.42, 0.5, 3.4), WOOD))
        for k in range(5):
            parts.append(rock((2.75 * s + 0.12 * math.sin(k * 3), 0.02, 0.35 + 0.72 * k), (0.5, 0.5, 0.48), STONE[k % 4], k + 3 * s))
        parts.append(tube([(0.18 * s, 0.16, 1.1), (0.18 * s, 0.30, 1.2), (0.18 * s, 0.30, 1.75), (0.18 * s, 0.16, 1.85)], 0.045, GOLD, sides=6))
    parts.append(box((0, 0.05, 3.25), (4.9, 0.55, 0.42), WOOD2))
    for k in range(6):
        parts.append(rock((-2.0 + 0.8 * k, 0.0, 3.75 + 0.18 * math.sin(k * 0.62)), (0.55, 0.5, 0.45), STONE[(k + 1) % 4], k + 20))
    # Le cadenas, puis le tampon.
    parts.append(tube([(-0.16, 0.36, 1.45), (-0.16, 0.36, 1.68), (0, 0.36, 1.78), (0.16, 0.36, 1.68), (0.16, 0.36, 1.45)], 0.05, IRON, sides=6))
    parts.append(box((0, 0.36, 1.28), (0.5, 0.2, 0.42), GOLD))
    parts.append(box((0, 0.47, 1.27), (0.07, 0.03, 0.18), NIGHT))
    c = Vector((0, 0.36, 3.25))
    parts.append(lathe([(0.0, 0.0), (0.42, 0.0)], c, "f4ecff", rot(-math.pi / 2), 22))
    parts.append(lathe([(0.42, -0.02), (0.45, 0.03), (0.52, 0.03), (0.54, -0.02)], c, V3, rot(-math.pi / 2), 22))
    for k in range(3):
        a = math.pi * k / 3
        d = Vector((0.27 * math.cos(a), 0, 0.27 * math.sin(a)))
        parts.append(tube([c + d + Vector((0, 0.05, 0)), c - d + Vector((0, 0.05, 0))], 0.035, V, sides=5))
    group("Porte", parts)
    export("porte_violette.glb")


def arches():
    """Une arche par zone, celle où elle mène. Ouverture de 4,6 m, battants ouverts. L'avant regarde qui arrive."""
    half, tall = 2.75, 4.2

    def piers(make):
        out = []
        for s in (-1, 1):
            out += put(make(s), (s * half, 0, 0))
        return out

    def leaves(color, iron):
        """Deux battants, rabattus vers la zone."""
        out = []
        for s in (-1, 1):
            t = rot(0, 0, s * 1.25)
            one = []
            for k in range(5):
                one.append(box((-s * (0.24 + 0.44 * k), 0, 1.55 + 0.10 * k), (0.42, 0.14, 3.1 + 0.20 * k), color[k % 2]))
            for z in (0.75, 2.35):
                one.append(box((-s * 1.12, 0, z), (2.2, 0.20, 0.20), iron))
                one += [ball((-s * (0.24 + 0.44 * k), 0.12, z), (0.06, 0.05, 0.06), iron, u=8, v=5) for k in range(5)]
            out += put(one, (s * (half - 0.35), -0.35, 0), t)
        return out

    # Le volcan : des orgues de basalte, un joug de roche fendu de lave.
    reset()
    dice = random.Random(1)
    def basalt(s):
        out = []
        for k in range(7):
            a = math.tau * k / 6
            r = 0.0 if k == 6 else 0.52
            h = tall + 0.4 if k == 6 else tall * (0.55 + 0.4 * dice.random())
            out.append(tube([(r * math.cos(a), r * math.sin(a), -0.3), (r * math.cos(a), r * math.sin(a), h - 0.08), (r * math.cos(a), r * math.sin(a), h)], [0.31, 0.30, 0.25], BASALT[k % 4], sides=6, flat=True))
        return out
    parts = piers(basalt) + leaves(("6b412c", "7f4e34"), "4a4654")
    span = [(-half, 0, tall + 0.2), (-1.4, 0, tall + 0.95), (0, 0, tall + 1.2), (1.4, 0, tall + 0.95), (half, 0, tall + 0.2)]
    for k in range(9):
        t = k / 8
        x = -half + 2 * half * t
        parts.append(rock((x, 0, tall + 0.2 + 1.0 * math.sin(math.pi * t)), (0.62, 0.55, 0.48), BASALT[k % 4], k))
    parts.append(tube([(p[0], 0.44, p[2] + 0.02) for p in span], [0.05, 0.10, 0.13, 0.10, 0.05], LAVA, sides=6))
    for s in (-1, 1):
        parts.append(ball((s * half, 0.0, tall + 0.62), (0.34, 0.34, 0.30), HOT, u=12, v=8))
        parts.append(tube([(s * half, 0, tall + 0.7), (s * (half + 0.08), 0, tall + 1.15), (s * half, 0.05, tall + 1.5)], [0.24, 0.15, 0.01], LAVA, sides=7))
    group("Arche", parts)
    export("arche_volcan.glb")
    # La glace : des blocs translucides, des stalactites, un flocon.
    reset()
    ice = ["a9dcf0", "d6f3fb", "8fcde8", "c2e8f6"]
    def frost(s):
        out = [box((0, 0, 0.42 + 0.84 * k), (1.15 - 0.05 * k, 1.15 - 0.05 * k, 0.80), ice[(k + (s > 0)) % 4], rot(0, 0, 0.07 * math.sin(k * 4 + s))) for k in range(5)]
        return out + [ball((0, 0, 4.25), (0.68, 0.68, 0.30), "f1f6fd", u=16, v=8), ball((0.35 * s, 0.4, 0.0), (0.95, 0.8, 0.4), "f1f6fd", keep=lambda p: p.z > -0.05, u=16, v=8)]
    parts = piers(frost) + leaves(("5d86b8", "7ba3cf"), "2d4c8f")
    for k in range(7):
        a = math.pi * k / 6
        parts.append(box((-math.cos(a) * 2.55, 0, tall + 0.25 + 0.95 * math.sin(a)), (0.95, 0.95, 0.80), ice[k % 4], rot(0, -(math.pi / 2 - a) * 0.55)))
    for k in range(9):
        x = -1.9 + 0.475 * k
        parts.append(tube([(x, 0, tall + 0.45 + 0.65 * math.cos(x * 0.6)), (x, 0, tall - 0.35 - 0.35 * ((k * 5) % 3) / 2 + 0.55 * math.cos(x * 0.6))], [0.13, 0.005], ice[1], sides=6))
    for k in range(3):
        a = math.pi * k / 3 + math.pi / 6
        d = Vector((math.cos(a), 0, math.sin(a))) * 0.62
        c = Vector((0, 0.1, tall + 2.15))
        parts.append(tube([c - d, c + d], 0.075, "f4fbff", sides=6))
        for e in (-1, 1):
            q = c + d * 0.62 * e
            for f in (-0.8, 0.8):
                parts.append(tube([q, q + rot(0, f) @ (d * 0.38 * e)], 0.05, "f4fbff", sides=5))
    group("Arche", parts)
    export("arche_glace.glb")
    # Le Désert : deux tours d'argile à créneaux, un arc blanc et bleu, des cônes d'épices.
    reset()
    def adobe(s):
        out = [box((0, 0, 2.0), (1.35, 1.35, 4.4), "dd9a5c", None, 0.86), box((0, 0, 4.22), (1.38, 1.38, 0.24), "fff0d2")]
        for x in (-0.42, 0.42):
            for y in (-0.42, 0.42):
                out.append(box((x, y, 4.52), (0.38, 0.38, 0.42), "f0b878", None, 0.7))
        out += [box((0, 0.70 - 0.02 * k, 1.1 + 0.75 * k), (0.42, 0.06, 0.42), ("3d6fb0", "f2b01e", "3d6fb0")[k], rot(0, math.pi / 4)) for k in range(3)]
        out.append(lathe([(0.42, 0.0), (0.34, 0.20), (0.10, 0.62), (0.0, 0.70)], (0, 0, 4.35), ("c8372c", "f2b01e")[s > 0], None, 16))
        return out
    parts = piers(adobe) + leaves(("3d6fb0", "4f82c4"), "f2b01e")
    for k in range(11):
        a = math.pi * (k + 0.5) / 11
        parts.append(box((-math.cos(a) * 2.45, 0, 3.05 + 1.75 * math.sin(a)), (0.72, 0.95, 0.70), ("fff0d2", "3d6fb0")[k % 2], rot(0, -(math.pi / 2 - a))))
    parts.append(lathe([(0.0, -0.08), (0.50, -0.08), (0.50, 0.08), (0.0, 0.08)], (0, 0, 5.75), "f2b01e", rot(math.pi / 2), 24))
    for k in range(8):
        a = math.tau * k / 8
        parts.append(tube([(0.52 * math.cos(a), 0, 5.75 + 0.52 * math.sin(a)), (0.85 * math.cos(a), 0, 5.75 + 0.85 * math.sin(a))], [0.12, 0.01], "f2b01e", sides=5))
    group("Arche", parts)
    export("arche_desert.glb")
    # La Mine : de gros étais, un tympan de pierre, deux pioches croisées.
    reset()
    def props(s):
        out = [box((0, 0, 2.05), (0.62, 0.62, 4.3), WOOD), box((0, 0, 0.9), (0.72, 0.72, 0.16), IRON2), box((0, 0, 3.3), (0.72, 0.72, 0.16), IRON2)]
        for k in range(7):
            a = math.tau * k / 7
            out.append(rock((0.62 * math.cos(a), 0.55 * math.sin(a), 0.16), (0.44, 0.38, 0.36), STONE[k % 4], k + 10 * s))
        return out + lantern((-0.55 * s, 0.30, 3.75), 1.4) + [box((-0.5 * s, 0.0, 3.72), (1.0, 0.18, 0.18), WOOD2)]
    parts = piers(props) + leaves((WOOD3, WOOD), IRON2)
    parts.append(box((0, 0, tall + 0.2), (7.0, 0.66, 0.60), WOOD))
    for s in (-1, 1):
        parts.append(box_between((s * 3.3, 0, tall + 0.4), (0, 0, tall + 2.0), 0.46, WOOD2))
    for k in range(9):
        x = -1.9 + 0.475 * k
        parts.append(rock((x, 0, tall + 0.72 + 0.35 * (1 - abs(x) / 2)), (0.42, 0.26, 0.36), STONE[k % 4], k + 40))
    c = Vector((0, 0.42, tall + 1.0))
    for s in (-1, 1):
        d = Vector((s * 0.75, 0, 0.62))
        parts.append(tube([c - d, c + d], 0.07, WOOD3, sides=7))
        n = Vector((-d.z, 0, d.x)).normalized()
        parts.append(tube([c + d * 0.92 - n * 0.55 - d.normalized() * 0.18, c + d * 0.95, c + d * 0.92 + n * 0.55 - d.normalized() * 0.18], [0.015, 0.10, 0.015], SILVER, sides=6))
    parts += crystals((-3.0, 0.1, tall + 0.48), 0.8, 2, 6) + crystals((3.0, 0.1, tall + 0.48), 0.65, 6, 6)
    group("Arche", parts)
    export("arche_mine.glb")


def cover():
    """Au milieu des pins du centre : une maison entière sous une bâche violette. On ne saura pas quoi avant la fin."""
    reset()
    V, V2, V3 = "5b3a8c", "7a55b5", "3f2766"
    W, L, H, TOP = 4.6, 3.6, 3.4, 5.6
    fold = lambda t: 0.13 * math.sin(t * 9.0) + 0.07 * math.sin(t * 23.0 + 1.0)
    parts = []
    # Les quatre côtés, plissés, qui traînent un peu par terre.
    loop = [(-W, L), (W, L), (W, -L), (-W, -L)]
    for i in range(4):
        a, b = Vector(loop[i]), Vector(loop[(i + 1) % 4])
        out = Vector(((b - a).y, -(b - a).x)).normalized() * -1
        gable = i % 2 == 1
        roof = lambda u: H + (TOP - H) * (1 - abs(2 * u - 1)) if gable else H
        parts.append(patch(lambda u, v: Vector((*(a.lerp(b, u) + out * ((0.45 * (1 - v) ** 2) + fold(u * 3 + i) * (1 - 0.8 * v))), roof(u) * v - 0.04)), V2 if gable else V, 30, 8))
    for s in (-1, 1):
        parts.append(patch(lambda u, v: Vector((-W + 2 * W * u, s * L * (1 - v), H + (TOP - H) * v - 0.22 * math.sin(math.pi * v) - 0.10 * math.sin(math.pi * v) * math.sin(u * 19))), V2 if s > 0 else V, 30, 8))
    # Quelque chose de gros dépasse sous la toile : une enseigne, une cheminée.
    parts.append(ball((0, L * 0.72, 4.35), (2.1, 0.75, 1.0), V2, u=26, v=14))
    parts.append(tube([(2.9, -1.2, 4.0), (2.9, -1.2, 6.1), (2.9, -1.2, 6.35)], [0.75, 0.50, 0.30], V, sides=10))
    # Les cordes et leurs piquets.
    rope = "e6d3a8"
    for x in (-2.7, 0.0, 2.7):
        line = [(x, L + 1.15, 0.05), (x, L + 0.30, H * 0.98), (x, L * 0.5, (H + TOP) / 2 + (0.95 if x == 0 else 0.06)), (x, 0, TOP + 0.08), (x, -L * 0.5, (H + TOP) / 2 + 0.06), (x, -L - 0.30, H * 0.98), (x, -L - 1.15, 0.05)]
        parts.append(tube(line, 0.055, rope, sides=5))
        for s in (-1, 1):
            parts.append(tube([(x, s * (L + 1.05), 0.35), (x, s * (L + 1.25), -0.15)], [0.09, 0.05], WOOD, sides=6))
    # Le tampon violet, le même que sur les caisses, et une palissade basse devant.
    c = Vector((0, L + 0.44, 1.75))
    parts.append(lathe([(0.0, 0.0), (0.75, 0.0)], c, "f4ecff", rot(-math.pi / 2 + 0.12), 26))
    parts.append(lathe([(0.75, -0.03), (0.80, 0.04), (0.90, 0.04), (0.93, -0.03)], c, V3, rot(-math.pi / 2 + 0.12), 26))
    for k in range(3):
        a = math.pi * k / 3
        d = Vector((0.5 * math.cos(a), 0.05 * math.sin(a), 0.5 * math.sin(a)))
        parts.append(tube([c + d + Vector((0, 0.06, 0)), c - d + Vector((0, 0.06, 0))], 0.05, V, sides=5))
    group("Bache", parts)
    export("chantier_bache.glb")


# --- Ce qui pousse dans les galeries --------------------------------------------------------------------------------------

DRIP, DRIP2, DRIP3 = "8f99ae", "a9b3c6", "c9d2e0"


def spike(at, tall, wide, seed, up=1, lean=0.05, sides=7):
    """Une concrétion : des bourrelets de calcaire de plus en plus fins, la racine sombre et la pointe claire.
    up : 1 pousse du sol, -1 pend de la voûte. « at » est sa racine."""
    dice, rows = random.Random(seed), 9
    away = Vector((dice.uniform(-1, 1), dice.uniform(-1, 1), 0)) * lean * tall
    line, radii = [], []
    for k in range(rows + 1):
        t = k / rows
        line.append(Vector(at) + away * (t * t + 0.35 * math.sin(t * 5 + seed)) + Vector((0, 0, up * tall * t)))
        # Une racine évasée, puis un fuseau ; les bourrelets s'espacent vers la pointe.
        # Une stalagmite s'use sous la goutte : sa pointe est ronde.
        r = 0.55 * (1 - t) ** 5 + 0.62 * (1 - t) ** (0.8 if up < 0 else 0.55) * (0.86 if up < 0 else 0.9) + (0.35 * max(0, 0.12 - t) / 0.12 if up > 0 else 0)
        radii.append(max(0.015, wide * r * (1 + 0.13 * (-1) ** k * (1 - t * 0.6) + dice.uniform(-0.06, 0.06))))
    parts = []
    # Chaque teinte reprend l'anneau de la précédente : pas de fente entre elles.
    for a, b, color in ((0, 3, DRIP), (3, 6, DRIP2), (6, rows, DRIP3)):
        parts.append(tube(line[a:b + 1], radii[a:b + 1], color, sides=sides, flat=True))
    return parts


def cave():
    make = {
        # Une grande, avec deux petites collées à elle.
        "stalactite_a": lambda: spike((0, 0, 0.35), 2.6, 0.42, 1, -1) + spike((0.42, 0.16, 0.35), 1.5, 0.24, 2, -1) + spike((-0.30, 0.34, 0.35), 1.15, 0.20, 3, -1),
        # Un rideau : une rangée serrée le long d'une fente de la voûte.
        "stalactite_b": lambda: sum([spike((-1.05 + 0.42 * k, 0.12 * math.sin(k * 2.3), 0.35), 0.9 + 0.75 * abs(math.sin(k * 1.9 + 0.6)), 0.19 + 0.05 * (k % 2), 10 + k, -1, 0.02, 6) for k in range(6)], []),
        # Des fistuleuses, fines comme des pailles.
        "stalactite_c": lambda: sum([spike((0.42 * math.cos(k * 2.4) * (k / 5) ** 0.5, 0.42 * math.sin(k * 2.4) * (k / 5) ** 0.5, 0.3), 0.75 + 0.55 * ((k * 5) % 4) / 3, 0.10, 20 + k, -1, 0.02, 5) for k in range(6)], []),
        "stalagmite_a": lambda: spike((0, 0, -0.12), 1.9, 0.52, 31) + spike((0.52, 0.22, -0.12), 0.95, 0.34, 32) + spike((-0.36, 0.44, -0.12), 0.6, 0.28, 33),
        "stalagmite_b": lambda: spike((0, 0, -0.12), 0.95, 0.42, 34) + spike((-0.48, -0.1, -0.12), 0.55, 0.30, 35) + spike((0.22, -0.46, -0.12), 0.42, 0.26, 36) + spike((0.36, 0.40, -0.12), 0.30, 0.22, 37),
    }
    for name, parts in make.items():
        reset()
        group("Concretion", parts())
        export(name + ".glb")
    # Là où les deux se sont rejointes : large en bas et en haut, une taille au milieu. Un mètre de haut, à étirer.
    reset()
    dice, parts = random.Random(7), []
    # Des draperies de calcaire coulent tout du long : la section n'est jamais ronde, et rien ne la coupe en tronçons.
    n, rows, bm = 14, 16, bmesh.new()
    waist = lambda t: 0.40 + 0.95 * abs(2 * t - 1.05) ** 2.4
    rings = []
    for k in range(rows + 1):
        t = k / rows
        ring = []
        for i in range(n):
            a = math.tau * i / n
            fold = 1 + 0.16 * math.sin(a * 3 + 1.7 * t) + 0.12 * math.sin(a * 5 - 2.6 * t + 1) + 0.07 * (-1) ** (i + k) + dice.uniform(-0.04, 0.04)
            r = waist(t) * fold
            ring.append(bm.verts.new((r * math.cos(a) + 0.10 * math.sin(t * 7), r * math.sin(a) + 0.08 * math.cos(t * 6), 6.0 * t + (0.16 * math.sin(a * 4 + k) if 0 < k < rows else 0))))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    parts.append(obj(bm, DRIP2, True))
    # Des coulées plus claires, qui descendent de travers.
    for k in range(4):
        a = 1.57 * k + 0.4
        parts.append(tube([((waist(t) * 1.02) * math.cos(a + 0.7 * t) + 0.10 * math.sin(t * 7), (waist(t) * 1.02) * math.sin(a + 0.7 * t) + 0.08 * math.cos(t * 6), 6.0 * t) for t in [j / 10 for j in range(11)]], [0.20 - 0.12 * abs(2 * j / 10 - 1) for j in range(11)], (DRIP3, DRIP)[k % 2], sides=5, flat=True))
    for k in range(5):
        a = k * 1.33
        parts += spike((1.0 * math.cos(a), 1.0 * math.sin(a), -0.12), 0.5 + 0.5 * dice.random(), 0.26, 50 + k)
        parts += spike((0.95 * math.cos(a + 0.5), 0.95 * math.sin(a + 0.5), 6.1), 0.7 + 0.7 * dice.random(), 0.2, 60 + k, -1)
    group("Colonne", parts)
    export("colonne.glb")
    # L'échelle du puits : quatre mètres, à empiler. Ses montants ne sont pas droits, un barreau a été changé.
    reset()
    parts = []
    for s in (-1, 1):
        parts.append(tube([(0.46 * s, 0.02 * math.sin(k * 1.57 + s), k) for k in range(5)], [0.085, 0.075, 0.085, 0.075, 0.085], WOOD, sides=6, flat=True))
    for k in range(9):
        z = 0.22 + 4.0 * k / 9
        parts.append(tube([(-0.60, 0.07, z), (0.60, 0.07, z + 0.03 * math.sin(k * 7))], 0.055, WOOD3 if k == 5 else WOOD2, sides=6, flat=True))
        for s in (-1, 1):
            parts.append(box((0.46 * s, 0.05, z), (0.2, 0.2, 0.09), "d8c08a"))
    group("Echelle", parts)
    export("echelle.glb")


if __name__ == "__main__":
    todo = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["mine", "objets", "arches", "bache", "grotte"]
    for one in todo:
        {"mine": mine, "objets": things, "arches": arches, "bache": cover, "grotte": cave}[one]()
