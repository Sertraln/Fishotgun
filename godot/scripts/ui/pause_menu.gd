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

	var frame := Ink.panel(sheet, 28, 91, 474, 474, Ink.BLUE)
	_map = preload("res://scripts/lake_map.gd").new()
	frame.add_child(_map)
	Ink.place(_map, 5, 5, 464, 464)

	var card := Ink.scrap(sheet, 540, 91, 430, 108)
	card.draw.connect(func(): card.draw_texture(Book.TAPE, Vector2(164, -21)))
	_info = Ink.label(card, "", 20, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Ink.place(_info, 0, 6, 430, 100)
	var actions: Array = [["Reprendre", resume_pressed.emit], ["Réglages", func(): world.hud.open_book("settings")], ["Scène de fin", ending_pressed.emit], ["Écran d'accueil", menu_pressed.emit], ["Quitter le jeu", quit_pressed.emit]]
	for i in actions.size():
		var b := Ink.button(sheet, actions[i][0], actions[i][1], Ink.GOLD if i == 0 else Ink.MINT, 21)
		Ink.place(b, 540, 222 + i * 66, 430, 52)
		if i == 0:
			_first = b
	Ink.wear(sheet)


func open() -> void:
	refresh()
	_first.grab_focus()


func refresh() -> void:
	var h := Game.time_of_day
	_info.text = "Jour %d   •   %02d:%02d\n%s" % [Game.day, int(h), int(fmod(h, 1.0) * 60.0), Ink.stock()]
	_map.follow(world.player,world.hud.pin)
