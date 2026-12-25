"""Sculpte la carpe d'or de la fontaine : dressée sur sa queue, écailles en relief, bouche au ciel d'où part le jet,
et un monocle, comme son généreux donateur. À relancer depuis godot/ si le modèle change :
blender --background --python tools/fontaine.py
La matière dorée est posée par le jeu (scripts/plaza.gd, shaders/gold.gdshader)."""
import math, os, sys
from mathutils import Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scarabee import reset, ball, tube, patch, group, export

GOLD, LIGHT, DEEP, DARK = "ffc93c", "ffe48a", "e39a2a", "a8641c"
BLACK, WHITE, WATER, FOAM = "1a1520", "fff9ea", "86cdea", "eefaff"
# L'arête, de la queue au museau : (x, z, rayon). Le dos est à gauche, le ventre à droite.
SPINE = [(0.60, 0.44, 0.060), (0.36, 0.22, 0.095), (0.00, 0.22, 0.170), (-0.30, 0.52, 0.285), (-0.35, 1.00, 0.385), (-0.10, 1.46, 0.415), (0.20, 1.82, 0.350), (0.44, 2.14, 0.150)]
FLAT = 0.74
MOUTH = 0.985


def along(u):
    """Point de l'arête, sa direction, et le rayon du corps, pour u de 0 (queue) à 1 (museau)."""
    f = max(0.0, min(0.9999, u)) * (len(SPINE) - 1)
    i, t = int(f), f - int(f)
    a, b, c, d = (SPINE[max(0, min(len(SPINE) - 1, k))] for k in (i - 1, i, i + 1, i + 2))
    mix = lambda k, q: 0.5 * (2 * b[k] + (c[k] - a[k]) * q + (2 * a[k] - 5 * b[k] + 4 * c[k] - d[k]) * q * q + (3 * b[k] - a[k] - 3 * c[k] + d[k]) * q ** 3)
    way = Vector((mix(0, t + 0.01) - mix(0, t - 0.01), 0, mix(1, t + 0.01) - mix(1, t - 0.01))).normalized()
    return Vector((mix(0, t), 0, mix(1, t))), way, mix(2, t)


def skin(u, a, puff=0.0):
    """La peau, à l'angle a autour de l'arête (0 : le dos, pi : le ventre ; négatif : vers la place)."""
    c, way, r = along(u)
    back = Vector((-way.z, 0, way.x))
    return c + back * math.cos(a) * (r + puff) + Vector((0, 1, 0)) * math.sin(a) * (r * FLAT + puff)


def ribbed(parts, at, rays, color, rib, thick=0.016):
    """Une nageoire tendue sur at(u, v), nervurée ; v = 0 au corps."""
    parts.append(patch(at, color, rays * 4, 8))
    for k in range(rays + 1):
        parts.append(tube([at(k / rays, v / 6) for v in range(7)], [thick * (1 - 0.6 * v / 6) for v in range(7)], rib, sides=6))


