extends "res://tools/legendes.gd"
## Les poissons du volcan et de la banquise, et les trois boss (192 x 192), avec les outils de legendes.gd.
## À relancer puis réimporter : godot --headless --script res://tools/poissons.gd [-- un_poisson un_autre]

const ICE := Color("bfe6f5")
const SNOW := Color("f6fbff")
const FROST := Color("7fb8d8")
const LAVA := Color("ff7a2e")
const FLAME := Color("ffc23c")
const EMBER := Color("d8402a")
const ROCK := Color("4a3844")


func _initialize() -> void:
	var asked := OS.get_cmdline_user_args()
	var pick := func(names: Array) -> Array: return names.filter(func(one): return asked.is_empty() or one in asked)
	_draw_all(pick.call(["morue_doudoune", "hareng_glacon", "truite_flocon", "crabe_moufle", "poisson_manchot", "meduse_aurore",
		"guppy_braise", "raie_plancha", "murene_merguez", "hippocampe_soufre", "poisson_phenix", "calamar_fusee"]))
	SIDE = 192
	_draw_all(pick.call(["grand_surgele", "croque_magma", "carpe_doree"]))
	quit()


# --- Le volume ------------------------------------------------------------------------------
# Une pièce est peinte avec une gamme, du plus sombre au plus clair, selon la lumière qui tombe d'en haut à
# gauche ; _shift() éclaircit ou assombrit ensuite d'un cran, sans jamais sortir de la gamme.

const LIGHT := Vector3(-0.36, -0.72, 0.6)
var _ramps: Array[Array] = []
var _ramp_at := PackedInt32Array()
var _tone := PackedInt32Array()


static func _tints(all: String) -> Array:
	return Array(all.split(" ")).map(func(one): return Color(one))


## Une forme bombée sur « bulge » pixels, cernée là où elle passe devant une autre.
func _part(inside: Callable, ramp: Array, bulge := 12.0, ink := DARK, rim := 1.6) -> void:
	if _ramp_at.size() != SIDE * SIDE or image.is_invisible():
		_ramps.clear()
		_ramp_at.resize(SIDE * SIDE)
		_ramp_at.fill(-1)
		_tone.resize(SIDE * SIDE)
	_ramps.append(ramp)
	mask.resize(SIDE * SIDE)
	mask.fill(0)
	var deep := PackedFloat32Array()
	deep.resize(SIDE * SIDE)
	for y in SIDE:
		for x in SIDE:
			if inside.call(Vector2(x + 0.5, y + 0.5)):
				mask[y * SIDE + x] = 1
				deep[y * SIDE + x] = 999.0
	# La distance au bord, en deux passages.
	for back in [false, true]:
		for n in range(SIDE * SIDE - 1, -1, -1) if back else range(SIDE * SIDE):
			if not mask[n]:
				continue
			var x: int = n % SIDE
			var y: int = n / SIDE
			var way := 1 if back else -1
			for o: Array in [[way, 0, 1.0], [0, way, 1.0], [way, way, 1.414], [-way, way, 1.414]]:
				var q := Vector2i(x + o[0], y + o[1])
				deep[n] = minf(deep[n], (deep[q.y * SIDE + q.x] if q.clamp(Vector2i.ZERO, Vector2i.ONE * (SIDE - 1)) == q else 0.0) + o[2])
	for n in SIDE * SIDE:
		if mask[n]:
			deep[n] = bulge * sqrt(1.0 - pow(1.0 - minf(deep[n] / bulge, 1.0), 2.0))
	for turn in 3:
		var last := deep.duplicate()
		for y in range(1, SIDE - 1):
			for x in range(1, SIDE - 1):
				var n := y * SIDE + x
				if mask[n]:
					deep[n] = (last[n] * 2.0 + last[n - 1] + last[n + 1] + last[n - SIDE] + last[n + SIDE]) / 6.0
	# Le cerne, seulement sur ce qui est déjà peint : le tour du dessin vient à la fin.
	if rim > 0.0:
		var near := ceili(rim)
		for y in SIDE:
			for x in SIDE:
				if mask[y * SIDE + x] or image.get_pixel(x, y).a == 0.0:
					continue
				for dy in range(-near, near + 1):
					for dx in range(-near, near + 1):
						var q := Vector2i(x + dx, y + dy)
						if dx * dx + dy * dy <= rim * rim and q.clamp(Vector2i.ZERO, Vector2i.ONE * (SIDE - 1)) == q and mask[q.y * SIDE + q.x]:
							image.set_pixel(x, y, ink)
	var light := LIGHT.normalized()
	for y in SIDE:
		for x in SIDE:
			var n := y * SIDE + x
			if not mask[n]:
				continue
			var slope := Vector2(deep[n + 1] - deep[n - 1] if x % SIDE in range(1, SIDE - 1) else 0.0, deep[n + SIDE] - deep[n - SIDE] if y in range(1, SIDE - 1) else 0.0) / 2.0
			var lit := Vector3(-slope.x, -slope.y, 1.0).normalized().dot(light)
			_ramp_at[n] = _ramps.size() - 1
			_tone[n] = 0 if lit < 0.02 else 1 if lit < 0.36 else 2 if lit < 0.83 else 3 if lit < 0.965 else 4
			image.set_pixel(x, y, ramp[_tone[n]])


func _shift(inside: Callable, by: int) -> void:
	for y in SIDE:
		for x in SIDE:
			var n := y * SIDE + x
			if _ramp_at[n] < 0 or not mask[n] or not inside.call(Vector2(x + 0.5, y + 0.5)):
				continue
			var ramp: Array = _ramps[_ramp_at[n]]
			if image.get_pixel(x, y).is_equal_approx(ramp[_tone[n]]):
				_tone[n] = clampi(_tone[n] + by, 0, 4)
				image.set_pixel(x, y, ramp[_tone[n]])


## Les mêmes formes que solid(), line() et oval(), à passer à _part() et _shift().
func _blob(flat: Array) -> Callable:
	var edge := _curve(flat)
	return func(p): return Geometry2D.is_point_in_polygon(p, edge)

func _cut(flat: Array) -> Callable:
	var edge := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		edge.append(Vector2(flat[i], flat[i + 1]))
	return func(p): return Geometry2D.is_point_in_polygon(p, edge)

func _stroke(flat: Array, from: float, to: float) -> Callable:
	var way := _curve(flat, false)
	return func(p: Vector2):
		for i in way.size() - 1:
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, way[i], way[i + 1])) < lerpf(from, to, float(i) / way.size()) / 2.0:
				return true
		return false

func _disc(x: float, y: float, a: float, b: float, turn := 0.0) -> Callable:
	return func(p): return ((p - Vector2(x, y)).rotated(-turn) / Vector2(a, b)).length() < 1.0


## Un œil brillant, avec sa paupière.
func _gaze(x: float, y: float, big := 1.0, iris := DARK) -> void:
	oval(x, y, 6.6 * big, 7.0 * big, DARK, false)
	oval(x, y, 5.2 * big, 5.6 * big, Color("fff8ea"), false)
	oval(x + 0.9 * big, y + 0.2, 4.0 * big, 4.7 * big, DARK, false)
	if iris != DARK:
		oval(x + 1.1 * big, y + 1.8 * big, 2.8 * big, 2.6 * big, iris, false)
		oval(x + 0.9 * big, y - 0.4, 2.1 * big, 2.5 * big, DARK, false)
	oval(x + 0.1 * big, y - 1.8 * big, 1.7 * big, 1.7 * big, Color.WHITE, false)


## Une branche de flocon et ses barbes.
func _fern(x: float, y: float, way: float, far: float, wide: float, tint: Color, barbs := 2) -> void:
	var along := Vector2.from_angle(way)
	bolt([x, y, x + along.x * far, y + along.y * far], wide, tint)
	for k in barbs:
		var at := Vector2(x, y) + along * far * lerpf(0.42, 0.78, float(k) / maxf(barbs - 1, 1))
		for side: float in [-1.0, 1.0]:
			var tip := at + Vector2.from_angle(way + side * 0.95) * far * lerpf(0.32, 0.2, float(k) / maxf(barbs - 1, 1))
			bolt([at.x, at.y, tip.x, tip.y], wide, tint)


func _flake(x: float, y: float, big: float, tint: Color, wide := 1.7, barbs := 0) -> void:
	for k in 6:
		_fern(x, y, PI / 6.0 + PI * k / 3.0, big, wide, tint, barbs)


# --- La banquise ----------------------------------------------------------------------------

