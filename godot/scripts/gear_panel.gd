class_name GearPanel
extends Control
## Arme en main et appât choisi, en bas à droite.

const WIDTH := 262.0
const HEIGHT := 119.0

var _count: Label
var _title: Label
## Ce qui reste de la trempe de la forge.
var _fire: Label
var _view: Control
var _bait: TextureRect
var _shown := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_BOTTOM_RIGHT)
	offset_left = -WIDTH - 24
	offset_top = -HEIGHT - 20
	offset_right = -24
	offset_bottom = -20
	Ink.scrap(self, 0, 18, WIDTH, HEIGHT - 18)
	_bait = Ink.sticker(self, Baits.icon(Baits.FREE), 128, 32, 48)
	# Mêmes chiffres que les écailles, en haut à gauche.
	_count = Ink.label(self, "", 24, Ink.RUST)
	Ink.place(_count, 182, 40, 74, 30)
	_fire = Ink.label(self, "", 14, Color("d8321c"))
	Ink.place(_fire, 182, 67, 74, 20)
	_title = Ink.label(self, "", 14, Ink.INK)
	_title.position = Vector2(16, 91)
	Game.changed.connect(refresh)
	refresh()


func refresh() -> void:
	modulate.a = 0.0 if Game.weapon.is_empty() else 1.0
	if Game.weapon.is_empty():
		return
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
	_title.text = "%s   Niv. %d" % [Weapons.LIST[Game.weapon].name, level]
	_fire.text = "Feu x%d" % Game.flame if Game.flame else ""
	_bait.texture = load(Baits.icon(Game.bait))
	# Les miettes ne se comptent pas.
	_count.text = "" if Game.bait == Baits.FREE else "x%d" % int(Game.baits.get(Game.bait, 0))
