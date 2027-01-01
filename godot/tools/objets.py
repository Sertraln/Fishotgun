"""Sculpte les objets de l'histoire (assets/models/objets) : disquettes, clés, trésors des boss. Les couleurs et l'ombre des
creux sont peintes dans le maillage, une seule matière par pièce ; les images sont peintes ici, pixel par pixel.
Leurs effets (flammes, verre, miel…) sont ajoutés dans assets/objets/*.tscn (tools/objets.gd).
À relancer depuis godot/ : blender --background --python tools/objets.py [-- nom nom…]
Le devant regarde vers +Y ici, donc vers -Z dans Godot."""
import bpy, bmesh, math, os, random, sys
import numpy as np
from mathutils import Vector, Matrix, noise
from mathutils.bvhtree import BVHTree

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import scarabee as s
from scarabee import ball, tube, curve, lathe, patch, rot, obj, paint

HERE = os.path.dirname(os.path.abspath(__file__))
FISH = os.path.join(HERE, "..", "assets", "textures", "fish")
TAU = math.tau


def rgb(code):
    return np.array([int(code[i:i + 2], 16) / 255 for i in (0, 2, 4)])


AXES = [Vector(v) for v in ((1, 0.013, 0.021), (-1, 0.017, 0.011), (0.012, 1, 0.019), (0.023, -1, 0.014), (0.016, 0.011, 1), (0.018, 0.022, -1))]


def group(name, parts, at=(0, 0, 0), keep=1.0):
    """Réunit des pièces en une seule, sans les faces enfouies dans une autre pièce : personne ne les verra. keep : la part
    des triangles à garder ensuite, pour les formes maillées plus fin que l'écran."""
    trees = [BVHTree.FromPolygons([v.co for v in p.data.vertices], [f.vertices for f in p.data.polygons]) for p in parts]
    def inside(tree, point):
        for way in AXES:
            hits, start = 0, point
            while hits < 12:
                h = tree.ray_cast(start, way)
                if h[0] is None:
                    break
                hits, start = hits + 1, h[0] + way * 1e-5
            if hits % 2 == 0:
                return False
        return True
    for i, p in enumerate(parts):
        lost = {v.index for v in p.data.vertices if any(k != i and inside(t, v.co) for k, t in enumerate(trees))}
        if lost:
            bm = bmesh.new()
            bm.from_mesh(p.data)
            # Une grande face peut avoir ses coins sous deux voisines et son milieu à l'air.
            gone = [f for f in bm.faces if all(v.index in lost for v in f.verts) and any(k != i and inside(t, f.calc_center_median()) for k, t in enumerate(trees))]
            if len(gone) < len(bm.faces):
                bmesh.ops.delete(bm, geom=gone, context="FACES")
                bm.to_mesh(p.data)
            bm.free()
    o = s.group(name, parts, at)
    if keep < 1:
        m = o.modifiers.new("d", "DECIMATE")
        m.ratio = keep
        bpy.ops.object.modifier_apply(modifier=m.name)
    return o


# --- Formes ---------------------------------------------------------------------------------

def slab(outline, thick, color, bevel=0.0, at=(0, 0, 0), side=None):
    """Une plaque découpée suivant outline (x, z), d'épaisseur thick (vers Y), au bord adouci."""
    pts = [Vector((p[0], 0, p[1])) for p in outline]
    n = len(pts)
    area = sum(a.x * b.z - b.x * a.z for a, b in zip(pts, pts[1:] + pts[:1]))
    if area < 0:
        pts.reverse()
    def inset(d):
        out = []
        for i, p in enumerate(pts):
            a, b = (p - pts[i - 1]).normalized(), (pts[(i + 1) % n] - p).normalized()
            m = (a + b).normalized()
            out.append(p + Vector((-m.z, 0, m.x)) * d / max(0.35, m.dot(a)))
        return out
    h = thick / 2
    rows = [(0, h)] if not bevel else [(bevel, h), (bevel * 0.3, h - bevel * 0.3), (0, h - bevel)]
    rows += [(d, -y) for d, y in reversed(rows)]
    bm = bmesh.new()
    rings = [[bm.verts.new(p + Vector((0, y, 0)) + Vector(at)) for p in inset(d)] for d, y in rows]
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    for ring in (rings[0], rings[-1]):
        # Sans sa normale, un contour creux est rempli de travers.
        face = bm.faces.new(ring)
        face.normal_update()
        bmesh.ops.triangulate(bm, faces=[face])
    o = obj(bm, color, flat=True)
    if side:
        o.data.materials.append(paint(side))
        for p in o.data.polygons:
            p.material_index = 0 if abs(p.normal.y) > 0.9 else 1
    return o


def rounded(w, h, r, n=4, cut=0.0):
    """Un rectangle aux coins ronds ; cut : le coin du bas à gauche (de face) coupé."""
    pts = []
    for cx, cz, a in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
        if cut and a == 0:
            pts += [(w / 2, h / 2 - cut), (w / 2 - cut, h / 2)]
            continue
        pts += [(cx + r * math.cos(math.radians(a + 90 * i / n)), cz + r * math.sin(math.radians(a + 90 * i / n))) for i in range(n + 1)]
    return pts


def ring(center, radius, thick, color, turn=None, n=20, sides=6, squash=1.0, arc=TAU, start=0.0):
    m = turn or Matrix.Identity(3)
    return tube([Vector(center) + m @ Vector((radius * math.cos(start + arc * i / n), 0, radius * math.sin(start + arc * i / n) * squash)) for i in range(n + 1)], thick, color, sides=sides)


def thicken(o, by, rim=None):
    """Donne une épaisseur à une surface."""
    bpy.context.view_layer.objects.active = o
    m = o.modifiers.new("s", "SOLIDIFY")
    m.thickness, m.offset, m.use_even_offset = by, 0, True
    if rim:
        o.data.materials.append(paint(rim))
        m.material_offset_rim = 1
    bpy.ops.object.modifier_apply(modifier=m.name)
    return o


def move(o, m):
    o.data.transform(m if len(m) == 4 else m.to_4x4())
    return o


def join(parts):
    return group("j", parts)


# --- Peinture -------------------------------------------------------------------------------

def finish(objects, depth=0.22, dark=0.42, tint="2a1c3c", light=None, keep=()):
    """Peint chaque pièce : sa couleur, l'ombre des creux (des rayons lancés autour de chaque sommet), et la lueur d'un
    feu placé en light = (point, couleur, portée). Tout tient ensuite dans une matière."""
    trees, dirs = [], []
    for o in objects + list(keep):
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bm.transform(o.matrix_basis)
        trees.append(BVHTree.FromBMesh(bm))
        bm.free()
    for i in range(40):
        z = 1 - (i + 0.5) / 40
        a = i * 2.39996
        q = math.sqrt(1 - z * z)
        dirs.append(Vector((q * math.cos(a), q * math.sin(a), z)))
    shade = rgb(tint)
    for o in objects:
        mesh = o.data
        world = o.matrix_basis
        open_ = {}
        def seen(v, normal):
            key = (v, round(normal.x, 1), round(normal.y, 1), round(normal.z, 1))
            if key not in open_:
                p = world @ mesh.vertices[v].co + normal * 0.004
                turn = normal.to_track_quat("Z", "Y").to_matrix()
                hit = 0.0
                for d in dirs:
                    best = None
                    for t in trees:
                        h = t.ray_cast(p, turn @ d, depth)
                        if h[0] is not None and (best is None or h[3] < best):
                            best = h[3]
                    if best is not None:
                        hit += 1 - best / depth
                open_[key] = 1 - min(1.0, 1.5 * hit / len(dirs))
            return open_[key]
        layer = mesh.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
        glow = rgb(light[1]) if light else None
        for p in mesh.polygons:
            m = mesh.materials[p.material_index]
            base = np.ones(3) if m.name.startswith("img:") or m.name == "peint" else rgb(m.name[:6])
            for li in p.loop_indices:
                n = mesh.corner_normals[li].vector if p.use_smooth else p.normal
                v = mesh.loops[li].vertex_index
                k = seen(v, n)
                c = base * (1 - dark * (1 - k)) + shade * dark * (1 - k) * 0.35
                if light:
                    way = Vector(light[0]) - world @ mesh.vertices[v].co
                    q = max(0.0, n.dot(way.normalized())) * max(0.0, 1 - way.length / light[2])
                    c = c * (1 - 0.6 * q) + glow * q * 0.95
                layer.data[li].color = (*np.clip(c, 0, 1), 1)
        mesh.color_attributes.active_color = layer
        plain = bpy.data.materials.get("peint") or paint("ffffff")
        plain.name = "peint"
        s.materials.pop("ffffff", None)
        used = [m if m.name.startswith("img:") else plain for m in mesh.materials]
        slots = list(dict.fromkeys(used))
        index = [slots.index(used[p.material_index]) for p in mesh.polygons]
        mesh.materials.clear()
        for m in slots:
            mesh.materials.append(m)
        mesh.polygons.foreach_set("material_index", index)


def save(name):
    count = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons)
    print("OBJET %s : %d triangles, %d pièces" % (name, count, len(bpy.data.objects)))
    bpy.ops.export_scene.gltf(filepath=os.path.join(HERE, "..", "assets", "models", "objets", name + ".glb"), export_format="GLB",
        export_yup=True, export_apply=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False)


class Art:
    """Une image peinte pixel par pixel ; y descend."""
    def __init__(self, w, h, color=None):
        self.w, self.h = w, h
        self.px = np.zeros((h, w, 4))
        self.y, self.x = np.mgrid[0:h, 0:w]
        if color:
            self.px[:] = [*rgb(color), 1]

    def put(self, hit, color):
        self.px[hit] = [*rgb(color), 1]

    def box(self, x, y, w, h):
        return (self.x >= x) & (self.x < x + w) & (self.y >= y) & (self.y < y + h)

    def disc(self, x, y, r):
        return (self.x + 0.5 - x) ** 2 + (self.y + 0.5 - y) ** 2 <= r * r

    def tone(self, hit, k):
        self.px[hit, :3] = np.clip(self.px[hit, :3] * k, 0, 1)

    def write(self, copy, x, y, color, big=1):
        for ch in copy:
            for j, row in enumerate(LETTERS[ch]):
                for i, bit in enumerate(row):
                    if bit != " ":
                        self.put(self.box(x + i * big, y + j * big, big, big), color)
            x += (len(LETTERS[ch][0]) + 1) * big
        return x

    def fish(self, name, x, y, most, flip=False):
        """Le vrai dessin d'un poisson du jeu, à x, y, large de most pixels au plus."""
        im = bpy.data.images.load(os.path.join(FISH, name + ".png"))
        w, h = im.size
        a = np.array(im.pixels[:]).reshape(h, w, 4)[::-1]
        bpy.data.images.remove(im)
        ys, xs = np.where(a[..., 3] > 0.5)
        a = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        step = max(1, math.ceil(a.shape[1] / most))
        a = a[step // 2::step, step // 2::step]
        if flip:
            a = a[:, ::-1]
        part = self.px[y:y + a.shape[0], x:x + a.shape[1]]
        solid = a[..., 3] > 0.5
        part[solid] = a[solid]

    def material(self, name):
        im = bpy.data.images.new(name, self.w, self.h, alpha=True)
        im.pixels.foreach_set(self.px[::-1].astype(np.float32).ravel())
        im.pack()
        m = bpy.data.materials.new("img:" + name)
        m.use_nodes = True
        tex = m.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image, tex.interpolation = im, "Closest"
        shader = m.node_tree.nodes["Principled BSDF"]
        m.node_tree.links.new(tex.outputs["Color"], shader.inputs["Base Color"])
        shader.inputs["Roughness"].default_value = 1
        return m


LETTERS = {
    "G": [" ## ", "#   ", "# ##", "#  #", " ## "], "i": ["#", " ", "#", "#", "#"], "b": ["#  ", "#  ", "## ", "# #", "## "],
    "e": ["    ", " ## ", "# ##", "##  ", " ###"], "l": ["#", "#", "#", "#", "#"], "o": ["    ", " ## ", "#  #", "#  #", " ## "],
    "t": [" # ", "###", " # ", " # ", " ##"], "P": ["### ", "#  #", "### ", "#   ", "#   "], "R": ["### ", "#  #", "### ", "# # ", "#  #"],
    "I": ["#", "#", "#", "#", "#"], "V": ["#   #", "#   #", " # # ", " # # ", "  #  "], "E": ["###", "#  ", "## ", "#  ", "###"], " ": ["  "] * 5,
}


def skin(o, material, uv, where=lambda p: True):
    """Colle une image : uv(point) donne sa place, y vers le bas, sur les faces choisies."""
    mesh = o.data
    layer = mesh.uv_layers.get("UVMap") or mesh.uv_layers.new(name="UVMap")
    mesh.materials.append(material)
    k = len(mesh.materials) - 1
    for p in mesh.polygons:
        if where(p):
            p.material_index = k
            for li in p.loop_indices:
                u, v = uv(mesh.vertices[mesh.loops[li].vertex_index].co)
                layer.data[li].uv = (u, 1 - v)
    return o


def smooth(points, n=5):
    """Une ligne courbe qui passe par tous ces points."""
    p = [Vector(q) for q in points]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1:i + 3]
        for k in range(n):
            t = k / n
            out.append(0.5 * (b * 2 + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * t * t + (b * 3 - a - c * 3 + d) * t ** 3))
    return out + [p[-2]]


def taper(sizes, n):
    return [float(np.interp(i / (n - 1), np.linspace(0, 1, len(sizes)), sizes)) for i in range(n)]


def limb(points, sizes, color, sides=7, n=4):
    line = smooth(points, n)
    return tube(line, taper(sizes, len(line)), color, sides=sides)


