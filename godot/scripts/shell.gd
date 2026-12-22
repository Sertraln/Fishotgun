class_name Shell
extends Interactable
## Trouvaille de plage à ramasser : Saint-Jacques, conque, nautile ou étoile de mer.

signal picked(kind: String)

const KINDS := ["une coquille Saint-Jacques", "une conque", "un nautile", "une étoile de mer"]
const CREAM := Color("fff0d6")
static var _meshes := {}


func _ready() -> void:
	prompt = "[E]   Ramasser"
	radius = 1.6
	super._ready()
	var kind := randi() % KINDS.size()
	# Trois livrées par modèle.
	var look := randi() % 3
	var mi := MeshInstance3D.new()
	mi.mesh = model(kind, look)
	# La Saint-Jacques est appuyée face à la caméra, les autres sont tombées n'importe comment.
	mi.rotation = Vector3(0.42, randf_range(-0.7, 0.7), 0) if kind == 0 else Vector3(0, randf() * TAU, 0)
	add_child(mi)
	Toon.apply(mi)
	mi.get_surface_override_material(0).next_pass = Toon.line(3.0)
	var shadow := Toon.blob_shadow(0.9)
	shadow.position.y = -0.02
	add_child(shadow)
	interacted.connect(func(_by):
		picked.emit(KINDS[kind])
		queue_free())


static func model(kind: int, look: int) -> Mesh:
	var key := Vector2i(kind, look)
	if not _meshes.has(key):
		var clay := Weapons.Clay.new()
		match kind:
			0: _scallop(clay, [Color("ff8f86"), Color("ffb45e"), Color("c58be0")][look])
			1: _conch(clay, [Color("f2a65a"), Color("e98ea8"), Color("7fb9c9")][look])
			2: _nautilus(clay, [Color("d8653f"), Color("8a5fb8"), Color("3f8f9e")][look])
			3: _star(clay, [Color("f4743b"), Color("e8506e"), Color("5d86e0")][look])
		_meshes[key] = clay.bake()
	return _meshes[key]


## Éventail bombé à neuf côtes, avec des anneaux de croissance et ses deux oreilles.
static func _scallop(c: Weapons.Clay, tint: Color) -> void:
	const RIBS := 9
	const ROWS := 6
	var point := func(i: int, j: int) -> Vector3:
		var a := lerpf(-1.12, 1.12, i / float(RIBS * 2))
		var t := j / float(ROWS)
		var ridge := 1.0 if i % 2 else 0.0
		var r := 0.62 * t * (1.0 + 0.06 * ridge * t)
		return Vector3(sin(a) * r, 0.05 + 0.17 * sin(minf(t * 1.15, 1.0) * PI * 0.92) * (1.0 - 0.35 * absf(a) / 1.12) + 0.05 * ridge * t, 0.24 - cos(a) * r)
	for j in ROWS:
		for i in RIBS * 2:
			var p := [point.call(i, j), point.call(i + 1, j), point.call(i + 1, j + 1), point.call(i, j + 1)]
			var n: Vector3 = (p[2] - p[0]).cross(p[1] - p[3]).normalized()
			n *= signf(n.y) if n.y != 0.0 else 1.0
			c._quad(p, [n, n, n, n], CREAM if j in [2, 4] else tint.lightened(0.16) if i % 2 else tint)
	for s: float in [-1.0, 1.0]:
		c.fin([Vector3(0, 0.05, 0.32), Vector3(s * 0.24, 0.05, 0.34), Vector3(s * 0.20, 0.07, 0.12), Vector3(0, 0.07, 0.14)], 0.07, tint.darkened(0.12))


