extends CanvasLayer
## Casino : la machine à poissons (machine à sous à trois rouleaux).
## 50 % sans gain, 40 % de paires, 10 % de trios. Les gains incluent la mise.
signal closed
signal broke

## Symboles : image, poids (chance d'apparaître) visuel uniquement.
const SYMBOLS := [
	{"id": "sardine", "weight": 30},
	{"id": "crevette", "weight": 25},
	{"id": "crabe", "weight": 20},
	{"id": "poisson_clown", "weight": 12},
	{"id": "requin_blanc", "weight": 8},
	{"id": "magiquarpe", "weight": 5},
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
	Game.changed.connect(_refresh)


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color("47233f")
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
			var x1: float = size.x*.5+side*445.
			for j in 5:
				var p := Vector2(x1+32*sin(j*4.),100+j*126)
				var a := 22.+5.*sin(_tick*2+j)
				lights.draw_colored_polygon(PackedVector2Array([p-Vector2(0,a*1.6),p+Vector2(a,0),p+Vector2(0,a*1.6),p-Vector2(a,0)]),Color("b65163"))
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
	col.add_child(_label("Une chance sur deux de gagner", 22, Color(1, 0.9, 0.95)))

	var frame := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color("bb515b")
	st.set_corner_radius_all(24)
	st.set_border_width_all(8)
	st.border_color = Color("ffcd68")
	st.shadow_color = Color("2a1a31")
	st.shadow_size = 8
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
		cs.bg_color = Ink.PAPER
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
	_spin_button = _button("Tirer le levier (%s)" % ("A" if Pad.showing() else "Espace"))
	_spin_button.pressed.connect(spin)
	actions.add_child(_spin_button)
	var quit := _button("Retour en salle")
	quit.pressed.connect(_close)
	actions.add_child(quit)

	_spin_button.call_deferred("grab_focus")
	var table := "Paire   ×1,5  (40 %)      •      Trio   ×4  (10 %)      •      Trois différents   0  (50 %)"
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
	Ink.style(b,Ink.MINT if text.begins_with("Retour") else Ink.GOLD,21)
	b.custom_minimum_size = Vector2(158 if text.begins_with("Mise") else 293,49)
	# Croix ou stick pour passer d'un bouton à l'autre, A pour valider.
	b.focus_mode = Control.FOCUS_ALL
	return b


func _refresh() -> void:
	if _spin_button:
		_spin_button.text = "Tirer le levier (%s)" % ("A" if Pad.showing() else "Espace")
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


func draw_result() -> Array[int]:
	var a := _roll()
	var b := (a+randi_range(1,SYMBOLS.size()-1))%SYMBOLS.size()
	var c := (a+1)%SYMBOLS.size()
	if c==b:
		c=(a+2)%SYMBOLS.size()
	var result: Array[int] = [a,b,c]
	# Un bit décide de la victoire. Seul un tirage gagnant peut former un trio.
	if (randi() & 1) == 1:
		result[2] = a
		if randi_range(1,5) == 1:
			result[1] = a
	result.shuffle()
	return result


func spin() -> void:
	if spinning or Game.scales < bet:
		if Game.scales < bet:
			_info.text = "Pas assez d'écailles pour cette mise..."
		return
	spinning = true
	Game.scales -= bet
	Game.save()
	Music.sfx("lever")
	_result = draw_result()
	_info.text = "Ça tourne..."
	for i in 3:
		_stopped[i] = false
	_refresh()
	for i in 3:
		await get_tree().create_timer(SPIN_TIME if i == 0 else REEL_GAP).timeout
		_stopped[i] = true
		Music.cue(320+i*135,1.08)
		_reels[i].texture = _textures[_result[i]]
		var tw := create_tween()
		_reels[i].pivot_offset = _reels[i].size / 2.0
		tw.tween_property(_reels[i], "scale", Vector2(1.15, 1.15), 0.06)
		tw.tween_property(_reels[i], "scale", Vector2.ONE, 0.1)
	var win := _payout()
	if win > 0:
		for i in 3:
			if _result.count(_result[i])<2:
				continue
			var bounce := _reels[i].create_tween()
			bounce.tween_property(_reels[i],"rotation",.13,.08)
			bounce.tween_property(_reels[i],"rotation",-.13,.14)
			bounce.tween_property(_reels[i],"rotation",0.,.20).set_trans(Tween.TRANS_BACK)
	Game.scales += win
	Game.save()
	Music.sfx("coins" if win else "ko")
	if win > bet:
		_info.text = "%s   •   +%d écailles nettes !" % ["Trio !" if win == bet*4 else "Paire !",win-bet]
	else:
		_info.text = "Trois différents…  −%d écailles" % bet
	spinning = false
	_refresh()
	if Game.scales <= 0:
		_info.text = "Plus une écaille..."
		set_process_unhandled_input(false)
		await get_tree().create_timer(1.4).timeout
		broke.emit()


func _payout() -> int:
	var a := _result[0]
	var b := _result[1]
	var c := _result[2]
	if a == b and b == c:
		return bet * 4
	if a == b or b == c or a == c:
		return roundi(bet*1.5)
	return 0


func _process(delta: float) -> void:
	_tick += delta
	(get_meta("lights") as Control).queue_redraw()
	# Rouleaux qui défilent tant qu'ils ne sont pas arrêtés.
	if spinning and fmod(_tick, 0.06) < delta:
		for i in 3:
			if not _stopped[i]:
				_reels[i].texture = _textures[randi() % _textures.size()]


## Au clavier, Espace tire toujours le levier, même si un bouton de mise a le focus.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_action_pressed("jump") and is_processing_unhandled_input():
		get_viewport().set_input_as_handled()
		spin()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_close()
	elif event.is_action_pressed("jump"):
		get_viewport().set_input_as_handled()
		spin()


func _close() -> void:
	if spinning or not is_processing_unhandled_input():
		return
	set_process_unhandled_input(false)
	closed.emit()
