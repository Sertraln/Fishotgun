"""Peint les deux tableaux du jeu : le Don, de dos, dans le casino, et la famille Clapier au-dessus de la cheminée.
Les modèles sont photographiés par Cycles, avec de vraies matières, puis repassés à la brosse, au vernis et aux craquelures.
Après tools/magouille.py, tools/carnets.py et tools/famille.py. À relancer depuis godot/ si un modèle change :
blender --background --python tools/portrait.py [-- don] [-- famille]
« don » : son bras gauche est en trois morceaux depuis scripts/limb.gd, sa pose de dos est à refaire avant de le repeindre."""
import bpy, math, os, sys
import numpy as np
from mathutils import Vector, Matrix, Euler
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from scarabee import reset, tube, ball, patch, group, export, OUT
from magouille import slab

W, H = 720, 960            # la photo ; le tableau en garde la moitié
FAMILY = (880, 770)
RAW = os.path.join(bpy.app.tempdir, "portrait_brut.png")
hexa = lambda c: [((int(c[i:i + 2], 16) / 255 + 0.055) / 1.055) ** 2.4 for i in (0, 2, 4)] + [1]


def matter(name, color, rough=0.6, metal=0.0, sheen=0.0, glow=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    s = m.node_tree.nodes["Principled BSDF"]
    s.inputs["Base Color"].default_value = hexa(color)
    s.inputs["Roughness"].default_value = rough
    s.inputs["Metallic"].default_value = metal
    s.inputs["Sheen Weight"].default_value = sheen
    if glow:
        s.inputs["Emission Color"].default_value = hexa(color)
        s.inputs["Emission Strength"].default_value = glow
    return m


def grain(m, scale, deep):
    """Du relief : laine, écailles, plâtre."""
    t = m.node_tree
    n, b = t.nodes.new("ShaderNodeTexNoise"), t.nodes.new("ShaderNodeBump")
    n.inputs["Scale"].default_value = scale
    n.inputs["Detail"].default_value = 6
    b.inputs["Strength"].default_value = deep
    b.inputs["Distance"].default_value = 0.02
    t.links.new(n.outputs["Fac"], b.inputs["Height"])
    t.links.new(b.outputs["Normal"], t.nodes["Principled BSDF"].inputs["Normal"])


def bring(name):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, name + ".glb"))
    return {o.name.split(".")[0]: o for o in set(bpy.data.objects) - before}


def dress(objects):
    """Les aplats du jeu deviennent velours, soie, or et écaille."""
    for o in objects:
        if o.type != "MESH":
            continue
        for m in o.data.materials:
            s = m.node_tree.nodes.get("Principled BSDF")
            if not s or s.inputs["Base Color"].is_linked:
                continue
            r, g, b = list(s.inputs["Base Color"].default_value)[:3]
            if r > 0.6 and 0.35 < g < 0.75 and b < 0.2:
                s.inputs["Metallic"].default_value, s.inputs["Roughness"].default_value = 1.0, 0.24
            elif b > r > g:
                s.inputs["Roughness"].default_value, s.inputs["Sheen Weight"].default_value = 0.85, 0.9
                s.inputs["Base Color"].default_value = (r * 0.95, g * 0.62, b * 1.15, 1)
                grain(m, 60, 0.25)
            elif g > r > b:
                s.inputs["Roughness"].default_value = 0.30
                s.inputs["Base Color"].default_value = (r * 0.62, g * 0.62, b * 0.6, 1)
                grain(m, 38, 0.5)
            else:
                s.inputs["Roughness"].default_value = 0.65
                grain(m, 90, 0.3)


