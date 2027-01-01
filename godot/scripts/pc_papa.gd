class_name PcPapa
extends Node3D
## Le coin de Papa, au terrier : son vieil ordinateur sous un drap, et le coffre qui coince.
## On enlève le drap, on allume, on regarde : de la neige tant qu'il n'y a pas de disquette, puis la vidéo de Papa.
## Où on en est : Game.computer, puis Game.story.disquette pour celles des boss (2 à 6), chacune avec sa vidéo et sa ligne
## sur la fiche de Maman (fiche.gd). Une croix en haut à droite quitte l'écran quand on veut.

signal left

const SPOT := Vector3(4.4, 0, 3.6)
const CHEST := Vector3(5.72, 0, 3.4)
const DESK := 0.86
## Le milieu de l'écran, dans ce repère, et sa taille.
const GLASS := Vector3(0, 1.545, 0.427)
const SCREEN := Vector2(0.88, 0.66)
const BEIGE := Color("e3d6b8")
## Le drap : autant de points autour, autant du sommet au sol.
const AROUND := 80
const DOWN := 30
## Combien de coups avant que le coffre s'ouvre.
const TAPS := 3

var den: Den
var sheet: MeshInstance3D
var _paint: ShaderMaterial
var _light: OmniLight3D
var _led: MeshInstance3D
var _hiss: AudioStreamPlayer
var _pc: Dictionary
var _box: Dictionary
var _chest: Node3D
var _cross: CanvasLayer
var _seat := false
var _taps := 0


func _init(home: Den) -> void:
	den = home
	name = "PcPapa"


func _ready() -> void:
	position = SPOT
	_desk()
	_machine()
	sheet = _cloth()
	_chest = Tresors.coffre(self)
	_chest.position = CHEST - SPOT
	_chest.rotation.y = PI
	_chest.scale = Vector3.ONE * 1.6
	Props.solid(den, SPOT + Vector3(0, 1.0, 0), Vector3(1.75, 2.0, 1.0))
	Props.solid(den, CHEST + Vector3(0, 0.4, 0), Vector3(0.9, 0.8, 0.6))
	_hiss = AudioStreamPlayer.new()
	_hiss.stream = _static()
	_hiss.bus = "Effects"
	add_child(_hiss)
	den._spot(SPOT + Vector3(0, 0, 1.1), 1.15, "", _use)
	_pc = den.spots[-1]
	den._spot(CHEST + Vector3(-0.05, 0, 1.0), 0.8, "", _knock)
	_box = den.spots[-1]
	den._thing("", SPOT + Vector3(0, 1.2, 0), Vector3(1.5, 2.2, 1.0))
	den._thing("Le coffre de Papa", CHEST + Vector3(0, 0.35, 0), Vector3(0.9, 0.7, 0.6))
	Game.changed.connect(refresh)
	refresh()


## Remet tout comme la partie le dit : un autre joueur a pu enlever le drap ou prendre la clé.
func refresh() -> void:
	var on: int = Game.computer
	if not den.busy:
		sheet.position = Vector3.ZERO
		_drop(1.0 if on > Game.SHEET else 0.0)
		_paint.set_shader_parameter("mode", 1.0 if on >= Game.LIT else 0.0)
		(_chest.get_node("Couvercle") as Node3D).rotation.x = 1.2 if Game.items.has("cle_scarabees") else 0.0
	_light.visible = on >= Game.LIT
	_led.visible = on >= Game.LIT
	var disk := _owned()
	_pc.prompt = "Enlever le drap" if on == Game.SHEET else "Allumer l'ordinateur" if on == Game.BARE \
		else "Regarder l'ordinateur" if disk == 0 else "Lire la fiche de Maman" if Game.ending_seen and disk == seen() and disk < 6 else "Revoir la disquette" if disk == seen() else "Insérer la disquette"
	_box.prompt = "Taper sur le coffre" if on == Game.WATCHED and not Game.items.has("cle_scarabees") else "Examiner le coffre"
	for one in den.things:
		if one[0].has_point(SPOT + Vector3(0, 1.2, 0)):
			one[1] = "Un drap" if on == Game.SHEET else "L'ordinateur de Papa"


