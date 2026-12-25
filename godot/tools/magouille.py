"""Sculpte la bande du Casino Magouilles : Lionel le videur, le Don et sa voiture.
Mêmes formes simples et couleurs unies que Scarabert (tools/scarabee.py).
À relancer depuis godot/ si un modèle change :
blender --background --python tools/magouille.py
Tout regarde vers +Y ici, donc vers -Z dans Godot. Les morceaux à animer sont des objets à part,
posés sur leur pivot : Tete (qui porte Machoire, Paupieres, Lunettes ou Chapeau, Cigare), Queue, Jambes, Roue*.
Un bras est fait de Bras, AvantBras et Main, chacun droit devant sur son pivot : scripts/limb.gd les replie."""
import bpy, bmesh, math, os, sys
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scarabee import reset, obj, ball, tube, curve, lathe, patch, group, export

FONT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "font", "FishoFont.ttf")
BLACK, WHITE, GOLD, CREAM, PAPER = "1a1520", "fff9ea", "ffc93c", "f2e2b8", "fff3cf"
VIOLET, VIOLET2, VIOLET3 = "4a2a78", "6d43a8", "a57be0"
turn_x = lambda a: Matrix.Rotation(a, 3, "X")
turn_y = lambda a: Matrix.Rotation(a, 3, "Y")
turn_z = lambda a: Matrix.Rotation(a, 3, "Z")


class Skin:
    """Un ellipsoïde dont on retrouve la surface : on y pose yeux, taches et boutons."""
    def __init__(self, at, r, pear=0.0):
        self.at, self.r, self.pear = Vector(at), r, pear

    def ball(self, color):
        return ball(self.at, self.r, color, u=32, v=20, bend=lambda p: Vector((p.x * (1 - self.pear * p.z), p.y * (1 - self.pear * p.z), p.z)))

    def round(self, a, z, puff=0.0):
        """À l'angle a (0 = devant) et à la hauteur z."""
        k = max(-1.0, min(1.0, (z - self.at.z) / self.r[2]))
        q = math.sqrt(1 - k * k) * (1 - self.pear * k)
        return Vector((self.at.x + math.sin(a) * (self.r[0] * q + puff), self.at.y + math.cos(a) * (self.r[1] * q + puff), z))

    def front(self, x, z, puff=0.0):
        k = max(-1.0, min(1.0, (z - self.at.z) / self.r[2]))
        wide = self.r[0] * math.sqrt(1 - k * k) * (1 - self.pear * k)
        return self.round(math.asin(max(-1.0, min(1.0, (x - self.at.x) / max(wide, 1e-4)))), z, puff)


def eye(parts, c, out, s, r, skin, white=WHITE, iris=None, droop=0.40, slant=0.0, pupil=0.60):
    """Œil rond du jeu : cerne noir, blanc, pupille, reflet, et une paupière lourde (slant : air méchant)."""
    out = Vector(out).normalized()
    flat = out.to_track_quat("Z", "Y").to_matrix()
    disc = lambda k, q, col, dx=0.0, dz=0.0, thin=1.0: ball(c + out * (0.010 * k) + flat @ Vector((dx, dz, 0)), (q * thin, q * 1.08, 0.016), col, turn=flat, u=20, v=10)
    parts.append(disc(0, r * 1.17, BLACK))
    parts.append(disc(1, r, white))
    if iris:
        parts.append(disc(2, r * 0.74, iris, -0.10 * r * s, -0.12 * r))
    parts.append(disc(3, r * pupil, BLACK, -0.12 * r * s, -0.12 * r, 0.62 if iris else 1.0))
    parts.append(disc(4.2, r * 0.20, WHITE, 0.08 * r, 0.16 * r))
    w = r * 1.05
    def lid(u, v):
        x = (2 * u - 1) * w
        high = math.sqrt(max(0.0, (w * 1.02) ** 2 - x * x)) * 1.08
        low = min(high, r * (1 - 2 * droop) + slant * s * x)
        low = max(low, -high)
        return c + out * (0.052 - 0.7 * x * x) + flat @ Vector((x, low + (high - low) * v, 0))
    parts.append(patch(lid, skin, 18, 4))
    parts.append(tube([lid(0.04 + 0.92 * i / 10, 0) + out * 0.003 for i in range(11)], r * 0.09, BLACK, sides=5))


def text(words, size, color, place, turn=None, align="CENTER"):
    """Texte à plat dans la police du jeu, lisible depuis +Z avant « turn »."""
    c = bpy.data.curves.new("t", "FONT")
    c.font = bpy.data.fonts.load(FONT, check_existing=True)
    c.body, c.size, c.align_x, c.align_y, c.resolution_u = words, size, align, "CENTER", 1
    o = bpy.data.objects.new("t", c)
    bpy.context.collection.objects.link(o)
    bpy.context.view_layer.update()
    mesh = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(o)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    for w in bm.verts:
        w.co = (turn @ w.co if turn else w.co) + Vector(place)
    return obj(bm, color, True)


def slab(size, at, color, soft=0.0, turn=None):
    """Pavé, aux arêtes adoucies si soft > 0."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for w in bm.verts:
        w.co = Vector((w.co.x * size[0], w.co.y * size[1], w.co.z * size[2]))
    if soft:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=soft, segments=2, affect="EDGES", profile=0.5)
    for w in bm.verts:
        w.co = (turn @ w.co if turn else w.co) + Vector(at)
    return obj(bm, color, True)


def loft(rings, color, flat=False, caps=True):
    bm = bmesh.new()
    rows = [[bm.verts.new(p) for p in ring] for ring in rings]
    n = len(rows[0])
    for a, b in zip(rows, rows[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    if caps:
        bm.faces.new(rows[0])
        bm.faces.new(rows[-1])
    return obj(bm, color, flat)


def blend(keys, t):
    """Valeurs interpolées en douceur entre des clés (t, a, b, ...)."""
    for a, b in zip(keys, keys[1:]):
        if t <= b[0]:
            k = max(0.0, (t - a[0]) / (b[0] - a[0]))
            k = k * k * (3 - 2 * k)
            return [x + (y - x) * k for x, y in zip(a[1:], b[1:])]
    return list(keys[-1][1:])


def fin(outline, at, color, turn=None, thick=0.03):
    """Nageoire : un contour (x, z) fermé, bombé au milieu."""
    n = len(outline)
    mid = sum((Vector((x, 0, z)) for x, z in outline), Vector()) / n
    bm = bmesh.new()
    move = lambda p: (turn @ p if turn else p) + Vector(at)
    rim = [bm.verts.new(move(Vector((x, 0, z)))) for x, z in outline]
    for y in (-thick, thick):
        hub = bm.verts.new(move(mid + Vector((0, y, 0))))
        for k in range(n):
            bm.faces.new((rim[k], rim[(k + 1) % n], hub))
    return obj(bm, color)


def sail(parts, at, turn, rays, color, rib, thick=0.022):
    """Nageoire à rayons (x, z du pied, x, z de la pointe) : une voile gonflée, creusée entre les rayons, nervurée des deux côtés."""
    move = lambda p: Vector(at) + turn @ p
    def spot(k, v, side=0.0):
        i = min(int(k), len(rays) - 2)
        t = k - i
        x0, z0, x1, z1 = [a + (b - a) * t for a, b in zip(rays[i], rays[i + 1])]
        v *= 1 - 0.20 * math.sin(math.pi * t)
        return move(Vector((x0 + (x1 - x0) * v, side * thick * max(0.0, 1 - v) ** 0.6, z0 + (z1 - z0) * v)))
    n = (len(rays) - 1) * 6
    rings = [[spot(i / 6, v / 5, 1) for v in range(6)] + [spot(i / 6, v / 5, -1) for v in range(4, -1, -1)] for i in range(n + 1)]
    parts.append(loft(rings, color))
    for k in range(len(rays)):
        parts.append(tube([spot(k, v) for v in (0, 0.35, 0.7, 1.03)], [thick * 1.55, thick * 1.25, thick * 0.85, thick * 0.45], rib, sides=8))


def shoe(parts, s, x, color, sole=BLACK, big=1.0):
    parts.append(ball((x * s, 0.055, 0.095), (0.135 * big, 0.205 * big, 0.115), color, bend=lambda p: Vector((p.x, p.y, max(p.z, -0.72)))))
    parts.append(ball((x * s, 0.055, 0.03), (0.142 * big, 0.213 * big, 0.03), sole))


def cap(c, r, out, wide, color, thin=1.0):
    """Calotte posée sur une boule (centre c, rayon r), autour de la direction out : iris, pupille, reflet, verre."""
    flat = Vector(out).normalized().to_track_quat("Z", "Y").to_matrix()
    def at(u, v):
        q = math.tau * u
        return c + flat @ Vector((math.sin(wide * v) * math.cos(q) * thin, math.sin(wide * v) * math.sin(q), math.cos(wide * v))) * r
    return patch(at, color, 24, 5)


def globe(parts, lid, c, out, s, r, skin, skin2, white, iris, top=(-0.34, 0.30), low=0.62, pupil=0.40):
    """Œil en relief : tout est posé sur la même boule, rien ne peut traverser la tête. « lid » reçoit la paupière du haut,
    à part : elle glisse sur l'œil en tournant autour de c."""
    out = Vector(out).normalized()
    parts.append(ball(c, (r, r, r), white, u=28, v=18))
    parts.append(cap(c, r * 1.010, out, 0.62, iris))
    parts.append(cap(c, r * 1.022, out, pupil, BLACK, 0.80))
    parts.append(cap(c, r * 1.034, out + Vector((0.16, 0, 0.20)), 0.12, WHITE))
    # Paupières. top : penchant de celle du haut (négatif, vers le nez : mauvais ; positif : doux) et sa hauteur.
    for way, edge, col, puff in ((Vector((top[0] * s, 0.22, 1)), top[1], skin2, 1.055), (Vector((0, 0.25, -1)), low, skin, 1.040)):
        turn = way.normalized().to_track_quat("Z", "Y").to_matrix()
        rim = math.acos(edge)
        shell = lambda q, k: c + turn @ Vector((math.sin(k) * math.cos(q), math.sin(k) * math.sin(q), math.cos(k))) * r * puff
        into = lid if way.z > 0 else parts
        into.append(patch(lambda u, v: shell(math.tau * u, rim * v), col, 28, 8))
        into.append(tube([shell(math.tau * i / 28, rim) for i in range(29)], 0.012 if way.z > 0 else 0.007, BLACK, sides=6))


