class_name Burrow
extends Node3D
## Le terrier familial, vu du dehors : une colline modelée d'un seul tenant, qui bombe autour de chaque
## fenêtre, une porte ronde sous son arche de pierre, une cheminée qui fume et un potager.
## mound() sert aussi à la ville de la scène de fin (garenne.gd), sous la neige.

## Où il est posé : à l'écart de la place, entre le chemin de l'ouest et le lac ; la porte regarde vers +Z.
const SPOT := Vector3(-54.5, 0, -19.6)
const GRASS := Color("8ad06b")
const DARK_GRASS := Color("5fa652")
const EARTH := Color("8a5f42")
const BARK := Color("6d4630")
const PLANK := Color("b9793f")
const STONE := Color("b3a596")
const SNOW := Color("e9f1fb")
## Une fenêtre sans lumière derrière.
const DARK := Color("37414f")
## Devant de la porte.
const DOOR := 3.95
## Une colline par famille : ses bosses [milieu, rayons], fondues sur MELT mètres, ses fenêtres [milieu du carreau,
## orientation, rayon] et ses cheminées (x, z). La dernière bosse est toujours le porche, au-dessus de la porte.
const PORCH := [Vector3(0, 1.45, 2.05), Vector3(2.5, 2.4, 1.75)]
const FORMS := {
	# Chez nous : une grosse colline et deux ailes.
	"clapier": {"lumps": [[Vector3(0, 0, -0.6), Vector3(4.8, 3.95, 4.2)], [Vector3(-3.0, -0.2, 0.6), Vector3(2.5, 2.5, 2.5)],
		[Vector3(3.1, -0.2, 0.5), Vector3(2.5, 2.4, 2.5)], [Vector3(0.4, 0, -3.2), Vector3(3.0, 2.3, 2.3)], PORCH],
		"windows": [[Vector3(-3.25, 1.45, 3.0), -0.5, 0.56], [Vector3(3.25, 1.45, 2.9), 0.5, 0.56], [Vector3(-1.75, 3.62, 1.75), -0.32, 0.36]],
		"flues": [Vector2(-1.9, -1.4)]},
	# Papy : une butte haute et ronde, que son vieux chêne tient dans ses racines.
	"papy": {"lumps": [[Vector3(0, 0, -0.9), Vector3(4.7, 4.7, 4.3)], [Vector3(-3.4, -0.3, 0.2), Vector3(2.3, 1.9, 2.4)], [Vector3(2.6, 0, -2.2), Vector3(3.2, 3.2, 2.8)], PORCH],
		"windows": [[Vector3(-3.25, 1.45, 2.7), -0.55, 0.56], [Vector3(3.15, 1.6, 2.6), 0.55, 0.56]],
		"flues": [Vector2(2.7, -1.5)]},
	# Gibelotte : une tour, pour voir loin.
	"gibelotte": {"lumps": [[Vector3(0.5, 0, -0.8), Vector3(4.0, 3.7, 3.7)], [Vector3(-2.7, 0, -0.7), Vector3(2.15, 6.2, 2.15)], [Vector3(3.0, -0.2, 0.0), Vector3(2.1, 1.9, 2.2)], PORCH],
		"windows": [[Vector3(-2.75, 1.5, 1.4), -0.25, 0.5], [Vector3(3.2, 1.35, 2.2), 0.5, 0.46], [Vector3(-2.75, 4.35, 1.0), 0.0, 0.44]],
		"flues": [Vector2(2.2, -1.6)]},
	# Les Lardon : on a rajouté une chambre à chaque portée.
	"lardon": {"lumps": [[Vector3(0, 0, -0.8), Vector3(3.9, 4.5, 3.8)], [Vector3(-4.4, -0.2, -0.3), Vector3(2.5, 3.3, 2.9)], [Vector3(4.3, -0.2, -0.2), Vector3(2.7, 2.7, 2.8)], [Vector3(7.0, -0.3, -0.5), Vector3(1.9, 2.0, 2.0)], PORCH],
		"windows": [[Vector3(-4.5, 1.35, 2.4), -0.25, 0.5], [Vector3(4.2, 1.3, 2.4), 0.2, 0.5], [Vector3(-4.4, 2.75, 1.5), -0.2, 0.28], [Vector3(-1.7, 3.75, 1.6), -0.3, 0.3], [Vector3(1.7, 3.75, 1.6), 0.3, 0.3], [Vector3(7.2, 0.95, 1.4), 0.35, 0.32]],
		"flues": [Vector2(-1.2, -1.9), Vector2(4.6, -1.3)]},
	# Madame Échalote : un bulbe, pointe comprise.
	"echalote": {"lumps": [[Vector3(0, 0, -0.6), Vector3(3.9, 3.3, 3.8)], [Vector3(0, 2.2, -0.8), Vector3(2.5, 2.7, 2.4)], [Vector3(0.1, 4.3, -0.9), Vector3(1.15, 1.9, 1.15)], [Vector3(0.35, 6.0, -0.95), Vector3(0.42, 1.0, 0.42)], PORCH],
		"windows": [[Vector3(-3.1, 1.4, 2.0), -0.6, 0.5], [Vector3(3.1, 1.4, 2.0), 0.6, 0.5], [Vector3(0.05, 4.05, 1.0), 0.0, 0.34]],
		"flues": [Vector2(-1.9, -2.0)]},
}
const MELT := 0.7
static var _hills := {}
static var _panes := {}
static var _pane: ArrayMesh

var world: Node3D


