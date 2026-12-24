extends SceneTree
## Renders every sound of the game into `assets/audio/*.res` (kept in Git and
## shipped), from the recipes below. The game used to synthesise them as the
## valley opened, which held a browser up for half a second and again at each
## note the score had not played before. Run after changing a recipe, or the
## score's scales or registers:
## Godot --headless --path . --script res://tools/bake_audio.gd
const Synth = preload("res://addons/hatchery/audio/synth.gd")
const Music = preload("res://scripts/presentation/music_director.gd")
const RATE: int = Synth.RATE
const OUT: String = "res://assets/audio/"
## Peak levels the sounds were mixed at, as fractions of full scale.
const TONE_PEAK: float = 26000.0 / 32767.0
const WIND_PEAK: float = 12000.0 / 32767.0
const RAIN_PEAK: float = 9000.0 / 32767.0
const PLUCK_PEAK: float = 20000.0 / 32767.0

var _rng := RandomNumberGenerator.new()
var _bytes: int = 0


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_rng.seed = 7
	_keep("place", _tone([[140.0, 0.6], [70.0, 0.4]], 0.09, 0.35, 30.0))
	_keep("break", _tone([[90.0, 0.3]], 0.12, 0.7, 40.0))
	_keep("chime", _tone([[880.0, 0.5], [1320.0, 0.3], [1760.0, 0.2]], 1.4, 0.0, 2.5))
	_keep("bell", _tone([[660.0, 0.6], [990.0, 0.25]], 0.9, 0.0, 4.0))
	_keep("thunder", _tone([[45.0, 0.5], [70.0, 0.3]], 2.6, 0.75, 1.6))
	_keep("bronze", _tone([[330.0, 0.5], [512.0, 0.3], [790.0, 0.2]], 2.4, 0.0, 1.3))
	_keep("drums", _tone([[60.0, 0.8]], 0.4, 0.25, 9.0))
	_keep("rain", Synth.hiss_loop(_rng, 4.0, RAIN_PEAK))
	_keep("wind", Synth.wind_loop(_rng, 4.0, 0.02, WIND_PEAK))
	_rng.seed = 2026
	_keep("score_bell", _ring(Music.ROOT_HZ * 4.0, 3.0))
	_keep("score_drum", _thump())
	_keep("drone_calm", _drone_loop([1.0, 1.5], 0.06))
	_keep("drone_tense", _drone_loop([0.5, 0.5 * pow(2.0, 1.0 / 12.0)], 0.08))
	for semitone in Music.semitones():
		_keep(Music.note_name(semitone), Synth.pluck(Music.ROOT_HZ * pow(2.0, semitone / 12.0), 2.4, 1.6, PLUCK_PEAK))
	print("baked %d KB" % (_bytes / 1024))
	quit(0)


## Saves a sound compressed (QOA, about a fifth of the size), loop and all.
func _keep(name: String, sound: AudioStreamWAV) -> void:
	var raw: String = "user://bake_audio.wav"
	sound.save_to_wav(raw)
	var packed: AudioStreamWAV = AudioStreamWAV.load_from_file(raw, {"compress/mode": 2})
	DirAccess.remove_absolute(raw)
	packed.loop_mode = sound.loop_mode
	packed.loop_begin = sound.loop_begin
	packed.loop_end = sound.loop_end
	var problem: Error = ResourceSaver.save(packed, OUT + name + ".res")
	if problem != OK or packed.format != AudioStreamWAV.FORMAT_QOA or not is_equal_approx(packed.get_length(), sound.get_length()):
		push_error("%s was not baked: %s" % [name, error_string(problem)])
		quit(1)
	_bytes += packed.data.size()


## Partials [[frequency, weight]], with a share of noise, decaying `decay`.
func _tone(partials: Array, seconds: float, noise: float, decay: float) -> AudioStreamWAV:
	return Synth.tone(_rng, partials, seconds, noise, decay, TONE_PEAK)


func _ring(hz: float, seconds: float) -> AudioStreamWAV:
	var count: int = int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t: float = float(i) / RATE
		var value: float = (sin(TAU * hz * t) * 0.5 + sin(TAU * hz * 2.76 * t) * 0.3 + sin(TAU * hz * 5.4 * t) * 0.15) * exp(-t * 1.1) * minf(t * 500.0, 1.0)
		data.encode_s16(i * 2, int(clampf(value, -1.0, 1.0) * 16000.0))
	return Synth.stream(data)


func _thump() -> AudioStreamWAV:
	var count: int = int(0.5 * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t: float = float(i) / RATE
		var hz: float = 70.0 * exp(-t * 4.0) + 40.0
		var value: float = sin(TAU * hz * t) * exp(-t * 9.0) + _rng.randf_range(-1.0, 1.0) * 0.15 * exp(-t * 30.0)
		data.encode_s16(i * 2, int(clampf(value, -1.0, 1.0) * 26000.0))
	return Synth.stream(data)


## Eight seconds of a soft drone on the root (ratios of it), looping cleanly.
func _drone_loop(ratios: Array, wobble: float) -> AudioStreamWAV:
	var count: int = RATE * 8
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t: float = float(i) / RATE
		var swell: float = 0.7 + 0.3 * sin(TAU * t / 8.0)
		var value: float = 0.0
		for ratio in ratios:
			var hz: float = Music.ROOT_HZ * 0.5 * float(ratio)
			value += sin(TAU * hz * t + wobble * sin(TAU * 0.25 * t)) / ratios.size()
		data.encode_s16(i * 2, int(clampf(value * swell, -1.0, 1.0) * 9000.0))
	var stream: AudioStreamWAV = Synth.stream(data)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = count
	return stream
