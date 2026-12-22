class_name Splash
extends Node3D
## Éclaboussure du lapin qui saute dans l'eau : écume à plat (planche de l'équipe),
## couronne de langues d'eau et gouttes. Tout bouge dans les shaders ; ce script avance l'horloge.

const SHEET := preload("res://assets/textures/water_splash.png")
const FOAM := preload("res://shaders/splash_foam.gdshader")
const JET := preload("res://shaders/splash_jet.gdshader")
const DROP := preload("res://shaders/splash_drop.gdshader")
const LIFE := 1.1
## Largeur de l'écume, en mètres, pour un plongeon ordinaire.
const WIDTH := 5.0
## Au-dessus de l'eau, pour que l'écume ne se mélange pas avec elle.
const LIFT := 0.05

## 1 = saut ordinaire dans l'eau profonde ; moins pour un pas dans l'eau, plus de haut.
var force := 1.0
var _paints: Array[ShaderMaterial] = []


## at est à la surface de l'eau calme.
static func burst(parent: Node, at: Vector3, power := 1.0) -> Splash:
	var splash := Splash.new()
	splash.name = "Splash"
	splash.force = power
	splash.position = at
	parent.add_child(splash, true)
	return splash


func _ready() -> void:
	_foam()
	# Mouvements réduits : l'écume suffit.
	if Game.motion:
		_crown()
		_drops()
	var clock := create_tween()
	clock.tween_method(_set_age, 0.0, LIFE, LIFE)
	clock.tween_callback(queue_free)


func _set_age(seconds: float) -> void:
	_paints[0].set_shader_parameter("age", seconds / LIFE)
	for paint in _paints.slice(1):
		paint.set_shader_parameter("age", seconds)


func _paint(shader: Shader) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = shader
	_paints.append(paint)
	return paint


func _foam() -> void:
	var sheet := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * WIDTH * force
	plane.subdivide_width = 3
	plane.subdivide_depth = 3
	sheet.mesh = plane
	sheet.position.y = LIFT
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.material_override = _paint(FOAM)
	_paints[0].set_shader_parameter("sheet", SHEET)
	sheet.extra_cull_margin = 10.0
	add_child(sheet)


func _batch(mesh: Mesh, shader: Shader, looks: Array[Color]) -> ShaderMaterial:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = looks.size()
	for i in looks.size():
		many.set_instance_transform(i, Transform3D.IDENTITY)
		many.set_instance_custom_data(i, looks[i])
	var view := MultiMeshInstance3D.new()
	view.multimesh = many
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.extra_cull_margin = 10.0
	view.material_override = _paint(shader)
	add_child(view)
	return view.material_override


func _crown() -> void:
	var looks: Array[Color] = []
	var count := 9
	for i in count:
		looks.append(Color((i + randf_range(-0.25, 0.25)) / count, randf_range(0.7, 1.25) * force, randf_range(0.0, 0.06), 0.35 * force))
	# Au milieu, une gerbe plus haute et presque droite.
	for i in 3:
		looks.append(Color(i / 3.0 + 0.1, randf_range(1.4, 1.9) * force, 0.05, -0.75 * force))
	_batch(_tongue(0.27 * sqrt(force)), JET, looks).set_shader_parameter("spread", 0.8 * force)


func _drops() -> void:
	var looks: Array[Color] = []
	for i in int(30 * force):
		var turn := randf() * TAU
		var push := randf_range(0.6, 3.2) * sqrt(force)
		looks.append(Color(cos(turn) * push, randf_range(3.2, 6.6) * sqrt(force), sin(turn) * push, randf_range(0.09, 0.2)))
	_batch(QuadMesh.new(), DROP, looks)


## Langue d'eau à quatre pans, haute de 1 m, au bout arrondi. La normale (x) dit quel pan est éclairé.
func _tongue(half: float) -> ArrayMesh:
	# Hauteur et largeur de chaque étage : un peu pincée au milieu, renflée vers le haut.
	const RINGS := [Vector2(0.0, 1.0), Vector2(0.45, 0.62), Vector2(0.78, 0.74), Vector2(0.94, 0.5), Vector2(1.0, 0.0)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var a := Vector3(cos(i * PI / 2), 0, sin(i * PI / 2)) * half
		var b := Vector3(cos((i + 1) * PI / 2), 0, sin((i + 1) * PI / 2)) * half
		tool.set_normal(Vector3.RIGHT if i % 2 else Vector3.LEFT)
		for ring in RINGS.size() - 1:
			var low: Vector2 = RINGS[ring]
			var high: Vector2 = RINGS[ring + 1]
			var foot := Vector3.UP * low.x
			var head := Vector3.UP * high.x
			for corner: Vector3 in [a * low.y + foot, b * low.y + foot, b * high.y + head, a * low.y + foot, b * high.y + head, a * high.y + head]:
				tool.add_vertex(corner)
	return tool.commit()
