class_name Glints
extends Node2D
## Éclats d'une mutation, à l'écran, taillés comme ceux du poisson qu'on porte (shaders/glint.gdshader) :
## des étoiles effilées sur leur grille de pixels, au cœur blanc, qui s'ouvrent, tournent et s'éteignent.
## Quelques-uns seulement : c'est la gerbe (burst) qui fait l'événement. Rien pour un poisson normal.

## Demi-largeur du plus grand éclat, en pixels de sa grille.
const REACH := 7

var mut := 0
## Demi-étendue de la zone où les éclats s'allument.
var spread := Vector2(40, 24)
var size := 9.0
var count := 3
var _clock := randf() * 10.0
var _burst := -1.0
## Dessins déjà calculés : une liste de cases par taille et par orientation.
static var _cuts := {}


static func over(parent: Node, mutation: int, at: Vector2, area: Vector2, side: float, many := 3) -> Glints:
	var g := Glints.new()
	g.mut = mutation
	g.position = at
	g.spread = area
	g.size = side
	g.count = many
	g.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(g)
	return g


## Gerbe : à sa première sortie de l'eau, ou quand on le choisit.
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
	if mut == 1:
		tint = Color("bfeaff")
	for i in count:
		# Chacun brille un court instant, puis se repose deux fois plus longtemps.
		var beat := _clock * 0.42 + float(i) / count
		var turn := floorf(beat)
		var t := (beat - turn) * 2.6
		if t < 1.0:
			var way := Vector2.from_angle(TAU * _luck(i, turn)) * (0.55 + 0.45 * _luck(i + 31, turn))
			_star(way * spread, size * (0.75 + 0.5 * _luck(i + 7, turn)), t, tint)
	if _burst < 0.0:
		return
	var out := 1.0 - pow(1.0 - _burst, 3.0)
	for i in 9:
		var way := Vector2.from_angle(TAU * i / 9.0 + 0.4 * _luck(i, 1.0))
		var far := spread.length() * (0.5 + (0.9 + 0.7 * _luck(i, 3.0)) * out)
		_star(way * far, size * (1.0 + 0.8 * _luck(i, 5.0)), clampf(_burst * 1.25 - 0.2 * _luck(i, 2.0), 0.0, 1.0), tint)
		# Une traînée de poussière derrière les plus vifs.
		if i % 2 == 0:
			for k in 3:
				_dust(way * far * (0.86 - 0.12 * k), tint, (1.0 - _burst) * (0.8 - 0.22 * k))


func _luck(i: int, turn: float) -> float:
	return fposmod(sin(i * 12.99 + turn * 78.23) * 43758.55, 1.0)


func _dust(at: Vector2, tint: Color, light: float) -> void:
	var px := _texel()
	draw_rect(Rect2((at / px).round() * px, Vector2.ONE * px), Color(tint, light))


## Côté d'un pixel : fin sur les vignettes, celui du reste de l'interface sur les grands dessins.
func _texel() -> float:
	return 3.0 if size > 13.0 else 2.0 if size > 5.0 else 1.0


## Une étoile à l'instant t de sa vie (0 à 1) : un point, une croix effilée, puis sa version en biais qui s'efface.
func _star(at: Vector2, r: float, t: float, tint: Color) -> void:
	if t <= 0.0 or t >= 1.0:
		return
	var px := _texel()
	var reach := clampi(roundi(r / px * minf(1.0, sin(PI * t) * 1.25)), 0, REACH)
	var base := (at / px).round()
	var fade := 1.0 - smoothstep(0.75, 1.0, t)
	for cell: Vector3i in _cut(reach, t > 0.72):
		var tone: Color = [Color.WHITE, tint.lightened(0.35), tint.darkened(0.12), Color(tint, 0.28)][cell.z]
		tone.a *= fade
		draw_rect(Rect2((base + Vector2(cell.x, cell.y)) * px, Vector2.ONE * px), tone)


## Cases d'une étoile (x, y, ton) : cœur blanc, corps clair, pointes plus soutenues, halo.
static func _cut(reach: int, slanted: bool) -> Array:
	var key := reach * 2 + int(slanted)
	if _cuts.has(key):
		return _cuts[key]
	var cells := []
	for y in range(-reach - 1, reach + 2):
		for x in range(-reach - 1, reach + 2):
			var p := Vector2(x, y)
			if slanted:
				p = p.rotated(PI / 4.0) * 1.25
			p = p.abs() / maxf(reach, 0.6)
			var star := sqrt(p.x) + sqrt(p.y)
			if star <= 0.62 or (x == 0 and y == 0):
				cells.append(Vector3i(x, y, 0))
			elif star <= 0.86:
				cells.append(Vector3i(x, y, 1))
			elif star <= 1.03:
				cells.append(Vector3i(x, y, 2))
			elif reach > 2 and p.length() < 0.5:
				cells.append(Vector3i(x, y, 3))
	_cuts[key] = cells
	return cells
