class_name Lionel
extends Node3D
## Lionel, le videur du casino. Il garde le Bureau du Don les bras croisés, répond à trois
## questions, et met dehors ceux qui n'ont plus une écaille. Modèle : tools/magouille.py.
## Ses deux bras sont articulés (scripts/limb.gd) : chaque geste glisse d'une pose à l'autre.

const TITLE := "Lionel"
const LOOK := preload("res://assets/models/lionel.glb")
## Taille du modèle par rapport à ses cotes dans magouille.py ; longueurs du bras et de l'avant-bras.
const K := 1.32
const UPPER := 0.42 * K
const FORE := 0.50 * K
## Des griffes rentrées aux griffes sorties.
const CLAWS := -0.105 * K
## Où perle sa goutte de sueur, dans le repère de la tête.
const SWEAT := Vector3(0.24, 0.99, -0.63)

var world: Node3D
## Appelée quand il doit décrocher le cordon ; attendue.
var unhook: Callable
var talking := false
## Le lapin qu'il porte vers la sortie.
var _carried: CharacterBody3D
var _actor: Attention
var _clock := 0.0
var _look := Vector3.ZERO
## Penché vers celui à qui il parle bas.
var _lean := 0.0
var _bits := {}
var _arms := {}
var _glasses_home := Transform3D()
## 1 quand il ferme les yeux, et quand il ouvre la gueule ; suivis en douceur.
var _blink := 0.0
var _talk := 0.0
var _lids := 0.0
var _jaw := 0.0
var _jaw_home := 0.0
## Le lapin : pendu devant lui (0) ou couché au-dessus de sa tête (1).
var _lift := 0.0
var _next_fidget := 5.0
var _fidgeting := false


func plant(parent: Node3D, w: Node3D, p: Vector3, facing := PI) -> void:
	name = "Lionel"
	world = w
	parent.add_child(self)
	position = p
	rotation.y = facing
	var model := LOOK.instantiate()
	add_child(model)
	Toon.apply(model)
	Toon.as_character(model)
	Toon.outline(model)
	for id in ["Corps", "JambeD", "JambeG", "GriffesD", "GriffesG", "Queue", "Tete", "Lunettes", "Machoire", "PaupiereD", "PaupiereG"]:
		_bits[id] = model.find_child(id, true, false)
	_glasses_home = _bits.Lunettes.transform
	_jaw_home = _bits.Machoire.position.y
	for side: String in ["D", "G"]:
		_arms[side] = Limb.new(model, side, UPPER, FORE, _pose("croises", side))
	var shadow := Toon.blob_shadow(2.6)
	shadow.position.y = 0.04
	add_child(shadow)


## Attention ne se pose que dans la salle : dehors, il ne fait que passer.
func listen() -> void:
	_actor = Attention.give(self, world, 4.0, func(look: Vector3): _look = look, func(mood: String):
		_blink = float(mood == "blink")
		_talk = float(mood == "talk"), "Casino")


## Un point du modèle, en cotes de magouille.py : à sa droite, en hauteur, devant lui.
static func _at(x: float, high: float, ahead: float) -> Vector3:
	return Vector3(x, high, -ahead) * K