def cloth(at, nu, nv, thick, color, back=None, soft=0.35, art=None, flip=False, both=False):
    """Une pièce souple et épaisse, tendue sur at(u, v), aux bords amincis. color, back : une couleur, ou color(i, j).
    art : l'image collée devant (v vers le bas). flip : le devant est de l'autre côté. both : l'image au dos aussi."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    e = 1e-3
    front, rear = [], []
    for j in range(nv + 1):
        a, b = [], []
        for i in range(nu + 1):
            u, v = i / nu, j / nv
            p = at(u, v)
            du = at(min(1, u + e), v) - at(max(0, u - e), v)
            dv = at(u, min(1, v + e)) - at(u, max(0, v - e))
            n = dv.cross(du) if flip else du.cross(dv)
            n = n.normalized() if n.length > 1e-9 else Vector((0, 1, 0))
            t = thick / 2 * (soft if i in (0, nu) or j in (0, nv) else 1)
            a.append(bm.verts.new(p + n * t))
            b.append(bm.verts.new(p - n * t))
        front.append(a)
        rear.append(b)
    tints = []
    pick = lambda c, i, j: c(i, j) if callable(c) else c
    def face(vs, tint, uvs=None):
        try:
            f = bm.faces.new(vs)
        except ValueError:
            return
        tints.append(tint)
        for l, q in zip(f.loops, uvs or [(0, 0)] * 4):
            l[uv].uv = (q[0], 1 - q[1])
    for j in range(nv):
        for i in range(nu):
            q = [(i / nu, j / nv), ((i + 1) / nu, j / nv), ((i + 1) / nu, (j + 1) / nv), (i / nu, (j + 1) / nv)]
            face((front[j][i], front[j][i + 1], front[j + 1][i + 1], front[j + 1][i]), "art" if art else pick(color, i, j), q)
            face((rear[j][i + 1], rear[j][i], rear[j + 1][i], rear[j + 1][i + 1]), "art" if both else pick(back or color, i, j), (q[1], q[0], q[3], q[2]))
    for i in range(nu):
        face((front[0][i + 1], front[0][i], rear[0][i], rear[0][i + 1]), pick(color, i, 0))
        face((front[nv][i], front[nv][i + 1], rear[nv][i + 1], rear[nv][i]), pick(color, i, nv - 1))
    for j in range(nv):
        face((front[j][0], front[j + 1][0], rear[j + 1][0], rear[j][0]), pick(color, 0, j))
        face((front[j + 1][nu], front[j][nu], rear[j][nu], rear[j + 1][nu]), pick(color, nu - 1, j))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new("m")
    bm.to_mesh(mesh)
    bm.free()
    names = list(dict.fromkeys(tints))
    for t in names:
        mesh.materials.append(art if t == "art" else paint(t))
    for p, t in zip(mesh.polygons, tints):
        p.material_index = names.index(t)
        p.use_smooth = True
    o = bpy.data.objects.new("o", mesh)
    bpy.context.collection.objects.link(o)
    return o


# --- Les disquettes ---------------------------------------------------------------------------

def disk(name, body, dark, light, private):
    s.reset()
    W, H, T, N = 0.90, 0.94, 0.09, 256
    a = Art(N, N, body)
    # Le plastique moulé : un filet clair en haut, sombre en bas, la glissière du volet, des stries pour les doigts.
    a.put(a.box(8, 8, 240, 240) & ~a.box(12, 12, 232, 232), dark)
    a.put(a.box(8, 8, 240, 2) | a.box(8, 8, 2, 240), light)
    a.put(a.box(44, 0, 168, 92), dark)
    a.put(a.box(44, 90, 168, 2), light)
    a.put(a.box(116, 14, 28, 62), "2a2026")
    a.put(a.box(120, 18, 20, 54), "5b4636")
    a.put(a.box(120, 18, 6, 54), "8a6b4e")
    a.put(a.box(156, 18, 20, 54), "1d1a26")
    for side in (18, 224):
        for k in range(7):
            a.put(a.box(side, 26 + 8 * k, 14, 2), dark)
            a.put(a.box(side, 28 + 8 * k, 14, 2), light)
    for k in range(5):
        a.put(a.box(24 - 2 * k + 0, 84 + 2 * k, 4 * k + 2, 2), light)
    # Le trou de protection et son petit volet.
    a.put(a.box(228, 230, 14, 14), "1d1a26")
    a.put(a.box(228, 238, 14, 6), light)
    # L'étiquette, un peu de travers dans son creux.
    a.put(a.box(26, 104, 196, 142), dark)
    a.put(a.box(28, 106, 192, 138), "e9dcc0" if private else "f6ecd2")
    if private:
        a.put(a.box(28, 106, 192, 10), "2a2026")
        a.write("PRIVE", 70, 140, "2a2026", 6)
        a.put(a.box(70 + 6 * 17, 132, 6, 4) | a.box(70 + 6 * 18, 128, 6, 4), "2a2026")
        for k, w in enumerate((2, 4, 2, 2, 6, 2, 4, 4, 2, 6, 2, 2, 4, 2)):
            a.put(a.box(40 + 7 * k, 206, w, 26), "2a2026")
        # Le cachet, avec la patte palmée du Terminus.
        a.put(a.disc(190, 214, 24), "a53131")
        a.put(a.disc(190, 214, 19), "d65d42")
        a.put(a.disc(190, 214, 17), "a53131")
        for x, y in ((180, 206), (190, 203), (200, 206)):
            a.put(a.box(x - 1, y - 2, 3, 16), "f7be4a")
        a.put(a.box(182, 218, 17, 5), "f7be4a")
    else:
        a.put(a.box(28, 106, 192, 34), "c8463a")
        a.put(a.box(28, 138, 192, 2), "8c2f34")
        for k in range(4):
            a.put(a.box(36, 164 + 20 * k, 176, 2), "b9c7d6")
        # Le vrai bar du lac, dessiné par Papa, et un bout de ruban adhésif.
        a.fish("bar_commun", 74, 168, 130)
        a.put(a.box(196, 98, 34, 16), "e8d08a")
        a.put(a.box(196, 98, 34, 2) | a.box(196, 98, 2, 16), "fff0b8")
    for k in range(26):
        # L'usure du papier.
        x, y = random.Random(k).randrange(30, 216, 2), random.Random(k + 99).randrange(108, 240, 2)
        if (a.px[y, x, :3].sum() > 2.5):
            a.tone(a.box(x, y, 2, 2), 0.93)
    b = Art(128, 128, body)
    b.put(b.box(4, 4, 120, 120) & ~b.box(6, 6, 116, 116), dark)
    b.put(b.box(22, 0, 84, 46), dark)
    b.put(b.box(58, 7, 14, 31), "2a2026")
    b.put(b.box(60, 9, 10, 27), "5b4636")
    b.put(b.disc(64, 76, 23), dark)
    b.put(b.disc(64, 76, 21), "1d1a26")
    for x, y in ((12, 116), (116, 116), (12, 12), (116, 12)):
        b.put(b.disc(x, y, 3), dark)
        b.put(b.box(x - 1, y, 2, 1), light)
    shape = rounded(W, H, 0.05, 4)
    case = slab(shape, T, body, 0.018, side=body)
    front, rear = a.material(name), b.material(name + "_dos")
    skin(case, front, lambda p: (0.5 - p.x / W, 0.5 - p.z / H), lambda p: p.normal.y > 0.9)
    skin(case, rear, lambda p: (0.5 + p.x / W, 0.5 - p.z / H), lambda p: p.normal.y < -0.9)
    hub = [lathe([(0.0, 0.012), (0.110, 0.012), (0.122, 0.0)], (0, -T / 2 - 0.001, -0.09), "aab2c4", rot(math.pi / 2), 20),
           slab([(-0.022, -0.02), (0.022, -0.02), (0.022, 0.02), (-0.022, 0.02)], 0.006, "1d1a26", at=(0, -T / 2 - 0.014, -0.09)),
           slab([(-0.03, -0.012), (0.03, -0.012), (0.03, 0.012), (-0.03, 0.012)], 0.006, "1d1a26", at=(0.075, -T / 2 - 0.014, -0.09))]
    case = group("Corps", [case] + hub)
    # Le volet de métal : il enveloppe la tranche, et glisse pour montrer le disque.
    metal, edge, hot = "b8c0d0", "7f88a0", "e8edf6"
    parts = []
    cx, zt, zb = 0.0, H / 2 + 0.010, 0.145
    for f in (1, -1):
        y = f * (T / 2 + 0.007)
        def bar(x0, x1, z0, z1, c, y=y, t=0.012):
            parts.append(slab([(x0, z0), (x1, z0), (x1, z1), (x0, z1)], t, c, at=(cx, y, 0)))
        bar(-0.215, -0.105, zb, zt, metal)
        bar(-0.105, 0.0, zb, 0.195, metal)
        bar(-0.105, 0.0, 0.420, zt, metal)
        bar(0.0, 0.215, zb, zt, metal)
        bar(0.150, 0.165, zb + 0.02, zt - 0.03, edge, y + f * 0.006, 0.004)
        bar(0.180, 0.195, zb + 0.02, zt - 0.03, edge, y + f * 0.006, 0.004)
        bar(0.035, 0.060, zb + 0.004, zt - 0.004, hot, y + f * 0.006, 0.003)
        bar(-0.215, 0.215, zb, zb + 0.012, edge, y + f * 0.006, 0.004)
    parts.append(slab([(-0.215, zt - 0.008), (0.215, zt - 0.008), (0.215, zt + 0.006), (-0.215, zt + 0.006)], T + 0.026, metal))
    lid = group("Volet", parts)
    finish([case, lid], depth=0.05, dark=0.5)
    save(name)


def disquette():
    disk("disquette", "3b63a8", "27447c", "6b93d6", False)


def disquette_6():
    disk("disquette_6", "5a3488", "3a1f5e", "8d62c4", True)


# --- La clé des scarabées ---------------------------------------------------------------------

GOLD, GOLD2, GOLD3 = "d8952c", "f4c04c", "9a5a22"


def cle_scarabees():
    s.reset()
    parts = []
    # La tige, ses bagues, et un panneton en trois flammes.
    parts.append(lathe([(0.0, -0.735), (0.040, -0.725), (0.050, -0.70), (0.050, -0.20), (0.062, -0.16), (0.062, -0.10), (0.05, -0.06), (0.05, 0.02), (0.0, 0.02)], (0, 0, 0), GOLD, n=14))
    for z, r in ((-0.665, 0.066), (-0.345, 0.064), (-0.205, 0.078), (-0.085, 0.082)):
        parts.append(lathe([(0.04, z - 0.026), (r, z - 0.014), (r, z + 0.014), (0.04, z + 0.026)], (0, 0, 0), GOLD2, n=12))
    for z, long, high in ((-0.415, 0.245, 0.060), (-0.510, 0.315, 0.070), (-0.605, 0.215, 0.060)):
        # Une dent en flamme : ronde, la pointe relevée.
        parts.append(slab([(0.02, z - high / 2), (long * 0.72, z - high / 2), (long * 0.90, z - high * 0.30), (long, z + high * 0.55), (long * 0.80, z + high * 0.42), (long * 0.60, z + high / 2), (0.02, z + high / 2)], 0.075, GOLD, 0.006))
    parts.append(slab([(0.02, -0.655), (0.105, -0.655), (0.120, -0.640), (0.120, -0.385), (0.105, -0.370), (0.02, -0.370)], 0.060, GOLD3, 0.008))
    # Le corps, en un seul morceau du bout du ventre à la tête : rien ne flotte.
    abdomen = [(0.0, -0.115), (0.05, -0.105)]
    for i in range(6):
        z = -0.085 + 0.082 * i
        k = (z + 0.041 - 0.20) / 0.31
        r = 0.215 * math.sqrt(max(0.05, 1 - k * k))
        abdomen += [(r * 0.93, z), (r * 1.02, z + 0.038)]
    abdomen += [(0.13, 0.42), (0.0, 0.44)]
    parts.append(lathe(abdomen, (0, 0, 0), "3b2a5c", n=18, squash=(1, 0.42)))
    # Le corselet, du même émail que les élytres, ourlé d'or en bas et en haut.
    parts.append(ball((0, 0.012, 0.445), (0.205, 0.112, 0.092), "1c8a66", u=20, v=12))
    parts.append(ball((-0.075, 0.098, 0.478), (0.050, 0.020, 0.014), "5fd0a0", u=8, v=5, turn=rot(0, 0.28)))
    for z, k in ((0.402, 0.885), (0.500, 0.800)):
        parts.append(tube([(0.207 * k * math.cos(TAU * i / 22), 0.012 + 0.114 * k * math.sin(TAU * i / 22), z) for i in range(23)], 0.013, GOLD2, sides=5))
    parts.append(ball((0, 0.02, 0.552), (0.118, 0.080, 0.062), GOLD, u=18, v=12))
    for x in (-1, 1):
        parts.append(ball((0.078 * x, 0.075, 0.560), (0.030, 0.026, 0.030), "1a1520", u=10, v=8))
        parts.append(ball((0.070 * x, 0.099, 0.570), (0.009, 0.006, 0.009), "fff9ea", u=6, v=5))
        # Les deux pattes de devant portent la braise ; les autres s'arquent le long du corps.
        parts.append(limb([(0.10 * x, 0, 0.46), (0.235 * x, 0, 0.525), (0.245 * x, 0, 0.640), (0.13 * x, 0, 0.690), (0.045 * x, 0, 0.668)], [0.034, 0.036, 0.030, 0.027, 0.014], GOLD2))
        parts.append(limb([(0.13 * x, 0, 0.36), (0.315 * x, 0, 0.42), (0.385 * x, 0, 0.30), (0.405 * x, 0.01, 0.225)], [0.034, 0.038, 0.028, 0.012], GOLD2))
        parts.append(limb([(0.13 * x, 0, 0.12), (0.300 * x, 0, 0.115), (0.350 * x, 0, -0.02), (0.300 * x, 0.01, -0.115)], [0.034, 0.038, 0.028, 0.012], GOLD2))
    # La corne, d'une seule pièce avec la tête.
    parts.append(limb([(0, 0.05, 0.565), (0, 0.130, 0.600), (0, 0.150, 0.665), (0, 0.120, 0.715)], [0.042, 0.032, 0.022, 0.006], GOLD2, sides=9))
    # Le dessous : des plaques dorées au milieu du ventre.
    for i in range(5):
        w = 0.105 - 0.012 * abs(i - 2)
        parts.append(ball((0, -0.075, 0.035 + 0.078 * i), (w, 0.022, 0.030), GOLD, u=14, v=8))
    body = group("Corps", parts, keep=0.62)
    gem = group("Braise", [obj_flat(ball((0, 0, 0.735), (0.072, 0.066, 0.076), "ff8a2e", u=8, v=6))], (0, 0, 0.735))
    made = [body, gem]
    for x, tag in ((-1, "D"), (1, "G")):
        # Un élytre : une demi-coque épaisse, cerclée d'or, creusée de sillons ; sa charnière est à l'épaule.
        def half(u, v, x=x):
            z = 0.395 - 0.505 * v
            k = (z - 0.165) / 0.292
            q = math.sqrt(max(0.0, 1 - min(1.0, abs(k)) ** 2.4))
            a = 0.02 + 1.62 * u
            return Vector((x * (0.006 + math.sin(a) * 0.243 * q), 0.022 + math.cos(a) * 0.142 * q, z))
        def tint(i, j):
            if i in (0, 9) or j in (0, 10):
                return GOLD2
            return "0f5a45" if i in (3, 6) else "35b483" if i == 2 and 1 < j < 7 else "1c8a66"
        shell = group("Aile" + tag, [cloth(half if x > 0 else (lambda u, v: half(1 - u, v)), 10, 11, 0.022, tint if x > 0 else (lambda i, j: tint(9 - i, j)), GOLD3)], (0.055 * x, 0.06, 0.385))
        # Dessous, la vraie aile, pliée le long du dos.
        def veil(u, v, x=x):
            z = 0.37 - 0.47 * v
            w = 0.165 * math.sin(math.pi * min(1.0, 0.10 + 0.90 * v)) ** 0.6
            q = u if x > 0 else 1 - u
            return Vector((x * (0.012 + w * q), 0.100 + 0.018 * math.sin(math.pi * v) - 0.030 * q, z))
        vein = lambda i, j: "e8a23c" if (i if x > 0 else 3 - i) in (0, 2) else "ffeec4"
        wing = group("Voile" + tag, [cloth(veil, 4, 9, 0.008, vein)], (0.03 * x, 0.09, 0.37))
        made += [shell, wing]
    finish(made, depth=0.10, dark=0.55)
    save("cle_scarabees")


def obj_flat(o):
    for p in o.data.polygons:
        p.use_smooth = False
    return o


# --- Le cœur de lave --------------------------------------------------------------------------

def hearted(p, r=0.44):
    """Une boule, un peu tirée vers le cœur : deux bosses en haut, une pointe en bas."""
    z = p.z * 0.94 + 0.26 * abs(p.x) * (0.5 + 0.5 * p.z) - 0.10
    k = 1.0 - 0.20 * max(0.0, -p.z)
    return Vector((p.x * 1.04 * k, p.y * 0.86 * k, z)) * r


def coeur_lave():
    s.reset()
    dice = random.Random(5)
    core = ball((0, 0, 0), (1, 1, 1), "ffffff", u=28, v=20)
    for w in core.data.vertices:
        w.co = hearted(w.co) * 0.93
    core.name = "Noyau"
    sites = []
    for i in range(34):
        z = 1 - (i + 0.5) / 17
        a = i * 2.39996 + dice.uniform(-0.25, 0.25)
        q = math.sqrt(1 - z * z)
        sites.append(Vector((q * math.cos(a), q * math.sin(a), z + dice.uniform(-0.05, 0.05))).normalized())
    hull = bmesh.new()
    vs = [hull.verts.new(p) for p in sites]
    bmesh.ops.convex_hull(hull, input=vs)
    hull.normal_update()
    bm = bmesh.new()
    uv, uv2 = bm.loops.layers.uv.new("UVMap"), bm.loops.layers.uv.new("Pousse")
    col = bm.loops.layers.float_color.new("Color")
    rock = [rgb(c) for c in ("3a2a3a", "503f50", "2c1f2c", "463344")]
    lava, hot = rgb("ff8a2e"), rgb("ffd45d")
    # Trois plaques manquent : par là, on voit le feu.
    holes = {min(range(len(sites)), key=lambda i: (sites[i] - Vector(d).normalized()).length) for d in ((-0.35, 1, 0.1), (0.7, -0.6, 0.3), (0.2, 0.5, -0.8))}
    for i, v in enumerate(vs):
        if i in holes:
            continue
        c = sites[i]
        side = c.orthogonal().normalized()
        up = c.cross(side)
        around = sorted((f.normal.copy() for f in v.link_faces), key=lambda n: math.atan2(n.dot(up), n.dot(side)))
        # Deux centres de faces confondus feraient un pli.
        around = [n for k, n in enumerate(around) if (n - around[k - 1]).length > 0.03]
        high = 1.09 + dice.uniform(0, 0.10)
        rows = [[(hearted((c.lerp(n, 0.80 if deep < 1 else 0.90)).normalized()) * deep) for n in around] for deep in (0.90, 1.03)]
        rows.append([hearted(c.lerp(n, 0.58).normalized()) * high for n in around])
        top = hearted(c) * (high + 0.03)
        base = rock[i % 4]
        def face(points, levels):
            f = bm.faces.new([bm.verts.new(p) for p in points])
            f.normal_update()
            if f.normal.dot(c) < -0.2 and levels != "dessous":
                f.normal_flip()
            facet = 1.0 + 0.16 * noise.noise(f.calc_center_median() * 9)
            for l in f.loops:
                k = min(range(len(points)), key=lambda q: (points[q] - l.vert.co).length)
                deep = levels[k] if levels != "dessous" else 0
                shade = hot if deep == 0 else lava * 0.9 if deep == 0.5 else base * facet * (1.15 if deep == 3 else 1.0)
                l[col] = (*np.clip(shade, 0, 1), 1)
                l[uv].uv = (c.x, c.y)
                l[uv2].uv = (c.z, i / 34)
        n = len(around)
        for k in range(n):
            m = (k + 1) % n
            face((rows[0][k], rows[0][m], rows[1][m], rows[1][k]), (0, 0, 1, 1))
            face((rows[1][k], rows[1][m], rows[2][m], rows[2][k]), (1, 1, 2, 2))
            face((rows[2][k], rows[2][m], top), (2, 2, 3))
        face(rows[0], "dessous")
    # Deux artères de basalte, à la gueule rouge.
    def pipe(points, sizes, c):
        line = smooth(points, 3)
        made = tube(line, taper(sizes, len(line)), "ffffff", sides=8, flat=True)
        me = made.data
        end = line[-1]
        for p in me.polygons:
            f = bm.faces.new([bm.verts.new(me.vertices[q].co) for q in p.vertices])
            mouth = len(p.vertices) > 4 and (p.center - end).length < 0.03
            facet = 1.0 + 0.2 * noise.noise(p.center * 11)
            for l in f.loops:
                near = (l.vert.co - end).length < sizes[-1] * 1.15
                shade = hot if mouth else rgb("c9502a") if near else rock[1] * facet
                l[col] = (*np.clip(shade, 0, 1), 1)
                l[uv].uv = (c.x, c.y)
                l[uv2].uv = (c.z, 0.5)
        bpy.data.objects.remove(made)
    pipe([(-0.10, 0.02, 0.28), (-0.13, 0.03, 0.44), (-0.22, 0.05, 0.52)], [0.095, 0.078, 0.088], Vector((-0.3, 0, 0.95)))
    pipe([(0.12, -0.02, 0.28), (0.13, -0.02, 0.42), (0.18, -0.05, 0.56), (0.27, -0.06, 0.60)], [0.115, 0.095, 0.085, 0.092], Vector((0.3, 0, 0.95)))
    mesh = bpy.data.meshes.new("Croute")
    bm.to_mesh(mesh)
    bm.free()
    hull.free()
    mesh.materials.append(paint("ffffff"))
    crust = bpy.data.objects.new("Croute", mesh)
    bpy.context.collection.objects.link(crust)
    mesh.color_attributes.active_color = mesh.color_attributes["Color"]
    mesh.color_attributes.render_color_index = 0
    save("coeur_lave")


# --- Les morceaux de la forge -------------------------------------------------------------------

def ecailles_roc():
    s.reset()
    N = 64
    a = Art(N, N, "527173")
    # Des stries de croissance, des éclats clairs, et les fissures orange du poisson roc.
    far = np.hypot((a.x - 31.5) * 1.05, a.y + 6)
    for k, c in enumerate(("47636a", "527173", "648689", "7a9a9c", "93adae")):
        a.put(far > 14 + 11 * k, c)
        a.put((far > 13 + 11 * k) & (far < 14.6 + 11 * k), "33474f")
    dice = random.Random(3)
    for k in range(34):
        x, y = dice.randrange(4, 58), dice.randrange(8, 60)
        a.tone(a.box(x, y, dice.choice((2, 3, 5)), 2), dice.choice((0.84, 1.16)))
    for x, y in ((20, 22), (46, 34)):
        for k in range(9):
            a.put(a.box(x, y, 2, 2), "f08a3c" if k % 4 else "ffd45d")
            a.put(a.box(x, y + 2, 2, 1), "2a1c22")
            x += dice.choice((-2, 2, 1))
            y += 2
    # L'arête, usée et claire.
    a.tone(a.box(28, 6, 4, 54), 1.18)
    a.tone(a.box(32, 6, 4, 54), 0.78)
    art = a.material("ecaille")
    def scale(size, m):
        """Une écaille de pierre : la racine étroite en haut, large au milieu, en pointe en bas, une arête sur toute sa longueur."""
        n = 14
        chip = [dice.uniform(0.95, 1.03) for _ in range(n)]
        def edge(k, r):
            a = TAU * k / n
            x, z = math.sin(a) * 0.56, math.cos(a)
            x *= 1 - 0.42 * max(0.0, z) ** 1.5 - 0.62 * max(0.0, -z) ** 2.4
            return x * r * chip[k % n], z * (0.52 if z > 0 else 0.66) * r * chip[k % n]
        bm = bmesh.new()
        def ring_(r, y):
            return [bm.verts.new(m @ (Vector((x, y - 0.20 * abs(x) - 0.20 * z * z, z - 0.47)) * size)) for x, z in (edge(k, r) for k in range(n))]
        rows = [ring_(0.42, 0.125), ring_(0.84, 0.110), ring_(1.0, 0.055), ring_(1.0, -0.045), ring_(0.86, -0.075)]
        mid = lambda y: bm.verts.new(m @ (Vector((0, y, -0.47)) * size))
        top, low = mid(0.130), mid(-0.075)
        for k in range(n):
            q = (k + 1) % n
            bm.faces.new((top, rows[0][k], rows[0][q]))
            for a_, b_ in zip(rows, rows[1:]):
                bm.faces.new((a_[k], b_[k], b_[q], a_[q]))
            bm.faces.new((low, rows[-1][q], rows[-1][k]))
        back = m.inverted()
        o = obj(bm, "5b7779", flat=True)
        def flat(p):
            p = back @ p / size
            return 0.5 - p.x / 1.12, 0.44 - (p.z + 0.47) / 1.22
        front = (m.to_3x3() @ Vector((0, 1, 0))).normalized()
        return skin(o, art, flat, lambda p: p.normal.dot(front) > 0.35)
    parts = []
    # Empilées à plat, en rosace : chacune couvre le joint des deux du dessous.
    for row, (count, size, tilt, up, out) in enumerate(((6, 0.60, 1.38, -0.180, 0.06), (5, 0.54, 1.27, -0.045, 0.03), (3, 0.48, 1.16, 0.085, 0.00))):
        for k in range(count):
            turn = TAU * (k + 0.5 * (row % 2) + dice.uniform(-0.09, 0.09)) / count
            lean = Matrix.Rotation(turn, 4, "Z") @ Matrix.Translation((0, out, up + dice.uniform(-0.01, 0.01))) @ Matrix.Rotation(tilt + dice.uniform(-0.07, 0.07), 4, "X") @ Matrix.Rotation(0.13 + dice.uniform(-0.05, 0.05), 4, "Y")
            parts.append(scale(size * dice.uniform(0.95, 1.06), lean))
    # La plus belle, posée de biais sur le dessus, et une autre glissée contre le tas.
    parts.append(scale(0.46, Matrix.Rotation(0.5, 4, "Z") @ Matrix.Translation((0, -0.17, 0.175)) @ Matrix.Rotation(1.30, 4, "X")))
    parts.append(scale(0.50, Matrix.Rotation(-0.55, 4, "Z") @ Matrix.Translation((0, 0.40, 0.10)) @ Matrix.Rotation(0.66, 4, "X")))
    # Le cœur du tas, plein et sombre : aucun jour entre elles, même par-dessous.
    parts.append(lathe([(0.0, -0.375), (0.44, -0.375), (0.50, -0.30), (0.36, -0.13), (0.24, 0.0), (0.12, 0.10), (0.0, 0.12)], (0, 0, 0), "2c3b44", n=14))
    pile = group("Tas", parts)
    pile.data.transform(Matrix.Translation((0, 0, 0.04)))
    finish([pile], depth=0.16, dark=0.62, tint="141826")
    save("ecailles_roc")


def cuir_murene():
    s.reset()
    W, H = 128, 96
    a = Art(W, H, "a53131")
    # La peau de la murène : ses rayures sombres en biais, un ventre plus clair, le grain du cuir grillé.
    dice = random.Random(8)
    a.put(a.y > 62, "bd4236")
    a.put(a.y > 80, "d65d42")
    a.put(a.y < 14, "7e2730")
    for k in range(7):
        bow = a.x - (12 + 19 * k) - 7 * np.sin(a.y / 15.0) - 0.16 * a.y
        wide = 4.2 * (1 - (a.y - 34) ** 2 / 2600.0)
        a.put((abs(bow) < wide) & (a.y < 78), "4a1a2a")
        a.put((bow > wide) & (bow < wide + 1.6) & (a.y < 72), "d65d42")
    for k in range(90):
        x, y = dice.randrange(0, W, 2), dice.randrange(0, H, 2)
        a.tone(a.box(x, y, 2, 1), dice.choice((0.86, 1.13)))
    # Un ourlet, cousu de gros points.
    rim = np.minimum(np.minimum(a.x, W - 1 - a.x), np.minimum(a.y, H - 1 - a.y))
    a.put(rim < 5, "5a1f2c")
    a.put((rim == 2) & (((a.x + a.y) // 4) % 2 == 0), "f7be4a")
    art = a.material("cuir")
    def fold(p, corner, way, r):
        """Au-delà d'une ligne, la peau s'enroule vers nous."""
        t = (Vector((p.x, p.z)) - Vector(corner)).dot(Vector(way))
        if t <= 0:
            return p
        a_ = min(t / r, math.pi)
        rest = max(0.0, t - math.pi * r)
        back = r * math.sin(a_) - rest - t
        return p + Vector((way[0] * back, r * (1 - math.cos(a_)), way[1] * back))
    def hide(u, v):
        q = 2 * u - 1
        x = -q * (0.50 + 0.05 * math.cos(v * 5.6) - 0.05 * math.sin(math.pi * v))
        z = 0.38 - 0.80 * v + 0.035 * math.sin(q * 4.2) * (1 - 2 * v) - 0.05 * q * q
        y = (0.030 + 0.065 * v) * math.sin(q * 5.4 + 0.9 * v) - 0.05 * math.sin(math.pi * v)
        p = Vector((x, y, z))
        p = fold(p, (-0.27, -0.17), (-0.74, -0.67), 0.062)
        return fold(p, (0.36, 0.30), (0.72, 0.69), 0.050)
    skin_ = cloth(hide, 26, 20, 0.034, "8c2f34", "e3a184", soft=0.6, art=art, flip=True)
    # Sa crête jaune, encore attachée au bord du haut.
    def crest(u, v):
        bump = 0.075 + 0.055 * abs(math.sin(u * math.pi * 5.5))
        k = 0.10 + 0.80 * u
        a_, b_ = hide(k, 0.0), hide(k, 0.02)
        way = (a_ - b_).normalized()
        return a_ - way * 0.018 + way * bump * (1 - v) + Vector((0, 0.028 * math.sin(u * 34), 0)) * (1 - v)
    fin = cloth(crest, 33, 3, 0.020, lambda i, j: "ffdc80" if j == 0 else "f7be4a" if i % 3 else "d98a2c")
    whole = group("Cuir", [skin_, fin])
    finish([whole], depth=0.14, dark=0.55, tint="2a0f1c")
    # Le bas ondule, le haut est tenu.
    weigh(whole, lambda p: max(0.0, (0.20 - p.z) / 0.62))
    save("cuir_murene")


def weigh(o, how):
    """Combien chaque point flotte (scripts : shaders/flutter.gdshaderinc) : gardé dans l'opacité de sa couleur."""
    layer = o.data.color_attributes["Color"]
    for l in o.data.loops:
        c = layer.data[l.index].color
        layer.data[l.index].color = (c[0], c[1], c[2], max(0.0, min(1.0, how(o.data.vertices[l.vertex_index].co))))


