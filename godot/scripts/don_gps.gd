class_name DonGps
extends Node3D
## Le GPS sur le tableau de bord du Don (epilogue.gd). Il montre ce qu'on n'avait pas deviné : la famille
## rayée n'était qu'une parmi d'autres, déjà barrées, et la route continue jusqu'à la ville suivante.

const SCREEN := Vector2(320, 240)
## Le village de Pruneau et la ville d'après, en pixels de l'écran.
const HOME := Vector2(62, 146)
const GOAL := Vector2(240, 74)
const ROAD := [HOME, Vector2(98, 158), Vector2(136, 142), Vector2(166, 116), Vector2(192, 98), GOAL]
## Les familles d'avant, et les petites routes entre elles.
const PAST := [Vector2(44, 80), Vector2(100, 64), Vector2(108, 104), Vector2(188, 156), Vector2(274, 138)]
const LANES := [[HOME, Vector2(48, 112), PAST[0], Vector2(70, 66), PAST[1], Vector2(112, 84), PAST[2], Vector2(88, 130), HOME],
	[PAST[1], Vector2(160, 46), Vector2(204, 54), GOAL, Vector2(268, 104), PAST[4], Vector2(234, 158), PAST[3], Vector2(150, 160), Vector2(136, 142), PAST[2]]]
const INK := Color("e8322c")
const NIGHT := Color("170d2b")
const PANEL := Color("2b1850")
const GOLD := Room.GOLD
## Grossissement de départ : l'écran ne montre alors que le village et ses lacs.
const CLOSE := 9.0

## Ce que l'écran montre : recul (0 : le village seul, 1 : tout le pays), traits de la croix, trajet, têtes comptées.
var back := 0.0
var struck := 0.0
var trip := 0.0
var kin := 0.0
var _note := ""
var _under := ""
var _pen := Control.new()
var _land: ImageTexture
var _near: ImageTexture
var _road := Curve2D.new()
var _clock := 0.0


func _ready() -> void:
	name = "GPS"
	_land = _country()
	_near = _village()
	for i in ROAD.size():
		var side: Vector2 = (ROAD[mini(i + 1, ROAD.size() - 1)] - ROAD[maxi(i - 1, 0)]) / 6.0
		_road.add_point(ROAD[i], -side, side)
	var view := SubViewport.new()
	view.size = SCREEN
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	_pen.size = SCREEN
	_pen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pen.draw.connect(_draw_screen)
	view.add_child(_pen)
	_case()
	var glass := MeshInstance3D.new()
	var pane := QuadMesh.new()
	pane.size = Vector2(0.56, 0.42)
	glass.mesh = pane
	glass.position = Vector3(0, 0.02, 0.026)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_texture = view.get_texture()
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	glass.material_override = paint
	add_child(glass)


# --- Le boîtier ------------------------------------------------------------------------------

## Une plaque aux coins ronds, face à lui.
func _plate(at: Vector3, size: Vector2, round_by: float, thick: float, color: Color) -> void:
	Props.part(self, "box", at, Vector3(size.x - round_by * 2.0, size.y, thick), color)
	Props.part(self, "box", at, Vector3(size.x, size.y - round_by * 2.0, thick), color)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			Props.part(self, "drum", at + Vector3(sx * (size.x / 2.0 - round_by), sy * (size.y / 2.0 - round_by), 0), Vector3(round_by * 2.0, thick, round_by * 2.0), color).rotation.x = PI / 2.0


