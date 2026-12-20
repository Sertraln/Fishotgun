class_name BusStop
extends Interactable
## Arrêt du Fishobus : permet de voyager d'un arrêt à l'autre
## (dans la version Ursina, chaque arrêt menait seulement devant la boutique).

var stop_name := ""


func _ready() -> void:
	prompt = "[E]   Appeler le FishoBus"
	radius = 3.0
	super._ready()
	var sign: Node3D = (load("res://assets/models/bus_sign.glb") as PackedScene).instantiate()
	sign.scale = Vector3.ONE * 0.55
	add_child(sign)
	Toon.apply(sign)
	var blob := Toon.blob_shadow(1.4)
	blob.position.y = 0.04
	add_child(blob)
	var label := Label3D.new()
	label.text = stop_name
	label.font_size = 48
	label.outline_size = 12
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 2.95
	label.visibility_range_end = 30.0
	label.no_depth_test = false
	label.modulate = Color(1, 0.95, 0.8)
	add_child(label)


## Point où le lapin apparaît en arrivant (devant le panneau, côté caméra).
func arrival_point() -> Vector3:
	return global_position + Vector3(0, 0.5, 2.0)
