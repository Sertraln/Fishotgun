extends "res://tools/legendes.gd"
## Les poissons du volcan et de la banquise, et les trois boss (256 x 256), avec les outils de legendes.gd.
## À relancer puis réimporter : godot --headless --script res://tools/poissons.gd [-- un_poisson un_autre]

const LAVA := Color("ff7a2e")
const FLAME := Color("ffc23c")
const EMBER := Color("d8402a")
const ROCK := Color("4a3844")


func _initialize() -> void:
	var asked := OS.get_cmdline_user_args()
	var pick := func(names: Array) -> Array: return names.filter(func(one): return asked.is_empty() or one in asked)
	_draw_all(pick.call(["morue_doudoune", "hareng_glacon", "truite_flocon", "crabe_moufle", "poisson_manchot", "meduse_aurore",
		"guppy_braise", "raie_plancha", "murene_merguez", "hippocampe_soufre", "poisson_phenix", "calamar_fusee"]))
	SIDE = 256
	_draw_all(pick.call(["grand_surgele", "grand_surgele_dodo", "croque_magma", "croque_magma_armure", "croque_magma_mort", "carpe_doree", "carpe_doree_yeux", "carpe_simple", "don_brochet"]))
	quit()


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


## is_point_in_polygon se trompe parfois à hauteur d'un sommet : un point voisin doit être d'accord, sinon un troisième tranche.
func _within(p: Vector2, edge: PackedVector2Array) -> bool:
	var here := Geometry2D.is_point_in_polygon(p, edge)
	return here if here == Geometry2D.is_point_in_polygon(p + Vector2(0.013, 0.007), edge) else Geometry2D.is_point_in_polygon(p + Vector2(-0.011, 0.017), edge)


## Une forme souple, à plat. « over » la cerne là où elle passe devant une autre.
func _form(flat: Array, tint: String, over := false) -> void:
	var edge := _bend(flat)
	_fill(func(p): return _within(p, edge), Color(tint), false)
	if over:
		_rim()


## Une ombre ou un reflet, seulement sur la dernière forme.
func _patch(flat: Array, tint: String) -> void:
	var edge := _bend(flat)
	_fill(func(p): return _within(p, edge), Color(tint), true)


## Une forme à pans droits ; « held » : seulement sur la dernière.
func _cut(flat: Array, tint: String, held := false) -> void:
	var edge := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		edge.append(Vector2(flat[i], flat[i + 1]))
	_fill(func(p): return _within(p, edge), Color(tint), held)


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
	ink = Color("4d2b32")
	line([40, 66, 24, 68, 14, 58, 4, 62], 7, 3, Color("be772b"), false)
	# Ses deux ailes, saisies aller-retour.
	_form([113, 64, 101, 48, 88, 26, 74, 8, 64, 16, 54, 34, 42, 50, 34, 64, 42, 78, 54, 94, 64, 112, 74, 120, 88, 102, 101, 80], "be772b")
	_patch([109, 64, 98, 50, 86, 31, 74, 15, 67, 24, 59, 40, 48, 54, 41, 64, 48, 74, 59, 88, 67, 104, 74, 113, 86, 97, 98, 78], "d9b18a")
	for one: Array in [[45, 100, 57, 46], [55, 116, 74, 14], [67, 118, 86, 22], [80, 112, 94, 40], [92, 98, 101, 58]]:
		bolt(one, 4.4, Color("77453d"))
	_patch([113, 64, 100, 54, 76, 55, 52, 60, 45, 64, 52, 68, 76, 73, 100, 74], "d9b18a")
	_patch([108, 64, 96, 58, 76, 59, 58, 63, 76, 66, 96, 66], "f1d3a8")
	# Une rondelle de citron et un brin de persil : elle se présente bien.
	oval(62, 64, 9, 9, Color("d29038"))
	oval(62, 64, 7.6, 7.6, Color("ffd45d"))
	oval(62, 64, 5.4, 5.4, Color("f1f6f0"))
	for k in 3:
		var way := Vector2.from_angle(PI * k / 3.0 + 0.3) * 6.0
		bolt([62 - way.x, 64 - way.y, 62 + way.x, 64 + way.y], 1.4, Color("ffd45d"))
	_dots(72, 57, ["..aaa...", ".aabaa..", "aabaaaa.", ".aaaabaa", "...aaaa.", "....a..."], {"a": "819936", "b": "44702d"})
	for y: int in [54, 70]:
		_dots(95, y, [".bbb.", "bwwwb", "bwddb", "bwddb", ".bbb."], {"b": "4d2b32", "w": "f1f6f0", "d": "2a1721"})
	_dots(106, 61, ["a..", ".a.", "..a", "..a", "..a", ".a.", "a.."], {"a": "4d2b32"})
	_hull("371c28", Vector2(0, 1), 66.0)


func murene_merguez() -> void:
	ink = Color("371c28")
	var spine := [20, 101, 36, 106, 55, 99, 61, 82, 49, 68, 47, 52, 61, 42, 82, 44, 96, 47]
	# Nouée au bout, comme il faut.
	_form([20, 95, 11, 86, 5, 88, 8, 98, 2, 106, 7, 112, 14, 108, 22, 108], "d9b18a")
	_patch([22, 101, 12, 99, 2, 108, 8, 114, 24, 110], "af5d5d")
	# La moutarde lui fait une nageoire, d'un bout à l'autre, posée d'une main pas très sûre.
	line([30, 94, 27, 86, 33, 83, 38, 88, 43, 83, 41, 77, 34, 78, 30, 72, 34, 67, 29, 61, 31, 53, 37, 53, 35, 44, 38, 37, 45, 38, 46, 29, 53, 25, 58, 31, 64, 24, 70, 23, 73, 30, 81, 28, 88, 34], 9, 8, Color("f8bf4e"), false)
	line([30, 97, 28, 90, 34, 87, 39, 91, 45, 86, 43, 80, 36, 81, 33, 74, 37, 68, 32, 63, 34, 56, 40, 55, 38, 47, 41, 40, 48, 41, 49, 32, 54, 29, 58, 35, 65, 28, 70, 27, 73, 34, 81, 32, 88, 37], 3.4, 3, Color("d29038"))
	line(spine, 20, 26, Color("a83131"), false)
	_rim()
	line([22, 108, 37, 114, 60, 106, 69, 83, 56, 68, 56, 57, 65, 52, 84, 55], 3, 7, Color("631831"))
	line([20, 96, 35, 100, 48, 94], 2.4, 3.4, Color("d75e40"))
	line([44, 62, 44, 52, 50, 42, 62, 36, 76, 36], 3, 4.4, Color("d75e40"))
	# Bien marquée au grill.
	for one: Array in [[24, 111, 26, 103, 32, 97], [36, 116, 37, 107, 43, 98], [51, 109, 47, 102, 48, 95], [66, 98, 58, 95, 52, 90], [67, 80, 58, 81, 50, 85], [57, 64, 50, 67, 42, 67], [54, 57, 46, 54, 39, 56], [62, 53, 56, 48, 54, 40], [73, 54, 69, 46, 70, 36]]:
		line(one, 4.4, 1.6, Color("4d2b32"))
	# La tête, gueule ouverte : piquante de ce côté-là aussi.
	_form([84, 53, 98, 52, 112, 54, 121, 58, 119, 64, 108, 67, 94, 65, 82, 60], "a83131")
	_patch([82, 59, 98, 61, 122, 60, 118, 70, 90, 70], "631831")
	_form([94, 48, 118, 44, 116, 55, 98, 56], "2a1721")
	_form([78, 34, 90, 28, 104, 29, 118, 36, 125, 42, 121, 48, 108, 48, 96, 50, 82, 56], "a83131")
	_patch([80, 34, 91, 28, 105, 28, 118, 35, 108, 36, 94, 34, 84, 40], "d75e40")
	for one: Array in [[105, 47, 107, 53, 110, 47], [114, 46, 116, 53, 119, 46], [102, 56, 104, 50, 107, 56], [111, 57, 113, 51, 115, 57]]:
		_cut(one, "f1f6f0")
	_dots(96, 36, [".aaaaaa.", "aaaaaaaa", "abbbbbba", "abbcbba.", ".abbbba.", "..aaaa.."], {"a": "371c28", "b": "f8bf4e", "c": "2a1721"})
	_dots(119, 40, ["aa"], {"a": "371c28"})
	_hull("4d2b32", Vector2(-1, -0.4), -70.0)


