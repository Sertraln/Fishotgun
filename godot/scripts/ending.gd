extends Node3D
## Scène de fin (scénario de l'équipe) :
## 1. le Fishobus arrive à l'arrêt de la boutique ;
## 2. dans le bus, le lapin assis regarde le monde défiler par la vitre, sur « Road Story » ;
## 3. écran noir, la musique se coupe, crissement de pneus puis crash ;
## 4. plan aérien du bus encastré dans un arbre, fumée et feu ; la caméra recule
##    et s'élève, le logo apparaît dans le ciel et les crédits défilent dessous,
##    sur « The Bus Crashed ».
## Entre l'épave et les crédits : le Don derrière l'arbre, sa route de nuit, puis l'autre terrier (epilogue.gd).

## Rend vrai si le joueur veut continuer sa partie.
signal finished(stay: bool)

const ROAD_STORY := "res://assets/music/road_story.mp3"
const BUS_CRASHED := "res://assets/music/the_bus_crashed.mp3"
const MOTOR := "res://assets/sfx/bus_motor.mp3"
const CRASH := "res://assets/sfx/bus_crash.mp3"
## Vitesse de la caméra pendant le générique (m/s), et son altitude quand il commence.
const LIFT := 2.95
const LOW := 5.2
const HIGH := 26.0
## Hauteur entre le centre du bus et le bas des roues.
const RIDE_HEIGHT := 1.18
## Un sapin à moins de cette distance du trajet entrerait dans le bus.
const CLEARANCE := 3.6
## Les quatre places dans le bus : fesses, tour vers la vitre, assis. Les deux de derrière sont debout sur leur banquette.
## Ceux qu'on joue s'installent d'abord, P1 à la vitre.
const PLACES := [[Vector3(0.86, -0.17, -0.42), 0.35, true], [Vector3(0.80, -0.17, 0.44), 0.0, true],
	[Vector3(0.10, 0.36, 0.10), 0.0, false], [Vector3(0.10, 0.34, 0.90), -0.1, false]]

const CREDITS := [
	["Fishotgun", ""],
	["Un jeu de Rabbit Hole", ""],
	["", ""],
	["Etane BABELA", "Développeur web, Architecte des temporalités"],
	["Adrien GAYERIE", "Coordinateur de l'équipe, Graphiste, Développeur"],
	["Aurélien LAMARQUE", "Coordinateur Adjoint, Développeur"],
	["Noah FAUVEL", "Développeur"],
	["Joël LIPSKI", "Développeur"],
	["", ""],
	["Musiques", "Adrien GAYERIE"],
	["", ""],
	["Merci d'avoir joué !", ""],
]

## Où commencer : « » au début, « tree » à l'épave, « terminus » au restaurant, « road » au GPS du Don, « town » à l'autre ville, « credits » au générique.
var from := ""
var world: Node3D
var bus: Node3D
var cam: Camera3D
var ui: CanvasLayer
var black: ColorRect
var logo: TextureRect
var roll: VBoxContainer
var start: Vector3
var heading: Vector3
var crash_tree: Node3D
var _halt: CutscenePause
var _done := false
var _focus := Vector3.ZERO
var _cam_base := Vector3.ZERO
var epilogue: Node3D
var inn: Node3D
## Départ du dernier plan : la caméra quitte peu à peu ce cadre-là (0 : elle y est encore).
var _view := Transform3D()
var _leaving := 1.0
var _motor: AudioStreamPlayer


func play(w: Node3D) -> void:
	world = w
	Game.time_of_day = 17.4
	_build_ui()
	_halt = CutscenePause.new()
	add_child(_halt)
	cam = Camera3D.new()
	cam.fov = 55
	add_child(cam)
	_pick_route()
	bus = preload("res://scripts/fishobus.gd").new()
	add_child(bus)
	cam.make_current()
	world.player.hide()
	if from == "":
		await _arrival()
		await _ride()
		await _blackout()
	else:
		black.color = Color.BLACK
		black.show()
	await _crash()
	_finish()


