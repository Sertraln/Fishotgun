class_name MagmaFight
extends Node3D
## Le combat contre le Croque-Magma : tous les lapins sur la même corniche, un seul poisson pour tous. On esquive en
## marchant et en sautant ; on tire quand le cercle se referme, comme à la pêche.
##
## À plusieurs en ligne, celui qui mène la scène (net.gd) choisit les attaques et compte la vie du poisson. Chacun joue
## chez soi l'attaque annoncée et ne juge que son propre lapin : personne ne perd un cœur à cause du réseau.

signal settled(won: bool)

const HEARTS := 3
## Vie du poisson pour un joueur, et part de plus pour chaque ami. Un bon tir de lance en ôte 10.
const LIFE := 225.0
const MORE := 0.85
## Selon sa colère (0, 1 ou 2) : écart permis, écart d'un tir parfait, temps d'un demi-bond, repos entre deux attaques.
const GOOD := [0.19, 0.17, 0.15]
const PERFECT := [0.065, 0.058, 0.05]
const BEAT := [1.0, 0.88, 0.78]
const REST := [1.0, 0.7, 0.45]
## Le premier tour apprend les attaques une par une.
const LESSON := ["bond", "cailloux", "bond", "vague", "charge"]
const KINDS := ["bond", "cailloux", "vague", "charge", "cri"]
const DIVE := 0.95
const LONG := 9.0
const ROCK_REACH := 1.15
const CRASH_REACH := 2.8
const WAVE_TOP := 0.62
## Après un coup, on est tranquille un moment.
const GRACE := 1.7
const HELP_REACH := 1.8
const HELP_TIME := 1.4

var antre: Antre
var world: Node3D
var lair: Lair
var hp := LIFE
var full := LIFE
var rage := 0
## Un par lapin : key (numéro de connexion, ou place), number (P1 à P4), body, mine, hearts, down, safe, help, left, ring.
var fighters: Array[Dictionary] = []
var _now := 0.0
var _before := 0.0
var _move := {}
var _next := {}
var _gap := 1.2
var _count := 0
var _bag: Array = []
var _last := ""
## La cible en cours : id, at (l'instant juste), beat, feint. Vide : rien à viser.
var _ring := {}
## Ce qui va tomber : at, reach, when, mark, et le caillou qui vole.
var _falls: Array[Dictionary] = []
var _waves: Array[Dictionary] = []
var _hurt := 0.0
var _over := false
var _ready_peers := {}
var _root: Control
var _ink: Control
var _pixels: SubViewport
var _life: FishLife
var _cross: Crosshair
var _mouse := Vector2.ZERO
var _cards: Array[Control] = []


func begin(home: Antre) -> void:
	antre = home
	world = home.world
	lair = home.lair
	_muster()
	full = LIFE * (1.0 + MORE * (fighters.size() - 1))
	hp = full
	_build_ui()
	Net.fought.connect(_hear)
	if Net.on():
		Net.fight.rpc("pret", [])


## Qui se bat, et où il commence.
func _muster() -> void:
	var far := Net.watchers()
	if far.size() > 1:
		for one in far:
			var mine: bool = one.peer == multiplayer.get_unique_id()
			var pal: Node3D = world.players[0]
			if not mine:
				pal = world.pals.all.filter(func(p): return p.peer == one.peer).pop_front()
			if pal:
				_enlist(one.peer, Net.team.find(one), pal, mine)
	else:
		for one: CharacterBody3D in world.players:
			_enlist(one.seat, one.number(), one, true)
	for i in fighters.size():
		var f := fighters[i]
		if not f.mine:
			continue
		var x := (i - (fighters.size() - 1) / 2.0) * 2.6
		f.body.arrive(lair.to_global(Vector3(x, 0.1, 4.6)), lair.to_global(Vector3(x, 0, -10)), true)
		f.body.foe = lair.to_global(Vector3(0, 0, -16))
		if is_instance_valid(f.body._load):
			f.body._load.hide()
		if f.body._arms:
			f.body._arms.wanted = 1.0
		var worn := f.body.model.find_child("Shotgun", true, false) as MeshInstance3D
		var gun := MeshInstance3D.new()
		add_child(gun)
		Weapons.dress(gun, f.weapon, Weapons.skin(f.weapon, f.level))
		f.gun = gun
		f.gun_size = worn.global_basis.get_scale().x if worn else 1.0
		if worn:
			worn.hide()


func _enlist(key: int, number: int, body: Node3D, mine: bool) -> void:
	var kit: Game.Kit = Game.kits[body.seat if mine else 0]
	var weapon: String = kit.weapon if mine and kit.weapon else "lance"
	var level := maxi(1, int(kit.arms.get(weapon, 1))) if mine else 1
	fighters.append({"key": key, "number": number, "body": body, "mine": mine, "hearts": HEARTS, "down": false, "safe": 0.0, "help": 0.0,
		"weapon": weapon, "level": level, "arm": Weapons.stats(weapon, level), "left": 0, "ring": -1, "streak": 0, "gun": null})


