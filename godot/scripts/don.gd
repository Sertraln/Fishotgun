class_name Don
extends Node3D
## Le Don en chair et en écailles : il respire, cligne, fume, ricane, marche avec sa canne et
## salue du chapeau. Modèle : tools/magouille.py ; ses bras se replient tout seuls (limb.gd).
## Il ne parle que dans la scène de fin (epilogue.gd).

const TITLE := "Don Magouille"
const LOOK := preload("res://assets/models/don_magouille.glb")
const UPPER := 0.34
const FORE := 0.34
## Ce qu'il tient passe dans l'anneau de ses doigts, à cette distance du poignet.
const GRIP := Vector3(0, 0, -0.19)
## Hauteur des hanches, et amplitude d'une enjambée.
const HIP := 0.55
const STRIDE := 0.5
const STEP_TIME := 0.4

var bits := {}
var arms := {}
## Où va son regard ; il y glisse.
var gaze := Vector3.ZERO
## Paupières (0 ouvertes, 0.45 fourbe, 1 closes) et gueule (0 à 1).
var squint := 0.0
var gape := 0.0
var cane_held := true
var hat_held := false
## Bras immobiles : quand il écrit, la respiration ne doit pas faire trembler la plume.
var steady := false
## Ce qu'il tient : objet → [côté, place dans la main].
var held := {}
var _trunk: Node3D
var _smoke: MultiMeshInstance3D
var _shadow: Node3D
var _look := Vector3.ZERO
var _lids := 0.0
var _jaw := 0.0
var _syllable := 0.0
var _clock := 0.0
var _hat_home := Transform3D()
var _hat_grip := Transform3D()
## Secousses du rire, et buste penché en avant.
var _shake := 0.0
var _bow := 0.0
var _walk := 0.0
var _phase := 0.0


func _init() -> void:
	name = "Don"


func _ready() -> void:
	var model: Node3D = LOOK.instantiate()
	add_child(model)
	Toon.apply(model)
	Toon.as_character(model)
	Toon.outline(model)
	for id in ["Corps", "JambeD", "JambeG", "Queue", "Tete", "Chapeau", "Machoire", "Fond", "Cigare", "Braise", "PaupiereD", "PaupiereG", "Canne", "Jeton"]:
		bits[id] = model.find_child(id, true, false)
	for side: String in ["D", "G"]:
		arms[side] = Limb.new(model, side, UPPER, FORE, pose("canne" if side == "D" else "hanche", side))
	# Le haut du corps se penche d'un bloc autour des hanches ; les jambes restent à terre.
	_trunk = Node3D.new()
	model.add_child(_trunk)
	for one: Node3D in model.get_children():
		if one is MeshInstance3D and one.name not in ["JambeD", "JambeG", "Canne"]:
			one.reparent(_trunk)
	_hat_home = bits.Chapeau.transform
	bits.Jeton.hide()
	bits.Braise.material_override = Props.material(Color("ff7a2a"), true)
	_smoke = puffs(bits.Braise, 7, Color(0.88, 0.86, 0.9, 0.62), {"period": 3.2, "rise": 0.95, "drift": 0.05, "sizes": Vector2(0.05, 0.3), "wind": Vector2(0.22, 0.1)})
	_shadow = Toon.blob_shadow(1.9)
	_shadow.position.y = 0.05
	add_child(_shadow)
	Dialogue.syllable.connect(func(): _syllable = 0.1)


## Bouffées en gros pixels : en boucle, ou une seule fois si « once » est donné (secondes).
static func puffs(parent: Node3D, count: int, tint: Color, look: Dictionary, spread := Vector3.ZERO, once := 0.0) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	many.mesh = quad
	many.instance_count = count
	for i in count:
		var a := TAU * i / count
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(cos(a), 0, sin(a)) * spread))
		many.set_instance_custom_data(i, Color((i + 0.5) / count, randf_range(0.75, 1.25), 0))
	var view := MultiMeshInstance3D.new()
	view.multimesh = many
	view.custom_aabb = AABB(Vector3.ONE * -6, Vector3.ONE * 12)
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/puff.gdshader")
	paint.set_shader_parameter("young", tint)
	paint.set_shader_parameter("old", Color(tint, tint.a * 0.35))
	for id: String in look:
		paint.set_shader_parameter(id, look[id])
	if Surge.tones and look.has("ember"):
		# Rien ne brûle dans les autres arènes.
		paint.set_shader_parameter("ember", 0.0)
		paint.set_shader_parameter("young", Color(Surge.tones[2], tint.a))
		paint.set_shader_parameter("old", Color(Surge.tones[1], tint.a * 0.35))
	view.material_override = paint
	parent.add_child(view)
	if once > 0.0:
		paint.set_shader_parameter("age", 0.0)
		var tw := view.create_tween()
		tw.tween_property(paint, "shader_parameter/age", 1.0, once).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_callback(view.queue_free)
	return view


