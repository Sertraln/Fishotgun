class_name Crater
extends Cavern
## L'entrée du volcan, sur la terrasse au bout du sentier du gué (Volcano.ASCENT). Dedans vit le Croque-Magma : on n'y
## va qu'au complet, et une fois qu'il est battu le couloir est bouché pour toujours.

## Jusqu'où l'on peut être de la porte pour être « là ».
const NEAR := 9.0
## Ce qu'on annonce à ceux qui jouent en ligne ; la seconde pour qui l'a déjà réveillé une fois.
const SCENE := "antre"
const BRIEF := "antre_bref"

var _embers: Array[Node3D] = []
var _rubble: Node3D


func plant(w: Node3D) -> void:
	name = "Crater"
	title = "Le cœur du volcan"
	heart = Volcano.PEAK
	rocks = [Color("665660"), Color("7a6870"), Color("51444f")]
	position = Vector3(Volcano.CRATER_DOOR.x, Volcano.HEIGHT + Volcano.ASCENT[-1].y, Volcano.CRATER_DOOR.y)
	rotation.y = Volcano.CRATER_TURN
	super(w)
	# On voit rougeoyer le fond du couloir.
	var glow := [Color("e0692a"), Color("a83c18"), Color("6a2212"), Color("36120d")]
	for i in 4:
		_embers.append(Props.part(self, "box", Vector3(0, 0.06, -2.2 + 0.55 * i), Vector3(4.2, 0.04, 0.55), glow[i], true))
		_embers.append(Props.part(self, "box", Vector3(0, 0.3 + 0.55 * i, -2.47), Vector3(4.2, 0.55, 0.04), glow[i], true))
	_embers.append(Props.lamp(self, Vector3(0, 1.4, 0.6), Color("ff8a3a"), 6.0, 2.2))
	_door.prompt = "[E]   Entrer dans le volcan"
	_door.interacted.connect(func(_by): _enter())
	Net.called.connect(func(scene: String):
		if scene.get_slice(":", 0) in [SCENE, BRIEF] and not world.travelling and not world.fishing and not Transition.busy:
			Net.enter(scene)
			Antre.new().play(self, scene.begins_with(BRIEF)))
	settle()


## Qui manque pour entrer, en toutes lettres ; rien si tout le monde est là, les pattes libres.
func missing() -> String:
	return absent(world, _door.global_position)


static func absent(world: Node3D, gate: Vector3) -> String:
	for one: CharacterBody3D in world.players:
		if one.occupied():
			return "%s : on n'entre qu'au complet !" % world.busy_mate(null)
		if one.global_position.distance_to(gate) > NEAR:
			return "Il manque P%d : on n'entre qu'au complet !" % (one.seat + 1)
	for i in Net.team.size():
		if Net.team[i].peer == Net.multiplayer.get_unique_id():
			continue
		var there: Dictionary = Net.moves.get(Net.team[i].peer, {})
		if there.get("fishing", false):
			return "P%d pêche : on n'entre qu'au complet !" % (i + 1)
		if there.get("place", Net.AWAY) != "" or there.at.distance_to(gate) > NEAR:
			return "Il manque P%d : on n'entre qu'au complet !" % (i + 1)
	return ""


func _enter() -> void:
	if world.travelling or world.fishing or Transition.busy:
		return
	var late := missing()
	if late:
		world.hud.toast(late)
		return
	if Game.weapon.is_empty():
		world.hud.toast("Pas sans ton arme : il fait trop chaud là-dedans.")
		return
	var brief: bool = Game.bosses.has(Antre.BOSS)
	Net.invite(BRIEF if brief else SCENE)
	Antre.new().play(self, brief)


## L'entrée telle que la partie l'a laissée : ouverte, ou bouchée.
func settle() -> void:
	if Game.bosses.get(Antre.BOSS, 0) == 2:
		if not _rubble:
			collapse(false)
	elif _rubble:
		_rubble.queue_free()
		_rubble = null
	for one in _embers:
		one.visible = not _rubble
	# Bouchée, la porte ne propose plus rien.
	if _rubble and _door.is_in_group("interactable"):
		_door.remove_from_group("interactable")
	elif not _rubble:
		_door.add_to_group("interactable")


## Les rochers dégringolent et bouchent l'arche.
func collapse(live: bool) -> void:
	if _rubble:
		return
	_rubble = Node3D.new()
	add_child(_rubble)
	for one in _embers:
		one.hide()
	var spots := [[-1.7, 0.4, 0.5, 1.9], [0.0, 0.35, 0.8, 2.2], [1.8, 0.45, 0.5, 2.0], [-0.95, 1.55, 0.2, 1.9], [1.0, 1.6, 0.25, 2.0], [-1.9, 1.9, -0.2, 1.6], [2.0, 2.0, -0.2, 1.7], [0.1, 2.65, 0.0, 1.9], [-1.1, 3.1, -0.4, 1.5], [1.2, 3.1, -0.4, 1.5],
		[-2.6, 0.1, 1.7, 0.7], [1.1, 0.1, 2.1, 0.6], [2.9, 0.1, 1.5, 0.8], [-0.7, 0.05, 2.0, 0.45]]
	for i in spots.size():
		var s: Array = spots[i]
		var at := Vector3(s[0], s[1], s[2])
		var rock := _rock(_rubble, i, at, Vector3.ONE * float(s[3]), rocks[i % 3])
		if not live:
			continue
		rock.position = at + Vector3(0, 5.0 + 0.4 * i, -0.4)
		rock.hide()
		var fall := rock.create_tween()
		fall.tween_interval(0.07 * i)
		fall.tween_callback(rock.show)
		fall.tween_property(rock, "position", at, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall.tween_callback(func():
			Music.sfx("stone", rock)
			if i % 3 == 0:
				var puff := Don.puffs(_rubble, 8, Color(0.62, 0.55, 0.52, 0.85), {"rise": 0.9, "drift": 2.6, "sizes": Vector2(0.6, 2.0)}, Vector3(1.0, 0, 0.5), 1.4)
				puff.position = at)
	Props.pillar(_rubble, Vector3(0, 0, 0.6), 2.4, 4.0)
	world._stay_in_sight(_rubble)
