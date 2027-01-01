extends SceneTree
## Le Croque-Magma : on n'entre qu'au complet, on perd, on gagne, et le volcan se bouche. Puis la même chose à deux jeux
## en ligne, le premier lançant le second.
## godot --headless --path . --script tests/boss_run.gd            (en ligne : ajouter « -- hote »)

const NOTE := "user://boss_run_code.txt"
## Chargés une fois le jeu prêt : ils se servent de Game et de Net.
var FightScript

var game
var net
var party
var talk
var w
var crater
var args := OS.get_cmdline_user_args()
var me := "P2" if "invite" in args else "P1"


func _initialize() -> void:
	create_timer(110.0, true, false, true).timeout.connect(func():
		check(false, "trop long")
		quit(1))
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		printerr("SCRIPT ERROR ", me, " : ", what)
		if me == "P2":
			FileAccess.open(NOTE, FileAccess.WRITE).store_string(what)
		quit(1)


func until(done: Callable, limit: float, what: String) -> void:
	var end := Time.get_ticks_msec() + int(limit * 1000)
	while not done.call():
		assert(Time.get_ticks_msec() < end, "%s : %s, trop long" % [me, what])
		await process_frame


func key(action: String) -> void:
	for down in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = down
		root.push_input(ev)


func fight() -> Node:
	var lair: Node = w.get_node_or_null("Antre")
	return lair.get_children().filter(func(one): return one.get_script() == FightScript).pop_front() if lair and lair.fighting else null


## Répond aux bulles jusqu'à ce que « done » soit vrai.
func read(done: Callable, what: String, answer := 0) -> void:
	await until(func():
		if talk._choosing and net.leading():
			talk._choose(answer)
		elif talk.active and net.leading():
			var tap := InputEventAction.new()
			tap.action = "interact"
			tap.pressed = true
			talk._input(tap)
		return done.call(), 60.0, what)


func home() -> void:
	FightScript = load("res://scripts/boss/fight.gd")
	game = root.get_node("Game")
	net = root.get_node("Net")
	party = root.get_node("Party")
	talk = root.get_node("Dialogue")
	await process_frame
	net.ask_box = false
	game.profile = "user://boss_run_%s_%d.cfg" % [me, Time.get_ticks_usec()]
	game.load_profile()
	game.zones = {"volcan": true, "glace": true, "ruche": true, "desert": true, "mine": true}
	game.tutorial_done = true
	game.shop_gift = true
	game.catches = 3
	game.arms = {"lance": 1}
	game.weapon = "lance"
	game.hero = "pruneau" if me == "P1" else "terrine"
	for id in ["boutique", "est", "ouest", "prairie", "volcan", "pied", "glacier"]:
		game.stops[id] = true
	game.save()
	change_scene_to_file("res://scenes/main_menu.tscn")
	await until(func(): return current_scene and current_scene.ready_to_play and not root.get_node("Transition").busy, 60.0, "l'accueil")


func run() -> void:
	await home()
	if args.is_empty():
		await local()
	else:
		await online()
	for end in ["", ".bak"]:
		DirAccess.remove_absolute(game.profile + end)
	print(me, " BOSS RUN OK")
	quit()


