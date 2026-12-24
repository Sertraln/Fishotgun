extends Node3D
## La fin de la fin. Derrière l'arbre de l'accident, le Don barre un nom dans son Lapinodex, sourit
## et referme le livre ; puis, une nuit, il laisse tomber un Fishodex devant un autre terrier.

const DON := preload("res://assets/models/don_magouille.glb")
const LAPINODEX := preload("res://assets/models/lapinodex.glb")
const FISHODEX := preload("res://assets/models/fishodex.glb")
const CAR := preload("res://assets/models/voiture_don.glb")
## Où l'on cherche la place de l'autre terrier, loin du premier.
const ELSEWHERE := Vector3(-122, 0, 20)
## Assez près pour que le Fishodex tombe sur le seuil.
const AT_DOOR := Vector3(0.95, 0, 6.0)

var world: Node3D
var cam: Camera3D
var don: Node3D
var book: Node3D
var _bits := {}
var _clock := 0.0


## Un modèle du jeu, avec sa matière et son contour.
func _cast(scene: PackedScene, parent: Node3D) -> Node3D:
	var made: Node3D = scene.instantiate()
	parent.add_child(made)
	Toon.apply(made)
	Toon.as_character(made)
	Toon.outline(made)
	return made


func _pause(time: float) -> void:
	await get_tree().create_timer(time).timeout


func _process(delta: float) -> void:
	_clock += delta
	if don and Game.motion:
		_bits.Corps.scale.y = 1.0 + 0.014 * sin(_clock * 2.1)
		_bits.Queue.rotation.y = 0.3 * sin(_clock * 1.6)


func _make_don(at: Vector3, toward: Vector3) -> void:
	don = _cast(DON, self)
	for id in ["Corps", "Queue", "BrasG", "BrasD", "Tete", "Chapeau"]:
		_bits[id] = don.find_child(id, true, false)
	var shadow := Toon.blob_shadow(1.9)
	shadow.position.y = 0.05
	don.add_child(shadow)
	don.global_position = at
	don.look_at(Vector3(toward.x, at.y, toward.z))


# --- Derrière l'arbre ----------------------------------------------------------------------

