class_name HeroPick
extends Control
## Le choix du lapin, vu d'au-dessus du panier : on survole un petit pour le connaître, on clique dessus,
## et on confirme en bas. Aux flèches ou à la manette, on passe de l'un à l'autre. Une manette de plus rejoint
## avec Y : chaque joueur a sa couleur, et prendre le lapin d'un autre échange les deux.

## À cette distance de son museau (en pixels), la souris survole un petit.
const REACH := 120.0

var _cam: Camera3D
var _babies: Array[Node3D]
## Combien chacun se dresse, de 0 à 1 : intro.gd s'en sert pour les poser.
var _lift: Array
## Le lapin de chaque joueur (sa place dans Kin.LIST), P1 en premier, et la manette de chacun.
var _picks: Array[int] = Party.heroes()
var _pads: Array[int] = Party.pads.duplicate()
var _over := -1
## Le dernier lapin choisi : c'est lui que la fiche présente quand la souris ne montre personne.
var _last := Kin.hero()
var _shown := -1
var _card: Panel
var _name: Label
var _coat: Label
var _about: Label
var _tags: Array[Label] = []
var _go: Button
var _more: Label
## Où penche chaque stick, pour ne bouger qu'une fois par geste.
var _lean := {}


## Une fois tout le monde servi, la partie se joue avec ces lapins-là (party.gd).
func pick(cam: Camera3D, babies: Array[Node3D], lift: Array) -> void:
	_cam = cam
	_babies = babies
	_lift = lift
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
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
		var tag := Ink.label(self, "", 23, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
		Ink.stroke(tag, 8)
		_tags.append(tag)
	_more = Ink.label(self, "", 18, Ink.PAPER)
	Ink.stroke(_more, 8)
	Ink.place(_more, 34, size.y - 84, 420, 60)
	var chosen := [false]
	_go = Ink.button(self, "C'est parti !", func(): chosen[0] = true, Color("f5a33b"), 26)
	Ink.place(_go, size.x / 2.0 - 170, size.y - 80, 340, 58)
	_go.grab_focus()
	if Pad.showing() and Input.get_connected_joypads() and _picks.size() == 1:
		_pads[0] = Input.get_connected_joypads()[0]
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.35)
	_name_them()
	while not chosen[0]:
		await get_tree().process_frame
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	Music.sfx("catch")
	for i in 4:
		_lift[i] = 0.0
	queue_free()
	Party.seat_all(_picks, _pads)


func _spot(i: int, high: float) -> Vector2:
	return _cam.unproject_position(_babies[i].to_global(Vector3.UP * high))


## Ce joueur prend ce lapin ; s'il était à un autre, ils échangent.
func _take(player: int, i: int) -> void:
	var other := _picks.find(i)
	if other >= 0:
		_picks[other] = _picks[player]
	_picks[player] = i
	_last = i
	Music.sfx("knock")
	_name_them()


## Au-dessus de chacun, son nom ; et devant, le joueur qui l'a pris, à sa couleur.
func _name_them() -> void:
	for i in 4:
		var player := _picks.find(i)
		_tags[i].text = Kin.title(i) if player < 0 else "P%d  %s" % [player + 1, Kin.title(i)]
		var back := Ink.box(Color(Ink.DARK, 0.55) if player < 0 else Kin.SEATS[player], Ink.DARK, 0 if player < 0 else 3, 0 if player < 0 else 3)
		back.set_content_margin_all(5)
		back.content_margin_left = 14
		back.content_margin_right = 14
		_tags[i].add_theme_stylebox_override("normal", back)
		_tags[i].reset_size()
		_tags[i].pivot_offset = _tags[i].size / 2.0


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
		_tags[i].position = (_spot(i, 3.45 if i < 2 else -0.35) - Vector2(_tags[i].size.x / 2.0, _tags[i].size.y if i < 2 else 0.0) + Vector2(26 if i % 2 else -26, 0)).round()
		_tags[i].scale = _tags[i].scale.lerp(Vector2.ONE * (1.12 if i == _shown else 1.0), 1.0 - exp(-14.0 * delta))
		_lift[i] = move_toward(_lift[i], 1.0 if i == _shown else (0.45 if i in _picks else 0.0), delta * 5.0)
	var free := Input.get_connected_joypads().any(func(d): return not d in _pads)
	var lines := PackedStringArray()
	if free and _picks.size() < Party.MOST:
		lines.append("Une manette de plus ?   [Y]   Rejoindre")
	if _picks.size() > 1:
		lines.append("P2 à P4 :   [B]   Partir")
	_more.text = "\n".join(lines)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		var near := range(4)
		near.sort_custom(func(a, b): return _spot(a, 1.3).distance_to(event.position) < _spot(b, 1.3).distance_to(event.position))
		_over = near[0] if _spot(near[0], 1.3).distance_to(event.position) < REACH else -1
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _over >= 0:
			_take(0, _over)
			accept_event()


func _input(event: InputEvent) -> void:
	# Avant les boutons, qui prendraient les flèches pour eux.
	var pad: int = event.device if event is InputEventJoypadButton or event is InputEventJoypadMotion else -1
	var player := maxi(0, _pads.find(pad))
	if event is InputEventJoypadButton and event.pressed:
		# Cette manette bougeait le lapin de P1, qui a donc aussi un clavier : elle devient P2.
		if event.button_index == JOY_BUTTON_Y and _pads == [pad]:
			_pads[0] = Party.KEYBOARD
		if event.button_index == JOY_BUTTON_Y and not pad in _pads and _picks.size() < Kin.SEATS.size():
			_pads.append(pad)
			_picks.append(range(4).filter(func(i): return not i in _picks)[0])
			_last = _picks[-1]
			Music.sfx("catch")
			_name_them()
			get_viewport().set_input_as_handled()
			return
		if event.button_index == JOY_BUTTON_B and player > 0:
			_pads.remove_at(player)
			_picks.remove_at(player)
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
	_take(player, _picks[player] ^ (1 if way.x else 2))
	get_viewport().set_input_as_handled()
