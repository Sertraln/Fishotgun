"""Les visages dessinés des habitants, du même trait que ceux des lapins et du marchand : des yeux en arche, une grosse
pupille, un liseré clair sur les peaux sombres (celui du marchand), une bouche au feutre. Rien n'est sculpté : c'est une
image collée sur la tête (le nœud « Visage », enfant de « Tete »).
L'image a quatre cases côte à côte : tous les jours, yeux fermés, bouche ouverte, affolé (scripts/scarab.gd, LOOKS).
Se lance par les sculpteurs : scarabee.py, scarabees_village.py, habitants.py, scarabourg.py."""
import bpy, math
import numpy as np
from mathutils import Vector

W, H, CASES = 240, 192, 4
DARK, WHITE, TONGUE = "3b3134", "fffdf6", "b5555a"
YS, XS = np.mgrid[0:H, 0:W]
XS, YS = XS - W / 2 + 0.5, YS - H / 2 + 0.5


class Sheet:
    """Une case, en pixels depuis le milieu de la tête : x vers la droite de qui regarde, y vers le bas."""
    def __init__(self):
        self.px = np.zeros((H, W, 4))

    def fill(self, hit, color):
        self.px[hit] = [int(color[i:i + 2], 16) / 255 for i in (0, 2, 4)] + [1]

    def oval(self, x, y, rx, ry, color, lean=0.0):
        a, b = XS - x, YS - y
        c, s = math.cos(lean), math.sin(lean)
        self.fill(((a * c + b * s) / rx) ** 2 + ((b * c - a * s) / ry) ** 2 <= 1, color)

    def line(self, points, wide, color=DARK):
        for (ax, ay), (bx, by) in zip(points, points[1:]):
            dx, dy = bx - ax, by - ay
            k = np.clip(((XS - ax) * dx + (YS - ay) * dy) / max(1e-6, dx * dx + dy * dy), 0, 1)
            self.fill(np.hypot(XS - ax - k * dx, YS - ay - k * dy) <= wide / 2, color)


def arch(x, y, wide, high, n=14):
    return [(x - wide * math.cos(math.pi * i / n), y - high * math.sin(math.pi * i / n)) for i in range(n + 1)]


def eye(c, x, y, side, look, mood):
    """side : -1 à gauche de l'image, 1 à droite. (x, y) : le milieu de l'œil."""
    k, halo, kind = look.get("size", 1.0), look.get("halo"), look.get("eyes", "arche")
    if isinstance(kind, tuple):
        kind = kind[0 if side < 0 else 1]
    ink = lambda pts, wide: ([c.line(pts, wide + 8, halo)] if halo else []) + [c.line(pts, wide)]
    lash = look.get("lashes")
    if kind == "ferme" and halo:
        # Un seul trait clair, comme le marchand quand il cligne.
        ink = lambda pts, wide: c.line(pts, wide, halo)
    if mood == "blink" or kind == "ferme":
        if mood == "panic":
            c.oval(x, y, 15 * k, 16 * k, halo or DARK)
            c.oval(x, y, 11 * k, 12 * k, WHITE if not halo else DARK)
            c.oval(x, y, 4, 5, DARK if not halo else WHITE)
            return
        if kind == "ferme" and mood != "blink":
            pts = arch(x, y + 8 * k, 21 * k, look.get("bow", 17) * k)
        else:
            pts = [(x - 24 * k, y + 8), (x - 12 * k, y + 14), (x + 12 * k, y + 14), (x + 24 * k, y + 8)]
        ink(pts, 7)
        if lash:
            for dx, dy in ((29, 17), (20, 23)):
                ink([(x + dx * 0.75 * side * k, y + 10), (x + dx * side * k, y + dy)], 5)
        return
    if kind == "spirale":
        c.oval(x, y, 35 * k, 35 * k, halo or DARK)
        c.oval(x, y, 31 * k, 31 * k, DARK)
        c.oval(x, y, 26 * k, 26 * k, WHITE)
        c.line([(x + 23 * k * t * math.cos(t * 13.5), y + 23 * k * t * math.sin(t * 13.5)) for t in [i / 60 for i in range(61)]], 4.5, "d8362c")
        return
    wide = mood == "panic"
    if kind == "rond" or wide:
        # Celui du marchand : un rond, un gros croissant de pupille, des cils dessous.
        r = 29 * k
        if halo:
            c.oval(x, y, r + 5, r + 5, halo)
        c.oval(x, y, r, r, DARK)
        c.oval(x, y, r - 6, r - 6, WHITE)
        if wide:
            c.oval(x - 2 * side, y + 1, 8, 9, DARK)
            return
        c.oval(x - 3 * side, y - 2, 16 * k, 18 * k, DARK)
        c.oval(x - 3 * side - 6 * k, y - 9 * k, 5.5 * k, 6 * k, WHITE)
    else:
        # Celui des lapins (tools/bake_faces.gd, _eye).
        top = arch(x, y - 2, 25 * k, 23 * k)
        ring = [(x - 25 * k, y + 20 * k)] + top + [(x + 25 * k, y + 20 * k)]
        if halo:
            c.line(ring + [(x + 18 * k, y + 27 * k), (x - 18 * k, y + 27 * k), (x - 25 * k, y + 20 * k)], 14, halo)
        inside = lambda grow: ((YS > y - 2) & (np.abs(XS - x) < 24 * k + grow) & (YS < y + 20 * k + 8 * k * np.sqrt(np.clip(1 - ((XS - x) / (25 * k)) ** 2, 0, 1)))) | ((YS <= y - 2) & (((XS - x) / (25 * k + grow)) ** 2 + ((YS - y + 2) / (24 * k + grow)) ** 2 < 1))
        white = inside(0)
        c.fill(white, WHITE)
        gx, gy = look.get("gaze", (0, 0))
        c.fill(white & (((XS - x - gx + 2 * side) / (18 * k)) ** 2 + ((YS - y + 3 - gy) / (22 * k)) ** 2 < 1), look.get("iris", DARK))
        if look.get("iris"):
            c.fill(white & (((XS - x - gx + 2 * side) / (11 * k)) ** 2 + ((YS - y + 3 - gy) / (14 * k)) ** 2 < 1), DARK)
        c.line(ring, 6)
    lid = look.get("lid")
    if lid:
        # La paupière : jusqu'où elle tombe, sa pente (positive : fâché), sa couleur.
        drop, tilt, tint = lid
        if isinstance(drop, tuple):
            drop = drop[0 if side < 0 else 1]
        low = y - 26 * k + 50 * k * drop + tilt * side * (XS - x) * -1.0
        r = 25 * k
        shape = ((XS - x) / (r + 1)) ** 2 + ((np.minimum(YS, y - 2) - y + 2) / (24 * k)) ** 2 < 1
        c.fill(shape & (YS < low), tint)
        edge = lambda px: y - 26 * k + 50 * k * drop - tilt * side * (px - x)
        c.line([(x - r - 1, edge(x - r)), (x + r + 1, edge(x + r))], 7)
        c.line([(x - r, max(edge(x - r), y - 2))] + [p for p in arch(x, y - 2, r, 23 * k)] + [(x + r, max(edge(x + r), y - 2))], 6)
    if lash:
        base = y - 26 * k + 50 * k * lid[0] if lid and not isinstance(lid[0], tuple) else y - 12
        for dx, dy in ((35, -13), (39, 0)):
            ink([(x + 23 * side * k, base + dy * 0.3), (x + dx * side * k, base + dy)], 5)