def hold(child, parent):
    """Attache un morceau à un autre : le chapeau et les lunettes suivent la tête."""
    child.parent = parent
    child.location -= parent.location


def segment(name, parts, start, end, up=(0, 0, 1)):
    """Un os : modelé droit devant (+Y) depuis son pivot, puis posé de start vers end."""
    o = group(name, parts)
    way = (Vector(end) - Vector(start)).normalized()
    side = way.cross(Vector(up)).normalized()
    o.matrix_world = Matrix.Translation(start) @ Matrix((side, way, side.cross(way))).transposed().to_4x4()
    return o


def ring(parts, at, way, r, out, gem):
    """Bague enfilée sur un doigt qui file vers way, pierre tournée vers out."""
    way = Vector(way).normalized()
    out = (Vector(out) - way * way.dot(Vector(out))).normalized()
    side = way.cross(out)
    parts.append(tube([at + (out * math.cos(q) + side * math.sin(q)) * r for q in [math.tau * i / 16 for i in range(17)]], 0.009, GOLD, sides=6))
    turn = out.to_track_quat("Z", "Y").to_matrix()
    parts.append(ball(at + out * (r + 0.003), (0.021, 0.021, 0.011), GOLD, turn=turn, u=12, v=8))
    parts.append(ball(at + out * (r + 0.010), (0.015, 0.015, 0.013), gem, turn=turn, u=8, v=6))


def chain(parts, line, color, r=0.013):
    """Chaîne : des maillons serrés sur un fil."""
    parts.append(tube(line, r * 0.5, color, sides=5))
    left = 0.0
    for a, b in zip(line, line[1:]):
        far = (b - a).length
        while left < far:
            parts.append(ball(a + (b - a) * (left / far), (r, r, r), color, u=8, v=6))
            left += r * 2.1
        left -= far


# --- Lionel -----------------------------------------------------------------------

def lionel():
    reset()
    FUR, FUR2, MUZZLE, MANE, MANE2, MANE3, SUIT, SUIT2, RED = "eda640", "d98a2b", "fde6b5", "8a3d22", "b9582c", "a04a28", "2c2a3c", "45425c", "b8493f"
    chest = Skin((0, 0, 0.92), (0.54, 0.36, 0.52), -0.20)
    parts = []
    for s, name in ((1, "JambeD"), (-1, "JambeG")):
        leg = [tube([(0.20 * s, 0, 0.66), (0.205 * s, 0, 0.15)], [0.165, 0.135], SUIT, sides=14)]
        shoe(leg, s, 0.215, "57303a", big=1.12)
        group(name, leg, (0.20 * s, 0, 0.62))
    parts.append(chest.ball(SUIT))
    # Chemise, revers et cravate rouge trop courte pour lui.
    parts.append(patch(lambda u, v: chest.round((u - 0.5) * 2 * (0.03 + 0.46 * v), 0.86 + 0.50 * v, 0.008), WHITE, 12, 10))
    for s in (-1, 1):
        parts.append(patch(lambda u, v: chest.round(s * (0.03 + 0.46 * v + 0.20 * u * math.sin(math.pi * min(1.0, 0.12 + v * 0.95))), 0.86 + 0.50 * v, 0.020), SUIT2, 5, 12))
    parts.append(patch(lambda u, v: chest.front((u - 0.5) * (0.05 + 0.10 * math.sin(math.pi * min(1, v * 1.15))), 0.98 + 0.34 * (1 - v), 0.022), RED, 6, 10))
    parts.append(ball(chest.front(0, 1.325, 0.02), (0.055, 0.04, 0.045), "d4614f"))
    # Écusson doré : une carpe, l'insigne de la maison.
    pin = chest.front(-0.25, 1.265, 0.030)
    parts.append(ball(pin, (0.045, 0.025, 0.028), GOLD))
    parts.append(fin([(0, 0), (-0.05, 0.035), (-0.05, -0.035)], pin + Vector((-0.03, 0, 0)), GOLD, turn_z(0.5), 0.015))
    for s in (-1, 1):
        parts.append(ball((0.455 * s, -0.01, 1.175), (0.205, 0.195, 0.195), SUIT))
    group("Corps", parts)
    # Bras articulés. Pose de départ : croisés, le gauche devant.
    UPPER, FORE = 0.42, 0.50
    for s, side, wrist, bend in ((1, "D", (-0.10, 0.50, 1.06), (0.60, 0.20, 0.86)), (-1, "G", (0.10, 0.60, 0.93), (-0.62, 0.24, 0.82))):
        shoulder = (0.47 * s, -0.01, 1.17)
        segment("Bras" + side, [tube([(0, 0, 0), (0, UPPER * 0.5, 0), (0, UPPER, 0)], [0.184, 0.180, 0.170], SUIT, sides=16), ball((0, 0, 0), (0.186, 0.186, 0.186), SUIT), ball((0, UPPER, 0), (0.172, 0.172, 0.172), SUIT)], shoulder, bend)
        segment("AvantBras" + side, [tube([(0, 0, 0), (0, FORE * 0.5, 0), (0, FORE, 0)], [0.168, 0.152, 0.130], SUIT, sides=16), tube([(0, FORE - 0.012, 0), (0, FORE + 0.050, 0)], 0.133, WHITE, sides=16),
            ball((0.112 * s, FORE + 0.020, -0.070), (0.018, 0.018, 0.018), GOLD, u=10, v=8)], bend, wrist)
        # Patoune ; ses griffes sont rentrées dans les doigts, le jeu les fait glisser dehors.
        paw, claws = [ball((0.012 * s, 0.140, 0), (0.125, 0.145, 0.158), FUR, u=24, v=16)], []
        for x, y, z in ((0.215, 0.032, 0.108), (0.255, 0.050, 0.038), (0.255, 0.050, -0.038), (0.215, 0.032, -0.108)):
            paw.append(ball((y * s, x, z), (0.078, 0.076, 0.054), FUR, u=18, v=12))
            claws.append(tube([((y + 0.016) * s, x - 0.075, z), ((y + 0.022) * s, x - 0.030, z), ((y + 0.010) * s, x + 0.018, z), ((y - 0.016) * s, x + 0.052, z)], [0.020, 0.021, 0.015, 0.002], WHITE, sides=9))
        # Coussinets, côté paume.
        paw.append(ball((-0.088 * s, 0.150, 0), (0.040, 0.070, 0.085), "c9785c", u=16, v=10))
        hand = segment("Main" + side, paw, wrist, Vector(wrist) + (Vector(wrist) - Vector(bend)))
        nails = group("Griffes" + side, claws)
        nails.parent = hand

    # Queue : elle part de l'intérieur de la veste, remonte sur le côté, et finit en flamme.
    line = curve((0, -0.14, 0.68), (0.02, -0.58, 0.46), (0.17, -0.76, 0.58), 8) + curve((0.17, -0.76, 0.58), (0.30, -0.88, 0.67), (0.33, -0.80, 0.86), 7)[1:]
    tail = [tube(line, [0.078 - 0.026 * i / 13 for i in range(14)], FUR, sides=12)]
    end = line[-1]
    for k in range(7):
        a = math.tau * k / 6
        spread = 0.0 if k == 6 else 1.0
        out = Vector((math.cos(a), math.sin(a), 0)) * spread
        long = 0.40 if k == 6 else 0.29 + 0.03 * math.sin(k * 2.3)
        tail.append(tube(curve(end - Vector((0, 0, 0.055)) + out * 0.015, end + out * 0.145 + Vector((0, 0, long * 0.42)), end + out * 0.055 + Vector((0.07, 0.02, long)), 8), [0.040, 0.066, 0.082, 0.084, 0.074, 0.056, 0.032, 0.003], MANE if k % 2 else MANE3, sides=10))
    group("Queue", tail, (0, -0.22, 0.62))

    # --- Tête, dans sa crinière ---
    head = Skin((0, 0.06, 1.80), (0.52, 0.45, 0.43))
    parts = [head.ball(FUR)]
    # La crinière : un coussin sombre et des mèches en épis, qui partent toutes du milieu vers le dehors.
    parts.append(ball((0, -0.12, 1.80), (0.62, 0.36, 0.59), MANE, u=28, v=18))
    def nape(p, a, lift=0.0):
        """Point de la nuque : p s'éloigne du milieu du dos, a tourne autour."""
        way = Vector((math.sin(p) * math.sin(a), -math.cos(p), math.sin(p) * math.cos(a)))
        return Vector((0, -0.12, 1.80)) + Vector((way.x * 0.62, way.y * 0.36, way.z * 0.59)) + way * lift
    for count, near, far, size, col, off in ((11, 0.80, 1.60, 0.185, MANE, 0.5), (8, 0.36, 1.20, 0.195, "b9582c", 0.2), (4, -0.30, 0.74, 0.190, "b9582c", 0.35)):
        for k in range(count):
            a = math.tau * (k + off + 0.16 * math.sin(k * 1.9 + count)) / count
            tip = far + 0.10 * math.sin(k * 2.4 + count)
            line = [nape(near + (tip - near) * q, a + 0.10 * q, 0.15 * q * q - 0.02) for q in [i / 6 for i in range(7)]]
            parts.append(tube(line, [size * q for q in (0.70, 0.95, 1.0, 0.86, 0.62, 0.34, 0.02)], col if k % 2 else MANE3, sides=8, squash=0.55))
    for count, reach, y, size, col, off in ((15, 0.88, -0.16, 0.190, MANE, 0.0), (15, 0.76, 0.05, 0.165, MANE2, 0.5)):
        for k in range(count):
            a = math.tau * (k + off) / count
            way = Vector((math.sin(a), 0, math.cos(a)))
            side = Vector((math.cos(a), 0, -math.sin(a)))
            far = reach * (1.0 + 0.07 * math.sin(k * 2.4)) * (0.90 if way.z < -0.5 else 1.0)
            root = Vector((0, y, 1.80)) + way * 0.36
            tip = Vector((0, y - 0.10, 1.80)) + way * far + side * 0.12
            parts.append(tube(curve(root, (root + tip) / 2 + side * -0.05 + Vector((0, 0.07, 0)), tip, 7), [size * q for q in (0.72, 0.95, 1.0, 0.92, 0.72, 0.42, 0.03)], col, sides=10, squash=0.72))
    # Oreilles rondes qui dépassent.
    for s in (-1, 1):
        parts.append(ball((0.455 * s, 0.15, 2.175), (0.155, 0.085, 0.155), FUR))
        parts.append(ball((0.452 * s, 0.205, 2.165), (0.098, 0.045, 0.100), "e08a7a"))
    # Museau : deux joues, un menton, et un petit sourire tranquille.
    def cheek(s, a, e, puff=1.0):
        """Point de la joue : a tourne vers l'extérieur, e monte."""
        return Vector((0.125 * s + 0.175 * puff * math.sin(a) * math.cos(e) * s, 0.455 + 0.135 * puff * math.cos(a) * math.cos(e), 1.675 + 0.120 * puff * math.sin(e)))
    # Le menton descend quand il parle, et découvre la gueule.
    chin = [ball((0, 0.430, 1.562), (0.150, 0.118, 0.080), MUZZLE)]
    parts.append(ball((0, 0.430, 1.600), (0.112, 0.105, 0.050), "4a1424"))
    parts.append(ball((0, 0.455, 1.578), (0.060, 0.085, 0.022), "d4614f"))
    for s in (-1, 1):
        parts.append(ball((0.125 * s, 0.455, 1.675), (0.175, 0.135, 0.120), MUZZLE, u=26, v=18))
        # La lèvre : un trait net sous la joue, qui remonte au coin.
        lip = [cheek(s, a, e, 1.015) for a, e in [(-0.80 + 2.25 * i / 14, -0.62 - 0.30 * math.sin(math.pi * i / 14) + 0.62 * (i / 14) ** 3) for i in range(15)]]
        parts.append(tube(lip, [0.013] * 13 + [0.012, 0.005], BLACK, sides=7))
        for a, e in ((0.05, 0.12), (0.42, -0.10), (0.02, -0.32)):
            parts.append(patch(lambda u, v: cheek(s, a + 0.085 * v * math.cos(math.tau * u), e + 0.12 * v * math.sin(math.tau * u), 1.02), FUR2, 12, 2))
    parts.append(patch(lambda u, v: head.front((u - 0.5) * (0.13 + 0.06 * (1 - v)), 1.72 + 0.26 * v, 0.030 * (1 - v) + 0.006), FUR2, 6, 8))
    parts.append(ball((0, 0.570, 1.760), (0.092, 0.062, 0.056), "57303a", bend=lambda p: Vector((p.x * (1 + 0.45 * p.z), p.y, p.z))))
    parts.append(ball((-0.030, 0.618, 1.787), (0.022, 0.010, 0.009), "b07a86", u=10, v=6))
    parts.append(tube([(0, 0.605, 1.722), (0, 0.560, 1.690), (0, 0.532, 1.628)], 0.012, BLACK, sides=6))
    # Yeux en relief, paupières à mi-hauteur et sourcils hauts : tranquille, pas méchant.
    lids = []
    for s, name in ((1, "PaupiereD"), (-1, "PaupiereG")):
        middle, lid = head.front(0.200 * s, 1.88, -0.045), []
        globe(parts, lid, middle, (0.16 * s, 1, 0.02), s, 0.116, FUR, FUR2, WHITE, "b8762a", (0.03, 0.34), 0.90, 0.48)
        lids.append(group(name, lid, middle))
        parts.append(tube([head.front(x * s, z, 0.018) for x, z in ((0.105, 2.052), (0.175, 2.078), (0.255, 2.066), (0.325, 2.015))], [0.014, 0.030, 0.028, 0.010], MANE, sides=9))
    # Oreillette : le bouton est dans l'oreille, le fil en tire-bouchon descend devant la crinière jusqu'au col.
    plug = Vector((-0.440, 0.262, 2.120))
    parts.append(ball(plug, (0.040, 0.032, 0.046), "2a2438"))
    parts.append(ball(plug + Vector((0, 0.028, 0.004)), (0.022, 0.012, 0.024), "f2efe6"))
    wire = curve(plug + Vector((-0.01, 0.0, -0.03)), (-0.74, 0.20, 1.76), (-0.33, 0.25, 1.335), 91)
    coil = []
    for i, p in enumerate(wire):
        k = min(1.0, i / 8, (90 - i) / 6)
        coil.append(p + (Vector((1, 0, 0)) * math.cos(i * 1.15) + Vector((0, 1, 0)) * math.sin(i * 1.15)) * 0.019 * k)
    parts.append(tube(coil, 0.0095, "f2efe6", sides=5))
    face = group("Tete", parts, (0, 0, 1.40))
    for one in lids + [group("Machoire", chin, (0, 0.43, 1.562))]:
        hold(one, face)

    # Lunettes noires : à part, il les soulève quand il dit la vérité. Tout est posé sur la même courbe autour du visage.
    parts = []
    wear = lambda x, z, puff=0.0: Vector((x, 0.605 - 0.90 * x * x + puff, z))
    def glass(s, q, k, puff=0.0):
        """Point du verre : q fait le tour, k va du centre (0) au bord (1)."""
        c, z = math.cos(q), math.sin(q)
        c, z = math.copysign(abs(c) ** 0.72, c), math.copysign(abs(z) ** 0.72, z)
        return wear(s * (0.196 + 0.136 * k * c * (1 + 0.10 * z)), 1.880 + 0.098 * k * z - 0.012 * k * c, 0.016 * (1 - k * k) + puff)
    for s in (-1, 1):
        parts.append(patch(lambda u, v: glass(s, math.tau * u, v), "221c34", 32, 6))
        parts.append(patch(lambda u, v: glass(s, math.tau * u, v, -0.012), BLACK, 32, 4))
        parts.append(tube([glass(s, math.tau * i / 32, 1.0) for i in range(33)], 0.019, BLACK, sides=8))
        # Deux reflets en biais, toujours du même côté.
        for x, wide, long in ((-0.045, 0.017, 0.060), (0.005, 0.007, 0.050)):
            parts.append(patch(lambda u, v: wear(0.196 * s + x + (u - 0.5) * 2 * wide + (v - 0.5) * long * 1.1, 1.886 + (v - 0.5) * 2 * long, 0.021), "9a94c4", 2, 6))
        # Branche : elle longe la tempe et disparaît dans la crinière, sous l'oreille.
        parts.append(ball(wear(0.336 * s, 1.915, -0.004), (0.022, 0.022, 0.026), GOLD, u=12, v=8))
        parts.append(tube([wear(0.336 * s, 1.915, -0.010)] + [head.round(a * s, 1.915 + 0.03 * (a - 0.8), 0.020) for a in (0.92, 1.10, 1.30, 1.50, 1.70)], [0.018, 0.018, 0.018, 0.018, 0.016, 0.014], BLACK, sides=8))
    parts.append(tube([wear(-0.068, 1.915), wear(-0.035, 1.938, 0.004), wear(0.035, 1.938, 0.004), wear(0.068, 1.915)], 0.015, GOLD, sides=8))
    hold(group("Lunettes", parts, (0, 0.40, 1.93)), face)
    # Un videur dépasse tout le monde, oreilles de lapin comprises.
    for o in bpy.data.objects:
        o.data.transform(Matrix.Scale(1.32, 4))
        o.location *= 1.32
    export("lionel.glb")


