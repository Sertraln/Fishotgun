class_name Plonge
extends Cinema
## Les films de la bonne fin (contes/retour.gd). Sous l'eau derrière la Carpe ; les cinq réserves ; la plonge, où Papa et
## Maman lavent la vaisselle ; puis la dernière cloche, le petit déjeuner à sept, et le matin du Fishodex complet.

const FAR := Vector3(-1200, 0, -2700)
const KIDS := ["pruneau", "civet", "terrine", "moutarde"]
const SILVER := Color("dfe6ee")
const NIGHT := Color("0a1c33")
## Les réserves, dans l'ordre où l'on a visité les zones : mur, lumière.
const ROOMS := [[Color("4a3640"), Color("ff8a4a")], [Color("8fb6d6"), Color("c4e4ff")], [Color("b9772c"), Color("ffcf6a")], [Color("b0583a"), Color("ff9d6b")], [Color("5b6475"), Color("dbe6ff")]]
const ROOM := 7.0
const SINK := Vector3(0, 0, 40)
var _family := {}
var _swim: Array[Node3D] = []


func _ready() -> void:
	global_position = FAR
	cam = Camera3D.new()
	cam.far = 160.0
	add_child(cam)
	add_child(CutscenePause.new())


func _process(delta: float) -> void:
	_clock += delta
	for i in _swim.size():
		_swim[i].position.y += 0.22 * delta * cos(_clock * 1.7 + i * 1.9)
		_swim[i].rotation.z = 0.12 * sin(_clock * 2.3 + i)


## L'air du lieu : une couleur au fond, une lumière partout. Sans couleur, le vrai ciel.
func _air(sky := Color.TRANSPARENT, light := Color.WHITE, power := 0.7) -> void:
	if sky.a == 0.0:
		cam.environment = null
		return
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = light
	env.ambient_light_energy = power
	cam.environment = env


## Un lapin de la famille ; il a un visage, et rien dans les mains.
func _one(who: String, at: Vector3, turn := 0.0, home: Node3D = self) -> Node3D:
	var size := 1.0
	for kin: Dictionary in Kin.LIST:
		if kin.id == who:
			size = kin.size
	var made := _cast(load("res://assets/models/%s.glb" % who), home)
	made.scale = Vector3.ONE * size
	made.position = at
	made.rotation.y = turn
	var gun := made.find_child("Shotgun", true, false) as Node3D
	if gun:
		gun.hide()
	_act(made, "reste")
	made.set_meta("alive", Alive.give(made, who, []))
	_family[who] = made
	return made


func _face(who: String, eyes: String, mouth := "own") -> void:
	var one: Alive = _family[who].get_meta("alive")
	one.eyes = eyes
	one.mouth = mouth


func _say(id: String) -> void:
	for turn: Array in Conte.turns("terminus." + id):
		await Dialogue.say(turn[0], turn[1])


func _black(then: Callable) -> void:
	await Transition.play(then)


func _forget() -> void:
	_swim.clear()
	_family.clear()
	for one in get_children():
		if one != cam and not one is CutscenePause:
			one.queue_free()


# --- L'aller ---------------------------------------------------------------------------------

func go_in() -> void:
	Music.cut()
	await _black(_water)
	await _pause(1.0)
	await _say("eau")
	# Au bout, des fenêtres jaunes.
	_glide(_shot(self, Vector3(9.5, 1.2, 9.0), Vector3(17.0, 1.6, -4.0)), 4.5)
	for one in _swim:
		one.create_tween().tween_property(one, "position:x", one.position.x + 9.0, 5.0).set_trans(Tween.TRANS_SINE)
	await _pause(4.6)
	await _black(_pantries)
	await _walk()
	await _black(_kitchen)
	await _found()


