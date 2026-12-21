extends SceneTree
## Trace les chemins du village et plante les bosquets, puis enregistre :
## - assets/textures/terrain/paths.png : plan de pose des tuiles de chemin, un pixel par tuile de 2,5 m.
##   Rouge = (numéro de tuile + 1) x 4 + quarts de tour, 0 sans chemin ; vert = coin de tuile en terre ;
##   bleu = distance à la rive (8 m et plus = 255), pour que l'herbe s'efface aussi vers le sable ;
## - assets/data/groves.csv : sapins ajoutés à ceux de l'équipe (trees.csv).
## À relancer si le terrain, les arrêts, la boutique ou les points de pêche bougent, puis réimporter :
## godot --headless --path godot --script res://tools/bake_paths.gd
##
## Les chemins cherchent le trajet le plus facile (plat, sec, loin des troncs) et réutilisent
## ceux déjà tracés. Ils suivent une grille et ses diagonales, avec peu de virages : une poignée de
## tuiles tournées (assets/textures/terrain/path_tiles.png) suffit à les dessiner. Aucun ne mène aux clins d'œil : ils restent cachés.

const HALF := 170          # la carte va de -170 à +170 m
const SIDE := HALF * 2 + 1 # une case de recherche par mètre
const LOW := Trails.CELLS / 2 # la case (0, 0) du monde est au milieu du plan
const TURN := 9            # prix d'un virage d'un huitième de tour, en plus du terrain
## Coins en terre de chaque tuile, dans le sens horaire depuis le haut gauche (voir tuiles.py).
const SHAPES := [[1, 1, 0, 0], [1, 0, 0, 0], [1, 1, 0, 1], [1, 0, 1, 0]]
const STEPS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]
## Variantes de chaque forme : première tuile et nombre de tuiles.
const VARIANTS := [[0, 5], [5, 4], [9, 4], [13, 1]]
## Tuiles pleines, les plus simples revenant plus souvent.
const FULL := [14, 15, 16, 17, 18, 19, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23]
const GROVES := 17
const LONERS := 26

var world: Node3D
var heights := PackedFloat32Array()
## Prix de passage de chaque noeud de la grille (0 = infranchissable).
var price := PackedInt32Array()
var used := {}
var rng := RandomNumberGenerator.new()
var bends := FastNoiseLite.new()
var trees: Array[Vector2] = []
var planted: Array[Vector3] = [] # x, z, taille
var keep_clear: Array[Vector3] = [] # x, z, rayon
var bus_line: Array[Vector2] = []


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	world = load("res://scenes/world.tscn").instantiate()
	world.preview = true
	root.add_child(world)
	await world.built
	rng.seed = 2026
	bends.seed = 7
	bends.frequency = 0.045
	for t: Node3D in world.get_node("Trees").get_children():
		trees.append(flat(t.global_position))
	_survey()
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
			var h: Variant = world.ground_height(x - HALF, z - HALF)
			heights[z * SIDE + x] = -99.0 if h == null else h
	price.resize(Trails.CELLS * Trails.CELLS)
	var low: float = world.WATER_LEVEL + 0.2
	for j in Trails.CELLS:
		for i in Trails.CELLS:
			var at := spot_of(Vector2i(i, j))
			var x := roundi(at.x)
			var z := roundi(at.y)
			if maxi(absi(x), absi(z)) > 162:
				continue
			var top := -INF
			var bottom := INF
			var climb := 0.0
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var h := height(x + dx, z + dz)
					top = maxf(top, h)
					bottom = minf(bottom, h)
					climb = maxf(climb, absf(h - height(x, z)))
			if bottom < low or climb > 1.4:
				continue
			var shore := false
			for d in STEPS:
				shore = shore or height(x + d.x * 3, z + d.y * 3) < low
			var cost := 12.0 + climb * 40.0 + (14.0 if shore else 0.0)
			# Un relief invisible dans les prix évite que tous les chemins filent droit.
			cost += 80.0 * absf(bends.get_noise_2d(x, z))
			price[j * Trails.CELLS + i] = int(cost)
	for t in trees:
		_forbid(t, 1.9)
	# Boutique et casino : on arrive par la porte, jamais à travers les murs.
	_block(Rect2(-33.5, -15.5, 11, 10))
	var casino := flat(world.casino.global_position)
	_block(Rect2(casino.x - 6.5, casino.y - 6.5, 13, 7))
	for spot: Node3D in world.get_node("Decor").get_children():
		_forbid(flat(spot.global_position), 1.8)
	for spot in world.spots:
		_forbid(flat(spot.signpost.global_position), 0.9)


