class_name Fireflies
extends Node3D
## Lucioles de nuit, au bord de l'eau et autour des sapins. Le vol, le halo et le
## clignotement sont dans shaders/firefly.gdshader : ici on choisit les places et l'heure.

## Repères ramenés à la rive la plus proche, puis au sapin le plus proche.
const BY_WATER := [Vector3(-40, 0, -4), Vector3(-10, 0, 14), Vector3(8, 0, 70), Vector3(40, 0, 20), Vector3(-90, 0, 30), Vector3(-130, 0, -10), Vector3(75, 0, -20)]
const BY_TREES := [Vector3(-60, 0, 60), Vector3(30, 0, -40), Vector3(-20, 0, 40)]
const PER_SWARM := 9
const SPREAD := 5.0
const SIGHT := 80.0

var world: Node3D
var _mat := ShaderMaterial.new()


func plant(w: Node3D) -> void:
	world = w
	name = "Fireflies"
	w.add_child(self)
	_mat.shader = preload("res://shaders/firefly.gdshader")
	for p in BY_WATER:
		_swarm(_nearest_shore(p))
	for p in BY_TREES:
		_swarm(_nearest_tree(p))
	_process(0.0)


func _swarm(at: Vector3) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	batch.mesh = quad
	batch.instance_count = PER_SWARM
	for i in PER_SWARM:
		# Réparties sur tout le disque, sans paquet au milieu.
		var angle := i * 2.4 + randf_range(-0.4, 0.4)
		var home := Vector3.RIGHT.rotated(Vector3.UP, angle) * SPREAD * sqrt((i + 0.5) / PER_SWARM)
		var floor_y := _surface(at.x + home.x, at.z + home.z)
		home.y = floor_y - at.y + randf_range(0.9, 2.1)
		batch.set_instance_transform(i, Transform3D(Basis.IDENTITY, home))
		batch.set_instance_custom_data(i, Color(randf(), randf_range(0.25, 0.5), randf_range(0.9, 1.8), randf_range(0.75, 1.1)))
	var swarm := MultiMeshInstance3D.new()
	swarm.multimesh = batch
	swarm.material_override = _mat
	swarm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	swarm.extra_cull_margin = 6.0
	add_child(swarm)
	swarm.global_position = at


## Hauteur du sol, ou de l'eau quand elle le recouvre.
func _surface(x: float, z: float) -> float:
	var h: Variant = world.ground_height(x, z)
	return world.WATER_LEVEL if h == null else maxf(h, world.WATER_LEVEL)


## Bord de l'eau le plus proche : un point au sec avec de l'eau à trois mètres.
func _nearest_shore(p: Vector3) -> Vector3:
	for r in range(0, 60, 2):
		var steps := maxi(1, r * 2)
		for i in steps:
			var q := p + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / steps) * r
			var h := _surface(q.x, q.z)
			if h <= world.WATER_LEVEL + 0.05 or h > world.WATER_LEVEL + 1.5:
				continue
			for side in 8:
				var wet := q + Vector3.RIGHT.rotated(Vector3.UP, TAU * side / 8.0) * 3.0
				if _surface(wet.x, wet.z) <= world.WATER_LEVEL:
					return Vector3(q.x, h, q.z)
	return world._nearest_land(p)


func _nearest_tree(p: Vector3) -> Vector3:
	var best := p
	var reach := INF
	for t: Node3D in world.get_node("Trees").get_children() + world.get_node("Groves").get_children():
		var gap := Vector2(t.global_position.x - p.x, t.global_position.z - p.z).length()
		if gap < reach:
			reach = gap
			best = t.global_position
	return best


func _night() -> float:
	var h := Game.time_of_day
	if h >= 20.0 or h < 4.5:
		return 1.0
	if h >= 19.0:
		return h - 19.0
	if h < 5.5:
		return 5.5 - h
	return 0.0


func _process(_delta: float) -> void:
	var night := _night()
	_mat.set_shader_parameter("night", night)
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else Vector3.ZERO
	for swarm: Node3D in get_children():
		swarm.visible = night > 0.0 and swarm.global_position.distance_to(eye) < SIGHT
