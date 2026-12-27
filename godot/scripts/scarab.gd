class_name Scarab
extends Node3D
## Un scarabée à qui l'on parle : son modèle (« Corps », « Tete », parfois « Bras »), sa respiration, ses paupières, sa
## tête qui suit le lapin et le gros plan de la conversation. Chacun n'écrit que ce qu'il dit (_chat) et sa manie (_live).
## Modèles : tools/scarabee.py et tools/scarabees_village.py.

var world: Node3D
var title := ""
var pitch := 1.0
var _model: Node3D
var _head: Node3D
var _body: Node3D
var _arm: Node3D
var _head_at := Vector3.ZERO
var _clock := randf() * 6.0
var _talking := false
var _actor: Attention
var _look := Vector3.ZERO
var _lids: Array[MeshInstance3D] = []


## « tall » : hauteur de la bulle ; « lids » : ses yeux sur sa tête, [centre, rayon, tour], et la couleur de ses paupières.
func settle(w: Node3D, look: PackedScene, at: Vector2, facing: float, tall: float, lids: Array, skin: Color, size := 1.0) -> void:
	world = w
	w.add_child(self)
	w._place_on_ground(self, at.x, at.y)
	rotation.y = facing
	_model = look.instantiate()
	add_child(_model)
	_model.scale = Vector3.ONE * size
	Toon.apply(_model)
	Toon.as_character(_model)
	Toon.outline(_model)
	_head = _model.find_child("Tete", true, false)
	_body = _model.find_child("Corps", true, false)
	_arm = _model.find_child("Bras", true, false)
	_head_at = _head.position
	var shadow := Toon.blob_shadow(1.2 * size)
	add_child(shadow)
	shadow.position.y = 0.04
	Props.pillar(self, Vector3.ZERO, 0.45 * size, 1.8)
	# Des paupières qui se ferment : leurs yeux sont sculptés d'un bloc avec leur tête.
	for eye: Array in lids:
		var lid := MeshInstance3D.new()
		lid.mesh = SphereMesh.new()
		lid.mesh.radial_segments = 16
		lid.mesh.rings = 8
		lid.material_override = Props.material(skin)
		_head.add_child(lid)
		lid.position = eye[0]
		lid.rotation.y = eye[2]
		lid.scale = Vector3(eye[1] * 2.05, eye[1] * 2.15, 0.13)
		lid.hide()
		_lids.append(lid)
	_actor = Attention.give(self, w, tall, func(turn: Vector3): _look = turn, _wear, name)
	var talk := Interactable.new()
	talk.name = "Talk"
	talk.prompt = "[E]   Parler à %s" % title
	talk.radius = 3.4
	add_child(talk)
	talk.interacted.connect(func(_by): talk_to())


func _wear(look: String) -> void:
	for lid in _lids:
		lid.visible = look == "blink"


func _process(delta: float) -> void:
	_clock += delta
	# Il respire ; le reste vient d'Attention.
	_body.scale.y = 1.0 + 0.018 * sin(_clock * 2.4)
	_head.position.y = _head_at.y + 0.02 * sin(_clock * 2.4 - 0.5)
	_head.rotation = _look + Vector3(0, 0, 0.03 * sin(_clock * 1.3))
	_live(delta)


## Sa manie, à chaque image.
func _live(_delta: float) -> void:
	pass


## Ce qu'il a à dire.
func _chat() -> void:
	pass


## Vrai s'il va jouer une grande scène, qui prend tout l'écran.
func _grand() -> bool:
	return false


func talk_to() -> void:
	if _talking or Dialogue.active or Transition.busy or world.travelling or _grand() and world.held_up():
		return
	_talking = true
	var player: CharacterBody3D = world.player
	player.set_controls_enabled(false)
	player.stop_momentum()
	await _chat()
	_step_back()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.set_controls_enabled(true)
	_talking = false


## Le gros plan s'ouvre à la première réplique et reste jusqu'à la fin, ou jusqu'à la prochaine scène.
func _step_in() -> void:
	world.hud.set_overlay_visible(false)
	_actor.converse()


func _step_back() -> void:
	_actor.release()
	world.hud.set_overlay_visible(true)


func _say(lines: PackedStringArray) -> void:
	_step_in()
	await Dialogue.say(title, lines, pitch)


func _ask(question: String, answers: PackedStringArray) -> int:
	_step_in()
	return await Dialogue.ask(title, question, answers, pitch)


## « Tu obtiens… », entre deux répliques : le gros plan s'efface, puis revient à la suivante.
func _hand(what: String, note: String, build: Callable) -> void:
	_step_back()
	await Obtained.show_off(world, what, note, build)
	world.player.set_controls_enabled(false)


## La tête seule d'un modèle, pour les parchemins de quête.
static func portrait(root: Node3D, look: PackedScene) -> void:
	var made := look.instantiate()
	root.add_child(made)
	Toon.apply(made)
	Toon.outline(made)
	var top := made.find_child("Tete", true, false) as MeshInstance3D
	root.set_meta("focus", top.transform * top.get_aabb())
