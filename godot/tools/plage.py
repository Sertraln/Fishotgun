"""Sculpte la plage du Terminus que Mamie imagine (scripts/dream.gd) : l'abri de bus en paille et les valises, deux
palmiers, le parasol, les transats, le château de sable, la planche, les îles au loin.
À relancer depuis godot/ si un dessin change, puis --import :
blender --background --python tools/plage.py
Ici on regarde vers +Y : le premier plan est à y négatif. Le sable et la mer sont peints par shaders/lagon.gdshader.
Les couronnes des palmiers (Palme1, Palme2), le Voilier, le Coco et les nuages (Nuage1 à 3) sont à part : ils bougent."""
import bmesh, math, os, sys
import numpy as np
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scarabee import reset, obj, ball, tube, curve, lathe, patch, group, export
from magouille import slab, fin, turn_x, turn_y, turn_z

WOOD, WOOD2, DARK = "a9764a", "c69460", "6e472c"
STRAW = ["d9b265", "e8c97e", "c79a4c"]
CREAM, RED, SAND, SAND2 = "fff3d6", "e5574f", "eccb86", "d6ae66"
LEAF = ["3f8f4c", "5bab54", "86c962"]
rng = np.random.default_rng(4)
R = lambda a=1.0: float(rng.uniform(-a, a))


def palm(name, foot, top, lean, big=1.0):
    """Un tronc annelé qui se courbe, et une couronne de palmes à folioles."""
    n = 26
    line = curve(foot, lean, top, n)
    wide = lambda t: (0.20 - 0.085 * t + 0.10 * max(0, 1 - t * 9)) * big
    parts = [tube(line, [wide(i / (n - 1)) * (1.10 if i % 2 else 0.94) for i in range(n)], WOOD, sides=12, flat=True)]
    # Un anneau sombre sous chaque écaille du tronc.
    for i in range(2, n - 1, 2):
        way = (line[i + 1] - line[i]).normalized() * 0.018
        parts.append(tube([line[i] - way, line[i] + way], wide(i / (n - 1)) * 0.985, DARK, sides=12))
    top = Vector(top)
    group(name + "_tronc", parts)
    leaves = [ball(top + Vector((0, 0, -0.02)), (0.17 * big, 0.17 * big, 0.14 * big), LEAF[0])]
    for a in (0.4, 2.4, 4.5):
        leaves.append(ball(top + Vector((0.15 * math.cos(a), -0.06 + 0.12 * math.sin(a), -0.17)) * 1.0, (0.115 * big,) * 3, "7a4c2c", u=14, v=10))
    for k in range(11):
        a = math.tau * k / 11 + 0.16 * R()
        high, far = (0.50, 1.22) if k % 2 else (0.30, 1.38)
        out = Vector((math.cos(a), math.sin(a) * 0.9, 0))
        tip = top + (out * far + Vector((0, 0, -0.52 - 0.18 * (k % 3)))) * big
        rib = curve(top, top + (out * far * 0.55 + Vector((0, 0, high))) * big, tip, 13)
        color = LEAF[k % 3]
        leaves.append(tube(rib, [0.026 * big * (1 - 0.75 * i / 12) for i in range(13)], LEAF[2] if k % 3 != 2 else CREAM, sides=5))
        flat = Vector((-math.sin(a), math.cos(a), 0))
        bm = bmesh.new()
        for i in range(1, 25):
            # Une foliole : large à sa base, pointue, qui retombe.
            t = i / 24
            q = t * 12
            j = min(11, int(q))
            p = Vector(rib[j]).lerp(Vector(rib[j + 1]), q - j)
            ahead = (Vector(rib[j + 1]) - Vector(rib[j])).normalized()
            long = (0.40 * math.sin(math.pi * min(1, 0.14 + 0.84 * t)) ** 0.75 + 0.05) * big
            for s in (-1, 1):
                end = p + flat * s * long * 0.86 + ahead * long * 0.50 + Vector((0, 0, -long * 0.42))
                mid = p.lerp(end, 0.45) + Vector((0, 0, long * 0.07))
                w = ahead * 0.036 * big
                v = [bm.verts.new(x) for x in (p - w * 0.7, mid - w, end, mid + w, p + w * 0.7)]
                bm.faces.new(v)
        leaves.append(obj(bm, color, True))
    group(name, leaves, tuple(top))


