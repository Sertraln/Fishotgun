extends SceneTree
## Dessine les six légendes (assets/textures/fish) dans le style des autres poissons : aplats, deux ou trois
## tons, contour sombre de trois pixels, 128 x 128, tournées vers la droite. À relancer puis réimporter :
## godot --headless --script res://tools/legendes.gd

## Les boss (poissons.gd) se dessinent plus grand.
var SIDE := 128
const DARK := Color("2a1626")
## Le contour, à changer pour un dessin ; transparent : il a déjà le sien.
var ink := DARK
var image: Image
## Là où l'on a le droit de peindre : la dernière forme posée par solid(), un octet par pixel.
var mask := PackedByteArray()


func _initialize() -> void:
	_draw_all(["axolotl_royal", "anguille_orage", "narval_sorbet", "leviathan_poche", "baleine_etoilee", "lapoisson"])
	quit()


func _draw_all(names: Array) -> void:
	for one: String in names:
		image = Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
		ink = DARK
		call(one)
		_outline()
		image.save_png("res://assets/textures/fish/%s.png" % one)


# --- Outils ---------------------------------------------------------------------------------

## Peint les pixels où « inside » est vrai ; « held » : seulement sur la dernière forme solide.
func _fill(inside: Callable, tint: Color, held: bool) -> void:
	if not held:
		mask.resize(SIDE * SIDE)
		mask.fill(0)
	for y in SIDE:
		for x in SIDE:
			if (not held or mask[y * SIDE + x]) and inside.call(Vector2(x + 0.5, y + 0.5)):
				image.set_pixel(x, y, tint)
				if not held:
					mask[y * SIDE + x] = 1


## Un contour souple qui passe par ces points (x, y à la suite).
func _curve(flat: Array, closed := true) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		p.append(Vector2(flat[i], flat[i + 1]))
	var out := PackedVector2Array()
	var n := p.size()
	for i in n if closed else n - 1:
		for k in 6:
			var before := p[(i - 1 + n) % n] if closed or i > 0 else p[0]
			var after := p[(i + 2) % n] if closed or i + 2 < n else p[n - 1]
			out.append(p[i].cubic_interpolate(p[(i + 1) % n], before, after, k / 6.0))
	if not closed:
		out.append(p[n - 1])
	return out


func solid(flat: Array, tint: Color, held := false) -> void:
	var line := _curve(flat)
	_fill(func(p): return Geometry2D.is_point_in_polygon(p, line), tint, held)


func on(flat: Array, tint: Color) -> void:
	solid(flat, tint, true)


func oval(x: float, y: float, a: float, b: float, tint: Color, held := true, turn := 0.0) -> void:
	_fill(func(p): return ((p - Vector2(x, y)).rotated(-turn) / Vector2(a, b)).length() < 1.0, tint, held)


## Un trait souple, d'épaisseur « from » à « to ».
func line(flat: Array, from: float, to: float, tint: Color, held := true) -> void:
	var way := _curve(flat, false)
	_fill(func(p):
		for i in way.size() - 1:
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, way[i], way[i + 1])) < lerpf(from, to, float(i) / way.size()) / 2.0:
				return true
		return false, tint, held)


## Un trait brisé, sans arrondi : éclairs et constellations.
func bolt(flat: Array, wide: float, tint: Color) -> void:
	for i in range(0, flat.size() - 2, 2):
		var a := Vector2(flat[i], flat[i + 1])
		var b := Vector2(flat[i + 2], flat[i + 3])
		_fill(func(p): return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) < wide / 2.0, tint, true)


func star(x: int, y: int, big: int, tint: Color) -> void:
	for k in range(-big, big + 1):
		image.set_pixel(x + k, y, tint)
		image.set_pixel(x, y + k, tint)


func eye(x: int, y: int, iris := DARK) -> void:
	oval(x, y, 5.2, 5.6, Color("fff8ea"), false)
	oval(x + 1.2, y, 3.2, 4.0, iris, false)
	oval(x + 0.2, y - 1.6, 1.3, 1.3, Color.WHITE, false)


