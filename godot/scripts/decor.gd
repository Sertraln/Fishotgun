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
var _flames: Array = []
var _swarms: Array = []
var _clock := 0.0


func plant(w: Node3D) -> void:
	world = w
	name = "Decor"
	w.add_child(self)
	for p in TABLES:
		_table(_spot(p), randf() * TAU)
	for p in FIRES:
		_campfire(_spot(p))
	for p in TOILETS:
		_toilet(_spot(p), randf_range(-0.6, 0.6))
	for p in FIREFLIES:
		_fireflies(_spot(p))


func _spot(p: Vector3) -> Vector3:
	return world._nearest_land(p)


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


func _campfire(at: Vector3) -> void:
	var f := _place(at)
	for i in 9:
		var a := i * TAU / 9.0
		Props.part(f, "ball", Vector3(cos(a) * 0.75, 0.1, sin(a) * 0.75), Vector3(0.38, 0.26, 0.34), STONE)
	for i in 3:
		Props.part(f, "drum", Vector3(0, 0.16, 0), Vector3(0.14, 1.1, 0.14), WOOD_DARK).rotation = Vector3(PI / 2.0 - 0.35, i * PI / 3.0, 0)
	var flame := Node3D.new()
	f.add_child(flame)
	flame.position.y = 0.2
	var parts: Array = []
	for i in 5:
		var color: Color = [Color("ff7a1f"), Color("ffb02e"), Color("ffe27a"), Color("ff5a1f"), Color("ffd24a")][i]
		parts.append(Props.part(flame, "ball", Vector3(randf_range(-0.12, 0.12), 0.25 + i * 0.07, randf_range(-0.12, 0.12)), Vector3(0.38, 0.6, 0.38) * (1.0 - i * 0.14), color, true))
	var light := Props.lamp(f, Vector3(0, 0.9, 0), Color("ff9a3c"), 7.0, 1.8)
	_flames.append([flame, parts, light, randf() * 10.0])
	var shadow := Toon.blob_shadow(2.2)
	shadow.position.y = 0.03
	f.add_child(shadow)
	# Deux souches pour s'asseoir.
	for a in [0.6, 2.4]:
		var stump := Vector3(cos(a) * 1.7, 0.22, sin(a) * 1.7)
		Props.part(f, "drum", stump, Vector3(0.5, 0.44, 0.5), WOOD)
		_seat(f, stump + Vector3.UP * 0.22, -Vector3(stump.x, 0, stump.z).normalized(), 1.0)


func _toilet(at: Vector3, yaw: float) -> void:
	var c := _place(at, yaw)
	Props.solid(c, Vector3(0, 1.2, 0), Vector3(1.4, 2.4, 1.4))
	Props.part(c, "box", Vector3(0, 1.15, 0), Vector3(1.3, 2.3, 1.3), Color("8c5a33"))
	for i in 5:
		Props.part(c, "box", Vector3(-0.52 + i * 0.26, 1.15, 0.66), Vector3(0.03, 2.2, 0.02), WOOD_DARK)
	var roof := Props.part(c, "box", Vector3(0, 2.42, 0), Vector3(1.6, 0.14, 1.7), Color("5b6e4a"))
	roof.rotation.x = -0.18
	# Porte avec la lune découpée.
	Props.part(c, "box", Vector3(0, 1.05, 0.67), Vector3(0.8, 1.9, 0.04), Color("a8713f"))
	Props.part(c, "ball", Vector3(0, 1.7, 0.69), Vector3(0.24, 0.24, 0.02), Color("2a1d17"))
	Props.part(c, "ball", Vector3(0.07, 1.73, 0.70), Vector3(0.2, 0.2, 0.02), Color("a8713f"))
	Props.part(c, "ball", Vector3(0.3, 1.05, 0.71), Vector3(0.06, 0.06, 0.04), Color("d6b04a"))
	Props.part(c, "box", Vector3(0.45, 0.25, 0.9), Vector3(0.3, 0.5, 0.25), Color("ececec"))
	Props.part(c, "drum", Vector3(0.45, 0.55, 0.9), Vector3(0.18, 0.12, 0.18), Color("f7f7f7"))
	var shadow := Toon.blob_shadow(2.0)
	shadow.position.y = 0.04
	c.add_child(shadow)
	# On peut frapper à la porte : quelqu'un grogne à l'intérieur.
	var knock := Interactable.new()
	knock.prompt = "[E]   Frapper à la porte"
	knock.radius = 2.0
	c.add_child(knock)
	knock.position = Vector3(0, 0.8, 1.4)
	knock.interacted.connect(func(_by): _knock(c))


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


var _knocking := false
var _grunt: AudioStreamWAV


func _knock(cabin: Node3D) -> void:
	if _knocking:
		return
	_knocking = true
	for i in 3:
		Music.sfx("knock")
		await get_tree().create_timer(0.2).timeout
	await get_tree().create_timer(0.35).timeout
	# Même voix synthétique que le marchand, mais bien plus grave et traînante.
	if _grunt == null:
		_grunt = preload("res://scripts/shopkeeper.gd")._voice_sample(4, 92.0, 0.55)
	var voice := AudioStreamPlayer.new()
	voice.stream = _grunt
	voice.bus = "Effects"
	voice.pitch_scale = 0.82
	voice.volume_db = 2.0
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()
	var home := cabin.position
	var shake := create_tween()
	for i in 8:
		shake.tween_property(cabin, "position", home + Vector3(randf_range(-0.05, 0.05), 0, randf_range(-0.05, 0.05)), 0.05)
	shake.tween_property(cabin, "position", home, 0.05)
	world.hud.toast("Elles semblent occupées pour le moment.")
	await shake.finished
	_knocking = false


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
	for f in _flames:
		var node: Node3D = f[0]
		if node.global_position.distance_to(eye) > 70.0:
			continue
		var t: float = _clock + f[3]
		for i in f[1].size():
			var p: MeshInstance3D = f[1][i]
			var s := 1.0 + 0.18 * sin(t * (9.0 + i * 2.3)) + 0.08 * sin(t * 23.0 + i)
			p.scale = Vector3(0.38, 0.6, 0.38) * (1.0 - i * 0.14) * s
			p.position.x = 0.05 * sin(t * 5.0 + i * 2.0)
		(f[2] as OmniLight3D).light_energy = 1.6 + 0.4 * sin(t * 13.0) + 0.2 * sin(t * 31.0)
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
