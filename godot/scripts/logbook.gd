extends Control
## Interface commune au menu principal, au journal et à la boutique.
signal closed
signal waypoint(lake: int)

var page := ""
var sheet: Panel
var selected := 0
## La variante regardée sur la fiche : son rang dans FishDB.MUTATIONS.
var form := 0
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
## Le Fishodex a été regardé : ses nouveautés n'en sont plus à la fermeture.
var _dex_seen := false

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
	# Sur la dernière découverte, s'il y en a une.
	selected = FishDB.index_of(Game.fresh.back()) if Game.fresh else maxi(0, Game.unlocked.find(true))
	Game.save_failed.connect(_error)
	get_viewport().size_changed.connect(_resized)
	_show(which)
	Ink.pop(sheet)

## La jauge « Taille des pixels » a plus de niveaux dans une grande fenêtre.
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
			for action in ["bag","bait","fishodex","map","curios","quests","photo","relire","clac","interact","jump","sprint","move_forward","move_back","move_left","move_right","skip_hour"]:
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
	if event.is_action_pressed("pause") or (not dpad and ((page in ["dex", "quests"] and event.is_action_pressed("fishodex")) or (page == "map" and event.is_action_pressed("map")) or (page == "finds" and event.is_action_pressed("curios")) or (page == "bag" and event.is_action_pressed("bag")))):
		get_viewport().set_input_as_handled()
		_close()

func _close() -> void:
	if _dex_seen and Game.fresh:
		Game.fresh.clear()
		Game.save_soon()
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
	if page == "map":
		_map()
		return
	var title: String = {"dex":"FISHODEX", "shop":"LA BOUTIQUE", "settings":"RÉGLAGES", "finds":"CLINS D'ŒIL", "quests":"QUÊTES", "bag":"SAC", "bus":"LIGNES DU FISHOBUS"}[page]
	if page in BOOK:
		_book_tabs()
	else:
		Ink.label(sheet, title, 38, Ink.GOLD).position = Vector2(32, 21)
	Ink.place(Ink.button(sheet, Ink.key("back", "Rester" if page == "bus" else "Fermer"), _close, Ink.PAPER, 17), 797, 20, 193, 49)
	if page not in ["settings", "bus"]:
		Ink.label(sheet, "%s \ue000" % Ink.short(Game.scales), 22, Ink.MINT).position = Vector2(672 if page in BOOK else 560, 32)
		# À plusieurs, chacun a ses écailles et son sac : de qui sont ceux-là ?
		if Party.several():
			var name_ := Ink.label(sheet, "P%d" % (Game.whose + 1), 22, Kin.SEATS[Game.whose].lightened(0.2), HORIZONTAL_ALIGNMENT_RIGHT)
			Ink.place(name_, 590 if page in BOOK else 478, 32, 74, 30)
	match page:
		"settings": _settings()
		"bus": _bus()
		"shop": _shop()
		"dex": _dex()
		"finds": _finds()
		"quests": _quests()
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
const BOOK := ["bag", "dex", "quests", "map", "finds"]

