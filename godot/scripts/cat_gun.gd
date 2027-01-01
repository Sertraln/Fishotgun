class_name CatGun
## Clin d'œil à Postal 2 : un chat roux enfilé au bout du fusil à pompe.
## Le chat se pose au bout de l'arme portée, quelle qu'elle soit (canon le long de -Y
## dans l'espace du mesh) et miaule à chaque tir quand il est équipé.

const NODE := "CatMuzzle"

static var _meow: AudioStreamWAV


## Un chat roux tigré, l'arrière-train à l'origine, la tête vers +Z, en mètres.
static func build_cat(parent: Node3D) -> Node3D:
	var cat: Node3D = (load("res://assets/models/curios/chat.glb") as PackedScene).instantiate()
	cat.name = "Cat"
	parent.add_child(cat)
	Toon.apply(cat)
	return cat


## Pose (ou retire) le chat au bout d'un mesh Shotgun, selon Game.cat_gun.
static func attach(gun: MeshInstance3D, on: bool) -> void:
	if gun == null:
		return
	var old := gun.get_node_or_null(NODE)
	if not on:
		if old:
			old.queue_free()
		return
	if not gun.has_node("Monture"):
		# Pas encore d'arme en main : il attendra la première.
		return
	var mouth: Vector3 = (gun.get_node("Monture/Bouche") as Node3D).position
	var tip := mouth + Vector3(0, 0.12, 0)
	if old:
		old.position = tip
		return
	var holder := Node3D.new()
	holder.name = NODE
	gun.add_child(holder)
	# Le chat regarde le long du canon (-Y du mesh), le dos du côté -Z (dessus du fusil).
	holder.transform = Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0)), tip)
	holder.scale = Vector3.ONE * 2.6
	build_cat(holder).position = Vector3(0, -0.03, -0.1)


## « Miaou » synthétique : une voyelle qui monte puis retombe, avec un léger vibrato.
static func meow() -> AudioStreamWAV:
	if _meow:
		return _meow
	var rate := 22050
	var length := 0.55
	var count := int(rate * length)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in count:
		var t := float(i) / count
		var pitch := lerpf(520.0, 880.0, smoothstep(0.0, 0.35, t)) - 380.0 * smoothstep(0.4, 1.0, t)
		pitch += sin(t * 60.0) * 18.0
		phase += TAU * pitch / rate
		# Formants grossiers : « mi » clair au début, « aou » plus sombre ensuite.
		var bright := 1.0 - smoothstep(0.3, 0.9, t)
		var s := sin(phase) + 0.5 * sin(phase * 2.0) + (0.45 * bright + 0.15) * sin(phase * 3.0) + 0.2 * bright * sin(phase * 4.0)
		var env := smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.7, 1.0, t))
		data.encode_s16(i * 2, int(clampf(s * env * 0.32, -1.0, 1.0) * 32767.0))
	_meow = AudioStreamWAV.new()
	_meow.format = AudioStreamWAV.FORMAT_16_BITS
	_meow.mix_rate = rate
	_meow.data = data
	return _meow
