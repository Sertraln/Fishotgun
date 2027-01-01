extends SceneTree
## Les boss des autres zones : le film, chaque attaque sans rien faire (elle finit toujours, et rend la main), la mue, la
## fin ridicule, et ce qu'on gagne. À deux, sur le même écran, et c'est le deuxième qui lance le combat.
## godot --headless --path . --script tests/duels_run.gd -- glace      (ou ruche, desert, mine, centre)

const LEFT := {"glace": ["disquette_2", "souffle"], "ruche": ["disquette_3", "bottes_cire"], "desert": ["disquette_4", "casque"], "mine": ["disquette_5", "piece"], "centre": ["disquette_6"], "terminus": []}
var game
var talk
var w
var zone: String


func _initialize() -> void:
	create_timer(100.0, true, false, true).timeout.connect(func(): check(false, "trop long"))
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		printerr("SCRIPT ERROR ", zone, " : ", what)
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


func fight() -> Node:
	var lair: Node = w.get_node_or_null("Antre")
	return lair.get_children().filter(func(one): return one.has_method("_plan_own")).pop_front() if lair and lair.fighting else null


## Joue cette attaque maintenant. « during » : ce qu'on fait pendant ; rend la vie qu'elle a coûtée au poisson.
func play_own(f: Node, during := Callable()) -> float:
	f._sweep()
	f._finish_move()
	f._gap = 99.0
	f.hp = f.full
	f._announce(f._choose("propre"))
	await until(func():
		if during.is_valid() and not f._move.is_empty():
			during.call()
		return f._move.is_empty(), 30.0, "l'attaque propre, temps %d" % f.phase)
	return f.full - f.hp


