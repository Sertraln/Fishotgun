extends SceneTree
## Peint le fond de carte du carnet, pour tout le pays, à 2 pixels par mètre : mêmes couleurs et mêmes polygones que le
## monde, en plus gros, et le toit de ce qui est bâti dans les nouvelles zones. Le sol se lit dans les tables
## (Pays.height, shore.png, paths.png, stones.res) ; ce qui pousse dessus, dans le monde lui-même (_plants).
## À lancer après bake_pays.gd, bake_shore.gd, bake_paths.gd, bake_stones.gd et bake_semis.gd.
## godot --path godot --script res://tools/bake_atlas.gd   (avec un affichage : sans lui, les lots semés ne se relisent pas)

const SIDE := 1362
## Le bleu du village et de la mer : profond, moyen, clair. Les autres lacs : World.WATERS.
const BLUE := [Color(0.055, 0.265, 0.490), Color(0.090, 0.385, 0.600), Color(0.235, 0.610, 0.720)]
## Les zones de chaque lac : un coin de carte va toujours à un lac de sa zone.
const HOMES := {1: Pays.VOLCAN, 7: Pays.VOLCAN, 8: Pays.VOLCAN, 6: Pays.GLACE, Pays.GLACONS: Pays.GLACE, Pays.GRAND_SIROP: Pays.RUCHE,
	Pays.CARAMEL: Pays.RUCHE, Pays.PAPRIKA: Pays.DESERT, Pays.CURCUMA: Pays.DESERT, Pays.MIROIR: Pays.MINE}
## Les toits, vus de haut.
const ROOFS := {Pays.VOLCAN: Color("4a3a44"), Pays.GLACE: Color("f4fbff"), Pays.RUCHE: Color("f0a92c"), Pays.DESERT: Color("d98a55"), Pays.MINE: Color("8a6242")}

## Finesse des plantes vues de dessus, en pixels par mètre.
const FINE := 10.0

var trails: Image
var blades: Image
var soil: Image
var stones: Image
var cells: Image
var slabs: Image
var sheets: Image
var shore: Image
var waters: Dictionary
var roofs := []


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	shore = Trails.SHORE.get_image()
	trails = Trails.MASK.get_image()
	blades = Trails.GRASS_MOSAIC.get_image()
	soil = Trails.DIRT_MOSAIC.get_image()
	stones = Trails.STONES.get_image()
	cells = Trails.STONE_CELLS.get_image()
	slabs = Trails.PAVING_MOSAIC.get_image()
	sheets = Trails.WATER_MOSAIC.get_image()
	waters = load("res://scripts/world.gd").WATERS
	for plot: Array in Bourgs.plots():
		# Rien au centre : la maison sous sa bâche doit se découvrir à pied.
		if minf(plot[2].x, plot[2].y) > 1.3 and not plot[3] in ["palmier", "rails", "sechoir"] and Pays.zone(plot[0].x, plot[0].y) != Pays.CENTRE:
			roofs.append(plot)
	# Lues une fois avant de partager le travail entre les cœurs.
	Volcano._noise(Vector2.ZERO)
	Glacier._noise(Vector2.ZERO)
	Pays.height(0, 0)
	Pays.zone(0, 0)
	var rows: Array[PackedColorArray] = []
	rows.resize(SIDE)
	var task := WorkerThreadPool.add_group_task(func(z: int):
		var row := PackedColorArray()
		row.resize(SIDE)
		for x in SIDE:
			row[x] = _paint(x, z)
		rows[z] = row, SIDE)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var img := Image.create(SIDE, SIDE, false, Image.FORMAT_RGB8)
	for z in SIDE:
		for x in SIDE:
			img.set_pixel(x, z, rows[z][x])
	await _plants(img)
	var err: Error = img.save_png("res://assets/ui/atlas.png")
	# Tout autour, la mer, à un pixel tous les 2 m.
	var sea := Image.create(600, 600, false, Image.FORMAT_RGB8)
	for i in 600 * 600:
		sea.set_pixel(i % 600, i / 600, _water(12.0, sheets.get_pixel(i % 600 * 4 % 256, i / 600 * 4 % 256), BLUE))
	if err == OK:
		err = sea.save_png("res://assets/ui/atlas_far.png")
	if err == OK:
		err = _share_out()
	quit(err)


