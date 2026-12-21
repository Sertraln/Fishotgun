extends Node3D
## Petits décors du village : tables de pique-nique, feux de camp, cabanes de
## toilettes et nuages de lucioles qui n'apparaissent que la nuit.
## Tout est fait de formes simples (Props), donc soumis au monde en rouleau.

const WOOD := Color("a86b3c")
const WOOD_DARK := Color("7a4a2a")
const STONE := Color("8d8a86")

## Emplacements choisis à la main, recalés ensuite sur la terre ferme.
const TABLES := [Vector3(-19, 0, -14), Vector3(-38, 0, 6), Vector3(14, 0, 92), Vector3(60, 0, 8), Vector3(-112, 0, 44)]
const FIRES := [Vector3(-22, 0, 4), Vector3(-116, 0, -18), Vector3(64, 0, -8)]
const TOILETS := [Vector3(-33, 0, -18), Vector3(26, 0, 104)]
const FIREFLIES := [Vector3(-40, 0, -4), Vector3(-10, 0, 14), Vector3(8, 0, 70), Vector3(40, 0, 20), Vector3(-90, 0, 30), Vector3(-130, 0, -10), Vector3(75, 0, -20), Vector3(-60, 0, 60), Vector3(30, 0, -40), Vector3(-20, 0, 40)]

var world: Node3D
var _swarms: Array = []
var _clock := 0.0


func plant(w: Node3D) -> void:
	world = w
	name = "Decor"
	w.add_child(self)
	for p in TABLES:
		_table(_spot(p), randf() * TAU)
	# Avec ou sans poissons sur piques, au hasard ; il y a toujours au moins un feu de chaque sorte.
	var grills := [true, false]
	while grills.size() < FIRES.size():
		grills.append(randf() < 0.5)
	grills.shuffle()
	for i in FIRES.size():
		_campfire(_fire_spot(FIRES[i]), grills[i])
	for i in TOILETS.size():
		# Celles d'à côté de la boutique sont fermées ; dans l'autre, il y a quelqu'un.
		_toilet(_spot(TOILETS[i]), randf_range(-0.6, 0.6), i == 1)
	for p in FIREFLIES:
		_fireflies(_spot(p))


func _spot(p: Vector3) -> Vector3:
	return world._nearest_land(p)


## Endroit dégagé le plus proche pour un feu et ses souches : sol plat et sec tout autour,
## sans arbre, buisson, rocher, table ni arrêt de bus.
func _fire_spot(p: Vector3) -> Vector3:
	var taken: Array[Vector3] = []
	for t: Node3D in world.get_node("Trees").get_children():
		taken.append(t.global_position)
	for stop: Node3D in world.bus_stops:
		taken.append(stop.global_position)
	for table in TABLES:
		taken.append(_spot(table))
	for lot in ["Buissons", "Galets"]:
		var batch: MultiMesh = (world.get_node(lot) as MultiMeshInstance3D).multimesh
		for i in batch.instance_count:
			taken.append(batch.get_instance_transform(i).origin)
	for r in range(0, 30, 2):
		var steps: int = maxi(1, r * 3)
		for i in steps:
			var at := p + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / steps) * r
			if _is_clear(at, taken):
				at.y = world.ground_height(at.x, at.z)
				return at
	return _spot(p)


func _is_clear(at: Vector3, taken: Array[Vector3]) -> bool:
	for other in taken:
		if Vector2(other.x - at.x, other.z - at.z).length() < 4.0:
			return false
	var low := INF
	var high := -INF
	for i in 9:
		var rim := at + (Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8.0) * 3.2 if i < 8 else Vector3.ZERO)
		var h: Variant = world.ground_height(rim.x, rim.z)
		if h == null or h < world.WATER_LEVEL + 0.25:
			return false
		low = minf(low, h)
		high = maxf(high, h)
	return high - low < 0.25


func _place(at: Vector3, yaw := 0.0) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.global_position = at
	n.rotation.y = yaw
	return n


