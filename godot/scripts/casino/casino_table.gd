class_name CasinoTable
extends CanvasLayer
## Base commune des jeux du casino (machine à sous, roulette, course de poissons) :
## fond, titre, solde, choix de la mise, bouton qui lance et sortie. Partout les mêmes trois gestes : on règle sa mise
## (− et +), on choisit son pari quand il y en a un, on lance.
## « broke » est émis quand le joueur n'a plus une seule écaille.

signal closed
signal broke

var busy := false
var stake := 10
var body: VBoxContainer
var info: Label
var _wallet: Label
var _amount: Label
var _go: Button
## Les boutons éteints pendant que ça tourne : la mise, et quitter.
var _stakes: Array[Button] = []
var _go_text := ""
var _tick := 0.0
var _lights: Control


func _ready() -> void:
	layer = 50
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := ColorRect.new()
	bg.color = Color("3b1f37")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# Petites lumières de casino qui clignotent.
	var lights := Control.new()
	lights.set_anchors_preset(Control.PRESET_FULL_RECT)
	lights.draw.connect(func():
		var size := lights.size
		for i in 25:
			var x0 := i*size.x/24.
			lights.draw_line(Vector2(x0,0), Vector2(x0,size.y),Color("562944"),size.x/48.)
		for side in [-1,1]:
			var x1: float = size.x*.5+side*582.
			for j in 5:
				var p := Vector2(x1+32*sin(j*4.),100+j*126)
				var a := 22.+5.*sin(_tick*2+j)
				lights.draw_colored_polygon(PackedVector2Array([p-Vector2(0,a*1.6),p+Vector2(a,0),p+Vector2(0,a*1.6),p-Vector2(a,0)]),Color("b65163"))
		for i in 40:
			var x := size.x * (i + 0.5) / 40.0
			var on := (i + int(_tick * 6.0)) % 2 == 0
			var c := Color(1, 0.85, 0.3) if on else Color(0.5, 0.25, 0.4)
			lights.draw_circle(Vector2(x, 12), 6, c)
			lights.draw_circle(Vector2(x, size.y - 12), 6, c))
	add_child(lights)
	_lights = lights
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	body = VBoxContainer.new()
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation", 7)
	center.add_child(body)
	stake = clampi(stake, 1, maxi(1, Game.scales))
	# Passage clavier / manette : l'aide des raccourcis apparaît ou disparaît.
	Game.changed.connect(refresh)


func _process(delta: float) -> void:
	_tick += delta
	_lights.queue_redraw()


## Titre et règle du jeu en une ligne, puis le contenu propre au jeu, puis bet_bar.
func header(title: String, rule: String) -> void:
	body.add_child(_label(title, 40, Color(1, 0.82, 0.3)))
	body.add_child(_label(rule, 21, Color(1, 0.9, 0.95)))


## Le résultat, la bourse, la mise, puis le bouton qui lance et celui qui quitte.
func bet_bar(go: String) -> void:
	_go_text = go
	info = _label("", 28, Color.WHITE)
	info.custom_minimum_size.y = 42
	body.add_child(info)
	var row := _row(10)
	_wallet = _label("", 24, Color(0.6, 1, 0.8))
	_wallet.custom_minimum_size.x = 200
	row.add_child(_wallet)
	# La bourse d'un côté, la mise et ses deux boutons de l'autre.
	var gap := Control.new()
	gap.custom_minimum_size.x = 36
	row.add_child(gap)
	for one: Array in [["−", -1], ["", 0], ["+", 1], ["Tout miser", 2]]:
		if not one[1]:
			_amount = _label("", 28, Color(1, 0.82, 0.3))
			_amount.custom_minimum_size.x = 210
			row.add_child(_amount)
			continue
		var b := _button(one[0], Ink.MINT, 150 if one[1] == 2 else 58)
		b.pressed.connect(change_stake.bind(one[1]))
		_stakes.append(b)
		row.add_child(b)
	var last := _row(14)
	var quit := _button("", Ink.MINT, 220)
	quit.name = "Quitter"
	quit.pressed.connect(close)
	_stakes.append(quit)
	last.add_child(quit)
	_go = _button("", Ink.GOLD, 380)
	_go.pressed.connect(play)
	last.add_child(_go)
	_go.call_deferred("grab_focus")
	refresh()
	say_promise()


