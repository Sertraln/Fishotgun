class_name Scarabienvenue
extends Scarab
## Scarabienvenue, l'accueil de Scarabourg à lui tout seul : il attend au bord de la route, juste après l'arrêt du volcan,
## et il a réponse à tout. La première fois, c'est lui qui vient parler (world.gd, après la découverte de l'arrêt).

const TITLE := "Scarabienvenue"
const LOOK := preload("res://assets/models/scarabienvenue.glb")
## Au bord de la route, entre l'arche et la place ; et ce qu'il regarde : ceux qui arrivent.
const SPOT := Vector2(62.2, 85.6)
const FACING := Vector2(64.2, 80.0)

const TOPICS := ["C'est quoi, ce village ?", "Il y a une forge ?", "D'où vient toute cette vapeur ?", "Des œufs de phénix ?", "Et le volcan ?", "Rien, merci !"]


func plant(w: Node3D) -> void:
	name = "Scarabienvenue"
	title = TITLE
	pitch = 1.25
	settle(w, LOOK, SPOT, ScarabTown.toward(SPOT, FACING), 2.9, [[Vector3(-0.215, 0.385, -0.465), 0.15, 0.35], [Vector3(0.215, 0.385, -0.465), 0.15, -0.35]], Color("2c6a73"))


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
		await _say([
			"Bienvenue, bienvenue, BIENVENUE à Scarabourg ! Moi, c'est Scarabienvenue. Oui, c'est mon vrai nom. Oui, mes parents avaient un plan.",
			"Ici vivent les scarabées : trois lacs qui bouillent, une forge, et personne n'est jamais reparti. Enfin si, une. Mais vers le haut.",
			"Les questions, c'est ici. C'est gratuit, et j'en rêve la nuit."])
		Game.greeted = true
		Game.save()
	else:
		await _say([["Re-bienvenue ! Ça marche aussi la deuxième fois.", "Ah, te revoilà ! Le village n'a pas bougé. Le sol, un peu.", "Une question ? Dis oui. S'il te plaît."].pick_random()])
	while true:
		var asked := await _ask("Qu'est-ce que tu veux savoir ?", TOPICS)
		if asked < 0 or asked == TOPICS.size() - 1:
			await _say(["Bonne visite ! Et si le sol gronde, regarde sous tes pattes."])
			return
		await _say(_answer(asked))


func _answer(which: int) -> PackedStringArray:
	match which:
		0: return ["Scarabourg ! Trente-deux habitants, quatre maisons. On dort en pile.",
			"La Grande Mâchoire, c'est le lac du volcan. Au nord, tu as le Bain-Marie, dans son creux, et la Cocotte, tout là-haut. On pêche dans les trois.",
			"Et au bord de l'eau, près du pont, il y a Scarabert. Il se dit explorateur. Il a surtout besoin d'aide."]
		1: return ["Et comment ! C'est le toit noir, au bout de la place. Scarabraise tape sur tout ce qui rougeoie.",
			"Il trempe les armes dans la lave : pendant cinq prises, elles cognent une fois et demie plus fort.",
			"Et si on lui apporte les bons morceaux, il forge des outils qui ne se vendent nulle part. Des pioches, par exemple."]
		2: return ["Les geysers ! Il y en a plein au nord. Tu te mets dessus, tu attends que ça gronde, et hop ! L'eau te porte. Tout le monde crie, c'est normal.",
			"En retombant, écarte bien les oreilles : ça plane.",
			"Le plus gros, c'est la Théière, tout au nord, derrière la Cocotte. Ma cousine est montée dessus un mardi. Depuis, elle nous écrit… des nuages."]
		3: return ["Oh là. Ça, c'est le rayon de Scarabosse, le vieux qui vit dans la coquille d'œuf, là-bas. Tout le village le dit fou.",
			"Il cherche cinq œufs de phénix depuis cinquante ans. Va le voir, il sera ravi. Mais ne touche pas à sa barbe : quelqu'un y habite."]
	return ["Le volcan ? Il ronfle. Avant, il ronflait doucement. Maintenant, mes assiettes tombent.",
		"Personne n'y est jamais entré, l'eau est trop chaude. Scarabert dit qu'il connaît un chemin. Mais Scarabert dit beaucoup de choses."]
