extends SceneTree
## godot --script res://tools/apercu.gd   (avec un affichage : une fenêtre s'ouvre, puis se ferme seule)
## Cinq vues à ouvrir dans l'éditeur, dans apercu/ : monde (l'île entière au début d'une partie), habitants, objets,
## batiments et poissons (tout côte à côte, avec le fichier à modifier sous chacun). Le jeu construit tout au lancement
## (world.gd), la scène world.tscn est donc vide dans la vue 3D.
## Rien ne lit ces fichiers : y déplacer quelque chose ne change pas le jeu. Mais les modèles et les dessins de objets,
## batiments et poissons y sont liés à leur vrai fichier : modifié, il change ici et dans le jeu. Le reste est une photo.

const OUT := "res://apercu/%s.scn"
## L'éditeur oublie d'appliquer le réglage enregistré dans la scène (ShaderGlobalsOverride) : on le lui redit une fois ouverte.
const FLAT := """@tool
extends ShaderGlobalsOverride

func _ready() -> void:
	# Les modèles liés à leur fichier : les mêmes matières et le même contour que dans le jeu.
	for one in owner.get_children():
		if one.is_in_group(\"modele\"):
			Toon.apply(one)
			Toon.outline(one)
	await get_tree().process_frame
	set(\"params/world_curve\", 0.0)
"""
## Le dôme du ciel suit la caméra du jeu.
const SKIPPED := ["SkyDome", "Split", "HUD"]
const FOLK := [["Shopkeeper_rounded", "pruneau", "civet", "terrine", "moutarde", "cannelle", "mamie_clapier", "papy", "papa", "maman", "romarin"],
	["scarabee", "scarabienvenue", "scarabosse", "scarabraise", "scarabarre", "phenix", "abeille", "ouvriere", "deleguee", "gardienne_a", "gardienne_b", "reine"],
	["pingouverneur", "pingrincheux", "pinglagla", "pingouaille", "portemanteau", "scorpoete", "scorpionniere", "scorpiment", "taupe_chef", "taupe_forge", "taupe", "taupe_dort"]]

var _count := 0
## Dans l'éditeur, on regarde de bien plus haut que dans le jeu : ce qui s'efface au loin s'efface plus loin.
var _far := 4.0


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	await process_frame
	var game := root.get_node("Game")
	# Un profil à part : les parties du joueur ne sont pas touchées.
	game.profile = "user://apercu.cfg"
	game.load_profile()
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	world.preview = true
	root.add_child(world)
	await world.built
	# Tout de suite, avant qu'ils ne retirent ou n'abaissent ce qui est loin de la caméra.
	for one in world.find_children("*", "Horizon", true, false) + world.find_children("*", "CurveFollow", true, false):
		one.set_process(false)
	# L'accueil les cache, et ne sème pas les coquillages.
	world.get_node("BusStops").show()
	world._spawn_shells()
	await _pose(world)
	var err := _save(world, "monde", world.get_node("WorldEnvironment"), [])
	var folk := Node3D.new()
	folk.name = "Habitants"
	root.add_child(folk)
	_line_up(folk)
	await _pose(folk)
	err = maxi(err, _save(folk, "habitants", world.get_node("WorldEnvironment"), [world.get_node("Sun")]))
	for title: String in ["objets", "batiments", "poissons"]:
		var photo := _frame(title, world.get_node("WorldEnvironment"), [world.get_node("Sun")])
		call("_" + title, photo, world)
		err = maxi(err, _pack(photo, title))
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(game.profile + suffix)
	quit(err)


## Laisse chacun prendre la pose, et note celle de ses os : les gestes (pattes sur l'arrosoir, tête tournée) ne durent que
## le temps d'une image.
func _pose(from: Node) -> void:
	for skel: Skeleton3D in from.find_children("*", "Skeleton3D", true, false):
		skel.skeleton_updated.connect(func(): skel.set_meta("pose", range(skel.get_bone_count()).map(skel.get_bone_pose)))
	for i in 20:
		await process_frame


