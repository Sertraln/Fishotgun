extends SceneTree
## Sème les blocs de la roche sur les pentes du terrain, puis enregistre
## assets/textures/terrain/stones.res (la liste) et stone_cells.res (où les trouver).
## Chaque pierre est un polygone convexe tiré au hasard, posé là où il reste de la place :
## les pierres ne s'emboîtent pas et leurs écarts sont inégaux, avec des groupes et des vides.
## À relancer si le terrain change, après bake_shore.gd et sa réimportation :
## godot --headless --path godot --script res://tools/bake_stones.gd
##
## stones : cinq pixels par pierre.
##   0 = centre (xyz) et tirage ; 1 = sens de la paroi (xyz) ;
##   2 à 4 = six côtés, deux par pixel : pied de la perpendiculaire abaissée du centre.
## stone_cells : pour chaque mètre carré vu de dessus, jusqu'à quatre numéros de pierre (0 = aucune).

const SPAN := 680 # mètres couverts, centrés sur l'origine (les montagnes du lointain restent unies)
const ROW := 128 # pierres par ligne de la liste
const SIDES := 6
const TRIES := 200000
const SMALL := 0.24
const LARGE := 2.0
const MIN_GAP := 0.07

var world: Node3D
var rng := RandomNumberGenerator.new()
var clump := FastNoiseLite.new()
var slopes: Image
var cells: Array[PackedInt32Array] = []
var stones: Array[Dictionary] = []
var refused := {"pli": 0, "voisine": 0, "case pleine": 0}


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	world = load("res://scenes/world.tscn").instantiate()
	world.preview = true
	root.add_child(world)
	await world.built
	rng.seed = 65
	clump.seed = 65
	clump.frequency = 0.11
	slopes = Trails.SHORE.get_image()
	cells.resize(SPAN * SPAN)
	_scatter()
	var err := _save()
	print("%d pierres, refus : %s" % [stones.size(), refused])
	world.queue_free()
	await process_frame
	quit(err)


## Pente adoucie du sol, celle dont se sert le shader (facette seule hors de la carte).
func _steep(p: Vector3, facet: float) -> float:
	var uv := Vector2(p.x, p.z) / Trails.SPAN + Vector2.ONE * 0.5
	if absf(uv.x - 0.5) > 0.495 or absf(uv.y - 0.5) > 0.495:
		return facet
	return slopes.get_pixelv(Vector2i(uv * slopes.get_width())).a * 0.5


func _scatter() -> void:
	var faces := PackedVector3Array()
	for square: MeshInstance3D in world.get_node("Terrain/Land").get_children():
		faces.append_array(square.global_transform * square.mesh.get_faces())
	var spots := PackedInt32Array()
	var upto := PackedFloat32Array()
	var total := 0.0
	for i in range(0, faces.size(), 3):
		var out := (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i])
		if out.length() < 1e-6:
			continue
		var middle := (faces[i] + faces[i + 1] + faces[i + 2]) / 3.0
		var facet := 1.0 - absf(out.normalized().y)
		if maxf(absf(middle.x), absf(middle.z)) > SPAN / 2 - 4:
			continue
		# Le shader ne montre ces pierres que dans le village et sur ses pentes.
		if Pays.zone(middle.x, middle.z) != Pays.CENTRE and Pays.border(middle.x, middle.z) > 8.0:
			continue
		if maxf(_steep(middle, facet), facet) > 0.13 and middle.y > world.WATER_LEVEL - 1.5:
			total += out.length() * 0.5
			spots.append(i)
			upto.append(total)
	print("Roche : %d m2" % total)
	for turn in TRIES:
		var i := spots[mini(upto.bsearch(rng.randf() * total), spots.size() - 1)]
		var a := rng.randf()
		var b := rng.randf()
		if a + b > 1.0:
			a = 1.0 - a
			b = 1.0 - b
		var p := faces[i] + (faces[i + 1] - faces[i]) * a + (faces[i + 2] - faces[i]) * b
		var n := (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).normalized()
		# Les grandes pierres d'abord, les petites comblent ensuite une partie des vides.
		var size := lerpf(LARGE, SMALL, pow(float(turn) / TRIES, 0.45)) * rng.randf_range(0.85, 1.15)
		_try_stone(p, n if n.y > 0.0 else -n, size)


## Écart à garder avec les voisines : de presque rien à plus d'un mètre selon l'endroit.
func _gap_at(p: Vector3) -> float:
	var loose := clampf(0.42 + 1.1 * clump.get_noise_3dv(p), 0.0, 1.0)
	return MIN_GAP + 0.45 * loose * loose * rng.randf_range(0.3, 1.4)


