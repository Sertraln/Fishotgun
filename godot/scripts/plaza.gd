class_name Plaza
extends Node3D
## La place du village, entre la boutique, le casino et l'arrêt de bus : une esplanade ronde pavée
## (Trails.PAVED), sa fontaine au poisson d'or, des bancs, des lampadaires et des fanions.
## Le bus de la scène de fin passe à l'est de la fontaine : rien de solide de ce côté-là.

const SPOT := Vector3(-22.4, 0, 3.6)
const RADIUS := 8.0
const STONE := Color("a9a4ad")
const PALE := Color("c4bec2")
const GOLD := Room.GOLD
const IRON := Color("3a3550")
const LEAF := Color("5fa04c")
## Lampadaires, en angle autour de la fontaine ; les fanions vont de l'un à l'autre, deux par deux.
const LAMPS := [2.35, 3.48, 5.85, 0.62]

var world: Node3D


func plant(w: Node3D, decor: Node3D) -> void:
	world = w
	name = "Plaza"
	w.add_child(self)
	global_position = w._nearest_land(SPOT)
	_fountain()
	for a: float in [1.2, 1.95, 3.05]:
		_bench(a, decor)
	for a: float in LAMPS:
		_lamp_post(_around(a, RADIUS - 0.7))
	_bunting(LAMPS[0], LAMPS[1])
	_bunting(LAMPS[2], LAMPS[3] + TAU)
	for a: float in [2.65, 3.2, 6.13, 0.3]:
		_flowers(_around(a, RADIUS - 0.9))
	_signpost(Vector3(-4.0, 0, -5.4))


## Un point de la place : angle depuis l'est, dans le sens des aiguilles d'une montre vu du ciel.
func _around(a: float, reach: float) -> Vector3:
	return Vector3(cos(a), 0, sin(a)) * reach


func _stone(node: MeshInstance3D, color: Color) -> MeshInstance3D:
	node.material_override = Props.stone(color)
	return node


func _fountain() -> void:
	Props.pillar(self, Vector3.ZERO, 1.95, 0.75)
	Props.pillar(self, Vector3.ZERO, 0.45, 3.4)
	_stone(Props.turned(self, [Vector2(2.35, 0), Vector2(2.35, 0.14), Vector2(1.95, 0.16), Vector2(1.9, 0.5), Vector2(2.05, 0.58), Vector2(2.05, 0.74), Vector2(1.7, 0.74), Vector2(1.66, 0.3)], Vector3.ZERO, STONE, 24), STONE)
	Props.turned(self, [Vector2(1.72, 0.56), Vector2(0, 0.56)], Vector3.ZERO, Color("4fa9d6"), 24).material_override = Props.material(Color("58b4dc"), true)
	_stone(Props.turned(self, [Vector2(0.52, 0.2), Vector2(0.36, 0.7), Vector2(0.3, 1.5), Vector2(0.5, 1.75), Vector2(1.0, 1.95), Vector2(1.08, 2.12), Vector2(0.86, 2.12), Vector2(0.8, 1.98)], Vector3.ZERO, PALE, 20), PALE)
	Props.turned(self, [Vector2(0.9, 2.05), Vector2(0, 2.05)], Vector3.ZERO, Color.WHITE, 20).material_override = Props.material(Color("7cc9e8"), true)
	_stone(Props.turned(self, [Vector2(0.34, 2.0), Vector2(0.26, 2.3), Vector2(0.4, 2.42), Vector2(0, 2.46)], Vector3.ZERO, PALE, 14), PALE)
	# Les jets : de la bouche du poisson, et de la vasque au bassin.
	var fish := _golden_fish(Vector3(0, 2.5, 0))
	_jet(fish.transform * Vector3(0.9, -0.05, 0), fish.basis.x, 2.0, 26, 0.0)
	for i in 6:
		var a := TAU * i / 6.0 + 0.4
		_jet(_around(a, 1.04) + Vector3.UP * 2.1, _around(a, 0.8) + Vector3.UP * 0.35, 0.75, 11, i * 0.3)
	Don.puffs(self, 12, Color(0.93, 0.98, 1.0, 0.5), {"period": 1.3, "rise": 0.22, "drift": 0.12, "sizes": Vector2(0.12, 0.34)}, Vector3(1.42, 0, 1.42)).position.y = 0.62
	var plaque := Vector3(0, 0.42, 2.04)
	Props.part(self, "box", plaque, Vector3(1.1, 0.42, 0.1), GOLD).rotation.x = -0.12
	Props.part(self, "box", plaque + Vector3(0, 0, 0.03), Vector3(0.98, 0.32, 0.08), Color("5b3a1c")).rotation.x = -0.12
	Props.label(self, "LA FONTAINE", plaque + Vector3(0, 0.0, 0.1), 0.115, GOLD).outline_size = 0
	var read := Interactable.new()
	read.name = "Plaque"
	read.prompt = "[E]   Lire la plaque"
	read.radius = 1.3
	add_child(read)
	read.position = plaque + Vector3(0, 0.3, 0.9)
	read.interacted.connect(func(_by): Dialogue.say("La fontaine", [
		"« Offerte au village par un généreux ami. »",
		"Le nom, en dessous, a été gratté. Le poisson, lui, a l'air très content de lui."]))


