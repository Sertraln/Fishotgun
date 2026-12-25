extends Node3D
## La fin de la fin. Derrière l'arbre de l'accident, où il attendait depuis le début, le Don barre toute
## la famille dans son Lapinodex, ricane et referme le livre. Son GPS (don_gps.gd) montre le village suivant ; il roule
## de nuit (voyage.gd) jusqu'à une autre ville (garenne.gd), prend un Fishodex dans une malle qui en est pleine,
## le laisse tomber devant un terrier, repart, et quelqu'un ramasse le livre.

const LAPINODEX := preload("res://assets/models/lapinodex.glb")
const FISHODEX := preload("res://assets/models/fishodex.glb")
const CAR := preload("res://assets/models/voiture_don.glb")
const NEIGHBOUR := preload("res://assets/models/cannelle.glb")
## À côté du paillasson, de profil pour la caméra ; le livre tombe juste devant la porte.
const AT_DOOR := Vector3(1.75, 0, 5.15)
const ON_MAT := Vector3(0.5, 0.2, 5.55)
## Sa place sur la banquette (repère de la voiture), et sa taille une fois tassé dedans.
const SEAT := Vector3(-0.04, 0.62, 0.30)
const SEATED := 0.8
## Le volant, vu de sa place (repère du Don), et la malle à l'arrière (repère de la voiture).
const WHEEL := Vector3(-0.44, 0.94, -0.67)
const TRUNK := Vector3(0, 1.44, 2.98)
## Ce qu'il roule dans la rue avant de se garer.
const ARRIVAL := 26.0
## Les deux traits de la croix dans son image (tools/carnets.py, cross()).
const STROKES := [[Vector2(0.047, 0.079), Vector2(0.953, 0.936)], [Vector2(0.942, 0.057), Vector2(0.053, 0.914)]]
## Le verre de son monocle et par où il regarde (repère du Don).
const MONOCLE := Vector3(0.300, 1.952, -0.380)
const MONOCLE_WAY := Vector3(0.253, 0.244, -0.937)

## Le voisin a vu le livre : la caméra peut s'en aller.
signal found

var world: Node3D
var cam: Camera3D
var don: Don
var book: Node3D
var _cover: Node3D
var _cross: MeshInstance3D
var _ink: ShaderMaterial
## La pointe de la plume, vue de la main qui la tient.
var _nib := Vector3.ZERO
var _tree := Vector3.ZERO
var _heading := Vector3.ZERO
var _road: Voyage
var _move: Tween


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


func _make_don(at: Vector3, toward: Vector3) -> void:
	don = Don.new()
	add_child(don)
	don.global_position = at
	don.look_at(Vector3(toward.x, at.y, toward.z))


# --- Derrière l'arbre ----------------------------------------------------------------------

func _ground(p: Vector3) -> Vector3:
	var h: Variant = world.ground_height(p.x, p.z, 80.0)
	return Vector3(p.x, h if h != null else _tree.y, p.z)


## Pendant l'écran noir : il est déjà à sa place, livre ouvert, quand l'image revient sur l'épave.
func lie_in_wait(w: Node3D, camera: Camera3D, tree: Vector3, heading: Vector3) -> void:
	world = w
	cam = camera
	_tree = tree
	_heading = heading
	_clear_view(tree)
	_make_don(_ground(tree + heading * 1.75), tree + heading * 8.0 + heading.cross(Vector3.UP) * 2.4)
	_open_book()


