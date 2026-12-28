extends RefCounted
## Petits massifs du lac. Les variantes partagent trois lots d'instances.
var rng := RandomNumberGenerator.new()
var builder: SurfaceTool
var occupied: Array[Vector2] = []
var batches := [[], [], [], []]
var grove: Array[Vector2] = []

func plant(world: Node3D) -> void:
	rng.seed = 1523
	for t: Node3D in world.get_node("Groves").get_children():
		grove.append(Vector2(t.position.x, t.position.z))
	for i in 42:
		for j in 42:
			var x := (i-20.5)*7.5+rng.randf_range(-2.6,2.6)
			var z := (j-20.5)*7.5+rng.randf_range(-2.6,2.6)
			var kind := rng.randi_range(0,2)
			_scatter(world,x,z,kind)
			if kind == 0:
				_scatter(world,x+1.55,z-.6,2)
	for point in world.banks:
		for i in 7:
			var dir := Vector2.from_angle(i*TAU/7.)*rng.randf_range(4.2,9.0)
			_scatter(world,point.position.x+dir.x,point.position.z+dir.y, i%3)
	_line_paths(world)
	for kind in 4:
		Transition.breathe()
		var mesh := _cluster(kind)
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = batches[kind].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i, batches[kind][i])
		var patch := MultiMeshInstance3D.new()
		patch.name = ["Buissons","Galets","Prairie","Bordures"][kind]
		patch.multimesh = batch
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if kind >= 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		world.add_child(patch)
		# Seuls les rochers arrêtent le lapin : on traverse les buissons, l'herbe et les petits cailloux.
		if kind == 1:
			Props.hull_batch(patch, mesh, batches[kind])

func _scatter(world: Node3D, x: float, z: float, kind: int) -> void:
	var q := Vector2(x,z)
	if absf(x+28.) < 4.8 and z > -15. and z < 3.:
		return
	if absf(x-world.casino.position.x) < 6. and absf(z-world.casino.position.z+1.) < 6.:
		return
	if q.distance_squared_to(Vector2(Burrow.SPOT.x, Burrow.SPOT.z + 1.0)) < 50.0:
		return
	for stop in world.bus_stops:
		if q.distance_squared_to(Vector2(stop.position.x,stop.position.z+1.)) < 10.:
			return
	var h: Variant = world.ground_height(x,z)
	if h == null or h < -0.12 or h > 1.0 or Glacier.snow(x, z) > 0.1:
		return
	if kind != 2:
		for p in occupied:
			if p.distance_squared_to(q) < 7.6:
				return
		for bank in world.banks:
			if Vector2(x-bank.position.x,z-bank.position.z).length_squared() < 5.0:
				return
		occupied.append(q)
	var scale := rng.randf_range(0.62,1.02)
	var pose := Basis(Vector3.UP, rng.randf()*TAU).scaled(Vector3(scale,scale*rng.randf_range(0.76,1.11),scale))
	# Rien ne pousse sur les chemins, sur les pavés ni au pied des nouveaux sapins. Vérifié en dernier
	# pour que le reste de la végétation garde exactement sa place.
	if Trails.on_paving(x, z, 0.5) or Trails.worn(x, z) > (0.35 if kind == 2 else 0.12) or _in_grove(q, 1.0 if kind == 2 else 1.9):
		return
	if kind != 2 and Fences.near(x, z, 1.3):
		return
	batches[kind].append(Transform3D(pose,Vector3(x,h-0.045,z)))

func _in_grove(q: Vector2, reach: float) -> bool:
	for t in grove:
		if t.distance_squared_to(q) < reach * reach:
			return true
	return false

