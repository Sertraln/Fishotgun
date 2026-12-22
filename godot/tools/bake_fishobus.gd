extends SceneTree
## Sculpte le Fishobus à partir de son pixel art (assets/textures/fish/fishobus.png) : chaque pixel
## devient un petit cube de la même couleur, et seule l'épaisseur est inventée ici.
## Enregistre assets/models/fishobus_{hull,tail,wheel}.res ; surface 0 = le modèle,
## surface 1 = sa silhouette sans arêtes, pour le contour.
## godot --headless --path godot --script res://tools/bake_fishobus.gd

const SPRITE := "res://assets/textures/fish/fishobus.png"
const PX := 0.055 # mètres par pixel
## Pixel du dessin placé à l'origine du modèle : milieu de la caisse, 1,18 m au-dessus du bas des roues.
const ORIGIN := Vector2(67.0, 62.55)
const DEEP := 19 # demi-épaisseur de la grille, en pixels

const OUTLINE := "602c2c"
const YELLOW := Color("f8bf4e")
const AMBER := Color("d29038")
const BROWN := Color("be772b")
const SKIN := Color("f1d3a8")
const BELLY := Color("d9b18a")
const GLASS := ["a2efd2", "80dfcf", "5ec1c7"]
const FISH := ["f1d3a8", "d9b18a", "371c28", "f1f6f0"]
const RUBBER := ["394a50", "151d28", "bbc3d0"]
## Colonnes du dessin : fin de la queue, début de la tête, roue avant.
const TAIL_END := 28
const HEAD := 95
const BODY := Vector2i(28, 105)
const WHEEL := Rect2i(38, 77, 7, 7)
const ARCHES := [41, 67, 95]

var art: Image


func _initialize() -> void:
	art = (load(SPRITE) as Texture2D).get_image()
	art.convert(Image.FORMAT_RGBA8)
	var err := _bake(_hull(), "hull", ORIGIN)
	if err == OK:
		err = _bake(_tail(), "tail", Vector2(TAIL_END, 74))
	if err == OK:
		err = _bake(_wheel(), "wheel", Vector2(WHEEL.position) + Vector2.ONE * 3.5)
	quit(err)


func _hue(x: int, y: int) -> String:
	var c := art.get_pixel(x, y)
	return c.to_html(false) if c.a > 0.1 else ""


# --- Volumes : { Vector3i(colonne, ligne, épaisseur) : [couleur de côté, couleur des autres faces] } ---

func _hull() -> Dictionary:
	var cells := {}
	for y in range(42, 81):
		var wide := _half(y)
		var span := _span(y)
		for x in range(span.x, span.y + 1):
			var side := _paint(x, y)
			var glazed := side.to_html(false) in GLASS
			# Coins arrondis à l'avant et à l'arrière.
			var end := mini(x - span.x, span.y - x)
			var round := 2 if end == 0 else 1 if end < 3 else 0
			for z in range(-wide + round, wide - round + 1):
				var skin := absi(z) == wide - round
				# Vitres en retrait d'un pixel, sur les côtés comme à l'avant et à l'arrière.
				if (glazed and skin and end > 2) or (end == 0 and _pane(z, y) != ""):
					continue
				cells[Vector3i(x, y, z)] = [side, _front(z, y, wide)]
	# La tête du poisson : à fleur de la caisse là où elle la recouvre, puis un museau qui s'affine vite.
	for x in range(HEAD, 118):
		var rows: Array[int] = []
		for y in range(66, 81):
			if _hue(x, y) in FISH:
				rows.append(y)
		if rows.is_empty():
			continue
		var middle := (rows[0] + rows[-1] + 1) / 2.0
		var tall := (rows[-1] - rows[0] + 2) / 2.0
		var thick := 2.6 + 8.0 * pow(clampf((117 - x) / 14.0, 0.0, 1.0), 1.2)
		for y in rows:
			var bulge := thick * sqrt(maxf(1.0 - pow((y + 0.5 - middle) / tall, 2.0), 0.0))
			var reach := _half(y) if x < 104 else maxi(roundi(bulge), 2)
			var skin := BELLY if y >= 78 or (y >= 76 and x < 100) else SKIN
			for z in range(-reach, reach + 1):
				# L'avant de la caisse garde ses couleurs autour du museau.
				cells[Vector3i(x, y, z)] = [Color(_hue(x, y)), _front(z, y, reach) if x < 104 else Color(_hue(x, y)) if absi(z) > reach - 4 else skin]
	return cells


## Demi-largeur de la caisse, ligne par ligne : toit bombé qui déborde, vitres en retrait, ceinture.
func _half(y: int) -> int:
	if y < 45:
		return [10, 13, 14][y - 42]
	if y < 49:
		return 15
	if y < 65:
		return 14
	if y < 69 or y == 71:
		return 15
	return 14 if y < 78 else 13


## Première et dernière colonne de la caisse. La tête cache le bas de l'avant.
func _span(y: int) -> Vector2i:
	var left := BODY.x
	while _hue(left, y) in ["", OUTLINE] or _hue(left, y) in FISH:
		left += 1
	var right := BODY.y
	while _hue(right, y) in ["", OUTLINE] or _hue(right, y) in FISH or _hue(right, y) in RUBBER:
		right -= 1
	return Vector2i(left, right if y < 67 else 103)