func morue_doudoune() -> void:
	var skin := _tints("5a4c34 86754a b3a26e d3c692 efe6c2")
	var fin := _tints("4e4230 6f603f 94834f b5a56b d0c48c")
	var puff := _tints("8e2433 bd3337 e2523f f77d55 ffb183")
	var fur := _tints("a98a68 d3b78e f3e2c0 fff6e2 ffffff")
	# La queue et les nageoires sortent du manteau.
	_part(_blob([34, 70, 24, 60, 12, 46, 5, 44, 9, 58, 10, 68, 7, 80, 3, 92, 11, 91, 24, 80, 34, 76]), fin, 7)
	for one: Array in [[30, 69, 10, 50], [30, 70, 14, 60], [30, 72, 14, 70], [30, 74, 12, 80], [30, 75, 9, 87]]:
		_shift(_stroke(one, 2.0, 1.2), -1)
	_part(_blob([44, 50, 44, 36, 50, 30, 60, 40, 64, 50]), fin, 6)
	_part(_blob([64, 46, 66, 28, 73, 20, 82, 33, 86, 46]), fin, 6)
	_part(_blob([46, 86, 44, 100, 50, 107, 60, 98, 62, 88]), fin, 6)
	_part(_blob([22, 73, 32, 65, 46, 58, 46, 88, 32, 81]), skin, 12)
	# Le bord côtelé, qui serre la queue.
	_part(_blob([31, 62, 36, 56, 41, 58, 43, 73, 41, 86, 36, 88, 31, 83, 33, 73]), _tints("5c1a30 7c2434 9c2e38 bd3f40 d8584c"), 6)
	for k in 6:
		_shift(_stroke([31, 61 + 4.6 * k, 42, 59 + 5.4 * k], 1.3, 1.3), -1)
	# Le col, côté pile, puis la tête qui en sort.
	_part(_blob([86, 40, 95, 35, 104, 40, 108, 56, 108, 78, 103, 93, 94, 98, 86, 94]), _tints("8a6c50 a98a68 c9ab82 dcc49c efe0c0"), 5)
	_part(_blob([82, 48, 94, 45, 106, 50, 117, 59, 123, 68, 122, 75, 114, 81, 106, 88, 94, 92, 82, 90]), skin, 15)
	on([84, 84, 100, 82, 114, 76, 124, 73, 122, 84, 104, 98, 84, 98], Color("efe6c2"))
	on([86, 91, 100, 88, 112, 81, 110, 90, 96, 98, 84, 98], Color("d3c692"))
	for one: Array in [[101, 53, 1.8], [107, 57, 1.3], [98, 59, 1.4], [110, 63, 1.1], [102, 48, 1.2]]:
		_shift(_disc(one[0], one[1], one[2], one[2]), -1)
	line([106, 78, 113, 78, 121, 74], 2.2, 2, DARK)
	line([99, 72, 96, 79, 99, 86], 1.6, 1.4, Color("86754a"))
	_part(_stroke([112, 82, 114, 90, 110, 97], 4.4, 2.4), fin, 3)
	oval(103, 75, 4, 2.2, Color("e79a7a"))
	_gaze(108, 65)
	# La doudoune : cinq boudins gonflés, cousus autour du poisson.
	var seams := [[39, 16], [50, 23], [61.5, 27], [73, 28.5], [84, 27], [97, 22]]
	for i in 5:
		var ring := []
		for k in 7:
			var a := -PI / 2.0 + PI * k / 6.0
			ring.append_array([seams[i][0] - 5 + 8 * cos(a), 72 - i * 0.7 + seams[i][1] * sin(a)])
		var fat: float = maxf(seams[i][1], seams[i + 1][1]) + 4.6
		var mid: float = (seams[i][0] + seams[i + 1][0]) / 2.0 - 5
		ring.append_array([mid, 72 - i * 0.7 + fat])
		for k in 7:
			var a := PI / 2.0 - PI * k / 6.0
			ring.append_array([seams[i + 1][0] - 5 + 8 * cos(a), 71.3 - i * 0.7 + seams[i + 1][1] * sin(a)])
		ring.append_array([mid, 72 - i * 0.7 - fat])
		_part(_blob(ring), puff, 8, Color("5c1a30"), 1.5)
		# Le tissu plisse près des coutures, et brille là où il est tendu.
		for one: Array in [[-0.62, 5], [-0.1, 6], [0.38, 5]]:
			var fold := Vector2(seams[i][0] - 5 + 8 * sqrt(1.0 - one[0] * one[0]), 71.5 - i * 0.7 + seams[i][1] * one[0])
			_shift(_stroke([fold.x, fold.y, fold.x + one[1], fold.y + 1.6], 2.0, 0.8), -1)
		_shift(_stroke([mid + 4.5, 72 - fat + 8, mid + 7.4, 72 - fat + 14], 2.6, 1.8), 1)
	# La manche, et la nageoire au bout.
	_part(_blob([54, 94, 46, 102, 40, 114, 48, 118, 60, 111, 66, 100]), fin, 6)
	for one: Array in [[57, 101, 45, 113], [61, 103, 51, 115]]:
		_shift(_stroke(one, 1.8, 1.0), -1)
	_part(_blob([52, 91, 60, 87, 69, 92, 70, 99, 63, 103, 54, 100]), puff, 7, Color("5c1a30"), 1.5)
	_part(_blob([57, 81, 66, 77, 76, 83, 77, 91, 69, 96, 58, 90]), puff, 7, Color("5c1a30"), 1.5)
	_shift(_stroke([64, 80, 71, 84], 2.4, 1.6), 1)
	_part(_stroke([51, 97, 63, 105], 6, 6), _tints("5c1a30 7c2434 9c2e38 bd3f40 d8584c"), 4, Color("5c1a30"), 1.2)
	# Le col en fausse fourrure, touffe par touffe.
	_part(_stroke([86, 42, 93, 54, 95, 69, 93, 84, 86, 96], 11, 11), fur, 7, Color("5c1a30"), 1.5)
	for k in 9:
		var a := -PI / 2.0 + PI * k / 8.0
		var at := Vector2(86 + 9 * cos(a), 69 + 28 * sin(a))
		_part(_blob([at.x - 6, at.y - 3, at.x, at.y - 6, at.x + 6, at.y - 3, at.x + 5, at.y + 3, at.x + 2, at.y + 6.6, at.x - 3, at.y + 4.6, at.x - 6.4, at.y + 3]), fur, 6, Color("a98a68"), 1.0)