def parasol(at, tilt, r=1.22, gores=10):
    turn = turn_y(tilt)
    P = lambda x, y, z: Vector(at) + turn @ Vector((x, y, z))
    top = 2.62
    parts = [tube([P(0, 0, -0.1), P(0, 0, top + 0.44)], 0.036, CREAM, sides=10)]
    for i in range(0, 9):
        parts.append(tube([P(0, 0, 0.10 + 0.29 * i), P(0, 0, 0.20 + 0.29 * i)], 0.0385, "e8b04e", sides=10))
    def cloth(a, k):
        """k : 0 à la pointe, 1 au bord ; la toile creuse entre deux baleines."""
        g = (a / math.tau * gores) % 1
        dip = math.sin(math.pi * g)
        out = r * k * (1 - 0.045 * dip * k)
        return P(out * math.cos(a), out * math.sin(a), top + 0.40 - 0.44 * k ** 1.55 - 0.045 * dip * k)
    for g in range(gores):
        a0, a1 = math.tau * g / gores, math.tau * (g + 1) / gores
        color = RED if g % 2 else CREAM
        parts.append(patch(lambda u, v: cloth(a0 + (a1 - a0) * u * 0.9999, v), color, 6, 8))
        # Le volant : festonné, il pend au bord.
        def fringe(u, v):
            q = cloth(a0 + (a1 - a0) * u * 0.9999, 1.0)
            return q - turn @ Vector((0, 0, v * (0.10 + 0.075 * abs(math.sin(math.pi * u * 2)))))
        parts.append(patch(fringe, CREAM if g % 2 else RED, 12, 2))
        parts.append(tube([cloth(a0 + 1e-4, k / 6) + Vector((0, 0, 0.004)) for k in range(7)], 0.013, "e8b04e", sides=5))
        # Les baleines, par-dessous.
        parts.append(tube([P(0, 0, top - 0.32), cloth(a0, 0.62) - Vector((0, 0, 0.02))], 0.011, WOOD, sides=5))
    parts.append(ball(P(0, 0, top + 0.46), (0.055, 0.055, 0.065), "e8b04e"))
    # Un petit tas de sable au pied.
    parts.append(ball(Vector(at), (0.30, 0.26, 0.12), SAND, u=16, v=8))
    group("Parasol", parts)


def lounger(name, at, turn, color):
    """Repère du transat : on y est assis face à +Y, puis il tourne vers la mer ou vers nous."""
    parts = []
    line = [Vector(p) for p in ((0, 0.62, 0.50), (0, 0.42, 0.40), (0, 0.10, 0.33), (0, -0.22, 0.35), (0, -0.46, 0.50), (0, -0.70, 0.92), (0, -0.92, 1.36), (0, -1.08, 1.72))]
    def sling(v):
        q = v * (len(line) - 1)
        i = min(len(line) - 2, int(q))
        return line[i].lerp(line[i + 1], q - i)
    # Sept rayures dans la longueur, un rouleau à chaque bout.
    for k in range(7):
        x0, x1 = -0.40 + 0.80 * k / 7, -0.40 + 0.80 * (k + 1) / 7
        parts.append(patch(lambda u, v: sling(v) + Vector((x0 + (x1 - x0) * u, 0, -0.018 * math.cos(math.pi * (x0 + (x1 - x0) * u) / 0.8))), color if k % 2 == 0 else CREAM, 1, 24))
    for p in (line[0], line[-1]):
        parts.append(tube([p + Vector((-0.47, 0, 0)), p + Vector((0.47, 0, 0))], 0.034, WOOD2, sides=10))
    for s in (-1, 1):
        x = 0.455 * s
        parts.append(tube([(x, 0.70, 0.54), (x, -0.62, 0.02)], 0.032, WOOD, sides=8))
        parts.append(tube([(x, 0.50, 0.02), (x, -0.40, 0.55), (x, -1.12, 1.80)], 0.032, WOOD, sides=8))
        # L'accoudoir, arrondi, et son boulon.
        parts.append(slab((0.085, 0.72, 0.035), (x * 1.06, -0.10, 0.70), WOOD2, 0.014))
        parts.append(tube([(x, 0.18, 0.70), (x, 0.18, 0.34)], 0.024, WOOD, sides=8))
        parts.append(ball((x + 0.034 * s, 0.045, 0.285), (0.018, 0.026, 0.026), "e8b04e", u=10, v=6))
    for y, z in ((-0.60, 0.05), (0.48, 0.05)):
        parts.append(tube([(-0.46, y, z), (0.46, y, z)], 0.026, WOOD, sides=8))
    # Un coussin sous la nuque.
    parts.append(ball((0, -0.94, 1.60), (0.30, 0.09, 0.12), CREAM, turn=turn_x(0.45)))
    o = group(name, parts)
    o.location, o.rotation_euler = at, (0, 0, turn)


