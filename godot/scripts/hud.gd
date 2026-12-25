extends CanvasLayer

const FISHODEX := preload("res://assets/models/fishodex.glb")

var world: Node3D
var chart: Control
var board: Control
## En haut à gauche : les écailles, et le Fishodex avec sa touche.
var badge: Control
var wallet: Label
var dex: Control
var dex_key: Label
## Une prime attend dans le Fishodex : il sautille.
var _prize: Control
var sky: SkyBadge
var compass: Compass
## Où en sont les premiers pas (Quests.first_steps).
var _step := -1
var pin: Node3D
var book: Control
var _tick := 0.0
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
var _glow_clock := 0.0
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
	_build_badge()
	sky = SkyBadge.new()
	sky.world = world
	add_child(sky)
	compass = Compass.new()
	compass.world = world
	add_child(compass)
	Ink.tag($Prompt)
	# Au-dessus du sac.
	$Prompt.offset_top = -224.0
	$Prompt.offset_bottom = -184.0
	_quests = Control.new()
	_quests.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quests.position = Vector2(22, 128)
	add_child(_quests)
	_notes = Notes.new()
	add_child(_notes)
	Game.changed.connect(refresh)
	Game.save_failed.connect(func(): toast("Sauvegarde impossible !"))
	refresh()
	_ready_for_input = true
	if Game.notice:
		toast(Game.notice)
		Game.notice = ""

