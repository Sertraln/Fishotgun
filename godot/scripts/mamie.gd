class_name Mamie
extends Node3D
## Mamie Clapier dans son fauteuil, au terrier : elle tricote un bonnet à deux trous, suit le lapin des yeux,
## et répond à ses questions. Elle ne sait des parents que ce que dit le Fishodex. Elle regarde vers -Z, l'assise est à y = 0.

const MODEL := preload("res://assets/models/mamie_clapier.glb")
const TITLE := "Mamie"
const PITCH := 0.82
const SIZE := 0.93
const WOOL := Color("e08cab")
const QUESTIONS: PackedStringArray = [
	"Parle-moi de Papa et Maman.",
	"D'où il vient, ce Fishodex ?",
	"Raconte quand on était petits !",
	"Rien. À tout à l'heure, Mamie."]

var world: Node3D
## Son visage et sa tête (alive.gd).
var alive: Alive
## La pelote, par terre ; le fil la suit partout, jusqu'à la patte puis à l'aiguille.
var wool: Node3D
var grip: Grip
## Où elle regarde en plus, pendant une cinématique (intro.gd).
var gaze := Vector3.ZERO
var _actor: Attention
var _knitting: Node3D
var _needles: Array[Node3D] = []
var _hat: Node3D
var _thread: Array[MeshInstance3D] = []
var _finger: Node3D
var _tip: Node3D
## Ses genoux, où reposent ses pattes quand l'ouvrage est posé.
var _knees: Array[Node3D] = []
## Où en est la maille : elle ralentit quand elle parle.
var _stitch := 0.0
var _clock := 0.0


func settle(w: Node3D) -> void:
	world = w
	name = "Mamie"
	var model: Node3D = MODEL.instantiate()
	add_child(model)
	model.scale = Vector3.ONE * SIZE
	model.position = Vector3(0, -SitPose.BASE * SIZE - 0.05, 0)
	Toon.apply(model)
	Toon.as_character(model)
	Toon.outline(model)
	SitPose.freeze(model, true)
	SitPose.apply(model, true)
	_knit()
	for s: float in [-1.0, 1.0]:
		var knee := Node3D.new()
		add_child(knee)
		knee.position = Vector3(0.17 * s, 0.21, -0.44)
		_knees.append(knee)
	grip = Grip.give(model, _needles[0], _needles[1])
	alive = Alive.give(model, "mamie_clapier", [TITLE, "Tout le monde"])
	_actor = Attention.give(self, w, 1.75, func(look: Vector3):
		alive.tilt = look + gaze
		# Personne à regarder : elle surveille ses mailles.
		alive.sights = [_hat, _hat, wool] if look.length() + gaze.length() < 0.05 and not Dialogue.active else [])


