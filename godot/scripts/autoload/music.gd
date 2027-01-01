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

## L'air de Papa, sous trois formes (tools/musiques.js) : la nuit où il a disparu, l'enfance, et ses disquettes.
const NIGHT := "res://assets/music/nuit_noire.ogg"
const CHILDHOOD := "res://assets/music/petites_pattes.ogg"
const FATHER := "res://assets/music/air_de_papa.ogg"
## Où ces enregistrements bouclent, en secondes : de la fin d'une mesure au début d'une autre, sans le blanc des bords.
const LOOPS := {MAIN_THEME: [0.0, 76.98], FIRST_TRACK: [2.19, 56.55], CASINO_TRACK: [0.0, 48.0]}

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
## Hauteur de la musique du jeu : un ton de plus à Scarabourg quand le volcan va mieux (cendres.gd).
var lift := 1.0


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


## Où l'oreille en est du thème de l'accueil, en secondes ; -1 s'il ne joue pas.
func theme_time() -> float:
	if _current != MAIN_THEME or not _music.playing:
		return -1.0
	return _music.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()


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


func _process(delta: float) -> void:
	if mode != Mode.GAME:
		return
	_music.pitch_scale = move_toward(_music.pitch_scale, lift, delta * 0.04)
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


func _switch_to(path: String, loop: bool, sharp := false) -> void:
	_current = path
	_remaining.erase(path)
	var stream: AudioStream = load(path)
	if stream is AudioStreamMP3 or stream is AudioStreamOggVorbis:
		stream = stream.duplicate()
		stream.loop = loop
	var from := 0.0
	if loop and LOOPS.has(path):
		# Le moteur coupe un MP3 après tant de temps : cent temps, de la bonne longueur.
		from = LOOPS[path][0]
		stream.loop_offset = from
		stream.beat_count = 100
		stream.bpm = 6000.0 / LOOPS[path][1]
	if _fade:
		_fade.kill()
	if _music.playing and not sharp:
		_fade = create_tween()
		_fade.tween_property(_music, "volume_db", -40.0, FADE_TIME * 0.5)
		_fade.tween_callback(func(): _start(stream, false, from))
	else:
		_start(stream, sharp, from)


func _start(stream: AudioStream, sharp := false, from := 0.0) -> void:
	_music.stream = stream
	_music.volume_db = MUSIC_DB if sharp else -40.0
	_music.pitch_scale = lift if mode == Mode.GAME else 1.0
	_music.play(from)
	_fade = create_tween()
	_fade.tween_property(_music, "volume_db", MUSIC_DB, FADE_TIME)


## Musique de cinématique, sans enchaîner sur la playlist : en boucle, car le joueur lit à son rythme.
## « sharp » : d'un coup, sans fondu.
func play_cutscene(path: String, sharp := false) -> void:
	mode = Mode.NONE
	_ambience.stop()
	_switch_to(path, true, sharp)


## Joue un fichier son sur le bus des effets ; renvoie le lecteur pour l'arrêter.
func play_file(path: String, db := 0.0, pitch := 1.0, loop := false, from := 0.0) -> AudioStreamPlayer:
	var stream: AudioStream = load(path)
	if loop and (stream is AudioStreamMP3 or stream is AudioStreamOggVorbis):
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

## Tir parfait : un coup sourd, puis un accord de cloches qui s'ouvre. Il monte à chaque parfait d'affilée.
func perfect(streak := 0, quiet := false) -> void:
	if _closing:
		return
	if not tones.has("perfect"):
		var clip := AudioStreamWAV.new()
		clip.mix_rate = 22050
		clip.format = AudioStreamWAV.FORMAT_16_BITS
		var bytes := PackedByteArray()
		bytes.resize(30000)
		var thump := 0.0
		for i in 15000:
			var s := i / 22050.0
			thump += TAU * (46.0 + 150.0 * exp(-s * 34.0)) / 22050.0
			var v := sin(thump) * exp(-s * 13.0) * 0.75
			if s < 0.012:
				v += randf_range(-0.5, 0.5) * (1.0 - s / 0.012)
			# Cloches : hauteur, départ, force, longueur. La dernière, désaccordée, fait scintiller.
			for bell: Array in [[784.0, 0.0, 0.2, 6.0], [1175.0, 0.035, 0.18, 6.5], [1568.0, 0.07, 0.2, 5.5], [2349.0, 0.105, 0.12, 5.0], [2361.0, 0.105, 0.09, 5.0]]:
				var t: float = s - bell[1]
				if t > 0.0:
					v += sin(TAU * bell[0] * t) * bell[2] * exp(-t * bell[3]) * minf(1.0, t * 400.0)
			bytes.encode_s16(i * 2, int(24000 * tanh(v * minf(1.0, (0.68 - s) * 12.0))))
		clip.data = bytes
		tones["perfect"] = clip
	if quiet:
		return
	var voice := AudioStreamPlayer.new()
	voice.stream = tones["perfect"]
	voice.bus = "Effects"
	voice.pitch_scale = pow(2.0, [0.0, 2.0, 4.0, 7.0][clampi(streak, 0, 3)] / 12.0)
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()


