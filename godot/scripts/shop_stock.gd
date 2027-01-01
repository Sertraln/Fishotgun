class_name ShopStock
## L'étalage derrière le marchand : une arme de chaque au mur, et sur les étagères tout ce qu'il
## vend d'autre (cartouches, cartouches rares, trèfles, sacs, appâts). Mesures en mètres depuis ses pieds.

const PLANK := Color("a8683d")
const POST := Color("6d3f2a")
const RED := Color("d4453a")
const CYAN := Color("3cc4c0")
const BRASS := Color("f2b63c")
const LEAF := Color("63c258")
const BURLAP := Color("b98a52")
## Face du mur du fond, et milieu des étagères contre les murs de côté.
const WALL := -2.76
const SIDE := 2.2
## Hauteurs des planches.
const LOW := 0.95
const HIGH := 1.75
const TOP := 2.32


static func fill(world: Node3D, at: Vector3) -> void:
	var stock := Node3D.new()
	stock.name = "ShopStock"
	world.add_child(stock)
	stock.global_position = at
	_hang(stock, "lance", Vector2(0.0, 2.84), 0.36)
	_hang(stock, "harpon", Vector2(-1.55, 2.42), 0.2)
	_hang(stock, "pistolet", Vector2(1.42, 2.3), 0.23)
	_hang(stock, "arc", Vector2(-1.5, 1.45), 0.2)
	_hang(stock, "huitre", Vector2(1.5, 0.92), 0.2)
	for side: float in [-1.0, 1.0]:
		for y: float in [LOW, HIGH, TOP]:
			Props.part(stock, "box", Vector3(side * SIDE, y - 0.03, -1.35), Vector3(0.5, 0.06, 2.1), PLANK)
		for z: float in [-2.35, -0.35]:
			Props.part(stock, "box", Vector3(side * (SIDE - 0.2), 0.95, z), Vector3(0.07, 1.9, 0.07), POST)
	var baits := Baits.LIST.keys().filter(func(id): return id != Baits.FREE)
	for i in baits.size():
		_card(stock, baits[i], Vector3((SIDE - 0.05) * (-1.0 if i < 3 else 1.0), TOP, -0.6 - (i % 3) * 0.62))
	# À gauche les munitions, à droite les trèfles et les sacs.
	for i in 3:
		_carton(stock, Vector3(-SIDE, LOW, -0.65 - i * 0.62), RED)
		_carton(stock, Vector3(-SIDE, HIGH, -0.65 - i * 0.62), CYAN)
		_clover(stock, Vector3(SIDE, HIGH, -0.65 - i * 0.6), i * 0.7)
		_sack(stock, Vector3(SIDE, LOW, -0.65 - i * 0.66), 1.0 - 0.1 * (i % 2))
	Props.batch(stock)


## Une arme à plat contre le mur du fond, sur deux chevilles.
static func _hang(stock: Node3D, id: String, at: Vector2, size: float) -> void:
	var gun := MeshInstance3D.new()
	stock.add_child(gun)
	Weapons.expose(gun, id)
	# Canon vers la gauche, dessus en haut.
	gun.basis = Basis(Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, -1, 0)).scaled(Vector3.ONE * size)
	var box := gun.transform * gun.get_aabb()
	gun.position = Vector3(at.x, at.y, WALL + box.size.z * 0.5) - box.get_center()
	for x: float in [-0.22, 0.22]:
		Props.part(stock, "box", Vector3(at.x + x * box.size.x, at.y - 0.1, WALL + 0.12), Vector3(0.05, 0.05, 0.3), POST)


## Un appât debout sur son socle, avec le même dessin qu'à la boutique et dans l'eau.
static func _card(stock: Node3D, id: String, at: Vector3) -> void:
	Props.part(stock, "box", at + Vector3(0, 0.03, 0), Vector3(0.36, 0.06, 0.2), POST)
	var flat := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.42
	flat.mesh = quad
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/sprite_fish.gdshader")
	paint.set_shader_parameter("art", load(Baits.icon(id)))
	flat.material_override = paint
	flat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flat.position = at + Vector3(0, 0.24, 0)
	stock.add_child(flat)


## Boîte ouverte, pleine de cartouches debout.
static func _carton(stock: Node3D, at: Vector3, tint: Color) -> void:
	Props.part(stock, "box", at + Vector3(0, 0.09, 0), Vector3(0.4, 0.18, 0.46), tint.darkened(0.45))
	Props.part(stock, "box", at + Vector3(0, 0.09, 0), Vector3(0.42, 0.06, 0.48), Color("fbf3dc"))
	for i in 4:
		_shell(stock, at + Vector3((i % 2) * 0.2 - 0.1, 0.14, (i / 2) * 0.24 - 0.12), tint)


## Une cartouche debout, le culot doré en haut : c'est lui qui la fait reconnaître de loin.
static func _shell(stock: Node3D, at: Vector3, tint: Color) -> void:
	Props.part(stock, "drum", at + Vector3(0, 0.11, 0), Vector3(0.12, 0.22, 0.12), tint)
	Props.part(stock, "drum", at + Vector3(0, 0.24, 0), Vector3(0.14, 0.07, 0.14), BRASS)


## Trèfle à quatre feuilles en pot.
static func _clover(stock: Node3D, at: Vector3, turn: float) -> void:
	Props.part(stock, "drum", at + Vector3(0, 0.1, 0), Vector3(0.24, 0.2, 0.24), Color("c8643c"))
	Props.part(stock, "drum", at + Vector3(0, 0.2, 0), Vector3(0.29, 0.05, 0.29), Color("e08a5a"))
	Props.part(stock, "drum", at + Vector3(0, 0.32, 0), Vector3(0.035, 0.26, 0.035), LEAF.darkened(0.3))
	for i in 4:
		var way := Vector3(0, 0, 0.12).rotated(Vector3.UP, i * PI / 2.0 + turn)
		Props.part(stock, "ball", at + Vector3(0, 0.47, 0) + way, Vector3(0.2, 0.07, 0.2), LEAF if i % 2 else LEAF.lightened(0.15))


## Sac de toile noué, debout.
static func _sack(stock: Node3D, at: Vector3, size: float) -> void:
	Props.part(stock, "ball", at + Vector3(0, 0.19, 0) * size, Vector3(0.44, 0.42, 0.44) * size, BURLAP)
	Props.part(stock, "drum", at + Vector3(0, 0.4, 0) * size, Vector3(0.16, 0.06, 0.16) * size, RED)
	Props.part(stock, "ball", at + Vector3(0, 0.49, 0) * size, Vector3(0.27, 0.17, 0.27) * size, BURLAP.lightened(0.12))
