extends SceneTree
## Les papiers qu'on trouve chez Gibelotte (scripts/chez_gibelotte.gd) : la photo des trois amis, prise dans le vrai jeu
## au bord de l'Amuse-Bouche, et le billet de voyage du casino. Il faut une fenêtre :
## godot --path . --resolution 1280x960 --script tools/papiers.gd puis --import.

const OUT := "res://assets/ui/%s.webp"


func _initialize() -> void:
	run.call_deferred()


func _save(view: SubViewport, title: String) -> void:
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_webp(ProjectSettings.globalize_path(OUT % title), true, 0.92)
	print(title)


func _sheet(size: Vector2i) -> SubViewport:
	var view := SubViewport.new()
	view.size = size
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	return view


func run() -> void:
	create_timer(70.0, true, false, true).timeout.connect(quit)
	var game = root.get_node("Game")
	await process_frame
	game.profile = "user://papiers.cfg"
	game.load_profile()
	game.tutorial_done = true
	game.shop_gift = true
	game.arms = {"lance": 1}
	game.weapon = "lance"
	game.music = 0
	game.effects = 0
	await _ticket()
	change_scene_to_file("res://scenes/main_menu.tscn")
	while not (current_scene and current_scene.ready_to_play and not root.get_node("Transition").busy):
		await process_frame
	await current_scene.launch(0)
	var w = current_scene.world
	game.time_of_day = 16.0
	if w.interior:
		await w.interior.leave()
	w.hud.hide()
	await _photo(w)
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(game.profile + suffix)
	quit()


func _photo(w) -> void:
	# Sur la berge, le lac dans leur dos.
	var lake: Vector2 = root.get_node("FishDB").LAKES[5][2]
	var way := Vector2.from_angle(0.9)
	var bank := lake
	for i in 200:
		bank = lake + way * i * 0.1
		var floor_: Variant = w.ground_height(bank.x, bank.y, 80.0)
		if floor_ != null and floor_ > w.water_level(bank.x, bank.y) + 0.3:
			break
	bank += way * 1.0
	var side := Vector2(-way.y, way.x)
	w.player.arrive(Vector3(bank.x + way.x * 30.0, 1.0, bank.y + way.y * 30.0), Vector3(lake.x, 0, lake.y))
	w.player.hide()
	var folk := []
	for one: Array in [["papa", -1.0, 0.16, "happy"], ["gibelotte", 0.0, 0.0, "open"], ["maman", 0.98, -0.16, "happy"]]:
		var made: Node3D = load("res://assets/models/%s.glb" % one[0]).instantiate()
		w.add_child(made)
		load("res://scripts/toon.gd").apply(made)
		load("res://scripts/toon.gd").as_character(made)
		load("res://scripts/toon.gd").outline(made)
		var at: Vector2 = bank + side * one[1] - way * (0.25 if one[1] else 0.0)
		made.position = Vector3(at.x, w.ground_height(at.x, at.y, 80.0), at.y)
		# Le modèle regarde vers -Z ; ils nous font face.
		made.rotation.y = atan2(-way.x, -way.y) + one[2]
		var anim: AnimationPlayer = made.find_children("*", "AnimationPlayer", true, false)[0]
		anim.play("reste")
		anim.seek(0.4 + one[1] * 0.3)
		var alive = load("res://scripts/alive.gd").give(made, one[0], [])
		alive.eyes = one[3]
		folk.append(made)
	var eye := Camera3D.new()
	w.add_child(eye)
	eye.fov = 38.0
	var foot: Vector3 = folk[1].position
	eye.look_at_from_position(foot + Vector3(way.x, 0, way.y) * 4.3 + Vector3(0, 1.75, 0), foot + Vector3(0, 1.22, 0))
	eye.make_current()
	for one in folk:
		for alive in one.find_children("*", "", true, false):
			if "stare" in alive:
				alive.stare = eye
	await create_timer(3.0).timeout
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	var view := _sheet(Vector2i(960, 720))
	var card := ColorRect.new()
	card.color = Color("f4ead2")
	card.size = view.size
	view.add_child(card)
	var film := TextureRect.new()
	film.texture = ImageTexture.create_from_image(shot)
	film.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	film.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	# Passée par dix-huit étés.
	film.modulate = Color(1.0, 0.93, 0.80)
	view.add_child(film)
	film.position = Vector2(36, 34)
	film.size = Vector2(888, 600)
	for one: Array in [[Vector2(0, 0), Vector2(960, 9)], [Vector2(0, 711), Vector2(960, 9)], [Vector2(0, 0), Vector2(9, 720)], [Vector2(951, 0), Vector2(9, 720)]]:
		var edge := ColorRect.new()
		edge.color = Color("d3c19c")
		edge.position = one[0]
		edge.size = one[1]
		view.add_child(edge)
	var note := Label.new()
	note.text = "Maman, Gibelotte et Papa"
	note.add_theme_font_size_override("font_size", 40)
	note.add_theme_color_override("font_color", Color("5e4a3c"))
	view.add_child(note)
	note.position = Vector2(60, 646)
	await _save(view, "photo_gibelotte")


