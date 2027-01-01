extends SceneTree
## Dessine les icônes en pixel art de la boutique et du compteur (assets/ui/icons/), dans l'esprit
## des dessins du Fishodex : aplats en quatre tons éclairés d'en haut à gauche, contour noir d'un pixel.
## godot --headless --script res://tools/bake_icons.gd

const OUT := "res://assets/ui/icons/"
const INK := Color("16101a")
const BRASS: Array[Color] = [Color("8a5a1d"), Color("c08a2c"), Color("eec04f"), Color("fff0a8")]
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

const IRON: Array[Color] = [Color("241a22"), Color("41343c"), Color("65535c"), Color("9a868e")]
const FIRE: Array[Color] = [Color("c23a18"), Color("ff6a26"), Color("ffa834"), Color("fff0a0")]
const ICE: Array[Color] = [Color("6fb3d0"), Color("a5dcf0"), Color("d3f3fb"), Color("ffffff")]
const WAX: Array[Color] = [Color("a8701a"), Color("e09f2c"), Color("f8c94a"), Color("fff0a8")]
const VIOLET: Array[Color] = [Color("3b2363"), Color("5e3a9c"), Color("8a5fc8"), Color("c7a6f2")]
const VENOM: Array[Color] = [Color("3f8a2a"), Color("74cf3c"), Color("aef560"), Color("f0ffc0")]

var img: Image


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_icon("luck", 32, _luck)
	_icon("bag", 32, _bag)
	for id: String in ["miettes", "ver", "luisant", "maki", "disco", "carotte", "etoile"]:
		_icon("appat_" + id, 32, Callable(self, "_" + id))
	# Ce que laisse chaque boss, sur sa page du Fishodex (logbook.gd). Leur modèle 3D : assets/objets.
	for id: String in ["braise", "souffle", "bottes_cire", "casque", "piece", "disquette_6"]:
		_icon("objet_" + id, 32, Callable(self, "_" + id))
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


# --- Ce que laissent les boss ------------------------------------------------------

func _slab(from: Vector2, to: Vector2, ramp: Array[Color], light := 0.6) -> void:
	_fill(ramp, func(p: Vector2) -> float:
		return -1.0 if p.x < from.x or p.y < from.y or p.x > to.x or p.y > to.y else clampf(light - (p.x - from.x) / (to.x - from.x) * 0.35, 0.0, 0.99))


## La braise dans sa cage de fer.
func _braise() -> void:
	# La flamme, ses deux yeux, puis la cage.
	_fill(FIRE, func(p: Vector2) -> float:
		var y := (25.0 - p.y) / 16.0
		if y < 0.0 or y > 1.0:
			return -1.0
		var edge := 7.6 * sqrt(minf(1.0, y * 5.0)) * pow(1.0 - y, 0.75) - absf(p.x - 16.0 - 2.2 * sin(y * 4.0) * y)
		return -1.0 if edge < 0.0 else clampf(edge / 5.2, 0.1, 0.95))
	for x: int in [13, 18]:
		for y: int in [18, 19, 20]:
			img.set_pixel(x, y, INK)
	for k: float in [-1.0, -0.42, 0.42, 1.0]:
		_fill(IRON, func(p: Vector2) -> float:
			var y := (p.y - 17.0) / 11.0
			if absf(y) > 0.86:
				return -1.0
			return -1.0 if absf(p.x - 16.0 - k * 10.5 * sqrt(1.0 - y * y)) > 0.7 else 0.7 if k < 0.0 else 0.4)
	_slab(Vector2(9, 7), Vector2(23, 10), IRON, 0.6)
	_slab(Vector2(12, 5), Vector2(20, 7), IRON, 0.35)
	_slab(Vector2(8, 25), Vector2(24, 28), IRON, 0.6)
	for x: float in [8.0, 22.0]:
		_slab(Vector2(x, 28), Vector2(x + 2, 30), IRON, 0.3)
	_fill(IRON, func(p: Vector2) -> float:
		var d := (p - Vector2(16.0, 3.4)).length()
		return -1.0 if d < 1.3 or d > 2.7 else 0.7)
	_slab(Vector2(15, 24), Vector2(18, 27), GOLD, 0.7)


## Un ronflement dans un bocal.
func _souffle() -> void:
	_fill(ICE, func(p: Vector2) -> float:
		var q := (p - Vector2(16.0, 19.5)) / Vector2(10.0, 10.0)
		if pow(absf(q.x), 4.0) + pow(absf(q.y), 4.0) > 1.0:
			return -1.0
		return 0.95 if q.x < -0.55 and q.x > -0.78 and absf(q.y) < 0.6 else clampf(0.34 - q.x * 0.22, 0.0, 0.6))
	# Le souffle tourne sur lui-même.
	for k in 26:
		var a := k * 0.42
		var at := Vector2(16.0, 21.0) + Vector2(cos(a), sin(a) * 0.62) * (1.2 + k * 0.24)
		img.set_pixelv(Vector2i(at), RICE[3])
		if k > 8:
			img.set_pixelv(Vector2i(at) + Vector2i(0, 1), ICE[0])
	# Zzz : il dort encore.
	_line(Vector2(18, 12), Vector2(21, 12), SKY[0])
	_line(Vector2(21, 12), Vector2(18, 15), SKY[0])
	_line(Vector2(18, 15), Vector2(21, 15), SKY[0])
	_slab(Vector2(6, 27), Vector2(26, 30), RICE, 0.8)
	# Le bonnet de laine et sa ficelle.
	var cloth: Array[Color] = [Color("1d2f6b"), Color("2f4f9a"), Color("4a72c4"), Color("86a8ee")]
	_oval(Vector2(16, 6.5), Vector2(9.0, 5.2), cloth)
	_slab(Vector2(5, 8), Vector2(27, 11), cloth, 0.45)
	_line(Vector2(7, 8), Vector2(24, 8), Color("e9d2a0"))
	_slab(Vector2(18, 7), Vector2(22, 10), [Color("b8935a"), Color("d8b880"), Color("e9d2a0"), Color("fff0c8")], 0.7)


