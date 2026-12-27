extends CasinoTable
## Casino : la machine à poissons (machine à sous à trois rouleaux).
## 50 % sans gain, 40 % de paires, 10 % de trios. Les gains incluent la mise.

## Symboles : image, poids (chance d'apparaître) visuel uniquement.
const SYMBOLS := [
	{"id": "sardine", "weight": 30},
	{"id": "crevette", "weight": 25},
	{"id": "crabe", "weight": 20},
	{"id": "poisson_clown", "weight": 12},
	{"id": "requin_blanc", "weight": 8},
	{"id": "magiquarpe", "weight": 5},
]
const SPIN_TIME := 1.0
const REEL_GAP := 0.45

var _reels: Array[TextureRect] = []
var _textures: Array[Texture2D] = []
var _result: Array[int] = [0, 0, 0]
var _stopped := [true, true, true]
var _spin_button: Button


func _ready() -> void:
	super._ready()
	for s in SYMBOLS:
		_textures.append(load("res://assets/textures/fish/%s.png" % s.id))
	_build()
	for i in 3:
		_result[i] = _roll()
		_reels[i].texture = _textures[_result[i]]


func _build() -> void:
	header("Machine à sous", "Paire  x1,5      Trio  x4")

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
	body.add_child(frame)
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

	bet_bar()
	var row_play := HBoxContainer.new()
	row_play.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(row_play)
	_spin_button = play_button("", 350)
	_spin_button.pressed.connect(spin)
	row_play.add_child(_spin_button)
	footer()


func refresh() -> void:
	super.refresh()
	if _spin_button:
		_spin_button.text = "[%s]   Tirer le levier" % ("A" if Pad.showing() else "Espace")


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
	if not take_stake():
		return
	Music.sfx("lever")
	_result = draw_result()
	info.text = ""
	for i in 3:
		_stopped[i] = false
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
	if win > 0:
		settle(win, "%s ! Tu gagnes %s \ue000 net" % ["Trio" if win == stake * 4 else "Paire", Ink.short(win - stake)])
	else:
		settle(0, "Perdu, −%s \ue000" % Ink.short(stake))


func _payout() -> int:
	var a := _result[0]
	var b := _result[1]
	var c := _result[2]
	if a == b and b == c:
		return stake * 4
	if a == b or b == c or a == c:
		return roundi(stake * 1.5)
	return 0


func _process(delta: float) -> void:
	super._process(delta)
	# Rouleaux qui défilent tant qu'ils ne sont pas arrêtés.
	if busy and fmod(_tick, 0.06) < delta:
		for i in 3:
			if not _stopped[i]:
				_reels[i].texture = _textures[randi() % _textures.size()]


## Au clavier, Espace tire toujours le levier, même si un bouton de mise a le focus.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_action_pressed("jump") and is_processing_unhandled_input():
		get_viewport().set_input_as_handled()
		spin()


func _unhandled_input(event: InputEvent) -> void:
	super._unhandled_input(event)
	if event is InputEventJoypadButton and event.is_action_pressed("jump"):
		get_viewport().set_input_as_handled()
		spin()
