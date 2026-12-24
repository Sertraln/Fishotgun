"""Recoud le lapin de base, dont les raccords accrochaient la lumière en traits blancs : corps et jambes deviennent une seule
peau, et l'épaule des bras prend l'orientation du corps.
Refait d'abord player_rounded.glb depuis l'original (characters.py). Le squelette et les animations ne bougent pas d'un octet.
Relancer ensuite famille.py, qui part de ce lapin. Depuis godot/ : blender --background --python tools/couture.py"""
import bpy, json, os, struct, sys
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import characters

PATH = characters.MODELS / "player_rounded.glb"
SEWN = ("body", "legs")
GRAIN = 0.022
# Épaule gauche (os Os.005.L) et angle des bras quand le lapin est au repos.
SHOULDER, DROP = np.array([0.085, 0.94, 0.0]), np.radians(67)
KINDS = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def relax(values, a, b, amount):
    """Rapproche chaque point de la moyenne de ses voisins (arêtes a-b)."""
    total, count = np.zeros_like(values), np.zeros((len(values), 1))
    for i, j in ((a, b), (b, a)):
        np.add.at(total, i, values[j])
        np.add.at(count, i, 1)
    return values + (total / np.maximum(count, 1) - values) * amount


def shoulders(doc, data, p, n, faces):
    """Bras baissés, chaque point proche du corps prend l'orientation du corps : la lumière passe de l'un à l'autre."""
    skin = BVHTree.FromPolygons(p.tolist(), faces.tolist())
    for prim in doc["meshes"][next(o for o in doc["nodes"] if o["name"] == "arms")["mesh"]]["primitives"]:
        spots, turns = (read(doc, data, prim["attributes"][k]).astype(float) for k in ("POSITION", "NORMAL"))
        for i, (q, t) in enumerate(zip(spots, turns)):
            s = -1.0 if q[0] < 0 else 1.0
            drop = np.array([[np.cos(DROP), np.sin(DROP) * s, 0], [-np.sin(DROP) * s, np.cos(DROP), 0], [0, 0, 1]])
            hub = SHOULDER * (s, 1, 1)
            hit, _, face, far = skin.find_nearest(Vector(drop @ (q - hub) + hub))
            near = 1 / (np.linalg.norm(p[faces[face]] - np.array(hit), axis=1) + 1e-4)
            like = drop.T @ (n[faces[face]] * near[:, None]).sum(0)
            # À l'intérieur du corps ou au ras : comme lui. Plus loin, et vers la main : le bras seul.
            inside = (np.array(hit) - (drop @ (q - hub) + hub)) @ n[faces[face][0]] > 0
            k = (1.0 if inside else np.clip(1.25 - far / 0.09, 0, 1)) * np.clip((0.36 - np.linalg.norm(q - hub)) / 0.16, 0, 1)
            t[:] = t * (1 - k) + like / np.linalg.norm(like) * k
        _, first, same = np.unique(spots.round(4), axis=0, return_index=True, return_inverse=True)
        same, soft = same.ravel(), turns[first]
        a, b, c = same[read(doc, data, prim["indices"]).reshape(-1, 3)].T
        for _ in range(5):
            soft = relax(soft, np.concatenate([a, b, c]), np.concatenate([b, c, a]), 0.5)
        turns = soft[same]
        turns /= np.linalg.norm(turns, axis=1, keepdims=True)
        acc = doc["accessors"][prim["attributes"]["NORMAL"]]
        view = doc["bufferViews"][acc["bufferView"]]
        start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
        for i, t in enumerate(turns):
            struct.pack_into("<3f", data, start + i * view.get("byteStride", 12), *t)


def read(doc, data, index):
    acc = doc["accessors"][index]
    view = doc["bufferViews"][acc["bufferView"]]
    kind, wide = np.dtype(KINDS[acc["componentType"]]), WIDE[acc["type"]]
    start, step = view.get("byteOffset", 0) + acc.get("byteOffset", 0), view.get("byteStride", kind.itemsize * wide)
    return np.array([np.frombuffer(data, kind, wide, start + i * step) for i in range(acc["count"])])


