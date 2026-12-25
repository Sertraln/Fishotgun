extends Room
## Le Bureau du Don, derrière le cordon : la fenêtre du portrait, son grand bureau, ses dossiers.
## Rien n'y est caché à qui sait lire. Dans le tiroir : le GPS qui montre le Terminus.

const HALF := 6.6
const BACK := -4.6
const TALL := 5.8
const DESK := Vector3(0, 0, -1.35)
const CASE := Vector3(-6.05, 0, -1.5)
const SAFE := Vector3(-5.55, 0, 1.95)
const CHART := Vector3(6.42, 2.75, -1.2)
const TANK := Vector3(4.6, 0, -3.95)
const TROLLEY := Vector3(5.55, 0, 2.1)
const RACK := Vector3(-3.95, 0, -4.0)
const WOOD := Color("4a2a2c")
const RIM := Color("6b3d35")

var lounge: Node3D
var _drawer: Node3D
var _fish: Sprite3D
var _flames: Array[MeshInstance3D] = []
var _clock := 0.0


func open(w: Node3D, from: Node3D) -> void:
	world = w
	lounge = from
	name = "Office"
	position = Vector3(60, 0, 0)
	_shell()
	_window()
	_desk()
	_bookcase()
	_safe()
	_chart()
	_aquarium()
	_trolley()
	_rack()
	_smoke(Vector3(0, 2.6, -1.5), Vector3(4.5, 1.2, 1.8), 12)
	for one: Array in [["La lune, dehors", Vector3(0, 3.0, BACK), Vector3(3.5, 4.3, 0.3)], ["Bureau du patron", DESK + Vector3(0, 0.6, 0), Vector3(4.4, 1.25, 1.8)],
		["Lampe de banquier", DESK + Vector3(-1.75, 1.7, 0.1), Vector3(1.0, 0.9, 0.5)], ["Carnets tout neufs", DESK + Vector3(1.55, 1.55, 0.02), Vector3(0.9, 0.7, 1.0)],
		["Téléphone", DESK + Vector3(-0.82, 1.4, -0.2), Vector3(0.6, 0.35, 0.4)], ["Fauteuil, encore chaud", DESK + Vector3(0, 1.4, -1.35), Vector3(1.3, 2.8, 1.1)],
		["Livres rouges", CASE + Vector3(0, 2.3, 0), Vector3(1.0, 4.8, 3.6)], ["Coffre-fort", SAFE + Vector3(0, 0.95, 0), Vector3(1.5, 1.9, 1.5)],
		["Carte de la région", CHART, Vector3(0.3, 2.5, 3.3)], ["Poisson pensif", TANK + Vector3(0, 1.1, 0), Vector3(2.4, 2.2, 1.0)],
		["Quelque chose sous cloche", TROLLEY + Vector3(0, 0.8, 0), Vector3(1.0, 1.6, 1.5)], ["Chapeau de rechange", RACK + Vector3(0.1, 1.5, 0), Vector3(1.2, 3.0, 0.9)],
		["Retour au casino", Vector3(0, 0.05, 4.0), Vector3(2.4, 0.2, 1.0)]]:
		_thing(one[0], one[1], one[2])
	_hint_line()
	_spot(Vector3(0, 0, 4.0), 1.7, "Retourner au casino", _leave)
	world.player.arrive(global_position + Vector3(0, 0.35, 1.7), global_position + Vector3.FORWARD * 5.0)
	_open_eye(Vector3(0, 7.6, 11.2), Vector3(0, 1.35, -0.7), 45)
	world.player.set_view(Vector3(-34.4, 0, 0))


