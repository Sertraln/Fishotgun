class_name Splash
extends Node3D
## Éclaboussure du lapin qui saute dans l'eau, en dessins 2D animés : l'écume à plat
## sur l'eau (dessin de l'équipe) et la gerbe avec ses gouttes, face à la caméra.

const FOAM_SHEET := preload("res://assets/textures/splash_foam.png")
const CROWN_SHEET := preload("res://assets/textures/splash_crown.png")
const FOAM := preload("res://shaders/splash_foam.gdshader")
const CROWN := preload("res://shaders/splash_crown.gdshader")
## Durées des deux dessins, en secondes.
const FOAM_LIFE := 1.1
const CROWN_LIFE := 0.8
## Largeur de l'écume, en mètres, pour un plongeon ordinaire.
const FOAM_WIDTH := 3.75
## Taille de la gerbe : images de 96 x 80 pixels, l'impact est à 62 pixels du haut.
const CROWN_PIXEL := 0.034
const CROWN_CELL := Vector2(96, 80)
const CROWN_FOOT := 62.0
## Au-dessus de l'eau, pour que l'écume ne se mélange pas avec elle.
const LIFT := 0.05

## 1 = saut ordinaire dans l'eau profonde ; moins pour un pas dans l'eau, plus de haut.
var force := 1.0
## Quelqu'un se débat : l'écume et les gerbes tournent en boucle, l'une relayant l'autre.
var endless := false
var _clock := 0.0
## [matière, durée du dessin, décalage].
var _loops: Array = []


## at est à la surface de l'eau calme.
static func burst(parent: Node, at: Vector3, power := 1.0) -> Splash:
	var splash := Splash.new()
	splash.name = "Splash"
	splash.force = power
	splash.position = at
	parent.add_child(splash, true)
	return splash


## Un remous qui ne s'arrête pas, à déplacer avec celui qui le fait.
static func churn(parent: Node, power := 1.0) -> Splash:
	var splash := Splash.new()
	splash.force = power
	splash.endless = true
	parent.add_child(splash)
	return splash


func _ready() -> void:
	if endless:
		_boil()
		return
	set_process(false)
	var clock := create_tween().set_parallel()
	var foam := _foam()
	clock.tween_property(foam.material_override, "shader_parameter/age", 1.0, FOAM_LIFE)
	# Mouvements réduits : l'écume suffit.
	if Game.motion:
		var crown := _crown()
		clock.tween_property(crown.material_override, "shader_parameter/age", 1.0, CROWN_LIFE)
		clock.tween_callback(crown.hide).set_delay(CROWN_LIFE)
	clock.chain().tween_callback(queue_free)


func _foam() -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * FOAM_WIDTH * force
	plane.subdivide_width = 3
	plane.subdivide_depth = 3
	var foam := _show(plane, FOAM, FOAM_SHEET, Vector2(4, 2))
	foam.position.y = LIFT
	return foam


func _crown() -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = CROWN_CELL * CROWN_PIXEL * force
	quad.center_offset.y = (CROWN_FOOT - CROWN_CELL.y * 0.5) * CROWN_PIXEL * force
	return _show(quad, CROWN, CROWN_SHEET, Vector2(5, 2))


func _boil() -> void:
	for i in 2:
		_loops.append([_foam().material_override, FOAM_LIFE * 1.3, i / 2.0])
	for i in 3 if Game.motion else 0:
		var crown := _crown()
		# Tout autour de lui : une gerbe devant, les autres dans son dos.
		crown.material_override.set_shader_parameter("ahead", 0.7 if i == 0 else -0.35)
		if i == 0:
			crown.scale = Vector3(1.0, 0.34, 1.0)
		_loops.append([crown.material_override, CROWN_LIFE * 1.25, i / 3.0])


func _process(delta: float) -> void:
	_clock += delta
	for one: Array in _loops:
		one[0].set_shader_parameter("age", fposmod(_clock / one[1] + one[2], 1.0))


func _show(mesh: Mesh, shader: Shader, sheet: Texture2D, frames: Vector2) -> MeshInstance3D:
	var paint := ShaderMaterial.new()
	paint.shader = shader
	paint.set_shader_parameter("sheet", sheet)
	paint.set_shader_parameter("frames", frames)
	paint.set_shader_parameter("flipped", randf() < 0.5)
	# Sans valeur de départ, l'animation ne peut pas la lire.
	paint.set_shader_parameter("age", 0.0)
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = paint
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.extra_cull_margin = 10.0
	add_child(view)
	return view
