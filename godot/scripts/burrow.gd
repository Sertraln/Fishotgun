class_name Burrow
extends Node3D
## Le terrier familial, vu du dehors : une colline modelée d'un seul tenant, qui bombe autour de chaque
## fenêtre, une porte ronde sous son arche de pierre, une cheminée qui fume et un potager.
## mound() sert aussi à la ville de la scène de fin (garenne.gd), sous la neige.

## Où il est posé : à l'écart de la place, entre le chemin de l'ouest et le lac ; la porte regarde vers +Z.
const SPOT := Vector3(-54.5, 0, -19.6)
const GRASS := Color("8ad06b")
const DARK_GRASS := Color("5fa652")
const EARTH := Color("8a5f42")
const BARK := Color("6d4630")
const PLANK := Color("b9793f")
const STONE := Color("b3a596")
const SNOW := Color("e9f1fb")
## Devant de la porte.
const DOOR := 3.95
## Fenêtres : milieu du carreau, orientation, rayon. La colline fait une bosse derrière chacune.
const WINDOWS := [[Vector3(-3.25, 1.45, 3.0), -0.5, 0.56], [Vector3(3.25, 1.45, 2.9), 0.5, 0.56], [Vector3(-1.75, 3.62, 1.75), -0.32, 0.36]]
## Les bosses de la colline : [milieu, rayons], fondues l'une dans l'autre sur MELT mètres.
const LUMPS := [
	[Vector3(0, 0, -0.6), Vector3(4.8, 3.95, 4.2)], [Vector3(-3.0, -0.2, 0.6), Vector3(2.5, 2.5, 2.5)],
	[Vector3(3.1, -0.2, 0.5), Vector3(2.5, 2.4, 2.5)], [Vector3(0.4, 0, -3.2), Vector3(3.0, 2.3, 2.3)],
	[Vector3(0, 1.45, 2.05), Vector3(2.5, 2.4, 1.75)]]
const MELT := 0.7
static var _hill: ArrayMesh

var world: Node3D


func plant(w: Node3D) -> void:
	world = w
	name = "Burrow"
	w.add_child(self)
	global_position = SPOT
	mound(self, Color("c65a3c"))
	Transition.breathe()
	_garden()
	Transition.breathe()
	Props.batch(self)
	Transition.breathe()
	# Le grand sapin dont les racines courent dans le terrier.
	var pine := PineTree.new()
	add_child(pine)
	pine.position = PINE
	pine.scale = Vector3.ONE * 0.95
	# On se cogne à la colline telle qu'on la voit, à son arche, et au bord du potager.
	Props._fit(Props.obstacle(self), _hill_mesh().create_trimesh_shape())
	for block: Array in [[Vector3(0, 1.55, 3.35), Vector3(4.1, 3.1, 1.15)], [Vector3(-6.9, 0.2, 3.0), Vector3(3.4, 0.5, 2.6)], [Vector3(-6.2, 0.24, 4.65), Vector3(0.6, 0.5, 0.5)]]:
		var form := BoxShape3D.new()
		form.size = block[1]
		Props._fit(Props.obstacle(self), form, block[0])
	Props.pillar(self, POST, 0.2, 1.2)
	var door := Interactable.new()
	door.name = "Door"
	door.prompt = "[E]   Rentrer au terrier"
	door.radius = 2.6
	add_child(door)
	door.position = Vector3(0, 1, DOOR + 0.6)
	door.interacted.connect(func(_by): enter())


## La boîte aux lettres, au bord de l'allée.
const POST := Vector3(1.75, 0, 7.0)
## Le pied du grand sapin, au sommet.
const PINE := Vector3(1.7, 2.85, -2.3)


## Là où l'on se tient en sortant.
func doorstep() -> Vector3:
	return global_position + Vector3(0, 0.25, DOOR + 1.6)


func enter() -> void:
	if world.fishing or world.travelling or world.interior or Transition.busy or world.held_up():
		return
	world.player.set_controls_enabled(false)
	Music.sfx("knock")
	await Transition.play(func(): world.settle_in(Den.new()))
	world.player.set_controls_enabled(true)