func _shell() -> void:
	Props.part(self, "box", Vector3(0, -1.2, 0), Vector3(50, 0.4, 50), Color.BLACK)
	Props.solid(self, Vector3(0, -0.25, 0), Vector3(HALF * 2 + 1, 0.5, 10))
	_clad(Vector3.ZERO, Vector2(HALF * 2, 9.2), Vector3(-PI / 2, 0, 0), "damier", Color("5a3448"), 1.7)
	Props.part(self, "box", Vector3(0, -0.17, 4.7), Vector3(HALF * 2 + 0.4, 0.33, 0.2), GOLD)
	Props.solid(self, Vector3(0, 3, BACK - 0.2), Vector3(HALF * 2, 6, 0.4))
	Props.solid(self, Vector3(0, 3, 4.75), Vector3(HALF * 2, 6, 0.4))
	_clad(Vector3(0, TALL / 2, BACK), Vector2(HALF * 2, TALL), Vector3.ZERO, "capiton", Color("6a3f98"), 1.7)
	Props.part(self, "box", Vector3(0, TALL / 2, BACK - 0.3), Vector3(HALF * 2 + 1, TALL, 0.5), PLUM)
	Props.part(self, "box", Vector3(0, TALL + 0.05, BACK + 0.15), Vector3(HALF * 2 + 0.6, 0.22, 0.6), GOLD)
	Props.part(self, "box", Vector3(0, 0.45, BACK + 0.05), Vector3(HALF * 2, 0.9, 0.12), WOOD)
	Props.part(self, "box", Vector3(0, 0.95, BACK + 0.06), Vector3(HALF * 2, 0.09, 0.18), GOLD)
	for s in [-1, 1]:
		var x: float = HALF * s
		Props.solid(self, Vector3(x + 0.2 * s, 3, 0), Vector3(0.4, 6, 10))
		_clad(Vector3(x, TALL / 2, 0), Vector2(9.2, TALL), Vector3(0, -PI / 2 * s, 0), "capiton", Color("6a3f98"), 1.7)
		Props.part(self, "box", Vector3(x + 0.28 * s, TALL / 2, 0), Vector3(0.52, TALL, 9.2), PLUM)
		Props.part(self, "box", Vector3(x - 0.05 * s, 0.45, 0), Vector3(0.12, 0.9, 9.2), WOOD)
		Props.part(self, "box", Vector3(x - 0.06 * s, 0.95, 0), Vector3(0.18, 0.09, 9.2), GOLD)
		Props.part(self, "box", Vector3(x + 0.2 * s, TALL + 0.05, 0), Vector3(0.7, 0.22, 9.2), GOLD)
	# Tapis rond, un poisson d'or au milieu.
	for ring in [[5.6, GOLD, 0.012], [5.35, Color("5b1f3c"), 0.018], [4.2, GOLD, 0.024], [4.05, Color("7a2a4c"), 0.03]]:
		Props.part(self, "drum", Vector3(0, ring[2], 1.2), Vector3(ring[0], 0.02, ring[0] * 0.8), ring[1])
	Props.part(self, "ball", Vector3(-0.1, 0.04, 2.0), Vector3(1.0, 0.03, 0.5), GOLD)
	Props.part(self, "box", Vector3(0.5, 0.045, 2.0), Vector3(0.34, 0.02, 0.34), GOLD).rotation.y = PI / 4
	Props.part(self, "box", Vector3(0, 0.02, 4.0), Vector3(2.4, 0.05, 1.0), Color("e0782f"))
	Props.label(self, "CASINO", Vector3(0, 0.08, 4.0), 0.34, Color.WHITE).rotation.x = -PI / 2
	_flames = _chandelier(Vector3(0, 5.5, 1.6), 1.3)
	Props.lamp(self, Vector3(0, 4.9, 2.0), Color("ffc98c"), 11, 1.2)


# --- La fenêtre du portrait ---------------------------------------------------------

func _window() -> void:
	var at := Vector3(0, 3.0, BACK + 0.03)
	var wide := 3.5
	var tall := 4.3
	var view := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(wide, tall)
	view.mesh = quad
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/portrait.gdshader")
	paint.set_shader_parameter("art", _night())
	view.material_override = paint
	view.position = at
	add_child(view)
	for x in [-0.5, 0.0, 0.5]:
		Props.part(self, "box", at + Vector3(x * wide, 0, 0.05), Vector3(0.12 if x else 0.08, tall, 0.12), WOOD)
	for y in [-0.5, 0.16, 0.5]:
		Props.part(self, "box", at + Vector3(0, y * tall, 0.05), Vector3(wide + 0.12, 0.1, 0.12), WOOD)
	Props.part(self, "box", at + Vector3(0, -tall / 2 - 0.05, 0.14), Vector3(wide + 0.5, 0.14, 0.36), RIM)
	for s in [-1, 1]:
		_drape(Vector3((wide / 2 + 0.42) * s, 0, BACK + 0.35), 1.15, 5.25, Color("5d3580"))
	Props.part(self, "drum", at + Vector3(0, 2.42, 0.35), Vector3(0.12, wide + 2.5, 0.12), GOLD).rotation.z = PI / 2
	for i in 5:
		Props.part(self, "ball", at + Vector3((i - 2) * 1.12, 2.32, 0.42), Vector3(1.25, 0.95, 0.26), VELVET if i % 2 else Color("5d3580"))
	Props.lamp(self, at + Vector3(0, 0.4, 1.0), Color("9db4ff"), 7.0, 1.5)
	_spot(Vector3(0, 0, BACK + 1.2), 1.5, "Regarder par la fenêtre", func(): examine("La fenêtre", [
		"La lune, le volcan, le lac tout en bas. Mêmes rideaux, même vue que sur le portrait : c'est ici qu'il a posé.",
		"D'ici, on voit toutes les cheminées du village. Et la porte de chaque terrier."],
		[[at + Vector3(0, -0.5, 4.2), at + Vector3(0, -0.5, 0), 48.0], [at + Vector3(0.3, -0.6, 2.2), at + Vector3(0.2, -0.75, 0), 44.0]]))


