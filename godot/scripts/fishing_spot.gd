class_name FishingSpot
extends Interactable
## On pêche partout le long des rives : il n'y a qu'un banc, qui vient nager devant le lapin
## dès que l'eau est à portée de fusil. Chaque joueur a le sien.
const REACH := 3.2          # le bord de l'eau à cette distance suffit
const SWIM_DEPTH := 1.7     # mètres d'eau libre autour du banc
const FADE := 0.3

var world: Node3D
var who: CharacterBody3D
var zone := 0
var lake := 0
var swimmers: Array[MeshInstance3D] = []
var clock := 0.0
var _open := false
var _shown := 0.0
var _tick := 0.0
var _goal := Vector3.INF

func _ready() -> void:
	super._ready()
	for i in 3:
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * (2.12 - 0.32*i)
		var shadow := MeshInstance3D.new()
		shadow.mesh = plane
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/shoal.gdshader")
		paint.set_shader_parameter("phase", i*1.9)
		paint.set_shader_parameter("shore_map", Trails.SHORE)
		paint.set_shader_parameter("shore_span", Trails.SPAN)
		paint.set_shader_parameter("mosaic", Trails.WATER_MOSAIC)
		shadow.material_override = paint
		add_child(shadow)
		swimmers.append(shadow)

func player_inside() -> bool:
	return _open

func holds(one: Node3D) -> bool:
	return _open and one == who

func _process(delta: float) -> void:
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.12
		seek(who.global_position)
	# Le banc plonge avant de changer de place, puis remonte.
	var here := _open and global_position.distance_to(_goal) < 4.5
	_shown = move_toward(_shown, 1.0 if here else 0.0, delta / FADE)
	if _open and not here and _shown <= 0.0:
		_settle()
	visible = _shown > 0.0
	if not visible:
		return
	clock += delta
	for i in swimmers.size():
		var a := clock*(0.78+0.07*i)+i*TAU/3.0
		var u := 1.33-0.18*i
		var v := 0.69+0.12*i
		swimmers[i].position = Vector3(u*cos(a), i*0.009, v*sin(a))
		swimmers[i].rotation.y = atan2(-v*cos(a), -u*sin(a))
		swimmers[i].material_override.set_shader_parameter("shown", _shown)

## Cherche l'eau à portée du point « from » : _open dit si on peut y pêcher.
func seek(from: Vector3) -> void:
	_open = false
	var best := INF
	for r: float in [1.0, 2.0, REACH, 4.4, 5.6, 7.0]:
		for i in 16:
			var q := from + Vector3.RIGHT.rotated(Vector3.UP, i*TAU/16.0)*r
			var deep := Trails.depth(q.x, q.z)
			# Sous le pont ou la glace, on ne verrait pas les poissons ; en mer, il n'y en a pas.
			if deep <= 0.1 or not FishDB.is_lake(Trails.lake_at(q.x, q.z)) or Pays.zone(q.x, q.z) == Pays.MER or Bridge.gap(q.x, q.z) < Bridge.HALF_WIDTH + 1.1 or Glacier.iced(q.x, q.z, 0.8) or absf(from.y - world.water_level(q.x, q.z)) > 1.9:
				continue
			if r <= REACH:
				_open = true
			# De l'eau libre, pas trop loin, et de préférence près d'où il nage déjà.
			var score := r + 4.0*maxf(SWIM_DEPTH - deep, 0.0) + 0.3*minf(q.distance_to(global_position), 6.0)
			if score < best:
				best = score
				_goal = q
	if not _open:
		return
	_goal.y = world.water_level(_goal.x, _goal.z) + 0.013
	lake = Trails.lake_at(_goal.x, _goal.z)
	zone = FishDB.lake_families(lake)[-1]
	prompt = "[E]   Pêcher   /   " + Game.lake_name(lake)

func _settle() -> void:
	global_position = _goal
	for i in swimmers.size():
		var family := FishDB.Category.REQUIN if zone in [FishDB.Category.REQUIN, FishDB.Category.VOLCANIQUE] and i == 0 else FishDB.Category.COMMUN
		var paint: ShaderMaterial = swimmers[i].material_override
		paint.set_shader_parameter("shape", load(FishDB.CATEGORY_SHADOWS[family]))
		paint.set_shader_parameter("water_level", _goal.y)
