class_name Weapons
extends RefCounted
## Les armes : chiffres, améliorations et modèles 3D.
## Toutes sont modelées dans le repère du fusil du lapin (canon vers -Y, dessus vers -Z), pour
## prendre sa place telle quelle dans son dos, dans les vignettes et sous le chat.

const MAX_LEVEL := 7
## Le niveau d'une arme qui débloque la suivante à la boutique.
const NEXT_AT := 5
## dmg : vie ôtée par une touche ; shots : tirs par bond ; burst : perles d'une rafale, chacune compte pour sa part ;
## crit : multiplicateur d'un tir parfait ; wide : visée élargie, en pixels ; grab : tir parfait plus facile ;
## slow : ralentit le bond suivant ; save : chance qu'un raté soit pardonné ; trick : ce qui la distingue.
## ups : ce qu'apporte chaque niveau, du 2e au 7e (nom, chiffre touché, ajout) ; costs : leur prix.
## De la plus faible à la plus forte, et réglé par simulation avec BaitHunt.RANKS : finir une arme (niveaux 6 et 7)
## coûte à peu près le prix de la suivante, et la rend plus forte que la suivante toute neuve. À chacun de choisir.
const LIST := {
	"lance": {"shots": 1, "burst": 1, "trick": "Fragile face aux gros, mais ses tirs parfaits sont plus faciles.",
		"name": "Pique-Carotte", "skin": 4, "skin_name": "Carotte blanche", "tint": Color("f08a3c"),
		"price": 0, "costs": [180, 240, 310, 400, 550, 700], "dmg": 8, "wide": 0.0, "crit": 1.5, "grab": 0.05, "slow": 0.0, "save": 0.0,
		"ups": [["Pointe taillée", "dmg", 2], ["Fanes lestées", "dmg", 2], ["Carotte bio", "dmg", 2],
			["Plein cœur", "crit", 0.3], ["Lancer du poignet", "dmg", 2], ["Carotte blanche", "dmg", 4]]},
	"arc": {"shots": 1, "burst": 1, "trick": "Un tir parfait frappe deux fois plus fort, parfois davantage.",
		"name": "Arc-en-Arête", "skin": 8, "skin_name": "Aurore", "tint": Color("7fc7b2"),
		"price": 1300, "costs": [300, 380, 480, 600, 850, 1050], "dmg": 16, "wide": 0.0, "crit": 2.0, "grab": 0.25, "slow": 0.0, "save": 0.0,
		"ups": [["Arêtes polies", "dmg", 2], ["Œil de carpe", "crit", 0.25], ["Corde en boyau", "dmg", 3],
			["Flèche barbelée", "dmg", 3], ["Souffle retenu", "crit", 0.25], ["Aurore", "dmg", 5]]},
	"pistolet": {"shots": 2, "burst": 1, "trick": "Deux bulles par bond. Trop tôt ? Il en reste une.",
		"name": "Crache-Bulle", "skin": 5, "skin_name": "Radioactif", "tint": Color("f2c84b"),
		"price": 2000, "costs": [450, 570, 720, 900, 1250, 1600], "dmg": 14, "wide": 0.0, "crit": 1.5, "grab": 0.0, "slow": 0.0, "save": 0.0,
		"ups": [["Joues gonflées", "dmg", 2], ["Salive économe", "save", 0.1], ["Savon noir", "dmg", 3],
			["Lèvres huilées", "dmg", 3], ["Grosse salive", "save", 0.1], ["Radioactif", "dmg", 5]]},
	"harpon": {"shots": 1, "burst": 1, "trick": "Chaque touche ralentit le bond suivant.",
		"name": "Grand Sourire", "skin": 6, "skin_name": "Ectoplasme", "tint": Color("6fa8c9"),
		"price": 3000, "costs": [650, 820, 1050, 1300, 1800, 2300], "dmg": 36, "wide": 0.0, "crit": 1.5, "grab": 0.1, "slow": 0.8, "save": 0.0,
		"ups": [["Dents neuves", "dmg", 6], ["Morsure tenace", "slow", 0.5], ["Moulinet huilé", "dmg", 7],
			["Acier de fond", "dmg", 8], ["Corde cirée", "grab", 0.15], ["Ectoplasme", "dmg", 11]]},
	"huitre": {"shots": 1, "burst": 12, "trick": "Garde le tir enfoncé et suis-le : l'anneau fermé, ça fait mal.",
		"name": "Mitraill'Huître", "skin": 9, "skin_name": "Perle noire", "tint": Color("b48fd6"),
		"price": 4300, "costs": [900, 1150, 1450, 1800, 2500, 3200], "dmg": 36, "wide": 0.0, "crit": 1.5, "grab": 0.0, "slow": 0.0, "save": 0.0,
		"ups": [["Perles calibrées", "dmg", 6], ["Coquille épaisse", "save", 0.1], ["Citron pressé", "dmg", 7],
			["Canons graissés", "dmg", 8], ["Bouche grande ouverte", "wide", 14.0], ["Perle noire", "dmg", 13]]},
	"fusil": {"shots": 1, "burst": 1, "trick": "Vise large, frappe très fort. Taillé pour les impossibles.",
		"name": "Fishotgun", "skin": 2, "skin_name": "Carpe d'or", "tint": Color("e0664a"),
		"price": 6000, "costs": [1300, 1650, 2050, 2600, 3500, 4500], "dmg": 84, "wide": 26.0, "crit": 1.5, "grab": 0.0, "slow": 0.0, "save": 0.0,
		"ups": [["Chevrotine", "dmg", 14], ["Canon évasé", "wide", 14.0], ["Pompe huilée", "dmg", 17],
			["Poudre fine", "dmg", 20], ["Double détente", "crit", 0.3], ["Carpe d'or", "dmg", 30]]},
}


