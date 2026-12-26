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


## Une forme aux bords droits, sans l'arrondi de solid().
func _cut(flat: Array, tint: Color, held := false) -> void:
	var edge := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		edge.append(Vector2(flat[i], flat[i + 1]))
	_fill(func(p): return Geometry2D.is_point_in_polygon(p, edge), tint, held)


## Un flocon : trois traits croisés.
func _flake(x: float, y: float, big: float, tint: Color) -> void:
	for k in 3:
		var way := Vector2.from_angle(PI * k / 3.0 + PI / 2.0) * big
		bolt([x - way.x, y - way.y, x + way.x, y + way.y], 1.7, tint)


# --- La banquise ----------------------------------------------------------------------------

func morue_doudoune() -> void:
	var skin := Color("b9a878")
	var pale := Color("ece2bd")
	var coat := Color("e4583f")
	solid([30, 68, 18, 54, 6, 48, 9, 66, 6, 86, 19, 80, 32, 76], Color("8c7a50"))
	on([28, 70, 16, 60, 11, 54, 14, 66, 11, 80, 20, 74], skin)
	# Trois nageoires sur le dos, comme toutes les morues.
	for one: Array in [[34, 58, 38, 44, 50, 54], [54, 50, 60, 34, 74, 48], [82, 48, 90, 36, 98, 52]]:
		solid(one, Color("8c7a50"))
	solid([24, 72, 40, 56, 66, 48, 94, 50, 112, 60, 121, 70, 112, 82, 92, 90, 62, 92, 38, 84], skin)
	on([22, 80, 50, 84, 92, 80, 124, 72, 120, 96, 22, 100], pale)
	for one: Array in [[96, 56], [103, 60], [31, 70], [36, 64]]:
		oval(one[0], one[1], 2, 1.6, Color("8c7a50"))
	# La doudoune, en boudins.
	solid([40, 50, 56, 43, 78, 42, 90, 46, 92, 70, 88, 94, 66, 97, 44, 90, 37, 70], coat)
	for x: float in [48, 60, 72, 84]:
		line([x, 40, x + 4, 68, x - 1, 98], 2.2, 2.2, Color("a8332c"))
		line([x - 7, 50, x - 4, 56], 3, 2.4, Color("ff8d6c"))
	# Le col en fausse fourrure, et la fermeture.
	for k in 6:
		oval(91 + 2.5 * sin(k * 0.8), 48 + 8.6 * k, 6.4, 6.2, Color("fff2da"), false)
	for k in 5:
		oval(90 + 2 * sin(k), 52 + 8.6 * k, 2.6, 2.4, Color("dcc9a4"))
	solid([58, 78, 72, 76, 74, 90, 64, 100, 54, 94], Color("a8332c"))
	on([60, 80, 70, 79, 70, 89, 63, 95], coat)
	eye(106, 64)
	line([112, 78, 117, 78, 120, 74], 2.4, 2.2, DARK, false)
	line([110, 84, 112, 90, 109, 95], 2.6, 2, Color("8c7a50"), false)


func hareng_glacon() -> void:
	# La queue dépasse : le glaçon était trop petit.
	solid([28, 66, 14, 54, 4, 50, 8, 64, 5, 80, 16, 76, 30, 72], Color("5b7fa6"))
	on([26, 67, 14, 60, 10, 56, 13, 65, 10, 74, 18, 70], Color("8fb4d4"))
	_cut([26, 36, 44, 20, 114, 20, 119, 25, 119, 86, 102, 104, 30, 104, 26, 100], ICE)
	# Le dessus et le côté du cube.
	_cut([26, 36, 44, 20, 119, 20, 101, 37], SNOW, true)
	_cut([101, 37, 119, 20, 119, 86, 101, 104], Color("8cc4e2"), true)
	# Le hareng, pris dedans.
	on([26, 68, 36, 58, 56, 52, 78, 54, 94, 66, 88, 78, 64, 84, 40, 80], Color("6f9cc4"))
	on([26, 72, 50, 74, 94, 68, 92, 90, 26, 90], Color("d9eef8"))
	on([52, 52, 60, 44, 70, 53], Color("5b7fa6"))
	on([56, 84, 62, 92, 70, 82], Color("5b7fa6"))
	line([36, 66, 56, 62, 76, 64], 1.8, 1.8, Color("4d7098"))
	oval(82, 64, 5.4, 5.8, Color("fff8ea"))
	oval(83, 64, 3.0, 3.6, DARK)
	oval(82, 62, 1.3, 1.3, Color.WHITE)
	line([84, 76, 88, 74, 91, 75], 2.2, 2.2, DARK)
	# Reflets et bulles d'air.
	line([32, 46, 32, 60], 3.4, 3.4, Color.WHITE)
	line([39, 44, 39, 50], 3, 3, Color.WHITE)
	line([90, 98, 76, 98], 3, 3, Color.WHITE)
	for one: Array in [[48, 92, 2.4], [40, 96, 1.6], [84, 46, 2], [90, 50, 1.4]]:
		oval(one[0], one[1], one[2], one[2], Color.WHITE)


