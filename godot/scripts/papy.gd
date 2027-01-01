class_name Papy
extends Scarab
## Papy Râble, le grand sage du village : il arrose ses carottes du matin au soir, parce qu'il a oublié qu'il l'a déjà
## fait. Il connaît Mamie depuis toujours. Son arrosoir est percé, jusqu'à ce qu'on lui apporte une moule (contes/village.gd).
## Modèle : tools/famille.py.

const LOOK := preload("res://assets/models/papy.glb")
## Son carré de carottes, dans sa cour (hameau.gd), et les trois endroits d'où il l'arrose.
const BED := Vector3(4.6, 0.08, 7.4)
const STOPS := [Vector3(3.6, 0, 5.35), Vector3(4.6, 0, 5.3), Vector3(5.6, 0, 5.35)]
const TIN := Color("6fa7b8")
## Le trou de l'arrosoir, et vers où il fuit.
const HOLE := Vector3(0.125, -0.07, -0.165)

var _alive: Alive
var _can: Node3D
var _water: CPUParticles3D
var _anim: AnimationPlayer
var _stop := 1
var _rest := 6.0
## De 0 à 1, l'arrosoir penché.
var _pour := 1.0
var _drip: CPUParticles3D
var _paw: Node3D
var _fixed := false


func plant(w: Node3D, yard: Node3D = null) -> void:
	world = w.world
	name = "Papy"
	title = "Papy Râble"
	pitch = 0.7
	yard.add_child(self)
	position = STOPS[_stop] + Vector3.UP * 0.12
	rotation.y = PI
	_model = LOOK.instantiate()
	add_child(_model)
	Toon.apply(_model)
	Toon.as_character(_model)
	Toon.outline(_model)
	_anim = _model.find_children("*", "AnimationPlayer", true, false)[0]
	for move: String in ["reste", "walk"]:
		_anim.get_animation(move).loop_mode = Animation.LOOP_LINEAR
	_anim.play("reste")
	var shadow := Toon.blob_shadow(1.1)
	add_child(shadow)
	shadow.position.y = 0.04
	Props.pillar(self, Vector3.ZERO, 0.42, 1.7)
	_tin()
	_alive = Alive.give(_model, "papy", [title])
	var bed: Node3D = Node3D.new()
	yard.add_child(bed)
	bed.position = BED
	_actor = Attention.give(self, world, 2.35, func(turn: Vector3):
		_alive.tilt = turn
		# Personne à regarder : il surveille ses carottes.
		_alive.sights = [bed] if turn.length() < 0.05 else [], Callable(), "Hameau/papy/Papy")
	_plug()
	Game.changed.connect(_plug)
	var talk := Interactable.new()
	talk.name = "Talk"
	talk.prompt = "[E]   Parler à %s" % title
	talk.radius = 4.4
	add_child(talk)
	talk.interacted.connect(func(_by): talk_to())


## L'arrosoir, tenu à deux pattes, et sa pluie.
func _tin() -> void:
	_can = Node3D.new()
	add_child(_can)
	Props.part(_can, "drum", Vector3.ZERO, Vector3(0.40, 0.38, 0.40), TIN)
	Props.part(_can, "drum", Vector3(0, 0.19, 0), Vector3(0.43, 0.05, 0.43), TIN.darkened(0.2))
	Props.root(_can, [Vector3(0, -0.08, -0.16), Vector3(0, 0.05, -0.38), Vector3(0, 0.22, -0.56)], 0.09, 0.07, TIN)
	var rose := Props.part(_can, "drum", Vector3(0, 0.24, -0.59), Vector3(0.21, 0.07, 0.21), TIN.darkened(0.2))
	rose.rotation.x = -0.9
	Props.root(_can, [Vector3(0, 0.18, -0.15), Vector3(0, 0.38, -0.05), Vector3(0, 0.36, 0.14), Vector3(0, 0.1, 0.24)], 0.05, 0.05, TIN.darkened(0.3))
	Props.inked(_can)
	var hands: Array[Node3D] = []
	for s: float in [-1.0, 1.0]:
		var hand := Node3D.new()
		_can.add_child(hand)
		hand.position = Vector3(0.21 * s, 0.02, 0.06)
		hands.append(hand)
	_paw = hands[1]
	Grip.give(_model, hands[1], hands[0])
	_water = _drops(Vector3(0, 0.24, -0.64), Vector3(0, 0.1, -1), 34, 14.0)
	# Un trou rouillé, et le filet qui en sort.
	var way := Vector3(HOLE.x, 0, HOLE.z).normalized()
	var rust := Props.part(_can, "ball", HOLE, Vector3(0.09, 0.09, 0.03), Color("5a3a34"))
	rust.rotation.y = atan2(-way.x, -way.z)
	_drip = _drops(HOLE + way * 0.03, way * 0.55 + Vector3(0, 0.15, 0), 26, 3.0)


