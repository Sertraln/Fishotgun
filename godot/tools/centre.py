"""Le feu de camp et la table de pique-nique du centre, en matières peintes (batir.py).
À relancer depuis godot/ : blender --background --python tools/centre.py [-- feu panier]"""
import bpy, bmesh, math, os, random, sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from batir import *


def feu():
    """Un cercle de dix pierres qui se touchent, et cinq bûches en étoile, posées dessus à intervalles égaux, le bout dans la braise."""
    debut("feu")
    ecorce("ecorce", "7a4a3c", "4e2c32", 44, 36)
    rondin("rondin", "7a4a3c", "e6b56a", "b87f45", 18)
    pierre("pierre0", "a39fab", "827d8a", "c6c2cc", 48, 32, 2)
    pierre("pierre1", "8d8997", "6d6875", "aca8b4", 48, 32, 3)
    pierre("pierre2", "b3a79e", "8f837c", "d2c8bc", 48, 32, 4)
    a = pierre("cendre", "4d4147", "382e35", "63555a", 64, 64, 5)
    a = pierre("braise", "2b2028", "1c141b", "3a2a30", 40, 40, 7)
    flecks(a, "ff7a2a", 26, 1, (2, 5))
    flecks(a, "ffd257", 12, 2, (1, 3))
    zone("noir", 16, 16, "2b2028")
    dice = random.Random(4)
    parts = [tourne([(0.74, 0.0), (0.70, 0.035), (0.34, 0.05), (0.0, 0.05)], "cendre", n=18, wrap=2)]
    n = 10
    for i in range(n):
        a0, a1 = TAU * (i - 0.5) / n, TAU * (i + 0.5) / n
        low, high = 0.62 + 0.03 * dice.random(), 0.88 + 0.05 * dice.random()
        tall = 0.20 if i % 2 else 0.25 + 0.05 * dice.random()
        # Une pierre remplit sa part du cercle : ses flancs sont ceux de ses voisines.
        profile = [(high - 0.05, 0.0), (high, 0.07), (high - 0.015, tall * 0.70), (high - 0.075, tall), (low + 0.06, tall), (low, tall * 0.62), (low + 0.01, 0.0)]
        rings = []
        for t, puff in ((0.0, 0.42), (0.09, 0.80), (0.26, 1.0), (0.74, 1.0), (0.91, 0.80), (1.0, 0.42)):
            ang = a0 + (a1 - a0) * t
            c = ((low + high) / 2, tall * 0.42)
            rings.append([V((math.sin(ang) * (c[0] + (r - c[0]) * puff), math.cos(ang) * (c[0] + (r - c[0]) * puff), max(0.0, c[1] + (z - c[1]) * puff) if z else 0.0)) for r, z in profile])
        bm = bmesh.new()
        rows = [[bm.verts.new(p) for p in ring] for ring in rings]
        for p, q in zip(rows, rows[1:]):
            for j in range(len(profile)):
                bm.faces.new((p[j], p[(j + 1) % len(profile)], q[(j + 1) % len(profile)], q[j]))
        bm.faces.new(rows[0])
        bm.faces.new(rows[-1][::-1])
        parts.append(habille(s.obj(bm, "ffffff", True), "pierre%d" % (i * 2 % 3), i, 60))
    parts.append(tourne([(0.34, 0.04), (0.29, 0.12), (0.17, 0.19), (0.0, 0.22)], "braise", n=12, wrap=2, flat=True))
    for i in range(5):
        # Au-dessus d'une pierre basse, une sur deux.
        way = V((math.sin(TAU * (2 * i + 1) / 10), math.cos(TAU * (2 * i + 1) / 10), 0))
        parts += buche(way * 0.86 + V((0, 0, 0.292)), way * 0.165 + V((0, 0, 0.255)), 0.092, "ecorce", "rondin", 8, i, "noir")
    fin("campfire", [group("Feu_de_camp", parts)], 0.25)


