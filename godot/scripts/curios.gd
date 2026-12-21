extends Node3D
## Trouvailles cachées : dix clins d'œil (Animal Crossing et autres œuvres) à
## dénicher dans le village. Chacune s'inscrit dans le carnet (page Trouvailles).

const LIST := [
	{"id": "montgolfiere", "name": "Petite montgolfière", "pos": Vector3(-48, 0, -52),
		"note": "Une montgolfière miniature, nacelle en osier et ballon à rayures. Elle semble prête à repartir explorer d'autres terres.",
		"hint": "Au nord-ouest de la boutique, passé l'étang, quelque chose est descendu du ciel."},
	{"id": "gyroide", "name": "Figurine qui chantonne", "pos": Vector3(18, 0, 58),
		"note": "Une petite statuette d'argile qui se dandine et fait « bwoing ». On jurerait qu'elle sort d'un village voisin.",
		"hint": "Au sud du village, quelque chose se dandine en silence."},
	{"id": "crampons", "name": "Botte à crampons et piolet", "pos": Vector3(66, 0, -60), "peak": true,
		"note": "Une botte à crampons et un piolet plantés tout en haut. Quelqu'un est monté ici à la force des bras, prise après prise.",
		"hint": "Tout en haut de la colline, à l'est du centre."},
	{"id": "guitare", "name": "Guitare du chien musicien", "pos": Vector3(-26, 0, 20),
		"note": "Une guitare acoustique posée contre une pierre. Un mot : « Concert samedi, 20 h, devant la gare. »",
		"hint": "Au sud de la boutique, une musique attend son public."},
	{"id": "ballon", "name": "Ballon-cadeau", "pos": Vector3(46, 0, 46),
		"note": "Un cadeau accroché à un ballon, coincé dans les herbes. Pas besoin de lance-pierre cette fois.",
		"hint": "Au sud-est, un ballon s'est pris dans les herbes."},
	{"id": "epee", "name": "Épée dans le rocher", "pos": Vector3(-140, 0, 20),
		"note": "Elle ne bouge pas d'un pouce. Ce n'est visiblement pas encore ton heure, héros.",
		"hint": "Loin à l'ouest, un rocher garde quelque chose de pointu."},
	{"id": "wilson", "name": "Ballon de volley", "pos": Vector3(80, 0, 30),
		"note": "Quelqu'un a dessiné un visage dessus avec sa main. « WILSON ! »",
		"hint": "À l'est, au bord de l'eau, quelqu'un attend son ami."},
	{"id": "cube", "name": "Cube de compagnie", "pos": Vector3(-96, 0, -40),
		"note": "Un cube gris orné d'un cœur rose. Il ne parle pas. Il ne parlera jamais. Mais il t'aime bien.",
		"hint": "À l'ouest, côté nord, un compagnon fidèle patiente."},
	{"id": "anneau", "name": "Anneau doré", "pos": Vector3(4, 0, -52),
		"note": "Un anneau tout simple, étrangement lourd. Quelqu'un murmure « mon précieux » derrière un rocher.",
		"hint": "Au nord du centre, quelque chose brille près d'un rocher."},
	{"id": "tuyau", "name": "Tuyau vert", "pos": Vector3(-60, 0, 90),
		"note": "Un gros tuyau vert qui sort du sol. On entend un « tou-dou-dou » quand on s'en approche.",
		"hint": "Au sud-ouest, un tuyau qui ne mène nulle part."},
	{"id": "soucis", "name": "Figurine de Manny", "pos": Vector3(7.15, 0, 4.75), "casino": true,
		"note": "Un squelette en costume, une faux à la main et des soucis orange à ses pieds. Il vend des billets pour le train Numéro Neuf.",
		"hint": "Là où l'on parie, derrière une plante près de la sortie, une silhouette en costume attend son train."},
	{"id": "chat", "name": "Fusil à chat", "pos": Vector3(-26.6, 1.95, -11.72), "wall": true,
		"note": "Un chat roux enfilé au bout d'un fusil à pompe : le silencieux le moins silencieux du monde. Il miaule à chaque tir.",
		"hint": "Au mur du fond de la boutique, derrière le comptoir, quelque chose ronronne."},
	{"id": "bacon", "name": "Tranche de bacon", "pos": Vector3(96, 0, -46),
		"note": "Colle-la à ton oreille : « Ici l'entraîneur Oleander ! Le camp psychique attend ta recrue ! »",
		"hint": "Au nord-est du Grand lac, posée sur une pierre."},
]

