extends Node3D
## Le Fishobus : modèle sculpté dans son propre pixel art (tools/bake_fishobus.gd).
## Il arrive en roulant, bondit, puis suit une route de bulles qui se pose devant lui en arc-en-ciel.
## Ses roues, son inclinaison et ses bulles viennent de son vrai déplacement, quel que soit le script
## qui le conduit (voyage, découverte d'un arrêt, scène de fin).

const HULL := preload("res://assets/models/fishobus_hull.res")
const TAIL := preload("res://assets/models/fishobus_tail.res")
const WHEEL := preload("res://assets/models/fishobus_wheel.res")
## Hauteur du centre du bus au-dessus du bas des roues.
const RIDE := 1.18
const WHEEL_RADIUS := 0.19
const DOOR := Vector3(0.82, -0.75, 0.95)
const BUBBLES := 56
const RAINBOW := [Color("ff8d8d"), Color("ffb870"), Color("ffe680"), Color("a4eb95"), Color("8ae6e6"), Color("8fb4ff"), Color("cf9cff")]
## Écart entre deux rangées de bulles, et marge laissée sous les roues.
const ROAD_STEP := 0.62
const ROAD_DROP := 1.45
## Mètres roulés avant l'arrêt, et après : il entre et sort de l'écran pour de bon.
const RUN_UP := 36.0
const AWAY := 60.0

var hull: Node3D
var fin: Node3D
var bubbles: MultiMeshInstance3D
var cam: Camera3D
var world: Node3D
var passenger: CharacterBody3D
## 1 = tassé sur ses roues, négatif = étiré par le saut.
var squash := 0.0
var clock := 0.0
var _wheels: Array[MeshInstance3D] = []
var _beads: Array[Dictionary] = []
var _was := Vector3.INF
var _speed := 0.0
var _lean := 0.0
var _owed := 0.0
var _look := Vector3.ZERO
var _chasing := false
var _road: MultiMeshInstance3D
var _path := PackedVector3Array()
var _run := PackedFloat32Array()
var _slope := 0.0
var _glide: Tween
var _hurdles: Array[float] = []
## La place du bus à l'arrêt : son axe x est la route. Et où il en est, en mètres.
var _bay := Transform3D.IDENTITY
var _along := 0.0
var _actor: Attention
## Le lapin a demandé le Terminus : la suite est la scène de fin.
var to_terminus := false
## Le trajet d'un seul joueur, dans sa vue, pendant que les autres jouent (world.gd, _ride_beside).
var beside := false
var from: BusStop
var goal: BusStop


func _ready() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/toon_object.gdshader")
	paint.set_shader_parameter("use_vertex_color", true)
	paint.set_shader_parameter("shade", 0.35)
	var line := Toon.line(6.0)
	line.set_shader_parameter("sink", 0.45)
	hull = Node3D.new()
	add_child(hull)
	_part(hull, HULL, Vector3.ZERO, paint, line)
	fin = Node3D.new()
	hull.add_child(fin)
	fin.position = Vector3(-2.145, -0.63, 0)
	_part(fin, TAIL, Vector3.ZERO, paint, line)
	for x: float in [-1.40, 0.03, 1.57]:
		for side: int in [-1, 1]:
			_wheels.append(_part(hull, WHEEL, Vector3(x, WHEEL_RADIUS - RIDE, 0.70 * side), paint, line))
	bubbles = _bubble_batch(BUBBLES, 0)
	bubbles.top_level = true
	for i in BUBBLES:
		_beads.append({"age": INF})
		bubbles.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


