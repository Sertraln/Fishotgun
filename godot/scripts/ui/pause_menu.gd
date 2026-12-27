class_name PauseMenu
extends Control
## Menu pause : une page du carnet. À gauche, où en est la partie et qui la joue (son lapin, son nom, son arme) ;
## à droite, les boutons.

signal resume_pressed
signal menu_pressed
signal quit_pressed
signal ending_pressed

const Book := preload("res://scripts/logbook.gd")

var world: Node
var _facts: Array[Label] = []
var _seat: Panel
var _seat_look := ""
## Les places de P2 à P4, et ce que leur manette peut faire ici.
var _mates: Array[Panel] = []
var _how: VBoxContainer
var _first: Button
var _photo_button: Button
var _talk_button: Button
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
	for i in 7:
		# Chaque nom au-dessus de sa valeur : rien ne se touche, même au jour 100.
		var at := Vector2([26, 108, 200, 350, 26, 200, 350][i], 20 if i < 4 else 80)
		var head := Ink.label(card, ["Jour", "Heure", "Temps", "Sac", "Écailles", "Fishodex", "Prises"][i], 16, Ink.RUST)
		head.position = at
		var fact := Ink.label(card, "", 20, Ink.INK)
		fact.position = at + Vector2(0, 21)
		_facts.append(fact)
	Ink.label(sheet, "Dans la partie", 20, Ink.RUST).position = Vector2(46, 252)
	_seat = Ink.scrap(sheet, 40, 282, 460, 112)
	for i in Party.MOST - 1:
		_mates.append(Ink.scrap(sheet, 40 + i * 156, 408, 148, 72, Color("e6d3a4")))
	_how = VBoxContainer.new()
	_how.add_theme_constant_override("separation", 6)
	sheet.add_child(_how)
	Ink.place(_how, 40, 488, 460, 60)
	Party.changed.connect(refresh)
	Net.changed.connect(refresh)
	Input.joy_connection_changed.connect(func(_pad, _on): _sit_mates())
	var actions: Array = [["Reprendre", resume_pressed.emit], ["Réglages", func(): world.hud.open_book("settings")], ["Mode photo", _photo], ["Relire les dialogues", TalkLog.toggle], ["Scène de fin", ending_pressed.emit], ["Écran d'accueil", menu_pressed.emit], ["Quitter le jeu", quit_pressed.emit]]
	for i in actions.size():
		var b := Ink.button(sheet, actions[i][0], actions[i][1], Ink.GOLD if i == 0 else Ink.MINT, 21)
		Ink.place(b, 560, 88 + i * 66, 410, 54)
		if i == 0:
			_first = b
		elif i == 2:
			_photo_button = b
		elif i == 3:
			_talk_button = b
	Ink.wear(sheet)


## La manette d'un autre s'assoit, change de lapin ou s'en va.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventJoypadButton or not event.pressed:
		return
	var seat := Party.pads.find(event.device)
	if event.button_index == JOY_BUTTON_X and seat > 0:
		Party.leave(seat)
	elif event.button_index == JOY_BUTTON_X and (seat < 0 or not Party.several()):
		Party.join(event.device)
	elif event.button_index == JOY_BUTTON_Y and seat > 0:
		Party.swap(seat)
	else:
		return
	Music.sfx("catch")
	get_viewport().set_input_as_handled()