## La nuit sur le Grand lac, en gros pixels.
static func _night() -> ImageTexture:
	if not _cloths.has("nuit"):
		var wide := 70
		var high := 86
		var image := Image.create_empty(wide, high, false, Image.FORMAT_RGB8)
		var moon := Vector2(46, 17)
		var shore := 60
		for y in high:
			for x in wide:
				var glow := clampf(1.0 - Vector2(x, y).distance_to(moon) / 42.0, 0.0, 1.0)
				var c := Color("1b2346").lerp(Color("44528c"), float(y) / shore * 0.55 + glow * 0.5)
				if Vector2(x, y).distance_to(moon) < 8.0:
					c = Color("fff3d0") if Vector2(x, y).distance_to(moon + Vector2(-2, -1)) < 7.0 else Color("e6d3ae")
				elif y < 40 and (x * 37 + y * 91) % 211 == 0:
					c = Color("cfd8ff")
				# Le volcan, et une braise au sommet.
				var slope := absf(x - 20.0) * 0.95 + 27.0
				if y > maxf(slope, 33.0) and y < shore:
					c = Color("1f1a36") if x < 20 else Color("2c2549")
					if y < 36:
						c = Color("e0672f")
				elif y > shore - 5 + 3.0 * sin(x * 0.35) and y < shore:
					c = Color("191a30")
				elif y >= shore:
					c = Color("23305f").lerp(Color("131a38"), float(y - shore) / (high - shore))
					# Le reflet de la lune.
					if absf(x - moon.x + 2.0 * sin(y * 1.7)) < 4.0 - (y - shore) * 0.06 and y % 3:
						c = Color("c9bfa6")
				image.set_pixel(x, y, c)
		# Agrandie pixel à pixel : la toile est lissée, pas l'image.
		image.resize(wide * 6, high * 6, Image.INTERPOLATE_NEAREST)
		_cloths["nuit"] = ImageTexture.create_from_image(image)
	return _cloths["nuit"]


# --- Le bureau ------------------------------------------------------------------------

