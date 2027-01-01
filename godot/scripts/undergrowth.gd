extends RefCounted
## Les cailloux et les brins couchés au bord des chemins. Tout le reste de la végétation est semé d'avance (semis.gd).
var rng := RandomNumberGenerator.new()
var builder: SurfaceTool
var poses: Array[Transform3D] = []

func plant(world: Node3D) -> void:
	rng.seed = 1523
	_line_paths(world)
	Transition.breathe()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = _tuft()
	batch.instance_count = poses.size()
	for i in batch.instance_count:
		batch.set_instance_transform(i, poses[i])
	var patch := MultiMeshInstance3D.new()
	patch.name = "Bordures"
	patch.multimesh = batch
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(patch)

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
			if h == null or h < world.water_level(x, z) + 0.25 or not Pays.zone(x, z) in [Pays.CENTRE, Pays.RUCHE]:
				continue
			poses.append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), Vector3(x, h - 0.02, z)))

func _tuft() -> Mesh:
	builder = SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lump(Vector3(0, 0.02, 0), Vector3(0.17, 0.13, 0.14), Color("a9a096"))
	_lump(Vector3(0.24, 0.01, 0.1), Vector3(0.10, 0.08, 0.11), Color("8a8a90"))
	for i in 5:
		var lean := Vector3(cos(i * 1.3 + 2.0), 0, sin(i * 1.3 + 2.0))
		_blade(Vector3(-0.28, 0, 0.05) + lean * 0.07, lean, rng.randf_range(0.16, 0.26), Color("8fae45") if i % 2 else Color("b5b04e"))
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/garden.gdshader")
	paint.set_shader_parameter("breeze", false)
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
