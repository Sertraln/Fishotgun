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
	for spot in world.spots:
		var p: Vector3 = spot.global_position
		var floor_y: Variant = world.ground_height(p.x,p.z)
		if floor_y != null and floor_y >= world.WATER_LEVEL:
			push_warning("Banc sur la terre ferme en "+str(p))
	var shore: Image = Trails.SHORE.get_image()
	trails = Trails.MASK.get_image()
	blades = Trails.GRASS_MOSAIC.get_image()
	soil = Trails.DIRT_MOSAIC.get_image()
	stones = Trails.STONES.get_image()
	cells = Trails.STONE_CELLS.get_image()
	slabs = Trails.PAVING_MOSAIC.get_image()
	var sheets: Image = Trails.WATER_MOSAIC.get_image()
	var side := shore.get_width()
	var img := Image.create(side, side, false, Image.FORMAT_RGB8)
	for z in side:
		for x in side:
			var height: Variant = world.ground_height((x + 0.5) / 2.0 - 170.5, (z + 0.5) / 2.0 - 170.5)
			var h: float = -999. if height == null else height
			var c: Color
			var rocky := shore.get_pixel(x, z).a * 0.5
			if h < world.WATER_LEVEL:
				c = _water(shore.get_pixel(x, z).r * 12.0, sheets.get_pixel(x * 2 % 256, z * 2 % 256))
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
	world.queue_free()
	await process_frame
	quit(err)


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


func _paving(m: Color) -> Color:
	return Color(0.555, 0.580, 0.640) if m.r > 0.004 else Color(0.440, 0.465, 0.525)
