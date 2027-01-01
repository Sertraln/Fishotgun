"""Sculpte Pingouville et les nouveaux coins de la Banquise : igloos, mairie, entrepôt violet, phare, traîneau, séchoir,
lampadaire, ponton, caisses et cristaux. Mêmes outils et même sens que scarabourg.py.
À relancer depuis godot/ si un modèle change :
blender --background --python tools/pingouville.py [-- igloos grands objets]"""
import math, os, random, sys
from mathutils import Vector, Matrix

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from scarabee import ball, tube, lathe, patch, curve, group, export, reset, obj
from scarabees_village import rot
from scarabourg import rock, box
from byzzance import put, frame, arch_door
import bmesh

SNOW, SNOW2, SNOW3, JOINT = "f1f6fd", "dcebf7", "c6dcf0", "9dbfdd"
ICE, ICE2, ICE3 = "a9dcf0", "7fc3e2", "d6f3fb"
WOOD, WOOD2, WOOD3 = "7a5238", "56392a", "a5764e"
NAVY, RED, GOLD, LIGHT, NIGHT = "2d4c8f", "d8483f", "f4b93a", "ffe39a", "232a45"
VIOLET, VIOLET2, VIOLET3, STEEL, STEEL2 = "5b3a8c", "7a55b5", "3f2766", "8794b0", "5d6885"


def dome(r, h, rows, seed, gap=0.0, low=0.0):
    """Une voûte de vrais blocs, taillés un à un et posés en quinconce ; gap : l'ouverture devant."""
    dice = random.Random(seed)
    parts = [lathe([((r - 0.10) * math.cos(t), low + (h - 0.10) * math.sin(t)) for t in [math.pi / 2 * i / 10 for i in range(10)]] + [(0.01, low + h - 0.10)], (0, 0, 0), JOINT, None, 32)]
    for j in range(rows):
        t0, t1 = math.pi / 2 * j / (rows + 0.35), math.pi / 2 * (j + 1) / (rows + 0.35)
        ring = r * math.cos((t0 + t1) / 2)
        n = max(5, round(math.tau * ring / 1.05))
        for k in range(n):
            a0, a1 = math.tau * (k + 0.5 * (j % 2)) / n, math.tau * (k + 1 + 0.5 * (j % 2)) / n
            mid = math.atan2(math.sin((a0 + a1) / 2), math.cos((a0 + a1) / 2))
            if abs(mid) < gap and j < 2:
                continue
            da, dt, puff = 0.022 / max(ring, 0.4) * r, 0.018, 0.05 * dice.random()
            p = lambda u, v, d: Vector((math.sin(a0 + da + (a1 - a0 - 2 * da) * u) * (r + d) * math.cos(t0 + dt + (t1 - t0 - 2 * dt) * v), math.cos(a0 + da + (a1 - a0 - 2 * da) * u) * (r + d) * math.cos(t0 + dt + (t1 - t0 - 2 * dt) * v), low + (h + d) * math.sin(t0 + dt + (t1 - t0 - 2 * dt) * v)))
            bm = bmesh.new()
            out = [[bm.verts.new(p(u / 2, v, puff)) for u in range(3)] for v in (0, 1)]
            inn = [[bm.verts.new(p(u / 2, v, -0.12)) for u in range(3)] for v in (0, 1)]
            for u in range(2):
                bm.faces.new((out[0][u], out[0][u + 1], out[1][u + 1], out[1][u]))
                bm.faces.new((out[1][u], out[1][u + 1], inn[1][u + 1], inn[1][u]))
                bm.faces.new((inn[0][u], inn[0][u + 1], out[0][u + 1], out[0][u]))
            bm.faces.new((inn[0][0], out[0][0], out[1][0], inn[1][0]))
            bm.faces.new((out[0][2], inn[0][2], inn[1][2], out[1][2]))
            parts.append(obj(bm, (SNOW, SNOW, SNOW2, SNOW3)[dice.randrange(4)], True))
    parts.append(lathe([(r * 0.30, low + h * 0.955), (r * 0.18, low + h + 0.10), (0.0, low + h + 0.14)], (0, 0, 0), SNOW, None, 9))
    return parts


