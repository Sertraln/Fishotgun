class_name PineTree
extends Node3D
## Sapin à trois étages, d'après le premier sapin Blender de l'équipe.
## Le modèle (assets/models/pine.glb) est fait de petits triangles : il suit bien le monde en rouleau.
## Tous les sapins partagent le même maillage.
static var pine_mesh: Mesh


func _ready() -> void:
	if not pine_mesh:
		var source: Node = preload("res://assets/models/pine.glb").instantiate()
		pine_mesh = (source.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		source.free()
	var body := MeshInstance3D.new()
	body.mesh = pine_mesh
	add_child(body)
	Toon.apply(self)


func shake() -> void:
	var tw := create_tween()
	for i in 6:
		tw.tween_property(self, "rotation:z", 0.079 * (1 if i % 2 else -1), 0.061)
	tw.tween_property(self, "rotation:z", 0.0, 0.08)
