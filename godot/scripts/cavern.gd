class_name Cavern
extends Node3D
## Une grotte où l'on entre : une arche de roche au-dehors, et sa salle, bâtie haut dans le ciel et
## rejointe par un fondu. La Cœlacave et le cœur du volcan en sont deux.

const BLACK := Color("07050a")
## La salle est bâtie au-dessus de l'entrée : la carte y montre le lapin au bon endroit.
const UP := 145.0
## Demi-axes de la salle, et hauteur de sa paroi au fond.
const HALL := Vector2(9.6, 8.3)
const TALL := 8.0
## Caméra moins plongeante que dehors : on voit la voûte.
const PITCH := -23.0

var world: Node3D
var title := ""
## Où placer la salle (x, z), et ses teintes : roche claire, moyenne, sombre.
var heart := Vector2.ZERO
var rocks: Array[Color] = []
## Où l'on ressort, devant l'entrée.
var doorstep := Vector3(0, 0.1, 3.6)
var _door: Interactable



func plant(w: Node3D) -> void:
	world = w
	w.add_child(self)
	_mouth()
	_door = Interactable.new()
	_door.name = "Door"
	_door.radius = 3.6
	add_child(_door)
	_door.position = Vector3(0, 1, 1.4)


# --- L'entrée ------------------------------------------------------------------

