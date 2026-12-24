class_name Stew
extends Node3D
## La marmite de Mamie : la soupe bout, les légumes flottent, la brume traîne au-dessus.
## stir() : un tour de louche, et tout ce qui flotte suit. Posée par son fond.

const LEVEL := 0.53
const ENAMEL := Color("c9462f")
const CREAM := Color("fff0d2")
const IRON := Color("3a343e")
const WOOD := Color("c78d55")

## Ce qui flotte : [objet, rayon, angle, grain de hasard].
var _bits: Array[Array] = []
var _bubbles: Array[MeshInstance3D] = []
var _ladle: Node3D
var _soup: ShaderMaterial
var _clock := 0.0
var _turn := 0.0
var _spin := 0.0


func _ready() -> void:
	Props.turned(self, [Vector2(0, 0), Vector2(0.42, 0), Vector2(0.49, 0.05), Vector2(0.53, 0.16), Vector2(0.54, 0.34), Vector2(0.53, 0.58), Vector2(0.5, 0.58), Vector2(0.5, 0.3)], Vector3.ZERO, ENAMEL)
	Props.turned(self, [Vector2(0.52, 0.55), Vector2(0.575, 0.57), Vector2(0.585, 0.61), Vector2(0.56, 0.645), Vector2(0.51, 0.64), Vector2(0.495, 0.56)], Vector3.ZERO, CREAM)
	Props.turned(self, [Vector2(0.43, 0.012), Vector2(0.498, 0.055), Vector2(0.52, 0.11), Vector2(0.51, 0.115)], Vector3.ZERO, IRON)
	# Une frise de pois blancs sur l'émail.
	for i in 14:
		var a := TAU * i / 14.0
		Props.part(self, "ball", Vector3(cos(a), 0, sin(a)) * 0.528 + Vector3.UP * 0.34, Vector3.ONE * 0.065, CREAM)
	for s: float in [-1.0, 1.0]:
		Props.root(self, [Vector3(-0.15, 0.44, 0.51 * s), Vector3(-0.13, 0.47, 0.64 * s), Vector3(0, 0.49, 0.68 * s), Vector3(0.13, 0.47, 0.64 * s), Vector3(0.15, 0.44, 0.51 * s)], 0.06, 0.06, IRON)
	_soup = surface(self, 0.505, LEVEL)
	_ingredients()
	_ladle = Node3D.new()
	add_child(_ladle)
	Props.root(_ladle, [Vector3(0.24, 0.36, 0), Vector3(0.40, 0.68, 0), Vector3(0.56, 1.02, 0), Vector3(0.66, 1.2, 0)], 0.05, 0.075, WOOD)
	Props.part(_ladle, "ball", Vector3(0.67, 1.22, 0), Vector3.ONE * 0.1, WOOD)
	for i in 11:
		_bubbles.append(Props.part(self, "ball", Vector3.ZERO, Vector3.ONE * 0.1, Color("ffc066"), true))
	# Une nappe qui rampe sur la soupe, et des volutes qui montent.
	Don.puffs(self, 9, Color(1, 0.95, 0.86, 0.24), {"period": 5.0, "rise": 0.34, "drift": 0.3, "sizes": Vector2(0.3, 0.62)}, Vector3(0.24, 0, 0.24)).position.y = LEVEL + 0.08
	Don.puffs(self, 10, Color(1, 0.97, 0.92, 0.3), {"period": 4.4, "rise": 1.75, "drift": 0.16, "sizes": Vector2(0.18, 0.74), "wind": Vector2(0.2, 0.12)}, Vector3(0.2, 0, 0.2)).position.y = LEVEL + 0.16


## Un disque de soupe de ce rayon, à cette hauteur.
static func surface(parent: Node3D, radius: float, high: float, cold := false) -> ShaderMaterial:
	var disc := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	disc.mesh = plane
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/soup.gdshader")
	paint.set_shader_parameter("cold", 1.0 if cold else 0.0)
	paint.set_shader_parameter("grain", 64.0 if not cold else 26.0)
	disc.material_override = paint
	disc.position.y = high
	parent.add_child(disc)
	return paint


