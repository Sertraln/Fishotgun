class_name ThinIce
extends MeshInstance3D
## La fine glace d'un lac de la Banquise : elle prend dès qu'on s'installe pour pêcher, il faut y tirer un trou pour lancer,
## et le poisson la crève à chaque bond. Une seule par lac, pour tous ceux qui y pêchent.

const WIDE := 96.0
const MOST := 16

## x, z, rayon, à qui.
var _holes: Array[Array] = []
var _guests: Array = []
var _paint := ShaderMaterial.new()


static func over(world: Node3D, lake: int, level: float, who: Node3D) -> ThinIce:
	var called := "Glace%d" % lake
	var made: ThinIce = world.get_node_or_null(called)
	if not made:
		made = ThinIce.new()
		made.name = called
		world.add_child(made)
		# Sur tout le lac : à plusieurs, on ne pêche pas au même bout.
		var heart: Vector2 = FishDB.LAKES[lake][2]
		made._spread(Vector3(heart.x, 0, heart.y), level)
	made._guests.append(who)
	return made


func _spread(from: Vector3, level: float) -> void:
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE * WIDE
	# Le monde s'enroule : il faut de quoi le suivre.
	sheet.subdivide_width = 48
	sheet.subdivide_depth = 48
	mesh = sheet
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 8.0
	# Au-dessus de la houle, sous la neige des berges.
	global_position = Vector3(from.x, level + 0.10, from.z)
	_paint.shader = preload("res://shaders/glace_fine.gdshader")
	_paint.set_shader_parameter("heart", global_position)
	_paint.set_shader_parameter("reach", 0.0)
	_paint.render_priority = 2
	material_override = _paint
	_tell()
	Music.foley("souffle", -6.0, 1.8)
	create_tween().tween_property(_paint, "shader_parameter/reach", WIDE * 0.5, 1.3).from(0.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


## Un trou de plus, et la glace qui saute.
func pierce(at: Vector3, wide: float, who: Node3D) -> void:
	_holes.append([at.x, at.z, wide, who])
	if _holes.size() > MOST:
		# Le premier trou de chacun reste : c'est là qu'est son appât.
		var firsts := {}
		for i in _holes.size():
			if firsts.has(_holes[i][3]):
				_holes.remove_at(i)
				break
			firsts[_holes[i][3]] = true
	_tell()
	Music.sfx("stone")
	Torch.burst(self, to_local(at), 14, 4.5, 0.13, -11.0)


func _tell() -> void:
	var all := PackedVector3Array()
	for one in _holes:
		all.append(Vector3(one[0], one[1], one[2]))
	all.resize(MOST)
	_paint.set_shader_parameter("holes", all)


## Ses trous se referment : il faudra tirer de nouveau.
func heal(who: Node3D) -> void:
	_holes = _holes.filter(func(one): return one[3] != who)
	_tell()


## Il s'en va ; avec le dernier, la glace fond.
func part(who: Node3D) -> void:
	_guests.erase(who)
	heal(who)
	if _guests.is_empty():
		name = "Fond"
		var melt := create_tween()
		melt.tween_property(_paint, "shader_parameter/reach", 0.0, 0.9)
		melt.tween_callback(queue_free)