func _water() -> void:
	Game.time_of_day = 23.0
	_forget()
	_air(NIGHT, Color("6fa8d8"), 0.75)
	cam.make_current()
	_cut(_shot(self, Vector3(-1.0, 0.6, 9.0), Vector3(0.6, 0.6, 0)), 52.0)
	_glide(_shot(self, Vector3(1.4, 0.9, 8.4), Vector3(1.8, 0.8, 0)), 9.0)
	var carp := FishSprite.make("carpe_simple", 4.2)
	add_child(carp)
	carp.position = Vector3(4.6, 1.3, -0.6)
	_swim.append(carp)
	for i in 4:
		var kid := _one(KIDS[i], Vector3(1.2 - 1.75 * i, 0.2 + 0.7 * (i % 2), 0.5 * (i % 2)))
		# À plat ventre, le nez vers la Carpe.
		kid.rotation = Vector3(-1.15, -PI / 2, 0)
		kid.rotation_order = EULER_ORDER_YXZ
		_face(KIDS[i], ["open", "wide", "open", "wide"][i], "o")
		_swim.append(kid)
	var dice := RandomNumberGenerator.new()
	dice.seed = 4
	for i in 60:
		var bubble := Props.part(self, "ball", Vector3(dice.randf_range(-9, 26), dice.randf_range(-6, 1), dice.randf_range(-7, 3)), Vector3.ONE * dice.randf_range(0.06, 0.22), Color("a8dcff"), true)
		bubble.create_tween().set_loops().tween_property(bubble, "position:y", 9.0, dice.randf_range(5.0, 11.0)).from(-7.0)
	for i in 22:
		Props.part(self, "ball", Vector3(-12 + i * 2.2, -5.2 + dice.randf_range(-0.6, 0.6), dice.randf_range(-9, 0)), Vector3(3.4, dice.randf_range(1.2, 3.2), 2.8), Color("16304c"))
	# Le Terminus vu d'en bas : sa cave, ses fenêtres, et la porte.
	Props.part(self, "box", Vector3(20, 2.0, -9.0), Vector3(17, 11, 2), Color("7a4a66"))
	for i in 6:
		Props.part(self, "box", Vector3(14.6 + 2.2 * i, 3.8, -7.95), Vector3(1.3, 1.6, 0.1), Color("ffcf6a"), true)
	Props.part(self, "box", Vector3(20, -0.9, -7.9), Vector3(2.4, 3.6, 0.2), Color("7a4a2c"))
	Props.label(self, "FERMER LA PORTE", Vector3(20, 1.4, -7.8), 0.42, Color("ffe0a0"))
	Props.lamp(self, Vector3(20, 3.6, -4.0), Color("ffcf6a"), 18.0, 3.0)
	Props.lamp(self, Vector3(1.5, 3.4, 4.0), Color("9fd0ff"), 14.0, 1.4)


func _pantries() -> void:
	_forget()
	_air(Color("120d18"), Color("c8b8d8"), 0.5)
	for i in ROOMS.size():
		var x := i * ROOM
		Props.part(self, "box", Vector3(x, -0.1, 0), Vector3(ROOM, 0.2, 7.0), ROOMS[i][0].darkened(0.35))
		Props.part(self, "box", Vector3(x, 2.6, -3.4), Vector3(ROOM, 5.4, 0.3), ROOMS[i][0])
		Props.part(self, "box", Vector3(x - ROOM / 2.0, 2.6, -2.6), Vector3(0.35, 5.4, 1.8), ROOMS[i][0].darkened(0.5))
		Props.part(self, "box", Vector3(x, 1.5, -2.7), Vector3(ROOM - 1.0, 0.14, 1.1), Color("7a5236"))
		Props.lamp(self, Vector3(x, 3.6, 0.6), ROOMS[i][1], 6.5, 1.8)
		for k in 5:
			for shelf in 2:
				var at := Vector3(x - 2.3 + 1.15 * k, 1.57 if shelf else 0.0, -2.7)
				_goods(i, at, k + shelf * 3)
	for i in 4:
		_one(KIDS[i], Vector3(-7.0 - 1.35 * i, 0, 0.4 * (i % 2)), -PI / 2)
	_cut(_shot(self, Vector3(-4.0, 1.9, 7.2), Vector3(-3.4, 1.4, 0)), 48.0)
	Music.play_file(Music.FATHER, -14.0)


