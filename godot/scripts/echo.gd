class_name Echo
extends MeshInstance3D
## Le noir complet, où l'on ne voit qu'au son : un lapin claque des dents (player.gd), une onde part de lui et montre
## le décor au passage (shaders/echo.gdshader). À poser dans un lieu : tant qu'il y est, tout ce qu'on voit est noir.

## Autant d'ondes à la fois que dans le shader.
const MOST := 8
const RANGE := 46.0
## Secondes que restent le décor, puis ses contours, derrière le front.
const TRAIL := 0.11
const LINGER := 0.3
## Mètres par seconde. Le vrai son en ferait 340 : on ne verrait rien passer.
const SPEED := 60.0
static var speed := SPEED

var waves: Array[Vector4] = []
## Ce que les ondes montrent. Entre deux, on ne le dessine pas du tout : seules ses collisions restent.
var decor: Array[Node3D] = []
## Les premières images le dessinent sous le noir : ses matières sont prêtes, et la première onde ne saccade pas.
var _warm := 20
var _sent := PackedVector4Array()
## Le pied des puits de jour : on les voit même dans le noir, à condition que rien ne les cache.
var wells: Array[Vector3] = []
## Chacun s'allume et s'éteint en douceur, quand on tourne au coin d'une galerie.
var _day := PackedFloat32Array()
var _look := 0.0
var _open: Array[int] = []
## Le souffle de chacun, de 0 à 1 (player.gd) : le trait de son lapin s'éteint quand il claque, et revient peu à peu.
var _breath := Vector4.ONE


func _ready() -> void:
	add_to_group("echo")
	var sheet := QuadMesh.new()
	sheet.size = Vector2(2, 2)
	mesh = sheet
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Elle est collée à l'écran : où qu'elle soit, elle se dessine, et par-dessus tout.
	custom_aabb = AABB(Vector3.ONE * -500.0, Vector3.ONE * 1000.0)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/echo.gdshader")
	paint.render_priority = Material.RENDER_PRIORITY_MAX
	paint.set_shader_parameter("range", RANGE)
	paint.set_shader_parameter("trail", TRAIL * speed)
	paint.set_shader_parameter("linger", LINGER * speed)
	_day.resize(wells.size())
	paint.set_shader_parameter("breath", _breath)
	_sent.resize(MOST)
	material_override = paint
	_show()
	DSScreen.bare = true
	DSScreen.apply()


func _exit_tree() -> void:
	DSScreen.bare = false
	DSScreen.apply()


## Un son part de là.
func ping(at: Vector3) -> void:
	if waves.size() == MOST:
		waves.pop_front()
	waves.append(Vector4(at.x, at.y, at.z, 0.0))
	# Les murs le renvoient, deux fois, de plus en plus loin.
	var back := create_tween()
	for db: float in [-13.0, -21.0]:
		back.tween_interval(0.24)
		back.tween_callback(Music.foley.bind("dents", db, 0.86))


func _process(delta: float) -> void:
	if _warm > 0:
		_warm -= 1
		if _warm == 0:
			_show()
	var now := Vector4.ONE
	for one in get_tree().get_nodes_in_group("player"):
		now[one.seat] = one.breath()
		# Prêt : ses dents ne vibrent plus, elles tintent.
		if now[one.seat] == 1.0 and _breath[one.seat] < 1.0:
			Music.foley("jeton", -13.0, 1.5)
	if now != _breath:
		_breath = now
		material_override.set_shader_parameter("breath", now)
	_shine(delta)
	if waves.is_empty():
		return
	for i in waves.size():
		waves[i].w += speed * delta
	# Toutes vont à la même vitesse : la plus vieille s'éteint toujours la première.
	if waves[0].w > RANGE + 5.0 * LINGER * speed:
		waves.pop_front()
	_show()


func _show() -> void:
	for i in waves.size():
		_sent[i] = waves[i]
	material_override.set_shader_parameter("waves", _sent)
	material_override.set_shader_parameter("count", waves.size())
	_draw()


## Le décor se dessine quand il y a de quoi le voir.
func _draw() -> void:
	var lit := _warm > 0 or not waves.is_empty() or Array(_day).any(func(one): return one > 0.0)
	for one in decor:
		one.visible = lit


## Quel puits voit-on, d'une caméra au moins ? Demandé dix fois par seconde : un rayon vers son milieu, d'autres autour.
func _shine(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = 0.1
		_open.clear()
		for i in wells.size():
			if get_tree().get_nodes_in_group("player").any(_sees.bind(wells[i])):
				_open.append(i)
	var now := _day.duplicate()
	var sent := PackedVector4Array()
	sent.resize(4)
	for i in wells.size():
		now[i] = move_toward(now[i], 1.0 if i in _open else 0.0, delta * 4.0)
		sent[i] = Vector4(wells[i].x, wells[i].y, wells[i].z, now[i])
	if now != _day:
		_day = now
		material_override.set_shader_parameter("wells", sent)
		_draw()


func _sees(who: Node3D, well: Vector3) -> bool:
	var eye: Vector3 = who.camera.global_position
	if Vector2(eye.x - well.x, eye.z - well.z).length() > who.camera.far:
		return false
	var aside := (well - eye).cross(Vector3.UP).normalized() * 2.6
	for spot: Vector3 in [Vector3(0, 1.0, 0), Vector3(0, 4.5, 0), Vector3(0, 9.0, 0), aside + Vector3(0, 0.6, 0), Vector3(0, 0.6, 0) - aside, aside * 1.7 + Vector3(0, 0.3, 0), Vector3(0, 0.3, 0) - aside * 1.7]:
		var ray := PhysicsRayQueryParameters3D.create(eye, well + spot, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		# La paroi juste derrière le puits compte aussi : c'est elle que le jour éclaire.
		if hit.is_empty() or hit.position.distance_to(well + spot) < 1.6:
			return true
	return false
