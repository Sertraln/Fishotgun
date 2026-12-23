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
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if mini else CanvasItem.TEXTURE_FILTER_LINEAR
	land = Control.new()
	land.mouse_filter = Control.MOUSE_FILTER_IGNORE
	land.show_behind_parent = true
	land.draw.connect(_draw_land)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/atlas.gdshader")
	paint.set_shader_parameter("areas", Trails.AREAS)
	paint.set_shader_parameter("blocks", 170.0 if mini else 114.0)
	paint.set_shader_parameter("crisp", mini)
	paint.set_shader_parameter("wide", BEYOND_SPAN / Trails.SPAN)
	var hearts := PackedVector2Array()
	for lake in FishDB.LAKES:
		hearts.append(lake[2] / Trails.SPAN + Vector2.ONE * 0.5)
	hearts.append(Vector2.ONE * 0.5)
	paint.set_shader_parameter("heart", hearts)
	land.material = paint
	add_child(land)
	_recall()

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

func follow(player: CharacterBody3D, destination: Node3D) -> void:
	player_pos = flat(player.global_position)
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
	center = (player_pos * scale_m).round() / scale_m if mini else focus

func _draw_land() -> void:
	frame()
	land.draw_set_transform_matrix(Transform2D(spin, size * 0.5) * Transform2D(0.0, -size * 0.5))
	# La transparence dit au shader quelle carte il colorie ; il la rend opaque.
	land.draw_texture_rect(BEYOND, Rect2((Vector2.ONE * -0.5 * BEYOND_SPAN - center) * scale_m + size * 0.5, Vector2.ONE * BEYOND_SPAN * scale_m), false, Color(1, 1, 1, 0.5))
	land.draw_texture_rect(ATLAS, Rect2((Vector2.ONE * -0.5 * Trails.SPAN - center) * scale_m + size * 0.5, Vector2.ONE * Trails.SPAN * scale_m), false)

func _draw() -> void:
	frame()
	land.queue_redraw()
	if bare:
		return
	# La minicarte s'en tient au terrain, au lapin, aux arrêts connus et à la destination.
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
			if mini:
				if is_bus and site.known():
					_stamp(STOP, loc)
				continue
			draw_circle(loc,9,Ink.DARK)
			var known: bool = not is_bus or site.known()
			draw_circle(loc,7,Color("7d878d") if not known else Ink.MINT if is_bus else Ink.RED)
			caption("?" if not known else "B" if is_bus else "C",loc,12,Ink.PAPER)
	for i in FishDB.LAKES.size() if close and not mini else 0:
		caption(Game.lake_name(i) if seen[i] > 0.6 else "???", plot(FishDB.LAKES[i][2]), 14, Ink.PAPER)
	if mini:
		_mini_marks()
		return
	if close and Game.cave_open:
		caption(Game.lake_name(FishDB.COELACAVE), plot(Volcano.MOUND), 12, Ink.GOLD)
	var shop := plot(SHOP)
	draw_rect(Rect2(shop-Vector2(7,6), Vector2(14,13)), Ink.DARK)
	draw_rect(Rect2(shop-Vector2(5,5), Vector2(10,10)), Ink.GOLD)
	draw_colored_polygon(PackedVector2Array([shop+Vector2(-10,-3), shop+Vector2(0,-12), shop+Vector2(10,-3)]), Ink.RED)
	caption("Boutique", shop - Vector2(0,20), 13, Ink.GOLD)
	if is_instance_valid(pin):
		var marker := plot(flat(pin.global_position))
		var inset := Vector2(13,13)
		marker = marker.clamp(inset, size-inset)
		draw_circle(marker,10,Ink.DARK,false,5,true)
		draw_circle(marker,10,Ink.GOLD,false,3,true)
	_bunny(plot(player_pos).clamp(Vector2(14, 20), size - Vector2(14, 14)))

## Image centrée sur un pixel entier.
func _stamp(image: Texture2D, p: Vector2) -> void:
	draw_texture(image, (p - image.get_size() / 2.0).round())

func _mini_marks() -> void:
	_stamp(HUT, plot(SHOP))
	if is_instance_valid(pin):
		var inset := GOAL.get_size() / 2.0 + Vector2.ONE
		_stamp(GOAL, plot(flat(pin.global_position)).clamp(inset, size - inset))
	var middle := size / 2.0
	# Caméra fixe : on regarde toujours le nord, la flèche ne dirait rien.
	if Game.free_camera:
		var heading := facing.rotated(spin)
		var tip := (middle + heading * 12.0).floor()
		draw_rect(Rect2(tip - Vector2.ONE * 2, Vector2.ONE * 5), Ink.DARK)
		draw_rect(Rect2(tip - Vector2.ONE, Vector2.ONE * 3), Ink.GOLD)
	_stamp(BUNNY, middle - Vector2(0, 1))

func _bunny(p: Vector2) -> void:
	var heading := facing.rotated(spin)
	# Caméra fixe : on regarde toujours le nord, la flèche ne dirait rien.
	if Game.free_camera:
		var nose := p + heading * 26
		var base := p + heading * 16
		var side := heading.orthogonal() * 6
		draw_colored_polygon(PackedVector2Array([nose,base-side,base+side]), Ink.GOLD)
		draw_polyline(PackedVector2Array([base-side,nose,base+side,base-side]), Ink.DARK, 2, true)
	for sign_x in [-1,1]:
		var start := p + Vector2(sign_x * 3,-4)
		var end := p + Vector2(sign_x * 6,-15)
		for j in 3:
			var width: float = [10.0,6.0,2.4][j]
			var color: Color = [Ink.DARK, Color.WHITE, Ink.RED][j]
			draw_line(start,end,color,width,true)
			draw_circle(end,width/2,color,true,-1,true)
	draw_circle(p,11,Ink.DARK,true,-1,true)
	draw_circle(p,8.5,Color.WHITE,true,-1,true)
	for x in [-4,4]:
		draw_circle(p+Vector2(x,-1),1.6,Ink.DARK,true,-1,true)
	draw_circle(p+Vector2(0,2),1.5,Ink.RED)