## Chaque page a ses propres taches, dans les zones sans petit texte.
const STAINS := {
	"dex": [[COFFEE, Vector2(498, 494)], [DAMP, Vector2(330, 66)]],
	"bag": [[COFFEE, Vector2(470, 494)], [DAMP, Vector2(330, 66)]],
	"quests": [[COFFEE, Vector2(858, 500)], [DAMP, Vector2(330, 66)]],
	"finds": [[COFFEE, Vector2(858, 500)], [SPOTS, Vector2(250, 548)]],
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
	if page == "map":
		return
	draw_cover(sheet, STAINS[page], 0.0 if page in BOOK else 430.0 if page == "bus" else 261.0)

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
		1:
			_switches(172, [
				["ds_size", "Filtre pixel", "oui", "non"], ["outlines", "Contours noirs", "oui", "non"],
				["fullscreen", "Plein écran", "oui", "non"], ["motion", "Animations", "oui", "non"],
			])
			if DSScreen.current() > 0:
				_gauges([["Taille des pixels", 1, DSScreen.coarsest(), DSScreen.current(), func(v: float): DSScreen.choose(int(v))]], 310)
		2: _keys()

## Une jauge par ligne : nom, minimum, maximum, valeur, puis ce qu'elle règle.
func _gauges(rows: Array, top := 172) -> void:
	for i in rows.size():
		var row: Array = rows[i]
		var y := top + i * 54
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
	for i in 10:
		var action: String = ["interact","bait","bag","fishodex","map","curios","quests","photo","relire","clac"][i]
		var copy := Ink.key(action, ["Agir","Appâts","Sac","Fishodex","Carte","Clins d'œil","Quêtes","Photo","Relire","Claquer"][i])
		var b := Ink.button(sheet,copy,_wait.bind(action),Ink.PAPER,16)
		Ink.place(b,75+175*(i%5),222+56*(i/5),167,48)
	var moves := "[Stick G]   Bouger        [%s]   Courir        [%s]   Sauter        [Stick D]   Caméra" % [Game.pad_word("RT"), Game.pad_word("A")] if Pad.showing() else "[ZQSD]   Bouger        [Maj]   Courir        [Espace]   Sauter"
	Ink.label(sheet,moves,17,Ink.MINT).position = Vector2(75,402)

func _wait(action: String) -> void:
	waiting_key = action
	Ink.label(sheet,"Appuie sur une touche.",18,Ink.RED).position = Vector2(75,437)

func _toggle(key: String) -> void:
	if key == "ds_size":
		DSScreen.toggle()
	else:
		Game.set(key,not Game.get(key))
	Game.save_soon()
	keep_focus = "Switch_" + key
	if key == "outlines":
		DSScreen.apply()
	if key == "fullscreen":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if Game.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	_show("settings")

## La fiche garde la même mise en page, espèce connue ou non : le portrait et sa rareté, l'histoire, puis les chiffres.
func _dex() -> void:
	_dex_seen = true
	_progress()
	_fish_board()
	var data := FishDB.get_fish(selected)
	var known := Game.unlocked[selected]
	var boss := FishDB.is_boss(selected)
	var tint: Color = Ink.BOSS[0] if boss else BaitHunt.RANKS[data.rarity].color
	var paper := _scrap(628, 88, 360, 480)
	paper.draw.connect(func(): paper.draw_texture(TAPE, Vector2(129, -21)))
	var title := Ink.label(paper, data.name if known else "Boss inconnu" if boss else "Espèce inconnue", 25, Ink.RUST, HORIZONTAL_ALIGNMENT_CENTER)
	# Un nom trop long s'écrit plus petit.
	while title.get_minimum_size().x > 316:
		title.add_theme_font_size_override("font_size", title.get_theme_font_size("font_size") - 1)
	Ink.place(title, 6, 20, 348, 34)
	# Le même fond rayonnant que sur la vignette d'une prise.
	var window := ColorRect.new()
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://shaders/backdrop.gdshader")
	glow.set_shader_parameter("tint", tint.darkened(0.1))
	glow.set_shader_parameter("side", Vector2(312, 150))
	glow.set_shader_parameter("locked", not known)
	window.material = glow
	window.mouse_filter = MOUSE_FILTER_IGNORE
	paper.add_child(window)
	Ink.place(window, 24, 58, 312, 150)
	# Un boss remplit toute son image : un peu plus petit, il ne passe pas sous son étiquette.
	var side := 132.0 if boss else 150.0
	if not Game.has_form(selected, form):
		form = 0
	var fish := Ink.sticker(window, FishDB.image_path(selected), 156 - side / 2.0, -4, side)
	if known:
		Ink.fish_sticker(fish, selected, side, 1.06, form)
		if form:
			Glints.over(window, form, Vector2(156, 71), Vector2(88, 46), 17.0, 3)
	else:
		Ink.cutout(fish, side, Ink.Look.PRINT, 1.06)
		fish.material.set_shader_parameter("print_ink", Color("e6d3a4d0"))
	if not boss:
		fish.position.x -= 18
		_forms(window)
	elif known:
		_loot(window, data.id, Vector2(306, 144), 62)
	# Sa rareté, en étiquette à cheval sur le bas du portrait.
	var rank := Ink.label(paper, FishDB.label(selected) + ("  " + FishDB.MUTATIONS[form].name if form else ""), 17, Ink.DARK, HORIZONTAL_ALIGNMENT_CENTER)
	var tag := Ink.worn(Ink.LABEL, tint.lerp(CARD, 0.35), 5)
	tag.content_margin_left = 20
	tag.content_margin_right = 20
	tag.content_margin_top = 6
	tag.content_margin_bottom = 6
	rank.add_theme_stylebox_override("normal", tag)
	rank.reset_size()
	rank.position = Vector2(roundf((360 - rank.size.x) / 2.0), 192)
	_note(paper, data.description if known else data.hint, 16, 20, 226, 320, 98)
	paper.draw.connect(func():
		for y in [328, 386]:
			for x in range(24, 336, 9):
				paper.draw_rect(Rect2(x, y, 6, TEXEL), Color("c9a971")))
	var facts := [["Record", BagBar.size_text(Game.best.get(data.id, data.cm)) if known else "???"], ["Pêchés", Ink.short(int(Game.totals.get(data.id, 0)))], ["Prix moyen", "%s \ue000" % Ink.short(int(FishDB.stats(selected).price * FishDB.MUTATIONS[form].value * Game.share())) if known else "???"]]
	for i in 3:
		var x: float = [18, 128, 226][i]
		var wide: float = [110, 98, 116][i]
		Ink.place(Ink.label(paper, facts[i][0], 14, Ink.RUST, HORIZONTAL_ALIGNMENT_CENTER), x, 335, wide, 20)
		Ink.place(Ink.label(paper, facts[i][1], 20, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER), x, 353, wide, 27)
	var lake := FishDB.home(selected)
	var home := Game.zone_name(data.zone) if lake < 0 else Game.lake_name(lake)
	Ink.place(Ink.label(paper, "Où le trouver", 14, Ink.RUST, HORIZONTAL_ALIGNMENT_CENTER), 10, 393, 340, 20)
	Ink.place(Ink.label(paper, home, 20, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER), 10, 410, 340, 27)
	if known:
		# La piste reste lisible une fois l'espèce trouvée, en plus petit.
		_note(paper, data.hint, 13, 26, 434, 308, 34)

## Où en est le Fishodex, en haut de la page : une jauge pour les espèces, puis une seconde couche par-dessus, de 100 à
## 200 %, pour les variantes.
func _progress() -> void:
	var done := Game.dex_percent()
	var over := done >= 100
	Ink.label(sheet, "%d %%" % done, 34, Color("a8321f")).position = Vector2(34, 72)
	var rail := Ink.panel(sheet, 164, 80, 442, 28, Color("cdb98f"))
	rail.name = "Progress"
	var fill := func(part: float, color: Color):
		if part > 0.0:
			Ink.panel(rail, 3, 3, maxf(436.0 * part, 14.0), 22, color, color.darkened(0.12))
	fill.call(minf(done / 100.0, 1.0), Color("7cc48a"))
	if over:
		fill.call((done - 100) / 100.0, Color("e9a9d8"))
	var all := range(FishDB.count()).filter(func(i): return not FishDB.is_boss(i))
	var note := "%d espèces sur %d" % [all.filter(func(i): return Game.unlocked[i]).size(), all.size()]
	if over:
		note = "Complet, variantes comprises !" if done >= 200 else "Complet ! Reste les variantes." if Game.gps else "Complet ! Montre-le à Lionel, au casino."
	Ink.place(Ink.label(rail, note, 16, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER), 0, 3, 442, 22)

## Les quatre variantes, empilées à droite du portrait : celles qu'on a déjà attrapées se regardent d'un clic.
func _forms(window: Control) -> void:
	for mut in FishDB.MUTATIONS.size():
		var got := Game.has_form(selected, mut)
		var chip := Button.new()
		chip.name = "Forme_%d" % mut
		var tint: Color = Color("8fd0e8") if mut == 1 else FishDB.MUTATIONS[mut].color
		for state in ["normal", "hover", "pressed", "disabled"]:
			chip.add_theme_stylebox_override(state, Ink.box(CARD if got else CARD_HIDDEN, Ink.RUST if mut == form and got else tint.darkened(0.25), 3, 0))
		chip.add_theme_stylebox_override("focus", Ink.focus_box())
		chip.disabled = not got
		chip.tooltip_text = (FishDB.MUTATIONS[mut].name if mut else "Normal") + ("" if got else " : pas encore attrapé")
		chip.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		window.add_child(chip)
		Ink.place(chip, 262, 3 + mut * 36, 46, 34)
		var icon := Ink.sticker(chip, FishDB.image_path(selected), 7, 1, 32)
		if got:
			Ink.fish_sticker(icon, selected, 32, 1.12, mut)
		else:
			Ink.cutout(icon, 32, Ink.Look.PRINT, 1.12)
		chip.pressed.connect(func():
			form = mut
			keep_focus = str(sheet.get_path_to(chip))
			Music.cue([430, 620, 700, 820][mut], 1.3)
			_show("dex"))

## Un texte à la ligne, centré dans sa case.
func _note(paper: Control, copy: String, px: int, x: float, y: float, w: float, h: float) -> void:
	var l := Ink.label(paper, "", px, Ink.NAVY, HORIZONTAL_ALIGNMENT_CENTER)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Ink.place(l, x, y, w, h)
	l.text = copy


## Les poissons en autocollants sur la page : une page par zone, une rangée par rareté, et son boss en bas à droite.
func _fish_board() -> void:
	var zone: int = FishDB.get_fish(selected).zone
	# Le Don n'a sa page qu'une fois pêché : avant, rien ne dit qu'il y a un deuxième boss au village.
	var all := range(FishDB.count()).filter(func(i): return FishDB.get_fish(i).id != "don_brochet" or Game.unlocked[i])
	for z in FishDB.ZONES.size():
		var ones := all.filter(func(i): return FishDB.get_fish(i).zone == z)
		var on := z == zone
		var tab := Ink.button(sheet, "%s\n%d/%d" % [Game.zone_name(z), ones.filter(func(i): return Game.unlocked[i]).size(), ones.size()], _select.bind(ones[0]), Ink.GOLD if on else Ink.PAPER, 13)
		tab.name = "Zone_%d" % z
		tab.add_theme_constant_override("line_spacing", 1)
		tab.custom_minimum_size.y = 42
		Ink.place(tab, 31 + z * 97, 111, 93, 42)
		if not on and ones.any(func(i): return FishDB.get_fish(i).id in Game.fresh):
			Ink.panel(tab, 80, -3, 15, 15, Color("c8442f"), Ink.DARK)
	for row in FishDB.RARITY_STATS.size():
		var here := all.filter(func(i): return FishDB.get_fish(i).zone == zone and FishDB.get_fish(i).rarity == row and not FishDB.is_boss(i))
		var y := 158.0 + row * 82.0
		# Les deux dernières raretés n'ont que quelques élus : le boss prend la place qui reste.
		_rank_line(row, y, 606.0 if row < 3 else 316.0)
		for col in here.size():
			_fish_slot(here[col], Rect2(31 + col * (97 if here.size() < 7 else 580 / here.size()), y + 20, 92, 62))
	var bosses := all.filter(func(i): return FishDB.get_fish(i).zone == zone and FishDB.is_boss(i))
	var wide := (272.0 - 12.0 * (bosses.size() - 1)) / bosses.size()
	for k in bosses.size():
		_boss_slot(bosses[k], Rect2(334 + k * (wide + 12.0), 408, wide, 160))


## Le boss de la zone : une affiche à lui tout seul.
func _boss_slot(i: int, rect: Rect2) -> void:
	var known := Game.unlocked[i]
	# Deux pages collées, tant que la carpe de la fontaine n'a pas tourné la tête.
	if not known and FishDB.get_fish(i).id == "carpe_doree" and not Game.story.has("centre.voeu"):
		var shut := Ink.scrap(sheet, rect.position.x, rect.position.y, rect.size.x, rect.size.y, CARD_HIDDEN)
		var why := Ink.label(shut, "", 18, Ink.RUST, HORIZONTAL_ALIGNMENT_CENTER)
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Ink.place(why, 20, rect.size.y / 2.0 - 30, rect.size.x - 40, 60)
		# Écrit une fois la largeur connue, sinon il ne passe pas à la ligne.
		why.text = Textes.one("fishodex.collees")
		return
	var poster := Ink.scrap(sheet, rect.position.x, rect.position.y, rect.size.x, rect.size.y, Color("f3cf8a") if known else CARD_HIDDEN)
	poster.draw.connect(func(): poster.draw_texture(TAPE, Vector2(rect.size.x / 2.0 - 50, -16)))
	_fish_slot(i, Rect2(rect.position + Vector2(12, 14), rect.size - Vector2(24, 48)), 114.0)
	if known:
		_loot(poster, FishDB.get_fish(i).id, rect.size - Vector2(8, 40), 46)
	var title := Ink.label(poster, FishDB.get_fish(i).name if known else "Le boss", 18, Ink.RUST, HORIZONTAL_ALIGNMENT_CENTER)
	while title.get_minimum_size().x > rect.size.x - 12:
		title.add_theme_font_size_override("font_size", title.get_theme_font_size("font_size") - 1)
	Ink.place(title, 0, rect.size.y - 36, rect.size.x, 26)


## Ce que ce boss a laissé, en pixel art (tools/bake_icons.gd), son coin bas droit sur « corner ».
func _loot(parent: Control, boss: String, corner: Vector2, side: float) -> void:
	var item := Duel.trophy(boss)
	if item:
		_pixel_icon(parent, "objet_" + item, corner.x - side, corner.y - side, side).name = "Butin"


## Nom de la rareté écrit à la main, prolongé par un trait de crayon.
func _rank_line(row: int, y: float, to: float) -> void:
	var title := Ink.label(sheet, FishDB.RARITY_STATS[row].label + "s", 16, Color("8f4015"))
	title.position = Vector2(34, y - 3)
	var from := 46.0 + title.get_theme_font("font").get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var line := Control.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(line)
	line.draw.connect(func():
		var x := from
		while x < to:
			line.draw_rect(Rect2(x, y + 9 + (3 if int(x / 90) % 3 == 1 else 0), 6, TEXEL), Color("a9814f"))
			x += 9)

func _fish_slot(i: int, rect: Rect2, side := 66.0) -> void:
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
	if selected == i and not FishDB.is_boss(i):
		b.draw.connect(func(): b.draw_texture(CIRCLE, ((rect.size - CIRCLE.get_size()) * 0.5).round()))
	var image := Ink.sticker(b, FishDB.image_path(i), (rect.size.x - side) * 0.5, (rect.size.y - side) * 0.5 - 2, side)
	if not known:
		Ink.cutout(image, side, Ink.Look.PRINT, 1.12)
	else:
		Ink.fish_sticker(image, i, side, 1.12)
	# Une étoile par variante déjà attrapée.
	var stars := [1, 2, 3].filter(func(mut): return Game.has_form(i, mut))
	if stars:
		b.draw.connect(func():
			for k in stars.size():
				var at := Vector2(rect.size.x - 13 - k * 15, rect.size.y - 9)
				var tint: Color = Color("bfeaff") if stars[-1 - k] == 1 else FishDB.MUTATIONS[stars[-1 - k]].color
				for ring: Array in [[7.0, Ink.DARK], [4.0, tint]]:
					b.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -ring[0]), at + Vector2(ring[0], 0), at + Vector2(0, ring[0]), at + Vector2(-ring[0], 0)]), ring[1]))
	if FishDB.get_fish(i).id in Game.fresh:
		var mark := Ink.label(b, "Nouveau", 13, Ink.PAPER)
		mark.add_theme_stylebox_override("normal", Ink.box(Color("c8442f"), Ink.DARK, 2, 0))
		mark.position = Vector2(26, -4)
		mark.rotation = 0.10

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


