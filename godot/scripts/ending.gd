extends Node3D
## Scène de fin (scénario de l'équipe) :
## 1. le Fishobus arrive à l'arrêt de la boutique ;
## 2. dans le bus, le lapin assis regarde le monde défiler par la vitre, sur « Road Story » ;
## 3. écran noir, la musique se coupe, crissement de pneus puis crash ;
## 4. plan aérien du bus encastré dans un arbre, fumée et feu ; la caméra recule
##    et s'élève, le logo apparaît dans le ciel et les crédits défilent dessous,
##    sur « The Bus Crashed ».
## Entre l'épave et les crédits : le Don derrière l'arbre, puis l'autre terrier (epilogue.gd).

signal finished

const ROAD_STORY := "res://assets/music/road_story.mp3"
const BUS_CRASHED := "res://assets/music/the_bus_crashed.mp3"
const RABBIT := "res://assets/models/player_rounded.glb"
const MOTOR := "res://assets/sfx/bus_motor.mp3"
const CRASH := "res://assets/sfx/bus_crash.mp3"
## Hauteur entre le centre du bus et le bas des roues.
const RIDE_HEIGHT := 1.18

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
var _skippable := false
var _done := false
var _saved_hour := 0.0
var _focus := Vector3.ZERO
var _cam_base := Vector3.ZERO
var _motor: AudioStreamPlayer


func play(w: Node3D) -> void:
	world = w
	_saved_hour = Game.time_of_day
	Game.time_of_day = 17.4
	_build_ui()
	cam = Camera3D.new()
	cam.fov = 55
	add_child(cam)
	_pick_route()
	await _arrival()
	await _ride()
	await _blackout()
	await _crash()
	_finish()


# --- Trajet --------------------------------------------------------------------

## Le bus part de l'arrêt de la boutique et finit dans un arbre, 35 à 90 m plus loin,
## par un trajet entièrement sur la terre ferme.
func _pick_route() -> void:
	start = world.bus_stops[0].global_position if world.bus_stops.size() > 0 else world.SHOP_POS
	var best: Node3D = null
	var best_score := INF
	for t: Node3D in world.get_node("Trees").get_children():
		var d := Vector2(t.global_position.x - start.x, t.global_position.z - start.z).length()
		if d < 35.0 or d > 90.0 or not _dry_line(start, t.global_position):
			continue
		var score := absf(d - 55.0)
		if score < best_score:
			best_score = score
			best = t
	crash_tree = best
	var target: Vector3 = best.global_position if best else start + Vector3(50, 0, 0)
	heading = Vector3(target.x - start.x, 0, target.z - start.z).normalized()