func _build_badge() -> void:
	badge = Control.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(badge)
	badge.position = Vector2(22, 20)
	var purse := Ink.scrap(badge, 0, 8, 148, 56)
	Ink.sticker(purse, "res://assets/textures/fish_scale.png", 15, 12, 32)
	wallet = Ink.label(purse, "", 24, Ink.RUST)
	wallet.position = Vector2(56, 11)
	dex = Control.new()
	dex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(dex)
	Ink.place(dex, 168, 0, 60, 78)
	dex.pivot_offset = Vector2(30, 74)
	var view := Ink.model_view(func(root: Node3D):
		var cover := FISHODEX.instantiate()
		root.add_child(cover)
		Toon.apply(cover), Vector2i(84, 84), Vector3(0.35, 0.12, -1.0))
	view.stretch_shrink = 2
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dex.add_child(view)
	view.position = Vector2(-14, -6)
	# La touche, comme un capuchon de clavier posé sur le coin du livre.
	var cap := Ink.panel(dex, 32, 42, 34, 34, Ink.PAPER)
	dex_key = Ink.label(cap, "", 19, Ink.DARK, HORIZONTAL_ALIGNMENT_CENTER)
	_prize = Ink.panel(dex, 44, -6, 24, 24, Ink.RED)
	Ink.place(Ink.label(_prize, "!", 17, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER), 0, 0, 24, 24)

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
	# La fiche suit le nombre d'écailles.
	(wallet.get_parent() as Control).size.x = maxf(112.0, 78.0 + wallet.get_theme_font("font").get_string_size(wallet.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x)
	dex.position.x = (wallet.get_parent() as Control).size.x + 18.0
	dex_key.text = Game.key_name("fishodex")
	var cap := dex_key.get_parent() as Control
	cap.size.x = maxf(34.0, 16.0 + dex_key.get_theme_font("font").get_string_size(dex_key.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x)
	Ink.place(dex_key, 0, 4, cap.size.x, 26)
	_prize.visible = Game.claimed < Game.GOALS.size() and Game.unlocked.count(true) >= Game.GOALS[Game.claimed]
	_track_quests()
	_lead()

## Les premiers pas mènent le guidage : la boutique, son arrêt, puis la première berge.
func _lead() -> void:
	var step := Quests.first_steps()
	if step == _step:
		return
	_step = step
	compass.lead = step >= 0
	_notes.top = 178.0 if step >= 0 else 84.0
	match step:
		Quests.Step.GIFT: route(-1)
		Quests.Step.STOP: _aim(world.bus_stops.filter(func(s): return s.id == "boutique")[0], "Arrêt Boutique")
		Quests.Step.FISH:
			route(5)
			# Le bus vient de le nommer, même si la carte ne le connaît pas encore.
			compass.pin_name = FishDB.LAKES[5][0]
		_: route(-2)

func _aim(at: Node3D, copy: String) -> void:
	pin = at
	compass.pin = at
	compass.pin_name = copy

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
	if Game.arms.is_empty():
		_first_meeting()
	elif await _keeper():
		open_book("shop")


## Le marchand parle. Rend vrai si le joueur est allé au bout.
func _keeper(told: PackedStringArray = [], replies := {}, last_word := "Boutique", blue := []) -> bool:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	$Prompt.hide()
	set_overlay_visible(false)
	book = preload("res://scripts/shopkeeper.gd").new()
	book.replies = replies
	book.last_word = last_word
	book.blue = blue
	add_child(book)
	book.open(world, told)
	var trade: bool = await book.closed
	book = null
	set_overlay_visible(true)
	world._set_paused(false)
	return trade


## La première personne à qui l'on parle : l'ami de Papa. Il offre la lance, et il était là cette nuit-là.
func _first_meeting() -> void:
	await _keeper([
		"Bonjour, bonj… Oh. Ces oreilles. Ce flotteur autour du cou !",
		"Tu es de la portée du terrier d'à côté. Ton père et moi, on a usé la même berge pendant des années. Mon meilleur ami.",
		"Il m'avait laissé quelque chose à réparer. C'est réparé. C'est à toi, maintenant."], {}, "Merci !")
	await Obtained.show_off(world, Weapons.LIST.lance.name, "La vieille lance de Papa.", func(root: Node3D):
		var gun := MeshInstance3D.new()
		root.add_child(gun)
		Weapons.dress(gun, "lance")
		gun.rotation = Vector3(0, 0, 0.7))
	Game.give_lance()
	await _keeper([
		"Elle te va bien. À lui aussi, elle allait bien.",
		"Dix-huit ans que je ne l'ai pas revu. C'est long, dix-huit ans. J'espère qu'ils vont bien, tous les deux.",
		"Cette nuit-là ? Je m'en souviens comme si c'était hier. Je fermais la boutique.",
		"Une voiture noire a démarré devant votre terrier. Longue, élégante, sans un bruit. Personne n'a ce genre de voiture, par ici.",
		"Elle est passée sous mon nez, vitres fermées. Elle n'est jamais revenue. Et eux non plus.",
		"Ta grand-mère dit qu'ils voyagent. Alors ils voyagent. Allez, je t'embête avec mes vieilles histoires !",
		"File voir l'arrêt Boutique, au bord de la place. Le FishoBus connaît tout le coin, il te montrera où pêcher." if not Game.stops.has("boutique") else "Allez, file au bord de l'eau. Le premier poisson, c'est le plus beau."],
		{1: "Que s'est-il passé ?", 4: "Mamie dit qu'ils sont en voyage…"}, "J'y vais !", [1, 2, 3, 4])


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
	sky.visible = on
	compass.visible = on
	bag_bar.visible = on
	gear.visible = on
	_overlay = on
	pickaxe.visible = on and Game.has_pickaxe()
	_notes.visible = on
	_quests.visible = on
	if not on:
		$Prompt.hide()

func route(lake: int) -> void:
	_aim(null, "")
	if lake <= -5 and Quests.log_book()[-5 - lake].node == "FishoBus":
		lake = -4
	if lake == -2:
		return
	if lake == -3:
		_aim(world.casino, "Casino")
	elif lake == -4:
		for stop in world.bus_stops:
			if not pin or world.player.global_position.distance_to(stop.global_position) < world.player.global_position.distance_to(pin.global_position):
				_aim(stop, "FishoBus")
	elif lake <= -5:
		# Celui qui donne une quête, choisi sur la carte.
		var q := Quests.log_book()[-5 - lake]
		_aim(world.get_node(q.node), q.who)
	elif lake == -1:
		_aim(world.get_node("ShopkeeperTalk"), "Boutique")
	else:
		for bank in world.banks:
			if bank.lake != lake:
				continue
			if not pin or world.player.global_position.distance_squared_to(bank.global_position) < world.player.global_position.distance_squared_to(pin.global_position):
				_aim(bank, Game.lake_name(lake))

func _process(delta: float) -> void:
	if not _ready_for_input or not visible or get_tree().paused:
		return
	_beckon(delta)
	if _prize.visible and Game.motion:
		dex.rotation = 0.11 * sin(_glow_clock * 9.0) * maxf(0.0, sin(_glow_clock * 1.7))
	_glow_clock += delta
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.055
	chart.follow(world.player, pin)
