class_name Mamie
extends Node3D
## Mamie Clapier dans son fauteuil, au terrier : elle tricote un bonnet à deux trous, suit le lapin des yeux,
## et répond à ses questions. Sauf à celle du voyage. Elle regarde vers -Z, l'assise est à y = 0.

const MODEL := preload("res://assets/models/mamie_clapier.glb")
const TITLE := "Mamie"
const PITCH := 0.82
const SIZE := 0.93
const WOOL := Color("e08cab")
const QUESTIONS: PackedStringArray = [
	"Où sont Papa et Maman ?",
	"D'où il vient, ce Fishodex ?",
	"Raconte quand on était petits !",
	"Rien. Bisou, Mamie."]

var world: Node3D
var neck: Attention.Neck
## Où elle regarde en plus, pendant une cinématique (intro.gd).
var gaze := Vector3.ZERO
var _actor: Attention
var _needles: Array[Node3D] = []
var _clock := 0.0


func settle(w: Node3D) -> void:
	world = w
	name = "Mamie"
	var model: Node3D = MODEL.instantiate()
	add_child(model)
	model.scale = Vector3.ONE * SIZE
	model.position = Vector3(0, -SitPose.BASE * SIZE - 0.05, 0)
	Toon.apply(model)
	Toon.as_character(model)
	Toon.outline(model)
	SitPose.freeze(model, true)
	SitPose.apply(model, true)
	var arms := preload("res://scripts/player.gd").ArmsOut.new()
	model.find_children("*", "Skeleton3D", true, false)[0].add_child(arms)
	arms.wanted = 1.0
	neck = Attention.neck(model)
	_knit()
	_actor = Attention.give(self, w, 1.75, func(look: Vector3):
		# Même quand personne ne la regarde, elle surveille ses mailles.
		look += gaze
		neck.pitch = look.x - (0.0 if _actor.talking else 0.16)
		neck.yaw = look.y
		neck.roll = look.z)


## Un bonnet à deux trous sur ses genoux, et deux aiguilles qui s'activent.
func _knit() -> void:
	Props.part(self, "ball", Vector3(0, 0.36, -0.72), Vector3(0.44, 0.3, 0.36), WOOL)
	Props.part(self, "ball", Vector3(0, 0.27, -0.72), Vector3(0.48, 0.14, 0.4), WOOL.lightened(0.3))
	for s: float in [-1.0, 1.0]:
		Props.part(self, "drum", Vector3(0.11 * s, 0.49, -0.72), Vector3(0.11, 0.04, 0.11), Color("8d4a63"))
		var pivot := Node3D.new()
		add_child(pivot)
		pivot.position = Vector3(0.24 * s, 0.42, -0.62)
		pivot.rotation = Vector3(-0.5, 0, 0.75 * s)
		Props.part(pivot, "drum", Vector3(0, 0.2, 0), Vector3(0.035, 0.55, 0.035), Color("f3e6c8"))
		Props.part(pivot, "ball", Vector3(0, -0.08, 0), Vector3.ONE * 0.07, Color("c65a3c"))
		_needles.append(pivot)


func _process(delta: float) -> void:
	_clock += delta * (1.0 if Game.motion else 0.0)
	for i in 2:
		var s := 1.0 if i else -1.0
		_needles[i].rotation.z = s * (0.75 + 0.10 * sin(_clock * 9.0 + PI * i))
		_needles[i].rotation.x = -0.5 + 0.08 * sin(_clock * 9.0 + 1.5 * i)


# --- Conversation -----------------------------------------------------------------

## Ce qu'elle dit en levant le nez de son tricot : cela suit l'aventure.
static func hello() -> String:
	if Game.ending_seen:
		return "J'ai rêvé d'un bus dans un sapin… Reste un peu près du feu, mon lapinou."
	if Game.gps:
		return "Tu as les oreilles toutes froides. Qu'est-ce que tu es allé chercher, dis ?"
	if Game.dex_complete():
		return "Plein ? Déjà ? Mais… rien ne presse, mon lapinou. Rien du tout."
	if Game.unlocked.has(true):
		return "%d poisson%s dans ton carnet ! Ton père aurait été fier." % [Game.unlocked.count(true), "s" if Game.unlocked.count(true) > 1 else ""]
	return "Ah, mon lapinou ! Viens là que je te mesure les oreilles."


## Une longue conversation. Rend vrai si elle doit raconter l'enfance (intro.gd).
func talk_to() -> bool:
	_actor.converse()
	await Dialogue.say(TITLE, [hello()], PITCH)
	var asked := -1
	while true:
		asked = await Dialogue.ask(TITLE, "Qu'est-ce qui te trotte entre les oreilles ?", QUESTIONS, PITCH)
		if asked == 0:
			await _dodge()
		elif asked == 1:
			await Dialogue.say(TITLE, [
				"On l'a laissé devant la porte, la nuit de votre naissance. Un monsieur… de passage.",
				"Remplis-le si ça t'amuse. Mais ce qu'il promet à la première page, tu oublies. J'ai renversé du thé dessus. Sans faire exprès."], PITCH)
		else:
			break
	if asked != 2:
		await Dialogue.say(TITLE, ["File, va. Et mange ta soupe avant qu'elle ne devienne un gâteau."], PITCH)
	_actor.release()
	return asked == 2


## Les parents : plus on en sait, moins elle ment bien.
func _dodge() -> void:
	if Game.gps:
		await Dialogue.say(TITLE, [
			"En voy… Où as-tu trouvé cet appareil ?",
			"Le Terminus, c'est un arrêt comme les autres. Avec des courants d'air. On n'y va pas, voilà tout."], PITCH)
		await Dialogue.say("Le tricot", ["Elle vient de perdre onze mailles."], 0.8)
		return
	await Dialogue.say(TITLE, [
		"En voyage, mon lapinou. Un très, très long voyage.",
		"Ils écriront. La poste est lente, par ici."], PITCH)
	await Dialogue.say("Le coussin", ["Un coin de vieille photo en dépasse : le casino. Quelqu'un y a rayé la porte, très fort."], 0.8)
