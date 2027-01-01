"""Sculpte Scarabourg, le village des scarabées au pied du volcan, en matières peintes (batir.py). Chaque bâtiment est une
bête : le dos fait le toit, la tête fait l'auvent, ses yeux sont des fenêtres. La forge est le portrait de Scarabraise, la
maison de Scarabosse une vieille carapace qui tombe en ruines, la porte de la zone le dos de la clé scarabée.
Et le haut pays : le nid, l'œuf et le petit du phénix, les vasques du Bain-Marie, le nuage de la Théière.
À relancer depuis godot/ si un modèle change :
blender --background --python tools/scarabourg.py [-- maisons cabane forge arche lampe brasier porte muraille phenix bain nuage]
L'avant de chaque bâtiment regarde vers +Y ici, donc vers -Z dans Godot ; un mètre vaut un mètre."""
import math, os, random, sys
from mathutils import Vector, Matrix, noise

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from batir import *
from scarabee import ball, tube, lathe, patch, curve, export, reset, obj, rot
from visage import visage


# --- Les matières des scarabées ----------------------------------------------------------------

LAVA, HOT, NIGHT = "ff7a2a", "ffd257", "1a1520"
BASALT = ("5a505b", "40383f", "6e6370")
OR, OR2, OR3 = "f2b83c", "b8792a", "ffe08a"
BOIS, BOIS2, BOIS3 = "9a6440", "6b412c", "b87c4e"


