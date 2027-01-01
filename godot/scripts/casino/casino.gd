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
## Ce que rapportent deux puis trois poissons pareils.
var _prizes: Array[Label] = []


func _ready() -> void:
	super._ready()
	for s in SYMBOLS:
		_textures.append(fish(s.id))
	_build()
	for i in 3:
		_result[i] = _roll()
		_reels[i].texture = _textures[_result[i]]


func _build() -> void:
	header("Machine à sous", "Tire le levier : il faut des poissons pareils.")

	var frame := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color("bb515b")
	st.set_corner_radius_all(24)
	st.set_border_width_all(8)
	st.border_color = Color("ffcd68")
	st.shadow_color = Color("2a1a31")
	st.shadow_size = 8
	st.set_content_margin_all(18)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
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
		cs.set_content_margin_all(12)
		cell.add_theme_stylebox_override("panel", cs)
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(150, 150)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cell.add_child(tr)
		row.add_child(cell)
		_reels.append(tr)

	# Les gains, en images.
	var table := _row(46)
	for n: int in [2, 3]:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 2)
		table.add_child(line)
		for i in n:
			var small := TextureRect.new()
			small.custom_minimum_size = Vector2(54, 40)
			small.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			small.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			small.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			small.texture = _textures[2]
			line.add_child(small)
		var prize := _label("", 24, Color(1, 0.82, 0.3))
		line.add_child(prize)
		_prizes.append(prize)
	bet_bar("Tirer le levier")


func refresh() -> void:
	super.refresh()
	for i in _prizes.size():
		_prizes[i].text = "   +%s \ue000" % Ink.short([roundi(stake * 1.5), stake * 4][i] - stake)


func play() -> void:
	spin()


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
	settle(win, "Perdu !" if not win else "Trois pareils !" if win == stake * 4 else "Deux pareils !")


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