def coconut():
    """Une noix de coco ouverte : la paille, et la petite ombrelle."""
    parts = [ball((0, 0, 0), (0.105, 0.105, 0.115), "7a4c2c", keep=lambda p: p.z < 0.55), ball((0, 0, 0.030), (0.088, 0.088, 0.036), CREAM), ball((0, 0, 0.046), (0.070, 0.070, 0.026), "fbe7ad")]
    parts.append(tube([(0.02, 0.0, 0.02), (0.035, 0.0, 0.22), (0.085, 0.0, 0.26)], 0.011, RED, sides=7))
    parts.append(tube([(-0.03, 0, 0.02), (-0.06, 0, 0.21)], 0.005, WOOD2, sides=5))
    for k in range(8):
        a0 = math.tau * k / 8
        parts.append(patch(lambda u, v: Vector((-0.062, 0, 0.225)) + turn_y(-0.18) @ Vector((0.088 * v * math.cos(a0 + math.tau * u / 8), 0.088 * v * math.sin(a0 + math.tau * u / 8), -0.045 * v)), "f06a8a" if k % 2 else "ffd35e", 2, 2))
    group("Coco", parts)


def shelter(x, y):
    """L'abri de bus : quatre troncs, un banc, un toit de paille en trois rangs, et les valises posées devant."""
    parts = []
    for px in (-0.78, 0.78):
        for py in (-0.30, 0.42):
            parts.append(tube(curve((x + px, y + py, -0.05), (x + px + 0.03 * R(), y + py, 0.9), (x + px * 0.97, y + py, 1.86), 7), [0.062 + 0.006 * (i % 2) for i in range(7)], WOOD, sides=9))
            for z in (1.66, 1.70, 1.74):
                parts.append(tube([(x + px * 0.97, y + py, z - 0.013), (x + px * 0.97, y + py, z + 0.013)], 0.078, "efdcae", sides=10))
    # Le fond, en cannes serrées, et le banc.
    for i in range(15):
        q = x - 0.74 + 1.48 * i / 14
        parts.append(tube([(q, y + 0.42, 0.10), (q + 0.012 * R(), y + 0.42, 1.52 + 0.03 * R())], 0.040, ["dcb26c", "c99a54", "e6c484"][i % 3], sides=7))
    for z in (0.40, 1.28):
        parts.append(tube([(x - 0.80, y + 0.375, z), (x + 0.80, y + 0.375, z)], 0.030, WOOD, sides=7))
    for k in range(3):
        parts.append(slab((1.42, 0.115, 0.045), (x, y + 0.03 + 0.13 * k, 0.45), [WOOD2, WOOD, WOOD2][k], 0.012))
    for s in (-0.55, 0.55):
        parts.append(slab((0.09, 0.36, 0.40), (x + s, y + 0.16, 0.22), DARK, 0.012))
    # Le toit : trois rangs de paille, chaque brin un peu à sa façon.
    for row in range(4):
        low, high = 1.74 + 0.20 * row, 2.02 + 0.20 * row
        out, back = 0.66 - 0.155 * row, 0.46 - 0.155 * row
        half = 1.06 - 0.17 * row
        for side in (-1, 1):
            for i in range(int(half * 26)):
                q = -half + 2 * half * (i + 0.5) / int(half * 26)
                a = Vector((x + q * 0.90, y + 0.06 + side * back, high))
                b = Vector((x + q * 1.04 + 0.02 * R(), y + 0.06 + side * (out + 0.02 * R()), low - 0.05 - 0.05 * abs(R())))
                parts.append(tube([a, a.lerp(b, 0.6), b], [0.045, 0.046, 0.018], STRAW[int(rng.integers(3))], sides=5, squash=0.6))
        for s in (-1, 1):
            for i in range(9 - 2 * row):
                q = (i + 0.5) / (9 - 2 * row) * 2 - 1
                a = Vector((x + s * (half - 0.16), y + 0.06 + q * back, high))
                b = Vector((x + s * (half + 0.06), y + 0.06 + q * out, low - 0.05 - 0.05 * abs(R())))
                parts.append(tube([a, b], [0.045, 0.020], STRAW[int(rng.integers(3))], sides=5, squash=0.6))
    parts.append(tube([(x - 0.52, y + 0.06, 2.62), (x + 0.52, y + 0.06, 2.62)], 0.075, STRAW[2], sides=9))
    for q in (-0.42, 0, 0.42):
        parts.append(tube([(x + q - 0.025, y + 0.06, 2.62), (x + q + 0.025, y + 0.06, 2.62)], 0.086, "efdcae", sides=10))
    # La pancarte pend à deux cordes ; son nom est écrit par le jeu.
    for s in (-0.58, 0.58):
        parts.append(tube([(x + s, y - 0.46, 1.78), (x + s, y - 0.50, 1.50)], 0.014, "efdcae", sides=6))
    turn = turn_y(0.035)
    parts.append(slab((1.62, 0.07, 0.46), (x, y - 0.50, 1.32), DARK, 0.03, turn))
    parts.append(slab((1.52, 0.07, 0.37), (x, y - 0.52, 1.32), CREAM, 0.02, turn))
    for sx in (-0.70, 0.70):
        parts.append(ball(Vector((x, y - 0.565, 1.32)) + turn @ Vector((sx, 0, 0.12)), (0.022, 0.012, 0.022), "e8b04e", u=10, v=6))
    group("Abri", parts)
    # Les valises de Papa et Maman : cuir, sangles, coins, poignée, étiquette.
    def case(cx, cy, w, h, d, skin, dark, lean):
        turn = turn_z(lean)
        at = lambda p: Vector((cx, cy, 0)) + turn @ Vector(p)
        bits.append(slab((w, d, h), at((0, 0, h / 2 + 0.02)), skin, 0.035, turn))
        for q in (-0.27, 0.27):
            bits.append(slab((0.055, d + 0.02, h + 0.018), at((q * w, 0, h / 2 + 0.02)), dark, 0.008, turn))
            bits.append(slab((0.075, 0.02, 0.055), at((q * w, -d / 2 - 0.014, h * 0.68)), "ffcf5a", 0.006, turn))
        for sx in (-1, 1):
            for z in (0.03, h + 0.01):
                bits.append(ball(at((sx * w * 0.47, 0, z)), (0.045, d * 0.52, 0.045), dark, turn=turn, u=12, v=8))
        bits.append(tube([at(p) for p in ((-0.09, 0, h + 0.01), (-0.075, 0, h + 0.075), (0.075, 0, h + 0.075), (0.09, 0, h + 0.01))], 0.017, dark, sides=7))
        bits.append(slab((0.12, 0.012, 0.09), at((0.02 * w, -d / 2 - 0.012, h * 0.36)), CREAM, 0.004, turn_y(0.2) @ turn))
    bits = []
    case(x - 0.30, y - 0.92, 0.56, 0.42, 0.20, "c25b45", "7c3429", 0.22)
    case(x + 0.22, y - 0.78, 0.46, 0.56, 0.20, "5f86b8", "38547c", -0.18)
    group("Valises", bits)


