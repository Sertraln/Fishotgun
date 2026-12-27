class_name Scarabraise
extends Scarab
## Scarabraise, le forgeron de Scarabourg. Il trempe les armes dans la lave (Game.flame : les cinq prochaines prises, boss
## compris, frappent une fois et demie plus fort), et forge la pioche volcanique avec les trois morceaux de Scarabert.

const TITLE := "Scarabraise"
const LOOK := preload("res://assets/models/scarabraise.glb")
const SIZE := 1.2
## Un coup de marteau tous les tant.
const PACE := 1.15

var _blow := 0.0
var _hit := false


## Derrière son enclume. « at » et « facing » viennent de la forge (scarab_town.gd).
func plant(w: Node3D, at: Vector2, facing: float) -> void:
	name = "Scarabraise"
	title = TITLE
	pitch = 0.55
	settle(w, LOOK, at, facing, 3.1, [[Vector3(-0.18, 0.325, -0.485), 0.12, 0.33], [Vector3(0.18, 0.325, -0.485), 0.12, -0.33]], Color("5b2f36"), SIZE)


## Il tape, il tape. Il ne s'arrête que pour parler.
func _live(delta: float) -> void:
	if _talking or not Game.motion:
		_arm.rotation.x = lerpf(_arm.rotation.x, 0.0, minf(1.0, delta * 6.0))
		_blow = 0.0
		return
	_blow = fmod(_blow + delta / PACE, 1.0)
	# Il lève lentement, et retombe d'un coup.
	_arm.rotation.x = lerpf(-0.55, 0.75, smoothstep(0.0, 0.72, _blow)) if _blow < 0.72 else lerpf(0.75, -0.55, pow((_blow - 0.72) / 0.13, 2.0)) if _blow < 0.85 else -0.55
	if _blow > 0.85 and not _hit:
		_strike()
	_hit = _blow > 0.85


func _strike() -> void:
	var far: float = world.nearest(global_position).global_position.distance_to(global_position) if world.player else INF
	if far > 34.0:
		return
	Torch.burst(self, Vector3(0.1, 1.25, -0.95), 9, 2.6, 0.06, -7.0, 0.45)
	Music.sfx("anvil", self)


func _chat() -> void:
	if Game.quest == Game.AT_FORGE:
		await _forge()
		return
	await _say([["Hmpf.", "Hmpf. Attention aux moustaches, ça chauffe.", "Hmpf. Parle fort, j'ai du charbon dans les oreilles."].pick_random()])
	while true:
		var choice := await _ask("Qu'est-ce que je te fais ?", ["Une trempe de feu : %d \ue000" % Game.FLAME_PRICE, "Une pioche volcanique", "Un conseil", "Rien, merci"])
		match choice:
			0: await _dip()
			1: await _say(["Déjà faite. Un chef-d'œuvre. Ne la prête à personne."] if Game.has_pickaxe() else
				["La pioche volcanique ? Hmpf. Il me faut trois morceaux de poisson : du fer, du feu, et un manche qui ne brûle pas.", "Scarabert sait lesquels. Il campe au bord du lac, près du pont. Il parle beaucoup, mais il sait."])
			2: await _say(_advice())
			_: return


func _advice() -> PackedStringArray:
	if int(Game.bosses.get("croque_magma", 0)) == 2:
		return ["Tu as fait taire le Croque-Magma. Je dors mieux. Hmpf. Merci."]
	if Game.quest == Game.QUEST_DONE:
		return ["Tu vas voir ce qui ronfle là-haut. Je le vois à tes oreilles.",
			"Alors trempe ton arme d'abord. Lui, il a une armure de lave froide : sans la trempe, autant lui jeter des petits pains.",
			"Une seule trempe tient tout le combat. Garde-la pour lui." if Game.flame == 0 else "Elle est encore chaude, ta trempe. Bien. Vas-y maintenant."]
	return ["Une trempe tient cinq prises. Pas cinq tirs : cinq prises. Garde-la pour les gros.", "Et le jour où tu iras réveiller ce qui ronfle dans le volcan, passe me voir avant. Promets."]


