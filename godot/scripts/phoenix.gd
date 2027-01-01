class_name Phoenix
extends Node3D
## Les cinq œufs de phénix que cherche Scarabosse (scarabosse.gd), et les cachettes bâties pour eux : là où c'est chaud,
## là où c'est haut, là où personne ne regarde. Chacune se devine par son indice. Trouvés : Game.eggs.

const EGG := preload("res://assets/models/oeuf_phenix.glb")
const CHICK := preload("res://assets/models/phenix.glb")
const NEST := preload("res://assets/models/nid.glb")
## Dans cet ordre, du plus proche au plus lointain. Le dernier est posé par le nuage (cloud_isle.gd).
const LIST := [
	{"id": "forge"},
	{"id": "arbre"},
	{"id": "ilot"},
	{"id": "geyser"},
	{"id": "nuage"}]
## Hauteur du nid de l'arbre, et des champignons qui y montent.
const CROWN := 8.4
const SHELVES := 7
const BATH := preload("res://assets/models/bain_marie.glb")
## Les vasques du Bain-Marie, autour de Volcano.ISLET : x, z, rayon, hauteur du bord (BASINS de tools/scarabourg.py).
const BASINS: Array[Vector4] = [
	Vector4(0.0, 1.2, 4.3, 0.55), Vector4(1.7, -0.7, 2.9, 1.35), Vector4(-1.0, -1.7, 2.35, 2.15), Vector4(0.7, -2.9, 1.75, 2.95),
	Vector4(-5.2, -0.2, 1.7, 0.45), Vector4(5.2, 2.8, 1.45, 0.42), Vector4(4.3, -3.3, 1.75, 0.80), Vector4(-3.5, -3.9, 1.65, 1.15),
	Vector4(0.4, 10.1, 1.15, 0.42), Vector4(-1.1, 7.0, 1.2, 0.42)]
## Là où elles débordent : la vasque, l'angle, la largeur de la nappe.
const SPILLS := [[3, 1.75, 0.9], [3, -0.35, 0.7], [3, -2.0, 0.8], [2, 2.9, 1.0], [2, 1.75, 0.8], [1, 0.75, 1.2], [1, -0.15, 0.7], [0, 2.35, 1.3], [0, 0.95, 1.1], [7, -2.4, 0.8], [6, 0.2, 0.8], [4, 2.8, 0.7], [5, 0.9, 0.7]]

var world: Node3D


func plant(w: Node3D) -> void:
	name = "Phoenix"
	world = w
	w.add_child(self)
	Game.changed.connect(_tidy)
	var forge: Node3D = w.get_node("ScarabTown/Forge")
	# Dans le creux du lit de charbon, à demi enfoui.
	hide_egg("forge", forge.to_global(Vector3(1.95, 0.60, 1.05) * ScarabTown.FORGE_SIZE), 2.3)
	_tree()
	_islet()
	var pit := Volcano.DEAD
	var low: Variant = w.ground_height(pit.x, pit.y)
	var bed := _put(NEST, Vector3(pit.x, (low if low != null else Volcano.HEIGHT) + 0.02, pit.y), 0.8)
	hide_egg("geyser", bed.global_position + Vector3.UP * 0.42, 1.7)


func _put(look: PackedScene, at: Vector3, size: float) -> Node3D:
	var made: Node3D = look.instantiate()
	add_child(made)
	made.global_position = at
	made.scale = Vector3.ONE * size
	Toon.apply(made)
	Toon.melt(made)
	Toon.outline(made, 3.0)
	return made


static func egg(parent: Node3D) -> Node3D:
	var made: Node3D = EGG.instantiate()
	parent.add_child(made)
	Toon.apply(made)
	Toon.melt(made)
	Toon.outline(made, 3.0)
	return made


static func chick(parent: Node3D) -> Node3D:
	var made: Node3D = CHICK.instantiate()
	parent.add_child(made)
	Toon.apply(made)
	Toon.melt(made)
	Toon.outline(made, 3.0)
	return made


