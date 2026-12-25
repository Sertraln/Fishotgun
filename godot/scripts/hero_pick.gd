class_name HeroPick
extends Control
## Le choix du lapin, vu d'au-dessus du panier : on survole un petit pour le connaître, on clique dessus,
## et on confirme en bas. Aux flèches ou à la manette, on passe de l'un à l'autre.

## À cette distance de sa tête (en pixels), la souris survole un petit.
const REACH := 105.0

var _cam: Camera3D
var _babies: Array[Node3D]
## Combien chacun se dresse, de 0 à 1 : intro.gd s'en sert pour les poser.
var _lift: Array
var _picked := Kin.hero()
var _over := -1
var _shown := -1
var _card: Panel
var _name: Label
var _coat: Label
var _about: Label
var _tag: Label
var _go: Button


## Rend la place du lapin choisi dans Kin.LIST.
func pick(cam: Camera3D, babies: Array[Node3D], lift: Array) -> int:
	_cam = cam
	_babies = babies
	_lift = lift
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var ask := Ink.label(self, "Qui es-tu, dans cette histoire ?", 38, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.stroke(ask, 10)
	Ink.place(ask, 0, 34, size.x, 54)
	_card = Ink.scrap(self, size.x - 430, 190, 380, 270)
	var corner := Node2D.new()
	_card.add_child(corner)
	_name = Ink.name_tag(corner)
	_coat = Ink.label(_card, "", 20, Color("a3581c"))
	_about = Ink.label(_card, "", 22, Ink.DARK)
	for l: Label in [_coat, _about]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Ink.place(_coat, 30, 40, 320, 56)
	Ink.place(_about, 30, 104, 320, 150)
	# Le nom flotte aussi au-dessus de sa tête.
	_tag = Ink.label(self, "", 24, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.stroke(_tag, 9)
	_tag.size = Vector2(240, 34)
	var chosen := [false]
	_go = Ink.button(self, "", func(): chosen[0] = true, Color("f5a33b"), 26)
	Ink.place(_go, size.x / 2.0 - 170, size.y - 92, 340, 60)
	_go.grab_focus()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.35)
	_show(_picked)
	while not chosen[0]:
		await get_tree().process_frame
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	Music.sfx("catch")
	for i in 4:
		_lift[i] = 0.0
	queue_free()
	return _picked


func _head(i: int) -> Vector2:
	return _cam.unproject_position(_babies[i].to_global(Vector3.UP * 1.5))


func _show(i: int) -> void:
	if i == _shown:
		return
	_shown = i
	Music.cue(520 + 90 * i, 1.2)
	var one: Dictionary = Kin.LIST[i]
	Ink.name_it(_name, Kin.title(i))
	_coat.text = one.coat
	_about.text = one.about
	Ink.pop(_card)


func _process(delta: float) -> void:
	_show(_over if _over >= 0 else _picked)
	_go.text = "Incarner %s" % Kin.title(_picked)
	_tag.text = Kin.title(_shown)
	_tag.position = _head(_shown) - Vector2(120, 142)
	for i in 4:
		_lift[i] = move_toward(_lift[i], 1.0 if i == _shown else (0.45 if i == _picked else 0.0), delta * 5.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		var near := range(4)
		near.sort_custom(func(a, b): return _head(a).distance_to(event.position) < _head(b).distance_to(event.position))
		_over = near[0] if _head(near[0]).distance_to(event.position) < REACH else -1
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _over >= 0:
			_picked = _over
			Music.sfx("knock")
			accept_event()


func _input(event: InputEvent) -> void:
	# Avant les boutons, qui prendraient les flèches pour eux. Les petits sont rangés de gauche à droite à l'écran.
	var way := int(event.is_action_pressed("ui_right")) - int(event.is_action_pressed("ui_left"))
	if way == 0:
		return
	var row := range(4)
	row.sort_custom(func(a, b): return _head(a).x < _head(b).x)
	_picked = row[posmod(row.find(_picked) + way, 4)]
	_over = -1
	get_viewport().set_input_as_handled()
