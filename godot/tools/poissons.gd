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


## Un flocon : trois traits croisés.
func _flake(x: float, y: float, big: float, tint: Color) -> void:
	for k in 3:
		var way := Vector2.from_angle(PI * k / 3.0 + PI / 2.0) * big
		bolt([x - way.x, y - way.y, x + way.x, y + way.y], 1.7, tint)


# --- La banquise ----------------------------------------------------------------------------
# Comme les poissons de l'équipe : leurs couleurs à eux, cinq à neuf par dessin, des aplats anguleux, un contour
# teinté, un petit œil vide, et une seule idée idiote prise très au sérieux.

## Une forme aux bords droits, sans l'arrondi de solid() ; « over » : cernée là où elle passe devant une autre.
func _cut(flat: Array, tint: String, over := false) -> void:
	var edge := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		edge.append(Vector2(flat[i], flat[i + 1]))
	_fill(func(p): return Geometry2D.is_point_in_polygon(p, edge), Color(tint), false)
	if over:
		_rim()


## La même, seulement sur la dernière forme posée.
func _face(flat: Array, tint: String) -> void:
	var shape := mask
	mask = shape.duplicate()
	var edge := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		edge.append(Vector2(flat[i], flat[i + 1]))
	_fill(func(p): return Geometry2D.is_point_in_polygon(p, edge), Color(tint), true)
	mask = shape


## Cerne la dernière forme, sans déborder du dessin.
func _rim() -> void:
	for y in range(1, SIDE - 1):
		for x in range(1, SIDE - 1):
			var n := y * SIDE + x
			if not mask[n] and image.get_pixel(x, y).a > 0.0 and [n - 1, n + 1, n - SIDE, n + SIDE, n - SIDE - 1, n - SIDE + 1, n + SIDE - 1, n + SIDE + 1].any(func(q): return mask[q]):
				image.set_pixel(x, y, ink)


## Un œil rond et vide, avec sa petite pupille.
func _stare(x: float, y: float, big: float, dx := 0.0, dy := 0.0) -> void:
	oval(x, y, big + 1.4, big + 1.4, ink, false)
	oval(x, y, big, big, Color("f1f6f0"), false)
	oval(x + dx, y + dy, 1.6, 1.6, Color("121f37"), false)


## Un flocon de quelques pixels.
func _speck(x: int, y: int, tint: String, big := 2) -> void:
	for k in range(-big, big + 1):
		for at: Vector2i in [Vector2i(k, 0), Vector2i(0, k)] + ([Vector2i(k, k), Vector2i(k, -k)] if absi(k) < big else []):
			image.set_pixel(x + at.x, y + at.y, Color(tint))


func morue_doudoune() -> void:
	ink = Color("202e37")
	# La queue, et les nageoires qui passent par les fentes.
	_cut([12, 45, 20, 47, 33, 61, 33, 73, 21, 86, 12, 89, 16, 77, 17, 67, 16, 56], "557074")
	for one: Array in [[29, 64, 18, 51], [29, 67, 20, 67], [29, 70, 18, 83]]:
		bolt(one, 1.4, Color("394a50"))
	_cut([44, 48, 43, 37, 48, 34, 57, 46], "557074")
	_cut([60, 44, 60, 30, 66, 27, 76, 43], "557074")
	_cut([27, 63, 40, 58, 40, 77, 27, 71], "839a99")
	# La doudoune : quatre boudins, et la capuche.
	var at := 36
	for tall: int in [18, 24, 27, 27]:
		var x := at
		_cut([x, 68 - tall + 5, x + 3, 68 - tall, x + 10, 68 - tall, x + 13, 68 - tall + 5, x + 15, 68, x + 13, 68 + tall - 5, x + 10, 68 + tall, x + 3, 68 + tall, x, 68 + tall - 5, x + 2, 68], "d75e40", true)
		_face([x, 78, x + 16, 74, x + 16, 100, x, 100], "a83131")
		_face([x + 4, 68 - tall + 3, x + 8, 68 - tall + 3, x + 11, 68 - tall + 12, x + 8, 68 - tall + 12], "e97d45")
		at += 12
	_cut([84, 44, 90, 37, 101, 38, 109, 48, 111, 66, 107, 84, 99, 94, 88, 94, 83, 86, 81, 66], "d75e40", true)
	_face([82, 82, 112, 74, 112, 98, 82, 98], "a83131")
	_face([89, 41, 96, 41, 92, 54, 87, 56], "e97d45")
	# Le bras, et la nageoire dans la poche.
	_cut([70, 60, 79, 62, 80, 71, 72, 82, 60, 84, 58, 75, 65, 71], "d75e40", true)
	_face([58, 80, 72, 76, 80, 68, 80, 86, 58, 88], "a83131")
	bolt([57, 73, 59, 87], 2.6, ink)
	mask.fill(1)
	bolt([57, 73, 59, 87], 2.6, ink)
	# Le visage, au fond de la capuche serrée : on ne voit que ce qui a froid.
	_cut([101, 47, 105, 43, 109, 47, 114, 46, 115, 52, 119, 55, 117, 60, 121, 66, 117, 71, 119, 77, 114, 80, 113, 86, 107, 85, 103, 88, 100, 83, 97, 78, 99, 72, 96, 66, 99, 60, 97, 54], "f1d3a8", true)
	_face([96, 74, 122, 72, 122, 90, 96, 90], "d9b18a")
	_cut([105, 53, 113, 54, 121, 62, 124, 68, 121, 74, 112, 79, 105, 78, 103, 66], "839a99", true)
	_face([102, 72, 126, 69, 126, 82, 102, 82], "bbc3d0")
	_stare(110, 62, 3.6, 1, 1)
	# La paupière de quelqu'un qu'on a réveillé.
	_cut([106, 57, 114, 57, 114, 62, 106, 61], "557074")
	_cut([115, 71, 125, 69, 125, 72, 116, 74], "202e37")
	# La goutte au nez, gelée.
	_cut([121, 74, 125, 74, 123, 83], "67d0db")
	# Les cordons de la capuche.
	for one: Array in [[101, 86, 98, 97], [107, 87, 107, 101]]:
		mask.fill(1)
		bolt(one, 1.8, Color("f1f6f0"))
		oval(one[2], one[3], 2, 2.4, Color("f8bf4e"))