## Ce qu'ôte un bon tir. La racine rapproche les armes : la lance du début suffit, une arme montée va deux fois plus vite.
static func force(arm: Dictionary) -> float:
	var shots: int = arm.get("shots", 1)
	return 10.0 * sqrt(Weapons.punch(arm) * shots / Weapons.punch(Weapons.stats("lance", 1))) / shots


# --- Déroulé -------------------------------------------------------------------

func _process(delta: float) -> void:
	if _over or not antre:
		return
	_prune()
	_before = _now
	_now += delta
	_hurt = move_toward(_hurt, 0.0, delta * 3.0)
	if not _move.is_empty():
		call("_do_" + _move.kind, _now - _move.t0)
		if _now - _move.t0 >= _move.time:
			_finish_move()
	elif not _next.is_empty():
		_open(_next)
		_next = {}
	elif Net.leading() and _all_ready():
		_gap -= delta
		if _gap <= 0.0:
			var made := _choose()
			if Net.on():
				Net.fight.rpc("geste", [made.n, made.kind, made.dice, made.spots, made.rage])
			_open(made)
	_tumble()
	_roll_waves()
	for f in fighters:
		if f.mine:
			_tend(f, delta)
	antre.paint.set_shader_parameter("heat", 0.75 * _hurt + (0.10 + 0.06 * sin(_now * 6.0)) * rage)
	_ink.queue_redraw()
	_refresh()
	if fighters.is_empty() or fighters.all(func(f): return f.down):
		_settle(false)


func _all_ready() -> bool:
	return _now > 8.0 or fighters.all(func(f): return f.mine or _ready_peers.has(f.key))


## Quelqu'un a quitté la partie : on continue sans lui.
func _prune() -> void:
	var far := Net.watchers().map(func(one): return one.peer)
	for f in fighters.duplicate():
		if not is_instance_valid(f.body) or (f.body is Pal and not f.key in far):
			if f.gun:
				f.gun.queue_free()
			fighters.erase(f)
			_deal_cards()


func _choose() -> Dictionary:
	_count += 1
	var kind := ""
	var now := 2 if hp < full / 3.0 else 1 if hp < full * 2.0 / 3.0 else 0
	if now > rage:
		kind = "cri"
	elif _count <= LESSON.size() and now == 0:
		kind = LESSON[_count - 1]
	else:
		if _bag.is_empty():
			_bag = ["bond", "cailloux", "vague", "charge", "bond"] if now < 2 else ["bond", "cailloux", "vague", "charge", "charge", "bond"]
			_bag.shuffle()
			# Jamais deux fois la même de suite, bonds à part.
			if _bag[0] == _last:
				_bag.push_back(_bag.pop_front())
		kind = _bag.pop_front()
	_last = kind
	# Où ça tombe : sur chacun d'abord, puis autour.
	var spots := PackedVector3Array()
	var up := fighters.filter(func(f): return not f.down)
	for i in 4 + 2 * now + up.size():
		var near: Vector3 = lair.to_local(up[i % up.size()].body.global_position) if up else Vector3(0, 0, 4)
		if i >= up.size():
			near += Vector3(randf_range(-3.4, 3.4), 0, randf_range(-2.4, 2.4))
		spots.append(_on_ledge(near))
	return {"n": _count, "kind": kind, "dice": randi() % 100000, "spots": spots, "rage": now}


static func _on_ledge(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, -Lair.WIDE + 0.4, Lair.WIDE - 0.4), 0.0, clampf(p.z, Lair.FRONT + 0.4, Lair.BACK - 0.3))


## Prépare tout ce que l'attaque a de hasardeux : les mêmes dés chez tout le monde.
func _open(made: Dictionary) -> void:
	_move = made
	_move.t0 = _now
	_count = maxi(_count, made.n)
	var dice := RandomNumberGenerator.new()
	dice.seed = made.dice
	var beat: float = BEAT[made.rage]
	match made.kind:
		"bond":
			_move.hops = []
			var side := 1.0 if dice.randf() < 0.5 else -1.0
			var start := 0.0
			for i in 1 + made.rage:
				var from := Vector3(-side * dice.randf_range(8.0, 11.0), Lair.LAVA, dice.randf_range(-13.0, -8.0))
				var to := Vector3(side * dice.randf_range(7.0, 11.0), Lair.LAVA, dice.randf_range(-14.0, -9.0))
				# Un premier bond n'est jamais une feinte.
				_move.hops.append({"start": start, "from": from, "to": to, "feint": i > 0 and dice.randf() < 0.3 + 0.08 * made.rage, "high": dice.randf_range(6.0, 8.0)})
				start += DIVE + 2.0 * beat
				side = -side
			_move.time = start + 0.2
		"cailloux":
			_move.x = dice.randf_range(-6.5, 6.5)
			_move.every = [0.42, 0.34, 0.27][made.rage]
			_move.last = 0.9 + _move.every * made.spots.size()
			_move.time = _move.last + 2.1
		"vague":
			_move.side = 1.0 if dice.randf() < 0.5 else -1.0
			_move.count = 1 + made.rage
			_move.every = [1.4, 1.25, 1.1][made.rage]
			_move.time = 1.0 + _move.every * _move.count + 1.3
		"charge":
			_move.wait = [1.5, 1.3, 1.15][made.rage]
			_move.spot = Vector3(clampf(made.spots[0].x, -5.5, 5.5), 0, minf(made.spots[0].z, 4.2))
			_move.side = 1.0 if _move.spot.x < 0.0 else -1.0
			_mark(_move.spot, CRASH_REACH, _now + _move.wait)
			_move.time = _move.wait + 4.3
		"cri":
			_move.time = 3.0


