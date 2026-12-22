class_name FishingFish
extends Node2D
## Ombre de poisson qui nage dans l'écran de pêche (vue de dessus).
## Corrige le comportement Ursina : un seul système de coordonnées (pixels d'écran)
## pour le poisson, le viseur et la zone de précision.

## Taille à l'écran d'une ombre de taille 1 (en pixels, pour la largeur de l'image).
const BASE_WIDTH := 140.0
## Vitesse en pixels par seconde pour une vitesse de 1.
const SPEED_PX := 45.0

var index := 0
var stats: Dictionary
var max_hp := 1.0
var hp := 1.0
var arena := Rect2()
var fleeing := false
var boss := false
var family := 0
var beat := 0.0
var _speed_factor := 1.0
static var bounds := {}

var _sprite: Sprite2D
var _shadow: Sprite2D
var _paint: ShaderMaterial
var _heading := 0.0
var _target := Vector2.ZERO
var _half_size := Vector2(60, 20)
var _flash := 0.0
var _retarget_timer := 0.0


func setup(fish_index: int, area: Rect2) -> void:
	index = fish_index
	stats = FishDB.stats(index)
	family = FishDB.get_fish(index).category
	beat = randf() * TAU
	_speed_factor = 0.9 + (index % 5) * 0.05
	max_hp = roundf(stats.hp * (1.0 + (index % 3 - 1) * 0.08))
	if boss:
		max_hp = maxf(160.0, max_hp * 1.4)
	hp = max_hp
	arena = area
	_sprite = Sprite2D.new()
	var tex: Texture2D = load(FishDB.shadow_path(index))
	_sprite.texture = tex
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var s: float = BASE_WIDTH * stats.size * (1.15 if boss else 1.0) / tex.get_width()
	_sprite.scale = Vector2(s, s)
	# Les calmars "magiques" ont la tête à gauche dans l'image : on les retourne.
	if FishDB.get_fish(index).category == FishDB.Category.MAGIQUE:
		_sprite.flip_h = true
	_paint = ShaderMaterial.new()
	_paint.shader = preload("res://shaders/swimmer.gdshader")
	_paint.set_shader_parameter("king", boss)
	_sprite.material = _paint
	_shadow = _sprite.duplicate() as Sprite2D
	_shadow.material = _paint.duplicate()
	_shadow.material.set_shader_parameter("shadow", true)
	_shadow.z_index = -1
	add_child(_shadow)
	add_child(_sprite)
	# Boîte utile de l'ombre (l'image est surtout horizontale).
	if not bounds.has(family):
		bounds[family] = tex.get_image().get_used_rect()
	var used: Rect2i = bounds[family]
	_half_size = Vector2(used.size) * s * 0.5
	position = Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y))
	_heading = randf() * TAU
	_pick_target()


## Vitesse actuelle : un poisson blessé (moins de la moitié de ses PV) panique et accélère.
func current_speed() -> float:
	var v: float = stats.speed * SPEED_PX * _speed_factor
	match family:
		FishDB.Category.CRUSTACE: v *= 0.38 if sin(beat * 3.2) < -0.3 else 1.1
		FishDB.Category.REQUIN: v *= 1.65 if sin(beat * 2.4) > 0.72 else 0.92
		FishDB.Category.MAGIQUE: v *= 0.85 + 0.28 * cos(beat * 4.0)
	if hp < max_hp * 0.5:
		v *= 1.5
	if fleeing:
		v *= 2.0
	return v