# --- La braise, et sa cage ----------------------------------------------------------------------

def braise():
    s.reset()
    IRON, IRON2, IRON3 = "3a2f38", "574853", "241c26"
    parts = []
    # Le socle : trois marches, des pieds griffus, un lit de charbons.
    parts.append(lathe([(0.0, -0.50), (0.27, -0.50), (0.30, -0.475), (0.30, -0.43), (0.255, -0.41), (0.255, -0.375), (0.285, -0.36), (0.285, -0.32), (0.25, -0.305), (0.20, -0.335), (0.0, -0.345)], (0, 0, 0), IRON, n=24))
    parts.append(lathe([(0.262, -0.408), (0.268, -0.400), (0.268, -0.386), (0.262, -0.378)], (0, 0, 0), "b5763a", n=24))
    for k in range(4):
        c, d = math.cos(TAU * (k + 0.5) / 4), math.sin(TAU * (k + 0.5) / 4)
        parts.append(limb([(0.22 * c, 0.22 * d, -0.46), (0.31 * c, 0.31 * d, -0.485), (0.33 * c, 0.33 * d, -0.555), (0.385 * c, 0.385 * d, -0.575)], [0.05, 0.045, 0.036, 0.016], IRON2, sides=7, n=3))
    dice = random.Random(2)
    for k in range(13):
        a = k * 2.4
        r = 0.045 * math.sqrt(k)
        o = ball((r * math.cos(a), r * math.sin(a), -0.315 + 0.02 * (k % 3)), (0.055, 0.05, 0.042), "4a2028" if k % 3 else "ff7a2a", turn=rot(k, k * 2), u=6, v=4)
        parts.append(obj_flat(o))
    # Huit barreaux. Devant, deux ont plié : elle a déjà poussé là.
    bulge = lambda z: float(np.interp(z, [-0.32, -0.18, 0.02, 0.20, 0.36], [0.245, 0.335, 0.365, 0.315, 0.165]))
    for k in range(8):
        a = TAU * (k + 0.5) / 8
        line = []
        for z in np.linspace(-0.335, 0.375, 9):
            push = math.exp(-((z - 0.03) / 0.15) ** 2)
            a2, r = a, bulge(z)
            if k == 1:
                a2, r = a - 0.20 * push, r + 0.035 * push
            if k == 2:
                a2, r = a + 0.20 * push, r + 0.035 * push
            line.append((r * math.cos(a2), r * math.sin(a2), z))
        parts.append(tube(line, 0.0225, IRON2 if k not in (1, 2) else "8a3a34", sides=6))
        for z in (-0.32, 0.36):
            parts.append(ball((bulge(z) * math.cos(a), bulge(z) * math.sin(a), z), (0.034,) * 3, "b5763a", u=6, v=5))
    for z, open_ in ((-0.185, False), (0.195, False)):
        r = bulge(z) + 0.006
        parts.append(tube([(r * math.cos(TAU * i / 28), r * math.sin(TAU * i / 28), z) for i in range(29)], 0.020, IRON, sides=6))
    # Le chapeau, ses ouïes, l'anneau, et le cadenas de laiton.
    parts.append(lathe([(0.0, 0.33), (0.19, 0.335), (0.215, 0.35), (0.215, 0.385), (0.175, 0.405), (0.150, 0.455), (0.075, 0.500), (0.055, 0.530), (0.0, 0.535)], (0, 0, 0), IRON, n=24))
    parts.append(lathe([(0.219, 0.356), (0.224, 0.362), (0.224, 0.374), (0.219, 0.380)], (0, 0, 0), "b5763a", n=24))
    for k in range(6):
        a = TAU * k / 6
        parts.append(ball((0.140 * math.cos(a), 0.140 * math.sin(a), 0.452), (0.020, 0.020, 0.024), "ff9a3c", u=8, v=5))
    parts.append(lathe([(0.0, 0.52), (0.034, 0.53), (0.040, 0.55), (0.028, 0.575), (0.0, 0.58)], (0, 0, 0), "b5763a", n=12))
    parts.append(ring((0, 0, 0.655), 0.090, 0.019, IRON2, n=18))
    lock = Vector((0, 0.352, -0.205))
    parts.append(slab([(x * 1.0, z) for x, z in rounded(0.115, 0.10, 0.025, 3)], 0.05, "e0a23c", 0.010, at=lock + Vector((0, 0.03, -0.05))))
    parts.append(ring(lock + Vector((0, 0.03, 0.0)), 0.034, 0.011, "8a93a6", n=10, arc=math.pi))
    parts.append(ball(lock + Vector((0, 0.058, -0.045)), (0.013, 0.006, 0.015), IRON3, u=8, v=5))
    parts.append(slab([(-0.006, -0.02), (0.006, -0.02), (0.006, 0.0), (-0.006, 0.0)], 0.006, IRON3, at=lock + Vector((0, 0.057, -0.055))))
    cage = group("Cage", parts, (0, 0, -0.55), keep=0.70)
    finish([cage], depth=0.12, dark=0.45, light=((0, 0, 0.0), "ff8a2e", 0.62))
    save("braise")


