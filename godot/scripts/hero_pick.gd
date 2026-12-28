class_name HeroPick
extends Control
## Le choix du lapin, vu d'au-dessus du panier. Chaque joueur a son jeton à sa couleur, qu'il promène d'un petit à
## l'autre (stick, croix, flèches, ou un clic). On peut être plusieurs sur le même le temps de se décider ; mais P1 ne
## lance la partie que lorsque chacun a le sien et que les autres ont dit « prêt ».
## En ligne, chacun est devant son écran : on voit les jetons des autres, et leur souris en transparence.
## Tout ce qui y bouge est noté (Game.pick_log) : à la fin, le même écran se rejoue tout seul au Terminus (terminus.gd).

## À cette distance de son museau (en pixels), la souris survole un petit.
const REACH := 120.0
## Les petits dorment ; celui qu'on montre ouvre les yeux à sa façon : [seconde, regard, bouche, tête (Alive.tilt)].
const WAKES := [
	# Pruneau : grands ouverts d'un coup, et déjà en train de regarder partout.
	[[0.0, "wide", "o", Vector3.ZERO], [0.45, "left", "o", Vector3(0, 0.35, 0)], [0.95, "right", "own", Vector3(0, -0.35, 0)], [1.45, "open", "own", Vector3(0, 0, 0.12)]],
	# Civet : un œil, juste pour voir qui c'est ; il se rendort ; bon, d'accord, les deux.
	[[0.0, "shut", "own", Vector3(-0.1, 0, 0.1)], [0.3, "wink", "own", Vector3(-0.05, 0, 0.18)], [1.3, "shut", "talk", Vector3(-0.16, 0, 0.1)], [1.8, "half", "own", Vector3.ZERO], [2.9, "open", "own", Vector3.ZERO]],
	# Terrine : les yeux mi-clos, un regard en coin, et ce petit sourire.
	[[0.0, "half", "own", Vector3(0, 0.2, 0)], [0.55, "right", "own", Vector3(0, 0.3, -0.12)], [1.35, "happy", "own", Vector3(0, 0.1, -0.16)], [1.9, "open", "own", Vector3(0, 0, -0.14)]],
	# Moutarde : debout avant d'être réveillé, les yeux ensuite.
	[[0.0, "shut", "big", Vector3(0.1, 0, 0)], [0.28, "wide", "big", Vector3(0.1, 0, 0)], [0.8, "happy", "big", Vector3.ZERO], [1.2, "open", "big", Vector3.ZERO]],
]
## Ce qu'on garde du choix : ses dernières secondes, sans les longs silences. Et l'écart entre deux notes de la souris.
const KEPT := 12.0
const SILENCE := 1.5
const MOUSE_BEAT := 0.08
## Leur bouche quand ils dorment.
const SNORES := ["own", "o", "own", "talk"]

var _cam: Camera3D
var _babies: Array[Node3D]
## Combien chacun se dresse, de 0 à 1 : intro.gd s'en sert pour les poser.
var _lift: Array
## Le lapin de chaque joueur (sa place dans Kin.LIST), P1 en premier, la manette de chacun, et qui est prêt.
var _picks: Array[int] = Party.heroes()
var _pads: Array[int] = Party.pads.duplicate()
var _ready_: Array[bool] = []
var _over := -1
## Le dernier lapin choisi : c'est lui que la fiche présente quand la souris ne montre personne.
var _last := Kin.hero()
var _shown := -1
var _card: Panel
var _name: Label
var _coat: Label
var _about: Label
var _tags: Array[Label] = []
var _tokens: Array[Label] = []
var _go: Button
var _more: VBoxContainer
var _more_look := ""
var _chosen := false
var _ghosts: Control
var _tick := 0.0
## Les notes : [seconde, lapin de chacun, qui est prêt, lapin montré, souris de chacun (x et y entre 0 et 1)].
var _log := []
var _still := 0.0
var _mice := {}
## Vrai quand l'écran se rejoue : plus personne ne le touche.
var _told := false
## À quelle hauteur, au-dessus de ceux de derrière, s'écrit leur nom : les bébés ont une grosse tête.
var _top := 3.45
## Où penche chaque stick, pour ne bouger qu'une fois par geste.
var _lean := {}