## Chiffres d'une arme à un niveau donné.
static func stats(id: String, level: int) -> Dictionary:
	var s: Dictionary = LIST[id].duplicate()
	for up in s.ups.slice(0, clampi(level - 1, 0, MAX_LEVEL - 1)):
		s[up[1]] += up[2]
	return s


static func level(id: String) -> int:
	return int(Game.arms.get(id, 0))


## Prix de l'arme ou de son prochain niveau, -1 quand elle est au maximum.
static func cost(id: String) -> int:
	var n := level(id)
	return LIST[id].price if n == 0 else -1 if n >= MAX_LEVEL else LIST[id].costs[n - 1]


## L'arme d'avant, qu'il faut mener au niveau NEXT_AT pour pouvoir acheter celle-ci ; rien si elle est déjà en vente.
static func waits_for(id: String) -> String:
	var ids := LIST.keys()
	var at := ids.find(id)
	# Une sauvegarde d'avant peut avoir une arme plus loin dans la liste : elle ne ferme rien derrière elle.
	if at == 0 or ids.slice(at).any(func(one): return level(one) > 0) or level(ids[at - 1]) >= NEXT_AT:
		return ""
	return ids[at - 1]


## Ce qu'apporte une amélioration, en clair.
static func describe(up: Array) -> String:
	match up[1]:
		"dmg": return "+%d de dégâts" % up[2]
		"wide": return "vise plus large"
		"crit": return "tirs parfaits +%d %%" % roundi(up[2] * 100.0)
		"grab": return "tir parfait plus facile"
		"slow": return "ralentit encore plus"
		"save": return "+%d %% de ratés pardonnés" % roundi(up[2] * 100.0)
	return ""


# --- Modèles -----------------------------------------------------------------

## Met une arme dans les mains d'un modèle : le nœud « Shotgun » prend le corps de l'arme, et porte le reste (corde,
## flèche, effets) sous « Monture ». Au niveau 7, c'est une autre arme : assets/armes/*_max.tscn.
static func dress(gun: MeshInstance3D, id: String, skin := 0) -> void:
	var old := gun.get_node_or_null("Monture")
	if old:
		gun.remove_child(old)
		old.queue_free()
	var made: Node3D = (load("res://assets/armes/%s.tscn" % (id + "_max" if skin == LIST[id].skin else id)) as PackedScene).instantiate()
	made.name = "Monture"
	var body: MeshInstance3D = made.get_node("Modele/Corps")
	gun.mesh = body.mesh
	for s in gun.mesh.get_surface_count():
		gun.set_surface_override_material(s, body.get_surface_override_material(s))
	body.free()
	gun.add_child(made)
	var parts: Array[Node] = made.find_children("*", "MeshInstance3D", true, false)
	if skin == SHADOW:
		for node: Node in made.find_children("*", "", true, false):
			if node.is_in_group("effet"):
				parts.erase(node)
				node.free()
		for part: MeshInstance3D in parts + [gun]:
			for s in part.mesh.get_surface_count():
				var m := part.get_active_material(s).duplicate() as ShaderMaterial
				m.set_shader_parameter("skin", SHADOW)
				part.set_surface_override_material(s, m)
	for part: MeshInstance3D in parts + [gun]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.extra_cull_margin = 4.0
		part.layers = gun.layers


## Un geste de l'arme, si elle le connaît : « bande » avant de tirer, « tir » quand le coup part.
static func play(gun: Node3D, act: String) -> void:
	var life := gun.get_node_or_null("Monture/Vie") as AnimationPlayer
	if life and life.has_animation(act):
		life.stop()
		life.play(act)
	if act == "tir" and gun.has_node(CatGun.NODE):
		Music.play_at(CatGun.meow(), gun)


