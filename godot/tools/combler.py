"""Comble des lacs dans assets/models/terrain.obj : leur cuvette devient un pré qui ondule à peine.
À lancer depuis godot/ : blender --background --python tools/combler.py
Relancer ensuite tout ce qui lit le relief (voir README) : bake_shore, bake_paths, bake_fences, bake_stones, bake_atlas.
Sans effet sur un lac déjà comblé."""
import numpy as np
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt

FILE = "assets/models/terrain.obj"
# Un point dans chaque lac à combler (x, z du monde) : Miroir, La Virgule, Lune Crochue, Cisailles, Dent de lait.
LAKES = [(-1, -70), (-69, -40), (-56, -122), (101, -40), (-14, 111)]
SCALE = np.array([3.0, 2.0, 3.0])
WATER = -1.0 / 3.0
# Jusqu'où la berge est reprise avec l'eau, en rangs de sommets : au-delà, le pré n'a pas bougé.
BANK = 7

lines = open(FILE, encoding="utf-8").read().split("\n")
where = [i for i, l in enumerate(lines) if l.startswith("v ")]
points = np.array([[float(k) for k in lines[i].split()[1:4]] for i in where]) * SCALE
sheets = [i for i, l in enumerate(lines) if l.startswith("f ")]
faces = np.array([[int(c.split("/")[0]) - 1 for c in lines[i].split()[1:4]] for i in sheets])
fill = np.zeros(len(points), bool)
raw = np.sort(np.vstack([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]]), axis=1)
pairs, times = np.unique(raw, axis=0, return_counts=True)


# Deux lacs n'ont pas de fond : le maillage y a un trou, dont on suit le bord avant d'y poser du sol.
def rims():
    after = {}
    for i, j in pairs[times == 1]:
        after.setdefault(i, []).append(j)
        after.setdefault(j, []).append(i)
    while after:
        first = here = next(iter(after))
        loop = [here]
        while True:
            to = next((k for k in after.pop(here, []) if k in after and k != first), None)
            if to is None:
                break
            loop.append(to)
            here = to
        if len(loop) > 2:
            yield loop


def inside(p, line):
    x0, z0 = line.T
    x1, z1 = np.roll(line, -1, axis=0).T
    cut = (z0 > p[1]) != (z1 > p[1])
    return np.sum(p[0] < x0[cut] + (p[1] - z0[cut]) * (x1[cut] - x0[cut]) / (z1[cut] - z0[cut])) % 2 == 1


for loop in rims():
    line = points[loop][:, [0, 2]]
    if not any(inside(p, line) for p in LAKES):
        continue
    (x0, z0), (x1, z1) = line.min(0), line.max(0)
    if x1 - x0 > 150:
        continue
    more = [(x, z) for x in np.arange(x0, x1, 3.0) for z in np.arange(z0, z1, 3.0)
            if inside((x, z), line) and np.hypot(*(line - (x, z)).T).min() > 1.2]
    spots = [Vector(p) for p in line] + [Vector(p) for p in more]
    rim = [(k, (k + 1) % len(loop)) for k in range(len(loop))]
    out, _, tiles, _, _, _ = delaunay_2d_cdt(spots, rim, [], 1, 1e-4)
    assert len(out) == len(spots), "le bord du trou se croise"
    ids = np.array(loop + list(range(len(points), len(points) + len(more))))
    points = np.vstack([points, [(x, 0.4, z) for x, z in more]])
    fill = np.append(fill, np.ones(len(more), bool))
    # Vers le ciel, comme le reste du sol.
    made = np.array([ids[t] if np.cross(line_a, line_b) < 0 else ids[t][::-1] for t in map(list, tiles)
                     for line_a, line_b in [(np.array(out[t[1]] - out[t[0]]), np.array(out[t[2]] - out[t[0]]))]])
    faces = np.vstack([faces, made])
    fill[loop] = True
    print("trou bouché :", len(loop), "points de bord,", len(made), "facettes")
edges = np.unique(np.sort(np.vstack([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]]), axis=1), axis=0)
a, b = np.vstack([edges, edges[:, ::-1]]).T
wet = points[:, 1] < WATER + 0.05

for x, z in LAKES:
    far = np.hypot(points[:, 0] - x, points[:, 2] - z)
    seed = int(np.argmin(np.where(wet, far, 1e9)))
    if far[seed] > 4:
        continue
    basin = np.zeros(len(points), bool)
    basin[seed] = True
    while True:
        more = b[basin[a] & wet[b] & ~basin[b]]
        if not len(more):
            break
        basin[more] = True
    print("lac", (x, z), basin.sum(), "sommets, de", points[basin].min(0).round(), "à", points[basin].max(0).round())
    fill |= basin
for turn in range(BANK):
    grown = fill.copy()
    grown[b[fill[a]]] = True
    # Une paroi rocheuse au bord de l'eau reste une paroi.
    fill = grown & (points[:, 1] < WATER + 2.2)

# Une membrane tendue entre les bords, puis à peine de relief.
high = points[:, 1].copy()
high[fill] = np.maximum(high[fill], 0.4)
inner = fill[a]
ia, ib = a[inner], b[inner]
count = np.bincount(ia, minlength=len(points))
for turn in range(6000):
    mean = np.bincount(ia, weights=high[ib], minlength=len(points))
    high[fill] = mean[fill] / count[fill]
depth = np.zeros(len(points))
ring = fill.copy()
while ring.any():
    depth[ring] += 1
    edge = ring.copy()
    edge[a[ring[a] & ~ring[b]]] = False
    ring = edge
x, z = points[:, 0], points[:, 2]
swell = 0.55 * np.sin(x * 0.11 + 1.3 * np.sin(z * 0.07)) * np.cos(z * 0.09 + 0.8) + 0.25
high[fill] += (swell * np.minimum(depth / 10.0, 1.0))[fill]
high[fill] = np.maximum(high[fill], WATER + 0.62)
points[fill, 1] = high[fill]

# Les normales du fichier ne servent pas : terrain.gdshader les recalcule par facette.
old = len(where)
for i in np.flatnonzero(fill[:old]):
    lines[where[i]] = "v %.6f %.6f %.6f" % tuple(points[i] / SCALE)
lines[sheets[-1] + 1:sheets[-1] + 1] = ["f %d/1/1 %d/1/1 %d/1/1" % tuple(f + 1) for f in faces[len(sheets):]]
lines[where[-1] + 1:where[-1] + 1] = ["v %.6f %.6f %.6f" % tuple(p / SCALE) for p in points[old:]]
if fill.any():
    open(FILE, "w", encoding="utf-8", newline="\n").write("\n".join(lines))
    print("comblé :", fill.sum(), "sommets, pré entre", high[fill].min().round(2), "et", high[fill].max().round(2), "m")
