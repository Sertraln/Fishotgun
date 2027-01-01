class_name Attention
extends Node3D
## Un personnage à qui on peut parler : quand le lapin approche, une petite bulle s'ouvre
## au-dessus de sa tête et son regard le suit. S'il a une quête, c'est un gros « ! » jaune, visible de loin. Pendant qu'il parle, la caméra se met face à lui ;
## il respire, cligne des yeux, et hoche la tête au début de chaque réplique.
## Tous ceux qui en ont une accourent autour du bus dans la scène de fin (groupe GROUP).

const GROUP := "personnage"
const SEE := 9.0
const TALK := 16.0
## Au-delà, personne ne voit s'il cligne des yeux : il se repose.
const REST := 50.0
## Il ne se dévisse pas la tête : au-delà de MAX_TURN il s'arrête, et dans son dos il laisse tomber.
const MAX_TURN := 1.05
const LOSE := 2.3
## Un point qui saute tous les tant.
const PACE := 9.0

var world: Node3D
var who: Node3D
## Reçoit l'orientation de la tête en radians : x lève, y tourne vers sa gauche, z penche.
var turn: Callable
## Reçoit le nom d'un visage ("" pour celui de tous les jours). Facultatif.
var face: Callable
var talking := false
## Son nœud dans le journal (quests.gd) : il porte le « ! » tant qu'une quête passe par lui.
var quest := ""
## Avancée du « ! », en mètres : le marchand est sous son toit, l'enseigne le cacherait.
var ahead := 0.0
## « sad » le temps d'un mauvais souvenir (le marchand seulement) : la tête basse, et le visage qui va avec.
var mood := ""
var _tall := 2.0
var _look := Vector3.ZERO
var _open := 0.0
var _clock := randf() * 5.0
var _bubble: Sprite3D
var _bang: Node3D
var _called := false
var _ask := 0.0
var _cam: Camera3D
## La vue d'avant le gros plan, à rendre à la fin.
var _before: Camera3D
var _rest: Transform3D
## Hochement en cours, de 1 à 0, et temps que la bouche reste ouverte.
var _nod := 0.0
var _mouth := 0.0
var _worn := ""
## Ce qui l'affole, dans la scène de fin.
var _horror := Vector3.INF


## Tourne l'os de la tête d'un modèle du lapin ou du marchand, par-dessus l'animation en cours.
class Neck extends SkeletonModifier3D:
	var yaw := 0.0
	var pitch := 0.0
	var roll := 0.0

	func _process_modification_with_delta(_delta: float) -> void:
		var skel := get_skeleton()
		var head := skel.find_bone("Os")
		if head < 0 or absf(yaw) + absf(pitch) + absf(roll) < 0.001:
			return
		var pose := skel.get_bone_global_pose(head).basis.get_rotation_quaternion()
		var above := skel.get_bone_global_pose(skel.get_bone_parent(head)).basis.get_rotation_quaternion()
		skel.set_bone_pose_rotation(head, above.inverse() * Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, pitch) * Quaternion(Vector3.BACK, roll) * pose)


static func neck(model: Node) -> Neck:
	var made := Neck.new()
	model.find_children("*", "Skeleton3D", true, false)[0].add_child(made)
	return made


## one regarde vers son -Z ; tall : hauteur de la bulle.
## « journal » : son nœud dans quests.gd, s'il donne des quêtes.
static func give(one: Node3D, w: Node3D, tall: float, turn_head: Callable, wear := Callable(), journal := "") -> Attention:
	var made := Attention.new()
	made.name = "Attention"
	made.who = one
	made.world = w
	made.turn = turn_head
	made.face = wear
	made.quest = journal
	made._tall = tall
	made.add_to_group(GROUP)
	one.add_child(made)
	made.position.y = tall
	return made


func _ready() -> void:
	_bubble = Sprite3D.new()
	_bubble.texture = preload("res://assets/ui/bulle.png")
	_bubble.hframes = 8
	_bubble.pixel_size = 0.034
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	# Toujours lisible, même sous le toit de la boutique.
	_bubble.no_depth_test = true
	_bubble.render_priority = 5
	_bubble.offset.y = 11.0
	_bubble.hide()
	add_child(_bubble)
	if quest:
		_bang = _mark()
	Dialogue.spoke.connect(func(_copy: String): if talking: nod())
	Dialogue.syllable.connect(func(): if talking: beat())


## Le gros « ! » : une goutte taillée et sa bille, cernées comme le reste.
func _mark() -> Node3D:
	var made := Node3D.new()
	add_child(made)
	var form := CylinderMesh.new()
	form.top_radius = 0.23
	form.bottom_radius = 0.12
	form.height = 0.72
	form.radial_segments = 20
	var stem := MeshInstance3D.new()
	stem.mesh = form
	stem.material_override = Props.material(Color("ffd02e"))
	stem.position.y = 0.92
	made.add_child(stem)
	for one: Array in [[1.28, 0.46, 0.30], [0.56, 0.24, 0.20], [0.20, 0.36, 0.36]]:
		Props.part(made, "ball", Vector3(0, one[0], 0), Vector3(one[1], one[2], one[1]), Color("ffd02e"))
	Toon.outline(made, 5.0)
	for part: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.hide()
	return made


