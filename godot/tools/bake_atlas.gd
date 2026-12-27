extends SceneTree
## Régénère le fond de carte du carnet depuis le maillage de collision du village, à 2 pixels par mètre.
## Mêmes couleurs et mêmes polygones que le monde, en plus gros.
## À lancer après bake_shore.gd, bake_paths.gd et bake_stones.gd, dont il lit les images.
## godot --headless --script res://tools/bake_atlas.gd
var trails: Image
var blades: Image
var soil: Image
var stones: Image
var cells: Image
var slabs: Image

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world = load("res://scenes/world.tscn").instantiate()
	world.preview = true
	root.add_child(world)
	await world.built
	var shore: Image = Trails.SHORE.get_image()
	trails = Trails.MASK.get_image()
	blades = Trails.GRASS_MOSAIC.get_image()
	soil = Trails.DIRT_MOSAIC.get_image()
	stones = Trails.STONES.get_image()
	cells = Trails.STONE_CELLS.get_image()
	slabs = Trails.PAVING_MOSAIC.get_image()
	var sheets: Image = Trails.WATER_MOSAIC.get_image()
	_beyond(world, sheets)
	# « -- far » : seulement les alentours.
	if "far" in OS.get_cmdline_user_args():
		quit()
		return
	var side := shore.get_width()
	var img := Image.create(side, side, false, Image.FORMAT_RGB8)
	for z in side:
		for x in side:
			var height: Variant = world.ground_height((x + 0.5) / 2.0 - 170.5, (z + 0.5) / 2.0 - 170.5)
			var h: float = -999. if height == null else height
			var c: Color
			var rocky := shore.get_pixel(x, z).a * 0.5
			var at := Vector2((x + 0.5) / 2.0 - 170.5, (z + 0.5) / 2.0 - 170.5)
			var burnt := Volcano.shape(at.x, at.y, 0.0) if at.x > Volcano.FROM.x and at.y > Volcano.FROM.y else Vector3.ZERO
			var frost := Glacier.shape(at.x, at.y, 0.0)
			if Glacier.iced(at.x, at.y):
				c = Color(0.93, 0.98, 1.0)
			elif Bridge.over(at.x, at.y):
				c = _planks(at)
			elif h < world.water_level(at.x, at.y):
				c = _water(shore.get_pixel(x, z).r * 12.0, sheets.get_pixel(x * 2 % 256, z * 2 % 256))
				if Volcano.high(at.x, at.y):
					c = c.lerp(Color(0.62, 0.93, 0.94), 0.5)
				elif Glacier.high(at.x, at.y):
					c = c.lerp(Color(0.42, 0.72, 0.85), 0.4)
			elif at.distance_to(Geometry2D.get_closest_point_to_segment(at, Volcano.LIP[0], Volcano.LIP[1])) < 4.2 and burnt.x > 0.0:
				c = Color(0.93, 0.98, 0.98) if (x * 3 + z) % 7 < 4 else Color(0.62, 0.86, 0.93)
			elif blades.get_pixel(x % 128, z % 128).g * 11.7 - floorf(blades.get_pixel(x % 128, z % 128).g * 11.7) < burnt.y * 1.3 - 0.15:
				c = _burnt(x, z, h, burnt.z)
			elif fmod(blades.get_pixel(x % 128, z % 128).g * 11.7, 1.0) < frost.y * 1.3 - 0.15:
				c = _snow(x, z, frost.z, rocky)
			elif _near_water(shore, x, z):
				c = Color(0.91, 0.79, 0.55)
			elif rocky > 0.27:
				c = _rock(Vector3((x + 0.5) / 2.0 - 170.5, h, (z + 0.5) / 2.0 - 170.5))
			elif Trails.on_paving((x + 0.5) / 2.0 - 170.5, (z + 0.5) / 2.0 - 170.5):
				c = _paving(slabs.get_pixel(x * 6 % 256, z * 6 % 256))
			else:
				c = _ground(x, z, h)
			img.set_pixel(x, z, c)
	var err: Error = img.save_png("res://assets/ui/atlas.png")
	if err == OK:
		err = _share_out(shore)
	world.queue_free()
	await process_frame
	quit(err)


