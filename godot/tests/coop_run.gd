extends SceneTree
## godot --headless --script res://tests/coop_run.gd
## La coop locale : on rejoint et on quitte la partie, chacun sa manette, l'écran se coupe et se recolle,
## celui qui agit est bien celui dont c'est le geste. Profil distinct.
var game
var party
var w

func _initialize() -> void:
	run.call_deferred()


func until(done: Callable, limit: float, what: String) -> void:
	var end := Time.get_ticks_msec() + int(limit * 1000.0)
	while not done.call():
		assert(Time.get_ticks_msec() < end, "trop long : " + what)
		await process_frame


func press(pad: int, button: int) -> void:
	for down in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.device = pad
		ev.button_index = button
		ev.pressed = down
		Input.parse_input_event(ev)
		await process_frame


func lean(pad: int, x: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = pad
	ev.axis = JOY_AXIS_LEFT_X
	ev.axis_value = x
	Input.parse_input_event(ev)


func run() -> void:
	game = root.get_node("Game")
	party = root.get_node("Party")
	await process_frame
	game.profile = "user://coop_run_%d.cfg" % Time.get_ticks_usec()
	game.load_profile()
	game.zones = {"volcan": true, "glace": true, "ruche": true, "desert": true, "mine": true}
	game.tutorial_done = true
	game.shop_gift = true
	game.arms = {"lance": 1}
	game.weapon = "lance"
	for id in ["boutique", "volcan", "pied", "glacier", "ruche", "desert", "mine"]:
		game.stops[id] = true
	change_scene_to_file("res://scenes/main_menu.tscn")
	await until(func(): return current_scene and current_scene.ready_to_play and not root.get_node("Transition").busy, 60.0, "l'accueil")
	await current_scene.launch(game.slot())
	w = current_scene.world
	# Seul : rien ne change, toutes les manettes jouent P1.
	assert(w.players.size() == 1 and not w.split.on and not root.disable_3d)
	assert(InputMap.action_get_events("jump").any(func(ev): return ev is InputEventJoypadButton and ev.device == -1))
	# Trois manettes rejoignent depuis la pause.
	w._set_paused(true)
	for pad in [11, 12, 13]:
		await press(pad, JOY_BUTTON_X)
	assert(party.size() == 4 and w.players.size() == 4)
	var heroes: Array = party.heroes()
	for i in 4:
		assert(i in heroes, "deux joueurs ont le même lapin")
		assert(w.players[i]._hero == load("res://scripts/kin.gd").LIST[heroes[i]].id)
	# À quatre, aucun lapin n'est libre ; l'un part, un autre peut changer.
	await press(12, JOY_BUTTON_Y)
	assert(party.heroes() == heroes)
	await press(13, JOY_BUTTON_X)
	assert(party.size() == 3 and w.players.size() == 3)
	await press(12, JOY_BUTTON_Y)
	assert(party.hero(2) == heroes[3])
	w._set_paused(false)
	await until(func(): return w.split.on, 2.0, "l'écran partagé")
	assert(root.disable_3d and not w.split.apart, "ensemble, on partage une seule vue")
	# Chaque manette ne bouge que son lapin.
	var from: Array = w.players.map(func(one): return one.global_position)
	lean(11, 1.0)
	for i in 25:
		await physics_frame
	lean(11, 0.0)
	assert(w.players[1].global_position.distance_to(from[1]) > 0.8)
	assert(Vector2(w.players[0].global_position.x - from[0].x, w.players[0].global_position.z - from[0].z).length() < 0.2)
	# Un seul s'éloigne : chacun a sa vue tout de suite, P1 en haut, et plus rien ne bouge ensuite, où qu'aille chacun.
	stand(1, Vector3(-60, 0, 14))
	await until(func(): return w.split._k == 1.0, 8.0, "la coupe")
	var frames: Array = w.players.map(func(one): return w.split.frame_of(one))
	assert(frames[0].size.x > frames[1].size.x * 1.9 and frames[1].position.x < frames[2].position.x)
	stand(2, Vector3(-4, 0, 40))
	for i in 90:
		await process_frame
		assert(w.split.apart and w.split._k == 1.0 and w.players.map(func(one): return w.split.frame_of(one)) == frames, "l'écran se redécoupe")
	for pane in 3:
		assert(w.split.panes[pane].visible and w.split.panes[pane].who.seat == pane)
	# Deux joueurs côte à côte et le troisième au loin : toujours chacun la sienne.
	w.players[2].global_position = w.players[1].global_position + Vector3(1.0, 0.2, 0)
	for i in 200:
		await process_frame
		assert(w.split._k == 1.0)
	w.players[1].global_position = w.players[0].global_position + Vector3(1.2, 0.2, 0)
	w.players[2].global_position = w.players[0].global_position + Vector3(-1.2, 0.2, 0)
	await until(func(): return w.split._k == 0.0, 8.0, "les retrouvailles")
	await fish_together()
	await ride_together()
	# P3 rentre au terrier : c'est lui qui agit, tout le monde le suit, et la pièce prend tout l'écran.
	var door: Node3D = w.burrow.get_node("Door")
	w.players[2].global_position = door.global_position
	await until(func(): return w._current_interactable(w.players[2]) == door, 3.0, "la porte du terrier")
	await press(12, JOY_BUTTON_X)
	assert(w.player == w.players[2])
	await until(func(): return w.interior and not root.get_node("Transition").busy and w.player.controls_enabled, 10.0, "le terrier")
	assert(not w.split.on and not root.disable_3d)
	for one in w.players:
		assert(one.controls_enabled and one.global_position.distance_to(w.player.global_position) < 4.0)
	# Il part : tout redevient comme seul.
	party.leave(2)
	party.leave(1)
	await process_frame
	assert(w.players.size() == 1 and w.player == w.players[0])
	assert(InputMap.action_get_events("jump").any(func(ev): return ev is InputEventJoypadButton and ev.device == -1))
	assert(not InputMap.has_action("p2_jump"))
	# Essai à soi seul : de fausses manettes, et le clavier passe d'un lapin à l'autre.
	var keys := func(action: String) -> int: return InputMap.action_get_events(action).filter(func(ev): return ev is InputEventKey).size()
	var usual: int = keys.call("jump")
	party.mock(3)
	party.pilot(2)
	assert(party.size() == 3 and keys.call("jump") == 0 and keys.call("p3_jump") == usual and party.padded(0) and not party.padded(2))
	party.pilot(1)
	assert(keys.call("p3_jump") == 0 and keys.call("p2_jump") == usual)
	party.mock(1)
	assert(party.size() == 1 and party.piloted == 0 and keys.call("jump") == usual)
	# Le lapin de chacun est gardé avec la partie.
	game.save()
	var kept: Array = game.mates.duplicate()
	game.mates = []
	game.load_profile()
	assert(game.mates == kept and kept.size() == 3)
	for end in ["", ".bak"]:
		DirAccess.remove_absolute(game.profile + end)
	print("COOP RUN OK")
	quit()


## P2 puis P1 pêchent chacun leur poisson, P3 se promène ; deux prises d'un coup dans un sac presque plein.
func fish_together() -> void:
	var hunt = load("res://scripts/fishing/bait_hunt.gd")
	game.fishing_taught = true
	game.catches = 1
	# Chacun ses affaires : P2 a un ver et presque plus de place, P1 a tout son sac et rien que des miettes.
	for i in 3:
		game.kits[i].baits = {"ver": 1} if i == 1 else {}
		game.kits[i].bait = "ver"
	game.kits[1].bag = [{"id": "crabe", "cm": 30, "mut": 0}, {"id": "crabe", "cm": 30, "mut": 0}]
	var bank: Node3D = w.banks.filter(func(b): return b.lake == 4)[0]
	for i in 3:
		w.players[i].arrive(w._nearest_land(bank.global_position + Vector3(1.2 * (i + 1), 0, 0)) + Vector3.UP * 0.2, bank.global_position + Vector3(0, 0, 9), true)
	await until(func(): return [0, 1].all(func(i): return w._shoals[i].holds(w.players[i])), 4.0, "l'eau à portée")
	await press(11, JOY_BUTTON_X)
	assert(w.players[1].fishing and not w.fishing and w.hunts.size() == 1)
	assert(w.players[0].controls_enabled and w.players[2].controls_enabled and not w.players[1].controls_enabled)
	w.player = w.players[0]
	w.start_fishing(4)
	await until(func(): return w.split._k == 1.0, 4.0, "une vue par pêcheur")
	var mine = w.hunts[w.players[0]]
	var pal = w.hunts[w.players[1]]
	await until(func(): return mine.step == mine.Step.AIM and pal.step == pal.Step.AIM, 4.0, "les lignes prêtes")
	assert(mine._ui.visible and pal._ui.visible and pal._root.position.y > 300.0)
	# Le calcul de l'écran et son inverse disent la même chose.
	var at: Vector2 = pal._root.size * Vector2(0.4, 0.45)
	assert(pal._screen(pal._water_under(at)).distance_to(at) < 3.0)
	# Le ver de P2 est à P2.
	hunt.forced = 0
	await press(11, JOY_BUTTON_A)
	assert(pal.step == pal.Step.CAST and mine.step == mine.Step.AIM and pal.used == "ver")
	mine._cast(mine._landing(mine._mouse))
	assert(mine.used == load("res://scripts/baits.gd").FREE and not game.kits[1].baits.get("ver", 0))
	# Une scène arrête tout le monde : la pêche attend, puis reprend sans rendre ses pattes au pêcheur.
	w.players[2].set_controls_enabled(true, true)
	w.player = w.players[2]
	w.player.set_controls_enabled(false)
	for i in 3:
		await process_frame
	assert(not pal.can_process() and not pal._ui.visible)
	w.player.set_controls_enabled(true)
	assert(w.players[2].controls_enabled and not w.players[1].controls_enabled)
	for h in [mine, pal]:
		await until(func(): return h.step == h.Step.LEAP, 25.0, "le bond")
		h.hp = 1.0
		h._fired = false
		assert(h._body.has_node("Ghost") and h._body.layers != 1)
		h._hit(true)
	assert(game.kits[0].bag.size() == 1 and game.kits[1].bag.size() == 3 and game.kits[2].bag.is_empty() and game.pending.is_empty())
	for h in [mine, pal]:
		await until(func(): return h._card and h._card._told, 8.0, "la vignette")
	await press(11, JOY_BUTTON_A)
	await until(func(): return not w.players[1].fishing, 5.0, "sac plein, P2 range")
	assert(w.players[1].controls_enabled and w.players[0].fishing)
	# On emmène P1 ailleurs : sa pêche s'arrête net.
	w.players[0].arrive(w.players[2].global_position, w.players[2].global_position + Vector3.FORWARD, true)
	assert(w.hunts.is_empty() and w.players[0].controls_enabled)
	hunt.forced = -1
	game.save()
	game.load_profile()
	assert(game.kits[0].bag.size() == 1 and game.kits[1].bag.size() == 3 and game.kits[1].bait != "ver")
	# Le poisson de P2 quitte le sac de P2 et remplit la bourse de tous ; à trois, une prise y vaut un peu moins.
	var purse: int = game.scales
	w.player = w.players[1]
	var worth: int = game.price(game.bag[2])
	game.sell(2)
	assert(game.scales == purse + worth and game.kits[0].bag.size() == 1 and game.kits[1].bag.size() == 2)
	assert(is_equal_approx(game.share(), 0.45) and game.price({"id": "sardine", "cm": 35, "mut": 0}) == 32)
	# P2 améliore la lance : elle monte pour tous. Il achète l'arc : P1 l'a aussi, mais garde la sienne en main.
	game.scales = 100000
	for i in 4:
		game.upgrade("lance")
	game.upgrade("arc")
	assert(game.arms == {"lance": 5, "arc": 1} and game.kits[1].weapon == "arc" and game.kits[0].weapon == "lance")
	w.player = w.players[0]
	await until(func(): return w.split._k == 0.0, 8.0, "tous ensemble après la pêche")


## P1 prend le bus tout seul : il choisit et voyage dans sa vue pendant que P2 pêche et que P3 se promène.
func ride_together() -> void:
	var home: Node3D = w.bus_stops[0]
	var far: Node3D = w.bus_stops[1]
	w.player = w.players[1]
	w.start_fishing(4)
	w.players[0].arrive(home.arrival_point(), home.global_position, true)
	await until(func(): return w._current_interactable(w.players[0]) == home, 3.0, "l'arrêt à portée")
	var stay: Vector3 = w.players[2].global_position
	w.player = w.players[0]
	w._take_bus(home)
	assert(w.players[0].riding and not w.travelling and not w.hushed and not w.players[0].controls_enabled and w.players[2].controls_enabled)
	var list := func() -> Array: return w.hud.get_children().filter(func(c): return "rows" in c and not c.is_queued_for_deletion())
	await until(func(): return list.call().size() == 1 and list.call()[0].visible, 6.0, "le choix de l'arrêt")
	assert(w.split._k == 1.0 and not root.get_node("Dialogue").active and list.call()[0].rows.size() == w.bus_stops.size())
	# Une porte qui emmènerait tout le monde attend.
	w.player = w.players[2]
	assert(w.held_up())
	w.burrow.enter()
	assert(not w.interior and not root.get_node("Transition").busy)
	list.call()[0].chosen.emit(far)
	await until(func(): return not w.players[0].visible, 6.0, "P1 monte")
	assert(w.players[1].visible and w.players[2].visible, "les autres restent là")
	await until(func(): return not w.players[0].riding, 25.0, "le trajet")
	var rider: Node3D = w.players[0]
	assert(rider.visible and rider.controls_enabled and rider.is_physics_processing() and rider.model.scale.x > 0.9)
	assert(rider.global_position.distance_to(far.global_position) < 4.0)
	assert(w.players[1].fishing and w.hunts.size() == 1, "P2 pêche toujours")
	assert(w.players[2].global_position.distance_to(stay) < 1.0, "P3 n'a pas bougé")
	# Un arrêt inconnu, trouvé par P3 : la scène attend que P2 range sa ligne, puis arrête tout le monde sans déplacer personne.
	game.stops.erase(home.id)
	w.players[2].arrive(home.arrival_point(), home.global_position, true)
	await until(func(): return w._new_stop == home, 3.0, "P3 trouve l'arrêt")
	for i in 30:
		await process_frame
	assert(not w.travelling and not home.known() and w.players[1].fishing, "la scène attend le pêcheur")
	w.call_off(w.players[1])
	var spots: Array = w.players.slice(0, 2).map(func(one): return one.global_position)
	await until(func(): return w.travelling, 3.0, "la découverte")
	assert(w.players.all(func(one): return not one.controls_enabled))
	var talk = root.get_node("Dialogue")
	while w.travelling:
		if talk.active:
			talk._next()
		await process_frame
	assert(home.known() and w.players.all(func(one): return one.controls_enabled))
	for i in 2:
		assert(Vector2(w.players[i].global_position.x - spots[i].x, w.players[i].global_position.z - spots[i].z).length() < 1.0, "personne n'est déplacé")
	# On s'en va pendant son trajet : tout se range.
	w.player = w.players[2]
	w._take_bus(home)
	await create_timer(0.5).timeout
	w.call_off(w.players[2])
	await process_frame
	assert(not w.players[2].riding and w.players[2].controls_enabled and w.players[2].visible and list.call().is_empty())


func stand(who: int, at: Vector3) -> void:
	var h: Variant = w.ground_height(at.x, at.z, 60.0)
	w.players[who].global_position = Vector3(at.x, float(h) + 0.3, at.z)
