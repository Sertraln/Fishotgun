"""Habille le lapin du jeu pour en faire toute la famille : Pruneau (celui qu'on joue), Civet, Terrine, Moutarde, Mamie Clapier, Papa et Maman,
et Cannelle, qui trouve le Fishodex suivant dans une autre ville.
Squelette et animations restent ceux de player_rounded.glb : seuls le pelage, les oreilles et les accessoires changent.
Chaque lapin a aussi son icône de profil (assets/ui/portraits/), du même dessin que assets/ui/portraits/pruneau.png.
À relancer depuis godot/ si un modèle change (un ou plusieurs noms après -- pour ne refaire que ceux-là) :
blender --background --python tools/famille.py -- civet mamie"""
import bpy, math, os, sys
import numpy as np
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scarabee import materials, ball, tube, curve, lathe, patch, OUT
from magouille import Skin, fin, turn_x, turn_y, turn_z

UI = os.path.join(OUT, "..", "ui", "portraits")
DARK, WHITE, PINK = "3b3336", "fffdf6", "d0b4c0"
HEAD = Skin((0, 0, 1.515), (0.57, 0.52, 0.505))
BELLY = Skin((0, 0, 0.78), (0.31, 0.30, 0.47), 0.1)
rgb = lambda code: np.array([int(code[i:i + 2], 16) for i in (0, 2, 4)], float)


# --- Le lapin de base ----------------------------------------------------------------

def load(gun):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials.clear()
    bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, "player_rounded.glb"))
    for o in list(bpy.data.objects):
        if o.name in ("Icosphere", "Objet vide", "vide") or (o.name == "Shotgun" and not gun):
            bpy.data.objects.remove(o)
    rig = bpy.data.objects["Armature"]
    if rig.animation_data:
        rig.animation_data.action = None
        for track in rig.animation_data.nla_tracks:
            track.mute = True
    for b in rig.pose.bones:
        b.matrix_basis = Matrix()
    return rig


def base():
    """La texture d'origine, ligne 0 en haut."""
    im = next(i for i in bpy.data.images if "default_texture" in i.name)
    return np.array(im.pixels[:]).reshape(512, 512, 4)[::-1, :, :3] * 255


