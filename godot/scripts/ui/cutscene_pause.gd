class_name CutscenePause
extends CanvasLayer
## Échap pendant une cinématique : l'image se fige sous un voile léger. « Reprendre », ou passer la scène.
## À ajouter à la scène qui joue ; ses minuteries doivent s'arrêter avec le jeu (create_timer(…, false)).

## Ce que fait « Passer la scène ». Sans elle, le bouton n'est pas proposé.
var skip := Callable()
var _sheet: Control
var _mouse := Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	name = "CutscenePause"
	layer = 70
	process_mode = Node.PROCESS_MODE_ALWAYS
	# En ligne, celui qui mène la passe pour tous.
	Net.cut.connect(func():
		resume()
		while Transition.busy:
			await get_tree().process_frame
		if skip.is_valid() and not is_queued_for_deletion():
			skip.call())


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause") or Transition.busy:
		return
	# B passe les répliques : il referme la pause, mais ne l'ouvre pas.
	if Pad.face_button(event) == JOY_BUTTON_B and not _sheet:
		return
	get_viewport().set_input_as_handled()
	if _sheet:
		resume()
	else:
		_open()


func _open() -> void:
	get_tree().paused = true
	# Ces deux-là continuent d'habitude pendant la pause.
	for one: Node in [Dialogue, Music]:
		one.process_mode = Node.PROCESS_MODE_PAUSABLE
	_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_sheet = Control.new()
	add_child(_sheet)
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veil := ColorRect.new()
	veil.color = Color(0.03, 0.04, 0.12, 0.45)
	_sheet.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	_sheet.add_child(column)
	column.add_theme_constant_override("separation", 14)
	var go_on := Ink.button(column, "Reprendre", resume, Ink.GOLD, 30)
	go_on.custom_minimum_size = Vector2(320, 68)
	if skip.is_valid() and not Net.leading():
		Ink.stroke(Ink.label(column, "%s fait avancer la scène pour tous" % Net.leader(), 20, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER), 7)
	elif skip.is_valid():
		Ink.button(column, "Passer la scène", func():
			resume()
			if Net.scene:
				Net.cut_short()
			else:
				skip.call(), Ink.PAPER, 20).custom_minimum_size.y = 46
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	go_on.grab_focus()


func resume() -> void:
	if not _sheet:
		return
	_sheet.queue_free()
	_sheet = null
	for one: Node in [Dialogue, Music]:
		one.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	Input.mouse_mode = _mouse
