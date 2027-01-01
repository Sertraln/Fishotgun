"""Sculpte Sablé-les-Dunes, le village du Désert : maisons d'argile, tour du vent, étals d'épices, lampadaire, Le Tambour,
le ponton, l'abri de l'arrêt perdu, et ce qui pousse ou traîne dans le sable. Mêmes outils et même sens que scarabourg.py.
À relancer depuis godot/ si un modèle change :
blender --background --python tools/ras_el_hanout.py [-- maisons marche lieux nature]"""
import math, os, random, sys
from mathutils import Vector, Matrix, noise

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from scarabee import ball, tube, lathe, patch, curve, group, export, reset, obj
from scarabees_village import rot
from scarabourg import rock, box
from byzzance import put, frame, arch_door, leaf
import bmesh

ADOBE, ADOBE2, ADOBE3 = "dd9a5c", "c57f45", "f0b878"
BLUE, BLUE2, WHITE = "3d6fb0", "6fa5d8", "fff0d2"
WOOD, WOOD2, WOOD3 = "7a4a2c", "56321f", "a8733f"
RED, SAFFRON, GREEN, PLUM = "c8372c", "f2b01e", "5f8f45", "8a4a7a"
NIGHT, LIGHT = "3a2219", "ffe08a"


def lump(at, r, h, color, seed=0, top=0.55, n=30, power=2.6):
    """Une masse d'argile lissée à la main : base large, sommet rond, un peu de travers."""
    prof = [(r * (1 - (1 - top) * (t ** power)), h * t) for t in [i / 9 for i in range(10)]] + [(r * top * math.cos(t), h + r * top * 0.42 * math.sin(t)) for t in [math.pi / 2 * i / 6 for i in range(1, 7)]]
    o = lathe(prof[:-1] + [(0.01, prof[-1][1])], (0, 0, 0), color, None, n)
    for v in o.data.vertices:
        k = 1 + 0.035 * noise.noise(Vector((v.co.x * 0.7 + seed * 5, v.co.y * 0.7, v.co.z * 0.8)))
        v.co = Vector((v.co.x * k, v.co.y * k, v.co.z)) + Vector(at)
    return o


def beams(r, z, n, long=0.42, gap=0.0):
    """Les bouts de poutres qui dépassent du mur."""
    parts = []
    for k in range(n):
        a = math.tau * (k + 0.5) / n
        if abs(math.atan2(math.sin(a), math.cos(a))) < gap:
            continue
        o = Vector((math.sin(a), math.cos(a), 0))
        parts.append(tube([o * (r - 0.25) + Vector((0, 0, z)), o * (r + long) + Vector((0, 0, z - 0.03))], 0.095, WOOD, sides=7))
    return parts


def lattice(a, r, z, w, h, shut=False):
    """Une fenêtre en ogive : lumière chaude, moucharabieh bleu, bord blanc."""
    c, m, out = frame(a, r, z)
    if (m @ Vector((0, 0, 1))).dot(out) < 0:
        m = m @ Matrix(((-1, 0, 0), (0, 1, 0), (0, 0, -1)))
    p = lambda x, y, d: c + m @ Vector((x, y, d))
    edge = [(-w, -h)] + [(-w + 0, 0.0)] + [(-w * math.cos(t) * (1 - 0.18 * math.sin(2 * t)), h * 1.1 * math.sin(t)) for t in [math.pi * i / 12 for i in range(1, 12)]] + [(w, 0.0), (w, -h)]
    bm = bmesh.new()
    bm.faces.new([bm.verts.new(p(x, y, 0.05)) for x, y in edge])
    parts = [obj(bm, LIGHT, True)]
    parts.append(tube([p(x * 1.12, y * 1.08, 0.05) for x, y in edge] + [p(edge[0][0] * 1.12, edge[0][1] * 1.08, 0.05)], w * 0.22, WHITE, sides=6))
    for k in (-0.5, 0.0, 0.5):
        parts.append(tube([p(w * k, -h, 0.075), p(w * k, h * 0.9, 0.075)], w * 0.06, BLUE, sides=4))
    for y in (-0.55, 0.0, 0.5):
        parts.append(tube([p(-w, h * y, 0.075), p(w, h * y, 0.075)], w * 0.06, BLUE, sides=4))
    parts.append(box(c + out * 0.12 + Vector((0, 0, -h * 1.12)), (w * 2.7, 0.24, 0.09), WOOD3, rot(0, 0, -a)))
    return parts


def awning(at, wide, deep, drop, colors, turn=None, stripes=8, sag=0.10):
    """Un auvent rayé, bordé de festons, vu des deux côtés."""
    parts = []
    for k in range(stripes):
        x0, x1 = wide * (k / stripes - 0.5), wide * ((k + 1) / stripes - 0.5)
        f = lambda u, v, d: Vector((x0 + (x1 - x0) * u, deep * v, -drop * v - sag * math.sin(math.pi * v) + d))
        col = colors[k % len(colors)]
        parts.append(patch(lambda u, v: f(u, v, 0.0), col, 1, 6))
        parts.append(patch(lambda u, v: f(1 - u, v, -0.03), col, 1, 6))
        # Le feston, en demi-lune.
        mid = Vector(((x0 + x1) / 2, deep + 0.01, -drop))
        w = (x1 - x0) / 2
        for s in (1, -1):
            bm = bmesh.new()
            line = [bm.verts.new(mid + Vector((s * w * math.cos(t), 0.012 * s, -w * 1.1 * math.sin(t)))) for t in [math.pi * i / 8 for i in range(9)]]
            bm.faces.new(line)
            parts.append(obj(bm, col, True))
    return put(parts, at, turn)


