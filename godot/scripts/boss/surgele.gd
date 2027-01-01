class_name Surgele
extends MagmaFight
## Le Grand Surgelé. À lui : le blizzard. Trois blocs de glace tombent, il inspire, puis il souffle tout ce qu'il a : seul
## l'abri d'un bloc protège. Après, il bâille, et l'on tire.

const BLOWS := 4.3
const CALM := 7.2
var _blocks: Array[Dictionary] = []
var _wind: CPUParticles3D


func _init() -> void:
	lesson = [["bond", "propre", "morsure", "pluie"], ["propre", "deluge", "morsure", "vague"]]
	every = [["bond", "propre", "pluie", "morsure"], ["deluge", "propre", "vague", "morsure"]]


## Un gros glaçon, pointe en bas.
func _boulder(parent: Node3D, at: Vector3, big: float) -> Node3D:
	return lair._rock(parent, randi() % 7, at, Vector3(0.8, 1.5, 0.8) * big, [Color("cfe9f5"), Color("a4dddb"), Color("73bed3")][randi() % 3])


func _plan_own(dice: RandomNumberGenerator) -> void:
	_move.spots = []
	for x: float in [-5.4, 0.0, 5.4]:
		_move.spots.append(Vector3(x + dice.randf_range(-1.4, 1.4), 0, dice.randf_range(1.8, 3.0)))
	# À vif, il n'en tombe que deux.
	if phase:
		_move.spots.remove_at(dice.randi() % 3)
	_move.time = CALM + 3.6


func _do_own(t: float) -> void:
	for i in _move.spots.size():
		if _at(0.1 + 0.15 * i):
			_mark(_move.spots[i], 1.25, _move.t0 + 1.7 + 0.15 * i, "meteore").shelter = true
	var up := smoothstep(1.6, 2.2, t) * (1.0 - smoothstep(CALM + 2.9, CALM + 3.5, t))
	var pant := smoothstep(2.2, 4.1, t) * (1.0 - smoothstep(BLOWS, BLOWS + 0.3, t))
	var blow := smoothstep(BLOWS, BLOWS + 0.2, t) * (1.0 - smoothstep(CALM - 0.4, CALM, t))
	var yawn := smoothstep(CALM, CALM + 0.5, t)
	if t > 1.6:
		_show_fish(Vector3(0, lerpf(-7.0, 3.6, up) + 0.15 * sin(t * 3.0), -9.0 - 1.5 * pant + 1.0 * blow), Vector2(0.55, -0.15 + 0.35 * blow - 0.6 * yawn), 0.03 * blow * sin(t * 60.0))
		antre.fish_long = LONG * (1.0 + 0.18 * pant + 0.08 * yawn)
	if _at(1.7):
		lair.splash(Vector3(0, 0, -9), 1.8)
	if _at(2.3):
		_shout(antre.on_screen(Vector3(0, 6.0, -9)), "Il inspire…", Ink.PAPER)
		Music.foley("souffle", 4.0, 0.45)
	if t > 2.3 and t < BLOWS:
		# Tout glisse un peu vers lui.
		for f in fighters:
			if f.mine and not f.down:
				f.body.global_position.z -= 0.9 * (_now - _before)
	if _at(BLOWS):
		Music.play_file(Antre.SFX + "boss_cri.ogg", -4.0, 0.75)
		Music.foley("souffle", 6.0, 0.6)
		antre.lines(0.8, true, 2.4)
		_wind = lair._motes(Color.WHITE, Vector3(0, -2.0, 30.0), 420, 0.15)
		_wind.lifetime = 0.55
		_wind.preprocess = 0.0
	if blow > 0.6:
		antre.shake = maxf(antre.shake, 0.07)
		for f in fighters:
			if not _sheltered(lair.to_local(f.body.global_position)):
				_wound(f)
	# Pas avant que le vent soit tombé : il toucherait ceux qui sont à l'abri.
	if _at(CALM):
		_melt()
	if _at(CALM + 0.1):
		_shout(antre.on_screen(Vector3(0, 6.0, -9)), "Il bâille !", Ink.GOLD)
		Music.foley("souffle", 3.0, 0.35)
	for i in 3:
		var beat: float = PACE[phase].tell
		if _at(CALM + 0.3 + i * beat * 1.12):
			_aim_at(i, CALM + 0.3 + i * beat * 1.12 + beat, beat)


## Derrière un bloc, vu de lui.
func _sheltered(at: Vector3) -> bool:
	return _blocks.any(func(one): return absf(at.x - one.at.x) < 1.35 and at.z > one.at.z)


func _landed(at: Vector3) -> void:
	if _move.get("kind") != "propre":
		return
	var block := Node3D.new()
	lair.add_child(block)
	block.position = at
	for k in 4:
		lair._rock(block, k * 2, Vector3(0.45 * (k % 2) - 0.2, 0.5 + 0.5 * k, 0.15 * (k % 3)), Vector3(1.35 - 0.16 * k, 1.0, 1.0), [Color("cfe9f5"), Color("a4dddb"), Color("e9f4fa"), Color("b8dcec")][k])
	Props.pillar(block, Vector3.ZERO, 0.95, 3.0)
	_blocks.append({"at": at, "view": block})


func _melt() -> void:
	for one in _blocks:
		Torch.burst(lair, one.at + Vector3.UP, 24, 6.0, 0.24, -12.0)
		one.view.queue_free()
	_blocks.clear()
	if is_instance_valid(_wind):
		_wind.queue_free()


func _sweep() -> void:
	super()
	_melt()
