extends CanvasLayer
## The on-screen interface: top bar (money, date, reputation, speed), the toolbar and its
## panels (Build, Order, Fish, Marketing, Reports), the panel for whatever is selected,
## pop-up messages and the end-of-month report.

const Data := preload("res://scripts/data.gd")
const Tank := preload("res://scripts/world/tank.gd")
const Shelf := preload("res://scripts/world/shelf.gd")
const FishData := preload("res://scripts/fish_data.gd")
const L := preload("res://scripts/world/layout.gd")
const Building := preload("res://scripts/world/building.gd")
const WallAward := preload("res://scripts/world/wall_award.gd")
const BowlShelf := preload("res://scripts/world/bowl_shelf.gd")
const StoragePool := preload("res://scripts/world/storage_pool.gd")
const Genetics := preload("res://scripts/genetics.gd")
const Goals := preload("res://scripts/goals.gd")
const FishIcon := preload("res://scripts/ui/fish_icon.gd")
const SaveGame := preload("res://scripts/save_game.gd")
const Challenges := preload("res://scripts/challenges.gd")
const Profile := preload("res://scripts/profile.gd")
const Branches := preload("res://scripts/branches.gd")
const Heatmap := preload("res://scripts/world/heatmap.gd")
const Display := preload("res://scripts/display.gd")

## Interface styles (Menu > Interface style). "A" is the default. Each sets the colours,
## corner rounding and how the main menu buttons are laid out:
##   dock: one thin bar along the bottom, buttons in four groups
##   rail: a column of round icon buttons down the left
##   drawer: four tabs along the bottom, the open tab's buttons beside them
##   sidebar: a full-height list down the left with shortcut keys
const UI_STYLES := {
	"A": {"name": "Clean Dock", "nav": "dock", "panel": "#ffffff", "panel_a": 0.97, "btn": "#eef1f4", "hover": "#dde4ea",
		"press": "#0e7c86", "press_text": "#ffffff", "disabled": "#f4f6f8", "disabled_text": "#97a1ab", "border": "#cfd6dd",
		"border_w": 1, "card": "#f2f5f7", "bar_bg": "#e1e6eb", "text": "#1b2430", "muted": "#4a5562", "dim": "#6b7684",
		"accent": "#0e7c86", "good": "#1e7b45", "bad": "#b3261e", "backroom": "#b35400", "gold": "#8a5d00", "pink": "#b0306a",
		"radius": 14, "btn_radius": 10, "font": 15},
	"B": {"name": "Aquarium Glass", "nav": "rail", "panel": "#082834", "panel_a": 0.92, "btn": "#11404f", "hover": "#1a5566",
		"press": "#4fd1c5", "press_text": "#06303a", "disabled": "#0b3140", "disabled_text": "#5f8c93", "border": "#3f8f99",
		"border_w": 1, "card": "#0e3644", "bar_bg": "#0b3a47", "text": "#e6fafc", "muted": "#a9d9de", "dim": "#86b9bf",
		"accent": "#4fd1c5", "good": "#7ee0a0", "bad": "#ff8a65", "backroom": "#ffb37a", "gold": "#ffd166", "pink": "#ff9fc4",
		"radius": 22, "btn_radius": 16, "font": 15},
	"C": {"name": "Shopkeeper's Ledger", "nav": "drawer", "panel": "#f6eedc", "panel_a": 0.98, "btn": "#fbf6ea", "hover": "#f6e3b4",
		"press": "#3c7a4a", "press_text": "#fff6e8", "disabled": "#efe6d2", "disabled_text": "#a0927c", "border": "#6b4a2e",
		"border_w": 3, "card": "#fbf6ea", "bar_bg": "#e4d6ba", "text": "#2e2418", "muted": "#5e4d38", "dim": "#7a6850",
		"accent": "#2f6b3d", "good": "#2f6b3d", "bad": "#a63a24", "backroom": "#9a4a12", "gold": "#8a5d00", "pink": "#a3305e",
		"radius": 10, "btn_radius": 8, "font": 15, "btn_border": "#d9b978"},
	"D": {"name": "Compact Pro", "nav": "sidebar", "panel": "#15181d", "panel_a": 0.97, "btn": "#22262e", "hover": "#2c323c",
		"press": "#5b9dff", "press_text": "#0b1626", "disabled": "#1b1e24", "disabled_text": "#5d6570", "border": "#2c313a",
		"border_w": 1, "card": "#1c2027", "bar_bg": "#2c313a", "text": "#e8eaed", "muted": "#a3acb8", "dim": "#8a93a0",
		"accent": "#5b9dff", "good": "#3fb27f", "bad": "#f0716a", "backroom": "#e3a33b", "gold": "#e3c35b", "pink": "#f08ab8",
		"radius": 6, "btn_radius": 5, "font": 14},
}
## The main menu buttons, in groups: [group, [[panel id, label, shortcut key], ...]].
const NAV := [
	["Build", [["edit", "Edit", "M"], ["build", "Build", "B"], ["expand", "Expand", ""]]],
	["Shop", [["order", "Order", "O"], ["fish", "Fish", "F"], ["show", "Show", ""]]],
	["People", [["staff", "Staff", "H"], ["marketing", "Marketing", ""], ["branches", "Branches", ""]]],
	["Money", [["bank", "Bank", ""], ["reports", "Reports", ""], ["heat", "Heatmap", "T"], ["goals", "Goals", "G"]]],
]
## Line icons (24x24 SVG paths) for the menu buttons.
const NAV_ICONS := {
	"edit": "M4 20h4L19 9l-4-4L4 16z", "build": "M4 4h16v16H4z M12 8v8 M8 12h8",
	"expand": "M4 9V4h5 M20 15v5h-5 M4 4l6 6 M20 20l-6-6", "order": "M3 7l9-4 9 4-9 4z M3 7v10l9 4 9-4V7",
	"fish": "M3 12c4-6 11-6 15 0-4 6-11 6-15 0z M18 12l3-3v6z", "show": "M8 4h8v5a4 4 0 0 1-8 0z M12 13v4 M8 20h8",
	"staff": "M12 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8z M4 21c1-4 4-6 8-6s7 2 8 6", "marketing": "M3 10v4h4l8 4V6l-8 4z M18 9a4 4 0 0 1 0 6",
	"branches": "M4 10h16v10H4z M3 10l2-6h14l2 6", "bank": "M3 10l9-6 9 6 M5 10v8 M10 10v8 M14 10v8 M19 10v8 M3 20h18",
	"reports": "M4 20V4 M4 20h16 M8 16v-5 M12 16V8 M16 16v-3", "heat": "M12 3c1 4 6 6 6 11a6 6 0 0 1-12 0c0-3 2-4 2-7 2 1 3 3 3 5 1-2 2-5 1-9z",
	"goals": "M5 21V4 M5 4h12l-2 4 2 4H5",
}
var ui_style := "A"
var _st: Dictionary = UI_STYLES["A"]
var C_PANEL := Color("#16323f")
var C_PANEL2 := Color("#1f4656")
var C_ACCENT := Color("#f5a524")
var C_GOOD := Color("#7ee08a")
var C_BAD := Color("#ff7a6b")
var C_TEXT := Color("#f2f7f8")
var C_MUTED := Color("#a9c6cf")
var C_DIM := Color("#7f9ba5")
var C_GOLD := Color("#ffd45c")
var C_PINK := Color("#ff9fc4")
## Build menu: things that only go in the back room.
var C_BACKROOM := Color("#ff9440")
var _root: Control
var _top_panel: PanelContainer
var _nav: Control
var _drawer_tab := 0
## The menu buttons by panel id, and style C's tabs, for the First steps highlight.
var _nav_buttons := {}
var _nav_tabs: Array[Button] = []
var _step_hint: Panel  # the glowing outline on the button the next first step needs
var _step_panel := ""  # the panel that step uses ("" for none)
var _icon_cache := {}

var world: Node

var _money: Label
## Under the money: this month's estimated result after the month-end bills.
var _month_est: Label
var _month_so_far: Label
var _date: Label
var _day_bar: ProgressBar
var _rep: Label
## Storage-list filters (Fish panel and a selected tank share them).
var _flt := {"species": "", "variety": "", "stars": 0, "sex": "", "age": "", "sort": ""}
var _show_btn: Button  # top bar: countdown to the next fish show
var _speed_buttons: Array[Button] = []
var _walls_btn: Button
var _labels_btn: Button
## Heatmap: the menu button, the panel that picks what it shows, and the counts over displays.
var _heat_btn: Button
var _heat_panel: PanelContainer
var _heat_box: VBoxContainer
var _heat_count: Label
var _heat_tags: Control
## Whether a tank's auto-stock variety list is unfolded (it's long, so it starts folded).
var _auto_open := false
var _side: PanelContainer  # the left-hand panel (build, order, fish, marketing, reports)
var _side_box: VBoxContainer
var _side_mode := ""
var _build_cat := "Tanks"
var _order_tab := "Supplies"
var _fish_tab := "Storage"
## Piles of identical fish the player has opened up to see one by one (by pile key).
var _open_piles := {}
## Holding / Order Tank panel: the tank picked in its "Send to" drop-down.
var _send_to: Node = null
## Reports > Popular fish: "month" or "all".
var _pop_scope := "month"
## Breeding tank panel: only list fish that can breed with the ones already in it.
var _breed_match := true
## Fish panel > Best fish filters.
var _best_species := ""
var _best_by_variety := false
var _best_adults := true
var _best_rank := ""  # "" ranks by quality; else a trait key (size, fins, colour)
var _best_sex := ""
var _show_common := true  # Underdog Entry challenge: list only common-variety fish for shows
var _notices_btn: Button
## Fish market picks per species: {"variety", "sex", "stars"}.
var _market := {}
var _modal: PanelContainer
var _sel_panel: PanelContainer
var _sel_box: VBoxContainer
var _status: Label
var _toasts: VBoxContainer
## "A shopper wants your 4★ fish" cards, top middle. Each: customer -> card.
var _asks: VBoxContainer
var _ask_cards := {}
## The speed to go back to once every request is answered (-1: we didn't pause).
var _ask_resume := -1
var _report: PanelContainer
var _start: Control
## Start screen: "free" or "challenge", and the three challenges dealt.
var _start_mode := "free"
var _start_body: VBoxContainer
var _start_center: Control
var _splash: Control  # the title art shown once when the game opens
var _splash_done := false
var _studio: StudioIntro  # the Fig Tree Games logo, shown once before the title art
var _studio_done := false


## Fig Tree Games intro, shown once before the title art, then the title art
## fades in from black. The fig floats up through a sunlit tank with bubbles, and the
## lettering fades in. The loading screen (boot_splash in project.godot) is the same teal.
class StudioIntro extends Control:
	const BG := Color8(251, 244, 232)  # the logo image's own background colour
	const DISC := Color8(242, 226, 200)
	const LEAF := Color8(143, 209, 106)
	const LENGTH := 3.8
	const FADE := 0.6  # the closing fade to black, at the end of LENGTH
	signal finished_intro
	var mark: Texture2D = preload("res://assets/branding/fig_mark.png")
	var words: Texture2D = preload("res://assets/branding/fig_words_top.png")
	var games: Texture2D = preload("res://assets/branding/fig_words_games.png")
	var t := 0.0
	var ending := false
	var s := 1.0          # logo pixels to screen pixels
	var o := Vector2.ZERO # where the logo's square sits on screen

	func _process(delta: float) -> void:
		t += delta
		if t >= LENGTH and not ending:
			ending = true
			finished_intro.emit()
			queue_free()
			return
		queue_redraw()

	## Jump to the closing fade (any key or click).
	func skip() -> void:
		t = maxf(t, LENGTH - FADE)

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			skip()
			accept_event()

	func _draw() -> void:
		var side := minf(size.x, size.y)
		s = side / 1024.0
		o = (size - Vector2(side, side)) / 2.0
		_water()
		var fade := (t - LENGTH + FADE) / FADE
		if fade > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, _k(fade)))

	func L(p: Vector2) -> Vector2:
		return o + p * s

	## The fig, turned about the bottom of the fig.
	func _mark(off: Vector2, rot: float, a: float) -> void:
		draw_set_transform(L(Vector2(512, 692)) + off, rot, Vector2(s, s))
		draw_texture(mark, Vector2(-192, -625), Color(1, 1, 1, a))
		draw_set_transform(Vector2.ZERO)

	func _line(tex: Texture2D, at: Vector2, col: Color, off := Vector2.ZERO) -> void:
		draw_set_transform(o + off, 0.0, Vector2(s, s))
		draw_texture(tex, at, col)
		draw_set_transform(Vector2.ZERO)

	static func _k(x: float) -> float:
		return clampf(x, 0.0, 1.0)

	static func _out_cubic(x: float) -> float:
		return 1.0 - pow(1.0 - _k(x), 3.0)

	func _water() -> void:
		var w := size.x
		var h := size.y
		var top := Color8(18, 96, 122)
		var deep := Color8(6, 28, 38)
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
			PackedColorArray([top, top, deep, deep]))
		# Sun rays swaying down from the surface.
		for i in 5:
			var x := w * (0.12 + 0.19 * i) + sin(t * 0.7 + i * 1.3) * 40.0
			var ray := Color(1, 1, 0.9, 0.07)
			draw_polygon(PackedVector2Array([Vector2(x - 30, 0), Vector2(x + 30, 0), Vector2(x + 190, h), Vector2(x + 60, h)]),
				PackedColorArray([ray, ray, Color(ray, 0.0), Color(ray, 0.0)]))
		# A soft glow where the logo's circle would be.
		var glow := _out_cubic(t / 1.4)
		draw_circle(L(Vector2(512, 430)), 330.0 * s, Color(DISC, 0.07 * glow), true, -1.0, true)
		draw_circle(L(Vector2(512, 430)), 250.0 * s, Color(DISC, 0.08 * glow), true, -1.0, true)
		# Bubbles rising.
		for i in 30:
			var spd := 70.0 + float((i * 37) % 60)
			var r := (3.0 + float((i * 13) % 8)) * s * 1.6
			var bx := fposmod(i * 0.618034, 1.0) * w + sin(t * 2.0 + i) * 8.0
			var by := h + 30.0 - fposmod(t * spd + i * 97.0, h + 60.0)
			draw_arc(Vector2(bx, by), r, 0.0, TAU, 20, Color(1, 1, 1, 0.35), 1.5, true)
			draw_circle(Vector2(bx - r * 0.35, by - r * 0.35), r * 0.25, Color(1, 1, 1, 0.5), true, -1.0, true)
		# The fig floats up and bobs.
		var rise := (1.0 - _out_cubic(t / 1.4)) * 520.0 * s
		var bob := sin(t * 2.3) * 7.0 * s
		_mark(Vector2(0, rise + bob), sin(t * 1.7) * 0.04, _k(t / 0.5))
		var a := _k((t - 1.1) / 0.5)
		var slide := Vector2(0, (1.0 - _out_cubic((t - 1.1) / 0.5)) * 24.0 * s)
		_line(words, Vector2(237, 752), Color(BG, a), slide)
		var a2 := _k((t - 1.4) / 0.5)
		_line(games, Vector2(347, 870), Color(LEAF, a2), Vector2(0, (1.0 - _out_cubic((t - 1.4) / 0.5)) * 24.0 * s))


var _dealt: Array = []
## Perks picked on the free-play start screen (see Challenges.PERKS).
var _perk_pick: Array = []
var _challenge_btn: Button
var _refresh_t := 0.0
var _edit_btn: Button
## Pop-ups that open by themselves (month report, show results) wait here while another
## pop-up is open, so they come one at a time.
var _popup_queue: Array = []
## "Paused" sign under the top bar while the game is paused.
var _paused_sign: PanelContainer
## The speed to go back to when the month-end report is closed.
var _speed_before_report := 1
var _top_h: HBoxContainer
var _title: Label
var _steps: PanelContainer
## Bottom left: things that need doing now (empty tanks, wanted fish, new varieties).
var _alerts: PanelContainer
var _alerts_box: VBoxContainer
var _alert_i := 0
var _steps_box: VBoxContainer

## The "First steps" checklist for a new shop: [id, text, reward]. Each pays out once.
const FIRST_STEPS := [
	["keeper", "Hire a Fish Keeper (Staff) so your breeding tank stays clean", 250],
	["bred_on_show", "Put a fish you bred into a display tank (Fish, then click its picture)", 250],
	["goldfish", "Breed a pair of goldfish: build a gold Star Breeding Tank ($200) and move a ♂ and a ♀ in", 250],
	["second_tank", "Build a second display tank in the showroom", 250],
]


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root = root
	_load_style()
	root.theme = _theme()
	add_child(root)
	_heat_tags = Control.new()  # first, so every panel covers them
	_heat_tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_heat_tags.visible = false
	root.add_child(_heat_tags)
	_top_bar(root)
	_build_nav()
	_side = _panel(root, Control.PRESET_LEFT_WIDE)
	_side.offset_top = 64
	_side.offset_bottom = -78
	_side.offset_left = 12
	_side.custom_minimum_size.x = 380
	_side_box = _scroll_box(_side)
	_side.visible = false
	_sel_panel = _panel(root, Control.PRESET_RIGHT_WIDE)
	_sel_panel.offset_top = 64
	_sel_panel.offset_bottom = -78
	_sel_panel.offset_right = -12
	_sel_panel.offset_left = -372
	_sel_box = _scroll_box(_sel_panel)
	_sel_panel.visible = false
	_heat_ui(root)
	_status = Label.new()
	_status.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_status.offset_top = -112
	_status.offset_bottom = -84
	_status.offset_left = -400
	_status.offset_right = 400
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_color_override("font_outline_color", Color.BLACK)
	_status.add_theme_constant_override("outline_size", 6)
	root.add_child(_status)
	_toasts = VBoxContainer.new()
	# Pop-up notices stack down the right side, under the top bar (see _place_toasts).
	_toasts.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_toasts.offset_top = 70
	_toasts.offset_left = -372
	_toasts.offset_right = -12
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	root.add_child(_toasts)
	_asks = VBoxContainer.new()
	_asks.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_asks.offset_top = 124  # under the PAUSED banner
	_asks.offset_left = -250
	_asks.offset_right = 250
	_asks.add_theme_constant_override("separation", 6)
	root.add_child(_asks)
	Game.sale_asked.connect(_on_sale_asked)
	Game.sale_ask_done.connect(_on_sale_ask_done)
	Game.show_fry_offer.connect(_on_show_fry_offer)
	_report = _panel(root, Control.PRESET_CENTER)
	_report.custom_minimum_size = Vector2(460, 0)
	_report.visible = false
	_modal = _panel(root, Control.PRESET_CENTER)
	_modal.custom_minimum_size = Vector2(560, 0)
	_modal.visible = false
	Game.show_result.connect(func(r):
		_auto_pop(_show_show_result.bind(r))
		_auto_pop(_next_show_popup))
	Game.goals_changed.connect(_on_goals_changed)
	# The next-show pop-up goes once a fish is entered (from the Show panel, say).
	Game.fish_changed.connect(func():
		if _modal.visible and _modal.has_node("NextShow") and not Game.show_entry.is_empty():
			_modal.visible = false)
	Game.challenge_over.connect(func(won): _auto_pop(_challenge_popup.bind(won)))
	Game.money_changed.connect(_update_top)
	Game.speed_changed.connect(_update_top)
	Game.day_passed.connect(_update_top)
	Game.notify.connect(toast)
	Game.notify.connect(func(_t):
		if _side.visible and _side_mode == "notices":
			Game.unread_notices = 0
			_refresh_side.call_deferred()
		else:
			_update_notices_btn.call_deferred())
	Game.month_ended.connect(func(r): _auto_pop(_show_report.bind(r)))
	Game.stock_changed.connect(_refresh_side)
	Game.fish_changed.connect(_refresh_side)
	Game.fish_changed.connect(_refresh_selection)
	Game.staff_changed.connect(_refresh_side)
	Game.loans_changed.connect(_refresh_side)
	Game.plots_changed.connect(_refresh_side)
	Game.money_changed.connect(_on_money_for_bank)
	Game.started.connect(func():
		_start.visible = false
		_update_alerts.call_deferred())
	_steps_panel(root)
	_alerts_panel(root)
	_paused_sign = _panel(root, Control.PRESET_CENTER_TOP)
	_paused_sign.offset_top = 64
	_paused_sign.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_paused_sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ps := Label.new()
	ps.text = "❚❚  PAUSED  ·  Space or ▶ to carry on"
	ps.add_theme_color_override("font_color", C_ACCENT)
	ps.add_theme_font_size_override("font_size", 18)
	_paused_sign.add_child(ps)
	_paused_sign.visible = false
	_start_screen(root)
	_start.visible = Game.start_choice == ""
	if Game.retry_challenge != "" and Game.start_choice == "":
		var id := Game.retry_challenge
		Game.retry_challenge = ""
		Game.choose_challenge.call_deferred(id)
	world.tool.selection_changed.connect(func(_o): _refresh_selection())
	world.tool.mode_changed.connect(_on_tool_mode)
	_layout_style()
	_update_top()
	# From here on closing the window comes to _notification. Test runs just close.
	get_tree().auto_accept_quit = Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--screenshot"))


func _process(delta: float) -> void:
	if _heat_tags.visible:
		_place_heat_tags()
	_update_step_hint()
	Game.hold = _start.visible or (_modal.visible and _modal.has_node("GameMenu"))
	_paused_sign.visible = Game.speed == 0 and not _start.visible and not Game.autoplay
	_day_bar.value = Game.day_fraction() * 100.0
	# A rebuild held back while a dropdown was open: do it once it's closed.
	if _side_dirty and not _popup_open(_side_box):
		_refresh_side()
	if _sel_dirty and not _popup_open(_sel_box):
		_refresh_selection()
	_refresh_t -= delta
	if _refresh_t <= 0.0:
		_refresh_t = 0.5
		_rep.set_meta("full", "Reputation %d%%" % int(Game.reputation))
		_rep.set_meta("short", "Rep %d%%" % int(Game.reputation))
		_update_month_est()
		_update_show_btn()
		_update_challenge_btn()
		_update_steps()
		if _heat_panel.visible:
			_update_heat()
		if not _popup_queue.is_empty() and not _modal.visible and not _report.visible:
			(_popup_queue.pop_front() as Callable).call()
		if _side_mode == "staff" and _side.visible:
			for n in world.staff_nodes():
				var l := _side_box.find_child("Task%d" % int(n.info["id"]), true, false) as Label
				if l != null:
					l.text = n.task_text()
		if _sel_panel.visible:
			var info := _sel_box.get_node_or_null("Info") as Label
			var sel: Node = world.tool.selected
			if info != null and sel != null and is_instance_valid(sel):
				info.text = sel.info_text()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if _start.visible:
		if is_instance_valid(_studio):
			_studio.skip()
		elif _splash != null:
			_end_title_art()
		elif (event as InputEventKey).physical_keycode == KEY_ESCAPE:
			_modal.visible = false  # Settings or Controls
		get_viewport().set_input_as_handled()
		return
	match (event as InputEventKey).physical_keycode:
		KEY_SPACE:
			Game.set_speed(1 if Game.speed == 0 else 0)
		KEY_1:
			Game.set_speed(1)
		KEY_2:
			Game.set_speed(2)
		KEY_3:
			Game.set_speed(3)
		KEY_M:
			world.tool.toggle_edit()
		KEY_B:
			_open("build")
		KEY_O:
			_open("order")
		KEY_F:
			_open("fish")
		KEY_H:
			_open("staff")
		KEY_G:
			_open("goals")
		KEY_V:
			_toggle_walls()
		KEY_L:
			_toggle_labels()
		KEY_T:
			toggle_heat()
		KEY_F8:
			_copy_log()
		KEY_N:
			_open("notices")
		KEY_F5:
			world.save_game()
		KEY_F9:
			if SaveGame.exists(SaveGame.MANUAL):
				world.load_game()
		KEY_ESCAPE:
			if _modal.visible:
				_modal.visible = false
			elif _report.visible:
				_report.visible = false
			elif not world.tool.is_busy():
				_side.visible = false
				_side_mode = ""
				_update_alerts()


# --- Top bar and toolbar -----------------------------------------------------------------

func _on_tool_mode() -> void:
	_status.text = world.tool.status_text()
	_place_toasts()
	if _edit_btn != null:
		_edit_btn.set_pressed_no_signal(world.tool.edit_mode)
	if world.tool.edit_mode:
		_sel_panel.visible = false


## Close every open window (side panel, pop-up, report). Called when the player clicks empty
## ground. Returns true if anything was open.
func close_windows() -> bool:
	if _start.visible:
		return false
	var any := _side.visible or _modal.visible or _report.visible
	_modal.visible = false
	_report.visible = false
	_side.visible = false
	_side_mode = ""
	if any:
		_update_alerts()
	return any


## Move new-variety fish into showroom display tanks with room, a tank already showing the
## same species first.
func _put_out_finds(finds: Array) -> void:
	var tanks: Array = world.objects().filter(func(o): return o is Tank and o.room() == "show" and not o.is_breeding() \
		and not o.is_holding() and not o.in_hall() and o.issue != "sick" and o.issue != "cracked")
	var moved := 0
	for f in finds:
		var best: Node = null
		for t in tanks:
			if t.fish.size() >= t.capacity():
				continue
			var same: bool = t.fish.any(func(g): return g["species"] == f["species"])
			if best == null or (same and not best.fish.any(func(g): return g["species"] == f["species"])):
				best = t
		if best != null:
			moved += _move_to_tank([f], best)
	toast("Put %d new-variety fish out in the showroom" % moved if moved > 0 else "No room in the showroom tanks: build another display tank")
	_update_alerts()


func _auto_pop(show: Callable) -> void:
	if _modal.visible or _report.visible:
		_popup_queue.append(show)
	else:
		show.call()


# --- Alerts -------------------------------------------------------------------------------

func _alerts_panel(root: Control) -> void:
	_alerts = _panel(root, Control.PRESET_BOTTOM_LEFT)
	_alerts.offset_left = 12
	_alerts.offset_bottom = -90
	_alerts.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_alerts.custom_minimum_size.x = 320
	_alerts_box = VBoxContainer.new()
	_alerts_box.add_theme_constant_override("separation", 4)
	_alerts.add_child(_alerts_box)
	_alerts.visible = false
	Game.day_passed.connect(_update_alerts)
	Game.day_passed.connect(_on_goals_changed)
	Game.fish_changed.connect(_update_alerts)
	Game.orders_changed.connect(_update_alerts)
	Game.issues_changed.connect(_update_alerts)
	Game.branches_changed.connect(_on_branches_changed)
	_update_alerts.call_deferred()


func _update_alerts() -> void:
	if _alerts == null:
		return
	_clear(_alerts_box)
	var any := false
	var empty: Array = world.empty_show_tanks()
	if not empty.is_empty():
		any = true
		var l := _alert_line("⚠ %d showroom tank%s with nothing for sale" % [empty.size(), "" if empty.size() == 1 else "s"], C_BAD)
		var coming := Game.fish_on_order()
		if coming > 0:
			_alert_line("%d fish arriving tomorrow" % coming, C_GOOD)
		var kept := 0
		for t in world.order_tanks():
			kept += t.fish.filter(func(f): return FishData.is_adult(f) and Data.for_sale(f)).size()
		if kept > 0:
			_alert_line("%d fish waiting in the Keep Tank: move %s to a showroom tank to sell %s" % [kept,
				"it" if kept == 1 else "them", "it" if kept == 1 else "them"], C_ACCENT)
		var h := HBoxContainer.new()
		_alerts_box.add_child(h)
		_button(h, "Fill all", func():
			var n: int = world.fill_all_showroom()
			if n > 0:
				toast("Put %d fish in the showroom tanks" % n)
			else:
				var why: Array = world.fill_blockers()
				if int(why[0]) > 0:
					toast("%d fish of a new variety %s held back for up to %d days so you can decide first. Open the tank and use Put in all matching to put %s out now." % [
						why[0], "is" if int(why[0]) == 1 else "are", world.NEW_FIND_DAYS, "it" if int(why[0]) == 1 else "them"])
				elif int(why[1]) > 0:
					toast("Grown fish are waiting, but none match these tanks' auto-stock settings. Open a tank to change them.")
				else:
					toast("No grown fish waiting in the back to put out")
			_update_alerts())
		_button(h, "Show me", func():
			var list: Array = world.empty_show_tanks()
			if list.is_empty():
				return
			_alert_i = (_alert_i + 1) % list.size()
			world.rig.look_at_point(list[_alert_i].global_position)
			world.tool.select(list[_alert_i]))
		l.tooltip_text = "Fill all puts grown fish from storage and the holding tanks into every showroom tank."
	var sick: Array = world.issue_tanks()
	if not sick.is_empty():
		any = true
		var kinds := {}
		for t in sick:
			kinds[Data.ISSUES[t.issue]["name"]] = int(kinds.get(Data.ISSUES[t.issue]["name"], 0)) + 1
		var l2 := _alert_line("✚ Problems: " + ", ".join(PackedStringArray(kinds.keys().map(func(k): return "%s x%d" % [k, kinds[k]]))), C_PINK)
		l2.tooltip_text = "A Vet treats sick fish; a Handyman fixes bad water and cracked tanks. Or call one out from the tank."
		_button(_alerts_box, "Show me", func():
			var list: Array = world.issue_tanks()
			if list.is_empty():
				return
			_alert_i = (_alert_i + 1) % list.size()
			world.rig.look_at_point(list[_alert_i].global_position)
			world.tool.select(list[_alert_i]))
	var missed: Dictionary = Game.stats.get("missed_species", {})
	if not missed.is_empty() and empty.is_empty():
		var waiting := 0
		for f in Game.fish_storage:
			if FishData.is_adult(f) and Data.for_sale(f) and not f.get("new_find", false):
				waiting += 1
		for h in world.open_holding_tanks():
			waiting += h.fish.filter(func(f): return FishData.is_adult(f) and Data.for_sale(f)).size()
		var room := 0
		for o in world.objects():
			if o is Tank and o.room() == "show" and o.def["kind"] == "tank" and not o.is_showfish():
				room += o.capacity() - o.fish.size()
		if waiting > 0 and room > 0:
			any = true
			_alert_line("⚠ %d grown fish waiting in the back while customers leave empty-handed" % waiting, C_BAD)
			_button(_alerts_box, "Stock the showroom tanks", func():
				var n: int = world.fill_all_showroom()
				toast("Put %d fish in the showroom tanks" % n if n > 0 else "No room in the showroom tanks")
				_update_alerts())
	if not missed.is_empty():
		any = true
		var keys := missed.keys()
		keys.sort_custom(func(a, b): return missed[a] > missed[b])
		var mw: Dictionary = Game.stats.get("missed_wants", {})
		if not mw.is_empty():
			var wk := mw.keys()
			wk.sort_custom(func(a, b): return mw[a] > mw[b])
			_alert_line("Wanted this month: " + ", ".join(PackedStringArray(wk.slice(0, 3).map(func(k): return "%s x%d" % [k, mw[k]]))), C_ACCENT)
		else:
			_alert_line("Wanted this month: " + ", ".join(PackedStringArray(keys.slice(0, 3).map(func(k): return "%s x%d" % [Data.SPECIES[k]["name"], missed[k]]))), C_ACCENT)
	for o in world.objects():
		if o is Tank and o.is_breeding() and not o.fish.is_empty() and o.dirt >= Data.BREED_DIRT_LIMIT - 20.0:
			any = true
			var stopped: bool = o.dirt > Data.BREED_DIRT_LIMIT
			var bl := _alert_line(("♥ %s: breeding has STOPPED, the water's too dirty (%d%%)" if stopped else
				"♥ %s is %d%% dirty: breeding stops at " + str(int(Data.BREED_DIRT_LIMIT)) + "%%") % [_tank_name(o), int(o.dirt)],
				C_BAD if stopped else C_ACCENT)
			bl.tooltip_text = "A Fish Keeper (Staff) cleans tanks, dirtiest breeding tanks first."
	if Game.staff_count("keeper") == 0 and Game.max_staff() != 0:
		var grubby: Array = world.objects().filter(func(o): return o is Tank and not o.fish.is_empty() and not o.in_hall() and o.dirt >= 25.0)
		if not grubby.is_empty():
			any = true
			_alert_line("≈ %d tank%s getting dirty: hire a Fish Keeper (Staff), or click a tank and clean it yourself" % [grubby.size(), "" if grubby.size() == 1 else "s"], C_ACCENT)
	var show_left: int = Game.next_show_day() - Game.abs_day
	if Game.show_entry.is_empty() and show_left <= 3:
		any = true
		var when := "today" if show_left <= 0 else ("tomorrow" if show_left == 1 else "in %d days" % show_left)
		var pick := Game.show_pick()
		var what := "nothing in storage can enter (Show)"
		if not pick.is_empty():
			what = ("auto-enter will send %s" % Data.fish_label(pick)) if Game.auto_enter_shows else "enter a fish (Show)"
		_alert_line("♛ Show %s, no entry: %s" % [when, what], C_BAD if pick.is_empty() or not Game.auto_enter_shows else C_ACCENT)
	var finds: Array = Game.fish_storage.filter(func(f): return f.get("new_find", false))
	for h in world.open_holding_tanks():
		finds.append_array(h.fish.filter(func(f): return f.get("new_find", false)))
	if not finds.is_empty():
		any = true
		_alert_line("✦ %d new-variety fish waiting in the back (tanks set to auto-stock take them after %d days)" % [finds.size(), world.NEW_FIND_DAYS], C_GOOD)
		_button(_alerts_box, "Put them out in the showroom now", _put_out_finds.bind(finds))
	_alerts.visible = any and not _side.visible and not _start.visible
	# Pin the bottom edge just above the toolbar and let the box grow upwards.
	_alerts.offset_top = _alerts.offset_bottom
	_alerts.reset_size()
	_alerts.offset_top = _alerts.offset_bottom - _alerts.get_combined_minimum_size().y


