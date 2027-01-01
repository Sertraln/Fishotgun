class_name Duel
extends Antre
## Les boss des autres zones : le même film que celui du volcan (antre.gd), dans leur arène (arenes.gd), avec leur attaque à
## eux (surgele.gd, laque.gd, tandoori.gd, blindee.gd, doree.gd) et leur fin ridicule. Lancé par conte.gd.

## Par zone : son boss, sa gueule, les trois tons de son lac, son arène, son combat, et ce qu'il laisse.
const SETS := {
	"glace": {"boss": "grand_surgele", "jaws": Vector3(0.33, -0.16, 0), "tones": ["10284d", "3f86b8", "d9f3fb"], "prize": ["disquette_2", "souffle"]},
	"ruche": {"boss": "saumon_laque", "jaws": Vector3(0.37, -0.06, 0), "tones": ["5a2a10", "a35a1c", "e8a83c"], "prize": ["disquette_3", "bottes_cire"]},
	"desert": {"boss": "anguille_tandoori", "jaws": Vector3(0.29, 0.0, 0), "tones": ["2c1838", "5c2a4c", "a8564e"], "prize": ["disquette_4", "casque"]},
	"mine": {"boss": "sardine_blindee", "jaws": Vector3(0.45, -0.11, 0), "tones": ["34361f", "6a6a38", "aca65e"], "prize": ["disquette_5", "piece"]},
	"centre": {"boss": "carpe_doree", "jaws": Vector3(0.42, 0.24, 0), "tones": ["123c44", "2f7f7c", "f0cf7a"], "prize": ["disquette_6"]},
	"terminus": {"boss": "don_brochet", "jaws": Vector3(0.40, -0.04, 0), "tones": ["142a36", "2f5f6c", "a8d0c4"], "prize": []},
}

## L'objet que laisse ce boss, le dernier de sa liste ; rien pour le Don. Le Croque-Magma est à part (antre.gd).
static func trophy(which: String) -> String:
	for one: Dictionary in SETS.values():
		if one.boss == which:
			return "" if one.prize.is_empty() else one.prize[-1]
	return "braise"


## La part du poisson que couvre sa croûte, intacte : on doit toujours le reconnaître.
const CRUST := 0.5

var zone := ""
## Écartés, pour le voir jaillir entre eux.
var _apart := false
## La grotte d'où l'on vient (les galeries des taupes) : effacée le temps du combat, et rendue après.
var _den: Node3D


## Vrai s'il est battu. Appelé pendant une scène de conte.gd : les commandes sont déjà coupées, et c'est lui qui les rend.
func run(w: Node3D, which: String, from := "") -> bool:
	name = "Antre"
	world = w
	zone = which
	var set_: Dictionary = SETS[zone]
	boss = set_.boss
	armor = boss
	dead = boss
	jaws = set_.jaws
	Surge.tones = set_.tones.map(func(one): return Color(one))
	var home: Vector3 = world.player.global_position
	_den = world.cave
	world.add_child(self)
	world.player = world.players[0]
	world.travelling = true
	var opened := [false]
	Transition.play(func():
		var late := Time.get_ticks_msec() + 3000
		while Net.on() and Net.watchers().size() < Net.team.size() and Time.get_ticks_msec() < late:
			await get_tree().process_frame
		_build()
		opened[0] = true)
	while not opened[0]:
		await get_tree().process_frame
	_filming = true
	if from == "":
		await _wake()
	Game.bosses[boss] = maxi(1, int(Game.bosses.get(boss, 0)))
	Game.save_soon()
	var won := from == "fin"
	while not won:
		won = await _battle(from == "mue")
		if not won and await Dialogue.ask(Kin.title(_cast_[0].i), Textes.question("boss.perdu"), Textes.answers("boss.perdu")) != 0:
			break
	if won:
		for one in world.players:
			Game.as_player(one.seat, Game.cool_down)
		Game.beat_boss(boss)
		_end_shot()
		dress(boss)
		paint.set_shader_parameter("crust", 0.0)
		fish_long = LONG
		fish.show()
		_apart = true
		_row(4.6)
		await call("_end_" + zone)
		_end_shot()
		fish.hide()
		_apart = false
		_row(4.6)
		await _prizes(set_.prize)
	await Transition.play(func(): _go_home(home))
	# Seulement ici : libéré plus tôt, il n'aurait jamais répondu.
	queue_free()
	return won


