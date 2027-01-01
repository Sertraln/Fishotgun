class_name Plaza
extends Node3D
## La place du village, devant la boutique : le casino est au nord, l'arrêt de bus au sud : une esplanade ronde pavée
## (Trails.PAVED), sa fontaine à la carpe d'or, des bancs, des lampadaires et des fanions.
## Le bus de la scène de fin passe à l'est de la fontaine : rien de solide de ce côté-là.

const SPOT := Vector3(-23.0, 0, 4.5)
const RADIUS := 10.0
## Les bancs, à quatre bons pas de la vasque.
const BENCHES := 6.6
const STONE := Color("a9a4ad")
const PALE := Color("c4bec2")
const GOLD := Room.GOLD
const IRON := Color("3a3550")
const LEAF := Color("5fa04c")
## Lampadaires, en angle autour de la fontaine ; les fanions vont de l'un à l'autre, deux par deux.
const LAMPS := [2.35, 3.48, 5.85, 0.62]

## Le banc où une ouvrière viendra dormir (contes/soir.gd).
const NAP := 1.95

var world: Node3D
## L'eau qui coule, la carpe et ses trois gerbes, le panneau : la pièce de la mine les arrête (contes/soir.gd).
var _water := Node3D.new()
var _carp := Node3D.new()
var _wishes: Label3D


func plant(w: Node3D, decor: Node3D) -> void:
	world = w
	name = "Plaza"
	w.add_child(self)
	global_position = w._nearest_land(SPOT)
	_fountain()
	for a: float in [0.80, NAP, 2.95]:
		_bench(a, decor)
	for a: float in LAMPS:
		_lamp_post(_around(a, RADIUS - 0.8))
	_bunting(LAMPS[0], LAMPS[1])
	_bunting(LAMPS[2], LAMPS[3] + TAU)
	for a: float in [2.65, 3.2, 6.13, 0.3]:
		_flowers(_around(a, RADIUS - 1.0))
	# Entre la boutique et la place, là où les chemins se séparent.
	_signpost(Vector3(3.4, 0, -12.4))
	Props.batch(self, ["Battant", "Eau", "Carpe"])
	Props.batch(_water)


## Un point de la place : angle depuis l'est, dans le sens des aiguilles d'une montre vu du ciel.
func _around(a: float, reach: float) -> Vector3:
	return Vector3(cos(a), 0, sin(a)) * reach


func _stone(node: MeshInstance3D, color: Color) -> MeshInstance3D:
	node.material_override = Props.stone(color)
	return node