# --- Le Don ------------------------------------------------------------------------

def don():
    reset()
    SCALE, SCALE2, SPOT, BELLY, VEST, TAIL, RAY, FURRY = "8aa65a", "5f7d49", "d3dc8c", "f6ecc0", "c98a2e", "e8743a", "b8493f", "e9ebf4"
    trunk = Skin((0, 0, 0.86), (0.46, 0.42, 0.50), 0.16)
    parts = []
    # Petites jambes, guêtres blanches et souliers vernis.
    for s, name in ((1, "JambeD"), (-1, "JambeG")):
        leg = [tube([(0.17 * s, 0, 0.60), (0.175 * s, 0, 0.14)], [0.130, 0.105], "332447", sides=12)]
        shoe(leg, s, 0.18, BLACK, "332447")
        leg.append(lathe([(0.118, 0.24), (0.128, 0.19), (0.150, 0.115)], (0.18 * s, 0.015, 0), WHITE, n=14))
        # Dessus de guêtre : il épouse le soulier un rien plus large, donc ne le traverse pas.
        def spat(u, v):
            q, e = math.tau * u, v * (1.20 - 0.22 * math.cos(math.tau * u))
            return Vector((0.18 * s + 0.146 * math.sin(e) * math.sin(q), 0.055 + 0.216 * math.sin(e) * math.cos(q), 0.095 + 0.126 * math.cos(e)))
        leg.append(patch(spat, WHITE, 28, 8))
        leg.append(ball((0.31 * s, 0.03, 0.17), (0.014, 0.018, 0.018), GOLD))
        group(name, leg, (0.17 * s, 0, 0.55))
    # Bedaine sous un gilet doré, puis le grand manteau violet ouvert.
    parts.append(trunk.ball(VEST))
    parts.append(patch(lambda u, v: trunk.round((u - 0.5) * 2 * (0.02 + 0.50 * v), 1.00 + 0.34 * v, 0.012), WHITE, 10, 8))
    for s in (-1, 1):
        for z in (0.60, 0.87, 0.98):
            parts.append(ball(trunk.front(0.135 * s, z, 0.012), (0.022, 0.016, 0.022), "7d4c14"))
        # Gousset, et la chaîne de montre qui en sort pour rejoindre la boutonnière du milieu.
        slot = [trunk.front((0.125 + 0.10 * i / 5) * s, 0.755 + 0.018 * i / 5, 0.014) for i in range(6)]
        parts.append(tube(slot, 0.015, "9c661c", sides=6))
        chain(parts, [trunk.front((0.172 * (1 - t)) * s, 0.765 - 0.045 * t - 0.075 * math.sin(math.pi * t), 0.024) for t in [i / 14 for i in range(15)]], GOLD)
    # La montre dépasse du gousset ; au milieu, une barrette et un petit poisson en breloque.
    watch = trunk.front(-0.178, 0.782, 0.020)
    face = Vector((-0.36, 1, 0.0)).normalized()
    parts.append(ball(watch, (0.043, 0.043, 0.016), GOLD, turn=face.to_track_quat("Z", "Y").to_matrix()))
    parts.append(ball(watch + face * 0.008, (0.032, 0.032, 0.012), WHITE, turn=face.to_track_quat("Z", "Y").to_matrix()))
    for x, z in ((0.0, 0.021), (0.015, 0.006)):
        parts.append(tube([watch + face * 0.020, watch + face * 0.020 + Vector((x, 0.36 * x, z))], 0.0045, BLACK, sides=5))
    mid = trunk.front(0, 0.72, 0.026)
    parts.append(tube([mid + Vector((-0.034, 0, 0)), mid + Vector((0.034, 0, 0))], 0.013, GOLD, sides=8))
    parts.append(tube([mid, trunk.front(0, 0.665, 0.026)], 0.008, GOLD, sides=5))
    parts.append(ball(trunk.front(0, 0.640, 0.028), (0.020, 0.014, 0.032), GOLD))
    parts.append(fin([(0, 0.012), (0.026, -0.026), (0, -0.016), (-0.026, -0.026)], trunk.front(0, 0.604, 0.028), GOLD, thick=0.010))
    # Cravate de soie rayée d'or, nœud serré entre deux pointes de col, épingle en forme de poisson.
    tie = lambda v: 0.036 + 0.044 * min(1.0, v / 0.78) if v < 0.80 else 0.080 * (1 - v) / 0.20
    silk = lambda x, v: trunk.front(x * tie(v), 1.215 - 0.415 * v, 0.036 + 0.012 * (1 - x * x))
    parts.append(patch(lambda u, v: silk(u * 2 - 1, v), "c2333a", 8, 30))
    for v in (0.16, 0.36, 0.56, 0.76):
        parts.append(patch(lambda u, w: silk(u * 2 - 1, v - 0.05 + 0.10 * u + 0.040 * w) + Vector((0, 0.004, 0)), "f0b83a", 8, 1))
    parts.append(ball((0, 0.13, 1.30), (0.20, 0.19, 0.09), WHITE))
    knot = trunk.front(0, 1.225, 0.050)
    parts.append(ball(knot, (0.056, 0.036, 0.046), "a3262f", bend=lambda p: Vector((p.x * (1 + 0.30 * p.z), p.y, p.z))))
    for s in (-1, 1):
        parts.append(fin([(0.012 * s, 0.050), (0.120 * s, 0.075), (0.128 * s, -0.030), (0.052 * s, -0.012)], trunk.front(0, 1.255, 0.046), WHITE, turn_z(-0.35 * s), 0.010))
    pin = silk(0, 0.46) + Vector((0, 0.012, 0))
    parts.append(ball(pin, (0.040, 0.013, 0.018), GOLD))
    parts.append(fin([(0, 0), (0.030, 0.022), (0.030, -0.022)], pin + Vector((0.032, 0, 0)), GOLD, thick=0.008))
    # Fond de pantalon : ce qu'on voit entre les deux pans, derrière.
    parts.append(patch(lambda u, v: trunk.round(math.pi + (u - 0.5) * 2.6, 0.365 + 0.575 * v, 0.014), "332447", 16, 10))
    # Manteau en queue-de-pie : deux pans qui s'écartent autour de la queue.
    edge = lambda v: 0.50 + 0.16 * (1 - v) ** 2
    split = lambda z: 0.60 * math.sqrt(max(0.0, min(1.0, (0.90 - z) / 0.40)))
    def coat(s, u, v, puff=0.0):
        foot = 0.40 - 0.13 * u * u
        z = foot + (1.34 - foot) * v
        a = edge(v) + (math.pi - split(z) - edge(v)) * u
        return Vector((0, 0, z)) + trunk.round(a * s, max(z, 0.60), 0.045 + 0.085 * (1 - v) ** 2.5 + 0.045 * u * (1 - v) ** 2 + puff) * Vector((1, 1, 0))
    for s in (-1, 1):
        parts.append(patch(lambda u, v: coat(s, u, v), VIOLET, 22, 34))
        # Fines rayures, bords gansés et boutons d'or.
        for k in range(1, 5):
            line = []
            for v in [1 - i / 24 for i in range(25)]:
                u = k / 6
                for _ in range(6):
                    z = coat(s, u, v).z
                    u = (0.50 + 2.64 * k / 6 - edge(v)) / (math.pi - edge(v) - split(z))
                line.append(coat(s, u, v, 0.003))
            parts.append(tube(line, 0.006, VIOLET3, sides=4))
        hem = [coat(s, 0, 1 - v / 16) for v in range(17)] + [coat(s, u / 16, 0) for u in range(1, 17)] + [coat(s, 1, v / 30) for v in range(1, 20)]
        parts.append(tube(hem, 0.018, VIOLET2, sides=6))
        for v in (0.16, 0.30, 0.44):
            parts.append(ball(coat(s, 0.075, v, 0.010), (0.032, 0.032, 0.032), GOLD))
        parts.append(ball(trunk.round(math.pi - 0.30 * s, 0.97, 0.055), (0.034, 0.030, 0.034), GOLD))
    parts.append(tube([trunk.round(math.pi + 0.30 * (i / 4 - 1), 0.97, 0.052) for i in range(9)], [0.030] * 9, VIOLET2, sides=8, squash=0.5))
    # Col d'hermine : un bourrelet et deux rangs de mèches pointues, d'un blanc froid qui se détache de la mâchoire.
    around = lambda a, q, z: Vector((q * math.sin(a), q * 0.92 * math.cos(a) - 0.01, z))
    parts.append(tube([around(0.56 + (math.tau - 1.12) * i / 30, 0.345, 1.325) for i in range(31)], 0.088, FURRY, sides=10))
    for row, (count, reach, drop, wide) in enumerate(((19, 0.475, 0.125, 0.082), (18, 0.445, 0.065, 0.074))):
        for k in range(count):
            a = 0.54 + (math.tau - 1.08) * (k + 0.5 * row) / (count - 1 + row)
            top = 1.335 + 0.045 * row
            lean = 0.05 * math.sin(k * 2.7)
            lock = curve(around(a, 0.31, top), around(a, reach + 0.05, top + 0.02), around(a + lean, reach, top - drop), 6)
            parts.append(tube(lock, [wide * q for q in (0.75, 1.0, 1.0, 0.80, 0.45, 0.04)], FURRY, sides=9))
            if row == 0 and k % 3 == 1:
                parts.append(tube([lock[3] + around(a, wide * 0.80, 0), lock[5] + around(a, 0.008, -0.004)], [0.020, 0.004], BLACK, sides=6))
    group("Corps", parts)

    # Queue de brochet, qui sort du manteau.
    tail = [tube([(0, -0.30, 0.52), (0, -0.44, 0.49), (0, -0.58, 0.52), (0, -0.70, 0.60)], [0.150, 0.130, 0.108, 0.088], SCALE, sides=16)]
    rays = [(0.00, 0.075, 0.33, 0.52), (0.02, 0.045, 0.34, 0.30), (0.03, 0.015, 0.25, 0.10), (0.03, -0.015, 0.23, -0.08), (0.02, -0.045, 0.28, -0.16), (0.00, -0.070, 0.20, -0.24)]
    sail(tail, (0, -0.66, 0.585), turn_z(-math.pi / 2), rays, TAIL, RAY, 0.030)
    group("Queue", tail, (0, -0.30, 0.52))

    # Bras articulés, deux poings : tout ce qu'il tient (canne, plume, chapeau, livre) passe dans l'anneau des doigts,
    # à GRIP devant le poignet, le long du pouce (+Z).
    RUBY, JADE, SKY = "d8344a", "3fbf86", "6fc3f0"
    UPPER, FORE, GRIP = 0.34, 0.34, 0.19
    def digit(line, r):
        return tube(line, [r * q for q in ([0.95] + [1.0] * (len(line) - 3) + [0.88, 0.40])], SCALE, sides=10)
    for s, side, bend, wrist, gems in ((1, "D", (0.66, 0.02, 0.98), (0.62, 0.28, 0.80), (RUBY, SKY, None)), (-1, "G", (-0.68, 0.02, 0.98), (-0.62, 0.22, 0.72), (JADE, None, RUBY))):
        shoulder = (0.38 * s, 0, 1.17)
        segment("Bras" + side, [tube([(0, 0, 0), (0, UPPER * 0.5, 0), (0, UPPER, 0)], [0.130, 0.138, 0.132], VIOLET, sides=14), ball((0, 0, 0), (0.132, 0.132, 0.132), VIOLET), ball((0, UPPER, 0), (0.133, 0.133, 0.133), VIOLET)], shoulder, bend)
        segment("AvantBras" + side, [tube([(0, 0, 0), (0, FORE, 0)], [0.130, 0.132], VIOLET, sides=14), tube([(0, FORE - 0.065, 0), (0, FORE - 0.005, 0)], 0.146, FURRY, sides=14),
            tube([(0, FORE - 0.02, 0), (0, FORE + 0.025, 0)], 0.092, WHITE, sides=14)], bend, wrist)
        grip = Vector((0, GRIP, 0))
        around = lambda deg, h, q=0.056: grip + Vector((s * math.sin(math.radians(deg)), -math.cos(math.radians(deg)), 0)) * q + Vector((0, 0, h))
        fist = [tube([(0, -0.01, 0), (0, 0.08, 0)], 0.066, SCALE, sides=12), ball(grip + Vector((0, -0.066, 0.008)), (0.078, 0.062, 0.094), SCALE)]
        for h, gem in zip((0.056, 0.0, -0.056), gems):
            joint = [around(25 + 225 * i / 10, h) for i in range(11)]
            fist.append(digit(joint, 0.031))
            if gem:
                ring(fist, joint[4], joint[5] - joint[3], 0.031, joint[4] - around(0, h, 0), gem)
        fist.append(digit([around(-20 - 125 * i / 6, 0.096 + 0.012 * math.sin(math.pi * i / 6)) for i in range(7)], 0.032))
        segment("Main" + side, fist, wrist, Vector(wrist) + Vector((0, 1, 0)))
    # La canne, à part : son pivot est là où il la tient.
    foot, top = Vector((0, 0, -0.785)), Vector((0, 0, 0.215))
    cane = [tube([foot, top], [0.022, 0.027], BLACK, sides=12), tube([foot, foot + Vector((0, 0, 0.075))], [0.030, 0.034], GOLD, sides=12), tube([top - Vector((0, 0, 0.045)), top - Vector((0, 0, 0.010))], 0.038, GOLD, sides=12)]
    # Pommeau : un hameçon en or.
    swing = Vector((0.0, 1.0, 0))
    hook = [top + swing * (0.105 * (1 - math.cos(q))) + Vector((0, 0, 0.06 + 0.105 * math.sin(q))) for q in [math.pi * 1.25 * i / 14 for i in range(15)]]
    cane.append(tube([top - Vector((0, 0, 0.02))] + hook, [0.032] * 13 + [0.028, 0.020, 0.010], GOLD, sides=10))
    cane.append(tube([hook[-1], hook[-1] + swing * 0.055 + Vector((0, 0, 0.035))], [0.022, 0.002], GOLD, sides=8))
    group("Canne", cane).location = (0.62, 0.28 + GRIP, 0.80)
    # Le jeton du casino, qu'il lance en l'air.
    flat = turn_x(math.pi / 2)
    coin = [lathe([(0.0, -0.010), (0.066, -0.010), (0.066, 0.010), (0.0, 0.010)], (0, 0, 0), "c2333a", flat, 24)]
    for q in [math.tau * i / 6 for i in range(6)]:
        coin.append(slab((0.024, 0.016, 0.0225), flat @ Vector((0.0585 * math.sin(q), 0.0585 * math.cos(q), 0)), WHITE, turn=flat @ turn_z(-q)))
    coin.append(lathe([(0.0, -0.013), (0.036, -0.013), (0.036, 0.013), (0.0, 0.013)], (0, 0, 0), GOLD, flat, 18))
    group("Jeton", coin).location = (-0.62, 0.22 + GRIP, 0.85)

    # --- Tête : long bec de brochet, mâchoire du bas qui avance ---
    #         y      demi-largeur, dessus, dessous (hauteurs)
    upper = [(-0.44, 0.10, 1.78, 1.62), (-0.36, 0.33, 1.97, 1.42), (-0.12, 0.49, 2.11, 1.33), (0.12, 0.50, 2.10, 1.36), (0.32, 0.43, 1.96, 1.50),
             (0.48, 0.335, 1.790, 1.565), (0.62, 0.290, 1.715, 1.580), (0.74, 0.262, 1.685, 1.588), (0.82, 0.180, 1.665, 1.594), (0.86, 0.030, 1.640, 1.604)]
    lower = [(0.02, 0.36, 1.50, 1.34), (0.22, 0.42, 1.52, 1.315), (0.40, 0.375, 1.535, 1.350), (0.60, 0.322, 1.548, 1.395), (0.78, 0.292, 1.555, 1.425), (0.88, 0.190, 1.560, 1.460), (0.92, 0.030, 1.550, 1.485)]
    def shell(keys, y, a, puff=0.0):
        """Point du bec : a = 0 sur le dessus, tourne vers +X."""
        w, top, low = blend(keys, y)
        mid, high = (top + low) / 2, (top - low) / 2
        return Vector((math.sin(a) * (w + puff), y, mid + math.cos(a) * (high + puff)))
    rings = lambda keys, n=26, sides=28: [[shell(keys, keys[0][0] + (keys[-1][0] - keys[0][0]) * i / n, math.tau * k / sides) for k in range(sides)] for i in range(n + 1)]
    parts, jaw, lids = [loft(rings(upper, 34), SCALE)], [loft(rings(lower, 22), BELLY)], []
    # L'intérieur de la gueule, qu'on découvre quand il rit.
    parts.append(patch(lambda u, v: shell(upper, 0.16 + 0.66 * v, math.pi + (u - 0.5) * 2.5, 0.004), "7a2238", 12, 14))
    jaw.append(patch(lambda u, v: shell(lower, 0.14 + 0.70 * v, (u - 0.5) * 2.5, 0.004), "7a2238", 12, 14))
    # Dos plus sombre, joues claires et taches pâles.
    parts.append(patch(lambda u, v: shell(upper, -0.38 + 1.18 * v, (u - 0.5) * 2 * (0.60 - 0.20 * v), 0.006), SCALE2, 14, 30))
    for s in (-1, 1):
        parts.append(patch(lambda u, v: shell(upper, -0.26 + 0.66 * v, s * (1.95 + 0.95 * u), 0.008), BELLY, 10, 14))
        for y, a, r in ((-0.20, 0.80, 0.034), (-0.21, 1.25, 0.028), (0.02, 1.32, 0.030), (0.10, 1.62, 0.034), (0.03, 1.90, 0.026), (0.52, 1.02, 0.024), (0.62, 1.22, 0.017)):
            parts.append(patch(lambda u, v: shell(upper, y + 1.35 * r * v * math.cos(math.tau * u), (a + r * 2.4 * v * math.sin(math.tau * u)) * s, 0.009), SPOT, 14, 3))
        # Ouïe : un grand arc.
        parts.append(tube([shell(upper, -0.17 + 0.10 * math.sin(math.pi * i / 10), s * (0.85 + 1.35 * i / 10), 0.008) for i in range(11)], 0.014, SCALE2, sides=6))
        parts.append(ball(shell(upper, 0.79, 0.42 * s, -0.004), (0.020, 0.028, 0.012), BLACK, u=10, v=8))
        lid, middle = [], Vector((0.272 * s, 0.275, 1.925))
        globe(parts, lid, middle, (0.20 * s, 1, 0.10), s, 0.160, SCALE, SCALE2, "ffe58a", "f0a52e")
        lids.append(group("PaupiereD" if s > 0 else "PaupiereG", lid, middle))
        # Nageoires de joue, en éventail : de face, on voit tout de suite un poisson.
        rays = [(0.0, 0.10, 0.22, 0.31), (0.02, 0.055, 0.37, 0.25), (0.03, 0.0, 0.44, 0.07), (0.02, -0.055, 0.39, -0.11), (0.0, -0.10, 0.23, -0.20)]
        sail(parts, shell(upper, -0.06, 1.62 * s, -0.03), turn_z(-0.42 * s), [(a * s, b, x * s, z) for a, b, x, z in rays], TAIL, RAY, 0.026)
    # Crête dorsale derrière le chapeau.
    rays = [(0.02, 0.14, 0.20, 0.27), (0.05, 0.06, 0.30, 0.13), (0.05, -0.04, 0.31, -0.04), (0.02, -0.14, 0.22, -0.20)]
    sail(parts, (0, -0.36, 1.72), turn_z(-math.pi / 2), rays, TAIL, RAY, 0.026)
    # --- Gueule : deux lèvres qui font le tour du bec, le noir entre les deux, les dents plantées dans les lèvres ---
    #        t (0 = coin, 1 = bout du bec), hauteur
    UP = [(0.0, 1.672), (0.16, 1.650), (0.36, 1.626), (0.60, 1.624), (1.0, 1.622)]
    LOW = [(0.0, 1.668), (0.16, 1.578), (0.36, 1.526), (0.60, 1.512), (1.0, 1.510)]
    BITE = 0.60
    def half(y, z):
        """Demi-largeur du bec à cette hauteur, tous morceaux confondus."""
        out = 0.0
        for keys in (upper, lower):
            w, top, low = blend(keys, y)
            k = (z - (top + low) / 2) / ((top - low) / 2)
            out = max(out, w * math.sqrt(max(0.0, 1 - k * k)))
        return out
    def lip(s, t, v, puff=0.0):
        """Point de la gueule : v = 0 sur la lèvre du bas, 1 sur celle du haut."""
        def raw(t):
            t = max(0.0, min(1.0, t))
            # À gauche, les lèvres gonflent autour du cigare et se pincent de chaque côté.
            chew = math.exp(-((t - BITE) / 0.09) ** 2) if s < 0 else 0.0
            pinch = math.exp(-((t - BITE - 0.17) / 0.07) ** 2) + math.exp(-((t - BITE + 0.17) / 0.07) ** 2) if s < 0 else 0.0
            ends = []
            for keys, reach, way in ((LOW, 0.92, -1), (UP, 0.86, 1)):
                y, z = 0.27 + (reach - 0.27) * math.sin(t * math.pi / 2), blend(keys, t)[0]
                ends.append(Vector((half(y, z), y, z + way * (0.018 * chew - 0.024 * pinch))))
            p = ends[0].lerp(ends[1], v)
            return Vector((max(p.x, half(p.y, p.z)) * s, p.y, p.z)), chew
        (p, chew), (a, _), (b, _) = raw(t), raw(t - 0.02), raw(t + 0.02)
        n = Vector((b.y - a.y, a.x - b.x, 0)).normalized() * s
        return p + n * (puff + 0.016 * chew), n
    walk = [(1 if i > 24 else -1, 1 - abs(i / 24 - 1)) for i in range(49)]
    # Le noir entre les lèvres closes : le jeu le cache dès que la mâchoire s'ouvre.
    shut = group("Fond", [patch(lambda u, v: lip(*walk[round(u * 48)], v, 0.004 + 0.055 * walk[round(u * 48)][1] ** 6 * math.sin(math.pi * v))[0], "2a1220", 48, 4)], (0, 0, 1.36))
    # La langue, posée dans le fond.
    jaw.append(patch(lambda u, v: lip(1 if u > 0.5 else -1, 1 - 0.42 * abs(2 * u - 1), v * 0.46 * math.sqrt(max(0.0, 1 - (2 * u - 1) ** 2)), 0.014 + 0.055 * (1 - 0.42 * abs(2 * u - 1)) ** 6 * math.sin(math.pi * v * 0.46))[0], "c4566a", 24, 4))
    thick = lambda t, r: r * min(1.0, 0.75 + 2.5 * t)
    parts.append(tube([lip(s, t, 1, 0.006)[0] for s, t in walk], [thick(t, 0.019) for s, t in walk], SCALE2, sides=8))
    jaw.append(tube([lip(s, t, 0, 0.006)[0] for s, t in walk], [thick(t, 0.021) for s, t in walk], "d8c688", sides=8))
    for s in (-1, 1):
        # Dents régulières le long du bec : celles du bas tombent entre celles du haut, et deux crocs dépassent.
        far = [0.0]
        for i in range(60):
            far.append(far[-1] + (lip(s, (i + 1) / 60, 0.5)[0] - lip(s, i / 60, 0.5)[0]).length)
        for k in range(3, 18):
            t = next(i for i, x in enumerate(far) if x >= far[-1] * k / 18) / 60
            up, fang = k % 2, k == 14
            root, n = lip(s, t, up, 0.022 if fang else 0.008)
            if s < 0 and abs(t - BITE) < 0.085:
                continue
            h, r = (0.140, 0.032) if fang else (0.082, 0.028) if up else (0.062, 0.024)
            fall = Vector((0, 0, (-h if up else h) * min(1.0, 0.45 + 1.3 * t)))
            # Le fond noir se bombe au bout du bec : les dents avancent d'autant.
            swell = n * (0.012 + 0.050 * t ** 6)
            (parts if up else jaw).append(tube([root + n * 0.006, root + fall * 0.5 + swell, root + fall + swell * 1.15], [r, r * 0.66, 0.002], WHITE, sides=9))
        # Pli du sourire au coin de la gueule.
        parts.append(tube([Vector((half(y, z) * s + 0.006 * s, y, z)) for y, z in ((0.285, 1.725), (0.262, 1.700), (0.256, 1.665), (0.268, 1.632))], [0.004, 0.012, 0.012, 0.004], BLACK, sides=6))
    # Cigare bien calé entre les lèvres ; la braise, à part, rougeoie quand il tire dessus.
    weed = []
    a, n = lip(-1, BITE, 0.5)
    way = (n * 1.05 + Vector((0, 0.30, 0.17))).normalized()
    at = lambda q: a + way * q
    weed.append(tube([at(-0.10), at(0.03), at(0.20), at(0.42)], [0.044, 0.050, 0.055, 0.050], "7a4a2b", sides=14))
    weed.append(tube([at(0.105), at(0.165)], 0.059, GOLD, sides=14))
    weed.append(tube([at(0.122), at(0.148)], 0.062, "b8493f", sides=14))
    weed.append(tube([at(q) for q in (0.445, 0.458, 0.466, 0.480, 0.488, 0.502, 0.514)], [0.049, 0.051, 0.044, 0.049, 0.040, 0.041, 0.020], "a9a29e", sides=11, flat=True))
    ember = group("Braise", [tube([at(0.42), at(0.445)], [0.0525, 0.0505], "ff7a2a", sides=14)], at(0.445))
    weed = group("Cigare", weed, a)
    hold(ember, weed)
    # Monocle : un verre à peine bleuté devant l'œil, deux petits éclats, et sa chaîne qui file dans la fourrure.
    # Le verre est une bulle centrée sur l'œil : il l'épouse sans pouvoir le toucher, et le cercle repose sur la joue.
    out, eyeball = Vector((0.27, 1, 0.26)).normalized(), Vector((0.272, 0.275, 1.925))
    flat = out.to_track_quat("Z", "Y").to_matrix()
    c = eyeball + out * 0.112
    circle = lambda r, lift: [c + flat @ Vector((r * math.cos(q), r * math.sin(q), lift)) for q in [math.tau * i / 36 for i in range(37)]]
    parts.append(tube(circle(0.162, 0), 0.016, GOLD, sides=10))
    parts.append(tube(circle(0.156, 0.012), 0.007, "ffeaa0", sides=6))
    parts.append(cap(eyeball, 0.196, out, 0.95, "9fd6ff20"))
    for turn, long, wide in ((0.45, 0.30, 0.085), (0.22, 0.24, 0.045)):
        def glint(u, v):
            q = 2.25 + (v - 0.5) * 2 * long * 1.6
            k = turn + (u - 0.5) * 2 * wide * math.sin(math.pi * v)
            return eyeball + flat @ Vector((math.sin(k) * math.cos(q), math.sin(k) * math.sin(q), math.cos(k))) * 0.199
        parts.append(patch(glint, "ffffffe0", 3, 10))
    low = c + flat @ Vector((-0.130, -0.104, 0))
    out2 = flat @ Vector((-0.78, -0.62, 0))
    parts.append(tube([low + out2 * 0.022 + (out2 * math.cos(q) + out * math.sin(q)) * 0.020 for q in [math.tau * i / 10 for i in range(11)]], 0.007, GOLD, sides=5))
    chain(parts, curve(low + out2 * 0.040, (0.60, 0.46, 1.50), (0.42, 0.30, 1.36), 14), GOLD, 0.011)
    # Agrafée au col par un petit poisson d'or.
    clip = Vector((0.425, 0.315, 1.345))
    turn = turn_z(-0.80)
    parts.append(ball(clip, (0.042, 0.018, 0.024), GOLD, turn=turn))
    parts.append(fin([(0, 0), (0.036, 0.028), (0.036, -0.028)], clip + turn @ Vector((0.034, 0, 0)), GOLD, turn, 0.010))
    face = group("Tete", parts, (0, 0, 1.36))
    for one in lids + [shut, weed, group("Machoire", jaw, (0, 0.12, 1.62))]:
        hold(one, face)

    # Haut-de-forme violet, sa signature : il dépasse de tous ses cachettes.
    tilt = turn_y(0.16) @ turn_x(0.20)
    at = Vector((0.05, -0.13, 2.075))
    parts = [lathe([(0.0, 0.62), (0.30, 0.62), (0.345, 0.60), (0.335, 0.52), (0.285, 0.30), (0.275, 0.10), (0.285, 0.0)], at, VIOLET, tilt, 30)]
    parts.append(lathe([(0.27, 0.03), (0.38, 0.015), (0.455, 0.050), (0.470, 0.070), (0.450, 0.025), (0.38, -0.020), (0.27, -0.01)], at, VIOLET, tilt, 30, (1.0, 0.94)))
    parts.append(lathe([(0.288, 0.02), (0.304, 0.04), (0.304, 0.150), (0.284, 0.168)], at, GOLD, tilt, 30))
    felt = lambda z: 0.004 + (0.275 + 0.05 * (z - 0.10) if z < 0.30 else 0.285 + 0.227 * (z - 0.30))
    parts.append(patch(lambda u, v: at + tilt @ Vector((felt(0.22 + 0.30 * v) * math.sin(-0.95 + 0.20 * u), felt(0.22 + 0.30 * v) * math.cos(-0.95 + 0.20 * u), 0.22 + 0.30 * v)), VIOLET3, 3, 4))
    # Un as de pique et un jeton glissés dans le ruban.
    card = tilt @ turn_z(-0.62) @ turn_x(-0.05) @ turn_y(0.16)
    spot = at + tilt @ Vector((0.1655, 0.2325, 0.205))
    parts.append(slab((0.135, 0.012, 0.19), spot, WHITE, turn=card))
    pip = lambda x, z: spot + card @ Vector((x, 0.007, z + 0.012))
    for s in (-1, 1):
        parts.append(ball(pip(0.019 * s, -0.008), (0.022, 0.005, 0.022), BLACK, turn=card, u=14, v=8))
    parts.append(fin([(0, 0.055), (0.036, 0.002), (0, -0.010), (-0.036, 0.002)], pip(0, 0), BLACK, card, 0.005))
    parts.append(fin([(0, 0.0), (0.017, -0.048), (-0.017, -0.048)], pip(0, 0), BLACK, card, 0.005))
    hold(group("Chapeau", parts, at), face)
    export("don_magouille.glb")


