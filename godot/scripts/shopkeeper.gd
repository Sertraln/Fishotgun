extends Control
## Dialogue du marchand. Les voyelles pilotent les formants et le rythme des gestes.
signal closed(trade: bool)

const VOWELS := ["aàâ","eéèêë","iîïy","oô","uùû"]
const FORMANTS := [Vector2(840,1430),Vector2(540,1980),Vector2(320,2490),Vector2(490,900),Vector2(340,1320)]
## Durée d'un petit saut de parole, et du saut de bienvenue (secondes).
const HOP_TIME := 0.34
const HELLO_TIME := 0.5
static var sounds: Array[AudioStreamWAV] = []

var npc: Node3D
var rest: Transform3D
var speech: Label
var bubble: Panel
var voice: AudioStreamPlayer
var talk_cam: Camera3D
var normal_cam: Camera3D
var rabbit: CharacterBody3D
## Avancée du saut en cours, de 0 à 1 (1 : pattes au sol, prêt pour le suivant).
var hop := 0.0
var hop_time := HELLO_TIME
var hop_height := 0.2
var lean := 0.0
var lean_goal := 0.0
var breath: AnimationPlayer
var cadence := 0.0
var beat := 0
var done := false
var line := ""

func open(world: Node3D) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	npc = world.get_node("Shopkeeper")
	rest = npc.transform
	# Le jeu est en pause pendant le dialogue : sans cela, le marchand se fige.
	breath = npc.find_children("*", "AnimationPlayer", true, false)[0]
	breath.process_mode = Node.PROCESS_MODE_ALWAYS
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
	line = "Salut, grandes oreilles ! Vise une ombre, puis garde-la en joue. Je rachète tes prises !"
	if not Game.tutorial_done:
		line = "Vise les ombres et tire au clic (ou à la manette, appuie au bon moment) ! Ton sac a trois places : apporte-moi tes prises, et je te vendrai de vraies armes. Aux arrêts, appelle le FishoBus avec %s." % Game.key_name("interact")
		Game.tutorial_done = true
		Game.save()
	elif Game.total_value() > 0:
		line = "Ça sent la marée ! Ton sac vaut %d \ue000. On fait affaire ?" % Game.total_value()
	elif Weapons.LIST.keys().any(func(id): return Weapons.cost(id) > 0 and Weapons.cost(id) <= Game.scales):
		line = "Hé, l'oreillard ! Tu as de quoi t'offrir du sérieux. Je sors mes outils ?"
	elif Game.catches > 0:
		line = ["Il y en a qui brillent, une fois visés. Blanc, doré, mauve... Ceux-là, ne les rate pas.", "Les bestioles magiques ? Essaie le lac Miroir, tout au nord.", "Le bus est gratuit. Moi aussi, j'ai des pattes trop courtes."][Game.catches % 3]
	bubble = Ink.panel(self,0,0,830,201,Ink.PAPER)
	bubble.add_theme_stylebox_override("panel", Ink.bubble())
	bubble.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM,PRESET_MODE_KEEP_SIZE)
	bubble.position.y -= 38
	Ink.name_tag(bubble).text = "Le marchand"
	speech = Ink.label(bubble,"",22,Ink.DARK)
	speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Ink.place(speech,34,32,767,89)
	speech.text = line
	speech.visible_characters = 0
	Ink.place(Ink.button(bubble, Ink.key("back", "Au revoir"), _end.bind(false),Ink.MUTED,19), 250,134,250,48)
	Ink.place(Ink.button(bubble, Ink.key("interact", "Boutique"), _end.bind(true), Ink.GOLD,19),515,134,286,48)
	Ink.pop(bubble)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_end(not event.is_action_pressed("pause"))

func _process(delta: float) -> void:
	if done or not npc:
		return
	cadence -= delta
	if cadence <= 0.0 and speech.visible_characters < line.length():
		var ch := line[speech.visible_characters].to_lower()
		speech.visible_characters += 1
		cadence = 0.12 if ch in ".,!?" else 0.025
		for i in VOWELS.size():
			if ch in VOWELS[i] and not voice.playing:
				voice.stream = sounds[i]
				voice.pitch_scale = [1.08,1.22,1.11,1.0,1.17][beat%5]
				voice.play()
				beat += 1
				if beat%2 == 0:
					_hop()
				break
	if Game.motion:
		_move(delta)

## Un saut commencé va toujours au bout : les syllabes trop rapprochées n'en relancent pas.
func _hop() -> void:
	if hop < 1.0:
		return
	hop = 0.0
	hop_time = HOP_TIME
	hop_height = 0.075
	lean_goal = 0.04 if beat%4 < 2 else -0.04

## Élan (tassé), envol (étiré), réception (tassé), sans aucune rupture entre les trois.
func _move(delta: float) -> void:
	hop = minf(hop + delta/hop_time, 1.0)
	if hop >= 1.0 and speech.visible_characters >= line.length():
		lean_goal = 0.0
	lean = lerpf(lean, lean_goal, 1.0 - exp(-delta*9.0))
	var air := clampf((hop - 0.2)/0.6, 0.0, 1.0)
	var ground := hop/0.2 if hop < 0.2 else (hop - 0.8)/0.2 if hop > 0.8 else 0.0
	var amount := sin(air*PI)*0.045 - sin(ground*PI)*0.05
	npc.transform = rest
	npc.position.y += hop_height*sin(air*PI)
	npc.scale *= Vector3(1.-amount*0.5,1.+amount,1.-amount*0.5)
	npc.rotate_object_local(Vector3.FORWARD, lean)

func _end(trade: bool) -> void:
	if done:
		return
	done = true
	voice.stop()
	npc.transform = rest
	breath.process_mode = Node.PROCESS_MODE_INHERIT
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
