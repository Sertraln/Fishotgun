extends CanvasLayer
## Transition en iris (chargée sous le nom "Transition").
## Utilisation : await Transition.play(func(): ...)  (la fonction est appelée quand l'écran est noir)

const CLOSE_TIME := 0.26
const BLACK_TIME := 0.08
const OPEN_TIME := 0.31

var busy := false
var _rect: ColorRect
var _mat: ShaderMaterial


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/iris.gdshader")
	_rect.material = _mat
	_rect.visible = false
	add_child(_rect)


## Attend « hold » secondes, ferme l'iris, appelle on_black (écran noir), puis rouvre l'iris.
func play(on_black: Callable = Callable(), hold := 0.0) -> void:
	if busy:
		return
	busy = true
	_rect.visible = true
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_mat.set_shader_parameter("radius", 1.0)
	if hold > 0.0:
		await get_tree().create_timer(hold, true).timeout
	var tw := create_tween()
	tw.tween_method(_set_radius, 1.0, 0.0, CLOSE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tw.finished
	if on_black.is_valid():
		await on_black.call()
	await get_tree().create_timer(BLACK_TIME, true).timeout
	tw = create_tween()
	tw.tween_method(_set_radius, 0.0, 1.0, OPEN_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tw.finished
	_rect.visible = false
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	busy = false


func _set_radius(r: float) -> void:
	_mat.set_shader_parameter("radius", r)
