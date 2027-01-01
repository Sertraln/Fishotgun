class_name Lair
extends Node3D
## L'antre du Croque-Magma, au cœur du volcan : un long couloir de roche, puis une salle immense au-dessus d'un lac de
## lave. Bâti dans le ciel, comme les autres grottes (cavern.gd). -Z regarde le lac ; la corniche est à l'origine.

const LAVA := -1.5
const LAKE := Vector3(0, LAVA, -15)
const LAKE_SIZE := Vector2(29, 24)
## La corniche où l'on se bat : demi-largeur, et où elle finit de chaque côté (z).
const WIDE := 8.6
const FRONT := 0.4
const BACK := 6.6
## Le couloir, de la salle au jour.
const MOUTH := 10.5
const END := 47.0
const ROCK: Array[Color] = [Color("6d5a5c"), Color("5a4650"), Color("3c2f3b")]

## Ses pierres : les autres arènes ont les leurs (arenes.gd).
var stones: Array = ROCK
## Tout ce qui est derrière la corniche : caché pendant le combat, la caméra est à sa place.
var back: Node3D
var lava_light: OmniLight3D
## De dos, les lapins sont sombres : plus fort au combat, pour bien les suivre.
var fill: OmniLight3D
## Ce qui entre du jour par le bout du couloir : la lueur, et ses deux lampes.
var _day: Array = []
var _dice := RandomNumberGenerator.new()


## Le milieu du couloir, qui serpente un peu.
static func way(z: float, aside := 0.0) -> Vector3:
	var k := clampf((z - MOUTH) / (END - MOUTH), 0.0, 1.0)
	return Vector3(2.4 * sin(k * PI * 1.5) * sin(k * PI) + aside, 0, z)


func _ready() -> void:
	_dice.seed = 77
	back = Node3D.new()
	add_child(back)
	_vault(PI * 0.62, PI * 2.38)
	_front()
	_shelf()
	_lake()
	_tunnel()
	_teeth()
	_lights()
	_bounds()


# --- Roche ---------------------------------------------------------------------

func _skin(parent: Node3D, bands: Array, at: Callable) -> void:
	var made := ArrayMesh.new()
	for band: Array in bands:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		for r in range(band[0], band[1]):
			for c in range(band[2], band[3]):
				for p: Array in [[c, r], [c + 1, r], [c + 1, r + 1], [c, r], [c + 1, r + 1], [c, r + 1]]:
					st.add_vertex(at.call(p[0], p[1]))
		st.generate_normals()
		st.set_material(Props.stone(band[4]))
		st.commit(made)
	var wall := MeshInstance3D.new()
	wall.mesh = made
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.extra_cull_margin = 12.0
	parent.add_child(wall)


## La paroi de la salle entre deux angles, qui se referme en voûte.
func _vault(from: float, to: float) -> void:
	var rough := FastNoiseLite.new()
	rough.seed = 9
	rough.frequency = 0.2
	var columns := int(66 * (to - from) / TAU)
	var rows := 9
	var at := func(c: int, r: int) -> Vector3:
		var a := from + (to - from) * c / columns
		var t := float(r) / rows
		var side := Vector2(cos(a), sin(a))
		var bump := rough.get_noise_3d(side.x * 14.0, t * 12.0, side.y * 14.0)
		var reach := cos(t * PI * 0.47) ** 0.55 * (1.0 + 0.20 * bump)
		return Vector3(side.x * 24.0 * reach, LAVA - 1.0 + 19.0 * sin(t * PI * 0.5) * (1.0 + 0.12 * bump), minf(LAKE.z + side.y * 27.0 * reach, MOUTH + 1.5))
	_skin(self, [[0, 2, 0, columns, ROCK[1].lightened(0.06)], [2, 5, 0, columns, ROCK[2]], [5, rows, 0, columns, ROCK[2].darkened(0.3)]], at)


## Le mur derrière la corniche, percé par la bouche du couloir.
func _front() -> void:
	var rough := FastNoiseLite.new()
	rough.seed = 21
	rough.frequency = 0.25
	var at := func(c: int, r: int) -> Vector3:
		var a := PI * c / 16.0
		var wide := [2.7, 3.7, 6.0, 10.0, 19.0][r] as float
		var spot := Vector3(cos(a) * wide, sin(a) * wide * (1.3 if r < 2 else 1.05) - 0.3, 0)
		return Lair.way(MOUTH) + spot + Vector3.BACK * (0.2 - 0.5 * float(r == 1) + 1.3 * rough.get_noise_2dv(Vector2(spot.x, spot.y) * 1.7) * float(r > 0))
	_skin(back, [[0, 1, 0, 16, ROCK[0]], [1, 4, 0, 16, ROCK[1].darkened(0.15)]], at)


