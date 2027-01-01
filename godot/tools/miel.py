"""Le miel vivant, les pétales et les alvéoles : de quoi bâtir Byzzance (byzzance.py) avec les matières peintes de batir.py.
Le miel est une matière à part, nommée « miel » : le jeu la reconnaît (scripts/toon.gd) et la fait couler, goutter et
laisser voir au travers (shaders/miel_vif.gdshader). Il n'est jamais mêlé aux autres pièces : elles gardent ce qui est derrière."""
from batir import *

SQ3 = math.sqrt(3)


def cru(bm, flat=False):
    """Une pièce telle qu'on l'a tournée, sans deviner où est son dehors."""
    mesh = bpy.data.meshes.new("m")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(k.A.mat)
    for p in mesh.polygons:
        p.use_smooth = not flat
    o = bpy.data.objects.new("o", mesh)
    bpy.context.collection.objects.link(o)
    return o


# --- Le miel ------------------------------------------------------------------------------------

def langue(x):
    """Le bas d'une coulure, vu de face : des bords droits, un bout rond. x : 0 au milieu, 1 au bord."""
    return math.sqrt(1 - x ** 3) if x < 1 else 0.0


def colonnes(a0, a1, n, lobes):
    """Où tailler une nappe de miel : partout pareil, et bien plus serré au bout de chaque coulure (milieu, demi-largeur, …)."""
    all_ = [a0 + (a1 - a0) * i / n for i in range(n + 1)]
    for b_, w in (l[:2] for l in lobes):
        near = [b_ + w * q for q in (-1.0, -0.97, -0.88, -0.70, -0.38, 0.0, 0.38, 0.70, 0.88, 0.97, 1.0)]
        all_ = [a for a in all_ if not near[0] - w * 0.1 < a < near[-1] + w * 0.1] + [a for a in near if a0 <= a <= a1]
    return sorted(all_)