func plant(w: Node3D) -> void:
	world = w
	name = "Burrow"
	w.add_child(self)
	global_position = SPOT
	bed = _sit(BED)
	mound(self, Color("c65a3c"))
	Transition.breathe()
	_garden()
	Transition.breathe()
	Props.batch(self)
	Transition.breathe()
	# On se cogne à la colline telle qu'on la voit, à son arche, et au bord du potager.
	Props._fit(Props.obstacle(self), skin())
	for block: Array in [[Vector3(0, 1.55, 3.35), Vector3(4.1, 3.1, 1.15)], [bed + Vector3(0, 0.06, 0), Vector3(3.4, 0.5, 2.6)], [bed + Vector3(0.7, 0.2, 1.75), Vector3(0.6, 0.5, 0.5)]]:
		var form := BoxShape3D.new()
		form.size = block[1]
		Props._fit(Props.obstacle(self), form, block[0])
	Props.pillar(self, POST, 0.2, 1.2)
	var door := Interactable.new()
	door.name = "Door"
	door.prompt = "[E]   Rentrer au terrier"
	door.radius = 2.6
	add_child(door)
	door.position = Vector3(0, 1, DOOR + 0.6)
	door.interacted.connect(func(_by): enter())


## La boîte aux lettres, au bord de l'allée.
const POST := Vector3(1.75, 0, 7.0)
## Le potager, contre le flanc gauche.
const BED := Vector3(-7.9, 0, 2.6)
var bed: Vector3


## Posé sur le vrai sol : le pré monte un peu autour de la colline.
func _sit(p: Vector3) -> Vector3:
	var here := to_global(p)
	return Vector3(p.x, p.y + world.ground_height(here.x, here.z) - global_position.y, p.z)


## Là où l'on se tient en sortant.
func doorstep() -> Vector3:
	return global_position + Vector3(0, 0.25, DOOR + 1.6)


func enter() -> void:
	if world.fishing or world.travelling or world.interior or Transition.busy or world.held_up():
		return
	world.player.set_controls_enabled(false)
	Music.sfx("knock")
	await Transition.play(func(): world.settle_in(Den.new()))
	world.player.set_controls_enabled(true)


## Distance à la surface de la colline (négative dedans).
static func _field(p: Vector3, form: String) -> float:
	var near := 99.0
	var lumps: Array = FORMS[form].lumps
	var holes: Array = FORMS[form].windows
	for i in lumps.size() + holes.size():
		var middle: Vector3
		var size: Vector3
		if i < lumps.size():
			middle = lumps[i][0]
			size = lumps[i][1]
		else:
			var hole: Array = holes[i - lumps.size()]
			size = Vector3.ONE * (hole[2] * 1.75)
			middle = hole[0] - Vector3(sin(hole[1]), 0.12, cos(hole[1])) * size.x
		var q := p - middle
		var k := (q / size).length()
		var d := k * (k - 1.0) / maxf((q / (size * size)).length(), 0.0001)
		var mix := clampf(0.5 + 0.5 * (near - d) / MELT, 0.0, 1.0)
		near = lerpf(near, d, mix) - MELT * mix * (1.0 - mix)
	return near


## La colline en dur, aux proportions « size ».
static func skin(size := Vector3.ONE, form := "clapier") -> ConcavePolygonShape3D:
	var faces := Transform3D(Basis.from_scale(size), Vector3.ZERO) * _hill_mesh(form).get_faces()
	# Le maillage est tourné vers le dedans, et un mur n'arrête que ceux qui arrivent devant lui.
	faces.reverse()
	var made := ConcavePolygonShape3D.new()
	made.set_faces(faces)
	return made


## Où l'on touche la colline en avançant de « from » vers « way ».
static func _reach(from: Vector3, way: Vector3, form: String) -> Vector3:
	for i in 40:
		var d := _field(from, form)
		if d < 0.012:
			break
		from += way * d * 0.9
	return from


## Le point de la colline au-dessus de (x, z), « lift » mètres plus haut ; jamais sous le pré.
static func _top(x: float, z: float, form: String, lift := 0.0) -> Vector3:
	var hit := _reach(Vector3(x, 8, z), Vector3.DOWN, form)
	return Vector3(x, maxf(hit.y, 0.0) + lift, z)


static func _hill_mesh(form: String) -> ArrayMesh:
	if not _hills.has(form):
		var made := SurfaceTool.new()
		made.begin(Mesh.PRIMITIVE_TRIANGLES)
		var around := 84
		var rings := 28
		for ring in rings + 1:
			var up := lerpf(PI / 2.0, -0.22, float(ring) / rings)
			for k in around:
				var a := TAU * k / around
				var way := Vector3(cos(a) * cos(up), sin(up), sin(a) * cos(up))
				made.add_vertex(_reach(Vector3(0, 0.2, -0.3) + way * 11.0, -way, form))
		for ring in rings:
			for k in around:
				var a := ring * around + k
				var b := ring * around + (k + 1) % around
				for corner: int in [a, b, a + around, b, b + around, a + around]:
					made.add_index(corner)
		made.generate_normals()
		_hills[form] = made.commit()
	return _hills[form]