func hareng_glacon() -> void:
	ink = Color("252956")
	# Dehors, la queue : le glaçon était trop petit.
	_cut([32, 63, 20, 56, 11, 46, 8, 49, 13, 62, 13, 70, 7, 84, 11, 86, 21, 78, 32, 72], "405273")
	_face([32, 66, 20, 63, 13, 54, 16, 66, 12, 80, 22, 72, 32, 70], "6c81a1")
	# Et la bouche, qui n'a rien demandé.
	_cut([92, 58, 102, 60, 109, 65, 110, 78, 100, 82, 92, 82], "6c81a1")
	_face([90, 71, 112, 70, 112, 84, 90, 84], "d5d6db")
	_cut([106, 62, 112, 61, 116, 65, 113, 69, 116, 73, 112, 78, 106, 76, 108, 69], "f098a4", true)
	bolt([108, 69, 114, 69], 1.8, Color("8a3d53"))
	# Le glaçon.
	_cut([28, 43, 41, 29, 97, 29, 99, 31, 99, 85, 86, 99, 30, 99, 28, 97], "b1e4db", true)
	_face([28, 43, 41, 29, 98, 29, 85, 43], "f1f6f0")
	_face([85, 43, 99, 29, 99, 86, 85, 100], "5ec1c7")
	# Dedans, le reste du hareng, pâli par la glace.
	_face([28, 64, 40, 56, 54, 51, 70, 52, 85, 58, 85, 82, 70, 87, 52, 86, 38, 79, 28, 71], "4394b0")
	_face([28, 66, 41, 58, 54, 53, 70, 54, 85, 60, 85, 80, 70, 85, 52, 84, 39, 77, 28, 69], "67d0db")
	_face([32, 70, 50, 72, 85, 72, 85, 80, 70, 85, 52, 84, 39, 77], "a2efd2")
	_face([85, 58, 99, 56, 99, 80, 85, 83], "4394b0")
	_face([85, 72, 99, 70, 99, 78, 85, 81], "67d0db")
	_face([50, 53, 56, 46, 63, 48, 67, 54], "4394b0")
	_face([52, 74, 60, 74, 56, 82, 48, 82], "4394b0")
	oval(76, 63, 6.4, 6.4, Color("4394b0"), false)
	oval(76, 63, 5, 5, Color("f1f6f0"), false)
	oval(77, 63, 1.5, 1.5, Color("252956"), false)
	# Les reflets passent devant lui : c'est bien de la glace.
	for one: Array in [[50, 43, 57, 43, 35, 87, 28, 87], [61, 43, 64, 43, 38, 95, 35, 95], [92, 40, 95, 37, 95, 68, 92, 71]]:
		_cut(one, "f1f6f0")
	for one: Array in [[28, 42, 86, 42, 86, 44, 28, 44], [84, 43, 86, 43, 86, 99, 84, 99]]:
		_cut(one, "f1f6f0")
	_cut([80, 92, 82, 92, 82, 94, 80, 94], "f1f6f0")
	_cut([72, 89, 75, 89, 75, 92, 72, 92], "f1f6f0")