## Tours de spire empilés, qui finissent en pointe, et un grand pavillon rose.
static func _conch(c: Weapons.Clay, tint: Color) -> void:
	var rings: Array = []
	var wide := 0.30
	var z := 0.12
	for i in 6:
		rings.append([Vector3(0, 0.27, z), wide, wide, CREAM if i % 2 else tint])
		rings.append([Vector3(0, 0.27, z - wide * 0.55), wide * 0.72, wide * 0.72, tint.darkened(0.15)])
		z -= wide * 0.62
		wide *= 0.72
	rings.append([Vector3(0, 0.27, z - 0.06), 0.0, 0.0, tint])
	c.tube(rings, 10)
	c.tube([[Vector3(0, 0.27, 0.12), 0.30, 0.30, tint], [Vector3(0.02, 0.24, 0.36), 0.22, 0.22, tint], [Vector3(0.04, 0.2, 0.62), 0.07, 0.07, CREAM], [Vector3(0.04, 0.2, 0.66), 0.0, 0.0, CREAM]], 10)
	# Pointes sur le grand tour.
	for i in 4:
		var way := Vector3(cos(i * 0.8 + 0.35), sin(i * 0.8 + 0.35), 0)
		c.tube([[Vector3(0, 0.27, 0.10) + way * 0.25, 0.085, 0.085, tint], [Vector3(0, 0.27, 0.07) + way * 0.37, 0.0, 0.0, CREAM]], 6)
	c.ball(Vector3(0.20, 0.2, 0.26), Vector3(0.13, 0.17, 0.30), Color("ffb3ad"), Color("ffb3ad"), 9)


## Une spirale qui s'élargit, rayée, d'où dépasse l'ouverture nacrée.
static func _nautilus(c: Weapons.Clay, tint: Color) -> void:
	var rings: Array = []
	for i in 27:
		var a := i * 0.40
		var r := 0.045 * exp(0.205 * a)
		var fat := 0.03 + r * 0.60
		rings.append([Vector3(cos(a) * r, 0.42 + sin(a) * r, 0), fat, fat * 0.95, (tint if (i / 2) % 2 else CREAM) if i > 7 else tint])
	c.tube(rings, 9)
	var mouth: Vector3 = rings[-1][0]
	var out: Vector3 = (rings[-1][0] - rings[-2][0]).normalized()
	c.tube([[mouth - out * 0.02, 0.27, 0.25, CREAM], [mouth + out * 0.05, 0.29, 0.27, CREAM], [mouth + out * 0.055, 0.21, 0.19, Color("ffd2c4")], [mouth - out * 0.04, 0.0, 0.0, Color("e59a90")]], 9)


## Cinq bras dodus, un peu relevés, avec une rangée de boutons clairs.
static func _star(c: Weapons.Clay, tint: Color) -> void:
	c.ball(Vector3(0, 0.10, 0), Vector3(0.24, 0.15, 0.24), tint, tint.darkened(0.2), 10)
	for i in 5:
		var way := Vector3(cos(i * TAU / 5.0), 0, sin(i * TAU / 5.0))
		var bend := way.rotated(Vector3.UP, 0.5)
		var path := [way * 0.1, way * 0.3, way * 0.46 + bend * 0.02, way * 0.58 + bend * 0.07]
		c.tube([[path[0] + Vector3.UP * 0.1, 0.17, 0.12, tint], [path[1] + Vector3.UP * 0.1, 0.145, 0.105, tint], [path[2] + Vector3.UP * 0.09, 0.105, 0.08, tint.lightened(0.12)],
			[path[3] + Vector3.UP * 0.1, 0.05, 0.05, tint.lightened(0.22)], [path[3] + way * 0.05 + Vector3.UP * 0.11, 0.0, 0.0, CREAM]], 8)
		for k in 3:
			c.ball(way * (0.20 + k * 0.13) + Vector3.UP * (0.205 - k * 0.018), Vector3.ONE * (0.042 - k * 0.007), CREAM, CREAM, 6)
	for k in 3:
		c.ball(Vector3(cos(k * TAU / 3.0), 0, sin(k * TAU / 3.0)) * 0.09 + Vector3.UP * 0.24, Vector3.ONE * 0.04, CREAM, CREAM, 6)
