class_name Doree
extends MagmaFight
## La Carpe Dorée, sous la fontaine. À elle : les vœux, exaucés de travers. D'abord elle rend un lapin minuscule, ou
## géant, ou bien trop léger, pendant que de grandes pièces roulent. À vif : pile ou face, les souvenirs des autres boss, et
## la question. Elle ferme toujours les yeux pour exaucer : c'est là qu'on tire.

const GOLD := Color("f2b63c")
const COIN := 1.45
const LANES := [1.3, 3.4, 5.5]
const SPEED := 8.0
## Un vœu : ce qu'elle lit, la taille, les jambes, le saut.
const WISHES := [["« Être tout petit »", 0.48, 0.85, 1.0], ["« Être très grand »", 1.75, 1.15, 1.0], ["« Toucher le ciel »", 1.0, 1.0, 1.9]]
## À vif, l'une après l'autre.
const WAYS := ["piece", "souvenirs", "question"]
const FLIP := 1.9
const SLAM := 1.5
const ANSWER := 5.0
var _coins: Array[Dictionary] = []
var _props: Array[Node3D] = []
var _spell := {}
var _owns := 0
var _yes := false


func _init() -> void:
	lesson = [["bond", "propre", "morsure", "pluie"], ["propre", "deluge", "propre", "morsure", "propre"]]
	every = [["bond", "propre", "vague", "morsure"], ["deluge", "propre", "morsure", "propre"]]


## Une grande pièce, une carpe d'un côté et « 1 » de l'autre.
static func coin(root: Node3D, big := 1.0) -> void:
	for one: Array in [[1.0, 0.16, GOLD], [0.84, 0.19, Color("d9972c")], [0.76, 0.20, Color("ffd35e")]]:
		Props.part(root, "drum", Vector3.ZERO, Vector3(one[0], one[1], one[0]) * big * 2.0 * Vector3(1, 0.5, 1), one[2]).rotation.x = PI / 2
	for s: float in [-1.0, 1.0]:
		Props.part(root, "ball", Vector3(0.06, 0, 0.11 * s) * big * 2.0 * Vector3(0.5, 0.5, 0.5), Vector3(0.80, 0.42, 0.06) * big, Color("b97a22"))
		Props.part(root, "box", Vector3(-0.42, 0, 0.11 * s) * big * Vector3(1, 1, 1), Vector3(0.30, 0.30, 0.05) * big, Color("b97a22")).rotation.z = PI / 4


func _boulder(parent: Node3D, at: Vector3, big: float) -> Node3D:
	if _move.get("way") == "souvenirs":
		# Un boss d'avant, tout en or.
		var ghost := FishSprite.make(Conte.PAST[randi() % Conte.PAST.size()], 2.9, 2)
		ghost.material_override.set_shader_parameter("shine", 0.5)
		parent.add_child(ghost)
		ghost.position = at
		return ghost
	var made := Node3D.new()
	parent.add_child(made)
	made.position = at
	coin(made, big * 0.8)
	return made


## Ce qu'elle va faire à vif voyage avec les dés : tout le monde voit la même chose.
func _choose(kind := "") -> Dictionary:
	var made := super(kind)
	if made.kind == "propre":
		made.dice = made.dice - made.dice % WAYS.size() + _owns % WAYS.size()
		_owns += 1
	return made