var world: Node3D
var _bobbers: Array = []
var _clock := 0.0


func plant(w: Node3D) -> void:
	world = w
	name = "Curios"
	w.add_child(self)
	# Les trouvailles retirées du jeu ne comptent plus dans le carnet.
	var ids := LIST.map(func(e): return e.id)
	for id in Game.curios.keys():
		if id not in ids:
			Game.curios.erase(id)
	for entry in LIST:
		# Ceux de la salle du casino sont posés par la salle elle-même (casino/lounge.gd).
		if entry.get("casino", false):
			continue
		var at: Vector3 = _summit(entry.pos) if entry.get("peak", false) else w._nearest_land(entry.pos)
		if entry.get("wall", false):
			# Accroché tel quel au mur du fond de la boutique.
			at = entry.pos
		var spot := Interactable.new()
		spot.radius = 3.0 if entry.get("wall", false) else 2.2
		spot.prompt = "[E]   Examiner"
		add_child(spot)
		spot.global_position = at
		var look := Node3D.new()
		spot.add_child(look)
		call("_build_" + entry.id, look)
		if entry.get("wall", false):
			# Fusil de profil sur le mur, canon vers la gauche, chat au bout.
			look.rotation.y = PI / 2.0
			look.position = Vector3(0.25, -0.12, 0)
			_wall_hooks(look)
		spot.interacted.connect(func(_by): _found(entry, look))


## Point le plus haut du terrain autour de p (pour poser une trouvaille au sommet).
func _summit(p: Vector3) -> Vector3:
	var best := p
	var top := -INF
	for dx in range(-16, 17):
		for dz in range(-16, 17):
			var h: Variant = world.ground_height(p.x + dx, p.z + dz)
			if h != null and h > top:
				top = h
				best = Vector3(p.x + dx, h, p.z + dz)
	return best


## Entrée de la liste par identifiant.
static func entry_of(id: String) -> Dictionary:
	for entry in LIST:
		if entry.id == id:
			return entry
	return {}


func _found(entry: Dictionary, look: Node3D) -> void:
	var first: bool = not Game.curios.has(entry.id)
	Game.curios[entry.id] = true
	Game.save()
	Music.sfx("catch" if first else "coins")
	if first and entry.id == "chat":
		# Il s'équipe tout seul ; on peut le ranger depuis le carnet.
		Game.cat_gun = true
		Game.changed.emit()
		Game.save()
		world.hud.toast("Clin d'œil : %s  (%d/%d). Le chat s'installe au bout de ton fusil !" % [entry.name, Game.curios.size(), LIST.size()])
	elif first:
		world.hud.toast("Clin d'œil : %s  (%d/%d)" % [entry.name, Game.curios.size(), LIST.size()])
	else:
		world.hud.toast(entry.name)
	var tw := look.create_tween()
	tw.tween_property(look, "scale", Vector3.ONE * 1.2, 0.1)
	tw.tween_property(look, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK)


func _process(delta: float) -> void:
	_clock += delta
	for b in _bobbers:
		var n: Node3D = b[0]
		match b[1]:
			"sway": n.rotation.z = 0.25 * sin(_clock * 4.0)
			"float": n.position.y = (b[2] if b.size() > 2 else 0.0) + 0.15 * sin(_clock * 1.6)
			"spin": n.rotation.y = _clock * 1.2


# --- Modèles ---------------------------------------------------------------------