def tunnel(y0, y1, w, h, seed):
    """Le couloir d'entrée, en arceaux de blocs."""
    parts, dice = [], random.Random(seed)
    n = 3
    for i in range(n):
        a, b = y0 + (y1 - y0) * i / n, y0 + (y1 - y0) * (i + 1) / n - 0.04
        for k in range(7):
            t0, t1 = math.pi * k / 7 + 0.02, math.pi * (k + 1) / 7 - 0.02
            grow = 1.0 + 0.10 * (i == n - 1)
            c = lambda t, r, y: Vector((-math.cos(t) * w * r * grow, y, math.sin(t) * h * r * grow))
            bm = bmesh.new()
            v = [bm.verts.new(c(t, r, y)) for y in (a, b) for t, r in ((t0, 1.0), (t1, 1.0), (t1, 0.80), (t0, 0.80))]
            for f in ((0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)):
                bm.faces.new([v[q] for q in f])
            parts.append(obj(bm, (SNOW, SNOW2, SNOW)[dice.randrange(3)], True))
    bm = bmesh.new()
    bm.faces.new([bm.verts.new((-math.cos(math.pi * k / 14) * w * 0.86, y1 - 0.30, math.sin(math.pi * k / 14) * h * 0.86)) for k in range(15)])
    parts.append(obj(bm, LIGHT, True))
    # Une peau de laine en guise de porte, à moitié tirée.
    parts.append(patch(lambda u, v: Vector((-w * 0.78 * u, y1 - 0.22 + 0.04 * math.sin(u * 14), h * 0.86 * math.sqrt(max(0, 1 - (0.9 * u) ** 2)) * (1 - v))), RED, 10, 4))
    return parts


def pane(a, r, z, s=0.30):
    c, m, out = frame(a, r, z)
    flat = out.to_track_quat("Z", "Y").to_matrix()
    parts = [lathe([(0.0, 0.04), (s, 0.04)], c, LIGHT, flat, 16), lathe([(s * 0.95, -0.12), (s, 0.10), (s * 1.28, 0.10), (s * 1.34, -0.12)], c, ICE2, flat, 16)]
    for t in (0.0, math.pi / 2):
        d = flat @ Vector((math.cos(t), math.sin(t), 0)) * s
        parts.append(tube([c - d + out * 0.06, c + d + out * 0.06], 0.03, ICE2, sides=4))
    return parts


