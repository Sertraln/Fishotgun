extends SceneTree
## Trace les barrières et enregistre assets/data/fences.csv (un poteau par ligne).
## À relancer si le terrain, les chemins, les arbres ou les bâtiments bougent :
## xvfb-run godot --path godot --rendering-driver opengl3 --script res://tools/bake_fences.gd
## (avec un affichage : sans lui, Godot ne rend pas la place des buissons, dont dépendent les tables).
##
## Le tour suit la forme du terrain : la rive de la mer et des rivières, le pied des collines, et une
## courbe douce là où la plaine continue. Il s'ouvre aux chemins, aux berges de pêche et aux arrêts.

const HALF := 185          # moitié de la zone étudiée, une case par mètre
const SIDE := HALF * 2 + 1
const LIMIT := 164.0       # au-delà, la plaine continue mais plus la carte du carnet
const ROUND := 75.0        # arrondi des coins de cette limite
const STRAIT := 6          # les bras d'eau plus étroits que le double ne sont pas suivis
const SETBACK := 3         # recul par rapport à l'eau et aux pentes
const STEP := 2.5
const OFFSETS := 10        # écarts possibles de chaque côté du tracé, tous les 35 cm
const SHORTEST := 5        # en panneaux : pas de petit bout de barrière isolé

## Un point de chaque terre à entourer : la place du village et la bande de l'est, derrière la rivière.
const LANDS := [Vector2(-28, -2), Vector2(108, -60)]

## Clôtures du village, dessinées à la main (x, z).
const YARDS := [
	# Derrière la boutique, autour des toilettes.
	[Vector2(-37.0, -8.0), Vector2(-37.6, -21.6), Vector2(-28.0, -22.6), Vector2(-22.6, -20.4)],
	# Côté est et arrière du casino.
	[Vector2(-18.5, -31.8), Vector2(-3.2, -32.4), Vector2(-3.0, -22.5)],
	# Rive de l'étang, près de la table de pique-nique.
	[Vector2(-41.5, -7.0), Vector2(-42.6, -1.0), Vector2(-42.8, 5.0), Vector2(-45.6, 10.5)],
]
const PANELS := {"droite": 46, "voutee": 22, "reparee": 11, "cassee": 11, "tombee": 10}

