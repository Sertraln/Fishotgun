class_name FishModel
extends RefCounted
## Un poisson en volume, gonflé à partir de son dessin : l'épaisseur vient de la distance au bord.
## Sert quand le lapin porte sa prise. Le lapin mesure 1,60 m avec les oreilles, soit 3,2 unités.

const UNITS_PER_CM := 0.02
const STEP := 2          # pixels du dessin par maille

static var _meshes := {}


## La prise à sa vraie taille, centrée, avec sa mutation.
static func build(fish: Dictionary) -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = _mesh(fish.id)
	var tex: Texture2D = load(FishDB.image_path(FishDB.index_of(fish.id)))
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/toon_object.gdshader")
	paint.set_shader_parameter("albedo_tex", tex)
	paint.set_shader_parameter("use_tex", true)
	paint.set_shader_parameter("ds_keep", true)
	paint.set_shader_parameter("alpha_cut", 0.5)
	paint.set_shader_parameter("skin", fish.mut)
	paint.set_shader_parameter("skin_grain", 110.0)
	paint.next_pass = Toon.line(3.0)
	body.material_override = paint
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.extra_cull_margin = 4.0
	var long := float(fish.cm) * UNITS_PER_CM
	body.scale = Vector3.ONE * long
	root.add_child(body)
	if fish.mut > 0:
		root.add_child(_glints(fish.mut, body.mesh.get_aabb().size * long))
	return root


## Encombrement du poisson (longueur, hauteur, épaisseur), en unités du monde.
static func bulk(fish: Dictionary) -> Vector3:
	return _mesh(fish.id).get_aabb().size * float(fish.cm) * UNITS_PER_CM


## Maillage de longueur 1 : deux faces bombées qui se rejoignent au bord du dessin.
static func _mesh(id: String) -> ArrayMesh:
	if _meshes.has(id):
		return _meshes[id]
	var art: Image = (load(FishDB.image_path(FishDB.index_of(id))) as Texture2D).get_image()
	if art.is_compressed():
		art.decompress()
	var used := art.get_used_rect()
	var w := used.size.x / STEP + 3
	var h := used.size.y / STEP + 3
	var full := PackedByteArray()
	full.resize(w * h)
	for y in h:
		for x in w:
			for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var p := used.position + Vector2i(x - 1, y - 1) * STEP + d
				if used.has_point(p) and art.get_pixelv(p).a > 0.5:
					full[y * w + x] = 1
	# Distance au bord de chaque nœud, en mailles : un aller, un retour.
	var gap := PackedFloat32Array()
	var row := w + 1
	gap.resize(row * (h + 1))
	for y in h + 1:
		for x in w + 1:
			var inside := x > 0 and y > 0 and x < w and y < h and full[y * w + x] and full[y * w + x - 1] and full[(y - 1) * w + x] and full[(y - 1) * w + x - 1]
			gap[y * row + x] = 99.0 if inside else 0.0
	for back in [false, true]:
		var s := -1 if back else 1
		for n in gap.size():
			var i := gap.size() - 1 - n if back else n
			var x := i % row
			var y := i / row
			for d: Vector2i in [Vector2i(-s, 0), Vector2i(0, -s), Vector2i(-s, -s), Vector2i(s, -s)]:
				if x + d.x in range(row) and y + d.y in range(h + 1):
					gap[i] = minf(gap[i], gap[(y + d.y) * row + x + d.x] + (1.0 if d.x == 0 or d.y == 0 else 1.41))
	var size := float(maxi(used.size.x, used.size.y))
	var deep := 9.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var node := func(x: int, y: int, side: float) -> void:
		var i := y * row + x
		var t := minf(gap[i] / deep, 1.0)
		var bulge := sqrt(1.0 - (1.0 - t) * (1.0 - t)) * 0.085
		var px := Vector2(used.position) + Vector2(x - 1, y - 1) * STEP
		var at := (px - Vector2(used.get_center())) / size
		# Pente de la bosse : elle donne la normale, tournée vers l'extérieur au bord.
		var gx: float = gap[y * row + mini(x + 1, w)] - gap[y * row + maxi(x - 1, 0)]
		var gy: float = gap[mini(y + 1, h) * row + x] - gap[maxi(y - 1, 0) * row + x]
		var lean := (1.0 - t) * 1.6
		st.set_normal(Vector3(-gx * lean, gy * lean, side).normalized())
		st.set_uv(px / Vector2(art.get_size()))
		st.add_vertex(Vector3(at.x, -at.y, bulge * side))
	for y in h:
		for x in w:
			if full[y * w + x] == 0:
				continue
			for side: float in [1.0, -1.0]:
				for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					node.call(x + (c.x if side > 0.0 else 1 - c.x), y + c.y, side)
	st.index()
	_meshes[id] = st.commit()
	return _meshes[id]


## Éclats qui s'allument et s'éteignent autour d'une prise mutante.
static func _glints(mut: int, size: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 5 + 3 * mut
	p.lifetime = 0.9
	p.preprocess = 0.9
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = size * 0.55 + Vector3(0.1, 0.1, 0.15)
	p.gravity = Vector3(0, 0.25, 0)
	var swell := Curve.new()
	swell.add_point(Vector2(0, 0))
	swell.add_point(Vector2(0.4, 1))
	swell.add_point(Vector2(1, 0))
	p.scale_amount_curve = swell
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.5
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/glint.gdshader")
	paint.set_shader_parameter("tint", FishDB.MUTATIONS[mut].color)
	paint.set_shader_parameter("thin", 1.0 if mut == 1 else 0.0)
	quad.material = paint
	p.mesh = quad
	return p
