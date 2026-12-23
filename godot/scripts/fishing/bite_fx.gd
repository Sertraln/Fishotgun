extends Node2D
## Le poisson mord : quelques étincelles à la couleur de sa rareté s'allument sur l'eau, et un signe
## saute au-dessus : rien pour du fretin, puis « ! », « !! », « !? » et « !!! ».
## Dessiné en pixels, mais il bouge sans à-coups.

const EDGE := Color("371c28")
const MARKS := ["", "!", "!!", "!?", "!!!"]
## Côté d'un pixel des dessins.
const DOT := 3.0
const LIFE := 1.15
const SHAPES := {
	"!": [".####.", "######", "######", "######", "######", ".####.", ".####.", ".####.", "..##..", "......", ".####.", ".####.", ".####."],
	"?": ["..#####..", ".#######.", "####.####", "###...###", "......###", "....####.", "...####..", "...###...", "...###...", ".........", "...###...", "...###...", "...###..."]}

var rank := 0
var tint := Color.WHITE
var _age := 0.0
## Étincelles : [place, instant d'allumage, durée, demi-taille].
var _sparks: Array[Array] = []


func _ready() -> void:
	for i in 5 + 3 * rank:
		# Sur l'ovale des remous, vu de biais.
		var at := Vector2.from_angle(i * 2.4 + randf()) * (18.0 + randf() * (34.0 + 9.0 * rank)) * Vector2(1.0, 0.5)
		_sparks.append([at, randf() * 0.7, randf_range(0.3, 0.45), 2 + int(randf() < 0.35 + 0.1 * rank) + int(randf() < 0.12 * rank)])


func _process(delta: float) -> void:
	_age += delta
	if _age > LIFE:
		queue_free()
	queue_redraw()


func _draw() -> void:
	for s in _sparks:
		var t: float = (_age - s[1]) / s[2]
		if t > 0.0 and t < 1.0:
			_spark(s[0] + Vector2.UP * 20.0 * t, s[3] * sin(PI * t))
	if not MARKS[rank]:
		return
	var wide := -DOT
	for c: String in MARKS[rank]:
		wide += (SHAPES[c][0].length() + 2) * DOT
	var x := -wide / 2.0
	for i in MARKS[rank].length():
		var c: String = MARKS[rank][i]
		var side: float = SHAPES[c][0].length() * DOT
		_mark(SHAPES[c], x + side / 2.0, _age - 0.07 * i, 1.0 if i % 2 else -1.0)
		x += side + 2.0 * DOT


## Étoile à quatre branches, au cœur blanc.
func _spark(at: Vector2, reach: float) -> void:
	var arm := reach * DOT
	draw_rect(Rect2(at - Vector2(arm + DOT / 2.0, DOT / 2.0), Vector2(arm * 2.0 + DOT, DOT)), tint)
	draw_rect(Rect2(at - Vector2(DOT / 2.0, arm + DOT / 2.0), Vector2(DOT, arm * 2.0 + DOT)), tint)
	draw_rect(Rect2(at - Vector2.ONE * DOT / 2.0, Vector2.ONE * DOT), Color("fffaf0"))


## Un signe : il jaillit en s'étirant, se tasse, flotte, puis se referme. Son pied reste en place.
func _mark(rows: Array, x: float, age: float, lean: float) -> void:
	if age <= 0.0:
		return
	var pop := 1.0 - exp(-9.0 * age) * cos(17.0 * age)
	var gone := smoothstep(LIFE - 0.32, LIFE - 0.12, age)
	var tall := pop * (1.0 - gone)
	var broad := (2.0 - pop) * minf(1.0, age * 14.0) * (1.0 - gone)
	var hop := 16.0 * (1.0 - exp(-7.0 * age)) + 2.5 * sin(age * 7.0 + x)
	draw_set_transform(Vector2(x, -34.0 - hop), lean * (0.07 + 0.12 * exp(-5.0 * age) * sin(age * 24.0)), Vector2(broad, tall))
	var size := Vector2(rows[0].length(), rows.size())
	var full := func(i: int, j: int) -> bool: return j >= 0 and j < size.y and i >= 0 and i < size.x and rows[j][i] == "#"
	for pass_ in 2:
		for j in int(size.y):
			for i in int(size.x):
				if not full.call(i, j):
					continue
				var at := Vector2(i - size.x / 2.0, j - size.y) * DOT
				if pass_ == 0:
					draw_rect(Rect2(at - Vector2.ONE * DOT, Vector2.ONE * DOT * 3.0), EDGE)
					continue
				# Éclairé en haut à gauche, ombré en bas à droite.
				var c := tint
				if not full.call(i + 1, j) or not full.call(i, j + 1):
					c = tint.darkened(0.28)
				elif not full.call(i - 1, j) or not full.call(i, j - 1):
					c = tint.lightened(0.55)
				draw_rect(Rect2(at, Vector2.ONE * DOT), c)
	draw_set_transform(Vector2.ZERO)