func hippocampe_soufre() -> void:
	ink = Color("4d2b32")
	# La queue en crosse.
	line([64, 82, 76, 98, 72, 114, 56, 118, 46, 109, 51, 100, 59, 103], 19, 6, Color("d29038"), false)
	line([59, 84, 70, 98, 67, 110, 56, 113, 49, 108], 9, 3, Color("f8bf4e"))
	# La nageoire du dos.
	_form([48, 58, 38, 50, 30, 54, 33, 61, 25, 66, 32, 71, 29, 79, 38, 80, 46, 84], "be772b")
	for one: Array in [[46, 62, 34, 57], [45, 69, 31, 67], [45, 76, 34, 77]]:
		bolt(one, 1.6, Color("884b2b"))
	# Le corps, tout en anneaux.
	_form([56, 38, 74, 36, 84, 46, 88, 58, 85, 72, 77, 86, 66, 94, 53, 88, 45, 74, 46, 60, 52, 48], "f8bf4e", true)
	_patch([44, 60, 52, 46, 56, 58, 54, 74, 62, 90, 66, 98, 50, 92, 42, 76], "d29038")
	_patch([74, 46, 92, 46, 92, 74, 78, 90, 70, 90, 76, 72], "f1d3a8")
	for one: Array in [[45, 60, 60, 63, 74, 62, 90, 56], [44, 70, 60, 73, 74, 72, 90, 67], [48, 81, 62, 83, 73, 82, 86, 77]]:
		line(one, 2, 2, Color("be772b"))
	for one: Array in [[44, 57, 39, 52, 48, 50], [42, 73, 37, 71, 43, 67], [87, 60, 93, 58, 89, 54], [86, 72, 91, 71, 88, 66]]:
		_cut(one, "d29038")
	# La tête et sa petite trompette.
	_form([52, 40, 55, 26, 68, 19, 82, 21, 91, 30, 104, 33, 114, 32, 119, 37, 117, 45, 107, 46, 94, 46, 84, 53, 66, 54, 56, 49], "f8bf4e", true)
	_patch([52, 40, 56, 28, 60, 40, 72, 48, 92, 44, 108, 43, 120, 42, 118, 50, 94, 50, 82, 58, 60, 58], "d29038")
	_patch([112, 30, 122, 32, 120, 48, 112, 48, 114, 40], "be772b")
	# L'œuf pourri qui lui sert de couronne. Il croit que ça vient des autres.
	_form([50, 30, 47, 20, 50, 9, 59, 3, 70, 3, 79, 9, 82, 19, 77, 24, 73, 19, 68, 25, 62, 19, 57, 27], "f1f6f0", true)
	_patch([46, 26, 48, 12, 54, 6, 55, 16, 58, 28, 50, 34], "bbc3d0")
	_form([55, 24, 62, 20, 68, 25, 73, 20, 79, 23, 80, 30, 76, 31, 74, 27, 69, 29, 68, 37, 64, 38, 62, 29, 57, 30], "9db143")
	_patch([57, 25, 63, 22, 67, 27, 65, 31, 60, 28], "c0cb52")
	oval(80, 34, 5.6, 5.6, ink, false)
	oval(80, 34, 4.2, 4.2, Color("f1f6f0"), false)
	_dots(80, 33, ["aaa", "aaa", "aaa"], {"a": "2a1721"})
	_hull("371c28", Vector2(0, 1), 70.0)


func poisson_phenix() -> void:
	ink = Color("411c2d")
	# Trois plumes en feu pour la queue, chacune à sa façon.
	line([42, 68, 30, 58, 24, 46], 10, 7, Color("a83131"), false)
	_form([28, 52, 19, 46, 9, 36, 12, 34, 5, 20, 15, 24, 18, 12, 25, 26, 33, 24, 32, 40, 36, 50], "a83131")
	_patch([28, 50, 21, 42, 14, 34, 18, 32, 14, 24, 21, 29, 22, 22, 26, 34, 30, 34, 29, 44], "e97d45")
	_patch([27, 46, 22, 38, 20, 32, 24, 34, 27, 40], "ffd45d")
	_form([42, 70, 28, 68, 18, 60, 14, 66, 4, 66, 11, 72, 6, 80, 18, 78, 24, 82, 42, 80], "d75e40")
	_patch([40, 73, 28, 72, 20, 66, 16, 70, 19, 74, 28, 77, 40, 77], "f8bf4e")
	_form([44, 78, 34, 82, 28, 90, 18, 92, 22, 98, 10, 106, 22, 107, 20, 118, 30, 111, 38, 112, 38, 98, 46, 88], "8b232c")
	_patch([42, 82, 35, 88, 31, 95, 25, 97, 27, 101, 21, 105, 29, 105, 34, 104, 35, 95, 42, 87], "d75e40")
	line([35, 92, 31, 99, 28, 102], 3, 2, Color("f8bf4e"))
	# Le corps d'une carpe, le bec d'un aigle.
	_form([32, 72, 46, 60, 66, 53, 88, 51, 104, 55, 113, 62, 112, 73, 100, 83, 80, 90, 58, 90, 42, 82], "d75e40")
	_patch([30, 76, 48, 78, 70, 80, 92, 76, 116, 68, 110, 86, 80, 96, 44, 90], "f8bf4e")
	_patch([36, 80, 56, 86, 80, 86, 104, 78, 96, 92, 60, 98], "e97d45")
	for one: Array in [[45, 66], [51, 70], [58, 75], [93, 63], [89, 70]]:
		_dots(one[0], one[1], ["..aaa", ".a...", "a....", ".a..."], {"a": "a83131"})
	# L'aile de devant, grande ouverte : c'est elle qu'on voit arriver.
	_form([84, 71, 68, 71, 53, 61, 40, 45, 32, 29, 23, 15, 36, 21, 36, 7, 48, 20, 53, 3, 61, 21, 71, 8, 72, 28, 83, 20, 80, 38, 91, 36, 85, 50, 91, 62], "a83131")
	_patch([82, 67, 68, 66, 55, 56, 45, 42, 39, 28, 46, 32, 46, 22, 54, 32, 57, 18, 62, 32, 69, 24, 72, 40, 80, 31, 78, 46, 86, 44, 82, 56, 87, 64], "d75e40")
	_patch([82, 64, 70, 62, 59, 53, 52, 42, 60, 45, 62, 36, 67, 46, 72, 42, 74, 52, 80, 53], "e97d45")
	_patch([82, 62, 73, 59, 66, 52, 72, 53, 76, 58, 81, 58], "f8bf4e")
	# Sa huppe.
	_form([97, 58, 92, 47, 94, 35, 101, 45, 107, 30, 110, 45, 118, 38, 113, 61], "f8bf4e")
	_patch([97, 58, 96, 50, 102, 53, 106, 46, 109, 54, 113, 50, 112, 60], "e97d45")
	_form([109, 60, 117, 61, 124, 66, 125, 74, 120, 72, 109, 73], "ffd45d", true)
	_patch([108, 68, 118, 68, 127, 72, 124, 78, 108, 76], "d29038")
	_dots(98, 59, ["aaaaaaa..", ".aabbbaaa", ".abbccbba", ".abbccbba", "..abbbba.", "...aaaa.."], {"a": "411c2d", "b": "f1f6f0", "c": "2a1721"})
	_form([62, 86, 74, 86, 73, 96, 64, 104, 63, 98, 56, 101], "a83131", true)
	_patch([65, 87, 71, 87, 69, 94, 64, 98], "e97d45")
	_hull("631831", Vector2(-1, -0.5), -78.0)


