class_name ChezGibelotte
extends Room
## Chez Gibelotte, la nuit : une seule pièce, restée comme au matin de son départ. Trois choses à trouver (une photo, un
## billet, une moitié d'écharpe) et trois qui racontent le reste. Le crabe garde la porte. Textes : [gibelotte.…].

const HALF := 4.5
const BACK := -3.2
const FRONT := 3.0
const HIGH := 4.3
const DUST := Color("8f99ad")
const WOOD := Color("7b6470")
const DARK := Color("3a2f3d")
const NIGHTSTAND := Vector3(-1.62, 0, -2.62)
const DRAWERS := Vector3(2.75, 0, -2.62)
const BUFFET := Vector3(3.92, 0, 0.35)
const TABLE := Vector3(0.75, 0, 0.15)
const CALENDAR := Vector3(0.85, 2.15, BACK + 0.06)
const CRAB := Vector3(-1.5, 0.42, 2.25)

var _torch: OmniLight3D
var _crab: MeshInstance3D
var _frame: Node3D
var _wool: Node3D
var _lid: Node3D
var _clock := 0.0


func open(w: Node3D) -> void:
	world = w
	name = "ChezGibelotte"
	position = Vector3(0, 145, 0)
	_shell()
	_window()
	_bed()
	_drawers()
	_buffet()
	_table()
	_walls()
	_crab = FishSprite.make("crabe", 0.8)
	add_child(_crab)
	_crab.position = CRAB
	_crab.rotation.y = 0.5
	_hint_line()
	_spot(Vector3(0, 0, 2.5), 1.2, "Sortir", _leave)
	_spot(NIGHTSTAND + Vector3(0, 0, 0.9), 0.95, "Retourner le cadre", _photo)
	_spot(DRAWERS + Vector3(0, 0, 1.0), 1.1, "Fouiller la commode", _scarf)
	_spot(BUFFET + Vector3(-0.9, 0, 0), 1.0, "Ouvrir la boîte à biscuits", _ticket)
	_spot(TABLE + Vector3(-0.2, 0, 0.9), 0.9, "Regarder la table", _look.bind("table", TABLE + Vector3(0, 0.9, 0), Vector3(-0.3, 1.5, 2.4)))
	_spot(Vector3(CALENDAR.x, 0, -2.3), 0.8, "Regarder le calendrier", _look.bind("calendrier", CALENDAR, Vector3(-0.2, 0.1, 2.2)))
	_spot(CRAB * Vector3(1, 0, 1), 0.8, "Saluer le crabe", _look.bind("crabe", CRAB, Vector3(0.5, 0.7, 2.6)))
	world.player.arrive(global_position + Vector3(0, 0.3, 1.6), global_position + Vector3.FORWARD * 5.0)
	_open_eye(Vector3(0, 6.5, 9.3), Vector3(0, 1.35, -0.5), 46)
	eye.environment.background_color = Color("0b0a14")
	eye.environment.ambient_light_color = Color("7f8cc4")
	eye.environment.ambient_light_energy = 0.8
	world.player.set_view(Vector3(-29.0, 0, 0))
	# Il n'y a que la lune, et la petite lampe du lapin.
	_torch = Props.lamp(self, Vector3(0, 1.6, 1.6), Color("ffcf8a"), 5.4, 1.9)


# --- La pièce ------------------------------------------------------------------------------