func _drops(at: Vector3, way: Vector3, count: int, spread: float) -> CPUParticles3D:
	var made := CPUParticles3D.new()
	_can.add_child(made)
	made.position = at
	made.amount = count
	made.lifetime = 0.5
	made.local_coords = false
	made.direction = way
	made.spread = spread
	made.initial_velocity_min = 0.9
	made.initial_velocity_max = 1.5 if spread > 10.0 else 1.0
	made.gravity = Vector3(0, -7.0, 0)
	var drop := SphereMesh.new()
	drop.radius = 0.03
	drop.height = 0.09
	drop.radial_segments = 6
	drop.rings = 3
	drop.material = Props.material(Color("a8e0f7"), true)
	made.mesh = drop
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return made


## La moule est à sa place, ou pas encore.
func _plug() -> void:
	if _fixed or Village.now() < Village.TERRIER:
		return
	_fixed = true
	_drip.emitting = false
	_mussel(_can).transform = _snug()


## Contre le trou, bien accrochée.
func _snug() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(-HOLE.x, -HOLE.z)) * Basis(Vector3.BACK, 0.35), HOLE + Vector3(HOLE.x, 0, HOLE.z).normalized() * 0.03)


## Une moule : deux coques bleu nuit, un trait de nacre entre les deux.
static func _mussel(root: Node3D) -> Node3D:
	var made := Node3D.new()
	root.add_child(made)
	for s: float in [-1.0, 1.0]:
		Props.part(made, "ball", Vector3(0, 0, -0.022 * s), Vector3(0.15, 0.26, 0.075), Color("34466f") if s > 0 else Color("2a385c"))
	Props.part(made, "ball", Vector3(0, 0, 0), Vector3(0.158, 0.268, 0.028), Color("f2b27a"))
	Props.part(made, "ball", Vector3(-0.025, 0.05, -0.058), Vector3(0.045, 0.10, 0.012), Color("8fa6dc"))
	Props.inked(made)
	return made


