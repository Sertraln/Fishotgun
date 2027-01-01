extends CanvasLayer
## Bulles de dialogue façon Animal Crossing (chargé sous le nom "Dialogue").
## Le texte s'affiche lettre par lettre avec une petite voix "charabia".
## La voix est synthétisée en attendant des enregistrements de l'équipe.
## Utilisation : await Dialogue.say("Le marchand", ["Bonjour !", "Reviens avec des poissons."])

signal finished
signal chosen(index: int)
## Une réplique commence ; puis un signal par syllabe prononcée.
signal spoke(copy: String)
signal syllable

const CHARS_PER_SECOND := 38.0
const BUBBLE_COL := Color(1.0, 0.97, 0.86)
const TEXT_COL := Color(0.32, 0.24, 0.16)

var active := false
## Les dernières répliques, pour les relire (ui/talk_log.gd) : [qui, texte, ce qu'on a répondu].
var past := []
const KEEP := 80

var _panel: PanelContainer
var _name: Label
var _text: Label
var _arrow: Label
var _voice: AudioStreamPlayer
var _lines: PackedStringArray
var _line := 0
var _shown := 0.0
var _last_count := 0
var _blip: AudioStreamWAV
var _base_pitch := 1.0
var _choices: VBoxContainer
## Ce qu'il se dit à lui-même : un nuage au-dessus de sa tête, à la place de la bulle.
var _musing := false
var _cloud: Node2D
var _bubble: StyleBox
var _choice_buttons: Array[Button] = []
var _choosing := false
## Le rappel des touches quand il n'y a pas de bulle (linger).
var _hint: Label
var _voice_of := {}
var _asking := false
## La page de la scène regardée à plusieurs, en ligne (net.gd).
var _page := -1
var _again: Label


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_voice = AudioStreamPlayer.new()
	_voice.bus = "Effects"
	_blip = _make_blip()
	_voice.stream = _blip
	_voice.volume_db = -10.0
	_voice.max_polyphony = 3
	add_child(_voice)
	_panel.visible = false


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -380
	_panel.offset_right = 380
	_panel.offset_top = -200
	_panel.offset_bottom = -30
	# Quatre lignes : elle grandit vers le haut, pas hors de l'écran.
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var box := Ink.bubble()
	box.set_content_margin_all(26)
	box.content_margin_left = 44
	box.content_margin_right = 44
	_panel.add_theme_stylebox_override("panel", box)
	add_child(_panel)

	var v := VBoxContainer.new()
	_panel.add_child(v)
	_bubble = box
	_cloud = Node2D.new()
	_cloud.show_behind_parent = true
	_cloud.draw.connect(_puff)
	_cloud.hide()
	_panel.add_child(_cloud)
	# Un Node2D entre les deux : le conteneur ne déplace pas l'étiquette du nom.
	var corner := Node2D.new()
	_panel.add_child(corner)
	_name = Ink.name_tag(corner)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Les retours à la ligne se calculent sur la phrase entière : un mot s'écrit d'emblée à sa place.
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_text.custom_minimum_size = Vector2(670, 70)
	_text.add_theme_font_size_override("font_size", 22)
	_text.add_theme_color_override("font_color", Ink.DARK)
	v.add_child(_text)
	_arrow = Label.new()
	_arrow.add_theme_font_size_override("font_size", 17)
	_arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_arrow.add_theme_color_override("font_color", Color("a3581c"))
	v.add_child(_arrow)
	_point(_arrow, Color("a3581c"))
	# Tout petit, dans le coin de l'écran : la bulle ne porte que ce qui se dit.
	_again = Ink.label(self, "", 14, Color(Ink.PAPER, 0.85))
	Ink.stroke(_again, 6)
	_again.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_again.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_again.offset_left = 22
	_again.offset_bottom = -5
	_again.hide()
	_hint = Ink.label(self, "", 20, Ink.PAPER, HORIZONTAL_ALIGNMENT_RIGHT)
	Ink.stroke(_hint, 7)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_hint.offset_right = -34
	_hint.offset_top = -58
	_hint.offset_bottom = -26
	_point(_hint, Ink.PAPER)
	_hint.hide()

	# Liste de choix, en bulle à droite (comme les réponses d'Animal Crossing).
	_choices = VBoxContainer.new()
	_choices.anchor_left = 1.0
	_choices.anchor_right = 1.0
	_choices.anchor_top = 1.0
	_choices.anchor_bottom = 1.0
	_choices.offset_left = -420
	_choices.offset_right = -40
	_choices.offset_bottom = -220
	_choices.offset_top = -520
	_choices.grow_vertical = Control.GROW_DIRECTION_BEGIN
	# Une longue question s'étire vers la gauche, pas hors de l'écran.
	_choices.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_choices.alignment = BoxContainer.ALIGNMENT_END
	_choices.add_theme_constant_override("separation", 6)
	_choices.visible = false
	add_child(_choices)


