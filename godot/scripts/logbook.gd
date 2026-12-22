extends Control
## Interface commune au menu principal, au journal et à la boutique.
signal closed
signal waypoint(lake: int)

var page := ""
var sheet: Panel
var selected := 0
var trading := false
var focus_before: Control
var message := ""
var map_points: Array = []
var explorer: CharacterBody3D
var marker: Node3D
var waiting_key := ""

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
	trading = which == "shop"
	selected = maxi(0, Game.unlocked.find(true))
	Game.save_failed.connect(_error)
	_show(which)
	Ink.pop(sheet)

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
			for action in ["special","fishodex","map","curios","interact","jump","sprint","move_forward","move_back","move_left","move_right","skip_hour"]:
				if action != waiting_key and InputMap.event_is_action(event,action):
					busy = true
			if busy:
				message = "Touche déjà utilisée"
			else:
				Game.rebind(waiting_key,key)
		waiting_key = ""
		_show("settings")
		return
	# Dans le carnet, la croix sert à se déplacer entre les boutons : elle ne le ferme pas (B oui).
	var dpad: bool = event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
	if event.is_action_pressed("pause") or (not dpad and ((page == "dex" and event.is_action_pressed("fishodex")) or (page == "map" and event.is_action_pressed("map")) or (page == "finds" and event.is_action_pressed("curios")))):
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
	var title: String = {"dex":"FISHODEX", "shop":"LA BOUTIQUE", "map":"CARTE DES LACS", "settings":"RÉGLAGES", "finds":"CLINS D'ŒIL"}[page]
	if page == "finds" or (page == "dex" and not trading):
		_book_tabs()
	else:
		Ink.label(sheet, title, 38, Ink.GOLD).position = Vector2(32, 21)
	Ink.place(Ink.button(sheet, "Fermer   [%s]" % Game.key_name("back"), _close, Ink.PAPER, 17), 797, 20, 193, 49)
	if page != "settings" and page != "finds":
		var tabs := page == "dex" and not trading
		Ink.label(sheet, "%d \ue000   •   %d prises" % [Game.scales, Game.catches], 16 if tabs else 18, Ink.MINT).position = Vector2(510 if tabs else 452, 36 if tabs else 34)
	match page:
		"settings": _settings()
		"map": _map()
		"shop": _shop()
		"dex": _dex()
		"finds": _finds()
	if message:
		Ink.label(sheet, message, 17, Ink.GOLD).position = Vector2(34, 562)
		message = ""
	_inkify(sheet)
	_wear_buttons(sheet)

## Carnet de pêcheur usé : textures en pixel art, 1 texel = 3 pixels d'interface.
const COVER := preload("res://assets/ui/carnet/cover.png")
const LABEL := preload("res://assets/ui/carnet/label.png")
const SCRAP := preload("res://assets/ui/carnet/scrap.png")
const TAPE := preload("res://assets/ui/carnet/tape.png")
const COFFEE := preload("res://assets/ui/carnet/coffee.png")
const DAMP := preload("res://assets/ui/carnet/damp.png")
const SPOTS := preload("res://assets/ui/carnet/ink.png")
const CIRCLE := preload("res://assets/ui/carnet/circle.png")
const MARKER := preload("res://assets/ui/carnet/marker.png")
const CUTOUT := preload("res://shaders/cutout.gdshader")
const TEXEL := 3.0
const MARGIN := Color("b8493f")
const FADED := Color("d8bf8a")
const CARD := Color("fbf3dc")
const CARD_HIDDEN := Color("dccba6")