def castle(x, y):
    parts = [ball((x, y, 0.0), (0.68, 0.46, 0.09), SAND2, u=22, v=8)]
    def tower(tx, ty, r, h, flag=None):
        parts.append(lathe([(0, 0), (r * 1.18, 0), (r, h * 0.18), (r * 0.94, h * 0.80), (r * 1.14, h * 0.86), (r * 1.14, h), (r * 0.86, h), (r * 0.86, h * 0.93), (0, h * 0.93)], (x + tx, y + ty, 0.02), SAND, n=18))
        for k in range(6):
            a = math.tau * k / 6 + 0.3
            parts.append(slab((r * 0.52, r * 0.30, h * 0.14), (x + tx + r * math.cos(a), y + ty + r * math.sin(a), 0.02 + h * 1.05), SAND, 0.006, turn_z(a + math.pi / 2)))
        parts.append(slab((r * 0.34, 0.03, h * 0.22), (x + tx, y + ty - r * 0.95, h * 0.56), SAND2, 0.004))
        if flag:
            top = 0.02 + h * 1.02
            parts.append(tube([(x + tx, y + ty, top - 0.1), (x + tx, y + ty, top + 0.34)], 0.010, WOOD, sides=6))
            parts.append(fin([(0, 0), (0.20, 0.055), (0, 0.13)], (x + tx + 0.008, y + ty, top + 0.20), flag, None, 0.008))
    tower(-0.36, 0.10, 0.125, 0.40)
    tower(0.34, 0.08, 0.135, 0.46, "4f9fd0")
    tower(0.0, 0.16, 0.165, 0.66, RED)
    for x0, x1, h in ((-0.26, -0.13, 0.26), (0.13, 0.24, 0.26)):
        parts.append(slab((x1 - x0 + 0.05, 0.12, h), (x + (x0 + x1) / 2, y + 0.06, h / 2), SAND, 0.01))
        for q in (0.2, 0.8):
            parts.append(slab((0.055, 0.12, 0.06), (x + x0 + (x1 - x0) * q, y + 0.06, h + 0.025), SAND, 0.006))
    # La grande porte, des coquillages au-dessus.
    parts.append(ball((x, y - 0.005, 0.10), (0.070, 0.02, 0.125), "8a6438", u=14, v=10))
    for q in (-0.055, 0.0, 0.055):
        parts.append(ball((x + q, y - 0.02, 0.27 + 0.02 * (q == 0)), (0.022, 0.014, 0.020), "ffd9dc", u=8, v=6))
    # Le seau et la pelle.
    bx, by = x - 0.80, y - 0.16
    parts.append(lathe([(0, 0), (0.105, 0), (0.145, 0.24), (0.158, 0.24), (0.158, 0.27), (0.132, 0.27), (0.10, 0.03), (0, 0.03)], (bx, by, 0.0), "4f9fd0", n=18))
    parts.append(lathe([(0.123, 0.10), (0.132, 0.10), (0.139, 0.155), (0.130, 0.155)], (bx, by, 0.0), "ffd35e", n=18))
    parts.append(ball((bx, by, 0.245), (0.13, 0.13, 0.06), SAND, u=14, v=8))
    parts.append(tube([(bx + 0.15 * math.cos(a), by - 0.10 * math.sin(a), 0.25 - 0.11 * math.sin(a)) for a in [math.pi * i / 10 for i in range(11)]], 0.009, CREAM, sides=6))
    parts.append(tube([(bx + 0.02, by, 0.24), (bx - 0.085, by - 0.02, 0.52)], 0.017, RED, sides=7))
    parts.append(tube([(bx - 0.13, by - 0.02, 0.51), (bx - 0.045, by - 0.02, 0.54)], 0.019, RED, sides=7))
    group("Chateau", parts)