func hareng_glacon() -> void:
	# D'abord le hareng seul, cerné de bleu ; le glaçon se coule autour ensuite.
	var skin := _tints("2f5684 4577a8 6d9fc8 a4c8e0 dcedf4")
	var ink := Color("27456f")
	_part(_blob([40, 68, 30, 58, 20, 52, 23, 66, 19, 82, 30, 78, 40, 72]), skin, 6, ink)
	_part(_blob([60, 56, 66, 45, 74, 48, 80, 58]), skin, 5, ink)
	_part(_blob([62, 84, 66, 94, 74, 90, 74, 82]), skin, 5, ink)
	_part(_blob([34, 69, 48, 59, 66, 53, 84, 54, 98, 62, 104, 71, 98, 80, 82, 87, 62, 87, 46, 80]), skin, 13, ink)
	on([34, 76, 60, 78, 84, 78, 106, 73, 100, 94, 40, 94], Color("dcedf4"))
	on([48, 84, 66, 85, 84, 84, 100, 78, 96, 94, 48, 94], Color("a4c8e0"))
	for row in 3:
		for k in 5:
			line([49 + 7 * k + 3 * row, 60 + 5 * row, 52 + 7 * k + 3 * row, 62.5 + 5 * row, 49 + 7 * k + 3 * row, 65 + 5 * row], 1.3, 1.3, Color("4577a8"))
	line([79, 56, 76, 70, 79, 85], 1.8, 1.8, Color("4577a8"))
	_part(_blob([72, 74, 64, 76, 58, 84, 68, 84, 76, 80]), skin, 4, ink)
	oval(90, 67, 7.4, 7.8, ink, false)
	oval(90, 67, 6.0, 6.4, Color("fff8ea"), false)
	oval(91, 67.4, 3.2, 3.8, Color("1b2440"), false)
	oval(89.6, 65.4, 1.5, 1.6, Color.WHITE, false)
	oval(93.5, 79, 2.2, 2.7, ink, false)
	oval(84, 77, 3.4, 2, Color("e7a3bd"), false)
	var fish := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	fish.blit_rect(image, Rect2i(4, 0, SIDE - 4, SIDE), Vector2i(0, 4))
	image.copy_from(fish)
	var bare := image.duplicate() as Image
	for y in range(1, SIDE - 1):
		for x in range(1, SIDE - 1):
			if bare.get_pixel(x, y).a == 0.0 and [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].any(func(o): return bare.get_pixelv(Vector2i(x, y) + o).a > 0.0):
				fish.set_pixel(x, y, ink)
	image.fill(Color.TRANSPARENT)
	# Le bloc : une face, un dessus, un côté, et des coins usés.
	var face := _cut([12, 44, 16, 39, 91, 39, 95, 43, 95, 106, 90, 112, 17, 112, 12, 107])
	var roof := _cut([14, 40, 31, 20, 36, 17, 111, 17, 116, 20, 96, 41, 92, 39, 16, 39])
	var side := _cut([94, 42, 116, 20, 119, 25, 119, 86, 114, 92, 95, 111, 95, 43])
	for y in SIDE:
		for x in SIDE:
			var p := Vector2(x + 0.5, y + 0.5)
			var tint: Color
			var seen := Color.TRANSPARENT
			if roof.call(p):
				seen = fish.get_pixel(clampi(x - 3, 0, SIDE - 1), mini(y + 13, SIDE - 1))
				tint = Color("e6f7fc") if p.y > 22 else Color("f8fdff")
				tint = seen.lerp(tint, 0.72) if seen.a > 0.0 else tint
			elif side.call(p):
				# La glace casse l'image : de ce côté, il paraît plus bas.
				seen = fish.get_pixel(x - 2, maxi(y - 4, 0))
				tint = Color("6db2d6") if p.y + p.x * 0.9 < 175 else Color("5a9cc6")
				tint = seen.lerp(tint, 0.42) if seen.a > 0.0 else tint
			elif face.call(p):
				seen = fish.get_pixel(x, y)
				var rind := minf(minf(p.x - 12, 95 - p.x), minf(p.y - 39, 112 - p.y))
				tint = Color("cdeefa") if rind < 5 else Color("aadff3") if rind < 11 else Color("8fd0ec")
				tint = seen.lerp(Color("a6dcf2"), 0.2) if seen.a > 0.0 else tint
			else:
				continue
			image.set_pixel(x, y, tint)
	mask.fill(1)
	# Les arêtes du fond, vues à travers ; elles s'arrêtent derrière le poisson.
	for one: Array in [[34, 40, 34, 91, 0], [34, 91, 94, 91, 0], [34, 91, 15, 110, 0]]:
		var a := Vector2(one[0], one[1])
		var b := Vector2(one[2], one[3])
		for k in 120:
			var q := Vector2i(a.lerp(b, k / 119.0))
			if fish.get_pixelv(q).a == 0.0 and k % 8 < 6:
				image.set_pixelv(q, Color("d6f2fb"))
	# Devant lui : les reflets de la face, posés par-dessus ses écailles.
	for band: Array in [[_cut([46, 39, 60, 39, 21, 112, 13, 112, 13, 100]), 0.34], [_cut([65, 39, 70, 39, 31, 112, 26, 112]), 0.34], [_cut([108, 28, 112, 24, 103, 103, 99, 107]), 0.3]]:
		for y in SIDE:
			for x in SIDE:
				var p := Vector2(x + 0.5, y + 0.5)
				if (face.call(p) or side.call(p)) and band[0].call(p):
					image.set_pixel(x, y, image.get_pixel(x, y).lerp(Color.WHITE, band[1]))
	# Une fêlure qui passe devant sa queue, et des bulles prises dans la glace.
	bolt([95, 101, 85, 97, 80, 102, 70, 98, 64, 103], 1.5, Color.WHITE)
	bolt([85, 97, 83, 92], 1.2, Color.WHITE)
	bolt([80, 102, 78, 108], 1.2, Color.WHITE)
	for one: Array in [[48, 50, 3.0], [55, 46, 1.8], [44, 96, 2.6], [52, 101, 1.7], [82, 47, 2.4], [108, 60, 2.2], [104, 50, 1.4]]:
		oval(one[0], one[1], one[2], one[2], Color("f8fdff"))
		if one[2] > 2.0:
			oval(one[0] + 0.3, one[1] + 0.3, one[2] - 1.2, one[2] - 1.2, Color("9ad6ee"))
	# Les arêtes de devant accrochent la lumière ; du givre mange les coins.
	bolt([15, 41, 93, 41], 2.2, Color.WHITE)
	bolt([95, 42, 95, 110], 2.2, Color("eafaff"))
	bolt([95, 41, 117, 21], 2.0, Color.WHITE)
	bolt([14, 43, 14, 72], 2.2, Color.WHITE)
	for one: Array in [[13, 111, -0.9, 13], [13, 111, -0.35, 11], [13, 111, -1.35, 10], [94, 43, 2.5, 11], [94, 43, 2.0, 9], [94, 43, 2.95, 9]]:
		_fern(one[0], one[1], one[2], one[3], 1.4, Color.WHITE, 2)
	# Un peu de neige oubliée sur le dessus.
	_part(_blob([30, 26, 38, 17, 50, 13, 62, 15, 74, 12, 84, 18, 82, 24, 72, 26, 64, 31, 54, 27, 44, 30, 36, 29]), _tints("a9cfe4 c8e4f0 e9f6fb ffffff ffffff"), 6, Color("8cc4e2"), 1.2)


func truite_flocon() -> void:
	var skin := _tints("3d4a98 5f77c8 8fa9ea bcd0fa ecf4ff")
	var glass := _tints("5a86d0 86b4ea b4d8f8 d4ecfd f2fbff")
	var ink := Color("35408a")
	# La queue : une moitié de flocon, tendue de glace fine.
	_part(_cut([32, 67, 27, 52, 21, 42, 17, 34, 15, 45, 7, 43, 12, 54, 3, 57, 9, 64, 1, 70, 10, 74, 4, 84, 13, 83, 9, 94, 18, 90, 18, 102, 25, 91, 30, 80, 34, 73]), glass, 6)
	for one: Array in [[-1.95, 29], [-2.5, 28], [-3.05, 28], [2.68, 28], [2.05, 31]]:
		_fern(31, 69, one[0], one[1], 1.7, Color.WHITE, 3)
	# Le dos porte un éventail du même givre.
	_part(_cut([48, 56, 46, 40, 41, 29, 52, 33, 54, 20, 62, 30, 70, 20, 73, 33, 84, 30, 80, 41, 92, 45, 88, 54]), glass, 6)
	for one: Array in [[56, 52, -2.05, 24], [62, 50, -1.75, 27], [69, 50, -1.3, 28], [76, 50, -0.95, 22], [82, 51, -0.5, 13]]:
		_fern(one[0], one[1], one[2], one[3], 1.6, Color.WHITE, 2)
	_part(_cut([48, 82, 40, 92, 36, 103, 46, 98, 52, 105, 56, 95, 62, 88]), glass, 5)
	_fern(54, 86, 2.25, 17, 1.5, Color.WHITE, 2)
	_fern(56, 87, 1.8, 16, 1.5, Color.WHITE, 1)
	# Le corps, bien fuselé.
	_part(_blob([26, 70, 40, 60, 58, 52, 80, 48, 100, 51, 115, 60, 124, 70, 117, 78, 102, 86, 80, 91, 58, 88, 40, 79]), skin, 17)
	on([30, 76, 58, 79, 90, 79, 126, 72, 116, 92, 80, 98, 40, 92], Color("ecf4ff"))
	on([46, 84, 66, 86, 88, 86, 112, 79, 104, 96, 60, 98], Color("c9d8f8"))
	# Écailles en croissants sur le dos, puis la bande rose des truites.
	for row in 3:
		for k in 7:
			var at := Vector2(44 + 8.0 * k + 4.0 * (row % 2), 54 + 6.0 * row)
			_shift(func(p: Vector2): return absf(p.distance_to(at) - 3.8) < 0.62 and p.x > at.x + 0.6, -1)
	line([33, 72, 60, 71, 92, 69, 100, 68], 2.4, 5.6, Color("e58fc0"))
	line([44, 70.5, 66, 69.8, 94, 67.6], 1.4, 2.2, Color("ffc3de"))
	for one: Array in [[50, 58, 1.5], [58, 54, 1.3], [84, 53, 1.4], [92, 54, 1.2], [44, 63, 1.2]]:
		oval(one[0], one[1], one[2], one[2], ink)
	# Son flocon à elle, unique au monde.
	_flake(70, 66, 12.5, Color("4f63b8"), 3.8, 2)
	_flake(70, 66, 12, Color.WHITE, 1.6, 2)
	_flake(50, 67, 5.6, Color.WHITE, 1.1)
	_flake(89, 61, 4.6, Color.WHITE, 1.1)
	# La tête.
	line([99, 53, 95, 66, 98, 82], 2.0, 1.8, ink)
	_shift(_stroke([102, 56, 99, 67, 101, 79], 3, 2.4), 1)
	line([110, 79, 117, 78, 123, 73], 2.2, 2, DARK)
	oval(105, 76, 4, 2.3, Color("ff9fc6"))
	_gaze(109, 65, 1.0, Color("5b4fc0"))
	_part(_cut([78, 80, 90, 81, 86, 92, 80, 91, 77, 101, 71, 94, 63, 98, 67, 88]), glass, 5, ink)
	_fern(85, 83, 2.35, 20, 1.5, Color.WHITE, 2)


