"""Sculpte Byzzance, le village des abeilles, en matières peintes (batir.py) : des ruches de paille cousue coiffées de fleurs
renversées, le palais de la Reine et sa couronne, la porte en rayon de miel et sa muraille, la pompe à miel, le marché.
Le miel y est partout vivant (miel.py) : on voit au travers, il coule, il goutte.
Les fleurs qui poussent autour sont dans fleurs.py. À relancer depuis godot/ si un modèle change :
blender --background --python tools/byzzance.py [-- palais ruches arche porte muraille lampe pompe pots alveoles panneau]
L'avant regarde vers +Y ici, donc vers -Z dans Godot ; un mètre vaut un mètre."""
import math, os, random, sys
from mathutils import Vector, Matrix

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from miel import *
from scarabourg import porte, rond, brut
from scarabee import reset, rot
from visage import visage

OR, OR2, OR3 = "f7bd3e", "b9782a", "ffe38c"
BOIS, BOIS2, BOIS3 = "a06a40", "6b412c", "c08a56"
PRUNE, PRUNE2, ROSE, ROSE2, ROSE3 = "9c3a68", "6e2449", "f27db0", "c04a83", "ffd0e2"
ENCRE = "2a1f22"
## Les cases du grand rayon : l'arche, sa porte et la muraille ont la même maille (portes.gd s'y fie).
MAILLE = 0.43


# --- Matières communes ------------------------------------------------------------------------------

def commun(paille=True):
    if paille:
        paille_art()
    planches("bois", (BOIS, BOIS3, "8f5c38"), "4a2c20", 72, 40, 5, 3)
    planches("poutre", (BOIS2, "7c4e34"), "3e2418", 72, 14, 2, 5, False, False)
    a = zone("or", 32, 12, OR)
    a.put(a.y < 3, OR3)
    a.put(a.y > 9, OR2)
    a = zone("corde", 48, 8, "e8c98a")
    a.put((a.x + a.y) % 6 < 2, "a8824e")
    zone("noir", 8, 8, ENCRE)
    zone("lueur", 8, 8, "ffe08a")


def cire():
    """De quoi faire un rayon : la cire du bord, celle des murs, l'opercule, le fond et les pollens."""
    cire_art("cire", 48, 48, "f7c552", "dc9d34", "ffe79c")
    cire_art("cire_ombre", 32, 32, "d08f2e", "a86a1e", "e8ae4a", 4)
    cire_art("opercule", 32, 32, "ffe2a0", "f0c468", "fff4cf", 6)
    zone("fond", 8, 8, "7a3f16")
    for name, tint, light in (("pollen_rose", "f08cb8", "ffc4dc"), ("pollen_bleu", "7f8fe6", "b9c4ff"), ("pollen_jaune", "ff9f6b", "ffd0ac")):
        a = zone(name, 32, 32, tint)
        flecks(a, light, 40, 3, (1, 2), 2)
        flecks(a, mix(tint, "7a3f16", 0.35), 26, 5, (1, 2), 1)


def vitre_hexa(name="vitre", glow="ffc84a", w=30):
    """Un carreau à six pans : la lumière, un reflet en escalier, trois croisillons."""
    a = zone(name, w, w, mix(glow, "c2701e", 0.35))
    x, y = a.x + 0.5 - w / 2, a.y + 0.5 - w / 2
    a.put(np.hypot(x, y) < w * 0.40, glow)
    a.put((np.abs(x + y + w * 0.32) < 1.8) & (x < 0) & (y < 0), mix(glow, "ffffff", 0.75))
    for i in range(3):
        t = math.pi * i / 3 + math.pi / 2
        a.put(np.abs(x * math.sin(t) - y * math.cos(t)) < 1.1, BOIS2)
    return a


def fenetre(at, out, r, parts, lights, box=False, bloom="petit"):
    """Une fenêtre en alvéole, sa croisée allumée, et parfois sa jardinière."""
    at, out = V(at), V(out).normalized()
    turn = out.to_track_quat("Z", "Y").to_matrix()
    # Une pointe en haut : le repère de to_track_quat a déjà Y vers le ciel.
    glass = rond(at + out * 0.045, out, r * 0.98, "vitre", 6)
    glass.data.transform(Matrix.Translation(at) @ Matrix.Rotation(math.pi / 6, 4, out) @ Matrix.Translation(-at))
    lights.append(glass)
    parts.append(tourne([(r * 1.34, -0.30), (r * 1.34, 0.06), (r * 1.24, 0.11), (r * 1.04, 0.11), (r * 0.92, 0.04)], "poutre", n=6, at=tuple(at), turn=turn, wrap=6, flat=True))
    if box:
        side = V((0, 0, 1)).cross(out)
        low = at - V((0, 0, r * 1.34)) + out * 0.10
        frame = Matrix((side, out, V((0, 0, 1)))).transposed()
        parts.append(pose(habille(bloc((r * 2.5, 0.24, 0.20), 0.02), "bois", 2), low - V((0, 0, 0.06)), frame))
        for i in range(3):
            p = low + side * r * 0.80 * (i - 1) + V((0, 0, 0.05))
            parts += fleurette(p + out * 0.02, r * 0.46, bloom)


def fleurette(at, size, petal="petit"):
    """Une fleur de jardinière : une touffe, une corolle, un cœur."""
    at = V(at)
    top = at + V((0, 0.04, size * 0.55))
    return [boule(at + V((0, 0, 0.03)), (size * 0.85, size * 0.62, size * 0.42), "feuillage", u=7, v=4),
            tourne([(0.0, 0.0), (size * 0.62, size * 0.10), (size * 0.50, size * 0.26), (0.0, size * 0.20)], petal, n=10, at=tuple(top), wrap=5, flat=True),
            boule(top + V((0, 0, size * 0.24)), (size * 0.24, size * 0.24, size * 0.18), "or", u=6, v=4)]


def entree(R, art, wide=0.60, tall=1.72, step=1.9):
    """Une porte ronde du haut, son arc de poutres qui se suivent, et deux dalles d'alvéole."""
    arch = [(-wide, 0.0)] + [(-wide * math.cos(t), tall - wide + wide * math.sin(t)) for t in [math.pi * i / 10 for i in range(11)]] + [(wide, 0.0)]
    parts = [pose(cadre(slab([(x * 0.985, z * 0.992) for x, z in arch], 0.12, "ffffff"), art), (0, R + 0.05, 0.12))]
    big = wide + 0.20
    outer = [(-big, -0.12), (-big, tall - wide)] + [(-big * math.cos(t), tall - wide + big * math.sin(t)) for t in [math.pi * i / 6 for i in range(1, 6)]] + [(big, tall - wide), (big, -0.12)]
    inner = [(-wide, -0.12), (-wide, tall - wide)] + [(-wide * math.cos(t), tall - wide + wide * math.sin(t)) for t in [math.pi * i / 6 for i in range(1, 6)]] + [(wide, tall - wide), (wide, -0.12)]
    for i in range(len(outer) - 1):
        quad = [outer[i], outer[i + 1], inner[i + 1], inner[i]]
        bm = bmesh.new()
        rows = [[bm.verts.new((x, y, z + 0.12)) for x, z in quad] for y in (R - 0.40, R + 0.20)]
        for j in range(4):
            bm.faces.new((rows[0][j], rows[0][(j + 1) % 4], rows[1][(j + 1) % 4], rows[1][j]))
        bm.faces.new(rows[0][::-1])
        bm.faces.new(rows[1])
        bmesh.ops.bevel(bm, geom=[e for e in bm.edges if all(v.co.y > R + 0.19 for v in e.verts)], offset=0.03, segments=1, affect="EDGES")
        parts.append(habille(s.obj(bm, "ffffff", True), "poutre" if i % 2 else "bois", i, turn=i in (0, len(outer) - 2)))
    for i, (r, z) in enumerate(((0.98, 0.0), (0.70, 0.12))):
        parts.append(habille(tourne([(r, z - 0.1), (r, z + 0.09), (r - 0.04, z + 0.12), (0.0, z + 0.12)], None, n=6, at=(0, R + 0.36 - 0.10 * i, 0), flat=True, start=math.pi / 6), "dalle", i))
    return parts


def dehors():
    """Ce que toutes les maisons partagent."""
    commun()
    vitre_hexa()
    cire_art("dalle", 56, 56, "f0d196", "d9ae66", "ffe9bd", 3)
    feuille_art("feuille")
    tige_art("tige")
    a = zone("feuillage", 16, 12, "5aa34c")
    a.put(a.y < 5, "8ccb5e")
    for name, tint in (("petit", "fff4e0"), ("petit_rose", ROSE), ("petit_bleu", "7f9cf0")):
        a = zone(name, 12, 10, tint)
        a.put(a.y < 4, mix(tint, "ffffff", 0.5))


def chapeau(at, long, drop, petals, art, body, layers=2, lift=0.10, wide=1.12, steep=2.0, nv=7, stem=0.9, inside=None):
    """Une fleur renversée en guise de toit : ses pétales retombent autour du haut de la ruche, son calice et sa tige pointent
    vers le ciel. long : jusqu'où ils vont ; drop : de combien ils tombent. body(z) : le rayon qu'ils doivent laisser."""
    at = V(at)
    parts = []
    for lay in range(layers):
        for i in range(petals):
            a = TAU * (i + 0.5 * lay) / petals
            out, side = V((math.sin(a), math.cos(a), 0)), V((math.cos(a), -math.sin(a), 0))
            far = long * (1.0 - 0.16 * lay)
            up = lift * lay
            def point(u, v, out=out, side=side, far=far, up=up, lay=lay):
                r = 0.10 + (far - 0.10) * (1 - (1 - v) ** 1.35)
                z = up - drop * (0.92 if lay else 1.0) * v ** steep
                w = math.pi * (0.30 + far * v) / petals * wide * math.sin(math.pi * min(1.0, 0.16 + 0.80 * v)) ** 0.62
                if v > 0.80:
                    w *= math.sqrt(max(0.0, 1 - ((v - 0.80) / 0.20) ** 2)) * 0.98 + 0.02 if v < 1 else 0.0
                # Chaque pétale passe d'un côté sur son voisin, et de l'autre dessous.
                tilt = 0.075 * u * (0.4 + 0.6 * v)
                bend = -0.10 * far * u * u * v
                return at + out * (r + 0.10 * v ** 6) + side * u * w + V((0, 0, z + tilt + bend))
            parts.append(lame(point, art, inside or art, 4, nv, 0.06))
    # Le calice, et la tige coupée qui sert de cheminée.
    z = at.z + lift * (layers - 1)
    for i in range(5):
        a = TAU * i / 5 + 0.3
        parts.append(feuille(V((at.x, at.y, z + 0.05)) + V((math.sin(a), math.cos(a), 0)) * 0.10, V((at.x, at.y, z - 0.08)) + V((math.sin(a), math.cos(a), 0)) * 0.10 + V((math.sin(a), math.cos(a), 0)) * 0.62, 0.20, "feuille", 0.16, 0.10, 5))
    parts.append(tourne([(0.30, -0.02), (0.26, 0.14), (0.15, 0.24), (0.0, 0.24)], "tige", n=12, at=(at.x, at.y, z)))
    line = smooth([(at.x, at.y, z + 0.18), (at.x + 0.06, at.y, z + 0.18 + stem * 0.5), (at.x + 0.26, at.y - 0.05, z + 0.18 + stem)], 4)
    parts.append(pipe(line, [0.12, 0.10, 0.11], "tige", sides=8))
    parts.append(tourne([(0.105, 0.0), (0.135, 0.02), (0.135, 0.07), (0.08, 0.07), (0.075, 0.0)], "tige", n=8, at=tuple(line[-1] - V((0.012, 0, 0.03))), turn=rot(0, 0.30)))
    return parts


# --- Les maisons --------------------------------------------------------------------------------------