func _table(at: Vector3, yaw: float) -> void:
	var t := _place(at, yaw)
	Props.solid(t, Vector3(0, 0.45, 0), Vector3(2.2, 0.9, 1.9))
	for i in 4:
		Props.part(t, "box", Vector3(0, 0.82, -0.33 + i * 0.22), Vector3(2.2, 0.07, 0.2), WOOD)
	for side in [-1, 1]:
		Props.part(t, "box", Vector3(0, 0.46, side * 0.82), Vector3(2.1, 0.07, 0.3), WOOD)
		for x in [-0.85, 0.85]:
			Props.part(t, "box", Vector3(x, 0.4, side * 0.38), Vector3(0.09, 0.95, 0.09), WOOD_DARK).rotation.x = side * 0.45
	# Nappe à carreaux et panier.
	for i in 4:
		for k in 3:
			Props.part(t, "box", Vector3(-0.45 + i * 0.3, 0.865, -0.3 + k * 0.3), Vector3(0.3, 0.01, 0.3), Color("e8433f") if (i + k) % 2 == 0 else Color("fff4e6"))
	Props.part(t, "box", Vector3(0.55, 0.98, 0.05), Vector3(0.4, 0.24, 0.3), Color("c79a5b"))
	Props.part(t, "ball", Vector3(0.48, 1.12, 0.0), Vector3(0.16, 0.16, 0.16), Color("e0473f"))
	var shadow := Toon.blob_shadow(2.8)
	shadow.position.y = 0.04
	t.add_child(shadow)
	for side in [-1, 1]:
		_seat(t, Vector3(0, 0.495, side * 0.82), Vector3(0, 0, -side), 1.2)


func _campfire(at: Vector3, fish: bool) -> void:
	var f := Campfire.new()
	f.world = world
	f.fish = fish
	add_child(f)
	f.global_position = at
	# Deux souches pour s'asseoir.
	for a in [0.75, 2.45]:
		var foot := Vector3(cos(a), 0, sin(a)) * 2.1
		var stump: Node3D = preload("res://assets/models/stump.glb").instantiate()
		f.add_child(stump)
		stump.position = foot
		stump.rotation.y = a * 3.0
		Toon.apply(stump)
		var shadow := Toon.blob_shadow(1.1)
		shadow.position = foot + Vector3.UP * 0.03
		f.add_child(shadow)
		_seat(f, foot + Vector3.UP * 0.45, -foot.normalized(), 1.0)


func _toilet(at: Vector3, yaw: float, occupied: bool) -> void:
	var c := _place(at, yaw)
	Props.solid(c, Vector3(0, 1.2, 0), Vector3(1.4, 2.4, 1.4))
	# Cabine creuse : on voit l'intérieur quand la porte s'ouvre.
	var plank := Color("8c5a33")
	Props.part(c, "box", Vector3(0, 1.15, -0.62), Vector3(1.3, 2.3, 0.06), plank)
	for x in [-0.62, 0.62]:
		Props.part(c, "box", Vector3(x, 1.15, 0), Vector3(0.06, 2.3, 1.3), plank)
		Props.part(c, "box", Vector3(x * 0.85, 1.15, 0.62), Vector3(0.25, 2.3, 0.06), plank)
		Props.part(c, "box", Vector3(x * 0.85, 1.15, 0.66), Vector3(0.03, 2.2, 0.02), WOOD_DARK)
	Props.part(c, "box", Vector3(0, 2.15, 0.62), Vector3(0.8, 0.3, 0.06), plank)
	Props.part(c, "box", Vector3(0, 2.27, 0), Vector3(1.3, 0.06, 1.3), plank)
	Props.part(c, "box", Vector3(0, 0.04, 0), Vector3(1.24, 0.08, 1.24), Color("5e3d24"))
	var roof := Props.part(c, "box", Vector3(0, 2.42, 0), Vector3(1.6, 0.14, 1.7), Color("5b6e4a"))
	roof.rotation.x = -0.18
	# Le siège au fond.
	Props.part(c, "box", Vector3(0, 0.25, -0.38), Vector3(0.5, 0.42, 0.42), Color("ececec"))
	Props.part(c, "drum", Vector3(0, 0.48, -0.32), Vector3(0.44, 0.05, 0.4), Color("f7f7f7"))
	# Porte sur charnière, avec la lune découpée.
	var hinge := Node3D.new()
	hinge.name = "Hinge"
	c.add_child(hinge)
	hinge.position = Vector3(-0.4, 0, 0.67)
	Props.part(hinge, "box", Vector3(0.4, 1.05, 0), Vector3(0.8, 1.9, 0.04), Color("a8713f"))
	Props.part(hinge, "ball", Vector3(0.4, 1.7, 0.02), Vector3(0.24, 0.24, 0.02), Color("2a1d17"))
	Props.part(hinge, "ball", Vector3(0.47, 1.73, 0.03), Vector3(0.2, 0.2, 0.02), Color("a8713f"))
	Props.part(hinge, "ball", Vector3(0.7, 1.05, 0.04), Vector3(0.06, 0.06, 0.04), Color("d6b04a"))
	Props.part(c, "box", Vector3(0.45, 0.25, 0.9), Vector3(0.3, 0.5, 0.25), Color("ececec"))
	Props.part(c, "drum", Vector3(0.45, 0.55, 0.9), Vector3(0.18, 0.12, 0.18), Color("f7f7f7"))
	var shadow := Toon.blob_shadow(2.0)
	shadow.position.y = 0.04
	c.add_child(shadow)
	if not occupied:
		return
	_ogre(c)
	# On peut frapper à la porte. Trois coups d'affilée et l'occupant ouvre.
	var knock := Interactable.new()
	knock.prompt = "[E]   Frapper à la porte"
	knock.radius = 2.0
	c.add_child(knock)
	knock.position = Vector3(0, 0.8, 1.4)
	knock.interacted.connect(func(_by): _knock(c, hinge))