class Miel:
    """Tout le miel d'un modèle. Chaque pièce : ce qui coule (0), ce qui dort (0.5), une goutte (1)."""
    def __init__(self):
        self.parts = []

    def add(self, o, kind=0.0, r=0.0, fall=0.0):
        self.parts.append((o, kind, r, fall))
        return o

    def goutte(self, at, r, fall):
        """Une goutte au bout d'une coulure ; elle tombe de « fall » mètres."""
        self.add(s.ball(V(at), (r, r, r), "ffffff", u=8, v=6), 1.0, r / 0.5, fall / 16.0)

    def coulures(self, radius, top, base, drips, thick=0.07, n=96, m=7, at=(0, 0, 0), arc=(0, TAU), ground=0.0, drop=0.075, wave=0.2):
        """Un glaçage qui descend tout autour d'un toit rond : radius(z) donne le rayon qu'il épouse, top sa hauteur, base sa
        longueur, drips = (angle, demi-largeur en radians, longueur) ses coulures. Une goutte pend à chacune."""
        at = V(at)
        def reach(a):
            long = base * (1 + wave * math.sin(5 * a + 1))
            for b_, w, l in drips:
                x = abs(math.atan2(math.sin(a - b_), math.cos(a - b_))) / w
                if x < 1:
                    long += l * langue(x)
            return long
        closed = abs(arc[1] - arc[0] - TAU) < 1e-6
        rows = []
        # Les coulures sont données autour de zéro : on les ramène dans le tour demandé.
        cuts = colonnes(arc[0], arc[1], n, [(arc[0] + (b_ - arc[0]) % TAU, w) for b_, w, l in drips])
        for a in cuts[:-1] if closed else cuts:
            out, long = V((math.sin(a), math.cos(a), 0)), reach(a)
            row = []
            for j in range(m + 1):
                t = (j / m) ** 0.85
                z = top - long * t
                puff = thick * (0.05 if j == 0 else -0.25 if j == m else 1.0 + 0.45 * math.exp(-((t - 0.86) / 0.13) ** 2))
                row.append((at + out * (radius(z) + puff) + V((0, 0, z)), a * radius(top), long * t))
            rows.append(row)
        self.add(nappe(rows, closed))
        for b_, w, l in drips:
            long = reach(b_)
            z = top - long + 0.02
            self.goutte(at + V((math.sin(b_), math.cos(b_), 0)) * (radius(z) + thick * 0.7) + V((0, 0, z)), drop, max(0.1, z + at.z - ground))

    def filet(self, points, sizes, squash=None, n=8, ground=None, drop=None, tip=True):
        """Une coulure libre, le long d'une ligne ; squash : (direction du mur, part d'épaisseur). Une goutte à son bout."""
        line = [V(p) for p in points]
        rad = taper(sizes, len(line))
        rows, run = [], 0.0
        for i, p in enumerate(line):
            d = (line[min(i + 1, len(line) - 1)] - line[max(i - 1, 0)]).normalized()
            side = d.cross(squash[0] if squash else V((0.1, 1, 0.05))).normalized()
            up = side.cross(d)
            run += (p - line[i - 1]).length if i else 0.0
            flat = squash[1] if squash else 1.0
            rows.append([(p + side * math.cos(TAU * k / n) * rad[i] + up * math.sin(TAU * k / n) * rad[i] * flat, k / n * rad[i] * 6, run) for k in range(n)])
        if tip:
            # Un bout rond.
            d = (line[-1] - line[-2]).normalized()
            for q in (0.6, 0.95, 1.0):
                k_ = math.sqrt(max(0.0, 1 - q * q))
                rows.append([(line[-1] + d * rad[-1] * q + (V(p) - line[-1]) * k_, u, run + rad[-1] * q) for p, u, v in rows[len(line) - 1]])
        made = nappe([list(r) for r in zip(*rows)], True)
        self.add(made)
        if ground is not None:
            end = line[-1] + V((0, 0, -rad[-1] * 0.6))
            self.goutte(end, drop or rad[-1] * 0.8, max(0.1, end.z - ground))

    def flaque(self, at, outline, high=0.05, kind=0.5):
        """Du miel qui dort, un peu bombé : outline(angle) donne son bord."""
        at, n = V(at), 28
        rows = []
        for i in range(n):
            a = TAU * i / n
            r = outline(a) if callable(outline) else outline
            way = V((math.sin(a), math.cos(a), 0))
            rows.append([(at + way * r * q + V((0, 0, z)), at.x + way.x * r * q, at.y + way.y * r * q) for q, z in ((0.0, high), (0.55, high * 0.96), (0.86, high * 0.7), (1.0, -0.01))])
        self.add(nappe(rows, True), kind)

    def tour(self, profile, n=20, at=(0, 0, 0), kind=0.5, turn=None):
        """Le contenu d'un bocal : une pièce tournée."""
        rows = []
        long = 0.0
        runs = [0.0]
        for p, q in zip(profile, profile[1:]):
            long += math.dist(p, q)
            runs.append(long)
        for i in range(n):
            a = TAU * i / n
            q = [V((r * math.sin(a), r * math.cos(a), z)) for r, z in profile]
            rows.append([(V(at) + (turn @ p if turn else p), a * profile[len(profile) // 2][0], long - l) for p, l in zip(q, runs)])
        self.add(nappe(rows, True), kind)

    def fini(self, name="Miel"):
        """Une seule pièce, sa matière, et ce que le jeu doit savoir dans la couleur des sommets."""
        m = bpy.data.materials.new("miel")
        m.use_nodes = True
        for o, kind, r, fall in self.parts:
            mesh = o.data
            mesh.uv_layers.get("UVMap") or mesh.uv_layers.new(name="UVMap")
            layer = mesh.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
            for d in layer.data:
                d.color = (kind, r, fall, 1.0)
            mesh.color_attributes.active_color = layer
            mesh.materials.clear()
            mesh.materials.append(m)
            for p in mesh.polygons:
                p.use_smooth = True
        return s.group(name, [p[0] for p in self.parts])


def nappe(rows, closed):
    """Une peau de (point, u, v) : une rangée par colonne du miel, tournée vers le dehors."""
    bm = bmesh.new()
    layer = bm.loops.layers.uv.new("UVMap")
    vs = [[bm.verts.new(p[0]) for p in r] for r in rows]
    n = len(rows)
    for i in range(n if closed else n - 1):
        q = (i + 1) % n
        # Au raccord, l'image continue au lieu de revenir en arrière.
        for j in range(len(rows[0]) - 1):
            corners = [(vs[i][j], rows[i][j]), (vs[q][j], rows[q][j]), (vs[q][j + 1], rows[q][j + 1]), (vs[i][j + 1], rows[i][j + 1])]
            f = bm.faces.new([c[0] for c in corners])
            for l, c in zip(f.loops, corners):
                l[layer].uv = (c[1][1], 1 - c[1][2])
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    bm.normal_update()
    # Vers le dehors, ou vers le haut.
    heart = sum((v.co for v in bm.verts), V()) / len(bm.verts)
    way = sum(f.normal.dot((f.calc_center_median() - heart).normalized() + V((0, 0, 0.35))) * f.calc_area() for f in bm.faces)
    if way < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new("m")
    bm.to_mesh(mesh)
    bm.free()
    o = bpy.data.objects.new("o", mesh)
    bpy.context.collection.objects.link(o)
    return o


# --- Pétales et feuilles --------------------------------------------------------------------------

def lame(at, front, back=None, nu=2, nv=6, thick=0.05):
    """Une feuille ou un pétale : deux faces bombées cousues au bord. at(u, v) : u de -1 à 1 en travers, v de 0 (le pied) à 1
    (la pointe) ; le devant est du côté de du x dv. L'image court du pied (à gauche) à la pointe."""
    bm = bmesh.new()
    layer = bm.loops.layers.uv.new("UVMap")
    e, rim = 1e-3, {}
    def normal(u, v):
        n = (at(u + e, v) - at(u - e, v)).cross(at(u, min(1, v + e)) - at(u, max(0, v - e)))
        return n.normalized() if n.length > 1e-12 else V((0, 0, 1))
    for way, name in ((1, front), (-1, back or front)):
        rows = []
        for j in range(nv + 1):
            row = []
            for i in range(nu + 1):
                u, v = 2 * i / nu - 1, j / nv
                if i in (0, nu) or j in (0, nv):
                    if (i, j) not in rim:
                        rim[i, j] = bm.verts.new(at(u, v))
                    row.append(rim[i, j])
                else:
                    row.append(bm.verts.new(at(u, v) + normal(u, v) * thick * 0.5 * way * (1 - u * u)))
            rows.append(row)
        for j in range(nv):
            for i in range(nu):
                q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)][::way]
                f = bm.faces.new([rows[b_][a_] for a_, b_ in q])
                for l, (a_, b_) in zip(f.loops, q):
                    l[layer].uv = k.A.uv(name, b_ / nv, a_ / nu)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    return cru(bm)


def feuille(base, tip, wide, name="feuille", sag=0.35, fold=0.22, nv=6, nu=2, thick=0.03, twist=0.0):
    """Une feuille en gouttière, de base à tip, qui s'arrondit vers le haut."""
    a, c = V(base), V(tip)
    along = c - a
    side = along.cross(V((0, 0, 1))).normalized()
    up = side.cross(along).normalized()
    def at(u, v):
        w = wide * max(0.0, math.sin(math.pi * min(1.0, 0.07 + 0.93 * v))) ** 0.75 if v < 1 else 0.0
        q = twist * v
        lift = up * (along.length * sag * math.sin(math.pi * v) + fold * wide * abs(u) * math.sin(math.pi * v))
        return a + along * v + lift + (side * math.cos(q) + up * math.sin(q)) * u * w
    return lame(at, name, None, nu, nv, thick)


def petale_art(name, w, h, base, dark, light, veins=2, foot=0.20, tip=0.86):
    """L'image d'un pétale : le pied foncé, des veines en éventail, la pointe et le bord clairs."""
    a = zone(name, w, h, base)
    t, c = a.x / (w - 1), (a.y - (h - 1) / 2) / (h / 2)
    a.put(t > tip - 0.10 * np.abs(c), mix(base, light, 0.6))
    a.put(t > tip + 0.06 - 0.10 * np.abs(c), light)
    for i in range(-veins, veins + 1):
        long = 0.76 - 0.10 * abs(i)
        a.put((np.abs(c - i * (0.9 / (veins + 1)) * (0.45 + 0.55 * t)) < 1.1 / h) & (t < long), mix(base, dark, 0.55))
    a.put(t < foot * (1.0 + 0.5 * np.cos(c * 5)), mix(base, dark, 0.6))
    a.put(t < foot * 0.55, dark)
    a.put(np.abs(c) > 1 - 2.4 / h, mix(base, light, 0.8))
    return a


def feuille_art(name="feuille", w=64, h=24, base="4f9c48", dark="2f7038", light="93cf63"):
    a = zone(name, w, h, base)
    c = (a.y - (h - 1) / 2) / (h / 2)
    a.put(c > 0, mix(base, dark, 0.42))
    a.put((np.abs(c) > 0.10) & ((a.x - np.abs(c) * h * 0.55) % 9 < 1.4), mix(base, dark, 0.75))
    a.put((np.abs(c) > 0.10) & (c < 0) & ((a.x - np.abs(c) * h * 0.55) % 9 >= 7.6), mix(base, light, 0.6))
    a.put(np.abs(c) < 2.2 / h, light)
    a.put(np.abs(c) > 1 - 2.0 / h, mix(base, light, 0.55))
    return a


def tige_art(name="tige", w=64, h=24, base="5aa34c", dark="357a3c", light="98d169"):
    a = zone(name, w, h, base)
    a.put(a.y > h * 0.62, mix(base, dark, 0.6))
    a.put((a.y > h * 0.20) & (a.y < h * 0.30), light)
    flecks(a, dark, w * h // 160, 4, (3, 7), 1)
    return a


# --- Cire et alvéoles ------------------------------------------------------------------------------

def alveoles_art(name, w, h, size, base="f0b83e", dark="b87420", light="ffe08a", seed=1, fills=("f59a1c", "6b3d1c", "ffd45e"), odds=(0.45, 0.25, 0.30)):
    """Un rayon de miel vu de face : des hexagones serrés, pleins de miel, vides ou operculés. size : la largeur d'une case."""
    a = zone(name, w, h, base)
    dice = random.Random(seed)
    r = size / SQ3
    for row in range(-1, int(h / (1.5 * r)) + 2):
        for col in range(-1, int(w / size) + 2):
            x, y = (col + 0.5 * (row % 2)) * size, row * 1.5 * r
            dx, dy = np.abs(a.x + 0.5 - x), np.abs(a.y + 0.5 - y)
            hexa = np.maximum(dx, dx * 0.5 + dy * SQ3 / 2) / (size / 2)
            pick = dice.random()
            fill = fills[0] if pick < odds[0] else fills[1] if pick < odds[0] + odds[1] else fills[2]
            a.put(hexa < 0.80, mix(base, dark, 0.75))
            a.put((hexa < 0.80) & (a.y + 0.5 < y + size * 0.36) & (hexa < 0.70), fill)
            if fill == fills[0]:
                a.put((np.abs(a.x + 0.5 - x + size * 0.14) < size * 0.10) & (np.abs(a.y + 0.5 - y + size * 0.16) < size * 0.07), "ffe9ae")
            elif fill == fills[2]:
                a.put((hexa < 0.62) & (a.y + 0.5 < y - size * 0.12), light)
            a.put((hexa < 0.99) & (hexa > 0.86) & (a.y + 0.5 < y), mix(base, light, 0.7))
    return a


def cire_art(name="cire", w=48, h=48, base="f0b83e", dark="cf8f28", light="ffdc80", seed=2):
    a = zone(name, w, h, base)
    flecks(a, light, w * h // 110, seed, (3, 8), 1)
    flecks(a, dark, w * h // 150, seed + 5, (2, 6), 1)
    return a


def hexagone(r, inset=1.0, start=0.0):
    """Les six coins d'une case debout, la pointe en haut."""
    return [(r * inset * math.sin(TAU * i / 6 + start), r * inset * math.cos(TAU * i / 6 + start)) for i in range(6)]


def plaque(points, name, seed=0):
    """Une face plate posée où l'on veut ; points dans l'ordre, vus de devant dans le sens inverse des aiguilles."""
    bm = bmesh.new()
    bm.faces.new([bm.verts.new(p) for p in points])
    bm.normal_update()
    return habille(cru(bm, True), name, seed)


def rayon(cells, R, D, honey, at=(0, 0, 0), rim="cire", dark="fond", deep=0.16, thin=0.80, back=True, wall="cire_ombre", see=False, drips=None, seed=1, ground=0.0, pose_=None):
    """Un vrai rayon de miel, d'une seule pièce : cells = {(colonne, rang): sorte}, chaque case partage ses murs avec ses
    voisines. Sortes : miel, vide, pleine, ou une couleur de pollen (le nom de sa matière). see : pas de fond, on voit au travers.
    Le devant est à y = D, le dos à -D."""
    dice = random.Random(seed)
    parts, at = [], V(at)
    put_ = pose_ or (lambda p: p)
    middle = lambda q, r: V((SQ3 * R * (q + 0.5 * (r % 2)), 0, 1.5 * R * r))
    sheets = {}
    def face(points, name):
        bm = sheets.setdefault(name, bmesh.new())
        bm.faces.new([bm.verts.new(put_(at + V(p))) for p in points])
    for (q, r), kind in cells.items():
        c = middle(q, r)
        sides = (1, -1) if back else (1,)
        ring = hexagone(R)
        hole = hexagone(R, thin)
        for way in sides:
            y0 = way * D
            y1 = way * (D - deep)
            order = lambda pts: pts if way > 0 else pts[::-1]
            for i in range(6):
                j = (i + 1) % 6
                a_, b_, c_, d_ = ring[i], ring[j], hole[j], hole[i]
                face(order([(c.x + a_[0], y0, c.z + a_[1]), (c.x + b_[0], y0, c.z + b_[1]), (c.x + c_[0], y0, c.z + c_[1]), (c.x + d_[0], y0, c.z + d_[1])]), rim)
                if kind != "pleine":
                    inner = y1 if not see else 0.0
                    face(order([(c.x + d_[0], y0, c.z + d_[1]), (c.x + c_[0], y0, c.z + c_[1]), (c.x + c_[0], inner, c.z + c_[1]), (c.x + d_[0], inner, c.z + d_[1])]), wall)
            if kind == "pleine":
                # Un opercule de cire, bombé.
                mid = [(p[0] * 0.55, p[1] * 0.55) for p in hole]
                for i in range(6):
                    j = (i + 1) % 6
                    face(order([(c.x + hole[i][0], y0, c.z + hole[i][1]), (c.x + hole[j][0], y0, c.z + hole[j][1]), (c.x + mid[j][0], y0 + way * 0.05, c.z + mid[j][1]), (c.x + mid[i][0], y0 + way * 0.05, c.z + mid[i][1])]), "opercule")
                face(order([(c.x + p[0], y0 + way * 0.05, c.z + p[1]) for p in mid]), "opercule")
            elif not see:
                face(order([(c.x + p[0], y1, c.z + p[1]) for p in hole]), dark if kind in ("miel", "vide") else kind)
            if kind == "miel":
                level = y0 - way * 0.045
                rows = []
                for i in range(12):
                    p = hole[i // 2] if i % 2 == 0 else ((hole[i // 2][0] + hole[(i // 2 + 1) % 6][0]) / 2, (hole[i // 2][1] + hole[(i // 2 + 1) % 6][1]) / 2)
                    rows.append([(put_(at + V((c.x + p[0] * t, level + way * puff, c.z + p[1] * t))), c.x + p[0] * t, -(c.z + p[1] * t)) for t, puff in ((0.0, 0.05), (0.6, 0.045), (1.0, 0.0))])
                o = nappe(rows, True)
                n_ = sum((p.normal * p.area for p in o.data.polygons), V())
                want = put_(at + V((0, way, 0))) - put_(at)
                if n_.dot(want) < 0:
                    o.data.flip_normals()
                honey.add(o, 0.5)
        # Les murs du dehors : là où il n'y a pas de voisine.
        for i in range(6):
            j = (i + 1) % 6
            mid = ((ring[i][0] + ring[j][0]) / 2, (ring[i][1] + ring[j][1]) / 2)
            other = V((c.x + mid[0] * 2, 0, c.z + mid[1] * 2))
            rr = round(other.z / (1.5 * R))
            qq = round(other.x / (SQ3 * R) - 0.5 * (rr % 2))
            if (qq, rr) not in cells:
                y_ = -D if back else -D
                face([(c.x + ring[i][0], y_, c.z + ring[i][1]), (c.x + ring[i][0], D, c.z + ring[i][1]), (c.x + ring[j][0], D, c.z + ring[j][1]), (c.x + ring[j][0], y_, c.z + ring[j][1])][::-1], wall)
    made = [habille(cru(sheets[name], True), name, seed) for name in sorted(sheets)]
    for (q, r) in drips or ():
        # Une case déborde : un filet passe par-dessus son bord et descend sur le devant.
        c = middle(q, r)
        long = dice.uniform(0.5, 1.15) * R * 2.2
        pts = [at + V((c.x, D - 0.02, c.z - R * thin * 0.55)), at + V((c.x, D + 0.035, c.z - R * 0.86)), at + V((c.x, D + 0.05, c.z - R - long * 0.5)), at + V((c.x + 0.01, D + 0.05, c.z - R - long))]
        pts = [put_(p) for p in smooth(pts, 4)]
        honey.filet(pts, [R * 0.30, R * 0.20, R * 0.17, R * 0.20], (put_(at + V((0, 1, 0))) - put_(at), 0.55), ground=ground, drop=R * 0.16)
    return made


# --- Petites choses ----------------------------------------------------------------------------------

def paille_art(name="paille", w=216, h=18, base="edb748", dark="bd7f2a", light="ffdf8c", seed=1):
    """Un boudin de paille cousu : des brins couchés, et le lien qui le serre en biais. L'image se répète sur la longueur."""
    a = zone(name, w, h, base)
    flecks(a, light, 40, seed, (4, 11), 1, False, a.y < h * 0.6)
    flecks(a, mix(base, dark, 0.55), 46, seed + 3, (4, 11), 1, False, a.y > h * 0.3)
    a.put(a.y < 2, mix(base, dark, 0.5))
    a.put(a.y > h - 4, mix(base, dark, 0.6))
    a.put(a.y > h - 2, dark)
    lien = (a.x + np.round(a.y * 0.55)) % 12
    a.put(lien < 3, "c98a34")
    a.put(lien == 0, "8f5a20")
    a.put((lien == 1) & (a.y > 2) & (a.y < h * 0.55), "f0c268")
    return a


def tour(profile, name, n, reps=1, at=(0, 0, 0), flat=False, turn=None):
    """Comme tourne, mais l'image fait reps fois le tour ; n est arrondi à un multiple de reps."""
    per = max(1, round(n / reps))
    n = per * reps
    long = [0.0]
    for p, q in zip(profile, profile[1:]):
        long.append(long[-1] + math.dist(p, q))
    bm = bmesh.new()
    layer = bm.loops.layers.uv.new("UVMap")
    rows = []
    for r, z in profile:
        rows.append([bm.verts.new(V(at) + (turn @ V((r * math.sin(TAU * i / n), r * math.cos(TAU * i / n), z)) if turn else V((r * math.sin(TAU * i / n), r * math.cos(TAU * i / n), z)))) for i in range(n)])
    for j in range(len(rows) - 1):
        for i in range(n):
            q = (i + 1) % n
            f = bm.faces.new((rows[j][q], rows[j][i], rows[j + 1][i], rows[j + 1][q]))
            u0, u1 = 1 - (i % per) / per, 1 - (i % per + 1) / per
            for l, (u, v) in zip(f.loops, ((u1, j), (u0, j), (u0, j + 1), (u1, j + 1))):
                l[layer].uv = k.A.uv(name, u, 1 - long[v] / long[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    return cru(bm, flat)


def boudins(sizes, z=0.0, high=0.42, bulge=0.13, name="paille", n=40, at=(0, 0, 0), turn=None, dense=0.62):
    """Une ruche de paille : un boudin par taille, chacun posé sur le précédent. Rend les pièces, le haut, et le rayon à une
    hauteur (celui des ventres : ce que l'on pose dessus ne touche pas les creux)."""
    parts, knots = [], []
    w = k.A.zones[name][2]
    for i, r in enumerate(sizes):
        up = sizes[i + 1] if i + 1 < len(sizes) else r - 0.10
        low = sizes[i - 1] if i else r
        a, b_ = (r + low) / 2 - bulge, (r + up) / 2 - bulge
        prof = [(a, z), (r - bulge * 0.18, z + high * 0.20), (r, z + high * 0.48), (r - bulge * 0.25, z + high * 0.80), (b_, z + high)]
        reps = max(2, round(TAU * r * FINE * dense / w * 1.0))
        parts.append(tour(prof, name, n, reps, at, turn=turn))
        knots.append((z + high * 0.48, r))
        z += high
    zs, rs = [p[0] for p in knots], [p[1] for p in knots]
    return parts, z, lambda h: float(np.interp(h, zs, rs))


def vichy_art(name, color, w=64, h=32, step=8, pale="fff4e0"):
    a = zone(name, w, h, pale)
    x, y = (a.x // step) % 2 == 0, (a.y // step) % 2 == 0
    a.put(x | y, mix(color, pale, 0.45))
    a.put(x & y, color)
    a.put(a.y > h - 3, color)
    return a


def etiquette_art(name="etiquette", w=44, h=26, ink="8a4a1e", kind="abeille"):
    a = zone(name, w, h, "fff4dc")
    a.put((a.x < 2) | (a.x >= w - 2) | (a.y < 2) | (a.y >= h - 2), "e0a03a")
    cx, cy = w / 2, h / 2 + 1
    if kind == "abeille":
        a.put(((a.x + 0.5 - cx) / 8) ** 2 + ((a.y + 0.5 - cy) / 5.5) ** 2 < 1, "ffc33a")
        for x in (-3, 1, 5):
            a.put((((a.x + 0.5 - cx) / 8) ** 2 + ((a.y + 0.5 - cy) / 5.5) ** 2 < 1) & (np.abs(a.x + 0.5 - cx - x) < 1.2), "3d2a22")
        for x in (-2, 4):
            a.put(((a.x + 0.5 - cx - x) / 3.6) ** 2 + ((a.y + 0.5 - cy + 7.5) / 3.6) ** 2 < 1, "bfe3ea")
        a.put(a.box(int(cx) - 7, int(cy) - 1, 2, 2), "3b3134")
    return a


def bocal(at, size, honey, parts, lid="vichy_rouge", label="etiquette", full=1.0, face=0.0, open_=False):
    """Un pot de miel : le miel fait le bocal, on voit au travers ; une étiquette, une cordelette, un bonnet de tissu."""
    at = V(at)
    body = [(0.0, 0.0), (0.25, 0.0), (0.33, 0.06), (0.35, 0.16), (0.35, 0.36), (0.31, 0.47), (0.25, 0.53), (0.25, 0.585)]
    honey.tour([(r * size, z * size) for r, z in body], 18, at)
    # Le socle de verre : un anneau pâle, posé sur la table.
    parts.append(tourne([(0.0, -0.004 * size), (0.27 * size, -0.004 * size), (0.29 * size, 0.012 * size), (0.25 * size, 0.03 * size)], "verre", n=18, at=tuple(at)))
    if label:
        r = 0.358 * size
        a0, a1 = face - 0.62, face + 0.62
        rows = [[at + V((r * math.sin(a), r * math.cos(a), z * size)) for a in [a1 + (a0 - a1) * i / 6 for i in range(7)]] for z in (0.36, 0.13)]
        bm = bmesh.new()
        layer = bm.loops.layers.uv.new("UVMap")
        vs = [[bm.verts.new(p) for p in row] for row in rows]
        for i in range(6):
            q = [(0, i), (1, i), (1, i + 1), (0, i + 1)]
            f = bm.faces.new([vs[a_][b_] for a_, b_ in q])
            for l, (a_, b_) in zip(f.loops, q):
                l[layer].uv = k.A.uv(label, b_ / 6, a_)
        o = cru(bm)
        n_ = o.data.polygons[3].normal
        if n_.dot(V((math.sin(face), math.cos(face), 0))) < 0:
            o.data.flip_normals()
        parts.append(o)
    if open_:
        parts.append(tourne([(0.262 * size, 0.565 * size), (0.285 * size, 0.58 * size), (0.285 * size, 0.62 * size), (0.255 * size, 0.63 * size), (0.225 * size, 0.60 * size), (0.225 * size, 0.55 * size)], "verre", n=18, at=tuple(at)))
        honey.flaque(at + V((0, 0, 0.582 * size)), 0.226 * size, 0.015)
        return
    # Le bonnet : une jupe froncée sous la corde, un coussin au-dessus.
    n = 20
    rings = []
    for r, z, wave in ((0.375, 0.485, 0.030), (0.335, 0.525, 0.020), (0.272, 0.565, 0.004), (0.295, 0.600, 0.0), (0.27, 0.665, 0.0), (0.16, 0.705, 0.0), (0.0, 0.715, 0.0)):
        rings.append([at + V(((r + wave * math.cos(i * math.pi)) * math.sin(TAU * i / n), (r + wave * math.cos(i * math.pi)) * math.cos(TAU * i / n), z)) * size for i in range(n)])
    top = sheet([r[::-1] for r in rings], lid, us=[1.0, 0.8, 0.66, 0.56, 0.38, 0.18, 0.0], caps=(True, False))
    # L'image : u vers le haut du bonnet, v autour.
    mesh = top.data
    layer = mesh.uv_layers["UVMap"]
    x0, y0, w0, h0 = k.A.zones[lid]
    for p in mesh.polygons:
        q = [mesh.vertices[mesh.loops[l].vertex_index].co - at for l in p.loop_indices]
        a = [math.atan2(v.x, v.y) for v in q]
        ref = a[0]
        for l, v, b_ in zip(p.loop_indices, q, a):
            b_ = ref + math.atan2(math.sin(b_ - ref), math.cos(b_ - ref))
            flat = math.hypot(v.x, v.y) / size
            if v.z > 0.56 * size:
                layer.data[l].uv = (x0 + 0.5 + (v.x / size / 0.62 + 0.5) * (w0 - 1), y0 + 0.5 + min(1, max(0, v.y / size / 1.24 + 0.45)) * (h0 - 1))
            else:
                turn_ = (b_ / TAU + 0.5) * 2
                layer.data[l].uv = (x0 + 0.5 + min(1, abs(turn_ % 2 - 1)) * (w0 - 1), y0 + 0.5 + (0.55 + 0.42 * (0.565 * size - v.z) / (0.09 * size)) * (h0 - 1))
    parts.append(top)
    parts.append(pipe([at + V((0.283 * math.sin(TAU * i / 16), 0.283 * math.cos(TAU * i / 16), 0.563)) * size for i in range(17)], 0.022 * size, "corde", sides=5, repeat=4))
