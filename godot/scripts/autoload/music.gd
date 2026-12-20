extends Node
## Gestion de la musique et de l'ambiance (chargé automatiquement sous le nom "Music").
##
## - Au menu : le thème principal en boucle.
## - En jeu : une playlist aléatoire, sans répéter le même morceau deux fois de suite,
##   qui commence toujours par "Life is awesome", avec un fondu entre les morceaux.
## - Les chants d'oiseaux sont une ambiance séparée, jamais dans la playlist.

const MAIN_THEME := "res://assets/music/main_theme.mp3"
const FIRST_TRACK := "res://assets/music/life_is_awesome.mp3"
const PLAYLIST := [
	"res://assets/music/life_is_awesome.mp3",
	"res://assets/music/life_is_awesome_v2.mp3",
	"res://assets/music/flying_away.mp3",
	"res://assets/music/flying_away_bossa.mp3",
	"res://assets/music/kalimba.mp3",
	"res://assets/music/pouette_pouette.mp3",
	"res://assets/music/road_story.mp3",
	"res://assets/music/take_a_nap.mp3",
	"res://assets/music/the_bus_crashed.mp3",
]
## Réservée au futur casino : volontairement hors playlist.
const CASINO_TRACK := "res://assets/music/casino_magouilles.mp3"
const BIRDS := "res://assets/sfx/birds.ogg"

const FADE_TIME := 1.5
const MUSIC_DB := -8.0
const AMBIENCE_DB := -16.0

enum Mode { NONE, MENU, GAME }

var mode: Mode = Mode.NONE
var _music: AudioStreamPlayer
var _ambience: AudioStreamPlayer
var _remaining: Array = []
var _current := ""
var _fade: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # la musique continue en pause
	_ensure_bus("Music")
	_ensure_bus("Ambience")
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	_music.volume_db = MUSIC_DB
	_music.finished.connect(_on_track_finished)
	add_child(_music)
	_ambience = AudioStreamPlayer.new()
	_ambience.bus = "Ambience"
	_ambience.volume_db = AMBIENCE_DB
	add_child(_ambience)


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
	_switch_to(FIRST_TRACK, false)
	# Les oiseaux arrivent après quelques secondes, comme dans la version d'origine.
	get_tree().create_timer(3.0).timeout.connect(func():
		if mode == Mode.GAME and not _ambience.playing:
			var s: AudioStream = load(BIRDS)
			if s is AudioStreamOggVorbis:
				s.loop = true
			_ambience.stream = s
			_ambience.play())


## Tire le prochain morceau : tous les morceaux passent avant qu'un revienne,
## et jamais deux fois le même d'affilée.
func next_track() -> String:
	if _remaining.is_empty():
		_remaining = PLAYLIST.duplicate()
	var choices := _remaining.filter(func(t): return t != _current)
	if choices.is_empty():
		choices = _remaining
	var pick: String = choices.pick_random()
	_remaining.erase(pick)
	return pick


func _on_track_finished() -> void:
	if mode == Mode.GAME:
		_switch_to(next_track(), false)
	elif mode == Mode.MENU:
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


func current_track() -> String:
	return _current