# --- Poses ------------------------------------------------------------------------

static func pose(id: String, side: String) -> Limb.Pose:
	var s := 1.0 if side == "D" else -1.0
	match id:
		"canne":
			return Limb.Pose.new(Vector3(0.62 * s, 0.80, -0.30), Vector3(-0.15 * s, 0, -1), Vector3.UP, Vector3(s, -0.3, 0.7))
		"hanche":
			# Le poing sur la hanche, le coude bien dehors.
			return Limb.Pose.new(Vector3(0.66 * s, 0.76, -0.20), Vector3(-s, -0.1, -0.15), Vector3(0, 1, -0.3), Vector3(s, 0.1, 0.8))
		"revers":
			return Limb.Pose.new(Vector3(0.44 * s, 0.98, -0.50), Vector3(-0.8 * s, 0.5, 0.05), Vector3(0.4 * s, 0.8, 0), Vector3(s, -0.8, 0))
		"ballant":
			return Limb.Pose.new(Vector3(0.64 * s, 0.58, -0.06), Vector3(-0.1 * s, -0.9, -0.4), Vector3(0, 0.4, -1), Vector3(s, 0, 0.8))
		"offre":
			return Limb.Pose.new(Vector3(0.66 * s, 0.86, -0.46), Vector3(0.25 * s, 0.05, -1), Vector3.UP, Vector3(s, -0.6, 0.4))
	return Limb.Pose.new(Vector3(0.5 * s, 0.9, -0.4), Vector3.FORWARD, Vector3.UP, Vector3(s, -0.5, 0.4))


func gesture(side: String, id: String, time: float, arc := Vector3.ZERO) -> Tween:
	return arms[side].to(self, pose(id, side), time, arc)


## Pose telle que la main serre « at » (repère du Don), l'objet tenu dressé selon « up ».
static func holding(at: Vector3, way: Vector3, up: Vector3, elbow: Vector3) -> Limb.Pose:
	var made := Limb.Pose.new(at, way, up, elbow)
	made.wrist = at - Basis(made.turn) * GRIP
	return made


## Met un objet dans ses mains : il suit son buste.
func carry(thing: Node3D) -> void:
	_trunk.add_child(thing)


## L'objet suit cette main, depuis la place qu'il occupe à l'instant.
func grip(thing: Node3D, side: String) -> void:
	held[thing] = [side, arms[side].hand.global_transform.affine_inverse() * thing.global_transform]


# --- Chaque image -------------------------------------------------------------------