## Position dans le monde d'un noeud de la grille (coin de tuile).
static func spot_of(id: Vector2i) -> Vector2:
	return Vector2(id - Vector2i.ONE * LOW) * Trails.TILE


func _index(id: Vector2i) -> int:
	return id.y * Trails.CELLS + id.x


func _free(id: Vector2i) -> bool:
	return id.x > 0 and id.y > 0 and id.x < Trails.CELLS - 1 and id.y < Trails.CELLS - 1 and price[_index(id)] > 0


func _forbid(at: Vector2, radius: float) -> void:
	for j in Trails.CELLS:
		for i in Trails.CELLS:
			if spot_of(Vector2i(i, j)).distance_to(at) < radius:
				price[j * Trails.CELLS + i] = 0


func _block(area: Rect2) -> void:
	for j in Trails.CELLS:
		for i in Trails.CELLS:
			if area.has_point(spot_of(Vector2i(i, j))):
				price[j * Trails.CELLS + i] = 0


func _open_cell(at: Vector2) -> Vector2i:
	var best := Vector2i.ZERO
	var best_d := INF
	for j in Trails.CELLS:
		for i in Trails.CELLS:
			var id := Vector2i(i, j)
			if _free(id) and spot_of(id).distance_to(at) < best_d:
				best = id
				best_d = spot_of(id).distance_to(at)
	return best


func _trace_all() -> void:
	var shop := Vector2(world.SHOP_POS.x, world.SHOP_POS.z + 5.6)
	var casino := flat(world.casino.global_position) + Vector2(0, 2.2)
	var stops: Array[Vector2] = []
	for stop: Node3D in world.bus_stops:
		stops.append(flat(stop.global_position) + Vector2(0, 1.6))
	# Grands chemins entre les lieux du village, larges de deux noeuds.
	# Celui du sud-ouest en premier : sinon il ferait le détour par les chemins déjà tracés.
	_trace(stops[4], stops[1], 2)
	_trace(shop, stops[0], 2)
	_trace(shop, casino, 2)
	_trace(stops[0], stops[2], 2)
	_trace(stops[0], stops[1], 2)
	_trace(shop, stops[3], 2)
	_trace(shop, stops[4], 2)
	# Sentiers vers les berges, les tables et les feux de camp.
	var ends: Array[Vector2] = []
	for spot in world.spots:
		ends.append(flat(spot.bank))
	var decor: GDScript = load("res://scripts/decor.gd")
	for p: Vector3 in decor.TABLES:
		ends.append(flat(world._nearest_land(p)))
	for f in world.get_node("Decor").get_children():
		if f is Campfire:
			ends.append(flat(f.global_position))
	ends.sort_custom(func(a, b): return a.distance_to(shop) < b.distance_to(shop))
	for e in ends:
		_trace(e, Vector2.INF, 1)


## Trajet le moins cher de a vers b (ou vers le chemin le plus proche si b est infini),
## en payant chaque virage. Files par prix entier : rapide et toujours identique.
func _trace(a: Vector2, b: Vector2, width: int) -> void:
	var start := _open_cell(a)
	var goal := _open_cell(b) if b != Vector2.INF else Vector2i(-1, -1)
	if start == goal or (b == Vector2.INF and used.has(start)):
		return
	var best := {}
	var from := {}
	var queue: Array[Array] = [[]]
	for d in STEPS.size():
		queue[0].append(Vector3i(start.x, start.y, d))
		best[Vector3i(start.x, start.y, d)] = 0
	var last := Vector3i(-1, -1, -1)
	var cost := 0
	while cost < queue.size() and last.x < 0:
		for state: Vector3i in queue[cost]:
			if best[state] != cost:
				continue
			var id := Vector2i(state.x, state.y)
			if id == goal or (b == Vector2.INF and used.has(id)):
				last = state
				break
			for d in STEPS.size():
				var bend: int = absi(posmod(d - state.z + 4, 8) - 4)
				var next := id + STEPS[d]
				if bend > 2 or not _free(next):
					continue
				var slanted := d % 2 == 1
				# En diagonale, on passe aussi par la case voisine, sinon la terre se couperait.
				if slanted and not _free(id + Vector2i(STEPS[d].x, 0)):
					continue
				var step: int = 3 if used.has(next) else price[_index(next)]
				var total: int = cost + (step * 7 / 5 if slanted else step) + bend * bend * TURN
				var to := Vector3i(next.x, next.y, d)
				if total < best.get(to, 1 << 30):
					best[to] = total
					from[to] = state
					while queue.size() <= total:
						queue.append([])
					queue[total].append(to)
		queue[cost] = []
		cost += 1
	if last.x < 0:
		print("Pas de passage à sec depuis ", a)
		return
	var count := 1
	var at := last
	while true:
		_paint(Vector2i(at.x, at.y), width)
		if not from.has(at):
			break
		var before: Vector3i = from[at]
		if at.z % 2 == 1 and width == 1:
			_paint(Vector2i(at.x, before.y), width)
		at = before
		count += 1
	print("%s de %d m" % ["Chemin" if width > 1 else "Sentier", count * Trails.TILE])


