extends Control
## Interface commune au menu principal, au journal et au comptoir.
signal closed
signal waypoint(lake: int, travel: bool)

var page := ""
var sheet: Panel
var selected := 0
var trading := false
var focus_before: Control
var message := ""
var map_points: Array = []
var explorer: CharacterBody3D
var marker: Node3D

func open(which: String) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	focus_before = get_viewport().gui_get_focus_owner()
	if focus_before:
		focus_before.release_focus()
	var shade := ColorRect.new()
	shade.color = Color("031627c9")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	trading = which == "shop"
	selected = maxi(0, Game.unlocked.find(true))
	Game.save_failed.connect(_error)
	_show(which)
	Ink.pop(sheet)

func _error() -> void:
	message = "Échec de la sauvegarde"
	if page == "settings":
		Ink.label(sheet, message, 18, Ink.RED).position = Vector2(370, 517)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or (page == "dex" and event.is_action_pressed("fishodex")) or (page == "map" and event.is_action_pressed("map")):
		get_viewport().set_input_as_handled()
		_close()

func _close() -> void:
	if page == "settings":
		Game.save()
	if is_instance_valid(focus_before) and focus_before.is_visible_in_tree():
		focus_before.grab_focus()
	closed.emit()
	queue_free()

func _show(which: String) -> void:
	page = which
	if sheet:
		remove_child(sheet)
		sheet.queue_free()
	sheet = Ink.panel(self, 0, 0, 1020, 604, Ink.NAVY, Ink.PAPER)
	sheet.set_anchors_and_offsets_preset(PRESET_CENTER, PRESET_MODE_KEEP_SIZE)
	sheet.draw.connect(_binding)
	var title: String = {"dex":"FISHODEX", "shop":"LE COMPTOIR", "map":"CARTE DES LACS", "settings":"RÉGLAGES"}[page]
	Ink.label(sheet, title, 38, Ink.GOLD).position = Vector2(32, 21)
	Ink.place(Ink.button(sheet, "Fermer   [Échap]", _close, Ink.PAPER, 18), 797, 20, 193, 49)
	if page != "settings":
		Ink.label(sheet, "%d écailles   •   %d prises" % [Game.scales, Game.catches], 18, Ink.MINT).position = Vector2(452, 34)
	match page:
		"settings": _settings()
		"map": _map()
		"shop": _shop()
		"dex": _dex()
	if message:
		Ink.label(sheet, message, 17, Ink.GOLD).position = Vector2(34, 562)
		message = ""

func _binding() -> void:
	# Couture de la couverture et agrafes du carnet.
	for i in 12:
		var p := Vector2(9,43+i*47)
		sheet.draw_circle(p,6,Ink.DARK)
		sheet.draw_line(p-Vector2(20,-3),p,Ink.DARK,9,true)
		sheet.draw_line(p-Vector2(20,-1),p,Ink.MUTED,5,true)
		sheet.draw_line(p-Vector2(19,1),p-Vector2(1,2),Ink.PAPER,1,true)
	sheet.draw_dashed_line(Vector2(19,15),Vector2(19,590),Color("87bec674"),1.4,6)
	var width := 345 if page == "map" else 261
	sheet.draw_line(Vector2(34,70),Vector2(width,67),Ink.RED,3,true)
	sheet.draw_line(Vector2(50,74),Vector2(width-40,70),Ink.RED,1,true)

func _settings() -> void:
	for i in 3:
		var y := 115 + i * 82
		Ink.label(sheet, ["Musique", "Effets et ambiance", "Sensibilité souris"][i], 24).position = Vector2(75, y)
		var bar := HSlider.new()
		bar.min_value = 4 if i == 2 else 0
		bar.max_value = 40 if i == 2 else 100
		bar.value = [Game.music, Game.effects, Game.mouse_sensitivity * 100][i]
		sheet.add_child(bar)
		Ink.place(bar, 380, y, 435, 34)
		bar.add_theme_stylebox_override("slider", Ink.box(Ink.BLUE, Ink.DARK, 2, 0))
		bar.add_theme_stylebox_override("grabber_area", Ink.box(Ink.GOLD, Ink.DARK, 2, 0))
		var value := Ink.label(sheet, str(int(bar.value)), 24, Ink.GOLD)
		value.position = Vector2(852, y)
		bar.value_changed.connect(func(v):
			value.text = str(int(v))
			match i:
				0: Game.music = int(v)
				1: Game.effects = int(v)
				2: Game.mouse_sensitivity = v / 100.0
			Music.apply_volume())
	Ink.label(sheet, "Effets de caméra", 23).position = Vector2(75, 365)
	var motion := Ink.button(sheet, "Activés" if Game.motion else "Réduits", func(): pass, Ink.GOLD)
	Ink.place(motion, 380, 353, 240, 52)
	motion.pressed.connect(func():
		Game.motion = not Game.motion
		motion.text = "Activés" if Game.motion else "Réduits")
	Ink.label(sheet, "ZQSD / WASD ou flèches    •    Maj   Courir    •    Espace   Sauter", 20, Ink.MINT).position = Vector2(75, 445)
	Ink.label(sheet, "E   Interagir     F   Fishodex     M   Carte     Clic   Tirer     R   Tir spécial", 20).position = Vector2(75, 487)

