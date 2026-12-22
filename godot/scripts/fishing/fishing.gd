extends CanvasLayer
## Écran de combat de pêche. Le monde affiche la prise au retour sur la berge.
## À la manette, la visée est remplacée par des QTE : on choisit un poisson avec la croix,
## A pour tirer, puis il faut appuyer à temps sur le bouton affiché (A, B, X ou Y).
## Déroulé : 4 ombres nagent, le premier tir qui touche choisit le poisson (les autres fuient),
## puis il faut garder le viseur près de lui pour maintenir la pression et tirer jusqu'à
## vider ses PV. Si la pression tombe à zéro, il s'échappe. Échap abandonne.

## Émis à la fin du combat : index du poisson attrapé, ou -1.
signal finished(caught_index: int)

enum State { CHOOSING, FIGHTING, RESULT }

const POOL_SIZE := 4
## Pression au début du combat, puis gain / perte par seconde.
const PRESSURE_START := 0.5
const PRESSURE_GAIN := 0.4
const PRESSURE_LOSS := 0.65
## Un tir dans l'eau en coûte un peu.
const PRESSURE_MISS := 0.05
## Au-dessus de ce seuil, les tirs sont critiques (le multiplicateur dépend de l'arme).
const PRESSURE_CRIT := 0.8
## Distance (pixels) au corps du poisson sous laquelle la pression monte.
const PRESSURE_RANGE := 55.0
## Une cartouche spéciale : dégâts multipliés, pression au maximum.
const SPECIAL_POWER := 3.0
const RESULT_TIME := 3.0

var state := State.CHOOSING
## Chiffres de l'arme en main (Weapons.stats).
var arm: Dictionary
var _panel: AmmoPanel
var _gun: Control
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
var _cat_player: AudioStreamPlayer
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

## Mode manette (QTE), choisi à l'ouverture si une manette est branchée.
var pad_mode := false
var _aim := Vector2.ZERO
var _pick := 0
var _qte_button := -1
var _qte_left := 0.0
var _qte_window := 1.0
var _qte_pause := 0.0
var _qte_box: Control
var _qte_letter: Label
var _qte_bar: ProgressBar
var _qte_fill: StyleBoxFlat
var _qte_disc := StyleBoxFlat.new()

const QTE_BUTTONS := [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y]
const QTE_NAMES := ["A", "B", "X", "Y"]
const QTE_COLORS := [Color("5fc25a"), Color("e5534b"), Color("4b8fe5"), Color("f2c230")]
## Temps pour appuyer, selon la rareté (Abondants, Discrets, Insaisissables).
const QTE_WINDOWS := [1.25, 1.0, 0.8]
const QTE_GAIN := 0.2
const QTE_LOSS := 0.28


func _ready() -> void:
	layer = 50
	pad_mode = Pad.showing()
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
		_fish_layer.add_child(fish)
		fish.setup(pool[slot], area)
		fish.position = area.position + area.size * Vector2(0.28 + 0.44 * (slot % 2), 0.25 + 0.5 * floorf(slot / 2.0))
	_take_arm()


## Prend l'arme choisie : ses chiffres, et son modèle vu de haut au bas de l'écran.
func _take_arm() -> void:
	arm = Weapons.stats(Game.weapon, Weapons.level(Game.weapon))
	_special = arm.ammo > 0 and Game.ammo == 0 and Game.specials > 0
	_panel.charged = _special
	if _gun:
		_gun.queue_free()
	_gun = Ink.model_view(func(root: Node3D):
		var gun := MeshInstance3D.new()
		root.add_child(gun)
		Weapons.dress(gun, Game.weapon, Weapons.skin(Game.weapon, Weapons.level(Game.weapon)))
		gun.basis = Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector2i(300, 380), Vector3(0, 1.0, 0.42))
	add_child(_gun)
	_gun.pivot_offset = Vector2(150, 330)
	move_child(_gun, _crosshair.get_index())
	_update_hint()
	_panel.refresh()


func _arena() -> Rect2:
	# On laisse le haut de l'écran aux barres de vie et de pression.
	var r := get_viewport().get_visible_rect()
	return Rect2(r.position + Vector2(134, 170), r.size - Vector2(268, 320))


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
	mat.set_shader_parameter("mosaic", Trails.WATER_MOSAIC)
	water.material = mat
	water.z_index = -5
	add_child(water)