func _rock(parent: Node3D, chance: int, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var rock := MeshInstance3D.new()
	rock.mesh = Props.rock(chance % 7)
	rock.material_override = Props.stone(color)
	rock.position = at
	rock.scale = size
	rock.rotation = Vector3(chance * 0.7, chance * 1.9, chance * 0.4)
	rock.extra_cull_margin = 8.0
	parent.add_child(rock)
	return rock


func _mouth() -> void:
	# Le noir du couloir : fond, côtés et plafond, en retrait de l'arche.
	for wall: Array in [[Vector3(0, 1.6, -2.6), Vector3(4.6, 3.4, 0.2)], [Vector3(-2.2, 1.6, -1.4), Vector3(0.2, 3.4, 2.5)], [Vector3(2.2, 1.6, -1.4), Vector3(0.2, 3.4, 2.5)], [Vector3(0, 3.2, -1.4), Vector3(4.6, 0.2, 2.5)], [Vector3(0, 0.03, -1.4), Vector3(5.0, 0.04, 2.6)]]:
		Props.part(self, "box", wall[0], wall[1], BLACK, true)
	Props.solid(self, Vector3(0, 2.0, -1.7), Vector3(5.2, 4.4, 0.6))
	# L'arche, deux rangs de blocs, puis des blocs tombés au pied.
	for row in 2:
		for i in 11:
			var a := PI * i / 10.0
			var wide := 2.75 + 0.75 * row
			var at := Vector3(cos(a) * wide, 0.15 + sin(a) * (3.35 + 0.55 * row), 0.05 - 0.85 * row)
			# Le linteau est plus fin, pour laisser la place à une fresque.
			var size := 0.8 if row == 0 and absi(i - 5) < 2 else 0.92 + 0.26 * ((i * 7 + row) % 3)
			_rock(self, i + row * 5, at, Vector3.ONE * size, rocks[(i + row) % 3])
	for foot: Array in [[Vector3(-3.6, 0.2, 0.9), 0.75], [Vector3(3.7, 0.15, 0.8), 0.65], [Vector3(-4.3, 0.1, 0.1), 0.95], [Vector3(4.4, 0.2, -0.2), 1.05]]:
		_rock(self, int(foot[1] * 20), foot[0], Vector3.ONE * foot[1], rocks[1])
	for side in [-1, 1]:
		Props.pillar(self, Vector3(3.2 * side, 0, 0), 1.0, 5.0)


# --- Entrer, sortir ---------------------------------------------------------------

func _pass(on_black: Callable) -> void:
	world.travelling = true
	world.player.set_controls_enabled(false)
	world.player.stop_momentum()
	await Transition.play(on_black)
	world.travelling = false
	world.player.set_controls_enabled(true)


func _enter() -> void:
	if world.travelling or world.fishing or Transition.busy or world.held_up():
		return
	await _pass(func():
		var room := _room()
		world.add_child(room)
		room.global_position = Vector3(heart.x, UP, heart.y)
		world.cave = room
		# Pas de soleil dedans : ses ombres couperaient la salle en deux.
		world.get_node("Sun").shadow_enabled = false
		world.day_night.environment.fog_enabled = false
		# Le temps que le sol existe : sans lui, à plusieurs, tous arriveraient au même point, l'un dans l'autre.
		await get_tree().physics_frame
		await get_tree().physics_frame
		_step_in(room))
	world.hud.toast(title)


func _step_in(room: Node3D) -> void:
	world.player.arrive(room.global_position + Vector3(0, 0.1, 4.4), room.global_position)
	world.player.set_view(Vector3(PITCH, 0, 0))


## Ce qu'une grotte a changé en faisant entrer, remis en place dans le noir du fondu.
func _step_out() -> void:
	pass


## Où l'on ressort.
func _threshold() -> Vector3:
	return to_global(doorstep)


func _leave() -> void:
	if Transition.busy or world.fishing or world.travelling or world.held_up():
		return
	await _pass(func():
		_step_out()
		world.cave.queue_free()
		world.cave = null
		world.get_node("Sun").shadow_enabled = true
		world.day_night.environment.fog_enabled = true
		world.player.arrive(_threshold(), global_position)
		world.player.set_view(Vector3(world.player.PITCH, 0, 0)))


# --- La salle ------------------------------------------------------------------

## Ce qui distingue cette grotte des autres : à remplir par chacune.
func _furnish(_room: Node3D, _dice: RandomNumberGenerator) -> void:
	pass


func _room() -> Node3D:
	var room := Node3D.new()
	room.name = "CaveRoom"
	var dice := RandomNumberGenerator.new()
	dice.seed = 41
	# Nuit noire tout autour, vue de l'intérieur.
	var dome := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 34.0
	ball.height = 68.0
	dome.mesh = ball
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = BLACK
	dark.cull_mode = BaseMaterial3D.CULL_FRONT
	dark.disable_fog = true
	dome.material_override = dark
	room.add_child(dome)
	Props.part(room, "drum", Vector3(0, -0.3, 0), Vector3(HALL.x * 2.5, 0.6, HALL.y * 2.5), Color.WHITE).material_override = Props.stone(rocks[2])
	Props.solid(room, Vector3(0, -0.5, 0), Vector3(24, 1.0, 20))
	room.add_child(_wall())
	_teeth(room, dice)
	_furnish(room, dice)
	# La sortie : un peu de jour au sol, au sud.
	Props.part(room, "drum", Vector3(0, 0.03, 6.9), Vector3(2.6, 0.03, 1.8), Color("f3dcae"), true)
	Props.lamp(room, Vector3(0, 2.2, 7.2), Color("ffe9c4"), 6.0, 1.2)
	var out := Interactable.new()
	out.name = "Exit"
	out.prompt = "[E]   Sortir"
	out.radius = 1.7
	room.add_child(out)
	out.position = Vector3(0, 0.6, 6.9)
	out.interacted.connect(func(_by): _leave())
	# Murs invisibles, sur la couche que la caméra ignore.
	var walls := Props.obstacle(room)
	for i in 20:
		var a := TAU * i / 20.0
		var box := BoxShape3D.new()
		box.size = Vector3(3.4, 8, 0.8)
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.transform = Transform3D(Basis(Vector3.UP, -a + PI / 2.0), Vector3(cos(a) * 8.6, 4, sin(a) * 7.9))
		walls.add_child(shape)
	return room


## Part de hauteur de la paroi à cet angle : entière au fond, presque rien devant la caméra.
static func _rise(a: float) -> float:
	return smoothstep(0.72, -0.35, sin(a))


## La paroi, en facettes irrégulières, qui se referme en voûte vers le haut.
func _wall() -> MeshInstance3D:
	var rough := FastNoiseLite.new()
	rough.seed = 5
	rough.frequency = 0.22
	var columns := 44
	var rows := 7
	var at := func(c: int, r: int) -> Vector3:
		var a := TAU * (c % columns + 0.5 * (r % 2)) / columns
		var t := float(r) / rows
		var way := Vector2(cos(a), sin(a))
		var bump := rough.get_noise_3d(way.x * 9.0, t * 9.0, way.y * 9.0)
		var reach := 1.0 + 0.05 * sin(t * PI) - 0.17 * t * t + 0.16 * bump
		return Vector3(way.x * HALL.x * reach, (0.45 + (TALL - 0.45) * _rise(a)) * t * (1.0 + 0.25 * bump), way.y * HALL.y * reach)
	var made := ArrayMesh.new()
	# Deux teintes de roche : la paroi sombre, et son pied plus clair.
	for band: Array in [[0, 1, rocks[0]], [1, rows, rocks[2].darkened(0.22)]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		for r in range(band[0], band[1]):
			for c in columns:
				for p: Array in [[c, r], [c + 1, r], [c + 1, r + 1], [c, r], [c + 1, r + 1], [c, r + 1]]:
					st.add_vertex(at.call(p[0], p[1]))
		st.generate_normals()
		st.set_material(Props.stone(band[2]))
		st.commit(made)
	var wall := MeshInstance3D.new()
	wall.mesh = made
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.extra_cull_margin = 8.0
	return wall


## Un cône de pierre bosselé, haut d'un mètre, la pointe en haut ; chance choisit sa forme.
static func _tooth(chance: int) -> Mesh:
	var key := "tooth%d" % chance
	if not Props.forms.has(key):
		var dice := RandomNumberGenerator.new()
		dice.seed = chance + 90
		var rings: Array[PackedVector3Array] = []
		for ring: Array in [[0.0, 0.26], [0.18, 0.185], [0.45, 0.115], [0.74, 0.06], [1.0, 0.0]]:
			var loop := PackedVector3Array()
			var lean := Vector3(dice.randf_range(-0.04, 0.04), 0, dice.randf_range(-0.04, 0.04)) * float(ring[0])
			for i in 7:
				var a: float = TAU * i / 7.0 + ring[0]
				loop.append(Vector3(cos(a), 0, sin(a)) * float(ring[1]) * dice.randf_range(0.8, 1.2) + Vector3.UP * float(ring[0]) + lean)
			rings.append(loop)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		for r in rings.size() - 1:
			for i in 7:
				var j := (i + 1) % 7
				for v: Vector3 in [rings[r][i], rings[r + 1][j], rings[r][j], rings[r][i], rings[r + 1][i], rings[r + 1][j]]:
					st.add_vertex(v)
		st.generate_normals()
		Props.forms[key] = st.commit()
	return Props.forms[key]


func _spike(room: Node3D, at: Vector3, tall: float, wide: float, down: bool, dice: RandomNumberGenerator) -> void:
	var tooth := MeshInstance3D.new()
	tooth.mesh = _tooth(dice.randi() % 4)
	# Pierre unie et claire : elles se détachent de la paroi.
	tooth.material_override = Props.material(rocks[dice.randi() % 2].lightened(0.16))
	tooth.position = at
	tooth.scale = Vector3(wide, tall, wide)
	tooth.rotation = Vector3(PI if down else 0.0, dice.randf() * TAU, 0)
	tooth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tooth.extra_cull_margin = 8.0
	room.add_child(tooth)


## Stalactites pendues à la voûte, et stalagmites au pied de la paroi.
func _teeth(room: Node3D, dice: RandomNumberGenerator) -> void:
	for i in 54:
		var a := PI + PI * (i + dice.randf_range(0.1, 0.9)) / 54.0
		var deep := dice.randf_range(0.66, 0.86)
		# Plus courtes au milieu : elles encadrent le fond sans le cacher.
		var tall := dice.randf_range(2.4, 5.0) * lerpf(0.62, 1.0, smoothstep(0.12, 0.45, absf(cos(a))))
		_spike(room, Vector3(cos(a) * HALL.x * deep, 7.0, sin(a) * HALL.y * deep), tall, tall * dice.randf_range(0.42, 0.62), true, dice)
	# Deux colonnes, là où stalactite et stalagmite se sont rejointes.
	for spot: Vector3 in [Vector3(-6.6, 0, -4.6), Vector3(6.9, 0, -4.1)]:
		_spike(room, spot + Vector3.UP * 7.2, 5.4, 3.0, true, dice)
		_spike(room, spot - Vector3.UP * 0.05, 3.4, 3.4, false, dice)
		Props.pillar(room, spot, 0.8, 3.0)
	for i in 30:
		var a := PI * 0.9 + PI * 1.2 * (i + dice.randf_range(0.1, 0.9)) / 30.0
		var tall := dice.randf_range(0.5, 2.3)
		var deep := dice.randf_range(0.93, 1.0)
		_spike(room, Vector3(cos(a) * HALL.x * deep, -0.05, sin(a) * HALL.y * deep), tall, 0.5 + tall * 0.75, false, dice)


## Un bassin entouré de pierres, au fond de la salle, ceint d'un mur invisible.
func _basin(room: Node3D, at: Vector3, size: Vector2, look: Dictionary, dice: RandomNumberGenerator) -> void:
	var surface := MeshInstance3D.new()
	var sheet := SurfaceTool.new()
	sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := PackedVector3Array()
	for i in 40:
		var from := Vector2.from_angle(TAU * i / 40.0) * size
		var to := Vector2.from_angle(TAU * (i + 1) / 40.0) * size
		for v in [Vector2.ZERO, from, to]:
			sheet.add_vertex(Vector3(v.x, 0, v.y))
		for y in [-0.5, 7.0]:
			rim.append(at + Vector3(from.x, y, from.y))
	surface.mesh = sheet.commit()
	surface.material_override = liquid(look, size)
	surface.position = at + Vector3.UP * 0.05
	room.add_child(surface)
	for i in 34:
		var way := Vector2.from_angle(TAU * i / 34.0) * (size + Vector2.ONE * 0.12)
		var big := dice.randf_range(0.24, 0.5)
		_rock(room, i, at + Vector3(way.x, 0.04, way.y), Vector3(big, big * 0.7, big), rocks[i % 3])
	var hull := ConvexPolygonShape3D.new()
	hull.points = rim
	Props._fit(Props.obstacle(room), hull)


static func liquid(look: Dictionary, size: Vector2) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/pond.gdshader")
	paint.set_shader_parameter("mosaic", Trails.WATER_MOSAIC)
	paint.set_shader_parameter("radii", size)
	for key: String in look:
		paint.set_shader_parameter(key, look[key])
	return paint