func truite_flocon() -> void:
	ink = Color("252956")
	# La queue et les nageoires sont en glace, taillées à la va-vite.
	_cut([32, 64, 24, 55, 20, 43, 15, 49, 9, 45, 12, 56, 5, 60, 13, 67, 5, 75, 12, 78, 9, 89, 16, 84, 21, 90, 25, 78, 32, 72], "b1e4db")
	for one: Array in [[30, 66, 16, 53], [30, 68, 12, 67], [30, 70, 16, 81]]:
		bolt(one, 1.6, Color("67d0db"))
	_cut([48, 55, 45, 42, 52, 45, 56, 34, 62, 43, 69, 36, 71, 46, 79, 43, 77, 54], "b1e4db")
	for one: Array in [[53, 53, 50, 47], [60, 52, 58, 41], [68, 52, 68, 43]]:
		bolt(one, 1.6, Color("67d0db"))
	_cut([48, 79, 42, 92, 50, 90, 54, 96, 60, 82], "b1e4db")
	bolt([54, 82, 51, 90], 1.6, Color("67d0db"))
	# Le corps.
	_cut([28, 65, 42, 57, 58, 51, 78, 50, 92, 54, 104, 62, 104, 72, 94, 80, 76, 84, 56, 83, 41, 77, 28, 71], "96a9c1")
	_face([28, 60, 58, 48, 80, 47, 106, 58, 106, 64, 80, 58, 56, 60, 28, 68], "6c81a1")
	_face([28, 72, 44, 74, 70, 76, 106, 72, 106, 86, 28, 86], "f1f6f0")
	_face([33, 67, 60, 66, 88, 65, 88, 70, 60, 71, 33, 70], "f098a4")
	for one: Array in [[44, 60], [55, 56], [66, 54], [77, 56], [50, 68], [71, 68]]:
		_speck(one[0], one[1], "f1f6f0")
	bolt([88, 55, 85, 66, 88, 79], 1.6, Color("6c81a1"))
	# La bouche grande ouverte : le premier flocon de l'année, ça ne se rate pas.
	_cut([93, 68, 106, 62, 107, 66, 105, 76, 97, 80], "8b232c", true)
	_cut([92, 58, 101, 57, 106, 61, 104, 65, 97, 68, 91, 67], "6c81a1", true)
	_cut([92, 74, 98, 79, 107, 77, 106, 82, 97, 85, 89, 81], "bbc3d0", true)
	_cut([98, 72, 106, 71, 114, 74, 119, 74, 120, 79, 113, 81, 106, 77, 100, 78], "f098a4", true)
	bolt([103, 74.4, 113, 77.4], 1.4, Color("ba7f97"))
	# Il louche dessus.
	_stare(99, 53, 4.6, 2.2, 2.2)
	_stare(90, 55, 5, 2.6, 2.4)
	for k in 3:
		var way := Vector2.from_angle(PI * k / 3.0 + PI / 2.0) * 7.0
		_cut([114 - way.x - way.y * 0.17, 61 - way.y + way.x * 0.17, 114 + way.x - way.y * 0.17, 61 + way.y + way.x * 0.17, 114 + way.x + way.y * 0.17, 61 + way.y - way.x * 0.17, 114 - way.x + way.y * 0.17, 61 - way.y - way.x * 0.17], "f1f6f0")


