extends CasinoTable
## Roulette européenne (37 cases, un seul zéro). Mise libre.
## Rouge, noir, pair, impair, manque (1-18), passe (19-36) : la mise est doublée.
## Un numéro plein : 36 fois la mise. Le zéro fait perdre les chances simples.

const ORDER := [0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26]
const REDS := [1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36]
const GREEN := Color("2f8a5a")
const RED := Color("c8343f")
const BLACK := Color("2a2230")
const CHANCES := ["1 à 18", "Pair", "Rouge", "Noir", "Impair", "19 à 36"]
## Côté d'une case du tapis.
const CELL := 50.0

var wheel: Control
var angle := 0.0
var ball := 0.0
var result := -1
## Le pari posé sur le tapis : un numéro, ou une chance simple.
var bet: Variant = "Rouge"
## Les cases du tapis, par pari.
var _cells := {}


func _ready() -> void:
	super._ready()
	header("Roulette", "Pose ton pari sur le tapis, puis lance la bille.")
	var row := _row(34)
	wheel = Control.new()
	wheel.custom_minimum_size = Vector2(320, 320)
	wheel.draw.connect(_draw_wheel)
	row.add_child(wheel)
	# Le tapis : le zéro à gauche, les numéros par colonnes de trois, les chances simples dessous.
	var cloth := Control.new()
	cloth.custom_minimum_size = Vector2(13 * CELL, 4.3 * CELL)
	cloth.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(cloth)
	_cell(cloth, 0, Rect2(0, 0, 1, 3))
	for n in range(1, 37):
		_cell(cloth, n, Rect2(1 + (n - 1) / 3, 2 - (n - 1) % 3, 1, 1))
	for i in CHANCES.size():
		_cell(cloth, CHANCES[i], Rect2(1 + 2 * i, 3.15, 2, 1.1))
	bet_bar("Lancer la bille")
	choose(bet)


func _cell(cloth: Control, what: Variant, at: Rect2) -> void:
	var b := Button.new()
	b.text = str(what)
	b.position = at.position * CELL
	b.size = at.size * CELL
	b.add_theme_font_size_override("font_size", 21)
	b.add_theme_stylebox_override("focus", Ink.focus_box())
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(choose.bind(what))
	cloth.add_child(b)
	_cells[what] = b


## Pose le pari : sa case devient dorée. hit : le numéro sorti, qui devient blanc.
func choose(what: Variant, hit := -1) -> void:
	if busy:
		return
	bet = what
	for one: Variant in _cells:
		var tint := _color_of(one) if one is int else RED if one == "Rouge" else BLACK if one == "Noir" else Color("3f6f58")
		var light: bool = one is int and one == hit
		var mine: bool = typeof(one) == typeof(bet) and one == bet
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var box := Ink.box(Color.WHITE if light else Ink.GOLD if mine else tint.lightened(0.2) if state == "hover" else tint, Color("ffe14d") if mine else Color("f3e3c0"), 4 if mine else 2, 0)
			box.set_corner_radius_all(4)
			box.set_content_margin_all(0)
			_cells[one].add_theme_stylebox_override(state, box)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			_cells[one].add_theme_color_override(state, Ink.DARK if mine or light else Color.WHITE)
	if hit < 0:
		say_promise()


func promise() -> String:
	return "%s, une chance sur %d :  +%s \ue000" % ["Le %d" % bet if bet is int else bet, 37 if bet is int else 2, Ink.short(stake * (35 if bet is int else 1))]


func play() -> void:
	spin()


## Ce que rend la mise si ce numéro sort.
func _payout(n: int) -> int:
	if bet is int:
		return stake * 36 if n == bet else 0
	var won := false
	match bet:
		"Rouge": won = n in REDS
		"Noir": won = n != 0 and not n in REDS
		"Pair": won = n != 0 and n % 2 == 0
		"Impair": won = n % 2 == 1
		"1 à 18": won = n >= 1 and n <= 18
		"19 à 36": won = n >= 19
	return stake * 2 if won else 0


func _color_of(n: int) -> Color:
	return GREEN if n == 0 else RED if n in REDS else BLACK


func spin() -> void:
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
	settle(_payout(result), "%d %s !" % [result, "vert" if result == 0 else "rouge" if result in REDS else "noir"])
	choose(bet, result)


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
