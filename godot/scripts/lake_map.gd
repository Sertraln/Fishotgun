extends Control
## Carte orientée au nord. L'atlas couvre 341 m, centrés sur l'origine du monde.
const ATLAS := preload("res://assets/ui/atlas.png")
## Les alentours, plus grossiers : le terrain continue bien après les lacs.
const BEYOND := preload("res://assets/ui/atlas_far.png")
const BEYOND_SPAN := 1200.0
const SHOP := Vector2(-28, -10)
## Taille d'un gros pixel de la minimap, en pixels d'interface.
const TEXEL := 2.0
## Un gros pixel couvre 1 m, soit exactement 2 pixels de l'atlas : le terrain ne scintille pas en marchant.
const MINI_SCALE := 1.0
const BUNNY := preload("res://assets/ui/minimap/repere_lapin.png")
const HUT := preload("res://assets/ui/minimap/repere_boutique.png")
const STOP := preload("res://assets/ui/minimap/repere_arret.png")
const GOAL := preload("res://assets/ui/minimap/repere_cible.png")
var player_pos := Vector2.ZERO
var facing := Vector2.UP
var pin: Node3D
var mini := false
var scale_m := 1.0
var center := Vector2.ZERO
## Rotation de la minimap : la direction de la caméra pointe vers le haut.
var spin := 0.0
## Part découverte de chaque zone (les neuf lacs, puis le village), lue par le shader.
var seen := PackedFloat32Array()
var land: Control
## Les arrêts sont dessinés par la page du bus, qui en fait des boutons.
var show_stops := true
## Le terrain seul, sans aucun repère.
var bare := false
## Côté d'un gros pixel de cette carte : 1 pour la minimap, déjà dessinée en petit.
var texel := 1.0
var _screen: TextureRect

## La grande carte d'une page du carnet : la même image que la minimap, dans le même cadre de rondins.
static func framed(sheet: Control) -> Control:
	var chart: Control = load("res://scripts/lake_map.gd").new()
	sheet.add_child(chart)
	Ink.place(chart, 44, 107, 442, 442)
	var logs := NinePatchRect.new()
	logs.texture = preload("res://assets/ui/minimap/cadre_rondins.png")
	logs.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logs.draw_center = false
	logs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in 4:
		logs.set_patch_margin(side, 19)
	logs.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	logs.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE_FIT
	sheet.add_child(logs)
	Ink.place(logs, 18, 81, 247, 247)
	logs.scale = Vector2.ONE * 2.0
	return chart

## Minimap de « side » pixels d'interface, posée dans « parent » : une petite image agrandie sans lissage.
static func tiny(parent: Control, x: float, y: float, side: float) -> Control:
	var view := SubViewport.new()
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	var screen := TextureRect.new()
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(view)
	parent.add_child(screen)
	screen.texture = view.get_texture()
	var chart: Control = load("res://scripts/lake_map.gd").new()
	chart.mini = true
	view.add_child(chart)
	# Un gros pixel occupe toujours un nombre entier de pixels d'écran, sinon ils sont inégaux.
	# La carte dépasse au besoin d'un rien, sous le cadre.
	var fit := func():
		var ratio := parent.get_viewport().get_screen_transform().get_scale().x
		var texel := maxf(roundf(TEXEL * ratio), 1.0) / ratio
		var cells := ceili(side / texel)
		view.size = Vector2i.ONE * cells
		chart.size = Vector2.ONE * cells
		Ink.place(screen, x, y, cells * texel, cells * texel)
		chart.queue_redraw()
	fit.call()
	parent.get_viewport().size_changed.connect(fit)
	screen.tree_exiting.connect(func(): parent.get_viewport().size_changed.disconnect(fit))
	return chart

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	land = Control.new()
	land.mouse_filter = Control.MOUSE_FILTER_IGNORE
	land.draw.connect(_draw_land)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/atlas.gdshader")
	paint.set_shader_parameter("areas", Trails.AREAS)
	paint.set_shader_parameter("blocks", 170.0 if mini else 114.0)
	paint.set_shader_parameter("crisp", true)
	paint.set_shader_parameter("wide", BEYOND_SPAN / Trails.SPAN)
	var hearts := PackedVector2Array()
	for lake in FishDB.LAKES:
		hearts.append(lake[2] / Trails.SPAN + Vector2.ONE * 0.5)
	hearts.append(Vector2.ONE * 0.5)
	paint.set_shader_parameter("heart", hearts)
	land.material = paint
	if mini:
		land.show_behind_parent = true
		add_child(land)
	else:
		_pixelate()
	_recall()