func run() -> void:
	var args := OS.get_cmdline_user_args()
	zone = args[0] if args else "glace"
	game = root.get_node("Game")
	talk = root.get_node("Dialogue")
	await process_frame
	root.get_node("Net").ask_box = false
	game.profile = "user://duels_run_%s_%d.cfg" % [zone, Time.get_ticks_usec()]
	game.load_profile()
	game.zones = {"volcan": true, zone: true}
	game.tutorial_done = true
	game.shop_gift = true
	game.story = {zone: 5}
	game.save()
	change_scene_to_file("res://scenes/main_menu.tscn")
	await until(func(): return current_scene and current_scene.ready_to_play and not root.get_node("Transition").busy, 60.0, "l'accueil")
	await current_scene.launch(game.slot())
	w = current_scene.world
	root.get_node("Party").mock(2)
	await process_frame
	var tale: Node = w.get_node("Conte_" + zone)
	var home: Vector3 = w.players[0].global_position
	w.players[1].arrive(home + Vector3(1, 0, 0), home + Vector3(0, 0, 9), true)
	# Sans arme, on n'y va pas.
	await tale._act(tale.duel)
	check(not w.has_node("Antre") and w.player.controls_enabled, "pas sans arme")
	game.catches = 3
	game.arms = {"lance": 1}
	game.weapon = "lance"
	if zone == "mine":
		# La Sardine se combat depuis les galeries, sous leur noir.
		await load("res://scripts/galeries.gd").gates[0]._enter()
		home = w.players[0].global_position
		check(w.cave != null and w.players[0].global_position.distance_to(w.players[1].global_position) > 0.5, "dans les galeries, chacun sa place")
	w.player = w.players[1]
	game.weapon = "lance"
	Engine.time_scale = 4.0
	tale._act(tale.duel)
	await until(func(): return w.has_node("Antre") and w.get_node("Antre")._halt != null, 10.0, "dans l'arène")
	var lair: Node = w.get_node("Antre")
	check(not lair._den or not lair._den.visible, "la grotte s'efface")
	lair._halt.skip.call()
	await until(func(): return fight() != null, 20.0, "le combat")
	var f := fight()
	for turn in 2:
		f.phase = turn
		for one in f.fighters:
			one.safe = INF
		# Sans rien faire : elle passe, et ne laisse rien derrière elle.
		await play_own(f)
		check(f.fighters.all(func(one): return is_equal_approx(one.body.mire, 1.0) or zone in ["ruche", "terminus"]), "on remarche")
		match zone:
			"desert":
				var push := func():
					if f._tubs and not f._tubs[0].gone:
						f.fighters[0].body.global_position = f.lair.to_global(f._tubs[0].view.position + Vector3(0, 0.1, 0.9))
				check(await play_own(f, push) > 0.0, "le tonneau l'étouffe")
			"mine":
				var turn_key := func():
					f.fighters[0].body.global_position = f.lair.to_global(f._move.key + Vector3(0, 0.1, 0.9))
				check(await play_own(f, turn_key) > 0.0, "la clé la referme")
			"glace":
				# À l'abri d'un bloc, le blizzard ne touche pas ; à découvert, si.
				var hid := [true]
				var hide_ := func():
					if f._blocks:
						var spot: Vector3 = f._blocks[0].at + Vector3(0, 0.1, 1.2)
						f.fighters[0].body.global_position = f.lair.to_global(spot)
						f.fighters[1].body.global_position = f.lair.to_global(Vector3(9.0, 0.1, 5.0))
						hid[0] = hid[0] and f._sheltered(spot) and not f._sheltered(Vector3(9.0, 0, 5.0))
				var calm := func():
					hide_.call()
					# Seul le vent compte ici, pas le bloc qui a pu lui tomber dessus.
					if f._now - f._move.t0 < f.BLOWS:
						f.fighters[0].safe = 0.0
						f.fighters[0].hearts = 3
				await play_own(f, calm)
				check(f.fighters[0].hearts == 3, "à l'abri, on ne perd rien")
				check(hid[0] and f._blocks.is_empty(), "les blocs abritent, puis fondent")
			"centre":
				if turn == 0:
					# Un vœu de travers change un lapin, puis il redevient lui-même.
					var odd := [false]
					var watch := func():
						odd[0] = odd[0] or f._spell and (f._spell.wish[1] == 1.0 or not is_equal_approx(f._spell.f.body.model.scale.x, 1.0))
					await play_own(f, watch)
					check(odd[0] and f._spell.is_empty() and f.fighters.all(func(one): return one.body.jump_velocity == w.players[0].jump_velocity), "un vœu, puis plus rien")
				else:
					for reply in 2:
						# À la question : un oui coûte un cœur et elle garde les yeux ouverts ; deux non, elle les ferme.
						f._owns = f.WAYS.find("question")
						var shut := [false]
						f.fighters[0].safe = 0.0
						f.fighters[0].hearts = 3
						var stand := func():
							var side: float = f._move.sides[0]
							f.fighters[0].body.global_position = f.lair.to_global(Vector3(4.5 * (side if reply == 0 else -side), 0.1, 3.5))
							f.fighters[1].body.global_position = f.lair.to_global(Vector3(-4.5 * side, 0.1, 5.0))
							shut[0] = shut[0] or not f._ring.is_empty()
						await play_own(f, stand)
						check(f.fighters[0].hearts == [2, 3][reply] and shut[0] == (reply == 1), "réponse %d : %d cœurs" % [reply, f.fighters[0].hearts])
						f.fighters[0].safe = INF
			"terminus":
				# Les cinq livraisons, l'une après l'autre ; seul le miel colle.
				for way in f.WAYS.size():
					f._owns = way
					await play_own(f)
					check(f._strips.is_empty() or way == 2, "du miel après %s" % f.WAYS[way])
					f._sweep()
			"ruche":
				var slow := [false]
				var stick := func():
					for one in f._strips:
						if one.has("z"):
							f.fighters[0].body.global_position = f.lair.to_global(Vector3(0, 0.1, one.z))
							slow[0] = slow[0] or f.fighters[0].body.mire < 1.0
				await play_own(f, stick)
				check(slow[0], "le miel colle")
	f.phase = 0
	f._gap = 0.5
	f._lose(9999.0)
	await until(func(): return f.phase == 1, 8.0, "la mue")
	var lair_boss: String = lair.boss
	f._lose(9999.0)
	await until(func(): return not lair.fighting, 5.0, "il tombe")
	await until(func(): return not w.has_node("Antre") and not root.get_node("Transition").busy and not w.travelling, 60.0, "la fin")
	Engine.time_scale = 1.0
	check(tale.beaten(zone), "battu")
	check(LEFT[zone].all(func(one): return game.items.get(one, false)), "les deux objets : %s" % game.items)
	check(game.unlocked[root.get_node("FishDB").index_of(lair_boss)], "au Fishodex")
	check(w.players.all(func(one): return one.controls_enabled and one.visible and one.global_position.distance_to(home) < 6.0 and is_equal_approx(one.mire, 1.0)), "tout le monde est revenu : %s" % [w.players.map(func(one): return [one.controls_enabled, one.visible, one.global_position - home, one.mire])])
	check(not w.hushed, "personne ne reste figé")
	if zone == "mine":
		check(w.cave != null and w.cave.visible, "de retour dans les galeries")
		await load("res://scripts/galeries.gd").gates[0]._leave()
	check(w.cave == null and w.player.camera.current and w.get_node("Sun").visible and load("res://scripts/boss/surge.gd").tones.is_empty(), "dehors, au soleil")
	for end in ["", ".bak"]:
		DirAccess.remove_absolute(game.profile + end)
	print(zone, " DUEL RUN OK")
	quit()