## La corniche : un bord irrégulier qui surplombe la lave, et ses fissures qui rougeoient.
func _shelf() -> void:
	var rim: Array[Vector3] = []
	for i in 46:
		var a := TAU * i / 46.0
		var wide := WIDE + 2.4 + 0.5 * sin(i * 2.3)
		var spot := Vector3(cos(a) * wide, 0, 4.6 + sin(a) * (6.6 if sin(a) > 0.0 else 5.0) + 0.3 * sin(i * 4.1))
		rim.append(spot)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in rim.size():
		var one := rim[i]
		var next := rim[(i + 1) % rim.size()]
		var low := one * Vector3(0.93, 0, 0.93) + Vector3(0, -3.2, 0.5)
		var after := next * Vector3(0.93, 0, 0.93) + Vector3(0, -3.2, 0.5)
		for v: Vector3 in [Vector3(0, 0, 4.6), one, next, one, low, after, one, after, next]:
			st.add_vertex(v)
	st.generate_normals()
	st.set_material(Props.stone(ROCK[0].lightened(0.14)))
	var slab := MeshInstance3D.new()
	slab.mesh = st.commit()
	slab.extra_cull_margin = 8.0
	add_child(slab)
	for i in 30:
		var edge := rim[i + 16]
		if edge.z > 3.0 or i % 4 == 0:
			continue
		var big := _dice.randf_range(0.25, 0.7)
		_rock(self, i, edge + Vector3(0, -0.02, 0.1), Vector3(big, big * 0.6, big), ROCK[i % 2])
	# Des fissures où la lave passe.
	for crack: Array in [[Vector2(-7.2, 1.2), Vector2(-5.6, 2.6), Vector2(-5.9, 4.0), Vector2(-4.6, 5.0)], [Vector2(6.9, 0.8), Vector2(6.0, 2.2), Vector2(4.4, 2.7), Vector2(4.0, 4.1)], [Vector2(-1.0, 6.4), Vector2(0.6, 6.9), Vector2(1.6, 6.3)]]:
		for i in crack.size() - 1:
			var a: Vector2 = crack[i]
			var b: Vector2 = crack[i + 1]
			for layer: Array in [[0.20, 0.012, "8b232c"], [0.09, 0.020, "ffb14a"]]:
				var bit := Props.part(self, "box", Vector3((a.x + b.x) / 2.0, layer[1], (a.y + b.y) / 2.0), Vector3(a.distance_to(b) + 0.08, 0.01, float(layer[0]) * (1.2 - 0.3 * i)), Color(layer[2]), true)
				bit.rotation.y = -(b - a).angle()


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


func _tunnel() -> void:
	var rough := FastNoiseLite.new()
	rough.seed = 3
	rough.frequency = 0.23
	var columns := 13
	var rows := 30
	var at := func(c: int, r: int) -> Vector3:
		var z := MOUTH - 1.0 + (END - MOUTH + 1.0) * r / rows
		var a := PI * (c - 0.5) / (columns - 1.0)
		var bump := rough.get_noise_3d(cos(a) * 6.0, sin(a) * 6.0, z)
		var wide := 2.95 + 0.9 * bump
		if c == 0:
			return way(z, 3.1) + Vector3.DOWN * 0.3
		if c == columns:
			return way(z, -3.1) + Vector3.DOWN * 0.3
		return way(z, cos(a) * wide) + Vector3.UP * (sin(a) * (4.0 + 1.1 * bump))
	_skin(back, [[0, rows, 0, 3, ROCK[1]], [0, rows, 3, columns - 3, ROCK[2]], [0, rows, columns - 3, columns, ROCK[1]]], at)
	var floor_at := func(c: int, r: int) -> Vector3:
		var z := MOUTH - 1.5 + (END + 7.0 - MOUTH) * r / rows
		return way(z, 3.4 - c * 1.7) + Vector3.UP * (0.05 * sin(c * 5.0 + r * 3.0) if c > 0 and c < 4 else 0.0)
	_skin(back, [[0, rows, 0, 4, ROCK[0].darkened(0.12)]], floor_at)
	for i in 34:
		var z := lerpf(MOUTH + 1.0, END - 2.0, i / 33.0)
		var side := 1.0 if i % 2 else -1.0
		var big := _dice.randf_range(0.3, 1.0)
		_rock(back, i, way(z, side * _dice.randf_range(2.2, 2.9)), Vector3(big, big * 0.8, big), ROCK[i % 3])
	# Le jour, au bout : on n'en voit que l'éclat.
	var day := Props.part(back, "box", way(END) + Vector3(0, 2.4, 5.5), Vector3(16, 12, 0.2), Color("fff1cf"), true)
	_day.append(day)
	for i in 13:
		var a := PI * i / 12.0
		_rock(back, i + 3, way(END - 0.2) + Vector3(cos(a) * 3.1, sin(a) * 3.9, 0), Vector3.ONE * (1.1 + 0.4 * (i % 3)), ROCK[2])