## Il prend la moule, la plaque sur le trou… et l'arrosoir ne coule plus.
func _mend() -> void:
	_step_back()
	world.travelling = true
	world.hud.set_overlay_visible(false)
	world.player.hide()
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.fov = 40.0
	cam.look_at_from_position(to_global(Vector3(1.15, 1.45, -2.5)), to_global(Vector3(0.05, 0.86, -0.45)))
	cam.make_current()
	Village.take("moule")
	var mussel := _mussel(_can)
	var rest := _paw.position
	# Elle arrive de nos pattes ; la sienne vient la chercher.
	var from := Vector3(0.85, 0.55, -1.0)
	var held := Vector3(0.36, 0.20, -0.34)
	_paw.create_tween().tween_property(_paw, "position", held + Vector3(0.02, -0.04, 0.06), 0.7).set_trans(Tween.TRANS_SINE)
	await mussel.create_tween().tween_method(func(t: float):
		mussel.position = from.lerp(held, t) + Vector3.UP * 0.3 * sin(t * PI)
		mussel.rotation = Vector3(0.0, 0.6, TAU * (1.0 - t)), 0.0, 1.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).finished
	_alive.stare = mussel
	Music.cue(520)
	await get_tree().create_timer(0.7).timeout
	# Il vise, tout près, puis il appuie.
	var start := mussel.transform
	var snug := _snug()
	await mussel.create_tween().tween_method(func(t: float):
		mussel.transform = start.interpolate_with(snug, t)
		_paw.position = mussel.position + Vector3(0.05, -0.02, -0.03).lerp(Vector3(0.09, 0, 0.02), 1.0 - t), 0.0, 1.0, 0.75).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN).finished
	Music.sfx("knock")
	_drip.emitting = false
	var squash := mussel.create_tween()
	squash.tween_property(mussel, "scale", Vector3(1.35, 0.8, 1.0), 0.08)
	squash.tween_property(mussel, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.7).timeout
	# Une dernière goutte. Puis plus rien.
	Music.cue(880, 0.7)
	_drip.amount = 1
	_drip.one_shot = true
	_drip.restart()
	await _paw.create_tween().tween_property(_paw, "position", rest, 0.6).set_trans(Tween.TRANS_SINE).finished
	_alive.stare = null
	_alive.eyes = "happy"
	Music.sfx("catch")
	await get_tree().create_timer(1.3).timeout
	_alive.eyes = "open"
	mussel.queue_free()
	(world.get_node("Conte_village") as Village).reach(Village.TERRIER)
	cam.queue_free()
	world.player.camera.make_current()
	world.player.show()
	world.travelling = false


## Il arrose ; de temps en temps, il fait trois pas et recommence à côté.
func _process(delta: float) -> void:
	_clock += delta
	var goal: Vector3 = STOPS[_stop]
	var way := Vector2(goal.x - position.x, goal.z - position.z)
	var walking := way.length() > 0.03 and not _talking
	if walking:
		var step := way.limit_length(0.75 * delta)
		position += Vector3(step.x, 0, step.y)
	elif not _talking:
		_rest -= delta
		# On ne s'éloigne pas de quelqu'un qui vient parler.
		if _rest <= 0.0 and Game.motion and world.player and world.nearest(global_position).global_position.distance_to(global_position) > 6.0:
			_rest = randf_range(5.0, 9.0)
			_stop = (_stop + randi_range(1, 2)) % STOPS.size()
	var move := "walk" if walking else "reste"
	if _anim.current_animation != move:
		_anim.play(move, 0.2)
		_anim.speed_scale = 0.5 if walking else 0.8
	rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.y) if walking else PI, 1.0 - exp(-7.0 * delta))
	_pour = move_toward(_pour, 0.0 if walking or _talking else 1.0, delta * 2.2)
	_water.emitting = _pour > 0.85
	var sway := sin(_clock * 1.3) if Game.motion else 0.0
	_can.position = Vector3(0.12 * sway * _pour, 0.66 + 0.06 * _pour, -0.54)
	_can.rotation = Vector3(-0.62 * _pour, 0.28 * sway * _pour, 0.0)


## Il a tout oublié depuis la dernière fois ; sa réponse à la même question, elle, ne change pas toujours.
func _chat() -> void:
	rotation.y = PI
	if Village.now() == Village.MOULE and Quests._in_bags("moule"):
		await _say(Textes.lines("papy.moule"))
		await _mend()
		await _say(Textes.lines("papy.merci"))
		return
	await _say(Textes.lines("papy.fuite") if Village.now() == Village.MOULE else [Textes.any("papy.bonjour")])
	while true:
		var asked := await _ask(Textes.question("papy.questions"), Textes.answers("papy.questions"))
		match asked:
			0: await _say(Textes.lines("papy.mamie"))
			1: await _say([Textes.any("papy.conseil")])
			2: await _say(Textes.lines("papy.gibelotte"))
			_: break
	await _say(Textes.lines("papy.au_revoir"))