func calamar_fusee() -> void:
	ink = Color("411c2d")
	# Le réacteur : du feu entre les bras.
	_form([44, 48, 30, 42, 18, 44, 22, 51, 7, 53, 15, 60, 2, 66, 15, 72, 8, 80, 22, 80, 20, 88, 34, 86, 44, 82], "d75e40")
	_patch([44, 53, 30, 49, 24, 55, 14, 58, 22, 63, 9, 67, 22, 72, 17, 78, 32, 79, 44, 77], "f8bf4e")
	_patch([44, 59, 32, 58, 22, 65, 32, 72, 44, 71], "f1f6f0")
	for one: Array in [[50, 47, 38, 36, 27, 32, 20, 21, 10, 22], [51, 54, 38, 48, 28, 42, 16, 40], [51, 76, 38, 82, 29, 90, 17, 90], [50, 83, 40, 94, 30, 98, 26, 110, 14, 111]]:
		line(one, 10, 4.6, Color("ba7f97"), false)
		_rim()
		var under: Array = one.duplicate()
		for i in range(1, under.size(), 2):
			under[i] += 3
		line(under, 5, 2.4, Color("8a3d53"))
	# Les ailerons, puis la fusée : la peinture est neuve, le reste moins.
	_form([66, 50, 64, 32, 70, 18, 80, 12, 82, 24, 92, 44], "a83131")
	_form([66, 80, 64, 98, 70, 112, 80, 118, 82, 106, 92, 86], "8b232c")
	_patch([70, 48, 69, 34, 77, 20, 78, 32, 84, 44], "d75e40")
	_form([46, 50, 60, 43, 80, 42, 98, 46, 112, 54, 125, 65, 112, 76, 98, 84, 80, 88, 60, 87, 46, 80], "f1f6f0", true)
	_patch([44, 74, 62, 78, 82, 78, 104, 74, 126, 66, 112, 90, 60, 94, 44, 86], "bbc3d0")
	_patch([99, 38, 130, 38, 130, 94, 99, 94, 102, 65], "d75e40")
	_patch([99, 76, 112, 72, 128, 65, 118, 92, 98, 94, 101, 80], "a83131")
	_patch([102, 48, 112, 55, 118, 61, 108, 58], "e97d45")
	# Son damier, comme sur les vraies.
	for one: Array in [[88, 40, 94, 40, 94, 50, 88, 50], [94, 50, 100, 50, 101, 60, 94, 60], [88, 60, 94, 60, 94, 70, 88, 70], [94, 70, 101, 70, 100, 80, 94, 80], [88, 80, 94, 80, 94, 92, 88, 92]]:
		_cut(one, "a83131", true)
	# La tête du calamar, coincée dedans.
	_form([44, 48, 56, 43, 63, 48, 66, 58, 66, 72, 62, 83, 54, 87, 44, 82, 40, 74, 39, 58], "ba7f97", true)
	_patch([38, 72, 52, 76, 68, 70, 64, 90, 44, 90], "8a3d53")
	_patch([46, 48, 55, 45, 60, 50, 54, 52, 46, 54], "f098a4")
	oval(54, 62, 7, 7, ink, false)
	oval(54, 62, 5.6, 5.6, Color("f1f6f0"), false)
	oval(56, 62, 2.6, 2.6, Color("2a1721"), false)
	_dots(50, 75, ["aaaa", "...a"], {"a": "411c2d"})
	# Le pilote, qui n'a pas de plan de vol.
	oval(77, 64, 9, 9, Color("6c81a1"), false)
	oval(77, 64, 7, 7, Color("67d0db"), false)
	_dots(72, 59, ["...aa", ".aa", "a"], {"a": "f1f6f0"})
	_dots(73, 63, ["..eee..", "eeeeeee", "edeeede", "eeeeeee", ".eeeee.", "..eee.."], {"e": "f8bf4e", "d": "2a1721"})
	_hull("4d2b32", Vector2(0, 1), 90.0)


# --- Les boss -------------------------------------------------------------------------------

## Le gardien de la banquise : un poisson cuirassé d'avant tout le monde, et l'iceberg qui a poussé dessus.
func grand_surgele() -> void:
	ink = Color("121f37")
	# La queue, une faux.
	_form([64, 146, 46, 126, 30, 96, 10, 58, 14, 92, 20, 122, 26, 146, 20, 168, 12, 192, 4, 224, 26, 204, 48, 180, 68, 166], "313977")
	_patch([62, 148, 44, 134, 30, 108, 18, 80, 24, 112, 32, 146, 26, 170, 14, 204, 30, 190, 48, 170, 64, 160], "386d9b")
	_patch([56, 150, 44, 142, 32, 122, 38, 148, 32, 170, 26, 184, 44, 168, 58, 160], "4394b0")
	# L'iceberg qu'il porte sur le dos : cinq pics, chacun ses facettes.
	for one: Array in [[66, 138, 30, 46, 84], [88, 126, 38, 74, 50], [176, 104, 30, 196, 56], [152, 108, 38, 164, 28], [118, 116, 50, 116, 5]]:
		var x: float = one[0]
		var y: float = one[1]
		var wide: float = one[2] / 2.0
		var top := Vector2(one[3], one[4])
		var tall := y - top.y
		_cut([x - wide, y, x - wide * 0.9, y - tall * 0.42, top.x - 3, top.y + 7, top.x + 2, top.y, top.x + 6, top.y + 9, x + wide * 1.05, y - tall * 0.36, x + wide, y], "b1e4db")
		_rim()
		_cut([top.x + 1, top.y, top.x + 8, top.y + 8, x + wide * 1.2, y - tall * 0.36, x + wide * 1.1, y, x + wide * 0.2, y, x + wide * 0.35, y - tall * 0.5], "5ec1c7", true)
		_cut([x + wide * 0.35, y - tall * 0.5, x + wide * 1.1, y - tall * 0.36, x + wide * 1.1, y, x + wide * 0.5, y], "4394b0", true)
		_cut([top.x - 4, top.y + 6, top.x + 1, top.y, x - wide * 0.1, y - tall * 0.46, x - wide * 0.95, y - tall * 0.3], "f1f6f0", true)
	# Le drapeau du dernier qui a essayé.
	line([74, 52, 73, 22], 2.4, 2.4, Color("884b2b"), false)
	_form([74, 22, 82, 25, 90, 22, 88, 28, 91, 34, 82, 35, 74, 33], "a83131")
	_patch([74, 29, 82, 31, 92, 29, 90, 38, 74, 36], "631831")
	# Le corps.
	_form([56, 158, 66, 136, 92, 118, 126, 106, 164, 100, 196, 102, 222, 114, 238, 134, 226, 160, 204, 172, 206, 190, 228, 200, 214, 220, 180, 230, 138, 228, 98, 214, 68, 190], "313977", true)
	_patch([54, 156, 70, 134, 96, 118, 130, 108, 160, 104, 150, 120, 118, 128, 90, 142, 68, 164], "252956")
	_patch([56, 170, 80, 182, 110, 190, 150, 192, 150, 240, 96, 226, 60, 200], "386d9b")
	_patch([62, 182, 88, 198, 116, 206, 160, 208, 170, 240, 100, 230], "bbc3d0")
	_patch([80, 202, 110, 214, 160, 218, 170, 240, 96, 230], "96a9c1")
	for one: Array in [[78, 160], [92, 150], [96, 170], [110, 142], [112, 162], [118, 180], [82, 178]]:
		_cut([one[0], one[1] - 5, one[0] + 7, one[1] - 1, one[0] + 8, one[1] + 5, one[0] + 2, one[1] + 3], "4394b0", true)
	# La nageoire, large comme une barque.
	_form([112, 200, 138, 196, 148, 204, 140, 224, 122, 246, 100, 254, 102, 240, 90, 244, 98, 222], "252956", true)
	_patch([116, 202, 136, 199, 143, 206, 134, 222, 118, 240, 110, 244, 112, 230, 102, 234, 106, 218], "313977")
	for one: Array in [[126, 204, 118, 236], [134, 204, 128, 226], [117, 206, 106, 230]]:
		bolt(one, 2.0, Color("4394b0"))
	# La gueule : du froid qui sort du fond.
	_form([176, 168, 196, 152, 220, 144, 238, 142, 230, 158, 224, 172, 226, 186, 236, 202, 214, 204, 192, 196], "252956")
	_patch([172, 168, 196, 156, 218, 152, 214, 172, 218, 194, 194, 194], "386d9b")
	_patch([172, 168, 194, 161, 208, 160, 205, 173, 208, 187, 190, 188], "5ec1c7")
	_patch([172, 169, 190, 166, 198, 167, 197, 178, 188, 182], "f1f6f0")
	# La cuirasse : la mâchoire du bas, la joue, l'épaule, puis le crâne par-dessus.
	_form([152, 186, 170, 184, 186, 192, 206, 200, 228, 200, 246, 194, 248, 206, 238, 220, 212, 232, 178, 234, 154, 224, 146, 204], "6c81a1", true)
	_patch([150, 188, 170, 187, 188, 196, 208, 204, 230, 203, 248, 196, 246, 204, 226, 212, 200, 213, 172, 206, 150, 202], "96a9c1")
	_patch([150, 214, 176, 224, 212, 224, 244, 212, 236, 236, 176, 240], "405273")
	_form([128, 126, 148, 118, 160, 130, 162, 156, 158, 184, 162, 210, 150, 222, 134, 214, 124, 190, 120, 158], "6c81a1", true)
	_patch([128, 126, 146, 120, 152, 134, 146, 152, 136, 168, 124, 172, 120, 150], "96a9c1")
	_patch([124, 190, 142, 196, 164, 194, 164, 226, 132, 220], "405273")
	_form([154, 146, 174, 142, 190, 150, 186, 164, 176, 172, 188, 186, 184, 198, 166, 196, 154, 180], "96a9c1", true)
	_patch([154, 170, 170, 176, 190, 184, 186, 202, 160, 200], "6c81a1")
	_form([140, 126, 150, 106, 172, 96, 198, 98, 222, 108, 240, 124, 250, 142, 238, 150, 220, 148, 200, 154, 186, 158, 170, 148, 152, 146], "96a9c1", true)
	_patch([140, 124, 152, 106, 174, 97, 198, 99, 220, 108, 236, 122, 214, 116, 190, 112, 168, 116, 152, 128], "d5d6db")
	_patch([150, 112, 172, 99, 196, 101, 212, 107, 192, 106, 172, 108], "f1f6f0")
	_patch([144, 140, 168, 142, 190, 150, 222, 140, 252, 142, 240, 160, 184, 164, 150, 152], "6c81a1")
	# Les coutures de l'os, et une vieille fêlure où la glace a pris.
	bolt([176, 98, 180, 112, 174, 124, 180, 146], 2.4, Color("2a2f4e"))
	bolt([222, 109, 214, 122, 220, 146], 2.4, Color("2a2f4e"))
	bolt([152, 128, 164, 124, 176, 126], 2.4, Color("2a2f4e"))
	bolt([158, 106, 164, 114, 160, 120, 166, 130], 3.4, Color("5ec1c7"))
	bolt([158, 106, 164, 114, 160, 120], 1.4, Color("f1f6f0"))
	# Pas de dents : des lames.
	_cut([214, 146, 238, 146, 250, 140, 252, 150, 246, 182, 240, 170, 234, 156, 226, 172, 220, 158], "f1f6f0")
	_rim()
	_cut([240, 144, 254, 138, 252, 160, 246, 184, 243, 168], "bbc3d0", true)
	_cut([224, 156, 232, 154, 227, 174], "bbc3d0", true)
	_cut([210, 204, 214, 188, 220, 200, 226, 176, 234, 196, 240, 188, 246, 196, 240, 206, 224, 210], "f1f6f0")
	_rim()
	_cut([226, 176, 235, 197, 236, 206, 228, 206], "bbc3d0", true)
	# Un œil qui s'est allumé tout seul.
	_form([188, 118, 200, 114, 212, 120, 214, 132, 204, 140, 192, 138, 185, 128], "2a2f4e", true)
	oval(200, 128, 8.4, 8.4, Color("4394b0"))
	oval(200, 128, 6.4, 6.4, Color("80dfcf"))
	oval(201, 128, 3.8, 3.8, Color("f1f6f0"))
	_cut([200, 122, 203, 122, 202, 134, 200, 134], "121f37", true)
	_form([180, 116, 196, 112, 216, 122, 214, 127, 200, 120, 184, 123], "d5d6db", true)
	# Deux harpons, oubliés là par des gens pressés.
	for one: Array in [[96, 152, 66, 104], [142, 170, 120, 128]]:
		line(one, 4.4, 4.4, ink, false)
		line(one, 2.6, 2.6, Color("be772b"), false)
		oval(one[0], one[1], 4, 3, Color("121f37"), false)
	# Le givre qui pend.
	for one: Array in [[168, 232, 171, 249, 176, 233], [180, 233, 184, 254, 190, 232], [196, 232, 198, 244, 203, 230], [216, 230, 220, 250, 226, 225], [234, 222, 236, 236, 241, 216]]:
		_cut(one, "b1e4db")
	_hull("252956", Vector2(-1, -0.3), -70.0)