def paint_mesh(o, coat, features):
    """Peint la texture d'un morceau d'après la place de chaque point sur le corps, puis repose le visage dessus."""
    N = 512
    me = o.data
    uv = me.uv_layers[0].data
    at = [o.matrix_world @ v.co for v in me.vertices]
    if o.name == "ears":
        # Le dos des oreilles n'a pas de place à lui dans la texture : on lui donne le bas, resté libre.
        for f in me.polygons:
            q = [uv[l].uv for l in f.loop_indices]
            if abs(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(q, q[1:] + q[:1]))) < 1e-5:
                for l in f.loop_indices:
                    p = at[me.loops[l].vertex_index]
                    uv[l].uv = (0.02 + (p.x + 0.62) * 0.55, 0.02 + (p.z - 1.85) * 0.70)
    me.calc_loop_triangles()
    out = np.tile(coat(o.name, np.array([sum(at, Vector()) / len(at)]))[0], (N, N, 1))
    seen = np.zeros((N, N), bool)
    # Le visage en dernier : là où deux faces se partagent un pixel, c'est lui qui compte.
    for t in sorted(me.loop_triangles, key=lambda t: t.normal.y if o.name == "head" else 0):
        q = np.array([[uv[l].uv[0] % 1.0001 * N, (1 - uv[l].uv[1] % 1.0001) * N] for l in t.loops])
        p = np.array([at[v] for v in t.vertices])
        x0, y0 = np.floor(q.min(0)).astype(int) - 1
        x1, y1 = np.ceil(q.max(0)).astype(int) + 1
        xs, ys = np.meshgrid(np.arange(max(x0, 0), min(x1, N)), np.arange(max(y0, 0), min(y1, N)))
        if xs.size == 0:
            continue
        a, b, c = q
        area = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(area) < 1e-9:
            continue
        px, py = xs + 0.5, ys + 0.5
        u = ((px - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (py - a[1])) / area
        v = ((b[0] - a[0]) * (py - a[1]) - (px - a[0]) * (b[1] - a[1])) / area
        # Un pixel de marge : pas de couture claire entre deux morceaux.
        far = 1.5 / max(1e-6, math.sqrt(abs(area)))
        inside = (u > -far) & (v > -far) & (u + v < 1 + far)
        core = (u >= 0) & (v >= 0) & (u + v <= 1)
        inside &= core | ~seen[ys, xs]
        if not inside.any():
            continue
        w = np.stack([1 - u - v, u, v], -1)[inside]
        out[ys[inside], xs[inside]] = coat(o.name, w @ p)
        seen[ys[inside], xs[inside]] |= core[inside]
    if features is not None:
        mask, colors = features
        out[mask] = colors[mask]
    # La peinture déborde autour de chaque morceau : vue de loin, la découpe ne laisse plus de fil clair.
    for _ in range(24):
        for axis, step in ((0, 1), (0, -1), (1, 1), (1, -1)):
            near = np.roll(seen, step, axis) & ~seen
            out[near] = np.roll(out, step, axis)[near]
            seen |= near
    im = bpy.data.images.new(o.name, N, N)
    im.pixels = np.concatenate([out[::-1] / 255, np.ones((N, N, 1))], -1).ravel()
    im.pack()
    m = bpy.data.materials.new(o.name)
    m.use_nodes = True
    tex = m.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image, tex.interpolation = im, "Closest"
    shader = m.node_tree.nodes["Principled BSDF"]
    m.node_tree.links.new(tex.outputs["Color"], shader.inputs["Base Color"])
    shader.inputs["Roughness"].default_value = 1
    me.materials.clear()
    me.materials.append(m)
    while me.color_attributes:
        me.color_attributes.remove(me.color_attributes[0])


def stroke(img, mask, points, width, color):
    """Trait rond sur la texture du visage (x, y en pixels, y vers le bas)."""
    ys, xs = np.mgrid[0:512, 0:512]
    for (ax, ay), (bx, by) in zip(points, points[1:]):
        dx, dy = bx - ax, by - ay
        k = np.clip(((xs - ax) * dx + (ys - ay) * dy) / max(1e-6, dx * dx + dy * dy), 0, 1)
        hit = np.hypot(xs - ax - k * dx, ys - ay - k * dy) <= width / 2
        img[hit], mask[hit] = rgb(color), True


def oval(img, mask, x, y, rx, ry, color):
    ys, xs = np.mgrid[0:512, 0:512]
    hit = ((xs - x) / rx) ** 2 + ((ys - y) / ry) ** 2 <= 1
    img[hit], mask[hit] = rgb(color), True


def visage(src, look):
    """Yeux et bouche d'origine, avec les petites différences de chacun. Milieu du visage : x = 381."""
    img, mask = src.copy(), np.zeros((512, 512), bool)
    differs = np.abs(src - src[400, 50]).sum(-1) > 24
    mask[232:345, 290:475] = differs[232:345, 290:475]
    dark = mask & (src.sum(-1) < 330)
    img[dark] = rgb(DARK)
    if look.get("eyes") == "shut":
        mask[232:304, 290:475] = False
        for x in (329, 436):
            stroke(img, mask, [(x + 25 * math.cos(a), 286 - 22 * math.sin(a)) for a in [math.pi * i / 12 for i in range(13)]], 7, DARK)
    if look.get("lashes"):
        for x, s in ((329, -1), (436, 1)):
            for dx, dy in ((26, -20), (31, -6)):
                stroke(img, mask, [(x + 19 * s, 262 + dy * 0.4), (x + dx * s, 254 + dy)], 6, DARK)
    if look.get("lids"):
        # Paupière à moitié baissée.
        for x in (329, 436):
            ys, xs = np.mgrid[0:512, 0:512]
            hit = (np.abs(xs - x) < 27) & (ys < 264) & (ys > 238)
            mask[hit] = False
            stroke(img, mask, [(x - 26, 266), (x, 262), (x + 26, 266)], 7, DARK)
    for (x0, y0), (x1, y1) in look.get("brows", []):
        stroke(img, mask, [(381 + x0, y0), (381 + x1, y1)], 9, look.get("brow", DARK))
        stroke(img, mask, [(381 - x0, y0), (381 - x1, y1)], 9, look.get("brow", DARK))
    mouth = look.get("mouth")
    if mouth:
        mask[316:345, 340:425] = False
    if mouth == "teeth":
        stroke(img, mask, [(381 + 30 * math.sin(a), 317 + 17 * math.cos(a)) for a in [-1.45 + 2.9 * i / 12 for i in range(13)]], 6, DARK)
        for x in (374, 388):
            oval(img, mask, x, 341, 10, 12, DARK)
            oval(img, mask, x, 340, 6.5, 9, WHITE)
    elif mouth == "grin":
        ys, xs = np.mgrid[0:512, 0:512]
        for r, col in ((1.0, DARK), (0.78, "b5555a")):
            hit = (((xs - 381) / (33 * r)) ** 2 + ((ys - 318) / (30 * r)) ** 2 <= 1) & (ys > 318 + 5 * (1 - r))
            img[hit], mask[hit] = rgb(col), True
        oval(img, mask, 381, 324, 9, 6, WHITE)
    elif mouth == "smirk":
        stroke(img, mask, [(352, 328), (372, 334), (394, 332), (412, 318)], 6, DARK)
    elif mouth == "small":
        stroke(img, mask, [(366, 324), (374, 331), (381, 325), (388, 331), (396, 324)], 6, DARK)
    for dx, dy in look.get("freckles", []):
        for s in (-1, 1):
            oval(img, mask, 381 + dx * s, dy, 4, 4, look["freckle"])
    if look.get("blush"):
        for s in (-1, 1):
            oval(img, mask, 381 + 92 * s, 318, 17, 9, look["blush"])
    return mask, img


def fold(rig, side, start, end, angle, twist=0.0):
    """Plie une oreille : side = -1 ou 1, start et end sont des parts de sa longueur."""
    o = bpy.data.objects["ears"]
    root, tip = Vector((0.23 * side, 0, 1.87)), Vector((0.47 * side, 0, 2.53))
    along = (tip - root).normalized()
    long = (tip - root).length
    inv = o.matrix_world.inverted()
    n = 24
    # La ligne pliée, pas à pas.
    line, dirs = [root.copy()], []
    for i in range(n * 2):
        t = (i + 0.5) / n
        k = max(0.0, min(1.0, (t - start) / (end - start)))
        turn = turn_y(angle * side * k * k * (3 - 2 * k)) @ turn_x(twist * k)
        dirs.append(turn)
        line.append(line[-1] + turn @ along * (long / n))
    for v in o.data.vertices:
        p = o.matrix_world @ v.co
        if p.x * side < 0:
            continue
        t = (p - root).dot(along) / long
        if t <= 0:
            continue
        i = min(int(t * n), n * 2 - 1)
        across = p - (root + along * (t * long))
        v.co = inv @ (line[i] + dirs[i] @ along * (t * long - i * long / n) + dirs[i] @ across)


def lop(side, fur, tip, inner):
    """Une oreille de bélier, sculptée d'un bloc : elle sort du crâne, se plie en bosse ronde et pend contre la joue.
    Son côté large regarde vers l'extérieur ; le rose est dessous, contre la joue, et ne se voit que par la tranche."""
    line = [(0.25, -0.02, 1.86), (0.36, -0.04, 1.965), (0.46, -0.07, 1.955), (0.545, -0.09, 1.86), (0.595, -0.10, 1.73), (0.625, -0.10, 1.56),
            (0.635, -0.09, 1.38), (0.625, -0.08, 1.20), (0.600, -0.07, 1.04), (0.580, -0.07, 0.955)]
    wide = [0.085, 0.10, 0.12, 0.145, 0.175, 0.21, 0.24, 0.235, 0.165, 0.02]
    thick = [0.075, 0.075, 0.07, 0.065, 0.06, 0.058, 0.058, 0.055, 0.045, 0.012]
    n, m = 40, 20
    def at(seq, t):
        """Catmull-Rom, t de 0 à 1."""
        x = t * (len(seq) - 1)
        i = min(int(x), len(seq) - 2)
        q = [np.array(seq[max(0, min(len(seq) - 1, i + k))], float) for k in (-1, 0, 1, 2)]
        k = x - i
        return 0.5 * (2 * q[1] + (q[2] - q[0]) * k + (2 * q[0] - 5 * q[1] + 4 * q[2] - q[3]) * k * k + (3 * q[1] - q[0] - 3 * q[2] + q[3]) * k ** 3)
    def skin(t, a, puff=0.0):
        c, on = Vector(at(line, t)), Vector(at(line, min(1.0, t + 0.01)))- Vector(at(line, max(0.0, t - 0.01)))
        # Le plat de l'oreille se tourne un peu vers l'avant en descendant : de face, on la voit pleine.
        broad = Vector((0.42 * min(1.0, t * 2), 1, 0))
        broad = (broad - on.normalized() * broad.dot(on.normalized())).normalized()
        out = broad.cross(on.normalized()).normalized()
        if out.dot(Vector((1, 0, 0.6))) < 0:
            out = -out
        # En gouttière : les bords reviennent vers la joue.
        p = c + broad * math.cos(a) * float(at(wide, t)) + out * (math.sin(a) * (float(at(thick, t)) + puff) - 0.035 * math.cos(a) ** 2 * min(1.0, t * 2))
        return Vector((p.x * side, p.y, p.z))
    shell = lambda a, b: patch(lambda u, v: skin(a + (b - a) * v, math.tau * u), fur if a == 0.0 else tip, m, n if a == 0.0 else 10)
    pink = patch(lambda u, v: skin(0.36 + 0.56 * v, -math.pi / 2 + (u - 0.5) * 2.1 * math.sin(math.pi * (0.12 + 0.76 * v)) ** 0.5, 0.006), inner, 8, 24)
    return [shell(0.0, 0.86), shell(0.86, 1.0), pink]


def stretch(name, pivot, scale):
    o = bpy.data.objects[name]
    inv = o.matrix_world.inverted()
    for v in o.data.vertices:
        p = o.matrix_world @ v.co
        v.co = inv @ Vector([c + (a - c) * s for a, c, s in zip(p, pivot, scale)])


def clear(p, gap, part="head", snug=False):
    """Le point p, repoussé à « gap » au-dessus de la peau s'il y entrait ; « snug » : posé dessus dans tous les cas."""
    o = bpy.data.objects[part]
    inv = o.matrix_world.inverted()
    _, hit, normal, _ = o.closest_point_on_mesh(inv @ Vector(p))
    hit, normal = o.matrix_world @ hit, (o.matrix_world.to_3x3() @ normal).normalized()
    return hit + normal * gap if snug or (Vector(p) - hit).dot(normal) < gap else Vector(p)


def wear(rig, name, parts, bone):
    """Accroche des morceaux à un os : ils suivent toutes les animations. « bone » peut aussi être une fonction
    qui donne, pour un point, la part de chaque os : c'est ce qu'il faut à un tissu."""
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = o.data.name = name
    if callable(bone):
        for v in o.data.vertices:
            for b, k in bone(o.matrix_world @ v.co).items():
                if k > 0.001:
                    (o.vertex_groups.get(b) or o.vertex_groups.new(name=b)).add([v.index], k, "REPLACE")
    else:
        o.vertex_groups.new(name=bone).add(range(len(o.data.vertices)), 1.0, "REPLACE")
    o.modifiers.new("Armature", "ARMATURE").object = rig
    o.parent = rig
    o.matrix_parent_inverse = rig.matrix_world.inverted()


# --- Accessoires ------------------------------------------------------------------------

def neck(color, thick=0.075, z=1.045, r=0.245, sides=10):
    return tube([(r * math.cos(a), r * 0.95 * math.sin(a), z - 0.015 * math.sin(a)) for a in [math.tau * i / 22 for i in range(23)]], thick, color, sides=sides)


def daisy(at, out, petal, heart, size):
    out = Vector(out).normalized()
    flat = out.to_track_quat("Z", "Y").to_matrix()
    parts = []
    for k in range(6):
        a = math.tau * k / 6
        parts.append(ball(Vector(at) + flat @ Vector((size * 0.62 * math.cos(a), size * 0.62 * math.sin(a), 0)), (size * 0.44, size * 0.34, size * 0.17), petal, turn=flat @ turn_z(a), u=12, v=8))
    parts.append(ball(Vector(at) + out * size * 0.14, (size * 0.34, size * 0.34, size * 0.24), heart, turn=flat, u=12, v=8))
    return parts


def bow(at, color, dark, size, turn=None):
    turn = turn or Matrix.Identity(3)
    parts = [ball(Vector(at) + turn @ Vector((size * 0.62 * s, 0, 0)), (size * 0.62, size * 0.26, size * 0.44), color, turn=turn, bend=lambda p, s=s: Vector((p.x, p.y, p.z * (0.55 + 0.5 * p.x * s)))) for s in (-1, 1)]
    return parts + [ball(Vector(at) + turn @ Vector((0, size * 0.10, 0)), (size * 0.22, size * 0.24, size * 0.26), dark, turn=turn)]


def lock(points, radii, color):
    return tube(curve(*points, len(radii)), radii, color, sides=9, squash=0.75)


# --- Pelages ----------------------------------------------------------------------------------

def coat(fur, light, socks=0.0, mitts=0.0, muzzle=None, blaze=None, tips=None, patches=(), belly=(0.215, 0.34), stripes=None):
    """Rend la fonction qui donne la couleur du poil en un point du corps."""
    def color(part, p):
        x, y, z = p[:, 0], p[:, 1], p[:, 2]
        out = np.tile(rgb(fur), (len(p), 1))
        def put(where, code):
            out[where] = rgb(code)
        if part == "head":
            for (px, py, pz), r, code in patches:
                put((x - px) ** 2 + (y - py) ** 2 + (z - pz) ** 2 < r * r, code)
            if blaze:
                put((y > -0.1) & (np.abs(x) < 0.055 + 0.30 * np.clip((1.62 - z) / 0.32, 0, 1) ** 1.4), blaze)
            if muzzle:
                put((y > 0) & ((x / 0.31) ** 2 + ((z - 1.285) / 0.175) ** 2 < 1), muzzle)
            if stripes:
                put((y < 0.25) & (np.abs(x) < 0.17) & (np.sin(z * 26 + np.abs(x) * 9) > 0.45) & (z > 1.45), stripes)
        elif part == "body":
            put((y > 0) & ((x / belly[0]) ** 2 + ((z - 0.72) / belly[1]) ** 2 < 1), light)
            # Les jambes font partie du corps (tools/couture.py).
            if socks:
                put(z < socks + 0.018 * np.sin(np.arctan2(y, np.abs(x) - 0.11) * 5), light)
        elif part == "arms" and mitts:
            put(np.abs(x) > mitts + 0.014 * np.sin(np.arctan2(y, z - 0.94) * 5), light)
        elif part == "ears" and tips:
            put(z > 2.28 + 0.03 * np.sin(x * 60), tips)
        elif part == "tail":
            put(np.ones(len(p), bool), light)
        return out
    return color


def dress(name, fur, look, inner=PINK, gun=True, size=1.0, ears=(), plump=1.0, tall=1.0, stuff=None):
    rig = load(gun)
    src = base()
    face = visage(src, look)
    pink = np.zeros((512, 512), bool)
    pink[0:190, 400:492] = np.abs(src[0:190, 400:492] - src[400, 50]).sum(-1) > 24
    for part in ("head", "body", "arms", "tail", "ears"):
        o = bpy.data.objects[part]
        paint_mesh(o, fur, face if part == "head" else (pink, np.tile(rgb(inner), (512, 512, 1))) if part == "ears" else None)
    if plump != 1.0:
        stretch("body", (0, 0, 0.75), (plump, plump, 1.0))
    if tall != 1.0:
        stretch("ears", (0, 0, 1.90), (1.06, 1.0, tall))
    for bend in ears:
        fold(rig, *bend)
    if stuff:
        for label, (bone, parts) in stuff().items():
            wear(rig, label, parts, bone)
    if size != 1.0:
        rig.scale *= size
    if rig.animation_data:
        for track in rig.animation_data.nla_tracks:
            track.mute = False
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True, export_animation_mode="NLA_TRACKS" if rig.animation_data and rig.animation_data.nla_tracks else "ACTIONS")
    portrait(name, rig, size)


