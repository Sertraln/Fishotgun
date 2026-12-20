class_name FishingSpot
extends Interactable
## Point de pêche : une ou deux ombres de poissons tournent sous la surface
## (dans la version Ursina, les points étaient invisibles ; ensuite il y avait un rond blanc).

const SWIM_RADIUS := 1.6

var _shadows: Array[Node3D] = []
var _phase: Array[float] = []
var _speed: Array[float] = []


func _ready() -> void:
	prompt = "Appuyez sur E pour pêcher"
	radius = 7.0
	super._ready()
	var shader: Shader = load("res://shaders/fish_shadow.gdshader")
	var count := 1 + int(randf() < 0.5)
	for i in count:
		var fish := FishDB.generate_pool(1)[0]
		var tex: Texture2D = load(FishDB.shadow_path(fish))
		var size: float = 2.2 * FishDB.stats(fish).size
		var mi := MeshInstance3D.new()
		var quad := PlaneMesh.new()
		# Les images d'ombres sont carrées (512 x 512), le poisson est au milieu.
		quad.size = Vector2(size, size)
		mi.mesh = quad
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("shadow_tex", tex)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 4.0
		add_child(mi)
		_shadows.append(mi)
		_phase.append(randf() * TAU)
		_speed.append(randf_range(0.5, 0.9) * (1.0 if randf() < 0.5 else -1.0))


func _process(delta: float) -> void:
	for i in _shadows.size():
		_phase[i] += _speed[i] * delta
		var p := _phase[i]
		var r := SWIM_RADIUS * (0.7 + 0.3 * sin(p * 1.7 + i))
		var pos := Vector3(cos(p) * r, 0.0, sin(p) * r)
		_shadows[i].position = pos
		# Le poisson regarde dans le sens de la nage (tête vers +X dans l'image).
		var vel := Vector3(-sin(p), 0, cos(p)) * signf(_speed[i])
		_shadows[i].rotation.y = atan2(-vel.z, vel.x) + sin(p * 6.0) * 0.12