## Ce que les zones ont livré, sans savoir à qui.
func _goods(room: int, at: Vector3, n: int) -> void:
	match room:
		0:
			for k in 3:
				Props.part(self, "ball", at + Vector3(0.28 * (k - 1), 0.2 + 0.16 * (k % 2), 0.1 * k), Vector3(0.46, 0.4, 0.44), Color("2a2530"))
			Props.part(self, "ball", at + Vector3(0.1, 0.3, 0.28), Vector3.ONE * 0.18, Color("ff7a2c"), true)
		1:
			Props.part(self, "box", at + Vector3(0, 0.36, 0), Vector3(0.72, 0.7, 0.7), Color("d3eefa")).rotation.y = 0.2 * n
		2:
			Props.part(self, "drum", at + Vector3(0, 0.36, 0), Vector3(0.66, 0.7, 0.66), Color("ffc21f"))
			Props.part(self, "drum", at + Vector3(0, 0.75, 0), Vector3(0.72, 0.12, 0.72), Color("fff1d0"))
		3:
			Props.turned(self, [Vector2(0.44, 0), Vector2(0.42, 0.18), Vector2(0.0, 0.72)], at, [Color("d8502c"), Color("e8a32c"), Color("8a3a1c")][n % 3], 12)
		4:
			var one := Node3D.new()
			add_child(one)
			one.position = at + Vector3.UP * 0.05
			Brochet.bell(one, 0.42)


func _walk() -> void:
	for i in 4:
		_trot(_family[KIDS[i]], [Vector3(ROOM * 4.4 - 1.35 * i, 0, 0.4 * (i % 2))], 3.6)
	await _glide(_shot(self, Vector3(ROOM * 4.0, 1.9, 7.2), Vector3(ROOM * 4.1, 1.4, 0)), 9.6).finished


func _kitchen() -> void:
	_forget()
	Music.cut()
	_air(Color("1a1220"), Color("ffe6cc"), 0.55)
	var at := SINK
	for x in range(-4, 5):
		for z in range(-2, 4):
			Props.part(self, "box", at + Vector3(x * 1.6, -0.1, z * 1.6), Vector3(1.58, 0.2, 1.58), Color("e9dcc8") if posmod(x + z, 2) else Color("8a5a5a"))
	Props.part(self, "box", at + Vector3(0, 2.6, -4.2), Vector3(14.4, 5.6, 0.3), Color("6b4350"))
	# Derrière nous, la porte des réserves, restée ouverte.
	Props.part(self, "box", at + Vector3(0, 2.6, 7.6), Vector3(18.0, 5.6, 0.3), Color("6b4350"))
	Props.part(self, "box", at + Vector3(0, 1.9, 7.4), Vector3(6.4, 3.9, 0.1), Color("ffcf8a"), true)
	for x: float in [-3.3, 3.3]:
		Props.part(self, "box", at + Vector3(x, 1.95, 7.3), Vector3(0.4, 4.1, 0.3), Color("3a2032"))
	Props.part(self, "box", at + Vector3(0, 3.95, 7.3), Vector3(7.0, 0.4, 0.3), Color("3a2032"))
	# L'évier, sa mousse, et des piles d'assiettes jusqu'au plafond.
	Props.part(self, "box", at + Vector3(0, 0.55, -3.2), Vector3(6.4, 1.1, 1.5), Color("9aa6b8"))
	Props.part(self, "box", at + Vector3(0, 1.12, -3.2), Vector3(5.6, 0.08, 1.1), Color("bfe6f5"))
	for i in 26:
		Props.part(self, "ball", at + Vector3(-2.6 + 0.2 * i, 1.2 + 0.09 * (i % 3), -3.2 + 0.36 * sin(i * 2.4)), Vector3.ONE * (0.3 + 0.12 * (i % 4)), Color("f6fbff"))
	for pile: Array in [[-5.6, 26], [-4.5, 17], [4.3, 21], [5.4, 30], [6.3, 13]]:
		for k: int in pile[1]:
			Props.part(self, "drum", at + Vector3(pile[0] + 0.03 * sin(k * 1.7), 0.06 + 0.12 * k, -3.0), Vector3(0.95, 0.07, 0.95), Color("fff8ec") if k % 2 else Color("d9e2ee"))
	Props.part(self, "box", at + Vector3(0, 3.6, -4.0), Vector3(3.0, 1.5, 0.1), Color("22304e"))
	Props.lamp(self, at + Vector3(0, 3.8, -0.6), Color("ffd49a"), 9.0, 2.2)
	Props.lamp(self, at + Vector3(4.0, 2.6, 2.6), Color("ff9d6b"), 7.0, 0.9)
	_one("papa", at + Vector3(-1.0, 0, -1.9), 0.0)
	_one("maman", at + Vector3(1.0, 0, -1.9), 0.0)
	var plate := Props.part(self, "drum", at + Vector3(-1.2, 1.35, -2.55), Vector3(0.9, 0.07, 0.9), Color("fff8ec"))
	plate.name = "Assiette"
	for i in 4:
		_one(KIDS[i], at + Vector3(-1.9 + 1.25 * i, 0, 5.6 + 0.3 * (i % 2)), 0.0)
	_cut(_shot(self, at + Vector3(0.3, 2.2, 3.6), at + Vector3(0, 1.5, -3.0)), 46.0)
	_glide(_shot(self, at + Vector3(0.1, 1.9, 2.2), at + Vector3(0, 1.4, -3.0)), 6.0)


