class_name CurveFollow
extends Node
## Les textes 3D (Label3D) et les sprites ne passent pas par le shader de courbure :
## ce petit nœud les fait descendre chaque image comme le sol du monde en rouleau,
## avec la même formule que shaders/curve.gdshaderinc.

const FLAT_ZONE := 17.0
var _target: Node3D
var _base := Vector3.ZERO
static var _curve := -1.0
## Les caméras d'un écran partagé (split.gd). Vide : celle de la fenêtre.
static var eyes: Array[Camera3D] = []


static func attach(target: Node3D) -> void:
	if target.has_node("CurveFollow"):
		return
	var f := CurveFollow.new()
	f.name = "CurveFollow"
	target.add_child(f)


func _ready() -> void:
	_target = get_parent() as Node3D
	_base = _target.position


## De combien un point du monde plat paraît plus bas, vu de cette caméra.
static func drop(cam: Camera3D, at: Vector3) -> float:
	if _curve < 0.0:
		var setting: Variant = ProjectSettings.get_setting("shader_globals/world_curve", {})
		_curve = float(setting.get("value", 0.0)) if setting is Dictionary else 0.0
	var fwd := -cam.global_basis.z
	var flat := Vector2(fwd.x, fwd.z)
	flat = flat.normalized() if flat.length() > 0.001 else Vector2(0, -1)
	var d := maxf(Vector2(at.x - cam.global_position.x, at.z - cam.global_position.z).dot(flat) - FLAT_ZONE, 0.0)
	return d * d * _curve


func _process(_delta: float) -> void:
	if not _target.is_visible_in_tree():
		return
	var cam := get_viewport().get_camera_3d()
	var holder := _target.get_parent() as Node3D
	if cam == null or holder == null:
		return
	# shortcut: une seule place pour toutes les vues, juste pour la plus proche ; un shader par texte réglerait les autres.
	for i in eyes.size():
		if i == 0 or eyes[i].global_position.distance_squared_to(holder.global_position) < cam.global_position.distance_squared_to(holder.global_position):
			cam = eyes[i]
	_target.position = _base + holder.global_basis.inverse() * Vector3(0, -drop(cam, holder.to_global(_base)), 0)