## Ses poses de bras. s : 1 à droite, -1 à gauche.
static func _pose(id: String, side: String) -> Limb.Pose:
	var s := 1.0 if side == "D" else -1.0
	match id:
		"croises":
			# Le bras gauche passe devant le droit.
			var front := side == "G"
			return Limb.Pose.new(_at(-0.13 * s, 0.93 if front else 1.05, 0.60 if front else 0.50), Vector3(-s, 0.16, 0.12), Vector3.UP, Vector3(s, -0.75, 0.1))
		"porte":
			return Limb.Pose.new(_at(0.34 * s, 1.10, 0.62), Vector3(-0.1 * s, 0.15, -1), Vector3(s, 0.4, 0), Vector3(s, -0.8, 0))
		"brandi":
			return Limb.Pose.new(_at(0.62 * s, 2.06, 0.36), Vector3(-0.2 * s, 1, -0.25), Vector3(0.3 * s, 0.2, 1), Vector3(s, -0.2, -0.3))
		"elan":
			return Limb.Pose.new(_at(0.64 * s, 2.10, 0.10), Vector3(-0.2 * s, 1, 0.25), Vector3(0.3 * s, 0.2, 1), Vector3(s, -0.2, -0.5))
		"jet":
			return Limb.Pose.new(_at(0.40 * s, 1.34, 0.86), Vector3(-0.1 * s, 0.1, -1), Vector3(s, 0.3, 0), Vector3(s, -0.5, 0))
		"griffes":
			# Le dos de la patte vers celui qui regarde, les doigts en l'air.
			return Limb.Pose.new(_at(0.42 * s, 1.17, 0.66), Vector3(0.12 * s, 1, -0.2), Vector3(s, 0, 0.1), Vector3(s, -0.8, 0.2))
		"oreillette":
			return Limb.Pose.new(_at(0.66 * s, 1.86, 0.34), Vector3(-0.55 * s, 0.8, 0.1), Vector3(0, 0.2, 1), Vector3(s, -0.4, -0.2))
	# Le long du corps, coudes un peu écartés, comme un videur.
	return Limb.Pose.new(_at(0.76 * s, 0.56, 0.10), Vector3(-0.1 * s, -1, -0.25), Vector3(-0.2 * s, 0, -1), Vector3(s, 0, 0.7))


## Un bras, ou les deux ("DG"), vers une pose. Rend le geste, pour l'attendre.
func gesture(sides: String, id: String, time: float, arc := Vector3.ZERO) -> Tween:
	var tw: Tween
	for side in sides:
		tw = _arms[side].to(self, _pose(id, side), time, arc)
	return tw


## Sa patte droite va saisir ce point du monde.
func grab(spot: Vector3, time: float) -> Tween:
	var goal := to_local(spot)
	var from := _at(0.47, 1.17, 0.0)
	var way := (goal - from).normalized()
	return _arms.D.to(self, Limb.Pose.new(goal - way * 0.2 * K, way, Vector3.UP, Vector3(1, -0.6, 0.3)), time, Vector3.UP * 0.12)


func _process(delta: float) -> void:
	_clock += delta
	var t := _clock if Game.motion else 0.0
	var breath := sin(t * 1.9)
	_bits.Corps.scale.y = 1.0 + 0.012 * breath
	_bits.Queue.rotation = Vector3(0.05 * sin(t * 1.1), 0.3 * sin(t * 1.7), 0.06 * sin(t * 2.3))
	# Il balaie la salle du regard, sauf s'il a quelqu'un sous les yeux.
	var alone := not talking and _look.length() < 0.02
	var idle := 0.12 * sin(t * 0.5) + 0.1 * sin(t * 0.23) if alone else 0.0
	_bits.Tete.rotation = _look + Vector3(-_lean + 0.015 * breath, idle, 0.03 * sin(t * 0.9))
	_jaw = lerpf(_jaw, _talk, 1.0 - exp(-26.0 * delta))
	_bits.Machoire.position.y = _jaw_home - 0.052 * K * _jaw
	_lids = lerpf(_lids, _blink, 1.0 - exp(-34.0 * delta))
	for id in ["PaupiereD", "PaupiereG"]:
		_bits[id].rotation.x = -1.02 * _lids
	for side: String in _arms:
		_arms[side].sway = Vector3(0, 0.018 * breath + 0.012 * _jaw, 0)
		_arms[side].settle()
	if _carried:
		_hold_rabbit()
	elif _actor and alone and Game.motion and not Dialogue.active:
		_next_fidget -= delta
		if _next_fidget < 0.0 and not _fidgeting:
			_listen_in()


## Il porte la patte à son oreillette, écoute, hoche la tête, et recroise les bras.
func _listen_in() -> void:
	_fidgeting = true
	await gesture("G", "oreillette", 0.55, _at(-0.1, 0, 0.12)).finished
	var nod := create_tween().set_trans(Tween.TRANS_SINE)
	nod.tween_interval(0.5)
	for i in 2:
		nod.tween_property(self, "_lean", 0.12, 0.18)
		nod.tween_property(self, "_lean", 0.0, 0.2)
	await nod.finished
	await gesture("G", "croises", 0.6, _at(-0.1, 0, 0.16)).finished
	_next_fidget = randf_range(7.0, 13.0)
	_fidgeting = false