## Une couronne de pierres taillées, dans le plan d'un cadre ; « flat » : jusqu'où elle descend.
static func _arch(frame: Node3D, middle: Vector3, radius: float, stone: Vector3, count: int, snow: bool, flat := -9.0) -> void:
	for i in count:
		var a := PI / 2.0 + TAU * i / count
		var at := middle + Vector3(cos(a), sin(a), 0) * radius
		if at.y < flat:
			continue
		var luck := fposmod(sin(i * 12.9 + radius * 7.0) * 437.5, 1.0)
		var color: Color = [STONE, STONE.darkened(0.12), STONE.lightened(0.12)][i % 3]
		# La clé de voûte, un peu plus grande que ses voisines.
		var grown := 1.06 if i == 0 else 0.94 + 0.14 * luck
		var block := Props.part(frame, "box", at + Vector3(0, 0, 0.05 * luck), stone * Vector3(grown, 1.0, grown), color)
		block.rotation.z = a
		block.material_override = Props.stone(color)
		if snow and sin(a) > 0.35:
			Props.part(frame, "ball", at + Vector3(cos(a), sin(a), 0) * stone.x * 0.55, Vector3(stone.y * 1.25, 0.16, stone.z * 0.95), SNOW).rotation.z = a - PI / 2.0


## La colline et sa porte, sans rien de solide : « paint » est la couleur de la porte ; « lived » : quelqu'un y habite.
static func mound(root: Node3D, paint: Color, snow := false, lived := true, form := "clapier") -> void:
	var hill := MeshInstance3D.new()
	hill.mesh = _hill_mesh(form)
	hill.material_override = Props.stone(SNOW, 0.18) if snow else Props.stone(GRASS)
	hill.extra_cull_margin = 4.0
	root.add_child(hill)
	_door(root, paint, lived)
	_arch(root, Vector3(0, 1.42, 3.42), 1.72, Vector3(0.52, 0.66, 0.95), 16, snow, 0.0)
	_eave(root, form, snow)
	for hole: Array in FORMS[form].windows:
		_porthole(root, hole[0], hole[1], hole[2], paint, snow, lived, form)
	for flue: Vector2 in FORMS[form].flues:
		_chimney(root, flue, snow, lived, form)
	_meadow(root, snow, form)


## Le bord du toit, au-dessus de l'arche : un gros rouleau d'herbe d'un seul tenant, qui retombe en festons sur les pierres.
## Sous la neige, le même rouleau, blanc, et l'eau a gelé dessous.
static func _eave(root: Node3D, form: String, snow: bool) -> void:
	var middle := Vector2(0, 1.42)
	for layer in 2:
		var tint := (SNOW if layer else SNOW.darkened(0.08)) if snow else (GRASS.lightened(0.10) if layer else DARK_GRASS)
		var made := SurfaceTool.new()
		made.begin(Mesh.PRIMITIVE_TRIANGLES)
		var columns := 96
		for i in columns + 1:
			var t := float(i) / columns
			var a := lerpf(-0.02, PI + 0.02, t)
			var out := Vector2(cos(a), sin(a))
			# Huit festons dessous, sept plus courts dessus, décalés : ni l'un ni l'autre ne fait des dents.
			var wave := absf(sin((t * (8.0 - layer) + 0.5 * layer) * PI))
			var hang := lerpf(0.05, [0.40, 0.17][layer], pow(wave, 0.6)) * smoothstep(0.0, 0.12, minf(t, 1.0 - t))
			var fat := smoothstep(0.0, 0.10, minf(t, 1.0 - t))
			var front := 3.98 + 0.05 * layer
			var back := middle + out * 5.0
			var root_ := _reach(Vector3(back.x, back.y, 2.7), Vector3(-out.x, -out.y, 0), form)
			var rim := func(far: float, z: float) -> Vector3: return Vector3(middle.x + out.x * far, middle.y + out.y * far, z)
			for one: Vector3 in [root_ - Vector3(out.x, out.y, 0) * 0.12, rim.call(2.08 + 0.26 * fat, 3.35), rim.call(2.06 + 0.24 * fat, front - 0.18), rim.call(2.04 + 0.10 * fat, front), rim.call(2.04 - hang, front + 0.01), rim.call(2.03 - hang, front - 0.05), rim.call(2.02, front - 0.09)]:
				made.set_smooth_group(0)
				made.add_vertex(one)
		for i in columns:
			for k in 6:
				var c := i * 7 + k
				for corner: int in [c, c + 7, c + 1, c + 7, c + 8, c + 1]:
					made.add_index(corner)
		made.generate_normals()
		var view := MeshInstance3D.new()
		view.mesh = made.commit()
		view.material_override = Props.stone(tint, 0.18 if snow else 0.45)
		root.add_child(view)
	if snow:
		for i in 9:
			var a := lerpf(0.55, PI - 0.55, i / 8.0)
			Props.turned(root, [Vector2(0, -0.30 - 0.12 * (i % 3)), Vector2(0.055, 0)], Vector3(cos(a) * 1.92, 1.42 + sin(a) * 1.92 - 0.10, 3.96), Color("bfe3f7"), 6)