func local() -> void:
	await current_scene.launch(game.slot())
	w = current_scene.world
	crater = w.get_node("Crater")
	# À deux : l'un manque, puis pêche, puis est là.
	party.mock(2)
	await process_frame
	w.players[0].arrive(crater.to_global(Vector3(0, 0.1, 3)), crater.global_position, true)
	w.players[1].arrive(crater.to_global(Vector3(0, 0.1, 3)) + Vector3(0, 0, 30), crater.global_position, true)
	check(crater.missing().contains("P2"), "P2 est loin : %s" % crater.missing())
	crater._enter()
	check(not w.has_node("Antre"), "on n'entre pas sans P2")
	w.players[1].arrive(crater.to_global(Vector3(1, 0.1, 3)), crater.global_position, true)
	w.players[1].fishing = true
	check(crater.missing() != "", "P2 pêche")
	w.players[1].fishing = false
	check(crater.missing() == "", "tout le monde est là : %s" % crater.missing())
	# Le premier est passé à la forge.
	game.flame = game.FLAME_USES
	Engine.time_scale = 4.0
	crater._enter()
	var lair: Node = w.get_node("Antre")
	await until(func(): return lair._halt != null, 10.0, "dans le volcan")
	lair._halt.skip.call()
	await until(func(): return fight() != null, 20.0, "le combat")
	# Une image dure trop longtemps, en accéléré, pour viser juste.
	Engine.time_scale = 1.0
	var f := fight()
	check(f.fighters[0].hot and not f.fighters[1].hot, "une seule arme trempée")
	check(f.fighters.size() == 2 and f.full > FightScript.LIFE and w.players.all(func(one): return one.controls_enabled), "deux lapins, un poisson")
	# Un à terre : il attend dix secondes, puis revient tout seul.
	check(f.most == 2 and FightScript.HEARTS == [3, 2, 1, 1], "deux vies chacun à deux")
	for i in f.most:
		f.fighters[1].safe = 0.0
		f._wound(f.fighters[1])
	check(f.fighters[1].down and not f._over, "P2 à terre")
	var fell: float = f._now
	# Il vise la souris, même sans bouger.
	f.fighters[0].aim = Vector2(60, 330)
	await create_timer(0.8).timeout
	var front: Vector3 = -w.players[0].model.global_basis.z
	var aim: Vector3 = (f._under(f.fighters[0].aim) - w.players[0].global_position) * Vector3(1, 0, 1)
	check(front.x < -0.4 and front.dot(aim.normalized()) > 0.97, "tourné vers la souris : %s, %s" % [front, aim])
	# Et le stick droit de la manette, pour lui seul.
	var before: Vector2 = f.fighters[0].aim
	Input.action_press(party.act(0, "look_right"))
	await create_timer(0.2).timeout
	Input.action_release(party.act(0, "look_right"))
	check(f.fighters[0].aim.x > before.x + 60.0 and f.fighters[1].aim.x == 640.0, "le stick droit vise")
	# Un tir trop tôt ne fait rien ; un tir juste ôte autant avec toutes les armes.
	await until(func(): return f._ring_open() and not f._ring.feint, 15.0, "la première cible")
	f._fire(f.fighters[0], f.target())
	check(f.hp == f.full, "trop tôt")
	f.fighters[0].ring = -1
	await until(func(): return f._now >= f._ring.at, 5.0, "l'instant juste")
	f._fire(f.fighters[0], f.target())
	check(f.hp < f.full and f.full - f.hp <= FightScript.WORTH[0][1] * game.FLAME_BOOST, "touché : %.1f" % (f.full - f.hp))
	f.fighters[0].safe = INF
	await until(func(): return not f.fighters[1].down, 14.0, "P2 revient")
	check(f._now - fell > 9.5 and f.fighters[1].hearts == f.most, "au bout de dix secondes : %.1f" % (f._now - fell))
	f.fighters[1].safe = INF
	# La gueule : trois tirs par lapin, pas un de moins.
	Engine.time_scale = 4.0
	await until(func(): return f._move.get("kind") == "morsure" and f._move.need == 6 and f._now - f._move.t0 > f._move.hit, 30.0, "il mord")
	Engine.time_scale = 1.0
	var life: float = f.hp
	for i in f._move.need - 1:
		f._count_hit(2)
	check(f.hp == life, "cinq tirs ne suffisent pas")
	f._count_hit(2)
	check(is_equal_approx(life - f.hp, f.full * FightScript.GULP[0]), "six, si")
	# Plus de vie : son armure éclate, et il en a une toute neuve.
	Engine.time_scale = 4.0
	f._lose(9999.0)
	check(f._move.kind == "mue" and not f._over, "la mue")
	await until(func(): return f.phase == 1, 6.0, "l'armure éclate")
	check(f.hp == f.full and f.fighters.all(func(one): return one.hearts == f.most), "le deuxième temps")
	await until(func(): return f._waves.size() > 0 and f._falls.size() > 0, 15.0, "vagues et météores ensemble")
	# Tous à terre : on y retourne.
	Engine.time_scale = 4.0
	for one in f.fighters:
		one.hearts = 1
		one.safe = 0.0
		f._wound(one)
	var old: int = f.get_instance_id()
	await read(func(): return fight() != null and fight().get_instance_id() != old, "la revanche")
	f = fight()
	check(f.hp == f.full and f.phase == 0, "une vie toute neuve, son armure aussi")
	check(game.bosses.get("croque_magma") == 1, "déjà vu")
	f._count_hit(0, true)
	check(is_equal_approx(f.full - f.hp, FightScript.WORTH[0][0] * game.FLAME_BOOST), "la trempe : %.1f" % (f.full - f.hp))
	# La plume de phénix relève une fois, pas deux.
	var one: Dictionary = f.fighters[0]
	one.plume = true
	for turn in 2:
		one.hearts = 1
		one.safe = 0.0
		f._wound(one)
		check(one.down == (turn == 1), "la plume, %d" % turn)
	f._lose(9999.0)
	await until(func(): return f.phase == 1, 6.0, "encore la mue")
	f._lose(9999.0)
	await until(func(): return not lair.fighting, 5.0, "il tombe")
	await create_timer(3.0).timeout
	lair._halt.skip.call()
	await read(func(): return not w.has_node("Antre") and not root.get_node("Transition").busy, "la fin")
	after()
	check(game.flame == game.FLAME_USES - 1, "tout le combat ne compte que pour une prise : %d" % game.flame)
	Engine.time_scale = 1.0
	# Tiré de la sauvegarde, le volcan reste bouché.
	game.save()
	game.bosses = {}
	game.load_profile()
	check(int(game.bosses.get("croque_magma", 0)) == 2, "sauvegardé")