## Distance à la surface de la colline (négative dedans).
static func _field(p: Vector3) -> float:
	var near := 99.0
	for i in LUMPS.size() + WINDOWS.size():
		var middle: Vector3
		var size: Vector3
		if i < LUMPS.size():
			middle = LUMPS[i][0]
			size = LUMPS[i][1]
		else:
			var hole: Array = WINDOWS[i - LUMPS.size()]
			size = Vector3.ONE * (hole[2] * 1.75)
			middle = hole[0] - Vector3(sin(hole[1]), 0.12, cos(hole[1])) * size.x
		var q := p - middle
		var k := (q / size).length()
		var d := k * (k - 1.0) / maxf((q / (size * size)).length(), 0.0001)
		var mix := clampf(0.5 + 0.5 * (near - d) / MELT, 0.0, 1.0)
		near = lerpf(near, d, mix) - MELT * mix * (1.0 - mix)
	return near


## Où l'on touche la colline en avançant de « from » vers « way ».
static func _reach(from: Vector3, way: Vector3) -> Vector3:
	for i in 40:
		var d := _field(from)
		if d < 0.012:
			break
		from += way * d * 0.9
	return from


## Le point de la colline au-dessus de (x, z), « lift » mètres plus haut ; jamais sous le pré.
static func _top(x: float, z: float, lift := 0.0) -> Vector3:
	var hit := _reach(Vector3(x, 6, z), Vector3.DOWN)
	return Vector3(x, maxf(hit.y, 0.0) + lift, z)


static func _hill_mesh() -> ArrayMesh:
	if not _hill:
		var made := SurfaceTool.new()
		made.begin(Mesh.PRIMITIVE_TRIANGLES)
		var around := 84
		var rings := 24
		for ring in rings + 1:
			var up := lerpf(PI / 2.0, -0.22, float(ring) / rings)
			for k in around:
				var a := TAU * k / around
				var way := Vector3(cos(a) * cos(up), sin(up), sin(a) * cos(up))
				made.add_vertex(_reach(Vector3(0, 0.2, -0.3) + way * 8.0, -way))
		for ring in rings:
			for k in around:
				var a := ring * around + k
				var b := ring * around + (k + 1) % around
				for corner: int in [a, b, a + around, b, b + around, a + around]:
					made.add_index(corner)
		made.generate_normals()
		_hill = made.commit()
	return _hill


## Racine ou branche veinée.
static func _bark(root: Node3D, points: PackedVector3Array, from: float, to: float) -> void:
	var first := root.get_child_count()
	Props.root(root, points, from, to, BARK)
	for i in range(first, root.get_child_count()):
		(root.get_child(i) as MeshInstance3D).material_override = Props.wood(BARK)


## Une couronne de pierres taillées, dans le plan d'un cadre ; « flat » : jusqu'où elle descend.
static func _arch(frame: Node3D, middle: Vector3, radius: float, stone: Vector3, count: int, snow: bool, flat := -9.0) -> void:
	for i in count:
		var a := PI / 2.0 + TAU * i / count
		var at := middle + Vector3(cos(a), sin(a), 0) * radius
		if at.y < flat:
			continue
		var luck := fposmod(sin(i * 12.9 + radius * 7.0) * 437.5, 1.0)
		var color: Color = [STONE, STONE.darkened(0.12), STONE.lightened(0.12)][i % 3]
		# La clé de voûte, un peu plus grande que ses voisines.
		var grown := 1.22 if i == 0 else 0.94 + 0.14 * luck
		var block := Props.part(frame, "box", at + Vector3(0, 0, 0.05 * luck), stone * Vector3(grown, 1.0, grown), color)
		block.rotation.z = a
		block.material_override = Props.stone(color)
		if snow and sin(a) > 0.35:
			Props.part(frame, "ball", at + Vector3(cos(a), sin(a), 0) * stone.x * 0.55, Vector3(stone.y * 1.25, 0.16, stone.z * 0.95), SNOW).rotation.z = a - PI / 2.0


