class_name StopPick
extends Control
## « On va où ? » dans la vue de celui qui a appelé le FishoBus, à plusieurs sur le même écran : les autres jouent
## pendant qu'il choisit. Seul, c'est la grande page du carnet (logbook.gd).

## Un arrêt, TERMINUS, ou null pour rester.
signal chosen(what: Variant)

const TERMINUS := "terminus"
const WIDE := 330.0
const ROW := 38.0
## Un quart d'écran, quand on joue à quatre.
const TALL := 330.0

var world: Node3D
var who: CharacterBody3D
## [ce qu'on choisit, son nom]
var rows := []
var _at := 0
var _lines: Array[Label] = []
var _backs: Array[Panel] = []
var _sheet: Panel
var _title: Label


func _init(w: Node3D, one: CharacterBody3D, here: BusStop) -> void:
	world = w
	who = one
	for stop: BusStop in w.bus_stops:
		if stop != here and stop.known():
			rows.append([stop, stop.stop_name])
	if Game.gps:
		rows.append([TERMINUS, "Terminus"])
	rows.append([null, "Rester ici"])


func _ready() -> void:
	# Le HUD continue pendant la pause, pas ce choix.
	process_mode = PROCESS_MODE_PAUSABLE
	mouse_filter = MOUSE_FILTER_IGNORE
	var row := minf(ROW, (TALL - 62.0) / rows.size() - 4.0)
	_sheet = Ink.scrap(self, 0, 0, WIDE, 62.0 + rows.size() * (row + 4.0))
	_title = Ink.label(_sheet, "On va où ?", 24, Ink.RUST, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.place(_title, 0, 10, WIDE, 34)
	for i in rows.size():
		var back := Ink.panel(_sheet, 16, 50 + i * (row + 4.0), WIDE - 32, row, Ink.GOLD)
		_backs.append(back)
		var line := Ink.label(_sheet, "", 22, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER)
		Ink.place(line, 16, back.position.y, WIDE - 32, row)
		line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_lines.append(line)
	_aim(0)


## Pas maintenant, et pourquoi.
func refuse(why: String) -> void:
	_title.text = why
	Music.sfx("knock")


func _aim(i: int) -> void:
	_title.text = "On va où ?"
	_at = posmod(i, rows.size())
	for k in rows.size():
		_backs[k].visible = k == _at
		Ink.button_prompt(_lines[k], ("[E]   " if k == _at else "") + rows[k][1], "interact", Party.padded(who.seat), Party.pads[who.seat])


func _process(_delta: float) -> void:
	var pane: Rect2 = world.split.frame_of(who)
	visible = world.split.parted() and not world.hushed
	_sheet.position = Vector2(pane.position.x + 26.0, pane.end.y - _sheet.size.y - 14.0)
	if not visible:
		return
	var step := int(Input.is_action_just_pressed(Party.act(who.seat, "move_back"))) - int(Input.is_action_just_pressed(Party.act(who.seat, "move_forward")))
	if step:
		_aim(_at + step)
		Music.cue(430)
	elif Input.is_action_just_pressed(Party.act(who.seat, "interact")) or Input.is_action_just_pressed(Party.act(who.seat, "jump")):
		chosen.emit(rows[_at][0])


func _input(event: InputEvent) -> void:
	if not visible or Party.seat_of(event) != who.seat:
		return
	if event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
		_aim(_at + (1 if event.button_index == JOY_BUTTON_DPAD_DOWN else -1))
		Music.cue(430)
	elif event.is_action_pressed("pause"):
		chosen.emit(null)
	else:
		return
	get_viewport().set_input_as_handled()
