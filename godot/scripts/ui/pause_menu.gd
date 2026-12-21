class_name PauseMenu
extends Control
## Menu pause : la carte du village à gauche (avec le lapin, la boutique, le casino,
## les arrêts de bus et les points de pêche), les infos et les boutons à droite.

signal resume_pressed
signal menu_pressed
signal quit_pressed
signal ending_pressed

const PAPER := Color(1.0, 0.96, 0.84)
const INK := Color(0.36, 0.26, 0.18)
const ACCENT := Color(0.98, 0.62, 0.3)

var world: Node
var _map: Control
var _info: Label
var _clock_btn: Button
var _cam_btn: Button


func _init(w: Node) -> void:
	world = w


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = PAPER
	st.set_corner_radius_all(36)
	st.set_content_margin_all(28)
	st.set_border_width_all(6)
	st.border_color = Color(0.85, 0.72, 0.5)
	st.shadow_color = Color(0, 0, 0, 0.3)
	st.shadow_size = 10
	panel.add_theme_stylebox_override("panel", st)
	center.add_child(panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	panel.add_child(row)

	# Carte
	var map_box := VBoxContainer.new()
	row.add_child(map_box)
	map_box.add_child(_label("Carte du village", 26, ACCENT))
	_map = preload("res://scripts/lake_map.gd").new()
	_map.custom_minimum_size = Vector2(460,460)
	_map.points = world.spots
	map_box.add_child(_map)

	# Colonne de droite
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(320, 0)
	col.add_theme_constant_override("separation", 6)
	row.add_child(col)
	col.add_child(_label("Pause", 40, INK))
	_info = _label("", 20, INK)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	col.add_child(_info)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 10)
	col.add_child(spacer)
	var resume := _button("Reprendre")
	resume.pressed.connect(func(): resume_pressed.emit())
	col.add_child(resume)
	_clock_btn = _button("")
	_clock_btn.pressed.connect(func():
		Game.use_real_clock = not Game.use_real_clock
		Game.save()
		refresh())
	col.add_child(_clock_btn)
	_cam_btn = _button("")
	_cam_btn.pressed.connect(func():
		Game.free_camera = not Game.free_camera
		Game.save()
		refresh())
	col.add_child(_cam_btn)
	var settings := _button("Réglages")
	settings.pressed.connect(func(): world.hud.open_book("settings"))
	col.add_child(settings)
	var ending := _button("Scène de fin")
	ending.pressed.connect(func(): ending_pressed.emit())
	col.add_child(ending)
	var menu := _button("Écran d'accueil")
	menu.pressed.connect(func(): menu_pressed.emit())
	col.add_child(menu)
	var quit := _button("Quitter le jeu")
	quit.pressed.connect(func(): quit_pressed.emit())
	col.add_child(quit)
	set_meta("first", resume)


func open() -> void:
	refresh()
	(get_meta("first") as Button).grab_focus()


func refresh() -> void:
	var caught := 0
	var species := 0
	for i in Game.inventory.size():
		caught += Game.inventory[i]
		if Game.unlocked[i]:
			species += 1
	var h := Game.time_of_day
	_info.text = "Jour %d, %02d:%02d, %s\nÉcailles : %d\nCoquillages : %d\nPoissons : %d (%d espèces sur %d)" % [
		Game.day, int(h), int(fmod(h, 1.0) * 60.0), Game.weather,
		Game.scales, Game.shells, caught, species, FishDB.count()]
	_info.text += "\nCartouches : %d  •  Spéciales : %d" % [Game.ammo,Game.specials]
	_clock_btn.text = "Heure : réelle" if Game.use_real_clock else "Heure : du jeu"
	_cam_btn.text = "Caméra : libre" if Game.free_camera else "Caméra : fixe"
	_map.follow(world.player,world.hud.pin)


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	Ink.style(b,Ink.GOLD if text == "Reprendre" else Ink.MINT,20)
	b.custom_minimum_size.y = 43
	return b