def star(parts, x, y, r, color, lit, turn=0.3):
    bm = bmesh.new()
    rim = [bm.verts.new((x + (r if k % 2 == 0 else r * 0.46) * math.cos(turn + math.tau * k / 10), y + (r if k % 2 == 0 else r * 0.46) * math.sin(turn + math.tau * k / 10), 0.015)) for k in range(10)]
    hub = bm.verts.new((x, y, r * 0.42))
    for k in range(10):
        bm.faces.new((rim[k], rim[(k + 1) % 10], hub))
    parts.append(obj(bm, color))
    for k in range(5):
        a = turn + math.tau * k / 5
        for q in (0.35, 0.62):
            parts.append(ball((x + r * q * math.cos(a), y + r * q * math.sin(a), 0.02 + r * 0.42 * (1 - q)), (0.014, 0.014, 0.012), lit, u=7, v=5))


def shell(parts, x, y, r, color, turn):
    for k in range(7):
        a = turn + (k - 3) * 0.34
        parts.append(tube([(x, y, 0.02), (x + r * 0.6 * math.cos(a), y + r * 0.6 * math.sin(a), 0.055), (x + r * math.cos(a), y + r * math.sin(a), 0.015)], [0.012, 0.030, 0.026], color if k % 2 else CREAM, sides=6))


