class_name Fireflies
extends Node3D
## Lucioles de nuit, au bord de l'eau et autour des sapins. Le vol, le halo et le
## clignotement sont dans les shaders firefly* : ici on choisit les places et l'heure, et on
## éclaire le lapin avec quelques lampes qui suivent les lucioles les plus proches de lui.

## Repères ramenés à la rive la plus proche, puis au sapin le plus proche.
const BY_WATER := [Vector3(-40, 0, -4), Vector3(-10, 0, 14), Vector3(8, 0, 70), Vector3(40, 0, 20), Vector3(-90, 0, 30), Vector3(-130, 0, -10), Vector3(75, 0, -20)]
const BY_TREES := [Vector3(-60, 0, 60), Vector3(30, 0, -40), Vector3(-20, 0, 40)]
const PER_SWARM := 9
const SPREAD := 5.0
const SIGHT := 80.0
const LAMPS := 3
const LAMP_COLOR := Color("7fe03a")
const LAMP_ENERGY := 0.9
## Distance au lapin à laquelle une lampe s'éteint : elle change de luciole sans que ça se voie.
const LAMP_REACH := 5.0

var world: Node3D
var _halo := ShaderMaterial.new()
var _ground := ShaderMaterial.new()
var _swarms: Array[Node3D] = []
var _lamps: Array[OmniLight3D] = []
## Point d'attache (dans le monde) et données de vol de chaque luciole.
var _homes: PackedVector3Array = []
var _flights: Array[Color] = []
var _clock := 0.0


func plant(w: Node3D) -> void:
	world = w
	name = "Fireflies"
	w.add_child(self)
	_halo.shader = preload("res://shaders/firefly.gdshader")
	_ground.shader = preload("res://shaders/firefly_ground.gdshader")
	for p in BY_WATER:
		_swarm(_nearest_shore(p))
	for p in BY_TREES:
		_swarm(_nearest_tree(p))
	for i in LAMPS:
		_lamps.append(Props.lamp(self, Vector3.ZERO, LAMP_COLOR, 3.5, 0.0))


func _swarm(at: Vector3) -> void:
	var swarm := Node3D.new()
	add_child(swarm)
	swarm.global_position = at
	_swarms.append(swarm)
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var disc := PlaneMesh.new()
	disc.size = Vector2(2, 2)
	disc.subdivide_width = 2
	disc.subdivide_depth = 2
	var halos := _batch(swarm, quad, _halo, 1.0)
	var pools := _batch(swarm, disc, _ground, 0.0)
	for i in PER_SWARM:
		# Réparties sur tout le disque, sans paquet au milieu.
		var angle := i * 2.4 + randf_range(-0.4, 0.4)
		var home := Vector3.RIGHT.rotated(Vector3.UP, angle) * SPREAD * sqrt((i + 0.5) / PER_SWARM)
		var x := at.x + home.x
		var z := at.z + home.z
		home.y = _surface(x, z) - at.y
		# Pente du sol autour du point d'attache, pour y coucher la lueur.
		var slope_x := (_surface(x + 1.2, z) - _surface(x - 1.2, z)) / 2.4
		var slope_z := (_surface(x, z + 1.2) - _surface(x, z - 1.2)) / 2.4
		var tilt := Basis(Vector3(1, slope_x, 0), Vector3.UP, Vector3(0, slope_z, 1))
		pools.set_instance_transform(i, Transform3D(tilt, home + Vector3.UP * 0.07))
		home.y += randf_range(0.9, 2.1)
		halos.set_instance_transform(i, Transform3D(Basis.IDENTITY, home))
		# Pas de 1/256 : ces valeurs passent en demi-précision sans être arrondies, et les
		# lampes restent donc calées sur les halos.
		var data := Color(_step(0.0, 0.99), _step(0.25, 0.5), _step(0.9, 1.8), _step(0.75, 1.1))
		halos.set_instance_custom_data(i, data)
		pools.set_instance_custom_data(i, data)
		_homes.append(at + home)
		_flights.append(data)


func _batch(swarm: Node3D, mesh: Mesh, mat: Material, order: float) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = mesh
	batch.instance_count = PER_SWARM
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = batch
	shown.material_override = mat
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shown.extra_cull_margin = 6.0
	shown.sorting_offset = order
	swarm.add_child(shown)
	return batch


func _step(low: float, high: float) -> float:
	return snappedf(randf_range(low, high), 1.0 / 256.0)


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


## Mêmes formules que shaders/firefly_flight.gdshaderinc.
func _flight(data: Color) -> Vector3:
	var phase := data.r * TAU
	var t := _clock * data.g + phase * 7.0
	return Vector3(
		0.9 * sin(t) + 0.35 * sin(t * 2.3 + phase),
		0.28 * sin(t * 1.7 + phase * 3.0),
		0.9 * cos(t * 0.8 + phase) + 0.35 * sin(t * 1.9))


func _brightness(data: Color) -> float:
	var beat := 0.5 + 0.5 * sin(_clock * data.b + data.r * TAU * 5.0)
	return lerpf(0.12, 1.0, smoothstep(0.0, 1.0, beat))


func _process(delta: float) -> void:
	_clock += delta
	var night := _night()
	for mat: ShaderMaterial in [_halo, _ground]:
		mat.set_shader_parameter("night", night)
		mat.set_shader_parameter("clock", _clock)
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else Vector3.ZERO
	for swarm in _swarms:
		swarm.visible = night > 0.0 and swarm.global_position.distance_to(eye) < SIGHT
	_light_player(night)


## Les lampes vont aux lucioles les plus proches du lapin et clignotent avec elles.
func _light_player(night: float) -> void:
	var near: Array = []
	if night > 0.0 and world.player:
		var chest: Vector3 = world.player.global_position + Vector3.UP * 0.8
		for i in _homes.size():
			if _homes[i].distance_to(chest) > LAMP_REACH + 1.5:
				continue
			var at := _homes[i] + _flight(_flights[i])
			var gap := at.distance_to(chest)
			if gap < LAMP_REACH:
				near.append([gap, at, _brightness(_flights[i])])
		near.sort_custom(func(a, b): return a[0] < b[0])
	for i in _lamps.size():
		var lamp := _lamps[i]
		lamp.visible = i < near.size()
		if lamp.visible:
			lamp.global_position = near[i][1]
			# Plus faible aussi de tout près, pour teinter le lapin sans le surexposer.
			var gap: float = near[i][0]
			var reach := clampf(gap / 1.8, 0.3, 1.0) * (1.0 - smoothstep(2.5, LAMP_REACH, gap))
			lamp.light_energy = LAMP_ENERGY * night * near[i][2] * reach