func _finish_move() -> void:
	_move = {}
	_ring = {}
	antre.fish.hide()
	antre.shade_near = 0.0
	_gap = REST[rage]


## Vrai l'image où l'attaque passe cet instant.
func _at(when: float) -> bool:
	return _before - _move.t0 < when and _now - _move.t0 >= when


func _show_fish(at: Vector3, way: Vector2, twist := 0.0) -> void:
	antre.fish.show()
	antre.fish_at = at
	antre.fish_way = way
	antre.fish_long = LONG * (1.0 + 0.06 * _hurt)
	antre.fish_twist = twist + 0.25 * _hurt * sin(_hurt * 18.0)


func _aim_at(id: int, when: float, beat: float, feint := false) -> void:
	_ring = {"id": _move.n * 10 + id, "at": _move.t0 + when, "beat": beat, "feint": feint}


# --- Ses attaques --------------------------------------------------------------

## Il traverse le lac d'un bond : c'est là qu'on tire. En colère, il crache au passage.
func _do_bond(t: float) -> void:
	var beat: float = BEAT[_move.rage]
	for i in _move.hops.size():
		var hop: Dictionary = _move.hops[i]
		var u: float = t - hop.start
		if u < 0.0 or u > DIVE + 2.0 * beat:
			continue
		if u < DIVE:
			var before: Vector3 = _move.hops[i - 1].to if i else Vector3(-hop.from.x * 0.4, 0, -22)
			antre.fish.hide()
			antre.swim(before.lerp(hop.from, smoothstep(0.0, 0.85, u / DIVE)), hop.from - before, smoothstep(0.0, 0.3, u))
			return
		if _at(hop.start + DIVE):
			lair.splash(hop.from, 1.2)
			_aim_at(i, hop.start + DIVE + beat, beat, hop.feint)
		antre.shade_near = 0.0
		var p := (u - DIVE) / (2.0 * beat)
		var where := func(k: float) -> Vector3:
			var s := k * 2.0 - 1.0
			return hop.from.lerp(hop.to, k) + Vector3.UP * ((1.0 - pow(absf(s), 2.4)) * float(hop.high) - 1.5)
		var here: Vector3 = where.call(p)
		_show_fish(here, antre.on_screen(where.call(p + 0.04)) - antre.on_screen(here))
		if _move.rage > 0 and _at(hop.start + DIVE + beat * 1.15):
			Music.play_file("res://assets/sfx/crache.ogg", -5.0, randf_range(0.9, 1.1))
			for k in mini(fighters.size() + _move.rage - 1, _move.spots.size()):
				_spit(here, _move.spots[(i * 2 + k) % _move.spots.size()], 1.25)
		if p > 0.97 and _at(hop.start + DIVE + 2.0 * beat - 0.05):
			lair.splash(hop.to, 1.0)


## Il sort la tête et crache ses cailloux un par un. Quand il reprend son souffle, on le vise.
func _do_cailloux(t: float) -> void:
	var toward := -1.0 if _move.x > 0.0 else 1.0
	var spot := Vector3(_move.x, 0, -8.5)
	if t < 0.5:
		antre.swim(spot, Vector3(toward, 0, 0), t / 0.3)
		return
	if _at(0.5):
		lair.splash(spot, 0.9)
		antre.shade_near = 0.0
	var kick := 0.0
	for i in _move.spots.size():
		var when: float = 0.9 + _move.every * i
		if _at(when):
			Music.play_file("res://assets/sfx/crache.ogg", -5.0, randf_range(0.9, 1.15))
			_spit(spot + Vector3(toward * 3.2, 2.8, 0.5), _move.spots[i], [1.35, 1.2, 1.05][_move.rage])
		if t > when:
			kick = maxf(kick, 1.0 - (t - when) / 0.25)
	if _at(_move.last):
		_aim_at(0, _move.last + 1.0, 1.0)
	var up := smoothstep(0.5, 0.85, t) - smoothstep(_move.last + 1.5, _move.last + 1.95, t)
	var breath: float = sin(t * 9.0) * 0.12 if t > _move.last else 0.0
	_show_fish(spot + Vector3(-toward * 0.6 * kick, lerpf(-6.5, 1.4, up) + breath, 0), Vector2(toward, -0.55 - 0.35 * kick))
	if up <= 0.0:
		antre.fish.hide()


