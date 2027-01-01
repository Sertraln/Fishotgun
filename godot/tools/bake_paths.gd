extends SceneTree
## Trace les chemins du village et plante les bosquets, puis enregistre :
## - assets/textures/terrain/paths.png : 2 pixels par mètre. Rouge = usure de l'herbe (0 = intacte,
##   1 = terre nue), vert = distance à la rive (8 m et plus = 255) ;
## - assets/data/groves.csv : sapins ajoutés à ceux de l'équipe (trees.csv).
## À relancer si le terrain, les arrêts, la boutique ou les points de pêche bougent, puis réimporter :
## godot --headless --path godot --script res://tools/bake_paths.gd [-- chemins]   (« chemins » : garde les sapins en place)
##
## Les chemins cherchent le trajet le plus facile (plat, sec, loin des troncs) et réutilisent
## ceux déjà tracés, comme de vrais sentiers. Aucun ne mène aux clins d'œil : ils restent cachés.

const HALF := 340          # la carte va de -340 à +340 m
const SIDE := HALF * 2 + 1 # une case de recherche par mètre
const FINE := SIDE * 2     # pixels de l'image d'usure
const GROVES := 17
const LONERS := 26
## Trois croisements de la plaine : au nord du grand lac, dans la forêt de l'ouest, dans la prairie.
const EAST := Vector2(62, 1.6)
const WEST := Vector2(-120, -19.4)
const PRAIRIE := Vector2(-100, 51.6)

var world: Node3D
var heights := PackedFloat32Array()
var wear := PackedFloat32Array()
var shore := PackedFloat32Array()
var grid := AStarGrid2D.new()
var used := {}
var rng := RandomNumberGenerator.new()
var bends := FastNoiseLite.new()
var trees: Array[Vector2] = []
var planted: Array[Vector3] = [] # x, z, taille
var keep_clear: Array[Vector3] = [] # x, z, rayon
var bus_line: Array[Vector2] = []
## Les maisons de Scarabourg.
var homes: Array[Vector2] = []


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	world = load("res://scenes/world.tscn").instantiate()
	world.preview = true
	root.add_child(world)
	await world.built
	var town: GDScript = load("res://scripts/scarab_town.gd")
	homes.assign(town.HOUSES.map(func(one: Array) -> Vector2: return one[1]) + [town.SHACK, town.FORGE])
	rng.seed = 2026
	bends.seed = 7
	bends.frequency = 0.045
	for t: Node3D in world.get_node("Trees").get_children():
		trees.append(flat(t.global_position))
	_survey()
	_measure_shore()
	_trace_all()
	_list_clearings()
	_plant()
	_save()
	world.queue_free()
	await process_frame
	quit()


static func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func height(x: int, z: int) -> float:
	if absi(x) > HALF or absi(z) > HALF:
		return -99.0
	return heights[(z + HALF) * SIDE + x + HALF]


# --- Chemins -----------------------------------------------------------------

