extends Cinema
## Le Terminus, enfin : la façade dans la nuit, puis la carte. C'est l'écran du tout début, où l'on choisissait son
## lapin (hero_pick.gd) : même cadrage, même musique, et les mêmes gestes. Cette fois, c'est un client qui choisit.

const FAR := Vector3(-1200, 0, -1800)
## Le plateau, loin derrière la maison, et la place de chacun : celles du panier à laine (intro.gd).
const TRAY := Vector3(0, 0, -60)
const SPOTS := [Vector2(-0.40, 0.04), Vector2(0.40, 0.04), Vector2(-0.40, 0.66), Vector2(0.40, 0.66)]
const TURNS := [3.0, 3.28, 3.04, 3.24]
const WALL := Color("4a2a3c")
const BEAM := Color("3a2032")
const CLOTH := Color("f3e6d0")
const GOLD := Color("ffc93c")
const NEON := Color("ff5f4a")
const SILVER := Color("dfe6ee")

var _kids: Array[Node3D] = []
var _lift := [0.0, 0.0, 0.0, 0.0]
var _hatted := false
var _awake := [-1.0, -1.0, -1.0, -1.0]


## Toute la scène, du noir au noir.
func serve(ending: Node3D) -> void:
	world = ending.world
	cam = ending.cam
	Game.time_of_day = 23.0
	global_position = FAR
	_house()
	_tray()
	set_process(true)
	_cut(_shot(self, Vector3(1.5, 3.4, 21.5), Vector3(0.2, 3.7, 0)), 48.0)
	_glide(_shot(self, Vector3(0.4, 2.7, 13.5), Vector3(-0.3, 3.1, 0)), 7.0)
	await _pause(0.4)
	await ending._shade(0.0, 1.2)
	await _pause(4.2)
	await ending._shade(1.0, 0.9)
	Music.play_cutscene("res://assets/music/take_a_nap.mp3")
	_cut(_shot(self, TRAY + Vector3(0.52, 3.60, 1.88), TRAY + Vector3(0.52, 0.18, -0.41)), 46.0)
	ending._shade(0.0, 1.0)
	var screen := HeroPick.new()
	ending.ui.add_child(screen)
	ending.ui.move_child(screen, 0)
	await screen.replay(cam, _kids, _lift, HeroPick.last_choice())
	# Ce que Mamie disait de chacun, au mot près.
	for i in Party.cast():
		_lift[i] = 0.6
		_glide(_shot(self, TRAY + Vector3(SPOTS[i].x + 0.15, 2.15, SPOTS[i].y + 1.55), TRAY + Vector3(SPOTS[i].x + 0.05, 0.22, SPOTS[i].y + 0.10)), 1.6)
		await Dialogue.say("Un client", [Textes.one("lapins.mot", {}, i)], 0.8)
	await _cover()
	await ending._shade(1.0, 0.05)
	Music.cut()
	await _pause(1.2)
	# Dans le noir, loin derrière une porte, quelqu'un chante faux. On ne saura qui que dans la bonne fin.
	Music.hear(Voice.song(true), -13.0)
	await _pause(3.6)


## Le même plateau, à la fin de l'autre histoire : au milieu, juste un haut-de-forme.
func serve_hat(film: Cinema) -> void:
	world = film.world
	cam = film.cam
	global_position = FAR
	_hatted = true
	_tray()
	set_process(false)
	_cut(_shot(self, TRAY + Vector3(0.52, 3.60, 1.88), TRAY + Vector3(0.52, 0.18, -0.41)), 46.0)
	_glide(_shot(self, TRAY + Vector3(0.1, 2.7, 2.3), TRAY + Vector3(0.0, 0.3, 0.2)), 6.0)


