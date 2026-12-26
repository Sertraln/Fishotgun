class_name CasinoBuilding
extends Interactable
## Le casino : un haut-de-forme pour toit, deux fenêtres en roulette, des nageoires aux angles. De quoi
## rappeler son gérant sans faire son portrait. Mêmes étoffes qu'à l'intérieur (room.gd).
## La tour de droite est le Bureau : le soir, on y voit passer quelqu'un.

## Où il est posé dans le village.
const SPOT := Vector3(-12, 0, -33)

const QUILT := Color("7a47ab")
const PURPLE := Color("5d3580")
const ORANGE := Color("e8692c")
const GOLD := Room.GOLD
const PLUM := Room.PLUM
const IVORY := Color("fff2d8")
const TOWER := Vector3(6.35, 0, -2.3)
var bulbs: Array[MeshInstance3D] = []
var pulse := 0.0
var step := -1
## Battants de la porte, montés sur leurs gonds (gauche, droite).
var doors: Array[Node3D] = []
var _pane: ShaderMaterial
## Faux quand on voit le Don ailleurs : il ne peut pas être aussi derrière son carreau.
var haunted := true

func _ready() -> void:
	prompt = "[E]   Entrer"
	radius = 3.45
	super._ready()
	# Le centre de l'interaction est la porte, la salle se prolonge derrière.
	get_child(0).position.z = 1.65
	Props.solid(self, Vector3(0, 2, -2.72), Vector3(9.7, 4.2, 5.4))
	_walls()
	_doors()
	_awning()
	_windows()
	_hat()
	_office()
	_front()
	# Tout ce qui ne bouge pas s'affiche en un lot ; restent les battants et les ampoules, qui clignotent.
	var keep: Array[String] = []
	for one: Node3D in doors + bulbs:
		keep.append(String(one.name))
	Props.batch(self, keep)
	# Les ampoules clignotent par quarts : quatre guirlandes suffisent.
	var strings: Array[MeshInstance3D] = []
	for k in 4:
		var some := range(k, bulbs.size(), 4).map(func(i): return [bulbs[i].mesh, global_transform.affine_inverse() * bulbs[i].global_transform, Color.WHITE])
		strings.append(Props.fused(some, null, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
	for one in bulbs:
		one.queue_free()
	bulbs = strings
	for one in bulbs:
		add_child(one)


func _walls() -> void:
	Props.part(self, "box", Vector3(0, 2.0, -2.75), Vector3(9.6, 4.0, 5.4), PLUM)
	Props.part(self, "box", Vector3(0, 5.2, -2.6), Vector3(7.7, 2.6, 4.6), PLUM)
	for s: float in [-1.0, 1.0]:
		Room.panel(self, Vector3(2.95 * s, 2.2, -0.03), Vector2(3.7, 3.5), Vector3.ZERO, "capiton", QUILT, 1.45)
		Room.panel(self, Vector3(4.82 * s, 2.2, -2.75), Vector2(5.4, 3.5), Vector3(0, PI / 2 * s, 0), "capiton", QUILT, 1.45)
		Room.panel(self, Vector3(3.87 * s, 5.2, -2.6), Vector2(4.6, 2.4), Vector3(0, PI / 2 * s, 0), "capiton", QUILT, 1.45)
		# Colonnes violettes à bagues d'or, comme celles du salon privé.
		var foot := Vector3(4.8 * s, 0, 0.0)
		Props.pillar(self, foot, 0.42, 4.2)
		Props.turned(self, [Vector2(0.52, 0), Vector2(0.52, 0.3), Vector2(0.4, 0.42), Vector2(0.34, 0.6), Vector2(0.32, 3.4), Vector2(0.4, 3.6), Vector2(0.52, 3.75), Vector2(0.52, 4.05), Vector2(0, 4.05)], foot, PURPLE)
		for y: float in [0.46, 3.62]:
			Props.part(self, "drum", foot + Vector3.UP * y, Vector3(0.86, 0.14, 0.86), GOLD, true)
		bulbs.append(Props.part(self, "ball", foot + Vector3.UP * 4.35, Vector3.ONE * 0.62, GOLD, true))
	Room.panel(self, Vector3(0, 5.25, -0.28), Vector2(7.7, 2.5), Vector3.ZERO, "capiton", QUILT, 1.45)
	# Soubassement prune, plinthe et corniches dorées.
	Props.part(self, "box", Vector3(0, 0.25, -2.7), Vector3(9.9, 0.5, 5.6), Color("3c2130"))
	for one: Array in [[0.54, 9.9, 5.6, -2.7], [4.02, 9.95, 5.7, -2.7], [6.45, 8.0, 4.8, -2.6]]:
		Props.part(self, "box", Vector3(0, one[0], one[3]), Vector3(one[1], 0.16, one[2]), GOLD)
	# Deux affiches encadrées : ce qui se joue dedans.
	for one: Array in [[-3.45, "ROULETTE", 4], [3.45, "COURSES", 0]]:
		var at := Vector3(one[0], 2.05, 0.02)
		Props.part(self, "box", at, Vector3(1.5, 2.1, 0.12), GOLD)
		Props.part(self, "box", at + Vector3(0, 0, 0.05), Vector3(1.3, 1.9, 0.08), IVORY)
		Props.part(self, "box", at + Vector3(0, 0.12, 0.06), Vector3(1.14, 1.2, 0.08), ORANGE if one[2] else Color("3f7fa8"))
		Props.part(self, "drum", at + Vector3(0, 0.12, 0.08), Vector3(0.98, 0.1, 0.98), Color("ffd98a")).rotation.x = PI / 2
		var star := Sprite3D.new()
		star.texture = load(FishDB.image_path(one[2]))
		star.pixel_size = 1.02 / star.texture.get_width()
		star.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		star.position = at + Vector3(0, 0.12, 0.16)
		star.rotation.z = 0.2 * signf(one[0])
		add_child(star)
		CurveFollow.attach(star)
		var title := Props.label(self, one[1], at + Vector3(0, -0.72, 0.13), 0.19, PLUM)
		title.outline_size = 0
		# Sa petite lampe.
		Props.part(self, "drum", at + Vector3(0, 1.24, 0.24), Vector3(0.14, 0.9, 0.14), GOLD, true).rotation.z = PI / 2


func _doors() -> void:
	for side: float in [-1.0, 1.0]:
		# Battant monté sur un gond côté extérieur, pour pouvoir s'ouvrir vers la rue.
		var hinge := Node3D.new()
		add_child(hinge)
		hinge.position = Vector3(1.41 * side, 0, 0.07)
		Props.part(hinge, "box", Vector3(-0.69 * side, 1.47, 0), Vector3(1.38, 2.85, 0.13), Color("3c2130"))
		for y: float in [0.82, 2.08]:
			Props.part(hinge, "box", Vector3(-0.69 * side, y, 0.06), Vector3(1.04, 1.08, 0.04), GOLD)
			Props.part(hinge, "box", Vector3(-0.69 * side, y, 0.07), Vector3(0.94, 0.98, 0.05), Color("7c2f63"))
			Props.part(hinge, "box", Vector3(-0.69 * side, y, 0.09), Vector3(0.34, 0.34, 0.04), GOLD, true).rotation.z = PI / 4
		Props.part(hinge, "ball", Vector3(-1.22 * side, 1.45, 0.16), Vector3.ONE * 0.2, GOLD, true)
		doors.append(hinge)
		# Le chambranle.
		Props.part(self, "box", Vector3(1.55 * side, 1.55, 0.08), Vector3(0.24, 3.1, 0.3), GOLD)
	Props.part(self, "box", Vector3(0, 3.02, 0.08), Vector3(3.34, 0.24, 0.3), GOLD)
	# Derrière les battants, le noir du couloir.
	Props.part(self, "box", Vector3(0, 1.47, 0), Vector3(2.76, 2.85, 0.006), Color.BLACK, true)


## L'auvent : un drapé en festons, à glands dorés.
func _awning() -> void:
	Props.part(self, "box", Vector3(0, 3.62, 1.0), Vector3(4.9, 0.62, 2.3), PURPLE)
	Props.part(self, "box", Vector3(0, 3.96, 1.0), Vector3(5.06, 0.12, 2.42), GOLD, true)
	for i in 7:
		var x := -2.1 + 0.7 * i
		Props.part(self, "ball", Vector3(x, 3.42, 2.16), Vector3(0.78, 0.72, 0.22), PURPLE if i % 2 else Room.VELVET)
		if i:
			Props.part(self, "ball", Vector3(x - 0.35, 3.24, 2.24), Vector3(0.11, 0.3, 0.11), GOLD, true)
	for i in 15:
		bulbs.append(Props.part(self, "ball", Vector3(-2.38 + 0.34 * i, 3.97, 2.22), Vector3.ONE * 0.2, GOLD, true))
	for s: float in [-1.0, 1.0]:
		for i in 3:
			Props.part(self, "ball", Vector3(2.46 * s, 3.42, 0.3 + 0.7 * i), Vector3(0.22, 0.72, 0.78), PURPLE if i % 2 else Room.VELVET)
	Props.lamp(self, Vector3(0, 2.9, 1.9), Color("ffb55e"), 6.0, 2.0)


## Une forme plate découpée dans une feuille, posée face à la rue.
func _cut(points: PackedVector2Array, at: Vector3, color: Color, neon := false) -> void:
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	made.set_normal(Vector3.BACK)
	var order := Geometry2D.triangulate_polygon(points)
	order.reverse()
	for i in order:
		made.add_vertex(Vector3(points[i].x, points[i].y, 0))
	var view := MeshInstance3D.new()
	view.mesh = made.commit()
	view.material_override = Props.material(color, neon)
	view.position = at
	add_child(view)


func _windows() -> void:
	for s: float in [-1.0, 1.0]:
		# Une roulette en vitrail : huit parts, des rayons dorés, un moyeu.
		var eye := Vector3(1.8 * s, 5.25, -0.2)
		Props.part(self, "drum", eye + Vector3(0, 0, 0.02), Vector3(2.0, 0.2, 2.0), GOLD).rotation.x = PI / 2
		Props.part(self, "drum", eye + Vector3(0, 0, 0.08), Vector3(1.76, 0.12, 1.76), Color("ffdf7e"), true).rotation.x = PI / 2
		for i in 8:
			var slice := PackedVector2Array()
			for k in 5:
				slice.append(Vector2.from_angle(TAU * (i + k / 4.0) / 8.0) * 0.86)
			for k in 5:
				slice.append(Vector2.from_angle(TAU * (i + 1.0 - k / 4.0) / 8.0) * 0.40)
			_cut(slice, eye + Vector3(0, 0, 0.15), Color("d9552f") if i % 2 else Color("8a4fc0"), true)
		for i in 4:
			Props.part(self, "box", eye + Vector3(0, 0, 0.16), Vector3(1.74, 0.07, 0.06), GOLD).rotation.z = TAU * i / 8.0
		Props.part(self, "drum", eye + Vector3(0, 0, 0.17), Vector3(0.86, 0.06, 0.86), GOLD).rotation.x = PI / 2
		Props.part(self, "drum", eye + Vector3(0, 0, 0.18), Vector3(0.72, 0.08, 0.72), Color("fff0b0"), true).rotation.x = PI / 2
		Props.part(self, "ball", eye + Vector3(0, 0, 0.24), Vector3(0.26, 0.26, 0.12), GOLD)
		# De petites nageoires aux angles du toit.
		var fan := PackedVector2Array([Vector2(0, -0.45)])
		for i in 7:
			var a := lerpf(-0.45, 1.15, i / 6.0)
			fan.append(Vector2(cos(a), sin(a)) * (0.85 if i % 2 else 1.3))
		fan.append(Vector2(0, 0.7))
		for i in fan.size():
			fan[i].x *= s
		var root := Vector3(3.84 * s, 5.35, -0.62)
		_cut(fan, root, ORANGE)
		for i in 4:
			var a := lerpf(-0.45, 1.15, i / 3.0)
			var tip := root + Vector3(cos(a) * 1.28 * s, sin(a) * 1.28, 0.03)
			Props.root(self, [root + Vector3(0, 0.12 * (i - 1), 0.03), root.lerp(tip, 0.5) + Vector3(0, 0, 0.04), tip], 0.12, 0.05, Color("b8431c"))


func _hat() -> void:
	var hat := Node3D.new()
	add_child(hat)
	hat.position = Vector3(0, 6.5, -2.2)
	hat.rotation.z = -0.045
	var wide := Vector3(1, 1, 0.72)
	Props.turned(hat, [Vector2(0, 0), Vector2(4.35, 0.1), Vector2(4.5, 0.24), Vector2(4.35, 0.36), Vector2(2.6, 0.34), Vector2(2.5, 0.6), Vector2(2.62, 2.2), Vector2(2.95, 3.9), Vector2(3.0, 4.1), Vector2(2.85, 4.2), Vector2(0, 4.2)], Vector3.ZERO, PURPLE, 48).scale = wide
	Props.turned(hat, [Vector2(2.53, 0.42), Vector2(2.6, 0.46), Vector2(2.68, 1.72), Vector2(2.6, 1.76)], Vector3.ZERO, GOLD, 48).scale = wide
	Props.turned(hat, [Vector2(2.6, 0.62), Vector2(2.67, 0.63), Vector2(2.73, 1.56), Vector2(2.66, 1.57)], Vector3.ZERO, Room.VELVET, 48).scale = wide
	Props.label(hat, "CASINO", Vector3(0, 1.06, 2.16), 1.12, GOLD)
	Props.label(hat, "Magouilles", Vector3(-0.1, 2.72, 2.24), 0.62, Color("ffe9b8"))
	for i in 31:
		var a := lerpf(-0.1, PI + 0.1, i / 30.0)
		bulbs.append(Props.part(hat, "ball", Vector3(cos(a) * 4.45, 0.26, sin(a) * 4.45 * 0.72), Vector3.ONE * 0.24, Color.WHITE, true))
	for i in 19:
		var a := lerpf(0.05, PI - 0.05, i / 18.0)
		bulbs.append(Props.part(hat, "ball", Vector3(cos(a) * 3.0, 4.1, sin(a) * 3.0 * 0.72), Vector3.ONE * 0.2, GOLD, true))
	# Un as glissé dans le ruban.
	var card := Node3D.new()
	hat.add_child(card)
	card.position = Vector3(2.55, 2.05, 1.02)
	card.rotation = Vector3(0, 0.9, -0.2)
	Props.part(card, "box", Vector3.ZERO, Vector3(0.96, 1.36, 0.05), IVORY)
	for one: Array in [[Vector3(0, -0.06, 0.03), Vector3(0.36, 0.36, 0.02), PI / 4], [Vector3(0, -0.36, 0.03), Vector3(0.08, 0.3, 0.02), 0.0]]:
		Props.part(card, "box", one[0], one[1], PLUM).rotation.z = one[2]
	for s: float in [-1.0, 1.0]:
		Props.part(card, "ball", Vector3(0.15 * s, -0.16, 0.03), Vector3(0.32, 0.32, 0.03), PLUM)
	Props.label(card, "A", Vector3(-0.31, 0.44, 0.05), 0.34, PLUM).outline_size = 0


## La tour du Bureau : une fenêtre toujours allumée, et un cigare en guise de cheminée.
func _office() -> void:
	Props.pillar(self, TOWER, 1.5, 6.0)
	Props.turned(self, [Vector2(1.62, 0), Vector2(1.62, 0.5), Vector2(1.46, 0.56), Vector2(1.42, 3.3), Vector2(1.7, 3.6), Vector2(1.7, 6.0), Vector2(1.55, 6.1)], TOWER, PURPLE)
	for one: Array in [[0.52, 3.3], [3.62, 3.54], [6.0, 3.6]]:
		Props.part(self, "drum", TOWER + Vector3.UP * one[0], Vector3(one[1], 0.16, one[1]), GOLD, true)
	for i in 9:
		var a := lerpf(-0.25, PI + 0.25, i / 8.0)
		Props.part(self, "drum", TOWER + Vector3(cos(a) * 1.44, 1.92, sin(a) * 1.44), Vector3(0.16, 2.6, 0.16), Room.VELVET)
	Props.turned(self, [Vector2(1.95, 0), Vector2(1.98, 0.12), Vector2(1.5, 0.5), Vector2(0.8, 0.95), Vector2(0.55, 1.2), Vector2(0, 1.3)], TOWER + Vector3.UP * 6.1, PLUM)
	var cigar := Node3D.new()
	add_child(cigar)
	cigar.position = TOWER + Vector3(0.1, 7.1, 0)
	cigar.rotation = Vector3(0.12, 0, -0.3)
	Props.turned(cigar, [Vector2(0.2, 0), Vector2(0.3, 0.2), Vector2(0.33, 1.7), Vector2(0.3, 1.8)], Vector3.ZERO, Color("6b3a22"), 14)
	Props.part(cigar, "drum", Vector3.UP * 0.55, Vector3(0.7, 0.26, 0.7), GOLD, true)
	Props.part(cigar, "drum", Vector3.UP * 1.86, Vector3(0.58, 0.16, 0.58), Color("9d9298"))
	Props.part(cigar, "drum", Vector3.UP * 1.95, Vector3(0.46, 0.05, 0.46), Color("ff7a2a"), true)
	Don.puffs(cigar, 9, Color(0.9, 0.88, 0.93, 0.75), {"period": 5.5, "rise": 3.4, "drift": 0.2, "sizes": Vector2(0.4, 1.5), "wind": Vector2(1.1, 0.3)}).position.y = 2.0
	# La fenêtre ronde, et la silhouette derrière le carreau.
	var pane := TOWER + Vector3(0, 4.8, 1.6)
	Props.part(self, "drum", pane, Vector3(1.86, 0.3, 1.86), GOLD).rotation.x = PI / 2
	var view := MeshInstance3D.new()
	view.mesh = QuadMesh.new()
	view.mesh.size = Vector2.ONE * 1.62
	view.position = pane + Vector3(0, 0, 0.16)
	_pane = ShaderMaterial.new()
	_pane.shader = preload("res://shaders/ombre.gdshader")
	_pane.set_shader_parameter("don", preload("res://assets/textures/ombre_don.png"))
	view.material_override = _pane
	add_child(view)
	Props.part(self, "box", pane + Vector3(0, 0, 0.21), Vector3(0.05, 1.62, 0.05), GOLD)
	Props.part(self, "box", pane + Vector3(0, 0, 0.21), Vector3(1.62, 0.05, 0.05), GOLD)
	Props.lamp(self, pane + Vector3(0, -0.2, 1.4), Color("ffc46b"), 5.0, 1.2)


## Le même tapis que dans la salle, ses cordons, et deux buis taillés en boule.
func _front() -> void:
	Props.part(self, "box", Vector3(0, 0.055, 1.95), Vector3(3.4, 0.09, 3.9), GOLD)
	Props.part(self, "box", Vector3(0, 0.118, 1.95), Vector3(3.12, 0.06, 3.9), Color("5b2c86"))
	for i in 4:
		Props.part(self, "box", Vector3(0, 0.135, 0.65 + i * 0.95), Vector3(0.42, 0.04, 0.42), Color("e0782f")).rotation.y = PI / 4
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var foot := Vector3(side * 1.95, 0.02, 1.0 + i * 1.35)
			Props.pillar(self, foot, 0.16, 1.0)
			Props.part(self, "drum", foot + Vector3.UP * 0.055, Vector3(0.46, 0.11, 0.46), GOLD)
			Props.part(self, "drum", foot + Vector3.UP * 0.5, Vector3(0.1, 0.95, 0.1), GOLD)
			bulbs.append(Props.part(self, "ball", foot + Vector3.UP * 1.06, Vector3.ONE * 0.27, GOLD, true))
			for k in 11 if i < 2 else 0:
				var t := (k + 0.5) / 11.0
				Props.part(self, "ball", foot + Vector3(0, 0.9 - 0.26 * sin(t * PI), 1.35 * t), Vector3.ONE * 0.14, Color("d3283d"))
		var pot := Vector3(side * 4.75, 0, 1.25)
		Props.pillar(self, pot, 0.45, 1.6)
		Props.turned(self, [Vector2(0.3, 0), Vector2(0.44, 0.55), Vector2(0.5, 0.6), Vector2(0.5, 0.7), Vector2(0.4, 0.7), Vector2(0.38, 0.6)], pot, GOLD, 20)
		Props.part(self, "drum", pot + Vector3.UP * 0.95, Vector3(0.12, 0.8, 0.12), Color("6b4027"))
		Props.part(self, "ball", pot + Vector3.UP * 1.5, Vector3.ONE * 1.02, Color("3f7f4a")).material_override = Props.stone(Color("3f7f4a"))
		Props.part(self, "ball", pot + Vector3.UP * 2.15, Vector3.ONE * 0.6, Color("4f955a")).material_override = Props.stone(Color("4f955a"))
		Props.lamp(self, Vector3(3.4 * side, 1.8, 1.7), Color("c98aff"), 5.0, 1.0)

## Les deux battants s'ouvrent vers l'extérieur, restent ouverts « hold » secondes puis claquent.
func swing_doors(hold := 0.9) -> void:
	var tw := create_tween().set_parallel()
	for i in doors.size():
		var side := -1.0 if i == 0 else 1.0
		tw.tween_property(doors[i], "rotation:y", 1.45 * side, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(hold)
	tw.chain()
	for door in doors:
		tw.tween_property(door, "rotation:y", 0.0, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(Music.sfx.bind("slam"))


func _process(delta: float) -> void:
	pulse += delta
	_haunt()
	var next := int(pulse*5.0) if Game.motion else 0
	if step == next:
		return
	step = next
	for i in bulbs.size():
		bulbs[i].material_override = Props.material([Color("fff7c0"),GOLD,ORANGE,Color("fff7c0")][(i+step)%4],true)


## Le soir, il traverse le Bureau, s'arrête pour regarder la rue, puis repart ; il revient de l'autre côté.
func _haunt() -> void:
	var home := haunted and (Game.time_of_day > 19.0 or Game.time_of_day < 5.5)
	var t := fmod(pulse, 20.0) if Game.motion else 6.0
	var way := 1.0 if int(pulse / 20.0) % 2 == 0 or not Game.motion else -1.0
	var at := lerpf(-1.7, 0.0, clampf(t / 4.0, 0.0, 1.0)) + lerpf(0.0, 1.7, clampf((t - 9.0) / 4.0, 0.0, 1.0))
	var still := t > 4.0 and t < 9.0
	_pane.set_shader_parameter("at", at * way if home else 9.0)
	_pane.set_shader_parameter("way", way)
	_pane.set_shader_parameter("front", still)
	_pane.set_shader_parameter("bob", 0.0 if still else 0.03 * absf(sin(t * 5.0)))