func crabe_moufle() -> void:
	# Le crabe de l'équipe, à qui quelqu'un a tricoté des moufles. Beaucoup de moufles.
	ink = Color("411c2d")
	for tiny: Array in [[30, 80, -1.35, "f8bf4e", "ffd45d"], [35, 90, -1.9, "819936", "c0cb52"], [40, 101, 3.4, "d75e40", "e97d45"],
			[98, 79, 1.35, "d75e40", "e97d45"], [93, 90, 1.95, "4394b0", "5ec1c7"], [89, 102, 2.9, "ba7f97", "f098a4"]]:
		var turn := func(flat: Array) -> Array:
			var out := []
			for i in range(0, flat.size(), 2):
				var p := Vector2(flat[i], flat[i + 1]).rotated(tiny[2]) + Vector2(tiny[0], tiny[1])
				out.append_array([p.x, p.y])
			return out
		_cut(turn.call([-4, 2, -4, -6, -1, -9, 3, -8, 5, -4, 4, 2]), tiny[3])
		_face(turn.call([-3, 0, -3, -6, 0, -8, 0, 0]), tiny[4])
		_cut(turn.call([-5, 1, 5, 1, 5, 5, -5, 5]), "f1f6f0")
	# Les bras en l'air, comme pris sur le fait.
	for k: int in [-1, 1]:
		_cut([64 + k * 14, 70, 64 + k * 21, 64, 64 + k * 22, 52, 64 + k * 30, 52, 64 + k * 29, 67, 64 + k * 19, 76], "e97d45", true)
		_face([64 + k * 26, 50, 64 + k * 32, 50, 64 + k * 30, 70, 64 + k * 18, 78, 64 + k * 16, 74, 64 + k * 25, 65], "af5d5d")
	for one: Array in [[-1, "d75e40", "a83131", "e97d45"], [1, "386d9b", "2a2f4e", "4394b0"]]:
		var k: int = one[0]
		var x := 64 + k * 27
		_cut([x - k * 7, 44, x - k * 9, 32, x - k * 15, 27, x - k * 19, 30, x - k * 18, 37, x - k * 12, 46], one[1], true)
		_cut([x - k * 11, 46, x - k * 12, 28, x - k * 8, 18, x, 14, x + k * 8, 16, x + k * 13, 25, x + k * 13, 46], one[1], true)
		_face([x + k * 7, 12, x + k * 16, 12, x + k * 16, 48, x + k * 4, 48, x + k * 9, 30], one[2])
		_face([x - k * 7, 21, x - k * 3, 17, x - k * 3, 22, x - k * 7, 28], one[3])
		for d in range(-12, 12, 6):
			_face([x + d, 38, x + d + 3, 34, x + d + 6, 38, x + d + 6, 40, x + d + 3, 36, x + d, 40], "f1f6f0")
		_cut([x - 14, 45, x + 14, 45, x + 15, 53, x - 15, 53], "f1f6f0", true)
		for d in range(-11, 14, 5):
			_face([x + d, 46, x + d + 1.6, 46, x + d + 1.6, 54, x + d, 54], "bbc3d0")
	for x: int in [56, 72]:
		_cut([x - 2, 72, x - 2, 62, x + 3, 62, x + 3, 72], "e97d45", true)
		_stare(x, 61, 4.2, -0.5 if x > 64 else 0.8, -1.4)
	_outline()
	var team := Image.load_from_file("res://assets/textures/fish/crabe.png")
	team.convert(Image.FORMAT_RGBA8)
	# Ses pinces et ses yeux à lui restent au vestiaire.
	for y in range(37, 91):
		for x in range(27, 103):
			if (y >= 56 or x < 44 or x > 82) and image.get_pixel(x, y + 13).a == 0.0:
				image.set_pixel(x, y + 13, team.get_pixel(x, y))
	ink = Color.TRANSPARENT


func poisson_manchot() -> void:
	ink = Color("121f37")
	# Les pattes en l'air, une aile aussi, le reste à plat ventre.
	for one: Array in [[28, 80, 18, 76, 14, 67, 9, 69, 10, 73, 4, 74, 7, 79, 4, 83, 12, 84, 20, 88], [32, 74, 24, 68, 22, 58, 17, 58, 16, 63, 11, 62, 12, 68, 9, 71, 17, 74, 26, 80]]:
		_cut(one, "e97d45", true)
	_face([26, 76, 19, 70, 18, 62, 22, 62, 28, 74], "f8bf4e")
	_cut([24, 84, 29, 73, 44, 64, 62, 60, 77, 60, 81, 49, 90, 42, 102, 43, 109, 51, 109, 63, 103, 71, 104, 84, 98, 96, 34, 96, 26, 92], "2a2f4e")
	_face([32, 74, 46, 66, 62, 62, 76, 62, 70, 68, 50, 72, 36, 82], "405273")
	_face([85, 48, 92, 44, 101, 45, 98, 48, 90, 49], "405273")
	_face([24, 90, 46, 90, 70, 86, 84, 78, 91, 66, 88, 54, 94, 50, 102, 51, 110, 50, 112, 98, 24, 98], "f1f6f0")
	_face([24, 93, 56, 92, 84, 88, 106, 78, 106, 98, 24, 98], "bbc3d0")
	_face([84, 60, 89, 56, 92, 66, 86, 76, 82, 74], "f8bf4e")
	_cut([68, 64, 60, 66, 48, 54, 39, 38, 41, 35, 47, 37, 61, 47, 71, 58], "2a2f4e", true)
	_face([64, 58, 50, 46, 44, 39, 48, 40, 62, 50], "405273")
	# Le bec, et l'œil de quelqu'un qui n'a pas prévu de freiner.
	_cut([106, 53, 115, 55, 122, 60, 114, 62, 106, 62], "e97d45", true)
	_face([104, 58, 124, 59, 124, 64, 104, 64], "d75e40")
	_stare(99, 55, 3.4, 0.6, 0)
	# La neige qu'il ramasse avec le menton.
	_cut([92, 98, 96, 88, 102, 84, 104, 77, 111, 76, 113, 82, 119, 84, 119, 91, 124, 94, 124, 98], "f1f6f0", true)
	_face([90, 94, 104, 92, 126, 93, 126, 100, 90, 100], "bbc3d0")
	_cut([14, 95, 24, 92, 40, 95, 92, 95, 92, 99, 14, 99], "d5d6db")