## Ce qui pousse dessus : trois bouquets et deux champignons, pas plus ; ou des congères.
static func _meadow(root: Node3D, snow: bool, form: String) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = form.hash()
	var taken: Array[Vector3] = [Vector3(0, 2.6, 2.6)]
	for hole: Array in FORMS[form].windows:
		taken.append(Vector3(hole[0].x, hole[0].z, 1.25))
	for flue: Vector2 in FORMS[form].flues:
		taken.append(Vector3(flue.x, flue.y, 1.1))
	if form == "papy":
		taken.append(Vector3(-0.9, -1.4, 2.4))
	var made := 0
	for tries in 200:
		if made == (9 if snow else 5):
			break
		var a := dice.randf() * TAU
		var spot := Vector2(cos(a) * 4.0, -0.6 + sin(a) * 3.4) * sqrt(dice.randf())
		var at := _top(spot.x, spot.y, form, -0.04)
		# Ni dans une fenêtre, ni sur une pente raide où la tige sortirait de travers.
		if taken.any(func(one): return spot.distance_to(Vector2(one.x, one.y)) < one.z) or at.y < 0.8 or absf(_top(spot.x + 0.4, spot.y, form).y - _top(spot.x - 0.4, spot.y, form).y) > 0.75:
			continue
		taken.append(Vector3(spot.x, spot.y, 1.5))
		made += 1
		if snow:
			Props.part(root, "ball", at, Vector3(1.0, 0.24, 0.8) * dice.randf_range(0.8, 1.3), Color.WHITE)
		elif made > 3:
			var tall := dice.randf_range(0.28, 0.4)
			Props.part(root, "drum", at + Vector3.UP * tall * 0.5, Vector3(0.14, tall, 0.14), Color("f7ead2"))
			Props.part(root, "ball", at + Vector3.UP * tall, Vector3(0.50, 0.34, 0.50), Color("d5473d"))
			for k in 4:
				Props.part(root, "ball", at + Vector3(0.15 * cos(k * 1.6 + 0.4), tall + 0.115, 0.15 * sin(k * 1.6 + 0.4)), Vector3(0.10, 0.06, 0.10), Color("fff4d6"))
		else:
			var tint: Color = [Color("fff4d6"), Color("ffd35e"), Color("f79ab4"), Color("b99af0")][(made + form.length()) % 4]
			for k in 5:
				var turn := k * TAU / 5.0 + made
				var stem := _top(at.x + (0.30 * cos(turn) if k else 0.0), at.z + (0.30 * sin(turn) if k else 0.0), form)
				var tall := 0.30 if k else 0.42
				Props.part(root, "drum", stem + Vector3.UP * tall * 0.5, Vector3(0.05, tall, 0.05), DARK_GRASS)
				Props.part(root, "ball", stem + Vector3.UP * tall, Vector3(0.24, 0.13, 0.24), tint)
				Props.part(root, "ball", stem + Vector3.UP * (tall + 0.05), Vector3(0.10, 0.09, 0.10), Color("e39a34"))


static func _door(root: Node3D, paint: Color, lived := true) -> void:
	var middle := Vector3(0, 1.42, DOOR - 0.2)
	var disc := func(size: float, z: float, thick: float, color: Color):
		Props.part(root, "drum", middle + Vector3(0, 0, z), Vector3(size, thick, size), color).rotation.x = PI / 2
	disc.call(3.0, -0.12, 0.36, BARK)
	disc.call(2.72, 0.0, 0.3, Color("8f5c36"))
	disc.call(2.46, 0.06, 0.26, Color("3b2320"))
	# Derrière le battant, la lumière de la maison ; on ne la voit que porte ouverte.
	Props.part(root, "drum", middle + Vector3(0, 0, 0.17), Vector3(2.3, 0.06, 2.3), Color("ffb75e"), true).rotation.x = PI / 2
	Props.part(root, "drum", middle + Vector3(0, -0.25, 0.185), Vector3(1.7, 0.06, 1.7), Color("ffdf9a"), true).rotation.x = PI / 2
	# Le battant : tout ce qui tourne avec la porte, gonds à gauche (epilogue.gd l'ouvre).
	var leaf := Node3D.new()
	leaf.name = "Battant"
	root.add_child(leaf)
	leaf.position = middle + Vector3(-1.17, 0, 0.2)
	root = leaf
	middle = Vector3(1.17, 0, -0.17)
	Props.part(root, "drum", middle + Vector3(0, 0, 0.13), Vector3(2.34, 0.18, 2.34), paint).rotation.x = PI / 2
	# Au dos, deux traverses : on le voit quand la porte est ouverte.
	for y: float in [-0.55, 0.55]:
		Props.part(root, "box", middle + Vector3(0, y, 0.03), Vector3(1.9, 0.2, 0.05), paint.darkened(0.35))
	# Les planches, le hublot, la poignée au milieu comme chez tous les lapins sérieux.
	for i in 5:
		var x := -0.78 + 0.39 * i
		Props.part(root, "box", middle + Vector3(x, 0, 0.222), Vector3(0.035, 2.0 * sqrt(1.0 - pow(x / 1.17, 2)) * 1.12, 0.012), paint.darkened(0.34))
	for y: float in [-0.62, 0.62]:
		Props.part(root, "box", middle + Vector3(0, y, 0.235), Vector3(1.9, 0.15, 0.03), Color("4a3a3c"))
		for x: float in [-0.75, 0.0, 0.75]:
			Props.part(root, "ball", middle + Vector3(x, y, 0.25), Vector3.ONE * 0.09, Color("d8a24a"))
	Props.part(root, "drum", middle + Vector3(0, 0, 0.16), Vector3(0.62, 0.2, 0.62), Color("d8a24a")).rotation.x = PI / 2
	Props.part(root, "drum", middle + Vector3(0, 0, 0.262), Vector3(0.46, 0.02, 0.46), Color("ffe08a") if lived else DARK, lived).rotation.x = PI / 2
	for turn: float in [0.0, PI / 2]:
		Props.part(root, "box", middle + Vector3(0, 0, 0.28), Vector3(0.46, 0.05, 0.02), Color("8f5c36")).rotation.z = turn
	Props.part(root, "ball", middle + Vector3(0.82, -0.1, 0.3), Vector3.ONE * 0.2, Color("ffcc66"), true)
	Props.batch(leaf, [])
	root = leaf.get_parent()
	# Le seuil, puis des pierres plates jusqu'au pré.
	Props.part(root, "box", Vector3(0, 0.07, DOOR + 0.3), Vector3(2.1, 0.16, 0.9), Color("a58f7c")).material_override = Props.stone(Color("a58f7c"))
	for i in 5:
		var slab := Props.part(root, "drum", Vector3(0.22 * sin(i * 2.4), 0.03, DOOR + 1.35 + i * 0.86), Vector3(1.05 - 0.09 * (i % 2), 0.09, 0.66), Color("b3a08c"))
		slab.rotation.y = i * 1.3
		slab.material_override = Props.stone(Color("b3a08c"))
	# La lanterne, à son crochet de fer planté dans l'arche.
	var hook := Vector3(1.98, 2.92, 4.36)
	var iron := Color("4a3a3c")
	Props.root(root, [Vector3(1.55, 2.55, 3.7), Vector3(1.72, 2.98, 4.1), hook + Vector3(0, 0.1, 0), hook], 0.07, 0.05, iron)
	Props.part(root, "box", hook + Vector3(0, -0.36, 0), Vector3(0.24, 0.32, 0.24), Color("ffd07a") if lived else DARK, lived)
	for x: float in [-0.13, 0.13]:
		for z: float in [-0.13, 0.13]:
			Props.part(root, "box", hook + Vector3(x, -0.36, z), Vector3(0.035, 0.36, 0.035), iron)
	Props.part(root, "box", hook + Vector3(0, -0.55, 0), Vector3(0.36, 0.06, 0.36), iron)
	Props.turned(root, [Vector2(0.27, -0.18), Vector2(0.1, 0.0), Vector2(0, 0.02)], hook, iron, 4)
	Props.lamp(root, hook + Vector3(-0.3, -0.4, 0.6), Color("ffc46b"), 5.5, 1.2)


