class_name AmmoPanel
extends Control
## Arme en main et munitions restantes, en bas à droite : toujours là, au village comme à la pêche.

const WIDTH := 262.0
const HEIGHT := 112.0
const LOW := 5
const ROUND := preload("res://assets/ui/icons/round.png")
const SPECIAL := preload("res://assets/ui/icons/special.png")

var charged := false
var _card: Panel
var _count: Label
var _title: Label
var _extra: Label
var _view: Control
var _ink: Control
var _shown := ""
var _last := -1
var _clock := 0.0
var _kick := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_BOTTOM_RIGHT)
	offset_left = -WIDTH - 24
	offset_top = -HEIGHT - 20
	offset_right = -24
	offset_bottom = -20
	_card = Ink.panel(self, 0, 18, WIDTH, HEIGHT - 18, Color(0.10, 0.13, 0.17, 0.90), Color("0d0a0c"))
	_count = Ink.label(self, "", 52, Ink.PAPER, HORIZONTAL_ALIGNMENT_RIGHT)
	Ink.place(_count, 112, 22, 134, 62)
	Ink.stroke(_count, 14)
	_title = Ink.label(self, "", 13, Ink.GOLD)
	_title.position = Vector2(14, 88)
	Ink.stroke(_title, 6)
	_extra = Ink.label(self, "", 15, Color("9ff3e4"), HORIZONTAL_ALIGNMENT_RIGHT)
	Ink.place(_extra, 150, 86, 96, 20)
	Ink.stroke(_extra, 6)
	# Par-dessus la plaque et les textes.
	_ink = Control.new()
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink.texture_filter = TEXTURE_FILTER_NEAREST
	_ink.draw.connect(_paint)
	add_child(_ink)
	Game.changed.connect(refresh)
	refresh()


func refresh() -> void:
	var level := Weapons.level(Game.weapon)
	var look := "%s%d" % [Game.weapon, Weapons.skin(Game.weapon, level)]
	if look != _shown:
		_shown = look
		if _view:
			_view.queue_free()
		_view = Weapons.icon(Game.weapon, level, Vector2i(116, 84))
		add_child(_view)
		_view.position = Vector2(-2, 4)
		move_child(_view, 1)
	var free: bool = Weapons.LIST[Game.weapon].ammo == 0
	_count.text = "" if free else str(Game.ammo)
	_title.text = "Spéciale chargée !" if charged else "%s  •  Niv. %d" % [Weapons.LIST[Game.weapon].kind, level]
	_extra.text = "" if free else str(Game.specials)
	if _last >= 0 and Game.ammo != _last:
		_kick = 1.0
	_last = Game.ammo
	_ink.queue_redraw()


func _process(delta: float) -> void:
	_clock += delta
	_kick = move_toward(_kick, 0.0, delta * 5.0)
	var low: bool = Game.ammo <= LOW and Weapons.LIST[Game.weapon].ammo > 0
	var beat := 0.5 + 0.5 * sin(_clock * 7.0)
	_count.add_theme_color_override("font_color", Color("ff6a55").lerp(Color("ffd0b8"), beat) if low else Ink.PAPER)
	_count.pivot_offset = Vector2(134, 34)
	_count.scale = Vector2.ONE * (1.0 + 0.22 * _kick + (0.05 * beat if low else 0.0))
	_card.self_modulate = Color.WHITE.lerp(Color(2.4, 0.9, 0.9), beat * 0.6) if low else Color.WHITE


func _paint() -> void:
	if Weapons.LIST[Game.weapon].ammo == 0:
		# Pas de munitions à compter : le signe infini, au feutre.
		for pass_: Array in [[13.0, Color("0d0a0c")], [6.0, Ink.PAPER]]:
			var loop := PackedVector2Array()
			for i in 41:
				var a := TAU * i / 40.0
				loop.append(Vector2(196, 56) + Vector2(cos(a) * 34.0, sin(a) * cos(a) * 34.0) / (1.0 + sin(a) * sin(a) * 0.5))
			_ink.draw_polyline(loop, pass_[1], pass_[0], true)
		return
	# Le chargeur : une cartouche dessinée par tir, douze au plus.
	for i in 12:
		var at := Vector2(108 + i * 12, 0)
		_ink.draw_texture_rect(ROUND, Rect2(at, Vector2(11, 18)), false, Color.WHITE if i < Game.ammo else Color(0.1, 0.1, 0.14, 0.45))
	_ink.draw_texture_rect(SPECIAL, Rect2(_extra.position.x + 96 - 24 - _extra.get_theme_font("font").get_string_size(_extra.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x, 84, 21, 21), false)
