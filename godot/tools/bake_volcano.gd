extends SceneTree
## Calcule le relief du plateau volcanique (Volcano.shape) et de la Banquise (Glacier.shape) sur une grille d'un mètre
## et enregistre leur sol (volcan.res, banquise.res ; couleur = cendre et lave, ou neige et glace) et la nappe de
## leur lac (volcan_eau.res, banquise_eau.res).
## À relancer si le terrain ou les constantes de scripts/volcano.gd ou glacier.gd changent, avant bake_shore.gd :
## godot --headless --path godot --script res://tools/bake_volcano.gd

const TERRAIN := "res://assets/models/terrain.obj"
const CELL := 2.5
## Bas de la jupe au bord du monde.
const UNDER := -3.0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var faces: PackedVector3Array = load(TERRAIN).get_faces()
	for i in faces.size():
		faces[i] *= Vector3(3.0, 2.0, 3.0)
	var collider := ConcavePolygonShape3D.new()
	collider.backface_collision = true
	collider.set_faces(faces)
	var shape := CollisionShape3D.new()
	shape.shape = collider
	var body := StaticBody3D.new()
	body.add_child(shape)
	root.add_child(body)
	await physics_frame
	await physics_frame
	var err := OK
	for land: GDScript in [Volcano, Glacier]:
		if err == OK:
			err = _bake_ground(land)
		if err == OK:
			err = _bake_pool(land, Volcano.EDGE if land == Volcano else Geometry2D.offset_polygon(Glacier.LAKE, 4.0)[0])
	quit(err)


func _bake_ground(land: GDScript) -> Error:
	var space := root.world_3d.direct_space_state
	var size: Vector2i = land.TO - land.FROM + Vector2i.ONE
	var points := PackedVector3Array()
	var tints := PackedColorArray()
	var raised := PackedByteArray()
	for z in size.y:
		for x in size.x:
			var at: Vector2i = Vector2i(x, z) + land.FROM
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, 400, at.y), Vector3(at.x, -100, at.y)))
			var s := Vector3(UNDER, 1.0, 0.0)
			var up := false
			if hit:
				s = land.shape(at.x, at.y, hit.position.y)
				up = s.x > hit.position.y + 0.02
				if not up:
					s.x = hit.position.y - 0.03
			points.append(Vector3(at.x, s.x, at.y))
			tints.append(Color(s.y, s.z, 0.0))
			raised.append(1 if up else 0)
	var used := {}
	var order := PackedInt32Array()
	for z in size.y - 1:
		for x in size.x - 1:
			var i := z * size.x + x
			var quad := [i, i + 1, i + size.x, i + size.x + 1]
			if not quad.any(func(k): return raised[k] == 1):
				continue
			# Diagonale la plus courte : les arêtes de la falaise restent nettes.
			var tris := [quad[0], quad[1], quad[2], quad[1], quad[3], quad[2]]
			if absf(points[quad[0]].y - points[quad[3]].y) < absf(points[quad[1]].y - points[quad[2]].y):
				tris = [quad[0], quad[1], quad[3], quad[0], quad[3], quad[2]]
			for k: int in tris:
				if not used.has(k):
					used[k] = used.size()
				order.append(used[k])
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	for k: int in used:
		verts.append(points[k])
		colors.append(tints[k])
	print("%s : %d sommets, %d triangles" % [land.GROUND.get_file(), verts.size(), order.size() / 3])
	return _save(verts, colors, order, land.GROUND)


## Nappe d'eau découpée exactement au bord du plateau : cachée sous la berge, nette à la cascade.
func _bake_pool(land: GDScript, edge: PackedVector2Array) -> Error:
	var verts := PackedVector3Array()
	var order := PackedInt32Array()
	var z := float(land.FROM.y)
	while z < land.TO.y - 2:
		var x := float(land.FROM.x)
		while x < land.TO.x - 2:
			var tile := PackedVector2Array([Vector2(x, z), Vector2(x + CELL, z), Vector2(x + CELL, z + CELL), Vector2(x, z + CELL)])
			for part in Geometry2D.intersect_polygons(tile, edge):
				var first := verts.size()
				for p in part:
					verts.append(Vector3(minf(p.x, 197.0), 0.0, minf(p.y, 197.0)))
				for k in Geometry2D.triangulate_polygon(part):
					order.append(first + k)
			x += CELL
		z += CELL
	print("Nappe : %d triangles" % (order.size() / 3))
	return _save(verts, PackedColorArray(), order, land.POOL)


func _save(verts: PackedVector3Array, colors: PackedColorArray, order: PackedInt32Array, path: String) -> Error:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	if colors:
		arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
