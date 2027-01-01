class_name Pingouville
extends Conte
## La Banquise : « la caisse en trop ». Un trait violet coupe le village ; l'enquête à l'entrepôt ; trois poissons ont
## mangé l'étiquette ; l'aveu du gouverneur ; le phare et ses deux miroirs ; puis le Grand Surgelé.

const HALL := Vector2(-59.6, -99.4)
const DEPOT := Vector2(146.5, -161.5)
## Le trait : d'un bout à l'autre de la place.
const LINE := [Vector2(-72.0, -95.5), Vector2(-46.5, -98.5)]
const CRATE := Vector2(148.6, -160.0)
const VIOLET := Color("7a4fc0")
## La lampe du phare, les deux miroirs, et le drapeau de Papa, sur la glace.
const LAMP := Vector2(47.0, -190.4)
const MIRRORS := [Vector2(27.0, -172.0), Vector2(6.0, -128.0)]
const FLAG := Vector2(-4, -96)
const COATS := Vector2(-55.8, -97.6)

var _frozen: Node3D
var _rack_ice: Node3D
var _mirrors: Array[Node3D] = []
## Vers où regarde chaque miroir, par huitième de tour ; 0 : vers le suivant.
var _turned := [3, 5]
var _beams: Array[Node3D] = []
var _hole: Node3D


func _build() -> void:
	resident("pingouverneur", "Pingouverneur", HALL, Vector2(-52, -97.5))
	resident("pingouaille", "Pingouaille", DEPOT, Vector2(142, -166))
	resident("pinglagla", "Pinglagla", Vector2(151.4, -163.6), Vector2(146, -168))
	resident("pingrincheux", "Pingrincheux", Vector2(143.6, -165.8), Vector2(149, -168))
	resident("portemanteau", "Le portemanteau", COATS, Vector2(-50, -101))
	_frozen = ice(folk["Pinglagla"], Vector3(1.7, 2.5, 1.6))
	_rack_ice = ice(folk["Le portemanteau"], Vector3(1.9, 2.8, 1.7))
	# Deux voisins pris en plein bonjour, un de chaque côté du trait.
	for one: Array in [["pinglagla", Vector2(-67.4, -91.6), Vector2(-66, -100), "Un voisin"], ["pingouaille", Vector2(-52.6, -103.4), Vector2(-54, -95), "Une voisine"]]:
		var shy := Habitant.give(self, one[0], one[3], one[1], one[2], 0.9)
		shy.get_node("Talk").queue_free()
		shy.get_node("Attention").queue_free()
		only(ice(shy, Vector3(1.6, 2.3, 1.5)), func(): return not beaten(key))
	_line()
	only(_crate(CRATE, false), func(): return step() < 4)
	only(_crate(LINE[0].lerp(LINE[1], 0.42), true), func(): return step() >= 4 and not beaten(key))
	_lighthouse()
	refresh_beam()


## Un bloc de glace autour de quelqu'un. On le voit au travers.
static func ice(around: Node3D, size: Vector3) -> Node3D:
	var made := Node3D.new()
	around.add_child(made)
	# Le verre du jeu, qui suit la courbure du monde : de loin, un matériau ordinaire flotterait dans le ciel.
	var cold := ShaderMaterial.new()
	cold.shader = preload("res://shaders/bocal.gdshader")
	cold.set_shader_parameter("tint", Color(0.70, 0.90, 1.0))
	cold.set_shader_parameter("body", 0.34)
	for i in 4:
		var block := MeshInstance3D.new()
		var form := CylinderMesh.new()
		form.radial_segments = 6
		form.rings = 0
		form.top_radius = 0.5 - 0.10 * (i % 2)
		form.bottom_radius = 0.58
		form.height = 1.0
		block.mesh = form
		block.material_override = cold
		block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		made.add_child(block)
		block.scale = size * [Vector3(1, 1, 1), Vector3(0.62, 0.50, 0.7), Vector3(0.55, 0.36, 0.6), Vector3(0.45, 0.62, 0.5)][i]
		block.position = [Vector3(0, size.y * 0.5, 0), Vector3(size.x * 0.42, size.y * 0.24, 0.1), Vector3(-size.x * 0.45, size.y * 0.17, -0.2), Vector3(-0.1, size.y * 0.30, size.z * 0.42)][i]
		block.rotation = Vector3(0.06 * i, 0.7 * i, 0.07 * (i % 3 - 1))
	for i in 6:
		Props.part(made, "ball", Vector3(cos(i * 1.05) * size.x * 0.55, 0.05, sin(i * 1.05) * size.z * 0.55), Vector3(0.7, 0.3, 0.6), Color.WHITE)
	Props.batch(made)
	return made