func _place() -> Lair:
	return {"glace": Arenes.Icebergs, "ruche": Arenes.Sirop, "desert": Arenes.Ponton, "mine": Arenes.Boite, "centre": Arenes.Voeux, "terminus": Arenes.Salle}[zone].new()


func _rival() -> MagmaFight:
	return {"glace": Surgele, "ruche": Laque, "desert": Tandoori, "mine": Blindee, "centre": Doree, "terminus": Brochet}[zone].new()


func _build() -> void:
	if _den:
		# Son noir (echo.gd) se colle à toutes les caméras, celle-ci comprise.
		# Cachée seulement : son sol doit rester là pour y revenir.
		_den.hide()
		DSScreen.bare = false
		DSScreen.apply()
	super()
	_bubbling.volume_db = -60.0
	Surge.dye(paint)
	cam.environment.background_color = (lair as Arenes.Rive).sky
	cam.environment.ambient_light_color = (lair as Arenes.Rive).glow.lerp(Color("8a86a8"), 0.5)


## En armure tant que dure le premier temps, puis à nu.
func dress(id: String) -> void:
	super(id)
	paint.set_shader_parameter("crust", CRUST if fighting and _phase() == 0 else 0.0)


func _phase() -> int:
	for one in get_children():
		if one is MagmaFight:
			return one.phase
	return 0


func _process(delta: float) -> void:
	super(delta)
	if not fighting:
		return
	# Sa croûte tombe par plaques, à mesure qu'on l'entame.
	for one in get_children():
		if one is MagmaFight and one.phase == 0:
			paint.set_shader_parameter("crust", CRUST * (0.2 + 0.8 * one.hp / one.full) * (0.15 if one.bared else 1.0))


## Les lapins sont au bord. Tout est calme. Pas longtemps.
func _wake() -> void:
	_ambient(AMBIENT)
	_row(4.6)
	_mood("open", "own")
	for one in _cast_:
		one.alive.stare = lair.to_global(Vector3(0, 0.6, -8))
	var close := 2.7 if _cast_.size() == 1 else 4.8
	_cut(_shot(lair, Vector3(0.6, 1.2, 4.6 - close), Vector3(0, 1.2, 4.6)), 42.0)
	_glide(_shot(lair, Vector3(0.2, 1.2, 4.3 - close), Vector3(0, 1.2, 4.6)), 2.0)
	await _wait(1.2)
	_mood("wide", "o")
	_noise("eboulement", -4.0, 1.2)
	tremor = 0.05
	for one in _cast_:
		one.alive.flick(randi() % 2)
	await _wait(0.9)
	await _circle()
	_apart = true
	await _leap()
	_apart = false


func _row(z: float) -> void:
	super(z)
	if _apart:
		for k in _cast_.size():
			_cast_[k].who.position.x = [-2.4, 3.0, -4.6, 5.2][k]


# --- Leurs fins ------------------------------------------------------------------------------