func crabe_moufle() -> void:
	var shell := _tints("28507e 3f7cad 6cb0d6 a3d8ee e2f7fc")
	var limb := _tints("234569 35699a 5799c4 86c2e0 c4e8f4")
	var wool := _tints("8c1f38 b72c3e dc4a48 f07060 ff9d84")
	var cuff := _tints("a9b4cc cdd6e6 f0f4fa ffffff ffffff")
	# Les pattes, de derrière à devant, en trois articles.
	for k: float in [-1.0, 1.0]:
		for one: Array in [[24, 76, 40, 66, 49, 76, 53, 88], [24, 82, 42, 79, 49, 91, 49, 103], [20, 88, 36, 91, 40, 104, 36, 116]]:
			_part(_stroke([64 + k * one[4], one[5], 64 + k * (one[4] + one[6]) / 2.0 + k, (one[5] + one[7]) / 2.0, 64 + k * one[6], one[7]], 7, 1.6), limb, 4)
			_part(_stroke([64 + k * one[2], one[3], 64 + k * one[4], one[5]], 8, 7), limb, 4)
			_part(_stroke([64 + k * one[0], one[1], 64 + k * one[2], one[3]], 9, 8.4), limb, 5)
		# Le bras, plié, prêt à saluer.
		_part(_stroke([64 + k * 24, 70, 64 + k * 34, 64], 11, 11), limb, 6)
		_part(_stroke([64 + k * 37, 62, 64 + k * 42, 52, 64 + k * 41, 44], 11.5, 10), limb, 6)
	# Le cordon qui relie les moufles, pour ne pas les perdre.
	line([29, 46, 40, 55, 54, 56, 64, 54, 74, 56, 88, 55, 99, 46], 3.4, 3.4, DARK, false)
	line([29, 46, 40, 55, 54, 56, 64, 54, 74, 56, 88, 55, 99, 46], 1.7, 1.7, Color("f0f4fa"))
	# Les yeux, au bout de leurs tiges.
	for x: float in [53, 75]:
		_part(_stroke([x + (64 - x) * 0.15, 66, x, 52], 7, 6), limb, 4)
	# La carapace, avec ses bosses et son bord dentelé.
	_part(_cut([31, 79, 28, 72, 34, 71, 35, 65, 41, 66, 44, 60, 50, 62, 55, 58, 60, 60, 64, 58, 68, 60, 73, 58, 78, 62, 84, 60, 87, 66, 93, 65, 94, 71, 100, 72, 97, 79, 93, 89, 84, 98, 74, 103, 64, 104, 54, 103, 44, 98, 35, 89]), shell, 17)
	_shift(_stroke([46, 73, 52, 80, 50, 88], 1.8, 1.2), -1)
	_shift(_stroke([82, 73, 76, 80, 78, 88], 1.8, 1.2), -1)
	_shift(_stroke([56, 70, 64, 73, 72, 70], 1.6, 1.6), -1)
	for one: Array in [[42, 72, 2], [48, 68, 1.5], [86, 72, 2], [80, 68, 1.5], [40, 80, 1.6], [88, 80, 1.6], [60, 66, 1.4], [68, 66, 1.4]]:
		_shift(_disc(one[0], one[1], one[2], one[2]), 1)
	# Le ventre et la bouche.
	on([34, 90, 50, 91, 64, 93, 78, 91, 94, 90, 84, 104, 64, 108, 44, 104], Color("e2f7fc"))
	on([44, 98, 64, 101, 84, 98, 76, 106, 64, 108, 52, 106], Color("b9dced"))
	line([57, 84, 60, 87, 64, 88, 68, 87, 71, 84], 2.4, 2.4, DARK)
	on([60, 88, 68, 88, 66, 92, 62, 92], Color("e8607a"))
	oval(48, 86, 4.4, 2.6, Color("f79cb6"))
	oval(80, 86, 4.4, 2.6, Color("f79cb6"))
	_gaze(53, 49, 1.12)
	_gaze(75, 49, 1.12)
	# Les moufles : le pouce, la main, le revers.
	for k: float in [-1.0, 1.0]:
		var x := 64 + k * 43
		_part(_blob([x - k * 8, 36, x - k * 15, 34, x - k * 22, 27, x - k * 23, 20, x - k * 18, 17, x - k * 12, 22, x - k * 7, 26]), wool, 7)
		_knit(x)
		_part(_blob([x - k * 13, 38, x - k * 15, 24, x - k * 12, 11, x - k * 3, 5, x + k * 8, 7, x + k * 15, 17, x + k * 16, 30, x + k * 13, 39]), wool, 13)
		_knit(x)
		# Le jacquard : un flocon, et deux rangs de points.
		_flake(x + k * 0.5, 19, 8.4, Color.WHITE, 1.15, 1)
		for d in range(-14, 16, 4):
			on([x + d, 31, x + d + 2, 31, x + d + 2, 33, x + d, 33], Color.WHITE)
		_part(_blob([x - 15, 36, x, 34.5, x + 15, 36, x + 16.5, 41, x + 15, 47, x, 48.5, x - 15, 47, x - 16.5, 41]), cuff, 6)
		for d in range(-12, 14, 4):
			_shift(_stroke([x + d, 35, x + d, 48], 1.4, 1.4), -1)


## Des mailles en V sur la dernière pièce.
func _knit(x: float) -> void:
	_shift(func(p: Vector2):
		var across := absf(fposmod(p.x - x, 5.0) - 2.5)
		return fposmod(p.y + across, 4.0) < 1.0, -1)


func poisson_manchot() -> void:
	var coat := _tints("171c32 28314f 3e4c74 6377a4 9cb2d6")
	var down := _tints("8fa9ca bdd2e6 e9f3fa ffffff ffffff")
	var beak := _tints("a84a1c d56a22 f7923a ffb763 ffdca0")
	var snow := _tints("9cc4de c2e0ef e8f6fb ffffff ffffff")
	# La neige soulevée derrière lui.
	for one: Array in [[12, 104, 8, 6], [5, 96, 3.4, 3], [22, 107, 9, 6]]:
		_part(_disc(one[0], one[1], one[2], one[3]), snow, 5, Color("7fb0d0"), 1.2)
	# Les pattes, qui traînent en l'air.
	for one: Array in [[22, 78, 14, 74, 8, 66, 3, 66, 3, 72, 0.5, 76, 4, 79, 5, 84, 12, 84, 22, 86], [28, 86, 18, 86, 11, 80, 7, 82, 8, 87, 5, 91, 10, 93, 13, 97, 19, 95, 28, 94]]:
		_part(_blob(one), beak, 5)
	_part(_cut([26, 76, 12, 72, 17, 80, 13, 84, 28, 88]), coat, 5)
	# Le corps : une goutte, lancée sur le ventre.
	_part(_blob([20, 84, 30, 71, 48, 62, 66, 58, 78, 50, 84, 38, 94, 30, 106, 31, 114, 40, 114, 53, 109, 63, 110, 77, 107, 91, 96, 101, 76, 105, 50, 104, 30, 98]), coat, 19)
	# Le ventre blanc remonte jusqu'aux joues.
	var white := _blob([24, 94, 44, 96, 66, 92, 84, 82, 93, 69, 94, 58, 88, 50, 93, 42, 103, 40, 110, 47, 118, 46, 118, 100, 96, 112, 30, 112])
	var body := mask.duplicate()
	_part(func(p: Vector2): return body[int(p.y) * SIDE + int(p.x)] and white.call(p), down, 15, coat[1], 0.0)
	_shift(_blob([28, 99, 60, 100, 92, 94, 106, 80, 114, 84, 100, 112, 28, 112]), -1)
	for one: Array in [[70, 97], [80, 93], [90, 87], [60, 99]]:
		_shift(_stroke([one[0], one[1], one[0] + 2, one[1] + 2.4, one[0] + 5, one[1] + 1], 1.3, 1.3), -1)
	# La tache dorée du cou.
	on([90, 60, 94, 54, 99, 60, 98, 70, 92, 76, 90, 68], Color("ffd35e"))
	on([92, 66, 97, 63, 97, 70, 92, 76], Color("f7923a"))
	# Des plumes lustrées sur le dos.
	for one: Array in [[38, 72, 50, 66, 62, 63], [46, 76, 58, 70, 70, 66], [88, 38, 94, 34, 102, 34]]:
		_shift(_stroke(one, 2.6, 1.4), 1)
	# Le bec, ouvert de joie.
	_part(_blob([108, 53, 113, 55, 118, 58, 113, 61, 107, 59]), beak, 4)
	_part(_blob([107, 44, 113, 43, 122, 49, 123, 53, 115, 53, 107, 54]), beak, 5)
	line([109, 53, 115, 53.4, 121, 52.4], 1.6, 1.4, Color("6e2a18"))
	oval(101, 57, 4, 2.6, Color("ff9fb0"))
	_gaze(99.5, 47, 0.95)
	# L'aile de devant, plaquée en arrière par la vitesse.
	_part(_blob([84, 68, 78, 60, 64, 54, 48, 46, 34, 36, 29, 37, 34, 50, 46, 64, 60, 76, 74, 82, 83, 78]), coat, 9)
	_shift(_stroke([76, 66, 58, 58, 42, 47], 4, 1.6), 1)
	_shift(_stroke([74, 77, 58, 70, 45, 59], 2.4, 1.2), -1)
	# La vague de neige sous le ventre.
	_part(_blob([24, 106, 34, 100, 46, 104, 58, 101, 70, 105, 84, 101, 96, 100, 106, 92, 117, 90, 124, 97, 119, 101, 113, 99, 114, 106, 104, 112, 80, 114, 50, 114, 30, 113]), snow, 7, Color("7fb0d0"), 1.4)
	for one: Array in [[121, 82, 2.6], [115, 77, 1.7], [4, 87, 1.8]]:
		_part(_disc(one[0], one[1], one[2], one[2]), snow, 3, Color("7fb0d0"), 0.8)


