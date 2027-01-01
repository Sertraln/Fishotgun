class_name Pays
extends RefCounted
## Le plan de tout le pays : le village au centre et cinq zones autour, au bord de la mer. Le volcan (volcano.gd) et la
## Banquise (glacier.gd) ont leurs propres mesures ; ici, le reste : la forme des zones, la Ruche, le Désert, la Mine, et
## les nouveaux coins de la Banquise. Le relief est calculé une fois par tools/bake_pays.gd (pays.scn, relief.res,
## pays.png) ; tout ce qui dessine ou sème lit les mêmes tables. Aucun autoload ici : les outils chargent ce fichier.

enum { CENTRE, VOLCAN, GLACE, RUCHE, DESERT, MINE, MER }
## Leur nom dans la sauvegarde (Game.zones) et dans la console.
const NAMES: Array[String] = ["centre", "volcan", "glace", "ruche", "desert", "mine", "mer"]

## Coins de la grille d'un mètre (x, z).
const FROM := Vector2i(-300, -260)
const TO := Vector2i(240, 340)
const LAND := "res://assets/models/pays.scn"
const RELIEF := "res://assets/models/relief.res"
## Un pixel par mètre, même cadrage : rouge = zone x 40, vert = lac x 12, bleu = mètres jusqu'à la zone voisine x 8.
const PLAN := preload("res://assets/textures/terrain/pays.png")

## Hauteur du sol des nouvelles zones ; l'eau de leurs lacs affleure un peu plus bas.
const FLOOR := [0.0, 9.0, 4.0, 3.0, 2.0, 5.0, -3.0]
const BRINK := 1.0 / 3.0

# --- Contours, avant le bruit qui les déchire ------------------------------------------------------------------------

## La côte : un carré mou. Centre, demi-axes, puissance.
const HEART := Vector2(-25, 45)
const REACH := Vector2(233, 268)
const SOFT := 3.4
const MIDDLE: PackedVector2Array = [
	Vector2(-110, -100), Vector2(110, -100), Vector2(110, 0), Vector2(70, 80), Vector2(40, 120), Vector2(28, 152), Vector2(12, 152),
	Vector2(-10, 149), Vector2(-35, 141), Vector2(-62, 131), Vector2(-88, 119), Vector2(-112, 99), Vector2(-126, 70),
	Vector2(-131, 30), Vector2(-130, -10), Vector2(-126, -45), Vector2(-118, -75)]
const HIVE: PackedVector2Array = [
	Vector2(-110, -100), Vector2(-118, -75), Vector2(-126, -45), Vector2(-130, -10), Vector2(-131, 30), Vector2(-126, 70),
	Vector2(-150, 82), Vector2(-175, 78), Vector2(-200, 92), Vector2(-225, 86), Vector2(-340, 108), Vector2(-340, -340),
	Vector2(-176, -340), Vector2(-164, -215), Vector2(-152, -180), Vector2(-138, -150), Vector2(-122, -125)]
const SANDS: PackedVector2Array = [
	Vector2(-126, 70), Vector2(-150, 82), Vector2(-175, 78), Vector2(-200, 92), Vector2(-225, 86), Vector2(-340, 108),
	Vector2(-340, 400), Vector2(-36, 400), Vector2(-28, 260), Vector2(-38, 225), Vector2(-28, 190), Vector2(-34, 141),
	Vector2(-62, 131), Vector2(-88, 119), Vector2(-112, 99)]

# --- Lacs ----------------------------------------------------------------------------------------------------------

enum { GLACONS = 11, GRAND_SIROP, CARAMEL, PAPRIKA, CURCUMA, MIROIR }
## numéro : zone, ellipses (x, z, rayon x, rayon z).
const LAKES := {
	GLACONS: [GLACE, [Vector4(118, -140, 14, 11), Vector4(130, -146, 11, 10)]],
	GRAND_SIROP: [RUCHE, [Vector4(-203, 22, 24, 21), Vector4(-190, 40, 20, 17), Vector4(-218, 6, 16, 15), Vector4(-180, 24, 16, 15)]],
	CARAMEL: [RUCHE, [Vector4(-176, -112, 13, 11), Vector4(-168, -104, 11, 11)]],
	PAPRIKA: [DESERT, [Vector4(-142, 222, 30, 20), Vector4(-112, 230, 26, 20), Vector4(-166, 212, 18, 15), Vector4(-92, 238, 15, 12)]],
	CURCUMA: [DESERT, [Vector4(-184, 138, 14, 12), Vector4(-174, 144, 12, 11)]],
	MIROIR: [MINE, [Vector4(14, 236, 13, 11), Vector4(24, 230, 11, 10)]],
}

