class_name Disquettes
## Ce que montrent les disquettes 2 à 6 sur l'ordinateur de Papa (pc_papa.gd) : Papa, souvent Maman, et l'endroit où
## ils étaient. Un petit monde à part, filmé dans une image.


static func film(host: Node, disk: int) -> SubViewport:
	var view := SubViewport.new()
	view.size = Vector2i(352, 264)
	view.own_world_3d = true
	host.add_child(view)
	var set_ := Node3D.new()
	view.add_child(set_)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = [Color("16233f"), Color("c98a2e"), Color("d8834a"), Color("0b0910"), Color("241634")][disk - 2]
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = [Color("9fb4e0"), Color("ffe0a8"), Color("ffd0a8"), Color("6d6488"), Color("8a76b0")][disk - 2]
	env.ambient_light_energy = 0.75
	var lens := Camera3D.new()
	lens.environment = env
	lens.fov = 44.0
	view.add_child(lens)
	var alone := disk >= 5
	lens.look_at_from_position(Vector3(0.0, 1.75, -3.3 if alone else -4.3), Vector3(0.0, 1.5, 0))
	lens.rotation.z = [0.05, -0.04, 0.06, 0.14, 0.0][disk - 2]
	Props.part(set_, "box", Vector3(0, -0.1, 2.0), Vector3(16, 0.2, 12), [Color("dcebf5"), Color("e8b04a"), Color("e08a4c"), Color("2a2230"), Color("4a2a3a")][disk - 2])
	if disk == 6:
		_private(set_, lens)
	else:
		_rabbit(set_, "papa", "Papa", Vector3(0.0 if alone else -0.78, 0, 0.0), 0.0 if alone else -0.18)
	if not alone:
		_rabbit(set_, "maman", "Maman", Vector3(0.85, 0, 0.25), 0.22)
	Props.lamp(set_, Vector3(-1.4, 2.6, -2.2), Color("ffe2b8"), 7.0, 2.0)
	match disk:
		2: _warehouse(set_)
		3: _hive(set_)
		4: _sands(set_)
		5: _night(set_)
		6: pass
	var layer := CanvasLayer.new()
	view.add_child(layer)
	Ink.label(layer, "REC", 26, Color("ff5a4a")).position = Vector2(44, 12)
	var dot := ColorRect.new()
	dot.color = Color("ff5a4a")
	layer.add_child(dot)
	Ink.place(dot, 20, 24, 14, 14)
	var blink := dot.create_tween().set_loops()
	blink.tween_property(dot, "modulate:a", 0.0, 0.05).set_delay(0.6)
	blink.tween_property(dot, "modulate:a", 1.0, 0.05).set_delay(0.4)
	return view


static func _rabbit(set_: Node3D, who: String, called: String, at: Vector3, turn: float) -> void:
	var one: Node3D = load("res://assets/models/%s.glb" % who).instantiate()
	set_.add_child(one)
	Toon.apply(one)
	Toon.as_character(one)
	Toon.outline(one)
	one.position = at
	one.rotation.y = turn
	var gun := one.find_child("Shotgun", true, false) as Node3D
	if gun:
		gun.hide()
	var anim: AnimationPlayer = one.find_children("*", "AnimationPlayer", true, false)[0]
	anim.get_animation("reste").loop_mode = Animation.LOOP_LINEAR
	anim.play("reste")
	anim.seek(randf() * 1.5)
	var alive := Alive.give(one, who, [called])
	alive.sights = [Vector3(0, 1.75, -4.0), Vector3(-at.x, 1.6, -0.6), Vector3(at.x * 2.0, 1.2, -2.0)]


## L'entrepôt : des caisses violettes, l'écharpe entière dessus, et un petit pingouin qui tient la lampe.
static func _warehouse(set_: Node3D) -> void:
	for i in 7:
		var box := Node3D.new()
		set_.add_child(box)
		box.position = Vector3(-3.0 + 1.5 * (i % 5), 1.0 * int(i / 5.0), 2.4 + 0.2 * (i % 2))
		Pingouville.crate(box, false)
	var near := Node3D.new()
	set_.add_child(near)
	near.position = Vector3(0.05, 0, -1.1)
	near.scale = Vector3.ONE * 0.75
	Pingouville.crate(near, false)
	# Personne ne l'a encore coupée : ses deux moitiés, bord à bord.
	for half: Array in [["demi_echarpe", -0.36], ["demi_echarpe_2", 0.46]]:
		var wool := Node3D.new()
		set_.add_child(wool)
		wool.position = Vector3(half[1], 0.98, -1.2)
		wool.scale = Vector3.ONE * 0.48
		Tresors.put(wool, half[0])
	var chick: Node3D = load("res://assets/models/pingouverneur.glb").instantiate()
	set_.add_child(chick)
	Toon.apply(chick)
	Toon.outline(chick)
	chick.position = Vector3(2.05, 0, -0.5)
	chick.scale = Vector3.ONE * 0.55
	chick.rotation.y = 0.5
	Props.part(set_, "ball", Vector3(1.72, 0.95, -0.9), Vector3.ONE * 0.24, Color("ffe48a"), true)
	Props.lamp(set_, Vector3(1.6, 1.2, -1.2), Color("ffe0a0"), 4.0, 1.6)


