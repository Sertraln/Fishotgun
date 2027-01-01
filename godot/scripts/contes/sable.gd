class_name Sable
extends Conte
## Le Désert : « la valise de Romarin ». Beaucoup de lapins sont passés par ici, aucun n'est revenu, et toutes leurs
## cartes sont de la même patte. Puis un foulard, le plus gros piment du monde, et l'Anguille Tandoori.

const WELL := Vector2(-122, 146)
const BAG := Vector2(-118.4, 153.2)
const LOST := Vector2(-216.0, 201.4)
const TRAIL := [Vector2(-130, 156), Vector2(-146, 176), Vector2(-172, 184), Vector2(-196, 192), Vector2(-214, 200)]
const NAMES := ["Celle de Laurier", "Celle d'Origan", "Celle de Basilic", "Celle de Gibelotte"]
## Le piment : de derrière la tour au bout du ponton.
const ROAD := [Vector2(-125, 165), Vector2(-126.5, 180), Vector2(-124.6, 196), Vector2(-123.6, 204), Vector2(-123.8, 215)]

var _case: Node3D
var _chili: Node3D
var _cups: Node3D
var _rolled := 0.0
var _long := 0.0
var _pairs := 0
var _itch := {}


func _build() -> void:
	resident("scorpionniere", "Scorpionnière", Vector2(-126.2, 150.4), Vector2(-121, 149.5))
	resident("scorpoete", "Scorpoète", Vector2(-119.0, 142.4), Vector2(-122.6, 149.6))
	resident("scorpiment", "Scorpiment", Vector2(-129.4, 142.6), Vector2(-124, 146))
	resident("romarin", "Romarin", BAG, Vector2(-121, 148))
	_case = stand(BAG + Vector2(1.3, 0.3), 0.5)
	suitcase(_case)
	_cups = stand(LOST + Vector2(1.2, -1.6), 0.3)
	Props.part(_cups, "box", Vector3(0, 0.34, 0), Vector3(1.0, 0.08, 0.6), Color("a8713f"))
	for x: float in [-0.4, 0.4]:
		Props.part(_cups, "box", Vector3(x, 0.17, 0), Vector3(0.09, 0.34, 0.5), Color("8a5a38"))
	for x: float in [-0.22, 0.22]:
		Props.turned(_cups, [Vector2(0.0, 0.0), Vector2(0.08, 0.0), Vector2(0.12, 0.17), Vector2(0.10, 0.17), Vector2(0.09, 0.13), Vector2(0, 0.13)], Vector3(x, 0.38, 0), Color("fff4d8") if x < 0.0 else Color("7fb2e6"), 14)
	Props.inked(_cups)
	only(_cups, func(): return step() >= 3)
	only(_steps(false), func(): return step() == 1 or beaten(key))
	only(_steps(true), func(): return beaten(key))
	only(_cards(), func(): return beaten(key))
	spot("Machine", ground(LOST, 1.0), "Examiner la machine à billets", 3.6, _machine, func(): return step() == 1)
	_pepper()
	spot("Ponton", ground(ROAD[-1], 1.2) , "Regarder l'eau tourner", 4.2, duel, func(): return step() >= 5 and not beaten(key))


func ground(at_: Vector2, up := 0.0) -> Vector3:
	var h: Variant = world.ground_height(at_.x, at_.y, 400.0, true)
	return Vector3(at_.x, (h if h != null else 0.0) + up, at_.y)


static func suitcase(root: Node3D) -> void:
	var skin := Color("c0583c")
	Props.part(root, "box", Vector3(0, 0.40, 0), Vector3(1.15, 0.74, 0.42), skin)
	for s: float in [-1.0, 1.0]:
		Props.part(root, "box", Vector3(0.36 * s, 0.40, 0), Vector3(0.11, 0.78, 0.46), Color("7a3a2a"))
		for y: float in [0.06, 0.74]:
			Props.part(root, "ball", Vector3(0.54 * s, y, 0), Vector3(0.2, 0.2, 0.47), Color("e8b848"))
	Props.root(root, [Vector3(-0.16, 0.76, 0), Vector3(-0.13, 0.90, 0), Vector3(0.13, 0.90, 0), Vector3(0.16, 0.76, 0)], 0.06, 0.06, Color("7a3a2a"))
	# Des autocollants de vacances.
	Props.part(root, "drum", Vector3(-0.10, 0.48, -0.22), Vector3(0.28, 0.02, 0.28), Color("ffd257")).rotation.x = PI / 2
	Props.part(root, "box", Vector3(0.12, 0.27, -0.22), Vector3(0.26, 0.18, 0.02), Color("7fc8e8")).rotation.z = 0.2
	Props.inked(root)