def ruche_a():
    """La Marguerite : une ruche bien ronde sous une marguerite rose renversée. Des pots devant la porte."""
    debut("ruche_a")
    dehors()
    petale_art("petale", 92, 40, ROSE, ROSE2, ROSE3)
    porte("porte", "3f8f8a", "24544f")
    vichy_art("vichy_rouge", "d8483f")
    vichy_art("vichy_bleu", "3f7fb0")
    zone("verre", 8, 8, "e6f4ee")
    etiquette_art()
    parts, lights, honey = [], [], Miel()
    sizes = [2.20, 2.36, 2.44, 2.44, 2.36, 2.20, 1.92, 1.50, 0.95]
    coils, top, body = boudins(sizes, -0.04, 0.44, n=40)
    parts += coils
    R = 2.36
    parts += entree(R, "porte")
    for a in (0.86, -0.86, 2.0, -2.0, math.pi):
        out = V((math.sin(a), math.cos(a), 0))
        fenetre(out * (body(1.45) + 0.03) + V((0, 0, 1.45)), out, 0.33, parts, lights, abs(a) < 1, "petit_rose" if a > 0 else "petit")
    parts += chapeau((0, 0, top + 0.26), 2.66, 1.62, 9, "petale", body, steep=1.9)
    # Le miel sort de sous les pétales et coule entre les fenêtres.
    dice = random.Random(4)
    drips = [(a, 0.11, l) for a, l in ((0.42, 0.62), (-0.36, 0.38), (1.28, 0.92), (1.62, 0.45), (-1.32, 0.70), (2.42, 0.85), (2.76, 0.4), (-2.45, 0.95), (-1.66, 0.35), (-2.78, 0.5))]
    honey.coulures(body, 2.92, 0.30, drips, 0.07, 60, 8)
    bocal((1.42, R + 0.42, 0.0), 1.05, honey, parts, "vichy_rouge")
    bocal((1.98, R + 0.02, 0.0), 0.80, honey, parts, "vichy_bleu")
    fin("ruche_a", [group("Ruche", parts), group("Lueur", lights)], 0.6, 0.38, vifs=[honey.fini()])


def ruche_b():
    """La Campanule : une ruche haute sous une clochette bleue, sa boîte aux lettres et son échelle vers la planche d'envol."""
    debut("ruche_b")
    dehors()
    petale_art("petale", 92, 40, "6f8df0", "3f55b8", "cfdcff")
    porte("porte", "c9574a", "7a2a2e")
    a = zone("boite", 28, 20, "d8483f")
    a.put(a.y < 5, "ee7a66")
    a.put(a.box(7, 9, 14, 3), "5c1f22")
    a.put(a.box(7, 8, 14, 1), "ffd9a8")
    parts, lights, honey = [], [], Miel()
    sizes = [1.94, 2.08, 2.16, 2.18, 2.16, 2.10, 2.00, 1.88, 1.72, 1.52, 1.26, 0.90]
    coils, top, body = boudins(sizes, -0.04, 0.44, n=36)
    parts += coils
    R = 2.08
    parts += entree(R, "porte")
    for a, z, r in ((0.92, 1.40, 0.31), (-0.92, 1.40, 0.31), (2.1, 1.40, 0.31), (-2.1, 1.40, 0.31), (1.5, 2.75, 0.28), (-1.5, 2.75, 0.28), (math.pi, 2.75, 0.28)):
        out = V((math.sin(a), math.cos(a), 0))
        fenetre(out * (body(z) + 0.03) + V((0, 0, z)), out, r, parts, lights, abs(a) < 1, "petit" if a > 0 else "petit_bleu")
    # La planche d'envol, au-dessus de la porte : un trou rond, une planche, deux jambes de force.
    z = 2.80
    out = V((0, 1, 0))
    fenetre((0, body(z) + 0.03, z), out, 0.36, parts, lights)
    parts.append(pose(habille(bloc((1.35, 0.72, 0.09), 0.015), "bois", 4), (0, body(z) + 0.38, z - 0.52)))
    for x in (-0.5, 0.5):
        parts.append(pipe([(x, body(2.0) - 0.06, 1.98), (x, body(z) + 0.62, z - 0.56)], 0.05, "poutre", sides=6))
    parts += chapeau((0, 0, top + 0.34), 2.24, 2.02, 7, "petale", body, layers=2, steep=1.7, stem=1.05)
    drips = [(a, 0.12, l) for a, l in ((0.55, 0.70), (-0.50, 1.02), (1.10, 0.42), (-1.12, 0.55), (1.95, 0.80), (2.55, 1.15), (-2.0, 0.40), (-2.6, 0.85), (2.95, 0.3))]
    honey.coulures(body, 3.72, 0.28, drips, 0.065, 56, 8)
    # La boîte aux lettres.
    x, y = -1.62, R + 0.55
    parts.append(tourne([(0.05, -0.05), (0.05, 1.06)], "poutre", n=6, at=(x, y, 0)))
    parts.append(pose(cadre(bloc((0.52, 0.34, 0.34), 0.03), "boite"), (x, y, 1.22)))
    parts.append(pipe([(x + 0.29, y - 0.05, 1.20), (x + 0.29, y - 0.05, 1.50)], 0.018, "or", sides=5))
    parts.append(pose(habille(bloc((0.03, 0.18, 0.11), 0.0), "or", 1), (x + 0.29, y + 0.05, 1.45)))
    fin("ruche_b", [group("Ruche", parts), group("Lueur", lights)], 0.6, 0.38, vifs=[honey.fini()])


def prisme(at, r, z0, z1, wall, roof, seed=0):
    """Une chambre à six pans : ses murs, ses poteaux, sa corniche."""
    x, y = at
    parts = []
    for i in range(6):
        a0, a1 = TAU * i / 6 + math.pi / 6, TAU * (i + 1) / 6 + math.pi / 6
        p, q = V((x + r * math.sin(a0), y + r * math.cos(a0), 0)), V((x + r * math.sin(a1), y + r * math.cos(a1), 0))
        o = plaque([p + V((0, 0, z0)), p + V((0, 0, z1)), q + V((0, 0, z1)), q + V((0, 0, z0))], wall, seed + i)
        if o.data.polygons[0].normal.dot((p + q) / 2 - V((x, y, 0))) < 0:
            o.data.flip_normals()
        mesh = o.data
        # Le mur entier prend l'image entière.
        for l in mesh.loops:
            c = mesh.vertices[l.vertex_index].co
            u = (V((c.x, c.y, 0)) - p).length / (q - p).length
            mesh.uv_layers[0].data[l.index].uv = k.A.uv(wall, u, 1 - (c.z - z0) / (z1 - z0))
        parts.append(o)
        parts.append(tourne([(0.105, z0), (0.105, z1 + 0.02)], "poutre", n=6, at=(p.x, p.y, 0), flat=True, start=a0))
    parts.append(habille(tourne([(r - 0.05, z1 - 0.02), (r + 0.22, z1), (r + 0.26, z1 + 0.05), (r + 0.26, z1 + 0.18), (r + 0.20, z1 + 0.22), (r - 0.02, z1 + 0.22), (r - 0.06, z1 + 0.10)], None, n=6, at=(x, y, 0), flat=True, start=math.pi / 6), roof, seed))
    parts.append(habille(tourne([(r - 0.05, z1 + 0.105), (0.0, z1 + 0.105)], None, n=6, at=(x, y, 0), flat=True, start=math.pi / 6), "opercule", seed))
    return parts


def ruche_c():
    """Les Trois Alvéoles : trois chambres de cire serrées l'une contre l'autre, leurs toits remplis de miel, un tournesol dessus."""
    debut("ruche_c")
    dehors()
    cire()
    porte("porte", "7a5aa8", "44306a")
    alveoles_art("mur", 58, 74, 14.5, "f7c95c", "c98a34", "ffe9ac", 5, ("f9ae3c", "cf7f2c", "ffde8c"), (0.22, 0.10, 0.68))
    petale_art("petale", 40, 16, "ffcf3f", "e08a1e", "fff0a0", 1)
    a = zone("coeur", 32, 32, "7a4a24")
    a.put((a.x + a.y) % 5 < 2, "a8702e")
    a.put(((a.x - a.y) % 5 < 1), "5a3218")
    parts, lights, honey = [], [], Miel()
    # Trois hexagones qui partagent leurs murs : la grande porte l'entrée.
    r = 1.62
    step = r * SQ3 / 2
    rooms = [((0.0, 0.55), 2.75), ((step, 0.55 - 1.5 * r), 3.75), ((-step, 0.55 - 1.5 * r), 2.10)]
    # On garde le milieu de l'ensemble au centre du modèle.
    rooms = [((x, y + 0.75), z) for (x, y), z in rooms]
    for i, ((x, y), z) in enumerate(rooms):
        parts += prisme((x, y), r, -0.3, z, "mur", "bois", i * 7)
        honey.flaque((x, y, z + 0.17), lambda a: r - 0.10 - 0.02 * math.cos(6 * a), 0.05)
        # Il déborde par deux ou trois pans, glisse sur la corniche et goutte.
        for j in range(6):
            a = TAU * j / 6 + math.pi / 3
            out = V((math.sin(a), math.cos(a), 0))
            if (i * 5 + j * 3) % 4 in (0, 1):
                side = V((out.y, -out.x, 0))
                other = V((x, y, 0)) + out * r * SQ3
                if any((V((q[0], q[1], 0)) - other).length < 0.3 for q, _ in rooms):
                    continue
                off = side * (0.30 if j % 2 else -0.34)
                edge = V((x, y, 0)) + out * (r * SQ3 / 2) + off
                # Au-dessus d'une fenêtre d'étage, elle s'arrête avant.
                long = (0.55, 0.95, 0.35)[(i + j) % 3] * (0.4 if z > 3.4 else 1.0)
                pts = [edge - out * 0.18 + V((0, 0, z + 0.20)), edge + out * 0.10 + V((0, 0, z + 0.235)), edge + out * 0.245 + V((0, 0, z + 0.16)), edge + out * 0.25 + V((0, 0, z - 0.02)), edge + out * 0.25 + V((0, 0, z - long))]
                honey.filet(smooth(pts, 4), [0.17, 0.16, 0.13, 0.09, 0.10], (out, 0.7), ground=0.0, drop=0.07)
    (x0, y0), z0 = rooms[0]
    front = y0 + r * SQ3 / 2
    parts += entree(front, "porte")
    # Une fenêtre par pan libre ; dans un coin rentrant, une seule des deux.
    placed = []
    for i, ((x, y), z) in enumerate(rooms):
        for j in range(6):
            a = TAU * j / 6 + math.pi / 3
            out = V((math.sin(a), math.cos(a), 0))
            other = V((x, y, 0)) + out * r * SQ3
            if i == 0 and abs(out.y - 1) < 0.01 or any((V((q[0], q[1], 0)) - other).length < 0.3 for q, _ in rooms):
                continue
            at = V((x, y, 1.42)) + out * r * SQ3 / 2
            if any((at - q).length < 1.5 for q in placed):
                continue
            placed.append(at)
            fenetre(at + out * 0.0, out, 0.34, parts, lights, out.y > 0.2, "petit_rose" if j % 2 else "petit_bleu")
            if z > 3.4:
                fenetre(V((x, y, 2.85)) + out * r * SQ3 / 2, out, 0.28, parts, lights)
    # Le tournesol : il a poussé dans le coin du petit toit.
    (x, y), z = rooms[2]
    stem = smooth([(x - 0.5, y - 0.3, z + 0.15), (x - 0.62, y - 0.3, z + 1.1), (x - 0.42, y - 0.05, z + 1.95)], 5)
    parts.append(pipe(stem, [0.075, 0.065, 0.055], "tige", sides=7))
    parts.append(feuille(stem[3], stem[3] + V((-0.75, 0.25, 0.10)), 0.24, "feuille"))
    parts.append(feuille(stem[5], stem[5] + V((0.62, 0.30, 0.16)), 0.20, "feuille"))
    parts += soleil(stem[-1], V((0.25, 0.86, 0.42)), 0.66, 13, "petale", "coeur")
    fin("ruche_c", [group("Ruche", parts), group("Lueur", lights)], 0.6, 0.38, vifs=[honey.fini()])