## Il lève la tête pour crier… et bâille. C'est contagieux.
func _end_glace() -> void:
	Music.cut()
	var began := _clock
	lair.splash(Vector3(0, 0, -9), 2.2, _skip)
	_loops = func(t: float):
		var u := t - began
		var yawn := smoothstep(1.5, 2.6, u) * (1.0 - smoothstep(3.6, 4.4, u))
		var sleep := smoothstep(6.6, 9.0, u)
		fish_at = Vector3(0, lerpf(-7.0, 4.4, 1.0 - pow(1.0 - clampf(u / 0.7, 0.0, 1.0), 3.0)) - 8.0 * sleep + 0.12 * sin(u * 1.6), -9)
		fish_way = Vector2(1.0, -0.35 - 0.55 * yawn + 0.9 * sleep)
		fish_long = LONG * (1.0 + 0.10 * yawn)
	_cut(_shot(lair, Vector3(1.4, 1.4, 10.2), Vector3(0.2, 3.6, -9)), 54.0)
	await _wait(1.4)
	_noise("boss_cri", -6.0, 0.55)
	await _wait(2.6)
	# Un lapin, puis l'autre, puis tous.
	_apart = false
	_row(4.6)
	var near := 2.4 if _cast_.size() == 1 else 4.6
	_cut(_shot(lair, Vector3(0.3, 1.2, 4.6 - near), Vector3(0, 1.25, 4.6)), 40.0)
	for one in _cast_:
		one.alive.stare = null
		one.alive.eyes = "shut"
		one.alive.mouth = "big"
		one.alive.tilt = Vector3(0.25, 0, 0)
		Music.foley("souffle", 0.0, randf_range(1.1, 1.5))
		await _wait(0.7)
	await _wait(0.9)
	_mood("half", "own")
	for one in _cast_:
		one.alive.tilt = Vector3.ZERO
	dress("grand_surgele_dodo")
	_cut(_shot(lair, Vector3(-2.6, 3.4, 6.4), Vector3(0.6, 1.6, -9)), 50.0)
	for i in 3:
		var snore := Props.label(lair, "Z", Vector3(2.6 + 0.9 * i, 3.4 + 1.3 * i, -8.6), 1.3 + 0.5 * i, Color.WHITE)
		snore.create_tween().tween_property(snore, "position:y", snore.position.y + 2.0, 2.4)
		snore.outline_modulate = Color("16233f")
		snore.create_tween().set_parallel().tween_property(snore, "modulate:a", 0.0, 0.6).set_delay(1.9)
		snore.create_tween().tween_property(snore, "outline_modulate:a", 0.0, 0.6).set_delay(1.9)
		Music.foley("souffle", -4.0, 0.4)
		await _wait(0.8)
	await _wait(1.4)


## Il bondit, il brille… et il sèche d'un coup.
func _end_ruche() -> void:
	var began := _clock
	lair.splash(Vector3(0, 0, -12), 2.4, _skip)
	_noise("boss_cri", -2.0, 1.2)
	lines(1.0, true, 1.0)
	_loops = func(t: float):
		var k := 1.0 - pow(1.0 - clampf((t - began) / 1.3, 0.0, 1.0), 2.4)
		fish_at = Vector3(0.8, lerpf(-5.0, 4.6, k), lerpf(-13.0, -3.5, k))
		fish_way = Vector2(0.9, lerpf(-1.0, 0.2, k))
	_mood("wide", "o")
	_cut(_shot(lair, Vector3(0.5, 1.3, 10.4), Vector3(0.6, 3.4, -5)), 58.0)
	await _wait(1.4)
	# Ting.
	Music.perfect(3)
	flash(0.8, 0.4)
	paint.set_shader_parameter("skin", 2)
	fish_twist = 0.0
	await _wait(1.3)
	# Une statue, ça tombe tout droit.
	var drop := _clock
	_noise("sifflet_chute", -4.0, 1.4)
	_loops = func(t: float):
		var u := maxf(0.0, t - drop - 0.5)
		fish_at = Vector3(0.8, 4.6 - 9.0 * u * u, -3.5)
		fish_way = Vector2(0.9, 0.2 + 0.25 * u)
	await _wait(1.25)
	_noise("bonk", 3.0, 0.8)
	shake = 0.4
	lair.splash(Vector3(0.8, 0, -4), 1.6, _skip)
	# Elle remonte, et elle flotte, bien droite.
	var bob := _clock
	_loops = func(t: float):
		var u := t - bob
		fish_at = Vector3(0.8, lerpf(-5.0, 0.6, smoothstep(0.3, 1.2, u)) + 0.15 * sin(u * 2.4), -5.5)
		fish_way = Vector2(1.0, 0.03 * sin(u * 1.7))
	_mood("happy", "own")
	await _wait(2.6)
	paint.set_shader_parameter("skin", 0)


