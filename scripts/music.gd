extends Node
## Soft background music, made by the game itself (no audio files): warm pad chords, a gentle
## bass, and a marimba melody that wanders over a pentatonic scale, through a big soft reverb.
## It never repeats exactly. Each instrument is one short sound rendered once at start-up and
## re-pitched for every note. Volume lives in the profile (Menu > Music volume).

const Profile := preload("res://scripts/profile.gd")

const RATE := 22050
const BPM := 80.0
const STEP := 60.0 / BPM / 2.0  # an eighth note, in seconds
const BUS := "Music"
## Overall loudness: the volume slider's setting times this (half, so it sits under the game).
const LEVEL := 0.5
## In the browser an extra audio bus ends up wired in a loop with no way out to the speakers
## (silence), so there the music plays on Master and its volume is set note by note.
var _web := OS.has_feature("web")
var _gain_db := 0.0

## Chord progressions, two bars a chord: [root semitone above C, chord tones above the root].
const MAJ7 := [0, 4, 7, 11]
const MIN7 := [0, 3, 7, 10]
const SIX := [0, 4, 7, 9]
const PROGRESSIONS := [
	[[0, MAJ7], [9, MIN7], [5, MAJ7], [7, SIX]],
	[[5, MAJ7], [4, MIN7], [2, MIN7], [0, MAJ7]],
	[[0, MAJ7], [5, MAJ7], [9, MIN7], [7, SIX]],
	[[2, MIN7], [7, SIX], [0, MAJ7], [9, MIN7]],
]
## C major pentatonic, for the melody.
const PENTA := [0, 2, 4, 7, 9]

var _pad: AudioStreamWAV
var _marimba: AudioStreamWAV
var _bass: AudioStreamWAV
var _chime: AudioStreamWAV
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _pads: Array[AudioStreamPlayer] = []
var _ready_to_play := false
var _t := 0.0
var _step := 0
var _prog: Array = PROGRESSIONS[0]
var _mel := 7  # index into the melody's scale notes
var _rng := RandomNumberGenerator.new()
var _melody_notes: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_make_bus()
	for i in 18:
		var p := AudioStreamPlayer.new()
		p.bus = "Master" if _web else BUS
		add_child(p)
		_voices.append(p)
	for o in [5, 6]:  # melody range: two octaves of pentatonic, C5 to A6
		for s in PENTA:
			_melody_notes.append(12 * o + 12 + s)
	apply_volume()
	_build.call_deferred()


func _make_bus() -> void:
	if _web or AudioServer.get_bus_index(BUS) >= 0:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, BUS)
	AudioServer.set_bus_send(i, "Master")
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 4200.0
	AudioServer.add_bus_effect(i, lp)
	var rv := AudioEffectReverb.new()
	rv.room_size = 0.85
	rv.damping = 0.55
	rv.spread = 1.0
	rv.wet = 0.38
	rv.dry = 0.75
	AudioServer.add_bus_effect(i, rv)
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -1.5
	AudioServer.add_bus_effect(i, lim)


## 0 (off) to 1. Saved in the profile, so it's the same in every game.
func volume() -> float:
	return float(Profile.data().get("music_volume", 0.45))


## The Menu's Music on/off switch (the volume is kept while it's off).
func is_on() -> bool:
	return bool(Profile.data().get("music_on", true))


func set_on(on: bool) -> void:
	Profile.data()["music_on"] = on
	Profile.save_settings()
	apply_volume()


## Volume actually playing: 0 when switched off.
func _level() -> float:
	return volume() if is_on() else 0.0


func set_volume(v: float) -> void:
	Profile.data()["music_volume"] = clampf(v, 0.0, 1.0)
	Profile.save_settings()
	apply_volume()


func apply_volume() -> void:
	var v := _level()
	# Test runs stay quiet unless they're recording the music.
	var args := Array(OS.get_cmdline_user_args())
	if args.any(func(a): return String(a).begins_with("--screenshot")) and not args.any(func(a): return String(a).begins_with("--music-record")):
		v = 0.0
	_gain_db = linear_to_db(maxf(v * LEVEL, 0.001)) + 1.0
	if _web:
		if v <= 0.001:
			for p in _voices:
				p.stop()
			_pads.clear()
		return
	var i := AudioServer.get_bus_index(BUS)
	AudioServer.set_bus_mute(i, v <= 0.001)
	AudioServer.set_bus_volume_db(i, _gain_db)


# --- The instruments ------------------------------------------------------------------------

