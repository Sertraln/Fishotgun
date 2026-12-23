class_name Crater
extends Cavern
## Le cœur du volcan : on y entre par la terrasse, au bout du sentier du gué (Volcano.ASCENT).
## Une salle au bord d'un lac de lave. Rien à y faire encore.

const POOL := Vector3(0, 0.0, -3.2)
const POOL_SIZE := Vector2(6.0, 3.1)


func plant(w: Node3D) -> void:
	name = "Crater"
	title = "Le cœur du volcan"
	heart = Volcano.PEAK
	rocks = [Color("665660"), Color("7a6870"), Color("51444f")]
	position = Vector3(Volcano.CRATER_DOOR.x, Volcano.HEIGHT + Volcano.ASCENT[-1].y, Volcano.CRATER_DOOR.y)
	rotation.y = Volcano.CRATER_TURN
	super(w)
	# On voit rougeoyer le fond du couloir.
	var glow := [Color("e0692a"), Color("a83c18"), Color("6a2212"), Color("36120d")]
	for i in 4:
		Props.part(self, "box", Vector3(0, 0.06, -2.2 + 0.55 * i), Vector3(4.2, 0.04, 0.55), glow[i], true)
		Props.part(self, "box", Vector3(0, 0.3 + 0.55 * i, -2.47), Vector3(4.2, 0.55, 0.04), glow[i], true)
	Props.lamp(self, Vector3(0, 1.4, 0.6), Color("ff8a3a"), 6.0, 2.2)
	_door.prompt = "[E]   Entrer dans le volcan"
	_door.interacted.connect(func(_by): _enter())


func _furnish(room: Node3D, dice: RandomNumberGenerator) -> void:
	_basin(room, POOL, POOL_SIZE, {"molten": true}, dice)
	# Deux coulées tombent de la voûte dans le lac.
	for fall: Array in [[-3.1, 1.5], [2.7, 1.0]]:
		var sheet := QuadMesh.new()
		sheet.size = Vector2(fall[1], 7.5)
		var pour := MeshInstance3D.new()
		pour.mesh = sheet
		pour.material_override = liquid({"molten": true, "flow": Vector2(0, -16)}, Vector2(fall[1], 9.0))
		pour.position = Vector3(fall[0], 3.7, POOL.z - POOL_SIZE.y * sqrt(1.0 - pow(fall[0] / POOL_SIZE.x, 2.0)) + 0.15)
		room.add_child(pour)
		for k in 5:
			_rock(room, k, pour.position + Vector3((k - 2) * 0.42 * fall[1], -3.6 if k % 2 else 3.4, -0.3), Vector3.ONE * 0.5, rocks[k % 3])
	Props.lamp(room, POOL + Vector3(0, 2.0, 0.6), Color("ff8a3a"), 12.0, 3.2)
	# Des escarbilles montent du lac.
	var sparks := CPUParticles3D.new()
	sparks.amount = 26
	sparks.lifetime = 3.2
	sparks.preprocess = 3.0
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sparks.emission_box_extents = Vector3(POOL_SIZE.x * 0.7, 0.1, POOL_SIZE.y * 0.6)
	sparks.gravity = Vector3(0, 0.5, 0)
	sparks.direction = Vector3.UP
	sparks.spread = 25.0
	sparks.initial_velocity_min = 0.4
	sparks.initial_velocity_max = 1.2
	var dot := QuadMesh.new()
	dot.size = Vector2.ONE * 0.09
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("ffb14a")
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dot.material = glow
	sparks.mesh = dot
	room.add_child(sparks)
	sparks.position = POOL + Vector3.UP * 0.2