## Le village, redessiné sur son vieux terrain : la terre gagnée sur ses grands lacs (x, z, rayon x, rayon z, hauteur). De
## l'air autour de la place, une presqu'île dans le Lac Carotte et une île dans La Marinade.
const SHORES := [[-7.0, 0.0, 8.0, 18.0, 0.12], [-33.0, 24.0, 10.0, 8.0, 0.2], [15.0, 36.0, 16.0, 7.0, 0.35], [-58.0, 53.0, 8.5, 7.0, 0.6]]
## Et des buttes douces, où l'on monte voir le pays : x, z, rayon, hauteur.
const KNOLLS: Array[Vector4] = [Vector4(-110, -64, 13, 2.0), Vector4(24, 80, 11, 1.6), Vector4(-113, 12, 9, 1.4), Vector4(-52, 103, 10, 1.5)]

# --- Chemins ---------------------------------------------------------------------------------------------------------

## Tracés à la main, puis adoucis (road_lines) : zone, points. Les bouts communs font les carrefours.
const ROADS := [
	# Vers la Ruche, par l'ouest.
	[RUCHE, [Vector2(-120, -19.4), Vector2(-130, -21), Vector2(-144, -20), Vector2(-160, -16)]],
	[RUCHE, [Vector2(-160, -16), Vector2(-166, 4), Vector2(-160, 34), Vector2(-168, 58), Vector2(-186, 70), Vector2(-196, 92)]],
	[RUCHE, [Vector2(-160, -16), Vector2(-178, -12), Vector2(-206, -20), Vector2(-232, -8), Vector2(-238, 18), Vector2(-228, 46), Vector2(-208, 66), Vector2(-186, 70)]],
	[RUCHE, [Vector2(-160, -16), Vector2(-150, -34), Vector2(-148, -62), Vector2(-152, -90), Vector2(-150, -112), Vector2(-142, -132), Vector2(-128, -140)]],
	[RUCHE, [Vector2(-152, -90), Vector2(-172, -84), Vector2(-196, -92), Vector2(-206, -112), Vector2(-196, -136), Vector2(-172, -138), Vector2(-150, -112)]],
	[RUCHE, [Vector2(-178, -12), Vector2(-192, -34), Vector2(-196, -60), Vector2(-196, -92)]],
	# Le Désert.
	[DESERT, [Vector2(-86, 98), Vector2(-94, 112), Vector2(-102, 124), Vector2(-114, 134), Vector2(-122, 146)]],
	[DESERT, [Vector2(-122, 146), Vector2(-140, 136), Vector2(-160, 120), Vector2(-182, 114), Vector2(-196, 104), Vector2(-196, 92)]],
	[DESERT, [Vector2(-182, 114), Vector2(-206, 130), Vector2(-212, 156), Vector2(-206, 178), Vector2(-216, 198)]],
	[DESERT, [Vector2(-122, 146), Vector2(-138, 168), Vector2(-164, 182), Vector2(-190, 186), Vector2(-206, 178)]],
	[DESERT, [Vector2(-122, 146), Vector2(-104, 164), Vector2(-88, 184), Vector2(-74, 204), Vector2(-58, 216), Vector2(-36, 216)]],
	[DESERT, [Vector2(-104, 164), Vector2(-120, 184), Vector2(-122, 200)]],
	# La Mine.
	[MINE, [Vector2(6, 128), Vector2(4, 148), Vector2(8, 164), Vector2(4, 182), Vector2(-8, 198), Vector2(-20, 210), Vector2(-36, 216)]],
	[MINE, [Vector2(-8, 198), Vector2(-6, 216), Vector2(-8, 236), Vector2(-4, 252), Vector2(12, 258), Vector2(34, 254), Vector2(46, 238), Vector2(52, 222)]],
	[MINE, [Vector2(8, 164), Vector2(26, 180), Vector2(42, 200), Vector2(52, 222), Vector2(74, 228), Vector2(98, 222), Vector2(122, 226), Vector2(142, 222), Vector2(149, 211)]],
	[MINE, [Vector2(74, 228), Vector2(82, 248), Vector2(96, 266)]],
	[MINE, [Vector2(142, 222), Vector2(154, 236), Vector2(160, 250)]],
	# Les nouveaux coins de la Banquise.
	[GLACE, [Vector2(-46, -112), Vector2(-66, -124), Vector2(-90, -128), Vector2(-112, -134), Vector2(-128, -140)]],
	[GLACE, [Vector2(1, -62), Vector2(26, -72), Vector2(34, -92), Vector2(34, -116), Vector2(32, -136), Vector2(42, -152), Vector2(66, -158), Vector2(92, -152), Vector2(104, -126), Vector2(126, -122), Vector2(148, -122), Vector2(154, -112)]],
	[GLACE, [Vector2(42, -152), Vector2(36, -172), Vector2(46, -190)]],
	[GLACE, [Vector2(92, -152), Vector2(108, -166), Vector2(130, -170), Vector2(146, -164)]],
]

