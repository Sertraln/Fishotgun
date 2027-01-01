class_name Habitant
extends Scarab
## Un habitant de Pingouville, de Byzzance, de Sablé-les-Dunes ou de Taupinambour. Ce qu'il dit dépend de l'histoire de sa
## zone (conte.gd). Modèles : tools/habitants.py, et tools/famille.py pour Romarin.

## Par modèle : hauteur de la bulle, voix, famille.
const LOOKS := {
	"pingouverneur": [2.75, 0.72, "pingouin"],
	"pingrincheux": [2.35, 0.86, "pingouin"],
	"pinglagla": [2.45, 1.32, "pingouin"],
	"pingouaille": [2.5, 1.12, "pingouin"],
	"portemanteau": [2.9, 0.62, "pingouin"],
	"ouvriere": [2.55, 1.35, "abeille"],
	"deleguee": [2.55, 1.18, "abeille"],
	"reine": [2.9, 0.95, "abeille"],
	"scorpoete": [2.3, 0.88, "scorpion"],
	"scorpionniere": [2.25, 0.66, "scorpion"],
	"scorpiment": [2.3, 1.08, "scorpion"],
	"taupe_chef": [2.3, 0.74, "taupe"],
	"taupe_forge": [2.3, 0.9, "taupe"],
	"taupe": [2.3, 1.2, "taupe"],
	"taupe_dort": [2.3, 0.8, "taupe"],
	"taupe_portiere": [2.45, 0.82, "taupe"],
	"romarin": [2.35, 1.25, "lapin"],
	"papy": [2.35, 0.7, "lapin"],
	"gibelotte": [2.35, 1.1, "lapin"],
	"papa": [2.35, 1.0, "lapin"],
	"maman": [2.35, 1.2, "lapin"],
	"scarabarre": [2.9, 0.8, "scarabee"],
	"scarabraise": [3.0, 0.55, "scarabee"],
}

## L'histoire dont il fait partie, et son modèle.
var tale: Node3D
var look := ""
## Il dort, posé sur son banc.
var nap := false
## La patte tendue vers une tête, de 0 à 1 (portes.gd).
var reach := 0.0
var _alive: Alive
var _anim: AnimationPlayer
var _wing: Array[Node3D] = []


static func give(of: Node3D, model: String, called: String, at: Vector2, toward: Vector2, size := 1.0) -> Habitant:
	var made := Habitant.new()
	var one: Array = LOOKS[model]
	made.tale = of
	made.look = model
	made.name = model.to_pascal_case() if not of.world.has_node(model.to_pascal_case()) else model.to_pascal_case() + str(at.x).validate_node_name()
	made.title = called
	made.pitch = one[1]
	var scene: PackedScene = load("res://assets/models/%s.glb" % model)
	if one[2] == "lapin":
		made._rabbit(of.world, scene, at, Props.toward(at, toward), one[0])
	else:
		made.settle(of.world, scene, at, Props.toward(at, toward), one[0] * size, size)
	for mesh: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
		mesh.visibility_range_end = 130.0
	return made


## Romarin est un lapin : il a le squelette, les animations et le visage de la famille.
func _rabbit(w: Node3D, scene: PackedScene, at: Vector2, facing: float, tall: float) -> void:
	world = w
	w.add_child(self)
	w._place_on_ground(self, at.x, at.y)
	rotation.y = facing
	_model = scene.instantiate()
	add_child(_model)
	Toon.apply(_model)
	Toon.as_character(_model)
	Toon.outline(_model)
	_anim = _model.find_children("*", "AnimationPlayer", true, false)[0]
	for move: String in ["reste", "walk"]:
		_anim.get_animation(move).loop_mode = Animation.LOOP_LINEAR
	_anim.play("reste")
	var shadow := Toon.blob_shadow(1.1)
	add_child(shadow)
	shadow.position.y = 0.04
	Props.pillar(self, Vector3.ZERO, 0.42, 1.7)
	_alive = Alive.give(_model, "romarin", [title])
	_actor = Attention.give(self, w, tall, func(turn: Vector3): _alive.tilt = turn, Callable(), name)
	_listen(3.4)


func _process(delta: float) -> void:
	if _alive:
		_clock += delta
		return
	super(delta)
	if nap:
		_model.position.y = 0.46
		_head.rotation = Vector3(0.45, 0, 0.12 + 0.03 * sin(_clock * 0.9))
		_wear("blink")


## Chacun sa manie, jamais au même rythme que le voisin.
func _live(_delta: float) -> void:
	if not Game.motion:
		return
	var busy := 1.0 if _talking else 0.45
	match LOOKS[look][2]:
		"pingouin":
			# Il se dandine, une aile après l'autre.
			_body.rotation.z = 0.045 * sin(_clock * 1.9)
			_arm.rotation.z = 0.30 * busy * maxf(0.0, sin(_clock * 2.7)) if look != "portemanteau" else 0.0
		"abeille":
			# Elle ne touche presque jamais terre.
			_model.position.y = 0.10 + 0.07 * sin(_clock * 2.3)
			_arm.rotation.x = 0.22 * busy * sin(_clock * 3.4)
		"scorpion":
			_body.rotation.y = 0.05 * sin(_clock * 0.8)
			_arm.rotation.x = 0.20 * busy * maxf(0.0, sin(_clock * 1.6))
		"taupe":
			_head.rotation.x += 0.10 * maxf(0.0, sin(_clock * 0.9))
			_arm.rotation.x = (0.65 if look == "taupe_forge" and not _talking else 0.2 * busy) * maxf(0.0, sin(_clock * (3.6 if look == "taupe_forge" else 2.0)))
			_arm.rotation.y = 0.35 * reach
			_arm.rotation.x += 1.35 * reach


## Il est là, ou il n'y est pas ; et où.
func place(here: bool, at := Vector2.INF, toward := Vector2.INF) -> void:
	visible = here
	process_mode = Node.PROCESS_MODE_INHERIT if here else Node.PROCESS_MODE_DISABLED
	var talk: Interactable = get_node("Talk")
	if here != talk.is_in_group("interactable"):
		if here:
			talk.add_to_group("interactable")
		else:
			talk.remove_from_group("interactable")
	for body in find_children("*", "StaticBody3D", true, false):
		body.process_mode = Node.PROCESS_MODE_INHERIT if here else Node.PROCESS_MODE_DISABLED
	if at != Vector2.INF and Vector2(position.x, position.z).distance_to(at) > 0.1:
		world._place_on_ground(self, at.x, at.y)
		rotation.y = Props.toward(at, toward)


func _chat() -> void:
	await tale.talk(self)
	tale.hush()


## La tête d'un habitant, pour les parchemins de quête.
static func head(root: Node3D, model: String) -> void:
	var scene: PackedScene = load("res://assets/models/%s.glb" % model)
	if LOOKS[model][2] != "lapin":
		portrait(root, scene)
		return
	var made := scene.instantiate()
	root.add_child(made)
	Toon.apply(made)
	Toon.outline(made)
	root.set_meta("focus", AABB(Vector3(-0.6, 0.9, -0.6), Vector3(1.2, 1.5, 1.2)))
