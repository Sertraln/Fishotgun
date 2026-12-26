class_name SavePage
extends Control
## Avant de jouer, les pages du carnet : d'abord laquelle des trois parties, puis seul ou en coop, ou en ligne ; et là,
## créer la partie ou rejoindre avec un code, puis la salle d'attente (net.gd).
## Une place libre montre un dessin au crayon ; il prend ses couleurs quand l'histoire commence.

signal picked(slot: int)
signal closed

const Book := preload("res://scripts/logbook.gd")
const EMPTY := preload("res://assets/ui/parties/neuf.png")
## L'image de chaque étape de l'histoire (Quests.saga_step), la dernière servant à toutes les suivantes.
## shortcut: une seule étape est illustrée, à compléter ici quand les autres images existeront.
const SCENES := [preload("res://assets/ui/parties/etape_0.png")]
const SCREENS := {"one": preload("res://assets/ui/parties/ecran.png"), "mine": preload("res://assets/ui/parties/chez_toi.png"), "theirs": preload("res://assets/ui/parties/chez_lui.png")}
const YELLOW := Color("ffe14d")

var _sheet: Control
## La partie choisie, ou -1 tant qu'on la choisit.
var _slot := -1
## Celle qu'on demande d'effacer, ou -1.
var _erasing := -1
var _online := false
var _typed: LineEdit
var _said: Label
var _tiles: Array[Button] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color("031627c9")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	Net.changed.connect(_net_changed)
	Net.failed.connect(_net_failed)
	Net.stuck.connect(_net_stuck)
	Net.started.connect(func(): picked.emit(_slot))
	_slots(Game.slot())


## Une page neuve, avec son titre et son bouton de retour.
func _page(title: String, long: float) -> void:
	if _sheet:
		_sheet.queue_free()
	_sheet = Control.new()
	add_child(_sheet)
	Ink.place(_sheet, 0, 0, 1020, 604)
	_sheet.set_anchors_and_offsets_preset(PRESET_CENTER, PRESET_MODE_KEEP_SIZE)
	_sheet.draw.connect(Book.draw_cover.bind(_sheet, [[Book.DAMP, Vector2(560, 14)], [Book.COFFEE, Vector2(868, 500)]], long))
	Ink.label(_sheet, title, 38, Ink.RUST).position = Vector2(32, 21)
	var back := Ink.button(_sheet, "Retour", back_up, Ink.PAPER, 20)
	back.name = "Retour"
	Ink.place(back, 40, 536, 150, 46)


## Revient d'un cran : la question, puis les parties, puis l'accueil.
func back_up() -> void:
	if _erasing >= 0:
		_slots(_erasing)
	elif Net.on():
		Net.leave()
		_door()
	elif _online:
		# Arrête aussi une recherche en cours.
		Net.leave()
		_pick(_slot)
	elif _slot >= 0:
		_slots(_slot)
	else:
		closed.emit()


func _slots(focus: int) -> void:
	_slot = -1
	_erasing = -1
	_page("Tes parties", 292.0)
	for i in Game.SLOTS:
		var seen := Game.peek(i)
		var card := _card("Partie%d" % (i + 1), 40 + i * 320, 98, 300, 372, _pick.bind(i))
		_print(card, EMPTY if seen.is_empty() else SCENES[mini(int(seen.get("step", 0)), SCENES.size() - 1)], Rect2(14, 14, 272, 204))
		Ink.label(card, "Partie %d" % (i + 1), 28, Ink.RUST).position = Vector2(20, 228)
		if seen.is_empty():
			Ink.label(card, "Place libre", 20, Color("8d7a58")).position = Vector2(20, 272)
			Ink.label(card, "Une nouvelle histoire", 20, Ink.INK).position = Vector2(20, 302)
		else:
			Ink.label(card, "Jour %d" % seen.day, 20, Ink.INK).position = Vector2(20, 272)
			Ink.label(card, "Fishodex : %d / %d" % [seen.species, FishDB.count()], 20, Ink.INK).position = Vector2(20, 302)
			_head(card, seen.hero, Vector2(208, 226))
			var erase := Ink.button(_sheet, "Effacer", _ask.bind(i), Color("e6d3a4"), 16)
			erase.name = "Effacer%d" % (i + 1)
			Ink.place(erase, 210 + i * 320, 478, 124, 36)
		if i == focus:
			card.grab_focus()
	Ink.wear(_sheet)


