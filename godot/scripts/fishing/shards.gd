class_name Shards
extends RefCounted
## La croûte d'un poisson du volcan qui vole en éclats : des morceaux de pierre qui tournoient, des étincelles, de la poussière.


## much : de 0 (quelques écailles) à 1 (tout d'un coup) ; long : la longueur du poisson.
static func burst(parent: Node3D, at: Vector3, long: float, much: float) -> void:
	for i in 3:
		var bits := _spray(parent, at, maxi(1, roundi(11 * much)), 1.1)
		bits.mesh = Props.rock(i)
		bits.material_override = Props.stone([Color("7a6e7c"), Color("a08f96"), Color("5b505e")][i])
		bits.emission_box_extents = Vector3(long * 0.4, long * 0.12, long * 0.2)
		bits.scale_amount_min = long * 0.04
		bits.scale_amount_max = long * 0.105
		bits.angular_velocity_min = -500.0
		bits.angular_velocity_max = 500.0
		bits.angle_max = 360.0
		bits.initial_velocity_max = 4.5 + 5.0 * much
	var sparks := _spray(parent, at, roundi(6 + 22 * much), 0.55)
	sparks.mesh = Torch.spark_mesh(0.16)
	sparks.color = Color("ff9a3c")
	sparks.initial_velocity_min = 4.0
	sparks.initial_velocity_max = 9.0
	if much >= 1.0:
		# La poussière : trois bouffées qui s'ouvrent.
		for i in 3:
			var puff := MeshInstance3D.new()
			puff.mesh = QuadMesh.new()
			puff.extra_cull_margin = 6.0
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var paint := ShaderMaterial.new()
			paint.shader = preload("res://shaders/puff.gdshader")
			for key: Array in [["age", 0.02], ["rise", 0.5], ["drift", 0.0], ["sizes", Vector2(long * 0.7, long * 1.7)], ["young", Color(0.86, 0.78, 0.76, 0.95)], ["old", Color(0.55, 0.50, 0.54, 0.3)]]:
				paint.set_shader_parameter(key[0], key[1])
			puff.material_override = paint
			parent.add_child(puff)
			puff.global_position = at + Vector3(randf_range(-0.4, 0.4), randf_range(-0.2, 0.3), randf_range(-0.4, 0.4)) * long
			var go := puff.create_tween()
			go.tween_property(paint, "shader_parameter/age", 1.0, 0.5 + 0.15 * i)
			go.tween_callback(puff.queue_free)


static func _spray(parent: Node3D, at: Vector3, count: int, life: float) -> CPUParticles3D:
	var out := CPUParticles3D.new()
	out.one_shot = true
	out.explosiveness = 1.0
	out.amount = count
	out.lifetime = life
	out.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	out.direction = Vector3.UP
	out.spread = 85.0
	out.gravity = Vector3(0, -15, 0)
	out.initial_velocity_min = 2.0
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(out)
	out.global_position = at
	out.finished.connect(out.queue_free)
	out.visibility_aabb = AABB(Vector3.ONE * -8.0, Vector3.ONE * 16.0)
	out.restart()
	return out
