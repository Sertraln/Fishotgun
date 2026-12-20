extends CanvasLayer
## Écran de combat de pêche. Le monde affiche la prise au retour sur la berge.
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
var zone := 0
var lake := 0
var pressure := PRESSURE_START
var target: FishingFish = null
var caught_index := -1

var _fish_layer: Node2D
var _fx_layer: Node2D
var _crosshair: Node2D
var _surface: ShaderMaterial
var _age := 10.0
var _special := false
var _recoil := 0.0
var _cooldown := 0.0
var _shot_player: AudioStreamPlayer
var _bed: ShaderMaterial
var _sight: ShaderMaterial
var _title: Label
var _hint: Label
var _hp_bar: ProgressBar
var _hp_fill: StyleBoxFlat
var _pressure_bar: ProgressBar
var _pressure_fill: StyleBoxFlat
var _fight_box: VBoxContainer
var _banner: Control
var _result_time := 0.0
var _done := false


func _ready() -> void:
	layer = 50
	_special = Game.ammo == 0 and Game.specials > 0
	_build_water()
	_fish_layer = Node2D.new()
	add_child(_fish_layer)
	_fx_layer = Node2D.new()
	add_child(_fx_layer)
	_build_surface()
	_build_hud()
	_build_fx()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var area := _arena()
	var pool := FishDB.generate_pool(POOL_SIZE, zone)
	for slot in pool.size():
		var fish := FishingFish.new()
		fish.boss = slot == 0 and Game.has_boss(lake)
		_fish_layer.add_child(fish)
		fish.setup(pool[slot], area)
		fish.position = area.position + area.size * Vector2(0.28 + 0.44 * (slot % 2), 0.25 + 0.5 * floorf(slot / 2.0))


func _arena() -> Rect2:
	# On laisse le haut de l'écran aux barres de vie et de pression.
	var r := get_viewport().get_visible_rect()
	return Rect2(r.position + Vector2(134, 180), r.size - Vector2(268, 292))


# --- Construction de l'écran -------------------------------------------------

func _build_water() -> void:
	var water := ColorRect.new()
	water.set_anchors_preset(Control.PRESET_FULL_RECT)
	water.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/water_canvas.gdshader")
	_bed = mat
	mat.set_shader_parameter("zone", zone)
	mat.set_shader_parameter("seed", float(lake))
	water.material = mat
	water.z_index = -5
	add_child(water)
	var pads := preload("res://scripts/fishing/lilies.gd").new()
	pads.z_index = -3
	add_child(pads)


func _build_surface() -> void:
	var surface := ColorRect.new()
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_surface = ShaderMaterial.new()
	_surface.shader = preload("res://shaders/surface.gdshader")
	surface.material = _surface
	get_viewport().size_changed.connect(_resize)
	_resize()


func _resize() -> void:
	var size := get_viewport().get_visible_rect().size
	_bed.set_shader_parameter("aspect", Vector2(size.x/size.y, 1))
	_surface.set_shader_parameter("aspect", Vector2(size.x/size.y, 1))
	for fish: FishingFish in _fish_layer.get_children():
		fish.arena = _arena()


func _build_hud() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_title = _make_label(32)
	_title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_title.position.y = 18
	_title.text = FishDB.LAKES[lake][0]
	_title.add_theme_color_override("font_color", Ink.GOLD)
	root.add_child(_title)

	_hint = _make_label(18)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.position.y -= 40
	_update_hint()
	root.add_child(_hint)

	_fight_box = VBoxContainer.new()
	_fight_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_fight_box.position = Vector2(-220, 62)
	_fight_box.custom_minimum_size = Vector2(440, 0)
	_fight_box.add_theme_constant_override("separation", 6)
	_fight_box.visible = false
	root.add_child(_fight_box)

	_fight_box.add_child(_make_label(16, "Vie du poisson"))
	_hp_fill = StyleBoxFlat.new()
	_hp_bar = _make_bar(_hp_fill)
	_fight_box.add_child(_hp_bar)
	_fight_box.add_child(_make_label(16, "Pression   /   80 % = dégâts x2"))
	_pressure_fill = StyleBoxFlat.new()
	_pressure_bar = _make_bar(_pressure_fill)
	_fight_box.add_child(_pressure_bar)

	var sight := Sprite2D.new()
	sight.texture = preload("res://assets/textures/crosshair.png")
	_sight = ShaderMaterial.new()
	_sight.shader = preload("res://shaders/reticle.gdshader")
	sight.material = _sight
	_crosshair = sight
	add_child(sight)


