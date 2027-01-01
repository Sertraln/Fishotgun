class_name Volcano
extends Node3D
## Le pays du volcan : un plateau de cendre posé sur le terrain d'origine, et ses trois lacs d'eau chaude. La Grande
## Friture, avec le volcan sur son île et la cascade qui se jette dans le lac voisin ; le Bain-Marie, dans son creux
## entre les collines ; la Cocotte, tout au nord, au milieu des geysers. Le village des scarabées est à l'arrivée.
## Le relief est calculé une fois par tools/bake_pays.gd à partir de shape() ; tout ce qui
## dessine la carte (rives, chemins, atlas) lit la même fonction.

## Hauteur du plateau au-dessus de la plaine, et niveau de son lac.
const HEIGHT := 9.0
const LEVEL := HEIGHT - 1.0 / 3.0
## Seuil de la cascade : le lac déborde entre ces deux points.
const LIP := [Vector2(60.5, 57.0), Vector2(66.5, 40.0)]
## Bord du plateau (x, z). À l'intérieur le sol est à pleine hauteur, dehors il tombe en falaise.
const EDGE: PackedVector2Array = [
	Vector2(66.5, 40), Vector2(70, 35), Vector2(78, 33), Vector2(84, 29), Vector2(85, 22), Vector2(84.5, 14), Vector2(84, 4),
	Vector2(85, -6), Vector2(87, -16), Vector2(90, -26), Vector2(90, -36), Vector2(89, -46), Vector2(92, -58), Vector2(99, -70),
	Vector2(110, -79), Vector2(124, -85), Vector2(140, -86), Vector2(154, -80), Vector2(166, -70), Vector2(178, -64),
	Vector2(190, -66), Vector2(199, -56), Vector2(202, -40), Vector2(199, -22), Vector2(203, -4), Vector2(200, 16), Vector2(203, 36), Vector2(201, 56), Vector2(204, 74), Vector2(201, 90), Vector2(203, 108), Vector2(201, 128), Vector2(203, 146), Vector2(200, 164), Vector2(202, 180), Vector2(192, 194),
	Vector2(174, 199), Vector2(158, 197), Vector2(146, 200), Vector2(130, 198), Vector2(114, 203), Vector2(98, 200), Vector2(84, 204), Vector2(72, 202), Vector2(64, 194), Vector2(58, 185),
	Vector2(52, 175), Vector2(40, 169), Vector2(28, 166), Vector2(24, 156), Vector2(26, 142), Vector2(29, 130), Vector2(34, 118),
	Vector2(40, 108), Vector2(47, 100), Vector2(53, 92), Vector2(54, 83), Vector2(54, 74), Vector2(56, 66), Vector2(58, 61), Vector2(60.5, 57)]
## Les rives des trois lacs. La première dépasse du plateau à la cascade (l'eau y déborde) et derrière le volcan.
const JAW: PackedVector2Array = [
	Vector2(57, 56), Vector2(62, 59.3), Vector2(67, 60.5), Vector2(73, 60), Vector2(80, 63.5), Vector2(84.5, 69), Vector2(86.5, 75),
	Vector2(86, 82), Vector2(88, 89), Vector2(87, 97), Vector2(81, 104), Vector2(73, 107), Vector2(66, 110), Vector2(60, 114),
	Vector2(55, 120), Vector2(50, 127), Vector2(46, 133), Vector2(46, 139), Vector2(52, 142), Vector2(55, 149), Vector2(56, 157),
	Vector2(66, 160), Vector2(77, 163), Vector2(88, 159), Vector2(100, 162), Vector2(113, 160), Vector2(126, 163), Vector2(140, 159),
	Vector2(154, 161), Vector2(168, 157), Vector2(180, 151), Vector2(192, 146), Vector2(210, 140), Vector2(210, 98), Vector2(190, 93),
	Vector2(177, 85), Vector2(169, 73), Vector2(159, 63), Vector2(147, 57), Vector2(134, 53), Vector2(122, 52), Vector2(110, 49),
	Vector2(98, 51), Vector2(88, 48), Vector2(78, 46), Vector2(70, 43), Vector2(62, 37)]
