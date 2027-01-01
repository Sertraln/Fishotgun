class_name CoopPane
extends Control
## Ce qu'un joueur de la coop voit de ses affaires (split.gd). Ensemble, les fiches sont en rang en bas de l'écran ;
## séparés, chacune est dans le coin de sa vue, avec une petite carte. Rien d'autre : on joue de loin, sur une télé.

## Marge aux bords, que certaines télés rognent.
const EDGE := 20.0
const HIGH := 60.0
const BOARD := 0.72
## Une case du petit sac.
const SLOT := 42.0

var split: Split
var seat := 0
var who: CharacterBody3D
## Son coin d'écran, pour les messages qui le concernent (notes.gd).
var area := Rect2()
var _strip: Panel
var _row: HBoxContainer
var _face: TextureRect
var _purse: Label
var _sack: Label
var _bait: TextureRect
var _baits: Label
var _board: Control
var _chart: Control
var _aim: Label
var _lead: Compass
var _prompt: Label
var _note: Label
var _held := -1
## Le petit sac tout en bas de sa vue : ses prises, et avec quoi les prendre dans les bras.
var _bar: Control
var _bar_look := []
var _tick := 0.0
var _fade: Tween


func _init(owner_split: Split, place: int) -> void:
	split = owner_split
	seat = place
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var made: Array = split.world.hud.make_board(self)
	_board = made[0]
	_chart = made[1]
	_board.scale = Vector2.ONE * BOARD
	# La distance du but, sur le rondin du bas de sa carte.
	_aim = Ink.label(_board, "", 28, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.stroke(_aim, 10)
	Ink.place(_aim, 0, 164, 202, 38)
	_lead = Compass.new()
	_lead.world = split.world
	_lead.bare = true
	add_child(_lead)
	_build_strip()
	_bar = Control.new()
	_bar.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_bar)
	_prompt = _tag(24)
	_note = _tag(20)
	_note.modulate.a = 0.0
	Game.changed.connect(refresh)
	refresh()


