class_name Garenne
extends Node3D
## Garenne-les-Neiges, la ville d'après : là où le Don dépose le prochain Fishodex (epilogue.gd).
## Un décor à part, loin du village ; le terrier du voisin est au milieu, sa porte regarde vers +Z,
## la route passe devant. Rien de solide : personne n'y joue.

## Bien au-delà du terrain et de l'eau du village.
const FAR := Vector3(-1200, 0, 0)
const SNOW := Burrow.SNOW
const DEEP := Color("bccde6")
const ICE := Color("8fc6e6")
const IRON := Color("3a3550")
const GOLD := Room.GOLD
## Les deux familles voisines (la troisième est celle de Cannelle, au milieu) : place, orientation, taille, couleur de la porte.
const HOMES := [
	[Vector3(-15.0, 0, -4.5), 0.38, 0.86, "c9574a"], [Vector3(16.5, 0, -7.5), -0.32, 0.92, "d99a33"]]
## Ici aussi, il a son casino.
const CASINO := Vector3(-6.5, 0, -21.0)
const BULBS := ["ff6b5e", "ffd35e", "7fd98a", "7cc4ff", "f79ab4"]


func _ready() -> void:
	name = "Garenne"
	_ground()
	for one: Array in HOMES:
		var home := Node3D.new()
		add_child(home)
		home.transform = Transform3D(Basis(Vector3.UP, one[1]).scaled(Vector3.ONE * one[2]), one[0])
		Burrow.mound(home, Color(one[3]), true)
		# Le sol ne supporte que huit lampes à la fois : celles du premier plan.
		for lamp: OmniLight3D in home.find_children("*", "OmniLight3D", true, false):
			lamp.free()
		Props.batch(home, [])
	_belfry(Vector3(9.5, 0, -25))
	_pond(Vector3(17.5, 0.03, -20))
	_street()
	board(self, Vector3(-2.6, 0, 4.5), -0.12, "Garenne-les-Neiges", "3 familles", true)
	snow_rabbit(self, Vector3(-6.6, 0, 3.9), 0.5)
	Props.batch(self, ["Battant"])
	_woods()
	snowfall(self, Vector3(2, 13, 2), Vector3(24, 3, 18), 420)
	Burrow.mound(self, Color("3f7fb5"), true)
	_casino()
	Props.batch(self)


## Le même qu'au village, sous la neige.
func _casino() -> void:
	var made := CasinoBuilding.new()
	made.haunted = false
	add_child(made)
	made.position = CASINO
	made.rotation.y = 0.12
	for lamp: OmniLight3D in made.find_children("*", "OmniLight3D", true, false):
		lamp.free()
	for one: Array in [[Vector3(0.1, 10.7, -2.2), Vector3(5.5, 0.9, 4.0)], [Vector3(-3.4, 6.95, -1.6), Vector3(1.9, 0.5, 2.6)], [Vector3(3.5, 6.75, -1.6), Vector3(1.8, 0.5, 2.6)],
			[Vector3(0, 4.05, 1.0), Vector3(4.6, 0.5, 2.0)], [CasinoBuilding.TOWER + Vector3(0, 6.85, 0), Vector3(2.9, 0.8, 2.9)]]:
		Props.part(made, "ball", one[0], one[1], SNOW).material_override = Props.stone(SNOW, 0.18)


