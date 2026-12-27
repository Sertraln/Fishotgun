class_name BagBar
extends Control
## Le sac, en bas de l'écran : une case par prise, avec sa mutation en haut et sa taille en bas.
## Les chiffres (ou la croix de la manette) mettent un poisson dans les bras du lapin.
## Les coquillages sont comptés à droite des cases : ils ne prennent pas de place.

var _known := []
var _held := -2
var _slots: Array[Panel] = []
var _shells: Control
var _shell_count := -1
var _note: Label
var _fade: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	offset_top = -100
	offset_bottom = -14
	_note = Ink.label(self, "", 18, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.tag(_note)
	_note.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	_note.offset_top = -46
	_note.offset_bottom = -20
	_note.modulate.a = 0.0
	Game.changed.connect(refresh)
	resized.connect(_layout)
	refresh()


func _side() -> float:
	return 80.0 if Game.bag_slots < 7 else 60.0


func refresh() -> void:
	# Le sac ne change pas à chaque écaille gagnée : on ne redessine que s'il a bougé.
	var now := [Game.bag_slots, Game.bag.duplicate()]
	var before: int = _known[1].size() if _known else Game.bag.size()
	if now != _known:
		_known = now
		_build()
		if Game.bag.size() > before:
			Ink.pop(_slots[mini(Game.bag.size(), _slots.size()) - 1])
	if Game.shells != _shell_count:
		var found := _shell_count >= 0 and Game.shells > _shell_count
		_shell_count = Game.shells
		_build_shells()
		if found:
			Ink.pop(_shells)
	if Game.held != _held:
		_held = Game.held
		_layout()
		if _held >= 0:
			say(describe(Game.bag[_held]))


static func describe(fish: Dictionary) -> String:
	var info := FishDB.get_fish(FishDB.index_of(fish.id))
	var mutation: String = FishDB.MUTATIONS[fish.mut].name
	return "%s%s, %s, %s \ue000" % [info.name, " " + mutation if mutation else "", size_text(fish.cm), Ink.short(Game.price(fish))]


static func size_text(cm: int) -> String:
	return "%d cm" % cm if cm < 300 else ("%.2f m" % (cm / 100.0)).replace(".", ",")


func say(copy: String) -> void:
	_note.text = copy
	if _fade:
		_fade.kill()
	_note.modulate.a = 1.0
	_fade = create_tween()
	_fade.tween_interval(3.2)
	_fade.tween_property(_note, "modulate:a", 0.0, 0.4)


func _build() -> void:
	for s in _slots:
		s.queue_free()
	_slots.clear()
	for i in maxi(Game.bag_slots, Game.bag.size()):
		_slots.append(slot(self, i, _side()))
	_build_shells()


func _build_shells() -> void:
	if _shells:
		_shells.queue_free()
	_shells = shells(self, _side()) if Game.shells > 0 else null
	_layout()


func _layout() -> void:
	var side := _side()
	var row := _slots.size() * (side + 7.0)
	# Cases et coquillages sont centrés ensemble, entre l'heure et l'arme.
	var from := (size.x - row - (side * 0.8 + 5.0 if _shells else -7.0)) / 2.0
	for i in _slots.size():
		var on := i == Game.held
		_slots[i].position = Vector2(from + i * (side + 7.0), size.y - side - (9.0 if on else 0.0))
		# Le poisson porté : étiquette dorée. Les places vides : papier passé.
		_slots[i].add_theme_stylebox_override("panel", Ink.worn(Ink.LABEL, Ink.GOLD if on else Ink.CARD if i < Game.bag.size() else Ink.FADED, 5))
	if _shells:
		_shells.position = Vector2(from + row + 5.0, size.y - side)


## Une case : icône, mutation en haut au centre, taille en bas au centre. Sert aussi à la boutique.
static func slot(parent: Node, i: int, side: float) -> Panel:
	var p := Ink.panel(parent, 0, 0, side, side)
	p.add_theme_stylebox_override("panel", Ink.worn(Ink.LABEL, Ink.CARD if i < Game.bag.size() else Ink.FADED, 5))
	if i >= Game.bag.size():
		var number := Ink.label(p, str(i + 1), 17, Color(Ink.INK, 0.4), HORIZONTAL_ALIGNMENT_CENTER)
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		Ink.place(number, 0, 0, side, side)
		return p
	var fish: Dictionary = Game.bag[i]
	Ink.catch_icon(p, fish, side * 0.11, side * 0.11, side * 0.78)
	var mutation: Dictionary = FishDB.MUTATIONS[fish.mut]
	for line: Array in [[mutation.name, 2.0, 12, mutation.color], [size_text(fish.cm), side - 22.0, 13, Ink.PAPER]]:
		var l := Ink.label(p, line[0], line[2], line[3], HORIZONTAL_ALIGNMENT_CENTER)
		Ink.place(l, 0, line[1], side, 17)
		_outline(l)
	return p


## Les coquillages ramassés et leur nombre, sans fond pour ne pas passer pour une case.
static func shells(parent: Node, side: float, on_paper := false) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	Ink.place(c, 0, 0, side * 0.8, side)
	var icon := Ink.sticker(c, "res://assets/ui/icones/coquillage.png", side * 0.04, side * 0.06, side * 0.72)
	Ink.cutout(icon, side * 0.72, Ink.Look.STICKER, 1.16)
	var count := Ink.label(c, str(Game.shells), 17, Ink.DARK if on_paper else Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.place(count, 0, side - 22.0, side * 0.8, 21)
	if not on_paper:
		_outline(count)
	return c


static func _outline(l: Label) -> void:
	l.add_theme_color_override("font_outline_color", Color("0d0a0c"))
	l.add_theme_constant_override("outline_size", 5)
