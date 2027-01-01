extends SceneTree
## Le multi en ligne, à deux jeux sur la même machine : le premier lance le second, qui le rejoint avec son code.
## godot --headless --path . --script tests/net_run.gd

## Avec « -- reprise », P1 a déjà une belle avance et P2 une place vide ; sinon, l'histoire commence.
var reprise := "reprise" in OS.get_cmdline_user_args()
var NOTE := "user://net_run_code%s.txt" % ("_reprise" if reprise else "")

var net
var game
var me := "P2" if "invite" in OS.get_cmdline_user_args() else "P1"


func _initialize() -> void:
	# Une condition fausse n'arrête que sa fonction : sans cette limite, l'attente durerait toujours.
	create_timer(130.0).timeout.connect(func():
		check(false, "trop long")
		quit(1))
	run.call_deferred()


func until(done: Callable, limit: float, what: String) -> void:
	var end := Time.get_ticks_msec() + int(limit * 1000)
	while not done.call():
		assert(Time.get_ticks_msec() < end, "%s : %s, trop long" % [me, what])
		await process_frame


func check(ok: bool, what: String) -> void:
	if not ok:
		printerr("SCRIPT ERROR ", me, " : ", what)
		if me == "P2":
			FileAccess.open(NOTE, FileAccess.WRITE).store_string(what)
		quit(1)


func press(talk) -> void:
	var tap := InputEventAction.new()
	tap.action = "interact"
	tap.pressed = true
	talk._input(tap)


func codes() -> void:
	for address in ["192.168.1.24", "10.0.0.7", "255.255.255.255", "82.64.3.201", "0.0.0.0"]:
		for door in [0, 24816, 65535]:
			for kind in 2:
				var made: String = net.encode(address, door, kind)
				check(made.length() == 13 and net.decode(made) == [address, door, kind], "le code %s" % made)
				check(net.decode(" " + made.to_lower().replace("0", "o").replace("-", " ")) == [address, door, kind], "le code mal tapé")
	var wrong := 0
	var good: String = net.encode("192.168.1.24", 24817)
	for letter in net.LETTERS:
		if letter != good[0] and net.decode(letter + good.substr(1)).is_empty():
			wrong += 1
	check(wrong == 31, "les fautes de frappe se voient (%d)" % wrong)
	check(net.decode("").is_empty() and net.decode("ABC").is_empty(), "un code trop court")
	# La réponse d'un serveur STUN, écrite à la main : 82.64.3.201, porte 24816.
	var ask: PackedByteArray = net.stun_request()
	var said := PackedByteArray([1, 1, 0, 12]) + ask.slice(4) + PackedByteArray([0, 0x20, 0, 8, 0, 1, 0x60 ^ 0x21, 0xf0 ^ 0x12, 82 ^ 0x21, 64 ^ 0x12, 3 ^ 0xa4, 201 ^ 0x42])
	check(net.read_stun(said, ask) == ["82.64.3.201", 24816], "la réponse STUN")
	check(net.read_stun(said.slice(0, 26), ask).is_empty() and net.read_stun(said, net.stun_request()).is_empty(), "une réponse coupée, ou à quelqu'un d'autre")
	check(net._clean({"name": 3, "hero": 99, "ready": "oui", "peer": 5}) == {"hero": 3}, "ce qui vient d'ailleurs est trié")


## Avant de se connecter : ce que chacun a dans sa propre partie.
func prepare() -> void:
	if me == "P2" and not reprise:
		game.scales = 777
		game.arms = {"lance": 1, "fusil": 2}
		game.weapon = "fusil"
		game.zones = {"glace": true}
		game.hero = "civet"
		game.tutorial_done = true
		game.catches = 3
		game.add_fish(5, 0, 40)
	elif me == "P1" and reprise:
		game.scales = 5000
		game.arms = {"lance": 5, "pistolet": 2}
		game.weapon = "pistolet"
		game.zones = {"volcan": true}
		game.stops = {"boutique": true, "volcan": true}
		game.tutorial_done = true
		game.fishing_taught = true
		game.shop_gift = true
		game.catches = 12
		game.luck = 2
		game.unlocked[0] = true
	game.save()


