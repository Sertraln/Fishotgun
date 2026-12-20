class_name Shell
extends Interactable
## Coquillage ou étoile de mer à ramasser sur la plage.

signal picked(kind: String)

const KINDS := [
	{"name": "un coquillage", "col": Color(1.0, 0.72, 0.66)},
	{"name": "une étoile de mer", "col": Color(1.0, 0.62, 0.25)},
	{"name": "un coquillage", "col": Color(0.98, 0.92, 0.8)},
]

var _kind: Dictionary


func _ready() -> void:
	prompt = "Appuyez sur E pour ramasser"
	radius = 1.6
	super._ready()
	_kind = KINDS.pick_random()
	var mi := MeshInstance3D.new()
	if _kind.name == "une étoile de mer":
		var star := CylinderMesh.new()
		star.top_radius = 0.4
		star.bottom_radius = 0.4
		star.height = 0.05
		star.radial_segments = 5
		star.rings = 1
		mi.mesh = star
	else:
		var sph := SphereMesh.new()
		sph.radius = 0.26
		sph.height = 0.22
		sph.radial_segments = 8
		sph.rings = 4
		mi.mesh = sph
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/toon_object.gdshader")
	mat.set_shader_parameter("albedo_col", _kind.col)
	mi.material_override = mat
	mi.rotation.y = randf() * TAU
	mi.extra_cull_margin = 2.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	interacted.connect(func(_by):
		picked.emit(_kind.name)
		queue_free())
