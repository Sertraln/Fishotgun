class_name Portes
extends Node3D
## Ce qui bouche chaque arche tant que la zone derrière est fermée : une grande porte de pierre pour le volcan, un mur
## de glace, une grille d'alvéoles et ses deux gardiennes, une taupe et sa barrière pour la Mine ; rien pour le Désert (canicule.gd). Avec le bon objet (quetes.txt, [porte.…]), ça
## s'ouvre, et toutes les autres arches de la zone avec ; sauf au volcan, où chaque porte s'ouvre à la clé, une par une. Le mur invisible tout autour, lui, est dans frontieres.gd.

## Les gardiennes (tools/habitants.py) : celle de gauche, celle de droite, vues de face ; leur taille, et leur place.
const BEES := [preload("res://assets/models/gardienne_b.glb"), preload("res://assets/models/gardienne_a.glb")]
const BIG := 1.4
const POST := Vector3(1.30, 0, -1.45)
const GRILLE := preload("res://assets/models/porte_ruche.glb")
const GATE := preload("res://assets/models/porte_volcan.glb")
const WIDE := 3.36
const HIGH := 3.7
## L'empreinte dans la porte du volcan : hauteur et face de la plaque, taille de la clé (PLAQUE et CLE de tools/scarabourg.py).
const PRINT := Vector3(0, 1.99, 0.395)
const KEY := 1.42
## La barrière de la Mine : devant l'arche, au large de ses montants. La taupe attend devant, puis à côté une fois ouvert.
const TOLL := -1.15
const GUARD := Vector3(0.35, 0, -2.0)
const ASIDE := Vector3(2.7, 0, -2.5)
const HOP := 0.66
## Le temps d'ouvrir, en secondes.
const TIME := 1.6
## Celle du volcan prend le sien : la clé entre d'abord dans son empreinte.
const TURN := 1.2

var world: Node3D
## Par arche : la zone que sa porte ferme aujourd'hui (0 : rien, c'est ouvert), la porte, et de quoi l'examiner.
var _shut: Array[int] = []
var _doors: Array[Node3D] = []
var _spots: Array[Interactable] = []
## Les taupes de la Mine, par arche. C'est la même, dit-elle : elle a un tunnel.
var _moles := {}
var _clock := 0.0
## Les zones ouvertes au dernier passage : la console les change sans prévenir.
var _open_now := {}
var _shut_now := {}


func plant(w: Node3D) -> void:
	name = "Portes"
	world = w
	w.add_child(self)
	for i in Pays.GATES.size():
		var gate := Pays.GATES[i]
		var post := Node3D.new()
		post.name = "Porte%d" % i
		add_child(post)
		var at := Vector2(gate.x, gate.y)
		# La façade vers -Z et le pied à la même hauteur, comme l'arche.
		post.rotation.y = Props.toward(at, Pays.BEFORE[i])
		var arch := Bourgs.arch(i)
		post.position = Vector3(gate.x, w.get_node("Bourgs")._floor(arch, at, post.rotation.y, 1.0) if arch else w.ground_height(gate.x, gate.y), gate.y)
		var spot := Interactable.new()
		spot.radius = 3.4
		spot.position.y = 1.0
		post.add_child(spot)
		spot.interacted.connect(_touch.bind(i))
		# Ni ouverte ni fermée : le premier refresh pose aussi ce qui reste d'une porte déjà ouverte.
		_shut.append(-1)
		_doors.append(null)
		_spots.append(spot)
		if int(gate.z) - 1 == Pays.MINE:
			_moles[i] = _mole(post, i)
	Game.changed.connect(refresh.bind(true))
	refresh(false)


## Ce qui ferme cette arche : la zone où elle mène, ou celle d'où elle part, vue de l'autre côté.
static func blocking(i: int) -> int:
	for zone: int in [int(Pays.GATES[i].z) - 1, Pays.OUTSIDE[i]]:
		if zone != Pays.DESERT and (not Game.zone_open(zone) or zone == Pays.VOLCAN and Game.shut.has(i)):
			return zone
	return 0


