class_name FishLife
extends Control
## La vie du poisson, en haut de l'écran : une auge en rondins, comme la minicarte, remplie d'une eau
## à la couleur de sa rareté. Son nom pend dessous sur une planchette, le cœur du joueur est au bout.

## 1 pixel du dessin = 2 pixels d'interface, comme la minicarte.
const TEXEL := 2.0
const LOGS := Vector2(262, 37)
## L'auge, à l'intérieur des rondins.
const TROUGH := Rect2(12, 10, 238, 17)
const HEART := preload("res://assets/ui/icones/vie.png")

var value := 1.0
## Ce qui vient d'être perdu reste clair un instant, puis fond.
var trail := 1.0
var tint := Color.WHITE
## Une autre barre, devant la première : la croûte des poissons du volcan (0 : aucune).
var over := 0.0
var over_trail := 0.0
const STONE := Color("cf3038")
var _name: Label
var _sign: TextureRect
## Un boss mérite une plus grande planchette.
var _px := 15
var _heart: TextureRect
var _hit := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	size = Vector2(LOGS.x * TEXEL, 118)
	var water := Control.new()
	water.mouse_filter = MOUSE_FILTER_IGNORE
	water.draw.connect(_pour.bind(water))
	add_child(water)
	var sign := TextureRect.new()
	sign.texture = preload("res://assets/ui/minimap/etiquette_rondins.png")
	add_child(sign)
	_sign = sign
	sign.scale = Vector2.ONE * TEXEL
	sign.position = Vector2((size.x - 87 * TEXEL) / 2.0, 66)
	var logs := NinePatchRect.new()
	logs.texture = preload("res://assets/ui/minimap/cadre_rondins.png")
	logs.draw_center = false
	for side in 4:
		logs.set_patch_margin(side, 16)
	logs.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE
	logs.scale = Vector2.ONE * TEXEL
	add_child(logs)
	logs.size = LOGS
	_name = Ink.label(self, "", 15, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.stroke(_name, 5)
	Ink.place(_name, sign.position.x, 84, 87 * TEXEL, 22)
	_heart = TextureRect.new()
	_heart.texture = HEART
	add_child(_heart)
	_heart.scale = Vector2.ONE * TEXEL
	_heart.position = Vector2(size.x + 2, 5)
	_heart.pivot_offset = Vector2(16, 16)


func enlarge() -> void:
	_px = 25
	_sign.scale = Vector2.ONE * 3.4
	_sign.position.x = (size.x - 87 * 3.4) / 2.0
	Ink.place(_name, _sign.position.x, 66 + 9 * 3.4 - 2, 87 * 3.4, 36)
	Ink.stroke(_name, 8)


## title : "???" tant qu'on ne l'a pas vu bondir ; alive : reste-t-il un cœur au joueur ?
func show_state(title: String, left: float, color: Color, alive: bool, shell := 0.0) -> void:
	if left < value or shell < over:
		_hit = 1.0
	value = left
	over = shell
	tint = color
	if _name.text != title:
		_name.text = title
		# Les noms à rallonge doivent tenir sur la planchette.
		_name.add_theme_font_size_override("font_size", _px if title.length() < 17 else _px - 3)
	_heart.modulate = Color.WHITE if alive else Color(0.3, 0.24, 0.34)


## Le cœur saute quand on le perd ou qu'on le retrouve.
func beat() -> void:
	_heart.create_tween().tween_property(_heart, "scale", Vector2.ONE * TEXEL, 0.35).from(Vector2.ONE * TEXEL * 1.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	trail = maxf(value, trail - delta * 0.35)
	over_trail = maxf(over, over_trail - delta * 1.4)
	_hit = move_toward(_hit, 0.0, delta * 4.0)
	var jolt := roundf(sin(_hit * 22.0) * _hit * 3.0) * TEXEL if Game.motion else 0.0
	get_child(0).position.x = jolt
	get_child(2).position.x = jolt
	get_child(0).queue_redraw()


func _pour(on: Control) -> void:
	var px := func(x: float, y: float, w: float, h: float, c: Color):
		if w > 0.0 and h > 0.0:
			on.draw_rect(Rect2((TROUGH.position + Vector2(x, y)) * TEXEL, Vector2(w, h) * TEXEL), c)
	var wide := TROUGH.size.x
	var high := TROUGH.size.y
	px.call(-4, -2, wide + 8, high + 4, Color("33303f"))
	px.call(-4, -2, wide + 8, 3, Color("241f2e"))
	var full := ceilf(wide * value)
	px.call(0, 0, roundf(wide * trail), high, Ink.PAPER)
	px.call(0, 0, full, high, tint)
	px.call(0, high - 6, full, 6, tint.darkened(0.25))
	px.call(0, 1, full, 1, tint.lightened(0.45))
	# L'eau clapote au bout, une image sur six par seconde.
	var beat := int(Time.get_ticks_msec() / 160.0) if Game.motion else 0
	if value > 0.0 and value < 1.0:
		for y in int(high):
			px.call(full, y, [0, 1, 2, 2, 1, 0][(y + beat) % 6], 1, tint.lightened(0.45))
	for i in 4:
		var x := fposmod(i * 61.0 + beat * 1.0, wide)
		if x + 6 < full:
			px.call(x, 5 + i % 3 * 2, 6, 1, tint.lightened(0.3))
	# La croûte, en rouge, pleine tant qu'elle tient : des plaques cernées, puis la vraie vie derrière.
	var crust := ceilf(wide * over)
	px.call(0, 0, roundf(wide * over_trail), high, Ink.PAPER)
	px.call(0, 0, crust, high, STONE)
	px.call(0, high - 6, crust, 6, STONE.darkened(0.3))
	px.call(0, 1, crust, 1, STONE.lightened(0.45))
	var plate := 0.0
	for i in 12:
		plate += [17.0, 24.0, 14.0, 21.0][i % 4]
		if plate + 3.0 < crust:
			for y in int(high):
				px.call(plate + [0, 1, 1, 2, 3, 2, 1, 0, 0, 1, 2, 2, 1, 1, 0, 1, 2][y] * (1 if i % 2 else -1), y, 1, 1, STONE.darkened(0.55))
	if crust > 0.0 and crust < wide:
		# Son bord est cassé net.
		for y in int(high):
			px.call(crust, y, [2, 1, 3, 2, 0, 1][y % 6], 1, STONE.darkened(0.3))
	# Un cran tous les dixièmes.
	for i in range(1, 10):
		px.call(roundf(wide * i / 10.0), 0, 1, 5 if i != 5 else high, Color(0.2, 0.12, 0.18, 0.55))
