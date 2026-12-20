extends SceneTree
## Régénère les rives du carnet depuis le maillage de collision du village.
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
	var img = Image.create(341,341,false,Image.FORMAT_RGB8)
	for z in 341:
		for x in 341:
			var height: Variant = world.ground_height(x-170,z-170)
			var h: float = -999. if height == null else height
			var c := Color("78ab75")
			if h < world.WATER_LEVEL: c = Color("107792")
			elif h > 10: c = Color("466869")
			elif h > 3: c = Color("548773")
			elif h > 0.6: c = Color("669869")
			img.set_pixel(x,z,c)
	var edge = img.duplicate()
	for z in range(1,340):
		for x in range(1,340):
			var water = false
			var land = false
			for offset in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				if img.get_pixelv(Vector2i(x,z)+offset).r < 0.1: water = true
				else: land = true
			if land and water:
				edge.set_pixel(x,z,Color("65dcca") if img.get_pixel(x,z).r < 0.1 else Color("e9cf89"))
	var err: Error = edge.save_png("res://assets/ui/atlas.png")
	world.queue_free()
	await process_frame
	quit(err)
