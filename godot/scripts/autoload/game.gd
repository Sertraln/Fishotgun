extends Node
## Réglages globaux et outils partagés (chargé automatiquement sous le nom "Game").

## Facteur d'échelle du monde hérité de la version Ursina (terrain et positions x3).
const WORLD_SCALE := 3.0

## Sensibilité de la souris, en degrés par pixel.
var mouse_sensitivity := 0.15


func _ready() -> void:
	# Icônes à écrire dans n'importe quel texte du jeu : "\ue000" écaille.
	# Godot garde sa propre copie de la police du projet : il faut passer par ThemeDB.
	ThemeDB.fallback_font.fallbacks = [load("res://assets/font/Icones.ttf")]
	_setup_input_map()
	# Brancher ou débrancher une manette met à jour les commandes affichées.
	Input.joy_connection_changed.connect(func(_device, _on): changed.emit())
	# La dernière partie jouée.
	var last := ConfigFile.new()
	if last.load(_last_slot()) == OK:
		profile = slot_file(clampi(int(last.get_value("slot", "last", 0)), 0, SLOTS - 1))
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
	# M comme sur le clavier du joueur : sa place change entre AZERTY et QWERTY.
	_add_keys("map", [])
	var letter := InputEventKey.new()
	letter.keycode = KEY_M
	InputMap.action_add_event("map", letter)
	_add_keys("map", [KEY_C])
	_add_keys("curios", [KEY_G])
	# A sur un clavier AZERTY, Q sur un QWERTY.
	_add_keys("clac", [KEY_Q])
	_add_keys("skip_hour", [KEY_N])
	_add_keys("bag", [KEY_I, KEY_TAB])
	_add_keys("bait", [KEY_X])
	_add_keys("quests", [KEY_J])
	_add_keys("relire", [KEY_L])
	_add_keys("photo", [KEY_P])
	_add_keys("photo_forward", [KEY_W])
	_add_keys("photo_back", [KEY_S])
	_add_keys("photo_left", [KEY_A])
	_add_keys("photo_right", [KEY_D])
	_add_keys("photo_up", [KEY_SPACE])
	_add_keys("photo_down", [KEY_CTRL])
	_add_keys("photo_filter_back", [KEY_Q])
	_add_keys("photo_filter_next", [KEY_E])
	_add_keys("photo_pose_back", [KEY_UP])
	_add_keys("photo_pose_next", [KEY_DOWN])
	_add_keys("photo_turn_left", [KEY_LEFT])
	_add_keys("photo_turn_right", [KEY_RIGHT])
	_add_keys("photo_hide", [KEY_H])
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
	"clac": [[], [[JOY_AXIS_TRIGGER_LEFT, 1.0]]],
	"sprint": [[], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]]],
	"fishodex": [[JOY_BUTTON_DPAD_UP, JOY_BUTTON_Y], []],
	"map": [[JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_BACK], []],
	"curios": [[JOY_BUTTON_DPAD_RIGHT], []],
	"bait": [[JOY_BUTTON_DPAD_DOWN], []],
	"bag": [[JOY_BUTTON_LEFT_STICK], []],
	# Prend le poisson d'avant ou d'après dans le sac, puis le range (au clavier : les chiffres).
	"hold_prev": [[JOY_BUTTON_LEFT_SHOULDER], []],
	"hold_next": [[JOY_BUTTON_RIGHT_SHOULDER], []],
	"pause": [[JOY_BUTTON_START, JOY_BUTTON_B], []],
	"quests": [[JOY_BUTTON_RIGHT_STICK], []],
	# Mode photo : il s'ouvre par le menu pause, tous les boutons étant pris.
	"photo_forward": [[], [[JOY_AXIS_LEFT_Y, -1.0]]],
	"photo_back": [[], [[JOY_AXIS_LEFT_Y, 1.0]]],
	"photo_left": [[], [[JOY_AXIS_LEFT_X, -1.0]]],
	"photo_right": [[], [[JOY_AXIS_LEFT_X, 1.0]]],
	"photo_up": [[], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]]],
	"photo_down": [[], [[JOY_AXIS_TRIGGER_LEFT, 1.0]]],
	"photo_filter_back": [[JOY_BUTTON_LEFT_SHOULDER], []],
	"photo_filter_next": [[JOY_BUTTON_RIGHT_SHOULDER], []],
	"photo_pose_back": [[JOY_BUTTON_DPAD_UP], []],
	"photo_pose_next": [[JOY_BUTTON_DPAD_DOWN], []],
	"photo_turn_left": [[JOY_BUTTON_DPAD_LEFT], []],
	"photo_turn_right": [[JOY_BUTTON_DPAD_RIGHT], []],
	"photo_hide": [[JOY_BUTTON_Y], []],
	"photo_shoot": [[JOY_BUTTON_A], []],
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
## true : les quêtes en cours sont enroulées à l'écran.
var quests_folded := false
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
## La même prise, avec le lac où elle s'est faite (-1 : aucun).
signal fish_landed(id: String, lake: int)
signal changed
signal save_failed

