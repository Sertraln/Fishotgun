extends CanvasLayer
## Console de triche cachée. S'ouvre avec le code ↑ ↑ ↓ ↓ ← → ← → B A
## (ou Ctrl + Maj + V ; ou F1 quand le jeu est lancé depuis Godot). « help » liste les commandes.

const CODE := [KEY_UP, KEY_UP, KEY_DOWN, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_LEFT, KEY_RIGHT, KEY_B, KEY_A]
const HELP := """ALLER          tp <lieu> ou tp <x> <z>      enter <terrier / casino / bureau>      fly : vole à travers tout (Espace, Ctrl, Maj)
DÉBLOQUER      all : tout d'un coup      fishodex <n> : n espèces (rien : complet ; 0 : vide ; 200 : avec les variantes)      finds : trouvailles
HISTOIRES      tale <glace / ruche / desert / mine> <0 à 5> : l'histoire à cette étape (5 : le boss)      disk <2 à 6> : les disquettes jusque-là
ZONES          open <volcan / glace / ruche / desert / mine / all> : ouvre une zone      close <zone / all> : la referme
               map : arrêts et lacs      cave : Cœlacave      office : Bureau et GPS      quest <0 à 6> : Scarabert      eggs : œufs de phénix
SAC            scales <n> : écailles      bag <n> : places du sac, bag empty le vide      baits <n> : n de chaque appât
               weapons <1 à 7>      flame : arme trempée      fish <normal / shiny / golden / celestial> <taille>      bait <1 à 5> : rareté imposée
TEMPS          time <h>, time stop, time go      day      night      weather <rain / sun>      slow <x> : 0.2 ralentit, 3 accélère
LAPIN          speed : sans limite, speed reset      model <rabbit / old_rabbit / shopkeeper / old_shopkeeper>
SCÈNES         intro : le début      intro choix : le lapin      intro album : l'enfance      intro birthday : ce matin
               ending : la fin entière      ending tree : derrière l'arbre      ending road : la route      ending town : l'autre ville      ending credits
BOSS           boss : le Croque-Magma      boss combat      boss fin      boss reset : rouvre le volcan
               boss <glace / ruche / desert / mine / centre / terminus>, seul ou suivi de combat, mue, fin
COOP           coop <1 à 4> : joue à plusieurs sans manettes. Clic droit : libère la souris, puis clique sur le lapin ou la vue à conduire
ESSAIS         test echolocation : dans la Mine, claque des dents pour voir      test echolocation <m/s> : vitesse de l'onde (60) ; dedans : en sort
OUTILS         info : images/s, position, état      hud : cache l'écran de jeu      reset yes : efface la partie
Tab complète la commande. Échap ferme."""
const ZONES := ["volcan", "glace", "ruche", "desert", "mine", "all"]
## Commandes, et les mots que Tab propose après chacune.
const COMMANDS := {
	"help": [], "tp": ["terrier", "place", "casino", "shop", "boutique", "volcan", "pied", "glacier"], "enter": ["terrier", "casino", "bureau"], "fly": [],
	"all": [], "open": ZONES, "close": ZONES, "map": [], "cave": [], "office": [], "bag": ["empty"], "baits": [], "slow": [], "info": [], "hud": [], "reset": [], "tale": ["glace", "ruche", "desert", "mine"], "disk": ["2", "3", "4", "5", "6"], "coop": ["2", "3", "4", "1"],
	"fishodex": [], "scales": [], "day": [], "night": [], "time": ["stop", "go"],
	"model": ["rabbit", "old_rabbit", "shopkeeper", "old_shopkeeper"],
	"finds": [], "weather": ["rain", "sun"], "speed": ["reset"], "quest": [], "flame": [], "eggs": [], "weapons": [],
	"fish": ["normal", "shiny", "golden", "celestial"], "bait": ["1", "2", "3", "4", "5"], "ending": ["tree", "terminus", "road", "town", "credits"], "intro": ["choix", "album", "birthday"], "boss": ["combat", "mue", "fin", "reset", "glace", "ruche", "desert", "mine", "centre", "terminus"], "test": ["echolocation"],
}
## Lignes gardées à l'écran : la liste de « help » entière, plus la commande tapée.
const LINES := 20

var world: Node3D
var panel: PanelContainer
var log_label: Label
var field: LineEdit
var hint: Label
var _typed: Array[int] = []
var _was_paused := false


