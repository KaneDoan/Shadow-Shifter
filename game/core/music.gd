extends Node

# Background music. An autoload, so it keeps playing across R restarts
# (which reload the scene) instead of starting over each time.

const VOLUME_DB := -12.0

var player: AudioStreamPlayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--suite="):
			return
	var track: AudioStreamOggVorbis = load("res://assets/music/stealth.ogg")
	track.loop = true
	player = AudioStreamPlayer.new()
	player.stream = track
	player.volume_db = VOLUME_DB
	add_child(player)
	player.play()
