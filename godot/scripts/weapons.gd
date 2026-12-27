class_name Weapons
extends RefCounted
## Les armes : chiffres, améliorations et modèles 3D.
## Toutes sont modelées dans le repère du fusil du lapin (canon vers -Y, dessus vers -Z), pour
## prendre sa place telle quelle dans son dos, dans les vignettes et sous le chat.

const MAX_LEVEL := 7
## Le niveau d'une arme qui débloque la suivante à la boutique.
const NEXT_AT := 5
## dmg : vie ôtée par une touche ; shots : tirs par bond ; burst : perles d'une salve, chacune compte pour sa part ;
## crit : multiplicateur d'un tir parfait ; wide : visée élargie, en pixels ; grab : tir parfait plus facile ;
## slow : ralentit le bond suivant ; save : chance qu'un raté soit pardonné ; trick : ce qui la distingue.
## ups : ce qu'apporte chaque niveau, du 2e au 7e (nom, chiffre touché, ajout) ; costs : leur prix.
## De la plus faible à la plus forte, et réglé par simulation avec BaitHunt.RANKS : finir une arme (niveaux 6 et 7)
## coûte à peu près le prix de la suivante, et la rend plus forte que la suivante toute neuve. À chacun de choisir.
const LIST := {
	"lance": {"shots": 1, "burst": 1, "trick": "Fragile face aux gros, mais ses tirs parfaits sont plus faciles.",
		"name": "Pique-Carotte", "skin": 4, "skin_name": "Arc-en-ciel", "tint": Color("f08a3c"),
		"price": 0, "costs": [180, 240, 310, 400, 550, 700], "dmg": 8, "wide": 0.0, "crit": 1.5, "grab": 0.05, "slow": 0.0, "save": 0.0,
		"ups": [["Pointe taillée", "dmg", 2], ["Fanes lestées", "dmg", 2], ["Carotte bio", "dmg", 2],
			["Plein cœur", "crit", 0.3], ["Lancer du poignet", "dmg", 2], ["Arc-en-ciel", "dmg", 4]]},
	"pistolet": {"shots": 2, "burst": 1, "trick": "Deux bulles par bond. Trop tôt ? Il en reste une.",
		"name": "Crache-Bulle", "skin": 5, "skin_name": "Radioactif", "tint": Color("f2c84b"),
		"price": 1300, "costs": [300, 380, 480, 600, 850, 1050], "dmg": 11, "wide": 0.0, "crit": 1.5, "grab": 0.0, "slow": 0.0, "save": 0.0,
		"ups": [["Joues gonflées", "dmg", 2], ["Salive économe", "save", 0.1], ["Petits plombs", "dmg", 2],
			["Lèvres huilées", "dmg", 3], ["Grosse salive", "save", 0.1], ["Radioactif", "dmg", 5]]},
	"arc": {"shots": 1, "burst": 1, "trick": "Un tir parfait frappe deux fois plus fort, parfois davantage.",
		"name": "Arc-en-Arête", "skin": 8, "skin_name": "Aurore", "tint": Color("7fc7b2"),
		"price": 2000, "costs": [450, 570, 720, 900, 1250, 1600], "dmg": 20, "wide": 0.0, "crit": 2.0, "grab": 0.25, "slow": 0.0, "save": 0.0,
		"ups": [["Arêtes polies", "dmg", 3], ["Œil de carpe", "crit", 0.25], ["Corde en boyau", "dmg", 4],
			["Flèche barbelée", "dmg", 4], ["Souffle retenu", "crit", 0.25], ["Aurore", "dmg", 7]]},
	"harpon": {"shots": 1, "burst": 1, "trick": "Chaque touche ralentit le bond suivant.",
		"name": "Grand Sourire", "skin": 6, "skin_name": "Ectoplasme", "tint": Color("6fa8c9"),
		"price": 3000, "costs": [650, 820, 1050, 1300, 1800, 2300], "dmg": 36, "wide": 0.0, "crit": 1.5, "grab": 0.1, "slow": 0.8, "save": 0.0,
		"ups": [["Dents neuves", "dmg", 6], ["Morsure tenace", "slow", 0.5], ["Moulinet huilé", "dmg", 7],
			["Acier de fond", "dmg", 8], ["Corde tressée", "grab", 0.15], ["Ectoplasme", "dmg", 11]]},
	"huitre": {"shots": 1, "burst": 3, "trick": "Trois perles par tir. Les trois au but, c'est un tir parfait.",
		"name": "Mitraill'Huître", "skin": 9, "skin_name": "Nacre", "tint": Color("b48fd6"),
		"price": 4300, "costs": [900, 1150, 1450, 1800, 2500, 3200], "dmg": 44, "wide": 0.0, "crit": 1.5, "grab": 0.0, "slow": 0.0, "save": 0.0,
		"ups": [["Perles calibrées", "dmg", 8], ["Coquille épaisse", "save", 0.1], ["Citron pressé", "dmg", 9],
			["Triple canon", "dmg", 10], ["Bouche grande ouverte", "wide", 14.0], ["Nacre", "dmg", 16]]},
	"fusil": {"shots": 1, "burst": 1, "trick": "Vise large, frappe très fort. Taillé pour les impossibles.",
		"name": "Fishotgun", "skin": 2, "skin_name": "Carpe d'or", "tint": Color("e0664a"),
		"price": 6000, "costs": [1300, 1650, 2050, 2600, 3500, 4500], "dmg": 84, "wide": 26.0, "crit": 1.5, "grab": 0.0, "slow": 0.0, "save": 0.0,
		"ups": [["Chevrotine", "dmg", 14], ["Canon évasé", "wide", 14.0], ["Pompe huilée", "dmg", 17],
			["Poudre fine", "dmg", 20], ["Double détente", "crit", 0.3], ["Carpe d'or", "dmg", 30]]},
}