func meduse_aurore() -> void:
	var night := _tints("141a4a 232b78 3a3fa6 6a5fd0 a99cf4")
	# Les couleurs d'une aurore, du bas du rideau vers le haut du ciel.
	var sky := _tints("e4ffd8 9dffb8 4df0a0 2bcfae 35a4d4 5c78e8 8f5ce4 c653d2 f07cc8")
	# Les filaments, tout au fond.
	for one: Array in [[26, 52, 13, 72, 19, 90, 8, 106], [102, 52, 115, 72, 109, 90, 120, 106], [40, 54, 34, 84, 42, 104, 36, 123], [88, 54, 94, 84, 86, 104, 92, 123]]:
		line(one, 3.4, 1.6, Color("5c78e8"), false)
		var way := _curve(one, false)
		for k in range(3, way.size(), 4):
			oval(way[k].x, way[k].y, 2.1, 2.1, Color("9dffb8"), false)
	# Ses bras sont des rubans d'aurore : un ourlet vif d'un côté, des rayons qui s'éteignent de l'autre.
	for one: Array in [[[46, 52, 58, 72, 44, 94, 53, 119], 13.0, -1], [[82, 52, 70, 72, 84, 94, 75, 119], 13.0, 1],
			[[33, 52, 22, 70, 35, 90, 21, 113], 14.0, -1], [[95, 52, 106, 70, 93, 90, 107, 113], 14.0, 1], [[60, 54, 53, 76, 69, 97, 59, 119], 16.0, -1]]:
		_ribbon(one[0], one[1], one[2], sky)
	# L'ombrelle : un morceau de nuit.
	_part(_blob([19, 52, 18, 38, 26, 22, 42, 10, 64, 6, 86, 10, 102, 22, 110, 38, 109, 52, 101, 59, 92, 54, 83, 61, 74, 56, 64, 62, 54, 56, 45, 61, 36, 54, 27, 59]), night, 22)
	_shift(_blob([30, 52, 34, 34, 48, 22, 64, 19, 80, 22, 94, 34, 98, 52, 80, 58, 48, 58]), -1)
	# Dedans, l'aurore ondule : chaque rideau a un ourlet vif et s'éteint vers le haut, rayon par rayon.
	for veil: Array in [[36.0, 5.0, 0.0, 15.0, 3], [48.0, 4.0, 2.2, 14.0, 1]]:
		for y in SIDE:
			for x in range(22, 107):
				if not mask[y * SIDE + x]:
					continue
				var hem: float = veil[0] + veil[1] * sin(x * 0.115 + veil[2]) + 2.0 * sin(x * 0.27 + veil[2])
				var ray: float = veil[3] * (0.62 + 0.38 * sin(floorf(x / 2.0) * 2.4 + veil[2]))
				var up := (hem - y) / ray
				var edge := minf(x - 22, 106 - x) / 9.0
				if up < 0.0 or up > minf(1.0, edge):
					continue
				image.set_pixel(x, y, sky[mini(int(up * 7.0) + (0 if veil[4] == 1 else 1), 8)])
	# Les étoiles, et la lumière sur le verre.
	for one: Array in [[46, 18, 1], [60, 13, 1], [77, 17, 2], [92, 27, 1], [34, 29, 1], [66, 22, 1], [86, 20, 0]]:
		star(one[0], one[1], one[2], Color("fffbe0"))
	line([27, 36, 32, 25, 41, 17], 3.4, 2.4, Color("dcd6ff"))
	line([45, 14.5, 49, 13], 2.4, 2, Color("dcd6ff"))
	# Le bord, brodé de petites lumières.
	line([20, 50, 27, 56, 36, 51, 45, 58, 54, 53, 64, 59, 74, 53, 83, 58, 92, 51, 101, 56, 108, 50], 2.6, 2.6, Color("4df0a0"))
	for one: Array in [[27, 56], [45, 58], [64, 59], [83, 58], [101, 56]]:
		oval(one[0], one[1], 2.2, 2.2, Color("e4ffd8"))


## Un ruban de lumière le long de ce trait, étalé à gauche (1) ou à droite (-1), qui s'affine en tombant.
func _ribbon(flat: Array, wide: float, side: int, sky: Array) -> void:
	var way := _curve(flat, false)
	var fades := {}
	for y in SIDE:
		for x in SIDE:
			var p := Vector2(x + 0.5, y + 0.5)
			var best := 99.0
			var along := 0.0
			var over := 0.0
			for i in way.size() - 1:
				var q := Geometry2D.get_closest_point_to_segment(p, way[i], way[i + 1])
				if p.distance_to(q) < best:
					best = p.distance_to(q)
					along = i + way[i].distance_to(q) / way[i].distance_to(way[i + 1])
					over = (way[i + 1] - way[i]).normalized().cross(p - q) * side
			var t := along / (way.size() - 1)
			var full := wide * (1.0 - 0.72 * t * t)
			# Chaque rayon a sa longueur : le bord éteint est frangé.
			var ray := full * (0.8 + 0.2 * sin(floorf(along * 1.5) * 2.4))
			if best < 1.2 or over > 0.0 and best < ray:
				fades[Vector2i(x, y)] = 0.0 if over <= 0.0 else best / full + 0.05 * sin(floorf(along * 1.5) * 3.7)
	for at: Vector2i in fades:
		if at.clamp(Vector2i.ONE, Vector2i.ONE * (SIDE - 2)) != at:
			continue
		for o: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not fades.has(at + o) and image.get_pixelv(at + o).a > 0.0:
				image.set_pixelv(at + o, Color("1b2262"))
	for at: Vector2i in fades:
		image.set_pixelv(at, sky[int(clampf(fades[at] * 9.0, 0.0, 8.0))])


# --- Le volcan ------------------------------------------------------------------------------

func guppy_braise() -> void:
	# La queue brûle depuis toujours : il nage vite, au cas où.
	solid([66, 62, 50, 40, 30, 30, 34, 42, 14, 34, 20, 50, 4, 54, 18, 64, 4, 78, 22, 80, 16, 98, 36, 90, 34, 104, 52, 90, 68, 76], EMBER)
	on([64, 64, 48, 48, 38, 40, 40, 50, 24, 44, 30, 56, 14, 58, 26, 66, 14, 76, 30, 76, 26, 88, 42, 80, 42, 92, 54, 82, 66, 74], LAVA)
	on([62, 66, 48, 56, 44, 52, 46, 60, 34, 58, 38, 66, 32, 74, 44, 72, 44, 80, 54, 75, 64, 72], FLAME)
	solid([70, 54, 74, 34, 84, 40, 90, 32, 96, 52], EMBER)
	on([75, 54, 78, 42, 84, 48, 89, 41, 91, 54], FLAME)
	solid([56, 68, 68, 54, 86, 48, 106, 54, 117, 67, 108, 80, 88, 87, 68, 82], ROCK)
	on([56, 78, 84, 80, 118, 70, 112, 92, 60, 92], Color("7a5a64"))
	bolt([66, 66, 74, 62, 78, 68, 86, 62], 2.4, LAVA)
	bolt([72, 76, 80, 73, 86, 77], 2.2, FLAME)
	solid([78, 80, 90, 80, 88, 92, 78, 96], EMBER)
	on([80, 82, 87, 82, 85, 89], FLAME)
	eye(101, 65)
	line([106, 76, 111, 76, 115, 72], 2.4, 2.2, DARK, false)
	oval(94, 74, 3.6, 2.2, Color("e8745a"))