def soleil(at, way, r, petals, art, heart, calyx="feuille", nv=4, layers=2, cup=0.10):
    """Une fleur ouverte qui regarde vers way : deux couronnes de pétales, un cœur bombé, un calice."""
    turn = V(way).normalized().to_track_quat("Z", "Y").to_matrix()
    at = V(at)
    parts = []
    for lay in range(layers):
        for i in range(petals):
            a = TAU * (i + 0.5 * lay) / petals
            out, side = V((math.sin(a), math.cos(a), 0)), V((math.cos(a), -math.sin(a), 0))
            far = r * (1.0 - 0.12 * lay)
            def point(u, v, out=out, side=side, far=far, lay=lay):
                w = math.pi * far / petals * 0.92 * math.sin(math.pi * min(1.0, 0.18 + 0.80 * v)) ** 0.7 if v < 1 else 0.0
                return at + turn @ (out * (r * 0.26 + (far - r * 0.26) * v) + side * u * w + V((0, 0, 0.04 + 0.06 * r * lay + cup * r * math.sin(v * 2.2) + 0.05 * r * u)))
            parts.append(lame(point, art, None, 2, nv, 0.045 * r))
    parts.append(tourne([(0.0, -0.06 * r), (r * 0.30, -0.02 * r), (r * 0.40, 0.10 * r), (r * 0.36, 0.19 * r), (r * 0.20, 0.25 * r), (0.0, 0.26 * r)], heart, n=14, at=tuple(at), turn=turn))
    parts.append(tourne([(0.0, -0.22 * r), (r * 0.16, -0.18 * r), (r * 0.34, -0.02 * r), (r * 0.30, 0.03 * r)], "tige", n=10, at=tuple(at), turn=turn))
    return parts


# --- Le palais -----------------------------------------------------------------------------------------

def abeille_art(name, w=52, h=96):
    """La bannière de la Reine : prune, bordée d'or, une abeille brodée et une couronne."""
    a = zone(name, w, h, PRUNE)
    a.put((a.x < 4) | (a.x >= w - 4), OR)
    a.put((a.x == 4) | (a.x == w - 5), PRUNE2)
    a.put(a.y < 5, OR)
    a.put((a.y > 8) & (a.y < 11) & (a.x > 6) & (a.x < w - 7), "c4578c")
    cx, cy = w / 2, h * 0.52
    for x in (-1, 1):
        a.put(((a.x + 0.5 - cx - 10 * x) / 9) ** 2 + ((a.y + 0.5 - cy + 7) / 6) ** 2 < 1, "ffe6f0")
    a.put(((a.x + 0.5 - cx) / 8.5) ** 2 + ((a.y + 0.5 - cy) / 14) ** 2 < 1, OR)
    for y in (-3, 3, 9):
        a.put((((a.x + 0.5 - cx) / 8.5) ** 2 + ((a.y + 0.5 - cy) / 14) ** 2 < 1) & (np.abs(a.y + 0.5 - cy - y) < 1.6), PRUNE2)
    a.put(a.disc(cx, cy - 15, 5.5), OR)
    for i, x in enumerate((-6, 0, 6)):
        a.put((np.abs(a.x + 0.5 - cx - x) < (a.y - (cy - 30)) * 0.45) & (a.y < cy - 20) & (a.y > cy - 31), OR3)
    a.put((np.abs(a.x + 0.5 - cx) < 9) & (a.y >= cy - 21) & (a.y < cy - 18), OR3)
    return a


def couronne(z, r, parts, pearls="perle", n=8, high=1.0):
    """La couronne de la Reine : un bandeau, des pointes galbées, des perles, posée sur le dernier boudin."""
    parts.append(tour([(r - 0.10, z), (r + 0.08, z), (r + 0.14, z + 0.07), (r + 0.08, z + 0.15), (r + 0.08, z + 0.42), (r + 0.14, z + 0.50), (r + 0.06, z + 0.58), (r - 0.08, z + 0.58), (r - 0.10, z)], "bandeau", 48, 4))
    for i in range(n):
        a = TAU * i / n
        out, side = V((math.sin(a), math.cos(a), 0)), V((math.cos(a), -math.sin(a), 0))
        half = math.pi * (r) / n * 0.96
        def point(u, v, out=out, side=side, half=half):
            w = half * (1 - v) ** 0.62 * (1 - 0.25 * math.sin(math.pi * v))
            return out * (r + 0.02 + 0.28 * v * v - 0.02 * u * u) + side * u * w + V((0, 0, z + 0.52 + high * v))
        o = lame(point, "pointe", None, 4, 5, 0.12)
        parts.append(o)
        parts.append(boule(out * (r + 0.31) + V((0, 0, z + 0.56 + high)), (0.15, 0.15, 0.15), pearls if i % 2 else "rubis", u=10, v=7))
        b_ = a + math.pi / n
        parts.append(boule(V((math.sin(b_), math.cos(b_), 0)) * (r + 0.10) + V((0, 0, z + 0.285)), (0.085, 0.085, 0.10), "rubis" if i % 2 else pearls, u=8, v=6))