## Un œuf à prendre, s'il n'a pas déjà été trouvé.
func hide_egg(id: String, at: Vector3, radius := 1.9) -> void:
	if Game.eggs.has(id):
		return
	var spot := Interactable.new()
	spot.name = "Oeuf_" + id
	spot.prompt = "[E]   Prendre l'œuf"
	spot.radius = radius
	add_child(spot)
	spot.global_position = at
	var look := egg(spot)
	look.scale = Vector3.ONE * 0.95
	look.rotation = Vector3(0.12, 0.6, 0.1)
	Props.lamp(spot, Vector3(0, 0.3, 0), Color("ffb14a"), 2.6, 0.8)
	# Il gigote de temps en temps : quelqu'un, là-dedans, s'impatiente.
	var wake := look.create_tween().set_loops()
	wake.tween_interval(2.4)
	for turn: float in [0.26, -0.08, 0.2, 0.1]:
		wake.tween_property(look, "rotation:z", turn, 0.08)
	spot.interacted.connect(func(_by): _take(id, spot))


## Un œuf pris n'est plus dans sa cachette.
func _tidy() -> void:
	for id: String in Game.eggs:
		if has_node("Oeuf_" + id):
			get_node("Oeuf_" + id).queue_free()


func _take(id: String, spot: Interactable) -> void:
	if Game.eggs.has(id) or world.held_up():
		return
	Game.eggs[id] = 1
	Game.save()
	spot.hide()
	var found := Game.eggs.size()
	var note := "texte" if Game.brood == 0 else "texte_dernier" if found == LIST.size() else "texte_quete"
	await Obtained.show_off(world, "objet.oeuf", func(root: Node3D): egg(root), {"trouves": found, "total": LIST.size()}, note)


# --- Les cachettes ---------------------------------------------------------------------

## Le grand arbre brûlé du sud : un tronc comme une tour, des champignons en escalier, et le nid au sommet.
func _tree() -> void:
	var at := Volcano.NEST
	var low: Variant = world.ground_height(at.x, at.y)
	var tree := Node3D.new()
	tree.name = "BigTree"
	add_child(tree)
	tree.global_position = Vector3(at.x, low if low != null else Volcano.HEIGHT, at.y)
	var bark := Node3D.new()
	tree.add_child(bark)
	var soot := Color("3a2f33")
	Props.turned(bark, [Vector2(2.1, -0.5), Vector2(1.55, 0.5), Vector2(1.22, 1.6), Vector2(1.08, 4.2), Vector2(1.0, 6.4), Vector2(1.18, 7.6), Vector2(1.5, CROWN - 0.12), Vector2(1.38, CROWN), Vector2(0.0, CROWN)], Vector3.ZERO, soot, 11)
	for i in 6:
		# Les racines, puis les moignons de branches.
		var way := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 6.0 + 0.3)
		Props.root(bark, PackedVector3Array([way * 0.9 + Vector3.UP * 1.3, way * 1.9 + Vector3.UP * 0.35, way * 3.1 - Vector3.UP * 0.25]), 0.62, 0.22, soot)
		if i % 2:
			var high := CROWN - 0.7 + 0.15 * i
			Props.root(bark, PackedVector3Array([way * 0.9 + Vector3.UP * high, way * 2.3 + Vector3.UP * (high + 0.9), way * 3.0 + Vector3.UP * (high + 2.3), way * 3.9 + Vector3.UP * (high + 2.8)]), 0.55, 0.12, soot)
			Props.root(bark, PackedVector3Array([way * 2.4 + Vector3.UP * (high + 1.0), way * 3.2 + Vector3(0.3, high + 1.0, 0.4)]), 0.24, 0.08, soot)
	# Encore un peu de braise dans les fentes.
	for i in 5:
		var way := Vector3.RIGHT.rotated(Vector3.UP, i * 1.32 + 0.9)
		Props.root(bark, PackedVector3Array([way * 1.16 + Vector3.UP * (1.9 + 0.4 * i), way * 1.12 + Vector3.UP * (2.4 + 0.4 * i), way * 1.08 + Vector3.UP * (3.2 + 0.4 * i)]), 0.05, 0.10, Color("ff7a2a"))
	var body := Props.obstacle(tree)
	var trunk := CylinderShape3D.new()
	trunk.radius = 1.2
	trunk.height = CROWN
	Props._fit(body, trunk, Vector3.UP * CROWN / 2.0)
	for i in SHELVES:
		var turn := i * 1.12 - 1.2
		var high := 0.95 + i * (CROWN - 0.95) / SHELVES
		var out := Vector3(1.95, high, 0).rotated(Vector3.UP, turn)
		var cap := Props.turned(bark, [Vector2(0.45, -0.34), Vector2(1.0, -0.12), Vector2(1.05, -0.02), Vector2(0.78, 0.0), Vector2(0.0, 0.0)], out, Color("d8693f") if i % 2 else Color("e0893f"), 14)
		cap.rotation.y = turn
		Props.turned(bark, [Vector2(0.5, 0.0), Vector2(0.44, 0.03), Vector2(0.0, 0.03)], out, Color("ffd98a"), 12)
		var step := CylinderShape3D.new()
		step.radius = 0.98
		step.height = 0.3
		Props._fit(body, step, out - Vector3.UP * 0.15)
	Props.batch(bark)
	for one: MeshInstance3D in bark.find_children("*", "MeshInstance3D", true, false):
		one.extra_cull_margin = 14.0
	Toon.outline(bark)
	var shade := Toon.blob_shadow(8.0)
	tree.add_child(shade)
	shade.position.y = 0.05
	_put(NEST, tree.to_global(Vector3(0, CROWN - 0.02, 0)), 1.05)
	hide_egg("arbre", tree.to_global(Vector3(0, CROWN + 0.45, 0)), 1.7)


