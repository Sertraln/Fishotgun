class_name Props
extends RefCounted

static var palette := {}
static var forms := {}

## Matériaux partagés, tous soumis à la courbure du monde en rouleau
## (sinon les décors lointains semblent flotter au-dessus du sol qui s'enroule).
static func material(color: Color, neon := false) -> Material:
	var key := color.to_html()+str(neon)
	if not palette.has(key):
		var m := ShaderMaterial.new()
		if neon or color.a < 1:
			m.shader = preload("res://shaders/prop_neon.gdshader") if color.a < 1 else preload("res://shaders/prop_neon_opaque.gdshader")
			m.set_shader_parameter("albedo_col", color)
			if color.a < 1 and not neon:
				# Transparent mais éclairé à l'origine : on garde une teinte un peu plus sombre.
				m.set_shader_parameter("albedo_col", Color(color.r*.85,color.g*.85,color.b*.85,color.a))
		else:
			m.shader = preload("res://shaders/toon_object.gdshader")
			m.set_shader_parameter("albedo_col", color)
		palette[key] = m
	return palette[key]

## Même couleur unie, mais taillée en plaques comme la roche du décor ; « depth » : leur contraste.
static func stone(color: Color, depth := 1.0) -> Material:
	var key := color.to_html() + "stone%.2f" % depth
	if not palette.has(key):
		var m := material(color).duplicate() as ShaderMaterial
		m.set_shader_parameter("stone", true)
		m.set_shader_parameter("stone_depth", depth)
		m.set_shader_parameter("stone_mosaic", Trails.GRASS_MOSAIC)
		palette[key] = m
	return palette[key]

## La même matière en blanc, qui prend la teinte de chaque sommet (fused). Rien si elle ne s'y prête pas : les veines
## du bois ont besoin de savoir où est chaque pièce, et le verre de se trier.
static func _dyed(paint: ShaderMaterial) -> Material:
	var key: Variant = palette.find_key(paint)
	var color: Variant = paint.get_shader_parameter("albedo_col") if key != null else null
	if color == null or color.a < 1.0 or paint.get_shader_parameter("wood"):
		return null
	var dyed: String = "dyed" + String(key).trim_prefix(color.to_html())
	if not palette.has(dyed):
		var m := paint.duplicate() as ShaderMaterial
		m.set_shader_parameter("albedo_col", Color.WHITE)
		m.set_shader_parameter("use_vertex_color", true)
		palette[dyed] = m
	return palette[dyed]

## Même couleur, veinée comme une planche ou un rondin.
static func wood(color: Color) -> Material:
	var key := color.to_html() + "wood"
	if not palette.has(key):
		var m := material(color).duplicate() as ShaderMaterial
		m.set_shader_parameter("wood", true)
		palette[key] = m
	return palette[key]

## Pièce tournée comme sur un tour de potier : « profile » donne (rayon, hauteur), de bas en haut.
static func turned(parent: Node3D, profile: Array, p: Vector3, color: Color, sides := 32) -> MeshInstance3D:
	var key := "turned%s%d" % [profile, sides]
	if not forms.has(key):
		var made := SurfaceTool.new()
		made.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in profile.size() - 1:
			# Arrondi tout autour, arête franche d'une moulure à l'autre.
			made.set_smooth_group(i + 1)
			for k in sides:
				var a := Vector3(cos(TAU * k / sides), 0, sin(TAU * k / sides))
				var b := Vector3(cos(TAU * (k + 1) / sides), 0, sin(TAU * (k + 1) / sides))
				var low: Vector2 = profile[i]
				var high: Vector2 = profile[i + 1]
				var quad := [a * low.x + Vector3.UP * low.y, b * low.x + Vector3.UP * low.y, b * high.x + Vector3.UP * high.y, a * high.x + Vector3.UP * high.y]
				for corner: int in [0, 1, 2, 0, 2, 3]:
					made.add_vertex(quad[corner])
		made.generate_normals()
		forms[key] = made.commit()
	var node := MeshInstance3D.new()
	node.mesh = forms[key]
	node.position = p
	node.material_override = material(color)
	parent.add_child(node)
	return node