## Un plat, et la lave déferle sur la corniche : il faut sauter.
func _do_vague(t: float) -> void:
	var from := Vector3(-_move.side * 5.0, Lair.LAVA, -17.0)
	if t < 0.35:
		antre.swim(from, Vector3(_move.side, 0, 0), t / 0.3)
	elif t < 1.0:
		if _at(0.35):
			lair.splash(from, 0.7)
		antre.shade_near = 0.0
		var p := (t - 0.35) / 0.65
		_show_fish(from.lerp(Vector3(0, Lair.LAVA, -15.0), p) + Vector3.UP * (sin(p * PI) * 6.5 - 0.5), Vector2(_move.side, -0.7 + 0.9 * p))
	elif _at(1.0):
		antre.fish.hide()
		lair.splash(Vector3(0, 0, -14.0), 2.0)
		antre.shake = 0.22
	for i in _move.count:
		if _at(1.05 + _move.every * i):
			_waves.append({"z": -12.5, "speed": [8.5, 9.4, 10.3][_move.rage], "node": _wave_mesh()})


## Il s'abat sur la corniche, et y reste coincé un moment : trois tirs de suite.
func _do_charge(t: float) -> void:
	var spot: Vector3 = _move.spot
	var from := Vector3(spot.x - _move.side * 9.0, Lair.LAVA, -9.0)
	var fly := 0.75
	var land := Vector3(spot.x - _move.side * 1.6, 2.1, 0.3)
	var hit: float = _move.wait
	if t < hit - fly:
		antre.swim(from.lerp(Vector3(0, 0, -20), 1.0 - smoothstep(0.0, hit - fly, t)), Vector3(_move.side, 0, 0.4), t / 0.3)
		return
	if _at(hit - fly):
		lair.splash(from, 1.4)
		Music.play_file("res://assets/sfx/boss_cri.ogg", -9.0, 1.35)
	antre.shade_near = 0.0
	if t < hit:
		var p := (t - hit + fly) / fly
		_show_fish(from.lerp(land, p) + Vector3.UP * sin(p * PI) * 6.0, Vector2(_move.side, lerpf(-1.1, 1.0, p)))
		return
	if _at(hit):
		antre.shake = 0.35
		Music.sfx("crash")
		lair.drop(Vector3(spot.x + 7.0, Lair.LAVA, -9), 0.8)
		antre.dust = Color(0.55, 0.45, 0.42, 0.85)
		antre._dust(lair, spot + Vector3(_move.side * 2.0, 0.1, 0.4), 12, 1.5, 1.2)
	var stuck: float = t - hit
	for i in 3:
		if _at(hit + 0.15 + 0.95 * i):
			_aim_at(i, hit + 0.15 + 0.95 * i + 0.8, 0.8)
	if stuck < 3.3:
		_show_fish(land + Vector3(0, 0.12 * absf(sin(stuck * 11.0)), 0), Vector2(_move.side, 0.75), 0.07 * sin(stuck * 23.0))
	else:
		var p := clampf((stuck - 3.3) / 0.7, 0.0, 1.0)
		if _at(hit + 3.95):
			lair.splash(from, 1.0)
		_show_fish(land.lerp(from + Vector3.DOWN * 4.0, p) + Vector3.UP * sin(p * PI) * 4.5, Vector2(-_move.side, lerpf(-0.8, 1.2, p)))
		if p >= 1.0:
			antre.fish.hide()


## Il change d'humeur : un cri, la voûte tremble, et tout le monde retrouve un cœur.
func _do_cri(t: float) -> void:
	if _at(0.0) or t < 0.02:
		antre.shade_near = 0.0
	if _at(0.3):
		lair.splash(Vector3(0, 0, -12), 1.8)
		rage = _move.rage
	var up := smoothstep(0.3, 0.75, t) - smoothstep(2.45, 2.9, t)
	if t > 0.3:
		_show_fish(Vector3(0, lerpf(-7.0, 4.6, up), -12), Vector2(0.75, -1.0 + 0.1 * sin(t * 40.0)), 0.05 * sin(t * 47.0))
	if _at(0.8):
		Music.play_file("res://assets/sfx/boss_cri.ogg", 0.0, 1.0 + 0.06 * _move.rage)
		antre.shake = 0.4
		antre.lines(0.9, true, 1.4)
		for i in 6:
			lair.drop(Vector3(randf_range(-14, 14), Lair.LAVA, randf_range(-24, -8)), randf_range(0.8, 1.7))
		for f in fighters:
			if f.mine:
				if f.down:
					_rise(f)
				else:
					f.hearts = mini(HEARTS, f.hearts + 1)
					_tell(f)
					_say(f, "Courage !", Color("7df0dc"))


