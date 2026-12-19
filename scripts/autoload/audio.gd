extends Node
# Music and ambience crossfade between two players; effects share a small pool.
const SFX_POOL := 10
var music_players: Array[AudioStreamPlayer] = []
var ambient_players: Array[AudioStreamPlayer] = []
var sfx_players: Array[AudioStreamPlayer] = []
var active_music := 0
var active_ambient := 0
var current_music := ""
var current_ambient := ""
var cache: Dictionary = {}
var duck := 1.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus_name: String in ["Music", "SFX"]:
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, "Master")
	for i in range(2):
		music_players.append(make_player("Music"))
		ambient_players.append(make_player("SFX"))
	for i in range(SFX_POOL):
		sfx_players.append(make_player("SFX"))
	apply_volumes()

func make_player(bus: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	return player

func apply_volumes() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(Settings.master, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(Settings.music * duck, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(Settings.sfx, 0.0001)))

func stream(path: String, loop: bool) -> AudioStream:
	if cache.has(path):
		return cache[path]
	if not ResourceLoader.exists(path):
		return null
	var loaded: AudioStream = load(path)
	if loop and loaded is AudioStreamWAV:
		loaded.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loaded.loop_begin = 0
		loaded.loop_end = int(loaded.get_length() * loaded.mix_rate)
	cache[path] = loaded
	return loaded

func crossfade(players: Array[AudioStreamPlayer], active: int, path: String, fade: float, peak_db: float) -> int:
	var old := players[active]
	var next_index := 1 - active
	var next := players[next_index]
	var tween := create_tween().set_parallel(true)
	tween.tween_property(old, "volume_db", -60.0, fade)
	var loaded: AudioStream = stream(path, true) if path != "" else null
	if loaded != null:
		next.stream = loaded
		next.volume_db = -60.0
		next.play()
		tween.tween_property(next, "volume_db", peak_db, fade)
		return next_index
	next.stop()
	return active

func play_music(track: String, fade := 2.0) -> void:
	if track == current_music:
		return
	current_music = track
	var path := "res://audio/music/%s.wav" % track if track != "" else ""
	active_music = crossfade(music_players, active_music, path, fade, -6.0)

func play_ambient(track: String, fade := 1.5) -> void:
	if track == current_ambient:
		return
	current_ambient = track
	var path := "res://audio/ambient/%s.wav" % track if track != "" else ""
	active_ambient = crossfade(ambient_players, active_ambient, path, fade, -12.0)

func play(sound: String, volume_db := 0.0, pitch_spread := 0.0) -> void:
	var loaded: AudioStream = stream("res://audio/sfx/%s.wav" % sound, false)
	if loaded == null:
		return
	for player in sfx_players:
		if not player.playing:
			player.stream = loaded
			player.volume_db = volume_db
			player.pitch_scale = 1.0 + randf_range(-pitch_spread, pitch_spread)
			player.play()
			return