def mouth(c, look, mood):
    kind, y = look.get("mouth"), look.get("lips", 52)
    if not kind:
        return
    halo = look.get("lip_halo")
    ink = lambda pts, wide=6: ([c.line(pts, wide + 7, halo)] if halo else []) + [c.line(pts, wide)]
    if mood == "panic":
        c.oval(0, y + 2, 13, 13, DARK)
        c.oval(0, y + 8, 7, 5, TONGUE)
    elif mood == "talk" and kind != "rire":
        c.oval(0, y, 16, 12, DARK)
        c.oval(0, y + 6, 9, 5, TONGUE)
        if kind == "rouge":
            c.px[(c.px[..., 3] > 0) & (np.hypot(XS / 16, (YS - y) / 12) > 0.72) & (np.hypot(XS / 16, (YS - y) / 12) <= 1)] = [0.78, 0.20, 0.29, 1]
    elif kind == "sourire":
        ink([(28 * math.sin(a), y - 8 + 14 * math.cos(a)) for a in [-1.45 + 2.9 * i / 12 for i in range(13)]])
    elif kind == "rire":
        # Fermée quand elle bat, grande ouverte sinon.
        r = 0.62 if mood == "talk" else 1.0
        for grow, tint in ((1.0, DARK), (0.80, TONGUE)):
            c.fill(((XS / (36 * grow)) ** 2 + ((YS - y + 8) / (32 * r * grow)) ** 2 <= 1) & (YS > y - 8 + 5 * (1 - grow) * 4), tint)
        c.fill((np.abs(XS) < 24) & (YS > y - 5) & (YS < y + 3 * r + 1), WHITE)
    elif kind == "moue":
        ink(arch(0, y + 6, 22, 11))
    elif kind == "plate":
        ink([(-19, y + 1), (0, y - 1), (19, y + 1)])
    elif kind == "coin":
        ink([(-26, y - 2), (-6, y + 5), (14, y + 3), (30, y - 9)])
    elif kind == "zigzag":
        ink([(-24, y + 3), (-13, y - 4), (-3, y + 3), (8, y - 4), (18, y + 3), (26, y - 2)])
    elif kind == "crie":
        c.oval(0, y + 2, 19, 15, DARK)
        c.oval(0, y + 9, 11, 7, TONGUE)
        c.fill((np.abs(XS) < 11) & (YS > y - 12) & (YS < y - 6), WHITE)
    elif kind == "rouge":
        c.oval(-6, y - 2, 9, 7, "c8324a")
        c.oval(6, y - 2, 9, 7, "c8324a")
        c.oval(0, y + 3, 11, 6, "c8324a")
        c.line([(-13, y), (13, y)], 3, "7a1f30")


