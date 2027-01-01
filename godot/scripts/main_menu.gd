extends Control
## Écran d'accueil façon Animal Crossing : le village vivant en fond, une caméra
## qui tourne lentement autour, le logo seul au centre et « Appuie sur une
## touche ». Après l'appui, un petit choix apparaît sous le logo.

const CENTER := Vector3(-24, 1.2, -6)
const RADIUS := 17.0
const HEIGHT := 3.2
## Un temps du thème (106 à la minute), et l'instant du premier, mesurés sur le morceau. La basse tombe un temps sur deux.
const BEAT := 60.0 / 106.0
const FIRST_BEAT := 0.32
## Ce que le logo prend sur un temps fort, et sur l'autre.
const SWELL := 0.07
const SOFT_SWELL := 0.03

var world: Node3D
var shot: Camera3D
var time := 0.0
var active := false
var ready_to_play := false
var options: Control
var front: Control
var logo: TextureRect
## Le fantôme que le logo laisse à sa grande taille quand il se dégonfle.
var ghost: TextureRect
var press: Label
var choices: VBoxContainer
var play: Button
## Les trois parties, puis « Seul ou en coop » ou « Multi en ligne ».
var saves: SavePage
var _menu_open := false
var _tied: TextureRect
## La partie dont le décor est construit derrière le menu.
var _built := Game.slot()

