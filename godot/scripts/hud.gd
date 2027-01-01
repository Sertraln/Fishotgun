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
## Le vrai livre, en 3D : il pivote doucement.
var _tome: Node3D
var sky: SkyBadge
var compass: Compass
## Où en est le guidage : le premier pas en cours, ou ce que montre la quête du village.
var _step := ""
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
var _glow_clock := 0.0
var _ready_for_input := false
var _overlay := true

func setup() -> void:
	world = get_parent()
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Cadre et étiquette en pixel art (101 et 87 texels de large), la carte dans le trou du cadre.
	var made := make_board(self, true)
	board = made[0]
	chart = made[1]
	board.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	board.position = Vector2(get_viewport().get_visible_rect().size.x - 214, 9)
	var legend: Control = board.get_node("Legende")
	map_key = Ink.label(legend, "", 14, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	Ink.stroke(map_key, 5)
	Ink.place(map_key, 0, 16, 174, 20)
	legend.clip_contents = true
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
	_quests.position = Vector2(22, 134)
	add_child(_quests)
	_notes = Notes.new()
	_notes.spot = func(seat: int) -> Rect2:
		return world.split.frame_of(world.players[seat]) if world.split.parted() and seat in range(world.players.size()) else Rect2()
	add_child(_notes)
	Game.changed.connect(refresh)
	Net.called.connect(_join_in)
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
	Ink.place(dex, 168, 0, 84, 96)
	dex.pivot_offset = Vector2(42, 90)
	var cover := Ink.model_view(func(root: Node3D):
		_tome = FISHODEX.instantiate()
		root.add_child(_tome)
		Toon.apply(_tome)
		Toon.outline(_tome, 7.0), Vector2i(116, 116), Vector3(0, 0.10, -1))
	dex.add_child(cover)
	cover.position = Vector2(-16, -14)
	# La touche, comme un capuchon de clavier posé sur le coin du livre.
	var cap := Ink.panel(dex, 56, 62, 34, 34, Ink.PAPER)
	dex_key = Ink.label(cap, "", 19, Ink.DARK, HORIZONTAL_ALIGNMENT_CENTER)
	dex.add_child(DexNews.new())

## La minimap dans son cadre de rondins : [le cadre, la carte].
func make_board(parent: Node, legend := false) -> Array:
	var frame := Control.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(frame)
	var land: Control = preload("res://scripts/lake_map.gd").tiny(frame, 26, 26, 150)
	if legend:
		_wood(frame, "etiquette", 14, 194).name = "Legende"
	_wood(frame, "cadre", 0, 0)
	return [frame, land]

func _wood(frame: Control, piece: String, x: float, y: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = load("res://assets/ui/minimap/%s_rondins.png" % piece)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(rect)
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
	pickaxe.visible = _overlay and Game.has_pickaxe() and not Party.several()
	map_key.text = Ink.key("map", "Carte")
	wallet.text = Ink.short(Game.scales)
	# La fiche suit le nombre d'écailles.
	(wallet.get_parent() as Control).size.x = maxf(112.0, 78.0 + wallet.get_theme_font("font").get_string_size(wallet.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x)
	dex.position.x = (wallet.get_parent() as Control).size.x + 18.0
	dex_key.text = Game.key_name("fishodex")
	var cap := dex_key.get_parent() as Control
	cap.size.x = maxf(34.0, 16.0 + dex_key.get_theme_font("font").get_string_size(dex_key.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x)
	Ink.place(dex_key, 0, 4, cap.size.x, 26)
	_track_quests()
	_lead()

## Le début mène le guidage, flèche-carotte comprise : les premiers pas, puis le village jusqu'à la porte du volcan.
func _lead() -> void:
	var step := Quests.first_steps()
	var entry := Quests.saga_entry() if step < 0 and Quests.papa_step() else -1
	var goal: Dictionary = Quests.log_book()[entry] if entry >= 0 else {}
	var now := str(step) if goal.is_empty() else "%s %s" % [goal.node, goal.get("lake", "")]
	if now == _step:
		return
	_step = now
	compass.lead = step >= 0 or entry >= 0
	_notes.top = 206.0 if compass.lead else 122.0
	if entry >= 0:
		route(-5 - entry)
		return
	match step:
		Quests.Step.GIFT, Quests.Step.BACK: route(-1)
		Quests.Step.STOP: _aim(world.bus_stops.filter(func(s): return s.id == "boutique")[0], "Arrêt Boutique")
		Quests.Step.FISH:
			route(Quests.POND)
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

## Un message, pour celui qui agit sauf avis contraire.
func toast(copy: String, seat: int = world.player.seat if world.player else -1) -> void:
	_notes.add(copy, seat)

func _input(event: InputEvent) -> void:
	# Même en pêchant, ou depuis la pause.
	if _ready_for_input and event.is_action_pressed("photo") and PhotoMode.allowed(world):
		get_viewport().set_input_as_handled()
		PhotoMode.open(world)
		return
	if not _ready_for_input or is_instance_valid(book) or Transition.busy or world.fishing or world.travelling or Dialogue.active:
		return
	# Celui qui pêche garde ses touches pour sa pêche.
	var presser: CharacterBody3D = world.players[mini(Party.seat_of(event), world.players.size() - 1)]
	if not get_tree().paused and (presser.fishing or presser.riding and not event.is_action_pressed("pause")):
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
	# Le carnet, l'appât ou le poisson de celui qui appuie.
	world.player = world.players[mini(Party.seat_of(event), world.players.size() - 1)]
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
	elif range(Party.size()).any(func(i): return event.is_action_pressed(Party.act(i, "hold_next"))):
		Game.hold(Game.held + 1)
		Music.cue(430)
	elif range(Party.size()).any(func(i): return event.is_action_pressed(Party.act(i, "hold_prev"))):
		Game.hold((Game.held if Game.held >= 0 else Game.bag.size()) - 1)
		Music.cue(430)
	elif event is InputEventKey and event.pressed and not event.echo:
		var slot: int = event.physical_keycode - KEY_1
		if slot in range(Game.bag.size()):
			get_viewport().set_input_as_handled()
			Game.hold(slot)
			Music.cue(430)

const KEEPER := "Le marchand"
var _chatting := false

## Le marchand se parle comme les autres : gros plan, bulles, réponses (dialogue.gd). La boutique vient après.
func talk() -> void:
	if _chatting or is_instance_valid(book) or Transition.busy or Dialogue.active or world.travelling:
		return
	_chatting = true
	_step_in()
	var trade := false
	# Une grande scène ferait perdre son poisson à qui pêche : elle sera pour la prochaine visite.
	var what := _story() if not world.busy_mate(world.player) else ""
	if what:
		Net.invite(what)
		await _tell(what)
		if what == "disquette":
			trade = await _barter(Textes.one("marchand.affaires"))
	else:
		var news := Soir.word("marchand")
		if news:
			await _hear(news)
		trade = await _barter(_patter())
	_step_back()
	_chatting = false
	if trade or what == "prise":
		open_book("shop")
	if what == "prise" and is_instance_valid(book):
		# Sa première visite de la boutique finie, on repart… et il se rappelle quelque chose.
		await book.tree_exited
		await get_tree().process_frame
		talk()


## Ce que le marchand a à raconter une seule fois, dans l'ordre : la lance de Papa, la première prise, la moule de Papy,
## ce qu'il sait de Papa, la disquette, et la porte qu'ouvre la clé. Vide s'il n'a que sa boutique.
func _story() -> String:
	if Game.arms.is_empty():
		return "lance"
	if not Game.shop_gift:
		return "prise" if Game.catches > 0 else ""
	match Village.now():
		Village.ATTENDS: return "attends"
		Village.MARCHAND: return "enquete"
		Village.DISCRETS when Village.quiet_ones() == Village.CATCH: return "disquette"
	return "cle" if Quests.papa_step() == 4 else ""


func _tell(what: String) -> void:
	match what:
		"lance": await _first_meeting()
		"prise": await _golden_gift()
		"attends":
			await _hear(Textes.lines("marchand.attends"))
			_reach(Village.MOULE)
		"enquete":
			await _hear(Textes.lines("marchand.enquete"), "sad")
			await _hear(Textes.lines("marchand.discrets"))
			_reach(Village.DISCRETS)
		"disquette": await _floppy_gift()
		"cle": await _show_gate()
	Net.part()


func _reach(step: int) -> void:
	Game.story["village"] = step
	Game.changed.emit()
	Game.save()


## En ligne, un ami vient d'aller voir le marchand : on vit la scène avec lui, si on ne l'a pas vue et qu'on est libre.
func _join_in(called: String) -> void:
	if called.get_slice(":", 0) != _story() or _chatting or is_instance_valid(book) or Transition.busy or Dialogue.active or get_tree().paused:
		return
	if world.preview or world.travelling or world.fishing or world.interior or not world.players.all(func(one): return one.controls_enabled):
		return
	_chatting = true
	Net.enter(called)
	_step_in()
	await _tell(_story())
	_step_back()
	_chatting = false


func _step_in() -> void:
	world.player.set_controls_enabled(false)
	world.player.stop_momentum()
	set_overlay_visible(false)
	world.get_node("Shopkeeper/Attention").converse()


func _step_back() -> void:
	world.get_node("Shopkeeper/Attention").release()
	set_overlay_visible(true)
	world.player.set_controls_enabled(true)


## « mood » : « sad » quand l'histoire lui serre le cœur.
func _hear(lines: PackedStringArray, mood := "") -> void:
	world.get_node("Shopkeeper/Attention").mood = mood
	await Dialogue.say(KEEPER, lines)


## Vrai si l'on passe au comptoir.
func _barter(copy: String) -> bool:
	world.get_node("Shopkeeper/Attention").mood = ""
	return await Dialogue.ask(KEEPER, copy, Textes.answers("marchand.comptoir")) == 0


## Sa phrase du moment, avant d'ouvrir la boutique.
func _patter() -> String:
	if Quests.first_steps() == Quests.Step.STOP:
		return Textes.one("marchand.rappel_arret")
	if Quests.first_steps() == Quests.Step.FISH:
		return Textes.one("marchand.rappel_peche")
	if Game.total_value() > 0:
		return Textes.one("marchand.sac_plein", {"prix": Ink.short(Game.total_value())})
	if Weapons.LIST.keys().any(func(id): return Weapons.cost(id) in range(1, Game.scales + 1) and not Weapons.waits_for(id)):
		return Textes.one("marchand.de_quoi_acheter")
	return Textes.any("marchand.bavardage")


## La première personne à qui l'on parle : l'ami de Papa, qui était là cette nuit-là. Quand il apprend que le lapin
## part les chercher, il lui donne la lance de son père.
func _first_meeting() -> void:
	await _hear([Textes.one("marchand.bonjour", {}, 1 if Party.hero(world.player.seat) == 0 else 0), Textes.one("marchand.ami")])
	world.get_node("Shopkeeper/Attention").mood = "sad"
	Music.play_cutscene(Music.FATHER)
	if await Dialogue.ask(KEEPER, Textes.question("marchand.dix_huit_ans"), Textes.answers("marchand.dix_huit_ans")) == 1:
		await _hear(Textes.lines("marchand.ils_etaient"))
	await _hear(Textes.lines("marchand.cette_nuit"), "sad")
	await Dialogue.ask(KEEPER, Textes.question("marchand.grand_mere"), Textes.answers("marchand.grand_mere"))
	await _hear(Textes.lines("marchand.la_lance"))
	await _make_room()
	await Obtained.show_off(world, "objet.lance", func(root: Node3D):
		var gun := MeshInstance3D.new()
		root.add_child(gun)
		Weapons.dress(gun, "lance")
		gun.rotation = Vector3(0, 0, 0.7))
	Game.give_lance()
	Music.resume_game()
	_step_in()
	await _hear([Textes.one("marchand.lance_donnee"), Textes.one("marchand.va_a_l_arret" if not Game.stops.has("boutique") else "marchand.va_pecher")])


## On revient avec sa première prise : sa tête dépend de ce qu'on a pêché. Puis il explique son cadeau, et sa boutique.
func _golden_gift() -> void:
	var best := 0
	for kit in Game.kits.slice(0, Party.size()):
		for fish in kit.bag:
			best = maxi(best, FishDB.get_fish(FishDB.index_of(fish.id)).rarity)
	await _hear(Textes.lines("marchand.prise_%d" % best))
	await _hear(Textes.lines("marchand.premiere_prise"))
	await _make_room()
	Game.shop_gift = true
	for kit in Game.kits.slice(0, Party.size()):
		kit.baits[GIFT] = int(kit.baits.get(GIFT, 0)) + 1
	Game.changed.emit()
	Game.save()
	await Obtained.show_off(world, "objet.carotte", _bait_gift)
	_step_in()
	await _hear(Textes.lines("marchand.carotte", {"touche": Game.key_name("bait")}))
	await _hear(Textes.lines("marchand.visite"))
	await FishLesson.open(self, FishLesson.SHOP, "À la boutique !").tree_exited


## On lui montre la clé des scarabées : il la reconnaît, et montre du doigt la porte qu'elle ouvre.
func _show_gate() -> void:
	await _hear(Textes.lines("marchand.cle"))
	var gate: Node3D = world.get_node("Portes/Porte0")
	var keeper: Attention = world.get_node("Shopkeeper/Attention")
	var cam := Camera3D.new()
	world.travelling = true
	await Transition.play(func():
		keeper.release()
		world.player.hide()
		world.add_child(cam)
		cam.fov = 50.0
		cam.look_at_from_position(gate.to_global(Vector3(3.6, 3.4, -13.0)), gate.to_global(Vector3(0, 3.0, 0)))
		cam.make_current())
	cam.create_tween().tween_property(cam, "position", gate.to_global(Vector3(1.6, 2.6, -9.5)), 7.0).set_trans(Tween.TRANS_SINE)
	await Dialogue.say(KEEPER, Textes.lines("marchand.porte"))
	await Transition.play(func():
		world.player.camera.make_current()
		world.player.show()
		cam.queue_free())
	world.travelling = false
	_step_in()
	await _hear(Textes.lines("marchand.cle_fin"))
	Game.story["village.cle"] = 1
	Game.changed.emit()
	Game.save()


## Trois poissons discrets plus tard, il tient sa promesse : ce que Papa lui avait laissé.
func _floppy_gift() -> void:
	Music.play_cutscene(Music.FATHER)
	await _hear(Textes.lines("marchand.disquette"), "sad")
	await _make_room()
	Game.gain("disquette_1")
	await Obtained.show_off(world, "objet.disquette_1", Tresors.build("disquette_1"))
	Music.resume_game()
	_step_in()
	await _hear(Textes.lines("marchand.disquette_donnee"))


## Trop près du comptoir, l'objet et sa lumière passeraient dans le toit : le lapin recule de quelques pas.
func _make_room() -> void:
	_step_back()
	var player: CharacterBody3D = world.player
	player.set_controls_enabled(false)
	world.travelling = true
	var keeper: Vector3 = world.SHOPKEEPER_POS
	var clock := 0.0
	while clock < 1.6 and player.global_position.z < keeper.z + AWAY:
		player.led = Vector3(0, 0, 1)
		await get_tree().physics_frame
		clock += get_physics_process_delta_time()
	player.led = Vector3.ZERO
	player.stop_momentum()
	# Bloqué par le comptoir ou un copain : on le pose là où il allait.
	if player.global_position.z < keeper.z + AWAY - 2.0:
		player.arrive(Vector3(keeper.x, world.ground_height(keeper.x, keeper.z + AWAY) + 0.1, keeper.z + AWAY), keeper)
	world.travelling = false


const AWAY := 7.0
const GIFT := "carotte"

## Le dessin de l'appât, des deux côtés d'une même carte.
func _bait_gift(root: Node3D) -> void:
	var card := MeshInstance3D.new()
	card.mesh = QuadMesh.new()
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_texture = load(Baits.icon(GIFT))
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	card.material_override = paint
	root.add_child(card)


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
	var fish := Game.pending
	book = CatchCard.show_off(self, fish, fish.cm / float(FishDB.get_fish(Game.pending_index()).cm))
	book.closed.connect(func():
		Game.collect()
		set_overlay_visible(true)
		world._set_paused(false)
		if Game.dex_complete():
			toast("Fishodex complet ! Mamie va être fière.")
		else:
			toast("Dans le sac ! %d / %d" % [Game.bag.size(), Game.bag_slots] if not Game.bag_full() else "Dans le sac, et il est plein : passe voir le marchand."))


func set_overlay_visible(on: bool) -> void:
	_overlay = on
	# À plusieurs, chacun a sa fiche (coop_pane.gd) : le reste laisse la place à l'image.
	var alone := on and not Party.several()
	for one: Control in [badge, sky, bag_bar, gear]:
		one.visible = alone
	pickaxe.visible = alone and Game.has_pickaxe()
	_notes.visible = on
	for one: Control in [board, compass, _quests]:
		one.visible = on and one.modulate.a > 0.0
	if not on:
		$Prompt.hide()

## L'écran se partage, ou redevient celui d'un seul.
func share_screen() -> void:
	if not compass:
		return
	compass.who = world.players[0]
	_quests.position.y = 24.0 if Party.several() else 134.0
	part_ways(0.0)

## La boussole, la grande carte et les quêtes sont pour l'image commune : elles s'effacent quand on se sépare (split.gd).
func part_ways(k: float) -> void:
	for one: Control in [board, compass, _quests]:
		one.modulate.a = 1.0 - smoothstep(0.0, 0.3, k)
	set_overlay_visible(_overlay)

func route(lake: int) -> void:
	_aim(null, "")
	if lake <= -5:
		var q := Quests.log_book()[-5 - lake]
		lake = -4 if q.node == "FishoBus" else q.get("lake", lake)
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

## Combien de fautes des fichiers de textes ont déjà été dites.
var _blamed := 0

func _process(delta: float) -> void:
	if not _ready_for_input or not visible or get_tree().paused:
		return
	_blamed = mini(_blamed, Textes.faults.size())
	if OS.has_feature("editor") and _blamed < Textes.faults.size():
		toast(Textes.faults[_blamed])
		_blamed += 1
	_glow_clock += delta
	if Game.motion:
		_tome.rotation.y = 0.12 + 0.34 * sin(_glow_clock * 0.9)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.055
	chart.follow(world.players[0], pin)