## Lui-même, bras croisés, cadré sur sa crinière : pour les parchemins de quête.
static func head(root: Node3D) -> void:
	var made := Lionel.new()
	made.plant(root, null, Vector3.ZERO, 0.0)
	root.set_meta("focus", (made._bits.Tete as MeshInstance3D).transform * (made._bits.Tete as MeshInstance3D).get_aabb())


# --- Gestes -----------------------------------------------------------------------

## Il décroise un bras, regarde ses griffes jaillir, les rentre, et recroise.
func _claws() -> void:
	await gesture("D", "griffes", 0.45, _at(0.12, 0, 0.1)).finished
	Music.foley("griffes")
	create_tween().tween_property(self, "_lean", -0.1, 0.25).set_trans(Tween.TRANS_SINE)
	await create_tween().tween_property(_bits.GriffesD, "position:z", CLAWS, 0.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).finished
	# Un petit tour du poignet, pour qu'on les voie bien.
	var turn: Quaternion = _arms.D.now.turn
	var show_off := create_tween().set_trans(Tween.TRANS_SINE)
	for angle: float in [0.45, -0.35, 0.0]:
		show_off.tween_method(func(q: Quaternion): _arms.D.now.turn = q, _arms.D.now.turn if angle == 0.45 else turn * Quaternion(Vector3.FORWARD, 0.45 if angle < 0.0 else -0.35), turn * Quaternion(Vector3.FORWARD, angle), 0.36)
	await show_off.finished
	Music.foley("rentre", -3.0)
	create_tween().tween_property(self, "_lean", 0.0, 0.3).set_trans(Tween.TRANS_SINE)
	await create_tween().tween_property(_bits.GriffesD, "position:z", 0.0, 0.16).finished
	await gesture("D", "croises", 0.55, _at(0.1, 0, 0.12)).finished


## Il relève ses lunettes sur sa crinière (up), ou les remet : elles suivent sa patte.
func _glasses(up: bool) -> void:
	var worn := _glasses_home
	var high := Transform3D(Basis(Vector3.RIGHT, 0.55) * _glasses_home.basis, _glasses_home.origin + Vector3(0, 0.43, 0.2))
	var from := worn if up else high
	var goal := high if up else worn
	# La branche droite des lunettes, dans le repère de la tête, puis la patte qui la pince.
	var rim := _at(0.37, -0.02, 0.10)
	var pinch := func(glasses: Transform3D) -> Limb.Pose:
		var way := Vector3(-0.42, 0.86, -0.12).normalized()
		return Limb.Pose.new(_bits.Tete.transform * (glasses * rim) - way * 0.24 * K, way, Vector3(0.35, 0.1, 1), Vector3(1, -0.7, -0.1))
	await _arms.D.to(self, pinch.call(from), 0.5, _at(0.14, 0, 0.12)).finished
	Music.foley("lunettes", -4.0)
	create_tween().tween_property(self, "_lean", 0.14 if up else 0.0, 0.45).set_trans(Tween.TRANS_SINE)
	var slide := create_tween().set_trans(Tween.TRANS_SINE)
	slide.tween_method(func(t: float):
		# Elles passent devant le front, pas au travers.
		var at := from.interpolate_with(goal, t)
		at.origin += Vector3(0, 0, -0.13 * sin(t * PI))
		_bits.Lunettes.transform = at
		_arms.D.now = pinch.call(at), 0.0, 1.0, 0.5)
	await slide.finished
	Music.foley("lunettes", -8.0, 0.8)
	gesture("D", "croises", 0.6, _at(0.16, 0, 0.14))
	await get_tree().create_timer(0.35).timeout


# --- Mise à la porte ----------------------------------------------------------------

var _filming: Camera3D