func _ground() -> void:
	# Des plaques à part : le monde en rouleau courbe leurs sommets.
	var field := PlaneMesh.new()
	field.size = Vector2.ONE * 320
	field.subdivide_width = 90
	field.subdivide_depth = 90
	_sheet(field, Vector3.ZERO, SNOW)
	var road := PlaneMesh.new()
	road.size = Vector2(200, 4.6)
	road.subdivide_width = 90
	_sheet(road, Vector3(0, 0.03, 6.4), DEEP)
	# Les montagnes, tout autour.
	for i in 26:
		var a := TAU * i / 26.0
		var big := 15.0 + 12.0 * fposmod(sin(i * 5.7) * 37.0, 1.0)
		var peak := MeshInstance3D.new()
		peak.mesh = Props.rock(i % 5)
		peak.position = Vector3(cos(a), 0, sin(a)) * (98.0 + 14.0 * (i % 3)) + Vector3.UP * 4.0
		peak.scale = Vector3(big * 1.25, big, big * 1.25)
		peak.rotation.y = i * 1.7
		peak.material_override = cliff()
		peak.extra_cull_margin = 80.0
		add_child(peak)
	# Des congères au bord de la route, laissant libres la porte et la place de la voiture.
	for i in 26:
		var x := -48.0 + 4.0 * i
		for z: float in [3.3, 9.9]:
			if z < 5.0 and x > -5.0 and x < 12.0 or z > 5.0 and absf(x) < 9.0:
				continue
			_heap(Vector3(x, 0, z + 0.4 * sin(i * 2.3)), Vector3(3.4 + sin(i), 0.8 + 0.3 * sin(i * 1.7), 1.3))


func _sheet(mesh: Mesh, at: Vector3, color: Color) -> void:
	var sheet := MeshInstance3D.new()
	sheet.mesh = mesh
	sheet.position = at
	sheet.material_override = Props.stone(color, 0.18)
	sheet.extra_cull_margin = 60.0
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)


func _heap(at: Vector3, size: Vector3) -> void:
	Props.part(self, "ball", at, size, SNOW).material_override = Props.stone(SNOW, 0.18)


## Lampadaires coiffés de neige, et guirlandes de couleur d'un côté à l'autre de la rue.
func _street() -> void:
	for i in 6:
		var x: float = [-26.0, -12.5, 13.5, 25.0, 38.0, -39.0][i]
		var tops: Array[Vector3] = []
		for z: float in [3.6, 9.4]:
			var foot := Vector3(x, 0, z)
			Props.turned(self, [Vector2(0.3, 0), Vector2(0.3, 0.12), Vector2(0.14, 0.32), Vector2(0.08, 0.55), Vector2(0.07, 3.1), Vector2(0.17, 3.2), Vector2(0.05, 3.3)], foot, IRON, 10)
			Props.part(self, "ball", foot + Vector3.UP * 3.52, Vector3(0.46, 0.5, 0.46), Color("ffdf94"), true)
			Props.turned(self, [Vector2(0.36, 3.7), Vector2(0.1, 3.95), Vector2(0, 4.0)], foot, IRON, 10)
			Props.part(self, "ball", foot + Vector3.UP * 3.88, Vector3(0.6, 0.26, 0.6), Color.WHITE)
			tops.append(foot + Vector3.UP * 3.35)
		if i in [1, 2, 3]:
			Props.lamp(self, tops[0] + Vector3(0, 0, 0.8), Color("ffc873"), 9.0, 1.3)
		var rope := PackedVector3Array()
		for k in 7:
			var t := k / 6.0
			rope.append(tops[0].lerp(tops[1], t) + Vector3.DOWN * 0.8 * sin(t * PI))
		Props.root(self, rope, 0.03, 0.03, IRON)
		for k in 9:
			var t := (k + 0.5) / 9.0
			Props.part(self, "ball", tops[0].lerp(tops[1], t) + Vector3.DOWN * (0.8 * sin(t * PI) + 0.12), Vector3(0.17, 0.24, 0.17), Color(BULBS[k % 5]), true)


static func cliff() -> Material:
	if not Props.palette.has("cliff"):
		var made := Props.material(Color("6f7fae")).duplicate() as ShaderMaterial
		made.set_shader_parameter("snow", 0.52)
		Props.palette["cliff"] = made
	return Props.palette["cliff"]


