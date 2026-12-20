class_name RoundTree
extends Node3D
## Un seul pommier partagé par tout le verger, fruits et ramure compris.
static var apple_tree: ArrayMesh
var builder: SurfaceTool

func shake() -> void:
	var tw := create_tween()
	for i in 6:
		tw.tween_property(self,"rotation:z",.079*(1 if i%2 else -1),.061)
	tw.tween_property(self,"rotation:z",0.,.08)

func _ready() -> void:
	if not apple_tree:
		_build()
	var crown := MeshInstance3D.new()
	crown.mesh = apple_tree
	crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crown.extra_cull_margin = 6.
	add_child(crown)

func _build() -> void:
	builder = SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := CylinderMesh.new()
	trunk.bottom_radius = .44
	trunk.top_radius = .25
	trunk.height = 2.
	trunk.radial_segments = 12
	trunk.rings = 1
	_piece(trunk,Vector3(0,.94,0),Vector3.ONE,Color("995a3f"))
	var ball := SphereMesh.new()
	ball.rings = 8
	ball.radial_segments = 14
	for i in 5:
		var root := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/5.)
		_piece(ball,root*.31,Vector3(.58,.42,.49),Color("995a3f"))
	_piece(ball,Vector3(0,2.95,0),Vector3(2.44,2.42,2.38),Color("87be54"))
	for i in 6:
		var ray := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/6.)
		var center := ray*.86+Vector3.UP*(2.18+.09*cos(i*7.))
		_piece(ball,center,Vector3(1.82,1.87,1.82),Color("51a05a") if i%2 else Color("69b650"))
		var p := center+ray*.88+Vector3.UP*.13
		_piece(ball,p,Vector3(.36,.35,.36),Color("ee5547"))
		_piece(ball,p+Vector3.UP*.22,Vector3(.21,.105,.17),Color("347c4d"))
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/garden.gdshader")
	material.set_shader_parameter("tree",true)
	builder.set_material(material)
	apple_tree = builder.commit()
	builder = null

func _piece(mesh: PrimitiveMesh, center: Vector3, size: Vector3, tint: Color) -> void:
	var data := mesh.get_mesh_arrays()
	for i in data[Mesh.ARRAY_INDEX]:
		builder.set_color(tint)
		builder.set_uv(data[Mesh.ARRAY_TEX_UV][i])
		builder.set_normal((data[Mesh.ARRAY_NORMAL][i]/size).normalized())
		builder.add_vertex(center + data[Mesh.ARRAY_VERTEX][i]*size)
