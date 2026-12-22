extends RefCounted
## Window mode, window size and interface size (Settings). Kept in the profile, like the music
## volume, and put back when the game starts. Anything odd in the file is ignored or brought
## into range, so a bad value can't leave the window off screen or the buttons out of reach.

const Profile := preload("res://scripts/profile.gd")

## [id in the profile, name, Godot's window mode]. Godot's plain "fullscreen" is a borderless
## window over the whole screen.
const MODES := [
	["windowed", "Windowed", DisplayServer.WINDOW_MODE_WINDOWED],
	["borderless", "Borderless window", DisplayServer.WINDOW_MODE_FULLSCREEN],
	["fullscreen", "Full screen", DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN],
]
const SIZES := [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080),
	Vector2i(1920, 1200), Vector2i(2560, 1440), Vector2i(3440, 1440), Vector2i(3840, 2160)]
const SMALLEST := Vector2i(960, 540)
## Interface sizes. The interface is laid out for 1600x900 or more; at the largest size here
## that leaves 1280x720, the least the top bar and the menu buttons fit in.
const SCALES := [0.8, 0.9, 1.0, 1.1, 1.25]

static var _applied := false


## Browsers and phones look after the window themselves.
static func has_window() -> bool:
	return not OS.has_feature("web") and not OS.has_feature("mobile")


## Once, when the game starts.
static func apply_saved() -> void:
	if _applied:
		return
	_applied = true
	_root().content_scale_factor = ui_scale()
	# Test runs (--screenshot) keep the window they were given.
	if not has_window() or Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--screenshot")):
		return
	if Profile.data().has("window_mode") or Profile.data().has("window_size"):
		_apply_window()


static func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


## "windowed", "borderless" or "fullscreen".
static func mode() -> String:
	var saved: Variant = Profile.data().get("window_mode", "windowed")
	return saved if saved is String and MODES.any(func(m): return m[0] == saved) else "windowed"


static func set_mode(id: String) -> void:
	Profile.data()["window_mode"] = id
	Profile.save_settings()
	_apply_window()


## The part of the screen a window can use (not the taskbar).
static func _screen() -> Rect2i:
	return DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())


## The size picked for windowed mode, or the usual one. Never bigger than the screen.
static func window_size() -> Vector2i:
	var s := Vector2i(int(ProjectSettings.get_setting("display/window/size/viewport_width")),
		int(ProjectSettings.get_setting("display/window/size/viewport_height")))
	var saved: Variant = Profile.data().get("window_size")
	if saved is Array and saved.size() == 2 and saved.all(func(n): return n is float or n is int):
		for z in SIZES:  # only the sizes in the list: nothing hand-written or damaged
			if z.x == saved[0] and z.y == saved[1]:
				s = z
	return s.clamp(SMALLEST, _screen().size.max(SMALLEST))


## The sizes that fit on this screen.
static func sizes() -> Array:
	var most := _screen().size
	return SIZES.filter(func(s): return s.x <= most.x and s.y <= most.y)


static func set_window_size(s: Vector2i) -> void:
	Profile.data()["window_size"] = [s.x, s.y]
	Profile.save_settings()
	_apply_window()


static func _apply_window() -> void:
	var want := mode()
	for m in MODES:
		if m[0] == want:
			DisplayServer.window_set_mode(m[2])
	if want != "windowed":
		return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
	DisplayServer.window_set_size(window_size())
	# In the middle of the screen, with the title bar always in reach.
	var area := _screen()
	var frame := DisplayServer.window_get_size_with_decorations()
	var bar := DisplayServer.window_get_position() - DisplayServer.window_get_position_with_decorations()
	DisplayServer.window_set_position(area.position + ((area.size - frame) / 2).max(Vector2i.ZERO) + bar)


## Interface size: 1 is the usual, one of SCALES.
static func ui_scale() -> float:
	var v: Variant = Profile.data().get("ui_scale", 1.0)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ui-scale="):  # testing
			v = float(a.substr(11))
	if not (v is float or v is int) or not is_finite(v):
		return 1.0
	var best := 1.0
	for s in SCALES:
		if absf(s - v) < absf(best - v):
			best = s
	return best


static func set_ui_scale(s: float) -> void:
	Profile.data()["ui_scale"] = s
	Profile.save_settings()
	_root().content_scale_factor = ui_scale()