def cone(at, r, h, color, bowl=True):
    """Un cône d'épices dans sa coupelle."""
    x, y, z = at
    parts = [lathe([(r, 0.05), (r * 0.86, h * 0.22), (r * 0.42, h * 0.68), (r * 0.10, h * 0.97), (0.0, h)], (x, y, z), color, None, 16)]
    if bowl:
        parts.append(lathe([(r * 0.6, -0.02), (r * 1.10, 0.10), (r * 1.14, 0.16), (r * 1.0, 0.12)], (x, y, z), WOOD3, None, 16))
    return parts


def jug(at, s, color, band=WHITE):
    x, y, z = at
    parts = [lathe([(0.0, 0.0), (0.22 * s, 0.0), (0.42 * s, 0.32 * s), (0.40 * s, 0.62 * s), (0.20 * s, 0.86 * s), (0.17 * s, 1.0 * s), (0.25 * s, 1.08 * s), (0.18 * s, 1.06 * s), (0.0, 0.9 * s)], at, color, None, 18)]
    parts.append(lathe([(0.425 * s, 0.40 * s), (0.435 * s, 0.44 * s), (0.425 * s, 0.52 * s)], at, band, None, 18))
    return parts


def sack(at, s, color, cloth="d8b483"):
    parts = [lathe([(0.0, 0.0), (0.34 * s, 0.0), (0.42 * s, 0.18 * s), (0.36 * s, 0.50 * s), (0.42 * s, 0.60 * s), (0.36 * s, 0.62 * s), (0.30 * s, 0.52 * s)], at, cloth, None, 14)]
    return parts + cone((at[0], at[1], at[2] + 0.46 * s), 0.35 * s, 0.36 * s, color, False)


