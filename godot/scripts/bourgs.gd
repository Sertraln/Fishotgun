class_name Bourgs
extends Node3D
## Tout ce qui est bâti dans les nouvelles zones : Byzzance (la Ruche), Sablé-les-Dunes (le Désert), Pingouville et ses
## environs (la Banquise), les entrées de la Mine et les arches des passages.
## Une seule table, PLACES : modèle, place, point que regarde sa façade, taille. Le reste du décor (tools/bake_semis.gd)
## contourne ces emplacements, et tests/decor_run.gd vérifie que rien ne se touche ni ne trempe.
## Aucun autoload ici : les outils chargent ce fichier.

const MODELS := "res://assets/models/%s.glb"
const PLACES := [
	# --- Byzzance : le palais au fond de la place, les ruches autour.
	["byzzance_palais", Vector2(-173, -36.5), Vector2(-160, -16), 1.0],
	["ruche_a", Vector2(-140.5, -47), Vector2(-150, -44), 1.15],
	["ruche_b", Vector2(-146, -1.5), Vector2(-158, -10), 1.15],
	["ruche_c", Vector2(-199, -28.5), Vector2(-196, -17), 1.1],
	["ruche_b", Vector2(-161, -60), Vector2(-149, -58), 1.1],
	["ruche_a", Vector2(-183, 0), Vector2(-180, -12), 1.1],
	["panneau_ruche", Vector2(-140, -25.5), Vector2(-128, -22), 1.0],
	["lampe_ruche", Vector2(-152, -14), Vector2(-152, -18), 1.0],
	["lampe_ruche", Vector2(-158, -7), Vector2(-160, -16), 1.0],
	["lampe_ruche", Vector2(-148.8, -23.8), Vector2(-160, -16), 1.0],
	["lampe_ruche", Vector2(-168.5, -19.5), Vector2(-160, -16), 1.0],
	["pots_miel", Vector2(-155, -8.8), Vector2(-160, -16), 1.25],
	["pots_miel", Vector2(-148.5, -9), Vector2(-150, -18), 1.1],
	["alveoles", Vector2(-145.8, -34), Vector2(-160, -16), 0.8],
	["alveoles", Vector2(-157, -46), Vector2(-160, -16), 1.0],
	["pompe_miel", Vector2(-174.4, 55.9), Vector2(-190, 40), 0.95],
	["pots_miel", Vector2(-170, 51), Vector2(-164, 48), 1.1],
	["lampe_ruche", Vector2(-210, -109.5), Vector2(-206, -112), 1.0],
	# --- Sablé-les-Dunes : le puits au croisement, les étals, les maisons d'argile, la tour du vent.
	["puits_desert", Vector2(-122, 146), Vector2(-94, 112), 1.0],
	["adobe_a", Vector2(-141.5, 148.5), Vector2(-124, 147), 1.15],
	["adobe_b", Vector2(-102.5, 141.5), Vector2(-120, 146), 1.1],
	["adobe_c", Vector2(-105, 154.5), Vector2(-116, 150), 1.1],
	["adobe_a", Vector2(-146, 164.6), Vector2(-136, 161), 1.05],
	["adobe_c", Vector2(-130, 129.5), Vector2(-124, 142), 1.1],
	["tour_vent", Vector2(-118, 160.5), Vector2(-121, 148), 1.1],
	["etal_epices", Vector2(-126.4, 137), Vector2(-123, 145), 1.0],
	["etal_tapis", Vector2(-112.8, 143.5), Vector2(-120, 146), 1.0],
	["etal_epices", Vector2(-131.5, 151), Vector2(-123, 147), 1.0],
	["etal_tapis", Vector2(-122, 155.5), Vector2(-122, 147), 1.0],
	["tas_epices", Vector2(-134.6, 146), Vector2(-122, 146), 0.9],
	["tas_epices", Vector2(-110.5, 148.8), Vector2(-122, 146), 0.9],
	["panneau_desert", Vector2(-104, 132), Vector2(-100.5, 121), 1.0],
	["lampe_desert", Vector2(-113.4, 138.6), Vector2(-122, 146), 1.0],
	["lampe_desert", Vector2(-115.2, 149), Vector2(-122, 146), 1.0],
	["lampe_desert", Vector2(-128.6, 146), Vector2(-122, 146), 1.0],
	["lampe_desert", Vector2(-139.6, 157.4), Vector2(-134, 160), 1.0],
	["palmier", Vector2(-137, 140.6), Vector2(-122, 146), 1.0],
	["ponton_epices", Vector2(-123.5, 205.5), Vector2(-124, 220), 1.0],
	["tambour", Vector2(-62.5, 223), Vector2(-60, 214), 1.15],
	["lampe_desert", Vector2(-68.5, 218), Vector2(-62, 216), 1.0],
	["arret_perdu", Vector2(-219.5, 205), Vector2(-212, 197), 1.0],
	# --- Pingouville, puis l'igloo du pêcheur, le phare et l'entrepôt.
	["igloo_mairie", Vector2(-65.5, -102), Vector2(-52, -99), 1.0],
	["igloo_a", Vector2(-74.5, -88), Vector2(-64, -91), 1.0],
	["igloo_b", Vector2(-79.5, -107.5), Vector2(-70, -112), 1.0],
	["igloo_b", Vector2(-58.5, -88), Vector2(-59, -98), 1.0],
	["igloo_a", Vector2(-54.5, -108.6), Vector2(-53, -100), 0.95],
	["sechoir", Vector2(-66.5, -87.5), Vector2(-62, -96), 1.0],
	["traineau", Vector2(-55.5, -95), Vector2(-50, -101), 1.0],
	["lampe_glace", Vector2(-50.6, -104.2), Vector2(-52, -100), 1.0],
	["lampe_glace", Vector2(-67, -94), Vector2(-60, -96), 1.0],
	["lampe_glace", Vector2(-72, -112.5), Vector2(-68, -116), 1.0],
	["panneau_glace", Vector2(-47.5, -118.5), Vector2(-36, -112), 1.0],
	["caisses_violettes", Vector2(-82, -99), Vector2(-70, -96), 0.9],
	["igloo_a", Vector2(-48, -80), Vector2(-43, -87), 1.0],
	["phare", Vector2(49.5, -195), Vector2(45.5, -187), 1.0],
	["traineau", Vector2(41, -194), Vector2(44, -185), 1.0],
	["lampe_glace", Vector2(48.6, -185), Vector2(45, -188), 1.0],
	["entrepot", Vector2(155, -151), Vector2(144.5, -162.5), 1.0],
	["caisses_violettes", Vector2(142.6, -152.8), Vector2(146, -163), 1.0],
	["caisses_violettes", Vector2(152.5, -166), Vector2(146, -163), 0.85],
	["traineau", Vector2(142, -170), Vector2(130, -170), 1.0],
	["lampe_glace", Vector2(141.6, -157.5), Vector2(146, -163), 1.0],
	["ponton_glace", Vector2(104.6, -135.2), Vector2(118, -140), 1.0],
	# --- La Mine : la halte et ses taupinières, le carreau et son chevalement.
	["taupiniere_a", Vector2(15.4, 162.2), Vector2(8, 160), 1.0],
	["taupiniere_b", Vector2(-0.8, 168), Vector2(6, 169), 1.1],
	["panneau_mine", Vector2(0.4, 162.4), Vector2(5, 150), 1.0],
	["lampe_mine", Vector2(10.6, 157.6), Vector2(7, 158), 1.0],
	["butte_taupe", Vector2(-0.5, 172.6), Vector2(9, 172), 1.2],
	["chevalement", Vector2(61, 238), Vector2(57, 226), 1.0],
	["taupiniere_b", Vector2(62.5, 214.5), Vector2(56, 222), 1.1],
	["taupiniere_a", Vector2(42.4, 224.6), Vector2(50, 223), 1.0],
	["lampe_mine", Vector2(58, 218), Vector2(53, 222), 1.0],
	["lampe_mine", Vector2(54, 231), Vector2(52, 224), 1.0],
	["butte_taupe", Vector2(66.5, 219), Vector2(60, 222), 1.0],
	["wagon_vide", Vector2(68.5, 235.5), Vector2(64, 228), 1.0],
	["argent", Vector2(52, 236.5), Vector2(52, 226), 1.1],
	["par_ici", Vector2(-4, 186.6), Vector2(1, 184), 1.0],
	["par_ici", Vector2(70.5, 231.5), Vector2(74, 226), 1.0],
	["par_ici", Vector2(139, 226), Vector2(142, 219), 1.0],
]
## Pas d'arche pour le Désert : la chaleur suffit à le fermer (canicule.gd). Mais on y va depuis la Ruche, par la sienne.
const ARCHES := {2: "arche_volcan", 3: "arche_glace", 4: "arche_ruche", 6: "arche_mine"}

