extends Control
## Dialogue du marchand. Les voyelles pilotent les formants et le rythme de ses gestes (Attention).
signal closed(trade: bool)

const VOWELS := ["aàâ","eéèêë","iîïy","oô","uùû"]
const FORMANTS := [Vector2(840,1430),Vector2(540,1980),Vector2(320,2490),Vector2(490,900),Vector2(340,1320)]
static var sounds: Array[AudioStreamWAV] = []

var npc: Node3D
var actor: Attention
var speech: Label
var bubble: Panel
var voice: AudioStreamPlayer
var cadence := 0.0
var beat := 0
var done := false
var line := ""
## Bulles à dire l'une après l'autre ; « line » est celle qu'on lit.
var lines: PackedStringArray = []
var page := 0
var next: Button
## Ce que dit le bouton de la suite, à certaines pages : c'est le lapin qui parle.
var replies := {}
## Le mot de la fin, sur la dernière bulle.
var last_word := "Boutique"
## Les pages qui lui serrent le cœur.
var blue := []

## « told » : ce qu'il a à raconter, au lieu de ses phrases de commerçant.
func open(world: Node3D, told: PackedStringArray = []) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	npc = world.get_node("Shopkeeper")
	actor = npc.get_node("Attention")
	actor.converse()
	if sounds.is_empty():
		for i in FORMANTS.size():
			sounds.append(_voice_sample(i))
	voice = AudioStreamPlayer.new()
	voice.bus = "Effects"
	voice.volume_db = -6
	add_child(voice)
	lines = ["Salut, grandes oreilles ! Choisis bien ton appât, et je rachète tes prises !"]
	if told:
		lines = told
	elif Quests.first_steps() == Quests.Step.STOP:
		lines = ["L'arrêt Boutique est là-bas, au bord de la place. Suis la flèche, et dis bonjour au FishoBus !"]
	elif Quests.first_steps() == Quests.Step.FISH:
		lines = [
			"Lance un appât, attends que ça morde, et tire quand les cercles se touchent ! Des appâts, j'en ai de fameux.",
			"Ton sac a trois places : apporte-moi tes prises, et je te vendrai de vraies armes."]
	elif Game.total_value() > 0:
		lines = ["Ça sent la marée ! Ton sac vaut %d \ue000. On fait affaire ?" % Game.total_value()]
	elif Weapons.LIST.keys().any(func(id): return Weapons.cost(id) > 0 and Weapons.cost(id) <= Game.scales):
		lines = ["Hé, l'oreillard ! Tu as de quoi t'offrir du sérieux. Je sors mes outils ?"]
	elif Game.catches > 0:
		lines = [["Il y en a qui brillent, une fois hors de l'eau. Blanc, doré, mauve... Ceux-là, ne les rate pas.", "Les bestioles magiques ? Essaie le lac Miroir, tout au nord.", "Le bus est gratuit. Moi aussi, j'ai des pattes trop courtes."][Game.catches % 3]]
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
	actor.mood = "sad" if page in blue else ""
	actor.nod()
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
	next.text = Ink.key("interact", last_word if last else replies.get(page, "Suite"))

func _process(delta: float) -> void:
	if done or not npc:
		return
	cadence -= delta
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
				actor.beat()
				break

func _end(trade: bool) -> void:
	if done:
		return
	done = true
	voice.stop()
	actor.release()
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
