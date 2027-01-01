class_name Banquise
extends Node3D
## Ce qui vit sur la Banquise (glacier.gd) : les plaques de glace où l'on marche, les bonshommes et la neige qui tombe.
## Sous la grande plaque du milieu dort le boss de la zone. Les igloos sont dans bourgs.gd, les sapins et les cristaux
## dans semis.gd.

const SNOWMEN: Array[Vector2] = [Vector2(6.5, -67.5), Vector2(8.3, -67.0)]

var _world: Node3D


func build(world: Node3D) -> void:
	name = "Banquise"
	_world = world
	world.add_child(self)


## Appelé une fois le sol connu du moteur physique.
func dress() -> void:
	_freeze()
	Garenne.snow_rabbit(self, _on_ground(SNOWMEN[0]), 0.5)
	Garenne.snow_rabbit(self, _on_ground(SNOWMEN[1]), 0.1, 0.62)
	Props.batch(self, ["FloeSides", "FloeTops", "Sleeper"])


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
		_world.hud.toast(Textes.any("banquise.ronflement")))
