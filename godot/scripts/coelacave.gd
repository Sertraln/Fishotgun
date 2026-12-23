class_name Coelacave
extends Node3D
## La Cœlacave : au bout du chemin noir, une bouche dans la butte (Volcano.MOUND), barrée par des
## éboulis que seule la pioche volcanique détruit. Dedans, un étang où ne nagent que des poissons
## volcaniques, avec le Cœlacanthe d'Obsidienne (FishDB.COELACAVE).

const BLACK := Color("07050a")
const ROCKS := [Color("80707a"), Color("958289"), Color("6c5d68")]
const EMBER := Color("ff8a3a")
## La salle est bâtie au-dessus de la butte : la carte y montre le lapin au bon endroit.
const UP := 145.0
const POND := Vector3(0, 0.0, -3.0)
const POND_SIZE := Vector2(5.4, 3.1)

var world: Node3D
var _debris: Node3D
var _block: StaticBody3D
var _door: Interactable
var _busy := false


func plant(w: Node3D) -> void:
	name = "Coelacave"
	world = w
	w.add_child(self)
	position = Vector3(Volcano.CAVE_DOOR.x, Volcano.HEIGHT, Volcano.CAVE_DOOR.y - 3.6)
	_mouth()
	_heap()
	_door = Interactable.new()
	_door.name = "Door"
	_door.radius = 3.6
	add_child(_door)
	_door.position = Vector3(0, 1, 1.4)
	_door.interacted.connect(func(_by): _use())
	Game.changed.connect(refresh)
	refresh()


func refresh() -> void:
	if _busy:
		return
	_door.prompt = "[E]   Entrer dans la Cœlacave" if Game.cave_open else "[E]   Casser les éboulis" if Game.has_pickaxe() else "[E]   Examiner les éboulis"
	if Game.cave_open and is_instance_valid(_debris):
		_debris.queue_free()
		_block.queue_free()


# --- L'entrée ------------------------------------------------------------------