## Il sort du casino le lapin à bout de bras, s'excuse, et le lance. Rend la main au moment du jet.
## À plusieurs il y retourne pour chacun : il ne s'excuse qu'au premier, et va plus vite aux suivants.
func eject(casino: Node3D, who: CharacterBody3D, first := true, last := true) -> void:
	var pace := 1.0 if first else 0.55
	scale = Vector3.ONE * 0.8
	if not first:
		# Il rentre chercher le suivant, à reculons.
		gesture("DG", "porte", 0.35)
		casino.swing_doors(1.4)
		var out := position
		await create_tween().tween_method(func(t: float):
			position = out.lerp(Vector3(0, 0.12, -1.1), t)
			_step(-t * 3.0, sin(t * PI)), 0.0, 1.0, 0.6).finished
	position = Vector3(0, 0.12, -1.1)
	for side: String in _arms:
		_arms[side].now = _pose("porte", side)
	# Ni jauges ni invite « Entrer » par-dessus la scène.
	world.travelling = true
	world.hud.set_overlay_visible(false)
	who.model.rotation = Vector3(0, atan2(casino.global_basis.z.x, casino.global_basis.z.z) + PI, 0)
	_lift = 0.0
	_carried = who
	who.show()
	var cam := _filming
	if first:
		cam = Camera3D.new()
		_filming = cam
		world.add_child(cam)
		cam.fov = 50.0
		cam.look_at_from_position(casino.to_global(Vector3(2.4, 2.9, 9.2)), casino.to_global(Vector3(0, 2.0, 0.8)))
		cam.make_current()
	casino.swing_doors(1.7)
	await get_tree().create_timer(0.2).timeout
	# Trois pas lourds, jusqu'au bout de l'auvent.
	var walk := create_tween()
	walk.tween_method(func(t: float):
		position = Vector3(0, 0.12, lerpf(-1.1, 2.7, t))
		_step(t * 3.0, sin(t * PI)), 0.0, 1.0, 1.25 * pace)
	await walk.finished
	gesture("DG", "brandi", 0.45 * pace, _at(0, 0, 0.1))
	create_tween().tween_property(self, "_lift", 1.0, 0.45 * pace).set_trans(Tween.TRANS_CUBIC)
	if first:
		cam.create_tween().tween_property(cam, "fov", 40.0, 0.6).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(0.55 * pace).timeout
	if first:
		await Dialogue.say(TITLE, [Textes.one("lionel.dehors", {}, 0 if last else 1)])
	# Il prend son élan, puis lance.
	await gesture("DG", "elan", 0.24).finished
	Music.foley("etoffe")
	gesture("DG", "jet", 0.2)
	await get_tree().create_timer(0.07).timeout
	_carried = null
	if not last:
		return
	cam.queue_free()
	world.hud.set_overlay_visible(true)
	world.travelling = false


## Il reste une seconde sur le seuil, hausse les épaules, et rentre.
func go_home(casino: Node3D) -> void:
	await get_tree().create_timer(1.3).timeout
	gesture("DG", "repos", 0.5)
	var facing := rotation.y
	await create_tween().tween_method(func(t: float):
		rotation.y = lerpf(facing, 0.0, t)
		_step(t * 2.0, 0.4 * sin(t * PI)), 0.0, 1.0, 0.6).finished
	casino.swing_doors(1.2)
	var from := position
	await create_tween().tween_method(func(t: float):
		position = from.lerp(Vector3(0, 0.12, -1.1), t)
		_step(t * 3.0, sin(t * PI)), 0.0, 1.0, 1.3).finished
	queue_free()


## Sa démarche : « walked » compte les pas, « wide » leur ampleur.
func _step(walked: float, wide: float) -> void:
	var swing := sin(walked * PI)
	wide = minf(1.0, wide * 1.6)
	for id: String in ["JambeD", "JambeG"]:
		var s := 1.0 if id == "JambeD" else -1.0
		_bits[id].rotation.x = 0.5 * s * swing * wide
	position.y += 0.05 * absf(swing) * wide
	rotation.z = 0.05 * swing * wide