var profile := "user://lake.cfg"
## Trois parties ; la première garde le fichier d'avant.
const SLOTS := 3
## Valeurs de la section « village » de la sauvegarde. Une nouvelle partie remet PROGRESS à zéro ;
## les réglages et les triches (SETTINGS) restent.
const PROGRESS := ["flame","shells","luck","bag","bag_slots","arms","weapon","best","totals","picked_today","shaken_today","day","weather","rain_from","rain_hours","time_of_day","tutorial_done","ending_seen","curios","shop_gift","discovered","stops","quest","given","cave_open","office_open","gps","baits","bait","fishing_taught","hero","mates","pick_log","fresh","bosses","forms","tale","greeted","eggs","brood","zones","shut","items","computer","story"]
const SETTINGS := ["quests_folded","ambience","fullscreen","bindings","ds_size","outlines","speed_cap","skin","pseudo"]
## Le reste de la progression, rangé ailleurs dans le fichier.
const PROGRESS_GAME := ["scales","catches","records","pending"]
## Espèces découvertes que le joueur n'a pas encore vues dans son Fishodex, de la plus ancienne à la dernière.
var fresh := []
## Variantes déjà attrapées de chaque espèce, une par bit (1 << rang dans FishDB.MUTATIONS). La normale va avec l'espèce.
var forms := {}
## Les boss, par identifiant : 1 une fois vus, 2 une fois battus.
var bosses := {}
var catches := 0
var records := {}
var pending := {}
var music := 75
var effects := 85
var motion := true
var loaded := false
## Record de chaque espèce, en centimètres.
var best := {}
## Trouvailles (easter eggs) déjà examinées, par identifiant.
var curios := {}
## Console de triche, gardé d'une partie à l'autre : limite de vitesse du bhop et modèle du joueur (Player.SKINS).
var speed_cap := true
var skin := "rabbit"
## Le lapin choisi au début (Kin.LIST), et le nom de celui qui le joue.
var hero := "pruneau"
## Ceux de P2, P3 et P4 la dernière fois qu'ils ont joué (party.gd).
var mates := []
## Les gestes de chacun pendant le choix du lapin (hero_pick.gd), rejoués à la fin.
var pick_log := []
var pseudo := "Joueur 1"
var totals := {}
var picked_today := {}
var ambience := 70
var tutorial_done := false
## La leçon de pêche a été montrée (scripts/fishing/fish_lesson.gd).
var fishing_taught := false
## Lacs révélés par leur arrêt de bus : false = la carte ne l'a pas encore montré, true = découvert sur la carte.
var discovered := {}
## Arrêts du Fishobus trouvés à pied, par identifiant.
var stops := {}
## Zones ouvertes, par nom (Pays.NAMES) ; toutes fermées au début, sauf le centre. Chacune a ses grandes portes
## (scripts/portes.gd), qui s'ouvrent avec un objet.
var zones := {}
## Les portes du volcan restées fermées depuis que la zone est ouverte, par numéro (Pays.GATES) : chacune veut son tour de clé.
var shut := {}
## Les objets de l'histoire qu'on a, par identifiant : les [objet.…] de quetes.txt.
var items := {}
## L'histoire de chaque zone (scripts/conte.gd) : « glace » → son étape, « glace.ter » → ce qu'on y a déjà fait.
var story := {}
## L'ordinateur de Papa, au terrier (scripts/pc_papa.gd). SEEN : on a regardé la neige à l'écran ; WATCHED : la disquette 1.
enum { SHEET, BARE, LIT, SEEN, WATCHED }
var computer := SHEET
## La scène de fin se lance d'elle-même la première fois que le Fishodex est complet.
var ending_seen := false
## Clin d'œil Postal 2 : chat au bout du fusil (miaule à chaque tir). Pas enregistré :
## il se rééquipe depuis le carnet à chaque lancement du jeu.
var cat_gun := false
## Appâts offerts à la première entrée dans la boutique.
var shop_gift := false
## Le scarabée explorateur (scripts/beetle.gd) : étape de ses demandes, et poissons déjà remis
## pour celle en cours, par identifiant.
var quest := 0
var given := {}
## Version de l'histoire du volcan dans la sauvegarde : avant la 1, Scarabert donnait lui-même sa pioche.
var tale := 1
## Scarabienvenue a souhaité la bienvenue (scripts/scarab_town.gd).
var greeted := false
## Les œufs de phénix (scripts/phoenix.gd), par identifiant : 1 trouvé, 2 remis au vieux Scarabosse. Et où en est sa
## demande : 0 pas encore faite, 1 acceptée, 2 les cinq sont éclos et la plume est à nous.
var eggs := {}
var brood := 0
## L'entrée de la Cœlacave est dégagée.
var cave_open := false
## Le videur a décroché le cordon du Bureau ; le GPS du Don, qui montre le Terminus, est en poche.
var office_open := false
var gps := false
var fullscreen := false
## Rendu façon DS : côté d'un gros pixel dans une fenêtre de 720 lignes (0 = désactivé). Voir DSScreen.
var ds_size := 2.0
## Contours noirs autour des personnages, des objets et du Fishobus.
var outlines := true
var bindings := {}
var _elapsed := 0.0
var _save_planned := false

## Un objet de l'histoire entre dans la partie (quetes.txt).
func gain(item: String) -> void:
	items[item] = true
	save()


func zone_open(which: int) -> bool:
	return which in [Pays.CENTRE, Pays.MER] or zones.has(Pays.NAMES[which])


func _process(delta: float) -> void:
	if not loaded or Music.mode == Music.Mode.MENU:
		return
	_elapsed += delta
	if _elapsed > 45.0:
		save()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and loaded:
		save()


