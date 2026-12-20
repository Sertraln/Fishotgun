extends Node
## Écran d'accueil façon Animal Crossing : le village en fond, vu par une caméra
## qui tourne lentement, et seulement le logo par-dessus. Une touche pour commencer.

const WORLD_SCENE := "res://scenes/world.tscn"

var _press: Label
var _started := false
var _t := 0.0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Music.play_menu()
	var world: Node = (load(WORLD_SCENE) as PackedScene).instantiate()
	world.title_mode = true
	add_child(world)

	var ui := CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	var logo := TextureRect.new()
	logo.texture = load("res://assets/textures/logo_color.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.anchor_left = 0.5
	logo.anchor_right = 0.5
	logo.offset_left = -330
	logo.offset_right = 330
	logo.offset_top = 40
	logo.offset_bottom = 440
	ui.add_child(logo)
	set_meta("logo", logo)

	_press = Label.new()
	_press.text = "Appuie sur une touche"
	_press.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_press.anchor_left = 0.5
	_press.anchor_right = 0.5
	_press.anchor_top = 1.0
	_press.anchor_bottom = 1.0
	_press.offset_left = -300
	_press.offset_right = 300
	_press.offset_top = -130
	_press.offset_bottom = -80
	_press.add_theme_font_size_override("font_size", 34)
	_press.add_theme_color_override("font_color", Color(1, 0.97, 0.86))
	_press.add_theme_color_override("font_outline_color", Color(0.36, 0.26, 0.18))
	_press.add_theme_constant_override("outline_size", 12)
	ui.add_child(_press)


func _process(delta: float) -> void:
	_t += delta
	_press.modulate.a = 0.55 + 0.45 * sin(_t * 3.0)
	# Le logo flotte doucement.
	var logo := get_meta("logo") as Control
	logo.position.y = 40 + sin(_t * 1.3) * 6.0


func _unhandled_input(event: InputEvent) -> void:
	if _started:
		return
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventJoypadButton and event.pressed)
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventKey and event.physical_keycode == KEY_ESCAPE:
		get_tree().quit()
		return
	_started = true
	Transition.play(func(): get_tree().change_scene_to_file(WORLD_SCENE))
