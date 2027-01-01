extends SceneTree
## La pêche propre à chaque pays : les mirages du désert, le trou dans la glace, le reflet du Papier Alu ; et la rafale
## de la Mitraill'Huître.
## godot --headless --path . --script tests/peche_run.gd

var game
var w


func _initialize() -> void:
	create_timer(110.0, true, false, true).timeout.connect(func(): check(false, "trop long"))
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		printerr("SCRIPT ERROR : ", what)
		quit(1)


func until(done: Callable, what: String, limit := 20.0) -> void:
	var end := Time.get_ticks_msec() + int(limit * 1000)
	while not done.call():
		if Time.get_ticks_msec() > end:
			check(false, what + ", trop long")
			await create_timer(9.0).timeout
		await process_frame


## Au bord de ce lac, la ligne prête.
func fish(lake: int, way: Vector2) -> Node:
	var trails = load("res://scripts/trails.gd")
	var spot: Vector2 = root.get_node("FishDB").LAKES[lake][2]
	var heart := spot
	while trails.depth(spot.x, spot.y) > 0.02 or spot.distance_to(heart) < 3.0:
		spot += way * 0.5
	spot += way
	w.player.arrive(Vector3(spot.x, w.ground_height(spot.x, spot.y) + 0.1, spot.y), Vector3(heart.x, 0, heart.y))
	await create_timer(0.3).timeout
	w.start_fishing(lake)
	var hunt: Node = w.get_children().filter(func(one): return one.get("manner") != null)[0]
	await until(func(): return hunt.step == hunt.Step.AIM, "la ligne")
	return hunt


## Un vrai clic, comme le joueur.
func click(hunt: Node, down := true) -> void:
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = down
	hunt._unhandled_input(tap)


## Lance, attend le bond, puis tient la gâchette à partir de « when », en suivant le poisson ou pas.
func volley(h: Node, when: Callable, follow: bool, long := 9.0) -> void:
	click(h)
	await until(func(): return h.step == h.Step.LEAP and when.call(), "le bond")
	var start: float = h._clock
	var down := true
	h._mouse = h._screen(h._target()) if follow else Vector2.ZERO
	click(h)
	while h.step == h.Step.LEAP and not h._fired and down:
		h._mouse = h._screen(h._target()) if follow else Vector2.ZERO
		if h._clock - start > long:
			click(h, false)
			down = false
		await process_frame


func leave(hunt: Node) -> void:
	hunt.step = hunt.Step.AIM
	hunt.stop()
	await until(func(): return not w.fishing, "on arrête")


