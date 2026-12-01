extends Node
## Chiptune sound (autoload `Sfx`): sound effects and looping music synthesised in code,
## so every game has sound without audio files.

const RATE := 22050
const VOICES := 10

## name: [wave, start Hz, end Hz, seconds, volume]   wave: 0 square, 1 triangle, 2 noise, 3 saw
const PRESETS := {
	"blip": [0, 880.0, 880.0, 0.05, 0.35],
	"select": [0, 660.0, 990.0, 0.08, 0.35],
	"back": [0, 660.0, 440.0, 0.08, 0.35],
	"jump": [0, 300.0, 700.0, 0.16, 0.35],
	"coin": [0, 990.0, 1760.0, 0.12, 0.3],
	"shoot": [3, 1200.0, 300.0, 0.09, 0.22],
	"laser": [0, 1500.0, 500.0, 0.12, 0.25],
	"hit": [2, 400.0, 100.0, 0.12, 0.45],
	"hurt": [3, 300.0, 80.0, 0.25, 0.4],
	"boom": [2, 200.0, 30.0, 0.45, 0.55],
	"power": [1, 300.0, 1200.0, 0.35, 0.45],
	"step": [2, 900.0, 600.0, 0.03, 0.15],
	"thud": [1, 160.0, 60.0, 0.12, 0.5],
	"lose": [0, 440.0, 110.0, 0.8, 0.35],
	"win": [0, 520.0, 1040.0, 0.6, 0.35],
}

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _cache := {}
var _music := AudioStreamPlayer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music.volume_db = -9.0
	add_child(_music)


## Play a preset by name, with an optional pitch scale.
func play(name: String, pitch := 1.0) -> void:
	if not _cache.has(name):
		var p: Array = PRESETS.get(name, PRESETS["blip"])
		_cache[name] = _make(p[0], p[1], p[2], p[3], p[4])
	_voice(_cache[name], pitch)


## Play one note (used for melodies and rhythm). wave as in PRESETS.
func tone(freq: float, seconds := 0.15, wave := 0, volume := 0.3) -> void:
	var key := "t%d_%d_%d_%d" % [int(freq), int(seconds * 1000), wave, int(volume * 100)]
	if not _cache.has(key):
		_cache[key] = _make(wave, freq, freq, seconds, volume)
	_voice(_cache[key], 1.0)


## Start a looping chiptune made from `seed`: bass, lead and drums, `bars` bars at `bpm`.
## minor picks a darker scale. Same seed, same song.
func music(seed: int, bpm := 132.0, minor := false, bars := 8) -> void:
	var key := "m%d_%d_%s_%d" % [seed, int(bpm), minor, bars]
	if not _cache.has(key):
		_cache[key] = _compose(seed, bpm, minor, bars)
	if _music.stream == _cache[key] and _music.playing:
		return
	_music.stream = _cache[key]
	_music.play()


func stop_music() -> void:
	_music.stop()


func pause_music(paused: bool) -> void:
	_music.stream_paused = paused


## Length in seconds of one beat of the song last started with music().
func beat_length(bpm: float) -> float:
	return 60.0 / bpm


func _voice(stream: AudioStream, pitch: float) -> void:
	var p := _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = stream
	p.pitch_scale = pitch
	p.play()


func _make(wave: int, f0: float, f1: float, seconds: float, volume: float) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	var noise := 0.0
	for i in n:
		var t := float(i) / n
		var f := lerpf(f0, f1, t)
		phase += f / RATE
		var s := _osc(wave, phase, noise)
		if wave == 2 and int(phase * 2.0) != int((phase - f / RATE) * 2.0):
			noise = randf_range(-1.0, 1.0)
		var env := minf(1.0, i / 60.0) * (1.0 - t) * (1.0 - t * 0.3)
		data.encode_s16(i * 2, int(clampf(s * env * volume, -1.0, 1.0) * 32000.0))
	return _wav(data, false)


func _osc(wave: int, phase: float, noise: float) -> float:
	var p := fmod(phase, 1.0)
	match wave:
		0: return 1.0 if p < 0.5 else -1.0
		1: return 4.0 * absf(p - 0.5) - 1.0
		2: return noise
		_: return 2.0 * p - 1.0


func _compose(seed: int, bpm: float, minor: bool, bars: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var scale := [0, 2, 3, 5, 7, 8, 10] if minor else [0, 2, 4, 5, 7, 9, 11]
	var root := 110.0 * pow(2.0, rng.randi_range(0, 5) / 12.0)
	var progression := [0, 5, 3, 4] if not minor else [0, 5, 6, 4]
	if rng.randf() < 0.4:
		progression = [0, 3, 4, 0] if not minor else [0, 3, 6, 5]
	var step_len := 60.0 / bpm / 2.0  # eighth notes
	var steps := bars * 8
	var n := int(steps * step_len * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	# a two-bar motif repeated over the chords
	var motif: Array[int] = []
	for i in 16:
		motif.append(rng.randi_range(0, 7) if rng.randf() < 0.75 else -1)
	var lead_phase := 0.0
	var bass_phase := 0.0
	var noise := 0.0
	var spb := int(step_len * RATE)
	for st in steps:
		var chord: int = progression[(st / 8) % progression.size()]
		var deg: int = motif[st % 16]
		var bass_f := root * pow(2.0, scale[chord % 7] / 12.0) / 2.0
		var lead_f := 0.0
		if deg >= 0:
			var d := chord + deg
			lead_f = root * 2.0 * pow(2.0, (scale[d % 7] + 12 * (d / 7)) / 12.0)
		var kick := st % 4 == 0
		var hat := st % 2 == 1
		var snare := st % 8 == 4
		for j in spb:
			var i := st * spb + j
			if i >= n:
				break
			var t := float(j) / spb
			var s := 0.0
			bass_phase += bass_f / RATE
			s += _osc(1, bass_phase, 0.0) * 0.32 * (1.0 - t * 0.4)
			if lead_f > 0.0:
				lead_phase += lead_f / RATE
				s += (0.5 if fmod(lead_phase, 1.0) < 0.25 else -0.5) * 0.28 * (1.0 - t * 0.7)
			if j % 4 == 0:
				noise = randf_range(-1.0, 1.0)
			if kick and t < 0.35:
				s += sin(TAU * (90.0 - t * 160.0) * j / RATE) * 0.5 * (1.0 - t / 0.35)
			if hat and t < 0.12:
				s += noise * 0.08 * (1.0 - t / 0.12)
			if snare and t < 0.3:
				s += noise * 0.22 * (1.0 - t / 0.3)
			data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 26000.0))
	return _wav(data, true)


func _wav(data: PackedByteArray, loop: bool) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = data.size() / 2
	return w