## Une cloche d'argent descend sur le plateau.
func _cover() -> void:
	var dome := []
	for k in 13:
		dome.append(Vector2(1.55 * cos(k * PI / 24.0), 1.4 * sin(k * PI / 24.0)))
	var bell := Props.turned(self, dome, TRAY + Vector3(0, 4.6, 0.35), SILVER, 40)
	Props.part(bell, "ball", Vector3(0, 1.46, 0), Vector3.ONE * 0.24, GOLD)
	await _glide(_shot(self, TRAY + Vector3(0.0, 3.4, 4.6), TRAY + Vector3(0, 0.5, 0.35)), 1.0).finished
	for i in 4:
		_lift[i] = 0.0
	await create_tween().tween_property(bell, "position:y", 0.06, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).finished
	Music.sfx("slam")
	Music.cue(1760, 1.2)
	await _pause(0.9)


func _process(delta: float) -> void:
	_clock += delta
	for i in _kids.size():
		var up: float = _lift[i]
		_awake[i] = -1.0 if up < 0.5 else maxf(_awake[i], 0.0) + delta
		var wake: Array = HeroPick.wake(i, _awake[i])
		var one: Alive = _kids[i].get_meta("alive")
		one.eyes = wake[1]
		one.mouth = wake[2]
		one.stare = cam
		one.tilt = wake[3] + Vector3(0.5, 0, 0)
		_kids[i].position.y = 0.09 + 0.10 * up + 0.012 * sin(_clock * 1.4 + i)


# --- Le plateau ----------------------------------------------------------------------------

func _tray() -> void:
	Props.part(self, "box", TRAY + Vector3(0, -0.06, 0.3), Vector3(60, 0.1, 60), Color("7d2233"))
	Props.turned(self, [Vector2(0, 0.05), Vector2(1.25, 0.05), Vector2(1.45, 0.10), Vector2(1.62, 0.12), Vector2(1.62, 0.04), Vector2(0, 0.0)], TRAY + Vector3(0, 0, 0.35), SILVER, 40)
	# Un lit de salade, un peu de persil et des rondelles de citron.
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	for i in 26:
		var a := TAU * i / 26
		var r := dice.randf_range(1.02, 1.28)
		Props.part(self, "ball", TRAY + Vector3(cos(a) * r, 0.10, 0.35 + sin(a) * r), Vector3(0.30, 0.09, 0.22), Color("6fae4e") if i % 3 else Color("8cc75f")).rotation.y = -a
	for a: float in [0.5, 2.1, 3.6, 5.3]:
		Props.part(self, "drum", TRAY + Vector3(cos(a) * 1.18, 0.17, 0.35 + sin(a) * 1.18), Vector3(0.24, 0.035, 0.24), Color("ffd84a"))
		Props.part(self, "drum", TRAY + Vector3(cos(a) * 1.18, 0.18, 0.35 + sin(a) * 1.18), Vector3(0.18, 0.035, 0.18), Color("fff2a8"))
	# Les couverts du client : la fourchette à gauche, le couteau à droite.
	for x: float in [-1.95, 1.95]:
		Props.part(self, "box", TRAY + Vector3(x, 0.02, 0.75), Vector3(0.09, 0.03, 0.9), SILVER)
	Props.part(self, "box", TRAY + Vector3(1.97, 0.02, 0.0), Vector3(0.15, 0.03, 0.8), SILVER)
	Props.part(self, "box", TRAY + Vector3(-1.95, 0.02, 0.25), Vector3(0.24, 0.03, 0.14), SILVER)
	for x: float in [-0.095, 0.0, 0.095]:
		Props.part(self, "box", TRAY + Vector3(-1.95 + x, 0.02, 0.0), Vector3(0.045, 0.03, 0.5), SILVER)
	Props.lamp(self, TRAY + Vector3(-1.2, 2.6, 1.8), Color("ffc885"), 5.5, 1.5)
	Props.lamp(self, TRAY + Vector3(1.8, 2.8, -0.8), Color("ffa860"), 4.5, 0.7)
	if _hatted:
		var hat := Node3D.new()
		add_child(hat)
		hat.position = TRAY + Vector3(0, 0.12, 0.35)
		hat.rotation = Vector3(0.12, 0.3, 0.1)
		for one: Array in [[0.0, 0.05, 1.15, "5a3a78"], [0.36, 0.72, 0.72, "5a3a78"], [0.12, 0.16, 0.76, "e8b43c"], [0.73, 0.06, 0.80, "6d4a8c"]]:
			Props.part(hat, "drum", Vector3(0, one[0], 0), Vector3(one[2], one[1], one[2]), Color(one[3]))
		return
	for i in 4:
		var kid := _cast(load("res://assets/models/%s.glb" % Kin.LIST[i].id), self)
		kid.position = TRAY + Vector3(SPOTS[i].x, 0.09, SPOTS[i].y)
		kid.rotation = Vector3(0.30, TURNS[i], 0)
		kid.scale = Vector3.ONE * 0.39 * Kin.LIST[i].size
		var gun := kid.find_child("Shotgun", true, false) as Node3D
		if gun:
			gun.hide()
		_act(kid, "reste", 0.6)
		kid.set_meta("alive", Alive.give(kid, Kin.LIST[i].id, []))
		_kids.append(kid)


