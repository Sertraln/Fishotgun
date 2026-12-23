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
const BLUE: Array[Color] = [Color("2a5a82"), Color("3f86ad"), Color("74bfd6"), Color("c9f0f2")]

const BREAD: Array[Color] = [Color("8c5426"), Color("d79a4e"), Color("f2cd86"), Color("fff0c2")]
const FLESH: Array[Color] = [Color("9a3f4d"), Color("cf6a6c"), Color("ee9a90"), Color("ffd0bd")]
const GLOW: Array[Color] = [Color("2f7a3c"), Color("66b83e"), Color("b9ee4e"), Color("fbffb0")]
const RICE: Array[Color] = [Color("a9a6b8"), Color("dcd8e0"), Color("f7f3ee"), Color("ffffff")]
const NORI: Array[Color] = [Color("12241f"), Color("1d3a30"), Color("2c5542"), Color("4a7a5c")]
const CORAL: Array[Color] = [Color("b8452f"), Color("e8693f"), Color("ff9468"), Color("ffc9a0")]
const GOLD: Array[Color] = [Color("a8651a"), Color("e09a24"), Color("ffd14a"), Color("fff6b0")]
const SKY: Array[Color] = [Color("2f6fb0"), Color("4fb0e6"), Color("9fe4ff"), Color("ffffff")]

var img: Image


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_icon("ammo", 32, _ammo)
	_icon("special", 32, _special)
	_icon("luck", 32, _luck)
	_icon("bag", 32, _bag)
	for id: String in ["miettes", "ver", "luisant", "maki", "disco", "carotte", "etoile"]:
		_icon("appat_" + id, 32, Callable(self, "_" + id))
	quit()


func _icon(id: String, side: int, draw: Callable) -> void:
	img = Image.create(side, side, false, Image.FORMAT_RGBA8)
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


# --- Appâts ------------------------------------------------------------------------

## Tranche de pain entamée et ses miettes.
func _miettes() -> void:
	_fill([BREAD[0], BREAD[0], BREAD[0], BREAD[1]], func(p: Vector2) -> float: return _slice(p, 0.0))
	_fill([BREAD[1], BREAD[2], BREAD[2], BREAD[3]], func(p: Vector2) -> float: return _slice(p, 2.0))
	for hole: Vector2 in [Vector2(11, 13), Vector2(15, 18), Vector2(9, 19), Vector2(17, 11)]:
		img.set_pixelv(Vector2i(hole), BREAD[1])
	_outline()
	for crumb: Array in [[Vector2(25, 24), 2.4], [Vector2(20, 28), 1.8], [Vector2(28, 17), 1.6]]:
		_oval(crumb[0], Vector2.ONE * crumb[1], BREAD)


func _slice(p: Vector2, inset: float) -> float:
	var q := p - Vector2(13.0, 15.0)
	var top := (q + Vector2(0, 4)).length() < 10.0 - inset and q.y < 0.0
	var body := absf(q.x) < 8.0 - inset and q.y >= -4.0 and q.y < 11.0 - inset
	# Une bouchée en moins, en bas à droite.
	if not (top or body) or (p - Vector2(23.0, 25.0)).length() < 7.0 + inset:
		return -1.0
	return clampf(0.62 - q.x * 0.03 - q.y * 0.03, 0.0, 0.99)


## Un corps annelé qui suit une courbe, de la queue à la tête.
func _wriggle(ramp: Array[Color], bend: Callable, fat: float) -> void:
	for i in 60:
		var u := i / 59.0
		var r := fat * (0.55 + 0.45 * sin(PI * minf(1.0, u * 0.8 + 0.18)))
		var tones: Array[Color] = ramp
		if i % 10 < 2 and i > 5 and i < 50:
			tones = [ramp[0], ramp[0], ramp[1], ramp[1]]
		_oval(bend.call(u), Vector2(r, r), tones)


func _ver() -> void:
	# Il rampe en S, la tête dressée : la bague claire et les anneaux en font un ver de terre.
	var spine := Curve2D.new()
	for p: Array in [[Vector2(4, 22), Vector2(3, 5)], [Vector2(12, 24), Vector2(5, -1)], [Vector2(16, 16), Vector2(1, -5)], [Vector2(23, 9), Vector2(5, 0)], [Vector2(26, 15), Vector2(-1, 3)]]:
		spine.add_point(p[0], -p[1], p[1])
	for i in 70:
		var u := i / 69.0
		var tones: Array[Color] = FLESH
		if u > 0.52 and u < 0.64:
			tones = [FLESH[2], FLESH[3], FLESH[3], Color("fff0e2")]
		elif i % 9 < 2 and u > 0.1 and u < 0.85:
			tones = [FLESH[0], FLESH[0], FLESH[1], FLESH[1]]
		_oval(spine.sample_baked(u * spine.get_baked_length()), Vector2.ONE * lerpf(1.7, 4.0, minf(1.0, u * 1.8)), tones)
	_face(Vector2(26.0, 14.0))


## Deux yeux ronds : les appâts vivants ont une tête.
func _face(at: Vector2) -> void:
	for side: float in [0.0, 4.0]:
		img.set_pixelv(Vector2i(at + Vector2(side - 2.0, 0)), INK)
		img.set_pixelv(Vector2i(at + Vector2(side - 2.0, 1)), INK)


