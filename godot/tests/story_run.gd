extends SceneTree
## godot --headless --script res://tests/story_run.gd
## L'histoire du Don : Lionel, le cordon, le Bureau, le GPS, le Terminus, et la mise à la porte.
var game
var talk
var quests
var w

func _initialize() -> void:
	run.call_deferred()


func until(done: Callable, limit: float, what: String) -> void:
	var end := Time.get_ticks_msec() + int(limit * 1000.0)
	while not done.call():
		assert(Time.get_ticks_msec() < end, "trop long : " + what)
		await process_frame


func key(action: String) -> void:
	for down in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = down
		root.push_input(ev)


## Passe les répliques et donne ces réponses aux questions, jusqu'à ce que done soit vrai.
func chat(answers: Array, done: Callable, what: String) -> void:
	var end := Time.get_ticks_msec() + 30000
	while not done.call():
		assert(Time.get_ticks_msec() < end, "trop long : " + what)
		if talk._choosing:
			assert(not answers.is_empty(), "question en trop : " + what)
			talk._choice_buttons[answers.pop_front()].pressed.emit()
		elif talk.active:
			key("interact")
		await process_frame
	assert(answers.is_empty(), "réponses non demandées : " + what)


## Amène le lapin en un point de la salle, et attend que la ligne d'aide le voie.
func stand(room: Node3D, p: Vector3) -> void:
	w.player.arrive(room.global_position + p + Vector3.UP * 0.2, room.global_position)
	for i in 8:
		await physics_frame


func run() -> void:
	game = root.get_node("Game")
	talk = root.get_node("Dialogue")
	# Chargé ici : le journal a besoin des autoloads, absents quand ce script est compilé.
	quests = load("res://scripts/quests.gd")
	game.profile = "user://test_story_%d.cfg" % Time.get_ticks_usec()
	game.load_profile()
	game.motion = false
	change_scene_to_file("res://scenes/main_menu.tscn")
	await until(func(): return current_scene and current_scene.get("ready_to_play") and not root.get_node("Transition").busy, 40.0, "menu")
	await current_scene.launch(game.slot())
	w = current_scene.world
	Engine.time_scale = 4.0
	await opening()
	await home()
	await first_steps()
	await bouncer()
	await office()
	await kicked_out()
	await terminus()
	await commands()
	for left in ["", ".bak"]:
		DirAccess.remove_absolute(game.profile + left)
	print("STORY RUN OK")
	quit()


## La console : remplir et vider le Fishodex, se téléporter, entrer au Bureau, voler.
func commands() -> void:
	w = current_scene.world
	var console = w.get_node("CheatConsole")
	console._run("fishodex 5")
	assert(game.unlocked.count(true) == 5 and game.totals.size() >= 5)
	console._run("fishodex 0")
	assert(not game.unlocked.has(true))
	console._run("all")
	assert(game.dex_complete() and game.office_open and game.gps and game.cave_open and game.bag_slots == 9 and game.stops.size() == w.BUS_STOPS.size())
	console._run("tp terrier")
	assert(w.player.global_position.distance_to(w.burrow.doorstep()) < 1.0)
	console._run("enter bureau")
	await until(func(): return w.interior and w.interior.get("office") and not root.get_node("Transition").busy, 10.0, "le Bureau par la console")
	console._run("tp 30 -8")
	await until(func(): return not w.interior and Vector2(w.player.global_position.x - 30.0, w.player.global_position.z + 8.0).length() < 1.0, 10.0, "sortir par la console")
	console._run("fly")
	var before: float = w.player.global_position.y
	Input.action_press("photo_up")
	await until(func(): return w.player.global_position.y > before + 4.0, 5.0, "le vol")
	Input.action_release("photo_up")
	console._run("fly")
	assert(not w.player.flying)


