class_name Dream
extends Control
## Ce que Mamie imagine du Terminus, dans un nuage au-dessus d'elle : l'arrêt de bus, la plage, et les deux parents
## dans leurs transats. Un petit décor à part (tools/plage.py), filmé dans l'image du nuage.

const SIDE := Vector2(800, 400)
const PLAGE := preload("res://assets/models/plage.glb")

## Où est la tête de Mamie, à l'écran : trois petites bulles y descendent.
var _from := Vector2.ZERO
var _clock := 0.0
var _folk: Array[Node3D] = []
## Ce qui bouge dans le décor, par son nom dans plage.glb.
var _bits := {}
var _fish: Node3D


static func open(parent: Node, from: Vector2) -> Dream:
	var made := Dream.new()
	parent.add_child(made)
	made._from = from
	return made


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = SIDE
	position = Vector2((get_viewport_rect().size.x - SIDE.x) / 2.0, 4)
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
	if not Game.motion:
		return
	for i in 2:
		# Les palmes se balancent, le voilier roule et file, les nuages dérivent.
		_bits["Palme%d" % (i + 1)].rotation = Vector3(0.025 * sin(_clock * 1.1 + i), 0.05 * sin(_clock * 0.7 + i * 2.0), 0.035 * sin(_clock * 0.9 + i * 1.4))
	_bits.Voilier.rotation.z = 0.05 * sin(_clock * 1.2)
	_bits.Voilier.position.x = 4.5 + 0.6 * sin(_clock * 0.12)
	for i in 3:
		_bits["Nuage%d" % (i + 1)].position.x += delta * [0.10, 0.07, 0.08][i]
	# Un poisson saute, toutes les quatre secondes.
	var k := minf(fposmod(_clock, 4.0) / 1.1, 1.0)
	_fish.visible = k < 1.0
	_fish.position = Vector3(-1.55 + 1.5 * k, -0.25 + 4.2 * k * (1.0 - k), -7.0)
	_fish.rotation.z = lerpf(1.0, -1.0, k)
	for i in _folk.size():
		_folk[i].rotation.z = 0.025 * sin(_clock * [1.3, 1.1][i] + i)


func _shoot(view: SubViewport) -> void:
	var set_ := Node3D.new()
	view.add_child(set_)
	var beach: Node3D = PLAGE.instantiate()
	set_.add_child(beach)
	Toon.apply(beach)
	Toon.outline(beach, 3.0)
	for one in beach.get_children():
		_bits[String(one.name)] = one
	_bits.Voilier.position = Vector3(4.5, -0.05, -15.0)
	_bits.Voilier.scale = Vector3.ONE * 0.85
	for one: Array in [[Vector2(70, 60), Vector3(0, 0, -24), Vector3.ZERO, preload("res://shaders/lagon.gdshader")], [Vector2(90, 40), Vector3(0, 5, -40), Vector3(PI / 2.0, 0, 0), preload("res://shaders/azur.gdshader")]]:
		# La nappe de sable et d'eau, puis le ciel, debout derrière.
		var sheet := MeshInstance3D.new()
		sheet.mesh = PlaneMesh.new()
		sheet.mesh.size = one[0]
		sheet.mesh.center_offset = one[1] if one[2] == Vector3.ZERO else Vector3.ZERO
		sheet.position = Vector3.ZERO if one[2] == Vector3.ZERO else one[1]
		sheet.rotation = one[2]
		var paint := ShaderMaterial.new()
		paint.shader = one[3]
		paint.set_shader_parameter("motion", 1.0 if Game.motion else 0.0)
		sheet.material_override = paint
		set_.add_child(sheet)
	Props.label(set_, "Terminus", Vector3(-2.78, 1.315, 0.33), 0.27, Color("4a3228")).outline_size = 0
	_lounge("papa", _bits.Transat1)
	_lounge("maman", _bits.Transat2)
	_bits.Coco.hide()
	# Un crabe devant, et le poisson qui sautera.
	var crab := FishSprite.make("crabe", 0.42)
	set_.add_child(crab)
	crab.position = Vector3(2.15, 0.17, 2.0)
	_fish = FishSprite.make("poisson_arc_en_ciel", 0.8)
	set_.add_child(_fish)
	_fish.hide()
	var cam := Camera3D.new()
	view.add_child(cam)
	cam.fov = 32
	cam.look_at_from_position(Vector3(0.55, 2.35, 10.6), Vector3(0.55, 1.62, 0))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 28, 0)
	sun.light_color = Color("fff1d0")
	sun.light_energy = 0.7
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 24.0
	view.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("a9e2ec")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.5
	view.add_child(env)


## Quelqu'un dans son transat, une noix de coco à la patte.
func _lounge(who: String, seat: Node3D) -> void:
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
	var glass: Node3D = _bits.Coco.duplicate()
	one.add_child(glass)
	glass.position = Vector3(0.40, 0.86, -0.46)
	var hand := Node3D.new()
	glass.add_child(hand)
	hand.position = Vector3(0, -0.04, 0.04)
	Grip.give(one, null, hand)
