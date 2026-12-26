extends Node3D
## Les écailles se ramassent au contact. L'essaim ne poursuit pas le lapin sous l'eau.
const BEES := 9
var world: Node3D
## Celui qui a secoué l'arbre : les abeilles n'en veulent qu'à lui.
var who: CharacterBody3D
var age := 0.0
var chasing := false
var cooldown := 0.0
var drops: Array[Node3D] = []
var grace := 1.25

func scatter(w: Node3D, tree: Vector3) -> void:
	world = w
	for i in randi_range(2,6):
		var dir := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/6.0)
		# Au-delà des branches si le terrain le permet, sinon de plus en plus près du tronc.
		var dest := tree + dir*1.2
		var h: Variant = tree.y
		for reach: float in [randf_range(1.9,2.6),1.6,1.2]:
			var spot := tree + dir*reach
			var ground: Variant = world.ground_height(spot.x,spot.z)
			if ground != null and ground >= world.water_level(spot.x,spot.z) and absf(ground-tree.y) <= 1.4:
				dest = spot
				h = ground
				break
		dest.y = float(h)+0.29
		var token := Node3D.new()
		add_child(token)
		token.position = tree + Vector3.UP*2.35
		var icon := Sprite3D.new()
		icon.texture = preload("res://assets/textures/fish_scale.png")
		# Pas de billboard : l'écaille tourne sur elle-même comme une pièce, visible des deux côtés.
		icon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		icon.pixel_size = .62 / icon.texture.get_width()
		token.add_child(icon)
		CurveFollow.attach(icon)
		var tw := token.create_tween().set_parallel()
		tw.tween_property(token,"position:x",dest.x,0.51)
		tw.tween_property(token,"position:z",dest.z,0.51)
		tw.tween_property(token,"position:y",dest.y,0.65).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		drops.append(token)

func chase(w: Node3D, tree: Vector3) -> void:
	world = w
	who = w.player
	chasing = true
	position = tree + Vector3.UP*2.2
	for i in BEES:
		var bee := Node3D.new()
		add_child(bee)
		bee.add_child(preload("res://assets/models/abeille.glb").instantiate())
		Toon.apply(bee)
		Toon.outline(bee, 3.0)
	world.hud.toast("Bzzzz ! Cours ou saute dans l’eau !")
	Music.sfx("buzz", self, 0.0)

func _process(delta: float) -> void:
	if not world or world.fishing or world.travelling or world.interior:
		return
	age += delta
	if not chasing:
		if age < .7:
			return
		for token in drops.duplicate():
			token.rotation.y += delta*3.
			var near: CharacterBody3D = world.nearest(token.global_position)
			if token.position.distance_to(near.global_position) < 1.45:
				drops.erase(token)
				token.queue_free()
				Game.kits[near.seat].scales += 10
				Music.sfx("coins")
				Game.save()
				world.hud.toast("+10 \ue000", near.seat)
		if drops.is_empty():
			queue_free()
		return
	# Il est tombé à l'eau, parti jouer ailleurs, ou elles se lassent.
	if age > 10 or not is_instance_valid(who) or who._in_water:
		world.swarm = null
		queue_free()
		world.hud.toast("Les abeilles ont lâché l’affaire.")
		return
	for i in BEES:
		var a := i*2.4+age*5.
		var bee := get_child(i) as Node3D
		bee.position = Vector3(sin(a)*.58,.38*cos(i+age*8.),cos(a)*.56)
		bee.rotation.z = .35*sin(age*22+i)
	cooldown -= delta
	if cooldown < 0:
		Music.sfx("buzz", self, 0.0)
		cooldown = .21
	if age < grace or Transition.busy:
		return
	var target: Vector3 = who.global_position+Vector3.UP*1.12
	position = position.move_toward(target,delta*minf(8.35,5.6+age*.48))
	if position.distance_to(target)<.86:
		set_process(false)
		# À plusieurs, lui seul est assommé : pas de rideau, et personne d'autre ne bouge.
		var alone := Party.several()
		if not alone:
			world.travelling = true
			world.player = who
		who.set_controls_enabled(false, alone)
		who.set_physics_process(false)
		world.hud.toast("K.-O. par une équipe de neuf abeilles !")
		Music.sfx("ko")
		var tw := create_tween()
		tw.tween_property(who.model,"rotation:z",1.4,.28).set_trans(Tween.TRANS_BOUNCE)
		await get_tree().create_timer(.75).timeout
		if not is_instance_valid(who):
			world.swarm = null
			queue_free()
			return
		var wake := func():
			who.model.rotation.z = 0
			who.arrive(who.spawn_point,world.SHOP_POS,alone)
			hide()
		if alone:
			wake.call()
		else:
			await Transition.play(wake)
		who.set_physics_process(true)
		if alone:
			who.controls_enabled = not world.hushed
		else:
			who.set_controls_enabled(true)
			world.travelling = false
		world.swarm = null
		queue_free()