func _build_montgolfiere(n: Node3D) -> void:
	var balloon := Node3D.new()
	n.add_child(balloon)
	balloon.position.y = 0.6
	# Ballon à côtes de couleurs alternées.
	var colors := [Color("e85d4f"), Color("f6d36b"), Color("5fb8d9"), Color("f4f1ea")]
	for i in 8:
		var gore := Props.part(balloon, "ball", Vector3(0, 0.9, 0), Vector3(0.95, 1.1, 0.32), colors[i % 4])
		gore.rotation.y = i * PI / 8.0
	Props.part(balloon, "drum", Vector3(0, 0.3, 0), Vector3(0.36, 0.2, 0.36), Color("e85d4f"))
	for x in [-0.15, 0.15]:
		for z in [-0.15, 0.15]:
			Props.part(balloon, "box", Vector3(x, 0.05, z), Vector3(0.015, 0.45, 0.015), Color("5a3a24"))
	Props.part(balloon, "drum", Vector3(0, -0.25, 0), Vector3(0.42, 0.28, 0.42), Color("b27a43"))
	Props.part(balloon, "drum", Vector3(0, -0.11, 0), Vector3(0.45, 0.04, 0.45), Color("8a5a30"))
	_bobbers.append([balloon, "float", balloon.position.y])


func _build_gyroide(n: Node3D) -> void:
	var body := Node3D.new()
	n.add_child(body)
	Props.part(body, "ball", Vector3(0, 0.35, 0), Vector3(0.5, 0.7, 0.5), Color("b9774a"))
	Props.part(body, "ball", Vector3(0, 0.8, 0), Vector3(0.42, 0.36, 0.42), Color("c98a5a"))
	for x in [-0.09, 0.09]:
		Props.part(body, "ball", Vector3(x, 0.82, 0.19), Vector3(0.07, 0.07, 0.03), Color("2a1d17"))
	Props.part(body, "ball", Vector3(0, 0.68, 0.2), Vector3(0.1, 0.05, 0.03), Color("2a1d17"))
	for x in [-0.3, 0.3]:
		Props.part(body, "ball", Vector3(x, 0.45, 0), Vector3(0.14, 0.28, 0.14), Color("b9774a"))
	_bobbers.append([body, "sway"])


func _build_crampons(n: Node3D) -> void:
	# Botte de montagne à crampons.
	var boot := Node3D.new()
	n.add_child(boot)
	boot.rotation.y = 0.5
	Props.part(boot, "box", Vector3(0, 0.25, 0), Vector3(0.22, 0.36, 0.24), Color("7a3e2a"))
	Props.part(boot, "box", Vector3(0, 0.1, 0.12), Vector3(0.22, 0.16, 0.36), Color("7a3e2a"))
	Props.part(boot, "box", Vector3(0, 0.02, 0.06), Vector3(0.24, 0.04, 0.5), Color("2b2b2b"))
	Props.part(boot, "box", Vector3(0, 0.43, 0), Vector3(0.24, 0.05, 0.26), Color("d9a23b"))
	for i in 4:
		Props.part(boot, "box", Vector3(0, -0.03, -0.12 + i * 0.12), Vector3(0.26, 0.06, 0.02), Color("c9ccd1"))
	# Piolet planté à côté.
	var axe := Node3D.new()
	n.add_child(axe)
	axe.position = Vector3(0.45, 0, -0.1)
	axe.rotation.z = -0.25
	Props.part(axe, "box", Vector3(0, 0.45, 0), Vector3(0.05, 0.9, 0.05), Color("e2622f"))
	Props.part(axe, "box", Vector3(0.05, 0.92, 0), Vector3(0.36, 0.06, 0.05), Color("c9ccd1"))
	Props.part(axe, "box", Vector3(-0.13, 0.88, 0), Vector3(0.08, 0.12, 0.04), Color("c9ccd1"))


func _build_guitare(n: Node3D) -> void:
	Props.part(n, "ball", Vector3(0, 0.3, 0), Vector3(1.0, 0.6, 0.9), Color("8d8a86"))
	var g := Node3D.new()
	n.add_child(g)
	g.position = Vector3(0, 0.15, 0.5)
	g.rotation.x = -0.35
	Props.part(g, "ball", Vector3(0, 0.3, 0), Vector3(0.5, 0.55, 0.16), Color("d49a4e"))
	Props.part(g, "ball", Vector3(0, 0.62, 0), Vector3(0.4, 0.42, 0.15), Color("d49a4e"))
	Props.part(g, "ball", Vector3(0, 0.42, 0.08), Vector3(0.14, 0.14, 0.02), Color("3a2418"))
	Props.part(g, "box", Vector3(0, 1.05, 0), Vector3(0.08, 0.7, 0.05), Color("6b3f22"))
	Props.part(g, "box", Vector3(0, 1.45, 0), Vector3(0.14, 0.18, 0.06), Color("6b3f22"))


