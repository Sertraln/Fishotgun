"""Sculpte les habitants des quatre autres villages, avec les outils de scarabee.py : pingouins de la Banquise, abeilles de
la Ruche, scorpions du Désert, taupes de la Mine.
À relancer depuis godot/ si un modèle change :
blender --background --python tools/habitants.py [-- pingouins abeilles gardiennes scorpions taupes]
Chacun a les nœuds « Corps », « Tete » et « Bras » (le bras qui bouge, pivot à l'épaule)."""
import math, os, sys
from mathutils import Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import scarabee as s_
from scarabee import ball, tube, lathe, patch, curve, group, export, reset, rot, limb, scarf, on_head, BLACK, WHITE
from visage import visage

GOLD = "ffd257"


def both(at, color, nu, nv):
    """Une surface qu'on voit des deux côtés."""
    return [patch(at, color, nu, nv), patch(lambda u, v: at(1 - u, v) + Vector((0, -0.006, 0)), color, nu, nv)]


def head(at, r, color):
    s_.HEAD_AT, s_.HEAD_R = at, r
    return ball(at, r, color, u=32, v=20)


# --- Pingouins -----------------------------------------------------------------------------------------------------------

def flipper(s, color, tip):
    a = Vector((0.36 * s, 0.0, 0.98))
    return tube([a, a.lerp(Vector(tip), 0.45) + Vector((0.06 * s, 0, 0)), a.lerp(Vector(tip), 0.8), Vector(tip)], [0.085, 0.135, 0.105, 0.02], color, sides=12, squash=0.42)


def penguin(name, coat, tall, look, beak="open", hat=None, more=None, wave=False):
    """Un œuf en smoking : le manteau dans le dos, le ventre blanc, des pieds trop grands."""
    reset()
    SKIN = coat
    z = 0.62 * tall
    parts = []
    for s in (-1, 1):
        for a in (-0.45, 0.0, 0.45):
            parts.append(ball((0.17 * s + 0.11 * math.sin(a), 0.16 + 0.10 * math.cos(a), 0.05), (0.065, 0.13, 0.05), "ffa53a", turn=rot(0, 0, -a), u=12, v=8))
        parts.append(ball((0.17 * s, 0.06, 0.08), (0.12, 0.15, 0.08), "ffa53a"))
    at, r = Vector((0, 0, z)), Vector((0.44, 0.39, 0.60 * tall))
    parts.append(ball(at, r, SKIN, u=30, v=20, bend=lambda p: Vector((p.x * (1 - 0.18 * p.z), p.y * (1 - 0.18 * p.z), p.z))))
    def front(u, v):
        k = -0.90 + 1.62 * v
        q = math.sqrt(max(0.0, 1 - k * k)) * (1 - 0.18 * k)
        a = (u - 0.5) * 2.2 * math.sqrt(max(0.0, 1 - (2 * v - 1) ** 2 * 0.55))
        return Vector((math.sin(a) * (r.x * q + 0.014), math.cos(a) * (r.y * q + 0.014), at.z + r.z * k))
    parts.append(patch(front, "fdf7ea", 20, 14))
    parts.append(tube([(0, -0.34, 0.24), (0, -0.52, 0.16)], [0.13, 0.03], SKIN, sides=10, squash=0.5))
    parts.append(flipper(-1, SKIN, (-0.62, 0.10, 0.50)))
    h = 1.26 * tall
    if more:
        parts += more(h, front)
    group("Corps", parts)
    group("Bras", [flipper(1, SKIN, (0.78, 0.10, 1.42) if wave else (0.62, 0.10, 0.50))], (0.36, 0.0, 0.98))

    parts = [head((0, 0.05, h), (0.37, 0.34, 0.33), SKIN)]
    gape = 0.075 if beak == "open" else 0.012
    b = on_head(0, h - 0.07, -0.02)
    parts.append(tube([b + Vector((0, 0, gape * 0.5)), b + Vector((0, 0.14, gape * 0.8 + 0.015)), b + Vector((0, 0.29, gape * 0.5 - 0.02))], [0.090, 0.066, 0.008], "ffa53a", sides=10))
    parts.append(tube([b + Vector((0, 0, -gape * 0.7 - 0.03)), b + Vector((0, 0.12, -gape - 0.02)), b + Vector((0, 0.22, -gape - 0.01))], [0.070, 0.050, 0.008], "e8862a", sides=10))
    if hat:
        parts += hat(h)
    # Le masque blanc autour des yeux.
    masked = {"at": (50, -8), "under": [(-46, 10, 50, 62, "fdf7ea", 0.12), (46, 10, 50, 62, "fdf7ea", -0.12), (0, 58, 46, 34, "fdf7ea")], **look}
    visage(name, group("Tete", parts, (0, 0, h - 0.24)), s_.HEAD_AT, s_.HEAD_R, masked)
    export(name + ".glb")


def cap(color, band, size=1.0, tilt=(0.0, 0.0), badge=GOLD):
    """La casquette d'uniforme, toujours trop grande."""
    def make(h):
        t, c = rot(*tilt), Vector((0, 0.01, h + 0.27))
        parts = [lathe([(0.0, 0.25), (0.26, 0.26), (0.43, 0.22), (0.44, 0.17), (0.32, 0.08), (0.31, -0.02)], c, color, t, 32, (size, size)),
                 lathe([(0.315, -0.03), (0.335, -0.01), (0.337, 0.06), (0.318, 0.075)], c, band, t, 32, (size, size))]
        for flip, dz, col in ((0, 0.0, BLACK), (1, -0.02, BLACK)):
            parts.append(patch(lambda u, v, flip=flip, dz=dz: c + t @ Vector((math.sin(((1 - u) if flip else u) * 2.0 - 1.0) * (0.31 + 0.19 * v) * size, math.cos(u * 2.0 - 1.0) * (0.31 + 0.19 * v) * size, -0.02 - 0.06 * v + dz)), col, 16, 3))
        parts.append(ball(c + t @ Vector((0, 0.36 * size, 0.13)), (0.07, 0.035, 0.07), badge))
        return parts
    return make


def beanie(color, light):
    def make(h):
        c = Vector((0, 0.0, h + 0.19))
        parts = [lathe([(0.0, 0.34), (0.14, 0.32), (0.27, 0.22), (0.34, 0.08), (0.35, 0.0)], c, color, rot(-0.10), 28),
                 tube([c + rot(-0.10) @ Vector((0.345 * math.cos(a), 0.335 * math.sin(a), 0.0)) for a in [math.tau * i / 26 for i in range(27)]], 0.060, light, sides=9),
                 ball(c + Vector((0, 0.03, 0.40)), (0.115, 0.115, 0.110), light)]
        return parts
    return make


