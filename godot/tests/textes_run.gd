extends SceneTree
## godot --headless --script res://tests/textes_run.gd
## Les fichiers de textes : rien ne cloche, chaque texte demandé par le jeu existe, et aucun ne traîne sans servir.

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var texts = load("res://scripts/textes.gd")
	# Le lecteur lui-même.
	var all: Dictionary = texts.read("# note\n[a.b]\n# note\nSalut {seul|vous tous} !\nDeux.\n? Ça va ?\n- Oui\n- Non\n[c.d]\nnom = Une clé = oui\n", "quetes.txt")
	assert(all["a.b"].lines.size() == 2 and all["a.b"].ask == "Ça va ?" and all["a.b"].answers.size() == 2, str(all))
	assert(all["c.d"].fields.nom == "Une clé = oui", str(all))
	assert(texts.lines("ordinateur.neige").size() == 1)
	assert(texts.faults.is_empty(), "\n".join(texts.faults))
	# Ce que le code demande : un titre entier, ou un début de titre complété en route.
	var code := ""
	for path in scripts("res://scripts"):
		code += FileAccess.get_file_as_string(path)
	var known: Array = texts.ids()
	var asked := {}
	var find := RegEx.create_from_string("Textes\\.(?:lines|one|any|question|answers|field|fish)\\(\"([^\"]+)\"(\\s*[+%])?")
	for hit in find.search_all(code):
		var id := hit.get_string(1).get_slice("%", 0)
		if hit.get_string(2) or "%" in hit.get_string(1):
			assert(known.any(func(one): return one.begins_with(id)), "aucun texte ne commence par « %s »" % id)
		else:
			assert(id in known, "il manque [%s]" % id)
			asked[id] = true
	# Un texte sert si son titre, ou son début jusqu'au dernier point, est écrit quelque part dans le code.
	var lost := known.filter(func(id): return not "\"%s\"" % id in code and not "\"%s." % id.get_slice(".", 0) in code)
	assert(lost.is_empty(), "personne ne lit : %s" % [lost])
	for id in known:
		if id.begins_with("porte."):
			for word in ["nom", "objet", "fermee", "ouverte"]:
				assert(texts.field(id, word) != "", "[%s] : il manque « %s »" % [id, word])
			assert("objet." + texts.field(id, "objet") in known, id)
	await wraps(texts)
	print("%d textes, %d demandés tels quels" % [known.size(), asked.size()])
	print("TEXTES RUN OK")
	quit()


## Dans la bulle, les lignes sont coupées dès la première lettre comme elles le seront à la fin, et tout y tient.
func wraps(texts) -> void:
	var talk = root.get_node("Dialogue")
	talk.say("Mamie", ["Dix-huit ans que je fais la poussière autour. Et ce n'est pas tout : tu vois ce drap, là-bas, au fond du terrier ? Dessous, il y a l'ordinateur de ton père, et il t'attend depuis tout ce temps."])
	await process_frame
	var early: int = talk._text.get_line_count()
	var tall: float = talk._panel.size.y
	assert(early == 4 and talk._text.visible_characters < 10, "%d lignes, %d lettres" % [early, talk._text.visible_characters])
	var was: Array = range(talk._text.text.length()).map(func(i): return talk._text.get_character_bounds(i))
	talk._text.visible_characters = talk._text.text.length()
	for i in 3:
		await process_frame
	assert(talk._arrow.modulate.a == 1.0)
	assert(talk._text.get_line_count() == early and talk._panel.size.y == tall)
	assert(was == range(talk._text.text.length()).map(func(i): return talk._text.get_character_bounds(i)), "des lettres ont bougé")
	for id in texts.ids():
		for line in texts._find(id).lines + [texts._find(id).ask]:
			talk._text.text = texts._fill(line, {})
			assert(talk._text.get_line_count() <= 4, "trop long pour la bulle : [%s] %s" % [id, line])
	talk.hush()


func scripts(dir: String) -> Array:
	var found := Array(DirAccess.get_files_at(dir)).filter(func(f): return f.ends_with(".gd")).map(func(f): return dir + "/" + f)
	for sub in DirAccess.get_directories_at(dir):
		found.append_array(scripts(dir + "/" + sub))
	return found
