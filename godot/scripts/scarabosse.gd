class_name Scarabosse
extends Scarab
## Scarabosse, le vieux fou de Scarabourg. Il cherche depuis cinquante ans les cinq œufs de phénix (phoenix.gd), et il en
## a rêvé un indice pour chacun. Quand les cinq sont dans son nid, ils éclosent.

const TITLE := "Scarabosse"
const TINT := Color("d9a6ff")
const LOOK := preload("res://assets/models/scarabosse.glb")
const SPOT := Vector2(62.0, 100.4)
const FACING := Vector2(65.5, 95.5)
## Le nid qui attend devant sa cabane.
const NEST := Vector2(59.7, 97.9)

var _nest: Node3D
var _laid: Array[Node3D] = []
var _chicks: Array[Node3D] = []
var _clue := 0


func plant(w: Node3D) -> void:
	name = "Scarabosse"
	title = TITLE
	pitch = 0.92
	settle(w, LOOK, SPOT, ScarabTown.toward(SPOT, FACING), 2.45, [[Vector3(-0.185, 0.28, -0.48), 0.17, 0.37], [Vector3(0.2, 0.255, -0.48), 0.11, -0.37]], Color("7a6f8f"))
	_nest = ScarabTown.stand(w, preload("res://assets/models/nid.glb"), NEST, 0.0, 1.35)
	Game.changed.connect(_fill)
	_fill()


static func head(root: Node3D) -> void:
	portrait(root, LOOK)


## Il guette le ciel dès qu'on ne lui parle plus, et tape de la canne.
func _live(_delta: float) -> void:
	if not _talking and _look.length() < 0.1:
		_head.rotation.x += 0.30 * smoothstep(0.2, 0.8, sin(_clock * 0.5))
	_arm.rotation.x = -0.22 * maxf(0.0, sin(_clock * 3.1)) if Game.motion else 0.0
	for i in _chicks.size():
		_flutter(_chicks[i], i)


## Les œufs remis attendent dans le nid ; une fois éclos, cinq petits phénix tournent autour de lui.
func _fill() -> void:
	var laid := 0 if Game.brood == 2 else Game.eggs.values().count(2)
	while _laid.size() > laid:
		_laid.pop_back().queue_free()
	while _laid.size() < laid:
		var egg := Phoenix.egg(_nest)
		var turn := TAU * _laid.size() / 5.0
		egg.position = Vector3(0.36 * cos(turn), 0.42, 0.36 * sin(turn))
		egg.rotation = Vector3(0.18 * sin(turn), turn, -0.18 * cos(turn))
		egg.scale = Vector3.ONE * 0.75
		_laid.append(egg)
	if Game.brood == 2 and _chicks.is_empty():
		for i in 5:
			_chicks.append(Phoenix.chick(world))


## Trois se dandinent autour du nid, deux volent au-dessus de sa tête.
func _flutter(chick: Node3D, i: int) -> void:
	var t := _clock * (0.5 + 0.07 * i) + i * TAU / 5.0
	var beat := sin(_clock * (16.0 if i > 2 else 5.0) + i)
	if i > 2:
		chick.global_position = global_position + Vector3(1.3 * cos(t * 2.0), 2.5 + 0.25 * sin(t * 3.0), 1.3 * sin(t * 2.0))
		chick.rotation.y = -t * 2.0 + PI
	else:
		chick.global_position = _nest.global_position + Vector3(1.75 * cos(t), 0.10 * absf(sin(_clock * 6.0 + i)), 1.75 * sin(t))
		chick.rotation.y = -t + PI
	for wing: Array in [["AileG", 1.0], ["AileD", -1.0]]:
		(chick.find_child(wing[0], true, false) as Node3D).rotation.z = (0.75 * beat if i > 2 else 0.55 + 0.25 * beat) * wing[1]


func _grand() -> bool:
	return Game.brood == 1 and Game.eggs.size() == Phoenix.LIST.size()


func _chat() -> void:
	match Game.brood:
		0: await _meet()
		1: await _count()
		_: await _say([["Chut ! Ils dorment. Non, celui-là me mord. Mais il DORT.", "Ils m'appellent Maman. Je ne les contredis pas.", "Cinquante ans de recherches… et maintenant, plus une minute de sommeil. Je suis si heureux."].pick_random()])