## Une fenêtre ronde dans son œil de pierre, encastrée dans la bosse de la colline.
static func _porthole(root: Node3D, at: Vector3, turn: float, radius: float, paint: Color, snow: bool, lived: bool, form: String) -> void:
	var frame := Node3D.new()
	root.add_child(frame)
	frame.rotation = Vector3(0, turn, 0)
	# Le cadre avance jusqu'à ce que toute sa couronne soit dehors : la colline ne passe plus par-dessus.
	var ahead := frame.basis.z
	for push in 24:
		var sunk := false
		for k in 12:
			var rim := Vector2.from_angle(TAU * k / 12.0) * radius * 1.5
			sunk = sunk or _field(at + frame.basis * Vector3(rim.x, rim.y, 0.12), form) < 0.02
		if not sunk:
			break
		at += ahead * 0.05
	frame.position = at
	var disc := func(size: float, z: float, thick: float, color: Color, neon := false) -> MeshInstance3D:
		var made := Props.part(frame, "drum", Vector3(0, 0, z), Vector3(size, thick, size) * Vector3(radius, 1, radius), color, neon)
		made.rotation.x = PI / 2.0
		return made
	_arch(frame, Vector3(0, 0, -0.42), radius * 1.24, Vector3(0.24 * radius / 0.56, 0.42 * radius / 0.56, 1.15), 11, snow)
	(disc.call(2.14, -0.32, 0.9, PLANK) as MeshInstance3D).material_override = Props.wood(PLANK)
	var view := MeshInstance3D.new()
	view.mesh = _disc()
	view.material_override = _glass(paint, lived)
	view.position.z = 0.142
	view.scale = Vector3(radius * 0.88, radius * 0.88, 1)
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	frame.add_child(view)
	for spin: float in [0.0, PI / 2]:
		Props.part(frame, "box", Vector3(0, 0, 0.17), Vector3(radius * 1.8, 0.075, 0.05), PLANK).rotation.z = spin
	if radius < 0.45:
		return
	# La jardinière, tenue par deux équerres.
	var box := Vector3(0, -radius * 1.52, 0.22)
	for s: float in [-1.0, 1.0]:
		var bracket := Props.part(frame, "box", box + Vector3(0.38 * s, -0.2, -0.12), Vector3(0.08, 0.34, 0.08), BARK)
		bracket.rotation.x = 0.7
	Props.part(frame, "box", box, Vector3(1.16, 0.26, 0.36), paint).material_override = Props.wood(paint)
	Props.part(frame, "box", box + Vector3.UP * 0.12, Vector3(1.24, 0.06, 0.42), PLANK)
	if snow:
		Props.part(frame, "ball", box + Vector3(0, 0.16, 0), Vector3(1.2, 0.26, 0.42), SNOW)
		return
	if not lived:
		# Plus personne n'arrose.
		for i in 6:
			Props.part(frame, "box", box + Vector3(-0.42 + 0.17 * i, 0.24, 0), Vector3(0.04, 0.3, 0.04), Color("a08a5a")).rotation.z = 0.9 * sin(i * 2.7)
		return
	for i in 7:
		var x := -0.48 + 0.16 * i
		Props.part(frame, "ball", box + Vector3(x, 0.2, 0.02 * (i % 2)), Vector3(0.24, 0.24, 0.26), DARK_GRASS)
		Props.part(frame, "ball", box + Vector3(x, 0.32 + 0.04 * (i % 2), 0.08), Vector3.ONE * 0.14, [Color("f79ab4"), Color("fff4d6"), Color("ffd35e")][i % 3])
		if i % 2:
			Props.part(frame, "ball", box + Vector3(x, 0.02, 0.2), Vector3(0.12, 0.3, 0.08), DARK_GRASS)