## À tous les joueurs, sur le même écran comme en ligne : la bourse, les armes et ce qu'on améliore.
## Écailles (la monnaie du jeu).
var scales := 100
## Armes possédées et leur niveau (voir scripts/weapons.gd). Au début, rien : c'est le marchand qui offre la lance (hud.gd).
var arms := {}
var luck := 0
var bag_slots := 3
## Ce que vaut une trouvaille de plage.
const SHELL := 25
## Ce que vaut une prise, et ce que coûtent les appâts et la trempe, de 1 à 4 joueurs. À quatre, la bourse commune se
## remplirait quatre fois plus vite : les armes gardent leur prix, et l'équipe avance à peine plus vite qu'un joueur seul
## (x1,2 à deux, x1,35 à trois, x1,4 à quatre), parce que tout le monde ne pêche pas tout le temps.
const SHARES := [1.0, 0.6, 0.45, 0.35]


func share() -> float:
	return SHARES[clampi(maxi(Party.size(), Net.team.size()), 1, SHARES.size()) - 1]


## Les affaires d'un joueur : son sac, ses appâts, et l'arme qu'il a choisi de tenir. Le reste est commun.
class Kit:
	var weapon := ""
	## Le sac : une prise par case, {"id", "cm", "mut"}.
	var bag: Array = []
	## Case du poisson que le lapin porte à bout de bras, ou -1.
	var held := -1
	var shells := 0
	## Appâts en boîte (scripts/baits.gd), par identifiant, et celui qu'on lancera.
	var baits := {"ver": 5}
	var bait := "ver"
	## Prises que l'arme, trempée dans la lave par Scarabraise, fera encore brûlante.
	var flame := 0

const KIT := ["shells","bag","weapon","baits","bait","flame"]
## Une trempe : combien de prises, combien de fois plus de dégâts, et son prix.
const FLAME_USES := 5
const FLAME_BOOST := 1.5
const FLAME_PRICE := 300
## Prix des cases suivantes : le sac va de 3 à 9 places.
const BAG_COSTS := [200, 500, 1000, 2000, 3500, 6000]
## Les affaires de P1 à P4, et de qui l'on parle : world.player, celui qui agit, ou le temps d'un appel (as_player).
var kits: Array[Kit] = [Kit.new(), Kit.new(), Kit.new(), Kit.new()]
var whose := 0
var weapon: String:
	get: return kits[whose].weapon
	set(v): kits[whose].weapon = v
var bag: Array:
	get: return kits[whose].bag
	set(v): kits[whose].bag = v
var held: int:
	get: return kits[whose].held
	set(v): kits[whose].held = v
var shells: int:
	get: return kits[whose].shells
	set(v): kits[whose].shells = v
var baits: Dictionary:
	get: return kits[whose].baits
	set(v): kits[whose].baits = v
var bait: String:
	get: return kits[whose].bait
	set(v): kits[whose].bait = v
var flame: int:
	get: return kits[whose].flame
	set(v): kits[whose].flame = v
## Annonce à afficher en entrant dans le village (ancienne sauvegarde convertie).
var notice := ""
## Espèces déjà attrapées au moins une fois (pour le Fishodex).
var unlocked: Array[bool] = []


## Fait quelque chose avec les affaires de ce joueur. Sans « await » dedans : les autres jouent en même temps.
func as_player(seat: int, what: Callable) -> Variant:
	var was := whose
	whose = seat
	var said: Variant = what.call()
	whose = was
	return said


## Les armes sont à tous : qui n'en a pas en main prend la lance, si le marchand l'a donnée.
func equip_all() -> void:
	for kit in kits:
		if not arms.has(kit.weapon):
			kit.weapon = "lance" if arms.has("lance") else ""


# --- En ligne, la partie de P1 ----------------------------------------------------

## Toute l'avancée de P1, que suivent ceux qui le rejoignent (net.gd, scripts/common.gd). Le reste est à chacun.
const COMMON := ["scales","arms","luck","bag_slots","catches","best","totals","forms","records","unlocked","curios","shop_gift","tutorial_done","discovered","stops","quest","given","cave_open","office_open","gps","bosses","greeted","eggs","brood","zones","shut","items","computer","story","ending_seen","picked_today","shaken_today"]
## On joue dans la partie d'un ami : la progression en mémoire est la sienne, et n'entre jamais dans ma sauvegarde.
## Seul load_profile() en revient, en relisant la mienne.
var guest := false
## Mes affaires quand je joue chez un ami, à part de celles de ma partie.
var satchel := Kit.new()


## L'avancée en ce moment, à part : la changer ne change rien au jeu.
func common() -> Dictionary:
	var all := {}
	for key: String in COMMON:
		all[key] = get(key)
	# Par identifiant, comme dans la sauvegarde.
	all.unlocked = {}
	for i in unlocked.size():
		if unlocked[i]:
			all.unlocked[FishDB.get_fish(i).id] = true
	return all.duplicate(true)


func follow_common(all: Dictionary) -> void:
	for key: String in COMMON:
		if key != "unlocked":
			set(key, all[key].duplicate() if all[key] is Dictionary else all[key])
	for i in unlocked.size():
		var id: String = FishDB.get_fish(i).id
		if all.unlocked.has(id) and not unlocked[i] and not id in fresh:
			fresh.append(id)
		unlocked[i] = all.unlocked.has(id)
	equip_all()
	changed.emit()


## J'entre dans la partie de P1, avec mes affaires à moi.
func visit(all: Dictionary, today: int) -> void:
	guest = true
	whose = 0
	kits = [satchel, Kit.new(), Kit.new(), Kit.new()]
	pending = {}
	pick_log = []
	day = today
	follow_common(all)
	# Ce qu'on savait déjà là-bas n'est pas nouveau.
	fresh = []
	changed.emit()


