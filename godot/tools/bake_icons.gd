extends SceneTree
## Dessine les icônes en pixel art de la boutique et du compteur (assets/ui/icons/), dans l'esprit
## des dessins du Fishodex : aplats en quatre tons éclairés d'en haut à gauche, contour noir d'un pixel.
## godot --headless --script res://tools/bake_icons.gd

const OUT := "res://assets/ui/icons/"
const INK := Color("16101a")
const RED: Array[Color] = [Color("7e1f2b"), Color("b8322f"), Color("e0523f"), Color("f79a72")]
const BRASS: Array[Color] = [Color("8a5a1d"), Color("c08a2c"), Color("eec04f"), Color("fff0a8")]
const CYAN: Array[Color] = [Color("1d6f83"), Color("2fa8a9"), Color("62e2cf"), Color("d2fff0")]
const LEAF: Array[Color] = [Color("1f6b3a"), Color("34964a"), Color("63c258"), Color("b9ec84")]
const HIDE: Array[Color] = [Color("5d3522"), Color("8a5230"), Color("b67843"), Color("dda968")]
const PINK: Array[Color] = [Color("a8485a"), Color("e07a80"), Color("ffab9e"), Color("ffe0cf")]
const BLUE: Array[Color] = [Color("2a5a82"), Color("3f86ad"), Color("74bfd6"), Color("c9f0f2")]

var img: Image


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_icon("ammo", 32, _ammo)
	_icon("special", 32, _special)
	_icon("luck", 32, _luck)
	_icon("bag", 32, _bag)
	_icon("shell", 32, _shell)
	_icon("round", 11, _round)
	quit()


func _icon(id: String, side: int, draw: Callable) -> void:
	img = Image.create(side, side if id != "round" else 18, false, Image.FORMAT_RGBA8)
	draw.call()
	var flat: Image = img.duplicate()
	for y in img.get_height():
		for x in img.get_width():
			if flat.get_pixel(x, y).a > 0.0:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var p := Vector2i(x, y) + d
				if Rect2i(Vector2i.ZERO, img.get_size()).has_point(p) and flat.get_pixelv(p).a > 0.0:
					img.set_pixel(x, y, INK)
	img.save_png(OUT + id + ".png")


## Remplit les pixels où shape(p) renvoie une clarté de 0 à 1 (négatif = dehors).
func _fill(ramp: Array[Color], shape: Callable) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var v: float = shape.call(Vector2(x + 0.5, y + 0.5))
			if v >= 0.0:
				img.set_pixel(x, y, ramp[clampi(int(v * 4.0), 0, 3)])


func _oval(c: Vector2, r: Vector2, ramp: Array[Color], turn := 0.0) -> void:
	_fill(ramp, func(p: Vector2) -> float:
		var q := (p - c).rotated(-turn) / r
		return -1.0 if q.length() > 1.0 else clampf(0.52 - ((p - c) / r).dot(Vector2(0.45, 0.62)) * 0.62, 0.0, 0.99))


func _line(a: Vector2, b: Vector2, tint: Color) -> void:
	for i in int(a.distance_to(b)) + 1:
		img.set_pixelv(Vector2i(a.move_toward(b, i)), tint)


## Cartouche debout : douille de laiton, corps cannelé, sertissage.
func _cartridge(c: Vector2, half: Vector2, body: Array[Color], turn := 0.0) -> void:
	_fill(body, func(p: Vector2) -> float:
		var q := (p - c).rotated(-turn)
		if absf(q.x) > half.x or absf(q.y) > half.y or (absf(q.x) > half.x - 1.0 and q.y < -half.y + 1.0):
			return -1.0
		var u := q.x / half.x
		return 0.1 if u > 0.62 else 0.8 if u < -0.25 and u > -0.62 else 0.3 if q.y < -half.y + 2.2 else 0.55)
	_fill(BRASS, func(p: Vector2) -> float:
		var q := (p - c).rotated(-turn)
		var wide := half.x + (0.9 if q.y > half.y - 1.6 else 0.0)
		if absf(q.x) > wide or q.y < half.y * 0.42 or q.y > half.y + 0.4:
			return -1.0
		var u := q.x / half.x
		return 0.1 if u > 0.6 or q.y > half.y - 0.8 else 0.9 if u < -0.2 and u > -0.65 else 0.55)


func _ammo() -> void:
	_cartridge(Vector2(9.0, 17.5), Vector2(4.0, 9.5), RED, -0.24)
	_cartridge(Vector2(23.0, 17.5), Vector2(4.0, 9.5), RED, 0.24)
	# Un double noir, plus large, détache celle de devant.
	_oval(Vector2(16.0, 27.0), Vector2(6.0, 2.0), [INK, INK, INK, INK])
	_fill([INK, INK, INK, INK], func(p: Vector2) -> float: return 0.5 if absf(p.x - 16.0) < 5.6 and p.y > 4.0 and p.y < 27.0 else -1.0)
	_cartridge(Vector2(16.0, 15.5), Vector2(4.4, 11.0), RED)