# --- La plume de phénix -------------------------------------------------------------------------

def plume():
    s.reset()
    spine = lambda t: Vector((0.07 * math.sin(t * 2.6) - 0.02, 0.05 * math.sin(t * 3.0), -0.72 + 1.32 * t))
    parts = [tube([spine(i / 16) for i in range(17)], taper([0.022, 0.024, 0.020, 0.012, 0.004], 17), "fff0d0", sides=7)]
    ramp = ["7e1f30", "a53131", "cf4a30", "ef7a34", "f7a63c", "ffc94e", "ffe28a"]
    def barb(t, x, k):
        root = spine(t)
        up = (spine(min(1, t + 0.02)) - spine(t - 0.02)).normalized()
        long = (0.43 - 0.07 * ((k * 7) % 3)) * (math.sin(math.pi * min(1.0, (t - 0.12) / 0.92)) ** 0.62) + 0.03
        if (k, x) in ((5, 1), (9, -1)):
            long *= 0.72
        lean = 1.02 - 0.62 * t
        way = (Vector((x, 0, 0)) * math.sin(lean) + up * math.cos(lean)).normalized()
        fat = 0.082 * (1 - 0.35 * t)
        def at(u, v):
            u = u if x > 0 else 1 - u
            along = v * long
            curl = way * along + up * 0.30 * along * v
            wide = fat * (math.sin(math.pi * (0.14 + 0.86 * v)) ** 0.8 if v < 0.98 else 0.02) * (u - 0.5) * 2
            side = up - way * up.dot(way)
            return root + curl + side.normalized() * -wide + Vector((0, 0.012 * (k % 2) + 0.05 * v * v + 0.018 * math.cos(math.pi * (u - 0.5)), 0))
        def tint(i, j):
            heat = 0.9 + 3.0 * t + 0.62 * j + (0.35 if k % 2 else 0)
            return ramp[int(min(6, heat))]
        return cloth(at, 2, 5, 0.016, tint, soft=0.3)
    n = 13
    for k in range(n):
        t = 0.24 + 0.70 * k / (n - 1)
        for x in (-1, 1):
            parts.append(barb(t + 0.012 * x, x, k))
    # La pointe, et son œil d'or.
    def tip(u, v):
        q = 2 * u - 1
        return spine(0.90) + Vector((-q * 0.105 * math.sin(math.pi * (0.10 + 0.90 * v)) ** 0.8, 0.045 + 0.02 * (1 - q * q), 0.235 * v))
    parts.append(cloth(tip, 4, 7, 0.018, lambda i, j: "ffe28a" if j > 4 or i in (0, 3) else "ffc94e", soft=0.3))
    eye = spine(0.90) + Vector((0, 0.072, 0.085))
    for f in (1, -1):
        for r, c, d in ((0.060, "cf4a30", 0.0), (0.042, "7e1f30", 0.004), (0.022, "57e0c8", 0.008)):
            parts.append(ball(Vector((eye.x, eye.y - (0 if f > 0 else 0.046) + f * d, eye.z - (0.06 - r) * 0.5)), (r, 0.010, r * 1.35), c, u=14, v=8))
    # Le duvet du bas, qui rebique.
    for k in range(8):
        x = -1 if k % 2 else 1
        t = 0.10 + 0.018 * k
        a = spine(t)
        parts.append(limb([a, a + Vector((0.05 * x, 0.02, 0.035)), a + Vector((0.10 * x, 0.03 * (k % 3 - 1), 0.015)), a + Vector((0.115 * x, 0.02 * (k % 3 - 1), -0.03))], [0.020, 0.022, 0.016, 0.004], "ffd9b0" if k % 3 else "ffb27a", sides=6, n=3))
    whole = group("Plume", parts)
    finish([whole], depth=0.07, dark=0.26, tint="a5313a")
    weigh(whole, lambda p: min(1.0, abs(p.x - spine((p.z + 0.72) / 1.32).x) / 0.30) if p.z > -0.52 else 0.0)
    save("plume")


# --- La moitié d'écharpe ------------------------------------------------------------------------

def scarf_half(name, side):
    """side 1 : la moitié de Gibelotte, brodée. side -1 : l'autre, sans nom, coupée du côté opposé. Posées bord à bord, elles se recollent."""
    s.reset()
    W, H = 224, 44
    a = Art(W, H, "c8372e")
    # Rayée ; le dernier carré blanc, plus large, est brodé.
    CREAM_, RED_ = "f6ecd8", "c8372e"
    edges = [(0, 14, CREAM_), (14, 34, RED_), (34, 54, CREAM_), (54, 74, RED_), (74, 94, CREAM_), (94, 104, RED_), (104, 210, CREAM_), (210, 224, RED_)]
    for x0, x1, c in edges:
        a.put(a.box(x0, 0, x1 - x0, H), c)
    # Le tricot : des mailles en V, rang par rang.
    for x in range(0, W, 4):
        for y in range(0, H, 4):
            a.tone(a.box(x, y, 1, 2) | a.box(x + 1, y + 1, 1, 2) | a.box(x + 2, y + 1, 1, 2) | a.box(x + 3, y, 1, 2), 1.10)
            a.tone(a.box(x, y + 2, 1, 2) | a.box(x + 3, y + 2, 1, 2) | a.box(x + 1, y + 3, 2, 1), 0.86)
    # Un liseré de côtes, en haut et en bas.
    a.tone((a.y < 4) | (a.y >= H - 4), 0.90)
    if side > 0:
        a.write("Gibelotte", 105, 15, "2a4f9c", 3)
    art = a.material("tricot" if side > 0 else "tricot_2")
    def at(u, v):
        # u : 0 à la coupe (à gauche de qui regarde), 1 à la frange.
        x = 0.86 - 1.62 * u
        z = 0.12 * math.sin(u * 5.6 + 0.5) + 0.03 * math.sin(u * 13)
        y = 0.13 * math.sin(u * 7.4) * (0.4 + 0.6 * u)
        slope = 0.12 * 5.6 * math.cos(u * 5.6 + 0.5) / 1.62
        twist = 0.35 * math.sin(u * 6.5 + 1.0)
        q = 0.5 - v
        across = Vector((slope * 0.9, math.sin(twist), math.cos(twist))).normalized()
        pucker = 1 - 0.10 * math.sin(math.pi * u) ** 2
        return Vector((x * side, y + 0.02 * math.cos(q * 6), z)) + across * q * 0.42 * pucker
    # Le tricot des deux côtés : au dos, la broderie se lit à l'envers.
    parts = [cloth(at, 44, 5, 0.075, "b03a30", soft=0.55, art=art, flip=side > 0, both=True)]
    # La frange, nouée brin par brin.
    for k in range(7):
        v = (k + 0.5) / 7
        a0 = at(1.0, v)
        c = RED_ if k % 2 else CREAM_
        drop = Vector((-0.10 * side, 0.02 * (k % 3 - 1), -0.025 - 0.012 * (k % 3)))
        parts.append(ball(a0 + Vector((-0.018 * side, 0, 0)), (0.030, 0.032, 0.027), c, u=8, v=6))
        for f in (-1, 1):
            parts.append(limb([a0 + Vector((-0.02 * side, 0, 0)), a0 + drop * 0.7 + Vector((0, 0.012 * f, 0.012 * f)), a0 + drop * 1.75 + Vector((0, 0.02 * f, 0.022 * f - 0.02))], [0.018, 0.020, 0.011], c, sides=5, n=3))
    # La coupe : nette, avec trois fils qui dépassent.
    for v, up in ((0.16, 0.05), (0.52, -0.04), (0.84, 0.03)):
        a0 = at(0.0, v)
        parts.append(limb([a0 - Vector((0.02 * side, 0, 0)), a0 + Vector((0.04 * side, 0.01, up * 0.4)), a0 + Vector((0.065 * side, 0.02, up)), a0 + Vector((0.055 * side, 0.045, up * 1.7))], [0.011, 0.010, 0.009, 0.005], "e06a52", sides=5, n=3))
    whole = group("Echarpe", parts)
    finish([whole], depth=0.12, dark=0.40, tint="3a1428")
    weigh(whole, lambda p: 0.25 + 0.75 * max(0.0, min(1.0, (0.86 - p.x * side) / 1.8)))
    save(name)


