extends "res://tests/quest_run.gd"
## godot --headless --script res://tests/volcano_run.gd
## Le plateau du volcan : accueil au village, trempe de feu, geysers, les cinq œufs pris par le vrai lapin, au clavier, et
## leur éclosion ; et ce que deviennent les vieilles sauvegardes de la quête.


## Ce geyser-là crache dans une demi-seconde.
func blow(spring) -> void:
	spring.offset += spring.REST + spring.GRUMBLE - 0.5 - spring._phase


func still(what: String) -> void:
	await until(func(): return w.player.is_on_floor() and not w.player._in_water, 25.0, what)


## L'œuf est à portée d'où il est, et se prend.
func take(id: String) -> void:
	var egg = w.get_node("Phoenix/Oeuf_" + id)
	assert(w._current_interactable() == egg, "%s : lapin en %s, œuf en %s" % [id, w.player.global_position, egg.global_position])
	key("interact")
	await until(func():
		# « Tu obtiens… » attend le joueur.
		if root.get_node("Dialogue").active:
			key("interact")
		return game.eggs.has(id) and w.player.controls_enabled and not w.travelling, 12.0, "œuf " + id)


## Les anciennes étapes : 0 rien, 1 deux pierres et une koï, 2 pioche en main, 3 fini.
func old_saves() -> void:
	game.save()
	for was: Array in [[0, {}, 0], [1, {}, 1], [1, {"poisson_pierre": 1}, 1], [1, {"poisson_pierre": 2}, 2], [1, {"poisson_pierre": 2, "koi_magma": 1}, 3], [2, {}, 5], [3, {}, 6]]:
		var old := ConfigFile.new()
		old.load(game.profile)
		old.set_value("village", "quest", was[0])
		old.set_value("village", "given", was[1])
		old.set_value("village", "tale", null)
		old.save(game.profile)
		game.load_profile()
		assert(game.quest == was[2] and game.has_pickaxe() == (was[0] >= 2), "ancienne étape %d %s : %d" % [was[0], was[1], game.quest])
	game.quest = 0
	game.given = {}
	print("Vieilles sauvegardes OK")


func village() -> void:
	# Il répond à toutes les questions, et ne se présente qu'une fois.
	await put(62.9, 83.7)
	assert(not game.greeted)
	await chat([0, 1, 2, 3, 4, 5], "Scarabienvenue")
	assert(game.greeted)
	# La trempe : pas sans argent, puis cinq prises, et pas deux fois.
	assert(await hop([Vector3(66, 0, 90), smithy()], false) == 1.0)
	game.scales = game.FLAME_PRICE - 1
	await chat([0, 3], "Scarabraise")
	assert(game.flame == 0 and game.scales == game.FLAME_PRICE - 1)
	game.scales = game.FLAME_PRICE + 500
	await chat([0, 0, 3], "Scarabraise")
	assert(game.flame == game.FLAME_USES and game.scales == 500)
	game.save()
	game.load_profile()
	assert(game.flame == game.FLAME_USES)
	for i in 7:
		game.cool_down()
	assert(game.flame == 0)
	await put(63.8, 98.0)
	await chat([1], "Scarabosse")
	assert(game.brood == 0)
	await chat([0], "Scarabosse")
	assert(game.brood == 1)
	print("Village et trempe OK")


func springs() -> void:
	for i in Volcano.GEYSERS.size() - 1:
		var spring = w.get_node("Geyser%d" % i)
		await put(spring.global_position.x, spring.global_position.z)
		assert(w.player.is_on_floor() or w.player.spout, "geyser %d : %s" % [i, w.player.global_position - spring.global_position])
		if w.player.spout == null:
			blow(spring)
		await until(func(): return w.player.spout == spring, 4.0, "geyser %d" % i)
		var top := 0.0
		while w.player.spout:
			top = maxf(top, w.player.global_position.y - spring.global_position.y)
			await physics_frame
		assert(top > spring.HIGH - 1.0 and w.player.gliding, "%.1f m" % top)
		await still("retombée du geyser %d" % i)
		await until(func(): return not w.player.gliding and w.player.controls_enabled, 1.0, "patounes au sol")
	# Entré quand le jet retombe déjà, il monte quand même jusqu'en haut.
	var late = w.get_node("Geyser0")
	await put(late.global_position.x + 6.0, late.global_position.z)
	late.offset += late.CYCLE - 0.4 - late._phase
	await physics_frame
	w.player.global_position = late.global_position + Vector3.UP * 0.3
	await until(func(): return w.player.global_position.y > late.global_position.y + 6.0, 4.0, "entrée tardive")
	await still("retombée de l'entrée tardive")
	print("Geysers OK")


