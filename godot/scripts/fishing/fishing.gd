extends CanvasLayer
## Écran de combat de pêche (étape 2 du portage).
## Déroulé : 4 ombres nagent, le premier tir qui touche choisit le poisson (les autres fuient),
## puis il faut garder le viseur près de lui pour maintenir la pression et tirer jusqu'à
## vider ses PV. Si la pression tombe à zéro, il s'échappe. Échap abandonne.

## Émis à la fin du combat : index du poisson attrapé, ou -1.
signal finished(caught_index: int)

enum State { CHOOSING, FIGHTING, RESULT }

const POOL_SIZE := 4
const FIRE_COOLDOWN := 0.3
## Pression au début du combat, puis gain / perte par seconde.
const PRESSURE_START := 0.5
const PRESSURE_GAIN := 0.4
const PRESSURE_LOSS := 0.6
## Au-dessus de ce seuil, les dégâts sont doublés (règle de la version Ursina).
const PRESSURE_CRIT := 0.8
## Distance (pixels) au corps du poisson sous laquelle la pression monte.
const PRESSURE_RANGE := 70.0
const RESULT_TIME := 3.0

var state := State.CHOOSING
var pressure := PRESSURE_START
var target: FishingFish = null
var caught_index := -1

var _fish_layer: Node2D
var _fx_layer: Node2D
var _crosshair: Sprite2D
var _cooldown := 0.0
var _shot_player: AudioStreamPlayer
var _splash_frames: SpriteFrames
var _title: Label
var _hint: Label
var _hp_bar: ProgressBar
var _hp_fill: StyleBoxFlat
var _pressure_bar: ProgressBar
var _pressure_fill: StyleBoxFlat
var _fight_box: VBoxContainer
var _banner: Control
var _result_time := 0.0
var _banner_image: TextureRect
var _done := false


func _ready() -> void:
	layer = 50
	_build_water()
	_fish_layer = Node2D.new()
	add_child(_fish_layer)
	_fx_layer = Node2D.new()
	add_child(_fx_layer)
	_build_hud()
	_build_fx()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var area := _arena()
	for i in FishDB.generate_pool(POOL_SIZE):
		var fish := FishingFish.new()
		_fish_layer.add_child(fish)
		fish.setup(i, area)


func _arena() -> Rect2:
	# On laisse le haut de l'écran aux barres de vie et de pression.
	var r := get_viewport().get_visible_rect()
	return Rect2(r.position + Vector2(40, 170), r.size - Vector2(80, 230))


# --- Construction de l'écran -------------------------------------------------

func _build_water() -> void:
	var water := ColorRect.new()
	water.set_anchors_preset(Control.PRESET_FULL_RECT)
	water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/water_canvas.gdshader")
	water.material = mat
	add_child(water)


func _build_hud() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_title = _make_label(34)
	_title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_title.position.y = 18
	_title.text = "Tire sur un poisson !"
	root.add_child(_title)

	_hint = _make_label(18)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.position.y -= 40
	_hint.text = "Clic gauche : tirer    Échap : abandonner"
	root.add_child(_hint)

	_fight_box = VBoxContainer.new()
	_fight_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_fight_box.position = Vector2(-220, 70)
	_fight_box.custom_minimum_size = Vector2(440, 0)
	_fight_box.add_theme_constant_override("separation", 6)
	_fight_box.visible = false
	root.add_child(_fight_box)

	_fight_box.add_child(_make_label(16, "Vie du poisson"))
	_hp_fill = StyleBoxFlat.new()
	_hp_bar = _make_bar(_hp_fill)
	_fight_box.add_child(_hp_bar)
	_fight_box.add_child(_make_label(16, "Pression (garde le viseur sur le poisson)"))
	_pressure_fill = StyleBoxFlat.new()
	_pressure_bar = _make_bar(_pressure_fill)
	_fight_box.add_child(_pressure_bar)

	_crosshair = Sprite2D.new()
	_crosshair.texture = load("res://assets/textures/crosshair.png")
	_crosshair.scale = Vector2(0.9, 0.9)
	add_child(_crosshair)


func _make_label(font_size: int, text := "") -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _make_bar(fill: StyleBoxFlat) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(440, 22)
	bar.max_value = 1.0
	bar.step = 0.0
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	bg.set_corner_radius_all(6)
	bg.set_border_width_all(2)
	bg.border_color = Color(1, 1, 1, 0.8)
	fill.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _build_fx() -> void:
	_shot_player = AudioStreamPlayer.new()
	_shot_player.stream = load("res://assets/sfx/shot.wav")
	_shot_player.max_polyphony = 4
	add_child(_shot_player)
	# Éclaboussure : planche de 4 x 2 images de 32 px.
	var sheet: Texture2D = load("res://assets/textures/water_splash.png")
	_splash_frames = SpriteFrames.new()
	_splash_frames.set_animation_loop("default", false)
	_splash_frames.set_animation_speed("default", 20.0)
	for i in 8:
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2((i % 4) * 32, (i / 4) * 32, 32, 32)
		_splash_frames.add_frame("default", at)


# --- Boucle de jeu -----------------------------------------------------------

func _process(delta: float) -> void:
	var mouse := get_viewport().get_mouse_position()
	_crosshair.position = mouse
	_crosshair.rotation += delta * 1.5
	_cooldown = max(_cooldown - delta, 0.0)

	match state:
		State.FIGHTING:
			if not is_instance_valid(target):
				_end_fight(false)
				return
			if target.distance_to_body(mouse) <= PRESSURE_RANGE:
				pressure += PRESSURE_GAIN * delta
			else:
				pressure -= PRESSURE_LOSS * delta
			pressure = clamp(pressure, 0.0, 1.0)
			_update_bars()
			if pressure <= 0.0:
				target.flee()
				_end_fight(false)
		State.RESULT:
			_result_time -= delta
			if _banner_image:
				_banner_image.rotation = sin(Time.get_ticks_msec() * 0.004) * 0.15
			if _result_time <= 0.0:
				_finish()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if state == State.RESULT:
			_finish()
		else:
			if is_instance_valid(target):
				target.flee()
			_end_fight(false, true)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		if state == State.RESULT:
			if _result_time < RESULT_TIME - 0.6:
				_finish()
		else:
			_shoot(event.position)


