extends "res://tests/quest_run.gd"
## godot --headless --script res://tests/murs_run.gd -- portes 0 6   (« bords » : tout le tour, et des sauts partout ; « muraille » : ni trou ni sapin dedans)
## Aucune zone fermée ne se laisse entrer, ni à pied, ni en sautant, ni de très haut ; ouverte, on passe sous ses arches.


func closed(at: Vector3) -> bool:
	# Le Désert n'a pas de mur : on y cuit (sand).
	return Pays.ward(at.x, at.z) != Pays.DESERT and not game.zone_open(Pays.ward(at.x, at.z))


## La capsule du lapin, poussée à travers chaque morceau de mur, de tout près du sol jusqu'au-dessus des nuages.
func rim() -> void:
	var state: PhysicsDirectSpaceState3D = w.get_world_3d().direct_space_state
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = CapsuleShape3D.new()
	probe.shape.radius = 0.35
	probe.shape.height = 1.55
	probe.collision_mask = 1 << 4
	var tried := 0
	for x in range(Pays.FROM.x + 8, Pays.TO.x - 8, 2):
		for z in range(Pays.FROM.y + 8, Pays.TO.y - 8, 2):
			var here := Pays.ward(x, z)
			for way: Vector2 in [Vector2(6, 0), Vector2(0, 6)]:
				var there := Pays.ward(x + way.x, z + way.y)
				if here == there or Pays.DESERT in [here, there] and not [Pays.RUCHE, Pays.MINE].any(func(one): return one in [here, there]) or here == Pays.MER and there == Pays.CENTRE or here == Pays.CENTRE and there == Pays.MER:
					continue
				for high: float in [1.0, 14.0, 45.0, 110.0]:
					probe.transform.origin = Vector3(x, maxf(Pays.height(x, z), 0.0) + high if high < 100.0 else high, z)
					probe.motion = Vector3(way.x, 0, way.y)
					tried += 1
					assert(state.cast_motion(probe)[0] < 1.0 or not state.intersect_shape(probe, 1).is_empty(), "trou en (%d, %d), à %d m, de %s vers %s" % [x, z, high, Pays.NAMES[here], Pays.NAMES[there]])
	print("Bords OK : %d essais" % tried)


## Il fonce sur les murs du centre en enchaînant les sauts, au plus vite, dans tous les sens.
func charges() -> void:
	game.speed_cap = false
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var spots := []
	while spots.size() < 60:
		var p := Vector2(dice.randf_range(-130, 100), dice.randf_range(-100, 150))
		var way := Vector2.from_angle(dice.randf() * TAU)
		var h: Variant = w.ground_height(p.x, p.y)
		if range(8).all(func(i): return Pays.ward(p.x + 2.0 * cos(i * PI / 4), p.y + 2.0 * sin(i * PI / 4)) == Pays.CENTRE) and h != null and h > 0.3 and range(4, 14).any(func(i): return Pays.ward(p.x + way.x * i, p.y + way.y * i) in range(1, 6)):
			spots.append([p, way])
	for spot: Array in spots:
		await put(spot[0].x, spot[0].y)
		var far := Vector3(spot[1].x, 0, spot[1].y)
		w.player.velocity = far * 40.0
		for frame in 90:
			var push := far.rotated(Vector3.UP, -w.player.pivot.global_basis.get_euler().y)
			for stick: Array in [["move_right", push.x], ["move_left", -push.x], ["move_back", push.z], ["move_forward", -push.z]]:
				if stick[1] > 0.0:
					Input.action_press(stick[0], stick[1])
				else:
					Input.action_release(stick[0])
			Input.action_press("jump")
			await physics_frame
			# Le long du mur, la case d'à côté peut déjà être celle de la zone : on en tolère une.
			var at: Vector3 = w.player.global_position
			assert(not closed(at) or not closed(at - far) or not closed(at + far.rotated(Vector3.UP, PI / 2)) or not closed(at - far.rotated(Vector3.UP, PI / 2)), "passé en %s depuis %s" % [at, spot[0]])
	for action in ["move_right", "move_left", "move_back", "move_forward", "jump"]:
		Input.action_release(action)
	game.speed_cap = true
	print("Sauts OK")


