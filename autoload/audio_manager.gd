extends Node

const Placeholder = preload("res://audio/placeholders.gd")
const EFFECTS := [&"tap", &"land", &"perfect", &"game_over"]

var _sound_enabled := true
var _can_play := false
var _players: Dictionary[StringName, AudioStreamPlayer] = {}
var _music: AudioStreamPlayer


func _ready() -> void:
	_can_play = DisplayServer.get_name() != "headless"
	for key in EFFECTS:
		var player := AudioStreamPlayer.new()
		var path := "res://audio/%s.wav" % key
		player.stream = load(path) if ResourceLoader.exists(path, "AudioStream") else Placeholder.effect(key)
		player.volume_db = -8.0
		add_child(player)
		_players[key] = player

	_music = AudioStreamPlayer.new()
	var music_path := "res://audio/music.ogg"
	if ResourceLoader.exists(music_path, "AudioStreamOggVorbis"):
		var track: AudioStreamOggVorbis = load(music_path)
		track.loop = true
		_music.stream = track
	else:
		_music.stream = Placeholder.music()
	_music.volume_db = -17.0
	add_child(_music)


func configure(sound_enabled: bool, music_enabled: bool) -> void:
	_sound_enabled = sound_enabled
	if not sound_enabled:
		for player in _players.values():
			player.stop()
	if _can_play and music_enabled and not _music.playing:
		_music.play()
	elif not music_enabled:
		_music.stop()


func play_effect(name: StringName, combo := 0) -> void:
	if not _can_play or not _sound_enabled:
		return
	var player: AudioStreamPlayer = _players.get(name)
	if player == null:
		return
	player.pitch_scale = 1.0 + float(clampi(combo - 1, 0, 12)) * 0.042 if name == &"perfect" else 1.0
	player.play()


func _exit_tree() -> void:
	if _music != null:
		_music.stop()
	for player in _players.values():
		player.stop()