## Stalactites et stalagmites, dans la salle comme dans le couloir.
func _teeth() -> void:
	for i in 44:
		var a := PI + PI * (i + _dice.randf()) / 44.0
		var deep := _dice.randf_range(0.45, 0.8)
		_spike(self, Vector3(cos(a) * 22.0 * deep, 14.5 - 4.5 * deep, LAKE.z + sin(a) * 23.0 * deep), _dice.randf_range(3.0, 7.5), true)
	for i in 22:
		var a := PI + PI * (i + _dice.randf()) / 22.0
		_spike(self, Vector3(cos(a) * 22.5, LAVA - 0.2, LAKE.z + sin(a) * 25.0), _dice.randf_range(2.0, 6.0), false)
	for i in 26:
		var z := lerpf(MOUTH + 1.5, END - 4.0, i / 25.0)
		_spike(back, way(z, _dice.randf_range(-1.6, 1.6)) + Vector3.UP * 4.5, _dice.randf_range(0.8, 1.9), true)
		if i % 2:
			_spike(back, way(z, 2.6 * (1.0 if i % 4 == 1 else -1.0)), _dice.randf_range(0.7, 1.8), false)


func _spike(parent: Node3D, at: Vector3, tall: float, down: bool) -> void:
	var tooth := MeshInstance3D.new()
	tooth.mesh = Cavern._tooth(_dice.randi() % 4)
	tooth.material_override = Props.material(ROCK[_dice.randi() % 2].lightened(0.05))
	tooth.position = at
	tooth.scale = Vector3(tall * 0.5, tall, tall * 0.5)
	tooth.rotation = Vector3(PI if down else 0.0, _dice.randf() * TAU, 0)
	tooth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tooth.extra_cull_margin = 8.0
	parent.add_child(tooth)


# --- Lave et lumière ------------------------------------------------------------

func _lake() -> void:
	var sheet := PlaneMesh.new()
	sheet.size = LAKE_SIZE * 2.0
	sheet.subdivide_depth = 12
	var surface := MeshInstance3D.new()
	surface.mesh = sheet
	surface.material_override = Cavern.liquid({"molten": true}, LAKE_SIZE)
	surface.position = LAKE
	surface.extra_cull_margin = 8.0
	add_child(surface)
	# Trois coulées tombent des parois.
	for fall: Array in [[-13.5, -30.5, 2.6], [10.5, -33.5, 3.4], [19.0, -24.0, 1.6]]:
		var pour := MeshInstance3D.new()
		var ribbon := QuadMesh.new()
		ribbon.size = Vector2(fall[2], 13.0)
		ribbon.subdivide_depth = 4
		pour.mesh = ribbon
		pour.material_override = Cavern.liquid({"molten": true, "flow": Vector2(0, -16)}, Vector2(fall[2], 13.0))
		pour.position = Vector3(fall[0], LAVA + 6.3, fall[1])
		pour.rotation.y = -float(fall[0]) * 0.03
		add_child(pour)
		for k in 6:
			_rock(self, k, pour.position + Vector3((k - 2.5) * 0.42 * fall[2], 6.4 if k % 2 else -6.0, 0.2), Vector3.ONE * _dice.randf_range(0.9, 1.6), ROCK[k % 3])
	# Des croûtes figées, pour la profondeur.
	for i in 9:
		var a := TAU * i / 9.0 + 0.4
		_rock(self, i, LAKE + Vector3(cos(a) * 18.0, 0.0, sin(a) * 14.0 - 3.0), Vector3(1.6, 0.35, 1.2) * _dice.randf_range(0.7, 1.4), ROCK[2])