# --- Trajet --------------------------------------------------------------------

## Le bus part de l'arrêt de la boutique et finit dans un arbre, 35 à 90 m plus loin,
## par un trajet entièrement sur la terre ferme, sans autre arbre en travers.
func _pick_route() -> void:
	start = world.bus_stops[0].global_position if world.bus_stops.size() > 0 else world.SHOP_POS
	var best: Node3D = null
	var best_score := INF
	for t: Node3D in world.get_node("Trees").get_children():
		var d := Vector2(t.global_position.x - start.x, t.global_position.z - start.z).length()
		if d < 35.0 or d > 90.0 or not _dry_line(start, t.global_position):
			continue
		# Un trajet barré ne sert que s'il n'y a rien d'autre.
		var score := absf(d - 55.0) + (0.0 if _clear_line(t) else 1000.0)
		if score < best_score:
			best_score = score
			best = t
	crash_tree = best
	var target: Vector3 = best.global_position if best else start + Vector3(50, 0, 0)
	heading = Vector3(target.x - start.x, 0, target.z - start.z).normalized()


## Aucun autre arbre à portée du bus, de son arrivée (28 m avant l'arrêt) jusqu'à « goal ».
func _clear_line(goal: Node3D) -> bool:
	var a := Vector2(start.x, start.z)
	var b := Vector2(goal.global_position.x, goal.global_position.z)
	a -= (b - a).normalized() * 28.0
	for t: Node3D in world.get_node("Trees").get_children() + world.get_node("Groves").get_children():
		var p := Vector2(t.global_position.x, t.global_position.z)
		if t != goal and p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) < CLEARANCE:
			return false
	return true


func _dry_line(a: Vector3, b: Vector3) -> bool:
	var steps := int(a.distance_to(b) / 3.0)
	for i in steps:
		var p := a.lerp(b, float(i) / steps)
		var h: Variant = world.ground_height(p.x, p.z, 80.0)
		if h == null or h < world.water_level(p.x, p.z) + 0.2:
			return false
		# Le bus ne traverse ni les maisons ni la place.
		for far: Array in [[world.SHOP_POS, 9.0], [world.CASINO_POS, 11.0], [Burrow.SPOT, 11.0], [Plaza.SPOT, Plaza.RADIUS + 2.0]] + Hameau.HOMES.values().map(func(one): return [Vector3(one[0].x, 0, one[0].y), 9.0]):
			if i > 2 and Vector2(p.x - far[0].x, p.z - far[0].z).length() < far[1]:
				return false
	return true


func _ground(p: Vector3) -> float:
	var h: Variant = world.ground_height(p.x, p.z, 80.0)
	return h if h != null else p.y


## Pose le bus sur le sol à la distance s (mètres) de l'arrêt, sur la ligne de départ.
func _place_bus(s: float) -> void:
	var p := start + heading * s
	p.y = _ground(p) + RIDE_HEIGHT
	bus.global_position = p
	bus.rotation = Vector3(0, atan2(-heading.z, heading.x), 0)


# --- Plans ---------------------------------------------------------------------

