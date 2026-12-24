extends Control
## Interface commune au menu principal, au journal et à la boutique.
signal closed
signal waypoint(lake: int)

var page := ""
var sheet: Panel
var selected := 0
var focus_before: Control
var message := ""
var explorer: CharacterBody3D
## Où il est entré, quand il est dans une pièce : c'est là que la carte le montre.
var outside: Variant = null
var marker: Node3D
var waiting_key := ""
## Page du Fishobus : tous les arrêts, celui où l'on attend, puis celui qui a été choisi.
var bus_stops: Array[BusStop] = []
var bus_here: BusStop
var bus_goal: BusStop
## Le lapin a choisi le Terminus, que montre le GPS du Don.
var terminus := false
var keep_focus := ""

func open(which: String) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	focus_before = get_viewport().gui_get_focus_owner()
	if focus_before:
		focus_before.release_focus()
	var shade := ColorRect.new()
	shade.color = Color("031627c9")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	selected = maxi(0, Game.unlocked.find(true))
	Game.save_failed.connect(_error)
	get_viewport().size_changed.connect(_resized)
	_show(which)
	Ink.pop(sheet)

## La jauge « Rendu DS » a plus de niveaux dans une grande fenêtre.
func _resized() -> void:
	if page == "settings" and settings_tab == 1:
		_show("settings")

func _error() -> void:
	message = "Échec de la sauvegarde"
	if page == "settings":
		Ink.label(sheet, message, 18, Ink.RED).position = Vector2(370, 517)

func _input(event: InputEvent) -> void:
	if not waiting_key.is_empty() and event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		var key: int = event.physical_keycode
		if key != KEY_ESCAPE:
			var busy := false
			for action in ["bag","bait","fishodex","map","curios","quests","photo","interact","jump","sprint","move_forward","move_back","move_left","move_right","skip_hour"]:
				if action != waiting_key and InputMap.event_is_action(event,action):
					busy = true
			if busy:
				message = "Touche déjà utilisée"
			else:
				Game.rebind(waiting_key,key)
				Game.save_soon()
		waiting_key = ""
		_show("settings")
		return
	# Dans le carnet, la croix sert à se déplacer entre les boutons : elle ne le ferme pas (B oui).
	var dpad: bool = event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
	if event.is_action_pressed("pause") or (not dpad and ((page == "dex" and event.is_action_pressed("fishodex")) or (page == "map" and event.is_action_pressed("map")) or (page == "finds" and event.is_action_pressed("curios")) or (page == "bag" and event.is_action_pressed("bag")))):
		get_viewport().set_input_as_handled()
		_close()

func _close() -> void:
	if page == "settings":
		Game.save()
	if is_instance_valid(focus_before) and focus_before.is_visible_in_tree():
		focus_before.grab_focus()
	closed.emit()
	queue_free()

func _show(which: String) -> void:
	page = which
	if sheet:
		remove_child(sheet)
		sheet.queue_free()
	sheet = Panel.new()
	sheet.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sheet)
	Ink.place(sheet, 0, 0, 1020, 604)
	sheet.set_anchors_and_offsets_preset(PRESET_CENTER, PRESET_MODE_KEEP_SIZE)
	sheet.draw.connect(_draw_book)
	var title: String = {"dex":"FISHODEX", "shop":"LA BOUTIQUE", "map":"CARTE DES LACS", "settings":"RÉGLAGES", "finds":"CLINS D'ŒIL", "bag":"SAC", "bus":"LIGNES DU FISHOBUS"}[page]
	if page in BOOK:
		_book_tabs()
	else:
		Ink.label(sheet, title, 38, Ink.GOLD).position = Vector2(32, 21)
	Ink.place(Ink.button(sheet, Ink.key("back", "Rester" if page == "bus" else "Fermer"), _close, Ink.PAPER, 17), 797, 20, 193, 49)
	if page not in ["settings", "bus"]:
		Ink.label(sheet, "%d \ue000" % Game.scales, 22, Ink.MINT).position = Vector2(672 if page in BOOK else 560, 32)
	match page:
		"settings": _settings()
		"map": _map()
		"bus": _bus()
		"shop": _shop()
		"dex": _dex()
		"finds": _finds()
		"bag": _bag()
	if message:
		Ink.label(sheet, message, 17, Ink.GOLD).position = Vector2(34, 562)
		message = ""
	_inkify(sheet)
	Ink.wear(sheet)
	# La page se reconstruit à chaque action : on garde la sélection à la manette.
	if keep_focus:
		var again := sheet.get_node_or_null(keep_focus) as Button
		if again and not again.disabled and Pad.showing():
			again.grab_focus()
		keep_focus = ""

## Carnet de pêcheur usé : textures en pixel art, 1 texel = 3 pixels d'interface.
const COVER := preload("res://assets/ui/carnet/cover.png")
const TAPE := preload("res://assets/ui/carnet/tape.png")
const COFFEE := preload("res://assets/ui/carnet/coffee.png")
const DAMP := preload("res://assets/ui/carnet/damp.png")
const SPOTS := preload("res://assets/ui/carnet/ink.png")
const CIRCLE := preload("res://assets/ui/carnet/circle.png")
const MARKER := preload("res://assets/ui/carnet/marker.png")
const TEXEL := 3.0
const MARGIN := Color("b8493f")
const CARD := Ink.CARD
const CARD_HIDDEN := Color("dccba6")

## Pages reliées par les onglets du carnet.
const BOOK := ["bag", "dex", "finds"]

