class_name Voyage
extends Node3D
## La route de nuit entre le village et Garenne-les-Neiges (epilogue.gd) : elle file droit vers +X, et en
## chemin l'herbe devient neige. Un décor à part, loin de tout ; rien de solide, personne n'y joue.
## Le décor se répète tous les LAP mètres, avant la neige comme après : la voiture revient d'un tour en
## arrière sans que rien ne bouge à l'image, et roule aussi longtemps que le joueur lit.

const FAR := Vector3(-1200, 0, -900)
## Début et fin du décor (x), puis ses bords (z).
const FROM := -300.0
const UNTIL := 240.0
const EDGES := Vector2(-85, 35)
## Pixels du sol par mètre.
const GRAIN := 2
const LAP := 45.0
const SPEED := 11.4
## Les premières plaques de neige, et là où il n'y a plus qu'elle.
const FROST := -66.0
const WHITE := -6.0
## D'ici, la caméra ne voit encore aucune neige ; de là, plus aucune herbe, même loin derrière.
const LAST_GREEN := FROST - 16.0
const ALL_WHITE := WHITE + 130.0
## La voie de droite, et les deux panneaux au bord.
const LANE := 1.15
const FIRST := Vector3(-200, 0, 4.7)
const LAST := Vector3(90, 0, 4.7)

## La voiture suivie, l'œil qui la suit et sa place à côté d'elle (repère de la voiture).
var car: Node3D
var eye: Camera3D
var chase := Transform3D()
## Vrai : on tourne en rond dans l'herbe.
var waiting := true
## La neige du dernier plan.
var flurry: CPUParticles3D
var _flakes: CPUParticles3D
var _wheels: Array[Node] = []
var _way := 0.0


func _ready() -> void:
	name = "Route"
	_ground()
	for i in int((UNTIL - FROM) / 15.0):
		_post(FROM + 15.0 * i)
		_stone(Vector3(FROM + 7.0 + 15.0 * i, 0, 3.7))
	Garenne.board(self, FIRST, 0.42, "Garenne-les-Neiges", "120 km", false)
	Garenne.board(self, LAST, -0.55, "Garenne-les-Neiges", "2 km", true)
	Props.batch(self)
	_woods()
	_mountains()
	flurry = Garenne.snowfall(self, LAST + Vector3(-6, 12, -3), Vector3(62, 3, 20), 1100)
	flurry.emitting = false


## La voiture part, avec une caméra à côté d'elle, jusqu'à ce qu'on lui retire « eye ».
func ride(what: Node3D, camera: Camera3D) -> void:
	car = what
	eye = camera
	_wheels = car.find_children("Roue*", "MeshInstance3D", true, false)
	car.position = Vector3(LAST_GREEN - LAP, 0, LANE)
	# Ses flocons roulent avec elle : le retour en arrière ne les bouge pas.
	_flakes = Garenne.snowfall(car, Vector3(0, 5, -4), Vector3(16, 5, 16), 260)
	_flakes.local_coords = true
	_flakes.emitting = false
	_flakes.lifetime = 2.2
	_flakes.direction = Vector3(0, -0.12, 1)
	_flakes.spread = 5.0
	_flakes.initial_velocity_min = 10.0
	_flakes.initial_velocity_max = 12.5
	_process(0.0)


func _process(delta: float) -> void:
	if not eye:
		return
	_way += SPEED * delta
	var x := car.position.x + SPEED * delta
	if waiting and x > LAST_GREEN or x > ALL_WHITE + LAP:
		x -= LAP
	car.position = Vector3(x, 0.02 * sin(_way * 9.0), LANE)
	for wheel: Node3D in _wheels:
		wheel.rotation.x = -_way / 0.62
	if x > (FROST + WHITE) / 2.0:
		_flakes.emitting = true
	eye.global_transform = car.global_transform * chase


static func _cold(x: float) -> float:
	return clampf((x - FROST) / (WHITE - FROST), 0.0, 1.0)