## Ce que l'un gagne, vend ou améliore est à l'autre ; les sacs restent à chacun.
func share_all() -> void:
	var fishes = root.get_node("FishDB")
	if me == "P1":
		game.zones["volcan"] = true
		game.scales = 1000
		game.add_fish(1, 0, 30)
		await until(func(): return game.unlocked[2], 10.0, "la prise de P2 au Fishodex")
		check(game.bag.size() == 1 and game.fresh.has(fishes.get_fish(2).id), "les sacs restent à chacun")
		await until(func(): return game.arms.lance == 2, 10.0, "l'amélioration de P2")
		check(game.scales == 1000 + int(FileAccess.get_file_as_string(NOTE + ".p2")), "la même bourse")
		game.bag.clear()
		net.tell({"ready": false})
	else:
		await until(func(): return game.zone_open(1) and game.scales == 1000 and game.unlocked[1], 10.0, "l'avancée de P1")
		check(game.bag.is_empty(), "le poisson de P1 est à P1")
		game.add_fish(2, 0, 30)
		game.add_fish(2, 0, 30)
		var worth: int = game.price(game.bag[0])
		game.sell(0)
		var due: int = load("res://scripts/weapons.gd").cost("lance")
		game.upgrade("lance")
		FileAccess.open(NOTE + ".p2", FileAccess.WRITE).store_string(str(worth - due))
		check(game.scales == 1000 + worth - due and is_equal_approx(game.share(), 0.6), "la vente de P2")


## P2 n'a jamais joué, P1 est loin : pas d'histoire à revivre, il arrive avec un lapin libre dans le village de P1.
func resume(menu, guest: int) -> void:
	check(net.team.all(func(one): return one.chosen), "pas de panier")
	if me == "P2":
		var was: int = net.team[1].hero
		menu.saves._sheet.get_node_or_null("Lancer")
		menu.saves.find_child("Autre", true, false).pressed.emit()
		await until(func(): return net.team[1].hero != was and net.team[1].hero != net.team[0].hero, 10.0, "un autre lapin")
		net.tell({"ready": true})
	else:
		await until(func(): return net.team[1].ready, 20.0, "P2 a choisi")
		menu.saves._sheet.get_node("Lancer").pressed.emit()
	await until(func(): return current_scene and current_scene.get("active") and not root.get_node("Transition").busy, 45.0, "la partie reprend")
	var w = current_scene.world
	check(not w.has_node("Intro") and not w.interior, "droit au village")
	check(game.zone_open(1) and not game.zone_open(2) and game.arms == {"lance": 5, "pistolet": 2} and game.scales >= 5000 and game.luck == 2 and game.unlocked.count(true) == 1, "l'avancée de P1")
	check(game.weapon == ("pistolet" if me == "P1" else "lance") and game.bag.is_empty(), "chacun ses affaires")
	await until(func(): return w.pals.all.size() == 1 and w.pals.all[0].visible, 30.0, "on se voit")
	# Les deux dépensent et gagnent au même instant : les comptes tombent juste chez tous.
	net.tell({"ready": false} if me == "P2" else {"name": "Hôte"})
	for i in 40:
		game.scales += 7 if me == "P1" else -3
		await process_frame
	var late := Time.get_ticks_msec() + 10000
	while game.scales != 5160 and Time.get_ticks_msec() < late:
		await process_frame
	check(game.scales == 5160, "le même compte : %d" % game.scales)
	# Un message de travers ne casse rien.
	var before: Dictionary = game.common()
	load("res://scripts/common.gd").merge(before, {"scales": "beaucoup", "arms": {"bazooka": 3, "lance": 99}, "luck": 50, "profile": "x", "unlocked": {"licorne": true}, "stops": [1]})
	check(before.scales == game.scales and before.arms == {"lance": 7, "pistolet": 2} and before.luck == 5 and not before.has("profile") and before.unlocked.size() == 1 and before.stops is Dictionary, "un message de travers")
	if me == "P1":
		await create_timer(1.0).timeout
		await root.get_node("Transition").to_menu()
		check(game.scales == 5160 and not net.on(), "P1 garde tout")
		await until(func(): return not OS.is_process_running(guest), 60.0, "P2 fermé")
		check(FileAccess.get_file_as_string(NOTE) == "P2 OK", "P2 est allé au bout : " + FileAccess.get_file_as_string(NOTE))
		DirAccess.remove_absolute(NOTE)
	else:
		# P1 s'en va : on est ramené chez soi, où l'histoire n'a toujours pas commencé.
		await until(func(): return not net.on(), 20.0, "le départ de P1")
		check(game.guest, "pas encore rentré")
		await until(func(): return not game.guest and current_scene and not current_scene.get("active") and not root.get_node("Transition").busy, 45.0, "le retour chez soi")
		check(not game.started() and game.peek(0).is_empty() and game.scales == 100 and game.zones.is_empty(), "sa place est toujours libre")
		FileAccess.open(NOTE, FileAccess.WRITE).store_string("P2 OK")
	for end in ["", ".bak"]:
		DirAccess.remove_absolute(game.profile + end)
	print(me, " NET RUN OK")
	quit()


