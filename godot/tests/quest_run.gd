extends SceneTree
## godot --headless --script res://tests/quest_run.gd
## La quête de Scarabert de bout en bout : poissons, forge, grotte, gué. Profil distinct.
var game
var db
var talk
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


## Passe les répliques et donne les réponses dans l'ordre (la dernière resservira), jusqu'à la fin de l'échange.
func chat(answers: Array, who := "Beetle") -> void:
	var one = w.get_node(who)
	assert(w._current_interactable() == one.get_node("Talk"), who)
	key("interact")
	await listen(answers, one)


func listen(answers: Array, one) -> void:
	var left := answers.duplicate()
	var end := Time.get_ticks_msec() + 40000
	while one._talking or talk.active:
		assert(Time.get_ticks_msec() < end, "%s ne finit pas" % one.name)
		if talk._choosing:
			talk._choice_buttons[left[0]].pressed.emit()
			if left.size() > 1:
				left.pop_front()
		elif talk.active and talk._choices.visible == false or w.has_node("Obtained"):
			key("interact")
		await process_frame
	assert(w.player.controls_enabled and not w.travelling)


func put(x: float, z: float) -> void:
	w.player.arrive(Vector3(x, w.ground_height(x, z) + 0.1, z), Vector3(x, 0, z - 5.0))
	for i in 20:
		await physics_frame


## Chaque poisson reste dans sa zone, le cœlacanthe dans sa grotte, et les boss nulle part. Chaque zone a toutes les raretés et un boss.
func waters() -> void:
	var coela: int = db.index_of("coelacanthe_obsidienne")
	var seen := {}
	for lake in db.LAKES.keys() + [db.COELACAVE]:
		seen[lake] = {}
		for i in db.count():
			if db.lives_in(i, lake):
				seen[lake][i] = true
	for i in db.count():
		var fish: Dictionary = db.get_fish(i)
		assert(fish.hint.length() in range(5, 60) and ResourceLoader.exists(db.image_path(i)), fish.name)
		for lake: int in seen:
			if lake != db.COELACAVE:
				assert(seen[lake].has(i) == (lake in db.ZONES[fish.zone][1] and fish.get("only", lake) == lake and not db.is_boss(i)), "%s, lac %d" % [fish.name, lake])
			elif seen[lake].has(i):
				assert(fish.zone == db.Zone.VOLCAN and fish.category in [db.Category.VOLCANIQUE, db.Category.LEGENDE], fish.name)
	assert(seen[db.COELACAVE].has(coela))
	for lake: int in seen:
		# L'Impossible du volcan ne quitte pas sa grotte.
		for rank in 4 if lake != db.COELACAVE and lake in db.ZONES[db.Zone.VOLCAN][1] else 5:
			assert(seen[lake].keys().any(func(i): return db.get_fish(i).rarity == rank), "lac %d, rareté %d" % [lake, rank])
	# Le village en a deux : la Carpe Dorée, et le Don.
	for zone in db.ZONES.size():
		assert(range(db.count()).filter(func(i): return db.is_boss(i) and db.get_fish(i).zone == zone).size() == (2 if zone == db.Zone.VILLAGE else 1))
	print("Eaux OK : ", seen.keys().map(func(lake): return "lac %d : %d" % [lake, seen[lake].size()]))


## Les pierres se sautent dans les deux sens, et ne se franchissent pas en marchant.
func crossing(leap: bool, back := false) -> float:
	var stops: Array = w.get_node("Ford").places()
	stops.push_front(Vector3(Volcano.FORD_FROM.x, 0, Volcano.FORD_FROM.y))
	stops.append(Vector3(Volcano.FORD_TO.x, 0, Volcano.FORD_TO.y))
	if back:
		stops.reverse()
	return await hop(stops, leap)


## Le vrai lapin, au clavier, d'une étape à la suivante ; il saute passé « brink » mètres. Rend la part du chemin faite.
func hop(stops: Array, leap: bool, brink := 0.8) -> float:
	await put(stops[0].x, stops[0].z)
	return await walk(stops, leap, brink)


