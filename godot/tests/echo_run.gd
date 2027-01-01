extends SceneTree
## godot --headless --script res://tests/echo_run.gd
## L'écholocation : la console mène dans la Mine, la touche envoie une onde qui avance et s'éteint, pas deux coup sur
## coup ; la caméra ne passe jamais derrière la roche ; le jour ne se voit que près d'un puits ; on ressort là où on
## était. Dehors, claquer des dents ne montre rien.

func _initialize() -> void:
	run.call_deferred()


func press() -> void:
	Input.action_press("clac")
	await physics_frame
	await physics_frame
	Input.action_release("clac")
	await physics_frame


func run() -> void:
	var game = root.get_node("Game")
	await process_frame
	game.profile = "user://test_echo_%d.cfg" % Time.get_ticks_usec()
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
	var me = w.player
	for i in 30:
		await physics_frame
	var home: Vector3 = me.global_position
	var sight: float = me.camera.far
	assert(game.key_name("clac") == "Q")
	await press()
	assert(me._clac > 0.0 and get_nodes_in_group("echo").is_empty())
	var console = w.find_children("*", "CanvasLayer", true, false).filter(func(one): return one.has_method("_travel"))[0]
	console._toggle(true)
	console._run("test echolocation")
	while not w.cave or w.travelling or root.get_node("Transition").busy:
		await process_frame
	var echo = get_first_node_in_group("echo")
	assert(echo.waves.is_empty())
	var rock = w.cave.find_child("Galeries", true, false)
	# Au pied du puits, on voit le jour ; au bord du lac, plus rien ne se dessine.
	while me.breath() < 1.0 or echo._warm > 0:
		await physics_frame
	assert(echo._day[0] == 1.0 and echo.decor[0].visible, "on ne voit pas la sortie")
	me.arrive(w.cave.to_global(Vector3(125, 0.1, 260.5)), w.cave.to_global(Vector3(122, 0.1, 246)))
	for i in 60:
		await physics_frame
	assert(Array(echo._day).max() == 0.0 and not echo.decor[0].visible, "le décor se dessine dans le noir")
	await press()
	assert(echo.waves.size() == 1 and echo.decor[0].visible)
	var far: float = echo.waves[0].w
	await press()
	assert(echo.waves.size() == 1, "deux ondes coup sur coup")
	assert(echo.waves[0].w > far)
	# La caméra tourne partout, sans jamais passer derrière la roche.
	var spots := []
	for road: Array in rock.get_meta("routes"):
		spots.append_array([road[1], road[road.size() / 2]])
	for spot: Vector2 in spots:
		me.arrive(w.cave.to_global(Vector3(spot.x, 0.1, spot.y)), w.cave.to_global(Vector3(spot.x, 0.1, spot.y - 5.0)))
		for i in 6:
			me.set_view(Vector3([-28, -60, 20][i % 3], i * 60, 0))
			me.snap_camera()
			for k in 3:
				await physics_frame
			var ray := PhysicsRayQueryParameters3D.create(me.pivot.global_position, me.camera.global_position, 1)
			assert(w.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "la caméra est dans la roche en %s" % spot)
			assert(w.cave.to_local(me.camera.global_position).y > 0.0)
	me.arrive(w.cave.to_global(Vector3(125, 0.1, 260.5)), w.cave.to_global(Vector3(122, 0.1, 246)))
	for i in 60:
		await physics_frame
	for i in 600:
		if echo.waves.is_empty():
			break
		await process_frame
	assert(echo.waves.is_empty() and not echo.decor[0].visible, "l'onde ne s'éteint pas")
	# À deux : celui qui arrive a les mêmes réglages, et une paroi entre eux sépare les vues ; ensemble, une seule vue.
	root.get_node("Party").mock(2)
	for i in 60:
		await physics_frame
	var pal = w.players[1]
	assert(pal.walled and pal.camera.far == me.camera.far, "le deuxième n'a pas les réglages de la grotte")
	assert(not w.split.apart, "vues séparées côte à côte")
	var ends: Array = rock.get_meta("routes")[0]
	me.arrive(w.cave.to_global(Vector3(ends[1].x, 0.1, ends[1].y)), w.cave.global_position, true)
	pal.arrive(w.cave.to_global(Vector3(ends[3].x, 0.1, ends[3].y)), w.cave.global_position, true)
	for i in 300:
		if w.split.apart:
			break
		await physics_frame
	assert(w.split.apart, "la vue commune passe dans la roche")
	root.get_node("Party").mock(1)
	for i in 30:
		await physics_frame
	# Même pendant les premiers pas de l'histoire, la sortie répond.
	game.arms = {}
	me.arrive(w.cave.get_node("Exit2").global_position, w.cave.global_position)
	for i in 10:
		await physics_frame
	assert(w._current_interactable(me) == w.cave.get_node("Exit2"), "la sortie ne répond pas")
	w._current_interactable(me).interact(me)
	while w.cave or w.travelling or root.get_node("Transition").busy:
		await process_frame
	await process_frame
	assert(me.global_position.distance_to(home) < 1.0, "on ne ressort pas où l'on était")
	assert(me.camera.far == sight)
	assert(get_nodes_in_group("echo").is_empty() and not me.walled)
	DirAccess.remove_absolute(game.profile)
	print("ECHO RUN OK")
	quit()
