class_name Fences
extends Node3D
## Barrières en bois : le tour du village, le long de la côte et au pied des collines,
## et quelques clôtures derrière la boutique, le casino et près de l'étang.
## Le tracé est calculé par tools/bake_fences.gd (assets/data/fences.csv) : un poteau par ligne.
## Les pièces viennent de Blender (assets/models/barrieres.glb) : poteaux et panneaux séparés.
## Pas de mur invisible : c'est un vrai obstacle, mais un saut (1,4 m) permet de passer
## par-dessus, c'est voulu.

const CSV := "res://assets/data/fences.csv"
const PIECES := preload("res://assets/models/barrieres.glb")
## Longueur des panneaux dans Blender.
const PANEL := 2.5
## Collision un peu plus basse que le visuel pour que le saut passe à coup sûr.
const SOLID := 1.05

static var _posts: Array[Vector2] = []

var placed := 0


func plant(world: Node3D) -> void:
	name = "Fences"
	world.add_child(self)
	var spots := {}
	var body := StaticBody3D.new()
	# Couche 5, comme les troncs : le lapin s'y cogne, le bras de la caméra l'ignore.
	body.collision_layer = 1 << 4
	add_child(body)
	var last := {}
	for row in Game.read_csv(CSV):
		var at := Vector3(float(row["x"]), 0.0, float(row["z"]))
		var h: Variant = world.ground_height(at.x, at.z)
		at.y = h if h != null else 0.0
		_put(spots, row["post"], Transform3D(Basis(Vector3.UP, at.x * 7.0 + at.z), at))
		if last and last.run == row["run"]:
			var from: Vector3 = last.at
			# Retourner un panneau revient à échanger ses deux bouts.
			_put(spots, last.panel, _stretch(at, from) if last.flip == "1" else _stretch(from, at))
			_block(body, from, at)
			placed += 1
		last = {"run": row["run"], "at": at, "panel": row["panel"], "flip": row["flip"]}
	_build(spots)


## Vrai si (x, z) est à moins de « margin » mètres d'une barrière.
static func near(x: float, z: float, margin: float) -> bool:
	if _posts.is_empty():
		for row in Game.read_csv(CSV):
			_posts.append(Vector2(float(row["x"]), float(row["z"])))
	# Les poteaux sont à 2,5 m l'un de l'autre : la moitié suffit à couvrir les panneaux.
	var reach := sqrt(margin * margin + PANEL * PANEL * 0.25)
	for p in _posts:
		if absf(p.x - x) < reach and absf(p.y - z) < reach and p.distance_to(Vector2(x, z)) < reach:
			return true
	return false


func _put(spots: Dictionary, piece: String, pose: Transform3D) -> void:
	if not spots.has(piece):
		spots[piece] = [] as Array[Transform3D]
	spots[piece].append(pose)


## Panneau tendu entre deux poteaux : il suit la pente mais ses planches restent d'aplomb.
func _stretch(a: Vector3, b: Vector3) -> Transform3D:
	var along := (b - a) / PANEL
	return Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP).normalized()), (a + b) * 0.5)


func _block(body: StaticBody3D, a: Vector3, b: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(a.distance_to(b) + 0.2, SOLID, 0.24)
	shape.shape = box
	var along := (b - a).normalized()
	var side := along.cross(Vector3.UP).normalized()
	shape.transform = Transform3D(Basis(along, side.cross(along), side), (a + b) * 0.5 + Vector3.UP * SOLID * 0.5)
	body.add_child(shape)


func _build(spots: Dictionary) -> void:
	var pieces := PIECES.instantiate()
	for piece: String in spots:
		var source := pieces.find_child(piece) as MeshInstance3D
		var poses: Array[Transform3D] = spots[piece]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = source.mesh
		multi.instance_count = poses.size()
		for i in poses.size():
			multi.set_instance_transform(i, poses[i])
		var view := MultiMeshInstance3D.new()
		view.name = piece
		view.multimesh = multi
		view.material_override = Toon.to_toon(source.mesh.surface_get_material(0))
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.extra_cull_margin = 16.0
		add_child(view)
	pieces.free()