## Byzzance au fond, et la carte dorée, bien trop belle.
static func _hive(set_: Node3D) -> void:
	for one: Array in [[Vector3(-3.4, 0, 5.0), 1.0, "ruche_a"], [Vector3(3.6, 0, 5.6), 1.1, "ruche_b"], [Vector3(0.4, 0, 8.0), 1.2, "ruche_c"]]:
		var home: Node3D = load("res://assets/models/%s.glb" % one[2]).instantiate()
		set_.add_child(home)
		Toon.apply(home)
		home.position = one[0]
		home.scale = Vector3.ONE * one[1]
	var card := Node3D.new()
	set_.add_child(card)
	card.position = Vector3(-0.36, 1.18, -0.62)
	card.rotation = Vector3(0.15, 0.1, 0.12)
	Props.part(card, "box", Vector3.ZERO, Vector3(0.62, 0.44, 0.02), Color("ffcf4a"))
	Props.part(card, "box", Vector3(0, 0, -0.012), Vector3(0.52, 0.34, 0.01), Color("fff0b0"))
	Props.part(card, "drum", Vector3(0.17, -0.10, -0.02), Vector3(0.15, 0.02, 0.15), Color("7a4fc0")).rotation.x = PI / 2
	for k in 3:
		Props.part(card, "box", Vector3(-0.06, 0.09 - 0.07 * k, -0.02), Vector3(0.30 - 0.06 * k, 0.025, 0.01), Color("6d5a8c"))


## Le Désert : l'arrêt perdu, les traces, et la carte postale dans la patte de Maman.
static func _sands(set_: Node3D) -> void:
	for i in 26:
		for s: float in [-1.0, 1.0]:
			Props.part(set_, "ball", Vector3(-3.6 + 0.55 * (i % 13) + 0.12 * s, 0.01, 1.0 + 1.3 * int(i / 13.0) + 0.1 * sin(i * 2.0)), Vector3(0.13, 0.03, 0.30), Color("a3562f"))
	var stop: Node3D = load("res://assets/models/arret_perdu.glb").instantiate()
	set_.add_child(stop)
	Toon.apply(stop)
	stop.position = Vector3(2.9, 0, 4.4)
	for one: Array in [[-4.5, 7.0, 5.0], [1.5, 9.0, 7.0], [6.0, 8.0, 5.0]]:
		Props.part(set_, "ball", Vector3(one[0], -0.4, one[1]), Vector3(one[2], 2.4, 3.0), Color("c96f3a"))
	var card := Props.part(set_, "box", Vector3(0.48, 1.12, -0.52), Vector3(0.44, 0.30, 0.02), Color("fff4d8"))
	card.rotation = Vector3(0.1, -0.2, -0.08)


## La dernière n'est pas de Papa : le Don, à son bureau, qui parle tout seul.
static func _private(set_: Node3D, lens: Camera3D) -> void:
	lens.look_at_from_position(Vector3(0.5, 1.9, -4.2), Vector3(0.0, 1.55, 0))
	var don := Don.new()
	set_.add_child(don)
	var wood := Color("5b3324")
	Props.part(set_, "box", Vector3(0, 0.95, -1.05), Vector3(3.6, 0.14, 1.1), wood.lightened(0.1))
	Props.part(set_, "box", Vector3(0, 0.45, -1.0), Vector3(3.3, 0.9, 0.8), wood)
	Props.part(set_, "box", Vector3(0, 2.0, 2.6), Vector3(9, 5, 0.2), Color("4a2c5c"))
	# Son grand livre, une cloche d'argent, et quatre petites cartes dorées bien rangées.
	Props.part(set_, "box", Vector3(-0.75, 1.07, -1.1), Vector3(0.75, 0.12, 0.55), Color("6b3fa0"))
	Props.turned(set_, [Vector2(0.36, 0), Vector2(0.34, 0.16), Vector2(0.2, 0.31), Vector2(0.03, 0.36), Vector2(0.05, 0.43), Vector2(0, 0.46)], Vector3(1.1, 1.02, -1.05), Color("dfe5ee"), 20)
	for i in 4:
		var card := Props.part(set_, "box", Vector3(0.0 + 0.17 * i, 1.12, -1.3), Vector3(0.14, 0.2, 0.02), Color("ffcf4a"))
		card.rotation.x = 0.2


## La nuit du départ : le noir, et un seul phare, trop près.
static func _night(set_: Node3D) -> void:
	var car := Props.part(set_, "box", Vector3(1.6, 0.9, 3.6), Vector3(2.6, 1.3, 2.4), Color("15121c"))
	car.rotation.y = 0.2
	Props.part(set_, "ball", Vector3(0.95, 0.95, 2.2), Vector3(0.62, 0.62, 0.3), Color("fff6cf"), true)
	Props.lamp(set_, Vector3(0.9, 1.0, 1.4), Color("fff0b8"), 7.0, 3.2)
	for i in 6:
		Props.turned(set_, [Vector2(0.9, 0), Vector2(0.55, 1.4), Vector2(0.62, 1.4), Vector2(0, 3.6)], Vector3(-5.0 + 2.0 * i, 0.2, 6.0 + (i % 2)), Color("17202a"), 8)