## Le terrain est dessiné en petit puis agrandi sans lissage, comme celui de la minimap.
func _pixelate() -> void:
	var view := SubViewport.new()
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	view.add_child(land)
	_screen = TextureRect.new()
	_screen.show_behind_parent = true
	_screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(view)
	add_child(_screen)
	_screen.texture = view.get_texture()
	var fit := func():
		var ratio := get_viewport().get_screen_transform().get_scale().x
		texel = maxf(roundf(TEXEL * ratio), 1.0) / ratio
		view.size = Vector2i((size / texel).ceil())
		land.size = view.size
		_screen.size = Vector2(view.size) * texel
		queue_redraw()
	fit.call()
	resized.connect(fit)
	get_viewport().size_changed.connect(fit)
	tree_exiting.connect(func(): get_viewport().size_changed.disconnect(fit))

## Un lac révélé reste gris tant que le joueur n'a pas ouvert la grande carte.
func _recall() -> void:
	seen.resize(FishDB.LAKES.size() + 1)
	for i in FishDB.LAKES.size():
		seen[i] = 1.0 if Game.discovered.get(i, false) else 0.0
	seen[Trails.VILLAGE] = 1.0
	land.material.set_shader_parameter("seen", seen)

## Les couleurs gagnent les zones de ces lacs. Renvoie quand c'est fini.
func uncover(lakes: Array) -> void:
	var spread := create_tween()
	spread.tween_method(func(t: float):
		for i in lakes:
			seen[i] = t
		land.material.set_shader_parameter("seen", seen)
		queue_redraw(), 0.0, 1.0, 3.0 if Game.motion else 0.01).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await spread.finished

## Zoom et déplacement de la grande carte, à la molette et au glisser.
var zoom := 1.0
var focus := Vector2.ZERO

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom = clampf(zoom * (1.25 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8), Trails.SPAN / BEYOND_SPAN, 4.0)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		focus -= event.relative / scale_m
	else:
		return
	accept_event()
	var room := Vector2.ONE * maxf(BEYOND_SPAN - size.x / (size.x / Trails.SPAN * zoom), 0.0) / 2.0
	focus = focus.clamp(-room, room)
	queue_redraw()

func follow(player: CharacterBody3D, destination: Node3D, outside: Variant = null) -> void:
	player_pos = flat(player.global_position if outside == null else outside)
	facing = flat(-player.pivot.global_basis.z).normalized()
	spin = 0.0
	var cam := player.get_viewport().get_camera_3d()
	if mini and cam:
		var ahead := flat(-cam.global_basis.z)
		if ahead.length() > 0.01:
			spin = Vector2.UP.angle() - ahead.angle()
	pin = destination
	_recall()
	queue_redraw()

func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

func plot(p: Vector2) -> Vector2:
	return ((p - center) * scale_m).rotated(spin) + size * 0.5

