extends SceneTree
## Régénère le fond de carte du carnet depuis le maillage de collision du village, à 2 pixels par mètre.
## Mêmes couleurs et mêmes polygones que le monde, en plus gros.
## À lancer après bake_shore.gd et bake_paths.gd, dont il lit les images.
## godot --headless --script res://tools/bake_atlas.gd
var trails: Image
var blades: Image
var soil: Image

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
	var stones: Image = Trails.ROCK_MOSAIC.get_image()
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
				c = _rock(stones.get_pixel(x * 2 % 256, z * 2 % 256))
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


func _rock(m: Color) -> Color:
	return Color(0.52, 0.545, 0.60) * (0.98 + 0.14 * m.g) if m.r > 0.004 else Color(0.462, 0.487, 0.542)
