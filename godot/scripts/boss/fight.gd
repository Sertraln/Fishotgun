class_name MagmaFight
extends Node3D
## Le combat contre le Croque-Magma : tous les lapins sur la même corniche, un seul poisson pour tous. On esquive en
## marchant et en sautant ; on tire quand le cercle se referme, comme à la pêche.
##
## Deux temps. En armure, il se joue comme un poisson Inespéré : les tirs ne font que l'entamer, il faut le toucher trois
## fois dans la gueule quand il vient mordre la corniche. Son armure éclate, et il se joue comme un Impossible : les
## météores et les vagues en même temps.
##
## À plusieurs en ligne, celui qui mène la scène (net.gd) choisit les attaques et compte la vie du poisson. Chacun joue
## chez soi l'attaque annoncée et ne juge que son propre lapin : personne ne perd un cœur à cause du réseau.

signal settled(won: bool)

## Selon le nombre de lapins : trois cœurs seul, deux chacun à deux, un seul chacun au-delà.
const HEARTS := [3, 2, 1, 1]
## Vie du poisson pour un joueur, dans chacun des deux temps, et part de plus pour chaque ami.
const LIFE := 200.0
const MORE := 0.85
## Son rythme dans chaque temps, avec les mêmes mots qu'à la pêche (BaitHunt.RANKS) : inespéré, puis impossible.
const PACE := [{"tell": 0.74, "good": 0.08, "perfect": 0.031, "feint": 0.3, "flip": 0.42}, {"tell": 0.67, "good": 0.075, "perfect": 0.029, "feint": 0.33, "flip": 0.48}]
## Ce qu'ôte un bon tir, puis un tir parfait. Le même pour toutes les armes.
const WORTH := [[4.0, 6.0], [8.0, 12.0]]
## Trois tirs dans la gueule par lapin debout, et la part de sa vie que ça lui coûte.
const MOUTHFULS := 3
const GULP := [0.22, 0.16]
## Ce que vaut un tir pendant son attaque à lui.
const OWN_WORTH := 2.5
## Les attaques de chaque temps : d'abord dans cet ordre, puis mélangées.
const LESSON := [["bond", "morsure", "pluie", "morsure"], ["deluge", "morsure", "vague"]]
const BAG := [["bond", "pluie", "morsure", "morsure"], ["deluge", "vague", "morsure", "bond"]]
## « propre » : l'attaque que lui seul connaît (duel.gd).
const KINDS := ["bond", "pluie", "morsure", "vague", "deluge", "mue", "propre"]
const REST := [0.7, 0.4]
const LONG := 9.0
## Un météore tombe trois secondes après avoir visé, et laisse une flaque de lave.
const ROCKS := 10
const ROCK_TIME := 3.0
const ROCK_REACH := 1.5
const PUDDLE_REACH := 1.05
const PUDDLE_TIME := 1.7
const BITE_REACH := 2.0
## Le rond de la morsure se fige ce temps-là avant le coup de dents.
const FLEE := 0.7
## Les vagues : hauteur, vitesse, et hauteur à laquelle on passe par-dessus.
const WAVES := {"basse": [0.95, 12.5, 0.62], "traitre": [1.05, 12.5, 0.62], "haute": [2.7, 9.5, 2.4]}
const WAVE_FROM := -24.0
const PASSAGE := 1.9
## Son armure éclate à cet instant de la mue.
const BOOM := 3.9
## Après un coup, on est tranquille un moment.
const GRACE := 1.7
## À terre, on revient tout seul si un ami tient encore debout.
const BACK_AFTER := 10.0

var antre: Antre
var lesson := LESSON
var every := BAG
var world: Node3D
var lair: Lair
## 0 : en armure ; 1 : à vif.
var phase := 0
var hp := LIFE
var full := LIFE
## Un par lapin : key (numéro de connexion, ou place), number (P1 à P4), body, mine, hearts, down, back, safe, ring.
var fighters: Array[Dictionary] = []
## Les cœurs de chacun au complet.
var most := 3
var _now := 0.0
var _before := 0.0
var _move := {}
var _next := {}
var _gap := 1.2
var _count := 0
var _lesson := 0
var _bag: Array = []
var _last := ""
## La cible en cours : id, at (l'instant juste), beat, feint, jaws (dans la gueule). Vide : rien à viser.
var _ring := {}
## Ce qui va tomber : at, reach, from, when, mark, kind (« meteore », « crachat » ou « morsure »), et ce qui vole.
var _falls: Array[Dictionary] = []
var _puddles: Array[Dictionary] = []
var _waves: Array[Dictionary] = []
## Tirs reçus dans la gueule pendant cette morsure.
var _bites := 0
var _hurt := 0.0
var _heat := 0.0
var _over := false
## Sa croûte s'efface : on doit voir sa tête (doree.gd).
var bared := false
var _ready_peers := {}
var _told := false
var _root: Control
var _ink: Control
var _pixels: SubViewport
var _life: FishLife
var _cards: Array[Control] = []


func begin(home: Antre) -> void:
	antre = home
	world = home.world
	lair = home.lair
	antre.dress(antre.armor)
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
	most = HEARTS[clampi(fighters.size(), 1, HEARTS.size()) - 1]
	for i in fighters.size():
		var f := fighters[i]
		f.hearts = most
		if not f.mine:
			continue
		var x := (i - (fighters.size() - 1) / 2.0) * 2.6
		f.body.arrive(lair.to_global(Vector3(x, 0.1, 4.6)), lair.to_global(Vector3(x, 0, -10)), true)
		if is_instance_valid(f.body._load):
			f.body._load.hide()
		if f.body._arms:
			f.body._arms.wanted = 1.0
		var worn := f.body.model.find_child("Shotgun", true, false) as MeshInstance3D
		var gun := MeshInstance3D.new()
		add_child(gun)
		Weapons.dress(gun, f.weapon, Weapons.skin(f.weapon, f.level))
		CatGun.attach(gun, Game.cat_gun)
		Weapons.play(gun, "bande")
		if f.hot:
			Weapons.ignite(gun)
		f.gun = gun
		f.gun_size = worn.global_basis.get_scale().x if worn else 1.0
		f.body.in_hand = true
		if worn:
			worn.hide()


func _enlist(key: int, number: int, body: Node3D, mine: bool) -> void:
	var kit: Game.Kit = Game.kits[body.seat if mine else 0]
	# En ligne, l'arme d'un ami est celle qu'il porte dans le village, au dernier niveau s'il en a la peau.
	var load: Dictionary = {} if mine else Net.loads.get(key, {})
	var weapon: String = kit.weapon if mine else load.get("gun", "")
	if weapon.is_empty():
		weapon = "lance"
	var level := maxi(1, Weapons.level(weapon)) if mine else Weapons.MAX_LEVEL if load.get("skin", 0) == Weapons.LIST[weapon].skin else 1
	fighters.append({"key": key, "number": number, "body": body, "mine": mine, "aim": Vector2(640, 260), "hearts": most, "down": false, "back": 0.0, "safe": 0.0,
		"weapon": weapon, "level": level, "arm": Weapons.stats(weapon, level), "ring": -1, "streak": 0, "gun": null, "shot": -9.0,
		# L'arme trempée par Scarabraise frappe plus fort, ici aussi ; et la plume de phénix relève une fois.
		"hot": mine and kit.flame > 0, "plume": mine and Game.brood == 2})