func _shell() -> void:
	Props.part(self, "box", Vector3(0, -1.5, 0), Vector3(50, 0.4, 50), Color("0b0a14"), true)
	Props.solid(self, Vector3(0, -0.25, 0), Vector3(HALF * 2 + 1, 0.5, 7.4))
	_clad(Vector3(0, 0, (BACK + FRONT) / 2), Vector2(HALF * 2, FRONT - BACK), Vector3(-PI / 2, 0, 0), "plancher", Color("8a7484"), 3.0)
	Props.part(self, "box", Vector3(0, -0.2, FRONT + 0.05), Vector3(HALF * 2, 0.38, 0.14), DARK)
	Props.solid(self, Vector3(0, 2, BACK - 0.2), Vector3(HALF * 2 + 1, 5, 0.4))
	Props.solid(self, Vector3(0, 2, FRONT + 0.2), Vector3(HALF * 2 + 1, 5, 0.4))
	_clad(Vector3(0, HIGH / 2, BACK), Vector2(HALF * 2, HIGH), Vector3.ZERO, "terre", DUST, 3.2)
	Props.part(self, "box", Vector3(0, HIGH / 2, BACK - 0.35), Vector3(HALF * 2 + 1.0, HIGH, 0.6), DARK)
	Props.part(self, "box", Vector3(0, 0.16, BACK + 0.06), Vector3(HALF * 2, 0.32, 0.1), WOOD)
	for s: float in [-1.0, 1.0]:
		Props.solid(self, Vector3((HALF + 0.2) * s, 2, 0), Vector3(0.4, 5, 7))
		_clad(Vector3(HALF * s, HIGH / 2, (BACK + FRONT) / 2), Vector2(FRONT - BACK, HIGH), Vector3(0, -PI / 2 * s, 0), "terre", DUST.darkened(0.12), 3.2)
		Props.part(self, "box", Vector3((HALF + 0.3) * s, HIGH / 2, -0.1), Vector3(0.56, HIGH, FRONT - BACK + 0.2), DARK)
		Props.part(self, "box", Vector3((HALF - 0.05) * s, 0.16, -0.1), Vector3(0.1, 0.32, FRONT - BACK), WOOD)
		Props.part(self, "drum", Vector3((HALF - 0.08) * s, HIGH / 2, BACK + 0.12), Vector3(0.34, HIGH, 0.34), WOOD.darkened(0.2))
	# La terre du pré, par-dessus.
	Props.part(self, "box", Vector3(0, HIGH + 0.16, BACK - 0.3), Vector3(HALF * 2 + 1.1, 0.34, 0.9), Burrow.EARTH.darkened(0.45))
	Props.part(self, "box", Vector3(0, HIGH + 0.4, BACK - 0.3), Vector3(HALF * 2 + 1.2, 0.2, 1.0), Color("3f6a55"))
	for i in 22:
		Props.part(self, "box", Vector3(-HALF + i * HALF * 2 / 21.0, HIGH + 0.6, BACK - 0.1 - 0.15 * (i % 3)), Vector3(0.08, 0.32, 0.05), [Color("4f8064"), Color("35594a")][i % 2]).rotation.z = 0.35 * sin(i * 1.9)
	# Un tapis rond, délavé, et le paillasson.
	Props.part(self, "drum", Vector3(0.3, 0.02, 0.2), Vector3(4.3, 0.03, 3.3), Color("6d7fa6"))
	Props.part(self, "drum", Vector3(0.3, 0.03, 0.2), Vector3(3.8, 0.03, 2.85), Color("93a3c4"))
	Props.part(self, "drum", Vector3(0.3, 0.04, 0.2), Vector3(3.0, 0.03, 2.2), Color("7c8db2"))
	Props.part(self, "box", Vector3(0, 0.03, 2.55), Vector3(1.7, 0.05, 0.75), Color("b08a5c"))