func _dex() -> void:
	var found := Game.unlocked.count(true)
	Ink.label(sheet, "%d / 24 espèces découvertes" % found, 21, Ink.MINT).position = Vector2(33, 85)
	for i in FishDB.count():
		var known := Game.unlocked[i]
		var b := Ink.button(sheet, "" if known else "?", _select.bind(i), Ink.GOLD if selected == i else (Ink.PAPER if known else Ink.MUTED), 28)
		Ink.place(b, 32 + (i % 6) * 96, 129 + floori(i / 6.0) * 95, 88, 85)
		if known:
			Ink.sticker(b, FishDB.image_path(i), 8, 3, 70)
			Ink.label(b, "x%d" % Game.inventory[i], 15, Ink.DARK).position = Vector2(9, 60)
	var data := FishDB.get_fish(selected)
	var known := Game.unlocked[selected]
	var paper := Ink.panel(sheet, 628, 95, 360, 405, Ink.PAPER)
	paper.draw.connect(func():
		for i in 5:
			paper.draw_line(Vector2(15,252+i*19),Vector2(345,252+i*19),Color("527e8b3c"),1)
		paper.draw_colored_polygon(PackedVector2Array([Vector2(126,-4),Vector2(228,-13),Vector2(224,13),Vector2(129,22)]),Color("ffc75dae")))
	var fish := Ink.sticker(paper, FishDB.image_path(selected), 85, 5, 190)
	fish.modulate = Color.WHITE if known else Ink.NAVY
	var title := Ink.label(paper, data.name if known else "Espèce inconnue", 24, Ink.DARK, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.place(title, 6, 190, 348, 36)
	var notes := Ink.label(paper, "", 16, Ink.NAVY, HORIZONTAL_ALIGNMENT_CENTER)
	notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Ink.place(notes, 14, 231, 332, 95)
	notes.text = data.description if known else "Cherche cette silhouette dans les eaux de sa famille."
	var rarity := FishDB.stats(selected)
	Ink.place(Ink.label(paper, FishDB.LAKES[[4, 0, 1, 7][data.category]][0], 19, Ink.NAVY, HORIZONTAL_ALIGNMENT_CENTER), 4, 328, 352, 27)
	Ink.place(Ink.label(paper, "%s   /   %d écailles" % [rarity.label, rarity.price], 18, Ink.NAVY, HORIZONTAL_ALIGNMENT_CENTER), 4, 363, 352, 27)
	if trading:
		Ink.place(Ink.button(sheet, "Retour au comptoir", _show.bind("shop"), Ink.MINT, 19), 32, 507, 300, 49)
		var sell := Ink.button(sheet, "Vendre une prise", _trade.bind("single"), Ink.GOLD, 20)
		sell.disabled = Game.inventory[selected] == 0
		Ink.place(sell, 631, 508, 355, 49)
	else:
		_reward()

func _select(i: int) -> void:
	selected = i
	_show("dex")

func _reward() -> void:
	var n := Game.claimed
	if n == Game.GOALS.size():
		Ink.label(sheet, "Collection complète ! Le lac n’a plus de secrets pour toi.", 21, Ink.GOLD).position = Vector2(35, 523)
		return
	Ink.label(sheet, "Contrat   /   Découvre %d espèce%s" % [Game.GOALS[n], "s" if n > 0 else ""], 21).position = Vector2(34, 522)
	var prize := Ink.button(sheet, "Prime   +%d écailles   +2 tirs" % Game.PRIZES[n], _trade.bind("claim"), Ink.GOLD, 19)
	prize.disabled = Game.unlocked.count(true) < Game.GOALS[n]
	Ink.place(prize, 629, 509, 358, 49)

func _trade(action: String) -> void:
	match action:
		"single":
			message = "Vendu !  +%d écailles" % FishDB.stats(selected).price
			Game.sell(selected)
		"all":
			message = "Vente du panier   +%d écailles" % Game.total_value()
			Game.sell()
		"upgrade":
			message = "Nouveau canon installé !"
			Game.upgrade()
		"claim":
			message = "Prime encaissée !"
			Game.claim()
	Music.cue(790, 1.8)
	_show(page)

func _shop() -> void:
	var bag := Ink.panel(sheet, 32, 106, 461, 370, Ink.PAPER)
	var bench := Ink.panel(sheet, 523, 106, 465, 370, Ink.PAPER)
	Ink.label(bag, "TON PANIER", 29, Ink.NAVY).position = Vector2(26, 22)
	Ink.label(bag, "%d écailles" % Game.total_value(), 32, Ink.NAVY).position = Vector2(26, 79)
	Ink.label(bag, "Les fiches restent dans le Fishodex.", 18, Ink.NAVY).position = Vector2(26, 152)
	Ink.place(Ink.button(bag, "Choisir une prise", _show.bind("dex"), Ink.MINT), 24, 215, 410, 52)
	var sell := Ink.button(bag, "Tout vendre", _trade.bind("all"), Ink.GOLD)
	sell.disabled = Game.total_value() == 0
	Ink.place(sell, 24, 285, 410, 56)
	Ink.label(bench, "FUSIL   /   NIV. %d" % Game.gun_level, 29, Ink.NAVY).position = Vector2(26, 22)
	Ink.label(bench, "%d dégâts par tir" % Game.damage_per_shot(), 27, Ink.NAVY).position = Vector2(26, 80)
	for i in 10:
		Ink.panel(bench, 28 + i * 41, 154, 34, 26, Ink.RED if i < Game.gun_level else Ink.MUTED)
	var full := Game.gun_level == 10
	Ink.label(bench, "Canon au maximum" if full else "Prochain niveau   +2 dégâts", 21, Ink.NAVY).position = Vector2(26, 222)
	var upgrade := Ink.button(bench, "Maximum" if full else "Améliorer   /   %d écailles" % Game.upgrade_cost(), _trade.bind("upgrade"), Ink.GOLD, 21)
	upgrade.disabled = full or Game.scales < Game.upgrade_cost()
	Ink.place(upgrade, 24, 285, 415, 56)
	Ink.label(sheet, "Une cartouche spéciale offerte toutes les 3 prises. Appuie sur R en pêche.", 20, Ink.MINT).position = Vector2(34, 511)

func _map() -> void:
	var frame := Ink.panel(sheet, 28, 91, 474, 474, Ink.BLUE)
	var chart := preload("res://scripts/lake_map.gd").new()
	frame.add_child(chart)
	Ink.place(chart, 5, 5, 464, 464)
	chart.points = map_points
	chart.follow(explorer, marker)
	Ink.label(sheet, "GUIDAGE", 22, Ink.MINT).position = Vector2(531, 85)
	Ink.label(sheet, "Prises      Trajet", 17, Ink.PAPER).position = Vector2(803, 88)
	for i in FishDB.LAKES.size():
		var y := 119 + i * 41
		var data: Array = FishDB.LAKES[i]
		var count := Game.lake_count(i)
		var b := Ink.button(sheet, data[0], _route.bind(i, false), FishDB.TINTS[data[1]], 18)
		b.custom_minimum_size.y = 34
		Ink.place(b, 530, y, 237, 34)
		b.tooltip_text = FishDB.FAMILIES[data[1]] + "   /   " + FishDB.ZONES[data[1]]
		var progress := "Roi !" if Game.has_boss(i) else "%d / 3" % count
		if Game.trophies.has(str(i)):
			progress = "Gagné"
		Ink.label(sheet, progress, 16, Ink.GOLD if count >= 3 else Ink.PAPER).position = Vector2(797,y+7)
		var bus := Ink.button(sheet, "Bus", _route.bind(i,true), Ink.GOLD, 16)
		bus.custom_minimum_size.y = 34
		bus.disabled = count == 0
		Ink.place(bus, 899, y, 78, 34)
	Ink.place(Ink.button(sheet, "Comptoir", _route.bind(-1,false), Ink.GOLD, 17), 530, 493, 144, 49)
	Ink.place(Ink.button(sheet, "Bus retour", _route.bind(-1,true), Ink.PAPER, 17), 685, 493, 149, 49)
	Ink.place(Ink.button(sheet, "Effacer", _route.bind(-2,false), Ink.PAPER, 17), 847, 493, 132, 49)
	Ink.label(sheet, "1 prise : bus     /     3 prises : roi du lac (+500)", 16, Ink.MUTED).position = Vector2(531, 558)

func _route(lake: int, travel: bool) -> void:
	waypoint.emit(lake, travel)
	_close()
