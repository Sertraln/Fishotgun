extends SceneTree
## Le centre à chaque retour, le bus qu'on refuse, les adieux, et la pièce qui réveille la Carpe Dorée.
## godot --headless --path . --script tests/soir_run.gd

var game
var talk
var w


func _initialize() -> void:
	create_timer(100.0, true, false, true).timeout.connect(func(): check(false, "trop long"))
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		printerr("SCRIPT ERROR soir : ", what)
		quit(1)


## « answer » : ce qu'on répond aux questions.
func until(done: Callable, limit: float, what: String, answer := 0) -> void:
	var end := Time.get_ticks_msec() + int(limit * 1000)
	while not done.call():
		if Time.get_ticks_msec() > end:
			check(false, what + ", trop long")
			await create_timer(9.0).timeout
		if talk._choosing:
			talk._choose(answer)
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
	game.profile = "user://soir_run_%d.cfg" % Time.get_ticks_usec()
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
	var Soir_: GDScript = load("res://scripts/contes/soir.gd")
	var eve: Node = w.get_node("Conte_centre")
	var quests: GDScript = load("res://scripts/quests.gd")
	var plaza: Node = w.get_node("Plaza")
	# Un visiteur de plus, un visiteur de moins, et la carpe qui tourne.
	var turns := []
	for n in 6:
		if n:
			game.bosses[eve.PAST[n - 1]] = 2
		game.changed.emit()
		var here: Array = eve.folk.keys().filter(func(one): return eve.folk[one].visible)
		check(here == [[], ["Scarabarre"], ["Un pingouin"], ["Une ouvrière qui dort"], [], []][n], "retour %d : %s" % [n, here])
		turns.append(plaza._carp.rotation.y)
		check((Soir_.word("mamie").size() > 0) == (n > 0) and Soir_.word("mamie").is_empty(), "Mamie ne le dit qu'une fois, retour %d" % n)
	check(turns[5] > turns[4] and turns[1] > turns[0] and plaza._water.visible and plaza._wishes.text == "9 999", "la fontaine attend")
	# Le dernier soir : tout le monde est à l'arrêt, et parle dès qu'on approche.
	game.story["disquette"] = 5
	game.items["piece"] = true
	game.office_open = true
	game.gps = true
	game.changed.emit()
	check(eve.folk.values().filter(func(one): return one.visible).size() == 5, "cinq pour dire au revoir")
	check(w.get_node("Fontaine").is_in_group("interactable") and quests.saga_step() == 10, "la pièce, sans que la quête en parle")
	var stop: Node = w.bus_stops.filter(func(one): return one.id == "boutique")[0]
	w.player.arrive(stop.arrival_point(), stop.global_position)
	await until(func(): return eve.noted("adieu") and not w.travelling, 20.0, "les adieux")
	check(w.player.controls_enabled, "il repart")
	# « Pas ce soir. » Il part tout seul, et la partie continue.
	Engine.time_scale = 4.0
	var bus: Node = load("res://scripts/fishobus.gd").new()
	w.travelling = true
	w.player.set_controls_enabled(false)
	w.add_child(bus)
	bus.set_out(w, w.player)
	bus.from = stop
	await bus._arrive(stop)
	var said := [null]
	(func(): said[0] = await bus._sure()).call()
	await until(func(): return said[0] != null, 20.0, "le refus", 1)
	check(said[0] == false and eve.noted("refus") and not game.ending_seen, "on ne monte pas")
	await bus._leave()
	bus.queue_free()
	w.travelling = false
	w.player.set_controls_enabled(true)
	check(Soir_.lost() and Soir_.word("lionel").size() > 0 and Soir_.word("lionel").is_empty(), "Lionel aide, une fois")
	# Le dix millième vœu.
	w.player.arrive(plaza.global_position + Vector3(3.0, 0.1, 0.6), plaza.global_position)
	eve._act(eve._throw)
	await until(func(): return w.has_node("Antre") and w.get_node("Antre")._halt != null, 40.0, "la Carpe")
	check(eve.noted("voeu") and not plaza._water.visible and plaza._wishes.text == "10 000" and quests.saga_step() == 11, "l'eau s'arrête")
	check(w.get_node("Antre").boss == "carpe_doree", "c'est bien elle")
	Engine.time_scale = 1.0
	for end in ["", ".bak"]:
		DirAccess.remove_absolute(game.profile + end)
	print("SOIR RUN OK")
	quit()