func reserve(index: int, lake: int, size := 1.0, mut := 0) -> void:
	if not pending.is_empty():
		return
	var info := FishDB.get_fish(index)
	pending = {"id": info.id, "lake": lake, "cm": maxi(1, roundi(info.cm * size)), "mut": mut}
	save()


func pending_index() -> int:
	return FishDB.index_of(pending.get("id", ""))


func collect() -> void:
	var index := pending_index()
	if index < 0:
		return
	var fish := pending.duplicate()
	pending.clear()
	add_fish(index, int(fish.lake), int(fish.cm), int(fish.mut))


## Les boss ne comptent pas : l'histoire les donne tous, ce qui reste à compléter, c'est la pêche.
func dex_complete() -> bool:
	_ensure_dex()
	return range(unlocked.size()).all(func(i): return unlocked[i] or FishDB.is_boss(i))


## Cette variante est-elle au Fishodex ? Une prise, quelle qu'elle soit, donne aussi la normale.
func has_form(index: int, mut: int) -> bool:
	return unlocked[index] and (mut == 0 or int(forms.get(FishDB.get_fish(index).id, 0)) & 1 << mut != 0)


## Le Fishodex en pour cent : 100 quand chaque espèce y est, sous n'importe quelle variante, puis jusqu'à 200 avec toutes
## les variantes. Les boss n'en ont pas, et ne comptent pas (dex_complete).
func dex_percent() -> int:
	_ensure_dex()
	var all := range(unlocked.size()).filter(func(i): return not FishDB.is_boss(i))
	var known := all.filter(func(i): return unlocked[i]).size()
	if known < all.size():
		return known * 100 / all.size()
	var found: int = all.reduce(func(sum, i): return sum + [1, 2, 3].filter(func(mut): return has_form(i, mut)).size(), 0)
	return 100 + found * 100 / (all.size() * 3)


func add_fish(index: int, lake: int, cm: int, mut := 0) -> void:
	bag.append({"id": FishDB.get_fish(index).id, "cm": cm, "mut": mut})
	record_fish(index, lake, cm, mut)


## Un boss battu ne tient pas dans un sac : il entre au Fishodex comme un trophée.
func beat_boss(id: String) -> void:
	bosses[id] = 2
	var index := FishDB.index_of(id)
	record_fish(index, -1, FishDB.get_fish(index).cm)


func record_fish(index: int, lake: int, cm: int, mut := 0) -> void:
	_ensure_dex()
	var id_fish: String = FishDB.get_fish(index).id
	if mut and unlocked[index] and not has_form(index, mut) and not id_fish in fresh:
		# Une variante de plus sur une espèce connue : la fiche est à revoir.
		fresh.append(id_fish)
	if mut:
		forms[id_fish] = int(forms.get(id_fish, 0)) | 1 << mut
	best[id_fish] = maxi(int(best.get(id_fish,0)), cm)
	totals[id_fish] = int(totals.get(id_fish,0))+1
	if not unlocked[index]:
		fresh.append(id_fish)
	unlocked[index] = true
	catches += 1
	if lake >= 0:
		records[str(lake)] = lake_count(lake) + 1
	save()
	fish_caught.emit(index)
	fish_landed.emit(id_fish, lake)


func lake_count(lake: int) -> int:
	return int(records.get(str(lake), 0))


## Nom du lac. Ceux du volcan et de la Banquise se cachent sous les nuages, comme la grotte derrière ses éboulis.
func lake_name(lake: int) -> String:
	if lake == FishDB.COELACAVE:
		return "La Cœlacave" if cave_open else "???"
	return "???" if FishDB.SHROUDS.has(lake) and not discovered.has(lake) else FishDB.LAKES[lake][0]


## Nom d'une zone du Fishodex, caché tant qu'on n'a vu aucun de ses lacs.
func zone_name(zone: int) -> String:
	return FishDB.ZONES[zone][0] if zone == FishDB.Zone.VILLAGE or FishDB.ZONES[zone][1].any(func(lake): return discovered.has(lake)) else "???"


func bag_full() -> bool:
	return bag.size() >= bag_slots


func _ensure_dex() -> void:
	if unlocked.size() != FishDB.count():
		unlocked.resize(FishDB.count())
		unlocked.fill(false)


## Une prise vaut plus que sa taille : x2 en longueur rapporte presque x3.
func price(fish: Dictionary) -> int:
	var i := FishDB.index_of(fish.id)
	var size := float(fish.cm) / float(FishDB.get_fish(i).cm)
	return maxi(1, roundi(FishDB.stats(i).price * pow(size, 1.5) * FishDB.MUTATIONS[fish.mut].value * share()))

func total_value() -> int:
	var total := roundi(SHELL * share()) * shells
	for fish in bag:
		total += price(fish)
	return total

## Vend une case du sac, ou tout (coquillages compris) avec -1.
func sell(slot := -1) -> void:
	if slot == -1:
		scales += total_value()
		shells = 0
		bag.clear()
		held = -1
	elif slot < bag.size():
		scales += price(bag[slot])
		_drop(slot)
	else:
		return
	Music.sfx("coins")
	save()

## Remet un poisson à l'eau.
func release(slot: int) -> void:
	if slot in range(bag.size()):
		_drop(slot)
		save()

func _drop(slot: int) -> void:
	bag.remove_at(slot)
	if held == slot:
		held = -1
	elif held > slot:
		held -= 1

