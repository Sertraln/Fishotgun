class_name Banquise
extends Node3D
## Ce qu'on pose sur la Banquise (glacier.gd) : le sol, l'eau, les plaques de glace où l'on marche, les sapins blancs,
## l'igloo et la neige qui tombe. Sous la grande plaque du milieu dort le boss de la zone.

const SNOW := Color("f1f6fd")
const ICE := Color("a9dcf0")
const IGLOO := Vector2(-48, -80)

var _flakes: Array[CPUParticles3D] = []
var _world: Node3D


## Sol et lac. Appelé avant tout le reste : les lancers de rayons du monde s'y posent.
func build(world: Node3D) -> void:
	name = "Banquise"
	_world = world
	world.add_child(self)
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = load(Glacier.GROUND)
	var soil: ShaderMaterial = world.get_node("Terrain").material_override.duplicate()
	soil.set_shader_parameter("snowy", true)
	soil.set_shader_parameter("water_level", Glacier.LEVEL)
	soil.set_shader_parameter("sand_height", Glacier.LEVEL + 0.30)
	ground.material_override = soil
	ground.extra_cull_margin = 60.0
	add_child(ground)
	var collider := ConcavePolygonShape3D.new()
	collider.backface_collision = true
	collider.set_faces(ground.mesh.get_faces())
	var form := CollisionShape3D.new()
	form.shape = collider
	var body := StaticBody3D.new()
	body.set_collision_layer_value(8, true)
	body.add_child(form)
	add_child(body)
	var pool := MeshInstance3D.new()
	pool.name = "ColdLake"
	pool.mesh = load(Glacier.POOL)
	pool.position.y = Glacier.LEVEL
	pool.extra_cull_margin = 50.0
	var cold: ShaderMaterial = world.get_node("Water").material_override.duplicate()
	cold.set_shader_parameter("deep_col", Vector3(0.10, 0.33, 0.52))
	cold.set_shader_parameter("mid_col", Vector3(0.20, 0.52, 0.68))
	cold.set_shader_parameter("shallow_col", Vector3(0.56, 0.82, 0.90))
	cold.set_shader_parameter("glint_col", Vector3(0.90, 0.97, 1.0))
	pool.material_override = cold
	add_child(pool)


## Glace, sapins blancs, igloo et flocons. Appelé une fois le sol connu du moteur physique et les arrêts posés.
func dress(world: Node3D) -> void:
	_freeze()
	var clear: Array[Vector3] = [Vector3(IGLOO.x, IGLOO.y, 8.0)]
	for stop: Node3D in world.bus_stops:
		clear.append(Vector3(stop.position.x, stop.position.z, 9.0))
	for bank: Node3D in world.banks:
		clear.append(Vector3(bank.position.x, bank.position.z, 6.0))
	var dice := RandomNumberGenerator.new()
	dice.seed = 23
	var taken: Array[Vector3] = []
	var spikes: Array[Transform3D] = []
	var stones: Array[Transform3D] = []
	var woods := Node3D.new()
	woods.name = "Firs"
	add_child(woods)
	for turn in 2600:
		var p := Vector2(dice.randf_range(-92, 58), dice.randf_range(-138, -58))
		var kind := turn % 5
		var h: Variant = world.ground_height(p.x, p.y)
		var beside: Variant = world.ground_height(p.x + 1.0, p.y + 1.0)
		if h == null or beside == null or absf(h - beside) > 0.55 or not Glacier.high(p.x, p.y) or Trails.worn(p.x, p.y) > 0.05 or h < Glacier.LEVEL + 0.2:
			continue
		var wide := 4.4 if kind < 3 else 3.0
		if clear.any(func(one): return p.distance_to(Vector2(one.x, one.y)) < one.z) or taken.any(func(one): return p.distance_to(Vector2(one.x, one.y)) < maxf(wide, one.z)):
			continue
		var at := Vector3(p.x, h, p.y)
		# Les pointes de glace restent près de l'eau, les sapins un peu plus loin.
		var shore := Glacier._gap(p, Glacier.LAKE)
		if kind < 3 and shore > 4.0 and woods.get_child_count() < 62:
			world._plant_pine(woods, at, dice.randf() * TAU, dice.randf_range(0.85, 1.45))
			frost(woods.get_child(-1))
		elif kind == 3 and shore < 9.0 and spikes.size() < 22:
			spikes.append(Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3.ONE * dice.randf_range(0.7, 1.7)), at - Vector3.UP * 0.1))
		elif kind == 4 and stones.size() < 26:
			stones.append(Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3.ONE * dice.randf_range(0.5, 1.3)), at - Vector3.UP * 0.1))
		else:
			continue
		taken.append(Vector3(p.x, p.y, wide))
	_scatter("Spikes", _spike(), spikes, Props.stone(ICE, 0.5))
	_scatter("Boulders", Props.rock(3), stones, Garenne.cliff())
	_igloo()
	Garenne.snow_rabbit(self, _on_ground(Vector2(6.5, -67.5)), 0.5)
	Garenne.snow_rabbit(self, _on_ground(Vector2(8.3, -67.0)), 0.1, 0.62)