## Un carreau : un rond dont l'image tient en entier.
static func _disc() -> ArrayMesh:
	if not _pane:
		var made := SurfaceTool.new()
		made.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 28:
			for a: float in [-1.0, (k + 1) * TAU / 28.0, k * TAU / 28.0]:
				var p := Vector2.ZERO if a < 0.0 else Vector2.from_angle(a)
				made.set_normal(Vector3.BACK)
				made.set_uv(Vector2(0.5 + p.x * 0.5, 0.5 - p.y * 0.5))
				made.add_vertex(Vector3(p.x, p.y, 0))
		_pane = made.commit()
	return _pane


## Ce qu'on voit derrière, dessiné en gros pixels : la lampe au fond, deux rideaux de la couleur de la porte, un pot sur
## le rebord, et un seul petit reflet. Chez qui n'est plus là : le noir, des rideaux gris et une toile d'araignée.
static func _glass(paint: Color, lived: bool) -> ShaderMaterial:
	var key := paint.to_html() + str(lived)
	if _panes.has(key):
		return _panes[key]
	var art := Image.create(32, 32, false, Image.FORMAT_RGB8)
	var tones := [Color("b9743c"), Color("cf8f4a"), Color("e3ab5e"), Color("f0c67c")] if lived else [Color("28303e"), Color("2f3949"), Color("374354"), Color("3f4d5f")]
	var cloth := paint.lerp(Color("fff0d8"), 0.42) if lived else Color("77808c")
	for y in 32:
		for x in 32:
			# Plus clair près de la lampe, par paliers.
			var far := Vector2(x + 0.5 - 16.0, (y + 0.5 - 13.0) * 1.1).length() / 15.0
			var tone: Color = tones[clampi(3 - int(far * 3.2 + (0.35 if (x + y) % 2 else 0.0)), 0, 3)]
			# Les rideaux : pleins en haut, serrés au milieu par leur embrasse.
			var side := absf(x + 0.5 - 16.0)
			var open := 5.5 + 6.5 * sin(clampf(y / 20.0, 0.0, 1.0) * PI / 2.0) - (2.5 * clampf((y - 20.0) / 6.0, 0.0, 1.0))
			if side > open:
				tone = cloth.darkened(0.22) if int(side - open * 0.4) % 4 == 0 else cloth
				if y in [19, 20]:
					tone = Color("ffcc66") if lived else Color("5b636e")
			elif side > open - 1.0:
				tone = tone.darkened(0.18)
			art.set_pixel(x, y, tone)
	var dab := func(x: int, y: int, wide: int, tall: int, tint: Color): art.fill_rect(Rect2i(x, y, wide, tall), tint)
	if lived:
		# L'abat-jour et son fil, puis le pot et ses trois feuilles.
		dab.call(15, 0, 2, 7, Color("6b4028"))
		dab.call(13, 7, 6, 2, Color("fff0c8"))
		dab.call(12, 9, 8, 2, Color("fff0c8"))
		dab.call(12, 26, 8, 6, Color("8a4a30"))
		dab.call(11, 25, 10, 2, Color("a65c3a"))
		dab.call(15, 19, 2, 6, Color("4f7a44"))
		dab.call(12, 20, 3, 2, Color("6b9a52"))
		dab.call(17, 21, 3, 2, Color("6b9a52"))
	else:
		for i in 7:
			art.set_pixel(8 + i, 3 + i, Color("8b97a4"))
			art.set_pixel(8 + i, 9 - i / 2, Color("6d7986"))
	for i in 3:
		art.set_pixel(7 + i, 9 - i, Color("fff6de") if lived else Color("9fb0bf"))
	art.set_pixel(10, 9, Color("fff6de") if lived else Color("9fb0bf"))
	var made := ShaderMaterial.new()
	made.shader = preload("res://shaders/prop_neon_opaque.gdshader")
	made.set_shader_parameter("albedo_tex", ImageTexture.create_from_image(art))
	_panes[key] = made
	return made


static func _chimney(root: Node3D, spot: Vector2, snow: bool, lived: bool, form: String) -> void:
	var foot := _top(spot.x, spot.y, form, -0.25)
	for i in 6:
		# Des assises de moellons, posées un peu de travers.
		for k in 6:
			var a := TAU * (k + 0.5 * (i % 2)) / 6.0
			var color: Color = [Color("9a8b86"), Color("877875"), Color("aa9b90")][(i + k) % 3]
			var brick := Props.part(root, "box", foot + Vector3(cos(a) * (0.36 - 0.018 * i) + 0.05 * sin(i * 2.0), 0.14 + i * 0.3, sin(a) * (0.36 - 0.018 * i)), Vector3(0.34, 0.29, 0.42 - 0.02 * i), color)
			brick.rotation.y = -a
			brick.material_override = Props.stone(color)
	Props.part(root, "drum", foot + Vector3(0, 0.95, 0), Vector3(0.6, 1.8, 0.6), Color("5d5150"))
	Props.part(root, "drum", foot + Vector3(0, 1.87, 0), Vector3(1.12, 0.14, 1.12), Color("6f625f")).material_override = Props.stone(Color("6f625f"))
	Props.turned(root, [Vector2(0.3, 0), Vector2(0.24, 0.3), Vector2(0.3, 0.38), Vector2(0.24, 0.4), Vector2(0.18, 0.3)], foot + Vector3(0, 1.92, 0), Color("c8754a"), 14)
	if snow:
		Props.part(root, "ball", foot + Vector3(0, 1.95, 0), Vector3(1.2, 0.22, 1.2), SNOW)
	if not lived:
		return
	var puff := CPUParticles3D.new()
	puff.amount = 9
	puff.lifetime = 4.5
	puff.preprocess = 4.5
	puff.position = foot + Vector3(0, 2.3, 0)
	puff.direction = Vector3(0.2, 1, 0)
	puff.spread = 9.0
	puff.gravity = Vector3(0.14, 0.05, 0)
	puff.initial_velocity_min = 0.55
	puff.initial_velocity_max = 0.8
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(0.7, 1.0))
	grow.add_point(Vector2(1, 0.0))
	puff.scale_amount_curve = grow
	var ball := SphereMesh.new()
	ball.radius = 0.36
	ball.height = 0.72
	ball.radial_segments = 8
	ball.rings = 4
	ball.material = Props.material(Color("f1ece6"))
	puff.mesh = ball
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(puff)