func _standing() -> Array[Dictionary]:
	return fighters.filter(func(f): return not f.down)


# --- Déroulé -------------------------------------------------------------------

func _process(delta: float) -> void:
	if _over or not antre:
		return
	_prune()
	_before = _now
	_now += delta
	_hurt = move_toward(_hurt, 0.0, delta * 3.0)
	if not _move.is_empty():
		match _move.kind:
			"morsure": _do_bite(_now - _move.t0)
			"mue": _do_shed(_now - _move.t0)
			"propre": _do_own(_now - _move.t0)
			_: _do_dance(_now - _move.t0)
		if _now - _move.t0 >= _move.time:
			_finish_move()
	elif not _next.is_empty():
		_open(_next)
		_next = {}
	elif Net.leading() and _all_ready():
		_gap -= delta
		if _gap <= 0.0:
			_announce(_choose())
	_tumble()
	_roll_waves()
	for f in fighters:
		if f.mine:
			_steer(f, delta)
			_tend(f)
	antre.paint.set_shader_parameter("heat", maxf(_heat, 0.75 * _hurt + (0.06 + 0.05 * sin(_now * 6.0)) * phase))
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
			if f.has("cross"):
				f.cross.queue_free()
			fighters.erase(f)
			_deal_cards()


func _announce(made: Dictionary) -> void:
	if Net.on():
		Net.fight.rpc("geste", [made.n, made.kind, made.dice, made.who, made.need])
	_open(made)


func _choose(kind := "") -> Dictionary:
	_count += 1
	if not kind:
		if _lesson < lesson[phase].size():
			kind = lesson[phase][_lesson]
			_lesson += 1
		else:
			if _bag.is_empty():
				_bag = every[phase].duplicate()
				_bag.shuffle()
				if _bag[0] == _last:
					_bag.push_back(_bag.pop_front())
			kind = _bag.pop_front()
		_last = kind
	var up := _standing()
	return {"n": _count, "kind": kind, "dice": randi() % 100000, "who": up.pick_random().key if up else 0, "need": MOUTHFULS * maxi(1, up.size())}


static func _on_ledge(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, -Lair.WIDE + 0.4, Lair.WIDE - 0.4), 0.0, clampf(p.z, Lair.FRONT + 0.4, Lair.BACK - 0.3))


## Prépare tout ce que l'attaque a de hasardeux : les mêmes dés chez tout le monde.
func _open(made: Dictionary) -> void:
	_move = made
	_move.t0 = _now
	_count = maxi(_count, made.n)
	_ring = {}
	_bites = 0
	var dice := RandomNumberGenerator.new()
	dice.seed = made.dice
	_move.merge({"intro": "", "hops": [], "rocks": [], "waves": [], "time": 0.0})
	var many := ROCKS + 3 * (fighters.size() - 1)
	match made.kind:
		"bond":
			if phase:
				_plan_rocks(dice, 4, 1.0, 1.6)
			_plan_hops(dice, 0.0, 4 + phase)
		"pluie":
			_move.intro = "crache"
			_plan_rocks(dice, many, 1.0, 0.34)
			_plan_hops(dice, 1.9, 3 + fighters.size() / 2)
		"vague":
			_move.intro = "plat"
			var kinds := ["basse", "traitre", "double", "haute"]
			for i in 4:
				kinds.push_back(kinds.pop_at(dice.randi() % (4 - i)))
			_plan_waves(dice, kinds + ["haute"], 4.0, 1.75)
			_plan_hops(dice, 1.3, 5)
		"deluge":
			_move.intro = "crache"
			_plan_rocks(dice, many, 1.0, 0.36)
			_plan_waves(dice, [["basse", "traitre"][dice.randi() % 2], "basse", "traitre"], 5.0, 2.1)
			# La plus haute vient quand les pierres sont tombées : on peut toujours courir au passage.
			_plan_waves(dice, ["haute"], maxf(1.0 + 0.36 * many + ROCK_TIME, 9.4) + 1.6, 0.0)
			_plan_hops(dice, 1.9, 5)
		"morsure":
			_plan_bites(dice)
		"propre":
			_plan_own(dice)
		"mue":
			_sweep()
			_move.time = BOOM + 2.7
			_move.from = antre.fish_at if antre.fish.visible else Vector3(0, -8, -12)
			antre.shade_near = 0.0


## L'attaque propre à chaque boss : ce qu'elle a de hasardeux, puis chaque image.
func _plan_own(_dice: RandomNumberGenerator) -> void:
	pass


func _do_own(_t: float) -> void:
	pass


## Ce que celui qui mène en dit aux autres.
func _own_news(_what: int) -> void:
	pass


## De quoi est fait ce qu'il crache.
func _boulder(parent: Node3D, at: Vector3, big: float) -> Node3D:
	var rock := lair._rock(parent, randi() % 7, at, Vector3.ONE * big, Color("4d2b32"))
	var glow := Props.part(rock, "ball", Vector3.ZERO, Vector3.ONE * 0.95, Color.WHITE, true)
	glow.material_override = Surge.drop_paint()
	return rock


func _finish_move() -> void:
	_move = {}
	_ring = {}
	_heat = 0.0
	antre.fish.hide()
	antre.shade_near = 0.0
	_gap = REST[phase]


## Vrai l'image où l'attaque passe cet instant.
func _at(when: float) -> bool:
	return _before - _move.t0 < when and _now - _move.t0 >= when


func _show_fish(at: Vector3, way: Vector2, twist := 0.0) -> void:
	antre.fish.show()
	antre.fish_at = at
	antre.fish_way = way
	antre.fish_long = LONG * (1.0 + 0.06 * _hurt)
	antre.fish_twist = twist + 0.25 * _hurt * sin(_hurt * 18.0)


func _aim_at(id: int, when: float, beat: float, feint := false, jaws := false) -> void:
	_ring = {"id": _move.n * 100 + id, "at": _move.t0 + when, "beat": beat, "feint": feint, "jaws": jaws}


# --- Ce qu'il prépare ------------------------------------------------------------

## N'importe où dans le bassin, pourvu qu'on le voie.
static func _pool(dice: RandomNumberGenerator, far_from := Vector3.INF) -> Vector3:
	var spot := Vector3.ZERO
	for i in 12:
		var z := dice.randf_range(-22.0, -6.5)
		var wide := 12.0 - z * 0.25
		spot = Vector3(dice.randf_range(-wide, wide), Lair.LAVA, z)
		if not far_from.is_finite() or absf(spot.x - far_from.x) > 8.0:
			break
	return spot


## Des bonds d'un bout à l'autre du bassin : des ricochets, des demi-tours en l'air, des cercles à laisser passer, et des
## gerbes de lave là où il n'est pas.
func _plan_hops(dice: RandomNumberGenerator, start: float, count: int) -> void:
	var rank: Dictionary = PACE[phase]
	var here := Vector3(dice.randf_range(-10, 10), Lair.LAVA, -20)
	for i in count:
		var skip := i > 0 and dice.randf() < 0.35
		var from := here if skip else _pool(dice)
		var to := _pool(dice, from)
		var turn: bool = dice.randf() < rank.flip
		var hop := {"start": start, "dive": 0.12 if skip else dice.randf_range(0.55, 0.9), "was": here, "from": from, "to": to, "turn": turn, "high": dice.randf_range(4.8, 7.4),
			# Un premier bond n'est jamais une feinte.
			"feint": i > 0 and dice.randf() < rank.feint, "decoy": _pool(dice, from) if not skip and dice.randf() < 0.5 else Vector3.INF}
		_move.hops.append(hop)
		start += hop.dive + 2.0 * rank.tell
		here = from if turn else to
	_move.time = maxf(_move.time, start + 0.15)


