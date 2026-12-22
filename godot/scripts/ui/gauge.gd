class_name Gauge
extends Control
## Jauge en pixel art : cadre en bois usé, fond sombre et remplissage à trois tons.
## Tout est dessiné sur la grille du carnet (1 texel = 3 pixels d'interface).

const TEXEL := 3.0
## Couleurs d'un remplissage : reflet, teinte, ombre.
const GREEN := [Color("c9ec9c"), Color("7fc77a"), Color("559c62")]
const ORANGE := [Color("ffe0a0"), Color("eda553"), Color("bf7340")]
const RED := [Color("f5ae94"), Color("d9705f"), Color("a4444d")]
const TEAL := [Color("c4f0e2"), Color("86d6c8"), Color("55a5ad")]
const GOLD := [Color("fff0b0"), Color("ffcb5c"), Color("d1913c")]

const EDGE := Color("47282f")
const WOOD := [Color("d3a06a"), Color("b27a4a"), Color("85523a")]
const HOLLOW := Color("33303f")
const HOLLOW_DARK := Color("262330")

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


## Trois tons tirés d'une seule couleur.
static func shades(c: Color) -> Array:
	return [c.lightened(0.45), c, c.darkened(0.25)]


## Rectangle en texels.
func _px(x: int, y: int, w: int, h: int, c: Color) -> void:
	if w > 0 and h > 0:
		draw_rect(Rect2(x * TEXEL, y * TEXEL, w * TEXEL, h * TEXEL), c)


func _draw() -> void:
	var w := int(size.x / TEXEL)
	var h := int(size.y / TEXEL)
	var thin := h < 10
	# Contour aux coins coupés, puis bois éclairé en haut et sombre en bas.
	_px(1, 0, w - 2, h, EDGE)
	_px(0, 1, w, h - 2, EDGE)
	var rim := 1 if thin else 3
	if not thin:
		_px(1, 1, w - 2, h - 2, WOOD[1])
		_px(1, 1, w - 2, 1, WOOD[0])
		_px(1, h - 2, w - 2, 1, WOOD[2])
		# Veines et éclats du bois.
		for i in range(6, w - 8, 17):
			_px(i, 1, 4, 1, WOOD[1])
			_px(i + 7, 2, 5, 1, WOOD[2])
			_px(i + 3, h - 3, 6, 1, WOOD[2])
			_px(i + 10, h - 2, 3, 1, WOOD[1])
		_px(2, 2, w - 4, h - 4, EDGE)
	var inner := w - 2 * rim
	var tall := h - 2 * rim
	_px(rim, rim, inner, tall, HOLLOW)
	_px(rim, rim, inner, 1, HOLLOW_DARK)
	var limit := rim + roundi(inner * mark)
	if mark >= 0.0:
		_px(limit, rim, w - rim - limit, tall, Color("5e4a3c"))
		_px(limit, rim, w - rim - limit, 1, Color("47382f"))
	var full := roundi(inner * value)
	if value > 0.0:
		full = maxi(full, 1)
	_px(rim, rim, full, tall, tones[1])
	if not thin:
		_px(rim, rim, full, 1, tones[0])
		_px(rim, rim + tall - 2, full, 2, tones[2])
		# Petits reflets, comme sur l'écaille.
		for i in range(4, full - 5, 23):
			_px(rim + i, rim + 2, 5, 1, tones[0])
			_px(rim + i + 7, rim + 2, 1, 1, tones[0])
		if full > 2 and full < inner:
			_px(rim + full - 1, rim, 1, tall, tones[0])
	if mark >= 0.0:
		# Encoche dans le bois, au seuil.
		_px(limit - 1, 0, 3, rim, EDGE)
		_px(limit - 1, h - rim, 3, rim, EDGE)
		_px(limit, 1, 1, h - 2, Color("fff4d8"))
