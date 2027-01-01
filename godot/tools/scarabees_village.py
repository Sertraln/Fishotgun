"""Sculpte les scarabées du village du volcan, avec les outils de scarabee.py (Scarabert) :
Scarabienvenue qui accueille, Scarabosse le vieux fou aux œufs de phénix, Scarabraise le forgeron, Scarabarre le garde.
À relancer depuis godot/ si un modèle change :
blender --background --python tools/scarabees_village.py [-- accueil ancien forgeron garde]
Chacun a les nœuds « Corps », « Tete » et « Bras » (le bras qui bouge, pivot à l'épaule)."""
import math, os, sys
from mathutils import Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import scarabee as s_
from scarabee import ball, tube, lathe, patch, curve, group, export, reset, rot, limb, elytra, trunk, collar, feeler, skull, scarf, on_head, BLACK, WHITE
from visage import visage


def bloom(at, out, size, petal, heart="ffd257"):
    """Une fleur à cinq pétales, tournée vers « out »."""
    flat = Vector(out).normalized().to_track_quat("Z", "Y").to_matrix()
    parts = []
    for k in range(5):
        a = math.tau * k / 5
        parts.append(ball(Vector(at) + flat @ Vector((math.cos(a) * size * 0.62, math.sin(a) * size * 0.62, 0)), (size * 0.52, size * 0.52, size * 0.24), petal, turn=flat, u=10, v=6))
    parts.append(ball(Vector(at) + flat @ Vector((0, 0, size * 0.18)), (size * 0.36, size * 0.36, size * 0.26), heart, turn=flat, u=10, v=6))
    return parts


def greeter():
    """L'accueil : une coccinelle ronde comme un ballon, ravie, un collier de grosses fleurs autour du cou."""
    reset()
    SKIN, SKIN2 = "2b3f52", "4f7a8c"
    SHELL = ("d23a2e", "ee5b42", "ffc2a0")
    parts = trunk(SKIN, "f7ead0", "e4c99a", "f0b04a", at=(0, 0.03, 0.62), r=(0.38, 0.34, 0.44), bands=3)
    parts += elytra(SHELL, at=(0, -0.08, 0.68), r=(0.58, 0.52, 0.60), spread=0.08,
        spots=(((0.55, 0.45, 0.125), (1.15, 0.05, 0.135), (0.45, -0.25, 0.125), (1.45, 0.55, 0.095), (1.25, -0.55, 0.10)), "241a22"))
    parts += collar(SHELL, at=(0, -0.04, 1.04), r=(0.46, 0.37, 0.22))
    # Neuf grosses fleurs : on doit les voir de loin.
    for k in range(9):
        a = math.tau * k / 9
        parts += bloom((0.35 * math.sin(a), 0.05 + 0.33 * math.cos(a), 1.055 - 0.09 * math.cos(a)), (math.sin(a), math.cos(a), 0.30), 0.145, ("ff8fb1", "fff4d8", "ffd257")[k % 3], "e8553f" if k % 3 == 2 else "ffb03c")
    # À gauche, une noix de coco et son parasol ; en bas, deux mains jointes de plaisir.
    parts += limb([(-0.36, 0.04, 0.94), (-0.72, 0.14, 0.80), (-0.62, 0.42, 0.90)], SKIN, SKIN2)
    parts.append(ball((-0.62, 0.46, 1.05), (0.155, 0.155, 0.14), "7a4a2e", keep=lambda p: p.z < 0.55))
    parts.append(lathe([(0.0, 0.075), (0.125, 0.075), (0.14, 0.085)], (-0.62, 0.46, 1.05), WHITE, n=20))
    parts.append(tube([(-0.56, 0.45, 1.08), (-0.50, 0.46, 1.34)], 0.022, "ee5b42", sides=6))
    parts.append(tube([(-0.68, 0.46, 1.08), (-0.74, 0.47, 1.36)], 0.012, "8a5636", sides=5))
    parts.append(lathe([(0.0, 0.09), (0.19, 0.0), (0.18, -0.012), (0.0, 0.06)], (-0.745, 0.47, 1.32), "46c08c", rot(0.25, -0.25), 10))
    for s in (-1, 1):
        parts += limb([(0.31 * s, 0.14, 0.68), (0.42 * s, 0.36, 0.58), (0.07 * s, 0.47, 0.66)], SKIN, SKIN2, r=0.055, claw=False)
    group("Corps", parts)

    # Le bras droit, levé : il salue.
    group("Bras", limb([(0.36, 0.0, 0.96), (0.72, 0.06, 1.02), (0.76, 0.12, 1.42)], SKIN, SKIN2, r=0.072), (0.36, 0.0, 0.96))

    parts = skull(SKIN, "f7ead0", at=(0, 0.14, 1.32), r=(0.42, 0.35, 0.32))
    for s in (-1, 1):
        parts += feeler(s, "ffb03c", (0.15, 0.06, 1.60), (0.26, 0.10, 1.92), (0.48, 0.18, 1.94), 0.115)
    parts += bloom((0.30, 0.14, 1.60), (0.6, 0.45, 0.6), 0.19, "ff8fb1")
    visage("scarabienvenue", group("Tete", parts, (0, 0, 1.08)), s_.HEAD_AT, s_.HEAD_R, {"eyes": "rond", "halo": "f7ead0", "at": (56, -10), "lashes": True, "cheeks": {"ff8f7a": (92, 30)}, "nose": (BLACK, 20, 9), "mouth": "rire", "lips": 46})
    export("scarabienvenue.glb")