func _update_hint() -> void:
	var tip := "Clic   Tirer" if state == State.CHOOSING else "Garde la cible en joue"
	var ammo := "Spécial chargé" if _special else "Spécial"
	_hint.text = "%s   •   %d tirs   •   %s   %s ×%d   •   Échap   Abandonner" % [tip,Game.ammo,Game.key_name("special"),ammo,Game.specials]


func _make_label(font_size: int, text := "") -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", Ink.PAPER)
	l.add_theme_color_override("font_outline_color", Ink.DARK)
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
	bg.bg_color = Ink.NAVY
	bg.set_corner_radius_all(6)
	bg.set_border_width_all(2)
	bg.border_color = Ink.DARK
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _build_fx() -> void:
	_shot_player = AudioStreamPlayer.new()
	_shot_player.stream = load("res://assets/sfx/shot.wav")
	_shot_player.bus = "Effects"
	_shot_player.max_polyphony = 4
	add_child(_shot_player)


# --- Boucle de jeu -----------------------------------------------------------

func _process(delta: float) -> void:
	var mouse := get_viewport().get_mouse_position()
	_crosshair.position = mouse
	_sight.set_shader_parameter("shot", smoothstep(.02,.19,_cooldown))
	_age += delta
	_bed.set_shader_parameter("age", _age)
	_surface.set_shader_parameter("age", _age)
	_recoil = move_toward(_recoil, 0.0, delta * 55)
	if Game.motion:
		_surface.set_shader_parameter("drift", (mouse / get_viewport().get_visible_rect().size - Vector2(0.5,0.5)) * 0.014)
		_fx_layer.position.y = -_recoil
		_crosshair.position.y -= _recoil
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
			if _result_time <= 0.0:
				_finish()


func _unhandled_input(event: InputEvent) -> void:
	if Transition.busy or _done:
		return
	if event.is_action_pressed("special") and state != State.RESULT:
		if Game.specials > 0:
			_special = not _special or Game.ammo == 0
			Music.cue(320, 2.1)
			_update_hint()
		else:
			_hint.text = "Prochain tir spécial dans %d prise(s)   /   Clic   Tirer" % (3 - Game.catches % 3)
	elif event.is_action_pressed("pause"):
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
	if _cooldown > 0.0 or state == State.RESULT or Game.ammo + Game.specials <= 0:
		return
	_cooldown = FIRE_COOLDOWN
	_age = 0.0
	for mat in [_surface,_bed]:
		mat.set_shader_parameter("impact",at/get_viewport().get_visible_rect().size)
	_sight.set_shader_parameter("shot",1.)
	var charged := (_special and Game.specials > 0) or Game.ammo == 0
	if charged:
		Game.specials -= 1
	else:
		Game.ammo -= 1
	_special = Game.ammo == 0 and Game.specials > 0
	_update_hint()
	Game.changed.emit()
	_recoil = 13.0 if charged else 7.0
	_shot_player.pitch_scale = 0.77 if charged else randf_range(0.94,1.05)
	_shot_player.play()
	_splash(at,charged)
	var tw := create_tween()
	tw.tween_property(_crosshair, "scale", Vector2(1.3, 1.3), 0.05)
	tw.tween_property(_crosshair, "scale", Vector2(0.9, 0.9), 0.15)

	var hit: FishingFish = null
	if state == State.CHOOSING:
		for f in _fish_layer.get_children():
			var fish := f as FishingFish
			if fish and not fish.fleeing and (fish.hit_test(at) or (charged and fish.distance_to_body(at) <= 55)):
				hit = fish
				break
		if hit:
			_start_fight(hit)
	elif state == State.FIGHTING and (target.hit_test(at) or (charged and target.distance_to_body(at) <= 55)):
		hit = target
	if hit == null:
		_check_ammo()
		return

	var crit := pressure >= PRESSURE_CRIT
	var dmg := float(Game.damage_per_shot()) * (2.0 if crit else 1.0)
	if charged:
		dmg *= 4
		pressure = 1.0
	Music.cue(890 if crit else 470, 0.6)
	hit.take_damage(dmg)
	_damage_text(at, dmg, crit or charged)
	if crit or charged:
		Music.sfx("crit")
	_update_bars()
	if hit.hp <= 0.0:
		_end_fight(true)
	else:
		_check_ammo()


