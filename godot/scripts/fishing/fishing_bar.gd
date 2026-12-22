class_name FishingBar
extends Control
## Barre du bas pendant la pêche, à la Doom : vie du poisson, tête du lapin, précision,
## puis la place de la plaque des munitions (AmmoPanel). Le lapin a trois émotions (calme, joie,
## peur) et suit le viseur des yeux tant qu'il est calme. Les visages sont des rendus
## de face de la tête du modèle 3D, avec sa texture redessinée par émotion.

const TEXEL := 3.0
const HEIGHT := 102.0
## Marge aux bords, espace entre les groupes, taille des étiquettes et des jauges.
const MARGIN := 36.0
const GAP := 30.0
## Largeur laissée à droite pour l'arme et ses munitions.
const ASIDE := AmmoPanel.WIDTH + 36.0
const ICON := 64.0
const THICK := 27.0
const FACES := {
	"calme": preload("res://assets/ui/peche/lapin_calme.png"),
	"gauche": preload("res://assets/ui/peche/lapin_calme_gauche.png"),
	"droite": preload("res://assets/ui/peche/lapin_calme_droite.png"),
	"joie": preload("res://assets/ui/peche/lapin_joie.png"),
	"peur": preload("res://assets/ui/peche/lapin_peur.png"),
}
## Largeur de la niche du lapin.
const NICHE := 84.0
const DROP := preload("res://assets/ui/peche/goutte.png")
const PLANKS := preload("res://assets/ui/peche/bois.png")

var life: Gauge
var precision: Gauge
var _face: TextureRect
var _drop: TextureRect
var _sweat := 0.0
var _mood := ""
var _hop := 0.0
var _glee := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	offset_top = -HEIGHT
	life = _gauge("vie")
	precision = _gauge("precision")
	_face = TextureRect.new()
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.texture = FACES.calme
	_face.size = _face.texture.get_size()
	_face.pivot_offset = _face.size * 0.5
	add_child(_face)
	_drop = TextureRect.new()
	_drop.texture = DROP
	_drop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_drop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_drop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drop.size = DROP.get_size() * 2.0
	_drop.visible = false
	_face.add_child(_drop)
	resized.connect(_arrange)
	_arrange()


func _gauge(icon: String) -> Gauge:
	var g := Gauge.new()
	g.custom_minimum_size = Vector2.ZERO
	add_child(g)
	Ink.sticker(g, "res://assets/ui/icones/%s.png" % icon, -ICON - 3, (THICK - ICON) * 0.5, ICON)
	return g


func _arrange() -> void:
	var middle := _middle()
	var axis := 6 + (HEIGHT - 6) * 0.5
	# De chaque côté de la niche : un espace, l'icône, la jauge.
	var from := MARGIN + ICON + 3
	var wide := snappedf(middle - NICHE * 0.5 - GAP - from, TEXEL)
	Ink.place(life, from, roundf(axis - THICK * 0.5), wide, THICK)
	Ink.place(precision, middle + NICHE * 0.5 + GAP + ICON + 3, roundf(axis - THICK * 0.5), wide - GAP, THICK)
	_face.position = _rest()
	queue_redraw()


## Axe de la barre : le milieu de la place qui reste à gauche des munitions.
func _middle() -> float:
	return snappedf((size.x - ASIDE) * 0.5, TEXEL)


func _px(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(x, y, w, h), c)


## Planches de bois, avec une niche sombre derrière la tête du lapin.
func _draw() -> void:
	var tile := PLANKS.get_size() * TEXEL
	for i in ceili(size.x / tile.x):
		draw_texture_rect(PLANKS, Rect2(i * tile.x, 0, tile.x, tile.y), false)
	var left := _middle() - NICHE * 0.5
	_px(left - 6, 0, NICHE + 12, HEIGHT, Gauge.EDGE)
	_px(left, 6, NICHE, HEIGHT - 6, Color("3e7167"))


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
	var lift := sin(_hop * PI) * 6.0 if Game.motion else 0.0
	# La peur fait trembler un peu la tête.
	var shiver := sin(Time.get_ticks_msec() * 0.06) if mood == "peur" and Game.motion else 0.0
	_face.rotation = shiver * 0.025
	_face.position = _rest() + Vector2(shiver * 1.5, -lift)
	_drip(delta, mood == "peur")


## Goutte de sueur sur la tempe : elle perle, coule un peu, puis s'efface.
func _drip(delta: float, scared: bool) -> void:
	_drop.visible = scared
	_sweat = fmod(_sweat + delta / 1.4, 1.0) if scared and Game.motion else 0.0
	var slide := smoothstep(0.35, 1.0, _sweat) * 12.0
	_drop.position = Vector2(_face.size.x - 12, 31 + roundf(slide))
	_drop.modulate.a = 1.0 - smoothstep(0.85, 1.0, _sweat)


## Place de la tête, au milieu de sa niche.
func _rest() -> Vector2:
	return Vector2(_middle() - _face.size.x * 0.5, 6 + (HEIGHT - 6 - _face.size.y) * 0.5).round()