## Une petite flèche qui avance, à droite du mot : « la suite ».
func _point(l: Label, color: Color) -> void:
	var room := StyleBoxEmpty.new()
	room.content_margin_right = 30
	l.add_theme_stylebox_override("normal", room)
	l.draw.connect(func():
		if _led():
			return
		var tip := l.size - Vector2(7.0 - 4.0 * sin(Time.get_ticks_msec() * 0.007), l.size.y / 2.0)
		for one: Array in [[3.0, Ink.DARK], [0.0, color]] if color == Ink.PAPER else [[0.0, color]]:
			var g: float = one[0]
			l.draw_colored_polygon(PackedVector2Array([tip + Vector2(g * 1.6, 0), tip + Vector2(-12 - g, -8 - g * 1.4), tip + Vector2(-12 - g, 8 + g * 1.4)]), one[1]))


## Affiche les répliques une par une ; Espace, Entrée, E ou clic pour avancer, jamais toutes seules. Lionel et le Don ont leur voix
## (scripts/voice.gd), les autres se règlent avec « pitch ».
func say(speaker: String, lines: PackedStringArray, pitch := 1.0) -> void:
	if active:
		return
	active = true
	_voice_of = Voice.of(speaker)
	_voice.volume_db = _voice_of.get("db", -10.0)
	_base_pitch = pitch
	_lines = lines
	_line = 0
	Ink.name_it(_name, speaker)
	_show_line()
	_panel.visible = true
	_panel.scale = Vector2(0.9, 0.9)
	_panel.pivot_offset = _panel.size / 2.0
	create_tween().tween_property(_panel, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK)
	await finished


## Le lapin réfléchit : ses pensées, dans un nuage qui respire au-dessus de lui.
func think(lines: PackedStringArray) -> void:
	if active:
		return
	_muse(true)
	await say("", lines, 1.2)
	_muse(false)


## Il hésite entre plusieurs idées ; renvoie celle qu'on choisit (-1 si Échap).
func wonder(question: String, options: PackedStringArray) -> int:
	if active:
		return -1
	_muse(true)
	var idea: int = await ask("", question, options, 1.2)
	_muse(false)
	return idea


func _muse(on: bool) -> void:
	_musing = on
	_cloud.visible = on
	(_name.get_parent() as Control).visible = not on
	var room := StyleBoxEmpty.new()
	room.set_content_margin_all(30)
	room.content_margin_left = 60
	room.content_margin_right = 60
	_panel.add_theme_stylebox_override("panel", room if on else _bubble)
	_panel.anchor_top = 0.0 if on else 1.0
	_panel.anchor_bottom = _panel.anchor_top
	_panel.offset_left = -330 if on else -380
	_panel.offset_right = 330 if on else 380
	_panel.offset_top = 62 if on else -200
	_panel.offset_bottom = 210 if on else -30
	_panel.grow_vertical = Control.GROW_DIRECTION_END if on else Control.GROW_DIRECTION_BEGIN
	_text.custom_minimum_size.x = 540 if on else 670
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if on else HORIZONTAL_ALIGNMENT_LEFT
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER if on else VERTICAL_ALIGNMENT_TOP