func _init(w: Node3D) -> void:
	world = w


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel = PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.04, 0.06, 0.92)
	st.border_color = Color("59efd4")
	st.set_border_width_all(2)
	st.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", st)
	panel.anchor_right = 1.0
	panel.offset_bottom = 360
	add_child(panel)
	var col := VBoxContainer.new()
	panel.add_child(col)
	log_label = Label.new()
	log_label.custom_minimum_size.y = 280
	log_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	log_label.add_theme_color_override("font_color", Color("b9ffe9"))
	log_label.add_theme_font_size_override("font_size", 15)
	log_label.clip_text = true
	col.add_child(log_label)
	field = LineEdit.new()
	field.placeholder_text = "> commande (help pour la liste)"
	field.add_theme_font_size_override("font_size", 18)
	field.text_submitted.connect(_run)
	field.text_changed.connect(_suggest)
	field.gui_input.connect(_on_field_key)
	col.add_child(field)
	hint = Label.new()
	hint.add_theme_color_override("font_color", Color("7fb8a8"))
	hint.add_theme_font_size_override("font_size", 14)
	col.add_child(hint)
	panel.hide()
	_print("Console de triche. Tape « help ».")


func _input(event: InputEvent) -> void:
	if panel.visible and Pad.face_button(event) == JOY_BUTTON_B:
		get_viewport().set_input_as_handled()
		_toggle(false)
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: int = event.keycode
	if panel.visible:
		if key == KEY_ESCAPE or key == KEY_F1:
			get_viewport().set_input_as_handled()
			_toggle(false)
		return
	if key == KEY_V and event.ctrl_pressed and event.shift_pressed or key == KEY_F1 and OS.is_debug_build():
		get_viewport().set_input_as_handled()
		_toggle(true)
		return
	_typed.append(key)
	if _typed.size() > CODE.size():
		_typed.pop_front()
	if _typed == CODE:
		_typed.clear()
		_toggle(true)


func _toggle(on: bool) -> void:
	if on == panel.visible:
		return
	panel.visible = on
	if on:
		_was_paused = get_tree().paused
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		Music.cue(880, 1.5)
		field.grab_focus()
	else:
		field.release_focus()
		get_tree().paused = _was_paused
		if not _was_paused and not world.preview:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Commandes qui commencent par ce qui est tapé (ou qui le contiennent).
func _matches(text: String) -> Array:
	var words := text.strip_edges().to_lower().split(" ", false)
	if words.is_empty():
		return []
	var start := words[0]
	if words.size() > 1 or text.ends_with(" "):
		var rest := words[1] if words.size() > 1 else ""
		if words.size() > 2 or (rest != "" and text.ends_with(" ")):
			return []
		return COMMANDS.get(start, []).filter(func(k: String): return k.begins_with(rest)).map(func(k): return start + " " + k)
	var found := COMMANDS.keys().filter(func(c: String): return c.begins_with(start))
	if found.is_empty():
		found = COMMANDS.keys().filter(func(c: String): return start in c)
	return found


func _suggest(text: String) -> void:
	var found := _matches(text)
	hint.text = ("Tab : " + "   ".join(found)) if not found.is_empty() else ""