## La lune, par la fenêtre ronde, et ses poussières.
func _window() -> void:
	var middle := Vector3(-0.35, 2.55, BACK + 0.03)
	Props.part(self, "drum", middle, Vector3(1.75, 0.14, 1.75), WOOD).rotation.x = PI / 2
	Props.part(self, "drum", middle + Vector3(0, 0, 0.06), Vector3(1.45, 0.08, 1.45), Color("2b3f78"), true).rotation.x = PI / 2
	Props.part(self, "drum", middle + Vector3(0.22, 0.2, 0.08), Vector3(0.62, 0.08, 0.62), Color("f4f0d0"), true).rotation.x = PI / 2
	for one: Vector2 in [Vector2(-0.4, 0.3), Vector2(-0.2, -0.3), Vector2(0.4, -0.35)]:
		Props.part(self, "ball", middle + Vector3(one.x, one.y, 0.11), Vector3.ONE * 0.06, Color("f4f0d0"), true)
	Props.part(self, "box", middle + Vector3(0, 0, 0.13), Vector3(1.5, 0.07, 0.05), WOOD)
	Props.part(self, "box", middle + Vector3(0, 0, 0.13), Vector3(0.07, 1.5, 0.05), WOOD)
	Props.lamp(self, middle + Vector3(0.2, 0.1, 1.5), Color("9db8ff"), 6.5, 1.9)
	# La plante du rebord a fané.
	var pot := Vector3(-0.35, 1.55, BACK + 0.24)
	Props.part(self, "box", pot - Vector3(0, 0.04, 0), Vector3(1.5, 0.09, 0.42), WOOD)
	Props.turned(self, [Vector2(0.11, 0), Vector2(0.17, 0.24), Vector2(0.2, 0.24), Vector2(0.2, 0.31), Vector2(0, 0.28)], pot, Color("b5674a"), 12)
	for a: float in [-1.0, -0.2, 0.9]:
		Props.root(self, [pot + Vector3(0, 0.25, 0), pot + Vector3(0.16 * a, 0.55, 0.03), pot + Vector3(0.38 * a, 0.42, 0.08)], 0.045, 0.02, Color("8a7a4c"))


func _bed() -> void:
	var at := Vector3(-3.15, 0, -1.75)
	Props.solid(self, at + Vector3(0, 0.4, 0), Vector3(2.0, 0.8, 2.7))
	Props.part(self, "box", at + Vector3(0, 0.26, 0), Vector3(1.9, 0.28, 2.6), WOOD)
	Props.part(self, "box", at + Vector3(0, 0.5, 0.02), Vector3(1.74, 0.26, 2.44), Color("e9e2d6"))
	Props.part(self, "box", at + Vector3(0, 0.55, 0.5), Vector3(1.84, 0.26, 1.55), Color("5f78ad"))
	Props.part(self, "box", at + Vector3(0, 0.57, -0.3), Vector3(1.85, 0.25, 0.24), Color("f1ead9"))
	for x: float in [-0.6, 0.0, 0.6]:
		for z: float in [0.2, 0.75]:
			Props.part(self, "box", at + Vector3(x, 0.685, z), Vector3(0.36, 0.01, 0.34), [Color("8fa5d0"), Color("c8d3ea")][int(x * 2.0 + z * 4.0) & 1])
	Props.part(self, "ball", at + Vector3(0, 0.72, -0.86), Vector3(1.2, 0.34, 0.6), Color("fbf5e8"))
	Props.part(self, "box", at + Vector3(0, 0.8, -1.32), Vector3(1.96, 1.3, 0.14), WOOD)
	Props.part(self, "ball", at + Vector3(0, 1.44, -1.32), Vector3(1.5, 0.5, 0.15), WOOD)
	# La table de nuit, et le cadre, face contre bois.
	Props.solid(self, NIGHTSTAND + Vector3(0, 0.4, 0), Vector3(0.8, 0.8, 0.7))
	Props.part(self, "box", NIGHTSTAND + Vector3(0, 0.42, 0), Vector3(0.74, 0.7, 0.62), WOOD.lightened(0.12))
	Props.part(self, "box", NIGHTSTAND + Vector3(0, 0.80, 0), Vector3(0.86, 0.08, 0.72), WOOD)
	Props.part(self, "box", NIGHTSTAND + Vector3(0, 0.55, 0.32), Vector3(0.58, 0.24, 0.04), WOOD)
	Props.part(self, "ball", NIGHTSTAND + Vector3(0, 0.55, 0.36), Vector3.ONE * 0.09, GOLD)
	_frame = Node3D.new()
	add_child(_frame)
	_frame.position = NIGHTSTAND + Vector3(0.04, 0.87, 0.02)
	_frame.rotation.y = 0.3
	Props.part(_frame, "box", Vector3.ZERO, Vector3(0.5, 0.05, 0.38), Color("c9973f"))
	Props.part(_frame, "box", Vector3(0, 0.03, 0), Vector3(0.40, 0.03, 0.28), Color("7a4a2e"))


