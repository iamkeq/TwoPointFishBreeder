extends Node
## Short, soft sound effects, made by the game itself like the music (no audio files): button
## clicks, a sale at the till, notices, putting something down, new fry and the month's end.
## Each sound is rendered once at start-up. They're rate limited, so a busy shop at 4x speed
## stays calm. The switch and volume live in the profile (Menu > Settings).
##
## Everything plays on the Master bus with its own volume: extra buses are silent in the
## browser (see music.gd).

const Profile := preload("res://scripts/profile.gd")

const RATE := 22050
## Overall loudness: the volume slider's setting times this.
const LEVEL := 0.8
const VOICES := 5
## A sale or a notice keeps quiet this soon (ms) after another sound: they come in bunches.
const HUSH := 300

## Each sound: its length, its notes [start, pitch in Hz, loudness, decay per second], its
## overtones [frequency multiple, loudness, extra decay], how loud it plays, the shortest gap
## (ms) before it plays again, and whether it gives way to other sounds.
const SOUNDS := {
	"click": {"secs": 0.07, "notes": [[0.0, 620.0, 1.0, 55.0]], "over": [[2.7, 0.25, 60.0]], "loud": 0.22, "gap": 40},
	"sale": {"secs": 0.55, "notes": [[0.0, 783.99, 0.7, 9.0], [0.075, 1046.5, 1.0, 8.0]], "over": [[4.0, 0.12, 14.0]], "loud": 0.3, "gap": 900, "soft": true},
	"notice": {"secs": 0.6, "notes": [[0.0, 659.26, 1.0, 7.0]], "over": [[2.0, 0.2, 5.0], [5.4, 0.05, 14.0]], "loud": 0.24, "gap": 1500, "soft": true},
	"place": {"secs": 0.22, "notes": [[0.0, 165.0, 1.0, 20.0], [0.0, 330.0, 0.35, 40.0]], "over": [[2.4, 0.15, 45.0]], "loud": 0.5, "gap": 90},
	"breed": {"secs": 1.0, "notes": [[0.0, 523.25, 0.7, 6.0], [0.09, 659.26, 0.75, 6.0], [0.18, 783.99, 0.8, 6.0], [0.27, 1046.5, 1.0, 5.0]],
		"over": [[4.0, 0.1, 12.0]], "loud": 0.3, "gap": 2500},
	"month": {"secs": 1.7, "notes": [[0.0, 392.0, 0.8, 3.0], [0.12, 493.88, 0.8, 3.0], [0.24, 587.33, 0.8, 3.0], [0.36, 783.99, 1.0, 2.8]],
		"over": [[2.0, 0.15, 3.0], [4.0, 0.06, 9.0]], "loud": 0.34, "gap": 3000},
}

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last := {}  # sound -> when it last played (ms)
var _last_any := -100000
var _test_run := Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--screenshot"))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	get_tree().node_added.connect(_on_node_added)
	Game.notify.connect(func(_t): play("notice"))
	Game.month_ended.connect(func(_r): play("month"))
	_build.call_deferred()


## Every button in the game clicks.
func _on_node_added(n: Node) -> void:
	if n is BaseButton and not (n as BaseButton).pressed.is_connected(_click):
		(n as BaseButton).pressed.connect(_click)


func _click() -> void:
	play("click")


func _build() -> void:
	for id in SOUNDS:
		await get_tree().process_frame  # one a frame, so start-up never stalls
		_streams[id] = _render(SOUNDS[id])


func _render(s: Dictionary) -> AudioStreamWAV:
	var n := int(float(s["secs"]) * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var partials: Array = [[1.0, 1.0, 0.0]] + s["over"]
	for note in s["notes"]:
		var from := int(note[0] * RATE)
		for p in partials:
			var w: float = TAU * note[1] * p[0] / RATE
			var fade: float = (note[3] + p[2]) / RATE
			var loud: float = note[2] * p[1]
			for i in n - from:
				buf[from + i] += loud * sin(w * i) * exp(-fade * i) * minf(1.0, i / 90.0)
	var peak := 0.0001
	for v in buf:
		peak = maxf(peak, absf(v))
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var end := minf(1.0, float(n - i) / 400.0)  # no click when it stops
		data.encode_s16(i * 2, int(buf[i] / peak * 0.9 * end * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav


## Play a sound, unless it's switched off or it played a moment ago.
func play(id: String) -> void:
	if _test_run or not is_on() or volume() <= 0.0 or not _streams.has(id):
		return
	var s: Dictionary = SOUNDS[id]
	var now := Time.get_ticks_msec()
	var gap := int(s["gap"])
	if s.get("soft", false):
		if Game.speed >= 2:
			gap *= Game.speed  # days fly by at 2x and 4x: fewer sales and notices are heard
		if now - _last_any < HUSH:
			return
	if now - int(_last.get(id, -100000)) < gap:
		return
	_last[id] = now
	if id != "click":
		_last_any = now
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[id]
	p.volume_db = linear_to_db(maxf(volume() * LEVEL * float(s["loud"]), 0.0001))
	p.play()


## 0 (off) to 1, like Music.volume().
func volume() -> float:
	return clampf(float(Profile.data().get("sfx_volume", 0.4)), 0.0, 1.0)


func set_volume(v: float) -> void:
	Profile.data()["sfx_volume"] = clampf(v, 0.0, 1.0)
	Profile.save_settings()


func is_on() -> bool:
	return bool(Profile.data().get("sfx_on", true))


func set_on(on: bool) -> void:
	Profile.data()["sfx_on"] = on
	Profile.save_settings()