## La colline et sa porte, sans rien de solide : « paint » est la couleur de la porte.
static func mound(root: Node3D, paint: Color, snow := false) -> void:
	var hill := MeshInstance3D.new()
	hill.mesh = _hill_mesh()
	hill.material_override = Props.stone(SNOW, 0.18) if snow else Props.stone(GRASS)
	hill.extra_cull_margin = 4.0
	root.add_child(hill)
	_door(root, paint)
	_arch(root, Vector3(0, 1.42, 3.42), 1.72, Vector3(0.52, 0.66, 0.95), 16, snow, 0.0)
	for hole: Array in WINDOWS:
		_porthole(root, hole[0], hole[1], hole[2], paint, snow)
	_chimney(root, snow)
	# Les racines du grand sapin descendent sur la colline, contournent la porte et plongent dans le pré.
	for way: Array in [
		[Vector2(1.7, -1.9), Vector2(1.5, 0.2), Vector2(1.9, 1.9), Vector2(2.15, 3.0), Vector2(2.1, 3.9), Vector2(2.45, 4.7)],
		[Vector2(1.5, -2.0), Vector2(0.1, -0.6), Vector2(-0.7, 1.0), Vector2(-2.3, 2.1), Vector2(-2.2, 3.2), Vector2(-2.35, 4.6)],
		[Vector2(1.9, -2.2), Vector2(3.2, -1.0), Vector2(4.3, 0.4), Vector2(5.0, 1.5), Vector2(5.7, 2.0)],
		[Vector2(1.5, -2.4), Vector2(-0.6, -2.0), Vector2(-3.0, -1.3), Vector2(-4.6, 0.2), Vector2(-5.6, 0.5)]]:
		var points := PackedVector3Array()
		for i in way.size():
			points.append(_top(way[i].x, way[i].y, 0.05 if i < way.size() - 1 else -0.12))
		_bark(root, points, 0.42, 0.13)
	_meadow(root, snow)


## Ce qui pousse dessus : touffes, fleurs et champignons ; ou des congères et des stalactites.
static func _meadow(root: Node3D, snow: bool) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 18
	for i in 74:
		var a := dice.randf() * TAU
		var far := sqrt(dice.randf()) * 1.06
		var spot := Vector2(cos(a) * 4.9 * far, -0.6 + sin(a) * 4.3 * far)
		var crowded := absf(spot.x) < 2.3 and spot.y > 2.4
		for hole: Array in WINDOWS:
			crowded = crowded or spot.distance_to(Vector2(hole[0].x, hole[0].z)) < 0.95
		if crowded:
			continue
		var at := _top(spot.x, spot.y, -0.03)
		if snow:
			if i % 3 == 0:
				Props.part(root, "ball", at, Vector3(0.9, 0.2, 0.7) * dice.randf_range(0.6, 1.2), Color.WHITE)
		elif i % 9 == 0:
			var tall := dice.randf_range(0.22, 0.4)
			Props.part(root, "drum", at + Vector3.UP * tall * 0.5, Vector3(0.12, tall, 0.12), Color("f7ead2"))
			Props.part(root, "ball", at + Vector3.UP * tall, Vector3(0.42, 0.28, 0.42), Color("d5473d"))
			for k in 4:
				Props.part(root, "ball", at + Vector3(0.13 * cos(k * 1.7), tall + 0.09, 0.13 * sin(k * 1.7)), Vector3(0.09, 0.05, 0.09), Color("fff4d6"))
		elif i % 3:
			for blade in 4:
				var tuft := Props.part(root, "box", at + Vector3((blade - 1.5) * 0.09, 0.15, 0.05 * (blade % 2)), Vector3(0.07, 0.42 - 0.08 * absf(blade - 1.5), 0.05), DARK_GRASS if blade % 2 else Color("a5dc78"))
				tuft.rotation.z = (1.5 - blade) * 0.28
		else:
			for k in 3:
				var stem := at + Vector3(0.17 * cos(k * 2.1 + i), 0.0, 0.17 * sin(k * 2.1 + i))
				var tall := 0.24 + 0.08 * k
				Props.part(root, "box", stem + Vector3.UP * tall * 0.5, Vector3(0.04, tall, 0.04), DARK_GRASS)
				Props.part(root, "ball", stem + Vector3.UP * tall, Vector3(0.2, 0.11, 0.2), [Color("fff4d6"), Color("ffd35e"), Color("f79ab4"), Color("b99af0")][(i / 3) % 4])
				Props.part(root, "ball", stem + Vector3.UP * (tall + 0.04), Vector3(0.08, 0.09, 0.08), Color("e39a34"))
	# Le bord du toit, au-dessus de l'arche : l'herbe retombe en mèches, ou l'eau a gelé.
	for i in 23:
		var a := lerpf(0.3, PI - 0.3, i / 22.0)
		var at := Vector3(cos(a) * 2.04, 1.42 + sin(a) * 2.04, 3.96 + 0.05 * (i % 2))
		var long := 0.24 + 0.2 * fposmod(sin(i * 7.3) * 91.7, 1.0)
		if snow:
			Props.part(root, "ball", at + Vector3(0, 0.04, -0.3), Vector3(0.46, 0.34, 0.8), SNOW)
			if i % 2:
				Props.turned(root, [Vector2(0, -long), Vector2(0.05, 0)], at + Vector3(0, -0.06, 0.05), Color("bfe3f7"), 6)
		else:
			Props.part(root, "ball", at + Vector3(0, 0.02, -0.34), Vector3(0.44, 0.3, 0.86), GRASS).material_override = Props.stone(GRASS)
			var lock := Props.part(root, "box", at - Vector3(0, long * 0.3, 0), Vector3(0.15, long, 0.06), [GRASS, DARK_GRASS, Color("a5dc78")][i % 3])
			lock.rotation.z = (a - PI / 2.0) * 0.45


