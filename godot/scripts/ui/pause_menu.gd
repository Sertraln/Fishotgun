class_name PauseMenu
extends Control
## Menu pause : une page du carnet, comme les réglages. La carte du village à gauche (avec le
## lapin, la boutique, le casino et les arrêts de bus), les infos et les boutons à droite.

signal resume_pressed
signal menu_pressed
signal quit_pressed
signal ending_pressed

const Book := preload("res://scripts/logbook.gd")

var world: Node
var _map: Control
var _info: Label
var _first: Button
var _photo_button: Button


func _init(w: Node) -> void:
	world = w


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color("031627c9")
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sheet := Control.new()
	add_child(sheet)
	Ink.place(sheet, 0, 0, 1020, 604)
	sheet.set_anchors_and_offsets_preset(PRESET_CENTER, PRESET_MODE_KEEP_SIZE)
	sheet.draw.connect(func(): Book.draw_cover(sheet, [[Book.DAMP, Vector2(330, 20)], [Book.COFFEE, Vector2(850, 470)], [Book.SPOTS, Vector2(520, 545)]], 200.0))
	Ink.label(sheet, "PAUSE", 38, Ink.RUST).position = Vector2(32, 21)

	_map = preload("res://scripts/lake_map.gd").framed(sheet)

	var card := Ink.scrap(sheet, 540, 91, 430, 108)
	card.draw.connect(func(): card.draw_texture(Book.TAPE, Vector2(164, -21)))
	_info = Ink.label(card, "", 20, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Ink.place(_info, 0, 6, 430, 100)
	var actions: Array = [["Reprendre", resume_pressed.emit], ["Réglages", func(): world.hud.open_book("settings")], ["Mode photo", _photo], ["Scène de fin", ending_pressed.emit], ["Écran d'accueil", menu_pressed.emit], ["Quitter le jeu", quit_pressed.emit]]
	for i in actions.size():
		var b := Ink.button(sheet, actions[i][0], actions[i][1], Ink.GOLD if i == 0 else Ink.MINT, 21)
		Ink.place(b, 540, 216 + i * 58, 430, 47)
		if i == 0:
			_first = b
		elif i == 2:
			_photo_button = b
	Ink.wear(sheet)


func _photo() -> void:
	if PhotoMode.allowed(world):
		PhotoMode.open(world)


func open() -> void:
	refresh()
	_first.grab_focus()


func refresh() -> void:
	var h := Game.time_of_day
	_info.text = "Jour %d   •   %02d:%02d\n%d \ue000" % [Game.day, int(h), int(fmod(h, 1.0) * 60.0), Game.scales]
	_map.follow(world.player, world.hud.pin, world._outside if world.interior else null)
	# On ne photographie que dehors.
	_photo_button.disabled = world.interior != null