## Un grand ogre vert assis sur le trône, journal en main (clin d'œil à Shrek).
func _ogre(c: Node3D) -> void:
	var o := Node3D.new()
	o.name = "Ogre"
	c.add_child(o)
	o.position = Vector3(0, 0, -0.3)
	var green := Color("8fb13c")
	var shirt := Color("e6dcc0")
	var vest := Color("5c4127")
	var pants := Color("7b6142")
	Props.part(o, "ball", Vector3(0, 0.92, 0), Vector3(0.66, 0.72, 0.5), shirt)
	Props.part(o, "box", Vector3(-0.2, 0.95, 0.12), Vector3(0.2, 0.55, 0.3), vest)
	Props.part(o, "box", Vector3(0.2, 0.95, 0.12), Vector3(0.2, 0.55, 0.3), vest)
	Props.part(o, "box", Vector3(0, 0.7, 0.08), Vector3(0.62, 0.08, 0.42), Color("3b2a1b"))
	# Tête ronde, oreilles en trompette, petits yeux.
	Props.part(o, "ball", Vector3(0, 1.45, 0.04), Vector3(0.46, 0.44, 0.42), green)
	Props.part(o, "ball", Vector3(0, 1.36, 0.2), Vector3(0.3, 0.16, 0.16), green)
	for side in [-1, 1]:
		var ear := Props.part(o, "drum", Vector3(0.25 * side, 1.56, 0.02), Vector3(0.07, 0.16, 0.07), green)
		ear.rotation.z = -1.1 * side
		Props.part(o, "drum", Vector3(0.33 * side, 1.6, 0.02), Vector3(0.11, 0.03, 0.11), green).rotation.z = -1.1 * side
		Props.part(o, "ball", Vector3(0.09 * side, 1.5, 0.23), Vector3(0.07, 0.07, 0.03), Color("fff8e8"))
		Props.part(o, "ball", Vector3(0.09 * side, 1.5, 0.245), Vector3(0.035, 0.035, 0.02), Color("4a3a20"))
		Props.part(o, "box", Vector3(0.09 * side, 1.57, 0.22), Vector3(0.1, 0.025, 0.02), Color("4d5a20")).rotation.z = 0.25 * side
		# Jambes repliées sur le siège, bottes sombres.
		Props.part(o, "box", Vector3(0.15 * side, 0.6, 0.22), Vector3(0.22, 0.2, 0.46), pants)
		Props.part(o, "box", Vector3(0.15 * side, 0.32, 0.42), Vector3(0.2, 0.42, 0.2), pants)
		Props.part(o, "box", Vector3(0.15 * side, 0.08, 0.47), Vector3(0.22, 0.12, 0.3), Color("3a2a1e"))
		# Bras qui tiennent le journal.
		var arm := Props.part(o, "box", Vector3(0.33 * side, 0.92, 0.2), Vector3(0.15, 0.15, 0.45), green)
		arm.rotation.y = -0.35 * side
	var paper := Props.part(o, "box", Vector3(0, 0.98, 0.45), Vector3(0.5, 0.36, 0.02), Color("f2efe4"))
	paper.rotation.x = -0.3
	for i in 3:
		Props.part(paper, "box", Vector3(0, 0.1 - i * 0.08, 0.6), Vector3(0.8, 0.06, 0.2), Color("9a968a"))


var _knocking := false
var _knocks := 0
var _last_knock := -10.0
var _grunt: AudioStreamWAV


func _voice(pitch: float, db: float) -> void:
	# Même voix synthétique que le marchand, mais bien plus grave et traînante.
	if _grunt == null:
		_grunt = preload("res://scripts/shopkeeper.gd")._voice_sample(4, 92.0, 0.55)
	var voice := AudioStreamPlayer.new()
	voice.stream = _grunt
	voice.bus = "Effects"
	voice.pitch_scale = pitch
	voice.volume_db = db
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()