## Une fois tout le monde servi, la partie se joue avec ces lapins-là (party.gd).
func pick(cam: Camera3D, babies: Array[Node3D], lift: Array) -> void:
	_set_up(cam, babies, lift)
	if Pad.showing() and Input.get_connected_joypads() and _picks.size() == 1:
		_pads[0] = Input.get_connected_joypads()[0]
	if Net.on():
		_haunt()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_name_them()
	while not _chosen:
		await get_tree().process_frame
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	Music.sfx("catch")
	for i in 4:
		_lift[i] = 0.0
	_still = maxf(_still, MOUSE_BEAT)
	_note(0.0, true)
	Game.pick_log = trimmed(_log)
	queue_free()
	if Net.on():
		var own: Array[int] = [_picks[Net.seat()]]
		Party.seat_all(own, [Party.pads[0]] as Array[int])
		Net.tell({"hero": own[0], "chosen": true})
	else:
		Party.seat_all(_picks, _pads)


func _set_up(cam: Camera3D, babies: Array[Node3D], lift: Array) -> void:
	_cam = cam
	_babies = babies
	_lift = lift
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	# Le stick droit y choisit comme le gauche : pas de curseur de manette ici.
	add_to_group("no_hands")
	var ask := Ink.label(self, "Qui es-tu, dans cette histoire ?", 38, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.stroke(ask, 10)
	Ink.place(ask, 0, 12, size.x, 54)
	_card = Ink.scrap(self, size.x - 420, 200, 380, 270)
	var corner := Node2D.new()
	_card.add_child(corner)
	_name = Ink.name_tag(corner)
	_coat = Ink.label(_card, "", 20, Color("a3581c"))
	_about = Ink.label(_card, "", 22, Ink.DARK)
	for l: Label in [_coat, _about]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Ink.place(_coat, 30, 40, 320, 56)
	Ink.place(_about, 30, 104, 320, 150)
	for i in 4:
		_tags.append(_pill(23, Color(Ink.DARK, 0.55), 0))
	for i in 4:
		_tokens.append(_pill(21, Kin.SEATS[i], 3))
	_more = VBoxContainer.new()
	_more.mouse_filter = MOUSE_FILTER_IGNORE
	_more.alignment = BoxContainer.ALIGNMENT_END
	add_child(_more)
	Ink.place(_more, 34, size.y - 150, 460, 124)
	_go = Ink.button(self, "", func(): if not _told: _launch(), Color("f5a33b"), 26)
	Ink.place(_go, size.x / 2.0 - 190, size.y - 80, 380, 58)
	_go.grab_focus()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.35)


# --- Le même choix, des heures plus tard --------------------------------------------------

