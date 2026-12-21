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

static func lamp(parent: Node3D, p: Vector3, color: Color, radius: float, energy: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = color
	l.light_energy = energy
	l.omni_range = radius
	parent.add_child(l)
	return l
