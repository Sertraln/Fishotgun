class_name Blindee
extends MagmaFight
## La Sardine Blindée. À elle : le couvercle. Elle referme, et c'est le noir. On l'entend : trois tics, qui la montrent un
## instant, puis on tire au quatrième. Quand la lumière revient, il faut vite tourner la clé.

const DARK := 0.9
const TURN := 1.2
var _black := 0.0
var _key: Node3D
var _cover: Node3D
var _turned := 0.0
var _done := false


func _init() -> void:
	lesson = [["bond", "propre", "morsure", "pluie"], ["propre", "deluge", "morsure", "vague"]]
	every = [["bond", "propre", "pluie", "morsure"], ["deluge", "propre", "vague", "morsure"]]


## Une petite boîte de conserve.
func _boulder(parent: Node3D, at: Vector3, big: float) -> Node3D:
	var tin := Node3D.new()
	parent.add_child(tin)
	tin.position = at
	Props.part(tin, "drum", Vector3.ZERO, Vector3(1.0, 0.9, 1.0) * big, Color("a8b5c4"))
	Props.part(tin, "drum", Vector3.ZERO, Vector3(1.03, 0.5, 1.03) * big, [Color("c8443a"), Color("3f6ea8"), Color("d9a83a")][randi() % 3])
	for y: float in [-0.44, 0.44]:
		Props.part(tin, "drum", Vector3(0, y * big, 0), Vector3(1.08, 0.08, 1.08) * big, Color("dbe3ee"))
	return tin


func _plan_own(dice: RandomNumberGenerator) -> void:
	var beat := _beat()
	_move.shots = []
	for i in 3 + phase:
		var from := MagmaFight._pool(dice)
		_move.shots.append([from, MagmaFight._pool(dice, from), DARK + 0.5 + i * beat * 4.6])
	_move.light = _move.shots[-1][2] + beat * 4.0
	_move.key = Vector3((dice.randi() % 2 * 2 - 1) * dice.randf_range(4.8, 6.6), 0, dice.randf_range(1.6, 5.0))
	_move.time = _move.light + 5.4
	_turned = 0.0
	_done = false
	# De quoi ne pas rester planté à écouter.
	_plan_rocks(dice, 2 + 2 * phase, DARK + 1.4, 2.0)


func _beat() -> float:
	return 0.52 - 0.06 * phase


func _do_own(t: float) -> void:
	for i in _move.rocks.size():
		if _at(_move.rocks[i].at):
			_aim_rock(i)
	if t < DARK:
		if _before <= _move.t0 or _at(0.05):
			Music.play_file(Antre.SFX + "eboulement.ogg", -4.0, 1.6)
			_shout(Vector2(640, 200), "Elle referme !", Ink.RED)
		_show_fish(Vector3(0, lerpf(-6.0, 3.2, smoothstep(0.0, 0.4, t)) - 8.0 * smoothstep(0.6, 0.9, t), -9), Vector2(1.0, -0.3))
	if _at(DARK - 0.6):
		_slide(true)
	if _at(DARK):
		_shut_lid(true)
	var beat := _beat()
	for i in _move.shots.size():
		var one: Array = _move.shots[i]
		var u: float = t - one[2]
		if u < 0.0 or u > beat * 4.0:
			continue
		# Trois tics la dessinent, le quatrième se tire dans le noir.
		for k in 3:
			if _at(one[2] + beat * k):
				Music.cue(700.0 + 130.0 * k, 1.5)
				if k == 0:
					_aim_at(i, one[2] + beat * 3.0, beat * 3.0)
					_ring.ear = true
		var p := u / (beat * 4.0)
		var seen := u < beat * 3.0 and fmod(u, beat) < 0.16
		_show_fish(one[0].lerp(one[1], p) + Vector3.UP * (sin(p * PI) * 6.0 - 0.8), Vector2(signf(one[1].x - one[0].x), -0.6 + 1.2 * p))
		antre.fish.visible = seen or _hurt > 0.4
	if _at(_move.light):
		_shut_lid(false)
		_ring = {}
		antre.fish.hide()
		_plant_key()
		_shout(antre.on_screen(_move.key + Vector3.UP * 3.4), "La clé !", Ink.GOLD)
	if t > _move.light and is_instance_valid(_key):
		_wind(t)