func _ground() -> void:
	var wide := int(UNTIL - FROM)
	var deep := int(EDGES.y - EDGES.x)
	var made := Image.create(wide * GRAIN, deep * GRAIN, false, Image.FORMAT_RGB8)
	var luck := FastNoiseLite.new()
	luck.seed = 4
	luck.frequency = 0.08
	for y in made.get_height():
		var z := float(y) / GRAIN + EDGES.x
		for x in made.get_width():
			# Un tour de cercle par LAP : le motif se referme sur lui-même.
			var a := TAU * x / (LAP * GRAIN)
			var n := luck.get_noise_3d(cos(a) * LAP * GRAIN / TAU, sin(a) * LAP * GRAIN / TAU, y)
			var white := n * 0.5 + 0.5 < _cold(float(x) / GRAIN + FROM) * 1.5 - 0.25
			var road := absf(z) < 2.9 + n * 0.8
			var rut := absf(absf(z - LANE) - 1.1) < 0.3
			var hue := Color("e6eefa") if white else Color("5d9c55") if n > 0.12 else Color("6cb060")
			if road:
				hue = (Color("9fb2d2") if rut else Color("bccde6")) if white else (Color("8f6d49") if rut else Color("a9855a"))
			made.set_pixel(x, y, hue)
	var field := PlaneMesh.new()
	field.size = Vector2(wide, deep)
	field.subdivide_width = 170
	field.subdivide_depth = 40
	var paint := Props.material(Color.WHITE).duplicate() as ShaderMaterial
	paint.set_shader_parameter("use_tex", true)
	paint.set_shader_parameter("albedo_tex", ImageTexture.create_from_image(made))
	var sheet := MeshInstance3D.new()
	sheet.mesh = field
	sheet.position = Vector3((FROM + UNTIL) / 2.0, 0, (EDGES.x + EDGES.y) / 2.0)
	sheet.material_override = paint
	sheet.extra_cull_margin = 60.0
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)


## Poteau du télégraphe : ils défilent derrière la voiture, et leur fil relie les villages.
func _post(x: float) -> void:
	var foot := Vector3(x, 0, -5.6)
	Props.part(self, "drum", foot + Vector3.UP * 2.6, Vector3(0.2, 5.2, 0.2), Burrow.BARK)
	Props.part(self, "box", foot + Vector3.UP * 4.8, Vector3(0.14, 0.14, 1.5), Burrow.BARK)
	for z: float in [-0.6, 0.6]:
		var top := foot + Vector3(0, 4.98, z)
		Props.part(self, "ball", top, Vector3.ONE * 0.2, Color("dfe7f2"))
		var line := PackedVector3Array()
		for k in 5:
			line.append(top + Vector3(15.0 * k / 4.0, -0.75 * sin(PI * k / 4.0), 0))
		Props.root(self, line, 0.035, 0.035, Color("2a2438"))
	if _cold(x) > 0.5:
		Props.part(self, "ball", foot + Vector3.UP * 5.2, Vector3(0.4, 0.22, 0.4), Color.WHITE)
		Props.part(self, "ball", foot + Vector3.UP * 4.9, Vector3(0.26, 0.14, 1.6), Color.WHITE)


## Une borne kilométrique, coiffée de jaune, puis de neige.
func _stone(at: Vector3) -> void:
	Props.part(self, "box", at + Vector3.UP * 0.28, Vector3(0.42, 0.56, 0.24), Color("f4efe2"))
	var cap := Props.part(self, "drum", at + Vector3.UP * 0.56, Vector3(0.42, 0.24, 0.42), Color.WHITE if _cold(at.x) > 0.5 else Color("f0b53a"))
	cap.rotation.x = PI / 2.0


func _woods() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 8
	for i in 21:
		# Rien entre la caméra, qui suit du côté droit, et la voiture.
		var spot := Vector3(dice.randf() * LAP, 0, -dice.randf_range(8.0, 46.0) if i % 4 else dice.randf_range(12.0, 33.0))
		var big := dice.randf_range(0.9, 1.8)
		var hardy := dice.randf()
		for lap in int((UNTIL - FROM) / LAP):
			var pine := PineTree.new()
			add_child(pine)
			pine.position = spot + Vector3(FROM + LAP * lap, 0, 0)
			pine.rotation.y = i * 2.4
			pine.scale = Vector3.ONE * big
			if hardy < _cold(pine.position.x) * 1.4 - 0.2:
				Garenne.whiten(pine)


func _mountains() -> void:
	for i in int((UNTIL - FROM) / 22.5):
		var peak := MeshInstance3D.new()
		peak.mesh = Props.rock(i % 2 * 3)
		peak.position = Vector3(FROM + 22.5 * i, 3.0, -68.0 - 7.0 * (i % 2))
		var big := 11.0 + 7.0 * (i % 2)
		peak.scale = Vector3(big * 1.4, big, big * 1.2)
		peak.rotation.y = 1.9 * (i % 2)
		peak.material_override = Garenne.cliff() if _cold(peak.position.x) > 0.3 else Props.material(Color("4f7a62"))
		peak.extra_cull_margin = 80.0
		add_child(peak)
