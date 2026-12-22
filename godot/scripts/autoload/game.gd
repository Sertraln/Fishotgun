extends Node
## Réglages globaux et outils partagés (chargé automatiquement sous le nom "Game").

## Facteur d'échelle du monde hérité de la version Ursina (terrain et positions x3).
const WORLD_SCALE := 3.0

## Sensibilité de la souris, en degrés par pixel.
var mouse_sensitivity := 0.15
var free_camera := false


func _ready() -> void:
	# Icônes à écrire dans n'importe quel texte du jeu : "\ue000" écaille, "\ue001" munition, "\ue002" munition spéciale.
	# Godot garde sa propre copie de la police du projet : il faut passer par ThemeDB.
	ThemeDB.fallback_font.fallbacks = [load("res://assets/font/Icones.ttf")]
	_setup_input_map()
	# Brancher ou débrancher une manette met à jour les commandes affichées.
	Input.joy_connection_changed.connect(func(_device, _on): changed.emit())
	# FishDB est le singleton suivant dans project.godot.
	call_deferred("load_profile")


## Les touches sont déclarées par position physique : sur un clavier AZERTY,
## "move_forward" est donc la touche Z, sur un QWERTY la touche W.
func _setup_input_map() -> void:
	_add_keys("move_forward", [KEY_W, KEY_UP])
	_add_keys("move_back", [KEY_S, KEY_DOWN])
	_add_keys("move_left", [KEY_A, KEY_LEFT])
	_add_keys("move_right", [KEY_D, KEY_RIGHT])
	_add_keys("jump", [KEY_SPACE])
	_add_keys("sprint", [KEY_SHIFT])
	_add_keys("interact", [KEY_E])
	_add_keys("fishodex", [KEY_F])
	_add_keys("map", [KEY_C])
	_add_keys("curios", [KEY_G])
	_add_keys("skip_hour", [KEY_N])
	_add_keys("special", [KEY_R])
	_add_keys("pause", [KEY_ESCAPE])
	for action in PAD:
		_add_pad(action)
	# A valide le bouton sélectionné dans tous les menus (équivalent du clic).
	var accept := InputEventJoypadButton.new()
	accept.button_index = JOY_BUTTON_A
	accept.device = -1
	InputMap.action_add_event("ui_accept", accept)


## Manette (disposition Xbox ; A, B, X, Y = bas, droite, gauche, haut sur les autres manettes).
## Boutons et axes (axe, sens) de chaque action. B sert aussi de retour dans les menus.
const PAD := {
	# On marche au stick gauche ; la croix sert aux carnets (Fishodex, carte, clins d'œil).
	"move_forward": [[], [[JOY_AXIS_LEFT_Y, -1.0]]],
	"move_back": [[], [[JOY_AXIS_LEFT_Y, 1.0]]],
	"move_left": [[], [[JOY_AXIS_LEFT_X, -1.0]]],
	"move_right": [[], [[JOY_AXIS_LEFT_X, 1.0]]],
	"look_left": [[], [[JOY_AXIS_RIGHT_X, -1.0]]],
	"look_right": [[], [[JOY_AXIS_RIGHT_X, 1.0]]],
	"look_up": [[], [[JOY_AXIS_RIGHT_Y, -1.0]]],
	"look_down": [[], [[JOY_AXIS_RIGHT_Y, 1.0]]],
	"jump": [[JOY_BUTTON_A], []],
	"interact": [[JOY_BUTTON_X], []],
	"sprint": [[], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]]],
	"fishodex": [[JOY_BUTTON_DPAD_UP, JOY_BUTTON_Y], []],
	"map": [[JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_BACK], []],
	"curios": [[JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_STICK], []],
	"special": [[JOY_BUTTON_RIGHT_SHOULDER], []],
	"pause": [[JOY_BUTTON_START, JOY_BUTTON_B], []],
}


