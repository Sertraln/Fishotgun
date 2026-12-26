"""Sculpte ce que Mamie pose au Terminus dans sa rêverie (scripts/dream.gd) : le parasol, les deux transats, les valises
et la noix de coco. Le reste de l'image est un vrai coin du jeu.
À relancer depuis godot/ si un dessin change, puis --import :
blender --background --python tools/plage.py
Ici on regarde vers +Y : le premier plan est à y négatif."""
import math, os, sys
from mathutils import Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scarabee import reset, ball, tube, patch, group, export
from magouille import slab, turn_x, turn_y, turn_z

WOOD, WOOD2 = "a9764a", "c69460"
CREAM, RED, SAND = "fff3d6", "e5574f", "eccb86"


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


def cases(x, y):
    """Les valises de Papa et Maman : cuir, sangles, coins, poignée, étiquette."""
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


reset()
cases(-2.78, 0.25)
parasol((0.83, 0.42, 0.0), 0.07)
lounger("Transat1", (-0.18, -0.35, 0), math.pi - 0.24, "4f8fc4")
lounger("Transat2", (1.84, -0.35, 0), math.pi + 0.24, "f08a4a")
coconut()
export("plage.glb")
