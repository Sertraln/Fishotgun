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

## Une barrière arrête la marche, un saut passe par-dessus, et rien d'autre ne bloque derrière.
func fences(w) -> void:
	assert(w.get_node("Fences").placed > 400)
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
	print("Barrières : %d essais, bloquent la marche et se sautent" % tried)


func run() -> void:
	var game = root.get_node("Game")
	await process_frame
	game.profile = "user://test_lake_%d.cfg" % Time.get_ticks_usec()
	game.load_profile()
	change_scene_to_file("res://scenes/main_menu.tscn")
	for i in 16:
		await physics_frame
	var menu = current_scene
	assert(menu.ready_to_play)
	await menu._on_play_pressed()
	var w = menu.world
	# On entend depuis la tête du lapin dès que sa caméra filme.
	await process_frame
	await process_frame
	assert(w.player.camera.current and w.player.ears.is_current())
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
		var waterbed = w.ground_height(spot.global_position.x,spot.global_position.z)
		assert(waterbed == null or waterbed < w.WATER_LEVEL)
		assert(spot.signpost.global_position.distance_to(spot.bank) > 1.8, str(spot.bank))
		w.player.arrive(spot.bank,spot.global_position)
		for frame in 15:
			await physics_frame
		assert(spot.player_inside() and w.player.is_on_floor(), str(spot.bank))
	print("20 berges accessibles")
	await fences(w)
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
	game.specials = 2
	game.gun_level = 3
	game.scales = 3500
	game.save()
	await w.start_fishing(w.spots[10])
	var fish = w._fishing_screen
	var boss = fish._fish_layer.get_child(0)
	assert(boss.boss)
	key("special")
	assert(fish._special)
	fish._shoot(boss.position)
	assert(game.specials == 1 and fish.target == boss)
	for i in 160:
		if fish.caught_index >= 0:
			break
		fish.pressure = 1.0
		fish._cooldown = 0.0
		fish._shoot(boss.position)
	assert(game.ammo < 30)
	assert(not game.pending.is_empty() and game.catches == 0)
	game.load_profile()
	assert(game.pending_index() >= 0 and game.scales == 3500)
	await create_timer(2.2).timeout
	assert(not w.fishing and paused and w.hud.book.collect.visible)
	await w.hud.book._take()
	await process_frame
	assert(not paused and game.trophies.has("4") and game.scales == 4000)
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
	var here: Vector3 = w.player.global_position
	w.hud.route(7)
	await process_frame
	assert(w.hud.pin.lake == 7 and here.distance_to(w.player.global_position) < .3)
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
	await w._leave_casino()
	assert(not w.interior and here.distance_to(w.player.global_position)<.45)
	w.player.arrive(w.bus_stops[0].arrival_point(), w.bus_stops[0].global_position)
	for i in 18:
		await physics_frame
	assert(w._current_interactable()==w.bus_stops[0])
	key("interact")
	await create_timer(2.8).timeout
	var dialog = root.get_node("Dialogue")
	assert(dialog.active)
	dialog._choose(0)
	await create_timer(4.5).timeout
	assert(not w.travelling and w.player.global_position.distance_to(w.bus_stops[1].arrival_point())<1.)
	print("Trajet FishoBus OK")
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
	game.shaken_today["test"] = true
	game.picked_today["test"] = true
	var day: int = game.day
	game.time_of_day = 23.99999
	await process_frame
	await process_frame
	assert(game.day == day+1 and game.shaken_today.is_empty() and game.picked_today.is_empty())
	game.scales = 1000
	game.ammo = 0
	game.specials = 0
	await w.start_fishing(w.spots[0])
	assert(not w.fishing)
	game.buy("ammo")
	game.buy("special")
	game.buy("luck")
	game.load_profile()
	assert(game.ammo==20 and game.specials==5 and game.scales==300 and game.luck==1)
	print("Minuit, achats et sauvegarde OK")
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
