class_name Tresors
## Les objets de l'histoire : pour « tu obtiens… » (obtained.gd), le terrier et les portes. Chacun est une scène de
## assets/objets, à son nom de quetes.txt ([objet.…]) : la modifier dans l'éditeur change le jeu.
## Le coffre de bois cerclé de laiton sert deux fois : à Mamie, en petit, et à Papa, en grand.


## Pose cet objet sous « root ». Les cinq disquettes de Papa sont la même, à leur numéro près.
static func put(root: Node3D, item: String) -> void:
	var file := "disquette" if item.begins_with("disquette_") and item != "disquette_6" else item
	var made := (load("res://assets/objets/%s.tscn" % file) as PackedScene).instantiate()
	if file == "disquette":
		(made.get_node("Numero") as Label3D).text = "N° " + item.trim_prefix("disquette_")
	root.add_child(made)


## Ce qui le construit, pour Obtained.
static func build(item: String) -> Callable:
	return put.bind(item)


## Ce que Papa a laissé et qui se porte, pour de vrai sur ce lapin : les bottes cirées aux pieds, le casque sur la tête.
static func wear(rabbit: Node3D) -> void:
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		_fit(rabbit, "Botte" + side, "botte_cire", "body", "Os.004." + side, Game.items.has("bottes_cire"),
			Transform3D(Basis(Vector3.UP, -0.10 * s).scaled_local(Vector3(0.68, 0.52, 0.62)), Vector3(0.126 * s, 0.130, -0.004)))
	var hat := _fit(rabbit, "Casque", "casque", "head", "Os", Game.items.has("casque"), Transform3D(Basis.IDENTITY, Vector3(0, 1.50, 0)))
	if hat:
		(hat.find_child("Venin", true, false) as MeshInstance3D).material_override = Props.material(Color("a6f268"), true)


## Accroche ce modèle à cet os, à cette place du corps au repos ; il suit ses pas. Rend ce qu'il vient de poser.
static func _fit(rabbit: Node3D, called: String, model: String, skinned: String, joint: String, worn: bool, at: Transform3D) -> Node3D:
	var on := rabbit.find_child(called, true, false)
	if worn == (on != null):
		return null
	if on:
		on.get_parent().remove_child(on)
		on.queue_free()
		return null
	var body := rabbit.find_child(skinned, true, false) as MeshInstance3D
	var bones := body.get_node_or_null(body.skeleton) as Skeleton3D if body else null
	var bone := bones.find_bone(joint) if bones and body.skin else -1
	# Un déguisement de la console peut ne pas avoir ces os.
	if bone < 0:
		return null
	var grip := BoneAttachment3D.new()
	grip.name = called
	bones.add_child(grip)
	grip.bone_idx = bone
	var made := (load("res://assets/models/objets/%s.glb" % model) as PackedScene).instantiate() as Node3D
	grip.add_child(made)
	made.transform = at
	for k in body.skin.get_bind_count():
		if body.skin.get_bind_bone(k) == bone or body.skin.get_bind_name(k) == bones.get_bone_name(bone):
			made.transform = body.skin.get_bind_pose(k) * at
	return made