func _build_surface() -> void:
	var surface := ColorRect.new()
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_surface = ShaderMaterial.new()
	_surface.shader = preload("res://shaders/surface.gdshader")
	_surface.set_shader_parameter("mosaic", Trails.WATER_MOSAIC)
	_surface.set_shader_parameter("seed", float(lake))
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
	_title.text = Game.lake_name(lake)
	_title.add_theme_color_override("font_color", Ink.GOLD)
	root.add_child(_title)

	_hint = _make_label(18)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hint.grow_horizontal = Control.GROW_DIRECTION_END
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.position = Vector2(26, _hint.position.y - 22)
	root.add_child(_hint)
	_panel = AmmoPanel.new()
	root.add_child(_panel)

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
	_fight_box.add_child(_make_label(16, "Pression   /   à 80 %, tirs critiques"))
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
	_build_qte(root)


func _build_qte(root: Control) -> void:
	_qte_box = Control.new()
	_qte_box.size = Vector2(84, 100)
	_qte_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_qte_box.visible = false
	root.add_child(_qte_box)
	var disc := Panel.new()
	disc.size = Vector2(84, 84)
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_qte_disc.set_corner_radius_all(42)
	_qte_disc.set_border_width_all(4)
	_qte_disc.border_color = Ink.DARK
	disc.add_theme_stylebox_override("panel", _qte_disc)
	_qte_box.add_child(disc)
	_qte_letter = _make_label(46)
	_qte_letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_qte_letter.custom_minimum_size = Vector2(84, 84)
	_qte_box.add_child(_qte_letter)
	_qte_letter.position = Vector2.ZERO
	_qte_letter.size = Vector2(84, 84)
	_qte_fill = StyleBoxFlat.new()
	_qte_bar = _make_bar(_qte_fill)
	_qte_bar.custom_minimum_size = Vector2(84, 12)
	_qte_bar.size = Vector2(84, 12)
	_qte_bar.position = Vector2(0, 90)
	_qte_box.add_child(_qte_bar)


func _update_hint() -> void:
	var lines: Array[String] = []
	if pad_mode:
		lines.append("Croix   Choisir   •   A   Tirer" if state == State.CHOOSING else "Appuie à temps sur le bouton affiché")
	else:
		lines.append("%s   Tirer" % Game.key_name("shoot") if state == State.CHOOSING else "Garde la cible en joue")
	if arm.ammo > 0 and Game.specials > 0:
		lines.append("%s   %s" % [Game.key_name("special"), "Ranger \ue002" if _special else "Charger \ue002"])
	if state == State.CHOOSING and Game.arms.size() > 1:
		lines.append("%s   Changer d'arme" % Game.key_name("weapon"))
	lines.append("%s   Abandonner" % ("Menu" if pad_mode else Game.key_name("back")))
	_hint.text = "\n".join(lines)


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
	_cat_player = AudioStreamPlayer.new()
	_cat_player.stream = CatGun.meow()
	_cat_player.bus = "Effects"
	_cat_player.max_polyphony = 3
	_cat_player.volume_db = -2.0
	add_child(_cat_player)


# --- Boucle de jeu -----------------------------------------------------------

