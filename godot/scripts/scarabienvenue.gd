class_name Scarabienvenue
extends Scarab
## Scarabienvenue, l'accueil de Scarabourg à lui tout seul : il attend au bord de la route, juste après l'arrêt du volcan,
## et il a réponse à tout. La première fois, c'est lui qui vient parler (world.gd, après la découverte de l'arrêt).

const TITLE := "Scarabienvenue"
const LOOK := preload("res://assets/models/scarabienvenue.glb")
## Au bord de la route, entre l'arche et la place ; et ce qu'il regarde : ceux qui arrivent.
const SPOT := Vector2(60.6, 86.4)
const FACING := Vector2(62.0, 80.0)



func plant(w: Node3D) -> void:
	name = "Scarabienvenue"
	title = TITLE
	pitch = 1.25
	settle(w, LOOK, SPOT, Props.toward(SPOT, FACING), 2.7)


## Le bras levé : il salue, de plus belle quand quelqu'un approche.
func _live(_delta: float) -> void:
	var near: float = world.nearest(global_position).global_position.distance_to(global_position) if world.player else INF
	var zeal := 0.42 if _talking or near < 12.0 else 0.12
	_arm.rotation.z = zeal * sin(_clock * (7.5 if near < 12.0 else 2.4)) if Game.motion else 0.0
	if near < 12.0 and not _talking and Game.motion:
		_body.position.y = 0.05 * absf(sin(_clock * 5.0))


## Le bus vient de repartir : il attrape le lapin au vol. Une seule fois.
func greet() -> void:
	if not Game.greeted:
		await talk_to()


func _chat() -> void:
	if not Game.greeted:
		await _say(Textes.lines("scarabienvenue.bienvenue"))
		Game.greeted = true
		Game.save()
	else:
		await _say([Textes.any("scarabienvenue.rebonjour")])
	while true:
		var asked := await _ask(Textes.question("scarabienvenue.questions"), Textes.answers("scarabienvenue.questions"))
		if asked < 0 or asked == 5:
			await _say(Textes.lines("scarabienvenue.au_revoir"))
			return
		await _say(_answer(asked))


func _answer(which: int) -> PackedStringArray:
	match which:
		0: return Textes.lines("scarabienvenue.village")
		1: return Textes.lines("scarabienvenue.forge")
		2: return Textes.lines("scarabienvenue.geysers")
		3: return Textes.lines("scarabienvenue.oeufs")
	return Textes.lines("scarabienvenue.volcan")
