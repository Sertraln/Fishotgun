class_name CatGun
## Clin d'œil à Postal 2 : un chat roux enfilé au bout du fusil à pompe.
## Le chat se pose au bout du canon du modèle « Shotgun » (canon le long de -Y
## dans l'espace du mesh) et miaule à chaque tir quand il est équipé.

## Bout du canon dans l'espace du mesh Shotgun (mesures sur player_rounded.glb).
const MUZZLE := Vector3(0, -2.05, -0.2)
const NODE := "CatMuzzle"

static var _meow: AudioStreamWAV


## Un chat roux, l'arrière-train à l'origine, la tête vers +Z, en mètres.
static func build_cat(parent: Node3D) -> Node3D:
	var cat := Node3D.new()
	cat.name = "Cat"
	parent.add_child(cat)
	var fur := Color("e8822e")
	var dark := Color("b4561c")
	var white := Color("fff4e6")
	Props.part(cat, "ball", Vector3(0, 0, 0.3), Vector3(0.3, 0.28, 0.6), fur)
	for i in 3:
		Props.part(cat, "box", Vector3(0, 0.1, 0.16 + i * 0.13), Vector3(0.28, 0.08, 0.04), dark)
	Props.part(cat, "ball", Vector3(0, -0.06, 0.42), Vector3(0.2, 0.14, 0.3), white)
	# Tête, oreilles pointues, yeux écarquillés.
	Props.part(cat, "ball", Vector3(0, 0.08, 0.66), Vector3(0.28, 0.25, 0.25), fur)
	Props.part(cat, "ball", Vector3(0, 0.03, 0.77), Vector3(0.13, 0.09, 0.07), white)
	Props.part(cat, "ball", Vector3(0, 0.07, 0.8), Vector3(0.035, 0.03, 0.02), Color("e86a7a"))
	for side in [-1, 1]:
		var ear := Props.part(cat, "box", Vector3(0.08 * side, 0.21, 0.64), Vector3(0.08, 0.1, 0.04), fur)
		ear.rotation = Vector3(0, 0, -0.4 * side)
		Props.part(cat, "ball", Vector3(0.065 * side, 0.12, 0.775), Vector3(0.07, 0.08, 0.03), white)
		Props.part(cat, "ball", Vector3(0.065 * side, 0.12, 0.79), Vector3(0.03, 0.05, 0.02), Color("1d1a18"))
		Props.part(cat, "box", Vector3(0.1 * side, 0.03, 0.79), Vector3(0.1, 0.008, 0.008), white).rotation.z = 0.2 * side
		# Pattes qui pendent dans le vide.
		for z in [0.12, 0.5]:
			Props.part(cat, "drum", Vector3(0.09 * side, -0.16, z), Vector3(0.07, 0.16, 0.07), fur)
			Props.part(cat, "ball", Vector3(0.09 * side, -0.25, z + 0.01), Vector3(0.08, 0.05, 0.09), white)
	# Queue dressée de surprise.
	var tail := Props.part(cat, "drum", Vector3(0, 0.18, -0.04), Vector3(0.06, 0.32, 0.06), fur)
	tail.rotation.x = -0.35
	Props.part(cat, "ball", Vector3(0, 0.34, -0.1), Vector3(0.07, 0.07, 0.07), dark)
	return cat


## Pose (ou retire) le chat au bout d'un mesh Shotgun, selon Game.cat_gun.
static func attach(gun: Node3D, on: bool) -> void:
	if gun == null:
		return
	var old := gun.get_node_or_null(NODE)
	if not on:
		if old:
			old.queue_free()
		return
	if old:
		return
	var holder := Node3D.new()
	holder.name = NODE
	gun.add_child(holder)
	# Le chat regarde le long du canon (-Y du mesh), le dos du côté +Z (dessus du fusil).
	holder.transform = Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)), MUZZLE)
	holder.scale = Vector3.ONE * 2.6
	build_cat(holder).position = Vector3(0, -0.05, -0.06)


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