func _line() -> void:
	var paint := Node3D.new()
	add_child(paint)
	var rest := Node3D.new()
	add_child(rest)
	var long: float = LINE[0].distance_to(LINE[1])
	var way: Vector2 = (LINE[1] - LINE[0]) / long
	var i := 0
	var along := 0.0
	while along < long:
		var q: Vector2 = LINE[0] + way * along + way.orthogonal() * 0.10 * sin(along * 0.9)
		var h: Variant = world.ground_height(q.x, q.y)
		if h != null:
			# Le bout que le village a gardé, à la fin.
			var bit := Props.part(rest if along > long * 0.66 and along < long * 0.72 else paint, "box", Vector3(q.x, h + 0.03, q.y), Vector3(0.66, 0.06, 0.34 + 0.05 * sin(i * 2.4)), VIOLET)
			bit.rotation.y = -way.angle() + 0.05 * sin(i * 1.7)
		along += 0.62
		i += 1
	Props.batch(paint)
	Props.batch(rest)
	only(paint, func(): return step() < 4)


## La treizième caisse : fermée, puis ouverte sur le trait, l'écharpe qui dépasse.
func _crate(at_: Vector2, open: bool) -> Node3D:
	var made := stand(at_, 0.4)
	crate(made, open)
	Props.solid(made, Vector3(0, 0.5, 0), Vector3(1.3, 1.0, 1.0))
	return made


static func crate(made: Node3D, open: bool) -> void:
	var dark := VIOLET.darkened(0.3)
	Props.part(made, "box", Vector3(0, 0.06, 0), Vector3(1.3, 0.12, 1.0), dark)
	for s: float in [-1.0, 1.0]:
		for k in 3:
			Props.part(made, "box", Vector3(0, 0.24 + 0.27 * k, 0.47 * s), Vector3(1.3, 0.24, 0.07), VIOLET.lightened(0.08 * (k % 2)))
			Props.part(made, "box", Vector3(0.62 * s, 0.24 + 0.27 * k, 0), Vector3(0.07, 0.24, 0.9), VIOLET.lightened(0.08 * ((k + 1) % 2)))
		for x: float in [-1.0, 1.0]:
			Props.part(made, "box", Vector3(0.60 * x, 0.48, 0.49 * s), Vector3(0.13, 0.98, 0.09), dark)
	# Un cachet violet sur la face : un T que personne ne remarque.
	Props.part(made, "drum", Vector3(0, 0.50, -0.52), Vector3(0.44, 0.03, 0.44), Color("e9d9ff")).rotation.x = PI / 2
	Props.part(made, "box", Vector3(0, 0.59, -0.54), Vector3(0.24, 0.06, 0.02), dark)
	Props.part(made, "box", Vector3(0, 0.48, -0.54), Vector3(0.06, 0.20, 0.02), dark)
	if open:
		var lid := Props.part(made, "box", Vector3(0.95, 0.42, 0.1), Vector3(0.08, 1.0, 1.0), VIOLET)
		lid.rotation.z = -0.35
		var wool := Node3D.new()
		wool.name = "Laine"
		made.add_child(wool)
		wool.position = Vector3(-0.1, 0.92, -0.25)
		wool.scale = Vector3.ONE * 0.8
		Tresors.put(wool, "demi_echarpe")
	else:
		for k in 3:
			Props.part(made, "box", Vector3(0, 0.99, -0.33 + 0.33 * k), Vector3(1.36, 0.08, 0.30), VIOLET.lightened(0.06 * k))
		for k in 4:
			Props.part(made, "ball", Vector3(-0.5 + 0.34 * k, 1.0, 0.40 * (1 if k % 2 else -1)), Vector3(0.5, 0.18, 0.3), Color.WHITE)
	Props.inked(made, ["Laine"])