static var _meshes := {}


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
		"save": return "%d %% de ratés pardonnés en plus" % roundi(up[2] * 100.0)
	return ""


# --- Modèles -----------------------------------------------------------------

## Met une arme dans les mains d'un modèle : le nœud « Shotgun » change de maillage.
static func dress(gun: MeshInstance3D, id: String, skin := 0) -> void:
	gun.mesh = mesh(id)
	for s in gun.mesh.get_surface_count():
		var m := (Toon.to_toon(gun.mesh.surface_get_material(s)) as ShaderMaterial).duplicate() as ShaderMaterial
		m.set_shader_parameter("skin", skin)
		m.next_pass = Toon.line(3.0)
		gun.set_surface_override_material(s, m)
	gun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gun.extra_cull_margin = 4.0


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
	fire.amount = 44
	fire.lifetime = 0.5
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fire.emission_box_extents = box.size * Vector3(0.3, 0.42, 0.3)
	fire.position = box.get_center()
	fire.direction = Vector3.UP
	fire.spread = 18.0
	fire.gravity = Vector3(0, 3.0, 0)
	fire.initial_velocity_min = 0.3
	fire.initial_velocity_max = 1.5
	fire.scale_amount_min = 0.6
	var fade := Curve.new()
	fade.add_point(Vector2(0, 1))
	fade.add_point(Vector2(1, 0))
	fire.scale_amount_curve = fade
	var flake := BoxMesh.new()
	flake.size = Vector3.ONE * 0.2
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


## Apparence de l'arme au niveau atteint : la dernière amélioration change sa peau.
static func skin(id: String, at: int) -> int:
	return LIST[id].skin if at >= MAX_LEVEL else 0


## Vignette de l'arme, de profil, devant un fond à sa couleur. « spin » la fait tourner doucement.
static func icon(id: String, at: int, side: Vector2i, spin := false) -> Control:
	var back := ColorRect.new()
	back.size = side
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/backdrop.gdshader")
	paint.set_shader_parameter("tint", LIST[id].tint)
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
			turn.rotation.y = -0.55
			turn.tree_entered.connect(func():
				var tw := turn.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				tw.tween_property(turn, "rotation:y", 0.55, 2.2)
				tw.tween_property(turn, "rotation:y", -0.55, 2.2))
	, side, Vector3(0.12, 0.22, 1.0))
	back.add_child(view)
	return back


static func mesh(id: String) -> Mesh:
	if not _meshes.has(id):
		var clay := Clay.new()
		match id:
			"lance": _lance(clay)
			"pistolet": _pistolet(clay)
			"arc": _arc(clay)
			"harpon": _harpon(clay)
			"huitre": _huitre(clay)
			"fusil": _fusil(clay)
		_meshes[id] = clay.bake()
	return _meshes[id]


const WOOD := Color("a86f45")
const WOOD_DARK := Color("7d4c30")
const STEEL := Color("8e9aa6")
const STEEL_LIGHT := Color("cdd6dc")
const BONE := Color("f6eed8")
const INK := Color("1d1a22")


## Une carotte taillée en pointe, ligaturée sur une branche flottée.
static func _lance(c: Clay) -> void:
	var branch: Array = []
	for i in 9:
		var y := 2.9 - i * 0.5
		branch.append([Vector3(0.05 * sin(i * 1.7), y, 0.05 * cos(i * 2.3)), 0.115 + 0.02 * (i % 2), 0.115, WOOD if i % 3 else WOOD_DARK])
	c.tube(branch, 7)
	# Un nœud du bois et un rameau coupé.
	c.tube([[Vector3(0.05, 1.5, 0), 0.07, 0.07, WOOD_DARK], [Vector3(0.24, 1.72, 0), 0.055, 0.055, WOOD], [Vector3(0.25, 1.74, 0), 0.0, 0.0, BONE]], 6)
	# Corde.
	for i in 4:
		var y := -0.62 - i * 0.13
		c.tube([[Vector3(0, y, 0), 0.13, 0.13, BONE], [Vector3(0, y - 0.055, 0), 0.19, 0.19, BONE.darkened(0.12 * (i % 2))], [Vector3(0, y - 0.12, 0), 0.13, 0.13, BONE]], 8)
	# La carotte : anneaux creusés, puis pointe taillée au couteau.
	var root := Color("ff8a2e")
	var groove := Color("d9641c")
	var flesh := Color("ffd08a")
	c.tube([[Vector3(0, -1.02, 0), 0.12, 0.12, groove], [Vector3(0, -1.1, 0), 0.42, 0.42, root], [Vector3(0, -1.34, 0), 0.54, 0.54, root],
		[Vector3(0, -1.78, 0), 0.52, 0.52, root], [Vector3(0, -2.02, 0), 0.47, 0.47, groove], [Vector3(0, -2.08, 0), 0.45, 0.45, root], [Vector3(0, -2.36, 0), 0.38, 0.38, groove],
		[Vector3(0, -2.42, 0), 0.36, 0.36, root], [Vector3(0, -2.68, 0), 0.31, 0.31, flesh], [Vector3(0, -3.95, 0), 0.0, 0.0, flesh]], 10)
	# Copeaux restés accrochés au bord de la taille.
	for i in 3:
		var way := Vector3(cos(i * 2.2 + 0.5), 0, sin(i * 2.2 + 0.5))
		c.fin([Vector3(0, -2.56, 0) + way * 0.3, Vector3(0, -2.72, 0) + way * 0.27, Vector3(0, -2.6, 0) + way * 0.5], 0.05, flesh)
	# Fanes rabattues vers l'arrière, et une touffe au bout du manche.
	for i in 6:
		var way := Vector3(cos(i * TAU / 6.0), 0, sin(i * TAU / 6.0))
		_leaf(c, Vector3(0, -1.0, 0) + way * 0.16, way, 1.25, Color("4fae4a") if i % 2 else Color("7bd05a"))
	for i in 3:
		var way := Vector3(cos(i * TAU / 3.0 + 0.4), 0, sin(i * TAU / 3.0 + 0.4))
		_leaf(c, Vector3(0, 2.8, 0), way * 0.6, 0.7, Color("7bd05a"))


