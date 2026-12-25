class_name Cinema
extends Node3D
## Ce que les cinématiques partagent (intro.gd, epilogue.gd) : poser un modèle, cadrer, glisser, faire rouler
## la voiture du Don.

const CAR := preload("res://assets/models/voiture_don.glb")

var world: Node3D
var cam: Camera3D
var _move: Tween
## Ce qu'un choc ou une roue soulève : de la neige, sauf avis contraire.
var dust := Color(1.5, 1.6, 1.75, 0.8)


## Un modèle du jeu, avec sa matière et son contour.
func _cast(scene: PackedScene, parent: Node3D) -> Node3D:
	var made: Node3D = scene.instantiate()
	parent.add_child(made)
	Toon.apply(made)
	Toon.as_character(made)
	Toon.outline(made)
	return made


func _pause(time: float) -> void:
	await get_tree().create_timer(time, false).timeout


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


## La voiture avance de tant de mètres, roues comprises ; « dusty » : ses roues soulèvent « dust ».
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


## Un plan dans le repère d'un décor.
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


func _dust(home: Node3D, at: Vector3, count: int, size := 0.6, time := 1.1) -> void:
	var spot := Node3D.new()
	home.add_child(spot)
	spot.position = at
	Don.puffs(spot, count, dust, {"rise": 0.35 * size, "drift": 1.9 * size, "sizes": Vector2(0.4, 1.15) * size}, Vector3(0.3, 0, 0.3) * size, time)
	get_tree().create_timer(time + 0.1, false).timeout.connect(spot.queue_free)
