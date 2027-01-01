class_name Surge
extends Node3D
## Une vague de lave qui déferle vers +Z : un vrai rouleau, qui se creuse devant et se déchire à la crête. « gap » (son
## milieu et sa demi-largeur) y ouvre un passage. Sert au combat (fight.gd) et à la fuite (antre.gd).

## Le profil : profondeur et hauteur, du dos au pied.
const PROFILE := [Vector2(-2.6, 0.0), Vector2(-1.7, 0.30), Vector2(-0.9, 0.68), Vector2(-0.25, 0.94), Vector2(0.25, 1.0), Vector2(0.62, 0.90), Vector2(0.50, 0.68), Vector2(0.16, 0.44), Vector2(0.10, 0.22), Vector2(0.42, 0.06), Vector2(1.0, -0.06)]
const CREST := 4

## Les trois tons du moment, du sombre au clair, quand ce n'est pas de la lave (arenes.gd). Vide : de la lave.
static var tones: Array = []

var tall := 1.0
var gap := Vector2.ZERO
var foam: CPUParticles3D


static func make(parent: Node3D, wide: float, high: float, hole := Vector2.ZERO, lit := true) -> Surge:
	var made := Surge.new()
	made.tall = high
	made.gap = hole
	parent.add_child(made)
	made._build(wide, lit)
	return made


## La part de sa hauteur qu'elle garde à cet endroit : rien dans le passage.
func at(x: float) -> float:
	return smoothstep(gap.y - 0.5, gap.y + 0.3, absf(x - gap.x)) if gap.y > 0.0 else 1.0


func _build(wide: float, lit: bool) -> void:
	var columns := int(wide / 0.4)
	var deep := 0.55 + 0.45 * tall
	var spots := PackedVector3Array()
	var uvs := PackedVector2Array()
	var looks := PackedVector2Array()
	var order := PackedInt32Array()
	var rows := PROFILE.size() + 2
	for c in columns + 1:
		var x := wide * (float(c) / columns - 0.5)
		# Elle meurt aux deux bouts.
		var high := tall * at(x) * smoothstep(0.0, 1.6, wide / 2.0 - absf(x) + 0.05)
		var far := 0.0
		for r in PROFILE.size():
			var p: Vector2 = PROFILE[r]
			if r:
				far += (p - PROFILE[r - 1]).length() * tall
			spots.append(Vector3(x, p.y * high, p.x * deep * (0.35 + 0.65 * high / tall)))
			uvs.append(Vector2(x, far))
			looks.append(Vector2(clampf(p.y, 0.0, 1.0) * high / tall, -1.0))
		# La frange, dressée sur la crête.
		for k in 2:
			spots.append(Vector3(x, high * (1.0 + 0.34 * k), (PROFILE[CREST].x + 0.05 + 0.2 * k) * deep * (0.35 + 0.65 * high / tall)))
			uvs.append(Vector2(x, 0.0))
			looks.append(Vector2(1.0, float(k)))
	for c in columns:
		for r in rows - 1:
			if r == PROFILE.size() - 1:
				continue
			var i := c * rows + r
			order.append_array([i, i + rows, i + 1, i + 1, i + rows, i + rows + 1])
	var parts := []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = spots
	parts[Mesh.ARRAY_TEX_UV] = uvs
	parts[Mesh.ARRAY_TEX_UV2] = looks
	parts[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	var roll := MeshInstance3D.new()
	roll.mesh = mesh
	roll.material_override = lava(3.0 + tall)
	roll.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	roll.extra_cull_margin = 10.0
	add_child(roll)
	foam = CPUParticles3D.new()
	foam.amount = int(wide * 3.0)
	foam.lifetime = 0.65
	foam.local_coords = false
	foam.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	var from := PackedVector3Array()
	for i in 40:
		var x := randf_range(-0.48, 0.48) * wide
		if at(x) > 0.9:
			from.append(Vector3(x, tall, 0.3))
	foam.emission_points = from
	foam.direction = Vector3(0, 1, 0.5)
	foam.spread = 30.0
	foam.gravity = Vector3(0, -12, 0)
	foam.initial_velocity_min = 1.5
	foam.initial_velocity_max = 4.0 + tall
	drops(foam, 0.13 + 0.05 * tall)
	add_child(foam)
	if lit and tones.is_empty():
		var glow := Props.lamp(self, Vector3(0, tall + 0.8, 1.2), Color("ff7a30"), 9.0, 3.4)
		glow.light_cull_mask &= ~Toon.CHARACTERS
		var warm := Props.lamp(self, Vector3(0, tall + 0.4, 1.0), Color("ff9a4a"), 8.0, 1.3)
		warm.light_cull_mask = Toon.CHARACTERS


static func lava(climb: float, swell := 0.16, grain := 9.0) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/lava_wave.gdshader")
	paint.set_shader_parameter("mosaic", Trails.WATER_MOSAIC)
	paint.set_shader_parameter("climb", climb)
	paint.set_shader_parameter("swell", swell)
	paint.set_shader_parameter("grain", grain)
	return dye(paint)


static func drop_paint() -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/lava_drop.gdshader")
	return dye(paint)


static func dye(paint: ShaderMaterial) -> ShaderMaterial:
	paint.set_shader_parameter("dyed", not tones.is_empty())
	for i in tones.size():
		paint.set_shader_parameter(["dye_low", "dye_mid", "dye_high"][i], tones[i])
	return paint


## Des gouttes de lave rondes, qui refroidissent en retombant.
static func drops(from: CPUParticles3D, size: float) -> void:
	var ball := SphereMesh.new()
	ball.radial_segments = 8
	ball.rings = 4
	ball.radius = size
	ball.height = size * 2.0
	ball.material = drop_paint()
	from.mesh = ball
	from.scale_amount_min = 0.45
	from.scale_amount_max = 1.2
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 0.7))
	shrink.add_point(Vector2(0.25, 1.0))
	shrink.add_point(Vector2(1, 0.25))
	from.scale_amount_curve = shrink
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	ramp.colors = PackedColorArray([Color.WHITE, Color(0.8, 0.8, 0.8), Color(0.1, 0.1, 0.1)])
	from.color_ramp = ramp
	from.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	from.extra_cull_margin = 40.0