func _plan_rocks(dice: RandomNumberGenerator, count: int, start: float, every: float) -> void:
	for i in count:
		# Un sur trois devance celui qui court ; à vif, un sur quatre tombe au hasard.
		var loose: bool = phase > 0 and i % 4 == 3
		_move.rocks.append({"at": start + every * i, "lead": i % 3 == 2, "spot": Vector3(dice.randf_range(-8, 8), 0, dice.randf_range(0.8, 6.3)) if loose else Vector3.INF})
	_move.time = maxf(_move.time, start + every * count)


## « first » : quand la première touche les lapins. Une double, c'est deux vagues basses de suite.
func _plan_waves(dice: RandomNumberGenerator, kinds: Array, first: float, every: float) -> void:
	for kind: String in kinds:
		for k in 2 if kind == "double" else 1:
			var made := "basse" if kind == "double" else kind
			var travel: float = (3.5 - WAVE_FROM) / WAVES[made][1] + (0.35 if made == "traitre" else 0.0)
			_move.waves.append({"at": maxf(0.6, first + 0.85 * k - travel), "kind": made, "hole": dice.randf_range(-5.5, 5.5)})
			_move.time = maxf(_move.time, first + 0.85 * k)
		first += every + (0.7 if kind == "double" else 0.0) + (0.5 if kind == "haute" else 0.0)


## Il fonce sur l'un, parfois pour de faux, puis mord la terre pour de bon.
func _plan_bites(dice: RandomNumberGenerator) -> void:
	var shams := int(_told and dice.randf() < 0.5) if phase == 0 else 1 + int(dice.randf() < 0.4)
	var rank: Dictionary = PACE[phase]
	_move.lunges = []
	var start := 0.0
	for i in shams + 1:
		var wait := (1.75 if i == 0 else 1.35) - 0.15 * phase
		_move.lunges.append({"start": start, "hit": start + wait, "real": i == shams, "side": dice.randi() % 2 * 2 - 1, "mark": null})
		start += wait - 0.15
	_move.hit = _move.lunges[-1].hit
	_move.step = rank.tell * 0.92
	_move.sham_ring = 1 + dice.randi() % 3 if phase else -1
	_move.leave = _move.hit + 0.3 + _move.step * (5 + phase) + 0.25
	_move.time = _move.leave + 0.95


# --- Ses attaques --------------------------------------------------------------

## Bonds, météores et vagues : tout ce qui se joue pendant qu'il court le bassin.
func _do_dance(t: float) -> void:
	for i in _move.rocks.size():
		if _at(_move.rocks[i].at):
			_aim_rock(i)
	for wave: Dictionary in _move.waves:
		if _at(wave.at):
			_send_wave(wave)
	var lead := 1.9 if _move.intro == "crache" else 1.3 if _move.intro == "plat" else 0.0
	if t < lead:
		call("_intro_" + _move.intro, t)
		return
	var beat: float = PACE[phase].tell
	var busy := false
	for i in _move.hops.size():
		var hop: Dictionary = _move.hops[i]
		var u: float = t - hop.start
		if u < 0.0 or u > hop.dive + 2.0 * beat:
			continue
		busy = true
		if u < hop.dive:
			antre.fish.hide()
			_sneak(hop, u / hop.dive)
			break
		if _at(hop.start + hop.dive):
			lair.splash(hop.from, 1.2)
			_aim_at(i, hop.start + hop.dive + beat, beat, hop.feint)
		antre.shade_near = 0.0
		var p: float = (u - hop.dive) / (2.0 * beat)
		var where := func(k: float) -> Vector3:
			var s := k * 2.0 - 1.0
			# Un demi-tour : il repart d'où il vient, juste à l'instant de tirer.
			var far := sin(k * PI) * 0.6 if hop.turn else k
			return hop.from.lerp(hop.to, far) + Vector3.UP * ((1.0 - pow(absf(s), 2.4)) * float(hop.high) - 1.5)
		var here: Vector3 = where.call(p)
		_show_fish(here, antre.on_screen(where.call(p + 0.03)) - antre.on_screen(where.call(p - 0.03)))
		if _at(hop.start + hop.dive + 2.0 * beat - 0.05):
			lair.splash(hop.from if hop.turn else hop.to, 0.9)
		break
	if not busy:
		antre.fish.hide()
		antre.shade_near = move_toward(antre.shade_near, 0.0, 0.05)


## Son ombre zigzague vers l'endroit d'où il va jaillir, ou fait semblant d'aller ailleurs.
func _sneak(hop: Dictionary, k: float) -> void:
	if hop.dive < 0.2:
		return
	var goal: Vector3 = hop.from
	var from: Vector3 = hop.was
	if hop.decoy.is_finite():
		if k < 0.5:
			goal = hop.decoy
			k *= 2.0
		else:
			if _at(hop.start + hop.dive * 0.5):
				lair.splash(hop.decoy, 0.8)
			from = hop.decoy
			k = k * 2.0 - 1.0
	var way := goal - from
	var bend := way.cross(Vector3.UP).normalized() * sin(k * TAU) * 1.8
	antre.swim(from.lerp(goal, smoothstep(0.0, 1.0, k)) + bend, way, 1.0)


## La gueule au ciel, il crache ses pierres jusqu'à la voûte.
func _intro_crache(t: float) -> void:
	var spot := Vector3(_move.hops[0].was.x * 0.6, 0, -10.0)
	if t < 0.4:
		antre.swim(spot, Vector3(1, 0, 0), t / 0.3)
		return
	if _at(0.4):
		lair.splash(spot, 1.0)
		antre.shade_near = 0.0
	var kick := 0.0
	for i in 5:
		var when := 0.8 + 0.18 * i
		if _at(when):
			Music.play_file(Antre.SFX + "crache.ogg", -4.0, 0.85 + 0.08 * i)
			_lob(spot + Vector3(0.6, 5.2, 0.3))
			antre.shake = maxf(antre.shake, 0.08)
		if t > when:
			kick = maxf(kick, 1.0 - (t - when) / 0.16)
	var up := smoothstep(0.4, 0.75, t) - smoothstep(1.6, 1.88, t)
	_show_fish(spot + Vector3(0, lerpf(-7.0, 1.6, up) - 0.7 * kick, 0), Vector2(0.35, -1.0), 0.05 * kick)


## Une pierre rouge file vers la voûte et disparaît.
func _lob(from: Vector3) -> void:
	var lump := _boulder(lair, from, 0.9)
	Torch.burst(lair, from, 16, 6.0, 0.22)
	var fly := lump.create_tween().set_parallel()
	fly.tween_property(lump, "position", from + Vector3(randf_range(-7, 7), 22, randf_range(-2, 8)), 0.7).set_ease(Tween.EASE_OUT)
	fly.tween_property(lump, "rotation", Vector3(6, 4, 5), 0.7)
	fly.chain().tween_callback(lump.queue_free)