static func _leaf(c: Clay, at: Vector3, way: Vector3, long: float, tint: Color) -> void:
	c.tube([[at, 0.03, 0.03, tint.darkened(0.2)], [at + way * 0.25 * long + Vector3(0, 0.3, 0) * long, 0.13, 0.05, tint],
		[at + way * 0.42 * long + Vector3(0, 0.62, 0) * long, 0.11, 0.05, tint], [at + way * 0.44 * long + Vector3(0, 0.95, 0) * long, 0.0, 0.0, tint]], 6)


## Un poisson-globe gonflé, la bouche en cœur autour du canon, vissé sur une crosse.
static func _pistolet(c: Clay) -> void:
	var back := Color("e8b23a")
	var belly := Color("fbf0cf")
	c.ball(Vector3(0, 0.1, -0.12), Vector3(0.80, 0.92, 0.76), back, belly, 12)
	# Taches sur le dos.
	for p in [Vector3(0.3, 0.3, -0.72), Vector3(-0.32, -0.1, -0.72), Vector3(0.02, 0.62, -0.64), Vector3(0.52, -0.05, -0.58), Vector3(-0.5, 0.42, -0.54)]:
		c.ball(p, Vector3(0.16, 0.18, 0.07), Color("a8642a"), Color("a8642a"), 6)
	# Piquants.
	for i in 5:
		for j in 7:
			var a := -1.0 + i * 0.5
			var b := j * TAU / 7.0 + i * 0.45
			var way := Vector3(cos(a) * cos(b), sin(a), cos(a) * sin(b))
			if way.y < -0.55 or way.z > 0.75:
				continue
			var foot := Vector3(0, 0.1, -0.12) + way * Vector3(0.76, 0.88, 0.72)
			c.tube([[foot, 0.075, 0.075, belly.darkened(0.08)], [foot + way * 0.24, 0.0, 0.0, belly]], 5)
	for side: float in [-1.0, 1.0]:
		c.ball(Vector3(side * 0.56, -0.42, -0.36), Vector3(0.24, 0.22, 0.24), Color.WHITE, Color.WHITE, 9)
		c.ball(Vector3(side * 0.66, -0.52, -0.40), Vector3(0.13, 0.14, 0.14), INK, INK, 8)
		c.ball(Vector3(side * 0.74, -0.58, -0.47), Vector3(0.05, 0.05, 0.05), Color.WHITE, Color.WHITE, 6)
		c.fin([Vector3(side * 0.7, 0.1, 0.02), Vector3(side * 1.28, 0.45, -0.18), Vector3(side * 1.22, 0.68, 0.06), Vector3(side * 0.66, 0.5, 0.1)], 0.07, Color("d2752e"))
	c.fin([Vector3(0, 0.9, -0.1), Vector3(0, 1.62, -0.62), Vector3(0, 1.42, -0.1), Vector3(0, 1.62, 0.36)], 0.09, Color("d2752e"))
	# Lèvres, canon évasé.
	c.tube([[Vector3(0, -0.72, -0.12), 0.3, 0.3, Color("e2607a")], [Vector3(0, -0.86, -0.12), 0.40, 0.40, Color("f08a9c")],
		[Vector3(0, -1.0, -0.12), 0.34, 0.34, Color("e2607a")], [Vector3(0, -1.02, -0.12), 0.2, 0.2, Color("e2607a")]], 10)
	c.tube([[Vector3(0, -0.9, -0.12), 0.18, 0.18, STEEL], [Vector3(0, -1.5, -0.12), 0.18, 0.18, STEEL_LIGHT], [Vector3(0, -1.54, -0.12), 0.27, 0.27, STEEL],
		[Vector3(0, -1.74, -0.12), 0.30, 0.30, STEEL], [Vector3(0, -1.75, -0.12), 0.2, 0.2, INK], [Vector3(0, -1.6, -0.12), 0.0, 0.0, INK]], 10)
	# Crosse, pontet et détente.
	c.tube([[Vector3(0, 0.25, 0.42), 0.26, 0.32, WOOD_DARK], [Vector3(0, 0.42, 0.85), 0.23, 0.27, WOOD], [Vector3(0, 0.6, 1.3), 0.24, 0.27, WOOD],
		[Vector3(0, 0.68, 1.5), 0.27, 0.31, WOOD_DARK], [Vector3(0, 0.70, 1.56), 0.0, 0.0, WOOD_DARK]], 8)
	c.tube([[Vector3(0, -0.28, 0.5), 0.05, 0.05, STEEL], [Vector3(0, -0.34, 0.8), 0.05, 0.05, STEEL], [Vector3(0, -0.1, 0.98), 0.05, 0.05, STEEL], [Vector3(0, 0.34, 0.95), 0.05, 0.05, STEEL]], 6)
	c.tube([[Vector3(0, 0.02, 0.5), 0.05, 0.05, INK], [Vector3(0, -0.06, 0.82), 0.04, 0.04, INK]], 5)