## La commode : le tiroir du bas est resté entrouvert, un bout de laine rouge en dépasse.
func _drawers() -> void:
	Props.solid(self, DRAWERS + Vector3(0, 0.7, 0), Vector3(1.9, 1.4, 0.9))
	Props.part(self, "box", DRAWERS + Vector3(0, 0.72, 0), Vector3(1.8, 1.3, 0.8), WOOD.lightened(0.12))
	Props.part(self, "box", DRAWERS + Vector3(0, 1.41, 0), Vector3(1.96, 0.1, 0.92), WOOD)
	for i in 3:
		var out := 0.30 if i == 0 else 0.0
		var y := 0.33 + 0.41 * i
		Props.part(self, "box", DRAWERS + Vector3(0, y, 0.40 + out), Vector3(1.62, 0.34, 0.07), WOOD)
		if out:
			Props.part(self, "box", DRAWERS + Vector3(0, y - 0.06, 0.40 + out / 2.0), Vector3(1.54, 0.2, out), DARK)
		for x: float in [-0.42, 0.42]:
			Props.part(self, "ball", DRAWERS + Vector3(x, y, 0.46 + out), Vector3.ONE * 0.12, GOLD)
	_wool = Node3D.new()
	add_child(_wool)
	_wool.position = DRAWERS + Vector3(0.18, 0.50, 0.62)
	_wool.rotation = Vector3(0.25, 0.15, 0.0)
	_wool.scale = Vector3.ONE * 0.42
	Tresors.put(_wool, "demi_echarpe_2")
	_wool.visible = not _known("echarpe")
	# Dessus : un chapeau de soleil qu'elle n'a pas pris, et une carte de vacances.
	Props.part(self, "drum", DRAWERS + Vector3(-0.4, 1.49, 0.05), Vector3(0.95, 0.05, 0.85), Color("e6c46e"))
	Props.part(self, "ball", DRAWERS + Vector3(-0.4, 1.55, 0.05), Vector3(0.5, 0.42, 0.46), Color("e6c46e"))
	Props.part(self, "drum", DRAWERS + Vector3(-0.4, 1.56, 0.05), Vector3(0.53, 0.09, 0.49), Color("d8574a"))


## Le buffet et la boîte à biscuits.
func _buffet() -> void:
	Props.solid(self, BUFFET + Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 1.9))
	Props.part(self, "box", BUFFET + Vector3(0, 0.5, 0), Vector3(0.9, 0.9, 1.8), WOOD.lightened(0.12))
	Props.part(self, "box", BUFFET + Vector3(0, 0.98, 0), Vector3(1.04, 0.09, 1.96), WOOD)
	for z: float in [-0.44, 0.44]:
		Props.part(self, "box", BUFFET + Vector3(-0.46, 0.5, z), Vector3(0.05, 0.7, 0.78), WOOD)
		Props.part(self, "ball", BUFFET + Vector3(-0.5, 0.55, z * 0.35), Vector3.ONE * 0.1, GOLD)
	var tin := BUFFET + Vector3(-0.1, 1.02, 0.1)
	Props.part(self, "drum", tin + Vector3(0, 0.17, 0), Vector3(0.62, 0.34, 0.62), Color("cf6a58"))
	Props.part(self, "drum", tin + Vector3(0, 0.12, 0), Vector3(0.64, 0.10, 0.64), Color("f3e3c0"))
	_lid = Node3D.new()
	add_child(_lid)
	_lid.position = tin + Vector3(0, 0.37, 0)
	Props.part(_lid, "drum", Vector3.ZERO, Vector3(0.68, 0.09, 0.68), Color("a94c40"))
	Props.part(_lid, "ball", Vector3(0, 0.09, 0), Vector3.ONE * 0.14, GOLD)
	for i in 3:
		Props.part(self, "drum", BUFFET + Vector3(0.05, 1.06 + 0.05 * i, -0.6), Vector3(0.56 - 0.03 * i, 0.035, 0.56 - 0.03 * i), Color("e9e2d6") if i % 2 else Color("8fa5d0"))