static func _door(root: Node3D, paint: Color) -> void:
	var middle := Vector3(0, 1.42, DOOR - 0.2)
	var disc := func(size: float, z: float, thick: float, color: Color):
		Props.part(root, "drum", middle + Vector3(0, 0, z), Vector3(size, thick, size), color).rotation.x = PI / 2
	disc.call(3.0, -0.12, 0.36, BARK)
	disc.call(2.72, 0.0, 0.3, Color("8f5c36"))
	disc.call(2.46, 0.06, 0.26, Color("3b2320"))
	# Derrière le battant, la lumière de la maison ; on ne la voit que porte ouverte.
	Props.part(root, "drum", middle + Vector3(0, 0, 0.17), Vector3(2.3, 0.06, 2.3), Color("ffb75e"), true).rotation.x = PI / 2
	Props.part(root, "drum", middle + Vector3(0, -0.25, 0.185), Vector3(1.7, 0.06, 1.7), Color("ffdf9a"), true).rotation.x = PI / 2
	# Le battant : tout ce qui tourne avec la porte, gonds à gauche (epilogue.gd l'ouvre).
	var leaf := Node3D.new()
	leaf.name = "Battant"
	root.add_child(leaf)
	leaf.position = middle + Vector3(-1.17, 0, 0.2)
	root = leaf
	middle = Vector3(1.17, 0, -0.17)
	Props.part(root, "drum", middle + Vector3(0, 0, 0.13), Vector3(2.34, 0.18, 2.34), paint).rotation.x = PI / 2
	# Au dos, deux traverses : on le voit quand la porte est ouverte.
	for y: float in [-0.55, 0.55]:
		Props.part(root, "box", middle + Vector3(0, y, 0.03), Vector3(1.9, 0.2, 0.05), paint.darkened(0.35))
	# Les planches, le hublot, la poignée au milieu comme chez tous les lapins sérieux.
	for i in 5:
		var x := -0.78 + 0.39 * i
		Props.part(root, "box", middle + Vector3(x, 0, 0.222), Vector3(0.035, 2.0 * sqrt(1.0 - pow(x / 1.17, 2)) * 1.12, 0.012), paint.darkened(0.34))
	for y: float in [-0.62, 0.62]:
		Props.part(root, "box", middle + Vector3(0, y, 0.235), Vector3(1.9, 0.15, 0.03), Color("4a3a3c"))
		for x: float in [-0.75, 0.0, 0.75]:
			Props.part(root, "ball", middle + Vector3(x, y, 0.25), Vector3.ONE * 0.09, Color("d8a24a"))
	Props.part(root, "drum", middle + Vector3(0, 0, 0.16), Vector3(0.62, 0.2, 0.62), Color("d8a24a")).rotation.x = PI / 2
	Props.part(root, "drum", middle + Vector3(0, 0, 0.262), Vector3(0.46, 0.02, 0.46), Color("ffe08a"), true).rotation.x = PI / 2
	for turn: float in [0.0, PI / 2]:
		Props.part(root, "box", middle + Vector3(0, 0, 0.28), Vector3(0.46, 0.05, 0.02), Color("8f5c36")).rotation.z = turn
	Props.part(root, "ball", middle + Vector3(0.82, -0.1, 0.3), Vector3.ONE * 0.2, Color("ffcc66"), true)
	root = leaf.get_parent()
	# Le seuil, puis des pierres plates jusqu'au pré.
	Props.part(root, "box", Vector3(0, 0.07, DOOR + 0.3), Vector3(2.1, 0.16, 0.9), Color("a58f7c")).material_override = Props.stone(Color("a58f7c"))
	for i in 5:
		var slab := Props.part(root, "drum", Vector3(0.22 * sin(i * 2.4), 0.03, DOOR + 1.35 + i * 0.86), Vector3(1.05 - 0.09 * (i % 2), 0.09, 0.66), Color("b3a08c"))
		slab.rotation.y = i * 1.3
		slab.material_override = Props.stone(Color("b3a08c"))
	# La lanterne, à son crochet de fer planté dans l'arche.
	var hook := Vector3(1.98, 2.92, 4.36)
	var iron := Color("4a3a3c")
	Props.root(root, [Vector3(1.55, 2.55, 3.7), Vector3(1.72, 2.98, 4.1), hook + Vector3(0, 0.1, 0), hook], 0.07, 0.05, iron)
	Props.part(root, "box", hook + Vector3(0, -0.36, 0), Vector3(0.24, 0.32, 0.24), Color("ffd07a"), true)
	for x: float in [-0.13, 0.13]:
		for z: float in [-0.13, 0.13]:
			Props.part(root, "box", hook + Vector3(x, -0.36, z), Vector3(0.035, 0.36, 0.035), iron)
	Props.part(root, "box", hook + Vector3(0, -0.55, 0), Vector3(0.36, 0.06, 0.36), iron)
	Props.turned(root, [Vector2(0.27, -0.18), Vector2(0.1, 0.0), Vector2(0, 0.02)], hook, iron, 4)
	Props.lamp(root, hook + Vector3(-0.3, -0.4, 0.6), Color("ffc46b"), 5.5, 1.2)