## Ce que demande Scarabert à chaque étape : de quoi faire la pioche, un morceau à la fois, puis (AT_FORGE) d'aller la
## forger chez Scarabraise, puis le cœlacanthe. À QUEST_DONE, le gué est sorti de l'eau.
## Les poissons et leur nombre se changent dans quetes.txt.
const STEPS := ["debut", "fer", "feu", "manche", "forge", "dormeur", "fini"]
const AT_FORGE := 4
const QUEST_DONE := 6

## Ce qu'il demande à cette étape : identifiant → nombre.
func wanted(step := quest) -> Dictionary:
	return Textes.fish("scarabert." + STEPS[step])


## Ce qu'il attend encore : identifiant → nombre.
func quest_left() -> Dictionary:
	var left := {}
	var all := wanted()
	for id: String in all:
		var n: int = all[id] - int(given.get(id, 0))
		if n > 0:
			left[id] = n
	return left

## Cases du sac qu'on peut lui donner, les prises les moins chères d'abord.
func quest_slots() -> Array[int]:
	var left := quest_left()
	var order := range(bag.size())
	order.sort_custom(func(a, b): return price(bag[a]) < price(bag[b]))
	var slots: Array[int] = []
	for i: int in order:
		if left.get(bag[i].id, 0) > 0:
			left[bag[i].id] -= 1
			slots.append(i)
	return slots

## Lui remet ces poissons ; renvoie true si l'étape est finie.
func hand_over() -> bool:
	var slots := quest_slots()
	slots.sort()
	slots.reverse()
	for i in slots:
		given[bag[i].id] = int(given.get(bag[i].id, 0)) + 1
		_drop(i)
	var complete: bool = quest in range(1, QUEST_DONE) and quest_left().is_empty()
	if complete:
		quest += 1
		given = {}
	save()
	return complete

func has_pickaxe() -> bool:
	return quest > AT_FORGE


## Scarabraise a forgé la pioche avec les trois morceaux.
func forge_pickaxe() -> void:
	quest = AT_FORGE + 1
	given = {}
	save()


## Une prise, ou un boss battu : l'arme trempée refroidit d'un cran.
func cool_down() -> void:
	flame = maxi(0, flame - 1)

## Prend ce poisson dans les bras, ou le range s'il y est déjà.
func hold(slot: int) -> void:
	held = slot if slot in range(bag.size()) and slot != held else -1
	changed.emit()

## Prix d'un article annexe, ou -1 s'il n'y en a plus à vendre.
func cost(what: String) -> int:
	match what:
		"luck": return (luck+1)*500 if luck < 5 else -1
		"flame": return roundi(FLAME_PRICE * share()) if flame < FLAME_USES else -1
		"bag": return BAG_COSTS[bag_slots-3] if bag_slots-3 < BAG_COSTS.size() else -1
	return roundi(Baits.LIST[what].price * share()) if Baits.LIST.has(what) and what != Baits.FREE else -1

func buy(what: String) -> void:
	var due := cost(what)
	if due < 0 or scales < due:
		return
	scales -= due
	match what:
		"luck": luck += 1
		"bag": bag_slots += 1
		"flame": flame = FLAME_USES
		_:
			baits[what] = int(baits.get(what, 0)) + Baits.LIST[what].pack
			bait = what
	Music.sfx("coins")
	save()


## Achète l'arme, ou son niveau suivant.
func upgrade(id: String) -> void:
	var due := Weapons.cost(id)
	if due < 0 or scales < due or Weapons.waits_for(id):
		return
	scales -= due
	arms[id] = int(arms.get(id, 0)) + 1
	if arms[id] == 1:
		weapon = id
	Music.sfx("coins")
	save()


## Le cadeau du marchand.
func give_lance() -> void:
	arms.get_or_add("lance", 1)
	weapon = "lance"
	equip_all()
	tutorial_done = true
	save()


func equip(id: String) -> void:
	if arms.has(id):
		weapon = id
		save()


## Le nom commun aux trois fichiers : « lake.cfg », « lake_2.cfg », « lake_3.cfg ».
func _root_name() -> String:
	return profile.trim_suffix(".cfg").trim_suffix("_2").trim_suffix("_3")


func _last_slot() -> String:
	return _root_name() + "_slot.cfg"


func slot_file(i: int) -> String:
	return _root_name() + ("_%d.cfg" % (i + 1) if i else ".cfg")


## La partie ouverte, de 0 à 2.
func slot() -> int:
	return maxi(0, range(SLOTS).find_custom(func(i): return slot_file(i) == profile))


## Ce qu'il y a dans cette partie, sans l'ouvrir ; vide si elle attend encore son histoire.
func peek(i: int) -> Dictionary:
	var blank: Node = get_script().new()
	var seen := {"hero": hero, "mates": mates, "day": day, "scales": scales, "species": unlocked.count(true)}
	var found := started()
	if i != slot():
		var cfg := _read(slot_file(i))
		for key in ["hero", "mates", "day"]:
			seen[key] = cfg.get_value("village", key, blank.get(key))
		seen.scales = cfg.get_value("game", "scales", blank.scales)
		seen.species = 0
		if cfg.has_section("dex"):
			seen.species = Array(cfg.get_section_keys("dex")).filter(func(id): return cfg.get_value("dex", id) == true).size()
		found = seen.species > 0 or PROGRESS.any(func(key): return cfg.get_value("village", key, blank.get(key)) != blank.get(key)) \
			or PROGRESS_GAME.any(func(key): return cfg.get_value("game", "lakes" if key == "records" else key, blank.get(key)) != blank.get(key))
	blank.free()
	return seen if found else {}


