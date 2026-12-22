class_name FishingSpot
extends Interactable
## Le banc est purement visuel. La zone d'interaction reste centrée sur l'eau.
var zone := 0
var lake := 0
var bank := Vector3.ZERO
var swimmers: Array[MeshInstance3D] = []
var clock := 0.0
var signpost: Node3D
var _tangent: Vector3
var _normal: Vector3
var _school_center := Vector3.ZERO

func _ready() -> void:
	prompt = "[E]   Pêcher   /   " + FishDB.LAKES[lake][0]
	radius = 7.0
	super._ready()

func populate(world: Node3D) -> void:
	_normal = (bank-global_position) * Vector3(1,0,1)
	_normal = _normal.normalized()
	_tangent = _normal.cross(Vector3.UP)
	clock = absf(global_position.x*0.17 + global_position.z*0.24)
	for i in 3:
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * (2.12 - 0.32*i)
		var shadow := MeshInstance3D.new()
		shadow.mesh = plane
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/shoal.gdshader")
		var family := FishDB.Category.REQUIN if zone == FishDB.Category.REQUIN and i == 0 else FishDB.Category.COMMUN
		paint.set_shader_parameter("shape", load(FishDB.CATEGORY_SHADOWS[family]))
		paint.set_shader_parameter("phase", clock+i*1.9)
		paint.set_shader_parameter("shore_map", Trails.SHORE)
		paint.set_shader_parameter("shore_span", Trails.SPAN)
		paint.set_shader_parameter("mosaic", Trails.WATER_MOSAIC)
		paint.set_shader_parameter("water_level", world.WATER_LEVEL)
		shadow.material_override = paint
		shadow.visibility_range_end = 72.0
		add_child(shadow)
		swimmers.append(shadow)
	_sign(world)
	# Décaler le banc du côté opposé au panneau pour qu'il reste visible
	# derrière les oreilles du lapin, même en arrivant de face.
	var away := -_tangent if (signpost.global_position-bank).dot(_tangent) > 0 else _tangent
	for dist in [2.4,1.8,1.2,0.6]:
		var offset: Vector3 = away*dist - _normal*0.85
		var enough_water := true
		for probe in [_tangent*1.6,-_tangent*1.6,_normal,-_normal,Vector3.ZERO]:
			var p: Vector3 = global_position + offset + probe
			var h: Variant = world.ground_height(p.x,p.z)
			if h != null and h > world.WATER_LEVEL - 0.07:
				enough_water = false
				break
		if enough_water:
			_school_center = offset
			break
	_swim()

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam or cam.global_position.distance_squared_to(global_position) > 76.0*76.0:
		return
	clock += delta
	_swim()

func _swim() -> void:
	for i in swimmers.size():
		var a := clock*(0.78+0.07*i)+i*TAU/3.0
		var u := 1.33-0.18*i
		var v := 0.69+0.12*i
		var along := -_tangent*u*sin(a) + _normal*v*cos(a)
		var fish := swimmers[i]
		fish.position = _school_center+_tangent*u*cos(a)+_normal*v*sin(a)+Vector3.UP*(i*0.009)
		fish.rotation.y = atan2(-along.z,along.x)

func _sign(world: Node3D) -> void:
	signpost = Node3D.new()
	signpost.name = "Panneau"
	add_child(signpost)
	# Préférer un côté sec, avec assez de recul pour lire la pancarte.
	var anchor := bank - Vector3.UP*0.35
	for offset in [2.4,-2.4,1.95,-1.95,1.6,-1.6,1.3,-1.3]:
		var test: Vector3 = bank + _tangent * offset + _normal * (1.55 if absf(offset) < 1.9 else 0.)
		var h: Variant = world.ground_height(test.x,test.z)
		if h != null and h > world.WATER_LEVEL + 0.17 and absf(h-anchor.y)<0.45:
			anchor = Vector3(test.x,h,test.z)
			break
	if anchor.distance_to(bank)<1.8:
		for i in 16:
			var point := bank+Vector3.RIGHT.rotated(Vector3.UP,TAU*i/16.)*2.15
			var height: Variant = world.ground_height(point.x,point.z)
			if height != null and height > world.WATER_LEVEL+.12 and absf(height-anchor.y)<.8:
				anchor = Vector3(point.x,height,point.z)
				break
	signpost.global_position = anchor
	signpost.rotation.y = atan2(_normal.x, _normal.z)
	signpost.rotation.z = sin(clock)*0.043
	_wood(Vector3(.19,1.26,.14),Vector3(0,.46,0),"bus_sign_bark.png")
	_wood(Vector3(2.46,.63,.14),Vector3(0,1.30,0),"Shop_wooden planks.png")
	for side in [-1,1]:
		var label := Label3D.new()
		label.text = FishDB.LAKES[lake][0]
		label.font = preload("res://assets/font/FishoFont.ttf")
		label.font_size = 48
		label.pixel_size = minf(0.007, 2.03/label.font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,48).x)
		label.outline_size = 12
		label.outline_modulate = Color("381e22")
		label.modulate = Ink.PAPER
		label.position = Vector3(0,1.30,side*.078)
		label.rotation.y = PI if side < 0 else 0.
		label.double_sided = false
		label.visibility_range_end = 33.0
		signpost.add_child(label)
	for x in [-1.12,1.12]:
		var bolt := MeshInstance3D.new()
		var nail := BoxMesh.new()
		nail.size = Vector3(.076,.076,.165)
		nail.material = Props.material(Ink.NAVY)
		bolt.mesh = nail
		bolt.position = Vector3(x,1.31,0)
		bolt.visibility_range_end = 31.0
		signpost.add_child(bolt)

func _wood(extent: Vector3, at: Vector3, texture: String) -> void:
	var part := MeshInstance3D.new()
	var timber := BoxMesh.new()
	timber.size = extent
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ink.gdshader")
	mat.set_shader_parameter("paint",load("res://assets/models/"+texture))
	mat.next_pass = ShaderMaterial.new()
	mat.next_pass.shader = preload("res://shaders/line.gdshader")
	mat.next_pass.set_shader_parameter("width",1.3)
	timber.material = mat
	part.mesh = timber
	part.position = at
	part.visibility_range_end = 65.0
	signpost.add_child(part)
