extends SceneTree
## Partage le pays entre les zones pour la marche : chaque mètre carré appartient à une seule, donc les murs qui ferment
## une zone n'ont jamais de trou. C'est le plan de Pays, avec les rampes données au volcan et chaque limite ramenée sous
## son arche, puis lissé pour que le lapin glisse le long sans accrocher.
## Écrit assets/textures/terrain/murs.png (rouge = zone x 40) et assets/models/murs.scn (un corps par zone fermable).
## À relancer après bake_pays.gd, puis réimporter : godot --headless --path godot --script res://tools/bake_murs.gd

## Du fond des lacs jusque sous les pièces, qui sont bâties 145 m plus haut (cavern.gd) : même un geyser n'y passe pas.
const LOW := -8.0
const HIGH := 120.0
## De part et d'autre d'une rampe, et autour d'une arche.
const RAMP := 6.5
const ARCH := 7.0
## Le mur est un pas devant l'arche.
const AHEAD := 0.8

var wide: int = Pays.TO.x - Pays.FROM.x + 1
var tall: int = Pays.TO.y - Pays.FROM.y + 1
var count := wide * tall
var zones := PackedByteArray()
var soft: Array[PackedFloat32Array] = []


func _initialize() -> void:
	zones.resize(count)
	for i in count:
		zones[i] = _owner(Vector2(i % wide, i / wide) + Vector2(Pays.FROM))
	# Deux fois : lisser peut détacher un îlot qui ne tenait que par un fil.
	for turn in 2:
		_tidy()
		soft.clear()
		for who in Pays.MER + 1:
			soft.append(_blur(who))
		for i in count:
			var best := 0
			for k in soft.size():
				if soft[k][i] > soft[best][i]:
					best = k
			zones[i] = best
	var img := Image.create(wide, tall, false, Image.FORMAT_RGB8)
	for i in count:
		img.set_pixel(i % wide, i / wide, Color8(zones[i] * 40, 0, 0))
	img.save_png("res://assets/textures/terrain/murs.png")
	var tree := Node3D.new()
	tree.name = "Murs"
	for who in range(Pays.VOLCAN, Pays.MER):
		var body := StaticBody3D.new()
		body.name = Pays.NAMES[who]
		body.collision_layer = 0
		tree.add_child(body)
		body.owner = tree
		var sheet := ConcavePolygonShape3D.new()
		sheet.backface_collision = true
		sheet.set_faces(_wall(who))
		var shape := CollisionShape3D.new()
		shape.shape = sheet
		body.add_child(shape)
		shape.owner = tree
		print("%s : %d m de mur" % [body.name, sheet.get_faces().size() / 6])
	var pack := PackedScene.new()
	pack.pack(tree)
	ResourceSaver.save(pack, "res://assets/models/murs.scn", ResourceSaver.FLAG_COMPRESS)
	tree.free()
	quit()


func _owner(p: Vector2) -> int:
	for i in Pays.GATES.size():
		var gate := Pays.GATES[i]
		var from := p - Vector2(gate.x, gate.y)
		# Une arche un peu en retrait de la frontière la tire jusqu'à elle.
		var edge := Pays.border(gate.x, gate.y)
		if from.length() < (maxf(ARCH, edge + 3.0) if edge < 15.0 else ARCH):
			return Pays.OUTSIDE[i] if from.dot((Pays.BEFORE[i] - Vector2(gate.x, gate.y)).normalized()) > AHEAD else int(gate.z) - 1
	for ramp: PackedVector2Array in [Volcano.RAMP, Volcano.NORTH_RAMP, Volcano.COLD_RAMP, Volcano.FROST_RAMP, Volcano.DEEP_RAMP]:
		for i in ramp.size() - 1:
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, ramp[i], ramp[i + 1])) < RAMP and not _past(p):
				return Pays.VOLCAN
	return Pays.zone(p.x, p.y)


## Au pied d'une rampe, de l'autre côté de l'arche.
func _past(p: Vector2) -> bool:
	for i in Pays.GATES.size():
		var at := Vector2(Pays.GATES[i].x, Pays.GATES[i].y)
		if p.distance_to(at) < 26.0 and (p - at).dot((Pays.BEFORE[i] - at).normalized()) * (1.0 if Pays.OUTSIDE[i] == Pays.VOLCAN else -1.0) < 0.0 \
				and Pays.VOLCAN in [Pays.OUTSIDE[i], int(Pays.GATES[i].z) - 1]:
			return true
	return false


## Les miettes : un îlot fermé au milieu d'une zone ouverte serait un poteau invisible.
func _tidy() -> void:
	var seen := PackedByteArray()
	seen.resize(count)
	for start in count:
		if seen[start]:
			continue
		var who := zones[start]
		var lot := PackedInt32Array([start])
		var beside := {}
		seen[start] = 1
		var head := 0
		while head < lot.size():
			var i := lot[head]
			head += 1
			for d: int in [1, -1, wide, -wide]:
				var k := i + d
				if k < 0 or k >= count or absi(k % wide - i % wide) > 1:
					continue
				if zones[k] != who:
					beside[zones[k]] = beside.get(zones[k], 0) + 1
				elif not seen[k]:
					seen[k] = 1
					lot.append(k)
		if lot.size() < 1500:
			var heir: int = beside.keys().reduce(func(best, k): return k if beside[k] > beside[best] else best)
			for i in lot:
				zones[i] = heir


## La part de cette zone autour de chaque case, moyennée sur 5 m, deux fois.
func _blur(who: int) -> PackedFloat32Array:
	var now := PackedFloat32Array()
	now.resize(count)
	for i in count:
		now[i] = 1.0 if zones[i] == who else 0.0
	for step: int in [1, wide, 1, wide]:
		var next := now.duplicate()
		for i in range(step * 2, count - step * 2):
			next[i] = (now[i - 2 * step] + now[i - step] + now[i] + now[i + step] + now[i + 2 * step]) / 5.0
		now = next
	return now


## Le bord de la zone : là où sa part égale celle de la plus forte des autres.
func _wall(who: int) -> PackedVector3Array:
	var lead := PackedFloat32Array()
	lead.resize(count)
	for i in count:
		var rival := 0.0
		for k in soft.size():
			if k != who:
				rival = maxf(rival, soft[k][i])
		# Jamais tout à fait zéro : un bord qui passe pile par une case y laisserait une fente.
		lead[i] = soft[who][i] - rival - 0.0003
	var faces := PackedVector3Array()
	for z in tall - 1:
		for x in wide - 1:
			for three: Array in [[Vector2i(x, z), Vector2i(x + 1, z), Vector2i(x + 1, z + 1)], [Vector2i(x, z), Vector2i(x + 1, z + 1), Vector2i(x, z + 1)]]:
				var cut: Array[Vector2] = []
				for i in 3:
					var a: Vector2i = three[i]
					var b: Vector2i = three[(i + 1) % 3]
					var fa := lead[a.y * wide + a.x]
					var fb := lead[b.y * wide + b.x]
					if (fa > 0.0) != (fb > 0.0):
						cut.append(Vector2(a).lerp(Vector2(b), fa / (fa - fb)) + Vector2(Pays.FROM))
				if cut.size() == 2 and cut[0].distance_to(cut[1]) > 0.001:
					var a := Vector3(cut[0].x, LOW, cut[0].y)
					var b := Vector3(cut[1].x, LOW, cut[1].y)
					var up := Vector3.UP * (HIGH - LOW)
					faces.append_array([a, b, b + up, a, b + up, a + up])
	return faces