def palais():
    """Le palais de la Reine : sept étages de paille cousue, un rempart de rayon de miel au pied, deux galeries de bois, un porche
    en alvéole sous une marguerite, un balcon, deux tourelles à chapeau de fleur, et la couronne d'où déborde le miel."""
    debut("byzzance_palais")
    dehors()
    cire()
    abeille_art("banniere")
    petale_art("petale", 92, 40, ROSE, ROSE2, ROSE3)
    petale_art("petale_b", 72, 32, PRUNE, PRUNE2, "e38ab8")
    a = zone("perle", 16, 12, "fff4ec")
    a.put(a.y > 7, "e6cfe0")
    a = zone("rubis", 16, 12, "d83a5c")
    a.put(a.y < 5, "ff8aa0")
    a = zone("bandeau", 96, 40, OR)
    a.put(a.y < 6, OR3)
    a.put(a.y > 33, OR2)
    a.put((a.y > 14) & (a.y < 16), OR2)
    a.put((np.abs((a.x % 24) - 12) + np.abs(a.y - 23)) < 6, OR3)
    a = zone("pointe", 48, 40, OR)
    a.put(np.abs(a.y - 19.5) < 3, OR3)
    a.put((a.y < 4) | (a.y > 35), OR2)
    a = zone("grande", 96, 120, "d487c4")
    for i in range(1, 8):
        a.put(np.abs(a.x - i * 12) < 0.9, "8e4a84")
        a.put(np.abs(a.x - i * 12 - 1.6) < 0.7, "eeb0e0")
    a.put(np.abs(a.x - 48) < 1.4, "6a3266")
    for y in (26, 88):
        a.put(a.box(4, y, 88, 6), OR2)
        a.put(a.box(4, y, 88, 2), OR3)
        for x in range(8, 92, 12):
            a.put(a.box(x, y + 2, 3, 3), OR)
    for x in (39, 54):
        a.put(a.disc(x + 1.5, 62, 4.6), OR2)
        a.put(a.disc(x + 1.0, 61, 3.4), OR3)
        a.put(a.disc(x + 1.5, 63, 2.0), "4f2850")
    parts, lights, honey = [], [], Miel()

    # Le corps : trois tambours de boudins, de plus en plus étroits ; une galerie de bois sur chaque marche.
    low, z1, b1 = boudins([6.35, 6.62, 6.80, 6.88, 6.86, 6.74, 6.50], -0.05, 0.66, 0.20, n=64, dense=0.50)
    mid, z2, b2 = boudins([5.30, 5.42, 5.44, 5.34, 5.12], z1, 0.66, 0.20, n=56, dense=0.50)
    top, z3, b3 = boudins([4.02, 4.08, 4.00, 3.78, 3.42], z2, 0.62, 0.19, n=48, dense=0.50)
    parts += low + mid + top
    for z, r, inner in ((z1, 6.95, 5.0), (z2, 5.62, 3.75)):
        parts.append(tour([(inner, z - 0.02), (r - 0.30, z - 0.10), (r, z - 0.08), (r + 0.04, z + 0.0), (r + 0.04, z + 0.10), (r, z + 0.14), (inner, z + 0.14)], "bois", 60, 12))
        # La rambarde.
        posts = 28 if r > 6 else 22
        for i in range(posts):
            a = TAU * i / posts
            if r > 6 and abs(math.atan2(math.sin(a), math.cos(a))) < 0.40:
                continue
            p = V((math.sin(a), math.cos(a), 0)) * (r - 0.16)
            parts.append(tourne([(0.055, z + 0.12), (0.055, z + 0.80)], "poutre", n=5, at=(p.x, p.y, 0)))
        gap = 0.44 if r > 6 else 0.0
        line = [V((math.sin(a), math.cos(a), 0)) * (r - 0.16) + V((0, 0, z + 0.84)) for a in [gap + (TAU - 2 * gap) * i / 56 for i in range(57)]]
        parts.append(pipe(line, 0.075, "poutre", sides=6, repeat=20))
    # Le haut : un dôme de miel dans la couronne.
    couronne(z3 - 0.02, 3.18, parts, high=1.15)
    honey.tour([(0.0, z3 + 1.45), (1.4, z3 + 1.36), (2.4, z3 + 1.05), (2.95, z3 + 0.55)][::-1], 36)

    # Le soubassement : un rempart de rayon de miel, cassé au porche et derrière les tourelles.
    dice = random.Random(6)
    count = 62
    R_ = (b1(0.3) + 0.24) * TAU / count / SQ3 * 1.01
    for i in range(count):
        a = TAU * i / count
        away = abs(math.atan2(math.sin(a), math.cos(a)))
        if away < 0.40 or abs(away - 1.40) < 0.24:
            continue
        r = b1(0.3) + 0.24
        out = V((math.sin(a), math.cos(a), 0))
        # Il descend en marches vers le porche et les tourelles : il ne s'arrête pas net.
        high = (0.42 + 0.22 * (i % 3 == 1) + 0.24 * dice.random()) * min(1.0, 0.45 + 1.6 * min(away - 0.40, abs(away - 1.40) - 0.24))
        o = tourne([(R_, -0.3), (R_, high - 0.05), (R_ - 0.04, high), (R_ - 0.10, high), (R_ - 0.12, high - 0.10), (0.0, high - 0.10)], None, n=6, at=tuple(out * r), flat=True, start=a)
        parts.append(habille(o, "cire", i))
        if dice.random() < 0.6:
            honey.flaque(out * r + V((0, 0, high - 0.05)), R_ * 0.66, 0.02)

    # Le porche : une grande alvéole de cire, deux battants prune, trois marches, deux colonnes.
    front = b1(1.6)
    y0 = front + 0.10
    big = 2.05
    hexa = lambda q: [(-q * SQ3 / 2, 0.0), (-q * SQ3 / 2, 2.30 + (q - 1.62) * 0.4), (0.0, 2.30 + (q - 1.62) * 0.4 + q / 2), (q * SQ3 / 2, 2.30 + (q - 1.62) * 0.4), (q * SQ3 / 2, 0.0)]
    parts.append(pose(cadre(slab([(x * 0.99, z) for x, z in hexa(1.62)], 0.16, "ffffff"), "grande"), (0, y0 + 0.62, 0.50)))
    outer, inner = hexa(2.10), hexa(1.62)
    for i in range(4):
        quad = [outer[i], outer[i + 1], inner[i + 1], inner[i]]
        bm = bmesh.new()
        rows = [[bm.verts.new((x, y, z + (0.50 if z > 0 else -0.2))) for x, z in quad] for y in (front - 0.7, y0 + 0.95)]
        for j in range(4):
            bm.faces.new((rows[0][j], rows[0][(j + 1) % 4], rows[1][(j + 1) % 4], rows[1][j]))
        bm.faces.new(rows[0][::-1])
        bm.faces.new(rows[1])
        bmesh.ops.bevel(bm, geom=[e for e in bm.edges if all(v.co.y > y0 + 0.94 for v in e.verts)], offset=0.06, segments=1, affect="EDGES")
        parts.append(habille(s.obj(bm, "ffffff", True), "cire", i))
    for i in range(3):
        r, z = 2.75 - 0.36 * i, 0.17 * i
        parts.append(habille(tourne([(r, z - 0.2), (r, z + 0.13), (r - 0.05, z + 0.17), (0.0, z + 0.17)], None, n=6, at=(0, y0 + 0.55, 0), flat=True, start=math.pi / 6), "dalle", i))
    for side in (-1, 1):
        # Une colonne de bois tourné, une corde d'or, et une lanterne de miel.
        x, y = 2.36 * side, y0 + 1.50
        parts.append(tourne([(0.36, -0.1), (0.36, 0.42), (0.30, 0.50), (0.21, 0.58), (0.19, 2.55), (0.30, 2.66), (0.34, 2.72), (0.34, 2.86), (0.0, 2.88)], "bois", n=12, at=(x, y, 0)))
        parts.append(pipe([V((x + 0.225 * math.cos(t * 12), y + 0.225 * math.sin(t * 12), 0.62 + 1.88 * t)) for t in [i / 48 for i in range(49)]], 0.045, "or", sides=5, repeat=8))
        lights.append(boule((x, y, 3.20), (0.25, 0.25, 0.27), "lueur", u=12, v=8))
        parts.append(tourne([(0.30, 2.86), (0.33, 2.90), (0.33, 2.98), (0.24, 3.00)], "or", n=12, at=(x, y, 0)))
        parts.append(tourne([(0.24, 3.40), (0.33, 3.42), (0.33, 3.50), (0.16, 3.66), (0.05, 3.72), (0.0, 3.84)], "or", n=12, at=(x, y, 0)))
        for i in range(4):
            a = TAU * i / 4 + math.pi / 4
            parts.append(pipe([(x + 0.285 * math.sin(a), y + 0.285 * math.cos(a), 2.95), (x + 0.285 * math.sin(a), y + 0.285 * math.cos(a), 3.44)], 0.025, "or", sides=4))
    # La marguerite au-dessus du porche : une demi-fleur en auvent.
    hood = V((0, y0 + 0.30, 3.98))
    for i in range(7):
        a = -1.22 + 2.44 * i / 6
        out, side = V((math.sin(a), math.cos(a), 0)), V((math.cos(a), -math.sin(a), 0))
        def point(u, v, out=out, side=side, i=i):
            w = 0.50 * math.sin(math.pi * min(1.0, 0.20 + 0.76 * v)) ** 0.6 * (1.0 if v < 1 else 0.0)
            if v > 0.82:
                w *= math.sqrt(max(0.0, 1 - ((v - 0.82) / 0.18) ** 2))
            return hood + out * (0.15 + 1.95 * v) + side * u * w + V((0, 0, 0.12 * math.sin(math.pi * v) - 0.78 * v * v + 0.06 * u - 0.08 * u * u + 0.02 * (i % 2)))
        parts.append(lame(point, "petale", None, 4, 6, 0.07))
    parts.append(boule(hood + V((0, 0.10, 0.06)), (0.52, 0.42, 0.30), "or", u=16, v=9))

    # Le balcon de la Reine, juste au-dessus, sur la première galerie.
    zb = z1 + 0.12
    parts.append(habille(slab([(x, y) for x, y in ((-1.75, 6.55), (-1.75, 7.35), (-1.05, 8.15), (1.05, 8.15), (1.75, 7.35), (1.75, 6.55))], 0.20, "ffffff"), "bois", 5))
    # Couché : ce qui montait part vers l'avant.
    parts[-1].data.transform(Matrix.Translation((0, 0, zb - 0.08)) @ Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1))))
    parts[-1].data.flip_normals()
    habille(parts[-1], "bois", 5)
    corners = [V((-1.66, 6.72, 0)), V((-1.66, 7.31, 0)), V((-1.01, 8.05, 0)), V((1.01, 8.05, 0)), V((1.66, 7.31, 0)), V((1.66, 6.72, 0))]
    for z in (zb + 0.22, zb + 0.86):
        for p, q in zip(corners, corners[1:]):
            parts.append(pipe([p + V((0, 0, z)), q + V((0, 0, z))], 0.06, "or" if z > zb + 0.5 else "poutre", sides=6))
    for i, p in enumerate(corners):
        parts.append(tourne([(0.075, zb), (0.075, zb + 0.92), (0.11, zb + 0.94), (0.11, zb + 1.02), (0.0, zb + 1.10)], "poutre", n=6, at=tuple(p)))
    for p, q in zip(corners, corners[1:]):
        many = max(1, round((q - p).length / 0.42))
        for i in range(1, many):
            c = p.lerp(q, i / many)
            parts.append(tourne([(0.04, zb + 0.22), (0.04, zb + 0.86)], "poutre", n=5, at=tuple(c)))
    for side in (-1, 1):
        parts.append(pipe([(1.35 * side, b1(3.3) - 0.05, 3.72), (1.35 * side, 7.55, zb - 0.16)], 0.10, "poutre", sides=6))
    # Sa porte : un arc, un battant prune.
    yb = b2(z1 + 0.9)
    arc = [(-0.62, 0.0)] + [(-0.62 * math.cos(t), 1.18 + 0.62 * math.sin(t)) for t in [math.pi * i / 10 for i in range(11)]] + [(0.62, 0.0)]
    porte("reine", "b8437c", PRUNE2)
    parts.append(pose(cadre(slab([(x * 0.985, z * 0.99) for x, z in arc], 0.12, "ffffff"), "reine"), (0, yb + 0.06, z1 + 0.14)))
    parts.append(pipe([V((x * 1.12, yb + 0.08, z1 + 0.14 + z * 1.04)) for x, z in arc], 0.11, "or", sides=7, repeat=6))

    # Les fenêtres, un étage sur deux, avec leurs jardinières.
    for a in (0.98, -0.98, 1.95, -1.95, 2.60, -2.60):
        out = V((math.sin(a), math.cos(a), 0))
        fenetre(out * (b1(2.2) + 0.04) + V((0, 0, 2.2)), out, 0.52, parts, lights, abs(a) < 1.6, "petit_rose" if a > 0 else "petit_bleu")
    for a in (0.60, -0.60, 1.25, -1.25, 1.95, -1.95, 2.65, -2.65):
        out = V((math.sin(a), math.cos(a), 0))
        fenetre(out * (b2(z1 + 1.55) + 0.04) + V((0, 0, z1 + 1.55)), out, 0.44, parts, lights, abs(a) < 0.8, "petit")
    for a in (0.0, 0.80, -0.80, 1.60, -1.60, 2.40, -2.40, math.pi):
        out = V((math.sin(a), math.cos(a), 0))
        fenetre(out * (b3(z2 + 1.40) + 0.04) + V((0, 0, z2 + 1.40)), out, 0.38, parts, lights)
    # Deux bannières, de part et d'autre du porche.
    for side in (-1, 1):
        a = 0.64 * side
        out, across = V((math.sin(a), math.cos(a), 0)), V((math.cos(a), -math.sin(a), 0))
        c = out * (b1(2.6) + 0.10)
        def point(u, v, c=c, out=out, across=across):
            w = 0.50
            tail = 0.16 * abs(u) if v > 0.99 else 0.0
            return c + across * u * w + out * (0.05 * math.sin(v * 5 + 1) * v) + V((0, 0, 3.95 - 2.05 * v - tail))
        o = lame(point, "banniere", None, 4, 8, 0.03)
        # La bannière se lit debout : on tourne son image.
        x0, y0_, w0, h0 = k.A.zones["banniere"]
        for l in o.data.loops:
            p = o.data.vertices[l.vertex_index].co - c
            u = 0.5 - p.dot(across) / 1.0
            o.data.uv_layers[0].data[l.index].uv = k.A.uv("banniere", u, (3.95 - p.z) / 2.21)
        parts.append(o)
        parts.append(pipe([c + across * -0.62 + V((0, 0, 3.98)), c + across * 0.62 + V((0, 0, 3.98))], 0.05, "or", sides=6))
        for q in (-0.64, 0.64):
            parts.append(boule(c + across * q + V((0, 0, 3.98)), (0.09,) * 3, "or", u=8, v=6))

    # Deux tourelles, chacune sous sa fleur, collées au palais par un couloir de cire.
    for side in (-1, 1):
        c = V((8.78 * side, 1.5, 0))
        turn = rot(0, 0, -0.30 * side)
        coils, zt, body = boudins([1.62, 1.74, 1.80, 1.80, 1.76, 1.68, 1.56, 1.38, 1.12, 0.78], -0.05, 0.50, 0.15, n=30, at=tuple(c), dense=0.55)
        parts += coils
        door = entree(body(0.5), "porte_t" if side < 0 else "porte_t2", 0.52, 1.55) if "porte_t" in k.A.zones else None
        if door is None:
            porte("porte_t", "3f8f8a", "24544f")
            porte("porte_t2", "3f8f8a", "24544f")
            door = entree(body(0.5), "porte_t", 0.52, 1.55)
        for o in door:
            parts.append(pose(o, c, turn))
        for a in (0.0, 1.25 * side, 2.5 * side):
            out = turn @ V((math.sin(a), math.cos(a), 0))
            z = 2.75 if a == 0 else 2.3
            fenetre(c + out * (body(z) + 0.03) + V((0, 0, z)), out, 0.28, parts, lights)
        parts += chapeau(tuple(c + V((0, 0, zt + 0.28))), 1.98, 1.50, 7, "petale_b", body, stem=0.7, nv=6)
        honey.coulures(body, 3.75, 0.24, [(0.75 * side, 0.15, 0.55), (-0.55 * side, 0.14, 0.75), (1.9 * side, 0.16, 0.9), (2.9, 0.15, 0.5)], 0.06, 40, 7, at=tuple(c))
        # Le couloir : un tube de cire à six pans, son cordon de bois.
        p, q = V((6.35 * side, 1.15, 2.75)), V((7.55 * side, 1.33, 2.75))
        parts.append(pipe([p - (q - p), p, q, q + (q - p) * 0.7], 0.62, "cire", sides=6, flat=True))

    # Le miel : il déborde de la couronne, nappe les étages, et pend sous chaque galerie.
    crown = [(a, 0.13, l) for a, l in ((0.28, 0.95), (-0.30, 0.6), (0.62, 0.45), (-0.66, 1.0), (1.15, 1.1), (-1.20, 0.55), (1.75, 0.7), (-1.9, 1.15), (2.2, 0.9), (2.75, 0.6), (-2.6, 0.75), (3.1, 1.05))]
    honey.coulures(b3, z3 - 0.02, 0.30, crown, 0.09, 72, 8, ground=z2 + 0.14, drop=0.10)
    honey.coulures(lambda z: 5.66, z2 + 0.02, 0.16, [(a, 0.075, l) for a, l in ((0.35, 0.55), (-0.30, 0.8), (0.92, 0.75), (-0.95, 0.5), (1.6, 0.7), (-1.62, 0.95), (2.3, 0.6), (-2.3, 0.8), (3.0, 0.5))], 0.07, 72, 6, ground=z1 + 0.14, drop=0.10)
    honey.coulures(lambda z: 6.99, z1 + 0.02, 0.16, [(a, 0.065, l) for a, l in ((0.80, 0.55), (-0.78, 0.8), (1.50, 0.4), (-1.52, 0.5), (1.72, 1.0), (-1.74, 0.6), (2.25, 0.7), (-2.28, 1.0), (2.9, 0.75), (-2.92, 0.5))], 0.07, 80, 6, arc=(0.44, TAU - 0.44), ground=0.0, drop=0.11)
    fin("byzzance_palais", [group("Palais", parts), group("Lueur", lights)], 0.9, 0.40, vifs=[honey.fini()])


# --- La porte de la zone ----------------------------------------------------------------------------------

## L'ouverture : demi-largeur, hauteur où l'arrondi commence, hauteur de l'arrondi. Autour, l'épaisseur de l'arche.
OUVERT = (2.05, 2.55, 1.75)
TOUR_ = 1.62


