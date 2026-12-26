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
# Comme les poissons de l'équipe : leurs couleurs, peu de tons, de grands aplats nets qui suivent le corps, un
# contour régulier, un petit œil propre à chacun. Ni grain, ni motif tamponné, ni pixel perdu.


## Un bord entre la courbe et la ligne brisée : le trait de l'équipe a des angles.
func _bend(flat: Array) -> PackedVector2Array:
	var out := _curve(flat)
	for i in out.size():
		var from := i - i % 6
		out[i] = out[i].lerp(out[from].lerp(out[(from + 6) % out.size()], i % 6 / 6.0), 0.6)
	return out


## Une forme souple, à plat. « over » la cerne là où elle passe devant une autre.
func _form(flat: Array, tint: String, over := false) -> void:
	var edge := _bend(flat)
	_fill(func(p): return Geometry2D.is_point_in_polygon(p, edge), Color(tint), false)
	if over:
		_rim()


## Une ombre ou un reflet, seulement sur la dernière forme.
func _patch(flat: Array, tint: String) -> void:
	var edge := _bend(flat)
	_fill(func(p): return Geometry2D.is_point_in_polygon(p, edge), Color(tint), true)


## Une forme à pans droits ; « held » : seulement sur la dernière.
func _cut(flat: Array, tint: String, held := false) -> void:
	var edge := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		edge.append(Vector2(flat[i], flat[i + 1]))
	_fill(func(p): return Geometry2D.is_point_in_polygon(p, edge), Color(tint), held)


## Cerne la dernière forme, sans déborder du dessin.
func _rim() -> void:
	for y in range(1, SIDE - 1):
		for x in range(1, SIDE - 1):
			var n := y * SIDE + x
			if not mask[n] and image.get_pixel(x, y).a > 0.0 and [n - 1, n + 1, n - SIDE, n + SIDE].any(func(q): return mask[q]):
				image.set_pixel(x, y, ink)


## Des pixels posés un par un : « rows » se lit comme un dessin, une lettre par couleur.
func _dots(x: int, y: int, rows: Array, tints: Dictionary) -> void:
	for j in rows.size():
		for i in rows[j].length():
			if tints.has(rows[j][i]):
				image.set_pixel(x + i, y + j, Color(tints[rows[j][i]]))


## Le contour, où une seconde teinte prend le relais du côté de l'ombre, comme sur le poisson-lune.
func _hull(second: String, side: Vector2, from: float, zone := Rect2i(0, 0, SIDE, SIDE)) -> void:
	var before := image.duplicate() as Image
	_outline()
	for y in SIDE:
		for x in SIDE:
			if before.get_pixel(x, y).a == 0.0 and image.get_pixel(x, y).a > 0.0 and side.dot(Vector2(x, y)) >= from and zone.has_point(Vector2i(x, y)):
				image.set_pixel(x, y, Color(second))
	ink = Color.TRANSPARENT