## Une tête de requin sur une crosse de bois, le harpon entre les dents, le moulinet au flanc.
static func _harpon(c: Clay) -> void:
	var hide := Color("5d8fb3")
	var belly := Color("e9eef0")
	var gum := Color("c24a5c")
	# Nuque, crâne et museau, puis la mâchoire du bas, ouverte.
	c.tube([[Vector3(0, 1.35, 0.0), 0.2, 0.22, hide], [Vector3(0, 1.1, -0.02), 0.4, 0.42, hide], [Vector3(0, 0.45, -0.1), 0.52, 0.52, hide],
		[Vector3(0, -0.2, -0.2), 0.50, 0.42, hide], [Vector3(0, -0.85, -0.3), 0.38, 0.28, hide], [Vector3(0, -1.3, -0.34), 0.22, 0.17, hide], [Vector3(0, -1.45, -0.34), 0.0, 0.0, hide]], 10, belly, 0.5)
	c.tube([[Vector3(0, 0.5, 0.18), 0.36, 0.26, belly], [Vector3(0, -0.2, 0.36), 0.38, 0.16, belly], [Vector3(0, -0.75, 0.5), 0.27, 0.12, belly],
		[Vector3(0, -1.0, 0.54), 0.0, 0.0, belly]], 9)
	c.tube([[Vector3(0, 0.3, 0.1), 0.32, 0.2, gum], [Vector3(0, -0.6, 0.12), 0.26, 0.2, gum], [Vector3(0, -0.8, 0.1), 0.0, 0.0, gum]], 8)
	for side: float in [-1.0, 1.0]:
		for i in 5:
			var y := -0.02 - i * 0.24
			var out := 0.37 - i * 0.055
			c.tube([[Vector3(side * out, y, -0.08), 0.085, 0.05, BONE], [Vector3(side * out * 0.95, y, 0.12), 0.0, 0.0, BONE]], 4)
			if i < 4:
				c.tube([[Vector3(side * out * 0.92, y - 0.02, 0.34 + i * 0.05), 0.075, 0.05, BONE], [Vector3(side * out * 0.88, y - 0.02, 0.16 + i * 0.05), 0.0, 0.0, BONE]], 4)
		_eye(c, Vector3(side * 0.42, -0.26, -0.36), side, 0.18)
		# Le sourcil froncé, et une cicatrice.
		c.tube([[Vector3(side * 0.5, -0.02, -0.62), 0.05, 0.05, hide.darkened(0.45)], [Vector3(side * 0.56, -0.24, -0.54), 0.06, 0.06, hide.darkened(0.45)], [Vector3(side * 0.5, -0.46, -0.44), 0.04, 0.04, hide.darkened(0.45)]], 5)
		# Ouïes.
		for i in 3:
			c.tube([[Vector3(side * 0.5, 0.42 + i * 0.17, -0.3), 0.03, 0.03, hide.darkened(0.45)], [Vector3(side * 0.54, 0.42 + i * 0.17, 0.02), 0.03, 0.03, hide.darkened(0.45)]], 4)
	c.fin([Vector3(0, 0.05, -0.5), Vector3(0, 0.6, -1.18), Vector3(0, 0.72, -1.12), Vector3(0, 0.66, -0.52)], 0.1, hide.darkened(0.1))
	# Le harpon : hampe d'acier, pointe à deux ardillons.
	c.tube([[Vector3(0, 0.4, 0.12), 0.07, 0.07, STEEL], [Vector3(0, -2.5, 0.12), 0.07, 0.07, STEEL_LIGHT], [Vector3(0, -2.52, 0.12), 0.17, 0.17, STEEL], [Vector3(0, -2.62, 0.12), 0.17, 0.17, STEEL_LIGHT], [Vector3(0, -3.3, 0.12), 0.0, 0.0, STEEL_LIGHT]], 7)
	for side: float in [-1.0, 1.0]:
		c.fin([Vector3(side * 0.04, -2.95, 0.12), Vector3(side * 0.1, -2.62, 0.12), Vector3(side * 0.42, -2.3, 0.12)], 0.09, STEEL_LIGHT)
	# Moulinet et corde.
	c.tube([[Vector3(0.5, 0.75, 0.42), 0.36, 0.36, STEEL], [Vector3(0.56, 0.75, 0.42), 0.36, 0.36, Color("e6bf62")], [Vector3(0.57, 0.75, 0.42), 0.27, 0.27, Color("e6bf62")],
		[Vector3(0.82, 0.75, 0.42), 0.27, 0.27, STEEL], [Vector3(0.83, 0.75, 0.42), 0.36, 0.36, STEEL], [Vector3(0.89, 0.75, 0.42), 0.36, 0.36, STEEL], [Vector3(0.9, 0.75, 0.42), 0.0, 0.0, STEEL_LIGHT]], 10)
	c.tube([[Vector3(0.7, 0.5, 0.3), 0.035, 0.035, Color("e6bf62")], [Vector3(0.62, -0.3, 0.42), 0.035, 0.035, Color("e6bf62")], [Vector3(0.3, -1.2, 0.36), 0.035, 0.035, Color("e6bf62")], [Vector3(0.02, -1.9, 0.14), 0.035, 0.035, Color("e6bf62")]], 5)
	# Crosse et poignée.
	c.tube([[Vector3(0, 1.1, 0.08), 0.2, 0.24, WOOD_DARK], [Vector3(0, 1.7, 0.2), 0.17, 0.22, WOOD], [Vector3(0, 2.3, 0.34), 0.2, 0.36, WOOD], [Vector3(0, 2.5, 0.38), 0.21, 0.4, WOOD_DARK], [Vector3(0, 2.52, 0.38), 0.0, 0.0, WOOD_DARK]], 8)
	c.tube([[Vector3(0, 0.95, 0.3), 0.17, 0.2, WOOD_DARK], [Vector3(0, 1.2, 0.95), 0.17, 0.19, WOOD], [Vector3(0, 1.24, 1.05), 0.0, 0.0, WOOD_DARK]], 8)


