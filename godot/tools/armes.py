"""Sculpte les six armes et leur version de niveau 7 (assets/models/armes). Le style est celui des lapins : des volumes ronds
de jouet, de grands aplats de couleur, presque pas de matière, et des yeux DESSINÉS sur le corps (regard), jamais sculptés.
Une seule image par arme, peinte ici ; l'ombre des creux est dans la couleur des sommets. Une arme tient ainsi en un seul dessin.
Leurs effets et leurs mouvements sont ajoutés dans assets/armes/*.tscn (tools/armes.gd).
À relancer depuis godot/ : blender --background --python tools/armes.py [-- lance arc_max…]
Ici : le canon vers +X, le dessus vers +Z, l'épaisseur sur Y. out() les tourne dans le repère du fusil du lapin
(canon vers -Y, dessus vers -Z dans Godot)."""
import bpy, bmesh, math, os, random, sys
import numpy as np
from mathutils import Vector, Matrix

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import scarabee as s
import objets as b
from objets import Art, TAU, group, rgb, slab, smooth, taper
from scarabee import ball, obj, paint

V = Vector


# --- L'image de l'arme -------------------------------------------------------------------------

class Atlas:
    """Toutes les matières d'une arme, rangées dans une seule image ; le coin en bas à droite reste blanc."""
    W = 512

    def __init__(self, name):
        self.name, self.zones, self.x, self.y, self.row = name, {}, 0, 0, 0
        self.arts = []
        self.mat = bpy.data.materials.new("img:" + name)

    def add(self, name, art):
        if self.x + art.w > self.W:
            self.x, self.y, self.row = 0, self.y + self.row + 1, 0
        self.zones[name] = (self.x, self.y, art.w, art.h)
        self.arts.append((self.x, self.y, art))
        self.x, self.row = self.x + art.w + 1, max(self.row, art.h)
        return art

    def uv(self, zone, u, v):
        """La place de (u, v) dans une matière, un demi-pixel à l'intérieur ; en pixels, y vers le bas."""
        x, y, w, h = self.zones[zone]
        return x + 0.5 + min(1, max(0, u)) * (w - 1), y + 0.5 + min(1, max(0, v)) * (h - 1)

    def close(self, objects):
        """Peint l'image, et y ramène aussi les pièces de couleur unie : elles lisent le coin blanc."""
        high = 32
        while high < self.y + self.row + 5:
            high *= 2
        sheet = Art(self.W, high, "ffffff")
        for x, y, a in self.arts:
            sheet.px[y:y + a.h, x:x + a.w] = a.px
        made = sheet.material(self.name + "_image")
        for o in objects:
            mesh = o.data
            layer = mesh.uv_layers["UVMap"]
            for p in mesh.polygons:
                image = mesh.materials[p.material_index].name.startswith("img:")
                for li in p.loop_indices:
                    q = layer.data[li].uv
                    layer.data[li].uv = (q[0] / self.W, 1 - q[1] / high) if image else ((self.W - 2) / self.W, 2 / high)
            mesh.materials.clear()
            mesh.materials.append(made)
            mesh.polygons.foreach_set("material_index", [0] * len(mesh.polygons))


A = None