## Un poisson d'or qui saute, coiffé comme son donateur.
func _golden_fish(at: Vector3) -> Node3D:
	var fish := Node3D.new()
	add_child(fish)
	fish.position = at + Vector3(0, 0.62, 0)
	fish.rotation = Vector3(0, -0.5, 0.95)
	var deep := Color("d98f2b")
	Props.part(fish, "ball", Vector3.ZERO, Vector3(1.5, 0.82, 0.6), GOLD)
	Props.part(fish, "ball", Vector3(0.42, 0.02, 0), Vector3(0.8, 0.74, 0.62), Color("ffd27a"))
	Props.part(fish, "ball", Vector3(0.78, -0.06, 0), Vector3(0.2, 0.3, 0.3), deep)
	for s: float in [-1.0, 1.0]:
		Props.part(fish, "ball", Vector3(0.5, 0.14, 0.27 * s), Vector3(0.2, 0.22, 0.1), Color("fff6dc"))
		Props.part(fish, "ball", Vector3(0.53, 0.14, 0.31 * s), Vector3(0.1, 0.13, 0.06), Color("3b2320"))
		Props.part(fish, "ball", Vector3(0.05, -0.16, 0.33 * s), Vector3(0.42, 0.2, 0.08), deep).rotation = Vector3(0.4 * s, 0, 0.5)
		Props.part(fish, "ball", Vector3(-0.92, 0.2 * s, 0), Vector3(0.56, 0.24, 0.12), deep).rotation.z = -0.7 * s
	Props.part(fish, "ball", Vector3(-0.1, 0.44, 0), Vector3(0.7, 0.32, 0.1), deep).rotation.z = 0.12
	for i in 6:
		Props.part(fish, "ball", Vector3(-0.42 + 0.17 * (i % 3), 0.1 - 0.2 * (i / 3), 0.27), Vector3(0.13, 0.13, 0.05), deep)
	var hat := Node3D.new()
	fish.add_child(hat)
	hat.position = Vector3(0.46, 0.36, 0)
	hat.rotation.z = -0.55
	Props.part(hat, "drum", Vector3.ZERO, Vector3(0.62, 0.05, 0.62), deep)
	Props.part(hat, "drum", Vector3.UP * 0.2, Vector3(0.38, 0.4, 0.38), GOLD)
	Props.part(hat, "drum", Vector3.UP * 0.08, Vector3(0.4, 0.08, 0.4), Color("fff0c4"))
	return fish


## Un filet d'eau en grosses gouttes, qui retombe.
func _jet(at: Vector3, way: Vector3, speed: float, count: int, late: float) -> void:
	var water := CPUParticles3D.new()
	water.amount = count
	water.lifetime = 0.95 if speed > 1.0 else 0.62
	water.preprocess = 1.0 + late
	water.position = at
	water.direction = way
	water.spread = 4.0
	water.initial_velocity_min = speed * 0.95
	water.initial_velocity_max = speed * 1.05
	water.gravity = Vector3(0, -8.0, 0)
	var drop := BoxMesh.new()
	drop.size = Vector3.ONE * 0.11
	drop.material = Props.material(Color("d2f1fb"), true)
	water.mesh = drop
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


## Banc de bois tourné vers la fontaine.
func _bench(a: float, decor: Node3D) -> void:
	var bench := Node3D.new()
	add_child(bench)
	bench.position = _around(a, 5.0)
	bench.rotation.y = -a - PI / 2.0
	Props.solid(bench, Vector3(0, 0.3, 0), Vector3(1.9, 0.6, 0.7))
	for z: float in [-0.2, 0.02, 0.24]:
		Props.part(bench, "box", Vector3(0, 0.46, z), Vector3(1.9, 0.08, 0.19), Color("c78d55")).material_override = Props.wood(Color("c78d55"))
	for y: float in [0.76, 0.98]:
		Props.part(bench, "box", Vector3(0, y, 0.38 + (y - 0.7) * 0.2), Vector3(1.9, 0.17, 0.07), Color("c78d55")).material_override = Props.wood(Color("c78d55"))
	for s: float in [-1.0, 1.0]:
		Props.root(bench, [Vector3(0.78 * s, 0.0, -0.26), Vector3(0.78 * s, 0.42, -0.22), Vector3(0.78 * s, 0.44, 0.3), Vector3(0.78 * s, 1.1, 0.48)], 0.09, 0.07, IRON)
		Props.root(bench, [Vector3(0.78 * s, 0.0, 0.4), Vector3(0.78 * s, 0.42, 0.28)], 0.09, 0.08, IRON)
	var shadow := Toon.blob_shadow(2.2)
	shadow.position.y = 0.04
	bench.add_child(shadow)
	decor._seat(bench, Vector3(0, 0.5, 0), Vector3.FORWARD, 1.1)