# --- La voiture --------------------------------------------------------------------

def carve(o, cuts, gone):
    """Coupe net selon ces plans (axe, valeur), puis retire les faces dont le centre convient."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    for axis, value in cuts:
        way = Vector([1.0 if i == axis else 0.0 for i in range(3)])
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=way * value, plane_no=way)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if gone(f.calc_center_median())], context="FACES")
    bm.to_mesh(o.data)
    bm.free()


def car():
    reset()
    PAINT, WING, SHINE, CHROME, CHROME2, GLASS, GLARE, TYRE, LEATHER = "2d2938", "1c1924", "565070", "dfe3ea", "9aa0b2", "39425f8c", "8fa0c8", "17151c", "7a4a2f"
    R, FRONT, REAR, TRACK = 0.44, 1.42, -1.36, 0.80
    def rounded(w, h, k, e):
        """Point d'un carré arrondi (demi-côtés w, h)."""
        c, s = math.cos(k), math.sin(k)
        return math.copysign(abs(c) ** (2 / e), c) * w, math.copysign(abs(s) ** (2 / e), s) * h
    parts = []
    # La portière avant droite s'ouvre (scripts/epilogue.gd) : ses pièces vont à part, sur leurs gonds.
    BACK, HINGE, SILL, LINTEL = -0.39, 0.34, 0.50, 1.67
    door = []
    # Caisse, du coffre arrondi à la calandre.
    keys = [(-2.12, 0.36, 0.62, 0.42), (-1.98, 0.52, 0.86, 0.36), (-1.70, 0.62, 1.10, 0.34), (-1.15, 0.68, 1.16, 0.34), (0.30, 0.68, 1.16, 0.34), (0.62, 0.62, 1.15, 0.34), (1.30, 0.47, 1.10, 0.36), (1.86, 0.37, 1.05, 0.40), (1.93, 0.34, 1.02, 0.43)]
    def hull(y, k, puff=0.0):
        w, top, low = blend(keys, y)
        x, z = rounded(w + puff, (top - low) / 2 + puff, k, 3.4)
        return Vector((x, y, (top + low) / 2 + z))
    ys = [-2.12 + 4.05 * i / 44 for i in range(45)]
    parts.append(loft([[hull(y, math.tau * k / 36) for k in range(36)] for y in ys], PAINT))
    doorway = lambda c: c.x > 0.3 and BACK < c.y < HINGE and SILL < c.z < LINTEL
    carve(parts[-1], [(1, BACK), (1, HINGE), (1, -1.05), (1, 0.42), (2, SILL), (2, 1.07)], lambda c: doorway(c) or (-1.05 < c.y < 0.42 and c.z > 1.07))
    # Habitacle : des tranches horizontales, plus étroites vers le toit.
    #           z     demi-largeur, arrière, avant
    cabin = [(1.05, 0.665, -1.48, 0.62), (1.22, 0.655, -1.42, 0.56), (1.60, 0.600, -1.24, 0.36), (1.74, 0.550, -1.10, 0.24), (1.82, 0.42, -0.90, 0.06), (1.85, 0.20, -0.62, -0.20)]
    E = 3.6
    def slice_(z):
        return blend(cabin, z)
    def ring(z, k):
        w, back, front = slice_(z)
        x, y = rounded(w, (front - back) / 2, k, E)
        return Vector((x, (front + back) / 2 + y, z))
    zs = [1.05, 1.12, 1.22, 1.34, 1.46, 1.60, 1.67, 1.74, 1.78, 1.82, 1.85]
    parts.append(loft([[ring(z, math.tau * k / 48) for k in range(48)] for z in zs], PAINT))
    carve(parts[-1], [(1, BACK), (1, HINGE), (2, LINTEL)], lambda c: doorway(c) or c.z < 1.051)
    def side(s, y, z, puff):
        w, back, front = slice_(z)
        q = min(1.0, abs((y - (front + back) / 2) / ((front - back) / 2)))
        return Vector((s * ((w) * (1 - q ** E) ** (1 / E) + puff), y, z))
    def nose(f, x, z, puff):
        w, back, front = slice_(z)
        q = min(1.0, abs(x / w))
        return Vector((x, (front + back) / 2 + f * ((front - back) / 2 * (1 - q ** E) ** (1 / E) + puff), z))
    Z0, Z1 = 1.25, 1.62
    def pane(at, u0, u1, streaks, parts=parts):
        parts.append(patch(lambda u, v: at(u0 + (u1 - u0) * u, Z0 + (Z1 - Z0) * v, 0.010), GLASS, 14, 8))
        edge = [at(u0 + (u1 - u0) * u, Z0, 0.012) for u in [i / 10 for i in range(11)]] + [at(u1, Z0 + (Z1 - Z0) * v, 0.012) for v in [i / 5 for i in range(1, 6)]] + [at(u1 + (u0 - u1) * u, Z1, 0.012) for u in [i / 10 for i in range(1, 11)]] + [at(u0, Z1 + (Z0 - Z1) * v, 0.012) for v in [i / 5 for i in range(1, 6)]]
        parts.append(tube(edge, 0.014, CHROME, sides=5))
        for m, w in streaks:
            parts.append(patch(lambda u, v: at(u0 + (u1 - u0) * (m + w * u + 0.16 * v), Z0 + 0.03 + (Z1 - Z0 - 0.06) * v, 0.018), GLARE, 2, 6))
    for s in (-1, 1):
        leaf = door if s > 0 else parts
        pane(lambda y, z, p, s=s: side(s, y, z, p + (0.012 if s > 0 else 0)), -0.34, 0.22, ((0.30, 0.12), (0.52, 0.04)), leaf)
        pane(lambda y, z, p, s=s: side(s, y, z, p), -1.00, -0.44, ((0.42, 0.12),))
        # Portières, poignées et le filet violet de la maison.
        for y in (-0.39, 0.34):
            parts.append(tube([side(s, y, 1.22, 0.004)] + [hull(y, math.asin(min(1.0, q)) if s > 0 else math.pi - math.asin(min(1.0, q)), 0.004) for q in (0.75, 0.3, 0.0)], 0.008, BLACK, sides=4))
        for y in (-0.30, -0.50):
            p = hull(y, 0.52 if s > 0 else math.pi - 0.52, 0.032)
            (leaf if y == -0.30 else parts).append(tube([p + Vector((0, -0.06, 0)), p + Vector((0.02 * s, 0, 0.004)), p + Vector((0, 0.06, 0))], 0.016, CHROME, sides=6))
        k = 0.30 if s > 0 else math.pi - 0.30
        for y0, y1, into, out in ((-1.70, BACK, parts, 0.004), (BACK, HINGE, leaf, 0.018 if s > 0 else 0.004), (HINGE, 1.80, parts, 0.004)):
            into.append(tube([hull(y0 + (y1 - y0) * i / 10, k, out) for i in range(11)], 0.011, VIOLET3, sides=5))
        # Ouïes du capot.
        for i in range(7):
            y = 0.86 + 0.105 * i
            parts.append(tube([hull(y, (0.62 if s > 0 else math.pi - 0.62), 0.004), hull(y + 0.035, (0.12 if s > 0 else math.pi - 0.12), 0.006)], 0.013, SHINE, sides=5))
    # La portière : une tôle qui suit la caisse puis l'habitacle, son revers de velours, et le tour de l'ouverture.
    def skin(y, z, puff):
        w = 0.68 * (1 - min(1.0, abs((z - 0.75) / 0.41)) ** 3.4) ** (1 / 3.4) if z < 1.12 else 0.0
        return Vector((max(w, side(1, y, max(z, 1.05), 0).x if z > 1.0 else 0.0) + puff, y, z))
    high = [SILL + (Z0 - 0.02 - SILL) * i / 9 for i in range(10)]
    span = lambda a, b, n=8: [a + (b - a) * i / n for i in range(n + 1)]
    for puff, col in ((0.012, PAINT), (-0.022, "6b2c55")):
        door.append(patch(lambda u, v: skin(BACK + (HINGE - BACK) * u, high[round(v * 9)], puff), col, 8, 9))
        # Les montants et le haut, autour de la vitre.
        for y0, y1, z0, z1 in ((BACK, -0.335, Z0 - 0.02, LINTEL), (0.215, HINGE, Z0 - 0.02, LINTEL), (-0.335, 0.215, Z1 - 0.005, LINTEL)):
            door.append(patch(lambda u, v: skin(y0 + (y1 - y0) * u, z0 + (z1 - z0) * v, puff), PAINT, 6, 6))
    edge = [(BACK, z) for z in span(SILL, LINTEL, 14)] + [(y, LINTEL) for y in span(BACK, HINGE)[1:]] + [(HINGE, z) for z in span(LINTEL, SILL, 14)[1:]] + [(y, SILL) for y in span(HINGE, BACK)[1:]]
    door.append(tube([skin(y, z, -0.005) for y, z in edge], 0.018, PAINT, sides=6))
    parts.append(tube([skin(y, z, -0.012) for y, z in edge], 0.016, BLACK, sides=6))
    door.append(tube([skin(-0.24, 0.98, -0.045), skin(-0.05, 0.98, -0.055)], 0.014, GOLD, sides=6))
    # Dedans : plancher, banquette capitonnée, tableau de bord et volant.
    parts.append(slab((1.00, 1.62, 0.05), (0, -0.30, 0.40), "241a30"))
    for y, z, deep, tall, turn in ((-0.40, 0.45, 0.56, 0.12, None), (-0.74, 0.76, 0.14, 0.60, turn_x(0.14))):
        for i in range(5):
            parts.append(slab((0.205, deep, tall), (-0.42 + 0.21 * i, y, z), "8d2b56" if i % 2 else "a03a66", 0.035, turn))
    parts.append(slab((1.04, 0.14, 0.24), (0, 0.38, 1.00), "4a2b1e", 0.03))
    for x in (-0.36, -0.20):
        parts.append(lathe([(0.0, 0.0), (0.060, 0.0), (0.066, 0.012)], (x, 0.308, 1.03), "f3ecdc", turn_x(math.pi / 2), 14))
    wheel_at, tilt = Vector((-0.28, 0.17, 0.98)), turn_x(1.05)
    parts.append(tube([wheel_at + tilt @ Vector((0.17 * math.cos(a), 0.17 * math.sin(a), 0)) for a in [math.tau * i / 24 for i in range(25)]], 0.016, GOLD, sides=6))
    for a in (0.5, 2.6, 4.7):
        parts.append(tube([wheel_at, wheel_at + tilt @ Vector((0.17 * math.cos(a), 0.17 * math.sin(a), 0))], 0.010, CHROME, sides=5))
    parts.append(tube([wheel_at, wheel_at + Vector((0, 0.24, -0.14))], 0.020, BLACK, sides=6))
    pane(lambda x, z, p: nose(1, x, z, p), -0.44, 0.44, ((0.22, 0.10), (0.42, 0.03)))
    parts.append(tube([nose(1, 0, Z0, 0.016), nose(1, 0, Z1, 0.016)], 0.014, CHROME, sides=5))
    # Lunette arrière minuscule, rideau violet tiré.
    Z0, Z1 = 1.34, 1.58
    pane(lambda x, z, p: nose(-1, x, z, p), -0.26, 0.26, ())
    for i in range(9):
        x = -0.23 + 0.46 * i / 8
        parts.append(tube([nose(-1, x, 1.355, 0.018), nose(-1, x, 1.57, 0.018)], 0.028, VIOLET2 if i % 2 else VIOLET, sides=6, squash=0.5))
    # Reflets peints, arête du capot, charnières.
    parts.append(tube([hull(y, math.pi / 2, 0.004) for y in [0.66 + 1.22 * i / 10 for i in range(11)]], 0.014, CHROME, sides=6))
    for s in (-1, 1):
        parts.append(tube([hull(y, math.pi / 2 - 0.62 * s, 0.000) for y in [0.80 + 0.90 * i / 8 for i in range(9)]], [0.004] + [0.017] * 7 + [0.004], SHINE, sides=5))
        parts.append(tube([ring(1.785, q) for q in ([0.35 + 0.95 * i / 10 for i in range(11)] if s > 0 else [math.pi - 0.35 - 0.95 * i / 10 for i in range(11)])], [0.003] + [0.016] * 9 + [0.003], SHINE, sides=5))

    # Ailes et marchepied : une seule vague de l'avant à l'arrière.
    def arch(y0, lead, trail, n=12):
        r = R + 0.115
        return [Vector((0, y0 + r * math.cos(a), R + r * math.sin(a))) for a in [lead + (trail - lead) * i / n for i in range(n + 1)]]
    wave = arch(FRONT, 0.10, 2.35) + [Vector((0, 0.86, 0.60)), Vector((0, 0.68, 0.44)), Vector((0, 0.48, 0.365)), Vector((0, 0.10, 0.35)), Vector((0, -0.40, 0.35)), Vector((0, -0.66, 0.40)), Vector((0, -0.78, 0.54))] + arch(REAR, 0.62, 3.30)
    for s in (-1, 1):
        rows = []
        for i, p in enumerate(wave):
            along = (wave[min(i + 1, len(wave) - 1)] - wave[max(i - 1, 0)]).normalized()
            up = Vector((0, -along.z, along.y))
            if up.dot(p - Vector((0, p.y, 0.2))) < 0:
                up = -up
            end = min(i, len(wave) - 1 - i)
            w = 0.255 * (0.55 if end == 0 else 0.85 if end == 1 else 1.0)
            dome = 0.02 if 15 <= i <= 17 else 0.085
            across = [(-1, -0.02), (-0.94, 0.45), (-0.70, 0.80), (-0.35, 0.96), (0, 1.0), (0.35, 0.96), (0.70, 0.80), (0.94, 0.45), (1, -0.02), (0.90, -0.30), (0, -0.05), (-0.90, -0.30)]
            rows.append([Vector((TRACK * s + 0.02 * s + a * w, p.y, p.z)) + up * (b * dome) for a, b in across])
        parts.append(loft(rows, WING))
        for i0, i1 in ((3, 9), (22, 29)):
            hi = [sum((rows[i][k] for k in ((5, 6) if s > 0 else (2, 3))), Vector()) / 2 for i in range(i0, i1)]
            parts.append(tube(hi, [0.004] + [0.019] * (len(hi) - 2) + [0.004], SHINE, sides=5))
        # Tapis strié du marchepied.
        for i in range(5):
            x = (TRACK + 0.02 - 0.15 + 0.075 * i) * s
            parts.append(tube([(x, 0.40, 0.378), (x, -0.42, 0.378)], 0.012, CHROME2, sides=5))
    # Calandre en gueule de brochet : cadre chromé, fentes, bouchon-mascotte.
    grill = [(0.0, 1.13), (0.17, 1.10), (0.27, 0.98), (0.285, 0.74), (0.21, 0.52), (0.0, 0.40), (-0.21, 0.52), (-0.285, 0.74), (-0.27, 0.98), (-0.17, 1.10)]
    parts.append(fin(grill, (0, 1.935, 0), BLACK, None, 0.045))
    parts.append(tube([(x, 1.955, z) for x, z in grill + grill[:1]], 0.034, CHROME, sides=8))
    for i in range(7):
        x = -0.195 + 0.065 * i
        h = 1.07 - 2.2 * x * x
        parts.append(tube([(x, 1.965, h), (x, 1.990, 0.78), (x, 1.965, 0.47 + 1.6 * x * x)], 0.015, CHROME, sides=6))
    # La mascotte : un poisson d'or le ventre calé dans le berceau du bouchon de radiateur, vissé sur l'arête du capot.
    root = hull(1.78, math.pi / 2, 0.0)
    parts.append(lathe([(0.0, -0.03), (0.088, -0.03), (0.088, 0.008), (0.068, 0.022), (0.050, 0.030), (0.036, 0.050), (0.040, 0.078), (0.058, 0.094), (0.0, 0.094)], root, CHROME, n=20))
    q = lambda x, y, z: root + Vector((x, y, z + 0.135 + 0.20 * y))
    line = [(-0.205, 0.012), (-0.150, 0.004), (-0.080, 0.0), (0.0, 0.0), (0.080, 0.0), (0.140, -0.004), (0.180, -0.008), (0.200, -0.010)]
    parts.append(tube([q(0, y, z) for y, z in line], [0.016, 0.028, 0.050, 0.066, 0.062, 0.044, 0.026, 0.010], GOLD, sides=16))
    # La queue fourchue, la dorsale, les deux nageoires de côté, l'ouïe et l'œil.
    for s in (-1, 1):
        parts.append(patch(lambda u, v: q(0, -0.185 - 0.125 * v, 0.010 + s * (0.012 + v * (0.018 + 0.080 * u)) + 0.022 * v), "e39a2a", 4, 5))
        parts.append(patch(lambda u, v: q(s * (0.050 + 0.085 * v), 0.050 - 0.055 * u - 0.075 * v, -0.022 - 0.010 * v + 0.030 * u * v), "e39a2a", 4, 5))
        parts.append(tube([q(s * 0.062 * math.cos(a), 0.088 - 0.016 * math.cos(a), 0.060 * math.sin(a)) for a in [-0.9 + 1.8 * k / 8 for k in range(9)]], 0.007, "e39a2a", sides=5))
        parts.append(ball(q(0.043 * s, 0.128, 0.018), (0.015, 0.015, 0.015), BLACK, u=10, v=8))
    parts.append(patch(lambda u, v: q(0, 0.060 - 0.150 * u - 0.040 * v, 0.055 - 0.020 * u + 0.062 * v * (1 - 0.65 * u)), "e39a2a", 6, 4))
    for s in (-1, 1):
        # Gros phares ronds, feux de position.
        at = Vector((0.47 * s, 1.74, 0.99))
        face = turn_x(-math.pi / 2)
        parts.append(lathe([(0.0, -0.22), (0.075, -0.19), (0.135, -0.10), (0.165, 0.0), (0.172, 0.035), (0.150, 0.045)], at, CHROME, face, 22))
        parts.append(ball(at + Vector((0, 0.035, 0)), (0.150, 0.050, 0.150), "ffe9a3"))
        parts.append(ball(at + Vector((-0.045, 0.080, 0.05)), (0.040, 0.010, 0.028), WHITE))
        parts.append(tube([at + Vector((0, -0.05, -0.13)), Vector((0.55 * s, 1.62, 0.70))], 0.026, CHROME2, sides=7))
        parts.append(ball((0.82 * s, -1.945, 0.72), (0.058, 0.040, 0.058), CHROME))
        parts.append(ball((0.82 * s, -1.970, 0.72), (0.044, 0.030, 0.044), "e23b34"))
        # Tampons des pare-chocs.
        parts.append(ball((0.34 * s, 2.13, 0.42), (0.036, 0.040, 0.095), CHROME))
        parts.append(ball((0.34 * s, -2.30, 0.42), (0.036, 0.040, 0.095), CHROME))
        for y0, y1 in ((1.80, 2.09), (-1.95, -2.26)):
            parts.append(tube([(0.32 * s, y0, 0.44), (0.32 * s, y1, 0.42)], 0.024, CHROME2, sides=6))
        # Échappement.
    parts.append(tube([(-0.45, -1.80, 0.27), (-0.45, -2.20, 0.25)], 0.036, CHROME2, sides=8))
    parts.append(ball((-0.45, -2.202, 0.25), (0.026, 0.006, 0.026), BLACK, u=10, v=6))
    for f, y in ((1, 2.10), (-1, -2.27)):
        parts.append(tube([(x, y - f * 0.16 * abs(x / 0.92) ** 3, 0.42) for x in [-0.92 + 1.84 * i / 14 for i in range(15)]], 0.045, CHROME, sides=9, squash=0.62))
    # Malle de voyage à l'arrière : son couvercle s'ouvre (scripts/epilogue.gd), gonds côté voiture.
    lid = []
    Y, WIDE, DEEP, LOW, SEAM, HIGH = -2.13, 0.98, 0.46, 0.66, 1.05, 1.17
    parts.append(slab((WIDE, DEEP, SEAM - 0.03 - LOW), (0, Y, (LOW + SEAM - 0.03) / 2), LEATHER, 0.03))
    # Le haut est creux : quatre bords, et du velours au fond.
    parts.append(slab((WIDE - 0.08, DEEP - 0.08, 0.02), (0, Y, SEAM - 0.028), "6b2c55"))
    for w, d, x, y in ((WIDE, 0.04, 0, DEEP / 2 - 0.02), (WIDE, 0.04, 0, 0.02 - DEEP / 2), (0.04, DEEP, WIDE / 2 - 0.02, 0), (0.04, DEEP, 0.02 - WIDE / 2, 0)):
        parts.append(slab((w, d, 0.07), (x, Y + y, SEAM - 0.035), LEATHER))
    lid.append(slab((WIDE, DEEP, HIGH - SEAM - 0.004), (0, Y, (HIGH + SEAM + 0.004) / 2), LEATHER, 0.03))
    lid.append(slab((WIDE - 0.08, DEEP - 0.08, 0.012), (0, Y, SEAM + 0.004), "6b2c55"))
    for x in (-0.29, 0.29):
        parts.append(slab((0.08, DEEP + 0.02, SEAM - LOW - 0.05), (x, Y, (LOW + SEAM) / 2 - 0.03), "4a2b1e", 0.02))
        lid.append(slab((0.08, DEEP + 0.02, HIGH - SEAM), (x, Y, (HIGH + SEAM) / 2 + 0.008), "4a2b1e", 0.02))
        lid.append(slab((0.10, 0.025, 0.09), (x, Y - DEEP / 2 - 0.016, SEAM + 0.02), GOLD))
    # Plaque : BR-0CH-ET.
    parts.append(slab((0.50, 0.025, 0.145), (0, -2.255, 0.585), WHITE))
    parts.append(slab((0.53, 0.018, 0.175), (0, -2.250, 0.585), BLACK))
    parts.append(text("BR-0CH-ET", 0.080, VIOLET, (0, -2.271, 0.585), turn_x(math.pi / 2)))
    group("Caisse", parts)
    group("Couvercle", lid, (0, Y + DEEP / 2, SEAM))
    group("Portiere", door, (skin(HINGE, 0.9, 0.0).x, HINGE, 0.0))

    # Roues : flanc blanc, rayons, moyeu doré.
    def wheel(name, x, y, s):
        turn = turn_y(math.pi / 2 * s)
        at = (x, y, R)
        w = [lathe([(0.27, 0.075), (0.31, 0.098), (0.385, 0.100), (0.425, 0.075), (0.44, 0.03), (0.44, -0.03), (0.425, -0.075), (0.385, -0.10), (0.27, -0.09)], at, TYRE, turn, 32)]
        w.append(lathe([(0.278, 0.088), (0.300, 0.105), (0.365, 0.107), (0.378, 0.098)], at, "f3ecdc", turn, 32))
        w.append(lathe([(0.0, 0.020), (0.255, 0.030), (0.282, 0.085), (0.270, 0.095), (0.262, 0.045)], at, "7d2f36", turn, 32))
        for k in range(12):
            a = math.tau * k / 12
            w.append(tube([Vector(at) + turn @ Vector((0.07 * math.cos(a), 0.07 * math.sin(a), 0.085)), Vector(at) + turn @ Vector((0.262 * math.cos(a + 0.16), 0.262 * math.sin(a + 0.16), 0.060))], 0.013, CHROME, sides=5))
        w.append(lathe([(0.0, 0.135), (0.050, 0.128), (0.085, 0.100), (0.095, 0.050)], at, CHROME, turn, 18))
        w.append(ball(Vector(at) + turn @ Vector((0, 0, 0.130)), (0.028, 0.042, 0.042), GOLD))
        # Crampons : on voit la roue tourner.
        for k in range(20):
            a = math.tau * k / 20
            w.append(slab((0.016, 0.050, 0.150), Vector(at) + turn @ Vector((0.437 * math.cos(a), 0.437 * math.sin(a), 0)), "2b2832", turn=turn @ turn_z(a)))
        group(name, w, at)
    for name, y in (("RoueAv", FRONT), ("RoueAr", REAR)):
        wheel(name + "D", TRACK * 1.0 + 0.03, y, 1)
        wheel(name + "G", -TRACK - 0.03, y, -1)
    # Taille finale : un lapin doit pouvoir y monter.
    for o in bpy.context.scene.objects:
        o.data.transform(Matrix.Scale(1.4, 4))
        o.location *= 1.4
    export("voiture_don.glb")


if __name__ == "__main__":
    lionel()
    don()
    car()