## Pareil, d'où il est.
func walk(stops: Array, leap := false, brink := 0.8) -> float:
	var next := 1
	for frame in 1500:
		var here: Vector3 = w.player.global_position
		var to: Vector3 = stops[next] - here
		to.y = 0.0
		if w.player._in_water:
			print("À l'eau vers la pierre %d, en %s" % [next, here - stops[next]])
			break
		# Une pierre n'est atteinte qu'en se posant dessus.
		if to.length() < 0.7 and w.player.is_on_floor():
			next += 1
			if next == stops.size():
				break
			continue
		var push := to.normalized().rotated(Vector3.UP, -w.player.pivot.global_basis.get_euler().y)
		for stick: Array in [["move_right", push.x], ["move_left", -push.x], ["move_back", push.z], ["move_forward", -push.z]]:
			if stick[1] > 0.0:
				Input.action_press(stick[0], stick[1])
			else:
				Input.action_release(stick[0])
		# Sans enchaîner : un saut pris dans l'élan du précédent va plus loin.
		var edge: Vector3 = here - stops[next - 1]
		edge.y = 0.0
		if leap and w.player.is_on_floor() and edge.length() > brink and to.length() > 2.0 * brink and w.player._last_ground > 0.15:
			Input.action_press("jump")
		else:
			Input.action_release("jump")
		await physics_frame
	for action in ["move_right", "move_left", "move_back", "move_forward", "jump"]:
		Input.action_release(action)
	if w.player._in_water:
		await until(func(): return not w.player._in_water and w.player.controls_enabled, 8.0, "retour sur la rive")
	return next / float(stops.size())


## Devant l'enclume du forgeron.
func smithy() -> Vector3:
	return w.get_node("ScarabTown/Forge").to_global(Vector3(0, 0, -2.4))


## Un monde neuf, sur un profil à part.
func enter() -> void:
	game = root.get_node("Game")
	db = root.get_node("FishDB")
	talk = root.get_node("Dialogue")
	await process_frame
	game.profile = "user://test_quest_%d.cfg" % Time.get_ticks_usec()
	game.load_profile()
	game.fishing_taught = true
	# Les zones ont leur propre test (murs_run.gd).
	game.zones = {"volcan": true, "glace": true, "ruche": true, "desert": true, "mine": true}
	for id in ["boutique", "volcan"]:
		game.stops[id] = true
	game.give_lance()
	game.catches = 1
	game.shop_gift = true
	game.items.disquette_1 = true
	change_scene_to_file("res://scenes/main_menu.tscn")
	await until(func(): return current_scene and current_scene.ready_to_play and not root.get_node("Transition").busy, 20.0, "menu")
	await current_scene.launch(game.slot())
	w = current_scene.world