def grille():
    """Toutes les cases du grand rayon, et si elles sont dans l'ouverture ou dans l'arche."""
    door, arch = [], []
    for r in range(0, 14):
        for q in range(-8, 9):
            x, z = SQ3 * MAILLE * (q + 0.5 * (r % 2)), 1.5 * MAILLE * r + 0.10
            def inside(wide, tall, round_):
                if z <= tall:
                    return abs(x) <= wide
                return (x / wide) ** 2 + ((z - tall) / round_) ** 2 <= 1
            if inside(*OUVERT):
                door.append((q, r))
            elif inside(OUVERT[0] + TOUR_, OUVERT[1], OUVERT[2] + TOUR_ * 0.86):
                arch.append((q, r))
    return door, arch


def embleme(at, parts):
    """L'emblème de Byzzance, en clé de voûte : une abeille toute simple, ovale, quatre ailes, sur une alvéole cerclée d'or."""
    at = V(at)
    out = V((0, 1, 0))
    turn = out.to_track_quat("Z", "Y").to_matrix()
    parts.append(tourne([(1.04, -0.20), (1.12, -0.12), (1.12, 0.08), (1.04, 0.16), (0.94, 0.16), (0.90, 0.06)], "or", n=6, at=tuple(at), turn=turn, wrap=6, flat=True))
    for side in (-1, 1):
        plate = rond(at + out * (0.165 if side > 0 else -0.07), out * side, 0.95, "blason", 6)  # au ras du cercle : plus au fond, son ombre la noircit
        plate.data.transform(Matrix.Translation(at) @ Matrix.Rotation(math.pi / 6, 4, out) @ Matrix.Translation(-at))
        parts.append(plate)
    at = at + out * 0.08
    # Les ailes : deux grandes vers le haut, deux petites vers le bas, ourlées d'or.
    for side in (-1, 1):
        for c, lean, long, wide, y in (((0.43, 0.20), 1.02, 0.41, 0.215, 0.14), ((0.36, -0.17), 1.85, 0.29, 0.155, 0.13)):
            way = rot(0, lean * side, 0)
            p = at + V((c[0] * side, 0, c[1]))
            parts.append(boule(p + out * y, (wide + 0.035, 0.050, long + 0.035), "or", u=20, v=10, turn=way))
            parts.append(boule(p + out * (y + 0.025), (wide, 0.055, long), "aile", u=20, v=10, turn=way))
    parts.append(boule(at + V((0, 0.18, -0.13)), (0.285, 0.20, 0.47), "rayures", u=24, v=18))
    parts.append(boule(at + V((0, 0.19, 0.42)), (0.185, 0.150, 0.165), "noir", u=16, v=10))
    for side in (-1, 1):
        parts.append(pipe(smooth([at + V((0.07 * side, 0.20, 0.54)), at + V((0.10 * side, 0.21, 0.67)), at + V((0.20 * side, 0.21, 0.73))], 4), [0.030, 0.026], "noir", sides=6))
        parts.append(boule(at + V((0.215 * side, 0.21, 0.735)), (0.050,) * 3, "noir", u=8, v=6))


def arche():
    """La porte de la Ruche : un grand rayon de miel d'un seul tenant, le miel qui le nappe et goutte sous la voûte, et
    l'emblème de la ville en clé de voûte. Les cases de l'ouverture sont celles de porte_ruche."""
    debut("arche_ruche")
    commun(False)
    cire()
    zone("blason", 48, 48, "f0912a")
    a = zone("aile", 24, 24, "fff3d6")
    a.put(a.y > 15, "f3dcae")
    # Le ventre rayé, de bas en haut : le dard, puis or et brun.
    a = zone("rayures", 48, 56, "ffc33a")
    for y0 in (8, 23, 38):
        a.put((a.y >= y0) & (a.y < y0 + 8), ENCRE)
    a.put(a.y > 52, ENCRE)
    a.put((a.y >= 16) & (a.y < 18), "ffe38c")
    a.put((a.y >= 31) & (a.y < 33), "ffe38c")
    parts, honey = [], Miel()
    door, arch = grille()
    dice = random.Random(11)
    kinds = {}
    for c in arch:
        kinds[c] = dice.choices(("miel", "pleine", "vide", "pollen_rose", "pollen_bleu", "pollen_jaune"), (46, 24, 12, 6, 6, 6))[0]
        # Sous la nappe de miel, un pollen de couleur tournerait au kaki.
        x, z = SQ3 * MAILLE * (c[0] + 0.5 * (c[1] % 2)), 1.5 * MAILLE * c[1] + 0.10
        if "pollen" in kinds[c] and z > OUVERT[1] - 0.3:
            kinds[c] = "miel"
    full = [c for c in arch if kinds[c] == "miel" and c[1] > 1]
    drips = [c for i, c in enumerate(full) if i % 4 == 1 and (c[0], c[1] - 2) in kinds]
    parts += rayon(kinds, MAILLE, 0.52, honey, (0, 0, 0.10), seed=4, drips=drips)
    # Le miel posé sur le dos de l'arche, qui retombe devant et derrière.
    wide, tall, round_ = OUVERT[0] + TOUR_ + 0.30, OUVERT[1], OUVERT[2] + TOUR_ * 0.86 + 0.24
    n, rows = 72, []
    lobes = [(-1.18, 0.10, 0.75), (-0.92, 0.09, 0.4), (-0.70, 0.10, 0.95), (-0.42, 0.08, 0.5), (0.40, 0.09, 0.85), (0.62, 0.08, 0.4), (0.86, 0.10, 0.7), (1.10, 0.09, 1.0)]
    tips = []
    for t in colonnes(-1.32, 1.32, n, lobes):
        out = V((math.sin(t) * wide, 0, tall + math.cos(t) * round_))
        way = V((math.sin(t) / wide, 0, math.cos(t) / round_)).normalized()
        long = 0.30 + 0.05 * math.sin(t * 9)
        for b_, w, l in lobes:
            x = abs(t - b_) / w
            if x < 1:
                long += l * langue(x)
        # La coulure descend tout droit, plaquée sur la face.
        down = lambda q: V((0, 0, -q))
        thin = min(1.0, (1.32 - abs(t)) / 0.11)
        ring = [out + V((0, -0.56, 0)) - way * 0.42, out + V((0, -0.62, 0)) - way * 0.10, out + V((0, -0.38, 0)) + way * 0.10 * thin, out + way * 0.13 * thin, out + V((0, 0.38, 0)) + way * 0.10 * thin, out + V((0, 0.61, 0)) - way * 0.08]
        base = out + V((0, 0.61, 0)) - way * 0.20
        for q, y in ((0.35, 0.03), (0.75, 0.03), (0.92, 0.02), (1.0, -0.08)):
            ring.append(base + V((0, y, 0)) + down(long * q))
        run = [0.0]
        for p, q in zip(ring, ring[1:]):
            run.append(run[-1] + (q - p).length)
        rows.append([(p, t * 3.4, l) for p, l in zip(ring, run)])
    honey.add(nappe(rows, False))
    for b_, w, l in lobes:
        out = V((math.sin(b_) * wide, 0, tall + math.cos(b_) * round_))
        way = V((math.sin(b_) / wide, 0, math.cos(b_) / round_)).normalized()
        p = out + V((0, 0.63, 0)) - way * 0.20 - V((0, 0, 0.30 + l))
        honey.goutte(p, 0.085, p.z)
    # Sous la voûte, des stalactites de miel.
    for x, l in ((-1.10, 0.30), (-0.52, 0.52), (0.18, 0.36), (0.78, 0.60), (1.32, 0.26)):
        roof = min((1.5 * MAILLE * r + 0.10 - MAILLE for q, r in arch if abs(SQ3 * MAILLE * (q + 0.5 * (r % 2)) - x) < MAILLE * 0.9 and 1.5 * MAILLE * r > 2.6), default=4.0)
        honey.filet([(x, 0.20, roof + 0.22), (x, 0.20, roof - l * 0.5), (x, 0.20, roof - l)], [0.13, 0.075, 0.085], ground=0.0, drop=0.075)
    embleme((0, 0.62, tall + round_ + 0.22), parts)
    fin("arche_ruche", [group("Arche", parts)], 0.5, 0.36, vifs=[honey.fini()])


def porte_ruche():
    """Ce qui bouche l'arche : les cases de l'ouverture, pleines d'un miel qu'on voit au travers. Le jeu l'enfonce (portes.gd)."""
    debut("porte_ruche")
    cire()
    # Le battant est de cire caramel : on voit d'un coup d'œil ce qui s'ouvre et ce qui reste.
    cire_art("caramel", 48, 48, "8c4c20", "6e3815", "b06a30", 8)
    cire_art("caramel_ombre", 32, 32, "5e3010", "45220a", "7a421a", 4)
    honey = Miel()
    door, _ = grille()
    dice = random.Random(3)
    kinds = {c: "pleine" if dice.random() < 0.10 else "voile" for c in door}
    parts = rayon(kinds, MAILLE, 0.17, honey, (0, 0, 0.10), rim="caramel", wall="caramel_ombre", seed=8, thin=0.82, see=True, drips=[c for i, c in enumerate(door) if i % 11 == 5 and c[1] > 1])
    # Une lentille de miel dans chaque case ouverte, au milieu de l'épaisseur.
    for (q, r), kind in kinds.items():
        if kind == "pleine":
            continue
        c = V((SQ3 * MAILLE * (q + 0.5 * (r % 2)), 0, 1.5 * MAILLE * r + 0.10))
        hole = hexagone(MAILLE, 0.85)
        rows = []
        for i in range(6):
            p = V((hole[i][0], 0, hole[i][1]))
            rows.append([(c + p * t + V((0, y, 0)), c.x + p.x * t, -(c.z + p.z * t)) for t, y in ((0.0, 0.12), (0.6, 0.10), (1.0, 0.0), (0.6, -0.10), (0.0, -0.12))])
        honey.add(nappe(rows, True), 0.5)
    fin("porte_ruche", [group("Porte", parts)], 0.3, 0.30, vifs=[honey.fini()])


def muraille():
    """Les colonnes de cire de la muraille de la Ruche, serrées par muraille.gd : une nue, une qui déborde de miel. Leur sommet
    est à zéro : le jeu les enfonce plus ou moins."""
    debut("muraille_ruche")
    cire()
    side = 0.66
    a = alveoles_art("pan", 23 * 3, 200, 23, seed=9, fills=("f5a02a", "7a451c", "ffdc84"), odds=(0.40, 0.18, 0.42))
    b_ = alveoles_art("pan_b", 23 * 3, 200, 23, seed=14, fills=("f5a02a", "7a451c", "ffdc84"), odds=(0.55, 0.15, 0.30))
    for art in (a, b_):
        # Une arête claire, une ombre, à chaque coin.
        for i in range(3):
            art.put(art.x == i * 23, "f9cf6e")
            art.put(art.x == i * 23 + 22, "d2963a")
        art.put(art.y < 5, "ffe39a")
        art.put(art.y == 5, "b87420")
    made, honey = [], Miel()
    for name, art in (("Nue", "pan"), ("Pleine", "pan_b")):
        o = tour([(0.66, -5.88), (0.66, -0.05), (0.60, 0.0)], art, 6, 2, flat=True)
        o.data.transform(Matrix.Rotation(math.pi / 6, 4, "Z"))
        lid = tourne([(0.60, 0.0), (0.49, 0.0), (0.46, -0.14), (0.0, -0.14)], None, n=6, flat=True, start=math.pi / 6)
        made.append(group(name, [o, habille(lid, "cire" if name == "Nue" else "cire_ombre", 1)]))
    honey.flaque((0, 0, -0.045), lambda a: 0.455 * (SQ3 / 2) / math.cos((a % (math.pi / 3)) - math.pi / 6), 0.05)
    for a, l in ((0.0, 1.25), (math.pi / 3 * 2, 0.7), (math.pi / 3 * 4, 1.0), (math.pi, 0.45)):
        out = V((math.sin(a), math.cos(a), 0))
        across = V((out.y, -out.x, 0)) * (0.12 if l > 0.8 else -0.10)
        r = 0.66 * SQ3 / 2
        pts = [out * (r - 0.20) + across + V((0, 0, 0.0)), out * (r - 0.02) + across + V((0, 0, 0.035)), out * (r + 0.05) + across + V((0, 0, -0.10)), out * (r + 0.05) + across + V((0, 0, -0.4 * l)), out * (r + 0.05) + across + V((0, 0, -l))]
        honey.filet(smooth(pts, 3), [0.13, 0.13, 0.11, 0.075, 0.09], (out, 0.6), ground=-3.4, drop=0.06)
    fin("muraille_ruche", made, 0.3, 0.22, vifs=[honey.fini()])