## Change de partie. Les réglages sont ceux du joueur, pas de la partie : ils le suivent.
func open_slot(i: int) -> void:
	if i == slot() and guest:
		load_profile()
	elif i != slot():
		save()
		var cfg := _read(slot_file(i))
		_put_settings(cfg)
		profile = slot_file(i)
		_write(cfg)
		cat_gun = false
		notice = ""
		Dialogue.past.clear()
		load_profile()
	var last := ConfigFile.new()
	last.load(_last_slot())
	if int(last.get_value("slot", "last", 0)) != i:
		last.set_value("slot", "last", i)
		last.save(_last_slot())


func erase_slot(i: int) -> void:
	if i == slot():
		new_game()
		return
	var mine := profile
	var cfg := ConfigFile.new()
	_put_settings(cfg)
	profile = slot_file(i)
	_write(cfg)
	profile = mine


## Y a-t-il une partie à continuer ? Vrai dès que la progression n'est plus celle du départ.
func started() -> bool:
	var blank: Node = get_script().new()
	var differs := func(key): return (kits[0] if key in KIT else self).get(key) != blank.get(key)
	var found := (PROGRESS + PROGRESS_GAME).any(differs) or unlocked.has(true)
	blank.free()
	return found


## Nouvelle partie : toute la progression revient aux valeurs de départ déclarées dans ce script.
func new_game() -> void:
	var blank: Node = get_script().new()
	for key in PROGRESS + PROGRESS_GAME + ["notice", "cat_gun"]:
		if not key in KIT:
			set(key, blank.get(key))
	kits = blank.kits
	satchel = blank.satchel
	blank.free()
	unlocked.fill(false)
	save()


func _read(file: String) -> ConfigFile:
	var cfg := ConfigFile.new()
	if cfg.load(file) != OK:
		cfg = ConfigFile.new()
		cfg.load(file + ".bak")
	return cfg


func load_profile() -> void:
	_ensure_dex()
	whose = 0
	guest = false
	var cfg := _read(profile)
	for i in FishDB.count():
		var id: String = FishDB.get_fish(i).id
		unlocked[i] = int(cfg.get_value("bag", id, 0)) > 0 or cfg.get_value("dex", id, false) == true
	fresh = (cfg.get_value("village", "fresh", []) as Array).filter(func(id): return FishDB.index_of(id) >= 0)
	catches = maxi(0, int(cfg.get_value("game", "catches", 0)))
	records = cfg.get_value("game", "lakes", {})
	pending = cfg.get_value("game", "pending", {})
	if pending_index() < 0 or not FishDB.is_lake(int(pending.get("lake", -1))):
		pending.clear()
	elif not pending.has("cm"):
		pending.cm = _legacy_cm(pending.id, pending.get("length", 100))
		pending.mut = 0
	music = clampi(int(cfg.get_value("audio", "music", 75)), 0, 100)
	effects = clampi(int(cfg.get_value("audio", "effects", 85)), 0, 100)
	mouse_sensitivity = clampf(float(cfg.get_value("input", "mouse", 0.15)), 0.04, 0.4)
	motion = cfg.get_value("input", "motion", true) == true
	for key in ["best","totals","picked_today","shaken_today","bindings","curios","discovered","stops","given","bosses","forms","eggs","zones","shut","items","story"]:
		var value: Variant = cfg.get_value("village",key,{})
		set(key,value if value is Dictionary else {})
	# Avant, il suffisait d'entrer dans une région pour en chasser les nuages : ses lacs étaient notés « false ».
	discovered = discovered.keys().filter(func(lake): return discovered[lake] == true).reduce(func(all, lake): all[lake] = true; return all, {})
	# Les lacs d'un arrêt déjà trouvé sont connus.
	for i in FishDB.LAKES:
		if stops.has(FishDB.LAKES[i][3]) and not discovered.has(i):
			discovered[i] = true
	quest = clampi(int(cfg.get_value("village","quest",0)),0,QUEST_DONE)
	if int(cfg.get_value("village","tale",0)) < 1:
		# Il demandait tout d'un coup : ce qui lui a déjà été remis compte pour les nouvelles étapes.
		var stones := int(given.get("poisson_pierre",0))
		quest = [0, 1 if stones < 2 else 3 if given.has("koi_magma") else 2, AT_FORGE + 1, QUEST_DONE][mini(quest,3)]
		given = {"poisson_pierre": stones} if quest == 1 and stones else {}
	brood = clampi(int(cfg.get_value("village","brood",0)),0,2)
	computer = clampi(int(cfg.get_value("village","computer",0)),SHEET,WATCHED)
	# Battu avant que les portes existent : sa braise est à nous quand même.
	if int(bosses.get("croque_magma",0)) == 2:
		items.braise = true
	# La lanterne de venin est devenue la lampe du casque.
	if items.erase("lanterne"):
		items.casque = true
	scales = maxi(0, int(cfg.get_value("game", "scales", 100)))
	luck = 0
	bag_slots = 3
	arms = {}
	satchel = Kit.new()
	kits = [satchel, Kit.new(), Kit.new(), Kit.new()]
	_load_kit(cfg, "away")
	kits[0] = Kit.new()
	for i in kits.size():
		as_player(i, _load_kit.bind(cfg, "village" if i == 0 else "p%d" % (i + 1)))
	if cfg.has_section_key("game","level") and not cfg.has_section_key("village","arms"):
		_convert(cfg)
	for i in FishDB.count():
		var id: String = FishDB.get_fish(i).id
		if unlocked[i]:
			totals.get_or_add(id, 1)
			best.get_or_add(id, FishDB.get_fish(i).cm)
	# Les variantes ne se notaient pas avant : celles qui sont encore dans un sac comptent.
	for kit in kits:
		for fish in kit.bag:
			if fish.mut:
				forms[fish.id] = int(forms.get(fish.id, 0)) | 1 << int(fish.mut)
	# Rien pêché et jamais parlé au marchand : sa lance attend encore à la boutique.
	if catches == 0 and pending.is_empty() and cfg.get_value("village","tutorial_done",false) != true and arms.keys() in [[], ["lance"]]:
		arms = {}
		weapon = ""
	else:
		arms.get_or_add("lance", 1)
		weapon = str(cfg.get_value("village","weapon","fusil"))
		if not arms.has(weapon):
			weapon = "lance"
	equip_all()
	ambience = clampi(int(cfg.get_value("village","ambience",70)),0,100)
	# Anciennes sauvegardes : niveaux 0 à 4, gardés seulement si la jauge avait été touchée.
	var old := 1
	if cfg.get_value("village","ds_chosen",false) == true:
		old = clampi(int(cfg.get_value("village","ds_level",1)),0,4)
	ds_size = clampf(float(cfg.get_value("village","ds_size",old + 1 if old > 0 else 0)),0.0,DSScreen.COARSEST)
	outlines = cfg.get_value("village","outlines",true) == true
	speed_cap = cfg.get_value("village","speed_cap",true) == true
	skin = str(cfg.get_value("village","skin","rabbit"))
	hero = str(cfg.get_value("village","hero","pruneau"))
	mates = (cfg.get_value("village","mates",[]) as Array).filter(func(id): return Kin.LIST.any(func(one): return one.id == id)).slice(0, 3)
	pick_log = (cfg.get_value("village","pick_log",[]) as Array).filter(HeroPick.sound)
	Party.settle.call_deferred()
	pseudo = str(cfg.get_value("village","pseudo","Joueur 1")).left(14)
	time_of_day = fposmod(float(cfg.get_value("village","time_of_day",9.0)),24.)
	day = maxi(1,int(cfg.get_value("village","day",1)))
	weather = cfg.get_value("village","weather","beau")
	rain_from = float(cfg.get_value("village","rain_from",0.0))
	rain_hours = clampf(float(cfg.get_value("village","rain_hours",0.0)), 0.0, 6.0)
	for key in ["tutorial_done","fishing_taught","fullscreen","ending_seen","shop_gift","cave_open","office_open","gps","greeted","quests_folded"]:
		set(key,cfg.get_value("village",key,false) == true)
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	# Commandes retirées depuis.
	for gone in ["weapon", "special"]:
		bindings.erase(gone)
	for action in bindings:
		rebind(action,bindings[action])
	loaded = true
	Music.apply_volume()
	changed.emit()