func _special() -> void:
	_cartridge(Vector2(14.0, 17.0), Vector2(5.5, 11.5), CYAN, 0.12)
	_outline()
	for r: Array in [[Vector2(24.5, 7.5), 6.0], [Vector2(5.5, 6.5), 3.5], [Vector2(26.5, 22.5), 3.5]]:
		_fill(BRASS, func(p: Vector2) -> float:
			var q: Vector2 = (p - r[0]).abs() / r[1]
			var s := sqrt(q.x) + sqrt(q.y)
			return -1.0 if s > 1.12 else 0.95 if s < 0.75 else 0.6)


## Le trait noir sépare ce qui est déjà dessiné de ce qui passera devant.
func _outline() -> void:
	var flat: Image = img.duplicate()
	for y in img.get_height():
		for x in img.get_width():
			if flat.get_pixel(x, y).a > 0.0:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var p := Vector2i(x, y) + d
				if Rect2i(Vector2i.ZERO, img.get_size()).has_point(p) and flat.get_pixelv(p).a > 0.0 and flat.get_pixelv(p) != INK:
					img.set_pixel(x, y, INK)


func _luck() -> void:
	_fill(LEAF, func(p: Vector2) -> float:
		var bend := 17.0 + (p.y - 16.0) * 0.32 + 1.6 * sin((p.y - 16.0) * 0.25)
		return 0.3 if p.y > 16.0 and p.y < 29.5 and absf(p.x - bend) < 1.3 else -1.0)
	for i in 4:
		var way := Vector2.UP.rotated(i * PI / 2.0 + PI / 4.0)
		for s: float in [-1.0, 1.0]:
			_oval(Vector2(15.5, 14.0) + way * 8.0 + way.orthogonal() * s * 2.6, Vector2(3.9, 3.9), LEAF)
		_oval(Vector2(15.5, 14.0) + way * 4.6, Vector2(3.0, 3.0), LEAF)
		_outline()
	for i in 4:
		var way := Vector2.UP.rotated(i * PI / 2.0 + PI / 4.0)
		_line(Vector2(15.5, 14.0) + way * 1.5, Vector2(15.5, 14.0) + way * 7.5, LEAF[0])


func _bag() -> void:
	# Bandoulière, queue de poisson qui dépasse, besace et rabat bouclé.
	_fill(HIDE, func(p: Vector2) -> float:
		var d := (p - Vector2(15.5, 13.0)).length() if p.y < 14.0 else 0.0
		return 0.35 if d > 9.4 and d < 11.6 else -1.0)
	_outline()
	_fill(BLUE, func(p: Vector2) -> float:
		var q := p - Vector2(17.0, 12.5)
		var stem := absf(q.x) < 2.6 and q.y > -4.0 and q.y < 3.0
		var fork := q.y <= -3.5 and q.y > -9.5 and absf(q.x) < 1.5 - (q.y + 3.5) * 0.95 and absf(q.x) > -(q.y + 6.0) * 0.8
		return -1.0 if not (stem or fork) else 0.8 if q.x < -0.5 else 0.45)
	_outline()
	_fill(HIDE, func(p: Vector2) -> float:
		var q := (p - Vector2(15.5, 20.5)) / Vector2(11.5, 8.5)
		if pow(absf(q.x), 3.5) + pow(absf(q.y), 3.5) > 1.0:
			return -1.0
		return clampf(0.42 - q.dot(Vector2(0.3, 0.35)), 0.0, 0.99))
	_outline()
	_fill(HIDE, func(p: Vector2) -> float:
		var q := (p - Vector2(15.5, 14.5)) / Vector2(11.8, 8.0)
		if absf(q.x) > 0.98 or q.y < -0.35 or q.y > 0.95 - q.x * q.x * 0.55:
			return -1.0
		return 0.1 if q.y > 0.80 - q.x * q.x * 0.55 else clampf(0.72 - q.dot(Vector2(0.28, 0.3)), 0.0, 0.99))
	_fill(BRASS, func(p: Vector2) -> float:
		var q := (p - Vector2(15.5, 21.5)).abs()
		return -1.0 if q.x > 2.6 or q.y > 3.0 else 0.05 if q.x < 1.0 and q.y < 1.4 else 0.7)


func _shell() -> void:
	_fill(PINK, func(p: Vector2) -> float:
		var q := p - Vector2(15.5, 26.0)
		var a := atan2(q.x, -q.y)
		var r := q.length()
		var edge := 19.0 + 2.0 * absf(cos(a * 5.2))
		if absf(a) > 0.80 or r > edge:
			return 0.35 if absf(q.x) < 5.5 and q.y > -3.0 and q.y < 1.2 else -1.0
		var rib := absf(cos(a * 5.2))
		return clampf((0.16 if rib < 0.22 else 0.5 + 0.3 * rib) - a * 0.16 + (r / edge - 0.6) * 0.4, 0.0, 0.99))


func _round() -> void:
	_cartridge(Vector2(5.5, 8.6), Vector2(3.4, 7.2), RED)
