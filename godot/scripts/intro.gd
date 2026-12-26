extends Cinema
## Le début de l'histoire, raconté par Mamie : la nuit de la voiture noire, le Fishodex tombé sur le chemin, et le
## panier où l'on choisit son lapin (hero_pick.gd). Suivent les photos de l'enfance, l'anniversaire de ce matin,
## et le Fishodex que Mamie confie, pour aller retrouver les parents. Tout se joue dans les vrais décors :
## le devant du terrier (burrow.gd), sa rive et l'intérieur (den.gd). Aucun plan ne passe tout seul.
## Mamie ne sait que ce qu'elle a vu et ce qui est écrit au dos du livre, qu'elle n'a jamais ouvert : ni pourquoi, ni comment.

const FISHODEX := preload("res://assets/models/fishodex.glb")
## Dans l'ordre de Den.KIDS.
const KIDS := [preload("res://assets/models/pruneau.glb"), preload("res://assets/models/civet.glb"), preload("res://assets/models/terrine.glb"), preload("res://assets/models/moutarde.glb")]
const WICKER := Color("b9793f")
## La taille des petits à chaque trait de la toise.
const AGES := [0.42, 0.55, 0.70]
## Devant la toise, plus petits : ils y tiennent tous les quatre sans se cacher leurs traits.
const TALL := [0.34, 0.44, 0.54, 0.62]
## Le fauteuil (den.gd), le panier devant le feu, et la rive en face du terrier.
const CHAIR := Vector3(-1.75, 0, 0.05)
const BASKET := Vector3(-3.15, 0, 1.85)
const SHORE := Vector3(-55.2, 0, -5.4)
## Là où les tout-petits font la course : devant le fauteuil, loin des tabourets.
const TRACK := Vector3(-2.75, 0, 2.2)
## Entre deux coups de patte dans la pelote, en secondes.
const KICK := 1.35

var den: Den
var ui: CanvasLayer
var black: ColorRect
var _halt: CutscenePause
## On passe l'histoire, mais il reste à choisir son lapin : la scène à plusieurs continue.
var _goes_on := false
var _frame: Control
var _caption: Label
## Ce qui bouge dans le plan en cours, tant que le joueur lit : reçoit le temps écoulé.
var _beat := Callable()
var _clock := 0.0
## Le décor du plan en cours : tout ce qu'on y pose part avec lui.
var _set: Node3D
var _hour := 0.0
var _done := false
var _from := ""
## Le joueur a choisi son lapin : avant ça, passer la scène mène au choix.
var _chosen := false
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


## Elle se baisse pour de bon : le dos plonge, les genoux plient, les pieds restent à leur place.
class Stoop extends SkeletonModifier3D:
	var by := 0.0

	func _process_modification_with_delta(_delta: float) -> void:
		var skel := get_skeleton()
		for i in skel.get_bone_count() if by > 0.0 else 0:
			var bone := skel.get_bone_name(i)
			var turn := 0.0
			var shift := Vector3.ZERO
			if bone == "Os.007":
				turn = -0.80
				shift = Vector3(0, -0.20, 0.16)
			elif bone.begins_with("Os.003"):
				turn = SitPose.HIP * 0.82
				shift = Vector3(0, -0.17, 0.14)
			elif bone.begins_with("Os.004"):
				turn = SitPose.KNEE
			else:
				continue
			skel.set_bone_pose_rotation(i, skel.get_bone_pose_rotation(i) * Quaternion(Vector3.RIGHT, turn * by))
			skel.set_bone_pose_position(i, skel.get_bone_pose_position(i) + shift * by)


