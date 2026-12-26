class_name SavePage
extends Control
## Avant de jouer, deux pages du carnet : d'abord laquelle des trois parties, puis à combien d'écrans.
## Une place libre montre un dessin au crayon ; il prend ses couleurs quand l'histoire commence.

signal picked(slot: int, online: bool)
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


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color("031627c9")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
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
	_page("Partie %d : tu joues comment ?" % (i + 1), 560.0)
	var here := _card("Ici", 40, 98, 460, 416, picked.emit.bind(i, false))
	var far := _card("EnLigne", 520, 98, 460, 416, picked.emit.bind(i, true))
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