## Chaque page a ses propres taches, dans les zones sans petit texte.
const STAINS := {
	"dex": [[COFFEE, Vector2(498, 494)], [DAMP, Vector2(330, 66)]],
	"bag": [[COFFEE, Vector2(470, 494)], [DAMP, Vector2(330, 66)]],
	"finds": [[COFFEE, Vector2(858, 500)], [SPOTS, Vector2(250, 548)]],
	"map": [[DAMP, Vector2(636, 34)]],
	"bus": [[COFFEE, Vector2(860, 470)], [DAMP, Vector2(636, 34)]],
	"shop": [[COFFEE, Vector2(836, 490)], [DAMP, Vector2(120, 500)], [SPOTS, Vector2(720, 96)]],
	"settings": [[DAMP, Vector2(560, 14)], [COFFEE, Vector2(120, 494)], [SPOTS, Vector2(600, 530)]],
}

const INK_MAP := {
	"fff4d8": Color("38291f"),
	"a4e5be": Color("215543"),
	"ffc66a": Color("8f4015"),
	"a4c6ca": Color("6b5840"),
}

## Les textes pensés pour un fond sombre passent en encre sur le papier.
## Les étiquettes posées sur des boutons ou des cartes gardent leurs couleurs.
func _inkify(root: Node) -> void:
	for child in root.get_children():
		if child is Button:
			continue
		if child is Label:
			var tint: Color = (child as Label).get_theme_color("font_color")
			var key: String = tint.to_html(false)
			if INK_MAP.has(key):
				(child as Label).add_theme_color_override("font_color", INK_MAP[key])
			elif tint.get_luminance() > 0.6:
				(child as Label).add_theme_color_override("font_color", tint.darkened(0.45))
		elif child is Panel and child != sheet:
			continue
		_inkify(child)

func _draw_book() -> void:
	draw_cover(sheet, STAINS[page], 0.0 if page in BOOK else 345.0 if page == "map" else 430.0 if page == "bus" else 261.0)

## La couverture du carnet et ses taches, sous une page de 1020 x 604. title : fin du soulignage du titre, 0 sans titre.
static func draw_cover(c: CanvasItem, stains: Array, title: float) -> void:
	c.draw_texture(COVER, Vector2(-24, -24))
	for stain in stains:
		c.draw_texture(stain[0], stain[1])
	c.draw_texture(TAPE, Vector2(465, -21))
	if title <= 0.0:
		return
	# Titre souligné deux fois au crayon rouge, en petites marches.
	for line: Array in [[Vector2(34, 69), title - 34.0], [Vector2(52, 75), title - 92.0]]:
		var step: float = line[1] / 3.0
		for i in 3:
			c.draw_rect(Rect2(line[0] + Vector2(i * step, -i * TEXEL), Vector2(step, TEXEL)), MARGIN)

## Fiche de papier collée sur la page.
func _scrap(x: float, y: float, w: float, h: float, tint := CARD) -> Panel:
	return Ink.scrap(sheet, x, y, w, h, tint)

var settings_tab := 0

func _settings_tab(i: int) -> void:
	settings_tab = i
	_show("settings")

func _settings() -> void:
	_tabs(["Son et jeu", "Graphismes", "Touches"], settings_tab, _settings_tab)
	match settings_tab:
		0:
			_gauges([
				["Musique", 0, 100, Game.music, func(v: float): Game.music = int(v)],
				["Effets", 0, 100, Game.effects, func(v: float): Game.effects = int(v)],
				["Ambiance", 0, 100, Game.ambience, func(v: float): Game.ambience = int(v)],
				["Sensibilité souris", 4, 40, Game.mouse_sensitivity * 100, func(v: float): Game.mouse_sensitivity = v / 100.0],
			])
			_switches(400, [["free_camera", "Caméra", "libre", "fixe"], ["use_real_clock", "Heure", "réelle", "du jeu"]])
		1:
			_gauges([["Rendu DS", 0, DSScreen.coarsest(), DSScreen.current(), func(v: float): DSScreen.choose(int(v))]])
			_switches(238, [
				["outlines", "Contours noirs", "oui", "non"], ["fullscreen", "Plein écran", "oui", "non"],
				["motion", "Animations", "oui", "non"],
			])
		2: _keys()

## Une jauge par ligne : nom, minimum, maximum, valeur, puis ce qu'elle règle.
func _gauges(rows: Array) -> void:
	for i in rows.size():
		var row: Array = rows[i]
		var y := 172 + i * 54
		Ink.label(sheet, row[0], 24).position = Vector2(75, y)
		var bar := HSlider.new()
		bar.min_value = row[1]
		bar.max_value = row[2]
		bar.step = 1
		bar.value = row[3]
		sheet.add_child(bar)
		Ink.place(bar, 380, y, 435, 34)
		bar.add_theme_stylebox_override("slider", Ink.box(Ink.BLUE, Ink.DARK, 2, 0))
		bar.add_theme_stylebox_override("grabber_area", Ink.box(Ink.GOLD, Ink.DARK, 2, 0))
		var value := Ink.label(sheet, str(int(bar.value)), 24, Ink.GOLD)
		value.position = Vector2(840, y)
		bar.value_changed.connect(func(v: float):
			value.text = str(int(v))
			row[4].call(v)
			Music.apply_volume()
			Game.save_soon())

## Boutons à deux états, deux par ligne : variable de Game, nom, texte si oui, texte si non.
func _switches(top: float, rows: Array) -> void:
	for i in rows.size():
		var s: Array = rows[i]
		var b := Ink.button(sheet, "%s : %s" % [s[1], s[2] if Game.get(s[0]) else s[3]], _toggle.bind(s[0]), Ink.MINT, 19)
		b.name = "Switch_" + s[0]
		Ink.place(b, 75 + (i % 2) * 435, top + (i / 2) * 60, 400, 49)


