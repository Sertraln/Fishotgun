class_name PineTree
extends Node3D
## Sapin à trois étages, d'après le premier sapin Blender de l'équipe.
## Le modèle (assets/models/pine.glb) est fait de petits triangles : il suit bien le monde en rouleau.
## Tous les sapins partagent le même maillage.
static var pine_mesh: Mesh
static var _leaves: Array[Material] = []


func _ready() -> void:
	if not pine_mesh:
		var source: Node = preload("res://assets/models/pine.glb").instantiate()
		pine_mesh = (source.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		source.free()
	var body := MeshInstance3D.new()
	body.mesh = pine_mesh
	add_child(body)
	Toon.apply(self)
	# Ses teintes fondues en une seule passe : il y a des centaines de sapins.
	Toon.melt(self)
	# Matériaux propres aux sapins : ils laissent voir le lapin quand ils passent devant lui.
	if _leaves.is_empty():
		for s in body.mesh.get_surface_count():
			var own := body.get_surface_override_material(s).duplicate() as ShaderMaterial
			own.set_shader_parameter("see_through", true)
			_leaves.append(own)
	for s in _leaves.size():
		body.set_surface_override_material(s, _leaves[s])


func shake() -> void:
	var tw := create_tween()
	for i in 6:
		tw.tween_property(self, "rotation:z", 0.079 * (1 if i % 2 else -1), 0.061)
	tw.tween_property(self, "rotation:z", 0.0, 0.08)
