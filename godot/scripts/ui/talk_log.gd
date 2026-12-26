class_name TalkLog
extends CanvasLayer
## « Ce qui s'est dit » : les dernières répliques, avec ce qu'on a répondu, pour relire ce qu'on a raté.
## S'ouvre avec L partout (Y à la manette pendant un dialogue), ou depuis la pause. Le jeu attend derrière.

const WIDE := 880.0
const HIGH := 600.0
const SPEED := 900.0

var _list: ScrollContainer
var _was_paused := false
var _mouse := Input.MOUSE_MODE_VISIBLE
var _mode := Node.PROCESS_MODE_ALWAYS
var _focus: Control


static func toggle() -> void:
	var tree := Dialogue.get_tree()
	var open: Node = tree.get_first_node_in_group("talk_log")
	if open:
		open.close()
	elif Dialogue.past and not Transition.busy and tree.get_first_node_in_group("world"):
		tree.root.add_child(TalkLog.new())


func _ready() -> void:
	add_to_group("talk_log")
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_was_paused = get_tree().paused
	get_tree().paused = true
	# Les bulles continuent d'habitude pendant la pause.
	_mode = Dialogue.process_mode
	Dialogue.process_mode = Node.PROCESS_MODE_PAUSABLE
	_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_focus = get_viewport().gui_get_focus_owner()
	var root := Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veil := ColorRect.new()
	veil.color = Color("031627c9")
	root.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sheet := Ink.scrap(root, 0, 0, WIDE, HIGH)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	Ink.label(sheet, "Ce qui s'est dit", 34, Ink.RUST).position = Vector2(40, 22)
	var shut := Ink.button(sheet, Ink.key("back", "Fermer"), close, Ink.MINT, 18)
	Ink.place(shut, WIDE - 250, 24, 214, 48)
	_list = ScrollContainer.new()
	_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sheet.add_child(_list)
	Ink.place(_list, 40, 92, WIDE - 70, HIGH - 122)
	var all := VBoxContainer.new()
	all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	all.add_theme_constant_override("separation", 9)
	_list.add_child(all)
	var before := ""
	for one: Array in Dialogue.past:
		# Le nom ne se répète pas quand la même personne continue.
		if one[0] and one[0] != before:
			_line(all, one[0], 19, Ink.RUST, 14)
		before = one[0]
		_line(all, one[1], 22, Ink.INK, 0)
		if one[2]:
			_line(all, "Toi : " + one[2], 22, Ink.BLUE, 4)
			before = ""
	Ink.pop(sheet)
	shut.grab_focus()
	# Le plus récent d'abord sous les yeux.
	await get_tree().process_frame
	await get_tree().process_frame
	_list.scroll_vertical = 1000000


func _line(all: Node, copy: String, px: int, color: Color, above: int) -> void:
	var l := Ink.label(all, copy, px, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = WIDE - 110
	var room := StyleBoxEmpty.new()
	room.content_margin_top = above
	l.add_theme_stylebox_override("normal", room)


func _process(delta: float) -> void:
	var push := Input.get_axis("ui_up", "ui_down")
	if push == 0.0 and Input.get_connected_joypads():
		var stick := Input.get_joy_axis(Pad.last, JOY_AXIS_RIGHT_Y)
		push = stick if absf(stick) > 0.25 else 0.0
	_list.scroll_vertical += roundi(push * SPEED * delta)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("relire") or event.is_action_pressed("pause") or Pad.face_button(event) in [JOY_BUTTON_Y, JOY_BUTTON_B]:
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action("ui_up") or event.is_action("ui_down"):
		get_viewport().set_input_as_handled()


func close() -> void:
	if is_queued_for_deletion():
		return
	Dialogue.process_mode = _mode
	get_tree().paused = _was_paused
	Input.mouse_mode = _mouse
	if is_instance_valid(_focus):
		_focus.grab_focus()
	queue_free()