## Les onglets en haut à gauche du carnet ; celui qu'on lit donne son compte. La carte, elle, prend tout l'écran.
func _book_tabs() -> void:
	var x := 30
	for t: Array in [["bag", "Sac", 74, "  %d/%d" % [Game.bag.size(), Game.bag_slots]], ["dex", "Fishodex", 122, "  %d/%d" % [Game.unlocked.count(true), FishDB.count()]], ["quests", "Quêtes", 98, ""], ["map", "Carte", 84, ""], ["finds", "Clins d'œil", 136, "  %d/%d" % [Game.curios.size(), CURIOS.size()]]]:
		var on: bool = page == t[0]
		var wide: int = t[2] + (62 if on and t[3] else 0)
		var b := Ink.button(sheet, t[1] + (t[3] if on else ""), _show.bind(t[0]), Ink.GOLD if on else Ink.PAPER, 19 if on else 17)
		b.name = "Tab_" + t[0]
		Ink.place(b, x, 16 if on else 22, wide, 54 if on else 46)
		x += wide + 8

## Petite vue 3D de la trouvaille (le même modèle que dans le village).
func _curio_icon(id: String) -> TextureRect:
	var maker: Node3D = preload("res://scripts/curios.gd").new()
	var box := Ink.model_view(Callable(maker, "_build_" + id))
	maker.free()
	return box