## Les dix passages d'une zone à l'autre, plus deux autres montées au volcan : x, z, le numéro de la zone où il mène (Bourgs.ARCHES).
const GATES: Array[Vector3] = [
	Vector3(24.5, 100, 2), Vector3(68, 10.5, 2), Vector3(60, -30.5, 2), Vector3(59.5, -45.5, 3), Vector3(153, -106, 3),
	Vector3(-131, -21, 4), Vector3(-138, -134, 4), Vector3(-92, 107, 5), Vector3(-196, 91, 5), Vector3(5, 145, 6),
	Vector3(-45, 216, 6), Vector3(145.2, 216.5, 6)]

## Pour chaque passage, d'où l'on arrive : la façade de l'arche regarde par là.
const BEFORE: Array[Vector2] = [
	Vector2(18, 104), Vector2(62, 5.7), Vector2(53, -25.7), Vector2(63, -37.2), Vector2(151.5, -92),
	Vector2(-120, -19.4), Vector2(-130, -139.5), Vector2(-87, 99), Vector2(-195.4, 79), Vector2(5, 131),
	Vector2(-58, 216), Vector2(150, 209.6)]

## La zone d'où l'on vient, de ce côté-ci de l'arche.
const OUTSIDE: Array[int] = [CENTRE, CENTRE, CENTRE, CENTRE, VOLCAN, CENTRE, GLACE, CENTRE, RUCHE, CENTRE, DESERT, VOLCAN]

# --- Lieux -----------------------------------------------------------------------------------------------------------

## Sols aplanis : x, z, rayon plat. Tout ce qui se construit tient dedans (scripts/bourgs.gd).
const FLATS: Array[Vector3] = [
	# Byzzance, puis la pompe à miel, le belvédère aux fleurs.
	Vector3(-172, -34, 15), Vector3(-160, -16, 12), Vector3(-141, -48, 7), Vector3(-147, -1, 7), Vector3(-199, -27, 7), Vector3(-161, -60, 7), Vector3(-183, 0, 6),
	Vector3(-176, 52, 6), Vector3(-206, -112, 6),
	# Sablé-les-Dunes, Le Tambour, l'arrêt perdu.
	Vector3(-122, 146, 15), Vector3(-140, 150, 8), Vector3(-104, 142, 8), Vector3(-108, 154, 7), Vector3(-144, 163, 7), Vector3(-118, 160, 5), Vector3(-130, 130, 7), Vector3(-114, 125, 7),
	Vector3(-62, 222, 8), Vector3(-219, 203, 7),
	# La Mine : les entrées, la halte, le carreau.
	Vector3(13, 161, 5), Vector3(0, 168, 6), Vector3(42, 224, 5), Vector3(34, 178, 7), Vector3(60, 238, 9), Vector3(99, 271, 8), Vector3(-14, 242, 7), Vector3(162, 256, 7), Vector3(52, 222, 8), Vector3(60, 214, 7),
	# La Banquise : Pingouville, le phare, l'entrepôt.
	Vector3(-62, -100, 13), Vector3(-74, -88, 8), Vector3(-78, -108, 7), Vector3(-58, -89, 7), Vector3(-55, -111, 6), Vector3(48, -194, 7), Vector3(158, -157, 15),
	# Le Terminus, dans son cercle de pins.
	Vector3(-14, 122, 9)]

## Sous la Mine : le Lac d'Étain, ses demi-axes, et le haut des puits de jour.
const TIN := Vector2(122, 246)
const TIN_SIZE := Vector2(12.0, 10.0)
const WELL := 17.0
## Les entrées de la Mine, dans la roche : x, z, et le point du chemin qu'elles regardent.
const MOUTHS: Array[Vector4] = [
	Vector4(38, 176, 28, 181), Vector4(-18, 243, -8, 241), Vector4(101, 275, 96, 266), Vector4(164.5, 260, 160, 250)]