func _alert_line(text: String, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 300
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", color)
	_alerts_box.add_child(l)
	return l


# --- First steps checklist ----------------------------------------------------------------

func _steps_panel(root: Control) -> void:
	_steps = _panel(root, Control.PRESET_TOP_LEFT)
	_steps.offset_left = 12
	_steps.offset_top = 70
	_steps.custom_minimum_size = Vector2(330, 0)
	_steps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_steps_box = VBoxContainer.new()
	_steps_box.add_theme_constant_override("separation", 4)
	_steps.add_child(_steps_box)
	_steps.visible = false


func _step_done(id: String) -> bool:
	var shows: Array = world.objects().filter(func(o): return o is Tank and o.room() == "show" and not o.is_breeding())
	match id:
		"keeper":
			return Game.staff_count("keeper") > 0
		"bred_on_show":
			for t in shows:
				for f in t.fish:
					if f.get("bred", false):
						return true
		"goldfish":
			for o in world.objects():
				if o is Tank and o.is_breeding():
					var p: Dictionary = o.breeding_plan()
					if p["ok"] and p["species"] == "goldfish":
						return true
		"second_tank":
			return shows.size() >= 2
	return false


func _update_steps() -> void:
	# First steps still count (and pay) in a challenge; the box shows the challenge instead.
	for s in FIRST_STEPS:
		if not Game.first_steps.has(s[0]) and _step_done(s[0]):
			Game.finish_step(s[0], s[1].get_slice(" (", 0).get_slice(":", 0), int(s[2]))
			if Game.first_steps.size() >= FIRST_STEPS.size() and Game.challenge_def().is_empty():
				toast("All first steps done. Your shop is up and running!")
	if not Game.challenge_def().is_empty():
		_update_challenge_box()
		return
	if Game.first_steps.size() >= FIRST_STEPS.size():
		_steps.visible = false
		return
	_steps.visible = Game.first_steps.size() < FIRST_STEPS.size() and not _side.visible and not _start.visible
	if not _steps.visible:
		return
	_step_panel = _next_step_panel()
	var key := str(Game.first_steps) + str(Game.steps_minimized) + _goldfish_hint()
	if _steps.get_meta("key", "") == key:
		return
	_steps.set_meta("key", key)
	_clear(_steps_box)
	var head := HBoxContainer.new()
	_steps_box.add_child(head)
	var h := Label.new()
	h.text = "First steps" + ("  %d/%d" % [Game.first_steps.size(), FIRST_STEPS.size()] if Game.steps_minimized else "")
	h.add_theme_color_override("font_color", C_ACCENT)
	h.add_theme_font_size_override("font_size", 17)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(h)
	var fold := _button(head, "+" if Game.steps_minimized else "–", func():
		Game.steps_minimized = not Game.steps_minimized
		_update_steps())
	fold.tooltip_text = "Show the checklist" if Game.steps_minimized else "Minimize the checklist"
	fold.custom_minimum_size = Vector2(30, 26)
	_steps.custom_minimum_size.x = 0 if Game.steps_minimized else 330
	if Game.steps_minimized:
		_steps.reset_size()
		return
	for s in FIRST_STEPS:
		var done: bool = Game.first_steps.has(s[0])
		var l := Label.new()
		l.text = "%s %s%s  +$%d" % ["✔" if done else "☐", s[1], "" if done or s[0] != "goldfish" else _goldfish_hint(), s[2]]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 310
		l.add_theme_font_size_override("font_size", 13)
		if done:
			l.add_theme_color_override("font_color", Color(C_GOOD, 0.7))
		_steps_box.add_child(l)
	_steps.reset_size()


## The panel the next unfinished first step needs, or "". Putting a bred fish on show waits
## until there's a grown one to move.
func _next_step_panel() -> String:
	for s in FIRST_STEPS:
		if Game.first_steps.has(s[0]):
			continue
		match s[0]:
			"keeper":
				return "staff"
			"bred_on_show":
				var pools: Array = [Game.fish_storage]
				for o in world.objects():
					if o is Tank and o.room() != "show":
						pools.append(o.fish)
				for pool in pools:
					if pool.any(func(f): return f.get("bred", false) and FishData.is_adult(f)):
						return "fish"
			"goldfish":
				if _goldfish_hint().contains("(Order > Fish)"):
					return "order"
				return "fish" if world.objects().any(func(o): return o is Tank and o.is_star()) else "build"
			"second_tank":
				return "build"
	return ""


## A soft glowing outline on the menu button for the next first step. Only while the
## checklist is open: not with a side panel up, in a challenge or while placing something.
func _update_step_hint() -> void:
	var on: Button = null
	if _steps.visible and not _side.visible and not Game.steps_minimized and Game.challenge == "" and not world.tool.is_busy():
		on = _nav_buttons.get(_step_panel)
		if _step_panel != "" and on == null:  # style C: it's under another tab
			for gi in _nav_tabs.size():
				if NAV[gi][1].any(func(sp): return sp[0] == _step_panel):
					on = _nav_tabs[gi]
	if not is_instance_valid(_step_hint):
		if on == null:
			return
		_step_hint = Panel.new()
		_step_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_step_hint.set_anchors_preset(Control.PRESET_FULL_RECT)
		on.add_child(_step_hint)
	_step_hint.visible = on != null
	if on == null:
		return
	if _step_hint.get_parent() != on:
		_step_hint.reparent(on, false)
	if _step_hint.get_meta("style", "") != ui_style:
		_step_hint.set_meta("style", ui_style)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(C_ACCENT, 0.16)
		sb.border_color = C_ACCENT
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(20 if _st["nav"] == "rail" else int(_st["btn_radius"]))
		_step_hint.add_theme_stylebox_override("panel", sb)
	_step_hint.modulate.a = 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.0035)


## The top-left box in a challenge: its name, days left, each goal with a bar, and its rules.
func _update_challenge_box() -> void:
	var ch: Dictionary = Game.challenge_def()
	_steps.visible = not _side.visible and not _start.visible
	if not _steps.visible:
		return
	var vals: Array = ch["goals"].map(func(g): return int(Game.stat_value(g[0])))
	var key := "ch|%s|%s|%s|%d|%s|%d|%d|%d|%s" % [Game.challenge, Game.challenge_state, Game.challenge_fail, Game.challenge_days_left(),
		str(vals), int(Game.steps_minimized), int(Game.totals.get("rainbow_streak", 0)), int(Game.stats.get("unhappy", 0)), str(Game.stats.get("customers", 0))]
	if _steps.get_meta("key", "") == key:
		return
	_steps.set_meta("key", key)
	_clear(_steps_box)
	var head := HBoxContainer.new()
	_steps_box.add_child(head)
	var h := Label.new()
	h.text = "♛ Challenge: %s" % ch["name"]
	h.add_theme_color_override("font_color", C_ACCENT)
	h.add_theme_font_size_override("font_size", 17)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(h)
	var fold := _button(head, "+" if Game.steps_minimized else "–", func():
		Game.steps_minimized = not Game.steps_minimized
		_update_steps())
	fold.tooltip_text = "Show the challenge goals" if Game.steps_minimized else "Minimize"
	fold.custom_minimum_size = Vector2(30, 26)
	_steps.custom_minimum_size.x = 0 if Game.steps_minimized else 330
	if Game.steps_minimized:
		_steps.reset_size()
		return
	var state: String
	match Game.challenge_state:
		"won":
			state = "Complete! Unlocked: %s." % Challenges.reward_text(ch)
		"failed":
			state = ("Lost: %s." % Challenges.fail_text(Game.challenge_fail, ch).to_lower()) if Game.challenge_fail != "" else "Out of time."
		_:
			state = "%d of %d days left · reward: %s" % [Game.challenge_days_left(), int(ch["days"]), Challenges.reward_text(ch)]
	var sl := _small(_steps_box, state)
	sl.custom_minimum_size.x = 310
	if Game.challenge_state == "won":
		sl.add_theme_color_override("font_color", C_GOOD)
	elif Game.challenge_state == "failed":
		sl.add_theme_color_override("font_color", C_BAD)
	if ch.get("survive", false):
		var surv := _small(_steps_box, "☐ Last %s" % Challenges.days_text(int(ch["days"])))
		surv.custom_minimum_size.x = 310
	for g in ch["goals"]:
		_goal_bar(g, _steps_box)
		if g[0] == "rainbow_days" and Game.challenge_state == "active":
			var k: int = world.kinds_for_sale()
			var need := int(Game.rule("rainbow_kinds", 12))
			var rl := _small(_steps_box, "On sale now: %d kinds (%d needed)" % [k, need])
			rl.add_theme_color_override("font_color", C_GOOD if k >= need else C_ACCENT)
		if g[0] == "perfect_months" and Game.challenge_state == "active":
			var n := int(Game.stats.get("unhappy", 0))
			var pl := _small(_steps_box, "This month: %d disappointed (%d allowed), %d customers (%d needed)" % [n,
				Game.PERFECT_ALLOWANCE, int(Game.stats.get("customers", 0)), Game.PERFECT_CUSTOMERS])
			pl.add_theme_color_override("font_color", C_GOOD if n <= Game.PERFECT_ALLOWANCE else C_ACCENT)
	for r in Challenges.rules_text(ch):
		var rl2 := _small(_steps_box, "Rule: " + r)
		rl2.custom_minimum_size.x = 310
		rl2.add_theme_color_override("font_color", C_MUTED)
	_steps.reset_size()
	_steps.reset_size.call_deferred()  # again once the wrapped lines know their height


## Where your grown goldfish are, for the "breed a pair of goldfish" first step.
func _goldfish_hint() -> String:
	if Game.first_steps.has("goldfish"):
		return ""
	var where := {}
	var sexes := {}
	for f in Game.fish_storage:
		if f["species"] == "goldfish" and FishData.is_adult(f):
			where["storage (Fish > Storage)"] = true
			sexes[f.get("sex", "m")] = true
	for o in world.objects():
		if o is Tank:
			for f in o.fish:
				if f["species"] == "goldfish" and FishData.is_adult(f):
					where[o.display_name()] = true
					sexes[f.get("sex", "m")] = true
	if where.is_empty():
		return ". You have no grown goldfish now: buy a ♂ and a ♀ (Order > Fish)"
	var places := ", ".join(PackedStringArray(where.keys().slice(0, 3)))
	if sexes.size() < 2:
		return ". Your goldfish are all %s, in %s: buy a %s (Order > Fish)" % ["♂" if sexes.has("m") else "♀", places, "♀" if sexes.has("m") else "♂"]
	return ". Yours are in %s" % places


func _top_bar(root: Control) -> void:
	var bar := _panel(root, Control.PRESET_TOP_WIDE)
	_top_panel = bar
	bar.offset_left = 12
	bar.offset_right = -12
	bar.offset_top = 8
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	bar.add_child(h)
	_top_h = h
	get_viewport().size_changed.connect(_fit_top)
	get_viewport().size_changed.connect(func():
		for p in [_modal, _report]:
			if p.visible:
				_place_popup.call_deferred(p))
	var title := Label.new()
	_title = title
	title.text = "Fins and Fortune"
	title.add_theme_color_override("font_color", C_ACCENT)
	title.add_theme_font_size_override("font_size", 20)
	h.add_child(title)
	var moneybox := VBoxContainer.new()
	moneybox.add_theme_constant_override("separation", -4)
	_money = Label.new()
	_money.add_theme_font_size_override("font_size", 20)
	moneybox.add_child(_money)
	_month_est = Label.new()
	_month_est.add_theme_font_size_override("font_size", 12)
	_month_est.mouse_filter = Control.MOUSE_FILTER_PASS
	_month_so_far = _month_est.duplicate() as Label
	var estrow := HBoxContainer.new()
	estrow.add_theme_constant_override("separation", 10)
	estrow.add_child(_month_est)
	estrow.add_child(_month_so_far)
	moneybox.add_child(estrow)
	h.add_child(moneybox)
	var datebox := VBoxContainer.new()
	datebox.add_theme_constant_override("separation", 0)
	_date = Label.new()
	datebox.add_child(_date)
	_day_bar = ProgressBar.new()
	_day_bar.show_percentage = false
	_day_bar.custom_minimum_size = Vector2(180, 5)
	datebox.add_child(_day_bar)
	h.add_child(datebox)
	_rep = Label.new()
	_rep.mouse_filter = Control.MOUSE_FILTER_PASS
	_rep.tooltip_text = "Every customer who leaves happy pulls this up, every disappointed one pulls it down:
it settles at the share of customers who leave happy. New varieties and show wins lift it
for a while. More reputation brings more customers. A message explains big daily changes."
	h.add_child(_rep)
	_challenge_btn = _button(h, "", func(): _open("goals"))
	_challenge_btn.tooltip_text = "Your challenge. Click for progress."
	_show_btn = _button(h, "", func(): _open("show"))
	_show_btn.tooltip_text = "The next fish show. Click to enter a fish."
	_update_show_btn()
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(spacer)
	_notices_btn = _button(h, "Notices", func(): _open("notices"))
	_notices_btn.tooltip_text = "Every pop-up message, newest first [N]"
	_button(h, "Menu", _game_menu)
	_walls_btn = _button(h, "Walls: auto", _toggle_walls)
	_walls_btn.tooltip_text = "Lower the walls in the way of the camera, or all of them [V]"
	_labels_btn = _button(h, "Labels: on" if world.labels_on else "Labels: off", _toggle_labels)
	_labels_btn.tooltip_text = "Show or hide the tank numbers and signs, staff names and shopper icons [L]. Problem warnings always show."
	_labels_btn.custom_minimum_size.x = 110
	for i in 4:
		var b := _button(h, ["❚❚", "▶", "▶▶", "▶▶▶"][i], func(): Game.set_speed(i))
		b.toggle_mode = true
		b.custom_minimum_size.x = 52
		_speed_buttons.append(b)


# --- Interface styles and the main menu buttons -------------------------------------------

func _load_style() -> void:
	var id := String(Profile.data().get("ui_style", "A"))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ui="):
			id = a.substr(5)
	_set_style_vars(id)


func _set_style_vars(id: String) -> void:
	if not UI_STYLES.has(id):
		id = "A"
	ui_style = id
	_st = UI_STYLES[id]
	C_PANEL = Color(_st["panel"])
	C_PANEL2 = Color(_st["btn"])
	C_ACCENT = Color(_st["accent"])
	C_GOOD = Color(_st["good"])
	C_BAD = Color(_st["bad"])
	C_TEXT = Color(_st["text"])
	C_MUTED = Color(_st["muted"])
	C_DIM = Color(_st["dim"])
	C_GOLD = Color(_st["gold"])
	C_PINK = Color(_st["pink"])
	C_BACKROOM = Color(_st["backroom"])


## Switch the interface style (Menu > Interface style) and remember it on this computer.
func set_ui_style(id: String) -> void:
	Profile.data()["ui_style"] = id
	Profile.save_settings()
	_set_style_vars(id)
	_root.theme = _theme()
	_build_nav()
	_layout_style()
	_title.add_theme_color_override("font_color", C_ACCENT)
	(_paused_sign.get_child(0) as Label).add_theme_color_override("font_color", C_ACCENT)
	_steps.set_meta("key", "")
	if _start.visible:  # redraw the start screen in the new colours
		_start.queue_free()
		_start_screen(_root)
	_update_top()
	_update_show_btn()
	_update_alerts()
	_update_steps()
	_refresh_side()
	_refresh_selection()
	_fill_heat_panel()


## Make room for the menu buttons: panels start beside a left-hand rail or sidebar, and
## stop above a bottom bar.
func _layout_style() -> void:
	var nav := String(_st["nav"])
	var left := 12.0
	var bottom := 12.0
	match nav:
		"dock":
			bottom = 60.0
		"drawer":
			bottom = 66.0
		"rail":
			left = 74.0
		"sidebar":
			left = 212.0
	_top_panel.offset_left = 212.0 if nav == "sidebar" else 12.0
	_side.offset_left = left
	_side.offset_bottom = -bottom
	_sel_panel.offset_bottom = -bottom
	_heat_panel.offset_bottom = -bottom
	_alerts.offset_left = left
	_alerts.offset_bottom = -(bottom + 8.0)
	_steps.offset_left = left
	_status.offset_top = -(bottom + 34.0)
	_status.offset_bottom = -(bottom + 6.0)
	_fit_top()


func _build_nav() -> void:
	if _nav != null:
		_nav.queue_free()
	_edit_btn = null
	_heat_btn = null
	_nav_buttons = {}
	_nav_tabs = []
	_step_hint = null  # it goes with the old buttons
	match String(_st["nav"]):
		"rail":
			_nav_rail()
		"drawer":
			_nav_drawer()
		"sidebar":
			_nav_sidebar()
		_:
			_nav_dock()
	if _edit_btn != null and world != null:
		_edit_btn.set_pressed_no_signal(world.tool.edit_mode)
	if _heat_btn != null and world != null:
		_heat_btn.set_pressed_no_signal(world.heatmap.visible)


## A white line icon for a menu button (the button's theme colours tint it).
func _nav_icon(id: String, px: int = 18) -> Texture2D:
	var key := "%s|%d" % [id, px]
	if _icon_cache.has(key):
		return _icon_cache[key]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="%s"/></svg>' % NAV_ICONS[id]
	var img := Image.new()
	if img.load_svg_from_string(svg, px / 24.0) != OK:
		return null
	var tex := ImageTexture.create_from_image(img)
	_icon_cache[key] = tex
	return tex


func _nav_button(parent: Control, spec: Array, with_text: bool) -> Button:
	var id: String = spec[0]
	var act := _open.bind(id)
	if id == "edit":
		act = func(): world.tool.toggle_edit()
	elif id == "heat":
		act = toggle_heat
	var b := _button(parent, spec[1] if with_text else "", act)
	b.icon = _nav_icon(id)
	_nav_buttons[id] = b
	b.tooltip_text = String(spec[1]) + (" [%s]" % spec[2] if spec[2] != "" else "")
	if id == "edit":
		b.toggle_mode = true
		b.tooltip_text = "Edit mode: click things to pick them up and move them [M]"
		_edit_btn = b
	elif id == "heat":
		b.toggle_mode = true
		b.tooltip_text = "Heatmap: see where customers spend their time [T]"
		_heat_btn = b
	return b


## Buttons with no face until you point at them (dock, rail and sidebar).
func _flat(b: Button, radius: int) -> void:
	var base := StyleBoxFlat.new()
	base.bg_color = Color(0, 0, 0, 0)
	base.set_corner_radius_all(radius)
	base.content_margin_left = 8
	base.content_margin_right = 8
	base.content_margin_top = 4
	base.content_margin_bottom = 4
	var hover := base.duplicate() as StyleBoxFlat
	hover.bg_color = Color(_st["hover"])
	var down := base.duplicate() as StyleBoxFlat
	down.bg_color = Color(_st["press"])
	b.add_theme_stylebox_override("normal", base)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", down)
	b.add_theme_stylebox_override("hover_pressed", down)


func _nav_panel(preset: int, margin: int) -> PanelContainer:
	var bar := _panel(_root, preset)
	var sb := (_root.theme.get_stylebox("panel", "PanelContainer") as StyleBoxFlat).duplicate() as StyleBoxFlat
	sb.set_content_margin_all(margin)
	bar.add_theme_stylebox_override("panel", sb)
	_nav = bar
	return bar


## Style A: one thin bar along the bottom, the buttons in four groups.
func _nav_dock() -> void:
	var bar := _nav_panel(Control.PRESET_CENTER_BOTTOM, 4)
	bar.offset_top = -8
	bar.offset_bottom = -8
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 2)
	bar.add_child(h)
	for gi in NAV.size():
		if gi > 0:
			h.add_child(VSeparator.new())
		for spec in NAV[gi][1]:
			var b := _nav_button(h, spec, true)
			b.add_theme_font_size_override("font_size", 14)
			b.custom_minimum_size.y = 36
			_flat(b, int(_st["btn_radius"]))


## Style B: round icon buttons down the left (names show when you point at them).
func _nav_rail() -> void:
	var bar := _nav_panel(Control.PRESET_CENTER_LEFT, 6)
	bar.offset_left = 12
	bar.offset_top = 14  # a little low, clear of the top bar in a small window
	bar.offset_bottom = 14
	bar.grow_vertical = Control.GROW_DIRECTION_BOTH
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	bar.add_child(v)
	for gi in NAV.size():
		if gi > 0:
			v.add_child(HSeparator.new())
		for spec in NAV[gi][1]:
			var b := _nav_button(v, spec, false)
			b.custom_minimum_size = Vector2(40, 40)
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_flat(b, 20)


## Style C: four tabs along the bottom; the open tab's buttons sit beside them.
func _nav_drawer() -> void:
	var bar := _nav_panel(Control.PRESET_CENTER_BOTTOM, 6)
	bar.offset_top = -8
	bar.offset_bottom = -8
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	bar.add_child(h)
	for gi in NAV.size():
		var tb := _button(h, NAV[gi][0], func():
			_drawer_tab = gi
			_build_nav())
		_nav_tabs.append(tb)
		tb.toggle_mode = true
		tb.set_pressed_no_signal(gi == _drawer_tab)
		tb.custom_minimum_size = Vector2(84, 40)
		tb.add_theme_font_size_override("font_size", 16)
		var shape := StyleBoxFlat.new()
		shape.bg_color = Color(_st["press"]) if gi == _drawer_tab else Color(_st["bar_bg"])
		shape.set_corner_radius_all(8)
		shape.content_margin_left = 12
		shape.content_margin_right = 12
		for st in ["normal", "hover", "pressed", "hover_pressed"]:
			tb.add_theme_stylebox_override(st, shape)
	var sep := VSeparator.new()
	sep.custom_minimum_size.x = 12
	h.add_child(sep)
	for spec in NAV[_drawer_tab][1]:
		var b := _nav_button(h, spec, true)
		b.custom_minimum_size = Vector2(112, 40)


## Style D: a full-height list down the left, in groups, with shortcut keys.
func _nav_sidebar() -> void:
	var bar := _nav_panel(Control.PRESET_LEFT_WIDE, 10)
	var sb := bar.get_theme_stylebox("panel") as StyleBoxFlat
	sb.set_corner_radius_all(0)
	sb.set_border_width_all(0)
	sb.border_width_right = 1
	sb.shadow_size = 0
	bar.custom_minimum_size.x = 200
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	bar.add_child(v)
	var name_l := Label.new()
	name_l.text = "Fins and Fortune"
	name_l.add_theme_color_override("font_color", C_ACCENT)
	name_l.add_theme_font_size_override("font_size", 15)
	v.add_child(name_l)
	for g in NAV:
		var head := Label.new()
		head.text = String(g[0]).to_upper()
		head.add_theme_font_size_override("font_size", 11)
		head.add_theme_color_override("font_color", C_DIM)
		v.add_child(head)
		for spec in g[1]:
			var b := _nav_button(v, spec, true)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.custom_minimum_size.y = 32
			_flat(b, int(_st["btn_radius"]))
			if spec[2] != "":
				var k := Label.new()
				k.text = spec[2]
				k.add_theme_font_size_override("font_size", 11)
				k.add_theme_color_override("font_color", C_DIM)
				k.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
				k.offset_left = -28
				k.offset_right = -8
				k.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				k.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				k.mouse_filter = Control.MOUSE_FILTER_IGNORE
				b.add_child(k)


func _update_top() -> void:
	_money.text = "$%s" % _commas(Game.money)
	_money.add_theme_color_override("font_color", C_GOOD if Game.money >= 0 else C_BAD)
	_update_month_est()
	_date.text = Game.date_text()
	_update_challenge_btn()
	for i in _speed_buttons.size():
		_speed_buttons[i].set_pressed_no_signal(i == Game.speed)
	if _side_mode == "build":
		_refresh_side()


## "Show in 5 days: Guppy Class", with whether a fish is entered. Turns orange in the last
## three days if nothing is entered yet.
func _update_show_btn() -> void:
	var left: int = Game.next_show_day() - Game.abs_day
	var when := "today" if left <= 0 else ("tomorrow" if left == 1 else "in %d days" % left)
	var grand := "★ Grand " if Game.is_grand() else ""
	var entered := not Game.show_entry.is_empty()
	_show_btn.set_meta("full", "%sShow %s: %s  %s" % [grand, when, Game.SHOW_CLASSES[Game.show_class()]["name"],
		"✔ entered" if entered else "· no entry"])
	_show_btn.set_meta("short", "%sShow %s %s" % ["★ " if Game.is_grand() else "", "today" if left <= 0 else "%dd" % left,
		"✔" if entered else "·"])
	_fit_top()
	var warn := not entered and left <= 3
	_show_btn.add_theme_color_override("font_color", C_BAD if warn else C_TEXT)


## Fit the top bar to the window: full wording if there's room, else short wording for the
## challenge and show buttons, then smaller gaps, then no title, then short wording for this
## month's figures and reputation, then the bare names of the Walls and Labels buttons and
## only the days left in a challenge, so the speed buttons never fall off the edge.
func _fit_top() -> void:
	if _top_h == null or _show_btn == null or _challenge_btn == null or _labels_btn == null:
		return
	var room: float = get_viewport().get_visible_rect().size.x - 24.0 - 24.0 - (200.0 if _st["nav"] == "sidebar" else 0.0)
	# Trying a wording below can stretch the row: lay it out again at the size it ends up with.
	_top_panel.queue_sort()
	_top_h.queue_sort()
	for step in 10:
		_title.visible = step < 3
		var gap: int = [18, 18, 12, 12, 12, 10, 10, 6, 6, 6][step]
		if _top_h.get_theme_constant("separation") != gap:
			_top_h.add_theme_constant_override("separation", gap)
		if _rep.has_meta("full"):
			_rep.text = _rep.get_meta("short" if step >= 5 else "full")
		_day_bar.custom_minimum_size.x = 180 if step < 6 else 110
		for b in _speed_buttons:
			b.custom_minimum_size.x = 52 if step < 6 else (44 if step < 7 else 36)
		if _month_est.has_meta("full"):
			_month_est.text = _month_est.get_meta("short" if step >= 4 else "full")
		for b in [_show_btn, _challenge_btn]:
			if b.has_meta("full"):
				b.text = b.get_meta("short" if step >= 1 else "full")
				b.tooltip_text = b.get_meta("full")
		if step >= 9 and _challenge_btn.has_meta("tiny"):
			_challenge_btn.text = _challenge_btn.get_meta("tiny")
		_month_so_far.visible = step < 9  # it's in the tooltip beside it too
		_walls_btn.text = "Walls" if step >= 8 else ("Walls: down" if world.walls_down else "Walls: auto")
		_labels_btn.text = "Labels" if step >= 8 else ("Labels: on" if world.labels_on else "Labels: off")
		_labels_btn.custom_minimum_size.x = 0 if step >= 8 else 110
		var need := 0.0
		var n := 0
		for c in _top_h.get_children():
			if c is Control and c.visible:
				need += (c as Control).get_combined_minimum_size().x
				n += 1
		need += float(gap) * maxi(n - 1, 0)
		if need <= room:
			return


func _update_challenge_btn() -> void:
	if _challenge_btn == null:
		return
	var ch: Dictionary = Game.challenge_def()
	_challenge_btn.visible = not ch.is_empty()
	if ch.is_empty():
		return
	_challenge_btn.set_meta("tiny", "♛ %dd" % Game.challenge_days_left() if Game.challenge_state == "active" else "♛")
	match Game.challenge_state:
		"won":
			_challenge_btn.set_meta("full", "♛ %s: won!" % ch["name"])
			_challenge_btn.set_meta("short", "♛ won!")
		"failed":
			_challenge_btn.set_meta("full", "%s: %s" % [ch["name"], "lost" if Game.challenge_fail != "" else "out of time"])
			_challenge_btn.set_meta("short", "♛ lost" if Game.challenge_fail != "" else "♛ time up")
		_:
			var prog := ""
			if not ch["goals"].is_empty():
				var g: Array = ch["goals"][0]
				var have := "–" if _no_month_yet(g) else _commas(int(minf(Game.stat_value(g[0]), float(g[1]))))
				prog = "%s/%s" % [have, _commas(int(g[1]))]
			_challenge_btn.set_meta("full", "♛ %s%s · %d days left" % [ch["name"], "  " + prog if prog != "" else "", Game.challenge_days_left()])
			_challenge_btn.set_meta("short", "♛ %s%dd left" % [prog + " · " if prog != "" else "", Game.challenge_days_left()])
	_fit_top()
	_challenge_btn.add_theme_color_override("font_color", C_ACCENT if Game.challenge_state != "failed" else C_BAD)


func _update_month_est() -> void:
	if _month_est == null:
		return
	var so_far: int = Game.month_so_far()
	var due: Dictionary = Game.bills_due()
	var bills := 0
	var lines: Array = []
	for k in due:
		if int(due[k]) > 0:
			bills += int(due[k])
			lines.append("  %s $%s" % [k, _commas(int(due[k]))])
	if Game.has_perk("tax_forecast"):
		var tax: int = Game.tax_so_far()
		if tax > 0:
			bills += tax
			lines.append("  tax (so far) $%s" % _commas(tax))
	var est := so_far - bills
	var est_text := "%s$%s" % ["+" if est >= 0 else "-", _commas(absi(est))]
	_month_est.set_meta("full", "This month after bills: " + est_text)
	_month_est.set_meta("short", "After bills: " + est_text)
	_month_est.add_theme_color_override("font_color", Color(C_GOOD if est >= 0 else C_BAD, 0.85))
	_month_so_far.text = "So far: %s$%s" % ["+" if so_far >= 0 else "-", _commas(absi(so_far))]
	_month_so_far.add_theme_color_override("font_color", Color(C_GOOD if so_far >= 0 else C_BAD, 0.85))
	_month_est.tooltip_text = "Estimated result for this month.\nSo far: %s$%s (sales and rewards minus what you've spent).\nStill to pay at month end:\n%s\nTax comes off any profit." % [
		"+" if so_far >= 0 else "-", _commas(absi(so_far)), "\n".join(lines) if not lines.is_empty() else "  nothing"]
	_month_so_far.tooltip_text = _month_est.tooltip_text
	_fit_top()


