class_name Conte
extends Node3D
## L'histoire d'une zone : son étape (Game.story), ses habitants, ce qui apparaît ou disparaît à chaque étape, et ses
## scènes. Une scène est un [titre] de dialogues.txt dont chaque ligne dit qui parle : « Pingouverneur | Bonjour. »
## La caméra passe de l'un à l'autre. Une par zone, dans scripts/contes/.

## Par zone : son boss, et par étape qui l'on doit voir (son nœud, sa place, son modèle pour le portrait). Les titres et
## les indices sont dans quetes.txt, [conte.zone.étape]. « needs » : ce qu'on compte à cette étape, et combien.
const TALES := {
	"glace": {"zone": Pays.GLACE, "boss": "grand_surgele", "tint": Color("9fc4ff"), "steps": [
		["Pingouverneur", Vector2(-59.6, -99.4), "pingouverneur"], ["Pingouaille", Vector2(146.5, -161.5), "pingouaille"], ["Pingrincheux", Vector2(143.6, -165.8), "pingrincheux"],
		["Pingouverneur", Vector2(-59.6, -99.4), "pingouverneur"], ["Phare", Vector2(45.5, -188.5), "pingouverneur"], ["Trou", Vector2(-9, -94), "pingouverneur"]],
		"needs": {1: ["pingouaille", "pinglagla", "gouverneur"], 3: ["ter", "mi", "nus"]}},
	"ruche": {"zone": Pays.RUCHE, "boss": "saumon_laque", "tint": Color("ffc257"), "steps": [
		["Deleguee", Vector2(-156.4, -20.6), "deleguee"], ["Reine", Vector2(-164.6, -26.4), "reine"], ["Deleguee", Vector2(-156.4, -20.6), "deleguee"],
		["Reine", Vector2(-164.6, -26.4), "reine"], ["Vanne", Vector2(-176, 51), "deleguee"], ["Vanne", Vector2(-176, 51), "deleguee"]],
		"needs": {2: ["r", "e", "p", "o", "s"], 3: ["loupe"]}},
	"desert": {"zone": Pays.DESERT, "boss": "anguille_tandoori", "tint": Color("ff9d6b"), "steps": [
		["Scorpionniere", Vector2(-126.2, 150.4), "scorpionniere"], ["Machine", Vector2(-216.4, 201.2), "romarin"], ["Scorpoete", Vector2(-119.0, 142.4), "scorpoete"],
		["Scorpiment", Vector2(-129.4, 142.6), "scorpiment"], ["Piment", Vector2(-131, 160), "scorpiment"], ["Ponton", Vector2(-123.8, 212), "scorpionniere"]],
		"needs": {3: ["jaune", "jaune2", "rouge"]}},
	"mine": {"zone": Pays.MINE, "boss": "sardine_blindee", "tint": Color("c9d3e6"), "steps": [
		["TaupeChef", Vector2(8.6, 163.4), "taupe_chef"], ["TaupeChef", Vector2(8.6, 163.4), "taupe_chef"], ["Reflet", Vector2(30, 246), "taupe"],
		["TaupeChef", Vector2(8.6, 163.4), "taupe_chef"], ["TaupeForge", Vector2(3.4, 165.4), "taupe_forge"], ["TaupeForge", Vector2(3.4, 165.4), "taupe_forge"]],
		"needs": {1: ["toc1", "toc2", "toc3"], 3: ["cloche", "livree"]}},
}

## Les boss d'avant la Carpe, dont elle se souvient (boss/doree.gd).
const PAST := ["croque_magma", "grand_surgele", "saumon_laque", "anguille_tandoori", "sardine_blindee"]

var world: Node3D
var key := ""
var folk := {}
## [nœud, à quelles conditions il est là] : tout ce qui va et vient avec l'histoire.
var _sets: Array[Array] = []
var _lead: Habitant


# --- Où en est l'histoire ------------------------------------------------------------------

static func at(zone: String) -> int:
	return int(Game.story.get(zone, 0))


static func beaten(zone: String) -> bool:
	return int(Game.bosses.get(Duel.SETS[zone].boss, 0)) == 2


func step() -> int:
	return at(key)