## Rendormi : la paupière est retombée.
func grand_surgele_dodo() -> void:
	grand_surgele()
	oval(199, 128, 11.5, 10.5, Color("6c81a1"), false)
	bolt([188, 127, 194, 133, 204, 133, 211, 127], 3.6, Color("2a2f4e"))


## Le locataire du cratère : une montagne qui a faim, et qui mâche des cailloux.
func croque_magma() -> void:
	ink = Color("2a1721")
	# La queue, comme une braise qu'on souffle.
	_form([66, 142, 50, 122, 38, 92, 14, 60, 18, 86, 4, 92, 16, 112, 4, 126, 16, 142, 2, 158, 18, 168, 8, 190, 26, 188, 26, 208, 46, 188, 66, 168], "a83131")
	_patch([64, 144, 48, 130, 36, 106, 24, 82, 26, 100, 16, 100, 26, 118, 14, 128, 28, 142, 14, 158, 28, 164, 20, 180, 34, 178, 34, 192, 48, 176, 64, 164], "d75e40")
	_patch([62, 147, 48, 138, 38, 120, 32, 112, 36, 130, 28, 132, 38, 146, 28, 156, 40, 160, 36, 172, 50, 168, 62, 160], "f8bf4e")
	# L'échine : des lames d'obsidienne, le feu à la racine.
	for one: Array in [[70, 128, 24, 48, 84], [92, 112, 30, 74, 48], [120, 98, 38, 108, 14], [150, 86, 32, 148, 22], [176, 80, 24, 184, 36]]:
		var x: float = one[0]
		var y: float = one[1]
		var wide: float = one[2] / 2.0
		var top := Vector2(one[3], one[4])
		var tall := y - top.y
		_cut([x - wide, y + 8, x - wide * 1.1, y - tall * 0.3, x - wide * 0.7 + (top.x - x) * 0.6, y - tall * 0.66, top.x, top.y, x + wide * 0.5 + (top.x - x) * 0.5, y - tall * 0.55, x + wide * 1.1, y - tall * 0.24, x + wide, y + 8], "394a50")
		_rim()
		_cut([top.x, top.y - 2, x - wide * 0.1, y - tall * 0.4, x - wide * 1.3, y - tall * 0.2, x - wide * 1.4, y - tall * 0.8], "839a99", true)
		_cut([top.x, top.y, x + wide * 1.4, y - tall * 0.6, x + wide * 1.3, y + 9, x + wide * 0.1, y + 9, x + wide * 0.2, y - tall * 0.5], "202e37", true)
		_cut([x - wide * 1.2, y + 9, x - wide * 0.8, y - tall * 0.12, x - wide * 0.4, y - tall * 0.04, x, y - tall * 0.26, x + wide * 0.4, y - tall * 0.02, x + wide, y - tall * 0.14, x + wide * 1.2, y + 9], "d75e40", true)
		_cut([x - wide * 0.8, y + 9, x - wide * 0.3, y + 2, x, y - tall * 0.12, x + wide * 0.4, y + 2, x + wide * 0.8, y + 9], "f8bf4e", true)
	# La gueule, large comme un four : plus c'est au fond, plus c'est chaud.
	_form([134, 130, 176, 110, 224, 98, 246, 96, 226, 116, 216, 140, 218, 164, 232, 190, 244, 208, 200, 210, 154, 196, 132, 164], "631831")
	_patch([130, 132, 170, 118, 210, 108, 200, 134, 202, 164, 214, 200, 160, 200, 130, 170], "a83131")
	_patch([130, 136, 164, 126, 192, 120, 186, 140, 188, 164, 198, 194, 158, 190, 130, 166], "e97d45")
	_patch([130, 140, 158, 133, 176, 132, 173, 148, 174, 166, 178, 182, 152, 180], "ffd45d")
	# Le corps, en croûte refroidie.
	_form([58, 154, 66, 132, 88, 110, 118, 94, 152, 82, 188, 76, 220, 76, 242, 84, 252, 98, 244, 108, 222, 110, 196, 118, 174, 128, 162, 142, 164, 162, 178, 180, 202, 192, 226, 194, 246, 190, 252, 204, 242, 222, 214, 236, 174, 240, 130, 234, 92, 216, 66, 186], "4f3f4f", true)
	_patch([56, 170, 84, 194, 116, 210, 156, 216, 196, 218, 254, 204, 246, 236, 170, 246, 90, 226, 60, 196], "371c28")
	_patch([68, 134, 90, 111, 120, 96, 154, 84, 190, 78, 222, 78, 240, 85, 214, 88, 186, 90, 156, 98, 126, 110, 98, 126, 76, 146], "557074")
	# Le ventre : une grille de fourneau.
	for one: Array in [[80, 196, 90, 204, 94, 215], [98, 204, 110, 214, 114, 226], [120, 212, 132, 220, 136, 233], [144, 216, 156, 224, 160, 238]]:
		line(one, 6.4, 4.6, Color("a83131"))
		line(one, 3.4, 2.4, Color("f8bf4e"))
	# La lave passe entre les plaques.
	var cracks := [[130, 150, 121, 143, 114, 146, 108, 158, 98, 158, 90, 149, 80, 152, 70, 160], [130, 150, 141, 146, 144, 136, 152, 130], [98, 158, 96, 168, 101, 178, 97, 188], [114, 146, 110, 134, 116, 126, 112, 116, 120, 106], [130, 150, 131, 164, 140, 172, 140, 184, 152, 192, 158, 206, 172, 210], [140, 184, 130, 190, 128, 200], [140, 172, 154, 174, 164, 184, 180, 188, 194, 202], [142, 118, 150, 110, 162, 110, 168, 102, 180, 104]]
	for heat: Array in [["371c28", 7.0, 2], ["8b232c", 6.6, 0], ["e97d45", 4.6, 0], ["ffd45d", 2.0, 0]]:
		for one: Array in cracks:
			# Large à la source, un cheveu au bout.
			for i in range(0, one.size() - 2, 2):
				bolt(one.slice(i, i + 4).map(func(v): return v + heat[2]), heat[1] * (1.15 - 0.8 * i / (one.size() - 2.0)), Color(heat[0]))
	for one: Array in [[84, 126], [102, 114], [124, 104], [140, 108], [80, 178], [120, 186], [104, 134]]:
		_cut([one[0], one[1], one[0] + 9, one[1] - 5, one[0] + 13, one[1] - 1, one[0] + 7, one[1] + 4], "839a99" if one[1] < 130 else "557074", true)
	# La nageoire : il marche au fond, quand la lave est basse.
	_form([92, 196, 116, 190, 130, 200, 128, 218, 116, 234, 108, 252, 100, 240, 90, 254, 84, 240, 70, 248, 74, 226, 82, 208], "4f3f4f", true)
	_patch([94, 200, 114, 194, 122, 202, 112, 208, 98, 212, 84, 222, 84, 210], "557074")
	_patch([70, 250, 75, 232, 84, 236, 92, 232, 100, 236, 108, 232, 114, 238, 108, 254, 90, 256], "d75e40")
	_patch([70, 250, 77, 240, 84, 246, 92, 241, 100, 246, 107, 240, 108, 254, 90, 256], "f8bf4e")
	# Sa langue est une coulée de lave : elle passe par-dessus la lèvre et goutte.
	_form([150, 166, 172, 156, 194, 160, 210, 174, 222, 188, 226, 206, 226, 224, 221, 240, 214, 246, 210, 232, 208, 216, 203, 212, 200, 224, 194, 228, 190, 210, 184, 194, 172, 184, 158, 180], "e97d45", true)
	_patch([150, 170, 172, 161, 190, 166, 206, 180, 217, 194, 221, 210, 220, 226, 215, 238, 213, 216, 206, 202, 198, 204, 195, 218, 192, 200, 184, 186, 172, 176, 154, 176], "ffd45d")
	# Des dents plates comme des meules, usées par les cailloux. Il en manque une, une autre est cassée.
	for tooth: Array in [[177, 122, 178, 147, 192, 146, 193, 116], [193, 116, 194, 150, 210, 147, 210, 110], [228, 105, 229, 121, 234, 128, 238, 120, 243, 127, 246, 125, 246, 101], [224, 200, 226, 168, 238, 166, 239, 200], [239, 200, 240, 172, 253, 169, 252, 196]]:
		_cut(tooth, "f1d3a8")
		_rim()
		_cut([tooth[0] - 1, tooth[1], tooth[2] - 1, tooth[3], tooth[2] + 4, tooth[3] + 2, tooth[0] + 4, tooth[1] - 2], "d9b18a", true)
	# Quatre petits yeux, du plus fâché au moins réveillé.
	for one: Array in [[204, 93, 7.0], [184, 99, 4.4], [221, 92, 4.0]]:
		oval(one[0], one[1], one[2] + 2.4, one[2] + 1.6, Color("2a1721"), false)
		oval(one[0], one[1], one[2], one[2] * 0.8, Color("d75e40"), false)
		oval(one[0], one[1], one[2] * 0.7, one[2] * 0.64, Color("ffd45d"), false)
		bolt([one[0] + 1, one[1] - one[2] * 0.6, one[0] + 1, one[1] + one[2] * 0.6], 1.6, Color("2a1721"))
	_form([176, 92, 192, 84, 214, 88, 226, 86, 224, 91, 212, 93, 196, 90, 182, 97], "557074", true)
	_hull("411c2d", Vector2(-1, 0.6), 0.0)