func _select(i: int) -> void:
	selected = i
	form = 0
	# Regardé de près : ce n'est plus une nouveauté.
	if FishDB.get_fish(i).id in Game.fresh:
		Game.fresh.erase(FishDB.get_fish(i).id)
		Game.save_soon()
	_show("dex")

func _trade(action: String) -> void:
	match action:
		"all":
			message = "Tout est vendu   +%s \ue000" % Ink.short(Game.total_value())
			Game.sell()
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
		var b := Ink.button(card, "%s \ue000" % Ink.short(Game.price(Game.bag[i])), _sell.bind(i), Ink.GOLD, 17 if side > 95.0 else 14)
		b.custom_minimum_size.y = 40
		Ink.place(b, p.position.x, 66 + side, side, 40)
		b.tooltip_text = "Vendre"
	Ink.label(card, "Ton sac" if Game.bag else "Ton sac est vide. Le lac, lui, est plein.", 20, Ink.DARK).position = Vector2(26, 16)
	var drawer := _scrap(40, 430, 560, 100)
	Ink.cutout(Ink.sticker(drawer, "res://assets/ui/icones/coquillage.png", 22, 16, 66), 66, Ink.Look.STICKER, 1.16)
	Ink.label(drawer, "%d trouvaille%s de plage" % [Game.shells, "s" if Game.shells > 1 else ""], 20, Ink.DARK).position = Vector2(106, 20)
	Ink.label(drawer, "%d \ue000 pièce" % roundi(Game.SHELL * Game.share()), 16, Ink.BLUE).position = Vector2(106, 52)
	var all := Ink.button(sheet, "Tout vendre\n+%s \ue000" % Ink.short(Game.total_value()), _trade.bind("all"), Ink.GOLD, 20)
	all.disabled = Game.total_value() == 0
	Ink.place(all, 620, 434, 358, 88)