## Render one note: partials are [frequency multiple, loudness, decay per second].
func _render(freq: float, secs: float, partials: Array, attack: float, release: float, tremolo: float = 0.0) -> AudioStreamWAV:
	var n := int(secs * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var peak := 0.0001
	for i in n:
		var t := float(i) / RATE
		var s := 0.0
		for p in partials:
			s += p[1] * sin(TAU * freq * p[0] * t) * exp(-p[2] * t)
		var env := minf(1.0, t / attack) * clampf((secs - t) / release, 0.0, 1.0)
		if tremolo > 0.0:
			env *= 1.0 - tremolo * (0.5 + 0.5 * sin(TAU * 0.25 * t))
		s *= env
		buf[i] = s
		peak = maxf(peak, absf(s))
	var data := PackedByteArray()
	data.resize(n * 2)
	var k := 0.9 / peak
	for i in n:
		data.encode_s16(i * 2, int(clampf(buf[i] * k, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


func _build() -> void:
	# A frame between each so start-up never stalls.
	await get_tree().process_frame
	_marimba = _render(_hz(84), 1.8, [[1.0, 1.0, 3.2], [4.0, 0.22, 11.0], [9.9, 0.05, 28.0]], 0.003, 0.3)
	await get_tree().process_frame
	_bass = _render(_hz(48), 3.0, [[1.0, 1.0, 0.8], [2.0, 0.22, 1.6], [3.0, 0.06, 2.5]], 0.03, 0.6)
	await get_tree().process_frame
	_chime = _render(_hz(96), 3.0, [[1.0, 1.0, 1.6], [2.76, 0.3, 3.0], [5.4, 0.12, 5.0]], 0.002, 0.8)
	await get_tree().process_frame
	_pad = _render(_hz(72), 9.0, [[1.0, 1.0, 0.0], [1.0045, 0.7, 0.0], [0.9965, 0.5, 0.0], [2.0, 0.18, 0.2], [3.0, 0.05, 0.5]], 1.6, 2.5, 0.12)
	_ready_to_play = true
	_t = STEP  # start on the next frame


static func _hz(midi: int) -> float:
	return 440.0 * pow(2.0, (midi - 69) / 12.0)


func _play(stream: AudioStream, midi: int, base_midi: int, loud: float) -> AudioStreamPlayer:
	var p := _voices[_next_voice]
	for i in _voices.size():  # prefer a voice that's free and isn't holding a pad chord
		var q := _voices[(_next_voice + i) % _voices.size()]
		if not q.playing and not _pads.has(q):
			p = q
			break
	_next_voice = (_voices.find(p) + 1) % _voices.size()
	_pads.erase(p)
	p.stream = stream
	p.pitch_scale = pow(2.0, (midi - base_midi) / 12.0)
	p.volume_db = linear_to_db(loud) + (_gain_db if _web else 0.0)
	if _web and _level() <= 0.001:
		return p
	p.play()
	return p


# --- The tune -------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not _ready_to_play:
		return
	_t -= delta
	while _t <= 0.0:
		_t += STEP
		_tick()
		_step += 1


func _tick() -> void:
	var bar := _step / 8
	var beat := _step % 8
	var phrase := bar % 8  # 8 bars: 4 chords of 2 bars
	var chord: Array = _prog[phrase / 2]
	var root: int = chord[0]
	var tones: Array = chord[1]
	if beat == 0 and phrase == 0 and bar > 0:
		# A new phrase: now and then, a different chord progression.
		if _rng.randf() < 0.4:
			_prog = PROGRESSIONS[_rng.randi() % PROGRESSIONS.size()]
			chord = _prog[0]
			root = chord[0]
			tones = chord[1]
	# Every 32 bars, 8 bars rest for the melody (just pads and bass), so it breathes.
	var quiet := (bar % 32) >= 24
	if beat == 0 and phrase % 2 == 0:
		_new_chord(root, tones)
	if beat == 0 or (beat == 4 and _rng.randf() < 0.35):
		_play(_bass, 43 + posmod(root - 7, 12), 48, 0.2 if beat == 0 else 0.12)
	if not quiet:
		_melody(beat, bar, root, tones)
	if beat == 0 and _rng.randf() < 0.12:
		var c: int = 84 + PENTA[_rng.randi() % PENTA.size()] + 12
		_play(_chime, c, 96, 0.07)


func _new_chord(root: int, tones: Array) -> void:
	# Let the old chord fade out slowly while the new one swells in.
	for p in _pads:
		var tw := create_tween()
		tw.tween_property(p, "volume_db", -60.0, 2.2)
		tw.tween_callback(p.stop)
	_pads.clear()
	# Voice the chord between G3 and C5, root not doubled up top.
	var notes: Array = []
	for i in range(1, tones.size()):
		var m: int = 55 + posmod(root + tones[i] - 7, 12)
		notes.append(m)
	notes.append(48 + root if root < 7 else 36 + root)
	for m in notes:
		var p := _play(_pad, m, 72, 0.055)
		_pads.append(p)


func _melody(beat: int, bar: int, root: int, tones: Array) -> void:
	# Call and answer: play for 2 bars, then mostly rest for 2.
	var playing := (bar % 4) < 2
	var chance := 0.55 if playing else 0.12
	if beat % 2 == 0:
		chance += 0.15  # on the beat
	if _rng.randf() > chance:
		return
	# Wander a step or two; lean towards chord tones on strong beats.
	_mel = clampi(_mel + [-2, -1, -1, 0, 1, 1, 2][_rng.randi() % 7], 0, _melody_notes.size() - 1)
	var midi: int = _melody_notes[_mel]
	if beat % 4 == 0:
		var best := midi
		var best_d := 99
		for m in _melody_notes:
			if tones.has(posmod(m - root, 12)) and absi(m - midi) < best_d:
				best = m
				best_d = absi(m - midi)
		if best_d <= 2:
			midi = best
			_mel = _melody_notes.find(midi)
	var loud := _rng.randf_range(0.09, 0.15) * (1.15 if beat == 0 else 1.0)
	_play(_marimba, midi, 84, loud)
	# Now and then a soft octave-down echo.
	if _rng.randf() < 0.15 and midi - 12 >= 60:
		_play(_marimba, midi - 12, 84, loud * 0.5)