## Le nuage : des bouffées qui gonflent chacune à leur rythme, et trois petites qui montent de la tête du lapin.
func _puff() -> void:
	var t := Time.get_ticks_msec() * 0.001 if Game.motion else 0.0
	var size := _panel.size
	var puffs: Array[Vector3] = []
	for i in 18:
		var a := TAU * i / 18.0
		var at := size / 2.0 + Vector2(cos(a) * size.x * 0.46, sin(a) * size.y * 0.40) + Vector2(sin(t * 0.9 + i), cos(t * 1.1 + i * 1.7)) * 2.5
		puffs.append(Vector3(at.x, at.y, 40.0 + 9.0 * sin(i * 2.4) + 3.5 * sin(t * 1.7 + i * 1.9)))
	var world := get_tree().get_first_node_in_group("world")
	var eye := get_viewport().get_camera_3d()
	# Pas de lapin à l'écran : pas de bouffées vers sa tête.
	var head := Vector2.ZERO
	if world and eye and world.player and world.player.is_visible_in_tree():
		head = eye.unproject_position(world.player.global_position + Vector3.UP * 2.3) - _panel.position
	var foot := Vector2(clampf(head.x, size.x * 0.25, size.x * 0.75), size.y + 34.0)
	for i in 3:
		var at := foot.lerp(head, [0.0, 0.42, 0.8][i]) + Vector2(4.0 * sin(t * 2.0 + i * 1.6), 3.0 * cos(t * 1.6 + i))
		if head.y > size.y + 40.0:
			puffs.append(Vector3(at.x, at.y, [17.0, 11.0, 6.5][i] + 1.2 * sin(t * 2.6 + i)))
	for coat: Array in [[4.0, Ink.DARK], [0.0, Ink.PAPER]]:
		for puff in puffs:
			_cloud.draw_circle(Vector2(puff.x, puff.y), puff.z + coat[0], coat[1])
	_cloud.draw_rect(Rect2(size * 0.08, size * 0.84), Ink.PAPER)


## Pas de bulle, mais quelque chose à lire à l'écran : on attend la même touche.
func linger(copy := "") -> void:
	if active:
		return
	active = true
	_page = Net.next_page()
	if copy:
		_keep("", copy)
	_lines = [""]
	_line = 0
	_text.text = ""
	_text.visible_characters = 0
	_hint.show()
	await finished


## Pose une question avec plusieurs réponses ; renvoie l'index choisi (-1 si Échap).
func ask(speaker: String, question: String, options: PackedStringArray, pitch := 1.0) -> int:
	if active:
		return -1
	_asking = true
	say(speaker, PackedStringArray([question]), pitch)
	# On attend que la question soit entièrement écrite.
	while active and _text.visible_characters < _text.text.length():
		await get_tree().process_frame
	if not active:
		return -1
	_choosing = true
	for b in _choice_buttons:
		b.queue_free()
	_choice_buttons.clear()
	for i in options.size():
		var b := Button.new()
		b.text = options[i]
		b.custom_minimum_size.y = 46
		Ink.style(b, Ink.PAPER, 21)
		b.pressed.connect(func(): _choose(i))
		b.disabled = _led()
		_choices.add_child(b)
		_choice_buttons.append(b)
	_choices.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_choice_buttons[0].grab_focus()
	var idx: int = await chosen
	if idx >= 0 and past:
		past[-1][2] = options[idx]
	return idx


func _keep(who: String, copy: String) -> void:
	past.append([who, copy, ""])
	if past.size() > KEEP:
		past.pop_front()


## Une scène à plusieurs, en ligne : un seul fait avancer, les autres suivent au même moment.
func _led() -> bool:
	return not Net.leading()


func _follow() -> void:
	if Net.passed < _page:
		return
	if _choosing:
		_choose(Net.answers.get(_page, -1))
	elif _asking:
		_text.visible_characters = _text.text.length()
	else:
		_next()


## Celui dont le nom est sur la bulle, ou personne.
func speaker() -> String:
	return _name.text if active else ""


## Fait taire la réplique en cours : la scène est passée.
func hush() -> void:
	if active and not _choosing:
		_close()


func _close() -> void:
	_panel.visible = false
	_asking = false
	_hint.hide()
	active = false
	finished.emit()


