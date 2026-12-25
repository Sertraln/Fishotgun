class_name Compass
extends Control
## La boussole, en haut au milieu : une planche qui défile avec le regard, avec les points cardinaux. Au-dessus,
## les repères : le terrier et l'arrêt le plus proche, toujours ; le reste seulement quand on en approche.
## Dessous, le nom et la distance de la cible ; pendant les premiers pas, une flèche en 3D montre aussi le chemin.

const WIDE := 420.0
const HIGH := 60.0
## Le haut de la planche. Les repères flottent au-dessus : jamais sur les lettres.
const TOP := 28.0
## L'image de la flèche, bien plus large qu'elle : elle tourne et avance sans jamais toucher le bord.
const VIEW := Vector2i(200, 120)
## Sous cette distance, en mètres, un endroit moins important se montre aussi.
const CLOSE := 45.0
## Ce qu'on voit de part et d'autre du regard, en radians.
const SIGHT := 1.75
const MAP := preload("res://scripts/lake_map.gd")
const WINDS := {"N": 0.0, "E": PI / 2.0, "S": PI, "O": -PI / 2.0}
var world: Node3D
var pin: Node3D
var pin_name := ""
## Les premiers pas : la flèche sort.
var lead := false
var place: Label
## Le regard, en radians depuis le nord, vers l'est.
var heading := 0.0
var _strip: Control
var _view: TextureRect
var _arrow: Node3D
var _turn := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_CENTER_TOP)
	offset_left = -WIDE / 2.0
	offset_right = WIDE / 2.0
	offset_top = 12
	offset_bottom = 12 + HIGH
	_strip = Control.new()
	_strip.mouse_filter = MOUSE_FILTER_IGNORE
	_strip.texture_filter = TEXTURE_FILTER_NEAREST
	_strip.draw.connect(_draw_strip)
	add_child(_strip)
	Ink.place(_strip, 0, 0, WIDE, HIGH)
	_view = Ink.model_view(func(root: Node3D):
		_arrow = Node3D.new()
		root.add_child(_arrow)
		_arrow.add_child(_needle()), VIEW, Vector3(0, 1.0, 1.1))
	var eye := _view.find_children("*", "Camera3D", true, false)[0] as Camera3D
	eye.look_at_from_position(Vector3(0, 1.0, 1.1).normalized() * 7.2, Vector3.ZERO, Vector3.UP)
	add_child(_view)
	# Sous le nom de la cible, qui reste lisible.
	_view.position = Vector2((WIDE - VIEW.x) / 2.0, HIGH + 28)
	place = Ink.label(self, "", 17, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.place(place, 0, HIGH + 17, WIDE, 24)
	Ink.tag(place)


## Angle entre le nord et une direction du monde.
static func bearing(way: Vector3) -> float:
	return atan2(way.x, -way.z)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not world.player:
		return
	var eye := get_viewport().get_camera_3d()
	if eye:
		heading = bearing(-eye.global_basis.z)
	_strip.queue_redraw()
	var aimed := is_instance_valid(pin)
	_view.visible = lead and aimed
	if not aimed:
		place.text = ""
		return
	var way: Vector3 = pin.global_position - world.player.global_position
	place.text = "%s   %d m" % [pin_name, roundi(Vector2(way.x, way.z).length())]
	if _view.visible:
		_turn = lerp_angle(_turn, heading - bearing(way), 1.0 - exp(-10.0 * delta))
		_arrow.rotation.y = _turn
		if Game.motion:
			# Elle pique vers l'avant, comme si elle tirait le lapin.
			var beat := Time.get_ticks_msec() * 0.001
			_arrow.position = _arrow.basis * Vector3(0, 0, -0.12 * sin(beat * 4.6))
			_arrow.rotation.z = 0.09 * sin(beat * 2.3)


## Une planche en gros pixels, aux couleurs du cadre de la carte ; ses veines défilent avec le regard.
func _draw_plank() -> void:
	var board := Rect2(0, TOP, WIDE, HIGH - TOP)
	_strip.draw_rect(board.grow_individual(-2, 0, -2, 0), Color("321a16"))
	_strip.draw_rect(board.grow_individual(0, -2, 0, -2), Color("321a16"))
	_strip.draw_rect(board.grow(-2), Color("a5694c"))
	_strip.draw_rect(Rect2(2, TOP + 2, WIDE - 4, 2), Color("d09a6c"))
	_strip.draw_rect(Rect2(2, HIGH - 6, WIDE - 4, 4), Color("7f4a37"))
	for i in 18:
		var x := fposmod(i * 71.0 - heading / SIGHT * (WIDE / 2.0 - 20.0), WIDE + 60.0) - 30.0
		var from := maxf(4.0, snappedf(x, 2.0))
		var to := minf(WIDE - 4.0, snappedf(x + 14.0 + (i * 37) % 26, 2.0))
		if to > from:
			_strip.draw_rect(Rect2(from, TOP + 6 + (i * 5) % 9 * 2, to - from, 2), Color("93593f"))


func _draw_strip() -> void:
	_draw_plank()
	var font := get_theme_default_font()
	for i in 24:
		var turn := TAU * i / 24.0
		var x := _at(turn)
		if is_nan(x) or i % 6 == 0:
			continue
		var tall := 10.0 if i % 3 == 0 else 6.0
		_strip.draw_rect(Rect2(x - 1.0, HIGH - 7.0 - tall, 2, tall), Color(Ink.PAPER, 0.55 * _fade(x)))
	for wind: String in WINDS:
		var x := _at(WINDS[wind])
		if is_nan(x):
			continue
		var ink := Color(Ink.GOLD if wind == "N" else Ink.PAPER, _fade(x))
		var from := Vector2(x - font.get_string_size(wind, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x / 2.0, HIGH - 8)
		_strip.draw_string_outline(font, from, wind, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, Color(Ink.DARK, _fade(x)))
		_strip.draw_string(font, from, wind, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ink)
	var here: Vector3 = world.player.global_position
	# Le plus lointain d'abord : ce qui est tout près passe devant.
	var sights := _sights()
	sights.sort_custom(func(a, b): return here.distance_squared_to(a[1]) > here.distance_squared_to(b[1]))
	for one: Array in sights:
		var x := _at(bearing(one[1] - here))
		if is_nan(x):
			continue
		if one[0] is Texture2D:
			_stamp(one[0], x)
		else:
			_strip.draw_string_outline(font, Vector2(x - 5, 22), one[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 8, Color(Ink.DARK, _fade(x)))
			_strip.draw_string(font, Vector2(x - 5, 22), one[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(Ink.GOLD, _fade(x)))
	if is_instance_valid(pin):
		# La cible ne quitte jamais la planche : dans le dos, elle attend au bord du bon côté.
		var off := wrapf(bearing(pin.global_position - here) - heading, -PI, PI)
		_stamp(MAP.GOAL, WIDE / 2.0 + clampf(off / SIGHT, -0.97, 0.97) * (WIDE / 2.0 - 20.0), true)
	# Le regard : une petite dent sous la planche.
	for i in 5:
		_strip.draw_rect(Rect2(WIDE / 2.0 - 2.0 * i - 1.0, HIGH - 8.0 + 2.0 * i, 4.0 * i + 2.0, 2), Color("321a16") if i in [0, 4] else Ink.GOLD)


## [image ou signe, où].
func _sights() -> Array:
	var here: Vector3 = world.player.global_position
	var all := [[MAP.icon("terrier"), Burrow.SPOT]]
	var stops: Array = world.bus_stops.filter(func(s): return s.known())
	stops.sort_custom(func(a, b): return here.distance_squared_to(a.global_position) < here.distance_squared_to(b.global_position))
	if stops:
		all.append([MAP.icon("bus"), stops[0].global_position])
	var minor := [[MAP.icon("boutique"), world.SHOP_POS], [MAP.icon("casino"), world.CASINO_POS]]
	for q in Quests.log_book():
		if q.state != Quests.State.DONE:
			minor.append(["!" if q.state == Quests.State.OPEN else "?", q.at])
	return all + minor.filter(func(one): return Vector2(one[1].x - here.x, one[1].z - here.z).length() < CLOSE)


## Place sur la planche d'une direction, ou NAN si elle n'y est pas.
func _at(turn: float) -> float:
	var off := wrapf(turn - heading, -PI, PI) / SIGHT
	return WIDE / 2.0 + off * (WIDE / 2.0 - 20.0) if absf(off) < 1.0 else NAN


func _fade(x: float) -> float:
	return clampf((WIDE / 2.0 - 20.0 - absf(x - WIDE / 2.0)) / 34.0, 0.0, 1.0)


func _stamp(image: Texture2D, x: float, solid := false) -> void:
	var size := image.get_size() * 2.0
	_strip.draw_texture_rect(image, Rect2(Vector2(x, 12.0) - size / 2.0, size), false, Color(1, 1, 1, 1.0 if solid else _fade(x)))


## La flèche : une aiguille de boussole, courte et large, taillée à facettes, cernée de blanc. Pointe vers -Z.
static func _needle() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dart := PackedVector2Array([Vector2(0, -0.92), Vector2(0.70, 0.74), Vector2(0, 0.36), Vector2(-0.70, 0.74)])
	var put := func(points: Array, tint: Color):
		st.set_color(tint)
		for p: Vector3 in points:
			st.add_vertex(p)
	# Le trait noir, puis le liseré blanc : la même forme, élargie à coins ronds.
	for ply: Array in [[0.27, -0.24, 0.02, Toon.INK, Toon.INK], [0.17, -0.14, 0.05, Color("fff8e6"), Color("d8c39a")]]:
		var edge: PackedVector2Array = Geometry2D.offset_polygon(dart, ply[0], Geometry2D.JOIN_ROUND)[0]
		for i in edge.size():
			var a := edge[i]
			var b := edge[(i + 1) % edge.size()]
			var low := [Vector3(a.x, ply[1], a.y), Vector3(b.x, ply[1], b.y)]
			var high := [Vector3(a.x, ply[2], a.y), Vector3(b.x, ply[2], b.y)]
			put.call([low[0], low[1], high[1], low[0], high[1], high[0]], ply[4])
		var flat := Geometry2D.triangulate_polygon(edge)
		for k in range(0, flat.size(), 3):
			put.call([0, 1, 2].map(func(j): return Vector3(edge[flat[k + j]].x, ply[2], edge[flat[k + j]].y)), ply[3])
	# Les facettes : claires à gauche, sombres à droite, l'arête au milieu.
	var rim: Array = Array(dart).map(func(p): return Vector3(p.x, 0.07, p.y))
	var peak := Vector3(0, 0.34, 0.12)
	put.call([rim[0], peak, rim[3]], Color("ffd865"))
	put.call([rim[0], rim[1], peak], Color("f29a2e"))
	put.call([rim[3], peak, rim[2]], Color("f7b63e"))
	put.call([rim[1], rim[2], peak], Color("cf7420"))
	var made := MeshInstance3D.new()
	made.mesh = st.commit()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	made.material_override = paint
	return made