func caption(copy: String, p: Vector2, px: int, color: Color) -> void:
	var font := get_theme_default_font()
	var half := font.get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2
	var pos := p - Vector2(half, -px * 0.33)
	draw_string_outline(font, pos, copy, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Ink.DARK)
	draw_string(font, pos, copy, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

func frame() -> void:
	scale_m = MINI_SCALE if mini else size.x / Trails.SPAN * zoom
	# La minimap avance d'un pixel entier à la fois.
	var step := scale_m / texel
	center = ((player_pos if mini else focus) * step).round() / step

func _draw_land() -> void:
	frame()
	var half := size * 0.5 / texel
	var step := scale_m / texel
	land.draw_set_transform_matrix(Transform2D(spin, half) * Transform2D(0.0, -half))
	# La transparence dit au shader quelle carte il colorie ; il la rend opaque.
	land.draw_texture_rect(BEYOND, Rect2((Vector2.ONE * -0.5 * BEYOND_SPAN - center) * step + half, Vector2.ONE * BEYOND_SPAN * step), false, Color(1, 1, 1, 0.5))
	land.draw_texture_rect(ATLAS, Rect2((Vector2.ONE * -0.5 * Trails.SPAN - center) * step + half, Vector2.ONE * Trails.SPAN * step), false)

func _draw() -> void:
	frame()
	land.queue_redraw()
	if bare:
		return
	# Mêmes repères partout ; la grande carte y ajoute les noms.
	# De très loin, les noms se marcheraient dessus : la carte ne garde que l'essentiel.
	var close := mini or zoom > 0.7
	for site in get_tree().get_nodes_in_group("interactable"):
		if not close:
			break
		if (site is BusStop and show_stops) or site is CasinoBuilding:
			var loc := plot(flat(site.global_position))
			if not Rect2(Vector2.ZERO,size).has_point(loc):
				continue
			var is_bus := site is BusStop
			if is_bus and site.known():
				_stamp(STOP, loc)
			elif not mini:
				caption("?" if is_bus else "Casino", loc if is_bus else loc + Vector2(24, -16), 13, Ink.PAPER if is_bus else Ink.RED)
	for i in FishDB.LAKES.size() if close and not mini else 0:
		caption(Game.lake_name(i) if seen[i] > 0.6 else "???", plot(FishDB.LAKES[i][2]), 14, Ink.PAPER)
	if close and not mini and Game.cave_open:
		caption(Game.lake_name(FishDB.COELACAVE), plot(Volcano.MOUND), 12, Ink.GOLD)
	var shop := plot(SHOP)
	_stamp(HUT, shop)
	if not mini:
		caption("Boutique", shop - Vector2(0, 21), 13, Ink.GOLD)
		if zoom > 1.2:
			caption("Terrier", plot(flat(Burrow.SPOT)), 13, Ink.MINT)
	if close and not mini and Game.gps:
		caption("Terminus", plot(flat(Quests.TERMINUS)) - Vector2(0, 21), 14, Ink.RED)
	# Un « ! » où l'on propose une quête, un « ? » où l'on attend de tes nouvelles.
	for q in Quests.log_book() if close else []:
		var loc := plot(flat(q.at))
		if q.state != Quests.State.DONE and Rect2(Vector2.ZERO, size).has_point(loc):
			caption("!" if q.state == Quests.State.OPEN else "?", loc, 22, Ink.GOLD)
	if is_instance_valid(pin):
		var inset := (GOAL.get_size() / 2.0 + Vector2.ONE) * texel
		_stamp(GOAL, plot(flat(pin.global_position)).clamp(inset, size - inset))
	var here := (size / 2.0).floor() if mini else plot(player_pos).clamp(Vector2(14, 20), size - Vector2(14, 14))
	# Le regard du lapin, sur la grande carte seulement : la minimap tourne déjà avec lui.
	if Game.free_camera and not mini:
		var tip := ((here / texel + facing.rotated(spin) * 12.0).floor()) * texel
		draw_rect(Rect2(tip - Vector2.ONE * 2 * texel, Vector2.ONE * 5 * texel), Ink.DARK)
		draw_rect(Rect2(tip - Vector2.ONE * texel, Vector2.ONE * 3 * texel), Ink.GOLD)
	_stamp(BUNNY, here - Vector2(0, texel))

## Image centrée, calée sur les gros pixels de la carte.
func _stamp(image: Texture2D, p: Vector2) -> void:
	draw_texture_rect(image, Rect2((p / texel - image.get_size() / 2.0).round() * texel, image.get_size() * texel), false)