## Ce qui est rond et simple : rayon et hauteur d'un pilier. Tout le reste a sa forme exacte.
const ROUND := {"byzzance_palais": Vector2(8.7, 14), "ruche_a": Vector2(2.5, 6), "ruche_b": Vector2(2.35, 6), "palmier": Vector2(0.4, 5),
	"phare": Vector2(2.3, 12), "tour_vent": Vector2(1.6, 9), "lampe_ruche": Vector2(0.2, 3), "lampe_desert": Vector2(0.25, 3), "lampe_glace": Vector2(0.2, 3), "lampe_mine": Vector2(0.25, 3),
	"taupiniere_a": Vector2(2.5, 2.4), "taupiniere_b": Vector2(2.0, 2.1), "par_ici": Vector2(0.15, 1.8), "panneau_ruche": Vector2(0.16, 3)}
## Les tourelles du palais, en plus de son pilier : place, rayon.
const TURRETS := {"byzzance_palais": [Vector3(8.78, 0, -1.5), Vector3(-8.78, 0, -1.5)]}
## Où brille la lanterne de chaque lampadaire.
const LANTERNS := {"lampe_ruche": Vector3(0, 2.6, -1.22), "lampe_desert": Vector3(0, 2.4, -0.85), "lampe_glace": Vector3(0, 2.4, -0.65), "lampe_mine": Vector3(0, 2.2, -0.75)}
## Les écriteaux : place du texte, hauteur des lettres, texte, couleur.
const SIGNS := {
	"panneau_ruche": [Vector3(0, 2.36, -0.31), 0.5, "Byzzance", "5c3520"],
	"panneau_desert": [Vector3(0, 1.75, -0.08), 0.42, "Sablé-les-Dunes", "8a3a1c"],
	"panneau_glace": [Vector3(0, 1.85, -0.08), 0.5, "Pingouville", "2d4c8f"],
	"panneau_mine": [Vector3(0, 1.95, -0.11), 0.36, "Taupinambour", "fff4d8"],
	"par_ici": [Vector3(0.05, 1.58, -0.19), 0.32, "Par ici", "fff4d8"]}