## Un œil rond qui regarde devant, avec son reflet. « side » : de quel côté de la tête.
static func _eye(c: Clay, at: Vector3, side: float, r: float) -> void:
	c.ball(at, Vector3(r * 0.8, r, r), Color.WHITE, Color.WHITE, 9)
	c.ball(at + Vector3(side * r * 0.52, -r * 0.28, 0.0), Vector3(r * 0.45, r * 0.62, r * 0.62), INK, INK, 8)
	c.ball(at + Vector3(side * r * 0.9, -r * 0.5, -r * 0.25), Vector3.ONE * r * 0.2, Color.WHITE, Color.WHITE, 6)


## Un squelette de poisson plié en arc, la tête en haut et la queue en bas ; sa corde a les sept couleurs.
static func _arc(c: Clay) -> void:
	var bone := Color("fbf3dc")
	var shade := Color("d9c9a4")
	# Un bras d'arc, du centre au bout : il recule en s'écartant.
	var limb := func(u: float) -> Vector3: return Vector3(0, -0.75 + 1.35 * u * u, u * 2.15)
	for side: float in [-1.0, 1.0]:
		var spine: Array = []
		for i in 11:
			var u := side * i / 10.0
			spine.append([limb.call(u), 0.15 - 0.006 * i + 0.035 * (i % 2), 0.15 - 0.006 * i + 0.035 * (i % 2), bone if i % 2 else shade])
		c.tube(spine, 7)
		# Les arêtes, plus courtes vers les bouts, couchées vers l'arrière.
		for i in 5:
			var u := side * (0.27 + i * 0.125)
			var foot: Vector3 = limb.call(u)
			var out := (limb.call(u + side * 0.02) - foot as Vector3).normalized().cross(Vector3.RIGHT) * -side
			for flank: float in [-1.0, 1.0]:
				var tip := foot - out * -(0.72 - 0.09 * i) + Vector3(flank * (0.42 - 0.05 * i), 0, side * 0.2)
				c.tube([[foot, 0.055, 0.055, bone], [foot.lerp(tip, 0.55) + Vector3(flank * 0.08, 0, 0), 0.05, 0.05, bone], [tip, 0.0, 0.0, bone]], 5)
	# La tête, au bout du haut : crâne, orbite vide, mâchoire ouverte.
	var head: Vector3 = limb.call(-1.0)
	var up := (head - limb.call(-0.9) as Vector3).normalized()
	c.tube([[head - up * 0.08, 0.2, 0.2, bone], [head + up * 0.16, 0.34, 0.36, bone], [head + up * 0.5, 0.31, 0.32, bone], [head + up * 0.82, 0.16, 0.18, bone], [head + up * 0.95, 0.0, 0.0, bone]], 9)
	for side: float in [-1.0, 1.0]:
		c.ball(head + up * 0.36 + Vector3(side * 0.26, -0.03, 0), Vector3(0.1, 0.13, 0.13), INK, INK, 8)
		c.ball(head + up * 0.36 + Vector3(side * 0.34, -0.06, -0.03), Vector3(0.035, 0.045, 0.045), Color.WHITE, Color.WHITE, 6)
		for i in 3:
			c.tube([[head + up * (0.6 + i * 0.1) + Vector3(side * (0.25 - i * 0.05), -0.1, 0), 0.03, 0.03, INK], [head + up * (0.62 + i * 0.1) + Vector3(side * (0.24 - i * 0.05), 0.08, 0), 0.03, 0.03, INK]], 4)
	# La queue, au bout du bas.
	var tail: Vector3 = limb.call(1.0)
	var down := (tail - limb.call(0.9) as Vector3).normalized()
	var wide := down.cross(Vector3.RIGHT)
	for flank: float in [-1.0, 1.0]:
		c.fin([tail - down * 0.05, tail + down * 0.7 + wide * flank * 0.5, tail + down * 0.42 + wide * flank * 0.05], 0.12, bone)
	# La poignée de cuir, et la corde tendue jusqu'à l'encoche, une couleur par brin.
	c.tube([[limb.call(-0.2), 0.2, 0.2, WOOD_DARK], [limb.call(-0.17), 0.24, 0.24, WOOD], [limb.call(0.0), 0.22, 0.22, WOOD], [limb.call(0.17), 0.24, 0.24, WOOD_DARK], [limb.call(0.2), 0.2, 0.2, WOOD_DARK]], 8)
	var nock := Vector3(0, 1.35, 0)
	var hues := [Color("ff5a5a"), Color("ff9a3d"), Color("ffd84d"), Color("6fd66a"), Color("4fc3e8"), Color("5b7be8"), Color("b06fe0")]
	for end: Vector3 in [head, tail]:
		var string: Array = []
		for i in 8:
			string.append([end.lerp(nock, i / 7.0), 0.045, 0.045, hues[mini(i, 6)]])
		c.tube(string, 5)
	# La flèche : hampe, empennage en nageoires, pointe en hameçon double.
	c.tube([[nock, 0.06, 0.06, WOOD], [Vector3(0, -2.3, 0), 0.06, 0.06, WOOD]], 6)
	c.tube([[Vector3(0, -2.2, 0), 0.11, 0.11, STEEL], [Vector3(0, -2.36, 0), 0.13, 0.13, STEEL_LIGHT], [Vector3(0, -2.95, 0), 0.0, 0.0, STEEL_LIGHT]], 6)
	for k in 3:
		var way := Vector3(cos(k * TAU / 3.0 + PI / 2.0), 0, sin(k * TAU / 3.0 + PI / 2.0))
		c.fin([Vector3(0, 0.35, 0) + way * 0.05, Vector3(0, 0.7, 0) + way * 0.36, Vector3(0, 1.2, 0) + way * 0.36, Vector3(0, 1.05, 0) + way * 0.05], 0.05, Color("e8506e") if k else Color("4fc3e8"))
	for side: float in [-1.0, 1.0]:
		c.fin([Vector3(0, -2.55, side * 0.08), Vector3(0, -2.3, side * 0.1), Vector3(0, -2.02, side * 0.34)], 0.07, STEEL_LIGHT)


