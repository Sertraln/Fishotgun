extends SceneTree
## Mesure les plans d'eau et la pente du sol, puis enregistre assets/textures/terrain/shore.png
## (2 pixels par mètre, même cadrage que paths.png) :
## - rouge = distance à la rive, côté eau (0 sur la terre, 12 m et plus = 255) ;
## - vert et bleu = sens et force du courant (128 = immobile) ;
## - alpha = pente adoucie du sol (1 - normale.y, doublée).
## Et tide.png : rouge = distance signée à la rive (-3 m à terre, +3 m dans l'eau),
## vert = pente de la plage à cet endroit (hauteur / longueur). La houle fait avancer l'eau avec.
## À relancer si le terrain change, puis réimporter et relancer bake_stones.gd :
## godot --headless --path godot --script res://tools/bake_shore.gd
##
## Le courant entre par un bout de chaque plan d'eau et sort par l'autre : il longe
## les rives et contourne les îles, sans jamais les traverser.

const HALF := 340.5
const FINE := 1362
const STEP := 0.5
const FAR := 12.0
const COARSE := 341 # une case de courant tous les 2 m
const NEAR := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

var world: Node3D
const level := 0.0 # hauteurs mesurées depuis la surface de chaque lac
var heights := PackedFloat32Array()
var shore := PackedFloat32Array()
var slope := PackedFloat32Array()
var wet := PackedByteArray()
var flow := PackedVector2Array()


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	world = load("res://scenes/world.tscn").instantiate()
	world.preview = true
	root.add_child(world)
	await world.built
	heights.resize(FINE * FINE)
	for z in FINE:
		for x in FINE:
			heights[z * FINE + x] = Pays.height((x + 0.5) * STEP - HALF, (z + 0.5) * STEP - HALF)
	_measure_slope()
	# La suite compte à partir de l'eau de chaque lac : celui du volcan est plus haut que les autres.
	for i in heights.size():
		heights[i] -= world.water_level((i % FINE + 0.5) * STEP - HALF, (i / FINE + 0.5) * STEP - HALF)
	_measure_shore()
	_solve_flow()
	var err := _save()
	if err == OK:
		err = _save_tide()
	world.queue_free()
	await process_frame
	quit(err)


## Chaque pixel d'eau garde le point de rive le plus proche, transmis de voisin en voisin.
func _measure_shore() -> void:
	var nearest := PackedVector2Array()
	nearest.resize(FINE * FINE)
	nearest.fill(Vector2(INF, INF))
	shore.resize(FINE * FINE)
	shore.fill(INF)
	for z in range(1, FINE - 1):
		for x in range(1, FINE - 1):
			var i := z * FINE + x
			if heights[i] >= level:
				continue
			for d: Vector2i in NEAR:
				var other := heights[i + d.y * FINE + d.x]
				if other >= level:
					# Un trou du maillage (-99) ne dit rien de la pente : on coupe au milieu.
					var part := 0.5 if heights[i] < -50.0 else (level - heights[i]) / (other - heights[i])
					if part < shore[i]:
						shore[i] = part
						nearest[i] = Vector2(x, z) + Vector2(d) * part
	for turn in 2:
		for back in [false, true]:
			var way := 1 if back else -1
			for n in FINE * FINE:
				var i := FINE * FINE - 1 - n if back else n
				if heights[i] >= level:
					continue
				var x := i % FINE
				var z := i / FINE
				for d: Vector2i in [Vector2i(way, 0), Vector2i(0, way), Vector2i(way, way), Vector2i(-way, way)]:
					var a := x + d.x
					var b := z + d.y
					if a < 0 or b < 0 or a >= FINE or b >= FINE:
						continue
					var from := nearest[b * FINE + a]
					if from.x == INF:
						continue
					var gap := from.distance_to(Vector2(x, z))
					if gap < shore[i]:
						shore[i] = gap
						nearest[i] = from


func _measure_slope() -> void:
	var raw := PackedFloat32Array()
	raw.resize(FINE * FINE)
	for z in range(1, FINE - 1):
		for x in range(1, FINE - 1):
			var i := z * FINE + x
			var gx := heights[i + 1] - heights[i - 1]
			var gz := heights[i + FINE] - heights[i - FINE]
			if absf(gx) < 50.0 and absf(gz) < 50.0:
				raw[i] = 1.0 - Vector3(-gx, 2.0 * STEP, -gz).normalized().y
	# Moyenne sur 2,5 m : la limite de la roche ne suit plus les triangles du terrain.
	slope.resize(FINE * FINE)
	for z in FINE:
		for x in FINE:
			var sum := 0.0
			var count := 0
			for b in range(maxi(0, z - 2), mini(FINE, z + 3)):
				for a in range(maxi(0, x - 2), mini(FINE, x + 3)):
					sum += raw[b * FINE + a]
					count += 1
			slope[z * FINE + x] = sum / count


func _cell_wet(id: Vector2i) -> bool:
	return id.x >= 0 and id.y >= 0 and id.x < COARSE and id.y < COARSE and wet[id.y * COARSE + id.x] == 1


## Parcours en largeur : cases du même plan d'eau, de la plus proche à la plus lointaine.
func _reach(from: Vector2i) -> Array[Vector2i]:
	var seen := {from: true}
	var line: Array[Vector2i] = [from]
	var i := 0
	while i < line.size():
		for d: Vector2i in NEAR:
			var next := line[i] + d
			if _cell_wet(next) and not seen.has(next):
				seen[next] = true
				line.append(next)
		i += 1
	return line


