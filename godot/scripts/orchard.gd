extends Node3D
## Les pièces se ramassent au contact. L'essaim ne poursuit pas le lapin sous l'eau.
var world: Node3D
var age := 0.0
var chasing := false
var cooldown := 0.0
var drops: Array[Node3D] = []
var grace := 1.25

func scatter(w: Node3D, tree: Vector3) -> void:
	world = w
	for i in randi_range(2,6):
		var dir := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/6.0)
		var dest := tree + dir*randf_range(1.15,2.1)
		var h: Variant = world.ground_height(dest.x,dest.z)
		if h == null or h < world.WATER_LEVEL or absf(h-tree.y)>0.8:
			dest = tree + dir*0.88
			h = tree.y
		dest.y = float(h)+0.29
		var token := Node3D.new()
		add_child(token)
		token.position = tree + Vector3.UP*2.35
		var icon := Sprite3D.new()
		icon.texture = preload("res://assets/textures/fish_scale.png")
		icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		icon.pixel_size = .62 / icon.texture.get_width()
		token.add_child(icon)
		CurveFollow.attach(icon)
		Props.part(token,"ball",Vector3.ZERO,Vector3(.34,.32,.20),Color("ffce59"),true)
		var tw := token.create_tween().set_parallel()
		tw.tween_property(token,"position:x",dest.x,0.51)
		tw.tween_property(token,"position:z",dest.z,0.51)
		tw.tween_property(token,"position:y",dest.y,0.65).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		drops.append(token)

func chase(w: Node3D, tree: Vector3) -> void:
	world = w
	chasing = true
	position = tree + Vector3.UP*2.2
	for i in 9:
		var bee := Node3D.new()
		add_child(bee)
		Props.part(bee,"ball",Vector3.ZERO,Vector3(.37,.26,.26),Color("ffbd28"))
		Props.part(bee,"drum",Vector3.ZERO,Vector3(.275,.094,.275),Color("462838")).rotation.z = PI/2
		for side in [-1,1]:
			Props.part(bee,"ball",Vector3(.0,.14,.118*side),Vector3(.18,.06,.24),Color("f9fcffcf"),true)
		Props.part(bee,"ball",Vector3(.135,.015,.085),Vector3.ONE*.094,Color("3c2330"))
	world.hud.toast("Bzzzz ! Cours ou saute dans l’eau !")
	Music.sfx("buzz")

func _process(delta: float) -> void:
	if not world or world.fishing or world.travelling or world.interior:
		return
	age += delta
	if not chasing:
		if age < .7:
			return
		for token in drops.duplicate():
			token.rotation.y += delta*2.
			if token.position.distance_to(world.player.global_position) < 1.45:
				drops.erase(token)
				token.queue_free()
				Game.scales += 10
				Music.sfx("coins")
				Game.save()
				world.hud.toast("+10 écailles")
		if drops.is_empty():
			queue_free()
		return
	if age > 10 or world.player._in_water:
		world.swarm = null
		queue_free()
		world.hud.toast("Les abeilles ont lâché l’affaire.")
		return
	for i in get_child_count():
		var a := i*2.4+age*5.
		var bee := get_child(i) as Node3D
		bee.position = Vector3(sin(a)*.58,.38*cos(i+age*8.),cos(a)*.56)
		bee.rotation.z = .35*sin(age*22+i)
	cooldown -= delta
	if cooldown < 0:
		Music.sfx("buzz")
		cooldown = .21
	if age < grace or Transition.busy:
		return
	var target: Vector3 = world.player.global_position+Vector3.UP*1.12
	position = position.move_toward(target,delta*minf(8.35,5.6+age*.48))
	if position.distance_to(target)<.86:
		set_process(false)
		world.travelling = true
		world.player.set_controls_enabled(false)
		world.player.set_physics_process(false)
		world.hud.toast("K.-O. par une équipe de neuf abeilles !")
		Music.sfx("ko")
		var tw := create_tween()
		tw.tween_property(world.player.model,"rotation:z",1.4,.28).set_trans(Tween.TRANS_BOUNCE)
		await get_tree().create_timer(.75).timeout
		await Transition.play(func():
			world.player.model.rotation.z = 0
			world.player.arrive(world.player.spawn_point,world.SHOP_POS)
			hide())
		world.player.set_physics_process(true)
		world.player.set_controls_enabled(true)
		world.travelling = false
		world.swarm = null
		queue_free()