func _line_up(folk: Node3D) -> void:
	for row in FOLK.size():
		for i in FOLK[row].size():
			var who: String = FOLK[row][i]
			var one: Node3D = load("res://assets/models/%s.glb" % who).instantiate()
			folk.add_child(one)
			one.name = who
			# En gradins, comme sur une photo de classe.
			var at := Vector3(((FOLK[row].size() - 1) / 2.0 - i) * 2.4, row * 3.4, row * 2.0)
			one.position = at
			Toon.apply(one)
			Toon.outline(one)
			if who == "abeille":
				# Elle regarde vers +X, et n'est pas plus grosse qu'un poing.
				one.rotation.y = PI / 2
				one.scale = Vector3.ONE * 3.0
				one.position.y += 1.2
			for player: AnimationPlayer in one.find_children("*", "AnimationPlayer", true, false):
				if player.has_animation("reste"):
					player.play("reste")
			var label := Label3D.new()
			label.text = "marchand" if who == "Shopkeeper_rounded" else who
			label.pixel_size = 0.009
			label.rotation.y = PI
			label.position = at + Vector3(0, -0.25, -0.2)
			folk.add_child(label)


# --- Tout côte à côte ------------------------------------------------------------------------

func _objets(photo: Node3D, world: Node3D) -> void:
	var story := ["disquette", "disquette_6", "cle_scarabees", "ecailles_roc", "coeur_lave", "cuir_murene", "braise", "plume", "demi_echarpe", "demi_echarpe_2", "cle_phare", "souffle", "bottes_cire",
		"foulard", "lanterne", "casque", "statuette_rouge", "statuette_bleue", "statuette_jaune", "statuettes", "cloche", "cle_sardine", "piece", "gps"]
	var chest := Node3D.new()
	# Chargés ici : à la lecture de cet outil, les autoloads dont ils ont besoin n'existent pas encore.
	load("res://scripts/tresors.gd").coffre(chest)
	# Chaque arme, puis la même au niveau 7, avec ses effets.
	var arms := []
	for id: String in load("res://scripts/weapons.gd").LIST:
		for end: String in ["", "_max"]:
			var one: Array = _model("assets/armes/%s%s.tscn" % [id, end])
			one[0].basis = Basis(Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, -1, 0)) * one[0].basis
			arms.append(one)
	var icons := Array(DirAccess.get_files_at("res://assets/ui/icons")).filter(func(file): return file.ends_with(".png"))
	var winks := Array(DirAccess.get_files_at("res://assets/models/curios")).filter(func(file): return file.ends_with(".glb"))
	_rows(photo, [
		icons.map(func(file): return _drawing("assets/ui/icons/" + file, file.get_basename())),
		winks.map(func(file): return _model("assets/models/curios/" + file, true)),
		arms,
		["fishodex", "lapinodex", "pioche_volcanique", "oeuf_phenix"].map(func(id): return _model("assets/models/%s.glb" % id)) + [[_twin(chest, photo), "coffre", "scripts/tresors.gd"],
			[_twin(world.get_node("Shells").get_child(0), photo), "coquillage", "scripts/shell.gd"]],
		story.slice(12).map(func(id): return _model("assets/objets/%s.tscn" % id)),
		story.slice(0, 12).map(func(id): return _model("assets/objets/%s.tscn" % id))], true)
	chest.free()


func _batiments(photo: Node3D, world: Node3D) -> void:
	var zones := []
	for i in 6:
		zones.append([])
	for one: Array in Bourgs.all():
		var zone: int = Bourgs.ARCHES.find_key(one[0]) - 1 if one[0] in Bourgs.ARCHES.values() else Pays.zone(one[1].x, one[1].y)
		if zone < 6 and not zones.any(func(row): return one[0] in row):
			zones[zone].append(one[0])
	zones[0].append_array(["pont", "wc_cabane", "table_pique_nique", "bus_sign", "campfire"])
	zones[1].append_array(["maison_scarabee_a", "maison_scarabee_b", "maison_scarabee_c", "cabane_scarabosse", "forge", "arche_scarabourg", "lampe_scarabee", "brasier", "porte_volcan", "muraille_volcan", "bain_marie"])
	zones[3].append_array(["porte_ruche", "muraille_ruche", "vanne_miel"])
	zones[5].append_array(["grande_boite", "porte_violette", "etai", "echelle", "colonne"])
	# Ce qui pousse et ce qui traîne : la Ruche, puis le volcan.
	zones.append(["fleur_a", "fleur_f", "fleur_g", "fleur_b", "fleur_h", "fleur_i", "fleur_c", "fleur_d", "fleur_e", "bouton", "feuillage", "fougere", "champignon", "cire_sauvage", "champ_lavande", "champ_tournesol", "champ_coquelicot", "champ_tulipe_a", "champ_tulipe_b", "champ_tulipe_c",
		"orgues", "bloc_volcan", "bombe_lave", "obsidienne", "cailloux_volcan", "pousse_cendre"])
	var rows := zones.map(func(row): return row.map(func(id): return _model("assets/models/%s.glb" % id)))
	# Ceux du village sont bâtis par le code : on les photographie.
	var built: Array = [["Casino", "casino", "scripts/casino/casino_building.gd"], ["Burrow", "terrier", "scripts/burrow.gd"], ["Plaza", "place", "scripts/plaza.gd"]]
	built.append_array(load("res://scripts/hameau.gd").HOMES.keys().map(func(who): return ["Hameau/" + who, "chez " + who, "scripts/hameau.gd"]))
	rows.push_front([_model("assets/models/Shop.glb")] + built.map(func(one): return [_twin(world.get_node(one[0]), photo, one[0] != "Plaza"), one[1], one[2]]))
	_rows(photo, rows, false)