def sew(doc, data):
    """Une seule surface autour des morceaux : (points, normales, os, poids, triangles), repère du fichier."""
    spots, tris, loads, owner = [], [], [], []
    for k, name in enumerate(SEWN):
        node = next(n for n in doc["nodes"] if n["name"] == name)
        assert not {"translation", "rotation", "scale", "matrix"} & set(node), "morceau déplacé : à remettre dans le repère commun"
        for prim in doc["meshes"][node["mesh"]]["primitives"]:
            at = prim["attributes"]
            first = sum(map(len, spots))
            spots.append(read(doc, data, at["POSITION"]))
            tris.append(read(doc, data, prim["indices"]).reshape(-1, 3).astype(int) + first)
            j, w = read(doc, data, at["JOINTS_0"]).astype(int), read(doc, data, at["WEIGHTS_0"]).astype(float)
            full = np.zeros((len(j), 32))
            np.add.at(full, (np.arange(len(j))[:, None], j), w)
            loads.append(full / full.sum(1, keepdims=True))
            owner += [k] * len(j)
    spots, tris, loads, owner = *map(np.concatenate, (spots, tris, loads)), np.array(owner)

    me = bpy.data.meshes.new("peau")
    me.from_pydata(spots.tolist(), [], tris.tolist())
    o = bpy.data.objects.new("peau", me)
    bpy.context.scene.collection.objects.link(o)
    for kind, values in (("WELD", {"merge_threshold": 1e-4}), ("REMESH", {"mode": "VOXEL", "voxel_size": GRAIN})):
        mod = o.modifiers.new(kind, kind)
        for key, value in values.items():
            setattr(mod, key, value)
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    p = np.array([v.co for v in me.vertices])
    a, b = np.array([e.vertices for e in me.edges]).T

    # Près d'un raccord (deux morceaux à portée), on lisse beaucoup : le pli s'arrondit. Ailleurs, à peine.
    trees = [BVHTree.FromPolygons(spots.tolist(), tris[owner[tris[:, 0]] == k].tolist()) for k in range(len(SEWN))]
    far = np.array([sorted(t.find_nearest(Vector(q))[3] for t in trees)[1] for q in p])
    joint = np.clip(1.6 - far / 0.045, 0.0, 1.0)[:, None]
    for _ in range(14):
        p = relax(p, a, b, 0.10 + 0.55 * joint)
    # Les poids viennent du morceau le plus proche, puis se fondent sur quelques centimètres.
    w = np.zeros((len(p), 32))
    for i, q in enumerate(p):
        k = min(range(len(trees)), key=lambda k: trees[k].find_nearest(Vector(q))[3])
        near = np.where(owner == k)[0]
        d = np.linalg.norm(spots[near] - q, axis=1)
        close = near[np.argsort(d)[:6]]
        d = 1 / (np.linalg.norm(spots[close] - q, axis=1) + 1e-4)
        w[i] = (loads[close] * d[:, None]).sum(0) / d.sum()
    for _ in range(12):
        w = relax(w, a, b, 0.3 + 0.5 * joint)

    me.vertices.foreach_set("co", p.ravel())
    me.update()
    me.calc_loop_triangles()
    faces = np.array([t.vertices for t in me.loop_triangles])
    # Orientation adoucie : le bord entre lumière et ombre reste une courbe franche, sans vaguelettes.
    n = np.array([v.normal for v in me.vertices])
    for _ in range(10):
        n = relax(n, a, b, 0.6)
    order = np.argsort(-w, axis=1)[:, :4]
    top = np.take_along_axis(w, order, 1)
    return p, n, order, top / top.sum(1, keepdims=True), faces


def unfold(p, n, faces):
    """Devant et derrière à plat, dans la colonne de gauche de la texture, là où il n'y a que du pelage."""
    front = n[faces].mean(1)[:, 2] <= 0
    pairs, where = np.unique(np.stack([faces.ravel(), np.repeat(front, 3)], 1), axis=0, return_inverse=True)
    at, side = pairs[:, 0], pairs[:, 1]
    low, high = p.min(0), p.max(0)
    size = min(0.36 / (high[0] - low[0]), 0.47 / (high[1] - low[1]))
    uv = np.stack([0.01 + (p[at, 0] - low[0]) * size, np.where(side, 0.49, 0.98) - (p[at, 1] - low[1]) * size], 1)
    return at, uv, where.reshape(-1, 3)


def main():
    characters.rebuild("player")
    raw = PATH.read_bytes()
    length = struct.unpack_from("<I", raw, 12)[0]
    doc, data = json.loads(raw[20:20 + length]), bytearray(raw[28 + length:])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    p, n, bones, loads, faces = sew(doc, data)
    shoulders(doc, data, p, n, faces)
    at, uv, faces = unfold(p, n, faces)

    def add(values, kind, shape, target, **more):
        data.extend(b"\0" * (-len(data) % 4))
        blob = values.astype(KINDS[kind]).tobytes()
        doc["bufferViews"].append({"buffer": 0, "byteOffset": len(data), "byteLength": len(blob), "target": target})
        data.extend(blob)
        doc["accessors"].append({"bufferView": len(doc["bufferViews"]) - 1, "componentType": kind, "count": len(values), "type": shape, **more})
        return len(doc["accessors"]) - 1

    q = p[at].astype("<f4")
    nodes = {o["name"]: o for o in doc["nodes"]}
    prim = doc["meshes"][nodes["body"]["mesh"]]["primitives"][0]
    prim["attributes"] = {
        "POSITION": add(q, 5126, "VEC3", 34962, min=q.min(0).tolist(), max=q.max(0).tolist()),
        "NORMAL": add(n[at], 5126, "VEC3", 34962), "TEXCOORD_0": add(uv, 5126, "VEC2", 34962),
        "JOINTS_0": add(bones[at], 5121, "VEC4", 34962), "WEIGHTS_0": add(loads[at], 5126, "VEC4", 34962)}
    prim["indices"] = add(faces.ravel(), 5123, "SCALAR", 34963)
    # Les jambes sont dans la peau : leur nœud disparaît de la scène, le reste garde sa place.
    gone = {i for i, o in enumerate(doc["nodes"]) if o["name"] in SEWN[1:]}
    for i in gone:
        doc["nodes"][i] = {"name": "vide"}
    for holder in doc["nodes"] + doc["scenes"]:
        key = "children" if "children" in holder else "nodes"
        if key in holder:
            holder[key] = [i for i in holder[key] if i not in gone]
    doc["buffers"][0]["byteLength"] = len(data)
    data.extend(b"\0" * (-len(data) % 4))
    head = json.dumps(doc, separators=(",", ":")).encode()
    head += b" " * (-len(head) % 4)
    PATH.write_bytes(struct.pack("<4sIII4s", b"glTF", 2, 28 + len(head) + len(data), len(head), b"JSON") + head
        + struct.pack("<I4s", len(data), b"BIN\0") + data)
    print("peau", len(at), "points", len(faces), "triangles")


if __name__ == "__main__":
    main()