## Un sapin du village, chargé de neige ; il se laisse toujours secouer.
static func frost(pine: Node3D) -> void:
	for body: MeshInstance3D in pine.find_children("*", "MeshInstance3D", true, false):
		for s in body.mesh.get_surface_count():
			var coat := body.get_surface_override_material(s) as ShaderMaterial
			if coat == null:
				continue
			var key := "givre%d" % coat.get_rid().get_id()
			if not Props.palette.has(key):
				var white := coat.duplicate() as ShaderMaterial
				white.set_shader_parameter("snow", 0.4)
				white.set_shader_parameter("snow_tip", body.mesh.get_aabb().end.y)
				Props.palette[key] = white
			body.set_surface_override_material(s, Props.palette[key])


func _on_ground(p: Vector2) -> Vector3:
	return Vector3(p.x, _world.ground_height(p.x, p.y), p.y)


## Les plaques : solides, on marche dessus et on saute de l'une à l'autre.
func _freeze() -> void:
	var top := SurfaceTool.new()
	var side := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	side.begin(Mesh.PRIMITIVE_TRIANGLES)
	side.set_smooth_group(-1)
	var body := StaticBody3D.new()
	add_child(body)
	var dice := RandomNumberGenerator.new()
	dice.seed = 8
	for one: Vector3 in [Glacier.HEART] + Glacier.FLOES:
		var ring := PackedVector3Array()
		var count := 9 + int(one.z)
		for i in count:
			var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + dice.randf_range(-0.25, 0.25)) / count)
			ring.append(Vector3(one.x, Glacier.LEVEL + Glacier.TOP, one.y) + way * one.z * dice.randf_range(0.88, 1.04))
		var points := PackedVector3Array()
		for i in count:
			var a := ring[i]
			var b := ring[(i + 1) % count]
			var low := Vector3.DOWN * 0.7
			for p: Vector3 in [Vector3(one.x, Glacier.LEVEL + Glacier.TOP, one.y), b, a]:
				top.add_vertex(p)
			for p: Vector3 in [a, b, b + low, a, b + low, a + low]:
				side.add_vertex(p)
			points.append(a)
			points.append(a + Vector3.DOWN * 1.2)
		var hull := ConvexPolygonShape3D.new()
		hull.points = points
		var form := CollisionShape3D.new()
		form.shape = hull
		body.add_child(form)
	side.generate_normals()
	top.generate_normals()
	for lot: Array in [[top, "FloeTops", Props.stone(Color("dbeef9"), 0.3)], [side, "FloeSides", Props.stone(Color("7fc3e2"), 0.5)]]:
		var view := MeshInstance3D.new()
		view.name = lot[1]
		view.mesh = lot[0].commit()
		view.material_override = lot[2]
		view.extra_cull_margin = 30.0
		add_child(view)
	_sleeper()


## Ce qui dort là-dessous : sa silhouette, à travers la glace, qui respire.
func _sleeper() -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE * 11.5
	quad.subdivide_width = 6
	quad.subdivide_depth = 6
	var view := MeshInstance3D.new()
	view.name = "Sleeper"
	view.mesh = quad
	view.position = Vector3(Glacier.HEART.x, Glacier.LEVEL + Glacier.TOP + 0.02, Glacier.HEART.y)
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/under_ice.gdshader")
	paint.set_shader_parameter("shape", load("res://assets/textures/fish/grand_surgele.png"))
	view.material_override = paint
	add_child(view)
	var ear := Interactable.new()
	ear.name = "Snore"
	ear.radius = 3.4
	ear.prompt = "[E]   Coller l'oreille à la glace"
	ear.position = view.position
	add_child(ear)
	ear.interacted.connect(func(_by):
		Music.cue(70, 1.6)
		_world.hud.toast(["Rrrrr… pschhh… Quelque chose d'énorme ronfle là-dessous.", "Ça s'arrête. Ça écoute. Ça se rendort.", "La glace tremble. Mieux vaudrait revenir bien armé."].pick_random()))