def igloos():
    for name, r, h, rows, seed in (("igloo_a.glb", 2.7, 2.5, 5, 1), ("igloo_b.glb", 2.2, 2.25, 4, 6)):
        reset()
        parts = dome(r, h, rows, seed, 0.5) + tunnel(r - 0.55, r + 1.25, 0.98, 1.45, seed) + pane(1.25, r * 0.90, 1.05) + pane(-1.25, r * 0.90, 1.05)
        # Un tuyau de poêle, coudé, et de la neige soufflée contre le mur.
        parts.append(tube([(0.9, -0.9, h - 0.6), (0.95, -0.95, h + 0.45), (0.95, -0.95, h + 0.75)], 0.15, STEEL2, sides=9))
        parts.append(lathe([(0.26, h + 0.72), (0.16, h + 0.95), (0.0, h + 0.98)], (0.95, -0.95, 0), STEEL, None, 10))
        for a, s in ((2.1, 0.95), (-2.0, 0.8), (3.0, 0.7), (0.85, 0.55)):
            parts.append(ball((r * math.sin(a), r * math.cos(a), -0.05), (s, s * 0.8, 0.42 * s), SNOW, keep=lambda p: p.z > -0.05, u=16, v=8))
        if seed == 1:
            # Des skis et leurs bâtons.
            for x in (0.0, 0.28):
                parts.append(tube([(-2.05 - x, r - 0.55, 0.0), (-1.85 - x, r - 0.95, 1.5), (-1.80 - x, r - 1.0, 1.85), (-1.86 - x, r - 0.85, 2.02)], [0.07, 0.07, 0.06, 0.03], (RED, GOLD)[x > 0], sides=5, squash=0.35))
        else:
            # Une pelle et un seau de poissons.
            parts.append(tube([(1.7, r - 0.1, 0.0), (1.55, r - 0.45, 1.35)], 0.045, WOOD, sides=6))
            parts.append(box((1.72, r - 0.05, 0.16), (0.42, 0.05, 0.46), STEEL, rot(-0.25, 0.1)))
            parts.append(lathe([(0.0, 0.0), (0.22, 0.0), (0.30, 0.46), (0.26, 0.46), (0.0, 0.34)], (-1.55, r + 0.05, 0), NAVY, None, 14))
            for k in range(3):
                parts.append(tube([(-1.62 + 0.09 * k, r + 0.05, 0.3), (-1.66 + 0.12 * k, r + 0.02, 0.68)], [0.09, 0.05], ("8fb8d8", "e8a08a", "8fb8d8")[k], sides=7, squash=0.5))
                parts.append(tube([(-1.66 + 0.12 * k, r + 0.02, 0.66), (-1.68 + 0.14 * k, r + 0.0, 0.84)], [0.03, 0.11], ("6f9cc4", "d8806a", "6f9cc4")[k], sides=6, squash=0.25))
        group("Igloo", parts)
        export(name)
    # La mairie : deux dômes, une horloge, un drapeau à la carpe.
    reset()
    parts = dome(3.7, 3.4, 6, 3, 0.42) + put(dome(1.75, 1.75, 4, 8), (0, 0, 2.95)) + tunnel(3.0, 5.1, 1.35, 1.95, 4)
    for a in (0.95, -0.95, 1.8, -1.8, 2.7, -2.7):
        parts += pane(a, 3.42, 1.35, 0.36)
    clock = Vector((0, 1.62, 3.85))
    flat = Vector((0, 1, 0.12)).normalized().to_track_quat("Z", "Y").to_matrix()
    parts.append(lathe([(0.0, 0.05), (0.50, 0.05)], clock, "fff8e4", flat, 24))
    parts.append(lathe([(0.47, -0.2), (0.49, 0.10), (0.62, 0.10), (0.66, -0.2)], clock, NAVY, flat, 24))
    for x, z in ((0.0, 0.34), (0.24, 0.08)):
        parts.append(tube([clock + Vector((0, 0.10, 0)), clock + Vector((x, 0.08, z))], 0.035, NIGHT, sides=5))
    parts.append(tube([(0, 0, 4.6), (0, 0, 7.4)], [0.08, 0.05], WOOD2, sides=7))
    parts.append(ball((0, 0, 7.45), (0.13,) * 3, GOLD, u=10, v=7))
    for back in (0, 1):
        g = lambda u: 1 - u if back else u
        parts.append(patch(lambda u, v: Vector((0.05 + 1.7 * g(u), 0.13 * math.sin(g(u) * 6) * g(u) - 0.01 * back, 7.3 - 1.05 * v)), NAVY, 12, 3))
    fish = [(0.55 + 0.32 * math.cos(t), 0.20 * math.sin(t)) for t in [math.tau * k / 14 for k in range(14)]]
    for y in (0.10, -0.10):
        bm = bmesh.new()
        bm.faces.new([bm.verts.new((x + 0.3, y + 0.08, 6.78 + z)) for x, z in fish])
        parts.append(obj(bm, "fff8e4", True))
    group("Mairie", parts)
    export("igloo_mairie.glb")


