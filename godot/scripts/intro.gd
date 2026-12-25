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
const AGES := [0.42, 0.55, 0.70, 0.86]
## Le fauteuil (den.gd), le panier devant le feu, et la rive en face du terrier.
const CHAIR := Vector3(-1.75, 0, 0.05)
const BASKET := Vector3(-2.75, 0, 1.45)
const SHORE := Vector3(-55.2, 0, -5.4)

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


## Une tête de petit : plus grosse que celle d'un grand.
class BigHead extends SkeletonModifier3D:
	var by := 1.0

	func _process_modification_with_delta(_delta: float) -> void:
		get_skeleton().set_bone_pose_scale(get_skeleton().find_bone("Os"), Vector3.ONE * by)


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
	await _title("Il y a dix-huit printemps de lapin…")
	_outside(22.6)
	var home: Node3D = world.burrow
	var car := _car(_set, Vector3(-3.7, 0, 8.3), PI / 2.0)
	var motor := Music.play_file("res://assets/sfx/bus_motor.mp3", -16.0, 0.7, true)
	# Au ras du chemin : une roue, un bout d'aile, et la porte au fond.
	_cut(_shot(home, Vector3(0.5, 0.42, 12.4), Vector3(-0.1, 1.25, 5.0)), 48.0)
	await _shade(0.0, 1.6)
	await _pause(0.7)
	# Le livre tombe de la voiture, la couverture vers le ciel.
	var book := _cast(FISHODEX, _set)
	var land := Vector3(0.75, 0.09, 9.9)
	book.transform = Transform3D(Basis.from_euler(Vector3(0.3, PI, 0.2)).scaled(Vector3.ONE * 0.85), Vector3(-0.75, 1.35, 8.9))
	var flat := Quaternion.from_euler(Vector3(PI / 2.0, PI, 0.5))
	var fall := create_tween().set_parallel()
	fall.tween_property(book, "position:y", land.y, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(book, "position:x", land.x, 0.42)
	fall.tween_property(book, "position:z", land.z, 0.42)
	fall.tween_property(book, "quaternion", flat, 0.42)
	await fall.finished
	Music.sfx("slam")
	_dust(_set, land, 9, 0.5, 1.1)
	await _pause(0.9)
	Music.sfx("bus")
	_roll(car, 34.0, 3.6, Tween.TRANS_QUAD, Tween.EASE_IN, true)
	create_tween().tween_property(motor, "volume_db", -60.0, 3.4)
	await _pause(2.7)
	# Trop tard : la porte s'ouvre, et elle court.
	var glow := Props.lamp(_set, Vector3(0, 1.6, 5.0), Color("ffd27a"), 6.5, 0.0)
	create_tween().tween_property(glow, "light_energy", 1.7, 0.15)
	Music.sfx("knock")
	create_tween().tween_property(home.get_node("Battant"), "rotation:y", -1.75, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await _pause(0.3)
	var mamie := _rabbit(Mamie.MODEL, Vector3(0, 0.12, 3.0), PI, Mamie.SIZE)
	_act(mamie, "walk", 2.0)
	var run := create_tween()
	run.tween_property(mamie, "position", Vector3(0.1, 0.1, 5.3), 0.75)
	run.tween_property(mamie, "position", land + Vector3(-0.35, -0.09, -1.15), 1.35)
	await run.finished
	motor.queue_free()
	car.hide()
	_act(mamie, "reste")
	var neck := Attention.neck(mamie)
	await _look(neck, -0.9, 0.0, 0.3)
	await _tell(Mamie.TITLE, ["Attendez ! … Revenez !"])
	await _look(neck, 0.0, -0.55, 0.45)
	await _pause(0.3)
	var arms := _reach(mamie)
	await create_tween().tween_property(mamie, "rotation:x", -0.35, 0.35).set_trans(Tween.TRANS_SINE).finished
	Music.foley("etoffe", -8.0)
	create_tween().tween_property(mamie, "rotation:x", 0.0, 0.5).set_trans(Tween.TRANS_SINE)
	var lift := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	lift.tween_property(book, "position", mamie.position + Vector3(0, 0.42, 0.72), 0.6)
	lift.tween_property(book, "quaternion", Quaternion.from_euler(Vector3(-0.35, PI, 0)), 0.6)
	_glide(_shot(home, Vector3(-0.75, 1.3, 12.6), Vector3(0.45, 0.72, 8.8)), 2.6)
	await lift.finished
	await _tell(Mamie.TITLE, ["« Le paradis vous attend au Terminus ! »…", "Oh non. Non, non, non…"])
	Music.cue(990, 1.2)
	await _look(neck, 2.4, 0.1, 0.35)
	await _tell("Le terrier", ["Ouiiin ! Ouiiiiin !"], 1.9)
	arms.wanted = 0.6
	await _shade(1.0, 1.0)


## Devant le feu : quatre petits dans un panier, et le premier mensonge.
func _cradle() -> void:
	_inside()
	Music.play_cutscene("res://assets/music/take_a_nap.mp3")
	_cut(_shot(den, Vector3(-1.3, 1.7, 5.7), Vector3(-2.35, 0.72, 0.4)), 46.0)
	_basket()
	var babies: Array[Node3D] = []
	for i in 4:
		var baby := _kid(i, BASKET + Vector3([-0.36, 0.34, -0.22, 0.30][i], 0.02, [0.20, 0.24, -0.26, -0.24][i]), [3.2, 3.8, 3.0, 3.9][i], 0.36, 1.28)
		babies.append(baby)
	# Le livre, posé sur l'accoudoir.
	var book := _cast(FISHODEX, _set)
	book.transform = Transform3D(Basis.from_euler(Vector3(-PI / 2.0, 0.3, 0)).scaled(Vector3.ONE * 0.62), Vector3(-1.05, 1.0, 0.75))
	_beat = func(t: float):
		# Ils gigotent ; elle les couve des yeux.
		for i in 4:
			babies[i].rotation.z = 0.12 * sin(t * 2.6 + i * 1.7)
			babies[i].position.y = 0.02 + 0.05 * absf(sin(t * 3.1 + i * 1.3))
		den.mamie.gaze = Vector3(-0.30, 0.22 * sin(t * 0.9), 0)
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
	await _tell(Mamie.TITLE, ["Papa et Maman ? Ils sont… en voyage.", "Voilà. C'est ça. En voyage."])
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
	_photo("Premier printemps")
	await _shade(0.0, 0.7)
	await _tell(Mamie.TITLE, ["Vous avez couru avant de savoir marcher. Surtout quand ça sentait la tartine."])
	_growing()
	_photo("Du deuxième au neuvième")
	await _pause(1.0)
	await _tell(Mamie.TITLE, ["À chaque printemps, un trait de plus sur le pilier.", "J'ai dû changer de crayon trois fois."])
	await _by_the_lake()
	await _shade(1.0, 0.9)
	_frame.hide()


## Quatre boules de poils font la course autour du fauteuil.
func _first_steps() -> void:
	_inside()
	var pack: Array[Node3D] = []
	for i in 4:
		pack.append(_kid(i, CHAIR, 0.0, AGES[0], 1.22))
		_act(pack[i], "walk", 2.2)
	_beat = func(t: float):
		for i in 4:
			var a := -t * 1.7 - i * 0.62 - (0.5 if i == 3 else 0.0)
			pack[i].position = CHAIR + Vector3(cos(a) * 1.55, 0.09 * absf(sin(t * 9.0 + i)), sin(a) * 1.35 + 0.15)
			pack[i].rotation.y = -a
		den.mamie.gaze = Vector3(-0.12, 0.7 * sin(t * 1.7), 0)
	_cut(_shot(den, Vector3(-3.3, 2.5, 5.9), Vector3(-1.75, 0.45, 0.0)), 40.0)
	_glide(_shot(den, Vector3(-2.7, 2.3, 5.5), Vector3(-1.75, 0.45, 0.0)), 12.0)


## La toise : à chaque trait ils prennent une taille, puis ils attendent le joueur.
func _growing() -> void:
	_inside()
	var row: Array[Node3D] = []
	for i in 4:
		row.append(_kid(i, Vector3(0.35 + [0.0, -0.95, 0.95, 1.85][i], 0, Den.EDGE + [0.62, 0.55, 0.6, 0.5][i]), PI + [0.0, 0.22, -0.2, -0.35][i], AGES[0], 1.22))
	_cut(_shot(den, Vector3(0.45, 1.9, 1.35), Vector3(0.45, 0.55, Den.EDGE + 0.5)), 58.0)
	var grow := _set.create_tween()
	for step in range(1, AGES.size()):
		grow.tween_interval(0.95)
		grow.tween_callback(func():
			Music.cue(520 + 130 * step, 1.25)
			for i in 4:
				# Un trait au ras de son crâne, de sa couleur.
				Props.part(_set, "box", Vector3(0.35 + 0.09 * (i - 1.5), 1.52 * AGES[step] + 0.03 * i, Den.EDGE + 0.235), Vector3(0.16, 0.03, 0.02), Den.KIDS[i][1].lightened(0.2))
				(row[i].get_meta("head") as BigHead).by = lerpf(1.22, 1.0, step / 3.0))
		for i in 4:
			var pop := grow.parallel() if i else grow
			pop.tween_property(row[i], "scale", Vector3.ONE * AGES[step], 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_beat = func(t: float):
		# Moutarde triche : une patte sur la pointe, puis l'autre.
		row[3].position.y = 0.07 * absf(sin(t * 5.0))
		row[1].rotation.z = 0.05 * sin(t * 2.0)


## La première pêche. Pruneau y reçoit le flotteur de Papa ; Moutarde est déjà dans l'eau.
func _by_the_lake() -> void:
	_outside(10.5)
	_set.global_position = Vector3.ZERO
	var level: float = world.water_level(SHORE.x, SHORE.z + 4.0)
	var line: Array[Node3D] = []
	for i in 3:
		var at := SHORE + Vector3([0.2, -1.35, 1.6][i], 0, [0.0, 0.1, -0.1][i])
		at.y = _floor(at)
		line.append(_kid(i, at, PI, AGES[2], 1.1))
		_reach(line[i])
		_rod(at, level, i)
	var float_: Node3D = line[0].find_child("Flotteur", true, false)
	float_.hide()
	var mamie := _rabbit(Mamie.MODEL, SHORE + Vector3(0.95, 0, -1.15), PI + 0.35, Mamie.SIZE)
	mamie.position.y = _floor(mamie.position)
	var swimmer := _kid(3, Vector3(SHORE.x + 2.1, level, SHORE.z + 2.5), PI, AGES[2], 1.1)
	_reach(swimmer).wanted = 0.8
	var carp := FishSprite.make(FishDB.get_fish(0).id, 0.75, 0, 0.15)
	_set.add_child(carp)
	var wet := [0.0]
	_beat = func(t: float):
		swimmer.position.y = level - 0.62 + 0.06 * sin(t * 2.4)
		swimmer.rotation = Vector3(0.08 * sin(t * 2.4), PI + 0.4 * sin(t * 0.7), 0.06 * sin(t * 1.9))
		# Un poisson nargue tout le monde, toutes les trois secondes.
		var hop := fposmod(t, 3.2)
		var k := minf(hop / 0.95, 1.0)
		carp.visible = k < 1.0
		carp.position = Vector3(SHORE.x + lerpf(-2.9, -1.3, k), level + 5.6 * k * (1.0 - k), SHORE.z + 1.9)
		carp.rotation.z = lerpf(1.0, -1.0, k)
		if carp.visible != (wet[0] > 0.0):
			wet[0] = 1.0 - wet[0]
			Splash.burst(_set, Vector3(carp.position.x, level, carp.position.z), 0.5)
	_photo("Neuvième printemps")
	var view := func(from: Vector3, at: Vector3) -> Transform3D: return Transform3D(Basis.IDENTITY, SHORE + from).looking_at(SHORE + at)
	_cut(view.call(Vector3(1.3, 1.45, 7.0), Vector3(0.2, 0.25, 0.0)), 44.0)
	_glide(view.call(Vector3(0.6, 1.4, 6.8), Vector3(0.2, 0.25, 0.0)), 12.0)
	await _pause(0.8)
	await _tell(Mamie.TITLE, ["Votre première pêche ! Moutarde était dans l'eau avant sa ligne."])
	# Il apparaît autour de son cou.
	float_.show()
	Music.cue(990, 1.3)
	create_tween().tween_method(func(k: float): line[0].scale = Vector3.ONE * AGES[2] * (1.0 + 0.12 * sin(k * PI)), 0.0, 1.0, 0.4)
	_glide(view.call(Vector3(0.35, 1.05, 3.4), Vector3(0.2, 0.42, 0.0)), 2.2)
	await _pause(0.6)
	await _tell(Mamie.TITLE, ["Et toi, Pruneau, tu as eu le flotteur de ton papa. Tu ne l'as plus jamais quitté."])


## Une canne, son fil et son bouchon rouge.
func _rod(at: Vector3, level: float, i: int) -> void:
	var hand := at + Vector3(-0.2, 0.62, 0.45)
	var tip := at + Vector3(0.12 * (i - 1), 1.75, 2.0)
	var out := Vector3(tip.x, level + 0.03, tip.z + 0.9)
	Props.root(_set, [hand, hand.lerp(tip, 0.5) + Vector3.UP * 0.08, tip], 0.07, 0.03, Den.PLANK)
	Props.root(_set, [tip, tip.lerp(out, 0.5) + Vector3(0, -0.1, 0), out], 0.012, 0.012, Den.CREAM)
	Props.part(_set, "ball", out, Vector3.ONE * 0.13, Color("d8483f"))


# --- Ce matin ------------------------------------------------------------------------------

func _birthday() -> void:
	_inside()
	Game.time_of_day = _hour
	Music.play_cutscene("res://assets/music/life_is_awesome.mp3")
	den.mamie.hide()
	var table := Den.TABLE
	var party: Array[Node3D] = []
	# Pruneau préside, Civet et Terrine à ses côtés : trois tabourets. Les places de devant restent à la caméra.
	for i in 3:
		var a: float = TAU * [2, 1, 3][i] / 5 + PI / 2 + 0.63
		var seat := table + Vector3(cos(a), 0, sin(a)) * 1.78
		var who := _rabbit(KIDS[i], seat + Vector3.UP * (0.49 - SitPose.BASE), PI / 2.0 - a, 1.0)
		SitPose.freeze(who, true)
		SitPose.apply(who, true)
		party.append(who)
	party.append(_rabbit(KIDS[3], table + Vector3(-1.05, 0, -2.0), PI - 0.45, 1.0))
	party.append(_rabbit(Mamie.MODEL, table + Vector3(1.05, 0, -2.05), PI + 0.4, Mamie.SIZE))
	var cake := table + Vector3(0.02, 0.86, 0.40)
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
	_beat = func(t: float):
		for i in 5:
			party[i].rotation.z = 0.07 * sin(t * 4.2 + i * PI)
		# Moutarde ne tient plus en place.
		party[3].position.y = 0.22 * absf(sin(t * 4.2))
		for i in 18:
			flames[i].visible = not blown[0]
			flames[i].scale.y = 0.10 * (1.0 + 0.25 * sin(t * 13.0 + i * 2.0))
		light.light_energy = 0.0 if blown[0] else 1.6 + 0.2 * sin(t * 9.0)
	_cut(_shot(den, table + Vector3(0.3, 2.9, 4.9), table + Vector3(0, 0.55, -0.6)), 44.0)
	_glide(_shot(den, table + Vector3(-0.1, 2.4, 4.4), table + Vector3(0, 0.6, -0.6)), 10.0)
	await _shade(0.0, 1.0)
	await _tell("Tout le monde", ["Joyeux dix-huitième printemps !!!"], 1.35)
	blown[0] = true
	Music.foley("souffle", -6.0, 1.3)
	Don.puffs(_set, 8, Color(1, 1, 1, 0.5), {"period": 1.6, "rise": 0.5, "drift": 0.15, "sizes": Vector2(0.08, 0.22)}, Vector3(0.25, 0, 0.25)).position = cake + Vector3.UP * 0.5
	await _pause(0.9)
	await _tell("Moutarde", ["Dernier dehors, dernier à pêcher !"], 1.5)
	await _shade(1.0, 0.6)


## Le Fishodex change de mains, et Pruneau devient le joueur.
func _gift() -> void:
	_inside()
	den.mamie.show()
	var spot := Vector3(-2.85, 0, 1.55)
	var pruneau := _rabbit(KIDS[0], spot, atan2(-(CHAIR - spot).x, -(CHAIR - spot).z), 1.0)
	var neck := Attention.neck(pruneau)
	var book := _cast(FISHODEX, _set)
	var chair: Node3D = den.mamie
	var lap := _set.global_transform.affine_inverse() * chair.global_transform * Vector3(0.0, 0.62, -0.95)
	var toward := atan2(-(spot - CHAIR).x, -(spot - CHAIR).z)
	book.transform = Transform3D(Basis.from_euler(Vector3(0.2, toward, 0)).scaled(Vector3.ONE * 0.8), lap + Vector3.DOWN * 0.5)
	book.hide()
	_beat = func(t: float):
		den.mamie.gaze = Vector3(0.10, 0.06 * sin(t * 1.1), 0.05 * sin(t * 0.8))
		if book.visible and not book.has_meta("given"):
			book.position.y = lap.y + 0.03 * sin(t * 2.0)
	_cut(_shot(den, Vector3(0.75, 1.9, 3.5), Vector3(-2.3, 0.95, 0.85)), 50.0)
	_glide(_shot(den, Vector3(0.45, 1.8, 3.3), Vector3(-2.3, 0.95, 0.85)), 10.0)
	await _shade(0.0, 0.8)
	await _tell(Mamie.TITLE, ["Pas si vite, Pruneau. Les trois autres peuvent bien courir. Toi, reste une minute."])
	book.show()
	Music.cue(1100, 1.25)
	await _look(neck, -0.25, -0.05, 0.3)
	await _tell(Mamie.TITLE, [
		"On l'a laissé devant la porte, la nuit de votre naissance. Je l'ai gardé dix-huit printemps.",
		"C'est un carnet à remplir de poissons. Un carnet, rien de plus.",
		"Et si un jour un bus te propose le Terminus… tu prends le suivant. Promis ?"])
	var arms := _reach(pruneau)
	book.set_meta("given", true)
	var hold := pruneau.position + pruneau.basis * Vector3(0, 0.42, -0.78)
	Music.foley("etoffe", -6.0)
	var give := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	give.tween_property(book, "position", hold, 0.7)
	give.tween_property(book, "quaternion", Quaternion.from_euler(Vector3(-0.3, toward, 0)), 0.7)
	await give.finished
	Music.sfx("jump")
	await create_tween().tween_method(func(t: float):
		var hop := 0.28 * absf(sin(t * TAU))
		pruneau.position.y = hop
		book.position.y = hold.y + hop, 0.0, 1.0, 0.7).finished
	# Le livre file sur son coussin, et la caméra rejoint la vue du jeu.
	arms.wanted = 0.0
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


# --- Décors et acteurs ----------------------------------------------------------------------

func _new_set() -> void:
	_beat = Callable()
	den.mamie.gaze = Vector3.ZERO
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
	anim.speed_scale = pace


## Les bras tendus devant.
func _reach(who: Node3D) -> SkeletonModifier3D:
	var arms := preload("res://scripts/player.gd").ArmsOut.new()
	who.find_children("*", "Skeleton3D", true, false)[0].add_child(arms)
	arms.wanted = 1.0
	return arms


func _look(neck: Attention.Neck, yaw: float, pitch: float, time: float) -> void:
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tw.tween_property(neck, "yaw", yaw, time)
	tw.tween_property(neck, "pitch", pitch, time)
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
		for x: float in [_frame.size.x * 0.12, _frame.size.x * 0.88]:
			_frame.draw_texture(tape, Vector2(x - tape.get_width() / 2.0, 6)))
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
	den.mamie.gaze = Vector3.ZERO
	den.mamie.show()
	den.book.show()
	den.eye.make_current()
	den.busy = false
	world.travelling = false
	world.player.show()
	world.player.set_controls_enabled(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Music.resume_game()
	queue_free()