func _toggle_labels() -> void:
	world.set_labels(not world.labels_on)
	_fit_top()


func _toggle_walls() -> void:
	world.walls_down = not world.walls_down
	_fit_top()


# --- Heatmap ------------------------------------------------------------------------------

## What the heatmap can show: [view, button, hint].
const HEAT_VIEWS := [
	[Heatmap.ALL, "All time spent", "Bright floor is where customers spend the most time."],
	[Heatmap.BROWSE, "Browsing", "Where they stop to look. A dim display gets few visits."],
	[Heatmap.WALK, "Walking", "The routes they take. Bright lanes are your main aisles."],
	[Heatmap.WAIT, "Till queue", "Where they wait to pay. A long streak means a slow till."],
]


func _heat_ui(root: Control) -> void:
	_heat_panel = _panel(root, Control.PRESET_BOTTOM_RIGHT)
	_heat_panel.custom_minimum_size.x = 292
	_heat_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_heat_panel.offset_right = -12
	_heat_panel.offset_left = -304
	_heat_panel.visible = false
	_heat_box = VBoxContainer.new()
	_heat_box.add_theme_constant_override("separation", 8)
	_heat_panel.add_child(_heat_box)
	_fill_heat_panel()


func toggle_heat() -> void:
	var on: bool = not world.heatmap.visible
	world.heatmap.set_shown(on)
	_heat_panel.visible = on
	if _heat_btn != null:
		_heat_btn.set_pressed_no_signal(on)
	_update_heat()


func set_heat(view: int, last_month: bool) -> void:
	world.heatmap.show_view(view, last_month)
	_fill_heat_panel()
	_update_heat()


func _fill_heat_panel() -> void:
	_clear(_heat_box)
	var map: Heatmap = world.heatmap
	var head := HBoxContainer.new()
	_heat_box.add_child(head)
	_heading(head, "Customer heatmap", 16)
	(head.get_child(0) as Label).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_heat_count = Label.new()
	_heat_count.add_theme_font_size_override("font_size", 13)
	_heat_count.add_theme_color_override("font_color", C_MUTED)
	head.add_child(_heat_count)
	var months := GridContainer.new()
	months.columns = 2
	_heat_box.add_child(months)
	for last in [false, true]:
		_heat_choice(months, "Last month" if last else "This month", map.last_month == last, set_heat.bind(map.view, last))
	var views := GridContainer.new()
	views.columns = 2
	_heat_box.add_child(views)
	for v in HEAT_VIEWS:
		_heat_choice(views, v[1], map.view == v[0], set_heat.bind(v[0], map.last_month))
	var key := HBoxContainer.new()
	key.add_theme_constant_override("separation", 8)
	_heat_box.add_child(key)
	var quiet := Label.new()
	quiet.text = "Quiet"
	key.add_child(quiet)
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray(Heatmap.RAMP)
	ramp.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = ramp
	tex.height = 1
	var bar := TextureRect.new()
	bar.texture = tex
	bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bar.custom_minimum_size.y = 12
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	key.add_child(bar)
	var busy := Label.new()
	busy.text = "Busy"
	key.add_child(busy)
	for v in HEAT_VIEWS:
		if v[0] == map.view:
			_small(_heat_box, v[2])
	_update_heat()


func _heat_choice(parent: Control, text: String, on: bool, pick: Callable) -> void:
	var b := _button(parent, text, pick)
	b.toggle_mode = true
	b.set_pressed_no_signal(on)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 14)


## The customer count, and visits and sales over each display people can look at.
func _update_heat() -> void:
	var map: Heatmap = world.heatmap
	_heat_count.text = "%d customers" % int((Game.last_report if map.last_month else Game.stats).get("customers", 0))
	_heat_tags.visible = map.visible and not _start.visible and (map.view == Heatmap.ALL or map.view == Heatmap.BROWSE)
	if not _heat_tags.visible:
		return
	var shown: Array = world.objects().filter(func(o): return o.has_front() and o.def["kind"] != "counter" and o.room() in ["show", "hall"])
	while _heat_tags.get_child_count() < shown.size():
		_heat_tags.add_child(_heat_tag())
	for i in _heat_tags.get_child_count():
		var tag := _heat_tags.get_child(i) as PanelContainer
		tag.visible = i < shown.size()
		if not tag.visible:
			continue
		var o: Node3D = shown[i]
		tag.set_meta("at", o)
		var visits := int(o.traffic[2 if map.last_month else 0])
		var text := "%d visit%s" % [visits, "" if visits == 1 else "s"]
		if o is Shelf or (o.def["kind"] == "tank" and not o.is_showfish() and not o.in_hall()):
			text += " · %d sold" % int(o.traffic[3 if map.last_month else 1])
		(tag.get_child(0) as Label).text = text
	_place_heat_tags()


func _heat_tag() -> PanelContainer:
	var tag := PanelContainer.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill := StyleBoxFlat.new()
	pill.bg_color = Color(0.06, 0.08, 0.12, 0.88)
	pill.set_corner_radius_all(12)
	pill.content_margin_left = 9
	pill.content_margin_right = 9
	pill.content_margin_top = 2
	pill.content_margin_bottom = 2
	tag.add_theme_stylebox_override("panel", pill)
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color.WHITE)
	tag.add_child(l)
	return tag


## Keep the counts over their displays as the camera moves.
func _place_heat_tags() -> void:
	var cam: Camera3D = world.rig.camera
	for tag: PanelContainer in _heat_tags.get_children():
		var o: Variant = tag.get_meta("at")
		if not is_instance_valid(o) or not o.visible:
			tag.visible = false
			continue
		if not tag.visible:
			continue
		var top: Vector3 = o.global_position + Vector3.UP * (float(o.def.get("height", 1.5)) + 0.15)
		tag.reset_size()
		tag.modulate.a = 0.0 if cam.is_position_behind(top) else 1.0
		tag.position = cam.unproject_position(top) - Vector2(tag.size.x * 0.5, tag.size.y)


# --- Left panel -------------------------------------------------------------------------

func _open(mode: String) -> void:
	if _side.visible and _side_mode == mode:
		_side.visible = false
		_side_mode = ""
		_update_alerts()
		return
	_side_mode = mode
	# Style C: the bottom tabs follow to the panel's group (opened by a key, say).
	if _st["nav"] == "drawer":
		for gi in NAV.size():
			if NAV[gi][1].any(func(sp): return sp[0] == mode) and gi != _drawer_tab:
				_drawer_tab = gi
				_build_nav()
	_side.visible = true
	_side.move_to_front()
	for p in [_modal, _report]:
		if p.visible:
			_place_popup.call_deferred(p)
	_alerts.visible = false
	_steps.visible = false  # don't wait for the next refresh: it would cover the panel
	# A window you open goes on top: the monthly report steps aside (the game stays paused).
	_report.visible = false
	_refresh_side()


var _side_scroll_mode := ""


## True while a dropdown or colour picker in `box` is open. Rebuilding the panel then would
## close it under the mouse (notices often come with a fish or stock change), so the
## rebuild waits until it's closed (see _process).
func _popup_open(box: Control) -> bool:
	for b in box.find_children("*", "OptionButton", true, false):
		if (b as OptionButton).get_popup().visible:
			return true
	for b in box.find_children("*", "ColorPickerButton", true, false):
		if (b as ColorPickerButton).get_popup().visible:
			return true
	for b in box.find_children("*", "MenuButton", true, false):
		if (b as MenuButton).get_popup().visible:
			return true
	return false


var _side_dirty := false
var _sel_dirty := false


func _refresh_side() -> void:
	if not _side.visible:
		return
	if _popup_open(_side_box):
		_side_dirty = true
		return
	_side_dirty = false
	# Rebuilding the list mustn't jump it back to the top (buttons moving under the mouse).
	var scroll := _side_box.get_parent() as ScrollContainer
	var keep_at := scroll.scroll_vertical if _side_scroll_mode == _side_mode else 0
	_side_scroll_mode = _side_mode
	_clear(_side_box)
	_restore_scroll.call_deferred(scroll, keep_at)
	match _side_mode:
		"build":
			_build_panel()
		"order":
			_order_panel()
		"fish":
			_fish_panel()
		"staff":
			_staff_panel()
		"bank":
			_bank_panel()
		"expand":
			_expand_panel()
		"show":
			_show_panel()
		"goals":
			_goals_panel()
		"marketing":
			_marketing_panel()
		"log":
			_log_panel()
		"notices":
			_notices_panel()
		"reports":
			_reports_panel()
		"branches":
			_branches_panel()


func _build_panel() -> void:
	_heading(_side_box, "Build")
	if _build_cat == "Prizes":
		_small(_side_box, "Prizes for beating challenges: %d of %d unlocked. They stay unlocked in every game." % [
			Profile.unlocked_items().size(), Data.ITEMS.values().filter(func(d): return d.get("prize", false)).size()])
	var tabs := HFlowContainer.new()
	_side_box.add_child(tabs)
	for cat in Data.CATEGORIES:
		var b := _button(tabs, cat, func():
			_build_cat = cat
			_refresh_side())
		b.toggle_mode = true
		b.set_pressed_no_signal(cat == _build_cat)
	if _build_cat == "Decor":
		_room_style_ui()
	for id in Data.ITEMS:
		var def: Dictionary = Data.ITEMS[id]
		if def["cat"] != _build_cat:
			continue
		var row := HBoxContainer.new()
		_side_box.add_child(row)
		var locked: bool = def.get("prize", false) and not Profile.is_unlocked(id)
		var b := _button(row, "%s%s   $%d" % ["Locked: " if locked else "", def["name"], def["cost"]], func(): world.tool.start_place(id))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = locked or not Game.can_afford(int(def["cost"]))
		b.tooltip_text = _item_blurb(def)
		if Array(def["rooms"]) == ["back"]:
			# Back-room-only things in orange, so you know where they go.
			for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
				b.add_theme_color_override(st, C_BACKROOM)
			b.add_theme_color_override("font_disabled_color", C_BACKROOM.darkened(0.4))
		_small(_side_box, ("Win %s (Challenge) to unlock. " % Profile.unlocked_by(id) if locked else "") + _item_blurb(def))
	var key := _small(_side_box, "\nOrange names: back room only.")
	key.add_theme_color_override("font_color", C_BACKROOM)
	_small(_side_box, "Click to place, R to turn, right click to stop.\nClick anything you've built to move, turn or sell it.")


## Colour buttons from Data.PAINTS plus a Custom colour picker; `pick` gets an HTML colour,
## or "" from the `usual` button (left out when `usual` is "").
func _swatches(box: Control, current: String, pick: Callable, usual: String = "") -> void:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)
	box.add_child(flow)
	var cur := Color(current) if current != "" else Color(0, 0, 0, 0)
	for html in Data.PAINTS:
		var c := Color(html)
		var on := current != "" and c.is_equal_approx(cur)
		var b := Button.new()
		b.custom_minimum_size = Vector2(26, 26)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = "Paint it this colour" if not on else "The colour it is now"
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = c
			sb.set_corner_radius_all(5)
			sb.set_border_width_all(3 if on else (2 if st == "hover" else 1))
			sb.border_color = Color.WHITE if (on or st == "hover") else Color(0, 0, 0, 0.6)
			b.add_theme_stylebox_override(st, sb)
		b.pressed.connect(func(): pick.call(html))
		flow.add_child(b)
	var cl := Label.new()
	cl.text = "Custom:"
	flow.add_child(cl)
	var cp := ColorPickerButton.new()
	cp.edit_alpha = false
	cp.color = cur if current != "" else Color("#4da6ff")
	cp.custom_minimum_size = Vector2(56, 26)
	cp.focus_mode = Control.FOCUS_NONE
	cp.tooltip_text = "Mix any colour"
	cp.popup_closed.connect(func(): pick.call("#" + cp.color.to_html(false)))
	flow.add_child(cp)
	if usual != "":
		var ub := _button(flow, usual, func(): pick.call(""))
		ub.disabled = current == ""


## Build > Decor: each room's floor, wall finish and wall colour (all free).
func _room_style_ui() -> void:
	_heading(_side_box, "Room style (free)", 16)
	_small(_side_box, "Lay a new floor and repaint the walls of each room. It's free, so try things out.")
	var rooms: Array = [["show", "Showroom"], ["back", "Back room"]]
	if L.has_hall:
		rooms.append(["hall", "Hall of Fame"])
	for r in rooms:
		var room: String = r[0]
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 4)
		_side_box.add_child(card)
		var title := Label.new()
		title.text = r[1]
		title.add_theme_font_size_override("font_size", 15)
		card.add_child(title)
		for spec in [["floor_", Data.FLOORS, Building.floor_key(room), "Floor"], ["finish_", Data.WALL_FINISHES, Building.finish_key(room), "Walls"]]:
			var ob := _dropdown()
			ob.focus_mode = Control.FOCUS_NONE
			var keys: Array = (spec[1] as Dictionary).keys()
			for k in keys:
				ob.add_item("%s: %s" % [spec[3], spec[1][k]["name"]])
				if k == spec[2]:
					ob.select(ob.item_count - 1)
			var key: String = spec[0] + room
			ob.item_selected.connect(func(i):
				world.set_decor(key, keys[i])
				_refresh_side())
			card.add_child(ob)
		var wall_now := String(Game.decor.get("wall_" + room, ""))
		_swatches(card, wall_now, func(html):
			world.set_decor("wall_" + room, html)
			_refresh_side(), "Usual colour")
		var has_any: bool = Game.decor.has("floor_" + room) or Game.decor.has("finish_" + room) or Game.decor.has("wall_" + room)
		var rb := _button(card, "Put the %s back as it was" % r[1].to_lower(), func():
			for k in ["floor_", "finish_", "wall_"]:
				Game.decor.erase(k + room)
			world.set_decor("floor_" + room, "")
			_refresh_side())
		rb.disabled = not has_any
	_heading(_side_box, "Decorations", 16)


func _item_blurb(def: Dictionary) -> String:
	var rooms := " / ".join(PackedStringArray(def["rooms"].map(func(r): return L.room_name(r).capitalize() if r != "hall" else "Hall of Fame")))
	match def["kind"]:
		"tank" when def.get("showfish", false):
			return "Holds %d fish: your best show fish, one of each species, never for sale. A new fry with a show score to beat the rivals is offered a place. Better fish draw more customers (not from the back room). %s" % [def["capacity"], rooms]
		"tank" when def.has("discount"):
			return "Holds %d fish of %d★ or fewer, always %d%% off (on top of any sale). Base appeal %d. Costs $%d/month to run. %s" % [def["capacity"], int(def["max_stars"]), int(def["discount"]), int(def["appeal"]), int(def.get("upkeep", 0)), rooms]
		"tank":
			return "Holds %d fish. Base appeal %d. Costs $%d/month to run. %s" % [def["capacity"], int(def["appeal"]), int(def.get("upkeep", 0)), rooms]
		"breeding" when def.get("star", false):
			return "Breeds one ♂ and one ♀ of a species; fry go to the holding tank. Put a pair in yourself, or pick a breed and star rating and it fills itself with the best pair you own (a Fish Keeper can be assigned to tend it). %s only" % rooms
		"holding" when def.get("keep", false):
			return "Holds %d fish that nothing takes out until you move them: they grow, but don't breed or sell. Pick what it collects by itself: market deliveries, first fry of new varieties, new 4★ and 5★ fry, or nothing. %s only" % [def["capacity"], rooms]
		"breeding":
			return "Breeds a pair of fish into fry every %d days. %s only" % [int(def.get("breed_days", Data.BREED_DAYS)), rooms]
		"holding":
			return "Holds %d fish. Fish you buy from the market arrive here; nothing breeds in it. %s only" % [def["capacity"], rooms]
		"shelf":
			return "Sells one supply, holds %d. %s" % [def["capacity"], rooms]
		"counter":
			return "Customers pay here. %s" % rooms
		"trophies":
			return "Shows up to 9 of your fish show trophies; each adds prestige. %s only" % rooms
		"pool":
			return "Free. Your stored fish swim here so you can see how many there are; click it to move them into tanks. %s" % rooms
		"bowls":
			return "6 bowls for retired show winners: they never age or need care. %s only" % rooms
		"pedestal":
			return "A prize pedestal: +%d appeal nearby and +%d Hall of Fame prestige. %s" % [int(def["appeal"]), Data.PEDESTAL_PRESTIGE, rooms]
		_:
			if float(def.get("appeal", 0.0)) > 0.0:
				return "+%d appeal to tanks nearby. %s" % [int(def["appeal"]), rooms]
			return rooms


func _order_panel() -> void:
	_heading(_side_box, "Order")
	var tabs := HBoxContainer.new()
	_side_box.add_child(tabs)
	for tab in ["Supplies", "Fish"]:
		var b := _button(tabs, tab, func():
			_order_tab = tab
			_refresh_side())
		b.toggle_mode = true
		b.set_pressed_no_signal(tab == _order_tab)
	if _order_tab == "Supplies":
		_small(_side_box, "Boxes arrive in the back room tomorrow; your Stocker fills the shelves from there. Auto-buy reorders a product each morning when the stockroom runs low.")
		var gift_head := false
		var kit_head := false
		for id in Data.PRODUCTS:
			var p: Dictionary = Data.PRODUCTS[id]
			if p.get("gift", false) and not gift_head:
				gift_head = true
				_heading(_side_box, "Gifts and novelties", 16)
				_small(_side_box, "Extras for a bit more cash: a bigger mark-up than supplies. Put them on a shelf slot (or leave slots on Auto).")
			if p.get("kit", false) and not kit_head:
				kit_head = true
				_heading(_side_box, "Empty tanks and bowls", 16)
				var racks: int = world.objects().filter(func(o): return o is Shelf and o.is_rack()).size()
				_small(_side_box, "Sold only from a Tank Display Rack (Build > Shelves, $300): big sales, but each shopper takes one at most.%s" % ("" if racks > 0 else " You don't have a rack yet."))
			var box := _card(_side_box)
			var on_shelves := 0
			for o in world.objects():
				if o is Shelf:
					on_shelves += o.units_of(id)
			var l := Label.new()
			l.text = "%s  (sells $%d)\nStockroom %d · on shelves %d · coming %d" % [
				p["name"], p["price"], int(Game.stockroom.get(id, 0)), on_shelves, Game.units_ordered(id)]
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			box.add_child(l)
			var cost: int = int(p["cost"]) * int(p["box"])
			var b := _button(box, "Box of %d\n$%d" % [p["box"], cost], func(): Game.order_supplies(id))
			b.disabled = not Game.can_afford(cost)
			var auto := _dropdown()
			auto.tooltip_text = "Auto-buy: each morning, order boxes when the stockroom (plus what's coming) drops below this"
			var cur := int(Game.auto_restock.get(id, 0))
			var levels := [0, 10, 20, 40, 60]
			if not levels.has(cur):
				levels.append(cur)
				levels.sort()
			for lvl in levels:
				auto.add_item("Auto-buy off" if lvl == 0 else "Keep %d+" % lvl)
				auto.set_item_metadata(auto.item_count - 1, lvl)
				if lvl == cur:
					auto.select(auto.item_count - 1)
			auto.item_selected.connect(func(i):
				Game.auto_restock[id] = int(auto.get_item_metadata(i))
				Game._auto_restock()
				_refresh_side())
			_side_box.add_child(auto)
	else:
		_small(_side_box, "The fish market delivers adults tomorrow, into your Keep Tank set to collect market deliveries, in the back room. They stay there until you move them. Market fish cost more than customers pay: the money is in breeding them.")
		var space := -Game.fish_on_order()
		for t in world.order_tanks():
			space += t.capacity() - t.fish.size()
		var hl := Label.new()
		if world.order_tanks().is_empty():
			hl.text = "No Keep Tank set to collect market deliveries: they go to a holding tank or storage, where auto-stock can take them. Build a Keep Tank (Tanks)."
		else:
			hl.text = "Keep Tank space for deliveries: %d free%s" % [maxi(space, 0), "  (%d on order)" % Game.fish_on_order() if Game.fish_on_order() > 0 else ""]
			if space <= 0:
				hl.text += ". Full: more fish go to a holding tank or storage."
		hl.add_theme_color_override("font_color", C_BAD if space <= 0 else C_GOOD)
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_side_box.add_child(hl)
		for sp in FishData.MARKET:
			if not _market.has(sp):
				_market[sp] = {"variety": FishData.MARKET[sp][0], "sex": "f", "stars": 2}
			var pick: Dictionary = _market[sp]
			var card := PanelContainer.new()
			card.theme_type_variation = "CardPanel"
			_side_box.add_child(card)
			var v := VBoxContainer.new()
			card.add_child(v)
			var top := HBoxContainer.new()
			v.add_child(top)
			top.add_child(FishIcon.make({"species": sp, "variety": pick["variety"], "sex": pick["sex"], "stars": pick["stars"]}))
			var name_l := Label.new()
			name_l.text = Data.SPECIES[sp]["name"]
			name_l.add_theme_font_size_override("font_size", 17)
			top.add_child(name_l)
			var row := HBoxContainer.new()
			v.add_child(row)
			var vsel := _dropdown()
			vsel.focus_mode = Control.FOCUS_NONE
			var vlist: Array = Game.market_varieties(sp)
			for vid in vlist:
				var vn: String = FishData.variety(sp, vid)["name"]
				vsel.add_item(vn if vn != "" else Data.SPECIES[sp]["name"])
				if vid == pick["variety"]:
					vsel.select(vsel.item_count - 1)
			vsel.item_selected.connect(func(i):
				pick["variety"] = vlist[i]
				_refresh_side())
			row.add_child(vsel)
			for sx in ["m", "f"]:
				var sb := _button(row, "♂" if sx == "m" else "♀", func():
					pick["sex"] = sx
					_refresh_side())
				sb.toggle_mode = true
				sb.set_pressed_no_signal(pick["sex"] == sx)
			for st in [1, 2, 3]:
				var tb := _button(row, "★".repeat(st), func():
					pick["stars"] = st
					_refresh_side())
				tb.toggle_mode = true
				tb.set_pressed_no_signal(pick["stars"] == st)
			var cost := Game.fish_order_price(sp, pick["variety"], int(pick["stars"]))
			var buy := _button(v, "Buy for $%d   (customers pay ~$%d)" % [cost, Data.fish_price({"species": sp, "variety": pick["variety"], "stars": pick["stars"]})],
				func(): Game.order_fish(sp, pick["variety"], pick["sex"], int(pick["stars"])))
			buy.disabled = not Game.can_afford(cost)


func _fish_panel() -> void:
	var tabs := HBoxContainer.new()
	_side_box.add_child(tabs)
	for tab in ["Storage", "Best fish", "Retired", "Breeding book"]:
		var b := _button(tabs, tab, func():
			_fish_tab = tab
			_refresh_side())
		b.toggle_mode = true
		b.set_pressed_no_signal(tab == _fish_tab)
	if _fish_tab == "Breeding book":
		_book_panel()
		return
	if _fish_tab == "Retired":
		_retired_panel()
		return
	if _fish_tab == "Best fish":
		_best_panel()
		return
	_heading(_side_box, "Fish storage (back room)")
	if Game.fish_storage.is_empty():
		_small(_side_box, "No fish waiting. Order some, or breed them in a breeding tank.")
	_small(_side_box, "Storage is where fish wait when they aren't in a tank (new fry, show prizes, the fish you start with). Customers can't see them here. Pick a tank under Send to and use Move on a fish, or click its picture for a closer look. Fry grow up in %d days." % FishData.ADULT_AGE)
	_market_sell_row()
	var sorted := _filtered_storage(_side_box)
	# Pick a tank (breeding tanks first), then move fish into it from their rows.
	var dest: Node = _send_to_pick(null, _side_box, _refresh_side) if not Game.fish_storage.is_empty() else null
	var dest_room: int = dest.capacity() - dest.fish.size() if dest != null else 0
	if not sorted.is_empty():
		_bulk_fish_actions(sorted, null, null, dest)
	var send := func(list: Array):
		if dest == null or not is_instance_valid(dest):
			return
		var moved := _move_to_tank(list, dest)
		if moved == 0 and dest.is_pair():
			toast("A Star Breeding Tank takes one male and one female of the same species")
		elif moved == 0:
			toast("The %s is full" % _tank_name(dest))
		else:
			toast("Moved %d fish into the %s" % [moved, _tank_name(dest)])
		_refresh_side()
		_refresh_selection()
	var one_st := func(f):
		var r := _card(_side_box)
		r.add_child(_fish_pic(f))
		var price: String = "" if not FishData.is_adult(f) else "\n$%d" % Data.fish_price(f)
		_tip(_wrap_label(r, Data.fish_label(f) + _traits_line(f) + price), f)
		if dest != null:
			var out: Dictionary = _swap_out(dest, f)
			if not out.is_empty():
				var sb := _button(r, "Swap\ninto #%d" % dest.number, func(): _move_fish(int(f["id"]), dest, false))
				sb.tooltip_text = "%s comes out of %s and this one goes in" % [Data.fish_label(out), dest.display_name()]
			else:
				var mb := _button(r, "Move\nto #%d" % dest.number, func(): send.call([f]))
				mb.disabled = dest_room <= 0 or not dest.accepts(f)
		if Game.can_enter(f):
			_button(r, "Enter\nshow", func():
				Game.enter_show(Game.take_stored_fish(int(f["id"])))
				_refresh_side())
	var pile_st := func(r, fs):
		if dest != null:
			var males: Array = fs.filter(func(x): return x.get("sex", "m") == "m")
			var females: Array = fs.filter(func(x): return x.get("sex", "m") != "m")
			for grp in [[males, "♂"], [females, "♀"]]:
				if grp[0].is_empty():
					continue
				var one: Dictionary = grp[0][0]
				if not _swap_out(dest, one).is_empty():
					_button(r, "Swap 1 %s into #%d" % [grp[1], dest.number], func(): _move_fish(int(one["id"]), dest, false))
				else:
					_button(r, "Move 1 %s to #%d" % [grp[1], dest.number], func(): send.call([one])).disabled = dest_room <= 0 or not dest.accepts(one)
			if not dest.is_pair():
				_button(r, "Move all to #%d" % dest.number, func(): send.call(fs)).disabled = dest_room <= 0
		var ok: Array = fs.filter(func(x): return Game.can_enter(x))
		if not ok.is_empty():
			ok.sort_custom(func(a, b): return Game.show_score(a) > Game.show_score(b))
			_button(r, "Enter best in show", func():
				Game.enter_show(Game.take_stored_fish(int(ok[0]["id"])))
				_refresh_side())
	_pile_rows(_side_box, sorted, null, _refresh_side, one_st, pile_st, _flt.sort != "")


## Bulk-sell surplus grown fish to the market, one star level per button (the best
## male and female of each variety and anything with a ribbon or marked Keep stay).
func _market_sell_row() -> void:
	var any := false
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	for stars in [1, 2, 3, 4, 5]:
		var fish: Array = Game.market_surplus(stars, true)
		if fish.is_empty():
			continue
		any = true
		var total := 0
		for f in fish:
			total += Data.market_buy_price(f)
		var b := _button(row, "%d★
%d fish, $%d" % [stars, fish.size(), total], func():
			var res: Array = Game.sell_many_to_market(fish)
			toast("Sold %d fish to the market for $%s" % [res[0], _commas(res[1])])
			_refresh_side())
		b.tooltip_text = "Sell these to the fish market at %d%% of the shop price" % int(Data.MARKET_BUY_MULT * 100)
	if not any:
		row.queue_free()
		return
	_heading(_side_box, "Too many fish? Sell to the market", 15)
	_small(_side_box, "The market pays %d%% of the shop price. Each button sells one star level. Your best ♂ and ♀ of each variety, show winners and fish marked Keep stay." % int(Data.MARKET_BUY_MULT * 100))
	_side_box.add_child(row)


## Groups fish of the same species, variety and stars into piles (fry by age, as they grow
## up on different days). Show winners and kept fish always get their own row. Each pile is
## [key, fish], youngest first, in the order the list had them.
func _piles(list: Array) -> Array:
	var order: Array = []
	var by := {}
	for f in list:
		var k := _pile_key(f)
		if not by.has(k):
			by[k] = []
			order.append(k)
		by[k].append(f)
	var out: Array = []
	for k in order:
		var fs: Array = by[k]
		fs.sort_custom(func(a, b): return FishData.days_left(a) > FishData.days_left(b))
		out.append([k, fs])
	return out


func _pile_key(f: Dictionary) -> String:
	if not Data.for_sale(f):
		return "id%d" % int(f["id"])
	var stage := "a" if FishData.is_adult(f) else "f%d" % int(f.get("age", 0))
	return "%s|%s|%d|%s" % [f["species"], f["variety"], int(f["stars"]), stage]


## Lists fish as piles: one row per kind with a count and the pile's buttons (`many` gets the
## row and the pile's fish); a pile of one, or one opened with "List", uses `single` per fish.
func _pile_rows(box: Control, list: Array, for_tank: Node, refresh: Callable, single: Callable, many: Callable, flat: bool = false) -> void:
	if flat:
		for f in list:
			single.call(f)
		return
	for p in _piles(list):
		var key: String = p[0]
		var fs: Array = p[1]
		if fs.size() == 1:
			single.call(fs[0])
			continue
		var f: Dictionary = fs[0]
		var r := _card(box)
		r.add_child(_fish_pic(f, for_tank))
		var m: int = fs.filter(func(x): return x.get("sex", "m") == "m").size()
		var text := "%s  x%d\n%d ♂   %d ♀" % [Data.fish_label(f), fs.size(), m, fs.size() - m]
		if FishData.is_adult(f):
			text += "   $%d each" % Data.fish_price(f)
			var best: Dictionary = fs[0]
			for g in fs:
				if Genetics.quality(g) > Genetics.quality(best):
					best = g
			text += _traits_line(best, "Best: ")
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(col)
		_tip(_wrap_label(col, text), f)
		var btns := HFlowContainer.new()
		btns.add_theme_constant_override("h_separation", 4)
		btns.add_theme_constant_override("v_separation", 4)
		col.add_child(btns)
		many.call(btns, fs)
		var open := _open_piles.has(key)
		var lb := _button(btns, "Hide" if open else "List", func():
			if _open_piles.has(key):
				_open_piles.erase(key)
			else:
				_open_piles[key] = true
			refresh.call())
		lb.tooltip_text = "Show these fish one by one" if not open else "Fold them back into a pile"
		if open:
			for g in fs:
				single.call(g)


## "\nSize 84 · Fins 91✦ · Colour 88": a fish's traits for list rows (✦ marks 90+, perfect level).
## Empty for fry, whose traits stay hidden until they grow up.
func _traits_line(f: Dictionary, prefix: String = "") -> String:
	if not FishData.is_adult(f):
		return ""
	var t: Dictionary = Genetics.ensure_traits(f)
	var bits: Array = []
	for k in Genetics.TRAITS:
		bits.append("%s %d%s" % [Genetics.TRAITS[k], int(t[k]), "✦" if int(t[k]) >= Genetics.PERFECT else ""])
	return "\n" + prefix + " · ".join(bits)


## The adult fish nearest to perfect (highest lowest trait), anywhere in the shop.
func _closest_to_perfect() -> Dictionary:
	var best := {}
	var best_low := -1
	var all: Array = Game.fish_storage.duplicate()
	for o in world.objects():
		if o is Tank:
			all.append_array(o.fish)
	for f in all:
		if not FishData.is_adult(f):
			continue
		var t: Dictionary = Genetics.ensure_traits(f)
		var low := 100
		for k in Genetics.TRAITS:
			low = mini(low, int(t[k]))
		if low > best_low:
			best_low = low
			best = f
	return best