def night():
    """La vue par la fenêtre : la lune, le volcan, le lac qui la répète."""
    w, h = 512, 768
    y, x = np.mgrid[0:h, 0:w].astype(float)
    x, y = x / w, y / h
    sky = np.array([0.020, 0.030, 0.080])[None, None] + (y[..., None] ** 1.6) * np.array([0.09, 0.10, 0.20])
    mx, my = 0.62, 0.26
    d = np.hypot((x - mx), (y - my) * h / w)
    sky += np.exp(-d * 6)[..., None] * np.array([0.28, 0.30, 0.34])
    sky[d < 0.085] = np.array([1.5, 1.42, 1.15])
    ridge = 0.56 - 0.20 * np.exp(-((x - 0.24) / 0.13) ** 2) - 0.03 * np.sin(x * 17) * np.sin(x * 7 + 1)
    ridge = np.where((np.abs(x - 0.24) < 0.035) & (ridge < 0.385), 0.385, ridge)
    sky[y > ridge] = np.array([0.018, 0.022, 0.050])
    water = y > 0.60
    sky[water] = (np.array([0.020, 0.032, 0.075]) + 0.05 * (y - 0.6)[..., None])[water]
    path = np.exp(-((x - mx) / (0.02 + 0.12 * (y - 0.58))) ** 2) * (0.55 + 0.45 * np.sin(y * 420 + 3 * np.sin(x * 40)))
    sky[water] += (path[..., None] * np.array([0.75, 0.70, 0.55]))[water]
    im = bpy.data.images.new("nuit", w, h, float_buffer=True)
    im.pixels = np.dstack([sky, np.ones((h, w))])[::-1].astype("f4").ravel()
    return im


def quad(name, corners, mat):
    me = bpy.data.meshes.new(name)
    me.from_pydata(corners, [], [(0, 1, 2, 3)])
    uv = me.uv_layers.new()
    for i, c in enumerate(((0, 0), (1, 0), (1, 1), (0, 1))):
        uv.data[i].uv = c
    me.materials.append(mat)
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    return o


def lamp(at, to, power, color, size):
    l = bpy.data.lights.new("l", "AREA")
    l.energy, l.color, l.size = power, hexa(color)[:3], size
    o = bpy.data.objects.new("l", l)
    o.location = at
    o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(o)


def shoot():
    reset()
    don = bring("don_magouille")
    dress(don.values())
    top = max((o.matrix_world @ Vector(c)).z for o in don.values() if o.type == "MESH" for c in o.bound_box)
    k = top / 2.28
    # La tête à peine tournée : un bout de mâchoire, jamais les yeux.
    don["Tete"].rotation_mode = "XYZ"
    don["Tete"].rotation_euler = (0, 0, -0.42)
    # Le bras gauche passe derrière le dos, le petit carnet noir dans la patte.
    arm = don["BrasG"]
    arm.matrix_world = Matrix.Translation(arm.location) @ Matrix.Rotation(0.62, 4, "Z") @ Matrix.Diagonal((1.22, -1.22, 1.22, 1))
    book = bring("lapinodex")
    for m in {m for o in book.values() if o.type == "MESH" for m in o.data.materials}:
        m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.45
    root = bpy.data.objects.new("carnet", None)
    bpy.context.collection.objects.link(root)
    for o in book.values():
        if o.parent is None:
            o.parent = root
    root.matrix_world = Matrix.Translation(Vector((-0.16, -0.66, 0.74)) * k) @ Euler((0.12, -0.22, 0.10)).to_matrix().to_4x4() @ Matrix.Rotation(BOOK_TURN, 4, "Z") @ Matrix.Scale(0.36 * k, 4)

    view = matter("vue", "ffffff")
    t = view.node_tree
    pic = t.nodes.new("ShaderNodeTexImage")
    pic.image = night()
    emit = t.nodes.new("ShaderNodeEmission")
    emit.inputs["Strength"].default_value = 1.15
    t.links.new(pic.outputs["Color"], emit.inputs["Color"])
    t.links.new(emit.outputs["Emission"], t.nodes["Material Output"].inputs["Surface"])
    far = 2.6 * k
    quad("vue", [(-1.25 * k, far, 0.55 * k), (1.25 * k, far, 0.55 * k), (1.25 * k, far, 3.9 * k), (-1.25 * k, far, 3.9 * k)], view)
    wood = matter("bois", "3a2016", 0.35)
    grain(wood, 14, 0.3)
    wall = matter("mur", "2c1a26", 0.9)
    grain(wall, 6, 0.5)
    velvet = matter("rideau", "5c1f78", 0.9, sheen=0.6)
    gold = matter("or", "c98f2e", 0.28, 1.0)
    def box(size, at, mat):
        o = slab([s * k for s in size], [a * k for a in at], "ffffff")
        o.data.materials[0] = mat
    for s in (-1, 1):
        box((2.2, 0.2, 4.6), (2.36 * s, 2.55, 2.3), wall)
        box((0.10, 0.14, 3.4), (1.25 * s, 2.45, 2.2), wood)
    box((2.6, 0.2, 0.55), (0, 2.55, 0.27), wall)
    box((2.7, 0.30, 0.09), (0, 2.42, 0.56), wood)
    for z in (1.75, 2.85):
        box((2.5, 0.05, 0.05), (0, 2.5, z), wood)
    box((0.05, 0.05, 3.4), (0, 2.5, 2.2), wood)
    for s in (-1, 1):
        def drape(u, v):
            z = 4.0 * (1 - v)
            wide = 0.50 + 0.42 * abs(v - 0.62) ** 1.1
            x = 1.62 - wide * (u - 0.25) * 1.45
            return Vector((x * s, 2.10 + 0.075 * math.sin(u * 44 + 2 * v) + 0.03 * math.sin(u * 19), z)) * k
        o = patch(drape, "ffffff", 120, 30)
        o.data.materials[0] = velvet
        o = tube([Vector((s * (1.62 - 0.36 + 0.40 * (i / 10 * 2 - 1)), 1.98 - 0.05 * math.sin(i / 10 * math.pi), 1.52 + 0.10 * (i / 10 * 2 - 1) ** 2)) * k for i in range(11)], 0.045 * k, "ffffff")
        o.data.materials[0] = gold
    # Parquet en damier, et la pénombre du bureau.
    for i in range(-4, 5):
        for j in range(-5, 6):
            box((0.62, 0.62, 0.04), (i * 0.62, j * 0.62, -0.02), wood if (i + j) % 2 else wall)

    lamp((-2.6 * k, -1.5 * k, 2.9 * k), (0, 0, 1.2 * k), 150 * k * k, "ffb765", 0.9 * k)
    lamp((2.0 * k, 1.7 * k, 2.7 * k), (0, 0, 1.4 * k), 120 * k * k, "9fc0ff", 0.8 * k)
    lamp((0.8 * k, -3.6 * k, 1.8 * k), (0, 0, 0.9 * k), 16 * k * k, "ff9a5c", 2.5 * k)
    world = bpy.data.worlds.new("w")
    bpy.context.scene.world = world
    world.color = (0.004, 0.004, 0.008)
    eye = bpy.data.cameras.new("oeil")
    eye.lens = 62
    develop(eye, Vector((0.25, -5.6, 1.55)) * k, Vector((0.05, 0, 1.24)) * k, W, H)


