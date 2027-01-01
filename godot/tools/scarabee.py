"""Sculpte le scarabée explorateur et la pioche volcanique, en formes simples et couleurs unies
(le jeu ajoute les deux tons et le contour : scripts/toon.gd).
À relancer depuis godot/ si un modèle change :
blender --background --python tools/scarabee.py
Le personnage regarde vers +Y ici, donc vers -Z dans Godot, comme le lapin et le marchand."""
import bpy, bmesh, math, os, sys
from mathutils import Vector, Matrix, noise

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from visage import visage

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


def rot(x=0.0, y=0.0, z=0.0):
    return Matrix.Rotation(z, 3, "Z") @ Matrix.Rotation(y, 3, "Y") @ Matrix.Rotation(x, 3, "X")


def limb(points, color, hand=None, r=0.066, claw=True):
    """Un bras d'insecte : deux segments renflés, une jointure, et une main à deux doigts."""
    a, b, c = (Vector(p) for p in points)
    parts = [tube([a, a.lerp(b, 0.5), b], [r * 0.8, r * 1.15, r * 0.8], color), ball(b, (r * 1.05,) * 3, color, u=10, v=8),
             tube([b, b.lerp(c, 0.55), c], [r * 0.8, r * 1.3, r * 0.9], color)]
    if hand:
        parts.append(ball(c, (r * 1.45,) * 3, hand, u=12, v=9))
        if claw:
            way = (c - b).normalized()
            out = way.orthogonal().normalized()
            for s in (-1, 1):
                parts.append(tube([c + out * r * 0.6 * s, c + out * r * 1.5 * s + way * r * 1.4, c + out * r * 1.5 * s + way * r * 2.7], [r * 0.7, r * 0.6, 0.004], hand, sides=7))
    return parts


def elytra(shell, at=(0, -0.10, 0.72), r=(0.50, 0.44, 0.62), spread=0.12, lean=-0.06, spots=None, rim=0.036):
    """La grosse carapace, qui dépasse de chaque côté du corps : deux moitiés, un liseré clair, un reflet.
    spots : taches (angle depuis la couture, hauteur, taille) et leur couleur."""
    dark, mid, light = shell
    parts = []
    for s in (-1, 1):
        turn = rot(lean, spread * s)
        c = Vector(at) + Vector((0.03 * s, 0, 0))
        parts.append(ball(c, r, dark, turn=turn, u=32, v=20, bend=lambda p, s=s: Vector((max(p.x * s, 0.0) * s, min(p.y, 0.25), p.z))))
        parts.append(ball(c + Vector((0.004 * s, -0.012, 0)), r, mid, turn=turn, u=32, v=20, keep=lambda p, s=s: 0.14 < p.x * s and p.y < 0.05 and p.z > -0.35))
        parts.append(ball(c + Vector((0.008 * s, -0.026, 0.004)), r, light, turn=turn, u=40, v=26, keep=lambda p, s=s: 0.40 < p.x * s < 0.62 and p.y < -0.2 and 0.30 < p.z < 0.70))
        q = math.sqrt(1 - 0.25 ** 2)
        edge = [c + turn @ Vector((q * math.sin(t) * s * r[0], 0.25 * r[1], q * math.cos(t) * r[2])) for t in [0.10 + (math.pi - 0.16) * i / 20 for i in range(21)]]
        parts.append(tube(edge, rim, light, sides=8))
        for a, z, size in spots[0] if spots else ():
            k = math.sqrt(1 - z * z)
            n = Vector((math.sin(a) * k * s, -math.cos(a) * k, z))
            out = (turn @ Vector((n.x / r[0], n.y / r[1], n.z / r[2]))).normalized()
            parts.append(ball(c + turn @ Vector((n.x * r[0], n.y * r[1], n.z * r[2])) + out * 0.014, (size, size, 0.02), spots[1], turn=out.to_track_quat("Z", "Y").to_matrix(), u=14, v=8))
    return parts


def trunk(skin, belly, groove, boots, at=(0, 0.03, 0.66), r=(0.36, 0.32, 0.44), stance=0.17, bands=4):
    """Deux pattes, un ventre en gros anneaux."""
    parts = []
    for s in (-1, 1):
        parts.append(tube([(stance * s, 0, at[2] - 0.2), (stance * 1.12 * s, 0.02, 0.12)], [0.10, 0.085], skin))
        parts.append(ball((stance * 1.15 * s, 0.07, 0.075), (0.125, 0.185, 0.085), boots, bend=lambda p: Vector((p.x, p.y, max(p.z, -0.8)))))
    parts.append(ball(at, r, skin, u=26, v=18))
    low, high = at[2] - r[2] * 0.72, at[2] + r[2] * 0.62
    step = (high - low) / bands
    for i in range(bands):
        def ring(u, v, i=i):
            z = low + step * (i + 0.04 + 0.90 * v)
            k = (z - at[2]) / r[2]
            q = math.sqrt(max(0.0, 1 - k * k))
            a = (u - 0.5) * 2.1 * (1 - 0.25 * abs(k))
            puff = 0.012 + 0.030 * math.sin(math.pi * v)
            return Vector((at[0] + math.sin(a) * (r[0] * q + puff), at[1] + math.cos(a) * (r[1] * q + puff), z))
        parts.append(patch(ring, belly if i % 2 == 0 else groove, 18, 6))
    return parts


