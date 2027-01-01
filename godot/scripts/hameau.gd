class_name Hameau
extends Node3D
## Le village des lapins, autour de notre terrier (burrow.gd) : Papy Râble et son potager, Gibelotte qui n'est jamais
## rentrée de voyage, les Lardon et leurs douze petits, et Madame Échalote derrière sa porte.
## Textes : « voisins » et « papy » dans assets/data/textes/dialogues.txt.

const GREEN := Color("5a8a4a")
const DUSTY := Color("8296a8")
const HONEY := Color("dda03a")
const PLUM := Color("8f62a8")
## Place, orientation, taille et porte de chacun ; le nom de sa boîte aux lettres, et s'il y a quelqu'un dedans.
## Tous en arc de cercle autour du puits ; la forme de chaque colline est dans Burrow.FORMS, sous le même nom.
const HOMES := {
	"papy": [Vector2(-80.0, -25.0), 0.35, Vector3.ONE, GREEN, "Râble", true],
	"gibelotte": [Vector2(-65.5, -44.0), 0.05, Vector3.ONE * 0.95, DUSTY, "Gibelotte", false],
	"lardon": [Vector2(-46.5, -39.0), -0.60, Vector3.ONE, HONEY, "Lardon", true],
	"echalote": [Vector2(-84.0, -41.0), 0.75, Vector3.ONE * 0.92, PLUM, "Échalote", true]}
## Le puits, au milieu.
const WELL := Vector2(-65.6, -28.2)
## Les allées de pierres plates : du chemin au puits, puis du puits à chaque porte ; Papy, lui, donne sur le chemin.
const WAYS := [
	[Vector2(-66.4, -15.2), Vector2(-66.8, -19.5), Vector2(-67.4, -24.0), Vector2(-67.9, -28.2), Vector2(-66.0, -31.4)],
	[Vector2(-65.7, -32.4), Vector2(-65.4, -34.8), Vector2(-65.3, -37.4)],
	[Vector2(-65.0, -31.2), Vector2(-57.6, -30.6), Vector2(-50.6, -32.6)],
	[Vector2(-67.4, -31.4), Vector2(-72.6, -33.0), Vector2(-79.4, -36.0)],
	[Vector2(-77.8, -18.6), Vector2(-77.4, -15.4)]]

var world: Node3D


func plant(w: Node3D) -> void:
	world = w
	name = "Hameau"
	w.add_child(self)
	for who: String in HOMES:
		_home(who, HOMES[who])
		Transition.breathe()
	_well()
	_walks()
	Papy.new().plant(self, $papy)


## Rien ne pousse là (undergrowth.gd).
static func near(x: float, z: float) -> bool:
	var q := Vector2(x, z)
	for one: Array in HOMES.values():
		if q.distance_squared_to(one[0] + Vector2(0, 1.5)) < 60.0:
			return true
	for way: Array in WAYS:
		for i in way.size() - 1:
			if q.distance_squared_to(Geometry2D.get_closest_point_to_segment(q, way[i], way[i + 1])) < 1.2:
				return true
	return q.distance_squared_to(WELL) < 5.0


func _home(who: String, one: Array) -> void:
	var yard := Node3D.new()
	yard.name = who
	add_child(yard)
	world._place_on_ground(yard, one[0].x, one[0].y)
	# Le terrier est modelé pour un pré à zéro, un peu sous le sol réel.
	yard.position.y -= 0.12
	yard.rotation.y = one[1]
	var hill := Node3D.new()
	yard.add_child(hill)
	hill.scale = one[2]
	Burrow.mound(hill, one[3], false, one[5], who)
	# Le sol ne supporte que huit lampes à la fois : la nôtre suffit.
	for lamp: OmniLight3D in hill.find_children("*", "OmniLight3D", true, false):
		lamp.free()
	var front: float = Burrow.DOOR * one[2].z
	Burrow.mailbox(yard, Vector3(2.1, 0, front + 2.6), one[3], one[4])
	call("_" + who, yard, front)
	Props.batch(yard)
	# Les corps solides n'aiment pas les échelles : c'est la forme qui est mise à la taille.
	Props._fit(Props.obstacle(yard), Burrow.skin(one[2], who))
	var arch := BoxShape3D.new()
	arch.size = Vector3(4.1, 3.1, 1.15) * one[2]
	Props._fit(Props.obstacle(yard), arch, Vector3(0, 1.55, 3.35) * one[2])
	Props.pillar(yard, Vector3(2.1, 0, front + 2.6), 0.2, 1.2)