func _lamp_post(at: Vector3) -> void:
	Props.pillar(self, at, 0.2, 3.0)
	Props.turned(self, [Vector2(0.3, 0), Vector2(0.3, 0.12), Vector2(0.16, 0.3), Vector2(0.08, 0.5), Vector2(0.07, 2.75), Vector2(0.16, 2.85), Vector2(0.05, 2.95)], at, IRON, 12)
	Props.part(self, "ball", at + Vector3.UP * 3.16, Vector3(0.44, 0.5, 0.44), Color("ffe09a"), true)
	Props.turned(self, [Vector2(0.34, 3.36), Vector2(0.3, 3.44), Vector2(0.08, 3.58), Vector2(0.06, 3.7), Vector2(0, 3.74)], at, IRON, 12)
	Props.lamp(self, at + Vector3.UP * 2.7, Color("ffca7a"), 6.0, 1.0)


func _bunting(from: float, to: float) -> void:
	var a := _around(from, RADIUS - 0.7) + Vector3.UP * 2.9
	var b := _around(to, RADIUS - 0.7) + Vector3.UP * 2.9
	var rope := PackedVector3Array()
	for i in 7:
		var t := i / 6.0
		rope.append(a.lerp(b, t) + Vector3.DOWN * 0.75 * sin(t * PI))
	Props.root(self, rope, 0.035, 0.035, Color("fff0d2"))
	var flat := atan2(-(b.z - a.z), b.x - a.x)
	for i in 13:
		var t := (i + 0.5) / 13.0
		var flag := Props.part(self, "box", a.lerp(b, t) + Vector3.DOWN * (0.75 * sin(t * PI) + 0.17), Vector3(0.24, 0.24, 0.025), Den.KIDS[i % 4][1])
		flag.rotation = Vector3(0, flat, PI / 4.0)


## Un tonneau scié, débordant de fleurs.
func _flowers(at: Vector3) -> void:
	Props.pillar(self, at, 0.55, 0.8)
	Props.turned(self, [Vector2(0.5, 0), Vector2(0.6, 0.28), Vector2(0.56, 0.52), Vector2(0.46, 0.52)], at, Color("9a6238"), 16).material_override = Props.wood(Color("9a6238"))
	Props.part(self, "drum", at + Vector3.UP * 0.3, Vector3(1.23, 0.08, 1.23), IRON)
	var bush := Props.part(self, "ball", at + Vector3.UP * 0.55, Vector3(1.1, 0.62, 1.1), LEAF)
	bush.material_override = Props.stone(LEAF)
	for i in 9:
		var a := i * 2.4
		var r := 0.16 + 0.036 * i
		var bloom := at + Vector3(cos(a) * r, 0.86 - r * 0.42, sin(a) * r)
		Props.part(self, "ball", bloom, Vector3(0.2, 0.14, 0.2), [Color("f79ab4"), Color("fff4d6"), Color("ffd35e"), Color("e8692c")][i % 4])
		Props.part(self, "ball", bloom + Vector3.UP * 0.05, Vector3.ONE * 0.08, Color("fff0a8") if i % 4 != 1 else Color("e39a34"))


## Trois flèches de bois, la pointe du bon côté.
func _signpost(at: Vector3) -> void:
	Props.pillar(self, at, 0.18, 2.4)
	Props.part(self, "drum", at + Vector3.UP * 1.3, Vector3(0.17, 2.6, 0.17), Color("8a5a38")).material_override = Props.wood(Color("8a5a38"))
	Props.part(self, "ball", at + Vector3.UP * 2.62, Vector3.ONE * 0.26, GOLD)
	for one: Array in [["Casino", 2.26, 1.0, 0.06, Color("8a5fb8")], ["Boutique", 1.80, -1.0, -0.05, Color("c78d55")], ["Terrier", 1.34, -1.0, 0.04, Color("c65a3c")]]:
		var arm := Node3D.new()
		add_child(arm)
		arm.position = at + Vector3(0.12 * one[2], one[1], 0.12)
		arm.rotation.z = one[3]
		var wood := Props.wood(one[4])
		Props.part(arm, "box", Vector3(0.12 * one[2], 0, 0), Vector3(1.24, 0.36, 0.08), one[4]).material_override = wood
		Props.part(arm, "box", Vector3(0.74 * one[2], 0, 0), Vector3(0.256, 0.256, 0.078), one[4]).material_override = wood
		arm.get_child(-1).rotation.z = PI / 4.0
		Props.label(arm, one[0], Vector3(0.14 * one[2], 0, 0.06), 0.27, Color("fff4d6"))