func run() -> void:
	net = root.get_node("Net")
	game = root.get_node("Game")
	await process_frame
	net.ask_box = false
	game.profile = "user://net_run_%s_%d.cfg" % [me, Time.get_ticks_usec()]
	game.load_profile()
	game.pseudo = "Hôte" if me == "P1" else "Invité"
	prepare()
	# Sans « reprise », P1 commence son histoire : tous deux se retrouvent devant le panier, même P2 qui a déjà joué chez lui.
	change_scene_to_file("res://scenes/main_menu.tscn")
	await until(func(): return current_scene and current_scene.ready_to_play and not root.get_node("Transition").busy, 60.0, "l'accueil")
	var menu = current_scene
	menu._show_menu(true)
	menu.play.pressed.emit()
	menu.saves._pick(0)
	menu.saves._sheet.get_node("EnLigne").pressed.emit()
	var guest := -1
	if me == "P1":
		codes()
		menu.saves._sheet.get_node("Creer").pressed.emit()
		await until(func(): return net.on(), 5.0, "la partie s'ouvre")
		check(net.hosting() and net.team.size() == 1 and net.code.length() == 13, "la partie est ouverte")
		var note := FileAccess.open(NOTE, FileAccess.WRITE)
		note.store_string(net.code)
		note.close()
		guest = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "tests/net_run.gd", "--", "invite"] + (["reprise"] if reprise else []))
	else:
		# Un mauvais code le dit, et on peut recommencer.
		menu.saves._typed.text = "ABCD-1234-ABC"
		menu.saves._join()
		await process_frame
		check(menu.saves._said.text != "" and not net.on(), "un mauvais code est refusé")
		menu.saves._typed.text = FileAccess.get_file_as_string(NOTE)
		menu.saves._join()
	await until(func(): return net.team.size() == 2, 60.0, "la salle d'attente")
	check(net.seat() == (0 if me == "P1" else 1) and net.team[0].name == "Hôte" and net.team[1].name == "Invité", "chacun à sa place")
	# Sur une machine chargée, P2 apprend d'un coup qui est là et que P1 a lancé : son bouton est alors « Entrer ».
	check(menu.saves._sheet.has_node("Lancer") == (me == "P1" or net.playing), "seul P1 lance")
	check(net.team[0].hero != net.team[1].hero, "deux lapins différents au départ")
	if reprise:
		await resume(menu, guest)
		return
	if me == "P1":
		menu.saves._sheet.get_node("Lancer").pressed.emit()
	# Chez P2, le village se reconstruit tel qu'il est chez P1.
	await until(func(): return current_scene and current_scene.get("active") and current_scene.world.has_node("Intro") and not root.get_node("Transition").busy, 45.0, "la partie commence")
	var w = current_scene.world
	check(game.guest == (me == "P2") and game.scales == 100 and game.arms.is_empty() and not game.zone_open(1), "la partie de P1, pas la sienne")
	check(w.has_node("Intro") and w.pals.all.size() == 1, "l'histoire commence, et l'autre est connu")
	check(net.scene == "intro" and net.watchers().size() == 2 and net.leading() == (me == "P1"), "la même histoire, menée par P1")
	# P2 a beau appuyer, sa page ne tourne qu'avec celle de P1.
	var talk = root.get_node("Dialogue")
	await until(func(): return talk.active, 30.0, "la première page")
	var first: int = talk._page
	check(first == 0, "tous à la première page")
	if me == "P2":
		for i in 6:
			press(talk)
			await process_frame
		check(talk.active and talk._page == first, "P2 n'avance pas seul")
		net.tell({"ready": true})
		await until(func(): return net.passed >= first, 15.0, "la page de P1")
		await process_frame
		await process_frame
		check(not talk.active or talk._page > first, "P2 suit")
	else:
		await until(func(): return net.team[1].ready, 15.0, "P2 a essayé")
		press(talk)
		await process_frame
		press(talk)
		check(not talk.active or talk._page > first, "P1 avance")
		await create_timer(1.0).timeout
		# Droit au choix du lapin, pour les deux.
		net.cut_short()
	var screen := func() -> Node: return w.get_node("Intro").ui.find_children("*", "HeroPick", true, false).pop_back()
	await until(func(): return screen.call() != null, 15.0, "le panier")
	var pick = screen.call()
	if me == "P2":
		# Il hésite sur le lapin de P1, puis en prend un autre.
		net.tell({"ready": false})
		pick._take(1, 0)
		pick._launch()
		await create_timer(1.0).timeout
		check(not pick._chosen, "on ne part pas à deux sur le même lapin")
		pick._take(1, 2)
		pick._launch()
	else:
		pick._take(0, 0)
		await until(func(): return pick._picks[1] == 0, 10.0, "P2 hésite sur le même")
		pick._launch()
		check(pick._missing() == "Un lapin chacun !" and not pick._chosen, "P1 ne peut pas lancer")
		await until(func(): return pick._missing() == "", 10.0, "P2 prêt")
		pick._launch()
	await until(func(): return not w.has_node("Intro") and not root.get_node("Transition").busy, 15.0, "le terrier")
	check(net.scene == "", "l'histoire est finie")
	check(game.hero == ("pruneau" if me == "P1" else "terrine"), "chacun son lapin")
	if me == "P1":
		game.time_of_day = 14.0
	# Tous deux au terrier : on se voit.
	var pal = w.pals.all[0]
	await until(func(): return pal.visible, 10.0, "l'autre au terrier")
	check(pal.hero == (2 if me == "P1" else 0) and pal.number() == (1 if me == "P1" else 0) and w.company().size() == 2, "son lapin et son numéro")
	await w.leave_room()
	await until(func(): return w.pals.all[0].visible, 15.0, "l'autre dehors")
	# L'heure de P1 est celle de tous.
	await until(func(): return absf(game.time_of_day - 14.0) < 0.5, 8.0, "la même heure")
	# P1 parle au marchand : la scène s'ouvre aussi chez P2, qui voit sa réponse ; la lance est à tous les deux.
	talk.past.clear()
	if me == "P1":
		await create_timer(1.0).timeout
		w.hud.talk()
	await until(func(): return talk.active, 15.0, "le marchand")
	check(net.leading() == (me == "P1"), "P1 mène aussi celle-ci")
	var limit := Time.get_ticks_msec() + 45000
	while w.hud._chatting and Time.get_ticks_msec() < limit:
		if me == "P1" and talk._choosing:
			talk._choose(1)
		elif talk.active:
			press(talk)
		await process_frame
	check(game.arms == {"lance": 1} and game.weapon == "lance" and not w.hud._chatting and net.scene == "", "une lance en main chacun")
	check(talk.past.any(func(one): return one[2] == "Ils étaient comment ?"), "la réponse de P1 est dans le journal")
	# P1 découvre un arrêt pendant que P2 pêche : la scène attend, puis se joue chez les deux, sans déplacer P2.
	var stop: Node3D = w.bus_stops[0]
	var from: Vector3 = w.players[0].global_position
	if me == "P2":
		w.fishing = true
		await until(func(): return net.moves[1].at.distance_to(stop.global_position) < 6.0, 15.0, "P1 à l'arrêt")
		await create_timer(1.5).timeout
		check(not stop.known() and net.scene == "", "on attend P2")
		w.fishing = false
	else:
		await until(func(): return net.moves.values().any(func(m): return m.fishing), 10.0, "P2 pêche")
		w.players[0].arrive(stop.arrival_point(), stop.global_position)
	await until(func(): return w.travelling and net.watchers().size() == 2, 15.0, "l'arrêt découvert ensemble")
	check(net.leading() == (me == "P1"), "P1 mène la découverte")
	limit = Time.get_ticks_msec() + 45000
	while w.travelling and Time.get_ticks_msec() < limit:
		if talk.active:
			press(talk)
		await process_frame
	check(stop.known() and not w.travelling and net.scene == "", "l'arrêt est connu des deux")
	check(me == "P1" or Vector2(from.x - w.players[0].global_position.x, from.z - w.players[0].global_position.z).length() < 1.0, "P2 n'a pas bougé")
	await share_all()
	if me == "P1":
		w.players[0].global_position += Vector3(3, 0.2, 0)
		var goal: Vector3 = w.players[0].global_position
		game.add_fish(0, 0, 30)
		game.hold(0)
		await create_timer(3.0).timeout
		check(goal.distance_to(w.players[0].global_position) < 1.5, "P1 reste là")
		# P2 s'en va.
		await until(func(): return net.team.size() == 1, 20.0, "le départ de P2")
		check(w.pals.all.is_empty() and w.company().size() == 1, "son lapin disparaît")
		await until(func(): return not OS.is_process_running(guest), 10.0, "P2 fermé")
		check(FileAccess.get_file_as_string(NOTE) == "P2 OK", "P2 est allé au bout : " + FileAccess.get_file_as_string(NOTE))
		DirAccess.remove_absolute(NOTE)
	else:
		await until(func(): return pal._carried != null, 10.0, "le poisson de P1")
		await until(func(): return net.moves[1].at.distance_to(pal.global_position) < 1.0, 5.0, "il est là où il est")
		await root.get_node("Transition").to_menu()
		check(not net.on() and not game.guest, "P2 rentre chez lui")
		check(game.scales == 777 and game.arms == {"lance": 1, "fusil": 2} and game.zones == {"glace": true} and game.hero == "civet" and game.bag.size() == 1, "sa partie n'a pas bougé")
		check(game.satchel.bag.size() == 1 and game.satchel.bag[0].id == root.get_node("FishDB").get_fish(2).id, "son sac de voyage l'attend")
		FileAccess.open(NOTE, FileAccess.WRITE).store_string("P2 OK")
	for end in ["", ".bak"]:
		DirAccess.remove_absolute(game.profile + end)
	print(me, " NET RUN OK")
	quit()