## Les teintes qui restent allumées la nuit : fenêtres et lanternes.
const LIT := ["ffe39a", "ffe08a", "ffd257", "ffc257"]
## Les plantes de la Ruche (tools/fleurs.py) laissent voir le lapin ; les petites ne sont pas cernées, et celles des champs
## s'écartent devant lui.
const FLORA := ["fleur_", "champ_", "fougere", "feuillage", "bouton", "arbre_", "buisson_", "roseaux", "herbe_", "fleurs_pre"]
const THIN := ["champ_", "fougere", "fleurettes", "touffe_miel", "pousse_cendre", "cailloux_volcan", "herbe_", "fleurs_pre", "roseaux", "nenuphar"]

static var _meshes := {}
static var _plots := []

var world: Node3D


## Tout ce qui est posé, arches et entrées de la Mine comprises : modèle, place, angle, taille.
static func all() -> Array:
	var list := []
	for one: Array in PLACES:
		list.append([one[0], one[1], Props.toward(one[1], one[2]), one[3]])
	for i in Pays.GATES.size():
		var gate := Pays.GATES[i]
		if not arch(i):
			continue
		var at := Vector2(gate.x, gate.y)
		# L'emblème de la Ruche regarde toujours dehors, même quand on arrive de l'intérieur.
		list.append([arch(i), at, Props.toward(at, Pays.BEFORE[i]) + (PI if Pays.OUTSIDE[i] == Pays.RUCHE and arch(i) == "arche_ruche" else 0.0), 1.0])
	for i in Pays.MOUTHS.size():
		var one := Pays.MOUTHS[i]
		var at := Vector2(one.x, one.y)
		var ahead := (Vector2(one.z, one.w) - at).normalized()
		var yaw := Props.toward(at, Vector2(one.z, one.w))
		list.append(["mine_entree", at, yaw, 1.0])
		list.append(["rails", at + ahead * 4.65, yaw, 1.0])
		list.append(["wagon" if i % 2 == 0 else "wagon_vide", at + ahead * 4.9, yaw, 1.0])
		list.append(["lampe_mine", at + ahead * 4.4 + ahead.orthogonal() * 3.4, yaw, 1.0])
		list.append(["argent", at + ahead * 5.2 - ahead.orthogonal() * 6.4, yaw + 1.0, 1.0])
	return list


