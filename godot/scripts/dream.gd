class_name Dream
extends Control
## Ce que Mamie imagine du Terminus, dans un nuage au-dessus d'elle : l'arrêt de bus, la plage,
## et les deux parents dans leurs transats. Un petit décor à part, filmé dans l'image du nuage.

const SIDE := Vector2(740, 372)
const SAND := Color("f2d79a")
const SEA := Color("4fb8c9")

## Où est la tête de Mamie, à l'écran : trois petites bulles y descendent.
var _from := Vector2.ZERO
var _clock := 0.0
var _foam: Array[Node3D] = []
var _folk: Array[Node3D] = []


static func open(parent: Node, from: Vector2) -> Dream:
	var made := Dream.new()
	parent.add_child(made)
	made._from = from
	return made


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = SIDE
	position = Vector2((get_viewport_rect().size.x - SIDE.x) / 2.0, 6)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.size = SIDE * 1.5
	add_child(view)
	_shoot(view)
	var image := TextureRect.new()
	image.texture = view.get_texture()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.size = SIDE
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/dream.gdshader")
	paint.set_shader_parameter("aspect", SIDE.x / SIDE.y)
	image.material = paint
	add_child(image)
	pivot_offset = Vector2(SIDE.x / 2.0, SIDE.y)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.6).from(Vector2.ONE * 0.05).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func leave() -> void:
	var out := create_tween()
	out.tween_property(self, "modulate:a", 0.0, 0.4)
	out.tween_callback(queue_free)


func _draw() -> void:
	var foot := Vector2(SIDE.x * 0.5, SIDE.y - 14)
	var to := _from - position
	for one: Array in [[0.22, 17.0], [0.55, 11.0], [0.82, 7.0]]:
		var at := foot.lerp(to, one[0]) + Vector2(4.0 * sin(_clock * 1.7 + one[1]), 0)
		draw_circle(at, one[1] + 4.0, Ink.DARK, true, -1.0, true)
		draw_circle(at, one[1], Color("fff9e8"), true, -1.0, true)


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()
	for i in _foam.size():
		_foam[i].position.z = -2.35 - 0.9 * i + 0.22 * sin(_clock * 0.9 + i * 1.6)
	for i in _folk.size():
		_folk[i].rotation.z = 0.025 * sin(_clock * [1.3, 1.1][i] + i)


func _shoot(view: SubViewport) -> void:
	var set_ := Node3D.new()
	view.add_child(set_)
	Props.part(set_, "box", Vector3(0, -0.2, 2.0), Vector3(40, 0.4, 8.0), SAND)
	Props.part(set_, "box", Vector3(0, -0.24, -42.0), Vector3(160, 0.4, 80.0), SEA)
	for i in 3:
		_foam.append(Props.part(set_, "box", Vector3(0, 0.0, -2.3), Vector3(40, 0.02, [0.34, 0.12, 0.08][i]), Color("fdfdf6") if i == 0 else SEA.lightened(0.45)))
	Props.part(set_, "ball", Vector3(5.6, 6.4, -26), Vector3.ONE * 3.4, Color("ffe07a"), true)
	for one: Array in [[-7.5, 6.6, 3.4], [0.5, 7.4, 2.6], [11.0, 4.9, 2.4]]:
		for k in 3:
			Props.part(set_, "ball", Vector3(one[0] + (k - 1) * one[2] * 0.5, one[1] + (0.35 if k == 1 else 0.0), -28), Vector3(one[2], one[2] * 0.42, 0.6), Color.WHITE, true)
	_stop(set_, Vector3(-2.72, 0, 0.3))
	_palm(set_, Vector3(3.9, 0, -0.9))
	# Le parasol, entre les deux transats.
	var shade := Vector3(0.82, 0, -0.55)
	Props.part(set_, "drum", shade + Vector3.UP * 1.45, Vector3(0.09, 2.9, 0.09), Color("f3e6c8"))
	for i in 3:
		Props.turned(set_, [Vector2(1.75 - 0.5 * i, 2.45 + 0.20 * i), Vector2(1.25 - 0.5 * i, 2.65 + 0.20 * i)], shade, Color("e5574f") if i % 2 == 0 else Color("fff4da"), 24)
	Props.turned(set_, [Vector2(0.27, 3.04), Vector2(0, 3.12)], shade, Color("e5574f"), 24)
	_lounge(set_, "papa", Vector3(-0.30, 0, 0.35), 0.22, Color("4f7fc4"))
	_lounge(set_, "maman", Vector3(1.95, 0, 0.35), -0.22, Color("e5748f"))
	# Un château de sable, une étoile de mer, un ballon.
	for i in 3:
		Props.part(set_, "drum", Vector3(-1.75 + 0.28 * i, 0.16 + 0.10 * (i % 2), 1.7), Vector3(0.26, 0.34 + 0.2 * (i % 2), 0.26), SAND.darkened(0.12))
	Props.part(set_, "ball", Vector3(3.55, 0.27, 1.5), Vector3.ONE * 0.54, Color("ffcf4a"))
	Props.part(set_, "ball", Vector3(3.55, 0.27, 1.5), Vector3(0.20, 0.56, 0.56), Color("e5574f"))
	var cam := Camera3D.new()
	view.add_child(cam)
	cam.fov = 31
	cam.look_at_from_position(Vector3(0.1, 2.1, 10.2), Vector3(0.1, 1.5, 0))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 35, 0)
	sun.light_color = Color("fff1d0")
	view.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("a9e2ec")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.75
	view.add_child(env)