## Le contour d'une vasque, à cet angle : le même que lobes() de tools/scarabourg.py, vu d'en face.
static func _lobes(k: int, a: float) -> float:
	return 1.0 + 0.070 * sin(-3.0 * a + k * 1.7) + 0.045 * sin(-5.0 * a - k * 2.3) + 0.018 * sin(-13.0 * a + k)


static func _lip(k: int, a: float, size := 1.0) -> Vector2:
	return Vector2(BASINS[k].x, BASINS[k].y) + Vector2.from_angle(a) * BASINS[k].z * _lobes(k, a) * size


## Au milieu du Bain-Marie, un bain dans le bain : des vasques de calcaire pleines à ras bord, qui se versent l'une dans
## l'autre. On y monte de l'une à l'autre, et l'œuf flotte dans la plus haute.
func _islet() -> void:
	var bath := Node3D.new()
	bath.name = "Bath"
	add_child(bath)
	bath.global_position = Vector3(Volcano.ISLET.x, Volcano.LEVEL, Volcano.ISLET.y)
	var look: Node3D = BATH.instantiate()
	bath.add_child(look)
	Toon.apply(look)
	Toon.melt(look)
	var water := ShaderMaterial.new()
	water.shader = preload("res://shaders/bain.gdshader")
	water.set_shader_parameter("mosaic", Trails.WATER_MOSAIC)
	(look.find_child("Eau") as MeshInstance3D).material_override = water
	# On marche dans l'eau, juste sous le bord.
	var body := Props.obstacle(bath)
	for k in BASINS.size():
		var rim := PackedVector3Array()
		for i in 24:
			for y: float in [-2.6, BASINS[k].w - 0.10]:
				var p := _lip(k, TAU * i / 24.0)
				rim.append(Vector3(p.x, y, p.y))
		var hull := ConvexPolygonShape3D.new()
		hull.points = rim
		Props._fit(body, hull)
	_spill(bath)
	world.volcano._puffs("BathSteam", 20, {"period": 5.2, "rise": 4.2, "drift": 1.0, "wind": Vector2(-1.8, -0.7), "sizes": Vector2(0.7, 2.6), "young": Color(1, 1, 1, 0.42), "old": Color(1, 1, 1, 0.12)},
		func(dice: RandomNumberGenerator) -> Vector3:
			var one := BASINS[dice.randi() % 8]
			return bath.global_position + Vector3(one.x, one.w, one.y) + Vector3(dice.randf_range(-0.6, 0.6), 0, dice.randf_range(-0.6, 0.6)) * one.z)
	var top := BASINS[3]
	var bed := _put(NEST, bath.global_position + Vector3(top.x, top.w - 0.14, top.y), 0.72)
	hide_egg("ilot", bed.global_position + Vector3.UP * 0.36, 1.6)
	if Game.motion:
		# Le nid flotte : il monte, descend et tourne, son œuf avec lui.
		var low := bed.position.y
		bed.create_tween().set_loops().tween_method(func(t: float):
			bed.position.y = low + 0.045 * sin(t * TAU * 2.0)
			bed.rotation = Vector3(0.05 * sin(t * TAU * 3.0), t * TAU, 0.05 * cos(t * TAU * 2.0))
			var spot := get_node_or_null("Oeuf_ilot") as Node3D
			if spot:
				spot.position.y = bed.position.y + 0.36, 0.0, 1.0, 14.0)