func _part(parent: Node3D, mesh: Mesh, at: Vector3, paint: Material, line: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.set_surface_override_material(0, paint)
	node.set_surface_override_material(1, line)
	node.extra_cull_margin = 6.0
	parent.add_child(node)
	return node


func _bubble_batch(count: int, mode: int) -> MultiMeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = quad
	many.instance_count = count
	var view := MultiMeshInstance3D.new()
	view.multimesh = many
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.custom_aabb = AABB(Vector3.ONE * -400, Vector3.ONE * 800)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/bubble.gdshader")
	paint.set_shader_parameter("mode", mode)
	view.material_override = paint
	add_child(view)
	return view


# --- Mouvement -------------------------------------------------------------------

func _process(delta: float) -> void:
	clock += delta
	if _was == Vector3.INF or global_position.distance_to(_was) > 20.0:
		_was = global_position
	var moved := (global_position - _was).dot(global_basis.x)
	var pace := (global_position - _was).length() / maxf(delta, 0.001)
	_was = global_position
	for wheel in _wheels:
		wheel.rotation.z -= moved / WHEEL_RADIUS
	# Il pique du nez au freinage et se cabre en repartant.
	var push := (pace - _speed) / maxf(delta, 0.001)
	_speed = lerpf(_speed, pace, minf(delta * 12.0, 1.0))
	_lean = lerpf(_lean, clampf(push * 0.006, -0.10, 0.12), minf(delta * 5.0, 1.0))
	hull.rotation.z = _lean
	hull.scale = Vector3(1.0 + 0.10 * squash, 1.0 - 0.26 * squash, 1.0 + 0.10 * squash)
	# Le tassement part du bas des roues ; au repos, le moteur ronronne à peine.
	hull.position.y = -RIDE * (1.0 - hull.scale.y) + 0.012 * sin(clock * 24.0) + 0.03 * sin(clock * 9.0) * minf(_speed / 8.0, 1.0)
	fin.rotation.y = sin(clock * (2.2 + minf(_speed, 14.0) * 0.5)) * (0.16 + 0.03 * minf(_speed, 14.0))
	_fizz(delta)
	if _chasing:
		_chase(delta)


## Bulles à l'arrière : d'autant plus nombreuses qu'il va vite. Chacune part avec un peu d'élan,
## freine dans l'air, remonte en zigzag selon sa taille, puis éclate.
func _fizz(delta: float) -> void:
	if _speed > 0.6:
		_owed += minf(_speed, 16.0) * 1.9 * delta * randf_range(0.2, 1.8)
	for i in BUBBLES:
		var b := _beads[i]
		if b.age > b.get("life", 0.0):
			if _owed < 1.0:
				if b.age != INF:
					b.age = INF
					bubbles.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
				continue
			_owed -= 1.0
			var size := lerpf(0.13, 0.52, pow(randf(), 2.2))
			b.age = 0.0
			b.life = randf_range(0.7, 1.3) + size * 1.6
			b.size = size
			b.at = hull.to_global(Vector3(randf_range(-2.7, -1.9), randf_range(-0.95, -0.2), randf_range(-0.55, 0.55)))
			b.speed = global_basis.x * _speed * randf_range(0.05, 0.32) + Vector3(randf_range(-0.7, 0.7), randf_range(-0.1, 0.8), randf_range(-0.7, 0.7))
			b.seed = randf() * TAU
			bubbles.multimesh.set_instance_color(i, Color("a2efd2").lerp(Color("8fd0ff"), randf()))
		b.age += delta
		var up: float = 0.7 + b.size * 2.6
		b.speed = b.speed.lerp(Vector3(sin(b.age * 5.0 + b.seed) * 0.5, up, cos(b.age * 4.2 + b.seed) * 0.5), 1.0 - exp(-2.6 * delta))
		b.at += b.speed * delta
		var left: float = b.life - b.age
		var grown: float = b.size * (1.0 - exp(-b.age * 9.0)) * (1.0 + 0.6 * smoothstep(0.10, 0.0, left))
		var tint := bubbles.multimesh.get_instance_color(i)
		tint.a = smoothstep(0.0, 0.10, left)
		bubbles.multimesh.set_instance_color(i, tint)
		bubbles.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * grown), b.at))


