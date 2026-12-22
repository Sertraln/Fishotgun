extends SceneTree
## Photos du jeu sans filtre d'écran, à plusieurs heures et en plusieurs lieux : elles servent à
## calculer la palette du rendu DS (tools/palette.py). Aucune interface n'apparaît dessus.
## godot --path godot --script res://tools/palette_shots.gd -- out=/tmp/photos hours=8,12,19


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var opts := {"out": "/tmp/photos", "hours": "2,6.3,8,12,17.8,19.3,20.3,22.5"}
	for a in OS.get_cmdline_user_args():
		opts[a.get_slice("=", 0)] = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(opts.out)
	var game = root.get_node("Game")
	# Profil à part : la vraie sauvegarde n'est pas touchée.
	game.profile = "user://palette_%d.cfg" % OS.get_process_id()
	game.use_real_clock = false
	change_scene_to_file("res://scenes/world.tscn")
	await process_frame
	await process_frame
	var world = current_scene
	while world.fishing_spot == null:
		await process_frame
	root.get_node("DSScreen").visible = false
	world.hud.hide()
	world.day_night.set_process(false)
	var eye := Camera3D.new()
	eye.fov = 60
	world.add_child(eye)
	eye.make_current()
	var shot := 0
	for stop in world.BUS_STOPS:
		for view in stop.tour:
			eye.look_at_from_position(view[0] + view[1], view[0], Vector3.UP)
			for hour in opts.hours.split(","):
				# Une vue sur cinq sous la pluie.
				game.time_of_day = float(hour)
				game.set_weather("pluie" if shot % 5 == 4 else "beau")
				await _snap(world, float(hour), "%s/vue_%03d_%s.png" % [opts.out, shot, hour])
				shot += 1
	# De près, derrière le lapin, puis dans la salle du casino.
	world.player.camera.make_current()
	game.set_weather("beau")
	for hour in opts.hours.split(","):
		await _snap(world, float(hour), "%s/lapin_%s.png" % [opts.out, hour])
	world._enter_casino()
	await create_timer(2.5).timeout
	world.hud.hide()
	await _snap(world, float(opts.hours.get_slice(",", 0)), "%s/casino_%s.png" % [opts.out, opts.hours.get_slice(",", 0)])
	game.profile = "user://palette_%d.cfg" % OS.get_process_id()
	quit()


func _snap(world: Node, hour: float, path: String) -> void:
	world.day_night.apply(hour)
	await process_frame
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(path)
