class_name SkyBadge
extends Control
## En bas à gauche : le temps qu'il fait dans une petite fenêtre animée (shaders/weather.gdshader),
## puis le jour et l'heure.

const SIDE := 92.0

var world: Node3D
var clock: Label
var day: Label
var _paint := ShaderMaterial.new()
var _night := -1.0
var _wet := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_BOTTOM_LEFT)
	offset_left = 22
	offset_top = -SIDE - 22
	offset_right = 22 + SIDE + 132
	offset_bottom = -22
	var sheet := Ink.scrap(self, SIDE - 16, 14, 128, SIDE - 28)
	day = Ink.label(sheet, "", 17, Ink.INK)
	day.position = Vector2(28, 7)
	clock = Ink.label(sheet, "", 24, Ink.RUST)
	clock.position = Vector2(28, 26)
	var view := ColorRect.new()
	view.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(view)
	Ink.place(view, 0, 0, SIDE, SIDE)
	_paint.shader = preload("res://shaders/weather.gdshader")
	view.material = _paint


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var sky: DayNight = world.day_night
	# Une heure sautée ou une averse commandée arrivent en douceur ici aussi.
	var ease_in := 1.0 - exp(-1.6 * delta) if _night >= 0.0 else 1.0
	_night = lerpf(maxf(_night, 0.0), sky.night, ease_in)
	_wet = lerpf(_wet, sky.sky.wet, ease_in)
	_paint.set_shader_parameter("night", _night)
	_paint.set_shader_parameter("wet", _wet)
	_paint.set_shader_parameter("alive", 1.0 if Game.motion else 0.0)
	day.text = "Jour %d" % Game.day
	clock.text = time_text()


static func time_text() -> String:
	return "%02d:%02d" % [int(Game.time_of_day), int(fmod(Game.time_of_day, 1.0) * 60.0)]