func _shoot(at: Vector2) -> void:
	if _cooldown > 0.0:
		return
	_cooldown = FIRE_COOLDOWN
	_shot_player.play()
	_splash(at)
	var tw := create_tween()
	tw.tween_property(_crosshair, "scale", Vector2(1.3, 1.3), 0.05)
	tw.tween_property(_crosshair, "scale", Vector2(0.9, 0.9), 0.15)

	var hit: FishingFish = null
	if state == State.CHOOSING:
		for f in _fish_layer.get_children():
			var fish := f as FishingFish
			if fish and not fish.fleeing and fish.hit_test(at):
				hit = fish
				break
		if hit:
			_start_fight(hit)
	elif state == State.FIGHTING and target.hit_test(at):
		hit = target
	if hit == null:
		return

	var crit := pressure >= PRESSURE_CRIT
	var dmg := float(Game.damage_per_shot()) * (2.0 if crit else 1.0)
	hit.take_damage(dmg)
	_damage_text(at, dmg, crit)
	_update_bars()
	if hit.hp <= 0.0:
		_end_fight(true)


func _start_fight(fish: FishingFish) -> void:
	target = fish
	state = State.FIGHTING
	pressure = PRESSURE_START
	for f in _fish_layer.get_children():
		if f != fish:
			(f as FishingFish).flee()
	var info := FishDB.get_fish(fish.index)
	var st := FishDB.stats(fish.index)
	_title.text = "Poisson %s ferré !" % String(st.label).to_lower()
	_title.add_theme_color_override("font_color", st.color)
	_fight_box.visible = true
	_update_bars()
	print("Combat : %s (%d PV)" % [info.name, st.hp])


func _update_bars() -> void:
	if not is_instance_valid(target):
		return
	var ratio := target.hp / target.max_hp
	_hp_bar.value = ratio
	if ratio > 0.5:
		_hp_fill.bg_color = Color(0.3, 0.85, 0.3)
	elif ratio > 0.25:
		_hp_fill.bg_color = Color(1.0, 0.6, 0.1)
	else:
		_hp_fill.bg_color = Color(0.9, 0.2, 0.2)
	_pressure_bar.value = pressure
	_pressure_fill.bg_color = Color(1.0, 0.85, 0.2) if pressure >= PRESSURE_CRIT else Color(0.35, 0.7, 1.0)


func _end_fight(caught: bool, abandoned := false) -> void:
	state = State.RESULT
	_fight_box.visible = false
	_hint.visible = false
	_title.visible = false
	if caught:
		caught_index = target.index
		Game.add_fish(caught_index)
		target.queue_free()
	if abandoned:
		_finish()
		return
	_result_time = RESULT_TIME
	_crosshair.visible = false
	_show_banner(caught)


func _show_banner(caught: bool) -> void:
	_banner = VBoxContainer.new()
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	_banner.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner)
	if caught:
		var info := FishDB.get_fish(caught_index)
		var st := FishDB.stats(caught_index)
		var holder := CenterContainer.new()
		holder.custom_minimum_size = Vector2(256, 256)
		_banner_image = TextureRect.new()
		_banner_image.texture = load(FishDB.image_path(caught_index))
		_banner_image.custom_minimum_size = Vector2(256, 256)
		_banner_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_banner_image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_banner_image.pivot_offset = Vector2(128, 128)
		holder.add_child(_banner_image)
		_banner.add_child(holder)
		var l := _make_label(40, "Tu as attrapé un %s !!" % info.name)
		l.add_theme_color_override("font_color", st.color)
		_banner.add_child(l)
		var desc := _make_label(20, "%s : %s" % [st.label, info.description])
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(760, 0)
		_banner.add_child(desc)
	else:
		_banner.add_child(_make_label(40, "Le poisson a fui..."))
		_banner.add_child(_make_label(24, "La prochaine fois sera la bonne !"))
	_banner.scale = Vector2(0.6, 0.6)
	_banner.pivot_offset = _banner.size / 2.0
	var tw := create_tween()
	tw.tween_property(_banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _finish() -> void:
	if _done:
		return
	_done = true
	set_process_unhandled_input(false)
	finished.emit(caught_index)


# --- Effets ------------------------------------------------------------------

func _splash(at: Vector2) -> void:
	var s := AnimatedSprite2D.new()
	s.sprite_frames = _splash_frames
	s.position = at
	s.scale = Vector2(2.5, 2.5)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fx_layer.add_child(s)
	s.animation_finished.connect(s.queue_free)
	s.play("default")


func _damage_text(at: Vector2, dmg: float, crit: bool) -> void:
	var l := _make_label(30 if crit else 22, ("-%d !" if crit else "-%d") % int(dmg))
	l.add_theme_color_override("font_color", Color(1, 0.85, 0.2) if crit else Color.WHITE)
	l.position = at + Vector2(-30, -50)
	l.size = Vector2(60, 30)
	add_child(l)
	var tw := create_tween().set_parallel()
	tw.tween_property(l, "position:y", l.position.y - 50, 0.7)
	tw.tween_property(l, "modulate:a", 0.0, 0.7).set_delay(0.2)
	tw.chain().tween_callback(l.queue_free)