def coat(color, trim, medals=0):
    """L'uniforme : un manteau croisé, deux rangs de boutons, des épaulettes."""
    def make(h, front):
        parts = []
        for s in (-1, 1):
            parts.append(patch(lambda u, v, s=s: front(0.5 + s * (0.17 + 0.33 * u) if s > 0 else 0.5 - (0.50 - 0.33 * u), 0.08 + 0.86 * v) * 1.0 + Vector((0, 0.012, 0)), color, 8, 12))
            parts.append(tube([front(0.5 + 0.17 * s, 0.08 + 0.86 * k / 10) + Vector((0, 0.014, 0)) for k in range(11)], 0.022, trim, sides=6))
            for k in range(3):
                parts.append(ball(front(0.5 + 0.26 * s, 0.35 + 0.18 * k) + Vector((0, 0.03, 0)), (0.036, 0.022, 0.036), GOLD, u=10, v=8))
            parts.append(ball((0.34 * s, 0.0, 1.03), (0.15, 0.16, 0.06), GOLD, turn=rot(0, 0.5 * s)))
        for k in range(medals):
            p = front(0.86 - 0.10 * k, 0.72) + Vector((0, 0.035, 0))
            parts.append(ball(p, (0.05, 0.022, 0.05), ("d8433a", GOLD, "4f9fd8")[k % 3], u=10, v=8))
        return parts
    return make


def penguins():
    BLUE = "2a3558"
    penguin("pingouverneur", BLUE, 1.10, {"lid": (0.42, 0.0, "4d6b9c"), "brows": (BLUE, 38, 0.1, -0.35, 8), "at": (50, 0)}, "shut", cap("3d5fa8", GOLD, 1.12, (-0.05, 0.05)), coat("3d5fa8", GOLD, 3))
    def stamp(h, front):
        # Son tampon, serré contre lui, et une écharpe au cordeau.
        parts = scarf("7a4ab0", "9c6fd0", z=1.02, r=(0.36, 0.33), thick=0.075)
        parts += [tube([(-0.62, 0.20, 0.52), (-0.62, 0.20, 0.74)], 0.05, "8a5636", sides=9), ball((-0.62, 0.20, 0.76), (0.09, 0.09, 0.08), "a86a40"),
                  tube([(-0.62, 0.20, 0.42), (-0.62, 0.20, 0.52)], 0.12, "7a4ab0", sides=12)]
        return parts
    penguin("pingrincheux", "343246", 0.92, {"lid": (0.36, 0.34, "7d6cb0"), "brows": ("343246", 30, 0.45, 0.45, 10), "bags": "b9aecb", "at": (50, 0)}, "shut", cap("574a86", "c9a2ff", 1.0, (0.0, -0.10), "c9a2ff"), stamp)
    penguin("pinglagla", "31506e", 0.96, {"gaze": (0, 5), "at": (50, 4), "brows": ("31506e", 35, -0.4, -0.4, 7), "cheeks": {"8fc4ea": (82, 34)}}, "open", beanie("d8504a", "fff4e2"), lambda h, front: scarf("d8504a", "f07a60", z=1.04, r=(0.38, 0.35), thick=0.10))
    def horn(h, front):
        return [lathe([(0.03, 0.0), (0.05, 0.12), (0.16, 0.34), (0.15, 0.34), (0.03, 0.05)], (-0.60, 0.26, 0.60), "f0b04a", rot(-0.9, -0.2), 18)] + scarf("2f9c84", "5fd0b0", z=1.04, r=(0.37, 0.34), thick=0.080)
    penguin("pingouaille", "26303f", 1.0, {"eyes": "rond", "cheeks": {"ffab8f": (84, 32)}}, "open", beanie("2f9c84", GOLD), horn, True)
    def pile(h):
        # Dix-huit ans qu'on accroche des bonnets dessus.
        parts = beanie("6f5fc0", "fff4e2")(h)[:2]
        for k, (col, light) in enumerate((("e8a63c", "fff4e2"), ("d8504a", "ffd9c0"), ("2f9c84", "c8f5dc"))):
            c = Vector((0.05 * (-1) ** k, 0.03, h + 0.42 + 0.21 * k))
            t = rot(0.05, 0.14 * (-1) ** k)
            parts.append(lathe([(0.0, 0.26), (0.12, 0.24), (0.22, 0.14), (0.27, 0.0)], c, col, t, 24))
            parts.append(tube([c + t @ Vector((0.27 * math.cos(a), 0.27 * math.sin(a), 0.0)) for a in [math.tau * i / 22 for i in range(23)]], 0.050, light, sides=8))
        parts.append(ball((-0.03, 0.03, h + 1.12), (0.10, 0.10, 0.10), "c8f5dc"))
        return parts
    def worn(h, front):
        parts = scarf("e8a63c", "ffc870", z=1.02, r=(0.37, 0.34), thick=0.085) + scarf("6f5fc0", "9c8fe0", z=0.90, r=(0.42, 0.38), thick=0.075)
        return parts + [tube(curve((-0.60, 0.12, 0.56), (-0.74, 0.20, 0.42), (-0.60, 0.24, 0.30), 7), 0.03, "8a5636", sides=6), ball((-0.62, 0.22, 0.26), (0.10, 0.08, 0.12), "d8504a")]
    penguin("portemanteau", "3d5f7e", 1.05, {"gaze": (0, -5), "cheeks": {"f4b6b0": (84, 32)}, "at": (50, -4)}, "open", pile, worn, True)


# --- Abeilles ------------------------------------------------------------------------------------------------------------