func _sell(slot: int) -> void:
	message = "Vendu !   +%s \ue000" % Ink.short(Game.price(Game.bag[slot]))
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

## Le râtelier : toutes les armes en haut, celle qu'on regarde en détail dessous.
func _armory() -> void:
	if shop_arm == "":
		shop_arm = Game.weapon
	for i in Weapons.LIST.size():
		var id: String = Weapons.LIST.keys()[i]
		var info: Dictionary = Weapons.LIST[id]
		var at := Weapons.level(id)
		var b := Ink.button(sheet, "", _pick_arm.bind(id), Ink.GOLD if id == shop_arm else Ink.PAPER)
		Ink.place(b, 34 + i * 160, 150, 152, 96)
		var icon := Weapons.icon(id, at, Vector2i(134, 50))
		b.add_child(icon)
		icon.position = Vector2(9, 8)
		Ink.label(b, "???" if Weapons.waits_for(id) else info.name, 15, Ink.DARK).position = Vector2(10, 59)
		var state := "Niv. %d" % at if at else "Bientôt" if Weapons.waits_for(id) else "%s \ue000" % Ink.short(info.price)
		Ink.label(b, state, 14, Color("24544f") if at else Color("8a4a12")).position = Vector2(10, 75)
		if id == Game.weapon:
			Ink.place(Ink.label(b, "En main", 13, Color("a8321f"), HORIZONTAL_ALIGNMENT_RIGHT), 82, 76, 62, 16)
	var id := shop_arm
	var info: Dictionary = Weapons.LIST[id]
	var level := Weapons.level(id)
	# L'arme d'avant, tant qu'elle n'est pas assez montée : d'ici là, on ne sait rien de celle-ci.
	var before := Weapons.waits_for(id)
	var card := _scrap(34, 256, 952, 300)
	var big := Weapons.icon(id, level, Vector2i(300, 192), true)
	card.add_child(big)
	big.position = Vector2(22, 20)
	if level == 0:
		Ink.label(card, "Son ombre, c'est tout.\nLe reste, une fois à toi.", 16, Ink.BLUE).position = Vector2(26, 226)
	elif level < Weapons.MAX_LEVEL:
		# La peau du dernier niveau, en avant-goût.
		var peek := Weapons.icon(id, Weapons.MAX_LEVEL, Vector2i(96, 60))
		card.add_child(peek)
		peek.position = Vector2(22, 222)
		Ink.label(card, "Au niveau 7 :", 14, Ink.BLUE).position = Vector2(128, 230)
		Ink.label(card, info.skin_name, 18, Color("a8321f")).position = Vector2(128, 249)
	else:
		Ink.label(card, "Peau : %s" % info.skin_name, 18, Color("a8321f")).position = Vector2(26, 236)
	Ink.label(card, "???" if before else info.name, 28, Ink.DARK).position = Vector2(344, 14)
	Ink.label(card, "Le marchand la garde sous une couverture." if before else info.trick, 14, Ink.BLUE).position = Vector2(344, 53)
	var now := Weapons.stats(id, maxi(level, 1))
	var next := Weapons.stats(id, mini(maxi(level, 0) + 1, Weapons.MAX_LEVEL))
	# Nom, valeur, valeur au niveau suivant, plein de la jauge.
	var rows := [["Rafale" if now.burst > 1 else "Dégâts", now.dmg, next.dmg, 300.0], ["Tir parfait", now.dmg * now.crit, next.dmg * next.crit, 300.0], ["Perles" if now.burst > 1 else "Tirs", now.shots * now.burst, next.shots * next.burst, 12.0]]
	# En racine : sinon, la jauge des premières armes ne se verrait pas.
	var fill := func(v: float, most: float) -> float: return sqrt(minf(v / most, 1.0)) * 306.0
	for i in 3:
		var y := 84 + i * 26
		Ink.label(card, rows[i][0], 16, Ink.DARK).position = Vector2(344, y)
		var rail := Ink.panel(card, 462, y + 4, 312, 15, Color("cdb98f"))
		if before:
			Ink.label(card, "???", 16, Ink.DARK).position = Vector2(786, y)
			continue
		var gain: float = fill.call(rows[i][2], rows[i][3])
		if gain > 0.0 and level > 0:
			Ink.panel(rail, 3, 3, gain, 9, Color("8fd18a"), Color("8fd18a"))
		Ink.panel(rail, 3, 3, fill.call(rows[i][1], rows[i][3]), 9, info.tint, info.tint)
		var better := level in range(1, Weapons.MAX_LEVEL) and roundi(rows[i][2]) > roundi(rows[i][1])
		Ink.label(card, str(roundi(rows[i][1])) + (" > %d" % roundi(rows[i][2]) if better else ""), 16, Ink.DARK).position = Vector2(786, y)
	for i in Weapons.MAX_LEVEL:
		var pip := Ink.panel(card, 344 + i * 62, 170, 56, 24, info.tint if i < level else Color("cdb98f"))
		Ink.place(Ink.label(pip, str(i + 1), 14, Ink.DARK if i < level else Color("8d7a58"), HORIZONTAL_ALIGNMENT_CENTER), 0, 2, 56, 20)
	var due := Weapons.cost(id)
	var up: Array = info.ups[level - 1] if level in range(1, Weapons.MAX_LEVEL) else []
	var line := "Prochain :  %s  (%s)" % [up[0], Weapons.describe(up)] if up else "Au sommet de son art." if level \
		else "En vente quand %s sera au niveau %d." % [Weapons.LIST[before].name if Weapons.level(before) else "l'arme d'avant", Weapons.NEXT_AT] if before else "Pas encore à toi."
	Ink.label(card, line, 17, Color("8f4015")).position = Vector2(344, 204)
	var buy := Ink.button(card, "Au maximum" if due < 0 else ("Acheter      %s \ue000" if level == 0 else "Améliorer      %s \ue000") % Ink.short(due), _forge.bind(id), Ink.GOLD, 20)
	buy.disabled = due < 0 or Game.scales < due or before != ""
	Ink.place(buy, 344, 236, 340, 48)
	if level > 0:
		var wear := Ink.button(card, "En main" if id == Game.weapon else "Équiper", _wield.bind(id), Ink.MINT, 20)
		wear.disabled = id == Game.weapon
		Ink.place(wear, 698, 236, 232, 48)

