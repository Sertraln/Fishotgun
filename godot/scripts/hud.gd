extends CanvasLayer

## Habillage de la minimap.
const FRAME := "planches"

var world: Node3D
var chart: Control
var board: Control
var wallet: Label
var mission: Label
var guide: Label
var pin: Node3D
var book: Control
var _tick := 0.0
var _pin_name := ""
var _toast: Tween
var map_key: Label
var bag_bar: BagBar
var ammo_panel: AmmoPanel
var _shine: ColorRect
var _glow := 0.0
var _ready_for_input := false

func setup() -> void:
	world = get_parent()
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Cadre et étiquette en pixel art (101 et 87 texels de large), la carte dans le trou du cadre.
	board = Control.new()
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(board)
	board.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	board.position = Vector2(get_viewport().get_visible_rect().size.x - 315, 9)
	chart = preload("res://scripts/lake_map.gd").tiny(board, 39, 39, 75)
	var legend := _wood("etiquette", 21, 285)
	_wood("cadre", 0, 0)
	map_key = Ink.label(legend, "", 17, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.stroke(map_key)
	Ink.place(map_key, 0, 28, 261, 24)
	legend.clip_contents = true
	# Reflet qui balaie l'étiquette tant qu'un lac découvert attend sur la carte.
	_shine = ColorRect.new()
	_shine.color = Color(1, 1, 1, 0.55)
	_shine.rotation = 0.35
	_shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend.add_child(_shine)
	Ink.place(_shine, -60, -12, 26, 70)
	bag_bar = BagBar.new()
	add_child(bag_bar)
	ammo_panel = AmmoPanel.new()
	add_child(ammo_panel)
	var badge := Ink.panel(self, 24, 24, 356, 84)
	Ink.sticker(badge, "res://assets/textures/fish_scale.png", 13, 9, 32)
	wallet = Ink.label(badge, "", 24, Ink.GOLD)
	wallet.position = Vector2(53, 7)
	mission = Ink.label(badge, "", 17, Ink.PAPER)
	mission.position = Vector2(17, 49)
	guide = Ink.label(self, "", 19, Ink.PAPER)
	guide.position = Vector2(27, 119)
	Ink.stroke(guide)
	Ink.stroke($Prompt, 8)
	$Prompt.add_theme_color_override("font_color", Ink.GOLD)
	# Au-dessus du sac.
	$Prompt.offset_top = -178.0
	$Prompt.offset_bottom = -138.0
	# Bandeau des messages : étroit, pour ne passer ni sous la minicarte ni sous
	# les compteurs, avec un fond pour rester lisible.
	$Message.add_theme_font_size_override("font_size", 18)
	$Message.add_theme_color_override("font_outline_color", Ink.DARK)
	$Message.add_theme_constant_override("outline_size", 0)
	var plate := Ink.box(Color(0.14, 0.2, 0.22, 0.86), Ink.DARK, 2, 2)
	plate.set_content_margin_all(8)
	plate.content_margin_left = 16
	plate.content_margin_right = 16
	$Message.add_theme_stylebox_override("normal", plate)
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
	rect.texture = load("res://assets/ui/minimap/%s_%s.png" % [piece, FRAME])
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(rect)
	Ink.place(rect, x, y, rect.texture.get_width() * 3.0, rect.texture.get_height() * 3.0)
	return rect

func refresh() -> void:
	map_key.text = Ink.key("map", "Carte")
	wallet.text = str(Game.scales)
	var found := Game.unlocked.count(true)
	var can_claim: bool = Game.claimed < Game.GOALS.size() and found >= Game.GOALS[Game.claimed]
	mission.text = Ink.key("fishodex", "Fishodex  %d/%d%s" % [found, FishDB.count(), "  •  Prime !" if can_claim else ""])
	mission.add_theme_color_override("font_color", Ink.MINT if can_claim else Ink.PAPER)

func toast(copy: String) -> void:
	if _toast:
		_toast.kill()
	$Message.text = copy
	var width := 480.0
	$Message.set_anchors_preset(Control.PRESET_TOP_LEFT)
	$Message.size = Vector2(width, 0)
	$Message.position = Vector2((get_viewport().get_visible_rect().size.x - width) / 2.0, 24)
	$Message.modulate.a = 1.0
	$Message.show()
	_toast = create_tween()
	_toast.tween_interval(2.6)
	_toast.tween_property($Message, "modulate:a", 0.0, 0.35)

func _input(event: InputEvent) -> void:
	if not _ready_for_input or is_instance_valid(book) or Transition.busy or world.fishing or world.travelling or world.interior or Dialogue.active:
		return
	# B sert de retour dans les menus, mais n'ouvre pas la pause en jeu (Start le fait).
	if event.is_action_pressed("pause") and (Pad.face_button(event) != JOY_BUTTON_B or get_tree().paused):
		# B referme la pause (comme toutes les interfaces), mais ne l'ouvre pas en jeu.
		get_viewport().set_input_as_handled()
		world._set_paused(not get_tree().paused)
	if get_tree().paused:
		return
	for page: Array in [["fishodex", "dex"], ["map", "map"], ["curios", "finds"], ["bag", "bag"]]:
		if event.is_action_pressed(page[0]):
			get_viewport().set_input_as_handled()
			open_book(page[1])
			return
	if event.is_action_pressed("weapon"):
		Game.equip_next()
		Music.cue(300, 1.6)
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
	book.marker = pin
	book.waypoint.connect(route)
	book.closed.connect(func():
		world._set_paused(paused))
	book.open(which)


func present_catch() -> void:
	$Message.hide()
	$Prompt.hide()
	set_overlay_visible(false)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	book = preload("res://scripts/landing.gd").new()
	add_child(book)
	book.closed.connect(func():
		set_overlay_visible(true)
		world._set_paused(false)
		if Game.dex_complete() and not Game.ending_seen:
			world.play_ending()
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
	_shine.position.x = -60 + fmod(_glow, 1.5) * 290.0


func set_overlay_visible(on: bool) -> void:
	board.visible = on
	wallet.get_parent().visible = on
	guide.visible = on
	bag_bar.visible = on
	ammo_panel.visible = on
	$Clock.visible = on
	if not on:
		$Prompt.hide()
		$Message.hide()

func route(lake: int) -> void:
	pin = null
	guide.text = ""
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