def elder():
    """L'ancien : un bousier tout voûté sous sa carapace. D'autres roulent une boule : lui, un œuf plus gros que sa tête."""
    reset()
    SKIN, SKIN2 = "5d5476", "9688b8"
    SHELL = ("553a68", "7e5796", "d9b2e8")
    BEARD, BEARD2 = "f7f2e6", "d8cfcf"
    parts = trunk(SKIN, "d8c6c0", "b39fa8", SKIN2, at=(0, 0.06, 0.52), r=(0.34, 0.31, 0.38), stance=0.17, bands=3)
    parts += elytra(SHELL, at=(0, -0.16, 0.72), r=(0.50, 0.46, 0.60), spread=0.15, lean=-0.42)
    parts += collar(SHELL, at=(0, 0.05, 0.96), r=(0.44, 0.36, 0.22))
    # Un pansement en croix sur la bosse, un éclat qui manque.
    for turn in (0.75, -0.75):
        d = Vector((math.cos(turn), 0.05, math.sin(turn))) * 0.15
        c = Vector((-0.24, -0.645, 0.86))
        parts.append(tube([c - d, c + Vector((0, -0.03, 0)), c + d], 0.045, "f2e2b8", sides=4, squash=0.35))
    parts.append(tube([(0.20, -0.62, 1.06), (0.27, -0.66, 0.92), (0.19, -0.68, 0.84), (0.28, -0.66, 0.70)], [0.004, 0.020, 0.020, 0.004], BLACK, sides=5))
    # Un col de plumes de phénix.
    for k in range(11):
        a = math.tau * k / 11 + 0.2
        base = Vector((0.33 * math.sin(a), 0.10 + 0.29 * math.cos(a), 0.99))
        out = Vector((math.sin(a), math.cos(a), 0.05 - 0.35 * (k % 2)))
        parts.append(tube([base, base + out * 0.13, base + out * 0.22, base + out * 0.29 + Vector((0, 0, -0.03))], [0.03, 0.080, 0.062, 0.004], ("ef5a2c", "ffb233", "d8362c")[k % 3], sides=7, squash=0.35))
    # Trois bras autour du gros œuf de pierre, qu'il ne lâche jamais.
    parts += limb([(-0.32, 0.12, 0.84), (-0.62, 0.32, 0.66), (-0.38, 0.52, 0.52)], SKIN, SKIN2)
    for s in (-1, 1):
        parts += limb([(0.27 * s, 0.18, 0.58), (0.42 * s, 0.40, 0.36), (0.20 * s, 0.60, 0.30)], SKIN, SKIN2, r=0.055, claw=False)
    egg = Vector((-0.12, 0.54, 0.46))
    parts.append(ball(egg, (0.20, 0.19, 0.25), "a89c9c", bend=lambda p: Vector((p.x * (1 - 0.18 * p.z), p.y * (1 - 0.18 * p.z), p.z))))
    for x, z, size in ((-0.07, 0.09, 0.045), (0.08, -0.03, 0.055), (-0.03, -0.11, 0.035)):
        parts.append(ball(egg + Vector((x, 0.175 - 0.6 * abs(z) * 0.3, z)), (size, 0.02, size), "ff8a3a", u=10, v=6))
    group("Corps", parts)

    # Le bras droit et sa canne tordue, une plume pendue au bout.
    parts = limb([(0.32, 0.08, 0.86), (0.64, 0.18, 0.72), (0.62, 0.40, 0.78)], SKIN, SKIN2)
    cane = [(0.64, 0.44, 0.02), (0.60, 0.43, 0.40), (0.645, 0.44, 0.80), (0.61, 0.44, 1.20), (0.66, 0.43, 1.50), (0.76, 0.43, 1.66), (0.90, 0.43, 1.60), (0.88, 0.43, 1.47)]
    parts.append(tube(cane, [0.042, 0.040, 0.046, 0.044, 0.050, 0.050, 0.042, 0.018], "7a4a2e", sides=8))
    parts.append(tube([(0.88, 0.44, 1.50), (0.90, 0.44, 1.36), (0.88, 0.44, 1.20), (0.85, 0.44, 1.06)], [0.014, 0.070, 0.058, 0.004], "ffb233", sides=7, squash=0.35))
    group("Bras", parts, (0.32, 0.08, 0.86))

    parts = skull(SKIN, SKIN2, at=(0, 0.28, 1.12), r=(0.40, 0.34, 0.29))
    # Barbe jusqu'aux genoux.
    for k in range(7):
        t = k / 6 * 2 - 1
        a = on_head(0.30 * t, 0.985 + 0.09 * t * t, 0.0)
        low = 0.36 + 0.36 * abs(t) ** 1.4
        tip = Vector((0.16 * t, 0.76 - 0.06 * abs(t), low))
        parts.append(tube(curve(a, Vector((0.27 * t, 0.84 - 0.10 * abs(t), (a.z + low) / 2 + 0.06)), tip, 8), [0.075, 0.100, 0.104, 0.096, 0.080, 0.060, 0.034, 0.004], BEARD if k % 2 == 0 else BEARD2, sides=8))
    for s in (-1, 1):
        parts.append(tube(curve(on_head(0.03 * s, 0.975, 0.05), Vector((0.24 * s, 0.80, 0.93)), Vector((0.50 * s, 0.62, 0.90 + 0.05 * s)), 8), [0.042, 0.058, 0.062, 0.058, 0.050, 0.038, 0.022, 0.004], BEARD, sides=8))
    # Antennes : l'une pend, l'autre a pris la foudre.
    parts.append(tube([(-0.26, 0.22, 1.32), (-0.50, 0.28, 1.50), (-0.42, 0.30, 1.64), (-0.62, 0.32, 1.74), (-0.56, 0.33, 1.90)], [0.026, 0.026, 0.024, 0.022, 0.012], BLACK, sides=6))
    parts.append(tube(curve((0.26, 0.22, 1.32), (0.58, 0.32, 1.56), (0.66, 0.38, 1.18), 8), 0.024, BLACK, sides=6))
    parts.append(ball((0.66, 0.38, 1.14), (0.065, 0.055, 0.072), SHELL[2]))
    # Une demi-coquille en guise de chapeau, cassée en dents de scie.
    shell, tip = Vector((0.02, 0.20, 1.295)), rot(-0.12, 0.16)
    jag = lambda a: 0.02 + 0.13 * abs(((a * 8 / math.tau) % 1.0) * 2 - 1)
    dome = lambda a, k, puff: shell + tip @ Vector((math.cos(a) * (0.37 + puff) * math.cos(k), math.sin(a) * (0.35 + puff) * math.cos(k), (0.44 + puff) * math.sin(k)))
    parts.append(patch(lambda u, v: dome(math.tau * u, jag(math.tau * u) + (math.pi / 2 - jag(math.tau * u)) * v, 0.022), "ffedcc", 64, 12))
    parts.append(patch(lambda u, v: dome(math.tau * (1 - u), jag(math.tau * u) + 0.5 * v, 0.0), "e0b98a", 64, 4))
    for a, k, size in ((1.5, 0.75, 0.095), (0.5, 0.60, 0.075), (2.7, 0.60, 0.085), (4.4, 0.65, 0.095), (3.5, 1.15, 0.06), (5.6, 0.95, 0.06)):
        p = dome(a, k, 0.024)
        parts.append(ball(p, (size, size, 0.014), "ff7a34", turn=(p - shell).normalized().to_track_quat("Z", "Y").to_matrix(), u=12, v=6))
    # Un œil grand ouvert où tout tourne, l'autre qui dort à moitié ; des sourcils en bataille.
    visage("scarabosse", group("Tete", parts, (0, 0.14, 0.94)), s_.HEAD_AT, s_.HEAD_R, {"eyes": ("arche", "spirale"), "halo": "e9dcf2", "at": (54, -16), "lid": (0.42, -0.18, SKIN2), "brows": (BEARD, 38, -0.15, 0.30, 13), "nose": ("f0b6cf", 14, 17)})
    export("scarabosse.glb")


