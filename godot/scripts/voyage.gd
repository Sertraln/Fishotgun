class_name Voyage
extends Node3D
## La route de nuit entre le village et Garenne-les-Neiges (epilogue.gd) : elle file droit vers +X, et en
## chemin l'herbe devient neige. Un décor à part, loin de tout ; rien de solide, personne n'y joue.

const FAR := Vector3(-1200, 0, -900)
const SIZE := Vector2(340, 130)
## Pixels du sol par mètre.
const GRAIN := 2
## Les premières plaques de neige, et là où il n'y a plus qu'elle.
const FROST := -34.0
const WHITE := 34.0
## La voie de droite.
const LANE := 1.15


func _ready() -> void:
	name = "Route"
	_ground()
	for i in 22:
		_post(-165.0 + 15.0 * i)
	for i in 17:
		_stone(Vector3(-160.0 + 20.0 * i, 0, 3.7))
	Garenne.board(self, Vector3(-88, 0, 4.7), 0.42, "Garenne-les-Neiges", "120 km", false)
	Garenne.board(self, Vector3(84, 0, 4.7), -0.55, "Garenne-les-Neiges", "2 km", true)
	Props.batch(self)
	_woods()
	_mountains()
	Garenne.snowfall(self, Vector3(78, 12, 2), Vector3(62, 3, 20), 1100)


static func _cold(x: float) -> float:
	return clampf((x - FROST) / (WHITE - FROST), 0.0, 1.0)


func _ground() -> void:
	var made := Image.create(int(SIZE.x) * GRAIN, int(SIZE.y) * GRAIN, false, Image.FORMAT_RGB8)
	var luck := FastNoiseLite.new()
	luck.seed = 4
	luck.frequency = 0.08
	for y in made.get_height():
		var z := float(y) / GRAIN - SIZE.y / 2.0
		for x in made.get_width():
			var n := luck.get_noise_2d(x, y)
			var white := n * 0.5 + 0.5 < _cold(float(x) / GRAIN - SIZE.x / 2.0) * 1.5 - 0.25
			var road := absf(z) < 2.9 + n * 0.8
			var rut := absf(absf(z - LANE) - 1.1) < 0.3
			var hue := Color("e6eefa") if white else Color("5d9c55") if n > 0.12 else Color("6cb060")
			if road:
				hue = (Color("9fb2d2") if rut else Color("bccde6")) if white else (Color("8f6d49") if rut else Color("a9855a"))
			made.set_pixel(x, y, hue)
	var field := PlaneMesh.new()
	field.size = SIZE
	field.subdivide_width = 110
	field.subdivide_depth = 40
	var paint := Props.material(Color.WHITE).duplicate() as ShaderMaterial
	paint.set_shader_parameter("use_tex", true)
	paint.set_shader_parameter("albedo_tex", ImageTexture.create_from_image(made))
	var sheet := MeshInstance3D.new()
	sheet.mesh = field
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
	for i in 150:
		# Rien entre la caméra, qui suit du côté droit, et la voiture.
		var z := -dice.randf_range(8.0, 46.0) if i % 4 else dice.randf_range(12.0, 40.0)
		var pine := PineTree.new()
		add_child(pine)
		pine.position = Vector3(dice.randf_range(-165.0, 165.0), 0, z)
		pine.rotation.y = i * 2.4
		pine.scale = Vector3.ONE * dice.randf_range(0.9, 1.8)
		if dice.randf() < _cold(pine.position.x) * 1.4 - 0.2:
			Garenne.whiten(pine)


func _mountains() -> void:
	for i in 16:
		var x := -165.0 + 22.0 * i
		var big := 11.0 + 9.0 * fposmod(sin(i * 4.3) * 31.0, 1.0)
		var peak := MeshInstance3D.new()
		peak.mesh = Props.rock(i % 5)
		peak.position = Vector3(x, 3.0, -68.0 - 6.0 * (i % 3))
		peak.scale = Vector3(big * 1.3, big, big * 1.2)
		peak.rotation.y = i * 1.9
		peak.material_override = Garenne.cliff() if _cold(x) > 0.3 else Props.material(Color("4f7a62"))
		peak.extra_cull_margin = 80.0
		add_child(peak)
