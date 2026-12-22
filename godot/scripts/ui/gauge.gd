class_name Gauge
extends Control
## Jauge en pixel art : contour épais, fond sombre et remplissage mat à deux tons.
## Tout est dessiné sur la grille du carnet (1 texel = 3 pixels d'interface).

const TEXEL := 3.0
## Couleurs d'un remplissage : teinte, ombre.
const GREEN := [Color("7fc77a"), Color("559c62")]
const ORANGE := [Color("eda553"), Color("bf7340")]
const RED := [Color("d9705f"), Color("a4444d")]
const TEAL := [Color("86d6c8"), Color("55a5ad")]
const GOLD := [Color("ffcb5c"), Color("d1913c")]

const EDGE := Color("371c28")
const HOLLOW := Color("33303f")

var value := 0.0:
	set(v):
		value = clampf(v, 0.0, 1.0)
		queue_redraw()
var tones: Array = GREEN:
	set(t):
		tones = t
		queue_redraw()
## Repère sur la jauge (0 à 1), ou -1 : la zone au-delà est teintée.
var mark := -1.0


func _init(wide := 396.0, high := 42.0) -> void:
	custom_minimum_size = Vector2(wide, high)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Deux tons tirés d'une seule couleur.
static func shades(c: Color) -> Array:
	return [c, c.darkened(0.25)]


## Rectangle en texels.
func _px(x: int, y: int, w: int, h: int, c: Color) -> void:
	if w > 0 and h > 0:
		draw_rect(Rect2(x * TEXEL, y * TEXEL, w * TEXEL, h * TEXEL), c)


func _draw() -> void:
	var w := int(size.x / TEXEL)
	var h := int(size.y / TEXEL)
	var rim := 1 if h < 8 else 2 if h < 12 else 3
	# Coins coupés, un texel par marche.
	for i in rim:
		_px(rim - 1 - i, i, w - 2 * (rim - 1 - i), h - 2 * i, EDGE)
	var inner := w - 2 * rim
	var tall := h - 2 * rim
	_px(rim, rim, inner, tall, HOLLOW)
	var limit := rim + roundi(inner * mark)
	if mark >= 0.0:
		_px(limit, rim, w - rim - limit, tall, Color("6b4a45"))
	var full := roundi(inner * value)
	if value > 0.0:
		full = maxi(full, 1)
	_px(rim, rim, full, tall, tones[0])
	_px(rim, rim + tall - tall / 3, full, tall / 3, tones[1])
	if mark >= 0.0:
		_px(limit - 1, rim, 2, tall, EDGE)