const BATH: PackedVector2Array = [
	Vector2(121, 17), Vector2(128, 11.5), Vector2(138, 11), Vector2(147, 16), Vector2(152, 25), Vector2(148, 33), Vector2(139, 38),
	Vector2(129, 36), Vector2(121, 31), Vector2(118.5, 24)]
const STEAMER: PackedVector2Array = [
	Vector2(105, -50), Vector2(108, -60), Vector2(118, -67), Vector2(131, -69), Vector2(144, -65), Vector2(152, -56), Vector2(153, -45),
	Vector2(146, -36), Vector2(135, -32), Vector2(126, -36), Vector2(116, -33), Vector2(108, -39)]
## Les geysers (scripts/geyser.gd) : x, z, hauteur du cône. Le dernier est la Théière : il monte jusqu'aux nuages.
const GEYSERS: Array[Vector3] = [
	Vector3(98, -20, 0.9), Vector3(107, -14.5, 0.7), Vector3(99, -34, 1.0), Vector3(116, -21, 0.9), Vector3(129, -21, 0.8),
	Vector3(143, -24, 1.0), Vector3(158, -40, 0.9), Vector3(100, 38, 0.8), Vector3(133, -77.5, 1.9)]
## Celui qui dort pour de bon : un cône creux, assez large pour y descendre.
const DEAD := Vector3(160, -57, 2.8)
## Le village des scarabées (scripts/scarab_town.gd) : sa place, et le rayon où le sol est plat.
const TOWN := Vector2(70, 92)
const TOWN_FLAT := 24.0
## Le milieu de la place de Scarabourg.
const TOWN_PLAZA := Vector2(69, 87)
## Ce qu'on trouve au bout des sentiers : le grand arbre mort de la forêt du sud, et les bassins empilés au milieu du Bain-Marie.
const NEST := Vector2(114, 171)
const ISLET := Vector2(136, 24.5)
## Largeur de la falaise, vue de dessus.
const CLIFF := 3.2
## La montée du sud, du carrefour au plateau.
const RAMP: PackedVector2Array = [Vector2(24, 100), Vector2(31, 95), Vector2(38, 88.5), Vector2(46, 84.5), Vector2(54, 83)]
## Celle de la Banquise, au nord-ouest.
const COLD_RAMP: PackedVector2Array = [Vector2(61, -32), Vector2(69, -35), Vector2(78, -37.5), Vector2(90, -38)]
## Celle du nord, du nord du Lac Carotte au pont (scripts/bridge.gd).
const NORTH_RAMP: PackedVector2Array = [Vector2(66, 9), Vector2(72, 14), Vector2(77, 20), Vector2(79, 27), Vector2(77.5, 34)]
## Les descentes vers les autres zones : au nord-est vers la Banquise, au sud vers la Mine.
const FROST_RAMP: PackedVector2Array = [Vector2(156, -124), Vector2(154, -110), Vector2(152, -96), Vector2(149, -80)]
const DEEP_RAMP: PackedVector2Array = [Vector2(131, 226), Vector2(142, 221), Vector2(149, 211), Vector2(147, 199)]
const RAMP_HALF := 3.4
## Le volcan : centre, demi-axes de l'île, hauteur du bord du cratère au-dessus du plateau.
const PEAK := Vector2(153, 119)
const ISLAND := Vector2(23, 18.5)
const CONE := 25.0
const LAVA_DEPTH := 5.0
## Le sentier du volcan, du gué (scripts/ford.gd) au quai du FishoBus, puis à la terrasse de l'entrée :
## x, hauteur au-dessus du plateau, z.
const ASCENT: PackedVector3Array = [Vector3(123.0, 0.3, 117.0), Vector3(123.6, 0.4, 123), Vector3(124.5, 0.5, 130), Vector3(126.5, 0.6, 135.5), Vector3(131, 2.1, 134.4), Vector3(135, 3.7, 131.2)]
const ASCENT_HALF := 1.7
const TERRACE := 3.6
## Le quai plat où s'arrête le bus : centre et demi-axes.
const QUAY := Vector2(126.5, 140.5)
const QUAY_SIZE := Vector2(9.0, 6.0)
## L'entrée du volcan (scripts/crater.gd) : le seuil, et vers où elle s'ouvre (radians).
const CRATER_DOOR := Vector2(136.9, 128.4)
const CRATER_TURN := -0.35
## La butte de la Cœlacave, au bout du chemin de l'ouest, et le seuil de la grotte (scripts/coelacave.gd).
const MOUND := Vector2(42, 148)
const MOUND_SIZE := Vector2(9.5, 9.5)
const MOUND_TOP := 9.0
const CAVE_DOOR := Vector2(42, 160)
## Le scarabée (scripts/beetle.gd) et les deux rives du gué. Ici et pas chez eux : les outils de
## tools/ lisent ce fichier sans les autoloads dont ces scripts ont besoin.
const BEETLE := Vector2(73, 68.5)
const FORD_FROM := Vector2(83.5, 80)
const FORD_TO := Vector2(123.5, 117.2)