func truite_flocon() -> void:
	var lilac := Color("9fb4e8")
	var deep := Color("6478c0")
	solid([30, 66, 16, 52, 5, 46, 10, 66, 5, 86, 18, 80, 32, 74], deep)
	on([28, 68, 15, 58, 11, 53, 15, 66, 11, 79, 20, 73], lilac)
	solid([52, 52, 56, 34, 74, 40, 80, 52], deep)
	on([57, 52, 60, 40, 71, 44, 74, 52], lilac)
	solid([34, 58, 36, 48, 44, 54], deep)
	solid([24, 70, 42, 54, 70, 46, 98, 50, 118, 64, 116, 74, 96, 86, 66, 90, 40, 82], lilac)
	on([24, 50, 70, 44, 120, 52, 118, 62, 90, 55, 60, 54, 30, 66], deep)
	on([24, 80, 60, 80, 122, 72, 120, 98, 24, 98], SNOW)
	line([32, 71, 62, 68, 96, 66], 3, 5, Color("f0a0c4"))
	_flake(56, 60, 5, SNOW)
	_flake(74, 57, 6, SNOW)
	_flake(42, 66, 4, SNOW)
	_flake(88, 60, 3.6, SNOW)
	solid([60, 82, 74, 82, 74, 94, 64, 102, 56, 96], deep)
	on([62, 84, 70, 84, 70, 92, 63, 97], lilac)
	line([92, 56, 88, 68, 93, 80], 2, 2, deep)
	eye(104, 62)
	oval(98, 72, 3.6, 2.2, Color("ffb3cc"))
	line([107, 77, 113, 76, 117, 72], 2.4, 2.2, DARK, false)


func crabe_moufle() -> void:
	var shell := Color("8ec3e0")
	var deep := Color("4f88b4")
	var wool := Color("dc4a48")
	for k: float in [-1.0, 1.0]:
		for one: Array in [[24, 74, 40, 72, 48, 84], [24, 80, 38, 84, 44, 98], [20, 84, 30, 94, 32, 108]]:
			line([64 + k * one[0], one[1], 64 + k * one[2], one[3], 64 + k * one[4], one[5]], 7, 4, deep, false)
		line([64 + k * 24, 66, 64 + k * 40, 58, 64 + k * 42, 46], 8, 8, deep, false)
	# Deux moufles tricotées, avec leur revers.
	for k: float in [-1.0, 1.0]:
		var x := 64 + k * 42
		solid([x - 13, 42, x - 15, 24, x - 6, 12, x + 7, 13, x + 14, 26, x + 12, 42], wool)
		solid([x - k * 11, 38, x - k * 22, 32, x - k * 24, 22, x - k * 17, 20, x - k * 10, 28], wool)
		bolt([x - 9, 28, x - 4, 23, x + 1, 28, x + 6, 23, x + 11, 28], 2.4, SNOW)
		solid([x - 14, 38, x + 13, 38, x + 13, 47, x - 14, 47], SNOW)
		for d: float in [-8, -1, 6]:
			line([x + d, 38, x + d, 48], 1.6, 1.6, Color("c4d4e4"))
	solid([30, 76, 40, 60, 64, 54, 88, 60, 98, 76, 88, 94, 64, 100, 40, 94], shell)
	on([28, 84, 64, 90, 100, 84, 96, 106, 32, 106], SNOW)
	on([42, 62, 64, 56, 78, 60, 60, 63, 46, 70], Color("c4e6f6"))
	_flake(64, 66, 4.4, SNOW)
	eye(54, 74)
	eye(73, 74)
	line([58, 85, 64, 88, 70, 85], 2.4, 2.4, DARK, false)
	oval(45, 83, 4, 2.4, Color("ffb3cc"))
	oval(83, 83, 4, 2.4, Color("ffb3cc"))