func run() -> void:
	await enter()
	waters()
	Engine.time_scale = 4.0
	var cave = w.get_node("Coelacave")
	var ford = w.get_node("Ford")

	# Sans pioche, les éboulis ne bougent pas et le jeu dit ce qui manque.
	var door := Volcano.CAVE_DOOR
	await put(door.x, door.y - 0.6)
	assert(w._current_interactable() == cave.get_node("Door"))
	key("interact")
	await process_frame
	assert(w.hud._notes._notes[0].text == "Vous devez vous munir d'une pioche volcanique pour détruire ces debris")
	assert(is_instance_valid(cave._debris) and not game.cave_open and not w.travelling)
	# Trois parchemins au plus, même en rafale.
	for i in 6:
		w.hud.toast("Message %d" % i)
	assert(w.hud._notes._notes.size() == 3 and w.hud._notes._notes[0].text == "Message 5")

	# Refuser ne lance rien, accepter lance la première mission.
	await put(Volcano.BEETLE.x, Volcano.BEETLE.y + 2.0)
	assert(not w.hud.pickaxe.visible)
	await chat([1])
	assert(game.quest == 0)
	await chat([0])
	assert(game.quest == 1)
	# Le sac n'a que trois places : il accepte les poissons en plusieurs fois, et laisse les autres.
	var stone: int = db.index_of("poisson_pierre")
	game.add_fish(stone, 1, 40)
	game.add_fish(stone, 1, 41)
	game.add_fish(0, 0, 30)
	await chat([1])
	assert(game.bag.size() == 3)
	game.bag.remove_at(1)
	await chat([0])
	assert(game.quest == 1 and game.bag.size() == 1 and game.given == {"poisson_pierre": 1})
	game.load_profile()
	assert(game.quest == 1 and game.given == {"poisson_pierre": 1})
	# Chaque étape rend un morceau de la pioche et ouvre la suivante.
	for step in [1, 2, 3]:
		assert(game.quest == step)
		game.add_fish(stone if step == 1 else db.index_of(["koi_magma", "murene_merguez"][step - 2]), 1, 60)
		await chat([0])
		assert(game.quest == step + 1 and game.given.is_empty() and game.bag.size() == 1 and not game.has_pickaxe())
	print("Les trois morceaux OK")
	# Seule la forge en fait une pioche.
	await put(66, 90)
	assert(await hop([Vector3(66, 0, 90), smithy()], false) == 1.0)
	await chat([3], "Scarabraise")
	assert(game.quest == game.AT_FORGE + 1 and game.has_pickaxe() and w.hud.pickaxe.visible and w.player.camera.current and not w.has_node("Obtained"))
	print("Pioche forgée OK")

	# Trois coups de pioche ouvrent la grotte.
	await put(door.x, door.y - 0.6)
	key("interact")
	await until(func(): return game.cave_open and not w.travelling, 8.0, "éboulis")
	await process_frame
	assert(not is_instance_valid(cave._debris))
	key("interact")
	await until(func(): return w.cave != null and not w.travelling, 8.0, "entrée")
	for i in 20:
		await physics_frame
	assert(w.player.is_on_floor() and w.player.global_position.y > 100.0)
	# On y pêche, et l'étang ne se traverse pas.
	w.start_fishing(db.COELACAVE)
	assert(w.fishing)
	var hunt = w.get_child(-1)
	await until(func(): return hunt.step == hunt.Step.AIM, 5.0, "ligne prête")
	for rank in 5:
		# Au dernier rang, ce sont les légendes qui mordent, ici comme ailleurs.
		assert(db.get_fish(hunt._species(rank)).category in ([db.Category.VOLCANIQUE, db.Category.LEGENDE] if rank >= 3 else [db.Category.VOLCANIQUE]), str(rank))
	# L'appât, les ombres et les bonds restent dans l'eau, où qu'on vise.
	for aim: Vector2 in [Vector2(80, 100), Vector2(640, 330), Vector2(1200, 500)]:
		assert(hunt._free(hunt._landing(aim)), str(aim))
	hunt._cast(hunt._landing(Vector2(640, 330)))
	await until(func(): return hunt.step == hunt.Step.LEAP, 20.0, "touche dans la grotte")
	assert(hunt._free(hunt._from) and hunt._free(hunt._to))
	hunt.stop()
	await until(func(): return not w.fishing and not w.travelling, 8.0, "fin de pêche")
	w.player.arrive(w.cave.global_position + Vector3(0, 0.1, 6.3), w.cave.global_position)
	for i in 20:
		await physics_frame
	assert(w._current_interactable() == w.cave.get_node("Exit"))
	key("interact")
	await until(func(): return w.cave == null and not w.travelling, 8.0, "sortie")
	for i in 20:
		await physics_frame
	assert(w.player.is_on_floor() and absf(w.player.global_position.y - Volcano.HEIGHT) < 1.5)
	print("Éboulis, grotte et pêche dedans OK")

	# Le cœlacanthe réveille le gué ; avant lui, il n'y a rien.
	assert(not ford.up)
	await put(Volcano.BEETLE.x, Volcano.BEETLE.y + 2.0)
	game.add_fish(db.index_of("coelacanthe_obsidienne"), 1, 180)
	await chat([0])
	assert(game.quest == game.QUEST_DONE and ford.up and ford._stones.all(func(s): return s.visible))
	assert(w.player.camera.current and w.hud.visible)
	game.load_profile()
	assert(game.quest == game.QUEST_DONE and game.cave_open)
	print("Cœlacanthe et scène du gué OK")
	Engine.time_scale = 1.0
	var walked := await crossing(false)
	assert(walked < 0.3, "gué franchi en marchant (%.2f)" % walked)
	for back in [false, true]:
		var reached := await crossing(true, back)
		assert(reached == 1.0, "gué : %d %% en sautant, retour %s" % [reached * 100.0, back])
	print("Gué : se saute dans les deux sens, ne se marche pas")
	# De la rive, le sentier monte à pied sec jusqu'à la terrasse.
	var before := -INF
	for i in Volcano.ASCENT.size() - 1:
		for step in 5:
			var p: Vector3 = Volcano.ASCENT[i].lerp(Volcano.ASCENT[i + 1], step / 5.0)
			var h: float = w.ground_height(p.x, p.z)
			assert(h > Volcano.LEVEL and h > before - 0.2 and (before == -INF or h - before < 0.8), str(p))
			before = h
	# Au pied du volcan, le bus vient se présenter tout seul ; on peut ensuite y revenir d'ailleurs.
	Engine.time_scale = 4.0
	var foot = w.bus_stops.filter(func(s): return s.id == "pied")[0]
	assert(foot.global_position.distance_to(Vector3(Volcano.QUAY.x, Volcano.HEIGHT, Volcano.QUAY.y)) < 3.0 and not foot.known())
	await put(foot.global_position.x, foot.global_position.z + 2.0)
	await until(func(): return w.travelling, 3.0, "bus du volcan")
	while w.travelling:
		if talk.active:
			key("interact")
		await create_timer(0.1).timeout
	assert(foot.known() and w.player.camera.current)
	assert(not w.bus_stops.any(func(s): return s.id == "sud") and w.bus_stops.size() == w.BUS_STOPS.size())
	# La terrasse donne dans le volcan ; la suite est dans boss_run.gd.
	var crater = w.get_node("Crater")
	var sill: Vector3 = crater.to_global(Vector3(0, 0, 2.8))
	await put(sill.x, sill.z)
	assert(w._current_interactable() == crater.get_node("Door"))
	print("Arrêt au pied du volcan et entrée OK")
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(game.profile + suffix)
	print("QUEST RUN OK")
	root.get_node("Music").quit_game()
