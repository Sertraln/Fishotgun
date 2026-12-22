extends Control
## Dialogue du marchand. Les voyelles pilotent les formants et le rythme des gestes.
signal closed(trade: bool)

const VOWELS := ["aàâ","eéèêë","iîïy","oô","uùû"]
const FORMANTS := [Vector2(840,1430),Vector2(540,1980),Vector2(320,2490),Vector2(490,900),Vector2(340,1320)]
static var sounds: Array[AudioStreamWAV] = []

var npc: Node3D
var rest: Transform3D
var speech: Label
var bubble: Panel
var voice: AudioStreamPlayer
var talk_cam: Camera3D
var normal_cam: Camera3D
var rabbit: CharacterBody3D
var clock := 0.0
var gesture := 1.0
var cadence := 0.0
var beat := 0
var done := false
var line := ""
## Bulles à dire l'une après l'autre ; « line » est celle qu'on lit.
var lines: PackedStringArray = []
var page := 0
var next: Button

func open(world: Node3D) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	npc = world.get_node("Shopkeeper")
	rest = npc.transform
	normal_cam = world.player.camera
	talk_cam = Camera3D.new()
	world.add_child(talk_cam)
	var point := npc.global_position + Vector3.UP*1.14
	talk_cam.global_position = point + Vector3(0.18,0.38,3.98)
	talk_cam.look_at(point - Vector3.UP*0.10)
	rabbit = world.player
	rabbit.hide()
	talk_cam.fov = 52.0
	talk_cam.make_current()
	if sounds.is_empty():
		for i in FORMANTS.size():
			sounds.append(_voice_sample(i))
	voice = AudioStreamPlayer.new()
	voice.bus = "Effects"
	voice.volume_db = -6
	add_child(voice)
	lines = ["Salut, grandes oreilles ! Vise une ombre, puis garde-la en joue. Je rachète tes prises !"]
	if not Game.tutorial_done:
		lines = [
			"Vise les ombres et tire au clic (ou à la manette, appuie au bon moment) !",
			"Ton sac a trois places : apporte-moi tes prises, et je te vendrai de vraies armes.",
			"Aux arrêts, appelle le FishoBus avec %s." % Game.key_name("interact"),
		]
		Game.tutorial_done = true
		Game.save()
	elif Game.total_value() > 0:
		lines = ["Ça sent la marée ! Ton sac vaut %d \ue000. On fait affaire ?" % Game.total_value()]
	elif Weapons.LIST.keys().any(func(id): return Weapons.cost(id) > 0 and Weapons.cost(id) <= Game.scales):
		lines = ["Hé, l'oreillard ! Tu as de quoi t'offrir du sérieux. Je sors mes outils ?"]
	elif Game.catches > 0:
		lines = [["Il y en a qui brillent, une fois visés. Blanc, doré, mauve... Ceux-là, ne les rate pas.", "Les bestioles magiques ? Essaie le lac Miroir, tout au nord.", "Le bus est gratuit. Moi aussi, j'ai des pattes trop courtes."][Game.catches % 3]]
	bubble = Ink.panel(self,0,0,830,201,Ink.PAPER)
	bubble.add_theme_stylebox_override("panel", Ink.bubble())
	bubble.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM,PRESET_MODE_KEEP_SIZE)
	bubble.position.y -= 38
	Ink.name_tag(bubble).text = "Le marchand"
	speech = Ink.label(bubble,"",22,Ink.DARK)
	speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Ink.place(speech,34,32,767,89)
	Ink.place(Ink.button(bubble, Ink.key("back", "Au revoir"), _end.bind(false),Ink.MUTED,19), 250,134,250,48)
	next = Ink.button(bubble, "", _advance, Ink.GOLD,19)
	Ink.place(next,515,134,286,48)
	_show_line()
	Ink.pop(bubble)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		if event.is_action_pressed("pause"):
			_end(false)
		else:
			_advance()

func _show_line() -> void:
	line = lines[page]
	speech.text = line
	speech.visible_characters = 0
	cadence = 0.0
	_label_next()

## Bulle en cours : la finir. Bulle finie : la suivante, ou la boutique après la dernière.
func _advance() -> void:
	if speech.visible_characters < line.length():
		speech.visible_characters = line.length()
		_label_next()
	elif page + 1 < lines.size():
		page += 1
		_show_line()
	else:
		_end(true)

## Le bouton annonce ce que fera la touche.
func _label_next() -> void:
	var last := page + 1 == lines.size() and speech.visible_characters >= line.length()
	next.text = Ink.key("interact", "Boutique" if last else "Suite")

func _process(delta: float) -> void:
	if done or not npc:
		return
	clock += delta
	cadence -= delta
	gesture = move_toward(gesture,0.0,delta*4.8)
	if cadence <= 0.0 and speech.visible_characters < line.length():
		var ch := line[speech.visible_characters].to_lower()
		speech.visible_characters += 1
		_label_next()
		cadence = 0.12 if ch in ".,!?" else 0.025
		for i in VOWELS.size():
			if ch in VOWELS[i] and not voice.playing:
				voice.stream = sounds[i]
				voice.pitch_scale = [1.08,1.22,1.11,1.0,1.17][beat%5]
				voice.play()
				beat += 1
				if beat%2 == 0:
					gesture = 1.0
				break
	if Game.motion:
		var hop := sin(gesture*PI)
		npc.transform = rest
		npc.position.y += (0.25 if clock < 0.25 else 0.075)*hop
		var amount := hop*0.075 - sin(gesture*TAU)*0.04
		npc.scale *= Vector3(1.-amount*0.5,1.+amount,1.-amount*0.5)
		npc.rotate_object_local(Vector3.FORWARD, 0.04*hop*(1 if beat%4 < 2 else -1))

func _end(trade: bool) -> void:
	if done:
		return
	done = true
	voice.stop()
	npc.transform = rest
	normal_cam.make_current()
	rabbit.show()
	talk_cam.queue_free()
	closed.emit(trade)
	queue_free()

## Source voisée et deux résonances par voyelle. Une syllabe dure 95 ms.
## base et duration permettent d'obtenir d'autres timbres (grognement grave des toilettes).
static func _voice_sample(index: int, base := 212.0, duration := 0.095) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var frames := int(22050 * duration)
	var bytes := PackedByteArray()
	bytes.resize(frames*2)
	var phase := 0.0
	var formant: Vector2 = FORMANTS[index]
	for i in frames:
		var t := float(i)/frames
		var pitch := base + base*0.2*sin(t*3.6) + index*8.0
		phase += TAU*pitch/wav.mix_rate
		var val := sin(phase)*0.38
		for k in range(2,13):
			var freq := k*pitch
			var weight := exp(-pow((freq-formant.x)/205.,2.)) + 0.46*exp(-pow((freq-formant.y)/310.,2.))
			val += sin(phase*k)*weight*0.42
		var env := smoothstep(0.,0.12,t)*(1.0-smoothstep(0.52,1.0,t))
		bytes.encode_s16(i*2,int(clampf(val,-1.,1.)*13500.*env))
	wav.data = bytes
	return wav