def houses():
    # A : la maison ronde, dôme blanchi, porte bleue.
    reset()
    parts = [lump((0, 0, -0.1), 2.7, 2.7, ADOBE, 1, 0.80, 40, 1.8)]
    parts.append(lathe([(2.76, 0.0), (2.78, 0.35), (2.70, 0.42)], (0, 0, 0), ADOBE2, None, 40))
    parts += beams(2.36, 2.35, 13, 0.36, 0.55)
    parts.append(lathe([(1.18, 3.38), (1.30, 3.5), (1.18, 3.62)], (0, 0, 0), WHITE, None, 28))
    parts.append(ball((0, 0, 3.5), (1.15, 1.15, 0.85), BLUE, keep=lambda p: p.z > -0.05, u=28, v=12))
    parts.append(tube([(0, 0, 4.3), (0, 0, 4.85)], [0.06, 0.03], SAFFRON, sides=6))
    parts.append(ball((0, 0, 4.55), (0.13,) * 3, SAFFRON, u=10, v=7))
    # Le porche : un arc d'argile plus épais que le mur.
    parts += put(arch_door(0.0, 2.05, 0.68, BLUE, WHITE), (0, 2.80, 0))
    parts.append(box((-1.0, 2.62, 1.2), (0.42, 0.62, 2.45), ADOBE3))
    parts.append(box((1.0, 2.62, 1.2), (0.42, 0.62, 2.45), ADOBE3))
    parts.append(box((0, 2.62, 2.48), (2.5, 0.66, 0.36), ADOBE3))
    for k in range(5):
        parts.append(box((-0.92 + 0.46 * k, 2.62, 2.78), (0.24, 0.5, 0.26), WHITE, None, 0.6))
    parts += lattice(1.0, 2.62, 1.45, 0.30, 0.42) + lattice(-1.0, 2.62, 1.45, 0.30, 0.42) + lattice(math.pi, 2.62, 1.45, 0.30, 0.42) + lattice(2.1, 2.62, 1.45, 0.30, 0.42)
    parts.append(box((0, 3.45, 0.04), (1.7, 1.0, 0.07), RED))
    for k in (-0.55, 0.0, 0.55):
        parts.append(box((k, 3.45, 0.08), (0.16, 0.92, 0.02), SAFFRON))
    parts += jug((1.75, 2.55, 0), 1.0, "b8583a") + jug((2.2, 1.95, 0), 0.7, BLUE) + jug((-1.85, 2.45, 0), 0.8, "b8583a")
    group("Maison", parts)
    export("adobe_a.glb")
    # B : deux étages en marches, une terrasse, l'escalier et l'auvent.
    reset()
    soft = lambda at, size, col, seed: slab(at, size, col, seed)
    parts = [soft((0, 0, 1.35), (5.6, 4.4, 2.9), ADOBE, 1), soft((-0.95, -0.35, 3.75), (3.4, 3.4, 2.2), ADOBE3, 2)]
    for x0, x1, y, z, seed in ((-2.8, 2.8, 2.05, 2.95, 0), (-2.55, 0.65, 1.2, 4.98, 1)):
        for k in range(int((x1 - x0) / 0.75) + 1):
            parts.append(box((x0 + 0.2 + 0.72 * k, y, z), (0.42, 0.30, 0.42), ADOBE2 if seed else ADOBE3, None, 0.72))
    for k in range(6):
        parts.append(box((2.62, 1.3 - 0.72 * k, 2.95), (0.30, 0.42, 0.42), ADOBE3, None, 0.72))
    for x in (-2.0, -1.0, 0.0, 1.0, 2.0):
        parts.append(tube([(x, 1.9, 2.45), (x, 2.62, 2.42)], 0.095, WOOD, sides=7))
    for x in (-2.1, -1.2, -0.3):
        parts.append(tube([(x, 1.1, 4.55), (x, 1.75, 4.52)], 0.085, WOOD, sides=7))
    parts += put(arch_door(0.0, 1.95, 0.62, BLUE, WHITE), (-0.9, 2.18, 0))
    parts += put(arch_door(0.0, 1.55, 0.48, "8a4a7a", WHITE), (-0.95, 1.32, 2.85))
    for x, y, z, w in ((1.25, 2.16, 1.45, 0.36), (-2.15, 1.31, 3.95, 0.24), (0.25, 1.31, 3.95, 0.24)):
        parts += put(lattice(0.0, 0.0, 0.0, w, w * 1.35), (x, y, z))
    for y in (0.6, -0.9):
        parts += put(lattice(-math.pi / 2, 0.0, 0.0, 0.30, 0.42), (-2.76, y, 1.5))
    # L'escalier du côté, vers la terrasse.
    for k in range(9):
        parts.append(box((3.25, 1.9 - 0.42 * k, 0.16 * (k + 1)), (1.0, 0.44, 0.32 * (k + 1)), ADOBE2 if k % 2 else ADOBE))
    parts += awning((1.45, 2.15, 2.35), 2.3, 1.5, 0.55, (RED, WHITE), None, 7)
    for x in (0.42, 2.48):
        parts.append(tube([(x, 3.55, 0), (x, 3.55, 1.86)], 0.06, WOOD2, sides=6))
    parts += sack((0.95, 2.95, 0), 0.9, RED) + sack((1.65, 3.05, 0), 0.8, SAFFRON) + sack((2.15, 2.7, 0), 0.7, GREEN)
    parts += jug((1.6, 0.9, 2.86), 0.8, BLUE)
    parts.append(tube([(1.0, -1.4, 2.85), (1.0, -1.4, 4.9)], 0.05, WOOD2, sides=6))
    for k, c in enumerate((RED, SAFFRON, BLUE)):
        parts.append(patch(lambda u, v, k=k: Vector((1.05 + 0.02, -1.35 + 1.0 * u, 4.75 - 0.62 * k - 0.45 * v + 0.05 * math.sin(6 * u))), c, 6, 2))
        parts.append(patch(lambda u, v, k=k: Vector((1.05, -1.35 + 1.0 * (1 - u), 4.75 - 0.62 * k - 0.45 * v + 0.05 * math.sin(6 * (1 - u)))), c, 6, 2))
    group("Maison", parts)
    export("adobe_b.glb")
    # C : deux huttes collées, un petit four devant.
    reset()
    parts = [lump((-0.7, 0, -0.1), 2.0, 2.9, ADOBE3, 4, 0.62, 34, 2.2), lump((1.55, -0.3, -0.1), 1.5, 1.9, ADOBE, 7, 0.66, 30, 2.2)]
    parts += put(beams(1.55, 2.3, 9, 0.34, 0.4), (-0.7, 0, 0)) + put(beams(1.22, 1.55, 8, 0.28, 0.4), (1.55, -0.3, 0))
    parts += put(arch_door(1.98, 1.85, 0.58, BLUE2, WHITE), (-0.7, 0.04, 0))
    parts += put(lattice(0.0, 1.52, 1.0, 0.26, 0.34), (1.55, -0.3, 0)) + put(lattice(-1.5, 1.93, 1.45, 0.26, 0.36), (-0.7, 0, 0)) + put(lattice(1.5, 1.5, 0.95, 0.24, 0.32), (1.55, -0.3, 0))
    for x, y, z, r in ((-0.7, 0, 3.30, 0.34), (1.55, -0.3, 2.2, 0.26)):
        parts.append(tube([(x, y, z), (x, y, z + 0.55)], [r, r * 0.8], ADOBE2, sides=10))
        parts.append(tube([(x, y, z + 0.5), (x, y, z + 0.62)], r * 1.05, WHITE, sides=10))
    parts.append(ball((1.9, 1.9, 0.0), (0.72, 0.72, 0.85), ADOBE2, keep=lambda p: p.z > -0.05, u=18, v=10))
    parts.append(ball((1.9, 2.42, 0.28), (0.28, 0.24, 0.26), NIGHT, u=12, v=8))
    parts.append(ball((1.9, 2.50, 0.20), (0.18, 0.18, 0.14), "ff8a30", u=10, v=7))
    parts += jug((-2.3, 1.5, 0), 0.9, "b8583a") + jug((-2.65, 0.9, 0), 0.65, SAFFRON)
    group("Maison", parts)
    export("adobe_c.glb")
    # La tour du vent, qui attrape la fraîcheur : le repère du village.
    reset()
    parts = [slab((0, 0, 3.4), (3.1, 3.1, 7.0), ADOBE, 9, 0.80), box((0, 0, 7.0), (2.95, 2.95, 0.28), WHITE)]
    for x in (-1.1, 0, 1.1):
        for y in (-1.1, 0, 1.1):
            if x or y:
                parts.append(box((x, y, 7.9), (0.34, 0.34, 1.6), ADOBE3))
    parts.append(box((0, 0, 7.9), (1.7, 1.7, 1.5), NIGHT))
    parts.append(box((0, 0, 8.8), (3.0, 3.0, 0.3), WHITE))
    parts.append(box((0, 0, 9.1), (2.5, 2.5, 0.35), ADOBE3, None, 0.8))
    parts.append(ball((0, 0, 9.25), (0.95, 0.95, 0.8), BLUE, keep=lambda p: p.z > -0.05, u=24, v=10))
    parts.append(tube([(0, 0, 9.95), (0, 0, 10.9)], [0.07, 0.03], SAFFRON, sides=6))
    for k in (0.25, 0.55):
        parts.append(ball((0, 0, 9.95 + k), (0.15 - 0.08 * k,) * 3, SAFFRON, u=10, v=7))
    for z in (2.6, 4.3, 5.9):
        for x in (-0.85, 0.0, 0.85):
            for s in (1, -1):
                half = 1.55 * (1 - 0.20 * (z / 7.0))
                parts.append(tube([(x * 0.95, s * (half - 0.2), z), (x * 0.95, s * (half + 0.38), z)], 0.085, WOOD, sides=6))
                parts.append(tube([(s * (half - 0.2), x * 0.95, z), (s * (half + 0.38), x * 0.95, z)], 0.085, WOOD, sides=6))
    parts += put(arch_door(0.0, 1.9, 0.6, BLUE, WHITE), (0, 1.56, 0))
    parts += put(lattice(0.0, 0.0, 0.0, 0.30, 0.42), (0, 1.36, 3.45)) + put(lattice(0.0, 0.0, 0.0, 0.26, 0.36), (0, 1.27, 5.1))
    group("Tour", parts)
    export("tour_vent.glb")