func _meet() -> void:
	await _say([
		"Hein ? Qui va là ? Un phénix ? … Non. Un lapin. Tant pis.",
		"Cinquante ans que je les cherche ! Les œufs de phénix ! Il y en a cinq. Je les ai comptés, dans un rêve très précis.",
		"Au village, on me dit fou. FOU ! Moi, qui dors dans une coquille pour que la mère me prenne pour l'aîné ! C'est de la science, ça !",
		"Mes genoux ne suivent plus. Mais toi… toi, tu as des genoux de compétition."])
	if await _ask("Tu me retrouves mes cinq œufs ?", ["Promis !", "Plus tard"]) != 0:
		await _say(["Plus tard, plus tard… C'est ce que je me suis dit il y a cinquante ans !"])
		return
	Game.brood = 1
	Game.save()
	await _say(["Un œuf de phénix se cache là où c'est chaud, là où c'est haut, ou là où personne ne regarde jamais.",
		"Si tu sèches, reviens : j'ai rêvé un indice pour chacun."])
	if Game.eggs:
		await _count()


func _count() -> void:
	var fresh := Game.eggs.values().count(1)
	if fresh:
		for id: String in Game.eggs:
			Game.eggs[id] = 2
		Game.save()
		await _say([["Un œuf ! Un VRAI ! Viens là, mon petit.", "Un de plus ! Regarde comme il est tiède. Oh, il a donné un coup de patte !"].pick_random() if fresh == 1 else "%d œufs d'un coup ! Asseyez-moi. Non, ne m'asseyez pas : pas sur eux !" % fresh])
	var left := Phoenix.LIST.filter(func(one): return not Game.eggs.has(one.id))
	if left.is_empty():
		await _hatch()
		return
	if await _ask("Encore %d ! Tu veux un indice ?" % left.size(), ["Oui, un indice", "Non, je cherche"]) == 0:
		await _say([left[_clue % left.size()].hint])
		_clue += 1


## Les cinq œufs tremblent, éclosent, et l'un d'eux laisse une plume.
func _hatch() -> void:
	await _say(["Cinq… Un, deux, trois, quatre, CINQ ! Le compte y est ! Ils… ils bougent !"])
	_step_back()
	world.travelling = true
	world.hud.hide()
	var cam := Camera3D.new()
	cam.fov = 44.0
	world.add_child(cam)
	var over := _nest.global_position + Vector3(0, 0.9, 0)
	cam.look_at_from_position(over + Vector3(2.4, 1.9, -3.6), over)
	await Transition.play(func(): cam.make_current())
	for egg in _laid:
		var jig := egg.create_tween().set_loops(9)
		jig.tween_property(egg, "rotation:x", egg.rotation.x + 0.16, 0.06)
		jig.tween_property(egg, "rotation:x", egg.rotation.x - 0.16, 0.12)
		jig.tween_property(egg, "rotation:x", egg.rotation.x, 0.06)
	for i in 5:
		Music.cue(420 + 90 * i, 1.5)
		await get_tree().create_timer(0.42).timeout
	Game.brood = 2
	Torch.burst(world, over, 60, 6.0, 0.14)
	Music.sfx("catch")
	_fill()
	var closer := create_tween()
	closer.tween_property(cam, "fov", 38.0, 2.2).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(2.6).timeout
	Game.save()
	await Transition.play(func():
		world.player.camera.make_current()
		cam.queue_free())
	world.hud.show()
	world.travelling = false
	world.player.set_controls_enabled(false)
	await _say(["Ils sont cinq ! Ils sont beaux ! Ils ont mis le feu à ma barbe !",
		"Tiens. L'aîné a perdu sa première plume, et je crois que c'est à toi qu'il la donne."])
	await _hand("Plume de phénix", "À ton dernier cœur, face à un boss, elle te relève. Une fois par combat.", Phoenix.plume)
	await _say(["Au village, ils vont bien rire, tiens. Le vieux fou, il avait raison !"])
