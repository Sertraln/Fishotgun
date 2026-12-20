extends CanvasLayer
## Casino : la machine à poissons (machine à sous à trois rouleaux).
## Mise en écailles. Trois symboles identiques : gain selon le poisson ;
## deux identiques : mise remboursée. Le casino garde en moyenne 13 % des mises.

signal closed

## Symboles : image, poids (chance d'apparaître) et gain pour trois identiques (x mise).
const SYMBOLS := [
	{"id": "sardine", "weight": 30, "pay": 5},
	{"id": "crevette", "weight": 25, "pay": 6},
	{"id": "crabe", "weight": 20, "pay": 10},
	{"id": "poisson_clown", "weight": 12, "pay": 20},
	{"id": "requin_blanc", "weight": 8, "pay": 40},
	{"id": "magiquarpe", "weight": 5, "pay": 150},
]
const BETS := [10, 50, 100]
const SPIN_TIME := 1.0
const REEL_GAP := 0.45

var bet := 10
var spinning := false

var _reels: Array[TextureRect] = []
var _textures: Array[Texture2D] = []
var _result: Array[int] = [0, 0, 0]
var _stopped := [true, true, true]
var _scales_label: Label
var _info: Label
var _bet_buttons: Array[Button] = []
var _spin_button: Button
var _tick := 0.0


func _ready() -> void:
	layer = 50
	for s in SYMBOLS:
		_textures.append(load("res://assets/textures/fish/%s.png" % s.id))
	_build()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for i in 3:
		_result[i] = _roll()
		_reels[i].texture = _textures[_result[i]]
	_refresh()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.16, 0.06, 0.2)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# Petites lumières de casino qui clignotent.
	var lights := Control.new()
	lights.set_anchors_preset(Control.PRESET_FULL_RECT)
	lights.draw.connect(func():
		var size := lights.size
		for i in 40:
			var x := size.x * (i + 0.5) / 40.0
			var on := (i + int(_tick * 6.0)) % 2 == 0
			var c := Color(1, 0.85, 0.3) if on else Color(0.5, 0.25, 0.4)
			lights.draw_circle(Vector2(x, 24), 7, c)
			lights.draw_circle(Vector2(x, size.y - 24), 7, c))
	add_child(lights)
	lights.set_process(true)
	set_meta("lights", lights)

	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	add_child(col)

	var title := _label("Casino Magouilles", 46, Color(1, 0.82, 0.3))
	col.add_child(title)
	col.add_child(_label("La machine à poissons", 22, Color(1, 0.9, 0.95)))

	var frame := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.95, 0.9, 0.8)
	st.set_corner_radius_all(24)
	st.set_border_width_all(8)
	st.border_color = Color(0.85, 0.3, 0.35)
	st.set_content_margin_all(18)
	frame.add_theme_stylebox_override("panel", st)
	col.add_child(frame)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	frame.add_child(row)
	for i in 3:
		var cell := PanelContainer.new()
		var cs := StyleBoxFlat.new()
		cs.bg_color = Color.WHITE
		cs.set_corner_radius_all(12)
		cell.add_theme_stylebox_override("panel", cs)
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(150, 150)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cell.add_child(tr)
		row.add_child(cell)
		_reels.append(tr)

	_info = _label("Choisis ta mise et tire le levier !", 24, Color.WHITE)
	col.add_child(_info)
	_scales_label = _label("", 26, Color(0.6, 1, 0.8))
	col.add_child(_scales_label)

	var bets := HBoxContainer.new()
	bets.alignment = BoxContainer.ALIGNMENT_CENTER
	bets.add_theme_constant_override("separation", 12)
	col.add_child(bets)
	for b in BETS:
		var btn := _button("Mise %d" % b)
		btn.pressed.connect(func():
			bet = b
			_refresh())
		bets.add_child(btn)
		_bet_buttons.append(btn)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 16)
	col.add_child(actions)
	_spin_button = _button("Tirer le levier (Espace)")
	_spin_button.pressed.connect(spin)
	actions.add_child(_spin_button)
	var quit := _button("Sortir (Échap)")
	quit.pressed.connect(_close)
	actions.add_child(quit)

	var table := "3 identiques : sardine x5, crevette x6, crabe x10, clown x20, requin x40, magiquarpe x150   ·   2 identiques : mise rendue"
	col.add_child(_label(table, 16, Color(1, 0.9, 0.95)))


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.02, 0.1))
	l.add_theme_constant_override("outline_size", 8)
	return l


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 22)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.85, 0.3, 0.35)
	st.set_corner_radius_all(16)
	st.set_content_margin_all(12)
	var hov := st.duplicate() as StyleBoxFlat
	hov.bg_color = Color(0.95, 0.45, 0.4)
	var dis := st.duplicate() as StyleBoxFlat
	dis.bg_color = Color(0.4, 0.25, 0.3)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_stylebox_override("focus", hov)
	b.add_theme_stylebox_override("disabled", dis)
	return b


func _refresh() -> void:
	_scales_label.text = "Tes écailles : %d    Mise : %d" % [Game.scales, bet]
	for i in BETS.size():
		_bet_buttons[i].modulate = Color(1, 1, 1) if BETS[i] == bet else Color(0.7, 0.7, 0.7)
		_bet_buttons[i].disabled = spinning
	_spin_button.disabled = spinning or Game.scales < bet


func _roll() -> int:
	var total := 0
	for s in SYMBOLS:
		total += s.weight
	var r := randi() % total
	for i in SYMBOLS.size():
		r -= SYMBOLS[i].weight
		if r < 0:
			return i
	return 0


func spin() -> void:
	if spinning or Game.scales < bet:
		if Game.scales < bet:
			_info.text = "Pas assez d'écailles pour cette mise..."
		return
	spinning = true
	Game.scales -= bet
	_info.text = "Ça tourne..."
	for i in 3:
		_result[i] = _roll()
		_stopped[i] = false
	_refresh()
	for i in 3:
		await get_tree().create_timer(SPIN_TIME if i == 0 else REEL_GAP).timeout
		_stopped[i] = true
		_reels[i].texture = _textures[_result[i]]
		var tw := create_tween()
		_reels[i].pivot_offset = _reels[i].size / 2.0
		tw.tween_property(_reels[i], "scale", Vector2(1.15, 1.15), 0.06)
		tw.tween_property(_reels[i], "scale", Vector2.ONE, 0.1)
	var win := _payout()
	Game.scales += win
	if win > bet:
		_info.text = "Jackpot de poissons ! Tu gagnes %d écailles !" % win
	elif win == bet:
		_info.text = "Deux pareils : mise rendue."
	else:
		_info.text = "Perdu... Retente ta chance !"
	spinning = false
	_refresh()


func _payout() -> int:
	var a := _result[0]
	var b := _result[1]
	var c := _result[2]
	if a == b and b == c:
		return bet * int(SYMBOLS[a].pay)
	if a == b or b == c or a == c:
		return bet
	return 0


func _process(delta: float) -> void:
	_tick += delta
	(get_meta("lights") as Control).queue_redraw()
	# Rouleaux qui défilent tant qu'ils ne sont pas arrêtés.
	if spinning and fmod(_tick, 0.06) < delta:
		for i in 3:
			if not _stopped[i]:
				_reels[i].texture = _textures[randi() % _textures.size()]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_close()
	elif event.is_action_pressed("jump"):
		get_viewport().set_input_as_handled()
		spin()


func _close() -> void:
	if spinning:
		return
	set_process_unhandled_input(false)
	closed.emit()