func _wrap_label(parent: Control, text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l


## A display tank's auto-stock choice: the species (or Off), variety and stars to keep it
## topped up with from storage and the holding tanks.
func _auto_stock_ui(tank: Node) -> void:
	var want: Dictionary = tank.auto_stock
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	_sel_box.add_child(row)
	var cap := Label.new()
	cap.text = "Auto-stock:"
	row.add_child(cap)
	var sp_opts: Array = [["Off", ""], ["Any fish", "*"]]
	for s in Data.SPECIES:
		sp_opts.append([Data.SPECIES[s]["name"], s])
	_auto_pick(row, sp_opts, String(want.get("species", "")), func(v):
		tank.auto_stock = {} if v == "" else {"species": v, "varieties": [], "stars": 0}
		_auto_stock_now(tank))
	if want.is_empty():
		return
	_auto_pick(row, [["Any stars", 0], ["1★", 1], ["2★", 2], ["3★", 3], ["4★", 4], ["5★", 5]], int(want.get("stars", 0)), func(v):
		tank.auto_stock["stars"] = v
		_auto_stock_now(tank))
	if want["species"] == "*":
		_small(_sel_box, "Keeps this tank full of grown fish of any kind from storage and the holding tanks (never breeding tanks), best stars first: right after each sale and every morning. New varieties, show winners and fish marked Keep stay in the back.")
		return
	var sp: String = want["species"]
	var picked: Array = world.auto_varieties(want).duplicate()
	# The variety list is long, so it folds away; the header says what's picked.
	var names: Array = picked.map(func(v): return FishData.variety(sp, v)["name"])
	var summary: String = "any variety" if names.is_empty() else ", ".join(PackedStringArray(names))
	var fold := _button(_sel_box, ("▾ " if _auto_open else "▸ ") + "Varieties: " + summary, func():
		_auto_open = not _auto_open
		_refresh_selection())
	fold.alignment = HORIZONTAL_ALIGNMENT_LEFT
	fold.clip_text = true
	fold.tooltip_text = "Hide the variety list" if _auto_open else "Show the variety list to pick colours and patterns"
	if not _auto_open:
		return
	_small(_sel_box, "Pick any number (none picked = any). The ones you have now come first, with how many:")
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)
	_sel_box.add_child(flow)
	# How many of each variety you have (storage and every tank), so they can lead the list.
	var have := {}
	var all_fish: Array = Game.fish_storage.duplicate()
	for o in world.objects():
		if o is Tank:
			all_fish.append_array(o.fish)
	for f in all_fish:
		if f["species"] == sp:
			have[f["variety"]] = int(have.get(f["variety"], 0)) + 1
	var locked: Array = FishData.LOCKED.filter(func(l): return l[0] == sp).map(func(l): return l[1])
	var order: Array = []
	for v in FishData.VARIETIES.get(sp, {}):
		# Every colour and pattern, except show-prize ones you haven't unlocked, bred or got.
		if locked.has(v) and not (Game.unlocked.has(sp + ":" + v) or Game.discovered.has(sp + ":" + v) or have.has(v) or picked.has(v)):
			continue
		order.append(v)
	var first: Array = order.filter(func(v): return have.has(v))
	order = first + order.filter(func(v): return not have.has(v))
	for v in order:
		var info: Dictionary = FishData.VARIETIES[sp][v]
		var label: String = info["name"] + ("  (%d)" % have[v] if have.has(v) else "")
		var b := _button(flow, label, func():
			var now: Array = world.auto_varieties(tank.auto_stock).duplicate()
			if now.has(v):
				now.erase(v)
			else:
				now.append(v)
			tank.auto_stock["varieties"] = now
			tank.auto_stock.erase("variety")
			_auto_stock_now(tank))
		b.toggle_mode = true
		b.set_pressed_no_signal(picked.has(v))
	_small(_sel_box, "Keeps this tank full of these fish from storage and the holding tanks (never breeding tanks), best stars first: right after each sale and every morning. Pick a star level to keep your best fish back. New varieties, show winners and fish marked Keep stay in the back.")


func _auto_pick(parent: Control, opts: Array, current: Variant, on_pick: Callable) -> void:
	var ob := _dropdown()
	ob.fit_to_longest_item = false
	for o in opts:
		ob.add_item(o[0])
		ob.set_item_metadata(ob.item_count - 1, o[1])
		if o[1] == current:
			ob.select(ob.item_count - 1)
	ob.item_selected.connect(func(i): on_pick.call(ob.get_item_metadata(i)))
	parent.add_child(ob)


func _auto_stock_now(tank: Node) -> void:
	var n: int = world.auto_stock(tank)
	if n > 0:
		toast("Auto-stocked %d fish into the %s" % [n, _tank_name(tank)])
	_refresh_selection()


func _fish_sort(f: Dictionary) -> String:
	return "%s|%s|%d|%s" % [f["species"], f["variety"], 9 - int(f["stars"]), f["sex"]]


## Every variety: bred ones in colour, recipes you could try as hints, locked ones marked.
func _book_panel() -> void:
	_heading(_side_box, "Breeding book")
	_small(_side_box, "%d new varieties bred. Mutations are a %d%% chance in any brood; recipes work %d%% of the time." % [
		Game.discovered.size(), int(FishData.MUTATION_CHANCE * 100.0), int(FishData.RECIPE_CHANCE * 100.0)])
	for sp in Data.SPECIES:
		if not FishData.VARIETIES.has(sp):
			continue
		var found := 0
		for vid in FishData.VARIETIES[sp]:
			if FishData.VARIETIES[sp][vid]["kind"] != "common" and (Game.discovered.has(sp + ":" + vid) or Game.book_won.has(sp + ":" + vid)):
				found += 1
		_heading(_side_box, "%s  (%d found)" % [Data.SPECIES[sp]["name"], found], 17)
		var flow := HFlowContainer.new()
		_side_box.add_child(flow)
		for vid in FishData.VARIETIES[sp]:
			var v: Dictionary = FishData.VARIETIES[sp][vid]
			var won: bool = Game.book_won.has(sp + ":" + vid) and not Game.discovered.has(sp + ":" + vid)
			var known: bool = v["kind"] == "common" or Game.discovered.has(sp + ":" + vid) or won
			var locked := not Genetics.is_unlocked(sp, vid, Game.unlocked)
			var cell := VBoxContainer.new()
			cell.custom_minimum_size.x = 104
			flow.add_child(cell)
			if known:
				cell.add_child(FishIcon.make({"species": sp, "variety": vid, "sex": "m", "stars": 3}))
			else:
				var q := Label.new()
				q.text = "⊘" if locked else "?"
				q.add_theme_font_size_override("font_size", 22)
				q.custom_minimum_size = Vector2(58, 34)
				cell.add_child(q)
			var hint := ""
			if won:
				hint = "%s\nWon at a show" % v["name"]
			elif known:
				hint = v["name"]
			elif locked:
				hint = "%s\nWin a Grand Show" % v["name"]
			elif v["kind"] == "mutation":
				hint = "Mutation"
			else:
				for r in FishData.RECIPES.get(sp, []):
					if r[2] == vid:
						hint = "%s × %s" % [FishData.variety(sp, r[0])["name"], FishData.variety(sp, r[1])["name"]]
			var l := Label.new()
			l.text = hint
			l.add_theme_font_size_override("font_size", 12)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cell.add_child(l)


## How the Staff panel lists people: "role", "level", "wage" or "hired".
var _staff_sort := "role"


func _staff_panel() -> void:
	_heading(_side_box, "Staff")
	_small(_side_box, "Wages this month: $%d (paid at the end of the month)." % Game.wage_bill())
	if Game.staff.is_empty():
		_small(_side_box, "Nobody works here yet.")
	var nodes := {}
	for n in world.staff_nodes():
		nodes[int(n.info["id"])] = n
	# Sort: by role (grouped, best level first), level, wage, or the order you hired them.
	var sorts := [["role", "Sort: by role"], ["level", "Sort: by level"], ["wage", "Sort: by wage"], ["hired", "Sort: order hired"]]
	if Game.staff.size() > 1:
		var sp := _dropdown()
		sp.focus_mode = Control.FOCUS_NONE
		for so in sorts:
			sp.add_item(so[1])
			if so[0] == _staff_sort:
				sp.select(sp.item_count - 1)
		sp.item_selected.connect(func(i):
			_staff_sort = sorts[i][0]
			_refresh_side())
		_side_box.add_child(sp)
	var roles: Array = Data.STAFF.keys()
	var people: Array = Game.staff.duplicate()
	match _staff_sort:
		"role":
			people.sort_custom(func(a, b):
				var ra := roles.find(a["role"])
				var rb := roles.find(b["role"])
				if ra != rb:
					return ra < rb
				return Game.staff_level(a) > Game.staff_level(b))
		"level":
			people.sort_custom(func(a, b): return Game.staff_level(a) > Game.staff_level(b))
		"wage":
			people.sort_custom(func(a, b): return int(a["wage"]) > int(b["wage"]))
	var last_role := ""
	for person in people:
		var r: Dictionary = Data.STAFF[person["role"]]
		if _staff_sort == "role" and person["role"] != last_role:
			last_role = person["role"]
			var n_role := people.filter(func(x): return x["role"] == last_role).size()
			var rh := Label.new()
			rh.text = "%s  ×%d" % [r["name"], n_role]
			rh.add_theme_font_size_override("font_size", 15)
			rh.add_theme_color_override("font_color", r["color"])
			_side_box.add_child(rh)
		var box := _card(_side_box)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 0)
		box.add_child(v)
		var name_l := Label.new()
		name_l.text = "%s  ·  %s  ·  $%d/mo%s" % [person["name"], r["name"], person["wage"],
			"  (%d months)" % int(person.get("months", 0)) if int(person.get("months", 0)) > 0 else ""]
		name_l.add_theme_color_override("font_color", r["color"])
		v.add_child(name_l)
		var lvl: int = Game.staff_level(person)
		var lv_l := Label.new()
		var next: String = "max level" if lvl >= Data.STAFF_LEVEL_XP.size() else "%d / %d xp to level %d" % [
			int(person.get("xp", 0.0)), int(Data.STAFF_LEVEL_XP[lvl]), lvl + 1]
		lv_l.text = "%s  Level %d %s  ·  %s%s" % ["★".repeat(lvl) + "☆".repeat(Data.STAFF_LEVEL_XP.size() - lvl), lvl,
			Data.STAFF_LEVEL_NAMES[lvl - 1], next, "  ·  %d%% faster" % int(round((1.0 - Game.staff_work_time(person)) * 100.0)) if lvl > 1 else ""]
		lv_l.add_theme_font_size_override("font_size", 13)
		lv_l.add_theme_color_override("font_color", C_ACCENT)
		v.add_child(lv_l)
		var task := Label.new()
		task.name = "Task%d" % int(person["id"])
		task.add_theme_font_size_override("font_size", 13)
		task.add_theme_color_override("font_color", C_MUTED)
		var node: Node = nodes.get(int(person["id"]))
		task.text = node.task_text() if node != null else ""
		v.add_child(task)
		var id := int(person["id"])
		var who: Node = node
		_button(box, "Find", func():
			if who != null and is_instance_valid(who):
				world.rig.look_at_point(who.global_position))
		_button(box, "Fire", func(): Game.fire(id))
	_heading(_side_box, "Hire", 16)
	for role in Data.STAFF:
		var r: Dictionary = Data.STAFF[role]
		var b := _button(_side_box, "Hire %s   $%d/month" % [r["name"], r["wage"]], func(): Game.hire(role))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_small(_side_box, r["desc"])


func _on_branches_changed() -> void:
	if _side_mode == "branches" and _side.visible:
		_refresh_side()


func _on_goals_changed() -> void:
	if _side_mode == "goals":
		_refresh_side()


func _on_money_for_bank() -> void:
	if _side_mode == "bank" or _side_mode == "expand":
		_refresh_side()


func _expand_panel() -> void:
	_heading(_side_box, "Expand the shop")
	_small(_side_box, "Buy plots to grow the shop (the grids on the grass). Rent is now $%d a month." % Game.rent())
	for id in Data.PLOTS:
		var p: Dictionary = Data.PLOTS[id]
		var box := _card(_side_box)
		var lab := Label.new()
		lab.text = "%s\n%s\n+$%d rent a month" % [p["name"], p["desc"], p["rent"]]
		lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(lab)
		if id == "hall" and Game.owned_plots.has(id):
			lab.text += "\nPrestige %d: +%d%% customers" % [world.hall_prestige(), int(world.hall_bonus() * 100.0)]
		if not Game.owned_plots.has(id) and not Game.can_buy_plot(id):
			var lock := Label.new()
			lock.text = "Needs the\n%s" % Data.PLOTS[p["needs"]]["name"]
			lock.add_theme_color_override("font_color", C_MUTED)
			box.add_child(lock)
			continue
		if Game.owned_plots.has(id):
			var done := Label.new()
			done.text = "Owned"
			done.add_theme_color_override("font_color", C_GOOD)
			box.add_child(done)
		else:
			var price: int = Game.plot_cost(id)
			var b := _button(box, "Buy\n$%s%s" % [_commas(price), "\n(discount)" if price < int(p["cost"]) else ""], func(): Game.buy_plot(id))
			b.disabled = not Game.can_afford(price)
	_button(_side_box, "Look at the plots", func(): world.rig.look_at_point(Vector3(0, 0, 4), 42.0, 20.0))


func _bank_panel() -> void:
	_heading(_side_box, "Bank")
	if Game.loans.is_empty():
		_small(_side_box, "You don't owe the bank anything.")
	else:
		_small(_side_box, "Repayments come out at the end of every month. Total owed: $%s" % _commas(Game.total_debt()))
	for l in Game.loans:
		var box := _card(_side_box)
		var lab := Label.new()
		var months := int(ceil(float(l["owed"]) / float(l["monthly"])))
		lab.text = "%s ($%s)
$%s left · $%s/month · %d months to go" % [
			l["name"], _commas(int(l["amount"])), _commas(int(l["owed"])), _commas(int(l["monthly"])), months]
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(lab)
		var id := int(l["id"])
		var b := _button(box, "Pay off
$%s" % _commas(int(l["owed"])), func(): Game.pay_off(id))
		b.disabled = not Game.can_afford(int(l["owed"]))
	_heading(_side_box, "Borrow more", 16)
	var left := Data.EXTRA_LOANS - Game.extra_loans_taken
	if left <= 0:
		_small(_side_box, "The bank won't lend you any more.")
		return
	if Game.months_until_loan() > 0:
		_small(_side_box, "The bank wants to see %d more month%s of trading before it lends to you." % [
			Game.months_until_loan(), "" if Game.months_until_loan() == 1 else "s"])
	else:
		_small(_side_box, "You can take out %d more loan%s." % [left, "" if left == 1 else "s"])
	for id in Data.LOANS:
		var l: Dictionary = Data.LOANS[id]
		var b := _button(_side_box, "%s: get $%s, pay $%s/month for %d months" % [
			l["name"], _commas(int(l["amount"])), _commas(Game.loan_monthly(id)), l["months"]], func(): Game.take_loan(id))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = not Game.can_take_loan()


# --- Start screen ----------------------------------------------------------------------------

func _start_screen(root: Control) -> void:
	_start = ColorRect.new()
	(_start as ColorRect).color = Color(0.03, 0.08, 0.11, 0.55)
	_start.set_anchors_preset(Control.PRESET_FULL_RECT)
	_start.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_start)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_start.add_child(center)
	_start_center = center
	center.sort_children.connect(_fit_start)
	if not _splash_done:
		_title_art()
	var panel := PanelContainer.new()
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(names)
	var presents := Label.new()
	presents.text = "Fig Tree Games presents"
	presents.add_theme_font_size_override("font_size", 14)
	presents.add_theme_color_override("font_color", C_MUTED)
	names.add_child(presents)
	_heading(names, "Fins and Fortune", 32)
	_version_label(top).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var tabs := HBoxContainer.new()
	tabs.name = "StartTabs"
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)
	for spec in [["free", "Free play"], ["challenge", "Challenge"]]:
		var b := _button(tabs, spec[1], func():
			_start_mode = spec[0]
			_fill_start())
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(150, 36)
		b.name = "Tab_" + spec[0]
	_start_body = VBoxContainer.new()
	_start_body.add_theme_constant_override("separation", 8)
	v.add_child(_start_body)
	# The saves side by side, so the tallest challenge cards aren't pushed off screen.
	var saves := HBoxContainer.new()
	saves.add_theme_constant_override("separation", 12)
	v.add_child(saves)
	for spec in [[SaveGame.MANUAL, "Continue saved game", ""], [SaveGame.AUTO, "Continue from autosave", ""],
			[SaveGame.PREVIOUS, "Continue previous autosave", "The autosave of the game before the last one you started"]]:
		var desc := SaveGame.describe(spec[0])
		if desc != "":
			var cb := _button(saves, "%s\n%s" % [spec[1], desc], func(): world.load_game(spec[0]))
			cb.tooltip_text = spec[2]
			cb.add_theme_font_size_override("font_size", 13)
			cb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cb.custom_minimum_size = Vector2(200, 36)
			cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	saves.visible = saves.get_child_count() > 0
	var last_row := HBoxContainer.new()
	last_row.add_theme_constant_override("separation", 12)
	v.add_child(last_row)
	for spec in [["Settings", _settings_popup], ["Controls", _controls_popup]]:
		var sb := _button(last_row, spec[0], spec[1])
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.custom_minimum_size.y = 36
	if _dealt.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		_dealt = Challenges.deal(rng, Profile.beaten())
	if OS.get_cmdline_user_args().has("--challenge-menu"):  # testing
		_start_mode = "challenge"
	_fill_start()


## Shrink the start screen if it's taller than the window (long challenge cards at a large
## interface size), so every button stays in reach.
func _fit_start() -> void:
	var panel := _start_center.get_child(0) as Control
	var k := _fit_scale(panel)
	panel.scale = Vector2(k, k)
	panel.position = (get_viewport().get_visible_rect().size - panel.size * k) * 0.5


## How much a window has to shrink to fit on screen (1: not at all).
func _fit_scale(p: Control) -> float:
	var area := get_viewport().get_visible_rect().size - Vector2(16, 16)
	return minf(1.0, minf(area.x / maxf(p.size.x, 1.0), area.y / maxf(p.size.y, 1.0)))


func _version_label(parent: Control) -> Label:
	var l := Label.new()
	l.text = "Version %s" % ProjectSettings.get_setting("application/config/version", "?")
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", C_MUTED)
	parent.add_child(l)
	return l


## The title art, full screen, until a click or key press shows the start menu.
func _title_art() -> void:
	_start_center.visible = false
	var art := TextureRect.new()
	art.texture = preload("res://assets/branding/keyart.png")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_STOP
	_start.add_child(art)
	_splash = art
	var tag := _panel(art, Control.PRESET_BOTTOM_RIGHT)
	tag.offset_right = -16
	tag.offset_bottom = -16
	tag.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tag.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hint := Label.new()
	hint.text = "Click or press any key to start"
	hint.add_theme_font_size_override("font_size", 18)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 0)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(lines)
	lines.add_child(hint)
	_version_label(lines).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	art.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			_end_title_art())
	if not _studio_done:
		_studio = StudioIntro.new()
		_studio.set_anchors_preset(Control.PRESET_FULL_RECT)
		_studio.mouse_filter = Control.MOUSE_FILTER_STOP
		_start.add_child(_studio)
		_studio.finished_intro.connect(func():
			_studio_done = true
			_studio = null
			# The title art fades in from black.
			var black := ColorRect.new()
			black.color = Color.BLACK
			black.set_anchors_preset(Control.PRESET_FULL_RECT)
			black.mouse_filter = Control.MOUSE_FILTER_IGNORE
			art.add_child(black)
			var tw := black.create_tween()
			tw.tween_property(black, "color:a", 0.0, 0.5)
			tw.tween_callback(black.queue_free))


func _end_title_art() -> void:
	_splash_done = true
	_studio_done = true
	if is_instance_valid(_studio):
		_studio.queue_free()
	_studio = null
	if _splash != null:
		_splash.queue_free()
		_splash = null
	_start_center.visible = true


func _fill_start() -> void:
	for b in _start_body.get_parent().get_node("StartTabs").get_children():
		b.set_pressed_no_signal(b.name == "Tab_" + _start_mode)
	_clear(_start_body)
	if _start_mode == "challenge":
		_challenge_cards(_start_body)
		return
	_small(_start_body, "You've taken on an empty-ish fish shop with $%s of savings, a cashier and a stocker. How do you want to start?" % _commas(Data.START_MONEY))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_start_body.add_child(row)
	for id in Data.STARTS:
		var st: Dictionary = Data.STARTS[id]
		var c := _start_card(row)
		_heading(c, st["name"], 20)
		var loan: String = st["loan"]
		var cash := Data.START_MONEY + (int(Data.LOANS[loan]["amount"]) if loan != "" else 0)
		var money := Label.new()
		money.text = "Start with $%s" % _commas(cash)
		money.add_theme_color_override("font_color", C_GOOD)
		money.add_theme_font_size_override("font_size", 18)
		c.add_child(money)
		if loan != "":
			var l: Dictionary = Data.LOANS[loan]
			_small(c, "Loan of $%s at %d%% interest.\nPay back $%s a month for %d months ($%s in all)." % [
				_commas(int(l["amount"])), int(float(l["interest"]) * 100.0), _commas(Game.loan_monthly(loan)),
				l["months"], _commas(Game.loan_total_owed(loan))])
		else:
			_small(c, "No loan, nothing to pay back.\n")
		_small(c, st["desc"])
		var gap := Control.new()
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c.add_child(gap)
		var b := _button(c, "Start", func():
			Game.set_perks(_perk_pick)
			Game.choose_start(id))
		b.custom_minimum_size.y = 40
	_perk_picker(_start_body)
	var prizes: Array = Profile.unlocked_items()
	if prizes.is_empty():
		_small(_start_body, "Prizes: beat challenges to win prize items (pedestals, golden tanks and more) to build in any game.")
	else:
		_small(_start_body, "Prizes won (%d): %s. Build them from Build > Prizes in this game." % [prizes.size(),
			", ".join(PackedStringArray(prizes.map(func(id): return Data.ITEMS[id]["name"] if Data.ITEMS.has(id) else Challenges.prize_variety_name(id))))])
	_small(_start_body, "Whichever you pick, the bank will consider lending you more (up to %d more loans) once you've traded for %d months." % [Data.EXTRA_LOANS, Data.LOAN_WAIT_MONTHS])


## Perks won in challenges: pick up to Challenges.MAX_PERKS for this game.
func _perk_picker(box: Control) -> void:
	var have: Array = Profile.unlocked_perks()
	var pickable := have.filter(func(p): return Challenges.PERKS[p]["pick"])
	var always := have.filter(func(p): return not Challenges.PERKS[p]["pick"])
	_perk_pick = _perk_pick.filter(func(p): return pickable.has(p))
	if have.is_empty():
		_small(box, "Perks: beat challenges to win perks, small boosts you can pick for a game like this one.")
		return
	_heading(box, "Perks  %d / %d picked" % [_perk_pick.size(), Challenges.MAX_PERKS], 16)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	box.add_child(flow)
	for p in pickable:
		var info: Dictionary = Challenges.PERKS[p]
		var b := _button(flow, "%s\n%s" % [info["name"], info["desc"]], func():
			if _perk_pick.has(p):
				_perk_pick.erase(p)
			elif _perk_pick.size() < Challenges.MAX_PERKS:
				_perk_pick.append(p)
			_fill_start())
		b.toggle_mode = true
		b.set_pressed_no_signal(_perk_pick.has(p))
		b.custom_minimum_size = Vector2(200, 0)
		b.disabled = not _perk_pick.has(p) and _perk_pick.size() >= Challenges.MAX_PERKS
	if not always.is_empty():
		_small(box, "Always on: " + ", ".join(PackedStringArray(always.map(func(p):
			return "%s (%s)" % [Challenges.PERKS[p]["name"], Challenges.PERKS[p]["desc"]]))))


func _start_card(row: Control) -> VBoxContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = "CardPanel"
	card.custom_minimum_size = Vector2(250, 0)
	row.add_child(card)
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 6)
	card.add_child(c)
	return c


## Three challenges to pick from, a re-deal button and the list of everything you've beaten.
func _challenge_cards(box: Control) -> void:
	_small(box, "A fresh shop with a goal, a time limit and sometimes a twist in the rules. Beat it to unlock its reward for every game: a prize to build (Build > Prizes) or a perk to pick when you start a free-play game. Pick one:")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.custom_minimum_size.y = 360  # the same height whichever three are dealt, so nothing below jumps
	box.add_child(row)
	for id in _dealt:
		var ch: Dictionary = Challenges.LIST[id]
		var c := _start_card(row)
		_heading(c, ("✔ " if Profile.has_beaten(id) else "") + ch["name"], 20)
		var diff := Label.new()
		diff.text = Challenges.stars_text(ch)
		diff.add_theme_color_override("font_color", C_ACCENT)
		c.add_child(diff)
		_small(c, ch["desc"])
		var aims: Array = ch["goals"].map(func(g): return Challenges.goal_label(g))
		if ch.get("survive", false):
			aims.append("Keep going until the time limit")
		for g in aims:
			var l := Label.new()
			l.text = "• " + g
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = 220
			l.add_theme_color_override("font_color", C_GOOD)
			c.add_child(l)
		var lim := Label.new()
		lim.text = "Time limit: " + Challenges.days_text(int(ch["days"]))
		lim.add_theme_color_override("font_color", C_ACCENT)
		c.add_child(lim)
		var rules: Array = Challenges.rules_text(ch)
		if rules.is_empty():
			_small(c, "Rules: none, a normal shop")
		for r in rules:
			_small(c, "Rule: " + r)
		for g in ch["goals"]:
			if g[0] == "money" or g[0] == "cash_clear":
				var start := int(ch.get("rules", {}).get("start_money", Data.START_MONEY))
				var months := maxf(1.0, float(ch["days"]) / float(Game.DAYS_PER_MONTH))
				_small(c, "Pace: about $%s profit a month, every month" % _commas(int(round((float(g[1]) - start) / months / 100.0) * 100)))
		_small(c, "Reward: %s%s" % [Challenges.reward_text(ch), " (unlocked, best %d days)" % Profile.best_days(id) if Profile.has_beaten(id) else ""])
		var gap := Control.new()
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c.add_child(gap)
		var b := _button(c, "Start", func(): Game.choose_challenge(id))
		b.custom_minimum_size.y = 40
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	box.add_child(h)
	_button(h, "Deal 3 others", func():
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		_dealt = Challenges.deal(rng, Profile.beaten(), _dealt)
		_fill_start())
	var any := _dropdown()
	any.add_item("Pick any challenge...")
	any.set_item_metadata(0, "")
	for cid in Challenges.LIST:
		var cc: Dictionary = Challenges.LIST[cid]
		any.add_item("%s%s  %s" % ["✔ " if Profile.has_beaten(cid) else "", cc["name"], "★".repeat(int(cc.get("stars", 3)))])
		any.set_item_metadata(any.item_count - 1, cid)
	any.item_selected.connect(func(i):
		var cid: String = any.get_item_metadata(i)
		if cid != "":
			_dealt = [cid] + _dealt.filter(func(x): return x != cid).slice(0, 2)
			_fill_start())
	h.add_child(any)
	var beaten := Profile.beaten().size()
	var l := Label.new()
	l.text = "Challenges beaten: %d / %d" % [beaten, Challenges.LIST.size()]
	l.add_theme_color_override("font_color", C_ACCENT)
	h.add_child(l)
	_small(box, "Badges: " + "  ".join(PackedStringArray(Challenges.MILESTONES.map(func(m):
		return "%s %s (%d)" % ["♛" if beaten >= Challenges.milestone_target(m) else "▫", m[0], Challenges.milestone_target(m)]))))


func _marketing_panel() -> void:
	_heading(_side_box, "Marketing")
	_small(_side_box, "Brings more customers. Paid each month while it runs. A bigger shop costs more to advertise: +%d%% for each expansion you own." % int(Data.MARKETING_PER_PLOT * 100))
	for id in Data.MARKETING:
		var m: Dictionary = Data.MARKETING[id]
		var text: String = m["name"] if id == "" else "%s   $%d/month   +%d%% customers" % [m["name"], Game.marketing_cost(id), int(float(m["boost"]) * 100.0)]
		var b := _button(_side_box, text, func(): Game.set_marketing(id); _refresh_side())
		b.toggle_mode = true
		b.set_pressed_no_signal(Game.marketing == id)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_small(_side_box, "\nShowcase a tank (select it) to light it up: appeal x%.1f, $%d/month each." % [Data.SHOWCASE_MULT, Data.SHOWCASE_UPKEEP])
	_small(_side_box, "Customers right now: about %.1fx a plain shop." % world.customer_rate())
	_sales_section()


## Put fish (by species) or shelf products on sale: cheaper, but they sell faster.
func _sales_section() -> void:
	_heading(_side_box, "Sales", 18)
	_small(_side_box, "Too many of something? Put it on sale: it's cheaper, shoppers are likelier to buy it and pick it first, and tanks with fish on sale show a red SALE sign. Takes effect straight away.")
	# Fish: every species in a display tank, holding tank or storage, with how many are grown.
	var counts := {}
	var by_stars := {}
	var pools: Array = [Game.fish_storage]
	for o in world.objects():
		if o is Tank and not o.in_hall() and not o.is_breeding():
			pools.append(o.fish)
	for pool in pools:
		for f in pool:
			if FishData.is_adult(f):
				counts[f["species"]] = int(counts.get(f["species"], 0)) + 1
				by_stars[int(f["stars"])] = int(by_stars.get(int(f["stars"]), 0)) + 1
	for s in Game.sales:
		if not s.begins_with("p:") and not s.begins_with("s:") and not counts.has(s):
			counts[s] = 0
	if counts.is_empty():
		_small(_side_box, "No grown fish to put on sale yet.")
	_heading(_side_box, "Fish by species", 15)
	for s in counts:
		_sale_row("%s  (%d grown)" % [Data.SPECIES[s]["name"], counts[s]], s)
	_heading(_side_box, "Fish by star level", 15)
	_small(_side_box, "Every species at that star level. If a fish is on two sales, the bigger one counts. 4★ and 5★ fish still only go with your OK.")
	for st in range(1, 6):
		_sale_row("%s fish  (%d grown)" % [Data.stars_text(st), int(by_stars.get(st, 0))], "s:%d" % st)
	_heading(_side_box, "Shelf products", 15)
	var any := false
	for id in Data.PRODUCTS:
		var n := int(Game.stockroom.get(id, 0))
		for o in world.objects():
			if o is Shelf:
				n += o.units_of(id)
		if n <= 0 and Game.sale_pct("p:" + id) == 0:
			continue
		any = true
		_sale_row("%s  (%d in stock)" % [Data.PRODUCTS[id]["name"], n], "p:" + id)
	if not any:
		_small(_side_box, "Nothing in stock.")