static func id_of(zone: int) -> String:
	return "porte." + Pays.NAMES[zone]


## Accorde les portes à la partie. « show » : celle qui s'ouvre le fait devant nous.
func refresh(show_it := true) -> void:
	_open_now = Game.zones.duplicate()
	_shut_now = Game.shut.duplicate()
	for i in _shut.size():
		var zone := blocking(i)
		var ready_to: bool = zone > 0 and Game.items.has(Textes.field(id_of(zone), "objet"))
		_spots[i].prompt = "[E]   Ouvrir" if ready_to else "[E]   Examiner"
		if zone == _shut[i]:
			continue
		if _doors[i]:
			if show_it and zone == 0:
				_open(_doors[i], i)
			else:
				_doors[i].queue_free()
			_doors[i] = null
		_shut[i] = zone
		if zone:
			var beds: Node = _spots[i].get_parent().get_node_or_null("Reste")
			if beds:
				beds.free()
			_doors[i] = _build(zone, _spots[i].get_parent(), Pays.OUTSIDE[i] == zone)
			# Celle de la Mine se passe avec la taupe.
			if zone != Pays.MINE:
				_spots[i].add_to_group("interactable")
		else:
			_spots[i].remove_from_group("interactable")
			if not show_it:
				_remains(i)
		# Celle qui vient d'ouvrir s'écarte à la fin de sa phrase.
		if _moles.has(i) and not _moles[i]._talking:
			_moles[i].global_position = _station(i)


func _touch(by: Node, i: int) -> void:
	var zone := _shut[i]
	if zone == 0:
		return
	var id := id_of(zone)
	var opens: bool = Game.items.has(Textes.field(id, "objet"))
	world.travelling = true
	by.set_controls_enabled(false)
	by.stop_momentum()
	if opens:
		_unlock(zone, i)
		await get_tree().create_timer(TIME * 0.7 + (TURN if zone == Pays.VOLCAN else 0.0)).timeout
	await Dialogue.say(Textes.field(id, "nom"), [Textes.field(id, "ouverte" if opens else "fermee")], 0.7)
	world.travelling = false
	by.set_controls_enabled(true)


func _unlock(zone: int, i: int) -> void:
	if zone == Pays.VOLCAN and not Game.zone_open(zone):
		for k in Pays.GATES.size():
			if int(Pays.GATES[k].z) - 1 == zone:
				Game.shut[k] = true
	Game.shut.erase(i)
	Game.zones[Pays.NAMES[zone]] = true
	Game.changed.emit()
	Game.save()


# --- La taupe de la Mine --------------------------------------------------------------------

func _mole(post: Node3D, i: int) -> Habitant:
	var spot := post.to_global(GUARD)
	var look := post.to_global(GUARD + Vector3(0, 0, -4))
	var mole := Habitant.give(self, "taupe_portiere", Textes.field(id_of(Pays.MINE), "nom"), Vector2(spot.x, spot.z), Vector2(look.x, look.z))
	mole.set_meta("porte", i)
	(mole.get_node("Talk") as Interactable).prompt = "[E]   Parler à la taupe"
	return mole


func _ground(at: Vector3) -> Vector3:
	var h: Variant = world.ground_height(at.x, at.z)
	return Vector3(at.x, h if h != null else at.y, at.z)


## Où elle se tient : devant sa barrière, ou à côté quand on peut passer.
func _station(i: int) -> Vector3:
	var at := (_spots[i].get_parent() as Node3D).to_global(GUARD if _shut[i] == Pays.MINE else ASIDE)
	return _ground(at)