## Un bonnet à deux trous qui pend de deux aiguilles, chacune dans une patte, et le fil jusqu'à la pelote.
func _knit() -> void:
	_knitting = Node3D.new()
	add_child(_knitting)
	_hat = Node3D.new()
	_knitting.add_child(_hat)
	_hat.position = Vector3(0, 0.37, -0.66)
	_hat.scale = Vector3.ONE * 0.84
	Props.part(_hat, "ball", Vector3(0, -0.15, 0), Vector3(0.36, 0.30, 0.24), WOOL)
	Props.part(_hat, "ball", Vector3(0, -0.02, 0), Vector3(0.38, 0.10, 0.25), WOOL.lightened(0.3))
	for i in 7:
		# Le rang en cours : une maille à cheval sur l'aiguille.
		Props.part(_hat, "ball", Vector3(-0.15 + 0.05 * i, 0.035, -0.01), Vector3(0.055, 0.075, 0.06), WOOL.lightened(0.12 if i % 2 else 0.35))
	for s: float in [-1.0, 1.0]:
		Props.part(_hat, "drum", Vector3(0.10 * s, -0.22, -0.09), Vector3(0.10, 0.03, 0.10), Color("8d4a63")).rotation.x = PI / 2.0
		var pivot := Node3D.new()
		_knitting.add_child(pivot)
		Props.part(pivot, "drum", Vector3(0, 0.10, 0), Vector3(0.032, 0.52, 0.032), Color("f3e6c8"))
		Props.part(pivot, "ball", Vector3(0, -0.18, 0), Vector3.ONE * 0.08, Color("c65a3c"))
		_needles.append(pivot)
	_finger = Node3D.new()
	_needles[1].add_child(_finger)
	_finger.position = Vector3(0, 0.07, -0.04)
	_tip = Node3D.new()
	_needles[1].add_child(_tip)
	_tip.position = Vector3(0, 0.34, 0)
	wool = Node3D.new()
	add_child(wool)
	Props.part(wool, "ball", Vector3.ZERO, Vector3.ONE * 0.36, WOOL)
	for i in 5:
		# Les tours de laine, en travers les uns des autres.
		var turn := Props.turned(wool, [Vector2(0.181, -0.016), Vector2(0.191, 0), Vector2(0.181, 0.016)], Vector3.ZERO, WOOL.lightened(0.28) if i % 2 else WOOL.darkened(0.16), 20)
		turn.rotation = Vector3(0.6 * i, 0, 0.9 * i + 0.4)
	for i in 18:
		_thread.append(Props.part(self, "drum", Vector3.ZERO, Vector3.ONE * 0.02, WOOL.lightened(0.1)))


func _process(delta: float) -> void:
	if not _knitting.visible:
		return
	var busy := 0.35 if _actor.talking or Dialogue.speaker() == TITLE else 1.0
	_stitch += delta * 3.4 * busy * (1.0 if Game.motion else 0.0)
	_clock += delta
	# Une maille : l'aiguille droite pique, passe le fil par-dessus, et revient ; la gauche avance un peu à sa rencontre.
	for i in 2:
		var s := 1.0 if i else -1.0
		var beat := _stitch + (0.0 if i else 2.4)
		var big := 1.0 if i else 0.45
		_needles[i].position = Vector3(s * (0.19 + 0.020 * big * cos(beat)), 0.37 + 0.024 * big * sin(beat), -0.52 - 0.020 * big * sin(beat + 0.8))
		var to := Vector3(-0.06 * s, 0.56 + 0.02 * sin(beat), -0.66 + 0.035 * big * cos(beat)) - _needles[i].position
		_needles[i].quaternion = Quaternion(Vector3.UP, to.normalized())
	_hat.rotation = Vector3(0.05 * sin(_stitch), 0.07 * sin(_stitch * 0.5), 0.05 * cos(_stitch))
	_spin_thread()


## Le fil part de la pelote, retombe un peu, passe sur sa patte droite et finit à la pointe de l'aiguille.
func _spin_thread() -> void:
	var back := global_transform.affine_inverse()
	var from := back * (wool.global_position + Vector3.UP * 0.12)
	var hand := back * _finger.global_position
	var tip := back * _tip.global_position
	var last := _thread.size() - 1
	var points := PackedVector3Array()
	for i in last:
		var k := float(i) / last
		var tug := 0.03 * sin(_clock * 5.0 + k * 7.0) * sin(k * PI)
		# Il traîne au sol près de la pelote, puis monte d'un coup vers les genoux.
		var p := from.lerp(hand, k)
		p.y = lerpf(from.y, hand.y, k * k) + tug
		p.x += 0.16 * sin(k * PI)
		points.append(p)
	points.append(hand)
	points.append(tip)
	for i in _thread.size():
		var way := points[i + 1] - points[i]
		_thread[i].transform = Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())).scaled_local(Vector3(0.026, way.length() * 1.1, 0.026)), (points[i] + points[i + 1]) / 2.0)
	# Elle tourne d'un cran à chaque maille.
	wool.rotation.x = -0.35 * floorf(_stitch / TAU) - 0.35 * smoothstep(0.7, 1.0, fposmod(_stitch / TAU, 1.0))