func _poissons(photo: Node3D, _world: Node3D) -> void:
	var db := root.get_node("FishDB")
	var left := Array(DirAccess.get_files_at("res://assets/textures/fish")).filter(func(file): return file.ends_with(".png"))
	var rows := []
	for zone in db.ZONES.size():
		var here: Array = db.FISH.filter(func(fish): return fish.zone == zone)
		here.sort_custom(func(a, b): return a.rarity + 9 * int(a.has("boss")) < b.rarity + 9 * int(b.has("boss")))
		rows.push_front(here.map(func(fish): return _drawing("assets/textures/fish/%s.png" % fish.id, fish.name)))
		left = left.filter(func(file): return not here.any(func(fish): return fish.id + ".png" == file))
	# Les autres dessins des mêmes : l'armure du Croque-Magma, le Surgelé qui dort…
	rows.push_front(left.map(func(file): return _drawing("assets/textures/fish/" + file, file.get_basename())))
	_rows(photo, rows, true)


## [nœud, nom, fichier à modifier]. Le modèle est lié à son fichier, et habillé à l'ouverture (FLAT).
## « back » : son devant est de l'autre côté.
func _model(file: String, back := false) -> Array:
	var made: Node3D = load("res://" + file).instantiate()
	made.rotation.y = PI if back else 0.0
	if file.ends_with(".glb"):
		made.add_to_group("modele", true)
	return [made, file.get_file().get_basename(), file]


func _drawing(file: String, title: String) -> Array:
	var art := Sprite3D.new()
	art.texture = load("res://" + file)
	art.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	art.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	art.rotation.y = PI
	return [art, title, file]


func _twin(from: Node3D, photo: Node3D, back := false) -> Node3D:
	var made := Node3D.new()
	photo.add_child(made)
	_copy(from, made, photo)
	photo.remove_child(made)
	made.rotation.y = PI if back else 0.0
	return made


## Range tout par lignes, la première devant. « wall » : chacun à la même taille, les lignes l'une sur l'autre.
func _rows(photo: Node3D, rows: Array, wall: bool) -> void:
	const CELL := 1.7
	var depth := 0.0
	for r in rows.size():
		var row: Array = rows[r]
		var boxes := row.map(func(one): return _box(one[0], Transform3D.IDENTITY))
		var wide: Array = boxes.map(func(box): return 2.5 if wall else maxf(box.size.x, 2.0) + 2.5)
		var x: float = wide.reduce(func(sum, w): return sum + w, 0.0) / 2.0
		var deep: float = boxes.reduce(func(most, box): return maxf(most, box.size.z), 0.0)
		for i in row.size():
			var one: Node3D = row[i][0]
			var box: AABB = boxes[i]
			x -= wide[i] / 2.0
			var spot := Vector3(x, r * 2.9, 0) if wall else Vector3(x, 0, depth + deep / 2.0)
			var by := CELL / maxf(box.size.y, box.size.x) if wall else 1.0
			var mid := box.get_center() if wall else Vector3(box.get_center().x, 0, box.get_center().z)
			one.transform = Transform3D(Basis.from_scale(Vector3.ONE * by), spot - mid * by) * one.transform
			one.name = String(row[i][2]).get_file().get_basename() if row[i][2].get_extension() != "gd" else row[i][1]
			photo.add_child(one, true)
			one.owner = photo
			for bit in one.find_children("*", "", true, false):
				if one.scene_file_path == "":
					bit.owner = photo
			_count += 1
			var label := Label3D.new()
			label.text = "%s\n%s" % [row[i][1], row[i][2]]
			label.font_size = 30 if wall else 36
			label.pixel_size = 0.0042 if wall else 0.012
			label.width = 2.4 / label.pixel_size
			label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY if wall else TextServer.AUTOWRAP_OFF
			label.rotation.y = PI
			label.position = spot + (Vector3(0, -1.2, -0.1) if wall else Vector3(0, 0.5, -deep / 2.0 - 1.6))
			photo.add_child(label)
			label.owner = photo
			x -= wide[i] / 2.0
		depth += deep + 7.0