## Un plat de tout son long : la lave se soulève.
func _intro_plat(t: float) -> void:
	var side := 1.0 if int(_move.dice) % 2 else -1.0
	var from := Vector3(-side * 6.0, Lair.LAVA, -18.0)
	if t < 0.35:
		antre.swim(from, Vector3(side, 0, 0), t / 0.3)
		return
	if _at(0.35):
		lair.splash(from, 0.8)
	antre.shade_near = 0.0
	var p := clampf((t - 0.35) / 0.8, 0.0, 1.0)
	_show_fish(from.lerp(Vector3(side * 3.0, Lair.LAVA, -16.0), p) + Vector3.UP * (sin(p * PI) * 8.0 - 0.5), Vector2(side, -0.7 + 0.8 * p))
	if _at(1.12):
		lair.splash(Vector3(side * 3.0, 0, -15.0), 2.4)
		antre.shake = 0.3
	if p >= 1.0:
		antre.fish.hide()


## Il s'abat sur un lapin et mordille la terre là où il était : gueule grande ouverte, c'est là qu'on tire.
func _do_bite(t: float) -> void:
	for i in _move.lunges.size():
		var one: Dictionary = _move.lunges[i]
		var lock: float = one.hit - FLEE
		if t < one.start or t > (one.hit if one.real else lock + 0.3):
			continue
		var prey := _prey(i)
		if not one.mark:
			one.mark = _mark(_on_ledge(prey), BITE_REACH, _move.t0 + one.hit, "morsure")
			one.lane = _shade_from(prey, one.side)
		# Le rond suit sa proie, puis se fige : c'est le moment de filer.
		if t < lock:
			one.mark.at = one.mark.at.lerp(_on_ledge(prey), 1.0 - exp(-10.0 * (_now - _before)))
			one.mark.mark.position = one.mark.at + Vector3.UP * 0.05
			var k := smoothstep(one.start, lock, t)
			antre.fish.hide()
			antre.swim(one.lane.lerp(Vector3(one.mark.at.x, 0, -3.6), k) + Vector3(sin(k * TAU) * 2.0, 0, 0), Vector3(one.mark.at.x - one.lane.x, 0, 4.0), minf(1.0, (t - one.start) / 0.3))
		elif not one.real:
			if _at(lock):
				# Pour de faux : il replonge, le rond s'éteint.
				lair.splash(Vector3(one.mark.at.x, 0, -3.6), 0.8)
				_falls.erase(one.mark)
				one.mark.mark.queue_free()
			antre.swim(Vector3(one.mark.at.x, 0, -3.6 - 14.0 * (t - lock)), Vector3(one.side, 0, -3.0), 1.0 - (t - lock) / 0.3)
		else:
			if _at(lock):
				lair.splash(Vector3(one.mark.at.x, 0, -3.6), 1.4)
				Music.play_file(Antre.SFX + "boss_cri.ogg", -9.0, 1.35)
			antre.shade_near = 0.0
			var side := _bite_side()
			var p := clampf((t - lock) / FLEE, 0.0, 1.0)
			var from := Vector3(one.mark.at.x - side * 7.0, Lair.LAVA - 2.0, -5.0)
			_place_jaws(from.lerp(_bite_spot(), p) + Vector3.UP * sin(p * PI) * 6.5, Vector2(side, lerpf(-0.9, 0.62, p)))
		return
	if t >= _move.hit:
		_chew(t - _move.hit)


## Où est celui qu'il vise. Une feinte en vise un autre.
func _prey(i: int) -> Vector3:
	var up := _standing()
	if up.is_empty():
		return Vector3(0, 0, 4)
	var first := maxi(0, up.find_custom(func(f): return f.key == _move.who))
	return lair.to_local(up[(first + _move.lunges.size() - 1 - i) % up.size()].body.global_position)


func _shade_from(prey: Vector3, side: int) -> Vector3:
	return Vector3(clampf(prey.x + side * 11.0, -15.0, 15.0), 0, -14.0)


func _bite_side() -> float:
	return 1.0 if _move.lunges[-1].mark.at.x < 0.0 else -1.0


func _bite_spot() -> Vector3:
	return _move.lunges[-1].mark.at + Vector3(0, 1.0, -0.7)


## Pose le poisson pour que sa gueule soit là.
func _place_jaws(at: Vector3, way: Vector2, twist := 0.0) -> void:
	_show_fish(at, way, twist)
	BaitHunt.face(antre.cam, antre.fish, lair.to_global(at), antre.fish_way, antre.fish_long, antre.fish_twist)
	antre.fish_at = at * 2.0 - lair.to_local(antre.fish.to_global(antre.jaws))


func _chew(u: float) -> void:
	if not _move.lunges[-1].mark:
		_move.lunges[-1].mark = {"at": _on_ledge(_prey(_move.lunges.size() - 1))}
	var side := _bite_side()
	var spot := _bite_spot()
	if _at(_move.hit):
		_told = true
		antre.shake = 0.4
		Music.play_file(Antre.SFX + "morsure.ogg", 0.0)
		Music.sfx("crash")
		antre.dust = Color(0.55, 0.45, 0.42, 0.85)
		antre._dust(lair, spot + Vector3(0, -0.8, 0.9), 12, 1.5, 1.2)
		_shout(antre.on_screen(spot + Vector3.UP * 3.4), "Dans la gueule !", Ink.GOLD)
	var stay: float = _move.leave - _move.hit
	for i in 5 + phase:
		var when: float = _move.hit + 0.3 + _move.step * i
		if when + _move.step < _move.leave and _at(when) and _bites < _move.need:
			_aim_at(i, when + _move.step * 0.8, _move.step * 0.8, i == _move.sham_ring, true)
	if u < stay:
		# Il mâche : deux coups de dents par seconde, la terre vole.
		var chomp := absf(sin(u * 7.0))
		if int(u * 7.0 / PI) != int((u - (_now - _before)) * 7.0 / PI):
			Music.play_file(Antre.SFX + "morsure.ogg", -9.0, randf_range(1.05, 1.25))
			Torch.burst(lair, spot + Vector3(0, -0.7, 0.8), 10, 4.0, 0.13, -9.0)
			antre.shake = maxf(antre.shake, 0.06)
		_place_jaws(spot + Vector3(side * 0.15 * chomp, 0.45 * chomp, 0), Vector2(side, 0.62 - 0.22 * chomp), 0.05 * sin(u * 23.0))
		return
	# Repu ou blessé, il retourne à la lave.
	var p := clampf((u - stay) / 0.8, 0.0, 1.0)
	var back := Vector3(spot.x - side * 9.0, Lair.LAVA - 4.0, -9.0)
	if _at(_move.leave + 0.7):
		lair.splash(back, 1.1)
	_show_fish(antre.fish_at if p <= 0.0 else _move.get_or_add("last", antre.fish_at).lerp(back, p) + Vector3.UP * sin(p * PI) * 4.5, Vector2(-side, lerpf(-0.8, 1.2, p)), 0.0 if _bites < _move.need else p * TAU)
	if p >= 1.0:
		antre.fish.hide()