func _add_pad(action: StringName) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.3)
	var spec: Array = PAD[action]
	for button in spec[0]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.device = -1
		InputMap.action_add_event(action, ev)
	for axis in spec[1]:
		var motion := InputEventJoypadMotion.new()
		motion.axis = axis[0]
		motion.axis_value = axis[1]
		motion.device = -1
		InputMap.action_add_event(action, motion)


func _add_keys(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


## Convertit une position de la version Ursina en position Godot.
## Ursina inversait l'axe X des fichiers OBJ ; on rétablit ici le repère d'origine.
static func ursina_to_godot(v: Vector3) -> Vector3:
	return Vector3(-v.x, v.y, v.z)


## Lit un CSV séparé par des points-virgules et renvoie une liste de dictionnaires.
static func read_csv(path: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("CSV introuvable : %s" % path)
		return rows
	var header := f.get_csv_line(";")
	while not f.eof_reached():
		var line := f.get_csv_line(";")
		if line.size() < header.size() or line[0].strip_edges() == "":
			continue
		var row := {}
		for i in header.size():
			row[header[i].strip_edges()] = line[i].strip_edges()
		rows.append(row)
	return rows


var time_of_day := 9.0
## Durée d'une journée complète en secondes réelles (24 min : 1 min = 1 h de jeu).
var day_length_seconds := 1440.0
## true : l'heure du jeu suit l'horloge de l'ordinateur, comme dans Animal Crossing.
var use_real_clock := false
## Jour en cours (augmente à minuit) et météo du jour : "beau" ou "pluie".
var day := 1
var weather := "beau"
## Chance qu'il pleuve un jour donné.
const RAIN_CHANCE := 0.25
## Un jour de pluie n'a qu'une averse : elle commence à rain_from (heure du jeu)
## et dure rain_hours heures (1 h 30 à 3 h 30, soit quelques minutes réelles).
var rain_from := 0.0
var rain_hours := 0.0
## Arbres déjà secoués aujourd'hui (on ne trouve qu'une fois par jour).
var shaken_today: Dictionary = {}

signal new_day_started


## Appelé à minuit par le cycle jour/nuit.
func start_new_day() -> void:
	day += 1
	weather = "beau"
	if randf() < RAIN_CHANCE:
		set_weather("pluie", randf_range(6.0, 20.0), randf_range(1.5, 3.5))
	shaken_today.clear()
	picked_today.clear()
	new_day_started.emit()
	save()


## Lance une averse (ou le beau temps). Sans heure de début : tout de suite.
func set_weather(kind: String, from := -1.0, hours := 2.5) -> void:
	weather = kind
	rain_from = time_of_day if from < 0.0 else from
	rain_hours = hours if kind == "pluie" else 0.0


## Vrai pendant l'averse du jour.
func is_raining() -> bool:
	if weather != "pluie" or rain_hours <= 0.0:
		return false
	return fposmod(time_of_day - rain_from, 24.0) < rain_hours


# --- Progression -----------------------------------------------------------

signal fish_caught(index: int)
signal changed
signal save_failed

var profile := "user://lake.cfg"
const GOALS := [1, 4, 8, 12, 18, 24]
const PRIZES := [100, 250, 450, 700, 1200, 2500]
var claimed := 0
var specials := 0
var catches := 0
var records := {}
var trophies := {}
var pending := {}
var music := 75
var effects := 85
var motion := true
var loaded := false
var ammo := 30
var shells := 0
var luck := 0
var sizes := {}
var best := {}
## Trouvailles (easter eggs) déjà examinées, par identifiant.
var curios := {}
## Console de triche : enlève la limite de vitesse du bhop (non sauvegardé).
var speed_cap := true
var totals := {}
var picked_today := {}
var ambience := 70
var tutorial_done := false
## La scène de fin se lance d'elle-même la première fois que le Fishodex est complet.
var ending_seen := false
## Clin d'œil Postal 2 : chat au bout du fusil (miaule à chaque tir).
var cat_gun := false
## Munitions offertes à la première entrée dans la boutique.
var shop_gift := false
var fullscreen := false
## Rendu façon DS : 0 désactivé, 1 à 4 de plus en plus pixelisé.
var ds_level := 1
## Vrai une fois la jauge touchée : sinon on applique la valeur par défaut actuelle.
var ds_chosen := false
var bindings := {}
var _elapsed := 0.0

func _process(delta: float) -> void:
	if not loaded or Music.mode == Music.Mode.MENU:
		return
	_elapsed += delta
	if _elapsed > 45.0:
		save()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and loaded:
		save()


## Le fusil inflige 5 dégâts au niveau 1, puis 5 de plus par niveau.
var gun_level := 1
## Écailles (la monnaie du jeu).
var scales := 100
## Nombre de poissons de chaque espèce dans l'inventaire (index = position dans FishDB.FISH).
var inventory: Array[int] = []
## Espèces déjà attrapées au moins une fois (pour le Fishodex).
var unlocked: Array[bool] = []


func damage_per_shot() -> int:
	return 5 * gun_level


func reserve(index: int, lake: int, trophy: bool) -> void:
	if not pending.is_empty():
		return
	pending = {"id": FishDB.get_fish(index).id, "lake": lake, "trophy": trophy, "length": randi_range(65,145)}
	save()


func pending_index() -> int:
	for i in FishDB.count():
		if FishDB.get_fish(i).id == pending.get("id", ""):
			return i
	return -1


func collect() -> void:
	var index := pending_index()
	if index < 0:
		return
	var lake := int(pending.lake)
	var trophy: bool = pending.trophy and has_boss(lake)
	var length := int(pending.get("length",100))
	pending.clear()
	add_fish(index, lake, trophy, length)


func dex_complete() -> bool:
	_ensure_inventory()
	for u in unlocked:
		if not u:
			return false
	return unlocked.size() > 0


func add_fish(index: int, lake := -1, trophy := false, length := 100) -> void:
	_ensure_inventory()
	var id_fish: String = FishDB.get_fish(index).id
	if not sizes.has(id_fish):
		sizes[id_fish] = []
	sizes[id_fish].append(length)
	best[id_fish] = maxi(int(best.get(id_fish,0)), length)
	totals[id_fish] = int(totals.get(id_fish,0))+1
	inventory[index] += 1
	unlocked[index] = true
	catches += 1
	if lake >= 0:
		var id := str(lake)
		records[id] = lake_count(lake) + 1
		if trophy:
			trophies[id] = true
			scales += 500
	if catches % 3 == 0:
		specials += 1
	save()
	fish_caught.emit(index)


func lake_count(lake: int) -> int:
	return int(records.get(str(lake), 0))


func has_boss(lake: int) -> bool:
	return lake_count(lake) >= 3 and not trophies.has(str(lake))


func _ensure_inventory() -> void:
	if inventory.size() != FishDB.count():
		inventory.resize(FishDB.count())
		inventory.fill(0)
		unlocked.resize(FishDB.count())
		unlocked.fill(false)


func price(index: int, length: int) -> int:
	return roundi(float(FishDB.stats(index).price) * length / 100.0)

func next_price(index: int) -> int:
	var lengths: Array = sizes.get(FishDB.get_fish(index).id,[])
	return price(index, lengths.back() if lengths else 100)

func total_value() -> int:
	var total := SHELL_PRICE * shells
	for i in inventory.size():
		for length in sizes.get(FishDB.get_fish(i).id,[]):
			total += price(i,length)
	return total

const SHELL_PRICE := 25

## Vend un coquillage.
func sell_shells() -> void:
	if shells < 1:
		return
	shells -= 1
	scales += SHELL_PRICE
	Music.sfx("coins")
	save()

func sell(index := -1) -> void:
	if index == -1:
		scales += total_value()
		shells = 0
		inventory.fill(0)
		sizes.clear()
	elif index >= 0 and index < inventory.size() and inventory[index] > 0:
		scales += next_price(index)
		sizes[FishDB.get_fish(index).id].pop_back()
		inventory[index] -= 1
	else:
		return
	Music.sfx("coins")
	save()

func buy(what: String) -> void:
	var cost: int = {"ammo":50,"special":150,"luck":(luck+1)*500}.get(what,-1)
	if cost < 0 or scales < cost or (what == "luck" and luck >= 5):
		return
	scales -= cost
	match what:
		"ammo": ammo += 20
		"special": specials += 5
		"luck": luck += 1
	Music.sfx("coins")
	save()

func upgrade_cost() -> int:
	return gun_level * 1000


func upgrade() -> void:
	if gun_level < 10 and scales >= upgrade_cost():
		scales -= upgrade_cost()
		gun_level += 1
		save()


func claim() -> void:
	if claimed < GOALS.size() and unlocked.count(true) >= GOALS[claimed]:
		scales += PRIZES[claimed]
		specials += 2
		claimed += 1
		save()


func load_profile() -> void:
	_ensure_inventory()
	var cfg := ConfigFile.new()
	if cfg.load(profile) != OK:
		cfg = ConfigFile.new()
		cfg.load(profile + ".bak")
	for i in FishDB.count():
		var id: String = FishDB.get_fish(i).id
		inventory[i] = clampi(int(cfg.get_value("bag", id, 0)), 0, 999999)
		unlocked[i] = inventory[i] > 0 or cfg.get_value("dex", id, false) == true
	gun_level = clampi(int(cfg.get_value("game", "level", 1)), 1, 10)
	scales = maxi(0, int(cfg.get_value("game", "scales", 100)))
	claimed = clampi(int(cfg.get_value("game", "claimed", 0)), 0, GOALS.size())
	specials = maxi(0, int(cfg.get_value("game", "specials", cfg.get_value("game","shells",0))))
	catches = maxi(0, int(cfg.get_value("game", "catches", 0)))
	records = cfg.get_value("game", "lakes", {})
	trophies = cfg.get_value("game", "trophies", {})
	pending = cfg.get_value("game", "pending", {})
	if pending_index() < 0 or int(pending.get("lake", -1)) not in range(FishDB.LAKES.size()) or not pending.has("trophy"):
		pending.clear()
	music = clampi(int(cfg.get_value("audio", "music", 75)), 0, 100)
	effects = clampi(int(cfg.get_value("audio", "effects", 85)), 0, 100)
	mouse_sensitivity = clampf(float(cfg.get_value("input", "mouse", 0.15)), 0.04, 0.4)
	motion = cfg.get_value("input", "motion", true) == true
	for key in ["sizes","best","totals","picked_today","shaken_today","bindings","curios"]:
		var value: Variant = cfg.get_value("village",key,{})
		set(key,value if value is Dictionary else {})
	for i in FishDB.count():
		var id: String = FishDB.get_fish(i).id
		if not sizes.get(id,[]) is Array or sizes.get(id,[]).size() != inventory[i]:
			sizes[id] = []
			sizes[id].resize(inventory[i])
			sizes[id].fill(100)
		if unlocked[i] and not totals.has(id):
			totals[id] = maxi(1,inventory[i])
			best[id] = 100
	ammo = maxi(0,int(cfg.get_value("village","ammo",30)))
	shells = maxi(0,int(cfg.get_value("village","shells",0)))
	luck = clampi(int(cfg.get_value("village","luck",0)),0,5)
	ambience = clampi(int(cfg.get_value("village","ambience",70)),0,100)
	ds_chosen = cfg.get_value("village","ds_chosen",false) == true
	ds_level = clampi(int(cfg.get_value("village","ds_level",1)),0,4) if ds_chosen else 1
	time_of_day = fposmod(float(cfg.get_value("village","time_of_day",9.0)),24.)
	day = maxi(1,int(cfg.get_value("village","day",1)))
	weather = cfg.get_value("village","weather","beau")
	rain_from = float(cfg.get_value("village","rain_from",0.0))
	rain_hours = clampf(float(cfg.get_value("village","rain_hours",0.0)), 0.0, 6.0)
	for key in ["use_real_clock","free_camera","tutorial_done","fullscreen","ending_seen","cat_gun","shop_gift"]:
		set(key,cfg.get_value("village",key,false) == true)
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	for action in bindings:
		rebind(action,bindings[action])
	loaded = true
	Music.apply_volume()
	changed.emit()


func save() -> void:
	if not loaded:
		return
	var cfg := ConfigFile.new()
	for i in FishDB.count():
		var id: String = FishDB.get_fish(i).id
		cfg.set_value("bag", id, inventory[i])
		cfg.set_value("dex", id, unlocked[i])
	_elapsed = 0
	for key in ["ammo","shells","luck","sizes","best","totals","picked_today","shaken_today","day","weather","rain_from","rain_hours","time_of_day","use_real_clock","free_camera","tutorial_done","ambience","fullscreen","bindings","ending_seen","curios","ds_level","ds_chosen","cat_gun","shop_gift"]:
		cfg.set_value("village",key,get(key))
	cfg.set_value("game", "level", gun_level)
	cfg.set_value("game", "scales", scales)
	cfg.set_value("game", "claimed", claimed)
	cfg.set_value("game", "specials", specials)
	cfg.set_value("game", "catches", catches)
	cfg.set_value("game", "lakes", records)
	cfg.set_value("game", "trophies", trophies)
	cfg.set_value("game", "pending", pending)
	cfg.set_value("audio", "music", music)
	cfg.set_value("audio", "effects", effects)
	cfg.set_value("input", "mouse", mouse_sensitivity)
	cfg.set_value("input", "motion", motion)
	changed.emit()
	var tmp := profile + ".tmp"
	var backup := profile + ".bak"
	var err := cfg.save(tmp)
	if err == OK and FileAccess.file_exists(profile):
		if ConfigFile.new().load(profile) == OK:
			err = DirAccess.rename_absolute(profile, backup)
	if err == OK:
		err = DirAccess.rename_absolute(tmp, profile)
	if err != OK:
		push_error("Sauvegarde impossible : " + error_string(err))
		save_failed.emit()

func rebind(action: String, key: int) -> void:
	if not InputMap.has_action(action) or key == KEY_ESCAPE:
		return
	InputMap.action_erase_events(action)
	_add_keys(action,[key])
	if PAD.has(action):
		_add_pad(action)
	bindings[action] = key

## Noms affichés à l'écran quand une manette Xbox est branchée.
const PAD_NAMES := {
	"move_forward": "Stick G", "move_back": "Stick G", "move_left": "Stick G", "move_right": "Stick G",
	"jump": "A", "interact": "X", "fishodex": "↑", "map": "←", "curios": "→", "pause": "Menu",
	"special": "RB", "sprint": "RT", "back": "B", "shoot": "A", "skip_hour": "",
}
## Noms au clavier et à la souris des commandes qui ne sont pas des touches réglables.
const KEY_NAMES := {"back": "Échap", "shoot": "Clic"}


## Bouton de manette (A, B, X ou Y) d'une action, ou -1 : sert aux pastilles de couleur.
func pad_face(action: String) -> int:
	if not PAD.has(action):
		return {"back": JOY_BUTTON_B, "shoot": JOY_BUTTON_A}.get(action, -1)
	for button in PAD[action][0]:
		if button in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y]:
			return button
	return -1


## Nom de la touche (ou du bouton de manette si une manette est branchée) d'une action.
## Accepte aussi « back » (retour, fermer) et « shoot » (tirer à la pêche).
func key_name(action: String) -> String:
	if Pad.showing() and PAD_NAMES.has(action):
		return PAD_NAMES[action]
	if KEY_NAMES.has(action):
		return KEY_NAMES[action]
	var events := InputMap.action_get_events(action)
	if events.is_empty():
		return ""
	if not events[0] is InputEventKey:
		return ""
	var key: Key = events[0].physical_keycode
	return OS.get_keycode_string(key if DisplayServer.get_name() == "headless" else DisplayServer.keyboard_get_keycode_from_physical(key))
