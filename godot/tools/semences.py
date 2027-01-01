"""Sculpte le petit décor semé dans les nouvelles zones (tools/bake_semis.gd) : cailloux, rochers de grès,
arbres morts, herbes givrées. Les fleurs sont dans fleurs.py, les roches du volcan dans pierres.py. Des modèles très légers : on en voit des centaines à la fois.
À relancer depuis godot/ si un modèle change :
blender --background --python tools/semences.py"""
import math, os, random, sys
from mathutils import Euler, Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from scarabee import ball, tube, lathe, group, export, reset, obj
from scarabourg import rock
import bmesh


def blades(n, reach, tall, colors, seed, wide=0.09):
    """Des brins couchés tout autour ; deux triangles chacun."""
    dice = random.Random(seed)
    parts = []
    for color in colors:
        bm = bmesh.new()
        for k in range(n):
            a = dice.random() * math.tau
            r, h = reach * math.sqrt(dice.random()), tall * (0.6 + 0.5 * dice.random())
            foot = Vector((r * math.cos(a), r * math.sin(a), -0.05))
            out = Vector((math.cos(a), math.sin(a), 0))
            side = Vector((-out.y, out.x, 0)) * wide
            mid, tip = foot + out * h * 0.18 + Vector((0, 0, h * 0.6)), foot + out * h * 0.55 + Vector((0, 0, h))
            v = [bm.verts.new(p) for p in (foot - side, foot + side, mid + side * 0.7, mid - side * 0.7, tip)]
            bm.faces.new((v[0], v[1], v[2], v[3]))
            bm.faces.new((v[3], v[2], v[4]))
        parts.append(obj(bm, color, True))
    return parts


def make(name, parts):
    group("Semis", parts)
    export(name)


# Le Désert : du grès en strates, des cailloux.
reset()
parts = []
for k, (r, h, z, c) in enumerate(((1.25, 0.55, 0.12, "c9763e"), (1.05, 0.42, 0.62, "e39a58"), (0.98, 0.40, 1.02, "c9763e"), (0.66, 0.36, 1.42, "efb06c"))):
    parts.append(rock((0.10 * math.sin(k * 2.1), 0.10 * math.cos(k * 1.7), z), (r, r * 0.84, h), c, k + 3))
parts.append(rock((1.35, 0.45, 0.10), (0.5, 0.42, 0.34), "e39a58", 8))
make("rocher_sable.glb", parts)
reset()
make("cailloux_sable.glb", [rock((0, 0, 0.08), (0.34, 0.28, 0.20), "d98d50", 1), rock((0.42, 0.16, 0.04), (0.20, 0.17, 0.13), "efb06c", 2), rock((-0.22, 0.34, 0.03), (0.15, 0.13, 0.10), "c9763e", 3)])
# La Mine : des éclats, avec un brin d'argent.
reset()
make("eclats_mine.glb", [rock((0, 0, 0.10), (0.36, 0.30, 0.24), "7f8aa3", 4), rock((0.42, -0.12, 0.05), (0.22, 0.19, 0.15), "5c667e", 5), rock((-0.30, 0.28, 0.04), (0.17, 0.15, 0.12), "909bb4", 6),
                         tube([(0.10, 0.22, 0.0), (0.18, 0.30, 0.34)], [0.07, 0.01], "f4faff", sides=4, flat=True)])
# La Banquise : des herbes prises dans le givre, des mottes de neige.
reset()
make("herbe_givre.glb", blades(10, 0.42, 0.50, ("9dbfdd", "f1f6fd", "7fa6b8"), 7) + [ball((0, 0, -0.03), (0.55, 0.45, 0.14), "f1f6fd", keep=lambda p: p.z > 0, u=10, v=6)])
# Un arbre mort, pour la Mine, le Désert et le volcan.
reset()
bark, bark2 = "6a5348", "4f3c36"
trunk = [(0, 0, -0.2), (0.10, 0.05, 1.1), (-0.08, 0.02, 2.1), (0.12, 0.0, 3.0)]
parts = [tube(trunk, [0.32, 0.22, 0.17, 0.06], bark, sides=7)]
for foot, tip, bend, r in (((0.05, 0, 1.2), (1.15, 0.25, 2.2), (0.8, 0.1, 1.25), 0.11), ((-0.05, 0, 1.75), (-1.05, -0.3, 2.7), (-0.8, -0.15, 1.8), 0.10), ((-0.02, 0, 2.2), (0.75, -0.55, 3.2), (0.5, -0.3, 2.3), 0.08), ((-0.05, 0, 2.4), (-0.45, 0.6, 3.4), (-0.35, 0.4, 2.6), 0.07)):
    a, b, c = Vector(foot), Vector(bend), Vector(tip)
    parts.append(tube([a, a.lerp(b, 0.7), b.lerp(c, 0.4), c], [r, r * 0.85, r * 0.6, 0.015], bark2, sides=5))
    d = b.lerp(c, 0.45)
    parts.append(tube([d, d + Vector((0.28 * (1 if c.x > 0 else -1), 0.22, 0.42))], [r * 0.5, 0.01], bark, sides=4))
for k in range(4):
    a = math.tau * k / 4 + 0.4
    parts.append(tube([(0.12 * math.cos(a), 0.12 * math.sin(a), 0.32), (0.55 * math.cos(a), 0.55 * math.sin(a), -0.08)], [0.14, 0.04], bark, sides=5))
make("arbre_mort.glb", parts)
# L'herbe sèche qui roule au vent du Désert (scripts/airs.gd) : une pelote de brindilles, creuse, centrée sur elle-même.
reset()
dice = random.Random(9)
parts = []
for k in range(24):
    turn = Euler((dice.random() * 6.28, dice.random() * 6.28, dice.random() * 6.28)).to_matrix()
    r, long = 0.36 + 0.16 * dice.random(), 2.4 + 2.2 * dice.random()
    pts = [turn @ Vector((math.cos(long * i / 8) * r, math.sin(long * i / 8) * r, 0.16 * math.sin(i * 0.9 + k))) for i in range(9)]
    parts.append(tube(pts, [0.012, 0.026, 0.030, 0.030, 0.028, 0.026, 0.022, 0.016, 0.004], ("b98d48", "94703a", "d2ad62", "7c5c34")[k % 4], sides=3))
make("virevoltant.glb", parts)