# --- Ce qui fait mal -------------------------------------------------------------

func _mark(at: Vector3, reach: float, when: float) -> Dictionary:
	var ring := MeshInstance3D.new()
	var flat := PlaneMesh.new()
	flat.size = Vector2.ONE * reach * 2.0
	ring.mesh = flat
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/danger.gdshader")
	paint.set_shader_parameter("grain", 18.0 * reach)
	ring.material_override = paint
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lair.add_child(ring)
	ring.position = at + Vector3.UP * 0.05
	var made := {"at": at, "reach": reach, "from": _now, "when": when, "mark": ring, "rock": null}
	_falls.append(made)
	return made


## Un caillou en fusion quitte sa gueule, en cloche.
func _spit(from: Vector3, to: Vector3, time: float) -> void:
	var made := _mark(to, ROCK_REACH, _now + time)
	var rock := lair._rock(lair, randi() % 7, from, Vector3.ONE * 0.95, Color("4d2b32"))
	Props.part(rock, "ball", Vector3.ZERO, Vector3.ONE * 0.92, Color("ff7a2a"), true)
	made.rock = rock
	made.start = from
	Torch.burst(lair, from, 14, 4.0, 0.2)


func _tumble() -> void:
	for one in _falls.duplicate():
		var p: float = clampf((_now - one.from) / (one.when - one.from), 0.0, 1.0)
		one.mark.material_override.set_shader_parameter("fill", p)
		if one.rock:
			one.rock.position = one.start.lerp(one.at + Vector3.UP * 0.3, p) + Vector3.UP * sin(p * PI) * 5.0
			one.rock.rotation += Vector3(0.13, 0.09, 0.11)
		if p < 1.0:
			continue
		_falls.erase(one)
		one.mark.queue_free()
		if one.rock:
			one.rock.queue_free()
			Music.sfx("stone")
			Torch.burst(lair, one.at + Vector3.UP * 0.2, 18, 5.0, 0.16, -9.0)
			antre.dust = Color(0.5, 0.38, 0.36, 0.8)
			antre._dust(lair, one.at, 5, 0.8, 0.8)
			antre.shake = maxf(antre.shake, 0.07)
		for f in fighters:
			var off: Vector3 = lair.to_local(f.body.global_position) - one.at
			if Vector2(off.x, off.z).length() < one.reach and off.y < 1.3:
				_wound(f)


func _wave_mesh() -> Node3D:
	var made := Node3D.new()
	lair.add_child(made)
	var crest := MeshInstance3D.new()
	var form := PrismMesh.new()
	form.size = Vector3(1.5, 1.0, 24.0)
	form.left_to_right = 0.72
	crest.mesh = form
	crest.rotation.y = PI / 2.0
	crest.material_override = Cavern.liquid({"molten": true, "flow": Vector2(6, 9)}, Vector2(30, 3))
	crest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crest.extra_cull_margin = 8.0
	made.add_child(crest)
	var foam := CPUParticles3D.new()
	foam.amount = 60
	foam.lifetime = 0.5
	foam.local_coords = false
	foam.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	foam.emission_box_extents = Vector3(11, 0.1, 0.2)
	foam.direction = Vector3.UP
	foam.spread = 35.0
	foam.gravity = Vector3(0, -9, 0)
	foam.initial_velocity_min = 1.5
	foam.initial_velocity_max = 3.5
	foam.mesh = Torch.spark_mesh(0.17)
	foam.color_ramp = Torch.cooling()
	foam.position.y = 0.4
	made.add_child(foam)
	return made


func _roll_waves() -> void:
	for wave in _waves.duplicate():
		wave.z += wave.speed * (_now - _before)
		# Elle grossit dans le lac, monte sur la corniche, et s'étale au bout.
		var climb := smoothstep(-2.5, 0.2, wave.z)
		var size := smoothstep(-12.5, -7.0, wave.z) * (1.0 - smoothstep(Lair.BACK - 0.8, Lair.BACK + 1.2, wave.z))
		wave.node.position = Vector3(0, lerpf(Lair.LAVA, 0.0, climb) + 0.5 * size - 0.05, wave.z)
		wave.node.scale = Vector3(1.0, maxf(size, 0.02), 1.0)
		if wave.z - wave.speed * (_now - _before) < -0.8 and wave.z >= -0.8:
			Music.play_file("res://assets/sfx/gerbe_lave.ogg", -6.0, 0.8)
			antre.shake = maxf(antre.shake, 0.10)
		for f in fighters:
			var at := lair.to_local(f.body.global_position)
			if absf(at.z - wave.z) < 0.55 and at.y < WAVE_TOP:
				_wound(f)
		if wave.z > Lair.BACK + 1.2:
			_waves.erase(wave)
			wave.node.queue_free()


# --- Les lapins --------------------------------------------------------------------

