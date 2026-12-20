class_name PauseMenu
extends Control
## Menu pause : la carte du village à gauche (avec le lapin, la boutique, le casino,
## les arrêts de bus et les points de pêche), les infos et les boutons à droite.

signal resume_pressed
signal menu_pressed
signal quit_pressed

## Zone du monde couverte par assets/ui/map.png (vue de dessus, haut = nord = -Z).
const MAP_CENTER := Vector2(30, 10)
const MAP_SIZE := 420.0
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
	var map_tex := TextureRect.new()
	map_tex.texture = load("res://assets/ui/map.png")
	map_tex.custom_minimum_size = Vector2(460, 460)
	map_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_tex.stretch_mode = TextureRect.STRETCH_SCALE
	map_box.add_child(map_tex)
	_map = Control.new()
	_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map.draw.connect(_draw_map)
	map_tex.add_child(_map)

	# Colonne de droite
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(320, 0)
	col.add_theme_constant_override("separation", 10)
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
		refresh())
	col.add_child(_clock_btn)
	_cam_btn = _button("")
	_cam_btn.pressed.connect(func():
		Game.free_camera = not Game.free_camera
		refresh())
	col.add_child(_cam_btn)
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
	_clock_btn.text = "Heure : réelle" if Game.use_real_clock else "Heure : du jeu"
	_cam_btn.text = "Caméra : libre" if Game.free_camera else "Caméra : fixe"
	_map.queue_redraw()


func _world_to_map(p: Vector3) -> Vector2:
	var s := _map.size
	return Vector2((p.x - MAP_CENTER.x) / MAP_SIZE + 0.5, (p.z - MAP_CENTER.y) / MAP_SIZE + 0.5) * s


func _draw_map() -> void:
	var s := _map.size
	_map.draw_rect(Rect2(Vector2.ZERO, s), Color(0.85, 0.72, 0.5), false, 4.0)
	if world == null:
		return
	var font := get_theme_default_font()
	for spot in world.get_tree().get_nodes_in_group("interactable"):
		if spot is FishingSpot:
			_map.draw_circle(_world_to_map(spot.global_position), 4, Color(0.15, 0.25, 0.6))
	for stop in world.bus_stops:
		var p := _world_to_map(stop.global_position)
		_map.draw_line(p, p + Vector2(0, 12), INK, 3)
		_map.draw_circle(p, 7, Color(0.85, 0.25, 0.3))
	if world.casino:
		var p := _world_to_map(world.casino.global_position)
		_map.draw_rect(Rect2(p - Vector2(9, 9), Vector2(18, 18)), Color(0.62, 0.32, 0.62))
		_map.draw_string(font, p + Vector2(-62, -8), "Casino", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)
	var shop := world.get_node_or_null("Shop") as Node3D
	if shop:
		var p := _world_to_map(shop.global_position)
		_map.draw_rect(Rect2(p - Vector2(9, 9), Vector2(18, 18)), Color(0.55, 0.33, 0.2))
		_map.draw_string(font, p + Vector2(-78, 18), "Boutique", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)
	if world.player:
		var p := _world_to_map(world.player.global_position)
		# Flèche dans le sens du regard du lapin.
		var yaw: float = world.player.get_node("Model").global_rotation.y - deg_to_rad(world.player.model_yaw_offset)
		var fwd := Vector2(sin(yaw), cos(yaw))
		var side := Vector2(-fwd.y, fwd.x)
		_map.draw_colored_polygon(PackedVector2Array([p + fwd * 12, p - fwd * 7 + side * 8, p - fwd * 7 - side * 8]), ACCENT)
		_map.draw_circle(p, 3, Color.WHITE)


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
	b.add_theme_font_size_override("font_size", 24)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.93, 0.85, 0.68)
	st.set_corner_radius_all(20)
	st.set_content_margin_all(10)
	var hov := st.duplicate() as StyleBoxFlat
	hov.bg_color = ACCENT
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("focus", hov)
	b.add_theme_stylebox_override("pressed", hov)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(c, INK)
	return b