func _sale_row(text: String, key: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_side_box.add_child(row)
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if Game.sale_pct(key) > 0:
		l.add_theme_color_override("font_color", C_BAD)
	row.add_child(l)
	var pick := _dropdown()
	pick.focus_mode = Control.FOCUS_NONE
	var opts := [0, 10, 25, 50]
	for pct in opts:
		pick.add_item("Full price" if pct == 0 else "%d%% off" % pct)
		if pct == Game.sale_pct(key):
			pick.select(pick.item_count - 1)
	pick.item_selected.connect(func(i):
		Game.set_sale(key, opts[i])
		Game.add_log("sale", "Set %s to %s" % [text.split("  (")[0], "full price" if opts[i] == 0 else "%d%% off" % opts[i]])
		world.objects_changed()
		_refresh_side())
	row.add_child(pick)


func _reports_panel() -> void:
	_heading(_side_box, "Reports")
	if Game.history.is_empty():
		_small(_side_box, "Your first monthly report comes at the end of %s." % Game.MONTHS[Game.month])
	_small(_side_box, "This month so far: %d customers, %d fish and %d supplies sold." % [
		Game.stats["customers"], Game.stats["fish_sold"], Game.stats["items_sold"]])
	var mix: Array = []
	for t in Data.CUSTOMER_TYPES:
		var n := int(Game.stats.get("ct_" + t, 0))
		if n > 0:
			mix.append("%d %s" % [n, String(Data.CUSTOMER_TYPES[t]["name"]).to_lower()])
	if not mix.is_empty():
		var ml := _small(_side_box, "Who came in: " + ", ".join(PackedStringArray(mix)) + ".")
		ml.tooltip_text = "\n".join(PackedStringArray(Data.CUSTOMER_TYPES.values().map(func(t): return "%s: %s" % [t["name"], t["desc"]])))
	if int(Game.stats.get("unhappy", 0)) > 0:
		_heading(_side_box, "Why %d customers left unhappy this month" % int(Game.stats["unhappy"]), 15)
		var rows: Array = []
		for k in Game.UNHAPPY_REASONS:
			var n := int(Game.stats.get("why_" + k, 0))
			if n > 0:
				rows.append([n, k])
		rows.sort_custom(func(a, b): return a[0] > b[0])
		for r in rows:
			_small(_side_box, "%d × %s  (%s)" % [r[0], Game.UNHAPPY_REASONS[r[1]], Game.UNHAPPY_TIPS[r[1]]])
	if int(Game.stats.get("helped", 0)) > 0:
		_small(_side_box, "Shop Assistants pointed %d shoppers to what they wanted this month ($%d commission)." % [int(Game.stats["helped"]), int(Game.stats.get("commission", 0))])
	_popular_fish()
	for i in range(Game.history.size() - 1, -1, -1):
		var r: Dictionary = Game.history[i]
		_button(_side_box, "%s   profit $%s" % [r["title"], _commas(int(r["profit"]))], _show_report.bind(r))


## Reports: which species shoppers ask for and buy, against what's in the display tanks, so
## you know what to breed and stock more of.
func _popular_fish() -> void:
	_heading(_side_box, "Popular fish", 16)
	var month_tab: bool = _pop_scope == "month"
	var tabs := HBoxContainer.new()
	_side_box.add_child(tabs)
	for t in [["month", "This month"], ["all", "All time"]]:
		var b := _button(tabs, t[1], func():
			_pop_scope = t[0]
			_refresh_side())
		b.toggle_mode = true
		b.set_pressed_no_signal(_pop_scope == t[0])
	var src: Dictionary = Game.stats if month_tab else Game.totals
	var on_show := {}
	for o in world.objects():
		if o is Tank and o.has_for_sale():
			for f in o.fish:
				if FishData.is_adult(f) and Data.for_sale(f):
					on_show[f["species"]] = int(on_show.get(f["species"], 0)) + 1
	var missed: Dictionary = Game.stats.get("missed_species", {}) if month_tab else {}
	var rows: Array = []
	for s in Data.SPECIES:
		var want := int(src.get("want_" + s, 0))
		var sold := int(src.get("sold_" + s, 0))
		if want + sold + int(on_show.get(s, 0)) > 0:
			rows.append([s, want, sold, int(missed.get(s, 0)), int(on_show.get(s, 0))])
	if rows.is_empty():
		_small(_side_box, "No fish shoppers yet.")
		return
	rows.sort_custom(func(a, b): return a[1] + a[2] > b[1] + b[2])
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 10)
	_side_box.add_child(grid)
	for h in ["Species", "Asked", "Sold", "Missed" if month_tab else "", "In tanks"]:
		var l := _cell(grid, h)
		l.add_theme_color_override("font_color", C_ACCENT)
	for r in rows:
		_cell(grid, Data.SPECIES[r[0]]["name"])
		_cell(grid, str(r[1]))
		_cell(grid, str(r[2]))
		var m := _cell(grid, str(r[3]) if month_tab else "")
		if r[3] > 0:
			m.add_theme_color_override("font_color", C_BAD)
		var st := _cell(grid, str(r[4]))
		if r[4] == 0 and r[1] > 0:
			st.add_theme_color_override("font_color", C_BAD)
	_small(_side_box, "Asked: shoppers who came in wanting that kind. Missed: left without finding it. In tanks: grown fish for sale right now.")
	# Advice: the most-asked kinds that are short in the tanks.
	var short: Array = rows.filter(func(r): return r[1] > 0 and r[4] < maxi(2, r[1] / 4))
	if not short.is_empty():
		var names: Array = short.slice(0, 3).map(func(r): return Data.SPECIES[r[0]]["name"])
		var tip := _small(_side_box, "Stock up on: " + ", ".join(PackedStringArray(names)) + " (asked for, but few in the tanks).")
		tip.add_theme_color_override("font_color", C_ACCENT)
	# Best-selling varieties.
	var vs: Array = []
	for k in src:
		if String(k).begins_with("soldv_"):
			vs.append([String(k).substr(6), int(src[k])])
	if not vs.is_empty():
		vs.sort_custom(func(a, b): return a[1] > b[1])
		var parts: Array = []
		for v in vs.slice(0, 5):
			var sv: PackedStringArray = String(v[0]).split(":")
			parts.append("%s %d" % [FishData.full_name({"species": sv[0], "variety": sv[1] if sv.size() > 1 else ""}, Data.SPECIES[sv[0]]["name"]), v[1]])
		_small(_side_box, "Best sellers: " + ", ".join(PackedStringArray(parts)))


## A small, unwrapped table cell.
func _cell(parent: Control, text: String) -> Label:
	var l := _small(parent, text)
	l.custom_minimum_size.x = 0
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


# --- Selected object ---------------------------------------------------------------------

func _refresh_selection() -> void:
	if _sel_panel.visible and _popup_open(_sel_box):
		_sel_dirty = true
		return
	_sel_dirty = false
	var obj: Node = world.tool.selected
	if obj == null or not is_instance_valid(obj):
		_sel_panel.visible = false
		_place_toasts()
		return
	_sel_panel.visible = true
	_place_toasts()
	_clear(_sel_box)
	_heading(_sel_box, obj.display_name())
	var info := Label.new()
	info.name = "Info"
	info.text = obj.info_text()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sel_box.add_child(info)
	var row := HBoxContainer.new()
	_sel_box.add_child(row)
	_button(row, "Move", func(): world.tool.start_move(obj))
	_button(row, "Turn", func(): world.tool._turn(obj))
	_button(row, "Sell ($%d)" % obj.refund(), func(): world.sell(obj))
	if obj is Tank:
		_tank_section(obj)
	elif obj is Shelf:
		_shelf_section(obj)
	elif obj is BowlShelf:
		_bowl_section(obj)
	elif obj is StoragePool:
		var mb := _button(_sel_box, "Move fish out of storage", func(): _open_storage())
		mb.custom_minimum_size.y = 34
		_open_storage.call_deferred()


## Fish > Storage in the side panel (pick a tank under Send to, then Move).
func _open_storage() -> void:
	_fish_tab = "Storage"
	if _side.visible and _side_mode == "fish":
		_refresh_side()
	else:
		_open("fish")


func _bowl_section(shelf: Node) -> void:
	_heading(_sel_box, "Retired fish (%d/%d)" % [shelf.retired.size(), shelf.capacity()], 16)
	for f in shelf.retired:
		var r := _card(_sel_box)
		r.add_child(_fish_pic(f))
		var l := Label.new()
		l.text = "%s\nRetired %s" % [Data.fish_label(f), Game.date_of(int(f.get("retired_day", 0)))]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(l)
		_button(r, "Archive", func():
			world.archive_fish(int(f["id"]))
			_refresh_selection())


func _tank_section(tank: Node) -> void:
	# Clean it yourself: for when there's no Fish Keeper (or they're busy elsewhere).
	# Always shown (the panel isn't rebuilt as the water gets dirty; the Water line above is).
	if not tank.in_hall():
		var cl := _button(_sel_box, "Clean this tank yourself", func():
			if tank.dirt < 1.0:
				toast("%s is already clean" % tank.display_name())
				return
			tank.clean()
			toast("You cleaned %s" % tank.display_name())
			_update_alerts()
			_refresh_selection())
		cl.custom_minimum_size.y = 34
		cl.tooltip_text = "Scrub the glass and change the water now. A Fish Keeper (Staff) does this for you."
	if tank.issue != "" and not tank.callout:
		var d: Dictionary = Data.ISSUES[tank.issue]
		var who: String = Data.STAFF[d["fixer"]]["name"]
		var cb := _button(_sel_box, "Call out a %s: $%d (fixed tomorrow)" % [who, d["callout"]], func():
			tank.call_out()
			_refresh_selection())
		cb.disabled = not Game.can_afford(int(d["callout"]))
	if not tank.is_breeding() and not tank.is_holding() and not tank.in_hall() and not tank.is_showfish():
		var sc := CheckButton.new()
		sc.text = "Showcase ($%d/month)" % Data.SHOWCASE_UPKEEP
		sc.button_pressed = tank.showcase
		sc.toggled.connect(func(on):
			tank.set_showcase(on)
			world.objects_changed()
			_refresh_selection())
		_sel_box.add_child(sc)
		_auto_stock_ui(tank)
	if not tank.is_holding() and not tank.in_hall():
		var th := _dropdown()
		th.focus_mode = Control.FOCUS_NONE
		var ids: Array = Data.TANK_THEMES.keys()
		for id in ids:
			var t: Dictionary = Data.TANK_THEMES[id]
			var price := "" if int(t["cost"]) == 0 or Game.owned_themes.has(id) else "  ($%d)" % t["cost"]
			th.add_item("Decoration: %s%s" % [t["name"], price])
			if id == tank.theme:
				th.select(th.item_count - 1)
		th.item_selected.connect(func(i):
			tank.set_theme(ids[i])
			_refresh_selection())
		_sel_box.add_child(th)
		_small(_sel_box, Data.TANK_THEMES[tank.theme]["desc"])
		_small(_sel_box, "Each decoration is bought once, then free to switch to in any tank.")
	if tank.can_paint():
		_heading(_sel_box, "Paint (free)", 16)
		_swatches(_sel_box, tank.paint_color, func(html):
			tank.set_paint(html)
			_refresh_selection(), "Usual colour")
	if tank.is_keep():
		_keep_ui(tank)
	if tank.is_star():
		_star_ui(tank)
	if tank.is_breeding():
		_button(_sel_box, "Breeding forecast", func(): _breeding_forecast(tank))
	if tank.is_holding() and not tank.fish.is_empty():
		_heading(_sel_box, "Move fish from this tank", 16)
		var mine := _filtered_storage(_sel_box, tank.fish)
		if not mine.is_empty():
			_bulk_fish_actions(mine, _sel_box, tank)
	# A holding tank sends fish on (above) rather than taking them in; a Timeout Tank does both.
	var takes_in: bool = not tank.is_holding() or tank.is_timeout()
	var pool := _fish_pool(tank) if takes_in else []
	if takes_in:
		_heading(_sel_box, "Add from storage, holding and display tanks" if tank.is_breeding() else "Add from storage and holding tanks", 16)
	# A breeding tank with fish in it: only show mates for them (same species; the other sex
	# while the tank has only one sex). A tick box shows everything again.
	if tank.is_breeding() and not tank.fish.is_empty():
		var kinds := {}
		var sexes := {}
		for g in tank.fish:
			kinds[g["species"]] = true
			sexes[g.get("sex", "m")] = true
		var want_sex := ""
		if sexes.size() == 1 or tank.is_pair():
			want_sex = "f" if sexes.has("m") else "m"
		var mc := CheckBox.new()
		mc.text = "Only mates for these (%s%s)" % [", ".join(PackedStringArray(kinds.keys().map(func(k): return Data.SPECIES[k]["name"]))),
			"" if want_sex == "" else (" ♀" if want_sex == "f" else " ♂")]
		mc.button_pressed = _breed_match
		mc.tooltip_text = "Only list fish that can breed with the ones already in this tank (same species, and the other sex while it has only one)"
		mc.toggled.connect(func(on):
			_breed_match = on
			_refresh_selection())
		_sel_box.add_child(mc)
		if _breed_match:
			pool = pool.filter(func(f): return kinds.has(f["species"]) and (want_sex == "" or f.get("sex", "m") == want_sex))
	if pool.is_empty() and takes_in:
		var matching: bool = tank.is_breeding() and not tank.fish.is_empty() and _breed_match and not _fish_pool(tank).is_empty()
		_small(_sel_box, "No fish that can breed with these in storage or holding tanks. Untick the box to see every fish." if matching else "No fish in storage or holding tanks. Order fish or breed them.")
	var full: bool = tank.fish.size() >= tank.capacity()
	var sorted: Array = _filtered_storage(_sel_box, pool) if takes_in and not pool.is_empty() else []
	# Fish waiting in a New Variety or Top Stars Tank come first: they're why you're here.
	var special := func(f):
		var h: Node = _holder_of(f)
		return h != null and (h.is_finds() or h.is_top())
	var firsts: Array = sorted.filter(special)
	if not firsts.is_empty():
		sorted = firsts + sorted.filter(func(f): return not special.call(f))
	# Breeding tank (with no sort picked): fish that can breed here first, then most stars,
	# then best traits.
	if tank.is_breeding() and _flt.sort == "" and not sorted.is_empty():
		var fit := func(f): return 1 if _can_breed_in(tank, f) else 0
		sorted.sort_custom(func(a, b):
			if fit.call(a) != fit.call(b):
				return fit.call(a) > fit.call(b)
			if int(a["stars"]) != int(b["stars"]):
				return int(a["stars"]) > int(b["stars"])
			return Genetics.quality(a) > Genetics.quality(b))
	if not sorted.is_empty():
		var room: int = tank.capacity() - tank.fish.size()
		var n := mini(room, sorted.size())
		var label := "Tank is full" if full else "Put in all matching (%d of %d, room for %d)" % [n, sorted.size(), room]
		var all_btn := _button(_sel_box, label, func():
			var moved := _move_to_tank(sorted, tank)
			toast("Moved %d fish into the %s" % [moved, _tank_name(tank)])
			_refresh_selection())
		all_btn.disabled = full
	_heading(_sel_box, "In this tank (%d/%d)" % [tank.fish.size(), tank.capacity()], 16)
	_small(_sel_box, "Click a fish's picture for a closer look.")
	# Holding and Order tanks: pick a tank (breeding tanks first), then Move fish into it.
	var dest: Node = _send_to_pick(tank) if tank.is_holding() and not tank.fish.is_empty() else null
	var send := func(list: Array):
		if dest == null or not is_instance_valid(dest):
			return
		var moved := _move_to_tank(list, dest)
		if moved == 0 and dest.is_pair():
			toast("A Star Breeding Tank takes one male and one female of the same species")
		elif moved == 0:
			toast("The %s is full" % _tank_name(dest))
		else:
			toast("Moved %d fish into the %s" % [moved, _tank_name(dest)])
		_refresh_selection()
	var dest_room: int = dest.capacity() - dest.fish.size() if dest != null else 0
	# Display and breeding tanks: one tap parks a fish in the (first) Keep Tank set to nothing.
	var timeout: Node = null
	if not tank.is_holding() and not tank.in_hall():
		for o in world.objects():
			if o is Tank and o.is_timeout():
				timeout = o
				break
	var priced: bool = not (tank.is_breeding() or tank.is_holding() or tank.in_hall())
	var one_in := func(f):
		var r := _card(_sel_box)
		r.add_child(_fish_pic(f))
		var price: String = "\n$%d" % tank.price_of(f) if priced and FishData.is_adult(f) else ""
		_tip(_wrap_label(r, Data.fish_label(f) + _traits_line(f) + price), f)
		if dest != null:
			var out: Dictionary = _swap_out(dest, f)
			if not out.is_empty():
				var sb := _button(r, "Swap\ninto #%d" % dest.number, func(): _move_fish(int(f["id"]), dest, false))
				sb.tooltip_text = "%s comes out of %s and this one goes in" % [Data.fish_label(out), dest.display_name()]
			else:
				var mb := _button(r, "Move\nto #%d" % dest.number, func(): send.call([f]))
				mb.disabled = dest_room <= 0 or not dest.accepts(f)
		elif timeout != null:
			var tb := _button(r, "Time-\nout", func():
				var got: Dictionary = tank.remove_fish(int(f["id"]))
				if not got.is_empty() and not timeout.add_fish(got):
					tank.add_fish(got)
				world.objects_changed()
				Game.fish_changed.emit()
				toast("Moved to the %s" % _tank_name(timeout))
				_refresh_selection())
			tb.tooltip_text = "Park it in Keep Tank #%d while you decide" % timeout.number
			tb.disabled = timeout.fish.size() >= timeout.capacity()
		_button(r, "Take\nout", func():
			toast(_take_out(tank, [int(f["id"])]))
			_refresh_selection()).tooltip_text = "Into a holding tank with room (or storage if none)"
	var pile_in := func(r, fs):
		if dest != null:
			var males: Array = fs.filter(func(x): return x.get("sex", "m") == "m")
			var females: Array = fs.filter(func(x): return x.get("sex", "m") != "m")
			for grp in [[males, "♂"], [females, "♀"]]:
				if grp[0].is_empty():
					continue
				var one: Dictionary = grp[0][0]
				if not _swap_out(dest, one).is_empty():
					_button(r, "Swap 1 %s into #%d" % [grp[1], dest.number], func(): _move_fish(int(one["id"]), dest, false))
				else:
					_button(r, "Move 1 %s to #%d" % [grp[1], dest.number], func(): send.call([one])).disabled = dest_room <= 0 or not dest.accepts(one)
			if not dest.is_pair():
				_button(r, "Move all to #%d" % dest.number, func(): send.call(fs)).disabled = dest_room <= 0
		_button(r, "Take out 1", func():
			toast(_take_out(tank, [int(fs[0]["id"])]))
			_refresh_selection())
		_button(r, "Take out all", func():
			toast(_take_out(tank, fs.map(func(g): return int(g["id"]))))
			_refresh_selection())
	_pile_rows(_sel_box, tank.fish.duplicate(), null, _refresh_selection, one_in, pile_in)
	if not sorted.is_empty():
		_heading(_sel_box, "Matching fish", 16)
	var put_in := func(list: Array):
		_move_to_tank(list, tank)
		_refresh_selection()
		if tank.is_breeding():
			_breeding_forecast(tank)
	var one_match := func(f):
		var r := _card(_sel_box)
		r.add_child(_fish_pic(f, tank))
		var hold: Node = _holder_of(f)
		var where: String = "\n(in %s)" % hold.display_name() if hold != null else "\n(in storage: Fish > Storage)"
		if tank.is_breeding() and not _can_breed_in(tank, f):
			where += "  ·  can't breed with these"
		_tip(_wrap_label(r, Data.fish_label(f) + _traits_line(f) + where), f)
		var b := _button(r, "Put\nin", func(): put_in.call([f]))
		b.disabled = full
	var pile_match := func(r, fs):
		if tank.is_breeding():  # the best one of the pile goes in first
			fs = fs.duplicate()
			fs.sort_custom(func(a, b): return Genetics.quality(a) > Genetics.quality(b))
		var males: Array = fs.filter(func(x): return x.get("sex", "m") == "m")
		var females: Array = fs.filter(func(x): return x.get("sex", "m") != "m")
		if not males.is_empty() and not females.is_empty():
			_button(r, "Put in 1 ♂", func(): put_in.call([males[0]])).disabled = full
			_button(r, "Put in 1 ♀", func(): put_in.call([females[0]])).disabled = full
		else:
			_button(r, "Put in 1", func(): put_in.call([fs[0]])).disabled = full
		_button(r, "Put in all", func(): put_in.call(fs)).disabled = full
	_pile_rows(_sel_box, sorted, tank, _refresh_selection, one_match, pile_match, _flt.sort != "")


## The "Send to" drop-down over a holding or Order Tank's fish: breeding tanks first (pair
## tanks, then regular), then display tanks. Returns the picked tank, or null if there's none.
func _send_to_pick(from: Node, box: Control = null, refresh: Callable = Callable()) -> Node:
	if box == null:
		box = _sel_box
	if not refresh.is_valid():
		refresh = _refresh_selection
	var breeders: Array = []
	var displays: Array = []
	var holders: Array = []
	for o in world.objects():
		if o is Tank and o != from and not o.is_order():
			if o.is_breeding() or o.is_timeout():
				breeders.append(o)
			elif o.is_holding():
				holders.append(o)
			else:
				displays.append(o)
	# Star Breeding Tanks first, then the rest.
	var rank := func(t): return (0 if t.is_star() else 1) * 1000 + t.number
	breeders.sort_custom(func(a, b): return rank.call(a) < rank.call(b))
	displays.sort_custom(func(a, b): return a.number < b.number)
	holders.sort_custom(func(a, b): return a.number < b.number)
	var tanks: Array = breeders + displays + holders
	if tanks.is_empty():
		_small(box, "Build a breeding tank (Tanks) to move fish into.")
		return null
	if not tanks.has(_send_to):
		_send_to = null
		for t in tanks:
			if t.fish.size() < t.capacity():
				_send_to = t
				break
		if _send_to == null:
			_send_to = tanks[0]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	var l := Label.new()
	l.text = "Send to:"
	row.add_child(l)
	var pick := _dropdown()
	pick.focus_mode = Control.FOCUS_NONE
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.clip_text = true
	pick.fit_to_longest_item = false
	pick.custom_minimum_size.x = 120
	for t in tanks:
		var room: int = t.capacity() - t.fish.size()
		var inside := ""
		if t.is_pair() and not t.fish.is_empty():
			inside = ", has " + ", ".join(PackedStringArray(t.fish.map(func(g): return "♂" if g.get("sex", "m") == "m" else "♀")))
		pick.add_item("%s (%s%s)" % [t.display_name(), "full" if room <= 0 else "room for %d" % room, inside])
		if t == _send_to:
			pick.select(pick.item_count - 1)
	pick.item_selected.connect(func(i):
		_send_to = tanks[i]
		refresh.call())
	row.add_child(pick)
	return _send_to


## Filter drop-downs (species, variety, stars, sex, age) above a storage list, shared by
## the Fish panel and a selected tank. Returns the matching stored fish, sorted.
func _filtered_storage(box: Control, source: Array = []) -> Array:
	if source.is_empty():
		source = Game.fish_storage
	if source.is_empty():
		return []
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 4)
	box.add_child(flow)
	var species: Array = []
	var varieties: Array = []
	for f in source:
		if not species.has(f["species"]):
			species.append(f["species"])
	if not species.has(_flt.species):
		_flt.species = ""
	for f in source:
		if f["species"] == _flt.species and not varieties.has(f["variety"]):
			varieties.append(f["variety"])
	if not varieties.has(_flt.variety):
		_flt.variety = ""
	var sp_opts := [["All species", ""]]
	for s in species:
		sp_opts.append([Data.SPECIES[s]["name"], s])
	_filter_pick(flow, "species", sp_opts)
	if _flt.species != "":
		var v_opts := [["All varieties", ""]]
		for v in varieties:
			v_opts.append([FishData.variety(_flt.species, v)["name"], v])
		_filter_pick(flow, "variety", v_opts)
	_filter_pick(flow, "stars", [["Any stars", 0], ["1★", 1], ["2★", 2], ["3★", 3], ["4★", 4], ["5★", 5]])
	_filter_pick(flow, "sex", [["♂ and ♀", ""], ["♂ only", "m"], ["♀ only", "f"]])
	_filter_pick(flow, "age", [["Any age", ""], ["Adults", "adult"], ["Fry", "fry"]])
	var sort_opts := [["Usual order", ""]]
	for k in Genetics.TRAITS:
		sort_opts.append(["Most %s first" % Genetics.TRAITS[k], k])
	_filter_pick(flow, "sort", sort_opts)
	var out := source.filter(_passes_filter)
	if _flt.sort != "":
		# Biggest stat first, one fish per row; fry (stats still hidden) go last.
		out.sort_custom(func(a, b): return _trait_of(a, _flt.sort) > _trait_of(b, _flt.sort))
	else:
		out.sort_custom(func(a, b): return _fish_sort(a) < _fish_sort(b))
	if out.is_empty():
		_small(box, "No fish match these filters.")
	return out


func _filter_pick(parent: Control, key: String, opts: Array) -> void:
	var ob := _dropdown()
	ob.fit_to_longest_item = false
	for o in opts:
		ob.add_item(o[0])
		ob.set_item_metadata(ob.item_count - 1, o[1])
		if o[1] == _flt[key]:
			ob.select(ob.item_count - 1)
	ob.item_selected.connect(func(i):
		_flt[key] = ob.get_item_metadata(i)
		if key == "species":
			_flt.variety = ""
		_refresh_side()
		_refresh_selection())
	parent.add_child(ob)


## One trait of a fish for sorting; fry count as -1 since their traits are still hidden.
func _trait_of(f: Dictionary, k: String) -> int:
	if not FishData.is_adult(f):
		return -1
	return int(Genetics.ensure_traits(f)[k])


func _passes_filter(f: Dictionary) -> bool:
	if _flt.species != "" and f["species"] != _flt.species:
		return false
	if _flt.variety != "" and f["variety"] != _flt.variety:
		return false
	if int(_flt.stars) > 0 and int(f["stars"]) != int(_flt.stars):
		return false
	if _flt.sex != "" and f.get("sex", "m") != _flt.sex:
		return false
	if _flt.age == "adult" and not FishData.is_adult(f):
		return false
	if _flt.age == "fry" and FishData.is_adult(f):
		return false
	return true


## Moves fish from storage into a tank until it's full. Returns how many went in.
func _move_to_tank(list: Array, tank: Node) -> int:
	var moved := 0
	for f in list:
		if tank.fish.size() >= tank.capacity():
			break
		if not tank.accepts(f):
			continue
		var holder: Node = _holder_of(f)
		if holder == tank:
			continue
		var got: Dictionary = holder.remove_fish(int(f["id"])) if holder != null else Game.take_stored_fish(int(f["id"]))
		if got.is_empty():
			continue
		if tank.add_fish(got):
			moved += 1
			if tank.is_star():
				got["star_pin"] = true
			if not tank.is_breeding() and not tank.is_holding():
				got.erase("new_find")
		elif holder != null:
			holder.add_fish(got)
		else:
			Game.store_fish(got)
	if moved > 0:
		Game.add_log("fish", "You moved %d fish into %s" % [moved, tank.display_name()])
		world.objects_changed()
		Game.fish_changed.emit()
	return moved


## Star Breeding Tank: pick the breed and stars, and the keeper who tends it.
## Keep Tank: what it collects by itself.
func _keep_ui(tank: Node) -> void:
	_heading(_sel_box, "Collects by itself", 16)
	var jobs: Array = Data.KEEP_JOBS.keys()
	var ob := _dropdown()
	ob.focus_mode = Control.FOCUS_NONE
	for j in jobs:
		ob.add_item(Data.KEEP_JOBS[j]["label"])
		if j == tank.keep_job:
			ob.select(ob.item_count - 1)
	ob.item_selected.connect(func(i):
		tank.set_keep_job(jobs[i])
		_refresh_selection())
	_sel_box.add_child(ob)


func _star_ui(tank: Node) -> void:
	_heading(_sel_box, "Star breeding", 16)
	_small(_sel_box, "Put a ♂ and ♀ of one species in yourself, or pick a breed and the lowest star rating: the tank then fills itself with the best ♂ and ♀ you own that match (from storage and holding tanks). The button below also takes from every Keep Tank. Its fry go to the holding tank.")
	var want: Dictionary = tank.star_want
	var species: Array = Data.SPECIES.keys().filter(func(s): return FishData.VARIETIES.has(s))
	var sp := _dropdown()
	sp.focus_mode = Control.FOCUS_NONE
	sp.add_item("Choose a breed…")
	for s in species:
		sp.add_item(Data.SPECIES[s]["name"])
		if want.get("species", "") == s:
			sp.select(sp.item_count - 1)
	sp.item_selected.connect(func(i):
		tank.star_want = {} if i == 0 else {"species": species[i - 1], "variety": "", "stars": int(want.get("stars", 0))}
		tank.star_fill(true)
		_refresh_selection())
	_sel_box.add_child(sp)
	if want.is_empty():
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_sel_box.add_child(row)
	var vids: Array = FishData.VARIETIES[want["species"]].keys().filter(func(v): return Genetics.is_unlocked(want["species"], v, Game.unlocked))
	var vb := _dropdown()
	vb.focus_mode = Control.FOCUS_NONE
	vb.add_item("Any variety")
	for v in vids:
		vb.add_item(FishData.variety(want["species"], v)["name"])
		if want.get("variety", "") == v:
			vb.select(vb.item_count - 1)
	vb.item_selected.connect(func(i):
		tank.star_want["variety"] = "" if i == 0 else vids[i - 1]
		tank.star_fill(true)
		_refresh_selection())
	row.add_child(vb)
	var stb := _dropdown()
	stb.focus_mode = Control.FOCUS_NONE
	stb.add_item("Any stars")
	for s in range(1, 6):
		stb.add_item("%d★ or better" % s)
	stb.select(clampi(int(want.get("stars", 0)), 0, 5))
	stb.item_selected.connect(func(i):
		tank.star_want["stars"] = i
		tank.star_fill(true)
		_refresh_selection())
	row.add_child(stb)
	# Who's in it now, or what's missing.
	for sex in ["m", "f"]:
		var cur: Array = tank.fish.filter(func(g): return g.get("sex", "m") == sex)
		if cur.is_empty():
			_small(_sel_box, "No matching %s in storage or your holding tanks yet." % ("male ♂" if sex == "m" else "female ♀"))
	_button(_sel_box, "Put in the best pair I own", func():
		var n: int = tank.star_fill(true, true)
		toast("Moved %d fish in" % n if n > 0 else "Already the best pair you own")
		_refresh_selection())
	# The keeper who tends it.
	var keepers: Array = Game.staff.filter(func(s): return s["role"] == "keeper")
	var kb := _dropdown()
	kb.focus_mode = Control.FOCUS_NONE
	kb.fit_to_longest_item = false
	kb.clip_text = true
	kb.add_item("Keeper: nobody assigned")
	for k in keepers:
		var others: Array = world.objects().filter(func(o): return o is Tank and o != tank and o.is_star() and o.tender == int(k["id"]))
		kb.add_item("Keeper: %s%s" % [k["name"], "  (also tends %s)" % others[0].display_name() if not others.is_empty() else ""])
		if int(k["id"]) == tank.tender:
			kb.select(kb.item_count - 1)
	kb.item_selected.connect(func(i):
		tank.tender = -1 if i == 0 else int(keepers[i - 1]["id"])
		if tank.tender >= 0:
			tank.star_fill(true)
		_refresh_selection())
	_sel_box.add_child(kb)
	if keepers.is_empty():
		_small(_sel_box, "Hire a Fish Keeper (Staff) to tend this tank.")
	elif tank.tender_info().is_empty():
		_small(_sel_box, "Assign a keeper and they look after this tank first: they clean it whenever it gets even a little dirty (clean water gives every brood its best chance), and every day they swap in a better ♂ or ♀ as soon as you own one.")
	else:
		_small(_sel_box, "%s looks after this tank first: they keep the water spotless, and every day they swap in a better ♂ or ♀ as soon as you own one." % tank.tender_info()["name"])


## Fish that can be moved into `target`: everything in storage plus the fish in holding tanks
## (never breeding tanks, display tanks or the Hall of Fame), leaving out the target itself.
func _fish_pool(target: Node = null) -> Array:
	var pool: Array = Game.fish_storage.duplicate()
	for o in world.holding_tanks():
		if o != target:
			pool.append_array(o.fish)
	# A breeding tank can also take grown fish out of the display tanks.
	if target != null and target.is_breeding():
		for o in _display_tanks():
			if o != target:
				pool.append_array(o.fish.filter(func(f): return FishData.is_adult(f)))
	return pool


## Whether `f` could breed in `tank`: grown, and (if it has fish) the same species, and the
## other sex while it has only one sex (or it's a Star Breeding Tank).
func _can_breed_in(tank: Node, f: Dictionary) -> bool:
	if not FishData.is_adult(f):
		return false
	if tank.fish.is_empty():
		return true
	var sexes := {}
	for g in tank.fish:
		if g["species"] != f["species"]:
			return false
		sexes[g.get("sex", "m")] = true
	if sexes.size() == 1 or tank.is_pair():
		return not sexes.has(f.get("sex", "m"))
	return true