func _luisant() -> void:
	# Une chenille en arche : trois anneaux allumés à l'arrière, deux bruns, puis la tête et ses antennes.
	_line(Vector2(26, 13), Vector2(28, 7), INK)
	_line(Vector2(23, 12), Vector2(22, 6), INK)
	for link: Array in [[Vector2(7, 22), 5.2, GLOW], [Vector2(11, 17), 5.0, GLOW], [Vector2(15.5, 14.5), 4.8, GLOW], [Vector2(19.5, 17), 4.5, HIDE], [Vector2(22, 20.5), 4.2, HIDE], [Vector2(25, 17), 5.0, HIDE]]:
		var tones: Array[Color] = link[2]
		_oval(link[0], Vector2.ONE * link[1], tones)
		_outline()
	_face(Vector2(26.0, 16.0))
	for ray: Vector2 in [Vector2(2, 12), Vector2(7, 9), Vector2(13, 5), Vector2(1, 29), Vector2(12, 27)]:
		img.set_pixelv(Vector2i(ray), GLOW[3])


func _maki() -> void:
	_fill(NORI, func(p: Vector2) -> float:
		var q := p - Vector2(16.0, 16.0)
		if absf(q.x) > 12.0 or q.y < -6.0 or q.y > 5.0 + sqrt(maxf(0.0, 1.0 - pow(q.x / 12.0, 2.0))) * 5.5:
			return -1.0
		return clampf(0.55 - q.x * 0.04, 0.0, 0.99))
	_oval(Vector2(16, 10), Vector2(12, 7), NORI)
	_oval(Vector2(16, 10), Vector2(10.2, 5.4), RICE)
	_oval(Vector2(14.5, 10), Vector2(4.8, 2.9), CORAL)
	_oval(Vector2(20, 9.5), Vector2(1.8, 1.8), LEAF)
	_line(Vector2(11, 9), Vector2(17, 11), CORAL[3])


func _disco() -> void:
	_line(Vector2(16, 1), Vector2(16, 5), RICE[0])
	_fill(BLUE, func(p: Vector2) -> float:
		var q := (p - Vector2(16.0, 17.5)) / 11.5
		if q.length() > 1.0:
			return -1.0
		# Facettes : une clarté par case, tirée au sort mais toujours la même.
		var cell := Vector2(floorf(asin(clampf(q.x / sqrt(maxf(0.05, 1.0 - q.y * q.y)), -1.0, 1.0)) * 3.2), floorf(asin(clampf(q.y, -1.0, 1.0)) * 3.6))
		var chance := fposmod(sin(cell.x * 12.99 + cell.y * 78.2) * 43758.5, 1.0)
		return clampf(0.35 - q.dot(Vector2(0.35, 0.4)) + (chance - 0.4) * 0.75, 0.0, 0.99))
	for spark: Array in [[Vector2i(11, 12), RICE[3]], [Vector2i(20, 20), Color("ff8fd0")], [Vector2i(13, 22), Color("ffe07a")], [Vector2i(21, 13), Color("b79cff")]]:
		for d: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
			img.set_pixelv(spark[0] + d, spark[1])
	_twinkle(Vector2(26, 6), 4.5, RICE)


## Petit éclat à quatre branches.
func _twinkle(at: Vector2, r: float, ramp: Array[Color]) -> void:
	_fill(ramp, func(p: Vector2) -> float:
		var q := (p - at).abs() / r
		var s := sqrt(q.x) + sqrt(q.y)
		return -1.0 if s > 1.12 else 0.95 if s < 0.75 else 0.6)


func _carotte() -> void:
	for way: Vector2 in [Vector2(3.0, -7.0), Vector2(6.5, -5.5), Vector2(7.5, -1.5)]:
		_oval(Vector2(21.5, 10.5) + way * 0.7, Vector2(1.9, 4.6), LEAF, way.angle() + PI / 2.0)
	_outline()
	_fill(GOLD, func(p: Vector2) -> float:
		# De la pointe, en bas à gauche, jusqu'aux fanes.
		var q := (p - Vector2(5.0, 28.0)).rotated(PI / 4.0)
		if q.x < 0.0 or q.x > 24.0:
			return -1.0
		var half := 6.4 * pow(q.x / 24.0, 0.75) * (1.0 if q.x < 21.0 else 0.85)
		if absf(q.y) > half:
			return -1.0
		return 0.2 if int(q.x) % 6 == 0 and q.y > 0.5 else clampf(0.55 - q.y / 9.0, 0.0, 0.99))
	_twinkle(Vector2(8, 9), 5.0, GOLD)


func _etoile() -> void:
	# Traînée, puis l'étoile à cinq branches.
	_fill([SKY[0], SKY[1], SKY[1], SKY[2]], func(p: Vector2) -> float:
		var q := (p - Vector2(19.5, 19.0)).rotated(-PI * 0.25)
		var u := -q.x / 24.0
		return -1.0 if u < 0.0 or u > 1.0 or absf(q.y) > 6.0 * (1.0 - u) else clampf(0.9 - u, 0.0, 0.99))
	_outline()
	_fill(SKY, func(p: Vector2) -> float:
		var q := p - Vector2(20.0, 20.0)
		var a := fposmod(q.angle() + PI / 2.0 + PI / 5.0, TAU / 5.0) - PI / 5.0
		var edge := lerpf(10.8, 4.6, pow(absf(a) / (PI / 5.0), 0.7))
		return -1.0 if q.length() > edge else clampf(0.72 - q.dot(Vector2(0.035, 0.045)), 0.0, 0.99))
	_face(Vector2(20.5, 19.0))
