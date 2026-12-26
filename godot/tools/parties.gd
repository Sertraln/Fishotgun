extends SceneTree
## Les images des sauvegardes (save_page.gd), photographiées dans le vrai terrier : les quatre petits dans le panier
## pour le début de l'histoire, et le panier vide, au crayon, pour une place libre.
## À lancer avec une fenêtre : godot --path . --resolution 1280x720 --script tools/parties.gd, puis --import.
const OUT := "res://assets/ui/parties/"
const SIZE := Vector2i(480, 360)

func _initialize() -> void:
	boot.call_deferred()


func boot() -> void:
	var game = root.get_node("Game")
	await process_frame
	game.profile = "user://photo_%d.cfg" % Time.get_ticks_usec()
	game.load_profile()
	game.tutorial_done = true
	change_scene_to_file("res://scenes/main_menu.tscn")
	while not (current_scene and current_scene.ready_to_play and not root.get_node("Transition").busy):
		await process_frame
	var menu = current_scene
	await menu.launch(0)
	await take(game, menu.world)
	for end in ["", ".bak"]:
		DirAccess.remove_absolute(game.profile + end)
	quit()


func shoot() -> Image:
	await create_timer(0.5).timeout
	for i in 2: await process_frame
	var im: Image = root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im = im.get_region(Rect2i(160, 0, 960, 720))
	return im


func pencil(im: Image) -> Image:
	im.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	var lum := func(x: int, y: int) -> Color: return im.get_pixel(clampi(x, 0, SIZE.x - 1), clampi(y, 0, SIZE.y - 1))
	var grain := FastNoiseLite.new()
	grain.frequency = 0.35
	grain.seed = 4
	var wob := FastNoiseLite.new()
	wob.frequency = 0.03
	var paper := Color("f3e6c4")
	var lead := Color("5a4636")
	var res := Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RGB8)
	for y in SIZE.y:
		for x in SIZE.x:
			# La main tremble un peu.
			var sx := x + roundi(wob.get_noise_2d(x, y) * 3.0)
			var sy := y + roundi(wob.get_noise_2d(y + 500, x) * 3.0)
			var gx: Color = lum.call(sx + 1, sy) - lum.call(sx - 1, sy)
			var gy: Color = lum.call(sx, sy + 1) - lum.call(sx, sy - 1)
			var edge := absf(gx.r) + absf(gx.g) + absf(gx.b) + absf(gy.r) + absf(gy.g) + absf(gy.b)
			# Le dessin s'arrête en chemin : net au milieu, à peine posé vers les bords.
			var far := Vector2((x - 235.0) / 235.0, (y - 200.0) / 170.0).length() + 0.10 * wob.get_noise_2d(x * 2, y * 2)
			var fade := 1.0 - smoothstep(0.62, 1.02, far)
			var line := smoothstep(0.16, 0.55, edge)
			var dark: float = 1.0 - (lum.call(sx, sy) as Color).get_luminance()
			# Des hachures dans les ombres, croisées dans les plus sombres.
			var hatch := 0.0
			if dark > 0.62 and fposmod(x + y * 0.8 + wob.get_noise_2d(x, y) * 5.0, 7.0) < 1.6: hatch = 0.38
			if dark > 0.80 and fposmod(x - y * 0.7, 7.0) < 1.4: hatch = 0.5
			var ink := clampf((maxf(line * 0.95, hatch)) * fade * (0.80 + 0.45 * grain.get_noise_2d(x, y)), 0.0, 1.0)
			res.set_pixel(x, y, paper.lerp(lead, ink) * (1.0 + 0.03 * grain.get_noise_2d(x * 0.3, y * 0.3)))
	return res


func take(game, w) -> void:
	if not w.interior: await w.burrow.enter()
	var it = load("res://scripts/intro.gd").new()
	w.add_child(it)
	it._from = "x"
	it.name = "Intro"
	it.world = w
	it.den = w.interior
	it.dust = Color(0.62, 0.48, 0.36, 0.8)
	it._hour = game.time_of_day
	w.interior.busy = true
	w.travelling = true
	w.player.hide()
	w.player.set_controls_enabled(false)
	w.interior.hint.hide()
	it._build_ui()
	it.cam = Camera3D.new()
	it.add_child(it.cam)
	it.cam.make_current()
	it.ui.hide()
	game.motion = true
	it._inside(true)
	it._basket()
	w.interior.mamie.hide()
	var B: Vector3 = it.BASKET
	game.ds_size = 0.0
	game.changed.emit()
	it._cut(it._shot(it.den, B + Vector3(0.72, 1.62, 3.35), B + Vector3(0.24, 0.60, 0.0)), 42.0)
	await create_timer(1.0).timeout
	pencil(await shoot()).save_png(OUT + "neuf.png")
	var spots := [Vector2(-0.24, -0.34), Vector2(0.62, -0.20), Vector2(-0.58, 0.44), Vector2(0.24, 0.60)]
	var kids: Array[Node3D] = []
	for i in 4:
		var k = it._kid(i, B + Vector3(spots[i].x, 0.16, spots[i].y), [3.25, 3.2, 3.45, 3.3][i], 0.40 * [1.0,1.07,.94,.86][i], 1.28)
		kids.append(k)
		var a = k.get_meta("alive")
		a.eyes = ["open", "shut", "happy", "wide"][i]
		a.mouth = ["own", "own", "big", "o"][i]
		a.stare = it.cam if i in [0, 3] else null
	var book = it._cast(it.FISHODEX, it._set)
	book.transform = Transform3D(Basis.from_euler(Vector3(-0.28, PI + 0.12, 0.10)).scaled(Vector3.ONE * 0.56), B + Vector3(1.10, 0.36, 0.84))
	game.ds_size = 2.0
	game.changed.emit()
	var full: Image = await shoot()
	full.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_NEAREST)
	full.save_png(OUT + "etape_0.png")