def bee(name, look, dress=None, hat=None, arm=None, flip=False):
    """Debout sur deux pattes, l'abdomen rayé qui pend derrière, quatre ailes, un gros col de fourrure. flip : l'image dans le
    miroir, pour la jumelle d'en face."""
    reset()
    FUR, DARK, HONEY = "ffe6a0", "3d2a22", "ffc33a"
    parts = []
    for s in (-1, 1):
        parts.append(tube([(0.13 * s, 0.02, 0.52), (0.15 * s, 0.03, 0.12)], [0.075, 0.062], DARK))
        parts.append(ball((0.155 * s, 0.075, 0.065), (0.095, 0.15, 0.07), DARK))
        # Les ailes.
        for a, b, wide in (((0.10, -0.26, 1.02), (0.80, -0.50, 1.60), 0.30), ((0.10, -0.26, 0.90), (0.78, -0.48, 0.92), 0.22)):
            p, q = Vector((a[0] * s, a[1], a[2])), Vector((b[0] * s, b[1], b[2]))
            up = Vector((-(q - p).z * s, 0, abs((q - p).x))).normalized() * Vector((s, 0, 1)).length / math.sqrt(2)
            wing = lambda u, v, p=p, q=q, up=up, wide=wide: p.lerp(q, u) + up * wide * (v - 0.5) * 2 * math.sqrt(max(0.0, 1 - (2 * u ** 1.4 - 1) ** 2)) * 0.95
            parts += both(wing, "d8f0f2", 14, 5)
            parts.append(tube([wing(u, 0.5) + Vector((0, 0.012, 0)) for u in [k / 8 for k in range(9)]], 0.012, "8fbcc4", sides=5))
    # L'abdomen, quatre rayures, le dard.
    turn = rot(0.62)
    c, r = Vector((0, -0.30, 0.52)), Vector((0.34, 0.33, 0.46))
    parts.append(ball(c, r, HONEY, turn=turn, u=28, v=20))
    for k0, k1 in ((0.30, 0.55), (-0.18, 0.08), (-0.66, -0.42)):
        parts.append(ball(c, r * 1.02, DARK, turn=turn, u=28, v=40, keep=lambda p, k0=k0, k1=k1: k0 < p.z < k1))
    parts.append(tube([c + turn @ Vector((0, 0, -0.44)), c + turn @ Vector((0, 0, -0.62))], [0.06, 0.004], DARK, sides=8))
    # Le buste et son col de fourrure, en grosses mèches.
    parts.append(ball((0, 0.02, 0.76), (0.29, 0.26, 0.34), FUR, u=24, v=16))
    for k in range(12):
        a = math.tau * k / 12
        parts.append(tube([(0.17 * math.sin(a), 0.03 + 0.16 * math.cos(a), 1.06), (0.31 * math.sin(a), 0.03 + 0.29 * math.cos(a), 1.00), (0.38 * math.sin(a), 0.03 + 0.36 * math.cos(a), 0.86)], [0.10, 0.105, 0.01], "fff2cc" if k % 2 else FUR, sides=8))
    parts += limb([(-0.24, 0.06, 0.90), (-0.46, 0.18, 0.76), (-0.32, 0.36, 0.66)], DARK, "6b4a38", r=0.052, claw=False)
    if dress:
        parts += dress()
    group("Corps", parts)
    group("Bras", (arm or (lambda: limb([(0.24, 0.04, 0.92), (0.52, 0.14, 0.88), (0.54, 0.26, 1.16)], DARK, "6b4a38", r=0.054, claw=False)))(), (0.24, 0.04, 0.92))
    at = (0, 0.08, 1.32)
    parts = [head(at, (0.38, 0.34, 0.33), HONEY)]
    parts.append(patch(lambda u, v: s_.face((u - 0.5) * 2.5, 1.02 + 0.30 * v, 0.012), "ffe6a0", 26, 8))
    for s in (-1, 1):
        parts.append(tube(curve((0.12 * s, 0.10, 1.60), (0.20 * s, 0.16, 1.90), (0.40 * s, 0.26, 1.88), 8), 0.022, DARK, sides=6))
        parts.append(ball((0.42 * s, 0.27, 1.87), (0.068, 0.062, 0.068), DARK))
    if hat:
        parts += hat()
    visage(name, group("Tete", parts, (0, 0, 1.10)), s_.HEAD_AT, s_.HEAD_R, {"at": (54, -6), "cheeks": {"ff9a5a": (86, 32)}, "nose": ("8a4a2a", 22, 7), **look})
    if flip:
        import bpy
        from mathutils import Matrix
        for o in [o for o in bpy.data.objects if o.type == "MESH"]:
            o.data.transform(Matrix.Diagonal((-1, 1, 1, 1)))
            o.data.flip_normals()
            o.location.x = -o.location.x
    export(name + ".glb")


def little_bee():
    """La petite abeille de l'équipe (abeille.glb), qui garde la porte de la Ruche et poursuit les voleurs de pommes : ses deux
    boules noires laissent la place à un visage. Reprend le modèle là où il en est."""
    import bpy
    reset()
    path = os.path.join(s_.OUT, "abeille.glb")
    bpy.ops.import_scene.gltf(filepath=path)
    for old in [o for o in bpy.data.objects if o.name.startswith("Visage")]:
        bpy.data.objects.remove(old)
    whole = bpy.data.objects["abeille"]
    bpy.context.view_layer.objects.active = whole
    whole.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.separate(type="LOOSE")
    bpy.ops.object.mode_set(mode="OBJECT")
    parts = [o for o in bpy.data.objects if o.type == "MESH"]
    # Un œil : devant (+X), sur le côté, plus bas que les antennes.
    def is_eye(o):
        mid = sum((v.co for v in o.data.vertices), Vector()) / len(o.data.vertices)
        return mid.x > 0.17 and 0.055 < abs(mid.y) < 0.115 and -0.03 < mid.z < 0.09 and max(abs(v.co.y - mid.y) for v in o.data.vertices) < 0.04
    for o in [o for o in parts if is_eye(o)]:
        parts.remove(o)
        bpy.data.objects.remove(o)
    visage("abeille", group("abeille", parts), (0, 0.1725, 0), (0.112, 0.0785, 0.115),
        {"at": (50, -14), "brows": ("4b2b38", 34, 0.4, 0.4, 9), "cheeks": {"ff8a4a": (84, 26)}, "mouth": "moue", "lips": 38}, 1050.0, rot(0, 0, -math.pi / 2))
    export("abeille.glb")