## Trop piquant : elle boit le lac. Tout le lac.
func _end_desert() -> void:
	var water: MeshInstance3D = lair.get_node("Eau")
	var began := _clock
	lair.splash(Vector3(0, 0, -9), 2.2, _skip)
	_noise("boss_cri", -2.0, 1.5)
	_loops = func(t: float):
		var u := t - began
		fish_at = Vector3(2.0 * sin(u * 7.0), 4.0 + 0.4 * sin(u * 11.0), -9)
		fish_way = Vector2(signf(cos(u * 7.0)), -0.4)
		paint.set_shader_parameter("heat", 0.6 + 0.2 * sin(u * 20.0))
	_mood("wide", "o")
	_cut(_shot(lair, Vector3(0.5, 2.2, 10.6), Vector3(0.2, 3.0, -9)), 56.0)
	await _wait(1.9)
	var gulp := _clock
	var last := [0]
	_loops = func(t: float):
		var u := clampf((t - gulp) / 3.0, 0.0, 1.0)
		fish_at = Vector3(0, 3.6 + 0.2 * sin(t * 13.0), -9)
		fish_way = Vector2(0.55, 0.9)
		fish_flat = 1.0 + 0.4 * u
		fish_long = LONG * (0.95 + 0.45 * u)
		paint.set_shader_parameter("heat", 0.6 * (1.0 - u))
		water.position.y = Lair.LAVA - 2.6 * u
		if int(u * 9.0) != last[0]:
			last[0] = int(u * 9.0)
			_noise("morsure", -8.0, 0.6 + 0.05 * last[0])
	await _wait(3.3)
	# Pleine à ras bord.
	_mood("wide", "own")
	_loops = Callable()
	fish_way = Vector2(1.0, 0.0)
	fish_at = Vector3(0, 3.0, -9)
	await _wait(0.8)
	_noise("crache", 4.0, 0.45)
	shake = 0.3
	Torch.burst(lair, lair.to_local(fish.to_global(jaws)), 40, 8.0, 0.3, -3.0)
	await _wait(0.7)
	var away := _clock
	_noise("sifflet_chute", -2.0, 0.8)
	_loops = func(t: float):
		# Le rot l'emporte, comme un ballon qui se dégonfle.
		var u := t - away
		fish_at = Vector3(-9.0 * u * cos(u * 3.0), 3.0 + 7.0 * u, -9.0 - 14.0 * u)
		fish_way = Vector2.from_angle(PI + u * 8.0)
		fish_flat = maxf(1.0, 1.4 - 0.4 * u)
		fish_long = LONG * maxf(0.8, 1.4 - 0.5 * u)
	await _wait(1.9)
	fish_flat = 1.0


## Elle nous voit, elle hurle, et elle se referme toute seule.
func _end_mine() -> void:
	Music.cut()
	var began := _clock
	lair.splash(Vector3(0, 0, -7), 1.8, _skip)
	_loops = func(t: float):
		var u := t - began
		fish_at = Vector3(0, lerpf(-6.0, 2.6, 1.0 - pow(1.0 - clampf(u / 0.6, 0.0, 1.0), 3.0)), -6.5)
		fish_way = Vector2(1.0, -0.1)
		fish_twist = 0.05 * sin(u * 45.0) * smoothstep(1.0, 1.4, u)
		fish_long = 8.0
	_cut(_shot(lair, Vector3(1.0, 1.4, 9.8), Vector3(0.6, 2.2, -6)), 50.0)
	await _wait(1.3)
	_noise("boss_cri", -3.0, 2.0)
	await _wait(1.0)
	# Clac. Il ne reste qu'une boîte.
	fish.hide()
	_loops = Callable()
	_noise("bonk", 3.0, 1.5)
	flash(0.5, 0.2)
	shake = 0.3
	var tin := Node3D.new()
	lair.add_child(tin)
	tin.position = Vector3(0, 0.4, -6.0)
	_tin_box(tin)
	var bob := tin.create_tween().set_loops(12)
	bob.tween_property(tin, "rotation:z", 0.05, 0.09)
	bob.tween_property(tin, "rotation:z", -0.05, 0.09)
	_mood("wide", "own")
	await _wait(1.1)
	if not _skip:
		await Dialogue.say(FishDB.get_fish(FishDB.index_of(boss)).name, Textes.lines("mine.boite"), 1.5)
	tin.create_tween().tween_property(tin, "position:y", -4.0, 1.6).set_ease(Tween.EASE_IN)
	_noise("sifflet_chute", -8.0, 0.7)
	await _wait(1.8)
	tin.queue_free()