func raie_plancha() -> void:
	var flesh := Color("e8a86a")
	var toast := Color("c47a40")
	var burn := Color("6a3426")
	line([40, 66, 24, 68, 14, 58, 4, 62], 7, 3, toast, false)
	# Ses deux ailes, saisies aller-retour.
	solid([112, 64, 100, 48, 88, 26, 74, 8, 64, 16, 54, 34, 42, 50, 34, 64, 42, 78, 54, 94, 64, 112, 74, 120, 88, 102, 100, 80], toast)
	on([108, 64, 98, 52, 86, 32, 74, 16, 68, 24, 60, 40, 48, 54, 42, 64, 48, 74, 60, 88, 68, 104, 74, 112, 86, 96, 98, 76], flesh)
	for k in 5:
		bolt([46 + 11 * k, 116, 66 + 11 * k, 10], 4.2, burn)
	on([112, 64, 100, 54, 76, 54, 52, 60, 46, 64, 52, 68, 76, 74, 100, 74], flesh)
	on([106, 64, 96, 58, 76, 58, 60, 63, 76, 63, 96, 63], Color("ffd29a"))
	# Une rondelle de citron et un brin de persil : elle se présente bien.
	oval(62, 64, 9, 9, Color("ffe15a"))
	oval(62, 64, 6.4, 6.4, Color("fff6b8"))
	for k in 3:
		var way := Vector2.from_angle(PI * k / 3.0) * 6.4
		bolt([62 - way.x, 64 - way.y, 62 + way.x, 64 + way.y], 1.2, Color("ffe15a"))
	for one: Array in [[74, 57], [79, 60], [76, 63]]:
		oval(one[0], one[1], 3, 2.6, Color("5fae52"))
	eye(97, 56)
	eye(97, 73)
	line([106, 61, 108, 64, 106, 68], 2.4, 2.4, DARK, false)


func murene_merguez() -> void:
	var red := Color("b8402c")
	var deep := Color("7e2422")
	var spine := [16, 100, 34, 106, 54, 98, 56, 80, 42, 68, 42, 50, 60, 40, 82, 44, 96, 46]
	# Nouée au bout, comme il faut.
	solid([22, 96, 10, 88, 4, 92, 8, 101, 3, 110, 12, 112, 22, 106], Color("e8b088"))
	line(spine, 22, 26, red, false)
	line([20, 108, 36, 115, 60, 106, 68, 82, 54, 68, 53, 56, 64, 51, 84, 55], 3, 6, deep)
	line([20, 93, 34, 97, 46, 92, 47, 82, 34, 70, 32, 48, 56, 30, 84, 34], 2, 5, Color("e2694a"))
	# Les épices.
	for one: Array in [[28, 100], [40, 104], [52, 94], [57, 84], [50, 72], [40, 62], [44, 48], [56, 40], [70, 42], [62, 46], [46, 101], [36, 56], [80, 46]]:
		oval(one[0], one[1], 1.7, 1.5, Color("ffcf6b") if one[0] % 4 else Color("4f1a1c"))
	solid([80, 32, 94, 25, 110, 28, 123, 38, 121, 46, 106, 49, 118, 54, 112, 63, 94, 65, 80, 58], red)
	on([98, 48, 122, 45, 120, 53, 104, 52], Color("4f1a1c"))
	for one: Array in [[106, 49, 108, 54, 110, 49], [114, 47, 116, 52, 118, 47], [104, 55, 106, 50, 109, 56]]:
		solid(one, Color("fffbe8"))
	on([82, 32, 96, 27, 108, 30, 94, 31, 84, 38], Color("e2694a"))
	eye(99, 38, Color("7a4a00"))
	line([92, 30, 99, 30, 106, 33], 3, 2.8, deep, false)
	# Elle fume encore.
	for one: Array in [[64, 26, 59, 19, 65, 12, 60, 4], [78, 24, 74, 17, 80, 10, 76, 3]]:
		line(one, 4, 2.4, Color("e8dcd4"), false)


func hippocampe_soufre() -> void:
	var gold := Color("f2cf3a")
	var deep := Color("c08a1e")
	var pale := Color("fff0a0")
	# Il sent l'œuf. Personne ne le lui a dit.
	for one: Array in [[14, 38, 7, 5.6], [22, 31, 8, 7], [12, 30, 6, 5], [26, 12, 5, 4], [8, 14, 3.4, 3]]:
		oval(one[0], one[1], one[2], one[3], Color("a8c46a"), false)
	oval(19, 29, 4, 3, Color("d4e6a0"), false)
	line([54, 78, 66, 98, 62, 114, 46, 116, 42, 104, 52, 101], 17, 6, gold, false)
	solid([44, 62, 28, 54, 24, 64, 26, 78, 42, 82], deep)
	on([42, 65, 31, 60, 29, 66, 31, 74, 42, 76], pale)
	solid([54, 36, 72, 34, 82, 46, 80, 62, 76, 80, 64, 92, 48, 86, 42, 68, 48, 52], gold)
	on([68, 48, 82, 48, 82, 66, 74, 86, 60, 88, 64, 70], pale)
	for y: float in [58, 67, 76]:
		line([62, y, 72, y + 2, 82, y], 2, 2, deep)
	# Des cristaux de soufre en crinière.
	for one: Array in [[50, 34, 40, 24, 56, 22], [58, 26, 56, 10, 68, 22], [72, 22, 78, 8, 84, 24], [46, 46, 34, 40, 46, 34]]:
		solid(one, Color("ffe96b"))
	solid([54, 38, 58, 24, 74, 18, 90, 24, 94, 34, 108, 34, 120, 38, 119, 48, 106, 48, 92, 50, 78, 54, 62, 50], gold)
	on([92, 42, 122, 42, 120, 52, 92, 54], deep)
	on([60, 32, 74, 22, 86, 26, 74, 28, 64, 38], pale)
	eye(82, 34)
	oval(76, 44, 4, 2.4, Color("f09a5a"))
	line([113, 39, 118, 42, 113, 46], 2.2, 2.2, DARK, false)


func poisson_phenix() -> void:
	# Trois plumes de feu pour la queue.
	for one: Array in [[40, 72, 24, 60, 12, 42, "d8402a"], [40, 76, 24, 76, 9, 72, "ff7a2e"], [40, 80, 26, 91, 13, 105, "d8402a"]]:
		line(one.slice(0, 6), 12, 7, Color(one[6]), false)
		line(one.slice(0, 6), 5, 3, FLAME)
		oval(one[4] + 3, one[5] + (1 if one[5] < 70 else -1), 6, 6, Color(one[6]), false)
		oval(one[4] + 3, one[5] + (1 if one[5] < 70 else -1), 3, 3, Color("fff0a0"))
	# L'aile du fond, le corps, puis l'aile de devant.
	solid([72, 58, 66, 38, 72, 14, 80, 24, 88, 10, 92, 28, 102, 22, 98, 42, 90, 58], EMBER)
	solid([30, 76, 46, 62, 72, 54, 98, 54, 114, 64, 112, 76, 92, 88, 64, 92, 44, 86], LAVA)
	on([30, 84, 60, 84, 116, 72, 110, 96, 34, 98], Color("ffe08a"))
	solid([80, 66, 62, 62, 48, 44, 32, 14, 46, 20, 48, 6, 60, 20, 66, 8, 74, 28, 82, 24, 84, 44, 88, 60], EMBER)
	on([78, 62, 64, 57, 52, 40, 42, 22, 52, 28, 54, 18, 62, 30, 68, 20, 74, 38, 79, 34, 82, 58], LAVA)
	on([76, 58, 66, 53, 57, 40, 52, 32, 60, 38, 64, 32, 70, 44, 76, 44, 79, 58], FLAME)
	# Sa huppe, et un bout de coquille : il vient de renaître.
	for one: Array in [[96, 50, 88, 38, 98, 44], [102, 50, 98, 32, 108, 46], [108, 54, 112, 38, 114, 56]]:
		solid(one, FLAME)
	solid([110, 66, 120, 66, 125, 71, 117, 76, 109, 76], Color("ffcf5a"))
	line([110, 71, 118, 71, 123, 71], 2, 1.6, DARK)
	eye(102, 65, Color("8a2a14"))
	oval(95, 75, 4, 2.4, Color("ffb08a"))
	solid([58, 84, 72, 84, 70, 96, 60, 102, 54, 96], EMBER)
	on([60, 86, 68, 86, 66, 94, 60, 97], FLAME)