## Tout le terrain, à un pixel tous les 2 m : ce que la carte montre au-delà des lacs.
func _beyond(world: Node3D, sheets: Image) -> void:
	const SIDE := 600
	var levels := PackedFloat32Array()
	levels.resize(SIDE * SIDE)
	for i in SIDE * SIDE:
		var h: Variant = world.ground_height((i % SIDE + 0.5) * 2.0 - SIDE, (i / SIDE + 0.5) * 2.0 - SIDE)
		levels[i] = -INF if h == null else h
	var img := Image.create(SIDE, SIDE, false, Image.FORMAT_RGB8)
	for i in SIDE * SIDE:
		var x := i % SIDE
		var z := i / SIDE
		var h := levels[i]
		var at := Vector3(x * 2.0 - SIDE, maxf(h, -9.0), z * 2.0 - SIDE)
		var near: Array[float] = []
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			near.append(levels[clampi(z + d.y, 0, SIDE - 1) * SIDE + clampi(x + d.x, 0, SIDE - 1)])
		var c: Color
		# Le lac du volcan déborde de la carte des lacs : même eau claire et même roche brûlée ici.
		var hot := Rect2(Volcano.FROM, Volcano.TO - Volcano.FROM).has_point(Vector2(at.x, at.z))
		var water: float = world.water_level(at.x, at.z) if hot else world.WATER_LEVEL
		var burnt := Volcano.shape(at.x, at.z, 0.0) if hot else Vector3.ZERO
		var frost := Glacier.shape(at.x, at.z, 0.0)
		if Glacier.high(at.x, at.z):
			water = Glacier.LEVEL
		var grain := fmod(blades.get_pixel(x * 4 % 128, z * 4 % 128).g * 11.7, 1.0)
		if h < water:
			c = _water(1.0 if near.max() > water else 9.0, sheets.get_pixel(x * 4 % 256, z * 4 % 256))
			if hot and water > world.WATER_LEVEL:
				c = c.lerp(Color(0.62, 0.93, 0.94), 0.5)
		elif grain < burnt.y * 1.3 - 0.15:
			var last := trails.get_width() - 1
			c = _burnt(clampi(int((at.x + 170.5) * 2.0), 0, last), clampi(int((at.z + 170.5) * 2.0), 0, last), h, burnt.z)
		elif grain < frost.y * 1.3 - 0.15:
			c = Color(0.52, 0.59, 0.72) if absf(near[0] - near[1]) + absf(near[2] - near[3]) > 6.5 + 3.0 * grain else Color(0.88, 0.93, 0.985).lerp(Color(0.96, 0.985, 1.0), grain)
		elif near.min() < water and water == world.WATER_LEVEL:
			c = Color(0.91, 0.79, 0.55)
		elif absf(near[0] - near[1]) + absf(near[2] - near[3]) > 5.0:
			c = _layer(at) * (1.0 + 0.05 * clampf(near[0] - near[1] + near[2] - near[3], -3.0, 3.0))
		else:
			var m := blades.get_pixel(x * 2 % 128, z * 2 % 128)
			c = Color(0.345, 0.625, 0.395).lerp(Color(0.235, 0.500, 0.400), clampf(h / 30.0, 0.0, 1.0)) * (1.0 + (0.07 * fmod(m.g * 11.7, 1.0) if m.r > 0.004 else 0.0))
			c = c.lerp(Color(0.80, 0.86, 0.86), smoothstep(62.0, 85.0, h))
		img.set_pixel(x, z, c)
	img.save_png("res://assets/ui/atlas_far.png")