## Le lapin de P1, dans son rond.
func _head(card: Control, hero: String, at: Vector2) -> void:
	var who := maxi(0, Kin.LIST.find_custom(func(one): return one.id == hero))
	var disc := Ink.panel(card, at.x, at.y, 70, 70, (Den.KIDS[who][1] as Color).lightened(0.35))
	disc.clip_contents = true
	Ink.sticker(disc, "res://assets/ui/portraits/%s.png" % Kin.LIST[who].id, 5, 0, 78).size.x = 60


func _ask(i: int) -> void:
	_erasing = i
	_page("Effacer la partie %d ?" % (i + 1), 460.0)
	_print(Ink.scrap(_sheet, 360, 104, 300, 232), SCENES[0], Rect2(14, 14, 272, 204))
	var warn := Ink.label(_sheet, "Tout ce qu'elle contient sera perdu : les poissons, les écailles, l'histoire.", 22, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.place(warn, 60, 362, 900, 30)
	var keep := Ink.button(_sheet, "La garder", back_up, Ink.GOLD, 23)
	keep.name = "Garder"
	Ink.place(keep, 260, 420, 240, 56)
	var gone := Ink.button(_sheet, "L'effacer", func():
		Game.erase_slot(i)
		_slots(i), Ink.RED, 23)
	gone.name = "Effacer"
	Ink.place(gone, 520, 420, 240, 56)
	Ink.wear(_sheet)
	keep.grab_focus()


func _pick(i: int) -> void:
	_slot = i
	_online = false
	_page("Partie %d : tu joues comment ?" % (i + 1), 560.0)
	var here := _card("Ici", 40, 98, 460, 416, picked.emit.bind(i))
	var far := _card("EnLigne", 520, 98, 460, 416, _door)
	for one: Array in [[here, "Seul ou en coop", "Devant cet écran : seul, ou jusqu'à quatre côte à côte. Une manette de plus peut rejoindre à tout moment."],
			[far, "Multi en ligne", "Chacun chez soi, sur son écran. Tu reçois un code à donner à tes amis."]]:
		Ink.place(Ink.label(one[0], one[1], 30, Ink.RUST, HORIZONTAL_ALIGNMENT_CENTER), 0, 282, 460, 40)
		var told := Ink.label(one[0], "", 19, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER)
		told.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Ink.place(told, 34, 328, 392, 76)
		told.text = one[2]
	_screen(here, SCREENS.one, Rect2(64, 34, 332, 187))
	# Une ligne de pêche va d'un écran à l'autre.
	_screen(far, SCREENS.mine, Rect2(30, 36, 210, 118))
	_screen(far, SCREENS.theirs, Rect2(222, 126, 210, 118))
	var wire := Control.new()
	wire.mouse_filter = MOUSE_FILTER_IGNORE
	far.add_child(wire)
	wire.draw.connect(func():
		var line := PackedVector2Array()
		for k in 25:
			line.append(Vector2(134, 178).bezier_interpolate(Vector2(134, 262), Vector2(190, 262), Vector2(222, 206), k / 24.0))
		wire.draw_polyline(line, Ink.INK, 3.0, true))
	Ink.wear(_sheet)
	here.grab_focus()


# --- En ligne --------------------------------------------------------------------------------

## Créer la partie, ou rejoindre celle d'un autre.
func _door() -> void:
	_online = true
	# C'est cette partie-là qu'on joue chez les autres : son lapin et son nom s'affichent dans la salle d'attente.
	Game.open_slot(_slot)
	_page("Multi en ligne", 380.0)
	Ink.label(_sheet, "Ton nom", 20, Ink.RUST).position = Vector2(48, 108)
	var name_ := _field(150, 98, 300, Game.pseudo, 14)
	name_.name = "Nom"
	name_.text_changed.connect(func(copy: String):
		Game.pseudo = copy.strip_edges() if copy.strip_edges() else "Joueur 1"
		Game.save_soon())
	var make := Ink.scrap(_sheet, 40, 160, 440, 356)
	var enter := Ink.scrap(_sheet, 500, 160, 480, 356)
	for one: Array in [[make, "Créer la partie", "Tu es P1. Tu reçois un code à donner à tes amis : ils te rejoignent, et tu lances la partie."],
			[enter, "Rejoindre un ami", "Tape le code qu'il t'a donné."]]:
		Ink.label(one[0], one[1], 28, Ink.RUST).position = Vector2(26, 18)
		var told := Ink.label(one[0], "", 19, Ink.INK)
		told.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Ink.place(told, 26, 62, one[0].size.x - 52, 90)
		told.text = one[2]
	var go := Ink.button(_sheet, "Créer", func():
		_said.text = "Je prépare ton code…"
		Net.host(), Ink.GOLD, 26)
	go.name = "Creer"
	Ink.place(go, 66, 430, 388, 60)
	_typed = _field(526, 252, 268, "", 13)
	_typed.name = "Code"
	_typed.placeholder_text = "ABCD-1234-XYZ"
	_typed.add_theme_font_size_override("font_size", 23)
	_typed.size.y = 58
	_typed.text_changed.connect(func(copy: String):
		_typed.text = Net.tidy(copy)
		_typed.caret_column = _typed.text.length())
	_typed.text_submitted.connect(func(_copy): _join())
	var paste := Ink.button(_sheet, "Coller", func():
		_typed.text = Net.tidy(DisplayServer.clipboard_get()), Color("e6d3a4"), 19)
	Ink.place(paste, 806, 256, 148, 50)
	_tiles.clear()
	# Sans clavier, on compose le code signe par signe.
	for k in Net.LETTERS.length() + 1 if Pad.showing() else 0:
		var letter := Net.LETTERS[k] if k < Net.LETTERS.length() else "←"
		var tile := Ink.button(_sheet, letter, func():
			_typed.text = Net.tidy(_typed.text + letter if letter != "←" else _typed.text.trim_suffix("-").left(-1)), Ink.PAPER, 15)
		_tiles.append(tile)
		Ink.place(tile, 526 + (k % 11) * 39, 320 + (k / 11) * 35, 36, 28)
	var ask := Ink.button(_sheet, "Rejoindre", _join, Ink.MINT, 26)
	ask.name = "Rejoindre"
	Ink.place(ask, 526, 430, 428, 60)
	_said = Ink.label(_sheet, "", 18, Color("a03a2c"), HORIZONTAL_ALIGNMENT_CENTER)
	_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Ink.place(_said, 206, 526, 640, 62)
	Ink.wear(_sheet)
	go.grab_focus()


func _field(x: float, y: float, w: float, copy: String, most: int) -> LineEdit:
	var made := LineEdit.new()
	made.text = copy
	made.max_length = most
	made.add_theme_font_size_override("font_size", 22)
	for key in ["font_color", "caret_color"]:
		made.add_theme_color_override(key, Ink.INK)
	made.add_theme_color_override("font_placeholder_color", Color("b7a377"))
	var paper := Ink.box(Color("fffaf0"), Ink.INK, 2, 0)
	paper.content_margin_left = 14
	made.add_theme_stylebox_override("normal", paper)
	made.add_theme_stylebox_override("focus", Ink.focus_box())
	_sheet.add_child(made)
	Ink.place(made, x, y, w, 40)
	return made


func _join() -> void:
	_said.text = "Je cherche la partie…"
	Net.join(_typed.text)


func _net_failed(why: String) -> void:
	if _online:
		_door()
		_said.text = why


## La box de P1 ne laisse pas entrer : il faut lui donner un code à son tour. On continue d'essayer pendant ce temps.
func _net_stuck(back: String) -> void:
	if not _online:
		return
	_said.text = "J'essaie toujours d'entrer…"
	if _sheet.has_node("CopierRetour"):
		return
	# À la place du clavier de la manette, qui a fini de servir.
	for tile in _tiles:
		tile.queue_free()
	var told := Ink.label(_sheet, "", 17, Ink.INK)
	told.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Ink.place(told, 526, 316, 428, 48)
	told.text = "La box de ton ami bloque. Donne-lui ce code de retour, à taper sur sa page :"
	Ink.label(_sheet, back, 27, Ink.RUST).position = Vector2(526, 377)
	var copy := Ink.button(_sheet, "Copier", func(): DisplayServer.clipboard_set(back), Ink.MINT, 19)
	copy.name = "CopierRetour"
	Ink.place(copy, 842, 372, 112, 44)
	Ink.wear(_sheet)
	copy.grab_focus()


func _net_changed() -> void:
	if _online and Net.on():
		_lobby()


## La salle d'attente : le code, qui est là, et P1 qui lance.
func _lobby() -> void:
	var mine := Net.seat()
	_page("La partie de %s" % Net.team[0].name, 520.0)
	var slip := Ink.scrap(_sheet, 40, 98, 940, 128)
	Ink.label(slip, "Code à donner", 18, Ink.RUST).position = Vector2(26, 16)
	var big := Ink.label(slip, Net.code, 38, Ink.INK)
	big.position = Vector2(26, 46)
	var copy := Ink.button(_sheet, "Copier", func(): DisplayServer.clipboard_set(Net.code), Ink.MINT, 20)
	copy.name = "Copier"
	Ink.place(copy, 470, 146, 116, 48)
	var told := Ink.label(slip, "", 16, Ink.INK)
	told.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	told.add_theme_constant_override("line_spacing", -2)
	Ink.place(told, 566, 18, 352, 96)
	told.text = "Chacun joue sa propre partie, dans le même village. Personne n'abîme la sauvegarde des autres." if not Net.hosting() \
		else {"internet": "Il marche partout. Il contient ton adresse internet : ne le donne qu'à tes amis.",
			"retour": "Il contient ton adresse internet : ne le donne qu'à tes amis. Si l'un d'eux reste bloqué dehors, son jeu lui affiche un code de retour, à taper en bas à droite.",
			"maison": "Il marche pour ceux qui sont sur le même réseau que toi."}[Net.reach]
	for i in Party.MOST:
		var card := Ink.scrap(_sheet, 40 + i * 238, 244, 226, 236, Ink.CARD if i < Net.team.size() else Color("e6d3a4"))
		if i >= Net.team.size():
			Ink.place(Ink.label(card, "Place libre", 20, Color("8d7a58"), HORIZONTAL_ALIGNMENT_CENTER), 0, 100, 226, 30)
			continue
		var one: Dictionary = Net.team[i]
		var tag := Ink.label(card, "P%d%s" % [i + 1, "  c'est toi" if i == mine else ""], 18, Ink.PAPER)
		Ink.stroke(tag, 6)
		var back := Ink.box(Kin.SEATS[i], Ink.DARK, 3, 3)
		back.set_content_margin_all(3)
		back.content_margin_left = 11
		back.content_margin_right = 11
		tag.add_theme_stylebox_override("normal", back)
		tag.position = Vector2(16, 14)
		if one.chosen:
			_head(card, Kin.LIST[one.hero].id, Vector2(78, 60))
		else:
			Ink.place(Ink.label(card, "?", 58, Ink.FADED, HORIZONTAL_ALIGNMENT_CENTER), 78, 54, 70, 76)
		Ink.place(Ink.label(card, one.name if one.name else "Joueur %d" % (i + 1), 21, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER), 0, 142, 226, 30)
		var twin: bool = one.chosen and Net.team.any(func(other): return other != one and other.chosen and other.hero == one.hero)
		if i == mine and twin:
			var swap := Ink.button(card, "Autre lapin", func():
				Party.give(0, range(4).filter(func(h): return not Net.team.any(func(other): return other.chosen and other.hero == h))[0])
				Game.save()
				Net.tell({"hero": Kin.hero()}), Ink.RED, 17)
			swap.name = "Autre"
			Ink.place(swap, 38, 180, 150, 38)
		else:
			Ink.place(Ink.label(card, Kin.title(one.hero) if one.chosen else "Lapin à choisir", 16, Color("a03a2c") if twin else Color("8d7a58"), HORIZONTAL_ALIGNMENT_CENTER), 0, 182, 226, 24)
	if Net.hosting() and Net.reach == "retour" and Net.team.size() < Party.MOST:
		Ink.label(_sheet, "Code de retour d'un ami bloqué", 15, Ink.RUST).position = Vector2(716, 494)
		var back_ := _field(712, 518, 168, "", 13)
		back_.name = "Retour2"
		back_.add_theme_font_size_override("font_size", 17)
		var open := func():
			back_.text = Net.tidy(back_.text)
			back_.modulate = Color("9fe0a8") if Net.let_in(back_.text) else Color("ff9d8c")
		back_.text_submitted.connect(func(_copy): open.call())
		Ink.place(Ink.button(_sheet, "Ouvrir", open, Ink.MINT, 17), 888, 516, 88, 42)
	var focus := copy
	if Net.hosting() or Net.playing:
		var go := Ink.button(_sheet, "Un lapin chacun !" if Net.clash() else "Lancer la partie" if Net.hosting() else "Entrer dans la partie", func():
			if Net.hosting():
				Net.start()
			else:
				picked.emit(_slot), Color("f5a33b"), 26)
		go.name = "Lancer"
		go.disabled = Net.clash()
		Ink.place(go, 340, 508, 340, 62)
		if not go.disabled:
			focus = go
	else:
		Ink.place(Ink.label(_sheet, "P1 va lancer la partie…", 24, Ink.RUST, HORIZONTAL_ALIGNMENT_CENTER), 210, 522, 600, 36)
	Ink.wear(_sheet)
	focus.grab_focus()


## Une fiche qu'on choisit d'un bloc. Celle qu'on vise se soulève, cernée de jaune.
func _card(called: String, x: float, y: float, w: float, h: float, action: Callable) -> Button:
	var b := Button.new()
	b.name = called
	for state in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_sheet.add_child(b)
	Ink.place(b, x, y, w, h)
	b.pivot_offset = b.size / 2.0
	var paper := Ink.scrap(b, 0, 0, w, h)
	var ring := Panel.new()
	ring.mouse_filter = MOUSE_FILTER_IGNORE
	ring.add_theme_stylebox_override("panel", Ink.focus_box())
	paper.add_child(ring)
	Ink.place(ring, -2, -2, w + 4, h + 4)
	ring.hide()
	var aim := func(on: bool):
		ring.visible = on
		b.z_index = int(on)
		b.create_tween().tween_property(b, "scale", Vector2.ONE * (1.03 if on else 1.0), 0.12)
		b.create_tween().tween_property(b, "rotation", -0.012 if on else 0.0, 0.12)
	b.focus_entered.connect(aim.bind(true))
	b.focus_exited.connect(aim.bind(false))
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(func(): Music.cue(430))
	b.pressed.connect(action)
	return b


func _print(card: Control, image: Texture2D, rect: Rect2) -> void:
	var photo := TextureRect.new()
	photo.texture = image
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.mouse_filter = MOUSE_FILTER_IGNORE
	card.add_child(photo)
	Ink.place(photo, rect.position.x, rect.position.y, rect.size.x, rect.size.y)
	photo.draw.connect(func(): photo.draw_rect(Rect2(Vector2.ZERO, rect.size), Ink.INK, false, 3.0))


## Un petit téléviseur : son image, son cadre de bois et son pied.
func _screen(card: Control, image: Texture2D, rect: Rect2) -> void:
	var set_ := Control.new()
	set_.mouse_filter = MOUSE_FILTER_IGNORE
	card.add_child(set_)
	Ink.place(set_, rect.position.x, rect.position.y, rect.size.x, rect.size.y)
	set_.draw.connect(func():
		var foot := Vector2(rect.size.x / 2.0, rect.size.y)
		set_.draw_style_box(Ink.box(Color("7a4f30"), Ink.INK, 3, 0), Rect2(foot + Vector2(-34, 4), Vector2(68, 22)))
		set_.draw_style_box(Ink.box(Color("a8703f"), Ink.INK, 3, 0), Rect2(Vector2(-12, -12), rect.size + Vector2(24, 24))))
	_print(set_, image, Rect2(Vector2.ZERO, rect.size))