func _fountain() -> void:
	_water.name = "Eau"
	add_child(_water)
	_carp.name = "Carpe"
	add_child(_carp)
	Props.pillar(self, Vector3.ZERO, 1.95, 0.75)
	Props.pillar(self, Vector3.ZERO, 0.45, 3.4)
	_stone(Props.turned(self, [Vector2(2.35, 0), Vector2(2.35, 0.14), Vector2(1.95, 0.16), Vector2(1.9, 0.5), Vector2(2.05, 0.58), Vector2(2.05, 0.74), Vector2(1.7, 0.74), Vector2(1.66, 0.3)], Vector3.ZERO, STONE, 24), STONE)
	_pool(1.72, 0.56, Color("58b4dc"))
	_stone(Props.turned(self, [Vector2(0.62, 0.2), Vector2(0.44, 0.45), Vector2(0.30, 0.8), Vector2(0.27, 1.05), Vector2(0.40, 1.2), Vector2(0.95, 1.42), Vector2(1.16, 1.62), Vector2(1.16, 1.70), Vector2(1.02, 1.70), Vector2(0.92, 1.52)], Vector3.ZERO, PALE, 24), PALE)
	_pool(1.04, 1.64, Color("7cc9e8"))
	# Un filet d'or sous chaque lèvre, et huit goulottes d'où tombe l'eau.
	var metal := _gold(GOLD)
	for one: Array in [[2.07, 0.60, 0.07], [1.17, 1.58, 0.06], [0.46, 1.1, 0.06]]:
		Props.turned(self, [Vector2(one[0] - 0.04, one[1] - one[2]), Vector2(one[0] + 0.03, one[1]), Vector2(one[0] - 0.04, one[1] + one[2])], Vector3.ZERO, GOLD, 24).material_override = metal
	for i in 8:
		var a := TAU * i / 8.0 + 0.2
		var spout := Props.part(self, "ball", _around(a, 1.2) + Vector3.UP * 1.68, Vector3(0.22, 0.1, 0.18), GOLD)
		spout.rotation.y = -a
		spout.material_override = metal
		_stream([_around(a, 1.22) + Vector3.UP * 1.70, _around(a, 1.38) + Vector3.UP * 1.62, _around(a, 1.48) + Vector3.UP * 1.25, _around(a, 1.54) + Vector3.UP * 0.55], 0.055, _water)
	# La carpe d'or (tools/fontaine.py), la queue dans l'eau de la vasque ; de sa bouche, l'eau retombe en gerbe.
	var carp: Node3D = preload("res://assets/models/carpe_fontaine.glb").instantiate()
	_carp.add_child(carp)
	carp.position = Vector3(-0.04, 1.44, 0)
	carp.rotation.y = -0.28
	carp.scale = Vector3.ONE * 1.22
	Toon.apply(carp)
	for one: MeshInstance3D in carp.find_children("*", "MeshInstance3D", true, false):
		for i in one.mesh.get_surface_count():
			var tint: Color = (one.mesh.surface_get_material(i) as BaseMaterial3D).albedo_color
			if tint.r > tint.b * 1.5 and tint.r > 0.3:
				one.set_surface_override_material(i, _gold(tint))
	Toon.outline(carp)
	for one: MeshInstance3D in carp.find_children("*", "MeshInstance3D", true, false):
		for i in one.mesh.get_surface_count():
			var paint := one.get_surface_override_material(i)
			if paint.next_pass == null:
				paint.next_pass = Toon.line()
	var mouth := carp.transform * Vector3(0.46, 2.19, 0)
	# Trois arcs qui passent de part et d'autre de la queue.
	for one: Array in [[-0.42, 1.52, 0.55], [0.95, 1.52, 0.55], [0.28, 1.62, 1.0]]:
		var land := _around(one[0], one[1]) + Vector3.UP * 0.55
		var arc := []
		for k in 9:
			var t := k / 8.0
			arc.append(mouth.lerp(land, t) + Vector3.UP * (3.4 + one[2]) * t * (1.0 - t))
		_stream(arc, 0.065, _carp)
	# De petites étoiles sur l'or.
	var shine := FishModel._glints(2, Vector3(1.0, 2.2, 0.7))
	_carp.add_child(shine)
	shine.position = carp.transform * Vector3(0, 1.2, 0)
	Props.lamp(self, Vector3(0.4, 3.0, 2.4), Color("ffe2a0"), 4.5, 0.7)
	var plaque := Vector3(0, 0.42, 2.04)
	Props.part(self, "box", plaque, Vector3(1.1, 0.42, 0.1), GOLD).rotation.x = -0.12
	Props.part(self, "box", plaque + Vector3(0, 0, 0.03), Vector3(0.98, 0.32, 0.08), Color("5b3a1c")).rotation.x = -0.12
	Props.label(self, "LA FONTAINE", plaque + Vector3(0, 0.0, 0.1), 0.115, GOLD).outline_size = 0
	# Le panneau des vœux, planté devant.
	var post := Vector3(1.75, 0, 2.35)
	Props.part(self, "drum", post + Vector3.UP * 0.55, Vector3(0.10, 1.1, 0.10), Color("8a5a38")).material_override = Props.wood(Color("8a5a38"))
	Props.part(self, "box", post + Vector3(0, 1.15, 0), Vector3(1.0, 0.62, 0.09), Color("c78d55")).material_override = Props.wood(Color("c78d55"))
	_wishes = Props.label(self, "", post + Vector3(0, 1.24, 0.055), 0.24, Color("fff4d6"))
	Props.label(self, "VŒUX", post + Vector3(0, 0.99, 0.055), 0.14, Color("ffe08a"))
	count("9 999")
	var read := Interactable.new()
	read.name = "Plaque"
	read.prompt = "[E]   Lire la plaque"
	read.radius = 1.3
	add_child(read)
	read.position = plaque + Vector3(0, 0.3, 0.9)
	read.interacted.connect(func(_by): Dialogue.say("La fontaine", Textes.lines("place.fontaine")))