## Le billet : violet et or, comme le casino ; poinçonné. « Aller simple », en tout petit.
func _ticket() -> void:
	var view := _sheet(Vector2i(1080, 540))
	var art := Control.new()
	art.size = view.size
	view.add_child(art)
	var gold := Color("e7b85a")
	var plum := Color("4b2a66")
	var paper := Color("f6e8c6")
	art.draw.connect(func():
		var card := Rect2(20, 20, 1040, 500)
		art.draw_rect(card, plum)
		art.draw_rect(card.grow(-14), gold)
		art.draw_rect(card.grow(-20), paper)
		art.draw_rect(Rect2(40, 40, 1000, 96), plum)
		# Des rayons derrière le voyage.
		for i in 15:
			var a := PI + PI * i / 14.0
			art.draw_line(Vector2(400, 420) + Vector2.from_angle(a) * 120.0, Vector2(400, 420) + Vector2.from_angle(a) * 260.0, Color("f0d28e"), 10.0)
		# Un demi-soleil : le bas dépasserait du billet.
		art.draw_colored_polygon(PackedVector2Array(range(25).map(func(i): return Vector2(400, 422) + Vector2.from_angle(PI + PI * i / 24.0) * 100.0)), Color("f7b34a"))
		art.draw_rect(Rect2(40, 420, 740, 80), Color("5aa6c8"))
		for i in 12:
			art.draw_line(Vector2(56 + i * 60, 446 + 18 * (i % 2)), Vector2(90 + i * 60, 446 + 18 * (i % 2)), Color("9fd4e6"), 6.0)
		# Le talon, à détacher.
		for i in 18:
			art.draw_rect(Rect2(786, 146 + i * 20, 5, 10), plum)
		# Les encoches rondes des vrais billets, et le coup de poinçon.
		for at: Vector2 in [Vector2(20, 270), Vector2(1060, 270)]:
			art.draw_circle(at, 34.0, Color(0, 0, 0, 1))
		# Le cachet violet.
		art.draw_arc(Vector2(912, 330), 82.0, 0.0, TAU, 48, Color("8a4fb0"), 9.0)
		art.draw_arc(Vector2(912, 330), 66.0, 0.0, TAU, 48, Color("8a4fb0"), 4.0)
		var fish := PackedVector2Array()
		for i in 24:
			fish.append(Vector2(904, 330) + Vector2(42.0 * cos(TAU * i / 24.0), 22.0 * sin(TAU * i / 24.0)))
		art.draw_colored_polygon(fish, Color("8a4fb0"))
		art.draw_colored_polygon(PackedVector2Array([Vector2(938, 330), Vector2(968, 306), Vector2(968, 354)]), Color("8a4fb0"))
		art.draw_circle(Vector2(882, 324), 5.0, paper))
	for one: Array in [["CASINO MAGOUILLES", 54, Color("f5cf78"), Rect2(40, 50, 1000, 76)], ["BON POUR UN VOYAGE", 48, plum, Rect2(50, 154, 730, 70)],
			["Gagnante : Gibelotte", 34, Color("8c3b4e"), Rect2(50, 226, 730, 50)], ["Aller simple", 26, Color("7b6470"), Rect2(796, 446, 240, 40)], ["N° 1", 40, plum, Rect2(796, 160, 240, 60)]]:
		var line := Label.new()
		line.text = one[0]
		line.add_theme_font_size_override("font_size", one[1])
		line.add_theme_color_override("font_color", one[2])
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.position = one[3].position
		line.size = one[3].size
		view.add_child(line)
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	# Les encoches se voient à travers.
	for at: Vector2i in [Vector2i(20, 270), Vector2i(1060, 270)]:
		for y in range(at.y - 40, at.y + 40):
			for x in range(maxi(0, at.x - 40), mini(image.get_width(), at.x + 40)):
				if Vector2(x, y).distance_to(at) < 34.5:
					image.set_pixel(x, y, Color.TRANSPARENT)
	image.save_webp(ProjectSettings.globalize_path(OUT % "billet"), true, 0.92)
	print("billet")
	view.queue_free()