func after() -> void:
	var index: int = root.get_node("FishDB").index_of("croque_magma")
	check(game.unlocked[index] and game.bosses.croque_magma == 2, "dans le Fishodex")
	check(crater._rubble != null and not crater.get_node("Door").is_in_group("interactable"), "l'entrée est bouchée")
	check(w.players.all(func(one): return one.controls_enabled and one.visible and one.model.visible) and not w.travelling and w.cave == null and w.player.camera.current, "on reprend la main")
	check(w.get_node("Sun").visible and w.player.global_position.y < 100.0, "dehors, au soleil")


func online() -> void:
	var menu = current_scene
	menu._show_menu(true)
	menu.play.pressed.emit()
	menu.saves._pick(0)
	menu.saves._sheet.get_node("EnLigne").pressed.emit()
	if me == "P1":
		menu.saves._sheet.get_node("Creer").pressed.emit()
		await until(func(): return net.on(), 5.0, "la partie s'ouvre")
		var note := FileAccess.open(NOTE, FileAccess.WRITE)
		note.store_string(net.code)
		note.close()
		OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "tests/boss_run.gd", "--", "invite"])
	else:
		menu.saves._typed.text = FileAccess.get_file_as_string(NOTE)
		menu.saves._join()
	await until(func(): return net.team.size() == 2, 60.0, "la salle d'attente")
	if me == "P1":
		await create_timer(0.5).timeout
		menu.saves._sheet.get_node("Lancer").pressed.emit()
	# P2 reconstruit le village de P1 : son accueil n'est plus le même.
	await until(func(): return current_scene and current_scene.get("active") and not root.get_node("Transition").busy, 45.0, "la partie commence")
	w = current_scene.world
	crater = w.get_node("Crater")
	await until(func(): return not w.travelling and w.pals.all.size() == 1 and w.pals.all[0].visible, 15.0, "chacun voit l'autre")
	if me == "P1":
		w.player.arrive(crater.to_global(Vector3(0, 0.1, 3)), crater.global_position)
		await create_timer(0.5).timeout
		check(crater.missing().contains("P2"), "P2 n'est pas là : %s" % crater.missing())
		crater._enter()
		check(not w.has_node("Antre"), "on n'entre pas sans P2")
		net.tell({"ready": true})
		await until(func(): return crater.missing() == "", 15.0, "P2 arrive")
		crater._enter()
	else:
		await until(func(): return net.team[0].ready, 15.0, "P1 devant la porte")
		w.player.arrive(crater.to_global(Vector3(1, 0.1, 3)), crater.global_position)
	await until(func(): return w.has_node("Antre") and w.get_node("Antre")._halt != null, 15.0, "les deux dans le volcan")
	var lair: Node = w.get_node("Antre")
	check(lair._cast_.size() == 2 and net.watchers().size() == 2 and net.leading() == (me == "P1"), "deux lapins dans le film")
	await create_timer(1.0).timeout
	if me == "P1":
		net.cut_short()
	await until(func(): return fight() != null, 20.0, "le combat")
	var f := fight()
	check(f.fighters.size() == 2 and f.fighters.filter(func(one): return one.mine).size() == 1, "chacun son lapin")
	await until(func(): return not f._move.is_empty(), 12.0, "la première attaque")
	check(f._move.kind == "bond", "la même attaque")
	await until(func(): return w.pals.all[0].visible, 5.0, "on voit l'autre se battre")
	var mate: Dictionary = f.fighters.filter(func(one): return not one.mine)[0]
	var mine: Dictionary = f.fighters.filter(func(one): return one.mine)[0]
	if me == "P2":
		# Son tir compte dans la vie que tient P1, et sa chute se voit là-bas.
		await until(func(): return f._ring_open() and not f._ring.feint and f._now >= f._ring.at, 12.0, "la cible")
		f._fire(mine, f.target())
		await until(func(): return f.hp < f.full, 5.0, "la vie baisse chez P2")
		for i in 3:
			mine.safe = 0.0
			f._wound(mine)
	else:
		await until(func(): return f.hp < f.full, 20.0, "le tir de P2")
		await until(func(): return mate.down, 5.0, "P2 à terre")
		mine.safe = INF
	await until(func(): return not (mate.down if me == "P1" else mine.down), 14.0, "P2 revient")
	mine.safe = INF
	if me == "P1":
		await create_timer(0.5).timeout
		f._lose(9999.0)
	await until(func(): return f.phase == 1 and f.hp == f.full, 12.0, "son armure éclate chez les deux")
	if me == "P1":
		await create_timer(0.5).timeout
		f._lose(9999.0)
	await until(func(): return not lair.fighting, 10.0, "il tombe chez les deux")
	await create_timer(2.5).timeout
	if me == "P1":
		net.cut_short()
	await read(func(): return not w.has_node("Antre") and not root.get_node("Transition").busy, "la fin")
	after()
	check(net.scene == "", "la scène est finie")
	if me == "P2":
		net.leave()
		FileAccess.open(NOTE, FileAccess.WRITE).store_string("P2 OK")
	else:
		await until(func(): return FileAccess.get_file_as_string(NOTE) == "P2 OK", 20.0, "P2 au bout : " + FileAccess.get_file_as_string(NOTE))
		DirAccess.remove_absolute(NOTE)