# --- Icône ---------------------------------------------------------------------------------------

def portrait(name, rig, size):
    """La tête de face, à plat, un pixel de texture par pixel : 69 x 90, contour sombre de 2 pixels."""
    os.makedirs(UI, exist_ok=True)
    if rig.animation_data:
        for track in rig.animation_data.nla_tracks:
            track.mute = True
    for b in rig.pose.bones:
        b.matrix_basis = Matrix()
    scene = bpy.context.scene
    W, H = 72, 96
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    cam.data.type, cam.data.ortho_scale = "ORTHO", 1.80 * size * H / 96
    cam.location, cam.rotation_euler = (0, 6, 1.76 * size), (math.pi / 2, 0, math.pi)
    scene.camera = cam
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.render.resolution_x, scene.render.resolution_y = W, H
    scene.render.film_transparent = True
    scene.display.render_aa = "OFF"
    scene.display.shading.light = "FLAT"
    scene.display.shading.color_type = "TEXTURE"
    scene.view_settings.view_transform = "Standard"
    # Le rendu lit la couleur « viewport » des matières unies.
    for m in bpy.data.materials:
        if m.use_nodes and "Principled BSDF" in m.node_tree.nodes:
            m.diffuse_color = m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value
    def shot(names):
        for o in bpy.data.objects:
            if o.type == "MESH":
                o.hide_render = o.name not in names
        path = os.path.join(bpy.app.tempdir, "p.png")
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(path)
        im.colorspace_settings.name = "Non-Color"
        px = np.array(im.pixels[:]).reshape(H, W, 4)[::-1].copy()
        bpy.data.images.remove(im)
        px[..., 3] = px[..., 3] > 0.5
        return px
    def grow(m):
        out = m.copy()
        out[1:] |= m[:-1]; out[:-1] |= m[1:]; out[:, 1:] |= m[:, :-1]; out[:, :-1] |= m[:, 1:]
        return out
    extra = [o.name for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("Tete")]
    ink = np.array([*(rgb("43282f") / 255), 1])
    page = np.zeros((H, W, 4))
    layers = [["ears"], ["head"]] + [[n] for n in sorted(extra)]
    for i, layer in enumerate(layers):
        px = shot(layer)
        full = px[..., 3] > 0
        # Les accessoires cachés derrière la tête ne passent pas devant.
        if i > 1:
            both = shot(["head"] + layer)
            full &= np.abs(both - px).sum(-1) < 0.02
        rim = grow(full) & ~full
        if i < 2:
            rim |= grow(rim | full) & ~full
        page[rim] = ink
        page[full] = px[full]
    # Un petit menton d'ombre, comme un vrai dessin.
    im = bpy.data.images.new(name, W, H, alpha=True)
    im.pixels = page[::-1].ravel()
    im.filepath_raw, im.file_format = os.path.join(UI, name + ".png"), "PNG"
    im.save()


