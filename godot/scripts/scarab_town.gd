class_name ScarabTown
extends Node3D
## Scarabourg, le village des scarabées, à l'arrivée sur le plateau du volcan : une place ronde autour du brasier, trois
## maisons en carapace, la ruine du vieux Scarabosse, la forge de Scarabraise, l'arche et les lanternes. Tout regarde la
## place, et les chemins en partent en étoile (tools/bake_paths.gd). Modèles : tools/scarabourg.py.
## Les habitants sont posés dans le monde, à côté : le guidage et le journal des quêtes les y cherchent par leur nom.

const NAME := "Scarabourg"
const PLAZA := Volcano.TOWN_PLAZA
const HOUSES := [[preload("res://assets/models/maison_scarabee_a.glb"), Vector2(58.8, 74.2)],
	[preload("res://assets/models/maison_scarabee_b.glb"), Vector2(78.0, 74.0)],
	[preload("res://assets/models/maison_scarabee_c.glb"), Vector2(82.4, 88.6)]]
const SHACK := Vector2(56.6, 98.4)
const FORGE := Vector2(76.6, 99.4)
const FORGE_SIZE := 1.3
const SMITHY := preload("res://assets/models/forge.glb")
## L'enclume, dans le repère du modèle.
const ANVIL := Vector3(0.42, 0, -0.66)
const ARCH := Vector2(56.0, 83)
const LAMPS := [Vector2(64.6, 78.2), Vector2(71.6, 77.9), Vector2(77.4, 91.6), Vector2(69.6, 96.6), Vector2(59.9, 90.6)]
## Le haut des cheminées, dans le repère de chaque modèle.
const FLUE := Vector3(1.05, 4.3, 1.15)

var world: Node3D
var _fire: OmniLight3D
## Les lampes que la lave nourrit, et leur force.
var _lamps := {}
var _pools := {}
var _clock := 0.0


func plant(w: Node3D) -> void:
	name = "ScarabTown"
	world = w
	w.add_child(self)
	var flues: Array[Vector3] = []
	for one: Array in HOUSES:
		var home := stand(self, one[0], one[1], Props.toward(one[1], PLAZA), 1.0, true)
		home.add_child(_shade(6.4))
		flues.append(home.to_global(FLUE))
	var shack := stand(self, preload("res://assets/models/cabane_scarabosse.glb"), SHACK, Props.toward(SHACK, PLAZA), 1.0, true)
	shack.add_child(_shade(6.0))
	flues.append(shack.to_global(Vector3(-1.13, 4.2, 1.15)))
	_smithy(flues)
	_arch()
	var hearth := stand(self, preload("res://assets/models/brasier.glb"), PLAZA, 0.0, 1.0, true)
	_lamps[Props.lamp(hearth, Vector3(0, 1.6, 0), Color("ff9a45"), 9.0, 1.6)] = 1.6
	hearth.add_child(_warmth(9.0, 0.7))
	for at: Vector2 in LAMPS:
		var post := stand(self, preload("res://assets/models/lampe_scarabee.glb"), at, Props.toward(at, PLAZA))
		Props.pillar(post, Vector3.ZERO, 0.3, 2.8)
		_lamps[Props.lamp(post, Vector3(0, 2.1, -1.02), Color("ffb45e"), 7.0, 1.3)] = 1.3
		var pool := _warmth(4.6, 0.5)
		pool.position.z = -1.02
		post.add_child(pool)
	w.volcano._puffs("Chimneys", 40, {"period": 4.6, "rise": 4.2, "drift": 0.5, "wind": Vector2(-1.8, -0.7), "sizes": Vector2(0.35, 1.7),
		"young": Color(0.93, 0.90, 0.92, 0.8), "old": Color(0.80, 0.77, 0.82, 0.3)},
		func(dice: RandomNumberGenerator) -> Vector3: return flues[dice.randi() % flues.size()])
	Scarabienvenue.new().plant(w)
	Scarabosse.new().plant(w)


## Un modèle du village, posé au sol et cerné comme le reste du décor. « solid » : on bute sur sa forme exacte.
static func stand(parent: Node3D, look: PackedScene, at: Vector2, facing: float, size := 1.0, solid := false) -> Node3D:
	var world_: Node3D = parent.get_tree().get_first_node_in_group("world")
	var made := Node3D.new()
	parent.add_child(made)
	world_._place_on_ground(made, at.x, at.y)
	made.rotation.y = facing
	var model: Node3D = look.instantiate()
	model.scale = Vector3.ONE * size
	made.add_child(model)
	Toon.apply(model)
	# Toute la lueur du village vient de la lave ; la forge garde sa braise.
	Toon.glow(model, look != SMITHY)
	Toon.melt(model)
	Toon.outline(model)
	if solid:
		Props.cast(made, model)
	return made


static func _shade(wide: float) -> MeshInstance3D:
	var blob := Toon.blob_shadow(wide)
	blob.position.y = 0.04
	return blob


## Le rond de lumière chaude au sol, qui baisse avec la lave.
func _warmth(wide: float, strength: float) -> MeshInstance3D:
	var disc := Props.glow(wide, strength)
	_pools[disc.material_override] = strength
	return disc


func _smithy(flues: Array[Vector3]) -> void:
	var facing := Props.toward(FORGE, PLAZA)
	var forge := stand(self, SMITHY, FORGE, facing, FORGE_SIZE, true)
	forge.name = "Forge"
	forge.add_child(_shade(10.0))
	_fire = Props.lamp(forge, Vector3(0, 1.5, -0.4) * FORGE_SIZE, Color("ff9a45"), 9.0, 2.4)
	flues.append(forge.to_global(Vector3(0, 5.6, 1.55) * FORGE_SIZE))
	flues.append(flues[-1])
	# Son marteau, à bout de bras, retombe au milieu de l'enclume.
	var smith := forge.to_global(ANVIL * FORGE_SIZE - Scarabraise.REACH)
	Scarabraise.new().plant(world, Vector2(smith.x, smith.z), facing)
	# Ses pieds sont sur les dalles.
	world.get_node("Scarabraise").position.y = forge.position.y + 0.07 * FORGE_SIZE


## L'arche, en haut de la montée : deux grandes cornes, et le nom du village entre les deux.
func _arch() -> void:
	var gate := stand(self, preload("res://assets/models/arche_scarabourg.glb"), ARCH, Props.toward(ARCH, Vector2(47, 84.4)), 1.0, true)
	for side: float in [-1.0, 1.0]:
		var sign := Props.label(gate, NAME, Vector3(0, 3.32, -0.10 * side), 0.54, Color("fff4d8"))
		sign.rotation.y = PI if side > 0.0 else 0.0
		sign.double_sided = false


## Le feu de la forge vacille ; les lampes suivent la lave.
func _process(delta: float) -> void:
	_clock += delta
	for one: OmniLight3D in _lamps if world.cendres else {}:
		one.light_energy = _lamps[one] * (1.0 - 0.65 * world.cendres.foul)
	for one: ShaderMaterial in _pools if world.cendres else {}:
		one.set_shader_parameter("strength", _pools[one] * (1.0 - 0.65 * world.cendres.foul))
	if _fire and Game.motion:
		_fire.light_energy = 2.4 + 0.3 * sin(_clock * 9.0) + 0.22 * sin(_clock * 14.3)