# --- Sur la place -----------------------------------------------------------------------------------------

def lampe():
    """La lanterne du village : une tulipe qui penche la tête, ses pétales s'ouvrent sur un cœur allumé."""
    debut("lampe_ruche")
    commun(False)
    feuille_art("feuille", 72, 26)
    tige_art("tige", 64, 24)
    petale_art("petale", 56, 34, "f2689f", "b83a74", "ffd9e8", 2, 0.16, 0.80)
    petale_art("dedans", 56, 34, "ffb27a", "f08a4a", "fff0c4", 2, 0.30, 0.72)
    a = zone("coeur", 24, 32, "ffe08a")
    a.put(a.y < 9, "fff8d8")
    a.put(a.y > 24, "ffb84a")
    parts, lights, honey = [], [], Miel()
    # Le pied s'évase et entre droit en terre, au milieu de ses feuilles.
    parts.append(tourne([(0.23, -0.15), (0.22, 0.04), (0.15, 0.20), (0.105, 0.38)], "tige", n=12))
    line = smooth([(0, 0, 0.25), (0.02, -0.10, 1.35), (0, -0.16, 2.55), (0, 0.10, 3.34), (0, 0.68, 3.50), (0, 1.06, 3.14)], 5)
    parts.append(pipe(line, [0.105, 0.095, 0.085, 0.075, 0.066, 0.066], "tige", sides=9))
    for a, l, h, w in ((0.9, 0.95, 1.70, 0.22), (-1.1, 0.80, 1.35, 0.20), (2.9, 0.85, 1.05, 0.19)):
        out, side = V((math.sin(a), math.cos(a), 0)), V((math.cos(a), -math.sin(a), 0))
        # De longues feuilles de tulipe, dressées, qui s'ourlent vers le dehors.
        def point(u, v, out=out, side=side, l=l, h=h, w=w):
            wide = w * math.sin(math.pi * min(1.0, 0.22 + 0.78 * v)) ** 0.8 if v < 1 else 0.0
            return out * (0.20 + l * v ** 2.4 + 0.05 * u * u) + side * u * wide + V((0, 0, -0.12 + (h + 0.32) * math.sin(v * 1.75) / math.sin(1.75) + 0.02 * u))
        parts.append(lame(point, "feuille", None, 4, 9, 0.035))
    # La fleur pend au bout, un peu tournée vers l'avant.
    e = V(line[-1])
    down = V((0, 0.30, -1)).normalized()
    turn = down.to_track_quat("Z", "X").to_matrix()
    parts.append(tourne([(0.0, -0.05), (0.10, -0.03), (0.15, 0.05), (0.13, 0.10)], "tige", n=10, at=tuple(e), turn=turn))
    for lay in (0, 1):
        for i in range(3):
            a = TAU * (i + 0.5 * lay) / 3 + 0.5
            out, side = V((math.sin(a), math.cos(a), 0)), V((math.cos(a), -math.sin(a), 0))
            grow = 1.0 if lay else 0.90
            def point(u, v, out=out, side=side, grow=grow, lay=lay):
                # Une coupe ventrue, qui se resserre puis s'évase à la pointe.
                r = (0.05 + 0.345 * math.sin(math.pi * min(1.0, v * 0.80 + 0.02)) ** 0.75 + 0.13 * max(0.0, v - 0.72) ** 1.0) * grow
                half = 1.10 * math.sin(math.pi * min(1.0, 0.24 + 0.76 * v)) ** 0.62 if v < 1 else 0.0
                th = half * u
                q = out * math.cos(th) * r + side * math.sin(th) * r
                return e + turn @ (q + V((0, 0, 0.03 + 0.84 * v - 0.05 * u * u)))
            parts.append(lame(point, "dedans", "petale", 6, 10, 0.026))
    lights.append(boule(e + down * 0.54, (0.185, 0.185, 0.30), "coeur", u=12, v=9, turn=turn))
    for i in range(5):
        a = TAU * i / 5 + 0.2
        out = turn @ V((math.sin(a), math.cos(a), 0))
        parts.append(pipe([e + down * 0.10 + out * 0.05, e + down * 0.50 + out * 0.23, e + down * 0.88 + out * 0.23], [0.012, 0.010], "or", sides=4))
        lights.append(boule(e + down * 0.90 + out * 0.23, (0.045, 0.045, 0.065), "coeur", u=6, v=5))
    # Une goutte de miel perle à la pointe d'un pétale.
    fin("lampe_ruche", [group("Lampe", parts), group("Lueur", lights)], 0.35, 0.32)


MIEL_ = {"M": ["#   #", "## ##", "# # #", "#   #", "#   #"], "I": ["#", "#", "#", "#", "#"], "E": ["####", "#   ", "### ", "#   ", "####"], "L": ["#   ", "#   ", "#   ", "#   ", "####"]}


def ecrit(a, word, x, y, color, big=2):
    for ch in word:
        for j, row in enumerate(MIEL_[ch]):
            for i, bit in enumerate(row):
                if bit == "#":
                    a.put(a.box(x + i * big, y + j * big, big, big), color)
        x += (len(MIEL_[ch][0]) + 1) * big


def pompe():
    """La pompe à miel : un bocal grand comme une cabane, plein à ras bord, sa pompe à bras en cuivre, et le robinet qui
    remplit un pot."""
    debut("pompe_miel")
    commun(False)
    vichy_art("vichy", "d8483f", 128, 64, 11)
    vichy_art("vichy_bleu", "3f7fb0")
    vichy_art("vichy_rouge", "d8483f")
    zone("verre", 8, 8, "e6f4ee")
    etiquette_art()
    a = zone("grande", 96, 62, "fff4dc")
    a.put((a.x < 3) | (a.x >= 93) | (a.y < 3) | (a.y >= 59), "e0a03a")
    a.put(((a.x == 5) | (a.x == 90)) & (a.y > 4) & (a.y < 57) | ((a.y == 5) | (a.y == 56)) & (a.x > 4) & (a.x < 91), "c9762a")
    ecrit(a, "MIEL", 28, 40, "8a4a1e", 2)
    for x in (-1, 1):
        a.put(((a.x + 0.5 - 48 - 9 * x) / 8.5) ** 2 + ((a.y + 0.5 - 15) / 6.5) ** 2 < 1, "bfe3ea")
    a.put(((a.x + 0.5 - 48) / 16) ** 2 + ((a.y + 0.5 - 25) / 9.5) ** 2 < 1, "ffc33a")
    for x in (-1, 5, 11):
        a.put((((a.x + 0.5 - 48) / 16) ** 2 + ((a.y + 0.5 - 25) / 9.5) ** 2 < 1) & (np.abs(a.x + 0.5 - 48 - x) < 1.6), "3d2a22")
    a.put(a.box(37, 21, 3, 4), "3b3134")
    a.put(a.box(36, 28, 5, 1), "3b3134")
    a = zone("cuivre", 64, 20, "d98a4e")
    a.put(a.y < 6, "f2b27a")
    a.put(a.y > 14, "a85c34")
    a.put(a.x % 32 == 0, "a85c34")
    a = zone("cadran", 24, 24, "fff4dc")
    a.put(np.hypot(a.x + 0.5 - 12, a.y + 0.5 - 12) > 10, "a85c34")
    for i in range(7):
        t = -2.2 + 4.4 * i / 6
        a.put(a.disc(12 + 7.5 * math.sin(t), 12 - 7.5 * math.cos(t), 1.1), "8a4a1e")
    a.put((np.abs((a.x + 0.5 - 12) + (a.y + 0.5 - 12)) < 1.4) & (a.x > 11) & (a.y < 13) & (a.x < 19), "d8483f")
    a = zone("rouge", 32, 12, "d8483f")
    a.put(a.y < 4, "f07a66")
    a.put(a.y > 9, "9c2c30")
    parts, lights, honey = [], [], Miel()
    # Le plancher à six pans, cerclé d'une poutre.
    o = tourne([(2.05, -0.2), (2.05, 0.20), (1.98, 0.26), (0.0, 0.26)], None, n=6, flat=True, start=math.pi / 6)
    parts.append(habille(o, "poutre", 1, top="bois"))
    # Le berceau, puis le bocal : on voit au travers.
    y = -0.35
    parts.append(tour([(1.30, 0.24), (1.42, 0.28), (1.42, 0.52), (1.30, 0.58), (1.12, 0.58)], "bois", 32, 4, at=(0, y, 0)))
    body = [(0.0, 0.50), (1.05, 0.50), (1.26, 0.62), (1.33, 0.90), (1.33, 2.20), (1.24, 2.48), (1.02, 2.68), (0.98, 2.90)]
    honey.tour(body, 36, (0, y, 0))
    parts.append(tour([(1.00, 2.66), (1.05, 2.70), (1.05, 2.82), (1.00, 2.86)], "verre", 32, 2, at=(0, y, 0)))
    # L'étiquette, bombée comme lui.
    rows = [[V((1.352 * math.sin(a_), y + 1.352 * math.cos(a_), z)) for a_ in [0.80 - 1.60 * i / 10 for i in range(11)]] for z in (2.12, 1.02)]
    bm = bmesh.new()
    layer = bm.loops.layers.uv.new("UVMap")
    vs = [[bm.verts.new(p) for p in r] for r in rows]
    for i in range(10):
        q = [(0, i), (0, i + 1), (1, i + 1), (1, i)]
        f = bm.faces.new([vs[a_][b_] for a_, b_ in q])
        for l, (a_, b_) in zip(f.loops, q):
            l[layer].uv = k.A.uv("grande", b_ / 10, a_)
    o = cru(bm)
    if o.data.polygons[5].normal.y < 0:
        o.data.flip_normals()
    parts.append(o)
    # Le bonnet de tissu et sa corde.
    n = 40
    rings = []
    for r, z, wave in ((1.42, 2.44, 0.10), (1.30, 2.60, 0.07), (1.10, 2.78, 0.012), (1.14, 2.92, 0.0), (1.02, 3.14, 0.0), (0.60, 3.30, 0.0), (0.0, 3.34, 0.0)):
        rings.append([V(((r + wave * math.cos(i * math.pi)) * math.sin(TAU * i / n), y + (r + wave * math.cos(i * math.pi)) * math.cos(TAU * i / n), z)) for i in range(n)])
    o = sheet([r[::-1] for r in rings], "vichy", us=[1.0, 0.8, 0.66, 0.56, 0.38, 0.18, 0.0], caps=(True, False))
    layer = o.data.uv_layers["UVMap"]
    for p in o.data.polygons:
        for l in p.loop_indices:
            c = o.data.vertices[o.data.loops[l].vertex_index].co - V((0, y, 0))
            layer.data[l].uv = k.A.uv("vichy", c.x / 3.2 + 0.5, c.y / 3.2 + 0.5) if c.z > 2.75 else layer.data[l].uv
    for j, p in enumerate(o.data.polygons):
        if all(o.data.vertices[v].co.z < 2.80 for v in p.vertices) and len(p.vertices) == 4:
            mid = p.center
            i = int(((math.atan2(mid.x, mid.y - y)) % TAU) / TAU * n)
            for l in p.loop_indices:
                c = o.data.vertices[o.data.loops[l].vertex_index].co
                a_ = (math.atan2(c.x, c.y - y) % TAU) / TAU * n
                if a_ - i > n / 2:
                    a_ -= n
                layer.data[l].uv = k.A.uv("vichy", (i % 10 + min(1, max(0, a_ - i))) / 10, 0.60 + 0.36 * (2.78 - c.z) / 0.34)
    parts.append(o)
    parts.append(pipe([V((1.135 * math.sin(TAU * i / 32), y + 1.135 * math.cos(TAU * i / 32), 2.765)) for i in range(33)], 0.055, "corde", sides=6, repeat=10))
    # Le robinet, sous l'étiquette, et le pot qu'il remplit sur son tabouret.
    parts.append(tourne([(0.17, 0.0), (0.17, 0.07), (0.10, 0.09), (0.085, 0.10)], "cuivre", n=12, at=(0, y + 1.29, 0.80), turn=rot(-math.pi / 2)))
    parts.append(pipe(smooth([(0, y + 1.34, 0.80), (0, y + 1.72, 0.80), (0, y + 1.86, 0.72), (0, y + 1.88, 0.62)], 3), [0.085, 0.085, 0.080, 0.075], "cuivre", sides=9))
    parts.append(tourne([(0.05, 0.86), (0.05, 1.00)], "cuivre", n=8, at=(0, y + 1.62, 0)))
    parts.append(pipe([(-0.18, y + 1.62, 1.02), (0.18, y + 1.62, 1.02)], 0.045, "rouge", sides=7))
    for x in (-0.19, 0.19):
        parts.append(boule((x, y + 1.62, 1.02), (0.065,) * 3, "rouge", u=8, v=6))
    pot = V((0, y + 1.88, 0.26))
    honey.filet([(0, y + 1.88, 0.66), (0, y + 1.88, 0.55), (0, y + 1.88, 0.42)], [0.055, 0.035, 0.030], tip=False)
    honey.tour([(0.0, 0.0), (0.20, 0.0), (0.255, 0.04), (0.265, 0.14)], 16, tuple(pot))
    honey.flaque(pot + V((0, 0, 0.135)), 0.262, 0.015)
    parts.append(tourne([(0.268, 0.13), (0.30, 0.14), (0.30, 0.185), (0.268, 0.195)], "verre", n=16, at=tuple(pot)))
    # La pompe à bras : un corps de cuivre, un bec qui plonge dans le bonnet, un long levier rouge.
    px, py = -1.62, -0.35
    parts.append(tourne([(0.30, 0.24), (0.30, 0.34), (0.20, 0.40), (0.19, 1.80), (0.26, 1.86), (0.26, 1.98), (0.14, 2.06), (0.0, 2.08)], "cuivre", n=14, at=(px, py, 0)))
    parts.append(pipe(smooth([(px, py, 1.55), (px + 0.02, py - 0.55, 1.62), (px + 0.25, py - 0.92, 1.40), (px + 0.33, py - 0.95, 0.70), (px + 0.36, py - 0.95, 0.20)], 4), 0.095, "cuivre", sides=9, repeat=4))
    for z in (0.62, 1.25):
        parts.append(tourne([(0.13, z - 0.04), (0.14, z), (0.13, z + 0.04)], "cuivre", n=10, at=(px + 0.33 + 0.01 * (z < 1), py - 0.95, 0)))
    parts.append(tourne([(0.045, 2.04), (0.045, 2.46)], "cuivre", n=8, at=(px, py, 0)))
    parts.append(pipe(smooth([(px, py - 0.35, 2.52), (px, py, 2.46), (px, py + 0.75, 2.12), (px, py + 1.10, 1.72)], 4), [0.05, 0.06, 0.05, 0.06], "rouge", sides=7))
    parts.append(boule((px, py + 1.12, 1.68), (0.10, 0.10, 0.11), "rouge", u=10, v=7))
    # Le cadran, vissé sur la pompe, tourné vers qui arrive.
    parts.append(tourne([(0.20, 0.0), (0.20, 0.07), (0.17, 0.09)], "cuivre", n=14, at=(px, py + 0.17, 1.42), turn=rot(-math.pi / 2)))
    parts.append(rond((px, py + 0.255, 1.42), (0, 1, 0), 0.172, "cadran", 14))
    # Deux pots déjà pleins, au bord du plancher.
    bocal((1.12, 1.22, 0.26), 0.92, honey, parts, "vichy_bleu", face=0.5)
    bocal((1.55, 0.72, 0.26), 0.72, honey, parts, "vichy_rouge", face=0.9)
    # Le miel déborde du bonnet, et une coulure a séché jusqu'au plancher.
    for a_, l in ((1.25, 1.1), (-0.98, 0.8), (2.4, 1.3), (-2.3, 0.9)):
        out = V((math.sin(a_), math.cos(a_), 0))
        pts = [V((0, y, 0)) + out * 1.18 + V((0, 0, 2.60)), V((0, y, 0)) + out * 1.36 + V((0, 0, 2.18)), V((0, y, 0)) + out * 1.36 + V((0, 0, 2.18 - l))]
        honey.filet(smooth(pts, 4), [0.09, 0.075, 0.095], (out, 0.6), ground=0.58 if l > 2 else 0.26, drop=0.075)
    fin("pompe_miel", [group("Pompe", parts)], 0.5, 0.36, vifs=[honey.fini()])


