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
	wallet.text = str(Game.scales)
	# La fiche suit le nombre d'écailles.
	(wallet.get_parent() as Control).size.x = maxf(112.0, 78.0 + wallet.get_theme_font("font").get_string_size(wallet.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x)
	dex.position.x = (wallet.get_parent() as Control).size.x + 18.0
	dex_key.text = Game.key_name("fishodex")
	var cap := dex_key.get_parent() as Control
	cap.size.x = maxf(34.0, 16.0 + dex_key.get_theme_font("font").get_string_size(dex_key.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x)
	Ink.place(dex_key, 0, 4, cap.size.x, 26)
	_track_quests()
	_lead()

## Les premiers pas mènent le guidage : la boutique, son arrêt, puis la première berge.
func _lead() -> void:
	var step := Quests.first_steps()
	if step == _step:
		return
	_step = step
	compass.lead = step >= 0
	_notes.top = 206.0 if step >= 0 else 122.0
	match step:
		Quests.Step.GIFT: route(-1)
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
		if what == "carotte":
			trade = await _barter("Et maintenant, parlons affaires.")
	else:
		trade = await _barter(_patter())
	_step_back()
	_chatting = false
	if trade:
		open_book("shop")


## Ce que le marchand a à raconter une seule fois : la lance de Papa, puis la première prise.
func _story() -> String:
	return "lance" if Game.arms.is_empty() else "carotte" if Game.catches > 0 and not Game.shop_gift else ""


func _tell(what: String) -> void:
	if what == "lance":
		await _first_meeting()
	else:
		await _golden_gift()
	Net.part()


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
	return await Dialogue.ask(KEEPER, copy, ["Voir la boutique", "Au revoir"]) == 0


## Sa phrase du moment, avant d'ouvrir la boutique.
func _patter() -> String:
	if Quests.first_steps() == Quests.Step.STOP:
		return "L'arrêt Boutique est là-bas, au bord de la place. Suis la flèche, et dis bonjour au FishoBus !"
	if Quests.first_steps() == Quests.Step.FISH:
		return "Lance un appât, attends que ça morde, et tire quand les cercles se touchent !"
	if Game.total_value() > 0:
		return "Ça sent la marée ! Ton sac vaut %d \ue000. On fait affaire ?" % Game.total_value()
	if Weapons.LIST.keys().any(func(id): return Weapons.cost(id) > 0 and Weapons.cost(id) <= Game.scales):
		return "Hé, l'oreillard ! Tu as de quoi t'offrir du sérieux. Je sors mes outils ?"
	return ["Il y en a qui brillent, une fois hors de l'eau. Blanc, doré, mauve… Ceux-là, ne les rate pas.", "Les bestioles magiques ? Essaie le Lac des Pins, surtout la nuit.", "Le bus est gratuit. Moi aussi, j'ai des pattes trop courtes."][Game.catches % 3]


## La première personne à qui l'on parle : l'ami de Papa, qui était là cette nuit-là. Quand il apprend que le lapin
## part les chercher, il lui donne la lance de son père.
func _first_meeting() -> void:
	await _hear([
		"Bonjour, bonj… Oh. Ces oreilles." + (" Ce flotteur autour du cou !" if Party.hero(world.player.seat) == 0 else ""),
		"Tu es de la portée du terrier d'à côté. Ton père et moi, on a usé la même berge pendant des années. Mon meilleur ami."])
	world.get_node("Shopkeeper/Attention").mood = "sad"
	if await Dialogue.ask(KEEPER, "Dix-huit ans que je ne les ai pas revus, tes parents. C'est long, dix-huit ans.", ["Que s'est-il passé, cette nuit-là ?", "Ils étaient comment ?"]) == 1:
		await _hear(["Ton père ratait tous ses nœuds. Ta mère les refaisait derrière lui, sans rien dire. Ils rentraient toujours les derniers."])
	await _hear([
		"Cette nuit-là, je fermais la boutique. Une voiture noire a démarré devant votre terrier. Longue, élégante. Personne n'a ce genre de voiture, par ici.",
		"Elle est passée sous mon nez, vitres fermées. Elle n'est jamais revenue. Et eux non plus."], "sad")
	await Dialogue.ask(KEEPER, "Et ta grand-mère, qu'est-ce qu'elle en dit ?", ["Qu'ils sont au Terminus.", "Que c'est à moi d'aller les chercher."])
	await _hear([
		"Le Terminus… Je n'y ai jamais vu personne aller deux fois. Et toi, tu pars les chercher. Avec tes deux pattes et ton courage.",
		"Ton père aurait fait pareil pour moi. Attends. Il m'avait laissé quelque chose à réparer, juste avant… C'est réparé."])
	_step_back()
	await Obtained.show_off(world, Weapons.LIST.lance.name, "La vieille lance de Papa.", func(root: Node3D):
		var gun := MeshInstance3D.new()
		root.add_child(gun)
		Weapons.dress(gun, "lance")
		gun.rotation = Vector3(0, 0, 0.7))
	Game.give_lance()
	_step_in()
	await _hear([
		"Elle te va bien. À lui aussi, elle allait bien. Ramène-les, et ramène-la.",
		"File voir l'arrêt Boutique, au bord de la place. Le FishoBus connaît tout le coin, il te montrera où pêcher." if not Game.stops.has("boutique") else "Allez, file au bord de l'eau. Le premier poisson, c'est le plus beau."])


## On revient avec sa première prise : il explique son cadeau, et comment s'en servir.
func _golden_gift() -> void:
	await _hear([
		"Ça y est, ton premier poisson ! Ton père aussi était venu me montrer le sien. Trempé jusqu'aux oreilles.",
		"Chez moi, la première prise, ça se fête. Tiens, je la gardais pour l'occasion."])
	_step_back()
	Game.shop_gift = true
	for kit in Game.kits.slice(0, Party.size()):
		kit.baits[GIFT] = int(kit.baits.get(GIFT, 0)) + 1
	Game.changed.emit()
	Game.save()
	await Obtained.show_off(world, Baits.LIST[GIFT].name, "Le plus fin des appâts. Elle ne sert qu'une fois.", _bait_gift)
	_step_in()
	await _hear([
		"C'est un appât, pas un goûter ! Choisis-la avec [%s] avant de lancer ta ligne, et des poissons très rares viendront mordre." % Game.key_name("bait"),
		"Une carotte, un lancer. Garde-la pour un beau coin d'eau."])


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
		if Game.dex_complete() and not Game.office_open:
			toast("Fishodex complet ! Va montrer ça à Lionel, au casino.")
		else:
			toast("Dans le sac ! %d / %d" % [Game.bag.size(), Game.bag_slots] if not Game.bag_full() else "Dans le sac, et il est plein : passe voir le marchand."))


## Les nuages d'une région se sont levés et la grande carte ne l'a pas encore montré.
func fresh_map() -> bool:
	return FishDB.SHROUDS.keys().any(func(lake): return Game.discovered.get(lake, true) == false)


## L'étiquette « [M] Carte » pulse et brille jusqu'à l'ouverture de la carte.
func _beckon(delta: float) -> void:
	var on := fresh_map()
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
	_glow_clock += delta
	if Game.motion:
		_tome.rotation.y = 0.12 + 0.34 * sin(_glow_clock * 0.9)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.055
	chart.follow(world.players[0], pin)