## Des milliers d'empreintes, toutes vers l'arrêt. « back » : la seule ligne qui en revient, la nôtre.
func _steps(back: bool) -> Node3D:
	var made := MultiMeshInstance3D.new()
	add_child(made)
	var print_ := SphereMesh.new()
	print_.radius = 0.5
	print_.height = 1.0
	print_.radial_segments = 8
	print_.rings = 4
	print_.material = Props.material(Color("9c5a34") if not back else Color("7a3f2a"))
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var poses: Array[Transform3D] = []
	var dice := RandomNumberGenerator.new()
	dice.seed = 4318
	for lane in (1 if back else 5):
		var aside := 2.6 if back else -1.6 + 0.8 * lane
		for i in TRAIL.size() - 1:
			var way: Vector2 = (TRAIL[i + 1] - TRAIL[i]).normalized()
			var along := dice.randf() * 0.8
			while along < TRAIL[i].distance_to(TRAIL[i + 1]):
				for s: float in [-1.0, 1.0]:
					var q: Vector2 = TRAIL[i] + way * along + way.orthogonal() * (aside + 0.17 * s + 0.35 * sin(along * 0.5 + lane))
					var h: Variant = world.ground_height(q.x, q.y)
					if h != null:
						poses.append(Transform3D(Basis(Vector3.UP, -way.angle() + PI / 2).scaled_local(Vector3(0.17, 0.045, 0.40)), Vector3(q.x, h + 0.01, q.y)))
				along += 1.15
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.mesh = print_
	all.instance_count = poses.size()
	for i in poses.size():
		all.set_instance_transform(i, poses[i])
	made.multimesh = all
	return made


## Après : les cartes pendues à la corde, à l'envers, d'un lampadaire à l'autre.
func _cards() -> Node3D:
	var made := Node3D.new()
	add_child(made)
	for rope: Array in [[Vector2(-128.6, 146), Vector2(-113.4, 138.6)], [Vector2(-128.6, 146), Vector2(-115.2, 149)]]:
		var from := ground(rope[0], 2.7)
		var to := ground(rope[1], 2.7)
		var line := PackedVector3Array()
		for i in 13:
			var t := i / 12.0
			line.append(from.lerp(to, t) + Vector3.DOWN * 0.75 * sin(t * PI))
		Props.root(made, line, 0.035, 0.035, Color("e9d2a0"))
		var yaw := atan2(-(to - from).z, (to - from).x)
		for i in 22:
			var t := (i + 1) / 23.0
			var card := Props.part(made, "box", from.lerp(to, t) + Vector3.DOWN * (0.75 * sin(t * PI) + 0.20), Vector3(0.44, 0.30, 0.02), [Color("fff4d8"), Color("f2e2bd"), Color("fdf8ea")][i % 3])
			card.rotation = Vector3(0.12 * sin(i * 2.1), yaw, 0.10 * sin(i * 3.7))
	Props.batch(made)
	return made


# --- Le piment --------------------------------------------------------------------------------

func _pepper() -> void:
	for i in ROAD.size() - 1:
		_long += ROAD[i].distance_to(ROAD[i + 1])
	_chili = Node3D.new()
	_chili.name = "Piment"
	world.add_child(_chili)
	var red := Color("d8321f")
	var roll := Node3D.new()
	roll.name = "Tour"
	_chili.add_child(roll)
	var body := PackedVector3Array()
	for i in 9:
		body.append(Vector3(-1.7 + 0.42 * i, 0.05 * sin(i * 0.8), 0.10 * sin(i * 0.5)))
	Props.root(roll, body, 1.75, 0.30, red)
	Props.part(roll, "ball", Vector3(-1.55, 0, 0), Vector3(1.75, 1.72, 1.72), red)
	Props.part(roll, "ball", Vector3(-2.15, 0, 0), Vector3(0.7, 1.15, 1.15), Color("5a9a3e"))
	Props.root(roll, [Vector3(-2.3, 0, 0), Vector3(-2.8, 0.15, 0.1), Vector3(-3.1, 0.5, 0.1)], 0.30, 0.18, Color("4a8234"))
	Props.part(roll, "ball", Vector3(-1.2, 0.72, 0.25), Vector3(1.3, 0.22, 0.34), Color("ff8a6a"))
	Props.inked(roll)
	only(_chili, func(): return step() == 4)
	_set_chili()


