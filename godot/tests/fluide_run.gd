extends "res://tests/quest_run.gd"
## Le jeu tourne-t-il à 60 images par seconde partout ? Le vrai lapin, dans une vraie fenêtre, regarde aux quatre coins de
## chaque endroit. Rend les pires vues, avec ce qu'elles coûtent.
## godot --path godot --resolution 1920x1200 --script res://tests/fluide_run.gd -- centre     (ou volcan, glace, ruche, desert, mine ; puis « nuit » : lampes allumées)

## Pas de grille, en mètres.
const STEP := 34.0
const FLOOR_MS := 1000.0 / 60.0


func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await enter()
	root.get_node("Music").process_mode = Node.PROCESS_MODE_DISABLED
	var args := OS.get_cmdline_user_args()
	var zone: int = Pays.NAMES.find(args[0]) if args else 0
	if "nuit" in args:
		root.get_node("Game").time_of_day = 23.0
	var view: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var all := []
	for at in spots(zone):
		w.player.arrive(Vector3(at.x, w.ground_height(at.x, at.y) + 0.1, at.y), Vector3(at.x, 0, at.y - 5.0))
		for turn in 4:
			w.player.set_view(Vector3(-14, turn * 90.0 + 20.0, 0))
			for i in 7:
				await process_frame
			var spent := []
			var cpu := 0.0
			var gpu := 0.0
			for i in 9:
				var from := Time.get_ticks_usec()
				await process_frame
				spent.append((Time.get_ticks_usec() - from) / 1000.0)
				cpu += RenderingServer.viewport_get_measured_render_time_cpu(view) / 9.0
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(view) / 9.0
			spent.sort()
			all.append({"ms": spent[4], "cpu": cpu, "gpu": gpu, "code": Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				"calls": RenderingServer.viewport_get_render_info(view, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
				"tris": RenderingServer.viewport_get_render_info(view, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
				"dark": RenderingServer.viewport_get_render_info(view, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
				"dtris": RenderingServer.viewport_get_render_info(view, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
				"at": at, "turn": turn})
	all.sort_custom(func(a, b): return a.ms > b.ms)
	var slow := all.filter(func(one): return one.ms > FLOOR_MS).size()
	for one in all.slice(0, 8):
		print("%5.1f ms (%3d i/s)  image cpu %4.1f gpu %4.1f  code %4.1f  %4d appels %7d tri  ombres %4d %7d  en (%d, %d) cap %d" % [one.ms, 1000.0 / one.ms, one.cpu, one.gpu, one.code, one.calls, one.tris, one.dark, one.dtris, one.at.x, one.at.y, one.turn * 90 + 20])
	print("FLUIDE %s : %d vues, %d sous 60 i/s, médiane %d i/s, pire %d i/s" % [Pays.NAMES[zone], all.size(), slow, 1000.0 / all[all.size() / 2].ms, 1000.0 / all[0].ms])
	quit(1 if slow else 0)


## Une grille de points au sec dans la zone.
func spots(zone: int) -> Array[Vector2]:
	var found: Array[Vector2] = []
	var x := Pays.FROM.x + STEP / 2.0
	while x < Pays.TO.x:
		var z := Pays.FROM.y + STEP / 2.0
		while z < Pays.TO.y:
			var p := Vector2(x, z)
			var h: Variant = w.ground_height(x, z)
			if h != null and Pays.zone(x, z) == zone and h > w.water_level(x, z) + 0.2:
				found.append(p)
			z += STEP
		x += STEP
	return found
