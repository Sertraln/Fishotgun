class_name CasinoTable
extends CanvasLayer
## Base commune des jeux du casino (machine à sous, roulette, course de poissons) :
## fond, titre, solde, choix du montant de la mise et sortie.
## « broke » est émis quand le joueur n'a plus une seule écaille.

signal closed
signal broke

var busy := false
var stake := 10
var body: VBoxContainer
var info: Label
var _wallet: Label
var _amount: LineEdit
var _play_buttons: Array[Button] = []
var _tick := 0.0
var _lights: Control
var _stake_hint: Label
var _trigger_held := {}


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
			var x1: float = size.x*.5+side*545.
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


## Titre et sous-titre, puis le contenu propre au jeu, puis la barre de mise.
func header(title: String, subtitle: String) -> void:
	body.add_child(_label(title, 44, Color(1, 0.82, 0.3)))
	body.add_child(_label(subtitle, 20, Color(1, 0.9, 0.95)))


func bet_bar() -> void:
	info = _label("", 24, Color.WHITE)
	body.add_child(info)
	_wallet = _label("", 24, Color(0.6, 1, 0.8))
	body.add_child(_wallet)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	body.add_child(row)
	row.add_child(_label("Mise", 22, Color.WHITE))
	_amount = LineEdit.new()
	_amount.custom_minimum_size = Vector2(150, 46)
	_amount.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_amount.add_theme_font_size_override("font_size", 22)
	_amount.text = str(stake)
	# Saisie au clavier seulement : à la manette, on passe par les boutons et LB / RB.
	_amount.focus_mode = Control.FOCUS_CLICK
	_amount.text_changed.connect(func(t: String):
		var digits := ""
		for ch in t:
			if ch >= "0" and ch <= "9":
				digits += ch
		stake = clampi(int(digits) if digits != "" else 0, 0, Game.scales)
		refresh())
	_amount.text_submitted.connect(func(_t): _amount.text = str(stake))
	# Boutons de part et d'autre du montant : on atteint n'importe quelle mise exacte.
	var steps := [["−100", -100], ["−10", -10], ["−1", -1], null, ["+1", 1], ["+10", 10], ["+100", 100], ["x2", 0], ["Tout", -2]]
	for step in steps:
		if step == null:
			row.add_child(_amount)
			continue
		var b := _button(step[0], Ink.MINT, 70 if step[0].length() <= 3 else 80)
		b.pressed.connect(change_stake.bind(step[1]))
		row.add_child(b)
	_stake_hint = _label("", 16, Color(1, 0.9, 0.95))
	body.add_child(_stake_hint)


## Change la mise : un pas (±1, ±10, ±100), 0 pour doubler, -2 pour tout miser.
func change_stake(step: int) -> void:
	if busy:
		return
	match step:
		0: stake *= 2
		-2: stake = Game.scales
		_: stake += step
	stake = clampi(stake, 1, maxi(1, Game.scales))
	_amount.text = str(stake)
	refresh()


func footer() -> void:
	if not _play_buttons.is_empty():
		_play_buttons[0].call_deferred("grab_focus")
	var quit := _button(Ink.key("back", "Quitter"), Ink.MINT, 300)
	quit.pressed.connect(close)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(quit)
	body.add_child(row)
	refresh()


func play_button(text: String, width := 150) -> Button:
	var b := _button(text, Ink.GOLD, width)
	_play_buttons.append(b)
	return b


func refresh() -> void:
	if _stake_hint:
		_stake_hint.text = "[LB] [RB]   −10  +10          [LT] [RT]   −100  +100" if Pad.showing() else ""
		_stake_hint.visible = Pad.showing()
	if _wallet:
		_wallet.text = "%s \ue000" % Ink.short(Game.scales)
	for b in _play_buttons:
		b.disabled = busy or stake <= 0 or stake > Game.scales


## Retire la mise ; faux si impossible.
func take_stake() -> bool:
	if busy or stake <= 0 or stake > Game.scales:
		info.text = "Pas assez de \ue000 pour cette mise..."
		return false
	busy = true
	Game.scales -= stake
	Game.save()
	refresh()
	return true


## Verse le gain (mise comprise) et vérifie si le joueur est ruiné.
func settle(win: int, message: String) -> void:
	Game.scales += win
	Game.save()
	Music.sfx("coins" if win > 0 else "ko")
	info.text = message
	busy = false
	stake = clampi(stake, 1, maxi(1, Game.scales))
	if _amount:
		_amount.text = str(stake)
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
	# Raccourcis de mise à la manette.
	var step := 0
	if event is InputEventJoypadButton and event.pressed:
		step = {JOY_BUTTON_LEFT_SHOULDER: -10, JOY_BUTTON_RIGHT_SHOULDER: 10}.get(event.button_index, 0)
	elif event is InputEventJoypadMotion and event.axis_value > 0.6 and not _trigger_held.get(event.axis, false):
		step = {JOY_AXIS_TRIGGER_LEFT: -100, JOY_AXIS_TRIGGER_RIGHT: 100}.get(event.axis, 0)
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		_trigger_held[event.axis] = event.axis_value > 0.6
	if step != 0:
		get_viewport().set_input_as_handled()
		change_stake(step)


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
