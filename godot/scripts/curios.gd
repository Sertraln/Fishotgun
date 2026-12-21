extends Node3D
## Trouvailles cachées : dix clins d'œil (Animal Crossing et autres œuvres) à
## dénicher dans le village. Chacune s'inscrit dans le carnet (page Trouvailles).

const LIST := [
	{"id": "clochettes", "name": "Sac de clochettes", "pos": Vector3(-46, 0, -30),
		"note": "Un sac lourd, étiqueté « Remboursement du prêt : 98 000 ». Un raton laveur en tablier te cherche peut-être."},
	{"id": "gyroide", "name": "Figurine qui chantonne", "pos": Vector3(18, 0, 58),
		"note": "Une petite statuette d'argile qui se dandine et fait « bwoing ». On jurerait qu'elle sort d'un village voisin."},
	{"id": "fossile", "name": "Fissure en étoile", "pos": Vector3(-74, 0, 12),
		"note": "Une étoile craquelée dans la terre. Sans pelle, impossible de déterrer le fossile. Le hibou du musée en pleurerait."},
	{"id": "guitare", "name": "Guitare du chien musicien", "pos": Vector3(-26, 0, 20),
		"note": "Une guitare acoustique posée contre une pierre. Un mot : « Concert samedi, 20 h, devant la gare. »"},
	{"id": "ballon", "name": "Ballon-cadeau", "pos": Vector3(46, 0, 46),
		"note": "Un cadeau accroché à un ballon, coincé dans les herbes. Pas besoin de lance-pierre cette fois."},
	{"id": "epee", "name": "Épée dans le rocher", "pos": Vector3(-140, 0, 20),
		"note": "Elle ne bouge pas d'un pouce. Ce n'est visiblement pas encore ton heure, héros."},
	{"id": "wilson", "name": "Ballon de volley", "pos": Vector3(80, 0, 30),
		"note": "Quelqu'un a dessiné un visage dessus avec sa main. « WILSON ! »"},
	{"id": "cube", "name": "Cube de compagnie", "pos": Vector3(-96, 0, -40),
		"note": "Un cube gris orné d'un cœur rose. Il ne parle pas. Il ne parlera jamais. Mais il t'aime bien."},
	{"id": "anneau", "name": "Anneau doré", "pos": Vector3(4, 0, -52),
		"note": "Un anneau tout simple, étrangement lourd. Quelqu'un murmure « mon précieux » derrière un rocher."},
	{"id": "tuyau", "name": "Tuyau vert", "pos": Vector3(-60, 0, 90),
		"note": "Un gros tuyau vert qui sort du sol. On entend un « tou-dou-dou » quand on s'en approche."},
	{"id": "soucis", "name": "Soucis et billet numéro 9", "pos": Vector3(-150, 0, -44),
		"note": "Des fleurs orange et un billet pour le train Numéro Neuf. Au Pays des morts, ces fleurs font « germer » les squelettes."},
	{"id": "bacon", "name": "Tranche de bacon", "pos": Vector3(96, 0, -46),
		"note": "Colle-la à ton oreille : « Ici l'entraîneur Oleander ! Le camp psychique attend ta recrue ! »"},
]

var world: Node3D
var _bobbers: Array = []
var _clock := 0.0


func plant(w: Node3D) -> void:
	world = w
	name = "Curios"
	w.add_child(self)
	for entry in LIST:
		var at: Vector3 = w._nearest_land(entry.pos)
		var spot := Interactable.new()
		spot.radius = 2.2
		spot.prompt = "[E]   Examiner"
		add_child(spot)
		spot.global_position = at
		var look := Node3D.new()
		spot.add_child(look)
		call("_build_" + entry.id, look)
		spot.interacted.connect(func(_by): _found(entry, look))


func _found(entry: Dictionary, look: Node3D) -> void:
	var first: bool = not Game.curios.has(entry.id)
	Game.curios[entry.id] = true
	Game.save()
	Music.sfx("catch" if first else "coins")
	if first:
		world.hud.toast("Trouvaille : %s  (%d/%d)" % [entry.name, Game.curios.size(), LIST.size()])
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

func _build_clochettes(n: Node3D) -> void:
	Props.part(n, "ball", Vector3(0, 0.38, 0), Vector3(0.8, 0.75, 0.8), Color("e9d9a6"))
	Props.part(n, "drum", Vector3(0, 0.8, 0), Vector3(0.3, 0.18, 0.3), Color("c9a86a"))
	Props.part(n, "box", Vector3(0, 0.84, 0), Vector3(0.36, 0.05, 0.36), Color("b23b3b"))
	Props.part(n, "drum", Vector3(0, 0.4, 0.38), Vector3(0.26, 0.04, 0.26), Color("e4b43a"), true).rotation.x = PI / 2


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


func _build_fossile(n: Node3D) -> void:
	for i in 4:
		Props.part(n, "box", Vector3(0, 0.03, 0), Vector3(0.9, 0.03, 0.08), Color("4b3324")).rotation.y = i * PI / 4.0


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
	Props.part(n, "drum", Vector3(0, 0.2, 0), Vector3(0.35, 0.4, 0.35), Color("4a3a5e"))
	for i in 6:
		var a := i * TAU / 6.0
		var stem := Vector3(cos(a) * 0.1, 0.55, sin(a) * 0.1)
		Props.part(n, "box", stem, Vector3(0.025, 0.4, 0.025), Color("3f8a3a"))
		Props.part(n, "ball", stem + Vector3(cos(a) * 0.05, 0.22, sin(a) * 0.05), Vector3(0.2, 0.12, 0.2), Color("ff8a1c"))
		Props.part(n, "ball", stem + Vector3(cos(a) * 0.05, 0.27, sin(a) * 0.05), Vector3(0.1, 0.08, 0.1), Color("ffb52e"))
	var ticket := Props.part(n, "box", Vector3(0.35, 0.02, 0.2), Vector3(0.4, 0.01, 0.2), Color("f2e2b8"))
	ticket.rotation.y = 0.4
	Props.part(n, "box", Vector3(0.35, 0.03, 0.2), Vector3(0.1, 0.01, 0.1), Color("c8343f")).rotation.y = 0.4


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
