"""Sculpte le scarabée explorateur et la pioche volcanique, en formes simples et couleurs unies
(le jeu ajoute les deux tons et le contour : scripts/toon.gd).
À relancer depuis godot/ si un modèle change :
blender --background --python tools/scarabee.py
Le personnage regarde vers +Y ici, donc vers -Z dans Godot, comme le lapin et le marchand."""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix, noise

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "models")
materials = {}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials.clear()


def paint(code):
    """Couleur unie RRVVBB, ou RRVVBBAA pour du verre."""
    if code not in materials:
        m = bpy.data.materials.new(code)
        m.use_nodes = True
        rgb = [int(code[i:i + 2], 16) / 255 for i in (0, 2, 4)]
        linear = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in rgb]
        shader = m.node_tree.nodes["Principled BSDF"]
        shader.inputs["Base Color"].default_value = (*linear, 1)
        shader.inputs["Roughness"].default_value = 1
        if len(code) > 6:
            shader.inputs["Alpha"].default_value = int(code[6:], 16) / 255
            m.surface_render_method = "BLENDED"
        materials[code] = m
    return materials[code]


def obj(bm, color, flat=False):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("m")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(paint(color))
    for p in mesh.polygons:
        p.use_smooth = not flat
    o = bpy.data.objects.new("o", mesh)
    bpy.context.collection.objects.link(o)
    return o


def ball(at, r, color, keep=None, turn=None, u=20, v=14, bend=None):
    """Ellipsoïde ; keep garde seulement les faces dont le centre (dans la boule unité) convient."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=1)
    if keep:
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep(f.calc_center_median())], context="FACES")
    for w in bm.verts:
        p = w.co.copy()
        if bend:
            p = bend(p)
        p = Vector((p.x * r[0], p.y * r[1], p.z * r[2]))
        if turn:
            p = turn @ p
        w.co = p + Vector(at)
    return obj(bm, color)


def tube(points, radii, color, sides=10, flat=False, squash=1.0):
    """Tuyau le long d'une ligne, fermé aux deux bouts."""
    pts = [Vector(p) for p in points]
    bm = bmesh.new()
    rings = []
    side = None
    for i, p in enumerate(pts):
        along = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        if side is None:
            side = along.orthogonal().normalized()
        side = (side - along * side.dot(along)).normalized()
        up = along.cross(side)
        r = radii[i] if isinstance(radii, (list, tuple)) else radii
        rings.append([bm.verts.new(p + (side * math.cos(a) + up * math.sin(a) * squash) * r) for a in [math.tau * k / sides for k in range(sides)]])
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    return obj(bm, color, flat)


def curve(a, b, c, n=9):
    a, b, c = Vector(a), Vector(b), Vector(c)
    return [(a * (1 - t) ** 2 + b * 2 * t * (1 - t) + c * t * t) for t in [i / (n - 1) for i in range(n)]]