# --- La maison -----------------------------------------------------------------------------

func _box(p: Vector3, size: Vector3, color: Color, neon := false) -> MeshInstance3D:
	return Props.part(self, "box", p, size, color, neon)


func _house() -> void:
	_box(Vector3(0, -0.5, 0), Vector3(160, 1, 100), Color("2c3a34"))
	_box(Vector3(0, 0.01, 9.5), Vector3(160, 0.04, 6.5), Color("3a3038"))
	for i in 9:
		_box(Vector3(-24 + i * 6, 0.05, 9.5), Vector3(2.2, 0.03, 0.22), Color("d9c08a"))
	# Une longue vitre entre quatre montants, une porte, un toit à deux pentes.
	_box(Vector3(0, 2.3, -8.2), Vector3(14, 4.6, 0.4), Color("d98a45"), true)
	for x: float in [-7.0, 7.0]:
		_box(Vector3(x, 2.3, -4.2), Vector3(0.4, 4.6, 8.4), WALL)
	_box(Vector3(0, 0.55, 0), Vector3(14.4, 1.1, 0.5), WALL)
	_box(Vector3(0, 4.35, 0), Vector3(14.4, 0.9, 0.5), WALL)
	for x: float in [-7.0, -2.35, 2.35, 4.6, 7.0]:
		_box(Vector3(x, 2.4, 0.02), Vector3(0.45, 4.4, 0.56), BEAM)
	_box(Vector3(0, 0.02, -4), Vector3(14, 0.1, 8), Color("a5563f"))
	_box(Vector3(0, 4.9, -4), Vector3(15.4, 0.3, 9.6), Color("2c1a2c"))
	for s: float in [-1.0, 1.0]:
		_box(Vector3(0, 6.35, -4 + s * 2.5), Vector3(15.6, 0.3, 6.0), Color("3b2340")).rotation.x = s * 0.58
	_box(Vector3(5, 7.2, -5.5), Vector3(1.1, 3.0, 1.1), Color("5a3a3a"))
	_box(Vector3(3.5, 2.0, 0.05), Vector3(1.9, 3.9, 0.3), Color("7a4a2c"))
	_box(Vector3(3.5, 3.1, 0.22), Vector3(1.1, 0.8, 0.06), Color("ffcf7a"), true)
	Props.part(self, "ball", Vector3(4.1, 1.9, 0.28), Vector3.ONE * 0.2, GOLD, true)
	# L'enseigne.
	_box(Vector3(-0.6, 6.5, 0.9), Vector3(9.6, 2.1, 0.35), Color("1f1626"))
	for y: float in [5.5, 7.5]:
		_box(Vector3(-0.6, y, 1.1), Vector3(9.6, 0.1, 0.1), NEON, true)
	for x: float in [-5.4, 4.2]:
		_box(Vector3(x, 6.5, 1.1), Vector3(0.1, 2.1, 0.1), NEON, true)
	var title := Props.label(self, "LE TERMINUS", Vector3(-0.6, 6.5, 1.15), 1.12, Color("ffd76a"))
	title.outline_modulate = Color("c0392b")
	title.shaded = false
	var glow := Props.lamp(self, Vector3(-0.6, 7.0, 3.5), Color("ff6b4a"), 9.0, 1.6)
	# Elle grésille.
	var fizz := create_tween().set_loops()
	for wait: Array in [[2.3, 0.25], [0.07, 1.0], [0.09, 0.4], [0.06, 1.0], [1.4, 0.5], [0.08, 1.0]]:
		fizz.tween_interval(wait[0])
		fizz.tween_callback(func():
			title.modulate = Color(Color("ffd76a") * float(wait[1]), 1.0)
			glow.light_energy = 1.6 * wait[1])
	_guests()
	_board()
	for one: Array in [[Vector3(-3.5, 3.6, -3.4), 9.0], [Vector3(1.0, 3.6, -3.4), 9.0], [Vector3(0, 3.2, 3.6), 11.0]]:
		Props.lamp(self, one[0], Color("ffb45c"), one[1], 2.0)
	# La navette et la voiture du patron.
	var bus: Node3D = preload("res://scripts/fishobus.gd").new()
	bus.world = world
	add_child(bus)
	bus.position = Vector3(-9.2, bus.RIDE, 4.6)
	bus.rotation.y = -0.5
	var car := _cast(CAR, self)
	car.position = Vector3(11.0, 0, 3.6)
	car.rotation.y = 0.5
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for i in 46:
		var x := dice.randf_range(-34, 34)
		var z := dice.randf_range(-26, -11) if absf(x) < 13 else dice.randf_range(-24, 3)
		var pine: Node3D = preload("res://scripts/pine_tree.gd").new()
		add_child(pine)
		pine.position = Vector3(x, 0, z)
		pine.scale = Vector3.ONE * dice.randf_range(1.0, 1.9)
		pine.rotation.y = i