def fish():
    reset()
    p = [patch(lambda u, v: skin(v * MOUTH, math.tau * u), GOLD, 28, 60)]
    # Le ventre, plus clair, en anneaux.
    p.append(patch(lambda u, v: skin(0.20 + 0.60 * v, math.pi + (u - 0.5) * 1.35, 0.008), LIGHT, 10, 40))
    for k in range(13):
        q = 0.24 + 0.043 * k
        p.append(tube([skin(q, math.pi + (i / 8 - 0.5) * 1.28, 0.010) for i in range(9)], 0.010, DEEP, sides=5))
    # Les écailles : chacune pose son bord libre sur la suivante, vers la queue.
    rows, cols = 17, 9
    for i in range(rows):
        u0 = 0.735 - 0.036 * i
        for k in range(-cols, cols + 1):
            wide = 2.42 / (cols + 0.5)
            a0 = (k + (0.5 if i % 2 else 0.0)) * wide / 1.0
            if abs(a0) > 2.42:
                continue
            for lift, size, color in ((0.004, 1.0, DARK), (0.013, 0.88, (GOLD, LIGHT, GOLD, DEEP)[(i * 3 + k * 5) % 4])):
                def scale(u, v, lift=lift, size=size):
                    side = (2 * u - 1) * size * math.sqrt(max(0.0, 1 - (v * 0.98) ** 2.4))
                    return skin(u0 - 0.050 * v * size, a0 + side * wide * 0.56, lift + 0.016 * v)
                p.append(patch(scale, color, 6, 5))
    # La tête : une grande plaque d'ouïe de chaque côté, bordée.
    for s in (-1, 1):
        def gill(u, v, puff=0.020):
            q = math.tau * u
            return skin(0.775 + 0.056 * v * math.cos(q), s * (1.52 + 0.86 * v * math.sin(q)), puff * (1.35 - 0.35 * v))
        p.append(patch(gill, LIGHT, 26, 5))
        p.append(tube([gill(k / 26, 1.0) for k in range(27)], 0.017, DEEP, sides=6))
        for v in (0.45, 0.72):
            p.append(tube([gill(0.32 + 0.36 * k / 10, v) for k in range(11)], 0.010, DEEP, sides=5))
        # L'œil, rond et ravi.
        c = skin(0.868, s * 1.06, -0.035)
        out = (skin(0.868, s * 1.06, 0.1) - c).normalized()
        flat = out.to_track_quat("Z", "Y").to_matrix()
        disc = lambda k, r, color, dx=0.0, dy=0.0: p.append(ball(c + out * k + flat @ Vector((dx, dy, 0)), (r, r, 0.030), color, turn=flat, u=22, v=10))
        disc(0.045, 0.115, DARK); disc(0.058, 0.098, WHITE); disc(0.072, 0.060, BLACK, 0.012, 0.010); disc(0.090, 0.022, WHITE, 0.034, 0.034)
        if s < 0:
            ring = lambda r, k: [c + out * k + flat @ Vector((r * math.cos(q), r * math.sin(q), 0)) for q in [math.tau * i / 28 for i in range(29)]]
            p.append(tube(ring(0.150, 0.075), 0.022, LIGHT, sides=8))
            low = c + out * 0.075 + Vector((-0.04, 0, -0.15))
            chain = [low + (skin(0.70, -2.0, 0.05) - low) * t + Vector((0.05, -0.05, -0.16)) * math.sin(math.pi * t) for t in [i / 15 for i in range(16)]]
            for q in chain:
                p.append(ball(q, (0.018, 0.018, 0.018), LIGHT, u=8, v=6))
    # La bouche grande ouverte, deux lèvres rondes, quatre barbillons.
    c, way, r = along(MOUTH)
    back = Vector((-way.z, 0, way.x))
    lip = lambda q, k: c + way * k + back * math.cos(q) * r * 1.02 + Vector((0, 1, 0)) * math.sin(q) * r * 0.86
    p.append(tube([lip(math.tau * i / 24, 0.015) for i in range(25)], 0.052, LIGHT, sides=10))
    p.append(patch(lambda u, v: c - way * 0.02 + (lip(math.tau * u, 0) - c) * v * 0.96, BLACK, 20, 3))
    for s in (-1, 1):
        for q, long in ((2.5, 0.30), (1.9, 0.22)):
            a = lip(s * q, -0.02)
            p.append(tube([a, a + Vector((0.10, 0.07 * s, -0.02)), a + Vector((0.16, 0.13 * s, -0.12 - long * 0.4)), a + Vector((0.13, 0.15 * s, -0.10 - long))], [0.024, 0.021, 0.016, 0.006], DEEP, sides=7))
    # La dorsale, en voile : haute devant, couchée vers la queue.
    def dorsal(u, v):
        q = 0.70 - 0.37 * u
        c, way, r = along(q)
        back = Vector((-way.z, 0, way.x))
        high = (0.40 * (1 - u) ** 0.6 + 0.12) * min(1.0, 7 * u + 0.35) * (1 - 0.09 * (0.5 + 0.5 * math.cos(math.tau * u * 9)))
        return c + back * (r - 0.03 + high * v) - way * 0.30 * v * v + Vector((0, 0.05 * math.sin(u * 9) * v, 0))
    ribbed(p, dorsal, 9, DEEP, LIGHT)
    # Les pectorales, grandes ouvertes comme des bras.
    for s in (-1, 1):
        root = skin(0.665, s * 1.95, -0.03)
        def arm(u, v):
            q = -0.55 + 1.75 * u
            far = 0.60 * v * (0.80 + 0.25 * math.sin(math.pi * u)) * (1 - 0.07 * (0.5 + 0.5 * math.cos(math.tau * u * 6)))
            return root + Vector((0.10 * (u - 0.5), 0, -0.13 * (u - 0.5))) + Vector((math.cos(q) * 0.72, s * (0.62 + 0.25 * v), -math.sin(q) * 0.85)) * far
        ribbed(p, arm, 6, DEEP, LIGHT)
        base = skin(0.40, s * 2.45, -0.02)
        ribbed(p, lambda u, v: base + Vector((0.34 * v + 0.05 * u, s * 0.20 * v, (0.12 - 0.36 * u) * v + 0.08 * (0.5 - u))), 4, DEEP, LIGHT, 0.012)
    # La caudale : deux grands lobes relevés.
    end, way, r = along(0.02)
    for s in (-1, 1):
        def lobe(u, v):
            q = 0.62 + s * (0.06 + 0.86 * u)
            far = v * (0.42 + 0.42 * u ** 0.8) * (1 - 0.06 * (0.5 + 0.5 * math.cos(math.tau * u * 5)))
            return end + Vector((math.cos(q) * far, 0.12 * math.sin(v * 2.4) * (1 if s > 0 else -1) * u, math.sin(q) * far))
        ribbed(p, lobe, 5, DEEP, LIGHT)
    # Elle jaillit de l'eau : une couronne de vagues frisées à ses pieds.
    for k in range(9):
        a = math.tau * k / 9 + 0.2
        out = Vector((math.cos(a), math.sin(a), 0))
        big = 1.0 + 0.28 * math.sin(k * 2.6)
        pts = [out * 0.34 + Vector((0, 0, -0.10))]
        for i in range(13):
            t = i / 12
            q = -0.3 + 4.4 * t
            pts.append(out * (0.50 + 0.17 * big - math.cos(q) * 0.15 * big * (1 - 0.55 * t)) + Vector((0, 0, 0.12 + 0.20 * big + math.sin(q) * 0.17 * big * (1 - 0.55 * t))))
        p.append(tube(pts, [0.15] + [0.13 * big * (1 - 0.72 * i / 12) for i in range(13)], WATER, sides=9))
        p.append(ball(pts[8] + out * 0.03, (0.065 * big, 0.065 * big, 0.06), FOAM))
        p.append(ball(pts[4] + Vector((0, 0, 0.09 * big)), (0.07, 0.07, 0.05), FOAM))
    group("Carpe", p)
    export("carpe_fontaine.glb")


if __name__ == "__main__":
    fish()
