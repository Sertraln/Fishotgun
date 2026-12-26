class_name JoinCall
extends CanvasLayer
## Une manette de plus est branchée : « Appuyez sur X pour rejoindre », avec le bouton de cette manette-là.
## L'appel reste quelques secondes ; ensuite, on rejoint depuis la pause.

const STAY := 12.0

var world: Node3D
var _pad := -1
var _left := 0.0
var _line: Control


func _init(w: Node3D) -> void:
	world = w
	layer = 40


func _ready() -> void:
	Input.joy_connection_changed.connect(_plugged)
	call_out(Party.waiting())


func _plugged(pad: int, on: bool) -> void:
	if on:
		call_out(Party.waiting())
	elif pad == _pad:
		_left = 0.0


func call_out(pad: int) -> void:
	if pad < 0:
		return
	_pad = pad
	_left = STAY
	if _line:
		_line.queue_free()
	_line = Ink.scrap(self, 0, 0, 430, 58)
	var row := Ink.press_line(_line, "Appuyez sur", JOY_BUTTON_X, "pour rejoindre", 22, Pad.kind(pad), Ink.INK)
	Ink.place(row, 0, 0, 430, 58)
	_line.position = Vector2((get_viewport().get_visible_rect().size.x - 430.0) / 2.0, 150)
	_line.hide()


func _process(delta: float) -> void:
	if not _line:
		return
	# Pendant une scène, l'appel attend.
	var show_: bool = _left > 0.0 and world.player and world.player.controls_enabled and not Transition.busy and not world.preview
	if show_ and not _line.visible:
		Ink.pop(_line)
	_line.visible = show_
	if show_:
		_left -= delta


func _input(event: InputEvent) -> void:
	if _line and _line.visible and event is InputEventJoypadButton and event.pressed and event.device == _pad and event.button_index == JOY_BUTTON_X:
		get_viewport().set_input_as_handled()
		_left = 0.0
		if Party.join(_pad):
			Music.sfx("catch")
			world.hud.toast("P%d rejoint la partie !" % Party.size())
			call_out(Party.waiting())