func _paint(id: Vector2i, width: int) -> void:
	for dz in width:
		for dx in width:
			var n := id + Vector2i(dx, dz)
			if _free(n):
				used[n] = true


func worn(p: Vector2, around := 0.0) -> float:
	var most := 0.0
	for i in (9 if around > 0.0 else 1):
		var q := p + (Vector2.from_angle(i * TAU / 8.0) * around if i < 8 and around > 0.0 else Vector2.ZERO)
		var g := q / Trails.TILE + Vector2.ONE * LOW
		var c := Vector2i(g.floor())
		var f := g - g.floor()
		var top := lerpf(float(used.has(c)), float(used.has(c + Vector2i(1, 0))), f.x)
		var bottom := lerpf(float(used.has(c + Vector2i(0, 1))), float(used.has(c + Vector2i.ONE)), f.x)
		most = maxf(most, lerpf(top, bottom, f.y))
	return most


## Tuile et rotation pour la case dont id est le coin haut gauche.
func _tile_code(id: Vector2i) -> int:
	var corners := [int(used.has(id)), int(used.has(id + Vector2i(1, 0))), int(used.has(id + Vector2i.ONE)), int(used.has(id + Vector2i(0, 1)))]
	var full := corners.count(1)
	if full == 0:
		return 0
	# Variante tirée au sort, mais toujours la même pour une case donnée.
	var draw := posmod(hash(id), 9973)
	if full == 4:
		return (FULL[draw % FULL.size()] + 1) * 4 + draw / 16 % 4
	for shape in SHAPES.size():
		for turn in 4:
			var same := true
			for c in 4:
				same = same and SHAPES[shape][posmod(c - turn, 4)] == corners[c]
			if same:
				var kind: int = VARIANTS[shape][0] + draw % int(VARIANTS[shape][1])
				return (kind + 1) * 4 + turn
	return 0


func _shore_distance(at: Vector2) -> float:
	var near := 8.0
	for dz in range(-8, 9):
		for dx in range(-8, 9):
			var d := Vector2(dx, dz).length()
			var h := height(roundi(at.x) + dx, roundi(at.y) + dz)
			if d < near and h > -90.0 and h < world.WATER_LEVEL + 0.25:
				near = d
	return near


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
	for spot in world.spots:
		var bank := flat(spot.bank)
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
	if maxf(absf(p.x), absf(p.y)) > 156.0 or worn(p, 1.7) > 0.04:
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
	return low > world.WATER_LEVEL + 0.2 and high < 9.0 and high - low < 0.8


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
	var img := Image.create(Trails.CELLS, Trails.CELLS, false, Image.FORMAT_RGB8)
	for j in Trails.CELLS:
		for i in Trails.CELLS:
			var id := Vector2i(i, j)
			img.set_pixel(i, j, Color8(_tile_code(id), 255 if used.has(id) else 0, int(_shore_distance(spot_of(id)) / 8.0 * 255.0)))
	img.save_png("res://assets/textures/terrain/paths.png")
	var out := FileAccess.open("res://assets/data/groves.csv", FileAccess.WRITE)
	out.store_line("x;z;size")
	for t in planted:
		out.store_line("%.2f;%.2f;%.2f" % [t.x, t.y, t.z])
