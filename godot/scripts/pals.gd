class_name Pals
extends Node
## Le village en ligne : dit aux autres où nous sommes, et montre où ils sont (net.gd, pal.gd).

const EVERY := 1.0 / 15.0

var world: Node3D
var all: Array[Pal] = []
var _tick := 0.0
var _slow := 0.0
var _told := []
## Ceux qui étaient là, pour annoncer qui arrive et qui part.
var _known := {}


func _init(w: Node3D) -> void:
	world = w


func _ready() -> void:
	# Même en pause, on reste visible chez les autres.
	process_mode = Node.PROCESS_MODE_ALWAYS
	Net.changed.connect(_crew)
	Game.changed.connect(_crew)
	Net.caught.connect(func(who: int, fish: int):
		world.hud.toast("%s a pêché : %s !" % [_name(who), FishDB.get_fish(fish).name]))
	Net.failed.connect(_stranded)
	Game.fish_caught.connect(func(fish: int):
		if Net.on():
			Net.boast.rpc(fish))
	_crew()


## P1 est parti : sa partie s'arrête là pour nous, on revient à la nôtre.
func _stranded(why: String) -> void:
	world.hud.toast(why)
	if not Game.guest:
		return
	await get_tree().create_timer(3.0, true).timeout
	while Transition.busy or Dialogue.active or world.travelling:
		await get_tree().process_frame
	Transition.to_menu()


static func _name(who: int) -> String:
	return "P%d (%s)" % [who + 1, Net.team[who].name if Net.team[who].name else Kin.title(Net.team[who].hero)]


func _crew() -> void:
	# Le jeu se ferme : la connexion part avant nous.
	if not is_inside_tree() or not multiplayer:
		return
	var others := {}
	var mine := multiplayer.get_unique_id()
	for i in Net.team.size():
		if Net.team[i].peer != mine:
			others[Net.team[i].peer] = i
	for pal in all.duplicate():
		if not others.has(pal.peer):
			all.erase(pal)
			pal.queue_free()
	for peer: int in others:
		var i: int = others[peer]
		var pal: Pal = null
		for one in all:
			if one.peer == peer:
				pal = one
		if not pal:
			pal = Pal.new()
			world.add_child(pal)
			all.append(pal)
			# Il ne sait pas encore ce que nous portons.
			_told = []
		pal.dress(Net.team[i], i, Net.loads.get(peer, {}))
	for peer: int in others:
		if not _known.has(peer) and Net.playing:
			world.hud.toast("%s est dans le coin !" % _name(others[peer]))
	for peer: int in _known:
		if not others.has(peer) and Net.on():
			world.hud.toast("%s est parti." % _known[peer])
	_known.clear()
	for peer: int in others:
		_known[peer] = _name(others[peer])
	for one in world.players:
		one.wear_badge()


## Dehors, dans cette pièce, ou en pleine cinématique.
func _place() -> String:
	var lair := world.get_node_or_null("Antre") as Antre
	if lair and lair.fighting:
		return "Antre"
	if world.preview or world.has_node("Intro") or world.has_node("Ending") or world.travelling or not world.player.visible:
		return Net.AWAY
	return str(world.interior.name) if world.interior else ""


## Deux lapins au même endroit (à la porte, au réveil) s'écartent tout seuls : chacun fait un pas chez lui.
func _make_room(delta: float) -> void:
	var me: CharacterBody3D = world.players[0]
	if get_tree().paused or not me.controls_enabled or me.seated:
		return
	for pal in all:
		var gap := me.global_position - pal.global_position
		gap.y = 0.0
		if pal.visible and gap.length() < 0.8:
			var way := gap.normalized() if gap.length() > 0.05 else Vector3.RIGHT.rotated(Vector3.UP, Net.seat() * TAU / 4.0)
			me.move_and_collide(way * delta * 1.6)


func _process(delta: float) -> void:
	if not Net.on():
		return
	var here := _place()
	for pal in all:
		pal.follow(Net.moves.get(pal.peer, {}), here, delta)
	_make_room(delta)
	_tick -= delta
	_slow -= delta
	if _tick > 0.0 or multiplayer.get_peers().is_empty():
		return
	_tick = EVERY
	var me: CharacterBody3D = world.players[0]
	Net.move.rpc(me.global_position, me.model.rotation.y, Vector2(me.velocity.x, me.velocity.z).length() if not get_tree().paused else 0.0, not me.is_on_floor(), here, world.fishing or me.fishing)
	var fish: Dictionary = Game.bag[Game.held] if Game.held in range(Game.bag.size()) else {}
	var load_ := [fish.get("id", ""), fish.get("cm", 1), fish.get("mut", 0), Game.weapon, Weapons.skin(Game.weapon, Weapons.level(Game.weapon)) if Game.weapon else 0]
	if load_ != _told:
		_told = load_
		Net.carry.rpc(load_[0], load_[1], load_[2], load_[3], load_[4])
	if _slow <= 0.0:
		_slow = 2.0
		Net.send_clock()