def draw(look, mood):
    c = Sheet()
    for args in look.get("under", []):
        c.oval(*args)
    ex, ey = look.get("at", (52, -8))
    for color, at in look.get("cheeks", {}).items():
        for s in (-1, 1):
            c.oval(at[0] * s, at[1], at[2] if len(at) > 2 else 15, at[3] if len(at) > 3 else 9, color)
    for s in (-1, 1):
        for dx, dy in look.get("freckles", []):
            c.oval(dx * s, dy, 3.6, 3.6, look["freckle"])
        eye(c, ex * s, ey, s, look, mood)
        if look.get("bags") and mood != "panic":
            for k in (0, 1):
                c.line([(ex * s + dx, ey + 34 + 7 * k - (dx / 10) ** 2) for dx in (-16 + 4 * k, 0, 16 - 4 * k)], 4, look["bags"])
        if look.get("glasses"):
            r = look.get("rim", 31)
            c.line([(ex * s + r * math.cos(a), ey + r * math.sin(a)) for a in [math.tau * i / 30 for i in range(31)]], 7, look["glasses"])
    if look.get("glasses"):
        c.line([(-ex + look.get("rim", 31), ey), (ex - look.get("rim", 31), ey)], 7, look["glasses"])
    brow = look.get("brows")
    if brow:
        # Couleur, hauteur, pente à gauche et à droite (positive : fâché), épaisseur.
        color, up, left, right, thick = brow
        for s, tilt in ((-1, left), (1, right)):
            lift = 7 if mood == "panic" else 0
            c.line([(ex * s + dx, ey - up - lift - tilt * dx * s * (-0.6 if mood == "panic" else 1.0)) for dx in (-19, 0, 19)], thick, color)
    mouth(c, look, mood)
    nose = look.get("nose")
    if nose:
        color, y, r = nose
        c.oval(0, y, r, r * 0.66, color)
        c.oval(0, y + r * 0.35, r * 0.6, r * 0.62, color)
    return c.px


def visage(name, head, at, r, look, ppm=300.0, way=None):
    """Colle le visage sur la tête (ellipsoïde centré en « at », de rayons « r »), à « ppm » pixels par mètre."""
    sheet = np.concatenate([draw(look, mood) for mood in ("", "blink", "talk", "panic")], axis=1)
    img = bpy.data.images.new("visage", W * CASES, H, alpha=True)
    img.pixels.foreach_set(sheet[::-1].astype(np.float32).ravel())
    img.pack()
    m = bpy.data.materials.new("visage")
    m.use_nodes = True
    shader = m.node_tree.nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = 1
    tex = m.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    m.node_tree.links.new(tex.outputs["Color"], shader.inputs["Base Color"])
    m.node_tree.links.new(tex.outputs["Alpha"], shader.inputs["Alpha"])
    nu, nv, puff = 40, 32, look.get("puff", 0.022) * 300.0 / ppm
    verts, uvs = [], []
    for j in range(nv + 1):
        for i in range(nu + 1):
            px, py = W * i / nu, H * j / nv
            x, z = (W / 2 - px) / ppm / r[0], (H / 2 - py) / ppm / r[2]
            q = math.hypot(x, z)
            if q > 0.985:
                x, z = x * 0.985 / q, z * 0.985 / q
            y = math.sqrt(1 - x * x - z * z)
            n = Vector((x / r[0], y / r[1], z / r[2])).normalized()
            p = Vector(at) + Vector((x * r[0], y * r[1], z * r[2])) + n * puff
            verts.append((way @ p if way else p) - head.location)
            uvs.append((px / W / CASES, 1 - py / H))
    row = nu + 1
    faces = [(j * row + i, (j + 1) * row + i, (j + 1) * row + i + 1, j * row + i + 1) for j in range(nv) for i in range(nu)]
    # Rien là où l'image est vide dans les quatre cases, ni sur la tranche de la tête.
    alpha = np.maximum.reduce([sheet[:, k * W:(k + 1) * W, 3] for k in range(CASES)])
    full = lambda f: alpha[int(f // nu * H / nv):int((f // nu + 1) * H / nv), int(f % nu * W / nu):int((f % nu + 1) * W / nu)].max() > 0
    faces = [f for k, f in enumerate(faces) if full(k)]
    mesh = bpy.data.meshes.new("Visage")
    mesh.from_pydata(verts, [], faces)
    layer = mesh.uv_layers.new(name="UVMap")
    for loop in mesh.loops:
        layer.data[loop.index].uv = uvs[loop.vertex_index]
    mesh.materials.append(m)
    for p in mesh.polygons:
        p.use_smooth = True
    mesh.validate()
    o = bpy.data.objects.new("Visage", mesh)
    bpy.context.collection.objects.link(o)
    o.parent = head
    return o