## La cinématique du début : elle attend le joueur, se met en pause sans rien effacer, et rend la main au terrier.
func opening() -> void:
	var den = w.interior
	var hour: float = game.time_of_day
	assert(den and den.name == "Den" and w.has_node("Intro") and not w.player.controls_enabled)
	await until(func(): return talk.active, 20.0, "le titre")
	# On choisit son lapin au-dessus du panier : à la flèche, puis en confirmant.
	var screen := func() -> Node: return w.get_node("Intro").ui.find_children("*", "HeroPick", true, false).pop_back()
	await chat([], func(): return screen.call() != null, "le choix du lapin")
	await create_timer(0.3).timeout
	key("ui_right")
	await process_frame
	assert(screen.call()._picks == [1] and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	# P2 rejoint. Il peut se mettre sur le même lapin le temps de choisir, mais on ne part qu'à deux lapins, et tous prêts.
	var join := func(button: int) -> void:
		var ev := InputEventJoypadButton.new()
		ev.device = 11
		ev.button_index = button
		ev.pressed = true
		screen.call()._input(ev)
	join.call(JOY_BUTTON_X)
	assert(screen.call()._picks.size() == 2 and screen.call()._pads[1] == 11)
	screen.call()._take(1, 1)
	assert(screen.call()._picks == [1, 1])
	join.call(JOY_BUTTON_A)
	screen.call()._go.pressed.emit()
	assert(not screen.call()._chosen)
	screen.call()._take(1, 2)
	await process_frame
	screen.call()._go.pressed.emit()
	assert(not screen.call()._chosen)
	join.call(JOY_BUTTON_A)
	assert(screen.call()._missing() == "")
	# Il se ravise, puis s'en va.
	join.call(JOY_BUTTON_B)
	join.call(JOY_BUTTON_B)
	assert(screen.call()._picks == [1] and screen.call()._pads.size() == 1)
	screen.call()._go.pressed.emit()
	await chat([], func(): return w.get_node("Intro")._frame.visible, "l'album")
	assert(game.hero == "civet")
	# Chaque geste est noté, celui de P2 aussi, jusqu'au choix final.
	assert(game.pick_log[-1][1] == [1] and game.pick_log.any(func(one): return one[1] == [1, 2]) and game.pick_log[-1][0] - game.pick_log[0][0] <= 12.0)
	await until(func(): return talk.active, 10.0, "la première photo")
	var intro = w.get_node("Intro")
	key("pause")
	assert(paused and not intro.black.visible)
	var said: int = talk._text.visible_characters
	var frozen: float = intro._clock
	await create_timer(0.5).timeout
	key("interact")
	assert(intro._clock == frozen and talk._text.visible_characters == said and talk.active)
	key("pause")
	assert(not paused and talk.active)
	await chat([], func(): return not w.has_node("Intro"), "la fin du début")
	assert(w.interior == den and not den.busy and den.book.visible and den.mamie.visible and w.player.visible and w.player.controls_enabled)
	assert(root.get_camera_3d() == den.eye and w.player._hero == "civet" and absf(game.time_of_day - hour) < 0.3 and w.burrow.get_node("Battant").rotation.y == 0.0)


## Le terrier : la partie y commence, on monte vraiment l'escalier, chaque objet se regarde.
func home() -> void:
	var den = w.interior
	assert(den and den.name == "Den")
	# La caméra de la pièce ne bouge pas : la souris ne doit pas dévier la marche.
	await stand(den, Vector3(0, 0, 3.6))
	w.player.set_view(Vector3(-29, 70, 0))
	var foot: Vector3 = w.player.global_position
	Input.action_press("move_right")
	await until(func(): return w.player.global_position.x > foot.x + 1.0, 5.0, "marcher à droite")
	Input.action_release("move_right")
	assert(absf(w.player.global_position.z - foot.z) < 0.3)
	await stand(den, Vector3(7.55, 0, 4.3))
	w.player.model.show()
	Input.action_press("move_forward")
	await until(func(): return den.to_local(w.player.global_position).z < den.EDGE - 0.8, 8.0, "l'escalier")
	Input.action_release("move_forward")
	assert(den.to_local(w.player.global_position).y > den.LOFT - 0.2)
	# Derrière la cheminée, c'est la remise : on n'y entre pas.
	await stand(den, Vector3(den.HEARTH.x + 2.4, den.LOFT, -3.4))
	w.player.set_view(Vector3(-29, 0, 0))
	for way in ["move_left", "move_forward", "move_right", "move_back"]:
		Input.action_press(way)
		await create_timer(0.7).timeout
		Input.action_release(way)
		assert(den.to_local(w.player.global_position).x > den.HEARTH.x + 1.3, way)
	# La souris dit ce qu'elle montre, et rien quand elle ne montre rien.
	await stand(den, Vector3(0, 0, 3.6))
	for one: Array in [["Le lit de Pruneau", true], ["", false]]:
		var spot := Vector2(3, 3)
		for thing in den.things:
			if thing[1] == one[0]:
				spot = den.eye.unproject_position(den.to_global(thing[0].get_center()))
		var move := InputEventMouseMotion.new()
		move.position = root.get_screen_transform() * spot
		move.global_position = move.position
		Input.parse_input_event(move)
		await create_timer(0.2).timeout
		assert(den._tip.visible == one[1] and den._tip.text == one[0], den._tip.text)
	for one in den.spots:
		if one.prompt == "Sortir":
			continue
		one.act.call()
		if one.prompt == "Ouvrir":
			# Le Fishodex : le même carnet qu'avec sa touche, puis on est rendu à la pièce.
			assert(paused and w.hud.book.page == "dex")
			w.hud.book._close()
			await process_frame
		else:
			assert(den.busy, one.prompt)
		await chat([0, 1, 3] if one.prompt == "Parler à Mamie" else [], func(): return not den.busy, one.prompt)
		assert(w.player.controls_enabled and not paused and not w.hud.visible, one.prompt)
	# Elle raconte l'enfance à la demande ; on peut passer la scène.
	den._talk()
	await chat([2], func(): return w.has_node("Intro") and talk.active, "l'enfance")
	w.get_node("Intro").skip()
	await process_frame
	assert(not w.has_node("Intro") and not talk.active and not den.busy and w.player.controls_enabled)
	await rests(den)
	await stand(den, Vector3(0, 0, 4.6))
	assert(den._near.prompt == "Sortir")
	key("interact")
	await until(func(): return not w.interior and w.player.controls_enabled, 6.0, "la sortie du terrier")
	await w.burrow.enter()
	assert(w.interior and not w.hud.visible)
	await w.leave_room()


## Échap dans une pièce : la pause, son écran, et on est toujours dedans quand elle se referme.
func rests(room: Node3D) -> void:
	key("pause")
	assert(paused and w.hud.visible and w.village_pause.visible)
	key("pause")
	await process_frame
	assert(not paused and not w.hud.visible and w.interior and is_instance_valid(room) and w.player.controls_enabled)


## Les premiers pas : pas de pêche sans lance, le marchand l'offre, le bus indique l'étang, la première prise finit le guidage.
func first_steps() -> void:
	var step := func(): return quests.first_steps()
	assert(game.arms.is_empty() and game.weapon == "" and step.call() == quests.Step.GIFT and quests.active().size() == 1)
	assert(w.hud.compass.lead and w.hud.compass.pin == w.get_node("ShopkeeperTalk"))
	w.start_fishing(5)
	assert(not w.fishing)
	# Rien d'autre à faire que d'aller voir le marchand, et s'égarer ramène sur le chemin.
	assert(not w.get_node("BusStops").visible and not w._open(w.bus_stops[0]) and not w._open(w.fishing_spot) and w._open(w.get_node("ShopkeeperTalk")))
	w.player.arrive(Vector3(30, w.ground_height(30, -8, 80.0) + 0.1, -8), w.SHOP_POS)
	await until(func(): return w.travelling, 3.0, "il s'égare")
	await until(func(): return not w.travelling and not root.get_node("Transition").busy, 12.0, "le retour sur le chemin")
	assert(quests.way_back(w.player.global_position) == Vector2.ZERO and w.player.controls_enabled and w.player.led == Vector3.ZERO)
	# Relue depuis le fichier, une partie sans lance reste sans lance.
	game.save()
	game.load_profile()
	assert(game.arms.is_empty() and not game.tutorial_done)
	w.hud.talk()
	var limit := Time.get_ticks_msec() + 30000
	while w.hud._chatting:
		assert(Time.get_ticks_msec() < limit, "trop long : le marchand")
		if talk._choosing:
			talk._choice_buttons[0].pressed.emit()
		elif talk.active or w.has_node("Obtained"):
			key("interact")
		await process_frame
	assert(game.arms == {"lance": 1} and game.weapon == "lance" and game.tutorial_done and w.player.controls_enabled and not paused)
	assert(step.call() == quests.Step.STOP and w.hud.compass.pin.id == "boutique")
	var stop = w.hud.compass.pin
	w.player.arrive(stop.global_position + Vector3(0, 0.5, 3.0), stop.global_position)
	await until(func(): return w.travelling, 8.0, "le bus arrive")
	await chat([], func(): return not w.travelling, "le bus")
	assert(game.stops.has("boutique") and step.call() == quests.Step.FISH and w.hud.compass.pin.lake == 5)
	assert(w.get_node("BusStops").visible)
	# La toute première pêche s'ouvre sur la leçon ; la dernière page rend la main, et elle ne revient pas.
	w.start_fishing(5)
	var hunt: Node = w.get_children().filter(func(c): return c.get("tries") != null)[0]
	var lesson := func() -> Node: return hunt.get_children().filter(func(c): return "page" in c).pop_back()
	await until(func(): return lesson.call() != null, 5.0, "la leçon")
	assert(paused and hunt.step == hunt.Step.INTRO)
	for i in lesson.call().PAGES.size():
		lesson.call()._turn(i + 1)
	await until(func(): return hunt.step == hunt.Step.AIM, 5.0, "la ligne prête")
	assert(not paused and game.fishing_taught and lesson.call() == null)
	hunt.stop()
	await until(func(): return not w.fishing, 5.0, "la fin de la pêche")
	game.catches = 1
	game.changed.emit()
	await process_frame
	assert(step.call() == quests.Step.NONE and quests.active().is_empty() and not w.hud.compass.lead)


## Fishodex incomplet : trois questions, et le cordon reste en place. Complet : il s'ouvre.
func bouncer() -> void:
	assert(not game.office_open and not game.gps and quests.log_book().size() == 1)
	assert(quests.saga_step() == 3)
	await w._enter_casino()
	var hall = w.interior
	await stand(hall, Vector3(hall.DOOR.x, 0, -2.4))
	assert(hall.near == hall.BOUNCER and w.interior.hint.visible)
	key("interact")
	await chat([0, 1, 2, 3], func(): return not hall.lionel.talking, "les trois questions")
	assert(not game.office_open and hall._barrier and w.player.controls_enabled)
	# Il recroise les bras en douceur : chaque patte finit de l'autre côté.
	await until(func(): return hall.lionel._arms.D.now.wrist.x < 0.0 and hall.lionel._arms.G.now.wrist.x > 0.0, 4.0, "les bras croisés")
	# Le cordon arrête vraiment le lapin.
	w.player.move_and_collide(Vector3(0, 0, -4))
	assert(hall.to_local(w.player.global_position).z > hall.ROPE_Z)
	await rests(hall)
	await stand(hall, Vector3(hall.PAINTING.x, 0, -3.4))
	assert(hall.near == hall.PICTURE)
	# Il ne passe pas sous le tableau, donc jamais derrière le cadre.
	w.player.move_and_collide(Vector3(0, 0, -4))
	assert(hall.to_local(w.player.global_position).z > -4.6)
	key("interact")
	await until(func(): return talk.active, 4.0, "tableau")
	await chat([], func(): return not hall.busy, "tableau")
	assert(root.get_camera_3d() == hall.eye and w.player.visible)
	game._ensure_dex()
	game.unlocked.fill(true)
	game.changed.emit()
	assert(quests.active().size() == 1)
	await stand(hall, Vector3(hall.DOOR.x, 0, -2.4))
	key("interact")
	await chat([2], func(): return game.office_open and not hall.lionel.talking, "le cordon")
	assert(root.get_camera_3d() == hall.eye and not hall.busy)


## La fouille donne le GPS, une seule fois, et on ressort par où l'on est entré.
func office() -> void:
	var hall = w.interior
	await stand(hall, Vector3(hall.DOOR.x, 0, -4.2))
	assert(hall.near == hall.OFFICE)
	key("interact")
	await until(func(): return hall.office and not root.get_node("Transition").busy and w.player.controls_enabled, 6.0, "le Bureau")
	var room = hall.office
	for one in room.spots:
		if one.prompt in ["Fouiller le tiroir", "Retourner au casino"]:
			continue
		one.act.call()
		assert(room.busy, one.prompt)
		await chat([], func(): return not room.busy, one.prompt)
	await rests(room)
	await stand(room, Vector3(0, 0, 0.3))
	assert(room._near.prompt == "Fouiller le tiroir")
	key("interact")
	await chat([], func(): return not room.busy, "la fouille")
	assert(game.gps and w.player.controls_enabled and not w.travelling)
	await stand(room, Vector3(0, 0, 3.6))
	key("interact")
	await until(func(): return hall.office == null and not hall.busy and w.player.controls_enabled, 6.0, "la sortie du Bureau")
	assert(root.get_camera_3d() == hall.eye)


## Sans une écaille : Lionel sort le lapin, le lance, rentre, et tout redevient jouable.
func kicked_out() -> void:
	await w.leave_room()
	game.scales = 0
	w._enter_casino()
	await until(func(): return w.casino.has_node("Lionel"), 8.0, "l'éjection")
	await until(func(): return talk.active, 6.0, "ses excuses")
	assert(talk._lines[0] == "Désolé mec, le boulot m'y oblige.")
	await chat([], func(): return not talk.active, "ses excuses")
	await until(func(): return w.player.controls_enabled and not w.casino.has_node("Lionel"), 12.0, "le retour au calme")
	assert(not w.interior and not w.travelling and w.player.is_physics_processing() and w.player.visible)
	assert(w.player.global_position.distance_to(w.casino.global_position) < 16.0)


## Le GPS ajoute une ligne au FishoBus, et cette ligne mène à la scène de fin.
func terminus() -> void:
	assert(not game.ending_seen)
	# Un seul arrêt connu : le Terminus reste possible.
	game.stops["boutique"] = true
	var stop = w.bus_stops[0]
	w.player.arrive(stop.global_position + Vector3(1.5, 0.3, 1.5), stop.global_position)
	var spot: Vector3 = w.player.global_position
	var hour: float = game.time_of_day
	w._take_bus(stop)
	await until(func(): return talk.active, 12.0, "le bus")
	var bus = w.get_children().filter(func(c): return "to_terminus" in c)[0]
	var row := func() -> Button:
		for b: Button in bus.find_children("*", "Button", true, false):
			if "Terminus" in b.text:
				return b
		return null
	await chat([], func(): return row.call() != null, "la page du bus")
	row.call().pressed.emit()
	await chat([], func(): return game.ending_seen, "le départ")
	assert(quests.log_book()[-1].state == quests.State.DONE and quests.saga_step() == quests.SAGA.size())
	# La scène va jusqu'au bout : l'arbre, la route de nuit, l'autre terrier, les crédits, puis le choix du joueur.
	var ending := func() -> Node:
		for one in w.get_children():
			if "crash_tree" in one:
				return one
		return null
	await until(func(): return ending.call() != null, 5.0, "la scène de fin")
	var scene: Node = ending.call()
	var id := scene.get_instance_id()
	Engine.time_scale = 8.0
	# Au Terminus, le choix du début se rejoue tout seul, et finit sur les lapins qu'on joue.
	var redo := func() -> Node: return scene.ui.find_children("*", "HeroPick", true, false).pop_back()
	await chat([], func(): return redo.call() != null, "la carte du Terminus")
	var again_screen: Node = redo.call()
	var seen := []
	while is_instance_valid(again_screen) and not again_screen.is_queued_for_deletion():
		seen.append(again_screen._picks.duplicate())
		key("ui_right")
		await process_frame
	assert(seen[-1] == root.get_node("Party").cast() and seen.count(seen[-1]) < seen.size())
	await chat([], func(): return talk.active, "le client")
	assert(talk._text.text == load("res://scripts/kin.gd").LIST[root.get_node("Party").cast()[0]].word)
	await chat([], func(): return scene.epilogue and scene.epilogue.has_node("Route/Voiture/GPS"), "le GPS du Don")
	var gps: Node = scene.epilogue.get_node("Route/Voiture/GPS")
	await chat([], func(): return gps.trip == 1.0, "la route tracée")
	assert(gps.back == 1.0 and gps.struck == 2.0)
	# Rien ne passe tout seul : la radio attend, et la voiture roule sans jamais atteindre la neige.
	var road: Node3D = scene.epilogue.get_node("Route")
	await chat([], func(): return road.eye != null, "la voiture")
	await until(func(): return talk.active, 5.0, "la radio")
	await create_timer(100.0).timeout
	assert(talk.active and road.waiting and road.car.position.x <= road.LAST_GREEN + 1.0)
	assert(scene._clear_line(scene.crash_tree), "un sapin en travers du bus")
	# Entrée passe les bulles, comme Espace et le clic.
	var heard: String = talk._text.text
	for i in 2:
		var enter := InputEventKey.new()
		enter.keycode = KEY_ENTER
		enter.pressed = true
		root.push_input(enter)
	assert(talk._text.text != heard)
	await chat([], func(): return scene.logo.visible, "le logo")
	# La route a disparu, la malle s'est refermée, et c'est une inconnue qui a le livre.
	assert(not scene.epilogue.has_node("Route"))
	assert(scene.epilogue.get_node("Garenne/Voiture").find_child("Couvercle", true, false).rotation.x == 0.0)
	assert("cannelle" in scene.epilogue.get_node("Garenne/Voisin").scene_file_path)
	assert(scene.get_children().any(func(c): return c.has_method("drop_the_gift")))
	# Le voisin est sorti par sa porte à lui, ouverte vers la rue.
	assert(scene.epilogue.get_node("Garenne/Battant").rotation.y < -1.5)
	assert(not scene.black.visible)
	# Les crédits n'apparaissent jamais en haut de l'écran avant de défiler.
	var clip: Control = scene.roll.get_parent()
	await until(func(): return clip.visible, 5.0, "les crédits")
	assert(scene.roll.position.y >= clip.size.y - 40.0)
	# Échap fige le générique, sans écran noir ; un bouton passe à la fin.
	key("pause")
	assert(paused and not scene.black.visible)
	for b: Button in scene.find_children("*", "Button", true, false):
		if b.text == "Passer la scène":
			b.pressed.emit()
	assert(not paused)
	Engine.time_scale = 1.0
	var stay := func() -> Button:
		for b: Button in scene.ui.find_children("*", "Button", true, false):
			if b.text == "Continuer à jouer":
				return b
		return null
	await until(func(): return stay.call() != null, 3.0, "le choix")
	stay.call().pressed.emit()
	await until(func(): return not is_instance_id_valid(id) and current_scene and current_scene.get("active"), 30.0, "le retour au village")
	await until(func(): return not root.get_node("Transition").busy, 5.0, "l'iris")
	var again = current_scene.world
	assert(again != w and again.player.controls_enabled and not again.travelling and again.player.visible and game.gps)
	assert(again.player.global_position.distance_to(spot) < 3.0 and absf(game.time_of_day - hour) < 0.5)
