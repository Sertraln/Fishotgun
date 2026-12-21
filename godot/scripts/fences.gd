extends Node3D
## Barrières en bois autour de la carte (consignes, section 6), première version.
## Modèle de l'équipe (assets/models/barriers, poteau à gauche + planches, 3 m).
## Pas de mur invisible : c'est un vrai obstacle de 1,25 m, mais un saut (1,4 m)
## permet de passer par-dessus, c'est voulu.
## Les panneaux suivent la pente et ne sont posés que sur la terre ferme.

const MESH := "res://assets/models/barriers/barriers.obj"
const TEXTURE := "res://assets/models/barriers/texture.png"
## Demi-côté du carré de barrières (la carte du carnet couvre ±170 m).
const HALF := 166.0
const STEP := 3.0
## Pente maximale entre les deux bouts d'un panneau (au-delà : falaise, pas de barrière).
const MAX_RISE := 1.4
const HEIGHT := 1.25
## Collision un peu plus basse que le visuel pour que le saut passe à coup sûr.
const SOLID := 1.05

var world: Node3D
var placed := 0


func plant(w: Node3D) -> void:
	world = w
	name = "Fences"
	w.add_child(self)
	var spots: Array[Transform3D] = []
	var corners := [Vector2(-HALF, -HALF), Vector2(HALF, -HALF), Vector2(HALF, HALF), Vector2(-HALF, HALF)]
	for side in 4:
		var a: Vector2 = corners[side]
		var b: Vector2 = corners[(side + 1) % 4]
		var count := int(a.distance_to(b) / STEP)
		for i in count:
			var p0 := a.lerp(b, float(i) / count)
			var p1 := a.lerp(b, float(i + 1) / count)
			var t: Variant = _panel(p0, p1)
			if t != null:
				spots.append(t)
	placed = spots.size()
	_build(spots)


## Transformation d'un panneau entre deux points, ou null s'il ne doit pas être posé.
func _panel(p0: Vector2, p1: Vector2) -> Variant:
	var h0: Variant = world.ground_height(p0.x, p0.y)
	var h1: Variant = world.ground_height(p1.x, p1.y)
	if h0 == null or h1 == null:
		return null
	var low: float = world.WATER_LEVEL + 0.15
	if h0 < low or h1 < low or absf(h1 - h0) > MAX_RISE:
		return null
	var along := (p1 - p0)
	var length := along.length()
	var yaw := -along.angle()
	var pitch := atan2(h1 - h0, length)
	var mid := (p0 + p1) * 0.5
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, pitch)
	basis = basis.scaled(Vector3(length / 3.05, 1.0, 1.0))
	# On enfonce un peu le panneau pour qu'il ne flotte pas au-dessus du sol en pente.
	return Transform3D(basis, Vector3(mid.x, minf(h0, h1) + absf(h1 - h0) * 0.5 - 0.06, mid.y))


func _build(spots: Array[Transform3D]) -> void:
	if spots.is_empty():
		return
	var mesh: Mesh = load(MESH)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = spots.size()
	var body := StaticBody3D.new()
	add_child(body)
	for i in spots.size():
		multi.set_instance_transform(i, spots[i])
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(3.0, SOLID, 0.3)
		shape.shape = box
		shape.transform = Transform3D(spots[i].basis.orthonormalized(), spots[i].origin + spots[i].basis.y.normalized() * SOLID * 0.5)
		body.add_child(shape)
	var view := MultiMeshInstance3D.new()
	view.multimesh = multi
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.extra_cull_margin = 16.0
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/toon_object.gdshader")
	mat.set_shader_parameter("albedo_tex", load(TEXTURE))
	mat.set_shader_parameter("use_tex", true)
	view.material_override = mat
	add_child(view)
