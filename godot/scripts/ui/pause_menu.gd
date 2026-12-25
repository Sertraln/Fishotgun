class_name PauseMenu
extends Control
## Menu pause : une page du carnet. À gauche, où en est la partie et qui la joue (son lapin, son nom, son arme) ;
## à droite, les boutons.

signal resume_pressed
signal menu_pressed
signal quit_pressed
signal ending_pressed

const Book := preload("res://scripts/logbook.gd")
## Les places d'une partie. shortcut: une seule est jouable, à remplir quand le jeu se jouera à plusieurs.
const SEATS := 4

var world: Node
var _facts: Array[Label] = []
var _seat: Panel
var _seat_look := ""
var _first: Button
var _photo_button: Button
var _name: LineEdit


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
	var card := Ink.scrap(sheet, 40, 88, 460, 150)
	card.draw.connect(func(): card.draw_texture(Book.TAPE, Vector2(179, -21)))
	for i in 6:
		var at := Vector2(26 + (i % 2) * 222, 22 + (i / 2) * 38)
		Ink.label(card, ["Moment", "Temps", "Écailles", "Fishodex", "Prises", "Sac"][i], 14, Ink.BLUE).position = at
		var fact := Ink.label(card, "", 19, Ink.INK)
		fact.position = at + Vector2(76, -4)
		_facts.append(fact)
	Ink.label(sheet, "Dans la partie", 20, Ink.RUST).position = Vector2(46, 252)
	_seat = Ink.scrap(sheet, 40, 282, 460, 112)
	for i in SEATS - 1:
		var free := Ink.scrap(sheet, 40 + i * 156, 408, 148, 72, Color("e6d3a4"))
		Ink.place(Ink.label(free, "Place libre", 15, Color("8d7a58"), HORIZONTAL_ALIGNMENT_CENTER), 0, 25, 148, 22)
	var actions: Array = [["Reprendre", resume_pressed.emit], ["Réglages", func(): world.hud.open_book("settings")], ["Mode photo", _photo], ["Scène de fin", ending_pressed.emit], ["Écran d'accueil", menu_pressed.emit], ["Quitter le jeu", quit_pressed.emit]]
	for i in actions.size():
		var b := Ink.button(sheet, actions[i][0], actions[i][1], Ink.GOLD if i == 0 else Ink.MINT, 21)
		Ink.place(b, 560, 88 + i * 67, 410, 54)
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
	var told := ["Jour %d, %02d:%02d" % [Game.day, int(h), int(fmod(h, 1.0) * 60.0)], "Pluie" if Game.is_raining() else "Beau temps", "%d \ue000" % Game.scales,
		"%d / %d" % [Game.unlocked.count(true), FishDB.count()], str(Game.catches), "%d / %d" % [Game.bag.size(), Game.bag_slots]]
	for i in told.size():
		_facts[i].text = told[i]
	_sit()
	# On ne photographie que dehors.
	_photo_button.disabled = world.interior != null


## Qui joue : le logo de son lapin, son nom (qu'on change en cliquant dessus), et ce qu'il a en main.
func _sit() -> void:
	var level := Weapons.level(Game.weapon) if Game.weapon else 0
	var look := "%s %s %d" % [Game.hero, Game.weapon, level]
	if look == _seat_look:
		return
	_seat_look = look
	for old in _seat.get_children():
		old.queue_free()
	var i := Kin.hero()
	var disc := Ink.panel(_seat, 16, 14, 84, 84, (Den.KIDS[i][1] as Color).lightened(0.35))
	disc.clip_contents = true
	var face := Ink.sticker(disc, "res://assets/ui/portraits/%s.png" % Game.hero, 8, -2, 90)
	face.size.x = 69
	_name = LineEdit.new()
	_name.text = Game.pseudo
	_name.max_length = 14
	_name.tooltip_text = "Change ton nom"
	_name.add_theme_font_size_override("font_size", 22)
	for key in ["font_color", "caret_color"]:
		_name.add_theme_color_override(key, Ink.INK)
	_name.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	_name.add_theme_stylebox_override("focus", Ink.focus_box())
	_name.text_changed.connect(func(copy: String):
		Game.pseudo = copy.strip_edges() if copy.strip_edges() else "Joueur 1"
		Game.save_soon())
	_name.text_submitted.connect(func(_copy): _first.grab_focus())
	_seat.add_child(_name)
	Ink.place(_name, 112, 18, 176, 34)
	Ink.label(_seat, "joue %s" % Kin.title(i), 17, Den.KIDS[i][1].darkened(0.35)).position = Vector2(114, 58)
	if Game.weapon.is_empty():
		Ink.place(Ink.label(_seat, "Pas encore d'arme", 14, Ink.BLUE, HORIZONTAL_ALIGNMENT_CENTER), 296, 44, 150, 22)
		return
	var gun := Weapons.icon(Game.weapon, level, Vector2i(136, 62))
	_seat.add_child(gun)
	gun.position = Vector2(304, 14)
	Ink.place(Ink.label(_seat, "%s, niv. %d" % [Weapons.LIST[Game.weapon].kind, level], 14, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER), 292, 80, 160, 20)