static var _rough: FastNoiseLite


## Vrai sur le plateau : c'est le lac du haut qui y donne le niveau de l'eau.
static func high(x: float, z: float) -> bool:
	return x > 24.0 and z > -87.0 and Geometry2D.is_point_in_polygon(Vector2(x, z), EDGE)


static func _noise(p: Vector2) -> float:
	if _rough == null:
		_rough = FastNoiseLite.new()
		_rough.seed = 12
		_rough.frequency = 0.09
	return _rough.get_noise_2dv(p)


## Relief en (x, z) pour un sol d'origine à la hauteur « base » :
## x = hauteur, y = part de cendre (0 = prairie), z = part de lave.
static func shape(x: float, z: float, base: float) -> Vector3:
	var p := Vector2(x, z)
	var rise := 1.0
	if not high(x, z):
		var gap := INF
		for i in EDGE.size() - 1:
			gap = minf(gap, p.distance_to(Geometry2D.get_closest_point_to_segment(p, EDGE[i], EDGE[i + 1])))
		# Falaise irrégulière, sauf sous la cascade où elle doit suivre la nappe d'eau.
		var fall := p.distance_to(Geometry2D.get_closest_point_to_segment(p, LIP[0], LIP[1]))
		var ledge := (0.8 + 1.1 * _noise(p)) * smoothstep(2.0, 7.0, fall)
		var spill := Geometry2D.get_closest_point_to_segment(p, EDGE[-1], EDGE[0])
		if p.distance_to(spill) <= gap + 0.001 or gap == INF:
			gap = minf(gap, p.distance_to(spill))
			ledge = 0.0
		rise = 1.0 - smoothstep(ledge, ledge + CLIFF, gap)
	# Plat au village, et en haut de la montée du froid : une bosse y ferait une marche.
	var plain := maxf(1.0 - smoothstep(TOWN_FLAT - 8.0, TOWN_FLAT, p.distance_to(TOWN)), 1.0 - smoothstep(5.0, 12.0, p.distance_to(COLD_RAMP[-1])))
	var h := lerpf(base, HEIGHT + clampf(base, 0.0, 0.4) + 1.3 * maxf(_noise(p * 0.45), 0.0) * (1.0 - plain), rise)
	var ash := smoothstep(0.0, 0.1, rise)
	# Les montées.
	for path: PackedVector2Array in [RAMP, NORTH_RAMP, COLD_RAMP, FROST_RAMP, DEEP_RAMP]:
		var length := 0.0
		var walked := 0.0
		var aside := INF
		for i in path.size() - 1:
			var on := Geometry2D.get_closest_point_to_segment(p, path[i], path[i + 1])
			if p.distance_to(on) < aside:
				aside = p.distance_to(on)
				walked = length + path[i].distance_to(on)
			length += path[i].distance_to(path[i + 1])
		var climb := walked / length
		var slope := HEIGHT * lerpf(climb, smoothstep(0.0, 1.0, climb), 0.35) - 1.15 * maxf(aside - RAMP_HALF - 0.8 * _noise(p * 2.0), 0.0)
		if slope > base + 0.02 and slope > h:
			h = slope
			ash = maxf(ash, smoothstep(0.35, 1.0, climb + 0.2 * _noise(p * 1.7)))
			# Ses flancs sont de basalte.
			ash = maxf(ash, smoothstep(RAMP_HALF + 0.5, RAMP_HALF + 1.4, aside))
	# Les collines d'origine dépassent du plateau : un rien de cendre par-dessus.
	h = maxf(h, base + 0.35 * ash)
	# Les lacs, creusés dans le plateau.
	if rise > 0.0:
		for lake: PackedVector2Array in [JAW, BATH, STEAMER]:
			var inside := _within(p, lake)
			if inside > -5.0:
				inside += 1.1 * _noise(p * 2.3)
				h = lerpf(minf(h, HEIGHT + 0.25), h, smoothstep(-1.2, -5.0, inside)) - 2.6 * smoothstep(-1.4, 5.0, inside) * rise
	# Les cônes des geysers : une pente douce, et un trou au milieu.
	for one: Vector3 in GEYSERS + [DEAD]:
		var out := p.distance_to(Vector2(one.x, one.y))
		if out < 9.0:
			var hole := 2.1 if one == DEAD else 0.7
			var rim := hole + 0.7
			h += one.z * (1.0 - smoothstep(rim, rim + 1.9 * one.z + 1.0, out * (1.0 + 0.12 * _noise(p * 3.0))))
			h -= (one.z + (0.3 if one == DEAD else 0.5)) * (1.0 - smoothstep(hole - 0.5, hole + 0.5, out))
	# Bourrelet au bord du monde, pour que le lac ne se vide pas dans le vide.
	h += 7.0 * smoothstep(183.0, 192.0, x + 3.0 * _noise(p)) * rise * smoothstep(58.0, 74.0, z)
	# Le volcan.
	var lava := 0.0
	var q := (p - PEAK) / ISLAND
	var turn := q.angle()
	var ridges := 0.075 * sin(turn * 7.0 + 1.0) + 0.05 * sin(turn * 13.0) + 0.09 * _noise(p * 1.6)
	var inner := 1.25 - q.length() * (1.0 + ridges)
	if rise >= 1.0 and inner > 0.0:
		var up := clampf(inner / 0.93, 0.0, 1.0)
		var cone := -1.0 + (CONE + 1.0) * pow(up, 1.35)
		if inner > 0.93:
			cone = maxf(CONE - (inner - 0.93) * 34.0, CONE - LAVA_DEPTH)
			lava = 1.0 if cone < CONE - LAVA_DEPTH + 0.6 else 0.0
		else:
			# Quatre coulées qui serpentent jusqu'au lac.
			for start: float in [0.35, 1.9, 3.5, 5.05]:
				var bend := start + 0.22 * sin(up * 9.0 + start * 5.0)
				var wide := q.length() * 20.0 * absf(angle_difference(turn, bend))
				lava = maxf(lava, (1.0 - smoothstep(0.5, 1.5, wide)) * smoothstep(0.12, 0.3, up))
			cone -= 0.5 * lava
			# On la voit plus large que son lit : la grille du relief, un sommet par mètre, y ferait des trous.
			for start: float in [0.35, 1.9, 3.5, 5.05]:
				var bend := start + 0.22 * sin(up * 9.0 + start * 5.0)
				lava = maxf(lava, (1.0 - smoothstep(1.0, 2.3, q.length() * 20.0 * absf(angle_difference(turn, bend)))) * smoothstep(0.04, 0.16, up))
		h = maxf(h, HEIGHT + cone)
	# Son sentier : creusé du côté du cône, remblayé du côté du lac.
	if x > 118.0 and rise >= 1.0:
		var aside := INF
		var level := 0.0
		for i in ASCENT.size() - 1:
			var a := Vector2(ASCENT[i].x, ASCENT[i].z)
			var b := Vector2(ASCENT[i + 1].x, ASCENT[i + 1].z)
			var on := Geometry2D.get_closest_point_to_segment(p, a, b)
			if p.distance_to(on) < aside:
				aside = p.distance_to(on)
				level = lerpf(ASCENT[i].y, ASCENT[i + 1].y, a.distance_to(on) / a.distance_to(b))
		aside = minf(aside - ASCENT_HALF, p.distance_to(Vector2(ASCENT[-1].x, ASCENT[-1].z)) - TERRACE)
		var wild := smoothstep(0.0, 2.2, aside)
		h = lerpf(HEIGHT + level, h, wild)
		lava *= wild
		h = maxf(h, HEIGHT + 0.55 - 2.2 * smoothstep(0.85, 1.4, ((p - QUAY) / QUAY_SIZE).length()))
		# Pas de flaque entre le sentier et le cône.
		h = maxf(h, HEIGHT + 0.4 - 2.0 * smoothstep(0.9, 1.4, ((p - Vector2(128.5, 125.5)) / Vector2(5.0, 9.0)).length()))
		# Le couloir de l'entrée, creusé dans le cône.
		var hall := (p - CRATER_DOOR).rotated(CRATER_TURN)
		if hall.y > -3.4 and hall.y < 0.5:
			h = lerpf(minf(h, HEIGHT + ASCENT[-1].y), h, smoothstep(1.9, 2.7, absf(hall.x)))
	# La butte de la grotte, son entrée et la rive devant.
	elif x <= 118.0 and p.distance_to(MOUND) < 24.0:
		var apron := Geometry2D.get_closest_point_to_segment(p, CAVE_DOOR, Vector2(30.5, 151))
		h = maxf(h, HEIGHT - 1.2 * smoothstep(7.0, 11.5, p.distance_to(apron)))
		var r := (p - MOUND) / MOUND_SIZE
		var body := 1.12 - r.length() * (1.0 + 0.16 * _noise(p * 2.2) + 0.06 * sin(r.angle() * 5.0))
		var hall := (1.0 - smoothstep(1.9, 2.9, absf(p.x - CAVE_DOOR.x))) * smoothstep(151.0, 152.4, p.y)
		h += MOUND_TOP * pow(smoothstep(0.0, 0.8, body), 0.75) * (1.0 - hall)
	return Vector3(h, ash, lava)