def big():
    # L'entrepôt violet : un hangar rond, ses portes coulissantes, le quai et les caisses.
    reset()
    W, L, H = 5.2, 8.5, 5.0
    arc = lambda t, r=1.0: (-math.cos(t) * W * r, 1.5 + math.sin(t) * (H - 1.5) * r)
    parts = []
    ribs = 14
    for i in range(ribs):
        y0, y1 = -L + 2 * L * i / ribs, -L + 2 * L * (i + 1) / ribs
        col = VIOLET if i % 2 else VIOLET2
        parts.append(patch(lambda u, v: Vector((arc(math.pi * u)[0], y0 + (y1 - y0) * v, arc(math.pi * u)[1])), col, 26, 1))
        for s in (-1, 1):
            parts.append(box((s * W, (y0 + y1) / 2, 0.75), (0.16, y1 - y0, 1.55), col))
        parts.append(tube([(-W, y0, 0.0)] + [(arc(math.pi * k / 26)[0] * 1.012, y0, arc(math.pi * k / 26)[1] + 0.03) for k in range(27)] + [(W, y0, 0.0)], 0.10, VIOLET3, sides=6))
    # La neige sur le toit.
    parts.append(patch(lambda u, v: Vector((arc(math.pi * (0.30 + 0.40 * u))[0] * 1.02, -L * 1.01 + 2.02 * L * v, arc(math.pi * (0.30 + 0.40 * u))[1] + 0.10 + 0.16 * math.sin(math.pi * u) + 0.05 * math.sin(v * 21 + u * 5))), SNOW, 12, 30))
    for y, s in ((L, 1), (-L, -1)):
        bm = bmesh.new()
        line = [(-W, 0.0)] + [arc(math.pi * k / 26) for k in range(27)] + [(W, 0.0)]
        bm.faces.new([bm.verts.new((x, y - 0.05 * s, z)) for x, z in line])
        parts.append(obj(bm, STEEL, True))
        parts.append(tube([(x * 1.01, y, z) for x, z in line], 0.16, VIOLET3, sides=7))
    for k in range(12):
        x = -W + 2 * W * (k + 0.5) / 12
        top = 1.5 + (H - 1.5) * math.sqrt(max(0, 1 - (x / W) ** 2))
        parts.append(tube([(x, L - 0.02, 0), (x, L - 0.02, top - 0.1)], 0.045, STEEL2, sides=4))
    parts.append(box((0, L + 0.02, 1.55), (4.4, 0.06, 3.1), NIGHT))
    parts.append(tube([(-4.7, L + 0.22, 3.22), (4.7, L + 0.22, 3.22)], 0.08, STEEL2, sides=6))
    for s in (-1, 1):
        parts.append(box((s * 2.35, L + 0.16, 1.55), (2.2, 0.14, 3.1), VIOLET2))
        for t in (-1, 1):
            parts.append(tube([(s * 2.35 - 1.0, L + 0.25, 1.55 - 1.4 * t), (s * 2.35 + 1.0, L + 0.25, 1.55 + 1.4 * t)], 0.07, VIOLET3, sides=5))
        parts.append(box((s * 2.35, L + 0.24, 1.55), (2.2, 0.06, 0.16), VIOLET3))
    # L'écusson : un flocon barré, de la même encre que les tampons du village.
    crest = Vector((0, L + 0.10, 4.05))
    flat = rot(-math.pi / 2)
    parts.append(lathe([(0.0, 0.0), (0.68, 0.0)], crest, "f4ecff", flat, 28))
    parts.append(lathe([(0.66, -0.03), (0.72, 0.05), (0.80, 0.05), (0.84, -0.03)], crest, VIOLET3, flat, 28))
    for k in range(3):
        a = math.pi * k / 3
        parts.append(tube([crest + Vector((0.45 * math.cos(a), 0.05, 0.45 * math.sin(a))), crest - Vector((0.45 * math.cos(a), -0.05, 0.45 * math.sin(a)))], 0.045, VIOLET, sides=5))
    parts.append(box((0, L + 1.6, 0.14), (9.0, 3.2, 0.34), STEEL))
    for k in range(9):
        parts.append(box((-4 + k, L + 3.15, 0.14), (0.5, 0.14, 0.36), GOLD if k % 2 else NIGHT))
    parts += put(crates(0), (-3.4, L + 1.3, 0.30)) + put(crates(3), (3.55, L + 1.6, 0.30), rot(0, 0, 0.4))
    for y in (-4.5, 0.0, 4.5):
        for s in (-1, 1):
            parts.append(box((s * (W + 0.06), y, 1.0), (0.10, 1.4, 0.55), LIGHT))
            parts.append(box((s * (W + 0.05), y, 1.0), (0.09, 1.6, 0.75), VIOLET3))
    group("Entrepot", parts)
    export("entrepot.glb")
    # Le phare : une tour rayée, un escalier qui tourne, une lanterne sous sa verrière.
    reset()
    parts = [lathe([(3.0, 0.0), (3.1, 0.4), (2.7, 0.8), (2.2, 0.95)], (0, 0, -0.1), STEEL, None, 14)]
    rad = lambda z: 1.95 - 0.075 * z
    for k in range(6):
        z0, z1 = 0.8 + 1.75 * k, 0.8 + 1.75 * (k + 1)
        parts.append(lathe([(rad(z0), z0), (rad((z0 + z1) / 2) + 0.01, (z0 + z1) / 2), (rad(z1), z1)], (0, 0, 0), RED if k % 2 else SNOW, None, 36))
    top = 11.3
    parts.append(lathe([(1.15, top - 0.25), (1.75, top), (1.80, top + 0.14), (0.0, top + 0.14)], (0, 0, 0), NAVY, None, 32))
    for k in range(12):
        a = math.tau * k / 12
        parts.append(tube([(1.66 * math.cos(a), 1.66 * math.sin(a), top + 0.1), (1.66 * math.cos(a), 1.66 * math.sin(a), top + 0.85)], 0.04, NAVY, sides=5))
    for z in (0.5, 0.88):
        parts.append(tube([(1.66 * math.cos(math.tau * k / 32), 1.66 * math.sin(math.tau * k / 32), top + z) for k in range(33)], 0.04, NAVY, sides=5))
    parts.append(lathe([(0.92, top + 0.14), (0.92, top + 1.75)], (0, 0, 0), "bfeaf6", None, 10))
    parts.append(ball((0, 0, top + 0.95), (0.55, 0.55, 0.62), "ffd257", u=16, v=10))
    for k in range(10):
        a = math.tau * k / 10
        parts.append(tube([(0.94 * math.cos(a), 0.94 * math.sin(a), top + 0.14), (0.94 * math.cos(a), 0.94 * math.sin(a), top + 1.75)], 0.04, NAVY, sides=4))
    parts.append(lathe([(1.18, top + 1.70), (1.10, top + 1.85), (0.45, top + 2.55), (0.12, top + 2.8), (0.0, top + 2.82)], (0, 0, 0), RED, None, 24))
    parts.append(tube([(0, 0, top + 2.8), (0, 0, top + 3.6)], [0.06, 0.02], NAVY, sides=6))
    parts.append(ball((0, 0, top + 2.95), (0.15,) * 3, GOLD, u=10, v=7))
    parts += put(arch_door(0.0, 1.9, 0.62, NAVY, WOOD), (0, 1.88, 0.85))
    for k in range(4):
        parts.append(box((0, 2.45 + 0.32 * k, 0.72 - 0.21 * k), (1.7, 0.36, 0.22), STEEL if k % 2 else SNOW3))
    for k in range(4):
        parts += pane(0.9 + 1.5 * k, rad(3.0 + 2.0 * k) - 0.02, 3.0 + 2.0 * k, 0.28)
    for a, s in ((2.3, 1.5), (-2.2, 1.3), (3.4, 1.1)):
        parts.append(ball((2.6 * math.sin(a), 2.6 * math.cos(a), 0.0), (s, s * 0.8, 0.45 * s), SNOW, keep=lambda p: p.z > -0.05, u=16, v=8))
    group("Phare", parts)
    export("phare.glb")