def develop(eye, at, to, w, h):
    cam = bpy.data.objects.new("oeil", eye)
    cam.location = at
    cam.rotation_euler = (Vector(to) - cam.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(cam)
    sc = bpy.context.scene
    sc.camera = cam
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 40
    sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = w, h
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.exposure = 0.55
    sc.render.filepath = RAW
    bpy.ops.render.render(write_still=True)


# --- La famille --------------------------------------------------------------------

def spring():
    """Par le hublot : le pré, un pommier en fleur, le premier matin du terrier."""
    n = 512
    y, x = np.mgrid[0:n, 0:n].astype(float) / n
    sky = np.array([0.36, 0.62, 0.86])[None, None] * (1 - y[..., None]) + np.array([0.98, 0.86, 0.62])[None, None] * y[..., None]
    d = np.hypot(x - 0.70, y - 0.30)
    sky += np.exp(-d * 7)[..., None] * np.array([0.5, 0.42, 0.2])
    sky[d < 0.07] = np.array([1.6, 1.45, 1.0])
    for edge, col in ((0.60 - 0.05 * np.sin(x * 7 + 1), (0.20, 0.42, 0.24)), (0.72 + 0.05 * np.sin(x * 5), (0.30, 0.55, 0.18))):
        sky[y > edge] = np.array(col)
    rng = np.random.default_rng(3)
    sky[(np.abs(x - 0.27 + 0.03 * np.sin(y * 9)) < 0.022) & (y > 0.40) & (y < 0.76)] = np.array([0.18, 0.10, 0.07])
    for _ in range(150):
        a, r = rng.random() * math.tau, 0.19 * rng.random() ** 0.5
        spot = np.hypot(x - 0.27 - r * math.cos(a) * 1.2, y - 0.36 - r * math.sin(a)) < 0.030
        sky[spot] = np.array([1.0, 0.70, 0.76]) * (0.72 + 0.4 * rng.random())
    im = bpy.data.images.new("printemps", n, n, float_buffer=True)
    im.pixels = np.dstack([sky, np.ones((n, n))])[::-1].astype("f4").ravel()
    return im


def rabbit(name, at, size, turn=0.0, nod=0.0):
    """Un lapin du jeu, en vraie fourrure ; ses gros pixels sont fondus."""
    made = bring(name)
    for extra in ("Icosphere", "Shotgun", "Flotteur"):
        if extra in made:
            bpy.data.objects.remove(made.pop(extra))
    rig = next(o for o in made.values() if o.type == "ARMATURE")
    # Au repos, les bras le long du corps.
    rig.animation_data.action = next(a for a in bpy.data.actions if a.name.split(".")[0] == "reste")
    for track in list(rig.animation_data.nla_tracks):
        rig.animation_data.nla_tracks.remove(track)
    for o in rig.children:
        for m in o.data.materials:
            for n in m.node_tree.nodes:
                if n.type == "TEX_IMAGE":
                    n.interpolation = "Cubic"
            s = m.node_tree.nodes.get("Principled BSDF")
            s.inputs["Roughness"].default_value, s.inputs["Sheen Weight"].default_value = 0.75, 0.5
            grain(m, 70, 0.35)
    root = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(root)
    rig.parent = root
    root.matrix_world = Matrix.Translation(at) @ Euler((nod, 0, turn)).to_matrix().to_4x4() @ Matrix.Scale(size, 4)


def family():
    reset()
    w, h = FAMILY
    # On les regarde de face : la droite de l'image est vers -X.
    rabbit("papa", (0.60, 0, 0.02), 1.0, 0.16)
    rabbit("maman", (-0.60, 0.05, 0), 0.97, -0.18)
    for i, (who, lean) in enumerate((("pruneau", 0.20), ("civet", 0.05), ("terrine", -0.06), ("moutarde", -0.22))):
        rabbit(who, (0.69 - 0.46 * i, 0.98 + (0.05 if i in (1, 2) else 0), 0.09 + (0.05 if i in (1, 2) else 0)), 0.42, lean, -0.05)
    earth = matter("terre", "4a2c20", 0.95)
    grain(earth, 7, 0.9)
    wood, gold = matter("bois", "4a2817", 0.4), matter("or", "c98f2e", 0.28, 1.0)
    grain(wood, 14, 0.4)
    quad("mur", [(3, -1.5, -0.5), (-3, -1.5, -0.5), (-3, -1.5, 4), (3, -1.5, 4)], earth)
    view = matter("vue", "ffffff")
    t = view.node_tree
    pic, emit = t.nodes.new("ShaderNodeTexImage"), t.nodes.new("ShaderNodeEmission")
    pic.image = spring()
    emit.inputs["Strength"].default_value = 1.0
    t.links.new(pic.outputs["Color"], emit.inputs["Color"])
    t.links.new(emit.outputs["Emission"], t.nodes["Material Output"].inputs["Surface"])
    c, r = Vector((0.0, -1.44, 2.20)), 0.80
    quad("vue", [c + Vector((sx * r, 0, sz * r)) for sx, sz in ((1, -1), (-1, -1), (-1, 1), (1, 1))], view)
    def turned(line, thick, mat, sides=10):
        o = tube(line, thick, "ffffff", sides=sides)
        o.data.materials[0] = mat
    # Un gros cadre rond de bois qui mange les coins du carré, et ses croisillons.
    for rad, thick, y in ((r + 0.16, 0.24, -1.40), (r - 0.02, 0.055, -1.30)):
        turned([c + Vector((math.cos(a) * rad, y - c.y, math.sin(a) * rad)) for a in [math.tau * i / 48 for i in range(49)]], thick, wood)
    turned([c + Vector((0, 0.05, -r)), c + Vector((0, 0.05, r))], 0.028, wood)
    turned([c + Vector((-r, 0.05, 0)), c + Vector((r, 0.05, 0))], 0.028, wood)
    # Des racines aux murs, une étagère à bougie de chaque côté.
    rng = np.random.default_rng(4)
    for s in (-1, 1):
        turned([(s * 1.05, -1.42, 3.4), (s * 1.28, -1.36, 2.7), (s * 1.20, -1.40, 2.0), (s * 1.48, -1.36, 1.2), (s * 1.40, -1.42, 0.2)], [0.16, 0.13, 0.11, 0.10, 0.12], wood)
        turned([(s * 1.24, -1.38, 2.4), (s * 1.62, -1.34, 2.55), (s * 1.95, -1.40, 2.95)], [0.09, 0.06, 0.03], wood)
    # Le panier : un tressage serré, une anse, un linge clair.
    straw, straw2, linen = matter("osier", "b9793f", 0.6), matter("osier2", "8a5226", 0.6), matter("linge", "f4e4c4", 0.9, sheen=0.4)
    for j in range(8):
        z = 0.10 + j * 0.055
        line = []
        for i in range(97):
            a = math.tau * i / 96
            wave = 0.018 * math.sin(a * 24 + j * math.pi)
            line.append((math.cos(a) * (0.92 + 0.012 * j + wave), 1.02 + math.sin(a) * (0.36 + 0.008 * j + wave), z))
        turned(line, 0.040, straw if j % 2 else straw2, 7)
    turned([(math.cos(a) * 1.04, 1.02 + math.sin(a) * 0.44, 0.565 + 0.015 * math.sin(a * 9)) for a in [math.tau * i / 60 for i in range(61)]], 0.050, linen, 8)
    table = matter("table", "3a2016", 0.35)
    grain(table, 14, 0.3)
    o = slab((5, 1.6, 0.1), (0, 1.0, -0.08), "ffffff")
    o.data.materials[0] = table
    lamp((2.8, 2.6, 2.7), (0, 0, 1.4), 118, "ffb468", 0.8)
    lamp((-2.6, 2.4, 1.6), (0, 0, 1.3), 13, "c9d4ff", 2.0)
    lamp((0, -1.2, 3.0), (0, 0.2, 1.6), 75, "ffe9b8", 0.9)
    sky = bpy.data.worlds.new("w")
    bpy.context.scene.world = sky
    sky.color = (0.012, 0.009, 0.008)
    eye = bpy.data.cameras.new("oeil")
    eye.lens = 66
    develop(eye, Vector((0, 6.4, 1.72)), (0, 0, 1.55), w, h)


def brush(c, r):
    """Filtre de Kuwahara : chaque point prend la couleur du voisinage le plus uni, comme un coup de brosse."""
    pad = np.pad(c, ((r, r), (r, r), (0, 0)), "edge")
    lum = pad @ np.array([0.3, 0.59, 0.11])
    def mean(a):
        s = np.pad(a.cumsum(0).cumsum(1), ((1, 0), (1, 0)) + ((0, 0),) * (a.ndim - 2))
        n = r + 1
        return (s[n:, n:] - s[:-n, n:] - s[n:, :-n] + s[:-n, :-n]) / n ** 2
    m, v = mean(pad), mean(lum ** 2) - mean(lum) ** 2
    h, w = c.shape[:2]
    best, out = np.full((h, w), np.inf), np.zeros_like(c)
    for dy in (0, r):
        for dx in (0, r):
            vv, mm = v[dy:dy + h, dx:dx + w], m[dy:dy + h, dx:dx + w]
            k = vv < best
            best[k], out[k] = vv[k], mm[k]
    return out


def paint_over(name, W, H, dim=0.85):
    """« dim » : ce que l'ombre mange des bords."""
    im = bpy.data.images.load(RAW)
    c = np.array(im.pixels[:]).reshape(H, W, 4)[::-1, :, :3]
    rng = np.random.default_rng(5)
    for r in (5, 3):
        c = brush(c, r)
    # Des touches épaisses accrochent la lumière.
    lum = c.mean(2)
    c = c * (1 + 1.3 * (lum - np.roll(lum, (2, 2), (0, 1))))[..., None]
    y, x = np.mgrid[0:H, 0:W].astype(float)
    # Vernis jauni, bords mangés par l'ombre.
    c = c * np.array([1.04, 0.97, 0.90]) + np.array([0.022, 0.014, 0.010])
    edge = np.hypot((x / W - 0.5) * 1.5, (y / H - 0.47) * 1.45)
    c *= np.clip(1.22 - dim * edge ** 2.2, 0.28, 1.2)[..., None]
    # Craquelures : les frontières entre des centres semés au hasard.
    seeds = rng.random((420, 2)) * [W, H]
    wx = x + 7 * np.sin(y / 23) + 5 * np.sin(x / 11 + y / 31)
    wy = y + 7 * np.sin(x / 19) + 5 * np.sin(y / 13 - x / 27)
    first, second = np.full((H, W), 1e9), np.full((H, W), 1e9)
    for sx, sy in seeds:
        d = np.hypot(wx - sx, wy - sy)
        second = np.where(d < first, first, np.minimum(second, d))
        first = np.minimum(first, d)
    crack = np.clip(1.4 - (second - first), 0, 1) * (0.25 + 0.75 * np.clip(edge * 1.3 - 0.15, 0, 1))
    c *= (1 - 0.24 * crack)[..., None]
    # La toile, dessous.
    c *= (1 + 0.035 * np.sin(x * math.pi / 2) * np.sin(y * math.pi / 2))[..., None]
    c = np.clip(c[0::2, 0::2] + c[1::2, 0::2] + c[0::2, 1::2] + c[1::2, 1::2], 0, 4) / 4
    out = bpy.data.images.new(name, W // 2, H // 2)
    out.pixels = np.dstack([c, np.ones(c.shape[:2])])[::-1].astype("f4").ravel()
    out.filepath_raw = os.path.join(OUT, name + ".png")
    out.file_format = "PNG"
    out.save()


def frame(name, w, h, carrot=False):
    """Le cadre : moulure dorée à trois rangs, écoinçons en coquille, plaque de laiton. w, h : demi-côtés de la toile, en unités de 1,33 m."""
    reset()
    DARK, GOLD, PALE = "8a5a1d", "d99a2b", "ffd873"
    parts = [slab((2 * w + 0.30, 0.10, 2 * h + 0.30), (0, -0.02, 0), DARK, 0.02)]
    for out, r, y, color in ((0.17, 0.055, 0.05, GOLD), (0.10, 0.040, 0.075, PALE), (0.035, 0.026, 0.06, GOLD)):
        a, b = w + out, h + out
        for p, q in (((-a, b), (a, b)), ((a, b), (a, -b)), ((a, -b), (-a, -b)), ((-a, -b), (-a, b))):
            parts.append(tube([(p[0], y, p[1]), (q[0], y, q[1])], r, color, sides=8))
    for sx in (-1, 1):
        for sz in (-1, 1):
            at = Vector((sx * (w + 0.10), 0.09, sz * (h + 0.10)))
            for i in range(7):
                a = math.atan2(sz, sx) + (i - 3) * 0.36
                parts.append(tube([at, at + Vector((math.cos(a) * 0.24, 0.02, math.sin(a) * 0.24))], [0.030, 0.052], PALE if i % 2 else GOLD, sides=8))
            parts.append(ball(at + Vector((0, 0.045, 0)), (0.070, 0.045, 0.070), PALE))
    # Un poisson en fronton, l'enseigne de la maison ; chez les Clapier, une carotte.
    crest = Vector((0, 0.10, h + 0.26))
    if carrot:
        parts.append(tube([crest + Vector((x, 0, 0)) for x in (-0.30, -0.16, 0.02, 0.16, 0.20)], [0.012, 0.055, 0.088, 0.075, 0.02], GOLD, sides=12))
        for k in (-1, 0, 1):
            parts.append(tube([crest + Vector((0.17, 0, 0)), crest + Vector((0.28, 0, 0.05 * k)), crest + Vector((0.40, 0, 0.13 * k))], [0.018, 0.034, 0.006], PALE, sides=6))
        parts.append(slab((0.78, 0.05, 0.17), (0, 0.10, -h - 0.20), PALE, 0.02))
        group("Cadre", parts)
        export(name)
        return
    parts.append(ball(crest, (0.22, 0.06, 0.105), GOLD))
    parts.append(tube([crest + Vector((-0.17, 0, 0)), crest + Vector((-0.36, 0, 0.11))], [0.03, 0.055], PALE, sides=6))
    parts.append(tube([crest + Vector((-0.17, 0, 0)), crest + Vector((-0.36, 0, -0.09))], [0.03, 0.055], PALE, sides=6))
    parts.append(ball(crest + Vector((0.11, 0.055, 0.025)), (0.022, 0.012, 0.022), "1a1520"))
    parts.append(slab((0.78, 0.05, 0.17), (0, 0.10, -h - 0.20), PALE, 0.02))
    group("Cadre", parts)
    export(name)


BOOK_TURN = math.pi
if __name__ == "__main__":
    asked = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["don", "famille"]
    if "don" in asked:
        shoot()
        paint_over("portrait_don", W, H)
        frame("portrait_don.glb", 0.75, 1.0)
    if "famille" in asked:
        family()
        paint_over("portrait_famille", *FAMILY, 0.6)
        frame("portrait_famille.glb", 0.80, 0.70, True)