## Ce qui ne passe pas par les murs : le filet, le bus et la console.
func leaks() -> void:
	var console = w.get_node("CheatConsole")
	game.zones = {}
	await put(-16.0, 24.0)
	var home: Vector3 = w.player.global_position
	for spot: Vector2 in [Vector2(70, 92), Vector2(1, -80), Vector2(-160, -16), Vector2(8, 164)]:
		w.player.global_position = Vector3(spot.x, w.ground_height(spot.x, spot.y) + 0.5, spot.y)
		for i in 4:
			await physics_frame
		assert(w.player.global_position.distance_to(home) < 1.0, "le filet laisse passer en %s" % spot)
	for stop in w.bus_stops:
		game.stops[stop.id] = true
		assert(stop.known() == (stop.id == "boutique"), stop.id)
	console._run("open ruche")
	assert(game.zones == {"ruche": true} and w.bus_stops.filter(func(s): return s.known()).size() == 2)
	game.load_profile()
	assert(game.zones == {"ruche": true})
	console._run("close all")
	assert(game.zones.is_empty())
	console._run("open n'importe quoi")
	assert(game.zones.is_empty())
	console._run("open all")
	assert(game.zones.size() == 5 and w.bus_stops.all(func(s): return s.known()))
	# Refermée sous ses pattes, une zone le renvoie au village.
	await put(-160.0, -16.0)
	console._run("close ruche")
	for i in 4:
		await physics_frame
	assert(not closed(w.player.global_position))
	console._run("tp ruche")
	for i in 10:
		await physics_frame
	assert(game.zones.has("ruche") and Pays.ward(w.player.global_position.x, w.player.global_position.z) == Pays.RUCHE)
	print("Filet, bus et console OK")


## Sans bottes, le sable a raison du lapin ; avec, le premier pas ouvre la zone.
func sand() -> void:
	game.zones = {}
	await put(-87, 99)
	var home: Vector3 = w.player.global_position
	w.player.global_position = Vector3(-96, w.ground_height(-96, 116) + 0.2, 116)
	var oven = w.get_node("Frontieres")._oven
	await until(func(): return oven._heat.get(0, 0.0) > 0.4, 20.0, "la chaleur monte")
	assert(oven._sheets.has(0) and closed(home) == false)
	await until(func(): return oven._fallen.has(0), 20.0, "il tombe")
	await until(func(): return not oven._fallen.has(0), 20.0, "il se relève")
	assert(w.player.global_position.distance_to(home) < 1.5 and w.player.controls_enabled and oven._sheets.is_empty(), "%s" % w.player.global_position)
	game.items.bottes_cire = true
	w.player.global_position = Vector3(-96, w.ground_height(-96, 116) + 0.2, 116)
	await until(func(): return game.zones.has("desert"), 10.0, "les bottes ouvrent")
	assert(oven._heat.get(0, 0.0) < 0.2)
	game.items.erase("bottes_cire")
	print("Désert OK")


## Sous chaque arche : fermée, il bute ; ouverte, il passe.
func gates(from: int, to: int) -> void:
	for i in range(from, mini(to, Pays.GATES.size())):
		var at := Vector2(Pays.GATES[i].x, Pays.GATES[i].y)
		var ahead := (at - Pays.BEFORE[i]).normalized()
		var who := int(Pays.GATES[i].z) - 1
		var name_ := Pays.NAMES[who]
		var stops := [Vector3(at.x - ahead.x * 5.0, 0, at.y - ahead.y * 5.0), Vector3(at.x + ahead.x * 3.0, 0, at.y + ahead.y * 3.0)]
		game.zones = {Pays.NAMES[Pays.OUTSIDE[i]]: true}
		var part := 0.0 if who == Pays.DESERT else await hop(stops, false)
		assert(who == Pays.DESERT or part < 1.0 and Pays.ward(w.player.global_position.x, w.player.global_position.z) != who, "arche %d : %s est entré quand même" % [i, name_])
		game.zones[name_] = true
		assert(await hop(stops, false) == 1.0, "arche %d : %s ouverte, il reste coincé en %s" % [i, name_, w.player.global_position])
		print("Arche %d, vers %s : OK" % [i, name_])