func _rock(parent: Node3D, chance: int, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var rock := MeshInstance3D.new()
	rock.mesh = Props.rock(chance % 7)
	rock.material_override = Props.material(color)
	rock.position = at
	rock.scale = size
	rock.rotation = Vector3(chance * 0.7, chance * 1.9, chance * 0.4)
	rock.extra_cull_margin = 8.0
	parent.add_child(rock)
	return rock


func _mouth() -> void:
	# Le noir du couloir : fond, côtés et plafond, en retrait de l'arche.
	for wall: Array in [[Vector3(0, 1.6, -2.6), Vector3(4.6, 3.4, 0.2)], [Vector3(-2.2, 1.6, -1.4), Vector3(0.2, 3.4, 2.5)], [Vector3(2.2, 1.6, -1.4), Vector3(0.2, 3.4, 2.5)], [Vector3(0, 3.2, -1.4), Vector3(4.6, 0.2, 2.5)], [Vector3(0, 0.03, -1.4), Vector3(5.0, 0.04, 2.6)]]:
		Props.part(self, "box", wall[0], wall[1], BLACK, true)
	Props.solid(self, Vector3(0, 2.0, -1.7), Vector3(5.2, 4.4, 0.6))
	# L'arche, deux rangs de blocs, puis des blocs tombés au pied.
	for row in 2:
		for i in 11:
			var a := PI * i / 10.0
			var wide := 2.75 + 0.75 * row
			var at := Vector3(cos(a) * wide, 0.15 + sin(a) * (3.35 + 0.55 * row), 0.05 - 0.85 * row)
			# Le linteau est plus fin, sous la fresque.
			var size := 0.8 if row == 0 and absi(i - 5) < 2 else 0.92 + 0.26 * ((i * 7 + row) % 3)
			_rock(self, i + row * 5, at, Vector3.ONE * size, ROCKS[(i + row) % 3])
	for foot: Array in [[Vector3(-3.6, 0.2, 0.9), 0.75], [Vector3(3.7, 0.15, 0.8), 0.65], [Vector3(-4.3, 0.1, 0.1), 0.95], [Vector3(4.4, 0.2, -0.2), 1.05]]:
		_rock(self, int(foot[1] * 20), foot[0], Vector3.ONE * foot[1], ROCKS[1])
	for side in [-1, 1]:
		Props.pillar(self, Vector3(3.2 * side, 0, 0), 1.0, 5.0)
	# Le cœlacanthe peint sur le linteau par on ne sait qui.
	_painting(self, Vector3(0, 4.35, 1.3), 2.3)


func _painting(parent: Node3D, at: Vector3, wide: float, lit := 0.0) -> void:
	# Une dalle claire à six pans, prise dans la roche.
	var slab := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.5
	disc.bottom_radius = 0.54
	disc.height = 0.3
	disc.radial_segments = 7
	slab.mesh = disc
	slab.material_override = Props.material(Color("c7ad94"))
	slab.scale = Vector3(wide * 1.2, 1.0, wide * 0.72)
	slab.rotation = Vector3(PI / 2.0, 0, 0)
	slab.position = at - Vector3(0, 0, 0.16)
	parent.add_child(slab)
	var art := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = Vector2.ONE * wide
	art.mesh = plane
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/fresco.gdshader")
	paint.set_shader_parameter("art", load("res://assets/textures/fish/coelacanthe_obsidienne.png"))
	paint.set_shader_parameter("lit", lit)
	art.material_override = paint
	art.position = at + Vector3(0, 0, 0.012)
	parent.add_child(art)


## Le tas de gravats qui bouche l'entrée.
func _heap() -> void:
	if Game.cave_open:
		return
	_debris = Node3D.new()
	_debris.name = "Debris"
	add_child(_debris)
	var dice := RandomNumberGenerator.new()
	dice.seed = 23
	for i in 46:
		var high := 3.1 * pow(dice.randf(), 1.3)
		var spread := 2.3 - 0.42 * high
		var at := Vector3(dice.randf_range(-spread, spread), 0.12 + high, 0.15 + dice.randf_range(0.0, 1.5) * (1.0 - high / 3.6))
		_rock(_debris, i, at, Vector3.ONE * dice.randf_range(0.28, 0.72), [Color("7a6a68"), Color("63565e"), Color("8f7f78"), Color("544852")][i % 4])
	_block = Props.solid(self, Vector3(0, 1.8, 0.4), Vector3(4.8, 3.6, 1.7))


func _use() -> void:
	if _busy or world.travelling or world.fishing or Transition.busy:
		return
	if Game.cave_open:
		_enter()
	elif Game.has_pickaxe():
		_dig()
	else:
		Music.sfx("knock")
		world.hud.toast("Vous devez vous munir d'une pioche volcanique pour détruire ces debris")


## Trois coups de pioche, et tout s'écroule.
func _dig() -> void:
	_busy = true
	world.travelling = true
	var player: CharacterBody3D = world.player
	player.set_controls_enabled(false)
	player.stop_momentum()
	player.model.rotation.y = 0.0
	player.create_tween().tween_property(player, "global_position", global_position + Vector3(-0.7, 0.05, 2.9), 0.35)
	var tool := Node3D.new()
	add_child(tool)
	tool.position = Vector3(0.75, 0.85, 2.6)
	var pick := Beetle.pickaxe()
	pick.scale = Vector3.ONE * 1.35
	tool.add_child(pick)
	# Le fer pointe vers la roche.
	pick.rotation.y = PI / 2.0
	tool.rotation.x = 0.7
	await get_tree().create_timer(0.4).timeout
	for blow in 3:
		var swing := create_tween()
		swing.tween_property(tool, "rotation:x", 1.05, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		swing.tween_property(tool, "rotation:x", -0.85, 0.13).set_ease(Tween.EASE_IN)
		await swing.finished
		Music.sfx("stone")
		_dust(Vector3(0.3, 1.5, 1.3), 10)
		var jolt := create_tween()
		for k in 4:
			jolt.tween_property(_debris, "position", Vector3(randf_range(-1, 1), randf_range(-0.4, 0.4), 0) * 0.09 * (blow + 1), 0.035)
		jolt.tween_property(_debris, "position", Vector3.ZERO, 0.04)
		await jolt.finished
	Music.sfx("crash")
	_dust(Vector3(0, 1.6, 0.9), 34)
	var burst := create_tween().set_parallel()
	for rock: Node3D in _debris.get_children():
		var away := Vector3(rock.position.x * 1.7 + randf_range(-0.8, 0.8), 0, randf_range(1.2, 3.2))
		var from := rock.position
		burst.tween_method(func(t: float): rock.position = from + away * t + Vector3.UP * (2.6 * t - 3.0 * t * t - from.y * t * t), 0.0, 1.0, randf_range(0.5, 0.8))
		burst.tween_property(rock, "scale", Vector3.ONE * 0.01, 0.35).set_delay(0.5)
	burst.tween_property(tool, "scale", Vector3.ONE * 0.01, 0.2).set_delay(0.45)
	await burst.finished
	tool.queue_free()
	_busy = false
	Game.cave_open = true
	Game.save()
	world.travelling = false
	player.set_controls_enabled(true)
	Music.sfx("catch")
	world.hud.toast("La Cœlacave est ouverte !")


func _dust(at: Vector3, count: int) -> void:
	var puff := CPUParticles3D.new()
	puff.one_shot = true
	puff.explosiveness = 0.95
	puff.amount = count
	puff.lifetime = 0.9
	puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	puff.emission_sphere_radius = 0.9 if count > 20 else 0.2
	puff.direction = Vector3(0, 0.6, 1)
	puff.spread = 70.0
	puff.initial_velocity_min = 1.5
	puff.initial_velocity_max = 4.5
	puff.gravity = Vector3(0, -3.5, 0)
	puff.scale_amount_min = 0.4
	puff.scale_amount_max = 1.3
	var fade := Curve.new()
	fade.add_point(Vector2(0, 0.7))
	fade.add_point(Vector2(0.3, 1))
	fade.add_point(Vector2(1, 0))
	puff.scale_amount_curve = fade
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.42
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("a8989a")
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	quad.material = mat
	puff.mesh = quad
	add_child(puff)
	puff.position = at
	puff.emitting = true
	puff.finished.connect(puff.queue_free)


# --- La salle ------------------------------------------------------------------

func _pass(on_black: Callable) -> void:
	world.travelling = true
	world.player.set_controls_enabled(false)
	world.player.stop_momentum()
	await Transition.play(on_black)
	world.travelling = false
	world.player.set_controls_enabled(true)


func _enter() -> void:
	await _pass(func():
		var room := _room()
		world.add_child(room)
		room.global_position = Vector3(Volcano.MOUND.x, UP, Volcano.MOUND.y)
		world.cave = room
		# Pas de soleil dedans : ses ombres couperaient la salle en deux.
		world.get_node("Sun").shadow_enabled = false
		world.day_night.environment.fog_enabled = false
		world.player.arrive(room.global_position + Vector3(0, 0.1, 4.4), room.global_position + POND))
	world.hud.toast("La Cœlacave")


func _leave() -> void:
	if Transition.busy or world.fishing or world.travelling:
		return
	await _pass(func():
		world.cave.queue_free()
		world.cave = null
		world.get_node("Sun").shadow_enabled = true
		world.day_night.environment.fog_enabled = true
		var out := global_position + Vector3(0, 0.1, 4.2)
		world.player.arrive(out, out + Vector3(0, 0, -5)))


func _room() -> Node3D:
	var room := Node3D.new()
	room.name = "CaveRoom"
	# Nuit noire tout autour, vue de l'intérieur.
	var dome := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 34.0
	ball.height = 68.0
	dome.mesh = ball
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = BLACK
	dark.cull_mode = BaseMaterial3D.CULL_FRONT
	dark.disable_fog = true
	dome.material_override = dark
	room.add_child(dome)
	Props.part(room, "drum", Vector3(0, -0.3, 0), Vector3(21, 0.6, 17.5), Color("6b5c69"))
	Props.solid(room, Vector3(0, -0.5, 0), Vector3(24, 1.0, 20))
	var dice := RandomNumberGenerator.new()
	dice.seed = 41
	# Dalles usées au sol.
	for i in 34:
		var p := Vector2.from_angle(dice.randf() * TAU) * sqrt(dice.randf())
		var tile := Props.part(room, "drum", Vector3(p.x * 9.4, 0.004 + 0.002 * (i % 4), p.y * 7.6), Vector3(1, 0.012, 0.8) * dice.randf_range(0.5, 1.7), [Color("7d6c78"), Color("5f515d"), Color("8a7881")][i % 3])
		tile.rotation.y = dice.randf() * TAU
	_columns(room, dice)
	_pond(room, dice)
	# Coulées de lave entre les orgues, et leur lumière.
	for angle: float in [-2.32, -0.92, -0.12, 3.05]:
		_vein(room, angle, dice)
	Props.lamp(room, POND + Vector3(0, 1.6, 0), Color("6fe0e0"), 9.0, 2.0)
	# Aiguilles d'obsidienne.
	for spike: Array in [[Vector3(-6.6, 0, 1.8), 1.5], [Vector3(-7.3, 0, 2.7), 0.9], [Vector3(6.9, 0, 2.2), 1.7], [Vector3(6.2, 0, 3.0), 0.8], [Vector3(7.6, 0, 1.2), 1.0], [Vector3(-6.0, 0, -4.4), 1.3], [Vector3(6.4, 0, -4.2), 1.1]]:
		_crystal(room, spike[0], spike[1], dice)
	_painting(room, Vector3(0, 2.5, -6.75), 2.8, 0.7)
	# La sortie : la lumière du jour au sol, au sud.
	Props.part(room, "box", Vector3(0, 0.03, 6.9), Vector3(3.2, 0.03, 1.5), Color("ffe6ad"), true)
	Props.label(room, "SORTIE", Vector3(0, 0.09, 6.95), 0.42, Color.WHITE).rotation.x = -PI / 2.0
	var out := Interactable.new()
	out.name = "Exit"
	out.prompt = "[E]   Sortir de la grotte"
	out.radius = 1.7
	room.add_child(out)
	out.position = Vector3(0, 0.6, 6.9)
	out.interacted.connect(func(_by): _leave())
	# Murs invisibles, sur la couche que la caméra ignore.
	var walls := Props.obstacle(room)
	for i in 20:
		var a := TAU * i / 20.0
		var box := BoxShape3D.new()
		box.size = Vector3(3.4, 8, 0.8)
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.transform = Transform3D(Basis(Vector3.UP, -a + PI / 2.0), Vector3(cos(a) * 8.8, 4, sin(a) * 8.0))
		walls.add_child(shape)
	return room


## Une fissure de lave qui serpente du haut de la paroi jusqu'à une flaque au sol.
func _vein(room: Node3D, angle: float, dice: RandomNumberGenerator) -> void:
	var wall := Node3D.new()
	room.add_child(wall)
	wall.position = Vector3(cos(angle) * 8.55, 0, sin(angle) * 7.3)
	wall.rotation.y = atan2(-cos(angle), -sin(angle))
	var from := Vector2.ZERO
	for k in 6:
		var to := from + Vector2((0.34 if k % 2 else -0.3) * dice.randf_range(0.6, 1.3), dice.randf_range(0.45, 0.7))
		var wide := 0.42 - 0.055 * k
		for layer: Array in [[wide, 0.2, EMBER], [wide * 0.45, 0.26, Color("ffd98a")]]:
			var middle := from.lerp(to, 0.5)
			var bit := Props.part(wall, "box", Vector3(middle.x, middle.y, 0), Vector3(layer[0], from.distance_to(to) + layer[0] * 0.5, layer[1]), layer[2], true)
			bit.rotation.z = -atan2(to.x - from.x, to.y - from.y)
		from = to
	Props.part(wall, "drum", Vector3(0, 0.03, 0.25), Vector3(1.5, 0.05, 0.9), EMBER, true)
	Props.part(wall, "drum", Vector3(0, 0.05, 0.25), Vector3(0.9, 0.05, 0.5), Color("ffd98a"), true)
	Props.lamp(wall, Vector3(0, 1.6, 1.3), Color("ff9a4a"), 8.0, 2.6)


## Orgues de basalte autour de la salle, hautes au fond, basses devant la caméra.
func _columns(room: Node3D, dice: RandomNumberGenerator) -> void:
	for tone in 3:
		var made := SurfaceTool.new()
		made.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 34:
			var a := TAU * (i + tone / 3.0) / 34.0 + dice.randf_range(-0.03, 0.03)
			var back := smoothstep(0.75, -0.35, sin(a))
			if sin(a) > 0.55:
				continue
			var tall := lerpf(0.5, 5.2, back) * dice.randf_range(0.75, 1.2)
			var prism := CylinderMesh.new()
			prism.height = tall
			prism.bottom_radius = dice.randf_range(0.62, 0.85)
			prism.top_radius = prism.bottom_radius * 0.92
			prism.radial_segments = 6
			prism.rings = 1
			var out := 1.0 + 0.09 * tone + dice.randf_range(-0.02, 0.03)
			made.append_from(prism, 0, Transform3D(Basis(Vector3.UP, dice.randf()), Vector3(cos(a) * 9.5 * out, tall * 0.5, sin(a) * 8.2 * out)))
		made.set_material(Props.material([Color("74636f"), Color("8b7883"), Color("594b58")][tone]))
		var wall := MeshInstance3D.new()
		wall.mesh = made.commit()
		wall.extra_cull_margin = 8.0
		room.add_child(wall)


func _pond(room: Node3D, dice: RandomNumberGenerator) -> void:
	var surface := MeshInstance3D.new()
	var sheet := SurfaceTool.new()
	sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := PackedVector3Array()
	for i in 40:
		var a := TAU * i / 40.0
		var b := TAU * (i + 1) / 40.0
		sheet.add_vertex(Vector3.ZERO)
		sheet.add_vertex(Vector3(cos(a) * POND_SIZE.x, 0, sin(a) * POND_SIZE.y))
		sheet.add_vertex(Vector3(cos(b) * POND_SIZE.x, 0, sin(b) * POND_SIZE.y))
		for y in [-0.5, 7.0]:
			rim.append(POND + Vector3(cos(a) * POND_SIZE.x, y, sin(a) * POND_SIZE.y))
	surface.mesh = sheet.commit()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/hot_pond.gdshader")
	paint.set_shader_parameter("mosaic", Trails.WATER_MOSAIC)
	paint.set_shader_parameter("radii", POND_SIZE)
	surface.material_override = paint
	surface.position = POND + Vector3.UP * 0.05
	room.add_child(surface)
	for i in 30:
		var a := TAU * i / 30.0
		var size := dice.randf_range(0.26, 0.46)
		_rock(room, i, POND + Vector3(cos(a) * (POND_SIZE.x + 0.12), 0.06, sin(a) * (POND_SIZE.y + 0.12)), Vector3(size, size * 0.8, size), ROCKS[i % 3])
	# On ne tombe pas dedans : l'étang est ceint d'un mur invisible.
	var hull := ConvexPolygonShape3D.new()
	hull.points = rim
	Props._fit(Props.obstacle(room), hull)
	for i in 3:
		var fish := Sprite3D.new()
		fish.texture = load(FishDB.CATEGORY_SHADOWS[FishDB.Category.MAGIQUE if i == 0 else FishDB.Category.COMMUN])
		fish.axis = Vector3.AXIS_Y
		fish.pixel_size = (1.9 - 0.4 * i) / fish.texture.get_width()
		fish.modulate = Color(0.01, 0.05, 0.09, 0.85)
		fish.flip_h = i == 0
		room.add_child(fish)
		# Une ronde chacun, en gros pixels d'ombre sous la surface.
		var lap := func(t: float):
			var a := t + i * TAU / 3.0
			var reach := Vector2(3.3 - 0.7 * i, 1.7 - 0.35 * i)
			fish.position = POND + Vector3(cos(a) * reach.x, 0.07 + 0.01 * i, sin(a) * reach.y)
			fish.rotation.y = atan2(-cos(a) * reach.y, -sin(a) * reach.x)
		lap.call(0.0)
		fish.tree_entered.connect(func():
			fish.create_tween().set_loops().tween_method(lap, 0.0, TAU, 9.0 + 2.5 * i))
	var spot := Interactable.new()
	spot.name = "Pond"
	spot.prompt = "[E]   Pêcher   /   " + Game.lake_name(FishDB.COELACAVE)
	spot.radius = 3.2
	room.add_child(spot)
	spot.position = POND + Vector3(0, 0.5, 2.6)
	spot.interacted.connect(func(_by): world.start_fishing(FishDB.COELACAVE))


func _crystal(room: Node3D, at: Vector3, tall: float, dice: RandomNumberGenerator) -> void:
	for k in 3:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.02
		cone.bottom_radius = 0.24 * tall
		cone.height = tall * (1.0 - 0.28 * k)
		cone.radial_segments = 5
		cone.rings = 1
		var shard := MeshInstance3D.new()
		shard.mesh = cone
		shard.material_override = Props.material([Color("5a478c"), Color("7d67b8"), Color("43346b")][k])
		shard.rotation = Vector3(dice.randf_range(-0.3, 0.3) * k, dice.randf() * TAU, dice.randf_range(-0.45, 0.45) * k)
		shard.position = at + Vector3(0.3 * k * (1 if k == 1 else -1), cone.height * 0.46, 0.15 * k)
		room.add_child(shard)