func meduse_aurore() -> void:
	ink = Color("121f37")
	# Ses bras : quatre rubans d'aurore, vifs d'un côté, éteints de l'autre.
	for one: Array in [[[40, 52, 32, 70, 43, 88, 33, 110], 11.0, -1], [[88, 52, 96, 70, 85, 88, 95, 110], 11.0, 1],
			[[72, 52, 80, 74, 67, 94, 74, 116], 12.0, 1], [[56, 52, 48, 74, 62, 94, 52, 120], 12.0, -1]]:
		_ribbon(one[0], one[1], one[2])
	# L'ombrelle est une boule à neige : la nuit, une aurore, et des sapins.
	_cut([24, 55, 25, 40, 33, 25, 47, 15, 64, 12, 81, 15, 95, 25, 103, 40, 104, 55, 96, 58, 88, 54, 80, 58, 72, 54, 64, 58, 56, 54, 48, 58, 40, 54, 32, 58], "252956", true)
	_face([30, 40, 38, 27, 51, 18, 64, 16, 80, 18, 72, 22, 54, 24, 42, 32, 36, 44], "313977")
	for k in 25:
		var x := 27 + 3 * k
		var hem := 41 + roundi(3.4 * sin(k * 0.62))
		var tall: int = [15, 11, 17, 12, 19, 14, 10, 16][k % 8] - absi(k - 12) / 3
		_face([x, hem, x + 3, hem, x + 3, hem - tall, x, hem - tall], "ba7f97")
		_face([x, hem, x + 3, hem, x + 3, hem - tall * 0.78, x, hem - tall * 0.78], "4394b0")
		_face([x, hem, x + 3, hem, x + 3, hem - tall * 0.5, x, hem - tall * 0.5], "5ec1c7")
		_face([x, hem, x + 3, hem, x + 3, hem - 4, x, hem - 4], "a2efd2")
	_face([22, 50, 44, 47, 66, 49, 86, 47, 106, 50, 106, 60, 22, 60], "121f37")
	for one: Array in [[36, 11], [43, 8], [58, 9], [79, 12], [87, 8], [94, 7]]:
		for step in 3:
			var y: float = 50 - one[1] + step * one[1] / 3.0
			_face([one[0], y - 1, one[0] + 2 + step, y + one[1] / 3.0 + 1, one[0] - 2 - step, y + one[1] / 3.0 + 1], "121f37")
	for one: Array in [[50, 20], [64, 18], [79, 21], [40, 28], [90, 27]]:
		_face([one[0], one[1], one[0] + 2, one[1], one[0] + 2, one[1] + 2, one[0], one[1] + 2], "f1f6f0")
	_face([28, 42, 31, 42, 36, 31, 34, 29, 30, 35], "96a9c1")


## Un ruban de quatre couleurs le long de ce trait, étalé à gauche (1) ou à droite (-1), qui s'affine en tombant.
func _ribbon(flat: Array, wide: float, side: int) -> void:
	var way := _curve(flat, false)
	mask.resize(SIDE * SIDE)
	mask.fill(0)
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
					along = float(i) / way.size()
					over = (way[i + 1] - way[i]).cross(p - q) * side
			var full := wide * (1.0 - 0.6 * along)
			if best < 1.0 or over > 0.0 and best < full:
				image.set_pixel(x, y, Color(["a2efd2", "5ec1c7", "4394b0", "ba7f97"][mini(int(best / full * 4.0), 3)] if over > 0.0 else "a2efd2"))
				mask[y * SIDE + x] = 1
	_rim()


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
