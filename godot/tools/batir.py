"""De quoi bâtir en matières peintes : planches, écorce, pierre, crépi, carapace, chacune dessinée pixel par pixel dans une
seule image par modèle (l'Atlas de armes.py), et les formes qui les portent. Servi par centre.py et scarabourg.py.
Ici l'avant regarde vers +Y (donc -Z dans Godot), le haut vers +Z ; un mètre vaut un mètre."""
import bpy, bmesh, math, os, random, sys
import numpy as np
from mathutils import Vector, Matrix

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import scarabee as s
import objets as b
import armes as k
from objets import Art, TAU, group, slab, smooth, taper
from armes import mix, sheet, pipe, cone, basis

V = Vector
OUT = os.path.join(b.HERE, "..", "assets", "models")
## Pixels par mètre, sur toutes les matières.
FINE = 34


# --- Matières ---------------------------------------------------------------------------------

def zone(name, w, h, base):
    return k.A.add(name, Art(int(w), int(h), base))


def flecks(a, color, n, seed, long=(3, 7), tall=1, upright=False, where=None):
    """De petits tirets francs, comme sur le bois du ponton."""
    dice = random.Random(seed)
    for _ in range(n):
        x, y, l = dice.randrange(a.w), dice.randrange(a.h), dice.randint(*long)
        hit = a.box(x, y, tall, l) if upright else a.box(x, y, l, tall)
        a.put(hit & where if where is not None else hit, color)


