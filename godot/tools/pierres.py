"""Les roches du volcan, semées par tools/bake_semis.gd : orgues, blocs de basalte, bombes encore chaudes, éclats
d'obsidienne, cailloux, et l'herbe de cendre qui repousse. Des modèles légers : on en voit des dizaines à la fois.
À relancer depuis godot/ si un modèle change :
blender --background --python tools/pierres.py"""
import bmesh, math, os, random, sys
from mathutils import noise

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from batir import *
from miel import cru, tour
from fleurs import brin
from scarabourg import BASALT, basalte, roche


def commun():
    basalte("basalte", 64, 96)
    pierre("dessus", "a297a6", "857a8a", "bbb1bf", 48, 48, 6)
    a = zone("lave", 48, 48, "ff7a2a")
    dice = random.Random(3)
    for i in range(16):
        x, y, r = dice.randrange(48), dice.randrange(48), dice.uniform(3, 7)
        a.put(np.hypot(a.x - x, a.y - y) < r, ("ffb03c", "ffd45e", "e8552a")[i % 3])


def caillou(at, size, seed, name="basalte", top="dessus", turn=0.0):
    o = s.obj(roche(1.0, seed), "ffffff", True)
    o.data.transform(Matrix.Translation(V(at)) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Diagonal((*size, 1)))
    return habille(o, name, seed, top=top)


def orgues():
    """Un bouquet d'orgues : six pans qui s'emboîtent, cassés à toutes les hauteurs, la braise au fond des joints."""
    debut("orgues")
    commun()
    parts, lights = [], []
    size, step = 0.34, 0.34 * math.sqrt(3) * 1.03
    for i, (q, r) in enumerate(((0, 0), (1, 0), (0, 1), (-1, 1), (-1, 0), (0, -1), (1, -1), (2, -1), (-2, 1))):
        h = (2.15, 1.35, 1.70, 0.85, 1.20, 0.60, 1.00, 0.45, 0.35)[i]
        x, y = (q + r / 2) * step, r * step * 0.866
        o = tourne([(size, -0.35), (size, h - 0.05), (size - 0.05, h), (0.0, h)], None, n=6, at=(x, y, 0), flat=True)
        parts.append(habille(o, "basalte", i, top="dessus"))
    lights.append(tourne([(0.95, -0.02), (0.80, 0.06), (0.0, 0.10)], "lave", n=9))
    parts += [caillou((0.95, 0.72, 0.06), (0.24, 0.20, 0.17), 4), caillou((-0.98, -0.55, 0.05), (0.20, 0.17, 0.14), 6)]
    fin("orgues", [group("Semis", parts), group("Lueur", lights)], 0.4, 0.38)


def bloc_volcan():
    """Un gros bloc tombé du cône, ses éclats au pied, la cendre posée dessus."""
    debut("bloc_volcan")
    commun()
    parts = [caillou((0, 0, 0.42), (1.05, 0.82, 0.86), 2, turn=0.3), caillou((0.98, 0.42, 0.18), (0.46, 0.38, 0.40), 5, turn=1.1),
             caillou((-0.78, 0.72, 0.12), (0.36, 0.30, 0.28), 8), caillou((-0.95, -0.45, 0.06), (0.22, 0.19, 0.17), 9)]
    fin("bloc_volcan", [group("Semis", parts)], 0.5, 0.38)


def bombe():
    """Une bombe de lave à moitié enfoncée dans son cratère : la croûte a éclaté en plaques, et ça rougeoie dessous."""
    debut("bombe_lave")
    commun()
    c = V((0, 0, 0.38))
    core = [boule(c, (0.565, 0.565, 0.565), "lave", u=12, v=8)]
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1)
    # La croûte a cassé comme elle a pu : quelques grandes plaques bosselées, et des fissures plus ou moins larges.
    dice = random.Random(12)
    hearts = [V((dice.gauss(0, 1), dice.gauss(0, 1), dice.gauss(0.25, 1))).normalized() for i in range(9)]
    owner = {f: max(range(9), key=lambda i: hearts[i].dot(f.calc_center_median().normalized())) for f in bm.faces}
    plates = bmesh.new()
    for i in range(9):
        own = [f for f in bm.faces if owner[f] == i and f.calc_center_median().z > -0.72]
        if not own:
            continue
        mid = sum((f.calc_center_median() for f in own), V()) / len(own)
        high = 0.67 + 0.07 * dice.random()
        top, low = {}, {}
        for f in own:
            for v in f.verts:
                if v in top:
                    continue
                edge = any(owner[g] != i for g in v.link_faces)
                way = v.co.lerp(mid, 0.13 + 0.10 * noise.noise(v.co * 4.0)).normalized() if edge else v.co
                top[v] = plates.verts.new(c + way * (high - (0.03 if edge else 0.0) + 0.05 * noise.noise(v.co * 2.6 + V((i, 0, 0)))))
                low[v] = plates.verts.new(c + way * 0.52)
        for f in own:
            plates.faces.new([top[v] for v in f.verts])
            for e in f.edges:
                if any(owner[g] != i for g in e.link_faces) or any(g not in own for g in e.link_faces):
                    l = next(l for l in f.loops if l.edge == e)
                    p, q = l.vert, l.link_loop_next.vert
                    plates.faces.new((top[q], top[p], low[p], low[q]))
    for v in [v for v in plates.verts if not v.link_faces]:
        plates.verts.remove(v)
    bm.free()
    plates.normal_update()
    parts = [habille(s.obj(plates, "ffffff", True), "basalte", 3, top="dessus")]
    # Le bourrelet de terre soulevée, un peu plus haut derrière.
    n = 14
    rings = [[V((r * math.sin(TAU * i / n), r * math.cos(TAU * i / n), z + (0.08 * math.sin(i * 2.3) if 0 < k_ < 3 else 0))) for i in range(n)] for k_, (r, z) in enumerate(((1.28, -0.12), (1.02, 0.12), (0.80, 0.19), (0.58, 0.06)))]
    parts.append(sheet(rings, "basalte", caps=(False, False)))
    fin("bombe_lave", [group("Semis", parts), group("Lueur", core)], 0.4, 0.34)