## Une valve d'huître : un éventail bombé, à côtes et à bord ondulé. « up » : 1 pour celle du dessus, -1 pour celle du dessous.
static func _valve(c: Clay, up: float, gape: float, skin: Color, band: Color) -> void:
	const ROWS := 6
	const RIBS := 14
	var hinge := Vector3(0, 0.95, 0.0)
	var point := func(i: int, j: int, inside: bool) -> Vector3:
		var a := lerpf(-1.75, 1.75, i / float(RIBS))
		var v := j / float(ROWS)
		var wave := 0.05 * v * (1.0 if i % 2 else -1.0)
		var r := v * (1.78 + 0.1 * cos(a * 2.0) + wave)
		var high := sin(minf(v * 1.12, 1.0) * PI * 0.86) * (0.5 if inside else 0.68) + (0.0 if inside else 0.05 + wave * 0.7)
		var p := Vector3(sin(a) * r * 0.62, -cos(a) * r - 0.0, -up * high)
		# La charnière est à l'arrière ; la valve pivote autour d'elle pour ouvrir la bouche.
		return hinge + p.rotated(Vector3.RIGHT, up * gape)
	for j in ROWS:
		for i in RIBS:
			for inside: bool in [false, true]:
				var p := [point.call(i, j, inside), point.call(i + 1, j, inside), point.call(i + 1, j + 1, inside), point.call(i, j + 1, inside)]
				var n: Vector3 = (p[2] - p[0] as Vector3).cross(p[1] - p[3]).normalized()
				if n.z * -up * (-1.0 if inside else 1.0) < 0.0:
					n = -n
				c._quad(p, [n, n, n, n], Color("ffe3ee") if inside else band if j in [2, 4] else skin.lightened(0.1) if i % 2 else skin)
	# Le bourrelet nacré du bord.
	var rim: Array = []
	for i in RIBS + 1:
		rim.append([(point.call(i, ROWS, true) + point.call(i, ROWS, false)) / 2.0, 0.07, 0.07, Color("fff2f7")])
	c.tube(rim, 5)


## Une huître grande ouverte sur trois canons, un chargeur en oursin dessous et des perles plein la bouche.
static func _huitre(c: Clay) -> void:
	var skin := Color("7a6a94")
	var band := Color("b7a3cf")
	_valve(c, 1.0, 0.36, skin, band)
	_valve(c, -1.0, 0.16, skin.darkened(0.1), band.darkened(0.08))
	# La langue, et les yeux qui dépassent de la bouche.
	c.ball(Vector3(0, -0.15, 0.12), Vector3(0.66, 0.85, 0.2), Color("f08fb0"), Color("d9709a"), 12)
	for side: float in [-1.0, 1.0]:
		c.tube([[Vector3(side * 0.3, -0.35, -0.15), 0.09, 0.09, Color("f08fb0")], [Vector3(side * 0.4, -0.72, -0.68), 0.08, 0.08, Color("f08fb0")]], 6)
		_eye(c, Vector3(side * 0.42, -0.82, -0.82), side, 0.23)
	# Trois canons en triangle, tenus par une bague de laiton.
	var brass := Color("e6bf62")
	for i in 3:
		var a := i * TAU / 3.0 + PI / 2.0
		var off := Vector3(cos(a) * 0.2, 0, sin(a) * 0.2 + 0.02)
		c.tube([[off + Vector3(0, -0.4, 0), 0.13, 0.13, STEEL], [off + Vector3(0, -2.5, 0), 0.13, 0.13, STEEL_LIGHT], [off + Vector3(0, -2.52, 0), 0.18, 0.18, STEEL],
			[off + Vector3(0, -2.72, 0), 0.18, 0.18, STEEL], [off + Vector3(0, -2.73, 0), 0.11, 0.11, INK], [off + Vector3(0, -2.6, 0), 0.0, 0.0, INK]], 8)
	for y: float in [-1.45, -2.15]:
		c.tube([[Vector3(0, y, 0.02), 0.36, 0.36, brass], [Vector3(0, y - 0.05, 0.02), 0.41, 0.41, brass], [Vector3(0, y - 0.17, 0.02), 0.41, 0.41, brass], [Vector3(0, y - 0.22, 0.02), 0.36, 0.36, brass]], 10)
	# Les perles qui attendent leur tour sur la lèvre du bas.
	for i in 5:
		c.ball(Vector3(-0.56 + i * 0.28, -0.62 + 0.1 * absf(i - 2.0), 0.24), Vector3.ONE * (0.13 if i % 2 else 0.16), Color("fffaf2"), Color("e8d7ee"), 8)
	# L'oursin.
	var urchin := Vector3(0, -0.35, 1.02)
	c.ball(urchin, Vector3(0.4, 0.42, 0.4), Color("5a3a78"), Color("452a60"), 10)
	for i in 3:
		for j in 8:
			var a := -0.75 + i * 0.75
			var b := j * TAU / 8.0 + i * 0.4
			var way := Vector3(cos(a) * cos(b), cos(a) * sin(b), sin(a) + 0.15).normalized()
			c.tube([[urchin + way * 0.36, 0.055, 0.055, Color("8a5fb8")], [urchin + way * 0.66, 0.0, 0.0, Color("c9a3ea")]], 5)
	# Crosse, poignée et détente.
	c.tube([[Vector3(0, 0.8, 0.02), 0.26, 0.28, WOOD_DARK], [Vector3(0, 1.3, 0.08), 0.19, 0.22, WOOD], [Vector3(0, 2.05, 0.22), 0.21, 0.36, WOOD], [Vector3(0, 2.3, 0.26), 0.22, 0.42, WOOD_DARK], [Vector3(0, 2.33, 0.26), 0.0, 0.0, WOOD_DARK]], 8)
	c.tube([[Vector3(0, 0.62, 0.35), 0.18, 0.21, WOOD_DARK], [Vector3(0, 0.95, 1.12), 0.18, 0.2, WOOD], [Vector3(0, 1.0, 1.24), 0.0, 0.0, WOOD_DARK]], 8)
	c.tube([[Vector3(0, 0.12, 0.5), 0.045, 0.045, STEEL], [Vector3(0, 0.08, 0.86), 0.045, 0.045, STEEL], [Vector3(0, 0.42, 1.0), 0.045, 0.045, STEEL], [Vector3(0, 0.78, 0.88), 0.045, 0.045, STEEL]], 6)


