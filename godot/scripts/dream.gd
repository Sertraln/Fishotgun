class_name Dream
extends Control
## Ce que Mamie imagine du Terminus, dans un nuage au-dessus d'elle : un coin de rive comme ceux d'ici, le FishoBus
## garé, le panneau de l'arrêt, et les deux parents dans leurs transats. Tout est posé dans le vrai monde, au bord
## du Lac des Pins, et filmé de là-bas à travers le même filtre pixel que le jeu.

const SIDE := Vector2(800, 400)
const PLAGE := preload("res://assets/models/plage.glb")
const BUS := preload("res://scripts/fishobus.gd")
## La rive filmée, et d'où : le soleil du matin dans le dos, le lac et ses sapins au fond.
const SHORE := Vector3(-31.1, 0.28, 66.8)
const TOWARD := 1.047

## Où est la tête de Mamie, à l'écran : trois petites bulles y descendent.
var _from := Vector2.ZERO
var _clock := 0.0
var _folk: Array[Node3D] = []
var _world: Node3D
## Tout ce qu'on pose sur la rive, dans le monde : part avec le rêve.
var _set: Node3D
var _fish: Node3D
var _view: SubViewport


static func open(parent: Node, from: Vector2, world: Node3D) -> Dream:
	var made := Dream.new()
	made._world = world
	made._from = from
	parent.add_child(made)
	return made


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = SIDE
	position = Vector2((get_viewport_rect().size.x - SIDE.x) / 2.0, 4)
	_view = SubViewport.new()
	# Autant de pixels qu'à l'écran : ceux du filtre ont la même taille que dans le reste de l'image.
	_view.size = SIDE * get_viewport().get_screen_transform().get_scale().x
	add_child(_view)
	_settle()
	var cam := Camera3D.new()
	cam.fov = 30
	_view.add_child(cam)
	cam.global_transform = _set.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.5, 2.35, 9.6)).looking_at(Vector3(0.5, 1.55, 0))
	DSScreen.cover(_view)
	var image := TextureRect.new()
	image.texture = _view.get_texture()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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


func _exit_tree() -> void:
	_set.queue_free()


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
	# Un poisson saute, toutes les quatre secondes.
	var k := minf(fposmod(_clock, 4.0) / 1.1, 1.0)
	_fish.visible = k < 1.0
	_fish.position = Vector3(2.6 + 1.7 * k, -0.35 + 5.0 * k * (1.0 - k), -5.0)
	_fish.rotation.z = lerpf(1.0, -1.0, k)
	for i in _folk.size():
		_folk[i].rotation.z = 0.025 * sin(_clock * [1.3, 1.1][i] + i)


func _settle() -> void:
	_set = Node3D.new()
	_world.add_child(_set)
	_set.position = SHORE
	_set.rotation.y = TOWARD
	var beach: Node3D = PLAGE.instantiate()
	Toon.apply(beach)
	Toon.outline(beach)
	for one: Array in [["Transat1", Vector3(0.75, 0, 0.1), PI - 0.24], ["Transat2", Vector3(2.55, 0, 0.1), PI + 0.24], ["Parasol", Vector3(0.82, 0, 0.2), 0.0], ["Valises", Vector3(2.12, 0, 0.75), 0.0], ["Coco", Vector3.ZERO, 0.0]]:
		var bit := beach.get_node(one[0]) as Node3D
		bit.owner = null
		bit.reparent(_set, false)
		bit.position = one[1]
		bit.rotation.y = one[2]
	beach.free()
	_lounge("papa", _set.get_node("Transat1"))
	_lounge("maman", _set.get_node("Transat2"))
	_set.get_node("Coco").hide()
	var bus := BUS.new()
	bus.world = _world
	_set.add_child(bus)
	bus.position = Vector3(-3.35, BUS.RIDE, -1.5)
	bus.rotation.y = -0.62
	var post := BusStop.post(_set, "")
	post.position = Vector3(3.98, 0, -0.5)
	post.scale = Vector3.ONE * 0.62
	Props.part(_set, "box", post.position + Vector3(0, 1.62, 0.10), Vector3(1.62, 0.52, 0.07), Color.WHITE).material_override = Props.wood(Color("f3dcae"))
	Props.label(_set, "Terminus", post.position + Vector3(0, 1.62, 0.15), 0.33, Color("4a3228")).outline_size = 0
	# Dans le terrier, le soleil du dehors est en veilleuse : une lampe à sa place, du même côté.
	var sun := Props.lamp(_set, Vector3(-3.0, 6.5, 8.0), Color("fff3dc"), 22.0, 2.2)
	sun.omni_attenuation = 0.3
	_fish = FishSprite.make("poisson_arc_en_ciel", 0.9)
	_set.add_child(_fish)
	_fish.hide()
	for one: Array in [[Vector3(0.75, 0.04, 0.1), 1.7], [Vector3(2.55, 0.04, 0.1), 1.7], [Vector3(-3.35, 0.04, -1.5), 4.0]]:
		var blob := Toon.blob_shadow(one[1])
		_set.add_child(blob)
		blob.position = one[0]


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
	var glass: Node3D = _set.get_node("Coco").duplicate()
	one.add_child(glass)
	glass.position = Vector3(0.40, 0.86, -0.46)
	var hand := Node3D.new()
	glass.add_child(hand)
	hand.position = Vector3(0, -0.04, 0.04)
	Grip.give(one, null, hand)