func _process(_delta: float) -> void:
	if _light.visible:
		_light.light_energy = 0.55 + (0.2 * sin(Time.get_ticks_msec() * 0.031) * sin(Time.get_ticks_msec() * 0.0173) if Game.motion else 0.0)


## La dernière disquette vue, et la dernière qu'on a.
static func seen() -> int:
	return maxi(int(Game.story.get("disquette", 0)), 1) if Game.computer == Game.WATCHED else 0


static func _owned() -> int:
	var last := 0
	while last < 6 and Game.items.has("disquette_%d" % (last + 1)):
		last += 1
	return last


# --- Gestes ---------------------------------------------------------------------------

func _use() -> void:
	match Game.computer:
		Game.SHEET: _unveil()
		Game.BARE: _switch_on()
		_: _watch()


## Tout le monde s'arrête et s'efface devant la caméra ; rend ceux qu'il faudra remontrer.
func _freeze() -> Array:
	den.busy = true
	den.world.player.set_controls_enabled(false)
	den.world.player.stop_momentum()
	var seen: Array = den.world.players.filter(func(one): return one.visible)
	for one in seen:
		one.hide()
	return seen


func _thaw(seen: Array, close: Camera3D) -> void:
	den.eye.make_current()
	close.queue_free()
	for one in seen:
		one.show()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	den.world.player.set_controls_enabled(true)
	den.busy = false
	refresh()


## La vue de tout le coin, drap compris : aussi celle de l'intro.
static func wide() -> Array:
	return [SPOT + Vector3(-1.5, 2.5, 4.4), SPOT + Vector3(0.25, 0.95, 0), 40.0]