def grid(w, h, step, seed):
    """Du bruit doux, de 0 à 1."""
    r = np.random.default_rng(seed)
    g = r.random((h // step + 3, w // step + 3))
    y, x = np.mgrid[0:h, 0:w] / step
    i, j = y.astype(int), x.astype(int)
    f, k = y - i, x - j
    f, k = f * f * (3 - 2 * f), k * k * (3 - 2 * k)
    return (g[i, j] * (1 - k) + g[i, j + 1] * k) * (1 - f) + (g[i + 1, j] * (1 - k) + g[i + 1, j + 1] * k) * f


def bois(name, base, dark, light, w=64, h=24, seed=1, knots=1):
    """Du bois de jouet : un aplat, et trois longues veines à peine plus sombres."""
    a = A.add(name, Art(w, h, base))
    vein = mix(base, dark, 0.45)
    dice = random.Random(seed)
    for k in range(3):
        x, y, long = dice.randrange(0, w // 2), h * (0.24 + 0.22 * k), w * dice.uniform(0.30, 0.46)
        a.put((np.abs(a.y - y - 1.2 * np.sin((a.x - x) / long * math.pi)) < 1.0) & (a.x >= x) & (a.x < x + long), vein)
    return a


def cuir(name, base, dark, light, w=64, h=32, turns=5, thread=None):
    """Une lanière enroulée : un trait sombre par tour."""
    a = A.add(name, Art(w, h, base))
    t = ((a.x + a.y * w / turns / h) * turns / w) % 1.0
    a.put(t < 0.20, mix(base, dark, 0.7))
    return a


def corde(name, base, dark, light, w=64, h=16, twist=6):
    """Des brins tordus."""
    a = A.add(name, Art(w, h, base))
    a.put((a.x / w * twist + a.y / h) % 1.0 < 0.30, mix(base, dark, 0.7))
    return a


def metal(name, base, dark, light, w=64, h=32):
    """Du métal de jouet : un aplat et un seul reflet, franc."""
    a = A.add(name, Art(w, h, base))
    a.put((a.y > h * 0.16) & (a.y < h * 0.28), light)
    return a


def nageoire(name, base, dark, light, edge=None, w=48, h=48, rays=5, bend=0.0):
    """Une nageoire : quelques rayons doux qui partent du pied (en bas à gauche), et un bord clair."""
    a = A.add(name, Art(w, h, base))
    u, v = a.x / w, 1 - a.y / h
    t = (np.arctan2(v + 0.12, u + 0.12 + bend * v) / (TAU / 4) * min(rays, 5)) % 1.0
    a.put(t < 0.20, mix(base, dark, 0.6))
    if edge:
        a.put(np.maximum(u, v) > 0.86, edge)
    return a


def mix(a, b_, k):
    """Une couleur entre deux autres."""
    return "%02x%02x%02x" % tuple(round(int(a[i:i + 2], 16) * (1 - k) + int(b_[i:i + 2], 16) * k) for i in (0, 2, 4))


def double(a):
    """La même image, deux fois plus fine : de quoi y dessiner un œil net."""
    big = Art(a.w * 2, a.h * 2)
    big.px = a.px.repeat(2, 0).repeat(2, 1)
    return big


def regard(a, pod, x, t, k, lid=None, tilt=0.0, ink="3b3134", white="fffdf6", halo=None, iris=None, shine="fffdf6", look=0.14):
    """Un œil dessiné à même la peau, celui des lapins (tools/visage.py) : une arche au feutre, une grosse pupille, un reflet.
    Il est peint une fois et se voit des deux côtés. k : sa demi-largeur, en unités ; lid : (jusqu'où la paupière tombe, sa
    couleur) ; tilt : positif, fâché ; look : la pupille vers le museau."""
    u = place(pod, x)
    e = 0.03
    wide = a.w * 2 * e / (pod.at(u + e, t) - pod.at(u - e, t)).length * k
    high = a.h * 2 * e / (pod.at(u, t + e) - pod.at(u, t - e)).length * k
    X, Y = (a.x + 0.5 - u * a.w) / wide, (a.y + 0.5 - t * a.h) / high
    def inside(g):
        low = (Y > -0.08) & (np.abs(X) < 0.97 + g) & (Y < 0.74 + g + 0.30 * np.sqrt(np.clip(1 - (X / (1 + g)) ** 2, 0, 1)))
        return low | ((Y <= -0.08) & ((X / (1 + g)) ** 2 + ((Y + 0.08) / (0.98 + g)) ** 2 < 1))
    if halo:
        a.put(inside(0.40), halo)
    a.put(inside(0.22) & (Y < 0.86), ink)
    a.put(inside(0), white)
    ball_ = lambda r: inside(0) & (((X - look) / (0.70 * r)) ** 2 + ((Y + 0.06) / (0.88 * r)) ** 2 < 1)
    a.put(ball_(1.0), iris or ink)
    if iris:
        a.put(ball_(0.62), ink)
    a.put(((X - look + 0.24) / 0.24) ** 2 + ((Y + 0.44) / 0.27) ** 2 < 1, shine)
    if lid:
        edge = -1.0 + 1.9 * lid[0] + tilt * X
        a.put(inside(0.04) & (Y < edge), lid[1])
        a.put(inside(0.16) & (np.abs(Y - edge) < 0.12), ink)


# --- Formes habillées --------------------------------------------------------------------------

def sheet(rings, zone, color="ffffff", us=None, vs=None, caps=(True, True), flat=False, closed=True):
    """Une peau tendue d'un anneau au suivant ; us, vs : la place de chaque anneau, de chaque point, dans la matière."""
    n, m = len(rings[0]), len(rings)
    us = us or [i / (m - 1) for i in range(m)]
    vs = vs or [k / n for k in range(n + 1)]
    bm = bmesh.new()
    layer = bm.loops.layers.uv.new("UVMap")
    rows = []
    for r in rings:
        # Une pointe est un seul sommet.
        if all((V(p) - V(r[0])).length < 1e-6 for p in r):
            v = bm.verts.new(r[0])
            rows.append([v] * n)
        else:
            rows.append([bm.verts.new(p) for p in r])
    def face(vs_, uvs):
        keep = [i for i in range(len(vs_)) if vs_[i] is not vs_[i - 1]]
        if len({id(vs_[i]) for i in keep}) < 3:
            return
        f = bm.faces.new([vs_[i] for i in keep])
        for l, i in zip(f.loops, keep):
            l[layer].uv = A.uv(zone, *uvs[i]) if zone else (0, 0)
    for i in range(m - 1):
        for k in range(n if closed else n - 1):
            q = (k + 1) % n
            face((rows[i][k], rows[i][q], rows[i + 1][q], rows[i + 1][k]), ((us[i], vs[k]), (us[i], vs[k + 1]), (us[i + 1], vs[k + 1]), (us[i + 1], vs[k])))
    for end, wanted in ((0, caps[0]), (-1, caps[1])):
        if wanted and rows[end][0] is not rows[end][1]:
            face(rows[end], [(us[end], vs[k]) for k in range(n)])
    o = obj(bm, color, flat)
    if zone:
        o.data.materials.clear()
        o.data.materials.append(A.mat)
    return o


def spline(rows, n):
    """Des nombres intermédiaires, sans à-coups, entre des lignes de nombres."""
    if n < 2:
        return [list(map(float, r)) for r in rows]
    p = [np.array(r, float) for r in rows]
    p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        a, b_, c, d = p[i - 1:i + 3]
        for k in range(n):
            t = k / n
            out.append(0.5 * (2 * b_ + (c - a) * t + (2 * a - 5 * b_ + 4 * c - d) * t * t + (3 * b_ - a - 3 * c + d) * t ** 3))
    return [list(r) for r in out + [p[-2]]]


class Pod:
    """Un corps le long d'une ligne du plan XZ. rows : (x, z, vers le haut, vers le bas, épaisseur). L'image se lit de
    l'arrière vers l'avant, et du dos (en haut) au ventre (en bas) ; elle est la même des deux côtés."""
    def __init__(self, rows, n=12, fine=1, y=0.0, power=1.0):
        self.rows, self.n, self.y, self.power = spline(rows, fine), n, y, power
        length = [0.0]
        for a, b_ in zip(self.rows, self.rows[1:]):
            length.append(length[-1] + math.hypot(b_[0] - a[0], b_[1] - a[1]))
        self.us = [l / length[-1] for l in length]

    def frame(self, u):
        """(centre, vers le haut, tailles) à la part u de la longueur."""
        i = max(0, min(len(self.us) - 2, int(np.searchsorted(self.us, u, side="right")) - 1))
        k = (u - self.us[i]) / max(1e-6, self.us[i + 1] - self.us[i])
        r = [p + (q - p) * k for p, q in zip(self.rows[i], self.rows[i + 1])]
        def way(j):
            p, q = self.rows[max(0, j - 1)], self.rows[min(len(self.rows) - 1, j + 1)]
            return V((q[0] - p[0], 0, q[1] - p[1])).normalized()
        d = (way(i) * (1 - k) + way(i + 1) * k).normalized()
        return V((r[0], self.y, r[1])), V((-d.z, 0, d.x)), r

    def at(self, u, t, lift=0.0):
        """Un point de la peau ; t : 0 sur le dos, 1 sous le ventre, négatif de l'autre côté."""
        c, up, r = self.frame(u)
        a = t * math.pi
        q, w = math.cos(a), math.sin(a)
        if self.power != 1.0:
            q, w = math.copysign(abs(q) ** self.power, q), math.copysign(abs(w) ** self.power, w)
        p = c + up * q * (r[2] if q > 0 else r[3]) + V((0, w * r[4], 0))
        return p + self.normal(u, t) * lift if lift else p

    def normal(self, u, t):
        e = 0.004
        du = self.at(min(1, u + e), t) - self.at(max(0, u - e), t)
        dt = self.at(u, t + e) - self.at(u, t - e)
        return du.cross(dt).normalized()

    def mesh(self, zone=None, color="ffffff", caps=(True, True), flat=False, ts=None):
        n = self.n
        ts = ts or [2 * k / n for k in range(n)]
        rings = [[self.at(u, t if t <= 1 else t - 2) for t in ts] for u in self.us]
        vs = [t if t <= 1 else 2 - t for t in ts] + [ts[0]]
        return sheet(rings, zone, color, self.us, vs, caps, flat)


def turned(profile, at, zone=None, color="ffffff", n=14, axis="x", turn=None, flat=False, caps=(False, False), wrap=1, squash=1.0):
    """Une pièce tournée autour de l'axe du canon : profile = (avance, rayon)."""
    long = [0.0]
    for p, q in zip(profile, profile[1:]):
        long.append(long[-1] + math.dist(p, q))
    def point(d, r, k):
        a = TAU * k / n
        q = V((d, r * math.sin(a), r * math.cos(a) * squash))
        if axis == "y":
            q = V((r * math.sin(a), d, r * math.cos(a)))
        return V(at) + (turn @ q if turn else q)
    rings = [[point(d, r, k) for k in range(n)] for d, r in profile]
    vs = [abs(((k / n * wrap * 2) + 1) % 2 - 1) for k in range(n + 1)]
    return sheet(rings, zone, color, [l / long[-1] for l in long], vs, caps, flat)


def pipe(points, sizes, zone=None, color="ffffff", sides=6, fine=1, repeat=1.0, flat=False, tip=False):
    """Un tuyau le long d'une ligne quelconque ; repeat : combien de fois l'image se suit."""
    pts = smooth(points, fine) if fine > 1 else [V(p) for p in points]
    rad = taper(sizes, len(pts)) if isinstance(sizes, (list, tuple)) else [sizes] * len(pts)
    side, rings, long = None, [], [0.0]
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        side = side or d.orthogonal().normalized()
        side = (side - d * side.dot(d)).normalized()
        up = d.cross(side)
        rings.append([p + (side * math.cos(TAU * k / sides) + up * math.sin(TAU * k / sides)) * rad[i] for k in range(sides)])
        if i:
            long.append(long[-1] + (p - pts[i - 1]).length)
    us = [l / long[-1] * repeat for l in long]
    if repeat != 1:
        us = [abs((u + 1) % 2 - 1) for u in us]
    return sheet(rings, zone, color, us, None, (True, True), flat)


def fin(outline, thick, zone=None, color="ffffff", at=(0, 0, 0), turn=None, bevel=0.0, foot=None, flip=(False, False)):
    """Une plaque découpée (x, z), habillée des deux côtés par l'image de son cadre."""
    o = slab(outline, thick, color, bevel * thick)
    if zone:
        xs, zs = [p[0] for p in outline], [p[1] for p in outline]
        x0, x1, z0, z1 = min(xs), max(xs), min(zs), max(zs)
        layer = o.data.uv_layers.new(name="UVMap")
        o.data.materials.clear()
        o.data.materials.append(A.mat)
        for l in o.data.loops:
            p = o.data.vertices[l.vertex_index].co
            u, v = (p.x - x0) / (x1 - x0), 1 - (p.z - z0) / (z1 - z0)
            layer.data[l.index].uv = A.uv(zone, 1 - u if flip[0] else u, 1 - v if flip[1] else v)
    m = Matrix.Translation(V(at)) @ (turn.to_4x4() if turn else Matrix.Identity(4))
    o.data.transform(m)
    return o


def basis(out, up=(0, 0, 1)):
    """Une base dont Y regarde vers out, et Z au plus près de up."""
    y = V(out).normalized()
    x = y.cross(V(up)).normalized()
    return Matrix((x, y, x.cross(y))).transposed()


def globe(at, r, out, zone, color="ffffff", u=14, v=10, roll=0.0):
    """Une boule dont l'image regarde vers out."""
    m = basis(out) @ Matrix.Rotation(roll, 3, "Y")
    o = ball((0, 0, 0), (r, r, r), color, u=u, v=v)
    layer = o.data.uv_layers.new(name="UVMap")
    o.data.materials.clear()
    o.data.materials.append(A.mat)
    for l in o.data.loops:
        p = o.data.vertices[l.vertex_index].co / r
        # Derrière, l'image s'étale jusqu'au bord : on n'en voit jamais plus.
        k = 1.0 if p.y > 0 else 1.0 / max(0.05, math.hypot(p.x, p.z))
        side = -1 if V(out).y < 0 else 1
        layer.data[l.index].uv = A.uv(zone, 0.5 - p.x * k * 0.5 * side * -1, 0.5 - p.z * k * 0.5)
    o.data.transform(Matrix.Translation(V(at)) @ m.to_4x4())
    return o



def cone(at, way, r, high, color=None, zone=None, sides=6, lean=(0, 0, 0), sink=0.05):
    """Un piquant : le pied enfoncé, la pointe un peu couchée."""
    w = V(way).normalized()
    a = V(at) - w * sink
    return pipe([a, a + (w * high + V(lean)) * 0.55 + w * sink, a + w * (high + sink) + V(lean)], [r, r * 0.52, 0.004], zone, color or "ffffff", sides)


def crosse(rows, zone, plate, n=10, fine=3, plate_zone=None):
    """La crosse et sa plaque de couche."""
    p = Pod(rows, n, fine, power=0.8)
    x, z, up, down, half = rows[0]
    # Elle prolonge la ligne de la crosse : perpendiculaire au bois, sans jour.
    d = (V((x, 0, z)) - V((rows[1][0], 0, rows[1][1]))).normalized()
    end = Pod([(x + d.x * a, z + d.z * a, up * k, down * k, half * (k + 0.03)) for a, k in ((0.13, 0.92), (0.10, 1.03), (-0.03, 1.03), (-0.05, 0.90))], n, power=0.8)
    return [p.mesh(zone), end.mesh(plate_zone, plate)]


def poignee(x, z, zone, metal_zone, cap="3a2a24", lean=0.28, long=0.80, size=1.16, dark="4a3a40"):
    """La poignée, courte et dodue, son talon, le pontet et la détente."""
    top, low = V((x, 0, z)), V((x - lean, 0, z - long))
    d = low - top
    k = size
    q = lambda t: (top.x + d.x * t, top.z + d.z * t)
    # Vers le bas : « dessus » du corps est alors l'avant de la poignée.
    grip = Pod([(*q(-0.12), 0.23 * k, 0.23 * k, 0.18 * k), (*q(0.30), 0.20 * k, 0.21 * k, 0.17 * k), (*q(0.70), 0.22 * k, 0.23 * k, 0.19 * k), (*q(0.90), 0.23 * k, 0.25 * k, 0.20 * k)], 10, 2)
    cap_ = Pod([(*q(0.86), 0.25 * k, 0.27 * k, 0.215 * k), (*q(1.00), 0.25 * k, 0.27 * k, 0.215 * k), (*q(1.12), 0.15 * k, 0.17 * k, 0.12 * k)], 10)
    guard = pipe([(x + 0.05, 0, z - 0.34), (x + 0.20, 0, z - 0.45), (x + 0.46, 0, z - 0.41), (x + 0.60, 0, z - 0.20), (x + 0.60, 0, z + 0.10)], 0.068, metal_zone, sides=6, fine=2)
    pull = pipe([(x + 0.36, 0, z + 0.06), (x + 0.30, 0, z - 0.12), (x + 0.34, 0, z - 0.26)], [0.07, 0.06, 0.045], None, dark, 6, 2)
    return [grip.mesh(zone), cap_.mesh(None, cap), guard, pull]


# --- Sortie ------------------------------------------------------------------------------------

TURN = Matrix(((0, -1, 0), (0, 0, 1), (-1, 0, 0))).to_4x4()


def start(name):
    global A
    s.reset()
    A = Atlas(name)


def out(name, objects, depth=0.34, dark=0.17, tint="2a1c3c", keep=(), loose=None):
    """Ombre, image, repère du fusil, puis le fichier. loose : {pièce: combien chaque point flotte}."""
    for o in objects:
        if "UVMap" not in o.data.uv_layers:
            o.data.uv_layers.new(name="UVMap")
    # Ce qui luit n'a pas d'ombre ; la corde non plus : ses bouts sont dans un nœud, elle serait toute noire.
    dim = [o for o in objects if not o.name.startswith(("Lueur", "Corde"))]
    b.finish(dim, depth, dark, tint, keep=keep)
    if len(dim) < len(objects):
        b.finish([o for o in objects if o not in dim], depth, 0.0)
    for o in objects:
        if loose and o.name in loose:
            b.weigh(o, loose[o.name])
    A.close(objects)
    for o in objects:
        o.data.transform(TURN)
        o.location = TURN @ o.location
    count = sum(len(p.vertices) - 2 for o in objects for p in o.data.polygons)
    print("OBJET %s : %d triangles, %d pièces, image %s" % (name, count, len(objects), A.mat.name))
    bpy.ops.export_scene.gltf(filepath=os.path.join(b.HERE, "..", "assets", "models", "armes", name + ".glb"), export_format="GLB",
        export_yup=True, export_apply=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False)


# --- Le Pique-Carotte -------------------------------------------------------------------------

def carotte(name, base, groove, light, crown, w=128, h=64):
    """La peau d'une carotte : un aplat, et quelques sillons courts au feutre."""
    a = A.add(name, Art(w, h, base))
    for k, y in enumerate((0.10, 0.62, 0.30, 0.86, 0.48, 0.16)):
        x, long = w * (0.14 + 0.145 * k), h * 0.26
        hit = (np.abs(a.x - x - 3.0 * ((a.y - y * h) / long * 2) ** 2) < 1.5) & (np.abs(a.y - y * h) < long / 2)
        a.tone(hit, 0.80)
    a.put(a.x < 6, crown)
    return a


def chair(name, base, core, dark, w=64, h=32):
    """La chair taillée : un cœur plus clair."""
    a = A.add(name, Art(w, h, base))
    a.put(a.x > w * 0.70, core)
    return a


def feuille(long, wide, lobes=4):
    """Le contour d'une fane, du pied (0, 0) vers l'arrière."""
    top, low = [], []
    for i in range(lobes):
        r = wide * math.sin(math.pi * (0.24 + 0.58 * (i + 0.5) / lobes))
        for q, k in ((0.0, 0.50), (0.30, 0.90), (0.62, 1.0), (0.88, 0.84)):
            x = long * (0.10 + 0.80 * (i + q) / lobes)
            top.append((-x, r * k))
            low.append((-x, -r * k))
    return [(0, 0.035)] + top + [(-long, 0)] + low[::-1] + [(0, -0.035)]


def lance(top=False):
    start("lance_max" if top else "lance")
    if top:
        # La carotte blanche : la même lance, en plus beau. Bois sombre, cuir crème, or.
        bois("bois", "7d4e38", "573324", "a8704c", 128, 24)
        cuir("cuir", "f3ead6", "cdb48c", "ffffff", 64, 24, 6, "d9a440")
        corde("corde", "e9b23c", "a86a1c", "ffe58a", 32, 24, 3)
        carotte("carotte", "fff5e2", "d8c4a0", "ffffff", "9cb86a")
        chair("chair", "ffe6b0", "f6c653", "e8b860")
        nageoire("fane", "46b06a", "2a8052", "86dc8a", None, 40, 24, 5)
        metal("or", "eeb63c", "a8661c", "ffeb9a", 48, 24)
        a = A.add("bouchon", Art(48, 24, "fffaf0"))
        a.put(a.x < 22, "eeb63c")
        a.put((a.x >= 22) & (a.x < 26), "2a2530")
        a.tone(a.y > 17, 0.84)
        a.put((a.y > 5) & (a.y < 8) & (a.x < 18) & (a.x > 6), "ffeb9a")
    else:
        bois("bois", "b98250", "8a5a34", "d8a872", 128, 24)
        cuir("cuir", "7a4a30", "53301f", "9c6844", 64, 24, 6, "e8d0a0")
        corde("corde", "e6cf9c", "a98a58", "fff0c8", 32, 24, 3)
        carotte("carotte", "ff8a2e", "d9641c", "ffb45e", "7a8a34")
        chair("chair", "ffcf8a", "ffe6b4", "f0b060")
        nageoire("fane", "62c24e", "3f9a44", "8fd860", None, 40, 24, 5)
        a = A.add("bouchon", Art(48, 24, "f6eedc"))
        a.put(a.x < 22, "e0463c")
        a.put((a.x >= 22) & (a.x < 26), "2a2530")
        a.tone(a.y > 17, 0.84)
        a.put((a.y > 5) & (a.y < 8) & (a.x < 18) & (a.x > 6), "ff9a86")
    corps, fanes = [], []
    # La hampe : une branche pelée, un rien tordue ; elle entre dans la carotte.
    bend = lambda x: 0.035 * math.sin(x * 1.9) * min(1, abs(x - 1.0))
    r = 0.115
    shaft = Pod([(x, bend(x), r * (1 + 0.10 * (i % 2)), r * (1 + 0.10 * (i % 2)), r) for i, x in enumerate([-2.95 + 0.41 * k for k in range(11)])], 8)
    corps.append(shaft.mesh("bois"))
    # Un rameau coupé court.
    if not top:
        corps.append(pipe([(-1.72, 0, bend(-1.72)), (-1.60, 0.02, 0.17), (-1.55, 0.02, 0.235)], [0.075, 0.062, 0.055], "bois", sides=6))
        corps.append(ball((-1.547, 0.02, 0.238), (0.05, 0.05, 0.014), "f0dcae", turn=s.rot(0, 0.35), u=8, v=4))
    # La lanière, là où l'on tient.
    corps.append(Pod([(x, bend(x), 0.150 - 0.012 * (i in (0, 8)), 0.150 - 0.012 * (i in (0, 8)), 0.15 - 0.012 * (i in (0, 8))) for i, x in enumerate([-1.10 + 0.12 * k for k in range(9)])], 9).mesh("cuir"))
    end = bend(-2.95)
    # Le pommeau : un bouchon de pêche.
    corps.append(turned([(-3.52, 0.03), (-3.42, 0.035), (-3.40, 0.10), (-3.33, 0.20), (-3.20, 0.255), (-3.06, 0.255), (-2.94, 0.20), (-2.87, 0.125)], (0, 0, end), "bouchon", n=12, caps=(True, True)))
    if top:
        # Deux bagues d'or tiennent le cuir.
        for x in (-1.18, -0.16):
            corps.append(turned([(x - 0.07, 0.10), (x - 0.06, 0.165), (x, 0.185), (x + 0.06, 0.165), (x + 0.07, 0.10)], (0, 0, bend(x)), "or", n=10))
    # La ligature, seule sur le bois nu : rien ne passe dessous.
    rope = [(-0.01, 0.12)]
    for k in range(3):
        rope += [(0.01 + 0.105 * k, 0.195), (0.065 + 0.105 * k, 0.215), (0.11 + 0.105 * k, 0.190)]
    corps.append(turned(rope + [(0.335, 0.12)], (0, 0, 0), "corde", n=12, wrap=2))
    if not top:
        corps.append(ball((0.17, -0.205, -0.06), (0.085, 0.07, 0.085), "e6cf9c", u=8, v=6))
    # Les fanes : elles sortent du collet et s'ouvrent en couronne, au-dessus de la corde. Aucune n'en touche une autre.
    count = 5
    for k in range(count):
        a = TAU * (k + 0.5) / count
        way = V((0, math.sin(a), math.cos(a)))
        foot = V((0.76, 0, 0)) + way * 0.235
        fanes.append(pipe([V((1.04, 0, 0)) + way * 0.20, V((0.92, 0, 0)) + way * 0.205, foot], [0.050, 0.048, 0.040], None, "4fa84a", 5))
        lean = 1.02
        # Dans le plan de la feuille : X le long de la hampe, Y l'écart. Tournée comme une pale, elle se voit de partout.
        out_ = V((-math.cos(lean), 0, 0)) + way * math.sin(lean)
        flat_ = Matrix.Rotation(0.95, 3, out_) @ (V((math.sin(lean), 0, 0)) + way * math.cos(lean))
        side = out_.cross(flat_)
        m = Matrix((-out_, flat_, side)).transposed()
        fanes.append(fin(feuille(0.80, 0.30, 3), 0.07, "fane", at=foot - out_ * 0.03, turn=m, flip=(True, False)))
    def racine(zone, at, size, n=12, long=1.0):
        """Une carotte et sa pointe taillée ; at : son collet."""
        x, z = at
        body = [(0.0, 0.18), (0.04, 0.42), (0.20, 0.60), (0.55, 0.67), (1.00, 0.62), (1.42, 0.50), (1.72, 0.39)]
        p = Pod([(x + a * size * long, z, q * size, q * size, q * size) for a, q in body], n, 2)
        skin_ = p.mesh(zone, caps=(True, False))
        # Le bord de la peau, laissé en dents par le couteau.
        for v in skin_.data.vertices:
            if v.co.x > x + 1.70 * size * long:
                v.co.x += 0.075 * size * (1 if round(math.atan2(v.co.y, v.co.z - z) / (TAU / n)) % 2 else -0.6)
        tip = turned([(x + 1.60 * size * long, 0.372 * size), (x + 2.12 * size * long, 0.25 * size), (x + 2.72 * size * long, 0.0)], (0, 0, z), "chair", n=8, flat=True, wrap=4)
        return skin_, tip
    skin_, tip = racine("carotte", (0.98, 0), 1.0)
    corps += [skin_, tip]
    if top:
        # Le collet, serti d'or.
        corps.append(turned([(0.90, 0.17), (0.90, 0.36), (0.96, 0.47), (1.06, 0.56), (1.15, 0.61), (1.19, 0.57), (1.17, 0.40)], (0, 0, 0), "or", n=12))
    made = [group("Corps", corps), group("Fanes", fanes)]
    out("lance_max" if top else "lance", made)


# --- L'arc --------------------------------------------------------------------------------------

def os_(name, base, dark, light, w=128, h=24, joints=10):
    """Des vertèbres : un trait à chaque joint."""
    a = A.add(name, Art(w, h, base))
    t = (a.x / w * joints) % 1.0
    a.put((t < 0.09) | (t > 0.93), mix(base, dark, 0.7))
    return a


def arc(top=False):
    name = "arc_max" if top else "arc"
    start(name)
    JOINTS = 6
    if top:
        bone, shade, light = "35508f", "1c2c5e", "7fa8e8"
        os_("os", bone, shade, light)
        cuir("cuir", "dfe8f6", "8fa2c8", "ffffff", 48, 24, 6)
        corde("corde", "a8ffd8", "6fe8bc", "f0fff8", 64, 12, 8)
        bois("bois", "cfd8ee", "9aa8cc", "ffffff", 96, 12, 4, 0)
        metal("acier", "8fffd0", "3cc8a0", "f0fff8", 32, 32)
        fl = nageoire("empenne", "8a5ae0", "5a34a8", "d0a8ff", "9affd8", 32, 24, 5)
    else:
        bone, shade, light = "f6ead0", "c2a67c", "fffcf2"
        os_("os", bone, shade, light)
        cuir("cuir", "8a3f34", "5c2624", "b8604a", 48, 24, 6, "f0d8a0")
        corde("corde", "f4ead0", "cdb488", "ffffff", 64, 12, 8)
        bois("bois", "c08a56", "93623a", "dcae78", 96, 12, 4, 0)
        metal("acier", "a9b6c0", "6c7886", "eaf2f6", 32, 32)
        nageoire("empenne", "d8483e", "9c2a30", "ff8a68", "fff0d6", 32, 24, 5)
    # Le crâne : une grande orbite ronde où quelque chose brille encore, une narine.
    a = Art(64, 48, bone)
    a = double(a)
    a.put(np.hypot(a.x - 64, a.y - 40) < 22, "2a2030" if not top else "0c1230")
    if top:
        a.put(np.hypot(a.x - 67, a.y - 40) < 12, "5affc0")
    a.put(np.hypot(a.x - 71, a.y - 32) < 6.5, "ffffff")
    a.put(np.hypot(a.x - 58, a.y - 50) < 3, "ffffff")
    a.put(np.hypot(a.x - 106, a.y - 38) < 3.5, "2a2030" if not top else "0c1230")
    A.add("crane", a)
    # La queue : cinq arêtes et leur voile.
    a = A.add("queue", Art(48, 48, "7fb8b0" if not top else "6a48d0"))
    u, v = a.x / 48, (a.y - 24) / 24
    t = np.abs(((np.arctan2(v, u + 0.10) / 1.25 + 1) * 3.0) % 1.0 - 0.5)
    if top:
        a.put((u + 0.15 * np.sin(v * 9) > 0.55), "3fd8a8")
        a.put((u + 0.15 * np.sin(v * 9) > 0.80), "a8ffd8")
    a.put(t < 0.17, light)
    # Un bras : il recule en s'écartant, puis se retourne vers l'avant.
    reach = 2.25 if top else 2.12
    def bras(u):
        k = abs(u)
        return V((0.78 - 1.75 * k ** 2 + 0.42 * k ** 6, 0, u * reach))
    corps, extra, voiles = [], [], []
    for sgn in (1, -1):
        # Quatre anneaux par vertèbre : serrée aux joints, renflée au milieu. L'image suit. En haut, elle part de l'anneau.
        start_ = 0.29 if sgn > 0 else 0.06
        rows = []
        for i in range(JOINTS):
            for part, q in ((0.04, 0.84), (0.28, 1.14), (0.74, 1.14), (0.96, 0.84)):
                p = bras(sgn * (start_ + (0.96 - start_) * (i + part) / JOINTS))
                r = (0.175 - 0.075 * i / JOINTS) * q
                rows.append((p.x, p.z, r, r, r * 0.92))
        limb_ = Pod(rows, 7)
        corps.append(limb_.mesh("os"))
        tips = []
        for i in range(4):
            u = sgn * ((0.38 if sgn > 0 else 0.31) + (0.135 if sgn > 0 else 0.150) * i)
            foot = bras(u)
            along = (bras(u + sgn * 0.02) - foot).normalized()
            front = V((-along.z, 0, along.x)) * -sgn
            if front.x < 0:
                front = -front
            long = (0.58 if top else 0.50) - 0.08 * i
            for y in (-1, 1):
                a1 = foot + front * long * 0.45 + V((0, y * (0.17 - 0.015 * i), 0)) + along * 0.02
                a2 = foot + front * long * 0.98 + V((0, y * (0.13 - 0.015 * i), 0)) + along * (0.26 - 0.02 * i)
                corps.append(pipe([foot + V((0, y * 0.05, 0)), a1, a2], [0.095, 0.085, 0.050], None, light if not top else "a8c8ff", 6, 2))
                if y > 0:
                    tips.append((foot, a1 * 1.0, a2 * 1.0))
        if top:
            # Le voile, tendu entre les côtes.
            rows_ = []
            for foot, a1, a2 in tips:
                flat = lambda p: V((p.x, 0, p.z))
                rows_.append([flat(foot), flat(foot.lerp(a1, 0.9)), flat(a2) * 0.97 + flat(foot) * 0.03])
            rings = []
            for p, q in zip(rows_, rows_[1:]):
                rings.append(p)
                mid = [(x + y) / 2 for x, y in zip(p, q)]
                mid[2] = mid[2].lerp(mid[1], 0.30)
                rings.append(mid)
            rings.append(rows_[-1])
            if "voile" not in A.zones:
                a = A.add("voile", Art(48, 32, "4a34b0"))
                w_ = 3 * np.sin(a.x / 48 * TAU * 2)
                a.put(a.y + w_ > 9, "3a78d0")
                a.put(a.y + w_ > 15, "34c0a0")
                a.put(a.y + w_ > 21, "7affb8")
                a.put(a.y + w_ > 27, "e0ffe8")
                a.tone(a.x % 12 < 1, 0.8)
            voiles.append(sheet(rings, "voile", us=[i / (len(rings) - 1) for i in range(len(rings))], vs=[0, 0.5, 1, 1], caps=(False, False), closed=False))
    # Le crâne, au bout du haut : il regarde devant, la gueule entrouverte.
    neck, up = bras(0.93), (bras(0.96) - bras(0.90)).normalized()
    snout = (up * 0.62 + V((0.80, 0, 0.28))).normalized()
    p = lambda a_, z=0.0: neck + up * min(a_, 0.22) + snout * max(0.0, a_ - 0.22) + V((-snout.z, 0, snout.x)) * z
    def row(a_, z, hi, lo, half):
        q = p(a_, z)
        return (q.x, q.z, hi, lo, half)
    skull = Pod([row(-0.06, 0, 0.10, 0.10, 0.10), row(0.08, 0.05, 0.40, 0.29, 0.34), row(0.34, 0.09, 0.52, 0.31, 0.44), row(0.62, 0.07, 0.43, 0.21, 0.36), row(0.88, 0.02, 0.25, 0.13, 0.21), row(1.04, -0.02, 0.07, 0.06, 0.07)], 10, 2)
    corps.append(skull.mesh("crane"))
    jaw = Pod([row(0.14, -0.14, 0.10, 0.10, 0.20), row(0.42, -0.32, 0.08, 0.10, 0.23), row(0.72, -0.34, 0.06, 0.09, 0.18), row(0.96, -0.24, 0.04, 0.04, 0.07)], 8, 2)
    corps.append(jaw.mesh(None, light if not top else "a8c8ff"))
    down = V((snout.z, 0, -snout.x))
    for k in range(2):
        for y in (-1, 1):
            corps.append(cone(p(0.62 + 0.20 * k, -0.075 + 0.016 * k) + V((0, y * (0.22 - 0.06 * k), 0)), down, 0.070, 0.120, "ffffff", sides=6))
    if top:
        # Des andouillers de corail givré sur la nuque.
        for y in (-1, 1):
            root_ = p(0.28, 0.28) + V((0, y * 0.10, 0))
            bend_ = root_ + up * 0.36 + V((-0.18, y * 0.20, 0.07))
            end = root_ + up * 0.74 + V((-0.04, y * 0.32, 0.22))
            extra.append(pipe([root_, bend_, end], [0.085, 0.068, 0.020], None, "a8ffd8", 5, 3))
            extra.append(pipe([bend_, bend_ + V((-0.30, y * 0.12, 0.16))], [0.060, 0.016], None, "a8ffd8", 5))
    # La queue, au bout du bas.
    tail, low = bras(-0.95), (bras(-0.97) - bras(-0.90)).normalized()
    k = 1.25 if top else 1.0
    m = Matrix((low, V((0, 1, 0)), low.cross(V((0, 1, 0))))).transposed()
    shape = [(-0.06, -0.09), (0.18, -0.22), (0.50, -0.50), (0.74, -0.56), (0.62, -0.26), (0.46, 0.0), (0.62, 0.26), (0.74, 0.56), (0.50, 0.50), (0.18, 0.22), (-0.06, 0.09)]
    corps.append(fin([(x * k, z * k) for x, z in shape], 0.10, "queue", at=tail, turn=m))
    # La poignée, avec son repose-flèche.
    q = [bras(u) for u in (-0.19, -0.17, -0.10, 0.0, 0.055, 0.075)]
    sizes = [0.17, 0.215, 0.195, 0.205, 0.215, 0.18]
    corps.append(Pod([(c.x, c.z, r, r, r * 0.95) for c, r in zip(q, sizes)], 10).mesh("cuir"))
    for u in (-0.185, 0.065):
        c, d = bras(u), (bras(u + 0.02) - bras(u)).normalized()
        corps.append(Pod([(c.x - d.x * 0.045, c.z - d.z * 0.045, 0.20, 0.20, 0.19), (c.x - d.x * 0.03, c.z - d.z * 0.03, 0.245, 0.245, 0.23), (c.x + d.x * 0.03, c.z + d.z * 0.03, 0.245, 0.245, 0.23), (c.x + d.x * 0.045, c.z + d.z * 0.045, 0.20, 0.20, 0.19)], 10).mesh(None, "e6bf62" if not top else "eef4ff"))
    LINE = 0.43
    # L'anneau que la flèche traverse, serti entre la poignée et la première vertèbre.
    eye = bras(LINE / reach)
    corps.append(pipe([V((eye.x, 0.215 * math.sin(TAU * k / 12), LINE + 0.215 * math.cos(TAU * k / 12))) for k in range(13)], 0.075, None, "e6bf62" if not top else "eef4ff", 6))
    # La corde : un brin par moitié, posé à son attache ; il pivote et s'allonge quand on bande (tools/armes.gd).
    ends = [bras(0.885), bras(-0.915)]
    ends = [e + V((-0.10, 0, 0)) for e in ends]
    nock = V((ends[0].x + (ends[1].x - ends[0].x) * (ends[0].z - LINE) / (ends[0].z - ends[1].z), 0, LINE))
    cords = []
    for tag, e in zip(("CordeH", "CordeB"), ends):
        cords.append(group(tag, [pipe([e, nock], 0.045, "corde", sides=5),
            pipe([e.lerp(nock, 0.80), nock], 0.060, None, "a8322e" if not top else "ffffff", 6)], at=e))
        d = (nock - e).normalized()
        corps.append(pipe([e - d * 0.03 + V((0.13, -0.10, 0)), e - d * 0.02 + V((0, -0.09, 0)), e + V((-0.06, 0, 0)), e - d * 0.02 + V((0, 0.09, 0)), e - d * 0.03 + V((0.13, 0.10, 0))], 0.034, "corde", sides=5, fine=2))
    # La flèche, le talon sur la corde.
    n = nock
    shot = [pipe([n + V((x, 0, 0)) for x in (0.02, 0.35, 1.2, 2.6, 3.05)], 0.058, "bois", sides=6),
        fin([(-0.05, 0.085), (0.12, 0.095), (0.20, 0.05), (0.20, -0.05), (0.12, -0.095), (-0.05, -0.085), (-0.05, -0.045), (0.04, -0.03), (0.04, 0.03), (-0.05, 0.045)], 0.11, None, "2a2530" if not top else "ffffff", at=n)]
    for x in (0.20, 0.98, 2.86):
        shot.append(turned([(x, 0.05), (x + 0.015, 0.084), (x + 0.10, 0.084), (x + 0.115, 0.05)], (0, 0, n.z), None, "e8c25a" if not top else "8affd0", n=8))
    for k_ in range(3):
        a_ = TAU * k_ / 3 + math.pi / 2
        way = V((0, math.cos(a_), math.sin(a_)))
        m = Matrix((V((1, 0, 0)), way.cross(V((1, 0, 0))), way)).transposed()
        big = 1.25 if top else 1.0
        shot.append(fin([(0.34, 0.04), (0.18, 0.26 * big), (0.14, 0.36 * big), (0.42, 0.34 * big), (0.72, 0.20 * big), (0.98, 0.04)], 0.035, "empenne", at=n, turn=m, flip=(False, False)))
    # La pointe : une lame à deux ardillons, et son arête au milieu.
    head = [(2.98, 0.08), (2.84, 0.25), (2.90, 0.31), (3.06, 0.29), (3.52, 0.05), (3.56, 0.0), (3.52, -0.05), (3.06, -0.29), (2.90, -0.31), (2.84, -0.25), (2.98, -0.08)]
    if top:
        head = [(2.96, 0.10), (2.70, 0.34), (2.78, 0.41), (3.04, 0.37), (3.72, 0.06), (3.78, 0.0), (3.72, -0.06), (3.04, -0.37), (2.78, -0.41), (2.70, -0.34), (2.96, -0.10)]
    shot.append(fin(head, 0.12, "acier", at=n))
    m = Matrix.Rotation(math.pi / 2, 3, "X")
    shot.append(fin([(x, z * 0.62) for x, z in head], 0.085, "acier", at=n, turn=m))
    made = [group("Corps", corps), *cords, group("Fleche", shot, at=n)]
    if top:
        made += [group("Lueur", extra), s.group("Voile", voiles)]
    out(name, made)
    print("CORDE", name, [tuple(round(c, 4) for c in e) for e in ends], tuple(round(c, 4) for c in nock))


# --- Le Crache-Bulle ---------------------------------------------------------------------------

def place(pod, x):
    """La part de longueur où ce corps passe par x."""
    return min((i / 200 for i in range(201)), key=lambda u: abs(pod.frame(u)[0].x - x))



def pistolet(top=False):
    name = "pistolet_max" if top else "pistolet"
    start(name)
    if top:
        back, deep, belly, edge = "5e3f96", "43297a", "b9f23c", "6fae22"
        spot, halo_, blush = "c8ff4a", "5fae2a", "e8ff9a"
        bois("bois", "544a70", "3a3254", "", 64, 32, 3, 1)
        metal("laiton", "5c5878", "", "9c98bc", 48, 24)
        nageoire("nageoire", "4a2a78", "2a1648", "b9f23c", "b9f23c")
        lips = ("7a3ab0", "4d1f7c", "b478e8")
    else:
        back, deep, belly, edge = "f4b236", "d98a24", "fff3d0", "e8a04a"
        spot, halo_, blush = "8f4e26", "cf8428", "f79a78"
        bois("bois", "b98250", "8a5a34", "d8a872", 64, 32, 3, 1)
        metal("laiton", "e2b04a", "a8742a", "fff0b0", 48, 24)
        nageoire("nageoire", "e8803a", "b4551f", "ffc070", "fff0c8")
        lips = ("ef8398", "bf4d68", "ffc0c8")
    # La robe : un dos, un ventre clair, des joues roses. L'œil est dessiné dessus.
    body = Pod([(-0.98, 0.10, 0.10, 0.10, 0.10), (-0.86, 0.10, 0.36, 0.34, 0.36), (-0.55, 0.11, 0.66, 0.62, 0.68), (-0.10, 0.12, 0.81, 0.74, 0.85), (0.32, 0.10, 0.73, 0.68, 0.78), (0.64, 0.07, 0.52, 0.50, 0.56), (0.86, 0.05, 0.30, 0.30, 0.32)], 16, 2)
    a = Art(128, 96, back)
    a.put(a.y > 60 + 2.0 * np.sin(a.x / 128 * TAU * 4), belly)
    a = double(a)
    a.put(np.hypot((a.x - 214) / 1.35, a.y - 116) < 12, blush)
    regard(a, body, 0.36, 0.37, 0.28, halo=None if not top else "c8ff4a", iris=None if not top else "4a8a18", ink="3b3134" if not top else "1c1024", white="fffdf6" if not top else "f4ffd0")
    A.add("robe", a)
    b_ = A.add("levres", Art(64, 16, lips[0]))
    b_.put(b_.x < 14, lips[1])
    b_.put((b_.x > 26) & (b_.x < 34), lips[2])
    # Un piquant : la couleur de la peau au pied, claire à la pointe.
    for tag, foot in (("pique", deep), ("pique_ventre", "f0dcb4" if not top else "8fc92e")):
        q_ = A.add(tag, Art(16, 4, "fff6dc" if not top else "f0ffb0"))
        q_.put(q_.x < 5, foot)
    f = A.add("savon", Art(24, 24, "bfeaf2" if not top else "b9f23c"))
    q = (f.x + f.y * 0.7 + 3 * np.sin(f.y / 4)) % 18
    f.put(q < 5, "f7c6e6" if not top else "7ad02a")
    f.put((q >= 5) & (q < 9), "fff6d0" if not top else "e8ff9a")
    f.put(f.disc(8, 7, 2.6), "ffffff")
    corps, lueur = [], []
    corps.append(body.mesh("robe"))
    # Les piquants, en rangs, couchés vers la queue ; jamais sur le visage, les nageoires ou la main.
    for i in range(4):
        for j in range(5):
            x, t = -0.68 + 0.33 * i, 0.12 + 0.20 * j + 0.10 * (i % 2)
            if t > 0.99 or (x > -0.10 and t < 0.76) or (-0.60 < x < -0.10 and 0.50 < t < 0.70) or x > 0.52 or (abs(x + 0.02) < 0.27 and 0.42 < t < 0.76) or (t > 0.76 and -0.55 < x < 0.50) or (top and t < 0.22):
                continue
            for y in (-1, 1):
                u = place(body, x)
                long = (0.34 if not top else 0.38) * (1.0 if t < 0.6 else 0.7)
                n_ = body.normal(u, t * y)
                at = body.at(u, t * y)
                if top:
                    (lueur if t < 0.6 else corps).append(cone(at, n_, 0.145, long, None, "pique" if t < 0.6 else "pique_ventre", 7, (-0.10, 0, 0), 0.03))
                else:
                    corps.append(cone(at, n_, 0.145, long, None, "pique" if t < 0.6 else "pique_ventre", 7, (-0.12, 0, 0), 0.03))
    if not top:
        # Sur l'arête du dos, devant la voile.
        u = place(body, 0.16)
        corps.append(cone(body.at(u, 0), body.normal(u, 0), 0.145, 0.34, None, "pique", 7, (-0.12, 0, 0), 0.03))
    # Les nageoires.
    for y in (-1, 1):
        way = V((-0.80, 0.58 * y, 0.05)).normalized()
        m = Matrix((-way, V((0, 0, 1)).cross(-way), V((0, 0, 1)))).transposed()
        corps.append(fin([(0.10, -0.13), (-0.42, -0.30), (-0.58, -0.10), (-0.50, 0.04), (-0.60, 0.20), (-0.36, 0.30), (0.10, 0.14)], 0.07, "nageoire", at=body.at(place(body, -0.02), 0.52 * y, -0.05), turn=m, flip=(True, False)))
    tail = Pod([(-1.20, 0.12, 0.13, 0.13, 0.08), (-1.05, 0.11, 0.17, 0.17, 0.13), (-0.84, 0.10, 0.26, 0.26, 0.24)], 10)
    corps.append(tail.mesh(None, deep))
    corps.append(fin([(-1.08, 0.02), (-1.42, -0.32), (-1.74, -0.46), (-1.58, -0.12), (-1.38, 0.12), (-1.58, 0.36), (-1.74, 0.70), (-1.42, 0.56), (-1.08, 0.22)], 0.09, "nageoire", flip=(True, False)))
    if not top:
        corps.append(fin([(0.02, 0.84), (-0.30, 1.22), (-0.58, 1.34), (-0.56, 1.12), (-0.74, 1.02), (-0.66, 0.86), (-0.74, 0.62), (-0.40, 0.70)], 0.09, "nageoire", flip=(True, False)))
    # La bouche en cœur, serrée sur le cornet à bulles.
    corps.append(turned([(0.74, 0.24), (0.78, 0.40), (0.90, 0.45), (1.02, 0.39), (1.06, 0.28), (0.98, 0.15)], (0, 0, 0.05), "levres", n=14, squash=1.12 if top else 1.0))
    def cornet(z, k, x=0.0):
        corps.append(turned([(0.92 + x, 0.17 * k), (1.34 + x, 0.17 * k), (1.36 + x, 0.22 * k), (1.45 + x, 0.22 * k), (1.47 + x, 0.17 * k), (1.62 + x, 0.19 * k), (1.80 + x, 0.33 * k), (1.90 + x, 0.40 * k), (1.95 + x, 0.40 * k), (1.95 + x, 0.35 * k), (1.84 + x, 0.27 * k)], (0, 0, z), "laiton", n=14))
        film = globe((0, 0, 0), 1.0, (1, 0, 0), "savon", u=12, v=6)
        film.data.transform(Matrix.Translation((1.87 + x, 0, z)) @ Matrix.Diagonal((0.05, 0.325 * k, 0.325 * k, 1)))
        lueur.append(film) if top else corps.append(film)
    if top:
        # Deux cornets, une bulle chacun, et la cuve qui les nourrit.
        cornet(0.31, 0.72)
        cornet(-0.21, 0.72)
        a = A.add("cuve", Art(64, 32, "8fd42a"))
        a.put(a.y < 9, "e8ffc0")
        a.put((a.y >= 9) & (a.y < 11), "ffffff")
        for x, y, r in ((10, 20, 3), (22, 15, 2), (30, 24, 3.4), (43, 18, 2.4), (52, 25, 2), (56, 15, 2.6), (17, 27, 1.8)):
            a.put(a.disc(x, y, r), "d8ff7a")
            a.put(a.disc(x - 0.8, y - 0.8, r * 0.4), "ffffff")
        a = A.add("danger", Art(32, 32, "ffc62e"))
        a.put((a.x + a.y) % 16 < 8, "3a3148")
        z = 1.05
        lueur.append(turned([(-0.62, 0.255), (0.34, 0.255)], (0, 0, z), "cuve", n=12))
        for x, w in ((-0.66, 1), (0.38, -1)):
            corps.append(turned([(x - 0.13 * w, 0.0), (x - 0.13 * w, 0.18), (x - 0.06 * w, 0.31), (x + 0.10 * w, 0.31), (x + 0.10 * w, 0.24)], (0, 0, z), "danger", n=12))
        corps.append(turned([(-0.19, 0.25), (-0.19, 0.29), (-0.09, 0.29), (-0.09, 0.25)], (0, 0, z), "laiton", n=12))
        corps.append(Pod([(-0.14, 0.70, 0.12, 0.12, 0.34), (-0.14, 0.96, 0.10, 0.10, 0.20)], 8).mesh("laiton"))
        hose = [(0.46, 0, z), (0.78, 0, z + 0.02), (1.06, 0, 0.92), (1.20, 0, 0.62), (1.22, 0, 0.40)]
        corps.append(pipe(hose, 0.075, None, "1c1824", 7, 4))
        for i in range(3):
            q = smooth(hose, 4)[4 + 4 * i]
            corps.append(ball(q, (0.10, 0.10, 0.10), "b9f23c", u=8, v=5))
    else:
        cornet(0.05, 1.0)
    corps += poignee(-0.30, -0.56, "bois", "laiton", "7a4c2c" if not top else "3a3254")
    made = [group("Corps", corps)]
    if lueur:
        made.append(group("Lueur", lueur))
    out(name, made)


# --- Le Grand Sourire --------------------------------------------------------------------------

def dent(at, along, way, w, h, color="fffaf0"):
    """Une dent : un triangle épais, un peu couché vers la gorge."""
    x, z = V(along).normalized(), -V(way).normalized()
    y = z.cross(x).normalized()
    x = y.cross(z)
    return fin([(-w, 0.05), (w, 0.05), (0.62 * w, -0.55 * h), (0.02 * w, -h), (-0.18 * w, -h), (-0.72 * w, -0.55 * h)], 0.075, None, color, at=at, turn=Matrix((x, y, z)).transposed())


def harpon(top=False):
    name = "harpon_max" if top else "harpon"
    start(name)
    if top:
        hide, deep, light, belly, shade = "2b6a78", "1d4a58", "2f6a76", "56b0ac", "3b8c8c"
        glow = "8affd8"
        gum, throat = "2c6a74", "0d1c26"
        bois("bois", "4a5070", "343852", "", 96, 32, 7)
        metal("acier", "8affd8", "3ab8a0", "f0fffa", 64, 16)
        metal("laiton", "5b7486", "33475a", "b8d8e0", 48, 24)
        nageoire("nageoire", "2b6a78", "1d4a58", "3fae9c", "8affd8")
        tooth = "e0fff2"
    else:
        hide, deep, light, belly, shade = "4a7ea8", "2f5a82", "6fa2c8", "f0f2ec", "c3ccd0"
        gum, throat = "d8606e", "6b1f30"
        bois("bois", "b98250", "8a5a34", "d8a872", 96, 32, 7)
        metal("acier", "b4c0ca", "74828f", "f2f7fa", 64, 16)
        metal("laiton", "dba844", "9c6a26", "ffe9a0", 48, 24)
        nageoire("nageoire", "44759c", "2f5a82", "6fa2c8", None)
        tooth = "fffaf0"
    corde("corde", "e8d3a2", "a5834e", "fff4d2", 64, 12, 8)
    bois("hampe", "c99a62" if not top else "3ab8a0", "8f6236" if not top else "2a8a7c", "", 64, 16, 2)
    # La peau du crâne : le dos bleu, la lèvre blanche, puis la gencive et le palais, dessous.
    a = Art(160, 96, hide)
    lip = 50 + 1.6 * np.sin(a.x / 160 * TAU * 6) - 5.0 * np.clip((60 - a.x) / 60, 0, 1)
    a.put(a.y > lip, belly)
    a.put((a.y > lip) & (a.y < lip + 2), shade)
    mouth = a.x > 62
    a.put((a.y > 60) & mouth, gum)
    a.put((a.y > 70) & mouth, throat)
    a.put((a.y > 88) & ~mouth, shade)
    for k in range(3):
        x = 34 + 8 * k
        a.put((np.abs(a.x - x - 0.010 * (a.y - 38) ** 2) < 1.4) & (a.y > 28 - k) & (a.y < 48), deep if not top else glow)
    if top:
        # Son squelette luit à travers la peau : vertèbres, côtes et boîte du crâne.
        for k in range(5):
            x = 3 + 7 * k
            a.put(a.box(x, 5, 5, 6), glow)
            a.put((np.abs(a.x - x - 1 + 0.004 * (a.y - 10) ** 2) < 1.0) & (a.y > 10) & (a.y < 34 - k), glow)
        a.put((np.abs(a.y - 43 - 1.0 * np.sin(a.x / 6)) < 1.3) & (a.x > 66) & (a.x < 148), glow)
        for x in (74, 86, 98, 110, 122, 134):
            a.put(a.box(x, 40, 2, 8), glow)
    else:
        # Un pansement : on ne sourit pas à tout le monde sans risque.
        q, w_ = (a.x - 74) * 0.80 + (a.y - 24) * 0.60, (a.y - 24) * 0.80 - (a.x - 74) * 0.60
        a.put((np.abs(q) < 12.5) & (np.abs(w_) < 5), "d89a6a")
        a.put((np.abs(q) < 11.5) & (np.abs(w_) < 4), "f2c294")
        a.put((np.abs(q) < 4) & (np.abs(w_) < 4), "fff0d8")
        # Et les joues roses.
    a.put(np.hypot((a.x - 149) / 1.5, a.y - 30) < 2.2, deep if not top else glow)
    skull = Pod([(-1.36, 0.06, 0.28, 0.30, 0.24), (-1.02, 0.12, 0.54, 0.50, 0.46), (-0.55, 0.18, 0.76, 0.62, 0.68), (-0.08, 0.21, 0.88, 0.40, 0.82), (0.42, 0.22, 0.88, 0.27, 0.84), (0.96, 0.22, 0.76, 0.23, 0.77), (1.46, 0.19, 0.56, 0.19, 0.62), (1.84, 0.15, 0.37, 0.15, 0.43), (2.06, 0.10, 0.16, 0.10, 0.19)], 16, 2)
    a = double(a)
    # L'œil : il se croit terrible.
    if top:
        regard(a, skull, 0.92, 0.29, 0.25, (0.30, hide), 0.34, ink="0d1c26", white="8affd8", halo=glow, shine="ffffff")
    else:
        regard(a, skull, 0.92, 0.29, 0.25, (0.30, hide), 0.30)
        a.put(np.hypot((a.x - 180) / 1.4, a.y - 88) < 10, "f08a9c")
    A.add("peau", a)
    a = A.add("machoire", Art(96, 48, belly))
    a.put(a.y < 15, gum)
    a.put(a.y < 9, throat)
    a.put((a.y >= 15) & (a.y < 17), shade)
    a.put(a.y > 38, shade)
    if top:
        a.put((np.abs(a.y - 24) < 1.4) & (a.x > 16), glow)
        for x in range(22, 92, 11):
            a.put(a.box(x, 21, 2, 7), glow)
    corps, lueur = [], []
    corps.append(skull.mesh("peau"))
    jaw = Pod([(-0.78, -0.24, 0.20, 0.24, 0.46), (-0.30, -0.42, 0.14, 0.26, 0.62), (0.30, -0.63, 0.10, 0.22, 0.60), (0.84, -0.72, 0.09, 0.18, 0.46), (1.24, -0.71, 0.08, 0.14, 0.28), (1.44, -0.66, 0.04, 0.05, 0.09)], 12, 2)
    corps.append(jaw.mesh("machoire"))
    # Le fond de la gorge.
    corps.append(Pod([(-0.80, -0.20, 0.20, 0.20, 0.40), (-0.20, -0.24, 0.30, 0.30, 0.58), (0.10, -0.27, 0.24, 0.24, 0.52), (0.22, -0.28, 0.12, 0.12, 0.30)], 10).mesh(None, throat))
    if not top:
        # La langue pend sur le côté, ravie.
        corps.append(Pod([(-0.30, -0.38, 0.06, 0.06, 0.26), (0.30, -0.50, 0.07, 0.06, 0.30), (0.85, -0.58, 0.07, 0.06, 0.27), (1.12, -0.58, 0.05, 0.05, 0.16)], 10, 2).mesh(None, "ff8fa4"))
    teeth = lueur if top else corps
    for y in (-1, 1):
        for i in range(6):
            x = 0.14 + 0.30 * i
            u = place(skull, x)
            along = skull.at(min(1, u + 0.02), 0.61 * y) - skull.at(u - 0.02, 0.61 * y)
            k = 0.85 + 0.35 * math.sin(math.pi * (i + 0.6) / 6)
            teeth.append(dent(skull.at(u, 0.61 * y, -0.02), along, (0, 0.10 * y, -1), 0.150 * k, 0.29 * k, tooth))
        for i in range(4):
            x = 0.26 + 0.28 * i
            u = place(jaw, x)
            along = jaw.at(min(1, u + 0.03), 0.30 * y) - jaw.at(u - 0.03, 0.30 * y)
            teeth.append(dent(jaw.at(u, 0.30 * y, -0.02), along, (0, 0.10 * y, 1), 0.125, 0.21, tooth))
    for y in (-0.12, 0.12):
        teeth.append(dent(V((1.86, y, 0.07)), (0, 1, 0), (0.1, 0, -1), 0.085, 0.19, tooth))
        teeth.append(dent(V((1.36, y * 0.9, -0.64)), (0, 1, 0), (0, 0, 1), 0.075, 0.16, tooth))
    # Les ailerons : une morsure dans le grand, les deux autres posés comme des ailes.
    crest = [(-0.02, 0.86), (-0.42, 1.44), (-0.72, 1.70), (-0.70, 1.42), (-0.62, 1.28), (-0.74, 1.20), (-0.68, 0.98), (-0.72, 0.72)]
    if top:
        crest = [(0.06, 0.90), (-0.34, 1.56), (-0.76, 1.96), (-0.70, 1.62), (-0.86, 1.62), (-0.74, 1.36), (-0.92, 1.26), (-0.78, 1.04), (-0.84, 0.66)]
        corps.append(fin([(-0.80, 0.66), (-1.12, 1.02), (-1.42, 1.18), (-1.32, 0.92), (-1.40, 0.76), (-1.28, 0.40)], 0.09, "nageoire", flip=(True, False)))
    corps.append(fin(crest, 0.12, "nageoire", flip=(True, False)))
    for y in (-1, 1):
        way = V((-0.72, 0.42 * y, -0.52)).normalized()
        up = V((-0.35, 0.25 * y, 0.80))
        up = (up - way * up.dot(way)).normalized()
        m = Matrix((-way, up.cross(-way), up)).transposed()
        corps.append(fin([(0.14, -0.20), (-0.40, -0.26), (-0.96, -0.12), (-0.78, 0.06), (-0.46, 0.28), (0.14, 0.30)], 0.09, "nageoire", at=skull.at(place(skull, -0.42), 0.60 * y, -0.04), turn=m, flip=(True, True)))
    # Le fût passe sous la mâchoire et porte le moulinet ; la crosse sort de la nuque, serrée d'une bague.
    corps.append(Pod([(-1.15, -0.30, 0.20, 0.18, 0.18), (-0.55, -0.62, 0.16, 0.16, 0.18), (0.20, -0.84, 0.12, 0.13, 0.17), (0.80, -0.93, 0.11, 0.11, 0.15), (1.02, -0.92, 0.07, 0.07, 0.10)], 10, 2, power=0.8).mesh("bois"))
    corps += crosse([(-2.42, -0.34, 0.44, 0.46, 0.25), (-2.05, -0.20, 0.32, 0.35, 0.22), (-1.65, -0.05, 0.26, 0.29, 0.21), (-1.18, 0.07, 0.33, 0.35, 0.27)], "bois", "7a4c2c" if not top else "8affd8")
    corps.append(Pod([(-1.45, 0.02, 0.27, 0.29, 0.22), (-1.43, 0.025, 0.33, 0.35, 0.28), (-1.31, 0.05, 0.35, 0.37, 0.30), (-1.29, 0.055, 0.29, 0.31, 0.25)], 12).mesh("laiton"))
    corps += poignee(-0.72, -0.66, "bois", "laiton", "7a4c2c" if not top else "343852", long=0.88)
    # Le moulinet : deux joues, la corde enroulée, une manivelle.
    R, X, Z = 0.36, 0.52, -1.30
    a = A.add("joue", Art(48, 48, "b4c0ca" if not top else "33475a"))
    a.put(~a.disc(24, 24, 20), "74828f" if not top else glow)
    a.put(a.disc(24, 24, 15) & ~a.disc(24, 24, 12), "f2f7fa" if not top else "5b7486")
    for k in range(6):
        a.put(a.disc(24 + 13.5 * math.cos(TAU * k / 6), 24 + 13.5 * math.sin(TAU * k / 6), 3.4), "3a4652" if not top else "0d1c26")
    a.put(a.disc(24, 24, 6), "dba844" if not top else glow)
    a.put(a.disc(23, 23, 3), "ffe9a0" if not top else "ffffff")
    for y in (-1, 1):
        disc_ = globe((0, 0, 0), 1.0, (0, y, 0), "joue", u=16, v=6)
        for v in disc_.data.vertices:
            v.co.y = max(-0.6, min(0.6, v.co.y * 3))
        disc_.data.transform(Matrix.Translation((X, 0.215 * y, Z)) @ Matrix.Diagonal((R, 0.055, R, 1)))
        corps.append(disc_)
        corps.append(fin([(X - 0.13, Z - 0.06), (X + 0.13, Z - 0.06), (X + 0.17, -0.88), (X - 0.17, -0.88)], 0.05, "laiton", at=(0, 0.150 * y, 0)))
    ribs = [(-0.19, 0.10)]
    for k in range(5):
        ribs += [(-0.165 + 0.066 * k, 0.245), (-0.132 + 0.066 * k, 0.285)]
    corps.append(turned(ribs + [(0.165, 0.245), (0.19, 0.10)], (X, 0, Z), "corde" if not top else "laiton", n=12, axis="y", wrap=4))
    corps.append(pipe([(X, -0.24, Z), (X, -0.33, Z), (X - 0.10, -0.35, Z - 0.22)], 0.045, "acier", sides=6))
    corps.append(pipe([(X - 0.10, -0.31, Z - 0.22), (X - 0.10, -0.37, Z - 0.22), (X - 0.10, -0.52, Z - 0.22), (X - 0.10, -0.56, Z - 0.22)], [0.05, 0.085, 0.095, 0.05], "bois", sides=8))
    corps.append(ring_x((1.00, 0, -1.00), 0.085, 0.035, "laiton"))
    # Le harpon, entre les dents ; sa corde le suit, du moulinet à son anneau.
    H = -0.27
    shot = [turned([(-0.05, 0.10), (0.0, 0.10), (0.02, 0.078), (2.66, 0.078)], (0, 0, H), "hampe", n=8, wrap=2, caps=(True, False)),
        turned([(2.52, 0.07), (2.55, 0.15), (2.70, 0.15), (2.73, 0.07)], (0, 0, H), "laiton", n=10)]
    if top:
        # Un trident, aux pointes claires.
        for z, x in ((0, 0.18), (0.36, 0), (-0.36, 0)):
            if z:
                shot.append(pipe([(2.66, 0, H), (2.74, 0, H + z * 0.75), (2.92, 0, H + z), (3.20, 0, H + z)], 0.070, "acier", sides=6, fine=2))
            else:
                shot.append(pipe([(2.66, 0, H), (3.35, 0, H)], 0.075, "acier", sides=6))
            shot.append(fin([(3.10 + x, 0.05), (2.98 + x, 0.20), (3.34 + x, 0.12), (3.78 + x, 0.0), (3.34 + x, -0.12), (2.98 + x, -0.20), (3.10 + x, -0.05)], 0.09, "acier", at=(0, 0, H + z)))
    else:
        blade = [(2.66, 0.10), (2.50, 0.32), (2.58, 0.41), (2.86, 0.37), (3.40, 0.06), (3.46, 0.0), (3.40, -0.06), (2.86, -0.37), (2.58, -0.41), (2.50, -0.32), (2.66, -0.10)]
        shot.append(fin(blade, 0.14, "acier", at=(0, 0, H)))
        shot.append(fin([(2.72, 0.12), (3.05, 0.17), (3.40, 0.0), (3.05, -0.17), (2.72, -0.12)], 0.14, "acier", at=(0, 0, H), turn=Matrix.Rotation(math.pi / 2, 3, "X")))
    line = [(X + 0.27, 0, Z + 0.10), (1.00, 0, -1.00), (1.42, 0, -0.98), (1.90, 0, -0.78), (2.14, 0, H - 0.14)]
    shot.append(ring_x((2.14, 0, H), 0.115, 0.036, "laiton"))
    if top:
        # Une chaîne : un maillon couché sur deux.
        way = smooth(line, 12)
        dist, last = [0.0], way[0]
        for p, q in zip(way, way[1:]):
            dist.append(dist[-1] + (q - p).length)
        count = 13
        for k in range(count):
            d = dist[-1] * (k + 0.5) / count
            i = next(i for i in range(len(dist) - 1) if dist[i + 1] >= d)
            p, along = way[i].lerp(way[i + 1], (d - dist[i]) / (dist[i + 1] - dist[i])), (way[i + 1] - way[i]).normalized()
            side = V((0, 1, 0)) if k % 2 else along.cross(V((0, 1, 0)))
            long = dist[-1] / count * 0.74
            shot.append(pipe([p + along * long * math.cos(TAU * j / 6) + side * 0.062 * math.sin(TAU * j / 6) for j in range(7)], 0.026, None, "9fd8d8" if k % 2 else "6fa8b0", 4))
    else:
        shot.append(pipe(line, 0.048, "corde", sides=6, fine=4, repeat=3))
        shot.append(ball((2.13, 0, H - 0.15), (0.075, 0.07, 0.085), "e8d3a2", u=8, v=5))
    made = [group("Corps", corps), group("Harpon", shot, at=(0, 0, H))]
    if lueur:
        made.append(group("Lueur", lueur))
    out(name, made)


def ring_x(at, r, thick, zone):
    """Un anneau traversé par le canon."""
    return pipe([V(at) + V((0, r * math.sin(TAU * k / 10), r * math.cos(TAU * k / 10))) for k in range(11)], thick, zone, sides=5)


# --- La Mitraill'Huître ------------------------------------------------------------------------

def huitre(top=False):
    name = "huitre_max" if top else "huitre"
    start(name)
    if top:
        shell, dark, light, edge = "4d3f86", "3a2d6a", "4a3a78", "f2c24a"
        flesh = ("35b0a4", "1f7a80", "8fe8d0")
        bois("bois", "efe6da", "c8b4a8", "ffffff", 96, 32, 9)
        metal("laiton", "f2bc44", "b0701e", "fff0a8", 48, 24)
        metal("acier", "54478c", "", "9c8ad8", 64, 24)
        metal("moteur", "f2bc44", "b0701e", "fff0a8", 64, 48)
        pearls = ("54478c", "f6c654")
    else:
        shell, dark, light, edge = "a893dc", "8c76c4", "c9b8ee", "fff6fa"
        flesh = ("f29ab4", "d8708e", "ffc6d0")
        bois("bois", "b98250", "8a5a34", "d8a872", 96, 32, 9)
        metal("laiton", "e2b04a", "a8742a", "fff0b0", 48, 24)
        metal("acier", "a9b6cc", "5d6876", "e6edf6", 64, 24)
        metal("moteur", "e2b04a", "a8742a", "fff0b0", 64, 48)
        pearls = ("fffaf2", "fffaf2")
    # Deux valves plates et pointues du talon, en lames empilées : chacune s'évase jusqu'à son bord, la suivante repart dessous.
    LAMES = (-1.22, -0.70, -0.26, 0.16, 1.08)
    XS = (-1.22, -1.00, -0.55, 0.0, 0.50, 0.85, 1.08)
    def valve(*rows):
        made = []
        for x0, x1 in zip(LAMES, LAMES[1:]):
            last = x1 == LAMES[-1]
            for q in (0.0, 0.45, 0.97) if not last else (0.0, 0.25, 0.50, 0.72, 0.88, 1.0):
                x = x0 + (x1 - x0) * q
                grow = 1 + 0.13 * q if not last else 1 + 0.13 * min(1, q * 1.4)
                z, up, low, half = (float(np.interp(x, XS, r)) for r in rows)
                made.append((x, z, up * grow, low * grow, half * grow))
        return Pod(made, 18)
    upper = valve((0.05, 0.09, 0.16, 0.25, 0.34, 0.40, 0.44), (0.07, 0.24, 0.46, 0.57, 0.52, 0.36, 0.10), (0.06, 0.09, 0.11, 0.12, 0.12, 0.11, 0.07), (0.13, 0.42, 0.78, 0.92, 0.88, 0.68, 0.26))
    lower = valve((-0.04, -0.07, -0.12, -0.18, -0.22, -0.24, -0.24), (0.06, 0.09, 0.11, 0.12, 0.12, 0.11, 0.07), (0.07, 0.22, 0.38, 0.44, 0.40, 0.28, 0.08), (0.13, 0.40, 0.75, 0.88, 0.84, 0.64, 0.24))
    tones = ("7a63b4", "8f78c8", "a48ddc", "b8a4ea") if not top else ("2c2058", "392b6c", "473782", "564598")
    for tag, low, pod in (("dessus", False, upper), ("dessous", True, lower)):
        a = Art(192, 128, tones[0])
        y_ = 127 - a.y if low else a.y
        # Le bord de chaque lame ondule en festons ; du talon au bord, la nacre gagne et la couleur s'éclaircit.
        lobe = 5.0 * np.abs(np.sin(y_ / 128 * TAU * 2.5 + 0.4))
        edges = [place(pod, x) * 192 for x in LAMES[1:-1]] + [400]
        first = np.zeros(a.x.shape)
        for k, e_ in enumerate(edges):
            on = (a.x + lobe >= first) & (a.x + lobe < e_)
            a.put(on, tones[k])
            # Des stries de croissance, puis l'ourlet clair au bord, et l'ombre qu'il jette sur la suivante.
            for d in (11,):
                a.put(on & (np.abs(e_ - (a.x + lobe) - d) < 1.0) & ((y_ + 7 * d) % 34 < 25), mix(tones[k], dark, 0.55))
            a.put(on & (e_ - (a.x + lobe) < 4), light)
            a.put((a.x + lobe >= e_) & (a.x + lobe < e_ + 5), dark)
            first = e_ + 5
        for x in (150, 163):
            a.put((np.abs(a.x + lobe - x) < 1.0) & (y_ < 60) & ((y_ + x) % 30 < 20) & (y_ < 18), mix(tones[3], dark, 0.55))
        a.put(y_ > 60 - 5 * np.abs(np.sin(a.x / 192 * TAU * 4)), edge)
        a.put(y_ > 73, "fbe6ee" if not top else "d8f4ec")
        a.put((y_ > 80) & ((a.x + 2 * y_) % 46 < 9), "e6d6f4" if not top else "b4e4dc")
        if top:
            # L'or qui recolle deux fêlures.
            for x0, y0, way in ((84, 0, -1), (46, 8, -1)):
                for k in range(26):
                    x, y = x0 + (0.5 * k + 2.0 * (abs(k % 12 - 6) - 3)) * way, y0 + 1.9 * k
                    a.put(a.disc(x, y if not low else 127 - y, 2.6), "f2bc44")
        if not low:
            regard(a, upper, 0.60, 0.33, 0.235, None if not top else (0.30, tones[3]), 0.0 if not top else -0.16, halo=None if not top else "f2bc44", iris=None if not top else "b0701e", look=0.20)
        A.add(tag, a)
    corps, lueur, canons = [], [], []
    HINGE = V((-1.10, 0, 0.02))
    corps += [upper.mesh("dessus"), lower.mesh("dessous")]
    # Le mollusque remplit tout l'espace entre les deux valves ; son volant dépasse, et il a les joues roses.
    a = A.add("chair", Art(64, 48, flesh[0]))
    a.put(np.hypot((a.x - 47) / 1.2, a.y - 23) < 5, flesh[1])
    body = Pod([(-0.98, 0.03, 0.08, 0.08, 0.30), (-0.55, 0.05, 0.22, 0.22, 0.76), (0.0, 0.07, 0.30, 0.30, 0.92), (0.50, 0.09, 0.36, 0.36, 0.84), (0.82, 0.10, 0.36, 0.36, 0.62), (0.98, 0.10, 0.28, 0.28, 0.40)], 14, 2)
    corps.append(body.mesh("chair"))
    for pod, t_ in ((upper, 0.60), (lower, 0.40)):
        for y in (-1, 1):
            # Le volant du manteau, froncé.
            line = [pod.at(0.14 + 0.80 * i / 10, t_ * y) + V((0, (-0.03 + 0.09 * (i % 2)) * y, 0.0)) for i in range(11)]
            corps.append(pipe(line, [0.05] + [0.095] * 5 + [0.05], None, flesh[2], 5))
    # Ce qui s'est installé dessus avec le temps : des balanes, et une étoile de mer.
    for x, t_, k in ((-0.42, -0.24, 1.0), (-0.24, -0.36, 0.72), (-0.50, 0.30, 0.8), (-0.16, 0.20, 1.05)):
        u = place(upper, x)
        n_ = upper.normal(u, t_)
        at = upper.at(u, t_, -0.02)
        turn = n_.to_track_quat("X", "Z").to_matrix()
        corps.append(turned([(0.0, 0.135 * k), (0.13 * k, 0.085 * k), (0.15 * k, 0.050 * k), (0.07 * k, 0.045 * k)], at, None, "f6ecdc" if not top else "f2bc44", n=7, turn=turn))
        corps.append(turned([(0.09 * k, 0.05 * k), (0.09 * k, 0.0)], at, None, "7a6078", n=7, turn=turn))
    u = place(lower, -0.22)
    n_ = lower.normal(u, -0.64)
    star = [(math.cos(TAU * k / 10 + 0.3) * (0.23 if k % 2 == 0 else 0.10), math.sin(TAU * k / 10 + 0.3) * (0.23 if k % 2 == 0 else 0.10)) for k in range(10)]
    corps.append(fin(star, 0.10, None, "ff8a5c" if not top else "fff0d8", at=lower.at(u, -0.64, 0.02), turn=basis(n_)))
    # La charnière, sa manivelle, la crosse.
    corps.append(turned([(-0.36, 0.0), (-0.36, 0.13), (-0.30, 0.19), (0.30, 0.19), (0.36, 0.13), (0.36, 0.0)], HINGE + V((0.03, 0, 0)), "laiton", n=12, axis="y", wrap=2))
    corps.append(pipe([HINGE + V((0.03, 0.34, 0)), HINGE + V((0.03, 0.46, 0)), HINGE + V((-0.10, 0.50, 0.26))], 0.048, "laiton", sides=6))
    corps.append(pipe([HINGE + V((-0.10, 0.44, 0.26)), HINGE + V((-0.10, 0.50, 0.26)), HINGE + V((-0.10, 0.68, 0.26)), HINGE + V((-0.10, 0.72, 0.26))], [0.05, 0.085, 0.09, 0.045], "bois", sides=8))
    corps.append(Pod([(-1.52, 0.02, 0.24, 0.24, 0.17), (-1.48, 0.02, 0.32, 0.32, 0.24), (-1.30, 0.02, 0.34, 0.34, 0.28), (-1.12, 0.02, 0.26, 0.26, 0.24)], 12).mesh("laiton"))
    # On la porte à deux mains, comme un seau trop lourd : une poignée en D derrière, une anse vissée sur la coquille.
    corps.append(pipe([(-1.44, 0, 0.20), (-1.80, 0, 0.30), (-2.02, 0, 0.24)], 0.075, "laiton", sides=7, fine=2))
    corps.append(pipe([(-1.44, 0, -0.16), (-1.80, 0, -0.28), (-2.02, 0, -0.24)], 0.075, "laiton", sides=7, fine=2))
    corps.append(turned([(-0.36, 0.0), (-0.36, 0.10), (-0.28, 0.13), (0.0, 0.155), (0.28, 0.13), (0.36, 0.10), (0.36, 0.0)], (-2.02, 0, 0.0), "bois", n=9, turn=s.rot(0, math.radians(-90), 0)))
    for x in (-0.70, 0.02) if not top else ():
        corps.append(pipe([(x, 0, 0.36), (x, 0, 1.06)], 0.075, "laiton", sides=7))
        corps.append(ball((x, 0, 1.06), (0.14, 0.14, 0.14), "e2b04a", u=8, v=6))
    if not top:
        corps.append(turned([(-0.34, 0.12), (-0.20, 0.15), (0.0, 0.165), (0.20, 0.15), (0.34, 0.12)], (-0.34, 0, 1.06), "bois", n=9))
    corps += poignee(-0.74, -0.42, "bois", "laiton", "7a4c2c" if not top else "f2bc44")
    # L'écrin à perles, boulonné sous la coquille, et le collier qui en sort pour nourrir la bête.
    a = A.add("ecrin", Art(48, 40, "a83a5a" if not top else "efe6da"))
    a.put(a.box(0, 0, 48, 5) | a.box(0, 35, 48, 5) | a.box(0, 0, 5, 40) | a.box(43, 0, 5, 40), "e2b04a" if not top else "f2bc44")
    a.put(a.box(0, 12, 48, 3), "e2b04a" if not top else "f2bc44")
    a.put(a.box(0, 15, 48, 1) | a.box(5, 34, 38, 1), "6d1f38" if not top else "b0701e")
    a.put(a.disc(24, 24, 5.5), "e2b04a" if not top else "f2bc44")
    a.put(a.disc(24, 24, 3.6), "fffaf2" if not top else "3b2c5e")
    a.put(a.disc(23, 23, 1.4), "ffffff")
    box = [(-0.04, -1.36), (0.66, -1.36), (0.74, -1.28), (0.74, -0.76), (0.66, -0.68), (-0.04, -0.68), (-0.12, -0.76), (-0.12, -1.28)]
    corps.append(fin(box, 0.86, "ecrin"))
    corps.append(Pod([(0.30, -0.63, 0.28, 0.28, 0.30), (0.30, -0.30, 0.22, 0.22, 0.22)], 8, power=0.7).mesh("laiton"))
    path = smooth([(0.66, -0.26, -0.98), (0.92, -0.32, -1.04), (1.14, -0.52, -0.98), (1.22, -0.76, -0.72), (1.12, -0.90, -0.40), (0.90, -0.90, -0.12), (0.62, -0.78, 0.04)], 8)
    dist = [0.0]
    for p, q in zip(path, path[1:]):
        dist.append(dist[-1] + (q - p).length)
    count = round(dist[-1] / 0.25)
    belt = []
    for k in range(count + 1):
        d = dist[-1] * k / count
        i = min(len(dist) - 2, next(i for i in range(len(dist) - 1) if dist[i + 1] >= d - 1e-6))
        p = path[i].lerp(path[i + 1], (d - dist[i]) / (dist[i + 1] - dist[i]))
        belt.append(ball(p, (0.138,) * 3, pearls[k % 2], u=8, v=5))
    corps += belt
    corps.append(turned([(-0.10, 0.12), (-0.10, 0.20), (0.06, 0.20), (0.06, 0.12)], (0.52, -0.70, 0.08), "laiton", n=10, turn=s.rot(0, 0, math.radians(-68)), caps=(True, True)))
    # Les canons, plantés dans un gros moteur de laiton entre les deux valves ; ils tournent d'un bloc.
    AX = V((0, 0, 0.12))
    corps.append(turned([(0.70, 0.30), (0.74, 0.48), (0.82, 0.56), (1.06, 0.56), (1.14, 0.50), (1.14, 0.12)], AX, "moteur", n=18))
    for k in range(8):
        a_ = TAU * (k + 0.5) / 8
        corps.append(ball(AX + V((0.94, 0.56 * math.cos(a_), 0.56 * math.sin(a_))), (0.055, 0.055, 0.055), "b8802e", u=6, v=4))
    count = 8 if top else 6
    far, r = (0.36, 0.120) if top else (0.33, 0.145)
    end = 2.20
    for k in range(count):
        a_ = TAU * k / count + math.pi / 2
        c = AX + V((0, far * math.cos(a_), far * math.sin(a_)))
        canons.append(turned([(1.10, r), (end - 0.02, r), (end, r * 0.80), (end - 0.16, r * 0.74)], c, "acier", n=8))
        canons.append(ball(c + V((end - 0.06, 0, 0)), (r * 0.80,) * 3, pearls[1], u=8, v=5))
    canons.append(turned([(1.10, 0.10), (end - 0.20, 0.10), (end - 0.10, 0.0)], AX, None, "3a3440" if not top else "f2bc44", n=6))
    for x, w in ((1.36, 0.14), (1.84, 0.18)):
        # Des disques pleins, aussi larges que le faisceau : les canons les traversent, sans jour autour.
        canons.append(turned([(x, 0.0), (x, far + r * 0.80), (x + 0.03, far + r * 1.32), (x + w, far + r * 1.32), (x + w + 0.03, far + r * 0.80), (x + w + 0.03, 0.0)], AX, "laiton", n=16))
    if top:
        # Pas d'anse : la reine porte sa couronne, une perle grosse comme un œuf au milieu.
        at = upper.at(place(upper, -0.16), 0) + V((0, 0, -0.06))
        turn = s.rot(-0.0, math.radians(-90) + 0.10, 0)
        corps.append(turned([(0.0, 0.34), (0.0, 0.42), (0.10, 0.44), (0.20, 0.42), (0.20, 0.34)], at, "laiton", n=14, turn=turn, wrap=2))
        up = turn @ V((1, 0, 0))
        for k in range(7):
            a_ = TAU * k / 7
            way = turn @ V((0, math.cos(a_), math.sin(a_)))
            corps.append(cone(at + up * 0.16 + way * 0.38, up + way * 0.25, 0.135, 0.34, "f2bc44", sides=6))
            corps.append(ball(at + up * 0.52 + way * 0.47, (0.065,) * 3, "8fe8d0" if k % 2 else "fff6ec", u=6, v=5))
        lueur.append(ball(at + up * 0.30, (0.31, 0.31, 0.31), "ffe9f6", u=12, v=9))
    made = [group("Corps", corps), group("Canons", canons, at=AX)]
    if lueur:
        made.append(group("Lueur", lueur))
    out(name, made)


# --- La Fishotgun ------------------------------------------------------------------------------

def koi(a, tint, rim, x0, x1, y1, r=8, high=None):
    """Des écailles en tuiles, celles de la tête par-dessus celles de la queue ; tint(x, y) : la couleur de chacune."""
    col, row = r * 1.15, r * 1.5
    x, i = x0, 0
    while x < x1:
        y = -row / 2 + (row / 2) * (i % 2)
        while y < y1:
            full = a.disc(x, y, r) & (a.x < x + r * 0.9)
            c = tint(x, y)
            a.put(full, rim(c) if callable(rim) else rim)
            a.put(a.disc(x + 2.0, y, r - 1.4) & full, c)
            if high:
                a.put(a.disc(x + 2.5, y - 1, r * 0.45) & full, high(c))
            y += row
        x, i = x + col, i + 1


def fusil(top=False):
    name = "fusil_max" if top else "fusil"
    start(name)
    if top:
        white, red, cream = "f8c23a", "c8302a", "ffe48a"
        rims = {white: "b06a14", red: "7a1418"}
        highs = {white: "ffe68a", red: "ee6a3a"}
        fins = ("e0462c", "96201e", "ffb24a", "ffe48a")
        bois("bois", "8c1f28", "5c1018", "c2443c", 96, 32, 11)
        metal("laiton", "f6c23c", "b0701a", "fff4b0", 64, 24)
        metal("acier", "f0b534", "a86a1a", "fff0a0", 96, 32)
        lips = ("ffd76a", "c8861e", "fff4c0")
    else:
        white, red, cream = "fff4e2", "ee5a2a", "ffe0b4"
        rims = {white: "d9b48c", red: "a83016"}
        highs = {white: "ffffff", red: "ff8a4a"}
        fins = ("ff9a44", "d8622a", "ffd08a", "fff0d8")
        bois("bois", "b98250", "8a5a34", "d8a872", 96, 32, 11)
        metal("laiton", "dfae48", "a06c28", "fff0a8", 64, 24)
        metal("acier", "9aaac0", "56626f", "dfe8f2", 96, 32)
        lips = ("f7a68c", "c8604a", "ffd4c0")
    # La robe : le blanc et les plaques rouges, écaille par écaille ; la tête est lisse, l'ouïe est la fenêtre d'éjection.
    W, HH = 224, 112
    a = Art(W, HH, white)
    spots = [(30, 8, 26), (66, 34, 17), (96, 4, 24), (128, 30, 18), (20, 48, 13), (104, 56, 9)] if not top else [(34, 2, 20), (78, 30, 11), (112, 0, 18), (134, 46, 10)]
    def tint(x, y):
        return red if any(math.hypot((x - sx) / 1.25, y - sy) < sr for sx, sy, sr in spots) else white
    koi(a, tint, lambda c: mix(c, rims[c], 0.45), -4, 156, 84, 15)
    a.put(a.y > 80 + 2 * np.sin(a.x / 9), cream)
    head = a.x > 150 - 0.012 * (a.y - 40) ** 2
    a.put(head, white)
    a.put(head & (a.y > 70), cream)
    a.put(head & (np.hypot((a.x - 176) / 1.35, a.y - 2) < 21), red)
    # L'opercule, cerné, avec son reflet.
    gill = a.x - 150 + 0.012 * (a.y - 40) ** 2
    a.put((np.abs(gill) < 2.2) & (a.y < 84), rims[red])
    body = Pod([(-1.72, -0.10, 0.25, 0.28, 0.17), (-1.35, -0.04, 0.35, 0.36, 0.27), (-0.85, 0.02, 0.55, 0.50, 0.44), (-0.30, 0.05, 0.71, 0.62, 0.57), (0.20, 0.05, 0.73, 0.64, 0.60), (0.62, 0.03, 0.62, 0.57, 0.55), (0.94, 0.01, 0.46, 0.46, 0.42), (1.12, 0.00, 0.36, 0.38, 0.32)], 16, 2)
    a = double(a)
    regard(a, body, 0.66, 0.36, 0.21, None if not top else (0.26, red), 0.0 if not top else 0.24)
    a.put(np.hypot((a.x - 400) / 1.3, a.y - 132) < 13, "ff9c84" if not top else "ee6a3a")
    A.add("robe", a)
    b_ = A.add("levres", Art(48, 16, lips[0]))
    b_.put(b_.x < 9, lips[1])
    b_.put((b_.x > 20) & (b_.x < 28), lips[2])
    b_.put(b_.x > 40, "7a1f24")
    # La pompe : des cannelures en travers.
    c_ = A.add("pompe", Art(60, 24, "b87a4c" if not top else "a8262e"))
    c_.put(c_.x % 12 < 3, "94603a" if not top else "7a1820")
    nageoire("voile", fins[0], fins[1], fins[2], fins[3], 64, 64, 8)
    a2 = A.add("crete", Art(96, 32, fins[0]))
    t = ((a2.x + a2.y * 0.7) / 96 * 10) % 1.0
    a2.put(t < 0.20, mix(fins[0], fins[1], 0.6))
    a2.put(a2.y < 4, fins[3])
    # La cartouche, à la fenêtre d'éjection.
    c_ = A.add("cartouche", Art(32, 12, "d8392e" if not top else "f6c23c"))
    c_.put(c_.x < 9, "e8c25a" if not top else "c8302a")
    corps, lueur, voiles = [], [], []
    # Un seul corps, de la bouche à la plaque de couche : la carpe a avalé le fusil, et sa queue est la crosse.
    corps.append(body.mesh("robe"))
    # La crosse, taillée dans la même ligne, et la queue qui la prend entre ses lobes.
    corps += crosse([(-2.68, -0.36, 0.46, 0.50, 0.25), (-2.36, -0.25, 0.35, 0.39, 0.21), (-2.02, -0.16, 0.27, 0.31, 0.19), (-1.62, -0.09, 0.27, 0.30, 0.19)], "bois", "7a4c2c" if not top else "f6c23c")
    corps.append(Pod([(-1.86, -0.13, 0.25, 0.28, 0.17), (-1.84, -0.125, 0.31, 0.34, 0.23), (-1.68, -0.10, 0.33, 0.36, 0.25), (-1.66, -0.095, 0.27, 0.30, 0.20)], 12).mesh("laiton"))
    big = 1.18 if top else 1.0
    for y in (-1, 1):
        for up in (1, -1):
            lobe = [(0.02, 0.0), (-0.22, 0.24), (-0.58, 0.50), (-1.02, 0.66), (-0.94, 0.44), (-1.06, 0.30), (-0.86, 0.17), (-0.90, 0.03), (-0.50, -0.02)]
            lobe = [(x * big, z * up * big) for x, z in lobe]
            # La crosse descend : le lobe du bas plonge avec elle, dessous, sans la traverser.
            foot = V((-1.76, 0.12 * y, 0.055 if up > 0 else -0.42))
            m = s.rot(-0.16 * y * up, 0.10 if up > 0 else -0.55, -0.04 * y)
            voiles.append(fin(lobe, 0.055, "voile", at=foot, turn=m, flip=(True, up < 0)))
    # La crête : elle suit le dos et sert de hausse.
    ridge = [(0.36, 0.60), (0.26, 0.90), (0.02, 1.10), (-0.14, 1.04), (-0.38, 1.14), (-0.52, 1.02), (-0.76, 1.02), (-0.88, 0.86), (-1.08, 0.80), (-1.16, 0.60), (-1.32, 0.50), (-1.36, 0.24), (-0.60, 0.40), (0.0, 0.55)]
    if top:
        ridge = [(0.02, 0.55), (-0.04, 0.88), (-0.24, 1.30), (-0.36, 1.06), (-0.58, 1.28), (-0.68, 0.96), (-0.90, 1.08), (-0.98, 0.78), (-1.20, 0.84), (-1.26, 0.54), (-1.50, 0.50), (-1.46, 0.20), (-0.60, 0.40), (0.0, 0.52)]
    corps.append(fin(ridge, 0.10, "crete", flip=(True, False)))
    # Les nageoires : deux ailes au flanc, deux petites sous le ventre.
    for y in (-1, 1):
        way = V((-0.84, 0.44 * y, -0.30)).normalized()
        up = V((-0.2, 0.42 * y, 0.85))
        up = (up - way * up.dot(way)).normalized()
        m = Matrix((-way, up.cross(-way), up)).transposed()
        corps.append(fin([(0.10, -0.12), (-0.36, -0.30), (-0.70, -0.24), (-0.62, -0.10), (-0.78, 0.02), (-0.62, 0.12), (-0.66, 0.24), (-0.34, 0.24), (0.10, 0.14)], 0.055, "voile", at=body.at(place(body, 0.16), 0.66 * y, -0.03), turn=m, flip=(True, True)))
    # La bouche ronde, serrée sur les deux tubes.
    lip_ = Pod([(1.04, 0, 0.32, 0.34, 0.28), (1.05, 0, 0.50, 0.52, 0.47), (1.18, 0, 0.59, 0.61, 0.56), (1.32, 0, 0.52, 0.54, 0.49), (1.36, 0, 0.38, 0.42, 0.35), (1.26, 0, 0.12, 0.12, 0.12)], 16)
    corps.append(lip_.mesh("levres", caps=(False, True)))
    # Les barbillons.
    for y in (-1, 1):
        if top:
            corps.append(pipe([(1.16, 0.44 * y, 0.10), (1.26, 0.64 * y, 0.04), (1.06, 0.80 * y, -0.08), (0.66, 0.92 * y, -0.12), (0.22, 1.00 * y, -0.30), (-0.16, 1.06 * y, -0.18), (-0.40, 1.10 * y, -0.26)], [0.070, 0.066, 0.060, 0.054, 0.044, 0.030, 0.006], None, "fff0c0", 5, 2))
        corps.append(pipe([(1.14, 0.36 * y, -0.20), (1.28, 0.52 * y, -0.40), (1.24, 0.58 * y, -0.66), (1.06, 0.54 * y, -0.80)], [0.066, 0.056, 0.044, 0.006], None, fins[2] if not top else "ffb24a", 5, 3))
        corps.append(pipe([(1.10, 0.33 * y, 0.02), (1.24, 0.54 * y, -0.06), (1.20, 0.62 * y, -0.24)], [0.050, 0.042, 0.006], None, fins[2] if not top else "ffb24a", 5, 2))
    if not top:
        # La cartouche qui attend sous l'ouïe, du côté droit.
        c = body.at(place(body, -0.36), -0.40, -0.045)
        corps.append(turned([(-0.21, 0.0), (-0.21, 0.095), (0.20, 0.095), (0.22, 0.0)], c, "cartouche", n=8, wrap=2, turn=s.rot(0, 0.06, 0.07)))
        corps.append(pipe([body.at(place(body, x), t, 0.0) for x, t in ((-0.59, -0.33), (-0.59, -0.47), (-0.13, -0.47), (-0.13, -0.33), (-0.59, -0.33))], 0.030, "laiton", sides=5))
    # Les tubes, la pompe, la bague et le guidon.
    B, M = 0.14, -0.27
    if top:
        for y in (-1, 1):
            corps.append(turned([(0.95, 0.19), (2.56, 0.19), (2.60, 0.23), (2.74, 0.25), (2.84, 0.31), (2.92, 0.31), (2.92, 0.23), (2.78, 0.165), (2.54, 0.16)], (0, 0.19 * y, B), "acier", n=12))
            corps.append(turned([(2.60, 0.165), (2.60, 0.0)], (0, 0.19 * y, B), None, "2a1014", n=12))
    else:
        corps.append(turned([(0.95, 0.25), (2.52, 0.25), (2.55, 0.31), (2.64, 0.35), (2.80, 0.35), (2.88, 0.30), (2.84, 0.21), (2.60, 0.20)], (0, 0, B), "acier", n=14))
        corps.append(turned([(2.62, 0.205), (2.62, 0.0)], (0, 0, B), None, "2a2030", n=14))
    corps.append(turned([(0.95, 0.150), (2.28, 0.150), (2.30, 0.19), (2.42, 0.19), (2.50, 0.13), (2.50, 0.0)], (0, 0, M), "laiton" if not top else "acier", n=10))
    w = 0.39 if top else 0.31
    corps.append(Pod([(2.08, -0.045, 0.46, 0.42, w - 0.05), (2.10, -0.045, 0.49, 0.45, w), (2.24, -0.045, 0.49, 0.45, w), (2.26, -0.045, 0.46, 0.42, w - 0.05)], 14, power=0.8).mesh("laiton"))
    ribs = [(1.38, M, 0.15, 0.15, 0.15)]
    for k in range(4):
        ribs += [(1.40 + 0.16 * k, M - 0.03, 0.175, 0.25, 0.25), (1.50 + 0.16 * k, M - 0.03, 0.185, 0.29, 0.29)]
    corps.append(Pod(ribs + [(2.03, M - 0.03, 0.175, 0.25, 0.25), (2.05, M, 0.15, 0.15, 0.15)], 10).mesh("pompe"))
    if top:
        # La carpe a sauté la cascade : des bois de dragon, une crinière, et sa perle en guise de guidon.
        for y in (-1, 1):
            root_ = body.at(place(body, 0.40), 0.15 * y, -0.04)
            a1, a2, a3 = root_ + V((-0.08, 0.22 * y, 0.36)), root_ + V((-0.36, 0.46 * y, 0.68)), root_ + V((-0.80, 0.60 * y, 0.86))
            corps.append(pipe([root_, a1, a2, a3], [0.115, 0.100, 0.082, 0.034], None, "fff0c0", 6, 3))
            corps.append(pipe([a1, a1 + V((0.20, 0.14 * y, 0.30))], [0.080, 0.032], None, "fff0c0", 6))
            corps.append(pipe([a2, a2 + V((0.10, 0.12 * y, 0.34))], [0.072, 0.030], None, "fff0c0", 6))
            for k in range(3):
                t, x = (0.40 + 0.13 * k) * y, 0.30 - 0.06 * k
                n_ = body.normal(place(body, x), t)
                way = (V((-1, 0, 0.12)) + n_ * 0.42).normalized()
                up = V((0, 0, 1)) if abs(n_.z) < 0.8 else V((0, y, 0))
                up = (up - way * up.dot(way)).normalized()
                m = Matrix((-way, up.cross(-way), up)).transposed()
                corps.append(fin([(0.08, -0.10), (-0.30, -0.13), (-0.62, 0.02), (-0.28, 0.12), (0.08, 0.10)], 0.07, "crete", at=body.at(place(body, x), t, -0.02), turn=m, flip=(True, False)))
        lueur.append(ball((2.40, 0, B + 0.40), (0.13,) * 3, "fff6d8", u=10, v=8))
        for k in range(4):
            a_ = TAU * (k + 0.5) / 4
            corps.append(cone(V((2.40 + 0.10 * math.cos(a_), 0.10 * math.sin(a_), B + 0.22)), (0.5 * math.cos(a_), 0.5 * math.sin(a_), 1), 0.045, 0.19, "f6c23c", sides=5, lean=(-0.05 * math.cos(a_), -0.05 * math.sin(a_), 0)))
    else:
        corps.append(ball((2.72, 0, 0.51), (0.09, 0.09, 0.09), "ffd45c", u=8, v=6))
    corps += poignee(-0.62, -0.42, "bois", "laiton", "7a4c2c" if not top else "f6c23c")
    made = [group("Corps", corps + voiles)]
    if lueur:
        made.append(group("Lueur", lueur))
    out(name, made, tint="8a3a24")


ALL = {"lance": lance, "arc": arc, "pistolet": pistolet, "harpon": harpon, "huitre": huitre, "fusil": fusil}
if __name__ == "__main__":
    wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for name, make in ALL.items():
        for top in (False, True):
            if not wanted or name + "_max" * top in wanted:
                make(top)
