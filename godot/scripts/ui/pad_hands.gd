class_name PadHands
extends CanvasLayer
## Le curseur des manettes : là où la souris est libre (pièces, menus, tables du casino), le stick droit promène une
## patte à la couleur de son joueur, et A clique ce qu'elle montre. Le stick gauche ou la croix la rangent.

## Aucun appareil n'a ce numéro : il marque la souris que nous imitons.
const HAND := 78
const SPEED := 1000.0
const ARROW := preload("res://assets/ui/souris.png")
const POINT := preload("res://assets/ui/souris_clic.png")

## Où est la patte de chaque manette, et celle qui a bougé en dernier.
var spots := {}
var _tilt := {}
var _latest := -1
var _art: Control


func _ready() -> void:
	layer = 99
	process_mode = Node.PROCESS_MODE_ALWAYS
	_art = Control.new()
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_art)
	_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_art.draw.connect(func():
		for pad: int in spots:
			var seat := Party.pads.find(pad)
			_art.draw_texture(POINT if _over() is BaseButton and pad == _latest else ARROW, spots[pad], Color.WHITE.lerp(Kin.SEATS[seat], 0.45) if seat >= 0 and Party.several() else Color.WHITE))


## Ce que montre la dernière patte qui a bougé, ou la souris ; null si personne ne montre rien.
func pointer() -> Variant:
	if spots.has(_latest):
		return spots[_latest]
	return get_viewport().get_mouse_position() if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE else null


func _over() -> Control:
	return get_viewport().gui_get_hovered_control()


func _free() -> bool:
	return (Input.mouse_mode == Input.MOUSE_MODE_VISIBLE or Pad.hid_cursor) and not Transition.busy and get_tree().get_nodes_in_group("no_hands").is_empty()


func _process(delta: float) -> void:
	if not _free():
		spots.clear()
	else:
		var screen := _art.get_viewport_rect().size
		for pad: int in _tilt:
			var push: Vector2 = _tilt[pad]
			if push.length() < 0.25:
				continue
			var from: Vector2 = spots.get(pad, screen / 2.0)
			var to := (from + push * push.length() * SPEED * delta).clamp(Vector2.ZERO, screen - Vector2(4, 4))
			spots[pad] = to
			_latest = pad
			var ev := InputEventMouseMotion.new()
			ev.device = HAND
			ev.position = to
			ev.global_position = to
			ev.relative = to - from
			get_viewport().push_input(ev, true)
	_art.queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion:
		if event.axis in [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]:
			var push: Vector2 = _tilt.get_or_add(event.device, Vector2.ZERO)
			push[0 if event.axis == JOY_AXIS_RIGHT_X else 1] = event.axis_value
			_tilt[event.device] = push
		elif event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y] and absf(event.axis_value) > 0.5:
			spots.erase(event.device)
	elif event is InputEventJoypadButton and spots.has(event.device):
		if event.button_index in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			spots.erase(event.device)
		elif event.button_index == JOY_BUTTON_A and event.device == _latest and _over():
			# Rien sous la patte : A garde son rôle habituel.
			get_viewport().set_input_as_handled()
			var ev := InputEventMouseButton.new()
			ev.device = HAND
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.button_mask = MOUSE_BUTTON_MASK_LEFT if event.pressed else 0
			ev.pressed = event.pressed
			ev.position = spots[event.device]
			ev.global_position = ev.position
			get_viewport().push_input.call_deferred(ev, true)