func _keys() -> void:
	var how := "Les boutons de la manette sont fixes." if Pad.showing() else "Choisis une action, puis appuie sur sa nouvelle touche."
	Ink.label(sheet,how,18,Ink.PAPER).position = Vector2(75,175)
	for i in 8:
		var action: String = ["interact","bait","bag","fishodex","map","curios","quests","photo"][i]
		var copy := Ink.key(action, ["Agir","Appâts","Sac","Fishodex","Carte","Clins d'œil","Quêtes","Photo"][i])
		var b := Ink.button(sheet,copy,_wait.bind(action),Ink.PAPER,16)
		Ink.place(b,75+218*(i%4),222+56*(i/4),208,48)
	var moves := "[Stick G]   Bouger   •   [RT]   Courir   •   [A]   Sauter   •   [Stick D]   Caméra" if Pad.showing() else "[ZQSD]   Bouger   •   [Maj]   Courir   •   [Espace]   Sauter"
	Ink.label(sheet,moves,17,Ink.MINT).position = Vector2(75,402)

func _wait(action: String) -> void:
	waiting_key = action
	Ink.label(sheet,"Appuie sur une touche.",18,Ink.RED).position = Vector2(75,437)

func _toggle(key: String) -> void:
	Game.set(key,not Game.get(key))
	Game.save_soon()
	keep_focus = "Switch_" + key
	if key == "outlines":
		DSScreen.apply()
	if key == "fullscreen":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if Game.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	_show("settings")