func _unveil() -> void:
	var seen := _freeze()
	var shot := wide()
	var close := den._approach(shot[0], shot[1], shot[2], 0.7)
	await get_tree().create_timer(0.75).timeout
	Music.foley("etoffe", 0.0, 0.8)
	# Il s'envole d'un coup, puis retombe en tas à côté du bureau.
	var fly := create_tween()
	fly.tween_method(_drop, 0.0, 1.0, 1.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	fly.parallel().tween_callback(Music.foley.bind("etoffe", -5.0, 1.2)).set_delay(0.8)
	await fly.finished
	Music.cue(784, 1.2)
	await get_tree().create_timer(0.9).timeout
	_reached(Game.BARE)
	_thaw(seen, close)


func _switch_on() -> void:
	den.busy = true
	Music.sfx("knock")
	_paint.set_shader_parameter("open", 0.0)
	_paint.set_shader_parameter("mode", 1.0)
	_hiss.volume_db = -30.0
	_hiss.play()
	var warm := create_tween()
	warm.tween_method(func(k: float): _paint.set_shader_parameter("open", k), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	warm.tween_property(_hiss, "volume_db", -60.0, 1.0)
	await warm.finished
	_hiss.stop()
	den.busy = false
	_reached(Game.LIT)


func _watch() -> void:
	var seen := _freeze()
	var close := den._approach(SPOT + GLASS + Vector3(0, 0.03, 1.33), SPOT + GLASS, 40.0, 0.9)
	_seat = true
	_show_cross()
	_hiss.volume_db = -40.0
	_hiss.play()
	create_tween().tween_property(_hiss, "volume_db", -17.0, 0.8)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var first: bool = Game.computer < Game.SEEN
	var after := ""
	await get_tree().create_timer(1.0).timeout
	if _owned():
		var disk := mini(seen() + 1, _owned())
		# Tout est vu, et l'on est revenu du Terminus : il ne reste que la fiche.
		if _seat and Game.ending_seen and disk == seen() and disk < 6:
			await Fiche.read(self, 5, true)
		elif _seat and await _play(disk):
			var fresh := disk > seen()
			# La sixième n'est pas de Papa : Maman ne l'a pas notée.
			if disk < 6:
				await Fiche.read(self, disk)
			if fresh:
				after = "disquette1.mamie" if disk == 1 else "disquettes.mamie_%d" % disk
				if disk > 1:
					Game.story["disquette"] = disk
				_reached(Game.WATCHED)
				if disk == 5:
					# Dehors, on klaxonne.
					Music.sfx("bus")
					# Et la nuit est tombée.
					if not Net.on() or Net.hosting():
						Game.time_of_day = 21.0
	else:
		if _seat and first:
			await Dialogue.say(Mamie.TITLE, Textes.lines("ordinateur.neige"), 0.8)
		if _seat:
			await left
		if first:
			after = "ordinateur.marchand"
			_reached(Game.SEEN)
	_seat = false
	_cross.queue_free()
	create_tween().tween_property(_hiss, "volume_db", -60.0, 0.5).finished.connect(_hiss.stop)
	if after:
		# Le coffre est juste à côté : elle le montre.
		var shot: Array = wide() if after != "disquette1.mamie" else [CHEST + Vector3(-0.9, 1.7, 2.7), CHEST + Vector3(-0.15, 0.45, 0), 40.0]
		den._glide(close, shot[0], shot[1], shot[2])
		await Dialogue.say(Mamie.TITLE, Textes.lines(after), 0.8)
	_thaw(seen, close)


## La disquette entre, Papa parle. Vrai si on l'a écouté jusqu'au bout.
func _play(disk_no := 1) -> bool:
	var disk := Node3D.new()
	add_child(disk)
	Tresors.put(disk, "disquette_%d" % disk_no)
	disk.scale = Vector3.ONE * 0.2
	disk.rotation.x = -PI / 2
	disk.position = Vector3(0.22, 0.97, 1.0)
	var slot := create_tween()
	slot.tween_property(disk, "position:z", 0.56, 0.5).set_trans(Tween.TRANS_SINE)
	slot.tween_property(disk, "position:z", 0.36, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	await slot.finished
	disk.queue_free()
	Music.sfx("knock")
	Music.play_cutscene(Music.FATHER if disk_no < 6 else Antre.CAVE)
	var tape := _tape() if disk_no == 1 else Disquettes.film(self, disk_no)
	_paint.set_shader_parameter("video", tape.get_texture())
	create_tween().tween_method(func(k: float): _paint.set_shader_parameter("mode", k), 1.0, 2.0, 0.6)
	create_tween().tween_property(_hiss, "volume_db", -32.0, 0.6)
	await get_tree().create_timer(0.7).timeout
	if disk_no > 1:
		for turn: Array in Conte.turns("disquettes.video_%d" % disk_no):
			if _seat:
				await Dialogue.say(turn[0], turn[1], 0.62 if turn[0] == "Papa" else 0.5 if disk_no == 6 else 1.12)
		return await _eject(tape)
	var key: Node3D = tape.get_node("Cle")
	var hand: Grip = key.get_meta("grip")
	var lens: Camera3D = tape.get_node("Objectif")
	var line := [0]
	var lines := Textes.lines("disquette1.video")
	var follow := func(_copy: String):
		line[0] += 1
		if line[0] == 2:
			# Il a fini de régler la caméra : elle se redresse.
			create_tween().tween_property(lens, "rotation:z", 0.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		# Il montre la clé en parlant d'elle, à la fin.
		if line[0] == lines.size() - 1:
			key.show()
			hand.wanted = 1.0
	Dialogue.spoke.connect(follow)
	if _seat:
		await Dialogue.say("Papa", lines, 0.62)
	Dialogue.spoke.disconnect(follow)
	return await _eject(tape)


## La neige revient, l'image s'éteint. Vrai si l'on est resté jusqu'au bout.
func _eject(tape: SubViewport) -> bool:
	var whole: bool = _seat
	create_tween().tween_property(_hiss, "volume_db", -17.0, 0.3)
	await create_tween().tween_method(func(k: float): _paint.set_shader_parameter("mode", k), 2.0, 1.0, 0.45).finished
	tape.queue_free()
	Music.resume_game()
	return whole


func _reached(step: int) -> void:
	Game.computer = maxi(Game.computer, step)
	Game.changed.emit()
	Game.save()


## Il coince tant qu'on n'a pas vu la vidéo ; ensuite, quelques bons coups.
func _knock() -> void:
	if Game.computer < Game.WATCHED or Game.items.has("cle_scarabees"):
		var told := "coffre.vide" if Game.items.has("cle_scarabees") else "coffre.coince"
		if told == "coffre.coince":
			_shake()
		den.examine("Le coffre de Papa", Textes.lines(told), [[CHEST + Vector3(-0.5, 1.9, 2.2), CHEST + Vector3(0, 0.4, 0), 38.0]], 0.7)
		return
	_taps += 1
	_shake(1.0 + 0.6 * _taps)
	if _taps < TAPS:
		return
	_taps = 0
	var seen := _freeze()
	var feet := CHEST + Vector3(0, -1.0, 0.05)
	var close := den._approach(CHEST + Vector3(-0.35, 2.0, 3.9), CHEST + Vector3(0, 1.05, 0), 42.0, 0.8)
	await get_tree().create_timer(0.35).timeout
	var lid: Node3D = _chest.get_node("Couvercle")
	Music.foley("etoffe", -4.0, 0.7)
	create_tween().tween_property(lid, "rotation:x", 1.2, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var glow := Props.lamp(self, CHEST - SPOT + Vector3(0, 0.9, 0.4), Color("ffd97a"), 2.4, 0.0)
	create_tween().tween_property(glow, "light_energy", 0.9, 0.5)
	await get_tree().create_timer(0.7).timeout
	await Obtained.present(den, close, den.to_global(feet), "objet.cle_scarabees", Tresors.build("cle_scarabees"), {}, 0.62)
	Game.gain("cle_scarabees")
	Game.changed.emit()
	create_tween().tween_property(glow, "light_energy", 0.0, 0.4).finished.connect(glow.queue_free)
	_thaw(seen, close)


func _shake(hard := 1.0) -> void:
	Music.sfx("knock")
	var from := CHEST - SPOT
	var bump := create_tween()
	for i in 5:
		bump.tween_property(_chest, "position", from + Vector3((0.035 if i % 2 else -0.035) * hard, 0.03 * hard * (1 - i % 2), 0) * (1.0 - i / 5.0), 0.05)
	bump.tween_property(_chest, "position", from, 0.05)


# --- La croix ------------------------------------------------------------------------

func _show_cross() -> void:
	_cross = CanvasLayer.new()
	_cross.layer = 45
	add_child(_cross)
	var b := Ink.button(_cross, "", _shut)
	b.name = "Croix"
	b.focus_mode = Control.FOCUS_NONE
	Ink.place(b, get_viewport().get_visible_rect().size.x - 88, 24, 64, 58)
	b.draw.connect(func():
		var c := b.size / 2.0 + Vector2(0, -1)
		for s: float in [-1.0, 1.0]:
			b.draw_line(c - Vector2(11, 11 * s), c + Vector2(11, 11 * s), Ink.INK, 6.0, true))
	if Pad.showing():
		Ink.stroke(Ink.label(b, Game.pad_word("B"), 18, Ink.PAPER), 6)


## On quitte l'écran quand on veut, même au milieu d'une phrase.
func _shut() -> void:
	if not _seat:
		return
	_seat = false
	Dialogue.hush()
	left.emit()


## Avant la bulle, qui prendrait le clic et la touche B pour « suite » (dialogue.gd).
func _input(event: InputEvent) -> void:
	if not _seat:
		return
	var out: bool = event.is_action_pressed("pause") or Pad.face_button(event) == JOY_BUTTON_B
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		out = (_cross.get_node("Croix") as Control).get_global_rect().has_point(event.position)
	if out:
		get_viewport().set_input_as_handled()
		_shut()


# --- Le bureau et la machine ------------------------------------------------------------

func _desk() -> void:
	Props.part(self, "box", Vector3(0, DESK - 0.05, 0), Vector3(1.72, 0.1, 1.02), Den.PLANK)
	Props.part(self, "box", Vector3(0, DESK - 0.16, 0), Vector3(1.6, 0.12, 0.9), Den.LOG)
	for x: float in [-0.76, 0.76]:
		for z: float in [-0.42, 0.42]:
			Props.part(self, "drum", Vector3(x, DESK / 2 - 0.05, z), Vector3(0.12, DESK - 0.1, 0.12), Den.LOG)
	# Un tiroir, et un tas de papiers dessous.
	Props.part(self, "box", Vector3(-0.42, DESK - 0.19, 0.44), Vector3(0.6, 0.16, 0.06), Den.PLANK)
	Props.part(self, "ball", Vector3(-0.42, DESK - 0.19, 0.49), Vector3.ONE * 0.07, Den.GOLD)
	for i in 4:
		Props.part(self, "box", Vector3(0.4, 0.04 + 0.07 * i, 0.05), Vector3(0.5, 0.06, 0.38), [Den.CREAM, Color("c9b98f"), Den.CREAM, Color("8fb0a2")][i]).rotation.y = 0.12 * (i % 3 - 1)


func _machine() -> void:
	var dark := Color("4c4652")
	var shade := BEIGE.darkened(0.12)
	# L'unité, couchée sous l'écran, avec sa fente et un autocollant de poisson.
	Props.part(self, "box", Vector3(0, DESK + 0.10, -0.05), Vector3(1.24, 0.2, 0.86), BEIGE)
	Props.part(self, "box", Vector3(0, DESK + 0.03, -0.05), Vector3(1.26, 0.05, 0.88), shade)
	Props.part(self, "box", Vector3(0.22, DESK + 0.12, 0.385), Vector3(0.36, 0.08, 0.02), shade)
	Props.part(self, "box", Vector3(0.22, DESK + 0.115, 0.397), Vector3(0.30, 0.022, 0.01), dark)
	Props.part(self, "ball", Vector3(-0.42, DESK + 0.115, 0.385), Vector3(0.17, 0.085, 0.02), Color("e08cab"))
	Props.part(self, "box", Vector3(-0.31, DESK + 0.115, 0.383), Vector3(0.06, 0.06, 0.016), Color("e08cab")).rotation.z = PI / 4
	_led = Props.part(self, "ball", Vector3(0.52, DESK + 0.12, 0.385), Vector3.ONE * 0.04, Color("7be36a"), true)
	# L'écran, épais comme un frigo.
	Props.part(self, "box", Vector3(0, 1.10, -0.05), Vector3(0.6, 0.08, 0.5), shade)
	Props.part(self, "box", Vector3(0, 1.55, 0.13), Vector3(1.16, 0.90, 0.52), BEIGE)
	Props.part(self, "box", Vector3(0, 1.54, -0.26), Vector3(0.86, 0.68, 0.42), shade)
	for y: float in [-1.0, 1.0]:
		Props.part(self, "box", GLASS + Vector3(0, y * (SCREEN.y / 2 + 0.04), -0.01), Vector3(SCREEN.x + 0.16, 0.08, 0.05), shade)
	for x: float in [-1.0, 1.0]:
		Props.part(self, "box", GLASS + Vector3(x * (SCREEN.x / 2 + 0.04), 0, -0.01), Vector3(0.08, SCREEN.y + 0.16, 0.05), shade)
	for i in 5:
		Props.part(self, "box", Vector3(0.586, 1.40 + 0.07 * i, 0.12), Vector3(0.012, 0.025, 0.34), dark)
	var glass := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = SCREEN
	glass.mesh = quad
	glass.position = GLASS
	_paint = ShaderMaterial.new()
	_paint.shader = preload("res://shaders/crt.gdshader")
	glass.material_override = _paint
	add_child(glass)
	# L'antenne : deux oreilles de lapin, forcément.
	Props.part(self, "ball", Vector3(0, 2.01, 0.05), Vector3(0.26, 0.12, 0.22), dark)
	for s: float in [-1.0, 1.0]:
		Props.root(self, [Vector3(0.05 * s, 2.03, 0.05), Vector3(0.14 * s, 2.28, 0.05), Vector3(0.24 * s, 2.52, 0.05)], 0.035, 0.025, Color("c9cfe0"))
		Props.part(self, "ball", Vector3(0.24 * s, 2.53, 0.05), Vector3.ONE * 0.07, Color("e08cab"))
	# Le clavier et son fil.
	Props.part(self, "box", Vector3(-0.05, DESK + 0.03, 0.435), Vector3(0.86, 0.05, 0.13), shade)
	for i in 13:
		for k in 2:
			Props.part(self, "box", Vector3(-0.43 + 0.063 * i, DESK + 0.062, 0.41 + 0.055 * k), Vector3(0.05, 0.02, 0.042), Den.CREAM if (i + k) % 6 else Color("c9713f"))
	_light = Props.lamp(self, GLASS + Vector3(0, 0, 0.7), Color("c8d4e6"), 2.6, 0.55)


# --- Le drap ----------------------------------------------------------------------------

## Le drap tel qu'il pend (Vector3 par point), et tel qu'il finit : un tas par terre, contre le bureau.
func _cloth() -> MeshInstance3D:
	var hung := PackedVector3Array()
	var gone := PackedVector3Array()
	var heap := PackedVector3Array()
	for j in DOWN + 1:
		for i in AROUND:
			var a := TAU * i / AROUND
			var k := float(j) / DOWN
			# Un carré aux coins ronds.
			var round_off := pow(pow(absf(cos(a)), 5.0) + pow(absf(sin(a)), 5.0), -0.2)
			var out := Vector3(cos(a), 0, sin(a)) * round_off
			var at: Vector3
			if j <= 14:
				# Le dessus de l'écran, et les deux bosses de l'antenne.
				at = out * Vector3(0.70, 0, 0.53) * (j / 14.0) + Vector3(0, 2.05 - 0.05 * pow(j / 14.0, 4.0), 0.02)
				for s: float in [-1.0, 1.0]:
					at.y += 0.60 * exp(-Vector2(at.x - 0.215 * s, at.z - 0.05).length_squared() / 0.0075)
					at.y += 0.10 * exp(-Vector2(at.x - 0.17 * s, at.z - 0.05).length_squared() / 0.04)
			else:
				# Il tombe le long de l'écran, s'étale sur le bureau, puis pend jusqu'au sol en plis.
				var d := (j - 14) / float(DOWN - 14)
				var fold := sin(a * 11.0 + 1.3 * sin(a * 3.0)) * 0.055 * smoothstep(0.1, 1.0, d)
				at = out * (Vector3(0.70, 0, 0.53) + Vector3(0.28, 0, 0.13) * smoothstep(0.12, 0.62, d) + Vector3(0.10, 0, 0.10) * d + Vector3.ONE * Vector3(1, 0, 1) * fold)
				at.y = lerpf(2.0, 0.03 + 0.05 * absf(sin(a * 5.5)), minf(d * 1.02, 1.0))
			hung.append(at)
			# En l'air : tout monte, le bas traîne.
			gone.append(at * Vector3(0.75, 0.55, 0.75) + Vector3(-0.35, 1.75 - 0.5 * k, 0.55 + 0.25 * sin(a * 2.0)))
			var small := 0.62 * sqrt(k) * (1.0 + 0.10 * sin(a * 5.0 + k * 9.0))
			heap.append(Vector3(-1.32 + 0.62 * out.x * small, maxf(0.015, 0.26 * (1.0 - k * k) + 0.05 * sin(a * 4.0 + k * 13.0) * (1.0 - k)), 0.55 + 0.75 * out.z * small))
	var tris := PackedInt32Array()
	for j in DOWN:
		for i in AROUND:
			var n := (i + 1) % AROUND
			tris.append_array([j * AROUND + i, j * AROUND + n, (j + 1) * AROUND + i, j * AROUND + n, (j + 1) * AROUND + n, (j + 1) * AROUND + i])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = hung
	arrays[Mesh.ARRAY_NORMAL] = _normals(hung, tris)
	arrays[Mesh.ARRAY_INDEX] = tris
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for shape in ["envol", "tas"]:
		mesh.add_blend_shape(shape)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [_shape(gone, tris), _shape(heap, tris)])
	mesh.custom_aabb = AABB(Vector3(-3, -0.5, -2), Vector3(6, 6, 4))
	var made := MeshInstance3D.new()
	made.mesh = mesh
	made.material_override = Props.material(Color("ece6da"))
	add_child(made)
	return made


static func _shape(points: PackedVector3Array, tris: PackedInt32Array) -> Array:
	var one := []
	one.resize(Mesh.ARRAY_MAX)
	one[Mesh.ARRAY_VERTEX] = points
	one[Mesh.ARRAY_NORMAL] = _normals(points, tris)
	return one


static func _normals(points: PackedVector3Array, tris: PackedInt32Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(points.size())
	for t in range(0, tris.size(), 3):
		var face := (points[tris[t + 2]] - points[tris[t]]).cross(points[tris[t + 1]] - points[tris[t]])
		for k in 3:
			out[tris[t + k]] += face
	for i in out.size():
		out[i] = out[i].normalized() if out[i].length_squared() > 1e-12 else Vector3.UP
	return out


## De 0, posé sur la machine, à 1, en tas par terre ; entre les deux, il vole.
func _drop(k: float) -> void:
	sheet.set_blend_shape_value(0, sin(k * PI) * (1.0 - k * 0.25))
	sheet.set_blend_shape_value(1, smoothstep(0.35, 1.0, k))


# --- Le son et l'image --------------------------------------------------------------------

## Le grésillement : un souffle qui respire, et des petits claquements. Deux secondes, raccordées.
static func _static() -> AudioStreamWAV:
	var dice := RandomNumberGenerator.new()
	dice.seed = 18
	var n := Voice.RATE * 2
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	var pop := 0.0
	for i in n:
		var t := float(i) / n
		var raw := dice.randf_range(-1.0, 1.0)
		low = lerpf(low, raw, 0.45)
		if dice.randf() < 0.0009:
			pop = dice.randf_range(0.4, 1.0)
		pop *= 0.985
		# Des sinus qui font un nombre entier de tours : on n'entend pas la boucle.
		out[i] = (raw - low) * (0.42 + 0.10 * sin(TAU * 3.0 * t) + 0.06 * sin(TAU * 7.0 * t)) + pop * raw * 0.5 + 0.05 * sin(TAU * 100.0 * t)
	var made := Voice.wav(out)
	made.loop_mode = AudioStreamWAV.LOOP_FORWARD
	made.loop_end = n
	return made


## Ce que la disquette montre : Papa, la nuit, devant les planches de la mezzanine, dans un coin à lui.
func _tape() -> SubViewport:
	var view := SubViewport.new()
	view.size = Vector2i(352, 264)
	view.own_world_3d = true
	add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1a100d")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8d86a8")
	env.ambient_light_energy = 0.7
	var lens := Camera3D.new()
	lens.name = "Objectif"
	lens.environment = env
	lens.fov = 40.0
	view.add_child(lens)
	lens.position = Vector3(0.10, 1.75, -3.35)
	lens.look_at_from_position(lens.position, Vector3(0.0, 1.62, 0))
	lens.rotation.z = 0.16
	for i in 12:
		Props.part(view_root(view), "box", Vector3(-3.0 + 0.55 * i, 1.6, 1.35), Vector3(0.52, 4.0, 0.08), Den.PLANK if i % 2 else Color("a8713f"))
	var set_: Node3D = view.get_node("Decor")
	Props.part(set_, "box", Vector3(0, 0.55, -0.75), Vector3(3.6, 0.12, 0.8), Den.LOG)
	# Des cartes punaisées, et une fenêtre sur la nuit : le volcan rougeoie.
	Props.part(set_, "box", Vector3(1.05, 2.35, 1.28), Vector3(0.95, 0.85, 0.05), Den.DARK)
	Props.part(set_, "box", Vector3(1.05, 2.35, 1.25), Vector3(0.82, 0.72, 0.04), Color("22305c"), true)
	Props.turned(set_, [Vector2(0.30, 0), Vector2(0.10, 0.34), Vector2(0, 0.34)], Vector3(1.0, 2.0, 1.22), Color("3a2230"), 12).scale.z = 0.1
	Props.part(set_, "ball", Vector3(1.0, 2.36, 1.20), Vector3(0.16, 0.07, 0.03), Color("ff6a26"), true)
	for i in 2:
		Props.part(set_, "box", Vector3(-1.15 + 0.35 * i, 2.45 - 0.35 * i, 1.28), Vector3(0.5, 0.4, 0.02), Den.CREAM).rotation.z = 0.12 - 0.2 * i
	Props.part(set_, "drum", Vector3(-0.95, 0.78, -0.6), Vector3(0.16, 0.34, 0.16), Den.CREAM)
	Props.part(set_, "ball", Vector3(-0.95, 1.04, -0.6), Vector3(0.10, 0.2, 0.10), Color("ffd35e"), true)
	Props.lamp(set_, Vector3(-0.9, 1.5, -1.5), Color("ffcf90"), 6.0, 2.2)
	Props.lamp(set_, Vector3(1.4, 2.6, -1.6), Color("ffe6c0"), 6.0, 1.1)
	var papa: Node3D = preload("res://assets/models/papa.glb").instantiate()
	set_.add_child(papa)
	Toon.apply(papa)
	Toon.as_character(papa)
	Toon.outline(papa)
	var gun := papa.find_child("Shotgun", true, false) as Node3D
	if gun:
		gun.hide()
	var anim: AnimationPlayer = papa.find_children("*", "AnimationPlayer", true, false)[0]
	anim.get_animation("reste").loop_mode = Animation.LOOP_LINEAR
	anim.play("reste")
	var alive := Alive.give(papa, "papa", ["Papa"])
	alive.sights = [Vector3(0.1, 1.75, -3.3), Vector3(1.0, 2.3, 1.0)]
	var key := Node3D.new()
	key.name = "Cle"
	view.add_child(key)
	Tresors.put(key, "cle_scarabees")
	key.scale = Vector3.ONE * 0.42
	key.position = Vector3(0.50, 1.30, -0.92)
	key.rotation = Vector3(0, 0, 0.25)
	key.hide()
	var hand := Node3D.new()
	key.add_child(hand)
	hand.position = Vector3(0.24, -0.50, 0.0)
	var grip := Grip.give(papa, hand, null, true)
	key.set_meta("grip", grip)
	var layer := CanvasLayer.new()
	view.add_child(layer)
	var rec := Ink.label(layer, "REC", 26, Color("ff5a4a"))
	rec.position = Vector2(44, 12)
	var dot := Panel.new()
	dot.add_theme_stylebox_override("panel", Ink.box(Color("ff5a4a"), Color("ff5a4a"), 0, 0))
	layer.add_child(dot)
	Ink.place(dot, 20, 24, 14, 14)
	var blink := dot.create_tween().set_loops()
	blink.tween_property(dot, "modulate:a", 0.0, 0.05).set_delay(0.6)
	blink.tween_property(dot, "modulate:a", 1.0, 0.05).set_delay(0.4)
	return view


static func view_root(view: SubViewport) -> Node3D:
	if not view.has_node("Decor"):
		var made := Node3D.new()
		made.name = "Decor"
		view.add_child(made)
	return view.get_node("Decor")