## Première phase de son combat : la pierre et l'acier de son échine l'enferment tout entier. Rien ne dépasse, sauf le
## feu au fond de sa gueule : c'est là qu'on tire.
func croque_magma_armure() -> void:
	ink = Color("181420")
	var plate := func(flat: Array, tint: String, light: String, shade: String) -> void:
		_cut(flat, tint)
		_rim()
		var mid := Vector2.ZERO
		for i in range(0, flat.size(), 2):
			mid += Vector2(flat[i], flat[i + 1]) / (flat.size() / 2.0)
		# Un biseau clair en haut, un sombre en bas, et les rivets dans les coins.
		var rim := func(toward: float) -> Array:
			var out := []
			for i in range(0, flat.size(), 2):
				var p := Vector2(flat[i], flat[i + 1])
				var q := p.lerp(mid, 0.10) + Vector2(0, toward)
				out.append_array([q.x, q.y])
			return out
		_cut(flat, light, true)
		_cut(rim.call(3.2), shade, true)
		_cut(rim.call(-0.5), tint, true)
		for i in range(0, flat.size(), 4):
			var p := Vector2(flat[i], flat[i + 1]).lerp(mid, 0.27)
			oval(p.x, p.y + 0.8, 2.3, 2.3, Color("181420"), false)
			oval(p.x, p.y, 1.7, 1.7, Color("d5d6db"), false)
	# La queue : des lames, une par rayon.
	for one: Array in [[[70, 150, 48, 132, 34, 98, 12, 56, 58, 96, 74, 134], "557074"], [[66, 152, 40, 142, 22, 118, 2, 92, 44, 116, 70, 140], "394a50"], [[66, 158, 42, 162, 20, 160, 0, 158, 26, 146, 66, 146], "557074"], [[66, 160, 48, 178, 26, 186, 6, 194, 26, 170, 64, 152], "394a50"], [[70, 160, 56, 188, 44, 200, 26, 212, 40, 184, 62, 156], "557074"]]:
		_cut(one[0], one[1])
		_rim()
		_cut([one[0][0], one[0][1], one[0][6], one[0][7], one[0][8], one[0][9]], "839a99", true)
	# L'échine, la même que d'habitude : c'est elle qui a poussé partout.
	for one: Array in [[70, 128, 24, 48, 84], [92, 112, 30, 74, 48], [120, 98, 38, 108, 14], [150, 86, 32, 148, 22], [176, 80, 24, 184, 36], [202, 80, 20, 214, 50]]:
		var x: float = one[0]
		var y: float = one[1]
		var wide: float = one[2] / 2.0
		var top := Vector2(one[3], one[4])
		var tall := y - top.y
		_cut([x - wide, y + 8, x - wide * 1.1, y - tall * 0.3, x - wide * 0.7 + (top.x - x) * 0.6, y - tall * 0.66, top.x, top.y, x + wide * 0.5 + (top.x - x) * 0.5, y - tall * 0.55, x + wide * 1.1, y - tall * 0.24, x + wide, y + 8], "394a50")
		_rim()
		_cut([top.x, top.y - 2, x - wide * 0.1, y - tall * 0.4, x - wide * 1.3, y - tall * 0.2, x - wide * 1.4, y - tall * 0.8], "839a99", true)
		_cut([top.x, top.y, x + wide * 1.4, y - tall * 0.6, x + wide * 1.3, y + 9, x + wide * 0.1, y + 9, x + wide * 0.2, y - tall * 0.5], "202e37", true)
	# La gueule : un haut-fourneau, et tout au fond le cœur à découvert.
	_form([134, 130, 176, 110, 224, 98, 246, 96, 226, 116, 216, 140, 218, 164, 232, 190, 244, 208, 200, 210, 154, 196, 132, 164], "371c28")
	_patch([130, 132, 170, 118, 212, 108, 204, 134, 206, 164, 218, 200, 160, 200, 130, 170], "8b232c")
	_patch([130, 134, 168, 122, 200, 116, 196, 140, 198, 164, 206, 196, 158, 194, 130, 166], "d75e40")
	oval(186, 155, 19, 21, Color("f8bf4e"), false)
	oval(185, 154, 13, 15, Color("ffe9a0"), false)
	oval(184, 152, 7, 8, Color("ffffff"), false)
	# Dessous, la braise : elle ne se voit qu'aux joints.
	_form([58, 154, 66, 132, 88, 110, 118, 94, 152, 82, 188, 76, 220, 76, 242, 84, 252, 98, 244, 108, 222, 110, 196, 118, 174, 128, 162, 142, 164, 162, 178, 180, 202, 192, 226, 194, 246, 190, 252, 204, 242, 222, 214, 236, 174, 240, 130, 234, 92, 216, 66, 186], "e97d45", true)
	# Les plaques se recouvrent de la tête vers la queue.
	plate.call([52, 156, 62, 128, 88, 106, 104, 130, 96, 160, 70, 172], "557074", "839a99", "394a50")
	plate.call([58, 170, 72, 175, 98, 163, 108, 190, 92, 212, 70, 196], "394a50", "557074", "202e37")
	plate.call([91, 104, 124, 87, 151, 80, 153, 104, 142, 126, 108, 131], "839a99", "d5d6db", "557074")
	plate.call([101, 162, 109, 134, 143, 129, 159, 142, 161, 166, 142, 184, 112, 188], "557074", "839a99", "394a50")
	plate.call([95, 214, 111, 191, 141, 187, 150, 208, 143, 238, 112, 230], "839a99", "d5d6db", "557074")
	plate.call([146, 240, 153, 207, 145, 186, 164, 170, 182, 184, 197, 194, 190, 218, 194, 242], "394a50", "557074", "202e37")
	plate.call([197, 242, 193, 219, 200, 194, 228, 197, 250, 190, 256, 207, 244, 226, 218, 240], "557074", "839a99", "394a50")
	plate.call([145, 126, 156, 105, 154, 80, 190, 73, 222, 73, 246, 81, 255, 97, 246, 110, 222, 113, 196, 121, 174, 131, 160, 140], "557074", "839a99", "394a50")
	# Une balafre dans l'acier : quelqu'un a déjà essayé.
	bolt([112, 98, 122, 108, 120, 114, 132, 124], 2.6, Color("202e37"))
	bolt([113, 98, 123, 108, 121, 114, 133, 124], 1.2, Color("f8bf4e"))
	# La visière, et ce qui veille derrière.
	_cut([170, 101, 196, 90, 238, 86, 243, 95, 206, 101, 176, 113], "181420")
	for one: Array in [[212, 93, 5.4], [192, 99, 3.8], [230, 91, 3.4]]:
		oval(one[0], one[1], one[2], one[2] * 0.66, Color("e97d45"), false)
		oval(one[0], one[1], one[2] * 0.66, one[2] * 0.44, Color("fff0a8"), false)
	# Des crocs d'acier, au complet.
	for tooth: Array in [[172, 128, 178, 150, 190, 144, 188, 121], [191, 121, 196, 153, 211, 147, 209, 114], [212, 114, 219, 142, 231, 136, 228, 109], [231, 110, 236, 130, 248, 124, 249, 106], [184, 190, 192, 168, 204, 172, 204, 198], [207, 199, 212, 166, 226, 168, 226, 200], [229, 200, 236, 170, 249, 172, 250, 195]]:
		_cut(tooth, "d5d6db")
		_rim()
		_cut([tooth[4], tooth[5], tooth[6], tooth[7], tooth[6] - 7, tooth[7]], "839a99", true)
	# La patte, ferrée.
	plate.call([88, 206, 112, 196, 130, 206, 126, 226, 100, 232, 82, 226], "839a99", "d5d6db", "557074")
	for one: Array in [[80, 224, 70, 250, 92, 240, 98, 226], [96, 228, 92, 256, 110, 244, 112, 226], [110, 226, 112, 254, 126, 238, 126, 220]]:
		_cut(one, "394a50")
		_rim()
		_cut([one[0], one[1], one[2], one[3], one[0] + 7, one[1]], "839a99", true)
	_hull("0d0a14", Vector2(-1, 0.6), 0.0)