## Cailloux et brins couchés semés le long des chemins, là où l'herbe commence à s'user.
func _line_paths(world: Node3D) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 64
	for i in 210:
		Transition.breathe()
		for j in 210:
			var x := (i - 104.5) * 1.55 + dice.randf_range(-0.7, 0.7)
			var z := (j - 104.5) * 1.55 + dice.randf_range(-0.7, 0.7)
			var turn := dice.randf() * TAU
			var size := dice.randf_range(0.7, 1.25)
			var wear := Trails.worn(x, z)
			if wear < 0.14 or wear > 0.42 or dice.randf() > 0.3 or Trails.on_paving(x, z) or Glacier.snow(x, z) > 0.1:
				continue
			var h: Variant = world.ground_height(x, z)
			if h == null or h < world.water_level(x, z) + 0.25:
				continue
			batches[3].append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), Vector3(x, h - 0.02, z)))

## Buisson et rocher viennent de Blender ; l'herbe et les bords de chemin sont tracés ici.
func _cluster(kind: int) -> Mesh:
	if kind < 2:
		var made: Node = (load("res://assets/models/%s.glb" % ["buisson", "rocher"][kind]) as PackedScene).instantiate()
		var source := (made if made is MeshInstance3D else made.find_children("*", "MeshInstance3D", true, false)[0]) as MeshInstance3D
		var mesh := source.mesh.duplicate() as Mesh
		for s in mesh.get_surface_count():
			var look := Toon.to_toon(mesh.surface_get_material(s)).duplicate() as ShaderMaterial
			look.set_shader_parameter("breeze", kind == 0)
			mesh.surface_set_material(s, look)
		made.free()
		return mesh
	builder = SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		2:
			for i in 32:
				var radial := Vector3(cos(i*0.75),0,sin(i*0.75))
				var p := radial*rng.randf_range(0.0,1.56)
				_blade(p, radial, rng.randf_range(0.18,0.51),Color("468348") if i%2 else Color("92ac37"))
				if i%10 == 0:
					_lump(p+Vector3.UP*0.28, Vector3(0.094,0.08,0.094),Color("ffb634") if i%20 else Color("fff2cc"))
		3:
			_lump(Vector3(0, 0.02, 0), Vector3(0.17, 0.13, 0.14), Color("a9a096"))
			_lump(Vector3(0.24, 0.01, 0.1), Vector3(0.10, 0.08, 0.11), Color("8a8a90"))
			for i in 5:
				var lean := Vector3(cos(i * 1.3 + 2.0), 0, sin(i * 1.3 + 2.0))
				_blade(Vector3(-0.28, 0, 0.05) + lean * 0.07, lean, rng.randf_range(0.16, 0.26), Color("8fae45") if i % 2 else Color("b5b04e"))
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/garden.gdshader")
	paint.set_shader_parameter("breeze",kind != 3)
	builder.set_material(paint)
	return builder.commit()

func _blade(p: Vector3, dir: Vector3, h: float, tint: Color) -> void:
	var side := dir.cross(Vector3.UP)*h*0.29
	var tip := p+dir*h*0.7+Vector3.UP*h
	_tri(p-side,p,tip,tint.darkened(0.25))
	_tri(p,p+side,tip,tint)

func _tri(a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
	builder.set_color(tint)
	builder.add_vertex(a)
	builder.add_vertex(b)
	builder.add_vertex(c)

func _lump(p: Vector3, s: Vector3, tint: Color) -> void:
	var rings := [[],[]]
	for i in 7:
		var a := i*TAU/7
		var v := Vector3(cos(a),0,sin(a))
		rings[0].append(p+(v*rng.randf_range(0.85,1.1)-Vector3.UP*0.22)*s)
		rings[1].append(p+(v*rng.randf_range(0.45,0.84)+Vector3.UP*rng.randf_range(0.55,0.88))*s)
	for i in 7:
		var j := (i+1)%7
		var face := tint.darkened(0.14 if i%3 else 0.32)
		_tri(rings[0][i],rings[0][j],rings[1][i],face)
		_tri(rings[1][i],rings[0][j],rings[1][j],tint)
		_tri(rings[1][i],rings[1][j],p+Vector3.UP*s.y,tint.lightened(0.12+0.07*(i%3)))