func _outline() -> void:
	if ink.a == 0.0:
		return
	var before := image.duplicate() as Image
	for y in SIDE:
		for x in SIDE:
			if before.get_pixel(x, y).a > 0.0:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2)]:
				if [d, Vector2i(-d.y, d.x), -d, Vector2i(d.y, -d.x)].any(func(o: Vector2i):
					var q := Vector2i(x, y) + o
					return q.clamp(Vector2i.ZERO, Vector2i.ONE * (SIDE - 1)) == q and before.get_pixelv(q).a > 0.0):
					image.set_pixel(x, y, ink)
					break


# --- Les légendes ---------------------------------------------------------------------------

func axolotl_royal() -> void:
	var pink := Color("f5a3b8")
	var pale := Color("ffd0d6")
	var deep := Color("d56c8c")
	# La queue et sa voile.
	solid([52, 66, 38, 50, 20, 44, 7, 52, 10, 70, 22, 84, 42, 88, 56, 84], deep)
	on([50, 70, 34, 60, 18, 56, 12, 58, 16, 68, 30, 78, 50, 80], pink)
	# Les pattes de derrière, puis le corps.
	line([52, 86, 46, 98, 38, 102], 9, 7, deep, false)
	line([76, 88, 74, 100, 66, 105], 9, 7, deep, false)
	solid([38, 70, 54, 60, 78, 58, 94, 68, 92, 88, 72, 96, 50, 92], pink)
	on([40, 84, 60, 86, 80, 84, 96, 78, 96, 104, 40, 104], pale)
	# Les branchies en plumeau, derrière la tête.
	for one: Array in [[80, 52, 66, 40, 52, 38], [78, 62, 62, 56, 48, 60], [82, 70, 70, 74, 60, 84], [108, 50, 115, 40, 118, 32], [112, 60, 118, 57, 121, 50]]:
		line(one, 8, 5, Color("c2456f"), false)
		line(one, 3, 2, Color("ff8fae"))
	# La grosse tête ronde.
	solid([76, 58, 82, 42, 98, 36, 114, 42, 121, 58, 118, 74, 104, 83, 88, 81, 78, 72], pink)
	on([78, 70, 96, 74, 122, 66, 124, 90, 78, 90], pale)
	eye(94, 57)
	eye(113, 57)
	oval(87, 67, 4.5, 2.6, Color("ff8099"))
	line([97, 68, 103, 72, 110, 68], 2.4, 2.4, DARK, false)
	# La couronne, un peu de travers.
	solid([84, 40, 82, 24, 83, 23, 90, 32, 91, 32, 97, 18, 98, 18, 104, 31, 105, 31, 113, 22, 114, 23, 112, 41, 98, 38], Color("ffc93c"))
	on([82, 36, 98, 33, 116, 37, 114, 44, 82, 44], Color("e0922a"))
	oval(98, 37.5, 2.6, 2.6, Color("e0445c"))
	oval(97, 21, 2.4, 2.4, Color("fff3b8"))