def pots():
    """L'étal des pots : une table nappée, cinq pots dont un ouvert, la cuillère qui goutte, et le miel qui fuit par le bord."""
    debut("pots_miel")
    commun(False)
    vichy_art("vichy_rouge", "d8483f")
    vichy_art("vichy_bleu", "3f7fb0")
    vichy_art("vichy_vert", "5f9a4a")
    zone("verre", 8, 8, "e6f4ee")
    etiquette_art()
    a = zone("nappe", 70, 44, "fff4e0")
    a.put((a.y > 34) & (a.y < 38), ROSE)
    a.put((a.y > 40), ROSE2)
    a.put(((a.x + a.y) % 12 < 2) & (a.y < 32), "ffe0c4")
    a.put(((a.x - a.y) % 12 < 2) & (a.y < 32), "ffe0c4")
    parts, honey = [], Miel()
    top = 0.62
    parts.append(pose(habille(bloc((2.05, 0.96, 0.10), 0.02), "bois", 3), (0, 0, top - 0.05)))
    for x in (-0.88, 0.88):
        for y in (-0.34, 0.34):
            parts.append(pipe([(x * 1.06, y * 1.08, -0.05), (x, y, top - 0.08)], 0.065, "poutre", sides=6))
        parts.append(pipe([(x * 1.02, -0.35, 0.22), (x * 1.02, 0.35, 0.22)], 0.04, "poutre", sides=6))
    # Le chemin de table retombe devant, dentelé.
    for way in (1, -1):
        def point(u, v, way=way):
            y = 0.502 * min(1.0, v / 0.55)
            z = top + 0.012 if v < 0.55 else top + 0.012 - 0.42 * (v - 0.55) / 0.45 - (0.05 * abs(math.sin(u * 9.4)) if v > 0.99 else 0)
            return V((-0.52 * u * way, (y + (0.012 if v > 0.5 else 0)) * way, z))
        o = lame(point, "nappe", None, 12, 9, 0.012)
        for l in o.data.loops:
            p = o.data.vertices[l.vertex_index].co
            o.data.uv_layers[0].data[l.index].uv = k.A.uv("nappe", p.x / 1.04 + 0.5, abs(p.y) / 0.92 if p.z > top else 0.55 + 0.45 * (top + 0.012 - p.z) / 0.47)
        parts.append(o)
    z = top + 0.022
    bocal((-0.72, 0.12, top + 0.004), 0.86, honey, parts, "vichy_vert", face=-0.15)
    bocal((0.0, -0.14, z), 1.12, honey, parts, "vichy_bleu")
    bocal((0.72, -0.12, top + 0.004), 0.80, honey, parts, "vichy_rouge", face=0.2)
    bocal((-0.36, 0.26, z), 0.56, honey, parts, "vichy_rouge", face=-0.1)
    # Le pot ouvert, sa cuillère de bois, et le filet qui passe par-dessus le bord.
    pot = V((0.44, 0.22, z))
    bocal(tuple(pot), 0.72, honey, parts, open_=True, label=None)
    tip, end = pot + V((0.02, 0.0, 0.42)), pot + V((0.30, -0.10, 0.98))
    way = (end - tip).normalized()
    turn = way.to_track_quat("Z", "Y").to_matrix()
    parts.append(pipe([tip, end], 0.028, "bois", sides=7))
    parts.append(boule(end, (0.045,) * 3, "bois", u=8, v=6))
    edge = pot + V((-0.05, 0.19, 0.44))
    honey.filet(smooth([pot + V((-0.03, 0.13, 0.43)), pot + V((-0.05, 0.215, 0.445)), pot + V((-0.06, 0.262, 0.32)), pot + V((-0.06, 0.262, 0.05)), pot + V((-0.06, 0.275, 0.0))], 3), [0.05, 0.05, 0.036, 0.034, 0.05], (V((0, 1, 0)), 0.7))
    honey.flaque(pot + V((0.0, 0.0, 0.004)), lambda a: 0.29 + 0.03 * math.sin(3 * a), 0.018, 0.5)
    # Il a coulé jusqu'au bout de la table et goutte.
    honey.filet(smooth([(0.78, 0.30, top + 0.006), (0.80, 0.44, top + 0.012), (0.80, 0.505, top - 0.03), (0.80, 0.51, top - 0.18), (0.80, 0.51, top - 0.30)], 4), [0.10, 0.085, 0.07, 0.045, 0.055], (V((0, 1, 0.2)), 0.6), ground=0.0, drop=0.05)
    honey.flaque((0.76, 0.27, top + 0.003), lambda a: 0.15 + 0.03 * math.sin(2 * a + 1), 0.018)
    honey.flaque((0.80, 0.53, 0.005), lambda a: 0.20 + 0.03 * math.sin(3 * a), 0.03)
    fin("pots_miel", [group("Etal", parts)], 0.3, 0.34, vifs=[honey.fini()])


def alveoles():
    """Un rocher de cire : des alvéoles debout serrées comme des orgues, les plus hautes pleines d'un miel qui déborde."""
    debut("alveoles")
    cire()
    alveoles_art("pan", 45, 90, 15, seed=3, fills=("f5a02a", "8a4e1e", "ffdc84"), odds=(0.38, 0.16, 0.46))
    parts, honey = [], Miel()
    dice = random.Random(12)
    R_ = 0.46
    tall = {}
    for q in range(-2, 3):
        for r in range(-2, 3):
            if abs(q + r) <= 2:
                x, y = R_ * SQ3 * (q + r / 2), R_ * 1.5 * r
                far = math.hypot(x, y)
                tall[q, r] = (x, y, max(0.24, 2.05 - 0.98 * far + 0.62 * dice.random()))
    for (q, r), (x, y, h) in tall.items():
        # Un pan caché par une voisine plus haute n'est pas dessiné.
        for i, (dq, dr) in enumerate(((0, 1), (1, 0), (1, -1), (0, -1), (-1, 0), (-1, 1))):
            a0, a1 = TAU * i / 6, TAU * (i + 1) / 6
            low = tall.get((q + dq, r + dr), (0, 0, -0.25))[2]
            if low >= h:
                continue
            p, p2 = V((x + R_ * math.sin(a0), y + R_ * math.cos(a0), 0)), V((x + R_ * math.sin(a1), y + R_ * math.cos(a1), 0))
            o = plaque([p + V((0, 0, low)), p + V((0, 0, h)), p2 + V((0, 0, h)), p2 + V((0, 0, low))], "pan", 1)
            if o.data.polygons[0].normal.dot((p + p2) / 2 - V((x, y, 0))) < 0:
                o.data.flip_normals()
            for l in o.data.loops:
                c = o.data.vertices[l.vertex_index].co
                u = (V((c.x, c.y, 0)) - p).length / R_
                x0, y0, w0, h0 = k.A.zones["pan"]
                o.data.uv_layers[0].data[l.index].uv = (x0 + 0.5 + ((q + 2 * r + i) % 3 + u * 0.97) * 14.8, y0 + 0.5 + min(h0 - 1.5, (h - c.z) * 32))
            parts.append(o)
        parts.append(habille(tourne([(R_, h), (R_ * 0.99, h + 0.03), (R_ * 0.78, h + 0.03), (R_ * 0.74, h - 0.16), (0.0, h - 0.16)], None, n=6, at=(x, y, 0), flat=True), "cire", q + 3 * r))
        full = h > 1.15 or dice.random() < 0.35
        if full:
            honey.flaque((x, y, h - 0.045), lambda a: R_ * 0.76 * (SQ3 / 2) / math.cos(((a + 0) % (math.pi / 3)) - math.pi / 6), 0.05)
        if h > 1.0:
            free = [i for i, (dq, dr) in enumerate(((0, 1), (1, 0), (1, -1), (0, -1), (-1, 0), (-1, 1))) if h - tall.get((q + dq, r + dr), (0, 0, 0.0))[2] > 0.55]
            for i in free[:2]:
                a = TAU * (i + 0.5) / 6
                out = V((math.sin(a), math.cos(a), 0))
                e = V((x, y, 0)) + out * R_ * SQ3 / 2
                dq, dr = ((0, 1), (1, 0), (1, -1), (0, -1), (-1, 0), (-1, 1))[i]
                low = tall.get((q + dq, r + dr), (0, 0, 0.0))[2]
                l = min(h - low - 0.16, 0.42 + 0.5 * dice.random())
                pts = [e - out * 0.14 + V((0, 0, h + 0.005)), e + V((0, 0, h + 0.05)), e + out * 0.04 + V((0, 0, h - 0.10)), e + out * 0.04 + V((0, 0, h - l))]
                honey.filet(smooth(pts, 3), [0.11, 0.11, 0.075, 0.075], (out, 0.6), n=7, ground=low, drop=0.05)
    fin("alveoles", [group("Alveoles", parts)], 0.5, 0.36, vifs=[honey.fini()])


