extends SceneTree
## Calcule le relief de tout le pays sur une grille d'un mètre : le village (terrain d'origine, repris tel quel), le
## volcan (Volcano.shape), la Banquise (Glacier.shape), la Ruche, le Désert, la Mine et la mer (Pays). Enregistre :
## - assets/models/pays.scn : le sol en carrés de 40 m (couleur = cendre, lave, neige, glace ; CUSTOM0 = miel, sable,
##   mine, et terre à nu) ;
## - assets/models/relief.res : les hauteurs, pour le moteur physique ;
## - assets/models/eaux.scn : la nappe de chaque lac en hauteur, sous le numéro du lac ;
## - assets/textures/terrain/pays.png : zones, lacs et distance aux frontières (Pays.PLAN).
## À relancer si pays.gd, volcano.gd ou glacier.gd changent, avant bake_shore.gd :
## godot --headless --path godot --script res://tools/bake_pays.gd [-- plan]   (« plan » : un aperçu dans user://, rien d'autre)

const TERRAIN := "res://assets/models/terrain.obj"
const CHUNK := 40
const CELL := 2.5
const BED := -3.2
const FAR := 1.0e6

var wide: int = Pays.TO.x - Pays.FROM.x + 1
var tall: int = Pays.TO.y - Pays.FROM.y + 1
var count := wide * tall

var base := PackedFloat32Array()
var zones := PackedByteArray()
var pools := PackedByteArray()
var heights := PackedFloat32Array()
var tints := PackedColorArray()
var soils := PackedColorArray()
## Distances en mètres : à la mer, à la terre, à une autre zone, au village, à un chemin, à un passage.
var to_sea: PackedFloat32Array
var to_land: PackedFloat32Array
var to_other: PackedFloat32Array
var to_middle: PackedFloat32Array
var to_road: PackedFloat32Array
var to_volcano: PackedFloat32Array
## Hauteur moyenne des planchers de zone alentour, et part de chaque zone.
var plinth: PackedFloat32Array
var shares: Array[PackedFloat32Array] = []

var broad := FastNoiseLite.new()
var fine := FastNoiseLite.new()


func _initialize() -> void:
	run.call_deferred()


func at(i: int) -> Vector2:
	return Vector2(i % wide + Pays.FROM.x, i / wide + Pays.FROM.y)


## Un travail case par case, sur tous les cœurs.
func each(job: Callable) -> void:
	var task := WorkerThreadPool.add_group_task(func(row: int):
		for x in wide:
			job.call(row * wide + x), tall)
	WorkerThreadPool.wait_for_group_task_completion(task)


func run() -> void:
	broad.seed = 7
	broad.frequency = 0.017
	broad.fractal_octaves = 3
	fine.seed = 11
	fine.frequency = 0.07
	fine.fractal_octaves = 2
	Volcano._noise(Vector2.ZERO)
	Glacier._noise(Vector2.ZERO)
	for list: Variant in [base, heights]:
		list.resize(count)
	zones.resize(count)
	pools.resize(count)
	tints.resize(count)
	soils.resize(count)
	await _sound()
	each(func(i): zones[i] = _region(at(i)))
	_tidy()
	_measure()
	each(_raise)
	var err := _draw_plan()
	if "plan" in OS.get_cmdline_user_args():
		_preview()
	elif err == OK:
		err = _save_land()
		if err == OK:
			err = _save_pools()
	quit(err)


## Les hauteurs d'origine, par lancers de rayons.
func _sound() -> void:
	var faces: PackedVector3Array = load(TERRAIN).get_faces()
	for i in faces.size():
		faces[i] *= Vector3(3.0, 2.0, 3.0)
	var collider := ConcavePolygonShape3D.new()
	collider.backface_collision = true
	collider.set_faces(faces)
	var shape := CollisionShape3D.new()
	shape.shape = collider
	var body := StaticBody3D.new()
	body.add_child(shape)
	root.add_child(body)
	await physics_frame
	await physics_frame
	var space := root.world_3d.direct_space_state
	for i in count:
		var p := at(i)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, 400, p.y), Vector3(p.x, -100, p.y)))
		# Les petits lacs sont des trous dans le terrain d'origine.
		base[i] = hit.position.y if hit else -2.2