## Laque violette cerclée d'or, un haut-de-forme sur la tête, deux nageoires, et son pied vissé au tableau de bord.
func _case() -> void:
	_plate(Vector3(0, -0.02, -0.03), Vector2(0.70, 0.62), 0.07, 0.05, GOLD)
	_plate(Vector3(0, -0.02, -0.015), Vector2(0.665, 0.585), 0.058, 0.055, Color("4a2a78"))
	_plate(Vector3(0, 0.02, 0.006), Vector2(0.60, 0.46), 0.022, 0.03, GOLD)
	_plate(Vector3(0, 0.02, 0.010), Vector2(0.582, 0.442), 0.016, 0.028, NIGHT)
	for s: float in [-1.0, 1.0]:
		for k in 3:
			var fin := Props.part(self, "ball", Vector3(0.375 * s, 0.07 - 0.075 * k, -0.03), Vector3(0.12 - 0.02 * k, 0.05, 0.03), GOLD if k == 1 else Color("6d43a8"))
			fin.rotation.z = s * (0.5 - 0.35 * k)
	Props.part(self, "drum", Vector3(0, 0.305, -0.03), Vector3(0.20, 0.014, 0.10), Color("6d43a8"))
	Props.part(self, "drum", Vector3(0, 0.355, -0.03), Vector3(0.115, 0.10, 0.075), Color("5d3589"))
	Props.part(self, "drum", Vector3(0, 0.325, -0.03), Vector3(0.121, 0.022, 0.080), GOLD, true)
	Props.part(self, "drum", Vector3(0, -0.40, -0.06), Vector3(0.05, 0.22, 0.05), GOLD)
	Props.part(self, "ball", Vector3(0, -0.33, -0.05), Vector3(0.11, 0.08, 0.08), Color("6d43a8"))
	for i in 3:
		Props.part(self, "drum", button(i) - Vector3(0, 0, 0.004), Vector3(0.062, 0.02, 0.062), GOLD).rotation.x = PI / 2.0
		Props.part(self, "ball", button(i), Vector3(0.046, 0.046, 0.034), [Color("ff4a55"), Color("ffe27a"), Color("7df0a2")][i], true)
	# La petite grille du haut-parleur.
	for i in 5:
		Props.part(self, "drum", Vector3(-0.24 + 0.032 * i, -0.265, 0.013), Vector3(0.012, 0.01, 0.012), NIGHT).rotation.x = PI / 2.0


## Rouge, or, vert : sous l'écran.
static func button(i: int) -> Vector3:
	return Vector3(0.10 + 0.075 * i, -0.265, 0.014)


# --- Les cartes ------------------------------------------------------------------------------

## Le pays, en aplats violets : mer à l'ouest, deux lacs, collines en courbes de niveau, neige au nord-est.
static func _country() -> ImageTexture:
	var made := Image.create(int(SCREEN.x), int(SCREEN.y), false, Image.FORMAT_RGB8)
	var hills := FastNoiseLite.new()
	hills.seed = 12
	hills.frequency = 0.011
	hills.fractal_octaves = 2
	for y in made.get_height():
		for x in made.get_width():
			var high := hills.get_noise_2d(x, y)
			var shore := (x - 16.0) / 60.0 + high * 0.8
			var lake := high + 0.40
			var cold := (x - 158.0) / 130.0 + (92.0 - y) / 70.0 + high * 0.8
			var hue := Color("3d2670")
			var wet := minf(shore, lake * 2.0)
			if wet < 0.0:
				hue = Color("1d2c66") if wet < -0.10 else Color("27418a")
			elif wet < 0.045:
				hue = Color("d9a24a")
			elif cold > 0.62:
				hue = Color("f1f0ff") if high < 0.12 else Color("cdd0f4") if high < 0.26 else Color("aab0e2")
			elif cold > 0.56:
				hue = Color("7d6fb8")
			elif high > 0.24:
				hue = Color("5d3f9c")
			elif high > 0.10:
				hue = Color("4c3185")
			made.set_pixel(x, y, hue)
	return ImageTexture.create_from_image(made)