func _build_ballon(n: Node3D) -> void:
	var f := Node3D.new()
	n.add_child(f)
	Props.part(f, "box", Vector3(0, 0.25, 0), Vector3(0.45, 0.45, 0.45), Color("e8433f"))
	Props.part(f, "box", Vector3(0, 0.25, 0), Vector3(0.47, 0.47, 0.1), Color("ffd24a"))
	Props.part(f, "box", Vector3(0, 0.25, 0), Vector3(0.1, 0.47, 0.47), Color("ffd24a"))
	Props.part(f, "box", Vector3(0, 1.0, 0), Vector3(0.015, 1.1, 0.015), Color("f0f0f0"))
	Props.part(f, "ball", Vector3(0, 1.85, 0), Vector3(0.6, 0.72, 0.6), Color("ff6fae"))
	_bobbers.append([f, "float"])


func _build_epee(n: Node3D) -> void:
	Props.part(n, "ball", Vector3(0, 0.35, 0), Vector3(1.4, 0.8, 1.2), Color("8d8a86"))
	Props.part(n, "box", Vector3(0, 1.1, 0), Vector3(0.1, 1.1, 0.03), Color("d9e3ea"))
	Props.part(n, "box", Vector3(0, 1.68, 0), Vector3(0.5, 0.08, 0.1), Color("4a5fb0"))
	Props.part(n, "box", Vector3(0, 1.88, 0), Vector3(0.07, 0.35, 0.07), Color("4a5fb0"))
	Props.part(n, "ball", Vector3(0, 2.07, 0), Vector3.ONE * 0.1, Color("e4b43a"))


## Deux crochets en bois qui tiennent le fusil au mur.
func _wall_hooks(look: Node3D) -> void:
	for z in [-0.35, 0.25]:
		Props.part(look, "box", Vector3(0, 0.05, z), Vector3(0.08, 0.08, 0.06), Color("5b3a22"))


## Le fusil du lapin, couché dans l'herbe, avec le chat au bout du canon.
func _build_chat(n: Node3D) -> void:
	var source: Node3D = (load("res://assets/models/player_rounded.glb") as PackedScene).instantiate()
	var mesh := source.find_child("Shotgun", true, false) as MeshInstance3D
	var gun := MeshInstance3D.new()
	gun.name = "Shotgun"
	if mesh:
		gun.mesh = mesh.mesh
	source.free()
	n.add_child(gun)
	gun.scale = Vector3.ONE * 0.3
	# Canon (-Y du mesh) vers l'avant, posé à plat.
	gun.rotation = Vector3(PI / 2.0, 0, 0)
	gun.position = Vector3(0, 0.12, -0.15)
	Toon.apply(gun)
	CatGun.attach(gun, true)


func _build_wilson(n: Node3D) -> void:
	Props.part(n, "ball", Vector3(0, 0.22, 0), Vector3.ONE * 0.45, Color("f4f1e8"))
	Props.part(n, "box", Vector3(0, 0.3, 0.21), Vector3(0.24, 0.24, 0.02), Color("c2352f")).rotation.z = PI / 4


func _build_cube(n: Node3D) -> void:
	Props.part(n, "box", Vector3(0, 0.4, 0), Vector3(0.8, 0.8, 0.8), Color("aeb2b8"))
	for face in [Vector3(0, 0.4, 0.41), Vector3(0.41, 0.4, 0)]:
		var heart := Node3D.new()
		n.add_child(heart)
		heart.position = face
		heart.rotation.y = 0.0 if face.z > 0 else PI / 2
		Props.part(heart, "ball", Vector3(-0.06, 0.04, 0), Vector3(0.14, 0.14, 0.02), Color("ff6fae"))
		Props.part(heart, "ball", Vector3(0.06, 0.04, 0), Vector3(0.14, 0.14, 0.02), Color("ff6fae"))
		Props.part(heart, "box", Vector3(0, -0.04, 0), Vector3(0.13, 0.13, 0.02), Color("ff6fae")).rotation.z = PI / 4