## La boîte de sardines : bords ronds, étiquette au poisson, clé, et deux yeux dans la fente.
func _tin_box(tin: Node3D) -> void:
	var steel := Color("9aa6b8")
	var gold := Color("e8b43c")
	# [largeur, hauteur, profondeur, au-dessus du sol, couleur]
	for slab: Array in [[4.8, 0.16, 2.8, -0.72, Color("c3cddd")], [4.6, 1.0, 2.6, -0.2, steel], [4.3, 0.26, 2.3, 0.42, Color("1b1622")], [4.8, 0.26, 2.8, 0.68, Color("c3cddd")]]:
		var side: float = slab[2]
		Props.part(tin, "box", Vector3(0, slab[3], 0), Vector3(slab[0] - side * 0.5, slab[1], side), slab[4])
		Props.part(tin, "box", Vector3(0, slab[3], 0), Vector3(slab[0], slab[1], side * 0.5), slab[4])
		for k in 4:
			Props.part(tin, "drum", Vector3((slab[0] - side * 0.5) / 2.0 * (1 if k % 2 else -1), slab[3], side * 0.25 * (1 if k < 2 else -1)), Vector3(side * 0.5, slab[1], side * 0.5), slab[4])
	Props.part(tin, "box", Vector3(0, -0.2, 1.31), Vector3(3.0, 0.8, 0.04), Color("c8443a"))
	Props.part(tin, "ball", Vector3(-0.1, -0.2, 1.34), Vector3(1.3, 0.5, 0.05), Color("fff1d0"))
	Props.part(tin, "box", Vector3(0.68, -0.2, 1.34), Vector3(0.34, 0.34, 0.04), Color("fff1d0")).rotation.z = PI / 4
	Props.part(tin, "ball", Vector3(-0.45, -0.14, 1.37), Vector3(0.1, 0.1, 0.04), Color("1b1622"))
	for x: float in [-0.5, 0.5]:
		Props.part(tin, "ball", Vector3(x, 0.42, 1.15), Vector3(0.42, 0.24, 0.12), Color("fff8e8"))
		Props.part(tin, "ball", Vector3(x + 0.06, 0.42, 1.21), Vector3(0.14, 0.18, 0.06), Color("1b1622"))
	Props.part(tin, "drum", Vector3(1.5, 1.2, 0), Vector3(0.16, 0.9, 0.16), gold)
	for s: float in [-1.0, 1.0]:
		Props.part(tin, "box", Vector3(1.5 + 0.3 * s, 1.9, 0), Vector3(0.14, 0.7, 0.16), gold)
		Props.part(tin, "box", Vector3(1.5, 1.9 + 0.35 * s, 0), Vector3(0.74, 0.14, 0.16), gold)


## Elle s'arrête d'elle-même : le compte est bon. L'or tombe comme une vieille peau.
func _end_centre() -> void:
	Music.cut()
	var began := _clock
	lair.splash(Vector3(0, 0, -8), 2.0, _skip)
	_loops = func(t: float):
		var u := t - began
		fish_at = Vector3(0.6, lerpf(-6.0, 3.6, 1.0 - pow(1.0 - clampf(u / 1.1, 0.0, 1.0), 3.0)) + 0.12 * sin(u * 1.5), -7.5)
		fish_way = Vector2(1.0, -0.1)
	_mood("open", "own")
	_cut(_shot(lair, Vector3(1.0, 1.6, 9.6), Vector3(0.4, 3.0, -7)), 52.0)
	await _wait(1.6)
	var called: String = FishDB.get_fish(FishDB.index_of(boss)).name
	if not _skip:
		await Dialogue.say(called, Textes.lines("centre.compte"), 0.9)
	# Plaque après plaque, puis d'un coup.
	for i in 5:
		_noise("armure", -6.0, 0.9 + 0.1 * i)
		Torch.burst(lair, fish_at + Vector3(randf_range(-3, 3), randf_range(-1.5, 1.5), 0.6), 26, 5.0, 0.26, -10.0)
		await _wait(0.28)
	flash(0.9, 0.5)
	_noise("armure_eclate", -2.0, 1.2)
	Torch.burst(lair, fish_at + Vector3(0, 0, 0.6), 90, 11.0, 0.3, -9.0, 1.4)
	dress("carpe_simple")
	paint.set_shader_parameter("shine", 0.1)
	_mood("wide", "o")
	await _wait(1.5)
	# Elle s'incline.
	var bow := _clock
	_loops = func(t: float):
		var u := t - bow
		var low := smoothstep(0.0, 0.8, u) * (1.0 - smoothstep(1.7, 2.4, u))
		fish_at = Vector3(0.6, 3.6 - 1.0 * low + 0.12 * sin(u * 1.5), -7.5 + 0.8 * low)
		fish_way = Vector2(1.0, -0.1 + 0.75 * low)
	_mood("happy", "own")
	await _wait(2.6)
	if not _skip:
		await Dialogue.say("La carpe", Textes.lines("centre.merci"), 1.1)