## Tab complète avec la première suggestion au lieu de changer de champ.
func _on_field_key(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_TAB:
		field.accept_event()
		var found := _matches(field.text)
		if not found.is_empty():
			field.text = found[0] + ("" if " " in found[0] else " ")
			field.caret_column = field.text.length()
			_suggest(field.text)


func _print(line: String) -> void:
	var lines := (log_label.text + "\n" + line).split("\n")
	log_label.text = "\n".join(lines.slice(maxi(0, lines.size() - LINES)))


func _run(text: String) -> void:
	field.clear()
	hint.text = ""
	# Le curseur reste dans le champ pour enchaîner les commandes.
	field.call_deferred("grab_focus")
	field.call_deferred("edit")
	var words := text.strip_edges().to_lower().split(" ", false)
	if words.is_empty():
		return
	_print("> " + text)
	var arg := words[1] if words.size() > 1 else ""
	match words[0]:
		"help":
			_print(HELP)
		"fishodex":
			var n := clampi(int(arg), 0, FishDB.count()) if arg.is_valid_int() else FishDB.count()
			for i in FishDB.count():
				var id: String = FishDB.get_fish(i).id
				Game.unlocked[i] = i < n
				# La fiche se débloque avec au moins une prise ; en la retirant, on oublie aussi ses records.
				if i < n:
					Game.totals[id] = maxi(1, int(Game.totals.get(id, 0)))
				else:
					Game.totals.erase(id)
					Game.best.erase(id)
				if i >= n or not arg.is_valid_int():
					Game.forms.erase(id)
				if arg == "200" and not FishDB.is_boss(i):
					Game.forms[id] = 0b1110
			_print("Fishodex : %d/%d, %d %%." % [n, FishDB.count(), Game.dex_percent()])
		"all":
			for one in ["open all", "fishodex", "finds", "map", "cave", "office", "weapons", "bag 9", "baits 50", "scales 50000"]:
				_run(one)
		"map":
			for one in world.BUS_STOPS:
				Game.stops[one.id] = true
			for i in FishDB.LAKES:
				Game.discovered[i] = true
			_print("Tous les arrêts et tous les lacs sont sur la carte.")
		"open", "close":
			if not arg in ZONES:
				_print("Usage : %s %s" % [words[0], " | ".join(ZONES)])
				return
			for one in ZONES.slice(0, -1) if arg == "all" else [arg]:
				if words[0] == "open":
					Game.zones[one] = true
				else:
					Game.zones.erase(one)
			Game.shut.clear()
			_print("Zones ouvertes : centre" + "".join(ZONES.filter(func(one): return Game.zones.has(one)).map(func(one): return ", " + one)))
		"cave":
			Game.cave_open = true
			_print("La Cœlacave est ouverte.")
		"tale":
			if not Conte.TALES.has(arg):
				_print("Usage : tale <glace / ruche / desert / mine> <0 à 5>")
				return
			for one in Game.story.keys():
				if one == arg or str(one).begins_with(arg + "."):
					Game.story.erase(one)
			Game.zones[arg] = true
			Game.bosses.erase(Conte.TALES[arg].boss)
			Game.story[arg] = clampi(int(words[2]) if words.size() > 2 else 0, 0, 5)
			_print("%s : étape %d, « %s »." % [arg, Conte.at(arg), Conte.entry(arg).title])
		"disk":
			for n in range(1, clampi(int(arg), 1, 6) + 1):
				Game.items["disquette_%d" % n] = true
			Game.bosses["croque_magma"] = 2
			_print("Les disquettes sont au terrier, à côté de l'ordinateur.")
		"office":
			Game.bosses["croque_magma"] = 2
			Game.story["disquette"] = 5
			for one in Conte.PAST:
				Game.bosses[one] = 2
			Game.items["piece"] = true
			Game.computer = Game.WATCHED
			Game.office_open = true
			Game.gps = true
			_print("Les cinq boss sont battus, le GPS et la pièce sont en poche : c'est le dernier soir.")
		"bag":
			if arg == "empty":
				Game.bag.clear()
				Game.held = -1
			else:
				Game.bag_slots = clampi(int(arg) if arg.is_valid_int() else 9, maxi(3, Game.bag.size()), 9)
			_print("Sac : %d/%d." % [Game.bag.size(), Game.bag_slots])
		"baits":
			var n := maxi(0, int(arg)) if arg.is_valid_int() else 50
			for id: String in Baits.LIST:
				if id != Baits.FREE:
					Game.baits[id] = n
			_print("%d de chaque appât." % n)
		"tp", "enter":
			_travel(words)
			return
		"coop":
			if not OS.is_debug_build():
				_print("Seulement depuis Godot.")
			elif world.preview:
				_print("Lance d'abord une partie.")
			else:
				Party.mock(clampi(int(arg), 1, Party.MOST))
				_print("%d joueur(s). Clic droit : libère la souris, puis clique sur le lapin ou la vue à conduire." % Party.size())
		"fly":
			world.player.flying = not world.player.flying
			_print("Vol : Espace monte, Ctrl descend, Maj accélère. « fly » pour redescendre." if world.player.flying else "Les pattes sur terre.")
		"slow":
			Engine.time_scale = clampf(float(arg), 0.05, 8.0) if arg.is_valid_float() else 1.0
			_print("Vitesse du jeu : x%.2f." % Engine.time_scale)
		"hud":
			world.hud.visible = not world.hud.visible
			_print("Écran de jeu %s." % ("affiché" if world.hud.visible else "caché"))
		"info":
			var at: Vector3 = world.player.global_position
			_print("%d images/s, %d appels de dessin, %d nœuds" % [Engine.get_frames_per_second(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
			_print("x %.1f   y %.1f   z %.1f   %s   jour %d, %02d h %02d, %s" % [at.x, at.y, at.z, "dans : " + world.interior.name if world.interior else "dehors", Game.day, int(Game.time_of_day), int(fmod(Game.time_of_day, 1.0) * 60.0), "pluie" if Game.is_raining() else "sec"])
			_print("Fishodex %d/%d   quête %d   grotte %s   Bureau %s   GPS %s" % [Game.unlocked.count(true), FishDB.count(), Game.quest, Game.cave_open, Game.office_open, Game.gps])
		"reset":
			if arg != "yes":
				_print("Efface toute la partie. Pour de bon : reset yes")
				return
			Game.new_game()
			_print("Partie effacée. Reviens à l'accueil pour repartir du terrier.")
		"scales":
			var n := int(arg) if arg.is_valid_int() else 10000
			Game.scales = maxi(0, Game.scales + n)
			_print("+%s \ue000 (total %s)." % [Ink.short(n), Ink.short(Game.scales)])
		"weather":
			if arg == "rain":
				Game.set_weather("pluie", -1.0, float(words[2]) if words.size() > 2 and words[2].is_valid_float() else 2.5)
				_print("Averse pour %.1f h de jeu." % Game.rain_hours)
			elif arg == "sun":
				Game.set_weather("beau")
				_print("Le soleil revient.")
			else:
				_print("Usage : weather rain [heures]  ou  weather sun")
		"day":
			Game.time_of_day = 12.0
			_print("Il est midi.")
		"night":
			Game.time_of_day = 22.0
			_print("Il est 22 h.")
		"time":
			if arg in COMMANDS.time:
				Game.day_length_seconds = INF if arg == "stop" else 1440.0
				_print("L'heure est figée." if arg == "stop" else "L'heure repart.")
			elif arg.is_valid_float():
				Game.time_of_day = fposmod(float(arg), 24.0)
				_print("Il est %02d h %02d." % [int(Game.time_of_day), int(fmod(Game.time_of_day, 1.0) * 60.0)])
			else:
				_print("Usage : time 18.5, time stop ou time go")
		"model":
			if arg in COMMANDS.model:
				Game.skin = arg
				_print("Modèle : %s." % arg)
			else:
				_print("Modèles : " + ", ".join(COMMANDS.model))
		"finds":
			for entry in preload("res://scripts/curios.gd").LIST:
				Game.curios[entry.id] = true
			_print("Toutes les trouvailles sont dans le carnet.")
		"quest":
			if arg.is_valid_int():
				Game.quest = clampi(int(arg), 0, Game.QUEST_DONE)
				Game.given = {}
				Game.changed.emit()
				_print("Quête du scarabée : étape %d." % Game.quest)
			else:
				_print("Usage : quest 2  (de 0 à %d ; %d : aller à la forge)" % [Game.QUEST_DONE, Game.AT_FORGE])
		"flame":
			Game.flame = Game.FLAME_USES
			_print("Arme trempée : %d prises." % Game.flame)
		"eggs":
			for one in Phoenix.LIST:
				Game.eggs[one.id] = Game.eggs.get(one.id, 1)
			Game.changed.emit()
			_print("Les cinq œufs de phénix sont trouvés : va voir Scarabosse.")
		"weapons":
			var n := clampi(int(arg) if arg.is_valid_int() else Weapons.MAX_LEVEL, 1, Weapons.MAX_LEVEL)
			for id in Weapons.LIST:
				Game.arms[id] = n
			_print("Toutes les armes au niveau %d." % n)
		"fish":
			if Game.bag_full():
				_print("Le sac est plein.")
				return
			var i := randi() % FishDB.count()
			var size := maxf(0.1, float(words[2])) if words.size() > 2 and words[2].is_valid_float() else FishDB.roll_size()
			Game.add_fish(i, -1, maxi(1, roundi(FishDB.get_fish(i).cm * size)), maxi(0, ["normal", "shiny", "golden", "celestial"].find(arg)))
			_print("%s, %d cm." % [FishDB.get_fish(i).name, Game.bag.back().cm])
		"speed":
			if arg == "reset":
				Game.speed_cap = true
				world.player.stop_momentum()
				_print("Vitesse normale (15,5 m/s au plus en enchaînant les sauts).")
			elif arg == "":
				Game.speed_cap = false
				_print("Limite de vitesse enlevée. « speed reset » pour la remettre.")
			else:
				_print("Usage : speed  ou  speed reset")
		"bait":
			BaitHunt.forced = int(arg) - 1 if arg in COMMANDS.bait else -1
			_print("Rareté au hasard." if BaitHunt.forced < 0 else "Que du %s." % BaitHunt.RANKS[BaitHunt.forced].name.to_lower())
		"boss":
			var crater: Crater = world.get_node("Crater")
			if arg == "reset":
				Game.bosses.erase(Antre.BOSS)
				crater.settle()
				_print("Le volcan est rouvert.")
			elif Duel.SETS.has(arg):
				if world.travelling or world.interior or Transition.busy:
					_print(LATER)
					return
				_toggle(false)
				_was_paused = false
				get_tree().paused = false
				if Conte.TALES.has(arg):
					Game.zones[arg] = true
				world.player.set_controls_enabled(false)
				await Duel.new().run(world, arg, words[2] if words.size() > 2 else "")
				world.travelling = false
				world.player.set_controls_enabled(true)
				return
			elif not world.travelling and not world.interior and not Transition.busy:
				Game.zones[Pays.NAMES[Pays.VOLCAN]] = true
				_toggle(false)
				_was_paused = false
				get_tree().paused = false
				Antre.new().play(crater, false, arg if arg in ["combat", "mue", "fin"] else "")
				return
		"test":
			if not arg in ["echolocation", "écholocation"]:
				_print("Usage : test echolocation")
			elif Galeries.home != Vector3.INF and world.cave and not world.travelling and not Transition.busy:
				_was_paused = false
				_toggle(false)
				Galeries.gates[0]._leave()
			elif _busy():
				_print(LATER)
			else:
				Echo.speed = clampf(float(words[2]), 5.0, 400.0) if words.size() > 2 and words[2].is_valid_float() else Echo.SPEED
				_was_paused = false
				_toggle(false)
				if world.interior:
					await world.leave_room()
				Galeries.home = world.player.global_position
				await Galeries.gates[0]._enter()
				if not world.cave:
					Galeries.home = Vector3.INF
			return
		"ending":
			_toggle(false)
			_was_paused = false
			world.play_ending(arg if arg in COMMANDS.ending else "")
			return
		"intro":
			if not world.interior is Den:
				await _travel(["enter", "terrier"])
			_toggle(false)
			_was_paused = false
			world.play_intro(arg if arg in COMMANDS.intro else "")
			return
		_:
			_print("Commande inconnue. Tape « help ».")
	# Tout ce que la console change est gardé pour la partie suivante.
	Game.save()


const LATER := "Pas maintenant : finis d'abord ce que tu fais (pêche, trajet, grotte, scène)."

func _busy() -> bool:
	return world.preview or world.fishing or world.travelling or world.cave or Transition.busy or Dialogue.active or world.interior and not world.interior.idle()


## « tp » et « enter » : la console se ferme, et on sort d'abord de la pièce où l'on est.
func _travel(words: PackedStringArray) -> void:
	var places := {"terrier": world.burrow.doorstep(), "place": Plaza.SPOT + Vector3(0, 0, 3.6), "casino": world.CASINO_POS + Vector3(0, 0, 5.5), "shop": world.SHOP_POS + Vector3(0, 0, 4.5)}
	for one in world.bus_stops:
		places[one.id] = one.global_position + Vector3(1.5, 0, 1.5)
	var where := words[1] if words.size() > 1 else ""
	var goal: Variant = places.get(where)
	if words.size() > 2 and where.is_valid_float() and words[2].is_valid_float():
		goal = Vector3(float(where), 0, float(words[2]))
	var inside: bool = words[0] == "enter"
	if inside and not where in COMMANDS.enter or not inside and goal == null:
		_print("Usage : enter " + " | ".join(COMMANDS.enter) if inside else "Usage : tp <x> <z>  ou  tp " + " | ".join(places.keys()))
		return
	if _busy():
		_print(LATER)
		return
	_was_paused = false
	_toggle(false)
	if world.interior:
		await world.leave_room()
	if not inside:
		# On s'y rend exprès : la zone s'ouvre.
		var ward := Pays.ward(goal.x, goal.z)
		if not Game.zone_open(ward):
			Game.zones[Pays.NAMES[ward]] = true
			Game.save()
		var high: Variant = world.ground_height(goal.x, goal.z)
		world.player.arrive(Vector3(goal.x, (high if high != null else world.WATER_LEVEL) + 0.3, goal.z), goal + Vector3(0, 0, -5))
	elif where == "terrier":
		await world.burrow.enter()
	else:
		await world._enter_casino()
		if where == "bureau" and world.interior:
			await world.interior._enter_office()
