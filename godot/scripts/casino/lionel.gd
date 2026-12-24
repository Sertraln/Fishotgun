class_name Lionel
extends Node3D
## Lionel, le videur du casino. Il garde le Bureau du Don les bras croisés, répond à trois
## questions, et met dehors ceux qui n'ont plus une écaille. Modèle : tools/magouille.py.
## Il a deux paires de bras : « croisés » (BrasCroises et leurs griffes) et « libres » (BrasD, BrasG).

const TITLE := "Lionel"
const PITCH := 0.55
const LOOK := preload("res://assets/models/lionel.glb")
## Bras tendus au-dessus de la tête, et bras le long du corps.
const ALOFT := 1.35
const HANGING := -1.25

const HELLO := "Salut, petit. Je peux t'aider ?"
const QUESTIONS: PackedStringArray = [
	"C'est quoi, cet endroit, au juste ?",
	"Entre nous… c'est truqué, non ?",
	"Comment on entre dans le Bureau ?",
	"Rien, merci."]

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
var _glasses_home := Transform3D()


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
	for id in ["Corps", "BrasCroises", "GriffesD", "GriffesG", "BrasD", "BrasG", "Queue", "Tete", "Lunettes"]:
		_bits[id] = model.find_child(id, true, false)
	_glasses_home = _bits.Lunettes.transform
	var shadow := Toon.blob_shadow(2.6)
	shadow.position.y = 0.04
	add_child(shadow)
	free_arms(false)


## Attention ne se pose que dans la salle : dehors, il ne fait que passer.
func listen() -> void:
	_actor = Attention.give(self, world, 4.0, func(look: Vector3): _look = look)


func free_arms(free: bool) -> void:
	for id in ["BrasD", "BrasG"]:
		_bits[id].visible = free
		_bits[id].rotation = Vector3(HANGING, 0, 0)
	for id in ["BrasCroises", "GriffesD", "GriffesG"]:
		_bits[id].visible = not free


## Il lève ou baisse les deux bras.
func raise(angle: float, time: float) -> Tween:
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	for id in ["BrasD", "BrasG"]:
		tw.tween_property(_bits[id], "rotation:x", angle, time)
	return tw


func _process(delta: float) -> void:
	_clock += delta
	var t := _clock if Game.motion else 0.0
	_bits.Corps.scale.y = 1.0 + 0.012 * sin(t * 1.9)
	_bits.BrasCroises.position.y = 0.018 * sin(t * 1.9)
	_bits.Queue.rotation.y = 0.3 * sin(t * 1.7)
	# Il balaie la salle du regard, sauf s'il a quelqu'un sous les yeux.
	var idle := 0.12 * sin(t * 0.5) * (0.0 if talking or _look.length() > 0.02 else 1.0)
	_bits.Tete.rotation = _look + Vector3(-_lean, idle, 0.02 * sin(t * 0.9))
	if _carried:
		_hold_rabbit()


## Sa tête seule, crinière et lunettes, pour les parchemins de quête.
static func head(root: Node3D) -> void:
	var look := LOOK.instantiate()
	var made := look.find_child("Tete", true, false) as Node3D
	made.owner = null
	made.get_parent().remove_child(made)
	root.add_child(made)
	look.free()
	Toon.apply(made)


# --- Gestes -----------------------------------------------------------------------

## Les griffes sortent un instant de ses pattes croisées, puis rentrent.
func _claws() -> void:
	Music.sfx("lever")
	var tw := create_tween().set_parallel()
	for id in ["GriffesD", "GriffesG"]:
		tw.tween_property(_bits[id], "scale", Vector3.ONE * 1.35, 0.12).set_trans(Tween.TRANS_BACK)
		tw.tween_property(_bits[id], "scale", Vector3.ONE, 0.3).set_delay(1.6)


## Il relève ses lunettes sur sa crinière (up), ou les remet.
func _glasses(up: bool) -> void:
	free_arms(true)
	var arm: Node3D = _bits.BrasD
	await create_tween().tween_property(arm, "rotation", Vector3(0.85, 0.38, 0), 0.32).set_trans(Tween.TRANS_SINE).finished
	var goal := _glasses_home
	if up:
		goal = Transform3D(Basis(Vector3.RIGHT, 0.55) * _glasses_home.basis, _glasses_home.origin + Vector3(0, 0.43, 0.2))
	create_tween().tween_property(_bits.Lunettes, "transform", goal, 0.22)
	create_tween().tween_property(self, "_lean", 0.14 if up else 0.0, 0.3)
	await create_tween().tween_property(arm, "rotation", Vector3(1.0, 0.38, 0), 0.22).finished
	await create_tween().tween_property(arm, "rotation", Vector3(HANGING, 0, 0), 0.3).set_trans(Tween.TRANS_SINE).finished
	free_arms(false)


# --- Mise à la porte ----------------------------------------------------------------