# --- Formes ------------------------------------------------------------------------------------------------------------

func _torn(p: Vector2) -> Vector2:
	return p + Vector2(broad.get_noise_2dv(p), broad.get_noise_2dv(p + Vector2(517, 91))) * 24.0 \
		+ Vector2(fine.get_noise_2dv(p), fine.get_noise_2dv(p + Vector2(313, 47))) * 2.4


func _region(p: Vector2) -> int:
	if Volcano.high(p.x, p.y):
		return Pays.VOLCAN
	var q := _torn(p)
	var r := (q - Pays.HEART) / Pays.REACH
	if pow(absf(r.x), Pays.SOFT) + pow(absf(r.y), Pays.SOFT) > 1.0:
		return Pays.MER
	# À l'est, le plateau du volcan va jusqu'à la mer.
	if p.x > 188.0 and p.y > -66.0 and p.y < 196.0:
		return Pays.MER
	if Glacier.high(p.x, p.y):
		return Pays.GLACE
	# Près des passages, la frontière suit son tracé : l'arche doit tomber dessus.
	var near := INF
	for gate in Pays.GATES:
		near = minf(near, p.distance_to(Vector2(gate.x, gate.y)))
	q = p.lerp(q, smoothstep(6.0, 26.0, near))
	if Geometry2D.is_point_in_polygon(q, Pays.MIDDLE):
		return Pays.GLACE if p.y < -54.0 + 4.0 * fine.get_noise_2dv(p) + 16.0 * broad.get_noise_2dv(p * 1.6) * smoothstep(8.0, 30.0, near) and Glacier.shape(p.x, p.y, 0.0).y > 0.0 else Pays.CENTRE
	if Geometry2D.is_point_in_polygon(q, Pays.HIVE):
		return Pays.RUCHE
	if Geometry2D.is_point_in_polygon(q, Pays.SANDS):
		return Pays.DESERT
	return Pays.GLACE if p.y < 0.0 else Pays.MINE


## Les miettes d'une zone chez sa voisine, et les îlots : elles prennent la couleur d'à côté.
func _tidy() -> void:
	var seen := PackedByteArray()
	seen.resize(count)
	for start in count:
		if seen[start]:
			continue
		var who := zones[start]
		var lot := PackedInt32Array([start])
		seen[start] = 1
		var head := 0
		while head < lot.size():
			var i := lot[head]
			head += 1
			for d: int in [1, -1, wide, -wide]:
				var k := i + d
				if k >= 0 and k < count and absi(k % wide - i % wide) <= 1 and not seen[k] and zones[k] == who:
					seen[k] = 1
					lot.append(k)
		if lot.size() < 1500:
			for i in lot:
				zones[i] = zones[start - 1]


## Distance de chaque case à la plus proche de celles qui répondent « oui » (deux passes de 8 voisins).
func _spread(yes: Callable) -> PackedFloat32Array:
	var gap := PackedFloat32Array()
	gap.resize(count)
	var from := PackedInt32Array()
	from.resize(count)
	for i in count:
		var on: bool = yes.call(i)
		gap[i] = 0.0 if on else FAR
		from[i] = i if on else -1
	for back in [false, true]:
		var s := -1 if back else 1
		for n in count:
			var i := count - 1 - n if back else n
			var x := i % wide
			var z := i / wide
			for d: Vector2i in [Vector2i(-s, 0), Vector2i(0, -s), Vector2i(-s, -s), Vector2i(s, -s)]:
				var a := x + d.x
				var b := z + d.y
				if a < 0 or b < 0 or a >= wide or b >= tall:
					continue
				var k := from[b * wide + a]
				if k < 0:
					continue
				var far := Vector2(k % wide - x, k / wide - z).length()
				if far < gap[i]:
					gap[i] = far
					from[i] = k
	return gap