# --- La famille --------------------------------------------------------------------------------------

def civet():
    """Le gourmand : chocolat, une oreille qui tombe, foulard rouge."""
    def stuff():
        parts = [neck("b8493f")]
        parts.append(patch(lambda u, v: BELLY.round((u - 0.5) * 1.75 * (1 - v), 1.02 - 0.27 * v, 0.045 - 0.02 * v), "b8493f", 10, 8))
        for a, z in ((-0.42, 0.965), (0.0, 0.965), (0.42, 0.965), (-0.20, 0.895), (0.20, 0.895), (0.0, 0.825)):
            parts.append(ball(BELLY.round(a, z, 0.052), (0.022, 0.012, 0.022), "fbe3b0", u=10, v=6))
        parts += [ball((0.0, -0.27, 1.04), (0.06, 0.05, 0.05), "d4614f")]
        for s in (-1, 1):
            parts.append(lock(((0, -0.29, 1.03), (0.10 * s, -0.40, 0.98), (0.13 * s, -0.36, 0.84)), [0.03, 0.05, 0.06, 0.055, 0.01], "d4614f"))
        return {"Foulard": ("Os.007", parts)}
    dress("civet", coat("8a5638", "f6e2c2", socks=0.15, mitts=0.585, muzzle="f6e2c2", tips="5e3826"), {"mouth": "teeth", "brows": [((40, 226), (66, 222))], "brow": "5e3826"},
          inner="e2a992", ears=[(1, 0.42, 0.72, 2.25)], plump=1.10, stuff=stuff)


def terrine():
    """La futée : gris-bleu à liste blanche, une fleur à l'oreille."""
    def stuff():
        flower = daisy((-0.335, 0.20, 1.985), (-0.45, 1, 0.45), "ff9fb0", "ffd257", 0.155)
        flower.append(ball((-0.44, 0.13, 1.91), (0.085, 0.03, 0.045), "6fae5a", turn=turn_y(-0.7)))
        return {"Tete_fleur": ("Os", flower), "Noeud": ("Os.007", [neck("3e7167", 0.045)] + bow((0, 0.315, 1.0), "4f9486", "3e7167", 0.125))}
    dress("terrine", coat("8798b8", "fffaf0", socks=0.20, mitts=0.55, blaze="fffaf0", tips="5f6f92"), {"mouth": "smirk", "lashes": True, "blush": "f0b3b8"},
          inner="f0b3b8", stuff=stuff)


