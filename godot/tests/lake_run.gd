extends SceneTree
## godot --headless --script res://tests/lake_run.gd
## « -- a » : le terrain et les réglages ; « -- b » : le marchand, le casino, le bus. Sans rien : tout.
## Profil distinct, même si une vraie sauvegarde existe sur cette machine.
func _initialize() -> void:
	run.call_deferred()

func key(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	root.push_input(ev)
	ev.pressed = false
	root.push_input(ev)

## Un assert raté n'arrête que sa fonction : chaque partie signe ici en arrivant au bout.
var signed := 0

func until(done: Callable, limit: float) -> void:
	var end := Time.get_ticks_msec() + int(limit * 1000.0)
	while not done.call():
		assert(Time.get_ticks_msec() < end, "trop long")
		await process_frame

## Fait défiler les répliques jusqu'à ce que « done » soit vrai.
func talk_through(_w, done: Callable) -> void:
	var dialog = root.get_node("Dialogue")
	var end := Time.get_ticks_msec() + 25000
	while not done.call():
		assert(Time.get_ticks_msec() < end, "dialogue bloqué")
		if dialog.active:
			key("interact")
		await create_timer(0.1).timeout

## Une barrière arrête la marche, un saut passe par-dessus, et rien d'autre ne bloque derrière.
func fences(w) -> void:
	assert(w.get_node("Fences").placed > 300)
	var rows = root.get_node("Game").read_csv("res://assets/data/fences.csv")
	var tried := 0
	for i in range(0, rows.size() - 1, 40):
		if rows[i].run != rows[i + 1].run:
			continue
		var a := Vector2(float(rows[i].x), float(rows[i].z))
		var b := Vector2(float(rows[i + 1].x), float(rows[i + 1].z))
		var mid := a.lerp(b, 0.5)
		var across := (b - a).normalized().orthogonal()
		var start := mid - across * 1.6
		var beyond := mid + across * 2.5
		var level: Array = [mid, start, beyond].map(func(p): return w.ground_height(p.x, p.y))
		# Seulement sur sol à peu près plat et sec des deux côtés.
		if level.has(null) or level.max() - level.min() > 0.25 or level.min() < w.WATER_LEVEL + 0.2:
			continue
		for leap in [false, true]:
			w.player.arrive(Vector3(start.x, level[1] + 0.05, start.y), Vector3(mid.x, level[0], mid.y))
			for frame in 8:
				await physics_frame
			var yaw: float = w.player.pivot.global_basis.get_euler().y
			var push := Vector3(across.x, 0, across.y).rotated(Vector3.UP, -yaw)
			Input.action_press("move_right", maxf(push.x, 0.0))
			Input.action_press("move_left", maxf(-push.x, 0.0))
			Input.action_press("move_back", maxf(push.z, 0.0))
			Input.action_press("move_forward", maxf(-push.z, 0.0))
			if leap:
				Input.action_press("jump")
			for frame in 45:
				await physics_frame
				if frame == 4:
					Input.action_release("jump")
			for action in ["move_right", "move_left", "move_back", "move_forward"]:
				Input.action_release(action)
			var side: float = (Vector2(w.player.global_position.x, w.player.global_position.z) - mid).dot(across)
			assert(side > 0.3 if leap else side < 0.0, "barrière %s, saut %s, %.2f m" % [mid, leap, side])
		tried += 1
	assert(tried >= 5)
	signed += 1
	print("Barrières : %d essais, bloquent la marche et se sautent" % tried)


## Le pont se traverse à pied dans les deux sens, son garde-corps arrête la marche, et on y pêche.
func bridge(w) -> void:
	var deck: float = Volcano.LEVEL + 0.3
	for way: Array in [[Bridge.SOUTH, Bridge.NORTH], [Bridge.NORTH, Bridge.SOUTH]]:
		var along: Vector2 = (way[1] - way[0]).normalized()
		var from: Vector2 = way[0] - along * 1.5
		var goal: Vector2 = way[1] + along * 1.5
		w.player.arrive(Vector3(from.x, w.ground_height(from.x, from.y) + 0.1, from.y), Vector3(goal.x, Volcano.HEIGHT, goal.y))
		for frame in 10:
			await physics_frame
		lean(w, along)
		var lowest := INF
		var before := 0.0
		for frame in 420:
			await physics_frame
			lowest = minf(lowest, w.player.global_position.y)
			var done := (Vector2(w.player.global_position.x, w.player.global_position.z) - from).dot(along)
			assert(done > before - 0.05, "le lapin recule sur le pont")
			before = done
			if done > from.distance_to(goal):
				break
		lean(w, Vector2.ZERO)
		assert(before > from.distance_to(goal) and lowest > deck, "pont : %.1f m, au plus bas %.2f" % [before, lowest])
	var middle := Bridge.SOUTH.lerp(Bridge.NORTH, 0.5)
	var side := (Bridge.NORTH - Bridge.SOUTH).normalized().orthogonal()
	for out: Vector2 in [side, -side]:
		w.player.arrive(Vector3(middle.x, Volcano.HEIGHT + 1.3, middle.y), Vector3(middle.x, Volcano.HEIGHT, middle.y - 5.0))
		for frame in 20:
			await physics_frame
		w.fishing_spot.seek(w.player.global_position)
		assert(w.player.is_on_floor() and w.fishing_spot.player_inside() and w.fishing_spot.lake == 1)
		assert(not Bridge.over(w.fishing_spot._goal.x, w.fishing_spot._goal.z))
		lean(w, out)
		for frame in 60:
			await physics_frame
		lean(w, Vector2.ZERO)
		assert(Bridge.over(w.player.global_position.x, w.player.global_position.z) and w.player.global_position.y > deck)
	signed += 1
	print("Pont : traversé dans les deux sens, garde-corps et pêche OK")


## Pousse le stick vers « way » (x, z du monde), ou le relâche.
func lean(w, way: Vector2) -> void:
	var push := Vector3(way.x, 0, way.y).rotated(Vector3.UP, -w.player.pivot.global_basis.get_euler().y)
	for stick: Array in [["move_right", push.x], ["move_left", -push.x], ["move_back", push.z], ["move_forward", -push.z]]:
		if stick[1] > 0.0:
			Input.action_press(stick[0], stick[1])
		else:
			Input.action_release(stick[0])


## Marche tout droit vers « goal » pendant « frames » pas de physique.
func walk(w, goal: Vector3, frames: int) -> void:
	for frame in frames:
		var yaw: float = w.player.pivot.global_basis.get_euler().y
		var to: Vector3 = goal - w.player.global_position
		var push := Vector3(to.x, 0, to.z).normalized().rotated(Vector3.UP, -yaw)
		Input.action_press("move_right", maxf(push.x, 0.0))
		Input.action_press("move_left", maxf(-push.x, 0.0))
		Input.action_press("move_back", maxf(push.z, 0.0))
		Input.action_press("move_forward", maxf(-push.z, 0.0))
		await physics_frame
	for action in ["move_right", "move_left", "move_back", "move_forward"]:
		Input.action_release(action)


## Ce que touche le lapin debout en « at », hors terrain.
func touching(w, at: Vector3) -> Array:
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = w.player.get_node("Collision").shape
	probe.transform.origin = at + Vector3.UP * 0.9
	probe.collision_mask = 1 << 4
	return w.get_world_3d().direct_space_state.intersect_shape(probe, 1)


## Rochers, souches, feux, panneaux et clins d'œil arrêtent le lapin ; pas les buissons.
func obstacles(w) -> void:
	var solid := {}
	for body: Node in w.get_node("Semis").find_children("Corps_rocher_mousse_*", "", true, false):
		solid["rocher %s" % body.name] = body.get_child(0).global_position
	for lot: Array in [["Volcano/Basalt", 8]]:
		var shapes: Array = w.get_node(lot[0]).get_child(0).get_children()
		assert(shapes.size() == w.get_node(lot[0]).multimesh.instance_count)
		for i in range(0, shapes.size(), lot[1]):
			solid["%s %d" % [lot[0], i]] = shapes[i].global_position
	assert(solid.size() > 10 and w.get_node("Semis").find_children("Corps_buisson*", "", true, false).is_empty())
	for fire in w.get_node("Decor").get_children().filter(func(n): return n is Campfire):
		solid["feu %s" % fire.global_position] = fire.global_position
		for n in fire.get_children().filter(func(n): return n is Interactable):
			solid["souche %s" % n.global_position] = n.global_position
	for stop in w.bus_stops:
		solid["panneau " + stop.id] = stop.global_position
	for spot in w.get_node("Curios").get_children():
		if spot.global_position.distance_to(w.SHOP_POS) > 5.0:
			solid["clin d'œil %s" % spot.global_position] = spot.global_position
	# Huit fois plus vite, avec des pas de physique inchangés.
	Engine.time_scale = 8.0
	Engine.physics_ticks_per_second = 480
	Engine.max_physics_steps_per_frame = 64
	var tried := 0
	for title: String in solid:
		var at: Vector3 = solid[title]
		# Départ à 2 m, du premier côté plat, sec et libre jusqu'au but.
		for turn in 8:
			var away := Vector3.RIGHT.rotated(Vector3.UP, turn * TAU / 8.0)
			var from := at + away * 2.0
			var ends: Array = [at, from].map(func(p): return w.ground_height(p.x, p.z))
			if ends.has(null) or absf(ends[0] - ends[1]) > 0.35 or ends.min() < w.water_level(at.x, at.z) + 0.2:
				continue
			from.y = ends[1] + 0.05
			if touching(w, from):
				continue
			w.player.arrive(from, at)
			for frame in 6:
				await physics_frame
			await walk(w, at, 40)
			var left := Vector2(w.player.global_position.x - at.x, w.player.global_position.z - at.z).length()
			# Un rocher en pente douce se gravit : le lapin doit alors être dessus, pas dedans.
			var raised: float = w.player.global_position.y - w.ground_height(w.player.global_position.x, w.player.global_position.z)
			assert(left > 0.3 or raised > 0.15, "%s traversé (%.2f m)" % [title, left])
			# Il repart sans rester accroché.
			await walk(w, from + away, 40)
			assert(Vector2(w.player.global_position.x - at.x, w.player.global_position.z - at.z).length() > 1.5, "coincé contre " + title)
			tried += 1
			break
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8
	assert(tried > 40)
	# Rien de plein là où le jeu pose le lapin.
	var landings: Array = w.banks.map(func(b): return b.global_position) + w.bus_stops.map(func(s): return s.arrival_point()) + [w.player.spawn_point]
	for i in 9:
		landings.append(w.casino.to_global(Vector3(0, 0, 1.4 + i * 0.85)))
	for at: Vector3 in landings:
		assert(touching(w, Vector3(at.x, w.ground_height(at.x, at.z) + 0.05, at.z)).is_empty(), "décor plein en %s" % at)
	signed += 1
	print("Décors pleins : %d essais sur %d" % [tried, solid.size()])


## On pêche partout, sans point fixe : chaque berge a son banc de poissons, dans le bon lac.
func shores(w, game) -> void:
	assert(w.banks.size() == 18)
	var spot = w.fishing_spot
	for bank in w.banks:
		w.player.arrive(bank.global_position, bank.global_position + Vector3.FORWARD)
		for frame in 15:
			await physics_frame
		spot.seek(w.player.global_position)
		assert(spot.player_inside() and spot.lake == bank.lake and w.player.is_on_floor(), "%s, ici %s, lac %s, au sol %s, prompt %s" % [bank.global_position, w.player.global_position, spot.lake, w.player.is_on_floor(), spot.player_inside()])
		var bed = w.ground_height(spot._goal.x, spot._goal.z)
		assert(bed == null or bed < spot._goal.y)
		assert(spot.prompt.ends_with(game.lake_name(bank.lake)))
	spot.seek(w.SHOP_POS)
	assert(not spot.player_inside())
	signed += 1
	print("Pêche ouverte sur les 18 berges, pas devant la boutique")


## Un saut dans le lac éclabousse une seule fois, puis le lapin revient entier sur la rive.
func splashes(w) -> void:
	var p = w.player
	var seen: Array[float] = []
	var count := func(_at, force): seen.append(force)
	p.splashed.connect(count)
	var bank: Vector3 = w.banks[0].global_position
	var goal := bank + Vector3(-0.924, 0, -0.383) * 4.5
	var stand: float = p.model.position.y
	p.arrive(bank, goal)
	for frame in 15:
		await physics_frame
	var level: float = w.water_level(goal.x, goal.z)
	p.global_position = Vector3(goal.x, level + 1.5, goal.z)
	p.velocity = Vector3(0, -4, 0)
	await until(func(): return p._in_water, 3.0)
	assert(w.has_node("Splash") and seen.size() == 1 and seen[0] > 0.6, "%s %s" % [w.has_node("Splash"), seen])
	await until(func(): return not p._in_water and p.controls_enabled, 5.0)
	assert(seen.size() == 1 and p.global_position.y > level and is_equal_approx(p.model.position.y, stand))
	await create_timer(0.8).timeout
	assert(not w.has_node("Splash"))
	p.splashed.disconnect(count)
	signed += 1
	print("Éclaboussure et retour sur la rive OK")


## Les trois lacs du volcan sont perchés, et les montées s'y rendent à pied depuis la plaine et la neige.
func volcano(w) -> void:
	assert(is_equal_approx(w.water_level(112, 88), Volcano.LEVEL) and is_equal_approx(w.water_level(17, 18), w.WATER_LEVEL))
	for pool in [Vector2(135, 32), Vector2(129, -50)]:
		assert(is_equal_approx(w.water_level(pool.x, pool.y), Volcano.LEVEL) and w.ground_height(pool.x, pool.y) < Volcano.LEVEL)
	for path: PackedVector2Array in [Volcano.RAMP, Volcano.NORTH_RAMP, Volcano.COLD_RAMP]:
		var before := -INF
		var steepest := 0.0
		for i in path.size() - 1:
			var a: Vector2 = path[i]
			var b: Vector2 = path[i + 1]
			for step in int(a.distance_to(b)):
				var p := a.move_toward(b, step)
				var h: float = w.ground_height(p.x, p.y)
				assert(h > w.water_level(p.x, p.y))
				if before > -INF:
					steepest = maxf(steepest, absf(h - before))
				before = h
		assert(before > Volcano.HEIGHT - 1.5 and steepest < 0.8, "%.2f %.2f" % [before, steepest])
		print("Montée du volcan : arrive à %.1f m, pente max %.2f" % [before, steepest])
	# Un mur fait le tour de l'île : le gué est la seule entrée.
	assert(w.find_child("Shut", true, false) != null and Volcano.shut(Volcano.FORD_TO) < 0.0 and Volcano.shut(Volcano.PEAK) > 0.0)
	signed += 1


## Le fusil à pompe reste la meilleure arme, et même au maximum un gros poisson se défend.
func arsenal(game, db) -> void:
	# Chargé ici : les autoloads n'existent pas encore quand ce script est compilé.
	var guns = load("res://scripts/weapons.gd")
	for level in range(1, guns.MAX_LEVEL + 1):
		var power := {}
		for id in guns.LIST:
			var s: Dictionary = guns.stats(id, level)
			power[id] = s.dmg * s.shots
			if level > 1:
				var before: Dictionary = guns.stats(id, level - 1)
				assert(s != before and power[id] >= before.dmg * before.shots, id)
			assert(s.save < 0.9)
		assert(power.values().max() == power.fusil)
	for id in guns.LIST:
		assert(guns.LIST[id].ups.size() == guns.MAX_LEVEL - 1 and guns.LIST[id].costs.size() == guns.MAX_LEVEL - 1 and guns.skin(id, 6) == 0 and guns.skin(id, 7) > 0)
	# Tailles : la moitié est aussi rare que la moitié en plus, et chaque écart de 0,5 l'est cinq fois plus. Mutations : 8, 3 et 0,8 %.
	seed(7)
	var over := [0, 0, 0]
	var near := [0, 0]
	var muts := [0, 0, 0, 0]
	for i in 200000:
		var size: float = db.roll_size()
		assert(size >= 0.19)
		for step in 3:
			over[step] += int(size >= 0.5 * step + 1.5)
		for side in 2:
			near[side] += int(absf(size - [0.5, 1.5][side]) < 0.1)
		muts[db.roll_mutation()] += 1
	print("Tailles >= x1,5 / x2 / x2,5 : ", over, "   autour de x0,5 et x1,5 : ", near, "   mutations : ", muts)
	for step in 2:
		assert(over[step] > over[step + 1] * 4 and over[step] < over[step + 1] * 6)
	assert(absf(near[0] / float(near[1]) - 1.0) < 0.08)
	assert(absi(muts[1] - 16000) < 900 and absi(muts[2] - 6000) < 600 and absi(muts[3] - 1600) < 300)
	# Une prise vaut davantage selon sa taille et sa mutation.
	assert(game.price({"id": "sardine", "cm": 35, "mut": 0}) == 70 and game.price({"id": "sardine", "cm": 70, "mut": 3}) == 594)
	signed += 1
	print("Armes, tailles et mutations OK")


## Trois places, extensibles ; le poisson tenu reste le bon quand on vend ou relâche les autres.
func satchel(game) -> void:
	# Au casino, la mise monte et descend de cran en cran.
	var table = load("res://scripts/casino/casino_table.gd")
	for one: Array in [[10, 1, 20], [37, 1, 50], [37, -1, 20], [100, -1, 50], [1, -1, 1], [50, 1, 100]]:
		assert(table.notch(one[0], one[1]) == one[2], str(one))
	assert(game.bag_slots == 3 and game.bag.is_empty() and game.weapon == "lance" and game.arms == {"lance": 1})
	for i in 3:
		game.add_fish(i, 0, 40 + i, i)
	assert(game.bag_full() and game.unlocked.count(true) == 3)
	# Les coquillages s'affichent à côté des cases, sans en occuper.
	var bar = load("res://scripts/bag_bar.gd").new()
	root.add_child(bar)
	assert(bar._slots.size() == 3 and bar._shells == null)
	game.shells = 4
	game.changed.emit()
	assert(bar._slots.size() == 3 and bar._shells != null and game.bag.size() == 3)
	game.shells = 0
	game.changed.emit()
	assert(bar._shells == null)
	bar.free()
	game.hold(2)
	game.release(0)
	assert(game.held == 1 and game.bag[1].cm == 42)
	var before: int = game.scales
	var due: int = game.price(game.bag[0])
	game.sell(0)
	assert(game.scales == before + due and game.held == 0 and game.bag.size() == 1)
	game.scales = 200
	game.buy("bag")
	assert(game.bag_slots == 4 and game.scales == 0)
	game.buy("bag")
	game.upgrade("arc")
	assert(game.bag_slots == 4 and not game.arms.has("arc"))
	# L'arc attend que la lance soit au niveau 5, même quand on a de quoi le payer.
	var guns = load("res://scripts/weapons.gd")
	game.scales = guns.LIST.arc.price + guns.LIST.arc.costs[0]
	game.upgrade("arc")
	assert(guns.waits_for("arc") == "lance" and not game.arms.has("arc"))
	game.arms.lance = guns.NEXT_AT
	assert(guns.waits_for("arc") == "" and guns.waits_for("pistolet") == "arc")
	game.upgrade("arc")
	assert(game.weapon == "arc")
	game.upgrade("arc")
	assert(game.arms.arc == 2 and game.scales == 0)
	game.load_profile()
	assert(game.bag_slots == 4 and game.bag == [{"id": game.bag[0].id, "cm": 42, "mut": 2}] and game.arms == {"lance": 5, "arc": 2} and game.weapon == "arc")
	# Une prise rare compte aussi pour la normale ; une variante suffit pour 100 %, toutes font 200 %.
	assert(game.has_form(1, 0) and game.has_form(1, 1) and not game.has_form(1, 2) and not game.has_form(0, 1))
	var all := [game.forms, game.unlocked.duplicate()]
	game.forms = {}
	game.unlocked.fill(true)
	assert(game.dex_percent() == 100)
	var fishes = root.get_node("FishDB")
	for i in fishes.count():
		game.forms[fishes.get_fish(i).id] = 15
	assert(game.dex_percent() == 200)
	game.forms = all[0]
	game.unlocked.assign(all[1])
	signed += 1
	print("Sac et armes OK")


## Une sauvegarde d'avant garde son fusil, son Fishodex, ses trois plus belles prises, et le reste est payé.
func old_save(game) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("bag", "sardine", 4)
	cfg.set_value("bag", "crabe", 1)
	cfg.set_value("game", "scales", 1000)
	cfg.set_value("game", "level", 10)
	cfg.set_value("village", "sizes", {"sardine": [100, 100, 100, 100], "crabe": [100]})
	cfg.set_value("village", "best", {"sardine": 120, "crabe": 100})
	cfg.set_value("village", "stops", {"boutique": true})
	cfg.set_value("village", "ds_chosen", true)
	cfg.set_value("village", "ds_level", 3)
	var usual: String = game.profile
	game.profile = usual + ".vieux"
	cfg.save(game.profile)
	game.load_profile()
	assert(game.arms == {"lance": 1, "fusil": 7} and game.weapon == "fusil")
	assert(game.bag.size() == 3 and game.bag[0].id == "crabe" and game.scales == 1000 + 2 * 70 and game.notice != "")
	assert(game.best.sardine == 42 and game.unlocked.count(true) == 2 and game.discovered.has(5))
	# L'ancien niveau 3 faisait des pixels de 4 ; tous les niveaux de la jauge se retrouvent.
	var ds = root.get_node("DSScreen")
	assert(is_equal_approx(game.ds_size, 4.0))
	for level in range(ds.coarsest(), -1, -1):
		ds.choose(level)
		assert(ds.current() == level)
	# Le bouton des réglages coupe le filtre, puis lui rend sa taille.
	ds.choose(1)
	ds.toggle()
	assert(ds.current() == 0)
	ds.toggle()
	assert(ds.current() == 1)
	ds.toggle()
	# Une fois enregistrée, elle ne se convertit pas une seconde fois.
	game.save()
	game.load_profile()
	assert(game.scales == 1140 and game.best.sardine == 42 and game.arms.fusil == 7 and game.ds_size == 0.0)
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(game.profile + suffix)
	game.profile = usual
	game.notice = ""
	game.load_profile()
	signed += 1
	print("Ancienne sauvegarde OK")


## Le volcan : ??? tant qu'on n'y a pas trouvé d'arrêt de FishoBus, même en y entrant.
func discovery(w, game) -> void:
	var stops: Dictionary = game.stops
	game.stops = {}
	assert(game.lake_name(4) == "La Marinade" and game.lake_name(1) == "???")
	# Une ancienne sauvegarde, où l'on n'avait fait qu'entrer.
	game.discovered = {1: false}
	game.save()
	game.load_profile()
	assert(game.discovered.is_empty() and game.lake_name(1) == "???")
	game.stops = {"volcan": true}
	game.save()
	game.load_profile()
	assert(game.discovered == {1: true, 7: true, 8: true} and game.lake_name(1) == "La Grande Friture")
	game.stops = stops
	signed += 1
	print("Découverte des lacs OK")


## Mode photo pris en plein saut : tout se fige, le lapin s'assoit par terre, et tout revient ensuite.
func photo(w: Node) -> void:
	var player = w.player
	player.global_position.y += 3.0
	var before: Transform3D = player.model.transform
	var eye: Camera3D = w.get_viewport().get_camera_3d()
	var code = load("res://scripts/photo_mode.gd")
	assert(code.allowed(w))
	var mode = code.open(w)
	assert(paused and Engine.time_scale == 0.0 and not w.hud.visible and not code.allowed(w))
	mode._next_pose(2)
	for i in 90:
		await process_frame
	var under: float = player.model.global_position.y - player._model_base_y + 0.34
	assert(absf(under - mode._floor()) < 0.05 and player.global_position.y - mode._floor() > 2.0)
	mode._next_filter(-1)
	assert(mode.filter == mode.FILTERS.size() - 1)
	mode.close()
	# Tout de suite : à l'image suivante, le lapin recommence à tomber.
	assert(player.model.transform.is_equal_approx(before) and w.get_viewport().get_camera_3d() == eye)
	await process_frame
	assert(not paused and Engine.time_scale == 1.0 and w.hud.visible and not w.has_node("PhotoMode"))
	print("Mode photo OK")


## Réglages et triches reviennent à la partie suivante ; « speed reset » remet la vitesse normale.
func kept(w, game) -> void:
	var console = w.get_node("CheatConsole")
	console._run("speed")
	console._run("model shopkeeper")
	console._run("time 18.5")
	assert(w.player._skin == "shopkeeper")
	game.speed_cap = true
	game.skin = "rabbit"
	game.load_profile()
	assert(not game.speed_cap and game.skin == "shopkeeper" and absf(game.time_of_day - 18.5) < 0.1)
	# Un lapin tout neuf reprend le modèle choisi.
	var other = load("res://scenes/player.tscn").instantiate()
	w.add_child(other)
	assert(other._skin == "shopkeeper")
	other.free()
	w.player.velocity = Vector3(40, 0, 0)
	console._run("speed reset")
	console._run("model rabbit")
	assert(w.player.velocity.x == 0.0 and w.player._skin == "rabbit")
	assert(console._matches("speed ") == ["speed reset"] and console._matches("weather r") == ["weather rain"])
	game.load_profile()
	assert(game.speed_cap and game.skin == "rabbit")
	# Un réglage est enregistré sans attendre la fermeture de la page.
	var book = load("res://scripts/logbook.gd").new()
	w.hud.add_child(book)
	book.open("settings")
	book._toggle("motion")
	await create_timer(0.7).timeout
	game.motion = true
	game.load_profile()
	assert(not game.motion)
	book._toggle("motion")
	book._close()
	await process_frame
	signed += 1
	print("Réglages et triches gardés OK")


## Trois parties : une place libre commence une nouvelle histoire, effacer demande d'abord, et les réglages suivent le joueur.
func anew(game) -> void:
	game.speed_cap = false
	game.music = 40
	game.bindings["interact"] = KEY_P
	game.cat_gun = true
	game.pending = {"id": "", "lake": 0}
	game.shop_gift = true
	game.items.disquette_1 = true
	game.save()
	# Le chat du fusil se rééquipe à chaque lancement.
	var kept_file := ConfigFile.new()
	assert(kept_file.load(game.profile) == OK and not kept_file.has_section_key("village", "cat_gun"))
	change_scene_to_file("res://scenes/main_menu.tscn")
	await create_timer(0.1).timeout
	await until(func(): return current_scene and current_scene.ready_to_play and not root.get_node("Transition").busy, 10.0)
	var menu = current_scene
	var first: String = game.profile
	assert(game.started() and game.slot() == 0 and game.peek(0).hero == game.hero and game.peek(1).is_empty() and game.peek(2).is_empty())
	menu._show_menu(true)
	menu.play.pressed.emit()
	var card := func(called: String) -> Button: return menu.saves._sheet.get_node(called)
	assert(not menu.choices.visible and card.call("Partie1").has_focus() and not menu.saves._sheet.has_node("Effacer2"))
	# Effacer demande, et « La garder » est choisi d'avance.
	card.call("Effacer1").pressed.emit()
	assert(card.call("Garder").has_focus())
	card.call("Garder").pressed.emit()
	assert(game.scales == 500 and game.arms.has("fusil"))
	# Une autre place : la première partie n'y perd rien, et ses réglages suivent.
	card.call("Partie2").pressed.emit()
	assert(card.call("Ici").has_focus())
	menu.saves.back_up()
	assert(card.call("Partie2").has_focus())
	game.open_slot(1)
	assert(game.profile != first and not game.started() and game.scales == 100 and game.music == 40 and game.bindings.get("interact") == KEY_P)
	assert(game.peek(0).scales == 500 and game.peek(1).is_empty())
	game.scales = 777
	game.music = 55
	game.save()
	assert(game.peek(1).scales == 777)
	game.open_slot(0)
	assert(game.profile == first and game.scales == 500 and game.arms.has("fusil") and game.music == 55)
	game.music = 40
	game.erase_slot(1)
	assert(game.profile == first and game.peek(1).is_empty() and game.scales == 500)
	for end in ["_2.cfg", "_2.cfg.bak", "_slot.cfg"]:
		DirAccess.remove_absolute(first.trim_suffix(".cfg") + end)
	# Effacée pour de bon, la première redevient une place libre.
	menu.saves._slots(0)
	card.call("Effacer1").pressed.emit()
	card.call("Effacer").pressed.emit()
	assert(game.peek(0).is_empty() and not menu.saves._sheet.has_node("Effacer1"))
	card.call("Partie1").pressed.emit()
	card.call("Ici").pressed.emit()
	await until(func(): return menu.active and not root.get_node("Transition").busy, 20.0)
	# Passer l'histoire mène au choix du lapin, que rien ne saute.
	menu.world.get_node("Intro").skip()
	var screen := func() -> Node: return menu.world.get_node("Intro").ui.find_children("*", "HeroPick", true, false).pop_back()
	await until(func(): return screen.call() != null, 10.0)
	assert(not menu.world.get_node("Intro")._halt.skip.is_valid())
	screen.call()._picks[0] = 3
	screen.call()._go.pressed.emit()
	await until(func(): return not menu.world.has_node("Intro") and not root.get_node("Transition").busy, 10.0)
	assert(game.hero == "moutarde")
	# Une fois à l'écran, puis une fois relu depuis le fichier.
	for again in 2:
		assert(not menu.world.preview and game.scales == 100 and game.baits == {"ver": 5} and game.catches == 0)
		assert(game.arms.is_empty() and game.weapon == "" and game.bag.is_empty() and game.bag_slots == 3 and game.luck == 0)
		assert(game.day == 1 and absf(game.time_of_day - 9.0) < 0.1 and game.unlocked.count(true) == 0 and game.fresh.is_empty())
		assert(game.stops.is_empty() and game.zones.is_empty() and game.discovered.is_empty() and game.curios.is_empty() and game.pending.is_empty())
		assert(not game.tutorial_done and not game.ending_seen and not game.shop_gift and not game.cat_gun)
		assert(not game.speed_cap and game.music == 40 and game.bindings.get("interact") == KEY_P)
		game.load_profile()
	# On se réveille au terrier ; la porte donne sur le pré.
	assert(menu.world.interior.name == "Den" and not menu.world.hud.visible)
	await menu.world.leave_room()
	assert(not menu.world.interior and menu.world.hud.visible and menu.world.player.global_position.distance_to(menu.world.burrow.doorstep()) < 1.0)
	signed += 1
	print("Nouvelle partie OK")


## Essai de pêche sur place : tirage, tir trop tôt, feinte, fil cassé, prise ; et rien n'est dépensé.
func trial(w, game) -> void:
	var db = root.get_node("FishDB")
	var tins = load("res://scripts/baits.gd")
	var hunt = load("res://scripts/fishing/bait_hunt.gd")
	var weapons = load("res://scripts/weapons.gd")
	var before := [game.scales, game.bag, game.bag_slots, game.baits, game.bait]
	# Les appâts : achetés, gardés par la sauvegarde, et les miettes ne s'achètent pas.
	game.baits = {}
	game.scales = 340
	game.buy("maki")
	assert(game.scales == 40 and game.baits == {"maki": 5} and game.bait == "maki" and game.cost(tins.FREE) == -1)
	game.buy("etoile")
	assert(game.scales == 40 and not tins.owned("etoile"))
	game.save()
	game.baits = {}
	game.load_profile()
	assert(game.baits == {"maki": 5} and game.bait == "maki")
	# Le petit menu : la touche l'ouvre et met en pause, un chiffre choisit, ce qu'on n'a pas se refuse.
	key("bait")
	await process_frame
	var menu = w.hud.get_child(-1)
	assert(paused and menu is CanvasLayer)
	menu._pick("etoile")
	assert(game.bait == "maki" and paused)
	menu._pick(tins.FREE)
	await process_frame
	assert(game.bait == tins.FREE and not paused and not is_instance_valid(menu))
	# Chaque appât payant attire au moins autant que le précédent, de jour et sans pluie.
	var worth: Array = tins.LIST.keys().map(func(id): return tins.LIST[id].luck)
	for i in range(1, worth.size()):
		assert(worth[i] > worth[i - 1])
	game.baits = {"ver": 1}
	game.bait = "ver"
	game.bag = []
	game.bag_slots = 3
	# Sac plein : on ne pêche plus.
	game.bag = [{"id": "sardine", "cm": 10, "mut": 0}, {"id": "crabe", "cm": 30, "mut": 0}, {"id": "crabe", "cm": 30, "mut": 0}]
	game.fishing_taught = true
	w.start_fishing(4)
	assert(not w.fishing)
	game.bag = [{"id": "crabe", "cm": 30, "mut": 0}]
	w.start_fishing(4)
	var h = w.get_child(-1)
	assert(h.get_script() == hunt)
	var found := [0, 0, 0, 0, 0]
	for i in 200000:
		found[hunt.roll("ver")] += 1
	print("Tirage au ver sur 200 000 : ", found)
	assert(found[4] > 300 and found[4] < 520 * (1.0 + 0.1 * game.luck) and found[0] > 90000)
	for i in 500:
		assert(hunt.roll("etoile") >= 2)
	for lake: int in db.LAKES:
		h.lake = lake
		for r in 5:
			assert(db.get_fish(h._species(r)).name != "")
	# Au volcan, une croûte d'un quart de sa vie, en plus : elle part d'abord, et ce qui dépasse va au poisson.
	h.rank = 3
	for hot: Array in [[1, true], [7, true], [8, true], [10, true], [0, false], [4, false]]:
		h.lake = hot[0]
		assert(h._hot() == hot[1])
	h.lake = 1
	h.hp = h._full()
	h.crust = h._full() * h.CRUST
	h._hit(false, h.crust / 2.0 / (h.arm.dmg * (game.FLAME_BOOST if h.kit.flame else 1.0)))
	assert(h.hp == h._full() and is_equal_approx(h.crust, h._full() * h.CRUST / 2.0))
	h._hit(false, h.crust * 1.5 / (h.arm.dmg * (game.FLAME_BOOST if h.kit.flame else 1.0)))
	assert(h.crust == 0.0 and h.hp < h._full() and h.hp > h._full() * 0.9)
	h.lake = 4
	hunt.forced = 3
	await until(func(): return h.step == h.Step.AIM, 5.0)
	h._cast(h._landing(Vector2(640, 330)))
	assert(game.baits.is_empty() and game.bait == tins.FREE and h.used == "ver")
	await until(func(): return h.step == h.Step.LEAP, 20.0)
	assert(h._shoal.size() <= 3)
	h._fire(h._screen(h._body.global_position))
	assert(h.tries == 0 and h.hp == h.RANKS[3].hp)
	# Une feinte laissée passer ne coûte rien ; un second raté, et il file.
	h._fired = false
	h.feint = true
	h.hops = 1
	h._fall()
	assert(h.tries == 0)
	h._fired = false
	h.feint = true
	h._fire(h._screen(h._body.global_position))
	assert(h.tries == -1)
	h._fall()
	assert(h.step == h.Step.HAUL)
	await until(func(): return h.step == h.Step.AIM, 6.0)
	h._cast(h._landing(Vector2(640, 330)))
	await until(func(): return h.step == h.Step.LEAP, 20.0)
	# Chaque touche use sa vie selon l'arme ; un tir parfait ne rend pas d'essai.
	h.tries = 0
	h._hit(true)
	assert(h.tries == 0 and is_equal_approx(h.hp, h.RANKS[3].hp - h.arm.dmg * h.arm.crit))
	assert(weapons.stats("lance", 1).dmg * 3.0 < weapons.stats("fusil", 1).dmg)
	await finish(h)
	var prize: Dictionary = h.fish
	await until(func(): return h._card._told, 6.0)
	h._card.press()
	await until(func(): return h.step == h.Step.AIM, 5.0)
	assert(game.bag.size() == 2 and game.bag[1] == prize and game.pending.is_empty())
	assert(game.unlocked[db.index_of(prize.id)])
	# La prise qui remplit le sac met fin à la partie.
	hunt.forced = 0
	h._cast(h._landing(Vector2(640, 330)))
	await until(func(): return h.step == h.Step.LEAP, 20.0)
	await finish(h)
	await until(func(): return h._card._told, 6.0)
	h._card.press()
	hunt.forced = -1
	await until(func(): return not w.fishing, 5.0)
	assert(game.bag.size() == 3)
	game.scales = before[0]
	game.bag = before[1]
	game.bag_slots = before[2]
	game.baits = before[3]
	game.bait = before[4]


## Dernier coup au but, au sommet du bond.
func finish(h) -> void:
	h._fired = false
	h.feint = false
	h.hp = 1.0
	h._clock = h._beat
	h._face(h._body, h._arc(0.5), Vector2.RIGHT, h._long)
	h._fire(h._screen(h._body.global_position))
	await until(func(): return h.step == h.Step.PRIZE, 5.0)


func run() -> void:
	var game = root.get_node("Game")
	await process_frame
	game.profile = "user://test_lake_%d.cfg" % Time.get_ticks_usec()
	game.load_profile()
	assert(game.arms.is_empty() and game.weapon == "")
	# La lance du marchand : le début guidé est joué par story_run.
	game.give_lance()
	game.shop_gift = true
	game.items = {"disquette_1": 1}
	game.save()
	var part: String = (OS.get_cmdline_user_args() + PackedStringArray([""]))[0]
	if part != "b":
		arsenal(game, root.get_node("FishDB"))
		old_save(game)
		satchel(game)
	change_scene_to_file("res://scenes/main_menu.tscn")
	await create_timer(0.1).timeout
	await until(func(): return current_scene and current_scene.ready_to_play and not root.get_node("Transition").busy, 10.0)
	var menu = current_scene
	await menu.launch(game.slot())
	var w = menu.world
	# Une partie déjà commencée reprend dehors.
	assert(not w.interior and w.hud.visible)
	# On entend depuis la tête du lapin dès que sa caméra filme.
	await process_frame
	await process_frame
	assert(w.player.camera.current and w.player.ears.is_current())
	key("pause")
	assert(paused)
	key("pause")
	assert(not paused)
	for page in ["map","fishodex","bag"]:
		key(page)
		await process_frame
		assert(paused)
		key(page)
		await process_frame
		assert(not paused)
	# Les arrêts sont connus d'avance : sinon le Fishobus viendrait pendant les autres essais.
	assert(game.stops.is_empty())
	game.zones = {"volcan": true, "glace": true, "ruche": true, "desert": true, "mine": true}
	for stop in w.bus_stops:
		game.stops[stop.id] = true
	if part != "b":
		await discovery(w, game)
		volcano(w)
		await shores(w, game)
		await splashes(w)
		await fences(w)
		await bridge(w)
		await obstacles(w)
		if part == "a":
			closing(game, 10)
			return
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 1.5
	var idx := AudioServer.get_bus_index("Effects")
	AudioServer.add_bus_effect(idx,capture)
	# Sans prise, le marchand donne ses deux conseils au lieu d'une phrase de commerçant.
	game.catches = 0
	w.hud.talk()
	await create_timer(0.7).timeout
	var talk = root.get_node("Dialogue")
	assert(talk.active and talk.speaker() == "Le marchand" and talk._text.visible_characters > 0)
	var peak := 0.0
	for frame in capture.get_buffer(capture.get_frames_available()):
		peak = maxf(peak,absf(frame.x))
	print("Voix, crête mesurée : ", peak)
	assert(peak > 0.001 and peak < 1.0)
	AudioServer.remove_bus_effect(idx,0)
	# Comme avec Lionel : une bulle, puis deux réponses ; la première ouvre la boutique.
	assert(not is_instance_valid(w.hud.book))
	await until(func(): return talk._choosing, 8.0)
	assert(talk._choice_buttons.size() == 2 and not w.player.controls_enabled)
	talk._choice_buttons[0].pressed.emit()
	await process_frame
	await process_frame
	assert(w.hud.book.page == "shop" and w.player.controls_enabled)
	# E finit la bulle, puis passe à la suivante.
	talk.say("FishoBus", ["Première bulle.", "Deuxième bulle."])
	for i in 2:
		assert(talk.active and talk._line == i and talk._text.visible_characters == 0)
		key("interact")
		assert(talk.active and talk._line == i and talk._text.visible_characters == talk._text.text.length())
		key("interact")
	assert(not talk.active)
	key("pause")
	await process_frame
	assert(not paused)
	game.sell()
	game.arms.fusil = 3
	game.weapon = "fusil"
	game.catches = 0
	game.records = {}
	game.scales = 3500
	# Une prise réservée survit à un départ en pleine pêche : elle attend au retour.
	var prey_index := 8
	game.reserve(prey_index, 4, 2.0, 2)
	assert(not game.pending.is_empty() and game.catches == 0)
	game.load_profile()
	assert(game.pending_index() == prey_index and game.scales == 3500)
	w.hud.present_catch()
	await until(func(): return paused and w.hud.book.collect.visible, 6.0)
	await w.hud.book.press()
	await process_frame
	assert(not paused and game.scales == 3500 and game.lake_count(4) == 1)
	game.collect()
	assert(game.catches == 1 and game.bag.size() == 1 and game.bag[0].mut == 2)
	assert(game.bag[0].cm == 2 * root.get_node("FishDB").get_fish(prey_index).cm)
	# Le lapin porte la prise, à la taille annoncée, et la range.
	game.hold(0)
	await process_frame
	assert(w.player._load != null)
	game.hold(0)
	await process_frame
	# Sac plein : on ne pêche plus, on vend ou on relâche d'abord.
	while not game.bag_full():
		game.add_fish(0, -1, 70)
	await w.start_fishing(4)
	assert(not w.fishing)
	# Une espèce n'est nouvelle qu'une fois, même relue du fichier, et plus du tout quand on a regardé le Fishodex.
	game.fresh.clear()
	game.unlocked[7] = false
	for i in 2:
		game.add_fish(7, -1, 30)
	game.load_profile()
	assert(game.fresh == ["moule"])
	w.hud.open_book("bag")
	w.hud.book._close()
	await process_frame
	assert(game.fresh == ["moule"])
	w.hud.open_book("dex")
	assert(w.hud.book.selected == 7)
	# Un clic sur la fiche enlève l'étiquette ; les quêtes et la carte sont dans le même carnet.
	w.hud.book._select(7)
	assert(game.fresh.is_empty())
	for tab in ["quests", "map", "dex"]:
		w.hud.book._show(tab)
		await process_frame
	w.hud.book._close()
	await process_frame
	assert(game.fresh.is_empty() and not paused)
	game.sell()
	game.upgrade("fusil")
	var balance: int = game.scales
	game.scales = 0
	game.load_profile()
	assert(game.scales == balance and game.arms.fusil == 4)
	assert(game.pending.is_empty() and game.bag.is_empty())
	for i in [0,4,22]:
		game.reserve(i,5,1.0,0)
		w.hud.present_catch()
		await until(func(): return w.hud.book.collect.visible, 4.0)
		await w.hud.book.press()
		await process_frame
	var here: Vector3 = w.player.global_position
	w.hud.route(5)
	await process_frame
	assert(w.hud.pin.lake == 5 and here.distance_to(w.player.global_position) < .3)
	w.player.arrive(w.casino.global_position+Vector3.BACK*2.7+Vector3.UP*.38,w.casino.global_position)
	for i in 18:
		await physics_frame
	here = w.player.global_position
	assert(w._current_interactable()==w.casino)
	await w._enter_casino()
	assert(w.interior and not w.hud.visible)
	w.player.arrive(w.interior.to_global(w.interior.seats[0]),w.interior.global_position+Vector3.FORWARD*5.)
	for i in 12:
		await physics_frame
	key("interact")
	await process_frame
	var machine = w._casino_screen
	assert(machine)
	seed(12345)
	var wins := 0
	var triples := 0
	var gross := 0
	for i in 100000:
		machine._result = machine.draw_result()
		var payout: int = machine._payout()
		assert(payout in [0,15,40])
		wins += int(payout > 10)
		triples += int(payout == 40)
		gross += payout
	print("Casino sur 100 000 tours : ", wins," gains, dont ",triples," trios. Retour ",gross/10000.,"%")
	assert(absi(wins-50000)<700 and absi(triples-10000)<500)
	balance = game.scales
	await machine.spin()
	assert(game.scales == balance-10+machine._payout())
	machine.close()
	await process_frame
	await w.leave_room()
	assert(not w.interior and here.distance_to(w.player.global_position)<.45)
	w.player.arrive(w.bus_stops[0].arrival_point(), w.bus_stops[0].global_position)
	for i in 18:
		await physics_frame
	assert(w._current_interactable()==w.bus_stops[0])
	game.stops.erase("volcan")
	key("interact")
	await create_timer(3.4).timeout
	var bus = w.get_child(-1)
	assert(bus.position.y < 1.6 and bus._speed < 0.5) # venu par le sol, à l'arrêt
	await talk_through(w, func(): return bus.get_child(-1) is CanvasLayer)
	var page = bus.get_child(-1).get_child(0)
	assert(page.page == "bus" and page.bus_here == w.bus_stops[0])
	# Tous connus sauf un, dont celui où l'on est : un bouton sur la carte et un dans la liste.
	assert(page.find_children("*", "Button", true, false).filter(func(b): return not b.disabled).size() == 1 + 2 * (w.bus_stops.size() - 2))
	page._board(w.bus_stops[2])
	await until(func(): return not w.travelling, 16.0)
	assert(w.player.global_position.distance_to(w.bus_stops[2].arrival_point())<1.)
	print("Trajet FishoBus OK")
	game.discovered = {}
	# Approcher d'un arrêt inconnu suffit à faire venir le bus, qui raconte les environs.
	var hill = w.bus_stops[1]
	w.player.arrive(hill.arrival_point(), hill.global_position)
	await until(func(): return w.travelling, 2.0)
	assert(game.stops.has("volcan"))
	await talk_through(w, func(): return not w.travelling)
	# Le bus reparti, le village souhaite la bienvenue, une seule fois.
	var host = w.get_node("Scarabienvenue")
	var dialog = root.get_node("Dialogue")
	await until(func(): return host._talking, 3.0)
	while host._talking:
		if dialog._choosing:
			dialog._choice_buttons[-1].pressed.emit()
		elif dialog.active:
			key("interact")
		await create_timer(0.1).timeout
	assert(game.greeted and w.player.controls_enabled)
	await process_frame
	assert(w.player.camera.current and w.hud.visible)
	assert(game.lake_name(1) == "La Grande Friture" and game.lake_name(6) == "???")
	print("Découverte d'un arrêt et de son lac OK")
	var orchard = load("res://scripts/orchard.gd").new()
	w.add_child(orchard)
	balance = game.scales
	orchard.scatter(w,w.player.spawn_point)
	await create_timer(.76).timeout
	assert(game.scales == balance)
	w.player.arrive(orchard.drops[0].global_position,w.SHOP_POS)
	await create_timer(.3).timeout
	assert(game.scales > balance)
	w.swarm = load("res://scripts/orchard.gd").new()
	w.add_child(w.swarm)
	w.swarm.chase(w,w.player.global_position)
	await create_timer(3.9).timeout
	assert(not w.swarm and w.player.global_position.distance_to(w.player.spawn_point)<1.)
	print("Ramassage et K.-O. OK")
	await kept(w, game)
	await photo(w)
	game.shaken_today["test"] = true
	game.picked_today["test"] = true
	var day: int = game.day
	game.time_of_day = 23.99999
	await process_frame
	await process_frame
	assert(game.day == day+1 and game.shaken_today.is_empty() and game.picked_today.is_empty())
	game.scales = 1000
	game.weapon = "lance"
	await trial(w, game)
	game.buy("luck")
	game.load_profile()
	assert(game.scales == 500 and game.luck == 1)
	print("Minuit, achats et sauvegarde OK")
	await anew(game)
	closing(game, 12 if part == "" else 2)


func closing(game, parts: int) -> void:
	for suffix in ["",".bak"]:
		DirAccess.remove_absolute(game.profile + suffix)
	assert(signed == parts, str(signed))
	print("LAKE RUN OK")
	root.get_node("Music").quit_game()