func _papy(yard: Node3D, _front: float) -> void:
	# Le chêne, tout en haut : ses racines suivent la colline, et rentrent en terre au bout.
	var foot := Burrow._top(-0.9, -1.4, "papy")
	for a: float in [0.1, 2.9, 3.8, 4.7, 5.6]:
		var line := PackedVector3Array([foot + Vector3(0.25 * cos(a), 0.35, 0.25 * sin(a))])
		for far: float in [0.9, 1.7, 2.5, 3.2]:
			var bend := a + 0.16 * sin(far * 2.3 + a)
			line.append(Burrow._top(foot.x + far * cos(bend), foot.z + far * sin(bend), "papy", 0.07 if far < 3.0 else -0.16))
		Props.root(yard, line, 0.46, 0.16, Burrow.BARK)
	Props.root(yard, [foot - Vector3(0, 0.4, 0), foot + Vector3(0.10, 0.8, 0), foot + Vector3(-0.05, 1.7, 0.05), foot + Vector3(0.05, 2.6, 0)], 1.15, 0.72, Burrow.BARK)
	for one: Array in [[Vector3(-1.35, 3.35, 0.35), 2.5], [Vector3(1.35, 3.45, 0.1), 2.6], [Vector3(0.0, 3.45, -1.25), 2.4], [Vector3(0.1, 3.35, 1.25), 2.2], [Vector3(0.0, 4.35, -0.05), 2.9]]:
		Props.root(yard, [foot + Vector3(0, 2.0, 0), foot + one[0] * Vector3(0.6, 0.85, 0.6), foot + one[0]], 0.42, 0.22, Burrow.BARK)
		var leaf := Color("4f9a4a") if one[1] < 2.6 else Color("67b355")
		Props.part(yard, "ball", foot + one[0], Vector3(1.0, 0.82, 1.0) * one[1], leaf).material_override = Props.stone(leaf)
	Burrow.carrots(yard, Papy.BED)
	var form := BoxShape3D.new()
	form.size = Vector3(3.4, 0.5, 2.6)
	Props._fit(Props.obstacle(yard), form, Papy.BED + Vector3.UP * 0.2)
	# Le tonneau d'eau de pluie, plein à ras bord.
	var tub := Papy.BED + Vector3(2.5, 0, -1.9)
	Props.turned(yard, [Vector2(0.44, 0), Vector2(0.54, 0.45), Vector2(0.46, 0.92), Vector2(0.38, 0.92), Vector2(0.38, 0.84)], tub, Burrow.PLANK, 14)
	for y: float in [0.2, 0.7]:
		Props.part(yard, "drum", tub + Vector3.UP * y, Vector3(1.06, 0.07, 1.06), Color("4a3a3c"))
	Props.part(yard, "drum", tub + Vector3.UP * 0.86, Vector3(0.8, 0.04, 0.8), Color("7cc4e8"))
	Props.pillar(yard, tub, 0.5, 0.95)