func _arrival() -> void:
	Music.play_cutscene(ROAD_STORY)
	# Plan large de côté : le bus arrive de derrière et s'arrête devant l'arrêt.
	# Côté de la route le plus dégagé (loin de la boutique et du casino).
	var side := Vector3(heading.z, 0, -heading.x)
	var probe := start + side * 10.0
	if minf(probe.distance_to(world.SHOP_POS), probe.distance_to(world.CASINO_POS)) < minf((start - side * 10.0).distance_to(world.SHOP_POS), (start - side * 10.0).distance_to(world.CASINO_POS)):
		side = -side
	var stop := start + side * 2.2
	cam.global_position = stop + side * 7.0 + heading * 1.5 + Vector3.UP * 1.9
	cam.look_at(Vector3(stop.x, _ground(stop) + 1.2, stop.z), Vector3.UP)
	var arrive := create_tween()
	arrive.tween_method(_place_bus, -28.0, 0.0, 4.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	Music.sfx("bus")
	await arrive.finished
	await get_tree().create_timer(1.3, false).timeout


func _ride() -> void:
	# Intérieur : on masque la carrosserie, on ajoute un décor intérieur au bus.
	var hull: Node3D = bus.hull
	for c in hull.get_children():
		if c != bus.fin:
			c.visible = false
	bus.fin.visible = false
	bus.bubbles.hide()
	var inside := Node3D.new()
	hull.add_child(inside)
	var pink := Color("fbe0a6")
	var wall := Color("e3a03f")
	Props.part(inside, "box", Vector3(0, -0.45, 0.3), Vector3(4.0, 0.1, 2.1), Color("8a5a3c"))
	Props.part(inside, "box", Vector3(0, 1.95, 0.3), Vector3(4.0, 0.1, 2.1), pink)
	Props.part(inside, "box", Vector3(0, 0.75, 1.32), Vector3(4.0, 2.5, 0.08), pink)
	# Le fond seulement : l'avant est ouvert, la caméra s'y tient.
	Props.part(inside, "box", Vector3(-2.0, 0.75, 0.3), Vector3(0.08, 2.5, 2.1), pink)
	# Paroi côté vitre, percée d'une grande fenêtre à côté du lapin.
	Props.part(inside, "box", Vector3(0, -0.12, -0.75), Vector3(4.0, 0.62, 0.08), wall)
	Props.part(inside, "box", Vector3(0, 1.55, -0.75), Vector3(4.0, 0.8, 0.08), wall)
	Props.part(inside, "box", Vector3(-0.95, 0.6, -0.75), Vector3(2.1, 1.2, 0.08), wall)
	Props.part(inside, "box", Vector3(1.85, 0.6, -0.75), Vector3(0.3, 1.2, 0.08), wall)
	Props.part(inside, "box", Vector3(0.9, 0.19, -0.74), Vector3(1.7, 0.06, 0.12), Color("fff4d8"))
	for x in [0.1, 1.7]:
		Props.part(inside, "box", Vector3(x, 0.6, -0.74), Vector3(0.08, 1.2, 0.12), Color("fff4d8"))
	# Lumière douce dans le bus pour ne pas avoir le visage dans l'ombre.
	Props.lamp(inside, Vector3(2.4, 1.5, 0.4), Color("fff0e0"), 4.5, 1.2)
	# Deux banquettes tournées vers l'avant du bus (l'avant est du côté +X).
	for x: float in [0.72, -0.16]:
		Props.part(inside, "box", Vector3(x, -0.25, 0.27), Vector3(0.7, 0.16, 1.95), Color("3e7167"))
		Props.part(inside, "box", Vector3(x - 0.39, 0.02, 0.27), Vector3(0.14, 0.62, 1.95), Color("3e7167"))
	var gang: Array[Node3D] = []
	var names := Kin.cast().map(func(which): return Kin.LIST[which].id)
	for one: Array in PLACES:
		var rabbit: Node3D = (load("res://assets/models/%s.glb" % names[gang.size()]) as PackedScene).instantiate()
		inside.add_child(rabbit)
		rabbit.scale = Vector3.ONE * 0.6
		var gun := rabbit.find_child("Shotgun", true, false)
		if gun:
			gun.hide()
		Toon.apply(rabbit)
		Toon.as_character(rabbit)
		# Face à la route, la tête un peu tournée vers la vitre.
		rabbit.rotation.y = -PI / 2.0 + one[1]
		SitPose.freeze(rabbit, true)
		rabbit.position = one[0]
		if one[2]:
			SitPose.apply(rabbit, true)
			# Le dessous du corps posé sur l'assise.
			rabbit.position.y -= (SitPose.BASE + 0.015) * 0.6
		gang.append(rabbit)
	for rabbit in gang:
		# Ils se regardent, la route, la vitre, un peu tout : c'est leur premier grand voyage.
		var alive := Alive.give(rabbit, names[gang.find(rabbit)])
		alive.sights = [inside.to_global(Vector3(3.0, 0.6, -0.4)), inside.to_global(Vector3(1.4, 0.5, -2.0))] + gang.filter(func(other): return other != rabbit)
		alive.eyes = "happy" if rabbit in [gang[1], gang[2]] else "open"
		alive.mouth = "big"
	# Ils gigotent, chacun à son rythme.
	var seats := gang.map(func(one): return one.position)
	var hop := func(t: float):
		for i in 4:
			gang[i].position.y = seats[i].y + (0.015 if i < 2 else 0.05) * absf(sin(t * (5.0 + 0.7 * i) + i))
			gang[i].rotation.z = 0.05 * sin(t * (2.6 + 0.4 * i) + i * 2.0)
	if Game.motion:
		inside.create_tween().tween_method(hop, 0.0, 60.0, 60.0)
	# Gros plan de face, depuis l'avant du bus ; la vitre occupe le tiers droit.
	cam.reparent(inside, false)
	cam.fov = 46
	cam.position = Vector3(2.75, 0.72, 0.10)
	cam.look_at(inside.to_global(Vector3(0.5, 0.60, 0.06)), Vector3.UP)
	cam.rotate_object_local(Vector3.UP, -0.14)
	_cam_base = cam.position
	_motor = Music.play_file(MOTOR, -10.0, 0.9, true)
	var tree_dist := start.distance_to(crash_tree.global_position) if crash_tree else 50.0
	var ride := create_tween()
	ride.tween_method(_drive, 0.0, tree_dist - 12.0, 7.0)
	await ride.finished
	_cam_base = Vector3.ZERO
	cam.reparent(self)
	inside.queue_free()


func _blackout() -> void:
	black.color = Color.BLACK
	black.show()
	Music.cut()
	if is_instance_valid(_motor):
		_motor.stop()
		_motor.queue_free()
	# Long crissement de pneus d'abord (synthèse), puis le vrai bruitage : son propre
	# dérapage et le choc (0,9 s après le début du fichier), doublé d'une version grave
	# et d'un coup sourd de synthèse au moment du choc pour le rendre plus violent.
	Music.sfx("screech_long")
	await get_tree().create_timer(1.6, false).timeout
	Music.play_file(CRASH, 4.0, 1.0, false, 0.32)
	Music.play_file(CRASH, -2.0, 0.72, false, 0.32)
	await get_tree().create_timer(0.56, false).timeout
	Music.sfx("crash")
	# Un éclair blanc d'une image, puis le noir.
	black.color = Color(1, 0.95, 0.9)
	await get_tree().create_timer(0.05, false).timeout
	black.color = Color(0.35, 0.02, 0.0)
	await get_tree().create_timer(0.07, false).timeout
	black.color = Color.BLACK
	await get_tree().create_timer(2.2, false).timeout


func _crash() -> void:
	var hull: Node3D = bus.hull
	for c in hull.get_children():
		c.visible = true
	bus.set_process(false)
	hull.position = Vector3.ZERO
	# Le nez du bus est encastré dans le tronc, l'arrière se soulève.
	var tree_pos: Vector3 = crash_tree.global_position if crash_tree else start + heading * 50.0
	var s := start.distance_to(tree_pos) - 2.75
	_place_bus(s)
	bus.rotate_object_local(Vector3.UP, 0.32)
	bus.rotate_object_local(Vector3.BACK, -0.2)
	bus.rotate_object_local(Vector3.RIGHT, 0.12)
	bus.global_position.y += 0.35
	if crash_tree:
		crash_tree.rotation.z = 0.12
	cam.fov = 55
	var nose: Vector3 = bus.to_global(Vector3(1.6, 0.9, 0))
	_smoke(nose)
	_fire(nose)
	_gather(bus.global_position)
	Music.play_cutscene(BUS_CRASHED)
	epilogue = preload("res://scripts/epilogue.gd").new()
	add_child(epilogue)
	epilogue.lie_in_wait(world, cam, tree_pos, heading)
	# Derrière le bus, assez bas pour voir la tête de ceux qui accourent.
	var focus := bus.global_position
	_focus = focus
	_rise(LOW)
	cam.make_current()
	# On peut passer à la fin, une fois le crash montré.
	_halt.skip = _skip
	if from in ["", "tree"]:
		_shade(0.0, 1.2)
		# On reste quelques secondes sur l'épave avant de découvrir qui regardait.
		await get_tree().create_timer(3.4, false).timeout
		if _done:
			return
		await epilogue.behind_the_tree(focus)
		await _shade(1.0, 1.1)
		if _done:
			return
	if from in ["", "tree", "terminus"]:
		inn = preload("res://scripts/terminus.gd").new()
		add_child(inn)
		await inn.serve(self)
		inn.queue_free()
		if _done:
			return
	if from in ["", "tree", "terminus", "road"]:
		epilogue.set_the_road()
		await get_tree().create_timer(0.6, false).timeout
		if _done:
			return
		_shade(0.0, 0.9)
		await epilogue.take_the_road()
		Music.sfx("bus")
		await _shade(1.0, 1.3)
		if _done:
			return
	var home := epilogue.set_the_night() as Node3D
	await get_tree().create_timer(0.8, false).timeout
	if _done:
		return
	_shade(0.0, 1.2)
	if from != "credits":
		epilogue.drop_the_gift(home)
		await epilogue.found
	# Pendant que le voisin ramasse le livre, la caméra s'élève, et ne s'arrêtera plus avant la fin du générique.
	_focus = home.global_position + Vector3(0, 0, 4.0)
	heading = Vector3.FORWARD
	_view = cam.global_transform
	_fill_the_sky()
	Music.play_cutscene(BUS_CRASHED)
	create_tween().tween_property(cam, "fov", 55.0, 4.0).set_trans(Tween.TRANS_SINE)
	create_tween().tween_property(self, "_leaving", 1.0, 5.5).from(0.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Ce départ doux finit exactement à la vitesse LIFT, sans à-coup.
	await create_tween().tween_method(_rise, LOW, HIGH, (HIGH - LOW) * PI / 2.0 / LIFT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN).finished
	var climb := create_tween()
	climb.tween_method(_rise, HIGH, HIGH + LIFT * 300.0, 300.0)
	# Invisible avant d'être montré : sinon il éclate une image entière avant son fondu.
	logo.modulate.a = 0.0
	logo.show()
	create_tween().tween_property(logo, "modulate:a", 1.0, 1.5).from(0.0)
	await get_tree().create_timer(1.0, false).timeout
	await _roll_credits()
	climb.kill()
	var top := cam.global_position.y - _focus.y
	create_tween().tween_method(_rise, top, top + LIFT * 4.0, 2.0 * PI).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Fondu au noir (1) ou retour à l'image (0).
func _shade(to: float, time: float) -> void:
	black.show()
	await create_tween().tween_property(black, "color:a", to, time).finished
	black.visible = to > 0.0


## Tous les personnages du jeu, en demi-cercle autour de l'épave, affolés.
func _gather(at: Vector3) -> void:
	var crowd := get_tree().get_nodes_in_group(Attention.GROUP)
	for i in crowd.size():
		var actor: Attention = crowd[i]
		# Derrière le bus, d'un côté et de l'autre : personne n'a vu qui se tient après l'arbre.
		var angle := (1.85 + 0.45 * (i / 2)) * (1.0 if i % 2 else -1.0)
		var p := at + heading.rotated(Vector3.UP, angle) * (4.4 + 0.5 * (i % 3))
		var way := at - p
		p.y = _ground(p) + 0.05
		actor.who.global_position = p
		actor.who.rotation = Vector3(0, atan2(-way.x, -way.z), 0)
		actor.panic(at + Vector3.UP)


func _drive(s: float) -> void:
	_place_bus(s)
	if _cam_base != Vector3.ZERO:
		# Légères vibrations du bus sur la route.
		cam.position = _cam_base + Vector3(0, 0.006 * sin(s * 11.0) + 0.004 * sin(s * 27.0), 0)


## La caméra à cette altitude au-dessus de la scène : elle recule, puis lève les yeux vers le ciel.
func _rise(high: float) -> void:
	var back := lerpf(8.2, 38.0, smoothstep(LOW, 40.0, high))
	var from := _focus - heading * back + Vector3.UP * high
	var goal := Transform3D(Basis.IDENTITY, from).looking_at(_focus + Vector3.UP * (high + lerpf(-LOW, 15.0, smoothstep(LOW, 110.0, high))))
	cam.global_transform = _view.interpolate_with(goal, _leaving) if _leaving < 1.0 else goal


## Ce que la caméra dépasse en montant : un banc de nuages-poissons, puis les étoiles.
func _fill_the_sky() -> void:
	var eye := _focus - heading * 38.0
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var add := func(node: Node3D, high: float, near: float, aside: float):
		add_child(node)
		node.global_position = eye + heading * near + Vector3(aside, high, 0)
	for i in 16:
		var fish := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(2, 1)
		fish.mesh = quad
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/cloud_fish.gdshader")
		paint.set_shader_parameter("clouds", preload("res://assets/textures/sky/sky_clouds.png"))
		paint.set_shader_parameter("cell", float(i % 4))
		paint.set_shader_parameter("beat", dice.randf() * TAU)
		fish.material_override = paint
		fish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fish.scale = Vector3.ONE * dice.randf_range(6.0, 11.0)
		# D'un côté puis de l'autre, le milieu reste aux noms.
		var side := 1.0 if i % 2 else -1.0
		var near := dice.randf_range(38.0, 75.0)
		add.call(fish, 40.0 + 4.4 * i, near, side * near * dice.randf_range(0.42, 0.85))
		if Game.motion:
			fish.create_tween().tween_property(fish, "position:x", fish.position.x + dice.randf_range(5.0, 11.0) * signf(dice.randf() - 0.5), 60.0)
	for i in 90:
		var star := Sprite3D.new()
		star.texture = preload("res://assets/ui/eclat.png")
		star.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		star.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		star.modulate = [Color("fff6d8"), Color("ffe08a"), Color("cfe0ff"), Color("ffc9e6")][i % 4]
		star.pixel_size = dice.randf_range(1.0, 3.4) / star.texture.get_width()
		var near := dice.randf_range(40.0, 90.0)
		# De plus en plus serrées à mesure qu'on monte.
		add.call(star, lerpf(75.0, 215.0, sqrt(dice.randf())), near, near * dice.randf_range(-1.0, 1.0))
		if Game.motion:
			var beat := dice.randf_range(0.5, 1.4)
			var twinkle := star.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
			twinkle.tween_property(star, "scale", Vector3.ONE * 0.45, beat)
			twinkle.tween_property(star, "scale", Vector3.ONE, beat)


func _roll_credits() -> void:
	var clip: Control = roll.get_parent()
	# Hors du cadre tant que sa hauteur n'est pas connue : sinon le texte apparaît une image en haut.
	roll.position.y = 9999.0
	clip.show()
	await get_tree().process_frame
	roll.position.y = clip.size.y
	var travel := clip.size.y + roll.size.y
	var tw := create_tween()
	tw.tween_method(func(y: float):
		roll.position.y = y
		# Les noms s'effacent sous le logo et naissent en bas, sans être coupés net.
		for line: Control in roll.get_children():
			var at := y + line.position.y
			line.modulate.a = smoothstep(0.0, 46.0, at) * smoothstep(0.0, 46.0, clip.size.y - at - line.size.y), clip.size.y, -roll.size.y, travel / 38.0)
	await tw.finished
	await get_tree().create_timer(0.8, false).timeout


## Le mot de la fin est au joueur : reprendre sa partie, ou l'écran d'accueil.
func _choose() -> void:
	roll.get_parent().hide()
	logo.show()
	logo.modulate.a = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var column := VBoxContainer.new()
	ui.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	column.offset_left = -190
	column.offset_right = 190
	column.offset_top = -270
	column.add_theme_constant_override("separation", 14)
	for one: Array in [["Continuer à jouer", true], ["Écran d'accueil", false]]:
		var b := Ink.button(column, one[0], func():
			# Un seul choix, même en appuyant deux fois.
			if column.modulate.a == 1.0:
				column.modulate.a = 0.99
				finished.emit(one[1]), Ink.PAPER, 28)
		b.custom_minimum_size = Vector2(380, 66)
		if one[1]:
			b.grab_focus()
	Ink.pop(column)


func _finish() -> void:
	if _done:
		return
	_done = true
	_halt.queue_free()
	_choose()


func _skip() -> void:
	Dialogue.hush()
	if epilogue:
		epilogue.queue_free()
	# Un fond à part : le noir des fondus est peut-être en plein mouvement.
	var curtain := ColorRect.new()
	curtain.color = Color("10163a")
	curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(curtain)
	ui.move_child(curtain, logo.get_index())
	_finish()


# --- Effets ----------------------------------------------------------------------

func _smoke(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	add_child(p)
	p.global_position = at + Vector3.UP * 0.6
	p.amount = 40
	p.lifetime = 3.2
	p.direction = Vector3.UP
	p.spread = 18.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.0
	p.gravity = Vector3(0.4, 0.5, 0)
	p.scale_amount_min = 0.9
	p.scale_amount_max = 1.6
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 2.4))
	p.scale_amount_curve = grow
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.31, 0.34, 0.75)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	p.mesh = mesh
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(0.4, 0.38, 0.4, 0.9), Color(0.6, 0.6, 0.62, 0.0)])
	p.color_ramp = fade