static func carrot(parent: Node3D, wide := 0.17) -> Node3D:
	var made := Node3D.new()
	parent.add_child(made)
	Props.part(made, "drum", Vector3.ZERO, Vector3(wide, 0.05, wide), Color("e88a1f"))
	Props.part(made, "drum", Vector3.UP * 0.003, Vector3(wide * 0.82, 0.05, wide * 0.82), Color("ffa733"))
	Props.part(made, "drum", Vector3.UP * 0.006, Vector3(wide * 0.44, 0.05, wide * 0.44), Color("ffc65a"))
	return made


func _ingredients() -> void:
	for i in 13:
		var outer := i < 9
		var made: Node3D
		match i % 5 if outer else i - 9:
			0, 2: made = carrot(self, 0.17 if outer else 0.2)
			1:
				made = Node3D.new()
				for ring: Array in [[0.17, "6f9f45"], [0.135, "dcecae"], [0.085, "9cc463"], [0.045, "eef6cd"]]:
					Props.part(made, "drum", Vector3.UP * (0.17 - ring[0]) * 0.1, Vector3(ring[0], 0.06, ring[0]), Color(ring[1]))
			3:
				made = Node3D.new()
				Props.part(made, "box", Vector3.ZERO, Vector3(0.13, 0.1, 0.12), Color("f7dd8f"))
				Props.part(made, "box", Vector3(0.02, 0.012, 0), Vector3(0.09, 0.1, 0.08), Color("ffeeb4"))
			_:
				made = Node3D.new()
				for k in 3:
					Props.part(made, "ball", Vector3(0.06 * cos(k * 2.1), 0, 0.06 * sin(k * 2.1)), Vector3.ONE * 0.075, Color("7fb648"))
		if not made.get_parent():
			add_child(made)
		# La louche tient dans l'angle 0 : personne ne s'y met.
		_bits.append([made, 0.385 if outer else 0.17, (i + 0.8) * TAU / 9.6 if outer else (i - 8.6) * TAU / 4.8, i * 1.7])
	for i in 7:
		var leaf := Node3D.new()
		add_child(leaf)
		for s: float in [-1.0, 1.0]:
			Props.part(leaf, "ball", Vector3(0.026 * s, 0.012, 0), Vector3(0.055, 0.02, 0.034), Color("4f8f3c")).rotation.y = 0.5 * s
		_bits.append([leaf, 0.27 + 0.02 * (i % 2), (i + 0.7) * TAU / 7.6, i * 2.3])


func stir() -> void:
	Music.foley("bouillon", -7.0)
	var tw := create_tween()
	tw.tween_property(self, "_spin", 2.7, 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(1.6)
	tw.tween_property(self, "_spin", 0.0, 2.6).set_trans(Tween.TRANS_SINE)


func _process(delta: float) -> void:
	if not Game.motion:
		delta = 0.0
	_clock += delta
	_turn += _spin * delta
	_soup.set_shader_parameter("turn", _turn)
	_ladle.rotation = Vector3(0.05 * _spin * sin(_clock * 5.0), -_turn, 0)
	for one in _bits:
		var luck: float = one[3]
		# Au repos ils se dandinent ; sous la louche ils suivent le tourbillon et roulent.
		var a: float = one[2] + _turn + 0.09 * sin(_clock * 0.8 + luck)
		var r: float = one[1] + 0.012 * sin(_clock * 1.1 + luck * 2.0)
		var roll := 0.10 + 0.09 * _spin
		one[0].position = Vector3(cos(a) * r, LEVEL + 0.012 + (0.010 + 0.006 * _spin) * sin(_clock * 3.1 + luck), sin(a) * r)
		one[0].rotation = Vector3(roll * sin(_clock * 2.3 + luck), luck - _turn * 1.6, roll * cos(_clock * 2.7 + luck))
	for i in _bubbles.size():
		var beat := _clock * (0.75 + 0.05 * i) + i * 0.37
		var k := fmod(beat, 1.0)
		var place := floorf(beat) * 2.4 + i * 1.9
		var far := 0.08 + 0.38 * fposmod(sin(place * 7.7) * 91.3, 1.0)
		_bubbles[i].position = Vector3(cos(place) * far, LEVEL + 0.004, sin(place) * far)
		# Elle gonfle, tremble, et crève d'un coup.
		_bubbles[i].scale = Vector3.ONE * (0.03 + (0.09 + 0.02 * (i % 3)) * smoothstep(0.0, 0.7, k)) if k < 0.82 else Vector3.ONE * 0.001