def panier():
    """La table d'avant, sa nappe et son couvert ; seul le panier est refait, plein à ras bord."""
    debut("table")
    path = os.path.join(OUT, "table_pique_nique.glb")
    bpy.ops.import_scene.gltf(filepath=path)
    old = next(o for o in bpy.data.objects if o.type == "MESH")
    for old_basket in [o for o in bpy.data.objects if o.name.startswith("Panier")]:
        bpy.data.objects.remove(old_basket)
    old = next(o for o in bpy.data.objects if o.type == "MESH")
    old.name = "table_pique_nique"
    bm = bmesh.new()
    bm.from_mesh(old.data)
    # Tout ce qui se tient à droite de la nappe, au-dessus d'elle : l'ancien panier.
    gone = [f for f in bm.faces if f.calc_center_median().z > 0.865 and f.calc_center_median().x > 0.08]
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    bm.to_mesh(old.data)
    bm.free()

    a = zone("osier", 96, 24, "d9a35e")
    cell = (np.floor(a.x / 6) + np.floor(a.y / 4)) % 2
    a.put(cell == 0, "c1854a")
    a.put((a.y % 4 == 0) | ((a.x % 6 == 0) & (cell == 0)), "85552f")
    a = zone("tresse", 64, 6, "c1854a")
    a.put((a.x + a.y * 2) % 8 < 2, "85552f")
    a = zone("vichy", 48, 48, "fff6e6")
    red = (np.floor(a.x / 6) % 2).astype(int) + (np.floor(a.y / 6) % 2).astype(int)
    a.put(red == 1, "f0958c")
    a.put(red == 2, "d8483f")
    a = zone("pain", 48, 16, "e0a052")
    for i in range(5):
        a.put(np.abs(a.x - 5 - 9.5 * i - (a.y - 8) * 0.5) < 1.6, "f7dca0")
    a = zone("carotte", 24, 12, "f28a34")
    flecks(a, "cf6a22", 7, 3, (3, 5))
    a = zone("fromage", 24, 16, "ffd257")
    for x, y, r in ((6, 5, 2.5), (15, 9, 3.2), (20, 4, 1.8)):
        a.put(a.disc(x, y, r), "e8a93a")
    a = zone("pomme", 24, 16, "d8423c")
    a.put(a.box(5, 3, 4, 3), "ff9a86")
    zone("feuille", 8, 8, "5aa84c")
    zone("tige", 8, 8, "6b412c")

    c = V((0.36, 0.10, 0.862))
    def oval(w, d, z, n=20, power=0.62):
        out = []
        for i in range(n):
            q = TAU * i / n
            x, y = math.cos(q), math.sin(q)
            out.append(c + V((math.copysign(abs(x) ** power, x) * w, math.copysign(abs(y) ** power, y) * d, z)))
        return out
    wrap = [2 * i / 20 if i <= 10 else 2 - 2 * i / 20 for i in range(21)]
    parts = [sheet([oval(0.215, 0.135, 0.0), oval(0.255, 0.170, 0.20)], "osier", us=[0, 1], vs=None, caps=(False, False))]
    # L'image de l'osier tourne autour du panier.
    layer = parts[0].data.uv_layers["UVMap"]
    for l in parts[0].data.loops:
        p = parts[0].data.vertices[l.vertex_index].co - c
        q = (math.atan2(p.y, p.x) / TAU) % 1.0
        layer.data[l.index].uv = k.A.uv("osier", abs(2 * q - 1), 1 - p.z / 0.20)
    # La nappe du panier, retournée par-dessus le bord, puis bombée : tout est posé dessus.
    rows = [oval(0.262, 0.177, 0.135), oval(0.274, 0.189, 0.205), oval(0.255, 0.170, 0.226), oval(0.16, 0.10, 0.240), oval(0.001, 0.001, 0.248)]
    cloth = sheet(rows, None, caps=(False, False))
    cloth.data.materials.clear()
    cloth.data.materials.append(k.A.mat)
    layer = cloth.data.uv_layers["UVMap"]
    for l in cloth.data.loops:
        p = cloth.data.vertices[l.vertex_index].co - c
        layer.data[l.index].uv = k.A.uv("vichy", 0.5 + p.x * 1.7, 0.5 + p.y * 1.7 + (0.225 - p.z) * 1.5)
    parts.append(cloth)
    # L'anse, plantée au milieu des deux grands côtés, par-dessus la nappe.
    parts.append(pipe([c + V((0, 0.196 * math.cos(t), 0.12 + 0.33 * max(0.0, math.sin(t)) ** 0.8)) for t in [math.pi * i / 12 for i in range(13)]], 0.019, "tresse", sides=6, repeat=3))
    def loaf(at, to, r):
        at, to = V(at), V(to)
        line = [at.lerp(to, t) for t in (0, 0.12, 0.35, 0.65, 0.88, 1)]
        return pipe(line, [r * 0.8, r, r, r, r * 0.72, r * 0.2], "pain", sides=8)
    parts.append(loaf(c + V((-0.165, -0.055, 0.20)), c + V((-0.30, -0.055, 0.56)), 0.046))
    parts.append(loaf(c + V((-0.115, 0.045, 0.20)), c + V((-0.215, 0.060, 0.62)), 0.046))
    # Trois carottes, la tête en haut.
    for i, y in enumerate((-0.088, 0.0, 0.088)):
        foot, head = c + V((0.150, y, 0.19)), c + V((0.205 + 0.012 * (i == 1), y * 1.15, 0.345 + 0.03 * (i == 1)))
        parts.append(pipe([foot, foot.lerp(head, 0.6), head, head + (head - foot).normalized() * 0.012], [0.026, 0.036, 0.036, 0.016], "carotte", sides=7))
        for lean in (-0.5, 0.0, 0.5):
            up = V((0.25, lean * 0.55, 1)).normalized()
            parts.append(pipe([head, head + up * 0.055, head + up * 0.12], [0.008, 0.020, 0.003], "feuille", sides=5))
    # Entre les deux, sous l'anse : une pomme de chaque côté et la part de fromage au milieu.
    for y in (-0.095, 0.100):
        at = c + V((0.030, y, 0.285))
        parts.append(boule(at, (0.055, 0.055, 0.050), "pomme", u=10, v=7))
        parts.append(pipe([at + V((0, 0, 0.040)), at + V((0.012, 0, 0.078))], 0.006, "tige", sides=5))
    wedge = slab([(-0.075, 0.0), (0.065, 0.0), (0.065, 0.075)], 0.075, "ffffff")
    parts.append(pose(habille(wedge, "fromage", 2, 150), c + V((0.035, 0.002, 0.240))))
    basket = group("Panier", parts)
    b.finish([basket], 0.15, 0.30)
    k.A.close([basket])
    print("BATI panier : %d triangles" % sum(len(p.vertices) - 2 for p in basket.data.polygons))
    # La table n'a pas de couleurs de sommets : elle garde ses quatre images.
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False)


ALL = {"feu": feu, "panier": panier}
if __name__ == "__main__":
    wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(ALL)
    for name in wanted:
        ALL[name]()