def demi_echarpe():
    scarf_half("demi_echarpe", 1)


def demi_echarpe_2():
    scarf_half("demi_echarpe_2", -1)


# --- La clé du phare ------------------------------------------------------------------------------

def cle_phare():
    s.reset()
    STEEL, STEEL2, DARK_, RED_, WHITE_ = "5f7f9e", "8fb0c8", "38506e", "cf4238", "f7f0e2"
    parts = [lathe([(0.0, -0.735), (0.036, -0.728), (0.046, -0.705), (0.046, -0.30), (0.0, -0.30)], (0, 0, 0), STEEL, n=14)]
    # Le panneton : deux vagues qui déferlent.
    def wave(z, long, high):
        crest = [(0.03, z), (long * 0.55, z), (long * 0.80, z + high * 0.18), (long * 0.97, z + high * 0.52), (long, z + high * 0.80), (long * 0.90, z + high * 1.02), (long * 0.74, z + high),
                 (long * 0.82, z + high * 0.80), (long * 0.78, z + high * 0.58), (long * 0.62, z + high * 0.50), (long * 0.42, z + high * 0.66), (0.03, z + high * 0.90)]
        return slab(crest, 0.070, STEEL2, 0.003, side=STEEL)
    parts += [wave(-0.690, 0.27, 0.125), wave(-0.525, 0.215, 0.115)]
    key = len(parts)
    for z, r in ((-0.375, 0.062), (-0.71, 0.056)):
        parts.append(lathe([(0.04, z - 0.022), (r, z - 0.014), (r, z + 0.014), (0.04, z + 0.022)], (0, 0, 0), STEEL2, n=14))
    # Le rocher, puis la tour rayée.
    dice = random.Random(4)
    for k in range(9):
        a = TAU * k / 9
        r = dice.uniform(0.045, 0.065)
        parts.append(obj_flat(ball((0.075 * math.cos(a), 0.075 * math.sin(a), -0.285 + dice.uniform(-0.015, 0.02)), (r, r, r * 0.9), DARK_ if k % 2 else "4c6886", turn=rot(k, k), u=7, v=5)))
    levels = [(-0.29, 0.100), (-0.175, 0.090), (-0.06, 0.081), (0.055, 0.073), (0.17, 0.066)]
    for k, ((z0, r0), (z1, r1)) in enumerate(zip(levels, levels[1:])):
        parts.append(lathe([(r0, z0), ((r0 + r1) / 2 + 0.001, (z0 + z1) / 2), (r1, z1)], (0, 0, 0), WHITE_ if k % 2 else RED_, n=18))
    for f in (1, -1):
        for z, r in ((-0.005, 0.0775), (0.112, 0.0695)):
            parts.append(slab([(-0.017, -0.02), (0.017, -0.02), (0.017, 0.010), (0.010, 0.022), (-0.010, 0.022), (-0.017, 0.010)], 0.012, "2a3550", at=(0, f * (r + 0.001), z)))
    parts.append(slab([(-0.028, -0.045), (0.028, -0.045), (0.028, 0.018), (0.016, 0.036), (-0.016, 0.036), (-0.028, 0.018)], 0.014, "7a4a34", at=(0, 0.092, -0.215)))
    # La galerie et sa rambarde.
    parts.append(lathe([(0.0, 0.165), (0.070, 0.168), (0.118, 0.198), (0.140, 0.205), (0.140, 0.228), (0.0, 0.228)], (0, 0, 0), DARK_, n=20))
    for k in range(10):
        a = TAU * k / 10
        parts.append(tube([(0.130 * math.cos(a), 0.130 * math.sin(a), 0.225), (0.130 * math.cos(a), 0.130 * math.sin(a), 0.285)], 0.0075, WHITE_, sides=5))
    parts.append(tube([(0.130 * math.cos(TAU * i / 20), 0.130 * math.sin(TAU * i / 20), 0.287) for i in range(21)], 0.0095, WHITE_, sides=5))
    # La chambre de la lampe : six montants, le verre est posé dans la scène.
    for k in range(6):
        a = TAU * (k + 0.5) / 6
        parts.append(tube([(0.086 * math.cos(a), 0.086 * math.sin(a), 0.225), (0.086 * math.cos(a), 0.086 * math.sin(a), 0.420)], 0.0095, DARK_, sides=5))
    parts.append(lathe([(0.0, 0.225), (0.045, 0.23), (0.050, 0.262), (0.030, 0.275), (0.0, 0.275)], (0, 0, 0), "e0a23c", n=12))
    # Le toit, sous sa neige, et l'anneau de la clé.
    parts.append(lathe([(0.0, 0.405), (0.112, 0.412), (0.122, 0.425), (0.112, 0.440), (0.072, 0.492), (0.030, 0.535), (0.0, 0.545)], (0, 0, 0), RED_, n=20))
    parts.append(ball((0, 0, 0.462), (0.096, 0.096, 0.080), "f4fbff", keep=lambda p: p.z > 0.16 + 0.22 * math.sin(math.atan2(p.y, p.x) * 5), u=24, v=16))
    parts.append(ball((0, 0, 0.552), (0.026, 0.026, 0.026), "e0a23c", u=10, v=8))
    parts.append(ring((0, 0, 0.642), 0.078, 0.018, STEEL2, n=20, sides=8))
    # La tour est plus large que la tige : c'est elle qu'on tient.
    for o in parts[key + 2:]:
        move(o, Matrix.Diagonal((1.32, 1.32, 1.0, 1.0)))
    whole = group("Cle", parts)
    finish([whole], depth=0.09, dark=0.50, light=((0, 0, 0.335), "ffd86a", 0.20))
    glass = group("Verre", [lathe([(0.098, 0.228), (0.098, 0.408)], (0, 0, 0), "ffffff", n=12)])
    save("cle_phare")


# --- Le souffle froid -------------------------------------------------------------------------------

def souffle():
    s.reset()
    outer = [(0.0, -0.455), (0.24, -0.455), (0.315, -0.435), (0.345, -0.385), (0.350, -0.10), (0.345, 0.10), (0.315, 0.185), (0.262, 0.225), (0.250, 0.250), (0.258, 0.285)]
    glass = group("Verre", [lathe(outer, (0, 0, 0), "ffffff", n=32)])
    parts = []
    # Un bouchon de liège, son bonnet de laine bleue, et la ficelle.
    parts.append(lathe([(0.0, 0.215), (0.232, 0.215), (0.240, 0.235), (0.240, 0.33), (0.0, 0.33)], (0, 0, 0), "c08a58", n=24))
    def bonnet(u, v):
        a = TAU * u
        if v < 0.55:
            t = v / 0.55
            r, z = 0.268 * math.sin(t * math.pi / 2), 0.300 + 0.105 * math.cos(t * math.pi / 2)
        else:
            t = (v - 0.55) / 0.45
            frill = 0.030 * t * math.sin(a * 11)
            r, z = 0.268 + (0.085 * t if t > 0.35 else 0.0) + frill, 0.300 - 0.125 * t + 0.012 * math.sin(a * 11 + 1) * t
        return Vector((r * math.cos(a), r * math.sin(a), z))
    def tint(i, j):
        return "f4fbff" if j == 8 else "2f4f9a" if (i // 2 + j) % 5 == 0 else "4a72c4"
    cap = cloth(bonnet, 44, 9, 0.022, tint, "2f4f9a", soft=1.0)
    parts.append(cap)
    parts.append(tube([(0.279 * math.cos(TAU * i / 24), 0.279 * math.sin(TAU * i / 24), 0.268 + 0.004 * math.sin(i)) for i in range(25)], 0.017, "e9d2a0", sides=6))
    for x in (-1, 1):
        parts.append(limb([(0, 0.285, 0.266), (0.055 * x, 0.325, 0.300), (0.095 * x, 0.335, 0.262), (0.04 * x, 0.318, 0.255), (0, 0.290, 0.264)], [0.013, 0.014, 0.014, 0.013, 0.012], "e9d2a0", sides=6, n=4))
        parts.append(limb([(0, 0.290, 0.262), (0.035 * x, 0.340, 0.215), (0.050 * x, 0.368, 0.140)], [0.013, 0.013, 0.010], "e9d2a0", sides=6, n=4))
    parts.append(ball((0, 0.300, 0.264), (0.026, 0.024, 0.022), "e9d2a0", u=9, v=7))
    # Un flocon de feutre cousu dessus.
    for k in range(3):
        a = math.pi * k / 3
        d = Vector((math.cos(a), math.sin(a), 0)) * 0.105
        parts.append(tube([Vector((0, 0, 0.418)) - d + Vector((0, 0, -0.024)), Vector((0, 0, 0.421)), Vector((0, 0, 0.418)) + d + Vector((0, 0, -0.024))], 0.012, "f4fbff", sides=5))
    lid = group("Couvercle", parts, (0, 0, 0.215), keep=0.70)
    # Le givre : au fond, au pied et sous le col.
    dice = random.Random(6)
    ice = [lathe([(0.0, -0.360), (0.13, -0.368), (0.24, -0.392), (0.300, -0.425), (0.23, -0.440), (0.0, -0.440)], (0, 0, 0), "eaf6ff", n=20)]
    for k in range(9):
        a, r = k * 2.4, 0.07 + 0.022 * k
        tall = dice.uniform(0.07, 0.16)
        c = Vector((r * math.cos(a), r * math.sin(a), -0.395))
        ice.append(tube([c, c + Vector((0.12 * math.cos(a) * tall, 0.12 * math.sin(a) * tall, tall * 0.7)), c + Vector((0.3 * math.cos(a) * tall, 0.3 * math.sin(a) * tall, tall))], [0.030, 0.026, 0.002], "a8dcf4" if k % 2 else "d4f0ff", sides=5, flat=True))
    # Une congère fait le tour du pied, irrégulière.
    around = [TAU * i / 40 for i in range(41)]
    drift = [0.034 + 0.017 * math.sin(a * 5 + 1) + 0.011 * math.sin(a * 11) for a in around]
    ice.append(tube([(0.338 * math.cos(a), 0.338 * math.sin(a), -0.452 + 0.62 * r) for a, r in zip(around, drift)], drift, "f4fbff", sides=7))
    frost = group("Givre", ice)
    finish([lid, frost], depth=0.09, dark=0.42, tint="2a3f7c", keep=[])
    save("souffle")


# --- Les bottes de cire -----------------------------------------------------------------------------

def bottes_cire():
    """Une seule botte : la scène en pose deux, et le lapin la porte à chaque pied (player.gd)."""
    s.reset()
    dice = random.Random(9)
    parts = [limb([(0, -0.02, 0.02), (0, -0.03, 0.20), (0, -0.02, 0.42)], [0.190, 0.165, 0.188], "ffffff", sides=20),
             ball((0, 0.10, -0.03), (0.195, 0.285, 0.165), "ffffff"), ball((0, 0.235, -0.055), (0.185, 0.165, 0.130), "ffffff"),
             ball((0, -0.08, -0.04), (0.185, 0.165, 0.150), "ffffff"),
             # La semelle : une flaque qui n'en finit pas de couler.
             ball((0, 0.09, -0.165), (0.235, 0.345, 0.052), "ffffff"), ball((0.14, 0.25, -0.175), (0.125, 0.12, 0.036), "ffffff"), ball((-0.17, -0.02, -0.178), (0.115, 0.13, 0.034), "ffffff"),
             tube([(0.190 * math.cos(TAU * i / 20), -0.02 + 0.190 * math.sin(TAU * i / 20), 0.420) for i in range(21)], 0.046, "ffffff", sides=8)]
    # Les coulures du revers, de longueurs inégales, une goutte au bout.
    for k in range(9):
        a = TAU * k / 9 + dice.uniform(-0.12, 0.12)
        long = (0.10, 0.23, 0.14, 0.30, 0.11, 0.19, 0.27, 0.12, 0.21)[k]
        q = Vector((math.cos(a), math.sin(a), 0))
        line = [q * 0.215 + Vector((0, -0.02, 0.42)), q * 0.220 + Vector((0, -0.025, 0.42 - long * 0.5)), q * 0.214 + Vector((0, -0.03, 0.42 - long))]
        parts.append(tube(line, [0.050, 0.028, 0.026], "ffffff", sides=8))
        parts.append(ball(line[-1], (0.037, 0.037, 0.046), "ffffff", u=10, v=8))
    boot = s.group("Botte", parts)
    bpy.context.view_layer.objects.active = boot
    for kind, name, value in (("REMESH", "voxel_size", 0.016), ("SMOOTH", "iterations", 7)):
        m = boot.modifiers.new(kind, kind)
        if kind == "REMESH":
            m.mode = "VOXEL"
        setattr(m, name, value)
        bpy.ops.object.modifier_apply(modifier=m.name)
    # Ouverte en haut : le pied entre là.
    bm = bmesh.new()
    bm.from_mesh(boot.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().z > 0.415 and math.hypot(f.calc_center_median().x, f.calc_center_median().y + 0.02) < 0.150], context="FACES")
    bm.to_mesh(boot.data)
    bm.free()
    m = boot.modifiers.new("d", "DECIMATE")
    m.ratio = 1500 / max(1, sum(len(p.vertices) - 2 for p in boot.data.polygons))
    bpy.ops.object.modifier_apply(modifier=m.name)
    # Le dedans, visible par l'ouverture.
    inner = lathe([(0.150, 0.430), (0.140, 0.30), (0.135, 0.10), (0.0, 0.06)], (0, -0.02, 0), "ffffff", n=16)
    boot.data.shade_smooth()
    boot = s.group("Botte", [boot, inner])
    boot.data.shade_smooth()
    finish([boot], depth=0.14, dark=0.9, tint="000000")
    save("botte_cire")