def bits_and_bobs():
    parts = []
    star(parts, -0.62, -2.35, 0.17, "f08a4a", "ffd9a0")
    star(parts, 3.35, -2.20, 0.12, "e5748f", "ffd3dc", 0.9)
    shell(parts, 0.62, -2.55, 0.13, "f3a6a0", 1.4)
    shell(parts, -2.0, -2.10, 0.10, "e9b98a", 1.9)
    for x, y, r in ((1.35, -2.25, 0.05), (1.46, -2.33, 0.035), (-1.35, -2.42, 0.045), (4.4, -1.9, 0.07)):
        parts.append(ball((x, y, 0.01), (r, r * 0.8, r * 0.6), "b9a58c", u=10, v=7))
    # Le ballon, six quartiers.
    at, r = Vector((2.92, -1.55, 0.27)), 0.27
    tilt = turn_x(0.5) @ turn_y(0.4)
    for k in range(6):
        a0 = math.tau * k / 6
        parts.append(patch(lambda u, v: at + tilt @ Vector((r * math.sin(math.pi * v) * math.cos(a0 + math.tau * u / 6), r * math.sin(math.pi * v) * math.sin(a0 + math.tau * u / 6), r * math.cos(math.pi * v))), [RED, CREAM, "4f9fd0", CREAM, "ffd35e", CREAM][k], 5, 14))
    for s in (-1, 1):
        parts.append(ball(at + tilt @ Vector((0, 0, s * r * 0.985)), (0.05, 0.05, 0.05), CREAM, u=10, v=6))
    # La table basse entre les transats : une rondelle de tronc.
    parts.append(lathe([(0, 0), (0.17, 0), (0.15, 0.12), (0.16, 0.36), (0.27, 0.40), (0.27, 0.45), (0, 0.45)], (0.83, -0.62, 0), WOOD, n=18))
    for k in (0.24, 0.16, 0.08):
        parts.append(lathe([(k - 0.012, 0.4505), (k, 0.456), (k + 0.012, 0.4505)], (0.83, -0.62, 0), WOOD2, n=20))
    # Une radio, qui grésille sur la table.
    parts.append(slab((0.25, 0.11, 0.17), (0.83, -0.60, 0.54), "e8b04e", 0.02))
    for s in (-0.062, 0.062):
        parts.append(ball((0.83 + s, -0.658, 0.535), (0.042, 0.012, 0.042), DARK, u=14, v=8))
    parts.append(tube([(0.92, -0.60, 0.62), (1.02, -0.58, 0.88)], 0.007, CREAM, sides=5))
    group("Choses", parts)
    # La planche, plantée dans le sable contre le palmier.
    bits = []
    turn = turn_y(0.13)
    outline = lambda k, w: [Vector((w * math.sin(math.pi * t) ** 0.62 * s, 0, 1.92 * k * (t - 0.5))) for s, ts in ((1, [i / 14 for i in range(15)]), (-1, [1 - i / 14 for i in range(1, 14)])) for t in ts]
    for k, w, color, y in ((1.0, 0.26, "4fb8c9", 0.0), (0.93, 0.225, CREAM, -0.020), (0.80, 0.085, RED, -0.040)):
        bits.append(fin([(p.x, p.z) for p in outline(k, w)], (4.02, -0.72 + y, 0.88), color, turn, 0.035))
    group("Planche", bits)