func _forge(id: String) -> void:
	Game.upgrade(id)
	var level := Weapons.level(id)
	message = "%s est à toi !" % Weapons.LIST[id].name if level == 1 else "%s :  %s" % [Weapons.LIST[id].name, Weapons.LIST[id].ups[level - 2][0]]
	# Le niveau qui met l'arme suivante en rayon.
	var after: int = Weapons.LIST.keys().find(id) + 1
	if level == Weapons.NEXT_AT and after < Weapons.LIST.size() and Weapons.level(Weapons.LIST.keys()[after]) == 0:
		message += "     Nouveau en rayon : %s" % Weapons.LIST[Weapons.LIST.keys()[after]].name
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
		var b := Ink.button(card, "Complet" if due < 0 else "%s \ue000" % Ink.short(due), _trade.bind(id), Ink.GOLD, 20)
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
		var b := Ink.button(card, "%d pour %s \ue000" % [info.pack, Ink.short(Game.cost(id))] if info.pack > 1 else "%s \ue000" % Ink.short(Game.cost(id)), _trade.bind(id), Ink.GOLD, 17)
		b.disabled = Game.scales < Game.cost(id)
		Ink.place(b, 122, 128, 172, 44)


# --- Le sac -------------------------------------------------------------------

var bag_pick := -1