# --- La lanterne de venin -----------------------------------------------------------------------------

def lanterne():
    s.reset()
    IRON, IRON2, IRON3, BRASS = "3d2c58", "5b4482", "271b3c", "d9a03c"
    parts = []
    # Le socle à huit pans, et six pattes repliées dessous.
    parts.append(obj_flat(lathe([(0.0, -0.500), (0.225, -0.500), (0.250, -0.475), (0.250, -0.425), (0.205, -0.400), (0.205, -0.365), (0.0, -0.365)], (0, 0, 0), IRON, n=8)))
    parts.append(lathe([(0.212, -0.412), (0.222, -0.405), (0.222, -0.382), (0.212, -0.375)], (0, 0, 0), BRASS, n=24))
    for k in range(6):
        a = (0.35, 0.95, 1.50)[k % 3] * (1 if k < 3 else -1) + math.pi / 2
        c, d = math.cos(a), math.sin(a)
        parts.append(limb([(0.20 * c, 0.20 * d, -0.44), (0.315 * c, 0.315 * d, -0.385), (0.375 * c, 0.375 * d, -0.480), (0.400 * c, 0.400 * d, -0.575)], [0.036, 0.034, 0.027, 0.009], IRON2, sides=6, n=3))
    # Le col, et l'entonnoir où tombe le venin.
    parts.append(lathe([(0.165, 0.175), (0.205, 0.185), (0.212, 0.215), (0.180, 0.235), (0.150, 0.250), (0.185, 0.305), (0.175, 0.315), (0.120, 0.250), (0.100, 0.200), (0.165, 0.175)], (0, 0, 0), IRON, n=20))
    parts.append(lathe([(0.182, 0.300), (0.194, 0.306), (0.194, 0.320), (0.178, 0.324), (0.168, 0.316)], (0, 0, 0), BRASS, n=20))
    # Le corps du scorpion fait le dos de la lanterne, sa queue fait l'anse, son dard goutte dans l'entonnoir.
    back = [(0, -0.235, -0.36), (0, -0.265, -0.22), (0, -0.270, -0.06), (0, -0.262, 0.08)]
    for k, p in enumerate(back):
        parts.append(ball(p, (0.120 - 0.012 * k, 0.062, 0.090), IRON2 if k % 2 else IRON, u=14, v=10))
    tail = smooth([(0, -0.265, 0.16), (0, -0.330, 0.36), (0, -0.300, 0.56), (0, -0.170, 0.680), (0, -0.030, 0.675), (0, 0.030, 0.600)], 2)
    for k, p in enumerate(tail):
        way = (tail[min(k + 1, len(tail) - 1)] - tail[max(k - 1, 0)]).normalized()
        turn = way.to_track_quat("Z", "Y").to_matrix()
        r = 0.066 - 0.0022 * k
        parts.append(ball(p, (r, r, 0.066), IRON2 if k % 2 else IRON, turn=turn, u=10, v=6))
        parts.append(ball(p + turn @ Vector((0, r * 0.9 if way.z < 0 else -r * 0.9, 0)), (0.016, 0.016, 0.030), BRASS, turn=turn, u=5, v=4))
    parts.append(ball((0, 0.040, 0.545), (0.062, 0.062, 0.074), IRON2, u=14, v=10))
    parts.append(limb([(0, 0.040, 0.510), (0, 0.040, 0.455), (0, 0.015, 0.405), (0, 0.0, 0.375)], [0.042, 0.032, 0.018, 0.003], "9ff06a", sides=9))
    # Deux pinces serrent le verre.
    for x in (-1, 1):
        parts.append(limb([(0.09 * x, -0.245, 0.02), (0.265 * x, -0.190, 0.045), (0.305 * x, 0.0, -0.02), (0.250 * x, 0.140, -0.075)], [0.040, 0.044, 0.038, 0.050], IRON2, sides=8))
        hand = Vector((0.215 * x, 0.195, -0.090))
        parts.append(ball(hand, (0.066, 0.075, 0.062), IRON, turn=rot(0, 0, 0.7 * x), u=12, v=9))
        for f in (-1, 1):
            parts.append(limb([hand + Vector((-0.01 * x, 0.02, 0.03 * f)), hand + Vector((-0.075 * x, 0.075, 0.062 * f)), hand + Vector((-0.150 * x, 0.062, 0.020 * f))], [0.034, 0.029, 0.005], IRON2, sides=7, n=4))
    whole = group("Fer", parts, keep=0.65)
    finish([whole], depth=0.11, dark=0.48, light=((0, 0, -0.12), "8df04a", 0.42))
    # Le verre et le venin sont peints par leurs shaders.
    glass = [(0.150, -0.365), (0.190, -0.335), (0.215, -0.25), (0.215, -0.06), (0.195, 0.07), (0.155, 0.155), (0.148, 0.185)]
    group("Verre", [lathe(glass, (0, 0, 0), "ffffff", n=24)])
    inside = [(r - 0.014, z) for r, z in glass[:5]]
    level = 0.055
    group("Venin", [lathe([(0.0, -0.360)] + [q for q in inside if q[1] < level] + [(0.186, level), (0.12, level), (0.05, level), (0.0, level)], (0, 0, 0), "ffffff", n=24)])
    save("lanterne")


# --- Le casque de mineur ---------------------------------------------------------------------------

def casque():
    """Aux mesures de la tête des lapins, centré sur elle : deux trous bagués pour les oreilles, une lampe pleine de venin."""
    s.reset()
    GOLD, GOLD2, IRON, BRASS = "f2b632", "c98a22", "4b4658", "d9a03c"
    def shell(r_, up):
        return [(r_ * math.sqrt(max(0.0, 1 - ((z - 0.10) / up) ** 2)), z) for z in 0.10 + up * np.sin(np.linspace(0.193, math.pi / 2, 22))]
    cap_ = lathe(shell(0.610, 0.470), (0, 0, 0), GOLD, n=88, squash=(1, 0.93))
    lean = lambda x: rot(0, 0.42 * x, 0)
    hole = lambda x: Vector((0.292 * x, 0.030, 0.505))
    # Les trous : on retire les faces, puis on arrondit le bord. La bague cache la couture.
    bm = bmesh.new()
    bm.from_mesh(cap_.data)
    bmesh.ops.delete(bm, geom=[g for g in bm.faces if g.calc_area() < 1e-9], context="FACES")
    for x in (-1, 1):
        t = lean(x)
        flat = lambda p: t.inverted() @ (Vector(p) - hole(x))
        gone = [g for g in bm.faces if flat(g.calc_center_median()).xy.length < 0.138]
        bmesh.ops.delete(bm, geom=gone, context="FACES")
        for v in bm.verts:
            p = flat(v.co)
            if v.is_boundary and p.xy.length < 0.2:
                p.xy = p.xy.normalized() * 0.140
                v.co = hole(x) + t @ p
    bm.to_mesh(cap_.data)
    bm.free()
    thicken(cap_, 0.030)
    parts = [cap_]
    # Le bord, plus long devant ; une crête ; une bande et ses rivets.
    def brim(u, v):
        a = TAU * u
        far = 0.045 + 0.085 * v * (1 + 0.55 * max(0.0, math.cos(a)))
        return Vector((math.sin(a) * (0.595 + far), math.cos(a) * (0.553 + far), 0.205 - 0.045 * v - 0.015 * math.cos(a)))
    parts.append(thicken(patch(brim, GOLD, 48, 3), 0.034))
    parts.append(tube([brim(k / 48, 1.0) for k in range(49)], 0.026, GOLD2, sides=7))
    parts.append(tube([(math.sin(a) * 0.612, math.cos(a) * 0.570, 0.245) for a in [TAU * k / 48 for k in range(49)]], 0.030, GOLD2, sides=6, squash=0.6))
    ridge = [Vector((0, 0.93 * 0.615 * math.cos(a), 0.10 + 0.478 * math.sin(a))) for a in [math.pi * k / 20 for k in range(5, 18)]]
    parts.append(tube(ridge, taper([0.020, 0.050, 0.058, 0.050, 0.020], len(ridge)), GOLD, sides=8))
    for k in range(10):
        a = TAU * (k + 0.5) / 10
        parts.append(ball((math.sin(a) * 0.640, math.cos(a) * 0.598, 0.245), (0.024, 0.024, 0.024), BRASS, u=8, v=6))
    for x in (-1, 1):
        t = lean(x)
        parts.append(tube([hole(x) + t @ Vector((0.140 * math.cos(a), 0.140 * math.sin(a), 0.012 - 0.030 * math.cos(a) * x)) for a in [TAU * k / 24 for k in range(25)]], 0.026, BRASS, sides=8))
    # La lampe, serrée par deux petites pinces de scorpion.
    out = rot(-math.pi / 2 + 0.16, 0, 0)
    at = Vector((0, 0.500, 0.365))
    parts.append(lathe([(0.0, -0.05), (0.115, -0.05), (0.128, 0.0), (0.128, 0.075), (0.158, 0.085), (0.165, 0.110), (0.150, 0.128), (0.128, 0.118), (0.118, 0.085)], at, IRON, turn=out, n=24))
    parts.append(tube([at + out @ Vector((0.150 * math.cos(a), 0.150 * math.sin(a), 0.122)) for a in [TAU * k / 24 for k in range(25)]], 0.018, BRASS, sides=7))
    for x in (-1, 1):
        parts.append(limb([(0.24 * x, 0.500, 0.300), (0.265 * x, 0.590, 0.340), (0.205 * x, 0.655, 0.380), (0.130 * x, 0.665, 0.395)], [0.036, 0.034, 0.028, 0.008], "5b4482", sides=7))
    # L'étiquette de Papa, au bout de sa ficelle.
    parts.append(tube(smooth([(-0.60, -0.16, 0.230), (-0.705, -0.17, 0.200), (-0.735, -0.175, 0.090)], 4), 0.010, "e9d2a0", sides=5))
    tag = slab([(-0.09, 0.10), (-0.055, 0.14), (0.055, 0.14), (0.09, 0.10), (0.09, -0.14), (-0.09, -0.14)], 0.014, "fff3d8")
    parts.append(move(tag, Matrix.Translation((-0.745, -0.175, -0.050)) @ Matrix.Rotation(math.pi / 2 + 0.25, 4, "Z")))
    whole = group("Fer", parts)
    finish([whole], depth=0.16, dark=0.50, light=(at + out @ Vector((0, 0, 0.30)), "8df04a", 0.45))
    lens = ball(at + out @ Vector((0, 0, 0.085)), (0.122, 0.122, 0.060), "ffffff", turn=out, u=20, v=12)
    group("Venin", [lens])
    save("casque")


# --- La cloche trop haute ---------------------------------------------------------------------------

def silver(a):
    """Le reflet de l'argent poli : des bandes claires et sombres tout autour (x), un horizon sombre au milieu."""
    tones = ["7f8dab", "a9b8d2", "d3deee", "f4f9ff", "d3deee", "a9b8d2", "93a3c2", "6d7a98"]
    for x in range(a.w):
        k = (x / a.w * 3) % 1 * len(tones)
        a.put(a.x == x, tones[int(k) % len(tones)])


