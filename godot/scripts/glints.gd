class_name Glints
extends Node2D
## Éclats d'une mutation, à l'écran : croix blanches (shiny), étoiles à quatre branches dorées
## (golden), étoiles et anneaux mauves (celestial). Rien pour un poisson normal.

var mut := 0
## Demi-étendue de la zone où les éclats s'allument.
var spread := Vector2(40, 24)
var size := 9.0
var count := 6
var _clock := randf() * 10.0
var _burst := -1.0


static func over(parent: Node, mutation: int, at: Vector2, area: Vector2, side: float, many := 6) -> Glints:
	var g := Glints.new()
	g.mut = mutation
	g.position = at
	g.spread = area
	g.size = side
	g.count = many
	g.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(g)
	return g


## Gerbe au moment où l'on choisit le poisson.
func burst() -> void:
	_burst = 0.0


func _process(delta: float) -> void:
	_clock += delta
	if _burst >= 0.0:
		_burst = _burst + delta if _burst < 1.0 else -1.0
	queue_redraw()


func _draw() -> void:
	if mut == 0:
		return
	var tint: Color = FishDB.MUTATIONS[mut].color
	for i in count:
		var beat := _clock * 0.85 + float(i) / count
		var turn := floorf(beat)
		var t := beat - turn
		# Une nouvelle place à chaque éclat.
		var spot := Vector2(_luck(i, turn), _luck(i + 31, turn)) * 2.0 - Vector2.ONE
		_star(spot * spread, size * sin(PI * t) * (0.7 + 0.6 * _luck(i + 7, turn)), tint)
	if mut == 3:
		for i in 2:
			draw_set_transform(Vector2.ZERO, _clock * (0.7 if i else -0.5) + i, Vector2(1.0, 0.42))
			draw_arc(Vector2.ZERO, spread.length() * 0.95, 0.0, 4.4, 40, Color(tint, 0.75), maxf(1.5, size * 0.16), false)
		draw_set_transform(Vector2.ZERO)
	if _burst < 0.0:
		return
	var out := 1.0 - pow(1.0 - _burst, 3.0)
	draw_arc(Vector2.ZERO, spread.length() * (0.5 + 2.2 * out), 0.0, TAU, 56, Color(tint, 1.0 - _burst), 10.0 * (1.0 - _burst))
	for i in 18:
		var way := Vector2.from_angle(TAU * i / 18.0 + 0.3)
		_star(way * spread.length() * (0.6 + 2.6 * out * (0.7 + 0.5 * _luck(i, 3.0))), size * 1.9 * (1.0 - _burst), tint)


func _luck(i: int, turn: float) -> float:
	return fposmod(sin(i * 12.99 + turn * 78.23) * 43758.55, 1.0)


func _star(at: Vector2, r: float, tint: Color) -> void:
	if r < 1.0:
		return
	var waist := r * (0.13 if mut == 1 else 0.30)
	for ring: Array in [[r + 2.0, waist + 2.0, Color(0.05, 0.04, 0.05, 0.55)], [r, waist, tint], [r * 0.5, waist * 0.6, Color.WHITE]]:
		var edge := PackedVector2Array()
		for k in 8:
			edge.append(at + Vector2.UP.rotated(k * PI / 4.0) * (ring[0] if k % 2 == 0 else ring[1]))
		draw_colored_polygon(edge, ring[2])