func _try_stone(p: Vector3, n: Vector3, size: float) -> void:
	var u := Vector3.UP.cross(n)
	u = u.normalized() if u.length() > 0.01 else Vector3.RIGHT
	var v := n.cross(u)
	# Trois à six côtés, tous de longueur et d'angle différents.
	var sides := rng.randi_range(4, SIDES) if rng.randf() > 0.08 else 3
	var turn := rng.randf() * TAU
	var stretch := rng.randf_range(0.72, 1.0)
	var lean := Vector2.from_angle(rng.randf() * TAU)
	var feet := PackedVector2Array()
	for k in sides:
		var way := Vector2.from_angle(turn + (k + rng.randf_range(-0.26, 0.26)) * TAU / sides)
		var far := size * rng.randf_range(0.72, 1.0) * lerpf(stretch, 1.0, absf(way.dot(lean)))
		feet.append(way * far * (0.62 if sides == 3 else 0.8 if sides == 4 else 0.9))
	var shape := PackedVector2Array([Vector2(-9, -9), Vector2(9, -9), Vector2(9, 9), Vector2(-9, 9)])
	for foot in feet:
		var along := foot.normalized().orthogonal() * 30.0
		var cut := PackedVector2Array([foot + along, foot - along, foot - along + foot.normalized() * 30.0, foot + along + foot.normalized() * 30.0])
		shape = Geometry2D.clip_polygons(shape, cut)[0]
	# Pas de pierre à cheval sur un pli marqué : elle y paraîtrait cassée.
	var corners := PackedVector3Array()
	for c in shape:
		if c.length() > size * 1.7:
			return
		var at := p + u * c.x + v * c.y
		corners.append(at)
		var h := Pays.height(at.x, at.z)
		if absf((h - at.y) * n.y) > 0.30 * size + 0.05:
			refused["pli"] += 1
			return
	# De la place autour ? On compare à plat avec les pierres des cases voisines.
	var wide := Geometry2D.offset_polygon(shape, _gap_at(p), Geometry2D.JOIN_ROUND)[0]
	var seen := {}
	var home := Vector2i(floori(p.x), floori(p.z)) + Vector2i.ONE * (SPAN / 2)
	for z in range(maxi(home.y - 5, 0), mini(home.y + 6, SPAN)):
		for x in range(maxi(home.x - 5, 0), mini(home.x + 6, SPAN)):
			for id in cells[z * SPAN + x]:
				if seen.has(id):
					continue
				seen[id] = true
				if stones[id].p.distance_to(p) > 7.5:
					continue
				var other := PackedVector2Array()
				for c: Vector3 in stones[id].corners:
					other.append(Vector2((c - p).dot(u), (c - p).dot(v)))
				if not Geometry2D.intersect_polygons(wide, other).is_empty():
					refused["voisine"] += 1
					return
	# Cases du sol que la pierre recouvre, avec un peu de marge pour les bosses.
	var flat := PackedVector2Array()
	for c in corners:
		flat.append(Vector2(c.x, c.z) + Vector2.ONE * (SPAN / 2))
	var hull := Geometry2D.offset_polygon(Geometry2D.convex_hull(flat), 0.16)
	if hull.is_empty():
		return
	var under := PackedInt32Array()
	for z in range(maxi(home.y - 4, 0), mini(home.y + 5, SPAN)):
		for x in range(maxi(home.x - 4, 0), mini(home.x + 5, SPAN)):
			var square := PackedVector2Array([Vector2(x, z), Vector2(x + 1, z), Vector2(x + 1, z + 1), Vector2(x, z + 1)])
			if Geometry2D.intersect_polygons(hull[0], square).is_empty():
				continue
			if cells[z * SPAN + x].size() >= 4:
				refused["case pleine"] += 1
				return
			under.append(z * SPAN + x)
	for i in under:
		cells[i].append(stones.size())
	while feet.size() < SIDES:
		feet.append(feet[-1])
	stones.append({"p": p, "n": n, "corners": corners, "feet": feet, "luck": rng.randf()})


func _save() -> Error:
	var rows := ceili(float(stones.size()) / ROW)
	var listing := Image.create(ROW * 5, rows, false, Image.FORMAT_RGBAF)
	for i in stones.size():
		var s := stones[i]
		var at := Vector2i(i % ROW * 5, i / ROW)
		listing.set_pixelv(at, Color(s.p.x, s.p.y, s.p.z, s.luck))
		listing.set_pixelv(at + Vector2i(1, 0), Color(s.n.x, s.n.y, s.n.z))
		for k in 3:
			var a: Vector2 = s.feet[k * 2]
			var b: Vector2 = s.feet[k * 2 + 1]
			listing.set_pixelv(at + Vector2i(2 + k, 0), Color(a.x, a.y, b.x, b.y))
	var index := Image.create(SPAN, SPAN, false, Image.FORMAT_RGBAF)
	for i in cells.size():
		var c := Color(0, 0, 0, 0)
		for k in cells[i].size():
			c[k] = cells[i][k] + 1
		index.set_pixel(i % SPAN, i / SPAN, c)
	var err := ResourceSaver.save(ImageTexture.create_from_image(listing), "res://assets/textures/terrain/stones.res", ResourceSaver.FLAG_COMPRESS)
	if err == OK:
		err = ResourceSaver.save(ImageTexture.create_from_image(index), "res://assets/textures/terrain/stone_cells.res", ResourceSaver.FLAG_COMPRESS)
	return err