def cloche():
    s.reset()
    W, H = 256, 128
    a = Art(W, H, "a9b8d2")
    silver(a)
    INK_, LIT = "56627f", "f4f9ff"
    # Gravé : un galon de vaguelettes en haut et en bas, une couronne de thym au milieu.
    for y0 in (22, 96):
        a.tone(a.box(0, y0, W, 10), 0.86)
        a.put(a.box(0, y0, W, 1) | a.box(0, y0 + 9, W, 1), INK_)
        a.put(a.box(0, y0 + 10, W, 1), LIT)
        for x in range(0, W, 16):
            for i, j in enumerate((6, 5, 4, 3, 3, 4, 5, 6)):
                a.put(a.box(x + i * 2, y0 + j - 1, 2, 2), INK_)
    stem = lambda x: 62 + round(4 * math.sin(x / W * TAU * 4))
    for x in range(W):
        a.put(a.box(x, stem(x), 1, 2), INK_)
        a.put(a.box(x, stem(x) + 2, 1, 1), LIT)
    for k, x in enumerate(range(6, W, 16)):
        # Une feuille pleine, sa nervure claire.
        up = -1 if k % 2 else 1
        cx, cy = x + 6, stem(x) + up * 8
        along, across = ((a.x - cx) + up * (a.y - cy)) * 0.7071, ((a.x - cx) - up * (a.y - cy)) * 0.7071
        a.put((along / 8.5) ** 2 + (across / 3.6) ** 2 < 1, INK_)
        a.put((along / 7.0) ** 2 + (across / 2.4) ** 2 < 1, "7f8dab")
        a.put((np.abs(across) < 0.6) & (np.abs(along) < 6), LIT)
    engraved = a.material("argent")
    wall = [(0.462, -0.690), (0.452, -0.560), (0.436, -0.30), (0.420, 0.0), (0.398, 0.28), (0.352, 0.47), (0.268, 0.61), (0.150, 0.690), (0.060, 0.715)]
    dome = lathe(wall, (0, 0, 0), "a9b8d2", n=30)
    # Une bande d'image par face : la couture tombe juste.
    mesh = dome.data
    layer = mesh.uv_layers.new(name="UVMap")
    mesh.materials.clear()
    mesh.materials.append(engraved)
    for p in mesh.polygons:
        turns = [(math.atan2(mesh.vertices[v].co.y, mesh.vertices[v].co.x) / TAU) % 1 for v in p.vertices]
        for li, t in zip(p.loop_indices, turns):
            if max(turns) - min(turns) > 0.5 and t < 0.5:
                t += 1
            z = mesh.vertices[mesh.loops[li].vertex_index].co.z
            layer.data[li].uv = (t, (z + 0.690) / 1.405)
    SIL, SIL2, SIL3, GOLD_ = "c3d0e4", "8696b4", "66738f", "e2b04a"
    parts = [dome]
    # La lèvre, évasée et torsadée ; l'intérieur, sombre.
    parts.append(lathe([(0.440, -0.690), (0.500, -0.722), (0.520, -0.752), (0.514, -0.782), (0.480, -0.800), (0.420, -0.790)], (0, 0, 0), SIL, n=30))
    parts.append(lathe([(0.420, -0.790), (0.405, -0.60), (0.385, 0.0), (0.340, 0.40), (0.0, 0.60)], (0, 0, 0), "39435c", n=20))
    for k in range(30):
        c, d = math.cos(TAU * k / 30), math.sin(TAU * k / 30)
        parts.append(ball((0.468 * c, 0.468 * d, -0.690), (0.028, 0.028, 0.030), SIL2 if k % 2 else SIL, u=6, v=5))
    # Le bouton : un petit poisson doré qui mord sa queue, sur un pied tourné.
    parts.append(lathe([(0.110, 0.700), (0.118, 0.715), (0.098, 0.732), (0.048, 0.745), (0.040, 0.775), (0.066, 0.795), (0.060, 0.812), (0.0, 0.815)], (0, 0, 0), SIL2, n=16))
    loop = [Vector((0.072 * math.cos(q), 0, 0.890 + 0.072 * math.sin(q))) for q in np.linspace(-0.9, TAU - 1.55, 18)]
    parts.append(tube(loop, taper([0.034, 0.040, 0.036, 0.026, 0.014], 18), GOLD_, sides=8))
    head = loop[0]
    parts.append(ball(head + Vector((-0.012, 0, -0.012)), (0.046, 0.038, 0.036), GOLD_, u=10, v=7))
    for f in (1, -1):
        parts.append(ball(head + Vector((-0.006, 0.033 * f, 0.004)), (0.010, 0.007, 0.010), "2a2026", u=6, v=5))
        tip = loop[-1]
        parts.append(limb([tip, tip + Vector((0.010, 0.022 * f, -0.018)), tip + Vector((0.030, 0.052 * f, -0.020))], [0.013, 0.017, 0.004], GOLD_, sides=6, n=3))
    whole = group("Cloche", parts)
    finish([whole], depth=0.12, dark=0.42, tint="26304e")
    save("cloche")


# --- La clé à sardine --------------------------------------------------------------------------------