## Showroom-style display tanks (not breeding, holding, show-fish or Hall of Fame tanks).
func _display_tanks() -> Array:
	return world.objects().filter(func(o): return o is Tank and o.def["kind"] == "tank" and not o.is_holding() \
		and not o.is_showfish() and not o.in_hall())


## The tank a fish is swimming in (holding or display), or null if it's in storage.
func _holder_of(f: Dictionary) -> Node:
	var id := int(f["id"])
	for o in world.holding_tanks() + _display_tanks():
		if o.fish.any(func(x): return int(x["id"]) == id):
			return o
	return null


## Fish panel: move the filtered fish into a chosen tank, or sell them to the market.
func _bulk_fish_actions(list: Array, box: Control = null, from: Node = null, to: Node = null) -> void:
	if box == null:
		box = _side_box
	if to != null and is_instance_valid(to):
		# A tank's already picked (Storage's Send to): one button moves them all there.
		var room: int = to.capacity() - to.fish.size()
		var mb := _button(box, "Move all %d listed to #%d (room for %d)" % [list.size(), to.number, maxi(room, 0)], func():
			var moved := _move_to_tank(list, to)
			if moved == 0 and to.is_pair():
				toast("A Star Breeding Tank takes one male and one female of the same species")
			else:
				toast("Moved %d fish into the %s" % [moved, _tank_name(to)])
			_refresh_side()
			_refresh_selection())
		mb.disabled = room <= 0
		list = list.duplicate()
		from = null
		_bulk_sell(list, box)
		return
	var tanks: Array = []
	for o in world.objects():
		if o is Tank and o != from and not o.in_hall():
			# Display tanks first, then breeding and holding tanks (from a holding tank: breeding
			# tanks first). Full ones are listed, greyed out.
			var later: bool = (o.is_holding() or not o.is_breeding()) if from != null and from.is_holding() else (o.is_breeding() or o.is_holding())
			if later:
				tanks.append(o)
			else:
				tanks.push_front(o)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	if tanks.is_empty():
		_small(row, "Every tank is full.")
	else:
		var pick := _dropdown()
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.clip_text = true
		pick.fit_to_longest_item = false
		pick.custom_minimum_size.x = 120
		var first_free := -1
		for tk in tanks:
			var room: int = tk.capacity() - tk.fish.size()
			pick.add_item("%s (%s)" % [_tank_name(tk), "full" if room <= 0 else "room for %d" % room])
			pick.set_item_disabled(pick.item_count - 1, room <= 0)
			if room > 0 and first_free < 0:
				first_free = pick.item_count - 1
		if first_free >= 0:
			pick.select(first_free)
		row.add_child(pick)
		var mv := _button(row, "Move %d" % list.size(), func():
			var tk: Node = tanks[pick.selected]
			var moved := _move_to_tank(list, tk)
			if moved == 0 and tk.is_pair():
				toast("A Star Breeding Tank takes one male and one female of the same species")
			else:
				toast("Moved %d fish into the %s" % [moved, _tank_name(tk)])
			_refresh_side()
			_refresh_selection())
		mv.disabled = first_free < 0
		if first_free < 0:
			mv.tooltip_text = "Every tank is full"
	if from != null:
		return  # selling to the market is from storage only
	_bulk_sell(list, box)


func _bulk_sell(list: Array, box: Control) -> void:
	var adults := list.filter(func(f): return FishData.is_adult(f) and int(f.get("ribbon", 0)) == 0)
	if adults.is_empty():
		return
	var total := 0
	for f in adults:
		total += Data.market_buy_price(f)
	var sell := _button(box, "Sell %d matching adults to the market ($%s)" % [adults.size(), _commas(total)], func(): pass)
	sell.tooltip_text = "Fry and show winners are never sold. Click twice to confirm."
	sell.pressed.connect(func():
		if not sell.has_meta("armed"):
			sell.set_meta("armed", true)
			sell.text = "Click again to sell %d fish for $%s" % [adults.size(), _commas(total)]
			sell.add_theme_color_override("font_color", C_BAD)
			return
		var res: Array = Game.sell_many_to_market(adults)
		toast("Sold %d fish to the market for $%s" % [res[0], _commas(res[1])])
		_refresh_side())


## Pop-up: who is in the breeding tank, how well they'll spawn, and what the babies may be.
func _breeding_forecast(tank: Node) -> void:
	_clear(_modal)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_modal.add_child(v)
	_heading(v, "Breeding forecast", 22)
	var p: Dictionary = tank.breeding_plan()
	var parents := GridContainer.new()
	parents.columns = 6
	v.add_child(parents)
	for f in tank.fish:
		var cell := VBoxContainer.new()
		cell.add_child(_fish_pic(f, null, Vector2(76, 44)))
		var l := Label.new()
		l.text = "%s\n%s" % [FishData.full_name(f, Data.SPECIES[f["species"]]["name"]), Data.stars_text(int(f["stars"])) if FishData.is_adult(f) else "fry"]
		l.add_theme_font_size_override("font_size", 12)
		cell.add_child(l)
		parents.add_child(cell)
	if p["ok"]:
		var info := Label.new()
		info.text = "%d ♂ : %d ♀  →  %d brood%s of %d-%d fry every %d days" % [p["males"].size(), p["females"].size(), p["broods"],
			"" if p["broods"] == 1 else "s", Genetics.BROOD_SIZE.x, Genetics.BROOD_SIZE.y, tank.breed_every()]
		info.add_theme_color_override("font_color", C_GOOD)
		v.add_child(info)
	_small(v, p["note"])
	if p["ok"]:
		# Average the baby odds over every mother x father pairing.
		var total := {}
		var pairs := 0
		var lo := 5
		var hi := 1
		for mo in p["females"]:
			for fa in p["males"]:
				pairs += 1
				for o in Genetics.odds(p["species"], mo["variety"], fa["variety"], Game.unlocked):
					total[o[0]] = float(total.get(o[0], 0.0)) + float(o[1])
				var avg := roundi((float(mo["stars"]) + float(fa["stars"])) * 0.5)
				lo = mini(lo, maxi(1, avg - 1))
				hi = maxi(hi, mini(5, avg + 1))
		_heading(v, "Possible babies (%d★ to %d★)" % [lo, hi], 16)
		var rows: Array = []
		var unknown_mut := 0.0
		for k in total:
			var kv: Dictionary = FishData.variety(p["species"], k)
			if kv["kind"] == "mutation" and not Game.discovered.has(p["species"] + ":" + k):
				unknown_mut += float(total[k]) / pairs
			else:
				rows.append([k, float(total[k]) / pairs])
		if unknown_mut > 0.0:
			rows.append(["?mutation", unknown_mut])
		rows.sort_custom(func(a, b): return a[1] > b[1])
		var flow := GridContainer.new()
		flow.columns = 5
		v.add_child(flow)
		for r in rows:
			var cell := VBoxContainer.new()
			cell.custom_minimum_size.x = 96
			var vk: Dictionary = {"name": "", "kind": "mutation"} if r[0] == "?mutation" else FishData.variety(p["species"], r[0])
			var known: bool = r[0] != "?mutation" and (vk["kind"] == "common" or Game.discovered.has(p["species"] + ":" + r[0]))
			if known:
				cell.add_child(FishIcon.make({"species": p["species"], "variety": r[0], "sex": "m", "stars": 3}, Vector2(76, 44)))
			else:
				var q := Label.new()
				q.text = "?"
				q.add_theme_font_size_override("font_size", 26)
				q.custom_minimum_size = Vector2(76, 44)
				cell.add_child(q)
			var l := Label.new()
			var pct := float(r[1]) * 100.0
			l.text = "%s\n%s%%" % [vk["name"] if known else ("A mutation" if vk["kind"] == "mutation" else "Something new!"),
				("%.1f" % pct) if pct < 10.0 else str(roundi(pct))]
			l.add_theme_font_size_override("font_size", 12)
			cell.add_child(l)
			flow.add_child(cell)
	_small(v, "Clean water gives better odds of a higher star rating. Babies are 50/50 male or female.")
	var ok := _button(v, "Close", func(): _modal.visible = false)
	ok.custom_minimum_size.y = 36
	_pop(_modal)


## A fish's picture you can click for a closer look (`for_tank`: the tank being filled,
## so the close-up offers it first).
func _fish_pic(f: Dictionary, for_tank: Node = null, size: Vector2 = Vector2(58, 34)) -> Control:
	var icon := FishIcon.make(f, size)
	icon.mouse_filter = Control.MOUSE_FILTER_STOP
	icon.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	icon.tooltip_text = _fish_tip(f) + "\n\nClick for a closer look"
	var id := int(f["id"])
	icon.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_fish_details(id, for_tank))
	return icon


## What the symbols on a fish mean, for its hover tip.
func _fish_tip(f: Dictionary) -> String:
	var lines: Array = []
	var t: Dictionary = Genetics.ensure_traits(f)
	lines.append("%s  %d star%s: quality %d (Size %d, Fins %d, Colour %d)" % [Data.stars_text(int(f["stars"])), int(f["stars"]),
		"" if int(f["stars"]) == 1 else "s", int(round(Genetics.quality(f))), int(t["size"]), int(t["fins"]), int(t["colour"])])
	lines.append("♂  male" if f.get("sex", "m") == "m" else "♀  female")
	if not FishData.is_adult(f):
		lines.append("Fry: grows up in %d days" % (FishData.ADULT_AGE - int(f.get("age", 0))))
	if int(f.get("ribbon", 0)) > 0:
		lines.append("✿  show ribbon%s: placed in the top three %d time%s" % ["" if int(f["ribbon"]) == 1 else "s", int(f["ribbon"]), "" if int(f["ribbon"]) == 1 else "s"])
	if f.get("fav", false):
		lines.append("♥  favourite: never sold (un-favourite it in its close-up)")
	elif not Data.for_sale(f):
		lines.append("⚑  kept back: customers can't buy it")
	if f.get("new_find", false):
		lines.append("✦  new: a variety you'd never bred before")
	if FishData.is_adult(f) and FishData.days_left(f) <= FishData.OLD_WARN_DAYS:
		lines.append("⚠  getting old: %d days left" % FishData.days_left(f))
	if String(f.get("nick", "")) != "":
		lines.append("“%s”: its name" % f["nick"])
	return "\n".join(PackedStringArray(lines))


## Give a fish's text the same hover tip as its picture.
func _tip(c: Control, f: Dictionary) -> Control:
	c.tooltip_text = _fish_tip(f)
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	return c


## Where a fish is: [fish, tank] (tank null when it's in storage), or [] if it's gone.
func _find_fish(id: int) -> Array:
	for f in Game.fish_storage:
		if int(f["id"]) == id:
			return [f, null]
	for o in world.objects():
		if o is Tank:
			for f in o.fish:
				if int(f["id"]) == id:
					return [f, o]
		elif o is BowlShelf:
			for f in o.retired:
				if int(f["id"]) == id:
					return [f, o]
	return []


## "Medium Tank #4 (showroom)": every tank has its own number, shown over it in the shop.
func _tank_name(tank: Node) -> String:
	return "%s (%s)" % [tank.display_name(), L.room_name(tank.room())]


## Pop-up: a big picture of the fish, everything about it, and where it can go.
func _fish_details(id: int, for_tank: Node = null) -> void:
	var found := _find_fish(id)
	if found.is_empty():
		_modal.visible = false
		return
	var f: Dictionary = found[0]
	var home: Node = found[1]
	var sp: Dictionary = Data.SPECIES[f["species"]]
	var v: Dictionary = FishData.variety(f["species"], f.get("variety", ""))
	var adult := FishData.is_adult(f)
	var fname := FishData.full_name(f, sp["name"])
	_clear(_modal)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_modal.add_child(box)
	_heading(box, ("“%s”  " % f["nick"] if String(f.get("nick", "")) != "" else "") + fname, 24)
	if Game.has_perk("name_tags"):
		var nick := LineEdit.new()
		nick.placeholder_text = "Give this fish a name (Name Tags perk)"
		nick.text = String(f.get("nick", ""))
		nick.max_length = 18
		nick.text_changed.connect(func(t): f["nick"] = t.strip_edges())
		box.add_child(nick)
	var pic_bg := PanelContainer.new()
	pic_bg.theme_type_variation = "CardPanel"
	box.add_child(pic_bg)
	pic_bg.add_child(FishIcon.make(f, Vector2(500, 250)))
	var stars := Label.new()
	stars.text = Data.stars_text(int(f["stars"])) if adult else "Fry"
	stars.add_theme_font_size_override("font_size", 26)
	stars.add_theme_color_override("font_color", C_ACCENT)
	stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(stars)
	# Traits (hidden on fry, like the stars).
	if adult:
		var t: Dictionary = Genetics.ensure_traits(f)
		var tr := HBoxContainer.new()
		tr.alignment = BoxContainer.ALIGNMENT_CENTER
		tr.add_theme_constant_override("separation", 14)
		box.add_child(tr)
		for k in Genetics.TRAITS:
			var col := VBoxContainer.new()
			col.add_theme_constant_override("separation", 0)
			tr.add_child(col)
			var tl := Label.new()
			tl.text = "%s %d" % [Genetics.TRAITS[k], int(t[k])]
			tl.add_theme_font_size_override("font_size", 13)
			if int(t[k]) >= Genetics.PERFECT:
				tl.add_theme_color_override("font_color", C_ACCENT)
			col.add_child(tl)
			var bar := ProgressBar.new()
			bar.show_percentage = false
			bar.custom_minimum_size = Vector2(110, 6)
			bar.value = float(t[k])
			col.add_child(bar)
		var q := Label.new()
		q.text = "Quality %d%s" % [int(round(Genetics.quality(f))), "  ✦ perfect!" if Genetics.is_perfect(f) else ""]
		q.add_theme_font_size_override("font_size", 13)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(q)
	if f.has("parents"):
		_small(box, "Parents: " + String(f["parents"]))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	box.add_child(grid)
	var kind := "Common"
	if v["kind"] == "recipe":
		kind = "Bred variety (generation %d)" % int(v.get("gen", 1))
	elif v["kind"] == "mutation":
		kind = "Mutation"
	var age := int(f.get("age", 0))
	var sells := "Not until it's grown"
	var retired: bool = home != null and home is BowlShelf
	var in_hall: bool = home != null and (retired or home.in_hall())
	if retired:
		sells = "Retired: never for sale"
	elif in_hall:
		sells = "Not for sale (Hall of Fame)"
	elif adult:
		sells = "$%d" % (home.price_of(f) if home != null and not home.is_breeding() and not home.is_holding() else Data.fish_price(f))
		if f.get("fav", false):
			sells = "Never: a favourite ♥"
		elif not Data.for_sale(f):
			sells += "  ·  kept back ⚑ (customers can't buy it)"
	var life := ""
	if retired:
		life = ", retired on %s: never grows old" % Game.date_of(int(f.get("retired_day", 0)))
	elif in_hall:
		life = ", never grows old (Hall of Fame)"
	elif adult:
		var left := FishData.days_left(f)
		life = (", %d days left" % left) + ("  ⚠ old!" if left <= FishData.OLD_WARN_DAYS else "")
	var origin := "Bought from the market"
	match String(f.get("origin", "")):
		"grand":
			origin = "Won at a Grand Show (a newly unlocked variety)"
		"prize":
			origin = "A show prize"
		_:
			if v["kind"] == "mutation":
				origin = "Won at a show"  # the market never sells these
	if f.get("bred", false):
		origin = "Bred in your shop" + (" (generation %d)" % int(f["gen"]) if int(f.get("gen", 0)) > 0 else "")
	var rows := [
		["Species", sp["name"]],
		["Variety", "%s  ·  %s" % [v["name"] if v["name"] != "" else "Normal", kind]],
		["Sex", "Male ♂" if f.get("sex", "m") == "m" else "Female ♀"],
		["Quality", "%d of 5 stars" % int(f["stars"])],
		["Age", ("%d days%s" % [age, life]) if adult else ("%d days, grows up in %d" % [age, FishData.ADULT_AGE - age])],
		["Sells for", sells],
		["Market price", ("$%d to buy one like it, pays $%d for this one" % [Data.wholesale_price(f["species"], f.get("variety", ""), int(f["stars"])), Data.market_buy_price(f)])
			if Game.market_varieties(f["species"]).has(f.get("variety", "")) and int(f["stars"]) <= 3
			else "Can't be bought: you can only breed one. Pays $%d for this one" % Data.market_buy_price(f)],
		["Where from", origin],
		["Show ribbons", str(int(f.get("ribbon", 0)))],
		["Now in", "Storage (back room)" if home == null else _tank_name(home)],
	]
	for row in rows:
		var k := Label.new()
		k.text = row[0]
		k.add_theme_color_override("font_color", C_MUTED)
		grid.add_child(k)
		var val := Label.new()
		val.text = row[1]
		grid.add_child(val)
	if retired:
		_small(box, "Retired fish stay in their bowl for good. Archive it to free the bowl (it's kept in the Fish panel's Retired list).")
		var rrow := HBoxContainer.new()
		rrow.add_theme_constant_override("separation", 10)
		box.add_child(rrow)
		_button(rrow, "Archive", func():
			world.archive_fish(id)
			_modal.visible = false
			_refresh_selection()
			_refresh_side())
		var rclose := _button(rrow, "Close", func(): _modal.visible = false)
		rclose.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rclose.custom_minimum_size.y = 36
		_pop(_modal)
		return
	# Where it can go: the tank being filled first, then the rest.
	var tanks: Array = []
	if for_tank != null and is_instance_valid(for_tank) and for_tank != home:
		tanks.append(for_tank)
	for o in world.objects():
		if o is Tank and o != home and not tanks.has(o):
			tanks.append(o)
	_heading(box, "Put it in a tank", 16)
	if tanks.is_empty():
		_small(box, "No other tanks yet. Build one from the Build menu.")
	var list := GridContainer.new()
	list.columns = 2
	box.add_child(list)
	for t in tanks:
		var full: bool = t.fish.size() >= t.capacity()
		var out: Dictionary = _swap_out(t, f)
		var label := "%s  %d/%d%s" % [_tank_name(t), t.fish.size(), t.capacity(), "  full" if full else ""]
		if not out.is_empty():
			label = "%s  swap for its %s" % [_tank_name(t), "♂" if out.get("sex", "m") == "m" else "♀"]
		var b := _button(list, label, func():
			_move_fish(id, t))
		b.disabled = full and out.is_empty()
		if not out.is_empty():
			b.tooltip_text = "%s comes out and %s goes in its place" % [Data.fish_label(out), Data.fish_label(f)]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	box.add_child(row2)
	if home != null:
		_button(row2, "Take out", func():
			_after_fish_move(_take_out(home, [id]), id)).tooltip_text = "Into a holding tank with room (or storage if none)"
	elif adult and not f.get("fav", false):
		_button(row2, "Sell to the market ($%d)" % Data.market_buy_price(f), func():
			var got := Game.sell_to_market(id)
			toast("%s sold to the market for $%d" % [fname, got])
			_modal.visible = false
			_refresh_side())
	if Game.can_enter(f) and Game.show_entry.is_empty() and (home == null or (home is Tank and not home.in_hall())):
		var eb := _button(row2, "Enter it in the show", func():
			if home == null:
				Game.enter_show(Game.take_stored_fish(id))
			else:
				Game.enter_show(home.remove_fish(id), home.number)
				world.objects_changed()
			_modal.visible = false
			_refresh_side())
		if home != null:
			eb.tooltip_text = "It goes back to %s after the show" % home.display_name()
	var fv := _button(row2, "♥ Favourite" if f.get("fav", false) else "♡ Favourite", func():
		f["fav"] = not f.get("fav", false)
		toast("%s is %s" % [fname, "a favourite ♥: it can't be sold" if f["fav"] else "no longer a favourite"])
		Game.add_log("fish", "%s %s" % [fname, "made a favourite" if f["fav"] else "un-favourited"])
		Game.fish_changed.emit()
		world.objects_changed()
		_fish_details(id, for_tank))
	fv.tooltip_text = "A favourite can't be sold: not to customers, the market, branches, or auto-stock. Click again to un-favourite."
	if f.get("fav", false):
		fv.add_theme_color_override("font_color", C_PINK)
	if adult and home is Tank and not home.is_breeding() and not home.is_holding() and not home.in_hall() and not f.get("fav", false):
		var kb := _button(row2, "Put up for sale" if not Data.for_sale(f) else "Keep (not for sale) ⚑", func():
			f["keep"] = Data.for_sale(f)
			toast("%s is %s" % [fname, "kept back: customers can't buy it" if f["keep"] else "for sale again"])
			Game.fish_changed.emit()
			_fish_details(id, for_tank))
		kb.tooltip_text = "Show winners are kept back from customers unless you put them up for sale"
	if Game.can_retire(f):
		var rb := _button(row2, "Retire ♛", func(): _confirm_retire(id))
		if world.free_bowls() <= 0:
			rb.disabled = true
			rb.tooltip_text = "Build a Fish Bowl Shelf in the showroom or Hall of Fame (or archive a retired fish)"
		else:
			rb.tooltip_text = "Retire this show winner to a fish bowl on display, for good"
	var close := _button(row2, "Close", func(): _modal.visible = false)
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close.custom_minimum_size.y = 36
	_pop(_modal)


## Retiring is for good, so ask first.
func _confirm_retire(id: int) -> void:
	var found := _find_fish(id)
	if found.is_empty():
		return
	var f: Dictionary = found[0]
	_clear(_modal)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_modal.add_child(box)
	_heading(box, "Retire %s?" % FishData.full_name(f, Data.SPECIES[f["species"]]["name"]), 22)
	box.add_child(FishIcon.make(f, Vector2(300, 150)))
	_small(box, "%s  ·  %d show ribbon%s" % [Data.stars_text(int(f["stars"])), int(f.get("ribbon", 0)), "" if int(f.get("ribbon", 0)) == 1 else "s"])
	_small(box, "It moves to a fish bowl on display for good: it never grows old, never needs feeding and its bowl never needs cleaning. It can't breed, be sold or come back out (you can archive it later).")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	_button(row, "Retire it", func():
		if world.retire_fish(id):
			toast("Retired to a fish bowl on display")
		_modal.visible = false
		_refresh_selection()
		_refresh_side())
	var no := _button(row, "Not yet", func(): _fish_details(id))
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	no.custom_minimum_size.y = 36
	_pop(_modal)


## Fish panel > Best fish: your best fish of each breed, wherever they are.
func _best_panel() -> void:
	_heading(_side_box, "Best fish")
	_small(_side_box, "Your best fish of each breed, from storage and every tank. Rank by quality (the average of Size, Fins and Colour), or by one stat to find a fish to breed that stat into your line. Click a picture to see it up close.")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_side_box.add_child(row)
	var species: Array = Data.SPECIES.keys().filter(func(s): return FishData.VARIETIES.has(s))
	var sp := _dropdown()
	sp.focus_mode = Control.FOCUS_NONE
	sp.add_item("All breeds")
	for s in species:
		sp.add_item(Data.SPECIES[s]["name"])
		if _best_species == s:
			sp.select(sp.item_count - 1)
	sp.item_selected.connect(func(i):
		_best_species = "" if i == 0 else species[i - 1]
		_refresh_side())
	row.add_child(sp)
	var bv := CheckBox.new()
	bv.text = "Each variety"
	bv.button_pressed = _best_by_variety
	bv.toggled.connect(func(on):
		_best_by_variety = on
		_refresh_side())
	row.add_child(bv)
	var ad := CheckBox.new()
	ad.text = "Adults only"
	ad.button_pressed = _best_adults
	ad.toggled.connect(func(on):
		_best_adults = on
		_refresh_side())
	row.add_child(ad)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	_side_box.add_child(row2)
	var rank_keys: Array = [""] + Genetics.TRAITS.keys()
	var rk := _dropdown()
	rk.focus_mode = Control.FOCUS_NONE
	for k in rank_keys:
		rk.add_item("Rank by quality" if k == "" else "Rank by %s" % Genetics.TRAITS[k])
		if k == _best_rank:
			rk.select(rk.item_count - 1)
	rk.item_selected.connect(func(i):
		_best_rank = rank_keys[i]
		_refresh_side())
	row2.add_child(rk)
	var sex_keys := ["", "m", "f"]
	var sx := _dropdown()
	sx.focus_mode = Control.FOCUS_NONE
	for i in 3:
		sx.add_item(["♂ and ♀", "♂ only", "♀ only"][i])
		if sex_keys[i] == _best_sex:
			sx.select(i)
	sx.item_selected.connect(func(i):
		_best_sex = sex_keys[i]
		_refresh_side())
	row2.add_child(sx)
	var score := func(f: Dictionary) -> float:
		return Genetics.quality(f) if _best_rank == "" else float(Genetics.ensure_traits(f)[_best_rank])
	# Every fish you have, and where it is.
	var all: Array = []
	for f in Game.fish_storage:
		all.append([f, null])
	for o in world.objects():
		if o is Tank and not o.in_hall():
			for f in o.fish:
				all.append([f, o])
	var groups := {}
	for pair in all:
		var f: Dictionary = pair[0]
		if (_best_species != "" and f["species"] != _best_species) or (_best_adults and not FishData.is_adult(f)):
			continue
		if _best_sex != "" and f.get("sex", "m") != _best_sex:
			continue
		var key: String = f["species"] + (":" + String(f["variety"]) if _best_by_variety else "")
		if not groups.has(key):
			groups[key] = []
		groups[key].append(pair)
	if groups.is_empty():
		_small(_side_box, "No fish to show.")
	var keys: Array = groups.keys()
	keys.sort()
	var top := (1 if _best_by_variety else 3) if _best_rank == "" else 5
	for key in keys:
		var list: Array = groups[key]
		list.sort_custom(func(a, b): return score.call(a[0]) > score.call(b[0]))
		var f0: Dictionary = list[0][0]
		var title: String = Data.SPECIES[f0["species"]]["name"] if not _best_by_variety else FishData.full_name({"species": f0["species"], "variety": f0["variety"]}, Data.SPECIES[f0["species"]]["name"])
		_heading(_side_box, "%s  (%d)" % [title, list.size()], 15)
		for i in mini(top, list.size()):
			var f: Dictionary = list[i][0]
			var home: Node = list[i][1]
			var t: Dictionary = Genetics.ensure_traits(f)
			var r := _card(_side_box)
			r.add_child(_fish_pic(f))
			var stats: Array = []
			for k in Genetics.TRAITS:
				# The stat you're ranking by is in capitals so it stands out.
				var nm: String = Genetics.TRAITS[k].to_upper() if k == _best_rank else Genetics.TRAITS[k]
				stats.append("%s %d%s" % [nm, int(t[k]), "✦" if int(t[k]) >= Genetics.PERFECT else ""])
			var l := _wrap_label(r, "%s  %s\n%s  (quality %d)\n%s" % [Data.fish_label(f), "♂" if f.get("sex", "m") == "m" else "♀",
				" · ".join(stats), int(round(Genetics.quality(f))), "In storage" if home == null else "In " + _tank_name(home)])
			_tip(l, f)


func _retired_panel() -> void:
	_heading(_side_box, "Retired show winners")
	_small(_side_box, "Any adult fish that placed 1st, 2nd or 3rd at a show can retire to a fish bowl on display for good. It never ages or needs care, and customers who see it want that kind of fish. Archive one to free its bowl.")
	# Who could retire now: show placers in storage or in a tank.
	var ready: Array = []
	for f in Game.fish_storage:
		if Game.can_retire(f):
			ready.append([f, null])
	for o in world.objects():
		if o is Tank:
			for f in o.fish:
				if Game.can_retire(f):
					ready.append([f, o])
	var bowls: int = world.free_bowls()
	_heading(_side_box, "Ready to retire (%d)  ·  %d free bowl%s" % [ready.size(), bowls, "" if bowls == 1 else "s"], 16)
	if bowls <= 0:
		_small(_side_box, "No free bowls: build a Fish Bowl Shelf ($%d, Build > Displays, showroom or Hall of Fame) to retire fish." % int(Data.ITEMS["bowl_shelf"]["cost"]))
	if ready.is_empty():
		_small(_side_box, "None yet. Enter a fish in a show (Show panel); one that places in the top three can retire.")
	for pair in ready:
		var f: Dictionary = pair[0]
		var r := _card(_side_box)
		r.add_child(_fish_pic(f))
		var l := Label.new()
		l.text = "%s
%d ribbon%s  ·  %s" % [Data.fish_label(f), int(f.get("ribbon", 0)), "" if int(f.get("ribbon", 0)) == 1 else "s",
			"in storage" if pair[1] == null else "in " + _tank_name(pair[1])]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(l)
		var fid := int(f["id"])
		var rb := _button(r, "Retire ♛", func(): _confirm_retire(fid))
		rb.disabled = bowls <= 0
	_heading(_side_box, "In the bowls", 16)
	var any := false
	for o in world.objects():
		if o is BowlShelf:
			for f in o.retired:
				any = true
				var r := _card(_side_box)
				r.add_child(_fish_pic(f))
				var l := Label.new()
				l.text = "%s\nRetired %s" % [Data.fish_label(f), Game.date_of(int(f.get("retired_day", 0)))]
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				r.add_child(l)
				_button(r, "Archive", func():
					world.archive_fish(int(f["id"]))
					_refresh_side())
	if not any:
		_small(_side_box, "No retired fish yet." + ("" if world.free_bowls() > 0 else " Build a Fish Bowl Shelf (showroom or Hall of Fame) first."))
	_heading(_side_box, "Archive (%d)" % Game.retired_archive.size(), 16)
	if Game.retired_archive.is_empty():
		_small(_side_box, "Archived fish are listed here.")
	for f in Game.retired_archive:
		var r := _card(_side_box)
		r.add_child(FishIcon.make(f))
		var l := Label.new()
		l.text = "%s\nRetired %s, archived %s" % [Data.fish_label(f), Game.date_of(int(f.get("retired_day", 0))), Game.date_of(int(f.get("archived_day", 0)))]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(l)


## In a pair tank (Pair or Star Breeding Tank) that can't take `f` as it is: the fish of the
## same sex that would make way for it, or {} if a swap doesn't help.
func _swap_out(t: Node, f: Dictionary) -> Dictionary:
	if not (t is Tank) or not t.is_pair() or t.fish.has(f) or t.accepts(f):
		return {}
	var same: Array = t.fish.filter(func(g): return g.get("sex", "") == f.get("sex", ""))
	if same.is_empty():
		return {}
	var others: Array = t.fish.filter(func(g): return g != same[0])
	if others.any(func(g): return g["species"] != f["species"] or g.get("sex", "") == f.get("sex", "")):
		return {}
	return same[0]


func _move_fish(id: int, to: Node, details: bool = true) -> void:
	var found := _find_fish(id)
	if found.is_empty():
		return
	var f: Dictionary = found[0]
	var out: Dictionary = _swap_out(to, f)
	if out.is_empty() and to.fish.size() >= to.capacity():
		return
	var got: Dictionary = Game.take_stored_fish(id) if found[1] == null else found[1].remove_fish(id)
	if got.is_empty():
		return
	var swapped := ""
	if not out.is_empty():
		# The fish making way goes where the new one came from (else a holding tank, else storage).
		var gone: Dictionary = to.remove_fish(int(out["id"]))
		var put := "storage"
		if found[1] != null and found[1].add_fish(gone):
			put = found[1].display_name()
		else:
			for h in world.open_holding_tanks():
				if h != to and h.fish.size() < h.capacity() and h.add_fish(gone):
					put = h.display_name()
					break
			if put == "storage":
				Game.store_fish(gone)
		swapped = "; %s went to %s" % [Data.fish_label(gone), "storage" if put == "storage" else "the " + put]
	if not to.add_fish(got):
		Game.store_fish(got)
		return
	if to.is_star():
		got["star_pin"] = true  # you chose it: the tank's auto-fill leaves it be
	if not to.is_breeding() and not to.is_holding():
		got.erase("new_find")
	var msg := "%s moved to %s%s" % [FishData.full_name(f, Data.SPECIES[f["species"]]["name"]), _tank_name(to), swapped]
	Game.add_log("fish", msg)
	world.objects_changed()
	Game.fish_changed.emit()
	if details:
		_after_fish_move(msg, id)
	else:
		toast(msg)
		_refresh_selection()
		_refresh_side()