## Couleur du dessin ; derrière les roues et la tête, celle de la caisse.
func _paint(x: int, y: int) -> Color:
	var hue := _hue(x, y)
	if hue in RUBBER:
		return Color(OUTLINE)
	while hue in FISH or hue == OUTLINE or hue == "" or hue in RUBBER:
		x -= 1
		hue = _hue(x, y)
	return Color(hue)


## Pare-brise et lunette : deux fenêtres du dessin côte à côte. Vide en dehors.
func _pane(z: int, y: int) -> String:
	var at := absi(z) - 1
	if y < 53 or y > 64 or at < 0 or at > 11:
		return ""
	var hue := _hue(31 + (at if z > 0 else 11 - at), y)
	return hue if hue in GLASS else ""


## Couleur des faces avant et arrière : les bandes du dessin font le tour du bus.
func _front(z: int, y: int, wide: int) -> Color:
	if y < 45 or (y < 48 and absi(z) > wide - 3):
		return YELLOW
	var at := absi(z) - 1
	if y >= 53 and y <= 64:
		if at >= 0 and at <= 11:
			return Color(_hue(31 + (at if z > 0 else 11 - at), y))
		return BROWN if at < 0 else AMBER
	return AMBER if y < 53 else Color(_hue(50 if y < 77 else 48, y))


func _tail() -> Dictionary:
	var cells := {}
	for x in range(8, TAIL_END + 2):
		for y in range(60, 82):
			if not _hue(x, y) in FISH:
				continue
			# De plus en plus fine vers le bout des nageoires.
			var reach := roundi(lerpf(2.0, 8.0, pow(clampf((x - 14) / 15.0, 0.0, 1.0), 1.6)))
			for z in range(-reach, reach + 1):
				cells[Vector3i(x, y, z)] = [Color(_hue(x, y)), Color(_hue(x, y))]
	return cells


func _wheel() -> Dictionary:
	var cells := {}
	for x in range(WHEEL.position.x, WHEEL.end.x):
		for y in range(WHEEL.position.y, WHEEL.end.y):
			if not _hue(x, y) in RUBBER:
				continue
			for z in range(-2, 3):
				cells[Vector3i(x, y, z)] = [Color(_hue(x, y)), Color("151d28")]
	return cells


# --- Maillage ---------------------------------------------------------------------

const WAYS := [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.BACK, Vector3i.FORWARD]


func _bake(cells: Dictionary, title: String, origin: Vector2) -> Error:
	var mesh := ArrayMesh.new()
	_skin(mesh, cells, origin, false)
	_skin(mesh, cells, origin, true)
	print("%s : %d cubes, %d et %d sommets, boîte %s" % [title, cells.size(), mesh.surface_get_array_len(0), mesh.surface_get_array_len(1), mesh.get_aabb()])
	return ResourceSaver.save(mesh, "res://assets/models/fishobus_%s.res" % title, ResourceSaver.FLAG_COMPRESS)


## Faces visibles, regroupées en rectangles d'une même couleur. « outline » : sans couleur,
## avec des normales adoucies pour que le contour ne s'ouvre pas aux arêtes.
func _skin(mesh: ArrayMesh, cells: Dictionary, origin: Vector2, outline: bool) -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for way: Vector3i in WAYS:
		# Axes du plan de la face.
		var n := way.abs().max_axis_index()
		var u := (n + 1) % 3
		var v := (n + 2) % 3
		var slices := {}
		for at: Vector3i in cells:
			# L'axe Y du dessin descend.
			var beside := at + Vector3i(way.x, -way.y, way.z)
			if cells.has(beside):
				continue
			if not slices.has(at[n]):
				slices[at[n]] = {}
			var paint: Array = cells[at]
			slices[at[n]][Vector2i(at[u], at[v])] = Color.WHITE if outline else paint[0] if n == 2 else paint[1]
		for depth: int in slices:
			var left: Dictionary = slices[depth]
			var keys := left.keys()
			keys.sort()
			for from: Vector2i in keys:
				if not left.has(from):
					continue
				var hue: Color = left[from]
				var size := Vector2i.ONE
				while left.get(from + Vector2i(0, size.y)) == hue:
					size.y += 1
				while range(size.y).all(func(k): return left.get(from + Vector2i(size.x, k)) == hue):
					size.x += 1
				for a in size.x:
					for b in size.y:
						left.erase(from + Vector2i(a, b))
				var corners: Array[Vector3] = []
				for c: Vector2i in [Vector2i.ZERO, Vector2i(size.x, 0), size, Vector2i(0, size.y)]:
					var p := Vector3()
					p[n] = depth + (1 if (way[n] > 0) != (n == 1) else 0)
					p[u] = from.x + c.x
					p[v] = from.y + c.y
					corners.append(Vector3(p.x - origin.x, origin.y - p.y, p.z - 0.5) * PX)
				# Sens des triangles : la face regarde vers l'extérieur.
				if (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(Vector3(way)) > 0.0:
					corners.reverse()
				for k: int in [0, 1, 2, 0, 2, 3]:
					verts.append(corners[k])
					normals.append(Vector3(way))
					colors.append(hue)
	if outline:
		var soft := {}
		for i in verts.size():
			var key := Vector3i((verts[i] / PX * 2.0).round())
			soft[key] = soft.get(key, Vector3.ZERO) + normals[i]
		for i in verts.size():
			normals[i] = (soft[Vector3i((verts[i] / PX * 2.0).round())] as Vector3).normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	if not outline:
		arrays[Mesh.ARRAY_COLOR] = colors
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.index()
	st.commit(mesh)
