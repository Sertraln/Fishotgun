class_name Muraille
extends Node3D
## La muraille d'une zone : elle suit toute sa frontière, du côté où l'on peut marcher. De la glace pour la Banquise, qui
## fond quand la zone s'ouvre ; des orgues de basalte pour le volcan (muraille() dans tools/scarabourg.py) et des alvéoles qui
## débordent de miel pour la Ruche (tools/byzzance.py), qui restent debout et pleines : on ne passe que par leurs portes. Tant que la zone est fermée, c'est le mur de frontieres.gd qui arrête.

## Un bloc tous les tant de mètres, et la taille des tronçons, pour ne dessiner que ceux qu'on voit.
const STEP := 1.9
const CHUNK := 48.0
## Sous l'arche, c'est la porte (portes.gd) qui bouche.
const DOOR := 3.1
## L'arche de la Ruche est plus large, et ses gardiennes se tiennent devant.
const WIDE_DOOR := 5.4
const SUNK := 9.0
## Leurs colonnes : six pans qui s'emboîtent, sans jour ni chevauchement. L'écart entre deux centres, et la bande
## qu'elles remplissent derrière le mur.
const PITCH := 1.143
const BAND := Vector2(0.75, 3.1)
## L'arche de chacune : une moitié de sa largeur et de son épaisseur ; et devant elle, le passage.
const ARCH := {Pays.VOLCAN: Vector2(4.1, 1.2), Pays.RUCHE: Vector2(3.7, 1.0)}
## Leur modèle, la sorte de colonne la plus rare, et combien sur cent.
const LOOKS := {Pays.VOLCAN: ["muraille_volcan", "Lave", 14], Pays.RUCHE: ["muraille_ruche", "Pleine", 26]}
const PASS := 3.0
## Les colonnes contre l'arche : leur écart au milieu, leur recul derrière la première rangée, leur hauteur.
const FLANK: Array[Vector3] = [Vector3(2.6, 0, 4.3), Vector3(3.743, 0, 3.7), Vector3(4.886, 0, 3.0), Vector3(3.17, 0.99, 4.8), Vector3(4.31, 0.99, 4.2), Vector3(5.457, 0.99, 3.5)]
## Et plus loin, là où la frontière de la Ruche s'écarte de son arche.
const WING: Array[Vector3] = [Vector3(6.029, 0, 3.4), Vector3(6.6, 0.99, 4.1), Vector3(7.172, 0, 2.6), Vector3(7.743, 0.99, 3.6)]

## Le pied de chaque colonne, ou de chaque bloc de glace.
var feet := PackedVector2Array()


func _init(w: Node3D, border: ConcavePolygonShape3D, zone: int) -> void:
	name = "Muraille_" + Pays.NAMES[zone]
	w.add_child(self)
	if zone in Pays.WALLED:
		_hexes(w, border, zone)
	else:
		_ice(w, border)