## Rochers du Désert : x, z, rayon du pied, hauteur.
const MESAS: Array[Vector4] = [
	Vector4(-70, 156, 9, 11), Vector4(-60, 170, 6, 7), Vector4(-158, 156, 7, 8), Vector4(-232, 150, 11, 14), Vector4(-236, 170, 7, 9),
	Vector4(-186, 210, 9, 12), Vector4(-200, 232, 12, 15), Vector4(-76, 262, 8, 10), Vector4(-52, 246, 6, 8), Vector4(-216, 112, 6, 7)]

## À qui est chaque mètre pour la marche : rouge = zone x 40 (tools/bake_murs.gd). Les rampes sont au volcan.
const WARDS := preload("res://assets/textures/terrain/murs.png")

static var _plan: Image
static var _wards: Image
static var _relief: PackedFloat32Array


## Couleur du plan en (x, z).
static func _at(x: float, z: float) -> Color:
	if _plan == null:
		_plan = PLAN.get_image()
	return _plan.get_pixelv((Vector2i(roundi(x), roundi(z)) - FROM).clamp(Vector2i.ZERO, _plan.get_size() - Vector2i.ONE))


static func zone(x: float, z: float) -> int:
	return roundi(_at(x, z).r * 255.0 / 40.0)


## La zone qui doit être ouverte pour marcher en (x, z) (scripts/frontieres.gd).
static func ward(x: float, z: float) -> int:
	if _wards == null:
		_wards = WARDS.get_image()
	return roundi(_wards.get_pixelv((Vector2i(roundi(x), roundi(z)) - FROM).clamp(Vector2i.ZERO, _wards.get_size() - Vector2i.ONE)).r * 255.0 / 40.0)


## Les zones qui gardent leur muraille même ouvertes (muraille.gd) : on n'y entre que par leurs portes.
const WALLED := [VOLCAN, RUCHE]


## Vrai là où se dresse une de ces murailles, ou à moins de « reach » d'elle : rien d'autre n'y pousse.
static func rampart(p: Vector2, reach := 0.0) -> bool:
	var here := ward(p.x, p.y)
	for i in 8:
		var way := Vector2.from_angle(i * TAU / 8.0)
		var q := p + way * (3.8 + reach)
		if here in WALLED and not ward(q.x, q.y) in [here, MER]:
			return true
		q = p + way * (1.0 + reach)
		if ward(q.x, q.y) != here and ward(q.x, q.y) in WALLED:
			return true
	return false


## Le nouveau lac dont l'eau ou la berge couvre (x, z), ou 0.
static func lake(x: float, z: float) -> int:
	return roundi(_at(x, z).g * 255.0 / 12.0)


## Mètres jusqu'à la zone voisine, 30 au plus.
static func border(x: float, z: float) -> float:
	return _at(x, z).b * 255.0 / 8.0


## Hauteur du sol, sans passer par le moteur physique : pour les outils.
static func height(x: float, z: float) -> float:
	if _relief.is_empty():
		_relief = load(RELIEF).map_data
	var wide := TO.x - FROM.x + 1
	var p := Vector2(x - FROM.x, z - FROM.y)
	if p.x < 0.0 or p.y < 0.0 or p.x >= wide - 1 or p.y >= TO.y - FROM.y:
		return FLOOR[MER]
	var i := int(p.y) * wide + int(p.x)
	var f := Vector2(fmod(p.x, 1.0), fmod(p.y, 1.0))
	return lerpf(lerpf(_relief[i], _relief[i + 1], f.x), lerpf(_relief[i + wide], _relief[i + wide + 1], f.x), f.y)


static func level(which: int) -> float:
	return FLOOR[LAKES[which][0]] - BRINK


## Une ligne brisée, coins coupés trois fois.
static func soften(points: Array) -> PackedVector2Array:
	var line := PackedVector2Array(points)
	for turn in 3:
		var next := PackedVector2Array([line[0]])
		for i in line.size() - 1:
			next.append(line[i].lerp(line[i + 1], 0.25))
			next.append(line[i].lerp(line[i + 1], 0.75))
		next.append(line[-1])
		line = next
	return line


## De combien p est dans ce lac, en mètres : négatif dehors.
static func inside(p: Vector2, which: int) -> float:
	var best := -INF
	for one: Vector4 in LAKES[which][1]:
		var r := Vector2(one.z, one.w)
		best = maxf(best, (1.0 - ((p - Vector2(one.x, one.y)) / r).length()) * minf(r.x, r.y))
	return best