## L'arme plonge dans le four, et ressort en flammes.
func _dip() -> void:
	if Game.flame == Game.FLAME_USES:
		await _say(["Elle est déjà brûlante. Plus chaud que ça, elle coule."])
		return
	if Game.scales < Game.FLAME_PRICE:
		await _say(["%d \ue000. Le charbon, ça se paie. Reviens avec une bourse plus lourde." % Game.FLAME_PRICE])
		return
	Game.buy("flame")
	var mine: String = Weapons.LIST[Game.weapon].name
	await _say(["Donne. … Trois secondes dans la lave, pas une de plus. Un… deux…"])
	Music.sfx("water")
	Torch.burst(self, Vector3(0, 1.4, -0.6), 46, 6.5, 0.12, -6.0)
	Music.sfx("anvil", self)
	_step_back()
	await Transition.play(_make_room)
	var kind := Game.weapon
	var worn := Weapons.skin(kind, Game.arms[kind])
	await _hand("Trempe de feu", "%s frappe une fois et demie plus fort, pendant %d prises. Un boss compte pour une." % [mine, Game.FLAME_USES], func(root: Node3D):
		var gun := MeshInstance3D.new()
		root.add_child(gun)
		Weapons.dress(gun, kind, worn)
		gun.basis = Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0))
		Weapons.ignite(gun))
	await _say(["Voilà. Ne la range pas dans ta poche."] if Game.quest < Game.QUEST_DONE else ["Voilà. Maintenant, va lui dire bonjour de ma part. Fort."])


## Le lapin attend devant la forge, sur le côté : sous l'auvent, le toit cacherait ce qu'il reçoit, et lui, l'enclume.
func _make_room() -> void:
	var at: Vector3 = world.get_node("ScarabTown/Forge").to_global(Vector3(-2.0, 0, -5.8))
	var low: Variant = world.ground_height(at.x, at.z)
	world.player.arrive(Vector3(at.x, low if low != null else at.y, at.z), global_position, true)


## Les trois morceaux passent au four, trois coups de marteau, et la pioche est là.
func _forge() -> void:
	await _say(["Hmpf. Attends. Cette odeur… Des écailles de poisson roc. Un cœur de lave. Du cuir de murène !",
		"Trente ans que j'attends que quelqu'un m'apporte les trois. Pousse-toi, lapin. Regarde bien."])
	_step_back()
	world.travelling = true
	world.hud.hide()
	var cam := Camera3D.new()
	cam.fov = 46.0
	world.add_child(cam)
	var anvil := to_global(Vector3(0, 1.2, -0.95))
	var front := -global_basis.z.normalized()
	cam.look_at_from_position(anvil + front * 4.2 + front.cross(Vector3.UP) * 1.7 + Vector3.UP * 0.9, anvil + Vector3.UP * 0.35)
	await Transition.play(func():
		_make_room()
		cam.make_current())
	for i in 3:
		var bit := Node3D.new()
		world.add_child(bit)
		Beetle.piece(bit, i)
		var from := anvil + front * 1.6 + Vector3.UP * 1.3
		bit.scale = Vector3.ONE * 0.8
		var fall := create_tween()
		fall.tween_method(func(t: float):
			bit.global_position = from.lerp(anvil, t) + Vector3.UP * 0.9 * sin(t * PI)
			bit.rotation.y = t * 7.0, 0.0, 1.0, 0.55)
		await fall.finished
		bit.queue_free()
		Torch.burst(world, anvil, 14, 3.5, 0.09)
		Music.sfx("knock")
	for i in 3:
		var blow := create_tween()
		blow.tween_property(_arm, "rotation:x", 0.85, 0.32).set_trans(Tween.TRANS_SINE)
		blow.tween_property(_arm, "rotation:x", -0.6, 0.09)
		await blow.finished
		Music.sfx("anvil")
		Torch.burst(world, anvil, 26 + 14 * i, 5.0 + i, 0.11)
		await get_tree().create_timer(0.16).timeout
	Game.forge_pickaxe()
	await Transition.play(func():
		world.player.camera.make_current()
		cam.queue_free())
	world.hud.show()
	world.travelling = false
	await Obtained.show_off(world, "Pioche volcanique", "Elle fend la roche de lave comme du beurre.", func(root: Node3D): root.add_child(Beetle.pickaxe()))
	world.player.set_controls_enabled(false)
	await _say(["Hmpf. Ma plus belle. Elle ouvrirait un volcan. Commence par des éboulis.",
		"Il y en a au bout du chemin noir, au sud-ouest du lac. Derrière, quelque chose dort depuis soixante millions d'années. Scarabert en est fou."])