func _bag() -> void:
	if bag_pick not in range(Game.bag.size()):
		bag_pick = Game.held if Game.held >= 0 else 0 if Game.bag else -1
	for i in 9:
		var spot := Vector2(40 + (i % 5) * 116, 96 + (i / 5) * 116)
		if i >= maxi(Game.bag_slots, Game.bag.size()):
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
		Ink.place(b, x, 362, 92, 122)
		var icon := Weapons.icon(id, at, Vector2i(76, 76))
		b.add_child(icon)
		icon.position = Vector2(8, 10)
		Ink.place(Ink.label(b, "En main" if id == Game.weapon else "Niv. %d" % at if at else "Boutique", 14, Ink.DARK if at else Ink.MUTED, HORIZONTAL_ALIGNMENT_CENTER), 0, 92, 92, 20)
		x += 97
	Ink.label(sheet, "%s      Chance %d/5" % [Baits.LIST[Game.bait].name + ("" if Game.bait == Baits.FREE else " x%d" % Game.baits[Game.bait]), Game.luck], 18, Ink.MINT).position = Vector2(42, 500)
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
	var trait_: String = "%s   (x%s)" % [mutation.name, str(mutation.value).trim_suffix(".0").replace(".", ",")] if fish.mut else FishDB.label(FishDB.index_of(fish.id))
	Ink.place(Ink.label(card, trait_, 18, [Color("6b5840"), Color("4d7f93"), Color("a06a00"), Color("7a3fc0")][fish.mut], HORIZONTAL_ALIGNMENT_CENTER), 6, 242, 334, 26)
	Ink.place(Ink.label(card, ("%s, taille x%.1f" % [BagBar.size_text(fish.cm), float(fish.cm) / info.cm]).replace(".", ","), 19, Ink.BLUE, HORIZONTAL_ALIGNMENT_CENTER), 6, 276, 334, 28)
	Ink.place(Ink.label(card, "%s \ue000" % Ink.short(Game.price(fish)), 24, Color("8f4015"), HORIZONTAL_ALIGNMENT_CENTER), 6, 308, 334, 34)
	Ink.place(Ink.button(card, "Ranger" if Game.held == bag_pick else "Porter et montrer", func():
		Game.hold(bag_pick)
		_show("bag"), Ink.GOLD, 19), 24, 350, 298, 46)
	Ink.place(Ink.button(card, "Remettre à l'eau", func():
		message = "%s repart à l'eau." % info.name
		Game.release(bag_pick)
		_show("bag"), Ink.PAPER, 16), 24, 402, 298, 42)


# --- Les quêtes ---------------------------------------------------------------