def crates(seed):
    """Un tas de caisses violettes, celles des livraisons."""
    dice = random.Random(seed)
    parts = []
    for x, y, z, s in ((0, 0, 0, 1.0), (0.98, 0.12, 0, 0.86), (0.35, 0.05, 1.0, 0.78)):
        t = rot(0, 0, 0.25 * (dice.random() - 0.5))
        c = Vector((x, y, z + s / 2))
        parts.append(box(c, (s * 0.94, s * 0.94, s * 0.94), VIOLET2, t))
        for a in (-1, 1):
            for b in (-1, 1):
                parts.append(box(c + t @ Vector((a * s * 0.45, b * s * 0.45, 0)), (s * 0.13, s * 0.13, s), VIOLET3, t))
                parts.append(box(c + t @ Vector((a * s * 0.45, 0, b * s * 0.45)), (s * 0.13, s * 0.92, s * 0.13), VIOLET3, t))
                parts.append(box(c + t @ Vector((0, a * s * 0.45, b * s * 0.45)), (s * 0.92, s * 0.13, s * 0.13), VIOLET3, t))
        parts.append(ball(c + t @ Vector((0, s * 0.47, 0)), (s * 0.20, 0.02, s * 0.20), "f4ecff", u=14, v=6))
        for k in range(3):
            q = math.pi * k / 3
            parts.append(tube([c + t @ Vector((s * 0.14 * math.cos(q), s * 0.50, s * 0.14 * math.sin(q))), c + t @ Vector((-s * 0.14 * math.cos(q), s * 0.50, -s * 0.14 * math.sin(q)))], s * 0.018, VIOLET, sides=4))
    return parts