## Chaque page a ses propres taches, dans les zones sans petit texte.
const STAINS := {
	"dex": [[COFFEE, Vector2(498, 494)], [DAMP, Vector2(330, 66)]],
	"finds": [[COFFEE, Vector2(858, 500)], [SPOTS, Vector2(250, 548)]],
	"map": [[DAMP, Vector2(636, 34)]],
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
	sheet.draw_texture(COVER, Vector2(-24, -24))
	for stain in STAINS[page]:
		sheet.draw_texture(stain[0], stain[1])
	sheet.draw_texture(TAPE, Vector2(465, -21))
	if page == "finds" or (page == "dex" and not trading):
		return
	# Titre souligné deux fois au crayon rouge, en petites marches.
	var width := 345.0 if page == "map" else 261.0
	_pencil(Vector2(34, 69), width - 34.0, TEXEL)
	_pencil(Vector2(52, 75), width - 92.0, TEXEL)

func _pencil(from: Vector2, length: float, thick: float) -> void:
	var step := length / 3.0
	for i in 3:
		sheet.draw_rect(Rect2(from + Vector2(i * step, -i * TEXEL), Vector2(step, thick)), MARGIN)

## Texture neuf cases teintée. Les bords se répètent au lieu de s'étirer : les pixels restent carrés.
func _worn(texture: Texture2D, tint: Color, margin: int) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = texture
	s.modulate_color = tint
	s.set_texture_margin_all(margin * TEXEL)
	s.set_content_margin_all(2)
	# L'ombre de la texture déborde du bouton, à droite et en bas.
	s.expand_margin_right = 2 * TEXEL
	s.expand_margin_bottom = 2 * TEXEL
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	return s

enum Look { STICKER, PRINT }

## Couleurs de rareté des poissons : contour de l'autocollant, liseré, encre de la fiche.
const RARITY_TINTS := {
	FishDB.Rarity.ABONDANTS: [Color("fffdf6"), Color("9e7a52"), Color("24544f")],
	FishDB.Rarity.DISCRETS: [Color("ffcb2e"), Color("8f5c0c"), Color("8a5a06")],
	FishDB.Rarity.INSAISISSABLES: [Color("b873f2"), Color("5a2d8c"), Color("6d35a8")],
}

func _fish_sticker(image: CanvasItem, i: int, side: float, pad := 1.0) -> void:
	_cutout(image, side, Look.STICKER, pad)
	var tints: Array = RARITY_TINTS[FishDB.get_fish(i).rarity]
	image.material.set_shader_parameter("paper", tints[0])
	image.material.set_shader_parameter("rim", tints[1])

## Image découpée posée sur le papier : autocollant, ou silhouette imprimée à l'encre.
func _cutout(image: CanvasItem, side: float, look: Look, pad := 1.0) -> void:
	var m := ShaderMaterial.new()
	m.shader = CUTOUT
	m.set_shader_parameter("look", look)
	m.set_shader_parameter("side", side)
	m.set_shader_parameter("pad", pad)
	image.material = m

## Fiche de papier collée sur la page.
func _scrap(x: float, y: float, w: float, h: float, tint := CARD) -> Panel:
	var p := Ink.panel(sheet, x, y, w, h)
	p.add_theme_stylebox_override("panel", _worn(SCRAP, tint, 13))
	return p

## Les boutons du carnet deviennent des étiquettes usées, avec leurs couleurs d'origine un peu passées.
func _wear_buttons(root: Node) -> void:
	for b: Button in root.find_children("*", "Button", true, false):
		for state in ["normal", "hover", "pressed", "disabled"]:
			var flat := b.get_theme_stylebox(state) as StyleBoxFlat
			if flat:
				b.add_theme_stylebox_override(state, _worn(LABEL, flat.bg_color.lerp(FADED, 0.14), 5))

var settings_tab := 0

func _settings_tab(i: int) -> void:
	settings_tab = i
	_show("settings")

func _settings() -> void:
	_tabs(["Son et jeu", "Touches"], settings_tab, _settings_tab)
	if settings_tab == 1:
		_keys()
		return
	for i in 5:
		var y := 160 + i * 54
		Ink.label(sheet, ["Musique", "Effets", "Sensibilité souris", "Ambiance", "Rendu DS"][i], 24).position = Vector2(75, y)
		var bar := HSlider.new()
		bar.min_value = 4 if i == 2 else 0
		bar.max_value = 40 if i == 2 else 4 if i == 4 else 100
		bar.step = 1
		bar.value = [Game.music, Game.effects, Game.mouse_sensitivity * 100, Game.ambience, Game.ds_level][i]
		sheet.add_child(bar)
		Ink.place(bar, 380, y, 435, 34)
		bar.add_theme_stylebox_override("slider", Ink.box(Ink.BLUE, Ink.DARK, 2, 0))
		bar.add_theme_stylebox_override("grabber_area", Ink.box(Ink.GOLD, Ink.DARK, 2, 0))
		var value := Ink.label(sheet, _setting_text(i, bar.value), 24, Ink.GOLD)
		value.position = Vector2(840, y)
		bar.value_changed.connect(func(v):
			value.text = _setting_text(i, v)
			match i:
				0: Game.music = int(v)
				1: Game.effects = int(v)
				2: Game.mouse_sensitivity = v / 100.0
				3: Game.ambience = int(v)
				4:
					Game.ds_level = int(v)
					Game.ds_chosen = true
					DSScreen.apply()
			Music.apply_volume())
	Ink.place(Ink.button(sheet,"Animation : oui" if Game.motion else "Animation : réduite",_toggle.bind("motion"),Ink.GOLD,19),75,450,385,49)
	Ink.place(Ink.button(sheet,"Plein écran" if not Game.fullscreen else "Fenêtré",_toggle.bind("fullscreen"),Ink.MINT,19),485,450,425,49)


func _setting_text(i: int, v: float) -> String:
	if i == 4:
		return "Non" if v <= 0 else "%d/4" % int(v)
	return str(int(v))

func _keys() -> void:
	var how := "Les boutons de la manette sont fixes. Ces touches servent au clavier." if Pad.showing() else "Choisis une action, puis une touche. %s pour annuler." % Game.key_name("back")
	Ink.label(sheet,how,18,Ink.PAPER).position = Vector2(75,175)
	for i in 5:
		var action: String = ["interact","special","fishodex","map","curios"][i]
		var copy := "%s  [%s]" % [["Parler","Charger \ue002","Fishodex","Carte","Clins d'œil"][i],Game.key_name(action)]
		var b := Ink.button(sheet,copy,_wait.bind(action),Ink.PAPER,16)
		Ink.place(b,75+176*i,230,166,48)
	var moves := "Stick G   Bouger   •   RT   Courir   •   A   Sauter   •   Stick D   Caméra   •   Croix   Carnets" if Pad.showing() else "Mouvement   ZQSD / WASD     •     Maj   Courir     •     Espace   Sauter"
	Ink.label(sheet,moves,17,Ink.MINT).position = Vector2(75,330)

func _wait(action: String) -> void:
	waiting_key = action
	Ink.label(sheet,"Appuie sur une touche…",18,Ink.RED).position = Vector2(75,290)

func _toggle(key: String) -> void:
	Game.set(key,not Game.get(key))
	if key == "fullscreen":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if Game.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	_show("settings")

func _dex() -> void:
	var found := Game.unlocked.count(true)
	Ink.label(sheet, "%d / 24 espèces découvertes" % found, 21, Ink.MINT).position = Vector2(33, 81)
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
		_fish_sticker(fish, selected, 170, 1.06)
	else:
		_cutout(fish, 170, Look.PRINT, 1.06)
	var title := Ink.label(paper, data.name if known else "Espèce inconnue", 24, Ink.DARK, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.place(title, 6, 155, 348, 36)
	if known:
		var record := "%d prises  •  Record %d cm" % [Game.totals.get(data.id,1),Game.best.get(data.id,100)]
		Ink.place(Ink.label(paper,record,16,Ink.BLUE,HORIZONTAL_ALIGNMENT_CENTER),5,197,350,27)
	var notes := Ink.label(paper, "", 16, Ink.NAVY, HORIZONTAL_ALIGNMENT_CENTER)
	notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Ink.place(notes, 14, 231, 332, 95)
	notes.text = data.description if known else "Cherche cette silhouette dans les eaux de sa famille."
	var rarity := FishDB.stats(selected)
	var value := Game.next_price(selected)
	Ink.place(Ink.label(paper, FishDB.LAKES[[4, 0, 1, 7][data.category]][0], 19, Ink.NAVY, HORIZONTAL_ALIGNMENT_CENTER), 4, 328, 352, 27)
	Ink.place(Ink.label(paper, "%s   /   %d \ue000" % [rarity.label, value], 17, RARITY_TINTS[data.rarity][2], HORIZONTAL_ALIGNMENT_CENTER), 4, 363, 352, 27)
	if trading:
		Ink.place(Ink.button(sheet, "Retour à la boutique", _show.bind("shop"), Ink.MINT, 19), 32, 507, 300, 49)
		var sell := Ink.button(sheet, "Vendre une prise", _trade.bind("single"), Ink.GOLD, 20)
		sell.disabled = Game.inventory[selected] == 0
		Ink.place(sell, 631, 508, 355, 49)
	else:
		_reward()

## Les poissons en autocollants sur la page, une rangée par famille.
func _fish_board() -> void:
	for row in 4:
		var y := 117.0 + row * 97.0
		_family_line(row, y)
		for col in 6:
			var i := row * 6 + col
			_fish_slot(i, Rect2(31 + col * 97, y + 17, 92, 78))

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
	var hover := _worn(MARKER, Color(1, 1, 1, 0.45), 2)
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
	var side := 82.0
	var image := Ink.sticker(b, FishDB.image_path(i), (rect.size.x - side) * 0.5, (rect.size.y - side) * 0.5 - 2, side)
	if not known:
		_cutout(image, side, Look.PRINT, 1.12)
	else:
		_fish_sticker(image, i, side, 1.12)
		var count := Ink.label(b, "x%d" % Game.inventory[i], 15, Color("38291f"))
		count.position = Vector2(rect.size.x - 25, rect.size.y - 21)
		# Liseré clair : le nombre reste lisible sur le poisson et sur le cercle rouge.
		count.add_theme_color_override("font_outline_color", Color("fffdf6"))
		count.add_theme_constant_override("outline_size", 7)

const CURIOS := preload("res://scripts/curios.gd").LIST

## Page des trouvailles : six par page, avec l'icône de l'objet une fois trouvé.
var finds_page := 0
const FINDS_PER_PAGE := 6

func _finds() -> void:
	var pages := ceili(CURIOS.size() / float(FINDS_PER_PAGE))
	Ink.label(sheet, "%d / %d clins d'œil trouvés" % [Game.curios.size(), CURIOS.size()], 21, Ink.MINT).position = Vector2(73, 85)
	for slot in FINDS_PER_PAGE:
		var i := finds_page * FINDS_PER_PAGE + slot
		if i >= CURIOS.size():
			break
		var entry: Dictionary = CURIOS[i]
		var found: bool = Game.curios.has(entry.id)
		var card := _scrap(73 + (slot % 2) * 465, 114 + (slot / 2) * 145, 445, 138, CARD if found else CARD_HIDDEN)
		if found:
			var icon := _curio_icon(entry.id)
			_cutout(icon, 100, Look.STICKER)
			card.add_child(icon)
			icon.position = Vector2(10, 14)
		else:
			Ink.place(Ink.label(card, "?", 54, Color("9b8560"), HORIZONTAL_ALIGNMENT_CENTER), 10, 24, 100, 80)
		var title := Ink.label(card, entry.name if found else "???", 20, Ink.DARK)
		title.position = Vector2(114, 7)
		var note := Ink.label(card, "", 14 if found else 16, Ink.BLUE if found else Color("5c4730"))
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		Ink.place(note, 114, 34, 320, 66 if found else 90)
		note.text = entry.note if found else entry.hint
		if found:
			# L'indice reste lisible une fois l'objet trouvé, en plus petit.
			var hint := Ink.label(card, "", 12, Color("a6531f"))
			hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			Ink.place(hint, 114, 100, 320, 32)
			hint.text = entry.hint
		if found and entry.id == "chat":
			# Le chat se range ou s'équipe depuis le carnet.
			var toggle := Ink.button(card, "Équipé" if Game.cat_gun else "Rangé", _toggle_cat, Ink.GOLD if Game.cat_gun else Ink.PAPER, 14)
			toggle.custom_minimum_size.y = 30
			Ink.place(toggle, 14, 100, 92, 30)
	if pages > 1:
		Ink.label(sheet, "Page %d / %d" % [finds_page + 1, pages], 18, Ink.DARK).position = Vector2(468, 555)
		var prev := Ink.button(sheet, "<", _flip.bind(-1, pages), Ink.MINT, 18)
		Ink.place(prev, 400, 545, 56, 44)
		var next := Ink.button(sheet, ">", _flip.bind(1, pages), Ink.MINT, 18)
		Ink.place(next, 595, 545, 56, 44)

func _toggle_cat() -> void:
	Game.cat_gun = not Game.cat_gun
	Game.changed.emit()
	Game.save()
	message = "Chat équipé." if Game.cat_gun else "Chat rangé."
	_show("finds")


## Deux onglets en haut à gauche du carnet : le Fishodex (par défaut) et les clins d'œil.
func _book_tabs() -> void:
	var labels := [["dex", "Fishodex"], ["finds", "Clins d'œil  %d/%d" % [Game.curios.size(), CURIOS.size()]]]
	var x := 30
	for t in labels:
		var on: bool = page == t[0]
		var b := Ink.button(sheet, t[1], _show.bind(t[0]), Ink.GOLD if on else Ink.PAPER, (20 if t[0] == "finds" else 22) if on else 19)
		Ink.place(b, x, 16 if on else 22, 200 if t[0] == "dex" else 230, 54 if on else 46)
		x += 210 if t[0] == "dex" else 240

func _flip(step: int, pages: int) -> void:
	finds_page = posmod(finds_page + step, pages)
	_show("finds")

## Petite vue 3D de la trouvaille (le même modèle que dans le village).
func _curio_icon(id: String) -> SubViewportContainer:
	var maker: Node3D = preload("res://scripts/curios.gd").new()
	var box := _model_icon(Callable(maker, "_build_" + id))
	maker.free()
	return box


## Petite vignette 3D : build(model) remplit le modèle, la caméra se cadre toute seule.
func _model_icon(build: Callable, side := 100, view_dir := Vector3(0.9, 0.6, 1.3)) -> SubViewportContainer:
	var box := SubViewportContainer.new()
	box.size = Vector2(side, side)
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.size = Vector2i(side, side)
	box.add_child(view)
	var model := Node3D.new()
	view.add_child(model)
	build.call(model)
	var bounds := AABB()
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).get_transform() * (mi as MeshInstance3D).get_aabb()
		var p: Node = mi.get_parent()
		while p != model and p is Node3D:
			b = (p as Node3D).transform * b
			p = p.get_parent()
		bounds = b if first else bounds.merge(b)
		first = false
	var center := bounds.get_center()
	var radius := maxf(bounds.size.length() * 0.5, 0.3)
	var cam := Camera3D.new()
	view.add_child(cam)
	cam.fov = 35
	cam.look_at_from_position(center + view_dir.normalized() * radius / tan(deg_to_rad(17.0)) * 1.05, center, Vector3.UP)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	view.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.7
	view.add_child(env)
	return box

func _select(i: int) -> void:
	selected = i
	_show("dex")

func _reward() -> void:
	var n := Game.claimed
	if n == Game.GOALS.size():
		Ink.label(sheet, "Collection complète ! Le lac n’a plus de secrets pour toi.", 21, Ink.GOLD).position = Vector2(35, 523)
		return
	Ink.label(sheet, "Objectif :  %d / %d espèce%s" % [Game.unlocked.count(true), Game.GOALS[n], "s" if n > 0 else ""], 21).position = Vector2(34, 522)
	var prize := Ink.button(sheet, "Prime :  %d \ue000  +  2 \ue002" % Game.PRIZES[n], _trade.bind("claim"), Ink.GOLD, 17)
	prize.disabled = Game.unlocked.count(true) < Game.GOALS[n]
	Ink.place(prize, 629, 509, 358, 49)

func _trade(action: String) -> void:
	match action:
		"ammo","special","luck":
			Game.buy(action)
			message = "Achat effectué !"
		"single":
			message = "Vendu !  +%d \ue000" % Game.next_price(selected)
			Game.sell(selected)
		"all":
			message = "Vente du panier   +%d \ue000" % Game.total_value()
			Game.sell()
		"upgrade":
			message = "Nouveau canon installé !"
			Game.upgrade()
		"claim":
			message = "Prime encaissée !"
			Game.claim()
	Music.cue(790, 1.8)
	_show(page)

## La boutique en trois onglets pour ne pas tout afficher d'un coup.
var shop_tab := 0

func _tabs(names: Array, current: int, pick: Callable) -> void:
	for i in names.size():
		var b := Ink.button(sheet, names[i], pick.bind(i), Ink.GOLD if i == current else Ink.PAPER, 19)
		Ink.place(b, 73 + i * 200, 96, 186, 46)

func _shop_tab(i: int) -> void:
	shop_tab = i
	_show("shop")

func _shop() -> void:
	_tabs(["Vendre", "Fusil", "Munitions"], shop_tab, _shop_tab)
	var card := _scrap(73, 162, 880, 330)
	match shop_tab:
		0:
			var catch_id := maxi(0, Game.unlocked.find(true))
			Ink.sticker(card, FishDB.image_path(catch_id), 26, 14, 78)
			Ink.label(card, "Ton panier vaut %d \ue000" % Game.total_value(), 30, Ink.DARK).position = Vector2(116, 30)
			var shell := _model_icon(_icon_shell, 56, Vector3(0.3, 1.4, 0.8))
			card.add_child(shell)
			shell.position = Vector2(40, 92)
			Ink.label(card, "%d coquillages (25 \ue000 pièce)" % Game.shells, 19, Ink.BLUE).position = Vector2(116, 106)
			Ink.place(Ink.button(card, "Choisir une prise", _show.bind("dex"), Ink.MINT), 36, 200, 380, 56)
			var sell := Ink.button(card, "Tout vendre", _trade.bind("all"), Ink.GOLD)
			sell.disabled = Game.total_value() == 0
			Ink.place(sell, 450, 200, 380, 56)
		1:
			Ink.label(card, "Fusil niveau %d   •   %d dégâts par tir" % [Game.gun_level, Game.damage_per_shot()], 28, Ink.DARK).position = Vector2(36, 30)
			for i in 10:
				Ink.panel(card, 36 + i * 52, 100, 44, 28, Ink.RED if i < Game.gun_level else Ink.MUTED)
			var full := Game.gun_level == 10
			var upgrade := Ink.button(card, "Canon au maximum" if full else "Améliorer (+5 dégâts)   •   %d \ue000" % Game.upgrade_cost(), _trade.bind("upgrade"), Ink.GOLD, 21)
			upgrade.disabled = full or Game.scales < Game.upgrade_cost()
			Ink.place(upgrade, 36, 170, 600, 56)
			var gun := _model_icon(_icon_shotgun, 190, Vector3(0.05, 0.2, 1.0))
			card.add_child(gun)
			gun.position = Vector2(665, 70)
		2:
			Ink.label(card, "%d \ue001   •   %d \ue002   •   chance %d/5" % [Game.ammo, Game.specials, Game.luck], 26, Ink.DARK).position = Vector2(36, 30)
			var prices := [50, 150, (Game.luck + 1) * 500]
			var looks: Array[Callable] = [_icon_cartridge.bind(Color("d8433b"), 3), _icon_cartridge.bind(Color("59efd4"), 1), _icon_clover]
			for i in 3:
				var icon := _model_icon(looks[i], 96, Vector3(0.3, 1.1, 1.0) if i == 2 else Vector3(0.9, 0.6, 1.3))
				card.add_child(icon)
				icon.position = Vector2(36 + i * 275 + 82, 100)
				var title := Ink.label(card, ["Munitions", "Munitions spéciales", "Chance"][i], 19, Ink.DARK, HORIZONTAL_ALIGNMENT_CENTER)
				Ink.place(title, 36 + i * 275, 76, 260, 26)
				var text: String = ["20 \ue001  •  50 \ue000", "5 \ue002  •  150 \ue000", "Chance +1  •  %d \ue000" % prices[2]][i]
				var b := Ink.button(card, text, _trade.bind(["ammo", "special", "luck"][i]), Ink.MINT, 18)
				Ink.place(b, 36 + i * 275, 200, 260, 56)
				b.disabled = Game.scales < prices[i] or (i == 2 and Game.luck >= 5)


# --- Vignettes de la boutique -------------------------------------------------

func _icon_shell(m: Node3D) -> void:
	Props.part(m, "ball", Vector3.ZERO, Vector3(0.52, 0.2, 0.46), Color(1.0, 0.72, 0.66))
	for i in 5:
		var a := -0.9 + i * 0.45
		Props.part(m, "box", Vector3(sin(a) * 0.12, 0.08, cos(a) * 0.12 - 0.04), Vector3(0.03, 0.05, 0.36), Color(0.93, 0.55, 0.5)).rotation.y = a


func _icon_shotgun(m: Node3D) -> void:
	var source: Node3D = (load("res://assets/models/player_rounded.glb") as PackedScene).instantiate()
	var mesh := source.find_child("Shotgun", true, false) as MeshInstance3D
	if mesh:
		var copy := MeshInstance3D.new()
		copy.mesh = mesh.mesh
		m.add_child(copy)
		# Le canon du modèle est le long de Y : on le couche à l'horizontale, vu de profil.
		copy.rotation = Vector3(0, 0, PI / 2.0)
	source.free()


func _icon_cartridge(m: Node3D, tint: Color, count: int) -> void:
	for i in count:
		var x := (i - (count - 1) / 2.0) * 0.24
		Props.part(m, "drum", Vector3(x, 0.32, 0), Vector3(0.2, 0.5, 0.2), tint)
		Props.part(m, "drum", Vector3(x, 0.06, 0), Vector3(0.22, 0.12, 0.22), Color("e0b24a"))


func _icon_clover(m: Node3D) -> void:
	for i in 4:
		var a := i * PI / 2.0 + PI / 4.0
		Props.part(m, "ball", Vector3(cos(a) * 0.17, 0.3, sin(a) * 0.17), Vector3(0.26, 0.06, 0.26), Color("4fb25a"))
	Props.part(m, "box", Vector3(0.0, 0.14, 0.12), Vector3(0.03, 0.3, 0.03), Color("3a8a44")).rotation.x = 0.5

func _map() -> void:
	var frame := Ink.panel(sheet, 28, 91, 474, 474, Ink.BLUE)
	var chart := preload("res://scripts/lake_map.gd").new()
	frame.add_child(chart)
	Ink.place(chart, 5, 5, 464, 464)
	chart.points = map_points
	chart.follow(explorer, marker)
	Ink.label(sheet, "GUIDAGE", 22, Ink.MINT).position = Vector2(531, 85)
	Ink.label(sheet, "Prises", 17, Ink.PAPER).position = Vector2(803, 88)
	for i in FishDB.LAKES.size():
		var y := 119 + i * 41
		var data: Array = FishDB.LAKES[i]
		var count := Game.lake_count(i)
		var b := Ink.button(sheet, data[0], _route.bind(i), FishDB.TINTS[data[1]], 18)
		b.custom_minimum_size.y = 34
		Ink.place(b, 530, y, 237, 34)
		b.tooltip_text = FishDB.FAMILIES[data[1]] + "   /   " + FishDB.ZONES[data[1]]
		var progress := "Roi !" if Game.has_boss(i) else "%d / 3" % count
		if Game.trophies.has(str(i)):
			progress = "Gagné"
		Ink.label(sheet, progress, 16, Ink.GOLD if count >= 3 else Ink.PAPER).position = Vector2(797,y+7)
		Ink.label(sheet,["Pins","Côte","Sud","Magie"][data[1]],15,FishDB.TINTS[data[1]]).position = Vector2(899,y+7)
	for i in 4:
		var b := Ink.button(sheet,["Boutique","Casino","FishoBus","Effacer"][i],_route.bind([-1,-3,-4,-2][i]),Ink.PAPER,16)
		Ink.place(b,525+i*117,493,109,48)
	Ink.label(sheet,"Guidage à pied    •    Bus aux arrêts B uniquement",15,Ink.MUTED).position = Vector2(529,558)

func _route(lake: int) -> void:
	waypoint.emit(lake)
	_close()
