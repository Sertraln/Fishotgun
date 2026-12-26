class_name Glacier
extends RefCounted
## La Banquise : un champ de neige posé dans le creux des montagnes du nord, avec son lac gelé, le Grand Frisson.
## Ici, seulement les mesures : les outils de tools/ lisent ce fichier sans les autoloads. Le décor est dans banquise.gd.
## Comme le plateau du volcan (volcano.gd), le relief est calculé une fois par tools/bake_volcano.gd à partir de
## shape() ; tout ce qui dessine la carte lit la même fonction. On y monte à pied de partout, sans falaise.

const HEIGHT := 4.0
const LEVEL := HEIGHT - 1.0 / 3.0
## Largeur du talus de neige, tout autour.
const SLOPE := 13.0
## Où la neige est à pleine hauteur (x, z).
const EDGE: PackedVector2Array = [
	Vector2(-78, -84), Vector2(-66, -70), Vector2(-50, -63), Vector2(-32, -60), Vector2(-12, -60), Vector2(8, -60), Vector2(26, -62),
	Vector2(42, -64), Vector2(54, -72), Vector2(60, -90), Vector2(58, -110), Vector2(50, -126), Vector2(38, -134), Vector2(26, -142),
	Vector2(16, -150), Vector2(10, -162), Vector2(6, -180), Vector2(-10, -196), Vector2(-40, -204), Vector2(-80, -204), Vector2(-110, -196),
	Vector2(-124, -180), Vector2(-122, -164), Vector2(-108, -150), Vector2(-96, -140), Vector2(-90, -124), Vector2(-88, -104)]
const LAKE: PackedVector2Array = [
	Vector2(-42, -92), Vector2(-38, -104), Vector2(-26, -112), Vector2(-10, -110), Vector2(4, -113), Vector2(18, -108),
	Vector2(25, -96), Vector2(21, -83), Vector2(8, -76), Vector2(-8, -79), Vector2(-22, -73), Vector2(-36, -79)]
## Coins de la zone recalculée (x, z).
const FROM := Vector2i(-146, -226)
const TO := Vector2i(80, -40)

const GROUND := "res://assets/models/banquise.res"
const POOL := "res://assets/models/banquise_eau.res"

## La plaque où l'on entend ronfler, son rayon, et les autres : x, z, rayon. Celles du sud mènent à la grande.
const HEART := Vector3(-4, -96, 7.6)
const FLOES: Array[Vector3] = [
	Vector3(-5, -81.4, 2.3), Vector3(-7.6, -85.6, 2.0), Vector3(15.5, -98, 5.4), Vector3(9, -88, 2.6), Vector3(17, -88, 2.2),
	Vector3(-19, -92, 4.4), Vector3(-15, -103.5, 3.4), Vector3(-28, -101, 3.8), Vector3(7.5, -106.5, 3.0), Vector3(-29, -84, 2.4),
	Vector3(-35, -92, 2.0), Vector3(-24, -107, 1.8), Vector3(20.5, -104.5, 1.9), Vector3(-17, -82, 1.7), Vector3(-1, -107.6, 2.0)]
const TOP := 0.24

static var _rough: FastNoiseLite


## Vrai sur la neige à pleine hauteur : le Grand Frisson y donne le niveau de l'eau.
static func high(x: float, z: float) -> bool:
	return z < -59.0 and x > -125.0 and x < 61.0 and Geometry2D.is_point_in_polygon(Vector2(x, z), EDGE)


static func _noise(p: Vector2) -> float:
	if _rough == null:
		_rough = FastNoiseLite.new()
		_rough.seed = 41
		_rough.frequency = 0.05
	return _rough.get_noise_2dv(p)


## Distance de p au bord de cette forme.
static func _gap(p: Vector2, form: PackedVector2Array) -> float:
	var gap := INF
	for i in form.size():
		gap = minf(gap, p.distance_to(Geometry2D.get_closest_point_to_segment(p, form[i], form[(i + 1) % form.size()])))
	return gap


## Relief en (x, z) pour un sol d'origine à la hauteur « base » : x = hauteur, y = part de neige, z = part de glace.
static func shape(x: float, z: float, base: float) -> Vector3:
	if x < FROM.x or x > TO.x or z < FROM.y or z > TO.y:
		return Vector3(base, 0, 0)
	var p := Vector2(x, z)
	var rise := 1.0
	if not high(x, z):
		rise = 1.0 - smoothstep(0.0, SLOPE, _gap(p, EDGE) - 3.0 * _noise(p))
	if rise <= 0.0:
		return Vector3(base, 0, 0)
	var snow := smoothstep(0.02, 0.2, rise)
	var h := lerpf(base, HEIGHT + minf(base, 0.4) + 0.5 * maxf(_noise(p * 1.4), 0.0), rise)
	# Les montagnes d'origine dépassent, plus hautes sous leur neige.
	h = maxf(h, base + 0.35 * snow + 0.8 * rise * rise * maxf(base - 2.5, 0.0))
	var ice := 0.0
	var shore := _gap(p, LAKE)
	var inside := shore if Geometry2D.is_point_in_polygon(p, LAKE) else -shore
	if inside > -6.0:
		inside += 1.2 * _noise(p * 2.3)
		h = lerpf(minf(h, HEIGHT + 0.3), h, smoothstep(-2.0, -6.0, inside)) - 2.5 * smoothstep(-1.6, 5.0, inside)
		ice = smoothstep(-2.6, -0.6, inside)
	return Vector3(h, snow, ice)


## Part de neige au sol en (x, z), de 0 à 1.
static func snow(x: float, z: float) -> float:
	return shape(x, z, 0.0).y if z < TO.y else 0.0


## Une plaque de glace couvre ce point, à « margin » mètres près.
static func iced(x: float, z: float, margin := 0.0) -> bool:
	if z > -70.0:
		return false
	return Vector2(x - HEART.x, z - HEART.y).length() < HEART.z + margin or FLOES.any(func(one): return Vector2(x - one.x, z - one.y).length() < one.z + margin)