func _set_chili() -> void:
	var left := _rolled
	for i in ROAD.size() - 1:
		var bit: float = ROAD[i].distance_to(ROAD[i + 1])
		if left <= bit or i == ROAD.size() - 2:
			var q: Vector2 = ROAD[i].lerp(ROAD[i + 1], clampf(left / bit, 0.0, 1.0))
			_chili.global_position = ground(q, 0.86)
			var way: Vector2 = ROAD[i + 1] - ROAD[i]
			# Couché en travers du chemin : il roule sur son ventre.
			_chili.rotation.y = -way.angle() + PI / 2
			break
		left -= bit
	(_chili.get_node("Tour") as Node3D).rotation.x = _rolled / 0.86


## Il avance quand quelqu'un pousse derrière ; à deux, deux fois plus vite.
func _process(delta: float) -> void:
	if step() == 4 and world.player and not world.travelling:
		var ahead := _chili.global_basis.z
		var push := 0
		for one: CharacterBody3D in world.players:
			var off := _chili.global_position - one.global_position
			if (off * Vector3(1, 0, 1)).length() < 2.5 and absf(off.y) < 2.2 and Vector2(one.velocity.x, one.velocity.z).length() > 1.0 and off.normalized().dot(one.velocity.normalized()) > 0.35:
				push += 1
		if push:
			_rolled += delta * 3.2 * mini(push, 3)
			_set_chili()
		# Hors de la poussée : si le jeu est occupé à l'arrivée, on réessaie à l'image d'après, même sans personne derrière.
		if _rolled >= _long:
			_act(_plouf)
	_sneeze(delta)


func _plouf() -> void:
	var from := _chili.global_position
	var to := Vector3(from.x, world.water_level(-124, 222), from.z + 6.0)
	var fall := create_tween()
	fall.tween_method(func(t: float):
		_chili.global_position = from.lerp(to, t) + Vector3.UP * 1.6 * sin(t * PI)
		(_chili.get_node("Tour") as Node3D).rotation.x += 0.12, 0.0, 1.0, 0.8)
	await fall.finished
	Splash.burst(world, to, 2.6)
	Music.sfx("splash")
	Music.sfx("rumble")
	_chili.hide()
	await wait(0.6)
	await play("desert.plouf")
	reach(5)


## Sans foulard, l'épice du Lac Paprika fait éternuer : un petit saut, et le pas s'arrête net.
func _sneeze(delta: float) -> void:
	if step() >= 4 or not Game.zone_open(Pays.DESERT):
		return
	for one: CharacterBody3D in world.players:
		var near: bool = Pays.LAKES[Pays.PAPRIKA][1].any(func(e): return (Vector2(one.global_position.x - e.x, one.global_position.z - e.y) / Vector2(e.z + 7.0, e.w + 7.0)).length() < 1.0)
		_itch[one.seat] = _itch.get(one.seat, 3.0) - (delta if near else 0.0)
		if near and _itch[one.seat] <= 0.0:
			_itch[one.seat] = randf_range(5.0, 9.0)
			if not (one.fishing or world.fishing or world.travelling or Dialogue.active):
				one.velocity = Vector3(0, 4.2, 0)
				Music.foley("souffle", -4.0, 1.6)
				world.hud.toast(Textes.one("desert.atchoum"), one.seat)


# --- Qui est là, et ce qu'il dit ----------------------------------------------------------------

func _arrange() -> void:
	var away := step() >= 3
	folk["Romarin"].place(true, LOST + Vector2(2.6, -2.8) if away else BAG, LOST + Vector2(6, -8) if away else Vector2(-121, 148))
	var at_: Vector3 = ground(LOST + Vector2(3.8, -3.2) if away else BAG + Vector2(1.3, 0.3))
	_case.global_position = at_


func _again(id: String, words := {}) -> void:
	var line := Textes._fill(Textes.any(id), words)
	await _speak(line.get_slice(" | ", 0), [line.get_slice(" | ", 1)])


## « un », « deux »… : autant de lapins qu'il y a de joueurs.
func _many() -> Dictionary:
	return {"combien": ["un", "deux", "trois", "quatre"][clampi(maxi(Party.size(), Net.team.size()), 1, 4) - 1]}


func _after() -> void:
	note("retour")
	await play("desert.apres_corde", _many())


func talk(who: Habitant) -> void:
	match who.title:
		"Romarin":
			await _again("desert.romarin_apres") if step() >= 3 else await play("desert.romarin_attend" if noted("romarin") else "desert.romarin")
			if not noted("romarin"):
				note("romarin")
		"Scorpionnière": await _counter()
		"Scorpoète": await _poet()
		_: await _spicer()