def bees():
    little_bee()
    # Une ouvrière : casquette de travail, tablier, des cernes gros comme ça.
    def apron():
        return both(lambda u, v: Vector((math.sin((u - 0.5) * 2.2) * (0.33 - 0.05 * v), 0.03 + math.cos((u - 0.5) * 2.2) * (0.31 - 0.04 * v), 0.36 + 0.48 * v)), "5f8fb0", 14, 6)
    def work():
        c, t = Vector((0, 0.06, 1.56)), rot(-0.10, 0.08)
        parts = [lathe([(0.0, 0.19), (0.17, 0.18), (0.29, 0.10), (0.31, 0.0)], c, "5f8fb0", t, 26)]
        parts += both(lambda u, v: c + t @ Vector((math.sin((u - 0.5) * 2.0) * (0.29 + 0.18 * v), math.cos((u - 0.5) * 2.0) * (0.29 + 0.18 * v), 0.01 - 0.05 * v)), "3f6a8a", 14, 3)
        return parts
    bee("ouvriere", {"lid": (0.52, -0.12, "e09a26"), "bags": "c07a2c", "mouth": "zigzag", "lips": 50}, apron, work)
    # La déléguée : un brassard, un porte-voix, un regard.
    def horn():
        parts = limb([(0.24, 0.04, 0.92), (0.50, 0.20, 0.92), (0.40, 0.44, 1.14)], "3d2a22", "6b4a38", r=0.054, claw=False)
        return parts + [lathe([(0.04, 0.0), (0.06, 0.14), (0.20, 0.42), (0.19, 0.42), (0.04, 0.06)], (0.36, 0.46, 1.16), "e8503a", rot(-1.35, 0, 0.12), 20)]
    def sash():
        return apron() + [tube([Vector((0.31 * math.cos(a), 0.02 + 0.28 * math.sin(a), 0.78 + 0.26 * math.cos(a))) for a in [math.tau * i / 26 for i in range(27)]], 0.050, "e8503a", sides=7, squash=0.6)]
    def beret():
        c = Vector((0.05, 0.05, 1.60))
        return [lathe([(0.0, 0.13), (0.22, 0.12), (0.36, 0.05), (0.34, -0.02), (0.24, -0.05)], c, "e8503a", rot(-0.05, 0.20), 26), ball(c + Vector((0.03, 0, 0.15)), (0.035, 0.035, 0.05), "e8503a")]
    bee("deleguee", {"lid": (0.20, 0.30, "e09a26"), "brows": ("5a3a22", 36, 0.45, 0.45, 9), "mouth": "crie", "lips": 48}, sash, beret, arm=horn)
    # La Reine : une robe de cire en alvéoles, une couronne, le menton haut.
    def gown():
        parts = [lathe([(0.27, 0.98), (0.31, 0.78), (0.30, 0.66), (0.42, 0.40), (0.60, 0.08), (0.62, 0.04)], (0, -0.02, 0), "9c3a68", n=30),
                 lathe([(0.615, 0.03), (0.66, 0.05), (0.645, 0.13), (0.58, 0.15)], (0, -0.02, 0), GOLD, n=30)]
        for row, z, rr in ((0, 0.24, 0.52), (1, 0.42, 0.43), (0, 0.58, 0.355)):
            for k in range(9):
                a = math.tau * (k + 0.5 * row) / 9
                parts.append(tube([(rr * math.sin(a), -0.02 + rr * math.cos(a), z), ((rr + 0.03) * math.sin(a), -0.02 + (rr + 0.03) * math.cos(a), z + 0.005)], 0.062, "d9608c" if row else GOLD, sides=6, flat=True))
        # Une collerette comme un soleil.
        for k in range(15):
            a = -1.9 + 3.8 * k / 14
            parts.append(tube([(0.20 * math.sin(a), -0.10 - 0.10 * math.cos(a), 1.06), (0.42 * math.sin(a), -0.20 - 0.16 * math.cos(a), 1.20 + 0.22 * math.cos(a)), (0.52 * math.sin(a), -0.24 - 0.18 * math.cos(a), 1.28 + 0.30 * math.cos(a))], [0.055, 0.075, 0.02], WHITE if k % 2 else "ffe6f0", sides=7, squash=0.4))
        return parts
    def crown():
        c = Vector((0, 0.05, 1.60))
        parts = [lathe([(0.24, 0.0), (0.27, 0.0), (0.29, 0.12), (0.25, 0.12)], c, GOLD, n=24)]
        for k in range(6):
            a = math.tau * k / 6 + math.pi / 6
            p = c + Vector((0.27 * math.cos(a), 0.27 * math.sin(a), 0.10))
            parts.append(tube([p, p + Vector((0.03 * math.cos(a), 0.03 * math.sin(a), 0.20))], [0.075, 0.01], GOLD, sides=6))
            parts.append(ball(p + Vector((0.035 * math.cos(a), 0.035 * math.sin(a), 0.21)), (0.042, 0.042, 0.042), "e8503a" if k % 2 else "6fd0e0"))
        return parts
    def fan():
        parts = limb([(0.24, 0.04, 0.92), (0.52, 0.16, 0.86), (0.50, 0.34, 1.02)], "3d2a22", "6b4a38", r=0.054, claw=False)
        for k in range(7):
            a = -0.9 + 0.3 * k
            tip = Vector((0.50 + 0.36 * math.sin(a), 0.38, 1.04 + 0.36 * math.cos(a)))
            parts.append(tube([(0.50, 0.37, 1.04), Vector((0.50, 0.37, 1.04)).lerp(tip, 0.6), tip], [0.015, 0.060, 0.055], "ffe6f0" if k % 2 else "d9608c", sides=6, squash=0.35))
        return parts
    bee("reine", {"lid": (0.44, -0.06, "d9608c"), "lashes": True, "brows": ("8a4a2a", 38, -0.25, -0.25, 5), "mouth": "rouge", "lips": 48}, gown, crown, arm=fan)


