"""Peint le portrait du Don, de dos, accroché dans le casino. Ses modèles (don_magouille, lapinodex) sont
photographiés par Cycles, avec de vraies matières, puis repassés à la brosse, au vernis et aux craquelures.
Après tools/magouille.py et tools/carnets.py. À relancer depuis godot/ si un modèle change :
blender --background --python tools/portrait.py"""
import bpy, math, os, sys
import numpy as np
from mathutils import Vector, Matrix, Euler
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from scarabee import reset, tube, ball, patch, group, export, OUT
from magouille import slab

W, H = 720, 960            # la photo ; le tableau en garde la moitié
RAW = os.path.join(bpy.app.tempdir, "portrait_brut.png")
ART = os.path.join(OUT, "portrait_don.png")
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
    cam = bpy.data.objects.new("oeil", eye)
    cam.location = Vector((0.25, -5.6, 1.55)) * k
    cam.rotation_euler = (Vector((0.05, 0, 1.24)) * k - cam.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(cam)
    sc = bpy.context.scene
    sc.camera = cam
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 40
    sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = W, H
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.exposure = 0.55
    sc.render.filepath = RAW
    bpy.ops.render.render(write_still=True)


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


def paint_over():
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
    c *= np.clip(1.22 - 0.85 * edge ** 2.2, 0.28, 1.2)[..., None]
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
    out = bpy.data.images.new("portrait_don", W // 2, H // 2)
    out.pixels = np.dstack([c, np.ones(c.shape[:2])])[::-1].astype("f4").ravel()
    out.filepath_raw = ART
    out.file_format = "PNG"
    out.save()


def frame():
    """Le cadre : moulure dorée à trois rangs, écoinçons en coquille, plaque de laiton."""
    reset()
    DARK, GOLD, PALE = "8a5a1d", "d99a2b", "ffd873"
    w, h = 0.75, 1.0        # demi-côtés de la toile, en unités de 1,33 m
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
    # Un poisson en fronton, l'enseigne de la maison.
    crest = Vector((0, 0.10, h + 0.26))
    parts.append(ball(crest, (0.22, 0.06, 0.105), GOLD))
    parts.append(tube([crest + Vector((-0.17, 0, 0)), crest + Vector((-0.36, 0, 0.11))], [0.03, 0.055], PALE, sides=6))
    parts.append(tube([crest + Vector((-0.17, 0, 0)), crest + Vector((-0.36, 0, -0.09))], [0.03, 0.055], PALE, sides=6))
    parts.append(ball(crest + Vector((0.11, 0.055, 0.025)), (0.022, 0.012, 0.022), "1a1520"))
    parts.append(slab((0.78, 0.05, 0.17), (0, 0.10, -h - 0.20), PALE, 0.02))
    group("Cadre", parts)
    export("portrait_don.glb")


BOOK_TURN = math.pi
if __name__ == "__main__":
    shoot()
    paint_over()
    frame()
