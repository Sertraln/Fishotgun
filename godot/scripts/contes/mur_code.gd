class_name MurCode
extends CanvasLayer
## Le mur des anciennes taupes : trois grilles de neuf cases. On allume les cases, on pousse ; le mur s'ouvre ou s'efface.

signal finished(right: bool)

const TINTS := [Color("e5534b"), Color("4b8fe5"), Color("f2c230")]
var _on := [0, 0, 0]
var _want := []


static func read(world: Node3D, want: Array) -> bool:
	var made := MurCode.new()
	made._want = want
	made.layer = 7
	world.add_child(made)
	var right: bool = await made.finished
	made.queue_free()
	return right


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.03, 0.06, 0.72)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sheet := Control.new()
	add_child(sheet)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	Ink.panel(sheet, -420, -210, 840, 420, Color("5f6980"), Color("2a2f3d"))
	var first: Button = null
	for g in 3:
		for c in 9:
			var b := Button.new()
			sheet.add_child(b)
			Ink.place(b, -366 + 256 * g + 74 * (c % 3), -166 + 74 * int(c / 3.0), 68, 68)
			b.pressed.connect(func():
				_on[g] ^= 1 << c
				Music.sfx("knock")
				_dye(b, g, c))
			_dye(b, g, c)
			if first == null:
				first = b
	Ink.place(Ink.button(sheet, "Pousser le mur", _push, Ink.GOLD, 22), -180, 118, 230, 56)
	Ink.place(Ink.button(sheet, "Partir", func(): finished.emit(false), Ink.PAPER, 20), 66, 118, 120, 56)
	first.grab_focus()


func _dye(b: Button, g: int, c: int) -> void:
	var lit: bool = _on[g] >> c & 1
	for look: String in ["normal", "hover", "pressed", "focus"]:
		var box := Ink.box(TINTS[g] if lit else Color("3d4456"), Color.WHITE if look == "focus" else Color("1d2029"), 5 if look == "focus" else 3, 2)
		if look == "focus":
			box.draw_center = false
		b.add_theme_stylebox_override(look, box)


func _push() -> void:
	if _on == _want:
		finished.emit(true)
		return
	Music.sfx("slam")
	_on = [0, 0, 0]
	var i := 0
	for b: Button in find_children("*", "Button", true, false):
		if i < 27:
			_dye(b, int(i / 9.0), i % 9)
		i += 1


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		finished.emit(false)