def panneau():
    """L'enseigne du village : une cuillère à miel plantée debout, une planche pendue à ses deux cordes, et le miel de la
    cuillère qui nappe la planche et goutte au bout. Le nom est écrit par le jeu (bourgs.gd)."""
    debut("panneau_ruche")
    commun(False)
    cire()
    planches("planche", ("ffe9b8", "fbdfa4"), "c9975a", 112, 38, 3, 6, False, False)
    parts, honey = [], Miel()
    # Le manche, puis la tête à rainures.
    parts.append(tourne([(0.17, -0.2), (0.17, 0.10), (0.12, 0.18), (0.105, 3.30)], "bois", n=10))
    prof = [(0.105, 3.28)]
    for i in range(6):
        r = (0.30, 0.42, 0.48, 0.48, 0.42, 0.29)[i]
        z = 3.34 + 0.185 * i
        prof += [(0.15, z), (r - 0.03, z + 0.005), (r, z + 0.045), (r - 0.01, z + 0.10), (r - 0.05, z + 0.125), (0.15, z + 0.13)]
    prof += [(0.10, 4.48), (0.0, 4.50)]
    parts.append(tourne(prof, "bois", n=18))
    # La planche : devant le manche, tenue par deux tasseaux ; un cadre d'alvéoles à chaque bout.
    y = 0.24
    for z in (2.02, 2.70):
        parts.append(pose(habille(bloc((0.34, 0.16, 0.12), 0.015), "poutre", 1), (0, 0.14, z)))
    parts.append(pose(cadre(bloc((3.05, 0.10, 0.98), 0.0), "planche"), (0, y, 2.36)))
    for z in (1.83, 2.89):
        parts.append(pose(habille(bloc((3.33, 0.17, 0.12), 0.02), "poutre", int(z)), (0, y, z)))
    for x in (-1.60, 1.60):
        parts.append(pose(habille(bloc((0.13, 0.17, 0.94), 0.02), "poutre", 2, turn=True), (x, y, 2.36)))
    # Une grappe d'alvéoles à chaque coin du bas, devant le cadre.
    for side in (-1, 1):
        cells = {(0, 0): "miel", (1, 0): "pleine", (0, 1): "pollen_rose" if side < 0 else "miel", (-1, 1): "miel" if side < 0 else "pollen_bleu"}
        parts += rayon(cells, 0.15, 0.06, honey, (1.52 * side - 0.13, y + 0.145, 1.80), deep=0.05, back=False, seed=3)
    # Le miel : il coiffe la cuillère, descend le long du manche, et s'étale sur le haut du cadre.
    honey.coulures(lambda z: float(np.interp(z, (3.3, 3.5, 3.75, 4.0, 4.2, 4.4, 4.5), (0.30, 0.43, 0.49, 0.49, 0.43, 0.30, 0.10))), 4.44, 0.34, [(0.35, 0.34, 0.45), (-0.9, 0.32, 0.62), (1.7, 0.3, 0.35), (2.6, 0.34, 0.6), (-2.2, 0.3, 0.3)], 0.05, 60, 9, ground=2.98, drop=0.055)
    honey.tour([(0.31, 4.42), (0.20, 4.53), (0.0, 4.57)], 16)
    rows, tips = [], []
    lobes = [(-1.47, 0.11, 0.46), (-0.80, 0.11, 0.15), (0.98, 0.12, 0.12), (1.47, 0.10, 0.52), (0.55, 0.10, 0.12), (-0.35, 0.10, 0.10)]
    n = 80
    for x in colonnes(-1.66, 1.66, 40, lobes):
        thin = max(0.0, min(1.0, (1.66 - abs(x)) / 0.12)) ** 0.5
        long = 0.10 + 0.02 * math.sin(x * 7)
        for b_, w, l in lobes:
            q = abs(x - b_) / w
            if q < 1:
                long += l * langue(q)
        z0 = 2.95
        ring = [(y - 0.08, z0 - 0.08), (y - 0.10, z0), (y - 0.03, z0 + 0.05 * thin), (y + 0.05, z0 + 0.05 * thin), (y + 0.115, z0 - 0.01), (y + 0.125, z0 - long * 0.4), (y + 0.125, z0 - long * 0.8), (y + 0.115, z0 - long * 0.95), (y + 0.06, z0 - long)]
        run, pts = 0.0, []
        for j, (yy, zz) in enumerate(ring):
            run += math.dist(ring[j - 1], ring[j]) if j else 0
            pts.append((V((x, yy, zz)), x, run))
        rows.append(pts)
    honey.add(nappe(rows, False))
    for b_, w, l in lobes:
        if l > 0.15:
            honey.goutte((b_, y + 0.13, 2.95 - 0.09 - l), 0.05, 2.95 - 0.09 - l)
    fin("panneau_ruche", [group("Enseigne", parts)], 0.35, 0.34, vifs=[honey.fini()])


def vanne():
    """La vanne du Grand Sirop : un robinet de cuivre sur son plancher, un tuyau qui plonge dans le lac, et un volant qui tourne
    (scripts/contes/byzzance.gd), son axe à VOLANT."""
    debut("vanne_miel")
    commun(False)
    a = zone("cuivre", 64, 20, "d98a4e")
    a.put(a.y < 6, "f2b27a")
    a.put(a.y > 14, "a85c34")
    a.put(a.x % 32 == 0, "a85c34")
    a = zone("rouge", 32, 12, "d8483f")
    a.put(a.y < 4, "f07a66")
    a.put(a.y > 9, "9c2c30")
    parts, wheel, honey = [], [], Miel()
    o = tourne([(0.98, -1.4), (0.98, 0.14), (0.92, 0.20), (0.0, 0.20)], None, n=6, flat=True, start=math.pi / 6)
    parts.append(habille(o, "poutre", 1, top="bois"))
    # Le corps : un pied boulonné, une panse, un chapeau.
    parts.append(tourne([(0.40, 0.18), (0.40, 0.27), (0.24, 0.33), (0.20, 0.44), (0.20, 0.98), (0.27, 1.04), (0.27, 1.12), (0.36, 1.20), (0.41, 1.38), (0.36, 1.56), (0.24, 1.66), (0.24, 1.74), (0.15, 1.82), (0.0, 1.85)], "cuivre", n=18))
    for i in range(6):
        t = TAU * (i + 0.5) / 6
        parts.append(tourne([(0.045, 0.26), (0.045, 0.305), (0.0, 0.32)], "rouge", n=6, at=(0.32 * math.sin(t), 0.32 * math.cos(t), 0)))
    # Le tuyau part dans le dos et plonge.
    parts.append(pipe(smooth([(0, -0.30, 1.38), (0, -0.95, 1.38), (0, -1.42, 1.18), (0, -1.55, 0.60), (0, -1.55, -1.6)], 5), 0.17, "cuivre", sides=12, repeat=5))
    parts.append(tourne([(0.17, 0.0), (0.235, 0.02), (0.235, 0.11), (0.17, 0.13)], "cuivre", n=14, at=(0, -0.62, 1.38), turn=rot(-math.pi / 2)))
    parts.append(tourne([(0.17, 0.50), (0.235, 0.52), (0.235, 0.61), (0.17, 0.63)], "cuivre", n=14, at=(0, -1.55, 0)))
    # L'axe du volant.
    parts.append(tourne([(0.20, 0.34), (0.20, 0.44), (0.09, 0.48), (0.09, 0.62)], "cuivre", n=12, at=(0, 0, 1.38), turn=rot(-math.pi / 2)))
    # Le volant : une couronne rouge, cinq rayons qui y entrent, un moyeu, une poignée.
    y, r = 0.66, 0.66
    wheel.append(pipe([V((r * math.sin(TAU * i / 30), y, 1.38 + r * math.cos(TAU * i / 30))) for i in range(31)], 0.075, "rouge", sides=8, repeat=6))
    for i in range(5):
        t = TAU * i / 5
        wheel.append(pipe([(0.10 * math.sin(t), y, 1.38 + 0.10 * math.cos(t)), (0.30 * math.sin(t), y - 0.02, 1.38 + 0.30 * math.cos(t)), (0.62 * math.sin(t), y, 1.38 + 0.62 * math.cos(t))], [0.060, 0.045, 0.055], "cuivre", sides=7))
    wheel.append(tourne([(0.13, -0.06), (0.16, -0.03), (0.16, 0.05), (0.11, 0.10), (0.0, 0.12)], "cuivre", n=12, at=(0, y, 1.38), turn=rot(-math.pi / 2)))
    t = TAU * 0.1
    grip = (r * math.sin(t), y, 1.38 + r * math.cos(t))
    wheel.append(tourne([(0.045, 0.05), (0.045, 0.16), (0.075, 0.18), (0.085, 0.30), (0.05, 0.36), (0.0, 0.37)], "bois", n=10, at=grip, turn=rot(-math.pi / 2)))
    # Le joint fuit : le miel déborde de la panse, et une petite flaque attend dessous.
    for a_, l in ((0.75, 0.52), (-0.85, 0.36), (2.5, 0.60)):
        out = V((math.sin(a_), math.cos(a_), 0))
        honey.filet([tuple(out * 0.40 + V((0, 0, 1.46))), tuple(out * 0.435 + V((0, 0, 1.36))), tuple(out * 0.40 + V((0, 0, 1.36 - l * 0.6))), tuple(out * 0.39 + V((0, 0, 1.36 - l)))], [0.05, 0.075, 0.05, 0.06], ground=0.20, drop=0.05)
    honey.flaque(V((0.56, 0.52, 0.205)), 0.20, 0.03)
    fin("vanne_miel", [group("Socle", parts), group("Volant", wheel)], 0.4, 0.36, vifs=[honey.fini()])


if __name__ == "__main__":
    TOUT = {"palais": [palais], "ruches": [ruche_a, ruche_b, ruche_c], "arche": [arche], "porte": [porte_ruche], "muraille": [muraille],
        "lampe": [lampe], "pompe": [pompe], "vanne": [vanne], "pots": [pots], "alveoles": [alveoles], "panneau": [panneau]}
    for one in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else TOUT:
        for make in TOUT[one]:
            make()