static func part(parent: Node3D, kind: String, p: Vector3, size: Vector3, color: Color, neon := false) -> MeshInstance3D:
	if not forms.has(kind):
		var mesh: PrimitiveMesh
		match kind:
			"ball":
				var s := SphereMesh.new()
				s.radial_segments = 16
				s.rings = 9
				mesh = s
			"drum":
				var c := CylinderMesh.new()
				c.height = 1
				c.radial_segments = 20
				c.rings = 1
				mesh = c
			_: mesh = BoxMesh.new()
		forms[kind] = mesh
	var node := MeshInstance3D.new()
	node.mesh = forms[kind]
	node.scale = size
	node.position = p
	node.material_override = material(color,neon)
	if neon:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

## Racine ou corde : un tube souple qui passe par tous les points, de plus en plus fin.
static func root(parent: Node3D, points: PackedVector3Array, from: float, to: float, color: Color) -> void:
	var trail := PackedVector3Array()
	for i in points.size() - 1:
		for k in 4:
			trail.append(points[i].cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, points.size() - 1)], k / 4.0))
	trail.append(points[-1])
	for i in trail.size() - 1:
		var way := trail[i + 1] - trail[i]
		var thick := lerpf(from, to, float(i) / trail.size())
		var bit := part(parent, "drum", (trail[i] + trail[i + 1]) / 2.0, Vector3.ONE, color)
		bit.basis = Basis(Quaternion(Vector3.UP, way.normalized())).scaled_local(Vector3(thick, way.length() * 1.12, thick))
		part(parent, "ball", trail[i], Vector3.ONE * thick, color)

static func label(parent: Node3D, copy: String, p: Vector3, height: float, color: Color) -> Label3D:
	var l := Label3D.new()
	l.font = preload("res://assets/font/FishoFont.ttf")
	l.font_size = 64
	l.pixel_size = height / 64.
	l.text = copy
	l.position = p
	l.modulate = color
	l.outline_size = 12
	l.outline_modulate = Color("492b43")
	parent.add_child(l)
	CurveFollow.attach(l)
	return l