func _choose(i: int) -> void:
	if not _choosing:
		return
	Net.turn(_page, i)
	_choosing = false
	_asking = false
	_choices.visible = false
	_panel.visible = false
	active = false
	finished.emit()
	chosen.emit(i)


func _show_line() -> void:
	_page = Net.next_page()
	_keep(_name.text, _lines[_line])
	_text.text = _lines[_line]
	_text.visible_characters = 0
	_shown = 0.0
	_last_count = 0
	# Invisible, mais sa place est gardée : la bulle ne change pas de taille en route.
	_arrow.modulate.a = 0.0
	spoke.emit(_text.text)


func _process(delta: float) -> void:
	if not active:
		_again.hide()
		return
	if _musing:
		_cloud.queue_redraw()
	if _led():
		_follow()
		if not active:
			return
	for b in _choice_buttons:
		if is_instance_valid(b) and b.disabled != _led():
			b.disabled = _led()
	_again.text = Ink.key("relire", "Relire") if not Pad.showing() else "[%s]   Relire" % Game.pad_word("Y")
	_again.show()
	var total := _text.text.length()
	if _text.visible_characters < total:
		_shown += delta * CHARS_PER_SECOND
		var n := mini(int(_shown), total)
		if n != _last_count:
			# Une syllabe toutes les deux lettres, hauteur selon la lettre.
			var every: int = _voice_of.get("every", 2)
			for i in range(_last_count, n):
				var ch := _text.text.unicode_at(i)
				if i % every == 0 and String.chr(ch).strip_edges() != "" and ch > 64:
					if _voice_of:
						# La phrase chante, et monte sur la fin quand c'est une question.
						var tune: float = _voice_of.swing * sin(i * 0.33) + 0.02 * (ch % 5 - 2)
						if _text.text.ends_with("?"):
							tune += 0.25 * smoothstep(0.7, 1.0, float(i) / total)
						_voice.stream = Voice.syllable(_name.text, ch)
						_voice.pitch_scale = 1.0 + tune
					else:
						_voice.stream = _blip
						_voice.pitch_scale = _base_pitch * (0.85 + float(ch % 7) * 0.07)
					_voice.play()
					if i % 4 == 0 or _voice_of:
						syllable.emit()
			_last_count = n
		_text.visible_characters = n
	else:
		_arrow.modulate.a = 1.0 if not _choosing or _led() else 0.0
		for one: Label in [_arrow, _hint]:
			one.text = "%s %s" % [Net.leader(), "répond" if _choosing else "fait avancer"] if _led() else "B" if Pad.showing() else "Appuyer"
			one.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	# Après les champs de texte, qui gardent leur lettre.
	if event.is_action_pressed("relire"):
		get_viewport().set_input_as_handled()
		TalkLog.toggle()


func _input(event: InputEvent) -> void:
	if not active:
		return
	if Pad.face_button(event) == JOY_BUTTON_Y:
		get_viewport().set_input_as_handled()
		TalkLog.toggle()
		return
	if _choosing and _led():
		return
	if _choosing:
		if event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			_choose(-1)
		return
	var advance: bool = event.is_action_pressed("interact") or event.is_action_pressed("jump") \
		or Pad.face_button(event) == JOY_BUTTON_B \
		or (event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER]) \
		or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	if not advance:
		return
	get_viewport().set_input_as_handled()
	if _text.visible_characters < _text.text.length():
		_text.visible_characters = _text.text.length()
		_shown = _text.text.length()
		_last_count = int(_shown)
		return
	if not _led():
		_next()


func _next() -> void:
	Net.turn(_page)
	_line += 1
	if _line >= _lines.size():
		_close()
	else:
		_show_line()


## Petit son court (60 ms) façon voix d'animal, synthétisé une fois au lancement.
func _make_blip() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.06)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var env := sin(PI * float(i) / n)
		# Mélange d'une note et d'une harmonique : timbre de "voix" aiguë.
		var s := (sin(TAU * 420.0 * t) * 0.6 + sin(TAU * 840.0 * t + 0.5) * 0.25 + signf(sin(TAU * 210.0 * t)) * 0.15) * env
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 12000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w
