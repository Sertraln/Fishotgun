class_name Blast
extends Node3D
## L'éruption : une gerbe de lave qui bat comme un cœur, des gouttes et des rochers qui retombent partout, des coulées
## qui dévalent les pentes, et un nuage qui mange le ciel. Posé au fond du cratère.

const TALL := 17.0
## La gerbe : hauteur et rayon, du cratère à la couronne qui se renverse.
const SHAPE := [Vector2(0.0, 4.2), Vector2(0.12, 3.2), Vector2(0.35, 2.5), Vector2(0.60, 2.6), Vector2(0.80, 3.5), Vector2(0.93, 4.9), Vector2(1.0, 6.4), Vector2(0.97, 7.8), Vector2(0.86, 8.8), Vector2(0.70, 9.4)]
const ROUND := 28

var _jet: Node3D
var _bombs: Array = []
var _pours: Array[ShaderMaterial] = []
var _age := 0.0


func start() -> void:
	_jet = Node3D.new()
	add_child(_jet)
	_fountain(1.0, 1.0, 13.0)
	# Un cœur plus fin et plus haut, à contretemps.
	_fountain(0.55, 1.28, 19.0)
	for one: Array in [[90, 28.0, 0.95, 3.2, 24.0], [130, 20.0, 0.55, 2.6, 42.0]]:
		var spray := CPUParticles3D.new()
		spray.amount = one[0]
		spray.lifetime = one[3]
		spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		spray.emission_sphere_radius = 1.6
		spray.direction = Vector3.UP
		spray.spread = one[4]
		spray.gravity = Vector3(0, -15, 0)
		spray.initial_velocity_min = float(one[1]) * 0.6
		spray.initial_velocity_max = one[1]
		Surge.drops(spray, one[2])
		add_child(spray)
	for start: float in [0.35, 1.9, 3.5, 5.05, 2.65, 4.3]:
		_pour(start)
	# Le panache : noir au cœur, rouge à la base ; et l'anneau de poussière que la bouche recrache.
	for one: Array in [[20, 26.0, 11.0, Vector2(7, 19), 5.0, 21.0], [12, 12.0, 17.0, Vector2(6, 14), 4.2, 17.0]]:
		var cloud := Don.puffs(self, one[0], Color(0.30, 0.22, 0.29, 0.94), {"period": one[4], "rise": one[1], "drift": one[2], "sizes": one[3], "ember": 1.0}, Vector3(3, 0, 3))
		cloud.custom_aabb = AABB(Vector3.ONE * -60, Vector3.ONE * 120)
		# Il naît au-dessus de la gerbe : devant elle, on ne la verrait plus.
		cloud.position.y = one[5]
	var ring := Don.puffs(self, 22, Color(0.62, 0.48, 0.46, 0.9), {"rise": 1.5, "drift": 24.0, "sizes": Vector2(3, 9), "ember": 0.6}, Vector3(5, 0, 5), 2.2)
	ring.custom_aabb = AABB(Vector3.ONE * -60, Vector3.ONE * 120)
	var light := Props.lamp(self, Vector3(0, 9, 0), Color("ff7a30"), 60.0, 7.0)
	light.omni_attenuation = 0.6
	for i in 16:
		var a := TAU * i / 16.0 + randf() * 0.4
		var bomb: MeshInstance3D
		if i % 2:
			bomb = Props.part(self, "ball", Vector3.ZERO, Vector3.ONE * randf_range(1.2, 2.2), Color.WHITE, true)
			bomb.material_override = Surge.drop_paint()
		else:
			bomb = MeshInstance3D.new()
			bomb.mesh = Props.rock(i % 7)
			bomb.material_override = Props.stone(Color("4d2b32"))
			bomb.scale = Vector3.ONE * randf_range(1.0, 2.0)
			add_child(bomb)
		bomb.extra_cull_margin = 8.0
		var trail := Don.puffs(bomb, 5, Color(0.36, 0.28, 0.32, 0.75), {"period": 0.9, "rise": 1.2, "drift": 0.4, "sizes": Vector2(0.9, 2.6), "ember": 1.0})
		trail.custom_aabb = AABB(Vector3.ONE * -20, Vector3.ONE * 40)
		_bombs.append([bomb, Vector3(cos(a) * randf_range(6, 15), randf_range(17, 28), sin(a) * randf_range(6, 15)), Vector3(randf(), randf(), randf()) * 6.0])