## À gauche, la quête principale et ses étapes : les faites sont rayées, celle du moment est surlignée, la suite reste
## à découvrir. À droite, les quêtes des gens qu'on croise.
func _quests() -> void:
	var card := _scrap(34, 88, 512, 480)
	Ink.label(card, "Quête principale", 16, Ink.RUST).position = Vector2(28, 18)
	Ink.label(card, "Qu'est-il arrivé à Papa et Maman ?", 21, Ink.INK).position = Vector2(28, 38)
	for i in 2:
		var head := Ink.sticker(card, "res://assets/ui/portraits/%s.png" % ["papa", "maman"][i], 392 + i * 52, 10, 58)
		Ink.cutout(head, 58, Ink.Look.STICKER, 1.16)
	var now := Quests.saga_step()
	var y := 92.0
	# La page n'a de place que pour sept étapes : les plus anciennes s'effacent.
	var first := clampi(now - 3, 0, Quests.SAGA.size() - 7)
	for i in range(first, first + 7):
		var here := i == now
		var tall := 126.0 if here else 50.0
		if here:
			Ink.scrap(card, 18, y, 476, tall - 8, Color("ffe6a0"))
		_check(card, Vector2(34, y + 13), i < now)
		var copy := Ink.label(card, Textes.field(Quests.SAGA[i], "titre") if i <= now else "???", 20, Ink.INK if here else Color("8d7a58"))
		copy.position = Vector2(74, y + 9)
		if i < now:
			var long := copy.get_theme_font("font").get_string_size(copy.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			var line := Rect2(72, y + 23, long + 6, TEXEL)
			card.draw.connect(func(): card.draw_rect(line, MARGIN))
		if here:
			_goal(card, i, y)
		y += tall
	if now == Quests.SAGA.size():
		_note(card, Quests.saga_hint(), 18, 40, 410, 432, 50)
	Ink.label(sheet, "Quêtes secondaires", 16, Ink.RUST).position = Vector2(566, 90)
	var top := 118.0
	for q in Quests.side_quests():
		var one := QuestCard.make(sheet, q, 424)
		one.position = Vector2(562, top)
		top += one.size.y + 10
		# Pendant les premiers pas, la boussole a déjà un but.
		if q.state != Quests.State.DONE and Quests.first_steps() == Quests.Step.NONE:
			_guide(sheet, -5 - Quests.log_book().find(q), Vector2(836, top))
			top += 52
	var more := Ink.label(sheet, "", 15, Ink.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Ink.place(more, 590, maxf(top + 24, 430), 370, 60)
	more.text = "Parle aux gens que tu croises : certains ont besoin de tes poissons."


## Ce qu'il reste à faire à l'étape du moment, et un bouton pour s'y faire guider.
func _goal(card: Control, step: int, y: float) -> void:
	var hint := Ink.label(card, "", 15, Ink.RUST)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Ink.place(hint, 74, y + 38, 400, 44)
	hint.text = Quests.saga_hint()
	var lead := Quests.saga_entry()
	if step > 2 and lead >= 0:
		_guide(card, -5 - lead, Vector2(326, y + 70))
	elif step < 11:
		Ink.label(card, "La boussole te montre le chemin.", 15, Ink.BLUE).position = Vector2(74, y + 84)


func _guide(parent: Control, lake: int, at: Vector2) -> void:
	var b := Ink.button(parent, "M'y guider", _route.bind(lake), Ink.MINT, 16)
	b.custom_minimum_size.y = 40
	Ink.place(b, at.x, at.y, 150, 40)


## Une case tracée à la main, cochée au crayon rouge.
func _check(card: Control, at: Vector2, done: bool) -> void:
	var box := Control.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	card.add_child(box)
	box.position = at
	box.draw.connect(func():
		box.draw_rect(Rect2(0, 0, 24, 24), Color("6b5840"), false, TEXEL)
		if done:
			for i in 8:
				box.draw_rect(Rect2(Vector2(3 + i * 3, 12 + (i * 3 if i < 3 else 12 - i * 3)), Vector2(6, 6)), MARGIN))


## La carte, presque plein écran : on la tire, on zoome, on clique un lieu pour y être guidé.
func _map() -> void:
	var page_ := preload("res://scripts/world_map.gd").new()
	sheet.add_child(page_)
	page_.open(explorer, marker, outside)
	page_.left.connect(_close)
	page_.turned.connect(_show.bind("quests"))

## Choix de la destination : les arrêts sont des boutons posés sur la carte.
func _bus() -> void:
	var chart := preload("res://scripts/lake_map.gd").framed(sheet)
	chart.show_stops = false
	# Tout le pays d'un coup.
	chart.zoom = 0.6
	chart.focus = Vector2(-28, 45)
	chart.follow(explorer, null, outside)
	chart.frame()
	Ink.label(sheet, "ARRÊTS", 22, Ink.MINT).position = Vector2(531, 85)
	# Neuf lignes au plus, Terminus compris.
	var step := 53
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
		Ink.place(row, 530, 124 + i * step, 340, 45)
		if here:
			Ink.label(sheet, "Tu es ici", 17, Ink.GOLD).position = Vector2(886, 136 + i * step)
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
	var y := 124 + bus_stops.size() * step
	if Game.gps:
		var last := Ink.button(sheet, "   !    Terminus", func(): terminus = true; _close(), Ink.RED, 19)
		last.alignment = HORIZONTAL_ALIGNMENT_LEFT
		Ink.place(last, 530, y, 340, 45)
		Ink.label(sheet, "GPS du Don", 17, Ink.GOLD).position = Vector2(886, y + 14)
		if first == null:
			first = last
		y += step
	if first:
		first.grab_focus()
	Ink.label(sheet, "Un arrêt se débloque en y allant à pied.", 16, Ink.PAPER).position = Vector2(531, y + 12)

func _board(stop: BusStop) -> void:
	bus_goal = stop
	_close()

func _route(lake: int) -> void:
	waypoint.emit(lake)
	_close()