## Les affaires d'un joueur : celles de P1 sont restées là où elles étaient avant la coop. Avant, chacun avait aussi sa
## bourse et ses armes : elles rejoignent celles de tous, sans que rien ne se perde.
func _load_kit(cfg: ConfigFile, part: String) -> void:
	scales += maxi(0, int(cfg.get_value(part, "scales", 100)) - 100)
	luck = maxi(luck, clampi(int(cfg.get_value(part,"luck",0)),0,5))
	bag_slots = maxi(bag_slots, clampi(int(cfg.get_value(part,"bag_slots",3)),3,3+BAG_COSTS.size()))
	shells = maxi(0,int(cfg.get_value(part,"shells",0)))
	flame = clampi(int(cfg.get_value(part,"flame",0)),0,FLAME_USES)
	var box: Variant = cfg.get_value(part,"baits",{"ver": 5})
	baits = {}
	for id in Baits.LIST:
		if box is Dictionary and id != Baits.FREE and int(box.get(id,0)) > 0:
			baits[id] = int(box[id])
	bait = str(cfg.get_value(part,"bait","ver"))
	if not Baits.LIST.has(bait) or not Baits.owned(bait):
		bait = Baits.FREE
	for fish in cfg.get_value(part,"bag",[]):
		if fish is Dictionary and FishDB.index_of(str(fish.get("id",""))) >= 0:
			bag.append({"id": str(fish.id), "cm": maxi(1,int(fish.get("cm",1))), "mut": clampi(int(fish.get("mut",0)),0,3)})
	var owned: Variant = cfg.get_value(part,"arms",{})
	for id in Weapons.LIST:
		if owned is Dictionary and int(owned.get(id,0)) > 0:
			arms[id] = clampi(int(owned[id]), int(arms.get(id,0)), Weapons.MAX_LEVEL)
	weapon = str(cfg.get_value(part,"weapon",""))


## Anciennes sauvegardes : longueurs notées en pour cent.
func _legacy_cm(id: String, percent: int) -> int:
	return maxi(1, roundi(FishDB.get_fish(FishDB.index_of(id)).cm * percent / 100.0))


