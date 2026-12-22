extends CanvasLayer

var world: Node3D
var chart: Control
var wallet: Label
var mission: Label
var guide: Label
var pin: Node3D
var book: Control
var _tick := 0.0
var _pin_name := ""
var _toast: Tween
var map_key: Label
var _ready_for_input := false

func setup() -> void:
	world = get_parent()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var frame := Ink.panel(self, 0, 0, 238, 238, Ink.NAVY, Ink.PAPER)
	frame.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	frame.position = Vector2(get_viewport().get_visible_rect().size.x - 262, 24)
	chart = preload("res://scripts/lake_map.gd").new()
	chart.mini = true
	chart.points = world.spots
	frame.add_child(chart)
	Ink.place(chart, 6, 6, 226, 226)
	var legend := Ink.panel(frame, 3, 244, 232, 34, Ink.DARK)
	map_key = Ink.label(legend,"",17,Ink.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	Ink.place(map_key,0,5,232,22)
	var badge := Ink.panel(self, 24, 24, 339, 84)
	Ink.sticker(badge, "res://assets/textures/fish_scale.png", 13, 9, 32)
	wallet = Ink.label(badge, "", 16, Ink.GOLD)
	wallet.position = Vector2(53, 12)
	mission = Ink.label(badge, "", 17, Ink.PAPER)
	mission.position = Vector2(17, 49)
	guide = Ink.label(self, "", 19, Ink.PAPER)
	guide.position = Vector2(27, 119)
	Ink.stroke(guide)
	Ink.stroke($Prompt, 8)
	$Prompt.add_theme_color_override("font_color", Ink.GOLD)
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
		route(0)

func refresh() -> void:
	map_key.text = "[%s]   Carte" % Game.key_name("map")
	wallet.text = "%d   •   Niv.%d   •   %d \ue001" % [Game.scales, Game.gun_level,Game.ammo]
	var found := Game.unlocked.count(true)
	var can_claim: bool = Game.claimed < Game.GOALS.size() and found >= Game.GOALS[Game.claimed]
	mission.text = "[%s]  Fishodex   %d/24%s" % [Game.key_name("fishodex"),found, "  Prime !" if can_claim else ""]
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
	elif not get_tree().paused and (event.is_action_pressed("fishodex") or event.is_action_pressed("map") or event.is_action_pressed("curios")):
		get_viewport().set_input_as_handled()
		open_book("dex" if event.is_action_pressed("fishodex") else "finds" if event.is_action_pressed("curios") else "map")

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
	book.map_points = world.spots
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
		toast("Prise ajoutée au panier !")
		if Game.dex_complete() and not Game.ending_seen:
			world.play_ending())
	book.open()


func set_overlay_visible(on: bool) -> void:
	chart.get_parent().visible = on
	wallet.get_parent().visible = on
	guide.visible = on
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
		_pin_name = FishDB.LAKES[lake][0]
		for spot in world.spots:
			if spot.lake != lake:
				continue
			if not pin or world.player.global_position.distance_squared_to(spot.global_position) < world.player.global_position.distance_squared_to(pin.global_position):
				pin = spot

func _process(delta: float) -> void:
	if not _ready_for_input or not visible or get_tree().paused:
		return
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