## Trois fois dans la gueule : il lâche prise en hurlant.
func _gag() -> void:
	_ring = {}
	_move.leave = _now - _move.t0 + 0.3
	_move.time = _move.leave + 0.95
	_hurt = 1.0
	antre.shake = 0.45
	antre.lines(0.7, true, 0.7)
	antre.flash(0.35, 0.3)
	Music.play_file(Antre.SFX + "boss_cri.ogg", -3.0, 1.5)
	Torch.burst(lair, _jaws(), 60, 11.0, 0.3, -9.0)


func _jaws() -> Vector3:
	return lair.to_local(antre.fish.to_global(antre.jaws))


## Plus de vie : il monte, il s'illumine, tout tremble, et son armure éclate.
func _do_shed(t: float) -> void:
	if _at(0.0) or _before <= _move.t0:
		Music.cut()
		Music.play_file(Antre.SFX + "boss_charge.ogg", -2.0, 3.4 / BOOM)
		antre._glide(antre._shot(lair, Vector3(0, 6.2, 11.0), Vector3(0, 4.6, -11)), BOOM - 0.4)
		antre.rubble = 0.4
	if t < BOOM:
		var k := t / BOOM
		_heat = smoothstep(0.1, 1.0, k)
		antre.halo_power = 1.2 * smoothstep(0.2, 0.9, k)
		antre.tremor = 0.02 + 0.15 * k * k
		var up := smoothstep(0.0, 0.45, k)
		_show_fish(_move.from.lerp(Vector3(0, 5.6, -11), up) + Vector3.UP * 0.2 * sin(t * 2.0), Vector2(1, -0.2), 0.10 * k * sin(t * 47.0))
		antre.fish_long = LONG * (1.0 + 0.16 * k * k)
		return
	if _at(BOOM):
		phase = 1
		hp = full
		_lesson = 0
		_bag.clear()
		antre.halo_power = 0.0
		antre.tremor = 0.0
		antre.rubble = 0.0
		antre.dress(antre.boss)
		antre.shake = 0.7
		antre.flash(1.0, 0.6)
		antre.lines(1.0, true, 1.6)
		Music.play_file(Antre.SFX + "armure_eclate.ogg", 3.0)
		Music.play_file(Antre.SFX + "boss_cri.ogg", 0.0, 1.05)
		Music.play_cutscene(antre.theme, true)
		_shards()
		antre._glide(antre._shot(lair, Antre.EYE, Antre.EYE_ON), 1.6)
		for f in fighters:
			if f.mine:
				if f.down:
					_rise(f)
				f.hearts = most
				_tell(f)
	var u := t - BOOM
	_heat = 1.0 - smoothstep(0.0, 1.4, u)
	var down := pow(clampf((u - 1.7) / 0.75, 0.0, 1.0), 2.0)
	_show_fish(Vector3(0, 5.6 - 13.0 * down, -11), Vector2(1.0, -0.4 + 2.0 * down), 0.06 * sin(u * 44.0) * (1.0 - smoothstep(1.0, 1.5, u)))
	if _at(BOOM + 2.2):
		lair.splash(Vector3(0, 0, -11), 2.2)


## Les plaques volent dans toute la salle.
func _shards() -> void:
	var from: Vector3 = antre.fish_at
	Torch.burst(lair, from, 90, 17.0, 0.34, -9.0, 1.4)
	lair.splash(Vector3(from.x, 0, from.z), 1.8, true)
	for i in 18:
		var a := TAU * i / 18.0
		var plate := lair._rock(lair, i, from + Vector3(cos(a) * 2.6, sin(a) * 1.8, 0.4), Vector3(1.3, 0.35, 1.0) * randf_range(0.7, 1.5), (Surge.tones if Surge.tones else [Color("56706f"), Color("84998f"), Color("3a4a50")])[i % 3])
		var to := plate.position + Vector3(cos(a) * randf_range(8, 17), 0, randf_range(-5, 11))
		to.y = -4.0
		var fly := plate.create_tween().set_parallel()
		var time := randf_range(0.9, 1.5)
		fly.tween_property(plate, "position:x", to.x, time)
		fly.tween_property(plate, "position:z", to.z, time)
		fly.tween_method(func(k: float): plate.position.y = lerpf(from.y, to.y, k * k) + sin(k * PI) * (4.0 + 3.0 * sin(a)), 0.0, 1.0, time)
		fly.tween_property(plate, "rotation", Vector3(randf(), randf(), randf()) * 16.0, time)
		fly.chain().tween_callback(plate.queue_free)


# --- Ce qui fait mal -------------------------------------------------------------

func _mark(at: Vector3, reach: float, when: float, kind: String) -> Dictionary:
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
	var made := {"at": at, "reach": reach, "from": _now, "when": when, "mark": ring, "kind": kind, "rock": null}
	_falls.append(made)
	return made


## Un météore choisit un lapin, là où il est à cet instant ; chacun son tour.
## Un rectangle qui clignote : là, ça va faire mal.
func _red(at: Vector3, size: Vector2, blinks: int) -> MeshInstance3D:
	var zone := MeshInstance3D.new()
	var flat := PlaneMesh.new()
	flat.size = size
	zone.mesh = flat
	var red := StandardMaterial3D.new()
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	red.albedo_color = Color(1.0, 0.22, 0.12, 0.5)
	zone.material_override = red
	zone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lair.add_child(zone)
	zone.position = at
	var blink := zone.create_tween().set_loops(blinks)
	blink.tween_property(red, "albedo_color:a", 0.18, 0.15)
	blink.tween_property(red, "albedo_color:a", 0.5, 0.15)
	blink.finished.connect(zone.queue_free)
	return zone


func _aim_rock(i: int) -> void:
	var rock: Dictionary = _move.rocks[i]
	var up := _standing()
	if up.is_empty():
		return
	var spot: Vector3 = rock.spot
	if not spot.is_finite():
		var f: Dictionary = up[(i + int(_move.dice)) % up.size()]
		spot = lair.to_local(f.body.global_position)
		if rock.lead and f.mine:
			spot += f.body.velocity * Vector3(0.9, 0, 0.9)
	_mark(_on_ledge(spot), ROCK_REACH, _now + ROCK_TIME, "meteore")


## Un caillou en fusion quitte sa gueule, en cloche.
func _spit(from: Vector3, to: Vector3, time: float) -> void:
	var made := _mark(to, 1.15, _now + time, "crachat")
	made.rock = _boulder(lair, from, 0.95)
	made.start = from
	Torch.burst(lair, from, 14, 4.0, 0.2)


## Une boule de roche en feu, et sa traîne.
func _comet() -> Node3D:
	var rock := Node3D.new()
	lair.add_child(rock)
	_boulder(rock, Vector3.ZERO, 1.35)
	Don.puffs(rock, 12, Color("ff9a3c"), {"period": 0.42, "rise": 6.0, "drift": 0.25, "sizes": Vector2(1.7, 0.4), "ember": 1.0})
	Music.play_file(Antre.SFX + "meteore.ogg", -13.0, randf_range(0.9, 1.15))
	return rock