## Le potager de Mamie, la boîte aux lettres et la corde à linge.
func _garden() -> void:
	carrots(self, bed)
	# L'arrosoir et la boîte aux lettres.
	var can := bed + Vector3(0.7, 0.22, 1.75)
	Props.part(self, "drum", can, Vector3(0.5, 0.46, 0.5), Color("6fa7b8"))
	Props.root(self, [can + Vector3(0.2, -0.05, 0), can + Vector3(0.5, 0.16, 0), can + Vector3(0.66, 0.34, 0)], 0.1, 0.14, Color("6fa7b8"))
	Props.root(self, [can + Vector3(-0.2, -0.1, 0), can + Vector3(-0.46, 0.1, 0), can + Vector3(-0.1, 0.42, 0), can + Vector3(0.1, 0.22, 0)], 0.06, 0.06, Color("5a8b9b"))
	mailbox(self, POST, Color("c65a3c"), "Clapier")
	_doorway_things()
	# Quatre paires de chaussettes à sécher, le long du flanc droit : quatre petits lapins.
	var a := _sit(Vector3(7.7, 0, 2.0))
	var b := _sit(Vector3(7.7, 0, -1.6))
	for pole: Vector3 in [a, b]:
		Props.pillar(self, pole, 0.12, 1.9)
		Props.part(self, "drum", pole + Vector3.UP * 0.95, Vector3(0.13, 1.9, 0.13), BARK)
	Props.root(self, [a + Vector3.UP * 1.8, (a + b) / 2.0 + Vector3.UP * 1.62, b + Vector3.UP * 1.8], 0.035, 0.035, Color("e8dcc4"))
	for i in 4:
		for k in 2:
			var t := 0.12 + 0.22 * i + 0.085 * k
			var peg := a.lerp(b, t) + Vector3.UP * (1.8 - 0.72 * t * (1.0 - t))
			Props.part(self, "box", peg + Vector3(0, -0.24, 0), Vector3(0.10, 0.42, 0.15), Den.KIDS[i][1])
			Props.part(self, "box", peg + Vector3(0.09, -0.42, 0), Vector3(0.28, 0.13, 0.15), Den.KIDS[i][1].darkened(0.12))
			Props.part(self, "box", peg, Vector3(0.05, 0.11, 0.05), PLANK)


## Un carré de carottes et sa bordure : deux sillons, et de la place entre les fanes.
static func carrots(root: Node3D, bed: Vector3) -> void:
	var soil := Color("6b4530")
	Props.part(root, "box", bed + Vector3(0, 0.05, 0), Vector3(3.1, 0.24, 2.3), soil).material_override = Props.stone(soil)
	for s: float in [-1.0, 1.0]:
		Props.part(root, "box", bed + Vector3(0, 0.08, 1.2 * s), Vector3(3.4, 0.36, 0.16), PLANK).material_override = Props.wood(PLANK)
		Props.part(root, "box", bed + Vector3(1.62 * s, 0.08, 0), Vector3(0.16, 0.30, 2.24), PLANK.darkened(0.1)).material_override = Props.wood(PLANK.darkened(0.1))
		var row := 0.52 * s
		Props.part(root, "ball", bed + Vector3(0, 0.17, row), Vector3(3.0, 0.24, 0.62), soil.lightened(0.08)).material_override = Props.stone(soil.lightened(0.08))
		for i in 5:
			var at := bed + Vector3(-1.16 + 0.58 * i, 0.285 - 0.05 * absf(i - 2) * 0.5, row)
			Props.turned(root, [Vector2(0.10, -0.06), Vector2(0.125, 0.03), Vector2(0.10, 0.09), Vector2(0.04, 0.115), Vector2(0, 0.115)], at, Color("f08a35"), 10)
			for leaf in 3:
				var way := Vector3(0, 0, 1).rotated(Vector3.UP, TAU * leaf / 3.0 + i)
				var tip := Props.turned(root, [Vector2(0.018, 0), Vector2(0.05, 0.14), Vector2(0.036, 0.28), Vector2(0, 0.36)], at + Vector3.UP * 0.10 + way * 0.035, [Color("5fb04c"), Color("4f9a42"), Color("7cc65f")][leaf], 6)
				tip.basis = Basis(way.cross(Vector3.UP).normalized(), -0.42) * Basis(Vector3.UP, atan2(way.x, way.z))