## Le bout du canon, dans le monde : le tir en part.
static func mouth(gun: Node3D) -> Vector3:
	return (gun.get_node("Monture/Bouche") as Node3D).global_position


## Après un tir, depuis « since » secondes : (de combien l'arme recule, sa taille). La lance est partie ; une autre arrive.
static func kick(id: String, since: float) -> Vector2:
	return Vector2(0.10 * maxf(0.0, 1.0 - since / 0.18), clampf((since - 0.32) / 0.12, 0.01, 1.0) if id == "lance" else 1.0)


## Tenue par le lapin : le canon (-Y) suit « way », le dessus (-Z) en haut. L'arc penche, sinon on ne le voit que par la tranche.
static func point(gun: Node3D, id: String, at: Vector3, way: Vector3, size: float, since: float) -> void:
	var side := way.cross(Vector3.UP).normalized().rotated(way, 0.65 if id == "arc" else 0.0)
	var jolt := kick(id, since)
	gun.global_transform = Transform3D(Basis(side, -way, -side.cross(way)).orthonormalized().scaled(Vector3.ONE * size * jolt.y), at - way * jolt.x)


## La couleur d'une arme trempée dans la lave (Game.flame), et ses flammèches.
const HOT := Color("ff7a2a")


static func ignite(gun: MeshInstance3D, on := true) -> void:
	var lit := gun.get_node_or_null("Flammes")
	if lit and not on:
		gun.remove_child(lit)
		lit.queue_free()
	if lit or not on:
		return
	var box := gun.get_aabb()
	var fire := CPUParticles3D.new()
	fire.name = "Flammes"
	fire.amount = 26
	fire.lifetime = 0.5
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fire.emission_box_extents = box.size * Vector3(0.3, 0.42, 0.3)
	fire.position = box.get_center()
	fire.direction = Vector3.UP
	fire.spread = 18.0
	fire.gravity = Vector3(0, 3.0, 0)
	fire.initial_velocity_min = 0.3
	fire.initial_velocity_max = 1.1
	fire.scale_amount_min = 0.6
	var fade := Curve.new()
	fade.add_point(Vector2(0, 1))
	fade.add_point(Vector2(1, 0))
	fire.scale_amount_curve = fade
	var flake := BoxMesh.new()
	flake.size = Vector3.ONE * 0.12
	fire.mesh = flake
	var tint := Gradient.new()
	tint.colors = [Color("ffe27a"), Color("d8321c")]
	fire.color_ramp = tint
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	fire.material_override = paint
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gun.add_child(fire)


## La « peau » d'une arme qu'on n'a pas : toute noire, on n'en devine que la silhouette.
const SHADOW := 10

## Apparence de l'arme au niveau atteint : la dernière amélioration change sa peau.
static func skin(id: String, at: int) -> int:
	return SHADOW if at == 0 else LIST[id].skin if at >= MAX_LEVEL else 0


## Une arme exposée dans le décor : son ombre, jusqu'au jour où on l'achète.
static func expose(gun: MeshInstance3D, id: String) -> void:
	var seen := [-1]
	var refresh := func():
		var look := SHADOW if level(id) == 0 else 0
		if seen[0] != look:
			seen[0] = look
			dress(gun, id, look)
	refresh.call()
	Game.changed.connect(refresh)
	gun.tree_exiting.connect(Game.changed.disconnect.bind(refresh))


## Vignette de l'arme, de profil, devant son propre fond. « spin » la fait tourner doucement.
static func icon(id: String, at: int, side: Vector2i, spin := false) -> Control:
	var back := ColorRect.new()
	back.size = side
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/rack.gdshader")
	paint.set_shader_parameter("rank", LIST.keys().find(id))
	paint.set_shader_parameter("side", Vector2(side))
	paint.set_shader_parameter("locked", at == 0)
	back.material = paint
	var view := Ink.model_view(func(root: Node3D):
		var turn := Node3D.new()
		root.add_child(turn)
		var gun := MeshInstance3D.new()
		turn.add_child(gun)
		dress(gun, id, skin(id, at))
		# Canon vers la droite, dessus en haut.
		gun.basis = Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0))
		gun.position = -(gun.transform * gun.get_aabb()).get_center()
		if spin:
			# En tournant, la pointe se rapproche et grossit : sans marge, elle mord sur le cadre.
			root.set_meta("marge", 1.14)
			turn.rotation.y = -0.55
			turn.tree_entered.connect(func():
				var tw := turn.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				tw.tween_property(turn, "rotation:y", 0.55, 2.2)
				tw.tween_property(turn, "rotation:y", -0.55, 2.2))
	, side, Vector3(0.12, 0.22, 1.0))
	back.add_child(view)
	return back