def planches(name, tones, dark, w=96, h=64, n=6, seed=1, nails=True, upright=True):
    """Des planches côte à côte : un joint sombre, une arête claire, des fils du bois, deux clous par bout."""
    a = zone(name, w, h, tones[0])
    dice = random.Random(seed)
    along, x, y = (w, a.x, a.y) if upright else (h, a.y, a.x)
    for i in range(n):
        lo, hi = round(i * along / n), round((i + 1) * along / n)
        inside = (x >= lo) & (x < hi)
        tone = tones[dice.randrange(len(tones))] if i else tones[0]
        a.put(inside, tone)
        a.put(inside & (x == lo + 1), mix(tone, "ffe9c0", 0.45))
        a.put(inside & (x == lo), dark)
        flecks(a, mix(tone, dark, 0.45), max(2, w * h // 700), seed * 31 + i, (4, 9), 1, upright, inside & (x > lo + 2))
        if nails:
            span = h if upright else w
            for at in (4, span - 5):
                a.put(inside & (np.abs(x - (lo + hi) / 2) < 1) & (y == at), dark)
    return a


def ecorce(name, base, dark, w=64, h=48, seed=3):
    """De l'écorce au feutre : de gros traits courts, dans le sens du tronc (u)."""
    a = zone(name, w, h, base)
    dice = random.Random(seed)
    for i in range(w * h // 190):
        x, y, l = dice.randrange(w), (i * 7.3) % h, dice.randint(8, 20)
        bend = dice.uniform(-2.5, 2.5)
        t = (a.x - x) / l
        a.put((t >= 0) & (t < 1) & (np.abs(a.y - y - bend * np.sin(t * 3.1)) < 1.4), dark)
    return a


def rondin(name, bark, wood, ring, w=24):
    """Le bout scié d'une bûche."""
    a = zone(name, w, w, bark)
    d = np.hypot(a.x + 0.5 - w / 2, a.y + 0.5 - w / 2) / (w / 2)
    a.put(d < 0.90, wood)
    for r in (0.66, 0.36):
        a.put(np.abs(d - r - 0.03 * np.sin(np.arctan2(a.y - w / 2, a.x - w / 2) * 3)) < 0.06, ring)
    return a


def pierre(name, base, dark, light, w=64, h=64, seed=1, grain=1.0):
    """De la roche : des éclats plus clairs et plus sombres, à bords francs."""
    a = zone(name, w, h, base)
    dice = random.Random(seed)
    for i in range(int(w * h / 95 * grain)):
        x, y, rx, ry = dice.randrange(w), dice.randrange(h), dice.uniform(2.5, 6.5), dice.uniform(1.5, 3.2)
        tilt = dice.uniform(-0.6, 0.6)
        u, v = (a.x - x) + (a.y - y) * tilt, (a.y - y) - (a.x - x) * tilt * 0.4
        a.put(np.abs(u) / rx + np.abs(v) / ry < 1, mix(base, (dark, light)[i % 2], dice.uniform(0.35, 0.75)))
    return a


# --- Formes -----------------------------------------------------------------------------------

def habille(o, name, seed=0, fine=FINE, turn=False, top=None):
    """Pose une matière sur une pièce à facettes : chaque face en prend un morceau à la bonne échelle, jamais étiré.
    turn : le dessin court dans l'autre sens. top : une autre matière pour les faces du dessus."""
    dice = random.Random(seed)
    mesh = o.data
    layer = mesh.uv_layers.get("UVMap") or mesh.uv_layers.new(name="UVMap")
    mesh.materials.clear()
    mesh.materials.append(k.A.mat)
    for p in mesh.polygons:
        n = p.normal
        which = top if top and n.z > 0.7 else name
        x, y, w, h = k.A.zones[which]
        if abs(n.z) > 0.8:
            across, down = V((1, 0, 0)), V((0, 1, 0))
        else:
            across = n.cross(V((0, 0, 1))).normalized()
            down = n.cross(across).normalized()
            if down.z > 0:
                down.negate()
        if turn:
            across, down = down, across
        at = [((mesh.vertices[mesh.loops[l].vertex_index].co).dot(across) * fine, (mesh.vertices[mesh.loops[l].vertex_index].co).dot(down) * fine) for l in p.loop_indices]
        lo = [min(q[i] for q in at) for i in (0, 1)]
        span = [max(q[i] for q in at) - lo[i] for i in (0, 1)]
        free = [max(0.0, size - 1 - sp) * dice.random() for size, sp in zip((w, h), span)]
        shrink = [min(1.0, (size - 1) / max(1e-6, sp)) for size, sp in zip((w, h), span)]
        for l, q in zip(p.loop_indices, at):
            layer.data[l].uv = (x + 0.5 + free[0] + (q[0] - lo[0]) * shrink[0], y + 0.5 + free[1] + (q[1] - lo[1]) * shrink[1])
        p.use_smooth = False
    return o


def cadre(o, name, flip=False):
    """Étale toute une image sur le devant d'une plaque (plan XZ de la pièce), comme une décalcomanie."""
    mesh = o.data
    layer = mesh.uv_layers.get("UVMap") or mesh.uv_layers.new(name="UVMap")
    mesh.materials.clear()
    mesh.materials.append(k.A.mat)
    xs, zs = [v.co.x for v in mesh.vertices], [v.co.z for v in mesh.vertices]
    x0, x1, z0, z1 = min(xs), max(xs), min(zs), max(zs)
    for l in mesh.loops:
        p = mesh.vertices[l.vertex_index].co
        u = (p.x - x0) / (x1 - x0)
        # Vu de face (depuis +Y), +X est à gauche.
        layer.data[l.index].uv = k.A.uv(name, u if flip else 1 - u, 1 - (p.z - z0) / (z1 - z0))
    return o


def pose(o, at, turn=None):
    o.data.transform(Matrix.Translation(V(at)) @ (turn.to_4x4() if turn else Matrix.Identity(4)))
    return o


def bloc(size, bevel=0.03, taper_=1.0):
    """Un pavé aux arêtes cassées, centré, pas encore habillé."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for w in bm.verts:
        q = taper_ if w.co.z > 0 else 1.0
        w.co = V((w.co.x * size[0] * q, w.co.y * size[1] * q, w.co.z * size[2]))
    if bevel:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=1, affect="EDGES")
    return s.obj(bm, "ffffff", True)


def tourne(profile, name, color="ffffff", n=16, at=(0, 0, 0), wrap=1.0, flat=False, turn=None, start=0.0, span=TAU, caps=(False, False), squash=(1, 1), us=None):
    """Une pièce tournée autour de Z : profile = (rayon, hauteur) du bas vers le haut. L'image fait le tour (u) et monte (v)."""
    shut = abs(span - TAU) < 1e-6
    count = n if shut else n + 1
    long = [0.0]
    for p, q in zip(profile, profile[1:]):
        long.append(long[-1] + math.dist(p, q))
    rings = []
    for r, z in profile:
        ring = []
        for i in range(count):
            a = start + span * i / n
            q = V((r * math.sin(a) * squash[0], r * math.cos(a) * squash[1], z))
            ring.append(V(at) + (turn @ q if turn else q))
        rings.append(ring)
    bm = bmesh.new()
    layer = bm.loops.layers.uv.new("UVMap")
    rows = [[bm.verts.new(r[0])] * count if (r[0] - r[count // 2]).length < 1e-6 else [bm.verts.new(p) for p in r] for r in rings]
    vs = us or [1 - l / long[-1] for l in long]
    def face(vs_, uvs):
        keep = [i for i in range(len(vs_)) if vs_[i] is not vs_[i - 1]]
        if len(keep) > 2:
            f = bm.faces.new([vs_[i] for i in keep])
            for l, i in zip(f.loops, keep):
                l[layer].uv = k.A.uv(name, *uvs[i]) if name else (0, 0)
    # L'image se lit de l'extérieur, de gauche à droite.
    across = lambda i: 1 - abs(((i / n * wrap) + 1) % 2 - 1) if wrap != 1 else 1 - i / n
    for j in range(len(rows) - 1):
        for i in range(n):
            q = (i + 1) % count
            face((rows[j][q], rows[j][i], rows[j + 1][i], rows[j + 1][q]), ((across(i + 1), vs[j]), (across(i), vs[j]), (across(i), vs[j + 1]), (across(i + 1), vs[j + 1])))
    for j, wanted in ((0, caps[0]), (-1, caps[1])):
        if wanted:
            face(rows[j] if j else rows[j][::-1], [(across(i), vs[j]) for i in range(n)])
    mesh = bpy.data.meshes.new("m")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(k.A.mat if name else s.paint(color))
    for p in mesh.polygons:
        p.use_smooth = not flat
    o = bpy.data.objects.new("o", mesh)
    bpy.context.collection.objects.link(o)
    return o


def buche(a, c, r, bark, end, sides=8, seed=0, tip=None):
    """Une bûche droite de a à c, ses deux bouts sciés ; tip : la matière du bout c (brûlé, par exemple)."""
    a, c = V(a), V(c)
    d = (c - a).normalized()
    side = d.orthogonal().normalized()
    up = d.cross(side)
    rings = [[p + (side * math.cos(TAU * i / sides) + up * math.sin(TAU * i / sides)) * r for i in range(sides)] for p in (a, c)]
    parts = [sheet(rings, bark, caps=(False, False), us=[0, min(1.0, (c - a).length * 60 / k.A.zones[bark][2])])]
    for ring, which, way in ((rings[0][::-1], end, -d), (rings[1], tip or end, d)):
        bm = bmesh.new()
        layer = bm.loops.layers.uv.new("UVMap")
        f = bm.faces.new([bm.verts.new(p) for p in ring])
        for i, l in enumerate(f.loops):
            l[layer].uv = k.A.uv(which, 0.5 + 0.5 * math.cos(TAU * i / sides), 0.5 + 0.5 * math.sin(TAU * i / sides))
        mesh = bpy.data.meshes.new("m")
        bm.to_mesh(mesh)
        bm.free()
        mesh.materials.append(k.A.mat)
        o = bpy.data.objects.new("o", mesh)
        bpy.context.collection.objects.link(o)
        parts.append(o)
    return parts


def boule(at, r, name=None, color="ffffff", u=12, v=8, turn=None):
    """Une boule ; name : l'image en fait le tour."""
    if not name:
        return s.ball(at, r, color, u=u, v=v, turn=turn)
    rows = [(math.sin(math.pi * i / v), -math.cos(math.pi * i / v)) for i in range(v + 1)]
    o = tourne([(max(0.0, q) if 0 < i < v else 0.0, z) for i, (q, z) in enumerate(rows)], name, n=u)
    o.data.transform(Matrix.Diagonal((*r, 1)))
    return pose(o, at, turn)


# --- Sortie -----------------------------------------------------------------------------------

def debut(name):
    k.start(name)


def fin(name, objects, depth=0.5, dark=0.34, tint="2a1c3c", keep=(), light=None, bright=("Lueur",), vifs=()):
    """Ombre des creux, image, puis le fichier. bright : les pièces qui luisent, sans ombre. vifs : celles que le jeu anime
    (miel.py), qui ont déjà leur matière."""
    for o in objects:
        if "UVMap" not in o.data.uv_layers:
            o.data.uv_layers.new(name="UVMap")
    dim = [o for o in objects if not o.name.startswith(tuple(bright))]
    b.finish(dim, depth, dark, tint, keep=keep, light=light)
    if len(dim) < len(objects):
        b.finish([o for o in objects if o not in dim], depth, 0.0)
    k.A.close(objects)
    count = sum(len(p.vertices) - 2 for o in objects + list(vifs) for p in o.data.polygons)
    print("BATI %s : %d triangles, %d pièces, image haute de %d" % (name, count, len(objects), k.A.y + k.A.row))
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects + list(vifs):
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True,
        export_yup=True, export_apply=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