## Une fenêtre ronde dans son œil de pierre, encastrée dans la bosse de la colline.
static func _porthole(root: Node3D, at: Vector3, turn: float, radius: float, paint: Color, snow: bool) -> void:
	var frame := Node3D.new()
	root.add_child(frame)
	frame.position = at
	frame.rotation = Vector3(-0.1, turn, 0)
	var disc := func(size: float, z: float, thick: float, color: Color, neon := false) -> MeshInstance3D:
		var made := Props.part(frame, "drum", Vector3(0, 0, z), Vector3(size, thick, size) * Vector3(radius, 1, radius), color, neon)
		made.rotation.x = PI / 2.0
		return made
	_arch(frame, Vector3(0, 0, -0.16), radius * 1.24, Vector3(0.24, 0.42, 0.62) * (radius / 0.56), 11, snow)
	(disc.call(2.14, -0.12, 0.5, PLANK) as MeshInstance3D).material_override = Props.wood(PLANK)
	disc.call(1.76, 0.13, 0.03, Color("ffdf8f"), true)
	disc.call(1.05, 0.14, 0.03, Color("fff0bd"), true)
	for spin: float in [0.0, PI / 2]:
		Props.part(frame, "box", Vector3(0, 0, 0.17), Vector3(radius * 1.8, 0.07, 0.05), PLANK).rotation.z = spin
	# Deux rideaux noués, comme dedans.
	for s: float in [-1.0, 1.0]:
		Props.part(frame, "ball", Vector3(0.62 * s * radius, 0.34 * radius, 0.15), Vector3(0.62 * radius, 0.95 * radius, 0.03), Color("f7efe0"), true).rotation.z = 0.5 * s
	if radius < 0.5:
		return
	# La jardinière, tenue par deux équerres.
	var box := Vector3(0, -radius * 1.52, 0.22)
	for s: float in [-1.0, 1.0]:
		var bracket := Props.part(frame, "box", box + Vector3(0.38 * s, -0.2, -0.12), Vector3(0.08, 0.34, 0.08), BARK)
		bracket.rotation.x = 0.7
	Props.part(frame, "box", box, Vector3(1.16, 0.26, 0.36), paint).material_override = Props.wood(paint)
	Props.part(frame, "box", box + Vector3.UP * 0.12, Vector3(1.24, 0.06, 0.42), PLANK)
	if snow:
		Props.part(frame, "ball", box + Vector3(0, 0.16, 0), Vector3(1.2, 0.26, 0.42), SNOW)
		return
	for i in 7:
		var x := -0.48 + 0.16 * i
		Props.part(frame, "ball", box + Vector3(x, 0.2, 0.02 * (i % 2)), Vector3(0.24, 0.24, 0.26), DARK_GRASS)
		Props.part(frame, "ball", box + Vector3(x, 0.32 + 0.04 * (i % 2), 0.08), Vector3.ONE * 0.14, [Color("f79ab4"), Color("fff4d6"), Color("ffd35e")][i % 3])
		if i % 2:
			Props.part(frame, "ball", box + Vector3(x, 0.02, 0.2), Vector3(0.12, 0.3, 0.08), DARK_GRASS)