## Pose l'ouvrage (l'anniversaire, le cadeau), les pattes sur les genoux, ou le reprend.
func put_down(away: bool) -> void:
	_knitting.visible = not away
	lose_wool(away)
	wool.visible = not away
	if is_instance_valid(grip):
		var hands := _knees if away else _needles
		grip.right = hands[0]
		grip.left = hands[1]


## La pelote s'est échappée : plus de fil.
func lose_wool(gone: bool) -> void:
	for bit in _thread:
		bit.visible = not gone


## Tout reprend sa place : elle tricote, tranquille.
func calm() -> void:
	gaze = Vector3.ZERO
	feel()
	if is_instance_valid(grip):
		grip.queue_free()
	grip = Grip.give(alive.get_parent(), _needles[0], _needles[1])
	put_down(false)


## Son expression : un regard et une bouche (face.gd).
func feel(eyes := "open", mouth := "own") -> void:
	alive.eyes = eyes
	alive.mouth = mouth


# --- Conversation -----------------------------------------------------------------

## Ce qu'elle dit en levant le nez de son tricot : cela suit l'aventure.
static func hello() -> String:
	if Game.ending_seen:
		return "J'ai rêvé d'un bus dans un sapin… Reste un peu près du feu, tu veux ?"
	if Game.gps:
		return "Tu as trouvé la route ? Pour de bon ? … Attends, je pose mes aiguilles."
	if Game.dex_complete():
		return "Complet, tu dis ? Il ne reste plus qu'à trouver la route."
	if Game.unlocked.has(true):
		return "%d poisson%s dans le Fishodex ! Ton père va vouloir tous les voir." % [Game.unlocked.count(true), "s" if Game.unlocked.count(true) > 1 else ""]
	return "Déjà de retour ? Viens te réchauffer cinq minutes."


## Une longue conversation. Rend vrai si elle doit raconter l'enfance (intro.gd).
func talk_to() -> bool:
	_actor.converse()
	feel("happy")
	await Dialogue.say(TITLE, [hello()], PITCH)
	feel()
	var asked := -1
	while true:
		asked = await Dialogue.ask(TITLE, "Qu'est-ce qui te trotte entre les oreilles ?", QUESTIONS, PITCH)
		if asked == 0:
			await _parents()
		elif asked == 1:
			feel("sad", "own")
			await Dialogue.say(TITLE, [
				"Il est tombé d'une voiture noire, la nuit où ils ont disparu. Elle roulait déjà quand je suis sortie.",
				"Je ne l'ai jamais ouvert, il n'est pas à moi. Mais le dos, dix-huit ans que je le relis. Le paradis, je n'y crois pas trop. Mais le Terminus, c'est notre seule piste."], PITCH)
			feel()
		else:
			break
	feel("happy")
	if asked != 2:
		await Dialogue.say(TITLE, ["File, va. Et mange ta soupe avant qu'elle ne devienne un gâteau."], PITCH)
	feel()
	_actor.release()
	return asked == 2


## Les parents : ce dont elle se souvient, et ce qu'elle ignore.
func _parents() -> void:
	if Game.gps:
		feel("wide", "o")
		await Dialogue.say(TITLE, [
			"Cet appareil montre le Terminus ? Alors ne traîne pas. Va les chercher.",
			"Et dis-leur que je garde la soupe au chaud. Depuis dix-huit ans."], PITCH)
		await Dialogue.say("Le tricot", ["Onze mailles viennent de tomber."], 0.8)
	else:
		feel("sad", "own")
		await Dialogue.say(TITLE, [
			"Ton père chantait faux, et ta mère chantait plus fort pour le couvrir. On les entendait depuis l'étang.",
			"Ils ne seraient jamais partis sans vous. Ça, j'en suis sûre. Le reste, je me le demande encore."], PITCH)
		await Dialogue.say("Le coussin", ["Un coin de vieille photo en dépasse : Papa et Maman, devant le casino."], 0.8)
	feel()