func _solve_flow() -> void:
	wet.resize(COARSE * COARSE)
	flow.resize(COARSE * COARSE)
	for z in COARSE:
		for x in COARSE:
			wet[z * COARSE + x] = 1 if heights[mini(z * 4 + 1, FINE - 1) * FINE + mini(x * 4 + 1, FINE - 1)] < level else 0
	var done := {}
	for z in COARSE:
		for x in COARSE:
			var id := Vector2i(x, z)
			if not _cell_wet(id) or done.has(id):
				continue
			var from_here := _reach(id)
			for c in from_here:
				done[c] = true
			# Une flaque n'a pas de courant, et la mer n'a pas de bout.
			if from_here.size() < 12 or from_here.size() > 20000:
				continue
			# Les deux bouts du plan d'eau : la case la plus lointaine, puis la plus lointaine de celle-ci.
			var line := _reach(from_here[-1])
			_solve_pool(line)
			print("Plan d'eau de %d m2, courant de %s vers %s" % [line.size() * 4, line[0] * 2 - Vector2i(340, 340), line[-1] * 2 - Vector2i(340, 340)])
	# Le courant déborde un peu sur la terre pour que la lecture lissée reste juste au bord.
	var known := wet.duplicate()
	for turn in 3:
		var before := known.duplicate()
		for z in range(1, COARSE - 1):
			for x in range(1, COARSE - 1):
				var i := z * COARSE + x
				if before[i] == 1:
					continue
				var sum := Vector2.ZERO
				var count := 0
				for d: Vector2i in NEAR:
					var j := i + d.y * COARSE + d.x
					if before[j] == 1:
						sum += flow[j]
						count += 1
				if count:
					flow[i] = sum / count
					known[i] = 1


## Potentiel de 1 (source) à 0 (sortie), sans flux à travers les rives.
func _solve_pool(line: Array[Vector2i]) -> void:
	var rank := {}
	for i in line.size():
		rank[line[i]] = i
	var links: Array[PackedInt32Array] = []
	var value := PackedFloat32Array()
	for i in line.size():
		var around := PackedInt32Array()
		for d: Vector2i in NEAR:
			if rank.has(line[i] + d):
				around.append(rank[line[i] + d])
		links.append(around)
		value.append(1.0 - float(i) / line.size())
	var ends := maxi(1, mini(6, line.size() / 12))
	for turn in 700:
		for i in range(ends, line.size() - ends):
			var sum := 0.0
			for j in links[i]:
				sum += value[j]
			value[i] += 1.85 * (sum / links[i].size() - value[i])
	var total := 0.0
	var slopes := PackedVector2Array()
	for i in line.size():
		var g := Vector2.ZERO
		for d: Vector2i in NEAR:
			if rank.has(line[i] + d):
				g += Vector2(d) * (value[i] - value[rank[line[i] + d]])
		slopes.append(g)
		total += g.length()
	var mean := total / line.size()
	for i in line.size():
		var force := clampf(pow(slopes[i].length() / mean, 0.5), 0.35, 1.0)
		flow[line[i].y * COARSE + line[i].x] = slopes[i].normalized() * force


func _flow_at(x: int, z: int) -> Vector2:
	var p := Vector2(x - 1, z - 1) / 4.0
	var a := Vector2i(p.floor()).clamp(Vector2i.ZERO, Vector2i.ONE * (COARSE - 2))
	var f := (p - Vector2(a)).clamp(Vector2.ZERO, Vector2.ONE)
	var i := a.y * COARSE + a.x
	return flow[i].lerp(flow[i + 1], f.x).lerp(flow[i + COARSE].lerp(flow[i + COARSE + 1], f.x), f.y)


func _save() -> Error:
	var img := Image.create(FINE, FINE, false, Image.FORMAT_RGBA8)
	for z in FINE:
		for x in FINE:
			var i := z * FINE + x
			var far := 0.0 if heights[i] >= level else minf(shore[i] * STEP / FAR, 1.0)
			var f := _flow_at(x, z)
			img.set_pixel(x, z, Color(far, 0.5 + f.x * 0.498, 0.5 + f.y * 0.498, minf(slope[i] * 2.0, 1.0)))
	return img.save_png("res://assets/textures/terrain/shore.png")


func _save_tide() -> Error:
	var near := PackedFloat32Array()
	var steep := PackedFloat32Array()
	var weight := PackedFloat32Array()
	near.resize(FINE * FINE)
	near.fill(3.0)
	steep.resize(FINE * FINE)
	weight.resize(FINE * FINE)
	for z in range(1, FINE - 1):
		for x in range(1, FINE - 1):
			var i := z * FINE + x
			for d: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				var other := heights[i + d.y * FINE + d.x]
				if (heights[i] < level) == (other < level) or minf(heights[i], other) < -50.0:
					continue
				# La rive passe entre ces deux pixels.
				var at := Vector2(x, z) + Vector2(d) * (level - heights[i]) / (other - heights[i])
				var fall := Vector2(heights[i + 1] - heights[i - 1], heights[i + FINE] - heights[i - FINE]) / (2.0 * STEP)
				var tilt := clampf(fall.length(), 0.0, 1.0)
				for b in range(maxi(0, z - 6), mini(FINE, z + 8)):
					for a in range(maxi(0, x - 6), mini(FINE, x + 8)):
						var j := b * FINE + a
						var gap := at.distance_to(Vector2(a, b)) * STEP
						near[j] = minf(near[j], gap)
						var pull := 1.0 / (0.3 + gap * gap)
						steep[j] += tilt * pull
						weight[j] += pull
	var img := Image.create(FINE, FINE, false, Image.FORMAT_RGB8)
	for i in FINE * FINE:
		var away := near[i] if heights[i] < level else -near[i]
		img.set_pixel(i % FINE, i / FINE, Color(away / 6.0 + 0.5, steep[i] / weight[i] if weight[i] > 0.0 else 1.0, 0.0))
	return img.save_png("res://assets/textures/terrain/tide.png")