## "Take out": fish go into your holding tanks (ones with room, not the tank they came from),
## and only into storage when no holding tank has room. Returns a message saying where.
func _take_out(from: Node, ids: Array) -> String:
	var tanks: Array = world.open_holding_tanks().filter(func(t): return t != from)
	var where := {}
	for fid in ids:
		var f: Dictionary = from.remove_fish(int(fid))
		if f.is_empty():
			continue
		var put := "storage"
		for t in tanks:
			if t.fish.size() < t.capacity() and t.add_fish(f):
				put = t.display_name()
				break
		if put == "storage":
			Game.store_fish(f)
		where[put] = int(where.get(put, 0)) + 1
	world.objects_changed()
	Game.fish_changed.emit()
	var parts: Array = []
	for k in where:
		parts.append("%d to %s" % [where[k], "storage" if k == "storage" else "the " + k])
	var msg := "Took out %s" % ", ".join(PackedStringArray(parts)) if not parts.is_empty() else "Nothing to take out"
	Game.add_log("fish", "%s (from %s)" % [msg, from.display_name()])
	return msg


func _after_fish_move(msg: String, id: int) -> void:
	toast(msg)
	_refresh_selection()
	_refresh_side()
	_fish_details(id)


## Pop-up: a show award up close (a slowly turning 3D view you can read) and its details.
func show_award(a: Dictionary) -> void:
	_clear(_modal)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_modal.add_child(box)
	_heading(box, WallAward.kind_name(a), 22)
	var stage := PanelContainer.new()
	stage.theme_type_variation = "CardPanel"
	box.add_child(stage)
	var pics := HBoxContainer.new()
	pics.alignment = BoxContainer.ALIGNMENT_CENTER
	pics.add_theme_constant_override("separation", 40)
	stage.add_child(pics)
	for pair in [[WallAward.wall_sprite(a), "On the wall"], [WallAward.cabinet_sprite(a), "In the trophy cabinet"]]:
		var col := VBoxContainer.new()
		pics.add_child(col)
		var pic := TextureRect.new()
		pic.texture = load(WallAward.SPRITE % pair[0])
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(230, 300) if pair[1] == "On the wall" else Vector2(150, 300)
		col.add_child(pic)
		var cap := Label.new()
		cap.text = pair[1]
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.add_theme_color_override("font_color", C_MUTED)
		col.add_child(cap)
	# The engraving on its nameplate.
	var plate := Label.new()
	plate.text = "%s\n%s%s" % [WallAward.title(a), a.get("fish", ""), ("  ·  " + WallAward.date(a)) if WallAward.date(a) != "" else ""]
	plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.add_theme_color_override("font_color", C_GOLD)
	plate.add_theme_font_size_override("font_size", 18)
	box.add_child(plate)
	var close := _button(box, "Close", func(): _modal.visible = false)
	close.custom_minimum_size.y = 36
	_pop(_modal)


## Show a centred pop-up. Wrapped text only knows its height once laid out at its real
## width, so size it again after a couple of frames.
func _pop(p: Control) -> void:
	p.visible = true
	p.move_to_front()
	for i in 3:
		p.reset_size()
		p.size = Vector2(p.custom_minimum_size.x, 0)
		p.reset_size()
		_place_popup(p)
		await get_tree().process_frame


## Centre a pop-up in the space the side panel leaves free, so it never covers the panel's
## buttons (Hire, Build...). On a narrow screen the side panel goes on top instead.
func _place_popup(p: Control) -> void:
	var area := p.get_parent_area_size()
	var left := 0.0
	if _side.visible:
		left = _side.position.x + _side.size.x + 12.0
	var k := _fit_scale(p)
	p.scale = Vector2(k, k)
	var x := left + (area.x - left - p.size.x * k) * 0.5
	x = clampf(x, 0.0, maxf(0.0, area.x - p.size.x * k))
	# Under the top bar if it fits there. One that's taller than the window shrinks to fit.
	var y := (area.y - p.size.y * k) * 0.5
	p.position = Vector2(x, maxf(y, minf(70.0, area.y - 8.0 - p.size.y * k)))
	if _side.visible and x < left:
		_side.move_to_front()


# --- Fish shows ---------------------------------------------------------------------------

func _show_panel() -> void:
	_heading(_side_box, "Fish shows")
	_small(_side_box, "A show every %d days, and every 4th is a Grand Show. The top three win money and a trophy. A win sometimes brings a prize fish too (always at a Grand Show), and the results say if you got one. Winning a Grand Show unlocks the next locked variety of the species you entered (and gives you a pair). Your fish goes back to the tank you entered it from (or to storage, kept off sale ⚑)." % Game.SHOW_EVERY)
	var cls: String = Game.show_class()
	_heading(_side_box, "%s  (day %d, in %d days)" % [Game.show_title(), Game.next_show_day(), maxi(0, Game.next_show_day() - Game.abs_day)], 16)
	_small(_side_box, "Entry: " + Game.SHOW_CLASSES[cls]["desc"] + ". Judges score stars first, then how rare the variety is.")
	_small(_side_box, _rivals_text())
	var auto := CheckButton.new()
	auto.text = "Auto-enter my best stored fish if I haven't entered one"
	auto.button_pressed = Game.auto_enter_shows
	auto.toggled.connect(func(on):
		Game.auto_enter_shows = on
		_update_alerts())
	_side_box.add_child(auto)
	if Game.show_entry.is_empty():
		var pick := Game.show_pick()
		_small(_side_box, "You haven't entered a fish yet." + ((" On show day %s goes in (it's kept out of auto-stock until then)." % Data.fish_label(pick)) if Game.auto_enter_shows and not pick.is_empty() else ""))
	else:
		var r := _card(_side_box)
		r.add_child(FishIcon.make(Game.show_entry))
		var l := Label.new()
		var back_to := int(Game.show_entry.get("show_home", 0))
		l.text = "Your entry:\n%s\n%s%s" % [Data.fish_label(Game.show_entry), _score_text(Game.show_entry),
			("\ngoes back to tank #%d after" % back_to) if back_to > 0 else ""]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(l)
		_button(r, "Withdraw", func():
			Game.withdraw_show()
			_refresh_side())
	# Every fish that can enter, storage and tanks together, best score first.
	var cands := _show_candidates()
	# Underdog Entry only counts a win with a common variety, so let the player list just those.
	var underdog: bool = Game.challenge == "underdog"
	if underdog:
		var cc := CheckBox.new()
		cc.text = "Common varieties only (they count for Underdog Entry)"
		cc.button_pressed = _show_common
		cc.toggled.connect(func(on):
			_show_common = on
			_refresh_side())
		_side_box.add_child(cc)
		if _show_common:
			cands = cands.filter(func(p): return FishData.commons(p[0]["species"]).has(p[0]["variety"]))
	_heading(_side_box, "Eligible fish, best first (%d)" % cands.size(), 16)
	if not cands.is_empty():
		_small(_side_box, "Fish from a tank go back to it after the show.")
	var any := false
	for p in cands.slice(0, 25):
		any = true
		var f: Dictionary = p[0]
		var t: Node = p[1]
		var r := _card(_side_box)
		r.add_child(FishIcon.make(f))
		var l := Label.new()
		l.text = "%s\n%s · %s" % [Data.fish_label(f), _score_text(f), "in storage" if t == null else "in " + t.display_name()]
		if underdog and not _show_common:
			l.text += "  · common ✓" if FishData.commons(f["species"]).has(f["variety"]) else "  · not common"
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		r.add_child(l)
		_button(r, "Enter", func(): _enter_candidate(f, t))
	if not any:
		_small(_side_box, "None yet.")
	if not Game.last_show.is_empty():
		_button(_side_box, "Last show's results", func(): _show_show_result(Game.last_show))


## What the rivals will probably score at the next show.
func _rivals_text() -> String:
	var rr := Game.rival_range()
	return "Rivals will each score between %d and %d. You win a tie." % [rr[0], rr[1]]


## How the judges get a fish's score: "quality 62 + rarity 9 = 71".
func _score_text(f: Dictionary) -> String:
	var p := Game.score_parts(f)
	return "quality %d + rarity %d = %d" % [p[0], p[1], p[2]]


## [fish, tank or null for storage] for every fish that can enter the next show, from
## storage and every tank (not the Hall of Fame), best judges' score first.
func _show_candidates() -> Array:
	var out: Array = []
	for f in Game.fish_storage:
		if Game.can_enter(f):
			out.append([f, null])
	for o in world.objects():
		if o is Tank and not o.in_hall():
			for f in o.fish:
				if Game.can_enter(f):
					out.append([f, o])
	out.sort_custom(func(a, b): return Game.show_score(a[0]) > Game.show_score(b[0]))
	return out


func _enter_candidate(f: Dictionary, t: Node) -> void:
	if t == null:
		Game.enter_show(Game.take_stored_fish(int(f["id"])))
	elif is_instance_valid(t):
		Game.enter_show(t.remove_fish(int(f["id"])), t.number)
		world.objects_changed()
	_refresh_side()


func _show_show_result(r: Dictionary) -> void:
	_clear(_modal)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_modal.add_child(v)
	_heading(v, r["title"], 22)
	var place: int = r["place"]
	var head := Label.new()
	head.text = ["", "♛ You won!", "✪ Second place!", "✪ Third place!"][place] if place <= 3 else "You came %d%s." % [place, "th"]
	head.add_theme_font_size_override("font_size", 20)
	head.add_theme_color_override("font_color", C_ACCENT if place <= 3 else C_TEXT)
	v.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 30)
	v.add_child(grid)
	for i in r["placings"].size():
		var e: Dictionary = r["placings"][i]
		var a := Label.new()
		a.text = "%d. %s" % [i + 1, e["name"]]
		if e["you"]:
			a.add_theme_color_override("font_color", C_GOOD)
		grid.add_child(a)
		var b := Label.new()
		b.text = str(int(e["score"]))
		grid.add_child(b)
	_small(v, "Prize: " + r["prize"])
	var went := String(r.get("home", "storage"))
	if went == "storage":
		_small(v, "Your fish is back in storage, kept off sale ⚑ so it won't be sold. To sell it, open it and click Put up for sale.")
	else:
		_small(v, "Your fish went back to %s." % went)
	var fid := int(r.get("fish_id", -1))
	var fnd := _find_fish(fid) if fid >= 0 else []
	if not fnd.is_empty() and fnd[1] == null and Game.can_retire(fnd[0]):
		var rb := _button(v, "Retire it to the Hall of Fame ♛", func(): _confirm_retire(fid))
		rb.custom_minimum_size.y = 36
		if world.free_bowls() <= 0:
			rb.disabled = true
			rb.tooltip_text = "Build a Fish Bowl Shelf ($%d, Build > Displays) first" % int(Data.ITEMS["bowl_shelf"]["cost"])
			_small(v, "To retire it, build a Fish Bowl Shelf ($%d, Build > Displays) first. You can retire it later from Fish > Retired." % int(Data.ITEMS["bowl_shelf"]["cost"]))
	var ok :=_button(v, "Close", func(): _modal.visible = false)
	ok.custom_minimum_size.y = 36
	_pop(_modal)


## Pop-up when a new show is announced: its class, the best fish you could enter (from
## storage), and Enter / Decide later.
func _next_show_popup() -> void:
	if Game.autoplay or _start.visible:
		return
	_clear(_modal)
	var v := VBoxContainer.new()
	v.name = "NextShow"
	v.add_theme_constant_override("separation", 6)
	_modal.add_child(v)
	var left: int = Game.next_show_day() - Game.abs_day
	_heading(v, "Next show: %s" % Game.show_title(), 22)
	var cls: Dictionary = Game.SHOW_CLASSES[Game.show_class()]
	_small(v, "In %d days (day %d). %s. Prizes $%d / $%d / $%d%s." % [left, Game.next_show_day(), cls["desc"],
		Game.SHOW_PRIZES[0] * (3 if Game.is_grand() else 1), Game.SHOW_PRIZES[1] * (3 if Game.is_grand() else 1),
		Game.SHOW_PRIZES[2] * (3 if Game.is_grand() else 1), "; a win unlocks a new variety" if Game.is_grand() else ""])
	_small(v, _rivals_text())
	var ok := _show_candidates()
	if not Game.show_entry.is_empty():
		_small(v, "Entered now: %s, %s" % [Data.fish_label(Game.show_entry), _score_text(Game.show_entry)])
	if ok.is_empty():
		_small(v, "None of your fish can enter this class yet.")
	else:
		_small(v, "Your best fish for this class (storage and tanks):")
		for p in ok.slice(0, 5):
			var f: Dictionary = p[0]
			var t: Node = p[1]
			var r := _card(v)
			r.add_child(_fish_pic(f))
			var l := Label.new()
			l.text = "%s\n%s · %s" % [Data.fish_label(f), _score_text(f), "in storage" if t == null else "in " + t.display_name()]
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			r.add_child(l)
			_button(r, "Enter", func():
				_enter_candidate(f, t)
				_modal.visible = false)
	var later := _button(v, "Decide later", func(): _modal.visible = false)
	later.custom_minimum_size.y = 36
	_pop(_modal)


# --- Goals and achievements -------------------------------------------------------------------

func _goals_panel() -> void:
	var ch: Dictionary = Game.challenge_def()
	if not ch.is_empty():
		_heading(_side_box, "Challenge: " + ch["name"])
		_small(_side_box, "Difficulty: " + Challenges.stars_text(ch))
		var lost: String = "Lost: %s. You can carry on playing this shop." % Challenges.fail_text(Game.challenge_fail, Game.challenge_def()).to_lower() \
			if Game.challenge_fail != "" else "Out of time. You can carry on playing this shop."
		var state: String = {"won": "Complete! Unlocked: %s." % Challenges.reward_text(ch),
			"failed": lost}.get(Game.challenge_state,
			"%d of %d days left. Reward: %s." % [Game.challenge_days_left(), int(ch["days"]), Challenges.reward_text(ch)])
		_small(_side_box, state)
		for r in Challenges.rules_text(ch):
			_small(_side_box, "Rule: " + r)
		for g in ch["goals"]:
			_goal_bar(g)
			if g[0] == "rainbow_days" and Game.challenge_state == "active":
				var k: int = world.kinds_for_sale()
				var need := int(Game.rule("rainbow_kinds", 12))
				var rl := _small(_side_box, "On sale now: %d kinds (%d needed). This run: %d day%s." % [k, need,
					int(Game.totals.get("rainbow_streak", 0)), "" if int(Game.totals.get("rainbow_streak", 0)) == 1 else "s"])
				rl.add_theme_color_override("font_color", C_GOOD if k >= need else C_ACCENT)
			if g[0] == "perfect_months" and Game.challenge_state == "active":
				var n := int(Game.stats.get("unhappy", 0))
				var l := _small(_side_box, "This month: %d disappointed (%d allowed), %d customers (%d needed)." % [n,
					Game.PERFECT_ALLOWANCE, int(Game.stats.get("customers", 0)), Game.PERFECT_CUSTOMERS])
				l.add_theme_color_override("font_color", C_GOOD if n <= Game.PERFECT_ALLOWANCE else C_ACCENT)
	if not ch.is_empty():
		_heading(_side_box, "Shop goals (bonus)  %s" % ("★".repeat(Game.stars_earned) + "☆".repeat(Goals.STARS.size() - Game.stars_earned)), 16)
		_small(_side_box, "Not needed to win the challenge; they still pay their reward if you reach them.")
	else:
		_heading(_side_box, "Goals  %s" % ("★".repeat(Game.stars_earned) + "☆".repeat(Goals.STARS.size() - Game.stars_earned)))
	for i in Goals.STARS.size():
		var star: Dictionary = Goals.STARS[i]
		var done := i < Game.stars_earned
		_heading(_side_box, "%s %s  (reward $%s)" % ["★" if done else "☆", star["name"], _commas(int(star["reward"]))], 16)
		for g in star["goals"]:
			var have := Game.stat_value(g[0])
			var row := VBoxContainer.new()
			row.add_theme_constant_override("separation", 0)
			_side_box.add_child(row)
			var l := Label.new()
			l.text = "%s  %s / %s" % [Challenges.goal_label(g), _commas(int(minf(have, g[1]))), _commas(int(g[1]))]
			l.add_theme_font_size_override("font_size", 13)
			if have >= float(g[1]):
				l.add_theme_color_override("font_color", C_GOOD)
			row.add_child(l)
			var bar := ProgressBar.new()
			bar.show_percentage = false
			bar.custom_minimum_size.y = 6
			bar.max_value = float(g[1])
			bar.value = clampf(have, 0.0, float(g[1]))
			row.add_child(bar)
	_heading(_side_box, "Achievements  %d / %d" % [Game.achievements_done.size(), Goals.ACHIEVEMENTS.size()], 16)
	for a in Goals.ACHIEVEMENTS:
		var got: bool = Game.achievements_done.has(a[0])
		var l := Label.new()
		l.text = "%s %s: %s" % ["♛" if got else "▫", a[1], a[2]]
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", C_ACCENT if got else C_DIM)
		_side_box.add_child(l)

	var beaten := Profile.beaten().size()
	_heading(_side_box, "Challenges beaten  %d / %d  (every game)" % [beaten, Challenges.LIST.size()], 16)
	for id in Challenges.LIST:
		var c: Dictionary = Challenges.LIST[id]
		var got := Profile.has_beaten(id)
		var l := Label.new()
		var aims: Array = c["goals"].map(func(g): return Challenges.goal_label(g))
		if c.get("survive", false):
			aims.append("last %s" % Challenges.days_text(int(c["days"])))
		l.text = "%s %s (%s): %s  →  %s" % ["♛" if got else "▫", c["name"], "★".repeat(int(c.get("stars", 3))),
			" and ".join(PackedStringArray(aims)), Challenges.reward_text(c)]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 200
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", C_ACCENT if got else C_DIM)
		_side_box.add_child(l)
	for m in Challenges.MILESTONES:
		var got: bool = beaten >= Challenges.milestone_target(m)
		var l := Label.new()
		l.text = "%s %s: beat %d challenges%s" % ["♛" if got else "▫", m[0], Challenges.milestone_target(m),
			"  →  " + Data.ITEMS[m[2]]["name"] if m[2] != "" else ""]
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", C_ACCENT if got else C_DIM)
		_side_box.add_child(l)


## A best-month goal before any month has finished: there's no figure to show yet.
func _no_month_yet(g: Array) -> bool:
	return g[0] == "best_month" and not Game.has_best_month()


## A goal line with a progress bar: [stat, target, text].
func _goal_bar(g: Array, box: Control = null) -> void:
	if box == null:
		box = _side_box
	var have: float = Game.stat_value(g[0])
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	box.add_child(row)
	var l := Label.new()
	l.text = "%s  %s / %s" % [Challenges.goal_label(g), _commas(int(minf(have, g[1]))), _commas(int(g[1]))]
	if _no_month_yet(g):
		l.text = "%s: first month not finished" % Challenges.goal_label(g)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 200
	l.add_theme_font_size_override("font_size", 13)
	if have >= float(g[1]):
		l.add_theme_color_override("font_color", C_GOOD)
	row.add_child(l)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 6
	bar.max_value = float(g[1])
	bar.value = clampf(have, 0.0, float(g[1]))
	row.add_child(bar)
	if g[0] == "perfect_fish" and have < float(g[1]):
		var near := _closest_to_perfect()
		var hint := Label.new()
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.custom_minimum_size.x = 200
		hint.add_theme_font_size_override("font_size", 12)
		hint.add_theme_color_override("font_color", C_DIM)
		hint.text = "No adult fish yet." if near.is_empty() else \
			"Closest so far: %s%s" % [Data.fish_label(near), _traits_line(near)]
		row.add_child(hint)

func _shelf_section(shelf: Node) -> void:
	_small(_sel_box, "Each slot sells one product and holds %d. Changing a slot sends its stock back to the stockroom. Slots on Auto get whatever is needed: something in the stockroom that's on the fewest shelves." % shelf.capacity())
	for i in shelf.slot_count():
		_heading(_sel_box, "Slot %d" % (i + 1), 16)
		var pick := _dropdown()
		pick.focus_mode = Control.FOCUS_NONE
		pick.add_item("Auto (now: %s)" % Data.PRODUCTS[shelf.product(i)]["name"] if shelf.is_auto(i) and shelf.product(i) != "" else "Auto (whatever's needed)")
		pick.set_item_metadata(0, "")
		var ids: Array = Data.PRODUCTS.keys().filter(func(id): return shelf.can_hold(id))
		for k in ids.size():
			var id: String = ids[k]
			pick.add_item("%s  (%d in stockroom)" % [Data.PRODUCTS[id]["name"], int(Game.stockroom.get(id, 0))])
			pick.set_item_metadata(k + 1, id)
			if shelf.product(i) == id and not shelf.is_auto(i):
				pick.select(k + 1)
		pick.item_selected.connect(func(idx):
			shelf.set_product(str(pick.get_item_metadata(idx)), i)
			_refresh_selection())
		_sel_box.add_child(pick)
	# No stockers (or a no-staff challenge): the owner carries stock out by hand.
	if Game.staff_count("stocker") == 0:
		_heading(_sel_box, "Stock it yourself", 16)
		_small(_sel_box, "You have no stockers, so you can carry stock out from the back room yourself.")
		_button(_sel_box, "Stock this shelf from the back room", func():
			var n := _owner_stock([shelf])
			Game.notify.emit("Put %d items on the shelf." % n if n > 0 else "Nothing to add: the shelf is full, or the back room has none of its products.")
			_refresh_selection())
		_button(_sel_box, "Stock every shelf from the back room", func():
			var n := _owner_stock(world.objects().filter(func(o): return o is Shelf))
			Game.notify.emit("Put %d items on the shelves." % n if n > 0 else "Nothing to add: the shelves are full, or the back room has nothing for them.")
			_refresh_selection())


## Fills shelves straight from the stockroom; returns how many items went out.
func _owner_stock(shelves: Array) -> int:
	var n := 0
	for sh in shelves:
		var before: int = sh.total_units()
		sh.fill_now()
		n += sh.total_units() - before
	return n


# --- Report and toasts ---------------------------------------------------------------------

func _show_report(r: Dictionary) -> void:
	_clear(_report)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_report.add_child(v)
	_heading(v, "Monthly report: " + r["title"], 22)
	_small(v, "The game is paused while this is open.")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	v.add_child(grid)
	var rows := [
		["Customers", str(r["customers"])], ["Happy / disappointed", "%d / %d" % [r["happy"], r["unhappy"]]],
		["Gave up at the till", str(r.get("gave_up", 0))],
		["Fish sold", str(r["fish_sold"])], ["Tanks cleaned", str(r.get("tanks_cleaned", 0))], ["Supplies sold", str(r["items_sold"])], ["Fish bred", str(r["fish_bred"])],
		["", ""],
	]
	var names := {"fish_sales": "Fish sales", "supply_sales": "Supply sales", "refunds": "Things sold back",
		"construction": "Building", "supplies": "Supply orders", "fish_orders": "Fish orders", "rent": "Rent",
		"marketing": "Marketing", "showcase": "Showcase upkeep", "wages": "Staff wages", "commission": "Shop Assistant commission", "loans": "Loan money received", "loan_repayments": "Loan repayments", "expansion": "Expansion", "discoveries": "New variety bonuses", "show_prizes": "Show prizes", "goal_rewards": "Goal rewards", "market_sales": "Fish sold to the market", "tank_upkeep": "Tank running costs", "tax": "Business tax", "callouts": "Vet and handyman call-outs", "branch_sales": "Branch shop takings", "branch_costs": "Branch wages and rent", "branch_supplies": "Branch supplies"}
	for k in r["income"]:
		rows.append([names.get(k, k), "+$" + _commas(int(r["income"][k]))])
	for k in r["expenses"]:
		rows.append([names.get(k, k), "-$" + _commas(int(r["expenses"][k]))])
	rows.append(["", ""])
	rows.append(["Profit", ("+$" if int(r["profit"]) >= 0 else "-$") + _commas(absi(int(r["profit"])))])
	rows.append(["Bank balance", "$" + _commas(int(r["balance"]))])
	if int(r.get("debt", 0)) > 0:
		rows.append(["Still owed on loans", "$" + _commas(int(r["debt"]))])
	rows.append(["Reputation", "%d%%" % int(r["reputation"])])
	for row in rows:
		var a := Label.new()
		a.text = row[0]
		grid.add_child(a)
		var b := Label.new()
		b.text = row[1]
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if row[1].begins_with("+"):
			b.add_theme_color_override("font_color", C_GOOD)
		elif row[1].begins_with("-"):
			b.add_theme_color_override("font_color", C_BAD)
		grid.add_child(b)
	var missed: Dictionary = r.get("missed_species", {})
	if not missed.is_empty():
		var keys := missed.keys()
		keys.sort_custom(func(a, b): return missed[a] > missed[b])
		var parts: Array = []
		for k in keys:
			parts.append("%s x%d" % [Data.SPECIES[k]["name"], missed[k]])
		_heading(v, "Customers looked for but couldn't find", 16)
		_small(v, ", ".join(parts) + ". Stock more of these in the showroom tanks.")
	var why_rows: Array = []
	for k in Game.UNHAPPY_REASONS:
		if int(r.get("why_" + k, 0)) > 0:
			why_rows.append("%d %s" % [int(r["why_" + k]), String(Game.UNHAPPY_REASONS[k]).to_lower()])
	if not why_rows.is_empty():
		_heading(v, "Why customers left disappointed", 16)
		_small(v, ", ".join(why_rows) + ".")
	var ok := _button(v, "Carry on  (back to %s)" % ["❚❚", "▶", "▶▶", "▶▶▶"][maxi(1, Game.speed if Game.speed > 0 else _speed_before_report)], func():
		_report.visible = false
		if Game.speed == 0:
			Game.set_speed(_speed_before_report)
		_speed_before_report = 1)
	ok.custom_minimum_size.y = 40
	_report.visible = true
	_report.reset_size()
	_report.position = (_report.get_parent_area_size() - _report.size) * 0.5
	if _start.visible or Game.autoplay:
		return
	if Game.history.size() > 0 and r == Game.history.back():
		if Game.speed > 0:
			_speed_before_report = Game.speed
		Game.set_speed(0)
		ok.text = "Carry on  (back to %s)" % ["❚❚", "▶", "▶▶", "▶▶▶"][_speed_before_report]
		# First steps tuck themselves away after the first month (click to open them again).
		if not Game.steps_minimized and Game.history.size() == 1:
			Game.steps_minimized = true
			_update_steps()


const TOAST_MAX := 4
const TOAST_TIME := 4.5
var _toast_queue: Array[String] = []


## A message at the top of the screen. At most TOAST_MAX at once, each up for TOAST_TIME
## seconds (real time, whatever the game speed); more wait their turn, and the same
## message again just counts up ("x2") on the one showing.
## A shopper wants a 4★+ fish: a card with Sell / Keep it (and the game pauses, if you like).
func _on_sale_asked(req: Dictionary) -> void:
	var c: Node = req["customer"]
	var f: Dictionary = req["fish"]
	if Game.autoplay:
		c.answer_ask.call_deferred(true)  # balance test runs: the test player always sells
		return
	if Game.auto_sell_spares:
		var spare := _spares(f)
		if not spare.is_empty():
			c.answer_ask.call_deferred(true)
			toast("Sold %s for $%d: you still have %d spare like it" % [Data.fish_label(f), int(req["price"]), spare.size()])
			return
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(C_PANEL, 0.97)
	sb.set_corner_radius_all(10)
	sb.border_color = C_ACCENT
	sb.set_border_width_all(2)
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)
	top.add_child(_fish_pic(f))
	var l := Label.new()
	l.text = "A shopper wants to buy your\n%s for $%d\n(in %s)" % [Data.fish_label(f), int(req["price"]), req["tank"].display_name()]
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(l)
	# How many like it you have, so you can decide.
	var own := _ask_counts(f)
	var kind := FishData.full_name({"species": f["species"], "variety": f["variety"]}, Data.SPECIES[f["species"]]["name"])
	var sx := "♂" if f.get("sex", "m") == "m" else "♀"
	var info := _small(v, "You have %d × %d★+ %s, this one included\n♂ %d   ♀ %d   (5★: %d)   ·   spare %s outside breeding tanks: %d\nAll %d★+ %s, any variety: %d" % [
		own["n"], Game.ASK_STARS, kind, own["m"], own["f"], own["five"], sx, _spares(f).size(), Game.ASK_STARS, Data.SPECIES[f["species"]]["name"], own["species"]])
	info.add_theme_font_size_override("font_size", 13)
	if int(own[f.get("sex", "m")]) <= 1:
		var warn := _small(v, "⚠ It's your only %d★+ %s %s." % [Game.ASK_STARS, sx, kind])
		warn.add_theme_color_override("font_color", C_BAD)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	var sell := _button(row, "Sell it ($%d)" % int(req["price"]), func():
		if is_instance_valid(c):
			c.answer_ask(true)
		else:
			_on_sale_ask_done(c))
	sell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var keep := _button(row, "Keep it", func():
		if is_instance_valid(c):
			c.answer_ask(false)
		else:
			_on_sale_ask_done(c))
	keep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pa := CheckBox.new()
	pa.text = "Pause the game when a shopper asks"
	pa.button_pressed = Game.pause_on_ask
	pa.focus_mode = Control.FOCUS_NONE
	pa.add_theme_font_size_override("font_size", 12)
	pa.toggled.connect(func(on): Game.pause_on_ask = on)
	v.add_child(pa)
	var au := CheckBox.new()
	au.text = "Sell without asking when I have a spare (same kind and sex, not in a breeding tank)"
	au.button_pressed = Game.auto_sell_spares
	au.focus_mode = Control.FOCUS_NONE
	au.add_theme_font_size_override("font_size", 12)
	au.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	au.custom_minimum_size.x = 440
	au.toggled.connect(func(on): Game.auto_sell_spares = on)
	v.add_child(au)
	var ko := CheckBox.new()
	ko.text = "Never ask about my only %d★+ one (same kind and sex): shoppers leave it alone" % Game.ASK_STARS
	ko.button_pressed = Game.keep_only_top
	ko.focus_mode = Control.FOCUS_NONE
	ko.add_theme_font_size_override("font_size", 12)
	ko.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ko.custom_minimum_size.x = 440
	ko.toggled.connect(func(on): Game.keep_only_top = on)
	v.add_child(ko)
	_small(v, "Fish of %d★ or more only sell with your OK. No answer by the end of the day: you keep it." % Game.ASK_STARS)
	_asks.add_child(p)
	_ask_cards[c] = p
	if Game.pause_on_ask and Game.speed > 0 and not Game.rule("speed_lock", false):
		if _ask_resume < 0:
			_ask_resume = Game.speed
		Game.set_speed(0)


## Other grown fish you own of `f`'s species, variety and sex at ASK_STARS or better, in
## storage or any tank that isn't a breeding tank (or the Hall of Fame): your spares.
func _spares(f: Dictionary) -> Array:
	var pool: Array = Game.fish_storage.duplicate()
	for o in world.objects():
		if o is Tank and not o.is_breeding() and not o.in_hall():
			pool.append_array(o.fish)
	return pool.filter(func(g): return g != f and int(g["id"]) != int(f["id"]) and g["species"] == f["species"] \
		and g["variety"] == f["variety"] and g.get("sex", "m") == f.get("sex", "m") and FishData.is_adult(g) \
		and int(g["stars"]) >= Game.ASK_STARS)