func _process(delta: float) -> void:
	_clock += delta
	var t := _clock if Game.motion else 0.0
	var breath := sin(t * 2.1)
	_syllable = maxf(0.0, _syllable - delta)
	var ease_in := func(speed: float) -> float: return 1.0 - exp(-speed * delta)
	_look = _look.lerp(gaze, ease_in.call(5.0))
	# Il cligne deux fois de suite, puis plus rien pendant un moment.
	var beat := fmod(t, 4.3)
	var wink := beat > 0.02 and (beat < 0.13 or (beat > 0.3 and beat < 0.4))
	_lids = lerpf(_lids, 1.0 if wink else squint, ease_in.call(30.0 if wink else 14.0))
	_jaw = lerpf(_jaw, maxf(gape, 0.55 if _syllable > 0.0 else 0.0), ease_in.call(24.0))
	for id in ["PaupiereD", "PaupiereG"]:
		bits[id].rotation.x = -0.74 * _lids
	bits.Machoire.rotation.x = -0.27 * _jaw
	bits.Fond.visible = _jaw < 0.05
	# Le cigare tressaute quand il parle, et la braise respire.
	bits.Cigare.rotation = Vector3(0.10 * _jaw + 0.02 * breath, 0.03 * sin(t * 1.3), 0)
	var glow := 0.5 + 0.5 * sin(t * 1.25)
	bits.Braise.scale = Vector3.ONE * (1.0 + 0.06 * glow)
	bits.Corps.scale = Vector3(1.0 + 0.006 * breath, 1.0 + 0.012 * breath, 1.0 + 0.012 * breath)
	bits.Queue.rotation = Vector3(0.06 * sin(t * 1.1), 0.34 * sin(t * 1.6) + 0.3 * _walk * sin(_phase * TAU), 0.08 * sin(t * 2.2))
	var hop := _shake * absf(sin(_clock * 15.0))
	var roll := 0.05 * _walk * sin(_phase * TAU) + 0.012 * sin(t * 0.8)
	var turn := Basis.from_euler(Vector3(-_bow - 0.03 * _walk + 0.05 * hop, 0.10 * _walk * sin(_phase * TAU), roll))
	var hips := Vector3(0, HIP, 0)
	_trunk.transform = Transform3D(turn, hips - turn * hips + Vector3(0, 0.02 * hop - _drop(), 0))
	bits.Tete.rotation = _look + Vector3(0.02 * breath + 0.13 * hop + 0.03 * _syllable * 10.0, 0.04 * sin(t * 0.7) - 0.08 * _walk * sin(_phase * TAU), 0.02 * sin(t * 0.9) - roll)
	for side: String in arms:
		arms[side].sway = Vector3.ZERO if steady else Vector3(0, 0.012 * breath + 0.03 * hop, 0)
	if _walk > 0.0:
		_swing_arms()
	for side: String in arms:
		arms[side].settle()
	if cane_held:
		bits.Canne.global_transform = arms.D.hand.global_transform * Transform3D(Basis.IDENTITY, GRIP)
		if _walk == 0.0:
			# À l'arrêt elle reste plantée droite, même quand il s'incline.
			bits.Canne.basis = Basis.IDENTITY
			bits.Canne.position.y = 0.80
	if hat_held:
		bits.Chapeau.global_transform = arms.G.hand.global_transform * _hat_grip
	for thing: Node3D in held:
		thing.global_transform = arms[held[thing][0]].hand.global_transform * (held[thing][1] as Transform3D)


# --- Rire et parole -------------------------------------------------------------------

func speak(copy: String) -> void:
	await Dialogue.say(TITLE, [copy])


## Hé hé hé : la tête monte et descend, la gueule s'entrouvre à chaque coup, les épaules suivent.
func laugh(count := 6) -> void:
	squint = 0.5
	_exhale()
	create_tween().tween_property(self, "_shake", 1.0, 0.15)
	for i in count:
		Music.hear(Voice.chuckle(TITLE, i), -4.0 - 0.8 * i)
		gape = 0.85 - 0.06 * i
		gaze = Vector3(0.16 - 0.02 * i, gaze.y, 0.10 if i % 2 else 0.05)
		await get_tree().create_timer(0.11, false).timeout
		gape = 0.12
		gaze.x -= 0.17
		await get_tree().create_timer(0.09 + 0.012 * i, false).timeout
	gape = 0.0
	create_tween().tween_property(self, "_shake", 0.0, 0.3)


## Une grosse bouffée qui sort du coin de la gueule.
func _exhale() -> void:
	Music.foley("souffle", -12.0)
	var from := Node3D.new()
	bits.Tete.add_child(from)
	from.position = Vector3(0.34, -0.12, -0.98)
	puffs(from, 9, Color(0.9, 0.88, 0.92, 0.7), {"rise": 0.3, "drift": 0.4, "sizes": Vector2(0.08, 0.42), "wind": Vector2(0.0, 0.0)}, Vector3.ONE * 0.05, 1.9)
	get_tree().create_timer(2.0, false).timeout.connect(from.queue_free)


# --- Le chapeau -----------------------------------------------------------------------

