class_name BaitMenu
extends CanvasLayer
## Le petit menu des appâts, ouvert par la touche « bait » au village comme au bord de l'eau.
## Une rangée d'étiquettes : clic, chiffre ou flèches puis Entrée pour choisir.

const TILE := 96.0
const GAP := 8.0

var _card: Panel
var _name: Label
var _perks: Label
var _was_paused := false
var _mouse := Input.MOUSE_MODE_CAPTURED


static func open(parent: Node) -> BaitMenu:
	var menu := BaitMenu.new()
	parent.add_child(menu)
	return menu


func _ready() -> void:
	layer = 40
	process_mode = PROCESS_MODE_ALWAYS
	_was_paused = get_tree().paused
	_mouse = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var ids := Baits.LIST.keys()
	var wide := ids.size() * (TILE + GAP) - GAP + 48.0
	_card = Ink.scrap(self, 0, 0, wide, 232)
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE)
	_card.position.y -= 40
	_name = Ink.label(_card, "", 22, Ink.RUST, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.place(_name, 10, 144, wide - 20, 30)
	_perks = Ink.label(_card, "", 16, Ink.BLUE, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.place(_perks, 10, 178, wide - 20, 24)
	for i in ids.size():
		var id: String = ids[i]
		var b := Ink.button(_card, "", _pick.bind(id), Ink.GOLD if id == Game.bait else Ink.PAPER)
		b.name = id
		Ink.place(b, 24 + i * (TILE + GAP), 24, TILE, 110)
		var art := Ink.sticker(b, Baits.icon(id), 16, 10, 64)
		if not Baits.owned(id):
			art.modulate = Color(0.1, 0.08, 0.12, 0.35)
		Ink.label(b, str(i + 1), 13, Ink.MUTED.darkened(0.45)).position = Vector2(8, 3)
		Ink.place(Ink.label(b, "à volonté" if id == Baits.FREE else "x%d" % int(Game.baits.get(id, 0)), 15, Ink.DARK, HORIZONTAL_ALIGNMENT_CENTER), 0, 80, TILE, 22)
		b.focus_entered.connect(_tell.bind(id))
		b.mouse_entered.connect(b.grab_focus)
	Ink.wear(_card)
	Ink.pop(_card)
	(_card.get_node(NodePath(Game.bait)) as Button).grab_focus()
	Music.cue(300, 1.6)


func _tell(id: String) -> void:
	_name.text = Baits.LIST[id].name + ("" if Baits.owned(id) else "   (en vente à la boutique)")
	_perks.text = Baits.perks(id)


func _pick(id: String) -> void:
	if not Baits.owned(id):
		Music.cue(240, 0.4)
		return
	Game.bait = id
	Game.changed.emit()
	Game.save_soon()
	Music.cue(520, 1.4)
	close()


func close() -> void:
	get_tree().paused = _was_paused
	Input.mouse_mode = _mouse
	queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("bait") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode - KEY_1 in range(Baits.LIST.size()):
		get_viewport().set_input_as_handled()
		_pick(Baits.LIST.keys()[event.physical_keycode - KEY_1])
