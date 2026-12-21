extends CasinoTable
## Roulette européenne (37 cases, un seul zéro). Mise libre.
## Rouge, noir, pair, impair, manque (1-18), passe (19-36) : la mise est doublée.
## Un numéro plein : 36 fois la mise. Le zéro fait perdre les chances simples.

const ORDER := [0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26]
const REDS := [1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36]
const GREEN := Color("2f8a5a")
const RED := Color("c8343f")
const BLACK := Color("2a2230")

var wheel: Control
var angle := 0.0
var ball := 0.0
var result := -1
var number := 17
var _number_label: Label


func _ready() -> void:
	super._ready()
	header("Roulette des Magouilles", "Mise ce que tu veux  •  Chances simples ×2  •  Numéro plein ×36")
	wheel = Control.new()
	wheel.custom_minimum_size = Vector2(290, 290)
	wheel.draw.connect(_draw_wheel)
	var holder := CenterContainer.new()
	holder.add_child(wheel)
	body.add_child(holder)
	bet_bar()
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	body.add_child(row)
	for kind in ["Rouge", "Noir", "Pair", "Impair", "1 à 18", "19 à 36"]:
		var b := play_button(kind, 112)
		b.pressed.connect(func(): spin(kind))
		row.add_child(b)
	var pick := HBoxContainer.new()
	pick.alignment = BoxContainer.ALIGNMENT_CENTER
	pick.add_theme_constant_override("separation", 8)
	body.add_child(pick)
	var minus := _button("<", Ink.MINT, 50)
	minus.pressed.connect(func(): _set_number(number - 1))
	pick.add_child(minus)
	_number_label = _label("", 26, Color.WHITE)
	_number_label.custom_minimum_size.x = 70
	pick.add_child(_number_label)
	var plus := _button(">", Ink.MINT, 50)
	plus.pressed.connect(func(): _set_number(number + 1))
	pick.add_child(plus)
	var on_number := play_button("Miser sur ce numéro", 260)
	on_number.pressed.connect(func(): spin("numéro"))
	pick.add_child(on_number)
	_set_number(number)
	footer()
	info.text = "Choisis ta mise, puis une couleur, une parité ou un numéro."


func _set_number(n: int) -> void:
	number = posmod(n, 37)
	_number_label.text = str(number)
	_number_label.add_theme_color_override("font_color", Color("e8e0ee") if _color_of(number) == BLACK else _color_of(number).lightened(0.35))


func _color_of(n: int) -> Color:
	return GREEN if n == 0 else RED if n in REDS else BLACK


func spin(kind: String) -> void:
	if not take_stake():
		return
	Music.sfx("lever")
	info.text = "Les jeux sont faits, rien ne va plus..."
	result = randi() % 37
	# La roue tourne dans un sens, la bille dans l'autre, puis tombe dans sa case.
	var slot := TAU / 37.0
	var target_ball := float(ORDER.find(result)) * slot
	var start_angle := angle
	var tw := create_tween().set_parallel()
	tw.tween_method(_turn_wheel, start_angle, start_angle + TAU * 3.0, 4.0).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_method(_roll_ball, fposmod(ball, TAU) + TAU * 6.0, target_ball, 4.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished
	var win := 0
	match kind:
		"Rouge": win = stake * 2 if result in REDS else 0
		"Noir": win = stake * 2 if result != 0 and not result in REDS else 0
		"Pair": win = stake * 2 if result != 0 and result % 2 == 0 else 0
		"Impair": win = stake * 2 if result % 2 == 1 else 0
		"1 à 18": win = stake * 2 if result >= 1 and result <= 18 else 0
		"19 à 36": win = stake * 2 if result >= 19 else 0
		"numéro": win = stake * 36 if result == number else 0
	var color_name := "vert" if result == 0 else "rouge" if result in REDS else "noir"
	var message := "%d %s  •  " % [result, color_name]
	message += ("Gagné ! +%d écailles nettes" % (win - stake)) if win > 0 else ("Perdu, −%d écailles" % stake)
	settle(win, message)


func _turn_wheel(a: float) -> void:
	angle = a
	wheel.queue_redraw()


func _roll_ball(b: float) -> void:
	ball = b
	wheel.queue_redraw()


func _draw_wheel() -> void:
	var c := wheel.size / 2.0
	var r := minf(c.x, c.y) - 4.0
	var slot := TAU / 37.0
	wheel.draw_circle(c, r + 4.0, Color("ffcd68"))
	for i in 37:
		var a0 := angle + i * slot - PI / 2.0 - slot / 2.0
		var pts := PackedVector2Array([c])
		for k in 5:
			var a := a0 + slot * k / 4.0
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		wheel.draw_colored_polygon(pts, _color_of(ORDER[i]))
		var mid := a0 + slot / 2.0
		var at := c + Vector2(cos(mid), sin(mid)) * (r - 16.0)
		# Numéro tourné avec sa case, assez large pour deux chiffres.
		wheel.draw_set_transform(at, mid + PI / 2.0)
		wheel.draw_string(ThemeDB.fallback_font, Vector2(-15, 4), str(ORDER[i]), HORIZONTAL_ALIGNMENT_CENTER, 30, 12, Color.WHITE)
		wheel.draw_set_transform(Vector2.ZERO)
	wheel.draw_circle(c, r * 0.62, Color("6e3b2d"))
	wheel.draw_circle(c, r * 0.5, Color("ffcd68"))
	wheel.draw_circle(c, r * 0.12, Color("6e3b2d"))
	for k in 4:
		var a := angle + k * PI / 2.0
		wheel.draw_line(c, c + Vector2(cos(a), sin(a)) * r * 0.5, Color("6e3b2d"), 6.0)
	# Bille : sa position est comptée dans le repère de la roue.
	var b := angle + ball - PI / 2.0
	wheel.draw_circle(c + Vector2(cos(b), sin(b)) * (r - 34.0), 8.0, Color.WHITE)