## Moyenne sur un carré de 2r+1, deux fois.
func _blur(list: PackedFloat32Array, r: int) -> PackedFloat32Array:
	for turn in 2:
		for step: int in [1, wide]:
			var out := PackedFloat32Array()
			out.resize(count)
			var lines := tall if step == 1 else wide
			var length := wide if step == 1 else tall
			for l in lines:
				var start := l * wide if step == 1 else l
				var sum := 0.0
				for k in range(-r, r + 1):
					sum += list[start + clampi(k, 0, length - 1) * step]
				for k in length:
					out[start + k * step] = sum / (2 * r + 1)
					sum += list[start + mini(k + r + 1, length - 1) * step] - list[start + maxi(k - r, 0) * step]
			list = out
	return list


func _measure() -> void:
	to_sea = _spread(func(i): return zones[i] == Pays.MER)
	to_land = _spread(func(i): return zones[i] != Pays.MER)
	to_middle = _spread(func(i): return zones[i] == Pays.CENTRE)
	to_volcano = _spread(func(i): return zones[i] == Pays.VOLCAN)
	to_other = _spread(func(i):
		if zones[i] == Pays.MER or zones[i] == Pays.VOLCAN:
			return false
		for d: int in [1, wide, -1, -wide]:
			var k := clampi(i + d, 0, count - 1)
			if zones[k] != zones[i] and zones[k] != Pays.MER and zones[k] != Pays.VOLCAN:
				return true
		return false)
	var worn := PackedByteArray()
	worn.resize(count)
	for road: Array in Pays.ROADS:
		var line := Pays.soften(road[1])
		for k in line.size() - 1:
			var steps := ceili(line[k].distance_to(line[k + 1]) * 2.0)
			for s in steps + 1:
				var p := Vector2i(line[k].lerp(line[k + 1], float(s) / steps).round()) - Pays.FROM
				worn[p.y * wide + p.x] = 1
	to_road = _spread(func(i): return worn[i] == 1)
	# Le plancher : chaque zone à sa hauteur, fondue avec ses voisines. Sous le volcan, celui d'à côté.
	var flat := PackedFloat32Array()
	flat.resize(count)
	for i in count:
		var p := at(i)
		var who := zones[i]
		flat[i] = Pays.FLOOR[who] if who != Pays.VOLCAN and who != Pays.MER else 5.0 if p.y > 178.0 else 4.0 if p.y < -60.0 else 0.0
		if who == Pays.MER:
			flat[i] = 3.0
	plinth = _blur(flat, 4)
	for who in [Pays.RUCHE, Pays.DESERT, Pays.MINE]:
		var share := PackedFloat32Array()
		share.resize(count)
		for i in count:
			share[i] = 1.0 if zones[i] == who else 0.0
		shares.append(_blur(share, 2))


# --- Relief ------------------------------------------------------------------------------------------------------------

func _dice(cell: Vector2i, chance: int) -> float:
	return absf(fmod(sin(cell.x * 127.1 + cell.y * 311.7 + chance * 74.7) * 43758.5453, 1.0))


## Une chaîne de pics : le plus haut des cônes semés un par case.
func _peaks(p: Vector2, size: float) -> float:
	var home := Vector2i((p / size).floor())
	var best := 0.0
	for z in range(-1, 2):
		for x in range(-1, 2):
			var cell := home + Vector2i(x, z)
			var top := (Vector2(cell) + Vector2(0.2 + 0.6 * _dice(cell, 1), 0.2 + 0.6 * _dice(cell, 2))) * size
			var off := p - top
			var out := off.length() * (1.0 + 0.16 * sin(off.angle() * 5.0 + _dice(cell, 3) * 9.0) + 0.25 * fine.get_noise_2dv(p * 1.3))
			best = maxf(best, 1.0 - out / (size * lerpf(0.72, 1.05, _dice(cell, 4))))
	return best


