extends Control
## Interface commune au menu principal, au journal et à la boutique.
signal closed
signal waypoint(lake: int)

var page := ""
var sheet: Panel
var selected := 0
var focus_before: Control
var message := ""
var map_points: Array = []
var explorer: CharacterBody3D
var marker: Node3D
var waiting_key := ""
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
	var title: String = {"shop":"LA BOUTIQUE", "map":"CARTE DES LACS", "settings":"RÉGLAGES"}.get(page, "")
	if page in ["dex", "finds"]:
		_book_tabs()
	else:
		Ink.label(sheet, title, 38, Ink.GOLD).position = Vector2(32, 21)
	Ink.place(Ink.button(sheet, Ink.key("back", "Fermer"), _close, Ink.PAPER, 17), 797, 20, 193, 49)
	if page == "shop":
		Ink.label(sheet, Ink.stock(), 20, Ink.MINT).position = Vector2(400, 32)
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
	# La page se reconstruit à chaque action : on garde la sélection à la manette.
	if keep_focus:
		var again := sheet.get_node_or_null(keep_focus) as Button
		if again and not again.disabled and Pad.showing():
			again.grab_focus()
		keep_focus = ""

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
	if page in ["dex", "finds"]:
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
		var value := Ink.label(sheet, str(int(bar.value)), 24, Ink.GOLD)
		value.position = Vector2(840, y)
		bar.value_changed.connect(func(v):
			value.text = str(int(v))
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
	var switches := [
		["motion", "Animations", "oui", "non"], ["fullscreen", "Plein écran", "oui", "non"],
		["free_camera", "Caméra", "libre", "fixe"], ["use_real_clock", "Heure", "réelle", "du jeu"],
	]
	for i in switches.size():
		var s: Array = switches[i]
		var b := Ink.button(sheet, "%s : %s" % [s[1], s[2] if Game.get(s[0]) else s[3]], _toggle.bind(s[0]), Ink.MINT, 19)
		b.name = "Switch_" + s[0]
		Ink.place(b, 75 + (i % 2) * 435, 436 + (i / 2) * 60, 400, 49)


func _keys() -> void:
	var how := "Les boutons de la manette sont fixes." if Pad.showing() else "Choisis une action, puis appuie sur sa nouvelle touche."
	Ink.label(sheet,how,18,Ink.PAPER).position = Vector2(75,175)
	for i in 5:
		var action: String = ["interact","special","fishodex","map","curios"][i]
		var copy := Ink.key(action, ["Agir","Charger \ue002","Fishodex","Carte","Clins d'œil"][i])
		var b := Ink.button(sheet,copy,_wait.bind(action),Ink.PAPER,16)
		Ink.place(b,75+176*i,230,166,48)
	var moves := "[Stick G]   Bouger   •   [RT]   Courir   •   [A]   Sauter   •   [Stick D]   Caméra" if Pad.showing() else "[ZQSD]   Bouger   •   [Maj]   Courir   •   [Espace]   Sauter"
	Ink.label(sheet,moves,17,Ink.MINT).position = Vector2(75,330)

func _wait(action: String) -> void:
	waiting_key = action
	Ink.label(sheet,"Appuie sur une touche.",18,Ink.RED).position = Vector2(75,290)

func _toggle(key: String) -> void:
	Game.set(key,not Game.get(key))
	keep_focus = "Switch_" + key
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
		_fish_sticker(fish, selected, 170, 1.06)
	else:
		_cutout(fish, 170, Look.PRINT, 1.06)
	var title := Ink.label(paper, data.name if known else "Espèce inconnue", 24, Ink.DARK, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.place(title, 6, 155, 348, 36)
	if known:
		var total: int = Game.totals.get(data.id, 1)
		var record := "%d prise%s   •   Record %d cm" % [total, "s" if total > 1 else "", Game.best.get(data.id,100)]
		Ink.place(Ink.label(paper,record,16,Ink.BLUE,HORIZONTAL_ALIGNMENT_CENTER),5,197,350,27)
	var notes := Ink.label(paper, "", 16, Ink.NAVY, HORIZONTAL_ALIGNMENT_CENTER)
	notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Ink.place(notes, 14, 231, 332, 95)
	notes.text = data.description if known else "Cherche cette silhouette dans les eaux de sa famille."
	var rarity := FishDB.stats(selected)
	var value := Game.next_price(selected)
	Ink.place(Ink.label(paper, FishDB.LAKES[[4, 0, 1, 7][data.category]][0], 19, Ink.NAVY, HORIZONTAL_ALIGNMENT_CENTER), 4, 328, 352, 27)
	Ink.place(Ink.label(paper, "%s   •   %d \ue000" % [rarity.label, value], 17, RARITY_TINTS[data.rarity][2], HORIZONTAL_ALIGNMENT_CENTER), 4, 363, 352, 27)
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
	for slot in FINDS_PER_PAGE:
		var i := finds_page * FINDS_PER_PAGE + slot
		if i >= CURIOS.size():
			break
		var entry: Dictionary = CURIOS[i]
		var found: bool = Game.curios.has(entry.id)
		var card := _scrap(73 + (slot % 2) * 465, 84 + (slot / 2) * 154, 445, 147, CARD if found else CARD_HIDDEN)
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


## Deux onglets en haut à gauche du carnet : le Fishodex (par défaut) et les clins d'œil.
func _book_tabs() -> void:
	var labels := [["dex", "Fishodex  %d/%d" % [Game.unlocked.count(true), FishDB.count()]], ["finds", "Clins d'œil  %d/%d" % [Game.curios.size(), CURIOS.size()]]]
	var x := 30
	for t in labels:
		var on: bool = page == t[0]
		var b := Ink.button(sheet, t[1], _show.bind(t[0]), Ink.GOLD if on else Ink.PAPER, 20 if on else 19)
		Ink.place(b, x, 16 if on else 22, 230, 54 if on else 46)
		x += 240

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
		Ink.label(sheet, "Collection complète !", 21, Ink.GOLD).position = Vector2(35, 523)
		return
	Ink.label(sheet, "Objectif : %d espèce%s" % [Game.GOALS[n], "s" if Game.GOALS[n] > 1 else ""], 21).position = Vector2(34, 522)
	var prize := Ink.button(sheet, "Prime : %d \ue000    2 \ue002" % Game.PRIZES[n], _trade.bind("claim"), Ink.GOLD, 17)
	prize.disabled = Game.unlocked.count(true) < Game.GOALS[n]
	Ink.place(prize, 629, 509, 358, 49)

func _trade(action: String) -> void:
	match action:
		"ammo", "special", "luck": Game.buy(action)
		"upgrade": Game.upgrade()
		"shells": Game.sell_shells()
		"all": Game.sell()
		"claim": Game.claim()
		_: Game.sell(int(action))
	keep_focus = "Card_" + action
	Music.cue(790, 1.8)
	_show(page)

func _tabs(names: Array, current: int, pick: Callable) -> void:
	for i in names.size():
		var b := Ink.button(sheet, names[i], pick.bind(i), Ink.GOLD if i == current else Ink.PAPER, 19)
		Ink.place(b, 73 + i * 200, 96, 186, 46)

## La boutique tient sur une page : une rangée à acheter, une rangée à vendre,
## avec la même carte partout (icône, nom, quantité, prix).
const ICONS := "res://assets/ui/icones/%s.png"
const CARDS_PER_ROW := 4
var sell_page := 0

func _shop() -> void:
	Ink.label(sheet, "Acheter", 24, Ink.GOLD).position = Vector2(73, 88)
	var full := Game.gun_level >= 10
	var lucky := Game.luck >= 5
	var goods := [
		["ammo", ICONS % "munition", "Munitions", "x20", 50],
		["special", ICONS % "munition_speciale", "Munitions spéciales", "x5", 150],
		["upgrade", ICONS % "fusil", "Fusil", "Niv. %d" % (Game.gun_level if full else Game.gun_level + 1), -1 if full else Game.upgrade_cost()],
		["luck", ICONS % "chance", "Chance", "Niv. %d" % (Game.luck if lucky else Game.luck + 1), -1 if lucky else (Game.luck + 1) * 500],
	]
	for i in goods.size():
		_product(i, 122, goods[i], goods[i][4] >= 0 and Game.scales >= goods[i][4])

	Ink.label(sheet, "Vendre", 24, Ink.GOLD).position = Vector2(73, 308)
	var basket := []
	for i in Game.inventory.size():
		if Game.inventory[i] > 0:
			basket.append([str(i), FishDB.image_path(i), FishDB.get_fish(i).name, "x%d" % Game.inventory[i], Game.next_price(i)])
	if Game.shells > 0:
		basket.append(["shells", ICONS % "coquillage", "Coquillage", "x%d" % Game.shells, Game.SHELL_PRICE])
	if basket.is_empty():
		Ink.place(Ink.label(sheet, "Rien à vendre", 22, Ink.MUTED, HORIZONTAL_ALIGNMENT_CENTER), 73, 410, 880, 34)
		return
	var pages := ceili(basket.size() / float(CARDS_PER_ROW))
	sell_page = mini(sell_page, pages - 1)
	for i in CARDS_PER_ROW:
		var at := sell_page * CARDS_PER_ROW + i
		if at < basket.size():
			_product(i, 342, basket[at], true)
	_pager(sell_page, pages, 531, func(step: int):
		sell_page = posmod(sell_page + step, pages)
		_show("shop"))
	var all := Ink.button(sheet, "Tout vendre   %d \ue000" % Game.total_value(), _trade.bind("all"), Ink.GOLD, 19)
	all.name = "Card_all"
	Ink.place(all, 673, 528, 280, 46)

## Carte d'un produit : item = [action, image, nom, quantité, prix]. Toute la carte se clique.
func _product(column: int, y: float, item: Array, enabled: bool) -> void:
	var b := Button.new()
	b.name = "Card_" + item[0]
	b.disabled = not enabled
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", _worn(SCRAP, CARD, 13))
	b.add_theme_stylebox_override("hover", _worn(SCRAP, Color("ffe7a6"), 13))
	b.add_theme_stylebox_override("pressed", _worn(SCRAP, Color("f5d27f"), 13))
	b.add_theme_stylebox_override("disabled", _worn(SCRAP, CARD_HIDDEN, 13))
	b.add_theme_stylebox_override("focus", Ink.focus_box())
	b.pressed.connect(_trade.bind(item[0]))
	sheet.add_child(b)
	Ink.place(b, 73 + column * 224, y, 208, 172)
	Ink.sticker(b, item[1], 56, 8, 96)
	# Les noms longs rétrécissent pour rester dans la carte.
	var title := Ink.label(b, item[2], 18, Ink.DARK, HORIZONTAL_ALIGNMENT_CENTER)
	var wide := title.get_theme_font("font").get_string_size(item[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	title.add_theme_font_size_override("font_size", mini(18, int(18 * 176 / wide)))
	Ink.place(title, 4, 104, 200, 26)
	Ink.label(b, item[3], 18, Ink.DARK).position = Vector2(20, 134)
	var cost: String = "Max" if item[4] < 0 else "%d \ue000" % item[4]
	var short: bool = item[4] >= 0 and not enabled
	Ink.place(Ink.label(b, cost, 18, Color("a8352a") if short else Ink.DARK, HORIZONTAL_ALIGNMENT_RIGHT), 84, 134, 104, 26)

func _map() -> void:
	var frame := Ink.panel(sheet, 28, 91, 474, 474, Ink.BLUE)
	var chart := preload("res://scripts/lake_map.gd").new()
	frame.add_child(chart)
	Ink.place(chart, 5, 5, 464, 464)
	chart.points = map_points
	chart.follow(explorer, marker)
	Ink.place(Ink.label(sheet, "Prises", 17, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER), 870, 88, 110, 24)
	for i in FishDB.LAKES.size():
		var y := 119 + i * 41
		var data: Array = FishDB.LAKES[i]
		var count := Game.lake_count(i)
		var b := Ink.button(sheet, data[0], _route.bind(i), FishDB.TINTS[data[1]], 18)
		b.custom_minimum_size.y = 34
		Ink.place(b, 530, y, 326, 34)
		b.tooltip_text = FishDB.FAMILIES[data[1]] + "   /   " + FishDB.ZONES[data[1]]
		var progress := "Roi !" if Game.has_boss(i) else "%d/3" % count
		if Game.trophies.has(str(i)):
			progress = "Gagné"
		Ink.place(Ink.label(sheet, progress, 17, Ink.GOLD if count >= 3 else Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER), 870, y + 6, 110, 24)
	for i in 4:
		var b := Ink.button(sheet,["Boutique","Casino","FishoBus","Effacer"][i],_route.bind([-1,-3,-4,-2][i]),Ink.PAPER,16)
		Ink.place(b,525+i*117,493,109,48)

func _route(lake: int) -> void:
	waypoint.emit(lake)
	_close()
