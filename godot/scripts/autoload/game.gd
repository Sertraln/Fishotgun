extends Node
## Réglages globaux et outils partagés (chargé automatiquement sous le nom "Game").

## Facteur d'échelle du monde hérité de la version Ursina (terrain et positions x3).
const WORLD_SCALE := 3.0

## Sensibilité de la souris, en degrés par pixel.
var mouse_sensitivity := 0.15
## false : caméra fixe façon Animal Crossing ; true : caméra libre à la souris.
var free_camera := false


func _ready() -> void:
	_setup_input_map()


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
	_add_keys("chat", [KEY_T])
	_add_keys("pause", [KEY_ESCAPE])
	# Touche de test : avance l'heure d'une heure (touche N sur AZERTY comme sur QWERTY).
	_add_keys("skip_hour", [KEY_N])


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


# --- Temps ------------------------------------------------------------------

## Heure du jeu (0 à 24). La partie commence le matin.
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
## Arbres déjà secoués aujourd'hui (on ne trouve qu'une fois par jour).
var shaken_today: Dictionary = {}

signal new_day_started


## Appelé à minuit par le cycle jour/nuit.
func start_new_day() -> void:
	day += 1
	weather = "pluie" if randf() < RAIN_CHANCE else "beau"
	shaken_today.clear()
	new_day_started.emit()


# --- Progression du joueur (sera sauvegardée à l'étape 3) -------------------

signal fish_caught(index: int)

## Niveau du fusil (1 à 10) : 5 dégâts par niveau.
var gun_level := 1
## Écailles (la monnaie du jeu).
## On commence avec 100 écailles pour pouvoir essayer le casino.
var scales := 100
## Coquillages ramassés sur la plage (à vendre à la boutique, étape 3).
var shells := 0
## Nombre de poissons de chaque espèce dans l'inventaire (index = position dans FishDB.FISH).
var inventory: Array[int] = []
## Espèces déjà attrapées au moins une fois (pour le Fishodex).
var unlocked: Array[bool] = []


func damage_per_shot() -> int:
	return 5 * gun_level


func add_fish(index: int) -> void:
	_ensure_inventory()
	inventory[index] += 1
	unlocked[index] = true
	fish_caught.emit(index)


func _ensure_inventory() -> void:
	if inventory.size() != FishDB.count():
		inventory.resize(FishDB.count())
		inventory.fill(0)
		unlocked.resize(FishDB.count())
		unlocked.fill(false)