## De combien p est dans cette forme, en mètres : négatif dehors.
static func _within(p: Vector2, form: PackedVector2Array) -> float:
	var gap := INF
	for i in form.size():
		gap = minf(gap, p.distance_to(Geometry2D.get_closest_point_to_segment(p, form[i], form[(i + 1) % form.size()])))
	return gap if Geometry2D.is_point_in_polygon(p, form) else -gap


# --- Pose dans le monde --------------------------------------------------------

## Murs et cascade. Appelé avant tout le reste : les lancers de rayons du monde s'y posent.
func build(world: Node3D) -> void:
	name = "Volcano"
	world.add_child(self)
	_close_off()
	_pour(world.get_node("Water"))


## Combien ce point est à l'intérieur de ce qu'on ne doit pas atteindre (en mètres, négatif dehors) : toute l'île, sauf
## l'arrivée du gué, le quai, le sentier et la terrasse de l'entrée.
static func shut(p: Vector2) -> float:
	var island := (1.34 - ((p - PEAK) / ISLAND).length()) * ISLAND.y
	var free := maxf((1.35 - ((p - QUAY) / QUAY_SIZE).length()) * QUAY_SIZE.y, (1.3 - ((p - Vector2(128.5, 125.5)) / Vector2(5.0, 9.0)).length()) * 5.0)
	free = maxf(free, 5.0 - p.distance_to(FORD_TO))
	free = maxf(free, TERRACE + 0.9 - p.distance_to(Vector2(ASCENT[-1].x, ASCENT[-1].z)))
	# Le couloir de l'entrée.
	free = maxf(free, 2.8 - p.distance_to(Geometry2D.get_closest_point_to_segment(p, CRATER_DOOR, CRATER_DOOR + Vector2(0, -3.5).rotated(-CRATER_TURN))))
	for i in ASCENT.size() - 1:
		free = maxf(free, ASCENT_HALF + 1.5 - p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(ASCENT[i].x, ASCENT[i].z), Vector2(ASCENT[i + 1].x, ASCENT[i + 1].z))))
	return minf(island, -free)