func _tumble() -> void:
	for one in _falls.duplicate():
		var left: float = one.when - _now
		var p := clampf(1.0 - left / (one.when - one.from), 0.0, 1.0)
		one.mark.material_override.set_shader_parameter("fill", p)
		match one.kind:
			"crachat":
				one.rock.position = one.start.lerp(one.at + Vector3.UP * 0.3, p) + Vector3.UP * sin(p * PI) * 5.0
				one.rock.rotation += Vector3(0.13, 0.09, 0.11)
			"meteore":
				if left < 1.1:
					if not one.rock:
						one.rock = _comet()
					one.rock.position = one.at + Vector3(0.22, 1.0, -0.30) * maxf(left, 0.0) * 20.0 + Vector3.UP * 0.4
					one.rock.get_child(0).rotation += Vector3(0.13, 0.09, 0.11)
		if p < 1.0:
			continue
		_falls.erase(one)
		one.mark.queue_free()
		if one.rock:
			one.rock.queue_free()
			var big: bool = one.kind == "meteore"
			Music.play_file(Antre.SFX + "impact.ogg", -8.0 if big else -13.0, randf_range(0.9, 1.15) * (1.0 if big else 1.4))
			Torch.burst(lair, one.at + Vector3.UP * 0.2, 30 if big else 18, 7.0 if big else 5.0, 0.2, -11.0)
			antre.dust = Color(0.5, 0.38, 0.36, 0.8)
			antre._dust(lair, one.at, 5, 1.0, 0.8)
			antre.shake = maxf(antre.shake, 0.13 if big else 0.07)
			if big:
				_landed(one.at)
		for f in fighters:
			_scald(f, one.at, one.reach, 1.3)
	for one in _puddles.duplicate():
		var left: float = one.until - _now
		one.view.scale = Vector3.ONE * minf(1.0, left / 0.5) * minf(1.0, (PUDDLE_TIME - left) / 0.12 + 0.3)
		for f in fighters:
			_scald(f, one.at, PUDDLE_REACH * minf(1.0, left / 0.5) - 0.1, 0.35)
		if left <= 0.0:
			_puddles.erase(one)
			one.view.queue_free()


## Ce qu'une pierre laisse en tombant.
func _landed(at: Vector3) -> void:
	_puddle(at)


## Blesse ce lapin s'il est là.
func _scald(f: Dictionary, at: Vector3, reach: float, high: float) -> void:
	var off: Vector3 = lair.to_local(f.body.global_position) - at
	if Vector2(off.x, off.z).length() < reach and off.y < high:
		_wound(f)


func _puddle(at: Vector3) -> void:
	var view := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = PUDDLE_REACH
	disc.bottom_radius = PUDDLE_REACH * 1.12
	disc.height = 0.08
	disc.radial_segments = 11
	view.mesh = disc
	view.material_override = Surge.dye(Cavern.liquid({"molten": true}, Vector2.ONE * PUDDLE_REACH * 1.6))
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lair.add_child(view)
	view.position = at + Vector3.UP * 0.05
	view.rotation.y = randf() * TAU
	_puddles.append({"at": at, "until": _now + PUDDLE_TIME, "view": view})


func _send_wave(wave: Dictionary) -> void:
	var look: Array = WAVES[wave.kind]
	var hole := Vector2(wave.hole, PASSAGE) if wave.kind == "haute" else Vector2.ZERO
	var node := Surge.make(lair, 25.0, look[0], hole)
	node.scale.y = 0.02
	_waves.append({"z": WAVE_FROM, "kind": wave.kind, "node": node, "speed": look[1], "top": look[2]})


func _roll_waves() -> void:
	for wave in _waves.duplicate():
		var was: float = wave.z
		var speed: float = wave.speed
		if wave.kind == "traitre":
			# Elle hésite devant la corniche, puis se jette dessus.
			speed = 2.7 if wave.z > -5.0 and wave.z < -3.4 else 17.0 if wave.z >= -3.4 else speed
		wave.z += speed * (_now - _before)
		# Elle grossit dans le lac, monte sur la corniche, et s'étale au bout.
		var climb := smoothstep(-3.0, 0.0, wave.z)
		var size := smoothstep(WAVE_FROM, -11.0, wave.z) * (1.0 - smoothstep(Lair.BACK - 0.6, Lair.BACK + 1.4, wave.z))
		if wave.kind == "traitre" and wave.z < -3.4:
			size *= 1.0 + 0.5 * smoothstep(-5.0, -3.4, wave.z)
		wave.node.position = Vector3(0, lerpf(Lair.LAVA, 0.0, climb), wave.z)
		wave.node.scale.y = maxf(size, 0.02)
		if was < -0.8 and wave.z >= -0.8:
			Music.play_file(Antre.SFX + "gerbe_lave.ogg", -5.0, 0.8 if wave.kind != "haute" else 0.6)
			antre.shake = maxf(antre.shake, 0.12 if wave.kind != "haute" else 0.25)
			for i in 7:
				var x := -9.0 + 3.0 * i
				if wave.node.at(x) > 0.5:
					Torch.burst(lair, Vector3(x, 0.4, -0.4), 9, 6.0, 0.2, -13.0)
		for f in fighters:
			var at := lair.to_local(f.body.global_position)
			if at.z > was - 0.5 and at.z < wave.z + 0.55 and at.y < wave.top and wave.node.at(at.x) > 0.6:
				_wound(f)
		if wave.z > Lair.BACK + 1.4:
			_waves.erase(wave)
			wave.node.queue_free()


## Plus rien ne tombe, plus rien ne brûle.
func _sweep() -> void:
	for one in _falls:
		one.mark.queue_free()
		if one.rock:
			one.rock.queue_free()
	for one in _puddles:
		one.view.queue_free()
	for wave in _waves:
		wave.node.queue_free()
	_falls.clear()
	_puddles.clear()
	_waves.clear()


# --- Les lapins --------------------------------------------------------------------

func _wound(f: Dictionary) -> void:
	if not f.mine or f.down or _now < f.safe or _move.get("kind") == "mue":
		return
	f.hearts -= 1
	f.safe = _now + GRACE
	Music.sfx("ko")
	antre.shake = maxf(antre.shake, 0.18)
	if f.hearts > 0:
		f.body.velocity.y = 5.0
		_say(f, "Aïe !", Ink.RED)
	elif f.plume:
		_rekindle(f)
	else:
		_fall_down(f)
	_tell(f)


## La plume de phénix se consume à sa place : un cœur, et un instant de répit.
func _rekindle(f: Dictionary) -> void:
	f.plume = false
	f.hearts = 1
	f.safe = _now + GRACE * 1.6
	f.body.velocity.y = 7.0
	Music.sfx("catch")
	Torch.burst(lair, lair.to_local(f.body.global_position) + Vector3.UP * 0.8, 40, 6.0, 0.16)
	_say(f, "La plume !", Ink.GOLD)


