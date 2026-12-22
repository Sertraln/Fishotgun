extends Node2D
## Éclaboussure d'un tir, en pixel art comme l'eau du combat : une gerbe centrale,
## une couronne de jets, les petits impacts des plombs, puis des gouttes qui
## retombent en faisant leur propre rond, et un peu d'écume qui se défait.

const TEXEL := 3.0
const LIFE := 1.25
const FLAT := 0.58
const DEEP := Color("1c6d96")
const AQUA := Color("46b4d2")
const LIGHT := Color("a3e6ee")
const FOAM := Color("f6fff4")
const GRAVITY := 620.0

## Munition spéciale : gerbe plus haute, avec des éclats dorés.
var charged := false
## Le tir a touché le poisson : quelques éclats corail au centre.
var hit := false

var age := 0.0
var _power := 1.0
var _jets: Array[Dictionary] = []
var _drops: Array[Dictionary] = []
var _pellets: Array[Dictionary] = []
var _flakes: Array[Dictionary] = []


func _ready() -> void:
	_power = 1.45 if charged else 1.0
	var count := 13 if charged else 10
	for i in count:
		var a := TAU * i / count + randf_range(-0.2, 0.2)
		_jets.append({"dir": Vector2(cos(a), sin(a) * FLAT), "high": randf_range(30, 62) * _power, "wide": randi_range(2, 4), "late": randf_range(0, 0.05)})
	# Les jets du fond d'abord, ceux de devant par-dessus.
	_jets.sort_custom(func(a, b): return a.dir.y < b.dir.y)
	for i in (34 if charged else 22):
		var a := randf() * TAU
		var push := randf_range(40, 190) * _power
		var up := randf_range(150, 340) * sqrt(_power)
		_drops.append({"push": Vector2(cos(a), sin(a) * FLAT) * push, "up": up, "side": randi_range(1, 3), "gold": charged and i % 4 == 0})
	for i in (9 if charged else 6):
		var a := randf() * TAU
		_pellets.append({"at": Vector2(cos(a), sin(a) * 0.75) * randf_range(26, 58) * _power, "late": randf_range(0, 0.07)})
	for i in 16:
		var a := TAU * i / 16 + randf_range(-0.15, 0.15)
		_flakes.append({"dir": Vector2(cos(a), sin(a) * FLAT), "far": randf_range(0.82, 1.12), "w": randi_range(3, 7), "h": randi_range(1, 2), "life": randf_range(0.65, 1.0)})


func _process(delta: float) -> void:
	age += delta
	if age >= LIFE:
		queue_free()
	else:
		queue_redraw()


## Bloc calé sur la grille de pixels ; w et h en texels, « at » est le milieu du bas.
func _block(at: Vector2, w: int, h: int, c: Color) -> void:
	if w > 0 and h > 0:
		var corner := (at / TEXEL).round() - Vector2(w / 2, h)
		draw_rect(Rect2(corner * TEXEL, Vector2(w, h) * TEXEL), c)


## Rond dans l'eau, en petits morceaux.
func _ripple(at: Vector2, radius: float, p: float, c: Color) -> void:
	var pieces := maxi(6, int(radius / 5.0))
	for i in pieces:
		if i % 3 == 2 and p > 0.35:
			continue
		var a := TAU * i / pieces
		var w := maxi(1, roundi(radius * 0.09 * (1.0 - p) + 1.0))
		_block(at + Vector2(cos(a), sin(a) * FLAT) * radius, w, 1, c)