def slab(at, size, color, seed=0, taper=0.93):
    """Un bloc d'argile aux arêtes usées."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.10, segments=2, affect="EDGES", profile=0.6)
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > 0.5], cuts=4, use_grid_fill=True)
    for w in bm.verts:
        k = 1 - (1 - taper) * (w.co.z + 0.5)
        p = Vector((w.co.x * size[0] * k, w.co.y * size[1] * k, w.co.z * size[2]))
        n = noise.noise(p * 0.55 + Vector((seed * 7, 0, seed)))
        w.co = p * 1.0 + Vector((p.x, p.y, 0)).normalized() * 0.10 * n + Vector(at)
    return obj(bm, color)


def market():
    # Deux étals, l'un d'épices, l'autre de tapis et de jarres.
    for name, cloth, goods in (("etal_epices.glb", (RED, WHITE), 0), ("etal_tapis.glb", (BLUE, SAFFRON), 1)):
        reset()
        parts = []
        for x in (-1.45, 1.45):
            for y, h in ((-0.7, 2.75), (0.7, 2.25)):
                parts.append(tube([(x, y, 0), (x, y, h)], 0.075, WOOD2, sides=7))
        parts += awning((0, -0.95, 2.86), 3.5, 2.1, 0.62, cloth, None, 9, 0.12)
        parts.append(tube([(-1.75, -0.72, 2.72), (1.75, -0.72, 2.72)], 0.06, WOOD, sides=6))
        parts.append(tube([(-1.75, 0.72, 2.22), (1.75, 0.72, 2.22)], 0.06, WOOD, sides=6))
        if goods == 0:
            for k in range(2):
                parts.append(box((0, 0.35 - 0.62 * k, 0.55 + 0.28 * k), (2.9, 0.62, 0.10), WOOD3))
                parts.append(box((0, 0.62 - 0.62 * k, 0.30 + 0.14 * k), (2.9, 0.07, 0.50 + 0.28 * k), WOOD))
            for k, c in enumerate((RED, SAFFRON, GREEN, "7a4128", "e2702c", PLUM, "f6d873", "a8322c", "c9862c", "4f6f3a")):
                parts += cone((-1.15 + 0.575 * (k % 5), 0.35 - 0.62 * (k // 5), 0.60 + 0.28 * (k // 5)), 0.235, 0.36, c)
            parts += sack((-1.95, 0.55, 0), 0.9, RED) + sack((1.98, 0.35, 0), 1.0, SAFFRON) + sack((1.72, 1.05, 0), 0.7, "7a4128")
            # Une balance.
            parts.append(tube([(0.0, -0.62, 0.9), (0.0, -0.62, 1.55)], 0.03, SAFFRON, sides=6))
            parts.append(tube([(-0.32, -0.62, 1.5), (0.32, -0.62, 1.56)], 0.025, SAFFRON, sides=5))
            for x, z in ((-0.32, 1.5), (0.32, 1.56)):
                parts.append(tube([(x, -0.62, z), (x, -0.62, z - 0.26)], 0.012, SAFFRON, sides=4))
                parts.append(lathe([(0.0, -0.30), (0.10, -0.29), (0.14, -0.25)], (x, -0.62, z), SAFFRON, None, 12))
        else:
            for k, (c, d) in enumerate(((RED, SAFFRON), (BLUE, WHITE), (PLUM, SAFFRON), (GREEN, WHITE))):
                x = -1.05 + 0.7 * k
                parts.append(tube([(x, 0.45, 0.33), (x, -0.55, 0.33)], 0.26, c, sides=12))
                for y in (0.30, -0.40):
                    parts.append(tube([(x, y + 0.05, 0.33), (x, y - 0.05, 0.33)], 0.268, d, sides=12))
            parts.append(box((0, -0.05, 0.05), (2.9, 1.2, 0.10), WOOD3))
            for s, c, d in ((-0.72, RED, SAFFRON), (0.72, BLUE, WHITE)):
                for col, off, sz in ((c, 0.0, 1.0), (d, 0.015, 0.76), (c, 0.03, 0.52)):
                    parts.append(box((s, -0.72 + off, 1.75), (1.2 * sz, 0.02, 1.45 * sz), col))
            parts += jug((-1.95, 0.6, 0), 1.0, "b8583a") + jug((1.95, 0.5, 0), 0.85, BLUE) + jug((1.75, 1.05, 0), 0.6, SAFFRON)
        group("Etal", parts)
        export(name)
    # Le lampadaire : une lanterne ajourée pendue à une crosse.
    reset()
    parts = [lathe([(0.34, 0.0), (0.30, 0.30), (0.12, 0.42)], (0, 0, 0), ADOBE2, None, 12), tube(curve((0, 0, 0.2), (0, 0, 3.7), (0, 0.85, 3.05), 12), 0.075, WOOD2, sides=7)]
    parts.append(tube([(0, 0.82, 3.05), (0, 0.82, 2.85)], 0.02, WOOD2, sides=4))
    parts.append(lathe([(0.02, 2.86), (0.12, 2.80), (0.24, 2.68), (0.21, 2.62)], (0, 0.82, 0), BLUE, None, 8))
    parts.append(lathe([(0.19, 2.64), (0.22, 2.45), (0.15, 2.26)], (0, 0.82, 0), LIGHT, None, 8))
    for k in range(8):
        a = math.tau * k / 8
        parts.append(tube([(0.205 * math.cos(a), 0.82 + 0.205 * math.sin(a), 2.66), (0.235 * math.cos(a), 0.82 + 0.235 * math.sin(a), 2.45), (0.16 * math.cos(a), 0.82 + 0.16 * math.sin(a), 2.25)], 0.018, BLUE, sides=4))
    parts.append(lathe([(0.0, 2.16), (0.08, 2.20), (0.17, 2.27), (0.0, 2.27)], (0, 0.82, 0), BLUE, None, 8))
    group("Lampe", parts)
    export("lampe_desert.glb")
    # Le puits, au milieu de la place, avec sa poulie.
    reset()
    parts = [lathe([(1.35, 0.0), (1.38, 0.62), (1.45, 0.74), (1.45, 0.88), (1.05, 0.88), (1.02, 0.45), (0.0, 0.45)], (0, 0, 0), ADOBE3, None, 28)]
    parts.append(lathe([(0.0, 0.52), (1.03, 0.52)], (0, 0, 0), "b8302c", None, 28))
    for k in range(14):
        a = math.tau * k / 14
        parts.append(box((1.40 * math.sin(a), 1.40 * math.cos(a), 0.36), (0.42, 0.05, 0.30), BLUE if k % 2 else WHITE, rot(0, 0, -a)))
    for x in (-1.25, 1.25):
        parts.append(tube([(x, 0, 0.8), (x, 0, 3.0)], 0.10, WOOD2, sides=8))
    parts.append(tube([(-1.5, 0, 2.72), (1.5, 0, 2.72)], 0.075, WOOD, sides=8))
    parts.append(lathe([(0.0, -0.07), (0.24, -0.07), (0.18, 0.0), (0.24, 0.07), (0.0, 0.07)], (0, 0, 2.72), WOOD3, rot(0, math.pi / 2), 14))
    parts.append(tube([(0, 0.2, 2.72), (0, 0.2, 1.55)], 0.02, WHITE, sides=4))
    parts.append(lathe([(0.0, 1.10), (0.18, 1.10), (0.24, 1.50), (0.20, 1.50), (0.0, 1.18)], (0, 0.2, 0), WOOD3, None, 12))
    parts += awning((0, 0, 3.35), 3.2, 1.35, 0.6, (RED, WHITE), None, 8, 0.05) + awning((0, 0, 3.35), 3.2, 1.35, 0.6, (RED, WHITE), rot(0, 0, math.pi), 8, 0.05)
    group("Puits", parts)
    export("puits_desert.glb")


def places():
    # Le Tambour : grand comme une maison, sur ses quatre pattes, deux mailloches, des cordes tendues.
    reset()
    parts = []
    for k in range(4):
        a = math.tau * (k + 0.5) / 4
        o = Vector((math.sin(a), math.cos(a), 0))
        parts.append(tube([o * 2.7, o * 2.0 + Vector((0, 0, 1.1)), o * 2.25 + Vector((0, 0, 2.3))], [0.34, 0.24, 0.20], WOOD2, sides=8))
        parts.append(ball(o * 2.72 + Vector((0, 0, 0.12)), (0.42, 0.42, 0.24), SAFFRON, u=12, v=8))
    prof = [(1.55, 0.8), (2.15, 1.3), (2.35, 2.1), (2.25, 2.9), (2.05, 3.35)]
    parts.append(lathe(prof, (0, 0, 0), "a5442c", None, 40))
    for z, r in ((1.25, 2.14), (2.95, 2.27)):
        parts.append(lathe([(r - 0.04, z - 0.14), (r + 0.07, z), (r - 0.04, z + 0.14)], (0, 0, 0), SAFFRON, None, 40))
    parts.append(lathe([(2.02, 3.28), (2.20, 3.34), (2.20, 3.52), (2.02, 3.56)], (0, 0, 0), WOOD3, None, 40))
    parts.append(lathe([(0.0, 3.60), (1.9, 3.56), (2.06, 3.52)], (0, 0, 0), "f7e3bd", None, 40))
    parts.append(lathe([(0.0, 3.615), (0.62, 3.612)], (0, 0, 0), "c8372c", None, 28))
    parts.append(lathe([(1.15, 3.600), (1.32, 3.598)], (0, 0, 0), BLUE, None, 32))
    pts = []
    for k in range(33):
        a, up = math.tau * k / 32, k % 2
        pts.append((math.sin(a) * (2.24 if up else 2.20), math.cos(a) * (2.24 if up else 2.20), 3.36 if up else 1.22))
    mids = []
    for p, q in zip(pts, pts[1:]):
        m = (Vector(p) + Vector(q)) / 2
        m = Vector((m.x, m.y, 0)).normalized() * 2.44 + Vector((0, 0, m.z))
        mids += [p, tuple(m)]
    parts.append(tube(mids + [pts[-1]], 0.05, "f7e3bd", sides=5))
    for k in range(8):
        a = math.tau * k / 8
        parts.append(box((2.37 * math.sin(a), 2.37 * math.cos(a), 2.1), (0.42, 0.04, 0.42), (BLUE, SAFFRON)[k % 2], rot(0, 0, -a) @ rot(0, math.pi / 4)))
    for s in (-1, 1):
        parts.append(tube([(1.0 * s, 0.4, 3.75), (3.2 * s, 1.5, 4.7)], 0.09, WOOD3, sides=8))
        parts.append(ball((0.95 * s, 0.38, 3.84), (0.34, 0.34, 0.30), RED, u=16, v=10))
    group("Tambour", parts)
    export("tambour.glb")
    # L'arrêt perdu : un abri de tôle à moitié ensablé, son banc, et la machine à billets qui marche encore.
    reset()
    lean = rot(0.0, -0.09, 0.0)
    parts = []
    for x in (-1.9, 1.9):
        for y in (-0.8, 0.55):
            parts.append(tube([(x, y, -0.4), (x, y, 2.5)], 0.07, "6f8fa3", sides=7))
    parts.append(box((0, -0.12, 2.56), (4.4, 1.9, 0.12), "3f7ea6"))
    for k in range(11):
        parts.append(tube([(-2.1 + 0.42 * k, -1.05, 2.66), (-2.1 + 0.42 * k, 0.82, 2.66)], 0.075, "4f93bd" if k % 2 else "a8623a", sides=6))
    parts.append(box((0, -0.82, 1.35), (3.8, 0.06, 1.7), "bfe0e8"))
    for z in (0.5, 2.2):
        parts.append(box((0, -0.80, z), (3.95, 0.10, 0.10), "6f8fa3"))
    parts.append(box((-0.5, -0.45, 0.62), (2.2, 0.55, 0.09), WOOD3))
    parts.append(box((-0.5, -0.70, 1.0), (2.2, 0.08, 0.40), WOOD3))
    put(parts, (0, 0, 0), lean)
    machine = [box((0, 0, 0.75), (0.78, 0.55, 1.6), "f08a35"), box((0, 0, 1.63), (0.86, 0.63, 0.14), "fff0d2"), box((0, 0.285, 1.18), (0.52, 0.03, 0.34), "2b3350"), box((0, 0.30, 1.18), (0.44, 0.03, 0.26), "8ff0c8"), box((0.0, 0.29, 0.62), (0.40, 0.04, 0.10), NIGHT), box((0.0, 0.36, 0.60), (0.24, 0.12, 0.02), "fff4d8"), box((0.24, 0.29, 0.86), (0.05, 0.05, 0.16), NIGHT)]
    machine += [ball((-0.2 + 0.13 * k, 0.29, 0.86), (0.045, 0.03, 0.045), c, u=8, v=6) for k, c in enumerate((RED, SAFFRON, GREEN))]
    parts += put(machine, (1.25, 0.05, 0.0), rot(0.0, 0.06, -0.12))
    for x, y, r, h in ((-1.6, -0.9, 1.8, 0.75), (2.0, -1.0, 1.4, 0.55), (-2.1, 0.5, 1.1, 0.40)):
        parts.append(ball((x, y, -0.1), (r, r * 0.8, h), "f0b56a", keep=lambda p: p.z > 0, u=24, v=12))
    group("Arret", parts)
    export("arret_perdu.glb")
    # Le ponton : des planches sur la mer de Paprika, un treuil et des seaux.
    reset()
    parts = []
    for k in range(22):
        parts.append(box((0.04 * math.sin(k * 5.1), 0.42 * k, 0.42), (2.1 + 0.12 * math.sin(k * 2.3), 0.36, 0.09), (WOOD3, "96643a", "b98048")[k % 3], rot(0, 0, 0.03 * math.sin(k * 3.7))))
    for y in (0.4, 3.2, 6.0, 8.8):
        for x in (-1.05, 1.05):
            parts.append(tube([(x, y, -2.6), (x, y, 1.0 if y > 3 else 0.55)], 0.12, WOOD2, sides=8))
            if y > 3:
                parts.append(ball((x, y, 1.02), (0.16, 0.16, 0.10), WHITE, u=10, v=6))
    for x in (-1.05, 1.05):
        parts.append(tube([(x, 3.2, 0.92), (x * 1.02, 4.6, 0.76), (x, 6.0, 0.92), (x * 1.02, 7.4, 0.76), (x, 8.8, 0.92)], 0.035, "f2e2b8", sides=5))
    parts += sack((0.7, 7.9, 0.46), 0.75, RED) + sack((0.35, 8.5, 0.46), 0.6, RED)
    parts.append(lathe([(0.0, 0.0), (0.20, 0.0), (0.26, 0.40), (0.22, 0.40), (0.0, 0.30)], (-0.65, 8.2, 0.46), WOOD3, None, 12))
    parts.append(lathe([(0.0, 0.33), (0.22, 0.33)], (-0.65, 8.2, 0.46), RED, None, 12))
    group("Ponton", parts)
    export("ponton_epices.glb")
    # Le panneau du village.
    reset()
    parts = []
    for x in (-1.75, 1.75):
        parts.append(lump((x, 0, -0.1), 0.42, 2.3, ADOBE, x, 0.7, 16, 2.0))
        parts.append(ball((x, 0, 2.55), (0.24, 0.24, 0.24), BLUE, u=12, v=8))
    parts.append(box((0, 0.0, 1.75), (3.1, 0.12, 0.95), WHITE))
    for z in (1.24, 2.26):
        parts.append(tube([(-1.6, 0, z), (1.6, 0, z)], 0.075, WOOD, sides=7))
    for k, c in enumerate((RED, SAFFRON, GREEN, "7a4128", SAFFRON, RED)):
        parts.append(tube([(-1.25 + 0.5 * k, 0, 1.2), (-1.25 + 0.5 * k, 0, 0.98)], 0.012, WOOD2, sides=4))
        parts.append(ball((-1.25 + 0.5 * k, 0, 0.86), (0.10, 0.10, 0.15), c, u=10, v=7))
    group("Panneau", parts)
    export("panneau_desert.glb")


def nature():
    green, green2 = "4f8f52", "6fb068"
    def limb(points, r):
        """Une colonne de cactus à côtes, bouts ronds, piquants clairs."""
        line = []
        for i in range(len(points) - 1):
            line += [Vector(points[i]).lerp(Vector(points[i + 1]), t / 3) for t in range(3)]
        line.append(Vector(points[-1]))
        radii = [r] * (len(line) - 1) + [r * 0.62]
        out = [tube(line, radii, green, sides=12), ball(line[-1], (r * 0.62, r * 0.62, r * 0.5), green2, u=12, v=8)]
        for k in range(6):
            a = math.tau * k / 6
            side = Vector((math.cos(a), math.sin(a), 0))
            out.append(tube([p + side * r * 0.96 for p in line[1 if len(points) > 3 else 0:-1]], r * 0.12, green2, sides=4))
        return out
    for name, make in (("cactus_a.glb", lambda: limb([(0, 0, -0.2), (0, 0, 1.6), (0.05, 0, 3.4)], 0.42) + limb([(0.2, 0, 1.3), (0.95, 0, 1.45), (1.1, 0, 1.9), (1.1, 0, 2.7)], 0.24) + limb([(-0.2, 0, 1.75), (-0.85, 0.1, 1.85), (-1.0, 0.1, 2.2), (-1.0, 0.1, 2.75)], 0.22)),
                       ("cactus_b.glb", lambda: limb([(0, 0, -0.2), (0, 0, 0.8), (0, 0, 1.7)], 0.36) + limb([(0.55, 0.3, -0.2), (0.6, 0.3, 0.5), (0.62, 0.3, 1.05)], 0.27) + limb([(-0.5, 0.25, -0.2), (-0.5, 0.25, 0.3), (-0.52, 0.25, 0.75)], 0.25))):
        reset()
        parts = make()
        tops = [(0.05, 0, 3.52), (1.1, 0, 2.78)] if name == "cactus_a.glb" else [(0, 0, 1.82), (0.62, 0.3, 1.14)]
        for t in tops:
            for k in range(6):
                a = math.tau * k / 6
                parts.append(ball(Vector(t) + Vector((0.12 * math.cos(a), 0.12 * math.sin(a), 0.03)), (0.09, 0.09, 0.05), "f27db0", u=8, v=5))
            parts.append(ball(Vector(t) + Vector((0, 0, 0.06)), (0.07, 0.07, 0.05), SAFFRON, u=8, v=5))
        group("Cactus", parts)
        export(name)
    # Une boule de piquants, fleurie.
    reset()
    parts = [ball((0, 0, 0.42), (0.62, 0.62, 0.52), green, u=18, v=12)]
    for k in range(10):
        a = math.tau * k / 10
        parts.append(tube([(0.62 * math.cos(a) * math.cos(t), 0.62 * math.sin(a) * math.cos(t), 0.42 + 0.53 * math.sin(t)) for t in [-0.6 + 2.0 * i / 8 for i in range(9)]], 0.055, green2, sides=4))
    for k in range(7):
        a = math.tau * k / 7
        parts.append(ball((0.16 * math.cos(a), 0.16 * math.sin(a), 0.95), (0.11, 0.11, 0.05), "ffb03c", u=8, v=5))
    parts.append(ball((0, 0, 0.99), (0.09, 0.09, 0.06), RED, u=8, v=5))
    group("Cactus", parts)
    export("cactus_c.glb")
    # Le palmier.
    reset()
    trunk = curve((0, 0, -0.3), (0.25, 0, 2.6), (1.15, 0, 5.2), 14)
    parts = []
    for i in range(13):
        a, b = Vector(trunk[i]), Vector(trunk[i + 1])
        r = 0.34 - 0.012 * i
        parts.append(tube([a, b + (b - a) * 0.10], [r * 0.84, r * 1.06], (WOOD3, "96643a")[i % 2], sides=10))
    head = Vector(trunk[-1])
    for k in range(9):
        a = math.tau * k / 9 + 0.2
        out = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-math.sin(a), math.cos(a), 0))
        long = 2.5 + 0.35 * math.sin(k * 2.7)
        rise = 0.75 if k % 2 else 0.35
        spine = lambda v: head + out * long * v + Vector((0, 0, rise * math.sin(math.pi * min(1, v * 1.1)) - 1.7 * v * v))
        parts.append(tube([spine(i / 8) for i in range(9)], [0.055] * 8 + [0.015], green2, sides=5))
        for s in (-1, 1):
            f = lambda u, v, d, s=s: spine(v) + side * s * u * (0.52 * math.sin(math.pi * min(1.0, 0.10 + 0.86 * v)) ** 0.7) * (0.72 + 0.28 * (int(v * 20) % 2)) - Vector((0, 0, 0.34 * u * u - d))
            parts.append(patch(lambda u, v, f=f: f(u, v, 0.0), green, 2, 20))
            parts.append(patch(lambda u, v, f=f: f(1 - u, v, -0.02), green, 2, 20))
    for k in range(3):
        a = math.tau * k / 3
        parts.append(ball(head + Vector((0.24 * math.cos(a), 0.24 * math.sin(a), -0.24)), (0.17, 0.17, 0.20), "8a4a2a", u=10, v=8))
    group("Palmier", parts)
    export("palmier.glb")
    # Un squelette de poisson, grand comme une barque : ce qui arrive quand on nage dans le sable.
    reset()
    bone = "fff4dc"
    spine = [(x, 0, 0.55 + 0.95 * math.sin(math.pi * (x + 2.4) / 5.2) * 0.75) for x in [-2.4 + 0.45 * i for i in range(12)]]
    parts = [tube(spine, 0.13, bone, sides=7)]
    for i in range(1, 11):
        p = Vector(spine[i])
        parts.append(ball(p, (0.15, 0.19, 0.19), bone, u=8, v=6))
        h = 1.15 * math.sin(math.pi * (i + 1) / 13)
        for s in (-1, 1):
            parts.append(tube(curve(p, p + Vector((-0.15, s * h * 1.05, 0.25)), p + Vector((-0.30, s * h * 0.95, -h * 1.0)), 7), [0.085, 0.08, 0.075, 0.07, 0.06, 0.05, 0.03], bone, sides=6))
        parts.append(tube([p, p + Vector((-0.22, 0, 0.62 * h))], [0.07, 0.02], bone, sides=6))
    tail = Vector(spine[0])
    for z in (0.9, -0.35):
        parts.append(tube([tail, tail + Vector((-0.5, 0, z * 0.55)), tail + Vector((-1.15, 0, z))], [0.12, 0.09, 0.02], bone, sides=6))
    head = Vector(spine[-1]) + Vector((0.75, 0, 0.0))
    parts.append(ball(head, (0.95, 0.62, 0.70), bone, u=20, v=14, bend=lambda p: Vector((p.x, p.y * (1 - 0.35 * max(p.x, 0)), p.z * (1 - 0.30 * max(p.x, 0))))))
    for s in (-1, 1):
        parts.append(ball(head + Vector((0.22, s * 0.50, 0.16)), (0.22, 0.13, 0.22), NIGHT, u=12, v=8))
        parts.append(tube([head + Vector((0.32, s * 0.45, -0.28)), head + Vector((0.95, s * 0.22, -0.26))], 0.03, NIGHT, sides=5))
        for k in range(4):
            parts.append(tube([head + Vector((0.40 + 0.14 * k, s * (0.44 - 0.05 * k), -0.24)), head + Vector((0.42 + 0.14 * k, s * (0.44 - 0.05 * k), -0.42))], [0.05, 0.01], "ffffff", sides=5))
    group("Os", parts)
    export("os_poisson.glb")
    # Un tas d'épices renversé et sa jarre, et des herbes sèches.
    reset()
    parts = cone((0, 0, -0.05), 0.95, 0.62, RED, False) + cone((0.85, 0.35, -0.05), 0.55, 0.36, SAFFRON, False)
    j = jug((0, 0, 0), 1.2, "b8583a")
    parts += put(j, (-1.15, 0.25, 0.42), rot(0, 1.35, 0.3))
    group("Tas", parts)
    export("tas_epices.glb")
    reset()
    dice = random.Random(4)
    parts = []
    for k in range(16):
        a, r = math.tau * k / 16, 0.10 + 0.12 * dice.random()
        out = Vector((math.cos(a), math.sin(a), 0))
        h = 0.55 + 0.45 * dice.random()
        parts.append(tube(curve(out * r, out * (r + 0.10) + Vector((0, 0, h * 0.8)), out * (r + 0.30 + 0.25 * dice.random()) + Vector((0, 0, h)), 5), [0.035, 0.035, 0.03, 0.02, 0.006], ("c9a24a", "a8863a", "dcbc6a")[k % 3], sides=4))
    group("Herbe", parts)
    export("herbe_seche.glb")


if __name__ == "__main__":
    todo = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["maisons", "marche", "lieux", "nature"]
    for one in todo:
        {"maisons": houses, "marche": market, "lieux": places, "nature": nature}[one]()