## Rejoue ces notes à leur vitesse : les jetons, la fiche et les souris refont ce que les joueurs ont fait.
func replay(cam: Camera3D, babies: Array[Node3D], lift: Array, told: Array) -> void:
	_told = true
	_top = 2.75
	set_process_input(false)
	set_process_unhandled_input(false)
	_picks.assign(told[0][1])
	_ready_.assign(told[0][2])
	_over = told[0][3]
	_set_up(cam, babies, lift)
	_go.mouse_filter = MOUSE_FILTER_IGNORE
	_name_them()
	_ghosts = Control.new()
	_ghosts.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_ghosts)
	_ghosts.draw.connect(func():
		for i: int in _mice:
			_ghosts.draw_texture(PadHands.ARROW, Vector2(_mice[i][0], _mice[i][1]) * size))
	await get_tree().create_timer(0.6, false).timeout
	var clock: float = told[0][0]
	for k in told.size():
		var now: Array = told[k]
		var before: Array = told[maxi(k - 1, 0)]
		while clock < now[0]:
			await get_tree().process_frame
			clock += get_process_delta_time()
			# Entre deux notes proches, la souris glisse ; après un arrêt, elle repart d'où elle était.
			for i: int in now[4]:
				var from: Array = before[4].get(i, now[4][i])
				var way := clampf(1.0 - (now[0] - clock) / MOUSE_BEAT, 0.0, 1.0)
				_mice[i] = [lerpf(from[0], now[4][i][0], way), lerpf(from[1], now[4][i][1], way)]
		_mice = now[4].duplicate()
		if now[1] != before[1]:
			Music.sfx("knock")
		elif now[2] != before[2]:
			Music.sfx("catch")
		_picks.assign(now[1])
		_ready_.assign(now[2])
		_over = now[3]
		_name_them()
	await get_tree().create_timer(0.7, false).timeout
	# « C'est parti ! » s'enfonce tout seul.
	_go.pivot_offset = _go.size / 2.0
	var push := create_tween()
	push.tween_property(_go, "scale", Vector2.ONE * 0.92, 0.07)
	push.tween_property(_go, "scale", Vector2.ONE, 0.12)
	Music.sfx("catch")
	await get_tree().create_timer(0.35, false).timeout
	for i in 4:
		_lift[i] = 0.0
	queue_free()


## Ce qui a changé à l'écran depuis la dernière note, s'il y a quelque chose.
func _note(delta: float, last := false) -> void:
	_still += delta
	var now := [_picks.duplicate(), _ready_.duplicate(), _shown, _mice.duplicate()]
	if _log:
		var old: Array = _log[-1].slice(1)
		if not last and (now == old or (now.slice(0, 3) == old.slice(0, 3) and _still < MOUSE_BEAT)):
			return
	_log.append([snappedf((_log[-1][0] if _log else 0.0) + minf(_still, SILENCE), 0.001)] + now)
	_still = 0.0


## Une note lue dans la sauvegarde est-elle entière ?
static func sound(one: Variant) -> bool:
	return one is Array and one.size() == 5 and one[0] is float and one[1] is Array and one[2] is Array and one[3] is int and one[4] is Dictionary \
		and one[1].size() in range(1, 5) and one[2].size() == one[1].size() and one[1].all(func(i): return i in range(4)) and one[3] in range(4)


## Seulement les dernières secondes.
static func trimmed(told: Array) -> Array:
	return told.filter(func(one): return one[0] >= told[-1][0] - KEPT)


## Ce que le client du Terminus va faire. Il finit toujours sur ceux qu'on joue aujourd'hui ; sans notes (une partie
## d'avant), il passe d'un lapin à l'autre.
static func last_choice() -> Array:
	var cast: Array = Party.cast()
	var told: Array = Game.pick_log.duplicate()
	if told.is_empty():
		for k in range(3, -1, -1):
			told.append([(3 - k) * 0.9, cast.map(func(i): return (i + k) % 4), cast.map(func(_i): return true), (cast[0] + k) % 4, {}])
	var picked: Array = told[-1][1].duplicate()
	var wanted := cast.duplicate()
	picked.sort()
	wanted.sort()
	if picked != wanted:
		told.append([told[-1][0] + 1.0, cast, cast.map(func(_i): return true), cast[0], {}])
	return told


# --- En ligne --------------------------------------------------------------------------------