## Une carpe koï qui recrache un canon : gros yeux ronds, barbillons, grandes écailles. En or au niveau 7.
static func _fusil(c: Clay) -> void:
	var red := Color("ea5a2c")
	var dark := Color("b83a1e")
	var white := Color("fff1dc")
	var belly := Color("ffe0b0")
	var fins := Color("ffa24a")
	var lip := Color("ffb79a")
	var brass := Color("e6b84a")
	# Le corps, de la queue à la bouche : dodu, blanc taché de rouge.
	var body: Array = [[Vector3(0, 1.62, 0.14), 0.15, 0.24, red], [Vector3(0, 1.3, 0.08), 0.24, 0.36, red], [Vector3(0, 0.95, 0.0), 0.38, 0.54, white], [Vector3(0, 0.6, -0.06), 0.49, 0.7, white],
		[Vector3(0, 0.25, -0.1), 0.56, 0.79, red], [Vector3(0, -0.12, -0.1), 0.58, 0.79, red], [Vector3(0, -0.45, -0.06), 0.55, 0.69, white], [Vector3(0, -0.78, 0.0), 0.46, 0.53, white], [Vector3(0, -1.0, 0.03), 0.36, 0.4, lip]]
	c.tube(body, 14, belly, 0.5)
	# Les grosses lèvres rondes, serrées sur le canon.
	c.tube([[Vector3(0, -0.96, 0.03), 0.36, 0.4, lip], [Vector3(0, -1.04, 0.03), 0.45, 0.49, lip], [Vector3(0, -1.15, 0.03), 0.45, 0.49, lip], [Vector3(0, -1.23, 0.03), 0.36, 0.4, Color("7a1f24")], [Vector3(0, -1.0, 0.03), 0.0, 0.0, Color("7a1f24")]], 12)
	for side: float in [-1.0, 1.0]:
		_eye(c, Vector3(side * 0.46, -0.58, -0.28), side, 0.21)
		# Ouïe, puis les écailles en tuiles, chacune cernée de sombre.
		c.tube([[Vector3(side * 0.44, -0.3, -0.56), 0.05, 0.05, dark], [Vector3(side * 0.6, -0.2, -0.16), 0.06, 0.06, dark], [Vector3(side * 0.52, -0.3, 0.26), 0.05, 0.05, dark]], 6)
		for row in 5:
			for k in 5 - int(row > 2):
				var turn := -1.05 + k * 0.42 + 0.21 * (row % 2) + 0.1 * int(row > 2)
				var white_one := row in [2, 3] and (k + row) % 3 > 0
				for coat in 2:
					# L'écaille, plaquée sur le flanc : le bord sombre, puis la tuile claire un peu au-dessus.
					var size := 1.0 - 0.2 * coat
					var edge: Array = []
					for n in 8:
						var a := TAU * n / 8.0
						edge.append(_on_body(body, 1.1 - row * 0.25 + (cos(a) * 0.17 - 0.02 * coat) * size, turn + sin(a) * 0.27 * size, side) * Vector3(1.05 + 0.04 * coat, 1, 1.02 + 0.02 * coat))
					var tint := Color("ff7a45") if not white_one else Color("fffaf0")
					c.fin(edge, 0.05, tint if coat else fins if white_one else dark)
		# Deux barbillons de chaque côté de la bouche.
		c.tube([[Vector3(side * 0.36, -1.08, 0.24), 0.07, 0.07, fins], [Vector3(side * 0.6, -1.2, 0.46), 0.055, 0.055, fins], [Vector3(side * 0.7, -1.1, 0.74), 0.045, 0.045, fins], [Vector3(side * 0.62, -0.92, 0.92), 0.0, 0.0, fins]], 6)
		c.tube([[Vector3(side * 0.4, -1.06, -0.1), 0.05, 0.05, fins], [Vector3(side * 0.6, -1.16, -0.02), 0.04, 0.04, fins], [Vector3(side * 0.68, -1.06, 0.14), 0.0, 0.0, fins]], 5)
		# Nageoire de côté, en éventail.
		c.fin([Vector3(side * 0.5, -0.12, 0.3), Vector3(side * 0.94, 0.14, 0.72), Vector3(side * 1.02, 0.42, 0.66), Vector3(side * 0.9, 0.62, 0.48), Vector3(side * 0.5, 0.14, 0.24)], 0.08, fins)
	# La longue nageoire du dos, haute devant.
	var crest := [[-0.34, 0.06], [-0.12, 0.42], [0.18, 0.58], [0.5, 0.56], [0.8, 0.5], [1.08, 0.42], [1.3, 0.14]]
	for i in crest.size() - 1:
		var low := func(y: float) -> float: return -0.8 + 0.52 * maxf(0.0, y - 0.25)
		var a: float = crest[i][0]
		var b: float = crest[i + 1][0]
		c.fin([Vector3(0, a, low.call(a) + 0.1), Vector3(0, a, low.call(a) - crest[i][1]), Vector3(0, b, low.call(b) - crest[i + 1][1]), Vector3(0, b, low.call(b) + 0.1)], 0.1, fins if i % 2 else red)
	# Le canon et son magasin, une bague de laiton, le guidon en étoile de mer.
	c.tube([[Vector3(0, -0.7, -0.14), 0.2, 0.2, STEEL], [Vector3(0, -3.15, -0.14), 0.2, 0.2, STEEL_LIGHT], [Vector3(0, -3.17, -0.14), 0.27, 0.27, STEEL], [Vector3(0, -3.42, -0.14), 0.3, 0.3, STEEL],
		[Vector3(0, -3.43, -0.14), 0.19, 0.19, INK], [Vector3(0, -3.2, -0.14), 0.0, 0.0, INK]], 10)
	c.tube([[Vector3(0, -0.7, 0.24), 0.14, 0.14, STEEL], [Vector3(0, -2.86, 0.24), 0.14, 0.14, STEEL], [Vector3(0, -2.88, 0.24), 0.17, 0.17, brass], [Vector3(0, -3.0, 0.24), 0.17, 0.17, brass], [Vector3(0, -3.04, 0.24), 0.0, 0.0, brass]], 8)
	c.tube([[Vector3(0, -2.62, 0.04), 0.27, 0.42, brass], [Vector3(0, -2.76, 0.04), 0.27, 0.42, brass]], 10)
	c.ball(Vector3(0, -3.28, -0.48), Vector3(0.07, 0.08, 0.08), Color("ffd45c"), Color("ffd45c"), 6)
	# La pompe, en bois cannelé.
	var pump: Array = [[Vector3(0, -1.42, 0.24), 0.2, 0.2, WOOD_DARK]]
	for i in 7:
		pump.append([Vector3(0, -1.46 - i * 0.12, 0.26), 0.31 if i % 2 else 0.27, 0.3 if i % 2 else 0.26, WOOD if i % 2 else WOOD_DARK])
	pump.append([Vector3(0, -2.26, 0.24), 0.2, 0.2, WOOD_DARK])
	c.tube(pump, 9)
	# La crosse : la grande queue en éventail la prend entre ses deux lobes.
	c.tube([[Vector3(0, 1.36, 0.14), 0.2, 0.26, WOOD_DARK], [Vector3(0, 1.8, 0.26), 0.18, 0.26, WOOD], [Vector3(0, 2.4, 0.42), 0.21, 0.4, WOOD], [Vector3(0, 2.72, 0.5), 0.23, 0.46, WOOD_DARK], [Vector3(0, 2.86, 0.54), 0.22, 0.44, INK], [Vector3(0, 2.88, 0.54), 0.0, 0.0, INK]], 9)
	for flank: float in [-1.0, 1.0]:
		c.fin([Vector3(0, 1.42, 0.12 + flank * 0.1), Vector3(0, 1.72, 0.14 + flank * 0.66), Vector3(0, 2.2, 0.2 + flank * 1.02), Vector3(0, 2.36, 0.24 + flank * 0.84), Vector3(0, 1.98, 0.22 + flank * 0.2)], 0.12, fins)
		c.fin([Vector3(0, 1.4, 0.12 + flank * 0.06), Vector3(0, 1.62, 0.14 + flank * 0.4), Vector3(0, 1.92, 0.18 + flank * 0.5), Vector3(0, 1.8, 0.2 + flank * 0.1)], 0.16, red)
	# Poignée, pontet, détente.
	c.tube([[Vector3(0, 0.72, 0.5), 0.17, 0.2, WOOD_DARK], [Vector3(0, 1.02, 1.12), 0.17, 0.2, WOOD], [Vector3(0, 1.08, 1.26), 0.0, 0.0, WOOD_DARK]], 8)
	c.tube([[Vector3(0, 0.1, 0.56), 0.045, 0.045, STEEL], [Vector3(0, 0.12, 0.92), 0.045, 0.045, STEEL], [Vector3(0, 0.48, 1.04), 0.045, 0.045, STEEL], [Vector3(0, 0.86, 0.9), 0.045, 0.045, STEEL]], 6)
	c.tube([[Vector3(0, 0.42, 0.55), 0.045, 0.045, INK], [Vector3(0, 0.36, 0.86), 0.035, 0.035, INK]], 5)


## Un point sur le flanc d'un corps fait en tube ; « turn » descend du dos (-) vers le ventre (+).
static func _on_body(body: Array, y: float, turn: float, side: float) -> Vector3:
	for i in body.size() - 1:
		if y <= body[i][0].y and y >= body[i + 1][0].y:
			var u: float = inverse_lerp(body[i][0].y, body[i + 1][0].y, y)
			return Vector3(side * cos(turn) * lerpf(body[i][1], body[i + 1][1], u), y, lerpf(body[i][0].z, body[i + 1][0].z, u) + sin(turn) * lerpf(body[i][2], body[i + 1][2], u))
	return Vector3.ZERO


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
