class_name Brochet
extends Laque
## Don Magouille, une fois à l'eau : un brochet immense. On se bat debout sur une table qui flotte, et il jette ses
## livraisons, une par zone : le charbon, la glace, le miel, les épices, les cloches. Après chacune, il rit la gueule ouverte.

const WAYS := ["charbon", "glace", "miel", "epices", "cloches"]
const CALLS := {"charbon": "Le charbon !", "glace": "La glace !", "miel": "Le miel !", "epices": "Les épices !", "cloches": "Les cloches !"}
const HALF := 1.7
const STANDS := [-7.6, -3.8, 0.0, 3.8, 7.6]
var _owns := 0


func _init() -> void:
	lesson = [["bond", "propre", "morsure", "propre"], ["propre", "vague", "propre", "deluge", "propre"]]
	every = [["propre", "bond", "propre", "morsure"], ["propre", "deluge", "propre", "vague", "propre"]]


## Une cloche d'argent, comme sur les tables.
static func bell(root: Node3D, big := 1.0) -> void:
	var dome := []
	for k in 9:
		dome.append(Vector2(1.0 * cos(k * PI / 16.0), 0.9 * sin(k * PI / 16.0)) * big)
	Props.turned(root, dome, Vector3.ZERO, Color("dfe6ee"), 20)
	Props.part(root, "drum", Vector3.ZERO, Vector3(2.16, 0.1, 2.16) * big, Color("b9c4d2"))
	Props.part(root, "ball", Vector3(0, 0.98 * big, 0), Vector3.ONE * 0.24 * big, Color("ffc93c"))


func _boulder(parent: Node3D, at: Vector3, big: float) -> Node3D:
	var made := Node3D.new()
	parent.add_child(made)
	made.position = at
	match _move.get("way", ""):
		"cloches":
			bell(made, big * 1.25)
		"miel":
			Props.part(made, "ball", Vector3.ZERO, Vector3.ONE * 1.1 * big, Color("ffc21f"))
		"charbon":
			for i in 3:
				var a := i * 2.1
				Props.part(made, "ball", Vector3(cos(a), 0.3 * i - 0.3, sin(a)) * 0.35 * big, Vector3(1.0, 0.9, 1.0) * big, Color("2a2530"))
				Props.part(made, "ball", Vector3(cos(a + 1.0), 0.2 * i, sin(a + 1.0)) * 0.5 * big, Vector3.ONE * 0.5 * big, Color("ff7a2c"), true)
		_:
			# Le reste du temps, c'est la vaisselle.
			Props.part(made, "drum", Vector3.ZERO, Vector3(1.9, 0.12, 1.9) * big, Color("fff8ec"))
			Props.part(made, "drum", Vector3.UP * 0.05 * big, Vector3(1.2, 0.08, 1.2) * big, Color("c9d8ea"))
	return made


## Dans l'ordre des zones, d'un combat à l'autre : tout le monde voit la même (les dés voyagent).
func _choose(kind := "") -> Dictionary:
	var made := super(kind)
	if made.kind == "propre":
		made.dice = made.dice - made.dice % WAYS.size() + _owns % WAYS.size()
		_owns += 1
	return made


func _plan_own(dice: RandomNumberGenerator) -> void:
	_move.way = WAYS[_move.dice % WAYS.size()]
	_move.passes = []
	_move.sides = []
	_move.holes = []
	match _move.way:
		"charbon":
			_plan_rocks(dice, 7 + fighters.size(), 1.0, 0.6)
			_move.shut = 1.0 + 0.6 * (7 + fighters.size()) + ROCK_TIME - 0.5
		"glace":
			_plan_waves(dice, ["basse", "traitre", "haute"] if phase else ["basse", "traitre"], 2.6, 1.9)
			_move.shut = 2.6 + (6.3 if phase else 4.0)
		"miel":
			_move.lanes = [LANES_AT[dice.randi() % 3], LANES_AT[dice.randi() % 3]]
			_plan_rocks(dice, 5 + fighters.size(), 1.9, 0.7)
			_move.shut = 1.9 + 0.7 * (5 + fighters.size()) + ROCK_TIME - 0.5
		"epices":
			var side := dice.randi() % 2 * 2 - 1
			_move.sides = [side, -side, side if dice.randi() % 2 else -side]
			_move.shut = 1.0 + 3.0 * (HALF + 1.3)
		"cloches":
			for i in 3:
				_move.holes.append(dice.randi() % STANDS.size())
			_move.shut = 0.8 + 3 * 2.3 + 0.8
	_move.count = 3 + phase
	_move.time = _move.shut + 1.0 + _move.count * PACE[phase].tell * 1.15 + 0.7