## Grown fish you own (storage, every tank, the show entry) of `f`'s kind at ASK_STARS or
## better: {n, m, f, five} for its species and variety, and {species} for any variety.
func _ask_counts(f: Dictionary) -> Dictionary:
	var all: Array = Game.fish_storage.duplicate()
	for o in world.objects():
		if o is Tank:
			all.append_array(o.fish)
	if not Game.show_entry.is_empty():
		all.append(Game.show_entry)
	var out := {"n": 0, "m": 0, "f": 0, "five": 0, "species": 0}
	for g in all:
		if g["species"] != f["species"] or not FishData.is_adult(g) or int(g["stars"]) < Game.ASK_STARS:
			continue
		out["species"] += 1
		if g["variety"] != f["variety"]:
			continue
		out["n"] += 1
		out[g.get("sex", "m")] += 1
		if int(g["stars"]) >= 5:
			out["five"] += 1
	return out


## A new fry good enough for the Show Tank: a card to put it in (or swap it for the one there,
## and retire that one if it has ribbons). One card per species; a better fry replaces it.
func _on_show_fry_offer(offer: Dictionary) -> void:
	var f: Dictionary = offer["fish"]
	var old: Dictionary = offer["old"]
	var key := "show:" + String(f["species"])
	if _ask_cards.has(key):
		var was: Node = _ask_cards[key]
		_ask_cards.erase(key)
		if is_instance_valid(was):
			was.queue_free()
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(C_PANEL, 0.97)
	sb.set_corner_radius_all(10)
	sb.border_color = C_GOLD
	sb.set_border_width_all(2)
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)
	top.add_child(_fish_pic(f))
	var l := Label.new()
	var score := int(round(Game.show_score(f)))
	l.text = "★ Show-quality fry born!\n%s (%d★): show score %d\n(rivals score about %d right now)" % [Data.fish_label(f), int(f["stars"]), score, int(offer["bar"])]
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(l)
	var fid := int(f["id"])
	var done := func(msg: String):
		_on_sale_ask_done(key)
		toast(msg if msg != "" else "That fish is gone now")
		_refresh_selection()
		_refresh_side()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	if old.is_empty():
		_small(v, "Put it in your Show Tank? It's kept for shows and never sold.")
		v.add_child(row)
		var b1 := _button(row, "Put it in the Show Tank", func(): done.call(world.accept_show_fry(fid)))
		b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		var oid := int(old["id"])
		var rib := int(old.get("ribbon", 0))
		_small(v, "It beats your show %s, %s (score %d%s). Replace it?" % [Data.SPECIES[f["species"]]["name"].to_lower(), Data.fish_label(old),
			int(round(Game.show_score(old))), "" if rib == 0 else ", %d ribbon%s" % [rib, "" if rib == 1 else "s"]])
		v.add_child(row)
		if Game.can_retire(old):
			var free: bool = world.free_bowls() > 0
			var rb := _button(row, "Replace, retire the old one ♛", func(): done.call(world.accept_show_fry(fid, oid, true)))
			rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rb.disabled = not free
			if not free:
				rb.tooltip_text = "Build a Fish Bowl Shelf (Build > Displays) to retire fish"
			var b2 := _button(row, "Replace, old one to storage", func(): done.call(world.accept_show_fry(fid, oid, false)))
			b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if not free:
				_small(v, "To retire it you need a free bowl: build a Fish Bowl Shelf (Build > Displays).")
		else:
			var b3 := _button(row, "Replace it (old one to storage)", func(): done.call(world.accept_show_fry(fid, oid, false)))
			b3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var no := _button(row, "Not now", func():
		Game.add_log("fish", "You kept %s out of the Show Tank" % Data.fish_label(f))
		_on_sale_ask_done(key))
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_asks.add_child(p)
	_ask_cards[key] = p
	if Game.pause_on_ask and Game.speed > 0 and not Game.rule("speed_lock", false):
		if _ask_resume < 0:
			_ask_resume = Game.speed
		Game.set_speed(0)


func _on_sale_ask_done(c: Variant) -> void:
	if _ask_cards.has(c):
		var p: Node = _ask_cards[c]
		_ask_cards.erase(c)
		if is_instance_valid(p):
			p.queue_free()
	if _ask_cards.is_empty() and _ask_resume >= 0:
		if Game.speed == 0:
			Game.set_speed(_ask_resume)
		_ask_resume = -1


func toast(text: String) -> void:
	for p in _toasts.get_children():
		if p.get_meta("text", "") == text and not p.is_queued_for_deletion():
			var n: int = int(p.get_meta("count", 1)) + 1
			p.set_meta("count", n)
			(p.get_child(0) as Label).text = "%s  x%d" % [text, n]
			_toast_timer(p)
			return
	if _toast_queue.has(text):
		return
	var live := _toasts.get_children().filter(func(p): return not p.is_queued_for_deletion()).size()
	if live >= TOAST_MAX:
		_toast_queue.append(text)
		if _toast_queue.size() > 12:
			_toast_queue.pop_front()
		return
	_show_toast(text)


func _toast_timer(p: Control) -> void:
	if p.has_meta("tween"):
		var old: Tween = p.get_meta("tween")
		if old != null and old.is_valid():
			old.kill()
	p.modulate.a = 1.0
	var tw := p.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_interval(TOAST_TIME)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(func():
		p.queue_free()
		if not _toast_queue.is_empty():
			_show_toast(_toast_queue.pop_front()))
	p.set_meta("tween", tw)


## The notices column sits at the right edge, or just left of the selected-object panel
## while that's open.
func _place_toasts() -> void:
	var shift := 372.0 if _sel_panel.visible else 0.0
	_toasts.offset_right = -12.0 - shift
	_toasts.offset_left = -372.0 - shift
	_heat_panel.offset_right = -12.0 - shift
	_heat_panel.offset_left = _heat_panel.offset_right - _heat_panel.custom_minimum_size.x
	# Moved over, it would cover the end of the edit-mode hint: sit above that.
	_heat_panel.offset_bottom = _sel_panel.offset_bottom - (36.0 if _sel_panel.visible and _status.text != "" else 0.0)


func _show_toast(text: String) -> void:
	var p := PanelContainer.new()
	p.set_meta("text", text)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(C_PANEL, 0.92)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # long ones wrap in the column
	l.add_theme_font_size_override("font_size", 14)
	p.add_child(l)
	_toasts.add_child(p)
	_toast_timer(p)


# --- Building blocks -----------------------------------------------------------------------

func _theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = int(_st["font"])
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(Color(_st["panel"]), float(_st["panel_a"]))  # nearly solid: 3D signs behind used to show through
	panel.set_corner_radius_all(int(_st["radius"]))
	panel.set_content_margin_all(12)
	panel.border_color = Color(_st["border"])
	panel.set_border_width_all(int(_st["border_w"]))
	panel.shadow_color = Color(0, 0, 0, 0.18)
	panel.shadow_size = 6
	t.set_stylebox("panel", "PanelContainer", panel)
	var btn := StyleBoxFlat.new()
	btn.bg_color = Color(_st["btn"])
	btn.set_corner_radius_all(int(_st["btn_radius"]))
	btn.content_margin_left = 10
	btn.content_margin_right = 10
	btn.content_margin_top = 5
	btn.content_margin_bottom = 5
	if _st.has("btn_border"):
		btn.border_color = Color(_st["btn_border"])
		btn.set_border_width_all(2)
	var hover := btn.duplicate() as StyleBoxFlat
	hover.bg_color = Color(_st["hover"])
	var pressed := btn.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(_st["press"])
	pressed.border_color = Color(_st["press"])
	var disabled := btn.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(_st["disabled"])
	t.set_stylebox("normal", "Button", btn)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("hover_pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for kind in ["Button", "OptionButton", "CheckButton", "CheckBox", "MenuButton"]:
		t.set_color("font_color", kind, C_TEXT)
		t.set_color("font_hover_color", kind, C_TEXT)
		t.set_color("font_focus_color", kind, C_TEXT)
		t.set_color("font_pressed_color", kind, Color(_st["press_text"]))
		t.set_color("font_hover_pressed_color", kind, Color(_st["press_text"]))
		t.set_color("font_disabled_color", kind, Color(_st["disabled_text"]))
		t.set_color("icon_normal_color", kind, C_TEXT)
		t.set_color("icon_hover_color", kind, C_TEXT)
		t.set_color("icon_pressed_color", kind, Color(_st["press_text"]))
		t.set_color("icon_hover_pressed_color", kind, Color(_st["press_text"]))
	t.set_color("font_color", "Label", C_TEXT)
	t.set_color("font_color", "LineEdit", C_TEXT)
	t.set_color("font_color", "RichTextLabel", C_TEXT)
	t.set_color("default_color", "RichTextLabel", C_TEXT)
	var field := btn.duplicate() as StyleBoxFlat
	field.bg_color = Color(_st["card"])
	field.border_color = Color(_st["border"])
	field.set_border_width_all(1)
	t.set_stylebox("normal", "LineEdit", field)
	t.set_stylebox("focus", "LineEdit", field)
	var pop := StyleBoxFlat.new()
	pop.bg_color = Color(_st["panel"])
	pop.border_color = Color(_st["border"])
	pop.set_border_width_all(1)
	pop.set_content_margin_all(4)
	t.set_stylebox("panel", "PopupMenu", pop)
	t.set_color("font_color", "PopupMenu", C_TEXT)
	t.set_color("font_hover_color", "PopupMenu", Color(_st["press_text"]))
	var pop_hover := StyleBoxFlat.new()
	pop_hover.bg_color = Color(_st["press"])
	t.set_stylebox("hover", "PopupMenu", pop_hover)
	var tip := pop.duplicate() as StyleBoxFlat
	tip.set_content_margin_all(6)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", C_TEXT)
	var card := StyleBoxFlat.new()
	card.bg_color = Color(_st["card"])
	card.set_corner_radius_all(mini(8, int(_st["radius"])))
	card.set_content_margin_all(8)
	t.set_type_variation("CardPanel", "PanelContainer")
	t.set_stylebox("panel", "CardPanel", card)
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(_st["bar_bg"])
	bar_bg.set_corner_radius_all(3)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = C_ACCENT
	bar_fill.set_corner_radius_all(3)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_stylebox("fill", "ProgressBar", bar_fill)
	t.set_color("font_color", "ProgressBar", C_TEXT)
	return t


func _panel(parent: Control, preset: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(preset)
	parent.add_child(p)
	return p


func _restore_scroll(scroll: ScrollContainer, at: int) -> void:
	if not is_inside_tree():
		return  # a new game or a load: this shop has just gone
	await get_tree().process_frame  # let the new list get its size first
	if is_instance_valid(scroll):
		scroll.scroll_vertical = at


func _scroll_box(panel: PanelContainer) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	scroll.add_child(v)
	return v


func _card(parent: Control) -> HBoxContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "CardPanel"
	parent.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	return h


func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


## A drop-down list that opens when the button is let go. Opening on the press (Godot's
## usual) shuts it again on a slow click when the list opens on top of its button.
func _dropdown() -> OptionButton:
	var ob := OptionButton.new()
	ob.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	return ob


func _heading(parent: Control, text: String, size: int = 20) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", C_ACCENT)
	parent.add_child(l)


func _small(parent: Control, text: String) -> Label:
	var l := Label.new()
	l.custom_minimum_size.x = 200
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", C_MUTED)
	parent.add_child(l)
	return l


func _clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


func _commas(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out



# --- Game menu ------------------------------------------------------------------------------

func _challenge_popup(won: bool) -> void:
	var ch: Dictionary = Game.challenge_def()
	if Game.autoplay:
		return
	_clear(_modal)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_modal.add_child(v)
	_heading(v, ("♛ Challenge complete: " if won else ("Challenge lost: " if Game.challenge_fail != "" else "Out of time: ")) + ch["name"], 22)
	if won:
		var days := Game.abs_day - Game.challenge_start
		_small(v, "You did it in %d days (the limit was %d)." % [days, int(ch["days"])])
		_small(v, "Reward: %s. Yours in every game from now on (prizes in Build > Prizes, perks on the free-play start screen)." % Challenges.reward_text(ch))
		_small(v, "Challenges beaten: %d of %d." % [Profile.beaten().size(), Challenges.LIST.size()])
	else:
		if Game.challenge_fail != "":
			_small(v, Challenges.fail_text(Game.challenge_fail, Game.challenge_def()) + ".")
		for g in ch["goals"]:
			_small(v, "%s: %s" % [Challenges.goal_label(g), "first month not finished" if _no_month_yet(g) else
				"%s of %s" % [_commas(int(Game.stat_value(g[0]))), _commas(int(g[1]))]])
	_small(v, "What now?")
	var keep := _button(v, "Keep playing this shop in free play", func():
		Game.leave_challenge()
		_modal.visible = false
		_steps.set_meta("key", "")
		_update_steps()
		_update_challenge_btn()
		_refresh_side()
		Game.set_speed(1))
	keep.custom_minimum_size.y = 40
	keep.tooltip_text = "The challenge's rules are lifted and you're back to the normal goals"
	_small(v, "Free play: the challenge's rules are lifted and the normal goals come back.")
	if not won:
		var again := _button(v, "Try this challenge again", func():
			Game.retry_challenge = Game.challenge
			world.new_game())
		again.custom_minimum_size.y = 40
	var other := _button(v, "End this game", world.new_game)
	other.custom_minimum_size.y = 40
	other.tooltip_text = "Back to the start screen to pick another challenge or free play"
	_small(v, "End this game: back to the start screen to pick another challenge or free play. Save first (Menu) if you want to come back to this shop.")
	# Wrapped lines measured at their full width, so the pop-up isn't padded out below.
	for l in v.find_children("*", "Label", true, false):
		if (l as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
			(l as Label).custom_minimum_size.x = 520
	Game.set_speed(0)
	_pop(_modal)


## A switch and a volume slider for `source` (Music or Sfx).
func _volume_row(v: VBoxContainer, text: String, source: Node) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var on_b := CheckButton.new()
	on_b.text = text
	on_b.focus_mode = Control.FOCUS_NONE
	on_b.button_pressed = source.is_on()
	on_b.custom_minimum_size.x = 190
	row.add_child(on_b)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = source.volume()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size.x = 200
	s.editable = source.is_on()
	row.add_child(s)
	var l := Label.new()
	l.custom_minimum_size.x = 44
	row.add_child(l)
	var show_level := func(): l.text = "Off" if not source.is_on() or s.value <= 0.0 else "%d%%" % int(round(s.value * 100))
	show_level.call()
	s.value_changed.connect(func(x):
		source.set_volume(x)
		show_level.call())
	s.drag_ended.connect(func(_c):
		if source == Sfx:
			Sfx.play("sale"))  # hear how loud that is
	on_b.toggled.connect(func(on):
		source.set_on(on)
		s.editable = on
		show_level.call())


## A named drop-down in Settings. `options`: [[value, name], ...].
func _choice_row(v: VBoxContainer, text: String, options: Array, current: Variant, pick: Callable) -> OptionButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = 190
	row.add_child(l)
	var ob := _dropdown()
	ob.focus_mode = Control.FOCUS_NONE
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for o in options:
		ob.add_item(o[1])
		if o[0] == current:
			ob.select(ob.item_count - 1)
	ob.item_selected.connect(func(i): pick.call(options[i][0]))
	row.add_child(ob)
	return ob


## Sound, window and interface settings. `reopen` redraws the window after a change that needs it.
func _settings_rows(v: VBoxContainer, reopen: Callable) -> void:
	_volume_row(v, "Music", Music)
	_volume_row(v, "Sound effects", Sfx)
	if Display.has_window():
		_choice_row(v, "Window", Display.MODES, Display.mode(), func(id):
			Display.set_mode(id)
			reopen.call())
		var size := Display.window_size()
		var sizes: Array = Display.sizes()
		if not sizes.has(size):
			sizes.push_front(size)
		var res := _choice_row(v, "Window size", sizes.map(func(s): return [s, "%d × %d" % [s.x, s.y]]), size, func(s):
			Display.set_window_size(s))
		if Display.mode() != "windowed":
			res.disabled = true
			res.tooltip_text = "Full screen and borderless use the whole screen"
	_choice_row(v, "Interface size", Display.SCALES.map(func(s): return [s, "%d%%%s" % [int(round(s * 100)), "  (default)" if s == 1.0 else ""]]),
		Display.ui_scale(), func(s):
			Display.set_ui_scale(s)
			reopen.call())
	_choice_row(v, "Interface style", UI_STYLES.keys().map(func(id): return [id, "%s · %s%s" % [id, UI_STYLES[id]["name"], "  (default)" if id == "A" else ""]]),
		ui_style, func(id):
			set_ui_style(id)
			reopen.call())


## An empty pop-up from the Menu or the start screen, ready to fill.
func _menu_popup() -> VBoxContainer:
	_clear(_modal)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.name = "GameMenu"  # the game holds still while this is open
	_modal.add_child(v)
	return v


## The last button in a pop-up opened from the Menu (or from the start screen, which has none).
func _back_button(v: VBoxContainer) -> void:
	var b: Button
	if _start.visible:
		b = _button(v, "Done", func(): _modal.visible = false)
	else:
		b = _button(v, "Back to the Menu", _game_menu)
	b.custom_minimum_size.y = 40


func _settings_popup() -> void:
	var v := _menu_popup()
	_heading(v, "Settings", 22)
	_settings_rows(v, _settings_popup)
	_back_button(v)
	_pop(_modal)


## Every shortcut, as handled in _unhandled_input here, build_tool.gd and camera_rig.gd.
const CONTROLS := [
	[["Camera", [["W A S D, arrow keys", "Move"], ["Right-drag", "Move"], ["Q / E", "Turn"], ["Middle-drag", "Turn and tilt"],
		["Alt (Option) + left-drag", "Turn and tilt"], ["Mouse wheel, + / −", "Zoom"], ["V", "Walls down, or automatic"], ["L", "Labels on or off"]]],
	["Time", [["Space", "Pause, or carry on"], ["1 / 2 / 3", "Speed 1x, 2x, 4x"]]],
	["Game", [["F5", "Save"], ["F9", "Load your saved game"], ["F8", "Copy the game log"]]]],
	[["Building", [["Left click", "Select, or place"], ["M", "Edit mode: pick things up and move them"], ["R", "Turn what you're placing"],
		["Right click / Esc", "Stop placing"], ["Delete", "Sell what's selected"]]],
	["Panels", [["B", "Build"], ["O", "Order"], ["F", "Fish"], ["H", "Staff"], ["G", "Goals"], ["N", "Notices"], ["T", "Customer heatmap"],
		["Esc, or click the floor", "Close what's open"]]]],
]


func _controls_popup() -> void:
	var v := _menu_popup()
	_heading(v, "Controls", 22)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 28)
	v.add_child(cols)
	for part in CONTROLS:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 4)
		cols.add_child(col)
		for group in part:
			_heading(col, group[0], 16)
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 14)
			grid.add_theme_constant_override("v_separation", 3)
			col.add_child(grid)
			for line in group[1]:
				for i in 2:
					var l := Label.new()
					l.text = line[i]
					l.add_theme_font_size_override("font_size", 14)
					l.custom_minimum_size.x = 175 if i == 0 else 180
					if i == 1:
						l.add_theme_color_override("font_color", C_MUTED)
					grid.add_child(l)
	_small(v, "In edit mode, R turns and Delete sells whatever is under the mouse.")
	_back_button(v)
	_pop(_modal)


const FEEDBACK_PAGE := "https://figtreegames.itch.io/fins-and-fortune"


## Menu > Send feedback: copy the game log and open the game's page. It sends nothing itself.
func _send_feedback() -> void:
	_copy_log("Game log copied")
	OS.shell_open(FEEDBACK_PAGE)
	var v := _menu_popup()
	_heading(v, "Send feedback", 22)
	_small(v, "Your game log has been copied, and the Fins and Fortune page is opening in your browser. Say what happened there, and paste the log in with Ctrl+V (Cmd+V on a Mac).")
	_small(v, "Nothing has been sent: only what you post yourself is shared. The log lists what happened in your shop and the game's version.")
	_small(v, "If the page didn't open: " + FEEDBACK_PAGE)
	var again := _button(v, "Open the page again", func(): OS.shell_open(FEEDBACK_PAGE))
	again.custom_minimum_size.y = 40
	_back_button(v)
	_pop(_modal)


func _game_menu() -> void:
	var v := _menu_popup()
	var head := HBoxContainer.new()
	v.add_child(head)
	_heading(head, "Menu  (paused)", 22)
	(head.get_child(0) as Label).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_version_label(head)
	var save := _button(v, "Save game  (F5)", func():
		world.save_game()
		_modal.visible = false)
	save.custom_minimum_size.y = 40
	for spec in [[SaveGame.MANUAL, "Load saved game  (F9)"], [SaveGame.AUTO, "Load autosave"]]:
		var desc := SaveGame.describe(spec[0])
		var b := _button(v, "%s%s" % [spec[1], "   (" + desc + ")" if desc != "" else ""], func(): world.load_game(spec[0]))
		b.disabled = desc == ""
		b.custom_minimum_size.y = 40
	var prev := SaveGame.describe(SaveGame.PREVIOUS)
	if prev != "":
		var pb := _button(v, "Load previous autosave   (%s)" % prev, func(): world.load_game(SaveGame.PREVIOUS))
		pb.tooltip_text = "The autosave of the game before this one"
		pb.custom_minimum_size.y = 40
	_small(v, "The game autosaves at the end of every month.")
	var rows := [
		[["Settings", _settings_popup], ["Controls", _controls_popup]],
		[["Send feedback", _send_feedback], ["Game log  (F8 copies it)", func():
			_modal.visible = false
			_open("log")]],
		[["New game", _confirm_new_game]],
	]
	if Display.has_window():  # in a browser you just close the tab
		rows[2].append(["Quit to desktop", _confirm_quit])
	for specs in rows:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		v.add_child(row)
		for spec in specs:
			var b := _button(row, spec[0], spec[1])
			b.custom_minimum_size = Vector2(200, 40)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close := _button(v, "Back to the shop", func(): _modal.visible = false)
	close.custom_minimum_size.y = 40
	_pop(_modal)


## The window's X (or Alt+F4) asks like Menu > Quit to desktop while a shop is running. Before
## that, or with the question already up, it closes straight away.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_CLOSE_REQUEST or get_tree().auto_accept_quit:
		return
	var menu := _modal.get_node_or_null("GameMenu")
	if _start.visible or (_modal.visible and menu != null and menu.has_meta("quit")):
		get_tree().quit()
	else:
		_confirm_quit()


## Menu > Quit to desktop: ask first. If the save fails the game stays open and says so.
func _confirm_quit(save_failed: bool = false) -> void:
	var v := _menu_popup()
	v.set_meta("quit", true)
	_heading(v, "Quit to desktop?", 22)
	if save_failed:
		_small(v, "The game couldn't be saved, so it's still open. Try again, or quit without saving.").add_theme_color_override("font_color", C_BAD)
	else:
		_small(v, "If you quit without saving, anything since your last save will be lost.")
	var old := SaveGame.describe(SaveGame.MANUAL)
	if old != "":
		_small(v, "Saving replaces your saved game (%s)." % old)
	for spec in [["Save and quit", func():
			if world.save_game():
				get_tree().quit()
			else:
				_confirm_quit(true)],
			["Quit without saving", func(): get_tree().quit()], ["Back to the Menu", _game_menu]]:
		_button(v, spec[0], spec[1]).custom_minimum_size.y = 40
	_pop(_modal)


## Menu > New game: ask first, since this shop goes back to its last save.
func _confirm_new_game() -> void:
	var v := _menu_popup()
	_heading(v, "Start a new game?", 22)
	_small(v, "Unsaved progress in this shop will be lost. To keep it, go back to the Menu and save first.")
	var yes := _button(v, "Start a new game", world.new_game)
	yes.custom_minimum_size.y = 40
	var back := _button(v, "Back to the Menu", _game_menu)
	back.custom_minimum_size.y = 40
	_pop(_modal)


## Top bar > Notices: every pop-up, newest first. A notice about a fish (a new variety) has
## a button that opens that fish, wherever it is now.
func _notices_panel() -> void:
	Game.unread_notices = 0
	_update_notices_btn()
	_heading(_side_box, "Notices")
	_small(_side_box, "Every pop-up message, newest first. The whole story (shoppers, sales, what you did) is in Menu > Game log.")
	if Game.notices.is_empty():
		_small(_side_box, "Nothing yet.")
	var n := Game.notices.size()
	var last_day := ""
	for i in range(n - 1, maxi(-1, n - 101), -1):
		var e: Dictionary = Game.notices[i]
		var t: String = String(e["time"])
		var day_part := t.substr(0, t.rfind(" "))
		if day_part != last_day:
			last_day = day_part
			_heading(_side_box, day_part, 14)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		_side_box.add_child(row)
		var l := _small(row, "%s  %s" % [t.substr(t.rfind(" ") + 1), e["text"]])
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var fid := int(e.get("fish", -1))
		if fid >= 0:
			var b := _button(row, "Show fish", func(): _fish_details(fid))
			if _find_fish(fid).is_empty():
				b.disabled = true
				b.tooltip_text = "That fish has been sold or has died"


func _update_notices_btn() -> void:
	if _notices_btn == null:
		return
	# No unread count: it just climbs to 99 when you leave notices be.
	_notices_btn.text = "Notices"


## Menu > Game log: what's happened lately, and a button to copy it for feedback.
func _log_panel() -> void:
	_heading(_side_box, "Game log")
	_small(_side_box, "Everything that happens is written here: notices, shoppers, sales, what you build and move. If something goes wrong, press Copy and paste it into your feedback along with what you saw.")
	var row := HBoxContainer.new()
	_side_box.add_child(row)
	_button(row, "Copy game log", _copy_log)
	_small(_side_box, "Newest first (%d lines kept):" % Game.game_log.size())
	var n := Game.game_log.size()
	for i in range(n - 1, maxi(-1, n - 151), -1):
		var l := _small(_side_box, Game.game_log[i])
		l.add_theme_font_size_override("font_size", 11)


func _copy_log(said: String = "Game log copied: paste it into your feedback") -> void:
	var text := Game.log_report()
	DisplayServer.clipboard_set(text)
	var f := FileAccess.open("user://game_log.txt", FileAccess.WRITE)
	if f != null:
		f.store_string(text)
	toast(said)


# --- Branch shops ---------------------------------------------------------------------------

func _branches_panel() -> void:
	_heading(_side_box, "Branch shops")
	_small(_side_box, "More shops across town. You don't run them yourself: hire people to work there and send them fish from your breeding. Takings come in every day; wages and rent go out at the month end. The staff will tell you what they need.")
	for i in Game.branches.size():
		_branch_card(i)
	var for_sale: Array = Branches.SITES.keys().filter(func(id): return not Game.owns_branch(id))
	if not for_sale.is_empty():
		_heading(_side_box, "For sale", 16)
	for id in for_sale:
		var st: Dictionary = Branches.SITES[id]
		var box := _card(_side_box)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(v)
		var n := Label.new()
		n.text = "%s  ·  rent $%d/month  ·  ~%d customers a day" % [st["name"], st["rent"], st["traffic"]]
		v.add_child(n)
		_small(v, st["desc"])
		var b := _button(box, "Buy\n$%s" % _commas(int(st["cost"])), func(): Game.buy_branch(id))
		b.disabled = not Game.can_afford(int(st["cost"]))


func _branch_card(i: int) -> void:
	var b: Dictionary = Game.branches[i]
	var st: Dictionary = Branches.site(b)
	var p := PanelContainer.new()
	p.theme_type_variation = "CardPanel"
	_side_box.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	p.add_child(v)
	_heading(v, "%s   ·   reputation %d%%" % [st["name"], int(b["rep"])], 17)
	var y: Dictionary = b.get("yday", {})
	if not y.is_empty():
		_small(v, "Yesterday: %d customers, sold %d fish and %d supplies for $%s%s." % [y["customers"], y["fish"], y["items"],
			_commas(int(y["income"])), (", %d left unhappy" % y["lost"]) if int(y["lost"]) > 0 else ""])
	_small(v, "This month so far: $%s taken. Costs $%s a month (wages $%s, rent $%d)." % [_commas(int(b["month"].get("income", 0))),
		_commas(Branches.wages(b) + int(st["rent"])), _commas(Branches.wages(b)), st["rent"]])
	var count := {}
	for f in b["fish"]:
		count[f["species"]] = int(count.get(f["species"], 0)) + 1
	var water := "clean" if float(b["dirt"]) < 25.0 else ("a bit dirty" if float(b["dirt"]) < 50.0 else "dirty")
	_small(v, "Fish: %d%s  ·  supplies: %d  ·  tanks: %s" % [b["fish"].size(),
		(" (" + ", ".join(PackedStringArray(count.keys().map(func(k): return "%d %s" % [count[k], String(Data.SPECIES[k]["name"]).to_lower()]))) + ")") if not count.is_empty() else "",
		int(b["supplies"]), water])
	if b["issue"] != "":
		var d: Dictionary = Data.ISSUES[b["issue"]]
		var il := Label.new()
		il.text = "%s %s%s" % [d["icon"], d["name"], "  (someone's coming tomorrow)" if b["callout"] else ""]
		il.add_theme_color_override("font_color", d["color"])
		v.add_child(il)
	for r in b["requests"]:
		var rl := Label.new()
		rl.text = "✉ \"%s\"" % r[1]
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rl.custom_minimum_size.x = 300
		rl.add_theme_font_size_override("font_size", 13)
		rl.add_theme_color_override("font_color", C_ACCENT)
		v.add_child(rl)
	var grid := GridContainer.new()
	grid.columns = 4
	v.add_child(grid)
	for role in Branches.ROLES:
		var info: Dictionary = Data.STAFF[role]
		var l := Label.new()
		l.text = "%s x%d" % [info["name"], int(b["staff"][role])]
		l.add_theme_color_override("font_color", info["color"])
		l.custom_minimum_size.x = 150
		grid.add_child(l)
		var w := Label.new()
		w.text = "$%d/mo each" % int(info["wage"])
		w.add_theme_font_size_override("font_size", 13)
		grid.add_child(w)
		_button(grid, "-", func(): Game.branch_hire(i, role, -1))
		_button(grid, "+", func(): Game.branch_hire(i, role, 1))
	var row := HFlowContainer.new()
	v.add_child(row)
	for n in [5, 15]:
		_button(row, "Send %d fish" % n, func():
			var sent := _send_to_branch(i, n)
			toast("Sent %d fish to the %s" % [sent, st["name"]] if sent > 0 else "No spare grown fish in storage or the holding tanks"))
	if b["issue"] != "" and not b["callout"]:
		var d: Dictionary = Data.ISSUES[b["issue"]]
		var cb := _button(row, "Call out a %s ($%d)" % [Data.STAFF[d["fixer"]]["name"], d["callout"]], func(): Game.branch_call_out(i))
		cb.disabled = not Game.can_afford(int(d["callout"]))


## Send up to `n` spare grown fish (storage first, keeping a breeding pair of each variety,
## then the holding tanks), the kinds that branch is asked for first.
func _send_to_branch(i: int, n: int) -> int:
	var b: Dictionary = Game.branches[i]
	var wanted: Dictionary = b.get("yday", {}).get("wanted", {})
	var cands: Array = []
	for f in Game.market_surplus(5):
		cands.append([f, null])
	for t in world.open_holding_tanks():
		for f in t.fish:
			if FishData.is_adult(f) and Data.for_sale(f) and not f.get("new_find", false) and int(f.get("ribbon", 0)) == 0:
				cands.append([f, t])
	var room: int = Branches.MAX_FISH - b["fish"].size()
	cands.sort_custom(func(x, y): return int(wanted.get(x[0]["species"], 0)) > int(wanted.get(y[0]["species"], 0)))
	var list: Array = []
	for c in cands.slice(0, mini(n, room)):
		if c[1] == null:
			Game.fish_storage.erase(c[0])
		else:
			c[1].remove_fish(int(c[0]["id"]))
		list.append(c[0])
	if list.is_empty():
		return 0
	Game.branch_receive(i, list)
	Game.fish_changed.emit()
	return list.size()
