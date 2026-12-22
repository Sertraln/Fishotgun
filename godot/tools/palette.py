"""Palette du rendu DS : près de 3000 couleurs (jour, soir, nuit, casino) tirées de photos du jeu (tools/palette_shots.gd).

python3 tools/palette.py /tmp/photos      (depuis le dossier godot, avec numpy, scipy et pillow)

Écrit assets/textures/ds_palette.png : pour chaque couleur possible (64 niveaux par canal),
la couleur de la palette la plus proche à l'oeil. Image de 512 x 512 : 8 x 8 cases de bleu,
rouge en largeur et vert en hauteur dans chaque case. Lue par shaders/ds_screen.gdshader.
"""
import glob
import sys

import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

# Nombre demandé : il en reste près de 3000, car sur 5 bits par canal plusieurs deviennent identiques.
COLORS = 4096
SIDE = 64
OUT = "assets/textures/ds_palette.png"


def oklab(rgb):
    """Couleurs 0-255 vers OKLab, où les distances suivent l'oeil."""
    c = rgb / 255.0
    c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    lms = np.cbrt(c @ np.array([[0.4122, 0.2119, 0.0883], [0.5363, 0.6807, 0.2817], [0.0514, 0.1074, 0.6300]]))
    return lms @ np.array([[0.2105, 1.9780, 0.0259], [0.7936, -2.4286, 0.7828], [-0.0041, 0.4506, -0.8087]])


# Nombre de pixels de chaque couleur (6 bits par canal), toutes photos confondues.
count = np.zeros(SIDE**3)
for path in glob.glob(sys.argv[1] + "/*.png"):
    p = np.asarray(Image.open(path).convert("RGB")).reshape(-1, 3).astype(int) >> 2
    count += np.bincount(p[:, 0] * SIDE * SIDE + p[:, 1] * SIDE + p[:, 2], minlength=SIDE**3)
# Les couleurs des textures comptent aussi : certains objets n'étaient pas sur les photos.
for path in glob.glob("assets/models/**/*.png", recursive=True) + glob.glob("assets/textures/fish/*.png"):
    p = np.asarray(Image.open(path).convert("RGBA")).reshape(-1, 4).astype(int)
    p = p[p[:, 3] > 128] >> 2
    count += np.bincount(p[:, 0] * SIDE * SIDE + p[:, 1] * SIDE + p[:, 2], minlength=SIDE**3)

seen = np.flatnonzero(count > 3)
cells = np.stack([seen // SIDE**2, seen // SIDE % SIDE, seen % SIDE], 1) * 255.0 / (SIDE - 1)
# Racine carrée : les grandes surfaces (herbe, ciel) ne prennent pas toute la palette.
weight = np.sqrt(count[seen])
rng = np.random.default_rng(3)
lab = oklab(cells)
centers = lab[rng.choice(len(seen), COLORS, replace=False, p=weight / weight.sum())]
for _ in range(60):
    # k-moyennes : chaque centre va au milieu des couleurs dont il est le plus proche.
    _, own = cKDTree(centers).query(lab)
    total = np.bincount(own, weight, COLORS)
    moved = np.stack([np.bincount(own, weight * lab[:, k], COLORS) for k in range(3)], 1)
    centers = np.where(total[:, None] > 0, moved / np.maximum(total, 1e-9)[:, None], centers)

# Chaque centre devient une vraie couleur du jeu, sur 5 bits par canal comme la DS.
_, best = cKDTree(lab).query(centers)
palette = np.round(np.round(cells[best] / 255 * 31) * 255 / 31)
palette = np.unique(np.vstack([palette, [[0, 0, 0], [255, 255, 255]]]), axis=0)

axis = np.arange(SIDE) * 255.0 / (SIDE - 1)
b, g, r = np.meshgrid(axis, axis, axis, indexing="ij")
_, near = cKDTree(oklab(palette)).query(oklab(np.stack([r, g, b], -1).reshape(-1, 3)))
cube = palette[near].reshape(SIDE, SIDE, SIDE, 3).astype(np.uint8)
image = cube.reshape(8, 8, SIDE, SIDE, 3).swapaxes(1, 2).reshape(8 * SIDE, 8 * SIDE, 3)
Image.fromarray(image).save(OUT)
print(len(palette), "couleurs")