func _dex() -> void:
	_fish_board()
	var data := FishDB.get_fish(selected)
	var known := Game.unlocked[selected]
	var paper := _scrap(628, 95, 360, 405)
	paper.draw.connect(func():
		for i in 5:
			paper.draw_line(Vector2(15,252+i*19),Vector2(345,252+i*19),Color("527e8b50"),1)
		paper.draw_texture(TAPE, Vector2(129, -21)))
	var fish := Ink.sticker(paper, FishDB.image_path(selected), 95, 10, 170)
	if known:
		Ink.fish_sticker(fish, selected, 170, 1.06)
	else:
		Ink.cutout(fish, 170, Ink.Look.PRINT, 1.06)
	var title := Ink.label(paper, data.name if known else "Espèce inconnue", 24, Ink.DARK, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.place(title, 6, 155, 348, 36)
	if known:
		var record := "Record   %s" % BagBar.size_text(Game.best.get(data.id,data.cm))
		Ink.place(Ink.label(paper,record,16,Ink.BLUE,HORIZONTAL_ALIGNMENT_CENTER),5,197,350,27)
	var notes := Ink.label(paper, "", 16, Ink.NAVY, HORIZONTAL_ALIGNMENT_CENTER)
	notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Ink.place(notes, 14, 231, 332, 78)
	# La piste reste sous la description une fois l'espèce trouvée, en plus petit.
	notes.text = data.description if known else data.hint
	if known:
		var hint := Ink.label(paper, data.hint, 13, Ink.RUST, HORIZONTAL_ALIGNMENT_CENTER)
		Ink.place(hint, 4, 309, 352, 20)
	var rarity := FishDB.stats(selected)
	Ink.place(Ink.label(paper, Game.lake_name(data.get("only", [4, 0, 3, 7, 1][data.category])), 19, Ink.NAVY, HORIZONTAL_ALIGNMENT_CENTER), 4, 328, 352, 27)
	Ink.place(Ink.label(paper, rarity.label, 17, Ink.RARITY_TINTS[data.rarity][2], HORIZONTAL_ALIGNMENT_CENTER), 4, 363, 352, 27)
	_reward()

## Les poissons en autocollants sur la page, une rangée par famille.
func _fish_board() -> void:
	for row in FishDB.FAMILIES.size():
		var y := 84.0 + row * 85.0
		_family_line(row, y)
		for col in 6:
			var i := row * 6 + col
			_fish_slot(i, Rect2(31 + col * 97, y + 15, 92, 70))

## Nom de la famille écrit à la main, prolongé par un trait de crayon.
func _family_line(row: int, y: float) -> void:
	var title := Ink.label(sheet, FishDB.FAMILIES[row], 16, Color("8f4015"))
	title.position = Vector2(34, y - 3)
	var from := 46.0 + title.get_theme_font("font").get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var line := Control.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(line)
	line.draw.connect(func():
		var x := from
		while x < 606:
			line.draw_rect(Rect2(x, y + 9 + (3 if int(x / 90) % 3 == 1 else 0), 6, TEXEL), Color("a9814f"))
			x += 9)

func _fish_slot(i: int, rect: Rect2) -> void:
	var known := Game.unlocked[i]
	var b := Button.new()
	b.pressed.connect(_select.bind(i))
	b.pressed.connect(func(): Music.cue(430))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var hover := Ink.worn(MARKER, Color(1, 1, 1, 0.45), 2)
	hover.set_expand_margin_all(0)
	for state in ["normal", "disabled"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("focus", Ink.focus_box())
	sheet.add_child(b)
	Ink.place(b, rect.position.x, rect.position.y, rect.size.x, rect.size.y)
	if selected == i:
		b.draw.connect(func(): b.draw_texture(CIRCLE, ((rect.size - CIRCLE.get_size()) * 0.5).round()))
	var side := 76.0
	var image := Ink.sticker(b, FishDB.image_path(i), (rect.size.x - side) * 0.5, (rect.size.y - side) * 0.5 - 2, side)
	if not known:
		Ink.cutout(image, side, Ink.Look.PRINT, 1.12)
	else:
		Ink.fish_sticker(image, i, side, 1.12)

const CURIOS := preload("res://scripts/curios.gd").LIST

## Page des trouvailles : six par page, avec l'icône de l'objet une fois trouvé.
var finds_page := 0
const FINDS_PER_PAGE := 6

func _finds() -> void:
	var pages := ceili(CURIOS.size() / float(FINDS_PER_PAGE))
	for slot in FINDS_PER_PAGE:
		var i := finds_page * FINDS_PER_PAGE + slot
		if i >= CURIOS.size():
			break
		var entry: Dictionary = CURIOS[i]
		var found: bool = Game.curios.has(entry.id)
		var card := _scrap(73 + (slot % 2) * 465, 84 + (slot / 2) * 154, 445, 147, CARD if found else CARD_HIDDEN)
		if found:
			var icon := _curio_icon(entry.id)
			Ink.cutout(icon, 100, Ink.Look.STICKER)
			card.add_child(icon)
			icon.position = Vector2(10, 14)
		else:
			Ink.place(Ink.label(card, "?", 54, Color("9b8560"), HORIZONTAL_ALIGNMENT_CENTER), 10, 24, 100, 80)
		var title := Ink.label(card, entry.name if found else "???", 20, Ink.DARK)
		title.position = Vector2(114, 7)
		var note := Ink.label(card, "", 14 if found else 16, Ink.BLUE if found else Color("5c4730"))
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Ink.place(note, 114, 34, 320, 70 if found else 90)
		note.text = entry.note if found else entry.hint
		if found:
			# L'indice reste lisible une fois l'objet trouvé, en plus petit.
			var hint := Ink.label(card, "", 12, Color("a6531f"))
			hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			Ink.place(hint, 114, 107, 320, 32)
			hint.text = entry.hint
		if found and entry.id == "chat":
			# Le chat se range ou s'équipe depuis le carnet.
			var toggle := Ink.button(card, "Équipé" if Game.cat_gun else "Rangé", _toggle_cat, Ink.GOLD if Game.cat_gun else Ink.PAPER, 14)
			toggle.custom_minimum_size.y = 30
			Ink.place(toggle, 14, 100, 92, 30)
	_pager(finds_page, pages, 548, func(step: int):
		finds_page = posmod(finds_page + step, pages)
		_show("finds"))

## Flèches et numéro de page, au centre du carnet.
func _pager(current: int, pages: int, y: float, flip: Callable) -> void:
	if pages < 2:
		return
	Ink.place(Ink.label(sheet, "%d/%d" % [current + 1, pages], 18, Ink.DARK, HORIZONTAL_ALIGNMENT_CENTER), 466, y + 10, 94, 26)
	for side in 2:
		var b := Ink.button(sheet, "<" if side == 0 else ">", flip.bind(-1 if side == 0 else 1), Ink.MINT, 18)
		b.name = "Flip%d_%d" % [side, int(y)]
		b.custom_minimum_size.y = 40
		Ink.place(b, 410 if side == 0 else 560, y, 56, 40)

func _toggle_cat() -> void:
	Game.cat_gun = not Game.cat_gun
	Game.changed.emit()
	Game.save()
	message = "Chat équipé." if Game.cat_gun else "Chat rangé."
	_show("finds")


## Trois onglets en haut à gauche du carnet : le sac, le Fishodex et les clins d'œil.
func _book_tabs() -> void:
	var x := 30
	for t: Array in [["bag", "Sac  %d/%d" % [Game.bag.size(), Game.bag_slots], 150], ["dex", "Fishodex  %d/%d" % [Game.unlocked.count(true), FishDB.count()], 190], ["finds", "Clins d'œil  %d/%d" % [Game.curios.size(), CURIOS.size()], 230]]:
		var on: bool = page == t[0]
		var b := Ink.button(sheet, t[1], _show.bind(t[0]), Ink.GOLD if on else Ink.PAPER, 20 if on else 18)
		Ink.place(b, x, 16 if on else 22, t[2], 54 if on else 46)
		x += t[2] + 10

## Petite vue 3D de la trouvaille (le même modèle que dans le village).
func _curio_icon(id: String) -> SubViewportContainer:
	var maker: Node3D = preload("res://scripts/curios.gd").new()
	var box := Ink.model_view(Callable(maker, "_build_" + id))
	maker.free()
	return box


func _select(i: int) -> void:
	selected = i
	_show("dex")

func _reward() -> void:
	var n := Game.claimed
	if n == Game.GOALS.size():
		Ink.label(sheet, "Collection complète !" if Game.gps else "Collection complète ! Montre-la à Lionel, au casino.", 21, Ink.GOLD).position = Vector2(35, 523)
		return
	Ink.label(sheet, "Objectif : %d espèce%s" % [Game.GOALS[n], "s" if Game.GOALS[n] > 1 else ""], 21).position = Vector2(34, 522)
	var prize := Ink.button(sheet, "Prime : %d \ue000" % Game.PRIZES[n], _trade.bind("claim"), Ink.GOLD, 17)
	prize.disabled = Game.unlocked.count(true) < Game.GOALS[n]
	Ink.place(prize, 629, 509, 358, 49)

func _trade(action: String) -> void:
	match action:
		"all":
			message = "Tout est vendu   +%d \ue000" % Game.total_value()
			Game.sell()
		"claim":
			message = "Prime encaissée !"
			Game.claim()
		_:
			Game.buy(action)
			message = "Achat effectué !"
	Music.cue(790, 1.8)
	_show(page)

## La boutique en quatre onglets pour ne pas tout afficher d'un coup.
var shop_tab := 0

func _shop_tab(i: int) -> void:
	shop_tab = i
	_show("shop")

func _tabs(names: Array, current: int, pick: Callable) -> void:
	for i in names.size():
		var b := Ink.button(sheet, names[i], pick.bind(i), Ink.GOLD if i == current else Ink.PAPER, 19)
		Ink.place(b, 73 + i * 200, 96, 186, 46)

func _shop() -> void:
	_tabs(["Vendre", "Armes", "Appâts", "Équipement"], shop_tab, _shop_tab)
	match shop_tab:
		0: _counter()
		1: _armory()
		2: _tackle()
		3: _supplies()

## Le comptoir : une étiquette de prix sous chaque prise.
func _counter() -> void:
	var card := _scrap(40, 156, 940, 262)
	var count := maxi(Game.bag_slots, Game.bag.size())
	var side := minf(118.0, (900.0 - (count - 1) * 10.0) / count)
	var x := (940.0 - count * (side + 10.0) + 10.0) / 2.0
	for i in count:
		var p := BagBar.slot(card, i, side)
		p.position = Vector2(x + i * (side + 10.0), 58)
		if i >= Game.bag.size():
			p.modulate.a = 0.45
			continue
		var b := Ink.button(card, "%d \ue000" % Game.price(Game.bag[i]), _sell.bind(i), Ink.GOLD, 17 if side > 95.0 else 14)
		b.custom_minimum_size.y = 40
		Ink.place(b, p.position.x, 66 + side, side, 40)
		b.tooltip_text = "Vendre"
	Ink.label(card, "Ton sac" if Game.bag else "Ton sac est vide. Le lac, lui, est plein.", 20, Ink.DARK).position = Vector2(26, 16)
	var drawer := _scrap(40, 430, 560, 100)
	Ink.cutout(Ink.sticker(drawer, "res://assets/ui/icones/coquillage.png", 22, 16, 66), 66, Ink.Look.STICKER, 1.16)
	Ink.label(drawer, "%d trouvaille%s de plage" % [Game.shells, "s" if Game.shells > 1 else ""], 20, Ink.DARK).position = Vector2(106, 20)
	Ink.label(drawer, "25 \ue000 pièce", 16, Ink.BLUE).position = Vector2(106, 52)
	var all := Ink.button(sheet, "Tout vendre\n+%d \ue000" % Game.total_value(), _trade.bind("all"), Ink.GOLD, 20)
	all.disabled = Game.total_value() == 0
	Ink.place(all, 620, 434, 358, 88)

func _sell(slot: int) -> void:
	message = "Vendu !   +%d \ue000" % Game.price(Game.bag[slot])
	Game.sell(slot)
	_show("shop")

## Icône en pixel art, découpée comme un poisson du Fishodex.
func _pixel_icon(parent: Node, id: String, x: float, y: float, side: float) -> TextureRect:
	var image := Ink.sticker(parent, "res://assets/ui/icons/%s.png" % id, x, y, side)
	Ink.cutout(image, side, Ink.Look.STICKER, 1.16)
	return image

var shop_arm := ""

func _pick_arm(id: String) -> void:
	shop_arm = id
	_show("shop")

## Le râtelier : quatre armes en haut, celle qu'on regarde en détail dessous.
func _armory() -> void:
	if shop_arm == "":
		shop_arm = Game.weapon
	for i in Weapons.LIST.size():
		var id: String = Weapons.LIST.keys()[i]
		var info: Dictionary = Weapons.LIST[id]
		var at := Weapons.level(id)
		var b := Ink.button(sheet, "", _pick_arm.bind(id), Ink.GOLD if id == shop_arm else Ink.PAPER)
		Ink.place(b, 34 + i * 241, 150, 229, 92)
		var icon := Weapons.icon(id, at, Vector2i(100, 72))
		b.add_child(icon)
		icon.position = Vector2(9, 9)
		Ink.label(b, info.kind if id != "fusil" else "Fusil", 18, Ink.DARK).position = Vector2(118, 12)
		var state := "%d \ue000" % info.price if at == 0 else "Niv. %d%s" % [at, " max" if at == Weapons.MAX_LEVEL else ""]
		Ink.label(b, state, 16, Color("8a4a12") if at == 0 else Color("24544f")).position = Vector2(118, 36)
		if id == Game.weapon:
			Ink.label(b, "En main", 14, Color("a8321f")).position = Vector2(118, 60)
	var id := shop_arm
	var info: Dictionary = Weapons.LIST[id]
	var level := Weapons.level(id)
	var card := _scrap(34, 256, 952, 300)
	var big := Weapons.icon(id, level, Vector2i(300, 192), true)
	card.add_child(big)
	big.position = Vector2(22, 20)
	if level < Weapons.MAX_LEVEL:
		# La peau du dernier niveau, en avant-goût.
		var peek := Weapons.icon(id, Weapons.MAX_LEVEL, Vector2i(96, 60))
		card.add_child(peek)
		peek.position = Vector2(22, 222)
		Ink.label(card, "Au niveau 7 :", 14, Ink.BLUE).position = Vector2(128, 230)
		Ink.label(card, info.skin_name, 18, Color("a8321f")).position = Vector2(128, 249)
	else:
		Ink.label(card, "Peau débloquée : %s" % info.skin_name, 18, Color("a8321f")).position = Vector2(26, 236)
	Ink.label(card, info.name, 28, Ink.DARK).position = Vector2(344, 14)
	Ink.label(card, info.trick, 14, Ink.BLUE).position = Vector2(344, 53)
	var now := Weapons.stats(id, maxi(level, 1))
	var next := Weapons.stats(id, mini(maxi(level, 0) + 1, Weapons.MAX_LEVEL))
	# Nom, valeur, valeur au niveau suivant, plein de la jauge.
	var rows := [["Dégâts", Weapons.punch(now), Weapons.punch(next), 78.0], ["Tir parfait", Weapons.punch(now) * now.crit, Weapons.punch(next) * next.crit, 117.0], ["Tirs par bond", now.shots, next.shots, 2.0]]
	for i in 3:
		var y := 84 + i * 26
		Ink.label(card, rows[i][0], 16, Ink.DARK).position = Vector2(344, y)
		var rail := Ink.panel(card, 462, y + 4, 312, 15, Color("cdb98f"))
		var gain := minf(rows[i][2] / rows[i][3], 1.0) * 306.0
		if gain > 0.0 and level > 0:
			Ink.panel(rail, 3, 3, gain, 9, Color("8fd18a"), Color("8fd18a"))
		Ink.panel(rail, 3, 3, minf(rows[i][1] / rows[i][3], 1.0) * 306.0, 9, info.tint, info.tint)
		Ink.label(card, str(roundi(rows[i][1])), 16, Ink.DARK).position = Vector2(786, y)
	for i in Weapons.MAX_LEVEL:
		var pip := Ink.panel(card, 344 + i * 62, 170, 56, 24, info.tint if i < level else Color("cdb98f"))
		Ink.place(Ink.label(pip, str(i + 1), 14, Ink.DARK if i < level else Color("8d7a58"), HORIZONTAL_ALIGNMENT_CENTER), 0, 2, 56, 20)
	var due := Weapons.cost(id)
	var up: Array = info.ups[level - 1] if level in range(1, Weapons.MAX_LEVEL) else []
	var line := "Prochain :  %s  (%s)" % [up[0], Weapons.describe(up)] if up else "Au sommet de son art." if level else "Pas encore à toi."
	Ink.label(card, line, 17, Color("8f4015")).position = Vector2(344, 204)
	var buy := Ink.button(card, "Au maximum" if due < 0 else ("Acheter   •   %d \ue000" if level == 0 else "Améliorer   •   %d \ue000") % due, _forge.bind(id), Ink.GOLD, 20)
	buy.disabled = due < 0 or Game.scales < due
	Ink.place(buy, 344, 236, 340, 48)
	if level > 0:
		var wear := Ink.button(card, "En main" if id == Game.weapon else "Équiper", _wield.bind(id), Ink.MINT, 20)
		wear.disabled = id == Game.weapon
		Ink.place(wear, 698, 236, 232, 48)

func _forge(id: String) -> void:
	Game.upgrade(id)
	var level := Weapons.level(id)
	message = "%s est à toi !" % Weapons.LIST[id].name if level == 1 else "%s :  %s" % [Weapons.LIST[id].name, Weapons.LIST[id].ups[level - 2][0]]
	Music.cue(790, 1.8)
	if level == Weapons.MAX_LEVEL:
		Music.sfx("catch")
	_show("shop")

func _wield(id: String) -> void:
	Game.equip(id)
	Music.cue(300, 1.6)
	_show(page)

## Chance et sac : deux fiches, icône en pixel art.
func _supplies() -> void:
	var goods := [
		["luck", "Trèfle", "Plus de poissons rares, de mutations et de gros morceaux.", "Chance %d / 5" % Game.luck],
		["bag", "Couture du sac", "Une place de plus pour tes prises.", "%d places sur 9" % Game.bag_slots]]
	for i in goods.size():
		var id: String = goods[i][0]
		var card := _scrap(275 + i * 241, 160, 229, 380)
		var glow := ColorRect.new()
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/backdrop.gdshader")
		paint.set_shader_parameter("tint", [Color("7fc25a"), Color("c98d55")][i])
		paint.set_shader_parameter("side", Vector2(189, 138))
		glow.material = paint
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(glow)
		Ink.place(glow, 20, 20, 189, 138)
		_pixel_icon(card, id, 57, 32, 115)
		Ink.place(Ink.label(card, goods[i][1], 19, Ink.DARK, HORIZONTAL_ALIGNMENT_CENTER), 4, 168, 221, 26)
		var note := Ink.label(card, "", 15, Ink.BLUE, HORIZONTAL_ALIGNMENT_CENTER)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Ink.place(note, 18, 200, 193, 66)
		note.text = goods[i][2]
		Ink.place(Ink.label(card, goods[i][3], 17, Color("a8321f"), HORIZONTAL_ALIGNMENT_CENTER), 4, 276, 221, 24)
		var due := Game.cost(id)
		var b := Ink.button(card, "Complet" if due < 0 else "%d \ue000" % due, _trade.bind(id), Ink.GOLD, 20)
		b.disabled = due < 0 or Game.scales < due
		Ink.place(b, 20, 308, 189, 50)


## Les appâts : six fiches. Celui qu'on achète passe en main.
func _tackle() -> void:
	var goods := Baits.LIST.keys().filter(func(id): return id != Baits.FREE)
	for i in goods.size():
		var id: String = goods[i]
		var info: Dictionary = Baits.LIST[id]
		var card := _scrap(34 + (i % 3) * 321, 156 + (i / 3) * 196, 309, 186)
		var glow := ColorRect.new()
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/backdrop.gdshader")
		paint.set_shader_parameter("tint", info.tint)
		paint.set_shader_parameter("side", Vector2(96, 96))
		glow.material = paint
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(glow)
		Ink.place(glow, 16, 16, 96, 96)
		_pixel_icon(card, "appat_" + id, 26, 26, 76)
		Ink.label(card, info.name, 18, Ink.DARK).position = Vector2(122, 14)
		var note := Ink.label(card, "", 14, Ink.BLUE)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Ink.place(note, 122, 40, 176, 80)
		note.text = "%s\n%s" % [info.note, Baits.perks(id)]
		Ink.label(card, "Tu en as %d" % int(Game.baits.get(id, 0)), 15, Color("a8321f")).position = Vector2(18, 138)
		var b := Ink.button(card, "%d pour %d \ue000" % [info.pack, info.price] if info.pack > 1 else "%d \ue000" % info.price, _trade.bind(id), Ink.GOLD, 17)
		b.disabled = Game.scales < info.price
		Ink.place(b, 122, 128, 172, 44)


# --- Le sac -------------------------------------------------------------------

var bag_pick := -1

func _bag() -> void:
	if bag_pick not in range(Game.bag.size()):
		bag_pick = Game.held if Game.held >= 0 else 0 if Game.bag else -1
	for i in 9:
		var spot := Vector2(40 + (i % 5) * 116, 96 + (i / 5) * 116)
		if i >= Game.bag_slots:
			var shut := Ink.panel(sheet, spot.x, spot.y, 106, 106, Color(0.35, 0.27, 0.18, 0.22), Color(0.35, 0.27, 0.18, 0.35))
			Ink.place(Ink.label(shut, "À coudre", 13, Color("8d7a58"), HORIZONTAL_ALIGNMENT_CENTER), 0, 44, 106, 20)
			continue
		var p := BagBar.slot(sheet, i, 106)
		p.position = spot
		if i >= Game.bag.size():
			continue
		if i == bag_pick:
			p.add_theme_stylebox_override("panel", Ink.worn(Ink.LABEL, Ink.GOLD, 5))
		var b := Button.new()
		b.flat = true
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_stylebox_override("focus", Ink.focus_box())
		p.add_child(b)
		Ink.place(b, 0, 0, 106, 106)
		b.pressed.connect(func():
			bag_pick = i
			Music.cue(430)
			_show("bag"))
	# La dixième place de la grille n'est jamais une case : les coquillages s'y comptent.
	if Game.shells > 0:
		BagBar.shells(sheet, 106, true).position = Vector2(514, 212)
	# Armes possédées, à prendre en main d'un clic.
	Ink.label(sheet, "Armes", 17, Color("8f4015")).position = Vector2(42, 336)
	var x := 40
	for id: String in Weapons.LIST:
		var at := Weapons.level(id)
		var b := Ink.button(sheet, "", _wield.bind(id), Ink.GOLD if id == Game.weapon else Ink.PAPER)
		b.disabled = at == 0
		Ink.place(b, x, 362, 138, 122)
		var icon := Weapons.icon(id, at, Vector2i(118, 76))
		b.add_child(icon)
		icon.position = Vector2(10, 10)
		Ink.place(Ink.label(b, "En main" if id == Game.weapon else "Niv. %d" % at if at else "En boutique", 14, Ink.DARK if at else Ink.MUTED, HORIZONTAL_ALIGNMENT_CENTER), 0, 92, 138, 20)
		x += 146
	Ink.label(sheet, "%s   •   Chance %d/5" % [Baits.LIST[Game.bait].name + ("" if Game.bait == Baits.FREE else " x%d" % Game.baits[Game.bait]), Game.luck], 18, Ink.MINT).position = Vector2(42, 500)
	var keys := "Sans ouvrir le sac :   [%s]  poisson" % (Game.key_name("hold_next") if Pad.showing() else "1 à 9")
	Ink.label(sheet, keys, 14, Ink.MUTED).position = Vector2(42, 532)
	var card := _scrap(640, 95, 346, 460)
	card.draw.connect(func(): card.draw_texture(TAPE, Vector2(122, -21)))
	if bag_pick < 0:
		Ink.place(Ink.label(card, "Pas encore de poisson.\nVa taquiner le lac !", 20, Ink.DARK, HORIZONTAL_ALIGNMENT_CENTER), 6, 180, 334, 60)
		return
	var fish: Dictionary = Game.bag[bag_pick]
	var info := FishDB.get_fish(FishDB.index_of(fish.id))
	var mutation: Dictionary = FishDB.MUTATIONS[fish.mut]
	Ink.catch_icon(card, fish, 78, 14, 190)
	Ink.place(Ink.label(card, info.name, 24, Ink.DARK, HORIZONTAL_ALIGNMENT_CENTER), 6, 206, 334, 34)
	var trait_: String = "%s   (x%s)" % [mutation.name, str(mutation.value).trim_suffix(".0").replace(".", ",")] if fish.mut else FishDB.RARITY_STATS[info.rarity].label
	Ink.place(Ink.label(card, trait_, 18, [Color("6b5840"), Color("4d7f93"), Color("a06a00"), Color("7a3fc0")][fish.mut], HORIZONTAL_ALIGNMENT_CENTER), 6, 242, 334, 26)
	Ink.place(Ink.label(card, ("%s   •   taille x%.1f" % [BagBar.size_text(fish.cm), float(fish.cm) / info.cm]).replace(".", ","), 19, Ink.BLUE, HORIZONTAL_ALIGNMENT_CENTER), 6, 276, 334, 28)
	Ink.place(Ink.label(card, "%d \ue000" % Game.price(fish), 24, Color("8f4015"), HORIZONTAL_ALIGNMENT_CENTER), 6, 308, 334, 34)
	Ink.place(Ink.button(card, "Ranger" if Game.held == bag_pick else "Porter et montrer", func():
		Game.hold(bag_pick)
		_show("bag"), Ink.GOLD, 19), 24, 350, 298, 46)
	Ink.place(Ink.button(card, "Remettre à l'eau", func():
		message = "%s repart à l'eau." % info.name
		Game.release(bag_pick)
		_show("bag"), Ink.PAPER, 16), 24, 402, 298, 42)


## Onglet de la carte : 0, les lacs ; 1, les quêtes.
var map_tab := 0

## Les quêtes, une par personnage : cliquer dessus y mène.
func _quest_list() -> void:
	var y := 126.0
	var all := Quests.log_book()
	for i in all.size():
		var card := QuestCard.make(sheet, all[i], 450.0)
		card.position = Vector2(530, y)
		var way := Ink.button(sheet, "M'y conduire", _route.bind(-5 - i), Ink.MINT, 15)
		way.custom_minimum_size.y = 32
		Ink.place(way, 830, y + card.size.y + 4, 150, 32)
		y += card.size.y + 50.0


func _map() -> void:
	var chart := preload("res://scripts/lake_map.gd").framed(sheet)
	chart.mouse_filter = Control.MOUSE_FILTER_STOP
	chart.follow(explorer, marker, outside)
	var names: Array[Button] = []
	var open := Quests.log_book().filter(func(q): return q.state != Quests.State.DONE).size()
	for i in 2:
		var tab := Ink.button(sheet, ["Lacs", "Quêtes (%d)" % open if open else "Quêtes"][i], func():
			map_tab = i
			_show("map"), Ink.GOLD if i == map_tab else Ink.PAPER, 17)
		tab.custom_minimum_size.y = 32
		Ink.place(tab, 530 + i * 166, 80, 158, 32)
	if map_tab == 1:
		_quest_list()
	else:
		Ink.place(Ink.label(sheet, "Prises", 17, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER), 870, 88, 110, 24)
		for i in FishDB.LAKES.size():
			var y := 119 + i * 41
			var data: Array = FishDB.LAKES[i]
			var count := Game.lake_count(i)
			var b := Ink.button(sheet, Game.lake_name(i) if Game.discovered.get(i, false) else "???", _route.bind(i), FishDB.TINTS[data[1]], 18)
			names.append(b)
			b.custom_minimum_size.y = 34
			Ink.place(b, 530, y, 326, 34)
			b.tooltip_text = FishDB.FAMILIES[data[1]] + "   /   " + FishDB.ZONES[data[1]]
			Ink.place(Ink.label(sheet, str(count), 17, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER), 870, y + 6, 110, 24)
	for i in 4:
		var b := Ink.button(sheet,["Boutique","Casino","FishoBus","Effacer"][i],_route.bind([-1,-3,-4,-2][i]),Ink.PAPER,16)
		Ink.place(b,525+i*117,493,109,48)
	Ink.label(sheet,"Molette : zoom    •    Glisser : déplacer la carte",15,Ink.MUTED).position = Vector2(529,558)
	if map_tab == 1:
		return
	var fresh: Array = Game.discovered.keys().filter(func(i): return not Game.discovered[i])
	if fresh.is_empty():
		return
	# Acquis dès l'ouverture : fermer la carte trop vite ne fait rien perdre.
	for i in fresh:
		Game.discovered[i] = true
	Game.save()
	await get_tree().create_timer(0.35).timeout
	if not is_instance_valid(chart):
		return
	Music.sfx("leaves")
	var notes := chart.create_tween().set_loops(8)
	notes.tween_callback(func(): Music.cue(randi_range(5, 9) * 110, 1.5))
	notes.tween_interval(0.36)
	await chart.uncover(fresh)
	Music.sfx("catch")
	for i in fresh:
		names[i].text = Game.lake_name(i)
		Ink.pop(names[i])

## Choix de la destination : les arrêts sont des boutons posés sur la carte.
func _bus() -> void:
	var chart := preload("res://scripts/lake_map.gd").framed(sheet)
	chart.show_stops = false
	chart.follow(explorer, null, outside)
	chart.frame()
	Ink.label(sheet, "ARRÊTS", 22, Ink.MINT).position = Vector2(531, 85)
	var first: Button
	for i in bus_stops.size():
		var stop := bus_stops[i]
		var here := stop == bus_here
		var open := stop.known() and not here
		var tint := Ink.GOLD if here else Ink.MINT if open else Color("9aa3a6")
		var dot := Ink.button(chart, str(i + 1) if stop.known() else "?", _board.bind(stop), tint, 17)
		dot.custom_minimum_size = Vector2.ZERO
		var at: Vector2 = chart.plot(chart.flat(stop.global_position))
		Ink.place(dot, at.x - 17, at.y - 17, 34, 34)
		dot.pivot_offset = Vector2(17, 17)
		var row := Ink.button(sheet, "   %d    %s" % [i + 1, stop.stop_name] if stop.known() else "   ?    Arrêt inconnu", _board.bind(stop), tint, 19)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		Ink.place(row, 530, 124 + i * 60, 340, 49)
		if here:
			Ink.label(sheet, "Tu es ici", 17, Ink.GOLD).position = Vector2(886, 138 + i * 60)
		for b: Button in [dot, row]:
			b.disabled = not open
			b.add_theme_stylebox_override("disabled", Ink.box(tint, Ink.DARK, 2, 0))
			b.add_theme_color_override("font_disabled_color", Ink.DARK)
		if not open:
			continue
		if first == null:
			first = row
		# La ligne et le point de la carte s'éclairent ensemble.
		for sense in [row.mouse_entered, row.focus_entered, dot.mouse_entered, dot.focus_entered]:
			sense.connect(func():
				for other in chart.get_children():
					if other is Button:
						other.scale = Vector2.ONE
				dot.scale = Vector2.ONE * 1.35)
	var y := 124 + bus_stops.size() * 60
	if Game.gps:
		var last := Ink.button(sheet, "   !    Terminus", func(): terminus = true; _close(), Ink.RED, 19)
		last.alignment = HORIZONTAL_ALIGNMENT_LEFT
		Ink.place(last, 530, y, 340, 49)
		Ink.label(sheet, "GPS du Don", 17, Ink.GOLD).position = Vector2(886, y + 14)
		if first == null:
			first = last
		y += 60
	if first:
		first.grab_focus()
	Ink.label(sheet, "Un arrêt se débloque en y allant à pied.", 16, Ink.PAPER).position = Vector2(531, y + 12)

func _board(stop: BusStop) -> void:
	bus_goal = stop
	_close()

func _route(lake: int) -> void:
	waypoint.emit(lake)
	_close()
