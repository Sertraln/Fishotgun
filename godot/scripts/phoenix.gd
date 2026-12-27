class_name Phoenix
extends Node3D
## Les cinq œufs de phénix que cherche Scarabosse (scarabosse.gd), et les cachettes bâties pour eux : là où c'est chaud,
## là où c'est haut, là où personne ne regarde. Chacune se devine par son indice. Trouvés : Game.eggs.

const EGG := preload("res://assets/models/oeuf_phenix.glb")
const CHICK := preload("res://assets/models/phenix.glb")
const NEST := preload("res://assets/models/nid.glb")
## Dans cet ordre, du plus proche au plus lointain. Le dernier est posé par le nuage (cloud_isle.gd).
const LIST := [
	{"id": "forge", "hint": "Il y en a un qui dort dans un lit de braises. Un lit que quelqu'un attise tous les jours, sans jamais, jamais regarder dedans."},
	{"id": "arbre", "hint": "Un autre est resté chez lui, tout en haut du plus grand arbre brûlé. C'est au sud, passé la grotte noire, dans la forêt de cendre. Les champignons font de bonnes marches."},
	{"id": "ilot", "hint": "Celui-là prend un bain ! Sur un rocher, au milieu du Bain-Marie. Des pierres y mènent, pas à pas. Il se cache derrière la plus haute."},
	{"id": "geyser", "hint": "Tout au nord-est, un geyser s'est tu. Un geyser ne se tait jamais sans raison : c'est qu'il couve. Il faut descendre dedans. Moi, je n'y vais pas."},
	{"id": "nuage", "hint": "Le dernier n'est pas sur terre. La mère l'a pondu en vol, et quelque chose l'a rattrapé. Demande à la Théière, tout au nord. Moi, j'ai le vertige."}]
## Hauteur du nid de l'arbre, et des champignons qui y montent.
const CROWN := 8.4
const SHELVES := 7

var world: Node3D


func plant(w: Node3D) -> void:
	name = "Phoenix"
	world = w
	w.add_child(self)
	Game.changed.connect(_tidy)
	var forge: Node3D = w.get_node("ScarabTown/Forge")
	# Dans le creux du lit de charbon, à demi enfoui.
	hide_egg("forge", forge.to_global(Vector3(1.72, 0.60, 1.30) * ScarabTown.FORGE_SIZE), 2.3)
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
	Toon.outline(made, 3.0)
	return made


static func egg(parent: Node3D) -> Node3D:
	var made: Node3D = EGG.instantiate()
	parent.add_child(made)
	Toon.apply(made)
	Toon.outline(made, 3.0)
	return made


static func chick(parent: Node3D) -> Node3D:
	var made: Node3D = CHICK.instantiate()
	parent.add_child(made)
	Toon.apply(made)
	Toon.outline(made, 3.0)
	return made


## La plume que laisse l'aîné, dans les bras du lapin.
static func plume(root: Node3D) -> void:
	for i in 9:
		var t := i / 8.0
		var tint: Color = [Color("c9312a"), Color("e2542a"), Color("ffa62e"), Color("ffd257")][mini(3, int(t * 4.0))]
		for side: float in [-1.0, 1.0]:
			var barb := Props.part(root, "ball", Vector3(0.13 * side * sin(0.35 + t * 2.5), 0.22 + t * 0.95, 0), Vector3(0.40 * sin(0.35 + t * 2.5) + 0.05, 0.20, 0.05), tint)
			barb.rotation.z = 0.75 * side
	Props.root(root, [Vector3(0, -0.12, 0), Vector3(0, 0.4, 0.03), Vector3(0.02, 1.15, 0.03)], 0.045, 0.02, Color("fff4d8"))
	Toon.outline(root)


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
	var note := "Il est tiède, et il gigote. Quelqu'un doit bien le chercher…" if Game.brood == 0 else \
		"Le compte y est ! Rapporte-les à Scarabosse." if found == LIST.size() else "%d sur %d. Scarabosse va pleurer de joie." % [found, LIST.size()]
	await Obtained.show_off(world, "Œuf de phénix", note, func(root: Node3D): egg(root))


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


## L'îlot du Bain-Marie : un rocher à orgues, et trois pierres pour y sauter.
func _islet() -> void:
	var at := Volcano.ISLET
	var top := Volcano.LEVEL + 0.95
	var body := Props.obstacle(self)
	for step: Array in [[Vector2(at.x, at.y), 1.75, 5], [Vector2(136.4, 34.6), 0.78, 21], [Vector2(134.9, 31.5), 0.78, 22], [Vector2(136.7, 28.6), 0.78, 23]]:
		var stone := MeshInstance3D.new()
		stone.mesh = Ford._mesa(step[2])
		stone.scale = Vector3(step[1], 0.9, step[1])
		add_child(stone)
		stone.position = Vector3(step[0].x, top, step[0].y)
		var flat := CylinderShape3D.new()
		flat.radius = Ford.FLAT * step[1]
		flat.height = 2.4
		Props._fit(body, flat, stone.position - Vector3.UP * 1.2)
	# La rangée d'orgues : l'œuf est derrière, du côté qu'on ne voit pas depuis la rive.
	for i in 5:
		var x := at.x - 1.2 + 0.6 * i
		var tall: float = [1.3, 2.1, 2.7, 2.0, 1.1][i]
		var post := Props.turned(self, [Vector2(0.44, -0.3), Vector2(0.42, tall - 0.08), Vector2(0.34, tall), Vector2(0, tall)], Vector3(x, top, at.y - 0.35 + 0.16 * absf(i - 2.0)), Color("5a505b") if i % 2 else Color("4b434c"), 6)
		post.rotation.y = i * 0.7
		Props.pillar(self, post.position, 0.4, tall)
	var bed := _put(NEST, Vector3(at.x + 0.1, top - 0.03, at.y - 1.55), 0.7)
	hide_egg("ilot", bed.global_position + Vector3.UP * 0.36, 1.5)
