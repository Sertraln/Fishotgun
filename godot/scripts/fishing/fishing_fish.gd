class_name FishingFish
extends Node2D
## Ombre de poisson qui nage dans l'écran de pêche (vue de dessus).
## Corrige le comportement Ursina : un seul système de coordonnées (pixels d'écran)
## pour le poisson, le viseur et la zone de pression.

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

var _sprite: Sprite2D
var _heading := 0.0
var _target := Vector2.ZERO
var _half_size := Vector2(60, 20)
var _flash := 0.0
var _retarget_timer := 0.0


func setup(fish_index: int, area: Rect2) -> void:
	index = fish_index
	stats = FishDB.stats(index)
	max_hp = stats.hp
	hp = max_hp
	arena = area
	_sprite = Sprite2D.new()
	var tex: Texture2D = load(FishDB.shadow_path(index))
	_sprite.texture = tex
	var s: float = BASE_WIDTH * stats.size / tex.get_width()
	_sprite.scale = Vector2(s, s)
	# Les calmars "magiques" ont la tête à gauche dans l'image : on les retourne.
	if FishDB.get_fish(index).category == FishDB.Category.MAGIQUE:
		_sprite.flip_h = true
	_sprite.modulate = Color(0, 0, 0, 0.55)
	add_child(_sprite)
	# Boîte utile de l'ombre (l'image est surtout horizontale).
	var used := tex.get_image().get_used_rect()
	_half_size = Vector2(used.size) * s * 0.5
	position = Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y))
	_heading = randf() * TAU
	_pick_target()


## Vitesse actuelle : un poisson blessé (moins de la moitié de ses PV) panique et accélère.
func current_speed() -> float:
	var v: float = stats.speed * SPEED_PX
	if hp < max_hp * 0.5:
		v *= 1.5
	if fleeing:
		v *= 2.0
	return v


func _process(delta: float) -> void:
	_retarget_timer -= delta
	if not fleeing and (position.distance_to(_target) < 30.0 or _retarget_timer <= 0.0):
		_pick_target()
	# Rotation limitée : le poisson vire progressivement vers sa cible.
	var wanted := (_target - position).angle()
	var turn := deg_to_rad(stats.turn) * delta * (1.5 if hp < max_hp * 0.5 else 1.0)
	_heading = rotate_toward(_heading, wanted, turn)
	position += Vector2.from_angle(_heading) * current_speed() * delta
	rotation = _heading
	# Petit balancement de nage.
	_sprite.rotation = sin(Time.get_ticks_msec() * 0.012 * stats.speed / 4.0) * 0.08
	if _flash > 0.0:
		_flash = max(_flash - delta * 4.0, 0.0)
	var dark := 0.55 + 0.35 * _flash
	_sprite.modulate = Color(_flash * 0.8, 0, 0, dark)
	if fleeing and not arena.grow(400).has_point(position):
		queue_free()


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


## Distance du point au bord de l'ombre (0 si dedans), pour la jauge de pression.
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