## Les murailles du volcan et de la Ruche n'ont pas un trou d'un bout à l'autre, et aucun arbre ne pousse dedans, ni dans celle
## de la Banquise.
func rampart() -> void:
	var bad := []
	for who: String in ["volcan", "ruche", "glace"]:
		for path: String in ["Trees", "Groves", "Curios", "Semis/Sapins"]:
			for one: Node3D in w.get_node(path).get_children():
				var at := Vector2(one.global_position.x, one.global_position.z)
				var wide := 0.6 if path == "Curios" else 1.75 * one.scale.x
				for foot: Vector2 in w.get_node("Muraille_" + who).feet:
					if at.distance_to(foot) < wide + (1.0 if who == "glace" else 0.6):
						bad.append("%s (%.1f, %.1f) à %.2f m de la muraille %s" % [path, at.x, at.y, at.distance_to(foot), who])
						break
	for zone: int in Pays.WALLED:
		_holes(zone, bad)
	assert(bad.is_empty(), "\n".join(bad))
	print("Murailles OK : %d et %d colonnes" % [w.get_node("Muraille_volcan").feet.size(), w.get_node("Muraille_ruche").feet.size()])


## L'eau monte : de dehors, elle ne doit jamais arriver dans la zone. Proche d'une colonne, plein : 2 ; tout près : 1.
func _holes(zone: int, bad: Array) -> void:
	const CELL := 0.3
	var near := {}
	for foot: Vector2 in w.get_node("Muraille_" + Pays.NAMES[zone]).feet:
		var mid := Vector2i((foot / CELL).round())
		for x in range(-12, 13):
			for y in range(-12, 13):
				var id := mid + Vector2i(x, y)
				near[id] = maxi(near.get(id, 0), 2 if (Vector2(id) * CELL).distance_to(foot) < 0.55 else 1)
	for i in Pays.GATES.size():
		# Chargée ici : à la lecture de ce test, les autoloads dont elle a besoin n'existent pas encore.
		if load("res://scripts/muraille.gd")._ours(i, zone):
			var gate := Vector2(Pays.GATES[i].x, Pays.GATES[i].y)
			var way := (gate - Pays.BEFORE[i]).angle()
			var front: float = -Bourgs.mesh(Bourgs.arch(i)).get_aabb().position.z
			for x in range(-12, 13):
				for y in range(-14, 15):
					var id := Vector2i(((gate + Vector2(x, y).rotated(way) * CELL) / CELL).round())
					var q := (Vector2(id) * CELL - gate).rotated(-way)
					if q.x > -front - CELL and q.x < 0.5 and absf(q.y) < 3.7:
						near[id] = 2
	var from := {}
	var todo: Array[Vector2i] = []
	const AROUND: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
	for id: Vector2i in near:
		if near[id] == 1 and not Pays.ward(id.x * CELL, id.y * CELL) in [zone, Pays.MER] and AROUND.any(func(d): return not near.has(id + d)):
			from[id] = id
			todo.append(id)
	while todo:
		var id: Vector2i = todo.pop_back()
		for d in AROUND:
			var next := id + d
			if near.get(next, 0) == 1 and not from.has(next) and Pays.ward(next.x * CELL, next.y * CELL) != Pays.MER:
				from[next] = id
				todo.append(next)
			elif not near.has(next) and Pays.ward(id.x * CELL, id.y * CELL) == zone:
				# On remonte jusqu'à l'endroit où l'on est entré.
				while Pays.ward(id.x * CELL, id.y * CELL) == zone and from[id] != id:
					id = from[id]
				var hole := "trou dans %s vers %s" % [Pays.NAMES[zone], (Vector2(id) * CELL).snappedf(1.0)]
				if not hole in bad:
					bad.append(hole)
				break


func run() -> void:
	await enter()
	# Huit fois plus vite, avec des pas de physique inchangés.
	Engine.time_scale = 8.0
	Engine.physics_ticks_per_second = 480
	Engine.max_physics_steps_per_frame = 64
	game.zones = {}
	for i in 3:
		await physics_frame
	var args := OS.get_cmdline_user_args()
	if "portes" in args:
		await gates(int(args[1]), int(args[2]))
	elif "muraille" in args:
		rampart()
	elif "sable" in args:
		await sand()
	else:
		rim()
		await leaks()
		game.zones = {}
		await charges()
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(game.profile + suffix)
	print("MURS RUN OK")
	root.get_node("Music").quit_game()
