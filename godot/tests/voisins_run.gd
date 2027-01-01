extends SceneTree
## godot --headless --script res://tests/voisins_run.gd
## Le village des lapins : les terriers ne touchent ni arbre ni chemin, on atteint chaque porte, et Papy arrose,
## change de place, répond, puis se remet à arroser.

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var game = root.get_node("Game")
	var talk = root.get_node("Dialogue")
	await process_frame
	game.profile = "user://test_voisins_%d.cfg" % Time.get_ticks_usec()
	game.load_profile()
	game.tutorial_done = true
	game.shop_gift = true
	game.catches = 3
	game.arms = {"lance": 1}
	game.weapon = "lance"
	change_scene_to_file("res://scenes/main_menu.tscn")
	while not (current_scene and current_scene.ready_to_play and not root.get_node("Transition").busy):
		await process_frame
	await current_scene.launch(game.slot())
	var w = current_scene.world
	var place = w.get_node("Hameau")
	var trails = load("res://scripts/trails.gd")
	assert(w.burrow.find_children("*", "PineTree", true, false).is_empty())
	for who: String in place.HOMES:
		var home: Array = place.HOMES[who]
		var spot: Vector2 = home[0]
		for a in 24:
			var rim: Vector2 = spot + Vector2.from_angle(TAU * a / 24.0) * 5.4 * home[2].x
			assert(trails.worn(rim.x, rim.y) < 0.2, "%s mord sur un chemin" % who)
			assert(absf(w.ground_height(rim.x, rim.y) - w.ground_height(spot.x, spot.y)) < 0.5, "%s est en pente" % who)
		for woods in ["Groves", "Trees", "Semis/Sapins"]:
			for tree: Node3D in w.get_node(woods).get_children():
				var gap: float = Vector2(tree.global_position.x, tree.global_position.z).distance_to(spot)
				assert(gap > 5.4 * home[2].x + 0.8, "%s touche un sapin (%.1f m)" % [who, gap])
	# On bute sur chaque colline, la nôtre comprise, de tous les côtés ; de dedans, on en sort.
	var space: PhysicsDirectSpaceState3D = w.get_world_3d().direct_space_state
	var hills: Array = place.HOMES.values().map(func(one): return [one[0], one[2].x])
	hills.append([Vector2(-54.5, -19.6), 1.0])
	for hill: Array in hills:
		var heart := Vector3(hill[0].x, 0.9, hill[0].y)
		for a in 16:
			var ray := PhysicsRayQueryParameters3D.create(heart + Vector3(cos(TAU * a / 16), 0, sin(TAU * a / 16)) * 9.0, heart, 1 << 4, [w.player.get_rid()])
			var hit := space.intersect_ray(ray)
			assert(hit and hit.position.distance_to(heart) > 2.0 and hit.position.distance_to(heart) < 8.9, "on traverse le terrier en %s" % hill[0])
	# Chaque porte répond, et rend la main.
	for who: String in ["gibelotte", "lardon", "echalote"]:
		var door: Node3D = place.get_node(who + "/Door")
		w.player.arrive(door.global_position + door.global_basis.z * 0.9 + Vector3.UP * 0.3, door.global_position)
		for i in 20:
			await physics_frame
		assert(door.player_inside(), who)
		assert(w.player.global_position.y < w.ground_height(w.player.global_position.x, w.player.global_position.z) + 0.5, "%s : coincé" % who)
		door.interact(w.player)
		var bubbles := 0
		var end := Time.get_ticks_msec() + 5000
		while not talk.active:
			assert(Time.get_ticks_msec() < end, who + " ne répond pas")
			await process_frame
		while talk.active or not w.player.controls_enabled:
			bubbles += 1
			assert(bubbles < 900, who)
			if talk.active:
				talk._next()
			await process_frame
		print(who, " : ", bubbles)
	# Papy.
	var papy = place.get_node("papy/Papy")
	var hand: float = papy._pour
	assert(hand == 1.0 and papy._water.emitting)
	w.player.arrive(Vector3(-54.5, 0.3, -13), Vector3.ZERO)
	var from: Vector3 = papy.position
	papy._rest = 0.0
	var walked := false
	for i in 900:
		await process_frame
		walked = walked or papy._anim.current_animation == "walk"
		if walked and papy._anim.current_animation == "reste" and papy._pour == 1.0:
			break
	print("papy marche : ", walked)
	assert(walked and papy.position.distance_to(from) > 0.8 and papy._water.emitting, "il ne change pas de place")
	w.player.arrive(papy.global_position + papy.global_basis * Vector3(0, 0.3, -3.6), papy.global_position)
	for i in 20:
		await physics_frame
	assert(papy.get_node("Talk").player_inside(), "on ne peut pas lui parler de l'autre côté du potager")
	papy.talk_to()
	var asked := [0, 1, 2, 3]
	for i in 3000:
		if not papy._talking:
			break
		if talk._choosing:
			talk._choice_buttons[asked.pop_front()].pressed.emit()
		elif talk.active and not talk._asking:
			talk._next()
		await process_frame
	assert(asked.is_empty(), "questions jamais posées : %s" % [asked])
	assert(not papy._talking and w.player.controls_enabled)
	for i in 120:
		await process_frame
	assert(papy._water.emitting, "il a oublié d'arroser")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile))
	print("VOISINS RUN OK")
	quit()

