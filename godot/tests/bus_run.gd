extends "res://tests/quest_run.gd"
## Les arrêts du FishoBus : la route est libre et plate tant qu'on la voit, le bus touche le sol, et rien ne bouche la caméra.
## godot --headless --path godot --script res://tests/bus_run.gd

## Ce que la caméra voit de la route, en mètres autour de l'arrêt.
const SEEN := Vector2(-16.0, 7.0)


func run() -> void:
	await enter()
	var bus: Node3D = load("res://scripts/fishobus.gd").new()
	w.add_child(bus)
	bus.set_process(false)
	bus.world = w
	bus.passenger = w.player
	var space: PhysicsDirectSpaceState3D = w.get_world_3d().direct_space_state
	var crowd: Array = w.players.map(func(one): return one.get_rid())
	for stop: Node3D in w.bus_stops:
		var spot: Dictionary = w.BUS_STOPS.filter(func(one): return one.id == stop.id)[0]
		assert(Vector2(stop.position.x - spot.pos.x, stop.position.z - spot.pos.z).length() < 0.1, "%s : l'arrêt a été déplacé, son sol ne va pas" % stop.id)
		bus._scout(stop)
		for m in bus._hurdles:
			assert(m < SEEN.x - 3.2 or m > SEEN.y + 3.2, "%s : quelque chose sur la route, à %.1f m" % [stop.id, m])
		for k in 5:
			bus._roll(SEEN.x)
		for k in int((SEEN.y - SEEN.x) * 4.0):
			bus._roll(SEEN.x + k * 0.25)
			for x: float in [-1.4, 1.57]:
				var wheel: Vector3 = bus.to_global(Vector3(x, 0, 0))
				var off: float = wheel.y - bus._road_y(wheel.x, wheel.z)
				assert(absf(off) < 0.45, "%s : une roue à %.2f m du sol, à %.1f m de l'arrêt" % [stop.id, off, SEEN.x + k * 0.25])
		bus._roll(0.0)
		var eye: Vector3 = bus._view(stop).origin
		var h: float = w.ground_height(eye.x, eye.z)
		assert(eye.y > h + 1.5, stop.id + " : la caméra est trop près du sol")
		for goal: Vector3 in [bus.position, bus.to_global(Vector3(-2.2, 0, 0)), bus.to_global(Vector3(2.2, 0, 0)), stop.arrival_point() + Vector3.UP]:
			var look := PhysicsRayQueryParameters3D.create(eye, goal)
			look.exclude = crowd
			var hit := space.intersect_ray(look)
			# Le panneau, lui, a le droit d'être là.
			assert(hit.is_empty() or w.get_node("BusStops").is_ancestor_of(hit.collider), "%s : %s devant la caméra" % [stop.id, hit.get("collider")])
		print("%-9s dégagé" % stop.id)
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(game.profile + suffix)
	print("OK")
	quit()