def smith():
    """Le forgeron : un lucane, des mandibules plus grandes que lui, et la braise qui passe entre les plaques."""
    reset()
    SKIN, SKIN2 = "5a2c30", "8f4c48"
    SHELL = ("2a2230", "4d3a4a", "b98a6a")
    HORN, HORN2 = "33202a", "7a4640"
    LAVA, HOT, LEATHER, LEATHER2, IRON = "ff7a2a", "ffd257", "9a6440", "5f3b2c", "85828f"
    parts = trunk(SKIN, SKIN2, SKIN, "2a2230", at=(0, 0.02, 0.76), r=(0.46, 0.39, 0.50), stance=0.21, bands=4)
    parts += elytra(SHELL, at=(0, -0.12, 0.84), r=(0.62, 0.48, 0.70), spread=0.10)
    # La braise court dans les fentes de la carapace.
    parts.append(tube([(0, -0.52, 1.36), (0, -0.60, 0.94), (0, -0.56, 0.46)], 0.040, LAVA, sides=6))
    parts.append(tube([(0, -0.55, 1.28), (0, -0.632, 0.94), (0, -0.59, 0.58)], 0.018, HOT, sides=5))
    for s in (-1, 1):
        for path in (((0.03, -0.60, 1.12), (0.20, -0.615, 1.18), (0.30, -0.555, 1.04), (0.46, -0.45, 1.10)), ((0.03, -0.62, 0.78), (0.18, -0.615, 0.68), (0.30, -0.565, 0.78), (0.44, -0.46, 0.66))):
            parts.append(tube([(x * s, y, z) for x, y, z in path], [0.024, 0.030, 0.024, 0.004], LAVA, sides=5))
    parts += collar(SHELL, at=(0, -0.04, 1.26), r=(0.60, 0.44, 0.26))
    # Le tablier : du cou aux genoux, avec sa grosse ceinture.
    skin = lambda a, z, puff: Vector((math.sin(a) * (0.46 * math.sqrt(max(0.0, 1 - ((z - 0.76) / 0.50) ** 2)) + puff), 0.02 + math.cos(a) * (0.39 * math.sqrt(max(0.0, 1 - ((z - 0.76) / 0.50) ** 2)) + puff), z))
    parts.append(patch(lambda u, v: skin((u - 0.5) * 2 * (0.92 - 0.40 * v * v), 0.52 + 0.62 * v, 0.055), LEATHER, 22, 10))
    hem = lambda u, v, puff: Vector((skin((u - 0.5) * 1.84, 0.54, puff).x * (1.10 - 0.08 * v), skin((u - 0.5) * 1.84, 0.54, puff).y * (1.10 - 0.08 * v), 0.17 + 0.38 * v))
    parts.append(patch(lambda u, v: hem(u, v, 0.055), LEATHER, 22, 4))
    parts.append(patch(lambda u, v: hem(1 - u, v, 0.050), LEATHER2, 22, 4))
    parts.append(tube([skin(math.tau * i / 28, 0.56, 0.055) for i in range(29)], 0.045, LEATHER2, sides=7))
    parts.append(ball(skin(0, 0.56, 0.09), (0.095, 0.04, 0.085), "ffc93c", u=12, v=8))
    for a, z, size in ((0.45, 0.80, 0.045), (-0.40, 0.98, 0.036), (-0.15, 0.36, 0.045)):
        p = skin(a, max(z, 0.54), 0.062)
        parts.append(ball((p.x, p.y + (0.02 if z < 0.5 else 0.0), z), (size, 0.012, size), "2b1a14", u=10, v=6))
    # À gauche, un poing sur la hanche ; en bas, il croise les bras.
    parts += limb([(-0.50, 0.02, 1.14), (-0.94, 0.08, 0.98), (-0.64, 0.26, 0.70)], SKIN, SKIN2, r=0.105)
    parts += limb([(-0.40, 0.18, 0.86), (-0.54, 0.44, 0.76), (0.08, 0.58, 0.82)], SKIN, SKIN2, r=0.072, claw=False)
    parts += limb([(0.40, 0.18, 0.86), (0.54, 0.44, 0.78), (-0.06, 0.60, 0.92)], SKIN, SKIN2, r=0.072, claw=False)
    group("Corps", parts)

    # Le bras droit et le marteau, posé sur l'épaule.
    grip = Vector((0.72, 0.38, 1.04))
    way = Vector((0.12, -0.42, 0.90)).normalized()
    head = grip + way * 0.86
    parts = limb([(0.46, 0.0, 1.16), (0.90, 0.08, 0.94), tuple(grip)], SKIN, SKIN2, r=0.110, claw=False)
    parts.append(tube([grip - way * 0.26, grip + way * 0.30, head], [0.048, 0.046, 0.052], "7a4a2e", sides=8))
    side = way.cross(Vector((1, 0, 0))).normalized()
    parts.append(tube([head - side * 0.27, head - side * 0.23, head + side * 0.23, head + side * 0.27], [0.150, 0.180, 0.180, 0.150], IRON, sides=8, flat=True))
    parts.append(tube([head - side * 0.06, head + side * 0.06], 0.196, "4a4654", sides=8, flat=True))
    parts.append(ball(head + side * 0.262, (0.120, 0.05, 0.120), LAVA, u=10, v=8, turn=side.to_track_quat("Y", "Z").to_matrix()))
    group("Bras", parts, (0.46, 0.0, 1.16))

    parts = skull(SKIN, "e6b48c", at=(0, 0.14, 1.56), r=(0.44, 0.37, 0.32))
    for s in (-1, 1):
        # Les grandes mandibules du lucane, et leurs dents.
        jaw = curve((0.24 * s, 0.42, 1.42), (0.98 * s, 0.86, 1.62), (0.30 * s, 0.72, 2.36), 14)
        parts.append(tube(jaw, [0.110, 0.118, 0.120, 0.119, 0.116, 0.111, 0.105, 0.098, 0.090, 0.080, 0.068, 0.054, 0.036, 0.006], HORN, sides=12))
        parts.append(tube([p + Vector((0.045 * s, 0.055, 0.02)) for p in jaw[2:12]], [0.020, 0.042, 0.048, 0.048, 0.046, 0.042, 0.038, 0.030, 0.022, 0.005], HORN2, sides=6))
        for i, size in ((6, 0.20), (9, 0.16), (11, 0.12)):
            a = Vector(jaw[i])
            parts.append(tube([a, a + Vector((-0.6 * size * s, 0.0, 0.10 * size)), a + Vector((-1.15 * size * s, -0.01, 0.45 * size))], [0.070, 0.052, 0.004], HORN, sides=8))
        parts += feeler(s, LAVA, (0.30, 0.02, 1.70), (0.54, 0.0, 1.86), (0.66, 0.04, 1.76), 0.085)
    # Le bandana, noué derrière.
    tilt, c = rot(-0.14), Vector((0, 0.12, 1.72))
    parts.append(lathe([(0.0, 0.22), (0.16, 0.205), (0.30, 0.145), (0.385, 0.05), (0.405, -0.03), (0.395, -0.055)], c, "c8463a", tilt, 32, (1.04, 0.90)))
    parts.append(lathe([(0.40, -0.075), (0.43, -0.045), (0.425, 0.010), (0.40, 0.022)], c, "ffd257", tilt, 32, (1.04, 0.90)))
    parts.append(ball((0, -0.24, 1.72), (0.085, 0.07, 0.07), "c8463a"))
    for a, b in (((0.03, -0.26, 1.70), (0.20, -0.42, 1.50)), ((-0.03, -0.26, 1.70), (-0.12, -0.46, 1.44))):
        parts.append(tube([a, (Vector(a) + Vector(b)) / 2 + Vector((0, -0.03, 0.02)), b], [0.036, 0.080, 0.012], "c8463a", sides=7, squash=0.4))
    visage("scarabraise", group("Tete", parts, (0, 0, 1.30)), s_.HEAD_AT, s_.HEAD_R, {"halo": "e6b48c", "at": (50, 2), "lid": (0.28, 0.32, HORN2), "nose": (HORN, 26, 13), "mouth": "moue", "lips": 54})
    export("scarabraise.glb")


