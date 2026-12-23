extends Node
## Gestion de la musique et de l'ambiance (chargé automatiquement sous le nom "Music").
##
## - Au menu : le thème principal en boucle.
## - En jeu : la musique dépend de l'heure, comme dans Animal Crossing. Chaque tranche horaire
##   a sa petite playlist (tirage sans répéter le même morceau deux fois de suite), avec un fondu
##   entre les morceaux et au changement de tranche. Le matin commence par "Life is awesome".
## - Les chants d'oiseaux sont une ambiance séparée, jamais dans la playlist.

const MAIN_THEME := "res://assets/music/main_theme.mp3"
const FIRST_TRACK := "res://assets/music/life_is_awesome.mp3"
## Morceaux par tranche horaire [heure de début, heure de fin, morceaux].
## Répartition proposée d'après les titres : à ajuster par l'équipe.
const TIME_SLOTS := [
	{"name": "matin", "from": 5.0, "to": 11.0, "tracks": [
		"res://assets/music/life_is_awesome.mp3",
		"res://assets/music/life_is_awesome_v2.mp3",
		"res://assets/music/kalimba.mp3"]},
	{"name": "après-midi", "from": 11.0, "to": 17.0, "tracks": [
		"res://assets/music/flying_away.mp3",
		"res://assets/music/pouette_pouette.mp3",
		"res://assets/music/road_story.mp3"]},
	{"name": "soir", "from": 17.0, "to": 21.0, "tracks": [
		"res://assets/music/flying_away_bossa.mp3",
		"res://assets/music/the_bus_crashed.mp3"]},
	{"name": "nuit", "from": 21.0, "to": 29.0, "tracks": [
		"res://assets/music/take_a_nap.mp3",
		"res://assets/music/flying_away_bossa.mp3"]},
]
## Heures où l'on entend les oiseaux.
const BIRDS_FROM := 5.5
const BIRDS_TO := 20.5

## Le morceau du casino reste hors de la playlist du village.
const CASINO_TRACK := "res://assets/music/casino_magouilles.mp3"
const BIRDS := "res://assets/sfx/birds.ogg"

const FADE_TIME := 1.5
const MUSIC_DB := -8.0
const AMBIENCE_DB := -16.0

enum Mode { NONE, MENU, GAME, CASINO }

var mode: Mode = Mode.NONE
var _music: AudioStreamPlayer
var _ambience: AudioStreamPlayer
var _remaining: Array = []
var _current := ""
var _fade: Tween
var _slot := ""
var _closing := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # la musique continue en pause
	_ensure_bus("Music")
	_ensure_bus("Ambience")
	_ensure_bus("Effects")
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	_music.volume_db = MUSIC_DB
	_music.finished.connect(_on_track_finished)
	add_child(_music)
	_ambience = AudioStreamPlayer.new()
	_ambience.bus = "Ambience"
	_ambience.volume_db = AMBIENCE_DB
	add_child(_ambience)


func apply_volume() -> void:
	for bus in ["Music", "Ambience", "Effects"]:
		var gain := Game.music if bus == "Music" else Game.ambience if bus == "Ambience" else Game.effects
		var idx := AudioServer.get_bus_index(bus)
		AudioServer.set_bus_mute(idx, gain == 0)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxi(1, gain) / 100.0))


## Petits sons de confirmation synthétisés, sans fichiers externes.
var tones := {}

func cue(note := 660, rise := 1.4) -> void:
	if _closing:
		return
	var key := Vector2(note, rise)
	if not tones.has(key):
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = 22050
		var samples := PackedByteArray()
		samples.resize(6616)
		var phase := 0.0
		for i in 3308:
			var t := i / 3308.0
			phase += TAU * note * lerpf(1.0, rise, t) / wav.mix_rate
			samples.encode_s16(i * 2, int(5200 * sin(phase) * minf(t * 40, 1) * (1 - t) ** 2))
		wav.data = samples
		tones[key] = wav
	var voice := AudioStreamPlayer.new()
	voice.bus = "Effects"
	voice.stream = tones[key]
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()


func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) == -1:
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, "Master")


func play_menu() -> void:
	if mode == Mode.MENU:
		return
	mode = Mode.MENU
	_ambience.stop()
	_switch_to(MAIN_THEME, true)


