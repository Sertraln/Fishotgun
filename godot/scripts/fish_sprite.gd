class_name FishSprite
extends RefCounted
## Le dessin d'un poisson dans le monde, à plat et tel quel, visible des deux côtés.

static var _meshes := {}


## Le dessin centré, à la longueur voulue. lift : avance vers la caméra, en mètres.
static func make(id: String, long: float, mut := 0, lift := 0.0) -> MeshInstance3D:
	var body := MeshInstance3D.new()
	body.mesh = mesh(id)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/sprite_fish.gdshader")
	paint.set_shader_parameter("art", _art(id))
	paint.set_shader_parameter("skin", mut)
	paint.set_shader_parameter("lift", lift)
	body.material_override = paint
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.extra_cull_margin = 4.0
	body.scale = Vector3.ONE * long
	return body


## À plusieurs, chacun voit son poisson, et celui des autres en fantôme, à leur couleur (split.gd règle qui voit quoi).
static func haunt(body: MeshInstance3D, tint: Color, own: int, others: int) -> void:
	var ghost := MeshInstance3D.new()
	ghost.name = "Ghost"
	ghost.mesh = body.mesh
	ghost.top_level = true
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.extra_cull_margin = 4.0
	ghost.material_override = body.material_override.duplicate()
	ghost.material_override.set_shader_parameter("ghost", Color(tint, 0.6))
	ghost.layers = others
	body.layers = own
	body.add_child(ghost)


static func _art(id: String) -> Texture2D:
	return load("res://assets/textures/fish/%s.png" % id)


## Plan de longueur 1, cadré sur la partie dessinée de l'image.
static func mesh(id: String) -> ArrayMesh:
	if _meshes.has(id):
		return _meshes[id]
	var art := _art(id).get_image()
	if art.is_compressed():
		art.decompress()
	var used := art.get_used_rect()
	var half := Vector2(used.size) / float(maxi(used.size.x, used.size.y)) * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		st.set_uv((Vector2(used.position) + c * Vector2(used.size)) / Vector2(art.get_size()))
		st.add_vertex(Vector3((c.x * 2.0 - 1.0) * half.x, (1.0 - c.y * 2.0) * half.y, 0))
	_meshes[id] = st.commit()
	return _meshes[id]
