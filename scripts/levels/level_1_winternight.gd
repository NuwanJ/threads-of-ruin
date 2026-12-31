extends BaseLevel


func _ready() -> void:
	level_title = "Winternight"
	wave_sizes = [4, 6, 8]
	wave_spawn_intervals = [4.0, 3.6, 3.2]
	wave_rest_duration = 5.0
	AudioManager.play_bgm("res://assets/audio/bgm_winternight.mp3")
	super._ready()