static func _chimney(root: Node3D, snow: bool) -> void:
	var foot := _top(-1.9, -1.4, -0.25)
	for i in 6:
		# Des assises de moellons, posées un peu de travers.
		for k in 6:
			var a := TAU * (k + 0.5 * (i % 2)) / 6.0
			var color: Color = [Color("9a8b86"), Color("877875"), Color("aa9b90")][(i + k) % 3]
			var brick := Props.part(root, "box", foot + Vector3(cos(a) * (0.36 - 0.018 * i) + 0.05 * sin(i * 2.0), 0.14 + i * 0.3, sin(a) * (0.36 - 0.018 * i)), Vector3(0.34, 0.29, 0.42 - 0.02 * i), color)
			brick.rotation.y = -a
			brick.material_override = Props.stone(color)
	Props.part(root, "drum", foot + Vector3(0, 0.95, 0), Vector3(0.6, 1.8, 0.6), Color("5d5150"))
	Props.part(root, "drum", foot + Vector3(0, 1.87, 0), Vector3(1.12, 0.14, 1.12), Color("6f625f")).material_override = Props.stone(Color("6f625f"))
	Props.turned(root, [Vector2(0.3, 0), Vector2(0.24, 0.3), Vector2(0.3, 0.38), Vector2(0.24, 0.4), Vector2(0.18, 0.3)], foot + Vector3(0, 1.92, 0), Color("c8754a"), 14)
	if snow:
		Props.part(root, "ball", foot + Vector3(0, 1.95, 0), Vector3(1.2, 0.22, 1.2), SNOW)
	var puff := CPUParticles3D.new()
	puff.amount = 9
	puff.lifetime = 4.5
	puff.preprocess = 4.5
	puff.position = foot + Vector3(0, 2.3, 0)
	puff.direction = Vector3(0.2, 1, 0)
	puff.spread = 9.0
	puff.gravity = Vector3(0.14, 0.05, 0)
	puff.initial_velocity_min = 0.55
	puff.initial_velocity_max = 0.8
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(0.7, 1.0))
	grow.add_point(Vector2(1, 0.0))
	puff.scale_amount_curve = grow
	var ball := SphereMesh.new()
	ball.radius = 0.36
	ball.height = 0.72
	ball.radial_segments = 8
	ball.rings = 4
	ball.material = Props.material(Color("f1ece6"))
	puff.mesh = ball
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(puff)