func play_game() -> void:
	if mode == Mode.GAME:
		return
	mode = Mode.GAME
	_remaining.clear()
	_slot = current_slot().name
	var first: String = FIRST_TRACK if FIRST_TRACK in current_slot().tracks else next_track()
	_switch_to(first, false)
	# Les oiseaux arrivent après quelques secondes, comme dans la version d'origine.
	get_tree().create_timer(3.0).timeout.connect(func():
		if mode == Mode.GAME and not _ambience.playing:
			var s: AudioStream = load(BIRDS)
			if s is AudioStreamOggVorbis:
				s.loop = true
			_ambience.stream = s
			if birds_time():
				_ambience.play())


## Au casino : le morceau jazz "Casino Magouilles" en boucle, sans les oiseaux.
func play_casino() -> void:
	if mode == Mode.CASINO:
		return
	mode = Mode.CASINO
	_ambience.stop()
	_switch_to(CASINO_TRACK, true)


## Retour dehors après le casino : reprend la musique de l'heure.
func resume_game() -> void:
	mode = Mode.NONE
	play_game()


## Tire le prochain morceau : tous les morceaux passent avant qu'un revienne,
## et jamais deux fois le même d'affilée.
func next_track() -> String:
	if _remaining.is_empty():
		_remaining = current_slot().tracks.duplicate()
	var choices := _remaining.filter(func(t): return t != _current)
	if choices.is_empty():
		choices = _remaining
	var pick: String = choices.pick_random()
	_remaining.erase(pick)
	return pick


## Tranche horaire de l'heure du jeu.
func current_slot() -> Dictionary:
	var h := Game.time_of_day
	if h < 5.0:
		h += 24.0
	for slot in TIME_SLOTS:
		if h >= slot.from and h < slot.to:
			return slot
	return TIME_SLOTS[0]


func birds_time() -> bool:
	return Game.time_of_day >= BIRDS_FROM and Game.time_of_day < BIRDS_TO


func _process(_delta: float) -> void:
	if mode != Mode.GAME:
		return
	# Changement de tranche horaire : on passe à la musique de la nouvelle tranche.
	var slot := current_slot()
	if slot.name != _slot:
		_slot = slot.name
		_remaining.clear()
		_switch_to(next_track(), false)
	# Les oiseaux se taisent la nuit.
	if _ambience.stream:
		if birds_time() and not _ambience.playing:
			_ambience.play()
		elif not birds_time() and _ambience.playing:
			_ambience.stop()


func _on_track_finished() -> void:
	if mode == Mode.GAME:
		_switch_to(next_track(), false)
	elif mode == Mode.MENU or mode == Mode.CASINO:
		_music.play()


func _switch_to(path: String, loop: bool) -> void:
	_current = path
	_remaining.erase(path)
	var stream: AudioStream = load(path)
	if stream is AudioStreamMP3:
		stream = stream.duplicate()
		stream.loop = loop
	if _fade:
		_fade.kill()
	if _music.playing:
		_fade = create_tween()
		_fade.tween_property(_music, "volume_db", -40.0, FADE_TIME * 0.5)
		_fade.tween_callback(func(): _start(stream))
	else:
		_start(stream)


func _start(stream: AudioStream) -> void:
	_music.stream = stream
	_music.volume_db = -40.0
	_music.play()
	_fade = create_tween()
	_fade.tween_property(_music, "volume_db", MUSIC_DB, FADE_TIME)


## Musique de cinématique : jouée une fois, sans enchaîner sur la playlist.
func play_cutscene(path: String) -> void:
	mode = Mode.NONE
	_ambience.stop()
	_switch_to(path, false)


## Joue un fichier son sur le bus des effets ; renvoie le lecteur pour l'arrêter.
func play_file(path: String, db := 0.0, pitch := 1.0, loop := false, from := 0.0) -> AudioStreamPlayer:
	var stream: AudioStream = load(path)
	if loop and stream is AudioStreamMP3:
		stream = stream.duplicate()
		stream.loop = true
	var voice := AudioStreamPlayer.new()
	voice.stream = stream
	voice.bus = "Effects"
	voice.volume_db = db
	voice.pitch_scale = pitch
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play(from)
	return voice