func calamar_fusee() -> void:
	var skin := Color("e0506a")
	var deep := Color("a82f58")
	var steel := Color("f4ead8")
	# Le réacteur : des tentacules, et du feu entre.
	solid([44, 48, 30, 44, 20, 36, 20, 48, 8, 51, 15, 62, 6, 71, 18, 76, 14, 88, 28, 84, 44, 80], LAVA)
	on([44, 54, 28, 50, 20, 46, 24, 54, 12, 56, 22, 63, 12, 70, 24, 72, 20, 82, 32, 76, 44, 74], FLAME)
	on([42, 58, 30, 58, 24, 63, 30, 70, 42, 70], Color("fff6c8"))
	for one: Array in [[50, 46, 36, 38, 26, 22, 14, 20], [50, 56, 34, 52, 24, 42, 14, 46], [50, 74, 34, 78, 24, 88, 12, 84], [50, 84, 38, 92, 28, 106, 16, 106]]:
		line(one, 9, 5, skin, false)
		line([one[2], one[3] + 2, one[4], one[5] + 2, one[6], one[7] + 2], 2.4, 2, Color("ffb3c0"))
	# Les ailerons et le corps.
	solid([70, 48, 74, 26, 88, 20, 100, 46], deep)
	solid([70, 82, 74, 104, 88, 110, 100, 84], deep)
	on([76, 46, 79, 32, 87, 27, 94, 46], Color("d86a90"))
	on([76, 84, 79, 98, 87, 103, 94, 84], Color("d86a90"))
	solid([44, 54, 56, 44, 78, 42, 100, 46, 116, 56, 125, 65, 116, 74, 100, 84, 78, 88, 56, 86, 44, 76], steel)
	on([100, 40, 128, 40, 128, 90, 100, 90, 104, 65], skin)
	on([42, 40, 62, 40, 66, 65, 62, 92, 42, 92], skin)
	on([42, 78, 80, 80, 124, 70, 116, 92, 42, 92], Color(0.55, 0.12, 0.3))
	on([60, 79, 80, 81, 104, 77, 100, 90, 62, 90], Color("d4c4ac"))
	# Le hublot, et le pilote qui n'a pas de plan.
	oval(82, 62, 13, 13, deep)
	oval(82, 62, 10, 10, Color("8fd8ff"))
	line([75, 60, 78, 55, 83, 53], 2.4, 2, Color.WHITE)
	for one: Array in [[68, 50], [68, 74], [98, 52], [99, 73]]:
		oval(one[0], one[1], 1.6, 1.6, Color("9a8668"))
	oval(81, 63, 2.6, 3.2, DARK)
	oval(87, 63, 2.6, 3.2, DARK)
	line([82, 68, 84, 69, 86, 68], 1.8, 1.8, DARK)
	eye(54, 60)
	line([50, 72, 54, 74, 59, 72], 2.4, 2.2, DARK, false)


# --- Les boss -------------------------------------------------------------------------------

## Le gardien de la banquise : un poisson cuirassé d'avant tout le monde, pris dans son iceberg.
func grand_surgele() -> void:
	var hide := Color("5a7fae")
	var deep := Color("34507e")
	var plate := Color("a9d6ec")
	var shade := Color("6ea6cc")
	# La queue, bordée de stalactites.
	solid([44, 100, 26, 76, 8, 58, 12, 84, 4, 106, 8, 138, 24, 126, 46, 116], deep)
	on([42, 102, 26, 84, 16, 72, 19, 90, 12, 108, 15, 126, 27, 117, 42, 112], hide)
	for one: Array in [[10, 132, 13, 152, 19, 130], [20, 126, 24, 142, 29, 122]]:
		solid(one, ICE)
	# L'iceberg qu'il porte sur le dos.
	solid([52, 80, 56, 56, 57, 55, 70, 46, 71, 45, 82, 22, 83, 21, 98, 34, 99, 35, 112, 28, 113, 29, 122, 52, 123, 53, 134, 74], ICE)
	on([82, 20, 98, 34, 113, 28, 122, 50, 108, 44, 100, 50, 90, 40, 80, 48, 70, 50, 74, 40], SNOW)
	on([96, 82, 102, 54, 114, 46, 124, 54, 136, 78], Color("8cc4e2"))
	bolt([80, 50, 86, 62, 80, 74], 2, FROST)
	# Deux sapins et le drapeau d'une expédition qui n'est pas revenue le chercher.
	for one: Array in [[64, 48, 1.0], [106, 34, 0.8]]:
		var x: float = one[0]
		var y: float = one[1]
		var k: float = one[2]
		solid([x - 9 * k, y, x, y - 13 * k, x + 9 * k, y], Color("2f7a5c"))
		solid([x - 7 * k, y - 8 * k, x, y - 22 * k, x + 7 * k, y - 8 * k], Color("3f9a70"))
		on([x - 4 * k, y - 14 * k, x, y - 22 * k, x + 4 * k, y - 14 * k], SNOW)
	line([88, 28, 88, 4], 2.6, 2.6, Color("8a5a34"), false)
	solid([89, 4, 105, 8, 104, 9, 89, 16], Color("e4583f"))
	# Le corps.
	solid([34, 106, 56, 84, 88, 72, 124, 70, 150, 84, 160, 108, 150, 134, 116, 146, 78, 142, 50, 126], hide)
	on([34, 116, 80, 126, 160, 118, 156, 152, 40, 152], Color("dcecf6"))
	for one: Array in [[60, 96], [72, 90], [52, 106], [66, 106], [82, 100], [58, 116]]:
		_flake(one[0], one[1], 4, Color("8fb4d8"))
	solid([74, 130, 100, 130, 98, 152, 82, 168, 64, 162], deep)
	on([78, 133, 94, 133, 91, 150, 80, 160, 71, 157], hide)
	# Sa cuirasse : trois plaques d'os et de glace.
	solid([96, 74, 122, 64, 146, 68, 164, 82, 172, 98, 150, 106, 140, 118, 142, 138, 118, 146, 98, 134, 90, 104], plate)
	on([90, 116, 118, 122, 144, 116, 146, 150, 96, 150], shade)
	on([104, 76, 124, 68, 144, 72, 128, 74, 112, 84], SNOW)
	line([112, 68, 104, 92, 108, 120, 118, 146], 3, 3, deep)
	line([140, 68, 134, 90, 138, 106], 3, 3, deep)
	line([106, 104, 122, 108, 138, 104], 2.6, 2.6, deep)
	for one: Array in [[101, 88], [100, 106], [105, 124], [118, 80], [126, 98], [150, 78]]:
		oval(one[0], one[1], 2.2, 2.2, Color("4e7ea8"))
	# La gueule : pas de dents, deux grandes lames.
	solid([128, 112, 144, 104, 162, 100, 168, 112, 168, 130, 156, 140, 134, 138], Color("4a1f3e"))
	solid([140, 118, 152, 122, 160, 116, 164, 128, 172, 122, 173, 134, 160, 146, 142, 148, 126, 142, 128, 124], plate)
	on([124, 134, 148, 138, 176, 130, 170, 152, 126, 152], shade)
	solid([136, 106, 150, 100, 170, 95, 177, 102, 174, 122, 168, 124, 163, 110, 157, 122, 151, 111, 144, 113], SNOW)
	on([134, 100, 150, 98, 178, 92, 176, 100, 156, 104, 140, 110], ICE)
	oval(147, 121, 7, 4, Color("e0788c"), false)
	# Un œil fâché, mais surtout fatigué : on l'a réveillé.
	oval(151, 88, 9, 9, deep, false)
	oval(151, 88, 7, 7, Color("fff3c8"), false)
	oval(153, 89, 3.6, 4.6, Color("2a5fa8"), false)
	oval(151.6, 86.6, 1.6, 1.6, Color.WHITE, false)
	line([141, 80, 151, 80, 161, 86], 5, 4.4, plate, false)
	line([141, 83, 151, 83, 160, 88], 2, 2, deep, false)
	# Du givre qui pend au menton.
	for one: Array in [[134, 144, 137, 160, 142, 146], [146, 146, 149, 156, 153, 145], [106, 142, 109, 154, 114, 144]]:
		solid(one, ICE)


