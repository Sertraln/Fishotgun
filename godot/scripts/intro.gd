extends Cinema
## Le début de l'histoire. La nuit de la naissance, une voiture noire quitte le terrier et un Fishodex tombe ;
## Mamie le ramasse, et raconte un voyage aux quatre petits. Suivent les photos de leur enfance avec elle,
## l'anniversaire de ce matin, et le Fishodex qui change de mains. Tout se joue dans les vrais décors :
## le devant du terrier (burrow.gd), sa rive et l'intérieur (den.gd). Aucun plan ne passe tout seul.
## Le joueur, lui, n'apprend rien de plus que ce que Mamie veut bien dire.

const FISHODEX := preload("res://assets/models/fishodex.glb")
## Dans l'ordre de Den.KIDS.
const KIDS := [preload("res://assets/models/pruneau.glb"), preload("res://assets/models/civet.glb"), preload("res://assets/models/terrine.glb"), preload("res://assets/models/moutarde.glb")]
const WICKER := Color("b9793f")
## La taille des petits à chaque trait de la toise.
const AGES := [0.42, 0.55, 0.70, 0.80]
## Le fauteuil (den.gd), le panier devant le feu, et la rive en face du terrier.
const CHAIR := Vector3(-1.75, 0, 0.05)
const BASKET := Vector3(-2.75, 0, 1.45)
const SHORE := Vector3(-55.2, 0, -5.4)
## Là où les tout-petits font la course : devant le fauteuil, loin des tabourets.
const TRACK := Vector3(-2.75, 0, 2.2)
## Entre deux coups de patte dans la pelote, en secondes.
const KICK := 1.35

var den: Den
var ui: CanvasLayer
var black: ColorRect
var _halt: CutscenePause
var _frame: Control
var _caption: Label
## Ce qui bouge dans le plan en cours, tant que le joueur lit : reçoit le temps écoulé.
var _beat := Callable()
var _clock := 0.0
## Le décor du plan en cours : tout ce qu'on y pose part avec lui.
var _set: Node3D
var _hour := 0.0
var _done := false
## Rien ne bouge en cadence : chacun lit son hasard à un autre endroit.
var _noise := FastNoiseLite.new()


## Une tête de petit : plus grosse que celle d'un grand.
class BigHead extends SkeletonModifier3D:
	var by := 1.0

	func _process_modification_with_delta(_delta: float) -> void:
		get_skeleton().set_bone_pose_scale(get_skeleton().find_bone("Os"), Vector3.ONE * by)


## La patte droite qui frappe la pelote, par-dessus la course.
class Kick extends SkeletonModifier3D:
	var swing := 0.0
	var back := 0.0

	func _process_modification_with_delta(_delta: float) -> void:
		if swing + back <= 0.0:
			return
		var skel := get_skeleton()
		var leg := skel.find_bone("Os.003.R")
		var pose := skel.get_bone_rest(leg).basis.get_rotation_quaternion()
		skel.set_bone_pose_rotation(leg, skel.get_bone_pose_rotation(leg).slerp(Quaternion(Vector3.RIGHT, 1.45 * swing - 0.7 * back) * pose, clampf(swing + back, 0.0, 1.0)))


## À lancer au terrier, écran noir. « from » : « » au début, « album » pour l'enfance seule, « birthday » pour ce matin.
func play(w: Node3D, from := "") -> void:
	name = "Intro"
	world = w
	den = w.interior
	dust = Color(0.62, 0.48, 0.36, 0.8)
	_hour = Game.time_of_day
	den.busy = true
	den.hint.hide()
	world.travelling = true
	world.player.set_controls_enabled(false)
	world.player.stop_momentum()
	world.player.hide()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_build_ui()
	cam = Camera3D.new()
	add_child(cam)
	cam.make_current()
	if from == "":
		await _night()
		await _cradle()
	if from != "birthday":
		await _album()
	if from == "album":
		Transition.play(close)
		return
	await _birthday()
	await _gift()
	close()


func _process(delta: float) -> void:
	_clock += delta
	if _beat.is_valid():
		_beat.call(_clock)


# --- La nuit de la naissance ---------------------------------------------------------------