## Les nappes qui tombent d'une vasque dans celle d'en dessous, ou dans le lac, et l'embrun au pied de chacune.
func _spill(bath: Node3D) -> void:
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	var feet: Array[Vector3] = []
	for one: Array in SPILLS:
		var k: int = one[0]
		var from := BASINS[k]
		var foot := _lip(k, one[1], 1.0 + 0.42 / from.z)
		var low := 0.0
		for j in BASINS.size():
			if j != k and BASINS[j].w < from.w and foot.distance_to(Vector2(BASINS[j].x, BASINS[j].y)) < BASINS[j].z * 0.97:
				low = maxf(low, BASINS[j].w - 0.05)
		feet.append(Vector3(foot.x, low, foot.y))
		const ROWS := 7
		const COLS := 6
		var strip := []
		for r in ROWS + 1:
			var t := float(r) / ROWS
			for c in COLS + 1:
				var u := float(c) / COLS - 0.5
				var p := _lip(k, one[1] + u * one[2] * (1.0 - 0.18 * t) / from.z, 1.0 + (-0.16 + 0.60 * sqrt(t)) / from.z)
				strip.append([Vector3(p.x, lerpf(from.w + 0.03, low, t * t), p.y), Vector2((u + 0.5) * one[2] + k, t)])
		for r in ROWS:
			for c in COLS:
				var i := r * (COLS + 1) + c
				for v: int in [i, i + 1, i + COLS + 1, i + 1, i + COLS + 2, i + COLS + 1]:
					made.set_uv(strip[v][1])
					made.add_vertex(strip[v][0])
	var sheet := MeshInstance3D.new()
	sheet.mesh = made.commit()
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.extra_cull_margin = 8.0
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/waterfall.gdshader")
	paint.set_shader_parameter("mosaic", Trails.WATER_MOSAIC)
	paint.set_shader_parameter("top_col", Vector3(0.62, 0.93, 0.92))
	paint.set_shader_parameter("low_col", Vector3(0.40, 0.82, 0.86))
	sheet.material_override = paint
	bath.add_child(sheet)
	world.volcano._puffs("BathSpray", feet.size() * 5, {"period": 1.3, "rise": 0.5, "drift": 0.55, "sizes": Vector2(0.22, 0.75), "young": Color(1, 1, 1, 0.85), "old": Color(0.92, 0.99, 1.0, 0.2)},
		func(dice: RandomNumberGenerator) -> Vector3: return bath.global_position + feet[dice.randi() % feet.size()] + Vector3.UP * 0.05)