## Une boîte aux lettres. Le nom a sa propre planche, clouée au poteau : sur la boîte, il débordait.
static func mailbox(root: Node3D, post: Vector3, paint: Color, who: String) -> void:
	Props.part(root, "drum", post + Vector3.UP * 0.5, Vector3(0.16, 1.0, 0.16), BARK)
	Props.part(root, "box", post + Vector3(0, 1.15, 0), Vector3(0.66, 0.42, 0.78), paint)
	Props.part(root, "drum", post + Vector3(0, 1.36, 0), Vector3(0.66, 0.78, 0.44), paint).rotation.x = PI / 2
	Props.part(root, "box", post + Vector3(0, 1.2, 0.4), Vector3(0.4, 0.06, 0.02), Color("3b2320"))
	Props.part(root, "box", post + Vector3(0.36, 1.42, 0.1), Vector3(0.04, 0.34, 0.16), Color("ffcc66"))
	var wide := 0.2 * who.length()
	Props.part(root, "box", post + Vector3(0, 0.70, 0.12), Vector3(wide + 0.1, 0.40, 0.06), Color("8f5c36"))
	Props.part(root, "box", post + Vector3(0, 0.70, 0.16), Vector3(wide, 0.31, 0.03), Color("fbeecb"))
	var name_ := Props.label(root, who, post + Vector3(0, 0.70, 0.185), 0.27, Color("4a2a1c"))
	name_.outline_size = 0


## Une paire de bottes.
static func boots(root: Node3D, at: Vector3, boot: Color, tall: float) -> void:
	for k in 2:
		var foot := at + Vector3(0.14 * k, 0, 0.03 * k)
		Props.part(root, "drum", foot + Vector3(0, 0.17, 0), Vector3(0.13, tall, 0.14), boot)
		Props.part(root, "ball", foot + Vector3(0, 0.06, 0.07), Vector3(0.14, 0.14, 0.27), boot)
		Props.part(root, "drum", foot + Vector3(0, 0.16 + tall * 0.5, 0), Vector3(0.15, 0.04, 0.16), boot.lightened(0.35))


## Ce qui traîne devant chez soi : quatre paires de bottes, le banc et le tricot de Mamie, le tas de bois.
func _doorway_things() -> void:
	# Bien rangées sur leur planche, de la plus grande à la plus petite.
	var shelf := _sit(Vector3(-2.52, 0.05, 4.62))
	Props.part(self, "box", shelf, Vector3(1.84, 0.10, 0.50), PLANK).material_override = Props.wood(PLANK)
	for i in 4:
		boots(self, shelf + Vector3(0.66 - 0.44 * i, 0.05, -0.05), Den.KIDS[i][1], 0.32 - 0.03 * i)
	# Un demi-rondin en guise de banc, sous la fenêtre de gauche.
	var bench := Node3D.new()
	add_child(bench)
	bench.position = _sit(Vector3(-4.75, 0, 4.25))
	bench.rotation.y = -0.5
	Props.solid(bench, Vector3(0, 0.22, 0), Vector3(1.8, 0.44, 0.5))
	for s: float in [-0.6, 0.6]:
		Props.part(bench, "drum", Vector3(s, 0.16, 0), Vector3(0.3, 0.32, 0.3), BARK).material_override = Props.wood(BARK)
	Props.part(bench, "box", Vector3(0, 0.39, 0), Vector3(1.8, 0.14, 0.52), PLANK).material_override = Props.wood(PLANK)
	Props.part(bench, "ball", Vector3(-0.45, 0.5, 0), Vector3(0.62, 0.16, 0.5), Color("d9685a"))
	var ball := Vector3(0.45, 0.6, 0.02)
	Props.part(bench, "ball", ball, Vector3.ONE * 0.3, Color("f2b64c"))
	for turn: float in [0.0, 1.1, 2.2]:
		Props.part(bench, "drum", ball, Vector3(0.31, 0.03, 0.31), Color("d99a33")).rotation = Vector3(1.2, turn, 0.3)
	for s: float in [-1.0, 1.0]:
		var needle := Props.part(bench, "drum", ball + Vector3(0.05 * s, 0.12, 0), Vector3(0.025, 0.52, 0.025), Color("fff0d2"))
		needle.rotation = Vector3(0.3, 0, 0.55 * s)
		Props.part(bench, "ball", needle.position + needle.basis.y.normalized() * 0.27, Vector3.ONE * 0.06, Color("8d5cc0"))
	# Le bois coupé, rangé contre la colline sous son petit toit.
	var pile := Node3D.new()
	add_child(pile)
	pile.position = _sit(Vector3(-6.7, 0, -1.2))
	pile.rotation.y = -PI / 2.0
	Props.solid(pile, Vector3(0, 0.5, 0), Vector3(1.5, 1.0, 0.7))
	for row in 4:
		for i in 6 - row % 2:
			var log := Vector3(-0.58 + 0.23 * i + 0.115 * (row % 2), 0.13 + 0.2 * row, 0)
			Props.part(pile, "drum", log, Vector3(0.22, 0.66, 0.22), BARK).rotation.x = PI / 2.0
			Props.part(pile, "drum", log + Vector3(0, 0, 0.01), Vector3(0.17, 0.67, 0.17), Color("e2b67c")).rotation.x = PI / 2.0
			Props.part(pile, "drum", log + Vector3(0, 0, 0.015), Vector3(0.08, 0.67, 0.08), Color("c28f55")).rotation.x = PI / 2.0
	for s: float in [-0.76, 0.76]:
		for z: float in [-0.3, 0.3]:
			Props.part(pile, "box", Vector3(s, 0.6, z), Vector3(0.08, 1.2, 0.08), PLANK)
	for i in 4:
		var plank := Props.part(pile, "box", Vector3(0, 1.32 - 0.07 * i, -0.36 + 0.25 * i), Vector3(1.86, 0.05, 0.29), PLANK.darkened(0.08 * (i % 2)))
		plank.rotation.x = 0.28
		plank.material_override = Props.wood(PLANK.darkened(0.08 * (i % 2)))