func _desk() -> void:
	Props.solid(self, DESK + Vector3.UP * 0.6, Vector3(4.3, 1.2, 1.7))
	for s in [-1, 1]:
		Props.part(self, "box", DESK + Vector3(1.55 * s, 0.55, 0), Vector3(1.05, 1.1, 1.45), WOOD)
		Props.part(self, "box", DESK + Vector3(1.55 * s, 0.07, 0), Vector3(1.15, 0.14, 1.55), GOLD)
		Props.part(self, "box", DESK + Vector3(1.55 * s, 0.58, 0.74), Vector3(0.78, 0.72, 0.04), RIM)
		Props.part(self, "box", DESK + Vector3(1.55 * s, 0.58, 0.73), Vector3(0.86, 0.8, 0.03), GOLD)
	Props.part(self, "box", DESK + Vector3(0, 0.62, 0.42), Vector3(2.1, 0.92, 0.1), RIM)
	Props.part(self, "box", DESK + Vector3(0, 1.16, 0), Vector3(4.4, 0.12, 1.75), RIM)
	Props.part(self, "box", DESK + Vector3(0, 1.15, 0), Vector3(4.48, 0.06, 1.83), GOLD)
	Props.part(self, "box", DESK + Vector3(0, 1.225, 0.05), Vector3(2.2, 0.02, 1.15), Color("5b1f3c"))
	# Le tiroir, à peine entrouvert, côté visiteur.
	_drawer = Node3D.new()
	add_child(_drawer)
	_drawer.position = DESK + Vector3(0, 0.95, 0.5)
	Props.part(_drawer, "box", Vector3(0, 0, 0), Vector3(1.5, 0.28, 0.1), WOOD)
	Props.part(_drawer, "box", Vector3(0, 0, 0.055), Vector3(1.34, 0.16, 0.02), RIM)
	Props.part(_drawer, "ball", Vector3(0, 0, 0.1), Vector3(0.22, 0.1, 0.1), GOLD, true)
	Props.part(_drawer, "box", Vector3(0, -0.11, -0.4), Vector3(1.4, 0.05, 0.75), Color("33191d"))
	_lamp_of_the_house(DESK + Vector3(-1.75, 1.22, 0.1))
	# Les Fishodex à offrir, vierges.
	for i in 5:
		_book(DESK + Vector3(1.55 + 0.04 * sin(i * 2.1), 1.28 + i * 0.13, 0.02), 0.3 * sin(i * 1.7), preload("res://assets/models/fishodex.glb"))
	# Plume, encrier et téléphone.
	Props.part(self, "drum", DESK + Vector3(0.85, 1.29, -0.35), Vector3(0.2, 0.14, 0.2), Color("1c1526"))
	Props.part(self, "box", DESK + Vector3(0.93, 1.55, -0.35), Vector3(0.05, 0.5, 0.12), Color("e9ddf5")).rotation.z = -0.4
	Props.part(self, "box", DESK + Vector3(0.05, 1.245, 0.12), Vector3(0.62, 0.015, 0.8), Color("f3e6c8")).rotation.y = 0.12
	for i in 5:
		Props.part(self, "box", DESK + Vector3(0.03 + 0.01 * i, 1.256, -0.14 + 0.12 * i), Vector3(0.44, 0.006, 0.03), Color("6d5a8c")).rotation.y = 0.12
	Props.part(self, "box", DESK + Vector3(-0.82, 1.3, -0.2), Vector3(0.42, 0.16, 0.36), Color("241a30"))
	Props.part(self, "drum", DESK + Vector3(-0.82, 1.4, -0.16), Vector3(0.24, 0.05, 0.24), GOLD)
	Props.part(self, "box", DESK + Vector3(-0.82, 1.48, -0.26), Vector3(0.6, 0.09, 0.13), Color("241a30"))
	# Son fauteuil, tourné vers la fenêtre.
	var seat := DESK + Vector3(0, 0, -1.55)
	Props.pillar(self, seat, 0.55, 1.6)
	Props.part(self, "drum", seat + Vector3.UP * 0.25, Vector3(0.9, 0.5, 0.9), GOLD)
	Props.part(self, "box", seat + Vector3(0, 0.62, 0), Vector3(1.25, 0.3, 1.0), Color("5b1f3c"))
	Props.part(self, "box", seat + Vector3(0, 1.5, 0.42), Vector3(1.3, 1.7, 0.26), Color("7a2a4c"))
	Props.part(self, "ball", seat + Vector3(0, 2.32, 0.42), Vector3(1.3, 0.6, 0.27), Color("7a2a4c"))
	Props.part(self, "ball", seat + Vector3(0, 2.66, 0.42), Vector3(0.26, 0.26, 0.26), GOLD, true)
	for i in 6:
		Props.part(self, "ball", seat + Vector3(-0.35 + 0.35 * (i % 3), 1.3 + 0.55 * (i / 3), 0.56), Vector3.ONE * 0.09, GOLD, true)
	var top := DESK + Vector3(1.0, 1.35, 0)
	_spot(DESK + Vector3(1.75, 0, 1.6), 1.15, "Examiner la pile de carnets", func(): examine("Les carnets", [
		"Des Fishodex tout neufs. Pages blanches, reliure impeccable, il y en a pour des années.",
		"Sur chaque page de garde, la même phrase : « Le paradis vous attend au Terminus ! » Il les offre donc lui-même…"],
		[[top + Vector3(0.6, 1.5, 3.2), top + Vector3(0.5, 0.1, 0), 40.0], [top + Vector3(0.6, 1.0, 1.9), top + Vector3(0.55, 0.15, 0), 38.0]]))
	_spot(DESK + Vector3(0, 0, 1.6), 1.25, "Fouiller le tiroir", search_drawer)


## Lampe de banquier à abat-jour orange.
func _lamp_of_the_house(p: Vector3) -> void:
	Props.part(self, "drum", p + Vector3.UP * 0.03, Vector3(0.42, 0.07, 0.42), GOLD)
	Props.part(self, "drum", p + Vector3.UP * 0.32, Vector3(0.06, 0.6, 0.06), GOLD)
	Props.part(self, "drum", p + Vector3(0, 0.66, 0.06), Vector3(0.3, 0.72, 0.3), Color("ff8a3c"), true).rotation.z = PI / 2
	for s in [-1, 1]:
		Props.part(self, "drum", p + Vector3(0.37 * s, 0.66, 0.06), Vector3(0.33, 0.05, 0.33), GOLD).rotation.z = PI / 2
	Props.lamp(self, p + Vector3(0.1, 0.9, 0.8), Color("ff9d54"), 5.5, 2.0)


## Un livre posé à plat.
func _book(p: Vector3, turn: float, model: PackedScene) -> void:
	var book: Node3D = model.instantiate()
	add_child(book)
	Toon.apply(book)
	book.position = p
	book.rotation = Vector3(PI / 2, turn, 0)
	book.scale = Vector3.ONE * 0.95
	# Le modèle est debout, sa base à l'origine : on ramène son milieu sur la pile.
	book.position -= book.basis * Vector3(0, 0.43, 0)


