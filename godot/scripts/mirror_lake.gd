class_name MirrorLake
extends Node3D
## Le Papier Alu, dans la Mine : un lac qui reflète tout ce qu'il y a au-dessus, comme un vrai miroir.
## Chaque caméra qui le voit a sa jumelle sous l'eau, qui regarde le même endroit par en dessous (shaders/mirror.gdshader).

## Jusqu'où le reflet se calcule, en mètres.
const REACH := 90.0
## Plus loin, tout plonge sous l'horizon du reflet : inutile de le dessiner.
const HORIZON := 130.0
## Les vues d'un écran partagé : quatre joueurs, et la vue commune.
const MOST := Split.ALL + 1
const NOWHERE := Vector3(0, -9999, 0)

var level := Pays.level(Pays.MIROIR)
var paint := ShaderMaterial.new()
var _ports: Array[SubViewport] = []
var _twins: Array[Camera3D] = []
## Des points de l'eau : si aucun n'est à l'image, le miroir se repose.
var _marks: Array[Vector3] = []


func _init(pool: MeshInstance3D) -> void:
	name = "Miroir"
	# Après toutes les caméras : le reflet n'a jamais une image de retard.
	process_priority = 1000
	paint.shader = load("res://shaders/mirror.gdshader")
	paint.set_shader_parameter("shore_map", Trails.SHORE)
	paint.set_shader_parameter("shore_span", Trails.SPAN)
	paint.set_shader_parameter("reach", REACH)
	pool.material_override = paint
	for blob: Vector4 in Pays.LAKES[Pays.MIROIR][1]:
		_marks.append(Vector3(blob.x, level, blob.y))
		for i in 8:
			var way := Vector2.from_angle(i * TAU / 8.0) * Vector2(blob.z, blob.w)
			_marks.append(Vector3(blob.x + way.x, level, blob.y + way.y))


func _process(_delta: float) -> void:
	var views: Array[Camera3D] = CurveFollow.eyes
	if views.is_empty():
		views = [get_viewport().get_camera_3d()]
	var eyes := PackedVector3Array()
	# Les jumelles, pour que tous les shaders les reconnaissent (shaders/curve.gdshaderinc).
	var twins := Projection(Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO)
	for i in MOST:
		var seen := i < views.size() and _sees(views[i])
		if seen:
			_reflect(i, views[i])
		elif i < _ports.size():
			_ports[i].render_target_update_mode = SubViewport.UPDATE_DISABLED
		eyes.append(views[i].get_camera_transform().origin if seen else NOWHERE)
		var twin := _twins[i].global_position if seen else NOWHERE
		for axis in 3:
			if i < 4:
				twins[i][axis] = twin[axis]
			else:
				twins[axis].w = twin[axis]
	paint.set_shader_parameter("eyes", eyes)
	RenderingServer.global_shader_parameter_set("mirror_eyes", twins)


func _sees(cam: Camera3D) -> bool:
	if cam == null or cam.get_camera_transform().origin.y < level + 0.05:
		return false
	return _marks.any(func(at): return cam.global_position.distance_to(at) < REACH and cam.is_position_in_frustum(at))


func _reflect(i: int, cam: Camera3D) -> void:
	while _ports.size() <= i:
		var port := SubViewport.new()
		add_child(port)
		var twin := Camera3D.new()
		port.add_child(twin)
		paint.set_shader_parameter("view_%d" % _ports.size(), port.get_texture())
		_ports.append(port)
		_twins.append(twin)
	var from := cam.get_camera_transform()
	var flip := Vector3(1, -1, 1)
	# Une image en miroir retournerait les faces : on la prend la tête en bas, et le shader la relit à l'endroit.
	_twins[i].global_transform = Transform3D(Basis(from.basis.x * flip, -from.basis.y * flip, from.basis.z * flip),
		Vector3(from.origin.x, 2.0 * level - from.origin.y, from.origin.z))
	_twins[i].cull_mask = cam.cull_mask
	_twins[i].keep_aspect = cam.keep_aspect
	if cam.projection == Camera3D.PROJECTION_FRUSTUM:
		_twins[i].set_frustum(cam.size, cam.frustum_offset * Vector2(1, -1), cam.near, minf(cam.far, HORIZON))
	else:
		_twins[i].set_perspective(cam.fov, cam.near, minf(cam.far, HORIZON))
	# Autant de pixels que la vue en calcule (DSScreen.thrift).
	_ports[i].size = Vector2(cam.get_viewport().size) * cam.get_viewport().scaling_3d_scale
	_ports[i].render_target_update_mode = SubViewport.UPDATE_ALWAYS