def lathe(profile, at, color, turn=None, n=24, squash=(1, 1)):
    bm = bmesh.new()
    rings = [[bm.verts.new((r * math.cos(math.tau * k / n) * squash[0], r * math.sin(math.tau * k / n) * squash[1], z)) for k in range(n)] for r, z in profile]
    for a, b in zip(rings, rings[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    for w in bm.verts:
        w.co = (turn @ w.co if turn else w.co) + Vector(at)
    return obj(bm, color)


def patch(at, color, nu, nv):
    """Surface tendue sur at(u, v), u et v allant de 0 à 1 : ses bords restent nets."""
    bm = bmesh.new()
    rows = [[bm.verts.new(at(i / nu, j / nv)) for i in range(nu + 1)] for j in range(nv + 1)]
    for a, b in zip(rows, rows[1:]):
        for i in range(nu):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    # Points confondus (centre d'un disque, tour complet) : soudés, sinon le contour noir y perce.
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    return obj(bm, color)


def body(a, z, puff):
    """Surface du corps en poire à l'angle a (0 = devant) et à la hauteur z."""
    k = max(-1.0, min(1.0, (z - 0.74) / 0.42))
    r = math.sqrt(1 - k * k) * (1 - 0.22 * k)
    return Vector((math.sin(a) * (0.34 * r + puff), math.cos(a) * (0.30 * r + puff), z))


def face(a, z, puff):
    k = max(-1.0, min(1.0, (z - HEAD_AT[2]) / HEAD_R[2]))
    r = math.sqrt(1 - k * k)
    return Vector((math.sin(a) * (HEAD_R[0] * r + puff), HEAD_AT[1] + math.cos(a) * (HEAD_R[1] * r + puff), z - puff * 0.6))


def group(name, parts, at=(0, 0, 0)):
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = name
    o.data.transform(Matrix.Translation(-Vector(at)))
    o.location = at
    return o


def on_head(x, z, lift=0.0):
    """Point de la face de la tête à (x, z)."""
    q = max(0.0, 1 - (x / HEAD_R[0]) ** 2 - ((z - HEAD_AT[2]) / HEAD_R[2]) ** 2)
    return Vector((x, HEAD_AT[1] + HEAD_R[1] * math.sqrt(q) + lift, z))


def export(name):
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name), export_format="GLB", export_yup=True, export_apply=True)


HEAD_AT = (0, 0.02, 1.42)
HEAD_R = (0.56, 0.47, 0.44)
NIGHT, NIGHT2 = "39457f", "5361a6"
SHELL, SHELL2, SHELL3 = "1f8a68", "46c08c", "a8ecc0"
CREAM, KHAKI, KHAKI2, RED, LEATHER, BLACK, WHITE = "f2e2b8", "cfae6e", "a9844c", "b8493f", "6b412c", "1a1520", "fff9ea"