# --- Les dossiers -----------------------------------------------------------------------

func _bookcase() -> void:
	Props.solid(self, CASE + Vector3.UP * 2, Vector3(1.0, 4, 3.4))
	Props.part(self, "box", CASE + Vector3(-0.35, 2.15, 0), Vector3(0.2, 4.3, 3.4), Color("2b181d"))
	for z in [-1.68, 1.68]:
		Props.part(self, "box", CASE + Vector3(0, 2.15, z), Vector3(0.9, 4.3, 0.14), WOOD)
	for i in 5:
		Props.part(self, "box", CASE + Vector3(0, 0.12 + i * 1.02, 0), Vector3(0.9, 0.12, 3.4), WOOD)
		Props.part(self, "box", CASE + Vector3(0.45, 0.12 + i * 1.02, 0), Vector3(0.04, 0.14, 3.4), GOLD)
	Props.part(self, "box", CASE + Vector3(0, 4.55, 0), Vector3(1.05, 0.5, 3.6), WOOD)
	Props.part(self, "box", CASE + Vector3(0, 4.83, 0), Vector3(1.12, 0.08, 3.7), GOLD)
	for shelf in 4:
		for i in 13:
			# La dernière place est vide : ce tome-là voyage avec lui.
			if shelf == 0 and i == 12:
				continue
			var tall := 0.66 + 0.05 * sin(shelf * 5.0 + i * 2.3)
			var at := CASE + Vector3(0.02, 0.18 + shelf * 1.02 + tall / 2, 1.42 - i * 0.237)
			Props.part(self, "box", at, Vector3(0.6, tall, 0.2), [Color("7a1f33"), Color("8d2b3f"), Color("66182c")][(shelf + i) % 3])
			for y in [-0.24, 0.16]:
				Props.part(self, "box", at + Vector3(0.302, y, 0), Vector3(0.01, 0.05 if y < 0 else 0.13, 0.15), GOLD)
	Props.label(self, "LAPINODEX", CASE + Vector3(0.56, 4.56, 0), 0.42, GOLD).rotation.y = PI / 2
	var low := CASE + Vector3(0.4, 0.75, -1.2)
	_spot(CASE + Vector3(1.6, 0, 0), 1.6, "Examiner les dossiers", func(): examine("Les dossiers", [
		"Des livres rouges, tous pareils, numérotés par année. Sur le dos, un seul mot : « Lapinodex ».",
		"Tu en ouvres un au hasard. Des portraits de lapins, page après page. Tous barrés de rouge.",
		"Une place est vide, tout au bout de l'étagère du bas. Le dernier tome est sorti."],
		[[CASE + Vector3(4.6, 2.6, 0.9), CASE + Vector3(0, 1.9, 0), 50.0], [CASE + Vector3(2.6, 2.6, 0.5), CASE + Vector3(0, 2.3, 0.3), 42.0], [low + Vector3(2.0, 0.5, 0.9), low + Vector3(0, -0.15, 0), 42.0]]))


func _safe() -> void:
	Props.solid(self, SAFE + Vector3.UP * 0.75, Vector3(1.5, 1.5, 1.5))
	Props.part(self, "box", SAFE + Vector3(-0.1, 0.82, 0), Vector3(1.35, 1.5, 1.4), Color("3d4258"))
	Props.part(self, "box", SAFE + Vector3(0.6, 0.82, 0), Vector3(0.08, 1.28, 1.18), Color("555c78"))
	Props.part(self, "drum", SAFE + Vector3(0.68, 0.95, -0.12), Vector3(0.52, 0.1, 0.52), GOLD, true).rotation.z = PI / 2
	Props.part(self, "drum", SAFE + Vector3(0.74, 0.95, -0.12), Vector3(0.3, 0.1, 0.3), Color("2a2d40")).rotation.z = PI / 2
	Props.part(self, "box", SAFE + Vector3(0.72, 0.6, 0.3), Vector3(0.08, 0.1, 0.4), GOLD)
	for s in [-1, 1]:
		Props.part(self, "ball", SAFE + Vector3(0.3, 0.08, 0.5 * s), Vector3.ONE * 0.26, GOLD)
	# Une pile de jetons oubliée dessus.
	for i in 6:
		Props.part(self, "drum", SAFE + Vector3(-0.05 + 0.03 * sin(i * 2.0), 1.6 + i * 0.07, 0.25), Vector3(0.34, 0.06, 0.34), Color("e0782f") if i % 2 else Color("f3e6c8"))
	var door := SAFE + Vector3(0.6, 0.85, 0)
	_spot(SAFE + Vector3(1.3, 0, 0), 1.4, "Examiner le coffre", func(): examine("Le coffre", [
		"Un coffre-fort à cadran. Fermé, évidemment.",
		"Tu colles une oreille contre la porte. Ça tinte comme des \ue000, beaucoup de \ue000. Peut-être bien les tiennes."],
		[[door + Vector3(3.0, 1.3, 1.6), door, 42.0], [door + Vector3(1.8, 0.4, 0.6), door, 38.0]]))


