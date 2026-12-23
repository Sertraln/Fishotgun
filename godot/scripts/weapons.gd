class_name Weapons
extends RefCounted
## Les armes : chiffres, améliorations et modèles 3D.
## Toutes sont modelées dans le repère du fusil du lapin (canon vers -Y, dessus vers -Z), pour
## prendre sa place telle quelle dans son dos, dans les vignettes et sous le chat.

const MAX_LEVEL := 7
## ammo : munitions par tir ; dmg : dégâts ; delay : secondes entre deux tirs ; wide : gerbe, en pixels
## autour du viseur (demi-dégâts au bord) ; crit : multiplicateur sous forte précision ; grab : précision
## rendue par une touche ; slow : secondes de freinage ; save : chance de ne pas user de munition.
## ups : ce qu'apporte chaque niveau, du 2e au 7e (nom, chiffre touché, ajout).
## Nouvelle pêche : hunt, part de la puissance (dégâts × cadence) qui passe dans une touche ; shots, tirs par bond ;
## trick, ce qui la distingue. Là-bas, crit multiplie un tir parfait, wide élargit la visée, grab le tir parfait,
## slow ralentit le bond suivant, et save est la chance qu'un raté soit pardonné.
const LIST := {
	"lance": {"hunt": 0.55, "shots": 1, "trick": "Pêche : fragile face aux gros, mais ses tirs parfaits sont plus faciles.",
		"name": "Pique-Carotte", "kind": "Lance", "skin": 4, "skin_name": "Arc-en-ciel", "tint": Color("f08a3c"),
		"pitch": "Sans munitions, lente et précise. La carotte la plus pointue du village.",
		"price": 0, "step": 150, "ammo": 0, "dmg": 14, "delay": 0.85, "wide": 0.0, "crit": 1.5, "grab": 0.05, "slow": 0.0, "save": 0.0,
		"ups": [["Pointe taillée", "dmg", 3], ["Fanes lestées", "delay", -0.09], ["Carotte bio", "dmg", 4],
			["Lancer du poignet", "delay", -0.10], ["Plein cœur", "crit", 0.4], ["Arc-en-ciel", "dmg", 5]]},
	"pistolet": {"hunt": 0.62, "shots": 2, "trick": "Pêche : deux bulles par bond. Trop tôt ? Il en reste une.",
		"name": "Crache-Bulle", "kind": "Pistolet", "skin": 5, "skin_name": "Radioactif", "tint": Color("f2c84b"),
		"pitch": "Un poisson-globe sur une crosse. Petits crachats, mais quelle cadence !",
		"price": 300, "step": 250, "ammo": 1, "dmg": 6, "delay": 0.24, "wide": 0.0, "crit": 1.5, "grab": 0.0, "slow": 0.0, "save": 0.0,
		"ups": [["Joues gonflées", "delay", -0.02], ["Salive économe", "save", 0.2], ["Petits plombs", "dmg", 1],
			["Lèvres huilées", "delay", -0.02], ["Grosse salive", "save", 0.2], ["Radioactif", "dmg", 3]]},
	"harpon": {"hunt": 1.45, "shots": 1, "trick": "Pêche : chaque touche ralentit le bond suivant.",
		"name": "Grand Sourire", "kind": "Harpon", "skin": 6, "skin_name": "Ectoplasme", "tint": Color("6fa8c9"),
		"pitch": "Un requin au bout d'une corde. Chaque touche freine le poisson.",
		"price": 1800, "step": 450, "ammo": 1, "dmg": 24, "delay": 1.15, "wide": 0.0, "crit": 1.5, "grab": 0.16, "slow": 0.8, "save": 0.0,
		"ups": [["Corde tressée", "grab", 0.06], ["Dents neuves", "dmg", 6], ["Moulinet huilé", "delay", -0.10],
			["Morsure tenace", "slow", 0.5], ["Acier de fond", "dmg", 6], ["Ectoplasme", "dmg", 8]]},
	"fusil": {"hunt": 1.0, "shots": 1, "trick": "Pêche : vise large, frappe fort. Taillé pour les insaisissables.",
		"name": "Fishotgun", "kind": "Fusil à pompe", "skin": 7, "skin_name": "Magma", "tint": Color("e0664a"),
		"pitch": "La légende. Une gerbe large et des dégâts qui font taire tout le lac.",
		"price": 6000, "step": 900, "ammo": 1, "dmg": 22, "delay": 0.62, "wide": 26.0, "crit": 1.5, "grab": 0.0, "slow": 0.0, "save": 0.0,
		"ups": [["Chevrotine", "dmg", 4], ["Canon évasé", "wide", 14.0], ["Pompe huilée", "delay", -0.05],
			["Poudre fine", "dmg", 5], ["Double détente", "delay", -0.05], ["Magma", "dmg", 7]]},
}