def basalte(name="basalte", w=48, h=96, seed=2):
    """La pierre du volcan : gris violet, des éclats francs, un bord éclairé, deux longues fentes."""
    a = pierre(name, *BASALT, w, h, seed, 0.8)
    a.put(a.x < 2, BASALT[2])
    dice = random.Random(seed)
    for i in range(3):
        x, y, l = dice.randrange(6, w - 6), dice.randrange(h), dice.randint(h // 5, h // 2)
        a.put((a.y >= y) & (a.y < y + l) & (np.abs(a.x - x - np.round(1.6 * np.sin((a.y - y) * 0.35))) < 1), "2e2730")
    return a


def appareil(name, w, h, tones, joint, row=9, seed=1, wide=(11, 19)):
    """Un mur de pierres : des rangs décalés, chaque pierre a sa teinte, une arête claire en haut."""
    a = zone(name, w, h, joint)
    dice = random.Random(seed)
    y = 0
    while y < h:
        x = -dice.randint(0, wide[0])
        while x < w:
            long = dice.randint(*wide)
            tone = dice.choice(tones)
            stone = a.box(x + 1, y + 1, long - 1, row - 1)
            a.put(stone, tone)
            a.put(stone & (a.y == y + 1), mix(tone, "ffffff", 0.18))
            a.put(stone & (a.y == y + row - 1), mix(tone, "1a1520", 0.25))
            x += long
        y += row
    return a


def fissures(a, starts, seed=1, core=True, step=5, n=9, spread=0.9):
    """Des fentes de lave en ligne brisée. starts : (x, y, direction en radians)."""
    dice = random.Random(seed)
    lines = []
    for x, y, way in starts:
        pts = [(x, y)]
        for i in range(n):
            turn = way + spread * (1 if i % 2 else -1) * dice.uniform(0.5, 1.0)
            x, y = x + step * math.cos(turn), y + step * math.sin(turn)
            pts.append((x, y))
        lines.append(pts)
    for size, tone in ((1.7, LAVA), (0.75, HOT)):
        for pts in lines:
            for i, (p, q) in enumerate(zip(pts, pts[1:])):
                thin = 1 - 0.55 * i / n
                dx, dy = q[0] - p[0], q[1] - p[1]
                t = np.clip(((a.x + 0.5 - p[0]) * dx + (a.y + 0.5 - p[1]) * dy) / max(1e-6, dx * dx + dy * dy), 0, 1)
                a.put(np.hypot(a.x + 0.5 - p[0] - t * dx, a.y + 0.5 - p[1] - t * dy) < size * thin, tone)


def elytre(name, base, dark, light, rim, motif, w=176, h=80):
    """La moitié d'une carapace, de l'arrière (à gauche) à l'avant ; en haut la couture, en bas le bord."""
    a = zone(name, w, h, base)
    v = a.y / h
    if motif == "pois":
        for x, y, r in ((0.17, 0.52, 7), (0.33, 0.24, 10), (0.44, 0.66, 9), (0.60, 0.28, 10), (0.74, 0.60, 9), (0.86, 0.26, 7)):
            a.put(((a.x - x * w) / 1.0) ** 2 + ((a.y - y * h) / 0.92) ** 2 < r * r, dark)
    elif motif == "rayures":
        for y in (0.14, 0.32, 0.50, 0.68):
            a.put(np.abs(v - y) < 0.042, dark)
    elif motif == "sillons":
        for i in range(6):
            a.put(np.abs(v - 0.10 - 0.145 * i) < 0.012, dark)
            a.put(np.abs(v - 0.135 - 0.145 * i) < 0.011, mix(base, light, 0.45))
    if motif != "rayures":
        # Un seul reflet, franc, en deux morceaux.
        a.put((np.abs(v - 0.16) < 0.045) & (a.x > w * 0.42) & (a.x < w * 0.66), light)
        a.put((np.abs(v - 0.16) < 0.045) & (a.x > w * 0.69) & (a.x < w * 0.73), light)
    a.put(v < 0.03, dark)
    a.put(v > 0.86, rim)
    a.put((v > 0.86) & (v < 0.885), dark)
    return a


def crepi(name, base, tones, joint, w=432, h=66, foot=24, seed=1, cracked=0):
    """Le tour d'une maison : du crépi, un soubassement de basalte, quelques pierres à nu. cracked : des trous dans le crépi."""
    a = appareil(name, w, h, tones, joint, 8, seed)
    stone = a.px.copy()
    dice = random.Random(seed)
    edge = h - foot + np.round(1.5 * np.sin(a.x * 0.23) + 1.2 * np.sin(a.x * 0.09 + 1))
    a.put(a.y < edge, base)
    flecks(a, mix(base, "8a5a3a", 0.22), w // 7, seed, (3, 6), 1, False, a.y < edge - 2)
    a.put((a.y >= edge - 1) & (a.y < edge), mix(base, "5a3a2a", 0.45))
    a.put(a.y < 5, mix(base, "3a2430", 0.38))
    for i in range(3 + cracked):
        x, y, r = dice.randrange(16, w - 16), dice.uniform(10, h - foot - 6), dice.uniform(4.5, 7.5) * (1.5 if cracked else 1)
        hole = np.abs(a.x - x) / 1.7 + np.abs(a.y - y) + 1.2 * np.sin(a.x * 0.9) < r
        grown = np.abs(a.x - x) / 1.7 + np.abs(a.y - y) + 1.2 * np.sin(a.x * 0.9) < r + 1.4
        a.put(grown, mix(base, "5a3a2a", 0.45))
        a.px[hole] = stone[hole]
    for i in range(cracked):
        x, y = dice.randrange(w), 4
        for k in range(dice.randint(12, 26)):
            a.put(a.box(int(x), y + k, 1, 1), mix(base, "3a2430", 0.75))
            x += dice.choice((-1, 0, 0, 1))
    return a


def vitre(name="vitre", glow="ffc84a", bars=BOIS2, w=26, cold=False):
    """Un carreau rond en pixels : la lumière, un reflet en escalier, la croisée."""
    a = zone(name, w, w, mix(glow, "c2701e", 0.35) if not cold else mix(glow, "1a1520", 0.35))
    c = w / 2
    a.put(np.hypot(a.x + 0.5 - c, a.y + 0.5 - c) < c * 0.78, glow)
    a.put((np.abs(a.x + a.y - w * 0.68) < 1.6) & (a.x < c) & (a.y < c), mix(glow, "ffffff", 0.7))
    a.put((np.abs(a.x + 0.5 - c) < 1.1) | (np.abs(a.y + 0.5 - c) < 1.1), bars)
    return a


def porte(name, base, dark, w=42, h=62, worn=False):
    """Une porte de planches : deux pentures de fer, un petit hublot, la poignée."""
    a = zone(name, w, h, base)
    for i in range(1, 5):
        a.put(np.abs(a.x - i * w / 5) < 0.8, dark)
        a.put(np.abs(a.x - i * w / 5 - 1.5) < 0.6, mix(base, "ffffff", 0.22))
    flecks(a, mix(base, dark, 0.5), 16, 3, (4, 9), 1, True)
    for y in (int(h * 0.36), int(h * 0.80)):
        a.put(a.box(0, y, int(w * 0.72), 4), "4a4654")
        a.put(a.box(0, y, int(w * 0.72), 1), "85828f")
        for x in (3, 12, 21):
            a.put(a.box(x, y + 1, 2, 2), "b5b2bf")
    c = (w / 2, h * 0.19)
    if not worn:
        a.put(np.hypot(a.x + 0.5 - c[0], a.y + 0.5 - c[1]) < 6.4, "4a4654")
        a.put(np.hypot(a.x + 0.5 - c[0], a.y + 0.5 - c[1]) < 4.6, "ffc84a")
        a.put(a.box(int(c[0]) - 3, int(c[1]) - 3, 2, 2), "fff3c4")
    a.put(a.disc(w * 0.85, h * 0.56, 3.0), OR2)
    a.put(a.disc(w * 0.85 - 0.5, h * 0.56 - 0.5, 2.0), OR)
    return a


# --- Les formes des scarabées --------------------------------------------------------------------

def elytre_a(at, size, t, th, way, gap=0.0):
    """Un point de la carapace : t de l'arrière (0) à l'avant (1), th de la couture (0) vers le bord."""
    r = max(0.0, math.sin(math.pi * t)) ** 0.80
    return V(at) + V((way * (gap + size[0] * r * math.sin(th)), -size[1] * math.cos(math.pi * t), size[2] * r * math.cos(th)))


def carapace(at, size, name, seam="noir", rim=1.80, nt=20, nv=9, only=None, under="dessous"):
    """Un toit : deux élytres peints, la couture au milieu, et le dessous fermé. only : un seul côté, ou un bord cassé (fonction de t)."""
    parts = []
    limit = only or (lambda way, t: rim)
    for way in (-1, 1):
        rows = [[elytre_a(at, size, i / nt, limit(way, i / nt) * j / nv, way) for j in range(nv + 1)] for i in range(nt + 1)]
        bm = bmesh.new()
        layer = bm.loops.layers.uv.new("UVMap")
        made = [[bm.verts.new(r[0])] * (nv + 1) if i in (0, nt) else [bm.verts.new(p) for p in r] for i, r in enumerate(rows)]
        for i in range(nt):
            for j in range(nv):
                q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                q = q if way > 0 else q[::-1]
                vs, uv = [], []
                for a, c in q:
                    if made[a][c] not in vs:
                        vs.append(made[a][c])
                        uv.append(k.A.uv(name, a / nt, limit(way, a / nt) * c / nv / rim))
                if len(vs) > 2:
                    f = bm.faces.new(vs)
                    for l, u in zip(f.loops, uv):
                        l[layer].uv = u
        parts.append(brut(bm))
    ring = [elytre_a(at, size, i / nt, rim, 1) for i in range(nt)] + [elytre_a(at, size, 1 - i / nt, rim, -1) for i in range(nt)]
    bm = bmesh.new()
    layer = bm.loops.layers.uv.new("UVMap")
    hub = bm.verts.new(V(at) + V((0, 0, -0.04)))
    vs = [bm.verts.new(p) for p in ring]
    for i in range(len(vs)):
        f = bm.faces.new((vs[i], vs[(i + 1) % len(vs)], hub))
        f.normal_update()
        if f.normal.z > 0:
            f.normal_flip()
        for l in f.loops:
            l[layer].uv = k.A.uv(under, 0.5, 0.5)
    parts.append(brut(bm, True))
    parts.append(pipe([elytre_a(at, size, 0.06 + 0.88 * i / 16, 0, 1) for i in range(17)], [0.02] + [0.055] * 15 + [0.02], seam, sides=6))
    return parts


def brut(bm, flat=False):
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


def rond(at, out, r, name, n=16):
    """Un disque peint qui regarde vers out."""
    out = V(out).normalized()
    x = V((0, 0, 1)).cross(out).normalized()
    y = out.cross(x)
    bm = bmesh.new()
    layer = bm.loops.layers.uv.new("UVMap")
    f = bm.faces.new([bm.verts.new(V(at) + (x * math.cos(TAU * i / n) + y * math.sin(TAU * i / n)) * r) for i in range(n)])
    for i, l in enumerate(f.loops):
        l[layer].uv = k.A.uv(name, 0.5 + 0.5 * math.cos(TAU * i / n), 0.5 - 0.5 * math.sin(TAU * i / n))
    return brut(bm, True)


def hublot(at, out, r, glass, frame="cadre", lights=None):
    """Une fenêtre ronde : le cadre rentre un peu dans le mur, le carreau est au ras du cadre."""
    out = V(out).normalized()
    at = V(at)
    lights.append(rond(at + out * 0.055, out, r * 0.98, glass))
    turn = out.to_track_quat("Z", "Y").to_matrix()
    return [tourne([(r * 1.30, -0.12), (r * 1.30, 0.07), (r * 1.22, 0.11), (r * 1.02, 0.11), (r * 0.94, 0.05)], frame, n=16, at=at, turn=turn, wrap=4)]


def corne(line, sizes, name="corne", sides=8, fine=3, teeth=(), side=1):
    """Une mandibule : épaisse au pied, pointue au bout, et ses dents vers l'intérieur."""
    parts = [pipe(line, sizes, name, sides=sides, fine=fine)]
    pts = smooth(line, 6)
    rad = taper(sizes, len(pts))
    for t, size in teeth:
        i = int(t * (len(pts) - 1))
        parts.append(cone(pts[i], (-side, 0, 0.25), rad[i] * 0.75, size, zone=name, sides=6, sink=rad[i] * 0.4))
    return parts


def antenne(root, tip, r, name="noir", ball=None, glow="lueur", lights=None):
    """Une antenne en crosse, et sa boule qui éclaire."""
    root, tip = V(root), V(tip)
    top = root.lerp(tip, 0.45) + V((0, 0, (tip - root).length * 0.42))
    line = smooth([root, root.lerp(top, 0.55) + V((0, 0, 0.12)), top, tip], 4)
    parts = [pipe(line, [r, r * 0.6], name, sides=6)]
    lights.append(boule(V(line[-1]) - V((0, 0, ball * 0.75)), (ball,) * 3, glow, u=10, v=7))
    return parts


def cheminee(at, tall, r=0.30, name="briques"):
    x, y, z = at
    return [tourne([(r, z), (r * 0.94, z + tall)], name, n=8, at=(x, y, 0), flat=True),
            tourne([(r * 0.94, z + tall - 0.02), (r * 1.25, z + tall), (r * 1.25, z + tall + 0.16), (r * 0.80, z + tall + 0.16), (r * 0.80, z + tall + 0.02), (0.0, z + tall + 0.02)], "basalte", n=8, at=(x, y, 0), flat=True)]


def orgues(at, list_, name="basalte", top="dessus"):
    """Des colonnes de basalte serrées : (dx, dy, rayon, hauteur)."""
    parts = []
    for i, (dx, dy, r, h) in enumerate(list_):
        o = tourne([(r, 0.0), (r, h - 0.05), (r - 0.05, h), (0.0, h)], None, n=6, at=(at[0] + dx, at[1] + dy, at[2] if len(at) > 2 else 0.0), flat=True, start=0.26 + i)
        parts.append(habille(o, name, i + int(abs(at[0]) * 7), top=top))
    return parts


def marches(at, w, d, h=0.12):
    return [pose(habille(bloc((w, d, h), 0.03), "basalte", 3, top="dessus"), V(at) + V((0, 0, h / 2)))]


def commun(clay="e6c79c", cracked=0):
    """Les matières que toutes les maisons partagent."""
    basalte("basalte", 48, 64)
    pierre("dessus", "7d7280", "685d6b", "928796", 40, 40, 6)
    zone("noir", 12, 8, "2a2230")
    zone("dessous", 8, 8, "33262f")
    bois_ = planches("cadre", (BOIS, BOIS3), "4a2c26", 64, 14, 6, 3, False)
    appareil("briques", 60, 44, ("8d5a4a", "7a4c42", "a06a54"), "4a3036", 7, 4, (8, 13))
    crepi("crepi", clay, ("6e6370", "5a505b", "7d7280"), "3a323a", 432, 66, 24, 5, cracked)


def maison(name, look, motif, door, R=2.15, wall=1.86, roof=(2.62, 2.80, 1.75), horn=None, face="2a2230", dress=None):
    """Une maison-scarabée : le dos fait le toit, la tête l'auvent. Ses yeux sont deux fenêtres."""
    debut(name)
    base, dark, light, rim = look
    commun()
    elytre("toit", base, dark, light, rim, motif)
    porte("porte", *door)
    vitre("vitre")
    zone("lueur", 8, 8, HOT)
    a = zone("tete", 96, 40, face)
    a.put((a.y < 9) & (np.abs(a.x - 48) < 14) & (a.y > 5), mix(face, "ffffff", 0.22))
    a.put(a.y > 35, mix(face, "000000", 0.35))
    if horn:
        a = zone("corne", 64, 24, horn[0])
        a.put((a.y > 4) & (a.y < 9), horn[1])
        for x in range(8, 40, 9):
            a.put((np.abs(a.x - x) < 1), mix(horn[0], "1a1520", 0.4))
    lights, parts = [], []
    parts.append(tourne([(R + 0.03, -0.25), (R + 0.03, 0.62), (R - 0.05, wall + 0.10)], "crepi", n=36, us=[1.0, 0.70, 0.0]))
    eave = wall - 0.02
    parts += carapace((0, -0.10, eave), roof, "toit")
    # La tête : une demi-boule posée sur l'avant du toit, au-dessus de la porte.
    front = roof[1] - 0.42
    hx, hy, hz = 1.16, 0.95, 0.98
    dome = [(1.0, 0.0), (1.03, 0.10), (0.985, 0.30), (0.86, 0.55), (0.64, 0.78), (0.34, 0.94), (0.0, 1.0)]
    head = tourne([(r, z) for r, z in dome], "tete", n=24, start=math.pi)
    head.data.transform(Matrix.Diagonal((hx, hy, hz, 1)))
    parts.append(pose(head, (0, front, eave - 0.02)))
    lid = tourne([(0.0, 0.0), (1.0, 0.0)], "dessous", n=24)
    lid.data.transform(Matrix.Diagonal((hx, hy, 1, 1)))
    lid.data.flip_normals()
    parts.append(pose(lid, (0, front, eave - 0.02)))
    for side in (-1, 1):
        ang, el = 0.50 * side, 0.50
        n = V((math.sin(ang) * math.cos(el), math.cos(ang) * math.cos(el), math.sin(el)))
        p = V((n.x * hx, n.y * hy + front, n.z * hz + eave))
        parts += hublot(p - n * 0.02, V((n.x / hx, n.y / hy, n.z / hz)), 0.27, "vitre", "cadre", lights)
        parts += antenne((0.24 * side, front - 0.05, eave + hz * 0.93), (0.98 * side, front + 0.55, eave + hz + 0.62), 0.055, "noir", 0.15, "lueur", lights)
        a = 1.12 * side
        parts += hublot((math.sin(a) * (R - 0.0), math.cos(a) * (R - 0.0), 1.10), (math.sin(a), math.cos(a), 0), 0.30, "vitre", "cadre", lights)
    parts += hublot((0, -R, 1.10), (0, -1, 0), 0.30, "vitre", "cadre", lights)
    if horn:
        parts += corne([(0, front + 0.55, eave + hz * 0.70), (0, front + 1.10, eave + hz * 0.90), (0, front + 1.28, eave + hz * 1.45), (0, front + 1.05, eave + hz * 1.95)], [0.20, 0.17, 0.11, 0.01], "corne")
    parts += entree(R, "porte")
    parts += cheminee((1.05, -1.15, eave + 0.7), 1.35)
    if dress:
        dress(parts, lights)
    fin(name, [group("Maison", parts), group("Lueur", lights)], 0.7, 0.40)


def entree(R, art, wide=0.58, tall=1.66, lean=0.0):
    """La porte arrondie, son arc de pierres et sa marche."""
    arch = [(-wide, 0.0)] + [(-wide * math.cos(t), tall - wide + wide * math.sin(t)) for t in [math.pi * i / 10 for i in range(11)]] + [(wide, 0.0)]
    # Un cheveu plus petite que son arc : ses bords ne passent pas pour enfouis.
    leaf = pose(cadre(slab([(x * 0.985, z * 0.992) for x, z in arch], 0.12, "ffffff"), art), (0, R + 0.035, 0.10), rot(0, lean))
    parts = [leaf]
    # Les pierres de l'arc se touchent, l'une après l'autre.
    big = wide + 0.24
    outer = [(-big, -0.30), (-big, tall - wide)] + [(-big * math.cos(t), tall - wide + big * math.sin(t)) for t in [math.pi * i / 7 for i in range(1, 7)]] + [(big, tall - wide), (big, -0.30)]
    inner = [(-wide, -0.30), (-wide, tall - wide)] + [(-wide * math.cos(t), tall - wide + wide * math.sin(t)) for t in [math.pi * i / 7 for i in range(1, 7)]] + [(wide, tall - wide), (wide, -0.30)]
    y0, y1 = R - 0.36, R + 0.17
    for i in range(len(outer) - 1):
        quad = [outer[i], outer[i + 1], inner[i + 1], inner[i]]
        bm = bmesh.new()
        rows = [[bm.verts.new((x, y, z + 0.10)) for x, z in quad] for y in (y0, y1)]
        for j in range(4):
            bm.faces.new((rows[0][j], rows[0][(j + 1) % 4], rows[1][(j + 1) % 4], rows[1][j]))
        bm.faces.new(rows[0][::-1])
        bm.faces.new(rows[1])
        bmesh.ops.bevel(bm, geom=[e for e in bm.edges if all(v.co.y > y1 - 0.01 for v in e.verts)], offset=0.035, segments=1, affect="EDGES")
        parts.append(habille(s.obj(bm, "ffffff", True), "dessus" if i % 2 else "basalte", i))
    parts += marches((0, R + 0.50, -0.02), 1.75, 0.66)
    return parts


# --- Autour des maisons ----------------------------------------------------------------------------

def pot(at, size, plant):
    x, y = at
    parts = [tourne([(0.19 * size, 0.0), (0.27 * size, 0.36 * size), (0.31 * size, 0.36 * size), (0.31 * size, 0.46 * size), (0.24 * size, 0.46 * size), (0.22 * size, 0.40 * size), (0.0, 0.40 * size)], "pot", n=12, at=(x, y, 0))]
    top = V((x, y, 0.40 * size))
    if plant == "cactus":
        parts.append(tourne([(0.13 * size, 0.0), (0.18 * size, 0.18 * size), (0.18 * size, 0.42 * size), (0.10 * size, 0.60 * size), (0.0, 0.64 * size)], "cactus", n=10, at=tuple(top)))
        parts.append(pipe([top + V((0.12, 0, 0.26)) * size, top + V((0.30, 0, 0.26)) * size, top + V((0.34, 0, 0.34)) * size, top + V((0.34, 0, 0.52)) * size], [0.075 * size, 0.08 * size, 0.08 * size, 0.045 * size], "cactus", sides=7, fine=2))
        flower = top + V((0, 0, 0.62 * size))
    else:
        for i in range(5):
            a = TAU * i / 5
            tip = top + V((math.cos(a) * 0.24, math.sin(a) * 0.24, 0.30)) * size
            parts.append(pipe([top, top.lerp(tip, 0.5) + V((0, 0, 0.12 * size)), tip], [0.05 * size, 0.07 * size, 0.008], "cactus", sides=5))
        flower = top + V((0, 0, 0.26 * size))
        parts.append(pipe([top, flower], 0.025 * size, "cactus", sides=5))
    for i in range(5):
        a = TAU * i / 5
        parts.append(boule(flower + V((math.cos(a) * 0.075, math.sin(a) * 0.075, 0.03)) * size, (0.06 * size, 0.06 * size, 0.035 * size), None, "ff8fb1", 7, 5))
    parts.append(boule(flower + V((0, 0, 0.055)) * size, (0.04 * size,) * 3, None, HOT, 7, 5))
    return parts


def tonneau(at, size=1.0, full=None):
    x, y = at
    out = [tourne([(0.32 * size, 0.0), (0.40 * size, 0.40 * size), (0.33 * size, 0.82 * size), (0.27 * size, 0.82 * size), (0.26 * size, 0.74 * size), (0.0, 0.74 * size)], "tonneau", n=14, at=(x, y, 0), us=[1, 0.5, 0.06, 0.03, 0.0, 0.0])]
    if full:
        out.append(tourne([(0.265 * size, 0.755 * size), (0.0, 0.765 * size)], full, n=14, at=(x, y, 0)))
    return out


def matieres_dehors():
    a = zone("pot", 40, 16, "c9563f")
    a.put(a.y < 6, "dd7354")
    a.put((np.abs(a.y - 10) < 1) & (a.x % 8 < 4), "ffd9a8")
    a = zone("cactus", 32, 24, "4f9a5e")
    a.put(a.x % 8 < 2, "3b7a4c")
    flecks(a, "d9f0c0", 14, 2, (1, 2))
    a = planches("tonneau", (BOIS, BOIS3, "8a5638"), "4a2c26", 80, 32, 14, 5, False)
    for y in (5, 24):
        a.put((a.y >= y) & (a.y < y + 4), "4a4654")
        a.put(a.y == y, "85828f")


def dress_a(parts, lights):
    """Chez Scarabienvenue : des fleurs en pot, deux par deux."""
    matieres_dehors()
    for x in (-1.35, 1.35):
        parts += pot((x, 2.42), 0.95, "fleur")
    for side in (-1, 1):
        parts += pot((side * 2.72, 0.72), 0.85, "fleur")


def dress_b(parts, lights):
    """Chez Scarabert : deux tonneaux et une caisse de minerai."""
    matieres_dehors()
    a = planches("caisse", (BOIS3, BOIS), "4a2c26", 30, 26, 1, 6, True, False)
    for x, y, w, h in ((0, 0, 30, 3), (0, 23, 30, 3), (0, 0, 3, 26), (27, 0, 3, 26)):
        a.put(a.box(x, y, w, h), "7a4a30")
    parts += tonneau((-2.95, 0.80), 1.05)
    parts += tonneau((-2.95, -0.15), 0.90)
    parts.append(pose(habille(bloc((0.80, 0.70, 0.62), 0.02), "caisse", 1, 36), (2.98, 0.55, 0.31)))
    for i, (x, y) in enumerate(((-0.18, -0.12), (0.16, -0.14), (0.0, 0.16))):
        o = s.obj(roche(0.17, i), "ffffff", True)
        parts.append(pose(habille(o, "dessus", i), (2.98 + x, 0.55 + y, 0.72)))


def roche(r, seed=0):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1)
    for w in bm.verts:
        w.co *= r * (1 + 0.30 * noise.noise(w.co * 1.7 + V((seed * 3.1, seed, 0))))
    return bm


def dress_c(parts, lights):
    """Le jardin de cactus : c'est ce qui tient le mieux ici."""
    matieres_dehors()
    parts += pot((1.42, 2.62), 0.95, "cactus")
    parts += pot((2.98, 0.85), 1.25, "cactus")
    parts += pot((3.05, -0.10), 0.85, "cactus")
    parts += pot((-1.42, 2.62), 0.80, "cactus")
    parts += pot((-2.98, 0.60), 1.05, "cactus")


def maisons():
    maison("maison_scarabee_a", ("d8402f", "2b1f2a", "ff9a86", "f7e4c8"), "pois", ("3f8f8a", "24544f"), dress=dress_a)
    maison("maison_scarabee_b", ("1f8f7c", "125f58", "8fe6cc", "f2b83c"), "sillons", ("b8493f", "6e2630"), 2.05, 2.10, (2.50, 2.75, 2.05), ("3a2c3c", "7a5a72"), "123f42", dress_b)
    maison("maison_scarabee_c", ("f3b13a", "4a2c2a", "ffe59a", "fff0c0"), "rayures", ("5361a6", "2f3a70"), 2.32, 1.66, (2.86, 2.98, 1.55), None, "7a3f26", dress_c)


# --- La forge --------------------------------------------------------------------------------------

## L'enclume et la place du forgeron, dans le repère de la forge : son marteau tombe juste dessus (scarabraise.gd).
ENCLUME = (0.42, 0.66)


def forge():
    """La forge de Scarabraise : sa propre carapace en guise de toit, ses mandibules, son bandana ; dessous, le four, le
    soufflet, le charbon, l'eau, les outils au râtelier, et l'enclume en plein milieu, une pioche rouge en cours."""
    debut("forge")
    basalte("basalte", 48, 96)
    pierre("dessus", "6e6370", "5a505b", "857a88", 40, 40, 6)
    zone("noir", 12, 8, "2a2230")
    zone("dessous", 8, 8, "2b2029")
    # Le toit : plaques noires et prune, pièces de cuir, et la lave qui court dans les fentes, comme sur son dos.
    a = elytre("toit", "42364c", "281f31", "64505f", "8a5048", "uni", 208, 96)
    a.put((a.y / 96 > 0.30) & (a.y / 96 < 0.60) & (np.abs(a.x - 104) < 62), "5a4862")
    for x in (52, 150):
        a.put(a.box(x, 50, 15, 15) | a.box(x + 6, 44, 15, 13), "b98a6a")
        a.put((a.box(x, 50, 15, 15) | a.box(x + 6, 44, 15, 13)) & ((a.x + a.y) % 6 == 0), "8a5f48")
    fissures(a, [(28, 5, 1.0), (76, 5, 1.35), (122, 5, 1.5), (170, 5, 2.0)], 4, n=11, step=7)
    a.put(a.y > 88, "7a4640")
    a = zone("couture", 64, 12, LAVA)
    a.put((a.y > 3) & (a.y < 8), HOT)
    a = zone("corne", 96, 32, "60424f")
    a.put((a.y > 3) & (a.y < 14), "8a5250")
    a.put((a.y > 5) & (a.y < 8), "b98a6a")
    a = zone("tete", 96, 44, "7c4142")
    a.put(a.y < 26, "c8463a")
    a.put((a.y >= 24) & (a.y < 29), HOT)
    for i in range(12):
        a.put(a.disc(5 + 8 * i, 13 + 5 * (i % 2), 1.6), "fff4d8")
    vitre("vitre", "ff9a3c")
    planches("cadre", (BOIS, BOIS3), "4a2c26", 64, 14, 6, 3, False)
    appareil("four", 176, 60, ("6d5a58", "7d6a66", "5c4b4c"), "2f262b", 10, 8, (12, 20))
    # Le sol : des dalles à six pans.
    a = zone("dalles", 168, 168, "4a424e")
    size = 15.0
    q = (a.x - 84) / size * 2 / 3
    r = (-(a.x - 84) / 3 + math.sqrt(3) / 3 * (a.y - 84)) / size
    x_, z_ = q, r
    y_ = -x_ - z_
    rx, ry, rz = np.round(x_), np.round(y_), np.round(z_)
    dx, dy, dz = np.abs(rx - x_), np.abs(ry - y_), np.abs(rz - z_)
    rx = np.where((dx > dy) & (dx > dz), -ry - rz, rx)
    rz = np.where((dz >= dx) & (dz >= dy) & ~((dx > dy) & (dx > dz)), -rx - ry, rz)
    fx, fz = x_ - rx, z_ - rz
    edge = np.maximum(np.maximum(np.abs(2 * fx + fz), np.abs(fx + 2 * fz)), np.abs(fx - fz))
    pick = ((rx * 7 + rz * 13) % 3).astype(int)
    for i, tone in enumerate(("6a606e", "5d5361", "766b7a")):
        a.put((pick == i) & (edge < 0.90), tone)
    a.put((edge < 0.90) & (edge > 0.78) & (fz < 0) & (np.abs(fx) < 0.3), "877c8c")
    # Les métiers du feu.
    a = zone("feu", 40, 40, "8a2a1c")
    for r_, tone in ((19, "e8552a"), (15, LAVA), (10.5, HOT), (5.5, "fff3c4")):
        a.put(np.hypot(a.x - 20, (a.y - 25) * (1.25 if tone != "e8552a" else 1.0)) + 1.5 * np.sin(np.arctan2(a.y - 25, a.x - 20) * 7) < r_, tone)
    a = pierre("charbon", "2b2028", "1a1520", "44343c", 48, 48, 9, 1.4)
    flecks(a, "e8552a", 30, 4, (2, 5))
    flecks(a, HOT, 12, 5, (1, 3))
    a = zone("fer", 48, 24, "6f6c7c")
    a.put(a.y < 4, "a9a6b6")
    a.put(a.y > 19, "4a4654")
    flecks(a, "8b8898", 9, 3, (2, 4))
    # Le dessus de l'enclume : une plaque claire, le trou carré, le trou rond, des coups de marteau.
    a = zone("table", 56, 24, "b5b2c0")
    a.put((a.y < 2) | (a.x < 2), "dcd9e4")
    a.put(a.box(6, 9, 5, 5), "2a2630")
    a.put(a.disc(16, 12, 2.2), "2a2630")
    flecks(a, "908d9e", 12, 8, (2, 4))
    a = zone("ardent", 48, 12, HOT)
    a.put((a.x < 7) | (a.x > 40), LAVA)
    a.put((a.y < 2) | (a.y > 9), "ffab45")
    ecorce("ecorce", BOIS2, "4a2c26", 40, 24)
    rondin("rondin", BOIS2, "d9a35e", "a8713f", 26)
    a = zone("cuir", 64, 16, "a8432f")
    a.put(a.x % 8 < 3, "7a2c28")
    planches("bois", (BOIS3, BOIS), "4a2c26", 48, 32, 3, 9)
    matieres_dehors()
    zone("eau", 16, 16, "6fd0dc")
    k.A.arts[-1][2].put(k.A.arts[-1][2].box(4, 5, 6, 2), "c8f0f2")

    parts, lights = [], []
    parts.append(pose(plat([(3.45 * math.sin(TAU * (i + 0.5) / 12), 3.05 * math.cos(TAU * (i + 0.5) / 12)) for i in range(12)], -0.25, 0.07, "dalles", "basalte"), (0, 0, 0)))
    # Quatre piliers d'orgues, serrés, qui entrent dans le toit.
    for sx in (-1, 1):
        for sy in (-1, 1):
            parts += orgues((2.55 * sx, 2.0 * sy, 0.0), [(0, 0, 0.30, 3.30), (0.46 * sx, 0.10 * sy, 0.24, 1.35), (0.12 * sx, 0.47 * sy, 0.24, 0.90)])
    TOIT, SIZE = (0, -0.10, 2.98), (3.55, 3.15, 1.50)
    parts += carapace(TOIT, SIZE, "toit", "couture", 1.76, 24, 9)
    # La tête : le bandana, deux yeux sévères, les mandibules.
    front = 2.72
    head = tourne([(1.0, 0.0), (1.02, 0.12), (0.97, 0.36), (0.80, 0.66), (0.48, 0.90), (0.0, 1.0)], "tete", n=24, start=math.pi)
    head.data.transform(Matrix.Diagonal((1.38, 0.95, 1.05, 1)))
    parts.append(pose(head, (0, front, 2.95)))
    lid = tourne([(0.0, 0.0), (1.0, 0.0)], "dessous", n=24)
    lid.data.transform(Matrix.Diagonal((1.38, 0.95, 1, 1)))
    lid.data.flip_normals()
    parts.append(pose(lid, (0, front, 2.95)))
    for side in (-1, 1):
        ang, el = 0.42 * side, 0.20
        n = V((math.sin(ang) * math.cos(el), math.cos(ang) * math.cos(el), math.sin(el)))
        p = V((n.x * 1.38, n.y * 0.95 + front, n.z * 1.05 + 2.95))
        parts += hublot(p - n * 0.03, V((n.x / 1.38, n.y / 0.95, n.z / 1.05)), 0.20, "vitre", "cadre", lights)
        parts += corne([(1.00 * side, front + 0.25, 3.42), (1.90 * side, front + 0.90, 3.50), (2.15 * side, front + 1.25, 4.35), (1.35 * side, front + 1.20, 5.20)],
            [0.25, 0.27, 0.22, 0.012], "corne", 9, 4, ((0.52, 0.42), (0.72, 0.32)), side)
    # Le four, au fond : une cloche de pierre, sa gueule ronde, sa cheminée au travers du toit.
    fx, fy = 0.0, -1.55
    parts.append(tourne([(1.12, 0.0), (1.16, 0.45), (1.05, 1.15), (0.72, 1.85), (0.50, 2.30), (0.46, 3.2)], "four", n=20, at=(fx, fy, 0), us=[1, 0.85, 0.6, 0.32, 0.14, 0.0]))
    mouth = V((fx, fy + 1.10, 0.74))
    lights.append(rond(mouth + V((0, 0.10, 0)), (0, 1, 0), 0.50, "feu", 18))
    for i in range(9):
        a0, a1 = -0.30 + (math.pi + 0.60) * i / 9, -0.30 + (math.pi + 0.60) * (i + 1) / 9
        bm = bmesh.new()
        ring = [(math.cos(a) * r, math.sin(a) * r) for r, a in ((0.72, a0), (0.72, a1), (0.49, a1), (0.49, a0))]
        rows = [[bm.verts.new(mouth + V((x, y, z))) for x, z in ring] for y in (-0.32, 0.20)]
        for j in range(4):
            bm.faces.new((rows[0][j], rows[0][(j + 1) % 4], rows[1][(j + 1) % 4], rows[1][j]))
        bm.faces.new(rows[0][::-1])
        bm.faces.new(rows[1])
        parts.append(habille(s.obj(bm, "ffffff", True), "dessus" if i % 2 else "basalte", i))
    parts.append(pose(habille(bloc((1.50, 0.42, 0.42), 0.03), "basalte", 5, top="dessus"), (fx, fy + 1.12, 0.20)))
    parts += [tourne([(0.46, 4.1), (0.44, 5.35)], "four", n=10, at=(fx, fy, 0), flat=True),
              tourne([(0.44, 5.33), (0.58, 5.36), (0.58, 5.60), (0.38, 5.60), (0.38, 5.40), (0.0, 5.40)], "basalte", n=10, at=(fx, fy, 0), flat=True)]
    # Le charbon, à droite : un bac de pierre, un tas, et un creux au milieu, bien au chaud (scripts/phoenix.gd).
    cx, cy = 1.95, -1.05
    for dx, dy, w, d in ((0, 0.54, 1.40, 0.16), (0, -0.54, 1.40, 0.16), (0.62, 0, 0.16, 0.92), (-0.62, 0, 0.16, 0.92)):
        parts.append(pose(habille(bloc((w, d, 0.56), 0.025), "basalte", int(9 + dx * 10 + dy * 4), top="dessus"), (cx + dx, cy + dy, 0.28)))
    heap = tourne([(0.80, 0.40), (0.48, 0.56), (0.32, 0.62), (0.20, 0.52), (0.0, 0.48)], "charbon", n=14, wrap=2, squash=(0.86, 0.66), flat=True)
    parts.append(pose(heap, (cx, cy, 0)))
    # Le soufflet, à gauche : deux planches en goutte, le cuir plissé entre les deux, la buse dans le four.
    bx, by, turn = -1.85, -1.05, rot(0, 0, -1.02)
    drop = lambda size, n=14: [(math.sin(TAU * i / n) * 0.36 * size * (1 - 0.35 * max(0, math.cos(TAU * i / n))), math.cos(TAU * i / n) * 0.60 * size) for i in range(n)]
    lift = V((bx, by, 0))
    def goutte(size, z):
        return [lift + turn @ V((x, y, z)) for x, y in drop(size)]
    folds = [(0.92, 0.70), (1.0, 0.76), (0.86, 0.82), (0.98, 0.88), (0.84, 0.94), (0.96, 1.00), (0.90, 1.06)]
    parts.append(sheet([goutte(a_, z) for a_, z in folds], "cuir", caps=(False, False), us=[0, 1, 0, 1, 0, 1, 0], vs=[abs(2 * i / 14 - 1) for i in range(15)], flat=True))
    for z in (0.62, 1.06):
        parts.append(pose(plat(drop(1.10), 0.0, 0.08, "bois", "bois"), lift + V((0, 0, z)), turn))
    parts.append(pipe([lift + turn @ V((0, -0.56, 1.10)), lift + turn @ V((0, -0.98, 1.24))], 0.045, "bois", sides=6))
    parts.append(pipe([lift + turn @ V((0, 0.52, 0.84)), lift + turn @ V((0, 0.98, 0.74))], [0.12, 0.07], "fer", sides=8))
    for y in (-0.36, 0.30):
        parts.append(pose(habille(bloc((0.50, 0.12, 0.62), 0.02), "bois", 3), lift + turn @ V((0, y, 0.31)), turn))
    # L'eau pour la trempe.
    parts += tonneau((-2.05, 0.55), 1.08, "eau")
    # Le râtelier : deux montants, une planche, trois outils pendus l'un à côté de l'autre.
    x = 2.55
    for y in (-0.10, 1.40):
        parts.append(pose(habille(bloc((0.11, 0.11, 1.62), 0.015), "bois", 7), (x, y, 0.81)))
    parts.append(pose(habille(bloc((0.10, 1.66, 0.22), 0.015), "bois", 4, turn=True), (x - 0.09, 0.65, 1.42)))
    for i, y in enumerate((0.20, 0.65, 1.10)):
        rack = V((x - 0.20, y, 0))
        parts.append(pipe([rack + V((0.08, 0, 1.46)), rack + V((0, 0, 1.46))], 0.03, "fer", sides=6))
        parts.append(pipe([rack + V((0, 0, 1.50)), rack + V((0, 0, 0.72))], 0.032, "bois" if i != 1 else "fer", sides=6))
        if i == 0:
            parts.append(pose(habille(bloc((0.17, 0.34, 0.18), 0.02), "fer", 2), rack + V((0, 0, 0.68))))
        elif i == 1:
            parts.append(pipe([rack + V((0, -0.10, 0.50)), rack + V((0, -0.11, 0.64)), rack + V((0, 0, 0.74)), rack + V((0, 0.11, 0.64)), rack + V((0, 0.10, 0.50))], 0.030, "fer", sides=6))
        else:
            parts.append(pose(habille(bloc((0.10, 0.20, 0.30), 0.02, 0.6), "fer", 5), rack + V((0, 0, 0.60))))
    # L'enclume, à hauteur de marteau (REACH dans scarabraise.gd) : la souche cerclée, le pied, la taille, la table et sa corne. Une pioche rouge attend le marteau.
    ex, ey = ENCLUME
    parts += buche((ex, ey, 0.0), (ex, ey, 0.22), 0.42, "ecorce", "rondin", 12)
    parts.append(tourne([(0.425, 0.09), (0.445, 0.10), (0.445, 0.16), (0.425, 0.17)], "fer", n=12, at=(ex, ey, 0), flat=True, start=TAU / 24))
    side = [(-0.34, 0.0), (0.34, 0.0), (0.34, 0.07), (0.17, 0.15), (0.15, 0.26), (0.36, 0.33), (0.36, 0.48), (-0.32, 0.48), (-0.32, 0.36), (-0.15, 0.26), (-0.17, 0.15), (-0.34, 0.07)]
    parts.append(pose(habille(slab(side, 0.34, "ffffff", 0.02), "fer", 1, 60), (ex, ey, 0.22)))
    parts.append(pose(plat([(-0.32, -0.16), (0.36, -0.16), (0.36, 0.16), (-0.32, 0.16)], 0.0, 0.015, "table", "fer"), (ex, ey, 0.70)))
    parts.append(pipe([(ex + 0.35, ey, 0.625), (ex + 0.52, ey, 0.635), (ex + 0.72, ey, 0.67)], [0.115, 0.082, 0.012], "fer", sides=9))
    pick = [(-0.27, 0.0), (-0.10, 0.075), (0.10, 0.075), (0.27, 0.0), (0.10, 0.015), (0.05, -0.055), (-0.05, -0.055), (-0.10, 0.015)]
    lights.append(pose(plat(pick, 0.0, 0.06, "ardent", "ardent"), (ex + 0.02, ey, 0.716)))
    fin("forge", [group("Forge", parts), group("Lueur", lights)], 0.7, 0.30, light=((0, -0.2, 0.9), "ff9a45", 2.6))


def plat(outline, z0, z1, top, edge):
    """Une dalle posée à plat, découpée suivant outline (x, y) ; top : l'image de son dessus, étalée sur son cadre."""
    n = len(outline)
    area = sum(a[0] * b_[1] - b_[0] * a[1] for a, b_ in zip(outline, outline[1:] + outline[:1]))
    pts = outline if area > 0 else outline[::-1]
    xs, ys = [p[0] for p in pts], [p[1] for p in pts]
    bm = bmesh.new()
    layer = bm.loops.layers.uv.new("UVMap")
    lo, hi = [[bm.verts.new((x, y, z)) for x, y in pts] for z in (z0, z1)]
    def put(f, uvs):
        for l, q in zip(f.loops, uvs):
            l[layer].uv = q
    walked = 0.0
    fine = k.A.zones[edge]
    for i in range(n):
        j = (i + 1) % n
        long = math.dist(pts[i], pts[j])
        u0, u1 = 0.0, min(1.0, long * FINE / fine[2])
        put(bm.faces.new((lo[i], lo[j], hi[j], hi[i])), [k.A.uv(edge, *q) for q in ((u0, min(1, (z1 - z0) * FINE / fine[3])), (u1, min(1, (z1 - z0) * FINE / fine[3])), (u1, 0), (u0, 0))])
    where = lambda p: k.A.uv(top, 1 - (p[0] - min(xs)) / (max(xs) - min(xs)), (p[1] - min(ys)) / (max(ys) - min(ys)))
    for verts, order in ((hi, pts), (lo[::-1], pts[::-1])):
        f = bm.faces.new(verts)
        f.normal_update()
        put(f, [where(p) for p in order])
        bmesh.ops.triangulate(bm, faces=[f])
    return brut(bm, True)


# --- La maison de Scarabosse -------------------------------------------------------------------------

def cabane():
    """La maison du vieux Scarabosse : une maison-scarabée comme les autres, mais très vieille. Un élytre est cassé et
    laisse voir la charpente, le crépi tombe, une antenne est pliée, un œil est barré de planches ; tout tient encore."""
    debut("cabane_scarabosse")
    commun("cdb593", 5)
    a = elytre("toit", "8a7f9c", "5f5574", "b3a9c2", "cbbf9f", "sillons")
    dice = random.Random(8)
    for i in range(9):
        # De la mousse sèche et des éclats.
        x, y, r = dice.randrange(176), dice.randrange(6, 66), dice.uniform(3, 7)
        a.put(np.abs(a.x - x) / 1.6 + np.abs(a.y - y) + np.sin(a.x) < r, ("7d8a54", "a59bb5", "6b6180")[i % 3])
    for x, y, way in ((40, 6, 1.2), (110, 4, 1.6), (150, 12, 2.0)):
        px, py = x, y
        for i in range(26):
            a.put(a.box(int(px), int(py), 2, 2), "4a4058")
            px, py = px + math.cos(way) * 2 + dice.choice((-1, 0, 1)), py + math.sin(way) * 2
    planches("voliges", ("9a6440", "8a5638", "a8734a", "7a4c38"), "3a2420", 176, 80, 14, 12)
    porte("porte", "7a6f8f", "4a4262", worn=True)
    vitre("vitre", "ffb84a")
    planches("planche", (BOIS3, "a8734a", BOIS), "4a2c26", 34, 9, 1, 3, True, False)
    zone("lueur", 8, 8, HOT)
    a = zone("tete", 96, 40, "4d4366")
    a.put(a.y > 35, "332c47")
    flecks(a, "3c3452", 12, 5, (3, 6), 1, True)
    lights, parts = [], []
    R, wall = 2.15, 1.86
    eave, roof = wall - 0.02, (2.62, 2.80, 1.75)
    parts.append(tourne([(R + 0.03, -0.25), (R + 0.03, 0.62), (R - 0.05, wall + 0.10)], "crepi", n=36, us=[1.0, 0.70, 0.0]))
    # La charpente en dessous, entière : là où la carapace manque, on voit ses planches.
    inner = (roof[0] - 0.13, roof[1] - 0.13, roof[2] - 0.13)
    parts += carapace((0, -0.10, eave), inner, "voliges", "noir", 1.80, 20, 6)
    jag = [1.80, 1.80, 1.80, 1.70, 1.18, 1.32, 0.82, 0.98, 0.66, 0.90, 0.74, 1.10, 0.98, 1.42, 1.34, 1.80, 1.80, 1.80, 1.80, 1.80, 1.80]
    parts += carapace((0, -0.10, eave), roof, "toit", only=lambda way, t: 1.80 if way < 0 else jag[round(t * 20)])
    # Le morceau tombé, appuyé contre le mur.
    chip = [(-0.62, 0.0), (0.58, 0.0), (0.66, 0.42), (0.40, 0.72), (0.18, 0.58), (-0.06, 1.02), (-0.34, 0.80), (-0.58, 0.88)]
    parts.append(pose(cadre(slab(chip, 0.10, "ffffff", 0.02), "toit"), (2.62, -0.62, 0.0), rot(0, 0, -1.80) @ rot(0.30)))
    # Deux planches clouées en travers du trou.
    for t, th, lean in ((0.40, 1.02, 0.20), (0.585, 1.00, -0.16)):
        p = elytre_a((0, -0.10, eave), roof, t, th, 1)
        n = V(((p.x) / roof[0] ** 2, (p.y + 0.10) / roof[1] ** 2, (p.z - eave) / roof[2] ** 2)).normalized()
        q = n.to_track_quat("Y", "Z").to_matrix() @ rot(0, lean)
        parts.append(pose(cadre(bloc((1.25, 0.07, 0.24), 0.0), "planche"), p + n * 0.05, q))
    front = roof[1] - 0.42
    hx, hy, hz = 1.16, 0.95, 0.98
    head = tourne([(1.0, 0.0), (1.03, 0.10), (0.985, 0.30), (0.86, 0.55), (0.64, 0.78), (0.34, 0.94), (0.0, 1.0)], "tete", n=24, start=math.pi)
    head.data.transform(Matrix.Diagonal((hx, hy, hz, 1)))
    parts.append(pose(head, (0, front, eave - 0.02)))
    lid = tourne([(0.0, 0.0), (1.0, 0.0)], "dessous", n=24)
    lid.data.transform(Matrix.Diagonal((hx, hy, 1, 1)))
    lid.data.flip_normals()
    parts.append(pose(lid, (0, front, eave - 0.02)))
    for side in (-1, 1):
        ang, el = 0.50 * side, 0.50
        n = V((math.sin(ang) * math.cos(el), math.cos(ang) * math.cos(el), math.sin(el)))
        p = V((n.x * hx, n.y * hy + front, n.z * hz + eave))
        out = V((n.x / hx, n.y / hy, n.z / hz)).normalized()
        parts += hublot(p - n * 0.02, out, 0.27, "vitre", "cadre", lights)
        if side > 0:
            q = out.to_track_quat("Y", "Z").to_matrix()
            for i, lean in enumerate((0.62, -0.62)):
                parts.append(pose(cadre(bloc((0.86, 0.05, 0.17), 0.0), "planche"), p + out * (0.125 + 0.052 * i), q @ rot(0, lean)))
        a = 1.12 * side
        parts += hublot((math.sin(a) * R, math.cos(a) * R, 1.10), (math.sin(a), math.cos(a), 0), 0.30, "vitre", "cadre", lights)
    # Une antenne qui tient, l'autre pliée en éclair, comme la sienne.
    parts += antenne((-0.24, front - 0.05, eave + hz * 0.93), (-0.98, front + 0.55, eave + hz + 0.62), 0.055, "noir", 0.15, "lueur", lights)
    root = V((0.24, front - 0.05, eave + hz * 0.93))
    parts.append(pipe([root, root + V((0.16, 0.10, 0.42)), root + V((0.40, 0.16, 0.36)), root + V((0.44, 0.24, 0.78)), root + V((0.70, 0.30, 0.70))], [0.055, 0.05, 0.05, 0.045, 0.03], "noir", sides=6))
    parts += hublot((0, -R, 1.10), (0, -1, 0), 0.30, "vitre", "cadre", lights)
    parts += entree(R, "porte", lean=0.0)
    # La cheminée penche : trois tronçons de guingois.
    parts.append(pipe([(-1.05, -1.15, eave + 0.7), (-1.05, -1.15, eave + 1.52), (-1.22, -1.15, eave + 1.92), (-1.14, -1.15, eave + 2.30)], [0.30, 0.29, 0.28, 0.27], "briques", sides=8, flat=True))
    parts.append(tourne([(0.27, 0.0), (0.36, 0.02), (0.36, 0.15), (0.22, 0.15), (0.22, 0.03), (0.0, 0.03)], "basalte", n=8, at=(-1.13, -1.15, eave + 2.28), flat=True))
    # Des gravats au pied du mur, là où la carapace est tombée.
    for i, (x, y, r) in enumerate(((2.75, 0.55, 0.20), (3.10, 0.25, 0.14), (-2.60, 0.95, 0.17), (-2.85, 0.60, 0.12))):
        parts.append(pose(habille(s.obj(roche(r, i), "ffffff", True), "dessus" if i % 2 else "basalte", i), (x, y, r * 0.55)))
    fin("cabane_scarabosse", [group("Cabane", parts), group("Lueur", lights)], 0.7, 0.30)


# --- L'arche du village, les lanternes, la place -------------------------------------------------------

VERT, VERT2, VERT3 = "1f9a72", "146650", "6fe0b0"


def arche():
    """L'entrée du village : deux piliers d'orgues, une mandibule sur chacun, et la pancarte pendue aux deux par des cordes
    nouées (le nom est écrit par le jeu)."""
    debut("arche_scarabourg")
    basalte("basalte", 48, 96)
    pierre("dessus", "7d7280", "685d6b", "928796", 40, 40, 6)
    a = zone("corne", 128, 32, "7a3440")
    a.put((a.y > 3) & (a.y < 13), "b0555a")
    a.put((a.y > 5) & (a.y < 8), "e08a80")
    for x in range(6, 60, 11):
        a.put(np.abs(a.x - x) < 1, "4e2330")
    a = zone("or", 32, 12, OR)
    a.put(a.y < 3, OR3)
    a.put(a.y > 9, OR2)
    a = zone("corde", 48, 8, "e8c98a")
    a.put((a.x + a.y) % 6 < 2, "a8824e")
    a = planches("pancarte", (BOIS3, "c48c58"), "4a2c26", 136, 34, 2, 8, False, False)
    for x, y, w, h in ((0, 0, 136, 3), (0, 31, 136, 3), (0, 0, 3, 34), (133, 0, 3, 34)):
        a.put(a.box(x, y, w, h), "6b412c")
    for x in (7, 126):
        a.put(a.disc(x + 1.5, 7, 2.4), OR2)
    parts = []
    for side in (-1, 1):
        parts += orgues((3.15 * side, 0.0), [(0, 0, 0.52, 1.95), (0.72 * side, 0.18, 0.38, 1.25), (0.30 * side, 0.74, 0.36, 0.85), (0.34 * side, -0.72, 0.34, 0.60)])
        parts.append(tourne([(0.47, 1.90), (0.50, 1.93), (0.50, 2.10), (0.44, 2.16), (0.0, 2.16)], "or", n=12, at=(3.15 * side, 0, 0)))
        line = [(3.15 * side, 0, 2.05), (3.62 * side, 0, 3.10), (3.35 * side, 0, 4.25), (2.20 * side, 0, 4.92), (1.10 * side, 0, 4.86)]
        parts += corne(line, [0.40, 0.44, 0.40, 0.30, 0.015], "corne", 12, 5)
        # La corde fait deux tours de la corne, puis descend droit dans l'œillet de la pancarte.
        hang = V((1.92 * side, 0, 4.93))
        for i in range(2):
            dx = 0.09 * (i - 0.5)
            parts.append(pipe([hang + V((dx, math.cos(TAU * j / 12) * 0.315, math.sin(TAU * j / 12) * 0.315 - 0.02)) for j in range(13)], 0.045, "corde", sides=6, repeat=4))
        parts.append(pipe([hang + V((0, 0.0, -0.30)), V((1.92 * side, 0, 3.90))], 0.042, "corde", sides=6, repeat=3))
        parts.append(boule((1.92 * side, 0, 3.88), (0.09, 0.11, 0.08), "corde", u=8, v=6))
    board = bloc((4.20, 0.16, 1.02), 0.0)
    parts.append(pose(cadre(board, "pancarte"), (0, 0, 3.32)))
    # Une petite tête de scarabée en or au milieu, tournée des deux côtés.
    parts.append(boule((0, 0, 3.92), (0.34, 0.20, 0.24), "or", u=14, v=8))
    for y in (-1, 1):
        for x in (-0.12, 0.12):
            parts.append(boule((x, 0.165 * y, 3.98), (0.055, 0.05, 0.065), None, NIGHT, 8, 6))
    for side in (-1, 1):
        parts.append(pipe([(0.12 * side, 0, 4.12), (0.20 * side, 0, 4.34), (0.36 * side, 0, 4.42)], [0.035, 0.03, 0.02], "or", sides=6, fine=2))
    fin("arche_scarabourg", [group("Arche", parts)], 0.6, 0.38)


def lampe():
    """La lanterne du village : un scarabée luisant, élytres entrouverts, pendu au bout d'une corne."""
    debut("lampe_scarabee")
    basalte("basalte", 48, 64)
    pierre("dessus", "7d7280", "685d6b", "928796", 32, 32, 6)
    a = zone("corne", 96, 24, "7a3440")
    a.put((a.y > 3) & (a.y < 10), "b0555a")
    for x in range(8, 88, 10):
        a.put(np.abs(a.x - x) < 1, "4e2330")
    a = zone("verre", 48, 32, "ffc84a")
    a.put(a.x % 12 < 2, OR2)
    a.put((a.y > 14) & (a.y < 17), OR2)
    a.put((a.x % 12 > 3) & (a.x % 12 < 6) & (a.y > 5) & (a.y < 13), "fff3c4")
    elytre("elytre", VERT, VERT2, VERT3, OR, "sillons", 64, 32)
    zone("dedans", 8, 8, "3b2a5c")
    a = zone("or", 32, 12, OR)
    a.put(a.y < 3, OR3)
    a.put(a.y > 9, OR2)
    parts, lights = [], []
    parts += orgues((0, 0), [(0, 0, 0.30, 0.42), (0.42, 0.10, 0.22, 0.26), (-0.30, 0.30, 0.20, 0.20)])
    parts.append(tourne([(0.17, 0.38), (0.19, 0.42), (0.19, 0.52), (0.14, 0.56), (0.0, 0.56)], "or", n=12))
    parts += corne([(0, 0, 0.45), (0, -0.16, 1.70), (0, 0.05, 2.85), (0, 0.62, 3.22), (0, 1.02, 3.02)], [0.13, 0.125, 0.105, 0.08, 0.05], "corne", 9, 4)
    c = V((0, 1.02, 2.28))
    parts.append(pipe([V((0, 1.02, 3.02)), c + V((0, 0, 0.42))], 0.022, "or", sides=6))
    lights.append(boule(c, (0.20, 0.20, 0.30), "verre", u=12, v=9))
    # Le chapeau est sa tête, et le culot le bout de son ventre.
    parts.append(tourne([(0.205, 0.17), (0.235, 0.20), (0.225, 0.29), (0.15, 0.40), (0.05, 0.45), (0.0, 0.45)], "or", n=14, at=tuple(c)))
    parts.append(tourne([(0.0, -0.36), (0.07, -0.34), (0.145, -0.23), (0.15, -0.20)], "or", n=12, at=tuple(c)))
    for x in (-1, 1):
        parts.append(boule(c + V((0.085 * x, 0.185, 0.29)), (0.045, 0.04, 0.05), None, NIGHT, 8, 6))
        parts.append(pipe([c + V((0.09 * x, 0.04, 0.38)), c + V((0.17 * x, 0.12, 0.54)), c + V((0.32 * x, 0.16, 0.56))], [0.022, 0.018, 0.010], "or", sides=5, fine=2))
        # Un élytre de chaque côté, qui s'écarte vers le bas.
        rows = []
        for i in range(9):
            t = i / 8
            r = math.sin(math.pi * (0.10 + 0.90 * t)) ** 0.7 if t < 1 else 0.0
            out = 0.225 + 0.16 * t
            rows.append([c + V((x * (out + 0.115 * r * math.sin(math.pi * j / 6)), -0.215 * r * math.cos(math.pi * j / 6), 0.20 - 0.66 * t)) for j in range(7)])
        bm = bmesh.new()
        layer = bm.loops.layers.uv.new("UVMap")
        for name, flip in (("elytre", x > 0), ("dedans", x < 0)):
            # Le dedans, un cheveu plus près de la lumière.
            vs = [[bm.verts.new(p - V((x * 0.02 * (name == "dedans"), 0, 0))) for p in r] for r in rows]
            for i in range(8):
                for j in range(6):
                    q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                    q = q[::-1] if flip else q
                    if i == 7:
                        q = [w for w in q if w != (8, j + 1)]
                    f = bm.faces.new([vs[a_][b_] for a_, b_ in q])
                    for l, (a_, b_) in zip(f.loops, q):
                        l[layer].uv = k.A.uv(name, a_ / 8, abs(b_ / 3 - 1))
        parts.append(brut(bm))
    fin("lampe_scarabee", [group("Lampe", parts), group("Lueur", lights)], 0.4, 0.36)


def brasier():
    """Au milieu de la place : un cercle d'orgues, et la lave qui mijote dedans."""
    debut("brasier")
    basalte("basalte", 48, 64)
    pierre("dessus", "8a7f8e", "6e6370", "a097a4", 40, 40, 6)
    a = zone("or", 32, 12, OR)
    a.put(a.y < 3, OR3)
    a.put(a.y > 9, OR2)
    parts, dice = [], random.Random(7)
    n = 14
    r = 1.72
    size = r * math.sin(math.pi / n) / math.cos(math.pi / 6) * 1.02
    for i in range(n):
        a = TAU * i / n
        o = tourne([(size, -0.2), (size, 0.60 + 0.16 * (i % 2) + 0.05), (size - 0.05, 0.66 + 0.16 * (i % 2) + 0.05), (0.0, 0.66 + 0.16 * (i % 2) + 0.05)], None, n=6, at=(r * math.sin(a), r * math.cos(a), 0), flat=True, start=a + math.pi / 6)
        parts.append(habille(o, "basalte", i, top="dessus"))
    # La lave et ses bulles bougent (shaders/lave_vive.gdshader) : la couleur des sommets dit laquelle est quoi, l'image son pied.
    bm = bmesh.new()
    kinds, feet = bm.loops.layers.float_color.new("Color"), bm.loops.layers.uv.new("UVMap")
    def skin(rings, at, kind):
        rows = [[bm.verts.new(p) for p in ring] for ring in rings]
        faces = [(rows[k_][i], rows[k_][(i + 1) % len(rows[k_])], rows[k_ + 1][(i + 1) % len(rows[k_])], rows[k_ + 1][i]) for k_ in range(len(rows) - 1) for i in range(len(rows[k_]))]
        faces += [(rows[-1][i], rows[-1][(i + 1) % len(rows[-1])], tip) for tip in [bm.verts.new(at[1])] for i in range(len(rows[-1]))]
        for vs in faces:
            f = bm.faces.new(vs)
            f.smooth = True
            for l in f.loops:
                l[kinds] = kind
                # L'export retourne les images de haut en bas ; Godot regarde vers -Z.
                l[feet].uv = (at[0][0], 1 + at[0][1])
    circle = lambda x, y, z, q, n: [(x + q * math.cos(TAU * i / n), y + q * math.sin(TAU * i / n), z) for i in range(n)]
    skin([circle(0, 0, 0.56, q, 28) for q in (1.60, 1.25, 0.88, 0.48)], ((0, 0), (0, 0, 0.56)), (0, 0, 0, 1))
    for k_, (x, y, r_) in enumerate(((0.58, 0.42, 0.42), (-0.66, 0.18, 0.33), (-0.05, -0.78, 0.37), (0.92, -0.50, 0.22), (-0.36, 0.94, 0.25), (0.02, 0.06, 0.18))):
        skin([circle(x, y, 0.55 + r_ * math.sin(t), r_ * math.cos(t), 14) for t in (0.0, 0.35, 0.75, 1.15)], ((x, y), (x, y, 0.55 + r_)), (1, (k_ * 0.37) % 1, r_ / 0.5, 1))
    mesh = bpy.data.meshes.new("Lave")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    mesh.color_attributes.active_color = mesh.color_attributes["Color"]
    mesh.color_attributes.render_color_index = 0
    hot = bpy.data.materials.new("lave")
    hot.use_nodes = True
    mesh.materials.append(hot)
    lava = bpy.data.objects.new("Lave", mesh)
    bpy.context.collection.objects.link(lava)
    fin("brasier", [group("Brasier", parts)], 0.4, 0.38, vifs=[lava])


# --- La porte de la zone, et sa muraille ------------------------------------------------------------------

## La porte : demi-largeur, hauteur où l'arrondi commence, hauteur de l'arrondi ; la plaque et la clé dedans.
LARGE, DROIT, ROND = 1.95, 2.45, 1.85
PLAQUE = (0.74, 1.26, 2.02)
CLE = 1.42


def empreinte(w, h):
    """La silhouette exacte de la clé scarabée, tracée depuis son modèle, dans une image de w sur h pixels à la même échelle."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, "objets", "cle_scarabees.glb"))
    y, x = np.mgrid[0:h, 0:w]
    hit = np.zeros((h, w), bool)
    fine = FINE * 1.6 * CLE
    for o in [o for o in bpy.data.objects if o not in before]:
        if o.type == "MESH":
            pts = [o.matrix_world @ v.co for v in o.data.vertices]
            flat = [(w / 2 - p.x * fine, h / 2 - (p.z - 0.02) * fine) for p in pts]
            o.data.calc_loop_triangles()
            for t in o.data.loop_triangles:
                a, b_, c = (flat[i] for i in t.vertices)
                d = (b_[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b_[1] - a[1])
                if abs(d) < 1e-6:
                    continue
                e0 = ((b_[0] - a[0]) * (y + 0.5 - a[1]) - (x + 0.5 - a[0]) * (b_[1] - a[1])) / d
                e1 = ((x + 0.5 - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (y + 0.5 - a[1])) / d
                hit |= (e0 >= 0) & (e1 >= 0) & (e0 + e1 <= 1)
        bpy.data.objects.remove(o)
    return hit


def porte_zone():
    """La grande porte du volcan : un scarabée géant, celui de la clé. Ses deux élytres sont les battants ; sur la plaque
    d'or, l'empreinte de la clé ; l'arche porte son corselet, sa tête, et la braise entre ses pattes."""
    # Les battants, à part : le jeu les fait tourner (portes.gd).
    debut("porte_volcan")
    w, h = int(LARGE * FINE * 1.6), int((DROIT + ROND + 0.4) * FINE * 1.6)
    a = zone("elytre", w, h, VERT)
    for x in (0.24, 0.44, 0.64, 0.82):
        a.put(np.abs(a.x / w - x) < 0.022, VERT2)
    a.put((np.abs(a.x / w - 0.54) < 0.036) & (a.y > h * 0.13) & (a.y < h * 0.36), VERT3)
    a.put((np.abs(a.x / w - 0.54) < 0.036) & (a.y > h * 0.385) & (a.y < h * 0.42), VERT3)
    a = zone("or", 64, 14, OR)
    a.put(a.y < 4, OR3)
    a.put(a.y > 10, OR2)
    pw, ph = int(PLAQUE[0] * 2 * FINE * 1.6), int(PLAQUE[1] * 2 * FINE * 1.6)
    a = zone("plaque", pw, ph, OR)
    edge = np.maximum(np.abs(a.x + 0.5 - pw / 2) - pw / 2, np.abs(a.y + 0.5 - ph / 2) - ph / 2)
    a.put(edge > -6, OR2)
    a.put(edge > -3, OR3)
    flecks(a, OR3, 26, 4, (2, 5), 1, False, edge < -8)
    hole = empreinte(pw, ph)
    wide = hole.copy()
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        wide |= np.roll(hole, (dy, dx), (0, 1))
    a.put(np.roll(wide, 1, 0) | wide, "7a4a1c")
    a.put(hole, "2a1a20")
    a.put(hole & ~np.roll(hole, 2, 0), "120a10")
    zone("tranche", 8, 8, OR2)
    zone("jour", 8, 8, "2a2230")
    # Un rien plus petit que l'arc, dont les pierres sont droites.
    wide_, round_ = LARGE - 0.035, ROND - 0.035
    leaves = []
    for side, name in ((-1, "Gauche"), (1, "Droite")):
        parts = []
        nz, nx = 12, 7
        zs = [-0.30 + (DROIT + 0.30) * i / 5 for i in range(6)] + [DROIT + round_ * math.sin(math.pi / 2 * i / 7) for i in range(1, 8)]
        width = lambda z: wide_ * math.sqrt(max(0.0, 1 - (max(0.0, z - DROIT) / round_) ** 2))
        for face in (1, -1):
            bm = bmesh.new()
            layer = bm.loops.layers.uv.new("UVMap")
            vs = []
            for z in zs:
                row = []
                for j in range(nx + 1):
                    u = j / nx
                    puff = 0.10 + 0.24 * math.sin(math.pi * min(1.0, 0.16 + 0.84 * (1 - u))) ** 0.8 * min(1.0, width(z) / 1.0)
                    if z == zs[-1]:
                        puff = 0.10
                    row.append((bm.verts.new((side * u * width(z), face * puff, z)), u * width(z) / LARGE, 1 - (z + 0.30) / (DROIT + ROND + 0.30)))
                vs.append(row)
            for i in range(len(zs) - 1):
                for j in range(nx):
                    q = [vs[i][j], vs[i][j + 1], vs[i + 1][j + 1], vs[i + 1][j]]
                    q = q if side * face > 0 else q[::-1]
                    if i == len(zs) - 2:
                        pts = {tuple(round(c, 5) for c in v[0].co) for v in q}
                        if len(pts) < 3:
                            continue
                        if len(pts) == 3:
                            q = [v for n_, v in enumerate(q) if tuple(round(c, 5) for c in v[0].co) not in {tuple(round(c, 5) for c in w_[0].co) for w_ in q[:n_]}]
                    f = bm.faces.new([v[0] for v in q])
                    for l, v in zip(f.loops, q):
                        l[layer].uv = k.A.uv("elytre", v[1], v[2])
            o = brut(bm)
            if (o.data.polygons[0].normal.y > 0) != (face > 0):
                o.data.flip_normals()
            parts.append(o)
        # Le filet d'or tout autour, d'une seule traite, qui ferme aussi l'épaisseur.
        border = [V((side * 0.07, 0, z)) for z in (-0.30, 1.0, DROIT, DROIT + round_ - 0.06)]
        border += [V((side * (wide_ - 0.07) * math.cos(t), 0, DROIT + (round_ - 0.07) * math.sin(t))) for t in [math.pi / 2 * (1 - i / 9) for i in range(1, 10)]]
        border += [V((side * (wide_ - 0.07), 0, z)) for z in (1.0, -0.30)]
        rings = []
        for i, p in enumerate(border):
            d = (border[min(i + 1, len(border) - 1)] - border[max(i - 1, 0)]).normalized()
            across = V((d.z, 0, -d.x))
            rings.append([p + across * x + V((0, y, 0)) for x, y in ((-0.069, -0.27), (0.069, -0.27), (0.069, 0.27), (-0.069, 0.27))])
        parts.append(sheet(rings, "or", flat=True, vs=[0, 0.3, 0.6, 1, 0.5]))
        # La moitié de la plaque, sur chaque face.
        for face in (1, -1):
            o = bloc((PLAQUE[0], 0.10, PLAQUE[1] * 2), 0.0)
            layer = o.data.uv_layers.new(name="UVMap")
            o.data.materials.clear()
            o.data.materials.append(k.A.mat)
            for p in o.data.polygons:
                front = p.normal.y * face > 0.9
                for l in p.loop_indices:
                    q = o.data.vertices[o.data.loops[l].vertex_index].co
                    x = (q.x + side * PLAQUE[0] / 2) / PLAQUE[0]
                    layer.data[l].uv = k.A.uv("plaque", 0.5 - 0.5 * x * face, 0.5 - q.z / (2 * PLAQUE[1])) if front else k.A.uv("tranche", 0.5, 0.5)
            parts.append(pose(o, (side * PLAQUE[0] / 2, face * 0.345, PLAQUE[2])))
        # Une âme sombre, plus large que l'arc et cachée dans ses pierres : aucun jour autour du battant.
        arc = [math.pi / 2 * i / 9 for i in range(10)]
        rim = [(0, -0.30), (side * (LARGE + 0.12), -0.30)] + [(side * (LARGE + 0.12) * math.cos(t), DROIT + (ROND + 0.12) * math.sin(t)) for t in arc[:-1]] + [(0, DROIT + ROND + 0.12)]
        bm = bmesh.new()
        rows = [[bm.verts.new((x, y, z)) for x, z in rim] for y in (-0.08, 0.08)]
        for j in range(len(rim)):
            bm.faces.new((rows[0][j], rows[0][(j + 1) % len(rim)], rows[1][(j + 1) % len(rim)], rows[1][j]))
        bm.faces.new(rows[0][::-1])
        bm.faces.new(rows[1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        parts.append(habille(s.obj(bm, "ffffff", True), "jour"))
        leaves.append(group(name, parts, (side * LARGE, 0, 0)))
    fin("porte_volcan", leaves, 0.4, 0.30)

    debut("arche_volcan")
    basalte("basalte", 48, 96)
    pierre("dessus", "7d7280", "685d6b", "928796", 40, 40, 6)
    appareil("pilier", 128, 128, ("5a505b", "6a5f6b", "4d444f"), "2a232b", 17, 4, (18, 30))
    a = zone("or", 64, 14, OR)
    a.put(a.y < 4, OR3)
    a.put(a.y > 10, OR2)
    a = zone("corselet", 128, 40, VERT)
    a.put((a.y < 6) | (a.y > 33), OR)
    a.put((a.y == 6) | (a.y == 33), OR2)
    a.put((a.y > 11) & (a.y < 16) & (np.abs(a.x % 64 - 22) < 11), VERT3)
    a = zone("tete", 96, 36, OR)
    a.put(a.y < 8, OR3)
    a.put(a.y > 28, OR2)
    a = zone("braise", 32, 24, LAVA)
    a.put((a.x + a.y * 2) % 16 < 5, HOT)
    zone("sombre", 8, 8, "2a2230")
    parts, lights = [], []
    for side in (-1, 1):
        px = side * (LARGE + 0.03 + 0.46)
        parts.append(pose(habille(bloc((0.92, 0.98, 3.30), 0.03), "pilier", 2 + side, top="dessus"), (px, 0, 1.25)))
        parts.append(pose(habille(bloc((1.12, 1.18, 0.62), 0.05), "basalte", 5 + side, top="dessus"), (px + 0.09 * side, 0, 0.0)))
        parts += orgues((px + 0.80 * side, 0.0, -0.4), [(0, 0.26, 0.40, 2.75), (0.05 * side, -0.42, 0.38, 2.05), (0.62 * side, 0.02, 0.34, 1.35)])
        # Deux pattes d'or s'agrippent de chaque côté.
        for z, out, down in ((2.70, 1.25, 0.95), (1.55, 1.32, 1.05)):
            root = V((px + 0.20 * side, 0.0, z))
            parts.append(pipe([root, root + V(((out * 0.55 + 0.18) * side, 0, 0.62)), root + V(((out + 0.18) * side, 0, 0.30)), root + V(((out + 0.34) * side, 0, -down))], [0.17, 0.18, 0.14, 0.03], "or", sides=8, fine=4))
    # L'arc : ses pierres se suivent, et le battant s'arrondit juste dessous.
    n = 11
    for i in range(n):
        q = []
        for a_ in (math.pi * i / n, math.pi * (i + 1) / n):
            q.append([((LARGE + 0.03 + e) * math.cos(a_), DROIT + 0.02 + (ROND + 0.03 + e * 0.95) * math.sin(a_)) for e in (0.0, 0.92 - 0.30 * math.sin(a_) ** 2)])
        ring = [q[0][0], q[0][1], q[1][1], q[1][0]]
        bm = bmesh.new()
        rows = [[bm.verts.new((x, y, z)) for x, z in ring] for y in (-0.49, 0.49)]
        for j in range(4):
            bm.faces.new((rows[0][j], rows[0][(j + 1) % 4], rows[1][(j + 1) % 4], rows[1][j]))
        bm.faces.new(rows[0][::-1])
        bm.faces.new(rows[1])
        parts.append(habille(s.obj(bm, "ffffff", True), "dessus" if i % 2 else "basalte", i))
    top = DROIT + ROND + 0.62
    body = tourne([(0.98, -0.42), (1.02, -0.30), (1.0, 0.05), (0.82, 0.34), (0.72, 0.42), (0.0, 0.42)], "corselet", n=28)
    body.data.transform(Matrix.Diagonal((1.42, 0.72, 1.15, 1)))
    parts.append(pose(body, (0, 0, top + 0.16)))
    head = tourne([(0.80, 0.0), (0.92, 0.18), (0.86, 0.52), (0.55, 0.86), (0.0, 1.0)], "tete", n=22)
    head.data.transform(Matrix.Diagonal((0.86, 0.56, 0.82, 1)))
    parts.append(pose(head, (0, 0, top + 0.62)))
    for y in (-1, 1):
        for x in (-0.34, 0.34):
            parts.append(boule((x, 0.44 * y, top + 0.98), (0.145, 0.10, 0.165), "sombre", u=12, v=8))
            parts.append(boule((x + 0.045 * y, 0.535 * y, top + 1.04), (0.040, 0.02, 0.045), None, "fff9ea", 8, 5))
    for side in (-1, 1):
        parts.append(pipe([(1.22 * side, 0, top + 0.20), (1.95 * side, 0, top + 0.75), (1.72 * side, 0, top + 1.70), (0.95 * side, 0, top + 2.12), (0.36 * side, 0, top + 2.02)], [0.20, 0.21, 0.18, 0.15, 0.07], "or", sides=8, fine=4))
    gem = boule((0, 0, top + 2.06), (0.42, 0.36, 0.46), "braise", u=8, v=6)
    for p in gem.data.polygons:
        p.use_smooth = False
    lights.append(gem)
    fin("arche_volcan", [group("Arche", parts), group("Lueur", lights)], 0.6, 0.38)


def muraille():
    """Les colonnes de la muraille, que le jeu serre l'une contre l'autre le long de la frontière (muraille.gd) : une nue, une
    veinée de lave, et l'éboulis du pied. Leur sommet est à zéro : le jeu les enfonce plus ou moins."""
    debut("muraille_volcan")
    a = basalte("basalte", 128, 200, 4)
    # Six pans : une arête claire et une ombre à chacun.
    for i in range(6):
        x = round(i * 128 / 6)
        a.put(a.x == x, "857a88")
        a.put(a.x == x - 1, "332b36")
    a.put(a.y < 5, "8f8492")
    a.put((a.y > 60) & (a.y < 62), "332b36")
    a.put((a.y > 128) & (a.y < 130), "332b36")
    b_ = zone("lave", 128, 200, "5a505b")
    b_.px[:] = a.px
    fissures(b_, [(12, 40, 1.4), (55, 70, 1.5), (98, 30, 1.6), (76, 120, 1.4)], 6, n=12, step=7, spread=0.6)
    pierre("dessus", "8a7f8e", "6e6370", "a097a4", 56, 56, 6)
    basalte("eclat", 48, 48, 9)
    made = []
    for name, art in (("Nue", "basalte"), ("Lave", "lave")):
        o = tourne([(0.66, -6.0), (0.66, -0.09), (0.57, 0.0)], art, n=6, flat=True, start=math.pi / 6)
        lid = tourne([(0.57, 0.0), (0.0, 0.0)], None, n=6, flat=True, start=math.pi / 6)
        made.append(group(name, [o, habille(lid, "dessus", 1)]))
    bits = []
    for i, (x, y, r) in enumerate(((-0.35, 0.10, 0.34), (0.28, -0.02, 0.27), (0.02, 0.36, 0.20))):
        bits.append(pose(habille(s.obj(roche(r, i), "ffffff", True), "eclat", i, top="dessus"), (x, y, r * 0.35)))
    made.append(group("Eboulis", bits))
    fin("muraille_volcan", made, 0.3, 0.25)


# --- Le Bain-Marie -----------------------------------------------------------------------------------------

BASINS = [
    # x, y (vers le fond), rayon, hauteur du bord au-dessus du lac : la grande vasque, puis on monte en tournant.
    (0.0, -1.2, 4.3, 0.55), (1.7, 0.7, 2.9, 1.35), (-1.0, 1.7, 2.35, 2.15), (0.7, 2.9, 1.75, 2.95),
    (-5.2, 0.2, 1.7, 0.45), (5.2, -2.8, 1.45, 0.42), (4.3, 3.3, 1.75, 0.80), (-3.5, 3.9, 1.65, 1.15),
    (0.4, -10.1, 1.15, 0.42), (-1.1, -7.0, 1.2, 0.42)]


def lobes(k, a):
    """Le contour d'une vasque : un rond qui ondule."""
    return 1 + 0.070 * math.sin(3 * a + k * 1.7) + 0.045 * math.sin(5 * a - k * 2.3) + 0.018 * math.sin(13 * a + k)


def retrait(i, z):
    """De combien le mur de la vasque i est en retrait de sa lèvre, à la hauteur z : elle s'évase vers le haut."""
    high = BASINS[i][3]
    return min(0.42, 0.22 * BASINS[i][2]) * float(np.interp(z, (0.05, high * 0.55, high - 0.12), (1.10, 0.55, 0.10)))


def bord(i, a):
    """Jusqu'où va la vasque i dans la direction a, et si le mur d'une vasque plus haute l'arrête : sa lèvre y entre d'un doigt."""
    cx, cy, r, high = BASINS[i]
    way = V((math.cos(a), math.sin(a)))
    free = far = r * lobes(i, a)
    for j, (x, y, q, h) in enumerate(BASINS):
        if h > high:
            for n in range(1, 121):
                off = V((cx, cy)) + way * free * n / 120 - V((x, y))
                if off.length < q * lobes(j, math.atan2(off.y, off.x)) - retrait(j, high) - 0.05:
                    far = min(far, free * n / 120)
                    break
    return far, far < free


def bath():
    """Le cœur du Bain-Marie : des vasques de calcaire en escalier, pleines à ras bord. Chacune s'arrête au mur de la
    suivante : aucune n'en traverse une autre. Les coulées sont peintes dans la pierre."""
    debut("bain_marie")
    a = zone("calcaire", 256, 64, "efdcb8")
    dice = random.Random(4)
    for y0, y1, tone in ((0, 9, "fffaf0"), (9, 26, "f6e8cb"), (26, 44, "e8cfa4"), (44, 56, "cfae82"), (56, 64, "8fa89c")):
        a.put((a.y + 2.0 * np.sin(a.x * 0.19) + 1.2 * np.sin(a.x * 0.41 + 1) >= y0) & (a.y < 64), tone)
    for i in range(40):
        x, y, l = dice.randrange(256), dice.randrange(4, 24), dice.randint(8, 26)
        a.put((np.abs(a.x - x) < 1.6 * (1 - (a.y - y) / l)) & (a.y >= y) & (a.y < y + l), ("fffaf0", "d9bd8e")[i % 2])
    zone("levre", 16, 8, "fffdf6")
    a = zone("eau", 128, 128, "7fdfe0")
    for i in range(34):
        x, y, r = dice.randrange(128), dice.randrange(128), dice.uniform(3, 9)
        a.put((np.abs(np.hypot(a.x - x, (a.y - y) * 1.2) - r) < 0.8) & ((a.x + i) % 9 < 6), ("b8f2ee", "63cdd2")[i % 2])
    parts, waters = [], []
    n = 40
    for i, (cx, cy, r, high) in enumerate(BASINS):
        edge_ = [bord(i, TAU * j / n) for j in range(n)]
        # Là où elle est arrêtée, son mur descend droit, caché dans l'autre.
        ring = lambda inset, z, wall=False: [V((cx + (far - inset * (0 if wall and cut else 1)) * math.cos(TAU * j / n), cy + (far - inset * (0 if wall and cut else 1)) * math.sin(TAU * j / n), z)) for j, (far, cut) in enumerate(edge_)]
        flare = min(0.42, 0.22 * r)
        vs = [abs((4 * j / n) % 2 - 1) for j in range(n + 1)]
        def skin_(rows, name, us):
            """Le tour court dans la largeur de l'image, la hauteur dans sa hauteur."""
            bm = bmesh.new()
            layer = bm.loops.layers.uv.new("UVMap")
            made = [[bm.verts.new(p) for p in row] for row in rows]
            for x, (p, q) in enumerate(zip(made, made[1:])):
                for j in range(n):
                    m = (j + 1) % n
                    f = bm.faces.new((p[j], p[m], q[m], q[j]))
                    for l, uv in zip(f.loops, ((vs[j], us[x]), (vs[j + 1], us[x]), (vs[j + 1], us[x + 1]), (vs[j], us[x + 1]))):
                        l[layer].uv = k.A.uv(name, *uv)
            return brut(bm, name == "calcaire")
        parts.append(skin_([ring(flare * 1.35, -2.6, True), ring(flare * 1.10, 0.05, True), ring(flare * 0.55, high * 0.55, True), ring(flare * 0.10, high - 0.12, True)], "calcaire", [1.0, 0.86, 0.45, 0.0]))
        parts.append(skin_([ring(flare * 0.10, high - 0.12, True), ring(-0.02, high - 0.06), ring(0.02, high + 0.01), ring(0.14, high + 0.01), ring(0.22, high - 0.07), ring(0.26, high - 0.20)], "levre", [0, 0.2, 0.4, 0.6, 0.8, 1]))
        bm = bmesh.new()
        layer = bm.loops.layers.uv.new("UVMap")
        hub = bm.verts.new((cx, cy, high - 0.05))
        edge = [bm.verts.new(p) for p in ring(0.20, high - 0.05)]
        for j in range(n):
            f = bm.faces.new((edge[j], edge[(j + 1) % n], hub))
            for l in f.loops:
                p = l.vert.co
                l[layer].uv = k.A.uv("eau", 0.5 + (p.x - cx) / 9.4, 0.5 + (p.y - cy) / 9.4)
        waters.append(brut(bm, True))
    rock_ = group("Roche", parts)
    fin("bain_marie", [rock_, s.group("Eau", waters)], 0.5, 0.30, bright=("Eau",))


# --- Le phénix et le haut pays ---------------------------------------------------------------------

def rock(at, size, color, seed=0, turn=None):
    """Un caillou taillé en facettes."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1)
    for w in bm.verts:
        p = w.co * (1 + 0.32 * noise.noise(w.co * 1.7 + Vector((seed * 3.1, seed, 0))))
        p = Vector((p.x * size[0], p.y * size[1], p.z * size[2]))
        w.co = (turn @ p if turn else p) + Vector(at)
    return obj(bm, color, True)


def egg_point(a, k, r):
    """Surface d'un œuf debout."""
    s = math.sin(k)
    return Vector((math.sin(a) * r[0] * math.cos(k) * (1 - 0.16 * s), math.cos(a) * r[1] * math.cos(k) * (1 - 0.16 * s), r[2] * s))


def plume(base, out, long, wide, tones, bend=0.5, turn=0.0):
    """Une plume de phénix : trois flammes l'une dans l'autre, autour d'une tige. Elle part vers « out » et se recourbe vers le haut."""
    base, out = Vector(base), Vector(out).normalized()
    side = out.cross(Vector((0, 0, 1))).normalized()
    over = side.cross(out)
    side = (side * math.cos(turn) + over * math.sin(turn)).normalized()
    over = side.cross(out)
    line = lambda t: base + out * long * t + over * long * bend * t * t
    parts = []
    for k, (tone, size, start) in enumerate(tones):
        def at(u, v, size=size, start=start, k=k):
            t = start + (1 - start) * (0.5 + 0.5 * size) * v if k else v
            w = wide * size * math.sin(math.pi * min(1, 0.12 + 0.88 * v) ** 1.35) ** 0.8
            return line(t) + side * w * (u * 2 - 1) + over * (0.010 * k + 0.35 * w * abs(u * 2 - 1))
        parts.append(patch(at, tone, 4, 8))
        parts.append(patch(lambda u, v, at=at: at(1 - u, v) - over * 0.006, tone, 4, 8))
    parts.append(tube([line(t / 6) + over * 0.012 for t in range(6)], [0.018, 0.016, 0.013, 0.010, 0.007, 0.003], "ffe9c4", sides=4))
    return parts


def nest():
    """Le nid : des branches brûlées tressées en couronne, un lit de duvet, des braises, et trois grandes plumes de la mère."""
    reset()
    dice = random.Random(9)
    bark = ["3d2a2c", "5b3a30", "774b35", "93603f", "4a3230"]
    parts = [lathe([(0.0, 0.06), (0.42, 0.07), (0.66, 0.20), (0.80, 0.40), (0.84, 0.40), (0.80, 0.12), (0.5, 0.0), (0.0, 0.0)], (0, 0, 0), "33232a", None, 22)]
    # Chaque branche fait un bout du tour, passe dessus, passe dessous, et sort un peu.
    for layer in range(6):
        for k in range(9):
            a = math.tau * (k + 0.37 * layer) / 9 + 0.12 * dice.random()
            span, thick = 1.0 + 0.7 * dice.random(), 0.036 + 0.022 * dice.random()
            r, z = 0.70 + 0.042 * layer, 0.06 + 0.072 * layer
            wave, way = dice.random() * 6.0, 1 if (k + layer) % 2 else -1
            line = []
            for i in range(10):
                t = i / 9
                b = a + way * span * (t - 0.5)
                kick = max(0.0, abs(t - 0.5) - 0.36)
                line.append(Vector((math.cos(b), math.sin(b), 0)) * (r + 0.05 * math.sin(t * 7 + wave) + 1.0 * kick) + Vector((0, 0, z + 0.05 * math.sin(t * 9 + wave * 2) + 0.55 * kick * dice.random())))
            tone = bark[dice.randrange(5)]
            parts.append(tube(line, [thick * (0.45 + 0.75 * math.sin(math.pi * min(0.93, 0.12 + i / 9))) for i in range(10)], tone, sides=6))
    # Le duvet : de petites plumes couchées en rosace, du bord vers le creux.
    for ring, (r, n, z, tones) in enumerate((((0.70), 15, 0.33, ("e9d3b4", "d8b890")), ((0.52), 12, 0.21, ("fff0d4", "e9d3b4")), ((0.32), 8, 0.15, ("fff7e6", "ffe3b0")))):
        for k in range(n):
            a = math.tau * (k + 0.5 * ring) / n + 0.1 * dice.random()
            way = Vector((math.cos(a), math.sin(a), 0))
            tone = tones[k % 2]
            parts += plume(way * (r - 0.26) + Vector((0, 0, z - 0.09)), way + Vector((0, 0, 0.42)), 0.34, 0.125, [(tone, 1.0, 0.0)], 0.25)
    for k in range(11):
        a = math.tau * k / 11 + 0.3 * dice.random()
        r = 0.80 + 0.12 * dice.random()
        parts.append(rock((r * math.cos(a), r * math.sin(a), 0.44 + 0.03 * dice.random()), (0.060, 0.052, 0.048), (LAVA, HOT, "ff5a2a")[k % 3], k))
    for a, long, turn in ((0.75, 1.02, 0.35), (1.25, 0.82, -0.2), (3.75, 0.92, -0.3)):
        way = Vector((math.cos(a), math.sin(a), 0))
        parts += plume(way * 0.66 + Vector((0, 0, 0.34)), way + Vector((0, 0, 0.75)), long, 0.17, [("a81f33", 1.0, 0.0), ("ee5a28", 0.68, 0.30), ("ffc044", 0.40, 0.52), ("5a1540", 0.17, 0.72)], 0.42, turn)
    s.group("Nid", parts)
    export("nid.glb")


def egg():
    """L'œuf de phénix : un cœur de braise sous six rangs de plumes en flammes, du grenat au pied jusqu'à l'or à la pointe."""
    reset()
    r = (0.30, 0.30, 0.40)
    parts = [patch(lambda u, v: egg_point(math.tau * u, -math.pi / 2 + math.pi * v, tuple(x * 0.955 for x in r)), "ffd25a", 22, 14)]
    rows = [("6a1a34", "8f2238"), ("9c2036", "c63230"), ("cf3a2c", "f06a2c"), ("ee6a28", "ff9a38"), ("ff9c30", "ffc858"), ("ffc64a", "fff0b0")]
    for row, tones in enumerate(rows):
        low, long, n = -1.42 + 0.44 * row, 0.86 if row < 5 else 0.66, (7, 9, 10, 10, 9, 6)[row]
        for k in range(n):
            mid = math.tau * (k + 0.5 * (row % 2)) / n
            for layer, tone in enumerate(tones):
                def at(u, v, layer=layer):
                    x, small = u * 2 - 1, (1.0, 0.50)[layer]
                    # Large au tiers, pointue au bout ; l'arête du milieu ressort, et la pointe se décolle.
                    w = small * math.sin(math.pi * (0.20 + 0.80 * v) ** 0.8) ** 0.75
                    h = min(low + long * (v if layer == 0 else 0.14 + 0.66 * v), 1.5)
                    puff = 1.0 + 0.030 * (1 - 0.18 * row) + 0.050 * (1 - abs(x)) * (1 - 0.5 * v) + 0.045 * v * v + 0.014 * layer
                    return egg_point(mid + x * w * 0.56 * math.tau / n, h, tuple(q * puff * (0.965 if v == 0 and layer == 0 else 1.0) for q in r))
                parts.append(patch(at, tone, 4, 5))
    s.group("Oeuf", parts, (0, 0, 0))
    export("oeuf_phenix.glb")


def phenix():
    """Le petit phénix : tout rond, trois plumes sur la tête, une queue de comète."""
    reset()
    parts = [ball((0, 0, 0.30), (0.25, 0.27, 0.26), "f0702c", u=22, v=14)]
    parts.append(ball((0, 0.075, 0.26), (0.19, 0.21, 0.20), "ffc96a", u=18, v=12))
    parts.append(ball((0, 0.09, 0.56), (0.20, 0.19, 0.18), "f58a3c", u=20, v=14))
    for s in (-1, 1):
        parts.append(tube([(0.09 * s, 0.03, 0.10), (0.09 * s, 0.05, 0.02), (0.09 * s, 0.14, 0.012)], [0.024, 0.022, 0.016], "ffc93c", sides=6))
    parts.append(tube([(0, 0.255, 0.555), (0, 0.325, 0.535), (0, 0.350, 0.505)], [0.046, 0.030, 0.004], "ffc93c", sides=7))
    for k, (x, lean) in enumerate(((-0.05, -0.45), (0.0, 0.0), (0.05, 0.45))):
        up = Vector((math.sin(lean), -0.25, math.cos(lean))).normalized()
        a = Vector((x, 0.06, 0.70))
        parts.append(tube([a, a + up * 0.11, a + up * 0.20, a + up * (0.30 if k == 1 else 0.24)], [0.020, 0.046, 0.034, 0.003], ("e2542a", HOT, "e2542a")[k], sides=6, squash=0.5))
    for k in range(5):
        a = (k - 2) * 0.32
        out = Vector((math.sin(a), -math.cos(a), 0.55)).normalized()
        b = Vector((0, -0.20, 0.30))
        parts.append(tube([b, b + out * 0.22, b + out * 0.42, b + out * 0.60 + Vector((0, 0, 0.06))], [0.030, 0.062, 0.050, 0.004], ("c9312a", "ffa62e", HOT, "ffa62e", "c9312a")[k], sides=6, squash=0.4))
    visage("phenix", s.group("Corps", parts), (0, 0.09, 0.56), (0.20, 0.19, 0.18), {"at": (52, -14), "cheeks": {"ffd98a": (82, 26)}}, 600.0)
    for s, name in ((-1, "AileG"), (1, "AileD")):
        parts = []
        root = Vector((0.20 * s, 0.02, 0.40))
        for k in range(4):
            a = 0.10 + 0.34 * k
            out = Vector((math.cos(a) * s, -0.35 * math.sin(a), -math.sin(a) * 0.75)).normalized()
            size = 0.52 - 0.07 * k
            parts.append(tube([root, root + out * size * 0.45, root + out * size * 0.8, root + out * size], [0.050, 0.070, 0.050, 0.004], ("ffd257", "ffa62e", "f0702c", "c9312a")[k], sides=7, squash=0.35))
        s.group(name, parts, tuple(root))
    export("phenix.glb")



def cloud():
    """Le nuage de la Théière : un vrai cumulus, dont les bourgeons sont fondus en une seule masse ; plat là où l'on marche."""
    import bpy
    reset()
    dice = random.Random(12)
    puffs = []
    for i in range(17):
        a = math.tau * i / 17 + 0.1 * dice.random()
        # Plus bas vers le geyser (le fond, +Y ici) : c'est par là qu'on arrive.
        low = 0.55 * max(0.0, math.sin(a)) ** 6
        s = 1.35 + 0.85 * dice.random()
        puffs.append(((5.7 * math.cos(a), 5.7 * math.sin(a), 0.42 - s * 0.62 - low), s))
    for i in range(20):
        a, out = i * 2.4, 5.2 * math.sqrt((i + 0.5) / 20)
        puffs.append(((out * math.cos(a), out * math.sin(a), -1.55 - 0.5 * dice.random()), 1.7 + 0.5 * dice.random()))
    for i in range(12):
        a, out = i * 2.4 + 1.0, 3.6 * math.sqrt((i + 0.5) / 12)
        puffs.append(((out * math.cos(a) + 0.5, out * math.sin(a), -2.9 - 0.9 * dice.random()), 1.5 + 0.7 * dice.random()))
    for x, y, z, s in ((0.8, 0.2, -4.4, 1.3), (-0.9, 0.9, -4.2, 1.0), (1.5, -0.5, -5.2, 0.7),
                       (4.9, 2.9, 0.4, 2.1), (3.9, 4.3, 1.2, 1.6), (5.6, 3.5, 2.2, 1.6), (4.6, 4.3, 3.2, 1.25), (5.3, 3.3, 4.1, 0.95), (6.6, 1.7, 0.9, 1.4),
                       (-5.6, 3.0, 0.3, 1.7), (-6.3, 2.0, 1.1, 1.15), (-5.2, 4.0, 1.3, 1.05),
                       (7.6, -0.6, -0.9, 1.3), (-7.6, 0.4, -1.0, 1.25), (8.6, 0.3, -1.4, 0.8), (-8.5, -0.5, -1.5, 0.75), (2.0, -7.4, -1.2, 1.0)):
        puffs.append(((x, y, z), s))
    parts = [ball(at, (s, s, s * 0.92), "ffffff", u=20, v=14) for at, s in puffs]
    o = s.group("Nuage", parts)
    for kind, values in (("REMESH", {"mode": "VOXEL", "voxel_size": 0.20}), ("SMOOTH", {"factor": 0.6, "iterations": 5}), ("DECIMATE", {"ratio": 0.22})):
        m = o.modifiers.new(kind, kind)
        for key, value in values.items():
            setattr(m, key, value)
        bpy.ops.object.modifier_apply(modifier=kind)
    for w in o.data.vertices:
        out = math.hypot(w.co.x, w.co.y)
        if out < 5.6 and w.co.z > -1.0:
            # On y marche : à peine bombé au bord.
            tower = min(math.hypot(w.co.x - x, w.co.y - y) - s for x, y, s in ((4.9, 3.6, 2.5), (-5.6, 3.2, 1.7)))
            flat = max(0.0, min(1.0, (5.6 - out) / 1.0)) * max(0.0, min(1.0, tower / 0.7))
            w.co.z += (0.03 * math.sin(w.co.x * 1.3) * math.cos(w.co.y * 1.7) - w.co.z) * flat
    for p in o.data.polygons:
        p.use_smooth = True
    print("nuage :", len(o.data.polygons), "triangles")
    export("nuage.glb")


ALL = {"maisons": maisons, "cabane": cabane, "forge": forge, "arche": arche, "lampe": lampe, "brasier": brasier,
    "porte": porte_zone, "muraille": muraille, "phenix": lambda: (nest(), egg(), phenix()), "bain": bath, "nuage": cloud}
if __name__ == "__main__":
    for wanted in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ALL:
        ALL[wanted]()