const LANES_AT := [1.6, 3.6, 5.6]


func _do_own(t: float) -> void:
	if _at(0.2):
		antre.swim(Vector3(0, 0, -9), Vector3(1, 0, 0), 0.8)
		_shout(Vector2(640, 200), CALLS[_move.way], Ink.PAPER)
		Music.play_file(Antre.SFX + "crache.ogg", -4.0, 0.8)
	for i in _move.rocks.size():
		if _at(_move.rocks[i].at):
			_aim_rock(i)
	for wave: Dictionary in _move.waves:
		if _at(wave.at):
			_send_wave(wave)
	match _move.way:
		"miel":
			for i in 2:
				if _at(0.7 + 0.5 * i) and (i == 0 or _move.lanes[1] != _move.lanes[0]):
					_spread(_move.lanes[i], 1.0 if i else -1.0)
		"epices":
			_do_spices(t)
		"cloches":
			for i: int in _move.holes.size():
				if _at(0.8 + 2.3 * i):
					# Quatre cloches, cinq places : il reste toujours où aller.
					for k in STANDS.size():
						if k != _move.holes[i]:
							_mark(Vector3(STANDS[k], 0, 3.6), 1.9, _now + 1.9, "meteore")
	_laugh(t - _move.shut)


## Un nuage de piment sur la moitié de la table, puis sur l'autre.
func _do_spices(t: float) -> void:
	for i: int in _move.sides.size():
		var side: float = _move.sides[i]
		var starts := 1.0 + i * (HALF + 1.3)
		if _at(starts):
			_red(Vector3(5.2 * side, 0.05, 3.5), Vector2(10.0, 7.6), int(HALF / 0.3))
			Music.foley("souffle", 2.0, 0.7)
		if t > starts + HALF and t < starts + HALF + 1.0:
			if Engine.get_process_frames() % 3 == 0:
				for k in 3:
					Torch.burst(lair, Vector3(side * randf_range(0.8, 9.6), 0.4, randf_range(0.4, 6.6)), 12, 3.0, 0.42, 1.0, 0.8)
			for f in fighters:
				if lair.to_local(f.body.global_position).x * side > 0.2:
					_wound(f)


## Il rit, la gueule grande ouverte. C'est là qu'on tire.
func _laugh(u: float) -> void:
	if u < 0.0:
		return
	if _at(_move.shut + 0.02):
		lair.splash(Vector3(0, 0, -8), 1.8)
	if _at(_move.shut + 0.4):
		_shout(antre.on_screen(Vector3(0, 7.2, -8)), "Il rit !", Ink.GOLD)
		Music.play_file(Antre.SFX + "boss_cri.ogg", -8.0, 0.8)
	var last: float = _move.time - _move.shut
	var up := smoothstep(0.0, 0.7, u) * (1.0 - smoothstep(last - 0.6, last, u))
	_show_fish(Vector3(1.6 * sin(u * 1.2), lerpf(-7.0, 3.7, up) + 0.12 * absf(sin(u * 9.0)), -8.0), Vector2(1.0, 0.12 + 0.06 * sin(u * 9.0)))
	var beat: float = PACE[phase].tell
	for i: int in _move.count:
		var when: float = _move.shut + 0.8 + i * beat * 1.15
		if _at(when):
			_aim_at(i, when + beat, beat)


## Le miel seul colle ; le reste se casse, c'est tout.
func _landed(at: Vector3) -> void:
	if _move.get("way") == "miel":
		super(at)


func _own_news(_what: int) -> void:
	pass
