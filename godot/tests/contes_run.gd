extends SceneTree
## godot --headless --script res://tests/contes_run.gd -- glace     (ou ruche, desert, mine, disquettes)
## Une histoire de zone, de la première réplique au boss, en ne faisant que ce que fait un joueur.
var game
var talk
var w
var tale
var tales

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


func put(at: Vector3) -> void:
	w.player.arrive(at + Vector3(0, 0.1, 0), at + Vector3(0, 0, -5))
	for i in 12:
		await physics_frame


## Passe les répliques et répond dans l'ordre (la dernière resservira), jusqu'au retour au calme.
func listen(answers: Array, what: String) -> void:
	var left := answers.duplicate()
	var quiet := 0
	var end := Time.get_ticks_msec() + 60000
	while quiet < 12:
		assert(Time.get_ticks_msec() < end, "ne finit pas : " + what)
		var busy: bool = talk.active or w.travelling or w.has_node("Obtained") or root.get_node("Transition").busy or not w.player.controls_enabled
		quiet = 0 if busy else quiet + 1
		var wall = w.get_children().filter(func(one): return one.has_method("_push") and "_want" in one)
		if wall:
			wall[0]._on = wall[0]._want.duplicate()
			wall[0]._push()
		elif talk._choosing:
			talk._choice_buttons[mini(left[0], talk._choice_buttons.size() - 1)].pressed.emit()
			if left.size() > 1:
				left.pop_front()
		elif talk.active or w.has_node("Obtained"):
			key("interact")
		await process_frame
	assert(w.hud.badge.visible, "l'interface n'est pas revenue : " + what)


func see(who: String, answers := [0]) -> void:
	var one = tale.folk[who] if tale.folk.has(who) else w.get_node(who)
	assert(one.visible, who)
	await put(one.global_position - one.global_basis.z * 2.0)
	assert(one.get_node("Talk").holds(w.player), "%s : trop loin" % who)
	one.talk_to()
	await listen(answers, who)


func use(what: String, answers := [0]) -> void:
	var one = w.get_node(what)
	assert(one.is_in_group("interactable"), "%s n'est pas actif à l'étape %d" % [what, tale.step()])
	if one.global_position.y < 200.0:
		await put(one.global_position)
	one.interact(w.player)
	await process_frame
	await listen(answers, what)


func caught(id: String, lake: int) -> void:
	game.fish_landed.emit(id, lake)
	await listen([0], "la prise")


func step(n: int) -> void:
	assert(tale.step() == n, "étape %d au lieu de %d" % [tale.step(), n])
	var q: Dictionary = tales.entry(tale.key)
	assert(q.title and q.hint and w.has_node(NodePath(q.node)), str(q))


func run() -> void:
	game = root.get_node("Game")
	talk = root.get_node("Dialogue")
	tales = load("res://scripts/conte.gd")
	await process_frame
	game.profile = "user://contes_%d.cfg" % Time.get_ticks_usec()
	game.load_profile()
	game.tutorial_done = true
	game.shop_gift = true
	game.fishing_taught = true
	game.catches = 3
	game.arms = {"lance": 1}
	game.weapon = "lance"
	var which: String = OS.get_cmdline_user_args()[0]
	game.zones = {"volcan": true, "glace": true, "ruche": true, "desert": true, "mine": true}
	game.bosses = {"croque_magma": 2}
	game.items = {"disquette_1": true, "cle_scarabees": true, "braise": true}
	game.computer = 4
	change_scene_to_file("res://scenes/main_menu.tscn")
	while not (current_scene and current_scene.ready_to_play and not root.get_node("Transition").busy):
		await process_frame
	await current_scene.launch(game.slot())
	w = current_scene.world
	await until(func(): return w.player.controls_enabled, 10.0, "l'arrivée")
	if which == "disquettes":
		await disks()
	else:
		tale = w.get_node("Conte_" + which)
		step(0)
		await call(which)
		step(5)
		# Recharger la partie retrouve l'histoire au même point.
		var was: Dictionary = game.story.duplicate()
		game.save()
		game.story = {}
		game.load_profile()
		assert(game.story == was, str(game.story))
	assert(load("res://scripts/textes.gd").faults.is_empty(), str(load("res://scripts/textes.gd").faults))
	for left in ["", ".bak"]:
		DirAccess.remove_absolute(game.profile + left)
	print("CONTES RUN OK ", which)
	quit()


func glace() -> void:
	await see("Pinglagla")
	step(0)
	await see("Pingouverneur")
	step(1)
	await see("Pingouaille")
	await see("Pinglagla")
	await see("Pingouverneur")
	step(2)
	await see("Pingrincheux", [0])
	step(2)
	await see("Pingrincheux", [2])
	step(3)
	await caught("hareng_glacon", 6)
	assert(tales.found("glace") == 0)
	for i in 4:
		await caught("hareng_glacon", 11)
	assert(tales.found("glace") == 3)
	await see("Pingouverneur")
	step(4)
	assert(game.items.has("demi_echarpe") and game.items.has("cle_phare"))
	await use("Phare")
	for i in 5:
		await use("Miroir1")
	for i in 3:
		await use("Miroir2")