## La carte du lac, une punaise par terrier.
func _chart() -> void:
	Props.part(self, "box", CHART, Vector3(0.1, 2.5, 3.3), WOOD)
	Props.part(self, "box", CHART - Vector3(0.05, 0, 0), Vector3(0.06, 2.3, 3.1), GOLD)
	Props.part(self, "box", CHART - Vector3(0.08, 0, 0), Vector3(0.06, 2.16, 2.96), Color("e4cf9c"))
	var ink := func(y: float, z: float, tall: float, wide: float, color: Color, kind := "drum"):
		var spot := Props.part(self, kind, CHART + Vector3(-0.115, y, z), Vector3(tall, 0.012, wide), color)
		spot.rotation.z = PI / 2
	ink.call(0.1, 0.3, 1.0, 1.3, Color("7fa9b8"))
	ink.call(-0.55, -0.75, 0.6, 0.8, Color("7fa9b8"))
	ink.call(0.62, -0.9, 0.5, 0.6, Color("b98a5c"))
	ink.call(0.62, -0.9, 0.2, 0.24, Color("d0572f"))
	for i in 9:
		ink.call(-0.75 + 0.09 * i, 1.15 - 0.03 * i * i, 0.05, 0.11, Color("8a6a48"), "box")
	for i in 11:
		var at := Vector2([-0.7, 0.35, 0.75, -0.2, 0.05, -0.75, 0.8, -0.35, 0.3, -0.05, -0.62][i], -1.25 + 0.25 * i)
		Props.part(self, "ball", CHART + Vector3(-0.17, at.x, at.y), Vector3.ONE * 0.13, Color("d3283d"), true)
		if i != 4:
			for turn in [-1, 1]:
				Props.part(self, "box", CHART + Vector3(-0.13, at.x - 0.17, at.y), Vector3(0.02, 0.05, 0.26), Color("a51f30")).rotation.x = PI / 4 * turn
	_spot(CHART - Vector3(1.4, 0, 0), 1.7, "Examiner la carte", func(): examine("La carte", [
		"Le Grand lac et ses alentours, avec une punaise rouge plantée sur chaque terrier.",
		"Presque toutes sont barrées d'une croix. Presque : il en reste une, et tu reconnais très bien l'endroit."],
		[[CHART + Vector3(-4.4, 0.1, 0.4), CHART + Vector3(0, -0.35, 0), 46.0], [CHART + Vector3(-2.4, 0.0, 0.3), CHART + Vector3(0, -0.25, 0.1), 40.0]]))


func _aquarium() -> void:
	Props.solid(self, TANK + Vector3.UP, Vector3(2.4, 2, 1.0))
	Props.part(self, "box", TANK + Vector3(0, 0.45, 0), Vector3(2.3, 0.9, 0.9), WOOD)
	Props.part(self, "box", TANK + Vector3(0, 0.93, 0), Vector3(2.4, 0.08, 1.0), GOLD)
	Props.part(self, "box", TANK + Vector3(0, 1.55, -0.38), Vector3(2.1, 1.16, 0.04), Color("2b6f8f"), true)
	Props.part(self, "box", TANK + Vector3(0, 1.02, 0), Vector3(2.1, 0.12, 0.76), Color("d9b77c"))
	for i in 6:
		Props.part(self, "box", TANK + Vector3(-0.85 + 0.09 * (i % 3) + (1.4 if i > 2 else 0.0), 1.28, -0.2), Vector3(0.05, 0.36 + 0.14 * (i % 3), 0.05), Color("4fa069"))
	_fish = Sprite3D.new()
	_fish.texture = load(FishDB.image_path(0))
	_fish.pixel_size = 0.62 / _fish.texture.get_width()
	_fish.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	add_child(_fish)
	Props.part(self, "box", TANK + Vector3(0, 1.55, 0.38), Vector3(2.1, 1.16, 0.02), Color(0.6, 0.85, 1.0, 0.16))
	for s in [-1, 1]:
		Props.part(self, "box", TANK + Vector3(1.08 * s, 1.55, 0.38), Vector3(0.07, 1.2, 0.07), GOLD)
	Props.part(self, "box", TANK + Vector3(0, 2.17, 0), Vector3(2.3, 0.1, 0.92), GOLD)
	Props.lamp(self, TANK + Vector3(0, 1.8, 1.1), Color("7fd8ff"), 3.6, 1.4)
	var glass := TANK + Vector3(0, 1.45, 0.3)
	_spot(TANK + Vector3(0, 0, 1.4), 1.5, "Examiner l'aquarium", func(): examine("L'aquarium", [
		"Un poisson tourne en rond. Il s'arrête, colle son œil à la vitre, et te fait non de la tête.",
		"Sur l'étiquette : « Comptable »."],
		[[glass + Vector3(0.3, 0.5, 3.0), glass + Vector3(0, -0.25, 0), 42.0], [glass + Vector3(0, 0.1, 1.9), glass + Vector3(0, -0.2, 0), 40.0]]))