## Une nappe tournée autour de l'axe, qui file vers le haut puis retombe en couronne déchirée.
func _fountain(wide: float, high: float, climb: float) -> void:
	var spots := PackedVector3Array()
	var uvs := PackedVector2Array()
	var looks := PackedVector2Array()
	var order := PackedInt32Array()
	var rows := SHAPE.size()
	for c in ROUND + 1:
		var a := TAU * c / ROUND
		var lump := 1.0 + 0.13 * sin(a * 5.0) + 0.08 * sin(a * 9.0 + 1.0)
		var far := 0.0
		for r in rows:
			var p: Vector2 = SHAPE[r]
			if r:
				far += Vector2((p.x - SHAPE[r - 1].x) * TALL, p.y - SHAPE[r - 1].y).length()
			spots.append(Vector3(cos(a) * p.y * wide * lump, p.x * TALL * high, sin(a) * p.y * wide * lump))
			uvs.append(Vector2(c * 14.0 / ROUND, far * 0.55))
			looks.append(Vector2(lerpf(0.90, 0.46, float(r) / rows), clampf((r - 6) / 3.0, -0.0, 1.0) if r >= 6 else -1.0))
	for c in ROUND:
		for r in rows - 1:
			# La couronne a ses propres sommets : la frange ne déborde pas sur le jet.
			if r == 5:
				continue
			var i := c * rows + r
			order.append_array([i, i + rows, i + 1, i + 1, i + rows, i + rows + 1])
	var view := _sheet(spots, uvs, looks, order, Surge.lava(climb, 0.05, 6.0))
	_jet.add_child(view)


## Une coulée : elle suit les bras de lave que la montagne porte déjà (Volcano.shape).
func _pour(start: float) -> void:
	var spots := PackedVector3Array()
	var uvs := PackedVector2Array()
	var looks := PackedVector2Array()
	var order := PackedInt32Array()
	var far := 0.0
	var last := Vector3.ZERO
	for r in 27:
		var up := lerpf(0.93, 0.05, r / 26.0)
		var bend := start + 0.22 * sin(up * 9.0 + start * 5.0)
		var out := (1.25 - 0.93 * up) * 0.96
		var mid := Vector2(cos(bend), sin(bend)) * Volcano.ISLAND * out
		var side := mid.normalized().orthogonal()
		var wide := 1.5 + 0.5 * sin(r * 1.3) + 0.9 * (1.0 - up)
		for k in 5:
			var off := mid + side * wide * (k - 2) * 0.5
			var ground := Volcano.shape(Volcano.PEAK.x + off.x, Volcano.PEAK.y + off.y, 0.0).x
			var spot := to_local(Vector3(Volcano.PEAK.x + off.x, ground + [0.05, 0.42, 0.62, 0.42, 0.05][k], Volcano.PEAK.y + off.y))
			if k == 2:
				far += spot.distance_to(last) if r else 0.0
				last = spot
			spots.append(spot)
			uvs.append(Vector2((k - 2) * wide * 0.5, 0.0))
			looks.append(Vector2([0.12, 0.42, 0.62, 0.42, 0.12][k], -1.0))
		for k in 5:
			uvs[-1 - k].y = far
	for r in 26:
		for k in 4:
			var i := r * 5 + k
			order.append_array([i, i + 1, i + 5, i + 1, i + 6, i + 5])
	var paint := Surge.lava(5.0, 0.0, 13.0)
	paint.set_shader_parameter("reach", 0.0)
	_pours.append(paint)
	add_child(_sheet(spots, uvs, looks, order, paint))


func _sheet(spots: PackedVector3Array, uvs: PackedVector2Array, looks: PackedVector2Array, order: PackedInt32Array, paint: Material) -> MeshInstance3D:
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = spots
	parts[Mesh.ARRAY_TEX_UV] = uvs
	parts[Mesh.ARRAY_TEX_UV2] = looks
	parts[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = paint
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.extra_cull_margin = 40.0
	return view


func _process(delta: float) -> void:
	_age += delta
	# La gerbe jaillit d'un trait, puis bat.
	var tall := (1.0 - exp(-_age * 4.5)) * (1.0 + 0.10 * sin(_age * 5.0) + 0.05 * sin(_age * 13.0))
	var wide := 0.75 + 0.35 * tall
	_jet.scale = Vector3(wide, maxf(tall, 0.01), wide)
	for i in _pours.size():
		_pours[i].set_shader_parameter("reach", maxf(0.0, _age - 0.5 - 0.12 * i) * (9.0 + i))
	for one: Array in _bombs:
		one[0].position = Vector3.UP * 6.0 + one[1] * _age + Vector3.DOWN * 8.5 * _age * _age
		one[0].rotation = one[2] * _age