func reach(next: int) -> void:
	if next > step():
		Game.story[key] = next
		Game.changed.emit()
		Game.save()


func noted(what: String) -> bool:
	return Game.story.has(key + "." + what)


func note(what: String, how := 1) -> void:
	Game.story[key + "." + what] = how
	Game.changed.emit()
	Game.save()


## Combien de ce que demande cette étape on a déjà.
static func found(zone: String) -> int:
	return TALES[zone].needs.get(at(zone), []).filter(func(one): return Game.story.has(zone + "." + one)).size()


# --- Planter -------------------------------------------------------------------------------

func plant(w: Node3D, zone: String) -> void:
	world = w
	key = zone
	name = "Conte_" + zone
	w.add_child(self)
	_build()
	Game.changed.connect(refresh)
	Game.fish_landed.connect(_landed)
	Net.called.connect(func(scene: String):
		if scene.get_slice(":", 0) == "duel_" + key and not world.travelling and not world.fishing and not Transition.busy and not Dialogue.active and not world.held_up():
			Net.enter(scene)
			_act(duel.bind(true)))
	refresh()


## À remplir par chaque zone : ses habitants et ses décors.
func _build() -> void:
	pass


## Ce que dit celui à qui l'on parle.
func talk(_who: Habitant) -> void:
	pass


## Un poisson vient d'être pêché, dans ce lac.
func _landed(_id: String, _lake: int) -> void:
	pass


## À chaque changement : chacun à sa place.
func _arrange() -> void:
	pass


func resident(model: String, called: String, spot: Vector2, toward: Vector2, size := 1.0) -> Habitant:
	var one := Habitant.give(self, model, called, spot, toward, size)
	folk[called] = one
	return one


## Un point du sol où poser un décor.
func stand(spot: Vector2, facing := 0.0) -> Node3D:
	var made := Node3D.new()
	add_child(made)
	world._place_on_ground(made, spot.x, spot.y)
	made.rotation.y = facing
	return made


## Ce nœud n'est là que si « when » est vrai.
func only(node: Node3D, when: Callable) -> Node3D:
	_sets.append([node, when])
	return node


## De quoi examiner ou actionner quelque chose, quand « when » est vrai.
func spot(called: String, at_: Vector3, prompt: String, radius: float, then: Callable, when: Callable) -> Interactable:
	var made := Interactable.new()
	made.name = called
	made.prompt = "[E]   " + prompt
	made.radius = radius
	# Dans le monde : le guidage des quêtes l'y cherche par son nom.
	world.add_child(made)
	made.global_position = at_
	made.interacted.connect(func(_by): _act(then))
	_sets.append([made, when])
	return made


## Une action : le lapin s'arrête, la scène se joue, et il repart.
func _act(then: Callable) -> void:
	if Dialogue.active or Transition.busy or world.travelling or world.fishing or world.held_up():
		return
	var player: CharacterBody3D = world.player
	world.travelling = true
	player.set_controls_enabled(false)
	player.stop_momentum()
	await then.call()
	hush()
	world.travelling = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# Pas « player » : un boss rend la main au premier joueur, et c'est lui qui libère les autres.
	world.player.set_controls_enabled(true)


## Tout ce qui dépend de l'étape.
func refresh() -> void:
	for one: Array in _sets:
		if not is_instance_valid(one[0]):
			continue
		var here: bool = one[1].call()
		if one[0] is Interactable:
			if here != one[0].is_in_group("interactable"):
				if here:
					one[0].add_to_group("interactable")
				else:
					one[0].remove_from_group("interactable")
			continue
		one[0].visible = here
		one[0].process_mode = Node.PROCESS_MODE_INHERIT if here else Node.PROCESS_MODE_DISABLED
	_arrange()


# --- Les scènes ----------------------------------------------------------------------------

## Joue une scène de dialogues.txt, chacun son tour.
func play(id: String, words := {}) -> void:
	for turn: Array in turns(id, words):
		await _speak(turn[0], turn[1])