## Toute la frontière est pavée des mêmes hexagones : chaque case de la bande reçoit une colonne, plus ou moins enfoncée.
func _hexes(w: Node3D, border: ConcavePolygonShape3D, zone: int) -> void:
	var cells := {}
	var line := border.get_faces()
	for i in range(0, line.size(), 6):
		var a := Vector2(line[i].x, line[i].z)
		var b := Vector2(line[i + 1].x, line[i + 1].z)
		var at := (a + b) / 2.0
		var inside := (b - a).normalized().orthogonal()
		if Pays.ward(at.x + inside.x * 3.0, at.y + inside.y * 3.0) != zone:
			inside = -inside
		if Pays.ward(at.x - inside.x * 3.0, at.y - inside.y * 3.0) == Pays.MER:
			continue
		var row := roundi(at.y / (PITCH * 0.866))
		for r in range(row - 5, row + 6):
			var column := roundi(at.x / PITCH - r / 2.0)
			for q in range(column - 5, column + 6):
				var p := Vector2(q + r / 2.0, r * 0.866) * PITCH
				var near := Geometry2D.get_closest_point_to_segment(p, a, b)
				var far := p.distance_to(near)
				if far < BAND.y and far < absf(cells.get(Vector2i(q, r), INF)):
					cells[Vector2i(q, r)] = far * signf((p - near).dot(inside))
	# De part et d'autre de chaque arche, des colonnes serrées contre elle, pareilles à gauche et à droite.
	var columns := []
	for i in Pays.GATES.size():
		if not _ours(i, zone):
			continue
		var gate := Vector2(Pays.GATES[i].x, Pays.GATES[i].y)
		var ahead := (gate - Pays.BEFORE[i]).normalized()
		var deep: float = ARCH[zone].y
		var narrow := false
		if Pays.OUTSIDE[i] == zone:
			ahead = -ahead
			narrow = Bourgs.ARCHES.has(int(Pays.GATES[i].z))
			if narrow:
				deep = 0.62 - Bourgs.mesh(Bourgs.arch(i)).get_aabb().position.z
		# L'arche du voisin est plus étroite : sa propre muraille commence plus tôt.
		for one: Vector3 in (FLANK + WING if zone == Pays.RUCHE else FLANK).filter(func(spot: Vector3) -> bool: return not narrow or spot.x < 4.5):
			for s: float in [-1.0, 1.0]:
				columns.append([gate + ahead * (deep + one.y) + ahead.orthogonal() * s * one.x, one.z, -ahead.orthogonal().angle()])
	var flanks := columns.map(func(one: Array) -> Vector2: return one[0])
	for cell: Vector2i in cells:
		var p := Vector2(cell.x + cell.y / 2.0, cell.y * 0.866) * PITCH
		if cells[cell] < BAND.x or _gateway(p, zone) or flanks.any(func(spot: Vector2) -> bool: return p.distance_to(spot) < 0.5):
			continue
		var dice := RandomNumberGenerator.new()
		dice.seed = hash(cell)
		# Devant, des marches ; derrière, un rempart qu'on ne franchit pas.
		var tall := dice.randf_range(3.4, 5.2)
		if cells[cell] < BAND.x + 0.9:
			tall = dice.randf_range(0.9, 2.0) if dice.randf() < 0.35 else dice.randf_range(2.8, 3.8)
		columns.append([p, tall, dice.randi() % 6 * PI / 3.0])
	var chunks := {}
	var sides := PackedVector3Array()
	for one: Array in columns:
		var p: Vector2 = one[0]
		var dice := RandomNumberGenerator.new()
		dice.seed = hash(Vector2i((p * 100.0).round()))
		var ground: Variant = w.ground_height(p.x, p.y)
		var foot := maxf(ground if ground != null else 0.0, w.water_level(p.x, p.y))
		var rare: bool = dice.randf() < LOOKS[zone][2] / 100.0
		var key := [Vector2i((p / CHUNK).floor()), LOOKS[zone][1] if rare else "Nue"]
		var tint := Color.WHITE.darkened(dice.randf_range(0.0, 0.16))
		var pose := Transform3D(Basis(Vector3.UP, one[2]), Vector3(p.x, foot + one[1], p.y))
		chunks.get_or_add(key, []).append([pose, tint])
		if rare and zone == Pays.RUCHE:
			chunks.get_or_add([key[0], "Miel"], []).append([pose, Color.WHITE])
		feet.append(p)
		# Pleine sur ses six pans, et trop haute pour qu'on saute dessus.
		for k in 6:
			var a := p + Vector2.from_angle(PI / 6.0 + k * PI / 3.0 - one[2]) * PITCH / sqrt(3.0)
			var b := p + Vector2.from_angle(PI / 2.0 + k * PI / 3.0 - one[2]) * PITCH / sqrt(3.0)
			var low := [Vector3(a.x, foot - 4.0, a.y), Vector3(b.x, foot - 4.0, b.y), Vector3(b.x, foot + 40.0, b.y), Vector3(a.x, foot + 40.0, a.y)]
			sides.append_array([low[0], low[1], low[2], low[0], low[2], low[3]])
	var body := StaticBody3D.new()
	body.name = "Pleine"
	body.collision_layer = 1 << 4
	var shape := CollisionShape3D.new()
	shape.shape = ConcavePolygonShape3D.new()
	shape.shape.backface_collision = true
	shape.shape.set_faces(sides)
	body.add_child(shape)
	add_child(body)
	var stone: Node = load("res://assets/models/%s.glb" % LOOKS[zone][0]).instantiate()
	for key: Array in chunks:
		var form: Mesh = (stone.find_child(key[1], true, false) as MeshInstance3D).mesh
		var crowd := MultiMesh.new()
		crowd.transform_format = MultiMesh.TRANSFORM_3D
		# Le miel lit déjà les couleurs de ses sommets.
		crowd.use_colors = key[1] != "Miel"
		crowd.mesh = form
		crowd.instance_count = chunks[key].size()
		for i in crowd.instance_count:
			crowd.set_instance_transform(i, chunks[key][i][0])
			if crowd.use_colors:
				crowd.set_instance_color(i, chunks[key][i][1])
		var view := MultiMeshInstance3D.new()
		view.multimesh = crowd
		view.material_override = Toon.to_toon(form.surface_get_material(0))
		if view.material_override.next_pass == null and crowd.use_colors:
			view.material_override.next_pass = Toon.line()
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.extra_cull_margin = 14.0
		var chunk := Node3D.new()
		add_child(chunk)
		chunk.add_child(view)
	stone.free()