func ruche() -> void:
	await see("Reine")
	await see("Déléguée")
	step(1)
	w.player.arrive(Vector3(-161, 3.2, -17), Vector3(-161, 0, -20))
	await until(func(): return w.player.mire == 0.5, 2.0, "le miel colle")
	await see("Reine", [0])
	await see("Reine", [2])
	assert(not tale.noted("message"))
	await see("Reine", [1])
	await see("Déléguée", [1])
	step(1)
	await see("Déléguée", [0])
	step(2)
	for one in tale._bees:
		await put(one.global_position + Vector3(1.6, 0, 0))
		one.talk_to()
		await listen([0], "une ouvrière")
	assert(tales.found("ruche") == 5)
	await see("Déléguée", [0])
	step(2)
	# R, E, P, O, S parmi P O S E R.
	await see("Déléguée", [4, 3, 0, 0, 0])
	step(3)
	await caught("poisson_loupe", 13)
	await see("Reine")
	step(4)
	for i in 5:
		await use("Vanne")
	await until(func(): return w.player.mire == 1.0, 2.0, "plus de miel")


func desert() -> void:
	await see("Scorpionnière")
	step(1)
	await use("Machine", [0, 1, 2])
	step(2)
	await see("Scorpoète", [0, 1, 2, 0])
	step(3)
	for one: Array in [["x", 14], ["x", 15], ["x", 15]]:
		game.fish_landed.emit(one[0], one[1])
	await see("Scorpiment")
	step(4)
	assert(game.items.has("foulard"))
	var end := Time.get_ticks_msec() + 80000
	Engine.time_scale = 3.0
	while tale.step() == 4 and not w.travelling:
		assert(Time.get_ticks_msec() < end, "le piment n'avance pas : %.1f / %.1f" % [tale._rolled, tale._long])
		var ahead: Vector3 = tale._chili.global_position
		var road: Vector2 = tale.ROAD[-1]
		var way := (Vector3(road.x, ahead.y, road.y) - ahead).normalized()
		if ahead.distance_to(w.player.global_position) > 2.3 or (ahead - w.player.global_position).dot(way) < 0.5:
			w.player.global_position = ahead - way * 1.6
		w.player.velocity = way * 6.0
		await physics_frame
	Engine.time_scale = 1.0
	await listen([0], "plouf")


func mine() -> void:
	await see("Chef des taupes")
	step(1)
	for i in 3:
		await use("Toc%d" % (i + 1))
	await see("Chef des taupes")
	step(2)
	assert(game.items.has("statuettes"))
	for i in 3:
		await use("Socle%d" % (i + 1))
	await put(w.get_node("Reflet").global_position - Vector3.UP)
	await use("Reflet")
	assert(tale._faces[0].get_shader_parameter("secret") == tale.mirrored(tale.CODE[0]))
	assert(tale.mirrored(0b000000111) == 0b111000000)
	await use("MurCode")
	step(3)
	await see("Chef des taupes")
	# À l'oreille : trop tôt ne rapporte rien, au bon moment si.
	var bell = w.get_node("LacEtain")
	bell.interact(w.player)
	await until(func(): return w.travelling, 1.0, "la cloche")
	while not tale.noted("cloche"):
		if tale.listening:
			Input.action_press("interact")
			await process_frame
			await process_frame
			Input.action_release("interact")
		await process_frame
	await listen([0], "la cloche")
	await see("Chef des taupes")
	await use("PorteViolette")
	step(4)
	await see("Forgeronne")


## De la 2 à la 5 : la vidéo, la fiche, Mamie ; puis Lionel ouvre le Bureau.
func disks() -> void:
	var quests = load("res://scripts/quests.gd")
	assert(quests.saga_step() == 5 and quests.tour_step() == 0 and not quests.office_ready())
	await w.burrow.enter()
	await until(func(): return w.interior and not root.get_node("Transition").busy and w.player.controls_enabled, 10.0, "le terrier")
	var pc = w.interior.find_children("*", "PcPapa", true, false)[0]
	for n in range(2, 6):
		game.items["disquette_%d" % n] = true
		assert(quests.saga_step() == 3 + n and quests.saga_entry() >= 0, str(quests.saga_step()))
		pc._use()
		var end := Time.get_ticks_msec() + 60000
		while pc.den.busy:
			assert(Time.get_ticks_msec() < end, "la disquette %d ne finit pas" % n)
			if talk.active:
				key("interact")
			await process_frame
		assert(game.story.disquette == n)
	assert(quests.office_ready() and quests.saga_step() == 9)
