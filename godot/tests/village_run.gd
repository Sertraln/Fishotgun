extends "res://tests/story_run.gd"
## godot --headless --path . --script res://tests/village_run.gd
## Tout le début, au centre : la lance, la première prise, la leçon de la boutique, la moule de Papy, la porte et la
## fouille chez Gibelotte, le prix du casino, le billet, les trois discrets, la disquette et la clé montrée au
## marchand. « -- debut », « -- porte », « -- casino » : cette partie seulement. Avec une fenêtre au lieu de --headless : une photo par moment fort, dans user://village/.

var V

var _shots := 0
var _part := ""


## Une photo, quand il y a un écran.
func view(title: String, wait := 0.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Engine.time_scale = 1.0
	await create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("user://village")
	_shots += 1
	root.get_texture().get_image().save_png("user://village/%s%02d_%s.png" % [_part, _shots, title])
	Engine.time_scale = 4.0


## Le marchand raconte ; la dernière bulle rend la main, ou ouvre la boutique.
func keeper(done: Callable, what: String, answer := 1) -> void:
	w.player.arrive(w.get_node("ShopkeeperTalk").global_position + Vector3(0, 0.2, 0), w.SHOP_POS)
	w.hud.talk()
	await listen(done, what, answer)


## Comme chat(), mais toujours la même réponse, et les objets montrés se rangent.
func listen(done: Callable, what: String, answer := 1) -> void:
	var end := Time.get_ticks_msec() + 40000
	while not done.call():
		assert(Time.get_ticks_msec() < end, "trop long : " + what)
		if talk._choosing:
			talk._choice_buttons[mini(answer, talk._choice_buttons.size() - 1)].pressed.emit()
		elif talk.active or w.has_node("Obtained") or (w.interior and w.interior.has_node("Obtained")):
			key("interact")
		await process_frame


func ready_() -> bool:
	return w.player.controls_enabled and not talk.active and not w.travelling and not root.get_node("Transition").busy


## Une prise, comme si on sortait de l'eau.
func land(id: String) -> void:
	game.bag.append({"id": id, "cm": 30, "mut": 0})
	game.fish_landed.emit(id, 0)
	game.changed.emit()
	await process_frame


func run() -> void:
	create_timer(170.0, true, false, true).timeout.connect(func():
		printerr("SCRIPT ERROR village : trop long")
		quit(1))
	game = root.get_node("Game")
	talk = root.get_node("Dialogue")
	quests = load("res://scripts/quests.gd")
	V = load("res://scripts/contes/village.gd")
	game.profile = "user://test_village_%d.cfg" % Time.get_ticks_usec()
	game.load_profile()
	game.motion = DisplayServer.get_name() != "headless"
	game.tutorial_done = true
	game.computer = game.SEEN
	game.give_lance()
	change_scene_to_file("res://scenes/main_menu.tscn")
	await until(func(): return current_scene and current_scene.get("ready_to_play") and not root.get_node("Transition").busy, 40.0, "menu")
	await current_scene.launch(game.slot())
	w = current_scene.world
	if w.interior:
		await w.leave_room()
	_part = (OS.get_cmdline_user_args() + PackedStringArray([""]))[0]
	if _part in ["", "debut"]:
		# Avec une lance, le menu saute la cinématique ; on la lui reprend une fois dehors.
		game.arms = {}
		game.weapon = ""
		game.tutorial_done = false
	else:
		game.shop_gift = true
		game.catches = 1
		game.story["village"] = V.TERRIER if _part == "porte" else V.CASINO
	game.changed.emit()
	Engine.time_scale = 4.0
	await process_frame
	if _part in ["", "debut"]:
		await first_steps()
		await mussel()
	if _part in ["", "porte"]:
		await locked()
		await search()
	if _part in ["", "casino"]:
		await casino()
		await floppy()
	for left in ["", ".bak"]:
		DirAccess.remove_absolute(game.profile + left)
	print("VILLAGE RUN OK")
	quit()


## Les premiers pas : pas de pêche sans lance, le marchand l'offre, le bus indique l'étang, la première prise se montre au marchand.
func beginnings() -> void:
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
	assert(step.call() == quests.Step.BACK and quests.active().size() == 1 and w.hud.compass.pin == w.get_node("ShopkeeperTalk"))


## La première prise : la réaction, le cadeau, la leçon de la boutique, la boutique, puis « Attends ! ».
func first_steps() -> void:
	await beginnings()
	await keeper(func(): return w.hud.get_children().any(func(c): return "page" in c and "pages" in c), "la première prise")
	assert(game.shop_gift and game.items.is_empty() and paused)
	var lesson: Node = w.hud.get_children().filter(func(c): return "pages" in c)[0]
	assert(lesson.pages == lesson.SHOP)
	for i in lesson.pages.size():
		await view("lecon_%d" % i, 0.4)
		lesson._turn(i + 1)
	await until(func(): return is_instance_valid(w.hud.book) and w.hud.book.page == "shop", 5.0, "la boutique s'ouvre")
	assert(V.now() == V.ATTENDS and quests.first_steps() == quests.Step.NONE)
	w.hud.book._close()
	await until(func(): return talk.active, 5.0, "Attends !")
	assert(talk._lines[0].begins_with("Attends"))
	await view("attends", 0.6)
	await listen(func(): return V.now() == V.MOULE and not w.hud._chatting, "la moule promise")
	assert(ready_() and w.hud.compass.lead and quests.papa_step() == 1 and quests.saga_step() == 3)
	assert(w.hud.compass.pin.lake == V.LAKE, "la carotte mène au lac de la moule")


## Papy bouche son arrosoir.
func mussel() -> void:
	var papy: Node3D = w.get_node("Hameau/papy/Papy")
	assert(papy._drip.emitting and not papy._fixed)
	w.player.arrive(papy.global_position + papy.global_basis * Vector3(0, 0.3, -3.6), papy.global_position)
	await until(func(): return w.player.is_on_floor(), 5.0, "devant Papy")
	await view("fuite", 0.8)
	# Sans la moule : il raconte, et rien n'avance.
	papy.talk_to()
	await listen(func(): return not papy._talking, "la fuite", 3)
	assert(V.now() == V.MOULE)
	await land("moule")
	assert(w.hud.compass.pin.global_position.distance_to(papy.global_position) < 6.0, "la carotte ramène à Papy")
	var had: int = game.bag.size()
	papy.talk_to()
	await listen(func(): return w.travelling, "il prend la moule")
	for i in 4:
		await view("moule_%d" % i, 0.65)
	await listen(func(): return V.now() == V.TERRIER and not papy._talking, "il remercie")
	assert(game.bag.size() == had - 1 and papy._fixed and not papy._drip.emitting and ready_())
	await view("bouche", 0.4)


## La porte fermée, la réflexion, le crabe, la nuit.
func locked() -> void:
	var door: Node3D = w.get_node(V.DOOR)
	game.time_of_day = 14.0
	w.player.arrive(door.global_position + door.global_basis.z * 0.9 + Vector3.UP * 0.3, door.global_position)
	assert(w.hud.compass.pin == door)
	await until(func(): return w.player.is_on_floor(), 5.0, "devant chez Gibelotte")
	door.interact(w.player)
	await until(func(): return talk.active, 5.0, "c'est fermé")
	assert(talk._musing, "%s %s %s" % [talk.speaker(), talk._lines, V.now()])
	await view("nuage", 1.5)
	await listen(ready_, "l'idée du crabe")
	assert(V.now() == V.CRABE and w.hud.compass.pin.lake == V.LAKE)
	await land("crabe")
	assert(w.hud.compass.pin == door)
	# Le jour : on peut revenir plus tard, ou attendre.
	door.interact(w.player)
	await listen(ready_, "il fait jour", 1)
	assert(V.now() == V.CRABE and quests._in_bags("crabe") == 1)
	door.interact(w.player)
	await until(func(): return talk._choosing, 5.0, "attendre la nuit")
	await view("nuage_choix", 0.8)
	await listen(func(): return not talk.active and w.has_node("Crabe"), "la nuit tombe", 0)
	assert(V.night())
	await view("crabe", 1.2)
	await listen(func(): return w.interior and ready_(), "la porte cède")
	assert(V.now() == V.FOUILLE and quests._in_bags("crabe") == 0 and w.interior.name == "ChezGibelotte")


## Les trois trouvailles, et tout le reste.
func search() -> void:
	var room = w.interior
	await view("chez_elle", 1.0)
	for one in room.spots:
		if one.prompt == "Sortir":
			continue
		one.act.call()
		await until(func(): return talk.active, 5.0, one.prompt)
		await view("vue", 0.5)
		if one.prompt in ["Retourner le cadre", "Ouvrir la boîte à biscuits"]:
			await listen(func(): return talk._musing, one.prompt)
			await view("papier", 1.0)
		await listen(func(): return not room.busy and ready_(), one.prompt)
	assert(V.searched() == 3 and V.now() == V.CASINO and game.items.has("demi_echarpe_2"))
	# On sort, et la porte reste ouverte.
	room._leave()
	await until(func(): return not w.interior and ready_(), 8.0, "la sortie")
	w.get_node(V.DOOR).interact(w.player)
	await until(func(): return w.interior and ready_(), 8.0, "on y retourne")
	await w.leave_room()


## Lionel à l'entrée : pas assez, puis mille écailles ; dedans, le billet.
func casino() -> void:
	var tale = w.get_node("Conte_village")
	game.time_of_day = 15.0
	assert(tale._bouncer and w.hud.compass.pin.global_position.distance_to(w.casino.global_position) < 8.0)
	w.player.arrive(w.casino.to_global(Vector3(0.6, 0.4, 6.5)), w.casino.global_position)
	await until(func(): return w.player.is_on_floor(), 5.0, "devant le casino")
	await view("casino", 1.2)
	game.scales = V.PRICE - 1
	w._enter_casino()
	await until(func(): return talk.active, 5.0, "Lionel barre l'entrée")
	await view("lionel", 1.0)
	await listen(ready_, "pas assez", 0)
	assert(not w.interior and not V.paid() and game.scales == V.PRICE - 1)
	game.scales = V.PRICE
	w._enter_casino()
	await listen(func(): return w.interior and ready_(), "il s'écarte", 0)
	assert(V.paid() and game.scales == 0 and not tale._bouncer)
	var hall = w.interior
	hall.lionel.talk_to()
	await until(func(): return talk._choosing, 8.0, "ses questions")
	assert(talk._choice_buttons.size() == 5, str(talk._choice_buttons.size()))
	await view("billet_question", 0.5)
	await listen(func(): return not hall.lionel._bits.Tete.find_children("Sueur", "", true, false).is_empty(), "le billet", 0)
	await view("sueur", 1.6)
	await listen(func(): return V.now() == V.MARCHAND and talk._choosing, "un faux", 0)
	assert(talk._choice_buttons.size() == 4)
	await listen(func(): return not hall.lionel.talking, "au revoir", 3)
	await w.leave_room()
	assert(ready_())


## Le marchand sait tout : trois discrets, et la disquette.
func floppy() -> void:
	await keeper(func(): return V.now() == V.DISCRETS and not w.hud._chatting, "l'enquête de Papa")
	assert(quests.papa_step() == 1 and not game.items.has("disquette_1"))
	await land("sardine")
	assert(V.quiet_ones() == 0)
	# Il attend toujours : la boutique reste ouverte, mais pas de disquette.
	await keeper(func(): return not w.hud._chatting, "pas encore")
	assert(not game.items.has("disquette_1"))
	for i in 3:
		await land("crabe")
	assert(V.quiet_ones() == 3 and quests.calls("ShopkeeperTalk") and not game.zone_open(1))
	await keeper(func(): return game.items.has("disquette_1"), "la disquette")
	await view("disquette", 0.8)
	await listen(func(): return not w.hud._chatting, "Papa avait laissé ça")
	assert(V.now() == V.FINI and quests.papa_step() == 2 and w.hud.compass.lead and w.hud.compass.pin == w.get_node("Burrow"))
	# Le coffre donne la clé (tests/story_run.gd) ; le marchand montre la porte qu'elle ouvre.
	game.computer = game.WATCHED
	game.items["cle_scarabees"] = 1
	assert(quests.papa_step() == 4 and quests.calls("ShopkeeperTalk"))
	await keeper(func(): return w.travelling and talk.active, "la clé")
	await view("porte", 1.5)
	await listen(func(): return not w.hud._chatting, "la porte du volcan")
	assert(quests.papa_step() == 5 and ready_() and w.hud.compass.pin == w.get_node("Portes/Porte0"))