## Elle n'y voit rien : elle vient, tâte la tête du lapin, et décide au son.
func talk(mole: Habitant) -> void:
	var i: int = mole.get_meta("porte")
	if _shut[i] != Pays.MINE:
		await mole._say([Textes.any("mine.portiere")])
		return
	var hat: bool = Game.items.has(Textes.field(id_of(Pays.MINE), "objet"))
	await _pat(mole, hat)
	if hat:
		await mole._say(Textes.lines("mine.casque"))
		mole._step_back()
		world.player.set_controls_enabled(false)
		_unlock(Pays.MINE, i)
		await get_tree().create_timer(TIME).timeout
		await Dialogue.say(Textes.field(id_of(Pays.MINE), "nom"), [Textes.field(id_of(Pays.MINE), "ouverte")], mole.pitch)
	else:
		var said := Textes.lines("mine.sans_casque")
		var again: bool = Game.story.has("mine.tatee")
		Game.story["mine.tatee"] = 1
		await mole._say([said[randi_range(1, said.size() - 1) if again else 0]])
	_walk(mole, _station(i))


func hush() -> void:
	pass


## Elle trottine jusque-là en se dandinant. Rend le temps qu'elle met.
func _walk(mole: Habitant, to: Vector3) -> float:
	var from := mole.global_position
	var long := maxf(0.15, Vector2(from.x - to.x, from.z - to.z).length() / 2.6)
	var post: Node3D = _spots[mole.get_meta("porte")].get_parent()
	var go := mole.create_tween()
	go.tween_method(func(t: float):
		mole.global_position = from.lerp(to, t)
		mole._model.position.y = 0.09 * absf(sin(t * long * 11.0))
		mole._model.rotation.z = 0.09 * sin(t * long * 11.0), 0.0, 1.0, long)
	go.tween_property(mole, "global_rotation:y", lerp_angle(mole.global_rotation.y, post.global_rotation.y, 1.0), 0.25)
	return long