## Joue un son depuis un objet du décor : il le suit et s'entend du bon côté.
func play_at(stream: AudioStream, source: Node3D, height := 1.0, db := 0.0, pitch := 1.0) -> void:
	if _closing:
		return
	var voice := AudioStreamPlayer3D.new()
	voice.stream = stream
	voice.bus = "Effects"
	voice.pitch_scale = pitch
	# Un son de face perd 3 dB en étant partagé entre les deux oreilles : on les rend.
	voice.volume_db = db + 3.0
	voice.max_db = db + 3.0
	voice.unit_size = 6.0
	voice.position.y = height
	source.add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()


## Coupe net la musique (et l'ambiance), sans fondu.
func cut() -> void:
	mode = Mode.NONE
	if _fade:
		_fade.kill()
	_music.stop()
	_ambience.stop()


func current_track() -> String:
	return _current


func quit_game() -> void:
	if _closing:
		return
	_closing = true
	mode = Mode.NONE
	if _fade:
		_fade.kill()
	# Une fermeture pendant un achat peut laisser plusieurs effets en cours.
	for player: AudioStreamPlayer in get_tree().root.find_children("*","AudioStreamPlayer",true,false):
		player.stop()
		player.stream = null
	for player: AudioStreamPlayer3D in get_tree().root.find_children("*","AudioStreamPlayer3D",true,false):
		player.stop()
		player.stream = null
	tones.clear()
	# Laisse le mixeur libérer les flux avant la destruction des bus.
	await get_tree().create_timer(0.24, true).timeout
	get_tree().quit()

# Synthèse à enveloppe courte. Les échantillons sont réutilisés à chaque lecture.
const SOUNDS := {
	"step":[146,70,.105,.62,.12], "jump":[290,815,.22,.02,.28],
	"splash":[340,95,.48,.84,.59], "coins":[948,1750,.24,.02,.29],
	"bus":[256,493,.55,.04,.48], "buzz":[181,202,.26,.04,.2],
	"ko":[383,86,.52,.06,.36], "lever":[455,93,.22,.48,.33],
	"leaves":[470,170,.36,.91,.26], "catch":[610,1280,.43,.01,.37],
	"water":[830,220,.25,.78,.32], "crit":[1020,350,.16,.22,.38],
	"screech":[2350,1750,1.25,.38,.34], "screech_long":[2300,1650,2.3,.36,.36], "crash":[150,38,1.6,.93,.85],
	"rumble":[52,34,3.4,.8,.8], "stone":[128,46,.5,.8,.62],
	"knock":[170,110,.09,.5,.75], "slam":[110,55,.32,.72,.7]
}

## Avec une source, le son vient de cet endroit du décor (voir play_at).
func sfx(id: String, source: Node3D = null, height := 1.0) -> void:
	if _closing:
		return
	if not tones.has(id):
		var preset: Array = SOUNDS[id]
		var clip := AudioStreamWAV.new()
		clip.mix_rate = 22050
		clip.format = AudioStreamWAV.FORMAT_16_BITS
		var length := int(clip.mix_rate * preset[2])
		var bytes := PackedByteArray()
		bytes.resize(length*2)
		var phase := 0.
		var noise := 0.
		var rng := RandomNumberGenerator.new()
		for i in length:
			var t := float(i)/length
			var freq := lerpf(preset[0],preset[1],t)
			if id in ["bus","coins","catch"]:
				freq = preset[0]*[1.,1.25,1.5,2.][mini(3,int(t*4))]
			phase += TAU*freq/clip.mix_rate
			noise = lerpf(noise,rng.randf_range(-1,1),.26)
			var note := sin(phase)+sin(phase*2.)*.23
			if id=="screech" or id=="screech_long":
				phase += TAU*260.*sin(t*95.)/clip.mix_rate
			if id=="buzz":
				note=sin(phase+2.*sin(phase*3.))*sin(t*16.)
			var envelope := minf(1.,t*32.)*pow(1.-t,1.6)
			var sample: float = lerpf(note,noise*2.,preset[3])*preset[4]*envelope
			bytes.encode_s16(i*2,int(26000*clampf(sample,-1,1)))
		clip.data = bytes
		tones[id] = clip
	if source:
		play_at(tones[id], source, height, 0.0, randf_range(.96,1.04))
		return
	var voice := AudioStreamPlayer.new()
	voice.stream = tones[id]
	voice.bus = "Effects"
	voice.pitch_scale = randf_range(.96,1.04)
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()
