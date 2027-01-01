extends SceneTree
## Photographie chaque plante de la Ruche (Flore.PLANTS) sous ses huit côtés : assets/textures/flore.res (couleurs) et
## flore_relief.res (vers où regarde chaque face, transparent sur le contour). Les images lointaines de scripts/flore.gd.
## À relancer, avec un affichage, quand tools/fleurs.py change une plante :
## godot --path godot --script res://tools/bake_flore.gd

const LOOK := "shader_type spatial; render_mode unshaded, cull_disabled; uniform sampler2D tex : source_color, filter_nearest; void fragment() { ALBEDO = textureLod(tex, UV, 0.0).rgb; }"
const RELIEF := "shader_type spatial; render_mode unshaded, cull_disabled; void fragment() { ALBEDO = normalize(NORMAL) * 0.5 + 0.5; }"


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var rows := Flore.PLANTS.size()
	var view := SubViewport.new()
	view.size = Flore.CASE * Vector2i(Flore.SIDES, rows)
	view.own_world_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var wide := float(Flore.CASE.x) / Flore.CASE.y
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = rows
	eye.position = Vector3(Flore.SIDES * wide * 0.5, -rows * 0.5, 20.0)
	view.add_child(eye)
	var shots: Array[Image] = []
	for code: String in [LOOK, RELIEF]:
		var set := Node3D.new()
		view.add_child(set)
		for row in rows:
			var model: String = Flore.PLANTS.keys()[row]
			var look := Bourgs.mesh(model)
			var frame := Flore.frame(model)
			for k in Flore.SIDES:
				var one := MeshInstance3D.new()
				one.mesh = look
				for s in look.get_surface_count():
					var paint := ShaderMaterial.new()
					paint.shader = Shader.new()
					paint.shader.code = code
					paint.set_shader_parameter("tex", look.surface_get_material(s).get_shader_parameter("albedo_tex"))
					one.set_surface_override_material(s, paint)
				one.transform = Transform3D(Basis(Vector3.UP, -TAU * k / Flore.SIDES).scaled(Vector3.ONE / frame.y), Vector3((k + 0.5) * wide, -row - 1.0 - frame.x / frame.y, 0.0))
				set.add_child(one)
		for i in 6:
			await process_frame
		shots.append(view.get_texture().get_image())
		set.free()
	for shot in shots:
		shot.convert(Image.FORMAT_RGBA8)
	_ink(shots)
	for i in 2:
		shots[i].generate_mipmaps()
		ResourceSaver.save(ImageTexture.create_from_image(shots[i]), [Flore.LOOK, Flore.RELIEF][i], ResourceSaver.FLAG_COMPRESS)
	if OS.get_cmdline_user_args():
		shots[0].save_png(OS.get_cmdline_user_args()[0])
	print("FLORE : %d plantes, %s" % [rows, shots[0].get_size()])
	quit()


## Un pixel d'encre autour de celles qui sont cernées ; ailleurs, le vide garde la couleur d'à côté.
func _ink(shots: Array[Image]) -> void:
	var was: Image = shots[0].duplicate()
	for y in was.get_height():
		@warning_ignore("integer_division")
		var model: String = Flore.PLANTS.keys()[y / Flore.CASE.y]
		var bare := Bourgs.THIN.any(func(one: String) -> bool: return model.begins_with(one))
		for x in was.get_width():
			if was.get_pixel(x, y).a > 0.5:
				continue
			shots[0].set_pixel(x, y, Color(0, 0, 0, 0))
			if bare:
				continue
			for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var p := Vector2i(x, y) + way
				if Rect2i(Vector2i.ZERO, was.get_size()).has_point(p) and was.get_pixelv(p).a > 0.5:
					shots[0].set_pixel(x, y, Color.BLACK)
					shots[1].set_pixel(x, y, Color(0.5, 0.5, 1.0, 0.0))
					break