## Vrai si ce passage traverse la muraille de cette zone.
static func _ours(i: int, zone: int) -> bool:
	return zone in [int(Pays.GATES[i].z) - 1, Pays.OUTSIDE[i]]


## Dans l'arche d'une de ses portes, ou sur le passage qui la traverse.
static func _gateway(p: Vector2, zone: int) -> bool:
	for i in Pays.GATES.size():
		if not _ours(i, zone):
			continue
		var gate := Vector2(Pays.GATES[i].x, Pays.GATES[i].y)
		var q := (p - gate).rotated(-(gate - Pays.BEFORE[i]).angle()).abs()
		if q.x < 4.4 and q.y < PASS or q.x < ARCH[zone].y and q.y < ARCH[zone].x:
			return true
	return false


func _ice(w: Node3D, border: ConcavePolygonShape3D) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 12
	var chunks := {}
	var placed := {}
	var line := border.get_faces()
	for i in range(0, line.size(), 6):
		var middle := (line[i] + line[i + 1]) / 2.0
		var at := Vector2(middle.x, middle.z)
		var along := Vector2(line[i + 1].x - line[i].x, line[i + 1].z - line[i].z).normalized()
		var inside := along.orthogonal()
		if Pays.ward(at.x + inside.x * 3.0, at.y + inside.y * 3.0) != Pays.GLACE:
			inside = -inside
		if Pays.ward(at.x - inside.x * 3.0, at.y - inside.y * 3.0) == Pays.MER or _crowded(placed, at) \
				or Pays.GATES.any(func(gate: Vector3) -> bool: return at.distance_to(Vector2(gate.x, gate.y)) < (WIDE_DOOR if int(gate.z) - 1 == Pays.RUCHE else DOOR)):
			continue
		placed.get_or_add(Vector2i((at / STEP).floor()), []).append(at)
		var spot := at + inside * 0.75
		feet.append(spot)
		var ground: Variant = w.ground_height(spot.x, spot.y)
		var key := Vector2i((spot / CHUNK).floor())
		if not chunks.has(key):
			chunks[key] = Node3D.new()
			add_child(chunks[key])
		_block(chunks[key], Vector3(spot.x, maxf(ground if ground != null else 0.0, w.water_level(spot.x, spot.y)), spot.y), atan2(-along.y, along.x), dice)
	for chunk: Node3D in chunks.values():
		Props.batch(chunk)
		Transition.breathe()


func _crowded(placed: Dictionary, at: Vector2) -> bool:
	var cell := Vector2i((at / STEP).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for other: Vector2 in placed.get(cell + Vector2i(x, y), []):
				if other.distance_squared_to(at) < STEP * STEP:
					return true
	return false


## Un gros bloc taillé, planté profond pour les pentes, un autre de travers par-dessus, sa neige, et parfois une aiguille.
func _block(root: Node3D, at: Vector3, turn: float, dice: RandomNumberGenerator) -> void:
	var low := dice.randf_range(3.0, 3.7)
	var high := dice.randf_range(0.9, 2.1)
	for one: Array in [[low + 6.0, (low - 6.0) / 2.0, 2.35, 1.3], [high, low + high / 2.0 - 0.05, 1.8, 1.05]]:
		var ice := Color("86c6ea").lerp(Color("cfeefd"), dice.randf())
		var made := Props.part(root, "box", at + Vector3.UP * one[1], Vector3(one[2], one[0], one[3]), ice)
		made.material_override = Props.stone(ice, 0.35)
		made.rotation = Vector3(dice.randf_range(-0.05, 0.05), turn + dice.randf_range(-0.12, 0.12), dice.randf_range(-0.05, 0.05))
	Props.part(root, "ball", at + Vector3.UP * (low + high), Vector3(1.9, 0.55, 1.35), Color.WHITE).rotation.y = turn
	if dice.randf() < 0.3:
		Props.turned(root, [Vector2(0.42, 0), Vector2(0.30, 0.9), Vector2(0, 2.2)], at + Vector3.UP * (low + high - 0.3), Color("cfeefd"), 6)


## La glace fond de proche en proche en partant de « from » ; ou se relève d'un coup.
func melt(gone: bool, from := Vector3.INF) -> void:
	for chunk: Node3D in get_children():
		if not gone or from == Vector3.INF:
			chunk.position.y = -SUNK if gone else 0.0
			chunk.visible = not gone
			continue
		var far: Vector3 = chunk.get_child(0).global_transform * (chunk.get_child(0) as GeometryInstance3D).get_aabb().get_center()
		var sink := chunk.create_tween()
		sink.tween_interval(minf(far.distance_to(from) / 60.0, 3.0))
		sink.tween_property(chunk, "position:y", -SUNK, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		sink.tween_callback(chunk.hide)