func _fall_down(f: Dictionary) -> void:
	f.down = true
	f.back = _now + BACK_AFTER
	f.body.foe = Vector3.INF
	f.body.set_controls_enabled(false, true)
	f.body.set_physics_process(false)
	f.gun.hide()
	_say(f, "P%d à terre !" % (f.number + 1) if fighters.size() > 1 else "Aïe !", Ink.RED)
	var drop: Tween = f.body.create_tween().set_parallel()
	drop.tween_property(f.body, "global_position:y", lair.global_position.y + 0.02, 0.25).set_ease(Tween.EASE_IN)
	drop.tween_property(f.body.model, "rotation:x", -PI / 2.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Il revient, avec tous ses cœurs.
func _rise(f: Dictionary) -> void:
	f.down = false
	f.hearts = most
	f.safe = _now + GRACE
	f.body.set_physics_process(true)
	f.body.set_controls_enabled(true, true)
	f.gun.show()
	Music.cue(660, 1.6)
	Torch.burst(lair, lair.to_local(f.body.global_position) + Vector3.UP * 0.3, 24, 5.0, 0.12)
	_say(f, "De retour !", Color("7df0dc"))
	_tell(f)


## Chaque image, pour un lapin joué ici : il se tourne vers son viseur, et son arme avec lui.
func _tend(f: Dictionary) -> void:
	var body: CharacterBody3D = f.body
	body.model.visible = f.down or _now >= f.safe or int(_now * 12.0) % 2 == 0
	if f.down:
		if _now >= f.back:
			_rise(f)
		return
	var aim := _under(f.aim)
	body.foe = Vector3(aim.x, body.global_position.y, aim.z)
	var front: Vector3 = -body.model.global_basis.z.normalized() * Vector3(1, 0, 1)
	var at: Vector3 = body.global_position + Vector3.UP * BaitHunt.GRIP.y + front * BaitHunt.GRIP.z + front.cross(Vector3.UP) * BaitHunt.GRIP.x
	var tilt := clampf(asin(clampf((aim - at).normalized().y, -1.0, 1.0)), -0.3, 0.5)
	var way: Vector3 = front * cos(tilt) + Vector3.UP * sin(tilt)
	Weapons.point(f.gun, f.weapon, at, way, f.gun_size, _now - f.shot)


## Le stick droit promène le viseur, aussi vite qu'à la pêche pour un poisson de cette taille : le gauche reste pour esquiver.
func _steer(f: Dictionary, delta: float) -> void:
	var way := func(side: String) -> StringName: return Party.act(f.body.seat, "look_" + side)
	var push := Input.get_vector(way.call("left"), way.call("right"), way.call("up"), way.call("down"))
	var fast: float = BaitHunt.RANKS[mini(3 + phase, 4)].stick
	f.aim = (f.aim + push * push.length() * fast * _root.size.x * delta).clamp(Vector2.ZERO, _root.size)


## Ce que le viseur montre : la corniche ou la lave si elle est devant le poisson, sinon l'air, à sa profondeur.
func _under(spot: Vector2) -> Vector3:
	var from := antre.cam.project_ray_origin(spot)
	var way := antre.cam.project_ray_normal(spot)
	var deep := lair.global_position.z + minf(-4.0, antre.fish_at.z if antre.fish.visible else -12.0)
	if way.y < -0.01:
		var flat := from + way * ((lair.global_position.y + 0.6 - from.y) / way.y)
		if flat.z > deep:
			return flat
	return from + way * ((deep - from.z) / minf(way.z, -0.05))


# --- Tirer -------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	# La patte des menus bouge aussi une souris : ici, le stick a déjà son viseur.
	if event is InputEventMouseMotion and event.device != PadHands.HAND and _root:
		for f in fighters:
			if f.mine and f.body.seat == Party.piloted:
				f.aim = (f.aim + event.relative * (Game.mouse_sensitivity / 0.15)).clamp(Vector2.ZERO, _root.size)


func _unhandled_input(event: InputEvent) -> void:
	if _over or not antre or get_tree().paused:
		return
	for f in fighters:
		if not f.mine:
			continue
		var seat: int = f.body.seat
		var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and seat == Party.piloted
		if click or event.is_action_pressed(Party.act(seat, "interact")):
			_fire(f, f.aim)
			get_viewport().set_input_as_handled()


func _ring_open() -> bool:
	return not _ring.is_empty() and antre.fish.visible and _now >= _ring.at - _ring.beat and _now <= _ring.at + 0.25


## Où l'on vise, à l'écran : le poisson, ou sa gueule.
func target() -> Vector2:
	return antre.on_screen(_jaws() if _ring.get("jaws", false) else antre.fish_at)


func _radius() -> float:
	if _ring.get("jaws", false):
		return 46.0
	return clampf(antre.on_screen(antre.fish_at).distance_to(antre.on_screen(antre.fish_at + Vector3(LONG, 0, 0))) * 0.34, 50.0, 130.0)


func _fire(f: Dictionary, mouse: Vector2) -> void:
	if f.down or not _ring_open() or f.ring == _ring.id:
		return
	f.ring = _ring.id
	Music.shot(f.weapon)
	if f.has("cross"):
		f.cross.fire()
	var rank: Dictionary = PACE[phase]
	var here := target()
	var on: bool = mouse.distance_to(here) <= _radius() * 0.95 + 14.0
	var off: float = _now - _ring.at
	_shoot(f, here if on else mouse)
	if _ring.feint:
		# Il l'attendait : un caillou part droit sur le tireur.
		f.streak = 0
		_say(f, "Une feinte !", Ink.RED)
		_spit(antre.fish_at, _on_ledge(lair.to_local(f.body.global_position)), 1.1)
	elif not on:
		_say(f, "À côté !", Ink.PAPER)
	elif absf(off) > rank.good:
		_say(f, "Trop tôt !" if off < 0.0 else "Trop tard !", Ink.PAPER)
	else:
		var perfect: bool = absf(off) <= rank.perfect
		var kind := 2 if _ring.jaws else int(perfect)
		f.streak = f.streak + 1 if perfect else 0
		_say(f, "PARFAIT !" if perfect else "Touché !", Ink.GOLD if perfect else Ink.PAPER)
		if perfect:
			Music.perfect(mini(f.streak, 3))
		else:
			Music.cue(560, 1.5)
		_dent(kind)
		antre.shake = maxf(antre.shake, 0.12 if perfect else 0.06)
		if Net.on():
			Net.fight.rpc("coup", [kind, f.hot])
		if Net.leading():
			_count_hit(kind, f.hot)


## kind : 0 un bon tir, 1 un tir parfait, 2 dans la gueule.
func _count_hit(kind: int, hot := false) -> void:
	if _over or _move.get("kind") == "mue":
		return
	if kind < 2:
		# Coincé par sa propre attaque, il encaisse bien plus : c'est elle qu'il faut savoir retourner contre lui.
		_lose(WORTH[phase][kind] * (Game.FLAME_BOOST if hot else 1.0) * (OWN_WORTH if _move.get("kind") == "propre" else 1.0))
	elif _move.get("kind") == "morsure" and _bites < _move.need:
		_set_bites(_bites + 1)
		if Net.on():
			Net.fight.rpc("dents", [_bites])
		if _bites >= _move.need:
			_lose(full * GULP[phase])


func _set_bites(count: int) -> void:
	if _move.get("kind") != "morsure" or count <= _bites:
		return
	_bites = count
	if _bites >= _move.need:
		_gag()


func _dent(kind: int) -> void:
	_hurt = 1.0 if phase or kind == 2 else 0.35
	if kind < 2 and phase == 0:
		# L'armure encaisse.
		Music.play_file(Antre.SFX + "armure.ogg", -4.0, randf_range(0.92, 1.1))
	Torch.burst(lair, (_jaws() if kind == 2 else antre.fish_at) + Vector3(0, 0, 0.6), 26, 6.0, 0.2, -8.0)


## Le trait du tir, dessiné par-dessus l'image, comme à la pêche.
func _shoot(f: Dictionary, to: Vector2, tint := Color.WHITE) -> void:
	var fx := preload("res://scripts/fishing/shot_fx.gd").new()
	fx.kind = f.weapon
	fx.from = antre.on_screen(lair.to_local(Weapons.mouth(f.gun) if f.gun else f.body.global_position + Vector3.UP))
	fx.to = to
	fx.glow = Weapons.HOT if f.hot else f.arm.tint
	fx.hot = f.hot
	fx.top = f.level >= Weapons.MAX_LEVEL
	fx.pearls = f.arm.burst
	fx.modulate = tint
	_pixels.add_child(fx)
	if f.gun:
		f.shot = _now
		Weapons.play(f.gun, "tir")


func _lose(hit: float) -> void:
	hp = maxf(0.0, hp - hit)
	if Net.on():
		Net.fight.rpc("vie", [hp])
	if hp > 0.0 or _over:
		return
	if phase == 0:
		_announce(_choose("mue"))
	else:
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
	if who.is_empty() or _over:
		return
	var f: Dictionary = who[0]
	var head: bool = Net._head().get("peer") == peer
	match what:
		"pret":
			_ready_peers[peer] = true
		"coup":
			if data.size() == 2 and data[0] is int and data[0] in [0, 1, 2] and data[1] is bool:
				f.hot = data[1]
				_shoot(f, antre.on_screen(_jaws() if data[0] == 2 else antre.fish_at), Color(Color.WHITE.lerp(Kin.SEATS[f.number], 0.5), 0.6))
				_dent(data[0])
				if Net.leading():
					_count_hit(data[0], data[1])
		"dents":
			if head and data.size() == 1 and data[0] is int:
				_set_bites(clampi(data[0], 0, MOUTHFULS * 4))
		"vie":
			if head and data.size() == 1 and data[0] is float and is_finite(data[0]):
				hp = clampf(data[0], 0.0, hp)
		"etat":
			if data.size() == 2 and data[0] is int and data[1] is bool:
				f.hearts = clampi(data[0], 0, most)
				if data[1] and not f.down:
					f.back = _now + BACK_AFTER
					_say(f, "P%d à terre !" % (f.number + 1), Ink.RED)
				f.down = data[1]
				f.body.down = data[1]
		"geste":
			if head and data.size() == 5 and data[0] is int and data[1] in KINDS and data[2] is int and data[3] is int and data[4] is int:
				var made := {"n": data[0], "kind": data[1], "dice": data[2], "who": data[3], "need": clampi(data[4], 1, MOUTHFULS * 4)}
				# La mue coupe tout. Sinon, en retard (la pause), on saute directement à la dernière annoncée.
				if made.kind == "mue":
					_next = {}
					_open(made)
				else:
					_next = made
		"propre":
			if data.size() == 1 and data[0] is int:
				_own_news(clampi(data[0], 0, 9))
		"fin":
			if head and data.size() == 1 and data[0] is bool:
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
	_life.enlarge()
	for f in fighters:
		if f.mine:
			f.cross = Crosshair.new()
			_root.add_child(f.cross)
			if fighters.size() > 1:
				f.cross.modulate = Kin.SEATS[f.number]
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
		for k in most:
			var heart := TextureRect.new()
			heart.name = "Coeur%d" % k
			heart.texture = FishLife.HEART
			heart.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			card.add_child(heart)
			heart.position = Vector2(74 + 33 * k, 34 if fighters.size() > 1 else 21)
		_cards.append(card)


func _refresh() -> void:
	_life.show_state(FishDB.get_fish(FishDB.index_of(antre.boss)).name, hp / full, Color("8fb0b4") if phase == 0 else Color("e97d45").lerp(Color("a83131"), 1.0 - hp / full), true)
	for f in fighters:
		if f.has("cross"):
			f.cross.position = f.aim
			f.cross.visible = not f.down
	for i in _cards.size():
		_cards[i].modulate = Color(0.6, 0.55, 0.65) if fighters[i].down else Color.WHITE
		for k in most:
			(_cards[i].get_node("Coeur%d" % k) as TextureRect).modulate = Color.WHITE if k < fighters[i].hearts else Color(0.25, 0.2, 0.3, 0.55)


## Un mot au-dessus de son lapin.
func _say(f: Dictionary, copy: String, tint: Color) -> void:
	_shout(antre.on_screen(lair.to_local(f.body.global_position + Vector3.UP * 2.7)), copy, tint)


func _shout(at: Vector2, copy: String, tint: Color) -> void:
	var word := Ink.label(_root, copy, 26, tint, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.stroke(word, 10)
	word.size = Vector2(260, 36)
	word.position = at - Vector2(130, 30)
	Ink.pop(word)
	var fly := word.create_tween()
	fly.tween_property(word, "position:y", word.position.y - 34.0, 0.8).set_ease(Tween.EASE_OUT)
	fly.tween_property(word, "modulate:a", 0.0, 0.2)
	fly.tween_callback(word.queue_free)


func _paint() -> void:
	var font := _root.get_theme_default_font()
	if _move.get("kind") == "morsure" and _move.time and _now - _move.t0 > _move.hit and _now - _move.t0 < _move.leave:
		_weak_point()
	if _ring_open():
		var at := target()
		var gone: float = _now - (_ring.at - _ring.beat)
		if _ring.feint and gone > BaitHunt.BLUFF:
			BaitHunt.crossed(_ink, at, _radius())
		else:
			BaitHunt.closing(_ink, at, _radius(), (_ring.at - _now) / _ring.beat, absf(_now - _ring.at) <= PACE[phase].good)
	# Un ami à terre : dans combien de temps il revient.
	for f in fighters:
		if f.down and fighters.size() > 1:
			var at := antre.on_screen(lair.to_local(f.body.global_position + Vector3.UP * 1.5))
			var left := clampf(f.back - _now, 0.0, BACK_AFTER)
			_ink.draw_circle(at, 26.0, Gauge.EDGE)
			_ink.draw_arc(at, 19.0, 0.0, TAU, 28, Color("5b4a63"), 7.0)
			_ink.draw_arc(at, 19.0, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - left / BACK_AFTER), 28, Kin.SEATS[f.number], 7.0)
			_ink.draw_string(font, at + Vector2(-20, 7), str(ceili(left)), HORIZONTAL_ALIGNMENT_CENTER, 40, 20, Ink.PAPER)


## Sa gueule ouverte : une lueur qui bat, et un cran par tir reçu.
func _weak_point() -> void:
	var at := antre.on_screen(_jaws())
	var beat := 0.5 + 0.5 * sin(_now * 14.0)
	for k in 3:
		_ink.draw_circle(at, 20.0 + 9.0 * k + 5.0 * beat, Color(1.0, 0.86, 0.45, 0.30 - 0.08 * k))
	var many: int = _move.need
	for i in many:
		var spot := at + Vector2((i - (many - 1) / 2.0) * 23.0, 88.0)
		_ink.draw_circle(spot, 11.0, Gauge.EDGE)
		_ink.draw_circle(spot, 7.5, Ink.GOLD if i < _bites else Color("5b4a63"))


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
		body.in_hand = false
		if worn:
			worn.visible = not Game.kits[body.seat].weapon.is_empty()
	_sweep()