func _wound(f: Dictionary) -> void:
	if not f.mine or f.down or _now < f.safe:
		return
	f.hearts -= 1
	f.safe = _now + GRACE
	Music.sfx("ko")
	antre.shake = maxf(antre.shake, 0.18)
	if f.hearts > 0:
		f.body.velocity.y = 5.0
		_say(f, "Aïe !", Ink.RED)
	else:
		_fall_down(f)
	_tell(f)


func _fall_down(f: Dictionary) -> void:
	f.down = true
	f.help = 0.0
	f.body.set_controls_enabled(false, true)
	f.body.set_physics_process(false)
	f.gun.hide()
	_say(f, "P%d à terre !" % (f.number + 1) if fighters.size() > 1 else "Aïe !", Ink.RED)
	var drop: Tween = f.body.create_tween().set_parallel()
	drop.tween_property(f.body, "global_position:y", lair.global_position.y + 0.02, 0.25).set_ease(Tween.EASE_IN)
	drop.tween_property(f.body.model, "rotation:x", -PI / 2.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _rise(f: Dictionary) -> void:
	f.down = false
	f.hearts = 1
	f.safe = _now + GRACE
	f.body.set_physics_process(true)
	f.body.set_controls_enabled(true, true)
	f.gun.show()
	Music.cue(660, 1.6)
	_say(f, "Debout !", Color("7df0dc"))
	_tell(f)


## Chaque image, pour un lapin joué ici : son arme, son clignotement, et l'ami qui le relève.
func _tend(f: Dictionary, delta: float) -> void:
	var body: CharacterBody3D = f.body
	body.model.visible = f.down or _now >= f.safe or int(_now * 12.0) % 2 == 0
	if f.down:
		var near := fighters.any(func(one): return not one.down and one.body.global_position.distance_to(body.global_position) < HELP_REACH)
		f.help = clampf(f.help + (delta if near else -delta) / HELP_TIME, 0.0, 1.0)
		if f.help >= 1.0:
			_rise(f)
		return
	var front: Vector3 = -body.model.global_basis.z.normalized() * Vector3(1, 0, 1)
	var at: Vector3 = body.global_position + Vector3.UP * BaitHunt.GRIP.y + front * BaitHunt.GRIP.z + front.cross(Vector3.UP) * BaitHunt.GRIP.x
	var aim: Vector3 = antre.fish.global_position if antre.fish.visible else body.global_position + front * 8.0 + Vector3.UP * 2.0
	var tilt := clampf(asin(clampf((aim - at).normalized().y, -1.0, 1.0)), -0.2, 0.45)
	var way: Vector3 = front * cos(tilt) + Vector3.UP * sin(tilt)
	var side: Vector3 = way.cross(Vector3.UP).normalized()
	f.gun.global_transform = Transform3D(Basis(side, -way, -side.cross(way)).orthonormalized().scaled(Vector3.ONE * f.gun_size), at)


# --- Tirer -------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _root:
		_mouse = (_mouse + event.relative * (Game.mouse_sensitivity / 0.15)).clamp(Vector2.ZERO, _root.size)


func _unhandled_input(event: InputEvent) -> void:
	if _over or not antre or get_tree().paused:
		return
	for f in fighters:
		if not f.mine:
			continue
		var seat: int = f.body.seat
		var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and seat == Party.piloted
		if click or event.is_action_pressed(Party.act(seat, "interact")):
			_fire(f, _mouse if click else antre.on_screen(antre.fish_at))
			get_viewport().set_input_as_handled()


func _slack(f: Dictionary) -> float:
	return GOOD[rage] * (1.0 + f.arm.wide * 0.004)


func _ring_open() -> bool:
	return not _ring.is_empty() and _now >= _ring.at - _ring.beat and _now <= _ring.at + 0.35


func _radius() -> float:
	return clampf(antre.on_screen(antre.fish_at).distance_to(antre.on_screen(antre.fish_at + Vector3(LONG, 0, 0))) * 0.36, 60.0, 130.0)


func _fire(f: Dictionary, mouse: Vector2) -> void:
	if f.down or not _ring_open():
		return
	if f.ring != _ring.id:
		f.ring = _ring.id
		f.left = int(f.arm.get("shots", 1))
	if f.left <= 0:
		return
	f.left -= 1
	Music.shot(f.weapon)
	if f.body.seat == Party.piloted:
		_cross.fire()
	var here := antre.on_screen(antre.fish_at)
	var on: bool = mouse.distance_to(here) <= _radius() * 0.95 + 14.0 + f.arm.wide
	var off: float = _now - _ring.at
	_shoot(f, here if on else mouse)
	if _ring.feint:
		# Il l'attendait : un caillou part droit sur le tireur.
		f.left = 0
		f.streak = 0
		_say(f, "Une feinte !", Ink.RED)
		_spit(antre.fish_at, _on_ledge(lair.to_local(f.body.global_position)), 1.1)
	elif not on:
		_say(f, "À côté !", Ink.PAPER)
	elif absf(off) > _slack(f):
		_say(f, "Trop tôt !" if off < 0.0 else "Trop tard !", Ink.PAPER)
	else:
		var perfect: bool = absf(off) <= PERFECT[rage] * (1.0 + 1.5 * f.arm.grab)
		var hit: float = force(f.arm) * (f.arm.crit if perfect else 1.0)
		f.streak = f.streak + 1 if perfect else 0
		_say(f, "PARFAIT !" if perfect else "Touché !", Ink.GOLD if perfect else Ink.PAPER)
		if perfect:
			Music.perfect(mini(f.streak, 3))
		else:
			Music.cue(560, 1.5)
		_dent()
		antre.shake = maxf(antre.shake, 0.12 if perfect else 0.06)
		if Net.on():
			Net.fight.rpc("coup", [hit])
		if Net.leading():
			_lose(hit)


func _dent() -> void:
	_hurt = 1.0
	Torch.burst(lair, antre.fish_at + Vector3(0, 0, 0.6), 26, 6.0, 0.2, -8.0)


## Le trait du tir, dessiné par-dessus l'image, comme à la pêche.
func _shoot(f: Dictionary, to: Vector2, tint := Color.WHITE) -> void:
	var fx := preload("res://scripts/fishing/shot_fx.gd").new()
	fx.kind = f.weapon
	fx.from = antre.on_screen(lair.to_local(f.gun.global_position if f.gun else f.body.global_position + Vector3.UP))
	fx.to = to
	fx.glow = f.arm.tint
	fx.modulate = tint
	_pixels.add_child(fx)


func _lose(hit: float) -> void:
	hp = maxf(0.0, hp - hit)
	if Net.on():
		Net.fight.rpc("vie", [hp])
	if hp <= 0.0:
		_settle(true)


func _settle(won: bool) -> void:
	if _over:
		return
	# En ligne, c'est celui qui mène qui l'annonce : tout le monde sort du combat en même temps.
	if Net.on() and Net.leading():
		Net.fight.rpc("fin", [won])
	elif not Net.leading() and not won and fighters:
		return
	_over = true
	settled.emit(won)


# --- En ligne ------------------------------------------------------------------------

func _tell(f: Dictionary) -> void:
	if Net.on():
		Net.fight.rpc("etat", [f.hearts, f.down])


## Ce que les autres annoncent. Rien n'est cru sans être vérifié : la forme, les bornes, et qui a le droit de le dire.
func _hear(peer: int, what: String, data: Array) -> void:
	var who := fighters.filter(func(f): return f.key == peer and not f.mine)
	if who.is_empty():
		return
	var f: Dictionary = who[0]
	var head: bool = Net._head().get("peer") == peer
	match what:
		"pret":
			_ready_peers[peer] = true
		"coup":
			if data.size() == 1 and data[0] is float and is_finite(data[0]):
				_shoot(f, antre.on_screen(antre.fish_at), Color(Color.WHITE.lerp(Kin.SEATS[f.number], 0.5), 0.6))
				_dent()
				if Net.leading():
					_lose(clampf(data[0], 0.0, 60.0))
		"vie":
			if head and data.size() == 1 and data[0] is float and is_finite(data[0]):
				hp = clampf(data[0], 0.0, hp)
		"etat":
			if data.size() == 2 and data[0] is int and data[1] is bool:
				f.hearts = clampi(data[0], 0, HEARTS)
				if data[1] and not f.down:
					_say(f, "P%d à terre !" % (f.number + 1), Ink.RED)
				f.down = data[1]
				f.body.down = data[1]
		"geste":
			if head and data.size() == 5 and data[0] is int and data[1] in KINDS and data[2] is int and data[3] is PackedVector3Array and data[4] is int and data[3].size() in range(1, 13):
				var spots := PackedVector3Array()
				for spot: Vector3 in data[3]:
					spots.append(_on_ledge(spot) if spot.is_finite() else Vector3(0, 0, 4))
				# En retard (la pause), on saute directement à la dernière annoncée.
				_next = {"n": data[0], "kind": data[1], "dice": data[2], "spots": spots, "rage": clampi(data[4], 0, 2)}
		"fin":
			if head and data.size() == 1 and data[0] is bool and not _over:
				_over = true
				settled.emit(data[0])


# --- Écran ---------------------------------------------------------------------------

func _build_ui() -> void:
	var ui := CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := BaitHunt.sheet(_root)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pixels = frame.get_child(0)
	_ink = Control.new()
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink.draw.connect(_paint)
	_pixels.add_child(_ink)
	_life = FishLife.new()
	_root.add_child(_life)
	_life.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_KEEP_SIZE)
	_life.position.y += 8
	# Les cœurs sont sous les portraits.
	_life._heart.hide()
	_cross = Crosshair.new()
	_root.add_child(_cross)
	_mouse = Vector2(640, 260)
	_deal_cards()
	var how := Ink.label(_root, "", 17)
	Ink.tag(how)
	var pad := fighters.any(func(f): return f.mine and Party.padded(f.body.seat)) or Pad.showing()
	how.text = "%s      %s" % [Ink.key("interact", "Tirer", true) if pad else "[Clic]   Tirer", Ink.key("jump", "Sauter", pad)]
	how.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	how.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	how.offset_right = -34
	how.offset_bottom = -26
	how.offset_top = -64