func _ready() -> void:
	# Au lancement du jeu : noir pendant la construction du monde, puis l'iris s'ouvre.
	if not Transition.busy:
		Transition.play(until_ready, 0.0, true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Music.play_menu()
	world = preload("res://scenes/world.tscn").instantiate()
	world.preview = true
	add_child(world)
	_build_front()
	await world.built
	world.player.global_position = world.SHOP_POS + Vector3(2.5, 0.01, 6.0)
	world.player.model.rotation.y = 0.0
	shot = Camera3D.new()
	world.add_child(shot)
	shot.fov = 50
	shot.make_current()
	_frame()
	ready_to_play = true

## Le logo de l'écran de chargement prend exactement la place du nôtre, le temps que l'iris s'ouvre.
func tie(other: TextureRect) -> void:
	time = 0.0
	other.pivot_offset = logo.pivot_offset
	_tied = other
	_beat()


func until_ready() -> void:
	while not ready_to_play:
		await get_tree().process_frame

func _frame() -> void:
	# Un tour complet en un peu plus de quatre minutes, comme sur DS.
	var angle := time * 0.024 if Game.motion else 0.6
	shot.position = CENTER + Vector3(sin(angle) * RADIUS, HEIGHT, cos(angle) * RADIUS)
	shot.look_at(CENTER + Vector3(0, 5.2, 0), Vector3.UP)
	# Le lapin regarde toujours la caméra.
	var to_cam: Vector3 = shot.global_position - world.player.global_position
	world.player.model.rotation.y = atan2(to_cam.x, to_cam.z) + PI

func _process(delta: float) -> void:
	time += delta
	if logo:
		_beat()
	if press and press.visible:
		press.modulate.a = 0.75 + 0.25 * sin(time * 3.0)
	if active or not ready_to_play:
		return
	_frame()

## Le logo flotte, et gonfle sur chaque temps de la musique.
func _beat() -> void:
	logo.position.y = _logo_top() + sin(time * 1.3) * 6.0
	var at := Music.theme_time() - FIRST_BEAT
	ghost.visible = Game.motion and at >= 0.0
	logo.scale = Vector2.ONE
	if ghost.visible:
		var count := int(at / BEAT)
		var since := fmod(at, BEAT)
		var full := SWELL if count % 2 else SOFT_SWELL
		# Il commence à gonfler juste avant le temps, pour y être à sa plus grande taille.
		var rise := maxf(0.0, 1.0 - (BEAT - since) / 0.06) * (SOFT_SWELL if count % 2 else SWELL)
		logo.scale *= 1.0 + maxf(full * exp(-since * 9.0), rise)
		ghost.position = logo.position
		ghost.scale = Vector2.ONE * (1.0 + full * (1.0 + 0.5 * since / BEAT))
		ghost.modulate.a = 0.55 * full / SWELL * (1.0 - since / BEAT)
	if is_instance_valid(_tied):
		_tied.position = logo.position
		_tied.scale = logo.scale

func _logo_top() -> float:
	return size.y * 0.05

func _build_front() -> void:
	front = Control.new()
	add_child(front)
	front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo = TextureRect.new()
	logo.texture = preload("res://assets/textures/logo_color.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.add_child(logo)
	logo.anchor_left = 0.5
	logo.anchor_right = 0.5
	# Un pixel du dessin = 4 pixels d'interface, sans lissage.
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var art := logo.texture.get_size() * 4.0
	logo.offset_left = -art.x * 0.5
	logo.offset_right = art.x * 0.5
	logo.size.y = art.y
	logo.position.y = _logo_top()
	logo.pivot_offset = art * 0.5
	ghost = logo.duplicate()
	front.add_child(ghost)
	front.move_child(ghost, 0)

	press = Ink.label(front, "Appuie sur un bouton" if Pad.showing() else "Appuie sur une touche", 34, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	# Méthode et pas fonction anonyme : la connexion disparaît avec l'écran titre.
	Game.changed.connect(_press_text)
	press.anchor_left = 0.5
	press.anchor_right = 0.5
	press.anchor_top = 1.0
	press.anchor_bottom = 1.0
	press.offset_left = -320
	press.offset_right = 320
	press.offset_top = -150
	press.offset_bottom = -100
	Ink.stroke(press, 10)

	choices = _column()
	play = _choice(choices, "Jouer", _open_saves)
	_choice(choices, "Réglages", _settings)
	_choice(choices, "Quitter", _on_quit_pressed)

	# Mention du moteur en bas à droite (version lue dans le moteur lui-même).
	var info := Engine.get_version_info()
	var engine := Ink.label(front, "Made with Godot %d.%d" % [info.major, info.minor], 16, Ink.PAPER, HORIZONTAL_ALIGNMENT_RIGHT)
	engine.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	engine.offset_left = -320
	engine.offset_right = -22
	engine.offset_top = -34
	engine.offset_bottom = -10
	Ink.stroke(engine, 4)

	var credit := Ink.label(front, "Un jeu de Rabbit Hole", 16, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	credit.anchor_left = 0.5
	credit.anchor_right = 0.5
	credit.anchor_top = 1.0
	credit.anchor_bottom = 1.0
	credit.offset_left = -200
	credit.offset_right = 200
	credit.offset_top = -34
	credit.offset_bottom = -10
	Ink.stroke(credit, 4)

## Colonne de choix en bas de l'écran, cachée au départ.
func _column() -> VBoxContainer:
	var column := VBoxContainer.new()
	front.add_child(column)
	column.anchor_left = 0.5
	column.anchor_right = 0.5
	column.anchor_top = 1.0
	column.anchor_bottom = 1.0
	column.offset_left = -160
	column.offset_right = 160
	column.offset_top = -300
	column.offset_bottom = -40
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 4)
	column.hide()
	return column

func _unhandled_input(event: InputEvent) -> void:
	if active or is_instance_valid(options):
		return
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventJoypadButton and event.pressed)
	if not pressed:
		return
	var back: bool = (event is InputEventKey and event.physical_keycode == KEY_ESCAPE) or Pad.face_button(event) == JOY_BUTTON_B
	if _menu_open:
		if back:
			get_viewport().set_input_as_handled()
			if is_instance_valid(saves):
				if not Transition.busy:
					saves.back_up()
			else:
				_show_menu(false)
		return
	get_viewport().set_input_as_handled()
	if back:
		_on_quit_pressed()
		return
	_show_menu(true)

func _press_text() -> void:
	if is_instance_valid(press):
		press.text = "Appuie sur un bouton" if Pad.showing() else "Appuie sur une touche"


func _show_menu(on: bool) -> void:
	_menu_open = on
	press.visible = not on
	choices.visible = on
	if on:
		Music.cue(430)
		Ink.pop(choices)
		play.grab_focus()

func _open_saves() -> void:
	if not ready_to_play or Transition.busy or active:
		return
	saves = SavePage.new()
	add_child(saves)
	choices.hide()
	saves.closed.connect(func():
		saves.queue_free()
		_show_menu(true))
	saves.picked.connect(launch)

const BROWN := Color("6e4a2f")

func _choice(parent: Node, copy: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = copy
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.flat = true
	b.custom_minimum_size = Vector2(320, 61)
	b.add_theme_font_size_override("font_size", 32)
	b.add_theme_color_override("font_outline_color", Ink.DARK)
	b.add_theme_constant_override("outline_size", 10)
	for key in ["normal", "hover", "focus", "pressed", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(key, StyleBoxEmpty.new())
		b.add_theme_color_override("font_" + key + "_color", BROWN if key in ["focus", "hover", "pressed", "hover_pressed"] else Ink.PAPER)
	b.add_theme_color_override("font_color", Ink.PAPER)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(b)
	var brush := Control.new()
	brush.show_behind_parent = true
	brush.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(brush)
	brush.draw.connect(func():
		if not b.has_focus() and not b.is_hovered():
			return
		var shape := PackedVector2Array([Vector2(-13,10),Vector2(268,-1),Vector2(252,7),Vector2(298,5),Vector2(276,14),Vector2(288,15),Vector2(257,45),Vector2(273,48),Vector2(192,51),Vector2(-6,59),Vector2(6,47),Vector2(-17,50),Vector2(1,36)])
		# Le coup de pinceau s'allonge, depuis le milieu, pour un texte long.
		var text_width := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
		var stretch := Vector2(maxf(1.0, (text_width + 50.0) / 280.0), 1.0)
		var left := 160.0 - 149.0 * stretch.x
		brush.draw_set_transform(Vector2(left + 2, 4), 0.0, stretch)
		brush.draw_colored_polygon(shape, Ink.DARK)
		brush.draw_set_transform(Vector2(left, 0), 0.0, stretch)
		brush.draw_colored_polygon(shape, Ink.GOLD))
	# Bouton survolé ou choisi : texte marron, contour blanc.
	var lit := func():
		var on := b.has_focus() or b.is_hovered()
		b.add_theme_color_override("font_outline_color", Color.WHITE if on else Ink.DARK)
		brush.queue_redraw()
	b.mouse_entered.connect(b.grab_focus)
	b.mouse_entered.connect(lit)
	b.focus_entered.connect(lit)
	b.focus_exited.connect(lit)
	b.mouse_exited.connect(lit)
	b.pressed.connect(func(): Music.cue(430))
	b.pressed.connect(action)
	return b

func _settings() -> void:
	if is_instance_valid(options):
		return
	options = preload("res://scripts/logbook.gd").new()
	add_child(options)
	options.open("settings")

## Ouvre cette partie-là. Le décor de l'accueil est celui de la partie chargée : pour une autre, il se reconstruit.
func launch(slot: int) -> void:
	if not ready_to_play or Transition.busy or active:
		return
	if slot == _built and (not Net.on() or Net.hosting()):
		Game.open_slot(slot)
		await Transition.play(begin)
	else:
		active = true
		await Transition.open_slot(slot)

## La partie chargée commence, ou reprend. À appeler pendant un fondu.
func begin() -> void:
	var first_day: bool = not Net.team[0].chosen if Net.on() else not Game.started()
	# En ligne, ceux qui commencent leur histoire la commencent ensemble.
	if first_day and Net.on():
		Transition.wait_for(Net.missing)
		await Net.gather("intro")
		Transition.wait_for(Callable())
	resume(world.player.spawn_point)
	# Une partie toute neuve commence à la maison ; on en sort sur le seuil.
	if first_day:
		world.player.arrive(world.burrow.doorstep(), Burrow.SPOT)
		world.settle_in(Den.new())
		world.play_intro()

## L'accueil s'efface et la partie reprend à cet endroit. À appeler pendant un fondu.
func resume(spot: Vector3) -> void:
	active = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.queue_free()
	if is_instance_valid(saves):
		saves.queue_free()
	shot.queue_free()
	world.player.camera.make_current()
	world.player.arrive(spot, world.SHOP_POS)
	world.enter_game()


func _on_quit_pressed() -> void:
	Music.quit_game()