func _dry_line(a: Vector3, b: Vector3) -> bool:
	var steps := int(a.distance_to(b) / 3.0)
	for i in steps:
		var p := a.lerp(b, float(i) / steps)
		var h: Variant = world.ground_height(p.x, p.z, 80.0)
		if h == null or h < world.water_level(p.x, p.z) + 0.2:
			return false
		# Le bus ne traverse ni la boutique ni le casino.
		if i > 2 and (p.distance_to(world.SHOP_POS) < 9.0 or p.distance_to(world.CASINO_POS) < 11.0):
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
	bus = preload("res://scripts/fishobus.gd").new()
	add_child(bus)
	cam.make_current()
	world.player.hide()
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
	await get_tree().create_timer(1.3).timeout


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
	Props.part(inside, "box", Vector3(0, -0.45, 0), Vector3(4.0, 0.1, 1.5), Color("8a5a3c"))
	Props.part(inside, "box", Vector3(0, 1.45, 0), Vector3(4.0, 0.1, 1.5), pink)
	Props.part(inside, "box", Vector3(0, 0.5, 0.75), Vector3(4.0, 2.0, 0.08), pink)
	for x in [-2.0, 2.0]:
		Props.part(inside, "box", Vector3(x, 0.5, 0), Vector3(0.08, 2.0, 1.5), pink)
	# Paroi côté vitre, percée d'une grande fenêtre à côté du lapin.
	Props.part(inside, "box", Vector3(0, -0.12, -0.75), Vector3(4.0, 0.62, 0.08), wall)
	Props.part(inside, "box", Vector3(0, 1.3, -0.75), Vector3(4.0, 0.3, 0.08), wall)
	Props.part(inside, "box", Vector3(-0.95, 0.6, -0.75), Vector3(2.1, 1.2, 0.08), wall)
	Props.part(inside, "box", Vector3(1.85, 0.6, -0.75), Vector3(0.3, 1.2, 0.08), wall)
	Props.part(inside, "box", Vector3(0.9, 0.19, -0.74), Vector3(1.7, 0.06, 0.12), Color("fff4d8"))
	for x in [0.1, 1.7]:
		Props.part(inside, "box", Vector3(x, 0.6, -0.74), Vector3(0.08, 1.2, 0.12), Color("fff4d8"))
	# Lumière douce dans le bus pour ne pas avoir le visage dans l'ombre.
	Props.lamp(inside, Vector3(-0.2, 0.9, 0.0), Color("fff0e0"), 3.0, 1.1)
	# Banquette tournée vers l'avant du bus (l'avant est du côté +X).
	Props.part(inside, "box", Vector3(0.72, -0.25, -0.4), Vector3(0.7, 0.16, 0.6), Color("3e7167"))
	Props.part(inside, "box", Vector3(0.33, 0.1, -0.4), Vector3(0.14, 0.75, 0.6), Color("3e7167"))
	var rabbit: Node3D = (load(RABBIT) as PackedScene).instantiate()
	inside.add_child(rabbit)
	rabbit.scale = Vector3.ONE * 0.6
	var gun := rabbit.find_child("Shotgun", true, false)
	if gun:
		gun.hide()
	Toon.apply(rabbit)
	Toon.as_character(rabbit)
	# Assis face à la route, la tête un peu tournée vers la vitre.
	rabbit.rotation.y = -PI / 2.0 + 0.35
	SitPose.freeze(rabbit, true)
	SitPose.apply(rabbit, true)
	# Le dessous du corps posé sur l'assise (dessus à -0,17), genoux au bord de la banquette.
	rabbit.position = Vector3(0.86, -0.17 - (SitPose.BASE + 0.015) * 0.6, -0.38)
	# Gros plan sur le buste, de face, depuis l'avant du bus ; la vitre occupe le tiers droit.
	cam.reparent(inside, false)
	cam.fov = 50
	cam.position = Vector3(1.94, 0.4, 0.05)
	cam.look_at(inside.to_global(Vector3(0.72, 0.26, -0.4)), Vector3.UP)
	cam.rotate_object_local(Vector3.UP, -0.32)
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
	await get_tree().create_timer(1.6).timeout
	Music.play_file(CRASH, 4.0, 1.0, false, 0.32)
	Music.play_file(CRASH, -2.0, 0.72, false, 0.32)
	await get_tree().create_timer(0.56).timeout
	Music.sfx("crash")
	# Un éclair blanc d'une image, puis le noir.
	black.color = Color(1, 0.95, 0.9)
	await get_tree().create_timer(0.05).timeout
	black.color = Color(0.35, 0.02, 0.0)
	await get_tree().create_timer(0.07).timeout
	black.color = Color.BLACK
	await get_tree().create_timer(2.2).timeout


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
	# Derrière le bus, assez bas pour voir la tête de ceux qui accourent ; puis la caméra recule et s'élève.
	var focus := bus.global_position
	_focus = focus
	_pull_back(0.0)
	cam.make_current()
	_skippable = true
	var fade := create_tween()
	fade.tween_property(black, "color:a", 0.0, 1.2)
	fade.tween_callback(black.hide)
	# On reste quelques secondes sur l'épave avant de découvrir qui regardait.
	await get_tree().create_timer(3.4).timeout
	var epilogue := preload("res://scripts/epilogue.gd").new()
	add_child(epilogue)
	await epilogue.behind_the_tree(world, cam, tree_pos, heading)
	await _shade(1.0, 1.1)
	var home := epilogue.set_the_night() as Node3D
	await get_tree().create_timer(0.8).timeout
	_shade(0.0, 1.2)
	await epilogue.drop_the_gift(home)
	# La caméra recule depuis cette porte-là.
	_focus = home.global_position + Vector3(0, 0, 4.0)
	heading = Vector3.FORWARD
	var view := cam.global_transform
	_pull_back(0.0)
	var settle := cam.global_transform
	cam.global_transform = view
	create_tween().tween_property(cam, "fov", 55.0, 2.0)
	await create_tween().tween_property(cam, "global_transform", settle, 2.0).set_trans(Tween.TRANS_SINE).finished
	var pull := create_tween()
	pull.tween_method(_pull_back, 0.0, 1.0, 11.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await pull.finished
	logo.show()
	logo.modulate.a = 0.0
	create_tween().tween_property(logo, "modulate:a", 1.0, 1.5)
	await get_tree().create_timer(1.0).timeout
	await _roll_credits()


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


func _pull_back(t: float) -> void:
	var up := lerpf(5.2, 26.0, t)
	var back := lerpf(8.2, 38.0, t)
	cam.global_position = _focus - heading * back + Vector3.UP * up
	# En fin de mouvement, la caméra se relève pour laisser le ciel au logo.
	cam.look_at(_focus + Vector3.UP * lerpf(0.0, 22.0, t * t), Vector3.UP)


func _roll_credits() -> void:
	var clip: Control = roll.get_parent()
	clip.show()
	await get_tree().process_frame
	roll.position.y = clip.size.y
	var travel := clip.size.y + roll.size.y
	var tw := create_tween()
	tw.tween_property(roll, "position:y", -roll.size.y, travel / 38.0)
	await tw.finished
	await get_tree().create_timer(1.5).timeout


func _finish() -> void:
	if _done:
		return
	_done = true
	Game.time_of_day = _saved_hour
	finished.emit()


func _unhandled_input(event: InputEvent) -> void:
	# Échap passe directement à la fin, une fois le crash montré.
	if _skippable and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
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