def moutarde():
    """Le casse-cou : jaune moutarde, un épi, une écharpe verte et un grand sourire."""
    def stuff():
        tuft = []
        # Entre les oreilles, qui partent à 0,20 du milieu : il pousse vers le haut et vers l'avant.
        for x, lean, h in ((-0.10, -0.09, 0.18), (0.0, 0.03, 0.28), (0.09, 0.11, 0.21), (0.03, 0.06, 0.12)):
            root = Vector((x * 0.6, 0.15, 1.955))
            tuft.append(lock((root, root + Vector((x * 0.4 + lean * 0.10, 0.07, h * 0.6)), root + Vector((lean * 0.8, 0.20, h * 0.95))), [0.062, 0.068, 0.056, 0.036, 0.004], "b87a1f"))
        scarf = [neck("4f8f4a", 0.082)]
        for k in range(8):
            a = math.tau * k / 8 + 0.2
            c = Vector((0.245 * math.cos(a), 0.233 * math.sin(a), 1.045 - 0.015 * math.sin(a)))
            along = Vector((-math.sin(a), math.cos(a), 0))
            scarf.append(tube([c - along * 0.026, c + along * 0.026], 0.0865, "d9e8a0", sides=10))
        for x, dx, y in ((0.13, 0.12, 0.0), (0.19, 0.24, -0.04)):
            line = curve((x, 0.235 + y, 1.03), (x + dx * 0.4, 0.40 + y, 0.90), (x + dx * 0.7, 0.33 + y, 0.70), 9)
            scarf.append(tube(line, [0.05, 0.062, 0.066, 0.068, 0.068, 0.068, 0.068, 0.068, 0.066], "4f8f4a", sides=10, squash=0.42))
            for i in (5, 7):
                scarf.append(tube([line[i], line[i] + (line[i + 1] - line[i]) * 0.6], 0.0715, "d9e8a0", sides=10, squash=0.45))
        return {"Tete_epi": ("Os", tuft), "Echarpe": ("Os.007", scarf)}
    dress("moutarde", coat("e6b23c", "fff0bf", socks=0.12, mitts=0.60, muzzle="fff0bf", tips="b87a1f", patches=[((-0.40, 0.33, 1.63), 0.23, "c98f2a")]), {"mouth": "grin", "freckles": [(76, 312), (90, 306), (88, 322)], "freckle": "b87a1f"},
          inner="f0a878", ears=[(-1, 0.80, 1.05, 0.9)], stuff=stuff)


def pruneau():
    """Pruneau, celui qu'on joue : blanc, la tache de Maman sur l'œil, le bout des oreilles couleur prune,
    et au cou le vieux flotteur de pêche de Papa."""
    def stuff():
        cord, red, white = "6b4630", "d8473c", "fff6e4"
        at = clear(Vector((0, 0.40, 0.90)), 0.062, "body", snug=True)
        parts = [neck(cord, 0.020, 1.04, 0.262, 7)]
        for s in (-1, 1):
            parts.append(tube([clear(Vector((0.13 * s, 0.24, 1.035)), 0.02, "body"), clear(Vector((0.06 * s, 0.30, 0.99)), 0.03, "body"), at + Vector((0, 0, 0.09))], 0.015, cord, sides=6))
        parts.append(ball(at, (0.070, 0.066, 0.074), white, u=18, v=12))
        parts.append(ball(at + Vector((0, 0.001, 0.020)), (0.0725, 0.0685, 0.057), red, u=18, v=12))
        parts.append(tube([at + Vector((0, 0, 0.06)), at + Vector((0, 0, 0.115))], 0.017, white, sides=8))
        parts.append(tube([at + Vector((0, 0, -0.06)), at + Vector((0, 0, -0.105))], 0.013, cord, sides=8))
        return {"Flotteur": ("Os.007", parts)}
    dress("pruneau", coat("fffaf1", "ffffff", tips="7d5a9c", patches=[((-0.36, 0.36, 1.66), 0.25, "b7a6d8")]), {"blush": "f3b3b8"},
          inner="eab0c2", stuff=stuff)


