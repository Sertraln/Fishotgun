class_name Trails
extends RefCounted
## Chemins du village, posés en tuiles : même plan que celui lu par le shader du terrain
## (calculé par tools/bake_paths.gd, qui décrit les couleurs de l'image).

const PLAN := preload("res://assets/textures/terrain/paths.png")
const TILES := preload("res://assets/textures/terrain/path_tiles.png")
## Côté d'une tuile en mètres, et nombre de tuiles sur un côté du plan (centré sur l'origine).
const TILE := 2.5
const CELLS := 140

static var _pixels: Image


static func _corner(i: int, j: int) -> float:
	if i < 0 or j < 0 or i >= CELLS or j >= CELLS:
		return 0.0
	return _pixels.get_pixel(i, j).g


## Usure du sol en (x, z) : 0 = herbe intacte, plus de 0,6 = terre.
static func worn(x: float, z: float) -> float:
	if _pixels == null:
		_pixels = PLAN.get_image()
	var gx := x / TILE + CELLS / 2.0
	var gz := z / TILE + CELLS / 2.0
	var i := floori(gx)
	var j := floori(gz)
	var top := lerpf(_corner(i, j), _corner(i + 1, j), gx - i)
	var bottom := lerpf(_corner(i, j + 1), _corner(i + 1, j + 1), gx - i)
	return lerpf(top, bottom, gz - j)