## La vraie carte du joueur, dans les couleurs du Don : il reconnaît ses lacs.
static func _village() -> ImageTexture:
	var made: Image = preload("res://scripts/lake_map.gd").BEYOND.get_image().duplicate()
	if made.is_compressed():
		made.decompress()
	made.convert(Image.FORMAT_RGB8)
	made.resize(150, 150, Image.INTERPOLATE_TRILINEAR)
	var wet := func(x: int, y: int) -> bool:
		var c := made.get_pixel(clampi(x, 0, 149), clampi(y, 0, 149))
		return c.b > c.r * 1.25 and c.b > c.g * 0.95
	var inked := Image.create(150, 150, false, Image.FORMAT_RGB8)
	for y in 150:
		for x in 150:
			var hue := Color("3d2670")
			if wet.call(x, y):
				hue = Color("27418a")
			elif wet.call(x - 1, y) or wet.call(x + 1, y) or wet.call(x, y - 1) or wet.call(x, y + 1):
				hue = Color("6a83cf")
			inked.set_pixel(x, y, hue)
	return ImageTexture.create_from_image(inked)


func _process(delta: float) -> void:
	_clock += delta
	_pen.queue_redraw()


## Un point du pays, à l'écran : le recul garde le village sous les yeux jusqu'au bout.
func _plot(p: Vector2) -> Vector2:
	var zoom := _zoom()
	var t := (1.0 / zoom - 1.0 / CLOSE) / (1.0 - 1.0 / CLOSE)
	return (p - HOME) * zoom + (SCREEN * Vector2(0.5, 0.52)).lerp(HOME, t)


func _zoom() -> float:
	return pow(CLOSE, 1.0 - back)


func _draw_screen() -> void:
	var zoom := _zoom()
	# Le coup de plume fait trembler l'écran.
	var jolt := 2.5 * (1.0 - fposmod(struck, 1.0)) if struck > 0.0 and struck < 2.0 else 0.0
	_pen.draw_set_transform(Vector2(sin(_clock * 90.0), cos(_clock * 70.0)) * jolt)
	_pen.draw_texture_rect(_land, Rect2(_plot(Vector2.ZERO), SCREEN * zoom), false)
	for lane: Array in LANES:
		for pass_: Array in [[NIGHT, 4.0], [Color("a58bd8"), 2.0]]:
			for i in lane.size() - 1:
				_pen.draw_line(_plot(lane[i]), _plot(lane[i + 1]), pass_[0], pass_[1])
	var near := smoothstep(1.8, 4.5, zoom)
	if near > 0.0:
		var span := 275.0 * zoom / CLOSE * 3.0
		_pen.draw_texture_rect(_near, Rect2(_plot(HOME) - Vector2.ONE * span * 0.47, Vector2.ONE * span), false, Color(1, 1, 1, near))
	_travel()
	# Toutes les familles déjà livrées : leur croix est là depuis longtemps.
	for i in PAST.size():
		_family(_plot(PAST[i]), 1.0, 2.0)
	_family(_plot(HOME), lerpf(3.0, 1.0, smoothstep(0.0, 0.9, back)), struck)
	if trip > 0.0:
		var beat := fposmod(_clock * 0.8, 1.0)
		if trip >= 1.0:
			_pen.draw_arc(GOAL, 14.0 + 16.0 * beat, 0, TAU, 24, Color(GOLD, 1.0 - beat), 3.0)
		_family(GOAL, 1.0 + 0.12 * sin(_clock * 5.0), 0.0)
	_pen.draw_set_transform(Vector2.ZERO)
	_frame()