# --- Le phare --------------------------------------------------------------------------------

func _lighthouse() -> void:
	spot("Phare", ground(LAMP, 1.0), "Allumer la lampe du phare", 3.6, _light, func(): return step() == 4 and not noted("lampe"))
	for i in MIRRORS.size():
		var post := stand(MIRRORS[i])
		var iron := Color("5a6a86")
		Props.part(post, "drum", Vector3(0, 0.75, 0), Vector3(0.22, 1.5, 0.22), iron)
		Props.part(post, "drum", Vector3(0, 0.08, 0), Vector3(1.1, 0.16, 1.1), iron.darkened(0.2))
		var dish := Node3D.new()
		dish.name = "Miroir"
		post.add_child(dish)
		dish.position.y = 2.1
		Props.part(dish, "drum", Vector3.ZERO, Vector3(1.7, 0.16, 1.7), Color("e8a63c")).rotation.x = PI / 2
		Props.part(dish, "drum", Vector3(0, 0, -0.08), Vector3(1.46, 0.06, 1.46), Color("dff4ff"), true).rotation.x = PI / 2
		Props.part(dish, "ball", Vector3(-0.3, 0.3, -0.12), Vector3(0.4, 0.22, 0.03), Color.WHITE, true).rotation.z = 0.7
		Props.inked(dish)
		Props.inked(post, ["Miroir"])
		Props.pillar(post, Vector3.ZERO, 0.5, 2.6)
		_mirrors.append(dish)
		spot("Miroir%d" % (i + 1), ground(MIRRORS[i], 1.0), "Tourner le miroir", 3.0, _turn.bind(i), func(): return step() == 4 and noted("lampe"))
	for i in 3:
		var beam := Props.part(self, "box", Vector3.ZERO, Vector3(0.34, 0.34, 1.0), Color("ffe48a"), true)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beams.append(beam)
	# Le petit drapeau de Papa : un bout de tissu à carreaux, et la date effacée.
	var flag := stand(FLAG)
	flag.position.y = maxf(flag.position.y, world.water_level(FLAG.x, FLAG.y) + 0.25)
	Props.part(flag, "drum", Vector3(0, 0.8, 0), Vector3(0.07, 1.6, 0.07), Color("8a5a38"))
	for k in 6:
		Props.part(flag, "box", Vector3(0.16 + 0.24 * (k % 3), 1.45 - 0.22 * floorf(k / 3.0), 0.0), Vector3(0.24, 0.22, 0.03), Color("e5534b") if k % 2 else Color("fff4d8"))
	Props.inked(flag)
	_hole = Node3D.new()
	add_child(_hole)
	_hole.global_position = flag.global_position + Vector3(1.6, -0.12, 1.2)
	Props.part(_hole, "drum", Vector3.ZERO, Vector3(3.6, 0.10, 3.2), Color("123a5e"), true)
	for i in 11:
		var a := i * TAU / 11.0
		Props.part(_hole, "ball", Vector3(1.75 * cos(a), 0.08, 1.55 * sin(a)), Vector3(0.9, 0.34, 0.8), Color("e4f6ff"))
	Props.batch(_hole)
	only(_hole, func(): return step() >= 5)
	spot("Trou", _hole.global_position + Vector3.UP * 0.6, "Regarder dans le trou", 4.2, duel, func(): return step() >= 5 and not beaten(key))