## L'arrêt de bus, et son nom en grand.
func _stop(at: Node3D, spot: Vector3) -> void:
	var sign_: Node3D = preload("res://assets/models/bus_sign.glb").instantiate()
	at.add_child(sign_)
	sign_.position = spot
	sign_.scale = Vector3.ONE * 0.52
	Toon.apply(sign_)
	Toon.outline(sign_)
	var plate := Node3D.new()
	at.add_child(plate)
	plate.position = spot + Vector3(0.05, 1.12, 0.22)
	plate.rotation.z = 0.04
	Props.part(plate, "box", Vector3.ZERO, Vector3(1.75, 0.52, 0.07), Color("8a5a38"))
	Props.part(plate, "box", Vector3(0, 0, 0.03), Vector3(1.63, 0.40, 0.05), Color("fff0d2"))
	Props.label(plate, "Terminus", Vector3(0, 0, 0.065), 0.33, Color("4a3228")).outline_size = 0


func _palm(at: Node3D, spot: Vector3) -> void:
	var top := spot + Vector3(-0.55, 3.0, 0)
	Props.root(at, [spot, spot + Vector3(0.05, 1.3, 0), spot + Vector3(-0.2, 2.3, 0), top], 0.36, 0.22, Color("a9764a"))
	for i in 7:
		var a := TAU * i / 7.0 + 0.3
		var out := Vector3(cos(a), 0, sin(a))
		for k in 3:
			var leaf := Props.part(at, "ball", top + out * (0.35 + 0.46 * k) + Vector3.DOWN * (0.02 + 0.16 * k * k), Vector3(0.62, 0.10, 0.36 - 0.07 * k), Color("5aa84f") if i % 2 else Color("74bf5c"))
			leaf.rotation = Vector3(0, -a, -0.25 - 0.3 * k)
	for s: float in [-1.0, 1.0]:
		Props.part(at, "ball", top + Vector3(0.14 * s, -0.12, 0.14), Vector3.ONE * 0.24, Color("7a4f30"))


## Un transat, quelqu'un dedans, et un verre à la patte.
func _lounge(at: Node3D, who: String, spot: Vector3, turn: float, cloth: Color) -> void:
	var seat := Node3D.new()
	at.add_child(seat)
	seat.position = spot
	seat.rotation.y = PI + turn
	for i in 6:
		# Les rayures de la toile, de l'assise au dossier.
		var k := i / 5.0
		var strip := Props.part(seat, "box", Vector3(0, lerpf(0.42, 0.34, k), lerpf(-0.45, 0.35, k)), Vector3(0.86, 0.06, 0.17), cloth if i % 2 else Color("fff4da"))
		strip.rotation.x = 0.1
		Props.part(seat, "box", Vector3(0, lerpf(0.45, 1.65, k), lerpf(0.42, 1.02, k)), Vector3(0.86, 0.26, 0.06), cloth if i % 2 else Color("fff4da")).rotation.x = 0.46
	for s: float in [-0.46, 0.46]:
		Props.root(seat, [Vector3(s, 0.40, -0.6), Vector3(s, 0.36, 0.4), Vector3(s, 1.78, 1.06)], 0.08, 0.08, Color("a9764a"))
		Props.root(seat, [Vector3(s, 0.38, -0.4), Vector3(s, 0.0, -0.5)], 0.08, 0.08, Color("a9764a"))
		Props.root(seat, [Vector3(s, 0.36, 0.4), Vector3(s, 0.0, 0.6)], 0.08, 0.08, Color("a9764a"))
	var one: Node3D = (load("res://assets/models/%s.glb" % who) as PackedScene).instantiate()
	seat.add_child(one)
	one.position = Vector3(0, 0.46 - SitPose.BASE, 0.22)
	one.rotation.x = 0.24
	Toon.apply(one)
	Toon.outline(one)
	var gun := one.find_child("Shotgun", true, false) as Node3D
	if gun:
		gun.hide()
	SitPose.freeze(one, true)
	SitPose.apply(one, true)
	_folk.append(one)
	var alive := Alive.give(one, who)
	alive.eyes = "happy"
	alive.mouth = "big"
	var glass := Node3D.new()
	one.add_child(glass)
	glass.position = Vector3(0.40, 0.86, -0.46)
	Props.turned(glass, [Vector2(0.06, -0.13), Vector2(0.10, 0.12), Vector2(0, 0.12)], Vector3.ZERO, Color("f59a3c") if who == "papa" else Color("f06a8a"), 14)
	Props.part(glass, "drum", Vector3(0.03, 0.20, 0), Vector3(0.025, 0.26, 0.025), Color.WHITE).rotation.z = -0.25
	var hand := Node3D.new()
	glass.add_child(hand)
	hand.position = Vector3(0, -0.04, 0.04)
	Grip.give(one, null, hand)
