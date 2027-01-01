class_name Scarabraise
extends Scarab
## Scarabraise, le forgeron de Scarabourg. Il trempe les armes dans la lave (Game.flame : les cinq prochaines prises, boss
## compris, frappent une fois et demie plus fort), et forge la pioche volcanique avec les trois morceaux de Scarabert.

const TITLE := "Scarabraise"
const LOOK := preload("res://assets/models/scarabraise.glb")
## Où retombe le marteau, bras tendu, par rapport à ses pieds ; et l'angle du bras à ce moment-là.
const REACH := Vector3(0.82, 0, -0.77)
const DOWN := -1.52
## Un coup de marteau tous les tant.
const PACE := 1.15

var _blow := 0.0
var _hit := false


## Derrière son enclume. « at » et « facing » viennent de la forge (scarab_town.gd).
func plant(w: Node3D, at: Vector2, facing: float) -> void:
	name = "Scarabraise"
	title = TITLE
	pitch = 0.55
	settle(w, LOOK, at, facing, 3.4)


## Il tape, il tape. Il ne s'arrête que pour parler.
func _live(delta: float) -> void:
	if _talking or not Game.motion:
		_arm.rotation.x = lerpf(_arm.rotation.x, 0.0, minf(1.0, delta * 6.0))
		_blow = 0.0
		return
	_blow = fmod(_blow + delta / PACE, 1.0)
	# Il lève lentement, et retombe d'un coup.
	_arm.rotation.x = lerpf(DOWN, 0.5, smoothstep(0.0, 0.72, _blow)) if _blow < 0.72 else lerpf(0.5, DOWN, pow((_blow - 0.72) / 0.13, 2.0)) if _blow < 0.85 else DOWN
	if _blow > 0.85 and not _hit:
		_strike()
	_hit = _blow > 0.85


func _strike() -> void:
	var far: float = world.nearest(global_position).global_position.distance_to(global_position) if world.player else INF
	if far > 34.0:
		return
	Torch.burst(self, REACH + Vector3.UP * 0.95, 9, 2.6, 0.06, -7.0, 0.45)
	# L'enclume ne chante qu'une fois la lave revenue.
	Music.sfx("anvil" if Cendres.cleared() else "knock", self)


func _chat() -> void:
	if Game.quest == Game.AT_FORGE:
		await _forge()
		return
	await _say([Textes.any("scarabraise.bonjour")])
	while true:
		var choice := await _ask(Textes.question("scarabraise.choix"), Textes.answers("scarabraise.choix", {"prix": roundi(Game.FLAME_PRICE * Game.share())}))
		match choice:
			0: await _dip()
			1: await _say(Textes.lines("scarabraise.pioche_faite") if Game.has_pickaxe() else
				Textes.lines("scarabraise.pioche"))
			2: await _say(_advice())
			_: return


func _advice() -> PackedStringArray:
	if int(Game.bosses.get("croque_magma", 0)) == 2:
		return Textes.lines("scarabraise.boss_battu")
	if Game.quest == Game.QUEST_DONE:
		return Textes.lines("scarabraise.conseil_boss") + Textes.lines("scarabraise.garde_la" if Game.flame == 0 else "scarabraise.encore_chaude")
	return Textes.lines("scarabraise.conseil")


## L'arme plonge dans le four, et ressort en flammes.
func _dip() -> void:
	if Game.flame == Game.FLAME_USES:
		await _say(Textes.lines("scarabraise.deja_brulante"))
		return
	if Game.scales < Game.cost("flame"):
		await _say(Textes.lines("scarabraise.trop_cher", {"prix": Game.cost("flame")}))
		return
	Game.buy("flame")
	var mine: String = Weapons.LIST[Game.weapon].name
	await _say(Textes.lines("scarabraise.trempe"))
	Music.sfx("water")
	Torch.burst(self, Vector3(0, 1.4, -0.6), 46, 6.5, 0.12, -6.0)
	Music.sfx("anvil", self)
	_step_back()
	await Transition.play(_make_room)
	var kind := Game.weapon
	var worn := Weapons.skin(kind, Game.arms[kind])
	await _hand("objet.trempe", func(root: Node3D):
		var gun := MeshInstance3D.new()
		root.add_child(gun)
		Weapons.dress(gun, kind, worn)
		gun.basis = Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0))
		Weapons.ignite(gun), {"arme": mine, "prises": Game.FLAME_USES})
	await _say(Textes.lines("scarabraise.trempe_faite") if Game.quest < Game.QUEST_DONE else Textes.lines("scarabraise.trempe_faite_boss"))


## Le lapin attend devant la forge, sur le côté : sous l'auvent, le toit cacherait ce qu'il reçoit, et lui, l'enclume.
func _make_room() -> void:
	var at: Vector3 = world.get_node("ScarabTown/Forge").to_global(Vector3(-2.0, 0, -5.8))
	var low: Variant = world.ground_height(at.x, at.z)
	world.player.arrive(Vector3(at.x, low if low != null else at.y, at.z), global_position, true)


## Les trois morceaux passent au four, trois coups de marteau, et la pioche est là.
func _forge() -> void:
	await _say(Textes.lines("scarabraise.les_morceaux"))
	_step_back()
	world.travelling = true
	world.hud.hide()
	var cam := Camera3D.new()
	cam.fov = 46.0
	world.add_child(cam)
	var anvil := to_global(REACH + Vector3.UP * 0.95)
	var front := -global_basis.z.normalized()
	cam.look_at_from_position(anvil + front * 4.2 + front.cross(Vector3.UP) * 1.7 + Vector3.UP * 0.9, anvil + Vector3.UP * 0.35)
	await Transition.play(func():
		_make_room()
		cam.make_current())
	for i in 3:
		var bit := Node3D.new()
		world.add_child(bit)
		Tresors.put(bit, Beetle.PIECES[i].trim_prefix("objet."))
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
		blow.tween_property(_arm, "rotation:x", 0.6, 0.32).set_trans(Tween.TRANS_SINE)
		blow.tween_property(_arm, "rotation:x", DOWN, 0.09)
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
	await Obtained.show_off(world, "objet.pioche", func(root: Node3D): root.add_child(Beetle.pickaxe()))
	world.player.set_controls_enabled(false)
	await _say(Textes.lines("scarabraise.pioche_donnee"))