var world: Node3D
var rng := RandomNumberGenerator.new()
var bends := FastNoiseLite.new()
var clear: Array[Vector3] = [] # x, z, rayon à laisser libre
var bus_line: Array[Vector2] = []
var lines: Array[String] = []
var runs := 0
var panels := 0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	world = load("res://scenes/world.tscn").instantiate()
	world.preview = true
	root.add_child(world)
	await world.built
	rng.seed = 1984
	bends.seed = 11
	bends.frequency = 0.022
	_list_clearings()
	lines.append("run;x;z;post;panel;flip")
	for shape in _outlines():
		_lay(_spread(shape), true)
	for yard: Array in YARDS:
		var points := PackedVector2Array(yard)
		var posts: Array[Vector2] = []
		for i in points.size() - 1:
			# Chaque côté a un nombre entier de panneaux : les angles tombent sur un poteau.
			var count := maxi(1, roundi(points[i].distance_to(points[i + 1]) / STEP))
			for k in count:
				posts.append(points[i].lerp(points[i + 1], float(k) / count))
		posts.append(points[-1])
		_lay(posts, false)
	var f := FileAccess.open("res://assets/data/fences.csv", FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	print("%d rangées, %d panneaux" % [runs, panels])
	quit()


static func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


# --- Tour du village -----------------------------------------------------------

func _outlines() -> Array[PackedVector2Array]:
	var low: float = world.WATER_LEVEL + 0.3
	var heights := PackedFloat32Array()
	heights.resize(SIDE * SIDE)
	for z in SIDE:
		for x in SIDE:
			var h: Variant = world.ground_height(x - HALF, z - HALF)
			heights[z * SIDE + x] = -99.0 if h == null else h
	var plain := BitMap.new()
	plain.create(Vector2i(SIDE, SIDE))
	for z in range(1, SIDE - 1):
		for x in range(1, SIDE - 1):
			var i := z * SIDE + x
			var h := heights[i]
			var climb := maxf(absf(heights[i + 1] - heights[i - 1]), absf(heights[i + SIDE] - heights[i - SIDE])) * 0.5
			var p := Vector2(x - HALF, z - HALF)
			var q := p.abs() - Vector2.ONE * (LIMIT - ROUND)
			var beyond := q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - ROUND
			beyond += 7.0 * bends.get_noise_2dv(p)
			plain.set_bit(x, z, h > low and h < 3.0 and climb < 0.6 and beyond < 0.0)
	var area := Rect2i(0, 0, SIDE, SIDE)
	plain.grow_mask(STRAIT, area)
	plain.grow_mask(-STRAIT - SETBACK, area)
	var made: Array[PackedVector2Array] = []
	for shape in plain.opaque_to_polygons(area, 0.6):
		for i in shape.size():
			shape[i] -= Vector2.ONE * HALF
		if LANDS.any(func(p): return Geometry2D.is_point_in_polygon(p, shape)):
			made.append(shape)
	return made


## Contour adouci, puis un point tous les STEP mètres.
func _spread(shape: PackedVector2Array) -> Array[Vector2]:
	var fine := _resample(shape, 1.0)
	for turn in 14:
		var soft := fine.duplicate()
		for i in fine.size():
			soft[i] = (fine[i - 1] + fine[i] * 2.0 + fine[(i + 1) % fine.size()]) / 4.0
		fine = soft
	return _resample(PackedVector2Array(fine), STEP)


func _resample(shape: PackedVector2Array, step: float) -> Array[Vector2]:
	var loop := shape.duplicate()
	loop.append(loop[0])
	var length := 0.0
	for i in loop.size() - 1:
		length += loop[i].distance_to(loop[i + 1])
	var pace := length / roundf(length / step)
	var made: Array[Vector2] = []
	var due := 0.0
	var walked := 0.0
	for i in loop.size() - 1:
		var side := loop[i].distance_to(loop[i + 1])
		while due < walked + side - 0.001:
			made.append(loop[i].lerp(loop[i + 1], (due - walked) / side))
			due += pace
		walked += side
	return made


# --- Pose ------------------------------------------------------------------------

func _list_clearings() -> void:
	for lot in ["Trees", "Groves"]:
		for t: Node3D in world.get_node(lot).get_children():
			clear.append(Vector3(t.global_position.x, t.global_position.z, 1.7))
	for stop: Node3D in world.bus_stops:
		var p := flat(stop.global_position)
		clear.append(Vector3(p.x, p.y, 5.0))
		clear.append(Vector3(p.x - 4.0, p.y + 1.5, 4.0))
	for spot in world.spots:
		clear.append(Vector3(spot.bank.x, spot.bank.z, 5.0))
		clear.append(Vector3(spot.signpost.global_position.x, spot.signpost.global_position.z, 1.6))
	for d: Node3D in world.get_node("Decor").get_children():
		clear.append(Vector3(d.global_position.x, d.global_position.z, 3.0))
	for c: Node3D in world.get_node("Curios").get_children():
		clear.append(Vector3(c.global_position.x, c.global_position.z, 2.8))
	# Trajet du bus dans la scène de fin.
	var ending = load("res://scripts/ending.gd").new()
	ending.world = world
	ending._pick_route()
	bus_line = [flat(ending.start), flat(ending.crash_tree.global_position)]
	ending.free()


## « slack » rapproche des obstacles : les planches peuvent passer plus près d'un tronc qu'un poteau.
func _fits(p: Vector2, slack := 0.0) -> bool:
	for i in 5:
		var q := p + (Vector2.from_angle(i * TAU / 4.0) * 0.8 if i < 4 else Vector2.ZERO)
		var h: Variant = world.ground_height(q.x, q.y)
		if h == null or h < world.WATER_LEVEL + 0.25 or Trails.worn(q.x, q.y) > 0.3:
			return false
	for c in clear:
		if p.distance_to(Vector2(c.x, c.y)) < c.z - slack:
			return false
	if p.distance_to(Geometry2D.get_closest_point_to_segment(p, bus_line[0], bus_line[1])) < 4.0:
		return false
	return not Trails.on_paving(p.x, p.y, 0.3)


func _joins(a: Vector2, b: Vector2) -> bool:
	var rise := absf(world.ground_height(a.x, a.y) - world.ground_height(b.x, b.y))
	return a.distance_to(b) < 3.7 and rise < 1.5 and _fits(a.lerp(b, 0.5), 0.8)


## Pose les poteaux. Devant un arbre ou une bosse, la rangée s'écarte un peu au lieu de s'interrompre :
## on cherche la suite d'écarts la plus discrète sur toute la longueur (programmation dynamique).
func _lay(posts: Array[Vector2], closed: bool) -> void:
	var n := posts.size()
	if closed:
		# La boucle commence à une ouverture (chemin, eau), pour ne pas laisser de couture visible.
		for i in n:
			var side := (posts[(i + 1) % n] - posts[i - 1]).normalized().orthogonal()
			if range(-OFFSETS, OFFSETS + 1).all(func(k): return not _fits(posts[i] + side * k * 0.35)):
				posts = posts.slice(i) + posts.slice(0, i)
				break
	var states := OFFSETS * 2 + 2 # le dernier état : pas de poteau ici
	var spots: Array = []
	var costs: Array = []
	var from: Array = []
	for i in n:
		var before := posts[i - 1] if i > 0 or closed else posts[i]
		var after := posts[(i + 1) % n] if closed or i < n - 1 else posts[i]
		var side := (after - before).normalized().orthogonal()
		var spot: Array[Vector2] = []
		var cost := PackedFloat32Array()
		var back := PackedInt32Array()
		for k in states:
			var p := posts[i] + side * (k - OFFSETS) * 0.35
			spot.append(p)
			var price := 18.0 if k == states - 1 else absf(k - OFFSETS) * 0.12 if _fits(p) else INF
			var best := 0.0 if i == 0 else INF
			var origin := -1
			if i > 0 and price < INF:
				for j in states:
					var jump := 0.0
					if k < states - 1 and j < states - 1:
						if absi(k - j) > 4:
							continue
						jump = absf(k - j) * 0.25
					if costs[i - 1][j] + jump < best:
						best = costs[i - 1][j] + jump
						origin = j
			cost.append(price + best)
			back.append(origin)
		spots.append(spot)
		costs.append(cost)
		from.append(back)
	var pick := 0
	for k in states:
		if costs[-1][k] < costs[-1][pick]:
			pick = k
	var line: Array = []
	for i in range(n - 1, -1, -1):
		line.push_front(null if pick == states - 1 else spots[i][pick])
		pick = from[i][pick]
	var rows: Array = [[]]
	var spare: Variant = null
	for p: Variant in line:
		# Dans un virage serré, les poteaux se resserrent : on en saute un, sauf s'il manque ensuite.
		if p != null and not rows[-1].is_empty() and rows[-1][-1].distance_to(p) < 1.6:
			spare = p
			continue
		if p != null and spare != null and not _joins(rows[-1][-1], p):
			rows[-1].append(spare)
		spare = null
		if p == null or (not rows[-1].is_empty() and not _joins(rows[-1][-1], p)):
			rows.append([])
		if p != null:
			rows[-1].append(p)
	if closed and rows.size() > 1 and not rows[0].is_empty() and not rows[-1].is_empty() and _joins(rows[-1][-1], rows[0][0]):
		rows[0] = rows.pop_back() + rows[0]
	for row: Array in rows:
		if row.size() > SHORTEST:
			_write(row)


func _write(row: Array) -> void:
	runs += 1
	var worn_last := false
	for i in row.size():
		var end := i == 0 or i == row.size() - 1
		var post := "poteau_fin" if end else "poteau_b" if rng.randf() < 0.3 else "poteau_a"
		var panel := _pick()
		# Jamais deux panneaux abîmés de suite, ni au bout d'une rangée.
		if worn_last or i == 0 or i == row.size() - 2:
			panel = "droite" if rng.randf() < 0.65 else "voutee"
		worn_last = panel != "droite" and panel != "voutee"
		if i == row.size() - 1:
			panel = ""
		else:
			panels += 1
		lines.append("%d;%.2f;%.2f;%s;%s;%d" % [runs, row[i].x, row[i].y, post, panel, rng.randi() % 2])


func _pick() -> String:
	var total := 0
	for n: int in PANELS.values():
		total += n
	var draw := rng.randi() % total
	for kind: String in PANELS:
		draw -= PANELS[kind]
		if draw < 0:
			return kind
	return "droite"