## Le lapin couché sur ses deux pattes levées, ou pendu devant lui.
func _hold_rabbit() -> void:
	var palm := Vector3.ZERO
	for side: String in _arms:
		palm += _arms[side].hand.global_transform * Vector3(0, 0, -0.16 * K) / 2.0
	var model: Node3D = _carried.model
	# De debout à couché sur le côté, en travers des deux mains.
	model.rotation.z = _lift * PI / 2.0
	var t := _clock if Game.motion else 0.0
	model.rotation.x = 0.16 * sin(t * 13.0)
	_carried.global_position = palm + Vector3.UP * lerpf(-0.75, 0.5, _lift) + global_basis.x.normalized() * 0.85 * _lift


# --- Conversation -----------------------------------------------------------------

func talk_to() -> void:
	if talking or Dialogue.active or Transition.busy or world.travelling:
		return
	talking = true
	var player: CharacterBody3D = world.player
	player.set_controls_enabled(false)
	player.stop_momentum()
	_actor.converse()
	var news := Soir.word("lionel")
	if news:
		await _say(news)
	while true:
		var answers := Textes.answers("lionel.questions")
		# Le billet de Gibelotte, tant qu'on ne le lui a pas montré.
		var ticket := Village.now() == Village.CASINO
		if ticket:
			answers.insert(0, Textes.one("lionel.billet_question"))
		var asked: int = await Dialogue.ask(TITLE, Textes.question("lionel.questions"), answers)
		if ticket and asked >= 0:
			asked -= 1
			if asked < 0:
				await _about_ticket()
				continue
		if asked == 0:
			await _say(Textes.lines("lionel.casino"))
		elif asked == 1:
			await _glasses(true)
			await _say(Textes.lines("lionel.truque"))
			await _glasses(false)
		elif asked == 2:
			if await _about_office():
				break
		else:
			await _say(Textes.lines("lionel.au_revoir"))
			break
	_actor.release()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.set_controls_enabled(true)
	talking = false


func _say(lines: PackedStringArray) -> void:
	await Dialogue.say(TITLE, lines)


## Le billet de voyage : un faux, dit-il. Une goutte de sueur dit le contraire.
func _about_ticket() -> void:
	await _say(Textes.lines("lionel.billet"))
	var drop := _sweat()
	await _say(Textes.lines("lionel.billet_sueur"))
	drop.queue_free()
	(world.get_node("Conte_village") as Village).reach(Village.MARCHAND)


## Elle perle sur son front, glisse jusqu'aux lunettes, et recommence.
func _sweat() -> Node3D:
	var drop := Node3D.new()
	drop.name = "Sueur"
	_bits.Tete.add_child(drop)
	var water := Color("9fe0ff")
	Props.part(drop, "ball", Vector3.ZERO, Vector3(0.13, 0.14, 0.09), water, true)
	Props.part(drop, "ball", Vector3(0, 0.08, 0), Vector3(0.06, 0.15, 0.05), water, true)
	Props.part(drop, "ball", Vector3(-0.022, 0.012, -0.036), Vector3(0.03, 0.035, 0.02), Color.WHITE, true)
	var top := SWEAT
	drop.position = top
	drop.scale = Vector3.ONE * 0.01
	var run := drop.create_tween().set_loops()
	run.tween_property(drop, "scale", Vector3.ONE, 0.5).from(Vector3.ONE * 0.01).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	run.tween_interval(0.5)
	run.tween_property(drop, "position", top + Vector3(0.03, -0.14, -0.05), 1.3).from(top).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	run.tween_property(drop, "scale", Vector3.ONE * 0.01, 0.2)
	return drop


## Vrai s'il ouvre le passage.
func _about_office() -> bool:
	if Game.office_open:
		await _say(Textes.lines("lionel.bureau_ouvert"))
		return false
	if not Quests.office_ready():
		_claws()
		await _say(Textes.lines("lionel.bureau_ferme"))
		return false
	await _say(Textes.lines("lionel.bureau_ouvre"))
	_actor.release()
	await unhook.call()
	return true