func anguille_orage() -> void:
	var blue := Color("3f5fae")
	var spine := [12, 88, 22, 66, 40, 56, 56, 68, 66, 86, 84, 88, 94, 70, 98, 52]
	# La nageoire court tout le long du dos.
	line([8, 86, 18, 58, 40, 46, 62, 60, 72, 76, 82, 76, 84, 62], 9, 10, Color("8f7fe0"), false)
	line(spine, 9, 27, blue, false)
	line([12, 92, 25, 72, 40, 63, 50, 73, 62, 93, 84, 97, 102, 76, 108, 58], 3, 9, Color("8fc6ee"))
	line([14, 82, 24, 60, 40, 50, 60, 62, 70, 78, 82, 80, 87, 62], 2, 5, Color("2f4488"))
	# La foudre qu'elle digère mal.
	bolt([20, 72, 30, 66, 30, 60, 40, 60, 46, 66, 54, 66], 3.4, Color("ffe15a"))
	bolt([56, 74, 64, 76, 62, 84, 72, 84, 76, 92, 84, 86, 90, 86], 3.8, Color("ffe15a"))
	# La tête.
	solid([84, 58, 85, 42, 96, 33, 110, 36, 121, 46, 119, 56, 108, 63, 96, 66], blue)
	on([92, 60, 106, 53, 124, 50, 124, 70, 92, 70], Color("8fc6ee"))
	line([103, 56, 112, 54, 119, 49], 2.4, 2.2, DARK)
	eye(103, 45, Color("c98a00"))
	# Un petit nuage noir la suit partout.
	oval(88, 27, 9, 7, Color("8c93b4"), false)
	oval(100, 22, 12, 10, Color("8c93b4"), false)
	oval(113, 27, 9, 7, Color("8c93b4"), false)
	oval(98, 19, 9, 6, Color("c4c9de"), false)
	oval(88, 25, 5, 3.4, Color("c4c9de"), false)
	for one: Array in [[78, 12, 72, 20, 77, 20, 72, 29], [120, 10, 115, 17, 120, 17, 116, 24]]:
		mask.fill(1)
		bolt(one, 3.0, Color("ffe15a"))


func narval_sorbet() -> void:
	var mint := Color("8fd8cf")
	var pale := Color("f4fbf2")
	var berry := Color("f0668a")
	solid([26, 68, 14, 58, 4, 44, 6, 40, 18, 46, 24, 54, 28, 38, 32, 34, 37, 46, 36, 62], Color("5fb3b4"))
	on([22, 62, 12, 50, 8, 44, 18, 50, 26, 60], mint)
	# La nageoire du fond et le corps.
	solid([24, 66, 36, 54, 58, 46, 82, 46, 98, 54, 106, 68, 100, 84, 80, 93, 54, 90, 34, 80], mint)
	on([24, 74, 50, 78, 80, 78, 108, 70, 108, 100, 24, 100], pale)
	# Le coulis de fraise, sur le dos.
	on([38, 40, 100, 40, 106, 62, 98, 61, 94, 70, 89, 70, 87, 60, 79, 58, 76, 66, 71, 66, 69, 56, 60, 56, 57, 63, 52, 63, 50, 56, 40, 58], berry)
	on([58, 48, 80, 47, 92, 52, 80, 51, 60, 52], Color("ff9fb5"))
	for one: Array in [[52, 52], [66, 50], [82, 54], [91, 60], [74, 59]]:
		image.fill_rect(Rect2i(one[0], one[1], 3, 2), [Color("ffe27a"), Color("8fd8ff"), Color.WHITE][one[0] % 3])
	solid([60, 82, 72, 82, 70, 98, 60, 106, 54, 102], Color("5fb3b4"))
	on([62, 84, 68, 84, 66, 96, 60, 101], mint)
	# La corne : une glace à l'italienne, en torsade.
	solid([96, 57, 105, 65, 113, 53, 121, 36, 125, 22, 114, 34, 103, 46], Color("ffe9d2"))
	for k in 4:
		line([97 + 6 * k, 50 - 9 * k, 104 + 5 * k, 55 - 9 * k, 112 + 4 * k, 57 - 9 * k], 4.2, 3.4, berry)
	eye(88, 74)
	oval(80, 82, 4.4, 2.4, Color("ffb3c0"), false)
	line([92, 83, 97, 84, 101, 80], 2.4, 2.4, DARK, false)


