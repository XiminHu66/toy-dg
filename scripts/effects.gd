extends Node

const CUES := ["click","pickup","place","rotate","error","bag","card","slash","hit","shield","spell","shuffle","step","chest","door","victory","loss","coins","forge","enchant","dice","heal","paper","loot"]
const SETTINGS := "user://effects.cfg"
var clips := {}
var voices: Array[AudioStreamPlayer] = []
var recent := {}
var level := 70

func _ready() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS)==OK:
		level = clampi(int(config.get_value("sound","level",70)),0,100)
	for cue in CUES:
		var clip := load("res://assets/sfx/%s.wav" % cue) as AudioStreamWAV
		if clip and clip.get_length()>0:
			clips[cue] = clip
	for i in range(8):
		var player := AudioStreamPlayer.new()
		add_child(player)
		voices.append(player)

func cycle() -> void:
	level = {0:35,35:70,70:100,100:0}.get(level,70)
	for voice in voices:
		voice.stop()
	var config := ConfigFile.new()
	config.set_value("sound","level",level)
	if config.save(SETTINGS)!=OK:
		push_warning("Unable to save SFX volume")
	play("click")

func play(cue: String) -> void:
	if level==0 or not clips.has(cue):
		return
	var now := Time.get_ticks_msec()
	if now-int(recent.get(cue,-1000))<65:
		return
	recent[cue] = now
	for voice in voices:
		if not voice.playing:
			voice.stream = clips[cue]
			voice.volume_db = linear_to_db(level/100.0) - (8.0 if cue=="click" else 2.0)
			voice.play()
			return