def mamie():
    """Mamie Clapier : gris perle, de longues oreilles qui tombent, lunettes, chignon piqué d'aiguilles à
    tricoter, une robe unie et son châle."""
    robe, hem = "4f7f78", "f7ecd2"
    fur = coat("cfc3c0", "f7f2ea", muzzle="f7f2ea", tips="b3a5a6")
    def dressed(part, p):
        out = fur(part, p)
        if part == "body":
            out[p[:, 2] > 0.36] = rgb(robe)
            out[(p[:, 2] > 0.36) & (p[:, 2] < 0.41)] = rgb(hem)
        elif part == "arms":
            out[np.abs(p[:, 0]) < 0.56] = rgb(robe)
            out[(np.abs(p[:, 0]) >= 0.56) & (np.abs(p[:, 0]) < 0.59)] = rgb(hem)
        return out
    def stuff():
        gold, wool, hair = "e0b04a", "b5524a", "f7f2ea"
        glasses, hinge = [], {}
        for s in (-1, 1):
            out = Vector((0.30 * s, 1, 0.0)).normalized()
            flat = out.to_track_quat("Z", "Y").to_matrix()
            c = Vector((0.192 * s, 0.30, 1.515))
            ring = [flat @ Vector((0.145 * math.cos(a), 0.145 * math.sin(a), 0)) for a in [math.tau * i / 24 for i in range(25)]]
            # Le verre avance jusqu'à ce que toute sa monture soit devant le visage.
            while min((c + r - clear(c + r, 0.016)).length < 1e-6 for r in ring) == 0:
                c += out * 0.003
            glasses.append(tube([c + r for r in ring], 0.018, gold, sides=8))
            hinge[s] = c
            # La branche longe la joue et passe derrière l'oreille.
            side = max(ring, key=lambda r: r.x * s)
            line = [c + side]
            for i in range(1, 10):
                a = 1.02 + 0.092 * i
                line.append(clear(Vector((0.62 * math.sin(a) * s, 0.58 * math.cos(a), 1.525 + 0.012 * i)), 0.026, snug=True))
            glasses.append(tube(line, 0.014, gold, sides=6))
        nose = [hinge[-1].lerp(hinge[1], 0.5 + 0.125 * k) for k in (-1, 0, 1)]
        glasses.append(tube([clear(q + Vector((0, 0.01, 0.022 if k == 1 else 0.0)), 0.03) for k, q in enumerate(nose)], 0.016, gold, sides=6))
        # Les cheveux tirés couvrent le haut du crâne, le chignon est posé dessus, un peu en arrière.
        hood = lambda a, v: HEAD.round(a, 2.02 - v * (0.15 + 0.03 * math.cos(a * 9)), 0.016)
        bun = [ball((0, -0.05, 2.07), (0.185, 0.175, 0.15), hair), patch(lambda u, v: hood(math.tau * u, v), hair, 72, 8)]
        for k in range(5):
            bun.append(tube([(0.187 * math.sin(a) * math.cos(k * 0.63), -0.05 + 0.177 * math.sin(a) * math.sin(k * 0.63), 2.07 + 0.152 * math.cos(a)) for a in [math.pi * i / 10 for i in range(-10, 11)]], 0.010, "d9cfc4", sides=5))
        needles = []
        for s in (-1, 1):
            # Piquées de travers dans le chignon : dressées, on dirait des antennes.
            a, b = Vector((-0.27 * s, 0.05, 2.00)), Vector((0.27 * s, 0.01, 2.20))
            needles += [tube([a, b], [0.006, 0.014], "c98f5a", sides=7), ball(b, (0.032, 0.032, 0.032), "e8743a" if s > 0 else "4f9486")]
        # Châle au crochet, fermé devant, épinglé d'une carotte.
        shawl = [neck(wool, 0.082, 1.05, 0.27)]
        # Coupé comme un poncho, bras écartés : devant et dos tombent sur la robe, les côtés couvrent les bras.
        soft = lambda a, b, x: (lambda k: k * k * (3 - 2 * k))(max(0.0, min(1.0, (x - a) / (b - a))))
        def cape(u, v):
            a = math.tau * u
            side, front = math.sin(a), math.cos(a)
            wave = 0.014 * math.cos(a * 11) * v
            deep = 0.29 + 0.06 * max(0.0, front) ** 3
            q = BELLY.round(a, 1.03 - deep * v, 0.075 + 0.055 * v)
            hang = Vector((q.x * 1.12, q.y * 1.12, q.z))
            # Au-dessus du bras : de l'encolure au coude, en retombant de part et d'autre.
            reach = 0.25 + 0.21 * v
            over = Vector((math.copysign(reach, side), front * (0.26 + 0.05 * v), 1.075 - 0.02 * v - 0.55 * abs(front) ** 1.6 * v))
            p = hang.lerp(over, soft(0.62, 0.95, abs(side)))
            return p + Vector((0, 0, wave))
        def drape(p):
            # La part du bras : pleine au-dessus de lui, nulle sur le ventre et le dos.
            away = math.hypot(p.y, (p.z - 0.94) * 0.9)
            arm = soft(0.10, 0.30, abs(p.x)) * (1 - soft(0.15, 0.30, away))
            fore = arm * soft(0.34, 0.50, abs(p.x)) * 0.6
            s = "L" if p.x > 0 else "R"
            return {"Os.007": 1 - arm, "Os.005." + s: arm - fore, "Os.006." + s: fore}
        shawl.append(patch(cape, wool, 88, 12))
        for v in (0.42, 0.98):
            shawl.append(tube([cape(i / 88, v) for i in range(89)], 0.016, "f2d9a8", sides=5))
        for i in range(40):
            shawl.append(ball(cape(i / 40, 1.0) + Vector((0, 0, -0.022)), (0.020, 0.020, 0.026), "f2d9a8", u=8, v=6))
        pin = Vector((0, 0.385, 0.985))
        shawl += [tube([pin + Vector((0, 0, 0.045)), pin, pin + Vector((0, 0.005, -0.085))], [0.038, 0.036, 0.005], "f08a35", sides=9)]
        for k in (-1, 0, 1):
            shawl.append(tube([pin + Vector((0, 0, 0.04)), pin + Vector((0.030 * k, 0, 0.10))], [0.013, 0.004], "6fae5a", sides=5))
        # Ses oreilles d'origine sont droites : les plier les cassait. Celles-ci sont faites pour pendre.
        bpy.data.objects.remove(bpy.data.objects["ears"])
        def sway(p):
            k = 0.35 * max(0.0, min(1.0, (abs(p.x) - 0.36) / 0.2))
            return {"Os": 1 - k, "Os.001." + ("L" if p.x > 0 else "R"): k}
        ears = [e for s in (-1, 1) for e in lop(s, "cfc3c0", "b3a5a6", "e8bdb8")]
        return {"ears": (sway, ears), "Tete_1chignon": ("Os", bun), "Tete_2aiguilles": ("Os", needles), "Tete_3lunettes": ("Os", glasses), "Chale": (drape, shawl)}
    dress("mamie_clapier", dressed, {"eyes": "shut", "blush": "eab0a8"}, inner="e8bdb8", gun=False, size=0.93, plump=1.12, stuff=stuff)


def papa():
    """Papa : le brun de Civet, le blanc de Pruneau, casquette et moustache."""
    def stuff():
        tweed, dark = "6f8a78", "4d6557"
        tilt = turn_x(0.16)
        at = Vector((0, 0.10, 1.93))
        cap = [ball(at + Vector((0, -0.02, 0.055)), (0.335, 0.335, 0.115), tweed, turn=tilt)]
        cap.append(ball(at + Vector((0, 0.29, -0.015)), (0.235, 0.145, 0.032), dark, turn=turn_x(-0.30)))
        cap.append(ball(at + Vector((0, -0.05, 0.165)), (0.034, 0.034, 0.022), dark))
        for k in range(4):
            a = math.pi * k / 4
            cap.append(tube([at + Vector((0, -0.02, 0.055)) + tilt @ Vector((0.338 * math.cos(a) * math.sin(q), 0.338 * math.sin(a) * math.sin(q), 0.118 * math.cos(q))) for q in [-1.45 + 2.9 * i / 12 for i in range(13)]], 0.007, dark, sides=5))
        must = []
        for s in (-1, 1):
            must.append(tube([HEAD.front(x * s, z, 0.035) for x, z in ((0.008, 1.335), (0.075, 1.350), (0.150, 1.325), (0.215, 1.300), (0.262, 1.330))], [0.028, 0.046, 0.042, 0.026, 0.006], "5e3826", sides=9))
        tie = [neck("fffdf6", 0.05), ball((0, 0.30, 1.0), (0.045, 0.035, 0.04), "3f5f9a")]
        tie.append(patch(lambda u, v: BELLY.front((u - 0.5) * (0.06 + 0.11 * math.sin(min(1.0, v * 1.12) * math.pi * 0.92)), 0.985 - 0.33 * v, 0.030), "4f78bf", 6, 10))
        return {"Tete_2casquette": ("Os", cap), "Tete_1moustache": ("Os", must), "Cravate": ("Os.007", tie)}
    dress("papa", coat("a9744c", "fbf3e4", socks=0.14, mitts=0.57, blaze="fbf3e4", tips="5e3826"), {"brows": [((38, 228), (68, 226))], "brow": "5e3826", "mouth": "hidden"}, inner="e2a992", gun=False, size=1.06, stuff=stuff)