def far_away():
    """Deux îles, avec leurs plages et leurs petits palmiers, et un voilier."""
    parts = []
    def isle(x, y, wide, lumps):
        parts.append(ball((x, y, -0.12), (wide, 1.6, 0.36), "f1dca4", u=26, v=8))
        for dx, r, h, c in lumps:
            parts.append(ball((x + dx, y + 0.3, 0.0), (r, 1.2, h), c, u=16, v=10))
        for dx, h in ((-wide * 0.72, 1.3), (-wide * 0.60, 1.0), (wide * 0.74, 1.15)):
            foot = Vector((x + dx, y - 0.9, 0.1))
            top = foot + Vector((0.28, 0, h))
            parts.append(tube(curve(foot, foot + Vector((0, 0, h * 0.6)), top, 6), 0.06, WOOD, sides=6))
            for k in range(7):
                a = math.tau * k / 7
                parts.append(tube(curve(top, top + Vector((0.4 * math.cos(a), 0.4 * math.sin(a), 0.22)), top + Vector((0.72 * math.cos(a), 0.72 * math.sin(a), -0.22)), 5), [0.05, 0.09, 0.08, 0.05, 0.01], LEAF[k % 3], sides=5, squash=0.4))
    isle(-7.6, 27, 4.4, ((-1.4, 1.8, 1.5, "5a9e64"), (0.6, 2.2, 2.5, "4c8d63"), (2.3, 1.5, 1.2, "6db26a")))
    isle(8.6, 32, 3.6, ((-0.9, 1.5, 1.2, "6db26a"), (0.8, 1.8, 1.9, "5a9e64")))
    group("Iles", parts)
    boat = []
    boat.append(loft_boat())
    boat.append(tube([(0, 0, 0.2), (0, 0, 2.5)], 0.035, DARK, sides=6))
    for side, color in ((1, CREAM), (-1, RED)):
        boat.append(patch(lambda u, v: Vector((side * (0.06 + (0.95 if side > 0 else 0.72) * (1 - v) * u), -0.10 * math.sin(math.pi * u) * (1 - v), 0.42 + (1.98 if side > 0 else 1.7) * v)), color, 8, 8))
    group("Voilier", boat)


def loft_boat():
    bm = bmesh.new()
    rows = []
    for i in range(9):
        t = i / 8
        w = 0.34 * math.sin(math.pi * (0.08 + 0.84 * t)) ** 0.7
        x = -0.95 + 1.9 * t
        rows.append([bm.verts.new((x, y * w, z + 0.10 * (2 * t - 1) ** 2)) for y, z in ((-1, 0.34), (-0.8, 0.08), (0, -0.08), (0.8, 0.08), (1, 0.34))])
    for a, b in zip(rows, rows[1:]):
        for k in range(5):
            bm.faces.new((a[k], a[(k + 1) % 5], b[(k + 1) % 5], b[k]))
    bm.faces.new(rows[0]); bm.faces.new(rows[-1])
    return obj(bm, "b5563f")


def clouds():
    """De gros nuages dodus : le ventre bleuté, le dessus blanc."""
    for n, (x, z, big, seed) in enumerate(((-14.5, 6.6, 1.0, 1), (1.0, 8.2, 0.8, 5), (12.5, 7.4, 1.0, 9))):
        r = np.random.default_rng(seed)
        parts = []
        lumps = [(-1.7, 0.0, 0.62), (-0.95, 0.42, 0.86), (0.05, 0.72, 1.05), (1.0, 0.36, 0.88), (1.8, 0.0, 0.64), (0.4, 0.0, 0.8), (-0.6, -0.05, 0.75)]
        for dx, dz, s in lumps:
            s *= float(r.uniform(0.9, 1.1))
            keep = lambda p: p.z > -0.62
            parts.append(ball((dx * big, 0.0, dz * big), (s * big, 0.5 * big, s * 0.80 * big), "cfe4f2", u=22, v=14))
            parts.append(ball((dx * big - 0.05, -0.22 * big, (dz + 0.16) * big), (s * 0.93 * big, 0.5 * big, s * 0.72 * big), "ffffff", u=22, v=14))
        o = group("Nuage%d" % (n + 1), parts)
        o.location = (x, 30, z)


reset()
shelter(-2.78, 0.25)
palm("Palme1", (3.62, 0.55, -0.05), (3.02, 0.40, 3.02), (4.55, 0.5, 1.5))
palm("Palme2", (4.35, 1.15, -0.05), (4.95, 1.05, 2.45), (4.05, 1.1, 1.3), 0.88)
parasol((0.83, 0.42, 0.0), 0.07)
lounger("Transat1", (-0.18, -0.35, 0), math.pi - 0.24, "4f8fc4")
lounger("Transat2", (1.84, -0.35, 0), math.pi + 0.24, "f08a4a")
coconut()
castle(-1.12, -1.60)
bits_and_bobs()
far_away()
clouds()
export("plage.glb")
