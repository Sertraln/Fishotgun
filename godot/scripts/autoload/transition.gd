extends CanvasLayer
## Transition en iris (chargée sous le nom "Transition").
## Utilisation : await Transition.play(func(): ...)  (la fonction est appelée quand l'écran est noir)

const CLOSE_TIME := 0.26
const BLACK_TIME := 0.08
const OPEN_TIME := 0.31

var busy := false
var _rect: ColorRect
var _mat: ShaderMaterial
var _loading: Loading


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	Props.breathe = breathe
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
	var titled := false
	if _loading:
		# Sur l'accueil, le logo est déjà à sa place : il reste là pendant que l'iris s'ouvre derrière lui.
		var home := get_tree().current_scene
		titled = home.scene_file_path == MENU and not home.active
		_loading.reach(1.0)
		await _loading.leave(not titled)
		# La première image du village est longue à venir : elle se dessine maintenant, quand plus rien ne bouge.
		get_tree().root.disable_3d = false
		await get_tree().process_frame
		await get_tree().process_frame
	await get_tree().create_timer(BLACK_TIME, true).timeout
	if titled:
		get_tree().current_scene.tie(_loading.logo)
	tw = create_tween()
	tw.tween_method(_set_radius, 0.0, 1.0, OPEN_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tw.finished
	_rect.visible = false
	if _loading:
		_loading.queue_free()
		_loading = null
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	busy = false


const MENU := "res://scenes/main_menu.tscn"
## Le plus lourd du village, chargé en même temps que lui.
const HEAVY := [MENU, "res://scenes/world.tscn", "res://assets/models/terrain.obj", "res://assets/models/volcan.res", "res://assets/models/volcan_eau.res", "res://assets/models/banquise.res", "res://assets/models/banquise_eau.res"]


## Au lancement : l'accueil se charge à côté, pendant que le lapin court ; l'iris s'ouvre quand son village est construit.
func start_game() -> void:
	await play(_rebuild, 0.0, true)


## Sur le noir, qui l'on attend (net.gd) ; une fonction vide pour effacer.
func wait_for(who: Callable) -> void:
	_awaited = who
	if not _notice:
		_notice = Ink.label(self, "", 26, Ink.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
		_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		_notice.offset_left = -400
		_notice.offset_right = 400
		_notice.offset_top = -86
		_notice.offset_bottom = -50
	_notice.visible = who.is_valid()

var _awaited := Callable()
var _notice: Label


func _process(_delta: float) -> void:
	if _awaited.is_valid():
		var who: String = _awaited.call()
		_notice.text = "On attend %s…" % who if who else ""


## Une étape de la construction du village (world.gd).
func step(share: float) -> void:
	if _loading:
		_loading.reach(lerpf(0.55, 0.97, share))
		_loading.breathe()


## À glisser dans un long travail, pour que le lapin continue de courir pendant ce temps.
func breathe() -> void:
	if _loading:
		_loading.breathe()


## Charge ces fichiers sans arrêter le lapin. Les garder en main évite de les relire.
func _fetch(paths: Array) -> Array:
	for path: String in paths:
		ResourceLoader.load_threaded_request(path, "", true)
	var done := 0.0
	# On compte des fichiers entiers : des septièmes additionnés n'arrivent jamais tout à fait à 1.
	while done < paths.size():
		await get_tree().process_frame
		done = 0.0
		for path: String in paths:
			var share := []
			var state := ResourceLoader.load_threaded_get_status(path, share)
			done += (share[0] if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS else 1.0)
		_loading.reach(done / paths.size() * 0.4)
	var held := paths.map(func(path): return ResourceLoader.load_threaded_get(path))
	# Les triangles des sols, longs à sortir : le maillage les garde pour « Props.solid_ground ».
	var task := WorkerThreadPool.add_task(func():
		for one: Resource in held:
			if one is Mesh:
				one.get_faces())
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	return held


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
		await get_tree().current_scene.begin())


func _rebuild() -> void:
	_loading = Loading.new(Game.hero)
	add_child(_loading)
	# Le village se dessine une fois fini, pas pendant qu'il se construit sous le noir.
	get_tree().root.disable_3d = true
	var held := await _fetch(HEAVY)
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU)
	await get_tree().scene_changed
	await get_tree().current_scene.until_ready()
	held.clear()


func _set_radius(r: float) -> void:
	_mat.set_shader_parameter("radius", r)