func _build_anneau(n: Node3D) -> void:
	Props.part(n, "ball", Vector3(0, 0.2, 0), Vector3(0.7, 0.4, 0.6), Color("8d8a86"))
	var ring := Node3D.new()
	n.add_child(ring)
	ring.position.y = 0.55
	for i in 12:
		var a := i * TAU / 12.0
		Props.part(ring, "ball", Vector3(cos(a) * 0.13, sin(a) * 0.13, 0), Vector3.ONE * 0.06, Color("f2c94c"), true)
	_bobbers.append([ring, "spin"])


func _build_soucis(n: Node3D) -> void:
	# Figurine de squelette en costume, faux à la main, soucis à ses pieds.
	var fig := Node3D.new()
	n.add_child(fig)
	fig.rotation.y = 0.3
	Props.part(fig, "drum", Vector3(0, 0.04, 0), Vector3(0.55, 0.08, 0.55), Color("4a3a5e"))
	for x in [-0.08, 0.08]:
		Props.part(fig, "box", Vector3(x, 0.28, 0), Vector3(0.09, 0.4, 0.1), Color("2a2730"))
	Props.part(fig, "box", Vector3(0, 0.66, 0), Vector3(0.32, 0.42, 0.2), Color("2a2730"))
	Props.part(fig, "box", Vector3(0, 0.72, 0.1), Vector3(0.08, 0.28, 0.02), Color("f4f1ea"))
	Props.part(fig, "box", Vector3(0, 0.7, 0.115), Vector3(0.04, 0.2, 0.02), Color("b23b3b"))
	for x in [-0.21, 0.21]:
		Props.part(fig, "box", Vector3(x, 0.62, 0), Vector3(0.08, 0.36, 0.09), Color("2a2730"))
	# Crâne.
	Props.part(fig, "ball", Vector3(0, 1.02, 0), Vector3(0.3, 0.32, 0.3), Color("f2eee2"))
	Props.part(fig, "box", Vector3(0, 0.91, 0.04), Vector3(0.18, 0.08, 0.2), Color("f2eee2"))
	for x in [-0.065, 0.065]:
		Props.part(fig, "ball", Vector3(x, 1.04, 0.13), Vector3(0.09, 0.1, 0.04), Color("1d1b26"))
	Props.part(fig, "box", Vector3(0, 0.9, 0.145), Vector3(0.12, 0.02, 0.01), Color("1d1b26"))
	# Faux.
	Props.part(fig, "box", Vector3(0.3, 0.7, 0), Vector3(0.03, 1.3, 0.03), Color("6b4a2f"))
	Props.part(fig, "box", Vector3(0.18, 1.33, 0), Vector3(0.3, 0.06, 0.02), Color("c9ccd1")).rotation.z = 0.25
	for i in 3:
		var a := i * 2.1
		var stem := Vector3(-0.2 + cos(a) * 0.06, 0.16, 0.18 + sin(a) * 0.06)
		Props.part(n, "box", stem, Vector3(0.02, 0.22, 0.02), Color("3f8a3a"))
		Props.part(n, "ball", stem + Vector3(0, 0.13, 0), Vector3(0.12, 0.08, 0.12), Color("ff8a1c"))


func _build_bacon(n: Node3D) -> void:
	var slice := Node3D.new()
	n.add_child(slice)
	slice.position.y = 0.62
	slice.rotation.z = 0.2
	for i in 5:
		var x := -0.3 + i * 0.15
		var y := 0.05 * sin(i * 1.6)
		Props.part(slice, "box", Vector3(x, y, 0), Vector3(0.16, 0.03, 0.22), Color("b8453b"))
		Props.part(slice, "box", Vector3(x, y + 0.001, 0.04), Vector3(0.16, 0.032, 0.05), Color("f2d2b8"))
	Props.part(n, "ball", Vector3(0, 0.15, 0), Vector3(0.7, 0.3, 0.6), Color("8d8a86"))
	# Flotte au-dessus de son rocher sans jamais le traverser.
	_bobbers.append([slice, "float", slice.position.y])


func _build_tuyau(n: Node3D) -> void:
	Props.part(n, "drum", Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 1.0), Color("2fa84f"))
	Props.part(n, "drum", Vector3(0, 1.05, 0), Vector3(1.25, 0.32, 1.25), Color("38c25c"))
	Props.part(n, "drum", Vector3(0, 1.22, 0), Vector3(0.95, 0.02, 0.95), Color("143d20"))