## Après le rocher : éteint, cabossé, des croix à la place des yeux. C'est lui qu'on attrape.
func croque_magma_mort() -> void:
	ink = Color("2a1721")
	# La queue, une braise froide.
	_form([66, 142, 50, 128, 38, 108, 22, 92, 24, 108, 8, 112, 20, 126, 4, 138, 18, 150, 4, 166, 20, 172, 14, 196, 30, 190, 34, 212, 48, 190, 66, 168], "4f3f4f")
	_patch([64, 144, 48, 134, 36, 116, 28, 106, 30, 118, 20, 120, 30, 130, 18, 140, 30, 148, 18, 162, 32, 164, 26, 182, 38, 180, 40, 194, 50, 176, 64, 164], "7d6b74")
	_patch([62, 147, 50, 142, 42, 130, 36, 126, 40, 138, 32, 142, 42, 150, 34, 158, 44, 162, 42, 174, 52, 168, 62, 160], "a3949a")
	# L'échine : deux lames cassées net, une de travers.
	for one: Array in [[70, 128, 24, 42, 92, 0], [92, 112, 30, 84, 86, 1], [120, 98, 38, 96, 24, 0], [150, 86, 32, 150, 62, 1], [180, 80, 24, 204, 44, 0]]:
		var x: float = one[0]
		var y: float = one[1]
		var wide: float = one[2] / 2.0
		var top := Vector2(one[3], one[4])
		var tall := y - top.y
		if one[5]:
			_cut([x - wide, y + 8, x - wide * 1.05, y - tall * 0.5, top.x - wide * 0.7, top.y + 4, top.x - wide * 0.1, top.y + 9, top.x + wide * 0.2, top.y - 3, top.x + wide * 0.9, top.y + 6, x + wide * 1.1, y - tall * 0.4, x + wide, y + 8], "557074")
		else:
			_cut([x - wide, y + 8, x - wide * 1.1, y - tall * 0.3, x - wide * 0.7 + (top.x - x) * 0.6, y - tall * 0.66, top.x, top.y, x + wide * 0.5 + (top.x - x) * 0.5, y - tall * 0.55, x + wide * 1.1, y - tall * 0.24, x + wide, y + 8], "557074")
		_rim()
		_cut([top.x - wide, top.y - 4, x - wide * 0.1, y - tall * 0.3, x - wide * 1.4, y + 4, x - wide * 1.8, y - tall], "96a9c1", true)
		_cut([top.x + wide * 1.4, top.y - 4, x + wide * 1.5, y + 9, x + wide * 0.3, y + 9, x + wide * 0.4, y - tall * 0.4], "394a50", true)
	# La gueule, éteinte.
	_form([134, 130, 176, 110, 224, 98, 246, 96, 226, 116, 216, 140, 218, 164, 232, 190, 244, 208, 200, 210, 154, 196, 132, 164], "2a1721")
	_patch([130, 132, 168, 120, 198, 114, 190, 140, 192, 164, 204, 200, 160, 200, 130, 170], "4a2433")
	_patch([130, 138, 160, 128, 178, 124, 172, 148, 174, 166, 180, 186, 152, 184], "6b3140")
	_form([58, 154, 66, 132, 88, 110, 118, 94, 152, 82, 188, 76, 220, 76, 242, 84, 252, 98, 244, 108, 222, 110, 196, 118, 174, 128, 162, 142, 164, 162, 178, 180, 202, 192, 226, 194, 246, 190, 252, 204, 242, 222, 214, 236, 174, 240, 130, 234, 92, 216, 66, 186], "7d6b74", true)
	_patch([56, 170, 84, 194, 116, 210, 156, 216, 196, 218, 254, 204, 246, 236, 170, 246, 90, 226, 60, 196], "5b4a57")
	var body := mask.duplicate()
	_patch([68, 134, 90, 111, 120, 96, 154, 84, 190, 78, 222, 78, 240, 85, 214, 88, 186, 90, 156, 98, 126, 110, 98, 126, 76, 146], "a3949a")
	for one: Array in [[80, 196, 90, 204, 94, 215], [98, 204, 110, 214, 114, 226], [120, 212, 132, 220, 136, 233], [144, 216, 156, 224, 160, 238]]:
		line(one, 5.0, 3.6, Color("3c2f3b"))
	# Les fissures ont refroidi ; une seule rougeoie encore un peu.
	for one: Array in [[130, 150, 121, 143, 114, 146, 108, 158, 98, 158, 90, 149, 80, 152, 70, 160], [130, 150, 141, 146, 144, 136, 152, 130], [98, 158, 96, 168, 101, 178, 97, 188], [130, 150, 131, 164, 140, 172, 140, 184, 152, 192, 158, 206, 172, 210], [140, 184, 130, 190, 128, 200], [142, 118, 150, 110, 162, 110]]:
		for i in range(0, one.size() - 2, 2):
			bolt(one.slice(i, i + 4), 5.4 * (1.15 - 0.8 * i / (one.size() - 2.0)), Color("3c2f3b"))
	bolt([131, 156, 132, 164, 140, 172, 140, 182], 2.0, Color("a83131"))
	# La patte pend.
	_form([92, 200, 114, 194, 128, 206, 124, 224, 118, 240, 112, 256, 104, 246, 96, 256, 90, 244, 80, 250, 80, 232, 84, 212], "7d6b74", true)
	_patch([94, 204, 112, 198, 120, 206, 110, 212, 98, 216, 86, 226, 86, 214], "a3949a")
	# Les dents qu'il lui reste.
	for tooth: Array in [[180, 121, 186, 145, 199, 141, 196, 116], [226, 106, 224, 119, 230, 123, 234, 117, 239, 121, 243, 102], [222, 199, 217, 178, 228, 173, 236, 199]]:
		_cut(tooth, "e6d3b8")
		_rim()
		_cut([tooth[0] - 1, tooth[1], tooth[2] - 1, tooth[3], tooth[2] + 4, tooth[3] + 2, tooth[0] + 4, tooth[1] - 2], "b79c88", true)
	# La langue pend sur le côté, jusque sous le menton.
	_form([150, 172, 168, 162, 190, 168, 204, 184, 210, 204, 214, 226, 212, 244, 203, 252, 193, 246, 190, 230, 190, 210, 184, 196, 170, 188, 156, 186], "d98a92", true)
	_patch([150, 178, 168, 176, 184, 184, 194, 200, 198, 222, 198, 252, 188, 250, 186, 200, 166, 192], "b4606f")
	line([176, 174, 194, 186, 203, 208, 204, 232], 2.0, 1.6, Color("8f4358"))
	# Une belle bosse, encore chaude.
	_form([150, 92, 150, 70, 160, 56, 174, 52, 188, 58, 194, 72, 192, 88], "d9857a", true)
	_patch([146, 92, 160, 80, 178, 78, 198, 84, 196, 100, 150, 100], "b0606a")
	oval(166, 64, 6, 4, Color("ffd9c4"), false)
	# Deux sparadraps en croix.
	for one: Array in [[[84, 128, 90, 120, 118, 138, 112, 146], "f1d3a8"], [[88, 146, 82, 138, 110, 120, 116, 128], "fff0d2"]]:
		_cut(one[0], one[1])
		_rim()
	_cut([94, 130, 101, 125, 106, 133, 99, 138], "d9b18a", true)
	# Les croix, et la suie du dernier souffle.
	mask = body
	for one: Array in [[216, 93, 9.0], [186, 104, 6.8]]:
		for wide: Array in [[8.4, "2a1721"], [4.2, "fff4d8"]]:
			for s in [-1.0, 1.0]:
				bolt([one[0] - one[2], one[1] - one[2] * 0.8 * s, one[0] + one[2], one[1] + one[2] * 0.8 * s], wide[0], Color(wide[1]))
	_hull("411c2d", Vector2(-1, 0.6), 0.0)