## Sauvegarde d'avant les armes et le sac à cases : le fusil garde sa progression (10 niveaux
## ramenés à 7), les meilleures prises restent dans le sac et le surplus est payé à son prix.
func _convert(cfg: ConfigFile) -> void:
	arms.fusil = clampi(ceili(int(cfg.get_value("game","level",1)) * 0.7), 1, Weapons.MAX_LEVEL)
	for id: String in best:
		if FishDB.index_of(id) >= 0:
			best[id] = _legacy_cm(id, int(best[id]))
	var lengths: Variant = cfg.get_value("village","sizes",{})
	for i in FishDB.count():
		var id: String = FishDB.get_fish(i).id
		var known: Variant = lengths.get(id,[]) if lengths is Dictionary else []
		for n in clampi(int(cfg.get_value("bag",id,0)),0,999999):
			bag.append({"id": id, "cm": _legacy_cm(id, int(known[n]) if known is Array and n < known.size() else 100), "mut": 0})
	bag.sort_custom(func(a, b): return price(a) > price(b))
	if bag.size() > bag_slots:
		var paid := 0
		for fish in bag.slice(bag_slots):
			paid += price(fish)
		notice = "Le sac n'a plus que %d places : %d prises vendues pour %s \ue000." % [bag_slots, bag.size() - bag_slots, Ink.short(paid)]
		scales += paid
		bag.resize(bag_slots)


## Enregistre dans une demi-seconde : une jauge qu'on fait glisser n'écrit le fichier qu'une fois.
func save_soon() -> void:
	if _save_planned:
		return
	_save_planned = true
	await get_tree().create_timer(0.5, true).timeout
	_save_planned = false
	save()


func save() -> void:
	if not loaded:
		return
	if guest:
		_save_guest()
		return
	var cfg := ConfigFile.new()
	for i in FishDB.count():
		cfg.set_value("dex", FishDB.get_fish(i).id, unlocked[i])
	_elapsed = 0
	for key in PROGRESS:
		cfg.set_value("village",key,kits[0].get(key) if key in KIT else get(key))
	for i in range(1, kits.size()):
		_put_kit(cfg, "p%d" % (i + 1), kits[i])
	_put_kit(cfg, "away", satchel)
	_put_settings(cfg)
	cfg.set_value("game", "scales", scales)
	cfg.set_value("game", "catches", catches)
	cfg.set_value("game", "lakes", records)
	cfg.set_value("game", "pending", pending)
	changed.emit()
	_write(cfg)


## Chez un ami, la partie en mémoire est la sienne : dans ma sauvegarde, seules mes affaires de voyage et mes réglages changent.
func _save_guest() -> void:
	_elapsed = 0
	changed.emit()
	var cfg := _read(profile)
	_put_kit(cfg, "away", satchel)
	_put_settings(cfg)
	_write(cfg)


func _put_kit(cfg: ConfigFile, part: String, kit: Kit) -> void:
	for key in KIT:
		cfg.set_value(part, key, kit.get(key))


func _put_settings(cfg: ConfigFile) -> void:
	for key in SETTINGS:
		cfg.set_value("village", key, get(key))
	cfg.set_value("audio", "music", music)
	cfg.set_value("audio", "effects", effects)
	cfg.set_value("input", "mouse", mouse_sensitivity)
	cfg.set_value("input", "motion", motion)


## L'ancien fichier devient la copie de secours ; il n'est remplacé qu'une fois le nouveau bien écrit.
func _write(cfg: ConfigFile) -> void:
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
	Party.wire()
	bindings[action] = key

## Noms affichés à l'écran quand une manette Xbox est branchée.
const PAD_NAMES := {
	"move_forward": "Stick G", "move_back": "Stick G", "move_left": "Stick G", "move_right": "Stick G",
	"jump": "A", "interact": "X", "fishodex": "↑", "map": "←", "curios": "→", "pause": "Menu",
	"sprint": "RT", "clac": "LT", "back": "B", "shoot": "A", "skip_hour": "",
	"bait": "↓", "bag": "L3", "hold_prev": "LB", "hold_next": "RB", "quests": "R3",
}
## Ce qui s'écrit autrement sur les manettes PlayStation et Switch, dans l'ordre de Pad.Kind.
const PAD_WORDS := [{},
	{"A": "Croix", "B": "Rond", "X": "Carré", "Y": "Triangle", "LB": "L1", "RB": "R1", "LT": "L2", "RT": "R2", "Menu": "Options"},
	{"A": "B", "B": "A", "X": "Y", "Y": "X", "LB": "L", "RB": "R", "LT": "ZL", "RT": "ZR", "Menu": "+"}]


## Le nom Xbox d'un bouton, comme il est écrit sur la manette tenue.
func pad_word(xbox: String, kind := Pad.kind()) -> String:
	return PAD_WORDS[kind].get(xbox, xbox)


## Noms au clavier et à la souris des commandes qui ne sont pas des touches réglables.
const KEY_NAMES := {"back": "Échap", "shoot": "Clic gauche"}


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
func key_name(action: String, pad := Pad.showing()) -> String:
	if pad and PAD_NAMES.has(action):
		return pad_word(PAD_NAMES[action])
	if KEY_NAMES.has(action):
		return KEY_NAMES[action]
	var events := InputMap.action_get_events(action)
	if events.is_empty():
		return ""
	if not events[0] is InputEventKey:
		return ""
	var key: Key = events[0].physical_keycode
	if key == KEY_NONE:
		return OS.get_keycode_string(events[0].keycode)
	return OS.get_keycode_string(key if DisplayServer.get_name() == "headless" else DisplayServer.keyboard_get_keycode_from_physical(key))