## Une épingle, une tête de lapin dedans, et la croix par-dessus : « drawn » va de 0 à 2.
func _family(at: Vector2, big: float, drawn: float) -> void:
	var gone := drawn >= 2.0
	var r := 11.5 * big
	var hub := (at - Vector2(0, r * 1.25)).round()
	for one: Array in [[2.4, NIGHT], [0.0, Color("8a7aa8") if gone else GOLD]]:
		var g: float = one[0]
		_pen.draw_colored_polygon(PackedVector2Array([hub + Vector2(-r * 0.72 - g, r * 0.62), hub + Vector2(r * 0.72 + g, r * 0.62), at + Vector2(0, g * 1.4)]), one[1])
		_pen.draw_circle(hub, r + g, one[1])
	_pen.draw_circle(hub, r - 2.2, Color("4b3b68") if gone else Color("5b3590"))
	var head: Texture2D = preload("res://scripts/lake_map.gd").BUNNY
	var size := head.get_size() * roundf(big) * (17.0 / head.get_height())
	_pen.draw_texture_rect(head, Rect2((hub - size / 2.0 - Vector2(0, 0.5)).round(), size.round()), false, Color("a79fc0") if gone and back > 0.5 else Color.WHITE)
	_cross(hub, r * 1.12, drawn)


## Deux coups de plume rouges, comme dans le Lapinodex : épais au départ, fins à l'arrivée.
func _cross(at: Vector2, reach: float, drawn: float) -> void:
	for i in 2:
		var t := clampf(drawn - i, 0.0, 1.0)
		if t < 0.06:
			continue
		var from := at + Vector2(-0.98 if i == 0 else 0.92, -0.92 if i == 0 else -1.05) * reach
		var to := at + Vector2(1.04 if i == 0 else -0.95, 1.0 if i == 0 else 0.88) * reach
		_brush(from, to, t, reach * 0.36 + 4.0, NIGHT)
		_brush(from, to, t, reach * 0.36 + 0.5, INK)
		if reach > 20.0:
			_brush(from + Vector2(-0.4, -1.6), to + Vector2(-0.4, -1.6), t * 0.8, reach * 0.09, Color("ff8a70"))
			if t >= 1.0:
				_pen.draw_circle(to + Vector2(3, 5), 2.6, INK)
				_pen.draw_circle(to + Vector2(-5, 7), 1.6, INK)


func _brush(from: Vector2, to: Vector2, t: float, wide: float, color: Color) -> void:
	var side := (to - from).orthogonal().normalized()
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in 13:
		var k := i / 12.0
		var w := wide * 0.5 * (1.0 - 0.6 * k * t) * (0.55 if i == 0 else 0.35 if i == 12 else 1.0) * (1.0 + 0.10 * sin(k * 21.0))
		var p := from.lerp(to, k * t) + side * wide * 0.22 * sin(k * t * 5.0)
		left.append(p + side * w)
		right.append(p - side * w)
	right.reverse()
	_pen.draw_colored_polygon(left + right, color)


## L'itinéraire, un ruban d'or où courent des chevrons, et sa petite voiture noire au bout.
func _travel() -> void:
	if trip <= 0.0:
		return
	var long := _road.get_baked_length() * trip
	var line := PackedVector2Array()
	for i in int(long / 3.0) + 1:
		line.append(_road.sample_baked(i * 3.0))
	line.append(_road.sample_baked(long))
	_pen.draw_polyline(line, NIGHT, 9.0)
	_pen.draw_polyline(line, GOLD, 5.0)
	var run := fposmod(_clock * 22.0, 12.0)
	while run < long - 4.0:
		var a := _road.sample_baked(run)
		var way := (_road.sample_baked(run + 2.0) - a).normalized()
		_pen.draw_polyline(PackedVector2Array([a - way * 2.0 + way.orthogonal() * 2.2, a + way * 1.5, a - way * 2.0 - way.orthogonal() * 2.2]), Color("8a4a12"), 1.4)
		run += 12.0
	if trip < 1.0:
		var at := _road.sample_baked(long).round()
		_pen.draw_circle(at, 11.0, GOLD)
		_pen.draw_circle(at, 9.0, Color("f7efff"))
		_pen.draw_rect(Rect2(at + Vector2(-7, -1), Vector2(14, 5)), NIGHT)
		_pen.draw_rect(Rect2(at + Vector2(-4, -5), Vector2(7, 5)), NIGHT)
		_pen.draw_rect(Rect2(at + Vector2(-2, -4), Vector2(4, 3)), Color("a57be0"))
		for x: float in [-4.0, 4.0]:
			_pen.draw_circle(at + Vector2(x, 4), 2.4, NIGHT)
			_pen.draw_circle(at + Vector2(x, 4), 1.0, GOLD)