## L'arche de ce passage, ou rien.
static func arch(i: int) -> String:
	return ARCHES.get(int(Pays.GATES[i].z), "arche_ruche" if Pays.OUTSIDE[i] == Pays.RUCHE else "")


## Le modèle fondu en un seul maillage aux couleurs peintes sur les sommets, puis ses fenêtres allumées. Une passe
## d'affichage au lieu d'une quinzaine.
static func mesh(model: String) -> ArrayMesh:
	if not _meshes.has(model):
		var scene: Node = load(MODELS % model).instantiate()
		if scene.find_children("*", "MeshInstance3D", true, false).any(func(view: MeshInstance3D) -> bool: return (view.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture != null):
			_meshes[model] = _painted(scene, model)
			return _meshes[model]
		var dull := []
		var bright := []
		for view: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			for s in view.mesh.get_surface_count():
				var tint: Color = (view.mesh.surface_get_material(s) as BaseMaterial3D).albedo_color
				var lit := LIT.any(func(code: String) -> bool: return Color(code).to_rgba32() == tint.to_rgba32() or Vector3(tint.r, tint.g, tint.b).distance_to(Vector3(Color(code).r, Color(code).g, Color(code).b)) < 0.012)
				(bright if lit else dull).append([view.mesh, view.transform, tint, s])
		scene.free()
		_meshes[model] = Props.light([dull, bright].filter(func(lot): return lot).map(Props.melted))
	return _meshes[model]


## Ceux qui ont une image (tools/batir.py) la gardent : la matière, puis ce qui éclaire.
static func _painted(scene: Node, model: String) -> ArrayMesh:
	var made := ImporterMesh.new()
	var starts := func(list: Array) -> bool: return list.any(func(one: String) -> bool: return model.begins_with(one))
	for view: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var paint := Toon.to_toon(view.mesh.surface_get_material(0)) as ShaderMaterial
		if view.name == "Lueur":
			paint = Toon.lit(paint)
		elif paint.shader == Toon._shader and paint.next_pass == null and view.name != "Visage" and not starts.call(THIN):
			paint.next_pass = Toon.line()
		if starts.call(FLORA):
			paint.set_shader_parameter("see_through", true)
			paint.set_shader_parameter("yields", model.begins_with("champ_"))
			if paint.next_pass:
				paint.next_pass.shader = preload("res://shaders/line_voile.gdshader")
		var piece := SurfaceTool.new()
		piece.append_from(view.mesh, 0, view.transform)
		made.add_surface(Mesh.PRIMITIVE_TRIANGLES, piece.commit_to_arrays(), [], {}, paint)
	scene.free()
	# De loin, bien moins de triangles pour la même image. Les fleurs ont leurs propres versions (flore.gd).
	if not starts.call(FLORA):
		made.generate_lods(60.0, -1.0, [])
	return made.get_mesh()


## Les deux matières de tous ces modèles : le toon, cerné sauf pour les brins d'herbe, et ce qui éclaire.
static func dress(view: GeometryInstance3D, look: Mesh, inked := true) -> void:
	if look.get_surface_count() > 0 and look.surface_get_material(0) == null:
		var coat: ShaderMaterial = Props._dyed(Props.material(Color.BLACK))
		look.surface_set_material(0, Props.lined() if inked else coat)
		if look.get_surface_count() > 1:
			look.surface_set_material(1, Props.material(Color("ffdf8a"), true))
	view.extra_cull_margin = 16.0


## Emprises au sol de tout ce qui est posé : centre, angle, demi-côtés, modèle.
static func plots() -> Array:
	if _plots.is_empty():
		for one: Array in all():
			var box := mesh(one[0]).get_aabb()
			var mid := Vector2(box.get_center().x, box.get_center().z) * float(one[3])
			_plots.append([one[1] + mid.rotated(-one[2]), one[2], Vector2(box.size.x, box.size.z) * 0.5 * float(one[3]), one[0]])
	return _plots


## Distance de p à cette emprise, négative dedans.
static func gap(p: Vector2, plot: Array) -> float:
	var off: Vector2 = ((p - plot[0]) as Vector2).rotated(plot[1]).abs() - plot[2]
	return off.max(Vector2.ZERO).length() + minf(maxf(off.x, off.y), 0.0)


func plant(w: Node3D) -> void:
	name = "Bourgs"
	world = w
	w.add_child(self)
	for one: Array in all():
		_stand(one[0], one[1], one[2], one[3])


func _stand(model: String, at: Vector2, yaw: float, size: float) -> void:
	stand(self, model, Vector3(at.x, _floor(model, at, yaw, size), at.y), yaw, size)


## Pose un modèle avec ses collisions, sa lanterne et son écriteau.
static func stand(parent: Node3D, model: String, at: Vector3, yaw: float, size: float) -> void:
	var made := Node3D.new()
	made.name = model
	parent.add_child(made, true)
	made.position = at
	made.rotation.y = yaw
	var view := MeshInstance3D.new()
	view.mesh = mesh(model)
	view.scale = Vector3.ONE * size
	dress(view, view.mesh)
	var wide := view.mesh.get_aabb().size.length() * size
	view.visibility_range_end = 95.0 if wide < 6.0 else 210.0
	made.add_child(view)
	if ROUND.has(model):
		Props.pillar(made, Vector3.ZERO, ROUND[model].x * size, ROUND[model].y * size)
		for one: Vector3 in TURRETS.get(model, []):
			Props.pillar(made, one * size, 1.75 * size, 6.0 * size)
	elif model != "rails":
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO) * view.mesh.get_faces())
		Props._fit(Props.obstacle(made), shape)
	if LANTERNS.has(model):
		Props.lamp(made, LANTERNS[model], Color("ffc873"), 7.0, 1.2)
	if SIGNS.has(model):
		var sign: Array = SIGNS[model]
		var text := Props.label(made, sign[2], sign[0] * size, sign[1], Color(sign[3]))
		text.rotation.y = PI
		text.double_sided = false
		text.outline_size = 0
		text.visibility_range_end = 70.0


## Le point le plus bas sous l'emprise : un coin peut s'enfoncer un peu, jamais flotter. Un ponton suit la berge.
func _floor(model: String, at: Vector2, yaw: float, size: float) -> float:
	var centre: float = world.ground_height(at.x, at.y)
	if model.begins_with("ponton"):
		return maxf(centre, world.water_level(at.x, at.y) + 0.1) - 0.25
	var box := mesh(model).get_aabb()
	var low := centre
	for x: float in [box.position.x, box.end.x]:
		for z: float in [box.position.z, box.end.z]:
			var p := at + (Vector2(x, z) * size * 0.7).rotated(-yaw)
			low = minf(low, world.ground_height(p.x, p.y))
	return maxf(low, centre - 0.35) - 0.02