func _process(delta: float) -> void:
	beat += delta
	_retarget_timer -= delta
	if not fleeing and (position.distance_to(_target) < 30.0 or _retarget_timer <= 0.0):
		_pick_target()
	# Rotation limitée : le poisson vire progressivement vers sa cible.
	var wanted := (_target - position).angle()
	if family == FishDB.Category.MAGIQUE and not fleeing:
		wanted += sin(beat * 4.2) * 1.15
	var turn := deg_to_rad(stats.turn) * delta * (1.5 if hp < max_hp * 0.5 else 1.0)
	_heading = rotate_toward(_heading, wanted, turn)
	position += Vector2.from_angle(_heading) * current_speed() * delta
	# Rebond sur la rive : la cible reste toujours à portée du viseur.
	var safe := arena.grow(-25.0)
	if not fleeing and not safe.has_point(position):
		position = position.clamp(safe.position, safe.end - Vector2.ONE)
		_target = arena.get_center() + Vector2(randf_range(-120,120), randf_range(-55,55))
		_heading = (_target - position).angle()
	rotation = _heading
	# Petit balancement de nage.
	_sprite.rotation = sin(Time.get_ticks_msec() * 0.012 * stats.speed / 4.0) * 0.08
	if _flash > 0.0:
		_flash = max(_flash - delta * 4.0, 0.0)
	var depth := 0.5 + 0.5 * sin(beat * 1.8)
	_shadow.position = (Vector2(22, 32) * (0.65 + depth * 0.7)).rotated(-rotation)
	_shadow.rotation = _sprite.rotation
	_shadow.scale = _sprite.scale * (0.87 + depth * 0.07)
	_paint.set_shader_parameter("flash", _flash)
	var visibility := 1.
	if family == FishDB.Category.MAGIQUE:
		visibility -= .72*smoothstep(.72,1.,sin(beat*2.35))
	elif family == FishDB.Category.CRUSTACE:
		visibility -= .42*smoothstep(.6,1.,-sin(beat*3.2))
	for mat: ShaderMaterial in [_paint, _shadow.material]:
		mat.set_shader_parameter("visibility",visibility)
		mat.set_shader_parameter("phase", beat * 9.0)
	queue_redraw()
	if fleeing and not arena.grow(400).has_point(position):
		queue_free()


func _draw() -> void:
	var c := Ink.GOLD if boss else Color("adfff1a0")
	for i in 3:
		var phase := fmod(beat * 1.7 + float(i) / 3.0, 1.0)
		var start := Vector2(-_half_size.x * 0.65 - phase * 54, sin(phase * TAU) * 5)
		draw_arc(start, 5 + phase * 15, -1.15, 1.15, 12, Color(c, 0.75 * (1.0-phase)), 2.5, true)
	if boss:
		draw_set_transform(Vector2.ZERO, -rotation)
		var crown := PackedVector2Array([Vector2(-17,-34),Vector2(-24,-56),Vector2(-9,-47),Vector2(0,-62),Vector2(9,-47),Vector2(24,-56),Vector2(17,-34),Vector2(-17,-34)])
		draw_colored_polygon(crown, Ink.GOLD)
		draw_polyline(crown, Ink.DARK, 3.0, true)
		draw_arc(Vector2.ZERO, 71 + 4*sin(beat * 4), 0.0, TAU, 48, Ink.GOLD, 2, true)


func _pick_target() -> void:
	var margin := 60.0
	_target = Vector2(
		randf_range(arena.position.x + margin, arena.end.x - margin),
		randf_range(arena.position.y + margin, arena.end.y - margin))
	_retarget_timer = randf_range(2.0, 4.0)


## Vrai si le point (en pixels d'écran) touche l'ombre (ellipse autour du corps).
func hit_test(p: Vector2) -> bool:
	var local := (p - position).rotated(-rotation)
	var e := local / (_half_size + Vector2(8, 8))
	return e.length_squared() <= 1.0


## Distance du point au bord de l'ombre (0 si dedans), pour la jauge de précision.
func distance_to_body(p: Vector2) -> float:
	var local := (p - position).rotated(-rotation)
	var q := Vector2(max(abs(local.x) - _half_size.x, 0.0), max(abs(local.y) - _half_size.y, 0.0))
	return q.length()


func take_damage(amount: float) -> void:
	hp = max(hp - amount, 0.0)
	_flash = 1.0
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(0.88, 0.88), 0.06)
	tw.tween_property(self, "scale", Vector2.ONE, 0.12)


## Le poisson s'enfuit hors de l'écran puis disparaît.
func flee() -> void:
	fleeing = true
	var center := arena.get_center()
	var away := (position - center).normalized()
	if away == Vector2.ZERO:
		away = Vector2.RIGHT
	_target = position + away * 3000.0