## Il ne mord à rien : il connaît tous les appâts. Sauf un, son propre livre.
func _end_terminus() -> void:
	Music.cut()
	var began := _clock
	var home: Array = []
	for k in 2:
		var one := _cast(load("res://assets/models/%s.glb" % ["papa", "maman"][k]), lair)
		one.position = Vector3([-4.4, 5.0][k] if _cast_.size() < 3 else [-6.8, 7.4][k], 0, 4.7)
		_act(one, "reste")
		var gun := one.find_child("Shotgun", true, false) as Node3D
		if gun:
			gun.hide()
		home.append(one)
	lair.splash(Vector3(0, 0, -9), 2.0, _skip)
	_loops = func(t: float):
		var u := t - began
		fish_at = Vector3(1.4 * sin(u * 0.9), lerpf(-6.0, 2.6, 1.0 - pow(1.0 - clampf(u / 0.9, 0.0, 1.0), 3.0)) + 0.1 * sin(u * 2.0), -9.5)
		fish_way = Vector2(1.0, 0.05)
	_mood("open", "own")
	_cut(_shot(lair, Vector3(0.4, 2.2, 11.4), Vector3(0.2, 3.0, -7)), 54.0)
	await _wait(1.6)
	if not _skip:
		await Dialogue.say("Papa", Textes.lines("terminus.appats"))
	# Le Lapinodex, au bout de la ligne de Papa.
	var book := _cast(preload("res://assets/models/lapinodex.glb"), lair)
	book.scale = Vector3.ONE * 2.2
	var cord := Props.part(lair, "box", Vector3.ZERO, Vector3.ONE, Color("fff8ec"))
	var threw := _clock
	var swing := func(t: float):
		var u := clampf((t - threw) / 0.8, 0.0, 1.0)
		var rod: Vector3 = home[0].position + Vector3(0.6, 2.4, -0.8)
		book.position = rod.lerp(Vector3(1.2, 6.4, -6.0), u) + Vector3(0.3 * sin(t * 2.2), 2.0 * sin(u * PI), 0)
		book.rotation = Vector3(0.2 * sin(t * 2.0), t * 1.4, 0.2)
		var hook := book.position + Vector3.UP * 0.5
		cord.transform = Transform3D(Basis.looking_at(hook - rod), (hook + rod) / 2.0).scaled_local(Vector3(0.04, 0.04, hook.distance_to(rod)))
	_loops = func(t: float):
		swing.call(t)
		fish_at = Vector3(0.4, 2.5 + 0.1 * sin(t * 2.0), -9.5)
		fish_way = Vector2(1.0, 0.35)
	_noise("sifflet_chute", -10.0, 1.6)
	await _wait(1.5)
	if not _skip:
		await Dialogue.say(Don.TITLE, Textes.lines("terminus.livre"))
	_mood("wide", "big")
	# Il saute.
	var leap := _clock
	lair.splash(Vector3(0, 0, -8), 2.2, _skip)
	_noise("boss_cri", -4.0, 0.9)
	lines(1.0, true, 0.8)
	_loops = func(t: float):
		var u := clampf((t - leap) / 0.7, 0.0, 1.0)
		swing.call(t)
		fish_at = Vector3(lerpf(-1.0, -0.9, u), lerpf(-4.0, 6.2, 1.0 - pow(1.0 - u, 2.0)), lerpf(-8.5, -6.2, u))
		fish_way = Vector2(1.0, lerpf(1.2, 0.1, u))
	await _wait(0.7)
	_noise("morsure", 2.0, 0.8)
	book.hide()
	shake = 0.4
	flash(0.5, 0.2)
	# Tout le monde tire. Maman chante très fort, pour couvrir le bruit de l'hameçon.
	var pull := _clock
	for i in 5:
		if not _skip:
			Music.cue([523, 659, 784, 880, 1047][i], 1.0)
		_loops = func(t: float):
			var u := t - pull
			fish_at = Vector3(-0.9 + 0.5 * sin(u * 19.0), 5.6 - 0.25 * u, -6.2 + 1.1 * u)
			fish_way = Vector2(1.0, 0.25 + 0.35 * sin(u * 15.0))
			var rod: Vector3 = home[0].position + Vector3(0.6, 2.4, -0.8)
			var hook := lair.to_local(fish.to_global(jaws))
			cord.transform = Transform3D(Basis.looking_at(hook - rod), (hook + rod) / 2.0).scaled_local(Vector3(0.05, 0.05, hook.distance_to(rod)))
		for one: Node3D in home + _cast_.map(func(c): return c.who):
			var heave := one.create_tween()
			heave.tween_property(one, "rotation:x", 0.28, 0.12)
			heave.tween_property(one, "rotation:x", 0.0, 0.2)
		await _wait(0.42)
	cord.hide()
	var away := _clock
	_noise("sifflet_chute", -2.0, 0.8)
	_loops = func(t: float):
		var u := t - away
		fish_at = Vector3(-0.9, 5.0 + 9.0 * u - 6.0 * u * u, -4.0 + 14.0 * u)
		fish_way = Vector2.from_angle(u * 9.0)
	await _wait(0.75)
	flash(1.0, 0.5)
	_noise("bonk", 3.0, 0.6)
	shake = 0.5
	for one: Node3D in home:
		one.queue_free()
	await _wait(0.4)