## Un poisson mord : un arpège d'autant plus long que la bête est rare.
func bite(rank: int) -> void:
	for i in rank + 2:
		cue([392, 523, 659, 784, 1047, 1319][i], 1.2)
		if i <= rank:
			await get_tree().create_timer(0.065).timeout
	if rank >= 2:
		sfx("catch")
	if rank >= 3:
		sfx("rumble")


## Le son de chaque arme : le fusil a son enregistrement, les autres sont synthétisées. La lance et
## le harpon finissent dans l'eau, avec le même bruit que le reste du jeu.
func shot(weapon: String) -> void:
	if _closing:
		return
	var id := "tir_" + weapon
	if not tones.has(id):
		tones[id] = _shot_clip(weapon) if weapon != "fusil" else load("res://assets/sfx/shot.wav")
	var voice := AudioStreamPlayer.new()
	voice.stream = tones[id]
	voice.bus = "Effects"
	voice.pitch_scale = randf_range(0.95, 1.05) if weapon != "huitre" else randf_range(0.88, 1.16)
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()
	if weapon in ["harpon", "lance", "arc"]:
		# Le temps que la pointe arrive (voir ShotFx).
		await get_tree().create_timer(0.09).timeout
		sfx("water")


func _shot_clip(weapon: String) -> AudioStreamWAV:
	const RATE := 22050
	var clip := AudioStreamWAV.new()
	clip.mix_rate = RATE
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var long: float = {"harpon": 0.5, "lance": 0.26, "pistolet": 0.24, "arc": 0.45, "huitre": 0.14}[weapon]
	var count := int(RATE * long)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var low := 0.0
	var band := 0.0
	var phase := 0.0
	for i in count:
		var s := float(i) / RATE
		# L'air : du souffle passé dans un filtre dont la hauteur bouge.
		var tone := 900.0
		if weapon == "harpon":
			tone = 420.0 + 1000.0 * exp(-s * 9.0)
		elif weapon == "lance":
			tone = 260.0 + 620.0 * sin(PI * s / long)
		elif weapon == "huitre":
			tone = 1500.0
		low += 2.0 * sin(PI * tone / RATE) * band
		band += 2.0 * sin(PI * tone / RATE) * (randf_range(-1.0, 1.0) - low - 0.7 * band)
		var v := 0.0
		match weapon:
			"harpon":
				# Le ressort claque, l'air chasse la flèche, puis la corde file en ronronnant.
				phase += TAU * (58.0 + 170.0 * exp(-s * 45.0)) / RATE
				v = sin(phase) * exp(-s * 17.0) * 0.9 + band * exp(-s * 15.0) * 0.5
				v += band * (0.55 + 0.45 * sin(TAU * 34.0 * s)) * minf(1.0, s * 25.0) * exp(-s * 5.0) * 0.6
			"lance":
				v = band * sin(PI * s / long) ** 2 * 1.5
			"arc":
				# La corde vibre et s'éteint, la flèche siffle.
				phase += TAU * (196.0 + 40.0 * exp(-s * 60.0)) / RATE
				v = (sin(phase) + 0.5 * sin(phase * 2.01) + 0.25 * sin(phase * 3.02)) * exp(-s * 13.0) * 0.6
				v += band * sin(PI * minf(1.0, s / 0.16)) * 0.7
			"huitre":
				# Un petit clac de coquille et un tintement de nacre : la rafale en joue douze (BaitHunt.SALVO).
				v = band * exp(-s * 90.0) * 0.8 + sin(TAU * (150.0 + 1200.0 * exp(-s * 120.0)) * s) * exp(-s * 45.0) * 0.45
				v += sin(TAU * 1976.0 * s) * exp(-s * 32.0) * 0.10
			"pistolet":
				# Trois bulles : de petites notes rondes qui montent.
				for bubble: Array in [[0.0, 380.0], [0.06, 520.0], [0.115, 450.0]]:
					var t: float = (s - bubble[0]) / 0.085
					if t > 0.0 and t < 1.0:
						v += sin(TAU * bubble[1] * 0.085 * (t + 0.55 * t * t)) * sin(PI * t) * exp(-t * 2.0) * 0.8
		v *= minf(1.0, (long - s) * 40.0)
		bytes.encode_s16(i * 2, int(26000.0 * tanh(v)))
	clip.data = bytes
	return clip