## Le shader ne lit que le bus : la poussière part des roues et se pousse vers l'extérieur.
func _dust(count: int, spread: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = quad
	many.instance_count = count
	for i in count:
		var at := global_position + Vector3(randf_range(-1.9, 1.9), 0.25 - RIDE, randf_range(-0.9, 0.9))
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		many.set_instance_custom_data(i, Color(randf(), randf_range(0.7, 1.3), 0.0))
	var view := MultiMeshInstance3D.new()
	view.multimesh = many
	view.custom_aabb = AABB(Vector3.ONE * -400, Vector3.ONE * 800)
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/puff.gdshader")
	var pale := Color("f3e3c4")
	paint.set_shader_parameter("young", Color(pale, 0.95))
	paint.set_shader_parameter("old", Color(pale, 0.5))
	paint.set_shader_parameter("rise", 0.8)
	paint.set_shader_parameter("drift", spread)
	paint.set_shader_parameter("sizes", Vector2(0.35, 1.25))
	paint.set_shader_parameter("age", 0.0)
	view.material_override = paint
	world.add_child(view)
	var tw := view.create_tween()
	tw.tween_property(paint, "shader_parameter/age", 1.0, 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(view.queue_free)


# --- Conduite --------------------------------------------------------------------

## Hauteur du centre du bus posé en (x, z). C'est un poisson : il roule aussi sur l'eau.
func _road_y(x: float, z: float) -> float:
	var h: Variant = world.ground_height(x, z)
	var wet: float = world.water_level(x, z)
	return RIDE + (wet if h == null else maxf(h, wet))


## Le voilà à « m » mètres de l'arrêt, posé sur la route.
func _roll(m: float) -> void:
	_along = m
	position = _bay * Vector3(m, 0, 0)
	var rear := _lane_y(m - 1.4)
	var front := _lane_y(m + 1.4)
	position.y = (rear + _lane_y(m) + front) / 3.0
	for gate in _hurdles:
		if absf(m - gate) < 6.5:
			position.y = maxf(position.y, _lane_y(gate) + 1.6 * smoothstep(6.5, 3.2, absf(m - gate)))
	_slope = lerpf(_slope, atan2(front - rear, 2.8), 0.2)
	basis = _bay.basis * Basis(Vector3.BACK, _slope)


func _lane_y(m: float) -> float:
	var at := _bay * Vector3(m, 0, 0)
	return _road_y(at.x, at.z)


## Repère les barrières qui coupent la route autour de l'arrêt : il les saute d'un petit bond.
func _scout(stop: Node3D) -> void:
	_bay = stop.global_transform * Transform3D(Basis.IDENTITY, Vector3(-0.3, 0, BusStop.LANE))
	_hurdles.clear()
	var probe := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 0.8, 1.8)
	probe.shape = box
	probe.collision_mask = ~128
	probe.exclude = world.players.map(func(one): return one.get_rid()) + [world._terrain_body.get_rid()]
	for i in range(-RUN_UP * 2, AWAY * 2):
		var at := _bay * Vector3(i * 0.5, 0, 0)
		at.y = _lane_y(i * 0.5) - RIDE + 1.0
		probe.transform = Transform3D(_bay.basis, at)
		if not world.get_world_3d().direct_space_state.intersect_shape(probe, 1).is_empty():
			_hurdles.append(i * 0.5)


func _view(stop: BusStop) -> Transform3D:
	return Transform3D(Basis.IDENTITY, stop.to_global(Vector3(4.4, 3.7, 8.6))).looking_at(stop.to_global(Vector3(0.0, 1.0, -1.6)))


## De trois quarts face, tout près, quand il parle.
func _portrait() -> Transform3D:
	return Transform3D(Basis.IDENTITY, to_global(Vector3(6.6, 0.5, 2.6))).looking_at(to_global(Vector3(1.2, -1.25, 0.2)))


## Il dit quelque chose, la caméra sur lui (sauf quand il montre le paysage).
func _say(lines: PackedStringArray, close := true) -> void:
	if close:
		_move_cam(_portrait(), 0.7)
		_actor.converse(false)
	await Dialogue.say("FishoBus", lines, 1.2)
	_actor.release()


## Mène la caméra jusqu'à « pose » (une vue, ou une fonction qui la donne à chaque image).
func _move_cam(pose: Variant, time: float) -> Tween:
	if _glide:
		_glide.kill()
	var from := cam.global_transform
	_glide = create_tween()
	_glide.tween_method(func(t: float):
		cam.global_transform = from.interpolate_with(pose.call() if pose is Callable else pose, t), 0.0, 1.0, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return _glide


## Qui l'appelle, et la caméra qui le filme.
func set_out(w: Node3D, who: CharacterBody3D) -> void:
	world = w
	passenger = who
	cam = Camera3D.new()
	add_child(cam)
	cam.top_level = true
	cam.fov = passenger.camera.fov
	cam.global_transform = passenger.camera.global_transform
	if not beside:
		cam.make_current()
	_actor = Attention.give(self, w, 1.5, func(_look: Vector3): pass)


## Il entre par la gauche, au sol, et freine en douceur devant l'arrêt.
func _arrive(stop: BusStop) -> void:
	_move_cam(_view(stop), clampf(cam.global_position.distance_to(stop.global_position) / 45.0, 1.3, 2.8))
	# Les lapins tout proches s'écartent de la route, côte à côte, et se tournent vers le bus. Les autres restent où ils sont.
	for one: CharacterBody3D in [passenger] if beside else world.players:
		var to := _place(stop, one)
		var from := one.global_position
		if one.seated or from.distance_to(to) > 14.0:
			continue
		one.model.rotation.y = 0.0
		one.set_physics_process(false)
		var aside := create_tween()
		aside.tween_method(func(t: float):
			one.global_position = from.lerp(to, t) + Vector3.UP * sin(t * PI) * 0.7, 0.0, 1.0, 0.55 + 0.09 * one.seat).set_trans(Tween.TRANS_SINE)
		aside.tween_callback(one.set_physics_process.bind(true))
	_scout(stop)
	_roll(-RUN_UP)
	_slope = 0.0
	await get_tree().create_timer(0.45, false).timeout
	Music.sfx("bus")
	var tw := create_tween()
	tw.tween_method(_roll, -RUN_UP, 0.0, 2.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished


## La place de chacun à l'arrêt : celui qui a appelé le bus au milieu, les autres à ses côtés.
func _place(stop: BusStop, one: CharacterBody3D) -> Vector3:
	var at := stop.arrival_point()
	return at if one == passenger else passenger._beside(at, stop.global_position, _others().find(one))


func _others() -> Array:
	return world.players.filter(func(one): return one != passenger)


## Il repart par la droite ; la caméra le regarde sortir de l'écran, puis revient derrière le lapin.
func _leave() -> void:
	Music.sfx("bus")
	var out := create_tween()
	out.tween_method(_roll, _along, _along + AWAY, 3.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(1.6, false).timeout
	# Pour qui regardait de loin, le chemin du retour est long.
	_move_cam(func(): return passenger.camera.global_transform, clampf(cam.global_position.distance_to(passenger.camera.global_position) / 45.0, 1.3, 2.8))
	await out.finished
	if _glide.is_running():
		await _glide.finished
	if not beside:
		passenger.camera.make_current()


## Un bond du lapin entre l'arrêt et la porte.
func _hop(one: CharacterBody3D, from: Vector3, to: Vector3, small_at_end: bool) -> void:
	Music.sfx("jump")
	var tw := create_tween()
	tw.tween_method(func(t: float):
		one.global_position = from.lerp(to, t) + Vector3.UP * sin(t * PI) * 1.1
		one.model.scale = Vector3.ONE * lerpf(1.0, 0.45, t if small_at_end else 1.0 - t), 0.0, 1.0, 0.42)
	await tw.finished


## « Vous êtes sûrs ? » Vrai si l'on monte. Sinon il repart, et ne dira pas pourquoi.
func _sure() -> bool:
	_move_cam(_portrait(), 0.7)
	_actor.converse(false)
	if Game.ending_seen:
		await Dialogue.say("FishoBus", Textes.lines("bus.encore"), 1.2)
	var up := await Dialogue.ask("FishoBus", Textes.question("bus.surs"), Textes.answers("bus.surs"), 1.0) == 0
	if up:
		await Dialogue.say("FishoBus", Textes.lines("bus.terminus"), 1.0)
	else:
		Game.story["centre.refus"] = 1
		Game.changed.emit()
		Game.save()
		await Dialogue.say("FishoBus", Textes.lines("bus.refus"), 1.0)
	_actor.release()
	return up


# --- Voyage ----------------------------------------------------------------------

func trip(w: Node3D, stop: BusStop) -> void:
	from = stop
	await _arrive(stop)
	if beside:
		await _choose()
		if to_terminus:
			to_terminus = await _sure()
			if to_terminus:
				return
			await _leave()
			world.travelling = false
			world.hud.show()
		elif goal:
			await _ride(stop, goal)
			await _leave()
		else:
			await _leave()
		return
	var open: Array = w.bus_stops.filter(func(s): return s != stop and s.known())
	if open.is_empty() and not Game.gps:
		await _say(Textes.lines("bus.aucun_arret"))
		await _leave()
		return
	# De retour après retour, il plaisante de moins en moins.
	await _say([Textes.one("bus.ou", {}, clampi(Soir.back() - 2, 0, 2))])
	goal = await _pick(stop)
	if to_terminus:
		to_terminus = await _sure()
		if to_terminus:
			return
	if goal:
		await _ride(stop, goal)
	await _leave()



## Le choix de l'arrêt dans sa vue. Le Terminus, lui, emmène toute l'équipe : il attend ceux qui pêchent.
func _choose() -> void:
	var list := StopPick.new(world, passenger, from)
	world.hud.add_child(list)
	tree_exiting.connect(list.queue_free)
	while true:
		var what: Variant = await list.chosen
		to_terminus = what is String
		var late: String = world.busy_mate(passenger) if to_terminus else ""
		if late:
			list.refuse("%s : attends !" % late)
			continue
		goal = null if to_terminus else what
		break
	list.hide()
	list.queue_free()
	if to_terminus:
		beside = false
		passenger.riding = null
		world.player = passenger
		world.travelling = true
		passenger.set_controls_enabled(false)
		world.hud.hide()
		cam.make_current()


## La carte des arrêts. Renvoie null si le lapin préfère rester.
func _pick(here: BusStop) -> BusStop:
	var layer := CanvasLayer.new()
	layer.layer = 55
	add_child(layer)
	var book := preload("res://scripts/logbook.gd").new()
	layer.add_child(book)
	book.explorer = passenger
	book.bus_stops = world.bus_stops
	book.bus_here = here
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	book.open("bus")
	await book.closed
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var picked: BusStop = book.bus_goal
	to_terminus = book.terminus
	layer.queue_free()
	return picked


func _ride(from: BusStop, to: BusStop) -> void:
	passenger.set_physics_process(false)
	# Dans sa seule vue, c'est la pause ordinaire.
	var halt: Node = Node.new() if beside else CutscenePause.new()
	add_child(halt)
	await _hop(passenger, passenger.global_position, to_global(DOOR), true)
	passenger.hide()
	await _spring()
	_scout(to)
	_plan()
	_chasing = true
	_look = global_position
	var length := _run[-1]
	Music.sfx("bus")
	# Il se tourne vers sa destination pendant que les premières bulles se posent.
	var ready_road := create_tween()
	ready_road.tween_method(func(lead: float): _road.material_override.set_shader_parameter("ahead", lead), -4.0, 13.0, 0.9)
	var heading := basis
	var aim := _heading(0.0)
	var turn := create_tween()
	turn.tween_method(func(t: float): basis = heading.slerp(aim, t), 0.0, 1.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await turn.finished
	var fly := create_tween()
	fly.tween_method(_follow, 0.0, length, clampf(length / 24.0, 3.6, 7.5) if Game.motion else 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await fly.finished
	_chasing = false
	_move_cam(_view(to), 1.0)
	Music.sfx("slam")
	_dust(16, 2.2)
	_slope = 0.0
	var land := create_tween()
	land.tween_property(self, "squash", 0.8, 0.09)
	land.tween_property(self, "squash", 0.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	create_tween().tween_method(_roll, -2.4, 0.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Les dernières bulles de la route éclatent derrière lui.
	create_tween().tween_method(func(m: float): _road.material_override.set_shader_parameter("reached", m), length, length + 45.0, 1.1)
	await land.finished
	await get_tree().create_timer(0.5, false).timeout
	passenger.show()
	await _hop(passenger, to_global(DOOR), to.arrival_point(), false)
	passenger.arrive(to.arrival_point(), to.global_position, true)
	passenger.set_physics_process(true)
	halt.queue_free()
	_road.queue_free()
	world.hud.toast("Arrêt : " + to.stop_name, passenger.seat)
	Music.sfx("coins")


## Il plie les roues, puis bondit dans un nuage de poussière.
func _spring() -> void:
	var crouch := create_tween()
	crouch.tween_property(self, "squash", 1.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	crouch.tween_property(self, "squash", 0.86, 0.09)
	crouch.tween_property(self, "squash", 1.0, 0.09)
	_dust(6, 0.9)
	await crouch.finished
	Music.sfx("jump")
	Music.sfx("splash")
	_dust(22, 2.6)
	var leap := create_tween().set_parallel()
	leap.tween_property(self, "squash", -0.55, 0.12)
	leap.tween_property(self, "squash", 0.0, 0.5).set_delay(0.14).set_trans(Tween.TRANS_SINE)
	leap.tween_property(self, "position:y", position.y + 4.2, 0.72).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	leap.tween_property(self, "rotation:z", 0.42, 0.24).set_trans(Tween.TRANS_SINE)
	leap.tween_property(self, "rotation:z", 0.08, 0.42).set_delay(0.28).set_trans(Tween.TRANS_SINE)
	await leap.finished


## Trace l'arche jusqu'à l'arrêt et y pose les rangées de bulles, invisibles jusqu'à son passage.
func _plan() -> void:
	var a := position
	var b := _bay * Vector3(-2.4, 0, 0)
	b.y = _lane_y(-2.4)
	var high := clampf(a.distance_to(b) * 0.21, 13.0, 34.0)
	_path.clear()
	_run.clear()
	var steps := 160
	for i in steps + 1:
		var t := float(i) / steps
		_path.append(a.lerp(b, t) + Vector3.UP * 4.0 * high * t * (1.0 - t))
		_run.append(0.0 if i == 0 else _run[-1] + _path[i].distance_to(_path[i - 1]))
	var rows := int((_run[-1] - 3.0) / ROAD_STEP)
	_road = _bubble_batch(rows * RAINBOW.size(), 1)
	_road.top_level = true
	_road.global_transform = Transform3D.IDENTITY
	var across := (b - a).cross(Vector3.UP).normalized()
	for r in rows:
		var at := _at(r * ROAD_STEP)
		for lane in RAINBOW.size():
			var i := r * RAINBOW.size() + lane
			var off := (lane - 3) * 0.56 + (0.28 if r % 2 else 0.0) - 0.14
			var size := randf_range(0.5, 0.78)
			_road.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), at + across * off + Vector3.DOWN * (ROAD_DROP + randf_range(0.0, 0.16))))
			var tint: Color = RAINBOW[lane]
			_road.multimesh.set_instance_color(i, tint.lightened(randf_range(0.0, 0.22)))
			_road.multimesh.set_instance_custom_data(i, Color(r * ROAD_STEP, randf(), 0.0))


func _at(m: float) -> Vector3:
	var i := clampi(_run.bsearch(m), 1, _run.size() - 1)
	return _path[i - 1].lerp(_path[i], clampf((m - _run[i - 1]) / (_run[i] - _run[i - 1]), 0.0, 1.0))


func _heading(m: float) -> Basis:
	var way := _at(m + 0.8) - _at(m - 0.8)
	return Basis(Vector3.UP, atan2(-way.z, way.x)) * Basis(Vector3.BACK, atan2(way.y, Vector2(way.x, way.z).length()))


func _follow(m: float) -> void:
	position = _at(m)
	# Sur la fin, il se remet dans le sens de la route pour se poser droit.
	var settle := smoothstep(_run[-1] - 26.0, _run[-1] - 1.0, m)
	basis = _heading(m).slerp(_bay.basis, settle) * Basis(Vector3.RIGHT, 0.07 * sin(m * 0.16))
	passenger.global_position = position
	_road.material_override.set_shader_parameter("reached", m)


## Caméra de trois quarts arrière : on voit le bus et la route qui naît devant lui.
func _chase(delta: float) -> void:
	var way := _path[-1] - _path[0]
	way.y = 0.0
	way = way.normalized()
	var side := way.cross(Vector3.UP)
	# Toujours du côté sud, comme la caméra du jeu.
	if side.z < 0.0:
		side = -side
	var spot := position - way * 8.5 + side * 7.0 + Vector3.UP * 4.2
	spot.y = maxf(spot.y, _road_y(spot.x, spot.z) + 1.0)
	var catch_up := 1.0 - exp(-3.4 * delta)
	cam.global_position = cam.global_position.lerp(spot, catch_up)
	_look = _look.lerp(position + way * 4.0, 1.0 - exp(-7.0 * delta))
	cam.look_at(_look)


# --- Découverte d'un arrêt ---------------------------------------------------------

## Le bus vient saluer, puis montre les environs vus du ciel pendant qu'il raconte.
func welcome(w: Node3D, stop: BusStop) -> void:
	add_child(CutscenePause.new())
	await _arrive(stop)
	Music.sfx("catch")
	var spin := create_tween()
	spin.tween_property(self, "squash", 0.7, 0.14)
	spin.tween_property(self, "squash", 0.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await _say(Textes.lines("bus.decouverte", {"arret": stop.stop_name}))
	var layer := CanvasLayer.new()
	layer.layer = 55
	add_child(layer)
	var fresh := []
	for i in stop.tour.size():
		var shot: Array = stop.tour[i]
		_fly_over(shot[0], shot[1])
		if shot.size() > 2 and Game.discovered.get(shot[2]) != true:
			fresh.append(shot[2])
		await _say([Textes.one("bus.visite." + stop.id, {}, i)], false)
	if fresh:
		var map := MapReveal.new()
		layer.add_child(map)
		if FishDB.CLOUDED in fresh:
			# De la Cocotte, au nord, jusqu'au cratère : toute la zone tient dans le cadre.
			await map.show_off(w, fresh, Vector2(100, 40), 0.74)
		elif FishDB.FROZEN in fresh:
			await map.show_off(w, fresh, Vector2(-9, -92), 1.4)
		elif stop.id in ["ruche", "desert", "mine"]:
			await map.show_off(w, fresh, FishDB.LAKES[fresh[0]][2] + {"ruche": Vector2(20, -50), "desert": Vector2(0, -30), "mine": Vector2(45, -10)}[stop.id], 0.9)
		else:
			await map.show_off(w, fresh, Vector2(-12, 20), 1.6)
		await _say(Textes.lines("bus.carte"), false)
		await map.leave()
	await _say(Textes.lines("bus.appelle_moi"))
	if Quests.first_steps() == Quests.Step.FISH:
		await _say(Textes.lines("bus.premiere_peche"))
	await _leave()


## Vole jusqu'au point de vue, puis tourne lentement autour de ce qu'on montre.
func _fly_over(target: Vector3, back: Vector3) -> void:
	if _glide:
		_glide.kill()
	var from := cam.global_transform
	var way := clampf(from.origin.distance_to(target + back) / 45.0, 1.5, 2.8) if Game.motion else 0.01
	_glide = create_tween()
	_glide.tween_method(func(time: float):
		var spot := target + back.rotated(Vector3.UP, 0.035 * time)
		spot.y = maxf(spot.y, _road_y(spot.x, spot.z) + 3.0)
		var pose := Transform3D(Basis.IDENTITY, spot).looking_at(target)
		cam.global_transform = from.interpolate_with(pose, smoothstep(0.0, 1.0, time / way)), 0.0, 60.0, 60.0)