func _lights() -> void:
	lava_light = Props.lamp(self, LAKE + Vector3(0, 5.0, 3.0), Color("ff7a30"), 38.0, 5.0)
	lava_light.omni_attenuation = 0.7
	lava_light.light_cull_mask &= ~Toon.CHARACTERS
	var rim := Props.lamp(self, Vector3(0, 0.5, -4.0), Color("ff8a3a"), 17.0, 4.2)
	rim.light_cull_mask &= ~Toon.CHARACTERS
	# Sur les lapins : la lave devant eux, et un peu de clair dans le dos pour qu'on les suive bien.
	var face := Props.lamp(self, Vector3(0, 1.5, -4.0), Color("ff8a3a"), 16.0, 1.7)
	face.light_cull_mask = Toon.CHARACTERS
	fill = Props.lamp(self, Vector3(0, 7.0, 13.0), Color("ffe9d6"), 26.0, 0.8)
	fill.omni_attenuation = 0.5
	fill.light_cull_mask = Toon.CHARACTERS
	# À la bouche du couloir, la lave rougeoie déjà sur les murs.
	var hot := Props.lamp(back, way(MOUTH - 0.5) + Vector3(0, 1.0, 0), Color("ff6a20"), 11.0, 4.0)
	hot.light_cull_mask &= ~Toon.CHARACTERS
	# Au bout du couloir, le jour.
	var day := Props.lamp(back, way(END) + Vector3(0, 3.0, 2.0), Color("ffe9c4"), 15.0, 3.6)
	day.light_cull_mask &= ~Toon.CHARACTERS
	var behind := Props.lamp(back, way(END) + Vector3(0, 3.4, 3.0), Color("ffe9c4"), 13.0, 1.5)
	behind.light_cull_mask = Toon.CHARACTERS
	_day += [day, behind]
	# Des braises montent du lac.
	var sparks := CPUParticles3D.new()
	sparks.amount = 70
	sparks.lifetime = 5.0
	sparks.preprocess = 5.0
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sparks.emission_box_extents = Vector3(17, 0.1, 13)
	sparks.gravity = Vector3(0, 0.45, 0)
	sparks.direction = Vector3.UP
	sparks.spread = 25.0
	sparks.initial_velocity_min = 0.5
	sparks.initial_velocity_max = 1.6
	sparks.mesh = Torch.spark_mesh(0.13)
	sparks.color_ramp = Torch.cooling()
	add_child(sparks)
	sparks.position = LAKE + Vector3(0, 0.2, 2.0)


## Sol, et murs invisibles tout autour de la corniche.
func _bounds() -> void:
	Props.solid(self, Vector3(0, -0.5, 4.0), Vector3(26, 1.0, 16))
	var walls := Props.obstacle(self)
	for wall: Array in [[Vector3(0, 4, FRONT - 0.5), Vector3(24, 10, 1)], [Vector3(0, 4, BACK + 0.5), Vector3(24, 10, 1)], [Vector3(-WIDE - 0.5, 4, 4), Vector3(1, 10, 12)], [Vector3(WIDE + 0.5, 4, 4), Vector3(1, 10, 12)]]:
		var box := BoxShape3D.new()
		box.size = wall[1]
		Props._fit(walls, box, wall[0])


## De 1, le plein jour au bout du couloir, à 0 : plus rien n'entre.
func daylight(power: float) -> void:
	_day[0].visible = power > 0.05
	_day[1].light_energy = 3.6 * power
	_day[2].light_energy = 1.5 * power


# --- Ce qui tombe, ce qui jaillit -----------------------------------------------

## Une gerbe de lave : gouttes, vapeur, et le bruit.
func splash(at: Vector3, force := 1.0, quiet := false) -> void:
	Torch.burst(self, Vector3(at.x, LAVA + 0.2, at.z), int(46 * force), 9.5 * sqrt(force), 0.34 * sqrt(force), -14.0, 1.3)
	var steam := Node3D.new()
	add_child(steam)
	steam.position = Vector3(at.x, LAVA + 0.3, at.z)
	Don.puffs(steam, int(9 * force), Color(1.0, 0.55, 0.25, 0.7), {"rise": 2.4 * force, "drift": 2.2 * force, "sizes": Vector2(0.8, 2.6) * sqrt(force), "ember": 0.8}, Vector3(1.2, 0, 0.8) * force, 1.2)
	get_tree().create_timer(1.3, false).timeout.connect(steam.queue_free)
	if not quiet:
		Music.play_file("res://assets/sfx/gerbe_lave.ogg", -7.0 + 6.0 * minf(force, 1.5), randf_range(0.9, 1.1))


## Un boulet de pierre se détache de la voûte.
func drop(at: Vector3, big := 1.0, high := 13.0) -> void:
	var rock := _rock(self, randi() % 7, at + Vector3.UP * high, Vector3.ONE * big, stones[randi() % 2])
	rock.add_to_group("eboulis")
	var time := sqrt(2.0 * high / 16.0)
	var fall := rock.create_tween()
	fall.set_parallel()
	fall.tween_property(rock, "position:y", at.y, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(rock, "rotation", rock.rotation + Vector3(5, 3, 4) * randf(), time)
	await fall.finished
	if at.y <= LAVA + 0.1:
		splash(at, 0.35 + 0.3 * big, randf() < 0.4)
		rock.queue_free()
	else:
		Music.sfx("stone", rock)
		var bang := Node3D.new()
		add_child(bang)
		bang.position = at
		Don.puffs(bang, 7, Color(0.55, 0.45, 0.42, 0.8), {"rise": 0.5, "drift": 1.6 * big, "sizes": Vector2(0.4, 1.2) * big}, Vector3(0.3, 0, 0.3), 1.0)
		get_tree().create_timer(1.1, false).timeout.connect(bang.queue_free)