func _sit_mates() -> void:
	for i in _mates.size():
		var card := _mates[i]
		for old in card.get_children():
			old.queue_free()
		var seat := i + 1
		card.self_modulate = Color.WHITE
		if Net.on():
			_sit_far(card, i)
			continue
		if seat >= Party.size():
			Ink.place(Ink.label(card, "Place libre", 15, Color("8d7a58"), HORIZONTAL_ALIGNMENT_CENTER), 0, 25, 148, 22)
			continue
		_mate(card, seat, Party.hero(seat), Kin.title(Party.hero(seat)))
	for old in _how.get_children():
		old.free()
	if Net.on():
		Ink.label(_how, "En ligne, code %s. La pause n'arrête que toi." % Net.code, 16, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var free := Input.get_connected_joypads().filter(func(pad): return not pad in Party.pads or not Party.several())
	if free and Party.size() < Party.MOST:
		Ink.press_line(_how, "Appuyez sur", JOY_BUTTON_X, "pour rejoindre", 16, Pad.kind(free[0]), Ink.INK)
	if Party.several():
		var row := Ink.press_line(_how, "P2 à P4 :", JOY_BUTTON_Y, "Autre lapin", 16, Pad.kind(Party.pads[1]), Ink.INK)
		Ink.press_line(row, "", JOY_BUTTON_X, "Partir", 16, Pad.kind(Party.pads[1]), Ink.INK)
	if _how.get_child_count() == 0:
		Ink.label(_how, "Branche une manette pour jouer à plusieurs.", 16, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER)


func _mate(card: Panel, seat: int, who: int, called: String) -> void:
	var disc := Ink.panel(card, 9, 9, 52, 52, (Den.KIDS[who][1] as Color).lightened(0.35))
	disc.clip_contents = true
	var face := Ink.sticker(disc, "res://assets/ui/portraits/%s.png" % Kin.LIST[who].id, 4, -1, 58)
	face.size.x = 44
	var tag := Ink.label(card, "P%d" % (seat + 1), 15, Ink.PAPER)
	Ink.stroke(tag, 6)
	var back := Ink.box(Kin.SEATS[seat], Ink.DARK, 3, 3)
	back.set_content_margin_all(2)
	back.content_margin_left = 9
	back.content_margin_right = 9
	tag.add_theme_stylebox_override("normal", back)
	tag.position = Vector2(68, 8)
	var line := Ink.label(card, called, 14, Ink.INK)
	Ink.place(line, 68, 42, 76, 22)
	line.clip_text = true


## En ligne : les autres joueurs, à leur numéro.
func _sit_far(card: Panel, i: int) -> void:
	var others := range(Net.team.size()).filter(func(k): return k != Net.seat())
	if i >= others.size():
		Ink.place(Ink.label(card, "Place libre", 15, Color("8d7a58"), HORIZONTAL_ALIGNMENT_CENTER), 0, 25, 148, 22)
		return
	var one: Dictionary = Net.team[others[i]]
	_mate(card, others[i], one.hero, one.name if one.name else Kin.title(one.hero))


func _photo() -> void:
	if PhotoMode.allowed(world):
		PhotoMode.open(world)


func open() -> void:
	refresh()
	_first.grab_focus()


func refresh() -> void:
	var h := Game.time_of_day
	var told := [str(Game.day), "%02d:%02d" % [int(h), int(fmod(h, 1.0) * 60.0)], "Pluie" if Game.is_raining() else "Beau temps", "%d / %d" % [Game.bag.size(), Game.bag_slots],
		"%s \ue000" % Ink.short(Game.scales), "%d / %d" % [Game.unlocked.count(true), FishDB.count()], Ink.short(Game.catches)]
	for i in told.size():
		_facts[i].text = told[i]
	_sit()
	_sit_mates()
	# On ne photographie que dehors.
	_photo_button.disabled = world.interior != null
	_talk_button.disabled = Dialogue.past.is_empty()


## Qui joue : le logo de son lapin, son nom (qu'on change en cliquant dessus), et ce qu'il a en main.
func _sit() -> void:
	var level := Weapons.level(Game.weapon) if Game.weapon else 0
	var number := Net.seat()
	var look := "%s %s %d %d" % [Game.hero, Game.weapon, level, number]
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
	# La même étiquette qu'au choix du lapin.
	var tag := Ink.label(_seat, "P%d  %s" % [number + 1, Kin.title(i)], 17, Ink.PAPER)
	Ink.stroke(tag, 6)
	var back := Ink.box(Kin.SEATS[number], Ink.DARK, 3, 3)
	back.set_content_margin_all(4)
	back.content_margin_left = 11
	back.content_margin_right = 11
	tag.add_theme_stylebox_override("normal", back)
	tag.position = Vector2(112, 56)
	if Game.weapon.is_empty():
		Ink.place(Ink.label(_seat, "Pas encore d'arme", 15, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER), 296, 44, 150, 22)
		return
	var gun := Weapons.icon(Game.weapon, level, Vector2i(136, 62))
	_seat.add_child(gun)
	gun.position = Vector2(304, 14)
	Ink.place(Ink.label(_seat, "%s, niv. %d" % [Weapons.LIST[Game.weapon].name, level], 14, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER), 286, 80, 166, 20)