func _tag(px: int) -> Label:
	var line := Ink.label(self, "", px, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.tag(line)
	return line


func _build_strip() -> void:
	_strip = Ink.scrap(self, 0, 0, 300, HIGH)
	# Son rond, à sa couleur, dépasse un peu du papier.
	var disc := Ink.panel(_strip, -6, -6, 72, 72, Kin.SEATS[seat])
	disc.clip_contents = true
	_face = Ink.sticker(disc, "res://assets/ui/portraits/pruneau.png", 7, 0, 76)
	_face.size.x = 58
	var number := Ink.label(_strip, "P%d" % (seat + 1), 21, Kin.SEATS[seat].lightened(0.25))
	Ink.stroke(number, 9)
	number.position = Vector2(48, 38)
	_row = HBoxContainer.new()
	_row.mouse_filter = MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override("separation", 6)
	_strip.add_child(_row)
	Ink.place(_row, 84, 0, 0, HIGH)
	_icon("res://assets/textures/fish_scale.png")
	_purse = _figure()
	_icon("res://assets/ui/icons/bag.png")
	_sack = _figure()
	_bait = _icon(Baits.icon(Baits.FREE))
	_baits = _figure()


func _icon(path: String) -> TextureRect:
	var art := Ink.sticker(_row, path, 0, 0, 32)
	art.custom_minimum_size = Vector2(32, 32)
	art.size_flags_vertical = SIZE_SHRINK_CENTER
	return art


func _figure() -> Label:
	var l := Ink.label(_row, "", 25, Ink.INK)
	l.size_flags_vertical = SIZE_SHRINK_CENTER
	# De l'air avant l'image suivante.
	var room := StyleBoxEmpty.new()
	room.content_margin_right = 8
	l.add_theme_stylebox_override("normal", room)
	return l


func refresh() -> void:
	if seat >= Party.size():
		return
	var kit: Game.Kit = Game.kits[seat]
	_face.texture = load("res://assets/ui/portraits/%s.png" % Kin.LIST[Party.hero(seat)].id)
	_purse.text = str(Game.scales)
	_sack.text = "%d/%d" % [kit.bag.size(), Game.bag_slots]
	_sack.add_theme_color_override("font_color", Ink.INK if kit.bag.size() < Game.bag_slots else Color("b8321f"))
	_bait.texture = load(Baits.icon(kit.bait))
	_baits.text = "" if kit.bait == Baits.FREE else "x%d" % int(kit.baits.get(kit.bait, 0))
	if kit.held != _held:
		_held = kit.held
		if _held >= 0:
			_say(BagBar.describe(kit.bag[_held]))


## Refait quand le sac, le poisson tenu ou la manette a changé.
func _lay_bar() -> void:
	var kit: Game.Kit = Game.kits[seat]
	var padded := Party.padded(seat)
	var side := minf(SLOT, (area.size.x - 130.0) / maxi(Game.bag_slots, kit.bag.size()) - 5.0)
	var look := [kit.bag.duplicate(), Game.bag_slots, kit.held, padded, Pad.kind(Party.pads[seat]), side]
	if look == _bar_look:
		return
	_bar_look = look
	for old in _bar.get_children():
		old.queue_free()
	var x := 0.0
	if padded:
		x = _cap(Game.pad_word("LB", look[4]), 0.0, side)
	for i in maxi(Game.bag_slots, kit.bag.size()):
		var full := i < kit.bag.size()
		var on := i == kit.held
		var box := Ink.panel(_bar, x, -7.0 if on else 0.0, side, side)
		box.add_theme_stylebox_override("panel", Ink.worn(Ink.LABEL, Ink.GOLD if on else Ink.CARD if full else Ink.FADED, 5))
		if full:
			Ink.catch_icon(box, kit.bag[i], side * 0.1, side * 0.1, side * 0.8)
		if not padded:
			# Les chiffres du clavier s'arrêtent à 9.
			var number := Ink.label(box, str(i + 1) if i < 9 else "", 15, Ink.PAPER if full else Color(Ink.PAPER, 0.75))
			Ink.stroke(number, 6)
			number.position = Vector2(2, -9)
		x += side + 5.0
	if padded:
		x = _cap(Game.pad_word("RB", look[4]), x, side)
	_bar.size = Vector2(x - 5.0, side)


## Une gâchette, en petite touche sombre à côté des cases. Renvoie où continuer.
func _cap(word: String, x: float, side: float) -> float:
	var key := Ink.panel(_bar, x, side / 2.0 - 12.0, 40, 24, Ink.DARK, Ink.PAPER)
	key.add_theme_stylebox_override("panel", Ink.box(Color("3b3d4c"), Ink.DARK, 8, 3))
	var l := Ink.label(key, word, 15, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Ink.place(l, 0, 0, 40, 24)
	return x + 45.0


## Le poisson qu'il vient de prendre dans ses bras.
func _say(copy: String) -> void:
	_note.text = copy
	if _fade:
		_fade.kill()
	_note.modulate.a = 1.0
	_fade = create_tween()
	_fade.tween_interval(3.2)
	_fade.tween_property(_note, "modulate:a", 0.0, 0.4)


## « k » : de 0, tous dans la même image, à 1, chacun la sienne. Les fiches s'effacent, et reparaissent à leur place.
func cover(one: CharacterBody3D, k: float) -> void:
	who = one
	var hud: CanvasLayer = split.world.hud
	var alone := k > 0.5
	area = split.frame_of(one) if alone else Rect2(Vector2.ZERO, size)
	visible = hud._overlay
	modulate.a = smoothstep(0.72, 1.0, k) if alone else 1.0 - smoothstep(0.0, 0.3, k)
	# Qui pêche a autre chose à regarder : sa boîte d'appâts dit déjà tout.
	_strip.visible = not one.fishing
	_board.visible = alone and not one.fishing
	var aimed: bool = _board.visible and is_instance_valid(hud.pin)
	_aim.visible = aimed
	_bait.visible = not alone
	_baits.visible = not alone and _baits.text != ""
	# Séparés, le petit sac dit déjà combien il en porte.
	_sack.visible = not alone
	_row.get_child(2).visible = not alone
	_bar.visible = alone and not one.occupied()
	if _bar.visible:
		_lay_bar()
		_bar.position = Vector2(area.get_center().x - _bar.size.x / 2.0, area.end.y - _bar.size.y - 10.0).round()
	_strip.size.x = 96.0 + _row.get_combined_minimum_size().x
	_lead.visible = aimed and hud.compass.lead
	if alone:
		_strip.position = area.position + Vector2(EDGE + 6.0, EDGE)
		_board.position = Vector2(area.end.x - 202.0 * BOARD - EDGE + 4.0, area.position.y + 10.0)
	else:
		var room := (size.x - 2.0 * EDGE) / Party.size()
		_strip.position = Vector2(EDGE + 6.0 + seat * room + (room - _strip.size.x) / 2.0, size.y - HIGH - EDGE)
	if aimed:
		var way: Vector3 = hud.pin.global_position - one.global_position
		_aim.text = "%d m" % roundi(Vector2(way.x, way.z).length())
		_lead.who = one
		_lead.pin = hud.pin
		_lead.lead = true
		_lead.position = Vector2(area.get_center().x - Compass.WIDE / 2.0, area.position.y - 22.0)
	_tell(alone)


## Ce qu'il peut faire ici, en bas de sa vue. Dans la même image, une seule ligne pour tous ceux qui peuvent la même
## chose, avec leurs numéros ; les autres s'empilent.
func _tell(alone: bool) -> void:
	var copy: String = split.world.prompts.get(who, "")
	if copy and not alone:
		var able: Array = split.world.players.filter(func(one): return split.world.prompts.get(one, "") == copy).map(func(one): return one.seat)
		copy = "" if able[0] != seat else copy.replace("[E]", "[E]   " + " ".join(able.map(func(i): return "P%d" % (i + 1))) + "  ")
	_prompt.visible = copy != ""
	_note.visible = copy == "" and _note.modulate.a > 0.0
	var foot := area.end.y - 62.0
	if _bar.visible:
		foot = _bar.position.y - 46.0
	if not alone:
		foot -= HIGH + 14.0
		for other in split.panes.slice(0, seat):
			foot -= 48.0 * float(other._prompt.visible or other._note.visible)
	if copy:
		Ink.button_prompt(_prompt, copy, "interact", Party.padded(seat), Party.pads[seat])
	for line: Label in [_prompt, _note]:
		Ink.place(line, area.position.x, foot, area.size.x, 32)


func _process(delta: float) -> void:
	_tick -= delta
	if _board.visible and is_visible_in_tree() and _tick <= 0.0 and not get_tree().paused:
		_tick = 0.055
		_chart.follow(who, split.world.hud.pin)
