class_name Coelacave
extends Cavern
## La Cœlacave : au bout du chemin noir, une bouche dans la butte (Volcano.MOUND), barrée par des
## éboulis que seule la pioche volcanique détruit. Dedans, un étang d'obsidienne où ne nagent que des
## poissons volcaniques, avec le Cœlacanthe d'Obsidienne (FishDB.COELACAVE).

const POND := Vector3(0, 0.0, -3.0)
const POND_SIZE := Vector2(5.4, 3.1)
## Hauteur de l'eau dans la salle.
const SURFACE := 0.05

var _debris: Node3D
var _block: StaticBody3D
var _busy := false


func plant(w: Node3D) -> void:
	name = "Coelacave"
	title = "La Cœlacave"
	heart = Volcano.MOUND
	rocks = [Color("80707a"), Color("958289"), Color("6c5d68")]
	position = Vector3(Volcano.CAVE_DOOR.x, Volcano.HEIGHT, Volcano.CAVE_DOOR.y - 3.6)
	super(w)
	# Le cœlacanthe peint sur le linteau par on ne sait qui.
	_painting(self, Vector3(0, 4.35, 1.3), 2.3)
	_heap()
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
		if not world.held_up():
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

func _furnish(room: Node3D, dice: RandomNumberGenerator) -> void:
	_basin(room, POND, POND_SIZE, {}, dice)
	_painting(room, Vector3(0, 2.7, -6.75), 2.8, 0.7)
	for side in [-1.0, 1.0]:
		Props.lamp(room, Vector3(5.2 * side, 3.4, -1.5), Color("e6d0bd"), 11.0, 2.6)
	Props.lamp(room, POND + Vector3(0, 1.6, 0), Color("a07be0"), 8.0, 1.6)
	for i in 3:
		var fish := Sprite3D.new()
		fish.texture = load(FishDB.CATEGORY_SHADOWS[FishDB.Category.MAGIQUE if i == 0 else FishDB.Category.COMMUN])
		fish.axis = Vector3.AXIS_Y
		fish.pixel_size = (1.9 - 0.4 * i) / fish.texture.get_width()
		fish.modulate = Color(0.55, 0.45, 0.80, 0.55)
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
