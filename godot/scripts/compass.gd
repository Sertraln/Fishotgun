class_name Compass
extends Control
## La boussole, en haut au milieu : une planche qui défile avec le regard. Les points cardinaux, puis ce qui
## compte (boutique, casino, terrier, arrêts connus, quêtes) et la cible du guidage. Dessous, le nom et la
## distance de la cible ; pendant les premiers pas, une flèche en 3D montre aussi le chemin.

const WIDE := 420.0
const HIGH := 46.0
## Le haut de la planche : les repères sont plantés dessus.
const TOP := 14.0
## L'image de la flèche.
const VIEW := Vector2i(150, 124)
## Ce qu'on voit de part et d'autre du regard, en radians.
const SIGHT := 1.75
const MAP := preload("res://scripts/lake_map.gd")
const WINDS := {"N": 0.0, "E": PI / 2.0, "S": PI, "O": -PI / 2.0}
## Deux petits repères que la carte n'a pas. Chaque lettre est une couleur de TONES.
const TONES := {"k": "2b1a14", "r": "d8483f", "w": "fff4d8", "g": "7fb94e", "d": "4f8a3c", "b": "8a5530", "y": "ffc66a"}
const DIE := [
	".kkkkkkk.",
	"kwwwwwwrk",
	"kwkwwkwrk",
	"kwwwwwwrk",
	"kwwwkwwrk",
	"kwwwwwwrk",
	"kwkwwkwrk",
	"krrrrrrrk",
	".kkkkkkk."]
const HOME := [
	"....kkk....",
	"..kkgggkk..",
	".kgggggggk.",
	"kggkkkkkggk",
	"kgkbbbbbkgk",
	"kgkbbbbbkgk",
	"kdkbbbybkdk",
	"kdkbbbbbkdk",
	"kkkkkkkkkkk"]

