class_name DonGps
extends Node3D
## Le GPS sur le tableau de bord du Don (epilogue.gd). Il montre ce qu'on n'avait pas deviné : le village
## rayé n'était qu'un parmi d'autres, et la route continue jusqu'au suivant.

const SCREEN := Vector2(384, 288)
## Le village de Pruneau et la ville d'après, en pixels de l'écran.
const HOME := Vector2(84, 212)
const GOAL := Vector2(282, 62)
const ROAD := [HOME, Vector2(132, 190), Vector2(168, 206), Vector2(214, 186), Vector2(226, 142), Vector2(262, 118), GOAL]
## Ceux d'avant : déjà rayés, et le nom de chacun.
const PAST := [["Clapier-sur-Mer", Vector2(82, 116)], ["Luzerne", Vector2(142, 46)], ["Bois-Lapin", Vector2(160, 146)], ["Trèfle-les-Bains", Vector2(196, 226)], ["Carotte-le-Haut", Vector2(306, 176)]]
const INK := Color("e2322f")
const NIGHT := Color("1d1230")
## Grossissement de départ : l'écran ne montre alors que le village et ses lacs.
const CLOSE := 9.0

## Ce que l'écran montre : recul (0 : le village seul, 1 : tout le pays), traits d'encre, trajet.
var back := 0.0
var struck := 0.0
var past := 0.0
var trip := 0.0
var note := ""
var _pen := Control.new()
var _land: ImageTexture
var _road := Curve2D.new()
var _clock := 0.0


func _ready() -> void:
	name = "GPS"
	_land = _country()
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
	# Le même boîtier que dans le tiroir du Bureau, couché.
	Props.part(self, "box", Vector3(0, -0.02, -0.03), Vector3(0.66, 0.58, 0.05), Room.GOLD)
	Props.part(self, "box", Vector3(0, -0.02, -0.02), Vector3(0.62, 0.54, 0.06), Color("4a2a78"))
	Props.part(self, "drum", Vector3(0.27, 0.32, -0.02), Vector3(0.025, 0.14, 0.025), Color("241a30"))
	Props.part(self, "ball", Vector3(0.27, 0.40, -0.02), Vector3.ONE * 0.045, Color("e0782f"), true)
	for i in 3:
		Props.part(self, "ball", button(i), Vector3(0.05, 0.05, 0.03), [Color("ff4a55"), Room.GOLD, Color("7df0a2")][i], true)
	var glass := MeshInstance3D.new()
	var pane := QuadMesh.new()
	pane.size = Vector2(0.56, 0.42)
	glass.mesh = pane
	glass.position = Vector3(0, 0.02, 0.012)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_texture = view.get_texture()
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	glass.material_override = paint
	add_child(glass)


## Rouge, or, vert : sous l'écran.
static func button(i: int) -> Vector3:
	return Vector3(0.12 + 0.065 * i, -0.24, 0.012)


## Le pays, en gros pixels : la mer à l'ouest, des bois, des lacs, et la neige au nord-est.
static func _country() -> ImageTexture:
	var made := Image.create(int(SCREEN.x), int(SCREEN.y), false, Image.FORMAT_RGB8)
	var hills := FastNoiseLite.new()
	hills.seed = 12
	hills.frequency = 0.016
	hills.fractal_octaves = 4
	for y in range(0, made.get_height(), 2):
		for x in range(0, made.get_width(), 2):
			var high := hills.get_noise_2d(x, y)
			var fine := hills.get_noise_2d(x * 3.0 + 900.0, y * 3.0)
			var shore := (x - 34.0) / 90.0 + high * 0.9
			var cold := (x - 150.0) / 190.0 + (110.0 - y) / 90.0 + high * 1.1
			var hue := Color("5fae5c")
			if shore < 0.0 or high < -0.36:
				hue = Color("2f6fb0") if minf(shore, (high + 0.36) * 2.0) < -0.10 else Color("4f9ad0")
			elif shore < 0.07 or high < -0.33:
				hue = Color("ecd59a")
			elif cold > 0.75:
				hue = Color("8fa2c4") if high > 0.24 else Color("bccde6") if fine > 0.16 else Color("eef4fc")
			elif cold > 0.60:
				hue = Color("a9cfae")
			elif high > 0.27:
				hue = Color("8b7f86") if fine > 0.0 else Color("a3969a")
			elif fine > 0.10:
				hue = Color("3f8a4c")
			made.fill_rect(Rect2i(x, y, 2, 2), hue)
	return ImageTexture.create_from_image(made)


func _process(delta: float) -> void:
	_clock += delta
	_pen.queue_redraw()


## Un point du pays, à l'écran : le recul garde le village sous les yeux jusqu'au bout.
func _plot(p: Vector2) -> Vector2:
	var zoom := _zoom()
	var t := (1.0 / zoom - 1.0 / CLOSE) / (1.0 - 1.0 / CLOSE)
	return (p - HOME) * zoom + (SCREEN * Vector2(0.5, 0.45)).lerp(HOME, t)


func _zoom() -> float:
	return pow(CLOSE, 1.0 - back)