## La crête de l'est passe à trois mètres de l'île : un saut suffisait à monter sur le volcan par-derrière, sans le gué.
## Un mur suit donc le tour de l'île, et d'autres ferment le bord du monde. Là où l'on peut marcher jusqu'à lui,
## des orgues de basalte le montrent (_char_trees).
func _close_off() -> void:
	var faces := PackedVector3Array()
	for line in _shut_lines():
		var a := Vector3(line[0].x, HEIGHT - 4.0, line[0].y)
		var b := Vector3(line[1].x, HEIGHT - 4.0, line[1].y)
		var up := Vector3.UP * (CONE + 30.0)
		faces.append_array([a, b, b + up, a, b + up, a + up])
	var ring := ConcavePolygonShape3D.new()
	ring.backface_collision = true
	ring.set_faces(faces)
	var body := Props.obstacle(self)
	body.name = "Shut"
	Props._fit(body, ring)
	# La crête derrière l'île, jusqu'à la mer.
	for wall: Array in [[Vector2(183, 71), Vector2(183, 199)], [Vector2(183, 75), Vector2(212, 75)], [Vector2(183, 197), Vector2(212, 197)]]:
		var slab := BoxShape3D.new()
		slab.size = Vector3(wall[1].x - wall[0].x + 1.0, 120.0, wall[1].y - wall[0].y + 1.0)
		var mid: Vector2 = (wall[0] + wall[1]) / 2.0
		Props._fit(body, slab, Vector3(mid.x, 40.0, mid.y))