## Il penche la tête, prend le bord entre ses doigts, s'incline chapeau bas, et le remet.
func salute() -> void:
	squint = 0.0
	gaze = Vector3(-0.05, 0.0, 0.24)
	# Le bord gauche du chapeau, là où sa tête sera.
	var tilted := Transform3D(Basis.from_euler(gaze), bits.Tete.position)
	var brim := func() -> Limb.Pose: return holding(tilted * (_hat_home * Vector3(-0.45, 0.04, -0.06)), Vector3(0.7, 0.62, -0.05), Vector3(0, 0.1, -1), Vector3(-1, -0.4, 0.2))
	await arms.G.to(self, brim.call(), 0.55, Vector3(-0.16, 0, -0.18)).finished
	Music.foley("etoffe", -6.0)
	_hat_grip = arms.G.hand.global_transform.affine_inverse() * bits.Chapeau.global_transform
	hat_held = true
	# Un coup d'œil sous le bord, puis la révérence.
	await arms.G.to(self, holding(Vector3(-0.72, 2.02, -0.26), Vector3(0.55, 0.8, -0.1), Vector3(0, 0.25, -1), Vector3(-1, -0.3, 0.2)), 0.4, Vector3(-0.06, 0.08, 0)).finished
	create_tween().tween_property(self, "_bow", 0.34, 0.6).set_trans(Tween.TRANS_SINE)
	gaze = Vector3(-0.12, 0.0, 0.06)
	squint = 0.9
	await arms.G.to(self, holding(Vector3(-0.92, 1.34, -0.52), Vector3(-0.35, 0.25, -0.9), Vector3(-0.35, 0.9, 0.1), Vector3(-1, -0.5, 0.2)), 0.65, Vector3(-0.22, 0.05, -0.1)).finished
	await get_tree().create_timer(0.55, false).timeout
	create_tween().tween_property(self, "_bow", 0.0, 0.6).set_trans(Tween.TRANS_SINE)
	squint = 0.0
	gaze = Vector3(-0.05, 0.0, 0.24)
	await arms.G.to(self, brim.call(), 0.8, Vector3(-0.3, 0.2, -0.05)).finished
	hat_held = false
	# Il l'enfonce d'une tape.
	Music.sfx("knock")
	bits.Chapeau.transform = _hat_home
	var tap := create_tween()
	tap.tween_property(bits.Chapeau, "position:y", _hat_home.origin.y - 0.05, 0.07)
	tap.tween_property(bits.Chapeau, "position:y", _hat_home.origin.y, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	gaze = Vector3.ZERO
	await gesture("G", "ballant", 0.55, Vector3(-0.2, 0, -0.1)).finished


# --- Le jeton -------------------------------------------------------------------------

## Pile ou face : le jeton file en l'air en tournant, et retombe dans son poing.
func flip_coin() -> void:
	await gesture("G", "offre", 0.4).finished
	var coin: Node3D = bits.Jeton
	var hand: Vector3 = arms.G.now.wrist + Basis(arms.G.now.turn) * (GRIP + Vector3(0, 0.15, 0))
	coin.show()
	gaze = Vector3(0.1, 0.35, 0)
	Music.foley("jeton", -6.0)
	arms.G.to(self, Limb.mix(pose("offre", "G"), pose("revers", "G"), 0.12), 0.12)
	await create_tween().tween_method(func(t: float):
		coin.position = hand + Vector3.UP * 0.72 * 4.0 * t * (1.0 - t)
		coin.rotation.x = t * TAU * 5.0, 0.0, 1.0, 0.75).finished
	Music.foley("jeton", -12.0, 1.3)
	coin.hide()
	gaze = Vector3.ZERO
	gesture("G", "hanche", 0.5)


# --- La marche ------------------------------------------------------------------------

## Il va d'un point à l'autre (repère du monde) sans jamais glisser : la jambe d'appui recule
## exactement de ce que le corps avance.
func stroll(points: Array[Vector3]) -> void:
	for goal in points:
		var last := goal == points[-1]
		while true:
			var way := goal - global_position
			way.y = 0.0
			if way.length() < (0.05 if last else 0.35):
				break
			var delta := get_process_delta_time()
			var facing := atan2(-way.x, -way.z)
			# Demi-tour : il tourne d'abord sur place, à petits pas.
			var bend := clampf(1.7 - absf(angle_difference(rotation.y, facing)), 0.3, 1.0)
			_walk = move_toward(_walk, minf(bend, clampf(way.length() / 0.45, 0.3, 1.0) if last else 1.0), delta * 2.6)
			var before := _phase
			_phase += delta / (2.0 * STEP_TIME)
			if floorf(before * 2.0) != floorf(_phase * 2.0):
				Music.sfx("step")
			rotation.y = rotate_toward(rotation.y, facing, delta * 3.2)
			# Il avance droit devant lui : le virage s'arrondit tout seul.
			var ahead := (-global_basis.z.normalized()).lerp(way.normalized(), 0.35).normalized()
			var speed := 2.0 * HIP * sin(STRIDE * _walk) / STEP_TIME
			global_position += ahead * minf(speed * delta, way.length())
			_legs()
			await get_tree().process_frame
	# Le dernier pied rejoint l'autre.
	var from := _walk
	await create_tween().tween_method(func(t: float):
		_walk = from * (1.0 - t)
		_legs(), 0.0, 1.0, 0.28).finished
	_walk = 0.0
	gesture("D", "canne", 0.3)
	gesture("G", "ballant", 0.3)


## Son haut-de-forme est un chapeau claque : il s'aplatit pour passer sous un toit.
func snap_hat() -> void:
	Music.sfx("knock")
	gaze = Vector3(-0.2, 0, 0)
	create_tween().tween_property(bits.Chapeau, "scale:y", 0.36, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Penché en avant de tant (0 : droit).
func stoop(by: float, time: float) -> void:
	create_tween().tween_property(self, "_bow", by, time).set_trans(Tween.TRANS_SINE)


## Assis dans la voiture : les jambes devant lui, la canne couchée ; ni ombre ni fumée à travers la tôle.
func sit(time: float) -> void:
	_shadow.hide()
	_smoke.hide()
	create_tween().tween_callback(bits.Canne.hide).set_delay(time * 0.7)
	for id: String in ["JambeD", "JambeG"]:
		create_tween().tween_property(bits[id], "rotation:x", 1.35, time).set_trans(Tween.TRANS_SINE)


func _legs() -> void:
	for id: String in ["JambeD", "JambeG"]:
		var p := fposmod(_phase + (0.0 if id == "JambeD" else 0.5), 1.0)
		var angle: float
		var lift := 0.0
		if p < 0.5:
			# Appui : le pied part devant et recule à vitesse constante.
			angle = lerpf(1.0, -1.0, p * 2.0)
		else:
			angle = lerpf(-1.0, 1.0, smoothstep(0.0, 1.0, p * 2.0 - 1.0))
			lift = 0.09 * sin((p * 2.0 - 1.0) * PI) * _walk
		bits[id].rotation.x = angle * STRIDE * _walk
		bits[id].position.y = HIP + lift - _drop()


## Jambes écartées, les hanches descendent d'autant.
func _drop() -> float:
	var p := fposmod(_phase * 2.0, 1.0)
	return HIP * (1.0 - cos(lerpf(1.0, -1.0, p) * STRIDE * _walk))


## La canne se plante avec le pied gauche ; l'autre bras balance à l'opposé.
func _swing_arms() -> void:
	var p := fposmod(_phase + 0.5, 1.0)
	var reach := lerpf(1.0, -1.0, p * 2.0) if p < 0.5 else lerpf(-1.0, 1.0, smoothstep(0.0, 1.0, p * 2.0 - 1.0))
	var lift := 0.0 if p < 0.5 else 0.08 * sin((p * 2.0 - 1.0) * PI)
	var cane := holding(Vector3(0.64, 0.80 + lift * _walk, -0.36 - 0.10 * reach * _walk), Vector3(-0.1, -0.12 * reach * _walk, -1), Vector3(0, 1, 0.22 * reach * _walk), Vector3(1, -0.3, 0.7))
	arms.D.now = Limb.mix(pose("canne", "D"), cane, _walk)
	var other := pose("ballant", "G")
	other.wrist += Vector3(0.03 * reach, 0.05 * absf(reach), 0.24 * reach) * _walk
	other.turn = other.turn * Quaternion(Vector3.RIGHT, -0.4 * reach * _walk)
	arms.G.now = other