## L'encombrement de tout ce qui se voit là-dessous.
func _box(one: Node, pose: Transform3D) -> AABB:
	var at := pose * (one as Node3D).transform if one is Node3D else pose
	var box := AABB()
	if one is MeshInstance3D:
		box = at * (one as MeshInstance3D).get_aabb()
	elif one is Sprite3D:
		# Un dessin ne connaît pas sa taille avant d'être affiché.
		var size: Vector2 = one.texture.get_size() * one.pixel_size
		box = at * AABB(Vector3(-size.x / 2.0, -size.y / 2.0, 0), Vector3(size.x, size.y, 0.001))
	for child in one.get_children():
		var more := _box(child, at)
		if more.size != Vector3.ZERO:
			box = more if box.size == Vector3.ZERO else box.merge(more)
	return box


# --- Écrire la scène ---------------------------------------------------------------------------

func _save(from: Node3D, title: String, air: WorldEnvironment, more: Array) -> Error:
	var photo := _frame(title, air, more)
	_copy(from, photo, photo)
	return _pack(photo, title)


## La scène vide : le monde à plat, le ciel et le soleil.
func _frame(title: String, air: WorldEnvironment, more: Array) -> Node3D:
	var photo := Node3D.new()
	photo.name = title.capitalize()
	# Dans l'éditeur, le monde en rouleau plongerait sous l'horizon dès qu'on prend de la hauteur : on le déroule.
	var flat := ShaderGlobalsOverride.new()
	flat.name = "MondePlat"
	photo.add_child(flat)
	flat.owner = photo
	var remind := GDScript.new()
	remind.source_code = FLAT
	remind.reload()
	flat.set_script(remind)
	var sky := WorldEnvironment.new()
	sky.name = "Ciel"
	sky.environment = air.environment.duplicate()
	sky.environment.fog_enabled = false
	photo.add_child(sky)
	sky.owner = photo
	for one: Node in more:
		var twin := one.duplicate(0)
		photo.add_child(twin)
		twin.owner = photo
	_count = 0
	return photo


func _pack(photo: Node3D, title: String) -> Error:
	DirAccess.make_dir_recursive_absolute(OUT.get_base_dir())
	var pack := PackedScene.new()
	var err := pack.pack(photo)
	if err == OK:
		err = ResourceSaver.save(pack, OUT % title, ResourceSaver.FLAG_COMPRESS)
	print("APERCU %s : %d objets, %s" % [OUT % title, _count, error_string(err)])
	photo.free()
	return err


## Recopie ce qui se voit sous « from », sans scripts, collisions, fumées ni lampes (de jour elles n'éclairent rien, et l'éditeur
## couvre tout de leurs icônes). Rend faux s'il n'y avait rien à voir.
func _copy(from: Node, to: Node, top: Node) -> bool:
	var any := false
	for one in from.get_children():
		if not one is Node3D or one is Camera3D or one is OmniLight3D or one is SpotLight3D or one is CPUParticles3D or String(one.name) in SKIPPED:
			continue
		# Un grand semis découpé par Horizon n'a plus de calque : ses carrés sont ses enfants.
		var drawn: bool = one is VisualInstance3D and one.layers != 0
		var made: Node3D = ClassDB.instantiate(one.get_class() if drawn or one is Skeleton3D or one is BoneAttachment3D else "Node3D")
		made.name = one.name
		to.add_child(made)
		made.owner = top
		if made.get_class() == "Node3D":
			made.transform = one.transform
			made.visible = one.visible
		else:
			for p in one.get_property_list():
				if p.usage & PROPERTY_USAGE_STORAGE and p.name != "script" and not p.name.begins_with("metadata/"):
					made.set(p.name, one.get(p.name))
		if one.has_meta("pose"):
			var pose: Array = one.get_meta("pose")
			for i in pose.size():
				made.set_bone_pose(i, pose[i])
		if made is GeometryInstance3D:
			made.visibility_range_end *= _far
		if _copy(one, made, top) or drawn:
			any = true
			_count += int(drawn)
		else:
			made.free()
	return any