## Chez Gibelotte : le courrier déborde, une girouette tourne en haut de la tour, et un dessin est punaisé sur la porte.
func _gibelotte(yard: Node3D, front: float) -> void:
	var post := Vector3(2.1, 0, front + 2.6)
	var paper := [Color("fbeecb"), Color("fffdf6"), Color("e9d9b4")]
	for i in 4:
		var letter := Props.part(yard, "box", post + Vector3(-0.15 + 0.1 * i, 1.22 + 0.03 * (i % 2), 0.46 + 0.024 * i), Vector3(0.26, 0.2, 0.02), paper[i % 3])
		letter.rotation = Vector3(0.5, 0, 0.5 * i - 0.8)
	# Le reste est tombé devant : à plat, l'une sur l'autre.
	for i in 14:
		var a := i * 2.4
		var letter := Props.part(yard, "box", post + Vector3(cos(a) * 0.15 * sqrt(i), 0.14 + 0.024 * (14 - i), 0.92 + sin(a) * 0.12 * sqrt(i)), Vector3(0.34, 0.02, 0.24), paper[i % 3])
		letter.rotation.y = a
		Props.part(yard, "ball", letter.position + Vector3.UP * 0.010, Vector3(0.06, 0.02, 0.06), Color("b8493f"))
	# La girouette : le même lapin que sur le dessin, sa valise à la main.
	var top := Burrow._top(-2.7, -0.7, "gibelotte", -0.2) * 0.95
	var iron := Color("4a3a3c")
	Props.part(yard, "drum", top + Vector3.UP * 0.75, Vector3(0.09, 1.5, 0.09), iron)
	for turn: float in [0.0, PI / 2.0]:
		Props.part(yard, "box", top + Vector3.UP * 0.85, Vector3(0.9, 0.05, 0.05), iron).rotation.y = turn
	Props.part(yard, "ball", top + Vector3.UP * 1.12, Vector3.ONE * 0.20, Color("d8a24a"))
	var vane := Node3D.new()
	yard.add_child(vane)
	vane.position = top + Vector3.UP * 1.5
	vane.rotation.y = 0.35
	Props.part(vane, "box", Vector3(0, 0, 0), Vector3(1.5, 0.06, 0.05), iron)
	Props.part(vane, "box", Vector3(0.80, 0, 0), Vector3(0.2, 0.2, 0.048), iron).rotation.z = PI / 4.0
	Props.part(vane, "box", Vector3(-0.72, 0.0, 0), Vector3(0.22, 0.30, 0.045), iron)
	picture(vane, [
		"..kk..kk......",
		"..kk..kk......",
		"..kk..kk......",
		"..kkkkkk......",
		".kkkkkkkk.....",
		".kkkkkkkk.....",
		".kkkkkkkk.....",
		"..kkkkkk..kk..",
		"..kkkkkkkkkk..",
		".kkkkkk.kkkkkk",
		".kkkkkk.kkkkkk",
		".kk..kk.kkkkkk"], {"k": iron}, Vector2(1.05, 0.90), Vector3(-0.06, 0.48, 0), true)
	# Elle a laissé un dessin plutôt qu'un mot : je pars, avec ma valise, au soleil.
	var note := Node3D.new()
	yard.add_child(note)
	note.position = Vector3(0.0, 2.02, front + 0.17)
	note.rotation.z = -0.05
	Props.part(note, "box", Vector3(0, 0, -0.012), Vector3(0.96, 0.66, 0.02), Color("fffdf6"))
	picture(note, [
		"................................",
		".....................o..o..o....",
		"......................yyyyy.....",
		"......gg.gg........o.yyyyyyy.o..",
		"......gp.gp..........yyyyyyy....",
		"......gp.gp........o.yyyyyyy.o..",
		"......gggggg..........yyyyy.....",
		".....gggggggg........o..o..o....",
		".....gkggggkg...................",
		".....gggppggg...................",
		"......gggggg....................",
		"......rrrrrr..b.b...............",
		".....rrrrrrrggbbb...............",
		".....rrrrrrr.bbbbbbb............",
		"......rrrrrr.bbtbtbb............",
		"......gg..gg.bbbbbbb............",
		"......kk..kk.bbbbbbb.....aaaaa..",
		"nnnnnnnnnnnnnnnnnnnnnnaaaaaaaaaa",
		"nnnnnnnnnnnnnnnnnnnnaaaaaaaaaaaa",
		"................................"],
		{".": Color("fffdf6"), "g": Color("9aa6b8"), "p": Color("f0a0ae"), "k": Color("3b3134"), "r": Color("d8574a"), "b": Color("a8643a"), "t": Color("ffd35e"), "y": Color("ffc640"), "o": Color("f0963a"), "n": Color("7cbf5c"), "a": Color("5aa9d8")}, Vector2(0.90, 0.60), Vector3.ZERO)
	Props.part(note, "ball", Vector3(0, 0.27, 0.01), Vector3(0.08, 0.08, 0.05), Color("d8473c"))
	# Ce qui s'y passe suit l'histoire : contes/village.gd.
	_door(yard, front, "[E]   Regarder")


## Un dessin en gros pixels : une lettre par pixel, une couleur par lettre. « cut » : le reste est vide, et il se voit
## des deux côtés.
static func picture(root: Node3D, rows: Array, inks: Dictionary, size: Vector2, at: Vector3, cut := false) -> void:
	var art := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in rows[y].length():
			art.set_pixel(x, y, inks.get(rows[y][x], Color.TRANSPARENT))
	var view := MeshInstance3D.new()
	view.mesh = QuadMesh.new()
	view.mesh.size = size
	view.position = at
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/toon_object.gdshader")
	paint.set_shader_parameter("albedo_tex", ImageTexture.create_from_image(art))
	paint.set_shader_parameter("use_tex", true)
	if cut:
		paint.set_shader_parameter("alpha_cut", 0.5)
	view.material_override = paint
	view.extra_cull_margin = 4.0
	root.add_child(view)