## À lancer au terrier, écran noir. « from » : « » au début, « choix » pour ne choisir que son lapin, « album » pour l'enfance seule, « birthday » pour ce matin.
func play(w: Node3D, from := "") -> void:
	name = "Intro"
	_from = from
	world = w
	den = w.interior
	dust = Color(0.62, 0.48, 0.36, 0.8)
	_hour = Game.time_of_day
	den.busy = true
	den.hint.hide()
	world.travelling = true
	world.player = world.players[0]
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
	if from in ["", "choix"]:
		await _cradle()
	if from == "choix":
		Transition.play(close)
		return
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
	# Au ras du chemin : une roue, un bout d'aile, et la porte au fond. Le moteur tourne, tout tremble un peu.
	_cut(_shot(home, Vector3(0.5, 0.42, 12.4), Vector3(-0.1, 1.25, 5.0)), 48.0)
	var smoke := Don.puffs(car, 6, Color(0.85, 0.86, 0.95, 0.5), {"period": 2.2, "rise": 0.7, "drift": 0.35, "sizes": Vector2(0.15, 0.6)}, Vector3(0.1, 0, 0.1))
	smoke.position = Vector3(-0.6, 0.45, 3.1)
	_beat = func(t: float): car.position.y = 0.012 * sin(t * 34.0) + 0.01 * sin(t * 2.3)
	await _shade(0.0, 1.6)
	await _tell(Mamie.TITLE, ["C'était une nuit froide. Vous aviez trois heures, et déjà faim.", "Une voiture noire s'est arrêtée devant la maison. Je ne l'avais jamais vue."])
	_beat = Callable()
	# La malle, mal fermée, s'ouvre d'un coup ; le livre en saute et tombe sur le chemin, la couverture vers le ciel.
	var lid: Node3D = car.find_child("Couvercle", true, false)
	var book := _cast(FISHODEX, _set)
	# À plat, il est épais de deux fois 0,1 : le livre se pose sur le chemin, pas dedans.
	var land := Vector3(0.75, 0.0, 9.9)
	land.y = _floor(_set.to_global(land)) - _set.global_position.y + 0.12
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
	var flat := Quaternion.from_euler(Vector3(PI / 2.0 - 0.12, PI, 0.35))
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
	# D'un seul mouvement : la voiture sort du champ, et la caméra glisse vers la porte qui va s'ouvrir.
	_glide(_shot(home, Vector3(1.5, 0.62, 13.0), Vector3(0.1, 1.0, 7.0)), 6.2)
	create_tween().tween_property(cam, "fov", 44.0, 6.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Elle attend déjà derrière la lumière de l'entrée.
	var mamie := _rabbit(Mamie.MODEL, Vector3(0, 0.12, Burrow.DOOR - 0.75), PI, Mamie.SIZE)
	await _pause(2.3)
	# Trop tard : la porte s'ouvre sur Mamie, qui presse le pas.
	var glow := Props.lamp(_set, Vector3(0, 1.6, 5.0), Color("ffd27a"), 6.5, 0.0)
	var gleam := Props.lamp(_set, land + Vector3(0.1, 0.95, 0.25), Color("ffdf9e"), 2.4, 0.0)
	create_tween().tween_property(glow, "light_energy", 1.7, 0.15)
	Music.sfx("knock")
	create_tween().tween_property(home.get_node("Battant"), "rotation:y", -1.75, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var her: Alive = mamie.get_meta("alive")
	# C'est sa voix d'aujourd'hui qui raconte : sur l'image, elle ne parle pas.
	her.speakers = []
	her.eyes = "wide"
	her.mouth = "o"
	var stop := Vector3(land.x - 0.05, 0.0, land.z - 1.10)
	await _pause(0.25)
	await _trot(mamie, [Vector3(0, 0.12, 4.7), Vector3(0.05, 0.05, 7.2), stop], 2.0).finished
	motor.queue_free()
	car.hide()
	# Elle cherche les feux rouges, au bout du chemin.
	create_tween().tween_property(mamie, "rotation:y", PI - 0.25, 0.5).set_trans(Tween.TRANS_SINE)
	_look(her, -0.65, 0.06, 0.45)
	await _pause(0.5)
	await _tell(Mamie.TITLE, ["Le temps que je sorte, elle était déjà au bout du chemin."])
	her.eyes = "down"
	create_tween().tween_property(mamie, "rotation:y", PI, 0.6).set_trans(Tween.TRANS_SINE)
	_look(her, 0.0, -0.40, 0.6)
	# De plus haut : le livre est par terre, devant ses pieds, dans la lumière de la porte.
	create_tween().tween_property(gleam, "light_energy", 1.5, 1.0)
	_glide(_shot(home, Vector3(1.75, 1.75, 12.7), Vector3(0.72, 0.42, 9.35)), 1.6)
	await _pause(0.8)
	await _tell(Mamie.TITLE, ["Et par terre, il y avait ça."])
	# Elle se baisse, le prend à deux pattes, et se relève avec.
	var stoop := Stoop.new()
	mamie.find_children("*", "Skeleton3D", true, false)[0].add_child(stoop)
	var arms := _hold(mamie, book, 0.0)
	arms.wanted = 1.0
	_look(her, 0.0, 0.0, 0.5)
	await create_tween().tween_property(stoop, "by", 1.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).finished
	await _pause(0.25)
	Music.foley("etoffe", -8.0)
	_glide(_shot(home, Vector3(-0.35, 1.35, 12.7), Vector3(0.72, 0.72, 8.8)), 2.6)
	var lift := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	lift.tween_property(stoop, "by", 0.0, 0.95)
	lift.tween_property(book, "position", mamie.position + Vector3(0, 0.62, 0.58), 0.95)
	lift.tween_property(book, "scale", Vector3.ONE * 0.56, 0.95)
	lift.tween_property(book, "quaternion", Quaternion.from_euler(Vector3(-0.35, PI, 0)), 0.95)
	await lift.finished
	her.eyes = "down"
	_look(her, 0.0, -0.28, 0.4)
	_beat = func(t: float):
		mamie.rotation.z = 0.012 * sin(t * 1.1)
		book.rotation.z = 0.02 * sin(t * 0.9)
	await _tell(Mamie.TITLE, ["« Fishodex »… Un livre de poissons ? Qui jette un livre de poissons, en pleine nuit ?"])
	her.eyes = "sad"
	await _tell(Mamie.TITLE, ["Je n'ai plus jamais revu vos parents."])
	# Dans la maison, on pleure : elle rentre, le livre contre elle.
	_beat = Callable()
	Music.cue(990, 1.2)
	her.eyes = "wide"
	her.mouth = "o"
	await _look(her, 0.9, 0.1, 0.3)
	await _tell("Le terrier", ["Ouiiin ! Ouiiiiin !"], 1.9)
	_look(her, 0.0, 0.0, 0.3)
	her.eyes = "open"
	her.mouth = "own"
	book.reparent(mamie)
	_trot(mamie, [stop + Vector3(-0.55, 0, -0.5), Vector3(0.0, 0.05, 6.6), Vector3(0, 0.12, 3.6)], 1.75)
	await _pause(1.5)
	await _shade(1.0, 1.0)


## Elle marche par ces points : elle part et s'arrête en douceur, se tourne vers où elle va, et ses pas suivent sa vitesse.
func _trot(who: Node3D, by: Array, speed: float) -> Tween:
	var path := Curve3D.new()
	var spots := [who.position] + by
	for i in spots.size():
		var way: Vector3 = (spots[mini(i + 1, spots.size() - 1)] - spots[maxi(i - 1, 0)]) / 6.0
		path.add_point(spots[i], -way, way)
	var far := path.get_baked_length()
	var anim: AnimationPlayer = who.find_children("*", "AnimationPlayer", true, false)[0]
	_act(who, "walk")
	var gone := [0.0, _clock]
	var go := who.create_tween()
	go.tween_method(func(k: float):
		# Lancée au bout d'un cinquième du chemin, freinée sur le dernier.
		var s := far * lerpf(k, smoothstep(0.0, 1.0, k), 0.75)
		var pace: float = (s - gone[0]) / maxf(_clock - gone[1], 0.001)
		gone[0] = s
		gone[1] = _clock
		# Un cycle de marche couvre 3,8 m à la taille 1 (mesuré) ; de petits pas pressés en plus.
		anim.speed_scale = clampf(pace * 0.42 / who.scale.x, 0.35, 1.3)
		who.position = path.sample_baked(s, true)
		var ahead := path.sample_baked(minf(s + 0.12, far), true) - path.sample_baked(maxf(s - 0.05, 0.0), true)
		if ahead.length() > 0.02:
			who.rotation.y = lerp_angle(who.rotation.y, atan2(-ahead.x, -ahead.z), 0.16)
		who.rotation.x = -0.07 * minf(pace, 1.0), 0.0, 1.0, far / speed)
	go.tween_callback(func():
		who.rotation.x = 0.0
		_act(who, "reste"))
	return go


## Devant le feu : quatre petits au chaud dans le panier à laine. On choisit le sien, et Mamie raconte la suite.
func _cradle() -> void:
	_inside(true)
	Music.play_cutscene("res://assets/music/take_a_nap.mp3")
	_cut(_shot(den, Vector3(-1.6, 2.1, 6.3), Vector3(-2.6, 0.42, 0.6)), 46.0)
	_basket()
	# En carré : Pruneau et Civet derrière, Terrine et Moutarde devant (hero_pick.gd s'y déplace aux flèches).
	var spots := [Vector2(-0.40, 0.04), Vector2(0.40, 0.04), Vector2(-0.40, 0.66), Vector2(0.40, 0.66)]
	var babies: Array[Node3D] = []
	for i in 4:
		babies.append(_kid(i, BASKET + Vector3(spots[i].x, 0.05, spots[i].y), [3.0, 3.28, 3.04, 3.24][i], 0.36, 1.28))
	# Le livre, posé sur l'accoudoir : il y reste.
	var book := _cast(FISHODEX, _set)
	book.transform = Transform3D(Basis.from_euler(Vector3(-PI / 2.0, 0.3, 0)).scaled(Vector3.ONE * 0.62), Vector3(-1.05, 1.0, 0.75))
	den.mamie.put_down(true)
	den.mamie.feel("sad", "own")
	# Un qui dort, un qui rit, un qui pleure, et Pruneau qui regarde tout.
	var moods := [["open", "o"], ["shut", "own"], ["happy", "big"], ["shut", "big"]]
	var lift := [0.0, 0.0, 0.0, 0.0]
	var asking := [false]
	var back := [0.0]
	# Depuis quand chacun est réveillé, et l'heure de l'image d'avant.
	var up_since := [-1.0, -1.0, -1.0, -1.0]
	var last := [0.0]
	_company(babies, [den.mamie.wool, book])
	_beat = func(t: float):
		# Chacun gigote à sa façon, avec des pauses ; celui qu'on regarde se dresse, bien réveillé.
		for i in 4:
			var one: Alive = babies[i].get_meta("alive")
			var up: float = lift[i]
			if up < 0.5:
				up_since[i] = -1.0
			else:
				if up_since[i] < 0.0:
					up_since[i] = 0.0
					one.flick(i % 2)
				up_since[i] += t - last[0]
			# Pendant le choix, tous dorment sauf celui qu'on montre.
			var awake: Array = HeroPick.wake(i, up_since[i])
			var asleep: bool = up < 0.5 and not asking[0]
			one.eyes = moods[i][0] if asleep else awake[1]
			one.mouth = moods[i][1] if asleep else awake[2]
			# Pendant le choix, ils lèvent tous le museau vers nous.
			one.stare = cam if up > 0.5 or asking[0] else null
			one.tilt = awake[3] + Vector3(0.5 if one.stare else 0.0, 0, 0)
			# Moutarde bondit avant même d'ouvrir les yeux.
			var hop: float = 0.16 * sin(PI * up_since[i] / 0.5) if i == 3 and up_since[i] > 0.0 and up_since[i] < 0.5 else 0.0
			var fuss := (maxf(0.0, _whim(i, t * 0.5) * 1.6) if i < 3 else 0.7 + 0.3 * _whim(i, t)) * (1.0 - 0.7 * up)
			babies[i].rotation.z = [0.08, 0.03, 0.12, 0.09][i] * sin(t * [2.3, 1.1, 3.4, 6.1][i] + i) * fuss
			# Ils se renversent un peu en arrière : vus d'au-dessus, on lit leur visage.
			babies[i].rotation.x = 0.06 * _whim(i + 9, t * 0.6) + 0.30 * back[0]
			babies[i].position.y = 0.05 + [0.05, 0.01, 0.07, 0.03][i] * absf(sin(t * [2.0, 1.1, 3.1, 6.1][i])) * fuss + 0.10 * up + hop
			babies[i].scale = Vector3.ONE * 0.36 * Kin.LIST[i].size * (1.0 + 0.10 * up)
		last[0] = t
		den.mamie.gaze = Vector3(-0.30, 0.05 + 0.30 * _whim(20, t * 0.35), 0.05 * _whim(21, t * 0.3))
	await _shade(0.0, 1.4 if _from == "" else 0.4)
	if _from == "":
		_glide(_shot(den, Vector3(-1.9, 2.0, 5.7), Vector3(-2.6, 0.36, 0.6)), 9.0)
		await _tell(Mamie.TITLE, ["Je vous ai installés au chaud, tous les quatre, dans mon panier à laine.", "Et je vous ai regardés, l'un après l'autre."])
	asking[0] = true
	create_tween().tween_method(func(k: float): back[0] = k, 0.0, 1.0, 1.4)
	await _glide(_shot(den, BASKET + Vector3(0.52, 3.60, 1.88), BASKET + Vector3(0.52, 0.18, -0.41)), 1.5).finished
	var screen := HeroPick.new()
	ui.add_child(screen)
	await screen.pick(cam, babies, lift)
	asking[0] = false
	_chosen = true
	Game.save()
	if _from == "choix":
		return
	create_tween().tween_method(func(k: float): back[0] = k, 1.0, 0.0, 1.2)
	# Un mot pour chacun de ceux qu'on joue.
	for i in Party.cast():
		lift[i] = 0.6
		_glide(_shot(den, BASKET + Vector3(spots[i].x + 0.15, 2.15, spots[i].y + 1.55), BASKET + Vector3(spots[i].x + 0.05, 0.22, spots[i].y + 0.10)), 1.6)
		await _tell(Mamie.TITLE, [[
			"Toi, tu ne dormais pas. Tu regardais la porte.",
			"Toi, tu dormais déjà. D'une seule oreille.",
			"Toi, tu riais. Personne n'avait encore rien dit de drôle.",
			"Toi, tu pleurais plus fort que les trois autres réunis."][i]])
		lift[i] = 0.0
	_glide(_shot(den, Vector3(-1.8, 1.9, 5.6), Vector3(-2.45, 0.46, 0.6)), 2.4)
	await _tell(Mamie.TITLE, [
		"Plus tard, quand vous avez demandé où étaient vos parents, j'ai dit : en voyage.",
		"C'était plus facile à dire que la vérité. La vérité, c'est que je n'en savais rien."])
	await _shade(1.0, 1.0)


func _basket() -> void:
	Props.turned(_set, [Vector2(0.80, 0), Vector2(1.00, 0.16), Vector2(1.07, 0.34), Vector2(1.01, 0.34), Vector2(0.92, 0.16), Vector2(0, 0.10)], BASKET, WICKER, 28)
	for i in 28:
		var a := TAU * i / 28
		Props.part(_set, "ball", BASKET + Vector3(cos(a) * 1.05, 0.35, sin(a) * 1.05), Vector3(0.24, 0.10, 0.14), WICKER.lightened(0.18) if i % 2 else WICKER.darkened(0.15)).rotation.y = -a + PI / 2.0
	Props.part(_set, "ball", BASKET + Vector3.UP * 0.12, Vector3(1.84, 0.3, 1.84), Den.CREAM)


# --- L'album -------------------------------------------------------------------------------

func _album() -> void:
	Music.play_cutscene("res://assets/music/kalimba.mp3")
	_first_steps()
	_photo("La première année")
	await _shade(0.0, 0.7)
	await _tell(Mamie.TITLE, ["Vous avez couru avant de savoir marcher. Ma pelote ne s'en est jamais remise."])
	await _growing()
	await _by_the_lake()
	await _shade(1.0, 0.9)
	_frame.hide()


## Moutarde a volé la pelote de Mamie : il la pousse à coups de patte, les trois autres lui courent après.
func _first_steps() -> void:
	_inside(true)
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


## La toise : ils grandissent tous les quatre contre le même tronc, puis le crayon de Mamie passe de l'un à l'autre.
## Moutarde fait effacer son trait, et le veut au bout des oreilles.
func _growing() -> void:
	_inside(true)
	den.mamie.put_down(true)
	var row: Array[Node3D] = []
	var x := func(i: int) -> float: return Den.TRUNK.x + (i - 1.5) * Den.GAP
	for i in 4:
		row.append(_kid(i, Vector3(x.call(i), 0, Den.EDGE + 0.62), PI + [-0.08, 0.05, -0.05, 0.08][i], TALL[0], 1.22))
	var wide := _shot(den, Vector3(0.50, 1.25, 1.05), Vector3(0.40, 0.72, Den.EDGE + 0.4))
	_cut(wide, 56.0)
	var grow := _set.create_tween()
	for step in range(1, TALL.size()):
		grow.tween_interval(0.8)
		grow.tween_callback(func():
			Music.cue(520 + 130 * step, 1.25)
			for i in 4:
				(row[i].get_meta("head") as BigHead).by = lerpf(1.22, 1.0, step / 3.0))
		for i in 4:
			var pop := grow.parallel() if i else grow
			pop.tween_property(row[i], "scale", Vector3.ONE * TALL[step] * Kin.LIST[i].size, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_company(row, [den.to_global(Vector3(0.45, 1.5, Den.EDGE + 0.2)), den.to_global(Vector3(0.45, 1.6, 1.3))])
	# Le dos au tronc : une tête qui tourne vraiment y planterait ses oreilles.
	for kid in row:
		(kid.get_meta("alive") as Alive).reach = 0.22
	_beat = func(t: float):
		# Ils se tortillent un peu ; tenir en place, c'est long.
		for i in 4:
			row[i].rotation.z = 0.04 * _whim(i, t * 0.6)
			row[i].rotation.x = 0.03 * _whim(i + 5, t * 0.5)
	_photo("De deux à neuf ans")
	await _pause(0.6)
	await _tell(Mamie.TITLE, ["Chaque année, je vous alignais contre le même tronc, et le nouveau trait effaçait l'ancien."])
	if grow.is_running():
		await grow.finished
	var pencil := _pencil()
	for i in 4:
		# De biais pour le premier : le fauteuil reste hors champ.
		_glide(_shot(den, Vector3(x.call(i) + 0.42 - 0.14 * i, 1.32, 0.12), Vector3(x.call(i) + 0.05, 1.04, Den.EDGE + 0.4)), 0.8)
		(row[i].get_meta("alive") as Alive).stare = pencil
		var goal := Den.notch_at(i, TALL[-1], false)
		await create_tween().tween_property(pencil, "position", goal, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).finished
		await _mark(pencil, i, goal)
		await _pause(0.3)
		if i < 3:
			(row[i].get_meta("alive") as Alive).stare = null
	var loud: Alive = row[3].get_meta("alive")
	loud.eyes = "wide"
	loud.mouth = "big"
	await _tell("Moutarde", ["Et les oreilles, alors ? Les oreilles, ça compte !"], 1.5)
	await _rub(pencil, 3)
	loud.eyes = "happy"
	var high := Den.notch_at(3, TALL[-1], true)
	_glide(_shot(den, Vector3(x.call(3), 1.40, 0.30), Vector3(x.call(3), 1.12, Den.EDGE + 0.4)), 0.6)
	await create_tween().tween_property(pencil, "position", high, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).finished
	await _mark(pencil, 3, high)
	Music.sfx("catch")
	await _pause(0.3)
	pencil.queue_free()
	loud.stare = null
	(row[1].get_meta("alive") as Alive).stare = den.notches[3]
	(row[2].get_meta("alive") as Alive).stare = den.notches[3]
	(row[2].get_meta("alive") as Alive).mouth = "o"
	await _glide(wide, 1.1).finished
	await _tell(Mamie.TITLE, ["Civet poussait trop vite, Terrine trichait sur la pointe des pattes…", "Et cette année-là, c'est Moutarde qui a gagné."])


## Le gros crayon de Mamie, sa pointe à l'origine, la gomme au bout.
func _pencil() -> Node3D:
	var made := Node3D.new()
	_set.add_child(made)
	made.position = Den.notch_at(0, TALL[-1], false) + Vector3(-0.8, 0.5, 0.2)
	var body := Node3D.new()
	made.add_child(body)
	body.name = "Corps"
	body.rotation = Vector3(0.75, 0, -0.55)
	Props.turned(body, [Vector2(0, 0), Vector2(0.014, 0.035)], Vector3.ZERO, Den.DARK, 8)
	Props.turned(body, [Vector2(0.014, 0.035), Vector2(0.036, 0.095)], Vector3.ZERO, Color("f0cf9a"), 8)
	Props.turned(body, [Vector2(0.036, 0.095), Vector2(0.036, 0.40)], Vector3.ZERO, Color("e5574f"), 8)
	Props.turned(body, [Vector2(0.038, 0.40), Vector2(0.038, 0.44)], Vector3.ZERO, Color("e8c25a"), 8)
	Props.turned(body, [Vector2(0.034, 0.44), Vector2(0.034, 0.49), Vector2(0, 0.50)], Vector3.ZERO, Color("f3a6b4"), 8)
	return made


## Le trait se dessine de gauche à droite, sous la pointe.
func _mark(pencil: Node3D, i: int, at: Vector3) -> void:
	var line := den.notches[i]
	line.position = at
	line.scale = Vector3(0.01, 1, 1)
	line.show()
	Music.foley("etoffe", -6.0, 1.7)
	var draw := pencil.create_tween()
	draw.tween_method(func(k: float):
		line.scale.x = maxf(k, 0.01)
		pencil.position = at + Vector3(Den.NOTCH * k, 0.012 * sin(k * 22.0), 0.02), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await draw.finished
	Music.cue(620 + 110 * i, 1.3)


## Il se retourne, et la gomme efface le trait en quelques allers-retours.
func _rub(pencil: Node3D, i: int) -> void:
	var line := den.notches[i]
	var at := line.position
	var body: Node3D = pencil.get_node("Corps")
	var way := body.rotation
	var over := pencil.create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	# La gomme prend la place de la pointe.
	over.tween_property(body, "rotation", Vector3(-0.75, 0, PI - 0.55), 0.3)
	over.tween_property(body, "position", Basis.from_euler(Vector3(-0.75, 0, PI - 0.55)) * Vector3(0, -0.50, 0), 0.3)
	await over.finished
	var rub := pencil.create_tween()
	rub.tween_callback(Music.foley.bind("etoffe", -6.0, 1.4))
	rub.tween_method(func(k: float):
		line.scale.x = maxf(1.0 - k, 0.01)
		pencil.position = at + Vector3(Den.NOTCH * clampf(1.0 - k + 0.22 * sin(k * 26.0), 0.0, 1.0), 0.03 * sin(k * 40.0), 0.02), 0.0, 1.0, 0.85)
	await rub.finished
	line.hide()
	var again := pencil.create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	again.tween_property(body, "rotation", way, 0.25)
	again.tween_property(body, "position", Vector3.ZERO, 0.25)
	await again.finished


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
	# Mamie, au bord, les pattes jointes devant elle.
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
			(one[0] as Node3D).position = Vector3(0.09 * one[1], 0.86 + 0.012 * sin(t * 5.0), -0.56)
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
	await _tell(Mamie.TITLE, ["Il y a eu votre première pêche. Moutarde était dans l'eau avant sa ligne."])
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
	await _tell(Mamie.TITLE, ["Et toi, Pruneau, tu as eu le flotteur de ton papa. Tu ne l'as plus jamais quitté." if 0 in Party.cast() else "Pruneau a eu le flotteur de votre papa, et ne l'a plus jamais quitté."])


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
	var cast := Kin.cast()
	# Ceux qu'on joue restent à table : les premiers de la liste.
	var ours := Party.cast().size()
	# Tous en fer à cheval, tournés vers le gâteau : le lapin du joueur au milieu, deux autres sur leurs tabourets,
	# le dernier et Mamie debout aux deux bouts. Les places de devant restent à la caméra.
	for i in 3:
		var a: float = TAU * [2, 1, 3][i] / 5 + PI / 2 + 0.63
		var seat := table + Vector3(cos(a), 0, sin(a)) * 1.78
		var size: float = Kin.LIST[cast[i]].size
		var who := _rabbit(KIDS[cast[i]], seat + Vector3.UP * (0.49 - SitPose.BASE * size), PI / 2.0 - a, size)
		SitPose.freeze(who, true)
		SitPose.apply(who, true)
		party.append(who)
	var cake := table + Vector3(0.02, 0.86, 0.10)
	for one: Array in [[KIDS[cast[3]], 1.86, Kin.LIST[cast[3]].size], [Mamie.MODEL, -1.86, Mamie.SIZE]]:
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
			if gone[0] and i in range(ours, 4):
				continue
			party[i].rotation.z = [0.04, 0.09, 0.07, 0.08, 0.05][i] * sin(t * [2.1, 3.1, 2.7, 4.4, 2.3][i] + i * 1.3) + 0.03 * _whim(i, t)
		for one: Array in claps:
			_clap_beat(one[1], t * [0, 5.2, 6.4, 0, 3.0][one[0]] + one[0], 0.55 if one[0] == 4 else 1.0)
		# Celui-là ne tient plus en place.
		if not gone[0] or ours == 4:
			# Deux petits bonds, une pause : il s'accroupit, saute, se reçoit en s'écrasant un peu.
			var beat := fposmod(t * 1.5, 3.4)
			var k := fposmod(beat, 1.0) if beat < 2.0 else 0.0
			var up := clampf((k - 0.22) / 0.56, 0.0, 1.0)
			var low := 0.10 * (sin(clampf(k / 0.22, 0.0, 1.0) * PI) + sin(clampf((k - 0.78) / 0.22, 0.0, 1.0) * PI))
			party[3].position.y = 0.88 * up * (1.0 - up)
			party[3].scale = Vector3(1.0 + low * 0.6, 1.0 - low, 1.0 + low * 0.6) * Kin.LIST[cast[3]].size
		for i in 18:
			flames[i].visible = not blown[0]
			flames[i].scale.y = 0.10 * (1.0 + 0.25 * sin(t * 13.0 + i * 2.0))
		light.light_energy = 0.0 if blown[0] else 1.6 + 0.2 * sin(t * 9.0)
	_cut(_shot(den, table + Vector3(0.3, 3.2, 5.9), table + Vector3(0, 0.55, -0.3)), 42.0)
	_glide(_shot(den, table + Vector3(-0.1, 2.8, 5.5), table + Vector3(0, 0.6, -0.3)), 10.0)
	await _shade(0.0, 1.0)
	await _tell("Tout le monde", ["Joyeux dix-huit ans !!!"], 1.35)
	# Chaque joueur prend son souffle, se penche, et souffle.
	for i in range(1, ours):
		_blow(party[i], faces[i], den.to_global(cake))
	await _blow(party[0], faces[0], den.to_global(cake))
	blown[0] = true
	Music.foley("souffle", -6.0, 1.3)
	Don.puffs(_set, 8, Color(1, 1, 1, 0.5), {"period": 1.6, "rise": 0.5, "drift": 0.15, "sizes": Vector2(0.08, 0.22)}, Vector3(0.25, 0, 0.25)).position = cake + Vector3.UP * 0.5
	await _pause(0.5)
	for i in ours:
		create_tween().tween_property(party[i], "rotation:x", 0.0, 0.4).set_trans(Tween.TRANS_SINE)
		_look(faces[i], 0.0, 0.0, 0.3)
		faces[i].stare = null
	for one: Alive in faces:
		one.eyes = "happy"
		one.mouth = "big"
	await _pause(0.6)
	faces[3].eyes = "open"
	await _tell(Kin.title(cast[3]), ["Dernier dehors, dernier à pêcher !"], 1.5)
	# Et il file, sort du champ ; les deux autres sautent de leur tabouret et le suivent. Sauf ceux qu'on joue.
	gone[0] = true
	if ours == 4:
		await _shade(1.0, 0.6)
		return
	for one: Array in claps:
		one[1].wanted = 0.0
	faces[0].stare = party[3]
	faces[4].stare = party[3]
	faces[4].mouth = "o"
	_dash(party[3], [table + Vector3(-3.4, 0, 1.6), table + Vector3(-5.8, 0, 3.0)], 5.4)
	await _pause(0.55)
	if ours < 2:
		await _hop_down(party[1], table)
		_dash(party[1], [table + Vector3(-2.7, 0, -0.2), table + Vector3(-5.4, 0, 2.6)], 5.0)
	if ours < 3:
		await _hop_down(party[2], table)
		await _dash(party[2], [table + Vector3(2.7, 0, 0.2), table + Vector3(3.6, 0, 2.6), table + Vector3(4.4, 0, 5.0)], 5.2).finished
	faces[4].eyes = "happy"
	await _pause(0.5)
	await _shade(1.0, 0.6)


func _blow(who: Node3D, face: Alive, cake: Vector3) -> void:
	face.stare = cake
	face.eyes = "shut"
	face.mouth = "o"
	await _look(face, 0.0, 0.22, 0.4)
	create_tween().tween_property(who, "rotation:x", -0.22, 0.16)
	await _look(face, 0.0, -0.25, 0.16)


## Il saute de son tabouret, dos à la table : une vraie courbe, les jambes se déplient en l'air, il se reçoit souplement.
func _hop_down(who: Node3D, table: Vector3) -> void:
	var from := who.position
	var big := who.scale
	var out := (from - table) * Vector3(1, 0, 1)
	var to := table + out.normalized() * 2.75
	Music.foley("etoffe", -8.0)
	var hop := who.create_tween()
	hop.tween_method(func(k: float):
		who.position = from.lerp(to, k) + Vector3.UP * 1.5 * k * (1.0 - k)
		who.rotation.x = -0.16 * sin(k * PI)
		SitPose.apply(who, true, 1.0 - smoothstep(0.05, 0.75, k)), 0.0, 1.0, 0.5)
	hop.tween_method(func(k: float):
		who.scale = big * Vector3(1.0 + 0.07 * sin(k * PI), 1.0 - 0.12 * sin(k * PI), 1.0 + 0.07 * sin(k * PI)), 0.0, 1.0, 0.16)
	await hop.finished
	SitPose.apply(who, false)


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
			who.position = Vector3(here.x + way.x * k, 0.10 * absf(sin(k * way.length() * 3.4)), here.z + way.z * k)
			who.rotation.y = lerp_angle(who.rotation.y, turn, 0.28), 0.0, 1.0, way.length() / pace)
		from = to
	return run


## Mamie sort un petit coffre de la poche de son châle, en tire le Fishodex, et le confie au lapin du joueur :
## il le mènera au Terminus, où sont ses parents.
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
	var ours := Party.cast()
	var mine: float = Kin.LIST[ours[0]].size
	var hero := _rabbit(KIDS[ours[0]], spot, atan2(-(CHAIR - spot).x, -(CHAIR - spot).z), mine)
	var him: Alive = hero.get_meta("alive")
	# Les autres joueurs, de part et d'autre : ils écoutent, s'étonnent et se réjouissent avec lui.
	var crew: Array[Node3D] = [hero]
	for seat in range(1, ours.size()):
		var at: Vector3 = CHAIR + [Vector3.ZERO, out * 1.15 + side * 1.55, out * 0.55 - side * 2.05, out * 0.25 + side * 2.35][seat]
		var kid := _rabbit(KIDS[ours[seat]], at, atan2(-(CHAIR - at).x, -(CHAIR - at).z), Kin.LIST[ours[seat]].size)
		crew.append(kid)
	var several := crew.size() > 1
	# À plusieurs, la caméra recule et monte : on voit Mamie entre leurs oreilles.
	var room: Vector3 = out * [0.0, 1.0, 1.7, 1.9][crew.size() - 1] + Vector3.UP * [0.0, 0.35, 0.55, 0.6][crew.size() - 1]
	var feel_all := func(eyes: String, mouth := "", stare: Variant = null):
		for kid in crew:
			var face: Alive = kid.get_meta("alive")
			face.eyes = eyes
			face.mouth = mouth if mouth else face.mouth
			face.stare = stare
	for kid in crew:
		(kid.get_meta("alive") as Alive).sights = [den.to_global(CHAIR + Vector3.UP * 1.9)]
	var toward := atan2(-out.x, -out.z)
	# Repère de Mamie : ses genoux, et sa poche, contre la hanche.
	# Au bord des genoux : le couvercle s'ouvre sans toucher son châle.
	var lap := _set.to_local(she.to_global(Vector3(0, 0.08, -0.78)))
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
		for i in crew.size():
			crew[i].rotation.z = 0.03 * _whim(1 + 7 * i, t * 0.5)
		if book.visible and not book.has_meta("given"):
			book.position.y = lap.y + 0.36 + 0.03 * sin(t * 2.0)
	_cut(_shot(den, CHAIR + room + out * 4.3 + side * 0.75 + Vector3.UP * 1.95, CHAIR + out * 0.4 - side * 0.15 + Vector3.UP * 0.92), 40.0)
	_glide(_shot(den, CHAIR + room + out * 4.0 + side * 0.65 + Vector3.UP * 1.9, CHAIR + out * 0.4 - side * 0.15 + Vector3.UP * 0.92), 10.0)
	await _shade(0.0, 0.8)
	await _tell(Mamie.TITLE, [_not_so_fast()])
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
	feel_all.call("wide", "o", chest)
	_glide(_shot(den, CHAIR + room + out * 3.3 + side * 0.75 + Vector3.UP * 2.0, CHAIR + out * 0.45 - side * 0.1 + Vector3.UP * 0.95), 2.4)
	she.feel("open")
	mood[0] = 0.0
	await _tell(Mamie.TITLE, ["Il dort là-dedans depuis dix-huit ans."])
	# Le couvercle se lève, la lumière sort, et le livre avec.
	she.feel("down")
	mood[0] = -0.25
	Music.foley("etoffe", -4.0, 0.7)
	create_tween().tween_property(lid, "rotation:x", 1.2, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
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
	feel_all.call("open", "big", book)
	await rise.finished
	she.feel("open")
	mood[0] = 0.05
	await _tell(Mamie.TITLE, ["Ce Fishodex, je l'ai ramassé la nuit où vos parents ont disparu."])
	# Elle le retourne : la réclame est collée au dos, et on la lit avec eux.
	mood[0] = -0.12
	var page := book.position + Vector3.UP * 0.20
	var wide := cam.global_transform
	# Par ses yeux à lui : on ne le voit plus.
	for kid in crew:
		kid.hide()
	Music.foley("etoffe", -4.0, 1.3)
	create_tween().tween_property(book, "rotation:y", toward + TAU + PI, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	page -= Vector3.UP * 0.13
	await _glide(_shot(den, page + out * 0.84 + Vector3.UP * 0.10, page), 1.1).finished
	await _tell(Mamie.TITLE, ["Je ne l'ai jamais ouvert : il n'est pas à moi. Mais le dos, dix-huit ans que je le relis.", "« Le paradis vous attend au Terminus ! »"])
	Music.foley("etoffe", -4.0, 1.3)
	create_tween().tween_property(book, "rotation:y", toward + TAU, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for kid in crew:
		kid.show()
	await _glide(wide, 0.9).finished
	# Elle lève les yeux, et ce qu'elle imagine s'ouvre au-dessus d'elle.
	mood[0] = 0.22
	await _glide(_shot(den, CHAIR + room + out * 5.3 + side * 1.0 + Vector3.UP * 2.15, CHAIR + out * 0.4 - side * 0.15 + Vector3.UP * 2.02), 1.1).finished
	Music.cue(880, 1.4)
	var dream := Dream.open(ui, cam.unproject_position(she.to_global(Vector3(0, 1.62, 0))), world)
	feel_all.call("open", "", den.to_global(CHAIR + Vector3.UP * 3.2))
	await _pause(0.6)
	await _tell(Mamie.TITLE, ["Il vous mènera jusqu'au Terminus. C'est là-bas que sont vos parents." if several else "Il te mènera jusqu'au Terminus. C'est là-bas que sont tes parents."])
	await _tell(Mamie.TITLE, ["Ce qu'ils y font, et pourquoi ils n'écrivent pas… ça, je l'ignore."])
	dream.leave()
	feel_all.call("open", "", book)
	mood[0] = 0.0
	_glide(_shot(den, CHAIR + room + out * 3.3 + side * 0.75 + Vector3.UP * 2.0, CHAIR + out * 0.45 - side * 0.1 + Vector3.UP * 0.95), 1.4)
	await _tell(Mamie.TITLE, ["J'attends ce jour depuis longtemps : celui où %s l'âge d'aller les chercher." % ("vous auriez" if several else "tu aurais")])
	she.feel("happy")
	feel_all.call("open", "own", book)
	await _tell(Mamie.TITLE, ["Remplissez-le de poissons, trouvez la route, et ramenez-les à la maison.", "Commencez par le marchand, sur la place. Il a bien connu votre père."] if several else ["Remplis-le de poissons, trouve la route, et ramène-les à la maison.", "Commence par le marchand, sur la place. Il a bien connu ton père."])
	# Il arrive dans ses pattes.
	book.set_meta("given", true)
	var hold := spot + hero.basis * Vector3(0, 0.62, -0.62)
	Music.foley("etoffe", -6.0)
	var arms := _hold(hero, book, 0.0)
	arms.wanted = 1.0
	var give := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	give.tween_property(book, "position", hold, 0.7)
	give.tween_property(book, "rotation", Vector3(-0.3, hero.rotation.y + PI + TAU, 0), 0.7)
	give.tween_property(glow, "light_energy", 0.0, 0.7)
	give.tween_property(book, "scale", Vector3.ONE * 0.62, 0.7)
	await give.finished
	# Contrechamp : il se tourne vers nous, le livre contre lui, et Mamie sourit derrière.
	feel_all.call("happy", "big")
	him.sights = []
	hero.rotation.y = PI - 0.1
	# Serrés autour de lui, pour la photo.
	for i in range(1, crew.size()):
		crew[i].position = spot + [Vector3.ZERO, Vector3(-1.15, 0, -0.15), Vector3(1.10, 0, 0.55), Vector3(-2.15, 0, 0.10)][i]
		crew[i].rotation.y = PI + [0.0, 0.18, -0.22, 0.30][i]
	# La photo se centre sur le groupe.
	var group := Vector3([0.0, -0.55, -0.2, -0.7][crew.size() - 1], 0, 0)
	var step: Vector3 = group + Vector3(0, 0, [0.0, 0.3, 0.8, 1.2][crew.size() - 1])
	book.position = spot + hero.basis * Vector3(0, 0.55, -0.62)
	# La couverture vers nous.
	book.rotation.y = hero.rotation.y
	_cut(_shot(den, spot + step + Vector3(0.75, 1.75, 4.1), spot + group + Vector3(0.25, 1.45, 0)), 46.0)
	await _pause(0.9)
	# « Tu obtiens… », comme pour tous les autres objets.
	book.hide()
	arms.wanted = 0.0
	var joys := crew.map(func(kid): return _reach(kid))
	for joy in joys:
		joy.skyward = true
	_glide(_shot(den, spot + step + Vector3(0.75, 1.55, 4.4), spot + group + Vector3(0.25, 1.75, 0)), 0.6)
	him.tilt.x = 0.3
	feel_all.call("open")
	await Obtained.present(_set, cam, _set.to_global(spot), "Le Fishodex", "Un carnet pour tous les poissons du coin.   [%s]" % Game.key_name("fishodex"), func(root: Node3D):
		var cover := FISHODEX.instantiate()
		root.add_child(cover)
		Toon.apply(cover)
		Toon.outline(cover), 0.62)
	for joy in joys:
		joy.wanted = 0.0
	him.tilt.x = 0.0
	feel_all.call("happy")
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
	for one in world.players:
		var i := maxi(0, ours.find(Party.hero(one.seat)))
		one.global_position = den.to_global(crew[i].position + Vector3.UP * 0.1)
		one.model.rotation.y = crew[i].rotation.y


## Mamie retient ceux qu'on joue pendant que les autres courent dehors.
func _not_so_fast() -> String:
	var names := Party.cast().map(func(i): return Kin.title(i))
	var last: String = names.pop_back()
	match names.size() + 1:
		1: return "Pas si vite, %s. Laisse courir les trois autres. J'ai gardé quelque chose pour toi." % last
		2: return "Pas si vite, %s et %s. Laissez courir les deux autres. J'ai gardé quelque chose pour vous." % [names[0], last]
		3: return "Pas si vite, %s et %s. Laissez %s courir. J'ai gardé quelque chose pour vous." % [", ".join(names), last, Kin.title(Kin.cast()[3])]
	return "Pas si vite, vous quatre. J'ai gardé quelque chose pour vous."


## Un petit coffre de bois cerclé de laiton, creux, doublé de velours, au couvercle bombé fait de douelles.
## Il s'ouvre par « Couvercle » ; on le tient par « Caisse ».
func _chest() -> Node3D:
	const WIDE := 0.54
	const DEEP := 0.35
	const TALL := 0.23
	var brass := Color("e8b848")
	var shine := Color("ffdc80")
	var velvet := Color("8c2f46")
	var chest := Node3D.new()
	_set.add_child(chest)
	var box := Node3D.new()
	box.name = "Caisse"
	chest.add_child(box)
	var plank := func(at: Node3D, p: Vector3, size: Vector3, k: int) -> MeshInstance3D:
		var made := Props.part(at, "box", p, size, Color.WHITE)
		made.material_override = Props.wood([Den.LOG, Den.LOG.lightened(0.10), Den.LOG.darkened(0.10)][k % 3])
		return made
	Props.part(box, "box", Vector3(0, 0.03, 0), Vector3(WIDE, 0.05, DEEP), Den.DARK)
	Props.part(box, "box", Vector3(0, 0.065, 0), Vector3(WIDE - 0.08, 0.03, DEEP - 0.08), velvet)
	for s: float in [-1.0, 1.0]:
		# Deux planches par côté, et le velours derrière.
		for k in 2:
			plank.call(box, Vector3(0, 0.075 + 0.105 * k, s * (DEEP / 2 - 0.016)), Vector3(WIDE, 0.100, 0.032), k + int(s))
			plank.call(box, Vector3(s * (WIDE / 2 - 0.016), 0.075 + 0.105 * k, 0), Vector3(0.032, 0.100, DEEP - 0.05), k + 1)
		Props.part(box, "box", Vector3(0, 0.13, s * (DEEP / 2 - 0.040)), Vector3(WIDE - 0.07, 0.17, 0.018), velvet)
		Props.part(box, "box", Vector3(s * (WIDE / 2 - 0.040), 0.13, 0), Vector3(0.018, 0.17, DEEP - 0.07), velvet)
		# Une poignée de corde, passée dans deux anneaux.
		Props.root(box, [Vector3(s * (WIDE / 2 + 0.005), 0.165, -0.07), Vector3(s * (WIDE / 2 + 0.045), 0.115, 0), Vector3(s * (WIDE / 2 + 0.005), 0.165, 0.07)], 0.022, 0.022, Color("e9d2a0"))
		for z: float in [-1.0, 1.0]:
			Props.part(box, "ball", Vector3(s * (WIDE / 2 + 0.004), 0.165, 0.07 * z), Vector3.ONE * 0.036, brass)
			# Aux coins : une cornière, ses clous, un pied rond.
			var corner := Vector3(s * (WIDE / 2 - 0.018), 0, z * (DEEP / 2 - 0.018))
			Props.part(box, "box", corner + Vector3(0, TALL / 2 + 0.005, 0), Vector3(0.052, TALL + 0.006, 0.052), brass)
			Props.part(box, "ball", corner + Vector3(0.006 * s, 0.0, 0.006 * z), Vector3(0.075, 0.055, 0.075), brass.darkened(0.12))
			for y: float in [0.05, 0.19]:
				Props.part(box, "ball", corner + Vector3(0, y, 0.027 * z), Vector3(0.022, 0.022, 0.012), shine)
	# La serrure.
	Props.part(box, "box", Vector3(0, 0.150, -DEEP / 2 - 0.006), Vector3(0.12, 0.13, 0.018), brass)
	Props.part(box, "ball", Vector3(0, 0.150, -DEEP / 2 - 0.016), Vector3(0.036, 0.036, 0.012), Den.DARK)
	Props.part(box, "box", Vector3(0, 0.128, -DEEP / 2 - 0.016), Vector3(0.014, 0.036, 0.010), Den.DARK)
	var lid := Node3D.new()
	lid.name = "Couvercle"
	chest.add_child(lid)
	# La charnière, du côté de Mamie. Le berceau du couvercle est un demi-rond autour de « axis ».
	lid.position = Vector3(0, TALL + 0.008, DEEP / 2)
	var axis := Vector3(0, 0.0, -DEEP / 2)
	var arch := func(x: float, wide: float, radius: float, thick: float, tint: Variant) -> void:
		for k in 9:
			var a := PI * (k + 0.5) / 9.0
			var p := axis + Vector3(x, sin(a) * radius * 0.86, cos(a) * radius)
			var size := Vector3(wide, thick, PI * radius / 9.0 * 1.10)
			var stave: MeshInstance3D = plank.call(lid, p, size, k) if tint == null else Props.part(lid, "box", p, size, tint)
			stave.rotation.x = PI / 2.0 - a
	arch.call(0.0, WIDE, DEEP / 2 - 0.012, 0.026, null)
	arch.call(0.0, WIDE - 0.05, DEEP / 2 - 0.032, 0.014, velvet)
	for s: float in [-1.0, 1.0]:
		arch.call(s * (WIDE / 2 - 0.022), 0.050, DEEP / 2 + 0.002, 0.026, brass)
		arch.call(s * 0.115, 0.034, DEEP / 2 + 0.001, 0.022, brass)
		# Les joues : des lattes de plus en plus courtes, sous l'arrondi.
		for k in 5:
			var y := (k + 0.5) / 5.0
			plank.call(lid, axis + Vector3(s * (WIDE / 2 - 0.028), y * 0.135, 0), Vector3(0.026, 0.0275, (DEEP - 0.04) * sqrt(1.0 - y * y)), k)
		for a: float in [0.6, PI / 2.0, PI - 0.6]:
			Props.part(lid, "ball", axis + Vector3(s * (WIDE / 2 - 0.022), sin(a) * (DEEP / 2 + 0.016) * 0.86, cos(a) * (DEEP / 2 + 0.016)), Vector3.ONE * 0.022, shine)
		Props.part(lid, "drum", Vector3(s * 0.115, -0.004, 0.012), Vector3(0.034, 0.07, 0.034), brass.darkened(0.15)).rotation.z = PI / 2.0
	# Le moraillon tombe sur la serrure.
	Props.part(lid, "box", axis + Vector3(0, 0.012, -DEEP / 2 - 0.012), Vector3(0.060, 0.075, 0.018), shine)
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


## « told » : Mamie raconte ce qu'on voit, sa bouche ne bouge pas à l'image.
func _inside(told := false) -> void:
	_new_set()
	den.mamie.alive.speakers = [] if told else [Mamie.TITLE, "Tout le monde"]
	_set.global_position = den.global_position
	cam.environment = den.eye.environment
	den.book.hide()
	# Tant qu'ils sont petits, personne n'a encore été mesuré.
	den.measure()
	for line in den.notches:
		line.visible = not told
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
	var made := _rabbit(KIDS[i], at, turn, size * Kin.LIST[i].size)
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
	if _from != "choix":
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
	await Dialogue.linger(copy)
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
	# Passer l'histoire, oui ; mais il faut bien savoir qui l'on joue.
	var pick := _from == "" and not _chosen
	name = "Passee"
	_goes_on = pick
	close()
	if pick:
		world.play_intro("choix")


func close() -> void:
	if _done:
		return
	_done = true
	if not _goes_on:
		Net.part()
	Game.time_of_day = _hour
	world.burrow.get_node("Battant").rotation.y = 0.0
	world.get_node("Sun").shadow_enabled = false
	den.mamie.calm()
	den.mamie.alive.speakers = [Mamie.TITLE, "Tout le monde"]
	den.mamie.wool.global_position = den.to_global(Den.WOOL)
	den.posy.show()
	den.mamie.show()
	den.book.show()
	den.measure()
	den.name_beds()
	den.eye.make_current()
	den.busy = false
	world.travelling = false
	world.player.show()
	world.player.set_controls_enabled(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Music.resume_game()
	queue_free()