## Son nom entre au Fishodex, puis la disquette et l'objet.
func _prizes(items: Array) -> void:
	_mood("happy", "big")
	for one in _cast_:
		one.alive.stare = null
	Music.play_cutscene(Music.MAIN_THEME, true)
	var middle := lair.to_global(Vector3(0, 0, 4.6))
	_cut(_shot(lair, Vector3(0, 2.4, -3.2), Vector3(0, 2.3, 4.6)), 46.0)
	var info := FishDB.get_fish(FishDB.index_of(boss))
	await Obtained.present(self, cam, middle, [info.name, Textes.one("boss." + boss)], func(root: Node3D):
		var body := FishSprite.make(boss, 1.0)
		body.material_override.set_shader_parameter("shine", 0.35)
		root.add_child(body), {}, 1.5)
	for item: String in items:
		Game.gain(item)
		await Obtained.present(self, cam, middle, "objet." + item, Tresors.build(item), {}, 1.5)
	if zone == "terminus":
		await Dialogue.say(Don.TITLE, Textes.lines("terminus.bien_joue"))


func _go_home(spot: Vector3) -> void:
	_inside(false)
	for one in _cast_:
		one.who.queue_free()
	_cast_.clear()
	world.cave = _den
	if _den:
		_den.show()
		world.day_night.environment.fog_enabled = false
		DSScreen.bare = not _den.find_children("*", "Echo", true, false).is_empty()
		DSScreen.apply()
	world.player.show()
	world.player.arrive(spot + Vector3.UP * 0.1, spot + Vector3(0, 0, -5))
	world.player.camera.make_current()
	world.player.set_view(Vector3(world.player.PITCH, world.player.pivot.rotation_degrees.y, 0))
	world.hud.show()
	Music.resume_game()
	Net.part()
	Surge.tones = []


func _exit_tree() -> void:
	super()
	Surge.tones = []
