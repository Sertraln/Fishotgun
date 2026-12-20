extends Node
## Réglages globaux et outils partagés (chargé automatiquement sous le nom "Game").

## Facteur d'échelle du monde hérité de la version Ursina (terrain et positions x3).
const WORLD_SCALE := 3.0

## Sensibilité de la souris, en degrés par pixel.
var mouse_sensitivity := 0.15


func _ready() -> void:
	_setup_input_map()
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
	_add_keys("map", [KEY_M])
	_add_keys("special", [KEY_R])
	_add_keys("pause", [KEY_ESCAPE])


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


# --- Progression -----------------------------------------------------------

signal fish_caught(index: int)
signal changed
signal save_failed

var profile := "user://lake.cfg"
const GOALS := [1, 4, 8, 12, 18, 24]
const PRIZES := [100, 250, 450, 700, 1200, 2500]
var claimed := 0
var shells := 0
var catches := 0
var records := {}
var trophies := {}
var pending := {}
var music := 75
var effects := 85
var motion := true
var loaded := false

## Le fusil inflige 5 dégâts au niveau 1, puis 2 de plus par niveau.
var gun_level := 1
## Écailles (la monnaie du jeu).
var scales := 0
## Nombre de poissons de chaque espèce dans l'inventaire (index = position dans FishDB.FISH).
var inventory: Array[int] = []
## Espèces déjà attrapées au moins une fois (pour le Fishodex).
var unlocked: Array[bool] = []


func damage_per_shot() -> int:
	return 5 + 2 * (gun_level - 1)


func reserve(index: int, lake: int, trophy: bool) -> void:
	if not pending.is_empty():
		return
	pending = {"id": FishDB.get_fish(index).id, "lake": lake, "trophy": trophy}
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
	pending.clear()
	add_fish(index, lake, trophy)


func add_fish(index: int, lake := -1, trophy := false) -> void:
	_ensure_inventory()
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
		shells += 1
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


func total_value() -> int:
	var total := 0
	for i in inventory.size():
		total += inventory[i] * int(FishDB.stats(i).price)
	return total


func sell(index := -1) -> void:
	if index == -1:
		scales += total_value()
		inventory.fill(0)
	elif index >= 0 and index < inventory.size() and inventory[index] > 0:
		scales += int(FishDB.stats(index).price)
		inventory[index] -= 1
	else:
		return
	save()


func upgrade_cost() -> int:
	return 100 + 100 * gun_level + 20 * (gun_level - 1) ** 2


func upgrade() -> void:
	if gun_level < 10 and scales >= upgrade_cost():
		scales -= upgrade_cost()
		gun_level += 1
		save()


func claim() -> void:
	if claimed < GOALS.size() and unlocked.count(true) >= GOALS[claimed]:
		scales += PRIZES[claimed]
		shells += 2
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
	scales = maxi(0, int(cfg.get_value("game", "scales", 0)))
	claimed = clampi(int(cfg.get_value("game", "claimed", 0)), 0, GOALS.size())
	shells = maxi(0, int(cfg.get_value("game", "shells", 0)))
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
	cfg.set_value("game", "level", gun_level)
	cfg.set_value("game", "scales", scales)
	cfg.set_value("game", "claimed", claimed)
	cfg.set_value("game", "shells", shells)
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