## Une scène découpée : [qui, ses bulles d'affilée], dans l'ordre.
static func turns(id: String, words := {}) -> Array:
	var all := []
	for line in Textes.lines(id, words):
		var cut := line.find(" | ")
		var who: String = line.left(cut) if cut > 0 else all[-1][0] if all else ""
		if all.is_empty() or all[-1][0] != who:
			all.append([who, PackedStringArray()])
		all[-1][1].append(line.substr(cut + 3) if cut > 0 else line)
	return all


func _speak(who: String, lines: PackedStringArray) -> void:
	face(who)
	await Dialogue.say(who, lines, _lead.pitch if _lead else 0.8)


## La caméra passe à celui qui parle ; s'il n'est pas là, elle rend la vue.
func face(who: String) -> void:
	var next: Habitant = folk.get(who)
	if next and not next.visible:
		next = null
	if next == _lead:
		return
	if _lead:
		_lead._actor.release()
	_lead = next
	world.hud.set_overlay_visible(false)
	if _lead:
		_lead._actor.converse()


func ask(who: String, id: String, words := {}) -> int:
	face(who)
	return await Dialogue.ask(who, Textes.question(id, words), Textes.answers(id, words), _lead.pitch if _lead else 0.8)


func hush() -> void:
	if _lead:
		_lead._actor.release()
		_lead = null
	world.hud.set_overlay_visible(true)


## « Tu obtiens… » : l'objet entre dans la partie.
func hand(item: String, build := Callable(), words := {}) -> void:
	hush()
	Game.gain(item)
	# Pendant une scène, l'objet attendrait qu'elle finisse.
	world.travelling = false
	await Obtained.show_off(world, "objet." + item, build if build.is_valid() else Tresors.build(item), words)
	world.player.set_controls_enabled(false)


## Un fondu, et la scène a changé.
func fade(on_black := Callable()) -> void:
	hush()
	await Transition.play(on_black if on_black.is_valid() else func(): pass)
	world.player.set_controls_enabled(false)


## Dès que tout le monde a fini de pêcher et de parler.
func later(then: Callable) -> void:
	while Dialogue.active or Transition.busy or world.travelling or world.fishing or world.has_node("Obtained") or world.players.any(func(one): return one.fishing):
		await get_tree().process_frame
	await _act(then)


## Le boss de la zone. On y va au complet, comme au volcan ; « called » : un ami en ligne nous y a appelés.
func duel(called := false) -> void:
	var late := Crater.absent(world, world.player.global_position)
	if not called and (late or Game.weapon.is_empty()):
		world.hud.toast(late if late else Textes.one("boss.sans_arme"))
		return
	if not called:
		if beaten(key):
			return
		Net.invite("duel_" + key)
	if await Duel.new().run(world, key):
		refresh()
		await _after()
		hush()

## Ce qu'on se dit en revenant du combat.
func _after() -> void:
	await play(key + ".apres")



func wait(time: float) -> void:
	await get_tree().create_timer(time).timeout


# --- Le journal ----------------------------------------------------------------------------

## Une histoire est dans le journal dès que sa zone est ouverte.
static func entries() -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for zone: String in TALES:
		if Game.zones.has(Pays.NAMES[TALES[zone].zone]):
			all.append(entry(zone))
	return all


static func entry(zone: String) -> Dictionary:
	var tale: Dictionary = TALES[zone]
	var now := mini(at(zone), tale.steps.size() - 1)
	var who: Array = tale.steps[now]
	var id := "conte.%s.%d" % [zone, now]
	var over := beaten(zone)
	var q := {"who": Textes.field(id, "qui"), "tint": tale.tint, "node": who[0], "at": Vector3(who[1].x, 0, who[1].y), "head": Habitant.head.bind(who[2]),
		"state": Quests.State.DONE if over else Quests.State.ACTIVE, "title": Textes.field(id, "titre"), "goals": [], "tale": zone, "hint": Textes.field("conte.%s.fini" % zone if over else id, "indice"), "calls": not over}
	if tale.needs.has(now) and not over:
		var got := found(zone)
		var all: int = tale.needs[now].size()
		q.goals = [[Textes.field(id, "objectif"), got, all]]
		q.calls = got == all or now == 1
		if got == all and Textes.has(id + ".pret"):
			q.hint = Textes.field(id + ".pret", "indice")
	return q