def beetle():
    reset()
    parts = []
    # Jambes courtes et brodequins.
    for s in (-1, 1):
        parts.append(tube([(0.14 * s, 0, 0.50), (0.15 * s, 0, 0.16)], [0.095, 0.085], NIGHT))
        parts.append(tube([(0.15 * s, 0, 0.235), (0.15 * s, 0, 0.175)], 0.115, KHAKI2))
        parts.append(ball((0.155 * s, 0.045, 0.085), (0.115, 0.165, 0.10), LEATHER, bend=lambda p: Vector((p.x, p.y, max(p.z, -0.75)))))
    # Corps en poire, ventre clair en trois anneaux.
    pear = lambda p: Vector((p.x * (1 - 0.22 * p.z), p.y * (1 - 0.22 * p.z), p.z))
    parts.append(ball((0, 0, 0.74), (0.34, 0.30, 0.42), NIGHT, bend=pear))
    parts.append(patch(lambda u, v: body((u - 0.5) * 2 * 0.78 * math.sqrt(max(0.0, 1 - (2 * v - 1) ** 2 * 0.75)), 0.42 + 0.60 * v, 0.012), CREAM, 14, 10))
    for z, w in ((0.60, 0.20), (0.74, 0.19), (0.88, 0.15)):
        parts.append(tube([body((u - 0.5) * 7 * w * 0.9, z, 0.014) for u in [i / 8 for i in range(9)]], 0.009, KHAKI2, sides=5))
    # Gilet ouvert, poches et ceinture.
    parts.append(patch(lambda u, v: body((0.62 + 0.16 * abs(2 * v - 1)) * (1 - u) + (math.tau - 0.62 - 0.16 * abs(2 * v - 1)) * u, 0.47 + 0.55 * v, 0.034 - 0.012 * v), KHAKI, 30, 10))
    for s in (-1, 1):
        parts.append(tube([body((0.62 + 0.16 * abs(2 * v - 1)) * s, 0.47 + 0.55 * v, 0.032 - 0.012 * v) for v in [i / 10 for i in range(11)]], 0.013, KHAKI2, sides=5))
    for s in (-1, 1):
        parts.append(ball((0.235 * s, 0.245, 0.66), (0.075, 0.04, 0.07), KHAKI2, turn=Matrix.Rotation(-0.75 * s, 3, "Z")))
        parts.append(ball((0.238 * s, 0.268, 0.70), (0.08, 0.04, 0.025), KHAKI, turn=Matrix.Rotation(-0.75 * s, 3, "Z")))
    parts.append(lathe([(0.355, 0.455), (0.368, 0.49), (0.358, 0.525)], (0, 0.0, 0), LEATHER, squash=(1, 0.9)))
    parts.append(ball((0, 0.33, 0.49), (0.05, 0.025, 0.045), "ffc93c"))
    # Élytres : deux coques émeraude qui s'écartent en bas, avec leur reflet.
    for s in (-1, 1):
        turn = Matrix.Rotation(0.13 * s, 3, "Y") @ Matrix.Rotation(-0.10, 3, "X")
        parts.append(ball((0.035 * s, -0.17, 0.73), (0.40, 0.32, 0.56), SHELL, turn=turn, keep=lambda p, s=s: p.x * s > 0.0 and p.y < 0.30, u=28, v=18))
        parts.append(ball((0.045 * s, -0.182, 0.735), (0.398, 0.325, 0.55), SHELL2, turn=turn, keep=lambda p, s=s: 0.30 < p.x * s < 0.62 and p.y < -0.1 and -0.55 < p.z < 0.72, u=28, v=18))
        parts.append(ball((0.05 * s, -0.192, 0.74), (0.398, 0.33, 0.55), SHELL3, turn=turn, keep=lambda p, s=s: 0.38 < p.x * s < 0.55 and p.y < -0.1 and 0.25 < p.z < 0.66, u=36, v=22))
    parts.append(tube([(0, -0.435, 1.06), (0, -0.492, 0.80), (0, -0.47, 0.52)], 0.012, BLACK, sides=6))
    # Foulard rouge noué sur le côté.
    parts.append(tube([(0.255 * math.cos(a), 0.235 * math.sin(a), 1.055 - 0.02 * math.sin(a)) for a in [math.tau * i / 20 for i in range(21)]], 0.068, RED, sides=8))
    parts.append(ball((0.13, 0.265, 1.02), (0.06, 0.05, 0.055), RED))
    for a, b, c in (((0.13, 0.28, 1.0), (0.17, 0.40, 0.92), (0.12, 0.36, 0.80)), ((0.14, 0.28, 1.0), (0.26, 0.37, 0.96), (0.25, 0.34, 0.86))):
        parts.append(tube(curve(a, b, c, 6), [0.025, 0.045, 0.055, 0.06, 0.055, 0.02], "d4614f", sides=8, squash=0.45))
    # Bras du haut, moufles de chitine.
    for s in (-1, 1):
        parts.append(tube(curve((0.27 * s, 0.0, 0.98), (0.47 * s, 0.02, 0.92), (0.47 * s, 0.10, 0.70), 8), [0.07, 0.078, 0.08, 0.08, 0.078, 0.08, 0.085, 0.07], NIGHT))
        parts.append(ball((0.47 * s, 0.115, 0.675), (0.088, 0.09, 0.092), NIGHT2))
    # Bras du bas : ils tiennent la carte devant le ventre.
    for s in (-1, 1):
        parts.append(tube(curve((0.27 * s, 0.10, 0.70), (0.42 * s, 0.27, 0.56), (0.21 * s, 0.44, 0.63), 8), [0.05, 0.058, 0.06, 0.06, 0.06, 0.06, 0.06, 0.05], NIGHT))
        parts.append(ball((0.20 * s, 0.455, 0.635), (0.07, 0.07, 0.07), NIGHT2))
    bm = bmesh.new()
    rows = [[bm.verts.new((x, 0.50 + 0.035 * math.cos(x * 24) + (0.56 - z) * 0.35, z + 0.01 * math.sin(x * 40))) for x in [-0.20 + 0.40 * i / 8 for i in range(9)]] for z in (0.50, 0.585, 0.67)]
    for a, b in zip(rows, rows[1:]):
        for i in range(8):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    parts.append(obj(bm, "fff3cf"))
    # Une croix rouge et un pointillé : il sait où il va.
    sheet = lambda x, z: Vector((x, 0.507 + 0.035 * math.cos(x * 24) + (0.56 - z) * 0.35, z))
    for a, b in (((0.055, 0.555), (0.115, 0.615)), ((0.055, 0.615), (0.115, 0.555))):
        parts.append(tube([sheet(*a), sheet(*b)], 0.011, RED, sides=5))
    for x, z in ((-0.13, 0.60), (-0.08, 0.575), (-0.03, 0.59), (0.015, 0.575)):
        parts.append(ball(sheet(x, z), (0.012, 0.012, 0.012), BLACK, u=6, v=4))
    # Besace et sa sangle en travers.
    parts.append(tube([(0.27, 0.10, 1.03), (0.12, 0.325, 0.90), (-0.12, 0.355, 0.70), (-0.33, 0.17, 0.53)], 0.024, LEATHER, sides=6, squash=0.6))
    parts.append(ball((-0.41, 0.04, 0.45), (0.085, 0.15, 0.13), "8a5636"))
    parts.append(ball((-0.445, 0.04, 0.495), (0.07, 0.155, 0.085), LEATHER))
    parts.append(ball((-0.515, 0.04, 0.45), (0.018, 0.028, 0.028), "ffc93c"))
    group("Corps", parts)

    # --- Tête ---
    parts = [ball(HEAD_AT, HEAD_R, NIGHT, u=32, v=20)]
    # Masque clair autour du museau, comme le marchand.
    def mask(u, v):
        a = (u - 0.5) * 2 * 1.75
        top = 1.40 - 0.085 * math.exp(-(a / 0.16) ** 2) - 0.16 * (abs(a) / 1.75) ** 3
        return face(a, 1.02 + (top - 1.02) * v, 0.007)
    parts.append(patch(mask, CREAM, 44, 10))
    for s in (-1, 1):
        # Œil rond cerné de noir, paupière lourde, pupille et reflet.
        c = on_head(0.225 * s, 1.455, -0.012)
        out = Vector((c.x / HEAD_R[0] ** 2, (c.y - HEAD_AT[1]) / HEAD_R[1] ** 2, 0.1)).normalized()
        flat = out.to_track_quat("Z", "Y").to_matrix()
        disc = lambda k, r, col, dx=0.0, dz=0.0: ball(c + out * (0.010 * k) + flat @ Vector((dx, dz, 0)), (r, r * 1.08, 0.016), col, turn=flat, u=20, v=10)
        parts.append(disc(0, 0.142, BLACK))
        parts.append(disc(1, 0.122, WHITE))
        parts.append(disc(2, 0.074, BLACK, -0.020 * s, -0.012))
        parts.append(disc(3.4, 0.026, WHITE, 0.012, 0.024))
        parts.append(disc(3.4, 0.012, WHITE, -0.034, -0.042))
        # Paupière : un croissant posé sur le haut de l'œil.
        def lid(u, v):
            x = (2 * u - 1) * 0.128
            high = math.sqrt(max(0.0, 0.130 ** 2 - x * x)) * 1.08
            low = min(high, 0.048 + 0.10 * s * x + 0.012 * (1 - (x / 0.128) ** 2))
            return c + out * (0.038 - 0.6 * x * x) + flat @ Vector((x, low + (high - low) * v, 0))
        parts.append(patch(lid, NIGHT2, 16, 3))
        parts.append(tube([lid(u, 0) + out * 0.002 for u in [0.06 + 0.88 * i / 10 for i in range(11)]], 0.010, BLACK, sides=5))
        # Cils du dessous, un trait de fatigue.
        for k in (-1, 0, 1):
            a = on_head((0.225 + 0.055 * k) * s, 1.315 + 0.012 * abs(k), 0.006)
            b = on_head((0.225 + 0.068 * k) * s, 1.268 + 0.018 * abs(k), 0.006)
            parts.append(tube([a, b], 0.009, BLACK, sides=5))
        # Mandibules en moustache de vieil explorateur.
        must = [on_head(x * s, z, 0.03) for x, z in ((0.012, 1.262), (0.075, 1.285), (0.15, 1.255), (0.215, 1.205), (0.275, 1.215), (0.305, 1.262))]
        parts.append(tube(must, [0.034, 0.052, 0.050, 0.038, 0.026, 0.008], WHITE, sides=9))
        # Antennes à massue.
        parts.append(tube(curve((0.30 * s, 0.22, 1.72), (0.52 * s, 0.34, 1.98), (0.66 * s, 0.22, 1.86), 8), 0.018, BLACK, sides=6))
        for k in range(3):
            parts.append(ball((0.665 * s + 0.018 * k * s, 0.215 - 0.03 * k, 1.875 - 0.055 * k), (0.062, 0.035, 0.028), "f0973c", turn=Matrix.Rotation(0.35 * s, 3, "Y")))
    parts.append(ball(on_head(0, 1.335, 0.012), (0.045, 0.03, 0.03), BLACK))
    parts.append(tube([on_head(x, 1.165 + 1.6 * x * x, 0.008) for x in (-0.09, -0.045, 0, 0.045, 0.09)], 0.011, BLACK, sides=5))
    # Casque d'explorateur, un peu de travers, percé par la corne.
    tilt = Matrix.Rotation(0.09, 3, "Y") @ Matrix.Rotation(-0.10, 3, "X")
    hat = Vector((0, -0.01, 1.70))
    parts.append(lathe([(0.0, 0.33), (0.12, 0.325), (0.24, 0.285), (0.34, 0.20), (0.385, 0.09), (0.42, 0.0)], hat, KHAKI, tilt, 32, (1.10, 1.04)))
    parts.append(lathe([(0.41, 0.035), (0.52, 0.0), (0.64, -0.065), (0.655, -0.085), (0.63, -0.09), (0.52, -0.035), (0.41, -0.01)], hat, KHAKI, tilt, 32, (1.04, 1.02)))
    parts.append(lathe([(0.415, 0.01), (0.428, 0.03), (0.415, 0.095), (0.39, 0.105)], hat, RED, tilt, 32, (1.10, 1.04)))
    for a in (0.0, math.pi):
        parts.append(tube([hat + tilt @ Vector((1.06 * r * math.cos(a + 1.5708), r * math.sin(a + 1.5708), z)) for r, z in ((0.395, 0.11), (0.345, 0.208), (0.245, 0.293), (0.10, 0.335))], 0.010, KHAKI2, sides=5))
    # Lunettes de protection relevées sur le casque.
    for s in (-1, 1):
        at = hat + tilt @ Vector((0.15 * s, 0.405, 0.10))
        turn = tilt @ Matrix.Rotation(-0.36 * s, 3, "Z") @ Matrix.Rotation(-1.30, 3, "X")
        parts.append(lathe([(0.0, 0.03), (0.075, 0.03)], at, "ff9a3c", turn, 16))
        parts.append(lathe([(0.075, 0.028), (0.085, 0.045), (0.110, 0.035), (0.113, 0.0), (0.105, -0.03)], at, LEATHER, turn, 16))
        parts.append(ball(at + turn @ Vector((-0.025, 0.028, 0.034)), (0.022, 0.016, 0.006), "ffe3a8", turn=turn))
    # La grande corne fourchue.
    horn = curve((0, 0.14, 1.93), (0, 0.44, 2.18), (0, 0.42, 2.50), 10)
    parts.append(tube(horn, [0.115, 0.105, 0.096, 0.088, 0.080, 0.073, 0.066, 0.060, 0.056, 0.052], NIGHT2, sides=12))
    for s in (-1, 1):
        parts.append(tube(curve((0, 0.42, 2.46), (0.05 * s, 0.39, 2.60), (0.17 * s, 0.44, 2.68), 7), [0.055, 0.052, 0.046, 0.040, 0.032, 0.022, 0.006], NIGHT2, sides=10))
    parts.append(lathe([(0.15, -0.02), (0.165, 0.015), (0.135, 0.045)], (0, 0.16, 1.955), KHAKI2, Matrix.Rotation(-0.62, 3, "X"), 18))
    group("Tete", parts, (0, 0, 1.08))
    export("scarabee.glb")