## Par-dessus la carte : la barre du haut, et la carte de visite du prochain arrêt.
func _frame() -> void:
	_pen.draw_rect(Rect2(0, 0, SCREEN.x, 25), PANEL)
	_pen.draw_rect(Rect2(0, 25, SCREEN.x, 2), GOLD)
	_words("La tournée du Don", Vector2(8, 19), 17, GOLD, false)
	for i in 4:
		_pen.draw_rect(Rect2(270 + 6 * i, 17 - 3 * i, 4, 4 + 3 * i), Color("7df0a2"))
	_pen.draw_rect(Rect2(297, 9, 15, 10), Color("cfc3ea"), false, 1.5)
	_pen.draw_rect(Rect2(299, 11, 8, 6), Color("7df0a2"))
	if _note == "":
		return
	var tall := 52.0 if _under != "" else 38.0
	var card := StyleBoxFlat.new()
	card.bg_color = PANEL
	card.border_color = GOLD
	card.set_border_width_all(2)
	card.set_corner_radius_all(9)
	_pen.draw_style_box(card, Rect2(8, SCREEN.y - tall - 7, SCREEN.x - 16, tall))
	_words(_note, Vector2(SCREEN.x / 2.0, SCREEN.y - tall + 17), 23, Color("fff4d8"))
	if _under != "":
		var head: Texture2D = preload("res://scripts/lake_map.gd").BUNNY
		_words(_under, Vector2(SCREEN.x / 2.0 + 38, SCREEN.y - 14), 20, GOLD)
		for i in 3:
			var grown := clampf(kin - i, 0.0, 1.0)
			var size := head.get_size() * (17.0 / head.get_height()) * grown
			_pen.draw_texture_rect(head, Rect2(Vector2(82 + 21 * i, SCREEN.y - 21) - size / 2.0, size), false, [Color.WHITE, Color("ffdcb0"), Color("c9d2f2")][i])


func _words(copy: String, at: Vector2, px: int, color: Color, centred := true) -> void:
	var font := preload("res://assets/font/FishoFont.ttf")
	if centred:
		at.x -= font.get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2.0
	_pen.draw_string_outline(font, at.round(), copy, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, NIGHT)
	_pen.draw_string(font, at.round(), copy, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func write(note: String, under := "") -> void:
	_note = note
	_under = under


## Tout le récit, au rythme du joueur : la famille rayée, toutes les autres qui l'étaient déjà, puis la route de la suivante.
func tell() -> void:
	var slide := func(id: String, to: float, time: float) -> Signal:
		var tw := create_tween()
		tw.tween_property(self, id, to, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		return tw.finished
	var wait := func(time: float) -> Signal: return get_tree().create_timer(time, false).timeout
	await wait.call(1.3)
	Music.foley("plume", -2.0)
	await slide.call("struck", 1.0, 0.32)
	await wait.call(0.12)
	Music.foley("plume", -2.0, 0.88)
	await slide.call("struck", 2.0, 0.32)
	write("Terminé.")
	Music.cue(440, 0.8)
	await Dialogue.linger()
	write("")
	Music.foley("souffle", -14.0, 0.8)
	await slide.call("back", 1.0, 2.4)
	await wait.call(1.0)
	write("Prochain arrêt…")
	Music.foley("souffle", -14.0, 1.4)
	await slide.call("trip", 0.999, 2.2)
	trip = 1.0
	write("Garenne-les-Neiges", "3 familles")
	Music.cue(990, 1.5)
	for i in 3:
		await slide.call("kin", i + 1.0, 0.22)
		Music.cue(660 + 110 * i, 0.5)
	await Dialogue.linger()