func _draw_screen() -> void:
	var zoom := _zoom()
	_pen.draw_texture_rect(_land, Rect2(_plot(Vector2.ZERO), SCREEN * zoom), false)
	# De près, la vraie carte du joueur : il reconnaît ses lacs.
	var near := smoothstep(1.6, 4.5, zoom)
	if near > 0.0:
		var span := 330.0 * zoom / CLOSE * 3.0
		_pen.draw_texture_rect(preload("res://scripts/lake_map.gd").BEYOND, Rect2(_plot(HOME) - Vector2.ONE * span * 0.47, Vector2.ONE * span), false, Color(1, 1, 1, near))
	var far := smoothstep(0.75, 1.0, back)
	for i in PAST.size():
		if far > 0.0:
			_burrow(_plot(PAST[i][1]), Color("c99a5e"), far)
			_words(PAST[i][0], _plot(PAST[i][1]) + Vector2(0, 21), 15, Color(Ink.PAPER, far))
			_cross(_plot(PAST[i][1]), 11.0, (past - i) * 2.0)
	_travel()
	# Le lapin blanc de la minimap, sous l'encre encore fraîche.
	var rabbit: Texture2D = preload("res://scripts/lake_map.gd").BUNNY
	var big := lerpf(6.0, 1.0, back)
	var here := _plot(HOME)
	_pen.draw_texture_rect(rabbit, Rect2(here - rabbit.get_size() * big / 2.0, rabbit.get_size() * big), false)
	_cross(here, lerpf(66.0, 13.0, back), struck)
	if note != "":
		_pen.draw_rect(Rect2(0, SCREEN.y - 32, SCREEN.x, 32), NIGHT)
		_pen.draw_rect(Rect2(0, SCREEN.y - 34, SCREEN.x, 2), Room.GOLD)
		_words(note, Vector2(SCREEN.x / 2.0, SCREEN.y - 10), 21 if note.length() < 20 else 18, Room.GOLD)


## La route en pointillés d'or, et une petite voiture noire au bout.
func _travel() -> void:
	if trip <= 0.0:
		return
	var long := _road.get_baked_length() * trip
	for i in int(long / 10.0) + 1:
		var a := _road.sample_baked(i * 10.0)
		var b := _road.sample_baked(minf(i * 10.0 + 6.0, long))
		_pen.draw_line(a, b, NIGHT, 7.0)
		_pen.draw_line(a, b, Room.GOLD, 3.0)
	var beat := 0.5 + 0.5 * sin(_clock * 7.0)
	if trip >= 1.0:
		_pen.draw_arc(GOAL, 15.0 + 5.0 * beat, 0, TAU, 20, Room.GOLD, 3.0)
	_burrow(GOAL, Color("eef4fc"), 1.0)
	if trip < 1.0:
		var at := _road.sample_baked(long).round()
		_pen.draw_rect(Rect2(at + Vector2(-9, -5), Vector2(18, 9)), NIGHT)
		_pen.draw_rect(Rect2(at + Vector2(-5, -10), Vector2(9, 6)), NIGHT)
		_pen.draw_rect(Rect2(at + Vector2(-3, -8), Vector2(5, 3)), Color("a57be0"))
		_pen.draw_rect(Rect2(at + Vector2(7, -3), Vector2(3, 3)), Color("ffe9a3"))


## Une butte, sa porte et sa fenêtre éclairée.
func _burrow(at: Vector2, hill: Color, seen: float) -> void:
	at = at.round()
	for row: Array in [[9, NIGHT], [7, hill]]:
		for y in range(-int(row[0]), 7 if row[0] == 9 else 5):
			var half := sqrt(maxf(0.0, row[0] * row[0] - minf(y, 0) * minf(y, 0)))
			_pen.draw_rect(Rect2(at + Vector2(-roundf(half) - 1, y), Vector2(roundf(half) * 2 + 2, 1)), Color(row[1], seen))
	_pen.draw_rect(Rect2(at + Vector2(-3, -1), Vector2(6, 6)), Color(Color("5a3222"), seen))
	_pen.draw_rect(Rect2(at + Vector2(1, 1), Vector2(1, 1)), Color(Room.GOLD, seen))


## Deux traits d'encre rouge : « drawn » va de 0 à 2.
func _cross(at: Vector2, reach: float, drawn: float) -> void:
	for i in 2:
		var t := clampf(drawn - i, 0.0, 1.0)
		if t > 0.0:
			var from := at + Vector2(-0.95 if i == 0 else 0.9, -1.0) * reach
			var to := at + Vector2(1.0 if i == 0 else -0.9, 0.9) * reach
			for pass_: Array in [[NIGHT, 0.17], [INK, 0.09]]:
				_pen.draw_line(from, from.lerp(to, t), pass_[0], 3.0 + reach * pass_[1])


func _words(copy: String, middle: Vector2, px: int, color: Color) -> void:
	var font := preload("res://assets/font/FishoFont.ttf")
	var at := (middle - Vector2(font.get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2.0, 0)).round()
	_pen.draw_string_outline(font, at, copy, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(NIGHT, color.a))
	_pen.draw_string(font, at, copy, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


## Tout le récit, au rythme du joueur : le village rayé, tous les autres, puis la route du suivant.
func tell() -> void:
	var slide := func(id: String, to: float, time: float) -> Tween:
		var tw := create_tween()
		tw.tween_property(self, id, to, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		return tw
	var wait := func(time: float) -> Signal: return get_tree().create_timer(time).timeout
	await wait.call(1.3)
	Music.foley("plume", -2.0)
	await slide.call("struck", 1.0, 0.35).finished
	Music.foley("plume", -2.0, 0.88)
	await slide.call("struck", 2.0, 0.35).finished
	note = "Terminé."
	Music.cue(440, 0.8)
	await Dialogue.linger()
	note = ""
	await slide.call("back", 1.0, 1.9).finished
	await wait.call(0.3)
	for i in PAST.size():
		Music.foley("plume", -8.0, 1.5 - 0.1 * i)
		await slide.call("past", i + 1.0, 0.2).finished
		await wait.call(0.08)
	await wait.call(0.7)
	note = "Prochain arrêt…"
	Music.foley("souffle", -14.0, 1.4)
	await slide.call("trip", 0.999, 2.2).finished
	trip = 1.0
	note = "Garenne-les-Neiges  •  208 lapins"
	Music.cue(990, 1.5)
	await Dialogue.linger()