## Chez les Lardon : douze paires de bottes, de la plus grande à la plus petite, en file indienne : elles longent la
## maison et tournent derrière. Et leur ballon.
func _lardon(yard: Node3D, front: float) -> void:
	var line := Curve2D.new()
	var way := [Vector2(-2.7, front + 0.85), Vector2(-5.0, front + 0.55), Vector2(-7.2, front - 1.2), Vector2(-8.0, 0.4), Vector2(-7.6, -2.0)]
	for i in way.size():
		var bend: Vector2 = (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]) / 6.0
		line.add_point(way[i], -bend, bend)
	for i in 12:
		var tint: Color = [Color("d8473c"), Color("5b8fc9"), Color("6fae5a"), Color("e8b93c"), Color("b07cc6"), Color("e8894a")][i % 6]
		var pose := line.sample_baked_with_rotation(i * line.get_baked_length() / 11.0)
		var pair := Node3D.new()
		yard.add_child(pair)
		pair.position = Vector3(pose.origin.x, 0.13, pose.origin.y)
		pair.rotation.y = atan2(pose.x.x, pose.x.y)
		Burrow.boots(pair, Vector3(-0.07, 0, 0), tint, 0.34 - 0.018 * i)
	Props.part(yard, "ball", Vector3(3.6, 0.42, front + 1.2), Vector3.ONE * 0.62, Color("e8574a"))
	Props.part(yard, "drum", Vector3(3.6, 0.42, front + 1.2), Vector3(0.63, 0.12, 0.63), Color("fff4d6")).rotation = Vector3(0.5, 0, 0.6)
	_door(yard, front, "[E]   Toquer", _knock.bind("Chez les Lardon", "voisins.lardon", 1.25))


## Chez Madame Échalote : ses pots montent la garde de chaque côté de l'allée, et un écriteau prévient les vendeurs.
func _echalote(yard: Node3D, front: float) -> void:
	for i in 8:
		var side := -1.0 if i % 2 else 1.0
		var row := i / 2
		var at := Vector3([2.25, 1.15, 1.15, 1.15][row] * side, 0.1, front + [0.35, 1.35, 2.35, 3.35][row])
		var big: float = 1.35 if row == 0 else 0.95
		Props.turned(yard, [Vector2(0.13, 0), Vector2(0.2, 0.28), Vector2(0.23, 0.28), Vector2(0.23, 0.35), Vector2(0, 0.33)].map(func(p): return p * big), at, Color("c8754a"), 12)
		Props.part(yard, "ball", at + Vector3.UP * 0.46 * big, Vector3(0.44, 0.34, 0.44) * big, Burrow.DARK_GRASS)
		var tint: Color = [Color("c79be0"), Color("fff4d6"), Color("f79ab4"), Color("c79be0")][row]
		for k in 5:
			var a := k * TAU / 5.0
			var stem := at + (Vector3(0.15 * cos(a), 0.54, 0.15 * sin(a)) if k < 4 else Vector3(0, 0.66, 0)) * big
			if k < 4:
				stem = at + Vector3(0.15 * cos(k * PI / 2.0 + 0.6), 0.54, 0.15 * sin(k * PI / 2.0 + 0.6)) * big
			Props.part(yard, "ball", stem, Vector3(0.17, 0.12, 0.17) * big, tint)
			Props.part(yard, "ball", stem + Vector3.UP * 0.05 * big, Vector3.ONE * 0.07 * big, Color("e39a34"))
	# Une valise de vendeur, barrée de rouge : on comprend sans lire.
	var sign_ := Vector3(-2.75, 0, front + 3.0)
	for x: float in [-0.55, 0.55]:
		Props.part(yard, "drum", sign_ + Vector3(x, 0.62, 0), Vector3(0.12, 1.24, 0.12), Burrow.BARK)
	Props.part(yard, "box", sign_ + Vector3(0, 1.12, 0.10), Vector3(1.62, 1.28, 0.08), Burrow.PLANK).material_override = Props.wood(Burrow.PLANK)
	Props.part(yard, "box", sign_ + Vector3(0, 1.12, 0.145), Vector3(1.46, 1.12, 0.02), Color("fbeecb"))
	picture(yard, [
		"......rrrrrrrr......",
		"....rrr......rrr....",
		"...rrr..kkkk...rr...",
		"..rrrrr.k..k....rr..",
		"..r..bbrrbbbbbb..r..",
		".rr.bbbbrrbbbbbb.rr.",
		".r..bbtbbrrbbtbb..r.",
		".r..bbbbbbrrbbbb..r.",
		".rr.bbbbbbbrrbbb.rr.",
		"..r..bbbbbbbrrb..r..",
		"..rr..........rrrr..",
		"...rr.........rrr...",
		"....rrr......rrr....",
		"......rrrrrrrr......"], {".": Color("fbeecb"), "r": Color("d8473c"), "b": Color("a8643a"), "t": Color("ffd35e"), "k": Color("4a2a1c")}, Vector2(1.10, 0.77), sign_ + Vector3(0, 1.27, 0.16))
	Props.label(yard, "Pas de vendeurs", sign_ + Vector3(0, 0.72, 0.165), 0.155, Color("4a2a1c")).outline_size = 0
	Props.pillar(yard, sign_, 0.6, 1.2)
	_door(yard, front, "[E]   Toquer", _knock.bind("Madame Échalote", "voisins.echalote", 1.1))


