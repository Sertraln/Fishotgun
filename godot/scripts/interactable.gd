class_name Interactable
extends Area3D
## Zone avec laquelle le joueur peut interagir avec la touche E.
## Le monde affiche "prompt" quand le joueur est dedans et appelle interact().

signal interacted(by: Node)

@export var prompt := "Appuyez sur E pour interagir"
@export var radius := 4.0


func _ready() -> void:
	add_to_group("interactable")
	monitoring = true
	monitorable = false
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	shape.shape = sphere
	add_child(shape)


func player_inside() -> bool:
	for body in get_overlapping_bodies():
		if body.is_in_group("player"):
			return true
	return false


## Vrai si ce lapin-là est dans la zone.
func holds(who: Node3D) -> bool:
	return overlaps_body(who)


func interact(by: Node) -> void:
	interacted.emit(by)