## Des pointes de glace en bouquet.
func _spike() -> Mesh:
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var cone := CylinderMesh.new()
		cone.height = [2.6, 1.7, 1.3, 1.9, 0.9][i]
		cone.bottom_radius = [0.42, 0.30, 0.27, 0.32, 0.22][i]
		cone.top_radius = 0.0
		cone.radial_segments = 5
		cone.rings = 1
		var lean := Basis(Vector3.UP, i * 1.4) * Basis(Vector3.RIGHT, 0.0 if i == 0 else 0.32)
		made.append_from(cone, 0, Transform3D(lean, lean * Vector3(0, cone.height * 0.5, 0) + (Vector3.ZERO if i == 0 else Vector3(0.34, 0, 0).rotated(Vector3.UP, i * 1.4))))
	return made.commit()


func _scatter(title: String, mesh: Mesh, poses: Array[Transform3D], paint: Material) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = poses.size()
	for i in poses.size():
		many.set_instance_transform(i, poses[i])
	var view := MultiMeshInstance3D.new()
	view.name = title
	view.multimesh = many
	view.material_override = paint
	view.extra_cull_margin = 16.0
	add_child(view)
	Props.hull_batch(view, mesh, poses)


## L'igloo de quelqu'un qui est sorti pêcher.
func _igloo() -> void:
	var made := Node3D.new()
	made.name = "Igloo"
	add_child(made)
	made.position = _on_ground(IGLOO) - Vector3.UP * 0.15
	made.rotation.y = 0.9
	var brick := Color("dcebf7")
	var profile := []
	for i in 7:
		var a := PI / 2.0 * i / 6.0
		profile.append(Vector2(2.6 * cos(a), 2.5 * sin(a)))
	Props.turned(made, profile, Vector3.ZERO, brick, 14).material_override = Props.stone(brick, 0.22)
	# Les rangs de blocs, puis l'entrée.
	for k in 3:
		var a := PI / 2.0 * (k + 1) / 5.0
		Props.turned(made, [Vector2(2.6 * cos(a) + 0.03, 2.5 * sin(a) - 0.05), Vector2(2.6 * cos(a) + 0.03, 2.5 * sin(a) + 0.03)], Vector3.ZERO, Color("a8c6de"), 14)
	for one: Array in [[2.5, 1.12, brick], [3.45, 1.28, SNOW]]:
		var arch := Props.part(made, "drum", Vector3(0, 0.35, one[0]), Vector3(one[1] * 2.0, 0.95, one[1] * 2.0), one[2])
		arch.rotation.x = PI / 2.0
		arch.material_override = Props.stone(one[2], 0.18)
	Props.part(made, "drum", Vector3(0, 0.35, 3.94), Vector3(1.7, 0.03, 1.7), Color("2b3350")).rotation.x = PI / 2.0
	Props.lamp(made, Vector3(0, 0.9, 4.3), Color("ffc873"), 5.0, 0.9)
	# Sa canne, plantée devant.
	Props.root(made, [Vector3(1.9, 0, 3.6), Vector3(2.0, 1.2, 3.8), Vector3(2.5, 2.0, 4.4)], 0.07, 0.03, Burrow.BARK)
	Props.pillar(made, Vector3.ZERO, 2.5, 2.4)
	Props.pillar(made, Vector3(0, 0, 3.0), 1.1, 1.6)
	Props.batch(made)


## La neige tombe là où il y a un lapin pour la voir.
func _process(_delta: float) -> void:
	if _world.preview:
		return
	while _flakes.size() < _world.players.size():
		_flakes.append(Garenne.snowfall(self, Vector3.ZERO, Vector3(20, 2, 16), 320))
	for i in _flakes.size():
		var here: bool = i < _world.players.size() and Glacier.high(_world.players[i].global_position.x, _world.players[i].global_position.z)
		_flakes[i].emitting = here
		if here:
			_flakes[i].global_position = _world.players[i].global_position + Vector3(-4, 12, -3)