def collar(shell, at=(0, -0.04, 1.08), r=(0.48, 0.38, 0.25)):
    """La plaque d'épaules, d'où sort la tête."""
    dark, mid, light = shell
    q = math.sqrt(1 - 0.42 ** 2)
    return [ball(at, r, dark, u=30, v=18, bend=lambda p: Vector((p.x, p.y, max(p.z, -0.42)))),
            ball(Vector(at) + Vector((0, 0, 0.012)), r, mid, u=30, v=18, keep=lambda p: 0.15 < p.z < 0.62 and p.y < 0.75),
            tube([Vector(at) + Vector((q * r[0] * math.cos(a), q * r[1] * math.sin(a), -0.42 * r[2])) for a in [math.tau * i / 28 for i in range(29)]], 0.036, light, sides=8)]


def feeler(s, tint, a=(0.15, 0.06, 1.58), b=(0.30, 0.10, 1.90), c=(0.52, 0.18, 1.88), leaf=0.105):
    """Une antenne coudée, et son éventail de trois feuilles."""
    side = lambda p: (p[0] * s, p[1], p[2])
    parts = [tube(curve(side(a), side(b), side(c), 8), 0.024, BLACK, sides=6)]
    for k in range(3):
        turn = rot(0, (0.55 + 0.50 * k) * s)
        parts.append(ball(Vector(side(c)) + turn @ Vector((0, 0, leaf * 0.85)), (0.038, 0.030, leaf), tint, turn=turn, u=10, v=8))
    return parts


def fangs(color, open_=0.05, size=1.0, z=1.17):
    """Deux petites mandibules, de chaque côté de la bouche."""
    parts = []
    for s in (-1, 1):
        a = on_head(0.19 * s, z + 0.02, -0.02)
        parts.append(tube(curve(a, a + Vector((0.11 * s, 0.20, -0.05)) * size, Vector((open_ * s, a.y + 0.21 * size, a.z - 0.045)), 7), [k * size for k in (0.060, 0.062, 0.056, 0.047, 0.036, 0.022, 0.004)], color, sides=9))
    return parts


def skull(skin, plate, at=(0, 0.14, 1.34), r=(0.41, 0.34, 0.31)):
    """La tête, plus large que haute, et la plaque claire du bas du visage. Règle on_head et face."""
    global HEAD_AT, HEAD_R
    HEAD_AT, HEAD_R = at, r
    top, low = at[2] - 0.02, at[2] - r[2] * 0.93
    return [ball(at, r, skin, u=32, v=20),
            patch(lambda u, v: face((u - 0.5) * 2.3, low + (top - 0.10 * (2 * u - 1) ** 2 - low) * v, 0.012), plate, 30, 10)]


def scarf(color, light, z=1.10, r=(0.36, 0.33), thick=0.085):
    """Un gros foulard noué sur le côté."""
    parts = [tube([(r[0] * math.cos(a), 0.03 + r[1] * math.sin(a), z - 0.03 * math.sin(a)) for a in [math.tau * i / 24 for i in range(25)]], thick, color, sides=9),
             ball((0.17, 0.36, z - 0.05), (0.085, 0.07, 0.08), color)]
    for a, b, c in (((0.16, 0.38, z - 0.08), (0.20, 0.50, z - 0.22), (0.14, 0.44, z - 0.40)), ((0.19, 0.38, z - 0.08), (0.36, 0.46, z - 0.16), (0.36, 0.42, z - 0.32))):
        parts.append(tube(curve(a, b, c, 6), [0.035, 0.065, 0.080, 0.085, 0.080, 0.050], light, sides=8, squash=0.40))
    return parts


HEAD_AT = (0, 0.14, 1.34)
HEAD_R = (0.41, 0.34, 0.31)
NIGHT, NIGHT2 = "2f3a6b", "5f70b8"
SHELL, SHELL2, SHELL3 = "17795a", "35b483", "b6f2c6"
CREAM, KHAKI, KHAKI2, RED, LEATHER, BLACK, WHITE = "f2e2b8", "dcbf80", "a9844c", "c8463a", "6b412c", "1a1520", "fff9ea"


