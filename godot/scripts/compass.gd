class_name Compass
extends Control
## La boussole, en haut au milieu : une planche qui défile avec le regard, avec les points cardinaux. Au-dessus,
## les repères : le terrier et l'arrêt le plus proche, toujours ; le reste seulement quand on en approche.
## Dessous, le nom et la distance de la cible ; pendant les premiers pas, une flèche-carotte montre aussi le chemin.

const WIDE := 420.0
const HIGH := 60.0
## Le haut de la planche. Les repères flottent au-dessus : jamais sur les lettres.
const TOP := 28.0
## L'image de la flèche, bien plus large qu'elle : elle tourne et avance sans jamais toucher le bord.
const VIEW := Vector2i(200, 120)
## Côté d'un de ses pixels, en pixels d'interface.
const PIXEL := 2
## Sous cette distance, en mètres, un endroit moins important se montre aussi.
const CLOSE := 45.0
## Ce qu'on voit de part et d'autre du regard, en radians.
const SIGHT := 1.75
const MAP := preload("res://scripts/lake_map.gd")
const WINDS := {"N": 0.0, "E": PI / 2.0, "S": PI, "O": -PI / 2.0}
var world: Node3D
## Celui qu'elle guide : à plusieurs, chaque vue a la sienne (coop_pane.gd).
var who: CharacterBody3D
var pin: Node3D
var pin_name := ""
## Les premiers pas : la flèche sort.
var lead := false
## Dans une part d'écran (coop_pane.gd) : la flèche seule, sans la planche ni le nom.
var bare := false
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
	# Les mêmes gros pixels que le reste du monde.
	var shot := _view.get_child(0) as SubViewport
	shot.msaa_3d = Viewport.MSAA_DISABLED
	shot.size = VIEW / PIXEL
	_view.texture_filter = TEXTURE_FILTER_NEAREST
	# Sous le nom de la cible, qui reste lisible.
	_view.position = Vector2((WIDE - VIEW.x) / 2.0, HIGH + 28)
	place = Ink.label(self, "", 17, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.place(place, 0, HIGH + 17, WIDE, 24)
	Ink.tag(place)
	_strip.visible = not bare
	place.visible = not bare
	if bare:
		set_anchors_preset(PRESET_TOP_LEFT)


## Angle entre le nord et une direction du monde.
static func bearing(way: Vector3) -> float:
	return atan2(way.x, -way.z)


func _process(delta: float) -> void:
	if not is_instance_valid(who):
		who = world.players[0] if world.players else null
	if not is_visible_in_tree() or not who:
		return
	var eye: Camera3D = world.split.eye_of(who)
	if eye:
		heading = bearing(-eye.global_basis.z)
	if not bare:
		_strip.queue_redraw()
	var aimed := is_instance_valid(pin)
	_view.visible = lead and aimed
	if not aimed:
		place.text = ""
		return
	var way: Vector3 = pin.global_position - who.global_position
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
	if not is_instance_valid(who):
		return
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
	var here: Vector3 = who.global_position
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
		_stamp(MAP.icon("but"), WIDE / 2.0 + clampf(off / SIGHT, -0.97, 0.97) * (WIDE / 2.0 - 20.0), true)
	# Les autres joueurs : leur tête et leur numéro. Dans le dos, ils attendent au bord, du bon côté.
	for one: Node3D in world.company():
		if one == who or ((one is Pal or world.split.together(one, who)) and here.distance_to(one.global_position) < 6.0):
			continue
		var off := wrapf(bearing(one.global_position - here) - heading, -PI, PI)
		var x := roundf(WIDE / 2.0 + clampf(off / SIGHT, -0.97, 0.97) * (WIDE / 2.0 - 20.0))
		var face: Texture2D = Kin.LIST[one.which()].mark
		_strip.draw_texture_rect(face, Rect2(Vector2(x, 21.0) - face.get_size(), face.get_size() * 2.0), false)
		var copy := "P%d" % (one.number() + 1)
		var from := Vector2(x - font.get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x / 2.0, 6)
		_strip.draw_string_outline(font, from, copy, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 7, Ink.DARK)
		_strip.draw_string(font, from, copy, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Kin.SEATS[one.number()])
	# Le regard : une petite dent sous la planche.
	for i in 5:
		_strip.draw_rect(Rect2(WIDE / 2.0 - 2.0 * i - 1.0, HIGH - 8.0 + 2.0 * i, 4.0 * i + 2.0, 2), Color("321a16") if i in [0, 4] else Ink.GOLD)


## [image ou signe, où].
func _sights() -> Array:
	var here: Vector3 = who.global_position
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


## La flèche : une carotte taillée en pointe, ses stries en travers et ses fanes derrière. Pointe vers -Z.
static func _needle() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var put := func(points: Array, tint: Color):
		st.set_color(tint)
		for p: Vector3 in points:
			st.add_vertex(p)
	# Une feuille plate : son contour noir dessous, sa couleur dessus.
	var leaf := func(shape: PackedVector2Array, high: float, tint: Color, rim: float):
		var edge: PackedVector2Array = Geometry2D.offset_polygon(shape, rim, Geometry2D.JOIN_ROUND)[0]
		for ply: Array in [[edge, high - 0.07, Toon.INK], [shape, high, tint]]:
			var flat := Geometry2D.triangulate_polygon(ply[0])
			for k in range(0, flat.size(), 3):
				put.call([0, 1, 2].map(func(j): return Vector3(ply[0][flat[k + j]].x, ply[1], ply[0][flat[k + j]].y)), ply[2])
	for one: Array in [[-0.62, "4f8a3c"], [0.62, "4f8a3c"], [0.0, "7fb94e"]]:
		var way := Vector2(sin(one[0]), cos(one[0]))
		var side := way.orthogonal()
		var from := Vector2(0, 0.42)
		leaf.call(PackedVector2Array([from - side * 0.09, from + way * 0.55 - side * 0.22, from + way * 1.05, from + way * 0.55 + side * 0.22, from + side * 0.09]), 0.02 if one[0] else 0.06, Color(one[1]), 0.09)
	var dart := PackedVector2Array([Vector2(0, -1.0), Vector2(0.30, -0.42), Vector2(0.66, 0.40), Vector2(0.40, 0.62), Vector2(0, 0.54), Vector2(-0.40, 0.62), Vector2(-0.66, 0.40), Vector2(-0.30, -0.42)])
	leaf.call(dart, 0.10, Color("f08a35"), 0.11)
	# Deux facettes de part et d'autre de l'arête : claire à gauche, sombre à droite.
	var peak := [Vector3(0, 0.12, -1.0), Vector3(0, 0.38, 0.10), Vector3(0, 0.14, 0.54)]
	for s: float in [-1.0, 1.0]:
		var tint := Color("ffab52") if s < 0.0 else Color("d96a22")
		var rim := [Vector3(0.30 * s, 0.12, -0.42), Vector3(0.66 * s, 0.12, 0.40), Vector3(0.40 * s, 0.12, 0.62)]
		put.call([peak[0], rim[0], peak[1]], tint)
		put.call([rim[0], rim[1], peak[1]], tint)
		put.call([rim[1], rim[2], peak[1]], tint)
		put.call([rim[2], peak[2], peak[1]], tint)
	# Les stries, d'un bord ou de l'autre, jamais jusqu'au milieu.
	for one: Array in [[-0.52, -1.0, 0.18], [-0.24, 1.0, 0.26], [0.02, -1.0, 0.30], [0.26, 1.0, 0.34]]:
		var z: float = one[0]
		# Posées juste sur la facette, dont le bord et l'arête montent vers les fanes.
		var wide := lerpf(0.30, 0.66, inverse_lerp(-0.42, 0.40, z))
		var ridge := lerpf(0.12, 0.38, clampf((z + 1.0) / 1.1, 0.0, 1.0))
		var on := func(x: float) -> Vector3: return Vector3(x * one[1], lerpf(ridge, 0.12, x / wide) + 0.03, z)
		var far: Vector3 = on.call(wide * 0.96)
		var near: Vector3 = on.call(maxf(0.04, wide - one[2]))
		put.call([far + Vector3(0, 0, -0.06), far + Vector3(0, 0, 0.06), near], Color("a8480e"))
	var made := MeshInstance3D.new()
	made.mesh = st.commit()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	made.material_override = paint
	return made