## Un portrait par lapin, et ses cœurs.
func _deal_cards() -> void:
	for card in _cards:
		card.queue_free()
	_cards.clear()
	for i in fighters.size():
		var f := fighters[i]
		var card := Ink.scrap(_root, 26 + 190 * i, 0, 178, 74)
		card.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		card.offset_top = -100
		card.offset_bottom = -26
		card.offset_left = 26 + 190 * i
		card.offset_right = 26 + 190 * i + 178
		var face := TextureRect.new()
		face.texture = Kin.LIST[f.body.which()].face
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		card.add_child(face)
		Ink.place(face, 6, 6, 62, 62)
		var tag := Ink.label(card, "P%d" % (f.number + 1), 17, Kin.SEATS[f.number])
		Ink.stroke(tag, 6)
		tag.position = Vector2(74, 6)
		tag.visible = fighters.size() > 1
		for k in HEARTS:
			var heart := TextureRect.new()
			heart.name = "Coeur%d" % k
			heart.texture = FishLife.HEART
			heart.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			card.add_child(heart)
			heart.position = Vector2(74 + 33 * k, 34 if fighters.size() > 1 else 21)
		_cards.append(card)


func _refresh() -> void:
	_life.show_state(FishDB.get_fish(FishDB.index_of(Antre.BOSS)).name, hp / full, [Color("e97d45"), Color("d75e40"), Color("a83131")][rage], true)
	_cross.position = _mouse
	_cross.visible = fighters.any(func(f): return f.mine and not f.down and f.body.seat == Party.piloted and not Party.padded(Party.piloted)) and not Pad.showing()
	for i in _cards.size():
		_cards[i].modulate = Color(0.6, 0.55, 0.65) if fighters[i].down else Color.WHITE
		for k in HEARTS:
			(_cards[i].get_node("Coeur%d" % k) as TextureRect).modulate = Color.WHITE if k < fighters[i].hearts else Color(0.25, 0.2, 0.3, 0.55)