## Alvéoles : x, z du centre de la case et distance à son bord.
func _comb(p: Vector2, size: float) -> Vector3:
	var a := Vector2(size * sqrt(3.0), size * 3.0)
	var g := (p / a).round() * a
	var h := ((p - a / 2.0) / a).round() * a + a / 2.0
	var c := g if p.distance_squared_to(g) < p.distance_squared_to(h) else h
	var d := (p - c).abs()
	return Vector3(c.x, c.y, size * sqrt(3.0) / 2.0 - maxf(d.x, d.x * 0.5 + d.y * sqrt(3.0) / 2.0))


func _raise(i: int) -> void:
	var p := at(i)
	var who := zones[i]
	var h := base[i]
	var ground := plinth[i]
	var rough := fine.get_noise_2dv(p)
	# Rien d'autre que du plat là où l'on marche et où l'on bâtit.
	var clear := to_road[i] - 3.2
	var plot := INF
	for spot in Pays.FLATS:
		plot = minf(plot, p.distance_to(Vector2(spot.x, spot.y)) - spot.z)
	clear = minf(clear, plot)
	var pool := 0
	var deep := -INF
	for id: int in Pays.LAKES:
		var d := Pays.inside(p, id)
		if d > deep:
			deep = d
			pool = id
	if who == Pays.GLACE or who == Pays.CENTRE or who == Pays.VOLCAN:
		# Le terrain d'origine, jusqu'à la couronne de collines qui l'entourait.
		var kept := smoothstep(-160.0, -148.0, p.x) * smoothstep(112.0, 98.0, p.x) * smoothstep(-8.0, 2.0, p.y - lerpf(-206.0, -178.0, smoothstep(-115.0, -30.0, p.x)))
		if who == Pays.VOLCAN:
			kept = 1.0 - smoothstep(168.0, 184.0, maxf(p.x, p.y))
		h = h * kept
		if who == Pays.GLACE:
			h *= smoothstep(1.0, 7.0, to_road[i])
	else:
		# De la colline de l'ouest, il reste un rocher à cheval sur la frontière.
		h = base[i] if who == Pays.RUCHE and p.distance_to(Vector2(-126, -109)) < 24.0 else 0.0
	var own := 1.0 - smoothstep(0.0, 9.0, to_middle[i])
	var free := smoothstep(0.0, 9.0, clear) * smoothstep(-2.0, -11.0, deep) * smoothstep(5.0, 18.0, to_other[i])
	match who:
		Pays.RUCHE:
			var up := ground + 0.3 * rough + 0.5 * maxf(broad.get_noise_2dv(p * 1.5), 0.0)
			# Des terrasses en alvéoles.
			var cell := _comb(p, 6.0)
			var c := Vector2(cell.x, cell.y)
			var tier := broad.get_noise_2dv(c * 2.2 + Vector2(40, 900))
			var steps := (1.5 if tier > 0.14 else 0.0) + (1.5 if tier > 0.34 else 0.0)
			var j := (clampi(roundi(c.y) - Pays.FROM.y, 0, tall - 1)) * wide + clampi(roundi(c.x) - Pays.FROM.x, 0, wide - 1)
			# Entière ou absente : une alvéole coupée par un chemin ne ressemble à rien.
			var room := INF
			for spot in Pays.FLATS:
				room = minf(room, c.distance_to(Vector2(spot.x, spot.y)) - spot.z)
			for id in [Pays.GRAND_SIROP, Pays.CARAMEL]:
				room = minf(room, -Pays.inside(c, id) - 4.0)
			if to_road[j] < 10.5 or room < 7.0 or to_other[j] < 13.0 or to_sea[j] < 14.0:
				steps = 0.0
			up += steps * smoothstep(0.0, 1.0, cell.z)
			h = maxf(up, h) if h > 0.6 else up
		Pays.DESERT:
			var beat := (p.x * 0.42 + p.y * 0.91) / 21.0 + 1.6 * broad.get_noise_2dv(p * 0.8)
			var t := beat - floorf(beat)
			var crest := t / 0.72 if t < 0.72 else (1.0 - t) / 0.28
			crest = smoothstep(0.0, 1.0, crest) * 0.55 + crest * 0.45
			var swell := 1.1 + 2.6 * clampf(0.5 + broad.get_noise_2dv(p * 0.9 + Vector2(77, 300)), 0.0, 1.0)
			h = ground + 0.15 * rough + crest * swell * free * smoothstep(4.0, 18.0, to_sea[i])
			for one in Pays.MESAS:
				var off := p - Vector2(one.x, one.y)
				var out := off.length() / one.z * (1.0 + 0.10 * sin(off.angle() * 4.0 + one.x) + 0.22 * rough)
				# Trois marches de roche, le haut un peu creusé.
				var rise := smoothstep(1.02, 0.86, out) * 0.42 + smoothstep(0.80, 0.66, out) * 0.34 + smoothstep(0.58, 0.46, out) * 0.24
				h = maxf(h, ground + one.w * rise - 0.3 * smoothstep(0.4, 0.0, out))
		Pays.MINE:
			h = ground + 0.25 * rough
			var room := minf(minf(clear - 0.5, -deep - 4.0), to_sea[i] - 5.0)
			room = minf(room, (to_volcano[i] - 2.0) * 1.4)
			var up := maxf(_peaks(p, 24.0), 0.72 * _peaks(p + Vector2(300, 90), 13.0))
			var height := lerpf(15.0, 27.0, clampf(0.5 + broad.get_noise_2dv(p * 0.7), 0.0, 1.0))
			h += (2.5 + height * pow(clampf(up, 0.0, 1.0), 1.1)) * smoothstep(0.0, 8.0, room) * smoothstep(0.0, 14.0, room + 3.0)
			for one in Pays.MOUTHS:
				# La galerie est plate ; juste derrière, la montagne se dresse.
				var ahead := (Vector2(one.z, one.w) - Vector2(one.x, one.y)).normalized()
				var from := p - Vector2(one.x, one.y)
				var behind := -from.dot(ahead)
				var beside := absf(from.dot(ahead.orthogonal()))
				if behind < 1.4 and behind > -8.0:
					h = lerpf(minf(h, ground), h, smoothstep(5.0, 9.0, beside))
				h = maxf(h, ground + (9.5 + 1.6 * rough) * smoothstep(1.3, 4.6, behind) * smoothstep(24.0, 10.0, behind) * smoothstep(10.5, 5.5, beside))
	if who == Pays.CENTRE:
		for one: Array in Pays.SHORES:
			var r := Vector2(one[2], one[3])
			var in_ := (1.0 - ((p - Vector2(one[0], one[1])) / r).length()) * minf(r.x, r.y) + 1.3 * rough
			h = maxf(h, lerpf(-2.2, one[4], smoothstep(-3.5, 1.2, in_)))
		for one in Pays.KNOLLS:
			var far := p.distance_to(Vector2(one.x, one.y)) / one.z * (1.0 + 0.18 * rough)
			h += one.w * smoothstep(1.0, 0.15, far)
	if who == Pays.GLACE or who == Pays.CENTRE:
		var cold := Glacier.shape(p.x, p.y, h)
		h = cold.x
		tints[i].b = cold.y
		tints[i].a = cold.z
		var fresh := maxf(smoothstep(58.0, 74.0, p.x), maxf(smoothstep(-186.0, -200.0, p.y), smoothstep(-90.0, -104.0, p.x)))
		if who == Pays.GLACE and fresh > 0.0:
			# Les nouveaux coins : de grandes congères, et des blocs de glace dressés au loin.
			h += 0.9 * maxf(broad.get_noise_2dv(p * 1.8), 0.0) * free * fresh
			var far := smoothstep(10.0, 22.0, minf(clear, to_volcano[i] - 4.0)) * smoothstep(8.0, 16.0, to_sea[i]) * smoothstep(-6.0, -18.0, deep)
			h += fresh * 13.0 * pow(maxf(_peaks(p + Vector2(50, 20), 21.0), 0.0), 1.3) * far * smoothstep(0.02, 0.2, broad.get_noise_2dv(p + Vector2(200, 10)))
	# Loin du village on rejoint peu à peu le plancher de la zone.
	if who != Pays.CENTRE and who != Pays.VOLCAN and own > 0.0 and who != Pays.GLACE:
		h = lerpf(h, ground, own * 0.6)
	# Un chemin qui quitte le village monte en pente douce jusqu'au plancher de la zone voisine.
	if who == Pays.CENTRE:
		h = lerpf(maxf(h, ground), h, smoothstep(0.0, 4.0, clear))
	# Chemins et places : on aplanit.
	if who != Pays.CENTRE and who != Pays.VOLCAN and who != Pays.MER:
		h = lerpf(ground + 0.05 * rough, h, smoothstep(0.0, 4.0, clear))
	# L'eau.
	if deep > -9.0 and Pays.LAKES[pool][0] == who:
		var inner := deep + 1.1 * rough
		var top: float = Pays.FLOOR[who]
		h = lerpf(minf(h, top + 0.25), h, smoothstep(-1.4, -6.0, inner)) - 2.6 * smoothstep(-1.4, 5.0, inner)
		if who == Pays.GLACE:
			tints[i].a = maxf(tints[i].a, smoothstep(-2.6, -0.6, inner))
		if inner > -3.0:
			pools[i] = pool
	# Le mur de rochers d'une zone à l'autre, ouvert aux passages et aux chemins.
	if who != Pays.VOLCAN and who != Pays.MER:
		var gap := INF
		for gate in Pays.GATES:
			gap = minf(gap, p.distance_to(Vector2(gate.x, gate.y)))
		var thick := 4.2 + 1.8 * broad.get_noise_2dv(p * 2.0) + 1.2 * rough
		var wall := smoothstep(thick, thick - 3.0, to_other[i]) * smoothstep(3.6, 6.0, minf(clear + 3.2, gap)) * smoothstep(1.0, 5.0, to_volcano[i])
		if who == Pays.CENTRE or to_middle[i] < 9.0:
			# Les vieux chemins du village ne sont pas dans Pays.ROADS : ici le mur reste bas près du volcan et du Banquise.
			wall *= smoothstep(60.0, 40.0, p.x) if p.y > -70.0 and p.y < 100.0 else 1.0
		var crown := 4.6 + 3.4 * broad.get_noise_2dv(p * 1.7 + Vector2(9, 9)) + 1.6 * rough
		h = maxf(h, lerpf(h, ground + crown, wall))
		soils[i].a = wall
	# La plage, ou la falaise.
	var shore: float = {Pays.GLACE: 5.0, Pays.RUCHE: 10.0, Pays.DESERT: 17.0, Pays.MINE: 6.0, Pays.VOLCAN: 3.0, Pays.CENTRE: 8.0}.get(who, 1.0)
	if who == Pays.MER:
		h = -1.1 - 2.1 * smoothstep(0.0, 9.0, to_land[i])
	elif who != Pays.VOLCAN and who != Pays.CENTRE:
		h = lerpf(-1.1, h, smoothstep(0.0, shore, to_sea[i]))
	soils[i].r = shares[0][i]
	soils[i].g = shares[1][i]
	soils[i].b = shares[2][i]
	# Le volcan, par-dessus tout le monde.
	if to_volcano[i] < 40.0 and (p.x > 12.0 and p.y > -130.0):
		var hot := Volcano.shape(p.x, p.y, h if who != Pays.VOLCAN else base[i] * (1.0 - smoothstep(168.0, 184.0, maxf(p.x, p.y))))
		if hot.x > h + 0.02 or who == Pays.VOLCAN:
			h = hot.x
			tints[i].r = hot.y
			tints[i].g = hot.z
			soils[i].a *= 1.0 - hot.y
	# Vue du village, la falaise claire devient du basalte pierre à pierre, pas d'un coup.
	if who == Pays.CENTRE or to_middle[i] < 6.0:
		tints[i].r = maxf(tints[i].r, smoothstep(16.0, 1.0, to_volcano[i]) * smoothstep(1.0, 2.2, h))
	heights[i] = h


