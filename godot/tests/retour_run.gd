extends SceneTree
## La bonne fin : suivre la carpe, la plonge, le Don, rentrer à la maison, puis le matin du Fishodex complet.
## godot --headless --path . --script tests/retour_run.gd

var game
var talk
var w


func _initialize() -> void:
	create_timer(150.0, true, false, true).timeout.connect(func(): check(false, "trop long"))
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		printerr("SCRIPT ERROR retour : ", what)
		quit(1)


func until(done: Callable, limit: float, what: String) -> void:
	var end := Time.get_ticks_msec() + int(limit * 1000)
	while not done.call():
		if Time.get_ticks_msec() > end:
			check(false, what + ", trop long")
			await create_timer(9.0).timeout
		if talk._choosing:
			talk._choose(0)
		elif talk.active:
			var tap := InputEventAction.new()
			tap.action = "interact"
			tap.pressed = true
			talk._input(tap)
		await process_frame


func run() -> void:
	game = root.get_node("Game")
	talk = root.get_node("Dialogue")
	await process_frame
	root.get_node("Net").ask_box = false
	game.profile = "user://retour_run_%d.cfg" % Time.get_ticks_usec()
	game.load_profile()
	game.tutorial_done = true
	game.shop_gift = true
	game.catches = 3
	game.arms = {"lance": 1}
	game.weapon = "lance"
	game.stops = {"boutique": true, "terrier": true}
	game.save()
	change_scene_to_file("res://scenes/main_menu.tscn")
	await until(func(): return current_scene and current_scene.ready_to_play and not root.get_node("Transition").busy, 60.0, "l'accueil")
	await current_scene.launch(game.slot())
	w = current_scene.world
	var tale: Node = w.get_node("Conte_terminus")
	var quests: GDScript = load("res://scripts/quests.gd")
	var plaza: Node3D = w.get_node("Plaza")
	tale.refresh()
	check(not tale._sets[0][1].call(), "rien avant le disque violet")
	check(not tale.folk.Papa.visible, "Papa n'est pas là")
	for one: String in load("res://scripts/conte.gd").PAST + ["carpe_doree"]:
		game.bosses[one] = 2
	game.story["centre.voeu"] = 1
	game.story["disquette"] = 6
	game.items["disquette_6"] = true
	game.gps = true
	game.changed.emit()
	await process_frame
	check(tale._sets[0][1].call() and quests.saga_step() == quests.SAGA.size(), "la carpe attend")
	var before: String = quests.saga_hint()
	w.player.arrive(plaza.global_position + Vector3(3.0, 0.1, 0.6), plaza.global_position)
	Engine.time_scale = 4.0
	tale._act(tale._go)
	# Échap fige le film, et le reprend.
	await until(func(): return is_instance_valid(tale._film) and tale._film._swim.size() > 0 and not root.get_node("Transition").busy, 20.0, "sous l'eau")
	var halt: Node = tale._film.get_node("CutscenePause")
	halt._open()
	check(paused, "le film s'arrête")
	halt.resume()
	check(not paused, "le film reprend")
	await until(func(): return w.has_node("Antre") and w.get_node("Antre")._halt != null, 60.0, "le Don")
	check(tale.noted("plonge") and w.get_node("Antre").boss == "don_brochet", "c'est bien lui")
	check(not tale.noted("maison"), "pas encore rentrés")
	# On le bat, comme les autres (duels_run.gd joue le combat).
	var lair: Node = w.get_node("Antre")
	await until(func(): return lair.fighting, 60.0, "le combat")
	var fight: Node = lair.get_children().filter(func(one): return one.has_method("_plan_own"))[0]
	fight._gap = 0.5
	fight._lose(9999.0)
	await until(func(): return fight.phase == 1, 20.0, "la mue")
	fight._lose(9999.0)
	await until(func(): return tale.noted("maison"), 90.0, "la maison")
	await until(func(): return not w.travelling and w.player.controls_enabled, 20.0, "les commandes")
	check(game.bosses["don_brochet"] == 2 and not tale._sets[0][1].call(), "la porte du bas est fermée")
	check(w.player.visible, "on se revoit")
	check(tale.folk.Papa.visible and tale.folk.Maman.visible, "ils sont là")
	check(quests.saga_hint() != before and load("res://scripts/mamie.gd").hello() == load("res://scripts/textes.gd").one("mamie.sept_assiettes"), "tout le monde le sait")
	# Le matin du Fishodex complet.
	check(not tale._sets[3][1].call(), "pas encore complet")
	for i in game.unlocked.size():
		game.unlocked[i] = true
	check(tale._sets[3][1].call(), "complet")
	game.time_of_day = 15.0
	tale._act(tale._morning)
	await until(func(): return tale.noted("matin"), 60.0, "le matin")
	await until(func(): return not w.travelling and w.player.controls_enabled, 20.0, "la fin du matin")
	check(absf(game.time_of_day - 15.0) < 0.5, "l'heure d'avant")
	Engine.time_scale = 1.0
	for end in ["", ".bak"]:
		DirAccess.remove_absolute(game.profile + end)
	print("RETOUR RUN OK")
	quit()
