extends Node

var enabled := true
var muted := false
var streams: Dictionary = {}

func _ready() -> void:
	muted = AudioServer.is_bus_mute(0)
	if not enabled:
		return
	for name in ["slash", "shift", "impact", "death", "switch", "door", "key", "alarm", "win"]:
		streams[name] = load("res://assets/audio/%s.wav" % name)
	# The synth pad is retired: core/music.gd now plays the stealth track.

func play(name: String, volume: float = -11.0) -> void:
	if not enabled or not streams.has(name):
		return
	var voice := AudioStreamPlayer.new()
	voice.stream = streams[name]
	voice.volume_db = volume
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()

func toggle_mute() -> void:
	muted = not AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0, muted)
