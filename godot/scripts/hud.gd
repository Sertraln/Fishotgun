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
	Ink.place(Ink.label(legend, "[M]   Carte et bus", 17, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER), 0, 5, 232, 22)
	var badge := Ink.panel(self, 24, 24, 339, 84)
	Ink.sticker(badge, "res://assets/textures/fish_scale.png", 13, 9, 32)
	wallet = Ink.label(badge, "", 18, Ink.GOLD)
	wallet.position = Vector2(53, 12)
	mission = Ink.label(badge, "", 17, Ink.PAPER)
	mission.position = Vector2(17, 49)
	guide = Ink.label(self, "", 19, Ink.PAPER)
	guide.position = Vector2(27, 119)
	Ink.stroke(guide)
	Ink.stroke($Prompt, 8)
	$Prompt.add_theme_color_override("font_color", Ink.GOLD)
	$Message.position.y = 31
	$Message.add_theme_font_size_override("font_size", 20)
	Ink.stroke($Message)
	$Pause.move_to_front()
	var buttons := $Pause/Box
	for b in [buttons.get_node("Resume"), buttons.get_node("Menu"), buttons.get_node("Quit")]:
		Ink.style(b, Ink.GOLD if b.name == "Resume" else Ink.PAPER)
		b.custom_minimum_size.y = 50
	var settings := Ink.button(buttons, "Réglages", open_book.bind("settings"))
	buttons.move_child(settings, 2)
	Game.changed.connect(refresh)
	Game.save_failed.connect(func(): toast("Sauvegarde impossible !"))
	refresh()
	_ready_for_input = true
	if Game.catches == 0 and Game.pending_index() < 0:
		route(0, false)

func refresh() -> void:
	wallet.text = "%d  /  Niv.%d  /  R x%d" % [Game.scales, Game.gun_level, Game.shells]
	var found := Game.unlocked.count(true)
	var can_claim: bool = Game.claimed < Game.GOALS.size() and found >= Game.GOALS[Game.claimed]
	mission.text = "[F]  Fishodex   %d/24%s" % [found, "  Prime !" if can_claim else ""]
	mission.add_theme_color_override("font_color", Ink.MINT if can_claim else Ink.PAPER)

func toast(copy: String) -> void:
	if _toast:
		_toast.kill()
	$Message.text = copy
	$Message.modulate.a = 1.0
	$Message.show()
	_toast = create_tween()
	_toast.tween_interval(2.6)
	_toast.tween_property($Message, "modulate:a", 0.0, 0.35)

func _input(event: InputEvent) -> void:
	if not _ready_for_input or is_instance_valid(book) or Transition.busy or world.fishing:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		world._set_paused(not get_tree().paused)
		if get_tree().paused:
			$Pause/Box/Resume.grab_focus()
	elif not get_tree().paused and (event.is_action_pressed("fishodex") or event.is_action_pressed("map")):
		get_viewport().set_input_as_handled()
		open_book("dex" if event.is_action_pressed("fishodex") else "map")

func talk() -> void:
	if is_instance_valid(book) or Transition.busy:
		return
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	$Prompt.hide()
	_set_hud_visible(false)
	book = preload("res://scripts/shopkeeper.gd").new()
	add_child(book)
	book.closed.connect(func(trade: bool):
		book = null
		_set_hud_visible(true)
		world._set_paused(false)
		if trade:
			open_book("shop"))
	book.open(world)


func open_book(which: String) -> void:
	if is_instance_valid(book) or Transition.busy:
		return
	var paused := get_tree().paused
	get_tree().paused = true
	$Pause.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	book = preload("res://scripts/logbook.gd").new()
	add_child(book)
	book.map_points = world.spots
	book.explorer = world.player
	book.marker = pin
	book.waypoint.connect(route)
	book.closed.connect(func():
		world._set_paused(paused)
		if paused:
			$Pause/Box/Resume.grab_focus())
	book.open(which)


func present_catch() -> void:
	$Message.hide()
	$Prompt.hide()
	_set_hud_visible(false)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	book = preload("res://scripts/landing.gd").new()
	add_child(book)
	book.closed.connect(func():
		_set_hud_visible(true)
		world._set_paused(false)
		toast("Prise ajoutée au panier !"))
	book.open()


func _set_hud_visible(on: bool) -> void:
	chart.get_parent().visible = on
	wallet.get_parent().visible = on
	guide.visible = on

func route(lake: int, travel: bool) -> void:
	pin = null
	guide.text = ""
	if lake == -2:
		return
	var bank: Vector3 = world.player.spawn_point
	if lake == -1:
		pin = world.get_node("ShopkeeperTalk")
		_pin_name = "Comptoir"
	else:
		_pin_name = FishDB.LAKES[lake][0]
		for spot in world.spots:
			if spot.lake != lake:
				continue
			if not pin or world.player.global_position.distance_squared_to(spot.global_position) < world.player.global_position.distance_squared_to(pin.global_position):
				pin = spot
				bank = spot.bank
	if travel and pin and (lake == -1 or Game.lake_count(lake) > 0):
		world.travel.call_deferred(bank, pin.global_position, _pin_name)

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