func _found() -> void:
	var at := SINK
	# Il chante faux ; elle, plus fort.
	Music.hear(Voice.song(true), -8.0)
	await _pause(1.0)
	Music.hear(Voice.song(false), -4.0)
	await _say("chant")
	# De l'autre côté : les quatre, dans l'embrasure.
	_cut(_shot(self, at + Vector3(0.0, 1.6, 0.4), at + Vector3(0, 1.25, 6)), 50.0)
	for who: String in KIDS:
		_face(who, "open", "o")
	await _pause(1.8)
	# Les deux moitiés qu'ils avaient laissées sur le chemin, bord à bord, à côté de lui.
	_cut(_shot(self, at + Vector3(-2.75, 2.3, -0.6), at + Vector3(-2.15, 1.2, -2.6)), 40.0)
	for half: Array in [["demi_echarpe_2", Vector3(-2.62, 1.25, -2.5)], ["demi_echarpe", Vector3(-1.77, 1.25, -2.5)]]:
		var ours := Node3D.new()
		add_child(ours)
		Tresors.put(ours, half[0])
		# La neige de la Banquise est restée dehors.
		var snow := ours.find_child("Neige", true, false) as Node3D
		if snow:
			snow.hide()
		ours.scale = Vector3.ONE * 0.5
		ours.rotation.y = PI
		ours.create_tween().tween_property(ours, "position", at + half[1], 0.9).from(at + Vector3(-0.6, 1.9, -0.9)).set_trans(Tween.TRANS_SINE)
		await _pause(1.0)
	await _pause(0.7)
	# L'assiette tombe.
	var plate: Node3D = get_node("Assiette")
	plate.create_tween().tween_property(plate, "position:y", 0.05, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await _pause(0.32)
	Music.sfx("crash")
	plate.hide()
	for who in ["papa", "maman"]:
		_family[who].create_tween().tween_property(_family[who], "rotation:y", PI, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_face(who, "open", "o")
	_cut(_shot(self, at + Vector3(0.0, 1.7, 1.7), at + Vector3(0, 1.5, -1.9)), 40.0)
	await _pause(2.4)
	# Personne ne parle.
	Music.play_cutscene(Music.FATHER, true)
	for i in 4:
		_trot(_family[KIDS[i]], [at + Vector3([2.9, 0.5, -0.5, -2.9][i], 0, -0.6)], 4.4)
		_face(KIDS[i], "shut", "big")
	# D'en haut : les petits de dos, et leurs deux visages par-dessus.
	_cut(_shot(self, at + Vector3(0.9, 4.4, 3.6), at + Vector3(0, 1.2, -1.3)), 42.0)
	await _pause(1.5)
	for who in ["papa", "maman"]:
		_face(who, "shut", "own")
		# Entre les petits, pour qu'on les voie.
		_family[who].create_tween().tween_property(_family[who], "position", at + Vector3(-1.7 if who == "papa" else 1.7, 0, -1.3), 0.6).set_trans(Tween.TRANS_SINE)
	_glide(_shot(self, at + Vector3(0.3, 4.0, 2.9), at + Vector3(0, 1.3, -1.4)), 4.0)
	await _pause(3.4)
	await _say("trouves")
	Music.cut()
	for who: String in _family:
		_face(who, "wide", "own")
	await _say("avance")


# --- Le retour --------------------------------------------------------------------------------

func come_home() -> void:
	# Même assiette, même salade, même caméra que dans l'autre fin.
	var tray: Node3D = preload("res://scripts/terminus.gd").new()
	await _black(func():
		_forget()
		_air()
		cam.make_current()
		add_child(tray)
		Music.play_cutscene("res://assets/music/take_a_nap.mp3")
		tray.serve_hat(self))
	await _pause(1.6)
	await _say("cloche")
	await tray._cover()
	Music.cut()
	await _pause(0.8)
	await _black(_breakfast.bind(tray))
	await _pause(2.6)
	await _say("bus")
	await _pause(0.4)
	_cut(_place(Vector3(4.8, 5.4, 17.8), Vector3(0.2, 0.9, 10.4)), 44.0)
	_glide(_place(Vector3(2.8, 4.8, 16.8), Vector3(0.0, 0.9, 10.2)), 7.0)
	await _say("table")
	for who: String in _family:
		_face(who, "happy", "big")
	await _pause(1.2)
	await _the_end(Textes.one("terminus.fin"))


## Un point près du terrier, à cette hauteur au-dessus de sa porte.
func _yard(p: Vector3) -> Vector3:
	return Burrow.SPOT + Vector3(p.x, world.ground_height(Burrow.SPOT.x, Burrow.SPOT.z + Burrow.DOOR + 2.0) + p.y, p.z)


func _place(from: Vector3, at: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, _yard(from)).looking_at(_yard(at))


## Ceux qu'on joue sont déjà dans le film (retour.gd les remontre).
func _alone() -> void:
	for one: Node3D in world.players:
		one.hide()


## Posé sur l'herbe du vrai village.
func _on_grass(what: Node3D, x: float, z: float) -> void:
	var p := Burrow.SPOT + Vector3(x, 0, z)
	what.global_position = Vector3(p.x, world.ground_height(p.x, p.z), p.z)


## Le jour se lève devant le terrier : la table dehors, et sept assiettes.
func _breakfast(tray: Node3D) -> void:
	tray.queue_free()
	_forget()
	_air()
	Game.time_of_day = 7.0
	Music.play_cutscene(Music.MAIN_THEME, true)
	_alone()
	var table := _cast(preload("res://assets/models/table_pique_nique.glb"), self)
	_on_grass(table, 0.0, 10.6)
	var top := table.global_position + Vector3.UP * 1.0
	var who := ["mamie_clapier", "papa", "maman"] + KIDS
	for i in who.size():
		var a := TAU * i / who.size() + PI / 2.0
		var one := _one(who[i], Vector3.ZERO)
		_on_grass(one, cos(a) * 2.9, 10.6 + sin(a) * -2.3)
		one.rotation.y = atan2(cos(a), -sin(a))
		_face(who[i], "happy" if i % 2 else "open", "own")
		var dish := Props.part(self, "drum", Vector3.ZERO, Vector3(0.5, 0.05, 0.5), Color("fff8ec"))
		dish.global_position = top + Vector3(cos(a) * 1.0, 0.0, sin(a) * -0.55)
	var bus: Node3D = preload("res://scripts/fishobus.gd").new()
	bus.world = world
	add_child(bus)
	_on_grass(bus, 11.5, 13.5)
	bus.position.y += bus.RIDE
	bus.rotation.y = 0.9
	_cut(_place(Vector3(-3.0, 4.6, 26.0), Vector3(3.6, 1.4, 9.0)), 50.0)
	_glide(_place(Vector3(-1.0, 3.8, 23.0), Vector3(3.8, 1.4, 9.0)), 8.0)


func _the_end(copy: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 7
	add_child(layer)
	var word := Ink.label(layer, copy, 92, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.stroke(word, 26)
	word.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	word.offset_top = 70
	Ink.pop(word)
	Music.perfect(3)
	await _pause(4.5)


# --- Le matin du Fishodex complet --------------------------------------------------------------

## Les sept au bord de l'eau, une ligne chacun. C'est la seule scène du jeu où rien ne cloche.
func morning(shore: Vector2) -> void:
	await _black(func():
		_forget()
		_air()
		cam.make_current()
		Game.time_of_day = 7.4
		_alone()
		_shoreline(shore))
	await _pause(2.0)
	await _say("matin")
	# Le bouchon de Papa plonge. Tout le monde se lève.
	Music.sfx("water")
	for who: String in _family:
		_face(who, "wide", "big")
		var one: Node3D = _family[who]
		var hop := one.create_tween()
		hop.tween_property(one, "position:y", one.position.y + 0.5, 0.16).set_ease(Tween.EASE_OUT)
		hop.tween_property(one, "position:y", one.position.y, 0.18).set_ease(Tween.EASE_IN)
	await _pause(0.17)
	# Et l'image s'arrête là, comme une photo.
	await get_tree().process_frame
	var shot: Image = null if DisplayServer.get_name() == "headless" else get_viewport().get_texture().get_image()
	var layer := CanvasLayer.new()
	layer.layer = 7
	add_child(layer)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", _paper())
	card.size = Vector2(900, 570)
	card.position = (get_viewport().get_visible_rect().size - card.size) / 2.0
	card.pivot_offset = card.size / 2.0
	layer.add_child(card)
	var photo := TextureRect.new()
	if shot:
		photo.texture = ImageTexture.create_from_image(shot)
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.position = Vector2(26, 26)
	photo.size = Vector2(848, 477)
	card.add_child(photo)
	Ink.place(Ink.label(card, Textes.one("terminus.photo"), 28, Ink.RUST, HORIZONTAL_ALIGNMENT_CENTER), 0, 512, 900, 44)
	Music.sfx("slam")
	card.create_tween().tween_property(card, "rotation", -0.035, 0.4).from(0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await _pause(4.5)


static func _paper() -> StyleBoxFlat:
	var made := StyleBoxFlat.new()
	made.bg_color = Color("fff8ec")
	made.set_corner_radius_all(6)
	made.shadow_color = Color(0, 0, 0, 0.35)
	made.shadow_size = 14
	return made


func _shoreline(shore: Vector2) -> void:
	Music.play_cutscene(Music.FATHER, true)
	var lake := FishDB.LAKES[0][2] as Vector2
	var out := (lake - shore).normalized()
	var side := out.orthogonal()
	var who := ["papa", "maman", "mamie_clapier"] + KIDS
	for i in who.size():
		var p := Retour.dry(shore + side * (1.35 * (i - 3)) + out * 2.0, out) - out * 0.35
		var one := _one(who[i], Vector3.ZERO)
		one.global_position = Vector3(p.x, world.ground_height(p.x, p.y), p.y)
		one.rotation.y = atan2(-out.x, -out.y)
		_face(who[i], "open", "own")
		# Une ligne chacun.
		var hand := one.global_position + Vector3(out.x, 1.0, out.y) * Vector3(0.5, 1, 0.5)
		var far := p + out * (4.6 + 0.5 * (i % 3))
		var tip := hand + Vector3(out.x * 1.7, 1.2, out.y * 1.7)
		var cork := Vector3(far.x, FishDB_LEVEL, far.y)
		_stick(hand, tip, 0.06, Color("8a5a38"))
		_stick(tip, cork, 0.015, Color("fff8ec"))
		var bob := Props.part(self, "ball", Vector3.ZERO, Vector3.ONE * 0.26, Color("d8473c"))
		bob.global_position = cork
	var from := shore - out * 7.4 + side * 3.4
	var eye := Vector3(from.x, world.ground_height(shore.x, shore.y) + 3.6, from.y)
	var look := Vector3(shore.x + out.x * 2.0, world.ground_height(shore.x, shore.y) + 0.9, shore.y + out.y * 2.0)
	_cut(Transform3D(Basis.IDENTITY, eye).looking_at(look), 46.0)
	_glide(Transform3D(Basis.IDENTITY, eye - Vector3(side.x, 0, side.y) * 4.0).looking_at(look), 26.0)


const FishDB_LEVEL := -0.3


func _stick(a: Vector3, b: Vector3, wide: float, tint: Color) -> void:
	var one := Props.part(self, "drum", Vector3.ZERO, Vector3(wide, a.distance_to(b), wide), tint)
	var up := (b - a).normalized()
	var x := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	one.global_transform = Transform3D(Basis(x * wide, up * a.distance_to(b), x.cross(up) * wide), (a + b) / 2.0)
