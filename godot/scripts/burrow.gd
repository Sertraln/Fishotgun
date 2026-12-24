class_name Burrow
extends Node3D
## Le terrier familial, vu du dehors : une butte d'herbe, une porte ronde, une cheminée qui fume
## et un potager. mound() sert aussi à la scène de fin, qui en montre un autre.

## Où il est posé : à l'écart de la place, entre le chemin de l'ouest et le lac ; la porte regarde vers +Z.
const SPOT := Vector3(-54.5, 0, -19.6)
const GRASS := Color("8ad06b")
const DARK_GRASS := Color("5fa652")
const EARTH := Color("8a5f42")
const BARK := Color("6d4630")
const PLANK := Color("b9793f")
## Devant de la porte.
const DOOR := 3.95

var world: Node3D


func plant(w: Node3D) -> void:
	world = w
	name = "Burrow"
	w.add_child(self)
	global_position = SPOT
	mound(self, Color("c65a3c"))
	_garden()
	# Le grand sapin dont les racines courent dans le terrier.
	var pine := PineTree.new()
	add_child(pine)
	pine.position = Vector3(1.7, 2.85, -2.3)
	pine.scale = Vector3.ONE * 0.95
	for body: Array in [[Vector3(0, 0, -0.4), 4.1, 4.0], [Vector3(-3.0, 0, 0.6), 2.0, 3.0], [Vector3(3.0, 0, 0.6), 2.0, 3.0], [Vector3(0, 0, 2.3), 1.6, 3.6]]:
		Props.pillar(self, body[0], body[1], body[2])
	Props.pillar(self, Vector3(2.85, 0, 5.2), 0.2, 1.2)
	var door := Interactable.new()
	door.name = "Door"
	door.prompt = "[E]   Rentrer au terrier"
	door.radius = 2.6
	add_child(door)
	door.position = Vector3(0, 1, DOOR + 0.6)
	door.interacted.connect(func(_by): enter())


## Là où l'on se tient en sortant.
func doorstep() -> Vector3:
	return global_position + Vector3(0, 0.25, DOOR + 1.6)


func enter() -> void:
	if world.fishing or world.travelling or world.interior or Transition.busy:
		return
	world.player.set_controls_enabled(false)
	Music.sfx("knock")
	await Transition.play(func(): world.settle_in(Den.new()))
	world.player.set_controls_enabled(true)


## La butte et sa porte, sans rien de solide : « paint » est la couleur de la porte.
static func mound(root: Node3D, paint: Color) -> void:
	var grass := func(at: Vector3, size: Vector3, color := GRASS):
		var lump := Props.part(root, "ball", at, size, color)
		lump.material_override = Props.stone(color)
		lump.extra_cull_margin = 4.0
	grass.call(Vector3(0, 0, -0.6), Vector3(9.6, 7.6, 8.4))
	grass.call(Vector3(-3.0, -0.2, 0.7), Vector3(5.0, 5.2, 5.2))
	grass.call(Vector3(3.1, -0.2, 0.5), Vector3(5.0, 4.8, 5.2))
	grass.call(Vector3(0.4, 0, -3.2), Vector3(6.0, 4.6, 4.6))
	# Le porche : un gros bourrelet d'herbe au-dessus de la porte, la terre dessous.
	grass.call(Vector3(0, 1.5, 2.2), Vector3(4.7, 4.5, 3.0))
	Props.part(root, "ball", Vector3(0, 1.38, 2.62), Vector3(4.1, 3.9, 2.4), EARTH).material_override = Props.stone(EARTH)
	_door(root, paint)
	for s: float in [-1.0, 1.0]:
		# Une grosse racine encadre l'entrée de chaque côté et court dans l'herbe.
		Props.root(root, [Vector3(0.1 * s, 3.55, 3.1), Vector3(1.25 * s, 3.2, 3.55), Vector3(1.78 * s, 1.9, 3.8), Vector3(1.7 * s, 0.7, 4.0), Vector3(2.3 * s, 0.05, 4.9)], 0.42, 0.3, BARK)
		Props.root(root, [Vector3(1.5 * s, 2.7, 3.6), Vector3(2.4 * s, 2.3, 3.25), Vector3(3.3 * s, 1.0, 3.2), Vector3(4.0 * s, 0.02, 3.6)], 0.24, 0.1, BARK)
		_porthole(root, Vector3(3.15 * s, 1.35, 3.05), 0.48 * s)
	_chimney(root)
	# Touffes et fleurs.
	var dice := RandomNumberGenerator.new()
	dice.seed = 18
	for i in 46:
		var a := dice.randf() * TAU
		var reach := dice.randf_range(0.35, 0.98)
		var at := Vector3(cos(a) * 4.75 * reach, 0, -0.6 + sin(a) * 4.15 * reach)
		at.y = 3.8 * sqrt(maxf(0.0, 1.0 - reach * reach)) - 0.02
		if at.z > 1.2 and absf(at.x) < 2.4:
			continue
		if i % 3:
			for blade in 3:
				var tuft := Props.part(root, "box", at + Vector3((blade - 1) * 0.09, 0.14, 0), Vector3(0.07, 0.36, 0.05), DARK_GRASS if blade != 1 else Color("8fcb63"))
				tuft.rotation.z = (1 - blade) * 0.3
		else:
			Props.part(root, "box", at + Vector3.UP * 0.12, Vector3(0.04, 0.3, 0.04), DARK_GRASS)
			Props.part(root, "ball", at + Vector3.UP * 0.32, Vector3(0.24, 0.12, 0.24), [Color("fff4d6"), Color("ffd35e"), Color("f79ab4")][(i / 3) % 3])
			Props.part(root, "ball", at + Vector3.UP * 0.36, Vector3(0.09, 0.1, 0.09), Color("e39a34"))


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
	# La lanterne, pendue à la racine.
	var hook := Vector3(1.62, 2.62, 4.1)
	Props.root(root, [Vector3(1.45, 3.0, 3.6), Vector3(1.6, 3.1, 4.0), hook], 0.09, 0.05, BARK)
	Props.part(root, "box", hook + Vector3(0, -0.28, 0), Vector3(0.26, 0.34, 0.26), Color("ffd07a"), true)
	for y: float in [-0.08, -0.48]:
		Props.part(root, "box", hook + Vector3(0, y, 0), Vector3(0.36, 0.08, 0.36), Color("4a3a3c"))
	Props.lamp(root, hook + Vector3(-0.3, -0.3, 0.7), Color("ffc46b"), 5.0, 1.1)


