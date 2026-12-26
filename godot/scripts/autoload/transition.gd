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
## « dark » : l'écran est déjà vide (lancement du jeu), on part du noir.
func play(on_black: Callable = Callable(), hold := 0.0, dark := false) -> void:
	if busy:
		return
	busy = true
	_rect.visible = true
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_set_radius(0.0 if dark else 1.0)
	if hold > 0.0:
		await get_tree().create_timer(hold, true).timeout
	var tw: Tween
	if not dark:
		tw = create_tween()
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


## Retour à l'écran d'accueil : l'iris reste fermé tant que son monde se construit.
func to_menu() -> void:
	await play(func():
		Net.leave()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		await _rebuild())


## Après la fin : un monde tout neuf, et le lapin là où il était avant de partir, à la même heure.
func back_to_village(spot: Vector3, hour: float) -> void:
	await play(func():
		Game.time_of_day = hour
		await _rebuild()
		get_tree().current_scene.resume(spot))


## Une autre partie : son monde se construit derrière l'iris, et elle commence.
func open_slot(slot: int) -> void:
	await play(func():
		Game.open_slot(slot)
		await _rebuild()
		get_tree().current_scene.begin())


func _rebuild() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	await get_tree().scene_changed
	await get_tree().current_scene.until_ready()


func _set_radius(r: float) -> void:
	_mat.set_shader_parameter("radius", r)