## Le petit déjeuner d'il y a dix-huit ans.
func _table() -> void:
	Props.pillar(self, TABLE, 0.66, 1.0)
	Props.part(self, "drum", TABLE + Vector3(0, 0.78, 0), Vector3(1.4, 0.09, 1.4), WOOD.lightened(0.18))
	Props.part(self, "drum", TABLE + Vector3(0, 0.4, 0), Vector3(0.2, 0.76, 0.2), WOOD)
	Props.part(self, "drum", TABLE + Vector3(0, 0.05, 0), Vector3(0.8, 0.08, 0.8), WOOD)
	Props.turned(self, [Vector2(0.10, 0), Vector2(0.24, 0.17), Vector2(0.21, 0.17), Vector2(0.1, 0.05)], TABLE + Vector3(0, 0.83, 0.12), Color("e9e2d6"), 16)
	Props.part(self, "drum", TABLE + Vector3(0, 0.96, 0.12), Vector3(0.40, 0.02, 0.40), Color("9a9aa6"))
	Props.part(self, "box", TABLE + Vector3(0.34, 0.835, 0.14), Vector3(0.05, 0.02, 0.32), Color("c9ced8"))
	Props.part(self, "ball", TABLE + Vector3(0.34, 0.84, -0.04), Vector3(0.11, 0.03, 0.14), Color("c9ced8"))
	Props.turned(self, [Vector2(0.10, 0), Vector2(0.12, 0.22), Vector2(0.09, 0.22), Vector2(0.09, 0.04)], TABLE + Vector3(-0.36, 0.83, -0.2), Color("5f78ad"), 12)
	var stool := TABLE + Vector3(0.95, 0, 0.55)
	Props.pillar(self, stool, 0.28, 0.6)
	Props.part(self, "drum", stool + Vector3(0, 0.5, 0), Vector3(0.62, 0.1, 0.62), WOOD.lightened(0.12))
	for a: float in [0.4, 2.5, 4.6]:
		Props.part(self, "drum", stool + Vector3(0.18 * cos(a), 0.24, 0.18 * sin(a)), Vector3(0.09, 0.48, 0.09), WOOD)


## Au mur : le calendrier, et des plages découpées dans des journaux.
func _walls() -> void:
	Props.part(self, "box", CALENDAR, Vector3(0.86, 1.02, 0.03), Color("f3ead4"))
	Hameau.picture(self, [
		"rrrrrrrrrrrrrr",
		"rrrwwrrrrwwrrr",
		"rrrrrrrrrrrrrr",
		"..............",
		".x.x.x.x.x.x..",
		"..............",
		".x.x.xooox.x..",
		".....o...o....",
		".g.g.o.g.o.g..",
		".....o...o....",
		".g.g.gooog.g..",
		"..............",
		".g.g.g.g.g.g..",
		".............."], {".": Color("f3ead4"), "r": Color("c8574a"), "w": Color("f3ead4"), "x": Color("5b4a50"), "g": Color("b9ad9c"), "o": Color("d8372e")}, Vector2(0.78, 0.9), CALENDAR + Vector3(0, 0, 0.022))
	for i in 3:
		var x: float = [1.75, 2.6, 3.45][i]
		var at := Vector3(x, 2.75 + 0.12 * (i % 2), BACK + 0.05)
		var sheet := Node3D.new()
		add_child(sheet)
		sheet.position = at
		sheet.rotation.z = [0.05, -0.04, 0.07][i]
		Props.part(sheet, "box", Vector3.ZERO, Vector3(0.74, 0.58, 0.02), Color("efe6d2"))
		Hameau.picture(sheet, [
			"bbbbbbbbbyyybb",
			"bbbbbbbbyyyyyb",
			"bbgggbbbbyyybb",
			"bgggggbbbbbbbb",
			"bbbtbbbbbbbbbb",
			"bbbtbbaaaaaaaa",
			"bbbtaaaaaaaaaa",
			"ssssssssaaaaaa",
			"ssssssssssssaa"], {"b": [Color("a8d8e8"), Color("f0b48a"), Color("8fc4e8")][i], "y": Color("ffd35e"), "g": Color("5a9a5c"), "t": Color("8a5a38"), "a": Color("4a93c4"), "s": Color("ecd49a")}, Vector2(0.64, 0.46), Vector3(0, 0, 0.014))


# --- Fouiller -------------------------------------------------------------------------------

static func _known(what: String) -> bool:
	return Game.story.has("village." + what)