func morue_doudoune() -> void:
	ink = Color("202e37")
	_form([33, 65, 25, 60, 17, 52, 9, 51, 12, 60, 14, 68, 11, 77, 9, 85, 18, 84, 27, 76, 34, 72], "557074")
	_patch([34, 70, 22, 69, 10, 70, 6, 90, 20, 88, 36, 75], "394a50")
	_form([31, 64, 34, 53, 38, 51, 43, 56, 47, 61], "557074")
	_form([51, 58, 54, 46, 58, 42, 63, 47, 68, 55], "557074")
	_form([73, 55, 77, 46, 81, 43, 85, 47, 89, 55], "557074")
	_form([36, 74, 37, 83, 41, 87, 46, 83, 51, 78], "394a50")
	_form([27, 66, 42, 61, 60, 56, 78, 53, 94, 54, 106, 58, 116, 65, 120, 71, 116, 76, 106, 80, 92, 83, 76, 84, 58, 82, 42, 77, 27, 72], "839a99")
	_patch([24, 72, 44, 72, 60, 74, 96, 76, 106, 73, 124, 73, 118, 90, 80, 92, 40, 86], "d5d6db")
	_dots(33, 64, [".....aa", "aa...aa", "aa"], {"a": "557074"})
	# La petite doudoune : quatre boudins qui se serrent.
	_form([47, 58, 52, 55, 60, 53, 66, 51, 74, 50, 80, 48, 88, 48, 93, 54, 95, 68, 93, 82, 88, 88, 80, 88, 75, 87, 67, 87, 63, 85, 56, 83, 50, 81, 46, 76, 44, 67], "d75e40", true)
	_patch([42, 69, 47, 74, 53, 76, 57, 71, 60, 79, 65, 80, 70, 73, 73, 79, 77, 80, 81, 74, 86, 80, 92, 78, 98, 72, 98, 94, 42, 90], "a83131")
	_patch([60, 56, 67, 53, 66, 58, 62, 61, 61, 67], "e97d45")
	_patch([82, 50, 90, 49, 91, 55, 86, 57, 84, 63], "e97d45")
	_patch([49, 60, 53, 57, 53, 60, 50, 63], "e97d45")
	for one: Array in [[59, 66, 63, 68], [71, 62, 74, 61], [77, 70, 81, 68], [83, 72, 87, 74]]:
		bolt(one, 1.3, Color("a83131"))
	for one: Array in [[56, 53, 58, 61, 58, 70, 55, 76, 56, 86], [68, 49, 70, 58, 70, 70, 67, 79, 68, 89], [79, 47, 82, 57, 82, 70, 79, 80, 80, 90]]:
		line(one, 2.4, 2.0, Color("631831"))
	# Le col en fourrure, bien chaud.
	_form([90, 50, 94, 46, 99, 48, 101, 53, 104, 57, 102, 62, 105, 67, 102, 72, 104, 78, 100, 82, 98, 87, 92, 88, 88, 83, 90, 76, 88, 70, 91, 63, 89, 56], "f1d3a8")
	_patch([84, 75, 94, 77, 99, 72, 108, 74, 104, 92, 86, 92], "d9b18a")
	# Un œil tout rond, la paupière un peu lourde.
	_dots(105, 61, [".aaaaa.", "aaaaaaa", "abbccba", "abbccba", "abbbbba", ".aaaaa."], {"a": "202e37", "b": "f1f6f0", "c": "121f37"})
	_dots(112, 73, [".....a", ".aaaa"], {"a": "202e37"})
	# Le contour prend la teinte de ce qu'il entoure.
	_hull("411c2d", Vector2.ZERO, 0.0, Rect2i(46, 50, 54, 78))


func hareng_glacon() -> void:
	ink = Color("313977")
	# Un morceau de banquise, ébréché et de travers.
	_cut([14, 49, 24, 37, 43, 35, 48, 31, 107, 30, 114, 38, 115, 84, 103, 97, 74, 96, 69, 99, 22, 97, 14, 88], "b1e4db")
	_cut([10, 49, 24, 28, 120, 26, 118, 38, 104, 44, 60, 45, 52, 48, 22, 48], "f1f6f0", true)
	_cut([104, 44, 118, 34, 120, 84, 101, 102, 100, 70], "67d0db", true)
	_cut([10, 89, 40, 87, 66, 90, 101, 87, 101, 102, 10, 104], "80dfcf", true)
	_cut([97, 45, 104, 44, 100, 70, 101, 98, 97, 98, 96, 70], "f1f6f0", true)
	# Dedans, un hareng tout à fait ordinaire, aux couleurs de la glace.
	_form([34, 67, 26, 61, 18, 56, 21, 66, 18, 78, 27, 74, 34, 71], "386d9b")
	_form([50, 60, 56, 53, 63, 54, 69, 58], "386d9b")
	_form([52, 76, 55, 83, 61, 82, 66, 77], "386d9b")
	_form([29, 67, 42, 61, 56, 57, 70, 56, 82, 59, 91, 65, 94, 69, 90, 74, 81, 79, 67, 81, 52, 79, 40, 75, 29, 71], "386d9b")
	_patch([32, 68, 44, 64, 58, 60, 70, 59, 81, 62, 88, 66, 90, 69, 87, 72, 80, 76, 67, 78, 52, 76, 41, 72], "4394b0")
	_patch([34, 69, 46, 67, 60, 66, 72, 67, 79, 69, 80, 76, 67, 79, 52, 76, 41, 73], "96a9c1")
	_patch([44, 73, 58, 73, 74, 74, 82, 74, 78, 82, 62, 82, 48, 78], "d5d6db")
	_dots(76, 63, ["aa.", ".aa", ".aa", ".aa", ".aa", ".aa", "aa."], {"a": "386d9b"})
	_dots(83, 64, ["bbb", "bab", "bbb"], {"a": "252956", "b": "f1f6f0"})
	_dots(88, 71, ["aaa"], {"a": "313977"})
	# La glace repasse devant : un reflet, et des bulles qui n'ont pas eu le temps de sortir.
	_cut([40, 51, 46, 51, 32, 84, 26, 84], "f1f6f0")
	_cut([50, 51, 52, 51, 38, 84, 36, 84], "f1f6f0")
	_dots(83, 49, ["....aa", "....aa", "", ".aa...", "a..a..", "a..a..", ".aa..."], {"a": "f1f6f0"})
	_hull("1c465a", Vector2(1, 1), 150.0)


