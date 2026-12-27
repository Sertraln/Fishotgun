class_name Beetle
extends Scarab
## Scarabert, le scarabée explorateur, sur la rive sud de la Grande Mâchoire, près du pont.
## Il veut savoir ce qui ronfle dans le volcan. Contre des poissons, il rend les trois morceaux dont Scarabraise fait la
## pioche volcanique ; puis, contre le cœlacanthe, il réveille le gué du volcan.
## L'avancement est dans Game.quest et Game.given ; modèles : tools/scarabee.py.

const SPOT := Volcano.BEETLE
const TITLE := "Scarabert"
## Le bleu de sa carapace, éclairci pour se lire sur le papier.
const TINT := Color("8fa2ff")
const LOOK := preload("res://assets/models/scarabee.glb")
const PICKAXE := preload("res://assets/models/pioche_volcanique.glb")
## Les trois morceaux de la pioche, dans l'ordre des étapes 1 à 3 : nom, et ce qu'on en dit.
const PIECES := [["Écailles de poisson roc", "Plus dures que la tête de celui qui les portait. Pour le fer."],
	["Cœur de lave", "Il bat encore. Doucement, mais il bat. Pour la chauffe."],
	["Cuir de murène", "Il sent le barbecue. Pour le manche."]]


func plant(w: Node3D) -> void:
	name = "Beetle"
	title = TITLE
	pitch = 0.7
	settle(w, LOOK, SPOT, PI, 2.85, [[Vector3(-0.225, 0.375, -0.5), 0.14, 0.42], [Vector3(0.225, 0.375, -0.5), 0.14, -0.42]], Color("5361a6"))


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


## Un morceau de la pioche, à construire sous « root » : 0 les écailles, 1 le cœur, 2 le cuir.
static func piece(root: Node3D, which: int) -> void:
	match which:
		0:
			for i in 7:
				var at := Vector3(0.34 * cos(i * TAU / 6.0), 0.34 * sin(i * TAU / 6.0), 0.02 * i) if i < 6 else Vector3(0, 0, 0.16)
				var scale_ := MeshInstance3D.new()
				scale_.mesh = Props.rock(i + 11)
				scale_.material_override = Props.stone([Color("8d8078"), Color("a99b8d"), Color("756a68")][i % 3])
				root.add_child(scale_)
				scale_.position = at
				scale_.scale = Vector3(0.27, 0.32, 0.09)
				scale_.rotation = Vector3(-0.35, 0, i * TAU / 6.0)
		1:
			for side: float in [-1.0, 1.0]:
				var lobe := Props.part(root, "ball", Vector3(0.17 * side, 0.12, 0), Vector3(0.46, 0.52, 0.42), Color("e2412a"))
				lobe.rotation.z = 0.5 * side
				Props.part(root, "ball", Vector3(0.20 * side, 0.20, 0.17), Vector3(0.13, 0.17, 0.10), Color("ffb14a"), true)
			var tip := Props.turned(root, [Vector2(0.0, -0.42), Vector2(0.17, -0.18), Vector2(0.29, 0.02), Vector2(0.27, 0.10)], Vector3.ZERO, Color("e2412a"))
			tip.scale.z = 0.72
			Props.root(root, [Vector3(0.02, 0.30, 0), Vector3(0.05, 0.46, 0), Vector3(0.18, 0.54, 0)], 0.13, 0.09, Color("4a2a33"))
			for vein: Array in [[Vector3(-0.05, 0.18, 0.19), Vector3(-0.09, -0.02, 0.21), Vector3(-0.01, -0.22, 0.13)], [Vector3(0.10, 0.05, 0.21), Vector3(0.06, -0.10, 0.18), Vector3(0.02, -0.28, 0.10)]]:
				Props.root(root, vein, 0.045, 0.02, Color("ffd257"))
		2:
			# Une lanière roulée sur elle-même, le bout qui dépasse.
			var curl := PackedVector3Array()
			for i in 22:
				var r := 0.10 + 0.0155 * i
				curl.append(Vector3(r * cos(i * 0.62), r * sin(i * 0.62), 0))
			curl.append(curl[-1] + Vector3(0.26, -0.14, 0))
			for z: float in [-0.12, 0.0, 0.12]:
				Props.root(root, PackedVector3Array(Array(curl).map(func(p): return p + Vector3(0, 0, z))), 0.10, 0.10, Color("b8432f") if z else Color("e0803a"))
	Toon.outline(root)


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
		Game.AT_FORGE: await _say(["Écailles, cœur, cuir : tu as tout ! File chez Scarabraise, à la forge du village. C'est le toit noir qui fume.",
			"Reviens me voir avec la pioche. Et tes sourcils, si possible."])
		Game.QUEST_DONE: await _say(_farewell())
		_: await _collect()


## Le gué est là : il ne reste que ce qui ronfle au bout.
func _farewell() -> PackedStringArray:
	if int(Game.bosses.get("croque_magma", 0)) == 2:
		return ["Le Croque-Magma, en personne… et c'est toi qui l'as pêché ! J'ai tout noté. J'ai un peu exagéré ma part.", "Quel silence, maintenant. J'avais pris l'habitude des ronflements."]
	return ["Les pierres tiennent bon ! Saute de l'une à l'autre, l'entrée du volcan est au bout.",
		"Les vieux du village appellent ce qui ronfle là-dedans le Croque-Magma. Il ne mâche pas, il croque. C'est dans le nom.",
		"Passe d'abord à la forge : une arme trempée dans la lave le chatouillera bien plus fort. Moi, je surveille d'ici. Quelqu'un doit bien prendre des notes."]


