class_name CasinoTable
extends CanvasLayer
## Base commune des jeux à mise libre du casino (roulette, course de poissons) :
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


func _ready() -> void:
	layer = 50
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := ColorRect.new()
	bg.color = Color("3b1f37")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	body = VBoxContainer.new()
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation", 10)
	center.add_child(body)
	stake = clampi(stake, 1, maxi(1, Game.scales))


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
	row.add_child(_label("Mise :", 22, Color.WHITE))
	_amount = LineEdit.new()
	_amount.custom_minimum_size = Vector2(150, 46)
	_amount.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_amount.add_theme_font_size_override("font_size", 22)
	_amount.text = str(stake)
	_amount.text_changed.connect(func(t: String):
		var digits := ""
		for ch in t:
			if ch >= "0" and ch <= "9":
				digits += ch
		stake = clampi(int(digits) if digits != "" else 0, 0, Game.scales)
		refresh())
	_amount.text_submitted.connect(func(_t): _amount.text = str(stake))
	row.add_child(_amount)
	for step in [["−10", -10], ["+10", 10], ["+100", 100], ["×2", 0], ["Tout", -1]]:
		var b := _button(step[0], Ink.MINT, 80)
		b.pressed.connect(func():
			match step[1]:
				0: stake *= 2
				-1: stake = Game.scales
				_: stake += step[1]
			stake = clampi(stake, 1, maxi(1, Game.scales))
			_amount.text = str(stake)
			refresh())
		row.add_child(b)


func footer() -> void:
	var quit := _button("Retour en salle (%s)" % Game.key_name("back"), Ink.MINT, 300)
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
	if _wallet:
		_wallet.text = "Tes écailles : %d    Mise : %d" % [Game.scales, stake]
	for b in _play_buttons:
		b.disabled = busy or stake <= 0 or stake > Game.scales


## Retire la mise ; faux si impossible.
func take_stake() -> bool:
	if busy or stake <= 0 or stake > Game.scales:
		info.text = "Pas assez d'écailles pour cette mise..."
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
		info.text = "Plus une écaille..."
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
	b.focus_mode = Control.FOCUS_NONE
	return b
