class_name Crosshair
extends Node2D
## Viseur en pixel art : quatre arcs, quatre repères et un point au centre.
## Il s'ouvre au tir puis se resserre, et sa couleur suit l'état du combat :
## crème, doré quand les dégâts sont doublés, turquoise avec une munition spéciale.

const TEXEL := 3.0
const EDGE := Color("38253a")
const CALM := Color("fff4d8")
const CRIT := Color("ffcb5c")
const CHARGED := Color("7df0dc")
const SHOT := Color("ff7a5c")
const SPREAD := 5.0

var tint := CALM:
	set(c):
		if c != tint:
			tint = c
			queue_redraw()
## Resserré sur la cible quand la précision est haute (0 à 1).
var focus := 0.0
var _kick := 0.0
var _radius := 0


func fire(charged: bool) -> void:
	_kick = 1.6 if charged else 1.0


func _process(delta: float) -> void:
	var before := _kick > 0.55
	_kick = move_toward(_kick, 0.0, delta * 4.5)
	var r := roundi(10.0 - focus * 2.0 + _kick * SPREAD)
	if r != _radius or before != (_kick > 0.55):
		_radius = r
		queue_redraw()


func _draw() -> void:
	var cells := {}
	var r := _radius
	# Arcs : les diagonales de l'anneau, épaisses de deux texels.
	for y in range(-r - 1, r + 2):
		for x in range(-r - 1, r + 2):
			var d := Vector2(x, y).length()
			if d > r - 1.3 and d <= r + 0.5 and mini(absi(x), absi(y)) >= roundi(r * 0.36):
				cells[Vector2i(x, y)] = true
	# Repères : quatre pointes tournées vers le centre.
	for i in 5:
		for way: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var at := way * (r - 3 + i)
			cells[at] = true
			if i >= 3:
				var side := Vector2i(way.y, way.x)
				cells[at + side] = true
				cells[at - side] = true
	cells[Vector2i.ZERO] = true
	for at: Vector2i in cells:
		draw_rect(Rect2((Vector2(at) - Vector2.ONE * 1.5) * TEXEL, Vector2.ONE * 3 * TEXEL), EDGE)
	var color := SHOT if _kick > 0.55 else tint
	for at: Vector2i in cells:
		draw_rect(Rect2((Vector2(at) - Vector2.ONE * 0.5) * TEXEL, Vector2.ONE * TEXEL), color if at.y <= 0 else color.darkened(0.14))