def guards():
    """Les deux gardiennes de la porte : casque et cuirasse de cire, bouclier en alvéole, et la lance qu'elles croisent."""
    WAX, PALE, AMBER, WINE, WOOD = "e8a23a", "ffd873", "c87a26", "9c3a68", "7a4a30"
    def hexa(at, r, deep, color, turn=None):
        # Une alvéole pleine, debout, un pan vers le haut.
        return lathe([(0.0, deep), (r * 0.86, deep), (r, deep - 0.02), (r, 0.0)], at, color, (turn or rot()) @ rot(-math.pi / 2), 6)
    def armour():
        parts = [lathe([(0.315, 0.54), (0.345, 0.57), (0.350, 0.80), (0.325, 0.90)], (0, 0.01, 0), WAX, n=26),
                 lathe([(0.350, 0.525), (0.368, 0.545), (0.368, 0.585), (0.350, 0.605)], (0, 0.01, 0), PALE, n=26)]
        parts += [hexa((0, 0.335, 0.735), 0.125, 0.045, PALE), hexa((0, 0.375, 0.735), 0.080, 0.025, WINE)]
        for s in (-1, 1):
            parts.append(ball((0.335 * s, 0.05, 0.925), (0.150, 0.155, 0.105), WAX, turn=rot(0, 0.45 * s), u=16, v=10))
            parts.append(tube([Vector((0.335 * s, 0.05, 0.925)) + rot(0, 0.45 * s) @ Vector((0.152 * math.cos(a), 0.157 * math.sin(a), -0.02)) for a in [math.tau * i / 18 for i in range(19)]], 0.020, PALE, sides=6))
        # La jupe : des tassettes en alvéole, l'une à côté de l'autre.
        for k in range(5):
            a = -1.05 + 0.525 * k
            parts.append(hexa((0.350 * math.sin(a), 0.01 + 0.350 * math.cos(a), 0.415), 0.108, 0.035, WAX if k % 2 else AMBER, rot(0.10, 0, -a)))
        # Le bouclier, tenu devant la hanche.
        c, t = Vector((-0.43, 0.42, 0.66)), rot(0.0, 0, 0.42)
        parts += [hexa(c, 0.315, 0.05, PALE, t), hexa(c + t @ Vector((0, 0.045, 0)), 0.262, 0.03, WINE, t), hexa(c + t @ Vector((0, 0.07, 0)), 0.120, 0.045, WAX, t)]
        for k in range(6):
            a = math.tau * k / 6
            parts.append(ball(c + t @ Vector((0.195 * math.cos(a), 0.078, 0.195 * math.sin(a))), (0.026, 0.018, 0.026), PALE, u=8, v=6))
        return parts
    def helm():
        c, t = Vector((0, 0.03, 1.475)), rot(-0.12)
        parts = [lathe([(0.375, -0.02), (0.455, 0.0), (0.455, 0.075), (0.405, 0.095)], c, PALE, t, 6),
                 lathe([(0.405, 0.075), (0.375, 0.215), (0.235, 0.355), (0.0, 0.385)], c, WAX, t, 6)]
        # Une arête au milieu, et le plumet de pollen.
        parts.append(tube([c + t @ Vector((0, y, z)) for y, z in ((0.365, 0.12), (0.30, 0.27), (0.12, 0.385), (-0.12, 0.385), (-0.30, 0.27))], 0.032, AMBER, sides=6))
        for k, (y, z, r) in enumerate(((0.10, 0.44, 0.075), (0.0, 0.50, 0.095), (-0.12, 0.49, 0.105), (-0.24, 0.42, 0.095), (-0.33, 0.32, 0.075))):
            parts.append(ball(c + t @ Vector((0, y, z)), (r * 0.72, r, r), "f27db0" if k % 2 else "ffb3d2", u=10, v=8))
        # Un œillet là où chaque antenne sort.
        for s in (-1, 1):
            parts.append(tube([(0.165 * s, 0.135, 1.715), (0.182 * s, 0.150, 1.80)], [0.060, 0.044], PALE, sides=8))
        return parts
    def lance():
        # Elle monte vers le milieu de la porte, où elle croise l'autre.
        foot, tip = Vector((0.30, 0.52, 0.08)), Vector((1.12, 0.60, 2.36))
        way = (tip - foot).normalized()
        turn = way.to_track_quat("Z", "Y").to_matrix()
        hand = foot.lerp(tip, 0.36)
        parts = limb([(0.24, 0.04, 0.92), (0.46, 0.22, 0.80), tuple(hand - Vector((0.0, 0.07, 0.0)))], "3d2a22", "6b4a38", r=0.054, claw=False)
        parts += [ball(hand, (0.085, 0.085, 0.085), "6b4a38", u=12, v=8), tube([foot, tip], 0.034, WOOD, sides=8), ball(foot, (0.055, 0.055, 0.055), PALE, u=10, v=8)]
        for q in (0.22, 0.50):
            p = foot.lerp(tip, q)
            parts.append(tube([p - way * 0.035, p + way * 0.035], 0.046, AMBER, sides=6))
        parts.append(lathe([(0.052, -0.05), (0.085, 0.0), (0.052, 0.05)], tip, PALE, turn, 6))
        parts.append(lathe([(0.040, 0.03), (0.118, 0.13), (0.085, 0.27), (0.0, 0.47)], tip, WAX, turn, 6))
        # Un ruban noué sous le fer, ses deux bouts qui pendent.
        p = foot.lerp(tip, 0.90)
        parts.append(ball(p, (0.062, 0.062, 0.050), WINE, u=10, v=7))
        for side, long in ((1, 0.34), (-1, 0.25)):
            parts.append(tube([p + Vector((0.03, 0.03 * side, 0.0)), p + Vector((0.09, 0.05 * side, -0.10)), p + Vector((0.085, 0.065 * side, -long))], [0.022, 0.034, 0.026], WINE, sides=6))
        return parts
    for name, look, flip in (("gardienne_a", {"lid": (0.24, 0.26, "e09a26"), "brows": ("5a3a22", 38, 0.5, 0.5, 11), "mouth": "moue", "lips": 48, "at": (54, 4)}, False),
                             ("gardienne_b", {"lid": (0.46, 0.16, "e09a26"), "brows": ("5a3a22", 38, 0.35, 0.35, 11), "bags": "c07a2c", "mouth": "zigzag", "lips": 50, "at": (54, 4)}, True)):
        bee(name, look, armour, helm, arm=lance, flip=flip)


# --- Scorpions -----------------------------------------------------------------------------------------------------------