func _row(gap: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", gap)
	body.add_child(row)
	return row


## Change la mise : −1 et +1 passent au cran voisin (1, 2, 5, 10, 20, 50…), 2 mise tout.
func change_stake(way: int) -> void:
	if busy:
		return
	stake = Game.scales if way == 2 else notch(stake, way)
	stake = clampi(stake, 1, maxi(1, Game.scales))
	refresh()
	say_promise()


## Ce que rapporterait le pari choisi, à la place du dernier résultat.
func say_promise() -> void:
	info.text = promise()
	info.add_theme_color_override("font_color", Color.WHITE)


func promise() -> String:
	return ""


## Le cran suivant ou précédent d'une mise : 10 → 20 → 50 → 100 ; 37 → 50 ou 20.
static func notch(from: int, way: int) -> int:
	var below := 1
	var unit := 1
	while true:
		for k: int in [1, 2, 5]:
			var here := k * unit
			if way > 0 and here > from:
				return here
			if way < 0 and here >= from:
				return below
			below = here
		unit *= 10
	return from


## Lance le jeu avec la mise et le pari choisis.
func play() -> void:
	pass


func refresh() -> void:
	if not _go:
		return
	_wallet.text = "Bourse  %s \ue000" % count(Game.scales)
	_amount.text = "Mise  %s \ue000" % count(stake)
	_go.text = "[%s]   %s" % ["X" if Pad.showing() else "Espace", _go_text]
	for one: Button in _stakes:
		one.disabled = busy
	_go.disabled = busy or stake <= 0 or stake > Game.scales
	(body.find_child("Quitter", true, false) as Button).text = Ink.key("back", "Quitter")
	# Un bouton éteint ne garde pas le cadre jaune.
	_go.focus_mode = Control.FOCUS_NONE if _go.disabled else Control.FOCUS_ALL
	if not _go.disabled and _go.is_inside_tree() and not get_viewport().gui_get_focus_owner():
		_go.grab_focus()


## Retire la mise ; faux si impossible.
func take_stake() -> bool:
	if busy or stake <= 0 or stake > Game.scales:
		info.text = "Pas assez de \ue000 pour cette mise..."
		return false
	busy = true
	info.add_theme_color_override("font_color", Color.WHITE)
	Game.scales -= stake
	Game.save()
	refresh()
	return true


## Verse le gain (mise comprise) et vérifie si le joueur est ruiné.
func settle(win: int, message: String) -> void:
	Game.scales += win
	Game.save()
	Music.sfx("coins" if win > 0 else "ko")
	# Ce qui a été gagné ou perdu en tout, mise comprise.
	var net := win - stake
	info.text = "%s   %s%s \ue000" % [message, "+" if net > 0 else "−", Ink.short(absi(net))]
	info.add_theme_color_override("font_color", Color("8ff0b4") if net > 0 else Color("ff9c8f"))
	Ink.pop(info)
	busy = false
	stake = clampi(stake, 1, maxi(1, Game.scales))
	refresh()
	if Game.scales <= 0:
		info.text = "Plus une \ue000..."
		set_process_unhandled_input(false)
		await get_tree().create_timer(1.4).timeout
		broke.emit()


func close() -> void:
	if busy or not is_processing_unhandled_input():
		return
	set_process_unhandled_input(false)
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close()
		return
	# À la manette : X lance, les gâchettes hautes règlent la mise.
	if event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_X: play()
			JOY_BUTTON_LEFT_SHOULDER: change_stake(-1)
			JOY_BUTTON_RIGHT_SHOULDER: change_stake(1)
			_: return
		get_viewport().set_input_as_handled()


## Au clavier, Espace lance toujours, même si un autre bouton a le focus.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_action_pressed("jump") and is_processing_unhandled_input():
		get_viewport().set_input_as_handled()
		play()


## Un montant en toutes lettres tant qu'il tient dans la ligne.
static func count(n: int) -> String:
	return str(n) if n < 100000 else Ink.short(n)


## Le dessin d'un poisson, sans le vide autour.
static func fish(id: String) -> Texture2D:
	var cut := AtlasTexture.new()
	cut.atlas = load("res://assets/textures/fish/%s.png" % id)
	var art := cut.atlas.get_image()
	if art.is_compressed():
		art.decompress()
	cut.region = art.get_used_rect()
	return cut


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.02, 0.1))
	l.add_theme_constant_override("outline_size", 8)
	return l


func _button(text: String, color: Color, width: int) -> Button:
	var b := Button.new()
	b.text = text
	Ink.style(b, color, 20)
	b.custom_minimum_size = Vector2(width, 46)
	# Croix ou stick pour passer d'un bouton à l'autre, A pour valider.
	b.focus_mode = Control.FOCUS_ALL
	return b
