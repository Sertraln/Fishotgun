extends "res://tests/quest_run.gd"
## godot --headless --script res://tests/pays_run.gd -- chemins 0 8   (ou « mine » : galeries et baignades)
## Le vrai lapin, au clavier, suit d'un bout à l'autre les chemins des nouvelles zones (du numéro 0 au 7), rampes et
## arches comprises, sans jamais sauter ni se mouiller ; et il traverse les galeries de la Mine d'une entrée à l'autre.


func roads(from: int, to: int) -> int:
	var lines: Array = [Volcano.COLD_RAMP, Volcano.FROST_RAMP, Volcano.DEEP_RAMP]
	for road: Array in Pays.ROADS:
		lines.append(Pays.soften(road[1]))
	var stuck := 0
	for i in range(from, mini(to, lines.size())):
		var stops := []
		for p: Vector2 in lines[i]:
			# Le puits de Sablé-les-Dunes est au milieu du croisement.
			if p.distance_to(Vector2(-122, 146)) > 5.0 and (stops.is_empty() or p.distance_to(Vector2(stops[-1].x, stops[-1].z)) > 3.0):
				stops.append(Vector3(p.x, 0, p.y))
		var done := await hop(stops, false)
		if done < 1.0:
			stuck += 1
			print("PAYS chemin %d : coincé en %s, %d %% du trajet" % [i, w.player.global_position, done * 100])
	return stuck


func galleries() -> int:
	var stuck := 0
	for i in Pays.MOUTHS.size():
		var gate = w.get_node("Galeries%d" % i)
		var front: Vector3 = gate.to_global(gate.doorstep)
		await put(front.x, front.z)
		w.player.arrive(gate.to_global(Vector3(-1.4, 1.2, 4.0)), gate.global_position)
		for frame in 30:
			await physics_frame
		assert(w._current_interactable() == gate.get_node("Door"), "porte %d, lapin en %s" % [i, gate.to_local(w.player.global_position)])
		key("interact")
		await until(func(): return w.cave != null and not w.travelling, 8.0, "descente")
		assert(w.player.camera.far < 100.0)
		# De l'entrée au village, puis du village à l'entrée d'après.
		var routes: Array = w.cave.find_child("Galeries", true, false).get_meta("routes")
		var next := (i + 1) % Pays.MOUTHS.size()
		var back: Array = routes[next].duplicate()
		back.reverse()
		# La salle a un bouquet d'argent en son milieu : on le contourne.
		var hall: Vector2 = back[0]
		var stops := []
		var ring := []
		var turn: float = (routes[i][-2] - hall).angle()
		for k in 7:
			ring.append(hall + Vector2.from_angle(lerp_angle(turn, (back[1] - hall).angle(), k / 6.0)) * 3.7)
		for p: Vector2 in routes[i].slice(1, -1) + ring + back.slice(1):
			stops.append(w.cave.global_position + Vector3(p.x, 0, p.y))
		stops.push_front(w.player.global_position)
		var done := await walk(stops)
		if done < 1.0:
			stuck += 1
			print("PAYS galerie %d vers %d : coincé en %s, %d %%" % [i, next, w.player.global_position, done * 100])
		var out: Vector3 = w.cave.get_node("Exit%d" % next).global_position
		w.player.arrive(out, out + Vector3.FORWARD)
		for frame in 20:
			await physics_frame
		assert(w._current_interactable() == w.cave.get_node("Exit%d" % next), "sortie %d" % next)
		key("interact")
		await until(func(): return w.cave == null and not w.travelling, 8.0, "remontée")
		var mouth := Pays.MOUTHS[next]
		assert(Vector2(w.player.global_position.x, w.player.global_position.z).distance_to(Vector2(mouth.x, mouth.y)) < 9.0)
		assert(w.player.camera.far > 200.0 and w.day_night.environment.background_mode == Environment.BG_SKY)
	return stuck


## Tomber dans un nouveau lac ou dans la mer mouille, puis ramène au sec, là d'où l'on vient.
func swims() -> void:
	var lakes: Dictionary = root.get_node("FishDB").LAKES
	var pools := lakes.keys().filter(func(i): return i >= Pays.GLACONS).map(func(i): return lakes[i])
	for spot: Array in pools.map(func(pool): return [pool[2], pool[0]]) + [[Vector2(-300, 40), "la mer"]]:
		var home: Vector3 = w.player.global_position
		w.player.global_position = Vector3(spot[0].x, w.water_level(spot[0].x, spot[0].y) + 0.6, spot[0].y)
		await until(func(): return w.player._in_water, 4.0, "plouf dans " + spot[1])
		await until(func(): return not w.player._in_water and w.player.controls_enabled, 10.0, "retour depuis " + spot[1])
		assert(w.player.global_position.distance_to(home) < 2.0, spot[1])
		for i in 40:
			await physics_frame


func run() -> void:
	await enter()
	# MIRROR_LEVEL, dans shaders/curve.gdshaderinc.
	assert(absf(Pays.level(Pays.MIROIR) - 4.666667) < 0.001)
	# Sinon le FishoBus vient présenter chaque arrêt en chemin.
	for stop: Dictionary in w.BUS_STOPS:
		game.stops[stop.id] = true
	Engine.time_scale = 4.0
	var args := OS.get_cmdline_user_args()
	if "mine" in args:
		await put(-16.0, 24.0)
		await swims()
	var stuck := await galleries() if "mine" in args else await roads(int(args[1]), int(args[2]))
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(game.profile + suffix)
	print("PAYS RUN OK" if stuck == 0 else "PAYS RUN : %d trajets ratés" % stuck)
	root.get_node("Music").quit_game()