def maman():
    """Maman : crème et moutarde, une tache gris-bleu, un nœud et des perles."""
    def stuff():
        beads = [ball((0.262 * math.sin(a), 0.255 * math.cos(a) + 0.02, 1.025 - 0.03 * math.cos(a)), (0.036, 0.036, 0.036), "fffaf0", u=12, v=8) for a in [math.tau * k / 20 for k in range(20)]]
        beads.append(ball((0, 0.30, 0.955), (0.042, 0.030, 0.050), "ff9fb0"))
        return {"Tete_noeud": ("Os", bow((0.33, 0.17, 1.985), "e5647a", "b8475f", 0.175, turn_z(-0.35) @ turn_y(0.45))), "Perles": ("Os.007", beads)}
    dress("maman", coat("fbe7b8", "fffdf6", socks=0.12, muzzle="fffdf6", tips="e6b23c", patches=[((-0.36, 0.36, 1.66), 0.25, "a9b6cf")]), {"lashes": True, "blush": "f3a9a4"},
          inner="f3b8b0", gun=False, size=1.0, ears=[(1, 0.86, 1.12, 0.7)], stuff=stuff)


def cannelle():
    """Cannelle, de Garenne-les-Neiges : elle n'est pas de la famille. Rousse, bonnet à pompon et écharpe de laine bleue."""
    def stuff():
        wool, snow = "3f7fb5", "fff6e4"
        # Le bonnet passe entre les oreilles ; un revers clair en fait le tour.
        hat = [ball((0, -0.01, 1.90), (0.40, 0.385, 0.27), wool, u=28, v=16)]
        rim = [Vector((0.415 * math.cos(a), -0.01 + 0.405 * math.sin(a), 1.885 - 0.03 * math.sin(a))) for a in [math.tau * i / 30 for i in range(31)]]
        hat.append(tube(rim, 0.052, snow, sides=9))
        for i in range(0, 30, 2):
            hat.append(ball(rim[i], (0.040, 0.040, 0.060), "e3d8c4", u=8, v=6))
        for k in range(9):
            a = math.tau * (k + 0.5) / 9
            hat.append(ball((0.345 * math.cos(a), -0.01 + 0.33 * math.sin(a), 2.03), (0.030, 0.030, 0.034), snow, u=8, v=6))
        hat.append(ball((0, -0.01, 2.22), (0.115, 0.115, 0.105), snow, u=14, v=10))
        for k in range(14):
            a, b = k * 2.4, math.acos(1 - 2 * (k + 0.5) / 14)
            hat.append(ball((0.10 * math.sin(b) * math.cos(a), -0.01 + 0.10 * math.sin(b) * math.sin(a), 2.22 + 0.09 * math.cos(b)), (0.045, 0.045, 0.045), snow, u=8, v=6))
        scarf = [neck(wool, 0.088)]
        line = curve((-0.13, 0.235, 1.03), (-0.20, 0.40, 0.90), (-0.19, 0.35, 0.68), 9)
        scarf.append(tube(line, [0.05, 0.066] + [0.072] * 7, wool, sides=10, squash=0.42))
        for i in (5, 7):
            scarf.append(tube([line[i], line[i] + (line[i + 1] - line[i]) * 0.6], 0.0755, snow, sides=10, squash=0.45))
        return {"Tete_bonnet": ("Os", hat), "Echarpe": ("Os.007", scarf)}
    dress("cannelle", coat("c9713a", "fff0d8", socks=0.17, mitts=0.57, muzzle="fff0d8", tips="6e3a24"), {"lashes": True, "freckles": [(74, 314), (88, 306), (90, 322)], "freckle": "a3522a"},
          inner="f2b49a", gun=False, size=0.85, stuff=stuff)


def papy():
    """Papy Râble, le voisin : poil de noisette fané, longue barbe et gros sourcils blancs, chapeau de paille, salopette de jardinier."""
    denim, seam, snow = "56749a", "e8c67a", "f7f2ea"
    fur = coat("b39b80", snow, muzzle=snow, tips="8a745e")
    def dressed(part, p):
        out = fur(part, p)
        x, y, z = p[:, 0], p[:, 1], p[:, 2]
        if part == "body":
            bib = (z < 0.70) | ((y > 0) & (np.abs(x) < 0.17) & (z < 0.92))
            out[bib] = rgb(denim)
            out[bib & (z > 0.665) & (z < 0.70)] = rgb(seam)
            out[(y > 0.1) & (np.abs(x) < 0.09) & (z > 0.74) & (z < 0.85)] = rgb("46618a")
        return out
    def stuff():
        straw, band = "e6c46e", "b5524a"
        at, tilt = Vector((0, 0.0, 1.95)), turn_x(0.10)
        # Le bord passe devant les oreilles, qui pendent dessous.
        brim = [patch(lambda u, v: at + tilt @ Vector(((0.30 + 0.34 * v) * math.cos(math.tau * u), (0.28 + 0.32 * v) * math.sin(math.tau * u), 0.035 * math.sin(math.tau * u * 5) * v - 0.05 * v)), straw, 60, 5)]
        brim.append(ball(at + Vector((0, 0, 0.05)), (0.33, 0.31, 0.24), straw, u=26, v=14))
        brim.append(tube([at + tilt @ Vector((0.337 * math.cos(a), 0.317 * math.sin(a), 0.055)) for a in [math.tau * i / 28 for i in range(29)]], 0.034, band, sides=8))
        for r, z in ((0.44, -0.012), (0.55, -0.030), (0.635, -0.048)):
            brim.append(tube([at + tilt @ Vector((r * math.cos(a), r * 0.945 * math.sin(a), z + 0.035 * math.sin(a * 5) * (r - 0.30) / 0.34)) for a in [math.tau * i / 60 for i in range(61)]], 0.011, "c99f49", sides=5))
        # La barbe : des mèches qui partent des joues et se rejoignent en pointe sur le ventre.
        beard = []
        for x, long, thick in ((-0.27, 0.20, 0.07), (-0.18, 0.33, 0.085), (-0.07, 0.43, 0.09), (0.07, 0.45, 0.09), (0.18, 0.34, 0.085), (0.27, 0.21, 0.07)):
            top = HEAD.front(x, 1.225 + 0.25 * abs(x), 0.0)
            tip = Vector((x * 0.45, top.y + 0.02, top.z - long))
            beard.append(lock((top, Vector((x * 0.95, top.y + 0.09, top.z - long * 0.45)), tip), [thick * 0.7, thick, thick * 0.95, thick * 0.6, 0.008], snow))
        for s in (-1, 1):
            beard.append(tube([HEAD.front(x * s, z, 0.035) for x, z in ((0.008, 1.335), (0.085, 1.345), (0.175, 1.310), (0.255, 1.255))], [0.030, 0.052, 0.042, 0.006], snow, sides=9))
        brows = []
        for s in (-1, 1):
            brows.append(tube([HEAD.front(x * s, z, 0.030) for x, z in ((0.075, 1.655), (0.155, 1.690), (0.245, 1.675), (0.310, 1.615))], [0.020, 0.042, 0.038, 0.006], snow, sides=9))
        straps = []
        for s in (-1, 1):
            straps.append(tube([clear(Vector((0.13 * s, y, z)), 0.016, "body", snug=True) for y, z in ((0.33, 0.90), (0.28, 0.98), (0.12, 1.05), (-0.12, 1.05), (-0.28, 0.92), (-0.33, 0.70))], 0.026, denim, sides=7))
            straps.append(ball(clear(Vector((0.13 * s, 0.33, 0.89)), 0.030, "body", snug=True), (0.030, 0.018, 0.030), seam, u=10, v=6))
        bpy.data.objects.remove(bpy.data.objects["ears"])
        def sway(p):
            k = 0.35 * max(0.0, min(1.0, (abs(p.x) - 0.36) / 0.2))
            return {"Os": 1 - k, "Os.001." + ("L" if p.x > 0 else "R"): k}
        ears = [e for s in (-1, 1) for e in lop(s, "b39b80", "8a745e", "ddb7a4")]
        return {"ears": (sway, ears), "Tete_3chapeau": ("Os", brim), "Tete_1barbe": ("Os", beard), "Tete_2sourcils": ("Os", brows), "Bretelles": ("Os.007", straps)}
    dress("papy", dressed, {"mouth": "hidden"}, inner="ddb7a4", gun=False, size=0.95, plump=1.06, stuff=stuff)