## Partage la carte entre les lacs (areas.png) : chaque coin va au lac le plus proche, sans passer
## du plateau du volcan ni de la Banquise à la plaine. Autour de la place, et du terrier jusqu'à la place, c'est le village, connu dès le départ.
func _share_out(shore: Image) -> Error:
	const SIDE := 341
	var owner_of := PackedInt32Array()
	owner_of.resize(SIDE * SIDE)
	owner_of.fill(-1)
	var source := PackedVector2Array()
	source.resize(SIDE * SIDE)
	var above := PackedByteArray()
	above.resize(SIDE * SIDE)
	for i in SIDE * SIDE:
		var at := Vector2(i % SIDE, i / SIDE) - Vector2.ONE * 170.0
		above[i] = 1 if Volcano.high(at.x, at.y) or Volcano.shape(at.x, at.y, 0.0).x > 1.5 else 6 if Glacier.shape(at.x, at.y, 0.0).y > 0.3 else 0
	# L'eau de chaque lac, à partir du point de son nom.
	# Par le nœud : les autoloads n’existent pas encore quand un outil est compilé.
	var lakes: Dictionary = root.get_node("FishDB").LAKES
	for lake: int in lakes:
		var line: Array[int] = []
		var heart: Vector2 = lakes[lake][2] + Vector2.ONE * 170.0
		var best := INF
		for i in SIDE * SIDE:
			var p := Vector2(i % SIDE, i / SIDE)
			if shore.get_pixel(int(p.x) * 2, int(p.y) * 2).r > 0.0 and p.distance_to(heart) < best:
				best = p.distance_to(heart)
				line = [i]
		while line:
			var i: int = line.pop_back()
			if owner_of[i] != -1:
				continue
			owner_of[i] = lake
			source[i] = Vector2(i % SIDE, i / SIDE)
			for d: int in [-1, 1, -SIDE, SIDE]:
				var j := i + d
				if j >= 0 and j < SIDE * SIDE and absi(j % SIDE - i % SIDE) < 2 and owner_of[j] == -1 and shore.get_pixel(j % SIDE * 2, j / SIDE * 2).r > 0.0:
					line.append(j)
	for turn in 2:
		for back in [false, true]:
			var way := 1 if back else -1
			for n in SIDE * SIDE:
				var i := SIDE * SIDE - 1 - n if back else n
				var p := Vector2(i % SIDE, i / SIDE)
				if owner_of[i] != -1 and source[i] == p:
					continue
				for d: Vector2i in [Vector2i(way, 0), Vector2i(0, way), Vector2i(way, way), Vector2i(-way, way)]:
					var a := int(p.x) + d.x
					var b := int(p.y) + d.y
					if a < 0 or b < 0 or a >= SIDE or b >= SIDE:
						continue
					var j := b * SIDE + a
					if owner_of[j] == -1 or (1 if owner_of[j] in [1, 7, 8] else 6 if owner_of[j] == 6 else 0) != above[i]:
						continue
					if owner_of[i] == -1 or p.distance_to(source[j]) < p.distance_to(source[i]):
						owner_of[i] = owner_of[j]
						source[i] = source[j]
	var bends := FastNoiseLite.new()
	bends.frequency = 0.05
	var img := Image.create(SIDE, SIDE, false, Image.FORMAT_L8)
	for i in SIDE * SIDE:
		var at := Vector2(i % SIDE, i / SIDE) - Vector2.ONE * 170.0
		var who := maxi(owner_of[i], 0)
		if shore.get_pixel(i % SIDE * 2, i / SIDE * 2).r <= 0.0 and minf(at.distance_to(Vector2(-22, -9)) - 25.0, at.distance_to(Geometry2D.get_closest_point_to_segment(at, Vector2(-55, -17), Vector2(-30, -9))) - 11.0) < 6.0 * bends.get_noise_2dv(at):
			who = Trails.VILLAGE
		img.set_pixel(i % SIDE, i / SIDE, Color8(who * 25, who * 25, who * 25))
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
func _water(dist: float, plate: Color) -> Color:
	if dist < 0.6:
		return Color(0.80, 0.92, 0.92)
	var c := Color(0.235, 0.610, 0.720).lerp(Color(0.090, 0.385, 0.600), smoothstep(0.6, 3.0, dist))
	c = c.lerp(Color(0.055, 0.265, 0.490), smoothstep(3.0, 11.0, dist))
	if plate.r > 0.04:
		c = c.lerp(Color(0.18, 0.52, 0.70), 0.10 + 0.16 * fmod(plate.g * 5.3, 1.0))
	return c


## Un liseré de sable d'un mètre côté terre.
func _near_water(shore: Image, x: int, z: int) -> bool:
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
