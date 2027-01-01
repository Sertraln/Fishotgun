class_name Textes
## Tout ce qui se dit, les quêtes et les objets : ils s'écrivent dans deux fichiers texte, jamais dans le code.
## Leur mode d'emploi est en haut de chacun. Un texte change dès qu'on enregistre le fichier, même jeu lancé.
## tests/textes_run.gd vérifie qu'aucun texte ne manque et qu'aucun ne traîne.

const FILES := ["res://assets/data/textes/dialogues.txt", "res://assets/data/textes/quetes.txt"]
## Une exportation n'emporte ces fichiers que si « *.txt » est dans son filtre.

## On regarde s'ils ont changé une fois par seconde, au plus.
const LISTEN := 1000

## [titre] → {"lines": ce qui se dit, "ask": la question, "answers": les réponses, "fields": les « mot = valeur »}
static var _all := {}
static var _stamp := ""
static var _next := 0
## Ce qui cloche dans les fichiers, dit en clair (hud.gd l'affiche, tant que le jeu n'est pas exporté).
static var faults: PackedStringArray = []


static func has(id: String) -> bool:
	_refresh()
	return _all.has(id)


static func ids() -> Array:
	_refresh()
	return _all.keys()


## Les bulles d'une scène, dans l'ordre. « words » remplit les {mots} du texte.
static func lines(id: String, words := {}) -> PackedStringArray:
	var made := PackedStringArray()
	for line: String in _find(id).lines:
		made.append(_fill(line, words))
	return made if made else PackedStringArray([_lost(id)])


## Une seule bulle : la première, ou celle qu'on demande.
static func one(id: String, words := {}, which := 0) -> String:
	var all: Array = _find(id).lines
	return _fill(all[which], words) if which < all.size() else _lost(id)


## Une des bulles, au hasard.
static func any(id: String) -> String:
	return one(id, {}, randi() % maxi(1, _find(id).lines.size()))


static func question(id: String, words := {}) -> String:
	var made: String = _find(id).ask
	return _fill(made, words) if made else _lost(id)


static func answers(id: String, words := {}) -> PackedStringArray:
	var made := PackedStringArray()
	for line: String in _find(id).answers:
		made.append(_fill(line, words))
	return made if made else PackedStringArray([_lost(id)])


## Ce qui suit « mot = » dans le fichier des quêtes.
static func field(id: String, word: String, words := {}) -> String:
	var fields: Dictionary = _find(id).fields
	return _fill(fields[word], words) if fields.has(word) else _lost("%s, %s" % [id, word])


## « 2 Poisson Roc, 1 Koï Magma » → identifiant du poisson → combien.
static func fish(id: String) -> Dictionary:
	return _fish(_find(id).fields.get("poissons", ""), id)


static func _fish(copy: String, id: String) -> Dictionary:
	var made := {}
	for part in copy.split(",", false):
		var bit := part.strip_edges()
		var many := bit.get_slice(" ", 0)
		var called := bit.trim_prefix(many).strip_edges() if many.is_valid_int() else bit
		var found := FishDB.FISH.find_custom(func(one): return called.to_lower() in [one.name.to_lower(), one.id])
		if found < 0:
			_blame("[%s] : aucun poisson ne s'appelle « %s »." % [id, called])
		else:
			made[FishDB.FISH[found].id] = maxi(1, int(many))
	return made


## {seul|plusieurs} suit le nombre de joueurs ; {ecailles} dessine la pièce.
static func _fill(copy: String, words: Dictionary) -> String:
	if not "{" in copy:
		return copy
	var several := Party.cast().size() > 1
	for bit: RegExMatch in RegEx.create_from_string("\\{([^{}|]*)\\|([^{}|]*)\\}").search_all(copy):
		copy = copy.replace(bit.get_string(), bit.get_string(2 if several else 1))
	return copy.replace("{ecailles}", "\ue000").format(words)


static func _find(id: String) -> Dictionary:
	_refresh()
	if not _all.has(id):
		_blame("Il manque [%s] dans les textes." % id)
	return _all.get(id, {"lines": [], "ask": "", "answers": [], "fields": {}})


static func _lost(id: String) -> String:
	_blame("Il manque du texte pour [%s]." % id)
	return "(texte manquant : %s)" % id


static func _blame(what: String) -> void:
	if not what in faults:
		faults.append(what)
		push_error(what)


## Lit les fichiers la première fois, puis chaque fois qu'ils changent.
static func _refresh() -> void:
	var now := Time.get_ticks_msec()
	if _all and (now < _next or not OS.has_feature("editor")):
		return
	_next = now + LISTEN
	var stamp := str(FILES.map(func(path): return FileAccess.get_modified_time(path)))
	if stamp == _stamp:
		return
	_stamp = stamp
	faults.clear()
	_all = {}
	for path: String in FILES:
		_all.merge(read(FileAccess.get_file_as_string(path), path.get_file()))
	for id: String in _all:
		if _all[id].fields.has("poissons"):
			fish(id)


static func read(copy: String, from := "") -> Dictionary:
	var made := {}
	var now := {}
	var number := 0
	for raw in copy.split("\n"):
		number += 1
		var line := raw.strip_edges().trim_prefix("\ufeff")
		if line == "" or line.begins_with("#"):
			continue
		if line.begins_with("[") and line.ends_with("]"):
			var id := line.substr(1, line.length() - 2).strip_edges()
			if made.has(id) or _all.has(id):
				_blame("%s, ligne %d : [%s] existe déjà." % [from, number, id])
			now = {"lines": [], "ask": "", "answers": [], "fields": {}}
			made[id] = now
		elif now.is_empty():
			_blame("%s, ligne %d : ce texte n'est sous aucun [titre]." % [from, number])
		elif line.begins_with("? "):
			now.ask = line.substr(2).strip_edges()
		elif line.begins_with("- "):
			now.answers.append(line.substr(2).strip_edges())
		elif from == "quetes.txt" and " = " in line:
			now.fields[line.get_slice(" = ", 0).strip_edges()] = line.substr(line.find(" = ") + 3).strip_edges()
		else:
			now.lines.append(line)
	return made