func _counter() -> void:
	if step() == 0:
		await play("desert.arrivee")
		await play("desert.romarin")
		if not noted("romarin"):
			note("romarin")
		await play("desert.demande")
		reach(1)
	elif step() == 1:
		await play("desert.traces")
	elif step() == 2:
		await _compare()
	elif not beaten(key):
		await _again("desert.traces") if step() == 1 else await play("desert.teinture" if step() == 3 else "desert.piment_rappel" if step() == 4 else "desert.pret")
	elif not noted("retour"):
		note("retour")
		await play("desert.apres_corde", _many())
	else:
		await _again("desert.apres", _many())


func _poet() -> void:
	if step() == 2:
		await _compare()
	elif beaten(key):
		await _again("desert.scorpoete_apres")
	elif step() == 0:
		await _counter()
	else:
		await play("desert.traces" if step() == 1 else "desert.teinture" if step() == 3 else "desert.piment_rappel" if step() == 4 else "desert.pret")


func _spicer() -> void:
	match step():
		0: await _counter()
		1: await play("desert.traces")
		2: await _compare()
		3:
			if found(key) < 3:
				await play("desert.teinture")
				return
			await hand("foulard")
			await play("desert.foulard")
			reach(4)
		4: await play("desert.piment_rappel")
		_:
			await play("desert.scorpiment_apres" if beaten(key) else "desert.pret")


func _machine() -> void:
	while true:
		match await ask("", "desert.machine"):
			0:
				Music.sfx("coins")
				await play("desert.aller")
			1:
				await wait(0.8)
				await play("desert.retour")
			2:
				Music.sfx("lever")
				await play("desert.trappe")
				reach(2)
				return
			_: return


## Deux cartes, n'importe lesquelles : c'est toujours la même patte. Et Romarin regarde enfin la sienne.
func _compare() -> void:
	if not noted("preuve"):
		await play("desert.preuve")
		note("preuve")
	while _pairs < 2:
		var one := await ask("Scorpoète", "desert.cartes")
		if one < 0:
			return
		var left := NAMES.duplicate()
		left.remove_at(one)
		var two := await ask("Scorpoète", "desert.cartes_2", {"a": left[0], "b": left[1], "c": left[2]})
		if two < 0:
			return
		await play("desert.meme" if _pairs == 0 else "desert.toujours", {"a": NAMES[one], "b": left[two]})
		_pairs += 1
		if _pairs == 1:
			await play("desert.encore")
	await play("desert.microbe")
	await _bus()
	await play("desert.tempete")
	reach(3)


## Le bus du soir : deux phares dans le noir, une porte ouverte, et personne ne monte.
func _bus() -> void:
	var bus := Node3D.new()
	add_child(bus)
	var hour: float = Game.time_of_day
	await fade(func():
		Game.time_of_day = 20.6
		bus.global_position = ground(LOST + Vector2(9.5, -8.5))
		bus.rotation.y = Props.toward(LOST + Vector2(9.5, -8.5), LOST)
		Props.part(bus, "box", Vector3(0, 1.8, 3.0), Vector3(2.7, 2.9, 6.2), Color("2a2436"))
		Props.part(bus, "box", Vector3(0, 2.2, -0.08), Vector3(2.3, 1.1, 0.1), Color("0c0a12"))
		for s: float in [-1.0, 1.0]:
			Props.part(bus, "ball", Vector3(0.85 * s, 0.95, -0.12), Vector3(0.5, 0.5, 0.2), Color("fff2b0"), true)
			Props.lamp(bus, Vector3(0.85 * s, 0.95, -1.6), Color("fff0b0"), 9.0, 1.6)
		world.player.arrive(ground(LOST + Vector2(4.6, -1.0), 0.1), bus.global_position)
		for one: String in ["Romarin", "Scorpoète", "Scorpionnière"]:
			folk[one].place(true, LOST + Vector2(2.6, -2.8) + Vector2(1.6, 1.4) * ["Romarin", "Scorpoète", "Scorpionnière"].find(one), LOST + Vector2(9.5, -8.5)))
	Music.sfx("bus")
	await play("desert.bus")
	await fade(func():
		bus.queue_free()
		Game.time_of_day = hour
		folk["Scorpoète"].place(true, Vector2(-119.0, 142.4), Vector2(-122.6, 149.6))
		folk["Scorpionnière"].place(true, Vector2(-126.2, 150.4), Vector2(-121, 149.5))
		world.player.arrive(ground(Vector2(-123.6, 149.6), 0.1), ground(Vector2(-129.4, 142.6))))


func _landed(_id: String, lake: int) -> void:
	if step() != 3:
		return
	if lake == Pays.CURCUMA:
		note("jaune2" if noted("jaune") else "jaune")
	elif lake == Pays.PAPRIKA:
		note("rouge")