## Pâte à modeler : tubes à anneaux de couleur, boules et nageoires, réunis en un seul maillage.
## Les normales restent lisses, sinon le contour se déchire aux arêtes.
class Clay:
	var st := SurfaceTool.new()

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func bake() -> ArrayMesh:
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		st.set_material(paint)
		st.index()
		return st.commit()

	func _point(p: Vector3, n: Vector3, tint: Color) -> void:
		st.set_color(tint)
		st.set_normal(n)
		st.add_vertex(p)

	func _quad(p: Array, n: Array, tint: Color) -> void:
		for i in [0, 1, 2, 0, 2, 3]:
			_point(p[i], n[i], tint)

	## rings : [centre, rayon x, rayon z, couleur de la bande qui suit]. « under » teinte le dessous (+Z).
	func tube(rings: Array, sides: int, under := Color(0, 0, 0, 0), limit := 0.4) -> void:
		var rim: Array = []
		for i in rings.size():
			var way: Vector3 = (rings[mini(i + 1, rings.size() - 1)][0] - rings[maxi(i - 1, 0)][0]).normalized()
			if way == Vector3.ZERO:
				way = Vector3.DOWN
			var u := Vector3.RIGHT if absf(way.x) < 0.9 else Vector3.BACK
			u = (u - way * u.dot(way)).normalized()
			var v := way.cross(u)
			var before: Array = rings[maxi(i - 1, 0)]
			var after: Array = rings[mini(i + 1, rings.size() - 1)]
			# Pente du profil : elle couche la normale vers l'avant ou l'arrière.
			var slope: float = (before[1] - after[1]) / maxf(before[0].distance_to(after[0]), 0.05)
			var circle: Array = []
			for k in sides:
				var a := TAU * k / sides
				var dir := u * cos(a) + v * sin(a)
				circle.append([rings[i][0] + u * cos(a) * rings[i][1] + v * sin(a) * rings[i][2], (dir + way * slope).normalized()])
			rim.append(circle)
		for i in rings.size() - 1:
			for k in sides:
				var a: Array = rim[i][k]
				var b: Array = rim[i][(k + 1) % sides]
				var c: Array = rim[i + 1][(k + 1) % sides]
				var d: Array = rim[i + 1][k]
				var down: float = (a[1] + b[1]).normalized().z
				_quad([a[0], b[0], c[0], d[0]], [a[1], b[1], c[1], d[1]], under if under.a > 0.0 and down > limit else rings[i][3])
		for end: int in [0, rings.size() - 1]:
			var way: Vector3 = (rings[0][0] - rings[1][0] if end == 0 else rings[end][0] - rings[end - 1][0]).normalized()
			if rings[end][1] < 0.001:
				continue
			for k in sides:
				_point(rings[end][0], way, rings[end][3])
				_point(rim[end][k][0], (rim[end][k][1] + way).normalized(), rings[end][3])
				_point(rim[end][(k + 1) % sides][0], (rim[end][(k + 1) % sides][1] + way).normalized(), rings[end][3])

	func ball(at: Vector3, r: Vector3, top: Color, under: Color, sides: int) -> void:
		var rows := maxi(sides / 2, 3)
		for i in rows:
			for k in sides:
				var p: Array = []
				var n: Array = []
				for e: Vector2i in [Vector2i(i, k), Vector2i(i, k + 1), Vector2i(i + 1, k + 1), Vector2i(i + 1, k)]:
					var a := PI * e.x / rows
					var b := TAU * e.y / sides
					var way := Vector3(sin(a) * cos(b), -cos(a), sin(a) * sin(b))
					p.append(at + way * r)
					n.append((way / r).normalized())
				_quad(p, n, under if (n[0] + n[2]).z > 0.7 else top)

	## Plaque mince : contour convexe, épaisseur.
	func fin(edge: Array, thick: float, tint: Color) -> void:
		var mid := Vector3.ZERO
		for p: Vector3 in edge:
			mid += p / edge.size()
		var flat: Vector3 = (edge[1] - edge[0]).cross(edge[2] - edge[0]).normalized()
		for i in edge.size():
			var a: Vector3 = edge[i]
			var b: Vector3 = edge[(i + 1) % edge.size()]
			var na := (a - mid).normalized()
			var nb := (b - mid).normalized()
			for s: float in [-0.5, 0.5]:
				_point(mid + flat * s * thick, flat * signf(s), tint)
				_point(a + flat * s * thick, (na + flat * s).normalized(), tint)
				_point(b + flat * s * thick, (nb + flat * s).normalized(), tint)
			_quad([a - flat * thick * 0.5, b - flat * thick * 0.5, b + flat * thick * 0.5, a + flat * thick * 0.5], [na, nb, nb, na], tint)