func _haunt() -> void:
	Net.changed.connect(_hear)
	Net.settled.connect(func(): _chosen = _picks.count(_picks[Net.seat()]) == 1)
	_ghosts = Control.new()
	_ghosts.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_ghosts)
	_ghosts.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_ghosts.draw.connect(func():
		for i in Net.team.size():
			if i == Net.seat() or Net.team[i].chosen or not Net.cursors.has(Net.team[i].peer):
				continue
			var at: Vector2 = Net.cursors[Net.team[i].peer] * size
			_ghosts.draw_texture(PadHands.ARROW, at, Color(Kin.SEATS[i], 0.4))
			_ghosts.draw_string(get_theme_default_font(), at + Vector2(26, 34), "P%d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(Kin.SEATS[i], 0.55)))
	_hear()


## L'équipe telle que P1 la voit. Mon propre jeton ne m'attend pas : je le bouge tout de suite.
func _hear() -> void:
	if not Net.on():
		# P1 est parti : on finit de choisir tout seul.
		_picks = [_picks[mini(_mine, _picks.size() - 1)]]
		_ready_ = [false]
		_mine = 0
		_name_them()
		return
	var own := _picks[_mine] if _heard else int(Net.team[Net.seat()].hero)
	_heard = true
	_mine = Net.seat()
	_picks.assign(Net.team.map(func(one): return one.hero))
	_ready_.assign(Net.team.map(func(one): return one.ready or one.chosen))
	_picks[_mine] = own
	_last = own if _last < 0 else _last
	_name_them()

var _heard := false
var _mine := 0


## Celui qui lance : le premier de ceux qui choisissent encore.
func _lead() -> int:
	return maxi(0, Net.team.find_custom(func(one): return not one.chosen)) if Net.on() else 0


## Où en est le réveil de ce petit, après tant de secondes (négatives : il dort).
static func wake(i: int, since: float) -> Array:
	var now := [0.0, "shut", SNORES[i], Vector3.ZERO]
	for step: Array in WAKES[i]:
		if since >= step[0]:
			now = step
	return now


func _pill(px: int, color: Color, edge: int) -> Label:
	var tag := Ink.label(self, "", px, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.stroke(tag, 8)
	var back := Ink.box(color, Ink.DARK, edge, edge)
	back.set_content_margin_all(5)
	back.content_margin_left = 14
	back.content_margin_right = 14
	tag.add_theme_stylebox_override("normal", back)
	return tag


func _spot(i: int, high: float) -> Vector2:
	return _cam.unproject_position(_babies[i].to_global(Vector3.UP * high))


## Ce joueur se met sur ce lapin, même si un autre y est déjà.
func _take(player: int, i: int) -> void:
	_picks[player] = i
	_ready_[player] = false
	_last = i
	Music.sfx("knock")
	_name_them()
	if Net.on():
		Net.tell({"hero": i, "ready": false})


## Ce qui empêche de partir, ou rien.
func _missing() -> String:
	for i in _picks.size():
		if _picks.count(_picks[i]) > 1:
			return "Un lapin chacun !"
	for i in _picks.size():
		if i != _lead() and not _ready_[i]:
			return "P%d n'est pas prêt" % (i + 1)
	return ""


## P1 lance la partie. En ligne, le bouton des autres dit seulement qu'ils sont prêts.
func _launch() -> void:
	if Net.on() and _mine != _lead():
		_ready_[_mine] = not _ready_[_mine]
		Music.sfx("catch" if _ready_[_mine] else "knock")
		Net.tell({"ready": _ready_[_mine]})
		_name_them()
		return
	if _missing() == "":
		if Net.on():
			Net.settle.rpc()
		else:
			_chosen = true
		return
	Music.sfx("buzz")
	_go.pivot_offset = _go.size / 2.0
	var shake := _go.create_tween()
	for turn: float in [0.03, -0.03, 0.0]:
		shake.tween_property(_go, "rotation", turn, 0.06)


## Sous chaque petit, son nom ; et à côté, les jetons des joueurs qui le veulent.
func _name_them() -> void:
	while _ready_.size() < _picks.size():
		_ready_.append(false)
	for i in 4:
		_tags[i].text = Kin.title(i)
		_tags[i].reset_size()
		_tags[i].pivot_offset = _tags[i].size / 2.0
		_tokens[i].visible = i < _picks.size()
		if i < _picks.size():
			_tokens[i].text = "P%d prêt" % (i + 1) if i != _lead() and _ready_[i] else "P%d" % (i + 1)
			_tokens[i].reset_size()
	var lack := _missing()
	if Net.on() and _mine != _lead():
		lack = "En attente de P%d…" % (_lead() + 1) if _ready_[_mine] else ""
		_go.text = lack if lack else "Je suis prêt !"
	else:
		_go.text = lack if lack else "C'est parti !"
	_go.modulate = Color(0.86, 0.82, 0.78) if lack else Color.WHITE


func _show(i: int) -> void:
	if i == _shown:
		return
	_shown = i
	Music.cue(520 + 90 * i, 1.2)
	var one: Dictionary = Kin.LIST[i]
	Ink.name_it(_name, Kin.title(i))
	_coat.text = one.coat
	_about.text = one.about
	Ink.pop(_card)


func _process(delta: float) -> void:
	_show(_over if _over >= 0 else _last)
	for i in 4:
		# Ceux de derrière au-dessus de leurs oreilles, ceux de devant sous leurs pattes : aucun museau n'est caché.
		var foot := _spot(i, _top if i < 2 else -0.35) + Vector2(26 if i % 2 else -26, 0)
		_tags[i].position = (foot - Vector2(_tags[i].size.x / 2.0, _tags[i].size.y if i < 2 else 0.0)).round()
		_tags[i].scale = _tags[i].scale.lerp(Vector2.ONE * (1.12 if i == _shown else 1.0), 1.0 - exp(-14.0 * delta))
		# À plusieurs, chaque lapin qu'un joueur montre est réveillé (au-dessus de 0,5) ; tout seul, il n'y en a qu'un.
		_lift[i] = move_toward(_lift[i], 1.0 if i == _shown else (0.6 if _picks.size() > 1 else 0.3) if i in _picks else 0.0, delta * 5.0)
		# Les jetons en rang, de l'autre côté du nom ; ils y glissent.
		var here := range(_picks.size()).filter(func(p): return _picks[p] == i)
		var wide := -6.0
		for p: int in here:
			wide += _tokens[p].size.x + 6.0
		var x := foot.x - wide / 2.0
		for p: int in here:
			var goal := Vector2(x, _tags[i].position.y - _tokens[p].size.y - 6.0)
			# Devant, il n'y a pas la place au-dessous : les jetons sont du côté libre du nom.
			if i >= 2:
				goal = Vector2(x + (1 if i % 2 else -1) * (wide + _tags[i].size.x + 16.0) / 2.0, _tags[i].position.y)
			_tokens[p].position = goal if _tokens[p].position == Vector2.ZERO else _tokens[p].position.lerp(goal, 1.0 - exp(-18.0 * delta))
			x += _tokens[p].size.x + 6.0
	if _told:
		_ghosts.queue_redraw()
		return
	if Net.on():
		for i in Net.team.size():
			if i != _mine and Net.cursors.has(Net.team[i].peer):
				_mice[i] = [snappedf(Net.cursors[Net.team[i].peer].x, 0.001), snappedf(Net.cursors[Net.team[i].peer].y, 0.001)]
	_note(delta)
	if not Net.on():
		_say_more()
		return
	_ghosts.queue_redraw()
	_tick -= delta
	if _tick <= 0.0 and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and multiplayer.get_peers():
		_tick = 1.0 / 15.0
		Net.point.rpc(get_local_mouse_position() / size)


## En bas à gauche : comment rejoindre, dire « prêt » ou partir, avec les boutons de la manette concernée.
func _say_more() -> void:
	var free := Input.get_connected_joypads().filter(func(d): return not d in _pads)
	var lines := []
	if _picks.size() > 1:
		var pad: int = _pads[1]
		lines.append(["P2 à P4 :", JOY_BUTTON_A, "Prêt", pad])
		lines.append(["", JOY_BUTTON_B, "Partir", pad])
	if _picks.size() < Party.MOST and free:
		lines.append(["Appuyez sur", JOY_BUTTON_X, "pour rejoindre", free[0]])
	var look := str(lines.map(func(line): return [line[0], line[1], Pad.kind(line[3])]))
	if look == _more_look:
		return
	_more_look = look
	for old in _more.get_children():
		old.queue_free()
	for line: Array in lines:
		Ink.press_line(_more, line[0], line[1], line[2], 20, Pad.kind(line[3])).alignment = BoxContainer.ALIGNMENT_BEGIN


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_mice[_mine] = [snappedf(event.position.x / size.x, 0.001), snappedf(event.position.y / size.y, 0.001)]
		var near := range(4)
		near.sort_custom(func(a, b): return _spot(a, 1.3).distance_to(event.position) < _spot(b, 1.3).distance_to(event.position))
		_over = near[0] if _spot(near[0], 1.3).distance_to(event.position) < REACH else -1
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _over >= 0:
			_take(_mine if Net.on() else mini(Party.piloted, _picks.size() - 1), _over)
			accept_event()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and Party.pads.any(func(pad): return pad >= Party.MOCK):
			# Essai à soi seul : le clic droit passe au joueur suivant, qui se retrouve prêt.
			_ready_[Party.piloted] = true
			Party.pilot((Party.piloted + 1) % _picks.size())
			_name_them()
			accept_event()


func _input(event: InputEvent) -> void:
	# Avant les boutons, qui prendraient les flèches pour eux.
	var pad: int = event.device if event is InputEventJoypadButton or event is InputEventJoypadMotion else -1
	var player := maxi(0, _pads.find(pad))
	if event is InputEventJoypadButton and event.pressed and not Net.on() and _press(event.button_index, pad, player):
		_name_them()
		get_viewport().set_input_as_handled()
		return
	var way := Vector2i(int(event.is_action_pressed("ui_right")) - int(event.is_action_pressed("ui_left")), int(event.is_action_pressed("ui_down")) - int(event.is_action_pressed("ui_up")))
	if event is InputEventJoypadMotion:
		var stick := pad * 10 + int(event.axis)
		var same: bool = _lean.get(stick, Vector2i.ZERO) == way
		_lean[stick] = way
		if same:
			return
	if way == Vector2i.ZERO:
		return
	# Ils sont rangés en carré : 0 et 1 derrière, 2 et 3 devant.
	_over = -1
	if pad >= 0 and _pads[0] < 0 and player == 0:
		_pads[0] = pad
	if Net.on():
		player = _mine
	elif pad < 0:
		player = mini(Party.piloted, _picks.size() - 1)
	# Aux flèches ou à la manette, la souris oubliée dans un coin ne compte plus.
	_mice.erase(_mine)
	_take(player, _picks[player] ^ (1 if way.x else 2))
	get_viewport().set_input_as_handled()


## Une manette rejoint, dit « prêt », se ravise ou s'en va. Vrai si ce bouton a servi.
func _press(button: int, pad: int, player: int) -> bool:
	if button == JOY_BUTTON_X and (not pad in _pads or _pads == [pad]) and _picks.size() < Party.MOST:
		# Cette manette bougeait le lapin de P1, qui a donc aussi un clavier : elle devient P2.
		if _pads == [pad]:
			_pads[0] = Party.KEYBOARD
		_pads.append(pad)
		_picks.append(range(4).filter(func(i): return not i in _picks)[0])
		_last = _picks[-1]
		Music.sfx("catch")
		return true
	if player == 0:
		return false
	if button == JOY_BUTTON_A:
		_ready_[player] = not _ready_[player]
		Music.sfx("catch" if _ready_[player] else "knock")
		return true
	if button == JOY_BUTTON_B:
		if _ready_[player]:
			_ready_[player] = false
			return true
		_pads.remove_at(player)
		_picks.remove_at(player)
		_ready_.remove_at(player)
		return true
	return false
