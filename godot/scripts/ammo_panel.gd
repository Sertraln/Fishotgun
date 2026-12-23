class_name AmmoPanel
extends Control
## Arme en main, tirs normaux et cartouches rares, en bas à droite : toujours là, au village comme à la pêche.

const WIDTH := 262.0
const HEIGHT := 119.0
const LOW := 5

var charged := false
var _card: Panel
var _count: Label
var _title: Label
var _extra: Label
var _view: Control
## Signe infini de la lance, à la place du nombre.
var _ink: Control
var _ammo: Control
var _special: Control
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
	_card = Ink.scrap(self, 0, 18, WIDTH, HEIGHT - 18)
	# Mêmes chiffres que les écailles, en haut à gauche.
	_ammo = Ink.sticker(self, "res://assets/ui/icons/ammo.png", 126, 27, 32)
	_count = Ink.label(self, "", 24, Ink.RUST)
	Ink.place(_count, 166, 27, 84, 30)
	_special = Ink.sticker(self, "res://assets/ui/icons/special.png", 126, 58, 32)
	_extra = Ink.label(self, "", 24, Ink.BLUE)
	Ink.place(_extra, 166, 58, 84, 30)
	_title = Ink.label(self, "", 14, Ink.INK)
	_title.position = Vector2(16, 91)
	# Par-dessus la plaque et les textes.
	_ink = Control.new()
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	_extra.text = str(Game.specials)
	# La lance ne tire pas de cartouches : elles restent comptées, mais passées.
	_extra.modulate.a = 0.4 if free else 1.0
	_special.modulate.a = _extra.modulate.a
	_ammo.visible = not free
	if _last >= 0 and Game.ammo != _last:
		_kick = 1.0
	_last = Game.ammo
	_ink.queue_redraw()


func _process(delta: float) -> void:
	_clock += delta
	_kick = move_toward(_kick, 0.0, delta * 5.0)
	var low: bool = Game.ammo <= LOW and Weapons.LIST[Game.weapon].ammo > 0
	var beat := 0.5 + 0.5 * sin(_clock * 7.0)
	_count.add_theme_color_override("font_color", Color("c8321f").lerp(Color("7a2016"), beat) if low else Ink.RUST)
	_count.pivot_offset = Vector2(20, 15)
	_count.scale = Vector2.ONE * (1.0 + 0.22 * _kick + (0.05 * beat if low else 0.0))
	_card.self_modulate = Color.WHITE.lerp(Color(1.0, 0.62, 0.52), beat * 0.7) if low else Color.WHITE


func _paint() -> void:
	if Weapons.LIST[Game.weapon].ammo > 0:
		return
	# Pas de munitions à compter : le signe infini, au feutre.
	var loop := PackedVector2Array()
	for i in 41:
		var a := TAU * i / 40.0
		loop.append(Vector2(156, 43) + Vector2(cos(a) * 24.0, sin(a) * cos(a) * 24.0) / (1.0 + sin(a) * sin(a) * 0.5))
	_ink.draw_polyline(loop, Ink.RUST, 5.0, true)