func ground(at_: Vector2, up := 0.0) -> Vector3:
	var h: Variant = world.ground_height(at_.x, at_.y)
	return Vector3(at_.x, (h if h != null else 0.0) + up, at_.y)


func _light() -> void:
	note("lampe")
	Music.sfx("catch")
	refresh_beam()
	await play("glace.lampe")


func _turn(i: int) -> void:
	_turned[i] = (_turned[i] + 1) % 8
	Music.sfx("knock")
	refresh_beam()
	await wait(0.25)
	if _turned == [0, 0]:
		reach(5)
		refresh_beam()
		Music.sfx("catch")
		await play("glace.miroirs")


## Le trait de lumière : de la lampe au premier miroir, puis de miroir en miroir tant qu'ils sont bien tournés.
func refresh_beam() -> void:
	var lit: bool = step() >= 4 and noted("lampe") and not beaten(key)
	var stops: Array[Vector3] = [ground(LAMP, 8.5), _mirrors[0].global_position, _mirrors[1].global_position, ground(FLAG, 1.2)]
	var on := lit
	for i in 3:
		var from := stops[i]
		var to := stops[i + 1]
		var good: bool = i == 0 or step() >= 5 or _turned[i - 1] == 0
		if i > 0:
			var way := (to - from) * Vector3(1, 0, 1)
			var turn: float = (0 if step() >= 5 else _turned[i - 1]) * TAU / 8.0
			way = way.rotated(Vector3.UP, turn)
			_mirrors[i - 1].rotation.y = atan2(-way.x, -way.z)
			if not good:
				to = from + way.normalized() * 14.0
		_beams[i].visible = on
		# Placé même éteint : l'horizon (horizon.gd) range chaque chose là où il la trouve en arrivant.
		_beams[i].look_at_from_position((from + to) / 2.0, to)
		_beams[i].scale.z = from.distance_to(to)
		on = on and good


# --- Qui est là, et ce qu'il dit --------------------------------------------------------------

func _arrange() -> void:
	var over := beaten(key)
	_frozen.visible = not noted("pinglagla")
	_rack_ice.visible = not over
	folk["Pinglagla"]._talking = false
	# Une fois l'enquête finie, tout le monde rentre au village.
	var home := step() >= 4
	folk["Pingouaille"].place(true, Vector2(-63.6, -93.4) if home else DEPOT, Vector2(-58, -98) if home else Vector2(142, -166))
	folk["Pinglagla"].place(true, Vector2(-53.4, -92.4) if home else Vector2(151.4, -163.6), Vector2(-58, -98) if home else Vector2(146, -168))
	folk["Pingrincheux"].place(true, Vector2(-55.6, -101.4) if home else Vector2(143.6, -165.8), Vector2(-52, -97) if home else Vector2(149, -168))
	folk["Pingouverneur"].place(true, Vector2(140.2, -163.0) if step() == 1 and not noted("gouverneur") else HALL, Vector2(146, -166) if step() == 1 and not noted("gouverneur") else Vector2(-52, -97.5))
	if not _beams.is_empty():
		refresh_beam()


func talk(who: Habitant) -> void:
	match who.title:
		"Pingouverneur": await _governor()
		"Pingrincheux": await _grump()
		"Pinglagla": await _shiver()
		"Le portemanteau": await _rack()
		_:
			if step() == 1 and not noted("pingouaille"):
				await play("glace.pingouaille")
				_witness("pingouaille")
			elif step() >= 4 and not beaten(key) and randf() < 0.6:
				await play("glace.portemanteau_gele")
			else:
				await _any("glace.manchot")


## Une des bulles au hasard, avec celui qui la dit.
func _any(id: String) -> void:
	var line := Textes.any(id)
	await _speak(line.get_slice(" | ", 0), [line.get_slice(" | ", 1)])


func _witness(who: String) -> void:
	note(who)
	if found(key) == 3:
		reach(2)