func leviathan_poche() -> void:
	var teal := Color("2f9e8f")
	var dark := Color("1d6a72")
	var belly := Color("f3dc8a")
	# La queue en flèche et le corps en boucle.
	solid([22, 44, 8, 36, 6, 22, 20, 26, 30, 18, 34, 34], Color("e8743c"))
	on([20, 38, 12, 30, 20, 31, 27, 26, 28, 34], Color("ffb054"))
	line([24, 34, 22, 56, 30, 78, 52, 92, 74, 88, 86, 72, 86, 54], 9, 32, teal, false)
	line([26, 38, 28, 58, 37, 74, 55, 84, 70, 98, 92, 88, 100, 66], 3, 13, belly)
	line([18, 40, 16, 60, 24, 84, 48, 101, 74, 101], 2, 5, dark)
	for one: Array in [[36, 76, 32, 82], [48, 85, 46, 92], [62, 88, 64, 97], [76, 84, 83, 92], [84, 74, 94, 79]]:
		line(one, 2.4, 2.4, Color("c79c48"))
	# Les épines du dos.
	for one: Array in [[14, 60, 6, 66, 18, 70], [22, 82, 16, 92, 32, 91], [42, 99, 42, 111, 54, 101], [66, 58, 56, 52, 70, 48]]:
		solid(one, Color("e8743c"))
	# La nageoire-aile.
	solid([64, 72, 48, 60, 40, 44, 52, 48, 56, 40, 64, 48, 72, 44, 76, 64], Color("e8743c"))
	on([62, 66, 52, 56, 48, 49, 56, 53, 58, 48, 65, 56], Color("ffb054"))
	# La gueule, qui rugit de toutes ses forces.
	solid([74, 48, 76, 30, 90, 22, 108, 26, 122, 34, 123, 42, 108, 44, 104, 50, 116, 56, 118, 64, 102, 68, 84, 66], teal)
	on([100, 43, 124, 42, 124, 57, 104, 52, 96, 48], Color("7a1f3c"))
	on([104, 53, 114, 56, 112, 60, 100, 57], Color("ff7d8c"))
	for one: Array in [[108, 42, 110, 49, 113, 42], [117, 40, 118, 46, 121, 40], [111, 57, 112, 51, 115, 57]]:
		solid(one, Color("fffbe8"))
	on([84, 60, 98, 60, 118, 62, 118, 72, 84, 72], belly)
	solid([80, 32, 70, 22, 68, 10, 76, 16, 88, 26], Color("f7ead2"))
	solid([92, 25, 88, 14, 92, 6, 97, 14, 101, 25], Color("f7ead2"))
	eye(97, 34, Color("b3261e"))
	line([90, 27, 97, 27, 104, 30], 3.4, 3.0, dark, false)


func baleine_etoilee() -> void:
	var night := Color("2b3178")
	var dusk := Color("5a4fb0")
	var pale := Color("b9c4f5")
	# La queue levée.
	solid([24, 62, 14, 50, 4, 36, 2, 24, 14, 28, 21, 36, 26, 24, 36, 18, 38, 30, 34, 44, 38, 58], dusk)
	on([22, 56, 12, 42, 7, 31, 18, 37, 24, 44, 30, 28, 33, 26, 31, 42], Color("7f74d6"))
	solid([22, 60, 34, 46, 58, 36, 86, 34, 110, 44, 122, 60, 121, 76, 104, 90, 76, 96, 48, 90, 30, 76], night)
	on([40, 44, 62, 34, 90, 32, 112, 44, 92, 41, 64, 42], dusk)
	on([30, 78, 62, 82, 96, 77, 124, 68, 124, 100, 30, 100], pale)
	for k in 5:
		line([54 + 11 * k, 95 - k, 62 + 11 * k, 88 - 1.5 * k, 74 + 10 * k, 84 - 2 * k], 2, 2, Color("8290da"))
	# Une constellation : un petit poisson, évidemment.
	bolt([42, 60, 54, 52, 68, 54, 78, 62, 66, 68, 54, 66, 42, 60, 36, 52], 1.6, Color("8f9bf0"))
	bolt([42, 60, 35, 68], 1.6, Color("8f9bf0"))
	for one: Array in [[42, 60, 2], [54, 52, 2], [68, 54, 3], [78, 62, 2], [66, 68, 2], [54, 66, 1], [36, 52, 2], [35, 68, 2], [88, 48, 2], [98, 52, 1], [60, 43, 1], [90, 70, 1], [26, 62, 1], [80, 42, 1]]:
		star(one[0], one[1], one[2], Color("fff6b8"))
	solid([66, 82, 82, 82, 84, 96, 74, 108, 62, 108, 64, 96], dusk)
	on([68, 84, 76, 84, 75, 98, 67, 104], Color("7f74d6"))
	eye(105, 63, Color("38307a"))
	line([108, 77, 115, 76, 120, 71], 2.4, 2.4, DARK, false)
	# Son souffle : de la poussière d'étoiles.
	for one: Array in [[88, 26, 2], [80, 18, 2], [94, 14, 3], [104, 22, 2], [86, 8, 1], [108, 11, 1]]:
		oval(one[0] + 0.5, one[1] + 0.5, one[2] + 1.6, one[2] + 1.6, Color("ffd35e"), false)
		star(one[0], one[1], one[2], Color("fffbe0"))


