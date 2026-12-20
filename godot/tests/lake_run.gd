extends SceneTree
## godot --headless --script res://tests/lake_run.gd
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

func run() -> void:
	var game = root.get_node("Game")
	game.profile = "user://test_lake_%d.cfg" % Time.get_ticks_usec()
	game.load_profile()
	change_scene_to_file("res://scenes/main_menu.tscn")
	for i in 16:
		await physics_frame
	var menu = current_scene
	assert(menu.ready_to_play)
	await menu._on_play_pressed()
	var w = menu.world
	key("pause")
	assert(paused)
	key("pause")
	assert(not paused)
	for page in ["map","fishodex"]:
		key(page)
		await process_frame
		assert(paused)
		key(page)
		await process_frame
		assert(not paused)
	assert(w.spots.size() == 20)
	for spot in w.spots:
		assert(spot.swimmers.size() == 3)
		assert(spot.signpost.global_position.distance_to(spot.bank) > 1.8)
		w.player.arrive(spot.bank,spot.global_position)
		for frame in 15:
			await physics_frame
		assert(spot.player_inside() and w.player.is_on_floor())
	print("20 berges accessibles")
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 1.5
	var idx := AudioServer.get_bus_index("Effects")
	AudioServer.add_bus_effect(idx,capture)
	w.hud.talk()
	await create_timer(0.7).timeout
	assert(w.hud.book.beat > 0 and w.hud.book.speech.visible_characters > 0)
	var peak := 0.0
	for frame in capture.get_buffer(capture.get_frames_available()):
		peak = maxf(peak,absf(frame.x))
	print("Voix, crête mesurée : ", peak)
	assert(peak > 0.001 and peak < 1.0)
	AudioServer.remove_bus_effect(idx,0)
	key("interact")
	await process_frame
	assert(w.hud.book.page == "shop")
	key("pause")
	await process_frame
	assert(not paused)
	game.records = {"4":3}
	game.shells = 2
	game.gun_level = 3
	game.scales = 150
	game.save()
	await w.start_fishing(w.spots[10])
	var fish = w._fishing_screen
	var boss = fish._fish_layer.get_child(0)
	assert(boss.boss)
	key("special")
	assert(fish._special)
	fish._shoot(boss.position)
	assert(game.shells == 1 and fish.target == boss)
	for i in 160:
		if fish.caught_index >= 0:
			break
		fish._cooldown = 0.0
		fish._shoot(boss.position)
		await process_frame
	assert(not game.pending.is_empty() and game.catches == 0)
	game.load_profile()
	assert(game.pending_index() >= 0 and game.scales == 150)
	await create_timer(2.2).timeout
	assert(not w.fishing and paused and w.hud.book.collect.visible)
	await w.hud.book._take()
	await process_frame
	assert(not paused and game.trophies.has("4") and game.scales == 650)
	game.collect()
	assert(game.catches == 1)
	game.claim()
	game.sell()
	game.upgrade()
	var balance: int = game.scales
	game.scales = 0
	game.load_profile()
	assert(game.scales == balance and game.gun_level == 4 and game.claimed == 1)
	assert(game.pending.is_empty() and game.unlocked.count(true) == 1)
	for i in [0,4,22]:
		game.reserve(i,7,false)
		w.hud.present_catch()
		await create_timer(1.34).timeout
		assert(w.hud.book.collect.visible)
		await w.hud.book._take()
		await process_frame
	w.hud.route(7,true)
	await create_timer(1.0).timeout
	assert(w._current_interactable().lake == 7)
	var db = root.get_node("FishDB")
	for area in 4:
		for i in 100:
			var pool = db.generate_pool(4,area)
			assert(pool.size() == 4)
			for index in pool:
				assert(index >= 0 and index < db.count())
	for suffix in ["",".bak"]:
		DirAccess.remove_absolute(game.profile + suffix)
	print("LAKE RUN OK")
	root.get_node("Music").quit_game()