func _governor() -> void:
	match step():
		0:
			await play("glace.arrivee")
			reach(1)
		1:
			if noted("gouverneur"):
				await play("glace.enquete")
			else:
				await play("glace.gouverneur")
				_witness("gouverneur")
		2: await play("glace.voir_pingrincheux")
		3:
			if found(key) < 3:
				await play("glace.voir_etiquette")
			else:
				await _confess()
		4: await play("glace.phare_rappel")
		_:
			await play("glace.apres" if beaten(key) else "glace.pret")


func _shiver() -> void:
	if not noted("pinglagla"):
		if step() == 0:
			await play("glace.pinglagla_gele")
			return
		await play("glace.pinglagla_gele")
		Music.sfx("water")
		Splash.burst(world, folk["Pinglagla"].global_position + Vector3.UP, 0.8)
		_frozen.hide()
		note("pinglagla")
		await wait(0.5)
		await play("glace.pinglagla")
		if step() == 1 and found(key) == 3:
			reach(2)
	else:
		await _any("glace.pinglagla_apres")


func _grump() -> void:
	if step() == 2:
		await play("glace.carnet")
		var said := await ask("Pingrincheux", "glace.carnet")
		if said != 2:
			if said >= 0:
				await play("glace.mauvaise")
			return
		await play("glace.bonne")
		reach(3)
	elif step() == 3:
		await play("glace.etiquette")
	elif step() < 2:
		await play("glace.pingrincheux_avant")
	else:
		await _any("glace.pingrincheux_apres")


func _rack() -> void:
	if not beaten(key):
		await play("glace.portemanteau_gele")
	elif not noted("portemanteau"):
		note("portemanteau")
		await play("glace.portemanteau")
	else:
		await _any("glace.portemanteau_apres")


## L'aveu, la caisse ouverte sur le trait, le camion, et la clé du phare.
func _confess() -> void:
	await play("glace.mot")
	await play("glace.aveu")
	await fade(func():
		# Toute la place est là, de chaque côté du trait.
		folk["Pingrincheux"].place(true, Vector2(-55.6, -101.4), Vector2(-61, -97))
		folk["Pingouaille"].place(true, Vector2(-63.6, -93.4), Vector2(-61, -97)))
	await play("glace.ouverture")
	await hand("demi_echarpe")
	await play("glace.echarpe")
	var truck := [null]
	await fade(func(): truck[0] = _truck())
	await play("glace.camion")
	await fade(func(): truck[0].queue_free())
	await play("glace.cle_phare")
	await hand("cle_phare")
	reach(4)


## Le camion du client : tout violet, une vitre noire, et personne derrière.
func _truck() -> Node3D:
	var made := stand(Vector2(-50.4, -96.6), 0.5)
	Props.part(made, "box", Vector3(0, 1.75, 1.6), Vector3(2.4, 2.6, 4.0), VIOLET)
	Props.part(made, "box", Vector3(0, 1.25, -1.35), Vector3(2.3, 1.7, 1.7), VIOLET.darkened(0.15))
	Props.part(made, "box", Vector3(0, 1.62, -1.45), Vector3(2.36, 0.66, 1.58), Color("0c0a12"))
	for s: float in [-1.0, 1.0]:
		Props.part(made, "ball", Vector3(0.78 * s, 0.85, -2.2), Vector3(0.42, 0.42, 0.2), Color("fff2b0"), true)
		for z: float in [-1.4, 2.4]:
			Props.part(made, "drum", Vector3(1.12 * s, 0.48, z), Vector3(0.96, 0.34, 0.96), Color("241f2b")).rotation.z = PI / 2
	Props.inked(made, ["Laine"])
	return made


func _landed(_id: String, lake: int) -> void:
	if step() != 3 or lake != Pays.GLACONS or found(key) >= 3:
		return
	var bit: String = ["ter", "mi", "nus"][found(key)]
	note(bit)
	later(func(): await _speak("", Textes.lines("glace.morceau_" + bit)))