func lapoisson() -> void:
	var fur := Color("f7ecdc")
	var shade := Color("dcc4b4")
	var scale := Color("ee8f6a")
	var deep := Color("c8604c")
	# La queue de poisson... avec un pompon.
	solid([30, 72, 18, 56, 6, 48, 4, 58, 11, 70, 5, 84, 6, 95, 20, 88, 32, 80], deep)
	on([28, 74, 16, 60, 9, 53, 16, 70, 10, 90, 20, 82], Color("ffb98a"))
	solid([40, 60, 48, 42, 58, 38, 62, 46, 70, 44, 76, 60], deep)
	on([48, 58, 52, 46, 57, 44, 60, 52, 67, 50, 70, 60], Color("ffb98a"))
	solid([26, 76, 40, 60, 62, 54, 84, 58, 94, 74, 86, 92, 64, 98, 42, 92], scale)
	on([28, 84, 50, 86, 80, 84, 96, 78, 96, 104, 28, 104], Color("ffd2a0"))
	for row in 4:
		for k in 5:
			var x := 38.0 + 10.0 * k + 5.0 * (row % 2)
			var y := 63.0 + 7.0 * row
			if x < 78.0:
				_fill(func(p): return absf(p.distance_to(Vector2(x, y)) - 5.0) < 0.9 and p.x < x, deep, true)
	solid([52, 86, 66, 86, 64, 100, 54, 107, 46, 102], deep)
	on([54, 88, 62, 88, 60, 98, 53, 102], Color("ffb98a"))
	# Les oreilles, couchées par la vitesse.
	for one: Array in [[96, 48, 84, 30, 64, 16, 50, 16, 54, 28, 70, 42, 84, 54], [104, 44, 98, 24, 84, 6, 72, 4, 72, 16, 82, 32, 92, 50]]:
		solid(one, fur)
	on([98, 42, 94, 26, 82, 11, 77, 10, 78, 17, 88, 32], Color("f2a0ac"))
	# La tête de lapin, et sa collerette de poils.
	solid([78, 60, 84, 46, 98, 40, 113, 46, 121, 60, 118, 74, 104, 82, 90, 84, 82, 90, 81, 80, 74, 78, 79, 70, 73, 66], fur)
	on([76, 76, 98, 78, 120, 70, 122, 92, 76, 92], shade)
	oval(110, 69, 9, 7, Color("fffaf0"))
	eye(102, 58)
	oval(95, 69, 4.6, 2.8, Color("ffb0b0"))
	oval(119, 62, 2.8, 2.2, Color("e0607c"), false)
	line([117, 66, 114, 71, 109, 71], 2.2, 2.2, DARK, false)
	solid([111, 72, 116, 71, 116, 78, 112, 78], Color("fffdf4"))
	line([98, 74, 90, 76], 1.4, 1.4, shade.darkened(0.3))
