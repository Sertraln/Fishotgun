class_name Semis
extends Node3D
## Le décor semé dans les nouvelles zones : fleurs géantes, cactus, cristaux, rochers… Tout est placé une fois pour
## toutes par tools/bake_semis.gd ; ici, on l'habille et on plante les sapins, qui se laissent secouer.

var _shaken := {}


func plant(world: Node3D) -> void:
	name = "Semis"
	world.add_child(self)
	var sown := lots("res://assets/models/semis.scn")
	add_child(sown)
	Flore.new().plant(world, sown)
	var woods := Node3D.new()
	woods.name = "Sapins"
	add_child(woods)
	for row in Game.read_csv("res://assets/data/sapins.csv"):
		var p := Vector2(float(row.x), float(row.z))
		world._plant_pine(woods, Vector3(p.x, world.ground_height(p.x, p.y), p.y), woods.get_child_count() * 2.4, float(row.size))
		if int(row.zone) == Pays.GLACE:
			Banquise.frost(woods.get_child(-1))


## Les lots d'un semis (tools/bake_semis.gd), habillés ; seul ce qui se voit de loin est cerné.
static func lots(path: String, inked := 90.0) -> Node3D:
	var all: Node3D = load(path).instantiate()
	for view in all.get_children():
		if view is MultiMeshInstance3D:
			if view.multimesh.mesh == null:
				view.multimesh.mesh = Bourgs.mesh(String(view.name).rsplit("_", true, 2)[0])
			Bourgs.dress(view, view.multimesh.mesh, view.visibility_range_end > inked)
	return all


## Le même frisson que les sapins (pine_tree.gd), pour un arbre d'un lot.
func shake(many: MultiMesh, i: int) -> void:
	var home := many.get_instance_transform(i)
	if _shaken.has([many, i]):
		return
	_shaken[[many, i]] = true
	var sway := create_tween()
	sway.tween_method(func(t: float) -> void:
		many.set_instance_transform(i, Transform3D(Basis(Vector3.BACK, 0.079 * sin(t * TAU * 3.0) * (1.0 - t)) * home.basis, home.origin))
		Flore.stale = true, 0.0, 1.0, 0.45)
	sway.tween_callback(func() -> void: _shaken.erase([many, i]))


## Un palmier entre la caméra et l'eau, et l'on ne pêche plus : on les couche le temps d'une prise.
## Rend de quoi les relever : [lot, numéro, place].
func part(from: Vector3, to: Vector3) -> Array:
	var gone := []
	for view: MultiMeshInstance3D in find_children("*", "MultiMeshInstance3D", true, false):
		if view.visibility_range_end < 90.0 and view.multimesh.mesh.get_aabb().size.y < 2.0:
			continue
		var wide: Vector3 = view.multimesh.mesh.get_aabb().size
		for i in view.multimesh.instance_count:
			var place := view.multimesh.get_instance_transform(i)
			var at := view.global_transform * place.origin
			var near := Geometry3D.get_closest_point_to_segment(at, Vector3(from.x, at.y, from.z), Vector3(to.x, at.y, to.z))
			# Déjà couché : il est au voisin, qui le relèvera.
			if place.basis.y.length() > 0.01 and near.distance_to(at) < maxf(wide.x, wide.z) * 0.5 * place.basis.x.length() + 1.0:
				gone.append([view.multimesh, i, place])
				view.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), place.origin))
	Flore.stale = true
	return gone


static func restore(gone: Array) -> void:
	for one: Array in gone:
		one[0].set_instance_transform(one[1], one[2])
	Flore.stale = true