## Le tour de la zone fermée, en petits segments : la ligne où « shut » change de signe, sur une grille d'un mètre.
static func _shut_lines() -> Array:
	var lines := []
	for x in range(int(PEAK.x) - 34, int(PEAK.x) + 34):
		Props.breathe.call()
		for z in range(int(PEAK.y) - 28, int(PEAK.y) + 30):
			for corners: Array in [[Vector2(x, z), Vector2(x + 1, z), Vector2(x + 1, z + 1)], [Vector2(x, z), Vector2(x + 1, z + 1), Vector2(x, z + 1)]]:
				var cut := []
				for i in 3:
					var a: Vector2 = corners[i]
					var b: Vector2 = corners[(i + 1) % 3]
					var fa := shut(a)
					var fb := shut(b)
					if (fa > 0.0) != (fb > 0.0):
						cut.append(a.lerp(b, fa / (fa - fb)))
				if cut.size() == 2:
					lines.append(cut)
	return lines


func _pour(sea: MeshInstance3D) -> void:
	# La nappe suit la même parabole que l'eau : elle se détache du bord puis passe devant la falaise.
	var out: Vector2 = (LIP[1] - LIP[0]).orthogonal().normalized()
	if high(LIP[0].x + out.x * 3.0, LIP[0].y + out.y * 3.0):
		out = -out
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 14
	var columns := 12
	var wide: float = LIP[0].distance_to(LIP[1])
	for r in rows + 1:
		var t := float(r) / rows
		var fall := maxf(t - 0.08, 0.0) / 0.92
		var reach := lerpf(-0.9, 0.2, minf(t / 0.08, 1.0)) + 3.5 * sqrt(fall)
		var y := lerpf(LEVEL + 0.12, -0.45, fall)
		for c in columns + 1:
			var along := float(c) / columns
			var at: Vector2 = LIP[0].lerp(LIP[1], along) + out * (reach + 0.35 * fall * sin(along * 17.0))
			made.set_uv(Vector2(along * wide, t))
			made.add_vertex(Vector3(at.x, y, at.y))
	for r in rows:
		for c in columns:
			var i := r * (columns + 1) + c
			for k: int in [i, i + 1, i + columns + 1, i + 1, i + columns + 2, i + columns + 1]:
				made.add_index(k)
	var sheet := MeshInstance3D.new()
	sheet.name = "Waterfall"
	sheet.mesh = made.commit()
	sheet.extra_cull_margin = 16.0
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/waterfall.gdshader")
	paint.set_shader_parameter("mosaic", Trails.WATER_MOSAIC)
	sheet.material_override = paint
	add_child(sheet)
	var foot: Array = LIP.map(func(p): return p + out * 3.9)
	sea.material_override.set_shader_parameter("falls", Vector4(foot[0].x, foot[0].y, foot[1].x, foot[1].y))
	# Embruns au pied de la chute.
	_puffs("Mist", 26, {"period": 2.4, "rise": 2.6, "drift": 1.3, "sizes": Vector2(0.7, 2.2), "young": Color(0.95, 0.99, 1.0, 0.8), "old": Color(0.9, 0.97, 1.0, 0.25)},
		func(dice: RandomNumberGenerator) -> Vector3:
			var p: Vector2 = foot[0].lerp(foot[1], dice.randf()) + out * dice.randf_range(-0.6, 1.0)
			return Vector3(p.x, -0.3, p.y))