func _fire(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	add_child(p)
	p.global_position = at
	p.amount = 60
	p.lifetime = 0.8
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.2
	p.gravity = Vector3(0, 1.5, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.45
	p.scale_amount_min = 0.5
	p.scale_amount_max = 0.9
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	p.mesh = mesh
	var flame := Gradient.new()
	flame.colors = PackedColorArray([Color("fff27a"), Color("ff8a2a"), Color(0.9, 0.2, 0.1, 0.0)])
	flame.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	p.color_ramp = flame
	var light := OmniLight3D.new()
	light.light_color = Color("ff9a3c")
	light.light_energy = 2.0
	light.omni_range = 6.0
	add_child(light)
	light.global_position = at + Vector3.UP * 0.5


# --- Interface -------------------------------------------------------------------

func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 20
	add_child(ui)
	black = ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.hide()
	ui.add_child(black)
	logo = TextureRect.new()
	logo.texture = preload("res://assets/textures/logo_color.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.anchor_left = 0.5
	logo.anchor_right = 0.5
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var art := logo.texture.get_size() * 3.0
	logo.offset_left = -art.x * 0.5
	logo.offset_right = art.x * 0.5
	logo.offset_top = 48
	logo.offset_bottom = 48 + art.y
	logo.hide()
	ui.add_child(logo)
	# Zone des crédits sous le logo : le texte y monte et disparaît en haut de la zone.
	var clip := Control.new()
	clip.clip_contents = true
	clip.anchor_left = 0.5
	clip.anchor_right = 0.5
	clip.anchor_bottom = 1.0
	clip.offset_left = -360
	clip.offset_right = 360
	clip.offset_top = 290
	clip.offset_bottom = -10
	clip.hide()
	ui.add_child(clip)
	roll = VBoxContainer.new()
	roll.size.x = 720
	roll.add_theme_constant_override("separation", 6)
	clip.add_child(roll)
	for entry in CREDITS:
		var big := Ink.label(roll, entry[0], 34 if entry[1] != "" or entry[0] == "Fishotgun" else 26, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
		big.custom_minimum_size.x = 720
		Ink.stroke(big, 8)
		if entry[0] == "":
			big.custom_minimum_size.y = 30
		if entry[1] != "":
			var small := Ink.label(roll, entry[1], 20, Ink.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
			small.custom_minimum_size.x = 720
			Ink.stroke(small, 6)
			var gap := Control.new()
			gap.custom_minimum_size.y = 14
			roll.add_child(gap)