## Plusieurs pièces en un seul maillage, chacune garde sa teinte : [forme, pose, couleur].
static func fused(pieces: Array, paint: Material, shadow: int) -> MeshInstance3D:
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	var order := PackedInt32Array()
	for one: Array in pieces:
		var raw: Array = (one[0] as Mesh).surface_get_arrays(0)
		var pose: Transform3D = one[1]
		var from := points.size()
		points.append_array(pose * (raw[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		# Le maillage les remet à la longueur 1.
		normals.append_array(Transform3D(pose.basis.inverse().transposed(), Vector3.ZERO) * (raw[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		var count := points.size() - from
		var tint := PackedColorArray()
		tint.resize(count)
		tint.fill(one[2])
		tints.append_array(tint)
		var index: Variant = raw[Mesh.ARRAY_INDEX]
		for i: int in index if index else range(count):
			order.append(from + i)
	all[Mesh.ARRAY_VERTEX] = points
	all[Mesh.ARRAY_NORMAL] = normals
	all[Mesh.ARRAY_COLOR] = tints
	all[Mesh.ARRAY_INDEX] = order
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	var view := MeshInstance3D.new()
	view.mesh = made
	view.material_override = paint
	view.cast_shadow = shadow
	view.extra_cull_margin = 4.0
	return view

## Regroupe les pièces immobiles d'un décor : une seule passe d'affichage par matière, quelles que soient les couleurs.
## Ce qui bouge reste à part : tout ce qui est sous un nœud de « keep ».
static func batch(root: Node3D, keep: Array[String] = ["Battant"]) -> void:
	var lots := {}
	var walk := func(node: Node, pose: Transform3D, again: Callable) -> void:
		for one in node.get_children():
			if not one is Node3D or one.name in keep:
				continue
			var at: Transform3D = pose * one.transform
			if one is MeshInstance3D and one.material_override and one.get_child_count() == 0:
				var white := _dyed(one.material_override) if one.material_override is ShaderMaterial else null
				var key := [null if white else one.mesh, white if white else one.material_override, one.cast_shadow]
				if not lots.has(key):
					lots[key] = []
				lots[key].append([one.mesh, at, one.material_override.get_shader_parameter("albedo_col")] if white else at)
				one.queue_free()
			elif one.get_script() == null:
				again.call(one, at, again)
	walk.call(root, Transform3D.IDENTITY, walk)
	for key: Array in lots:
		if key[0] == null:
			root.add_child(fused(lots[key], key[1], key[2]))
			continue
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = key[0]
		many.instance_count = lots[key].size()
		for i in many.instance_count:
			many.set_instance_transform(i, lots[key][i])
		var view := MultiMeshInstance3D.new()
		view.multimesh = many
		view.material_override = key[1]
		view.cast_shadow = key[2]
		view.extra_cull_margin = 4.0
		root.add_child(view)

## Rocher taillé en facettes, d'un mètre de rayon environ ; chance choisit sa forme.
static func rock(chance: int) -> Mesh:
	var key := "rock%d" % chance
	if not forms.has(key):
		var ball := SphereMesh.new()
		ball.radial_segments = 8
		ball.rings = 4
		var made := SurfaceTool.new()
		made.begin(Mesh.PRIMITIVE_TRIANGLES)
		made.set_smooth_group(-1)
		for corner in ball.get_faces():
			var v := corner * 2.0
			# Le même coin est poussé pareil dans toutes ses faces.
			var pull := sin(roundf(v.x * 9.0) * 12.99 + roundf(v.y * 9.0) * 78.23 + roundf(v.z * 9.0) * 37.72 + chance) * 43758.55
			made.add_vertex(v * (0.8 + 0.34 * (pull - floorf(pull))))
		made.generate_normals()
		forms[key] = made.commit()
	return forms[key]

static func solid(parent: Node3D, p: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = p
	parent.add_child(body)
	return body

## Corps des décors : couche 5, comme les troncs. Le lapin s'y cogne, le bras de la caméra l'ignore.
static func obstacle(parent: Node3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1 << 4
	parent.add_child(body)
	return body

## Colonne pleine posée sur p (poteau, tour, flammes).
static func pillar(parent: Node3D, p: Vector3, radius: float, tall: float) -> void:
	var tube := CylinderShape3D.new()
	tube.radius = radius
	tube.height = tall
	_fit(obstacle(parent), tube, p + Vector3.UP * tall * 0.5)

## Donne à parent la forme pleine du modèle, qui doit être dessous et déjà en place.
## Le corps n'est pas mis sous le modèle : certains sont animés ou changent d'échelle.
static func hull(parent: Node3D, model: Node3D) -> void:
	var body := obstacle(parent)
	var meshes: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.append(model)
	for view: MeshInstance3D in meshes:
		var pose := parent.global_transform.affine_inverse() * view.global_transform
		_fit(body, _moulded(view.mesh.create_convex_shape(), pose))

## Même chose pour un lot d'instances (rochers) : un seul corps, une forme par instance.
static func hull_batch(parent: Node3D, mesh: Mesh, poses: Array) -> void:
	var body := obstacle(parent)
	var mould := mesh.create_convex_shape()
	for pose: Transform3D in poses:
		_fit(body, _moulded(mould, Transform3D(pose.basis, Vector3.ZERO)), pose.origin)

## L'échelle est appliquée aux points : un corps physique déformé se comporte mal.
static func _moulded(source: ConvexPolygonShape3D, pose: Transform3D) -> ConvexPolygonShape3D:
	var made := ConvexPolygonShape3D.new()
	made.points = pose * source.points
	return made

static func _fit(body: StaticBody3D, form: Shape3D, at := Vector3.ZERO) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = form
	shape.position = at
	body.add_child(shape)

## « Transition.breathe », qu'il pose lui-même : les outils et les tests lisent ce fichier avant que « Transition » existe.
static var breathe := func(): pass

## Un sol exact, triangle par triangle. En parts : d'un bloc, celui du village arrêtait tout pendant une seconde.
static func solid_ground(body: StaticBody3D, faces: PackedVector3Array) -> void:
	for from in range(0, faces.size(), 30000):
		var part := ConcavePolygonShape3D.new()
		part.backface_collision = true
		part.set_faces(faces.slice(from, from + 30000))
		_fit(body, part)
		breathe.call()

static func lamp(parent: Node3D, p: Vector3, color: Color, radius: float, energy: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = color
	l.light_energy = energy
	l.omni_range = radius
	parent.add_child(l)
	return l
