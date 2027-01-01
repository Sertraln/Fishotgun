class_name Soir
extends Conte
## Le centre, à chaque retour : un visiteur près de la boutique, un mot de plus de Mamie, de Lionel ou du marchand, et la
## carpe de la fontaine qui tourne un peu plus la tête. À la fin, ceux qu'on a aidés viennent dire au revoir à l'arrêt.
## Et celui qui jette la pièce de la mine dans la fontaine réveille la Carpe Dorée (boss/doree.gd).

const STALL := Vector2(-24.4, -12.4)
const STOP := Vector2(-18.5, 28)
const WATER := Vector2(Plaza.SPOT.x, Plaza.SPOT.z)
## Ceux de l'arrêt, autour de la place du bus : modèle, nom, place.
const FRIENDS := [["scarabraise", "Scarabraise", Vector2(-23.1, 33.0), 1.2], ["pingouverneur", "Pingouverneur", Vector2(-23.1, 35.6), 1.0], ["ouvriere", "Une ouvrière", Vector2(-17.9, 23.4), 1.0],
	["taupe", "Une taupe", Vector2(-23.5, 25.4), 1.0], ["romarin", "Romarin", Vector2(-22.9, 23.0), 1.0]]
var _plaza: Plaza
var _near := false


# --- Où en est le retour ---------------------------------------------------------------

## Combien de boss des zones sont battus, volcan compris : ce qui a changé à la maison.
static func back() -> int:
	return Conte.PAST.filter(func(one): return int(Game.bosses.get(one, 0)) == 2).size()


## La route est connue, et l'on n'est pas encore parti.
static func eve() -> bool:
	return Game.gps and not Game.ending_seen and not Game.story.has("centre.voeu")


## Il a la pièce, il a dit non au bus ou en est revenu : on l'aide un peu, sans rien lui dire.
static func lost() -> bool:
	return Game.items.has("piece") and not Game.story.has("centre.voeu") and (Game.ending_seen or Game.story.has("centre.refus"))


## Ce que l'un d'eux a de neuf à dire, une seule fois ; rien sinon.
static func word(who: String) -> PackedStringArray:
	var id := "centre.%s_%s" % [who, "voeu" if lost() else str(back())]
	if Game.story.has(id) or not Textes.has(id):
		return []
	Game.story[id] = 1
	return Textes.lines(id)


# --- Planter -----------------------------------------------------------------------------

func _build() -> void:
	_plaza = world.get_node("Plaza")
	only(resident("scarabarre", "Scarabarre", STALL, Vector2(-26, -4)), func(): return back() == 1)
	only(resident("pingouaille", "Un pingouin", STALL + Vector2(0.4, 0.2), Vector2(-26, -4)), func(): return back() == 2)
	var bench := Vector2(_plaza.global_position.x, _plaza.global_position.z) + Vector2(cos(Plaza.NAP), sin(Plaza.NAP)) * Plaza.BENCHES
	var bee := resident("ouvriere", "Une ouvrière qui dort", bench, WATER)
	bee.nap = true
	only(bee, func(): return back() == 3)
	for one: Array in FRIENDS:
		only(resident(one[0], one[1], one[2], STOP, one[3]), eve)
	spot("Fontaine", _plaza.global_position + Vector3.UP, "Jeter la pièce", 3.4, _throw, func(): return Game.items.has("piece") and not noted("voeu"))
	spot("SousLaFontaine", _plaza.global_position + Vector3.UP, "Descendre sous la fontaine", 3.4, duel, func(): return noted("voeu") and not beaten(key))


func _arrange() -> void:
	# Un tout petit peu plus vers nous à chaque retour. On ne la voit jamais bouger.
	_plaza.look(0.17 * back(), noted("voeu"))
	for one: Habitant in folk.values():
		one.get_node("Talk").radius = 2.6


func talk(who: Habitant) -> void:
	face(who.title)
	await play("centre." + who.look + ("_adieu" if eve() else ""))


func _process(_delta: float) -> void:
	if not world.player or world.travelling or world.interior or world.cave:
		return
	var here := Vector2(world.player.global_position.x, world.player.global_position.z)
	# La pièce de la mine tinte dans le sac. Une seule fois.
	if Quests.office_ready() and Game.items.has("piece") and not noted("tinte") and here.distance_to(WATER) < 7.0:
		note("tinte")
		Music.cue(1568, 1.0)
		get_tree().create_timer(0.16).timeout.connect(Music.cue.bind(2093, 1.0))
	if eve() and not noted("adieu") and not _near and here.distance_to(STOP) < 6.5 and world.player.is_on_floor():
		_near = true
		later(_farewell)


func _farewell() -> void:
	if noted("adieu"):
		return
	note("adieu")
	await play("centre.adieu")


# --- Le dix millième vœu -------------------------------------------------------------------

func _throw() -> void:
	if noted("voeu"):
		return
	var from: Vector3 = world.player.global_position
	var heart := _plaza.global_position
	var out := ((from - heart) * Vector3(1, 0, 1)).normalized()
	world.player.model.rotation.y = atan2(-out.x, -out.z) + PI
	world.hud.set_overlay_visible(false)
	var eye := Camera3D.new()
	world.add_child(eye)
	eye.fov = 46.0
	# Assez de côté pour que le lapin ne cache ni la carpe ni la pancarte.
	var wide := Transform3D(Basis(), from + out * 3.0 + Vector3.UP * 2.6 - out.cross(Vector3.UP) * 3.2).looking_at(heart + Vector3.UP * 2.1)
	eye.global_transform = wide
	eye.make_current()
	var penny := Node3D.new()
	world.add_child(penny)
	Doree.coin(penny, 0.17)
	Music.cue(1568, 1.4)
	var fly := create_tween()
	fly.tween_method(func(k: float):
		penny.global_position = (from + Vector3.UP * 1.5).lerp(heart + out * 1.2 + Vector3.UP * 0.6, k) + Vector3.UP * 2.6 * sin(k * PI)
		penny.rotation = Vector3(k * 26.0, 0.4, 0), 0.0, 1.0, 1.15)
	await fly.finished
	penny.queue_free()
	Music.sfx("water")
	await wait(1.0)
	# L'eau s'arrête.
	Music.cut()
	_plaza.dry()
	await wait(1.1)
	# De tout près : c'est le compte qui importe, et personne devant.
	var here: Array = world.players.filter(func(one): return one.visible)
	for one in here:
		one.hide()
	eye.global_position = _plaza.to_global(Vector3(1.75, 1.5, 5.2))
	eye.look_at(_plaza.sign_at())
	eye.fov = 26.0
	await wait(0.7)
	_plaza.count("10 000")
	Music.cue(880, 1.0)
	await wait(1.4)
	for one in here:
		one.show()
	eye.global_transform = wide
	eye.fov = 46.0
	note("voeu")
	# Et elle finit de tourner la tête.
	Music.play_file("res://assets/sfx/eboulement.ogg", -10.0, 1.5)
	eye.create_tween().tween_property(eye, "fov", 34.0, 2.2).set_trans(Tween.TRANS_SINE)
	await _plaza.stare(from)
	await wait(0.4)
	await Dialogue.say("La carpe de la fontaine", Textes.lines("centre.paie"), 0.7)
	eye.queue_free()
	world.player.camera.make_current()
	world.hud.set_overlay_visible(true)
	await duel()
