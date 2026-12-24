"""Rebuild the rounded variants from the original rigged GLBs. No dependencies."""
import json
import math
from pathlib import Path
import struct

MODELS = Path(__file__).resolve().parents[1] / "assets/models"
# Cosine of the angle beyond which an edge stays sharp (60 degrees).
SHARP = 0.5
SOFT = ("head", "body", "legs", "arms", "ears", "tail")


def soften(doc, data, prim):
    """Give corners that share a place the same normal, unless they form a sharp angle.

    Flat facets would cut the edge of the shadow (and the outline) into staircases.
    """
    def cursors(semantic):
        acc = doc["accessors"][prim["attributes"][semantic]]
        view = doc["bufferViews"][acc["bufferView"]]
        offset = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
        return [offset + i * view.get("byteStride", 12) for i in range(acc["count"])]
    places = [tuple(round(x, 4) for x in struct.unpack_from("<3f", data, c)) for c in cursors("POSITION")]
    at = cursors("NORMAL")
    normals = [struct.unpack_from("<3f", data, c) for c in at]
    corners = {}
    for place, normal in zip(places, normals):
        corners.setdefault(place, set()).add(tuple(round(x, 3) for x in normal))
    for place, normal, cursor in zip(places, normals, at):
        near = [n for n in corners[place] if sum(a * b for a, b in zip(n, normal)) > SHARP]
        total = [sum(axis) for axis in zip(*near)] or normal
        norm = math.hypot(*total) or 1
        struct.pack_into("<3f", data, cursor, *(x / norm for x in total))


def rebuild(name):
    source = (MODELS / f"{name}.glb").read_bytes()
    length, kind = struct.unpack_from("<I4s", source, 12)
    assert kind == b"JSON"
    doc = json.loads(source[20:20 + length])
    data = bytearray(source[28 + length:])
    # Scale around each attachment, leaving joints, UVs and animations intact.
    parts = {
        "head": ((0, 1.48, 0), (0.945, 1.025, 0.99)),
        "body": ((0, .74, 0), (1.13, .97, 1.085)),
        "legs": ((0, .02, 0), (1.06, 1, 1.11)),
        "arms": ((0, .94, 0), (1, 1.08, 1.09)),
        "ears": ((0, 1.90, 0), (1, .90, 1.10)),
    }
    if name == "Shopkeeper":
        # Preserve the fit of the cap and apron.
        parts.pop("body")
        parts.pop("ears")
        parts["head"] = ((0, 1.94, 0), (.97, 1, 1))
    done = set()
    for node in doc["nodes"]:
        if node["name"] not in parts or "mesh" not in node:
            continue
        pivot, scale = parts[node["name"]]
        for prim in doc["meshes"][node["mesh"]]["primitives"]:
            for semantic in ("POSITION", "NORMAL", "TANGENT"):
                index = prim["attributes"].get(semantic)
                if index is None or index in done:
                    continue
                done.add(index)
                acc = doc["accessors"][index]
                view = doc["bufferViews"][acc["bufferView"]]
                assert acc["componentType"] == 5126 and "sparse" not in acc
                offset = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
                stride = view.get("byteStride", 16 if semantic == "TANGENT" else 12)
                coords = []
                for i in range(acc["count"]):
                    cursor = offset + i * stride
                    v = struct.unpack_from("<3f", data, cursor)
                    if semantic == "POSITION":
                        v = [p + (x - p) * s for x, p, s in zip(v, pivot, scale)]
                    else:
                        v = [x / s if semantic == "NORMAL" else x * s for x, s in zip(v, scale)]
                        norm = math.hypot(*v) or 1
                        v = [x / norm for x in v]
                    struct.pack_into("<3f", data, cursor, *v)
                    coords.append(v)
                if semantic == "POSITION":
                    acc["min"] = list(map(min, zip(*coords)))
                    acc["max"] = list(map(max, zip(*coords)))
    assert done
    for node in doc["nodes"]:
        if node["name"] in SOFT and "mesh" in node:
            for prim in doc["meshes"][node["mesh"]]["primitives"]:
                soften(doc, data, prim)
    for image in doc["images"]:
        path = MODELS / (name + "_" + image["name"] + ".png")
        assert path.exists()
        image.pop("bufferView")
        image["uri"] = path.name
    header = json.dumps(doc, separators=(",", ":")).encode()
    header += b" " * (-len(header) % 4)
    start = struct.pack("<4sIII4s", b"glTF", 2, 28 + len(header) + len(data), len(header), b"JSON")
    (MODELS / f"{name}_rounded.glb").write_bytes(start + header + struct.pack("<I4s", len(data), b"BIN\0") + data)


if __name__ == "__main__":
    for character in ("player", "Shopkeeper"):
        rebuild(character)
