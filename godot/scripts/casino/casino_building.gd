class_name CasinoBuilding
extends Interactable
## Petit casino posé dans le village. Modèle provisoire construit dans Godot
## (une boîte arrondie, un toit et une enseigne lumineuse), à remplacer par un modèle Blender.

func _ready() -> void:
	prompt = "Appuyez sur E pour entrer au casino"
	radius = 4.5
	super._ready()
	var shader: Shader = load("res://shaders/toon_object.gdshader")
	_box(Vector3(5.0, 3.0, 4.0), Vector3(0, 1.5, 0), Color(0.62, 0.32, 0.62), shader)
	_box(Vector3(5.6, 0.5, 4.6), Vector3(0, 3.25, 0), Color(0.9, 0.3, 0.35), shader)
	_box(Vector3(1.3, 2.0, 0.1), Vector3(0, 1.0, 2.02), Color(0.25, 0.1, 0.2), shader)
	for x in [-1.7, 1.7]:
		_box(Vector3(1.0, 0.9, 0.1), Vector3(x, 1.7, 2.02), Color(1.0, 0.85, 0.4), shader)
	var sign := Label3D.new()
	sign.text = "CASINO"
	sign.font_size = 96
	sign.outline_size = 18
	sign.modulate = Color(1.0, 0.85, 0.3)
	sign.outline_modulate = Color(0.5, 0.05, 0.25)
	sign.position = Vector3(0, 4.1, 2.0)
	add_child(sign)
	var blob := Toon.blob_shadow(7.0)
	blob.position.y = 0.04
	add_child(blob)
	# Collision du bâtiment.
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(5.0, 3.5, 4.0)
	shape.shape = box
	shape.position.y = 1.75
	body.add_child(shape)
	add_child(body)


func _box(size: Vector3, pos: Vector3, col: Color, shader: Shader) -> void:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.position = pos
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("albedo_col", col)
	mi.material_override = mat
	mi.extra_cull_margin = 4.0
	add_child(mi)
