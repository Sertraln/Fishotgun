class_name LakeCard
extends Control
## Pendant la présentation du FishoBus : les ??? se retournent en nom du lac, lettre par lettre,
## à côté d'un bout de carte qui reprend ses couleurs.

var _turn := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func reveal(lake: int) -> void:
	Ink.place(self, get_viewport_rect().size.x / 2.0 - 340, 26, 680, 178)
	pivot_offset = size / 2.0
	var plate := Ink.panel(self, 30, 14, 620, 150, Ink.NAVY, Ink.GOLD)
	var frame := Ink.panel(plate, 10, 10, 130, 130, Ink.NAVY, Ink.PAPER)
	var chart := preload("res://scripts/lake_map.gd").new()
	chart.mini = true
	chart.bare = true
	chart.player_pos = FishDB.LAKES[lake][2]
	frame.add_child(chart)
	Ink.place(chart, 5, 5, 120, 120)
	Ink.place(Ink.label(plate, "ZONE DÉBLOQUÉE", 19, Ink.MINT, HORIZONTAL_ALIGNMENT_CENTER), 140, 22, 480, 26)
	var copy: String = FishDB.LAKES[lake][0]
	var font := get_theme_default_font()
	var x := 380.0 - font.get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1, 42).x / 2.0
	Music.sfx("catch")
	var pace := 0.06 if Game.motion else 0.0
	for i in copy.length():
		var width := font.get_string_size(copy[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 42).x
		var letter := Ink.label(plate, "?" if copy[i] != " " else " ", 42, Ink.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		Ink.stroke(letter, 8)
		Ink.place(letter, x, 58, width, 56)
		letter.pivot_offset = letter.size / 2.0
		x += width
		var flip := letter.create_tween()
		flip.tween_interval(0.55 + i * pace)
		flip.tween_property(letter, "scale:x", 0.0, 0.09)
		flip.tween_callback(func():
			letter.text = copy[i]
			letter.add_theme_color_override("font_color", Ink.PAPER)
			Music.cue(520 + i * 34, 1.2))
		flip.tween_property(letter, "scale:x", 1.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if Game.motion:
		scale = Vector2(0.2, 0.0)
		create_tween().tween_property(self, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	chart.uncover([lake])


func leave() -> void:
	var out := create_tween()
	out.tween_property(self, "position:y", -200.0, 0.3 if Game.motion else 0.01).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	out.tween_callback(queue_free)


func _process(delta: float) -> void:
	_turn += delta * 0.35
	queue_redraw()


func _draw() -> void:
	for i in 18:
		var ray := Vector2.from_angle(TAU * i / 18.0 + _turn)
		var tip := size / 2.0 + ray * Vector2(400, 150)
		draw_colored_polygon(PackedVector2Array([size / 2.0, tip + ray.orthogonal() * 22, tip - ray.orthogonal() * 22]), Color(Ink.GOLD, 0.20))