## Il sort du casino le lapin à bout de bras, s'excuse, et le lance. Rend la main au moment du jet.
func eject(casino: Node3D) -> void:
	scale = Vector3.ONE * 0.8
	position = Vector3(0, 0.12, -1.1)
	free_arms(true)
	raise(0.0, 0.01)
	# Ni jauges ni invite « Entrer » par-dessus la scène.
	world.travelling = true
	world.hud.set_overlay_visible(false)
	var player: CharacterBody3D = world.player
	player.model.rotation = Vector3(0, atan2(casino.global_basis.z.x, casino.global_basis.z.z) + PI, 0)
	_carried = player
	var spot := func(p: Vector3) -> Vector3: return casino.to_global(p)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.fov = 50.0
	cam.look_at_from_position(spot.call(Vector3(2.4, 2.9, 9.2)), spot.call(Vector3(0, 2.0, 0.8)))
	cam.make_current()
	casino.swing_doors(1.7)
	await get_tree().create_timer(0.2).timeout
	# Trois pas lourds, jusqu'au bout de l'auvent.
	var walk := create_tween()
	walk.tween_method(func(t: float):
		position = Vector3(0, 0.12 + 0.07 * absf(sin(t * PI * 3.0)), lerpf(-1.1, 2.7, t))
		rotation.z = 0.06 * sin(t * PI * 3.0), 0.0, 1.0, 1.25)
	await walk.finished
	raise(ALOFT, 0.4)
	cam.create_tween().tween_property(cam, "fov", 40.0, 0.6).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(0.55).timeout
	await Dialogue.say(TITLE, ["Désolé mec, le boulot m'y oblige."], PITCH)
	# Il prend son élan, puis lance.
	await raise(ALOFT + 0.35, 0.22).finished
	raise(-0.2, 0.16)
	await get_tree().create_timer(0.07).timeout
	_carried = null
	cam.queue_free()
	world.hud.set_overlay_visible(true)
	world.travelling = false


## Il reste une seconde sur le seuil, hausse les épaules, et rentre.
func go_home(casino: Node3D) -> void:
	await get_tree().create_timer(1.3).timeout
	raise(HANGING, 0.3)
	await create_tween().tween_property(self, "rotation:y", 0.0, 0.45).set_trans(Tween.TRANS_SINE).finished
	casino.swing_doors(1.2)
	await create_tween().tween_property(self, "position", Vector3(0, 0.12, -1.1), 1.2).finished
	queue_free()


## Le lapin couché sur ses deux pattes levées, ou pendu devant lui.
func _hold_rabbit() -> void:
	var palm := Vector3.ZERO
	for id in ["BrasD", "BrasG"]:
		var arm: MeshInstance3D = _bits[id]
		palm += arm.global_transform * Vector3(arm.get_aabb().get_center().x, 0, arm.get_aabb().position.z + 0.15) / 2.0
	var up: float = clampf(_bits.BrasD.rotation.x / ALOFT, 0.0, 1.0)
	var model: Node3D = _carried.model
	# De debout à couché sur le côté, en travers des deux mains.
	model.rotation.z = up * PI / 2.0
	var t := _clock if Game.motion else 0.0
	model.rotation.x = 0.16 * sin(t * 13.0)
	_carried.global_position = palm + Vector3.UP * lerpf(-0.75, 0.62, up) + global_basis.x.normalized() * 0.85 * up


# --- Conversation -----------------------------------------------------------------

func talk_to() -> void:
	if talking or Dialogue.active or Transition.busy or world.travelling:
		return
	talking = true
	var player: CharacterBody3D = world.player
	player.set_controls_enabled(false)
	player.stop_momentum()
	_actor.converse()
	while true:
		var asked: int = await Dialogue.ask(TITLE, HELLO, QUESTIONS, PITCH)
		if asked == 0:
			await _say([
				"Le Casino Magouilles. Des lumières, de la moquette et des poissons qui courent. Le patron appelle ça « un service rendu aux lapins ».",
				"Les gens y entrent les poches pleines, et ressortent plus légers. C'est bon pour le dos, il paraît."])
		elif asked == 1:
			await _glasses(true)
			await _say([
				"Bon. Je te le dis sans les lunettes : la machine rend un peu moins que ce qu'elle avale. Toujours.",
				"Le patron ne triche pas, il compte. Il compte tout : les écailles, les poissons… les oreilles aussi.",
				"T'as rien entendu, d'accord ?"])
			await _glasses(false)
		elif asked == 2:
			if await _about_office():
				break
		else:
			await _say(["Bonne soirée, petit. Garde une écaille au fond de ta poche, ça m'évitera du travail."])
			break
	_actor.release()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.set_controls_enabled(true)
	talking = false


func _say(lines: PackedStringArray) -> void:
	await Dialogue.say(TITLE, lines, PITCH)


## Vrai s'il ouvre le passage.
func _about_office() -> bool:
	if Game.office_open:
		await _say(["C'est ouvert, derrière moi. Ne touche pas à la cloche en argent. Crois-moi."])
		return false
	if not Game.dex_complete():
		_claws()
		await _say([
			"Le Bureau ? Personne n'y entre. Sauf ceux qui ont un Fishodex complet, le patron est très clair là-dessus.",
			"Il dit que c'est pour les féliciter. Moi, ceux qu'il a félicités, je ne les ai jamais revus à la pêche.",
			"Alors prends ton temps, petit. Vraiment. Prends tout ton temps."])
		return false
	await _say([
		"Fais voir… Toutes les pages. Tu l'as vraiment rempli.",
		"J'espérais que tu t'arrêterais avant la fin. Enfin. La règle, c'est la règle.",
		"Le patron est sorti. Le Bureau est à toi, le temps que je regarde ailleurs. Fouille bien."])
	_actor.release()
	await unhook.call()
	return true