func _survey() -> void:
	heights.resize(SIDE * SIDE)
	for z in SIDE:
		for x in SIDE:
			heights[z * SIDE + x] = Pays.height(x - HALF, z - HALF)
	grid.region = Rect2i(-HALF, -HALF, SIDE, SIDE)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for z in range(-HALF, HALF + 1):
		for x in range(-HALF, HALF + 1):
			var low: float = world.water_level(x, z) + 0.2
			var id := Vector2i(x, z)
			var here := height(x, z)
			var climb := 0.0
			var shore := false
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				climb = maxf(climb, absf(height(x + d.x, z + d.y) - here))
				shore = shore or height(x + d.x * 3, z + d.y * 3) < low
			if here < low or climb > 0.9 or world.water_level(x, z) == world.WATER_LEVEL and Pays.zone(x, z) in [Pays.MER, Pays.RUCHE, Pays.DESERT, Pays.MINE]:
				grid.set_point_solid(id)
				continue
			var cost := 3.0 + climb * 14.0 + (6.0 if shore else 0.0)
			# Un peu de relief invisible dans les coûts : les sentiers serpentent au lieu d'aller tout droit.
			cost += 3.2 * absf(bends.get_noise_2d(x, z)) * 2.0
			grid.set_point_weight_scale(id, cost)
	# On n'entre au volcan et dans la Ruche que par leurs portes : une muraille se dresse partout ailleurs.
	var wall: GDScript = load("res://scripts/muraille.gd")
	for z in range(-HALF, HALF + 1):
		for x in range(-HALF, HALF + 1):
			if Pays.rampart(Vector2(x, z)) and not Pays.WALLED.any(func(zone: int) -> bool: return wall._gateway(Vector2(x, z), zone)):
				grid.set_point_solid(Vector2i(x, z))
	# Et l'on ne frôle pas les piliers de ses arches.
	for i in Pays.GATES.size():
		if int(Pays.GATES[i].z) - 1 != Pays.VOLCAN:
			continue
		var gate := Vector2(Pays.GATES[i].x, Pays.GATES[i].y)
		var side := (gate - Pays.BEFORE[i]).normalized().orthogonal() * 3.6
		_repel(gate + side, 1.6, 4.0)
		_repel(gate - side, 1.6, 4.0)
	for t in trees:
		_repel(t, 1.7, 3.2)
	# Boutique et casino : on arrive par la porte, jamais à travers les murs.
	_block(Rect2(-33, -20.5, 10, 9))
	var casino := flat(world.casino.global_position)
	_block(Rect2(casino.x - 6, casino.y - 6, 12, 6.5))
	# À Scarabourg, on contourne le brasier et les maisons.
	_repel(Volcano.TOWN_PLAZA, 2.2, 3.6)
	for home: Vector2 in homes:
		_repel(home, 3.4, 5.0)
	for spot: Node3D in world.get_node("Decor").get_children():
		_repel(flat(spot.global_position), 1.9, 3.0)


func _repel(at: Vector2, solid: float, wide: float) -> void:
	for z in range(int(at.y - wide), int(at.y + wide) + 2):
		for x in range(int(at.x - wide), int(at.x + wide) + 2):
			var id := Vector2i(x, z)
			if not grid.is_in_boundsv(id):
				continue
			var d := at.distance_to(Vector2(id))
			if d < solid:
				grid.set_point_solid(id)
			elif d < wide:
				grid.set_point_weight_scale(id, grid.get_point_weight_scale(id) + 7.0)


func _block(area: Rect2) -> void:
	for z in range(int(area.position.y), int(area.end.y) + 1):
		for x in range(int(area.position.x), int(area.end.x) + 1):
			grid.set_point_solid(Vector2i(x, z))


func _open_cell(at: Vector2) -> Vector2i:
	var best := Vector2i(at.round())
	var best_d := INF
	for z in range(-7, 8):
		for x in range(-7, 8):
			var id := Vector2i(at.round()) + Vector2i(x, z)
			if grid.is_in_boundsv(id) and not grid.is_point_solid(id) and at.distance_to(Vector2(id)) < best_d:
				best = id
				best_d = at.distance_to(Vector2(id))
	return best