## Quatre tables, et autour, en ombres, les poissons qu'on a le plus pêchés.
func _guests() -> void:
	var known: Array = range(FishDB.count()).filter(func(i): return Game.unlocked[i])
	known.sort_custom(func(a, b): return int(Game.totals.get(FishDB.get_fish(a).id, 0)) > int(Game.totals.get(FishDB.get_fish(b).id, 0)))
	if known.is_empty():
		known = [0]
	for i in 4:
		var at: Vector3 = [Vector3(-5.6, 0, -2.6), Vector3(-3.5, 0, -4.6), Vector3(-0.9, 0, -2.4), Vector3(1.2, 0, -4.8)][i]
		Props.turned(self, [Vector2(0.9, 0.1), Vector2(0.75, 1.15), Vector2(0.85, 1.2), Vector2(0, 1.2)], at, CLOTH)
		Props.part(self, "ball", at + Vector3(0, 1.32, 0), Vector3(0.12, 0.4, 0.12), Color("ffd35e"), true)
		for k in 2:
			var side := k * 2.0 - 1.0
			var who := Sprite3D.new()
			who.texture = load(FishDB.image_path(known[(i * 2 + k) % known.size()]))
			who.pixel_size = 1.55 / who.texture.get_width()
			who.modulate = Color("3a1626")
			who.shaded = false
			who.flip_h = k == 1
			who.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			who.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			add_child(who)
			who.position = at + Vector3(side * 0.98, 1.75, 0.12)
			Props.part(self, "drum", at + Vector3(side, 0.55, 0), Vector3(0.7, 1.1, 0.7), BEAM)


## L'ardoise, à côté de la porte.
func _board() -> void:
	_box(Vector3(5.8, 1.55, 1.5), Vector3(2.2, 2.9, 0.16), Color("8a5a34"))
	_box(Vector3(5.8, 1.6, 1.6), Vector3(1.9, 2.5, 0.06), Color("22262c"))
	for line: Array in [["Ce soir", 2.4, 0.40, "ffd76a"], ["arrivage", 1.7, 0.36, "f6f0e0"], ["du jour", 1.2, 0.36, "f6f0e0"]]:
		var text := Props.label(self, line[0], Vector3(5.8, line[1], 1.66), line[2], Color(line[3]))
		text.outline_size = 0
		text.shaded = false
	Props.lamp(self, Vector3(5.8, 3.4, 3.4), Color("ffe0a0"), 4.0, 1.3)