def things():
    reset()
    group("Caisses", crates(1))
    export("caisses_violettes.glb")
    # Le lampadaire : un glaçon creux, une flamme dedans.
    reset()
    parts = [tube([(0, 0, 0), (0, 0, 2.5)], [0.10, 0.08], NAVY, sides=8), ball((0, 0, 0.05), (0.42, 0.42, 0.20), SNOW, keep=lambda p: p.z > -0.1, u=14, v=7)]
    parts.append(tube(curve((0, 0, 2.4), (0, 0.1, 3.05), (0, 0.6, 2.85), 8), 0.055, NAVY, sides=6))
    parts.append(lathe([(0.0, 2.80), (0.24, 2.72), (0.27, 2.62)], (0, 0.6, 0), NAVY, None, 6))
    parts.append(lathe([(0.24, 2.64), (0.20, 2.30), (0.0, 1.98)], (0, 0.6, 0), "bfeaf6", None, 6))
    parts.append(ball((0, 0.6, 2.45), (0.12, 0.12, 0.17), "ffc257", u=10, v=7))
    parts.append(ball((0, 0.6, 2.82), (0.26, 0.26, 0.09), SNOW, u=12, v=6))
    group("Lampe", parts)
    export("lampe_glace.glb")
    # Le séchoir : des poissons qui pendent, deux chaussettes.
    reset()
    parts = []
    for s in (-1, 1):
        for y in (-0.55, 0.55):
            parts.append(tube([(1.7 * s, y, 0), (1.6 * s, -y * 0.12, 2.15)], 0.065, WOOD, sides=6))
    parts.append(tube([(-1.9, 0, 2.02), (1.9, 0, 2.02)], 0.06, WOOD2, sides=6))
    for k, c in enumerate(("8fb8d8", "e8a08a", "8fb8d8", RED, "9ed0b8", "8fb8d8")):
        x = -1.35 + 0.54 * k
        parts.append(tube([(x, 0, 2.02), (x, 0, 1.78)], 0.015, WOOD2, sides=4))
        if c == RED:
            parts.append(tube([(x, 0, 1.80), (x, 0, 1.35), (x + 0.04, 0.02, 1.20), (x + 0.22, 0.03, 1.14)], [0.11, 0.10, 0.11, 0.07], RED, sides=8, squash=0.5))
            continue
        parts.append(tube([(x, 0, 1.76), (x, 0, 1.70), (x, 0, 1.40), (x, 0, 1.12), (x, 0, 1.00)], [0.12, 0.05, 0.15, 0.13, 0.02], c, sides=8, squash=0.45))
        parts.append(ball((x + 0.05, 0.06, 1.15), (0.03, 0.02, 0.03), NIGHT, u=6, v=5))
    group("Sechoir", parts)
    export("sechoir.glb")
    # Le traîneau, chargé.
    reset()
    parts = []
    for s in (-1, 1):
        parts.append(tube([(0.62 * s, -1.4, 0.10), (0.62 * s, 1.0, 0.10), (0.62 * s, 1.5, 0.22), (0.62 * s, 1.72, 0.55), (0.62 * s, 1.55, 0.82)], 0.065, RED, sides=6))
        for y in (-1.0, 0.0, 0.9):
            parts.append(tube([(0.62 * s, y, 0.10), (0.55 * s, y, 0.52)], 0.05, RED, sides=5))
    for k in range(5):
        parts.append(box((-0.52 + 0.26 * k, -0.1, 0.56), (0.22, 2.7, 0.07), (WOOD3, WOOD)[k % 2]))
    parts.append(tube([(-0.55, -1.4, 0.55), (-0.5, -1.65, 1.35), (0.5, -1.65, 1.35), (0.55, -1.4, 0.55)], 0.05, WOOD2, sides=6))
    parts.append(box((0, -0.75, 0.92), (0.95, 0.8, 0.66), VIOLET2))
    parts.append(box((0, -0.75, 0.92), (0.99, 0.16, 0.70), VIOLET3))
    for x, y, c in ((-0.2, 0.25, NAVY), (0.25, 0.5, RED), (-0.15, 0.75, GOLD)):
        parts.append(tube([(x - 0.35, y, 0.74), (x + 0.35, y, 0.74)], 0.16, c, sides=10))
    group("Traineau", parts)
    export("traineau.glb")
    # Des cristaux dressés.
    for name, seed, n, big_ in (("cristal_a.glb", 3, 7, 1.0), ("cristal_b.glb", 8, 5, 0.6)):
        reset()
        dice = random.Random(seed)
        parts = []
        for k in range(n):
            a, r = math.tau * k / n, (0.0 if k == 0 else 0.42 + 0.22 * dice.random()) * big_
            h, w = ((2.7 if k == 0 else 0.9 + 1.1 * dice.random()) * big_, (0.36 if k == 0 else 0.20 + 0.12 * dice.random()) * big_)
            lean = Vector((math.cos(a) * 0.32, math.sin(a) * 0.32, 1)) if k else Vector((0.08, 0.05, 1))
            lean.normalize()
            b = Vector((r * math.cos(a), r * math.sin(a), -0.15))
            parts.append(tube([b, b + lean * h * 0.78, b + lean * h], [w, w * 0.92, 0.015], (ICE, ICE2, ICE3)[k % 3], sides=6, flat=True))
        group("Cristal", parts)
        export(name)
    # Une congère, un rocher coiffé de neige, une souche givrée.
    reset()
    parts = [ball((0, 0, -0.1), (1.7, 1.1, 0.75), SNOW, keep=lambda p: p.z > 0, u=24, v=12), ball((0.95, 0.35, -0.1), (1.0, 0.8, 0.5), SNOW2, keep=lambda p: p.z > 0, u=20, v=10)]
    group("Congere", parts)
    export("congere.glb")
    reset()
    parts = [rock((0, 0, 0.45), (1.05, 0.9, 0.85), "6f7ea4", 2), rock((0.95, 0.35, 0.2), (0.55, 0.5, 0.42), "5b698e", 5)]
    parts.append(ball((0, 0, 0.92), (0.86, 0.74, 0.40), SNOW, keep=lambda p: p.z > -0.2, u=18, v=10))
    parts.append(ball((0.95, 0.35, 0.44), (0.44, 0.40, 0.20), SNOW, keep=lambda p: p.z > -0.2, u=14, v=8))
    group("Rocher", parts)
    export("rocher_neige.glb")
    # Le panneau du village, tenu par deux pieux et coiffé de neige.
    reset()
    parts = []
    for x in (-1.7, 1.7):
        parts.append(tube([(x, 0, -0.1), (x, 0, 2.6)], 0.13, WOOD, sides=8))
        parts.append(ball((x, 0, 2.62), (0.24, 0.24, 0.16), SNOW, u=12, v=7))
    parts.append(box((0, 0.0, 1.85), (3.2, 0.12, 0.95), "e8f2fb"))
    for z in (1.34, 2.36):
        parts.append(tube([(-1.6, 0, z), (1.6, 0, z)], 0.075, NAVY, sides=7))
    parts.append(patch(lambda u, v: Vector((-1.75 + 3.5 * u, 0.20 * math.cos(math.pi * v), 2.42 + 0.16 * math.sin(math.pi * v) + 0.03 * math.sin(u * 17))), SNOW, 20, 6))
    for k in range(9):
        x = -1.5 + 0.375 * k
        parts.append(tube([(x, 0, 1.34), (x, 0, 1.34 - 0.18 - 0.16 * ((k * 5) % 3))], [0.055, 0.004], ICE3, sides=5))
    group("Panneau", parts)
    export("panneau_glace.glb")
    # Le ponton de glace du Bac à Glaçons, avec son trou de pêche et son tabouret.
    reset()
    parts = [lathe([(0.0, 0.42), (2.3, 0.42), (2.4, 0.30), (2.25, -0.4)], (0, 5.4, 0), ICE3, None, 9)]
    for k in range(9):
        parts.append(box((0, 0.42 * k + 0.1, 0.46), (1.7, 0.36, 0.09), (WOOD3, WOOD)[k % 2], rot(0, 0, 0.03 * math.sin(k * 3))))
    for y in (0.6, 3.0):
        for x in (-0.85, 0.85):
            parts.append(tube([(x, y, -2.2), (x, y, 0.95)], 0.10, WOOD2, sides=7))
            parts.append(ball((x, y, 0.97), (0.17, 0.17, 0.10), SNOW, u=10, v=6))
    parts.append(lathe([(0.0, 0.44), (0.62, 0.44)], (0.5, 5.9, 0), "2a5f8f", None, 20))
    parts.append(tube([(0.5 + 0.66 * math.cos(math.tau * k / 20), 5.9 + 0.66 * math.sin(math.tau * k / 20), 0.45) for k in range(21)], 0.09, SNOW, sides=6))
    parts.append(lathe([(0.0, 0.86), (0.26, 0.86), (0.26, 0.80)], (-0.55, 5.5, 0), RED, None, 14))
    for k in range(3):
        a = math.tau * k / 3
        parts.append(tube([(-0.55 + 0.26 * math.cos(a), 5.5 + 0.26 * math.sin(a), 0.42), (-0.55 + 0.12 * math.cos(a), 5.5 + 0.12 * math.sin(a), 0.82)], 0.035, WOOD2, sides=5))
    group("Ponton", parts)
    export("ponton_glace.glb")


if __name__ == "__main__":
    todo = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["igloos", "grands", "objets"]
    for one in todo:
        {"igloos": igloos, "grands": big, "objets": things}[one]()