func _trace_all() -> void:
	wear.resize(FINE * FINE)
	var shop := Vector2(world.SHOP_POS.x, world.SHOP_POS.z + 5.6)
	var casino := flat(world.casino.global_position) + Vector2(0, 2.2)
	var stops := {}
	for stop: Node3D in world.bus_stops:
		stops[stop.id] = flat(stop.global_position) + Vector2(0, 1.6)
	# Le carrefour du sud, d'où partent la montée et le chemin de la grotte.
	var fork := flat(world._nearest_land(Vector3(20, 0, 100))) + Vector2(0, 1.6)
	# Grands chemins entre les lieux du village.
	# Celui du sud-ouest en premier : sinon il ferait le détour par les chemins déjà tracés.
	_trace(PRAIRIE, fork, true)
	_trace(shop, stops.boutique, true)
	_trace(shop, casino, true)
	_trace(casino, stops.boutique, true)
	_trace(stops.boutique, EAST, true)
	_trace(stops.boutique, fork, true)
	_trace(shop, WEST, true)
	_trace(shop, PRAIRIE, true)
	_trace(WEST, PRAIRIE, true)
	# La montée du volcan.
	_trace(fork, Volcano.TOWN_PLAZA, true)
	# Le tour par le pont : montée du nord, puis d'une berge à l'autre.
	_trace(EAST, Bridge.NORTH, true)
	_trace(Bridge.SOUTH, Volcano.TOWN_PLAZA, true)
	# Les deux bouts du gué, puis le chemin de la grotte.
	_trace(Volcano.TOWN_PLAZA, Volcano.FORD_FROM, true)
	for i in Volcano.ASCENT.size() - 1:
		for k in 8:
			var p := Volcano.ASCENT[i].lerp(Volcano.ASCENT[i + 1], k / 8.0)
			_stamp(Vector2(p.x, p.z), 2.6, 0.95)
	_stamp(Vector2(Volcano.ASCENT[-1].x, Volcano.ASCENT[-1].z), 3.4, 0.95)
	_stamp(Volcano.QUAY, 3.4, 0.95)
	_trace(fork, Volcano.CAVE_DOOR, true)
	# Le pays du volcan : le seuil de chaque maison du village, le tour des deux lacs du nord, la descente vers la Banquise,
	# et la rive du sud jusqu'au grand arbre.
	for home: Vector2 in homes:
		_trace(Volcano.TOWN_PLAZA, home.move_toward(Volcano.TOWN_PLAZA, 5.0), false)
	_trace(Volcano.TOWN_PLAZA, Vector2(63.5, 105), true)
	_trace(Vector2(63.5, 105), Volcano.CAVE_DOOR, true)
	var field := Vector2(96, -27)
	var bath := Vector2(141, 42)
	var gap := Vector2(157, 4)
	var teapot := Vector2(133, -73.5)
	_trace(Bridge.NORTH, Vector2(89, 6), true)
	_trace(Vector2(89, 6), field, true)
	_trace(Bridge.NORTH, bath, true)
	_trace(bath, gap, true)
	_trace(gap, Vector2(150, -30), true)
	_trace(field, Vector2(150, -30), true)
	_trace(field, Vector2(97, -56), true)
	_trace(Vector2(97, -56), teapot, true)
	_trace(teapot, Vector2(157, -50), true)
	_trace(Vector2(157, -50), Vector2(150, -30), true)
	# De la porte du volcan à celle de la Banquise, par dehors.
	_trace(Pays.BEFORE[2], Volcano.COLD_RAMP[0], true)
	# BEFORE[3] est déjà dans la muraille du volcan : on s'arrête à quatre pas de l'arche de glace.
	var ice := Vector2(Pays.GATES[3].x, Pays.GATES[3].y)
	ice += (Pays.BEFORE[3] - ice).normalized() * 4.0
	_trace(Pays.BEFORE[2], ice, true)
	_trace(ice, stops.glacier, true)
	# Trop raide pour la recherche de chemin, qui en ferait le tour.
	for i in Volcano.COLD_RAMP.size() - 1:
		for k in 10:
			_stamp(Volcano.COLD_RAMP[i].lerp(Volcano.COLD_RAMP[i + 1], k / 10.0), 3.4, 0.9)
	_trace(Volcano.COLD_RAMP[-1], field, true)
	_trace(Volcano.CAVE_DOOR, Volcano.NEST + Vector2(0, -4), true)
	# Ceux des nouvelles zones sont dessinés à la main (Pays.ROADS), avec leurs arches.
	for road: Array in Pays.ROADS:
		var line := Pays.soften(road[1])
		for i in line.size() - 1:
			for k in 3:
				_stamp(line[i].lerp(line[i + 1], k / 3.0), 3.3 + 0.7 * bends.get_noise_2dv(line[i] * 5.0), 0.92)
		# Le village s'y raccorde.
	_trace(WEST, Pays.ROADS[0][1][0], true)
	_trace(PRAIRIE, Pays.ROADS[6][1][0], true)
	_trace(fork, Pays.ROADS[12][1][0], true)
	for ramp: PackedVector2Array in [Volcano.FROST_RAMP, Volcano.DEEP_RAMP]:
		for i in ramp.size() - 1:
			for k in 10:
				_stamp(ramp[i].lerp(ramp[i + 1], k / 10.0), 3.4, 0.9)
	_trace(Volcano.FROST_RAMP[-1], Vector2(157, -50), true)
	_trace(Volcano.DEEP_RAMP[-1], Volcano.NEST + Vector2(0, 4), true)
	# Vers le nord, la Banquise et son lac.
	_trace(stops.boutique, stops.glacier, true)
	# Sentiers vers les berges, les tables et les feux de camp.
	var ends: Array[Vector2] = []
	for bank in world.banks:
		ends.append(flat(bank.global_position))
	var decor: GDScript = load("res://scripts/decor.gd")
	for p: Vector3 in decor.TABLES:
		ends.append(flat(world._nearest_land(p)))
	for f in world.get_node("Decor").get_children():
		if f is Campfire:
			ends.append(flat(f.global_position))
	ends.sort_custom(func(a, b): return a.distance_to(shop) < b.distance_to(shop))
	for e in ends:
		_trace(_closest_used(e), e, false)
	# Sol piétiné devant les lieux où l'on s'arrête.
	_stamp(shop, 3.0, 1.0)
	_stamp(casino, 3.0, 1.0)
	for s: Vector2 in stops.values():
		_stamp(s, 2.6, 1.0)
	for bank in world.banks:
		_stamp(flat(bank.global_position), 1.7, 0.85)
	for p: Vector2 in [Bridge.SOUTH, Bridge.NORTH, Volcano.FORD_FROM]:
		_stamp(p, 1.9, 0.85)
	_stamp(Volcano.CAVE_DOOR, 3.0, 1.0)
	_stamp(Volcano.BEETLE, 2.4, 0.9)