## La caméra quitte l'épave, contourne le tronc et le trouve là. « focus » : ce qu'elle regardait.
func behind_the_tree(focus: Vector3) -> void:
	var tree := _tree
	var from := cam.global_position
	var fov := cam.fov
	var start := Vector2(from.x - tree.x, from.z - tree.z)
	var last := Vector2(_heading.x, _heading.z).normalized().rotated(0.32)
	var sweep := start.angle_to(last)
	# Par le côté où il y a le plus long à tourner : on ne le devine qu'au dernier moment.
	if absf(sweep) < 2.6:
		sweep -= signf(sweep) * TAU
	var circle := func(t: float):
		var flat := start.normalized().rotated(sweep * t) * lerpf(start.length(), 6.0, t)
		var p := Vector3(tree.x + flat.x, 0, tree.z + flat.y)
		p.y = lerpf(from.y, _ground(p).y + 1.75, smoothstep(0.0, 1.0, t))
		cam.global_position = p
		# Elle part exactement du plan de l'épave, puis son regard glisse vers le tronc, et vers lui.
		var aim := focus.lerp(tree + Vector3.UP * 1.2, smoothstep(0.0, 0.45, t))
		cam.look_at(aim.lerp(don.global_position + Vector3.UP * 1.4, smoothstep(0.45, 1.0, t)))
		cam.fov = lerpf(fov, 44.0, t)
		# Les témoins s'en vont dès qu'ils sortent du champ, ou que le sapin les cache : il est seul quand on le découvre.
		for one: Attention in get_tree().get_nodes_in_group(Attention.GROUP):
			var feet := one.who.global_position
			var trunk_at := Vector2(tree.x, tree.z)
			var masked := Geometry2D.get_closest_point_to_segment(trunk_at, Vector2(p.x, p.z), Vector2(feet.x, feet.z)).distance_to(trunk_at) < 0.5
			if masked or not (cam.is_position_in_frustum(feet) or cam.is_position_in_frustum(feet + Vector3.UP * 1.6)):
				one.who.hide()
	var turn := create_tween()
	turn.tween_method(circle, 0.0, 1.0, 5.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await turn.finished
	await don.speak("Et une famille de plus…")
	await _strike(tree)
	await _gloat()


## Les autres sapins ne doivent pas passer entre la caméra et lui.
func _clear_view(tree: Vector3) -> void:
	for lot in ["Trees", "Groves"]:
		for one: Node3D in world.get_node(lot).get_children():
			var far := Vector2(one.global_position.x - tree.x, one.global_position.z - tree.z).length()
			if far > 1.0 and far < 13.0:
				one.hide()


## Ouvert devant lui, posé sur son poing gauche, les pages vers ses yeux.
func _open_book() -> void:
	book = LAPINODEX.instantiate()
	_cross = book.find_child("Barre_petits", true, false)
	_ink = ShaderMaterial.new()
	_ink.shader = preload("res://shaders/ink_stroke.gdshader")
	_ink.set_shader_parameter("ink", (_cross.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture)
	for i in 2:
		_ink.set_shader_parameter(["first", "second"][i], Vector4(STROKES[i][0].x, STROKES[i][0].y, STROKES[i][1].x, STROKES[i][1].y))
	don.carry(book)
	Toon.apply(book)
	Toon.as_character(book)
	Toon.outline(book)
	_cross.material_override = _ink
	book.transform = Transform3D(Basis.from_euler(Vector3(0.9, PI, 0)).scaled(Vector3.ONE * 0.8), Vector3(0.264, 0.755, -0.62))
	_cover = book.find_child("Couverture", true, false)
	_cover.rotation.y = -2.75
	# Le poing sous la tranche du bas : ni la manche ni les doigts n'entrent dans le livre.
	don.arms.G.now = Limb.Pose.new(Vector3(-0.08, 0.56, -0.68), Vector3(0.25, 0.7, -0.75), Vector3.LEFT, Vector3(-0.6, -1.4, 0.2))
	don.gaze = Vector3(-0.16, 0, 0)
	don.squint = 0.35
	don.steady = true


## Un point du livre, « high » mètres au-dessus de la page (repère du buste du Don).
func _leaf(x: float, y: float, high := 0.0) -> Vector3:
	return book.transform * Vector3(x, y, -0.0665) - book.basis.z.normalized() * high


## Un point de la croix, donné dans son image.
func _mark(p: Vector2, high := 0.0) -> Vector3:
	var box := _cross.get_aabb()
	return _leaf(_cross.position.x + box.end.x - p.x * box.size.x, _cross.position.y + box.end.y - p.y * box.size.y, high)


## La main droite quand la pointe de la plume est en « at » : toujours du même angle, sous la pointe, pour voir l'encre.
func _writing(at: Vector3) -> Limb.Pose:
	var made := Limb.Pose.new(at, Vector3(-0.6, 0.85, -0.03), Vector3(0.6, 0.44, 0.67), Vector3(1, -0.2, 0.5))
	made.wrist = at - Basis(made.turn) * _nib
	return made


## Par-dessus son épaule : il décroche la plume du livre et raye la photo de famille, d'un trait puis de l'autre.
func _strike(tree: Vector3) -> void:
	# Ses branches basses passeraient devant les pages.
	var trunk: Array = world.get_node("Trees").get_children().filter(func(t): return t.global_position.distance_to(tree) < 1.0)
	for one: Node3D in trunk:
		one.hide()
	var before := cam.global_transform
	var fov := cam.fov
	don.bits.Tete.hide()
	var body: Node3D = book.get_parent()
	var up := (body.global_basis * book.basis.y).normalized()
	var view := func(at: Vector3, from: Vector3) -> Transform3D:
		return Transform3D(Basis.IDENTITY, body.to_global(from)).looking_at(body.to_global(at), up)
	cam.fov = 36.0
	var photo := _cross.position + _cross.get_aabb().get_center()
	cam.global_transform = view.call(_leaf(photo.x, photo.y - 0.08), _leaf(photo.x, photo.y - 0.10, 1.35))
	var near: Transform3D = view.call(_leaf(photo.x, photo.y - 0.02), _leaf(photo.x, photo.y - 0.05, 1.05))
	create_tween().tween_property(cam, "global_transform", near, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Il prend la plume dans son étui, au bord du livre.
	var pen: Node3D = book.find_child("Plume", true, false)
	var slot := pen.transform
	var arm: Limb = don.arms.D
	var tall := book.basis.y.normalized()
	var taking := Don.holding(book.transform * pen.position + tall * 0.32, Vector3(-1, 0, 0), tall, Vector3(1, -0.4, 0.4))
	don.cane_held = false
	await arm.to(don, taking, 0.8, Vector3(0.1, 0.12, 0.05)).finished
	await get_tree().process_frame
	don.grip(pen, "D")
	_nib = (don.held[pen][1] as Transform3D) * Vector3(0, -0.05, 0)
	Music.foley("etoffe", -14.0, 1.5)
	await arm.to(don, _writing(_mark(STROKES[0][0], 0.07)), 0.9, book.basis.z.normalized() * -0.16).finished
	await _pause(0.25)
	for i in 2:
		var a: Vector2 = STROKES[i][0]
		var b: Vector2 = STROKES[i][1]
		if i:
			await arm.to(don, _writing(_mark(a, 0.05)), 0.34, book.basis.z.normalized() * -0.05).finished
		await arm.to(don, _writing(_mark(a, 0.004)), 0.12).finished
		Music.foley("plume", 0.0, 1.0 - 0.12 * i)
		# L'encre sort exactement sous la pointe.
		await create_tween().tween_method(func(t: float):
			arm.now = _writing(_mark(a.lerp(b, t), 0.004))
			_ink.set_shader_parameter("drawn", i + t), 0.0, 1.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT).finished
	create_tween().tween_method(func(v: float): _ink.set_shader_parameter("drawn", v), 2.0, 2.4, 0.5)
	await arm.to(don, _writing(_mark(STROKES[1][1], 0.12)), 0.3).finished
	await _pause(0.45)
	await arm.to(don, taking, 0.6, book.basis.z.normalized() * -0.14).finished
	don.held.erase(pen)
	pen.transform = slot
	Music.sfx("knock")
	_take_the_cane()
	await _pause(0.35)
	don.bits.Tete.show()
	for one: Node3D in trunk:
		one.show()
	cam.global_transform = before
	cam.fov = fov


func _take_the_cane() -> void:
	await don.gesture("D", "canne", 0.7, Vector3(0.12, 0.05, 0.05)).finished
	don.cane_held = true


## Il relève la tête, promet le paradis, ricane, et claque le livre d'une seule main.
func _gloat() -> void:
	var front := -don.global_basis.z.normalized()
	var face := don.global_position + Vector3.UP * 1.72
	var near := Transform3D(Basis.IDENTITY, face + front * 3.9 + Vector3.UP * 0.1).looking_at(face - Vector3.UP * 0.22)
	create_tween().tween_property(cam, "global_transform", near, 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	create_tween().tween_property(cam, "fov", 36.0, 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _pause(0.5)
	don.gaze = Vector3(0.10, 0, 0.07)
	don.squint = 0.4
	await _pause(0.7)
	await don.speak("Le paradis vous attend au Terminus…")
	_glint()
	await _pause(0.95)
	don.steady = false
	await don.laugh(8)
	await _pause(0.3)
	don.gaze = Vector3(-0.1, 0, 0.03)
	var closing := create_tween()
	closing.tween_property(_cover, "rotation:y", -2.95, 0.16).set_ease(Tween.EASE_OUT)
	closing.tween_property(_cover, "rotation:y", 0.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await closing.finished
	Music.sfx("slam")
	await _pause(0.3)
	# Sous le manteau, et on n'en parle plus.
	don.grip(book, "G")
	Music.foley("etoffe", -4.0)
	var place: Transform3D = don.held[book][1]
	var tuck := create_tween()
	tuck.tween_interval(0.25)
	tuck.tween_method(func(k: float): don.held[book][1] = Transform3D(place.basis * k, place.origin * k), 1.0, 0.03, 0.45)
	await don.gesture("G", "revers", 0.75).finished
	don.held.erase(book)
	book.queue_free()
	don.gaze = Vector3.ZERO
	await _pause(0.2)
	don.flip_coin()
	await _pause(0.95)


## L'éclat du monocle : un reflet traverse le verre, et une étoile éclate à son bord.
func _glint() -> void:
	var head: Node3D = don.bits.Tete
	var made := func(size: float, at: Vector3) -> MeshInstance3D:
		var view := MeshInstance3D.new()
		view.mesh = QuadMesh.new()
		view.mesh.size = Vector2.ONE * size
		view.material_override = ShaderMaterial.new()
		view.material_override.shader = preload("res://shaders/eclat.gdshader")
		# Un tween ne voit un réglage du shader qu'une fois celui-ci posé.
		for id in ["at", "turn"]:
			view.material_override.set_shader_parameter(id, 0.0)
		# Après le verre, transparent lui aussi.
		view.material_override.render_priority = 5
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head.add_child(view)
		view.position = at - head.position
		return view
	var shine: MeshInstance3D = made.call(0.31, MONOCLE + MONOCLE_WAY * 0.05)
	shine.basis = Basis.looking_at(-MONOCLE_WAY)
	shine.material_override.set_shader_parameter("star", false)
	var star: MeshInstance3D = made.call(0.95, MONOCLE + MONOCLE_WAY * 0.06 + Vector3(0.09, 0.11, 0))
	var flash := create_tween()
	flash.tween_property(shine.material_override, "shader_parameter/at", 1.0, 0.42).from(0.0).set_trans(Tween.TRANS_SINE)
	flash.tween_callback(Music.cue.bind(1320, 1.2))
	flash.parallel().tween_property(star.material_override, "shader_parameter/turn", 0.7, 1.0).from(-0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	flash.parallel().tween_property(star.material_override, "shader_parameter/at", 1.0, 0.18).from(0.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for one: Array in [[0.45, 0.16], [0.7, 0.12], [0.0, 0.4]]:
		flash.tween_property(star.material_override, "shader_parameter/at", one[0], one[1]).set_trans(Tween.TRANS_SINE)
	flash.tween_callback(shine.queue_free)
	flash.tween_callback(star.queue_free)


# --- La route -----------------------------------------------------------------------------

## Sa voiture, phares allumés. Rend le modèle.
func _car(parent: Node3D, at: Vector3, turn: float) -> Node3D:
	var car := _cast(CAR, parent)
	car.name = "Voiture"
	car.position = at
	car.rotation.y = turn
	for s: float in [-0.66, 0.66]:
		Props.part(car, "ball", Vector3(s, 1.386, -2.52), Vector3.ONE * 0.36, Color("fff2c0"), true)
	Props.lamp(car, Vector3(0, 1.4, -4.6), Color("ffe9b0"), 9.0, 2.2)
	return car


## Le Don à sa place, les deux mains sur le volant.
func _driver(car: Node3D) -> void:
	don = Don.new()
	car.add_child(don)
	don.transform = Transform3D(Basis.from_scale(Vector3.ONE * SEATED), SEAT)
	don.sit(0.0)
	don.bits.Chapeau.scale.y = 0.36
	don.cane_held = false
	don.squint = 0.3
	_steer()


func _steer() -> void:
	for side: String in ["G", "D"]:
		var s := 1.0 if side == "D" else -1.0
		don.arms[side].now = Don.holding(WHEEL + Vector3(0.26 * s, 0.06, 0), Vector3(-0.3 * s, 0.45, -1), Vector3(-0.2 * s, 1, 0.3), Vector3(s, -0.8, 0.3))


## La voiture avance de tant de mètres, roues comprises ; « dusty » : ses roues soulèvent la neige.
func _roll(car: Node3D, far: float, time: float, trans := Tween.TRANS_LINEAR, ease_type := Tween.EASE_IN, dusty := false) -> Tween:
	var from := car.position
	var ahead := -car.basis.z.normalized()
	var wheels := car.find_children("Roue*", "MeshInstance3D", true, false)
	var puffed := [0]
	# Lié à la voiture : il s'arrête si le décor disparaît avant la fin.
	var tw := car.create_tween()
	tw.tween_method(func(way: float):
		car.position = from + ahead * way + Vector3.UP * 0.02 * sin(way * 9.0)
		for wheel: Node3D in wheels:
			wheel.rotation.x = -way / 0.62
		if dusty and way < 15.0 and way > puffed[0] * 1.1 + 0.05:
			puffed[0] += 1
			for s: float in [-1.16, 1.16]:
				_dust(car.get_parent(), car.position + car.basis * Vector3(s, 0.1, 2.4), 3, 0.7, 1.3), 0.0, far, time).set_trans(trans).set_ease(ease_type)
	return tw


## Pendant que l'écran est noir : il est au volant, à l'arrêt, et son GPS vient de s'allumer.
func set_the_road() -> void:
	don.queue_free()
	Game.time_of_day = 21.4
	_road = Voyage.new()
	add_child(_road)
	_road.global_position = Voyage.FAR
	var car := _car(_road, Vector3(-234, 0, Voyage.LANE), -PI / 2.0)
	_driver(car)
	# Vu de ses yeux : il ne reste de lui que ses bras.
	for id in ["Corps", "Tete", "Queue"]:
		don.bits[id].hide()
	var gps := DonGps.new()
	car.add_child(gps)
	gps.position = Vector3(0.22, 1.86, -0.42)
	gps.rotation = Vector3(-0.24, 0.05, 0)
	Props.lamp(car, Vector3(0.3, 2.0, -0.1), Color("d8ecc0"), 2.4, 1.6)
	_cut(_shot(car, Vector3(0.24, 2.08, 0.40), Vector3(0.22, 1.90, -0.42)), 52.0)


## Le GPS, puis trois plans de route : le panneau, le Don au volant pendant que la neige arrive, la ville toute proche.
func take_the_road() -> void:
	var car: Node3D = _road.get_node("Voiture")
	var gps: DonGps = car.get_node("GPS")
	_glide(_shot(car, Vector3(0.23, 2.02, 0.21), Vector3(0.22, 1.85, -0.42)), 3.2)
	await gps.tell()
	# Il valide, et démarre.
	var go := don.global_transform.affine_inverse() * gps.to_global(DonGps.button(2))
	var push := Don.holding(go + Vector3(0.02, -0.10, 0.10), Vector3(-0.1, 0.5, -1), Vector3(-1, 0.3, 0), Vector3(1, -0.6, 0.3))
	await don.arms.D.to(don, push, 0.5, Vector3(0.05, 0.05, 0.1)).finished
	Music.sfx("knock")
	gps.write("C'est parti !")
	await _pause(0.55)
	Music.sfx("bus")
	Music.play_cutscene("res://assets/music/flying_away_bossa.mp3")
	for id in ["Corps", "Tete", "Queue"]:
		don.bits[id].show()
	gps.queue_free()
	_steer()
	# Le panneau, seul dans la nuit ; puis les phares.
	_cut(_shot(_road, Voyage.FIRST + Vector3(2.4, 1.15, 4.7), Voyage.FIRST + Vector3(-0.6, 1.55, -3.7)), 48.0)
	car.position = Voyage.FIRST + Vector3(-40, 0, Voyage.LANE - Voyage.FIRST.z)
	await _roll(car, 58.0, 3.6).finished
	await _beside(car)
	# Derrière lui : la ville est au bout.
	_road.flurry.emitting = true
	car.position = Voyage.LAST + Vector3(-18, 0, Voyage.LANE - Voyage.LAST.z)
	_cut(_shot(_road, Voyage.LAST + Vector3(-4.5, 1.5, 3.3), Voyage.LAST + Vector3(4.0, 1.5, -2.5)), 50.0)
	_glide(_shot(_road, Voyage.LAST + Vector3(-3.8, 1.7, 2.9), Voyage.LAST + Vector3(16.0, 1.4, -3.2)), 3.4)
	_roll(car, 76.0, 4.8)
	await _pause(2.6)


## À côté de la portière : la radio parle, l'herbe devient neige, et il rit tout seul. La route tourne en
## rond tant que le joueur n'a pas fini de lire (voyage.gd).
func _beside(car: Node3D) -> void:
	var seen := func(from: Vector3, at: Vector3) -> Transform3D: return Transform3D(Basis.IDENTITY, from).looking_at(at)
	var near := func(to: Transform3D, time: float):
		create_tween().tween_property(_road, "chase", to, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_road.chase = seen.call(Vector3(6.4, 2.1, -3.4), Vector3(0, 1.45, 0.1))
	_road.ride(car, cam)
	cam.fov = 40.0
	near.call(seen.call(Vector3(5.5, 2.1, -2.8), Vector3(0, 1.55, 0.05)), 4.0)
	await _pause(0.7)
	don.gaze = Vector3(0, -0.12, 0)
	await Dialogue.say("Autoradio", ["…un Fishobus a percuté un sapin. « Un simple accident », selon la gendarmerie."], 1.5)
	_road.waiting = false
	near.call(seen.call(Vector3(3.0, 2.05, -1.25), Vector3(0, 1.86, -0.1)), 3.6)
	don.gaze = Vector3(-0.05, -0.55, 0.05)
	don.squint = 0.45
	await _pause(0.4)
	await don.speak("Quel dommage…")
	await don.laugh(5)
	# On ne quitte pas la voiture avant d'avoir vu la neige.
	while car.position.x < Voyage.WHITE + 22.0:
		await get_tree().process_frame
	await _pause(0.3)
	_road.eye = null


# --- L'autre terrier ---------------------------------------------------------------------

## Un plan sur l'autre terrier, dans son repère.
func _shot(home: Node3D, from: Vector3, at: Vector3) -> Transform3D:
	return Transform3D(Basis.IDENTITY, home.to_global(from)).looking_at(home.to_global(at))


func _glide(to: Transform3D, time: float) -> Tween:
	if _move:
		_move.kill()
	_move = create_tween()
	_move.tween_property(cam, "global_transform", to, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return _move


## Un nouveau plan : le mouvement du précédent s'arrête là.
func _cut(to: Transform3D, fov: float) -> void:
	if _move:
		_move.kill()
	cam.global_transform = to
	cam.fov = fov


## La neige qu'un choc ou une roue soulève.
func _dust(home: Node3D, at: Vector3, count: int, size := 0.6, time := 1.1) -> void:
	var spot := Node3D.new()
	home.add_child(spot)
	spot.position = at
	Don.puffs(spot, count, Color(1.5, 1.6, 1.75, 0.8), {"rise": 0.35 * size, "drift": 1.9 * size, "sizes": Vector2(0.4, 1.15) * size}, Vector3(0.3, 0, 0.3) * size, time)
	get_tree().create_timer(time + 0.1).timeout.connect(spot.queue_free)


## Pendant que l'écran est noir : le décor, la nuit, la voiture qui attend. Rend le terrier.
func set_the_night() -> Node3D:
	don.queue_free()
	if _road:
		_road.queue_free()
	Game.time_of_day = 22.5
	var home := Garenne.new()
	add_child(home)
	home.global_position = Garenne.FAR
	var car := _car(home, Vector3(6.9, 0, 4.9), -PI / 2.0 + 0.12)
	Props.lamp(home, Vector3(-0.6, 3.2, 8.0), Color("aebcff"), 8.0, 1.0)
	_tracks(home, car)
	# Il arrive : la voiture est encore au bout de la rue.
	car.position += car.basis.z.normalized() * ARRIVAL
	_driver(car)
	# D'abord la ville entière, pour comprendre qu'on est ailleurs.
	_cut(_shot(home, Vector3(-11.5, 6.4, 23.0), Vector3(3.5, 2.4, -2.0)), 46.0)
	return home


## Par où il est arrivé : deux ornières.
func _tracks(home: Node3D, car: Node3D) -> void:
	var dent := Color("8fa6cc")
	for s: float in [-1.12, 1.12]:
		for i in 24:
			Props.part(home, "box", car.position + car.basis * Vector3(s, 0.04, 1.2 + 1.5 * i), Vector3(1.5, 0.02, 0.3), dent).rotation.y = car.rotation.y - PI / 2.0


func drop_the_gift(home: Node3D) -> void:
	var car: Node3D = home.get_node("Voiture")
	_glide(_shot(home, Vector3(-8.0, 4.6, 19.5), Vector3(3.6, 2.1, 0.0)), 4.4)
	await _roll(car, ARRIVAL, 3.6, Tween.TRANS_QUAD, Tween.EASE_OUT).finished
	await _pause(0.6)
	await _open_the_trunk(home, car)
	var gift := _at_the_door(home)
	_cut(_shot(home, Vector3(-3.4, 1.5, 11.4), Vector3(1.0, 1.3, 4.6)), 46.0)
	_glide(_shot(home, Vector3(-2.8, 1.45, 10.8), Vector3(0.6, 1.25, 4.7)), 5.0)
	await _pause(0.5)
	await don.speak("Bonne pêche, petit lapin.")
	# Il ouvre simplement la main.
	don.held.erase(gift)
	don.gesture("G", "ballant", 0.7)
	don.gaze = Vector3(-0.3, 0.2, 0)
	Music.foley("souffle", -16.0, 1.6)
	var fall := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD)
	fall.tween_property(gift, "position:y", ON_MAT.y, 0.36).set_ease(Tween.EASE_IN)
	fall.tween_property(gift, "position:x", ON_MAT.x, 0.36).set_trans(Tween.TRANS_LINEAR)
	fall.tween_property(gift, "position:z", ON_MAT.z, 0.36).set_trans(Tween.TRANS_LINEAR)
	fall.tween_property(gift, "quaternion", Quaternion.from_euler(Vector3(PI / 2.0, PI, 0.35)), 0.36).set_trans(Tween.TRANS_LINEAR)
	await fall.finished
	Music.sfx("slam")
	_dust(home, ON_MAT - Vector3(0, 0.12, 0), 16, 0.68, 1.2)
	var bounce := create_tween()
	bounce.tween_property(gift, "position:y", ON_MAT.y + 0.16, 0.11).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	bounce.tween_property(gift, "position:y", ON_MAT.y, 0.12).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	bounce.tween_callback(func(): _dust(home, ON_MAT - Vector3(0, 0.12, 0), 6, 0.35, 0.8))
	await _pause(0.9)
	await don.salute()
	# Il rejoint sa voiture ; la caméra l'accompagne.
	_glide(_shot(home, Vector3(3.9, 1.7, 12.9), Vector3(5.9, 1.25, 5.0)), 4.6)
	await don.stroll([home.to_global(Vector3(3.3, 0, 6.9)), car.to_global(Vector3(2.35, 0, 0.35))] as Array[Vector3])
	await _climb_in(car)
	await _pause(0.45)
	Music.sfx("bus")
	_roll(car, 30.0, 3.0, Tween.TRANS_QUAD, Tween.EASE_IN, true).finished.connect(car.hide)
	await _pause(1.5)
	_glide(_shot(home, Vector3(-2.5, 1.5, 11.0), Vector3(0.7, 1.2, 4.6)), 1.8)
	await _pause(1.5)
	await _someone_wakes(home, gift)


## La malle est pleine de Fishodex tout neufs : il en a pour tout le monde.
func _open_the_trunk(home: Node3D, car: Node3D) -> void:
	don.queue_free()
	_make_don(car.to_global(Vector3(0.1, 0, 4.45)), car.to_global(Vector3.ZERO))
	var stack: Array[Node3D] = []
	for i in 8:
		var one := _cast(FISHODEX, car)
		# Couchés sur la tranche, la couverture vers lui.
		one.transform = Transform3D((Basis(Vector3.BACK, PI / 2.0) * Basis(Vector3.UP, PI)).scaled(Vector3.ONE * 0.62), TRUNK + Vector3(0.55 - 0.56 * (i % 2), 0.1, -0.2 + 0.125 * (i / 2)))
		# Au fond, malle fermée : ils dépasseraient du couvercle.
		one.position.y -= 0.35
		one.hide()
		stack.append(one)
	var lid: Node3D = car.find_child("Couvercle", true, false)
	Props.lamp(car, Vector3(1.2, 2.6, 3.8), Color("ffd9a0"), 4.0, 0.9)
	_cut(_shot(car, Vector3(3.7, 2.35, 4.9), Vector3(0.0, 1.5, 3.75)), 44.0)
	_glide(_shot(car, Vector3(3.2, 2.4, 4.7), Vector3(0.0, 1.36, 3.6)), 5.0)
	await _pause(0.3)
	# Sa canne tient debout toute seule dans la neige ; il soulève le couvercle du bout des doigts.
	don.cane_held = false
	var arm: Limb = don.arms.D
	var edge := car.to_global(TRUNK + Vector3(0.25, 0.05, 0.36))
	await arm.to(don, Don.holding(don.to_local(edge), Vector3(0, 0, -1), Vector3.UP, Vector3(1, -0.4, 0.2)), 0.6, Vector3(0.1, 0.1, 0)).finished
	Music.sfx("lever")
	don.gaze = Vector3(-0.35, 0, 0)
	don.gesture("D", "offre", 0.6, Vector3(0, 0.5, -0.1))
	var opening := create_tween().set_parallel()
	opening.tween_property(lid, "rotation:x", -1.9, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for one in stack:
		opening.tween_callback(one.show).set_delay(0.14)
		opening.tween_property(one, "position:y", 0.35, 0.4).as_relative().set_delay(0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await opening.finished
	Music.cue(1320, 1.2)
	await _pause(1.0)
	# Il en tire un de la pile ; le livre reprend sa taille dans sa main, la couverture vers nous.
	var gift := stack[6]
	var holds := func(book_at: Transform3D) -> Limb.Pose:
		return Don.holding(don.to_local(book_at * Vector3(0.30, 0.16, 0)), Vector3(-0.2, 0.25, -1), Vector3(0.2, 1, 0.2), Vector3(1, -0.6, 0.3))
	var start := gift.global_transform
	await arm.to(don, holds.call(start), 0.55, Vector3(0, 0.15, 0)).finished
	Music.foley("etoffe", -4.0)
	var there := don.global_transform * Transform3D(Basis.looking_at(Vector3(1, 0.12, 0.25)).scaled(Vector3.ONE * 0.85), Vector3(0.60, 1.22, -1.12))
	don.gaze = Vector3(-0.2, -0.3, 0)
	await create_tween().tween_method(func(t: float):
		gift.global_transform = start.interpolate_with(there, t)
		gift.global_position.y += 0.35 * sin(t * PI)
		arm.now = holds.call(gift.global_transform), 0.0, 1.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).finished
	don.grip(gift, "D")
	await don.speak("Au suivant !")


## Il est devant la porte, le livre tenu par la tranche, la couverture vers nous. Rend le livre.
func _at_the_door(home: Node3D) -> Node3D:
	don.queue_free()
	var car: Node3D = home.get_node("Voiture")
	for one in car.get_children():
		if one.scene_file_path == FISHODEX.resource_path:
			one.queue_free()
	(car.find_child("Couvercle", true, false) as Node3D).rotation.x = 0.0
	# Ses pas dans la neige, de la portière à la porte.
	var from := car.transform * Vector3(2.0, 0, 0.35)
	for i in 11:
		var t := i / 10.0
		var at := from.lerp(AT_DOOR, t) + Vector3(0, 0, 1.3 * sin(t * PI) + 0.16 * (1.0 if i % 2 else -1.0))
		Props.part(home, "ball", Vector3(at.x, 0.04, at.z), Vector3(0.42, 0.02, 0.2), Color("8fa6cc"))
	_make_don(home.to_global(AT_DOOR), home.to_global(Vector3(-1, 0, 5.4)))
	don.arms.G.now = Don.pose("offre", "G")
	don.arms.G.settle()
	don.gaze = Vector3(-0.1, 0.25, 0)
	var gift := _cast(FISHODEX, home)
	gift.name = "Cadeau"
	var hand: Transform3D = don.arms.G.hand.global_transform
	gift.global_transform = Transform3D(don.global_basis * Basis.from_euler(Vector3(0, PI / 2.0, 0)).scaled(Vector3.ONE * 0.85), hand * (Don.GRIP + Vector3(0, -0.36, -0.28)))
	don.grip(gift, "G")
	return gift


## Il ouvre la portière, se baisse sous le toit, s'assoit de tout son poids et claque la porte.
func _climb_in(car: Node3D) -> void:
	var door: Node3D = car.find_child("Portiere", true, false)
	# Face à la voiture.
	var facing := car.global_rotation.y + PI / 2.0
	create_tween().tween_property(don, "rotation:y", don.rotation.y + angle_difference(don.rotation.y, facing), 0.4).set_trans(Tween.TRANS_SINE)
	await don.gesture("G", "offre", 0.45).finished
	Music.sfx("lever")
	don.gesture("G", "ballant", 0.7, Vector3(-0.25, 0.1, 0))
	# Vers lui : gonds à l'avant, le bord libre passe par l'extérieur.
	await create_tween().tween_property(door, "rotation:y", 1.4, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).finished
	await _pause(0.15)
	don.snap_hat()
	await _pause(0.3)
	don.reparent(car)
	don.stoop(0.5, 0.42)
	# Un pied sur le marchepied, puis il pivote en entrant.
	await _board(Transform3D(don.basis.scaled(Vector3.ONE * 0.9), Vector3(1.4, 0.50, 0.2)), 0.45, 0.14)
	Music.sfx("step")
	don.sit(0.55)
	await _board(Transform3D(Basis.from_scale(Vector3.ONE * SEATED), SEAT), 0.6, -0.16)
	don.stoop(0.05, 0.5)
	don.gaze = Vector3.ZERO
	# La caisse s'affaisse, puis remonte.
	Music.foley("etoffe", -2.0, 0.6)
	var sag := create_tween()
	sag.tween_property(car, "rotation:z", -0.06, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	sag.tween_property(car, "rotation:z", 0.0, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	await _pause(0.3)
	await create_tween().tween_property(door, "rotation:y", 0.0, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).finished
	Music.sfx("slam")


## Un pas dans la voiture (repère de la voiture), avec un petit élan vers le haut.
func _board(goal: Transform3D, time: float, lift: float) -> void:
	var from := don.transform
	await create_tween().tween_method(func(t: float):
		don.transform = from.interpolate_with(goal, t)
		don.position.y += lift * sin(t * PI), 0.0, 1.0, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).finished


## Quelqu'un a entendu : la lumière s'allume, la porte s'ouvre, un lapin trouve le Fishodex.
func _someone_wakes(home: Node3D, gift: Node3D) -> void:
	var glow := Props.lamp(home, Vector3(0, 1.6, 5.0), Color("ffd27a"), 6.5, 0.0)
	Music.sfx("lever")
	create_tween().tween_property(glow, "light_energy", 1.5, 0.15)
	await _pause(0.7)
	# Cannelle (tools/famille.py) : rousse, bonnet et écharpe, rien d'un Pruneau.
	var rabbit := _cast(NEIGHBOUR, home)
	rabbit.name = "Voisin"
	rabbit.position = Vector3(0, 0.12, 3.0)
	rabbit.rotation.y = PI
	var anim: AnimationPlayer = rabbit.find_children("*", "AnimationPlayer", true, false)[0]
	for id in ["reste", "walk"]:
		anim.get_animation(id).loop_mode = Animation.LOOP_LINEAR
	var arms := preload("res://scripts/player.gd").ArmsOut.new()
	rabbit.find_children("*", "Skeleton3D", true, false)[0].add_child(arms)
	var neck := Attention.neck(rabbit)
	var look := func(yaw: float, pitch: float, time: float):
		var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
		tw.tween_property(neck, "yaw", yaw, time)
		tw.tween_property(neck, "pitch", pitch, time)
	var leaf: Node3D = home.get_node("Battant")
	Music.sfx("knock")
	create_tween().tween_property(leaf, "rotation:y", -1.75, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await _pause(0.45)
	anim.play("walk")
	anim.speed_scale = 0.8
	await create_tween().tween_property(rabbit, "position", Vector3(0.12, 0.12, 4.75), 1.25).finished
	anim.play("reste", 0.2)
	# Personne à gauche, personne à droite… et par terre ?
	look.call(0.6, 0.0, 0.3)
	await _pause(0.6)
	look.call(-0.6, 0.0, 0.4)
	await _pause(0.75)
	look.call(0.1, -0.5, 0.3)
	Music.cue(880, 1.3)
	await _pause(0.5)
	found.emit()
	arms.wanted = 1.0
	await create_tween().tween_property(rabbit, "rotation:x", -0.3, 0.3).set_trans(Tween.TRANS_SINE).finished
	Music.foley("etoffe", -8.0)
	create_tween().tween_property(rabbit, "rotation:x", 0.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var lift := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	lift.tween_property(gift, "position", rabbit.position + Vector3(0, 0.2, 0.7), 0.55)
	lift.tween_property(gift, "quaternion", Quaternion.from_euler(Vector3(-0.35, PI, 0)), 0.55)
	await lift.finished
	await _pause(0.7)
	# Un petit bond de joie, le livre serré devant lui.
	var feet := rabbit.position.y
	var hands := gift.position.y
	Music.sfx("jump")
	get_tree().create_timer(0.35).timeout.connect(Music.sfx.bind("jump"))
	await create_tween().tween_method(func(t: float):
		var hop := 0.28 * absf(sin(t * TAU))
		rabbit.position.y = feet + hop
		gift.position.y = hands + hop, 0.0, 1.0, 0.7).finished