def cle_sardine():
    s.reset()
    WIRE, WIRE2, TIN, TIN2 = "b4c2d8", "8494b2", "d9a648", "a8702c"
    # Un seul fil d'argent, plié : il fait la tête, le corps et la queue de la sardine, puis il devient la tige.
    r = 0.043
    top = smooth([(0.0, 0, 0.255), (0.06, 0, 0.30), (0.20, 0, 0.345), (0.36, 0, 0.430), (0.455, 0, 0.545), (0.33, 0, 0.650), (0.12, 0, 0.690), (-0.12, 0, 0.640), (-0.28, 0, 0.555),
                  (-0.40, 0, 0.670), (-0.485, 0, 0.700), (-0.455, 0, 0.545), (-0.485, 0, 0.390), (-0.40, 0, 0.420), (-0.28, 0, 0.535), (-0.12, 0, 0.415), (-0.05, 0, 0.330), (0.0, 0, 0.255)], 4)
    for i, p in enumerate(top):
        # Là où le fil se croise, il passe devant puis derrière.
        p.y = 0.036 * math.sin(i / len(top) * TAU)
    parts = [tube(top, r, WIRE, sides=8)]
    # L'œil et l'ouïe, soudés au fil.
    parts.append(ring((0.285, 0, 0.565), 0.040, 0.016, WIRE2, n=12, sides=6))
    gill = smooth([(0.150, 0, 0.678), (0.105, 0, 0.60), (0.100, 0, 0.47), (0.165, 0, 0.345)], 4)
    parts.append(tube(gill, 0.022, WIRE2, sides=6))
    # Le collier, puis la tige fendue.
    parts.append(lathe([(0.045, 0.165), (0.082, 0.178), (0.088, 0.205), (0.082, 0.232), (0.045, 0.262)], (0, 0, 0), WIRE2, n=14))
    parts.append(lathe([(0.052, 0.195), (0.052, -0.60)], (0, 0, 0), WIRE, n=12))
    for x in (-1, 1):
        parts.append(slab([(0.014 * x, -0.58), (0.052 * x, -0.58), (0.052 * x, -0.835), (0.034 * x, -0.868), (0.014 * x, -0.85)], 0.075, WIRE, 0.008, side=WIRE2))
    # Le couvercle de la boîte, déjà enroulé : un ruban de fer-blanc doré qui part en spirale.
    rows = 46
    def strip(u, v):
        q = u * TAU * 2.6
        far = 0.070 + 0.058 * q / TAU
        # Le bout qui tenait à la boîte part tout droit, déchiré en biais.
        k = max(0.0, (u - 0.84) / 0.16)
        turn = min(q, 0.84 * TAU * 2.6) + 0.5
        c_, d_ = math.cos(turn), math.sin(turn)
        return Vector((far * c_ - 0.30 * k * d_, far * d_ + 0.30 * k * c_, -0.50 + 0.25 * v + 0.05 * k * (v - 0.4)))
    def tint(i, j):
        return "8a5a26" if j in (0, 3) else "f2cf6e" if (i // 3) % 4 == 0 else TIN
    parts.append(cloth(strip, rows, 4, 0.014, tint, soft=0.8))
    whole = group("Cle", parts)
    finish([whole], depth=0.10, dark=0.52, tint="26304e")
    save("cle_sardine")


# --- Le foulard des scorpions --------------------------------------------------------------------------

def foulard():
    s.reset()
    N = 128
    a = Art(N, N, "f7cb3c")
    # Trempé deux fois : le curcuma d'abord, le paprika par le bas, qui remonte en langues.
    edge = 74 + 7 * np.sin(a.x / N * TAU * 3 + 0.6) + 4 * np.sin(a.x / N * TAU * 7)
    a.put(a.y > edge - 12, "f0922c")
    a.put(a.y > edge, "d9482e")
    a.put(a.y > edge + 20, "b4302e")
    a.tone((a.x + a.y) % 4 == 0, 0.95)
    # Le galon brodé, le long du bord du haut.
    a.put(a.box(0, 5, N, 7), "a8302e")
    for x in range(0, N, 6):
        a.put(a.box(x + 1, 7, 3, 3), "f8d25a")
    def scorpion(x, y, c, k=1):
        for row, line in enumerate((".##.....##.", "##..#.#..##", "#..#...#..#", "##.##.##.##", ".#########.", "...#####...", "###########", "...#####...", "###########", "...#####...", ".####.####.", "....###....", "....##..##.", ".....#####.")):
            for i, bit in enumerate(line):
                if bit == "#":
                    a.put(a.box(x + i * k, y + row * k, k, k), c)
    for x, y, c, k in ((43, 17, "8c2432", 4),):
        scorpion(x, y, c, k)
    for x, y in ((10, 22), (26, 32), (100, 32), (116, 22), (32, 54), (94, 54), (44, 80), (82, 80), (63, 92), (63, 108)):
        a.put(a.box(x, y, 2, 2) | a.box(x - 2, y + 2, 2, 2) | a.box(x + 2, y + 2, 2, 2) | a.box(x, y + 4, 2, 2), "fbe08a" if y > 60 else "c8432e")
    art = a.material("teinture")
    # Noué au cou : le haut fait le tour, la pointe tombe devant en trois plis.
    def at(u, v):
        x = u * 2 - 1
        bend = x * 1.25
        wide = 1 - v ** 1.15 * 0.985
        fold = math.sin(x * 9.0) * 0.045 * math.sin(math.pi * min(1, v * 1.2 + 0.05)) + 0.05 * math.cos(x * 3.2) * (1 - v)
        out = Vector((-0.62 * math.sin(bend) * wide, 0.42 * math.cos(bend * wide) - 0.16 + fold + 0.07 * math.sin(v * 3.0), 0.0))
        sag = 0.16 * (1 - abs(x) ** 1.7) * (1 - v * 0.6)
        return out + Vector((0, 0, 0.42 - sag - 0.86 * v * (1 - 0.10 * abs(x))))
    parts = [cloth(at, 30, 12, 0.030, "a8302e", back="d98a2e", soft=0.8, art=art, flip=True)]
    # Le bourrelet roulé du haut, le nœud et ses deux bouts, derrière une épaule.
    lip = [at(i / 24, 0.0) + Vector((0, 0.012, 0.012)) for i in range(25)]
    parts.append(tube(lip, taper([0.042, 0.062, 0.056, 0.064, 0.058, 0.062, 0.042], 25), "e59a2c", sides=8))
    left, right = lip[0], lip[-1]
    back = Vector((0, -0.30, 0.44))
    for end, f in ((left, 1), (right, -1)):
        parts.append(limb([end, (end + back) / 2 + Vector((0.09 * f, -0.03, 0.0)), back], [0.042, 0.040, 0.045], "d9782c", sides=8, n=5))
    parts.append(ball(back + Vector((0, -0.02, 0)), (0.085, 0.070, 0.078), "c8432e", u=14, v=10))
    for f in (1, -1):
        def tail(u, v, f=f):
            q = u - 0.5
            c = Vector((f * (0.05 + 0.50 * v), -0.34 - 0.06 * math.sin(v * 5), 0.44 + 0.13 * math.sin(v * 2.9) - 0.20 * v * v * (1.6 if f > 0 else 0.9)))
            return c + Vector((f * 0.05 * q, 0.03 * math.sin(q * 6), (0.06 + 0.22 * v) * q))
        parts.append(cloth(tail, 4, 9, 0.024, lambda i, j: "b4302e" if j > 6 else "d9482e" if j > 4 else "ee9a2c", soft=0.8))
    whole = group("Foulard", parts)
    finish([whole], depth=0.12, dark=0.42, tint="4a1428")
    weigh(whole, lambda p: max(0.0, min(1.0, 0.10 + 0.9 * (0.40 - p.z) / 0.8)) if p.y > -0.2 else max(0.0, min(1.0, (abs(p.x) - 0.1) / 0.45)))
    save("foulard")


# --- Le GPS du Terminus ----------------------------------------------------------------------------------

ROUTE = [(30, 108), (30, 92), (46, 92), (46, 70), (70, 70), (70, 48), (54, 48), (54, 28), (84, 28)]


def gps():
    s.reset()
    W, H = 108, 132
    a = Art(W, H, "1c3a4e")
    # La carte : l'eau, l'île, ses lacs et ses bois, sur un quadrillage d'écran.
    a.put((np.abs(a.x - 54) / 46.0) ** 2.6 + (np.abs(a.y - 66 + 4 * np.sin(a.x / 9)) / 56.0) ** 2.6 < 1, "3f8a5c")
    a.put((np.abs(a.x - 54) / 42.0) ** 2.6 + (np.abs(a.y - 67 + 4 * np.sin(a.x / 9)) / 51.0) ** 2.6 < 1, "58ac62")
    for x, y, r in ((82, 90, 11), (26, 50, 9), (86, 54, 6)):
        a.put(a.disc(x, y, r), "2c6f9a")
        a.put(a.disc(x, y, r - 2), "4fa4d0")
    for x, y in ((62, 96), (68, 102), (58, 104), (30, 72), (24, 76), (36, 34), (42, 38), (70, 84)):
        a.put(a.disc(x, y, 3), "2f7050")
    a.put(((a.x % 12 == 0) | (a.y % 12 == 0)) & (a.x > 3) & (a.x < W - 4), "2c6656")
    for (x0, y0), (x1, y1) in zip(ROUTE, ROUTE[1:]):
        a.put(a.box(min(x0, x1) - 3, min(y0, y1) - 3, abs(x1 - x0) + 7, abs(y1 - y0) + 7), "16303e")
    for (x0, y0), (x1, y1) in zip(ROUTE, ROUTE[1:]):
        a.put(a.box(min(x0, x1) - 1, min(y0, y1) - 1, abs(x1 - x0) + 3, abs(y1 - y0) + 3), "ffd257")
    # Le bandeau : la batterie, le signal, et la flèche du prochain virage.
    a.put(a.box(0, 0, W, 16), "16242f")
    a.put(a.box(0, 15, W, 1), "3f8a8a")
    for k in range(4):
        a.put(a.box(6 + 4 * k, 11 - 2 * k, 2, 2 + 2 * k), "8df0c0")
    a.put(a.box(86, 4, 14, 8), "8df0c0")
    a.put(a.box(87, 5, 12, 6), "16242f")
    a.put(a.box(88, 6, 7, 4) | a.box(100, 6, 2, 4), "8df0c0")
    a.put(a.box(48, 7, 10, 2) | a.box(48, 7, 2, 6) | a.box(55, 5, 2, 6) | a.box(57, 6, 2, 4), "ffd257")
    a.tone(a.y % 2 == 1, 0.90)
    screen = a.material("ecran")
    SHELL, SHELL2, RUB, RUB2 = "8a3fb0", "b06ad0", "2b2440", "443a62"
    parts = [slab(rounded(0.84, 1.16, 0.12, 5), 0.17, SHELL, 0.030, side=SHELL)]
    # Les pare-chocs de caoutchouc, aux quatre coins, striés.
    for x in (-1, 1):
        for z in (-1, 1):
            c = Vector((0.30 * x, 0, 0.46 * z))
            arc = [c + Vector((0.130 * x * math.cos(q), 0, 0.130 * z * math.sin(q))) for q in np.linspace(-0.55, math.pi / 2 + 0.55, 9)]
            parts.append(tube(arc, 0.058, RUB, sides=8, flat=False))
            parts.append(ball(arc[0], (0.057,) * 3, RUB, u=8, v=6))
            parts.append(ball(arc[-1], (0.057,) * 3, RUB, u=8, v=6))
    # Le cadre de l'écran, en creux.
    y = 0.085
    parts.append(slab(rounded(0.70, 0.835, 0.055, 3), 0.030, RUB, 0.010, at=(0, y, 0.115)))
    view = slab(rounded(0.612, 0.748, 0.025, 2), 0.010, "1c3a4e", at=(0, y + 0.018, 0.115))
    skin(view, screen, lambda p: (0.5 - p.x / 0.612, 0.5 - (p.z - 0.115) / 0.748), lambda p: p.normal.y > 0.9)
    # Les touches : la croix au milieu, un bouton rouge et un vert.
    for w, h in ((0.17, 0.056), (0.056, 0.17)):
        parts.append(slab(rounded(w, h, 0.012, 2), 0.036, RUB2, 0.010, at=(0, y + 0.012, -0.420)))
    parts.append(ball((0, y + 0.026, -0.420), (0.018, 0.010, 0.018), SHELL2, u=8, v=5))
    for x, c, d in ((0.235, "4cc07a", "2c7a56"), (-0.235, "e2503e", "96303a")):
        parts.append(lathe([(0.062, 0.0), (0.062, 0.012), (0.050, 0.020)], (x, y, -0.420), RUB, rot(-math.pi / 2), 16))
        parts.append(ball((x, y + 0.010, -0.420), (0.047, 0.030, 0.047), c, u=12, v=8))
    # Le dos : une grille, une pile, une dragonne ; dessus, l'antenne et sa patte palmée.
    for k in range(5):
        parts.append(slab([(-0.16, -0.012), (0.16, -0.012), (0.16, 0.012), (-0.16, 0.012)], 0.012, RUB, at=(0, -0.088, 0.30 - 0.05 * k)))
    parts.append(slab(rounded(0.44, 0.34, 0.03, 2), 0.020, "6c2f90", 0.006, at=(0, -0.090, -0.24)))
    parts.append(lathe([(0.0, 0.555), (0.078, 0.560), (0.078, 0.600), (0.052, 0.622), (0.052, 0.665), (0.036, 0.675), (0.036, 0.905), (0.0, 0.905)], (-0.27, 0, 0), RUB, n=12))
    for z in (0.71, 0.75, 0.79):
        parts.append(ring((-0.27, 0, z), 0.036, 0.009, RUB2, turn=rot(math.pi / 2), n=12, sides=5))
    foot = [(-0.030, 0.0), (0.030, 0.0), (0.105, 0.165), (0.052, 0.128), (0.0, 0.190), (-0.052, 0.128), (-0.105, 0.165)]
    parts.append(slab(foot, 0.050, "f2a02e", 0.008, at=(-0.27, 0, 0.900), side="c8702a"))
    case = group("Boitier", parts)
    group("Ecran", [view])
    finish([case, bpy.data.objects["Ecran"]], depth=0.10, dark=0.46)
    save("gps")


# --- La pièce à la carpe -----------------------------------------------------------------------------------

def piece():
    s.reset()
    N = 160
    im = bpy.data.images.load(os.path.join(FISH, "carpe_doree.png"))
    w, h = im.size
    px = np.array(im.pixels[:]).reshape(h, w, 4)[::-1]
    bpy.data.images.remove(im)
    ys, xs = np.where(px[..., 3] > 0.5)
    px = px[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    step = max(1, math.ceil(px.shape[1] / 120))
    px = px[step // 2::step, step // 2::step]
    # La vraie carpe du jeu, frappée : le relief vient de son dessin, éclairé d'en haut à gauche.
    high = np.zeros((N, N))
    y0, x0 = (N - px.shape[0]) // 2, (N - px.shape[1]) // 2
    solid = px[..., 3] > 0.5
    high[y0:y0 + px.shape[0], x0:x0 + px.shape[1]] = np.where(solid, 1.2 + np.where(px[..., :3].mean(axis=2) > 0.42, 1.0, 0.0), 0)
    a = Art(N, N, "c98a2c")
    grain = random.Random(7)
    for k in range(150):
        # Le fond, usé et patiné.
        x, y = grain.randrange(0, N, 2), grain.randrange(0, N, 2)
        a.put(a.box(x, y, 2 * grain.randrange(1, 4), 2), grain.choice(("b97a28", "d59a38", "ab7030")))
    lit = high - np.roll(np.roll(high, 2, 0), 2, 1)
    body_ = high > 0
    a.put(body_, "e8b040")
    a.put(body_ & (high > 2.0), "f2c452")
    a.put(lit > 0.35, "ffe9a0")
    a.put(lit < -0.35, "7e4a20")
    # Son œil, frappé à part.
    ex, ey = x0 + round(171 / step), y0 + round(52 / step)
    a.put(a.disc(ex, ey, 7), "f2c452")
    a.put(a.disc(ex, ey, 7) & ~a.disc(ex + 1, ey + 1, 6), "ffe9a0")
    a.put(a.disc(ex + 0.5, ey + 0.5, 3.4), "7e4a20")
    face = a.material("carpe")
    parts = []
    dice = random.Random(3)
    n = 40
    # Frappée à la main : le bord n'est pas tout à fait rond.
    worn = [1 + 0.012 * math.sin(3 * TAU * k / n + 1) - (0.035 if k in (7, 8, 23) else 0) for k in range(n)]
    disc = slab([(0.55 * worn[k] * math.cos(TAU * k / n), 0.55 * worn[k] * math.sin(TAU * k / n)) for k in range(n)], 0.130, "e2a53a", 0.016, side="b87828")
    parts.append(disc)
    for f in (1, -1):
        parts.append(lathe([(0.470, 0.0), (0.476, 0.016), (0.505, 0.020), (0.522, 0.012), (0.524, 0.0)], (0, 0.064 * f, 0), "f2c04c", rot(-math.pi / 2 * f), n))
        for k in range(32):
            c = TAU * k / 32
            parts.append(ball((0.445 * math.cos(c), 0.066 * f, 0.445 * math.sin(c)), (0.016, 0.013, 0.016), "f7cf60", keep=lambda p, f=f: p.y * f > -0.1, u=6, v=4))
        plate = lathe([(0.0, 0.0), (0.30, 0.0), (0.385, 0.0), (0.428, 0.0)], (0, 0.0668 * f, 0), "c98a2c", rot(-math.pi / 2 * f), n)
        parts.append(skin(plate, face, lambda p, f=f: (0.5 - f * p.x / 0.86, 0.5 - p.z / 0.86)))
    # La tranche, cannelée.
    for k in range(n):
        c = TAU * (k + 0.5) / n
        r = 0.549 * (worn[k] + worn[(k + 1) % n]) / 2
        parts.append(ball((r * math.cos(c), 0, r * math.sin(c)), (0.012, 0.044, 0.020), "e2a53a", keep=lambda p: p.x > -0.1, turn=rot(0, -c, 0), u=6, v=4))
    whole = group("Piece", parts)
    finish([whole], depth=0.07, dark=0.50, tint="4a2414")
    save("piece")


# --- Les trois statues de taupes ----------------------------------------------------------------------------

def mole(name, body, deep, pale, pose):
    s.reset()
    STONE, STONE2, SKIN_ = "8b93ac", "6a7190", "f2b49c"
    PLUM = "3a2540"
    parts = []
    # Le socle de pierre, taillé à huit pans et marqué d'un filet de couleur.
    for z0, z1, r0, r1, c in ((0.0, 0.055, 0.345, 0.350, STONE2), (0.055, 0.135, 0.312, 0.300, STONE), (0.135, 0.165, 0.330, 0.318, STONE2)):
        parts.append(obj_flat(lathe([(0.0, z0), (r0, z0), (r0, z0 + 0.006), (r1, z1), (0.0, z1)], (0, 0, 0), c, rot(0, 0, math.pi / 8), n=8)))
    parts.append(obj_flat(lathe([(0.309, 0.080), (0.316, 0.084), (0.314, 0.108), (0.303, 0.112)], (0, 0, 0), body, rot(0, 0, math.pi / 8), n=8)))
    # Une goutte de velours : le ventre large, pas de cou, la tête dans les épaules.
    parts.append(lathe([(0.0, 0.160), (0.190, 0.165), (0.262, 0.215), (0.285, 0.310), (0.272, 0.430), (0.245, 0.560), (0.232, 0.680), (0.222, 0.790), (0.188, 0.900), (0.120, 0.975), (0.045, 1.004), (0.0, 1.008)], (0, 0, 0), body, n=22, squash=(1, 0.92)))
    parts.append(ball((0, 0.098, 0.370), (0.215, 0.205, 0.205), pale, u=20, v=14))
    # Le museau : long, retroussé, avec un gros nez rose et ses moustaches.
    parts.append(limb([(0, 0.12, 0.745), (0, 0.225, 0.750), (0, 0.310, 0.785)], [0.135, 0.098, 0.050], body, sides=14, n=4))
    parts.append(ball((0, 0.335, 0.800), (0.056, 0.046, 0.046), SKIN_, u=12, v=8))
    parts.append(ball((0.014, 0.368, 0.818), (0.014, 0.010, 0.010), "fff2e6", u=6, v=5))
    # Elles sourient, les yeux fermés.
    for x in (-1, 1):
        lid = smooth([(0.078 * x, 0.197, 0.862), (0.110 * x, 0.192, 0.882), (0.146 * x, 0.164, 0.868)], 3)
        parts.append(tube(lid, 0.0115, PLUM, sides=5))
        smile = smooth([(0.0, 0.243, 0.655), (0.040 * x, 0.235, 0.645), (0.092 * x, 0.205, 0.668), (0.128 * x, 0.176, 0.708)], 3)
        parts.append(tube(smile, 0.0115, PLUM, sides=5))
        parts.append(ball((0.150 * x, 0.158, 0.735), (0.032, 0.020, 0.024), "f0866e", turn=rot(0, 0, -0.6 * x), u=8, v=6))
        for k in range(2):
            a0 = Vector((0.052 * x, 0.262, 0.752 - 0.022 * k))
            parts.append(tube([a0, a0 + Vector((0.110 * x, -0.005, 0.018 - 0.045 * k))], 0.0055, pale, sides=4))
        # Les pieds, posés à plat.
        parts.append(ball((0.130 * x, 0.190, 0.190), (0.075, 0.105, 0.042), SKIN_, turn=rot(0, 0, -0.25 * x), u=12, v=8))
        for k in range(3):
            parts.append(ball((0.130 * x + 0.045 * (k - 1) + 0.022 * x, 0.285 - 0.012 * abs(k - 1), 0.186), (0.018, 0.032, 0.016), "fff2e6", u=6, v=5))
        # Les bras, courts ; les mains, énormes, en pelle, avec cinq griffes.
        wrist, up, palm = pose(x)
        parts.append(limb([(0.205 * x, 0.03, 0.560), Vector((0.265 * x, 0.075, 0.545)).lerp(wrist, 0.4), wrist], [0.078, 0.070, 0.058], deep, sides=9, n=4))
        up, palm = up.normalized(), palm.normalized()
        side = palm.cross(up).normalized()
        palm = up.cross(side)
        turn = Matrix((side, palm, up)).transposed()
        parts.append(ball(wrist + up * 0.062, (0.094, 0.034, 0.088), SKIN_, turn=turn, u=14, v=9))
        for k in range(5):
            q = (k - 2) * 0.42
            way = up * math.cos(q) + side * math.sin(q)
            a0 = wrist + up * 0.062 + way * 0.076
            parts.append(limb([a0, a0 + way * 0.034 + palm * 0.004, a0 + way * 0.070 + palm * 0.016], [0.021, 0.018, 0.005], "fff2e6", sides=6, n=2))
    # Une houppette, et la queue derrière.
    for k in (-1, 0, 1):
        parts.append(limb([(0.02 * k, 0, 0.985), (0.045 * k, 0.01, 1.030), (0.080 * k, 0.03, 1.062 - 0.014 * abs(k))], [0.022, 0.017, 0.004], deep, sides=6, n=3))
    parts.append(limb([(0, -0.225, 0.230), (0.02, -0.295, 0.225), (0.07, -0.315, 0.285)], [0.038, 0.030, 0.012], SKIN_, sides=8, n=4))
    whole = group("Taupe", parts, keep=0.80)
    finish([whole], depth=0.14, dark=0.46, tint="24143c")
    save(name)


def statuette_rouge():
    # Elle lève les deux mains.
    mole("statuette_rouge", "d8453c", "a62c38", "f59a78", lambda x: (Vector((0.335 * x, 0.120, 0.700)), Vector((0.30 * x, 0.10, 1)), Vector((0, 1, 0.1))))


def statuette_bleue():
    # Elle se tient le ventre : elle a bien mangé.
    mole("statuette_bleue", "4468c4", "2c4696", "a4c4f0", lambda x: (Vector((0.225 * x, 0.225, 0.430)), Vector((-1.0 * x, 0.30, -0.12)), Vector((0.15 * x, 1, 0.15))))


def statuette_jaune():
    # Elle salue d'une main, l'autre sur la hanche.
    def pose(x):
        if x < 0:
            return Vector((-0.345, 0.110, 0.735)), Vector((-0.42, 0.10, 1)), Vector((0, 1, 0.1))
        return Vector((0.285, 0.165, 0.420)), Vector((-0.55, 0.55, -0.55)), Vector((0.8, 0.8, 0))
    mole("statuette_jaune", "eeb23a", "bd7a28", "fbe2a0", pose)


ALL = [disquette, disquette_6, cle_scarabees, coeur_lave, ecailles_roc, cuir_murene, braise, plume, demi_echarpe, demi_echarpe_2, cle_phare, souffle, bottes_cire, lanterne, casque,
       cloche, cle_sardine, foulard, gps, piece, statuette_rouge, statuette_bleue, statuette_jaune]
if __name__ == "__main__":
    wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for make in ALL:
        if not wanted or make.__name__ in wanted:
            make()
