class_name Ford
extends Node3D
## Le gué du volcan : des petites montagnes coupées à plat, endormies sous le lac chaud.
## Elles sortent de l'eau quand le scarabée a reçu son cœlacanthe, et c'est le seul passage,
## à sauter de l'une à l'autre, de la rive sud à l'île du volcan.

## Le chemin (tools/bake_paths.gd) mène à FROM ; Volcano.ASCENT part de TO.
const FROM := Volcano.FORD_FROM
const TO := Volcano.FORD_TO
const COUNT := 9
## Hauteur de chaque dessus au-dessus de l'eau : jamais plus d'un demi-mètre d'écart, un saut passe.
const RISES := [0.7, 1.05, 1.4, 1.2, 1.55, 1.3, 1.6, 1.25, 0.85]
## Rayon du dessus, et profondeur où elles attendent.
const FLAT := 1.55
const ASLEEP := 4.2
## Temps entre deux pierres pendant la scène.
const PACE := 0.42

var world: Node3D
var up := false
## Vrai du don du poisson à la fin de la scène : elles ne doivent pas apparaître avant.
var waiting := false
var _stones: Array[Node3D] = []


func plant(w: Node3D) -> void:
	name = "Ford"
	world = w
	w.add_child(self)
	var spots := places()
	for i in spots.size():
		var stone := MeshInstance3D.new()
		stone.mesh = _mesa(i + 3)
		stone.extra_cull_margin = 16.0
		add_child(stone)
		stone.position = spots[i] - Vector3.UP * ASLEEP
		stone.rotation.y = i * 2.4
		stone.hide()
		_stones.append(stone)
	Game.changed.connect(refresh)
	refresh()


## Centre du dessus de chaque pierre : une ligne qui zigzague, à portée de saut.
static func places() -> Array[Vector3]:
	var found: Array[Vector3] = []
	var aside := (TO - FROM).orthogonal().normalized()
	for i in COUNT:
		var t := (i + 1.0) / (COUNT + 1.0)
		var p: Vector2 = FROM.lerp(TO, t) + aside * [0.9, -1.0, 0.5, 1.2, -0.7][i % 5]
		found.append(Vector3(p.x, Volcano.LEVEL + RISES[i], p.y))
	return found


func refresh() -> void:
	if up or waiting or Game.quest < Game.QUEST_DONE:
		return
	up = true
	var spots := places()
	for i in _stones.size():
		_stones[i].position = spots[i]
		_stones[i].show()
	_harden()


## Un corps plein par pierre, une fois qu'elles ne bougent plus.
func _harden() -> void:
	for stone in _stones:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var points := PackedVector3Array()
		for i in 10:
			var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 10.0)
			points.append(way * FLAT)
			points.append(way * 2.3 - Vector3.UP * 3.0)
		var hull := ConvexPolygonShape3D.new()
		hull.points = points
		shape.shape = hull
		body.add_child(shape)
		add_child(body)
		body.transform = Transform3D(Basis.IDENTITY, stone.position)


## La scène : le sol tremble, puis les pierres percent l'eau une à une jusqu'au volcan.
func awaken() -> void:
	waiting = true
	world.travelling = true
	world.player.set_controls_enabled(false)
	world.player.stop_momentum()
	world.hud.hide()
	var cam := Camera3D.new()
	cam.fov = 48.0
	add_child(cam)
	var from: Array[Vector3] = [Vector3(75, 17.5, 86), Vector3(91, 10, 83)]
	var to: Array[Vector3] = [Vector3(97, 20.5, 101), Vector3(134, 13.5, 118)]
	cam.look_at_from_position(from[0], from[1])
	await Transition.play(func(): cam.make_current())
	Music.sfx("rumble")
	var spots := places()
	var length := 1.4 + spots.size() * PACE + 1.6
	var clock := 0.0
	var next := 0
	while clock < length:
		await get_tree().process_frame
		clock += get_process_delta_time()
		var t := smoothstep(0.8, length - 1.0, clock)
		var force := (0.16 if Game.motion else 0.0) * smoothstep(0.0, 0.5, clock) * (1.0 - smoothstep(length - 1.8, length - 0.5, clock))
		var shake := Vector3(sin(clock * 47.0), sin(clock * 61.0 + 1.0), sin(clock * 53.0 + 2.0)) * force
		cam.look_at_from_position(from[0].lerp(to[0], t) + shake, from[1].lerp(to[1], t) + shake * 0.6)
		while next < spots.size() and clock > 1.4 + next * PACE:
			_burst(next, spots[next])
			next += 1
	await Transition.play(func():
		world.player.camera.make_current()
		cam.queue_free())
	up = true
	waiting = false
	_harden()
	world.hud.show()
	world.travelling = false
	world.player.set_controls_enabled(true)


func _burst(i: int, at: Vector3) -> void:
	var stone := _stones[i]
	stone.show()
	stone.create_tween().tween_property(stone, "position", at, 0.75).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Splash.burst(world, Vector3(at.x, Volcano.LEVEL, at.z), 1.9)
	Music.sfx("stone")
	if i % 3 == 0:
		Music.sfx("splash")
	if i == 6:
		Music.sfx("rumble")


## Montagne coupée à plat : flancs taillés en facettes, une strate claire, dessus lisse.
static func _mesa(chance: int) -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = chance
	var sides := 10
	var rough: Array[float] = []
	for i in sides:
		rough.append(dice.randf_range(0.86, 1.2))
	# Hauteur sous le dessus, rayon, part des irrégularités.
	var rings := [[-3.6, 2.5, 1.0], [-1.25, 2.0, 1.0], [-0.66, 1.82, 0.8], [-0.42, 1.76, 0.6], [0.0, FLAT, 0.25]]
	var colors := [Color("463c48"), Color("574b59"), Color("a58d8c"), Color("6a5c69")]
	var made := ArrayMesh.new()
	var at := func(r: int, i: int) -> Vector3:
		var ring: Array = rings[r]
		var angle := TAU * (i % sides + (0.5 if r % 2 else 0.0) * 0.6) / sides
		return Vector3(cos(angle), 0, sin(angle)) * ring[1] * lerpf(1.0, rough[(i + r) % sides], ring[2]) + Vector3.UP * (ring[0] as float)
	for r in rings.size() - 1:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		for i in sides:
			for p: Array in [[r, i], [r + 1, i], [r + 1, i + 1], [r, i], [r + 1, i + 1], [r, i + 1]]:
				st.add_vertex(at.call(p[0], p[1]))
		st.generate_normals()
		st.set_material(Props.material(colors[r]))
		st.commit(made)
	var cap := SurfaceTool.new()
	cap.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in sides:
		cap.set_normal(Vector3.UP)
		cap.add_vertex(Vector3.ZERO)
		cap.set_normal(Vector3.UP)
		cap.add_vertex(at.call(rings.size() - 1, i))
		cap.set_normal(Vector3.UP)
		cap.add_vertex(at.call(rings.size() - 1, i + 1))
	cap.set_material(Props.material(Color("8d7d86")))
	return cap.commit(made)
