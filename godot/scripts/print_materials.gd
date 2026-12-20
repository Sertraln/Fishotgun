extends RefCounted
## Matériaux partagés entre les instances du même modèle.
var cache := {}

func dress(root: Node3D, tree := false) -> void:
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if not mesh.mesh:
			continue
		for i in mesh.mesh.get_surface_count():
			var base := mesh.get_active_material(i) as BaseMaterial3D
			if not base:
				continue
			if not cache.has(base):
				var paint := ShaderMaterial.new()
				paint.shader = preload("res://shaders/ink.gdshader")
				paint.set_shader_parameter("tint", base.albedo_color)
				paint.set_shader_parameter("paint", base.albedo_texture)
				paint.set_shader_parameter("evergreen", tree)
				if not tree:
					var line := ShaderMaterial.new()
					line.shader = preload("res://shaders/line.gdshader")
					line.set_shader_parameter("width", 1.7 if tree else 2.6)
					paint.next_pass = line
				cache[base] = paint
			mesh.set_surface_override_material(i, cache[base])