# --- Fichiers ------------------------------------------------------------------------------------------------------------

func _draw_plan() -> Error:
	var img := Image.create(wide, tall, false, Image.FORMAT_RGB8)
	for i in count:
		img.set_pixel(i % wide, i / wide, Color8(zones[i] * 40, pools[i] * 12, int(minf(to_other[i], 30.0) * 8.0)))
	return img.save_png("res://assets/textures/terrain/pays.png")


func _save_land() -> Error:
	var land := Node3D.new()
	land.name = "Land"
	var kept := 0
	for cz in range(0, tall - 1, CHUNK):
		for cx in range(0, wide - 1, CHUNK):
			var w := mini(CHUNK, wide - 1 - cx) + 1
			var t := mini(CHUNK, tall - 1 - cz) + 1
			var verts := PackedVector3Array()
			var colors := PackedColorArray()
			var custom := PackedByteArray()
			var dry := false
			for z in t:
				for x in w:
					var i := (cz + z) * wide + cx + x
					dry = dry or heights[i] > BED + 0.4
					verts.append(Vector3(x, heights[i], z))
					colors.append(tints[i])
					for part in 4:
						custom.append(roundi(clampf(soils[i][part], 0.0, 1.0) * 255.0))
			if not dry:
				continue
			var order := PackedInt32Array()
			for z in t - 1:
				for x in w - 1:
					var a := z * w + x
					# Diagonale la plus courte : les arêtes des falaises restent nettes.
					if absf(verts[a].y - verts[a + w + 1].y) < absf(verts[a + 1].y - verts[a + w].y):
						order.append_array([a, a + 1, a + w + 1, a, a + w + 1, a + w])
					else:
						order.append_array([a, a + 1, a + w, a + 1, a + w + 1, a + w])
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_COLOR] = colors
			arrays[Mesh.ARRAY_CUSTOM0] = custom
			arrays[Mesh.ARRAY_INDEX] = order
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			var view := MeshInstance3D.new()
			view.name = "S%d_%d" % [cx / CHUNK, cz / CHUNK]
			view.mesh = mesh
			view.position = Vector3(cx + Pays.FROM.x, 0, cz + Pays.FROM.y)
			view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# La courbure du monde descend le sol au dessin : cette marge couvre la descente.
			view.extra_cull_margin = 30.0
			land.add_child(view)
			view.owner = land
			kept += 1
	print("Sol : %d carrés" % kept)
	var err := _pack(land, Pays.LAND)
	var relief := HeightMapShape3D.new()
	relief.map_width = wide
	relief.map_depth = tall
	relief.map_data = heights
	return ResourceSaver.save(relief, Pays.RELIEF, ResourceSaver.FLAG_COMPRESS) if err == OK else err