def scorpion(name, skin, robe, robe2, mask, look, extra=None, bent=0.0, hold=None):
    """Une longue cape, une capuche, un foulard sur le nez ; deux grosses pinces, et la queue qui passe par-dessus la tête."""
    reset()
    dark, light = skin
    parts = []
    # La cape, évasée, fendue devant sur la tunique.
    fold = lambda a, k: 1 + 0.045 * k * math.sin(a * 9)
    prof = [(0.30, 1.08), (0.36, 0.92), (0.38, 0.66), (0.46, 0.34), (0.56, 0.06)]
    def cloth(u, v, puff=0.0):
        i = min(int(v * 4), 3)
        f = v * 4 - i
        rr, z = prof[i][0] + (prof[i + 1][0] - prof[i][0]) * f + puff, prof[i][1] + (prof[i + 1][1] - prof[i][1]) * f
        a = 0.42 + (math.tau - 0.84) * u
        rr *= fold(a, v)
        return Vector((rr * math.sin(a), rr * 0.90 * math.cos(a) + bent * 0.22 * (z - 0.1), z))
    parts.append(patch(lambda u, v: cloth(u, 1 - v), robe, 46, 10))
    parts.append(patch(lambda u, v: cloth(1 - u, 1 - v, -0.02), robe2, 46, 10))
    parts.append(tube([cloth(u, 1.0) for u in [k / 40 for k in range(41)]], 0.026, robe2, sides=6))
    for u in (0.0, 1.0):
        parts.append(tube([cloth(u, v) for v in [k / 10 for k in range(11)]], 0.028, robe2, sides=6))
    parts.append(ball((0, bent * 0.10, 0.62), (0.32, 0.27, 0.50), light, u=24, v=16))
    for z in (0.36, 0.52, 0.68):
        parts.append(tube([(0.33 * math.sin(a), bent * 0.10 + 0.285 * math.cos(a) * 0.98, z) for a in [-0.9 + 0.18 * k for k in range(11)]], 0.018, dark, sides=5))
    parts.append(tube([(0.36 * math.cos(a), bent * 0.10 + 0.31 * math.sin(a), 0.47) for a in [math.tau * k / 26 for k in range(27)]], 0.042, "6b412c", sides=7))
    parts.append(ball((0, bent * 0.10 + 0.32, 0.47), (0.07, 0.03, 0.06), GOLD))
    for s in (-1, 1):
        parts.append(ball((0.15 * s, 0.10, 0.06), (0.11, 0.17, 0.07), dark))
    # La queue, segment par segment, et son dard.
    path = curve((0, -0.40, 0.42), (0, -1.30, 1.75), (0, -0.30, 2.18), 10)
    for k, p in enumerate(path):
        rr = 0.150 - 0.0065 * k
        parts.append(ball(p, (rr, rr * 1.02, rr), dark if k % 2 else light, u=16, v=10))
    tip = Vector(path[-1])
    parts.append(tube(curve(tip, tip + Vector((0, 0.22, 0.10)), tip + Vector((0, 0.32, -0.16)), 7), [0.105, 0.115, 0.095, 0.066, 0.042, 0.022, 0.004], "8df06a", sides=10))
    # La pince gauche.
    def claw(s, elbow, wrist, way):
        out = limb([(0.28 * s, 0.04 + bent * 0.18, 0.94), elbow, wrist], dark, r=0.070)
        w, d = Vector(wrist), Vector(way).normalized()
        side = d.cross(Vector((0, 1, 0))).normalized()
        out.append(ball(w + d * 0.10, (0.145, 0.10, 0.165), light, turn=d.to_track_quat("Z", "Y").to_matrix()))
        for t in (-1, 1):
            out.append(tube([w + d * 0.14 + side * 0.09 * t, w + d * 0.30 + side * 0.15 * t, w + d * 0.44 + side * 0.03 * t], [0.080, 0.070, 0.006], dark if t > 0 else light, sides=9))
        return out
    parts += claw(-1, (-0.60, 0.14, 0.78), (-0.52, 0.40, 0.72), (0.25, 0.75, 0.30))
    if extra:
        parts += extra()
    group("Corps", parts)
    group("Bras", claw(1, (0.62, 0.12, 0.80), (0.64, 0.36, 0.98), (0.0, 0.35, 1.0)) + (hold() if hold else []), (0.28, 0.04 + bent * 0.18, 0.94))
    at = (0, 0.07 + bent * 0.26, 1.30 - bent * 0.14)
    h = at[2]
    parts = [head(at, (0.34, 0.31, 0.30), dark)]
    # La capuche, ouverte sur le visage.
    c = Vector(at) + Vector((0, -0.05, 0.03))
    parts.append(ball(c, (0.44, 0.42, 0.42), robe, u=30, v=20, keep=lambda p: p.y < 0.42, bend=lambda p: Vector((p.x, p.y, p.z + (0.22 * max(0.0, p.z) * max(0.0, -p.y + 0.3))))))
    rim = [c + Vector((0.44 * 0.905 * math.cos(a), 0.42 * 0.425, 0.42 * 0.905 * math.sin(a) + 0.012)) for a in [math.tau * k / 30 for k in range(31)]]
    parts.append(tube(rim, 0.052, robe2, sides=8))
    # Le foulard sur le nez.
    parts.append(patch(lambda u, v: s_.face((u - 0.5) * 2.6, h - 0.27 + (0.24 + 0.05 * math.cos((u - 0.5) * 5)) * v, 0.045 + 0.02 * math.sin(math.pi * v)), mask, 24, 7))
    parts.append(tube([s_.face((u - 0.5) * 2.6, h - 0.03 + 0.05 * math.cos((u - 0.5) * 5), 0.050) for u in [k / 16 for k in range(17)]], 0.020, robe2, sides=6))
    visage(name, group("Tete", parts, (0, 0.05 + bent * 0.2, h - 0.22)), at, (0.34, 0.31, 0.30), {"halo": "f0d9b8", "at": (44, -30), "size": 0.9, **look})
    export(name + ".glb")


def scorpions():
    # Le poète : un luth de carapace dans le dos, une carte postale au bout de la pince.
    def card():
        page = lambda u, v: Vector((0.64 + (u - 0.5) * 0.34, 0.53, 1.40 + 0.24 * (v - 0.5)))
        return both(page, "fff3cf", 2, 2) + [tube([page(0.12, k) + Vector((0, 0.012, 0)), page(0.55, k) + Vector((0, 0.012, 0))], 0.012, "7a4ab0", sides=4) for k in (0.3, 0.5, 0.7)] + [ball(page(0.80, 0.66) + Vector((0, 0.010, 0)), (0.040, 0.012, 0.045), "e8503a", u=8, v=6)]
    scorpion("scorpoete", ("8a3a2c", "c8663c"), "c89a5a", "7a4a2e", "3f8fb0", {"gaze": (3, -5), "lid": (0.16, -0.25, "c8663c"), "lashes": True}, hold=card)
    # La plus vieille : voûtée, sa corde à nœuds enroulée autour d'elle.
    def rope():
        parts = []
        for turn, z in ((0, 0.60), (1, 0.76)):
            line = [(0.42 * math.cos(a) * (1 + 0.02 * turn), 0.10 + 0.40 * math.sin(a), z + 0.05 * math.sin(a * 2 + turn)) for a in [math.tau * k / 30 for k in range(31)]]
            parts.append(tube(line, 0.036, "e8d2a0", sides=7))
            for k in range(0, 30, 3):
                parts.append(ball(line[k], (0.062, 0.062, 0.062), "cfae6e", u=9, v=7))
        parts.append(tube(curve((-0.46, 0.52, 0.80), (-0.40, 0.66, 0.50), (-0.30, 0.52, 0.16), 9), 0.034, "e8d2a0", sides=7))
        for k in (0.76, 0.58, 0.42, 0.28):
            parts.append(ball((-0.46 + 0.14 * (0.8 - k), 0.60 if k < 0.7 else 0.55, k), (0.058, 0.058, 0.058), "cfae6e", u=9, v=7))
        return parts
    scorpion("scorpionniere", ("5a4a52", "94808a"), "6f4a5e", "3d2a3a", "d8b45a", {"halo": "cdbcc6", "lid": (0.46, -0.10, "94808a"), "brows": ("f4efe4", 32, -0.2, -0.2, 10), "bags": "94808a"}, extra=rope, bent=0.6)
    # Le marchand d'épices : des sacs plein la ceinture, la cape la plus chère du village.
    def bags():
        parts = []
        for a, col in ((-0.75, "e8503a"), (0.75, "ffc33a"), (-1.25, "6fae5a")):
            p = Vector((0.40 * math.sin(a), 0.36 * math.cos(a), 0.36))
            parts += [ball(p, (0.12, 0.11, 0.12), "d8b98a"), ball(p + Vector((0, 0, 0.09)), (0.085, 0.080, 0.055), col), tube([p + Vector((0, 0, 0.05)), p + Vector((0, 0, 0.13))], 0.092, "d8b98a", sides=10)]
        return parts
    scorpion("scorpiment", ("a8482c", "e88a4a"), "2f8f86", GOLD, "e8503a", {"lid": ((0.40, 0.16), 0.12, "e88a4a"), "brows": ("3a1a18", 34, 0.3, -0.3, 8)}, extra=bags)