func _plan_own(dice: RandomNumberGenerator) -> void:
	_yes = false
	_move.way = WAYS[_move.dice % WAYS.size()] if phase else "voeu"
	_move.sides = [dice.randi() % 2 * 2 - 1, dice.randi() % 2 * 2 - 1]
	match _move.way:
		"voeu":
			_move.wish = dice.randi() % WISHES.size()
			_move.rolls = []
			var lane := dice.randi() % 3
			for i in 7:
				lane = posmod(lane + 1 + dice.randi() % 2, 3)
				_move.rolls.append({"at": 2.0 + 0.85 * i, "lane": lane, "way": dice.randi() % 2 * 2 - 1})
			_move.shut = 8.6
		"piece":
			_move.shut = 0.6 + 2.0 * (FLIP + SLAM) + 0.7
		"souvenirs":
			_plan_rocks(dice, 7 + fighters.size(), 0.8, 0.62)
			_plan_waves(dice, ["basse", "traitre"], 5.2, 2.0)
			_move.shut = 0.8 + 0.62 * (7 + fighters.size()) + ROCK_TIME - 0.6
		"question":
			_move.shut = ANSWER + 0.5
	_move.count = 3 + phase
	_move.time = _move.shut + 1.0 + _move.count * PACE[phase].tell * 1.15 + 0.7


func _do_own(t: float) -> void:
	call("_do_" + _move.way, t)
	_roll()
	_cast_spell()
	_shut_eyes(t - _move.shut)


## Elle ferme les yeux, et marmonne.
func _shut_eyes(u: float) -> void:
	if u < 0.0:
		return
	if _yes:
		if u > 1.0:
			_move.time = minf(_move.time, _now - _move.t0)
		return
	if _at(_move.shut + 0.02):
		lair.splash(Vector3(0, 0, -8), 1.8)
		antre.dress("carpe_doree_yeux")
		bared = true
	if _at(_move.shut + 0.4):
		_shout(antre.on_screen(Vector3(0, 7.2, -8)), "Elle ferme les yeux…", Ink.GOLD)
		Music.cue(520, 0.7)
	var last: float = _move.time - _move.shut
	var up := smoothstep(0.0, 0.7, u) * (1.0 - smoothstep(last - 0.6, last, u))
	_show_fish(Vector3(1.8 * sin(u * 1.1), lerpf(-7.0, 3.7, up), -8.0), Vector2(1.0, -0.12 + 0.05 * sin(u * 3.0)))
	var beat: float = PACE[phase].tell
	for i: int in _move.count:
		var when: float = _move.shut + 0.8 + i * beat * 1.15
		if _at(when):
			_aim_at(i, when + beat, beat)


# --- Le vœu de travers -----------------------------------------------------------------

func _do_voeu(t: float) -> void:
	if _at(0.3):
		antre.swim(Vector3(0, 0, -9), Vector3(1, 0, 0), 0.9)
		_shout(Vector2(640, 190), "Un vœu ! %s…" % WISHES[_move.wish][0], Ink.PAPER)
		Music.cue(660, 0.8)
	if _at(1.5):
		var hit: Variant = fighters.filter(func(f): return f.key == _move.who).pop_front()
		if hit and not hit.down:
			_spell = {"f": hit, "wish": WISHES[_move.wish], "jump": hit.body.get("jump_velocity")}
			if hit.mine:
				hit.body.mire = _spell.wish[2]
				hit.body.jump_velocity *= _spell.wish[3]
			Torch.burst(lair, lair.to_local(hit.body.global_position) + Vector3.UP, 34, 5.0, 0.2, -3.0)
			_say(hit, "Accordé !", Ink.GOLD)
			Music.perfect(1)
	for one: Dictionary in _move.rolls:
		if _at(one.at):
			_send_coin(one)
	antre.shade_near = 0.7 if t > 0.5 and t < _move.shut else 0.0


## Il garde cette taille jusqu'à la fin du vœu : on fait avec. Le lapin remet la sienne à chaque image (player.gd).
func _cast_spell() -> void:
	if _spell and is_instance_valid(_spell.f.body) and _spell.f.body.get("model"):
		_spell.f.body.model.scale = Vector3.ONE * _spell.wish[1]


func _lift_spell() -> void:
	if _spell and is_instance_valid(_spell.f.body):
		if _spell.f.mine:
			_spell.f.body.mire = 1.0
			_spell.f.body.jump_velocity = _spell.jump
		if _spell.f.body.get("model"):
			_spell.f.body.model.scale = Vector3.ONE
	_spell = {}


