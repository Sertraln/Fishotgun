class_name Alive
extends Node
## Donne vie à un lapin de la famille : il cligne des yeux, regarde ici et là (les yeux partent d'abord, la tête
## suit), remue une oreille, et sa bouche bouge quand c'est lui qui parle. Chacun a son propre rythme.
## Il ne saute jamais d'une expression à l'autre : comme dans Animal Crossing, la paupière tombe, le visage change les
## yeux fermés, puis se rouvre, avec un petit coup de tête.
## Le cinéma change son humeur (mood), ce qui l'intéresse (sights), ou lui impose un regard (stare).

## Il parle quand la bulle porte l'un de ces noms.
var speakers: PackedStringArray = []
## Regard et bouche au repos (Face.EYES, Face.MOUTHS).
var eyes := "open"
var mouth := "own"
## Ce qui attire son regard : des nœuds ou des points du monde.
var sights: Array = []
## Un nœud ou un point qu'il ne quitte pas des yeux, sinon null.
var stare: Variant = null
## La tête en plus de tout ça, en radians : x lève, y vers sa gauche, z penche.
var tilt := Vector3.ZERO
## Jusqu'où la tête tourne et se lève, de 0 à 1 : adossé à un mur, il ne regarde presque que des yeux.
var reach := 1.0
var neck: Attention.Neck
var face: Face
var _who: Node3D
var _ears: Ears
var _aim: Variant = null
var _look := Vector2.ZERO
var _away := randf_range(0.2, 1.6)
var _lids := randf_range(0.4, 3.5)
var _word := 0.0
var _clock := randf() * 20.0
var _pace := randf_range(0.8, 1.25)
## Ce que montre son visage, et les images qui mènent au suivant : [regard, bouche].
var _shown := ["open", "own"]
var _between: Array = []
var _hold := 0.0
var _dip := 0.0
var _glancing := false

## Une image intermédiaire, en secondes.
const FRAME := 0.045
const CLOSED := ["shut", "happy", "wink"]
## Ces regards-là se suivent sans fermer les yeux.
const CALM := ["open", "left", "right", "half", "wink"]


## Une oreille se plie d'un coup sec, puis revient.
class Ears extends SkeletonModifier3D:
	var bend := [0.0, 0.0]

	func _process_modification_with_delta(delta: float) -> void:
		var skel := get_skeleton()
		for i in 2:
			bend[i] = move_toward(bend[i], 0.0, delta * 2.6)
			if bend[i] > 0.0:
				var b := skel.find_bone(["Os.001.R", "Os.001.L"][i])
				skel.set_bone_pose_rotation(b, skel.get_bone_pose_rotation(b) * Quaternion(Vector3.BACK, 0.3 * (1.0 if i else -1.0) * sin(bend[i] * PI) * sin(bend[i] * 9.0)))


## Ouvre la bouche, le temps d'une syllabe.
func gape(time := 0.1) -> void:
	_word = time


func flick(ear: int) -> void:
	_ears.bend[ear] = 1.0


## « one » : le modèle, qui regarde vers son -Z ; « who » : son nom de fichier.
static func give(one: Node3D, who: String, says: PackedStringArray = []) -> Alive:
	var made := Alive.new()
	made.name = "Alive"
	made._who = one
	made.speakers = says
	made.face = Face.new(one, who)
	made.neck = Attention.neck(one)
	made._ears = Ears.new()
	one.find_children("*", "Skeleton3D", true, false)[0].add_child(made._ears)
	one.add_child(made)
	return made


func _ready() -> void:
	Dialogue.syllable.connect(func():
		if Dialogue.speaker() in speakers:
			gape())


func _process(delta: float) -> void:
	_clock += delta * _pace
	_away -= delta * _pace
	if _away <= 0.0:
		_away = randf_range(1.1, 3.4)
		# Une fois sur trois il rêvasse droit devant lui.
		_aim = null if sights.is_empty() or randf() < 0.33 else sights.pick_random()
		if randf() < 0.3 and Game.motion:
			_ears.bend[randi() % 2] = 1.0
	var goal := _toward(stare if stare != null else _aim)
	var lag := goal.x - _look.x
	_look = _look.lerp(goal * reach, 1.0 - exp(-5.5 * delta))
	_dip = move_toward(_dip, 0.0, delta * 4.5)
	neck.yaw = _look.x + tilt.y + 0.035 * sin(_clock * 0.9)
	neck.pitch = _look.y + tilt.x + 0.025 * sin(_clock * 1.3 + 1.0) - 0.09 * reach * sin(_dip * PI)
	neck.roll = tilt.z + 0.03 * sin(_clock * 0.7 + 2.0)
	_lids -= delta * _pace
	if _lids < -0.11:
		# Parfois deux fois de suite.
		_lids = 0.16 if randf() < 0.18 else randf_range(1.6, 4.6)
	_word -= delta
	var gaze := eyes
	# Les yeux restent de côté tant que la tête n'a pas presque rejoint.
	_glancing = absf(lag) > (0.06 if _glancing else 0.16)
	if eyes == "open" and _glancing:
		gaze = "right" if lag > 0.0 else "left"
	if gaze != _shown[0] and not (gaze in CALM and _shown[0] in CALM) or mouth != _shown[1]:
		_change(gaze)
	_shown = [gaze, mouth]
	if _between:
		_hold -= delta
		if _hold <= 0.0:
			_between.pop_front()
			_hold = FRAME
	if _between:
		face.wear(_between[0][0], "talk" if _word > 0.0 else _between[0][1])
		return
	if _lids < 0.0 and not eyes in CLOSED:
		gaze = "shut" if absf(_lids + 0.055) < 0.03 else "half"
	face.wear(gaze, "talk" if _word > 0.0 else mouth)


## Les images entre l'expression qu'il a et la suivante.
func _change(gaze: String) -> void:
	# Une bouche fermée s'ouvre d'abord un peu, et l'inverse.
	var lips := "talk" if "own" in [mouth, _shown[1]] and mouth != _shown[1] else mouth
	if gaze in CALM and _shown[0] in CALM:
		_between = [[gaze, lips]]
	else:
		_between = [["shut", lips]]
		if not _shown[0] in CLOSED:
			_between.push_front(["half", _shown[1]])
		if not gaze in CLOSED:
			_between.append(["half", mouth])
	_hold = FRAME
	_dip = 1.0


## L'angle de la tête pour regarder ce point : x vers sa gauche, y vers le haut.
func _toward(what: Variant) -> Vector2:
	if what is Object and not is_instance_valid(what) or what == null:
		return Vector2.ZERO
	var at: Vector3 = what if what is Vector3 else (what as Node3D).global_position
	# Un autre lapin se regarde dans les yeux, pas aux pieds.
	if what is Node3D and what.has_meta("alive"):
		at += (what as Node3D).global_basis.y * 1.4
	var to := _who.global_transform.affine_inverse() * at - Vector3.UP * 1.4
	var yaw := atan2(-to.x, -to.z)
	if absf(yaw) > Attention.LOSE:
		return Vector2.ZERO
	return Vector2(clampf(yaw, -1.0, 1.0), clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.5, 0.4))
