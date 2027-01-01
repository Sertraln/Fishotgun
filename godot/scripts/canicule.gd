class_name Canicule
extends CanvasLayer
## Le Désert n'a pas de porte : on y entre, mais sans bottes le sable cuit les pattes. L'air tremble, le lapin fume,
## s'écroule, et se réveille là d'où il venait. Avec les bottes, le premier pas ouvre la zone. Frontieres le fait vivre.

## Secondes qu'il tient, et qu'il met à refroidir.
const HOLD := 3.5
const COOL := 1.2

var world: Node3D
## Par joueur : sa chaleur de 0 à 1, sa feuille d'écran, sa fumée, et s'il est tombé.
var _heat := {}
var _sheets := {}
var _smoke := {}
var _fallen := {}


func _init(w: Node3D) -> void:
	world = w
	# Au-dessus du filtre de l'image (ds_screen.gd), sous toutes les interfaces.
	layer = -90


## À chaque pas de physique. « burning » : il est sur le sable, zone fermée ; « home » : où il reviendra.
func suffer(one: CharacterBody3D, burning: bool, home: Vector3, delta: float) -> void:
	var seat: int = one.seat
	if _fallen.has(seat):
		return
	if burning and Game.items.has(Textes.field("porte.desert", "objet")):
		Game.zones[Pays.NAMES[Pays.DESERT]] = true
		Game.changed.emit()
		Game.save()
		world.hud.toast(Textes.field("porte.desert", "ouverte"), seat)
		return
	var heat := clampf(_heat.get(seat, 0.0) + (delta / HOLD if burning else -delta / COOL), 0.0, 1.0)
	_heat[seat] = heat
	if heat == 0.0:
		if _sheets.has(seat):
			_clear(seat)
		return
	if not _sheets.has(seat):
		_sheets[seat] = _sheet()
		_smoke[seat] = Don.puffs(one, 7, Color(1.0, 0.95, 0.88, 0.7), {"period": 1.1, "rise": 1.5, "drift": 0.3, "sizes": Vector2(0.12, 0.5)}, Vector3(0.22, 0, 0.22))
	var sheet: ColorRect = _sheets[seat]
	var pane: Rect2 = world.split.frame_of(one)
	sheet.position = pane.position
	sheet.size = pane.size
	sheet.material.set_shader_parameter("heat", heat)
	if heat == 1.0:
		_drop(one, home)


func _sheet() -> ColorRect:
	var made := ColorRect.new()
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.material = ShaderMaterial.new()
	made.material.shader = preload("res://shaders/canicule.gdshader")
	# Une valeur de départ, sans quoi l'animation ne sait pas d'où partir.
	made.material.set_shader_parameter("white", 0.0)
	made.material.set_shader_parameter("still", 0.0 if Game.motion else 1.0)
	add_child(made)
	return made


func _clear(seat: int) -> void:
	_sheets[seat].queue_free()
	_sheets.erase(seat)
	if is_instance_valid(_smoke[seat]):
		_smoke[seat].queue_free()
	_smoke.erase(seat)


## Il tombe raide, tout blanchit, et il se relève au frais.
func _drop(one: CharacterBody3D, home: Vector3) -> void:
	var seat: int = one.seat
	_fallen[seat] = true
	var glare: ShaderMaterial = _sheets[seat].material
	one.stop_momentum()
	one.set_controls_enabled(false, true)
	one.set_physics_process(false)
	Music.sfx("slam", one)
	var fall := one.create_tween()
	fall.tween_property(one.model, "rotation:x", -PI / 2.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	fall.tween_interval(0.5)
	fall.tween_property(glare, "shader_parameter/white", 1.0, 0.5)
	await fall.finished
	one.model.rotation.x = 0.0
	one.set_physics_process(true)
	# Le dos au Désert, il se retrouve face à lui : il voit ce qui l'a eu.
	one.arrive(home + Vector3.UP * 0.1, one.global_position, true)
	_heat[seat] = 0.0
	glare.set_shader_parameter("heat", 0.0)
	world.hud.toast(Textes.field("porte.desert", "fermee"), seat)
	var wake := one.create_tween()
	wake.tween_property(glare, "shader_parameter/white", 0.0, 0.6)
	await wake.finished
	one.set_controls_enabled(true, true)
	_clear(seat)
	_fallen.erase(seat)