## Le locataire du cratère : un silure qui dort dans la lave et mâche des cailloux.
func croque_magma() -> void:
	var crust := Color("4b3640")
	var dark := Color("2f2030")
	var warm := Color("7a4a4c")
	# La queue, comme une braise qu'on souffle.
	solid([40, 96, 24, 70, 6, 56, 12, 78, 2, 90, 10, 104, 2, 122, 16, 124, 14, 142, 32, 128, 46, 114], EMBER)
	on([40, 98, 26, 80, 16, 70, 20, 84, 11, 91, 19, 104, 12, 116, 24, 116, 23, 128, 34, 118, 42, 110], LAVA)
	on([40, 101, 28, 90, 24, 86, 25, 94, 20, 98, 28, 105, 25, 111, 34, 111, 40, 108], FLAME)
	# Une crête de rochers, et ce qui déborde.
	for one: Array in [[58, 74, 60, 50, 78, 66], [76, 64, 84, 34, 102, 58], [102, 58, 116, 30, 128, 60]]:
		solid(one, crust)
		on([one[2] - 8, one[3] + 12, one[2], one[3] - 4, one[2] + 8, one[3] + 12], LAVA)
	# Le corps, en croûte refroidie.
	solid([32, 104, 50, 78, 82, 60, 120, 54, 154, 64, 174, 88, 176, 114, 160, 138, 124, 152, 80, 148, 48, 130], crust)
	on([44, 80, 84, 60, 122, 55, 152, 64, 120, 64, 84, 72, 54, 92], warm)
	# La lave passe entre les plaques.
	bolt([48, 100, 62, 92, 74, 100, 88, 88, 102, 94, 112, 82], 4.4, EMBER)
	bolt([48, 100, 62, 92, 74, 100, 88, 88, 102, 94, 112, 82], 2.2, FLAME)
	bolt([74, 100, 70, 114, 80, 124], 4.4, EMBER)
	bolt([74, 100, 70, 114, 80, 124], 2.2, FLAME)
	bolt([102, 94, 106, 108], 4, EMBER)
	bolt([102, 94, 106, 108], 2, FLAME)
	bolt([88, 88, 84, 76, 92, 68], 4, EMBER)
	bolt([88, 88, 84, 76, 92, 68], 2, FLAME)
	# Le ventre, à point.
	on([36, 124, 70, 132, 116, 132, 130, 160, 60, 160], EMBER)
	on([44, 132, 72, 138, 116, 139, 122, 160, 60, 160], LAVA)
	on([56, 140, 84, 144, 114, 145, 110, 158, 70, 156], FLAME)
	# La gueule, large comme un four.
	solid([112, 98, 136, 92, 162, 92, 180, 100, 185, 118, 176, 138, 152, 152, 126, 150, 112, 134], dark)
	on([118, 106, 146, 100, 176, 106, 178, 122, 166, 138, 146, 144, 126, 140, 118, 126], EMBER)
	on([124, 120, 146, 116, 172, 118, 164, 134, 146, 140, 130, 136], LAVA)
	on([132, 128, 146, 125, 162, 127, 154, 135, 140, 136], FLAME)
	# Des dents qui ne se ressemblent pas : il mange des pierres.
	for one: Array in [[122, 102, 126, 116, 132, 100], [137, 98, 141, 109, 146, 97], [153, 97, 158, 112, 164, 98], [169, 101, 172, 112, 177, 105], [128, 146, 132, 132, 138, 148], [148, 149, 152, 137, 158, 146], [164, 142, 167, 130, 173, 136]]:
		solid(one, Color("fff0cf"))
	# Un caillou qu'il n'a pas fini.
	oval(150, 122, 8, 6.4, Color("8a7a80"), false)
	oval(148, 120, 4.4, 2.8, Color("b8a8ac"))
	# Les moustaches, rougies au bout.
	for one: Array in [[174, 98, 183, 86, 180, 66, 168, 52], [166, 94, 171, 76, 162, 58, 150, 44], [132, 152, 130, 168, 144, 180, 162, 178], [120, 150, 110, 166, 118, 182, 134, 186]]:
		line(one, 7, 4, crust, false)
		oval(one[6], one[7], 4.6, 4.6, EMBER, false)
		oval(one[6], one[7], 2.6, 2.6, FLAME)
	# Les nageoires de devant : il marche au fond, quand la lave est basse.
	solid([72, 130, 96, 128, 98, 148, 84, 168, 62, 170, 60, 150], crust)
	on([68, 160, 80, 150, 92, 152, 84, 166, 66, 168], EMBER)
	on([66, 165, 78, 158, 86, 160, 80, 167], FLAME)
	# De petits yeux ravis, sous une grosse arcade.
	for one: Array in [[134, 78], [158, 80]]:
		oval(one[0], one[1], 8.6, 9, dark, false)
		oval(one[0], one[1], 6.8, 7.4, Color("ffe27a"), false)
		oval(one[0] + 1.6, one[1] + 1, 3.2, 4.4, DARK, false)
		oval(one[0] - 0.4, one[1] - 1.6, 1.6, 1.6, Color.WHITE, false)
	line([122, 72, 134, 67, 146, 74], 5.6, 5, warm, false)
	line([148, 73, 158, 69, 169, 76], 5.6, 5, warm, false)


## La dernière : celle de la fontaine, en vrai. Tout le village lui jette des pièces depuis des années.
func carpe_doree() -> void:
	var gold := Color("f7b92e")
	var light := Color("ffe27a")
	var deep := Color("c97a1a")
	var pearl := Color("fff6dc")
	var veil := Color("ffcf6b")
	# La queue : deux longs voiles.
	solid([54, 92, 40, 70, 22, 44, 4, 24, 4, 46, 12, 66, 2, 78, 14, 90, 4, 104, 12, 118, 6, 142, 8, 166, 28, 144, 44, 122, 58, 106], deep)
	on([52, 94, 38, 76, 22, 54, 10, 36, 11, 50, 20, 68, 11, 79, 22, 91, 12, 104, 20, 118, 12, 142, 14, 154, 28, 136, 42, 116, 54, 104], veil)
	for one: Array in [[50, 94, 32, 76, 16, 50], [50, 98, 34, 92, 18, 80], [50, 101, 34, 104, 18, 106], [50, 104, 34, 120, 16, 146]]:
		line(one, 3, 2, deep)
		line([one[0], one[1] + 3, one[2], one[3] + 4, one[4], one[5] + 3], 2.4, 1.4, pearl)
	# La grande dorsale, taillée comme une couronne.
	solid([62, 78, 56, 48, 57, 47, 70, 58, 71, 58, 76, 30, 77, 29, 90, 48, 91, 48, 102, 18, 103, 18, 114, 46, 115, 46, 130, 32, 131, 33, 130, 66], deep)
	on([66, 76, 62, 56, 72, 65, 78, 40, 91, 56, 102, 28, 113, 54, 126, 42, 125, 68], gold)
	for one: Array in [[76, 72, 78, 48], [92, 68, 92, 60], [102, 66, 102, 38], [115, 66, 116, 58]]:
		line(one, 2.4, 1.8, deep)
	for one: Array in [[77, 30, "e0445c"], [103, 19, "6fd0ee"], [130, 34, "e0445c"], [57, 48, "6fd0ee"]]:
		oval(one[0], one[1], 4, 4, Color(one[2]), false)
		oval(one[0] - 1, one[1] - 1.4, 1.4, 1.4, Color.WHITE)
	# Le corps.
	solid([44, 100, 62, 78, 92, 64, 126, 62, 154, 74, 172, 96, 168, 114, 146, 132, 110, 142, 74, 134, 54, 118], gold)
	on([52, 88, 92, 66, 128, 63, 152, 74, 126, 72, 92, 78, 62, 94], light)
	on([46, 116, 80, 124, 120, 128, 172, 110, 166, 146, 60, 150], pearl)
	# Des écailles bien rangées, astiquées une par une.
	for row in 5:
		for k in 7:
			var x := 60.0 + 11.0 * k + 5.5 * (row % 2)
			var y := 82.0 + 9.0 * row
			if x < 130.0 and x > 52.0 + absf(y - 100.0) * 0.6:
				_fill(func(p): return absf(p.distance_to(Vector2(x, y)) - 6.4) < 1.0 and p.x < x, deep, true)
				oval(x + 1, y - 2, 1.6, 1.6, pearl)
	# La tache des grandes carpes, sur le front.
	on([130, 64, 146, 68, 156, 78, 146, 84, 134, 78], Color("e8503a"))
	line([134, 78, 128, 96, 136, 116, 146, 128], 3, 2.6, deep)
	# Les nageoires de devant, en voile elles aussi.
	solid([94, 122, 116, 122, 118, 142, 104, 164, 84, 182, 82, 164, 72, 166, 80, 144], deep)
	on([98, 126, 112, 126, 111, 140, 99, 158, 89, 170, 89, 156, 82, 158, 88, 142], veil)
	line([104, 128, 98, 146, 90, 164], 2.4, 1.6, pearl)
	solid([58, 118, 72, 126, 66, 142, 50, 154, 50, 138], deep)
	on([60, 123, 67, 128, 62, 139, 54, 146, 55, 136], veil)
	# Le visage : elle sait exactement combien de pièces tu lui as jetées.
	oval(151, 94, 8.6, 9.4, deep, false)
	oval(151, 94, 7, 7.8, Color("fff8ea"), false)
	oval(153, 94, 4.4, 5.8, Color("7a3ab0"), false)
	oval(153.4, 95, 2.2, 3.4, DARK, false)
	oval(151, 91, 2, 2, Color.WHITE, false)
	line([142, 86, 150, 83, 160, 88], 3.4, 2.8, DARK, false)
	line([142, 86, 138, 83], 2.6, 1.8, DARK, false)
	oval(143, 109, 5.4, 3.2, Color("ff9a7a"))
	solid([164, 100, 174, 98, 180, 104, 176, 109, 180, 114, 172, 120, 163, 116], Color("f0906a"))
	line([166, 109, 172, 108, 177, 109], 2.4, 2.2, DARK)
	# Quatre barbillons, au vent.
	for one: Array in [[168, 99, 177, 92, 184, 82, 186, 66], [162, 121, 170, 132, 180, 138, 186, 150], [154, 126, 158, 142, 158, 154, 166, 168]]:
		line(one, 5.4, 3.4, deep, false)
		line(one, 2.4, 1.4, light)
	# Une pièce au bout du nez, porte-bonheur.
	for one: Array in [[178, 34, 6], [160, 46, 4], [150, 30, 3]]:
		mask.fill(1)
		bolt([one[0] - one[2], one[1], one[0] + one[2], one[1]], 2, light)
		bolt([one[0], one[1] - one[2], one[0], one[1] + one[2]], 2, light)