## Le dîner du patron, sous cloche.
func _trolley() -> void:
	Props.pillar(self, TROLLEY, 0.6, 1.1)
	for y in [0.32, 0.9]:
		Props.part(self, "box", TROLLEY + Vector3(0, y, 0), Vector3(1.0, 0.07, 1.5), GOLD)
		Props.part(self, "box", TROLLEY + Vector3(0, y + 0.04, 0), Vector3(0.9, 0.03, 1.4), Color("f1e9f5"))
	for x in [-0.42, 0.42]:
		for z in [-0.66, 0.66]:
			Props.part(self, "drum", TROLLEY + Vector3(x, 0.6, z), Vector3(0.06, 0.95, 0.06), GOLD)
			Props.part(self, "ball", TROLLEY + Vector3(x, 0.08, z), Vector3.ONE * 0.16, Color("2a2230"))
	Props.part(self, "drum", TROLLEY + Vector3(0, 0.98, -0.2), Vector3(0.88, 0.05, 0.88), Color("c9cfe0"))
	Props.part(self, "ball", TROLLEY + Vector3(0, 0.99, -0.2), Vector3(0.74, 0.86, 0.74), Color("dfe4f2"))
	Props.part(self, "ball", TROLLEY + Vector3(-0.17, 1.22, -0.05), Vector3(0.12, 0.2, 0.1), Color.WHITE, true)
	Props.part(self, "ball", TROLLEY + Vector3(0, 1.46, -0.2), Vector3.ONE * 0.13, GOLD, true)
	# Le pot de moutarde et un brin de thym.
	Props.part(self, "drum", TROLLEY + Vector3(0.1, 1.06, 0.5), Vector3(0.24, 0.24, 0.24), Color("e2b43a"))
	Props.part(self, "drum", TROLLEY + Vector3(0.1, 1.2, 0.5), Vector3(0.26, 0.05, 0.26), Color("8a2f3c"))
	for i in 4:
		Props.part(self, "ball", TROLLEY + Vector3(-0.28 + 0.07 * i, 0.98, 0.52 + 0.03 * i), Vector3(0.11, 0.07, 0.11), Color("6f9a55"))
	var lid := TROLLEY + Vector3(0, 1.15, 0)
	_spot(TROLLEY - Vector3(1.0, 0, 0), 1.35, "Examiner la cloche", func(): examine("La cloche", [
		"Une cloche en argent, encore tiède. Ça sent le thym et la moutarde.",
		"Lionel a dit de ne pas y toucher. Pour une fois, tu n'as même pas envie de savoir."],
		[[lid + Vector3(-2.6, 1.2, 1.9), lid, 40.0], [lid + Vector3(-1.5, 0.6, 1.0), lid, 38.0]]))


## Son chapeau de rechange et sa canne.
func _rack() -> void:
	Props.pillar(self, RACK, 0.35, 2.4)
	Props.part(self, "drum", RACK + Vector3.UP * 0.05, Vector3(0.7, 0.1, 0.7), WOOD)
	Props.part(self, "drum", RACK + Vector3.UP * 1.2, Vector3(0.1, 2.4, 0.1), WOOD)
	Props.part(self, "ball", RACK + Vector3.UP * 2.42, Vector3.ONE * 0.18, GOLD, true)
	for s in [-1, 1]:
		Props.part(self, "drum", RACK + Vector3(0.2 * s, 2.15, 0), Vector3(0.07, 0.42, 0.07), GOLD).rotation.z = -0.9 * s
	var hat := RACK + Vector3(0.34, 2.32, 0.05)
	Props.part(self, "drum", hat, Vector3(0.95, 0.06, 0.95), Color("9a6bd0"))
	Props.part(self, "drum", hat + Vector3.UP * 0.3, Vector3(0.58, 0.62, 0.58), Color("8455bd"))
	Props.part(self, "drum", hat + Vector3.UP * 0.09, Vector3(0.61, 0.14, 0.61), GOLD, true)
	Props.part(self, "drum", RACK + Vector3(-0.42, 0.75, 0.15), Vector3(0.08, 1.5, 0.08), Color("6b3d35")).rotation.z = 0.16
	Props.part(self, "ball", RACK + Vector3(-0.54, 1.52, 0.15), Vector3.ONE * 0.19, GOLD, true)