func _check_ammo() -> void:
	if Game.ammo + Game.specials == 0:
		_end_fight(false)


func _start_fight(fish: FishingFish) -> void:
	target = fish
	state = State.FIGHTING
	pressure = PRESSURE_START
	for f in _fish_layer.get_children():
		if f != fish:
			(f as FishingFish).flee()
	var st := FishDB.stats(fish.index)
	_title.text = "ROI DU LAC" if fish.boss else "%s   /   %s" % [FishDB.LAKES[lake][0], st.label]
	_title.add_theme_color_override("font_color", Ink.GOLD if fish.boss else Ink.PAPER)
	_update_hint()
	_fight_box.visible = true
	_update_bars()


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
		Game.reserve(caught_index, lake, target.boss)
		_finish()
		return
	Game.save()
	if abandoned:
		_finish()
		return
	_result_time = RESULT_TIME
	Music.cue(340, 0.38)
	_crosshair.visible = false
	_show_escape()


func _show_escape() -> void:
	_banner = VBoxContainer.new()
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	_banner.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner)
	_banner.add_child(_make_label(40, "Le poisson a filé !" if Game.ammo + Game.specials else "À court de cartouches !"))
	_banner.add_child(_make_label(21, "Garde le viseur près de lui pour maintenir la pression." if Game.ammo + Game.specials else "Le marchand vend des recharges de 20 tirs."))
	_banner.scale = Vector2(0.6, 0.6)
	_banner.pivot_offset = _banner.size / 2.0
	var tw := create_tween()
	tw.tween_property(_banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _finish() -> void:
	if _done:
		return
	_done = true
	set_process(false)
	set_process_unhandled_input(false)
	finished.emit(caught_index)


# --- Effets ------------------------------------------------------------------

func _splash(at: Vector2, charged: bool) -> void:
	Music.sfx("water")
	var spray := preload("res://scripts/fishing/spray.gd").new()
	spray.position = at
	spray.scale = Vector2.ONE*(1.38 if charged else 1.)
	_fx_layer.add_child(spray)


func _damage_text(at: Vector2, dmg: float, crit: bool) -> void:
	var l := _make_label(38 if crit else 29, ("−%d !" if crit else "−%d") % int(dmg))
	l.add_theme_color_override("font_color",Ink.GOLD if crit else Ink.PAPER)
	l.add_theme_color_override("font_outline_color",Color("92304a") if crit else Ink.DARK)
	l.add_theme_constant_override("outline_size",12 if crit else 8)
	l.position = at + Vector2(-74,-78)
	l.size = Vector2(148,52)
	l.pivot_offset = l.size * .5
	l.rotation = -.15 if crit else .08
	add_child(l)
	var tw := l.create_tween().set_parallel()
	if Game.motion:
		tw.tween_property(l,"scale",Vector2.ONE,.33).from(Vector2.ONE*1.82).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(l,"position",l.position+Vector2(randf_range(-45.,45.),-89.),.57).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l,"modulate:a",0.,.26).set_delay(.43)
	tw.chain().tween_callback(l.queue_free)