## Le puits du hameau : une margelle, son petit toit, un seau au bord.
func _well() -> void:
	var well := Node3D.new()
	well.name = "Puits"
	add_child(well)
	world._place_on_ground(well, WELL.x, WELL.y)
	well.rotation.y = 0.35
	var stone := Color("a99c92")
	Props.turned(well, [Vector2(1.0, -0.2), Vector2(1.0, 0.78), Vector2(1.10, 0.80), Vector2(1.10, 0.98), Vector2(0.76, 0.98), Vector2(0.74, 0.3)], Vector3.ZERO, stone, 20).material_override = Props.stone(stone)
	Props.turned(well, [Vector2(0.75, 0.42), Vector2(0, 0.42)], Vector3.ZERO, Color("3f86ae"), 20).material_override = Props.material(Color("3f86ae"), true)
	for s: float in [-1.0, 1.0]:
		Props.part(well, "box", Vector3(0.93 * s, 1.72, 0), Vector3(0.16, 1.48, 0.16), Burrow.PLANK).material_override = Props.wood(Burrow.PLANK)
		var roof := Props.part(well, "box", Vector3(0, 2.64, 0.46 * s), Vector3(2.5, 0.10, 1.12), Color("c65a3c"))
		roof.rotation.x = 0.62 * s
		roof.material_override = Props.wood(Color("c65a3c"))
	Props.part(well, "box", Vector3(0, 2.99, 0), Vector3(2.6, 0.12, 0.2), Color("8a3a28"))
	Props.part(well, "drum", Vector3(0, 1.95, 0), Vector3(0.2, 1.70, 0.2), Burrow.BARK).rotation.z = PI / 2.0
	Props.part(well, "drum", Vector3(0, 1.50, 0), Vector3(0.04, 0.80, 0.04), Color("e8dcc4"))
	Props.turned(well, [Vector2(0.15, 0), Vector2(0.21, 0.32), Vector2(0.17, 0.32), Vector2(0.14, 0.24), Vector2(0, 0.24)], Vector3(0, 0.80, 0), Burrow.PLANK, 12)
	Props.pillar(well, Vector3.ZERO, 1.1, 1.2)
	Props.batch(well)


func _door(yard: Node3D, front: float, prompt: String, then := Callable()) -> void:
	var door := Interactable.new()
	door.name = "Door"
	door.prompt = prompt
	door.radius = 2.4
	yard.add_child(door)
	door.position = Vector3(0, 1, front + 0.6)
	if then:
		door.interacted.connect(func(_by): _stay(then))


func _stay(then: Callable) -> void:
	if Dialogue.active or Transition.busy or world.travelling or world.held_up():
		return
	var player: CharacterBody3D = world.player
	player.set_controls_enabled(false)
	player.stop_momentum()
	await then.call()
	player.set_controls_enabled(true)


## On toque : quelqu'un répond, sans ouvrir.
func _knock(who: String, id: String, pitch: float) -> void:
	Music.sfx("knock")
	await get_tree().create_timer(0.5).timeout
	await Dialogue.say(who, Textes.lines(id), pitch)


func _walks() -> void:
	# À part : les cours sont déjà regroupées, les reprendre perdrait leurs couleurs.
	var stones := Node3D.new()
	add_child(stones)
	for way: Array in WAYS:
		var line := Curve2D.new()
		for i in way.size():
			var bend: Vector2 = (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]) / 6.0
			line.add_point(way[i], -bend, bend)
		for i in int(line.get_baked_length() / 1.05) + 1:
			var at := line.sample_baked(i * 1.05) + Vector2(sin(i * 2.4), cos(i * 3.1)) * 0.16
			var slab := Props.part(stones, "drum", Vector3(at.x, world.ground_height(at.x, at.y) + 0.01, at.y), Vector3(0.98 - 0.12 * (i % 3), 0.09, 0.66 + 0.1 * (i % 2)), Color("b3a08c"))
			slab.rotation.y = i * 1.3
			slab.material_override = Props.stone(Color("b3a08c"))
	Props.batch(stones)