def obsidienne():
    """Des lames de verre noir, aux reflets violets."""
    debut("obsidienne")
    commun()
    a = zone("verre", 40, 80, "3a2a50")
    a.put(a.x + a.y * 0.35 < 16, "5a4080")
    a.put(np.abs(a.x + a.y * 0.35 - 30) < 2.5, "a98be0")
    a.put(np.abs(a.x + a.y * 0.35 - 36) < 1, "7a5cb4")
    a.put(a.y > 68, "261b36")
    parts = []
    for i, (x, y, h, r, lean, way) in enumerate(((0, 0, 1.55, 0.27, 0.10, 0.4), (0.36, 0.12, 1.05, 0.21, 0.42, 1.2), (-0.34, 0.16, 1.20, 0.22, 0.38, -1.1), (0.06, -0.34, 0.80, 0.18, 0.50, 3.0), (-0.22, -0.26, 0.55, 0.14, 0.62, -2.4))):
        turn = Matrix.Rotation(-way, 3, "Z") @ Matrix.Rotation(-lean, 3, "X")
        o = tourne([(r * 0.86, -0.30), (r, h * 0.45), (r * 0.62, h * 0.80), (0.0, h)], None, n=5, at=(x, y, 0), flat=True, turn=turn, start=i)
        parts.append(habille(o, "verre", i, 30))
    parts += [caillou((0.52, -0.30, 0.02), (0.20, 0.17, 0.12), 3), caillou((-0.55, 0.0, 0.02), (0.17, 0.15, 0.11), 7)]
    fin("obsidienne", [group("Semis", parts)], 0.35, 0.36)


def cailloux():
    debut("cailloux_volcan")
    commun()
    parts = [caillou((0, 0, 0.09), (0.32, 0.26, 0.20), 1), caillou((0.44, 0.14, 0.05), (0.19, 0.16, 0.13), 2), caillou((-0.26, 0.34, 0.04), (0.15, 0.13, 0.11), 3), caillou((0.10, -0.42, 0.03), (0.12, 0.11, 0.08), 4)]
    fin("cailloux_volcan", [group("Semis", parts)], 0.3, 0.30)


def pousse():
    """L'herbe de cendre : ce qui repousse sur la lave froide. Des lames grenat, et des boutons qui couvent."""
    debut("pousse_cendre")
    a = zone("lame", 48, 12, "7a3a4e")
    a.put(a.x < 12, "46283a")
    a.put(a.x > 30, "c0504a")
    a.put(a.x > 40, "ff9a4a")
    a.put(np.abs(a.y - 5.5) < 1, "a8566a")
    zone("tige", 8, 8, "5a3040")
    a = zone("bouton", 16, 16, "ff8a34")
    a.put(a.y < 6, "ffd45e")
    parts, lights = [], []
    dice = random.Random(6)
    for i in range(11):
        a = i * 2.4
        out = V((math.sin(a), math.cos(a), 0))
        l, h = 0.34 + 0.22 * dice.random(), 0.42 + 0.30 * dice.random()
        parts.append(brin([out * 0.05 + V((0, 0, -0.04)), out * l * 0.45 + V((0, 0, h * 0.8)), out * l + V((0, 0, h))], 0.055, "lame", a))
    for i in range(3):
        a = i * 2.1 + 0.5
        p = V((0.16 * math.sin(a), 0.16 * math.cos(a), 0))
        tip = p * 1.9 + V((0, 0, 0.62 + 0.14 * i))
        parts.append(pipe([p, tip], 0.016, "tige", sides=3))
        lights.append(tourne([(0.0, -0.03), (0.065, 0.05), (0.0, 0.17)], "bouton", n=5, at=tuple(tip)))
    fin("pousse_cendre", [group("Semis", parts), group("Lueur", lights)], 0.25, 0.24)


if __name__ == "__main__":
    for make in (orgues, bloc_volcan, bombe, obsidienne, cailloux, pousse):
        make()