## Le potager de Mamie, la boîte aux lettres et la corde à linge.
func _garden() -> void:
	var bed := Vector3(-6.9, 0, 3.0)
	Props.part(self, "box", bed + Vector3(0, 0.05, 0), Vector3(3.0, 0.2, 2.3), Color("6b4530")).material_override = Props.stone(Color("6b4530"))
	for s in [-1, 1]:
		Props.root(self, [bed + Vector3(-1.6, 0.1, 1.2 * s), bed + Vector3(0, 0.14, 1.26 * s), bed + Vector3(1.6, 0.1, 1.2 * s)], 0.2, 0.18, PLANK)
		Props.root(self, [bed + Vector3(1.58 * s, 0.1, -1.2), bed + Vector3(1.62 * s, 0.14, 1.2)], 0.2, 0.18, PLANK)
	for row in 3:
		for i in 5:
			var at := bed + Vector3(-1.15 + 0.57 * i, 0.16, -0.72 + 0.72 * row)
			Props.part(self, "ball", at, Vector3(0.24, 0.26, 0.24), Color("f08a35"))
			for leaf in 3:
				var tip := Props.part(self, "ball", at + Vector3(0.08 * (leaf - 1), 0.27, 0), Vector3(0.09, 0.42, 0.09), Color("5fb04c"))
				tip.rotation = Vector3(0.2 * (row - 1), 0, 0.42 * (1 - leaf))
	# L'arrosoir et la boîte aux lettres.
	var can := bed + Vector3(0.7, 0.24, 1.65)
	Props.part(self, "drum", can, Vector3(0.5, 0.46, 0.5), Color("6fa7b8"))
	Props.root(self, [can + Vector3(0.2, -0.05, 0), can + Vector3(0.5, 0.16, 0), can + Vector3(0.66, 0.34, 0)], 0.1, 0.14, Color("6fa7b8"))
	Props.root(self, [can + Vector3(-0.2, -0.1, 0), can + Vector3(-0.46, 0.1, 0), can + Vector3(-0.1, 0.42, 0), can + Vector3(0.1, 0.22, 0)], 0.06, 0.06, Color("5a8b9b"))
	var post := POST
	Props.part(self, "drum", post + Vector3.UP * 0.5, Vector3(0.16, 1.0, 0.16), BARK)
	Props.part(self, "box", post + Vector3(0, 1.15, 0), Vector3(0.66, 0.42, 0.78), Color("c65a3c"))
	Props.part(self, "drum", post + Vector3(0, 1.36, 0), Vector3(0.66, 0.78, 0.44), Color("c65a3c")).rotation.x = PI / 2
	Props.part(self, "box", post + Vector3(0, 1.2, 0.4), Vector3(0.4, 0.06, 0.02), Color("3b2320"))
	Props.part(self, "box", post + Vector3(0.36, 1.42, 0.1), Vector3(0.04, 0.34, 0.16), Color("ffcc66"))
	# Le nom a sa propre planche, clouée au poteau : sur la boîte, il débordait.
	Props.part(self, "box", post + Vector3(0, 0.70, 0.12), Vector3(1.24, 0.40, 0.06), Color("8f5c36"))
	Props.part(self, "box", post + Vector3(0, 0.70, 0.16), Vector3(1.14, 0.31, 0.03), Color("fbeecb"))
	var name_ := Props.label(self, "Clapier", post + Vector3(0, 0.70, 0.185), 0.27, Color("4a2a1c"))
	name_.outline_size = 0
	_doorway_things()
	# Quatre paires de chaussettes à sécher : quatre petits lapins.
	var a := Vector3(4.6, 0, 3.9)
	var b := Vector3(7.4, 0, 2.6)
	for pole: Vector3 in [a, b]:
		Props.pillar(self, pole, 0.12, 1.9)
		Props.part(self, "drum", pole + Vector3.UP * 0.95, Vector3(0.13, 1.9, 0.13), BARK)
	Props.root(self, [a + Vector3.UP * 1.8, (a + b) / 2.0 + Vector3.UP * 1.62, b + Vector3.UP * 1.8], 0.035, 0.035, Color("e8dcc4"))
	for i in 4:
		var t := 0.17 + 0.22 * i
		for k in 2:
			var peg := a.lerp(b, t + 0.075 * k) + Vector3.UP * (1.8 - 0.7 * t * (1.0 - t))
			var sock := Props.part(self, "box", peg + Vector3(0, -0.24, 0), Vector3(0.14, 0.42, 0.1), Den.KIDS[i][1])
			sock.rotation.y = 0.43
			Props.part(self, "box", peg + Vector3(0.05, -0.42, 0.06), Vector3(0.24, 0.13, 0.12), Den.KIDS[i][1].darkened(0.12)).rotation.y = 0.43