## Bruitages : griffes, plume, jeton, étoffe, souffle, la soupe qui bout, les dents qui claquent, et le ressort du lapin qui charge.
func foley(id: String, db := 0.0, pitch := 1.0) -> void:
	if _closing:
		return
	var key := "foley_" + id
	if not tones.has(key):
		tones[key] = _foley_clip(id)
	hear(tones[key], db, pitch)


## Joue un son déjà prêt, sans place dans le décor.
func hear(clip: AudioStream, db := 0.0, pitch := 1.0) -> void:
	if _closing:
		return
	var voice := AudioStreamPlayer.new()
	voice.stream = clip
	voice.bus = "Effects"
	voice.volume_db = db
	voice.pitch_scale = pitch
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()


func _foley_clip(id: String) -> AudioStreamWAV:
	const RATE := 22050
	if id == "dents":
		return _clac_clip(RATE)
	var long: float = {"griffes": 0.55, "rentre": 0.22, "plume": 0.3, "jeton": 0.6, "etoffe": 0.28, "souffle": 0.7, "lunettes": 0.12, "bouillon": 3.2, "boing": 0.3}[id]
	var made := PackedFloat32Array()
	made.resize(int(RATE * long))
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(id)
	var low := 0.0
	var band := 0.0
	var phase := 0.0
	for i in made.size():
		var s := float(i) / RATE
		var t := s / long
		var hiss := dice.randf_range(-1.0, 1.0)
		var tone: float = {"griffes": 3200.0 + 2600.0 * t, "rentre": 3600.0 - 2400.0 * t, "plume": 2700.0 + 700.0 * sin(s * 90.0), "etoffe": 700.0 + 500.0 * sin(PI * t), "souffle": 520.0 + 260.0 * sin(PI * t)}.get(id, 3000.0)
		var f := 2.0 * sin(PI * minf(tone, 3600.0) / RATE)
		low += f * band
		band += f * (hiss - low - 0.5 * band)
		var v := 0.0
		match id:
			"griffes":
				# Quatre lames qui jaillissent l'une après l'autre, et tintent.
				for k in 4:
					var at := s - 0.028 * k
					if at > 0.0:
						for ring: float in [2140.0, 3290.0, 4870.0, 6120.0]:
							v += 0.085 * sin(TAU * ring * (1.0 + 0.035 * k) * at) * exp(-at * (11.0 + ring * 0.002))
						v += band * 0.5 * exp(-at * 60.0)
			"rentre":
				v = band * 0.6 * sin(PI * t) + 0.2 * sin(TAU * 2600.0 * s) * exp(-s * 40.0)
			"plume":
				# Le bec gratte le papier par à-coups.
				v = band * 0.8 * (0.45 + 0.55 * absf(sin(s * 150.0))) * sin(PI * t)
			"jeton":
				for ring: float in [2960.0, 4430.0, 7010.0]:
					v += 0.24 * sin(TAU * ring * s) * exp(-s * 7.0)
			"bouillon":
				# De grosses bulles rondes, l'une après l'autre, jamais à la même hauteur.
				for k in 15:
					var b := (s - 0.2 * k - 0.05 * sin(k * 2.7)) / 0.14
					if b > 0.0 and b < 1.0:
						v += 0.42 * sin(TAU * (150.0 + 85.0 * absf(sin(k * 1.9))) * 0.14 * (b + 0.6 * b * b)) * sin(PI * b)
				v = (v + 0.10 * low) * minf(1.0, minf(t, 1.0 - t) * 6.0)
			"boing":
				# Un petit ressort : la note monte en tremblant, de moins en moins.
				phase += TAU * (210.0 + 190.0 * t + 70.0 * sin(TAU * 19.0 * s) * exp(-s * 9.0)) / RATE
				v = (sin(phase) + 0.35 * sin(phase * 2.0) + 0.15 * sin(phase * 3.0)) * exp(-s * 11.0) * minf(1.0, s * 250.0) * 0.6
			"lunettes":
				for tick: float in [0.0, 0.05]:
					if s > tick:
						v += (0.5 * sin(TAU * 1900.0 * (s - tick)) + 0.3 * hiss) * exp(-(s - tick) * 130.0)
			_:
				v = band * 0.9 * pow(sin(PI * t), 1.5)
		made[i] = tanh(v * 1.4) * minf(1.0, (1.0 - t) * 20.0)
	return Voice.wav(made)


