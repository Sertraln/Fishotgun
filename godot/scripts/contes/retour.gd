class_name Retour
extends Conte
## La bonne fin. Le disque violet a tout dit : la Carpe, libre, nous emmène par l'eau jusqu'à la porte du bas. Les
## réserves, la plonge, Papa et Maman (contes/plonge.gd), le Don à l'eau (boss/brochet.gd), et on rentre.
## Ensuite ils vivent là, devant le terrier. Et quand le Fishodex est complet, un matin au bord du lac.

const HOME := Vector2(Burrow.SPOT.x, Burrow.SPOT.z)
## De ce côté du Lac Carotte, face à l'eau.
const SHORE := Vector2(-14, 16)
var _shore := Vector2.ZERO
var _film: Plonge


static func done() -> bool:
	return Game.story.has("terminus.maison")


func _build() -> void:
	var basin := world.get_node("Plaza") as Node3D
	spot("ParLEau", basin.global_position + Vector3.UP, "Suivre la carpe", 3.4, _go, func(): return int(Game.story.get("disquette", 0)) >= 6 and not noted("maison"))
	only(resident("papa", "Papa", HOME + Vector2(-5.2, 8.6), HOME + Vector2(0, 14)), done)
	only(resident("maman", "Maman", HOME + Vector2(-3.7, 9.2), HOME + Vector2(0, 14)), done)
	var lake: Vector2 = FishDB.LAKES[0][2]
	_shore = dry(lake, (lake - SHORE).normalized())
	spot("AuBord", Vector3(_shore.x, world.ground_height(_shore.x, _shore.y) + 0.6, _shore.y), "S'asseoir au bord de l'eau, tous ensemble", 3.0, _morning, func(): return done() and Game.dex_complete())


## Le premier point au sec en reculant depuis l'eau ; « out » : vers le large.
static func dry(from: Vector2, out: Vector2) -> Vector2:
	for i in 160:
		if Trails.depth(from.x, from.y) <= 0.02:
			break
		from -= out * 0.25
	return from


func talk(who: Habitant) -> void:
	face(who.title)
	var full: bool = Game.dex_complete()
	await play("terminus." + who.look + ("_complet" if full else ""))


## Tout le chemin la première fois ; après une défaite, on reprend au début du service.
func _go() -> void:
	var late := Crater.absent(world, world.player.global_position)
	if late or Game.weapon.is_empty():
		world.hud.toast(late if late else Textes.one("boss.sans_arme"))
		return
	# Le Don battu, mais le jeu quitté avant la fin : il ne reste qu'à rentrer.
	if beaten(key):
		await _come_home()
		return
	var hour: float = Game.time_of_day
	if not noted("plonge"):
		# shortcut: en ligne, seul celui qui part voit ce premier film ; l'ouvrir à tous demande sa propre scène partagée.
		await _show(func(film: Plonge): await film.go_in())
		note("plonge")
	await duel()
	if not beaten(key):
		Game.time_of_day = hour


## Après le duel, chez celui qui l'a lancé comme chez les amis en ligne : tout le monde rentre.
func _after() -> void:
	await _come_home()


func _come_home() -> void:
	await _show(func(film: Plonge): await film.come_home())
	note("maison")
	refresh()
	Game.save()


func _morning() -> void:
	var hour: float = Game.time_of_day
	await _show(func(film: Plonge): await film.morning(_shore))
	Game.time_of_day = hour
	note("matin")


## Un film, du fondu au fondu.
func _show(what: Callable) -> void:
	hush()
	world.hud.set_overlay_visible(false)
	world.travelling = true
	var here: Array = world.players.filter(func(one): return one.visible)
	_film = Plonge.new()
	_film.world = world
	world.add_child(_film)
	await what.call(_film)
	await Transition.play(func():
		_film.queue_free()
		for one: Node3D in here:
			one.show()
		world.travelling = false
		world.player.camera.make_current()
		world.hud.set_overlay_visible(true)
		Music.resume_game())
	world.player.set_controls_enabled(false)