## Un petit bond par oreille, et un dernier pour le dessus. Avec un casque, ça sonne.
func _pat(mole: Habitant, hat: bool) -> void:
	var him: Vector3 = world.player.global_position
	var way := (mole.global_position - him) * Vector3(1, 0, 1)
	way = way.normalized() if way.length() > 0.1 else -mole.global_basis.z
	var to: Vector3 = _ground(him + way * 1.02)
	# Elle se tourne vers lui en marchant.
	mole.global_rotation.y = Props.toward(Vector2(to.x, to.z), Vector2(him.x, him.z))
	await get_tree().create_timer(_walk(mole, to) * 0.98).timeout
	mole.global_rotation.y = Props.toward(Vector2(to.x, to.z), Vector2(him.x, him.z))
	for k in 3:
		var go := mole.create_tween()
		go.tween_method(func(t: float):
			mole._model.position.y = HOP * sin(PI * t)
			mole.reach = sin(PI * t), 0.0, 1.0, 0.42)
		await get_tree().create_timer(0.21).timeout
		if hat:
			Music.play_file("res://assets/sfx/bonk.ogg", -4.0, 1.25 - 0.18 * k)
		else:
			Music.sfx("knock", mole)
		var model: Node3D = world.player.model
		var rest := model.scale
		var dip := model.create_tween()
		dip.tween_property(model, "scale", rest * Vector3(1.05, 0.91, 1.05), 0.06)
		dip.tween_property(model, "scale", rest, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await get_tree().create_timer(0.26).timeout


func _process(delta: float) -> void:
	if Game.zones != _open_now or Game.shut != _shut_now:
		refresh()
	if not Game.motion:
		return
	_clock += delta
	for bee: Node3D in get_tree().get_nodes_in_group("gardes"):
		_breathe(bee)


## Debout, elle bat des ailes sur place et sa lance suit ; endormie, elle ronfle.
func _breathe(bee: Node3D) -> void:
	var t := _clock * (1.1 if bee.has_meta("dort") else 2.3) + bee.position.x
	var head: Node3D = bee.get_meta("tete")
	if bee.has_meta("dort"):
		head.rotation.x = 0.34 + 0.05 * sin(t)
		return
	bee.get_child(0).position.y = 0.07 + 0.05 * sin(t)
	head.rotation = Vector3(0, 0.16 * sin(t * 0.31), 0.03 * sin(t * 0.6))
	bee.get_meta("bras").rotation.x = 0.035 * sin(t + 0.8)


# --- Les portes ---------------------------------------------------------------------

## « back » : on vient de l'autre côté de l'arche.
func _build(zone: int, post: Node3D, back: bool) -> Node3D:
	var door := Node3D.new()
	door.name = "Battant"
	post.add_child(door)
	door.set_meta("zone", zone)
	match zone:
		Pays.VOLCAN: _stone_door(door)
		Pays.GLACE: _ice_wall(door)
		Pays.RUCHE: _guards(door, back)
		Pays.MINE: _toll(door)
	# On bute dessus, pas dans l'air juste derrière.
	var body := Props.solid(door, Vector3(0, HIGH / 2, TOLL if zone == Pays.MINE else 0.0), Vector3(WIDE + 0.3, HIGH, 0.8 if zone == Pays.VOLCAN else 0.5))
	body.collision_layer = 1 << 4
	# Jusqu'aux piliers et au linteau ; celles du volcan et de la Ruche sont déjà à la taille de leur arche.
	if zone == Pays.GLACE:
		door.scale = Vector3(1.16, 1.12, 1.0)
	return door


## La grande porte de Scarabourg : une carapace de basalte et d'or, et en plein milieu l'empreinte de la clé.
func _stone_door(door: Node3D) -> void:
	var look := GATE.instantiate()
	door.add_child(look)
	Toon.apply(look)
	Toon.glow(look)
	Toon.outline(look)


## Des blocs de glace empilés, un peu de travers, et un poisson pris dedans.
func _ice_wall(door: Node3D) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var y := -0.3
	for row in 5:
		var tall := 0.86
		var x := -WIDE / 2 - 0.1
		while x < WIDE / 2 - 0.1:
			var wide := minf(dice.randf_range(0.7, 1.25), WIDE / 2 + 0.1 - x)
			var ice := Color("8fd0ee").lerp(Color("d9f3ff"), dice.randf())
			var block := Props.part(door, "box", Vector3(x + wide / 2, y + tall / 2, dice.randf_range(-0.1, 0.1)), Vector3(wide - 0.03, tall - 0.03, 0.72), ice)
			block.material_override = Props.stone(ice, 0.35)
			block.rotation = Vector3(0, dice.randf_range(-0.08, 0.08), dice.randf_range(-0.03, 0.03))
			x += wide
		y += tall
	for s: float in [-1.0, 1.0]:
		# Du givre et des pointes, des deux côtés.
		for k in 6:
			var at := Vector3(-1.45 + 0.58 * k, 0.02, 0.45 * s)
			Props.part(door, "ball", at, Vector3(0.75, 0.42, 0.5), Color.WHITE)
		for k in 7:
			var drop := 0.35 + 0.22 * (k % 3)
			Props.turned(door, [Vector2(0.0, -drop), Vector2(0.09, 0.0), Vector2(0, 0.02)], Vector3(-1.4 + 0.46 * k, HIGH - 0.15, 0.40 * s), Color("d9f3ff"), 8)
		Props.part(door, "ball", Vector3(0.35, 1.75, 0.36 * s), Vector3(0.95, 0.42, 0.10), Color("4f86b8"))
		Props.part(door, "box", Vector3(-0.18, 1.75, 0.36 * s), Vector3(0.32, 0.32, 0.08), Color("4f86b8")).rotation.z = PI / 4
		Props.part(door, "ball", Vector3(0.62, 1.82, 0.41 * s), Vector3(0.10, 0.10, 0.05), Color.WHITE)


## Une grille d'alvéoles où coule le miel, et devant, deux gardiennes qui croisent leurs lances.
func _guards(door: Node3D, back: bool) -> void:
	var look := GRILLE.instantiate()
	look.name = "Grille"
	door.add_child(look)
	Toon.apply(look)
	Toon.outline(look)
	for k in 2:
		var bee := _bee(door, k, back)
		Props.pillar(bee, Vector3.ZERO, 0.62, 2.6)


func _bee(parent: Node3D, k: int, back := false) -> Node3D:
	var bee := Node3D.new()
	bee.name = "Gardienne%d" % k
	parent.add_child(bee)
	# L'une un pas devant l'autre : les lances se croisent sans se toucher.
	bee.position = POST * Vector3(1.0 if k else -1.0, 1, 1) + Vector3(0, 0, -0.42 * k)
	if back:
		bee.position *= Vector3(-1, 1, -1)
		bee.rotation.y = PI
	var look: Node3D = BEES[1 - k].instantiate()
	bee.add_child(look)
	look.scale = Vector3.ONE * BIG
	Toon.apply(look)
	Toon.melt(look)
	Toon.as_character(look)
	Toon.outline(look)
	var shadow := Toon.blob_shadow(1.7)
	bee.add_child(shadow)
	shadow.position.y = 0.04
	bee.set_meta("tete", look.find_child("Tete", true, false))
	bee.set_meta("bras", look.find_child("Bras", true, false))
	bee.add_to_group("gardes")
	return bee


## Elle s'assoit, ferme les yeux et pose sa lance.
func _doze(bee: Node3D) -> void:
	bee.set_meta("dort", true)
	var look: Node3D = bee.get_child(0)
	look.position.y = -0.52
	look.rotation.x = 0.10
	bee.get_meta("bras").hide()
	var drawn := look.find_child("Visage", true, false) as MeshInstance3D
	var shut: ShaderMaterial = drawn.get_active_material(0).duplicate()
	shut.set_shader_parameter("uv_offset", Vector3(Scarab.FACES.find("blink") / float(Scarab.FACES.size()), 0, 0))
	drawn.set_surface_override_material(0, shut)


## Où l'une et l'autre s'endorment : dehors, au bord du chemin, entre l'arche et les rochers.
func _bed(post: Node3D, k: int) -> Vector3:
	var at := post.to_global(Vector3(2.5 if k else -2.5, 0, -2.9))
	var h: Variant = world.ground_height(at.x, at.z)
	return Vector3(at.x, h if h != null else at.y, at.z)


## Ce qui reste d'une porte ouverte : les gardiennes qui ronflent à côté.
func _remains(i: int) -> void:
	var post := _spots[i].get_parent() as Node3D
	if post.has_node("Reste") or int(Pays.GATES[i].z) - 1 != Pays.RUCHE:
		return
	var beds := Node3D.new()
	beds.name = "Reste"
	post.add_child(beds)
	for k in 2:
		var bee := _bee(beds, k)
		bee.global_position = _bed(post, k)
		bee.rotation.y = 0.5 * (1.0 if k else -1.0)
		_doze(bee)
		Props.pillar(bee, Vector3.ZERO, 0.6, 1.6)


## Une barrière rouge et blanche, levée à la main, et l'écriteau que la taupe a accroché toute seule : à l'envers.
func _toll(door: Node3D) -> void:
	var red := Color("d8433a")
	var white := Color("fff4e0")
	var iron := Color("55505c")
	var side := WIDE / 2 + 0.12
	var stand := Node3D.new()
	stand.name = "Poteaux"
	door.add_child(stand)
	for s: float in [-1.0, 1.0]:
		var foot := Vector3(side * s, 0, TOLL)
		Props.part(stand, "box", foot + Vector3(0, 0.06, 0), Vector3(0.52, 0.20, 0.46), iron)
		Props.part(stand, "box", foot + Vector3(0, 0.55, 0), Vector3(0.26, 0.86, 0.24), red if s < 0 else iron)
		Props.part(stand, "box", foot + Vector3(0, 0.99, 0), Vector3(0.32, 0.08, 0.30), white)
	# La fourche où la barre se pose.
	for z: float in [-0.10, 0.10]:
		Props.part(stand, "box", Vector3(side, 1.12, TOLL + z), Vector3(0.12, 0.26, 0.05), iron)
	Props.inked(stand)
	var arm := Node3D.new()
	arm.name = "Barre"
	door.add_child(arm)
	arm.position = Vector3(-side, 1.13, TOLL)
	var long := side * 2.0 + 0.20
	for k in 9:
		var bit := Props.part(arm, "drum", Vector3(long * (k + 0.5) / 9.0, 0, 0), Vector3(0.13, long / 9.0, 0.13), white if k % 2 else red)
		bit.rotation.z = PI / 2
	Props.part(arm, "ball", Vector3(long, 0, 0), Vector3.ONE * 0.17, red)
	Props.part(arm, "box", Vector3(-0.32, 0, 0), Vector3(0.40, 0.30, 0.22), iron)
	Props.part(arm, "drum", Vector3.ZERO, Vector3(0.24, 0.30, 0.24), iron).rotation.x = PI / 2
	# L'écriteau pend à la barre par deux ficelles.
	var mid := long * 0.60
	for s: float in [-1.0, 1.0]:
		Props.part(arm, "box", Vector3(mid + 0.52 * s, -0.15, 0), Vector3(0.025, 0.22, 0.025), Color("e9d2a0"))
	var wood := Color("c78d55")
	Props.part(arm, "box", Vector3(mid, -0.45, 0), Vector3(1.42, 0.42, 0.07), wood)
	Props.inked(arm)
	for s: float in [-1.0, 1.0]:
		var word := Props.label(arm, "Casque obligatoire", Vector3(mid, -0.45, 0.045 * s), 0.21, Color("4a2c20"))
		word.rotation = Vector3(0, 0.0 if s > 0 else PI, PI)
		word.double_sided = false
		word.outline_size = 0


# --- Quand ça s'ouvre ----------------------------------------------------------------------

func _open(door: Node3D, i: int) -> void:
	var zone: int = door.get_meta("zone")
	for body in door.find_children("*", "StaticBody3D", true, false):
		body.queue_free()
	var go := door.create_tween().set_parallel()
	Music.sfx("knock", door)
	match zone:
		Pays.VOLCAN:
			# La clé vole jusqu'à son empreinte, du côté où l'on est ; la porte tremble, puis s'enfonce sous terre avec elle.
			var side := signf(door.to_local(world.player.global_position).z)
			var key := Node3D.new()
			door.add_child(key)
			Tresors.put(key, "cle_scarabees")
			key.scale = Vector3.ONE * KEY
			key.rotation.y = PI if side > 0.0 else 0.0
			key.position = Vector3(0, PRINT.y - 0.5, side * (PRINT.z + 1.7))
			go.tween_property(key, "position", Vector3(0, PRINT.y, side * PRINT.z), TURN * 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			go.tween_callback(func():
				Music.sfx("anvil", door)
				Torch.burst(door, Vector3(0, PRINT.y, side * (PRINT.z + 0.2)), 40, 5.0, 0.10)).set_delay(TURN * 0.6)
			go.tween_method(func(t: float): door.position.x = 0.035 * sin(t * 70.0), 0.0, 1.0, TIME).set_delay(TURN * 0.75)
			go.tween_property(door, "position:y", -4.9, TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN).set_delay(TURN)
		Pays.RUCHE:
			# Le souffle de givre les endort debout ; elles s'écartent, et la grille s'enfonce avec son miel.
			for k in 2:
				var bee: Node3D = door.get_node("Gardienne%d" % k)
				go.tween_property(bee, "global_position", _bed(door.get_parent(), k), TIME).set_trans(Tween.TRANS_SINE)
				go.tween_property(bee, "rotation:z", 0.12 * signf(bee.position.x), TIME).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			go.tween_property(door.get_node("Grille"), "position:y", -4.9, TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN).set_delay(TIME * 0.35)
		Pays.MINE:
			# Elle lève la barre d'une main, sans regarder. La barre rebondit.
			var arm: Node3D = door.get_node("Barre")
			go.tween_property(arm, "rotation:z", deg_to_rad(82.0), TIME).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			go.tween_property(door, "position:y", -5.6, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN).set_delay(TIME + 1.4)
		_:
			# La glace fond.
			go.tween_property(door, "position:y", -HIGH - 0.6, TIME * 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	go.chain().tween_callback(func():
		door.queue_free()
		if _shut[i] == 0:
			_remains(i))
