extends CanvasLayer

var world: Node3D
var chart: Control
var board: Control
## Fiche du haut : écailles, jour et heure, Fishodex.
var badge: Panel
var wallet: Label
var mission: Label
var guide: Label
var pin: Node3D
var book: Control
var _tick := 0.0
var _pin_name := ""
var _notes: Notes
var map_key: Label
var bag_bar: BagBar
var gear: GearPanel
## La pioche volcanique, tant qu'on l'a sur soi.
var pickaxe: Control
## Quêtes en cours, l'une sous l'autre, et ce qu'elles affichaient (pour ne les refaire que si ça change).
var _quests: Control
var _quests_shown := ""
var _shine: ColorRect
var _glow := 0.0
var _ready_for_input := false
var _overlay := true

func setup() -> void:
	world = get_parent()
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Cadre et étiquette en pixel art (101 et 87 texels de large), la carte dans le trou du cadre.
	board = Control.new()
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(board)
	board.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	board.position = Vector2(get_viewport().get_visible_rect().size.x - 214, 9)
	chart = preload("res://scripts/lake_map.gd").tiny(board, 26, 26, 150)
	var legend := _wood("etiquette", 14, 194)
	_wood("cadre", 0, 0)
	map_key = Ink.label(legend, "", 14, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.stroke(map_key, 5)
	Ink.place(map_key, 0, 16, 174, 20)
	legend.clip_contents = true
	# Reflet qui balaie l'étiquette tant qu'un lac découvert attend sur la carte.
	_shine = ColorRect.new()
	_shine.color = Color(1, 1, 1, 0.55)
	_shine.rotation = 0.35
	_shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend.add_child(_shine)
	Ink.place(_shine, -40, -8, 18, 48)
	bag_bar = BagBar.new()
	add_child(bag_bar)
	gear = GearPanel.new()
	add_child(gear)
	_carry_pickaxe()
	badge = Ink.scrap(self, 22, 20, 376, 92)
	Ink.sticker(badge, "res://assets/textures/fish_scale.png", 17, 13, 32)
	wallet = Ink.label(badge, "", 24, Ink.RUST)
	wallet.position = Vector2(57, 11)
	mission = Ink.label(badge, "", 17, Ink.INK)
	mission.position = Vector2(20, 50)
	# Le jour et l'heure, à droite des écailles sur la même fiche.
	var clock: Label = $Clock
	clock.reparent(badge)
	Ink.place(clock, 150, 17, 206, 22)
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	clock.add_theme_font_size_override("font_size", 16)
	clock.add_theme_color_override("font_color", Ink.INK)
	guide = Ink.label(self, "", 18)
	guide.position = Vector2(48, 130)
	Ink.tag(guide)
	Ink.tag($Prompt)
	# Au-dessus du sac.
	$Prompt.offset_top = -224.0
	$Prompt.offset_bottom = -184.0
	_quests = Control.new()
	_quests.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quests.position = Vector2(22, 180)
	add_child(_quests)
	_notes = Notes.new()
	add_child(_notes)
	Game.changed.connect(refresh)
	Game.save_failed.connect(func(): toast("Sauvegarde impossible !"))
	refresh()
	_ready_for_input = true
	if Game.catches == 0 and Game.pending_index() < 0:
		route(5)
	if Game.notice:
		toast(Game.notice)
		Game.notice = ""

func _wood(piece: String, x: float, y: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = load("res://assets/ui/minimap/%s_rondins.png" % piece)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(rect)
	Ink.place(rect, x, y, rect.texture.get_width() * 2.0, rect.texture.get_height() * 2.0)
	return rect

## Une fiche au-dessus de l'arme : la pioche ouvre la Cœlacave.
func _carry_pickaxe() -> void:
	var seen := get_viewport().get_visible_rect().size
	pickaxe = Ink.scrap(self, seen.x - 286, seen.y - 206, 262, 60)
	pickaxe.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_KEEP_SIZE)
	pickaxe.offset_left = -286
	pickaxe.offset_right = -24
	pickaxe.offset_top = -206
	pickaxe.offset_bottom = -146
	var icon := Ink.model_view(func(root: Node3D): root.add_child(Beetle.pickaxe(false)), Vector2i(84, 84), Vector3(0.35, 0.1, 1.0))
	pickaxe.add_child(icon)
	icon.position = Vector2(4, -16)
	Ink.label(pickaxe, "Pioche volcanique", 16, Ink.RUST).position = Vector2(86, 19)

func refresh() -> void:
	pickaxe.visible = _overlay and Game.has_pickaxe()
	map_key.text = Ink.key("map", "Carte")
	wallet.text = str(Game.scales)
	var found := Game.unlocked.count(true)
	var can_claim: bool = Game.claimed < Game.GOALS.size() and found >= Game.GOALS[Game.claimed]
	mission.text = Ink.key("fishodex", "Fishodex  %d/%d%s" % [found, FishDB.count(), "  •  Prime !" if can_claim else ""])
	mission.add_theme_color_override("font_color", Ink.BLUE if can_claim else Ink.INK)
	_track_quests()

func _track_quests() -> void:
	var going := Quests.active()
	var look := str(going.map(func(q): return [q.title, q.goals, q.hint])) + Game.key_name("quests")
	if look == _quests_shown:
		return
	_quests_shown = look
	for old in _quests.get_children():
		old.queue_free()
	for q in going:
		var card := QuestCard.make(_quests, q, 392.0, "quests")
		if Game.quests_folded:
			card.pose(1.0)
		card.resized_live.connect(_stack_quests)
		Ink.pop(card)
	_stack_quests()

## Les fiches se suivent, même pendant que l'une s'enroule.
func _stack_quests() -> void:
	var y := 0.0
	for card: QuestCard in _quests.get_children().filter(func(c): return not c.is_queued_for_deletion()):
		card.position.y = y
		y += card.size.y + 14.0

func toast(copy: String) -> void:
	_notes.add(copy)

func _input(event: InputEvent) -> void:
	# Même en pêchant, ou depuis la pause.
	if _ready_for_input and event.is_action_pressed("photo") and PhotoMode.allowed(world):
		get_viewport().set_input_as_handled()
		PhotoMode.open(world)
		return
	if not _ready_for_input or is_instance_valid(book) or Transition.busy or world.fishing or world.travelling or Dialogue.active:
		return
	if world.interior and not world.interior.idle():
		return
	# B sert de retour dans les menus, mais n'ouvre pas la pause en jeu (Start le fait).
	if event.is_action_pressed("pause") and (Pad.face_button(event) != JOY_BUTTON_B or get_tree().paused):
		# B referme la pause (comme toutes les interfaces), mais ne l'ouvre pas en jeu.
		get_viewport().set_input_as_handled()
		world._set_paused(not get_tree().paused)
	if get_tree().paused or world.interior:
		return
	for page: Array in [["fishodex", "dex"], ["map", "map"], ["curios", "finds"], ["bag", "bag"]]:
		if event.is_action_pressed(page[0]):
			get_viewport().set_input_as_handled()
			open_book(page[1])
			return
	if event.is_action_pressed("bait"):
		get_viewport().set_input_as_handled()
		BaitMenu.open(self)
	elif event.is_action_pressed("quests"):
		if _quests.get_child_count():
			Game.quests_folded = not Game.quests_folded
			Game.save_soon()
			Music.cue(300 if Game.quests_folded else 380)
			for card: QuestCard in _quests.get_children():
				card.fold(Game.quests_folded)
	elif event.is_action_pressed("hold_next"):
		Game.hold(Game.held + 1)
		Music.cue(430)
	elif event is InputEventKey and event.pressed and not event.echo:
		var slot: int = event.physical_keycode - KEY_1
		if slot in range(Game.bag.size()):
			get_viewport().set_input_as_handled()
			Game.hold(slot)
			Music.cue(430)

func talk() -> void:
	if is_instance_valid(book) or Transition.busy:
		return
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	$Prompt.hide()
	set_overlay_visible(false)
	book = preload("res://scripts/shopkeeper.gd").new()
	add_child(book)
	book.closed.connect(func(trade: bool):
		book = null
		set_overlay_visible(true)
		world._set_paused(false)
		if trade:
			open_book("shop"))
	book.open(world)


func open_book(which: String) -> void:
	if is_instance_valid(book) or Transition.busy:
		return
	var paused := get_tree().paused
	get_tree().paused = true
	set_overlay_visible(false)
	world.village_pause.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	book = preload("res://scripts/logbook.gd").new()
	add_child(book)
	book.explorer = world.player
	if world.interior:
		book.outside = world._outside
	book.marker = pin
	book.waypoint.connect(route)
	book.closed.connect(func():
		world._set_paused(paused))
	book.open(which)


func present_catch() -> void:
	set_overlay_visible(false)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	book = preload("res://scripts/landing.gd").new()
	add_child(book)
	book.closed.connect(func():
		set_overlay_visible(true)
		world._set_paused(false)
		if Game.dex_complete() and not Game.office_open:
			toast("Fishodex complet ! Va montrer ça à Lionel, au casino.")
		else:
			toast("Dans le sac ! %d / %d" % [Game.bag.size(), Game.bag_slots] if not Game.bag_full() else "Dans le sac, et il est plein : passe voir le marchand."))
	book.open()


## Un lac vient d'être révélé et la grande carte ne l'a pas encore montré.
func fresh_lake() -> int:
	return -1 if Game.discovered.find_key(false) == null else Game.discovered.find_key(false)


## L'étiquette « [M] Carte » pulse et brille jusqu'à l'ouverture de la carte.
func _beckon(delta: float) -> void:
	var on := fresh_lake() >= 0
	_shine.visible = on
	var legend: Control = map_key.get_parent()
	if not on:
		legend.self_modulate = Color.WHITE
		map_key.modulate = Color.WHITE
		return
	_glow += delta
	var beat := 0.5 + 0.5 * sin(_glow * 5.0)
	legend.self_modulate = Color.WHITE.lerp(Color(1.45, 1.3, 1.0), beat)
	map_key.modulate = Color(1.0, lerpf(0.95, 0.8, beat), lerpf(0.8, 0.35, beat))
	_shine.position.x = -40 + fmod(_glow, 1.5) * 193.0


func set_overlay_visible(on: bool) -> void:
	board.visible = on
	badge.visible = on
	guide.visible = on
	bag_bar.visible = on
	gear.visible = on
	_overlay = on
	pickaxe.visible = on and Game.has_pickaxe()
	_notes.visible = on
	_quests.visible = on
	if not on:
		$Prompt.hide()

func route(lake: int) -> void:
	pin = null
	guide.text = ""
	if lake <= -5 and Quests.log_book()[-5 - lake].node == "FishoBus":
		lake = -4
	if lake == -2:
		return
	if lake == -3:
		pin = world.casino
		_pin_name = "Casino"
	elif lake == -4:
		for stop in world.bus_stops:
			if not pin or world.player.global_position.distance_to(stop.global_position) < world.player.global_position.distance_to(pin.global_position):
				pin = stop
		_pin_name = "FishoBus"
	elif lake <= -5:
		# Celui qui donne une quête, choisi sur la carte.
		var q := Quests.log_book()[-5 - lake]
		pin = world.get_node(q.node)
		_pin_name = q.who
	elif lake == -1:
		pin = world.get_node("ShopkeeperTalk")
		_pin_name = "Boutique"
	else:
		_pin_name = Game.lake_name(lake)
		for bank in world.banks:
			if bank.lake != lake:
				continue
			if not pin or world.player.global_position.distance_squared_to(bank.global_position) < world.player.global_position.distance_squared_to(pin.global_position):
				pin = bank

func _process(delta: float) -> void:
	if not _ready_for_input or not visible or get_tree().paused:
		return
	_beckon(delta)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.055
	chart.follow(world.player, pin)
	if pin:
		var d: Vector3 = pin.global_position - world.player.global_position
		var forward: Vector3 = -world.player.pivot.global_basis.z
		var angle := Vector2(forward.x, forward.z).angle_to(Vector2(d.x, d.z))
		var turn := ">" if angle > 0.24 else "<" if angle < -0.24 else "•"
		guide.text = "%s  %s   %d m" % [turn, _pin_name, roundi(d.length())]