## Angle à donner à la tête pour regarder « at », en restant humain.
static func glance(one: Node3D, at: Vector3) -> float:
	var to := one.global_transform.affine_inverse() * at
	var angle := atan2(-to.x, -to.z)
	return 0.0 if absf(angle) > LOSE else clampf(angle, -MAX_TURN, MAX_TURN)


# --- Conversation -------------------------------------------------------------------

## Début de conversation : la bulle se tait. « framed » : gros plan de face, le lapin hors champ.
func converse(framed := true) -> void:
	if talking:
		return
	talking = true
	_open = 0.0
	_bubble.hide()
	# La boutique met le jeu en pause : lui doit continuer à respirer et à parler.
	who.process_mode = Node.PROCESS_MODE_ALWAYS
	if not framed:
		return
	var front := -who.global_basis.z.normalized()
	var size := _tall / 2.45
	var point := who.global_position + Vector3.UP * 1.14 * size
	_cam = Camera3D.new()
	_cam.fov = 52.0
	_before = get_viewport().get_camera_3d()
	# Une salle a son propre fond et sa propre lumière.
	_cam.environment = _before.environment
	world.add_child(_cam)
	_cam.look_at_from_position(point + (front * 3.98 + front.cross(Vector3.DOWN) * 0.18 + Vector3.UP * 0.38) * size, point - Vector3.UP * 0.1)
	_cam.make_current()
	world.player.hide()


## Fin de conversation : tout reprend sa place.
func release() -> void:
	if not talking:
		return
	talking = false
	mood = ""
	who.process_mode = Node.PROCESS_MODE_INHERIT
	_wear("")
	if _cam:
		(_before if is_instance_valid(_before) else world.player.camera).make_current()
		world.player.show()
		_cam.queue_free()
		_cam = null


## Un hochement de tête : une nouvelle réplique, un marché conclu…
func nod() -> void:
	_nod = 1.0


## Une syllabe : la bouche s'ouvre.
func beat() -> void:
	_mouth = 0.09


## Il fixe « at », affolé, jusqu'à la fin de la scène.
func panic(at: Vector3) -> void:
	_horror = at
	_rest = who.transform
	_wear("panic")


## Une scène tient tout le monde : il peut être à l'image, même loin du lapin.
func _filmed() -> bool:
	return world.travelling or world.preview or world.hushed


func _wear(look: String) -> void:
	if face.is_valid() and look != _worn:
		_worn = look
		face.call(look)


# --- Chaque image -------------------------------------------------------------------

func _process(delta: float) -> void:
	if world.player == null:
		return
	_clock += delta
	if _horror != Vector3.INF:
		_tremble()
		return
	# Il s'intéresse au joueur le plus proche.
	var at: Vector3 = world.nearest(who.global_position).global_position
	var far := who.global_position.distance_to(at)
	if far > REST and not talking and _open <= 0.0 and not _bang and not _filmed():
		return
	var goal := Vector3.ZERO
	if talking:
		if _cam:
			goal.y = glance(who, _cam.global_position)
		_nod = move_toward(_nod, 0.0, delta * 2.4)
		goal.x = -0.16 * sin(_nod * PI) - (0.13 if mood else 0.0)
		_mouth -= delta
	elif far < SEE and world.player.is_visible_in_tree():
		goal.y = glance(who, at)
	_look = _look.lerp(goal, 1.0 - exp(-9.0 * delta))
	turn.call(_look)
	var free: bool = not (talking or world.preview or world.travelling or world.fishing or Dialogue.active)
	if _bang:
		_ask -= delta
		if _ask <= 0.0:
			_ask = 0.4
			_called = Quests.calls(quest)
		_bang.visible = _called and free
		_bang.position.y = 0.12 + (0.10 * sin(_clock * 3.2) if Game.motion else 0.0)
		_bang.position.z = -ahead
		_bang.rotation.y = _clock * 1.6 if Game.motion else 0.0
	var wanted := far < TALK and free and not _called
	_open = move_toward(_open, 1.0 if wanted else 0.0, delta * (4.0 if wanted else 7.0))
	_bubble.visible = _open > 0.0
	# Elle gonfle un peu trop puis se pose.
	_bubble.scale = Vector3.ONE * maxf(0.01, _open * (1.0 + 0.7 * sin(_open * PI) * (1.0 - _open) * 2.0))
	_bubble.frame = int(_clock * PACE) % 8
	# Il cligne des yeux de temps en temps.
	_wear(mood + "talk" if talking and _mouth > 0.0 else "blink" if fmod(_clock, 3.7) < 0.13 else mood)


## Affolé : il tremble, secoue la tête, et ne quitte pas l'accident des yeux.
func _tremble() -> void:
	var t := _clock * 9.0
	who.transform = _rest
	if Game.motion:
		who.position += who.basis.x.normalized() * 0.05 * sin(t * 2.0)
	turn.call(Vector3(0.1, glance(who, _horror) + 0.16 * sin(t * 1.4), 0.0))