## La caméra quitte l'épave, contourne le tronc et le trouve là.
func behind_the_tree(w: Node3D, camera: Camera3D, tree: Vector3, heading: Vector3) -> void:
	world = w
	cam = camera
	var side := heading.cross(Vector3.UP)
	var ground := func(p: Vector3) -> Vector3:
		var h: Variant = world.ground_height(p.x, p.z, 80.0)
		return Vector3(p.x, h if h != null else tree.y, p.z)
	_clear_view(tree)
	_make_don(ground.call(tree + heading * 1.75), tree + heading * 8.0 + side * 2.4)
	book = _cast(LAPINODEX, don)
	for one in ["pruneau", "civet", "terrine", "moutarde"]:
		book.find_child("Barre_" + one, true, false).hide()
	_open_book()
	_bits.Tete.rotation.x = -0.3
	var from := cam.global_position
	var start := Vector2(from.x - tree.x, from.z - tree.z)
	var last := Vector2(heading.x, heading.z).normalized().rotated(0.32)
	var sweep := start.angle_to(last)
	# Par le côté où il y a le plus long à tourner : on ne le devine qu'au dernier moment.
	if absf(sweep) < 2.6:
		sweep -= signf(sweep) * TAU
	var circle := func(t: float):
		var flat := start.normalized().rotated(sweep * t) * lerpf(start.length(), 6.0, t)
		var p := Vector3(tree.x + flat.x, 0, tree.z + flat.y)
		p.y = lerpf(from.y, ground.call(p).y + 1.75, smoothstep(0.0, 1.0, t))
		cam.global_position = p
		cam.look_at(tree.lerp(don.global_position, smoothstep(0.5, 1.0, t)) + Vector3.UP * lerpf(1.2, 1.4, t))
		cam.fov = lerpf(55.0, 44.0, t)
		# Les témoins s'en vont dès qu'ils sortent du champ, ou que le sapin les cache : il est seul quand on le découvre.
		for one: Attention in get_tree().get_nodes_in_group(Attention.GROUP):
			var feet := one.who.global_position
			var trunk_at := Vector2(tree.x, tree.z)
			var masked := Geometry2D.get_closest_point_to_segment(trunk_at, Vector2(p.x, p.z), Vector2(feet.x, feet.z)).distance_to(trunk_at) < 0.5
			if masked or not (cam.is_position_in_frustum(feet) or cam.is_position_in_frustum(feet + Vector3.UP * 1.6)):
				one.who.hide()
	var turn := create_tween()
	turn.tween_method(circle, 0.0, 1.0, 5.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await turn.finished
	await _pause(0.9)
	await _strike(tree)
	await _grin()


## Les autres sapins ne doivent pas passer entre la caméra et lui.
func _clear_view(tree: Vector3) -> void:
	for lot in ["Trees", "Groves"]:
		for one: Node3D in world.get_node(lot).get_children():
			var far := Vector2(one.global_position.x - tree.x, one.global_position.z - tree.z).length()
			if far > 1.0 and far < 13.0:
				one.hide()


## Ouvert devant lui, les pages de son côté.
func _open_book() -> void:
	book.position = Vector3(-0.3, 0.72, -0.86)
	book.rotation = Vector3(-0.35, PI, 0)
	book.scale = Vector3.ONE * 0.8
	book.find_child("Couverture", true, false).rotation.y = -2.5


## Par-dessus son museau : la plume fait deux traits sur le portrait du lapin.
func _strike(tree: Vector3) -> void:
	# Ses branches basses passeraient devant les pages.
	var trunk: Array = world.get_node("Trees").get_children().filter(func(t): return t.global_position.distance_to(tree) < 1.0)
	for one: Node3D in trunk:
		one.hide()
	var pen: Node3D = book.find_child("Plume", true, false)
	var cross: Node3D = book.find_child("Barre_pruneau", true, false)
	var before := cam.global_transform
	var fov := cam.fov
	for id in ["Corps", "Queue", "BrasG", "BrasD", "Tete"]:
		_bits[id].hide()
	cam.fov = 34.0
	var look := book.to_global(Vector3(0.0, 0.44, 0))
	cam.look_at_from_position(book.to_global(Vector3(-0.02, 0.5, -2.15)), look)
	var closer := book.to_global(Vector3(0.09, 0.56, -1.15))
	var goal := Transform3D(Basis.IDENTITY, closer).looking_at(book.to_global(Vector3(0.1, 0.53, 0)))
	await _pause(1.3)
	create_tween().tween_property(cam, "global_transform", goal, 1.2).set_trans(Tween.TRANS_SINE)
	var middle := Vector3(0.13, 0.585, -0.1)
	await create_tween().tween_property(pen, "position", middle + Vector3(0.1, 0.11, 0), 1.2).set_trans(Tween.TRANS_SINE).finished
	await _pause(0.5)
	for stroke in 2:
		var away := 1.0 if stroke == 0 else -1.0
		pen.position = middle + Vector3(0.1 * away, 0.11, 0)
		Music.sfx("lever")
		await create_tween().tween_property(pen, "position", middle + Vector3(-0.1 * away, -0.11, 0), 0.17).finished
		cross.show()
		# Un trait puis l'autre : la croix se remplit en deux fois.
		cross.scale = Vector3(0.45, 1, 1) if stroke == 0 else Vector3.ONE
		await _pause(0.24)
	Music.sfx("knock")
	await create_tween().tween_property(pen, "position", middle + Vector3(-0.42, 0.16, -0.05), 0.5).set_trans(Tween.TRANS_SINE).finished
	await _pause(1.1)
	for id in ["Corps", "Queue", "BrasG", "BrasD", "Tete"]:
		_bits[id].show()
	for one: Node3D in trunk:
		one.show()
	cam.global_transform = before
	cam.fov = fov


## Il relève la tête, sourit de toutes ses dents, et claque le livre.
func _grin() -> void:
	var front := -don.global_basis.z.normalized()
	var face := don.global_position + Vector3.UP * 1.72
	var near := Transform3D(Basis.IDENTITY, face + front * 3.7 + Vector3.UP * 0.12).looking_at(face - Vector3.UP * 0.1)
	create_tween().tween_property(cam, "global_transform", near, 1.5).set_trans(Tween.TRANS_SINE)
	create_tween().tween_property(cam, "fov", 36.0, 1.5)
	await create_tween().tween_property(_bits.Tete, "rotation", Vector3(0.12, 0, 0.1), 0.9).set_trans(Tween.TRANS_SINE).finished
	_glint()
	Music.cue(1320, 1.2)
	# Trois petits rires, épaules comprises.
	for i in 3:
		var laugh := create_tween()
		laugh.tween_property(_bits.Tete, "position:y", _bits.Tete.position.y + 0.05, 0.08)
		laugh.tween_property(_bits.Tete, "position:y", _bits.Tete.position.y, 0.1)
		await laugh.finished
	await _pause(0.9)
	await create_tween().tween_property(book.find_child("Couverture", true, false), "rotation:y", 0.0, 0.24).set_ease(Tween.EASE_IN).finished
	Music.sfx("slam")
	await _pause(0.35)
	# Sous le manteau, et on n'en parle plus.
	await create_tween().tween_property(book, "scale", Vector3.ONE * 0.02, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN).finished
	book.queue_free()
	await _pause(0.8)


## L'éclat du monocle.
func _glint() -> void:
	var star := Sprite3D.new()
	star.texture = preload("res://assets/ui/eclat.png")
	star.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	star.no_depth_test = true
	star.pixel_size = 0.6 / star.texture.get_width()
	don.add_child(star)
	star.position = Vector3(0.42, 1.98, -0.95)
	var flash := create_tween()
	flash.tween_property(star, "scale", Vector3.ONE, 0.16).from(Vector3.ONE * 0.05)
	flash.tween_property(star, "scale", Vector3.ONE * 0.05, 0.4)
	flash.tween_callback(star.queue_free)


# --- L'autre terrier ---------------------------------------------------------------------

## Pendant que l'écran est noir : le décor, la nuit, la voiture qui attend. Rend le terrier.
func set_the_night() -> Node3D:
	don.queue_free()
	Game.time_of_day = 22.5
	var home := Node3D.new()
	add_child(home)
	home.global_position = world._nearest_land(ELSEWHERE)
	Burrow.mound(home, Color("3f7fb5"))
	_clear_view(home.global_position)
	var car := _cast(CAR, home)
	car.name = "Voiture"
	car.position = Vector3(6.6, 0, 6.2)
	car.rotation.y = -PI / 2.0 + 0.25
	for s: float in [-0.8, 0.8]:
		Props.part(car, "ball", Vector3(s, 1.15, -3.0), Vector3.ONE * 0.42, Color("fff2c0"), true)
	Props.lamp(car, Vector3(0, 1.4, -4.6), Color("ffe9b0"), 9.0, 2.2)
	Props.lamp(home, Vector3(0.4, 3.2, 7.4), Color("aebcff"), 8.0, 0.9)
	_make_don(home.to_global(AT_DOOR), home.global_position)
	var gift := _cast(FISHODEX, home)
	gift.name = "Cadeau"
	gift.position = AT_DOOR + Vector3(-0.42, 0.95, -0.55)
	gift.rotation.y = PI
	gift.scale = Vector3.ONE * 0.85
	cam.fov = 46.0
	cam.look_at_from_position(home.to_global(Vector3(-3.4, 1.5, 11.6)), home.to_global(Vector3(1.0, 1.35, 4.6)))
	return home


func drop_the_gift(home: Node3D) -> void:
	var gift: Node3D = home.get_node("Cadeau")
	var car: Node3D = home.get_node("Voiture")
	await _pause(1.7)
	# Il ouvre simplement la main.
	var fall := create_tween()
	fall.tween_property(gift, "position", Vector3(gift.position.x, 0.2, gift.position.z), 0.34).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall.parallel().tween_property(gift, "rotation", Vector3(PI / 2.0, PI, 0.35), 0.34)
	await fall.finished
	Music.sfx("knock")
	var bounce := create_tween()
	bounce.tween_property(gift, "position:y", 0.38, 0.1).set_ease(Tween.EASE_OUT)
	bounce.tween_property(gift, "position:y", 0.2, 0.12).set_ease(Tween.EASE_IN)
	await _pause(0.9)
	# Un coup de chapeau à la porte close.
	var hat: Node3D = _bits.Chapeau
	var up := hat.position.y
	var salute := create_tween()
	salute.tween_property(hat, "position:y", up + 0.3, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	salute.tween_interval(0.35)
	salute.tween_property(hat, "position:y", up, 0.2)
	await salute.finished
	await _walk(home, car.position + Vector3(-1.2, 0, 1.6))
	don.hide()
	Music.sfx("slam")
	await _pause(0.5)
	Music.sfx("bus")
	await _drive_off(car)
	# Une lumière s'allume : quelqu'un a entendu.
	Props.lamp(home, Vector3(0, 1.6, 5.2), Color("ffd27a"), 6.0, 2.6)
	await _pause(1.6)


func _walk(home: Node3D, to: Vector3) -> void:
	var from := don.position - home.position
	var way := to - from
	await create_tween().tween_property(don, "rotation:y", atan2(-way.x, -way.z), 0.35).finished
	var steps := roundi(way.length() / 0.62)
	var stride := func(t: float):
		don.position = home.position + from.lerp(to, t) + Vector3.UP * 0.07 * absf(sin(t * PI * steps))
		don.rotation.z = 0.07 * sin(t * PI * steps)
	await create_tween().tween_method(stride, 0.0, 1.0, way.length() / 2.3).finished


func _drive_off(car: Node3D) -> void:
	var from := car.position
	var ahead := -car.basis.z.normalized()
	var wheels := car.find_children("Roue*", "MeshInstance3D", true, false)
	var roll := func(way: float):
		car.position = from + ahead * way + Vector3.UP * 0.02 * sin(way * 9.0)
		for wheel: Node3D in wheels:
			wheel.rotation.x = -way / 0.62
	await create_tween().tween_method(roll, 0.0, 26.0, 2.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).finished
	car.hide()