## Sapins, fleurs, cactus, rochers : chacun vu de dessus, à sa vraie place, du plus bas au plus haut.
func _plants(img: Image) -> void:
	root.get_node("Game").profile = "user://atlas.cfg"
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	world.preview = true
	root.add_child(world)
	await world.built
	var all := []
	for woods: String in ["Trees", "Groves", "Semis/Sapins"]:
		for tree: Node3D in world.get_node(woods).get_children():
			var at := Vector2(tree.global_position.x, tree.global_position.z)
			# Les mêmes que le jeu couvre de neige (semis.gd, world.gd).
			all.append(["pine", tree.global_transform, Pays.zone(at.x, at.y) == Pays.GLACE if woods == "Semis/Sapins" else Glacier.snow(at.x, at.y) > 0.5])
	for one: Array in Bourgs.all():
		if one[0] == "palmier":
			all.append([one[0], Transform3D(Basis(Vector3.UP, one[2]).scaled(Vector3.ONE * float(one[3])), Vector3(one[1].x, Pays.height(one[1].x, one[1].y), one[1].y)), false])
	for lot: MultiMeshInstance3D in world.get_node("Semis").find_children("*", "MultiMeshInstance3D", true, false):
		var model := String(lot.name).rsplit("_", true, 2)[0]
		# Le gravier ne ferait que du bruit.
		if model.begins_with("cailloux") or model.begins_with("eclats"):
			continue
		for i in lot.multimesh.instance_count if ResourceLoader.exists("res://assets/models/%s.glb" % model) else 0:
			all.append([model, lot.global_transform * lot.multimesh.get_instance_transform(i), false])
	var looks := {}
	for one: Array in all:
		if not looks.has(one[0]):
			looks[one[0]] = _from_above(one[0])
		one.append(one[1].origin.y + looks[one[0]][1] * one[1].basis.y.length())
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[3] < b[3])
	for one: Array in all:
		_stamp(img, looks[one[0]][0], one[1], one[2])
	print("ATLAS ", all.size(), " plantes")
	world.queue_free()