## Fumée, vapeur, bulles et arbres brûlés. Appelé une fois le sol connu du moteur physique.
func dress(world: Node3D) -> void:
	_puffs("Smoke", 70, {"period": 15.0, "rise": 44.0, "drift": 4.0, "wind": Vector2(-22.0, -9.0), "sizes": Vector2(4.0, 15.0), "ember": 1.0,
		"young": Color(0.13, 0.11, 0.13, 0.95), "old": Color(0.36, 0.34, 0.37, 0.55)},
		func(dice: RandomNumberGenerator) -> Vector3:
			var p := PEAK + Vector2.from_angle(dice.randf() * TAU) * dice.randf_range(0.0, 3.5)
			return Vector3(p.x, HEIGHT + CONE - 3.0, p.y))
	_puffs("Steam", 300, {"period": 6.5, "rise": 6.5, "drift": 1.4, "wind": Vector2(-2.6, -1.0), "sizes": Vector2(1.6, 6.0), "young": Color(1, 1, 1, 0.34), "old": Color(1, 1, 1, 0.12)}, _afloat.bind(world, 0.0))
	var beads := _batch("Boiling", 260, true)
	var dice := RandomNumberGenerator.new()
	dice.seed = 31
	for i in beads.instance_count:
		beads.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * dice.randf_range(0.35, 1.0)), _afloat(dice, world, 4.5)))
		beads.set_instance_color(i, Color(0.72, 0.96, 0.98))
		beads.set_instance_custom_data(i, Color(0.0, dice.randf(), 0.0))
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/bubble.gdshader")
	paint.set_shader_parameter("mode", 2)
	($Boiling as MultiMeshInstance3D).material_override = paint
	_char_trees(world)


## Un point au hasard sur le lac chaud, à « margin » mètres au moins de la rive.
func _afloat(dice: RandomNumberGenerator, world: Node3D, margin: float) -> Vector3:
	for turn in 200:
		var p := Vector2(dice.randf_range(38, 190), dice.randf_range(-72, 192))
		if high(p.x, p.y) and range(5).all(func(i):
			var q := p + (Vector2.from_angle(i * TAU / 4.0) * margin if i < 4 else Vector2.ZERO)
			var h: Variant = world.ground_height(q.x, q.y)
			return h != null and h < LEVEL and high(q.x, q.y)):
			return Vector3(p.x, LEVEL, p.y)
	return Vector3(100, LEVEL, 100)


func _batch(title: String, count: int, tinted: bool) -> MultiMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = tinted
	many.use_custom_data = true
	many.mesh = quad
	many.instance_count = count
	var view := MultiMeshInstance3D.new()
	view.name = title
	view.multimesh = many
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.extra_cull_margin = 60.0
	add_child(view)
	return many


func _puffs(title: String, count: int, look: Dictionary, place: Callable) -> void:
	var many := _batch(title, count, false)
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	for i in count:
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, place.call(dice)))
		# Naissances réparties régulièrement : la colonne de fumée n'a pas de trous.
		many.set_instance_custom_data(i, Color((i + 0.5 * dice.randf()) / count, dice.randf_range(0.75, 1.25), 0.0))
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/puff.gdshader")
	for key: String in look:
		paint.set_shader_parameter(key, look[key])
	(get_node(title) as MultiMeshInstance3D).material_override = paint