def guard():
    """Le garde de la route du volcan : un goliath en rayures, un képi trop petit, une barrière et une écharpe."""
    reset()
    SKIN, SKIN2 = "33333f", "6d6c80"
    SHELL = ("e9dcc0", "fff6e0", "ffffff")
    parts = trunk(SKIN, "d8c8a4", "b8a47e", "4a3440", at=(0, 0.03, 0.72), r=(0.44, 0.37, 0.48), stance=0.21)
    parts += elytra(SHELL, at=(0, -0.10, 0.80), r=(0.62, 0.48, 0.68), spread=0.08, rim=0.044)
    # Les grandes rayures noires du goliath.
    for s in (-1, 1):
        turn = rot(-0.06, 0.08 * s)
        for a0, wide in ((0.30, 0.16), (0.92, 0.15), (1.45, 0.10)):
            line = []
            for i in range(9):
                z = 0.86 - 1.62 * i / 8
                k, a = math.sqrt(1 - z * z), a0 + 0.06 * math.sin(i)
                line.append(Vector((0.03 * s, -0.10, 0.80)) + turn @ Vector((math.sin(a) * k * 0.625 * s, -math.cos(a) * k * 0.485, z * 0.685)))
            parts.append(tube(line, [0.01] + [wide * 0.40] * 7 + [0.01], "2a2230", sides=7, squash=0.6))
    parts += collar(("2a2230", "463a4c", "e9dcc0"), at=(0, -0.04, 1.20), r=(0.60, 0.44, 0.26))
    parts += scarf("3f7fb0", "7ab8dd", z=1.24, r=(0.42, 0.37), thick=0.10)
    # Trois bras croisés : on ne passe pas.
    parts += limb([(-0.48, 0.02, 1.08), (-0.86, 0.16, 0.92), (-0.46, 0.46, 0.80)], SKIN, SKIN2, r=0.095)
    parts += limb([(-0.38, 0.18, 0.80), (-0.52, 0.44, 0.62), (0.06, 0.54, 0.62)], SKIN, SKIN2, r=0.068, claw=False)
    parts += limb([(0.38, 0.18, 0.80), (0.52, 0.44, 0.64), (-0.04, 0.56, 0.74)], SKIN, SKIN2, r=0.068, claw=False)
    group("Corps", parts)

    # Le bras droit tient la barrière, plantée au sol.
    parts = limb([(0.48, 0.02, 1.08), (0.88, 0.14, 0.94), (0.84, 0.42, 1.10)], SKIN, SKIN2, r=0.095)
    for k in range(7):
        parts.append(tube([(0.84, 0.46, 0.04 + 0.30 * k), (0.84, 0.46, 0.34 + 0.30 * k)], 0.062, "c8463a" if k % 2 else WHITE, sides=12))
    parts.append(ball((0.84, 0.46, 2.18), (0.095, 0.095, 0.095), "ffd257", u=12, v=9))
    group("Bras", parts, (0.48, 0.02, 1.08))

    parts = skull(SKIN, "d8c8a4", at=(0, 0.14, 1.50), r=(0.44, 0.37, 0.31))
    for s in (-1, 1):
        parts += feeler(s, "e9dcc0", (0.26, 0.04, 1.66), (0.56, 0.06, 1.88), (0.68, 0.12, 1.78), 0.095)
        # La corne du goliath : un petit guidon, au bout du museau.
        parts.append(tube(curve((0, 0.50, 1.44), (0.02 * s, 0.66, 1.52), (0.16 * s, 0.70, 1.64), 7), [0.075, 0.070, 0.062, 0.054, 0.045, 0.034, 0.008], SKIN2, sides=9))
    # Le képi, perché de travers.
    tilt, c = rot(-0.06, 0.16), Vector((-0.05, 0.12, 1.78))
    parts.append(lathe([(0.0, 0.20), (0.24, 0.20), (0.255, 0.17), (0.235, 0.0), (0.225, -0.03)], c, "3f7fb0", tilt, 28))
    parts.append(lathe([(0.236, 0.0), (0.250, 0.01), (0.252, 0.055), (0.240, 0.065)], c, "ffd257", tilt, 28))
    parts.append(patch(lambda u, v: c + tilt @ Vector((math.sin((u - 0.5) * 2.0) * (0.23 + 0.16 * v), math.cos((u - 0.5) * 2.0) * (0.23 + 0.16 * v), -0.012 - 0.05 * v)), "2a2230", 14, 3))
    parts.append(patch(lambda u, v: c + tilt @ Vector((math.sin((0.5 - u) * 2.0) * (0.23 + 0.16 * v), math.cos((0.5 - u) * 2.0) * (0.23 + 0.16 * v), -0.030 - 0.05 * v)), "2a2230", 14, 3))
    visage("scarabarre", group("Tete", parts, (0, 0, 1.24)), s_.HEAD_AT, s_.HEAD_R, {"halo": "d8c8a4", "at": (58, -14), "lid": (0.38, 0.12, "8f8ea6"), "brows": ("e9dcc0", 42, 0.15, 0.15, 9), "mouth": "plate", "lips": 60})
    export("scarabarre.glb")


if __name__ == "__main__":
    wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["accueil", "ancien", "forgeron", "garde"]
    for one, make in (("accueil", greeter), ("ancien", elder), ("forgeron", smith), ("garde", guard)):
        if one in wanted:
            make()
