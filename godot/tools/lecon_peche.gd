extends SceneTree
## Les photos de la leçon de pêche (scripts/fishing/fish_lesson.gd), prises dans le vrai jeu :
## godot --path . --resolution 1920x1080 --script tools/lecon_peche.gd puis --import.

const OUT := "res://assets/ui/lecon/%s.webp"
var game: Node
var h: Node


func _initialize() -> void:
	run.call_deferred()


func until(done: Callable, limit := 30.0) -> void:
	var end := Time.get_ticks_msec() + int(limit * 1000.0)
	while not done.call():
		if Time.get_ticks_msec() > end:
			push_error("trop long")
			OS.kill(OS.get_process_id())
		await process_frame


## Un morceau de l'écran, de « side » pixels d'interface autour de « at ».
func shoot(title: String, at: Vector2, side := Vector2(463, 290)) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var all := root.get_visible_rect().size
	at = at.clamp(side / 2.0, all - side / 2.0)
	var grain := image.get_width() / all.x
	var part := image.get_region(Rect2i(Vector2i((at - side / 2.0) * grain), Vector2i(side * grain)))
	part.save_webp(ProjectSettings.globalize_path(OUT % title), true, 0.92)
	print(title)


## Le temps s'arrête presque : on place le cercle où l'on veut.
func freeze_leap(share: float, bluff := false) -> void:
	h.feint = bluff
	h._fired = false
	h._clock = h._beat * share
	Engine.time_scale = 0.001
	for i in 4:
		await process_frame
		# On vise bien le poisson.
		h._mouse = h._screen(h._body.global_position)


func cast(rank: int) -> void:
	h.forced = rank
	h._cast(h._landing(Vector2(640, 330)))


func run() -> void:
	create_timer(75.0, true, false, true).timeout.connect(quit)
	game = root.get_node("Game")
	await process_frame
	game.profile = "user://lecon.cfg"
	game.load_profile()
	game.tutorial_done = true
	game.shop_gift = true
	game.fishing_taught = true
	game.arms = {"lance": 1}
	game.weapon = "lance"
	game.music = 0
	game.effects = 0
	change_scene_to_file("res://scenes/main_menu.tscn")
	await until(func(): return current_scene and current_scene.ready_to_play and not root.get_node("Transition").busy)
	await current_scene._on_play_pressed()
	var w = current_scene.world
	game.time_of_day = 10.5
	if w.interior:
		await w.interior.leave()
	# Au bord de l'étang du début, face au large.
	var middle: Vector2 = root.get_node("FishDB").LAKES[5][2]
	var bank := middle
	# La première terre bien au sec, à n'importe quel cap.
	for i in 400:
		bank = middle + Vector2.from_angle(i * 0.7) * i * 0.1
		var floor_: Variant = w.ground_height(bank.x, bank.y, 80.0)
		if floor_ != null and floor_ > w.water_level(bank.x, bank.y) + 0.25:
			break
	w.player.arrive(Vector3(bank.x, w.ground_height(bank.x, bank.y, 80.0) + 0.1, bank.y), Vector3(middle.x, 0, middle.y))
	await create_timer(1.0).timeout
	w.start_fishing(5)
	h = w.get_children().filter(func(c): return c.get("tries") != null)[0]
	h.learnt = true
	await until(func(): return h.step == h.Step.AIM)
	h._mouse = Vector2(640, 330)
	await create_timer(0.4).timeout
	await shoot("viser", h._screen(h._landing(h._mouse)) + Vector2(0, 50), Vector2(463, 290))
	# Les rares d'abord : on ne garde que leur touche, puis on relance.
	for rank: int in [4, 3, 2, 0, 1]:
		await until(func(): return h.step == h.Step.AIM)
		cast(rank)
		if rank == 4:
			await create_timer(2.6).timeout
			await shoot("ombres", h._screen(h.bait), Vector2(463, 290))
		await until(func(): return h.step == h.Step.BITE)
		await create_timer(0.24).timeout
		await shoot("touche_%d" % rank, h._screen(h.bait), Vector2(177, 290))
		if rank != 1:
			h.step = h.Step.HAUL
			h._shadow.hide()
			for one in h._shoal.slice(1):
				one.node.queue_free()
			h._shoal.clear()
			await create_timer(1.4).timeout
			h._ready_to_cast()
	await until(func(): return h.step == h.Step.LEAP)
	var fish := func() -> Vector2: return h._screen(h._body.global_position)
	for one: Array in [["tot", 0.42], ["pile", 0.985], ["tard", 1.42]]:
		await freeze_leap(one[1])
		await shoot(one[0], fish.call(), Vector2(304, 290))
	await freeze_leap(0.72)
	await shoot("vrai", fish.call(), Vector2(463, 290))
	await freeze_leap(0.72, true)
	await shoot("feinte", fish.call(), Vector2(463, 290))
	h.feint = false
	h.hp = h.RANKS[1].hp * 0.45
	h._life.trail = 0.7
	await freeze_leap(0.8)
	await shoot("vie", Vector2(660, 190), Vector2(607, 380))
	h.tries = 0
	h._angel_way = 1.0
	h._angel = 0.36
	h._angel_y = 0.36
	h._danger.material.set_shader_parameter("strength", 1.0)
	await freeze_leap(0.8)
	await shoot("coeur", Vector2(660, 190), Vector2(607, 380))
	Engine.time_scale = 1.0
	for end in ["", ".bak"]:
		DirAccess.remove_absolute(game.profile + end)
	quit()
