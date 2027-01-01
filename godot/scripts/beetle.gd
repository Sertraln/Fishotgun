class_name Beetle
extends Scarab
## Scarabert, le scarabée explorateur, sur la rive sud de la Grande Friture, près du pont.
## Il veut savoir ce qui ronfle dans le volcan. Contre des poissons, il rend les trois morceaux dont Scarabraise fait la
## pioche volcanique ; puis, contre le cœlacanthe, il réveille le gué du volcan.
## L'avancement est dans Game.quest et Game.given ; modèles : tools/scarabee.py.

const SPOT := Volcano.BEETLE
const TITLE := "Scarabert"
## Le bleu de sa carapace, éclairci pour se lire sur le papier.
const TINT := Color("8fa2ff")
const LOOK := preload("res://assets/models/scarabee.glb")
const PICKAXE := preload("res://assets/models/pioche_volcanique.glb")
## Les trois morceaux de la pioche, dans l'ordre des étapes 1 à 3 (quetes.txt).
const PIECES := ["objet.ecailles_roc", "objet.coeur_lave", "objet.cuir_murene"]


func plant(w: Node3D) -> void:
	name = "Beetle"
	title = TITLE
	pitch = 0.7
	settle(w, LOOK, SPOT, PI, 3.0)


static func pickaxe(inked := true) -> Node3D:
	var made := PICKAXE.instantiate() as Node3D
	Toon.apply(made)
	if inked:
		Toon.outline(made)
		return made
	for mi: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
		_plain(mi)
	made.rotation.z = -0.6
	return made


## En vignette, le contour mangerait tout. Il est porté par la matière commune : on en prend une copie.
static func _plain(mi: MeshInstance3D) -> void:
	for s in mi.mesh.get_surface_count():
		var plain := mi.get_active_material(s).duplicate()
		plain.next_pass = null
		mi.set_surface_override_material(s, plain)


## Sa tête seule, pour les parchemins de quête.
static func head(root: Node3D) -> void:
	portrait(root, LOOK)


## « 2 Poissons-pierre et 1 Koï Magma ».
static func wish(left: Dictionary) -> String:
	var parts: PackedStringArray = []
	for id: String in left:
		var fish: String = FishDB.get_fish(FishDB.index_of(id)).name
		if left[id] > 1:
			fish = fish.replace("Poisson-", "Poissons-")
		parts.append("%d %s" % [left[id], fish])
	return " et ".join(parts)


## Il va remettre un morceau, ou réveiller les pierres.
func _grand() -> bool:
	return not Game.quest_slots().is_empty()


func _chat() -> void:
	match Game.quest:
		0: await _meet()
		Game.AT_FORGE: await _say(Textes.lines("scarabert.va_a_la_forge"))
		Game.QUEST_DONE: await _say(_farewell())
		_: await _collect()


## Le gué est là : il ne reste que ce qui ronfle au bout.
func _farewell() -> PackedStringArray:
	if int(Game.bosses.get("croque_magma", 0)) == 2:
		return Textes.lines("scarabert.boss_battu")
	return Textes.lines("scarabert.apres_le_gue")


func _meet() -> void:
	await _say(Textes.lines("scarabert.rencontre", {"poissons": wish(Game.wanted(1))}))
	if await _ask(Textes.question("scarabert.marche"), Textes.answers("scarabert.marche")) != 0:
		return
	Game.quest = 1
	Game.save()
	await _say(Textes.lines("scarabert.marche_conclu"))


func _collect() -> void:
	var slots := Game.quest_slots()
	if slots.is_empty():
		await _say(_reminder())
		return
	var offer := {}
	for i in slots:
		offer[Game.bag[i].id] = offer.get(Game.bag[i].id, 0) + 1
	if await _ask(Textes.question("scarabert.dans_ton_sac", {"poissons": wish(offer)}), Textes.answers("scarabert.dans_ton_sac", {"poissons": wish(offer)})) != 0:
		return
	var step := Game.quest
	var last := step == Game.QUEST_DONE - 1
	var ford: Ford = world.get_node("Ford")
	ford.waiting = last
	var complete := Game.hand_over()
	Music.sfx("coins")
	if not complete:
		ford.waiting = false
		await _say(Textes.lines("scarabert.il_manque", {"poissons": wish(Game.quest_left())}))
	elif last:
		await _wake(ford)
	else:
		await _reward(step)


func _reminder() -> PackedStringArray:
	var missing := wish(Game.quest_left())
	match Game.quest:
		1: return Textes.lines("scarabert.rappel_fer", {"poissons": missing})
		2: return Textes.lines("scarabert.rappel_feu", {"poissons": missing})
		3: return Textes.lines("scarabert.rappel_manche", {"poissons": missing})
	return [Textes.one("scarabert.coelacanthe"), Textes.one("scarabert.grotte_ouverte" if Game.cave_open else "scarabert.grotte_bouchee")]


## Il garde le poisson, et rend le morceau qui sert à la pioche.
func _reward(step: int) -> void:
	await _say([Textes.one("scarabert.merci", {}, step - 1)])
	await _hand(PIECES[step - 1], Tresors.build(PIECES[step - 1].trim_prefix("objet.")))
	match step:
		1: await _say(Textes.lines("scarabert.apres_le_fer", {"poissons": wish(Game.wanted(2))}))
		2: await _say(Textes.lines("scarabert.apres_le_feu", {"poissons": wish(Game.wanted(3))}))
		3: await _say(Textes.lines("scarabert.apres_le_manche"))


func _wake(ford: Ford) -> void:
	await _say(Textes.lines("scarabert.le_reveil"))
	_step_back()
	await _offer_back()
	await ford.awaken()
	world.player.set_controls_enabled(false)
	await _say(Textes.lines("scarabert.le_gue"))


## Le cœlacanthe retourne au lac, en cloche.
func _offer_back() -> void:
	var fish := FishSprite.make("coelacanthe_obsidienne", 1.8)
	world.add_child(fish)
	var from := global_position + Vector3.UP * 2.2
	var to := Vector3(SPOT.x + 9.0, Volcano.LEVEL, SPOT.y - 4.0)
	var arc := func(t: float):
		fish.global_position = from.lerp(to, t) + Vector3.UP * 3.4 * sin(t * PI)
		fish.rotation.z = -t * 5.0
	arc.call(0.0)
	Music.sfx("jump")
	await create_tween().tween_method(arc, 0.0, 1.0, 1.0).finished
	Splash.burst(world, to, 1.6)
	Music.sfx("splash")
	fish.queue_free()
	await get_tree().create_timer(0.5).timeout