func _process(delta: float) -> void:
	var mouse := get_viewport().get_mouse_position()
	if pad_mode:
		_pad_process(delta)
		mouse = _aim
	_crosshair.position = mouse
	_sight.set_shader_parameter("shot", smoothstep(.02,.19,_cooldown))
	var screen := get_viewport().get_visible_rect().size
	var hinge := Vector2(screen.x * 0.5, screen.y + 30.0)
	_gun.position = hinge - _gun.pivot_offset - (mouse - hinge).normalized() * _recoil * -2.6
	_gun.rotation = clampf((mouse - hinge).angle() + PI / 2.0, -1.2, 1.2)
	# La lance et le harpon reviennent en main quand on peut retirer.
	_gun.modulate.a = 0.0 if Game.weapon == "lance" and _cooldown > 0.12 else 1.0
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
			if pad_mode:
				pass
			elif target.distance_to_body(mouse) <= PRESSURE_RANGE:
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
	if pad_mode and _pad_input(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("weapon") and state == State.CHOOSING:
		Game.equip_next()
		_take_arm()
		Music.cue(300, 1.6)
	elif event.is_action_pressed("special") and state != State.RESULT:
		if arm.ammo == 0:
			_hint.text = "La lance se passe de munitions."
		elif Game.specials > 0:
			_special = not _special or Game.ammo == 0
			_panel.charged = _special
			_panel.refresh()
			Music.cue(320, 2.1)
			_update_hint()
		else:
			_hint.text = "Prochaine munition spéciale dans %d prise(s)   /   %s   Tirer" % [3 - Game.catches % 3, Game.key_name("shoot")]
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
	if _cooldown > 0.0 or state == State.RESULT or not Game.armed():
		return
	_cooldown = arm.delay
	_age = 0.0
	for mat in [_surface,_bed]:
		mat.set_shader_parameter("impact",at/get_viewport().get_visible_rect().size)
	_sight.set_shader_parameter("shot",1.)
	var charged: bool = arm.ammo > 0 and ((_special and Game.specials > 0) or Game.ammo == 0)
	if charged:
		Game.specials -= 1
	elif arm.ammo > 0 and randf() >= arm.save:
		Game.ammo -= 1
	_special = arm.ammo > 0 and Game.ammo == 0 and Game.specials > 0
	_panel.charged = _special
	_update_hint()
	Game.changed.emit()
	_recoil = 13.0 if charged else {"lance": 3.0, "pistolet": 4.0, "harpon": 10.0}.get(Game.weapon, 9.0)
	if Game.weapon == "lance":
		Music.sfx("jump")
	else:
		_shot_player.pitch_scale = (0.77 if charged else randf_range(0.94,1.05)) * {"pistolet": 1.7, "harpon": 0.62}.get(Game.weapon, 1.0)
		_shot_player.volume_db = -7.0 if Game.weapon == "pistolet" else 0.0
		_shot_player.play()
	_fire_fx(at)
	if Game.cat_gun:
		_cat_player.pitch_scale = randf_range(0.85, 1.2)
		_cat_player.play()
	_splash(at,charged)
	var tw := create_tween()
	tw.tween_property(_crosshair, "scale", Vector2(1.3, 1.3), 0.05)
	tw.tween_property(_crosshair, "scale", Vector2(0.9, 0.9), 0.15)

	# La gerbe touche aussi à côté du corps, à demi-dégâts.
	var reach: float = maxf(arm.wide, 55.0 if charged else 0.0)
	var hit: FishingFish = null
	for f in _fish_layer.get_children():
		var fish := f as FishingFish
		if fish.fleeing or (state == State.FIGHTING and fish != target):
			continue
		if fish.hit_test(at) or (reach > 0.0 and fish.distance_to_body(at) <= reach):
			hit = fish
			break
	if hit == null:
		if state == State.FIGHTING:
			pressure -= PRESSURE_MISS
		_check_ammo()
		return
	if state == State.CHOOSING:
		_start_fight(hit)

	var crit := pressure >= PRESSURE_CRIT
	var dmg: float = arm.dmg * (arm.crit if crit else 1.0)
	if not hit.hit_test(at) and not charged:
		dmg *= 0.5
	pressure = minf(1.0, pressure + arm.grab)
	hit.slowed = maxf(hit.slowed, arm.slow)
	if charged:
		dmg *= SPECIAL_POWER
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
	if not Game.armed():
		_end_fight(false)


func _start_fight(fish: FishingFish) -> void:
	target = fish
	state = State.FIGHTING
	pressure = PRESSURE_START
	for f in _fish_layer.get_children():
		if f != fish:
			(f as FishingFish).flee()
	var st := FishDB.stats(fish.index)
	fish.reveal()
	var mutation: Dictionary = FishDB.MUTATIONS[fish.mut]
	_title.text = "%s   /   %s" % [mutation.name.to_upper() if fish.mut else Game.lake_name(lake), st.label]
	_title.add_theme_color_override("font_color", mutation.color)
	if fish.mut:
		Music.sfx("catch")
		Ink.pop(_title)
	_update_hint()
	_fight_box.visible = true
	_update_bars()
	if pad_mode:
		var rarity := int(FishDB.get_fish(fish.index).rarity)
		_qte_window = QTE_WINDOWS[clampi(rarity, 0, 2)]
		_qte_pause = 0.5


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
	_qte_box.visible = false
	_qte_button = -1
	_fight_box.visible = false
	_hint.visible = false
	_title.visible = false
	_gun.visible = false
	if caught:
		caught_index = target.index
		Game.reserve(caught_index, lake, target.size, target.mut)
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
	_banner.add_child(_make_label(40, "Le poisson a filé !" if Game.armed() else "À court de munitions !"))
	_banner.add_child(_make_label(21, "Garde le viseur près de lui pour maintenir la pression." if Game.armed() else "Reprends la lance, ou achète des recharges au marchand."))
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


# --- Manette : choix du poisson et QTE ----------------------------------------

func _alive() -> Array:
	var out := []
	for f in _fish_layer.get_children():
		if f is FishingFish and not f.fleeing:
			out.append(f)
	return out


func _pad_process(delta: float) -> void:
	match state:
		State.CHOOSING:
			var fish := _alive()
			if fish.is_empty():
				return
			_pick = posmod(_pick, fish.size())
			_aim = _aim.lerp((fish[_pick] as FishingFish).position, minf(delta * 14.0, 1.0)) if _aim != Vector2.ZERO else (fish[_pick] as FishingFish).position
		State.FIGHTING:
			if not is_instance_valid(target):
				return
			_aim = _aim.lerp(target.position, minf(delta * 14.0, 1.0))
			# Sans QTE réussi, la pression retombe doucement.
			pressure = maxf(0.0, pressure - 0.05 * delta)
			if _qte_button < 0:
				_qte_pause -= delta
				if _qte_pause <= 0.0:
					_next_qte()
			else:
				_qte_left -= delta
				_qte_bar.value = _qte_left / _qte_window
				_qte_fill.bg_color = QTE_COLORS[QTE_BUTTONS.find(_qte_button)]
				var r := get_viewport().get_visible_rect()
				_qte_box.position = (target.position + Vector2(-42, -150)).clamp(r.position + Vector2(10, 150), r.end - Vector2(94, 110))
				if _qte_left <= 0.0:
					_qte_result(false)


func _next_qte() -> void:
	var k := randi() % QTE_BUTTONS.size()
	_qte_button = QTE_BUTTONS[k]
	_qte_left = _qte_window
	_qte_letter.text = QTE_NAMES[k]
	_qte_disc.bg_color = QTE_COLORS[k]
	_qte_box.visible = true
	_qte_box.scale = Vector2(0.6, 0.6)
	_qte_box.pivot_offset = Vector2(42, 42)
	create_tween().tween_property(_qte_box, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _qte_result(success: bool) -> void:
	_qte_button = -1
	_qte_box.visible = false
	# La cadence suit celle de l'arme.
	_qte_pause = maxf(0.2, arm.delay - 0.3)
	if success:
		pressure = minf(1.0, pressure + QTE_GAIN)
		_cooldown = 0.0
		_shoot(target.position)
	else:
		pressure -= QTE_LOSS
		Music.cue(200, 0.5)
		if pressure <= 0.0 and is_instance_valid(target):
			pressure = 0.0
			_update_bars()
			target.flee()
			_end_fight(false)
			return
	_update_bars()


## Renvoie vrai si l'événement a été utilisé par le mode manette.
func _pad_input(event: InputEvent) -> bool:
	var face := Pad.face_button(event)
	match state:
		State.CHOOSING:
			if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_up"):
				_pick -= 1
				Music.cue(520, 0.3)
				return true
			if event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down"):
				_pick += 1
				Music.cue(520, 0.3)
				return true
			if face == JOY_BUTTON_A:
				var fish := _alive()
				if not fish.is_empty():
					_shoot((fish[posmod(_pick, fish.size())] as FishingFish).position)
				return true
		State.FIGHTING:
			if face >= 0:
				if _qte_button >= 0:
					_qte_result(face == _qte_button)
				return true
		State.RESULT:
			if face == JOY_BUTTON_A:
				if _result_time < RESULT_TIME - 0.6:
					_finish()
				return true
	return false


# --- Effets ------------------------------------------------------------------

func _fire_fx(at: Vector2) -> void:
	var fx := preload("res://scripts/fishing/shot_fx.gd").new()
	fx.kind = Game.weapon
	var hinge := _gun.position + _gun.pivot_offset
	fx.from = hinge + (at - hinge).normalized() * 190.0
	fx.to = at
	fx.wide = maxf(arm.wide, 24.0)
	fx.glow = arm.tint
	_fx_layer.add_child(fx)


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