## Une pièce roule d'un bout à l'autre de la dalle ; sa trace la précède.
func _send_coin(one: Dictionary) -> void:
	var view := Node3D.new()
	lair.add_child(view)
	coin(view, COIN)
	view.position = Vector3(-15.0 * one.way, COIN, LANES[one.lane])
	var trail := _red(Vector3(0, 0.05, LANES[one.lane]), Vector2(24.0, 1.3), 3)
	_coins.append({"view": view, "way": one.way, "trail": trail})
	Music.play_file(Antre.SFX + "eboulement.ogg", -12.0, 1.7)


func _roll() -> void:
	for one in _coins.duplicate():
		one.view.position.x += one.way * SPEED * (_now - _before)
		one.view.rotation.z -= one.way * SPEED / COIN * (_now - _before)
		if absf(one.view.position.x) > 16.0:
			one.view.queue_free()
			_coins.erase(one)
			continue
		for f in fighters:
			var here: Vector3 = lair.to_local(f.body.global_position)
			var big: float = _spell.wish[1] if _spell and is_same(_spell.f, f) else 1.0
			if absf(here.x - one.view.position.x) < 0.8 + 0.3 * big and absf(here.z - one.view.position.z) < 0.4 + 0.35 * big and here.y < COIN * 1.7:
				_wound(f)


# --- Pile ou face ------------------------------------------------------------------------

func _do_piece(t: float) -> void:
	if _at(0.05):
		antre.swim(Vector3(0, 0, -9), Vector3(1, 0, 0), 0.8)
		for s: float in [-1.0, 1.0]:
			var word := Props.label(lair, "PILE" if s < 0.0 else "FACE", Vector3(4.8 * s, 0.07, 3.8), 1.7, Color("fff4d8"))
			word.rotation.x = -PI / 2
			_props.append(word)
	for i in 2:
		var starts := 0.6 + i * (FLIP + SLAM)
		var u := t - starts
		var side: float = _move.sides[i]
		if _at(starts):
			var view := Node3D.new()
			lair.add_child(view)
			coin(view, 2.0)
			_props.append(view)
			_move.coin = view
			Music.cue(1175, 1.6)
		if u < 0.0 or u > FLIP + SLAM or not is_instance_valid(_move.get("coin")):
			continue
		var view: Node3D = _move.coin
		if u < FLIP:
			view.position = Vector3(0, 3.0 + 5.0 * sin(u / FLIP * PI * 0.8), -1.0)
			view.rotation = Vector3(u * 16.0, 0, 0)
		if _at(starts + FLIP):
			_shout(Vector2(640, 200), "PILE !" if side < 0.0 else "FACE !", Ink.RED)
			_red(Vector3(5.0 * side, 0.05, 3.5), Vector2(9.6, 7.4), int(SLAM / 0.3))
			Music.play_file(Antre.SFX + "sifflet_chute.ogg", -8.0, 1.2)
		if u >= FLIP:
			# Elle grandit au-dessus de ce côté-là, puis s'abat à plat.
			var k := (u - FLIP) / SLAM
			view.position = Vector3(5.0 * side * smoothstep(0.0, 0.4, k), lerpf(6.0, 9.0, smoothstep(0.0, 0.5, k)) - 9.0 * pow(maxf(0.0, (k - 0.72) / 0.28), 2.0), 3.4)
			view.rotation = Vector3(PI / 2, 0, 0)
			view.scale = Vector3.ONE * lerpf(1.0, 2.0, smoothstep(0.0, 0.5, k))
		if _at(starts + FLIP + SLAM - 0.04):
			antre.shake = 0.4
			Music.play_file(Antre.SFX + "bonk.ogg", 2.0, 0.6)
			Torch.burst(lair, Vector3(5.0 * side, 0.4, 3.4), 46, 9.0, 0.3, -9.0)
			for f in fighters:
				if lair.to_local(f.body.global_position).x * side > 0.25:
					_wound(f)
			view.create_tween().tween_property(view, "scale", Vector3.ONE * 0.01, 0.25)


