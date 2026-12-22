class_name FishingBar
extends Control
## Barre du bas pendant la pêche, à la Doom : munitions, vie du poisson, tête du
## lapin, précision, munitions spéciales. Le lapin a trois émotions (calme, joie,
## peur) et suit le viseur des yeux tant qu'il est calme.

const TEXEL := 3.0
const HEIGHT := 102.0
const FACE := 150.0
const SHELLS := 228.0
const FACES := {
	"calme": preload("res://assets/ui/peche/lapin_calme.png"),
	"gauche": preload("res://assets/ui/peche/lapin_calme_gauche.png"),
	"droite": preload("res://assets/ui/peche/lapin_calme_droite.png"),
	"joie": preload("res://assets/ui/peche/lapin_joie.png"),
	"peur": preload("res://assets/ui/peche/lapin_peur.png"),
}
const PAPER := preload("res://assets/ui/carnet/label.png")
const PLAIN := Color("fbf3dc")

var life: Gauge
var precision: Gauge
var _ammo: Label
var _specials: Label
var _key: Label
var _ammo_cell: Panel
var _special_cell: Panel
var _face: TextureRect
var _mood := ""
var _hop := 0.0
var _glee := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	offset_top = -HEIGHT
	_ammo_cell = _cell()
	_ammo = _count(_ammo_cell, "munition")
	_special_cell = _cell()
	_specials = _count(_special_cell, "munition_speciale")
	_key = Ink.label(_special_cell, "", 15, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	var cap := StyleBoxFlat.new()
	cap.bg_color = Gauge.EDGE
	cap.set_content_margin_all(2)
	cap.content_margin_left = 7
	cap.content_margin_right = 7
	_key.add_theme_stylebox_override("normal", cap)
	life = _gauge("vie")
	precision = _gauge("precision")
	_face = TextureRect.new()
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.size = Vector2(48, 56) * TEXEL
	add_child(_face)
	resized.connect(_arrange)
	_arrange()


func _cell() -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(p)
	return p


func _count(cell: Panel, icon: String) -> Label:
	var l := Ink.label(cell, "", 46, Ink.DARK, HORIZONTAL_ALIGNMENT_RIGHT)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Ink.place(l, 8, 0, 104, 72)
	Ink.sticker(cell, "res://assets/ui/icones/%s.png" % icon, 112, -12, 96)
	return l


func _gauge(icon: String) -> Gauge:
	var g := Gauge.new()
	g.custom_minimum_size = Vector2.ZERO
	add_child(g)
	Ink.sticker(g, "res://assets/ui/icones/%s.png" % icon, -84, -27, 96)
	return g


func _arrange() -> void:
	Ink.place(_ammo_cell, 15, 15, SHELLS - 18, 72)
	Ink.place(_special_cell, size.x - SHELLS + 3, 15, SHELLS - 18, 72)
	var middle := snappedf(size.x * 0.5, TEXEL)
	var wide := snappedf(middle - FACE * 0.5 - SHELLS - 102.0, TEXEL)
	for pair in [[life, SHELLS + 84.0], [precision, middle + FACE * 0.5 + 87.0]]:
		var g: Gauge = pair[0]
		Ink.place(g, pair[1], 30, wide, 42)
	_face.position = Vector2(middle - _face.size.x * 0.5, HEIGHT - _face.size.y - 6)
	queue_redraw()


func _px(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(x, y, w, h), c)


## Longue planche de bois, avec une niche sombre derrière la tête du lapin.
func _draw() -> void:
	var w := size.x
	_px(0, 0, w, HEIGHT, Gauge.EDGE)
	_px(0, 3, w, HEIGHT - 3, Gauge.WOOD[1])
	_px(0, 3, w, 3, Gauge.WOOD[0])
	for y in [36.0, 69.0]:
		_px(0, y, w, 3, Gauge.WOOD[2])
	for i in int(w / 51.0) + 1:
		var x := i * 51.0
		for r in 3:
			var shift := fmod(i * 27.0 + r * 21.0, 48.0)
			_px(x + shift, 15 + r * 33.0, 24, 3, Gauge.WOOD[2])
			_px(x + shift + 9, 21 + r * 33.0, 12, 3, Gauge.WOOD[0])
	var left := snappedf(w * 0.5, TEXEL) - FACE * 0.5
	_px(left - 3, 0, FACE + 6, HEIGHT, Gauge.EDGE)
	_px(left, 3, FACE, HEIGHT - 3, Color("3e7167"))
	_px(left, 3, FACE, 6, Color("2c5650"))
	_px(left, 9, 6, HEIGHT - 9, Color("2c5650"))
	# Clous aux coins des planches.
	for x in [6.0, SHELLS + 3.0, left - 12.0, left + FACE + 6.0, w - SHELLS - 6.0, w - 9.0]:
		_px(x, 9, 3, 3, Gauge.EDGE)
		_px(x, HEIGHT - 12, 3, 3, Gauge.EDGE)


## La munition qui partira au prochain tir est dorée.
func show_stock(charged: bool) -> void:
	_ammo.text = str(Game.ammo)
	_specials.text = str(Game.specials)
	_key.text = Game.key_name("special")
	_key.size = Vector2.ZERO
	_key.position = Vector2(6, 6)
	_ammo_cell.add_theme_stylebox_override("panel", Ink.worn(PAPER, PLAIN if charged else Ink.GOLD, 5))
	_special_cell.add_theme_stylebox_override("panel", Ink.worn(PAPER, Ink.GOLD if charged else PLAIN, 5))


## Un tir qui touche : le lapin est content un instant.
func cheer() -> void:
	_glee = 0.7


## aim : position du viseur ; worried et happy viennent du combat.
func update_face(delta: float, aim: Vector2, worried: bool, happy: bool) -> void:
	_glee = maxf(0.0, _glee - delta)
	var side := aim.x - size.x * 0.5
	var mood := "peur" if worried else "joie" if happy or _glee > 0.0 else "gauche" if side < -170 else "droite" if side > 170 else "calme"
	if mood != _mood:
		# Petit sursaut quand l'émotion change, pas quand le regard bouge.
		if mood in ["joie", "peur"]:
			_hop = 1.0
		_mood = mood
		_face.texture = FACES[mood]
	_hop = move_toward(_hop, 0.0, delta * 5.0)
	var lift := sin(_hop * PI) * 9.0 if Game.motion else 0.0
	var shake := (roundf(sin(Time.get_ticks_msec() * 0.045)) * TEXEL) if mood == "peur" and Game.motion else 0.0
	_face.position = Vector2(snappedf(size.x * 0.5, TEXEL) - _face.size.x * 0.5 + shake, HEIGHT - _face.size.y - 6 - snappedf(lift, TEXEL))
