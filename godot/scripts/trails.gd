class_name Trails
extends RefCounted
## Chemins du village : lecture de l'usure de l'herbe calculée par tools/bake_paths.gd.
## Même image que celle utilisée par le shader du terrain.

const MASK := preload("res://assets/textures/terrain/paths.png")
## Mosaïques de polygones de l'herbe et de la terre (plans lus par le shader, pas des couleurs).
const GRASS_MOSAIC := preload("res://assets/textures/terrain/mosaic_grass.png")
const DIRT_MOSAIC := preload("res://assets/textures/terrain/mosaic_dirt.png")
const PAVING_MOSAIC := preload("res://assets/textures/terrain/mosaic_paving.png")
const WATER_MOSAIC := preload("res://assets/textures/terrain/mosaic_water.png")
## Distance à la rive, courant et pente du sol (tools/bake_shore.gd), même cadrage que MASK.
const SHORE := preload("res://assets/textures/terrain/shore.png")
## Bord de l'eau, des deux côtés de la rive (même outil, même cadrage) : la houle s'en sert.
const TIDE := preload("res://assets/textures/terrain/tide.png")
## Pierres semées sur les pentes (tools/bake_stones.gd).
const STONES := preload("res://assets/textures/terrain/stones.res")
const STONE_CELLS := preload("res://assets/textures/terrain/stone_cells.res")
## Côté de la carte couvert par l'image, en mètres, centré sur l'origine.
const SPAN := 341.0

## Sols pavés sous la boutique, le casino et les deux toilettes : centre (x, z) et demi-côtés, en mètres.
const PAVED: Array[Vector4] = [
	Vector4(-28.0, -9.3, 6.2, 5.3), Vector4(-12.0, -23.4, 7.2, 6.4),
	Vector4(-33.0, -17.7, 2.1, 2.3), Vector4(26.0, 104.3, 2.1, 2.3),
]

static var _pixels: Image


## Usure du sol en (x, z) : 0 = herbe intacte, 1 = terre nue.
static func worn(x: float, z: float) -> float:
	if _pixels == null:
		_pixels = MASK.get_image()
	var size := _pixels.get_width()
	var px := int((x / SPAN + 0.5) * size)
	var pz := int((z / SPAN + 0.5) * size)
	if px < 0 or pz < 0 or px >= size or pz >= size:
		return 0.0
	return _pixels.get_pixel(px, pz).r


## Vrai si (x, z) est sur un sol pavé, à « margin » mètres près.
static func on_paving(x: float, z: float, margin := 0.0) -> bool:
	for p in PAVED:
		if absf(x - p.x) < p.z + margin and absf(z - p.y) < p.w + margin:
			return true
	return false