## Le panneau de la ville : à l'entrée, et le long de la route qui y mène (voyage.gd).
static func board(parent: Node3D, at: Vector3, turn: float, title: String, under: String, snow: bool) -> void:
	var sign := Node3D.new()
	parent.add_child(sign)
	sign.position = at
	sign.rotation.y = turn
	var oak := Color("8a5a38")
	for s: float in [-0.78, 0.78]:
		Props.part(sign, "drum", Vector3(s, 0.85, -0.05), Vector3(0.13, 1.7, 0.13), oak).material_override = Props.wood(oak)
		if snow:
			Props.part(sign, "ball", Vector3(s, 1.74, -0.05), Vector3(0.24, 0.17, 0.24), Color.WHITE)
	Props.part(sign, "box", Vector3(0, 1.24, 0), Vector3(1.86, 0.72, 0.09), Color("35586f")).material_override = Props.wood(Color("35586f"))
	for y: float in [0.89, 1.59]:
		Props.part(sign, "box", Vector3(0, y, 0.01), Vector3(1.94, 0.07, 0.12), Color("fff4d6"))
	if snow:
		Props.part(sign, "ball", Vector3(0.1, 1.66, 0), Vector3(1.7, 0.2, 0.3), Color.WHITE)
	Props.label(sign, title, Vector3(0, 1.34, 0.07), 0.158, Color("fff4d6")).outline_size = 0
	Props.label(sign, under, Vector3(0, 1.07, 0.07), 0.14, GOLD).outline_size = 0


## Un bonhomme de neige aux longues oreilles.
static func snow_rabbit(parent: Node3D, at: Vector3, turn: float, tall := 1.0) -> void:
	var made := Node3D.new()
	parent.add_child(made)
	made.scale = Vector3.ONE * tall
	made.position = at
	made.rotation.y = turn
	for one: Array in [[0.42, 1.15], [1.1, 0.78]]:
		Props.part(made, "ball", Vector3(0, one[0], 0), Vector3.ONE * one[1], Color.WHITE)
	for s: float in [-1.0, 1.0]:
		var ear := Props.part(made, "ball", Vector3(0.16 * s, 1.72, 0), Vector3(0.17, 0.72, 0.14), Color.WHITE)
		ear.rotation.z = -0.18 * s
		Props.part(made, "ball", Vector3(0.14 * s, 1.18, 0.35), Vector3.ONE * 0.09, Color("2b2230"))
		Props.root(made, [Vector3(0.45 * s, 0.72, 0.1), Vector3(0.72 * s, 0.95, 0.2), Vector3(0.88 * s, 1.18, 0.2)], 0.06, 0.03, Burrow.BARK)
	Props.turned(made, [Vector2(0.07, 0), Vector2(0, 0.34)], Vector3(0, 1.08, 0.36), Color("f08a35"), 8).rotation.x = PI / 2.0
	Props.part(made, "drum", Vector3(0, 0.8, 0), Vector3(0.74, 0.16, 0.74), Color("d3423f"))
	Props.part(made, "box", Vector3(0.2, 0.6, 0.36), Vector3(0.16, 0.42, 0.06), Color("d3423f")).rotation.x = -0.15


## Le clocher : une ville, pas un hameau.
func _belfry(at: Vector3) -> void:
	var wall := Color("8f8796")
	Props.turned(self, [Vector2(2.3, 0), Vector2(2.2, 0.8), Vector2(1.9, 1.0), Vector2(1.75, 9.0), Vector2(2.15, 9.3), Vector2(2.15, 9.7), Vector2(1.7, 9.7), Vector2(1.7, 12.0), Vector2(2.3, 12.1)], at, wall, 12).material_override = Props.stone(wall)
	Props.turned(self, [Vector2(2.6, 12.0), Vector2(2.5, 12.3), Vector2(1.5, 14.0), Vector2(0.5, 17.2), Vector2(0, 18.0)], at, SNOW, 12)
	Props.part(self, "ball", at + Vector3.UP * 18.1, Vector3.ONE * 0.5, GOLD, true)
	Props.part(self, "drum", at + Vector3(0, 7.4, 1.78), Vector3(2.3, 0.16, 2.3), GOLD).rotation.x = PI / 2.0
	Props.part(self, "drum", at + Vector3(0, 7.4, 1.86), Vector3(2.0, 0.1, 2.0), Color("ffe9b0"), true).rotation.x = PI / 2.0
	# Dix heures et demie, l'heure de la scène.
	for hand: Array in [[0.5, 0.79], [0.8, PI]]:
		var way := Vector3(-sin(hand[1]), cos(hand[1]), 0)
		Props.part(self, "box", at + Vector3(0, 7.4, 1.95) + way * hand[0] * 0.5, Vector3(0.12, hand[0], 0.04), Color("3b2320")).rotation.z = hand[1]
	for x: float in [-0.8, 0.8]:
		Props.part(self, "box", at + Vector3(x, 10.9, 1.62), Vector3(0.7, 1.5, 0.2), Color("ffcf73"), true)
	for y: float in [2.4, 4.6]:
		Props.part(self, "box", at + Vector3(0, y, 1.86), Vector3(0.5, 0.9, 0.12), Color("ffcf73"), true)