## Une paire de bottes, l'une devant l'autre.
func _bottes_cire() -> void:
	for at: Vector2 in [Vector2(19, 2), Vector2(8, 5)]:
		_fill(WAX, func(p: Vector2) -> float:
			var q := p - at
			var leg := q.x > 0.0 and q.x < 9.0 and q.y > 1.0 and q.y < 19.0
			var foot := ((q - Vector2(1.5, 18.5)) / Vector2(7.6, 4.8)).length() < 1.0 or q.x > 1.5 and q.x < 9.0 and q.y >= 15.0 and q.y < 23.5
			if not (leg or foot) or q.y > 24.0:
				return -1.0
			# De la cire claire : le bord s'illumine, le milieu reste ambré.
			return 0.95 if q.x < 1.6 and q.y < 13.0 or q.y < 3.0 else 0.72 if q.x > 7.4 or q.y > 21.6 else 0.42)
		# Les coulures du revers.
		for drip: Vector2 in [Vector2(1, 8), Vector2(4, 11), Vector2(7, 7)]:
			_slab(at + Vector2(drip.x, 3), at + Vector2(drip.x + 1.5, drip.y), WAX, 0.8)
			_oval(at + Vector2(drip.x + 0.8, drip.y), Vector2(1.4, 1.7), [WAX[2], WAX[2], WAX[3], WAX[3]])
		img.set_pixelv(Vector2i(at + Vector2(-2, 17)), Color.WHITE)
		img.set_pixelv(Vector2i(at + Vector2(-1, 16)), Color.WHITE)
		_outline()


## Le casque de mineur : deux trous bagués, la lampe pleine de venin.
func _casque() -> void:
	const HULL: Array[Color] = [Color("8f5c1c"), Color("c98a22"), Color("f2b632"), Color("ffe08a")]
	_fill(HULL, func(p: Vector2) -> float:
		var q := (p - Vector2(16, 21)) / Vector2(12.0, 14.0)
		return -1.0 if q.length() > 1.0 or p.y > 21.0 else 0.92 - 0.55 * (q - Vector2(-0.4, -0.7)).length())
	_slab(Vector2(2, 21), Vector2(30, 25), HULL, 0.55)
	_line(Vector2(4, 21), Vector2(27, 21), HULL[3])
	for x: float in [9.0, 23.0]:
		_oval(Vector2(x, 11.0), Vector2(3.6, 2.6), GOLD)
		_oval(Vector2(x, 11.0), Vector2(2.2, 1.3), [Color("3a2418"), Color("3a2418"), Color("3a2418"), Color("3a2418")])
	_oval(Vector2(16, 18), Vector2(4.8, 4.8), VIOLET)
	_oval(Vector2(16, 18), Vector2(3.4, 3.4), VENOM)
	img.set_pixelv(Vector2i(15, 16), Color.WHITE)


## La pièce à la carpe.
func _piece() -> void:
	_oval(Vector2(16, 16), Vector2(13.0, 13.0), GOLD)
	_oval(Vector2(16, 16), Vector2(10.2, 10.2), [GOLD[0], GOLD[0], GOLD[1], GOLD[1]])
	_oval(Vector2(14.5, 16), Vector2(5.8, 3.4), [GOLD[2], GOLD[2], GOLD[3], GOLD[3]])
	_fill([GOLD[2], GOLD[2], GOLD[3], GOLD[3]], func(p: Vector2) -> float:
		var q := p - Vector2(19.0, 16.0)
		return -1.0 if q.x < 0.0 or q.x > 4.5 or absf(q.y) > q.x * 0.95 else 0.6)
	img.set_pixel(11, 15, INK)
	_twinkle(Vector2(25, 7), 4.5, RICE)


## Le disque violet du Don.
func _disquette_6() -> void:
	_fill(VIOLET, func(p: Vector2) -> float:
		if p.x < 3.0 or p.y < 3.0 or p.x > 29.0 or p.y > 29.0:
			return -1.0
		return 0.8 if p.x < 4.5 or p.y < 4.5 else 0.05 if p.y > 27.5 else 0.4)
	_slab(Vector2(9, 3), Vector2(22, 12), RICE, 0.45)
	_slab(Vector2(17, 5), Vector2(20, 10), [VIOLET[0], VIOLET[0], VIOLET[0], VIOLET[0]])
	_line(Vector2(11, 4), Vector2(11, 11), RICE[3])
	_slab(Vector2(6, 14), Vector2(26, 27), RICE, 0.75)
	_slab(Vector2(6, 14), Vector2(26, 16), IRON, 0.1)
	# Le mot imprimé, le code-barres, et le cachet rouge.
	for x: int in [9, 10, 11, 13, 14, 16, 18, 19, 21, 22]:
		_line(Vector2(x, 18), Vector2(x, 20), IRON[0])
	for x: int in [8, 10, 11, 13, 15, 16]:
		_line(Vector2(x, 23), Vector2(x, 25), IRON[1])
	_oval(Vector2(22, 23.5), Vector2(2.8, 2.8), CORAL)