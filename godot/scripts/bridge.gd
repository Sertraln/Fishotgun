class_name Bridge
extends Node3D
## Pont en bois au-dessus de l'embouchure de la Grande Mâchoire, juste avant la cascade.
## Il relie les deux berges du plateau. Modèle Blender (assets/models/pont.glb), même bois que les
## barrières : le garde-corps arrête la marche, un saut passe par-dessus.
## Les chemins et la carte (tools/bake_paths.gd, tools/bake_atlas.gd) lisent SOUTH et NORTH.

## Les deux entrées (x, z), à 25 m l'une de l'autre, parallèles au seuil de la cascade.
const SOUTH := Vector2(63.24, 62.75)
const NORTH := Vector2(71.56, 39.17)
## Cotes du modèle : demi-largeur du tablier, flèche de l'arche, dessus du tablier au ras des rives.
const HALF_WIDTH := 1.4
const RISE := 1.05
const LIFT := 0.06
const BAYS := 10
## Hauteur du garde-corps, la même que les barrières (Fences.SOLID, qu'on ne peut pas lire ici :
## les outils et les tests chargent ce script avant les autoloads).
const RAIL := 1.05
const MODEL := preload("res://assets/models/pont.glb")


func plant(world: Node3D) -> void:
	name = "Bridge"
	world.add_child(self)
	var ends: Array[Vector3] = []
	for p: Vector2 in [SOUTH, NORTH]:
		var h: Variant = world.ground_height(p.x, p.y)
		ends.append(Vector3(p.x, h if h != null else Volcano.HEIGHT, p.y))
	var along := (ends[1] - ends[0]).normalized()
	var side := along.cross(Vector3.UP).normalized()
	transform = Transform3D(Basis(along, side.cross(along), side), (ends[0] + ends[1]) * 0.5)
	var look := MODEL.instantiate()
	add_child(look)
	Toon.apply(look)
	for mesh: MeshInstance3D in look.find_children("*", "MeshInstance3D", true, false):
		mesh.extra_cull_margin = 16.0
	_block(ends[0].distance_to(ends[1]))


## Tablier et garde-corps en boîtes, travée par travée : elles suivent l'arche.
func _block(length: float) -> void:
	var body := StaticBody3D.new()
	# Couche 5, comme les barrières : le lapin s'y appuie, le bras de la caméra l'ignore.
	body.collision_layer = 1 << 4
	add_child(body)
	for i in BAYS:
		var a := _top(float(i) / BAYS, length)
		var b := _top(float(i + 1) / BAYS, length)
		var lean := Basis(Vector3.BACK, (b - a).angle())
		var middle := (a + b) * 0.5
		for part: Array in [
			[Vector3(0, -0.2, 0), Vector3(a.distance_to(b), 0.4, HALF_WIDTH * 2.0 + 0.2)],
			[Vector3(0, RAIL * 0.5, HALF_WIDTH + 0.05), Vector3(a.distance_to(b) + 0.1, RAIL, 0.2)],
			[Vector3(0, RAIL * 0.5, -HALF_WIDTH - 0.05), Vector3(a.distance_to(b) + 0.1, RAIL, 0.2)]]:
			var box := BoxShape3D.new()
			box.size = part[1]
			var shape := CollisionShape3D.new()
			shape.shape = box
			shape.transform = Transform3D(lean, Vector3(middle.x, middle.y, 0) + lean * part[0])
			body.add_child(shape)


## Dessus du tablier dans le repère du pont, « t » allant de 0 (rive sud) à 1 (rive nord).
static func _top(t: float, length: float) -> Vector2:
	return Vector2((t - 0.5) * length, LIFT + RISE * (1.0 - pow(2.0 * t - 1.0, 2.0)))


## Distance à l'axe du pont, vue de dessus.
static func gap(x: float, z: float) -> float:
	var p := Vector2(x, z)
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, SOUTH, NORTH))


## Vrai si le tablier couvre (x, z), d'une entrée à l'autre.
static func over(x: float, z: float) -> bool:
	var along := NORTH - SOUTH
	var t := (Vector2(x, z) - SOUTH).dot(along) / along.length_squared()
	return t >= 0.0 and t <= 1.0 and gap(x, z) < HALF_WIDTH + 0.4
