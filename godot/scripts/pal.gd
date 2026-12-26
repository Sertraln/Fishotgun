class_name Pal
extends Node3D
## Un joueur en ligne, vu de chez nous : son lapin marche là où il marche chez lui (net.gd). Il ne pousse personne.

var peer := 0
var seat := 0
var hero := -1
## À terre, pendant le combat d'un boss.
var down := false
var _model: Node3D
var _anim: AnimationPlayer
var _badge: Label3D
var _shadow: MeshInstance3D
var _carried: Node3D
var _look := ""
var _speed := 0.0
var _stride := 0.0
var _yaw := 0.0


func _ready() -> void:
	_shadow = Toon.blob_shadow(0.9)
	add_child(_shadow)
	_shadow.position.y = 0.03
	_badge = Label3D.new()
	_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_badge.font_size = 64
	_badge.pixel_size = 0.0065
	_badge.outline_size = 22
	_badge.outline_modulate = Ink.DARK
	add_child(_badge)
	CurveFollow.attach(_badge)
	hide()


func number() -> int:
	return seat


func which() -> int:
	return maxi(0, hero)


func heading() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, _yaw)


## Son lapin, son numéro et ce qu'il porte.
func dress(who: Dictionary, place: int, carried: Dictionary) -> void:
	seat = place
	peer = who.peer
	if hero != who.hero:
		hero = who.hero
		_look = ""
		if _model:
			_model.queue_free()
		_model = (Kin.LIST[hero].model as PackedScene).instantiate()
		_model.scale = Vector3.ONE * Kin.LIST[hero].size
		add_child(_model)
		Toon.apply(_model)
		Toon.as_character(_model)
		Toon.outline(_model)
		Alive.give(_model, Kin.LIST[hero].id)
		_anim = _model.find_children("*", "AnimationPlayer", true, false).pop_front()
		for a in ["reste", "walk"]:
			_anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		_badge.position.y = 2.75 * Kin.LIST[hero].size
	_badge.modulate = Kin.SEATS[seat]
	var look := str(carried)
	if look == _look:
		return
	_look = look
	var gun := _model.find_child("Shotgun", true, false) as MeshInstance3D
	if gun:
		gun.visible = carried.get("gun", "") != ""
		if gun.visible:
			Weapons.dress(gun, carried.gun, carried.skin)
	if _carried:
		_carried.queue_free()
		_carried = null
	if carried.get("fish"):
		_carried = FishModel.build(carried.fish)
		_model.add_child(_carried)
		_carried.position = Vector3(0.0, maxf(0.85, FishModel.bulk(carried.fish).y * 0.5 + 0.12), -0.75)


## Où il en est ; « here » est l'endroit où nous sommes.
func follow(now: Dictionary, here: String, delta: float) -> void:
	var shown: bool = hero >= 0 and here != Net.AWAY and now.get("place", Net.AWAY) == here
	if not shown:
		hide()
		return
	var at: Vector3 = now.at
	# Il vient d'arriver, ou il a pris le bus : pas de glissade à travers le village.
	var k := 1.0 if not visible or global_position.distance_to(at) > 8.0 else 1.0 - exp(-13.0 * delta)
	global_position = global_position.lerp(at, k)
	_yaw = lerp_angle(_yaw, now.yaw, k)
	_speed = lerpf(_speed, now.speed, k)
	show()
	_model.rotation = Vector3(0.0, _yaw, 0.0)
	_shadow.visible = not now.air
	_stride += delta * _speed * 2.3
	var moving := _speed > 0.4
	if moving and not now.air:
		_model.rotation.x = -0.21 if _speed > 6.25 else -0.055
		_model.rotation.z = sin(_stride) * 0.045
	var wanted: String = "walk" if moving or now.air else "reste"
	if _anim.current_animation != wanted:
		_anim.play(wanted, 0.2)
	_anim.speed_scale = 0.25 if now.air else clampf(_speed * 0.24, 0.65, 2.2) if moving else 1.0
	if down:
		_model.rotation.x = -PI / 2.0
	_badge.text = "P%d%s" % [seat + 1, "  pêche…" if now.fishing else ""]