## Deux grandes incisives, comme des castagnettes : « ta-clac », puis le son qui file dans la roche.
func _clac_clip(rate: int) -> AudioStreamWAV:
	var made := PackedFloat32Array()
	made.resize(int(rate * 0.62))
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for knock: Array in [[0.0, 0.55, 1.12], [0.075, 1.0, 1.0]]:
		var near := PackedFloat32Array()
		var far := PackedFloat32Array()
		for i in int(rate * 0.09):
			var at := float(i) / rate
			var deep := 0.50 * sin(TAU * 310.0 * knock[2] * at) * exp(-at * 48.0) + 0.62 * sin(TAU * 1130.0 * knock[2] * at) * exp(-at * 62.0) + 0.44 * sin(TAU * 1870.0 * knock[2] * at) * exp(-at * 85.0)
			far.append(deep)
			near.append(deep + 0.30 * sin(TAU * 2960.0 * knock[2] * at) * exp(-at * 120.0) + 0.16 * sin(TAU * 4380.0 * knock[2] * at) * exp(-at * 190.0) + 0.55 * dice.randf_range(-1.0, 1.0) * exp(-at * 900.0))
		# Le coup, puis ses premiers retours, de plus en plus faibles et sourds.
		for tap: Array in [[0.0, 1.0], [0.029, 0.30], [0.047, 0.22], [0.083, 0.15], [0.127, 0.09]]:
			var from := int(rate * (knock[0] + tap[0]))
			for i in near.size():
				made[from + i] += (near[i] if tap[0] == 0.0 else far[i]) * knock[1] * tap[1]
	for i in made.size():
		# L'onde elle-même : une note de sonar, à peine là.
		var s := float(i) / rate - 0.075
		var ping := 0.075 * sin(TAU * (1500.0 - 160.0 * s) * s) * minf(1.0, s * 60.0) * exp(-s * 6.5) if s > 0.0 else 0.0
		made[i] = tanh((made[i] + ping) * 1.4) * minf(1.0, float(made.size() - i) / made.size() * 20.0)
	return Voice.wav(made)


# Synthèse à enveloppe courte. Les échantillons sont réutilisés à chaque lecture.
const SOUNDS := {
	"step":[146,70,.105,.62,.08], "jump":[290,815,.22,.02,.28],
	"splash":[340,95,.48,.84,.59], "coins":[948,1750,.24,.02,.29],
	"bus":[256,493,.55,.04,.48], "buzz":[181,202,.26,.04,.2],
	"ko":[383,86,.52,.06,.36], "lever":[455,93,.22,.48,.33],
	"leaves":[470,170,.36,.91,.26], "catch":[610,1280,.43,.01,.37],
	"water":[830,220,.25,.78,.32], "crit":[1020,350,.16,.22,.38],
	"screech":[2350,1750,1.25,.38,.34], "screech_long":[2300,1650,2.3,.36,.36], "crash":[150,38,1.6,.93,.85],
	"rumble":[52,34,3.4,.8,.8], "stone":[128,46,.5,.8,.62],
	"anvil":[1510,1465,.55,.07,.26], "knock":[170,110,.09,.5,.75], "slam":[110,55,.32,.72,.7]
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