static var _meshes := {}


## Chiffres d'une arme à un niveau donné.
static func stats(id: String, level: int) -> Dictionary:
	var s: Dictionary = LIST[id].duplicate()
	for up in s.ups.slice(0, clampi(level - 1, 0, MAX_LEVEL - 1)):
		s[up[1]] += up[2]
	return s


## Dégâts d'une touche à la nouvelle pêche.
static func punch(arm: Dictionary) -> float:
	return arm.dmg / arm.delay * arm.hunt


static func level(id: String) -> int:
	return int(Game.arms.get(id, 0))


## Prix de l'arme ou de son prochain niveau, -1 quand elle est au maximum.
static func cost(id: String) -> int:
	var n := level(id)
	return LIST[id].price if n == 0 else -1 if n >= MAX_LEVEL else LIST[id].step * n


## Ce qu'apporte une amélioration, en clair.
static func describe(up: Array) -> String:
	match up[1]:
		"dmg": return "+%d dégâts" % up[2]
		"delay": return "%d %% plus rapide" % roundi(-up[2] * 100.0)
		"wide": return "gerbe plus large"
		"crit": return "critiques +%d %%" % roundi(up[2] * 100.0)
		"grab": return "+%d %% de précision par touche" % roundi(up[2] * 100.0)
		"slow": return "freine %.1f s de plus" % up[2]
		"save": return "%d %% de tirs gratuits en plus" % roundi(up[2] * 100.0)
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
		if id == "fusil":
			var source: Node3D = (load("res://assets/models/player_rounded.glb") as PackedScene).instantiate()
			_meshes[id] = (source.find_child("Shotgun", true, false) as MeshInstance3D).mesh
			source.free()
		else:
			var clay := Clay.new()
			match id:
				"lance": _lance(clay)
				"pistolet": _pistolet(clay)
				"harpon": _harpon(clay)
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
	var root := Color("f0812e")
	var groove := Color("c75a1d")
	c.tube([[Vector3(0, -1.05, 0), 0.1, 0.1, groove], [Vector3(0, -1.12, 0), 0.36, 0.36, root], [Vector3(0, -1.35, 0), 0.45, 0.45, root],
		[Vector3(0, -1.62, 0), 0.43, 0.43, groove], [Vector3(0, -1.68, 0), 0.41, 0.41, root], [Vector3(0, -2.05, 0), 0.36, 0.36, groove],
		[Vector3(0, -2.12, 0), 0.34, 0.34, root], [Vector3(0, -2.42, 0), 0.29, 0.29, groove], [Vector3(0, -2.48, 0), 0.28, 0.28, root],
		[Vector3(0, -2.72, 0), 0.25, 0.25, Color("ffc27a")], [Vector3(0, -3.75, 0), 0.0, 0.0, Color("ffc27a")]], 9)
	# Fanes rabattues vers l'arrière, et une touffe au bout du manche.
	for i in 6:
		var way := Vector3(cos(i * TAU / 6.0), 0, sin(i * TAU / 6.0))
		_leaf(c, Vector3(0, -1.0, 0) + way * 0.14, way, 1.0, Color("4fae4a") if i % 2 else Color("7bd05a"))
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
		c.ball(Vector3(side * 0.43, -0.28, -0.36), Vector3(0.12, 0.13, 0.13), Color.WHITE, Color.WHITE, 8)
		c.ball(Vector3(side * 0.50, -0.31, -0.37), Vector3(0.07, 0.085, 0.085), INK, INK, 7)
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