# --- Les souvenirs ------------------------------------------------------------------------

func _do_souvenirs(_t: float) -> void:
	if _at(0.2):
		antre.swim(Vector3(0, 0, -9), Vector3(1, 0, 0), 0.8)
		_shout(Vector2(640, 190), "Tu te souviens d'eux ?", Ink.GOLD)
	for i in _move.rocks.size():
		if _at(_move.rocks[i].at):
			_aim_rock(i)
	for wave: Dictionary in _move.waves:
		if _at(wave.at):
			_send_wave(wave)


# --- Le dernier vœu -------------------------------------------------------------------------

## Il faut dire non : on ira les chercher nous-mêmes.
func _do_question(t: float) -> void:
	var side: float = _move.sides[0]
	if _at(0.05):
		antre.swim(Vector3(0, 0, -9), Vector3(1, 0, 0), 0.8)
		var asked := Props.label(lair, "Veux-tu revoir tes parents ?", Vector3(0, 5.6, -4.0), 1.15, Color("ffe08a"))
		asked.outline_modulate = Color("3a1f16")
		_props.append(asked)
		for s: float in [-1.0, 1.0]:
			var yes := s == side
			var plate := Props.part(lair, "box", Vector3(4.9 * s, 0.03, 3.6), Vector3(7.6, 0.06, 5.6), Color("f2b63c") if yes else Color("6f8fb0"))
			var word := Props.label(lair, "OUI" if yes else "NON", Vector3(4.9 * s, 0.09, 4.3), 1.9, Color("fff4d8"))
			word.rotation.x = -PI / 2
			_props.append_array([plate, word])
		for k in 2:
			_props.append(_parent(["papa", "maman"][k], Vector3(4.9 * side + (1.4 * k - 0.7), 0.06, 1.7)))
		Music.play_file(Music.FATHER, -10.0)
	if t > ANSWER - 1.6 and int(t * 4.0) != int((t - (_now - _before)) * 4.0):
		Music.sfx("knock")
	if _at(ANSWER):
		for f in fighters:
			if f.mine and not f.down and lair.to_local(f.body.global_position).x * side > 0.3:
				_wound(f)
				if Net.on():
					Net.fight.rpc("propre", [1])
				_own_news(1)
		_clear()
		antre.flash(0.4, 0.3)
		if not _yes:
			_shout(Vector2(640, 200), "NON.", Ink.PAPER)


## Un « oui », d'où qu'il vienne : elle est contente, et ne ferme pas les yeux.
func _own_news(_what: int) -> void:
	if _move.get("way") == "question" and not _yes:
		_yes = true
		_shout(Vector2(640, 200), "Quel joli vœu…", Ink.RED)


## Papa ou Maman, en or. Ils font signe. Ce ne sont pas eux.
func _parent(who: String, at: Vector3) -> Node3D:
	var made: Node3D = load("res://assets/models/%s.glb" % who).instantiate()
	lair.add_child(made)
	made.position = at
	made.rotation.y = PI
	for mesh: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = Plaza._gold(GOLD)
	var gun := made.find_child("Shotgun", true, false) as Node3D
	if gun:
		gun.hide()
	var anim: AnimationPlayer = made.find_children("*", "AnimationPlayer", true, false)[0]
	anim.play("reste")
	return made


# --- Ranger ---------------------------------------------------------------------------------

func _clear() -> void:
	for one in _coins:
		one.view.queue_free()
	_coins.clear()
	for one in _props:
		if is_instance_valid(one):
			one.queue_free()
	_props.clear()


func _finish_move() -> void:
	super()
	_clear()
	_lift_spell()
	antre.dress("carpe_doree")
	bared = false


func _sweep() -> void:
	super()
	_clear()
	_lift_spell()


func _exit_tree() -> void:
	_lift_spell()
	super()