## Une nappe par lac, taillée large : le bord se cache sous la berge.
func _save_pools() -> Error:
	var waters := Node3D.new()
	waters.name = "Waters"
	var forms := {1: [Volcano.EDGE, Volcano.LEVEL], 6: [Geometry2D.offset_polygon(Glacier.LAKE, 4.0)[0], Glacier.LEVEL]}
	for id: int in Pays.LAKES:
		var ring := PackedVector2Array()
		var heart := Vector2.ZERO
		for one: Vector4 in Pays.LAKES[id][1]:
			heart += Vector2(one.x, one.y) / Pays.LAKES[id][1].size()
		for k in 72:
			var way := Vector2.from_angle(TAU * k / 72.0)
			var out := 1.0
			while out < 90.0 and Pays.inside(heart + way * out, id) > -4.0:
				out += 0.5
			ring.append(heart + way * out)
		forms[id] = [ring, Pays.level(id)]
	for id: int in forms:
		var verts := PackedVector3Array()
		var order := PackedInt32Array()
		var box := Rect2(forms[id][0][0], Vector2.ZERO)
		for p: Vector2 in forms[id][0]:
			box = box.expand(p)
		var z := box.position.y
		while z < box.end.y:
			var x := box.position.x
			while x < box.end.x:
				var tile := PackedVector2Array([Vector2(x, z), Vector2(x + CELL, z), Vector2(x + CELL, z + CELL), Vector2(x, z + CELL)])
				for part in Geometry2D.intersect_polygons(tile, forms[id][0]):
					var first := verts.size()
					for p in part:
						verts.append(Vector3(p.x, 0.0, p.y))
					for k in Geometry2D.triangulate_polygon(part):
						order.append(first + k)
				x += CELL
			z += CELL
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_INDEX] = order
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var view := MeshInstance3D.new()
		view.name = "Eau%d" % id
		view.mesh = mesh
		view.position.y = forms[id][1]
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.extra_cull_margin = 30.0
		waters.add_child(view)
		view.owner = waters
	return _pack(waters, "res://assets/models/eaux.scn")