## Don Magouille à l'eau : le costume craque, il reste un brochet. Le chapeau, lui, tient.
func don_brochet() -> void:
	ink = Color("2a1c34")
	_form([44, 134, 26, 112, 8, 90, 10, 116, 18, 134, 8, 158, 10, 182, 28, 164, 46, 148], "e0622c")
	_patch([30, 134, 16, 112, 10, 98, 4, 134, 10, 172, 24, 156], "a83a24")
	_form([56, 112, 60, 82, 78, 70, 96, 80, 104, 106], "e0622c")
	_patch([60, 112, 66, 92, 76, 88, 70, 112], "ff9a4a")
	_form([60, 152, 66, 182, 88, 190, 102, 162], "e0622c")
	_form([34, 134, 58, 114, 98, 101, 148, 96, 186, 100, 204, 116, 204, 148, 188, 166, 148, 172, 98, 164, 58, 154], "4f7a3a")
	_patch([30, 128, 58, 108, 98, 94, 148, 88, 190, 92, 200, 112, 150, 110, 98, 116, 58, 126], "35592f")
	_patch([44, 142, 98, 150, 150, 154, 200, 146, 190, 176, 148, 184, 98, 176, 58, 164], "e8e2b0")
	for one: Array in [[56, 132], [66, 124], [68, 140], [78, 132], [82, 118], [50, 140]]:
		oval(one[0], one[1], 4.2, 2.8, Color("a9bf55"))
	# Le veston, déchiré, avec ses boutons dorés.
	_form([88, 98, 120, 90, 156, 90, 164, 112, 160, 140, 166, 172, 150, 184, 140, 172, 128, 190, 116, 172, 104, 184, 94, 166, 84, 150, 80, 122], "5a3a78", true)
	_patch([92, 104, 120, 96, 152, 95, 154, 106, 120, 108, 94, 116], "7d58a2")
	_patch([84, 150, 120, 158, 166, 156, 168, 192, 90, 192], "432a5c")
	_cut([104, 128, 112, 122, 118, 130, 110, 138], "4f7a3a", true)
	bolt([140, 98, 136, 124, 142, 150, 138, 172], 2.4, Color("2a1c34"))
	for y: float in [116.0, 134.0, 152.0]:
		oval(147, y, 3.6, 3.6, Color("e8b43c"))
	_form([140, 158, 156, 172, 154, 198, 134, 210, 122, 196, 128, 176], "e0622c", true)
	for one: Array in [[146, 170, 140, 200], [138, 172, 130, 196]]:
		bolt(one, 2.0, Color("a83a24"))
	# La gueule, longue comme un tiroir, puis la tête.
	_form([196, 130, 250, 128, 250, 152, 200, 156], "6a1f33")
	_form([160, 88, 170, 82, 178, 92, 174, 104, 184, 114, 174, 126, 184, 140, 174, 152, 180, 168, 166, 178, 154, 172, 160, 158, 152, 144, 160, 130, 152, 116, 160, 102], "fff1de", true)
	_patch([152, 118, 162, 128, 154, 146, 164, 158, 158, 178, 148, 170], "d9bfae")
	_form([172, 108, 186, 96, 206, 96, 220, 106, 240, 116, 253, 124, 252, 133, 236, 137, 204, 138, 200, 146, 184, 146, 172, 134], "4f7a3a", true)
	_patch([172, 104, 188, 92, 208, 92, 222, 104, 252, 122, 226, 116, 204, 108, 184, 112], "35592f")
	_form([176, 140, 198, 146, 226, 150, 248, 152, 246, 160, 224, 168, 196, 168, 178, 160], "6d9a4c", true)
	_patch([178, 156, 204, 160, 246, 156, 244, 170, 196, 176], "e8e2b0")
	for x in range(208, 250, 9):
		_cut([x, 136, x + 7, 135, x + 4, 146], "fff8ec")
	for x in range(206, 246, 10):
		_cut([x, 152, x + 7, 152, x + 3, 142], "fff8ec")
	# Son monocle, et l'œil dedans, qui ne rit pas.
	oval(200, 112, 12.0, 12.0, Color("2a1c34"), false)
	oval(200, 112, 10.6, 10.6, Color("ffc93c"), false)
	oval(200, 112, 7.8, 7.8, Color("fff6d8"), false)
	oval(202, 113, 3.4, 4.2, Color("2a1c34"), false)
	_cut([190, 103, 212, 107, 211, 111, 190, 108], "35592f")
	bolt([192, 121, 184, 134, 178, 138], 1.8, Color("ffc93c"))
	# Le haut-de-forme.
	_cut([180, 98, 172, 50, 210, 42, 212, 92], "5a3a78")
	_cut([172, 50, 180, 48, 188, 96, 180, 98], "7d58a2", true)
	_rim()
	_cut([178, 88, 212, 81, 212, 92, 180, 99], "e8b43c")
	_cut([164, 101, 224, 88, 226, 95, 166, 109], "5a3a78")
	_rim()
	_hull("2a1c34", Vector2(-1, -0.3), -70.0)


## Les yeux fermés, le temps d'exaucer un vœu : elle les ferme vraiment.
func carpe_doree_yeux() -> void:
	carpe_doree()
	oval(192.5, 70.0, 12.6, 12.6, Color("f8bf4e"), false)
	bolt([181.0, 71.0, 187.0, 77.0, 197.0, 77.5, 204.0, 71.0], 3.6, Color("4d2b32"))


## Dessous l'or, une carpe toute simple.
func carpe_simple() -> void:
	carpe_doree()
	var tones := [Color("38303a"), Color("56604e"), Color("7c8a66"), Color("a3ac82"), Color("d6d3b0")]
	for y in SIDE:
		for x in SIDE:
			var here := image.get_pixel(x, y)
			if here.a > 0.5 and here.s > 0.25:
				image.set_pixel(x, y, tones[clampi(int(here.get_luminance() * 5.6), 0, 4)])


