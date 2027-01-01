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
const SPAN := 681.0

## Sols pavés sous la boutique, le casino, les deux toilettes et la place du village : centre (x, z) et
## demi-côtés, en mètres. Un second demi-côté nul : un rond de ce rayon (lu aussi par terrain.gdshader).
const PAVED: Array[Vector4] = [
	Vector4(-28.0, -14.8, 6.2, 5.3), Vector4(-11.0, -33.4, 7.2, 6.4),
	Vector4(-34.0, -23.7, 2.1, 2.3), Vector4(5.5, 101.3, 2.1, 2.3),
	Vector4(-23.0, 4.5, 10.0, 0.0),
	# La place de Scarabourg (Volcano.TOWN_PLAZA).
	Vector4(69.0, 87.0, 7.6, 0.0),
]

## À quel lac appartient chaque coin de la carte (tools/bake_atlas.gd) : numéro du lac x 12, 108 = village.
const AREAS := preload("res://assets/ui/areas.png")
const VILLAGE := 9

static var _pixels: Image
static var _shore: Image
static var _areas: Image


static func _pixel(img: Image, x: float, z: float) -> Color:
	var at := Vector2i(((Vector2(x, z) / SPAN + Vector2.ONE * 0.5) * img.get_width()).floor())
	return img.get_pixelv(at.clamp(Vector2i.ZERO, img.get_size() - Vector2i.ONE))


## Distance à la rive en (x, z), côté eau (0 sur la terre, 12 m au plus).
static func depth(x: float, z: float) -> float:
	if _shore == null:
		_shore = SHORE.get_image()
	return _pixel(_shore, x, z).r * 12.0


## Numéro du lac dont dépend (x, z), ou VILLAGE.
static func lake_at(x: float, z: float) -> int:
	if _areas == null:
		_areas = AREAS.get_image()
	return roundi(_pixel(_areas, x, z).r * 255.0 / 12.0)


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
		if Vector2(x - p.x, z - p.y).length() < p.z + margin if p.w == 0.0 else absf(x - p.x) < p.z + margin and absf(z - p.y) < p.w + margin:
			return true
	return false