func _photo() -> void:
	if _known("photo"):
		_look("photo_vue", _frame.position, Vector3(0.4, 1.5, 2.2))
		return
	await _view("photo_avant", _frame.position, Vector3(0.5, 1.4, 2.3))
	await _read("photo_gibelotte", "photo", Vector2(640, 480))
	_got("photo")


func _ticket() -> void:
	if _known("billet"):
		_look("boite_vide", _lid.position, Vector3(-1.9, 1.3, 1.2))
		return
	_lid.create_tween().tween_property(_lid, "position", _lid.position + Vector3(-0.05, -0.02, 0.62), 0.5).set_trans(Tween.TRANS_BACK)
	Music.foley("lunettes")
	await _view("billet_avant", _lid.position, Vector3(-1.9, 1.3, 1.2))
	await _read("billet", "billet", Vector2(720, 360))
	_got("billet")


func _scarf() -> void:
	if _known("echarpe"):
		_look("commode_vide", _wool.position, Vector3(-0.5, 1.5, 2.6))
		return
	await _view("echarpe_avant", _wool.position, Vector3(-0.5, 1.5, 2.6))
	busy = true
	world.player.set_controls_enabled(false)
	_wool.hide()
	Game.gain("demi_echarpe_2")
	await Obtained.present(self, eye, world.player.global_position, "objet.demi_echarpe_2", Tresors.build("demi_echarpe_2"), {}, 0.8)
	await Dialogue.think(Textes.lines("gibelotte.echarpe"))
	_got("echarpe")


## Une chose qui raconte, sans rien donner.
func _look(what: String, at: Vector3, from: Vector3) -> void:
	await _view(what, at, from)


func _view(what: String, at: Vector3, from: Vector3) -> void:
	await examine("Chez Gibelotte", Textes.lines("gibelotte." + what), [[at + from, at, 40.0]], 0.8)


## Un papier, en grand au milieu de l'écran, et ce que le lapin en pense.
func _read(art: String, what: String, size: Vector2) -> void:
	busy = true
	world.player.set_controls_enabled(false)
	world.player.hide()
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.04, 0.09, 0.7)
	layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var view := TextureRect.new()
	view.texture = load("res://assets/ui/%s.webp" % art)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	layer.add_child(view)
	var seen := get_viewport().get_visible_rect().size
	Ink.place(view, (seen.x - size.x) / 2.0, (seen.y - size.y) / 2.0 + 92.0, size.x, size.y)
	view.pivot_offset = size / 2.0
	view.rotation = -0.03
	Ink.pop(view)
	Music.foley("etoffe")
	await Dialogue.think(Textes.lines("gibelotte." + what))
	layer.queue_free()
	world.player.show()


## Trouvé. Quand on a tout, on sait où aller.
func _got(what: String) -> void:
	busy = true
	world.player.set_controls_enabled(false)
	Game.story["village." + what] = 1
	if Village.searched() == Village.FINDS.size() and Village.now() == Village.FOUILLE:
		await Dialogue.think(Textes.lines("gibelotte.fini"))
		Game.story["village"] = Village.CASINO
	Game.changed.emit()
	Game.save()
	busy = false
	world.player.set_controls_enabled(true)


func _leave() -> void:
	busy = true
	world.player.set_process_unhandled_input(true)
	var home: Vector2 = Hameau.HOMES.gibelotte[0]
	world.leave_room(Vector3(home.x, 0, home.y))


func _process(delta: float) -> void:
	_clock += delta
	_torch.position = _torch.position.lerp(to_local(world.player.global_position) + Vector3(0, 1.7, 0.5), 1.0 - exp(-8.0 * delta))
	if Game.motion:
		_torch.light_energy = 1.5 + 0.10 * sin(_clock * 9.0) + 0.07 * sin(_clock * 5.3)
		_crab.position = CRAB + Vector3(0.10 * sin(_clock * 1.4), 0.03 * absf(sin(_clock * 5.0)), 0)
	_browse()


func _unhandled_input(event: InputEvent) -> void:
	if busy or world.travelling or Transition.busy or Dialogue.active:
		return
	_touch(event)