def romarin():
    """Romarin, le jeune voyageur du désert : poil de sable, bob sur la tête, un brin de romarin dedans, et l'appareil photo au cou."""
    def stuff():
        cloth, band, strap = "e9dcc0", "5f8f6a", "7a4a2e"
        at, tilt = Vector((0, 0.02, 1.93)), turn_x(0.06)
        # Le bob passe entre les oreilles, bord baissé.
        hat = [ball(at + Vector((0, 0, 0.03)), (0.335, 0.325, 0.205), cloth, u=26, v=14)]
        hat.append(patch(lambda u, v: at + tilt @ Vector(((0.325 + 0.15 * v) * math.cos(math.tau * u), (0.315 + 0.15 * v) * math.sin(math.tau * u), 0.0 - 0.085 * v)), cloth, 40, 4))
        hat.append(tube([at + tilt @ Vector((0.342 * math.cos(a), 0.332 * math.sin(a), 0.022)) for a in [math.tau * i / 28 for i in range(29)]], 0.034, band, sides=8))
        hat.append(tube([at + tilt @ Vector((0.475 * math.cos(a), 0.465 * math.sin(a), -0.086)) for a in [math.tau * i / 36 for i in range(37)]], 0.016, "cdbd98", sides=6))
        # Le brin de romarin, planté dans le ruban.
        stem = curve((0.24, 0.26, 1.95), (0.30, 0.30, 2.12), (0.40, 0.27, 2.26), 7)
        hat.append(tube(stem, 0.012, "5a6a3e", sides=6))
        for i, p in enumerate(stem[1:]):
            for s in (-1, 1):
                hat.append(ball(p + Vector((0.045 * s, 0.01, 0.025)), (0.045, 0.013, 0.016), "6f9a5c", turn=turn_y(-0.7 * s), u=8, v=6))
        hat.append(ball(stem[-1], (0.024, 0.024, 0.024), "a9a3e0", u=8, v=6))
        # Son appareil photo.
        box = clear(Vector((0, 0.40, 0.86)), 0.075, "body", snug=True)
        kit = [neck(strap, 0.022, 1.04, 0.262, 7)]
        for s in (-1, 1):
            kit.append(tube([clear(Vector((0.13 * s, 0.24, 1.035)), 0.02, "body"), clear(Vector((0.12 * s, 0.32, 0.96)), 0.03, "body"), box + Vector((0.10 * s, 0, 0.05))], 0.015, strap, sides=6))
        kit.append(ball(box, (0.135, 0.060, 0.090), "3b3f4a", u=18, v=10))
        kit.append(ball(box + Vector((0, 0.045, 0)), (0.062, 0.050, 0.062), "c9ced8", u=16, v=10))
        kit.append(ball(box + Vector((0, 0.083, 0)), (0.038, 0.022, 0.038), "4a8fc0", u=14, v=8))
        kit.append(ball(box + Vector((0.075, 0.02, 0.080)), (0.028, 0.022, 0.018), "e5534b", u=10, v=6))
        return {"Tete_bob": ("Os", hat), "Appareil": ("Os.007", kit)}
    dress("romarin", coat("d8bd8c", "fff6e0", socks=0.14, mitts=0.58, muzzle="fff6e0", tips="8a6a42"), {"mouth": "grin", "blush": "f0b49a"},
          inner="f0b8a0", gun=False, size=0.88, stuff=stuff)


def gibelotte():
    """Gibelotte, l'amie de Papa et Maman, qu'on ne voit qu'en photo : gris-bleu, une marguerite à l'oreille, et son écharpe rouge."""
    def stuff():
        wool, cream = "c8372e", "f6ecd8"
        scarf = [neck(wool, 0.092)]
        line = curve((0.12, 0.235, 1.03), (0.20, 0.42, 0.88), (0.19, 0.37, 0.58), 11)
        scarf.append(tube(line, [0.05, 0.068] + [0.076] * 9, wool, sides=10, squash=0.42))
        for i in (3, 5, 7, 9):
            scarf.append(tube([line[i], line[i] + (line[i + 1] - line[i]) * 0.62], 0.0795, cream, sides=10, squash=0.45))
        return {"Tete_fleur": ("Os", daisy((-0.27, 0.27, 1.90), (-0.35, 0.9, 0.45), "fffdf6", "ffc640", 0.135)), "Echarpe": ("Os.007", scarf)}
    dress("gibelotte", coat("93a0b6", "f1f3f7", socks=0.15, mitts=0.57, muzzle="f1f3f7", tips="66738c"), {"lashes": True, "mouth": "grin", "blush": "f0a0ae"},
          inner="f0a0ae", gun=False, size=0.96, stuff=stuff)


FAMILY = {"gibelotte": gibelotte, "romarin": romarin, "papy": papy, "pruneau": pruneau, "civet": civet, "terrine": terrine, "moutarde": moutarde, "mamie": mamie, "papa": papa, "maman": maman, "cannelle": cannelle}
if __name__ == "__main__":
    asked = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for who in asked or FAMILY:
        FAMILY[who]()