## Le couvercle passe au-dessus de tout le monde : on voit d'où vient le noir.
func _slide(shut: bool) -> void:
	if not is_instance_valid(_cover):
		_cover = Node3D.new()
		lair.add_child(_cover)
		Props.part(_cover, "box", Vector3.ZERO, Vector3(44, 0.5, 34), Color("8b97aa"))
		for i in 5:
			Props.part(_cover, "box", Vector3(0, -0.3, -13.0 + 6.5 * i), Vector3(44, 0.2, 1.2), Color("c3cddd"))
	_cover.show()
	var from := Vector3(-46, 9.5, -6) if shut else Vector3(0, 9.5, -6)
	_cover.position = from
	var go := _cover.create_tween()
	go.tween_property(_cover, "position:x", 0.0 if shut else 46.0, 0.6).set_ease(Tween.EASE_IN if shut else Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	if not shut:
		go.tween_callback(_cover.hide)
	Music.play_file(Antre.SFX + "eboulement.ogg", -8.0, 1.7)


func _shut_lid(on: bool) -> void:
	if not on and is_instance_valid(_cover) and _cover.visible:
		_slide(false)
	_black = 1.0 if on else 0.0
	Music.play_file(Antre.SFX + "bonk.ogg", 0.0, 0.6 if on else 1.3)
	antre.shake = 0.35
	antre._ambient(0.03 if on else Antre.AMBIENT)
	for one in lair.find_children("*", "OmniLight3D", false, false):
		one.visible = not on
	# Juste assez pour se voir soi-même.
	lair.fill.visible = true
	lair.fill.light_energy = 0.9 if on else 4.5
	antre.paint.set_shader_parameter("shine", 0.9 if on else 0.62)
	# L'huile brille toute seule : dans le noir, on l'éteint aussi.
	var oil: ShaderMaterial = lair.get_node("Eau").material_override
	for i in 3:
		oil.set_shader_parameter(["dye_low", "dye_mid", "dye_high"][i], Surge.tones[i].darkened(0.86 if on else 0.0))


func _plant_key() -> void:
	_key = Node3D.new()
	lair.add_child(_key)
	_key.position = _move.key
	_key.scale = Vector3.ONE * 1.35
	var gold := Color("e8b43c")
	Props.part(_key, "drum", Vector3(0, 0.7, 0), Vector3(0.24, 1.4, 0.24), gold)
	for s: float in [-1.0, 1.0]:
		Props.part(_key, "box", Vector3(0.36 * s, 1.7, 0), Vector3(0.18, 0.8, 0.18), gold)
		Props.part(_key, "box", Vector3(0, 1.7 + 0.4 * s, 0), Vector3(0.9, 0.18, 0.18), gold)


## Qui reste contre la clé la fait tourner.
func _wind(t: float) -> void:
	var near := fighters.filter(func(f): return not f.down and Vector2(lair.to_local(f.body.global_position).x - _move.key.x, lair.to_local(f.body.global_position).z - _move.key.z).length() < 1.7)
	if near:
		var was := _turned
		_turned += (_now - _before) / TURN * (1.0 + 0.5 * (near.size() - 1))
		_key.rotation.y = _turned * TAU * 1.5
		if int(_turned * 5.0) != int(was * 5.0):
			Music.sfx("knock")
		if _turned >= 1.0 and near.any(func(f): return f.mine):
			if Net.on():
				Net.fight.rpc("propre", [0])
			_own_news(0)
	elif t > _move.time - 0.6:
		_key.scale = Vector3.ONE * maxf(0.05, (_move.time - t) / 0.6)


func _own_news(_what: int) -> void:
	if _move.get("kind") != "propre" or _done:
		return
	_done = true
	_shout(antre.on_screen(_move.key + Vector3.UP * 3.4), "Un tour de plus !", Ink.GOLD)
	Music.play_file(Antre.SFX + "boss_cri.ogg", -4.0, 1.6)
	antre.flash(0.3, 0.3)
	_hurt = 1.0
	if is_instance_valid(_key):
		_key.queue_free()
	_move.time = _now - _move.t0 + 0.5
	if Net.leading():
		_lose(full * 0.10)


func _ring_open() -> bool:
	if _ring.get("ear", false):
		return _now >= _ring.at - _ring.beat and _now <= _ring.at + 0.25
	return super()


## Pas de cercle dans le noir : l'oreille seule.
func _paint() -> void:
	if not _ring.get("ear", false):
		super()


func _finish_move() -> void:
	super()
	# Les autres ont pu tourner la clé pendant que celui-ci était en pause, dans le noir.
	if _black:
		_shut_lid(false)
	if is_instance_valid(_key):
		_key.queue_free()


func _sweep() -> void:
	super()
	if _black:
		_shut_lid(false)
	if is_instance_valid(_key):
		_key.queue_free()