func _closest_used(at: Vector2) -> Vector2:
	var best := at
	var best_d := INF
	for id: Vector2i in used:
		var d := at.distance_squared_to(Vector2(id))
		if d < best_d:
			best = Vector2(id)
			best_d = d
	return best


func _trace(a: Vector2, b: Vector2, main: bool) -> void:
	var cells := grid.get_id_path(_open_cell(a), _open_cell(b))
	if cells.is_empty():
		print("Pas de passage à sec entre ", a, " et ", b)
		return
	for id in cells:
		if not used.has(id):
			used[id] = true
			grid.set_point_weight_scale(id, 1.0)
	var line := PackedVector2Array()
	for id in cells:
		line.append(Vector2(id))
	# Moyenne glissante : efface l'escalier de la grille.
	for turn in 4:
		var soft := line.duplicate()
		for i in range(1, line.size() - 1):
			soft[i] = (line[i - 1] + line[i] * 2.0 + line[i + 1]) / 4.0
		line = soft
	var walked := 0.0
	for i in line.size() - 1:
		for k in 3:
			var p := line[i].lerp(line[i + 1], k / 3.0)
			var wobble := bends.get_noise_2d(p.x * 5.0 + 900.0, p.y * 5.0)
			if main:
				_stamp(p, 3.5 + 0.7 * wobble, 0.9 + 0.35 * wobble)
			else:
				_stamp(p, 2.9 + 0.7 * wobble, 0.74 + 0.5 * wobble)
		walked += line[i].distance_to(line[i + 1])
	print("%s de %d m" % ["Chemin" if main else "Sentier", walked])