# --- La fouille -------------------------------------------------------------------------

func search_drawer() -> void:
	if Game.gps:
		await examine("Le tiroir", ["Vide, maintenant. Il reste une vieille carotte confite et un mouchoir brodé « D. M. »."], [_drawer_view()])
		return
	busy = true
	var player: CharacterBody3D = world.player
	player.set_controls_enabled(false)
	player.stop_momentum()
	player.hide()
	var view := _drawer_view()
	var close := _approach(view[0], view[1], view[2])
	await get_tree().create_timer(1.0).timeout
	Music.sfx("lever")
	var found := Node3D.new()
	_drawer.add_child(found)
	gps(found)
	found.position = Vector3(0, 0.03, -0.3)
	found.rotation = Vector3(-1.25, 0.2, 0)
	found.scale = Vector3.ONE * 0.55
	await create_tween().tween_property(_drawer, "position:z", _drawer.position.z + 0.95, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).finished
	await Dialogue.say("Le tiroir", [
		"Il n'était pas fermé à clé. Sous une pile de factures de bus… un petit écran qui clignote.",
		"Un seul point, tout au bout de la route, après le dernier arrêt."], 0.8)
	found.queue_free()
	player.show()
	var at: Vector3 = player.position - position - lounge.position
	_glide(close, at + Vector3(0, 4.4, 6.6), at + Vector3(0, 2.1, 0), 46.0, 0.6)
	Game.gps = true
	Game.save()
	await Obtained.show_off(world, "GPS du Terminus", "Le FishoBus peut maintenant t'y conduire.", gps)
	Game.changed.emit()
	eye.make_current()
	close.queue_free()
	busy = false


func _drawer_view() -> Array:
	return [DESK + Vector3(0.35, 3.0, 2.9), DESK + Vector3(0, 0.7, 1.05), 38.0]


## Le GPS du Don : violet et or, une route et un point qui clignote.
static func gps(root: Node3D) -> void:
	Props.part(root, "box", Vector3.ZERO, Vector3(0.9, 1.2, 0.2), GOLD)
	Props.part(root, "box", Vector3(0, 0, 0.03), Vector3(0.8, 1.1, 0.2), VELVET)
	Props.part(root, "box", Vector3(0, 0.12, 0.12), Vector3(0.68, 0.74, 0.04), Color("12301f"), true)
	Props.part(root, "drum", Vector3(0.32, 0.78, 0), Vector3(0.09, 0.42, 0.09), Color("241a30"))
	Props.part(root, "ball", Vector3(0.32, 1.02, 0), Vector3.ONE * 0.13, Color("e0782f"), true)
	for i in 7:
		var t := i / 6.0
		Props.part(root, "box", Vector3(-0.24 + 0.42 * t, -0.17 + 0.5 * t + 0.07 * sin(t * 7.0), 0.145), Vector3(0.075, 0.045, 0.01), Color("7df0a2"), true)
	Props.part(root, "ball", Vector3(0.21, 0.37, 0.15), Vector3(0.13, 0.13, 0.05), Color("ff4a55"), true)
	for i in 3:
		Props.part(root, "ball", Vector3(-0.24 + 0.24 * i, -0.41, 0.13), Vector3(0.13, 0.13, 0.08), [Color("ff4a55"), GOLD, Color("7df0a2")][i], true)


func _leave() -> void:
	busy = true
	lounge.back_from_office()


func _process(delta: float) -> void:
	_clock += delta
	var t := _clock if Game.motion else 0.0
	_fish.position = TANK + Vector3(0.6 * sin(t * 0.6), 1.55 + 0.1 * sin(t * 1.7), 0.05 + 0.18 * cos(t * 0.6))
	_fish.flip_h = cos(t * 0.6) > 0.0
	for i in _flames.size():
		_flames[i].scale.y = 0.24 + 0.05 * sin(t * 9.0 + i * 1.9)
	_browse()


func _unhandled_input(event: InputEvent) -> void:
	if busy or world.travelling or Transition.busy or Dialogue.active:
		return
	if event.is_action_pressed("interact") and _near:
		get_viewport().set_input_as_handled()
		_near.act.call()