func count(copy: String) -> void:
	_wishes.text = copy


func sign_at() -> Vector3:
	return _wishes.global_position


## Sa tête, tournée de tant ; « paid » : le dix millième vœu est payé.
func look(turn: float, paid: bool) -> void:
	if not paid:
		_carp.rotation.y = turn
		return
	dry()
	count("10 000")


func dry() -> void:
	_water.hide()
	for one in _carp.get_children().filter(func(it): return it is MeshInstance3D):
		one.hide()


## Elle finit de se tourner, droit vers ce point.
func stare(at: Vector3) -> void:
	var to := at - global_position
	var turn := atan2(-to.z, to.x) + 0.28
	var spin := create_tween()
	spin.tween_property(_carp, "rotation:y", _carp.rotation.y + wrapf(turn - _carp.rotation.y, -PI, PI), 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await spin.finished


static func _gold(tint: Color) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/gold.gdshader")
	paint.set_shader_parameter("albedo_col", tint)
	return paint


## Un rond d'eau et ses deux ondes claires.
func _pool(radius: float, high: float, color: Color) -> void:
	Props.turned(self, [Vector2(radius, high), Vector2(0, high)], Vector3.ZERO, Color.WHITE, 24).material_override = Props.material(color, true)
	for r: float in [0.9, 0.55]:
		Props.turned(self, [Vector2(radius * r, high + 0.008), Vector2(radius * r - 0.06, high + 0.008)], Vector3.ZERO, Color.WHITE, 24).material_override = Props.material(color.lightened(0.45), true)


## Un filet d'eau qui passe par tous ces points (shaders/filet.gdshader).
func _stream(points: Array, thick: float, of: Node3D) -> void:
	var line := Curve3D.new()
	for i in points.size():
		var side: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
		line.add_point(points[i], -side, side)
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 14
	for i in rows + 1:
		var t := float(i) / rows
		var pose := line.sample_baked_with_rotation(t * line.get_baked_length())
		for k in 7:
			var a := TAU * k / 6.0
			var out := pose.basis.x * cos(a) + pose.basis.y * sin(a)
			made.set_normal(out)
			made.set_uv(Vector2(k / 6.0, t))
			made.add_vertex(pose.origin + out * thick * (1.0 + 0.5 * t))
	for i in rows:
		for k in 6:
			var c := i * 7 + k
			for corner: int in [c, c + 1, c + 8, c, c + 8, c + 7]:
				made.add_index(corner)
	var water := MeshInstance3D.new()
	water.mesh = made.commit()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/filet.gdshader")
	paint.set_shader_parameter("length_m", line.get_baked_length())
	water.material_override = paint
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.extra_cull_margin = 4.0
	of.add_child(water)
	# Là où il tombe, deux ronds clairs, les mêmes que ceux du bassin.
	var land: Vector3 = points[-1]
	for r: float in [thick * 2.0, thick * 3.6]:
		Props.turned(of, [Vector2(r, 0), Vector2(r - 0.03, 0)], Vector3(land.x, 0.575, land.z), Color.WHITE, 14).material_override = Props.material(Color("d9f3ff"), true)


## Banc de bois tourné vers la fontaine.
func _bench(a: float, decor: Node3D) -> void:
	var bench := Node3D.new()
	add_child(bench)
	bench.position = _around(a, BENCHES)
	bench.rotation.y = -a + PI / 2.0
	Props.solid(bench, Vector3(0, 0.3, 0), Vector3(1.9, 0.6, 0.7))
	for z: float in [-0.2, 0.02, 0.24]:
		Props.part(bench, "box", Vector3(0, 0.46, z), Vector3(1.9, 0.08, 0.19), Color("c78d55")).material_override = Props.wood(Color("c78d55"))
	for y: float in [0.76, 0.98]:
		Props.part(bench, "box", Vector3(0, y, 0.38 + (y - 0.7) * 0.2), Vector3(1.9, 0.17, 0.07), Color("c78d55")).material_override = Props.wood(Color("c78d55"))
	for s: float in [-1.0, 1.0]:
		Props.root(bench, [Vector3(0.78 * s, 0.0, -0.26), Vector3(0.78 * s, 0.42, -0.22), Vector3(0.78 * s, 0.44, 0.3), Vector3(0.78 * s, 1.1, 0.48)], 0.09, 0.07, IRON)
		Props.root(bench, [Vector3(0.78 * s, 0.0, 0.4), Vector3(0.78 * s, 0.42, 0.28)], 0.09, 0.08, IRON)
	var shadow := Toon.blob_shadow(2.2)
	shadow.position.y = 0.04
	bench.add_child(shadow)
	decor._seat(bench, Vector3(0, 0.5, 0), Vector3.FORWARD, 1.1)


func _lamp_post(at: Vector3) -> void:
	Props.pillar(self, at, 0.2, 3.0)
	Props.turned(self, [Vector2(0.3, 0), Vector2(0.3, 0.12), Vector2(0.16, 0.3), Vector2(0.08, 0.5), Vector2(0.07, 2.75), Vector2(0.16, 2.85), Vector2(0.05, 2.95)], at, IRON, 12)
	Props.part(self, "ball", at + Vector3.UP * 3.16, Vector3(0.44, 0.5, 0.44), Color("ffe09a"), true)
	Props.turned(self, [Vector2(0.34, 3.36), Vector2(0.3, 3.44), Vector2(0.08, 3.58), Vector2(0.06, 3.7), Vector2(0, 3.74)], at, IRON, 12)
	Props.lamp(self, at + Vector3.UP * 2.7, Color("ffca7a"), 6.0, 1.0)
	var pool := Props.glow(8.5, 0.55, Color("ffb45e"), 0.0)
	add_child(pool)
	pool.position = at + Vector3.UP * 0.1


func _bunting(from: float, to: float) -> void:
	var a := _around(from, RADIUS - 0.8) + Vector3.UP * 2.9
	var b := _around(to, RADIUS - 0.8) + Vector3.UP * 2.9
	var rope := PackedVector3Array()
	for i in 7:
		var t := i / 6.0
		rope.append(a.lerp(b, t) + Vector3.DOWN * 0.75 * sin(t * PI))
	Props.root(self, rope, 0.035, 0.035, Color("fff0d2"))
	var flat := atan2(-(b.z - a.z), b.x - a.x)
	for i in 13:
		var t := (i + 0.5) / 13.0
		var flag := Props.part(self, "box", a.lerp(b, t) + Vector3.DOWN * (0.75 * sin(t * PI) + 0.17), Vector3(0.24, 0.24, 0.025), Den.KIDS[i % 4][1])
		flag.rotation = Vector3(0, flat, PI / 4.0)


## Un tonneau scié, débordant de fleurs.
func _flowers(at: Vector3) -> void:
	Props.pillar(self, at, 0.55, 0.8)
	Props.turned(self, [Vector2(0.5, 0), Vector2(0.6, 0.28), Vector2(0.56, 0.52), Vector2(0.46, 0.52)], at, Color("9a6238"), 16).material_override = Props.wood(Color("9a6238"))
	Props.part(self, "drum", at + Vector3.UP * 0.3, Vector3(1.23, 0.08, 1.23), IRON)
	var bush := Props.part(self, "ball", at + Vector3.UP * 0.55, Vector3(1.1, 0.62, 1.1), LEAF)
	bush.material_override = Props.stone(LEAF)
	for i in 9:
		var a := i * 2.4
		var r := 0.16 + 0.036 * i
		var bloom := at + Vector3(cos(a) * r, 0.86 - r * 0.42, sin(a) * r)
		Props.part(self, "ball", bloom, Vector3(0.2, 0.14, 0.2), [Color("f79ab4"), Color("fff4d6"), Color("ffd35e"), Color("e8692c")][i % 4])
		Props.part(self, "ball", bloom + Vector3.UP * 0.05, Vector3.ONE * 0.08, Color("fff0a8") if i % 4 != 1 else Color("e39a34"))


## Une flèche par endroit, la pointe vers le vrai chemin : le village en haut, puis la grande porte de chaque zone.
## Chaque planche est taillée à la mesure de son mot, écrit des deux côtés.
func _signpost(at: Vector3) -> void:
	# Deux panneaux voisins ne partent pas du même côté : de près, l'un cacherait l'autre.
	var names := {Pays.VOLCAN: "Volcan", Pays.RUCHE: "La Ruche", Pays.GLACE: "Banquise", Pays.DESERT: "Le Désert", Pays.MINE: "La Mine"}
	var ways := [["Boutique", world.SHOP_POS, Color("c78d55")], ["Casino", world.CASINO_POS, Color("8a5fb8")], ["Terriers", Burrow.SPOT, Color("c65a3c")]]
	for zone: int in names:
		var gate := Pays.GATES[Pays.GATES.find_custom(func(one): return int(one.z) - 1 == zone)]
		ways.append([names[zone], Vector3(gate.x, 0, gate.y), {Pays.VOLCAN: Color("6b4a52"), Pays.GLACE: Color("5b9fc9"), Pays.RUCHE: Color("d99a2e"), Pays.DESERT: Color("c97a3e"), Pays.MINE: Color("6f7488")}[zone]])
	var tall := 1.25 + 0.37 * ways.size()
	Props.pillar(self, at, 0.18, 2.4)
	Props.part(self, "drum", at + Vector3.UP * tall * 0.5, Vector3(0.2, tall, 0.2), Color("8a5a38")).material_override = Props.wood(Color("8a5a38"))
	Props.part(self, "ball", at + Vector3.UP * (tall + 0.08), Vector3.ONE * 0.28, GOLD)
	var font := preload("res://assets/font/FishoFont.ttf")
	for i in ways.size():
		var arm := Node3D.new()
		add_child(arm)
		arm.position = at + Vector3.UP * (tall - 0.26 - 0.37 * i)
		var to: Vector3 = ways[i][1] - to_global(at)
		arm.rotation.y = atan2(-to.z, to.x)
		var wide := font.get_string_size(ways[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x * 0.25 / 64.0
		var plank := wide + 0.24
		var wood := Props.wood(ways[i][2])
		Props.part(arm, "box", Vector3(0.09 + plank * 0.5, 0, 0), Vector3(plank, 0.33, 0.10), ways[i][2]).material_override = wood
		Props.part(arm, "box", Vector3(0.09 + plank, 0, 0), Vector3(0.234, 0.234, 0.098), ways[i][2]).material_override = wood
		arm.get_child(-1).rotation.z = PI / 4.0
		for side: float in [-1.0, 1.0]:
			var word := Props.label(arm, ways[i][0], Vector3(0.12 + plank * 0.5, 0.0, 0.056 * side), 0.25, Color("fff4d6"))
			word.rotation.y = 0.0 if side > 0.0 else PI
			word.double_sided = false
			word.outline_size = 0
