extends SceneTree
## Régénère le fond de carte du carnet depuis le maillage de collision du village, à 2 pixels par mètre.
## L'eau reprend les bleus, les nappes et l'écume du monde (shore.png : lancer bake_shore.gd avant).
## godot --headless --script res://tools/bake_atlas.gd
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
	var sheets: Image = Trails.WATER_MOSAIC.get_image()
	var side := shore.get_width()
	var img := Image.create(side, side, false, Image.FORMAT_RGB8)
	for z in side:
		for x in side:
			var height: Variant = world.ground_height((x + 0.5) / 2.0 - 170.5, (z + 0.5) / 2.0 - 170.5)
			var h: float = -999. if height == null else height
			var c := Color("78ab75")
			if h < world.WATER_LEVEL:
				c = _water(shore.get_pixel(x, z).r * 12.0, sheets.get_pixel(x * 2 % 256, z * 2 % 256))
			elif h > 10: c = Color("466869")
			elif h > 3: c = Color("548773")
			elif h > 0.6: c = Color("669869")
			elif _near_water(shore, x, z): c = Color("e9cf89")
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