## Un modèle vu de dessus : son image, centrée sur son pied, et sa hauteur. Plus c'est haut, plus c'est clair.
func _from_above(model: String) -> Array:
	var scene: Node3D = load("res://assets/models/%s.glb" % model).instantiate()
	var faces := []
	var wide := 0.0
	var tall := 0.01
	for view: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var place := view.transform
		var up := view.get_parent()
		while up is Node3D:
			place = up.transform * place
			up = up.get_parent()
		for s in view.mesh.get_surface_count():
			var paint := view.mesh.surface_get_material(s) as BaseMaterial3D
			var art: Image = paint.albedo_texture.get_image() if paint.albedo_texture else null
			if art and art.is_compressed():
				art.decompress()
			var parts := view.mesh.surface_get_arrays(s)
			var points: PackedVector3Array = place * (parts[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			for p in points:
				wide = maxf(wide, maxf(absf(p.x), absf(p.z)))
				tall = maxf(tall, p.y)
			faces.append([points, parts[Mesh.ARRAY_TEX_UV], parts[Mesh.ARRAY_INDEX], art, paint.albedo_color])
	scene.free()
	var side := ceili(wide * FINE) * 2 + 2
	var look := Image.create(side, side, false, Image.FORMAT_RGBA8)
	var tops := PackedFloat32Array()
	tops.resize(side * side)
	tops.fill(-INF)
	for part: Array in faces:
		var order: PackedInt32Array = part[2] if part[2] else PackedInt32Array(range(part[0].size()))
		for t in range(0, order.size(), 3):
			var a: Vector3 = part[0][order[t]]
			var ab: Vector3 = part[0][order[t + 1]] - a
			var ac: Vector3 = part[0][order[t + 2]] - a
			# Assez de points pour ne pas laisser de trou.
			var n := ceili(maxf(maxf(Vector2(ab.x, ab.z).length(), Vector2(ac.x, ac.z).length()), Vector2(ac.x - ab.x, ac.z - ab.z).length()) * FINE * 1.5) + 1
			for i in n + 1:
				for j in n + 1 - i:
					var u := float(i) / n
					var v := float(j) / n
					var p := a + ab * u + ac * v
					var x := int(p.x * FINE + side / 2.0)
					var z := int(p.z * FINE + side / 2.0)
					if p.y <= tops[z * side + x]:
						continue
					var c: Color = part[4]
					if part[3]:
						var uv: Vector2 = part[1][order[t]] * (1.0 - u - v) + part[1][order[t + 1]] * u + part[1][order[t + 2]] * v
						c *= part[3].get_pixel(posmod(int(uv.x * part[3].get_width()), part[3].get_width()), posmod(int(uv.y * part[3].get_height()), part[3].get_height()))
						if c.a < 0.5:
							continue
					tops[z * side + x] = p.y
					c = c * lerpf(0.74, 1.1, clampf(p.y / tall, 0.0, 1.0))
					c.a = 1.0
					look.set_pixel(x, z, c.clamp())
	# Vu du dessus, un sapin n'est qu'aiguilles : on ne garde que ses trois étages, du bord sombre à la pointe claire.
	for i in side * side if model == "pine" else 0:
		var far := Vector2(i % side - side / 2.0, i / side - side / 2.0).length() / (wide * FINE)
		look.set_pixel(i % side, i / side, Color(0, 0, 0, 0) if far > 0.95 else Color("1d5a40") if far > 0.66 else Color("2f8052") if far > 0.32 else Color("6cc07a"))
	return [look, tall]


## Pose une plante sur la carte, son ombre d'abord, un pixel plus bas à droite. Un sapin de la Banquise a sa neige.
func _stamp(img: Image, look: Image, pose: Transform3D, snowy: bool) -> void:
	var size := pose.basis.x.length()
	var turn := Vector2(pose.basis.x.x, pose.basis.x.z).angle()
	var mid := (Vector2(pose.origin.x, pose.origin.z) + Vector2.ONE * Trails.SPAN / 2.0) * 2.0
	var reach := ceili(look.get_width() / FINE * size * 1.42)
	var snow := 0.62 if snowy else 0.0
	var dots := {}
	for z in range(floori(mid.y) - reach, floori(mid.y) + reach + 1):
		for x in range(floori(mid.x) - reach, floori(mid.x) + reach + 1):
			var sum := Color(0, 0, 0, 0)
			for k in 9:
				var off := (Vector2(x + k % 3 / 3.0 + 1.0 / 6.0, z + k / 3 / 3.0 + 1.0 / 6.0) - mid).rotated(-turn) / 2.0 / size * FINE + Vector2.ONE * look.get_width() / 2.0
				if Rect2(Vector2.ZERO, look.get_size()).has_point(off):
					sum += look.get_pixelv(Vector2i(off)) * Color(1, 1, 1, 1)
			if sum.a >= 4.0 and x >= 0 and z >= 0 and x < SIDE and z < SIDE:
				var c := sum / sum.a
				dots[Vector2i(x, z)] = c.lerp(Color(0.93, 0.97, 1.0), snow * smoothstep(0.1, 0.45, c.get_luminance() + 0.15))
	for at: Vector2i in dots:
		var under := at + Vector2i.ONE
		if not dots.has(under) and under.x < SIDE and under.y < SIDE:
			img.set_pixelv(under, img.get_pixelv(under) * 0.70)
	for at: Vector2i in dots:
		img.set_pixelv(at, dots[at])


func _spot(x: int, z: int) -> Vector2:
	return Vector2(x + 0.5, z + 0.5) / 2.0 - Vector2.ONE * Trails.SPAN / 2.0


## Niveau de l'eau, comme World.water_level.
static func _level(at: Vector2) -> float:
	if Volcano.high(at.x, at.y):
		return Volcano.LEVEL
	var pool := Pays.lake(at.x, at.y)
	return Pays.level(pool) if pool else Glacier.LEVEL if Glacier.frozen(at.x, at.y) else -0.333


func _paint(x: int, z: int) -> Color:
	var at := _spot(x, z)
	var h := Pays.height(at.x, at.y)
	if Glacier.iced(at.x, at.y):
		return Color(0.93, 0.98, 1.0)
	if Bridge.over(at.x, at.y):
		return _planks(at)
	for plot: Array in roofs:
		if absf(plot[0].x - at.x) < 14.0 and absf(plot[0].y - at.y) < 14.0:
			var gap: float = Bourgs.gap(at, plot)
			if gap < 0.0:
				var tint: Color = ROOFS.get(Pays.zone(plot[0].x, plot[0].y), Color("4a3a44"))
				# Deux pans : l'un prend le soleil, l'autre non.
				return tint.darkened(0.45) if gap > -0.5 else tint if ((at - plot[0]) as Vector2).rotated(plot[1]).x < 0.0 else tint.darkened(0.14)
	var low := h < _level(at)
	if low:
		var look := BLUE
		if Volcano.high(at.x, at.y):
			look = waters[1]
		elif Pays.lake(at.x, at.y):
			look = waters[Pays.lake(at.x, at.y)]
		elif Glacier.frozen(at.x, at.y):
			look = waters[6]
		return _water(shore.get_pixel(x, z).r * 12.0, sheets.get_pixel(x * 2 % 256, z * 2 % 256), look)
	# Le relief : les pentes tournées vers le haut à gauche prennent le soleil.
	var lean := Pays.height(at.x + 1, at.y) - Pays.height(at.x - 1, at.y) + Pays.height(at.x, at.y + 1) - Pays.height(at.x, at.y - 1)
	return _soil(x, z, at, h) * (1.0 + 0.035 * clampf(lean, -4.0, 4.0))


## La terre ferme. La zone se lit au centre du polygone : à la frontière, il change de couleur d'un bloc.
func _soil(x: int, z: int, at: Vector2, h: float) -> Color:
	var m := blades.get_pixel(x % 128, z % 128)
	var luck := fmod(m.g * 11.7, 1.0)
	var rocky := shore.get_pixel(x, z).a * 0.5
	var mid := at + Vector2(int(m.b * 255.0 - 128.0) / 4, int(m.a * 255.0 - 128.0) / 4) / 2.0 if m.r > 0.004 else at
	var zone := Pays.zone(mid.x, mid.y)
	if zone in [Pays.RUCHE, Pays.DESERT, Pays.MINE]:
		return _far_land(zone, x, z, at, h, rocky, m)
	var burnt := Volcano.shape(at.x, at.y, 0.0)
	if at.distance_to(Geometry2D.get_closest_point_to_segment(at, Volcano.LIP[0], Volcano.LIP[1])) < 4.2 and burnt.x > 0.0:
		return Color(0.93, 0.98, 0.98) if (x * 3 + z) % 7 < 4 else Color(0.62, 0.86, 0.93)
	if luck < burnt.y * 1.3 - 0.15:
		return _burnt(x, z, h, burnt.z)
	var frost := Glacier.shape(at.x, at.y, 0.0)
	if zone == Pays.GLACE or luck < frost.y * 1.3 - 0.15:
		return _snow(x, z, frost.z, rocky)
	if _near_water(x, z):
		return Color(0.91, 0.79, 0.55)
	if rocky > 0.27:
		return _rock(Vector3(at.x, h, at.y))
	if Trails.on_paving(at.x, at.y):
		return _paving(slabs.get_pixel(x * 6 % 256, z * 6 % 256))
	return _ground(x, z, h)


## La Ruche, le Désert et la Mine : les teintes de terrain.gdshader, en aplats.
func _far_land(zone: int, x: int, z: int, at: Vector2, h: float, rocky: float, m: Color) -> Color:
	var luck := fmod(m.g * 11.7, 1.0)
	var seam := m.r <= 0.004
	var steep := rocky > 0.24 + 0.08 * luck
	var c: Color
	var road: Color
	match zone:
		Pays.RUCHE:
			road = Color(0.98, 0.90, 0.68)
			c = Color(0.74, 0.72, 0.30).lerp(Color(0.88, 0.77, 0.35), luck)
			if steep:
				c = Color(0.80, 0.52, 0.14).lerp(Color(0.95, 0.69, 0.24), luck)
			elif _near_water(x, z):
				c = Color(1.0, 0.86, 0.50)
		Pays.DESERT:
			road = Color(1.0, 0.90, 0.72)
			c = Color(0.92, 0.67, 0.39).lerp(Color(0.96, 0.74, 0.46), luck)
			if steep:
				c = Color(0.72, 0.36, 0.22) if fmod(h * 0.45 + luck * 0.3, 1.0) < 0.5 else Color(0.84, 0.50, 0.30)
			elif _near_water(x, z):
				c = Color(1.0, 0.86, 0.62)
			elif sin(at.x * 0.55 + at.y * 1.2 + 3.0 * sin(at.x * 0.045)) > 0.86:
				c = c.darkened(0.07)
		_:
			road = Color(0.80, 0.75, 0.68)
			c = Color(0.56, 0.58, 0.625).lerp(Color(0.64, 0.655, 0.69), luck)
			if steep:
				c = Color(0.40, 0.44, 0.545).lerp(Color(0.50, 0.545, 0.64), luck)
			elif _near_water(x, z):
				c = Color(0.76, 0.80, 0.86)
			c = c.lerp(Color(0.92, 0.95, 0.99), smoothstep(17.0, 21.0, h + 4.0 * luck))
	c = c.lerp(road, smoothstep(0.22, 0.42, trails.get_pixel(x, z).r))
	return c * 0.95 if seam else c


## Partage la carte entre les lacs (areas.png, un pixel par mètre) : chaque coin va au lac le plus proche de sa zone, la mer
## au plus proche tout court. Autour de la place, et du terrier jusqu'à la place, c'est le village, connu dès le départ.
func _share_out() -> Error:
	const SPAN := 681
	const COUNT := SPAN * SPAN
	var home := func(lake: int) -> int: return HOMES.get(lake, Pays.CENTRE)
	var owner_of := PackedInt32Array()
	owner_of.resize(COUNT)
	owner_of.fill(-1)
	var source := PackedVector2Array()
	source.resize(COUNT)
	var place := PackedByteArray()
	place.resize(COUNT)
	var wet := PackedByteArray()
	wet.resize(COUNT)
	for i in COUNT:
		var at := Vector2(i % SPAN, i / SPAN) - Vector2.ONE * 340.0
		var zone := Pays.zone(at.x, at.y)
		if zone == Pays.CENTRE:
			zone = Pays.VOLCAN if Volcano.shape(at.x, at.y, 0.0).x > 1.5 else Pays.GLACE if Glacier.shape(at.x, at.y, 0.0).y > 0.3 else zone
		place[i] = zone
		wet[i] = 1 if zone != Pays.MER and shore.get_pixel(i % SPAN * 2, i / SPAN * 2).r > 0.0 else 0
	# L'eau de chaque lac, à partir du point de son nom.
	# Par le nœud : les autoloads n’existent pas encore quand un outil est compilé.
	var lakes: Dictionary = root.get_node("FishDB").LAKES
	for lake: int in lakes:
		var line: Array[int] = []
		var heart: Vector2 = lakes[lake][2] + Vector2.ONE * 340.0
		var best := INF
		for i in COUNT:
			if wet[i] and Vector2(i % SPAN, i / SPAN).distance_to(heart) < best:
				best = Vector2(i % SPAN, i / SPAN).distance_to(heart)
				line = [i]
		while line:
			var i: int = line.pop_back()
			if owner_of[i] != -1:
				continue
			owner_of[i] = lake
			source[i] = Vector2(i % SPAN, i / SPAN)
			for d: int in [-1, 1, -SPAN, SPAN]:
				var j := i + d
				if j >= 0 and j < COUNT and absi(j % SPAN - i % SPAN) < 2 and owner_of[j] == -1 and wet[j]:
					line.append(j)
	for turn in 2:
		for back in [false, true]:
			var way := 1 if back else -1
			for n in COUNT:
				var i := COUNT - 1 - n if back else n
				var p := Vector2(i % SPAN, i / SPAN)
				if owner_of[i] != -1 and source[i] == p:
					continue
				for d: Vector2i in [Vector2i(way, 0), Vector2i(0, way), Vector2i(way, way), Vector2i(-way, way)]:
					var a := int(p.x) + d.x
					var b := int(p.y) + d.y
					if a < 0 or b < 0 or a >= SPAN or b >= SPAN:
						continue
					var j := b * SPAN + a
					if owner_of[j] == -1 or place[i] != Pays.MER and home.call(owner_of[j]) != place[i]:
						continue
					if owner_of[i] == -1 or p.distance_to(source[j]) < p.distance_to(source[i]):
						owner_of[i] = owner_of[j]
						source[i] = source[j]
	var bends := FastNoiseLite.new()
	bends.frequency = 0.05
	var img := Image.create(SPAN, SPAN, false, Image.FORMAT_L8)
	for i in COUNT:
		var at := Vector2(i % SPAN, i / SPAN) - Vector2.ONE * 340.0
		var who := maxi(owner_of[i], 0)
		if not wet[i] and minf(at.distance_to(Vector2(-22, -9)) - 25.0, at.distance_to(Geometry2D.get_closest_point_to_segment(at, Vector2(-55, -17), Vector2(-30, -9))) - 11.0) < 6.0 * bends.get_noise_2dv(at):
			who = Trails.VILLAGE
		img.set_pixel(i % SPAN, i / SPAN, Color8(who * 12, who * 12, who * 12))
	return img.save_png("res://assets/ui/areas.png")


## Le volcan vu de haut : cendre sombre, plus claire vers le cratère, et lave.
func _burnt(x: int, z: int, h: float, lava: float) -> Color:
	if lava > 0.3:
		return Color(1.0, 0.62, 0.2) if lava > 0.8 else Color(0.86, 0.29, 0.1)
	var m := blades.get_pixel(x % 128, z % 128)
	var c := Color(0.36, 0.315, 0.345).lerp(Color(0.24, 0.20, 0.23), clampf((h - Volcano.HEIGHT) / Volcano.CONE, 0.0, 1.0))
	if h < Volcano.HEIGHT - 0.6:
		c = c.darkened(0.25)
	c = c.lerp(Color(0.60, 0.50, 0.44), smoothstep(0.2, 0.5, trails.get_pixel(x, z).r))
	return c * (1.0 + 0.16 * fmod(m.g * 11.7, 1.0)) if m.r > 0.004 else c * 0.86


## La Banquise vue de haut : neige en plaques, roche bleue sur les pentes, glace au bord de l'eau, chemins tassés.
func _snow(x: int, z: int, ice: float, rocky: float) -> Color:
	var m := blades.get_pixel(x % 128, z % 128)
	var luck := fmod(m.g * 11.7, 1.0)
	var c := Color(0.88, 0.93, 0.985).lerp(Color(0.965, 0.985, 1.0), luck)
	if rocky > 0.22 + 0.12 * luck:
		c = Color(0.42, 0.49, 0.64).lerp(Color(0.54, 0.61, 0.74), luck)
	c = c.lerp(Color(0.70, 0.88, 0.95), ice)
	c = c.lerp(Color(0.70, 0.77, 0.88), 0.9 * smoothstep(0.22, 0.45, trails.get_pixel(x, z).r))
	return c if m.r > 0.004 else c * 0.96


## Écume contre la rive, puis eau claire, puis bleu profond avec quelques nappes.
func _water(dist: float, plate: Color, look: Array) -> Color:
	if dist < 0.6:
		return look[3] if look.size() > 3 else Color(0.80, 0.92, 0.92)
	var c: Color = look[2].lerp(look[1], smoothstep(0.6, 3.0, dist))
	c = c.lerp(look[0], smoothstep(3.0, 11.0, dist))
	if plate.r > 0.04:
		c = c.lerp(look[1].lerp(look[2], 0.6), 0.10 + 0.16 * fmod(plate.g * 5.3, 1.0))
	return c


## Un liseré de sable d'un mètre côté terre.
func _near_water(x: int, z: int) -> bool:
	for b in range(maxi(0, z - 2), mini(shore.get_height(), z + 3)):
		for a in range(maxi(0, x - 2), mini(shore.get_width(), x + 3)):
			if shore.get_pixel(a, b).r > 0.0:
				return true
	return false


## Herbe en polygones ; sur les chemins, ils se retirent et laissent voir la terre.
func _ground(x: int, z: int, h: float) -> Color:
	var m := blades.get_pixel(x % 128, z % 128)
	var luck := fmod(m.g * 11.7, 1.0) - 0.5
	var worn := trails.get_pixel(x, z).r
	var on_blade := m.r > 0.004
	if on_blade:
		# L'usure se lit au centre du polygone, pour qu'il disparaisse d'un bloc.
		var cx := clampi(x + int(m.b * 255.0 - 128.0) / 4, 0, trails.get_width() - 1)
		var cz := clampi(z + int(m.a * 255.0 - 128.0) / 4, 0, trails.get_height() - 1)
		worn = trails.get_pixel(cx, cz).r + luck * 0.2
	if worn > 0.30:
		var d := soil.get_pixel(x % 128, z % 128)
		var c := Color(0.69, 0.53, 0.35)
		return c * (0.94 if d.g < 0.5 else 1.07) if d.r > 0.1 else c
	var green := Color(0.345, 0.625, 0.395)
	# Les collines foncent un peu avec la hauteur.
	green = green.lerp(Color(0.235, 0.500, 0.400), clampf(h / 14.0, 0.0, 1.0))
	return green * (1.05 + 0.05 * absf(luck) * 2.0) if on_blade else green


## Les mêmes blocs que dans le monde, vus de dessus (tools/bake_stones.gd).
func _rock(p: Vector3) -> Color:
	var near := cells.get_pixel(floori(p.x) + cells.get_width() / 2, floori(p.z) + cells.get_height() / 2)
	var row := stones.get_width() / 5
	for i in 4:
		var id := roundi(near[i]) - 1
		if id < 0:
			break
		var at := Vector2i(id % row * 5, id / row)
		var heart := stones.get_pixelv(at)
		var sense := stones.get_pixelv(at + Vector2i(1, 0))
		var n := Vector3(sense.r, sense.g, sense.b)
		var off := p - Vector3(heart.r, heart.g, heart.b)
		var u := Vector3.UP.cross(n)
		u = u.normalized() if u.length() > 0.01 else Vector3.RIGHT
		var q := Vector2(off.dot(u), off.dot(n.cross(u)))
		var inside := absf(off.dot(n)) < 1.0
		for k in 3:
			var feet := stones.get_pixelv(at + Vector2i(2 + k, 0))
			for foot: Vector2 in [Vector2(feet.r, feet.g), Vector2(feet.b, feet.a)]:
				inside = inside and q.dot(foot) < foot.length_squared()
		if inside:
			return _layer(Vector3(heart.r, heart.g, heart.b)) * (1.05 + 0.16 * heart.a)
	return _layer(p)


## Couches beiges et gris violet, comme rock_layer dans terrain.gdshader.
func _layer(p: Vector3) -> Color:
	return Color(0.515, 0.505, 0.555) if sin(p.y * 0.9 + 1.3 * sin(p.x * 0.11) + 1.1 * cos(p.z * 0.13)) < 0.0 else Color(0.585, 0.545, 0.525)


## Le pont vu de dessus : garde-corps sombres, planches claires et foncées en alternance.
func _planks(at: Vector2) -> Color:
	if Bridge.gap(at.x, at.y) > Bridge.HALF_WIDTH - 0.2:
		return Color(0.40, 0.27, 0.22)
	var along := (at - Bridge.SOUTH).dot((Bridge.NORTH - Bridge.SOUTH).normalized())
	return Color(0.76, 0.58, 0.41) if fposmod(along, 2.0) < 1.0 else Color(0.66, 0.48, 0.32)


func _paving(m: Color) -> Color:
	return Color(0.555, 0.580, 0.640) if m.r > 0.004 else Color(0.440, 0.465, 0.525)