func _meet() -> void:
	await _say([
		"Halte-là, l'oreillard ! Scarabert, explorateur. Six pattes, zéro vertige.",
		"Tu entends ? Dans le volcan, quelque chose ronfle. De plus en plus fort. Et moi, je veux savoir quoi.",
		"Un gué de pierre mène là-bas, mais il dort sous le lac. Pour le réveiller, il me faut une pioche volcanique. Ça ne s'achète pas : ça se forge, avec trois morceaux de poisson.",
		"D'abord, le fer. Pêche-moi %s : leurs écailles sont plus dures que la pierre." % wish(Game.QUESTS[1])])
	if await _ask("Marché conclu ?", ["Marché conclu !", "Plus tard"]) != 0:
		return
	Game.quest = 1
	Game.save()
	await _say(["Parfait ! Tous les lacs d'ici en sont pleins. Si un caillou te regarde, c'est lui."])


func _collect() -> void:
	var slots := Game.quest_slots()
	if slots.is_empty():
		await _say(_reminder())
		return
	var offer := {}
	for i in slots:
		offer[Game.bag[i].id] = offer.get(Game.bag[i].id, 0) + 1
	if await _ask("Je vois %s dans ton sac… C'est pour moi ?" % wish(offer), ["Tiens, cadeau !", "Pas touche"]) != 0:
		return
	var step := Game.quest
	var last := step == Game.QUEST_DONE - 1
	var ford: Ford = world.get_node("Ford")
	ford.waiting = last
	var complete := Game.hand_over()
	Music.sfx("coins")
	if not complete:
		ford.waiting = false
		await _say(["Merci bien ! Il me manque encore %s." % wish(Game.quest_left())])
	elif last:
		await _wake(ford)
	else:
		await _reward(step)


func _reminder() -> PackedStringArray:
	var missing := wish(Game.quest_left())
	match Game.quest:
		1: return ["Il me manque encore %s. Si un caillou te regarde, c'est lui." % missing]
		2: return ["J'attends toujours %s. Cherche une lueur orange sous l'eau. Ou de la fumée. Ou les deux." % missing]
		3: return ["Il me faut encore %s. Suis l'odeur de barbecue." % missing]
	return ["Le Cœlacanthe d'Obsidienne ! Personne n'en a jamais ramené un. C'est le poisson impossible du volcan.",
		"Il dort dans l'étang de la Cœlacave. Tout engourdi, le pauvre : profites-en, il finira bien par mordre." if Game.cave_open \
		else "Il dort dans une grotte, tout au bout du chemin noir, au sud-ouest du lac. L'entrée est bouchée par des éboulis : ta pioche n'en fera qu'une bouchée."]


## Il garde le poisson, et rend le morceau qui sert à la pioche.
func _reward(step: int) -> void:
	await _say([["Quelles belles têtes de pioche ! Regarde comme on épluche ça : crac, crac."],
		["Une Koï Magma ! Elle sera mieux dans mon aquarium. Son cœur de rechange, lui, est pour toi. Si, si, elles en ont deux."],
		["Oh, qu'elle est piquante ! Je lui prends juste sa vieille peau : elle en change tous les étés."]][step - 1])
	await _hand(PIECES[step - 1][0], PIECES[step - 1][1], piece.bind(step - 1))
	match step:
		1: await _say(["Ça, c'est pour le fer. Maintenant, il faut de quoi le chauffer, et pas avec des allumettes.", "Rapporte-moi %s. Son cœur brûle depuis sa naissance." % wish(Game.QUESTS[2])])
		2: await _say(["Range-le vite, il me fait fondre les gants. Reste le manche : du bois brûlerait. Il faut du cuir qui a l'habitude.", "%s, s'il te plaît. Sans moutarde." % wish(Game.QUESTS[3])])
		3: await _say(["Tu as tout : les écailles, le cœur, le cuir. La suite, ce n'est plus mon métier.",
			"Va voir Scarabraise, à la forge du village. Il ne dit pas bonjour, il dit « hmpf ». C'est pareil."])


func _wake(ford: Ford) -> void:
	await _say([
		"Le Cœlacanthe d'Obsidienne… Soixante millions d'années, et pas une ride !",
		"Les anciens le rendaient au lac pour réveiller les pierres. Recule un peu, et accroche-toi à tes oreilles."])
	_step_back()
	await _offer_back()
	await ford.awaken()
	world.player.set_controls_enabled(false)
	await _say(["Ha ! Voilà ton chemin. Saute bien au milieu, et ne regarde pas l'eau : elle, elle te regarde.",
		"Au bout, il y a une entrée. Et dans l'entrée, ce qui ronfle. Les vieux l'appellent le Croque-Magma.",
		"Un conseil : avant d'y aller, fais tremper ton arme dans la lave, chez Scarabraise. Contre lui, ça change tout."])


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