func poisson_manchot() -> void:
	var coat := Color("35405e")
	var light := Color("56658c")
	var beak := Color("ff9a3d")
	solid([28, 72, 16, 60, 5, 56, 10, 72, 4, 90, 18, 88, 32, 80], beak)
	on([26, 74, 15, 66, 11, 62, 15, 73, 11, 83, 19, 80], Color("ffc36b"))
	solid([24, 76, 38, 56, 60, 42, 84, 36, 106, 42, 114, 58, 108, 76, 88, 92, 60, 97, 36, 90], coat)
	on([24, 90, 46, 76, 72, 74, 86, 60, 100, 52, 116, 58, 116, 100, 30, 104], SNOW)
	on([52, 46, 82, 38, 100, 43, 78, 44, 56, 54], light)
	# L'aile, levée pour garder l'équilibre.
	solid([56, 66, 72, 64, 66, 78, 48, 92, 34, 104, 34, 92, 44, 76], coat)
	on([58, 69, 66, 68, 58, 78, 42, 93, 46, 80], light)
	for one: Array in [[70, 94, 66, 104, 76, 107, 82, 101], [84, 90, 84, 100, 94, 101, 97, 94]]:
		solid(one, beak)
	# Le bec, puis une écharpe tricotée par quelqu'un qui l'aime.
	solid([106, 54, 116, 53, 125, 60, 116, 67, 107, 66], beak)
	on([106, 61, 126, 61, 116, 69, 106, 68], Color("d8702a"))
	solid([78, 82, 88, 74, 104, 68, 110, 74, 102, 84, 86, 91], Color("57b894"))
	for x: float in [84, 92, 100]:
		line([x, 74, x + 3, 88], 2, 2, Color("e9fff2"))
	solid([80, 84, 90, 88, 86, 104, 88, 113, 76, 111, 76, 98], Color("57b894"))
	on([74, 103, 90, 105, 90, 108, 74, 106], Color("e9fff2"))
	eye(99, 55)
	oval(91, 65, 4, 2.4, Color("ffb3cc"))


func meduse_aurore() -> void:
	# Des rideaux de lumière, comme dans le ciel du nord.
	for one: Array in [[38, 62, 28, 84, 36, 100, 24, 120, "5be0b0"], [52, 64, 46, 88, 54, 104, 46, 124, "6fd0ee"], [66, 64, 66, 86, 60, 104, 66, 125, "a98cf2"], [80, 64, 86, 86, 78, 104, 86, 123, "f08ad0"], [92, 60, 100, 82, 94, 100, 106, 116, "5be0b0"]]:
		var tint := Color(one[8])
		line(one.slice(0, 8), 13, 6, tint, false)
		line([one[0] - 2, one[1], one[2] - 2, one[3], one[4] - 2, one[5], one[6], one[7] - 4], 4, 2, tint.lightened(0.5))
	solid([24, 62, 24, 40, 38, 20, 64, 12, 90, 20, 104, 40, 104, 62, 94, 70, 84, 64, 74, 71, 64, 65, 54, 71, 44, 64, 34, 70], Color("4a57b8"))
	on([28, 58, 34, 38, 52, 24, 74, 22, 92, 36, 98, 58, 80, 60, 64, 58, 46, 60], Color("5f7de0"))
	on([28, 50, 44, 36, 62, 40, 80, 30, 98, 38, 101, 50, 82, 44, 64, 52, 46, 47, 30, 60], Color("5be0b0"))
	on([36, 48, 48, 41, 62, 45, 80, 36, 94, 40, 82, 40, 64, 49, 46, 44], Color("c4ffe0"))
	line([36, 34, 44, 24, 54, 19], 4, 3, Color("c9d6ff"))
	for one: Array in [[62, 24, 2], [76, 26, 1], [88, 34, 1], [50, 30, 1]]:
		star(one[0], one[1], one[2], Color("fff6b8"))
	eye(56, 59)
	eye(76, 59)
	line([63, 66, 66, 68, 70, 66], 2.2, 2.2, DARK, false)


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