def beetle():
    """Scarabert : un dynaste, la corne plus haute que lui, le casque enfoncé dessus et la carte dans les pattes du bas."""
    reset()
    parts = trunk(NIGHT, CREAM, "d9bd86", LEATHER)
    parts += elytra((SHELL, SHELL2, SHELL3))
    parts += collar((SHELL, SHELL2, SHELL3))
    parts += scarf(RED, "e06a52")
    # En haut, un poing sur la hanche ; l'autre porte la longue-vue contre l'épaule.
    parts += limb([(-0.36, 0.04, 0.98), (-0.70, 0.10, 0.88), (-0.50, 0.26, 0.66)], NIGHT, NIGHT2)
    parts += limb([(0.36, 0.04, 0.98), (0.68, 0.16, 0.86), (0.60, 0.36, 1.06)], NIGHT, NIGHT2)
    parts.append(tube([(0.595, 0.36, 0.92), (0.61, 0.37, 1.22)], 0.062, "8a5636", sides=12))
    parts.append(tube([(0.61, 0.37, 1.20), (0.63, 0.38, 1.46)], 0.080, "f0a93c", sides=12))
    parts.append(tube([(0.628, 0.378, 1.42), (0.634, 0.381, 1.48)], 0.094, "8a5636", sides=12))
    # En bas, la carte grande ouverte et sa croix rouge.
    for s in (-1, 1):
        parts += limb([(0.30 * s, 0.14, 0.74), (0.46 * s, 0.34, 0.60), (0.27 * s, 0.47, 0.66)], NIGHT, NIGHT2, r=0.055, claw=False)
    page = lambda x, z: Vector((x, 0.50 + 0.03 * math.cos(x * 20) + (0.62 - z) * 0.30, z))
    parts.append(patch(lambda u, v: page((u - 0.5) * 0.56, 0.50 + 0.28 * v), "fff3cf", 10, 4))
    parts.append(patch(lambda u, v: page((0.5 - u) * 0.56, 0.50 + 0.28 * v) - Vector((0, 0.006, 0)), "d9bd86", 10, 4))
    near = Vector((0, 0.012, 0))
    for a, b in (((0.08, 0.60), (0.19, 0.71)), ((0.08, 0.71), (0.19, 0.60))):
        parts.append(tube([page(*a) + near, page(*b) + near], 0.020, RED, sides=5))
    for x, z in ((-0.20, 0.70), (-0.11, 0.64), (-0.02, 0.68)):
        parts.append(ball(page(x, z) + near, (0.026, 0.012, 0.026), BLACK, u=8, v=6))
    group("Corps", parts)

    parts = skull(NIGHT, CREAM)
    for s in (-1, 1):
        parts += feeler(s, "ff9d3c", (0.24, -0.02, 1.46), (0.52, 0.02, 1.66), (0.64, 0.10, 1.60))
        # Sa moustache de vieil explorateur, plus large que sa tête.
        must = [on_head(0.02 * s, 1.175, 0.03), on_head(0.13 * s, 1.200, 0.05), on_head(0.25 * s, 1.170, 0.06), Vector((0.40 * s, 0.40, 1.14)), Vector((0.50 * s, 0.34, 1.25))]
        parts.append(tube(must, [0.040, 0.064, 0.060, 0.042, 0.006], WHITE, sides=9))
    # Le casque, percé par la corne.
    tilt = rot(-0.16, 0.07)
    hat = Vector((0, 0.03, 1.615))
    parts.append(lathe([(0.0, 0.26), (0.14, 0.25), (0.26, 0.19), (0.32, 0.09), (0.335, 0.0)], hat, KHAKI, tilt, 32, (1.08, 1.04)))
    parts.append(lathe([(0.32, 0.03), (0.44, 0.0), (0.53, -0.055), (0.515, -0.085), (0.42, -0.04), (0.32, -0.02)], hat, KHAKI, tilt, 32))
    parts.append(lathe([(0.340, 0.005), (0.350, 0.03), (0.338, 0.085), (0.318, 0.09)], hat, RED, tilt, 32, (1.08, 1.04)))
    horn = curve((0, 0.14, 1.72), (0, 0.24, 2.30), (0, 0.74, 2.36), 12)
    parts.append(tube(horn, [0.120 - 0.0064 * k for k in range(12)], NIGHT2, sides=12))
    for s in (-1, 1):
        parts.append(tube(curve((0, 0.70, 2.36), (0.05 * s, 0.84, 2.36), (0.16 * s, 0.90, 2.46), 7), [0.054, 0.052, 0.046, 0.040, 0.032, 0.022, 0.005], NIGHT2, sides=10))
    a = Vector(horn[6])
    parts.append(tube([a, a + Vector((0, 0.05, -0.10)), a + Vector((0, 0.13, -0.15))], [0.060, 0.045, 0.005], NIGHT2, sides=9))
    visage("scarabee", group("Tete", parts, (0, 0, 1.10)), HEAD_AT, HEAD_R, {"halo": CREAM, "at": (54, -14), "lid": (0.20, 0.10, NIGHT2), "nose": (BLACK, 24, 12), "mouth": "sourire", "lips": 74})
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