func truite_flocon() -> void:
	ink = Color("252956")
	_form([33, 66, 25, 57, 15, 49, 13, 51, 18, 60, 15, 68, 18, 76, 13, 86, 16, 88, 26, 81, 33, 73], "b1e4db")
	_patch([34, 70, 24, 68, 14, 68, 10, 92, 26, 86, 36, 76], "67d0db")
	_form([46, 60, 49, 46, 52, 44, 56, 48, 60, 42, 64, 42, 67, 47, 72, 45, 75, 48, 78, 57], "b1e4db")
	_patch([44, 62, 50, 54, 62, 52, 74, 53, 82, 58, 70, 64], "67d0db")
	for one: Array in [[53, 47, 54, 55], [62, 45, 62, 54], [72, 48, 70, 55]]:
		bolt(one, 1.3, Color("4394b0"))
	for one: Array in [[18, 53, 25, 62], [16, 84, 24, 76]]:
		bolt(one, 1.3, Color("4394b0"))
	_form([51, 79, 50, 89, 54, 92, 60, 88, 66, 81], "67d0db")
	_form([29, 67, 43, 60, 60, 55, 78, 54, 92, 56, 103, 63, 104, 68, 99, 71, 101, 77, 92, 82, 76, 85, 56, 83, 42, 77, 29, 72], "96a9c1")
	_patch([26, 64, 44, 56, 62, 50, 80, 49, 96, 51, 110, 62, 106, 66, 92, 65, 70, 63, 50, 65, 28, 69], "6c81a1")
	_patch([26, 71, 44, 73, 62, 75, 90, 75, 110, 74, 104, 90, 60, 92, 28, 80], "f1f6f0")
	_dots(35, 66, ["............aaaaaa.......aaaaaaaaaa", ".....aaaaaaaaaaaaaaaa..aaaaaaaaaaaaaaaaaaa", "..aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "aaaaaaaaabbbbaaaaaaaaaaaaaaaaabbbaaaaaaaaaaaaa", "...bbbbbb....bbbaaaaabbbbbbbbb...bbbaaaaaabb", "................bbbbb..............bbbbbb"], {"a": "f098a4", "b": "ba7f97"})
	# La neige a déjà tenu, par paquets.
	_dots(43, 59, ["....aaa", "..aaaaaa", ".aaaa.bb", "aabb"], {"a": "f1f6f0", "b": "96a9c1"})
	_dots(58, 54, ["..aaaaaaa", "aaaaaaaaaaa", "aaabbaaaabb", ".bb...bb"], {"a": "f1f6f0", "b": "96a9c1"})
	_dots(76, 56, ["aaa", ".aaaa", "..bb"], {"a": "f1f6f0", "b": "96a9c1"})
	# Une petite nageoire, et l'ouïe.
	_form([81, 73, 75, 73, 69, 77, 66, 82, 71, 81, 73, 84, 80, 79], "6c81a1", true)
	line([88, 65, 90, 70, 88, 77], 2.0, 1.6, Color("405273"))
	# La langue dehors : le premier flocon de l'année, ça ne se rate pas.
	_form([94, 70, 101, 67, 107, 67, 104, 73, 100, 77, 95, 75], "8b232c")
	_form([96, 73, 103, 71, 111, 73, 114, 77, 110, 80, 103, 78, 97, 77], "f098a4")
	_patch([96, 77, 104, 76, 116, 78, 110, 84, 98, 80], "ba7f97")
	_dots(107, 61, ["....aa....", ".a..aa..a.", ".aa.aa.aa.", "...aaaa...", "aaaabbaaaa", "aaaabbaaaa", "...aaaa...", ".aa.aa.aa.", ".a..aa..a.", "....aa...."], {"a": "f1f6f0", "b": "67d0db"})
	# Un gros œil qui ne regarde que lui.
	oval(96, 59, 5.4, 5.4, ink, false)
	oval(96, 59, 4.2, 4.2, Color("f1f6f0"), false)
	_dots(97, 58, ["aaa", "aaa", "aaa"], {"a": "121f37"})
	_hull("313977", Vector2(-1, -0.5), -90.0)


func crabe_moufle() -> void:
	# Le crabe de l'équipe, à qui quelqu'un a tricoté des moufles. Beaucoup de moufles.
	ink = Color("411c2d")
	for tiny: Array in [[31, 79, -1.35, "d29038", "ffd45d", 1.05], [34, 91, -1.95, "44702d", "9db143", 0.9], [41, 102, 3.4, "a83131", "e97d45", 1.0],
			[97, 79, 1.3, "a83131", "d75e40", 0.95], [94, 91, 1.9, "386d9b", "5ec1c7", 1.05], [88, 102, 2.9, "ba7f97", "f098a4", 0.95]]:
		var turn := func(flat: Array) -> Array:
			var out := []
			for i in range(0, flat.size(), 2):
				var p: Vector2 = Vector2(flat[i], flat[i + 1]).rotated(tiny[2]) * tiny[5] + Vector2(tiny[0], tiny[1])
				out.append_array([p.x, p.y])
			return out
		_form(turn.call([-4, 2, -5, -5, -2, -9, 3, -9, 5, -5, 4, 2]), tiny[4])
		_patch(turn.call([1, 4, 2, -5, 1, -12, 9, -10, 8, 4]), tiny[3])
		_cut(turn.call([-5, 1, 5, 1, 5, 5, -5, 5]), "f1f6f0")
	# Les bras en l'air, comme pris sur le fait.
	_form([50, 79, 43, 72, 38, 66, 43, 64, 48, 69, 54, 75], "e97d45", true)
	_patch([50, 82, 42, 73, 36, 66, 40, 65, 46, 72, 54, 80], "af5d5d")
	_form([78, 79, 84, 73, 88, 67, 92, 69, 88, 75, 82, 82], "e97d45", true)
	_patch([80, 84, 87, 75, 91, 67, 96, 69, 90, 78, 84, 86], "af5d5d")
	# La rouge.
	_form([44, 64, 46, 56, 50, 53, 53, 56, 51, 61, 47, 66], "d75e40", true)
	_form([33, 65, 32, 55, 34, 49, 40, 46, 45, 49, 47, 55, 46, 65], "d75e40", true)
	_patch([32, 60, 38, 62, 48, 58, 48, 68, 32, 68], "a83131")
	_dots(35, 54, [".a...a...a", "a.a.a.a.a.", "...a...a.."], {"a": "f1d3a8"})
	_form([31, 64, 39, 63, 48, 64, 48, 69, 39, 70, 31, 69], "f1f6f0", true)
	_patch([30, 67, 40, 68, 50, 67, 50, 72, 30, 72], "bbc3d0")
	# La bleue, un peu plus grande : les pelotes n'étaient pas les mêmes.
	_form([84, 64, 81, 56, 77, 52, 74, 55, 75, 60, 80, 66], "4394b0", true)
	_form([81, 65, 81, 54, 84, 47, 90, 44, 95, 48, 97, 55, 96, 65], "4394b0", true)
	_patch([80, 59, 88, 62, 99, 57, 99, 68, 80, 68], "386d9b")
	_dots(86, 51, [".a.a.", "aaaaa", "aaaaa", ".aaa.", "..a.."], {"a": "f1f6f0"})
	_form([79, 64, 88, 63, 98, 65, 98, 70, 88, 69, 79, 70], "f1f6f0", true)
	_patch([78, 67, 88, 67, 100, 68, 100, 73, 78, 73], "bbc3d0")
	_hull("631831", Vector2(0, 1), 84.0)
	var team := Image.load_from_file("res://assets/textures/fish/crabe.png")
	team.convert(Image.FORMAT_RGBA8)
	# Ses pinces et ses yeux à lui restent au vestiaire.
	for y in range(37, 91):
		for x in range(27, 103):
			if (y >= 56 or x < 44 or x > 82) and image.get_pixel(x, y + 13).a == 0.0:
				image.set_pixel(x, y + 13, team.get_pixel(x, y))
	# Les yeux posés sur la carapace, chacun sur sa moufle.
	for one: Array in [[57, 71, 54, 68], [71, 71, 71, 68]]:
		oval(one[0], one[1], 5.2, 5.2, Color("411c2d"), false)
		oval(one[0], one[1], 3.9, 3.9, Color("f1f6f0"), false)
		_dots(one[2], one[3], ["aaa", "aaa", "aaa"], {"a": "202e37"})
	# Couché, tête vers la droite, comme la raie : en jeu, tous regardent de ce côté.
	image.rotate_90(CLOCKWISE)


func poisson_manchot() -> void:
	ink = Color("121f37")
	# Tête en avant, pattes en arrière, il glisse. Sur quoi, il ne sait pas.
	_form([36, 64, 26, 60, 16, 59, 14, 62, 18, 65, 12, 67, 12, 70, 18, 72, 26, 73, 36, 73], "e97d45")
	_form([36, 74, 26, 73, 17, 74, 15, 77, 19, 80, 14, 82, 15, 85, 24, 86, 36, 84], "d75e40", true)
	_form([25, 72, 30, 63, 42, 55, 58, 51, 74, 50, 84, 46, 92, 42, 101, 43, 108, 48, 111, 56, 109, 65, 102, 75, 92, 85, 76, 91, 58, 92, 42, 88, 30, 81], "2a2f4e", true)
	_patch([24, 66, 34, 56, 50, 48, 74, 45, 90, 38, 104, 40, 104, 46, 92, 48, 80, 54, 60, 56, 42, 61, 30, 70], "405273")
	# Le ventre bien rond.
	_patch([24, 77, 40, 78, 58, 79, 74, 77, 86, 71, 91, 63, 91, 55, 96, 50, 103, 51, 116, 56, 114, 70, 96, 92, 60, 98, 28, 88], "f1f6f0")
	_patch([26, 82, 44, 84, 62, 86, 78, 84, 92, 76, 103, 66, 116, 60, 112, 80, 90, 98, 50, 100], "bbc3d0")
	_patch([86, 69, 90, 62, 92, 60, 95, 63, 94, 69, 89, 74, 84, 75], "f8bf4e")
	# L'aile, bien collée.
	_patch([82, 58, 84, 66, 78, 73, 66, 76, 60, 80, 56, 77, 47, 79, 52, 75, 44, 74, 56, 68, 68, 62], "121f37")
	_patch([80, 57, 81, 65, 76, 70, 64, 73, 54, 74, 46, 74, 56, 67, 66, 61], "405273")
	_patch([78, 58, 78, 62, 70, 65, 60, 69, 66, 63], "6c81a1")
	_form([108, 55, 114, 55, 121, 59, 123, 62, 117, 64, 109, 64], "e97d45", true)
	_patch([106, 60, 116, 60, 126, 61, 120, 68, 106, 68], "d75e40")
	_dots(98, 53, [".aaa.", "abbaa", "abaaa", "aaaaa", ".aaa."], {"a": "121f37", "b": "f1f6f0"})
	_hull("252956", Vector2(0, 1), 76.0)


func meduse_aurore() -> void:
	ink = Color("252956")
	# Derrière, des filaments ; devant, deux bras tout en volants.
	for one: Array in [[32, 54, 27, 66, 31, 76, 26, 86, 28, 93], [41, 54, 39, 72, 33, 84, 36, 98, 31, 110], [90, 53, 94, 64, 90, 74, 97, 84, 101, 88], [80, 54, 84, 72, 91, 84, 88, 96, 93, 106]]:
		line(one, 4.5, 3.0, Color("4394b0"), false)
		on([0, 84, 128, 84, 128, 128, 0, 128], Color("ba7f97"))
	_form([64, 54, 78, 54, 81, 62, 76, 67, 81, 74, 75, 80, 79, 87, 72, 92, 75, 99, 69, 104, 70, 112, 65, 107, 67, 99, 62, 94, 67, 86, 63, 80, 68, 72, 63, 65], "4394b0", true)
	_patch([64, 52, 72, 54, 74, 62, 70, 68, 73, 75, 69, 81, 72, 88, 67, 93, 69, 100, 66, 110, 60, 96, 66, 86, 61, 80, 66, 72, 61, 64], "5ec1c7")
	_form([46, 54, 62, 54, 60, 63, 65, 70, 59, 77, 63, 85, 57, 91, 61, 100, 55, 106, 58, 114, 53, 121, 51, 112, 47, 106, 51, 98, 46, 91, 51, 83, 45, 76, 50, 69, 44, 62], "5ec1c7", true)
	_patch([44, 52, 55, 54, 53, 63, 57, 70, 52, 77, 56, 85, 51, 91, 55, 100, 51, 106, 53, 116, 48, 112, 45, 104, 50, 98, 44, 91, 50, 83, 43, 76, 49, 69, 42, 62], "a2efd2")
	# L'ombrelle, un ciel de nuit, un peu cabossée.
	_form([22, 49, 25, 37, 31, 28, 42, 19, 54, 14, 67, 15, 75, 18, 88, 24, 96, 34, 99, 47, 95, 55, 89, 51, 83, 57, 75, 53, 68, 60, 59, 55, 50, 61, 42, 54, 34, 58, 28, 53], "313977", true)
	_patch([18, 50, 30, 49, 48, 53, 66, 51, 82, 47, 104, 44, 100, 66, 20, 66], "252956")
	# Le rideau du fond, puis celui de devant : des rayons inégaux, un ourlet vif.
	_cut([36, 37, 38, 28, 41, 33, 45, 21, 49, 31, 53, 25, 56, 32, 61, 18, 65, 30, 69, 24, 72, 31, 78, 22, 81, 31, 86, 29, 88, 36, 72, 41, 52, 38], "ba7f97", true)
	_cut([36, 40, 39, 33, 42, 37, 46, 28, 50, 36, 54, 30, 57, 36, 62, 25, 66, 35, 70, 30, 73, 36, 78, 28, 82, 35, 86, 33, 88, 38, 84, 47, 62, 50, 40, 47], "4394b0", true)
	_cut([27, 48, 29, 38, 32, 42, 35, 35, 39, 42, 44, 38, 48, 45, 53, 34, 57, 45, 61, 40, 65, 46, 70, 34, 74, 42, 80, 36, 83, 40, 89, 33, 93, 44, 80, 46, 62, 52, 44, 50], "5ec1c7", true)
	line([27, 47, 35, 45, 45, 49, 55, 52, 64, 50, 74, 45, 84, 43, 93, 45], 3.6, 2.6, Color("a2efd2"))
	_dots(36, 25, ["a"], {"a": "f1f6f0"})
	_dots(54, 18, ["aa", "a"], {"a": "f1f6f0"})
	_dots(71, 20, ["a"], {"a": "f1f6f0"})
	_hull("1c465a", Vector2(0, 1), 70.0)
	_glow("5dffdb", 9.0)
	# Couchée, tête vers la droite, comme la raie : en jeu, tous regardent de ce côté.
	image.rotate_90(CLOCKWISE)


## Un halo autour du dessin, comme celui de la raie ectoplasme.
func _glow(tint: String, far: float) -> void:
	var before := image.duplicate() as Image
	var reach := ceili(far)
	for y in SIDE:
		for x in SIDE:
			if before.get_pixel(x, y).a > 0.0:
				continue
			var near := far
			for dy in range(maxi(-reach, -y), mini(reach + 1, SIDE - y)):
				for dx in range(maxi(-reach, -x), mini(reach + 1, SIDE - x)):
					if before.get_pixel(x + dx, y + dy).a > 0.0:
						near = minf(near, Vector2(dx, dy).length())
			if near < far:
				image.set_pixel(x, y, Color(Color(tint), 0.38 * pow(1.0 - near / far, 1.7)))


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
