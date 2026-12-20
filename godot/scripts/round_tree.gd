class_name RoundTree
extends Node3D
## Arbre rond et touffu façon Animal Crossing, construit dans Godot.
## Modèle provisoire en attendant un vrai modèle Blender de l'équipe.

const TRUNK_COL := Color(0.55, 0.36, 0.22)
const LEAF_COLS := [Color(0.24, 0.55, 0.3), Color(0.3, 0.62, 0.32), Color(0.2, 0.5, 0.36)]

static var _trunk_mat: ShaderMaterial
static var _leaf_mats: Array[ShaderMaterial] = []

## Petite secousse quand on secoue l'arbre.
func shake() -> void:
	var tw := create_tween()
	for i in 6:
		tw.tween_property(self, "rotation:z", 0.06 * (1 if i % 2 == 0 else -1), 0.06)
	tw.tween_property(self, "rotation:z", 0.0, 0.08)


func _ready() -> void:
	_make_materials()
	var trunk := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.26
	cyl.bottom_radius = 0.38
	cyl.height = 1.5
	cyl.radial_segments = 8
	cyl.rings = 1
	trunk.mesh = cyl
	trunk.position.y = 0.75
	trunk.material_override = _trunk_mat
	add_child(trunk)
	# Feuillage : une grosse boule et quelques plus petites autour.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(global_position) if is_inside_tree() else randi()
	# Proportions Animal Crossing : tronc court, feuillage large et rond (environ 2,5 fois le lapin).
	var blobs := [Vector3(0, 2.45, 0)]
	for i in 4:
		var a := TAU * i / 4.0 + rng.randf() * 0.6
		blobs.append(Vector3(cos(a) * 0.75, 2.05 + rng.randf() * 0.4, sin(a) * 0.75))
	for i in blobs.size():
		var mi := MeshInstance3D.new()
		var sph := SphereMesh.new()
		var r := 1.15 if i == 0 else rng.randf_range(0.7, 0.9)
		sph.radius = r
		sph.height = r * 1.9
		sph.radial_segments = 10
		sph.rings = 6
		mi.mesh = sph
		mi.position = blobs[i]
		mi.material_override = _leaf_mats[rng.randi() % _leaf_mats.size()]
		add_child(mi)
	for child in get_children():
		(child as MeshInstance3D).extra_cull_margin = 4.0
		(child as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _make_materials() -> void:
	if _trunk_mat:
		return
	var shader: Shader = load("res://shaders/toon_object.gdshader")
	_trunk_mat = ShaderMaterial.new()
	_trunk_mat.shader = shader
	_trunk_mat.set_shader_parameter("albedo_col", TRUNK_COL)
	for c in LEAF_COLS:
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("albedo_col", c)
		_leaf_mats.append(m)
