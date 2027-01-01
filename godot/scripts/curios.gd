extends Node3D
## Trouvailles cachées : treize clins d'œil (Animal Crossing et autres œuvres) à
## dénicher dans le village. Chacune s'inscrit dans le carnet (page Trouvailles).

const LIST := [
	{"id": "montgolfiere", "name": "Petite montgolfière", "pos": Vector3(-48, 0, -52),
		"note": "Un ballon rayé, une caisse en bois et un petit lapin aux commandes. Il semble prêt à repartir explorer d'autres terres.",
		"hint": "Au nord-ouest de la boutique, passé l'étang, quelque chose est descendu du ciel."},
	{"id": "gyroide", "name": "Figurine qui chantonne", "pos": Vector3(18, 0, 58),
		"note": "Une petite statuette d'argile qui se dandine et fait « bwoing ». On jurerait qu'elle sort d'un village voisin.",
		"hint": "Au sud du village, quelque chose se dandine en silence."},
	{"id": "crampons", "name": "Botte à crampons et piolet", "pos": Vector3(66, 0, -60), "peak": true,
		"note": "Une botte à crampons et un piolet plantés tout en haut. Quelqu'un est monté ici à la force des bras, prise après prise.",
		"hint": "Tout en haut de la colline, à l'est du centre."},
	{"id": "guitare", "name": "Guitare du chien musicien", "pos": Vector3(-26, 0, 20),
		"note": "Une guitare acoustique posée contre un tabouret. Un mot : « Concert samedi, 20 h, devant la gare. »",
		"hint": "Au sud de la boutique, une musique attend son public."},
	{"id": "ballon", "name": "Ballon-cadeau", "pos": Vector3(54.5, 0, 61.5),
		"note": "Un cadeau accroché à un ballon, coincé dans les herbes. Pas besoin de lance-pierre cette fois.",
		"hint": "Au sud-est, un ballon s'est pris dans les herbes."},
	{"id": "epee", "name": "Épée dans le rocher", "pos": Vector3(-140, 0, 20),
		"note": "Elle ne bouge pas d'un pouce. Ce n'est visiblement pas encore ton heure, héros.",
		"hint": "Loin à l'ouest, un rocher garde quelque chose de pointu."},
	{"id": "wilson", "name": "Ballon de volley", "pos": Vector3(48, 0, 67.8),
		"note": "Quelqu'un a dessiné un visage dessus avec sa main. « WILSON ! »",
		"hint": "Au pied du volcan, sur la plage du Lac Carotte, quelqu'un attend son ami."},
	{"id": "cube", "name": "Cube de compagnie", "pos": Vector3(-96, 0, -40),
		"note": "Un cube gris orné d'un cœur rose. Il ne parle pas. Il ne parlera jamais. Mais il t'aime bien.",
		"hint": "À l'ouest, côté nord, un compagnon fidèle patiente."},
	{"id": "anneau", "name": "Anneau doré", "pos": Vector3(4, 0, -52),
		"note": "Un anneau tout simple, étrangement lourd. Quelqu'un murmure « mon précieux » derrière un rocher.",
		"hint": "Au nord du centre, quelque chose brille près d'un rocher."},
	{"id": "tuyau", "name": "Tuyau vert", "pos": Vector3(-60, 0, 90),
		"note": "Un gros tuyau vert qui sort du sol. On entend un « tou-dou-dou » quand on s'en approche.",
		"hint": "Au sud-ouest, un tuyau qui ne mène nulle part."},
	{"id": "soucis", "name": "Figurine de Manny", "pos": Vector3(20.0, 0, 0.6), "casino": true,
		"note": "Un squelette en smoking blanc, une faux à la main et des soucis orange à ses pieds. Il vend des billets pour le train Numéro Neuf.",
		"hint": "Là où l'on parie, dans le coin réservé, une silhouette en smoking attend son train."},
	{"id": "chat", "name": "Fusil à chat", "pos": Vector3(-26.6, 1.95, -17.22), "wall": true,
		"note": "Un chat roux enfilé au bout d'un fusil à pompe : le silencieux le moins silencieux du monde. Il miaule à chaque tir.",
		"hint": "Au mur du fond de la boutique, derrière le comptoir, quelque chose ronronne."},
	{"id": "bacon", "name": "Tranche de bacon", "pos": Vector3(104, 0, -26),
		"note": "Colle-la à ton oreille : « Ici l'entraineur Oleander ! Le camp psychique attend ta recrue ! »",
		"hint": "Au nord-est du Lac Carotte, posée sur une pierre."},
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
		if not entry.get("wall", false):
			# L'anneau et le bacon flottent au-dessus de leur rocher : seul le rocher est plein.
			Props.hull(spot, look.get_child(0))
		if not entry.get("wall", false) and not entry.get("peak", false):
			var shadow := Toon.blob_shadow(1.9 if entry.id == "epee" else 1.4)
			spot.add_child(shadow)
			shadow.position.y = 0.04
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
		Obtained.show_off(world, [entry.name, "Clin d'œil %d/%d : il s'installe au bout de ton fusil !" % [Game.curios.size(), LIST.size()]], _build_chat)
	elif first:
		world.hud.toast("Clin d'œil : %s  (%d/%d)" % [entry.name, Game.curios.size(), LIST.size()])
	else:
		world.hud.toast(entry.name)
	_act(entry.id, look)


## Chaque trouvaille a son geste, qu'on peut refaire, et revient toujours à sa place.
## shortcut: en ligne, seul celui qui appuie voit le geste ; l'envoyer aux autres si on le leur montre un jour.
func _act(id: String, look: Node3D) -> void:
	if look.has_meta("busy"):
		return
	look.set_meta("busy", true)
	var home := look.transform
	var t := look.create_tween()
	match id:
		"montgolfiere":
			# Elle s'envole, fait un tour et se repose.
			Music.foley("souffle", -4.0)
			t.tween_method(func(p: float):
				look.position = home.origin + Vector3(2.4 * sin(p * TAU), 5.0 * sin(p * PI), 2.4 * (1.0 - cos(p * TAU)))
				look.rotation.y = home.basis.get_euler().y + p * TAU, 0.0, 1.0, 6.0).set_trans(Tween.TRANS_SINE)
		"gyroide":
			# Une note de plus à chaque appui : on peut faire un air.
			var step: int = look.get_meta("note", 0)
			look.set_meta("note", (step + 1) % 6)
			Music.cue([392, 440, 494, 587, 659, 784][step], 0.9)
			for k in 4:
				t.tween_property(look, "scale", Vector3(1.15, 0.8, 1.15) if k % 2 == 0 else Vector3(0.9, 1.2, 0.9), 0.11)
		"crampons":
			# Trois prises, puis ça glisse.
			for k in 3:
				t.tween_property(look, "position:y", home.origin.y + 0.35 * (k + 1), 0.12)
				t.tween_callback(Music.sfx.bind("knock"))
				t.tween_interval(0.22)
			t.tween_property(look, "position:y", home.origin.y, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		"guitare":
			for note: int in [330, 392, 494, 392, 587, 494]:
				t.tween_callback(Music.cue.bind(note, 1.0))
				t.tween_property(look, "rotation:z", 0.09 if note % 4 else -0.09, 0.2)
		"ballon":
			# Il se dégage, dérive, et le vent le ramène.
			t.tween_property(look, "position", home.origin + Vector3(1.6, 3.6, -0.8), 1.8).set_trans(Tween.TRANS_SINE)
			t.tween_property(look, "position", home.origin + Vector3(-1.2, 2.4, 0.6), 1.6).set_trans(Tween.TRANS_SINE)
			t.tween_property(look, "position", home.origin, 1.6).set_trans(Tween.TRANS_SINE)
		"epee":
			# Tout tremble, elle monte d'un doigt, et retombe avec son rocher.
			for k in 12:
				t.tween_property(look, "position", home.origin + Vector3(0.05 * (1 - k % 2 * 2), 0.012 * k, 0), 0.06)
			t.tween_property(look, "position", home.origin, 0.1).set_ease(Tween.EASE_IN)
			t.tween_callback(Music.sfx.bind("slam"))
		"wilson":
			# Son radeau tangue et s'éloigne, comme sur l'eau, puis il revient.
			Music.sfx("water")
			t.tween_method(func(p: float):
				look.position = home.origin + home.basis.z * 1.5 * sin(p * PI) + Vector3.UP * (0.12 + 0.08 * sin(p * 25.0)) * sin(p * PI)
				look.rotation.z = 0.28 * sin(p * 19.0) * sin(p * PI), 0.0, 1.0, 3.2)
		"cube":
			# Il tombe dans le sol, et retombe du ciel, de plus en plus vite.
			for k in 4:
				var quick := 0.42 - 0.08 * k
				t.tween_property(look, "position:y", home.origin.y - 1.6, quick * 0.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
				t.tween_callback(Music.cue.bind(520 + 130 * k, 1.3))
				t.tween_property(look, "position:y", home.origin.y + 3.4, 0.0)
				t.tween_property(look, "position:y", home.origin.y, quick).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			t.tween_callback(Music.sfx.bind("knock"))
		"anneau":
			# On l'enfile : plus d'anneau. Puis quelqu'un le repose.
			var ring := look.get_child(1) as Node3D
			t.tween_property(ring, "scale", Vector3.ONE * 0.01, 0.25)
			t.tween_callback(ring.hide)
			t.tween_interval(1.4)
			t.tween_callback(ring.show)
			t.tween_callback(Music.cue.bind(1320, 1.2))
			t.tween_property(ring, "scale", ring.scale, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		"tuyau":
			for note: int in [523, 392, 330]:
				t.tween_callback(Music.cue.bind(note, 0.8))
				t.tween_property(look, "scale", Vector3(1.14, 0.78, 1.14), 0.1)
				t.tween_property(look, "scale", Vector3.ONE, 0.1)
		"soucis":
			# Il salue, bien bas.
			t.tween_property(look, "rotation:x", home.basis.get_euler().x + 0.45, 0.45).set_trans(Tween.TRANS_SINE)
			t.tween_interval(0.5)
			t.tween_property(look, "rotation:x", home.basis.get_euler().x, 0.5).set_trans(Tween.TRANS_SINE)
		"bacon":
			# Ça hurle, là-dedans.
			for k in 16:
				if k % 4 == 0:
					t.tween_callback(Music.cue.bind(180 + 40 * (k % 3), 0.7))
				t.tween_property(look, "rotation:z", 0.16 * (1 - k % 2 * 2), 0.05)
		_:
			# Le chat s'étire.
			t.tween_property(look, "scale", Vector3(1.0, 0.85, 1.25), 0.35).set_trans(Tween.TRANS_SINE)
			t.tween_interval(0.25)
	t.tween_property(look, "transform", home, 0.12)
	t.tween_callback(look.remove_meta.bind("busy"))


func _process(delta: float) -> void:
	_clock += delta
	for b in _bobbers:
		var n: Node3D = b[0]
		match b[1]:
			"sway": n.rotation.z = 0.25 * sin(_clock * 4.0)
			"float": n.position.y = (b[2] if b.size() > 2 else 0.0) + 0.15 * sin(_clock * 1.6)
			"spin": n.rotation.y = _clock * 1.2


# --- Modèles ---------------------------------------------------------------------

## Modèles faits dans Blender (assets/models/curios), textures de 64 px.
func _model(n: Node3D, file: String) -> Node3D:
	var m: Node3D = (load("res://assets/models/curios/%s.glb" % file) as PackedScene).instantiate()
	n.add_child(m)
	Toon.apply(m)
	Toon.outline(m, 3.0)
	return m


func _build_montgolfiere(n: Node3D) -> void:
	_bobbers.append([_model(n, "montgolfiere"), "float", 0.2])


func _build_gyroide(n: Node3D) -> void:
	_bobbers.append([_model(n, "gyroide"), "sway"])


func _build_crampons(n: Node3D) -> void:
	_model(n, "crampons").rotation.y = 0.35


func _build_guitare(n: Node3D) -> void:
	_model(n, "guitare").rotation.y = -0.25


func _build_ballon(n: Node3D) -> void:
	_bobbers.append([_model(n, "ballon"), "float", 0.15])


func _build_epee(n: Node3D) -> void:
	_model(n, "epee")


## Deux crochets en bois qui tiennent le fusil au mur.
func _wall_hooks(look: Node3D) -> void:
	for z in [-0.35, 0.25]:
		Props.part(look, "box", Vector3(0, 0.05, z), Vector3(0.08, 0.08, 0.06), Color("5b3a22"))


## Le fusil du lapin, couché dans l'herbe, avec le chat au bout du canon.
func _build_chat(n: Node3D) -> void:
	var gun := MeshInstance3D.new()
	gun.name = "Shotgun"
	n.add_child(gun)
	Weapons.expose(gun, "fusil")
	gun.scale = Vector3.ONE * 0.3
	# Canon (-Y du mesh) vers l'avant, posé à plat.
	gun.rotation = Vector3(PI / 2.0, 0, 0)
	gun.position = Vector3(0, 0.12, -0.15)
	CatGun.attach(gun, true)


func _build_wilson(n: Node3D) -> void:
	_model(n, "wilson").rotation.y = -0.25


func _build_cube(n: Node3D) -> void:
	_model(n, "cube").rotation.y = -0.5


func _build_anneau(n: Node3D) -> void:
	_model(n, "rocher")
	_bobbers.append([_model(n, "anneau"), "spin"])


func _build_soucis(n: Node3D) -> void:
	# Manny Calavera en smoking blanc, faux à la main, soucis à ses pieds.
	var fig := _model(n, "manny")
	fig.scale = Vector3.ONE * 0.8
	fig.rotation.y = -0.2


func _build_bacon(n: Node3D) -> void:
	_model(n, "rocher").rotation.y = 1.3
	# Flotte au-dessus de son rocher sans jamais le traverser.
	_bobbers.append([_model(n, "bacon"), "float", 0.12])


func _build_tuyau(n: Node3D) -> void:
	_model(n, "tuyau")