# --- Taupes --------------------------------------------------------------------------------------------------------------

def mole(name, fur, light, dress=None, hat=None, glasses=True, hold=None, sleepy=False):
    """Un gros sac de velours, des mains comme des pelles, un nez rose qui arrive avant tout le monde. Elle n'y voit rien."""
    reset()
    PINK, NAIL = "f0a0a0", "fff0dc"
    parts = [ball((0, 0, 0.58), (0.46, 0.42, 0.56), fur, u=28, v=18, bend=lambda p: Vector((p.x * (1 - 0.14 * p.z), p.y * (1 - 0.14 * p.z), p.z)))]
    parts.append(ball((0, 0.12, 0.52), (0.34, 0.33, 0.42), light, u=24, v=16))
    parts.append(tube([(0, -0.38, 0.24), (0, -0.62, 0.20), (0, -0.74, 0.34)], [0.055, 0.045, 0.02], PINK, sides=8))
    for s in (-1, 1):
        parts.append(ball((0.20 * s, 0.14, 0.055), (0.12, 0.20, 0.06), PINK))
    def spade(s, elbow, palm, way):
        a = Vector((0.36 * s, 0.05, 0.86))
        out = [tube([a, elbow, palm], [0.13, 0.125, 0.10], fur, sides=11)]
        p, d = Vector(palm), Vector(way).normalized()
        t = d.to_track_quat("Z", "Y").to_matrix()
        out.append(ball(p + d * 0.06, (0.175, 0.085, 0.165), PINK, turn=t))
        for k in range(4):
            b = p + d * 0.17 + t @ Vector((-0.12 + 0.08 * k, 0, -0.02 if k in (0, 3) else 0.01))
            out.append(tube([b, b + d * 0.09, b + d * 0.17 + Vector((0, 0.02, 0))], [0.040, 0.034, 0.005], NAIL, sides=7))
        return out
    parts += spade(-1, (-0.62, 0.16, 0.66), (-0.54, 0.38, 0.50), (0.15, 0.55, -0.45))
    if dress:
        parts += dress()
    group("Corps", parts)
    group("Bras", spade(1, (0.64, 0.14, 0.74), (0.66, 0.34, 0.94), (0.0, 0.25, 1.0)) + (hold() if hold else []), (0.36, 0.05, 0.86))
    at = (0, 0.08, 1.20)
    parts = [head(at, (0.36, 0.34, 0.31), fur)]
    parts.append(tube(curve((0, 0.30, 1.13), (0, 0.62, 1.14), (0, 0.74, 1.06), 7), [0.165, 0.158, 0.145, 0.126, 0.108, 0.092, 0.08], light, sides=14))
    parts.append(ball((0, 0.78, 1.05), (0.105, 0.085, 0.085), PINK))
    parts.append(tube([(x, 0.62 - 1.5 * abs(x), 0.985 + 0.8 * abs(x)) for x in (-0.13, -0.06, 0, 0.06, 0.13)], 0.015, BLACK, sides=5))
    for x in (-0.035, 0.035):
        parts.append(ball((x, 0.665, 0.950), (0.034, 0.018, 0.050), WHITE, u=8, v=6))
    for s in (-1, 1):
        for k in (-1, 0, 1):
            parts.append(tube([(0.11 * s, 0.58, 1.07 + 0.03 * k), (0.36 * s, 0.56, 1.06 + 0.08 * k)], [0.010, 0.004], BLACK, sides=4))
        parts.append(ball((0.28 * s, 0.0, 1.42), (0.075, 0.05, 0.075), PINK))
    if hat:
        parts += hat()
    # Des yeux toujours fermés ; et des lunettes qui ne servent à rien.
    look = {"eyes": "ferme", "halo": "f3e3d3", "at": (56, -16), "bow": -12 if sleepy else 17}
    visage(name, group("Tete", parts, (0, 0, 0.98)), s_.HEAD_AT, s_.HEAD_R, {**look, "glasses": GOLD} if glasses else look)
    export(name + ".glb")


def helmet(color, light="fff2b0"):
    def make():
        c, t = Vector((0, 0.01, 1.44)), rot(-0.06, 0.06)
        return [lathe([(0.0, 0.25), (0.16, 0.235), (0.29, 0.15), (0.355, 0.0)], c, color, t, 28, (1.06, 1.02)),
                lathe([(0.35, 0.02), (0.44, 0.0), (0.45, -0.03), (0.35, -0.03)], c, color, t, 28, (1.02, 1.02)),
                tube([c + t @ Vector((0, 0.30, 0.12)), c + t @ Vector((0, 0.40, 0.14))], [0.105, 0.120], "55505c", sides=14),
                ball(c + t @ Vector((0, 0.40, 0.14)), (0.095, 0.045, 0.095), light)]
    return make