## La dernière : celle de la fontaine, trait pour trait (tools/fontaine.py), qui bondit hors de l'eau.
func carpe_doree() -> void:
	ink = Color("4d2b32")
	# Relevée de profil sur la statue (écran de 1280 x 720), puis penchée pour qu'elle regarde à droite.
	var put := func(flat: Array) -> Array:
		var out := []
		for i in range(0, flat.size(), 2):
			var p: Vector2 = (Vector2(flat[i], flat[i + 1]) - Vector2(625, 350)).rotated(0.86) * 0.315 + Vector2(133, 116)
			out.append_array([p.x, p.y])
		return out
	# La queue : deux éventails, chacun ses baleines.
	for fan: Array in [[[775, 530, 768, 420, 776, 318, 806, 312, 836, 340, 860, 378, 874, 414, 872, 452, 860, 480, 820, 512], [[780, 330], [812, 330], [842, 362], [862, 402], [868, 446]]],
			[[775, 535, 830, 500, 884, 472, 932, 486, 958, 512, 978, 544, 992, 584, 980, 604, 900, 578, 800, 552], [[880, 480], [926, 494], [954, 522], [972, 556], [980, 594]]]]:
		_form(put.call(fan[0]), "e97d45", true)
		_patch(put.call([770, 540, 790, 470, 840, 440, 870, 470, 900, 520, 900, 560, 800, 560]), "f8bf4e")
		for tip: Array in fan[1]:
			bolt(put.call([785, 525, tip[0], tip[1]]), 2.0, Color("ffd45d"))
	# La grande voile du dos.
	_form(put.call([500, 180, 420, 206, 330, 228, 304, 270, 306, 312, 290, 350, 302, 400, 300, 446, 324, 486, 326, 524, 366, 580, 402, 612, 420, 642, 462, 660, 496, 682, 532, 688, 570, 692, 606, 682, 560, 620, 500, 560, 440, 460, 420, 360, 440, 260]), "e97d45")
	_patch(put.call([500, 180, 430, 230, 380, 300, 372, 380, 390, 470, 440, 560, 510, 640, 606, 690, 620, 600, 480, 400, 520, 200]), "d75e40")
	for one: Array in [[470, 210, 400, 222, 336, 236], [440, 282, 380, 280, 310, 312], [424, 346, 370, 352, 304, 398], [420, 408, 374, 430, 324, 488], [432, 466, 388, 500, 360, 556], [450, 512, 412, 550, 404, 608], [480, 560, 462, 600, 464, 656], [516, 596, 516, 640, 532, 684]]:
		line(put.call(one), 2.6, 2.0, Color("ffd45d"))
	# Le corps, d'un seul élan.
	_form(put.call([692, 28, 650, 62, 600, 84, 550, 126, 500, 178, 450, 246, 420, 320, 412, 400, 432, 480, 480, 560, 540, 614, 620, 642, 700, 632, 752, 598, 792, 545, 770, 514, 736, 540, 700, 562, 654, 548, 616, 500, 604, 440, 620, 380, 660, 330, 704, 280, 748, 208, 766, 140, 784, 94]), "f8bf4e", true)
	# Les écailles : le long du dos, une rangée sur deux décalée, trois ors mélangés comme sur la mosaïque.
	var spine := _curve(put.call([560, 170, 520, 260, 502, 350, 510, 450, 556, 540, 640, 592, 716, 584, 770, 530]), false)
	var body := mask.duplicate()
	var plate := PackedVector2Array()
	var edge: Array = put.call([470, 190, 540, 190, 600, 250, 690, 262, 720, 260, 640, 380, 640, 480, 690, 575, 745, 545, 760, 600, 660, 660, 500, 620, 380, 440, 400, 260])
	for i in range(0, edge.size(), 2):
		plate.append(Vector2(edge[i], edge[i + 1]))
	for y in SIDE:
		for x in SIDE:
			var p := Vector2(x + 0.5, y + 0.5)
			if not body[y * SIDE + x] or not Geometry2D.is_point_in_polygon(p, plate):
				continue
			var far := 0.0
			var at := 0.0
			var side := 0.0
			var best := 1e9
			for i in spine.size() - 1:
				var q := Geometry2D.get_closest_point_to_segment(p, spine[i], spine[i + 1])
				if p.distance_to(q) < best:
					best = p.distance_to(q)
					at = far + spine[i].distance_to(q)
					side = best * signf((spine[i + 1] - spine[i]).cross(p - q))
				far += spine[i].distance_to(spine[i + 1])
			# La plus proche de la tête passe par-dessus la suivante.
			for back in 3:
				var row := floori(at / 7.0) + 1 - back
				var shift := 4.5 if posmod(row, 2) else 0.0
				var lane := roundi((side - shift) / 9.0)
				var gap := Vector2(at - row * 7.0, side - lane * 9.0 - shift)
				if back == 0 and gap.x > -99.0 and gap.length() > 5.6:
					continue
				var tone: String = ["f8bf4e", "ffd45d", "e97d45", "f8bf4e", "f1d3a8", "d29038", "ffd45d"][posmod(row * 5 + lane * 3 + row * lane, 7)]
				image.set_pixel(x, y, Color("be772b") if gap.length() > 4.7 else Color(tone))
				break
	mask = body
	_patch(put.call([410, 330, 404, 420, 430, 500, 480, 570, 550, 628, 640, 654, 730, 624, 800, 540, 745, 590, 690, 616, 620, 620, 556, 596, 500, 540, 455, 470, 436, 400]), "be772b")
	# La joue, l'ouïe, et son gros œil rond qui a tout compté.
	_form(put.call([548, 146, 580, 130, 620, 140, 664, 172, 692, 214, 690, 256, 640, 264, 590, 236, 552, 204, 540, 172]), "f1d3a8", true)
	_patch(put.call([540, 170, 560, 200, 600, 232, 650, 250, 696, 240, 690, 262, 640, 268, 588, 240, 546, 206]), "d29038")
	line(put.call([562, 176, 584, 212, 624, 234]), 1.8, 1.8, Color("be772b"))
	line(put.call([584, 178, 604, 204, 636, 220]), 1.8, 1.8, Color("be772b"))
	mask = body
	_patch(put.call([700, 40, 770, 90, 764, 150, 744, 210, 700, 284, 690, 220, 720, 160, 740, 110]), "d29038")
	var eye_at: Array = put.call([638, 112])
	oval(eye_at[0], eye_at[1], 14.4, 14.4, Color("be772b"), false)
	oval(eye_at[0], eye_at[1], 12.6, 12.6, Color("ffd45d"), false)
	oval(eye_at[0], eye_at[1], 9.4, 9.4, ink, false)
	oval(eye_at[0], eye_at[1], 7.8, 7.8, Color("f1f6f0"), false)
	oval(eye_at[0] + 1, eye_at[1], 4.6, 4.6, Color("2a1721"), false)
	oval(eye_at[0] - 0.6, eye_at[1] - 2, 1.5, 1.5, Color("f1f6f0"), false)
	# Les barbillons, puis les grosses lèvres d'où sort l'eau.
	for one: Array in [[764, 92, 786, 112, 790, 150, 776, 172], [776, 90, 800, 122, 808, 160, 794, 206]]:
		line(put.call(one), 5.0, 3.0, Color("d75e40"), false)
		_rim()
	_form(put.call([684, 34, 692, 22, 710, 26, 750, 52, 786, 80, 790, 94, 776, 102, 740, 84, 700, 60, 684, 48]), "ffd45d", true)
	_patch(put.call([686, 44, 720, 62, 770, 92, 792, 90, 780, 108, 730, 88, 680, 56]), "d29038")
	# Les nageoires de devant.
	for fan: Array in [[[596, 300, 630, 254, 660, 240, 690, 262, 704, 290, 716, 330, 706, 380, 686, 414, 656, 436, 632, 424, 614, 370], [[652, 246], [690, 272], [706, 318], [702, 372], [682, 408], [650, 430]], [600, 304]],
			[[594, 492, 640, 466, 682, 456, 690, 500, 692, 540, 696, 580, 650, 556, 610, 524], [[678, 464], [686, 500], [690, 540], [688, 572]], [598, 496]]]:
		_form(put.call(fan[0]), "e97d45", true)
		_patch(put.call([fan[2][0], fan[2][1] - 20, fan[2][0] + 46, fan[2][1] - 30, fan[2][0] + 60, fan[2][1] + 30, fan[2][0] + 20, fan[2][1] + 60]), "d75e40")
		for tip: Array in fan[1]:
			bolt(put.call([fan[2][0], fan[2][1], tip[0], tip[1]]), 1.8, Color("ffd45d"))
	_hull("77453d", Vector2(-1, -1), -150.0)
