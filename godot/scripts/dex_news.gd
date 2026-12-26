class_name DexNews
extends Control
## Une espèce de plus : son autocollant bondit du Fishodex et reste collé au coin du livre, avec quelques éclats.
## Une languette « Nouveau ! » se déroule derrière lui, puis se range. Ouvrir le Fishodex fait tout disparaître.

const SIDE := 84.0
const PIN := Vector2(38, -24)
## Temps de lecture de la languette.
const TOLD := 4.5

var _fish: TextureRect
var _strip: Label
var _shown := 0
var _clock := 0.0
var _left := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_strip = Ink.label(self, "", 17, Ink.RUST)
	var paper := Ink.worn(Ink.LABEL, Ink.CARD, 5)
	paper.set_content_margin_all(9)
	paper.content_margin_left = 50
	paper.content_margin_right = 16
	_strip.add_theme_stylebox_override("normal", paper)
	_strip.position = PIN + Vector2(SIDE * 0.5, 24)
	_strip.pivot_offset.y = 20
	_strip.rotation = -0.05
	hide()


func _process(delta: float) -> void:
	if get_tree().paused or not (get_parent() as Control).is_visible_in_tree():
		return
	if Game.fresh.size() > _shown:
		_leap()
	elif Game.fresh.is_empty() and _shown:
		_shown = 0
		hide()
	if not visible:
		return
	_clock += delta
	_left -= delta
	if _left < 0.0 and _strip.visible:
		_left = INF
		var roll := create_tween()
		roll.tween_property(_strip, "scale:x", 0.0, 0.2 if Game.motion else 0.01)
		roll.tween_callback(_strip.hide)
	if Game.motion:
		_fish.rotation = 0.10 * sin(_clock * 2.1) - 0.08
	queue_redraw()


## Le dernier poisson saute hors du livre.
func _leap() -> void:
	_shown = Game.fresh.size()
	var index := FishDB.index_of(Game.fresh.back())
	if _fish:
		_fish.queue_free()
	_fish = Ink.sticker(self, FishDB.image_path(index), PIN.x, PIN.y, SIDE)
	Ink.fish_sticker(_fish, index, SIDE, 1.12)
	_fish.pivot_offset = Vector2.ONE * SIDE / 2.0
	_strip.text = "Nouveau !" if _shown == 1 else "%d nouveaux !" % _shown
	_strip.reset_size()
	_strip.scale.x = 0.0
	_strip.show()
	_left = TOLD
	show()
	Music.sfx("catch")
	if not Game.motion:
		_strip.scale.x = 1.0
		return
	var book := get_parent() as Control
	var hop := create_tween()
	hop.tween_property(book, "scale", Vector2(1.10, 0.88), 0.09)
	hop.tween_property(book, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	var from := Vector2(42, 48) - _fish.pivot_offset
	_fish.scale = Vector2.ONE * 0.2
	var jump := create_tween().set_parallel()
	jump.tween_method(func(t: float): _fish.position = from.lerp(PIN, t) - Vector2(0, 46.0 * sin(PI * t)), 0.0, 1.0, 0.5).set_trans(Tween.TRANS_SINE)
	jump.tween_property(_fish, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	jump.tween_property(_strip, "scale:x", 1.0, 0.28).set_delay(0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Trois étoiles, en gros pixels, qui s'allument chacun leur tour.
func _draw() -> void:
	for i in 3:
		var beat := maxf(0.0, sin(_clock * 2.6 - i * 2.1)) if Game.motion else 1.0
		var arm := roundf(beat * 3.0) * 3.0
		if arm < 3.0:
			continue
		var at := PIN + Vector2.ONE * SIDE / 2.0 + [Vector2(-38, -10), Vector2(33, -20), Vector2(-20, 33)][i] as Vector2
		for grown: float in [2.0, 0.0]:
			var ink: Color = Ink.DARK if grown else Ink.GOLD
			draw_rect(Rect2(at - Vector2(arm, 1.5) - Vector2.ONE * grown, Vector2(arm * 2.0, 3.0) + Vector2.ONE * grown * 2.0), ink)
			draw_rect(Rect2(at - Vector2(1.5, arm) - Vector2.ONE * grown, Vector2(3.0, arm * 2.0) + Vector2.ONE * grown * 2.0), ink)
			# Un cœur plus large : une étoile, pas un « + ».
			var heart := arm / 2.0 + grown
			draw_rect(Rect2(at - Vector2.ONE * heart, Vector2.ONE * heart * 2.0), ink)