def moles():
    FUR, LIGHT = "4a4048", "b8a49c"
    # Le chef : une cravate, un porte-documents, un casque doré.
    def tie():
        parts = [tube([(0, 0.46, 0.92), (0, 0.50, 0.72), (0, 0.49, 0.46), (0, 0.46, 0.38)], [0.045, 0.075, 0.105, 0.01], "d8433a", sides=7, squash=0.4), ball((0, 0.455, 0.94), (0.065, 0.045, 0.055), "e8605a")]
        for s in (-1, 1):
            parts.append(tube([(0.30 * s, 0.22, 1.00), (0.12 * s, 0.42, 0.98), (0.04 * s, 0.46, 0.92)], [0.05, 0.065, 0.02], WHITE, sides=7, squash=0.5))
        page = lambda u, v: Vector((-0.54 + (u - 0.5) * 0.40, 0.58 + 0.10 * v, 0.50 + 0.46 * (v - 0.3)))
        return parts + both(page, "8a5636", 2, 2) + [patch(lambda u, v: page(0.08 + 0.84 * u, 0.06 + 0.84 * v) + Vector((0, 0.012, 0)), "fff3cf", 2, 2)] + [tube([page(0.2, k) + Vector((0, 0.02, 0)), page(0.75, k) + Vector((0, 0.02, 0))], 0.012, BLACK, sides=4) for k in (0.3, 0.45, 0.6)]
    mole("taupe_chef", FUR, LIGHT, dress=tie, hat=helmet("ffc33a"))
    # La forgeronne : tablier de cuir, foulard, un petit marteau.
    def leather():
        return both(lambda u, v: Vector((math.sin((u - 0.5) * 2.2) * (0.49 - 0.07 * v), 0.02 + math.cos((u - 0.5) * 2.2) * (0.47 - 0.05 * v), 0.16 + 0.66 * v)), "9a6440", 16, 8) + [tube([(0.47 * math.cos(a), 0.01 + 0.44 * math.sin(a), 0.50) for a in [math.tau * k / 28 for k in range(29)]], 0.040, "5f3b2c", sides=7)]
    def hammer():
        return [tube([(0.66, 0.42, 0.74), (0.66, 0.44, 1.46)], 0.038, "7a4a2e", sides=8), tube([(0.48, 0.44, 1.46), (0.84, 0.44, 1.46)], 0.115, "c9ced8", sides=8, flat=True)]
    def kerchief():
        c = Vector((0, 0.01, 1.41))
        return [lathe([(0.0, 0.21), (0.18, 0.19), (0.31, 0.10), (0.36, -0.03)], c, "e8503a", rot(-0.12), 26, (1.03, 1.0)), ball((0.10, -0.33, 1.37), (0.08, 0.07, 0.07), "e8503a")] + [ball(c + rot(-0.12) @ Vector((x, y, 0.215 - 1.1 * (x * x + y * y))), (0.034, 0.034, 0.014), GOLD, u=8, v=6) for x, y in ((0, 0.14), (0.18, 0.02), (-0.18, 0.02), (0.08, -0.16), (-0.12, -0.14))]
    mole("taupe_forge", "5a4038", "d0a890", dress=leather, hat=kerchief, hold=hammer)
    # Une mineuse comme les autres, et celle qui dort debout.
    def braces():
        return [tube([(0.26 * s, 0.36, 0.40), (0.26 * s, 0.38, 0.66), (0.24 * s, 0.22, 0.98)], 0.040, "4f7fc0", sides=7, squash=0.6) for s in (-1, 1)] + both(lambda u, v: Vector((math.sin((u - 0.5) * 5.0) * 0.485, 0.02 + math.cos((u - 0.5) * 5.0) * 0.455, 0.10 + 0.34 * v)), "4f7fc0", 26, 4)
    mole("taupe", FUR, LIGHT, dress=braces, hat=helmet("e8703a"), glasses=False)
    def nightcap():
        c = Vector((0, 0.01, 1.41))
        return [lathe([(0.0, 0.24), (0.20, 0.19), (0.32, 0.09), (0.36, -0.02)], c, "7a6fd0", rot(-0.10), 26), tube(curve((0.05, 0, 1.61), (0.34, -0.02, 1.85), (0.52, 0.02, 1.41), 8), [0.16, 0.15, 0.13, 0.11, 0.09, 0.07, 0.05, 0.03], "7a6fd0", sides=10), ball((0.52, 0.02, 1.37), (0.085, 0.085, 0.085), WHITE), tube([c + rot(-0.10) @ Vector((0.36 * math.cos(a), 0.35 * math.sin(a), -0.02)) for a in [math.tau * k / 26 for k in range(27)]], 0.055, WHITE, sides=8)]
    # La taupe de l'entrée : lunettes noires, gilet de service, sifflet au cou, casquette bien trop droite.
    def vest():
        parts = []
        for s in (-1, 1):
            parts += both(lambda u, v, s=s: Vector((s * math.sin(0.34 + 2.3 * (u if s > 0 else 1 - u)) * (0.475 - 0.06 * v), 0.02 + math.cos(0.34 + 2.3 * (u if s > 0 else 1 - u)) * (0.45 - 0.05 * v), 0.26 + 0.66 * v)), "e8642c", 14, 6)
            for z in (0.42, 0.66):
                parts.append(tube([(s * math.sin(a) * (0.482 - 0.06 * (z - 0.26) / 0.66), 0.02 + math.cos(a) * (0.457 - 0.05 * (z - 0.26) / 0.66), z) for a in [0.36 + 2.2 * k / 14 for k in range(15)]], 0.030, "fff0a8", sides=6, squash=0.5))
        cord = [(0.30 * math.sin(a), 0.16 + 0.27 * math.cos(a), 0.98 - 0.12 * max(0.0, math.cos(a))) for a in [math.tau * k / 24 for k in range(25)]]
        parts.append(tube(cord, 0.016, "d8433a", sides=5))
        parts += [tube([(0, 0.44, 0.86), (0, 0.48, 0.76)], 0.014, "d8433a", sides=5), tube([(-0.05, 0.50, 0.74), (0.09, 0.50, 0.74)], 0.040, "d9dde8", sides=9), ball((-0.05, 0.50, 0.725), (0.058, 0.050, 0.058), "d9dde8", u=10, v=8)]
        return parts
    def shades():
        parts = [tube([s_.on_head(x, 1.235, 0.030) for x in (-0.30, -0.15, 0.0, 0.15, 0.30)], 0.020, BLACK, sides=6)]
        for s in (-1, 1):
            p = s_.on_head(0.145 * s, 1.215, 0.030)
            parts.append(ball(p, (0.105, 0.040, 0.090), "1d1a26", turn=rot(0, 0, -0.42 * s), u=16, v=10))
            parts.append(ball(p + Vector((-0.030, 0.036, 0.030)), (0.022, 0.010, 0.018), "8f8aa8", turn=rot(0, 0, -0.42 * s), u=8, v=6))
        return parts + cap("3a4f8f", "26335f")(1.19)
    mole("taupe_portiere", "3e3a46", "b8a49c", dress=vest, hat=shades, glasses=False)
    mole("taupe_dort", "564a58", "c0aeb0", dress=braces, hat=nightcap, glasses=False, sleepy=True)


if __name__ == "__main__":
    wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["pingouins", "abeilles", "gardiennes", "scorpions", "taupes"]
    for one, make in (("pingouins", penguins), ("abeilles", bees), ("gardiennes", guards), ("scorpions", scorpions), ("taupes", moles)):
        if one in wanted:
            make()