func eggs() -> void:
	game.brood = 1
	# La forge : le lit de charbon se longe par l'extérieur.
	var forge = w.get_node("ScarabTown/Forge")
	await put(forge.to_global(Vector3(4.2, 0, 1.6)).x, forge.to_global(Vector3(4.2, 0, 1.6)).z)
	await take("forge")
	# L'arbre : sept champignons, puis le nid.
	var tree: Node3D = w.get_node("Phoenix/BigTree")
	var stops: Array = [tree.to_global(Vector3(4.6, 0, 0).rotated(Vector3.UP, -1.2))]
	for i: int in w.get_node("Phoenix").SHELVES:
		stops.append(tree.to_global(Vector3(1.95, 0, 0).rotated(Vector3.UP, i * 1.12 - 1.2)))
	stops.append(tree.global_position)
	assert(await hop(stops, true, 0.5) == 1.0 and w.player.global_position.y > tree.global_position.y + w.get_node("Phoenix").CROWN - 0.2, "arbre : %s" % (w.player.global_position - tree.global_position))
	await take("arbre")
	# Le Bain-Marie : les pierres, puis de bassin en bassin jusqu'à celui où l'œuf flotte.
	assert(await hop([Vector3(136.6, 0, 38.6), Vector3(136.4, 0, 34.6), Vector3(134.9, 0, 31.5), Vector3(136, 0, 28.1), Vector3(138.6, 0, 24.9),
		Vector3(133.7, 0, 23.3), Vector3(136.9, 0, 21.6)], true) == 1.0, "bain : %s" % w.player.global_position)
	await take("ilot")
	# Le geyser qui couve : on descend dedans, et sitôt l'œuf pris il se rattrape.
	var pit := Volcano.DEAD
	assert(await hop([Vector3(pit.x, 0, pit.y + 9.0), Vector3(pit.x, 0, pit.y)], true) == 1.0, "geyser éteint")
	await take("geyser")
	await until(func(): return w.player.spout != null, 6.0, "réveil du geyser")
	await still("sortie du geyser")
	# La Théière : tout là-haut, puis on saute, et on plane jusqu'au sol.
	var pot = w.get_node("Geyser%d" % (Volcano.GEYSERS.size() - 1))
	var isle: Node3D = w.get_node("CloudIsle")
	assert(await hop([Vector3(pot.global_position.x, 0, pot.global_position.z + 8.0), pot.global_position], true) == 1.0, "Théière")
	blow(pot)
	await until(func(): return w.player.spout == pot, 4.0, "Théière")
	await until(func(): return w.player.spout == null, 12.0, "vol jusqu'au nuage")
	await still("nuage")
	assert(absf(w.player.global_position.y - isle.global_position.y) < 0.6, str(w.player.global_position - isle.global_position))
	w.player.global_position = isle.global_position + Vector3(0.9, 0.2, 2.6)
	for i in 20:
		await physics_frame
	await take("nuage")
	w.player.global_position = isle.global_position + Vector3(0, 0.2, isle.WIDE + 2.0)
	await until(func(): return w.player.gliding, 5.0, "vol plané")
	await until(func(): return w.player.is_on_floor() or w.player._in_water, 25.0, "retour au sol")
	await until(func(): return w.player.controls_enabled and w.player.global_position.y > Volcano.LEVEL - 0.5 and w.player.global_position.y < isle.global_position.y - 10.0, 8.0, "retour au sol")
	assert(game.eggs.size() == w.get_node("Phoenix").LIST.size())
	print("Les cinq œufs OK")
	await put(63.8, 98.0)
	game.load_profile()
	assert(game.eggs.size() == w.get_node("Phoenix").LIST.size() and game.brood == 1)
	await chat([0], "Scarabosse")
	assert(game.brood == 2 and w.player.camera.current and w.hud.visible)
	game.load_profile()
	assert(game.brood == 2)
	print("Éclosion OK")


func run() -> void:
	await enter()
	old_saves()
	Engine.time_scale = 4.0
	if not OS.get_cmdline_user_args().has("oeufs"):
		await village()
	Engine.time_scale = 1.0
	if OS.get_cmdline_user_args().has("oeufs"):
		await eggs()
	else:
		await springs()
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(game.profile + suffix)
	print("VOLCANO RUN OK")
	root.get_node("Music").quit_game()