func _draw() -> void:
	var spread := 1.0 - pow(1.0 - minf(age / 0.55, 1.0), 2.2)
	# Écume : une bordure d'éclats qui s'écarte puis rapetisse.
	for f in _flakes:
		var p: float = age / f.life
		if p >= 1.0:
			continue
		var at: Vector2 = f.dir * (14.0 + 92.0 * _power * f.far * spread)
		var k := 1.0 - p * p
		_block(at + Vector2(0, TEXEL), roundi(f.w * k) + 1, roundi(f.h * k) + 1, Color(DEEP, 0.55))
		_block(at, roundi(f.w * k), maxi(1, roundi(f.h * k)), FOAM if p < 0.6 else LIGHT)
	var second := (age - 0.16) / 0.6
	if second > 0.0 and second < 1.0:
		_ripple(Vector2.ZERO, 12.0 + 62.0 * _power * second, second, LIGHT)
	for q in _pellets:
		var p: float = (age - q.late) / 0.34
		if p > 0.0 and p < 1.0:
			_ripple(q.at, 4.0 + 13.0 * p, p, LIGHT)
	if not Game.motion:
		return
	for q in _pellets:
		var p: float = (age - q.late) / 0.24
		if p > 0.0 and p < 1.0:
			var tall := roundi(sin(p * PI) * 7.0)
			_block(q.at, 3, tall / 2, AQUA)
			_block(q.at, 1, tall, FOAM)
	_crown(false)
	_plume()
	_crown(true)
	_rain()
	if hit and age < 0.3:
		var p := age / 0.3
		for i in 8:
			var dir := Vector2.from_angle(TAU * i / 8 + 0.3)
			_block(dir * (16.0 + 58.0 * p), 3 if p < 0.5 else 2, 3 if p < 0.5 else 2, Color("ffcb5c") if i % 2 else Color("ff8b6b"))


## Couronne de jets, inclinés vers l'extérieur : moitié du fond, puis moitié de devant.
func _crown(front: bool) -> void:
	for j in _jets:
		if (j.dir.y > 0.0) != front:
			continue
		var p: float = (age - j.late) / 0.46
		if p <= 0.0 or p >= 1.0:
			continue
		var rows := roundi(sin(pow(p, 0.7) * PI) * j.high / TEXEL)
		var base: Vector2 = j.dir * (16.0 + 62.0 * _power * spread_at(p))
		for y in rows:
			var k := float(y) / rows
			var w := maxi(1, roundi((j.wide + 2) * (1.0 - k)))
			var at := base + Vector2(j.dir.x * k * k * 26.0, -y * TEXEL)
			_block(at, w, 1, FOAM if k > 0.72 else LIGHT if k > 0.42 else AQUA)
			if w > 2:
				_block(at + Vector2(w / 2 * TEXEL, 0), 1, 1, DEEP if k < 0.42 else AQUA)
		if rows > 4:
			_block(base + Vector2(j.dir.x * 30.0, -rows * TEXEL - 3), 2, 2, FOAM)


func spread_at(p: float) -> float:
	return 1.0 - pow(1.0 - p, 2.0)


## Gerbe du milieu, celle qui monte le plus haut.
func _plume() -> void:
	var p := age / 0.52
	if p >= 1.0:
		return
	var rows := roundi(sin(pow(p, 0.6) * PI) * 40.0 * _power)
	var body := 9.0 * _power * (1.0 - p * 0.55)
	for y in rows:
		var k := float(y) / rows
		var w := maxi(1, roundi(body * (1.0 - k * 0.8) + sin(y * 1.7 + age * 26.0)))
		var sway := sin(y * 0.35 + age * 9.0) * k * 5.0
		var at := Vector2(sway, -y * TEXEL)
		_block(at, w, 1, FOAM if k > 0.66 else LIGHT if k > 0.3 else AQUA)
		if w > 3:
			_block(at + Vector2(w / 2 * TEXEL - TEXEL, 0), 2, 1, AQUA if k > 0.3 else DEEP)
			_block(at - Vector2(w / 4 * TEXEL, 0), 1, 1, FOAM)
	if rows > 5:
		_block(Vector2(sin(rows * 0.35 + age * 9.0) * 5.0, -rows * TEXEL + 6), 5, 3, FOAM)


## Gouttes : elles volent, retombent sur l'eau et font leur petit rond.
func _rain() -> void:
	for d in _drops:
		var flight: float = 2.0 * d.up / GRAVITY
		if age < flight:
			var high: float = d.up * age - GRAVITY * 0.5 * age * age
			var at: Vector2 = d.push * age - Vector2(0, high)
			var side: int = d.side
			var body := Color("ffcb5c") if d.gold else AQUA
			_block(at + Vector2(0, TEXEL), side + 1, side + 1, Color(DEEP, 0.8))
			_block(at, side, side, body)
			_block(at - Vector2(0, (side - 1) * TEXEL), maxi(1, side - 1), 1, FOAM)
		else:
			var p: float = (age - flight) / 0.28
			if p < 1.0:
				_ripple(d.push * flight, 3.0 + 11.0 * p, p, FOAM if p < 0.4 else LIGHT)