## Un mot au-dessus de son lapin.
func _say(f: Dictionary, copy: String, tint: Color) -> void:
	var word := Ink.label(_root, copy, 26, tint, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.stroke(word, 10)
	word.size = Vector2(260, 36)
	word.position = antre.on_screen(lair.to_local(f.body.global_position + Vector3.UP * 2.7)) - Vector2(130, 30)
	Ink.pop(word)
	var fly := word.create_tween()
	fly.tween_property(word, "position:y", word.position.y - 34.0, 0.8).set_ease(Tween.EASE_OUT)
	fly.tween_property(word, "modulate:a", 0.0, 0.2)
	fly.tween_callback(word.queue_free)


func _paint() -> void:
	if _ring_open() and antre.fish.visible:
		var at := antre.on_screen(antre.fish_at)
		var gone: float = _now - (_ring.at - _ring.beat)
		if _ring.feint and gone > BaitHunt.BLUFF:
			BaitHunt.crossed(_ink, at, _radius())
		else:
			BaitHunt.closing(_ink, at, _radius(), (_ring.at - _now) / _ring.beat, absf(_now - _ring.at) <= GOOD[rage])
	# Un ami à terre : l'anneau se remplit tant qu'on reste près de lui.
	for f in fighters:
		if f.down and fighters.size() > 1:
			var at := antre.on_screen(lair.to_local(f.body.global_position + Vector3.UP * 1.5))
			_ink.draw_circle(at, 24.0, Gauge.EDGE)
			_ink.draw_arc(at, 16.0, 0.0, TAU, 24, Color("5b4a63"), 8.0)
			if f.help > 0.0:
				_ink.draw_arc(at, 16.0, -PI / 2.0, -PI / 2.0 + TAU * f.help, 24, Color("7df0dc"), 8.0)


## Rend à chacun ses affaires.
func _exit_tree() -> void:
	for f in fighters:
		if not is_instance_valid(f.body):
			continue
		if not f.mine:
			f.body.down = false
			continue
		var body: CharacterBody3D = f.body
		body.foe = Vector3.INF
		body.model.show()
		body.model.rotation.x = 0.0
		body.set_physics_process(true)
		if is_instance_valid(body._load):
			body._load.show()
		if body._arms:
			body._arms.wanted = 1.0 if is_instance_valid(body._load) else 0.0
		var worn := body.model.find_child("Shotgun", true, false) as Node3D
		if worn:
			worn.visible = not Game.kits[body.seat].weapon.is_empty()
	for one in _falls:
		one.mark.queue_free()
		if one.rock:
			one.rock.queue_free()
	for wave in _waves:
		wave.node.queue_free()