func run() -> void:
	game = root.get_node("Game")
	await process_frame
	root.get_node("Net").ask_box = false
	game.profile = "user://peche_run_%d.cfg" % Time.get_ticks_usec()
	game.load_profile()
	game.zones = {"volcan": true, "glace": true, "ruche": true, "desert": true, "mine": true}
	game.tutorial_done = true
	game.shop_gift = true
	game.catches = 3
	game.arms = {"lance": 1}
	game.weapon = "lance"
	game.fishing_taught = true
	game.save()
	change_scene_to_file("res://scenes/main_menu.tscn")
	await until(func(): return current_scene and current_scene.ready_to_play and not root.get_node("Transition").busy, "l'accueil", 60.0)
	await current_scene.launch(game.slot())
	w = current_scene.world
	load("res://scripts/fishing/bait_hunt.gd").forced = 2
	Engine.time_scale = 3.0
	await stick()
	# La glace : le premier clic perce, le second lance, dans le trou.
	var h := await fish(6, Vector2(0, 1))
	click(h)
	check(h.step == h.Step.AIM and h._hole.is_finite() and h._ice._holes.size() == 1, "un trou d'abord")
	click(h)
	check(h.step == h.Step.CAST and h.bait == h._hole, "l'appât dans le trou")
	await until(func(): return h.step == h.Step.LEAP, "il bondit")
	check(h._ice._holes.size() >= 2, "il crève la glace")
	await leave(h)
	await until(func(): return not w.has_node("Glace6"), "la glace fond")
	# Le ciel de la zone, puis celui d'après le boss.
	var sky = w.day_night.sky
	await until(func(): return sky.placed > 0.75 and sky.place[2].is_equal_approx(sky.PLACES[2][1][2]), "le ciel de la glace")
	game.bosses["grand_surgele"] = 2
	await until(func(): return sky.place[2].g > sky.place[2].b, "l'aurore")
	# Le désert : deux mirages, sans ombre ; en tirer un coûte la vie d'un raté.
	h = await fish(15, Vector2(0.5, -0.87))
	click(h)
	await until(func(): return h.step == h.Step.LEAP and h._clock > 0.1, "il bondit, trois fois")
	check(h._mirages.size() == 2 and h._mirages.all(func(one): return one.node.visible) and not h.feint, "deux mirages")
	check(h._shadow.visible and Vector2(h._shadow.position.x - h._body.position.x, h._shadow.position.z - h._body.position.z).length() < 0.01, "l'ombre sous le vrai")
	h.arm = h.arm.duplicate()
	h.arm.save = 0.0
	h._fire(h._screen(h._mirages[0].node.global_position))
	check(h.tries == 0 and h.hp == h._full() and not h._mirages[0].node.visible, "un mirage")
	await until(func(): return h.step == h.Step.LEAP and not h._fired and h._clock >= h._beat, "le bon moment")
	h._fire(h._screen(h._body.global_position))
	check(h.tries == 0 and h.hp < h._full(), "le vrai")
	await leave(h)
	# Le Papier Alu : lui, non ; son reflet, oui.
	h = await fish(16, Vector2(-1, 0))
	click(h)
	await until(func(): return h.step == h.Step.LEAP and h._clock >= h._beat, "au-dessus du miroir")
	h.arm = h.arm.duplicate()
	h.arm.save = 0.0
	h._fire(h._screen(h._body.global_position))
	check(h.tries == 0 and h.hp == h._full(), "pas lui")
	await until(func(): return h.step == h.Step.LEAP and not h._fired and not h.feint and h._clock >= h._beat, "encore")
	check(h._field().has_point(h._screen(h._target())), "le reflet se vise")
	h._fire(h._screen(h._target()))
	check(h.hp < h._full(), "son reflet")
	await leave(h)
	# La mitrailleuse : on tient, on suit, une rafale par bond.
	game.arms["huitre"] = 1
	game.weapon = "huitre"
	h = await fish(0, Vector2(0, 1))
	h.arm = h.arm.duplicate()
	h.arm.save = 0.0
	Engine.time_scale = 1.0
	await volley(h, func(): return h._clock >= h._beat - 0.24, true)
	check(h._pearls.size() == 12 and h._pearls.count(true) >= 10 and h.tries == 1 and is_equal_approx(h.hp, h._full() - h.arm.dmg * h._pearls.count(true) / 12.0 * h.arm.crit), "toute la rafale : %s" % [h._pearls])
	await leave(h)
	# La même, tenue dès la sortie de l'eau : trop tôt, les perles piquent, mais rien n'est perdu.
	h = await fish(0, Vector2(0, 1))
	h.arm.save = 0.0
	await volley(h, func(): return h._clock >= 0.02, true)
	check(h._spent > 14 and h._pearls.count(true) >= 9 and h.tries == 1 and h.hp < h._full() - h.arm.dmg, "tenue tout du long : %d, %s" % [h._spent, h._pearls])
	await leave(h)
	# Le bonus d'une rafale lâchée avant la fin l'achève à la retombée : une prise, pas une erreur.
	h = await fish(0, Vector2(0, 1))
	h.arm.save = 0.0
	click(h)
	await until(func(): return h.step == h.Step.LEAP, "le bond")
	h.crust = 0.0
	h.hp = h.arm.dmg * 1.2
	await until(func(): return h._clock >= h._beat - 0.2, "l'anneau")
	click(h)
	while h._pearls.size() < 11:
		h._mouse = h._screen(h._target())
		await process_frame
	click(h, false)
	check(h.hp > 0.0 and h.step == h.Step.LEAP, "onze perles")
	await until(func(): return h.step == h.Step.HAUL or h.step == h.Step.PRIZE, "achevé en retombant")
	await until(func(): return h.step == h.Step.PRIZE or h.step == h.Step.AIM, "la prise")
	await leave(h)
	# On lâche : il reste des perles ; trop peu au but, c'est un raté.
	h = await fish(0, Vector2(0, 1))
	h.arm.save = 0.0
	await volley(h, func(): return h._clock >= h._beat, true, 0.05)
	var used: int = h._pearls.size()
	check(used in [1, 2, 3] and h._pearls.count(true) == used and not h._fired and h.hp < h._full(), "on lâche")
	await until(func(): return h.tries < 1, "il retombe")
	check(h.tries == 0, "trop peu de perles")
	await leave(h)
	# Trop tôt et à côté : rien, sauf un raté.
	h = await fish(0, Vector2(0, 1))
	h.arm.save = 0.0
	await volley(h, func(): return h._clock >= 0.02, false)
	check(h._pearls.count(true) == 0 and h.tries == 0 and h.hp == h._full(), "à côté")
	await leave(h)
	for end in ["", ".bak"]:
		DirAccess.remove_absolute(game.profile + end)
	print("PECHE RUN OK")
	quit()


## Le stick droit d'une manette penche.
func tilt(x: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = JOY_AXIS_RIGHT_X
	ev.axis_value = x
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


## À la manette, le viseur obéit au stick droit et à rien d'autre ; A tire là où il est.
func stick() -> void:
	var h := await fish(0, Vector2(0, 1))
	var gone := func(x: float) -> float:
		h._mouse = h._field().get_center()
		tilt(x)
		h._steer(0.1)
		tilt(0.0)
		return (h._mouse.x - h._field().get_center().x) / h._root.size.x
	check(is_equal_approx(gone.call(1.0), h.RANKS[0].stick * 0.1) and gone.call(-1.0) < 0.0, "le stick mène le viseur")
	check(gone.call(0.65) < gone.call(1.0) * 0.3 and gone.call(0.0) == 0.0, "doux au centre")
	click(h)
	await until(func(): return h.step == h.Step.LEAP and h._clock > 0.1, "le bond")
	check(is_equal_approx(gone.call(1.0), h.RANKS[2].stick * 0.1), "plus vif contre un rare")
	root.get_node("Pad").forced = true
	h._mouse = h._field().position
	await process_frame
	check(h._cross.position == h._field().position, "le viseur ne suit pas le poisson tout seul")
	h._angel = 0.5
	h._mouse = h._angel_at()
	var tap := InputEventJoypadButton.new()
	tap.button_index = JOY_BUTTON_A
	tap.pressed = true
	h._unhandled_input(tap)
	check(h._angel < 0.0 and not h._fired, "A attrape le cœur")
	h._fired = false
	h.feint = false
	h._mouse = h._field().position
	h._unhandled_input(tap)
	check(h._fired and h.tries == 0, "à côté, c'est raté")
	root.get_node("Pad").forced = false
	await leave(h)
