class_name SectAudio
extends Node
## Playback is presentation-only. Each channel reads the active save's preferences.

const TRACKS := {"music":"mountain_theme","ambience":"river","forest":"forest"}
const CUES := ["click","built","upgrade","gain","trade","rank"]

var game: SectSimulation
var players: Dictionary = {}
var streams: Dictionary = {}
var cue_players: Array[AudioStreamPlayer] = []
var next_voice := 0
var last_cue: Dictionary = {}
var unlocked := false
var suspended := false
var headless := false

func _ready() -> void:
	for channel in TRACKS:
		var track: AudioStreamWAV = load("res://Assets/Audio/%s.wav" % TRACKS[channel]).duplicate()
		track.loop_mode = AudioStreamWAV.LOOP_FORWARD
		track.loop_end = track.data.size() >> 1
		var player := AudioStreamPlayer.new()
		player.stream = track
		player.name = channel.capitalize()
		add_child(player)
		players[channel] = player
	for cue in CUES:
		streams[cue] = load("res://Assets/Audio/%s.wav" % cue)
	for unused in range(4):
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		cue_players.append(voice)
	headless = DisplayServer.get_name() == "headless"
	unlocked = not headless and not OS.has_feature("web")

func bind_game(simulation: SectSimulation) -> void:
	if game != null and game.sound_cue.is_connected(play_cue):
		game.sound_cue.disconnect(play_cue)
	game = simulation
	game.sound_cue.connect(play_cue)
	last_cue.clear()
	update_mix()

func allow_playback() -> void:
	if not unlocked and not headless:
		unlocked = true
		update_mix()

func update_mix() -> void:
	if game == null or headless:
		return
	for channel in players:
		var level := _level("ambience" if channel == "forest" else channel)
		var player: AudioStreamPlayer = players[channel]
		player.volume_db = linear_to_db(maxf(0.001,level*(0.57 if channel == "forest" else 1.0)))
		player.stream_paused = not unlocked or suspended or level == 0.0
		if unlocked and not suspended and level > 0.0 and not player.playing:
			player.play()
	for voice in cue_players:
		voice.volume_db = linear_to_db(maxf(0.001,_level("sfx")))
		if suspended or _level("sfx") == 0.0:
			voice.stop()

func play_cue(key: String) -> void:
	if not unlocked or suspended or game == null or not streams.has(key) or _level("sfx") <= 0.0:
		return
	var now := Time.get_ticks_msec()
	if now-int(last_cue.get(key,-1000)) < (260 if key == "gain" else 85):
		return
	last_cue[key] = now
	var voice := cue_players[next_voice]
	next_voice = (next_voice+1)%cue_players.size()
	voice.stream = streams[key]
	voice.volume_db = linear_to_db(_level("sfx"))
	voice.play()

func _level(channel: String) -> float:
	return 0.0 if game.options["muted"] else float(game.options[channel])

func set_suspended(enabled: bool) -> void:
	suspended = enabled
	update_mix()

func shutdown() -> void:
	for player: AudioStreamPlayer in players.values():
		player.stop()
	for player in cue_players:
		player.stop()

func _exit_tree() -> void:
	shutdown()