func _pack(what: Node, path: String) -> Error:
	var scene := PackedScene.new()
	var err := scene.pack(what)
	what.free()
	return ResourceSaver.save(scene, path, ResourceSaver.FLAG_COMPRESS) if err == OK else err


## Vue de dessus ombrée, pour juger le tracé.
func _preview() -> void:
	var img := Image.create(wide, tall, false, Image.FORMAT_RGB8)
	var paint := [Color("5ca86a"), Color("584d58"), Color("e6eef8"), Color("d8bd55"), Color("e8ac66"), Color("8490a6"), Color("2f6fa6")]
	for i in count:
		var c: Color = paint[zones[i]]
		var h := heights[i]
		var p := at(i)
		var wet := -0.333
		if Volcano.high(p.x, p.y):
			wet = Volcano.LEVEL
		elif Glacier.high(p.x, p.y) and zones[i] == Pays.GLACE and to_sea[i] > 6.0:
			wet = Glacier.LEVEL
		elif pools[i]:
			wet = Pays.level(pools[i])
		if h < wet:
			c = {12: Color("e89a28"), 13: Color("e89a28"), 14: Color("b8302c"), 15: Color("e8b818"), 16: Color("c4d4e0")}.get(pools[i], Color("3f8fc0") if zones[i] != Pays.MER else c)
		elif i > wide:
			var lit := clampf(0.5 + 0.28 * (heights[i] - heights[i - 1 - wide]), 0.15, 1.0)
			c = c.darkened(0.5 - lit) if lit < 0.5 else c.lightened((lit - 0.5) * 0.6)
			if tints[i].g > 0.4:
				c = Color("ff8a30")
			if to_road[i] < 1.6:
				c = c.lerp(Color("a06a3a"), 0.6)
		for gate in Pays.GATES:
			if p.distance_to(Vector2(gate.x, gate.y)) < 3.0:
				c = Color.MAGENTA
		for spot in Pays.FLATS:
			if absf(p.distance_to(Vector2(spot.x, spot.y)) - spot.z) < 0.6:
				c = Color.BLACK
		if int(p.x) % 50 == 0 and int(p.y) % 50 == 0:
			c = Color.WHITE
		img.set_pixel(i % wide, i / wide, c)
	img.resize(wide * 2, tall * 2, Image.INTERPOLATE_NEAREST)
	img.save_png("user://apercu_pays.png")