func _stamp(at: Vector2, radius: float, strength: float) -> void:
	var c := (at + Vector2.ONE * HALF) * 2.0
	var reach := int(radius * 2.0) + 1
	for z in range(maxi(0, int(c.y) - reach), mini(FINE, int(c.y) + reach + 2)):
		for x in range(maxi(0, int(c.x) - reach), mini(FINE, int(c.x) + reach + 2)):
			# Le centre du pixel (x, z) est à x + 0,5 dans l'image, donc à (x + 0,5) / 2 - HALF - 0,5 m.
			var d := Vector2(x - 0.5, z - 0.5).distance_to(c) / 2.0
			var amount := strength * (1.0 - smoothstep(radius * 0.15, radius, d))
			var i := z * FINE + x
			wear[i] = maxf(wear[i], clampf(amount, 0.0, 1.0))


func worn(p: Vector2, around := 0.0) -> float:
	var most := 0.0
	for i in (9 if around > 0.0 else 1):
		var q := p + (Vector2.from_angle(i * TAU / 8.0) * around if i < 8 and around > 0.0 else Vector2.ZERO)
		var x := int((q.x + HALF + 0.5) * 2.0)
		var z := int((q.y + HALF + 0.5) * 2.0)
		if x >= 0 and z >= 0 and x < FINE and z < FINE:
			most = maxf(most, wear[z * FINE + x])
	return most


## Distance au sable ou à l'eau, plafonnée à 8 m.
func _shore_distance(x: float, z: float) -> float:
	var cx := roundi(x)
	var cz := roundi(z)
	if absi(cx) > HALF or absi(cz) > HALF:
		return 8.0
	return minf(8.0, shore[(cz + HALF) * SIDE + cx + HALF])


## Propagation en deux passes sur la grille d'un mètre.
func _measure_shore() -> void:
	shore.resize(SIDE * SIDE)
	for i in shore.size():
		shore[i] = 0.0 if heights[i] < world.water_level(i % SIDE - HALF, i / SIDE - HALF) + 0.25 else 99.0
	for back in 2:
		for n in SIDE * SIDE:
			var i := SIDE * SIDE - 1 - n if back else n
			var x := i % SIDE
			var z := i / SIDE
			var way := 1 if back else -1
			for d: Vector2i in [Vector2i(way, 0), Vector2i(0, way), Vector2i(way, way), Vector2i(-way, way)]:
				var a := x + d.x
				var b := z + d.y
				if a >= 0 and b >= 0 and a < SIDE and b < SIDE:
					shore[i] = minf(shore[i], shore[b * SIDE + a] + (1.41 if d.x and d.y else 1.0))


# --- Sapins ------------------------------------------------------------------

func _list_clearings() -> void:
	# Place du village : la caméra de l'écran titre tourne autour, à 17 m.
	keep_clear.append(Vector3(-24, -6, 22.0))
	keep_clear.append(Vector3(world.casino.global_position.x, world.casino.global_position.z, 11.0))
	for stop: Node3D in world.bus_stops:
		var p := flat(stop.global_position)
		keep_clear.append(Vector3(p.x, p.y, 7.0))
		# Le bus arrive par la gauche, sa caméra est au sud.
		keep_clear.append(Vector3(p.x + 1.5, p.y + 9.0, 6.0))
		keep_clear.append(Vector3(p.x - 8.0, p.y + 1.5, 4.0))
	for marker in world.banks:
		var bank := flat(marker.global_position)
		keep_clear.append(Vector3(bank.x, bank.y, 5.5))
		keep_clear.append(Vector3(bank.x, bank.y + 5.0, 3.5))
	for d: Node3D in world.get_node("Decor").get_children():
		keep_clear.append(Vector3(d.global_position.x, d.global_position.z, 6.0))
	for c: Node3D in world.get_node("Curios").get_children():
		keep_clear.append(Vector3(c.global_position.x, c.global_position.z, 4.5))
	# Trajet du bus dans la scène de fin.
	var ending = load("res://scripts/ending.gd").new()
	ending.world = world
	ending._pick_route()
	bus_line = [flat(ending.start), flat(ending.crash_tree.global_position)]
	ending.free()