## Le lac gelé, un trou dans la glace, et quelqu'un qui a laissé sa canne : ici aussi, on pêche.
func _pond(at: Vector3) -> void:
	Props.part(self, "drum", at, Vector3(17, 0.06, 10), DEEP)
	Props.part(self, "drum", at + Vector3.UP * 0.02, Vector3(15.8, 0.06, 9.0), ICE).material_override = Props.stone(ICE)
	var hole := at + Vector3(-1.5, 0.05, 1.6)
	Props.part(self, "drum", hole, Vector3(1.6, 0.06, 1.3), Color("e7f4fc"))
	Props.part(self, "drum", hole + Vector3.UP * 0.02, Vector3(1.2, 0.06, 0.95), Color("20406b"))
	Props.part(self, "drum", hole + Vector3(1.5, 0.3, -0.2), Vector3(0.7, 0.6, 0.7), Burrow.PLANK)
	Props.root(self, [hole + Vector3(1.2, 0.5, 0), hole + Vector3(0.6, 1.2, 0), hole + Vector3(0.05, 1.5, 0)], 0.06, 0.03, Burrow.BARK)
	Props.part(self, "box", hole + Vector3(0.05, 0.75, 0), Vector3(0.015, 1.5, 0.015), Color("fff4d6"))


## Des sapins chargés de neige : épars entre les terriers, serrés au loin.
func _woods() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for i in 120:
		var a := dice.randf() * TAU
		var spot := Vector3(cos(a), 0, sin(a)) * dice.randf_range(13.0, 78.0)
		# Ni sur la route, ni dans un terrier, ni entre la caméra et la porte.
		var blocked := absf(spot.z - 6.4) < 5.5 or absf(spot.x) < 13.0 and spot.z > 0.0 or spot.distance_to(Vector3(17.5, 0, -20)) < 10.5 or spot.distance_to(Vector3(9.5, 0, -25)) < 5.0 or spot.distance_to(CASINO) < 11.0
		for one: Array in HOMES:
			blocked = blocked or spot.distance_to(one[0]) < 7.0
		if blocked:
			continue
		var pine := PineTree.new()
		add_child(pine)
		pine.position = spot
		pine.rotation.y = i * 2.4
		pine.scale = Vector3.ONE * dice.randf_range(0.9, 1.7)
		whiten(pine)


## Le même sapin, chargé de neige.
static func whiten(pine: PineTree) -> void:
	var body: MeshInstance3D = pine.get_child(0)
	for s in body.mesh.get_surface_count():
		var key := "sapin%d" % s
		if not Props.palette.has(key):
			var coat := body.get_surface_override_material(s).duplicate() as ShaderMaterial
			coat.set_shader_parameter("snow", 0.4)
			coat.set_shader_parameter("see_through", false)
			Props.palette[key] = coat
		body.set_surface_override_material(s, Props.palette[key])


static func snowfall(parent: Node3D, at: Vector3, reach: Vector3, count: int) -> CPUParticles3D:
	var flakes := CPUParticles3D.new()
	flakes.amount = count
	flakes.lifetime = 9.0
	flakes.preprocess = 9.0
	flakes.position = at
	flakes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flakes.emission_box_extents = reach
	flakes.direction = Vector3(0.4, -1, 0.1)
	flakes.spread = 14.0
	flakes.gravity = Vector3.ZERO
	flakes.initial_velocity_min = 1.2
	flakes.initial_velocity_max = 1.9
	var flake := BoxMesh.new()
	flake.size = Vector3.ONE * 0.07
	flake.material = Props.material(Color("dfe9fb"), true)
	flakes.mesh = flake
	flakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(flakes)
	return flakes