def pickaxe():
    reset()
    WOOD, WRAP, DARK, EDGE, LAVA, HOT, ASH = "5f3b2c", "c9563f", "2b2438", "5d4f86", "ff7a2a", "ffd257", "57505f"
    parts = []
    # Manche de bois brûlé, un peu tordu, gaine de cuir et pommeau.
    parts.append(tube([(0, 0, 0), (0.012, 0.01, 0.25), (-0.008, 0.0, 0.55), (0.006, -0.008, 0.85), (0, 0, 1.12)], [0.040, 0.036, 0.034, 0.038, 0.046], WOOD, sides=7, flat=True))
    for i in range(6):
        z = 0.12 + i * 0.045
        parts.append(tube([(0.004, 0.004, z), (0.004, 0.004, z + 0.036)], 0.047, WRAP if i % 2 else "a63f31", sides=8, flat=True))
    parts.append(ball((0, 0, 0.0), (0.06, 0.06, 0.05), DARK, u=7, v=5))
    # Fer d'obsidienne : deux pointes taillées en facettes, courbées vers le bas.
    def spike(s, length, droop, blunt):
        line = curve((0.05 * s, 0, 1.05), (length * 0.55 * s, 0, 1.14), (length * s, 0, 1.05 - droop), 7)
        sizes = [0.105, 0.112, 0.098, 0.082, 0.064, 0.044, blunt]
        core = tube(line, sizes, DARK, sides=6, flat=True, squash=0.72)
        ridge = tube([p + Vector((0, 0, r * 0.62)) for p, r in zip(line, sizes)], [r * 0.52 for r in sizes], EDGE, sides=4, flat=True, squash=0.8)
        # La veine de lave court des deux côtés, en zigzag.
        veins = []
        for y in (-1, 1):
            path = [p + Vector((0, y * r * 0.70, (0.022 if i % 2 else -0.026) - 0.012)) for i, (p, r) in enumerate(zip(line, sizes))][1:6]
            veins.append(tube(path, [0.010, 0.022, 0.018, 0.015, 0.005], LAVA, sides=5, flat=True))
            veins.append(tube([q + Vector((0, y * 0.010, 0)) for q in path[1:4]], [0.004, 0.010, 0.004], HOT, sides=5, flat=True))
        return [core, ridge] + veins
    parts += spike(-1, 0.52, 0.20, 0.006) + spike(1, 0.44, 0.13, 0.022)
    # Bloc central, clous de lave et cordage.
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1)
    for w in bm.verts:
        w.co = Vector((w.co.x * 0.125, w.co.y * 0.115, w.co.z * 0.14)) * (1 + 0.14 * noise.noise(w.co * 3)) + Vector((0, 0, 1.06))
    parts.append(obj(bm, ASH, True))
    for y in (-1, 1):
        parts.append(ball((0, 0.098 * y, 1.07), (0.052, 0.034, 0.058), LAVA, u=6, v=4))
        parts.append(ball((0, 0.122 * y, 1.075), (0.026, 0.020, 0.030), HOT, u=6, v=4))
    for z in (0.90, 0.935):
        parts.append(tube([(0.052 * math.cos(a), 0.052 * math.sin(a), z) for a in [math.tau * i / 10 for i in range(11)]], 0.018, "e0b36a", sides=5))
    # Éclats d'obsidienne sur le dessus.
    for x, lean, h in ((-0.05, -0.35, 0.17), (0.035, 0.15, 0.22), (0.085, 0.55, 0.12)):
        up = Vector((math.sin(lean), 0, math.cos(lean)))
        a = Vector((x, 0, 1.13))
        parts.append(tube([a, a + up * h * 0.6, a + up * h], [0.034, 0.030, 0.002], EDGE, sides=5, flat=True))
    group("Pioche", parts)
    export("pioche_volcanique.glb")



if __name__ == "__main__":
    beetle()
    pickaxe()