func _fits(p: Vector2, gap: float) -> bool:
	if maxf(absf(p.x), absf(p.y)) > 156.0 or worn(p, 1.0) > 0.12 or Pays.rampart(p, 2.4):
		return false
	for c in keep_clear:
		if p.distance_to(Vector2(c.x, c.y)) < c.z:
			return false
	if p.distance_to(Geometry2D.get_closest_point_to_segment(p, bus_line[0], bus_line[1])) < 5.5:
		return false
	for t in trees:
		if p.distance_to(t) < gap:
			return false
	var low := INF
	var high := -INF
	for i in 9:
		var q := p + (Vector2.from_angle(i * TAU / 8.0) * 1.5 if i < 8 else Vector2.ZERO)
		var h: Variant = world.ground_height(q.x, q.y)
		if h == null:
			return false
		low = minf(low, h)
		high = maxf(high, h)
	# Rien ne pousse sur le plateau du volcan.
	return low > world.WATER_LEVEL + 0.2 and high < 8.0 and Volcano.shape(p.x, p.y, 0.0).x < 0.05 and high - low < 0.8


func _add(p: Vector2, size: float) -> void:
	trees.append(p)
	planted.append(Vector3(p.x, p.y, size))


func _plant() -> void:
	var centers: Array[Vector2] = []
	for tries in 6000:
		if centers.size() >= GROVES:
			break
		var c := Vector2(rng.randf_range(-150, 150), rng.randf_range(-150, 150))
		if centers.any(func(o): return o.distance_to(c) < 34.0) or not _fits(c, 3.0):
			continue
		# Les premiers se voient depuis un chemin, les autres remplissent les prairies.
		if centers.size() < 11 and maxf(worn(c, 8.0), worn(c, 11.0)) < 0.3:
			continue
		# Essai sur papier : le bosquet n'est gardé que s'il tient au moins quatre arbres.
		var group: Array[Vector2] = [c]
		var wanted := rng.randi_range(5, 8)
		for i in 60:
			if group.size() >= wanted:
				break
			var from: Vector2 = group[rng.randi_range(0, group.size() - 1)]
			var p := from + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.7, 3.5)
			if p.distance_to(c) < 5.6 and _fits(p, 2.7) and not group.any(func(o): return o.distance_to(p) < 2.7):
				group.append(p)
		if group.size() < 4:
			continue
		centers.append(c)
		# Les plus grands au milieu, les jeunes au bord.
		for p in group:
			_add(p, snappedf(lerpf(1.14, 0.7, p.distance_to(c) / 5.6) + rng.randf_range(-0.05, 0.05), 0.01))
	var grove_trees := planted.size()
	# Sapins isolés le long des chemins.
	for tries in 8000:
		if planted.size() - grove_trees >= LONERS:
			break
		var p := Vector2(rng.randf_range(-155, 155), rng.randf_range(-155, 155))
		if worn(p, 4.5) > 0.3 and _fits(p, 7.0):
			_add(p, snappedf(rng.randf_range(0.8, 1.1), 0.01))
	print("%d bosquets (%d sapins) et %d sapins isolés" % [centers.size(), grove_trees, planted.size() - grove_trees])
	print("Centres : ", centers)


func _save() -> void:
	var img := Image.create(FINE, FINE, false, Image.FORMAT_RGB8)
	for z in FINE:
		for x in FINE:
			var v := wear[z * FINE + x]
			img.set_pixel(x, z, Color(v, _shore_distance((x - 0.5) / 2.0 - HALF, (z - 0.5) / 2.0 - HALF) / 8.0, 0.0))
	img.save_png("res://assets/textures/terrain/paths.png")
	if "chemins" in OS.get_cmdline_user_args():
		return
	var out := FileAccess.open("res://assets/data/groves.csv", FileAccess.WRITE)
	out.store_line("x;z;size")
	for t in planted:
		out.store_line("%.2f;%.2f;%.2f" % [t.x, t.y, t.z])