func _knock(cabin: Node3D, hinge: Node3D) -> void:
	if _knocking:
		return
	_knocking = true
	var now := Time.get_ticks_msec() / 1000.0
	_knocks = _knocks + 1 if now - _last_knock < 4.0 else 1
	_last_knock = now
	for i in 2:
		Music.sfx("knock")
		await get_tree().create_timer(0.16).timeout
	await get_tree().create_timer(0.3).timeout
	if _knocks < 3:
		_voice(0.82 + 0.06 * _knocks, 0.0 + 3.0 * _knocks)
		var home := cabin.position
		var shake := create_tween()
		for i in 6 + 4 * _knocks:
			var amp := 0.03 * _knocks
			shake.tween_property(cabin, "position", home + Vector3(randf_range(-amp, amp), 0, randf_range(-amp, amp)), 0.05)
		shake.tween_property(cabin, "position", home, 0.05)
		world.hud.toast("Elles semblent occupées pour le moment." if _knocks == 1 else "Le grognement se fait plus menaçant...")
		await shake.finished
		_knocking = false
		return
	# Troisième fois : la porte s'ouvre sur l'occupant, qui la referme aussitôt.
	_knocks = 0
	var open := create_tween()
	open.tween_property(hinge, "rotation:y", -1.75, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await open.finished
	_voice(0.7, 5.0)
	world.hud.toast("QU'EST-CE QUE TU FAIS DANS MON MARAIS ?!")
	await get_tree().create_timer(2.4).timeout
	var slam := create_tween()
	slam.tween_property(hinge, "rotation:y", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await slam.finished
	Music.sfx("knock")
	var home := cabin.position
	var shake := create_tween()
	for i in 6:
		shake.tween_property(cabin, "position", home + Vector3(randf_range(-0.06, 0.06), 0, randf_range(-0.06, 0.06)), 0.04)
	shake.tween_property(cabin, "position", home, 0.04)
	await shake.finished
	_knocking = false


## Place assise : appuyer sur E pour s'asseoir, bouger ou sauter pour se relever.
func _seat(owner_node: Node3D, top: Vector3, facing: Vector3, reach: float) -> void:
	var spot := Interactable.new()
	spot.prompt = "[E]   S'asseoir"
	spot.radius = reach
	owner_node.add_child(spot)
	spot.position = top
	spot.interacted.connect(_sit.bind(spot, facing))


func _sit(_by: Node, spot: Interactable, facing: Vector3) -> void:
	var player = world.player
	if player.seated:
		player.stand_up()
		return
	if not player.is_on_floor():
		return
	player.sit_on(spot.global_position, spot.get_parent().global_basis * facing)


func _fireflies(at: Vector3) -> void:
	var swarm := _place(at)
	var bugs: Array = []
	for i in 14:
		var b := Props.part(swarm, "ball", Vector3.ZERO, Vector3.ONE * 0.09, Color("eaff7a"), true)
		bugs.append([b, randf() * TAU, randf_range(0.6, 2.4), randf_range(0.4, 1.6), randf_range(0.7, 1.6)])
	var glow := Props.lamp(swarm, Vector3(0, 1.2, 0), Color("d8ff6a"), 4.0, 0.6)
	swarm.visible = false
	_swarms.append([swarm, bugs, glow])


func _night() -> float:
	var h := Game.time_of_day
	if h >= 20.0 or h < 4.5:
		return 1.0
	if h >= 19.0:
		return h - 19.0
	if h < 5.5:
		return 5.5 - h
	return 0.0


func _process(delta: float) -> void:
	_clock += delta
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else Vector3.ZERO
	var night := _night()
	for sw in _swarms:
		var swarm: Node3D = sw[0]
		swarm.visible = night > 0.05 and swarm.global_position.distance_to(eye) < 80.0
		if not swarm.visible:
			continue
		(sw[2] as OmniLight3D).light_energy = 0.6 * night
		for b in sw[1]:
			var mesh: MeshInstance3D = b[0]
			var t: float = _clock * 0.5 + b[1]
			mesh.position = Vector3(sin(t * b[4]) * b[2], 0.6 + b[3] + 0.5 * sin(t * 1.7 + b[1]), cos(t * 0.8 * b[4]) * b[2])
			var blink := clampf(0.5 + 0.5 * sin(_clock * 3.0 + b[1] * 5.0), 0.15, 1.0) * night
			mesh.scale = Vector3.ONE * 0.09 * blink