var world: Node3D
var pin: Node3D
var pin_name := ""
## Les premiers pas : la flèche sort.
var lead := false
var place: Label
## Le regard, en radians depuis le nord, vers l'est.
var heading := 0.0
var _strip: Control
var _view: SubViewportContainer
var _arrow: Node3D
var _turn := 0.0
var _die := _paint(DIE)
var _home := _paint(HOME)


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
		_arrow.add_child(_wooden()), VIEW, Vector3(0, 1.0, 1.25))
	var eye := _view.find_children("*", "Camera3D", true, false)[0] as Camera3D
	# De la marge : elle tourne et avance sans jamais toucher le bord de son image.
	eye.position *= 1.12
	(_view.get_child(0) as SubViewport).msaa_3d = Viewport.MSAA_4X
	add_child(_view)
	_view.position = Vector2((WIDE - VIEW.x) / 2.0, HIGH - 12)
	place = Ink.label(self, "", 17, Ink.INK, HORIZONTAL_ALIGNMENT_CENTER)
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
	Ink.place(place, 0, HIGH + (110.0 if _view.visible else 17.0), WIDE, 24)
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
			_strip.draw_string_outline(font, Vector2(x - 5, 23), one[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 8, Color(Ink.DARK, _fade(x)))
			_strip.draw_string(font, Vector2(x - 5, 23), one[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(Ink.GOLD, _fade(x)))
	if is_instance_valid(pin):
		# La cible ne quitte jamais la planche : dans le dos, elle attend au bord du bon côté.
		var off := wrapf(bearing(pin.global_position - here) - heading, -PI, PI)
		_stamp(MAP.GOAL, WIDE / 2.0 + clampf(off / SIGHT, -0.97, 0.97) * (WIDE / 2.0 - 20.0), true)
	# Le regard : une petite dent sous la planche.
	for i in 5:
		_strip.draw_rect(Rect2(WIDE / 2.0 - 2.0 * i - 1.0, HIGH - 8.0 + 2.0 * i, 4.0 * i + 2.0, 2), Color("321a16") if i in [0, 4] else Ink.GOLD)


## [image ou signe, où].
func _sights() -> Array:
	var all := [[MAP.HUT, world.SHOP_POS], [_die, world.CASINO_POS], [_home, Burrow.SPOT]]
	for stop: BusStop in world.bus_stops:
		if stop.known():
			all.append([MAP.STOP, stop.global_position])
	for q in Quests.log_book():
		if q.state != Quests.State.DONE:
			all.append(["!" if q.state == Quests.State.OPEN else "?", q.at])
	return all


## Place sur la planche d'une direction, ou NAN si elle n'y est pas.
func _at(turn: float) -> float:
	var off := wrapf(turn - heading, -PI, PI) / SIGHT
	return WIDE / 2.0 + off * (WIDE / 2.0 - 20.0) if absf(off) < 1.0 else NAN


func _fade(x: float) -> float:
	return clampf((WIDE / 2.0 - 20.0 - absf(x - WIDE / 2.0)) / 34.0, 0.0, 1.0)


func _stamp(image: Texture2D, x: float, solid := false) -> void:
	# Le panneau d'arrêt de la carte est tout petit.
	var size := image.get_size() * (4.0 if image.get_width() < 8 else 2.0)
	_strip.draw_texture_rect(image, Rect2(Vector2(x, 13.0) - size / 2.0, size), false, Color(1, 1, 1, 1.0 if solid else _fade(x)))


static func _paint(rows: Array) -> ImageTexture:
	var image := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] != ".":
				image.set_pixel(x, y, Color(TONES[rows[y][x]]))
	return ImageTexture.create_from_image(image)


## Une grosse flèche de bois peint, la pointe vers -Z, l'arrière taillé en queue de poisson.
static func _wooden() -> Node3D:
	var made := Node3D.new()
	var edge := PackedVector2Array([Vector2(0, -1.0), Vector2(0.82, -0.08), Vector2(0.36, -0.08), Vector2(0.36, 0.52), Vector2(0.62, 1.0), Vector2(0, 0.74), Vector2(-0.62, 1.0), Vector2(-0.36, 0.52), Vector2(-0.36, -0.08), Vector2(-0.82, -0.08)])
	# Le trait noir d'abord : la même en plus grand, à l'envers.
	made.add_child(_slab(edge, 0.30, 0.0, 0.085, Toon.INK, Toon.INK, true))
	made.add_child(_slab(edge, 0.30, 0.07, 0.0, Color("ffb52e"), Color("d9781f"), false))
	return made


## Un contour épais de « deep », arêtes rabotées de « bevel », élargi de « wide ».
static func _slab(edge: PackedVector2Array, deep: float, bevel: float, wide: float, top: Color, side: Color, inside_out: bool) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var n := edge.size()
	var ring := func(by: float, y: float) -> PackedVector3Array:
		var all := PackedVector3Array()
		for i in n:
			var a := (edge[i] - edge[i - 1]).normalized().orthogonal()
			var b := (edge[(i + 1) % n] - edge[i]).normalized().orthogonal()
			# Le coin suit ses deux bords ; les pointes très fines ne partent pas au loin.
			var p := edge[i] + (a + b) / maxf(1.0 + a.dot(b), 0.55) * by
			all.append(Vector3(p.x, y, p.y))
		return all
	var half := deep / 2.0
	var rings: Array = [ring.call(wide - bevel, -half - wide), ring.call(wide, bevel - half - wide), ring.call(wide, half + wide - bevel), ring.call(wide - bevel, half + wide)]
	var put := func(points: Array, tint: Color):
		st.set_color(tint)
		for p: Vector3 in points:
			st.add_vertex(p)
	for r in 3:
		for i in n:
			var j := (i + 1) % n
			var tint := side if r < 2 else top.lightened(0.35)
			put.call([rings[r][i], rings[r + 1][j], rings[r + 1][i]], tint)
			put.call([rings[r][i], rings[r][j], rings[r + 1][j]], tint)
	var fan := Geometry2D.triangulate_polygon(edge)
	for k in range(0, fan.size(), 3):
		put.call([rings[3][fan[k]], rings[3][fan[k + 1]], rings[3][fan[k + 2]]], top)
		put.call([rings[0][fan[k]], rings[0][fan[k + 2]], rings[0][fan[k + 1]]], side)
	st.generate_normals()
	var made := MeshInstance3D.new()
	made.mesh = st.commit()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.cull_mode = BaseMaterial3D.CULL_FRONT if inside_out else BaseMaterial3D.CULL_BACK
	made.material_override = paint
	return made