static func _porthole(root: Node3D, at: Vector3, turn: float) -> void:
	var frame := Node3D.new()
	root.add_child(frame)
	frame.position = at
	frame.rotation = Vector3(-0.16, turn, 0)
	for ring: Array in [[1.2, 0.0, 0.3, BARK], [0.98, 0.06, 0.26, PLANK]]:
		Props.part(frame, "drum", Vector3(0, 0, ring[1]), Vector3(ring[0], ring[2], ring[0]), ring[3]).rotation.x = PI / 2
	Props.part(frame, "drum", Vector3(0, 0, 0.19), Vector3(0.78, 0.03, 0.78), Color("ffdf8f"), true).rotation.x = PI / 2
	for spin: float in [0.0, PI / 2]:
		Props.part(frame, "box", Vector3(0, 0, 0.215), Vector3(0.8, 0.07, 0.03), PLANK).rotation.z = spin
	# Une jardinière sous le carreau.
	Props.part(frame, "box", Vector3(0, -0.7, 0.22), Vector3(1.0, 0.24, 0.3), PLANK)
	for i in 4:
		Props.part(frame, "ball", Vector3(-0.36 + 0.24 * i, -0.5, 0.24), Vector3(0.24, 0.2, 0.22), DARK_GRASS)
		Props.part(frame, "ball", Vector3(-0.36 + 0.24 * i, -0.4, 0.3), Vector3.ONE * 0.13, [Color("f79ab4"), Color("fff4d6")][i % 2])


static func _chimney(root: Node3D) -> void:
	var foot := Vector3(-1.9, 2.9, -1.4)
	for i in 5:
		var brick := Props.part(root, "drum", foot + Vector3(0.05 * sin(i * 2.0), i * 0.36, 0.05 * cos(i * 3.0)), Vector3(1.0 - 0.06 * i, 0.38, 1.0 - 0.06 * i), Color("9a8b86"))
		brick.material_override = Props.stone([Color("9a8b86"), Color("877875")][i % 2])
	Props.part(root, "drum", foot + Vector3(0, 1.75, 0), Vector3(1.0, 0.16, 1.0), Color("6f625f"))
	Props.part(root, "drum", foot + Vector3(0, 1.84, 0), Vector3(0.56, 0.04, 0.56), Color.BLACK, true)
	var puff := CPUParticles3D.new()
	puff.amount = 9
	puff.lifetime = 4.5
	puff.preprocess = 4.5
	puff.position = foot + Vector3(0, 1.95, 0)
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
	var can := bed + Vector3(2.15, 0.24, 0.7)
	Props.part(self, "drum", can, Vector3(0.5, 0.46, 0.5), Color("6fa7b8"))
	Props.root(self, [can + Vector3(0.2, -0.05, 0), can + Vector3(0.5, 0.16, 0), can + Vector3(0.66, 0.34, 0)], 0.1, 0.14, Color("6fa7b8"))
	Props.root(self, [can + Vector3(-0.2, -0.1, 0), can + Vector3(-0.46, 0.1, 0), can + Vector3(-0.1, 0.42, 0), can + Vector3(0.1, 0.22, 0)], 0.06, 0.06, Color("5a8b9b"))
	var post := Vector3(2.85, 0, 5.2)
	Props.part(self, "drum", post + Vector3.UP * 0.5, Vector3(0.16, 1.0, 0.16), BARK)
	Props.part(self, "box", post + Vector3(0, 1.15, 0), Vector3(0.66, 0.42, 0.78), Color("c65a3c"))
	Props.part(self, "drum", post + Vector3(0, 1.36, 0), Vector3(0.66, 0.78, 0.44), Color("c65a3c")).rotation.x = PI / 2
	Props.part(self, "box", post + Vector3(0, 1.2, 0.4), Vector3(0.4, 0.06, 0.02), Color("3b2320"))
	Props.part(self, "box", post + Vector3(0.36, 1.42, 0.1), Vector3(0.04, 0.34, 0.16), Color("ffcc66"))
	Props.label(self, "Clapier", post + Vector3(0, 1.02, 0.42), 0.19, Color("fff4d6"))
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