## Ce qui traîne devant chez soi : quatre paires de bottes, le banc et le tricot de Mamie, le tas de bois.
func _doorway_things() -> void:
	for i in 4:
		var at := Vector3(-1.62 - 0.36 * i, 0, 4.72 - 0.1 * i)
		for k in 2:
			var boot: Color = Den.KIDS[i][1]
			var foot := at + Vector3(0.14 * k, 0, 0.03 * k)
			Props.part(self, "drum", foot + Vector3(0, 0.17, 0), Vector3(0.13, 0.32 - 0.03 * i, 0.14), boot)
			Props.part(self, "ball", foot + Vector3(0, 0.06, 0.07), Vector3(0.14, 0.14, 0.27), boot)
			Props.part(self, "drum", foot + Vector3(0, 0.32 - 0.015 * i, 0), Vector3(0.15, 0.04, 0.16), boot.lightened(0.35))
	# Un demi-rondin en guise de banc, sous la fenêtre de gauche.
	var bench := Node3D.new()
	add_child(bench)
	bench.position = Vector3(-4.35, 0, 4.35)
	bench.rotation.y = -0.6
	Props.solid(bench, Vector3(0, 0.22, 0), Vector3(1.8, 0.44, 0.5))
	for s: float in [-0.6, 0.6]:
		Props.part(bench, "drum", Vector3(s, 0.16, 0), Vector3(0.3, 0.32, 0.3), BARK).material_override = Props.wood(BARK)
	Props.part(bench, "box", Vector3(0, 0.39, 0), Vector3(1.8, 0.14, 0.52), PLANK).material_override = Props.wood(PLANK)
	Props.part(bench, "ball", Vector3(-0.45, 0.5, 0), Vector3(0.62, 0.16, 0.5), Color("d9685a"))
	var ball := Vector3(0.45, 0.6, 0.02)
	Props.part(bench, "ball", ball, Vector3.ONE * 0.3, Color("f2b64c"))
	for turn: float in [0.0, 1.1, 2.2]:
		Props.part(bench, "drum", ball, Vector3(0.31, 0.03, 0.31), Color("d99a33")).rotation = Vector3(1.2, turn, 0.3)
	for s: float in [-1.0, 1.0]:
		var needle := Props.part(bench, "drum", ball + Vector3(0.05 * s, 0.12, 0), Vector3(0.025, 0.52, 0.025), Color("fff0d2"))
		needle.rotation = Vector3(0.3, 0, 0.55 * s)
		Props.part(bench, "ball", needle.position + needle.basis.y.normalized() * 0.27, Vector3.ONE * 0.06, Color("8d5cc0"))
	# Le bois coupé, rangé contre la colline sous son petit toit.
	var pile := Node3D.new()
	add_child(pile)
	pile.position = Vector3(6.0, 0, 0.1)
	pile.rotation.y = 1.3
	Props.solid(pile, Vector3(0, 0.5, 0), Vector3(1.5, 1.0, 0.7))
	for row in 4:
		for i in 6 - row % 2:
			var log := Vector3(-0.58 + 0.23 * i + 0.115 * (row % 2), 0.13 + 0.2 * row, 0)
			Props.part(pile, "drum", log, Vector3(0.22, 0.66, 0.22), BARK).rotation.x = PI / 2.0
			Props.part(pile, "drum", log + Vector3(0, 0, 0.01), Vector3(0.17, 0.67, 0.17), Color("e2b67c")).rotation.x = PI / 2.0
			Props.part(pile, "drum", log + Vector3(0, 0, 0.015), Vector3(0.08, 0.67, 0.08), Color("c28f55")).rotation.x = PI / 2.0
	for s: float in [-0.76, 0.76]:
		for z: float in [-0.3, 0.3]:
			Props.part(pile, "box", Vector3(s, 0.6, z), Vector3(0.08, 1.2, 0.08), PLANK)
	for i in 4:
		var plank := Props.part(pile, "box", Vector3(0, 1.32 - 0.07 * i, -0.36 + 0.25 * i), Vector3(1.86, 0.05, 0.29), PLANK.darkened(0.08 * (i % 2)))
		plank.rotation.x = 0.28
		plank.material_override = Props.wood(PLANK.darkened(0.08 * (i % 2)))
