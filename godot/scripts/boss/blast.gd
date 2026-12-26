class_name Blast
extends Node3D
## L'éruption : une colonne de lave, des bombes qui retombent en traînant leur fumée, et un nuage qui mange le ciel.

var _column: MeshInstance3D
var _bombs: Array = []
var _age := 0.0


func start() -> void:
	# Le jet, bien plus large en haut qu'en bas.
	_column = MeshInstance3D.new()
	var jet := CylinderMesh.new()
	jet.top_radius = 5.2
	jet.bottom_radius = 3.0
	jet.height = 1.0
	jet.radial_segments = 14
	jet.cap_top = false
	_column.mesh = jet
	_column.material_override = Cavern.liquid({"molten": true, "flow": Vector2(0, 40)}, Vector2(9, 60))
	_column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_column.extra_cull_margin = 40.0
	add_child(_column)
	for one: Array in [[90, 24.0, 1.1, 2.6], [60, 15.0, 1.7, 2.2]]:
		var spray := CPUParticles3D.new()
		spray.amount = one[0]
		spray.lifetime = one[3]
		spray.explosiveness = 0.25
		spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		spray.emission_sphere_radius = 3.0
		spray.direction = Vector3.UP
		spray.spread = 28.0
		spray.gravity = Vector3(0, -15, 0)
		spray.initial_velocity_min = float(one[1]) * 0.6
		spray.initial_velocity_max = one[1]
		spray.scale_amount_min = 0.5
		spray.mesh = Torch.spark_mesh(one[2])
		spray.color_ramp = Torch.cooling()
		spray.extra_cull_margin = 60.0
		add_child(spray)
	# Le panache : noir au cœur, rouge à la base.
	for one: Array in [[16, 24.0, 9.0, Vector2(5, 15), 5.0], [12, 9.0, 15.0, Vector2(4, 11), 4.2]]:
		var cloud := Don.puffs(self, one[0], Color(0.36, 0.27, 0.32, 0.92), {"period": one[4], "rise": one[1], "drift": one[2], "sizes": one[3], "ember": 1.0}, Vector3(3, 0, 3))
		cloud.custom_aabb = AABB(Vector3.ONE * -60, Vector3.ONE * 120)
	var light := Props.lamp(self, Vector3(0, 8, 0), Color("ff7a30"), 60.0, 7.0)
	light.omni_attenuation = 0.6
	for i in 12:
		var a := TAU * i / 12.0 + randf() * 0.4
		var bomb := Props.part(self, "ball", Vector3.ZERO, Vector3.ONE * randf_range(0.9, 1.9), Color("ff8a3a") if i % 2 else Color("ffb14a"), true)
		var trail := Don.puffs(bomb, 4, Color(0.4, 0.32, 0.34, 0.7), {"period": 0.9, "rise": 1.5, "drift": 0.6, "sizes": Vector2(0.8, 2.4), "ember": 1.0})
		trail.custom_aabb = AABB(Vector3.ONE * -20, Vector3.ONE * 40)
		_bombs.append([bomb, Vector3(cos(a) * randf_range(6, 15), randf_range(16, 27), sin(a) * randf_range(6, 15))])


func _process(delta: float) -> void:
	_age += delta
	var tall := 26.0 * (1.0 - exp(-_age * 5.0)) * (0.9 + 0.1 * sin(_age * 17.0))
	var thin := 1.0 - 0.45 * smoothstep(1.5, 5.0, _age)
	_column.scale = Vector3(thin, maxf(tall, 0.1), thin)
	_column.position.y = tall / 2.0
	for one: Array in _bombs:
		one[0].position = one[1] * _age + Vector3.DOWN * 8.5 * _age * _age