## Troncs calcinés et blocs de basalte semés sur le plateau ; tout au sud, une vraie forêt brûlée, qui cache le nid.
func _char_trees(world: Node3D) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 19
	var trunks: Array[Transform3D] = []
	var rocks: Array[Transform3D] = []
	for turn in 5000:
		if trunks.size() >= 110 and rocks.size() >= 80:
			break
		var p := Vector2(dice.randf_range(24, 182), dice.randf_range(-86, 192))
		if turn % 5 < 2:
			p = Vector2(dice.randf_range(74, 176), dice.randf_range(158, 192))
		if not high(p.x, p.y) or Trails.worn(p.x, p.y) > 0.05 or p.distance_to(PEAK) < 32.0 or Pays.rampart(p):
			continue
		if world.bus_stops.any(func(s): return Vector2(s.position.x, s.position.z).distance_to(p) < 9.0):
			continue
		if p.distance_to(TOWN) < 25.0 or p.distance_to(NEST) < 8.0 or (GEYSERS + [DEAD]).any(func(g): return p.distance_to(Vector2(g.x, g.y)) < g.z + 7.0):
			continue
		var h: Variant = world.ground_height(p.x, p.y)
		var beside: Variant = world.ground_height(p.x + 1.0, p.y + 1.0)
		if h == null or beside == null or h < LEVEL + 0.25 or absf(h - beside) > 0.5:
			continue
		var at := Vector3(p.x, h, p.y)
		if (trunks + rocks).any(func(t): return t.origin.distance_to(at) < 3.0):
			continue
		var pose := Basis(Vector3.UP, dice.randf() * TAU)
		# Rien devant les entrées du pont.
		if Bridge.gap(p.x, p.y) < 3.0:
			continue
		# Ni autour de l'explorateur, du gué et de la grotte.
		if p.distance_to(BEETLE) < 6.0 or p.distance_to(FORD_FROM) < 5.0 or p.distance_to(CAVE_DOOR) < 9.0 or p.distance_to(MOUND) < 13.0:
			continue
		if trunks.size() < 110 and turn % 2:
			trunks.append(Transform3D(pose.rotated(Vector3.RIGHT, dice.randf_range(-0.12, 0.12)).scaled(Vector3.ONE * dice.randf_range(0.8, 1.3)), at - Vector3.UP * 0.1))
			Props.pillar(self, at, 0.4, 5.0)
		elif rocks.size() < 80 and turn % 2 == 0:
			var size := dice.randf_range(0.5, 1.5)
			rocks.append(Transform3D(pose.scaled(Vector3(size, size * dice.randf_range(0.7, 1.5), size) * 0.68), at - Vector3.UP * 0.1))
	# La file d'orgues qui ferme l'arrière de l'île, partout où l'on pourrait marcher jusqu'au mur.
	var row: Array[Transform3D] = []
	for line in _shut_lines():
		var p: Vector2 = line[0]
		var h: Variant = world.ground_height(p.x, p.y)
		if h == null or h < LEVEL + 0.35 or h > HEIGHT + 5.5 or p.distance_to(CRATER_DOOR) < 5.0:
			continue
		if row.any(func(t): return Vector2(t.origin.x, t.origin.z).distance_to(p) < 1.7):
			continue
		# Au bord de l'eau, le sol plonge : elle part du plus bas de ce qu'elle couvre.
		var low: float = h
		for i in 8:
			var beside := p + Vector2.from_angle(TAU * i / 8.0) * 1.6
			low = minf(low, Pays.height(beside.x, beside.y))
		row.append(Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3(1.35, dice.randf_range(1.0, 1.6) + 0.4 * (h - low), 1.35)), Vector3(p.x, maxf(low, h - 2.5) - 0.3, p.y)))
	rocks.append_array(row)
	# Les mêmes modèles que ce qui est semé (tools/pierres.py) : ils ne font qu'un avec le décor.
	_scatter("BurntTrees", Bourgs.mesh("arbre_mort"), trunks)
	_scatter("Basalt", Bourgs.mesh("orgues"), rocks)
	Props.hull_batch($Basalt, ($Basalt as MultiMeshInstance3D).multimesh.mesh, rocks)


func _scatter(title: String, mesh: Mesh, poses: Array[Transform3D]) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = poses.size()
	for i in poses.size():
		many.set_instance_transform(i, poses[i])
	var view := MultiMeshInstance3D.new()
	view.name = title
	view.multimesh = many
	Bourgs.dress(view, mesh)
	add_child(view)