func _night() -> void:
	Music.cut()
	await _title("Il y a dix-huit années de lapin…")
	_outside(22.6)
	var home: Node3D = world.burrow
	var car := _car(_set, Vector3(-3.7, 0, 8.3), PI / 2.0)
	var motor := Music.play_file("res://assets/sfx/bus_motor.mp3", -16.0, 0.7, true)
	# Au ras du chemin : une roue, un bout d'aile, et la porte au fond.
	_cut(_shot(home, Vector3(0.5, 0.42, 12.4), Vector3(-0.1, 1.25, 5.0)), 48.0)
	await _shade(0.0, 1.6)
	await _pause(0.7)
	# La malle, mal fermée, s'ouvre d'un coup ; le livre en saute et tombe sur le chemin, la couverture vers le ciel.
	var lid: Node3D = car.find_child("Couvercle", true, false)
	var book := _cast(FISHODEX, _set)
	var land := Vector3(0.75, 0.09, 9.9)
	var inside := _set.to_local(car.to_global(Vector3(0.1, 1.25, 2.98)))
	book.transform = Transform3D(Basis.from_euler(Vector3(0.3, PI, 0.2)).scaled(Vector3.ONE * 0.62), inside)
	book.hide()
	Music.sfx("lever")
	_shake(car)
	await create_tween().tween_property(lid, "rotation:x", -1.7, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).finished
	await _pause(0.25)
	_shake(car)
	book.show()
	Music.foley("etoffe", -4.0)
	var hop := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	hop.tween_property(book, "position", inside + Vector3(0.60, 0.62, 0.40), 0.34)
	hop.tween_property(book, "scale", Vector3.ONE * 0.85, 0.34)
	await hop.finished
	var flat := Quaternion.from_euler(Vector3(PI / 2.0, PI, 0.5))
	var fall := create_tween().set_parallel()
	fall.tween_property(book, "position:y", land.y, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(book, "position:x", land.x, 0.42)
	fall.tween_property(book, "position:z", land.z, 0.42)
	fall.tween_property(book, "quaternion", flat, 0.42)
	fall.tween_property(lid, "rotation:x", -1.35, 0.42)
	await fall.finished
	Music.sfx("slam")
	_dust(_set, land, 9, 0.5, 1.1)
	await _pause(0.9)
	Music.sfx("bus")
	# Au démarrage, le couvercle retombe tout seul.
	create_tween().tween_property(lid, "rotation:x", 0.0, 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_roll(car, 34.0, 3.6, Tween.TRANS_QUAD, Tween.EASE_IN, true)
	create_tween().tween_property(motor, "volume_db", -60.0, 3.4)
	await _pause(2.7)
	# Trop tard : la porte s'ouvre, et elle trottine aussi vite qu'elle peut.
	var glow := Props.lamp(_set, Vector3(0, 1.6, 5.0), Color("ffd27a"), 6.5, 0.0)
	create_tween().tween_property(glow, "light_energy", 1.7, 0.15)
	Music.sfx("knock")
	create_tween().tween_property(home.get_node("Battant"), "rotation:y", -1.75, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await _pause(0.3)
	var mamie := _rabbit(Mamie.MODEL, Vector3(0, 0.12, 3.0), PI, Mamie.SIZE)
	_act(mamie, "walk", 1.35)
	var her: Alive = mamie.get_meta("alive")
	her.eyes = "wide"
	her.mouth = "o"
	var run := create_tween()
	run.tween_property(mamie, "position", Vector3(0.1, 0.1, 5.3), 1.0)
	run.tween_property(mamie, "position", land + Vector3(-0.35, -0.09, -1.15), 1.9)
	await run.finished
	motor.queue_free()
	car.hide()
	_act(mamie, "reste")
	await _look(her, -0.9, 0.0, 0.3)
	var wave := _beckon(mamie)
	await _tell(Mamie.TITLE, ["Attendez ! … Revenez !"])
	wave.wanted = 0.0
	her.eyes = "sad"
	her.mouth = "frown"
	await _pause(0.5)
	her.eyes = "down"
	await _look(her, 0.0, -0.45, 0.45)
	await _pause(0.3)
	var arms := _hold(mamie, book, 0.0)
	await create_tween().tween_property(mamie, "rotation:x", -0.35, 0.35).set_trans(Tween.TRANS_SINE).finished
	Music.foley("etoffe", -8.0)
	create_tween().tween_property(mamie, "rotation:x", 0.0, 0.5).set_trans(Tween.TRANS_SINE)
	var lift := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	lift.tween_property(book, "position", mamie.position + Vector3(0, 0.42, 0.72), 0.6)
	lift.tween_property(book, "quaternion", Quaternion.from_euler(Vector3(-0.35, PI, 0)), 0.6)
	arms.wanted = 1.0
	_glide(_shot(home, Vector3(-0.75, 1.3, 12.6), Vector3(0.45, 0.72, 8.8)), 2.6)
	await lift.finished
	await _tell(Mamie.TITLE, ["« Le paradis vous attend au Terminus ! »…"])
	her.eyes = "wide"
	her.mouth = "wavy"
	_look(her, 0.0, -0.1, 0.2)
	await _tell(Mamie.TITLE, ["Oh non. Non, non, non…"])
	Music.cue(990, 1.2)
	her.mouth = "o"
	await _look(her, 2.4, 0.1, 0.35)
	await _tell("Le terrier", ["Ouiiin ! Ouiiiiin !"], 1.9)
	her.eyes = "sad"
	await _shade(1.0, 1.0)


## Devant le feu : quatre petits dans un panier, et le premier mensonge.
func _cradle() -> void:
	_inside()
	Music.play_cutscene("res://assets/music/take_a_nap.mp3")
	_cut(_shot(den, Vector3(-1.3, 1.7, 5.7), Vector3(-2.35, 0.72, 0.4)), 46.0)
	_basket()
	var babies: Array[Node3D] = []
	for i in 4:
		var baby := _kid(i, BASKET + Vector3([-0.18, 0.54, -0.74, 0.16][i], 0.02 + [0.0, 0.0, 0.10, 0.12][i], [0.24, 0.18, -0.16, -0.24][i]), [3.2, 3.8, 3.0, 3.9][i], 0.36, 1.28)
		babies.append(baby)
	# Le livre, posé sur l'accoudoir.
	var book := _cast(FISHODEX, _set)
	book.transform = Transform3D(Basis.from_euler(Vector3(-PI / 2.0, 0.3, 0)).scaled(Vector3.ONE * 0.62), Vector3(-1.05, 1.0, 0.75))
	den.mamie.put_down(true)
	den.mamie.feel("sad", "own")
	# Un qui dort, un qui rit, un qui pleure, et Pruneau qui regarde tout.
	for i in 4:
		var one: Alive = babies[i].get_meta("alive")
		one.eyes = ["open", "shut", "happy", "shut"][i]
		one.mouth = ["o", "own", "own", "big"][i]
	_company(babies, [den.mamie.wool, book])
	_beat = func(t: float):
		# Chacun gigote à sa façon, avec des pauses ; celui qui pleure se secoue vraiment.
		for i in 4:
			var fuss := maxf(0.0, _whim(i, t * 0.5) * 1.6) if i < 3 else 0.7 + 0.3 * _whim(i, t)
			babies[i].rotation.z = [0.10, 0.03, 0.16, 0.13][i] * sin(t * [2.3, 1.1, 3.4, 6.1][i] + i) * fuss
			babies[i].rotation.x = 0.10 * _whim(i + 9, t * 0.6)
			babies[i].position.y = [0.02, 0.02, 0.12, 0.14][i] + [0.05, 0.01, 0.07, 0.03][i] * absf(sin(t * [2.0, 1.1, 3.1, 6.1][i])) * fuss
		den.mamie.gaze = Vector3(-0.30, 0.05 + 0.30 * _whim(20, t * 0.35), 0.05 * _whim(21, t * 0.3))
	await _shade(0.0, 1.4)
	_glide(_shot(den, Vector3(-1.6, 1.5, 5.0), Vector3(-2.35, 0.68, 0.4)), 9.0)
	await _pause(0.6)
	await _tell(Mamie.TITLE, ["Chhht… Voilà, voilà. Mamie est là.", "Civet. Terrine. Moutarde. Et toi, la petite tache sur l'œil… Pruneau."])
	# Du bout de la patte, il disparaît derrière le fauteuil.
	Music.foley("etoffe", -4.0)
	var from := book.position
	create_tween().tween_method(func(t: float):
		book.position = from.lerp(Vector3(-1.2, 0.2, -1.1), t) + Vector3.UP * 1.1 * sin(t * PI), 0.0, 1.0, 0.8).set_trans(Tween.TRANS_SINE)
	await _pause(1.0)
	(babies[3].get_meta("alive") as Alive).mouth = "o"
	(babies[3].get_meta("alive") as Alive).eyes = "open"
	den.mamie.feel("wide", "wavy")
	await _tell(Mamie.TITLE, ["Papa et Maman ? Ils sont… en voyage."])
	den.mamie.feel("sad", "wavy")
	await _tell(Mamie.TITLE, ["Voilà. C'est ça. En voyage."])
	await _shade(1.0, 1.0)


func _basket() -> void:
	Props.turned(_set, [Vector2(0.62, 0), Vector2(0.80, 0.16), Vector2(0.86, 0.34), Vector2(0.80, 0.34), Vector2(0.72, 0.16), Vector2(0, 0.10)], BASKET, WICKER, 24)
	for i in 24:
		var a := TAU * i / 24
		Props.part(_set, "ball", BASKET + Vector3(cos(a) * 0.84, 0.35, sin(a) * 0.84), Vector3(0.24, 0.10, 0.14), WICKER.lightened(0.18) if i % 2 else WICKER.darkened(0.15)).rotation.y = -a + PI / 2.0
	Props.part(_set, "ball", BASKET + Vector3.UP * 0.12, Vector3(1.45, 0.3, 1.45), Den.CREAM)


# --- L'album -------------------------------------------------------------------------------

func _album() -> void:
	Music.play_cutscene("res://assets/music/kalimba.mp3")
	_first_steps()
	_photo("La première année")
	await _shade(0.0, 0.7)
	await _tell(Mamie.TITLE, ["Vous avez couru avant de savoir marcher. Et ma pelote avec vous."])
	_growing()
	_photo("De deux à neuf ans")
	await _pause(1.0)
	await _tell(Mamie.TITLE, ["Chaque année, un trait de plus sur la toise.", "J'ai dû changer de crayon trois fois."])
	await _by_the_lake()
	await _shade(1.0, 0.9)
	_frame.hide()


## Moutarde a volé la pelote de Mamie : il la pousse à coups de patte, les trois autres lui courent après.
func _first_steps() -> void:
	_inside()
	den.mamie.feel("happy", "big")
	den.mamie.lose_wool(true)
	var pack: Array[Node3D] = []
	for i in 4:
		pack.append(_kid(i, TRACK, 0.0, AGES[0], 1.22))
		_act(pack[i], "walk", [2.3, 2.0, 2.15, 2.5][i])
		var one: Alive = pack[i].get_meta("alive")
		one.stare = den.mamie.wool
		one.mouth = ["big", "own", "o", "own"][i]
		one.eyes = ["open", "open", "open", "happy"][i]
	var kick := Kick.new()
	pack[3].find_children("*", "Skeleton3D", true, false)[0].add_child(kick)
	# Où en est un coureur : chacun prend le virage un peu plus large ou plus serré.
	var lap := func(a: float, i: int, t: float) -> Vector3:
		var wide := 1.0 + 0.09 * _whim(i, t * 0.45)
		return TRACK + Vector3(cos(a) * 1.12 * wide, 0, sin(a) * 0.86 * wide)
	var ball: Node3D = den.mamie.wool
	_beat = func(t: float):
		var lead := t * 1.45 + 0.25 * sin(t * 0.7)
		# Un coup de patte : la pelote file, rebondit deux fois, ralentit, et il la rattrape.
		var k := fposmod(t, KICK) / KICK
		var ahead_by := 0.36 + 2.0 * k * (1.0 - k)
		var at: Vector3 = lap.call(lead + ahead_by, 3, t)
		var bounce := absf(sin(minf(k * 2.4, 2.0) * PI)) * (0.34 if k < 0.417 else 0.12)
		ball.global_position = den.to_global(at + Vector3.UP * (0.18 + bounce))
		var way_on: Vector3 = lap.call(lead + ahead_by + 0.05, 3, t) - at
		ball.global_basis = Basis(Vector3.UP, atan2(-way_on.x, -way_on.z)) * Basis(Vector3.RIGHT, -(lead + ahead_by) * 5.5)
		# La patte part juste avant la pelote et revient juste après.
		var foot := wrapf(k, -0.5, 0.5)
		kick.swing = smoothstep(-0.20, -0.02, foot) * (1.0 - smoothstep(0.02, 0.22, foot))
		kick.back = smoothstep(-0.34, -0.20, foot) * (1.0 - smoothstep(-0.20, -0.08, foot))
		for i in 4:
			var a: float = lead - [0.95, 1.85, 2.75, 0.0][i] - (0.16 * _whim(i + 4, t * 0.5) if i < 3 else 0.0)
			var here: Vector3 = lap.call(a, i, t)
			var ahead: Vector3 = lap.call(a + 0.12, i, t) - here
			var stride := sin(t * [9.4, 8.1, 8.8, 10.3][i] + i * 1.9)
			pack[i].position = here + Vector3.UP * 0.08 * absf(stride)
			pack[i].rotation = Vector3(0.10 * stride, atan2(-ahead.x, -ahead.z), 0.13 + 0.05 * stride)
			if i == 3:
				# Il se penche en arrière pour frapper.
				pack[i].rotation.x += 0.30 * kick.swing - 0.12 * kick.back
		var way := den.mamie.to_local(ball.global_position)
		den.mamie.gaze = Vector3(-0.22, clampf(atan2(-way.x, -way.z), -0.8, 0.8), 0.06 * sin(t * 1.3))
	_cut(_shot(den, Vector3(-3.9, 3.0, 7.8), Vector3(-2.35, 0.12, 1.1)), 41.0)
	_glide(_shot(den, Vector3(-3.3, 2.8, 7.5), Vector3(-2.35, 0.12, 1.1)), 12.0)


## La toise : à chaque trait ils prennent une taille, puis ils attendent le joueur.
func _growing() -> void:
	_inside()
	den.mamie.put_down(true)
	var row: Array[Node3D] = []
	for i in 4:
		row.append(_kid(i, Vector3(0.35 + [-0.72, -1.95, 0.72, 1.95][i], 0, Den.EDGE + 0.6), PI + [0.08, 0.2, -0.08, -0.2][i], AGES[0], 1.22))
	_cut(_shot(den, Vector3(0.48, 1.8, 0.85), Vector3(0.40, 0.55, Den.EDGE + 0.5)), 63.0)
	var grow := _set.create_tween()
	for i in den.notches.size():
		den.notches[i].visible = i == 0
	for step in range(1, AGES.size()):
		grow.tween_interval(0.95)
		grow.tween_callback(func():
			Music.cue(520 + 130 * step, 1.25)
			den.notches[step].show()
			for i in 4:
				(row[i].get_meta("head") as BigHead).by = lerpf(1.22, 1.0, step / 3.0))
		for i in 4:
			var pop := grow.parallel() if i else grow
			pop.tween_property(row[i], "scale", Vector3.ONE * AGES[step], 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_company(row, [den.to_global(Vector3(0.45, 1.5, Den.EDGE + 0.2)), den.to_global(Vector3(0.45, 1.6, 1.3))])
	(row[2].get_meta("alive") as Alive).mouth = "o"
	_beat = func(t: float):
		# Ils se tortillent un peu ; tenir en place, c'est long.
		for i in 4:
			row[i].rotation.z = 0.05 * _whim(i, t * 0.6)
			row[i].rotation.x = 0.04 * _whim(i + 5, t * 0.5)


## La première pêche. Pruneau y reçoit le flotteur de Papa ; Moutarde boit la tasse, et ça n'inquiète que Mamie.
func _by_the_lake() -> void:
	_outside(10.5)
	_set.global_position = Vector3.ZERO
	var level: float = world.water_level(SHORE.x, SHORE.z + 4.0)
	var line: Array[Node3D] = []
	var rods: Array[Node3D] = []
	var grips: Array[Grip] = []
	for i in 3:
		var at := SHORE + Vector3([0.2, -1.2, 1.55][i], 0, [0.0, -0.4, -0.1][i])
		at.y = _floor(at)
		line.append(_kid(i, at, PI + [0.0, -0.10, 0.12][i], AGES[2], 1.1))
		rods.append(_rod(at, level, i))
		grips.append(Grip.give(line[i], rods[i].get_node("Bas"), rods[i].get_node("Haut")))
		(line[i].get_meta("alive") as Alive).sights = [rods[i].get_node("Bouchon"), rods[i].get_node("Bouchon"), SHORE + Vector3(0, 1.0, 9.0)]
	(line[1].get_meta("alive") as Alive).eyes = "down"
	var float_: Node3D = line[0].find_child("Flotteur", true, false)
	float_.hide()
	# Loin à droite des lignes : il coule, il remonte, il fait de grands signes.
	var deep := SHORE + Vector3(4.15, 0, 1.9)
	deep.y = level
	var swimmer := _kid(3, deep, PI, AGES[2], 1.1)
	var gasp: Alive = swimmer.get_meta("alive")
	var hands: Array[Node3D] = [Node3D.new(), Node3D.new()]
	for one in hands:
		_set.add_child(one)
	Grip.give(swimmer, hands[0], hands[1]).elbow = Vector3(1.0, 0.2, -0.2)
	# Mamie, au bord, les pattes jointes sous le menton.
	var mamie := _rabbit(Mamie.MODEL, SHORE + Vector3(2.95, 0, -0.55), 0.0, Mamie.SIZE)
	mamie.position.y = _floor(mamie.position)
	mamie.rotation.y = atan2(-(deep - mamie.position).x, -(deep - mamie.position).z) + 0.35
	var her: Alive = mamie.get_meta("alive")
	her.eyes = "wide"
	her.mouth = "o"
	her.stare = swimmer
	var hands_up := _clap(mamie)
	var carp := FishSprite.make(FishDB.get_fish(0).id, 0.75, 0, 0.15)
	_set.add_child(carp)
	var churn := Splash.churn(_set, 0.88)
	var wet := [0.0]
	# De combien la canne de Pruneau est couchée.
	var laid := [0.0]
	_beat = func(t: float):
		# Il s'enfonce jusqu'aux oreilles, puis jaillit en avalant de l'air.
		var up := sin(t * 2.7) * 0.5 + sin(t * 4.3 + 1.0) * 0.22
		swimmer.position = Vector3(deep.x + 0.16 * _whim(3, t * 0.7), level - 0.50 + 0.28 * up, deep.z + 0.12 * _whim(6, t * 0.6))
		swimmer.rotation = Vector3(0.22 * sin(t * 3.1), PI + 0.5 * _whim(8, t * 0.5), 0.24 * sin(t * 2.2 + 0.6))
		gasp.eyes = "wide" if up > -0.25 else "shut"
		gasp.mouth = "big" if up > 0.05 else "o"
		for i in 2:
			var a := t * 7.4 + i * 2.6
			hands[i].position = swimmer.position + swimmer.basis.orthonormalized() * Vector3((0.36 if i else -0.36) + 0.08 * cos(a), 0.92 + 0.20 * sin(a), -0.16)
		churn.position = Vector3(swimmer.position.x, level, swimmer.position.z)
		# Elle se balance d'une patte sur l'autre ; les trois autres ont tout leur temps.
		mamie.rotation.z = 0.05 * sin(t * 2.4)
		for one: Array in [[hands_up.right, -1.0], [hands_up.left, 1.0]]:
			(one[0] as Node3D).position = Vector3(0.09 * one[1], 1.10 + 0.012 * sin(t * 5.0), -0.47)
		for i in 3:
			rods[i].rotation.x = 0.035 * sin(t * [1.1, 0.8, 1.3][i] + i * 2.0) + (laid[0] if i == 0 else 0.0)
			line[i].rotation.z = 0.03 * _whim(i, t * 0.4)
		# Un poisson nargue tout le monde, toutes les trois secondes.
		var hop := fposmod(t, 3.2)
		var k := minf(hop / 0.95, 1.0)
		carp.visible = k < 1.0
		carp.position = Vector3(SHORE.x + lerpf(-3.4, -1.9, k), level + 5.6 * k * (1.0 - k), SHORE.z + 1.9)
		carp.rotation.z = lerpf(1.0, -1.0, k)
		if carp.visible != (wet[0] > 0.0):
			wet[0] = 1.0 - wet[0]
			Splash.burst(_set, Vector3(carp.position.x, level, carp.position.z), 0.5)
	_photo("La neuvième année")
	var view := func(from: Vector3, at: Vector3) -> Transform3D: return Transform3D(Basis.IDENTITY, SHORE + from).looking_at(SHORE + at)
	_cut(view.call(Vector3(2.4, 2.0, 7.7), Vector3(1.5, -0.35, 0.0)), 46.0)
	_glide(view.call(Vector3(1.9, 1.9, 7.4), Vector3(1.5, -0.35, 0.0)), 12.0)
	await _pause(0.8)
	await _tell(Mamie.TITLE, ["Votre première pêche ! Moutarde était dans l'eau avant sa ligne."])
	await _tell("Moutarde", ["Glou… Tout va bien ! Glou glou…"], 1.5)
	# Pruneau pose sa canne par terre, et le flotteur apparaît autour de son cou.
	for s: float in [-1.0, 1.0]:
		var palm := Node3D.new()
		line[0].add_child(palm)
		palm.position = Vector3(0.24 * s, 0.76, -0.40)
		if s < 0.0:
			grips[0].right = palm
		else:
			grips[0].left = palm
	var down := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	down.tween_property(rods[0], "position", rods[0].position + Vector3(-0.55, -0.44, -0.1), 0.4)
	down.tween_method(func(k: float): laid[0] = k, 0.0, 0.66, 0.4)
	float_.show()
	Music.cue(990, 1.3)
	var own: Alive = line[0].get_meta("alive")
	own.sights = []
	own.eyes = "happy"
	own.mouth = "big"
	create_tween().tween_method(func(k: float): line[0].scale = Vector3.ONE * AGES[2] * (1.0 + 0.12 * sin(k * PI)), 0.0, 1.0, 0.4)
	_glide(view.call(Vector3(0.32, 0.98, 2.75), Vector3(0.2, 0.42, 0.0)), 2.2)
	await _pause(0.6)
	await _tell(Mamie.TITLE, ["Et toi, Pruneau, tu as eu le flotteur de ton papa. Tu ne l'as plus jamais quitté."])


## Une canne, son fil et son bouchon rouge. « Bas » et « Haut » : où la tenir.
func _rod(at: Vector3, level: float, i: int) -> Node3D:
	var rod := Node3D.new()
	_set.add_child(rod)
	var hand := at + Vector3(0.0, 0.50, 0.44)
	rod.position = hand
	var tip := Vector3(0.12 * (i - 1), 1.15, 1.6)
	var out := Vector3(tip.x, level + 0.03 - hand.y, tip.z + 0.9)
	Props.root(rod, [Vector3(0, -0.10, -0.16), tip * 0.5 + Vector3.UP * 0.08, tip], 0.07, 0.03, Den.PLANK)
	Props.root(rod, [tip, tip.lerp(out, 0.5) + Vector3(0, -0.1, 0), out], 0.012, 0.012, Den.CREAM)
	Props.part(rod, "ball", out, Vector3.ONE * 0.13, Color("d8483f")).name = "Bouchon"
	for one: Array in [["Bas", Vector3(-0.05, -0.05, -0.05)], ["Haut", Vector3(0.05, 0.08, 0.10)]]:
		var spot := Node3D.new()
		spot.name = one[0]
		rod.add_child(spot)
		spot.position = one[1]
	return rod


# --- Ce matin ------------------------------------------------------------------------------

func _birthday() -> void:
	_inside()
	Game.time_of_day = _hour
	Music.play_cutscene("res://assets/music/life_is_awesome.mp3")
	den.mamie.hide()
	den.mamie.put_down(true)
	den.posy.hide()
	var table := Den.TABLE
	var party: Array[Node3D] = []
	# Tous en fer à cheval, tournés vers le gâteau : Pruneau au milieu, Civet et Terrine sur leurs tabourets,
	# Moutarde et Mamie debout aux deux bouts. Les places de devant restent à la caméra.
	for i in 3:
		var a: float = TAU * [2, 1, 3][i] / 5 + PI / 2 + 0.63
		var seat := table + Vector3(cos(a), 0, sin(a)) * 1.78
		var who := _rabbit(KIDS[i], seat + Vector3.UP * (0.49 - SitPose.BASE), PI / 2.0 - a, 1.0)
		SitPose.freeze(who, true)
		SitPose.apply(who, true)
		party.append(who)
	var cake := table + Vector3(0.02, 0.86, 0.10)
	for one: Array in [[KIDS[3], 1.86, 1.0], [Mamie.MODEL, -1.86, Mamie.SIZE]]:
		var spot := table + Vector3(-sin(one[1]), 0, -cos(one[1])) * 2.1
		party.append(_rabbit(one[0], spot, atan2(-(cake - spot).x, -(cake - spot).z) - 0.5 * signf(one[1]), one[2]))
	Props.turned(_set, [Vector2(0.44, 0), Vector2(0.44, 0.02), Vector2(0, 0.02)], cake, Den.CREAM)
	Props.turned(_set, [Vector2(0.36, 0), Vector2(0.38, 0.05), Vector2(0.38, 0.22), Vector2(0.34, 0.27), Vector2(0, 0.27)], cake, Color("d98a4a"))
	Props.turned(_set, [Vector2(0.385, 0.17), Vector2(0.37, 0.27), Vector2(0.32, 0.30), Vector2(0, 0.30)], cake, Den.CREAM)
	var flames: Array[MeshInstance3D] = []
	for i in 18:
		var a := TAU * i / 12.0 if i < 12 else TAU * i / 6.0
		var foot := cake + Vector3(cos(a), 0, sin(a)) * (0.29 if i < 12 else 0.14) + Vector3.UP * 0.30
		Props.part(_set, "drum", foot + Vector3.UP * 0.06, Vector3(0.04, 0.14, 0.04), Color("f08a35"))
		flames.append(Props.part(_set, "ball", foot + Vector3.UP * 0.18, Vector3(0.05, 0.10, 0.05), Color("ffd35e"), true))
	var light := Props.lamp(_set, cake + Vector3.UP * 0.9, Color("ffc36a"), 4.5, 1.6)
	var blown := [false]
	var faces := party.map(func(one): return one.get_meta("alive"))
	_company(party, [den.to_global(cake), den.to_global(cake)])
	for i in 5:
		faces[i].eyes = ["open", "happy", "open", "open", "happy"][i]
		faces[i].mouth = ["own", "own", "big", "big", "own"][i]
	# Ils tapent dans leurs pattes, chacun à son idée du rythme.
	var claps: Array = [1, 2, 4].map(func(i): return [i, _clap(party[i])])
	var gone := [false]
	_beat = func(t: float):
		for i in 5:
			if gone[0] and i in [1, 2, 3]:
				continue
			party[i].rotation.z = [0.04, 0.09, 0.07, 0.08, 0.05][i] * sin(t * [2.1, 3.1, 2.7, 4.4, 2.3][i] + i * 1.3) + 0.03 * _whim(i, t)
		for one: Array in claps:
			_clap_beat(one[1], t * [0, 5.2, 6.4, 0, 3.0][one[0]] + one[0], 0.55 if one[0] == 4 else 1.0)
		# Moutarde ne tient plus en place.
		if not gone[0]:
			party[3].position.y = 0.24 * absf(sin(t * 4.2)) * clampf(0.75 + _whim(3, t * 0.8), 0.0, 1.0)
		for i in 18:
			flames[i].visible = not blown[0]
			flames[i].scale.y = 0.10 * (1.0 + 0.25 * sin(t * 13.0 + i * 2.0))
		light.light_energy = 0.0 if blown[0] else 1.6 + 0.2 * sin(t * 9.0)
	_cut(_shot(den, table + Vector3(0.3, 3.2, 5.9), table + Vector3(0, 0.55, -0.3)), 42.0)
	_glide(_shot(den, table + Vector3(-0.1, 2.8, 5.5), table + Vector3(0, 0.6, -0.3)), 10.0)
	await _shade(0.0, 1.0)
	await _tell("Tout le monde", ["Joyeux dix-huit ans !!!"], 1.35)
	# Pruneau prend son souffle, se penche, et souffle.
	faces[0].stare = den.to_global(cake)
	faces[0].eyes = "shut"
	faces[0].mouth = "o"
	await _look(faces[0], 0.0, 0.22, 0.4)
	create_tween().tween_property(party[0], "rotation:x", -0.22, 0.16)
	await _look(faces[0], 0.0, -0.25, 0.16)
	blown[0] = true
	Music.foley("souffle", -6.0, 1.3)
	Don.puffs(_set, 8, Color(1, 1, 1, 0.5), {"period": 1.6, "rise": 0.5, "drift": 0.15, "sizes": Vector2(0.08, 0.22)}, Vector3(0.25, 0, 0.25)).position = cake + Vector3.UP * 0.5
	await _pause(0.5)
	create_tween().tween_property(party[0], "rotation:x", 0.0, 0.4).set_trans(Tween.TRANS_SINE)
	_look(faces[0], 0.0, 0.0, 0.3)
	faces[0].stare = null
	for one: Alive in faces:
		one.eyes = "happy"
		one.mouth = "big"
	await _pause(0.6)
	faces[3].eyes = "open"
	await _tell("Moutarde", ["Dernier dehors, dernier à pêcher !"], 1.5)
	# Et il file, sort du champ ; les deux autres sautent de leur tabouret et le suivent.
	gone[0] = true
	for one: Array in claps:
		one[1].wanted = 0.0
	faces[0].stare = party[3]
	faces[4].stare = party[3]
	faces[4].mouth = "o"
	_dash(party[3], [table + Vector3(-3.4, 0, 1.6), table + Vector3(-5.8, 0, 3.0)], 5.4)
	await _pause(0.55)
	SitPose.apply(party[1], false)
	_dash(party[1], [table + Vector3(-2.7, 0, -0.2), table + Vector3(-5.4, 0, 2.6)], 5.0)
	await _pause(0.3)
	SitPose.apply(party[2], false)
	await _dash(party[2], [table + Vector3(2.7, 0, 0.2), table + Vector3(3.6, 0, 2.6), table + Vector3(4.4, 0, 5.0)], 5.2).finished
	faces[4].eyes = "happy"
	await _pause(0.5)
	await _shade(1.0, 0.6)


## Il détale par ces points, à tant de mètres par seconde, dans un petit nuage.
func _dash(who: Node3D, by: Array, pace: float) -> Tween:
	Music.sfx("jump")
	who.rotation = Vector3(0, who.rotation.y, 0)
	_act(who, "walk", 2.6)
	_dust(_set, Vector3(who.position.x, 0.1, who.position.z), 5, 0.4, 0.8)
	var run := who.create_tween()
	var from := who.position
	for to: Vector3 in by:
		var here := from
		var way := to - here
		var turn := atan2(-way.x, -way.z)
		run.tween_method(func(k: float):
			who.position = Vector3(here.x + way.x * k, maxf(0.0, here.y * (1.0 - k * 4.0)) + 0.10 * absf(sin(k * way.length() * 3.4)), here.z + way.z * k)
			who.rotation.y = lerp_angle(who.rotation.y, turn, 0.28), 0.0, 1.0, way.length() / pace)
		from = to
	return run


## Mamie sort un petit coffre de la poche de son châle ; le Fishodex y dort depuis dix-huit ans.
func _gift() -> void:
	_inside()
	var she: Mamie = den.mamie
	she.show()
	she.put_down(true)
	she.feel("happy")
	var out := Vector3(-0.581, 0, 0.814)
	var side := Vector3(out.z, 0, -out.x)
	# Un pas de côté : on voit Mamie de face par-dessus son épaule.
	var spot := CHAIR + out * 1.55 - side * 0.98
	var pruneau := _rabbit(KIDS[0], spot, atan2(-(CHAIR - spot).x, -(CHAIR - spot).z), 1.0)
	var him: Alive = pruneau.get_meta("alive")
	him.sights = [den.to_global(CHAIR + Vector3.UP * 1.9)]
	var toward := atan2(-out.x, -out.z)
	# Repère de Mamie : ses genoux, et sa poche, contre la hanche.
	var lap := _set.to_local(she.to_global(Vector3(0, 0.08, -0.62)))
	var pocket := _set.to_local(she.to_global(Vector3(0.26, 0.20, -0.16)))
	var chest := _chest()
	chest.position = pocket
	chest.rotation.y = toward
	chest.scale = Vector3.ONE * 0.05
	chest.hide()
	var lid: Node3D = chest.get_node("Couvercle")
	var book := _cast(FISHODEX, _set)
	book.scale = Vector3.ONE * 0.05
	book.hide()
	var glow := Props.lamp(_set, lap + Vector3.UP * 0.5 + out * 0.3, Color("ffd97a"), 2.0, 0.0)
	var mood := [0.0]
	_beat = func(t: float):
		she.gaze = Vector3(mood[0] + 0.03 * sin(t * 0.8), 0.10 * _whim(2, t * 0.4) + (-0.12 if mood[0] == 0.0 else 0.0), 0.06 * _whim(4, t * 0.4))
		pruneau.rotation.z = 0.03 * _whim(1, t * 0.5)
		if book.visible and not book.has_meta("given"):
			book.position.y = lap.y + 0.36 + 0.03 * sin(t * 2.0)
	_cut(_shot(den, CHAIR + out * 4.3 + side * 0.75 + Vector3.UP * 1.95, CHAIR + out * 0.4 - side * 0.15 + Vector3.UP * 0.92), 40.0)
	_glide(_shot(den, CHAIR + out * 4.0 + side * 0.65 + Vector3.UP * 1.9, CHAIR + out * 0.4 - side * 0.15 + Vector3.UP * 0.92), 10.0)
	await _shade(0.0, 0.8)
	await _tell(Mamie.TITLE, ["Pas si vite, Pruneau. Les trois autres peuvent bien courir. Toi, reste une minute."])
	# Une patte plonge dans la poche, fouille, et en ressort bien plus gros que la poche.
	she.feel("down")
	mood[0] = -0.28
	var feel := Node3D.new()
	_set.add_child(feel)
	var rest: Array = [she.grip.right, she.grip.left]
	feel.position = _set.to_local(rest[1].global_position)
	she.grip.left = feel
	var dig := create_tween().set_trans(Tween.TRANS_SINE)
	dig.tween_property(feel, "position", pocket, 0.6)
	for i in 2:
		dig.tween_callback(Music.foley.bind("etoffe", -8.0))
		dig.tween_property(feel, "position", pocket + Vector3(0.02, 0.035 * (1 if i % 2 else -1), 0.01), 0.35)
	await dig.finished
	chest.show()
	Music.cue(700, 1.2)
	var pull := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pull.tween_property(chest, "scale", Vector3.ONE, 0.5)
	pull.tween_property(chest, "position", lap, 0.55)
	pull.tween_property(feel, "position", lap, 0.4)
	await pull.finished
	Music.sfx("knock")
	she.grip.queue_free()
	she.grip = _hold(she, chest.get_node("Caisse"))
	him.stare = chest
	him.eyes = "wide"
	him.mouth = "o"
	_glide(_shot(den, CHAIR + out * 3.3 + side * 0.75 + Vector3.UP * 2.0, CHAIR + out * 0.45 - side * 0.1 + Vector3.UP * 0.95), 2.4)
	she.feel("open")
	mood[0] = 0.0
	await _tell(Mamie.TITLE, ["On l'a laissé devant la porte, la nuit de votre naissance. Je l'ai gardé dix-huit ans."])
	# Le couvercle se lève, la lumière sort, et le livre avec.
	she.feel("down")
	mood[0] = -0.25
	Music.foley("etoffe", -4.0, 0.7)
	create_tween().tween_property(lid, "rotation:x", 1.9, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	create_tween().tween_property(glow, "light_energy", 0.7, 0.6)
	await _pause(0.45)
	book.show()
	Music.sfx("catch")
	# Un peu de côté : son visage reste visible.
	book.position = lap + Vector3.UP * 0.1 + out * 0.2 - side * 0.24
	book.rotation = Vector3(0.15, toward, 0)
	var rise := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rise.tween_property(book, "scale", Vector3.ONE * 0.46, 0.8)
	rise.tween_property(book, "rotation:y", toward + TAU, 0.9)
	him.eyes = "open"
	him.mouth = "big"
	him.stare = book
	await rise.finished
	she.feel("open", "wavy")
	mood[0] = 0.05
	await _tell(Mamie.TITLE, ["C'est un carnet à remplir de poissons. Un carnet, rien de plus."])
	she.feel("sad")
	await _tell(Mamie.TITLE, ["Et si un jour un bus te propose le Terminus… tu prends le suivant. Promis ?"])
	she.feel("happy")
	him.mouth = "own"
	await _tell(Mamie.TITLE, ["Allez, file. Et passe saluer le marchand, sur la place : il a bien connu ton père."])
	# Il arrive dans ses pattes.
	book.set_meta("given", true)
	var hold := spot + pruneau.basis * Vector3(0, 0.62, -0.62)
	Music.foley("etoffe", -6.0)
	var arms := _hold(pruneau, book, 0.0)
	arms.wanted = 1.0
	var give := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	give.tween_property(book, "position", hold, 0.7)
	give.tween_property(book, "rotation", Vector3(-0.3, pruneau.rotation.y + PI + TAU, 0), 0.7)
	give.tween_property(glow, "light_energy", 0.0, 0.7)
	give.tween_property(book, "scale", Vector3.ONE * 0.62, 0.7)
	await give.finished
	# Contrechamp : il se tourne vers nous, le livre contre lui, et Mamie sourit derrière.
	him.eyes = "happy"
	him.mouth = "big"
	him.stare = null
	him.sights = []
	pruneau.rotation.y = PI - 0.1
	book.position = spot + pruneau.basis * Vector3(0, 0.55, -0.62)
	# La couverture vers nous.
	book.rotation.y = pruneau.rotation.y
	_cut(_shot(den, spot + Vector3(0.75, 1.75, 4.1), spot + Vector3(0.25, 1.45, 0)), 46.0)
	await _pause(0.9)
	# « Tu obtiens… », comme pour tous les autres objets.
	book.hide()
	arms.wanted = 0.0
	var joy := _reach(pruneau)
	joy.skyward = true
	_glide(_shot(den, spot + Vector3(0.75, 1.55, 4.4), spot + Vector3(0.25, 1.75, 0)), 0.6)
	him.tilt.x = 0.3
	him.eyes = "open"
	await Obtained.present(_set, cam, _set.to_global(spot), "Le Fishodex", "Un carnet pour tous les poissons du coin.   [%s]" % Game.key_name("fishodex"), func(root: Node3D):
		var cover := FISHODEX.instantiate()
		root.add_child(cover)
		Toon.apply(cover)
		Toon.outline(cover), 0.62)
	joy.wanted = 0.0
	him.tilt.x = 0.0
	him.eyes = "happy"
	book.show()
	# Le livre file sur son coussin, et la caméra rejoint la vue du jeu.
	var from := book.transform
	var there: Transform3D = _set.global_transform.affine_inverse() * den.book.global_transform
	create_tween().tween_method(func(t: float):
		book.transform = from.interpolate_with(there, t)
		book.position.y += 1.5 * sin(t * PI), 0.0, 1.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	create_tween().tween_property(cam, "fov", den.eye.fov, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _glide(den.eye.global_transform, 1.8).finished
	Music.sfx("catch")
	world.player.arrive(den.to_global(spot + Vector3.UP * 0.1), den.global_position)
	world.player.model.rotation.y = pruneau.rotation.y


## Un petit coffre de bois cerclé de laiton. Il s'ouvre par « Couvercle » ; on le tient par « Caisse ».
func _chest() -> Node3D:
	var chest := Node3D.new()
	_set.add_child(chest)
	var box := Node3D.new()
	box.name = "Caisse"
	chest.add_child(box)
	var brass := Color("e8b848")
	Props.part(box, "box", Vector3(0, 0.11, 0), Vector3(0.52, 0.22, 0.34), Den.LOG)
	Props.part(box, "box", Vector3(0, 0.222, 0), Vector3(0.44, 0.01, 0.26), Color("ffe08a"), true)
	var lid := Node3D.new()
	lid.name = "Couvercle"
	chest.add_child(lid)
	# La charnière, du côté de Mamie.
	lid.position = Vector3(0, 0.23, 0.17)
	Props.part(lid, "drum", Vector3(0, 0, -0.17), Vector3(0.34, 0.52, 0.34), Den.PLANK).rotation.z = PI / 2.0
	for x: float in [-0.19, 0.19]:
		Props.part(box, "box", Vector3(x, 0.11, 0), Vector3(0.05, 0.235, 0.36), brass)
		Props.part(lid, "drum", Vector3(x, 0, -0.17), Vector3(0.36, 0.05, 0.36), brass).rotation.z = PI / 2.0
	Props.part(lid, "box", Vector3(0, -0.02, -0.345), Vector3(0.10, 0.12, 0.03), brass)
	Props.part(lid, "ball", Vector3(0, -0.02, -0.365), Vector3(0.035, 0.05, 0.02), Den.DARK)
	return chest


# --- Décors et acteurs ----------------------------------------------------------------------

func _new_set() -> void:
	_beat = Callable()
	den.mamie.calm()
	den.mamie.wool.global_position = den.to_global(Den.WOOL)
	den.posy.show()
	if _set:
		_set.queue_free()
	_set = Node3D.new()
	add_child(_set)


func _inside() -> void:
	_new_set()
	_set.global_position = den.global_position
	cam.environment = den.eye.environment
	den.book.hide()
	world.get_node("Sun").shadow_enabled = false


## Dehors, devant le terrier, à cette heure-là.
func _outside(hour: float) -> void:
	_new_set()
	_set.global_position = world.burrow.global_position
	cam.environment = null
	Game.time_of_day = hour
	world.get_node("Sun").shadow_enabled = true


func _floor(at: Vector3) -> float:
	var h: Variant = world.ground_height(at.x, at.z, 80.0)
	return h if h != null else at.y


func _rabbit(model: PackedScene, at: Vector3, turn: float, size: float) -> Node3D:
	var made := _cast(model, _set)
	made.position = at
	made.rotation.y = turn
	made.scale = Vector3.ONE * size
	var gun := made.find_child("Shotgun", true, false) as Node3D
	if gun:
		gun.hide()
	_act(made, "reste")
	var i := KIDS.find(model)
	made.set_meta("alive", Alive.give(made, model.resource_path.get_file().get_basename(), [Den.KIDS[i][0] if i >= 0 else Mamie.TITLE, "Tout le monde"]))
	return made


func _kid(i: int, at: Vector3, turn: float, size: float, head: float) -> Node3D:
	var made := _rabbit(KIDS[i], at, turn, size)
	# Le flotteur de Papa vient plus tard (_by_the_lake).
	if i == 0 and size < AGES[2]:
		(made.find_child("Flotteur", true, false) as Node3D).hide()
	var big := BigHead.new()
	big.by = head
	made.find_children("*", "Skeleton3D", true, false)[0].add_child(big)
	made.set_meta("head", big)
	return made


func _act(who: Node3D, move: String, pace := 1.0) -> void:
	var anim: AnimationPlayer = who.find_children("*", "AnimationPlayer", true, false)[0]
	anim.get_animation(move).loop_mode = Animation.LOOP_LINEAR
	anim.play(move, 0.15)
	# Jamais deux lapins sur le même pas, ni sur le même souffle.
	anim.seek(randf() * anim.get_animation(move).length, true)
	anim.speed_scale = pace * randf_range(0.88, 1.12)


## Les bras tendus devant.
func _reach(who: Node3D) -> SkeletonModifier3D:
	var arms := preload("res://scripts/player.gd").ArmsOut.new()
	who.find_children("*", "Skeleton3D", true, false)[0].add_child(arms)
	arms.wanted = 1.0
	return arms


## Il prend chacun des autres, et ces points, comme sujets de curiosité.
func _company(group: Array, more: Array = []) -> void:
	for one: Node3D in group:
		(one.get_meta("alive") as Alive).sights = group.filter(func(other): return other != one) + more


## Un hasard doux entre -1 et 1, différent pour chacun.
func _whim(who: int, t: float) -> float:
	return clampf(_noise.get_noise_2d(t * 60.0, who * 131.7) * 2.2, -1.0, 1.0)


## Les deux pattes sur les bords d'un objet, qui peut bouger. « now » : 0, elles y vont doucement ; 1, déjà dessus.
func _hold(who: Node3D, thing: Node3D, now := 1.0) -> Grip:
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false):
		var one := thing.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
		box = one if first else box.merge(one)
		first = false
	var hands: Array[Node3D] = []
	for s: float in [-0.5, 0.5]:
		var spot := Node3D.new()
		thing.add_child(spot)
		spot.position = box.get_center() + Vector3(box.size.x * s, -box.size.y * 0.18, 0)
		hands.append(spot)
	var grip := Grip.give(who, hands[0], hands[1], now == 0.0)
	grip.wanted = now
	return grip


## Une patte levée à hauteur d'épaule, qui fait signe doucement ; l'autre reste le long du corps.
func _beckon(who: Node3D) -> Grip:
	var spot := Node3D.new()
	who.add_child(spot)
	spot.position = Vector3(0.40, 1.08, -0.50)
	var wag := spot.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	wag.tween_property(spot, "position", Vector3(0.48, 1.12, -0.46), 0.42)
	wag.tween_property(spot, "position", Vector3(0.38, 1.08, -0.50), 0.42)
	var grip := Grip.give(who, null, spot, true)
	grip.wanted = 1.0
	return grip


## Il tape dans ses pattes : _clap_beat donne la mesure.
func _clap(who: Node3D) -> Grip:
	var hands: Array[Node3D] = [Node3D.new(), Node3D.new()]
	for one in hands:
		who.add_child(one)
	return Grip.give(who, hands[0], hands[1])


func _clap_beat(grip: Grip, beat: float, wide := 1.0) -> void:
	var open := 0.09 + 0.17 * wide * absf(sin(beat))
	grip.right.position = Vector3(-open, 0.92, -0.46)
	grip.left.position = Vector3(open, 0.92, -0.46)


## La voiture tressaute sur ses ressorts.
func _shake(car: Node3D) -> void:
	var jolt := car.create_tween().set_trans(Tween.TRANS_SINE)
	for by: float in [0.07, -0.02, 0.02, 0.0]:
		jolt.tween_property(car, "position:y", by, 0.09)


func _look(who: Alive, yaw: float, pitch: float, time: float) -> void:
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tw.tween_property(who, "tilt:y", yaw, time)
	tw.tween_property(who, "tilt:x", pitch, time)
	await tw.finished


func _tell(who: String, lines: PackedStringArray, pitch := Mamie.PITCH) -> void:
	await Dialogue.say(who, lines, pitch)


# --- Écran ----------------------------------------------------------------------------------

func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 20
	add_child(ui)
	# Le cadre d'une photo : une marge de papier, l'image un peu jaunie, deux bouts de scotch.
	_frame = Control.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_frame)
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.draw.connect(func():
		var all := Rect2(Vector2.ZERO, _frame.size)
		_frame.draw_rect(all, Color(1.0, 0.82, 0.5, 0.13))
		_frame.draw_rect(all, Color("8a6a4a"), false, 88.0)
		_frame.draw_rect(all, Color("fdf6e3"), false, 80.0)
		var tape: Texture2D = preload("res://scripts/logbook.gd").TAPE
		# Un morceau en travers de chaque coin de l'image, comme dans un vrai album.
		for i in 4:
			var corner := Vector2(42, 42) + (_frame.size - Vector2(84, 84)) * Vector2(i % 2, i / 2)
			_frame.draw_set_transform(corner, PI / 4 * (1 if i in [1, 2] else -1))
			_frame.draw_texture(tape, -tape.get_size() / 2.0)
		_frame.draw_set_transform(Vector2.ZERO))
	_caption = Ink.label(_frame, "", 28, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.tag(_caption)
	_frame.hide()
	black = ColorRect.new()
	black.color = Color.BLACK
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_halt = CutscenePause.new()
	_halt.skip = func(): Transition.play(skip)
	add_child(_halt)


## Fondu au noir (1) ou retour à l'image (0).
func _shade(to: float, time: float) -> void:
	black.show()
	await create_tween().tween_property(black, "color:a", to, time).finished
	black.visible = to > 0.0


## Quelques mots sur le noir, le temps que le joueur veut.
func _title(copy: String) -> void:
	var line := Ink.label(ui, copy, 34, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await create_tween().tween_property(line, "modulate:a", 1.0, 1.0).from(0.0).finished
	await Dialogue.linger()
	await create_tween().tween_property(line, "modulate:a", 0.0, 0.6).finished
	line.queue_free()


## Une nouvelle photo : un déclic, un éclair blanc, sa légende en haut.
func _photo(copy: String) -> void:
	_frame.show()
	_caption.text = copy
	_caption.reset_size()
	_caption.position = Vector2((_frame.size.x - _caption.size.x) / 2.0, 14)
	Music.foley("lunettes", 2.0)
	var flash := ColorRect.new()
	flash.color = Color(1, 0.98, 0.92)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(flash)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fade := flash.create_tween()
	fade.tween_property(flash, "color:a", 0.0, 0.5 if Game.motion else 0.05)
	fade.tween_callback(flash.queue_free)


# --- Fin ------------------------------------------------------------------------------------

## Passe la scène : le terrier, prêt à jouer.
func skip() -> void:
	# Fermer une réplique lance la suivante : on les vide toutes avant de ranger.
	while Dialogue.active:
		Dialogue.hush()
	close()


func close() -> void:
	if _done:
		return
	_done = true
	Game.time_of_day = _hour
	world.burrow.get_node("Battant").rotation.y = 0.0
	world.get_node("Sun").shadow_enabled = false
	den.mamie.calm()
	den.mamie.wool.global_position = den.to_global(Den.WOOL)
	den.posy.show()
	den.mamie.show()
	den.book.show()
	for line in den.notches:
		line.show()
	den.eye.make_current()
	den.busy = false
	world.travelling = false
	world.player.show()
	world.player.set_controls_enabled(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Music.resume_game()
	queue_free()
