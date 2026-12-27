class_name ScarabTown
extends Node3D
## Scarabourg, le village des scarabées, à l'arrivée sur le plateau du volcan : trois maisons en carapace, la coquille
## d'œuf du vieux Scarabosse, la forge de Scarabraise, l'arche et les lampadaires. Modèles : tools/scarabourg.py.
## Les habitants sont posés dans le monde, à côté : le guidage et le journal des quêtes les y cherchent par leur nom.

const NAME := "Scarabourg"
const HOUSES := [[preload("res://assets/models/maison_scarabee_a.glb"), Vector2(58.6, 71.6), Vector2(65, 76)],
	[preload("res://assets/models/maison_scarabee_b.glb"), Vector2(80.0, 72.6), Vector2(75, 79)],
	[preload("res://assets/models/maison_scarabee_c.glb"), Vector2(81.2, 86.0), Vector2(73.5, 85.5)]]
const SHACK := Vector2(57.6, 102.8)
## La forge ouvre sur la place, à l'ouest.
const FORGE := Vector2(78.2, 95.2)
const FORGE_SIZE := 1.3
const ARCH := Vector2(57.4, 82.4)
const LAMPS := [Vector2(62.4, 78.6), Vector2(70.6, 80.6), Vector2(66.2, 91.6), Vector2(72.4, 99.6)]
## Hauteur des cheminées, dans le repère de chaque modèle.
const FLUES := [Vector3(1.17, 4.1, 1.05), Vector3(1.17, 4.1, 1.05), Vector3(1.17, 4.1, 1.05)]

var world: Node3D
var _fire: OmniLight3D
var _clock := 0.0


func plant(w: Node3D) -> void:
	name = "ScarabTown"
	world = w
	w.add_child(self)
	var flues: Array[Vector3] = []
	for i in HOUSES.size():
		var home := stand(self, HOUSES[i][0], HOUSES[i][1], toward(HOUSES[i][1], HOUSES[i][2]))
		Props.pillar(home, Vector3.ZERO, 2.35, 5.0)
		home.add_child(_shade(6.4))
		flues.append(home.to_global(FLUES[i]))
	var shack := stand(self, preload("res://assets/models/cabane_scarabosse.glb"), SHACK, toward(SHACK, Vector2(63, 97)))
	Props.pillar(shack, Vector3.ZERO, 2.2, 5.0)
	shack.add_child(_shade(6.0))
	flues.append(shack.to_global(Vector3(1.55, 3.9, 2.2)))
	_smithy(flues)
	_arch()
	for at: Vector2 in LAMPS:
		var post := stand(self, preload("res://assets/models/lampe_scarabee.glb"), at, toward(at, Volcano.TOWN))
		Props.pillar(post, Vector3.ZERO, 0.25, 2.8)
		Props.lamp(post, Vector3(0, 2.1, -0.85), Color("ffb45e"), 7.0, 1.3)
	w.volcano._puffs("Chimneys", 40, {"period": 4.6, "rise": 4.2, "drift": 0.5, "wind": Vector2(-1.8, -0.7), "sizes": Vector2(0.35, 1.7),
		"young": Color(0.93, 0.90, 0.92, 0.8), "old": Color(0.80, 0.77, 0.82, 0.3)},
		func(dice: RandomNumberGenerator) -> Vector3: return flues[dice.randi() % flues.size()])
	Scarabienvenue.new().plant(w)
	Scarabosse.new().plant(w)


## Un modèle du village, posé au sol et cerné comme le reste du décor.
static func stand(parent: Node3D, look: PackedScene, at: Vector2, facing: float, size := 1.0) -> Node3D:
	var world_: Node3D = parent.get_tree().get_first_node_in_group("world")
	var made := Node3D.new()
	parent.add_child(made)
	world_._place_on_ground(made, at.x, at.y)
	made.rotation.y = facing
	var model: Node3D = look.instantiate()
	model.scale = Vector3.ONE * size
	made.add_child(model)
	Toon.apply(model)
	Toon.outline(model)
	return made


## Le tour à donner à ce qui regarde vers son -Z, pour qu'il regarde « at ».
static func toward(from: Vector2, at: Vector2) -> float:
	return atan2(from.x - at.x, from.y - at.y)


static func _shade(wide: float) -> MeshInstance3D:
	var blob := Toon.blob_shadow(wide)
	blob.position.y = 0.04
	return blob


func _smithy(flues: Array[Vector3]) -> void:
	var facing := toward(FORGE, Vector2(70.0, 91.0))
	var forge := stand(self, preload("res://assets/models/forge.glb"), FORGE, facing, FORGE_SIZE)
	forge.name = "Forge"
	forge.add_child(_shade(10.0))
	var solid := func(x: float, z: float, r: float, tall: float): Props.pillar(forge, Vector3(x, 0, z) * FORGE_SIZE, r * FORGE_SIZE, tall)
	for x: float in [-2.55, 2.55]:
		for z: float in [-2.0, 2.0]:
			solid.call(x, z, 0.45, 4.0)
	# Le four, l'enclume, le tonneau, le soufflet, le lit de charbon et le râtelier.
	solid.call(0.0, 1.45, 1.05, 4.0)
	solid.call(0.0, -0.62, 0.42, 1.2)
	solid.call(-2.05, -0.45, 0.48, 1.1)
	solid.call(-1.75, 1.5, 0.5, 1.4)
	solid.call(1.72, 1.35, 0.62, 0.7)
	for z: float in [-0.2, -0.8, -1.4]:
		solid.call(2.35, z, 0.22, 2.0)
	_fire = Props.lamp(forge, Vector3(0, 1.5, -0.4) * FORGE_SIZE, Color("ff9a45"), 9.0, 2.4)
	flues.append(forge.to_global(Vector3(0, 5.5, 1.45) * FORGE_SIZE))
	flues.append(flues[-1])
	var smith := forge.to_global(Vector3(-0.12, 0, 0.16) * FORGE_SIZE)
	Scarabraise.new().plant(world, Vector2(smith.x, smith.z), facing)
	# Ses pieds sont sur les dalles.
	world.get_node("Scarabraise").position.y = forge.position.y + 0.07 * FORGE_SIZE


## L'arche, en haut de la montée : deux mandibules, et le nom du village entre les deux.
func _arch() -> void:
	var gate := stand(self, preload("res://assets/models/arche_scarabourg.glb"), ARCH, toward(ARCH, Vector2(47, 84.4)))
	for x: float in [-3.1, 3.1]:
		Props.pillar(gate, Vector3(x, 0, 0), 0.6, 3.0)
	for side: float in [-1.0, 1.0]:
		var sign := Props.label(gate, NAME, Vector3(0, 3.33, -0.13 * side), 0.44, Color("fff4d8"))
		sign.rotation.y = PI if side > 0.0 else 0.0
		sign.double_sided = false


## Le feu de la forge vacille.
func _process(delta: float) -> void:
	_clock += delta
	if _fire and Game.motion:
		_fire.light_energy = 2.4 + 0.3 * sin(_clock * 9.0) + 0.22 * sin(_clock * 14.3)