## Un petit coffre de bois cerclé de laiton, creux, doublé de velours, au couvercle bombé fait de douelles.
## Il s'ouvre par « Couvercle » ; on le tient par « Caisse ».
static func coffre(parent: Node3D) -> Node3D:
	const WIDE := 0.54
	const DEEP := 0.35
	const TALL := 0.23
	var brass := Color("e8b848")
	var shine := Color("ffdc80")
	var velvet := Color("8c2f46")
	var chest := Node3D.new()
	parent.add_child(chest)
	var box := Node3D.new()
	box.name = "Caisse"
	chest.add_child(box)
	var plank := func(at: Node3D, p: Vector3, size: Vector3, k: int) -> MeshInstance3D:
		var made := Props.part(at, "box", p, size, Color.WHITE)
		made.material_override = Props.wood([Den.LOG, Den.LOG.lightened(0.10), Den.LOG.darkened(0.10)][k % 3])
		return made
	Props.part(box, "box", Vector3(0, 0.03, 0), Vector3(WIDE, 0.05, DEEP), Den.DARK)
	Props.part(box, "box", Vector3(0, 0.065, 0), Vector3(WIDE - 0.08, 0.03, DEEP - 0.08), velvet)
	for s: float in [-1.0, 1.0]:
		# Deux planches par côté, et le velours derrière.
		for k in 2:
			plank.call(box, Vector3(0, 0.075 + 0.105 * k, s * (DEEP / 2 - 0.016)), Vector3(WIDE, 0.100, 0.032), k + int(s))
			plank.call(box, Vector3(s * (WIDE / 2 - 0.016), 0.075 + 0.105 * k, 0), Vector3(0.032, 0.100, DEEP - 0.05), k + 1)
		Props.part(box, "box", Vector3(0, 0.13, s * (DEEP / 2 - 0.040)), Vector3(WIDE - 0.07, 0.17, 0.018), velvet)
		Props.part(box, "box", Vector3(s * (WIDE / 2 - 0.040), 0.13, 0), Vector3(0.018, 0.17, DEEP - 0.07), velvet)
		# Une poignée de corde, passée dans deux anneaux.
		Props.root(box, [Vector3(s * (WIDE / 2 + 0.005), 0.165, -0.07), Vector3(s * (WIDE / 2 + 0.045), 0.115, 0), Vector3(s * (WIDE / 2 + 0.005), 0.165, 0.07)], 0.022, 0.022, Color("e9d2a0"))
		for z: float in [-1.0, 1.0]:
			Props.part(box, "ball", Vector3(s * (WIDE / 2 + 0.004), 0.165, 0.07 * z), Vector3.ONE * 0.036, brass)
			# Aux coins : une cornière, ses clous, un pied rond.
			var corner := Vector3(s * (WIDE / 2 - 0.018), 0, z * (DEEP / 2 - 0.018))
			Props.part(box, "box", corner + Vector3(0, TALL / 2 + 0.005, 0), Vector3(0.052, TALL + 0.006, 0.052), brass)
			Props.part(box, "ball", corner + Vector3(0.006 * s, 0.0, 0.006 * z), Vector3(0.075, 0.055, 0.075), brass.darkened(0.12))
			for y: float in [0.05, 0.19]:
				Props.part(box, "ball", corner + Vector3(0, y, 0.027 * z), Vector3(0.022, 0.022, 0.012), shine)
	# La serrure.
	Props.part(box, "box", Vector3(0, 0.150, -DEEP / 2 - 0.006), Vector3(0.12, 0.13, 0.018), brass)
	Props.part(box, "ball", Vector3(0, 0.150, -DEEP / 2 - 0.016), Vector3(0.036, 0.036, 0.012), Den.DARK)
	Props.part(box, "box", Vector3(0, 0.128, -DEEP / 2 - 0.016), Vector3(0.014, 0.036, 0.010), Den.DARK)
	var lid := Node3D.new()
	lid.name = "Couvercle"
	chest.add_child(lid)
	# La charnière, du côté de Mamie. Le berceau du couvercle est un demi-rond autour de « axis ».
	lid.position = Vector3(0, TALL + 0.008, DEEP / 2)
	var axis := Vector3(0, 0.0, -DEEP / 2)
	var arch := func(x: float, wide: float, radius: float, thick: float, tint: Variant) -> void:
		for k in 9:
			var a := PI * (k + 0.5) / 9.0
			var p := axis + Vector3(x, sin(a) * radius * 0.86, cos(a) * radius)
			var size := Vector3(wide, thick, PI * radius / 9.0 * 1.10)
			var stave: MeshInstance3D = plank.call(lid, p, size, k) if tint == null else Props.part(lid, "box", p, size, tint)
			stave.rotation.x = PI / 2.0 - a
	arch.call(0.0, WIDE, DEEP / 2 - 0.012, 0.026, null)
	arch.call(0.0, WIDE - 0.05, DEEP / 2 - 0.032, 0.014, velvet)
	for s: float in [-1.0, 1.0]:
		arch.call(s * (WIDE / 2 - 0.022), 0.050, DEEP / 2 + 0.002, 0.026, brass)
		arch.call(s * 0.115, 0.034, DEEP / 2 + 0.001, 0.022, brass)
		# Les joues : des lattes de plus en plus courtes, sous l'arrondi.
		for k in 5:
			var y := (k + 0.5) / 5.0
			plank.call(lid, axis + Vector3(s * (WIDE / 2 - 0.028), y * 0.135, 0), Vector3(0.026, 0.0275, (DEEP - 0.04) * sqrt(1.0 - y * y)), k)
		for a: float in [0.6, PI / 2.0, PI - 0.6]:
			Props.part(lid, "ball", axis + Vector3(s * (WIDE / 2 - 0.022), sin(a) * (DEEP / 2 + 0.016) * 0.86, cos(a) * (DEEP / 2 + 0.016)), Vector3.ONE * 0.022, shine)
		Props.part(lid, "drum", Vector3(s * 0.115, -0.004, 0.012), Vector3(0.034, 0.07, 0.034), brass.darkened(0.15)).rotation.z = PI / 2.0
	# Le moraillon tombe sur la serrure.
	Props.part(lid, "box", axis + Vector3(0, 0.012, -DEEP / 2 - 0.012), Vector3(0.060, 0.075, 0.018), shine)
	return chest
